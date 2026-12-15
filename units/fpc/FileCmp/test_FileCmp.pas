program test_FileCmp;

{ Console test runner for FileCmp. Goldens from real
  CPython 3.12 filecmp (probed 2026-12-11) on an identical
  directory scenario (same names, contents, sizes and
  mtimes). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, FileCmp, Tempfile,
  DateUtils;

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
  CheckStr('EFileCmpError', EClass, 'cmp missing class');
  CheckStr(Format('[Errno 2] No such file or directory: ''%s''',
    [A + '/nope.txt']), EMsg, 'cmp missing msg golden');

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

  { missing directory raises from constructor (documented
    eager-phase deviation from CPython laziness) }
  ResetCatch;
  try
    DC := TDircmp.Create(A + '/nope', B);
  except on Ex: Exception do
    begin Caught := True; EClass := Ex.ClassName; end; end;
  Check(Caught, 'dircmp missing raises golden');
  CheckStr('EFileCmpError', EClass, 'dircmp missing class');

  if TestFinish <> 0 then
    Halt(1);
end.
