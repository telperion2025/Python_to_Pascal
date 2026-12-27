program test_Stat;

{ Console test runner for Stat. Expected values from
  real CPython 3.12 stat/os.stat probed 2026-12-13.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, Os, Stat{$IFDEF UNIX}, BaseUnix{$ENDIF};

{$IFDEF WINDOWS}
function CreateSymbolicLinkW(LinkName, Target: PWideChar;
  Flags: Cardinal): ByteBool; stdcall;
  external 'kernel32.dll' name 'CreateSymbolicLinkW';
{$ENDIF}

{ False where symlinks are not allowed (Windows without developer mode or
  admin): the link checks are then skipped, as CPython's tests do. }
function MakeSymlink(const Target, Link: string): Boolean;
begin
  {$IFDEF UNIX}
  Result := FpSymlink(PChar(Target), PChar(Link)) = 0;
  {$ELSE}
  Result := CreateSymbolicLinkW(PWideChar(UnicodeString(Link)),
    PWideChar(UnicodeString(Target)), 2 { ALLOW_UNPRIVILEGED_CREATE });
  {$ENDIF}
end;

var
  PassCount, FailCount: Integer;
  V, V2: TStatResult;
  Tup: TInt64Array;
  FS: TFileStream;
  Caught: Boolean;
  EMsg: string;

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

procedure CheckStr(const Expected, Actual: string;
  const What: string);
begin
  Check(Expected = Actual,
    What + Format(' (expected [%s], got [%s])',
      [Expected, Actual]));
end;

begin
  PassCount := 0;
  FailCount := 0;
  Caught := False;
  EMsg := '';

  Check(StatSIfmt($81A4) = S_IFREG, 'S_IFMT reg');
  Check(StatSImode($81A4) = $1A4, 'S_IMODE');
  Check(S_IFDIR = $4000, 'S_IFDIR const');
  Check(S_IFLNK = $A000, 'S_IFLNK const');
  Check(S_ISUID = $800, 'S_ISUID const');
  Check(S_IRWXU = $1C0, 'S_IRWXU const');
  Check(ST_MODE = 0, 'ST_MODE idx');
  Check(ST_CTIME = 9, 'ST_CTIME idx');

  CheckStr('-rw-r--r--', StatFileMode($81A4), 'filemode reg');
  CheckStr('drwxr-xr-x', StatFileMode($41ED), 'filemode dir');
  CheckStr('lrwxrwxrwx', StatFileMode($A1FF), 'filemode link');
  CheckStr('crw-rw-rw-', StatFileMode($21B6), 'filemode chr');
  CheckStr('brw-rw----', StatFileMode($61B0), 'filemode blk');
  CheckStr('prw-r--r--', StatFileMode($11A4), 'filemode fifo');
  CheckStr('srwxr-xr-x', StatFileMode($C1ED), 'filemode sock');
  CheckStr('?rwxrwxrwx', StatFileMode($1FF), 'filemode unknown');
  CheckStr('?---------', StatFileMode(0), 'filemode zero');
  CheckStr('-rwsr-xr-x', StatFileMode($89ED), 'filemode setuid');
  CheckStr('-rw-r-Sr--', StatFileMode($85A4), 'filemode setgid');
  CheckStr('drwxrwxrwt', StatFileMode($43FF), 'filemode sticky');

  Check(StatIsReg($81A4), 'S_ISREG true');
  Check(not StatIsReg($41ED), 'S_ISREG false');
  Check(StatIsDir($41ED), 'S_ISDIR true');
  Check(StatIsLnk($A1FF), 'S_ISLNK true');
  Check(StatIsSock($C1ED), 'S_ISSOCK true');
  Check(StatIsFifo($11A4), 'S_ISFIFO true');
  Check(StatIsChr($21B6), 'S_ISCHR true');
  Check(StatIsBlk($61B0), 'S_ISBLK true');
  Check(not StatIsDoor($81A4), 'S_ISDOOR false');

  { synthetic repr/tuple }
  V.Mode := $81A4;
  V.Ino := 12345;
  V.Dev := 678;
  V.Nlink := 2;
  V.Uid := 501;
  V.Gid := 20;
  V.Size := 5;
  V.Atime := 1700000000;
  V.Mtime := 1700000001;
  V.Ctime := 1700000002;
  V.AtimeNs := V.Atime * 1000000000;
  V.MtimeNs := V.Mtime * 1000000000;
  V.CtimeNs := V.Ctime * 1000000000;
  V.Flags := 0;
  CheckStr(
    'os.stat_result(st_mode=33188, st_ino=12345, st_dev=678, ' +
    'st_nlink=2, st_uid=501, st_gid=20, st_size=5, ' +
    'st_atime=1700000000, st_mtime=1700000001, ' +
    'st_ctime=1700000002)',
    StatRepr(V), 'stat repr synth');
  Tup := StatTuple(V);
  Check(System.Length(Tup) = 10, 'tuple len');
  Check(Tup[ST_MODE] = $81A4, 'tuple mode');
  Check(Tup[ST_SIZE] = 5, 'tuple size');
  Check(Tup[ST_CTIME] = 1700000002, 'tuple ctime');
  Check(StatIsRegR(V), 'result isreg');
  Check(not StatIsDirR(V), 'result not isdir');

  { real file }
  SysUtils.DeleteFile('stattest_file');
  SysUtils.DeleteFile('stattest_link');
  FS := TFileStream.Create('stattest_file',
    fmCreate or fmShareDenyNone);
  FS.Write(PChar('hello')[0], 5);
  FS.Free;
  {$IFDEF UNIX}
  FpChmod(PChar('stattest_file'), $1A0);
  {$ENDIF}
  V := StatFile('stattest_file');
  Check(V.Size = 5, 'real size');
  Check(StatIsRegR(V), 'real isreg');
  {$IFDEF UNIX}
  CheckStr('-rw-r-----', StatFileMode(Integer(V.Mode)),
    'real filemode');
  Check(V.Uid = FpGetuid, 'real uid');
  {$ELSE}
  { CPython on Windows: S_IFREG|0o666 for a writable file, uid 0 }
  CheckStr('-rw-rw-rw-', StatFileMode(Integer(V.Mode)),
    'real filemode');
  Check(V.Uid = 0, 'real uid');
  Check(V.Nlink = 1, 'real nlink');
  {$ENDIF}
  Check(V.Mtime > 0, 'real mtime positive');
  Os.OsUtimeNs('stattest_file', 1000000000500000000, 1234567890250000100);
  V := Stat.StatFile('stattest_file');
  Check(V.AtimeFloat = 1000000000.5, 'atime with a fraction');
  Check(V.Mtime = 1234567890, 'mtime in whole seconds');
  Check(V.MtimeNs = 1234567890250000100, 'mtime in nanoseconds');
  V2 := StatFile('stattest_file', False);
  Check(V2.Ino = V.Ino, 'lstat same ino');

  { symlink }
  if MakeSymlink('stattest_file', 'stattest_link') then
  begin
    V := StatFile('stattest_link', True);
    Check(StatIsRegR(V), 'link follow isreg');
    V2 := StatFile('stattest_link', False);
    Check(StatIsLnkR(V2), 'link nofollow islnk');
    Check(not StatIsRegR(V2), 'link nofollow not reg');
  end
  else
  {$IFDEF UNIX}
    Check(False, 'symlink create');
  {$ELSE}
    WriteLn('note: symlinks not permitted here; link checks skipped');
  {$ENDIF}

  { missing file error }
  Caught := False;
  try
    V := StatFile('stattest_missing_xyz');
  except
    on E: Exception do
    begin
      Caught := True;
      EMsg := E.Message;
    end;
  end;
  Check(Caught, 'missing raises');
  {$IFDEF WINDOWS}
  CheckStr('[WinError 2] The system cannot find the file specified: ' +
    '''stattest_missing_xyz''', EMsg, 'missing message');
  {$ELSE}
  CheckStr(
    '[Errno 2] No such file or directory: ''stattest_missing_xyz''',
    EMsg, 'missing message');
  {$ENDIF}

  SysUtils.DeleteFile('stattest_link');
  SysUtils.DeleteFile('stattest_file');

  WriteLn('passed: ', PassCount, ' failed: ', FailCount);
  if FailCount > 0 then
    Halt(1);
end.
