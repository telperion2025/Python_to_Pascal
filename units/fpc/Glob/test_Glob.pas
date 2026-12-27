program test_Glob;

{ Console test runner for Glob. Goldens from real CPython 3.12 glob
  (root_dir semantics verified on an identical temp tree, 2026-12-10).
  Results compared as sorted sets (CPython order is scandir order).
  TestGoldens replays src/glob_goldens.py (CPython 3.12.13) over the
  same tree on POSIX hosts; the goldens are posix-flavoured.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Os, Classes, Glob {$IFDEF UNIX}, BaseUnix {$ENDIF};

var
  PassCount, FailCount: Integer;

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

function SortedJoin(const A: TStringArray): string;
var
  B: TStringArray;
  I, J: Integer;
  Tmp: string;
begin
  B := Copy(A);
  for I := 0 to High(B) do
    for J := I + 1 to High(B) do
      if B[J] < B[I] then
      begin
        Tmp := B[I];
        B[I] := B[J];
        B[J] := Tmp;
      end;
  Result := '';
  for I := 0 to High(B) do
  begin
    if I > 0 then
      Result := Result + ',';
    Result := Result + B[I];
  end;
end;

procedure CheckGlob(const ExpectedJoined: string; const Actual: TStringArray;
  const What: string);
begin
  Check(SortedJoin(Actual) = ExpectedJoined,
    What + Format(' (expected [%s], got [%s])', [ExpectedJoined, SortedJoin(Actual)]));
end;

procedure Touch(const Path: string);
var
  FS: TFileStream;
begin
  FS := TFileStream.Create(Path, fmCreate);
  FS.Free;
end;

{$I glob_goldens.inc}

function SortedLines(const A: TStringArray): string;
var
  B: TStringArray;
  I, J: Integer;
  Tmp: string;
begin
  B := Copy(A);
  for I := 1 to High(B) do
  begin
    Tmp := B[I];
    J := I - 1;
    while (J >= 0) and (B[J] > Tmp) do
    begin
      B[J + 1] := B[J];
      Dec(J);
    end;
    B[J + 1] := Tmp;
  end;
  Result := '';
  for I := 0 to High(B) do
  begin
    if I > 0 then
      Result := Result + #10;
    Result := Result + B[I];
  end;
end;

procedure TestGoldens;
var
  GRoot, E, Flags, Pat, Got: string;
  I, T, Fd: Integer;
begin
  GRoot := IncludeTrailingPathDelimiter(GetTempDir) + 'pytypes_glob_goldens';
  ForceDirectories(GRoot);
  for I := 0 to GlobTreeCount - 1 do
  begin
    E := GlobTree[I];
    if E[Length(E)] = '/' then
      ForceDirectories(GRoot + '/' + E)
    else
      Touch(GRoot + '/' + E);
  end;
  Fd := Os.OsOpen(GRoot, O_RDONLY);
  for I := 0 to GlobCaseCount - 1 do
  begin
    T := Pos(#9, GlobCases[I]);
    Flags := Copy(GlobCases[I], 1, T - 1);
    Pat := Copy(GlobCases[I], T + 1, Length(GlobCases[I]));
    if Flags = 'E' then
      Got := Glob.GlobEscape(Pat)
    else if Flags[1] = 'A' then
      Got := StringReplace(SortedLines(Glob.Glob(GRoot + '/' + Pat, '',
        Flags[2] = 'R')), GRoot, '@', [rfReplaceAll])
    else
    begin
      Got := SortedLines(Glob.Glob(Pat, GRoot, Flags[1] = 'R',
        Flags[2] = 'H'));
      Check(SortedLines(Glob.Glob(Pat, '', Flags[1] = 'R', Flags[2] = 'H',
        Fd)) = Got, Format('golden %d with dir_fd', [I]));
    end;
    Check(Got = GlobExpected[I], Format('golden %d %s [%s]: expected [%s], got [%s]',
      [I, Flags, Pat, GlobExpected[I], Got]));
  end;
  Os.OsClose(Fd);
  for I := GlobTreeCount - 1 downto 0 do
  begin
    E := GlobTree[I];
    if E[Length(E)] = '/' then
      RemoveDir(GRoot + '/' + Copy(E, 1, Length(E) - 1))
    else
      DeleteFile(GRoot + '/' + E);
  end;
  RemoveDir(GRoot);
end;

{$IFDEF UNIX}
{ a link to nothing is found, as glob uses lexists; from CPython 3.12.13 }
procedure TestDeadLinks;
var
  Dir: string;
begin
  Dir := IncludeTrailingPathDelimiter(GetTempDir) + 'glob_links_' +
    IntToStr(FpGetpid);
  ForceDirectories(Dir);
  FpSymlink('nowhere', PChar(Dir + '/dead'));
  FpSymlink('.', PChar(Dir + '/here'));
  CheckGlob('dead', Glob.Glob('dead', Dir), 'dead link');
  CheckGlob('', Glob.Glob('dead/', Dir), 'dead link with a slash');
  CheckGlob('dead', Glob.Glob('de*', Dir), 'dead link by pattern');
  CheckGlob('here/dead', Glob.Glob('here/dead', Dir), 'dead link in a link');
  CheckGlob('here/dead', Glob.Glob('here/de*', Dir),
    'dead link by pattern in a link');
  CheckGlob('', Glob.Glob('de*/', Dir), 'dead link as a folder');
  FpUnlink(Dir + '/dead');
  FpUnlink(Dir + '/here');
  RemoveDir(Dir);
end;
{$ENDIF}

var
  Root: string;
  Sep: Char;

begin
  PassCount := 0;
  FailCount := 0;
  Sep := '/';
  {$IFDEF WINDOWS}
  Sep := '\';
  {$ENDIF}

  Root := IncludeTrailingPathDelimiter(GetTempDir) + 'pytypes_glob_test';
  ForceDirectories(Root + Sep + 'sub' + Sep + 'deep');
  Touch(Root + Sep + 'a.txt');
  Touch(Root + Sep + 'b.py');
  Touch(Root + Sep + '.hidden');
  Touch(Root + Sep + 'sub' + Sep + 'c.txt');
  Touch(Root + Sep + 'sub' + Sep + 'deep' + Sep + 'd.txt');

  CheckGlob('a.txt,b.py,sub', Glob.Glob('*', Root), 'glob star');
  CheckGlob('a.txt', Glob.Glob('*.txt', Root), 'glob txt');
  CheckGlob('a.txt,b.py,sub,sub' + Sep + 'c.txt,sub' + Sep + 'deep,sub' + Sep + 'deep' + Sep + 'd.txt',
    Glob.Glob('**', Root, True), 'glob recursive starstar');
  CheckGlob('a.txt,sub' + Sep + 'c.txt,sub' + Sep + 'deep' + Sep + 'd.txt',
    Glob.Glob('**/*.txt', Root, True), 'glob recursive txt');
  CheckGlob('.hidden,a.txt,b.py,sub', Glob.Glob('*', Root, False, True),
    'glob include hidden');
  CheckGlob('sub' + Sep + 'c.txt,sub' + Sep + 'deep',
    Glob.Glob('sub/*', Root), 'glob sub star');
  CheckGlob('sub' + Sep, Glob.Glob('sub' + Sep, Root), 'glob dir only trailing slash');
  CheckGlob('a.txt', Glob.Glob('a.txt', Root), 'glob literal');
  CheckGlob('', Glob.Glob('zzz*', Root), 'glob no match');
  Check(Glob.GlobEscape('/x/*.txt') = '/x/[*].txt', 'glob escape star');
  Check(Glob.GlobEscape('a?b[c') = 'a[?]b[[]c', 'glob escape question bracket');

  { cleanup (best effort) }
  DeleteFile(Root + Sep + 'sub' + Sep + 'deep' + Sep + 'd.txt');
  DeleteFile(Root + Sep + 'sub' + Sep + 'c.txt');
  DeleteFile(Root + Sep + 'a.txt');
  DeleteFile(Root + Sep + 'b.py');
  DeleteFile(Root + Sep + '.hidden');
  RemoveDir(Root + Sep + 'sub' + Sep + 'deep');
  RemoveDir(Root + Sep + 'sub');
  RemoveDir(Root);

  {$IFNDEF WINDOWS}
  TestGoldens;
  TestDeadLinks;
  {$ENDIF}

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
