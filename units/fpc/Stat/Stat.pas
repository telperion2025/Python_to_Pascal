unit Stat;

{ Stat - Pascal port of CPython 3.12 Lib/stat.py plus the
  os.stat_result surface: mode-bit constants, S_IS* tests,
  filemode(), and StatFile/StatLstat returning TStatResult
  records.

  StatFile is os.stat; Os.OsStat gives the other fields, too. Errors are
  those of PyErrors.

  Deviations:
  - Atime, Mtime and Ctime are the whole seconds, as in the tuple of
    Python; the times with a fraction are AtimeFloat and so on.
  - Text is byte strings (UTF-8 assumed for str).
  - On Windows StatFile follows CPython 3.12 there (via
    unit Os): st_mode from the file attributes (S_IFLNK
    for lstat of a symlink), st_ino/st_dev from the file index and
    volume serial, st_nlink, st_uid = st_gid = 0, st_ctime = the
    creation time, *_ns at 100 ns resolution, and errors as
    '[WinError n] message: path'. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors;

type
  EStatOSError = PyErrors.EPyOSError;

const
  ST_MODE = 0;
  ST_INO = 1;
  ST_DEV = 2;
  ST_NLINK = 3;
  ST_UID = 4;
  ST_GID = 5;
  ST_SIZE = 6;
  ST_ATIME = 7;
  ST_MTIME = 8;
  ST_CTIME = 9;

  S_IFDIR = $4000;
  S_IFCHR = $2000;
  S_IFBLK = $6000;
  S_IFREG = $8000;
  S_IFIFO = $1000;
  S_IFLNK = $A000;
  S_IFSOCK = $C000;
  S_IFDOOR = 0;
  S_IFPORT = 0;
  S_IFWHT = 0;

  S_ISUID = $800;
  S_ISGID = $400;
  S_ENFMT = $400;
  S_ISVTX = $200;
  S_IREAD = $100;
  S_IWRITE = $80;
  S_IEXEC = $40;
  S_IRWXU = $1C0;
  S_IRUSR = $100;
  S_IWUSR = $80;
  S_IXUSR = $40;
  S_IRWXG = $38;
  S_IRGRP = $20;
  S_IWGRP = $10;
  S_IXGRP = $8;
  S_IRWXO = $7;
  S_IROTH = $4;
  S_IWOTH = $2;
  S_IXOTH = $1;

  UF_NODUMP = $00000001;
  UF_IMMUTABLE = $00000002;
  UF_APPEND = $00000004;
  UF_OPAQUE = $00000008;
  UF_NOUNLINK = $00000010;
  UF_COMPRESSED = $00000020;
  UF_HIDDEN = $00008000;
  SF_ARCHIVED = $00010000;
  SF_IMMUTABLE = $00020000;
  SF_APPEND = $00040000;
  SF_NOUNLINK = $00100000;
  SF_SNAPSHOT = $00200000;

  FILE_ATTRIBUTE_READONLY = 1;
  FILE_ATTRIBUTE_HIDDEN = 2;
  FILE_ATTRIBUTE_SYSTEM = 4;
  FILE_ATTRIBUTE_DIRECTORY = 16;
  FILE_ATTRIBUTE_ARCHIVE = 32;
  FILE_ATTRIBUTE_DEVICE = 64;
  FILE_ATTRIBUTE_NORMAL = 128;
  FILE_ATTRIBUTE_TEMPORARY = 256;
  FILE_ATTRIBUTE_SPARSE_FILE = 512;
  FILE_ATTRIBUTE_REPARSE_POINT = 1024;
  FILE_ATTRIBUTE_COMPRESSED = 2048;
  FILE_ATTRIBUTE_OFFLINE = 4096;
  FILE_ATTRIBUTE_NOT_CONTENT_INDEXED = 8192;
  FILE_ATTRIBUTE_ENCRYPTED = 16384;
  FILE_ATTRIBUTE_INTEGRITY_STREAM = 32768;
  FILE_ATTRIBUTE_VIRTUAL = 65536;
  FILE_ATTRIBUTE_NO_SCRUB_DATA = 131072;

function StatSImode(Mode: Integer): Integer;
function StatSIfmt(Mode: Integer): Integer;
function StatIsDir(Mode: Integer): Boolean;
function StatIsChr(Mode: Integer): Boolean;
function StatIsBlk(Mode: Integer): Boolean;
function StatIsReg(Mode: Integer): Boolean;
function StatIsFifo(Mode: Integer): Boolean;
function StatIsLnk(Mode: Integer): Boolean;
function StatIsSock(Mode: Integer): Boolean;
function StatIsDoor(Mode: Integer): Boolean;
function StatIsPort(Mode: Integer): Boolean;
function StatIsWht(Mode: Integer): Boolean;
function StatFileMode(Mode: Integer): string;

type
  TStatResult = record
    Mode: Int64;
    Ino: Int64;
    Dev: Int64;
    Nlink: Int64;
    Uid: Int64;
    Gid: Int64;
    Size: Int64;
    Atime: Int64;
    Mtime: Int64;
    Ctime: Int64;
    AtimeNs: Int64;
    MtimeNs: Int64;
    CtimeNs: Int64;
    AtimeFloat: Double;
    MtimeFloat: Double;
    CtimeFloat: Double;
    Flags: Int64;
  end;

function StatFile(const Path: string;
  FollowLinks: Boolean = True): TStatResult;
function StatTuple(const V: TStatResult): TInt64Array;
function StatRepr(const V: TStatResult): string;
function StatIsDirR(const V: TStatResult): Boolean;
function StatIsRegR(const V: TStatResult): Boolean;
function StatIsLnkR(const V: TStatResult): Boolean;

implementation

uses
  Os;

function StatSImode(Mode: Integer): Integer;
begin
  { the rights and the three special bits }
  Result := Mode and $FFF;
end;

function StatSIfmt(Mode: Integer): Integer;
begin
  { the kind of the file }
  Result := Mode and $F000;
end;

function StatIsDir(Mode: Integer): Boolean;
begin
  Result := StatSIfmt(Mode) = S_IFDIR;
end;

function StatIsChr(Mode: Integer): Boolean;
begin
  Result := StatSIfmt(Mode) = S_IFCHR;
end;

function StatIsBlk(Mode: Integer): Boolean;
begin
  Result := StatSIfmt(Mode) = S_IFBLK;
end;

function StatIsReg(Mode: Integer): Boolean;
begin
  Result := StatSIfmt(Mode) = S_IFREG;
end;

function StatIsFifo(Mode: Integer): Boolean;
begin
  Result := StatSIfmt(Mode) = S_IFIFO;
end;

function StatIsLnk(Mode: Integer): Boolean;
begin
  Result := StatSIfmt(Mode) = S_IFLNK;
end;

function StatIsSock(Mode: Integer): Boolean;
begin
  Result := StatSIfmt(Mode) = S_IFSOCK;
end;

function StatIsDoor(Mode: Integer): Boolean;
begin
  { only Solaris has these three, Python says no elsewhere }
  Result := False;
end;

function StatIsPort(Mode: Integer): Boolean;
begin
  Result := False;
end;

function StatIsWht(Mode: Integer): Boolean;
begin
  Result := False;
end;

function StatFileMode(Mode: Integer): string;
var
  Found: Boolean;

  function HasBits(B: Integer): Boolean;
  begin
    { all bits of B are set }
    Result := (Mode and B) = B;
  end;

begin
  Result := '';
  { file type: CPython's C _stat.filemode switches on the
    full S_IFMT field with '?' for unknown types (the
    Lib/stat.py fallback table uses bit containment) }
  case StatSIfmt(Mode) of
    S_IFLNK: Result := Result + 'l';
    S_IFSOCK: Result := Result + 's';
    S_IFREG: Result := Result + '-';
    S_IFBLK: Result := Result + 'b';
    S_IFDIR: Result := Result + 'd';
    S_IFCHR: Result := Result + 'c';
    S_IFIFO: Result := Result + 'p';
  else
    Result := Result + '?';
  end;
  Found := True;
  { owner }
  if HasBits(S_IRUSR) then
    Result := Result + 'r'
  else
    Result := Result + '-';
  if HasBits(S_IWUSR) then
    Result := Result + 'w'
  else
    Result := Result + '-';
  { a special bit with the right is a small letter, without it a capital }
  if HasBits(S_IXUSR or S_ISUID) then
    Result := Result + 's'
  else if HasBits(S_ISUID) then
    Result := Result + 'S'
  else if HasBits(S_IXUSR) then
    Result := Result + 'x'
  else
    Result := Result + '-';
  { group }
  if HasBits(S_IRGRP) then
    Result := Result + 'r'
  else
    Result := Result + '-';
  if HasBits(S_IWGRP) then
    Result := Result + 'w'
  else
    Result := Result + '-';
  if HasBits(S_IXGRP or S_ISGID) then
    Result := Result + 's'
  else if HasBits(S_ISGID) then
    Result := Result + 'S'
  else if HasBits(S_IXGRP) then
    Result := Result + 'x'
  else
    Result := Result + '-';
  { others }
  if HasBits(S_IROTH) then
    Result := Result + 'r'
  else
    Result := Result + '-';
  if HasBits(S_IWOTH) then
    Result := Result + 'w'
  else
    Result := Result + '-';
  if HasBits(S_IXOTH or S_ISVTX) then
    Result := Result + 't'
  else if HasBits(S_ISVTX) then
    Result := Result + 'T'
  else if HasBits(S_IXOTH) then
    Result := Result + 'x'
  else
    Result := Result + '-';
end;

function StatFile(const Path: string; FollowLinks: Boolean): TStatResult;
var
  St: TOsStatResult;
begin
  { a link itself or the file behind it }
  St := Os.OsStat(Path, FollowLinks);
  Result.Mode := St.st_mode;
  Result.Ino := Int64(St.st_ino);
  Result.Dev := Int64(St.st_dev);
  Result.Nlink := St.st_nlink;
  Result.Uid := St.st_uid;
  Result.Gid := St.st_gid;
  Result.Size := St.st_size;
  Result.Atime := St.st_atime_i;
  Result.Mtime := St.st_mtime_i;
  Result.Ctime := St.st_ctime_i;
  Result.AtimeNs := St.st_atime_ns;
  Result.MtimeNs := St.st_mtime_ns;
  Result.CtimeNs := St.st_ctime_ns;
  Result.AtimeFloat := St.st_atime;
  Result.MtimeFloat := St.st_mtime;
  Result.CtimeFloat := St.st_ctime;
  Result.Flags := 0;
end;

function StatTuple(const V: TStatResult): TInt64Array;
begin
  Result := nil;
  { in the order of Python }
  SetLength(Result, 10);
  Result[ST_MODE] := V.Mode;
  Result[ST_INO] := V.Ino;
  Result[ST_DEV] := V.Dev;
  Result[ST_NLINK] := V.Nlink;
  Result[ST_UID] := V.Uid;
  Result[ST_GID] := V.Gid;
  Result[ST_SIZE] := V.Size;
  Result[ST_ATIME] := V.Atime;
  Result[ST_MTIME] := V.Mtime;
  Result[ST_CTIME] := V.Ctime;
end;

function StatRepr(const V: TStatResult): string;
begin
  Result := Format(
    'os.stat_result(st_mode=%d, st_ino=%d, st_dev=%d, ' +
    'st_nlink=%d, st_uid=%d, st_gid=%d, st_size=%d, ' +
    'st_atime=%d, st_mtime=%d, st_ctime=%d)',
    [V.Mode, V.Ino, V.Dev, V.Nlink, V.Uid, V.Gid,
    V.Size, V.Atime, V.Mtime, V.Ctime]);
end;

function StatIsDirR(const V: TStatResult): Boolean;
begin
  Result := StatIsDir(Integer(V.Mode));
end;

function StatIsRegR(const V: TStatResult): Boolean;
begin
  Result := StatIsReg(Integer(V.Mode));
end;

function StatIsLnkR(const V: TStatResult): Boolean;
begin
  Result := StatIsLnk(Integer(V.Mode));
end;

end.
