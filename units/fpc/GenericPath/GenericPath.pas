unit GenericPath;

{ GenericPath - Free Pascal port of Python's genericpath module.

  Transliterated from CPython 3.12.13 Lib/genericpath.py: what posixpath and
  ntpath have in common. The files are looked at with the unit Os, and the
  errors are those of PyErrors.

    exists, isfile, isdir, islink            GenericExists, ...
    getsize, getmtime, getatime, getctime    GenericGetSize, ...
    commonprefix                             GenericCommonPrefix
    samefile, sameopenfile, samestat         GenericSameFile, ...
    ALLOW_MISSING                            AllowMissing

  Adaptations:
  - Paths are strings only, so that nothing is left for _check_arg_types.
    _splitext is a part of OsPath.
  - ALLOW_MISSING is an object whose repr is AllowMissingRepr. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyErrors, Os;

type
  EGenericPathOSError = PyErrors.EPyOSError;
  TStatRec = Os.TOsStatResult;

  TAllowMissing = class
  end;

{ False for a link that leads nowhere }
function GenericExists(const Path: string): Boolean;
function GenericIsFile(const Path: string): Boolean;
function GenericIsDir(const Path: string): Boolean;
function GenericIsLink(const Path: string): Boolean;
function GenericGetSize(const Filename: string): Int64;
{ seconds since 1970 }
function GenericGetMtime(const Filename: string): Double;
function GenericGetAtime(const Filename: string): Double;
function GenericGetCtime(const Filename: string): Double;
function GenericCommonPrefix(
  const Paths: array of string): string;
function GenericSameStat(const S1, S2: TStatRec): Boolean;
function GenericSameFile(const F1, F2: string): Boolean;
{ Fd1 and Fd2 are descriptors as of Os.OsOpen }
function GenericSameOpenFile(Fd1, Fd2: Integer): Boolean;
{ os.stat }
function StatPath(const Path: string): TStatRec;
function AllowMissing: TAllowMissing;
function AllowMissingRepr: string;

implementation

uses
  {$IFDEF UNIX}BaseUnix{$ELSE}PyTypes{$ENDIF};

const
  S_IFMT = $F000;
  S_IFDIR = $4000;
  S_IFREG = $8000;
  S_IFLNK = $A000;

var
  { made at the first use }
  GAllowMissing: TAllowMissing = nil;

{ the kind of a file, or 0 if there is none, for which os.stat raises an
  error }
function KindOf(const Path: string; FollowLinks: Boolean): Int64;
{$IFDEF UNIX}
var
  St: BaseUnix.Stat;
  Rc: cint;
{$ELSE}
var
  St: TPyWinStat;
  Err: Cardinal;
{$ENDIF}
begin
  Result := 0;
  { a ValueError of os.stat }
  if Pos(#0, Path) > 0 then
    Exit;
  {$IFDEF UNIX}
  if FollowLinks then
    Rc := FpStat(Path, St)
  else
    Rc := FpLstat(Path, St);
  if Rc = 0 then
    Result := St.st_mode and S_IFMT;
  {$ELSE}
  if PyTypes.PyWinStat(Path, FollowLinks, St, Err) then
    Result := St.Mode and S_IFMT;
  {$ENDIF}
end;

function GenericExists(const Path: string): Boolean;
begin
  Result := KindOf(Path, True) <> 0;
end;

function GenericIsFile(const Path: string): Boolean;
begin
  Result := KindOf(Path, True) = S_IFREG;
end;

function GenericIsDir(const Path: string): Boolean;
begin
  Result := KindOf(Path, True) = S_IFDIR;
end;

function GenericIsLink(const Path: string): Boolean;
begin
  Result := KindOf(Path, False) = S_IFLNK;
end;

function StatPath(const Path: string): TStatRec;
begin
  if Pos(#0, Path) > 0 then
    raise EPyValueError.Create('embedded null byte');
  Result := Os.OsStat(Path);
end;

function GenericGetSize(const Filename: string): Int64;
begin
  Result := StatPath(Filename).st_size;
end;

function GenericGetMtime(const Filename: string): Double;
begin
  Result := StatPath(Filename).st_mtime;
end;

function GenericGetAtime(const Filename: string): Double;
begin
  Result := StatPath(Filename).st_atime;
end;

function GenericGetCtime(const Filename: string): Double;
begin
  Result := StatPath(Filename).st_ctime;
end;

function GenericCommonPrefix(
  const Paths: array of string): string;
var
  MinS, MaxS: string;
  I, J, N: Integer;
begin
  { no paths, nothing in common }
  if Length(Paths) = 0 then
    Exit('');
  MinS := Paths[0];
  MaxS := Paths[0];
  { what the first and the last one in order share, all share }
  for I := 1 to High(Paths) do
  begin
    if Paths[I] < MinS then
      MinS := Paths[I];
    if Paths[I] > MaxS then
      MaxS := Paths[I];
  end;
  { up to the first difference }
  for J := 1 to Length(MinS) do
    if MinS[J] <> MaxS[J] then
    begin
      N := J;
      { not in the middle of a UTF-8 character: go back to its first byte }
      while (N > 1) and (((Ord(MinS[N]) and $C0) = $80) or
        ((Ord(MaxS[N]) and $C0) = $80)) do
        Dec(N);
      Exit(Copy(MinS, 1, N - 1));
    end;
  Result := MinS;
end;

function GenericSameStat(const S1, S2: TStatRec): Boolean;
begin
  Result := (S1.st_ino = S2.st_ino) and (S1.st_dev = S2.st_dev);
end;

function GenericSameFile(const F1, F2: string): Boolean;
var
  S1: TStatRec;
begin
  S1 := StatPath(F1);
  Result := GenericSameStat(S1, StatPath(F2));
end;

function GenericSameOpenFile(Fd1, Fd2: Integer): Boolean;
var
  S1: TStatRec;
begin
  S1 := Os.OsFstat(Fd1);
  Result := GenericSameStat(S1, Os.OsFstat(Fd2));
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

finalization
  GAllowMissing.Free;

end.
