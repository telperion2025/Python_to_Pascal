unit GenericPath;

{ GenericPath - Pascal port of Python's genericpath
  module (subset).

  Transliterated from CPython 3.12 Lib/genericpath.py:
  exists/isfile/isdir/islink, getsize/getmtime/getatime/
  getctime, commonprefix, samestat/samefile/sameopenfile,
  and the ALLOW_MISSING singleton, all over BaseUnix
  stat/lstat/fstat.

  Documented gaps and adaptations:
  - Times are whole Unix seconds (Int64); CPython returns
    float seconds with sub-second precision.
  - OSError conditions raise EGenericPathOSError with
    CPython '[Errno N] ...' message text.
  - Paths are strings only (no bytes/PathLike mixing or
    _check_arg_types errors).
  - ALLOW_MISSING is a singleton object whose repr is
    'os.path.ALLOW_MISSING' (AllowMissingRepr). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils;

type
  EGenericPathError = class(Exception);
  EGenericPathOSError = class(EGenericPathError);

  TStatRec = record
    Ino: Int64;
    Dev: Int64;
    Mode: Cardinal;
    Size: Int64;
    Atime: Int64;
    Mtime: Int64;
    Ctime: Int64;
  end;

  TAllowMissing = class
  end;

function GenericExists(const Path: string): Boolean;
function GenericIsFile(const Path: string): Boolean;
function GenericIsDir(const Path: string): Boolean;
function GenericIsLink(const Path: string): Boolean;
function GenericGetSize(const Filename: string): Int64;
function GenericGetMtime(const Filename: string): Int64;
function GenericGetAtime(const Filename: string): Int64;
function GenericGetCtime(const Filename: string): Int64;
function GenericCommonPrefix(
  const Paths: array of string): string;
function GenericSameStat(const S1, S2: TStatRec): Boolean;
function GenericSameFile(const F1, F2: string): Boolean;
function GenericSameOpenFile(Fd1, Fd2: Integer): Boolean;
function StatPath(const Path: string): TStatRec;
function AllowMissing: TAllowMissing;
function AllowMissingRepr: string;

implementation

uses
  BaseUnix, UnixType;

var
  GAllowMissing: TAllowMissing = nil;

function StatPath(const Path: string): TStatRec;
var
  St: Stat;
begin
  if FpStat(Path, St) <> 0 then
    raise EGenericPathOSError.Create(Format(
      '[Errno %d] %s: ''%s''',
      [GetLastOSError, SysErrorMessage(GetLastOSError), Path]));
  Result.Ino := St.st_ino;
  Result.Dev := St.st_dev;
  Result.Mode := St.st_mode;
  Result.Size := St.st_size;
  Result.Atime := St.st_atime;
  Result.Mtime := St.st_mtime;
  Result.Ctime := St.st_ctime;
end;

function TryStat(const Path: string;
  out Rec: TStatRec): Boolean;
var
  St: Stat;
begin
  Result := FpStat(Path, St) = 0;
  if not Result then
    Exit;
  Rec.Ino := St.st_ino;
  Rec.Dev := St.st_dev;
  Rec.Mode := St.st_mode;
  Rec.Size := St.st_size;
  Rec.Atime := St.st_atime;
  Rec.Mtime := St.st_mtime;
  Rec.Ctime := St.st_ctime;
end;

function GenericExists(const Path: string): Boolean;
var
  Rec: TStatRec;
begin
  Result := TryStat(Path, Rec);
end;

function GenericIsFile(const Path: string): Boolean;
var
  Rec: TStatRec;
begin
  Result := TryStat(Path, Rec) and
    ((Rec.Mode and S_IFMT) = S_IFREG);
end;

function GenericIsDir(const Path: string): Boolean;
var
  Rec: TStatRec;
begin
  Result := TryStat(Path, Rec) and
    ((Rec.Mode and S_IFMT) = S_IFDIR);
end;

function GenericIsLink(const Path: string): Boolean;
var
  St: Stat;
begin
  Result := (FpLstat(Path, St) = 0) and
    ((St.st_mode and S_IFMT) = S_IFLNK);
end;

function GenericGetSize(const Filename: string): Int64;
begin
  Result := StatPath(Filename).Size;
end;

function GenericGetMtime(const Filename: string): Int64;
begin
  Result := StatPath(Filename).Mtime;
end;

function GenericGetAtime(const Filename: string): Int64;
begin
  Result := StatPath(Filename).Atime;
end;

function GenericGetCtime(const Filename: string): Int64;
begin
  Result := StatPath(Filename).Ctime;
end;

function GenericCommonPrefix(
  const Paths: array of string): string;
var
  MinS, MaxS: string;
  I, J: Integer;
begin
  if Length(Paths) = 0 then
    Exit('');
  MinS := Paths[0];
  MaxS := Paths[0];
  for I := 1 to High(Paths) do
  begin
    if Paths[I] < MinS then
      MinS := Paths[I];
    if Paths[I] > MaxS then
      MaxS := Paths[I];
  end;
  for J := 1 to Length(MinS) do
    if MinS[J] <> MaxS[J] then
      Exit(Copy(MinS, 1, J - 1));
  Result := MinS;
end;

function GenericSameStat(const S1, S2: TStatRec): Boolean;
begin
  Result := (S1.Ino = S2.Ino) and (S1.Dev = S2.Dev);
end;

function GenericSameFile(const F1, F2: string): Boolean;
begin
  Result := GenericSameStat(StatPath(F1), StatPath(F2));
end;

function GenericSameOpenFile(Fd1, Fd2: Integer): Boolean;
var
  S1, S2: Stat;
begin
  if FpFstat(Fd1, S1) <> 0 then
    raise EGenericPathOSError.Create(Format(
      '[Errno %d] %s', [GetLastOSError,
      SysErrorMessage(GetLastOSError)]));
  if FpFstat(Fd2, S2) <> 0 then
    raise EGenericPathOSError.Create(Format(
      '[Errno %d] %s', [GetLastOSError,
      SysErrorMessage(GetLastOSError)]));
  Result := (S1.st_ino = S2.st_ino) and (S1.st_dev = S2.st_dev);
end;

function AllowMissing: TAllowMissing;
begin
  if GAllowMissing = nil then
    GAllowMissing := TAllowMissing.Create;
  Result := GAllowMissing;
end;

function AllowMissingRepr: string;
begin
  Result := 'os.path.ALLOW_MISSING';
end;

initialization

finalization
  GAllowMissing.Free;

end.
