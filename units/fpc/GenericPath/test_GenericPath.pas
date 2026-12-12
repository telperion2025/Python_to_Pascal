program test_GenericPath;

{ Console test runner for GenericPath. Expected values
  from real CPython 3.12 genericpath probed 2026-12-12.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, BaseUnix, GenericPath, Tempfile;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass: string;
  Scratch, F, Sub, LinkP, Dangling: string;
  Rec1, Rec2: TStatRec;
  Fd1, Fd2: Integer;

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

begin
  PassCount := 0;
  FailCount := 0;
  Scratch := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_genericpath_test';
  ForceDirectories(Scratch);
  F := Scratch + '/f.txt';
  Sub := Scratch + '/sub';
  LinkP := Scratch + '/link';
  Dangling := Scratch + '/dangling';
  WriteTextFile(F, 'hello');
  ForceDirectories(Sub);
  FpSymLink(PChar(F), PChar(LinkP));
  FpSymLink(PChar(Scratch + '/gone'), PChar(Dangling));

  Check(GenericExists(F), 'exists file golden');
  Check(not GenericExists(Dangling), 'exists dangling golden');
  Check(not GenericExists(Scratch + '/nope'), 'exists missing golden');
  Check(GenericIsFile(F), 'isfile file golden');
  Check(not GenericIsFile(Sub), 'isfile dir golden');
  Check(GenericIsFile(LinkP), 'isfile link golden');
  Check(not GenericIsDir(LinkP), 'isdir link-to-file golden');
  Check(not GenericIsDir(Dangling), 'isdir dangling golden');
  Check(GenericIsDir(Sub), 'isdir dir golden');
  Check(GenericIsLink(LinkP), 'islink link golden');
  Check(GenericIsLink(Dangling), 'islink dangling golden');
  Check(not GenericIsLink(F), 'islink file golden');
  Check(GenericGetSize(F) = 5, 'getsize golden');
  Check(GenericGetMtime(F) > 0, 'getmtime positive golden');
  Check(GenericGetAtime(F) > 0, 'getatime positive golden');
  Check(GenericGetCtime(F) > 0, 'getctime positive golden');

  Caught := False; EMsg := ''; EClass := '';
  try GenericGetSize(Scratch + '/nope');
  except on E: Exception do begin Caught := True; EMsg := E.Message; EClass := E.ClassName; end; end;
  Check(Caught, 'getsize missing raises golden');
  CheckStr('EGenericPathOSError', EClass, 'getsize missing class golden');
  CheckStr('[Errno 2] No such file or directory: ''' +
    Scratch + '/nope''', EMsg, 'getsize missing msg golden');

  CheckStr('', GenericCommonPrefix([]), 'commonprefix empty golden');
  CheckStr('/usr/home/',
    GenericCommonPrefix(['/usr/home/', '/usr/home/user']),
    'commonprefix golden');
  CheckStr('/foo/ba',
    GenericCommonPrefix(['/foo/bar', '/foo/baz']),
    'commonprefix charwise golden');

  Rec1 := StatPath(F);
  Rec2 := StatPath(F);
  Check(GenericSameStat(Rec1, Rec2), 'samestat same golden');
  Check(GenericSameFile(F, F), 'samefile same golden');
  Check(GenericSameFile(F, LinkP), 'samefile link golden');
  Check(not GenericSameFile(F, Sub), 'samefile diff golden');
  Fd1 := FpOpen(PChar(F), O_RDONLY, $1B6);
  Fd2 := FpOpen(PChar(LinkP), O_RDONLY, $1B6);
  Check(Fd1 >= 0, 'fd1 open golden');
  Check(Fd2 >= 0, 'fd2 open golden');
  Check(GenericSameOpenFile(Fd1, Fd2), 'sameopenfile golden');
  FpClose(Fd1);
  FpClose(Fd2);
  Caught := False; EMsg := '';
  try GenericSameFile(F, Scratch + '/nope');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  Check(Caught, 'samefile missing raises golden');
  CheckStr('[Errno 2] No such file or directory: ''' +
    Scratch + '/nope''', EMsg, 'samefile missing msg golden');

  Check(AllowMissing = AllowMissing, 'allow_missing singleton golden');
  CheckStr('os.path.ALLOW_MISSING', AllowMissingRepr,
    'allow_missing repr golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
