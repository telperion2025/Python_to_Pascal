program test_FileInput;

{ Console test runner for FileInput. Expected values from
  real CPython 3.12 fileinput probed 2026-12-12. Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, FileInput, Tempfile;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass, Scratch, P1, P2, P3: string;
  FI: TFileInput;
  MS: TMemoryStream;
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


{$IFDEF UNIX}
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
  StdinMS: TMemoryStream;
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
    StdinMS := TMemoryStream.Create;
    if FiGoldenStdin[I] <> '' then
      StdinMS.WriteBuffer(FiGoldenStdin[I][1], Length(FiGoldenStdin[I]));
    StdinMS.Position := 0;
    Files := FiSplit(FiGoldenFiles[I], #1);
    Ops := FiSplit(FiGoldenOps[I], #1);
    Got := '';
    G := TFileInput.Create(Files, False, '', FiGoldenModes[I], nil, StdinMS);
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
          on E: EFileInputOSError do
            R := 'OSError ' + E.Message;
        end;
        if J > 0 then
          Got := Got + #2;
        Got := Got + Op + ' ' + R;
      end;
      G.Close;
    finally
      G.Free;
      StdinMS.Free;
    end;
    for J := 0 to High(Contents) do
      DeleteFile(Format('f%d.txt', [J]));
    SetCurrentDir(OldDir);
    CheckStr(FiGoldenExpected[I], Got, Format('golden %d', [I]));
  end;
  RemoveDir(Dir);
end;
{$ENDIF}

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
  CheckStr('EFileInputRuntimeError', EClass, 'no active class golden');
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
  MS := TMemoryStream.Create;
  Line := 's1' + #10 + 's2' + #10;
  MS.Write(Line[1], Length(Line));
  MS.Position := 0;
  FI := TFileInput.Create(SA(['-', P1]), False, '', 'r', nil, MS);
  CollectLines;
  CheckLines('s1' + #10 + '|s2' + #10 + '|a1' + #10 + '|a2' + #10 + '|a3' + #10 + '|',
    'stdin mix golden');
  CheckStr(P1, FI.Filename, 'stdin mix end filename golden');
  FI.Close;
  FI.Free;
  MS.Free;

  { stdin '<stdin>' name + isstdin during }
  MS := TMemoryStream.Create;
  Line := 'only' + #10;
  MS.Write(Line[1], Length(Line));
  MS.Position := 0;
  FI := TFileInput.Create(SA(['-']), False, '', 'r', nil, MS);
  CheckStr('only' + #10, FI.Readline, 'stdin line golden');
  CheckStr('<stdin>', FI.Filename, 'stdin name golden');
  Check(FI.IsStdin, 'stdin isstdin golden');
  FI.Close;
  FI.Free;
  MS.Free;

  { missing file }
  ResetCatch;
  FI := TFileInput.Create(SA([Scratch + '/nope.txt']));
  try FI.Readline;
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  Check(Caught, 'missing raises golden');
  CheckStr('EFileInputOSError', EClass, 'missing class golden');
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
  CheckStr('EFileInputValueError', EClass, 'bad mode class golden');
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
    FI.InplaceOutput.Write(Line[1], Length(Line));
  end;
  FI.Close;
  CheckStr('KEEP1' + #10 + 'KEEP2' + #10,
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
    FI.InplaceOutput.Write(Line[1], Length(Line));
  end;
  FI.Close;
  CheckStr('Xdata' + #10, ReadTextFile(Scratch + '/inplace2.txt'),
    'inplace2 result golden');
  CheckStr('data' + #10, ReadTextFile(Scratch + '/inplace2.txt.orig'),
    'inplace2 backup golden');
  FI.Free;

  { empty file list defaults to stdin }
  MS := TMemoryStream.Create;
  Line := 'via-stdin' + #10;
  MS.Write(Line[1], Length(Line));
  MS.Position := 0;
  FI := TFileInput.Create(SA([]), False, '', 'r', nil, MS);
  CheckStr('via-stdin' + #10, FI.Readline, 'default stdin golden');
  FI.Close;
  FI.Free;
  MS.Free;

  {$IFDEF UNIX}
  TestGoldens;
  {$ENDIF}

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
