program test_OsPopen;

{ Console test runner for OsPopen. The steps and their answers are in
  os_popen_goldens.inc, which src/osposix_goldens.py writes from real CPython
  3.12.13 on Linux; the verbs are described there. The commands of the steps
  are for a Unix shell; Windows has a few of its own. Exits 0 on success, 1
  on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, PyTypes, PyErrors, StringX, Locale, PyIO, Os, OsPopen, Shutil,
  Tempfile, TestKit;

{$I os_popen_goldens.inc}

const
  { a number that no file has }
  BadFd = 9999;

var
  Pipe: TOsPipe;

function Split(const S: string; C: Char): TStringArray;
var
  Start, I: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = C) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := System.Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

procedure OpenPipe(const A: TStringArray);
begin
  { a failed call leaves the former one in place, as in Python }
  case Length(A) of
    2: Pipe := OsPopen.POpen(A[1]);
    3: Pipe := OsPopen.POpen(A[1], A[2]);
  else
    Pipe := OsPopen.POpen(A[1], A[2], StrToInt(A[3]));
  end;
end;

function LinesText: string;
var
  Line: string;
begin
  Result := '';
  while Pipe.NextLine(Line) do
  begin
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + StringX.PythonReprStr(Line);
  end;
  Result := '[' + Result + ']';
end;

function BytesRepr(const B: TByteArray): string;
var
  S: RawByteString;
begin
  S := '';
  SetLength(S, Length(B));
  if B <> nil then
    System.Move(B[0], S[1], Length(B));
  Result := StringX.PythonReprBytes(S);
end;

function FdOpenText(const A: TStringArray): string;
var
  Fd: Integer;
  F: TIOBase;
begin
  if A[2][1] = 'r' then
    Fd := Os.OsOpen(A[1], Os.O_RDONLY)
  else
    Fd := Os.OsOpen(A[1], Os.O_WRONLY or Os.O_CREAT or Os.O_TRUNC, &666);
  F := OsPopen.FdOpen(Fd, A[2], -1, A[3]);
  try
    if F is TBinaryIOBase then
      Result := BytesRepr(TBinaryIOBase(F).Read(-1))
    else if A[2][1] = 'r' then
      Result := StringX.PythonReprStr(TTextIOBase(F).Read(-1))
    else
      Result := IntToStr(TTextIOBase(F).Write(A[4]));
    F.Close;
  finally
    F.Free;
  end;
end;

function DoStep(const Op: string): string;
var
  A: TStringArray;
  F: TIOBase;
  Status: Int64;
begin
  A := Split(Op, '|');
  Result := 'ok';
  case A[0] of
    'popen':
      begin
        FreeAndNil(Pipe);
        OpenPipe(A);
      end;
    'pread': Result := StringX.PythonReprStr(Pipe.Read(StrToInt(A[1])));
    'pline': Result := StringX.PythonReprStr(Pipe.ReadLine);
    'plines': Result := LinesText;
    'pwrite':
      Result := IntToStr(Pipe.Write(StringReplace(A[1], '~', #10,
        [rfReplaceAll])));
    'pflush': Pipe.Flush;
    'pclose':
      begin
        Status := Pipe.Close;
        if Status <> 0 then
          Result := IntToStr(Status);
      end;
    'cat':
      begin
        F := PyIO.OpenText(A[1]);
        try
          Result := TTextIOBase(F).Read(-1);
        finally
          F.Free;
        end;
      end;
    'fdopen': Result := FdOpenText(A);
    'fdopenbad':
      begin
        F := OsPopen.FdOpen(BadFd, A[1]);
        F.Free;
      end;
  else
    raise Exception.Create('no such step: ' + Op);
  end;
end;

function RunStep(const Op: string): string;
begin
  try
    Result := DoStep(Op);
  except
    on E: EPyError do
      Result := 'ERR ' + E.PyName + ': ' + E.Message;
  end;
end;

{ the answer in the goldens, or the one of Windows where that is another }
function Expected(const Step: TStep): string;
{$IFDEF WINDOWS}
const
  ERROR_INVALID_HANDLE = 6;
var
  E: EPyOSError;
{$ENDIF}
begin
  Result := Step.Res;
  {$IFDEF WINDOWS}
  if Step.Op = 'fdopenbad|r' then
  begin
    E := PyErrors.PyWindowsError(ERROR_INVALID_HANDLE);
    Result := 'ERR ' + E.PyName + ': ' + E.Message;
    E.Free;
  end;
  {$ENDIF}
end;

procedure Play(const Steps: array of TStep; UnixShell: Boolean);
var
  I: Integer;
  Old, Dir: string;
  Skip: Boolean;
begin
  Old := Os.OsGetcwd;
  Dir := Tempfile.Mkdtemp;
  Os.OsChdir(Dir);
  Skip := False;
  for I := 0 to High(Steps) do
  begin
    if Steps[I].Op = '' then
    begin
      FreeAndNil(Pipe);
      { without a Unix shell only the sessions that need none; the errors
        come before the command is started }
      Skip := (I < High(Steps)) and not UnixShell and
        (System.Copy(Steps[I + 1].Op, 1, 6) <> 'fdopen') and
        (Steps[I + 1].Op <> 'popen|echo x|rb');
      Continue;
    end;
    if not Skip then
      TestKit.CheckStr(Expected(Steps[I]), RunStep(Steps[I].Op),
        Format('step %d: %s', [I, Steps[I].Op]));
  end;
  FreeAndNil(Pipe);
  Os.OsChdir(Old);
  Shutil.RmTree(Dir);
end;

{ commands that every shell has }
procedure TestShell;
var
  P: TOsPipe;
  Status: Int64;
begin
  P := OsPopen.POpen('echo hello');
  TestKit.CheckStr('hello'#10, P.Read, 'what echo prints');
  TestKit.CheckInt64(0, P.Close, 'the end of echo');
  P.Free;
  P := OsPopen.POpen('exit 3');
  { Windows gives the code itself }
  Status := 3;
  {$IFNDEF WINDOWS}
  Status := 3 * 256;
  {$ENDIF}
  TestKit.CheckInt64(Status, P.Close, 'the end of exit 3');
  P.Free;
  { without Close }
  P := OsPopen.POpen('echo hello');
  TestKit.CheckStr('hello'#10, P.ReadLine, 'a line of echo');
  P.Free;
  { sort reads its input on both systems }
  P := OsPopen.POpen('sort', 'w');
  P.Write('');
  TestKit.CheckInt64(0, P.Close, 'the end of sort');
  P.Free;
end;

procedure TestDeviceEncoding;
var
  Dir: string;
  Fd: Integer;
begin
  Dir := Tempfile.Mkdtemp;
  Fd := Os.OsOpen(Dir + '/f', Os.O_WRONLY or Os.O_CREAT);
  TestKit.CheckStr('', OsPopen.DeviceEncoding(Fd), 'a file is no terminal');
  Os.OsClose(Fd);
  Shutil.RmTree(Dir);
  TestKit.CheckStr('', OsPopen.DeviceEncoding(BadFd), 'no file at all');
  {$IFDEF LINUX}
  Fd := Os.OsOpen('/dev/ptmx', Os.O_RDWR);
  TestKit.CheckStr(Locale.GetEncoding, OsPopen.DeviceEncoding(Fd),
    'a terminal');
  Os.OsClose(Fd);
  {$ENDIF}
end;

begin
  Pipe := nil;
  Play(PopenSteps, {$IFDEF UNIX}True{$ELSE}False{$ENDIF});
  TestShell;
  TestDeviceEncoding;
  Halt(TestKit.TestFinish);
end.
