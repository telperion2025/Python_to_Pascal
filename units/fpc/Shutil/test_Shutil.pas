program test_Shutil;

{ Console test runner for Shutil. Error-message expected values
  from real CPython 3.12 shutil output probed 2026-12-11;
  filesystem effects are property checks in a scratch tree.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, PathLib, Shutil
  {$IFDEF UNIX}, BaseUnix{$ENDIF};

var
  Scratch, SrcDir, SrcFile, DstFile, SubDir: string;
  EMsg, EClass: string;
  Caught: Boolean;
  DU: TDiskUsage;
  {$IFDEF UNIX}
  St: BaseUnix.Stat;
  U: utimbuf;
  {$ENDIF}

procedure ResetCatch;
begin
  EMsg := '';
  EClass := '';
  Caught := False;
end;

procedure WriteScratch(const Name, Content: string);
var
  F: TextFile;
begin
  AssignFile(F, Scratch + '/' + Name);
  Rewrite(F);
  Write(F, Content);
  CloseFile(F);
end;

function ReadScratch(const Name: string): string;
var
  SL: TStringList;
begin
  SL := TStringList.Create;
  try
    SL.LoadFromFile(Scratch + '/' + Name);
    Result := SL.Text;
  finally
    SL.Free;
  end;
end;

function IgnoreLogs(const Dir: string;
  const Names: TStringArray): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Names) do
    if (Length(Names[I]) >= 4) and
      (System.Copy(Names[I], Length(Names[I]) - 3, 4) = '.log') then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Names[I];
    end;
end;

{ repr() of a path as CPython prints it in OSError messages. }
function R(const Path: string): string;
begin
  Result := '''' + StringReplace(Path, '\', '\\', [rfReplaceAll]) + '''';
end;

{ Expected message prefixes per platform. On Windows they were taken from
  CPython 3.12.10 running the same calls on a GitHub Windows runner:
  copyfile goes through open() (C-runtime errno), copytree/rmtree through
  os.scandir/os.makedirs (Win32 errors), disk_usage through
  nt._getdiskusage (no filename). }
const
{$IFDEF WINDOWS}
  MsgCopyToDir = '[Errno 13] Permission denied: ';
  MsgTreeExists = '[WinError 183] Cannot create a file when that file ' +
    'already exists: ';
  MsgNotADir = '[WinError 267] The directory name is invalid: ';
  MsgRmMissing = '[WinError 3] The system cannot find the path specified: ';
{$ELSE}
  MsgCopyToDir = '[Errno 21] Is a directory: ';
  MsgTreeExists = '[Errno 17] File exists: ';
  MsgNotADir = '[Errno 20] Not a directory: ';
  MsgRmMissing = '[Errno 2] No such file or directory: ';
{$ENDIF}
  MsgNoEnt = '[Errno 2] No such file or directory: ';

begin
  Scratch := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_shutil_test';
  if DirectoryExists(Scratch) then
    RmTree(Scratch, True);
  ForceDirectories(Scratch + '/src/sub');

  WriteScratch('src/a.txt', 'AAA');
  WriteScratch('src/sub/b.txt', 'BBB');
  WriteScratch('src/skip.log', 'LOG');
  SrcDir := Scratch + '/src';
  SrcFile := Scratch + '/src/a.txt';
  SubDir := Scratch + '/src/sub';

  { copyfile: content + into new name }
  CopyFile(SrcFile, Scratch + '/copy.txt');
  CheckStr('AAA', Trim(ReadScratch('copy.txt')), 'copyfile content golden');

  { copyfile onto a directory: IsADirectoryError [Errno 21] }
  ResetCatch;
  try
    CopyFile(SrcFile, Scratch);
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
      EClass := E.ClassName;
    end;
  end;
  Check(Caught, 'copyfile to dir raises golden');
  CheckStr(MsgCopyToDir + R(Scratch), EMsg, 'copyfile to dir msg golden');

  { copy into an existing directory keeps the basename }
  ForceDirectories(Scratch + '/destdir');
  Copy(SrcFile, Scratch + '/destdir');
  CheckStr('AAA', Trim(ReadScratch('destdir/a.txt')),
    'copy to dir golden');

  { same file }
  ResetCatch;
  try
    CopyFile(SrcFile, SrcFile);
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
      EClass := E.ClassName;
    end;
  end;
  Check(Caught and (EClass = 'ESameFileError'), 'samefile raises golden');
  CheckStr(R(SrcFile) + ' and ' + R(SrcFile) + ' are the same file', EMsg,
    'samefile msg golden');

  { missing source }
  ResetCatch;
  try
    CopyFile(Scratch + '/missing.txt', Scratch + '/out.txt');
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  Check(Caught, 'copyfile missing raises golden');
  CheckStr(MsgNoEnt + R(Scratch + '/missing.txt'), EMsg,
    'copyfile missing msg golden');

  { missing destination directory }
  ResetCatch;
  try
    CopyFile(SrcFile, Scratch + '/no_dir/out.txt');
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  Check(Caught, 'copyfile dst-missing-dir raises golden');
  CheckStr(MsgNoEnt + R(Scratch + '/no_dir/out.txt'), EMsg,
    'copyfile dst-missing-dir msg golden');

  {$IFNDEF WINDOWS}
  { copymode + copy2 mtime preservation }
  BaseUnix.FpChmod(PChar(SrcFile), $1A0); { 0600 }
  Copy(SrcFile, Scratch + '/mode_copy.txt');
  BaseUnix.FpStat(Scratch + '/mode_copy.txt', St);
  CheckInt($1A0, Integer(St.st_mode and $1FF), 'copymode golden');
  U.actime := 1000000000;
  U.modtime := 1000000000;
  BaseUnix.FpUtime(PChar(SrcFile), @U);
  Copy2(SrcFile, Scratch + '/copy2.txt');
  BaseUnix.FpStat(Scratch + '/copy2.txt', St);
  CheckInt64(1000000000, Int64(St.st_mtime), 'copy2 mtime golden');
  {$ENDIF}

  { copytree: nested content, exists error, not-a-dir error }
  CopyTree(SrcDir, Scratch + '/tree_copy');
  CheckStr('BBB', Trim(ReadScratch('tree_copy/sub/b.txt')),
    'copytree nested golden');
  ResetCatch;
  try
    CopyTree(SrcDir, Scratch + '/tree_copy');
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  Check(Caught, 'copytree exists raises golden');
  CheckStr(MsgTreeExists + R(Scratch + '/tree_copy'), EMsg,
    'copytree exists msg golden');
  ResetCatch;
  try
    CopyTree(SrcFile, Scratch + '/tree_from_file');
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  CheckStr(MsgNotADir + R(SrcFile), EMsg, 'copytree not-a-dir msg golden');

  { copytree with ignore callable }
  CopyTreeIgnore(SrcDir, Scratch + '/tree_ign', False,
    @IgnoreLogs, False);
  Check(not FileExists(Scratch + '/tree_ign/skip.log'),
    'copytree ignore golden');
  Check(FileExists(Scratch + '/tree_ign/a.txt'),
    'copytree ignore keeps others golden');

  {$IFNDEF WINDOWS}
  { copytree symlinks=True preserves the link }
  Check(BaseUnix.FpSymlink(PChar(SrcFile),
    PChar(Scratch + '/src/link_a.txt')) = 0, 'symlink setup golden');
  CopyTree(SrcDir, Scratch + '/tree_links', True, False);
  Check(PathIsSymlink(PathCreate(Scratch + '/tree_links/link_a.txt')),
    'copytree symlink preserved golden');
  CheckStr('AAA', Trim(ReadScratch('tree_links/link_a.txt')),
    'copytree symlink content golden');
  {$ENDIF}

  { rmtree errors }
  ResetCatch;
  try
    RmTree(SrcFile);
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  CheckStr(MsgNotADir + R(SrcFile), EMsg, 'rmtree file msg golden');
  ResetCatch;
  try
    RmTree(Scratch + '/no_such_dir');
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  CheckStr(MsgRmMissing + R(Scratch + '/no_such_dir'), EMsg,
    'rmtree missing msg golden');
  ResetCatch;
  try
    RmTree(Scratch + '/no_such_dir', True);
  except
    on E: Exception do
      Caught := True;
  end;
  Check(not Caught, 'rmtree missing ignore_errors golden');

  {$IFNDEF WINDOWS}
  ResetCatch;
  try
    RmTree(Scratch + '/src/link_a.txt');
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  CheckStr(Format('[Errno None] None: ''%s''',
    [Scratch + '/src/link_a.txt']), EMsg, 'rmtree symlink msg golden');
  {$ENDIF}

  {$IFNDEF WINDOWS}
  { rmtree a whole tree incl. dangling symlink (tree_links is created by
    the symlink section above, which needs POSIX symlinks) }
  RmTree(Scratch + '/tree_links', False);
  Check(not DirectoryExists(Scratch + '/tree_links'),
    'rmtree tree golden');
  {$ENDIF}

  { move to a new name and into a directory }
  Move(Scratch + '/copy.txt', Scratch + '/moved.txt');
  Check(FileExists(Scratch + '/moved.txt') and
    not FileExists(Scratch + '/copy.txt'), 'move rename golden');
  Move(Scratch + '/moved.txt', Scratch + '/destdir');
  Check(FileExists(Scratch + '/destdir/moved.txt'), 'move into dir golden');

  { which }
  Check(Which('sh') <> '', 'which sh found golden');
  CheckStr('', Which('no_such_cmd_xyz_123'), 'which missing golden');
  {$IFNDEF WINDOWS}
  WriteScratch('tool.sh', '#!/bin/sh' + Chr(10));
  BaseUnix.FpChmod(PChar(Scratch + '/tool.sh'), $1ED); { 0755 }
  CheckStr(Scratch + '/tool.sh', Which(Scratch + '/tool.sh'),
    'which explicit exec golden');
  BaseUnix.FpChmod(PChar(Scratch + '/tool.sh'), $1A4); { 0644 }
  CheckStr('', Which(Scratch + '/tool.sh'),
    'which nonexec golden');
  {$ENDIF}

  { disk_usage properties }
  DU := DiskUsage(Scratch);
  Check(DU.Total > 0, 'disk total positive golden');
  Check((DU.Used >= 0) and (DU.Used <= DU.Total),
    'disk used bounds golden');
  Check((DU.Free >= 0) and (DU.Free <= DU.Total),
    'disk free bounds golden');
  ResetCatch;
  try
    DU := DiskUsage(Scratch + '/no_such_dir');
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  Check(Caught, 'disk missing raises golden');
  {$IFDEF WINDOWS}
  CheckStr('[WinError 3] The system cannot find the path specified', EMsg,
    'disk missing msg golden');
  {$ELSE}
  CheckStr(MsgNoEnt + R(Scratch + '/no_such_dir'), EMsg,
    'disk missing msg golden');
  {$ENDIF}

  { SameFile }
  Check(SameFile(SrcFile, SrcFile), 'samefile self golden');
  Check(not SameFile(SrcFile, Scratch + '/copy2.txt'),
    'samefile different golden');
  Check(not SameFile(SrcFile, Scratch + '/missing.txt'),
    'samefile missing golden');

  RmTree(Scratch, False);
  Check(not DirectoryExists(Scratch), 'cleanup golden');

  if TestFinish <> 0 then
    Halt(1);
end.
