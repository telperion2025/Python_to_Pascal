program test_FileInput;

{ Console test runner for FileInput. Expected values from
  real CPython 3.12 fileinput probed 2026-12-12. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, StrUtils, Classes, PyTypes, PyErrors, PyIO, Sys, Os, StringX,
  Binascii, FileInput, Tempfile;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass, Scratch, P1, P2, P3: string;
  FI: TFileInput;
  Line: string;
  Lines: TStringArray;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

procedure ResetCatch;
begin
  Caught := False; EMsg := ''; EClass := '';
end;

procedure WriteTextFile(const Path, Content: string);
var
  FS: TFileStream;
begin
  FS := TFileStream.Create(Path, fmCreate);
  try
    if Length(Content) > 0 then
      FS.Write(Content[1], Length(Content));
  finally
    FS.Free;
  end;
end;

function ReadTextFile(const Path: string): string;
var
  FS: TFileStream;
begin
  Result := '';
  FS := TFileStream.Create(Path, fmOpenRead);
  try
    SetLength(Result, FS.Size);
    if FS.Size > 0 then
      FS.Read(Result[1], FS.Size);
  finally
    FS.Free;
  end;
end;

function SA(const S: array of string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(S));
  for I := 0 to High(S) do
    Result[I] := S[I];
end;

procedure CollectLines;
begin
  Lines := nil;
  while FI.TryNextLine(Line) do
  begin
    SetLength(Lines, Length(Lines) + 1);
    Lines[High(Lines)] := Line;
  end;
end;

procedure CheckLines(const Expected: string; const What: string);
var
  Got: string;
  I: Integer;
begin
  Got := '';
  for I := 0 to High(Lines) do
    Got := Got + Lines[I] + '|';
  CheckStr(Expected, Got, What);
end;


{ sys.stdin with this text }
procedure SetStdin(const Text: string);
var
  Data: TByteArray = nil;
begin
  SetLength(Data, Length(Text));
  if Text <> '' then
    Move(Text[1], Data[0], Length(Text));
  Sys.SysStdin := TTextIOWrapper.Create(TBytesIO.Create(Data), 'utf-8');
end;

procedure RestoreStdin;
begin
  Sys.SysStdin.Free;
  Sys.SysStdin := Sys.SysStdin0;
end;

{$I fileinput_goldens.inc}

function FiSplit(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

function FiBool(B: Boolean): string;
begin
  if B then Result := 'True' else Result := 'False';
end;

{ CPython 3.12.13 goldens (src/fileinput_goldens.py): scripted
  FileInput sessions over files with mixed newlines, '-' stdin and
  missing files, run in the case directory. }
procedure TestGoldens;
var
  I, J, K: Integer;
  Dir, OldDir, Got, Op, R: string;
  Contents, Files, Ops: TStringArray;
  G: TFileInput;
  B: TByteArray;
  FS: TFileStream;
begin
  OldDir := GetCurrentDir;
  Dir := IncludeTrailingPathDelimiter(GetTempDir) + 'pytypes_fileinput_goldens';
  ForceDirectories(Dir);
  for I := 0 to FiGoldenCount - 1 do
  begin
    SetCurrentDir(Dir);
    Contents := FiSplit(FiGoldenContents[I], #1);
    for J := 0 to High(Contents) do
    begin
      FS := TFileStream.Create(Format('f%d.txt', [J]), fmCreate);
      try
        if Contents[J] <> '' then
          FS.WriteBuffer(Contents[J][1], Length(Contents[J]));
      finally
        FS.Free;
      end;
    end;
    SetStdin(FiGoldenStdin[I]);
    Files := FiSplit(FiGoldenFiles[I], #1);
    Ops := FiSplit(FiGoldenOps[I], #1);
    Got := '';
    G := TFileInput.Create(Files, False, '', FiGoldenModes[I], nil,
      'utf-8');
    try
      for J := 0 to High(Ops) do
      begin
        Op := Ops[J];
        try
          if Op = 'readline' then
          begin
            if FiGoldenModes[I] = 'rb' then
            begin
              B := G.ReadlineBytes;
              SetLength(R, Length(B));
              for K := 0 to High(B) do
                R[K + 1] := Char(B[K]);
            end
            else
              R := G.Readline;
          end
          else if Op = 'nextfile' then
          begin
            G.NextFile;
            R := 'None';
          end
          else if Op = 'filename' then
          begin
            if G.FilenameIsNone then R := 'None' else R := G.Filename;
          end
          else if Op = 'lineno' then
            R := IntToStr(G.Lineno)
          else if Op = 'filelineno' then
            R := IntToStr(G.FileLineno)
          else if Op = 'isfirstline' then
            R := FiBool(G.IsFirstLine)
          else
            R := FiBool(G.IsStdin);
        except
          on E: EPyOSError do
            R := 'OSError ' + E.Message;
        end;
        if J > 0 then
          Got := Got + #2;
        Got := Got + Op + ' ' + R;
      end;
      G.Close;
    finally
      G.Free;
      RestoreStdin;
    end;
    for J := 0 to High(Contents) do
      DeleteFile(Format('f%d.txt', [J]));
    SetCurrentDir(OldDir);
    CheckStr(FiGoldenExpected[I], Got, Format('golden %d', [I]));
  end;
  RemoveDir(Dir);
end;

{$I fileinput_files_goldens.inc}

function ErrorText(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName
  else
    Result := StringReplace(E.ClassName, 'ECodecs', '', []);
  Result := '!' + Result + ': ' + E.Message;
{$IFDEF WINDOWS}
  { the goldens have the text of Linux }
  Result := StringReplace(Result, '[WinError 2] The system cannot find the ' +
    'file specified', '[Errno 2] No such file or directory', []);
{$ENDIF}
end;

{ the bytes of a file that was written as text, with the line ends of
  Linux: Python writes those of the system, which are two characters on
  Windows }
function UnixLines(const Data: TByteArray; const Encoding: string):
  TByteArray;
{$IFDEF WINDOWS}
var
  Text, EndOfLine: string;
begin
  SetString(Text, PChar(Data), Length(Data));
  EndOfLine := #13#10;
  if Copy(Encoding, 1, 6) = 'utf-16' then
    EndOfLine := #13#0#10#0;
  Result := PyIO.BytesOf(StringReplace(Text, EndOfLine,
    Copy(EndOfLine, Length(EndOfLine) div 2 + 1, 2), [rfReplaceAll]));
end;
{$ELSE}
begin
  Result := Data;
end;
{$ENDIF}

function HexOf(const Data: TByteArray): string;
var
  B: Byte;
begin
  Result := '';
  for B in Data do
    Result := Result + LowerCase(HexStr(B, 2));
end;

function ReadBytes(const Name: string): TByteArray;
var
  F: TBinaryIOBase;
begin
  F := PyIO.OpenBinary(Name);
  try
    Result := (F as TBufferedIOBase).Read;
  finally
    F.Free;
  end;
end;

{ one case of src/fileinput_files_goldens.py }
function RunFiles(const Text: string): string;
const
  BASES: array[0..4] of string = ('a.txt', 'b.gz', 'c.bz2', 'd.GZ', 'e');
  ENDS: array[0..2] of string = ('', '.bak', '.old');
var
  Part, Files: TStringArray;
  F: TFileInput;
  Hook: TOpenHook = nil;
  Saved: TTextIOBase;
  Out1: TBinaryIOBase;
  N: Integer;
  Line, Shown, Base, Last, AsText: string;
  Data: TByteArray;
  Binary, Inplace: Boolean;

  procedure Add(const S: string);
  begin
    if Result <> '' then
      Result := Result + #10;
    Result := Result + S;
  end;

begin
  Result := '';
  Part := Text.Split(['|']);
  Files := Part[0].Split([' ']);
  for N := 0 to High(Files) div 2 do
  begin
    Out1 := PyIO.OpenBinary(Files[2 * N], 'wb');
    Out1.Write(Binascii.Unhexlify(Files[2 * N + 1]));
    Out1.Free;
  end;
  Inplace := Part[2] = '1';
  Binary := Part[4] = 'rb';
  if Part[5] = 'compressed' then
    Hook := FileInput.HookCompressed
  else if Pos(',', Part[5]) > 0 then
    Hook := FileInput.HookEncoded(Part[5].Split([','])[0],
      Part[5].Split([','])[1])
  else if Part[5] <> '' then
    Hook := FileInput.HookEncoded(Part[5]);
  AsText := '';
  Saved := Sys.SysStdout;
  try
    F := TFileInput.Create(Part[1].Split([' ']), Inplace, Part[3], Part[4],
      Hook, Part[6], Part[7]);
  except
    on E: Exception do
      Exit(ErrorText(E));
  end;
  for N := 0 to 11 do
    try
      Line := F.Readline;
      if Binary then
        Shown := StringX.PythonReprBytes(Line)
      else
        Shown := StringX.PythonReprStr(Line);
      Add(Format('%s %d %d %s %s %s', [F.Filename, F.Lineno, F.FileLineno,
        FiBool(F.IsFirstLine), FiBool(F.HasOpenFile), Shown]));
      if Line = '' then
        Break;
      if Inplace and Binary then
        (F.InplaceOutput as TBinaryIOBase).Write(
          PyIO.BytesOf(ReverseString(Line)))
      else if Inplace then
      begin
        Sys.SysStdout.Write(IntToStr(F.Lineno) + ': ' + Line);
        AsText := AsText + '|' + F.Filename + '|';
      end;
      if IntToStr(N) = Part[8] then
        F.NextFile;
    except
      on E: Exception do
        Add(ErrorText(E));
    end;
  try
    F.Close;
  except
    on E: Exception do
      Add(ErrorText(E));
  end;
  F.Free;
  Check(Sys.SysStdout = Saved, 'stdout is back');
  { in order }
  for Base in BASES do
    for Last in ENDS do
      if Os.OsAccess(Base + Last, Os.F_OK) then
      begin
        if Inplace then
        begin
          Data := ReadBytes(Base + Last);
          if Pos('|' + Base + Last + '|', AsText) > 0 then
            Data := UnixLines(Data, Part[6]);
          Add(Base + Last + ' ' + HexOf(Data));
        end;
        Os.OsUnlink(Base + Last);
      end;
  Check(Length(Os.OsListdir('.')) = 0, 'no other file');
end;

procedure TestFiles;
var
  Old, Dir: string;
  I: Integer;
begin
  Old := GetCurrentDir;
  Dir := Tempfile.MkDTemp;
  SetCurrentDir(Dir);
  for I := 0 to High(FILE_CASES) do
    CheckStr(FILE_CASES[I, 1], RunFiles(FILE_CASES[I, 0]),
      'files ' + FILE_CASES[I, 0]);
  SetCurrentDir(Old);
  RemoveDir(Dir);
end;

{ the loop, the functions and the command line }
procedure TestLoop;
var
  F: TFileInput;
  Text: string;
  Got: TStringIO;
  Saved: TTextIOBase;
begin
  F := FileInput.FIInput([P1, P2]);
  Text := '';
  for Line in F do
    Text := Text + IntToStr(FILineno) + Trim(Line) + ' ';
  CheckStr('1a1 2a2 3a3 4b1 5b2 ', Text, 'for loop');
  F.Free;
  Text := '';
  try
    FIFileno;
  except
    on E: EPyRuntimeError do
      Text := E.Message;
  end;
  CheckStr('no active input()', Text, 'a freed object is not active');
  Saved := Sys.SysStdout;
  Got := TStringIO.Create;
  Sys.SysStdout := Got;
  try
    FileInput.Demo([P1, P2]);
    CheckStr(Format('1: %s[1]* a1'#10'2: %0:s[2] a2'#10'3: %0:s[3] a3'#10 +
      '4: %1:s[1]* b1'#10'5: %1:s[2] b2'#10'5: %1:s[2]'#10, [P1, P2]),
      Got.GetValue, 'command line');
  finally
    Sys.SysStdout := Saved;
    Got.Free;
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;
  Scratch := IncludeTrailingPathDelimiter(GetTempDir) + 'fpc_fileinput_test';
  ForceDirectories(Scratch);
  P1 := Scratch + '/a.txt';
  P2 := Scratch + '/b.txt';
  P3 := Scratch + '/empty.txt';
  WriteTextFile(P1, 'a1' + #10 + 'a2' + #10 + 'a3' + #10);
  WriteTextFile(P2, 'b1' + #10 + 'b2');
  WriteTextFile(P3, '');

  { no active state }
  ResetCatch;
  try FIFilename;
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  Check(Caught, 'no active filename raises golden');
  CheckStr('EPyRuntimeError', EClass, 'no active class golden');
  CheckStr('no active input()', EMsg, 'no active msg golden');

  { iteration over three files incl empty }
  FI := TFileInput.Create(SA([P1, P3, P2]));
  Check(FI.FilenameIsNone, 'before filename none golden');
  CheckStr('', FI.Filename, 'before filename empty golden');
  Check(FI.Lineno = 0, 'before lineno golden');
  Check(FI.FileLineno = 0, 'before filelineno golden');
  Check(not FI.IsFirstLine, 'before isfirstline golden');
  Check(not FI.IsStdin, 'before isstdin golden');
  Check(FI.Fileno = -1, 'before fileno golden');
  CollectLines;
  CheckLines('a1' + #10 + '|a2' + #10 + '|a3' + #10 + '|b1' + #10 + '|b2|',
    'iter lines golden');
  CheckStr(P2, FI.Filename, 'after filename golden');
  Check(FI.Lineno = 5, 'after lineno golden');
  Check(FI.FileLineno = 2, 'after filelineno golden');
  Check(not FI.IsFirstLine, 'after isfirstline golden');
  FI.NextFile;
  CheckStr(P2, FI.Filename, 'nextfile after end golden');
  FI.Close;
  FI.Free;

  { nextfile skip }
  FI := TFileInput.Create(SA([P1, P2]));
  CheckStr('a1' + #10, FI.Readline, 'nf first golden');
  FI.NextFile;
  CheckStr(P1, FI.Filename, 'nf filename unchanged golden');
  Check(FI.Lineno = 1, 'nf lineno golden');
  CheckStr('b1' + #10, FI.Readline, 'nf second golden');
  CheckStr(P2, FI.Filename, 'nf second filename golden');
  Check(FI.Lineno = 2, 'nf cumulative golden');
  Check(FI.FileLineno = 1, 'nf filelineno golden');
  Check(FI.IsFirstLine, 'nf isfirstline golden');
  FI.Close;
  FI.Free;

  { stdin mix via injected stream }
  SetStdin('s1' + #10 + 's2' + #10);
  FI := TFileInput.Create(SA(['-', P1]));
  CollectLines;
  CheckLines('s1' + #10 + '|s2' + #10 + '|a1' + #10 + '|a2' + #10 + '|a3' + #10 + '|',
    'stdin mix golden');
  CheckStr(P1, FI.Filename, 'stdin mix end filename golden');
  FI.Close;
  FI.Free;
  RestoreStdin;

  { stdin '<stdin>' name + isstdin during }
  SetStdin('only' + #10);
  FI := TFileInput.Create(SA(['-']));
  CheckStr('only' + #10, FI.Readline, 'stdin line golden');
  CheckStr('<stdin>', FI.Filename, 'stdin name golden');
  Check(FI.IsStdin, 'stdin isstdin golden');
  FI.Close;
  FI.Free;
  RestoreStdin;

  { missing file }
  ResetCatch;
  FI := TFileInput.Create(SA([Scratch + '/nope.txt']));
  try FI.Readline;
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  Check(Caught, 'missing raises golden');
  CheckStr('EPyFileNotFoundError', EClass, 'missing class golden');
  { CPython shows repr(path): backslashes doubled on Windows }
  CheckStr('[Errno 2] No such file or directory: ''' +
    StringReplace(Scratch + '/nope.txt', '\', '\\', [rfReplaceAll]) +
    '''', EMsg, 'missing msg golden');
  FI.Close;
  FI.Free;

  { mode validation }
  ResetCatch;
  try FI := TFileInput.Create(SA([P1]), False, '', 'w');
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  Check(Caught, 'bad mode raises golden');
  CheckStr('EPyValueError', EClass, 'bad mode class golden');
  CheckStr('FileInput opening mode must be ''r'' or ''rb''', EMsg, 'bad mode msg golden');

  { binary mode }
  FI := TFileInput.Create(SA([P1]), False, '', 'rb');
  CheckStr('a1' + #10, FI.Readline, 'binary readline golden');
  FI.Close;
  FI.Free;

  { CRLF translation }
  WriteTextFile(Scratch + '/crlf.txt', 'x' + #13 + #10 + 'y' + #13 + 'z' + #10 + 'last');
  FI := TFileInput.Create(SA([Scratch + '/crlf.txt']));
  CollectLines;
  CheckLines('x' + #10 + '|y' + #10 + '|z' + #10 + '|last|', 'crlf golden');
  FI.Close;
  FI.Free;

  { module state }
  FI := FIInput(SA([P1, P2]));
  CheckStr('a1' + #10, FI.Readline, 'module first golden');
  CheckStr(P1, FIFilename, 'module filename golden');
  Check(FILineno = 1, 'module lineno golden');
  ResetCatch;
  try FIInput(SA([P1]));
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  Check(Caught, 'double active raises golden');
  CheckStr('input() already active', EMsg, 'double active msg golden');
  CheckStr('a2' + #10, FI.Readline, 'module second golden');
  FIClose;
  ResetCatch;
  try FILineno;
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('no active input()', EMsg, 'module after close golden');
  FI.Free;

  { inplace default backup deleted }
  WriteTextFile(Scratch + '/inplace.txt', 'keep1' + #10 + 'keep2' + #10);
  FI := TFileInput.Create(SA([Scratch + '/inplace.txt']), True);
  while FI.TryNextLine(Line) do
  begin
    Line := UpperCase(Line);
    Sys.SysStdout.Write(Line);
  end;
  FI.Close;
  CheckStr('KEEP1' + LineEnding + 'KEEP2' + LineEnding,
    ReadTextFile(Scratch + '/inplace.txt'), 'inplace result golden');
  Check(not FileExists(Scratch + '/inplace.txt.bak'),
    'inplace backup deleted golden');
  FI.Free;

  { inplace with backup suffix kept }
  WriteTextFile(Scratch + '/inplace2.txt', 'data' + #10);
  FI := TFileInput.Create(SA([Scratch + '/inplace2.txt']), True, '.orig');
  while FI.TryNextLine(Line) do
  begin
    Line := 'X' + Line;
    Sys.SysStdout.Write(Line);
  end;
  FI.Close;
  CheckStr('Xdata' + LineEnding, ReadTextFile(Scratch + '/inplace2.txt'),
    'inplace2 result golden');
  CheckStr('data' + #10, ReadTextFile(Scratch + '/inplace2.txt.orig'),
    'inplace2 backup golden');
  FI.Free;

  { empty file list defaults to stdin }
  SetStdin('via-stdin' + #10);
  FI := TFileInput.Create(SA([]));
  CheckStr('via-stdin' + #10, FI.Readline, 'default stdin golden');
  FI.Close;
  FI.Free;
  RestoreStdin;

  TestGoldens;
  TestFiles;
  TestLoop;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
