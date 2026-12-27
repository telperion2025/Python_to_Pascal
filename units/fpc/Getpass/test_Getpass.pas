program test_Getpass;

{ Console test runner for Getpass: the 1500 inputs of
  src/getpass_goldens.py for fallback_getpass(), the name of the user, and
  on Unix this program itself in a terminal of its own, whose output is
  compared with that of Python in the same case. Exits 0 on success, 1 on
  failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, StrUtils, PyTypes, TestKit, PyErrors, PyIO, Codecs, Warnings,
  Os, Sys, Getpass
  {$IFDEF UNIX}, BaseUnix, TermIO, PwdX, PExpect{$ENDIF};

{$I getpass_goldens.inc}

{ fallback_getpass over a universal-newlines text stdin, called until
  EOFError }
procedure TestGoldens;
var
  I: Integer;
  Got: string;
  Output: TStringIO;
  Source: TTextIOWrapper;
  Saved: TTextIOBase;
  AtEof: Boolean;

  { what was written since the last call }
  function Written: string;
  begin
    Result := Output.GetValue;
    Output.Seek(0);
    Output.Truncate(0);
  end;

begin
  Saved := Sys.SysStdin;
  for I := 0 to High(GpGoldenInputs) do
  begin
    Output := TStringIO.Create;
    Source := TTextIOWrapper.Create(TBytesIO.Create(
      Codecs.CodecEncodeText(GpGoldenInputs[I])), 'utf-8');
    Sys.SysStdin := Source;
    try
      Got := '';
      AtEof := False;
      while not AtEof do
      begin
        if Got <> '' then
          Got := Got + #2;
        try
          Got := Got + 'OK ' + Getpass.FallbackGetPass(GpGoldenPrompts[I],
            Output) + #1;
        except
          on EPyEOFError do
          begin
            Got := Got + 'EOF ';
            AtEof := True;
          end;
        end;
        Got := Got + Written;
      end;
    finally
      Sys.SysStdin := Saved;
      Source.Free;
      Output.Free;
    end;
    CheckStr(GpGoldenExpected[I], Got, Format('golden %d', [I]));
  end;
end;

procedure TestUser;
const
  NAMES: array[0..3] of string = ('LOGNAME', 'USER', 'LNAME', 'USERNAME');
var
  I: Integer;
  Keys, Values: TStringArray;
  Got: string;

  procedure RemoveAll;
  var
    J: Integer;
  begin
    for J := 0 to High(NAMES) do
      if Os.OsEnviron.Contains(NAMES[J]) then
        Os.OsEnviron.DelItem(NAMES[J]);
  end;

begin
  Os.OsEnviron.Copy(Keys, Values);
  try
    RemoveAll;
    try
      Got := Getpass.GetUser;
    except
      on E: EPyError do
        Got := E.PyName + ': ' + E.Message;
    end;
{$IFDEF UNIX}
    CheckStr(PwdX.GetPwUid(FpGetuid).PwName, Got, 'getuser from pwd');
{$ELSE}
    CheckStr('ModuleNotFoundError: No module named ''pwd''', Got,
      'getuser without pwd');
{$ENDIF}
    { the first name that is set and not empty }
    for I := High(NAMES) downto 0 do
    begin
      Os.OsEnviron.SetItem(NAMES[I], 'user' + IntToStr(I));
      CheckStr('user' + IntToStr(I), Getpass.GetUser, 'getuser ' + NAMES[I]);
    end;
    Os.OsEnviron.SetItem('LOGNAME', '');
    CheckStr('user1', Getpass.GetUser, 'getuser skips empty');
  finally
    RemoveAll;
    for I := 0 to High(Keys) do
      if IndexStr(Keys[I], NAMES) >= 0 then
        Os.OsEnviron.SetItem(Keys[I], Values[I]);
  end;
end;

{$IFDEF UNIX}
{ child() of the generator }
procedure RunChild(const Mode: string);
const
  PROMPT = 'Pw'#195#169': ';
var
  Fd: LongInt;
  Shown: TTextIOWrapper;
  Stream: TTextIOBase;
  Log: TCatchWarnings;
  Res: string;
  I: Integer;
begin
  if Copy(Mode, 1, 6) = 'noctty' then
  begin
    { a program that gives up its terminal is told to hang up }
    FpSignal(SIGHUP, SignalHandler(SIG_IGN));
    Fd := FpOpen('/dev/tty', O_RDONLY);
    FpIoctl(Fd, TIOCNOTTY, nil);
    FpClose(Fd);
  end;
  Shown := nil;
  Stream := nil;
  case Mode of
    'stderr', 'noctty-stream':
      Stream := Sys.SysStderr;
    'ascii', 'noctty-ascii':
      begin
        Shown := TTextIOWrapper.Create(TFileIO.CreateFd(2, 'w', False),
          'ascii');
        Stream := Shown;
      end;
    'noctty-text':
      Sys.SysStdin := TStringIO.Create('one'#10'two'#10);
    'noctty-empty':
      Sys.SysStdin := TStringIO.Create('');
    'noctty-null', 'noctty-closed':
      begin
        Sys.SysStdin := PyIO.OpenText('/dev/null');
        if Mode = 'noctty-closed' then
          Sys.SysStdin.Close;
      end;
    'noctty-none':
      Sys.SysStdin := nil;
  end;
  Log := TCatchWarnings.Create(Warnings.DefaultWarnings, True);
  Log.Enter;
  if Mode = 'error' then
    Warnings.SimpleFilter(waError)
  else
    Warnings.SimpleFilter(waAlways);
  try
    if (Mode = 'fallback') or (Mode = 'error') then
      Res := Getpass.FallbackGetPass(PROMPT)
    else
      Res := Getpass.GetPass(PROMPT, Stream);
    Res := '<' + Res + '>';
  except
    on E: EPyError do
      Res := '!' + E.PyName + ' ' + E.Message;
    on E: Exception do
      Res := '!' + Copy(E.ClassName, 2, MaxInt) + ' ' + E.Message;
  end;
  if Stream <> nil then
    Stream.Flush;
  WriteLn(Res);
  for I := 0 to Log.RecordCount - 1 do
    WriteLn(Copy(Log.GetRecord(I).Category.ClassName, 2, MaxInt), ' ',
      Log.GetRecord(I).Message);
  Flush(Output);
  Shown.Free;
end;

procedure TestTerminal;
var
  I: Integer;
  Child: TSpawn;
  Got: string;
begin
  Os.OsEnviron.SetItem('LC_ALL', 'C.UTF-8');
  for I := 0 to High(GP_TTY) do
  begin
    Child := TSpawn.CreateArgs(ParamStr(0),
      TStringArray.Create('--child', GP_TTY[I, 0]));
    try
      Got := '';
      if GP_TTY[I, 1] <> '' then
      begin
        repeat
          Child.ExpectExact(': ');
          Got := Got + Child.Before + Child.After;
          { a warning comes before the question }
        until Pos('Pw', Got) > 0;
        Child.Send(GP_TTY[I, 1]);
      end;
      Got := Got + Child.Read;
      CheckStr(GP_TTY[I, 2], Got, 'terminal ' + GP_TTY[I, 0] + ' ' +
        IntToStr(I));
    finally
      Child.Free;
    end;
  end;
end;
{$ENDIF}

begin
{$IFDEF UNIX}
  if ParamStr(1) = '--child' then
  begin
    RunChild(ParamStr(2));
    Exit;
  end;
{$ENDIF}
  Warnings.SimpleFilter(waIgnore);
  TestUser;
  TestGoldens;
{$IFDEF UNIX}
  TestTerminal;
{$ENDIF}
  if TestFinish <> 0 then
    Halt(1);
end.
