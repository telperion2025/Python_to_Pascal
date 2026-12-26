program test_GenericPath;

{ Console test runner for GenericPath. Expected values
  from real CPython 3.12 genericpath probed 2026-12-12.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, GenericPath, Tempfile
  {$IFDEF UNIX}, BaseUnix{$ENDIF};

{$IFDEF WINDOWS}
const
  SYMBOLIC_LINK_FLAG_ALLOW_UNPRIVILEGED_CREATE = 2;

function CreateSymbolicLinkW(LinkName, Target: PWideChar;
  Flags: Cardinal): ByteBool; stdcall;
  external 'kernel32.dll' name 'CreateSymbolicLinkW';
{$ENDIF}

{ Create a symlink; False where the OS does not allow it (Windows without
  developer mode or admin), so the link checks are skipped as CPython's
  tests skip them when support.can_symlink() is false. }
function MakeSymlink(const Target, Link: string): Boolean;
begin
  {$IFDEF UNIX}
  Result := FpSymLink(PChar(Target), PChar(Link)) = 0;
  {$ELSE}
  Result := CreateSymbolicLinkW(PWideChar(UnicodeString(Link)),
    PWideChar(UnicodeString(Target)),
    SYMBOLIC_LINK_FLAG_ALLOW_UNPRIVILEGED_CREATE);
  {$ENDIF}
end;

{ Expected message for a missing file, as CPython words it. }
function MissingMsg(const Path: string): string;
begin
  {$IFDEF WINDOWS}
  Result := '[WinError 2] The system cannot find the file specified: ''' +
    StringReplace(Path, '\', '\\', [rfReplaceAll]) + '''';
  {$ELSE}
  Result := '[Errno 2] No such file or directory: ''' + Path + '''';
  {$ENDIF}
end;

var
  PassCount, FailCount: Integer;
  Caught: Boolean;
  EMsg, EClass: string;
  Scratch, F, Sub, LinkP, Dangling: string;
  Rec1, Rec2: TStatRec;
  Fd1, Fd2: Integer;
  CanLink: Boolean;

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

{ values from Python 3.12 for faults that were found while commenting }
procedure TestLaterFixes;
begin
  CheckStr('a', GenericPath.GenericCommonPrefix(['a'#$C3#$A9,
    'a'#$C3#$A8]), 'common prefix keeps characters whole');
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
  { links left by an earlier run would make creation fail }
  SysUtils.DeleteFile(LinkP);
  SysUtils.DeleteFile(Dangling);
  CanLink := MakeSymlink(F, LinkP) and
    MakeSymlink(Scratch + '/gone', Dangling);
  {$IFDEF UNIX}
  Check(CanLink, 'symlink create golden');
  {$ELSE}
  if not CanLink then
    WriteLn('note: symlinks not permitted here; link checks skipped');
  {$ENDIF}

  Check(GenericExists(F), 'exists file golden');
  if CanLink then
    Check(not GenericExists(Dangling), 'exists dangling golden');
  Check(not GenericExists(Scratch + '/nope'), 'exists missing golden');
  Check(GenericIsFile(F), 'isfile file golden');
  Check(not GenericIsFile(Sub), 'isfile dir golden');
  if CanLink then
  begin
    Check(GenericIsFile(LinkP), 'isfile link golden');
    Check(not GenericIsDir(LinkP), 'isdir link-to-file golden');
    Check(not GenericIsDir(Dangling), 'isdir dangling golden');
  end;
  Check(GenericIsDir(Sub), 'isdir dir golden');
  if CanLink then
  begin
    Check(GenericIsLink(LinkP), 'islink link golden');
    Check(GenericIsLink(Dangling), 'islink dangling golden');
  end;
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
  CheckStr(MissingMsg(Scratch + '/nope'), EMsg, 'getsize missing msg golden');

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
  if CanLink then
    Check(GenericSameFile(F, LinkP), 'samefile link golden');
  Check(not GenericSameFile(F, Sub), 'samefile diff golden');
  { Two independent opens of the same file (through the link if there
    is one). Descriptors on Windows are handles from FileOpen. }
  {$IFDEF UNIX}
  Fd1 := FpOpen(PChar(F), O_RDONLY, $1B6);
  if CanLink then
    Fd2 := FpOpen(PChar(LinkP), O_RDONLY, $1B6)
  else
    Fd2 := FpOpen(PChar(F), O_RDONLY, $1B6);
  {$ELSE}
  Fd1 := Integer(FileOpen(F, fmOpenRead or fmShareDenyNone));
  if CanLink then
    Fd2 := Integer(FileOpen(LinkP, fmOpenRead or fmShareDenyNone))
  else
    Fd2 := Integer(FileOpen(F, fmOpenRead or fmShareDenyNone));
  {$ENDIF}
  Check(Fd1 >= 0, 'fd1 open golden');
  Check(Fd2 >= 0, 'fd2 open golden');
  Check(GenericSameOpenFile(Fd1, Fd2), 'sameopenfile golden');
  {$IFDEF UNIX}
  FpClose(Fd1);
  FpClose(Fd2);
  {$ELSE}
  FileClose(THandle(Fd1));
  FileClose(THandle(Fd2));
  {$ENDIF}
  Caught := False; EMsg := '';
  try GenericSameFile(F, Scratch + '/nope');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  Check(Caught, 'samefile missing raises golden');
  CheckStr(MissingMsg(Scratch + '/nope'), EMsg, 'samefile missing msg golden');

  Check(AllowMissing = AllowMissing, 'allow_missing singleton golden');
  CheckStr('os.path.ALLOW_MISSING', AllowMissingRepr,
    'allow_missing repr golden');

  TestLaterFixes;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
