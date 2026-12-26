unit GenericPath;

{ GenericPath - Pascal port of Python's genericpath
  module (subset).

  Transliterated from CPython 3.12 Lib/genericpath.py:
  exists/isfile/isdir/islink, getsize/getmtime/getatime/
  getctime, commonprefix, samestat/samefile/sameopenfile,
  and the ALLOW_MISSING singleton. On Unix this sits on BaseUnix
  stat/lstat/fstat; on Windows on the Win32 file API, as CPython's
  os.stat does there.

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

{$IFDEF UNIX}
uses
  BaseUnix, UnixType;

var
  { made at the first use }
  GAllowMissing: TAllowMissing = nil;

function StatPath(const Path: string): TStatRec;
var
  St: Stat;
begin
  { follows links, like os.stat in Python }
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
  { the same without an error }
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

function LstatIsLink(const Path: string): Boolean;
var
  St: Stat;
begin
  { looks at the link itself, not at what it points to }
  Result := (FpLstat(Path, St) = 0) and
    ((St.st_mode and S_IFMT) = S_IFLNK);
end;

function SameOpenFiles(Fd1, Fd2: Integer): Boolean;
var
  S1, S2: Stat;
begin
  { the error has no name to show }
  if FpFstat(Fd1, S1) <> 0 then
    raise EGenericPathOSError.Create(Format(
      '[Errno %d] %s', [GetLastOSError,
      SysErrorMessage(GetLastOSError)]));
  if FpFstat(Fd2, S2) <> 0 then
    raise EGenericPathOSError.Create(Format(
      '[Errno %d] %s', [GetLastOSError,
      SysErrorMessage(GetLastOSError)]));
  { the number of the file and its disk together name one file }
  Result := (S1.st_ino = S2.st_ino) and (S1.st_dev = S2.st_dev);
end;
{$ENDIF}

{$IFDEF WINDOWS}
{ Windows backend following CPython's os.stat on Windows
  (Modules/posixmodule.c win32_xstat_impl): attributes, size and times
  from GetFileInformationByHandle; st_ino/st_dev from the file index and
  volume serial number, which is what makes samefile work. }
uses
  Windows;

const
  S_IFMT = $F000;
  S_IFDIR = $4000;
  S_IFREG = $8000;
  S_IFLNK = $A000;
  GP_FILE_READ_ATTRIBUTES = $80;
  GP_FILE_FLAG_BACKUP_SEMANTICS = $02000000;
  GP_FILE_ATTRIBUTE_REPARSE_POINT = $400;
  GP_IO_REPARSE_TAG_SYMLINK = $A000000C;
  GP_INVALID_FILE_ATTRIBUTES = DWORD($FFFFFFFF);
  { 100 ns intervals between 1601-01-01 and 1970-01-01 }
  FILETIME_UNIX_EPOCH = 116444736000000000;

{ Declared here so the code does not depend on how a given FPC Windows
  unit declares these (pointer or var parameters). }
function GP_GetFileInformationByHandle(H: THandle;
  out Info: BY_HANDLE_FILE_INFORMATION): LongBool;
  stdcall; external 'kernel32.dll' name 'GetFileInformationByHandle';
function GP_FindFirstFileW(FileName: PWideChar;
  out FD: WIN32_FIND_DATAW): THandle;
  stdcall; external 'kernel32.dll' name 'FindFirstFileW';
function GP_GetFileAttributesW(FileName: PWideChar): DWORD;
  stdcall; external 'kernel32.dll' name 'GetFileAttributesW';

var
  GAllowMissing: TAllowMissing = nil;

{ CPython strips trailing dots, CR and LF from FormatMessage text. }
function WinErrorText(Code: DWORD): string;
begin
  Result := SysErrorMessage(Code);
  while (Length(Result) > 0) and
    (Result[Length(Result)] in ['.', #13, #10, ' ']) do
    SetLength(Result, Length(Result) - 1);
end;

{ repr() of a plain path: single quotes, backslashes and quotes escaped. }
function ReprPath(const Path: string): string;
begin
  Result := '''' + StringReplace(StringReplace(Path, '\', '\\',
    [rfReplaceAll]), '''', '\''', [rfReplaceAll]) + '''';
end;

function FileTimeToUnix(const FT: TFileTime): Int64;
var
  Q: Int64;
begin
  Q := (Int64(FT.dwHighDateTime) shl 32) or Int64(FT.dwLowDateTime);
  { the ticks are 100 nanoseconds long }
  Result := (Q - FILETIME_UNIX_EPOCH) div 10000000;
end;

{ CPython attributes_to_mode }
function AttrToMode(Attr: DWORD): Cardinal;
begin
  if (Attr and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
    { the numbers are the rights: all may enter a folder }
    Result := S_IFDIR or $49
  else
    Result := S_IFREG;
  if (Attr and FILE_ATTRIBUTE_READONLY) <> 0 then
    { all may read, and without this flag all may write too }
    Result := Result or $124
  else
    Result := Result or $1B6;
end;

function HandleToStat(H: THandle; out Rec: TStatRec): Boolean;
var
  Info: BY_HANDLE_FILE_INFORMATION;
begin
  Result := GP_GetFileInformationByHandle(H, Info);
  if not Result then
    Exit;
  { the numbers come in two halves }
  Rec.Ino := (Int64(Info.nFileIndexHigh) shl 32) or
    Int64(Info.nFileIndexLow);
  Rec.Dev := Info.dwVolumeSerialNumber;
  Rec.Mode := AttrToMode(Info.dwFileAttributes);
  Rec.Size := (Int64(Info.nFileSizeHigh) shl 32) or
    Int64(Info.nFileSizeLow);
  Rec.Atime := FileTimeToUnix(Info.ftLastAccessTime);
  Rec.Mtime := FileTimeToUnix(Info.ftLastWriteTime);
  Rec.Ctime := FileTimeToUnix(Info.ftCreationTime);
end;

{ stat (follows symlinks): open the target itself; directories need
  FILE_FLAG_BACKUP_SEMANTICS. }
function WinStat(const Path: string; out Rec: TStatRec;
  out Err: DWORD): Boolean;
var
  H: THandle;
begin
  Err := 0;
  { only a look at the file, so nobody is kept from using it }
  H := CreateFileW(PWideChar(UnicodeString(Path)), GP_FILE_READ_ATTRIBUTES,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil,
    OPEN_EXISTING, GP_FILE_FLAG_BACKUP_SEMANTICS, 0);
  if H = INVALID_HANDLE_VALUE then
  begin
    Err := GetLastError;
    Exit(False);
  end;
  try
    Result := HandleToStat(H, Rec);
    if not Result then
      Err := GetLastError;
  finally
    CloseHandle(H);
  end;
end;

function StatPath(const Path: string): TStatRec;
var
  Err: DWORD;
begin
  if not WinStat(Path, Result, Err) then
    raise EGenericPathOSError.Create(Format('[WinError %d] %s: %s',
      { the text of Python's OSError }
      [Err, WinErrorText(Err), ReprPath(Path)]));
end;

function TryStat(const Path: string;
  out Rec: TStatRec): Boolean;
var
  Err: DWORD;
begin
  Result := WinStat(Path, Rec, Err);
end;

{ lstat's S_IFLNK on Windows: a reparse point tagged as a symlink.
  GetFileAttributesW and FindFirstFileW do not follow the link, so a
  dangling link is still reported. }
function LstatIsLink(const Path: string): Boolean;
var
  Attr: DWORD;
  FD: WIN32_FIND_DATAW;
  H: THandle;
begin
  Result := False;
  Attr := GP_GetFileAttributesW(PWideChar(UnicodeString(Path)));
  if (Attr = GP_INVALID_FILE_ATTRIBUTES) or
    ((Attr and GP_FILE_ATTRIBUTE_REPARSE_POINT) = 0) then
    Exit;
  H := GP_FindFirstFileW(PWideChar(UnicodeString(Path)), FD);
  if H = INVALID_HANDLE_VALUE then
    Exit;
  { the search was only needed for the kind of link }
  Windows.FindClose(H);
  Result := FD.dwReserved0 = GP_IO_REPARSE_TAG_SYMLINK;
end;

{ Descriptors on Windows are file handles (SysUtils.FileOpen). }
function SameOpenFiles(Fd1, Fd2: Integer): Boolean;
var
  S1, S2: TStatRec;
  Err: DWORD;
begin
  if not HandleToStat(THandle(Fd1), S1) or
    not HandleToStat(THandle(Fd2), S2) then
  begin
    Err := GetLastError;
    raise EGenericPathOSError.Create(Format('[WinError %d] %s',
      [Err, WinErrorText(Err)]));
  end;
  Result := (S1.Ino = S2.Ino) and (S1.Dev = S2.Dev);
end;
{$ENDIF}

function GenericExists(const Path: string): Boolean;
var
  Rec: TStatRec;
begin
  { also False for a link that points to nothing }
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
begin
  Result := LstatIsLink(Path);
end;

function GenericGetSize(const Filename: string): Int64;
begin
  { raises if there is no such file }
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
  Result := (S1.Ino = S2.Ino) and (S1.Dev = S2.Dev);
end;

function GenericSameFile(const F1, F2: string): Boolean;
begin
  Result := GenericSameStat(StatPath(F1), StatPath(F2));
end;

function GenericSameOpenFile(Fd1, Fd2: Integer): Boolean;
begin
  Result := SameOpenFiles(Fd1, Fd2);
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
