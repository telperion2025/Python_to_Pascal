program test_FileCmp;

{ Console test runner for FileCmp. Goldens from real
  CPython 3.12 filecmp (probed 2026-12-11) on an identical
  directory scenario (same names, contents, sizes and
  mtimes). Exits 0 on success, 1 on failure.
  TestGoldens replays src/filecmp_goldens.py (CPython 3.12.13): 600
  random left/right tree pairs, report_full_closure() text and
  cmp(shallow True/False); UNIX hosts (mtimes set with utime). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}BaseUnix,{$ENDIF}
  SysUtils, Classes, PyTypes, TestKit, FileCmp, Tempfile,
  DateUtils, GetOptX, PyIO, StringX, Sys;

var
  A, B, Scratch: string;
  DC, SD: TDircmp;
  Same, Diff, Funny: TStringArray;
  EMsg, EClass: string;
  Caught: Boolean;
  FixedTime: TDateTime;
  EpochSec: Double;

procedure ResetCatch;
begin
  EMsg := '';
  EClass := '';
  Caught := False;
end;

procedure WriteTimed(const Path, Content: string);
var
  SL: TStringList;
  Y, Mo, D, H, Mi, S, Ms: Word;
  Dos: LongInt;
begin
  ForceDirectories(ExtractFilePath(Path));
  SL := TStringList.Create;
  try
    SL.Add(Content);
    SL.SaveToFile(Path);
  finally
    SL.Free;
  end;
  DecodeDateTime(FixedTime, Y, Mo, D, H, Mi, S, Ms);
  Dos := (LongInt(Y - 1980) shl 25) or (LongInt(Mo) shl 21) or
    (LongInt(D) shl 16) or (LongInt(H) shl 11) or
    (LongInt(Mi) shl 5) or LongInt(S div 2);
  FileSetDate(Path, Dos);
end;

procedure CheckCmp(const F1, F2: string; Shallow: Boolean;
  Expected: Boolean; const What: string);
begin
  CheckBool(Expected, Cmp(F1, F2, Shallow), What);
end;


{$IFDEF UNIX}
{$I filecmp_goldens.inc}

procedure GWriteFile(const Path, Content: string; Mtime: Int64);
var
  FS: TFileStream;
  T: TUTimBuf;
begin
  ForceDirectories(ExtractFileDir(Path));
  FS := TFileStream.Create(Path, fmCreate);
  try
    if Content <> '' then
      FS.WriteBuffer(Content[1], Length(Content));
  finally
    FS.Free;
  end;
  T.actime := Mtime;
  T.modtime := Mtime;
  FpUtime(Path, @T);
end;

procedure GDeleteTree(const Dir: string);
var
  SR: TSearchRec;
begin
  if FindFirst(Dir + '/*', faAnyFile, SR) = 0 then
  begin
    repeat
      if (SR.Name <> '.') and (SR.Name <> '..') then
      begin
        if (SR.Attr and faDirectory) <> 0 then
          GDeleteTree(Dir + '/' + SR.Name)
        else
          DeleteFile(Dir + '/' + SR.Name);
      end;
    until FindNext(SR) <> 0;
    FindClose(SR);
  end;
  RemoveDir(Dir);
end;

function GSplit(const S: string; Sep: Char): TStringArray;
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

function GOptList(const S: string): TStringArray;
begin
  if S = '' then
    Result := nil
  else
    Result := GSplit(S, ',');
end;

procedure TestGoldens;
var
  GRoot, L, R, Side, Got, Opt0, Opt1, N: string;
  Lines, Parts, Opts, Ign, Hide: TStringArray;
  I, J: Integer;
  G: TDircmp;
  St1, St2: Stat;
begin
  GRoot := IncludeTrailingPathDelimiter(GetTempDir) + 'pytypes_filecmp_goldens';
  for I := 0 to FcGoldenCount - 1 do
  begin
    GDeleteTree(GRoot);
    ForceDirectories(GRoot + '/l');
    ForceDirectories(GRoot + '/r');
    Lines := GSplit(FcGoldenSpecs[I], #10);
    for J := 0 to High(Lines) do
    begin
      if Lines[J] = '' then
        Continue;
      if Lines[J][1] = 'L' then Side := '/l/' else Side := '/r/';
      Parts := GSplit(Copy(Lines[J], 2, Length(Lines[J])), #9);
      if Length(Parts) = 1 then
        ForceDirectories(GRoot + Side + Parts[0])
      else
        GWriteFile(GRoot + Side + Parts[0],
          FcContents[StrToInt(Parts[2])], StrToInt64(Parts[1]));
    end;
    Opts := GSplit(FcGoldenOpts[I], '|');
    Opt0 := Opts[0];
    Opt1 := Opts[1];
    ClearCache;
    L := GRoot + '/l';
    R := GRoot + '/r';
    if (Opt0 = '-') and (Opt1 = '-') then
      G := TDircmp.Create(L, R)
    else
    begin
      if Opt0 = '-' then Ign := DefaultIgnoresList else Ign := GOptList(Opt0);
      if Opt1 = '-' then
      begin
        SetLength(Hide, 2);
        Hide[0] := '.';
        Hide[1] := '..';
      end
      else
        Hide := GOptList(Opt1);
      G := TDircmp.CreateWith(L, R, Ign, Hide);
    end;
    try
      Got := StringReplace(G.ReportFullClosureText, GRoot, '@', [rfReplaceAll]);
    finally
      G.Free;
    end;
    { cmp over top-level names that are regular files on both sides }
    for J := 0 to High(Lines) do
    begin
      if (Lines[J] = '') or (Lines[J][1] <> 'L') then
        Continue;
      Parts := GSplit(Copy(Lines[J], 2, Length(Lines[J])), #9);
      N := Parts[0];
      if (Pos('/', N) > 0) then
        Continue;
      if (FpStat(L + '/' + N, St1) = 0) and (FpStat(R + '/' + N, St2) = 0) and
         FpS_ISREG(St1.st_mode) and FpS_ISREG(St2.st_mode) then
        Got := Got + #10 + Format('cmp %s %d %d', [N,
          Ord(Cmp(L + '/' + N, R + '/' + N)),
          Ord(Cmp(L + '/' + N, R + '/' + N, False))]);
    end;
    CheckStr(FcGoldenExpected[I], Got, Format('golden %d', [I]));
  end;
  GDeleteTree(GRoot);
end;
{$ENDIF}

type
  { a subclass makes its own kind for the folders below }
  TMyDircmp = class(TDircmp)
  end;

{ what the reports print, and the command line }
procedure TestPrinted;
var
  Saved: TTextIOBase;
  Got: TStringIO;
  Mine: TMyDircmp;

  procedure CheckPrinted(const Expected, What: string);
  begin
    CheckStr(Expected, Got.GetValue, What);
    Got.Seek(0);
    Got.Truncate;
  end;

begin
  Saved := Sys.SysStdout;
  Got := TStringIO.Create;
  Sys.SysStdout := Got;
  Mine := TMyDircmp.Create(A, B);
  try
    CheckStr('TMyDircmp', Mine.Subdir('sub').ClassName, 'class below');
    Mine.Phase4Closure;
    CheckStr('TMyDircmp', Mine.Subdir('sub').ClassName, 'class again');
    CheckInt(8, Length(Mine.Ignore), 'ignore');
    CheckStrArray(['.', '..'], Mine.Hide, 'hide');
    Mine.Report;
    CheckPrinted(Mine.ReportText, 'report printed');
    Mine.ReportPartialClosure;
    CheckPrinted(Mine.ReportPartialClosureText, 'partial closure printed');
    Mine.ReportFullClosure;
    CheckPrinted(Mine.ReportFullClosureText, 'full closure printed');
    FileCmp.Demo([A, B]);
    CheckPrinted(Mine.ReportText, 'demo');
    FileCmp.Demo(['-r', A, B]);
    CheckPrinted(Mine.ReportFullClosureText, 'demo -r');
    ResetCatch;
    try
      FileCmp.Demo([A]);
    except on Ex: EGetoptError do
      EMsg := Ex.Message;
    end;
    CheckStr('need exactly two args', EMsg, 'demo with one argument');
  finally
    Mine.Free;
    Sys.SysStdout := Saved;
    Got.Free;
  end;
end;

begin
  EpochSec := 1700000000;
  FixedTime := 25569.0 + EpochSec / 86400.0;
  Scratch := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_filecmp_test';
  A := IncludeTrailingPathDelimiter(Scratch) + 'a';
  B := IncludeTrailingPathDelimiter(Scratch) + 'b';
  ForceDirectories(A);
  ForceDirectories(B);

  WriteTimed(A + '/same.txt', 'hello');
  WriteTimed(B + '/same.txt', 'hello');
  WriteTimed(A + '/diff.txt', 'one');
  WriteTimed(B + '/diff.txt', 'two');
  WriteTimed(A + '/only_a.txt', 'a');
  WriteTimed(B + '/only_b.txt', 'b');
  WriteTimed(A + '/sub/inner.txt', 'inner');
  WriteTimed(B + '/sub/inner.txt', 'inner');
  WriteTimed(A + '/sub/only.txt', 'x');
  ForceDirectories(A + '/__pycache__');

  CheckCmp(A + '/same.txt', B + '/same.txt', True, True,
    'cmp same shallow golden');
  CheckCmp(A + '/diff.txt', B + '/diff.txt', True, True,
    'cmp diff same-sig shallow golden');
  CheckCmp(A + '/diff.txt', B + '/diff.txt', False, False,
    'cmp diff deep golden');
  CheckCmp(A, B, True, False, 'cmp dirs golden');

  ResetCatch;
  try
    Cmp(A + '/nope.txt', B + '/same.txt', True);
  except on Ex: Exception do
    begin Caught := True; EMsg := Ex.Message; EClass := Ex.ClassName; end; end;
  Check(Caught, 'cmp missing raises');
  CheckStr('EPyFileNotFoundError', EClass, 'cmp missing class');
  CheckStr({$IFDEF WINDOWS}'[WinError 2] The system cannot find the ' +
    'file specified: '{$ELSE}'[Errno 2] No such file or directory: '{$ENDIF}
    + StringX.PythonReprStr(A + '/nope.txt'), EMsg, 'cmp missing msg golden');

  CmpFiles(A, B, ['same.txt', 'diff.txt', 'only_a.txt'], True,
    Same, Diff, Funny);
  CheckStrArray(['same.txt', 'diff.txt'], Same,
    'cmpfiles same golden');
  CheckStrArray(TStringArray(nil), Diff, 'cmpfiles diff golden');
  CheckStrArray(['only_a.txt'], Funny, 'cmpfiles funny golden');

  CheckStrArray(['RCS', 'CVS', 'tags', '.git', '.hg', '.bzr',
    '_darcs', '__pycache__'], DefaultIgnoresList,
    'default ignores golden');

  DC := TDircmp.Create(A, B);
  CheckStrArray(['diff.txt', 'only_a.txt', 'same.txt', 'sub'],
    DC.LeftList, 'left_list golden');
  CheckStrArray(['diff.txt', 'only_b.txt', 'same.txt', 'sub'],
    DC.RightList, 'right_list golden');
  CheckStrArray(['diff.txt', 'same.txt', 'sub'], DC.Common,
    'common golden');
  CheckStrArray(['only_a.txt'], DC.LeftOnly, 'left_only golden');
  CheckStrArray(['only_b.txt'], DC.RightOnly, 'right_only golden');
  CheckStrArray(['sub'], DC.CommonDirs, 'common_dirs golden');
  CheckStrArray(['diff.txt', 'same.txt'], DC.CommonFiles,
    'common_files golden');
  CheckStrArray(TStringArray(nil), DC.CommonFunny,
    'common_funny golden');
  CheckStrArray(['diff.txt', 'same.txt'], DC.SameFiles,
    'same_files golden');
  CheckStrArray(TStringArray(nil), DC.DiffFiles,
    'diff_files golden');
  CheckStrArray(TStringArray(nil), DC.FunnyFiles,
    'funny_files golden');

  CheckStr('diff ' + A + ' ' + B + #10 +
    'Only in ' + A + ' : [''only_a.txt'']' + #10 +
    'Only in ' + B + ' : [''only_b.txt'']' + #10 +
    'Identical files : [''diff.txt'', ''same.txt'']' + #10 +
    'Common subdirectories : [''sub'']' + #10,
    DC.ReportText, 'report golden');

  CheckStrArray(['sub'], DC.SubdirNames, 'subdir names golden');
  SD := DC.Subdir('sub');
  Check(SD <> nil, 'subdir exists golden');
  CheckStrArray(['inner.txt'], SD.Common, 'subdir common golden');
  CheckStrArray(['only.txt'], SD.LeftOnly,
    'subdir left_only golden');
  Check(DC.Subdir('missing') = nil, 'subdir missing nil');

  CheckStr('diff ' + A + ' ' + B + #10 +
    'Only in ' + A + ' : [''only_a.txt'']' + #10 +
    'Only in ' + B + ' : [''only_b.txt'']' + #10 +
    'Identical files : [''diff.txt'', ''same.txt'']' + #10 +
    'Common subdirectories : [''sub'']' + #10 + #10 +
    'diff ' + A + PathDelim + 'sub ' + B + PathDelim + 'sub' + #10 +
    'Only in ' + A + PathDelim + 'sub : [''only.txt'']' + #10 +
    'Identical files : [''inner.txt'']' + #10,
    DC.ReportFullClosureText, 'full closure golden');
  DC.Free;

  {$IFDEF UNIX}
  { a control character in a name is shown with two digits }
  WriteTimed(A + '_ctl/'#1'x', 'x');
  ForceDirectories(B + '_ctl');
  DC := FileCmp.TDircmp.Create(A + '_ctl', B + '_ctl');
  CheckStr('diff ' + A + '_ctl ' + B + '_ctl'#10'Only in ' + A +
    '_ctl : [''\x01x'']'#10, DC.ReportText, 'control character in a name');
  DC.Free;

  { links to nothing are listed, as by os.listdir (CPython 3.12.13) }
  ForceDirectories(A + '_dead');
  WriteTimed(B + '_dead/file', 'x');
  FpSymlink('nowhere', PChar(A + '_dead/one'));
  FpSymlink('nowhere', PChar(A + '_dead/both'));
  FpSymlink('nowhere', PChar(A + '_dead/file'));
  FpSymlink('nowhere', PChar(B + '_dead/both'));
  FpSymlink('nowhere', PChar(B + '_dead/two'));
  DC := FileCmp.TDircmp.Create(A + '_dead', B + '_dead');
  CheckStr('diff ' + A + '_dead ' + B + '_dead'#10'Only in ' + A +
    '_dead : [''one'']'#10'Only in ' + B + '_dead : [''two'']'#10 +
    'Common funny cases : [''both'', ''file'']'#10, DC.ReportText,
    'links to nothing');
  DC.Free;
  {$ENDIF}

  { cache semantics: same stat signature returns cached
    outcome until clear_cache (CPython filecmp behavior) }
  ClearCache;
  CheckCmp(A + '/diff.txt', B + '/diff.txt', False, False,
    'cache prime deep golden');
  WriteTimed(B + '/diff.txt', 'one');
  CheckCmp(A + '/diff.txt', B + '/diff.txt', False, False,
    'cache stale outcome golden');
  ClearCache;
  CheckCmp(A + '/diff.txt', B + '/diff.txt', False, True,
    'cache cleared recomputes golden');

  { a missing folder is no error until a list is needed, and then it is one
    each time }
  DC := FileCmp.TDircmp.Create(A + '/nope', B);
  CheckStr(A + '/nope', DC.Left, 'left of a missing folder');
  ResetCatch;
  try
    DC.Common;
  except on Ex: Exception do
    begin Caught := True; EClass := Ex.ClassName; end; end;
  CheckStr('EPyFileNotFoundError', EClass, 'dircmp missing class');
  ResetCatch;
  try
    DC.LeftList;
  except on Ex: Exception do
    begin Caught := True; EClass := Ex.ClassName; end; end;
  CheckStr('EPyFileNotFoundError', EClass, 'dircmp missing again');
  DC.Free;
  TestPrinted;

  {$IFDEF UNIX}
  TestGoldens;
  {$ENDIF}

  if TestFinish <> 0 then
    Halt(1);
end.
