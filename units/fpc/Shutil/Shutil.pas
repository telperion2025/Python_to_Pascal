unit Shutil;

{ Shutil - Free Pascal port of Python's shutil module.

  Translated from CPython Lib/shutil.py (v3.12.13): the exception
  classes, copyfileobj, copyfile, copymode, copystat, copy, copy2,
  ignore_patterns, copytree (_copytree with the shutil.Error list),
  rmtree (the fd-based _rmtree_safe_fd walk on POSIX, _rmtree_unsafe
  elsewhere, with ignore_errors and onexc/onerror), move with
  _basename/_destinsrc, the archive and unpack registries
  (make_archive, _make_tarball, _make_zipfile, get_archive_formats,
  register_/unregister_archive_format, unpack_archive,
  _unpack_tarfile, _unpack_zipfile, get_unpack_formats,
  register_/unregister_unpack_format), chown with _get_uid/_get_gid,
  get_terminal_size, which and disk_usage; the audit events of all
  these (unit PyAudit). The os calls shutil makes
  are done here with the same syscalls (open(2) with CPython's flags,
  utimensat for nanosecond times, ...) so errno and the file names in
  each OSError match CPython's.

  Documented adaptations:
    - Python callables are procedural types: the copy_function of
      copytree/move (TShutilCopyFunc), the ignore callable (a
      TShutilIgnore object; IgnorePatterns builds ignore_patterns'),
      rmtree's onexc (TShutilOnExc: the os function's __name__, the
      path and the exception; onerror has the same shape here),
      the archive and unpack functions of the registries.
    - Keyword arguments of archive/unpack functions (extra_args)
      are name/value string pairs (TShutilArg); None is IsNone.
    - The bztar format is there when libbz2 can be loaded (unit Bz2X),
      as in a CPython with the bz2 module.
    - make_archive's logger is a method that gets the level and the
      finished text (TShutilLog); verbose is ignored as in CPython.
    - st_flags/chflags do not exist on the supported hosts.
    - copyfile copies with read/write (no sendfile/fcopyfile; the
      result is the same file content).
    - os.DirEntry objects are not passed to copy_function; copytree
      passes path names (stat results are the same).
    - move() returns '' where CPython returns None (a directory
      moved onto itself).
    - On Windows the os calls report CPython's [WinError n] texts for
      the cases the tests cover and C-runtime errno texts for
      open(); chown raises the AttributeError CPython raises there.
    - The earlier entry points (CopyTree, CopyTreeIgnore with a
      TIgnoreFunc, RmTree, Which(Cmd, PathEnv), DiskUsage, SameFile)
      are kept. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  { OSError (errno, strerror, filename, filename2, winerror) }
  EShutilOSError = class(Exception)
  public
    Errno: Integer;
    HasErrno: Boolean;
    StrError: string;
    HasStrError: Boolean;
    Filename: string;
    HasFilename: Boolean;
    Filename2: string;
    HasFilename2: Boolean;
    WinError: Integer;          { 0: none }
    constructor CreateErrno(AErrno: Integer; const AStrError: string);
    constructor CreateErrnoFile(AErrno: Integer; const AStrError,
      AFilename: string);
    constructor CreateErrnoFile2(AErrno: Integer; const AStrError,
      AFilename, AFilename2: string);
    constructor CreateWin(AWinError: Integer; const AStrError,
      AFilename: string; AHasFilename: Boolean);
    { err.filename = F (str() changes as in OSError_str) }
    procedure SetFilename(const F: string);
    procedure Refresh;
  end;
  EShutilFileNotFoundError = class(EShutilOSError);
  EShutilFileExistsError = class(EShutilOSError);
  EShutilNotADirectoryError = class(EShutilOSError);
  EShutilIsADirectoryError = class(EShutilOSError);
  EShutilPermissionError = class(EShutilOSError);

  { one entry of shutil.Error's list: a (src, dst, why) tuple, or a
    single string where _copytree extends the list by a string }
  TShutilErrorItem = record
    IsTuple: Boolean;
    Src, Dst, Why: string;
    S: string;
  end;
  TShutilErrorItems = array of TShutilErrorItem;

  { shutil.Error; Items is args[0] when it was a list }
  EShutilError = class(EShutilOSError)
  public
    Items: TShutilErrorItems;
    IsList: Boolean;
    constructor CreateList(const AItems: TShutilErrorItems);
  end;
  ESameFileError = class(EShutilError);
  ESpecialFileError = class(EShutilOSError);
  EExecError = class(EShutilOSError);
  EShutilReadError = class(EShutilOSError);
  ERegistryError = class(Exception);
  EShutilValueError = class(Exception);
  EShutilTypeError = class(Exception);
  EShutilLookupError = class(Exception);
  EShutilKeyError = class(Exception);
  EShutilNotImplementedError = class(Exception);
  EShutilAttributeError = class(Exception);

  TShutilCopyFunc = function(const Src, Dst: string;
    FollowSymlinks: Boolean): string;

  { copytree's ignore callable }
  TShutilIgnore = class
  public
    function Ignored(const Dir: string;
      const Names: TStringArray): TStringArray; virtual; abstract;
  end;

  { shutil.ignore_patterns(*patterns) }
  TShutilIgnorePatterns = class(TShutilIgnore)
  public
    Patterns: TStringArray;
    function Ignored(const Dir: string;
      const Names: TStringArray): TStringArray; override;
  end;

  TIgnoreFunc = function(const Dir: string;
    const Names: TStringArray): TStringArray;

  { rmtree onexc(func, path, exc); FuncName is func.__name__ }
  TShutilOnExc = procedure(const FuncName, Path: string;
    E: Exception) of object;

  TShutilArg = record
    Name: string;
    Value: string;
    IsNone: Boolean;
  end;
  TShutilArgs = array of TShutilArg;

  { logger.info(Text), or logger.debug(Text) if Debug }
  TShutilLog = procedure(Debug: Boolean; const Text: string) of object;

  { the keyword arguments make_archive passes to an archiver }
  TShutilArchiveKw = record
    DryRun: Boolean;
    Owner: string;
    HasOwner: Boolean;
    Group: string;
    HasGroup: Boolean;
    RootDir: string;
    HasRootDir: Boolean;
    Logger: TShutilLog;
    Extra: TShutilArgs;
  end;

  TShutilArchiveFunc = function(const BaseName, BaseDir: string;
    const Kw: TShutilArchiveKw): string;
  { Filter/HasFilter: unpack_archive's filter= (a tarfile filter name) }
  TShutilUnpackFunc = procedure(const Filename, ExtractDir: string;
    const Extra: TShutilArgs; const Filter: string; HasFilter: Boolean);

  TShutilFormatInfo = record
    Name: string;
    Description: string;
    Extensions: TStringArray;
  end;
  TShutilFormatInfos = array of TShutilFormatInfo;

  TShutilOwnerKind = (okNone, okId, okName);
  TShutilOwner = record
    Kind: TShutilOwnerKind;
    Id: Int64;
    Name: string;
  end;

  TDiskUsage = record
    Total: Int64;
    Used: Int64;
    Free: Int64;
  end;

  TTerminalSize = record
    Columns: Integer;
    Lines: Integer;
  end;

const
  { os.F_OK, os.R_OK, os.W_OK, os.X_OK }
  SH_F_OK = 0;
  SH_X_OK = 1;
  SH_W_OK = 2;
  SH_R_OK = 4;
  {$IFDEF WINDOWS}
  COPY_BUFSIZE = 1024 * 1024;
  {$ELSE}
  COPY_BUFSIZE = 64 * 1024;
  {$ENDIF}

procedure CopyFileObj(FSrc, FDst: TStream; Length_: Int64 = 0);
function CopyFile(const Src, Dst: string;
  FollowSymlinks: Boolean = True): string;
procedure CopyMode(const Src, Dst: string; FollowSymlinks: Boolean = True);
procedure CopyStat(const Src, Dst: string; FollowSymlinks: Boolean = True);
function Copy(const Src, Dst: string;
  FollowSymlinks: Boolean = True): string;
function Copy2(const Src, Dst: string;
  FollowSymlinks: Boolean = True): string;
{ ignore_patterns(*patterns); the caller frees the result }
function IgnorePatterns(const Patterns: array of string): TShutilIgnore;
{ copytree(src, dst, symlinks, ignore, copy_function,
  ignore_dangling_symlinks, dirs_exist_ok); CopyFunction nil = copy2 }
function CopyTreeEx(const Src, Dst: string; Symlinks: Boolean;
  Ignore: TShutilIgnore; CopyFunction: TShutilCopyFunc;
  IgnoreDanglingSymlinks: Boolean; DirsExistOk: Boolean): string;
procedure CopyTree(const Src, Dst: string; Symlinks: Boolean = False;
  DirsExistOk: Boolean = False);
procedure CopyTreeIgnore(const Src, Dst: string; Symlinks: Boolean;
  IgnoreFn: TIgnoreFunc; DirsExistOk: Boolean);
{ rmtree(path, ignore_errors, onexc=) }
procedure RmTreeEx(const Path: string; IgnoreErrors: Boolean;
  OnExc: TShutilOnExc);
procedure RmTree(const Path: string; IgnoreErrors: Boolean = False);
{ True where rmtree uses the fd-based walk (rmtree.avoids_symlink_attacks) }
function RmTreeAvoidsSymlinkAttacks: Boolean;
{ move(src, dst, copy_function); CopyFunction nil = copy2 }
function Move(const Src, Dst: string;
  CopyFunction: TShutilCopyFunc = nil): string;

function GetArchiveFormats: TShutilFormatInfos;
procedure RegisterArchiveFormat(const Name: string;
  Func: TShutilArchiveFunc; const ExtraArgs: TShutilArgs;
  const Description: string = ''; SupportsRootDir: Boolean = False);
procedure UnregisterArchiveFormat(const Name: string);
function MakeArchive(const BaseName, Format: string;
  const RootDir: string = ''; HasRootDir: Boolean = False;
  const BaseDir: string = ''; HasBaseDir: Boolean = False;
  DryRun: Boolean = False; const Owner: string = '';
  HasOwner: Boolean = False; const Group: string = '';
  HasGroup: Boolean = False; Logger: TShutilLog = nil): string;
function GetUnpackFormats: TShutilFormatInfos;
procedure RegisterUnpackFormat(const Name: string;
  const Extensions: array of string; Func: TShutilUnpackFunc;
  const ExtraArgs: TShutilArgs; const Description: string = '');
procedure UnregisterUnpackFormat(const Name: string);
{ unpack_archive(filename, extract_dir, format, filter=); ExtractDir
  '' with HasExtractDir False is os.getcwd(); Format '' is None }
procedure UnpackArchive(const Filename: string;
  const ExtractDir: string = ''; HasExtractDir: Boolean = False;
  const Format: string = ''; const Filter: string = '';
  HasFilter: Boolean = False);

function OwnerNone: TShutilOwner;
function OwnerId(Id: Int64): TShutilOwner;
function OwnerName(const Name: string): TShutilOwner;
procedure Chown(const Path: string; const User, Group: TShutilOwner);
function GetTerminalSize(FallbackColumns: Integer = 80;
  FallbackLines: Integer = 24): TTerminalSize;
{ which(cmd, mode, path); '' is None }
function WhichEx(const Cmd: string; Mode: Integer; const Path: string;
  HasPath: Boolean): string;
function Which(const Cmd: string; PathEnv: string = ''): string;
function DiskUsage(const Path: string): TDiskUsage;
function SameFile(const A, B: string): Boolean;

{ the registries as at start-up (the built-in formats only) }
procedure ResetShutilRegistries;

{ Python exception class name of E, and repr() of a str }
function ShutilExcName(E: Exception): string;
function ShutilPyRepr(const S: string): string;
{ str(shutil.Error(list)) }
function ShutilErrorItemsRepr(const Items: TShutilErrorItems): string;

implementation

uses
  StrUtils, Math, PyAudit, OsPath, FnMatch, TarFileX, ZipFileX, Bz2X
  {$IFDEF UNIX}, BaseUnix, Unix, TermIO{$ENDIF}
  {$IFDEF LINUX}, PyErrors, OsPosix{$ENDIF}
  {$IFDEF WINDOWS}, PyErrors, Os, Windows{$ENDIF};

var
  { the path functions of this system }
  HostPath: TPathLib;

function ShutilPyRepr(const S: string): string;
begin
  { Python's repr of a file name }
  Result := TarPyStrRepr(S);
end;

{ ---- exceptions ---- }

function ErrnoName(E: EShutilOSError): string;
begin
  { Python shows None for a number that is not there }
  if E.HasErrno then
    Result := IntToStr(E.Errno)
  else
    Result := 'None';
end;

procedure EShutilOSError.Refresh;
var
  SE, Head: string;
begin
  if HasStrError then SE := StrError else SE := 'None';
  { the error of Windows comes first when there is one }
  if WinError <> 0 then
    Head := '[WinError ' + IntToStr(WinError) + '] ' + SE
  else
    Head := '[Errno ' + ErrnoName(Self) + '] ' + SE;
  { the names are shown behind the text }
  if HasFilename then
  begin
    if HasFilename2 then
      Message := Head + ': ' + ShutilPyRepr(Filename) + ' -> ' +
        ShutilPyRepr(Filename2)
    else
      Message := Head + ': ' + ShutilPyRepr(Filename);
  end
  else if HasErrno or HasStrError then
    Message := Head;
end;

constructor EShutilOSError.CreateErrno(AErrno: Integer;
  const AStrError: string);
begin
  { each of these fills in what is known and builds the message }
  inherited Create('');
  Errno := AErrno;
  HasErrno := True;
  StrError := AStrError;
  HasStrError := True;
  Refresh;
end;

constructor EShutilOSError.CreateErrnoFile(AErrno: Integer;
  const AStrError, AFilename: string);
begin
  inherited Create('');
  Errno := AErrno;
  HasErrno := True;
  StrError := AStrError;
  HasStrError := True;
  Filename := AFilename;
  HasFilename := True;
  Refresh;
end;

constructor EShutilOSError.CreateErrnoFile2(AErrno: Integer;
  const AStrError, AFilename, AFilename2: string);
begin
  inherited Create('');
  Errno := AErrno;
  HasErrno := True;
  StrError := AStrError;
  HasStrError := True;
  Filename := AFilename;
  HasFilename := True;
  Filename2 := AFilename2;
  HasFilename2 := True;
  Refresh;
end;

constructor EShutilOSError.CreateWin(AWinError: Integer;
  const AStrError, AFilename: string; AHasFilename: Boolean);
begin
  inherited Create('');
  WinError := AWinError;
  { 22 is "invalid argument"; WinErr sets a better number }
  Errno := 22;
  HasErrno := True;
  StrError := AStrError;
  HasStrError := True;
  Filename := AFilename;
  HasFilename := AHasFilename;
  Refresh;
end;

procedure EShutilOSError.SetFilename(const F: string);
begin
  Filename := F;
  HasFilename := True;
  { the message holds the name, so build it again }
  Refresh;
end;

function ShutilErrorItemsRepr(const Items: TShutilErrorItems): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(Items) do
  begin
    if I > 0 then
      Result := Result + ', ';
    { most items are a source, a target and the reason }
    if Items[I].IsTuple then
      Result := Result + '(' + ShutilPyRepr(Items[I].Src) + ', ' +
        ShutilPyRepr(Items[I].Dst) + ', ' + ShutilPyRepr(Items[I].Why) + ')'
    else
      Result := Result + ShutilPyRepr(Items[I].S);
  end;
  Result := Result + ']';
end;

constructor EShutilError.CreateList(const AItems: TShutilErrorItems);
begin
  inherited Create(ShutilErrorItemsRepr(AItems));
  { the program can go through the items }
  Items := System.Copy(AItems);
  IsList := True;
end;

function ShutilExcName(E: Exception): string;
begin
  { the classes further down must come after the special ones }
  if E is ESameFileError then Exit('SameFileError');
  if E is EShutilError then Exit('Error');
  if E is ESpecialFileError then Exit('SpecialFileError');
  if E is EExecError then Exit('ExecError');
  if E is EShutilReadError then Exit('ReadError');
  if E is EShutilFileNotFoundError then Exit('FileNotFoundError');
  if E is EShutilFileExistsError then Exit('FileExistsError');
  if E is EShutilNotADirectoryError then Exit('NotADirectoryError');
  if E is EShutilIsADirectoryError then Exit('IsADirectoryError');
  if E is EShutilPermissionError then Exit('PermissionError');
  if E is EShutilOSError then Exit('OSError');
  if E is ERegistryError then Exit('RegistryError');
  if E is EShutilValueError then Exit('ValueError');
  if E is EShutilTypeError then Exit('TypeError');
  if E is EShutilLookupError then Exit('LookupError');
  if E is EShutilKeyError then Exit('KeyError');
  if E is EShutilNotImplementedError then Exit('NotImplementedError');
  if E is EShutilAttributeError then Exit('AttributeError');
  { the errors of the zip unit tell their number only in the text }
  if E is EZipOSError then
  begin
    if AnsiStartsStr('[Errno 2]', E.Message) then Exit('FileNotFoundError');
    if AnsiStartsStr('[Errno 17]', E.Message) then Exit('FileExistsError');
    if AnsiStartsStr('[Errno 20]', E.Message) then Exit('NotADirectoryError');
    if AnsiStartsStr('[Errno 21]', E.Message) then Exit('IsADirectoryError');
    if AnsiStartsStr('[Errno 13]', E.Message) or
      AnsiStartsStr('[Errno 1]', E.Message) then Exit('PermissionError');
    Exit('OSError');
  end;
  if E is EBadZipFile then Exit('BadZipFile');
  if E is ELargeZipFile then Exit('LargeZipFile');
  if E is EZipValueError then Exit('ValueError');
  if E is EZipRuntimeError then Exit('RuntimeError');
  if E is EZipNotImplementedError then Exit('NotImplementedError');
  if E is EZipKeyError then Exit('KeyError');
  if E is EZipEOFError then Exit('EOFError');
  if E is EZipZlibError then Exit('error');
  if E is EZipAttributeError then Exit('AttributeError');
  { all others belong to the tar unit }
  Result := TarExcName(E);
end;

{ strerror() texts of glibc for the errno values shutil meets }
function ErrnoText(Code: Integer): string;
begin
  case Code of
    1: Result := 'Operation not permitted';
    2: Result := 'No such file or directory';
    5: Result := 'Input/output error';
    9: Result := 'Bad file descriptor';
    13: Result := 'Permission denied';
    16: Result := 'Device or resource busy';
    17: Result := 'File exists';
    18: Result := 'Invalid cross-device link';
    20: Result := 'Not a directory';
    21: Result := 'Is a directory';
    22: Result := 'Invalid argument';
    25: Result := 'Inappropriate ioctl for device';
    28: Result := 'No space left on device';
    30: Result := 'Read-only file system';
    36: Result := 'File name too long';
    39: Result := 'Directory not empty';
    40: Result := 'Too many levels of symbolic links';
  else
    { not in the list: ask the system }
    Result := SysErrorMessage(Code);
  end;
end;

{ the OSError subclass CPython picks for an errno }
function OsErrClass(Code: Integer): TClass;
begin
  case Code of
    2: Result := EShutilFileNotFoundError;
    17: Result := EShutilFileExistsError;
    20: Result := EShutilNotADirectoryError;
    21: Result := EShutilIsADirectoryError;
    1, 13: Result := EShutilPermissionError;
  else
    Result := EShutilOSError;
  end;
end;

type
  EShutilOSErrorClass = class of EShutilOSError;

function OsErr(Code: Integer; const AFile: string): EShutilOSError;
begin
  { the class, the number and its text belong together }
  Result := EShutilOSErrorClass(OsErrClass(Code)).CreateErrnoFile(Code,
    ErrnoText(Code), AFile);
end;

function OsErr2(Code: Integer; const A, B: string): EShutilOSError;
begin
  Result := EShutilOSErrorClass(OsErrClass(Code)).CreateErrnoFile2(Code,
    ErrnoText(Code), A, B);
end;

function OsErrNoFile(Code: Integer): EShutilOSError;
begin
  Result := EShutilOSErrorClass(OsErrClass(Code)).CreateErrno(Code,
    ErrnoText(Code));
end;

{ OSError(msg): one argument, no errno }
function OsErrMsg(const Msg: string): EShutilOSError;
begin
  Result := EShutilOSError.Create(Msg);
end;

{ ---- the os calls shutil makes ---- }

{ os.environ.get(Name); Has is False when unset (the C environment, so
  setenv/putenv calls are seen) }
function EnvGet(const Name: string; out Has: Boolean): string; forward;

type
  TOsStat = record
    Mode: LongWord;
    Ino: QWord;
    Dev: QWord;
    Nlink: QWord;
    Uid: LongWord;
    Gid: LongWord;
    Size: Int64;
    AtimeNs: Int64;
    MtimeNs: Int64;
  end;

  { os.DirEntry: name, d_type kind (cached like scandir) }
  TOsDirEntry = record
    Name: string;
    Path: string;
    Kind: Integer;   { 0 unknown, 1 dir, 2 symlink, 3 other }
  end;
  TOsDirEntries = array of TOsDirEntry;

const
  S_IFMT_ = $F000;
  S_IFDIR_ = $4000;
  S_IFREG_ = $8000;
  S_IFLNK_ = $A000;
  S_IFIFO_ = $1000;

function S_ISDIR_(M: LongWord): Boolean;
begin
  { the upper bits hold the type of the file }
  Result := (M and S_IFMT_) = S_IFDIR_;
end;

function S_ISLNK_(M: LongWord): Boolean;
begin
  Result := (M and S_IFMT_) = S_IFLNK_;
end;

function S_ISREG_(M: LongWord): Boolean;
begin
  Result := (M and S_IFMT_) = S_IFREG_;
end;

function S_ISFIFO_(M: LongWord): Boolean;
begin
  Result := (M and S_IFMT_) = S_IFIFO_;
end;

function S_IMODE_(M: LongWord): LongWord;
begin
  { the lower bits hold the permissions }
  Result := M and $FFF;
end;

{$IFDEF UNIX}
type
  TShTimespec = record
    tv_sec: Int64;
    tv_nsec: Int64;
  end;

const
  SH_AT_FDCWD = -100;
  SH_AT_SYMLINK_NOFOLLOW = $100;

function c_utimensat(DirFd: LongInt; Path: PChar; Times: Pointer;
  Flags: LongInt): LongInt; cdecl; external 'c' name 'utimensat';
function c_lchown(Path: PChar; Owner, Group: LongWord): LongInt; cdecl;
  external 'c' name 'lchown';
function c_chown(Path: PChar; Owner, Group: LongWord): LongInt; cdecl;
  external 'c' name 'chown';
function c_errno_location: PLongInt; cdecl;
  external 'c' name '__errno_location';
function libc_statvfs(Path: PChar; Buf: Pointer): LongInt;
  cdecl; external 'c' name 'statvfs';
function c_getenv(Name: PChar): PChar; cdecl; external 'c' name 'getenv';

{ errno of a failed libc call (FpGetErrno only sees syscalls made
  through the RTL) }
function LibcErrno: Integer;
begin
  Result := c_errno_location^;
end;

function DoStat(const P: string; Follow: Boolean; out St: TOsStat;
  out Err: Integer): Boolean;
var
  S: BaseUnix.Stat;
  R: LongInt;
begin
  St := Default(TOsStat);
  { with Follow a link stands for its target }
  if Follow then
    R := fpStat(P, S)
  else
    R := fpLstat(P, S);
  if R <> 0 then
  begin
    Err := fpgeterrno;
    Exit(False);
  end;
  Err := 0;
  St.Mode := S.st_mode;
  St.Ino := S.st_ino;
  St.Dev := S.st_dev;
  St.Nlink := S.st_nlink;
  St.Uid := S.st_uid;
  St.Gid := S.st_gid;
  St.Size := S.st_size;
  { both parts of the time in one number }
  St.AtimeNs := Int64(S.st_atime) * 1000000000 + Int64(S.st_atime_nsec);
  St.MtimeNs := Int64(S.st_mtime) * 1000000000 + Int64(S.st_mtime_nsec);
  Result := True;
end;

function DoFStat(Fd: LongInt; out St: TOsStat): Boolean;
var
  S: BaseUnix.Stat;
begin
  St := Default(TOsStat);
  { the same for a file that is open }
  if fpFStat(Fd, S) <> 0 then
    Exit(False);
  St.Mode := S.st_mode;
  St.Ino := S.st_ino;
  St.Dev := S.st_dev;
  St.Nlink := S.st_nlink;
  St.Size := S.st_size;
  Result := True;
end;
{$ENDIF}

{$IFDEF WINDOWS}
const
  SH_FILE_READ_ATTRIBUTES = $80;
  SH_FILE_WRITE_ATTRIBUTES = $100;
  SH_FILE_FLAG_BACKUP_SEMANTICS = $02000000;
  SH_FILE_FLAG_OPEN_REPARSE_POINT = $00200000;
  SH_FILE_ATTRIBUTE_REPARSE_POINT = $400;
  SH_IO_REPARSE_TAG_SYMLINK = $A000000C;
  SH_INVALID_FILE_ATTRIBUTES = DWORD($FFFFFFFF);

function SH_GetFileInformationByHandle(H: THandle;
  out Info: BY_HANDLE_FILE_INFORMATION): LongBool;
  stdcall; external 'kernel32.dll' name 'GetFileInformationByHandle';
function SH_FindFirstFileW(FileName: PWideChar;
  out FD: WIN32_FIND_DATAW): THandle;
  stdcall; external 'kernel32.dll' name 'FindFirstFileW';
function SH_FindNextFileW(H: THandle; out FD: WIN32_FIND_DATAW): LongBool;
  stdcall; external 'kernel32.dll' name 'FindNextFileW';
function SH_GetFileAttributesW(FileName: PWideChar): DWORD;
  stdcall; external 'kernel32.dll' name 'GetFileAttributesW';
function SH_SetFileAttributesW(FileName: PWideChar; Attr: DWORD): LongBool;
  stdcall; external 'kernel32.dll' name 'SetFileAttributesW';
function SH_ReadFile(H: THandle; Buf: Pointer; ToRead: DWORD;
  out Done: DWORD; Ovl: Pointer): LongBool;
  stdcall; external 'kernel32.dll' name 'ReadFile';
function SH_WriteFile(H: THandle; Buf: Pointer; ToWrite: DWORD;
  out Done: DWORD; Ovl: Pointer): LongBool;
  stdcall; external 'kernel32.dll' name 'WriteFile';
function SH_GetDiskFreeSpaceExW(Dir: PWideChar;
  out FreeToCaller, Total, TotalFree: QWord): LongBool;
  stdcall; external 'kernel32.dll' name 'GetDiskFreeSpaceExW';
function SH_CreateDirectoryW(Path: PWideChar; Sec: Pointer): LongBool;
  stdcall; external 'kernel32.dll' name 'CreateDirectoryW';
function SH_RemoveDirectoryW(Path: PWideChar): LongBool;
  stdcall; external 'kernel32.dll' name 'RemoveDirectoryW';
function SH_DeleteFileW(Path: PWideChar): LongBool;
  stdcall; external 'kernel32.dll' name 'DeleteFileW';
function SH_MoveFileExW(Src, Dst: PWideChar; Flags: DWORD): LongBool;
  stdcall; external 'kernel32.dll' name 'MoveFileExW';
function SH_CreateSymbolicLinkW(Link, Target: PWideChar;
  Flags: DWORD): Byte;
  stdcall; external 'kernel32.dll' name 'CreateSymbolicLinkW';
function SH_SetFileTime(H: THandle; C, A, W: PFileTime): LongBool;
  stdcall; external 'kernel32.dll' name 'SetFileTime';

{ CPython strips trailing dots, CR and LF from FormatMessage text. }
function WinErrorText(Code: DWORD): string;
begin
  Result := SysErrorMessage(Code);
  while (Length(Result) > 0) and
    { Python's messages have none of these at the end }
    (Result[Length(Result)] in ['.', #13, #10, ' ']) do
    SetLength(Result, Length(Result) - 1);
end;

{ OSError from a Win32 call, with errno from _dosmaperr }
function WinErr(Code: DWORD; const Path: string;
  HasPath: Boolean = True): EShutilOSError;
var
  E: Integer;
begin
  { the number that the C library would give }
  case Code of
    2, 3, 15, 53, 161, 206: E := 2;
    5, 32, 33, 19: E := 13;
    80, 183: E := 17;
    267: E := 20;
    145: E := 41;
  else
    E := 22;
  end;
  Result := EShutilOSErrorClass(OsErrClass(E)).CreateWin(Code,
    WinErrorText(Code), Path, HasPath);
  Result.Errno := E;
end;

function WinErr2(Code: DWORD; const A, B: string): EShutilOSError;
begin
  Result := WinErr(Code, A);
  Result.Filename2 := B;
  Result.HasFilename2 := True;
  Result.Refresh;
end;

{ The C runtime's open() maps Win32 errors to errno (_dosmaperr); this is
  what CPython's open(), and so shutil.copyfile, reports on Windows. }
function CrtErr(Code: DWORD; const Path: string): EShutilOSError;
var
  N: Integer;
begin
  case Code of
    ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND, ERROR_INVALID_DRIVE,
    ERROR_BAD_NETPATH, ERROR_BAD_PATHNAME, ERROR_FILENAME_EXCED_RANGE:
      N := 2;
    ERROR_ACCESS_DENIED, ERROR_SHARING_VIOLATION, ERROR_LOCK_VIOLATION,
    ERROR_WRITE_PROTECT:
      N := 13;
    ERROR_FILE_EXISTS, ERROR_ALREADY_EXISTS:
      N := 17;
    ERROR_DISK_FULL, ERROR_HANDLE_DISK_FULL:
      N := 28;
  else
    N := 22;
  end;
  Result := OsErr(N, Path);
end;

function FileTimeToNs(const FT: TFileTime): Int64;
begin
  { Windows counts from the year 1601, in steps of 100 ns }
  Result := (((Int64(FT.dwHighDateTime) shl 32) or
    Int64(FT.dwLowDateTime)) - 116444736000000000) * 100;
end;

function NsToFileTime(Ns: Int64): TFileTime;
var
  V: Int64;
begin
  { the way back }
  V := Ns div 100 + 116444736000000000;
  Result.dwLowDateTime := DWORD(V and $FFFFFFFF);
  Result.dwHighDateTime := DWORD(V shr 32);
end;

{ As CPython's os.stat/os.lstat on Windows: GetFileInformationByHandle on
  a handle opened with FILE_FLAG_BACKUP_SEMANTICS (directories too);
  st_dev/st_ino from the volume serial and file index, so samefile works;
  lstat opens a symlink itself (FILE_FLAG_OPEN_REPARSE_POINT) and reports
  S_IFLNK. }
function DoStat(const P: string; Follow: Boolean; out St: TOsStat;
  out Err: Integer): Boolean;
var
  H, FH: THandle;
  Info: BY_HANDLE_FILE_INFORMATION;
  FD: WIN32_FIND_DATAW;
  Attr, Flags: DWORD;
  IsLink: Boolean;
begin
  St := Default(TOsStat);
  Result := False;
  { not found, until something better is known }
  Err := 2;
  IsLink := False;
  if not Follow then
  begin
    Attr := SH_GetFileAttributesW(PWideChar(UnicodeString(P)));
    if Attr = SH_INVALID_FILE_ATTRIBUTES then
    begin
      Err := GetLastError;
      Exit;
    end;
    { it may be a link; the tag tells for sure }
    if (Attr and SH_FILE_ATTRIBUTE_REPARSE_POINT) <> 0 then
    begin
      FH := SH_FindFirstFileW(PWideChar(UnicodeString(P)), FD);
      if FH <> INVALID_HANDLE_VALUE then
      begin
        Windows.FindClose(FH);
        IsLink := FD.dwReserved0 = SH_IO_REPARSE_TAG_SYMLINK;
      end;
    end;
  end;
  Flags := SH_FILE_FLAG_BACKUP_SEMANTICS;
  { open the link itself }
  if IsLink then
    Flags := Flags or SH_FILE_FLAG_OPEN_REPARSE_POINT;
  { only its data is needed, so others may use the file }
  H := CreateFileW(PWideChar(UnicodeString(P)), SH_FILE_READ_ATTRIBUTES,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil,
    OPEN_EXISTING, Flags, 0);
  if H = INVALID_HANDLE_VALUE then
  begin
    Err := GetLastError;
    Exit;
  end;
  try
    if not SH_GetFileInformationByHandle(H, Info) then
    begin
      Err := GetLastError;
      Exit;
    end;
    { CPython attributes_to_mode }
    if (Info.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
      { a directory gets the x bits as well }
      St.Mode := $4000 or $49
    else
      St.Mode := $8000;
    if (Info.dwFileAttributes and FILE_ATTRIBUTE_READONLY) <> 0 then
      { r for all, or r and w for all }
      St.Mode := St.Mode or $124
    else
      St.Mode := St.Mode or $1B6;
    if IsLink then
      St.Mode := (St.Mode and not LongWord($F000)) or $A000;
    { the size comes in two halves }
    St.Size := (Int64(Info.nFileSizeHigh) shl 32) or
      Int64(Info.nFileSizeLow);
    St.Dev := Info.dwVolumeSerialNumber;
    { volume and index together name one file }
    St.Ino := (QWord(Info.nFileIndexHigh) shl 32) or
      QWord(Info.nFileIndexLow);
    St.Nlink := Info.nNumberOfLinks;
    St.AtimeNs := FileTimeToNs(Info.ftLastAccessTime);
    St.MtimeNs := FileTimeToNs(Info.ftLastWriteTime);
    Err := 0;
    Result := True;
  finally
    CloseHandle(H);
  end;
end;
{$ENDIF}

procedure OsStat(const P: string; Follow: Boolean; out St: TOsStat);
var
  Err: Integer;
begin
  if not DoStat(P, Follow, St, Err) then
    {$IFDEF WINDOWS}
    raise WinErr(Err, P);
    {$ELSE}
    raise OsErr(Err, P);
    {$ENDIF}
end;

{ os.path.exists / lexists / isdir / isfile / islink }
function PathExists(const P: string): Boolean;
var
  St: TOsStat;
  Err: Integer;
begin
  { a broken link does not exist, but lexists sees it }
  Result := DoStat(P, True, St, Err);
end;

function PathLexists(const P: string): Boolean;
var
  St: TOsStat;
  Err: Integer;
begin
  Result := DoStat(P, False, St, Err);
end;

function PathIsDir(const P: string): Boolean;
var
  St: TOsStat;
  Err: Integer;
begin
  Result := DoStat(P, True, St, Err) and S_ISDIR_(St.Mode);
end;

function PathIsFile(const P: string): Boolean;
var
  St: TOsStat;
  Err: Integer;
begin
  Result := DoStat(P, True, St, Err) and S_ISREG_(St.Mode);
end;

function PathIsLink(const P: string): Boolean;
var
  St: TOsStat;
  Err: Integer;
begin
  Result := DoStat(P, False, St, Err) and S_ISLNK_(St.Mode);
end;

function SameFile(const A, B: string): Boolean;
var
  SA, SB: TOsStat;
  Err: Integer;
begin
  { two names of one file }
  Result := DoStat(A, True, SA, Err) and DoStat(B, True, SB, Err) and
    (SA.Dev = SB.Dev) and (SA.Ino = SB.Ino);
end;

{ io.open(path, 'rb') / 'wb' as a file descriptor or handle }
{$IFDEF UNIX}
function OsOpenRead(const P: string): LongInt;
var
  St: TOsStat;
begin
  Result := fpOpen(P, O_RDONLY);
  if Result < 0 then
    raise OsErr(fpgeterrno, P);
  { opening a directory works, reading it would not }
  if DoFStat(Result, St) and S_ISDIR_(St.Mode) then
  begin
    fpClose(Result);
    raise OsErr(21, P);
  end;
end;

function OsOpenWrite(const P: string): LongInt;
begin
  { make it, or empty the old one }
  Result := fpOpen(P, O_WRONLY or O_CREAT or O_TRUNC, &666);
  if Result < 0 then
    raise OsErr(fpgeterrno, P);
end;

procedure OsCopyFd(InFd, OutFd: LongInt; const Src, Dst: string);
var
  Buf: array of Byte;
  N, W, Off: TSsize;
begin
  Buf := nil;
  SetLength(Buf, COPY_BUFSIZE);
  repeat
    { 0 bytes are the end of the file }
    N := fpRead(InFd, @Buf[0], COPY_BUFSIZE);
    if N < 0 then
      raise OsErrNoFile(fpgeterrno);
    Off := 0;
    { a write may take less than what it was given }
    while Off < N do
    begin
      W := fpWrite(OutFd, @Buf[Off], N - Off);
      if W < 0 then
        raise OsErrNoFile(fpgeterrno);
      Inc(Off, W);
    end;
  until N = 0;
end;
{$ENDIF}

procedure OsChmod(const P: string; Mode: LongWord);
{$IFDEF UNIX}
begin
  if fpChmod(P, Mode) <> 0 then
    raise OsErr(fpgeterrno, P);
end;
{$ELSE}
var
  Attr: DWORD;
begin
  { CPython win32_chmod: only the read-only attribute follows S_IWRITE }
  Attr := SH_GetFileAttributesW(PWideChar(UnicodeString(P)));
  if Attr = SH_INVALID_FILE_ATTRIBUTES then
    raise WinErr(GetLastError, P);
  { the bit for writing by the owner }
  if (Mode and $80) <> 0 then
    Attr := Attr and not DWORD(FILE_ATTRIBUTE_READONLY)
  else
    Attr := Attr or FILE_ATTRIBUTE_READONLY;
  if not SH_SetFileAttributesW(PWideChar(UnicodeString(P)), Attr) then
    raise WinErr(GetLastError, P);
end;
{$ENDIF}

{ os.utime(p, ns=(a, m), follow_symlinks=Follow) }
procedure OsUtimeNs(const P: string; ANs, MNs: Int64; Follow: Boolean);
{$IFDEF UNIX}
var
  T: array[0..1] of TShTimespec;
  Flags: LongInt;
begin
  T[0].tv_sec := ANs div 1000000000;
  T[0].tv_nsec := ANs mod 1000000000;
  { keep the part below one second positive }
  if T[0].tv_nsec < 0 then
  begin
    Inc(T[0].tv_nsec, 1000000000);
    Dec(T[0].tv_sec);
  end;
  T[1].tv_sec := MNs div 1000000000;
  T[1].tv_nsec := MNs mod 1000000000;
  if T[1].tv_nsec < 0 then
  begin
    Inc(T[1].tv_nsec, 1000000000);
    Dec(T[1].tv_sec);
  end;
  { the link itself, or the file it points to }
  if Follow then Flags := 0 else Flags := SH_AT_SYMLINK_NOFOLLOW;
  { os.utime reports no file name }
  if c_utimensat(SH_AT_FDCWD, PChar(P), @T[0], Flags) <> 0 then
    raise OsErrNoFile(LibcErrno);
end;
{$ELSE}
var
  H: THandle;
  A, M: TFileTime;
  Flags: DWORD;
begin
  { this flag is needed for directories }
  Flags := SH_FILE_FLAG_BACKUP_SEMANTICS;
  if not Follow then
    Flags := Flags or SH_FILE_FLAG_OPEN_REPARSE_POINT;
  H := CreateFileW(PWideChar(UnicodeString(P)), SH_FILE_WRITE_ATTRIBUTES,
    0, nil, OPEN_EXISTING, Flags, 0);
  if H = INVALID_HANDLE_VALUE then
    raise WinErr(GetLastError, P);
  try
    A := NsToFileTime(ANs);
    M := NsToFileTime(MNs);
    if not SH_SetFileTime(H, nil, @A, @M) then
      raise WinErr(GetLastError, P);
  finally
    CloseHandle(H);
  end;
end;
{$ENDIF}

procedure OsMkdir(const P: string; Mode: LongWord = &777);
begin
  {$IFDEF UNIX}
  if fpMkdir(P, Mode) <> 0 then
    raise OsErr(fpgeterrno, P);
  {$ELSE}
  if not SH_CreateDirectoryW(PWideChar(UnicodeString(P)), nil) then
    raise WinErr(GetLastError, P);
  {$ENDIF}
end;

procedure OsRmdir(const P: string);
begin
  {$IFDEF UNIX}
  if fpRmdir(P) <> 0 then
    raise OsErr(fpgeterrno, P);
  {$ELSE}
  if not SH_RemoveDirectoryW(PWideChar(UnicodeString(P))) then
    raise WinErr(GetLastError, P);
  {$ENDIF}
end;

{$IFDEF WINDOWS}
function RmIsLink(const P: string): Boolean; forward;
{$ENDIF}

procedure OsUnlink(const P: string);
begin
  {$IFDEF UNIX}
  if fpUnlink(P) <> 0 then
    raise OsErr(fpgeterrno, P);
  {$ELSE}
  { Py_DeleteFileW: a link to a directory goes like a directory }
  if RmIsLink(P) and
    ((GetFileAttributesW(PWideChar(UnicodeString(P))) and
    FILE_ATTRIBUTE_DIRECTORY) <> 0) then
  begin
    if not SH_RemoveDirectoryW(PWideChar(UnicodeString(P))) then
      raise WinErr(GetLastError, P);
  end
  else if not SH_DeleteFileW(PWideChar(UnicodeString(P))) then
    raise WinErr(GetLastError, P);
  {$ENDIF}
end;

procedure OsRename(const Src, Dst: string);
begin
  {$IFDEF UNIX}
  { replaces an existing file on Unix }
  if fpRename(Src, Dst) <> 0 then
    raise OsErr2(fpgeterrno, Src, Dst);
  {$ELSE}
  if not SH_MoveFileExW(PWideChar(UnicodeString(Src)),
    PWideChar(UnicodeString(Dst)), 0) then
    raise WinErr2(GetLastError, Src, Dst);
  {$ENDIF}
end;

procedure OsSymlink(const Target, LinkPath: string);
{$IFDEF UNIX}
begin
  if fpSymlink(PChar(Target), PChar(LinkPath)) <> 0 then
    raise OsErr2(fpgeterrno, Target, LinkPath);
end;
{$ELSE}
var
  Flags: DWORD;
begin
  Flags := 2;   { SYMBOLIC_LINK_FLAG_ALLOW_UNPRIVILEGED_CREATE }
  { Windows needs to know if the target is a directory }
  if PathIsDir(HostPath.Join([HostPath.DirName(LinkPath), Target])) then
    Flags := Flags or 1;
  if SH_CreateSymbolicLinkW(PWideChar(UnicodeString(LinkPath)),
    PWideChar(UnicodeString(Target)), Flags) = 0 then
    raise WinErr2(GetLastError, Target, LinkPath);
end;
{$ENDIF}

function OsReadlink(const P: string): string;
{$IFDEF UNIX}
var
  Buf: array of Char;
  N: TSsize;
  Size: Integer;
begin
  { the length is not known, so try with more and more room }
  Size := 4096;
  repeat
    Buf := nil;
    SetLength(Buf, Size);
    N := fpReadLink(PChar(P), @Buf[0], Size);
    if N < 0 then
      raise OsErr(fpgeterrno, P);
    { it did not fill the buffer, so it is complete }
    if N < Size then
    begin
      SetString(Result, PChar(@Buf[0]), N);
      Exit;
    end;
    Size := Size * 2;
  until False;
end;
{$ELSE}
begin
  try
    Result := Os.OsReadlink(P);
  except
    on E: EPyOSError do
      raise WinErr(E.WinError, P);
    on E: EPyValueError do
      raise EShutilValueError.Create(E.Message);
  end;
end;
{$ENDIF}

{ os.scandir(path) as a list }
function OsScandir(const P: string): TOsDirEntries;
{$IFDEF UNIX}
var
  D: pDir;
  E: pDirent;
  N: string;
  K: Integer;
begin
  Result := nil;
  D := fpOpenDir(P);
  if D = nil then
    raise OsErr(fpgeterrno, P);
  try
    repeat
      E := fpReadDir(D^);
      if E = nil then
        Break;
      N := StrPas(PChar(@E^.d_name[0]));
      { the directory itself and its parent }
      if (N = '.') or (N = '..') then
        Continue;
      { some file systems do not tell the type }
      case E^.d_type of
        0: K := 0;
        4: K := 1;
        10: K := 2;
      else
        K := 3;
      end;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)].Name := N;
      Result[High(Result)].Path := HostPath.Join([P, N]);
      Result[High(Result)].Kind := K;
    until False;
  finally
    fpCloseDir(D^);
  end;
end;
{$ELSE}
var
  H: THandle;
  FD: WIN32_FIND_DATAW;
  N: string;
  K: Integer;
  St: TOsStat;
  Err: Integer;
begin
  Result := nil;
  { a missing directory and a file have errors of their own }
  if not DoStat(P, True, St, Err) then
    raise WinErr(3, P);
  if not S_ISDIR_(St.Mode) then
    raise WinErr(267, P);
  { all entries }
  H := SH_FindFirstFileW(PWideChar(UnicodeString(HostPath.Join([P, '*']))),
    FD);
  if H = INVALID_HANDLE_VALUE then
    raise WinErr(GetLastError, P);
  try
    repeat
      N := UTF8Encode(UnicodeString(PWideChar(@FD.cFileName[0])));
      if (N = '.') or (N = '..') then
        Continue;
      if ((FD.dwFileAttributes and SH_FILE_ATTRIBUTE_REPARSE_POINT) <> 0)
        and (FD.dwReserved0 = SH_IO_REPARSE_TAG_SYMLINK) then
        K := 2
      else if (FD.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
        K := 1
      else
        K := 3;
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)].Name := N;
      Result[High(Result)].Path := HostPath.Join([P, N]);
      Result[High(Result)].Kind := K;
    until not SH_FindNextFileW(H, FD);
  finally
    Windows.FindClose(H);
  end;
end;
{$ENDIF}

{ _rmtree_islink: a link, or a junction of Windows, which rmtree must not
  enter either }
function RmIsLink(const P: string): Boolean;
begin
  Result := PathIsLink(P);
  {$IFDEF WINDOWS}
  try
    Result := Result or
      { IO_REPARSE_TAG_MOUNT_POINT }
      (Os.OsLstat(P).st_reparse_tag = LongWord($A0000003));
  except
    on EPyOSError do
      ;
  end;
  {$ENDIF}
end;

function EntryIsSymlink(const E: TOsDirEntry): Boolean;
begin
  { not known yet: ask the file system }
  if E.Kind = 0 then
    Result := PathIsLink(E.Path)
  else
    Result := E.Kind = 2;
end;

{ DirEntry.is_dir(follow_symlinks=Follow); errors read as False }
function EntryIsDir(const E: TOsDirEntry; Follow: Boolean = True): Boolean;
begin
  if (E.Kind = 2) or (E.Kind = 0) then
  begin
    if Follow then
      Result := PathIsDir(E.Path)
    else
      { a link counts as a directory only when it is followed }
      Result := (E.Kind = 0) and PathIsDir(E.Path) and
        not PathIsLink(E.Path);
  end
  else
    Result := E.Kind = 1;
end;

function EnvGet(const Name: string; out Has: Boolean): string;
{$IFDEF UNIX}
var
  P: PChar;
begin
  { the RTL has a copy that misses later changes }
  P := c_getenv(PChar(Name));
  Has := P <> nil;
  if Has then Result := StrPas(P) else Result := '';
end;
{$ELSE}
begin
  Result := SysUtils.GetEnvironmentVariable(Name);
  Has := Result <> '';
end;
{$ENDIF}

function OsAccess(const P: string; Mode: Integer): Boolean;
begin
  {$IFDEF UNIX}
  Result := fpAccess(P, Mode) = 0;
  {$ELSE}
  Result := PathExists(P);
  { writing needs the attribute as well }
  if Result and ((Mode and SH_W_OK) <> 0) then
    Result := (SH_GetFileAttributesW(PWideChar(UnicodeString(P))) and
      FILE_ATTRIBUTE_READONLY) = 0;
  {$ENDIF}
end;

function OsGetcwd: string;
begin
  Result := GetCurrentDir;
end;

procedure OsChdir(const P: string);
begin
  {$IFDEF UNIX}
  if fpChdir(P) <> 0 then
    raise OsErr(fpgeterrno, P);
  {$ELSE}
  if not SetCurrentDir(P) then
    raise WinErr(GetLastError, P);
  {$ENDIF}
end;

{ os.makedirs(name, mode=0o777, exist_ok) }
procedure OsMakedirs(const Name: string; ExistOk: Boolean);
var
  HT: TStringPair;
  Head, Tail: string;
begin
  HT := HostPath.Split(Name);
  Head := HT.Head;
  Tail := HT.Tail;
  { the name ends with a slash }
  if Tail = '' then
  begin
    HT := HostPath.Split(Head);
    Head := HT.Head;
    Tail := HT.Tail;
  end;
  { make the parents first }
  if (Head <> '') and (Tail <> '') and not PathExists(Head) then
  begin
    try
      OsMakedirs(Head, ExistOk);
    except
      { somebody else was faster: fine }
      on EShutilFileExistsError do
        ;
    end;
    if Tail = HostPath.CurDirStr then
      Exit;
  end;
  try
    OsMkdir(Name);
  except
    on E: EShutilOSError do
      { it may be there already when ExistOk is set }
      if (not ExistOk) or not PathIsDir(Name) then
        raise;
  end;
end;

{ ---- copying ---- }

procedure CopyFileObj(FSrc, FDst: TStream; Length_: Int64 = 0);
var
  Buf: array of Byte;
  N: LongInt;
begin
  { 0 stands for the usual size }
  if Length_ = 0 then
    Length_ := COPY_BUFSIZE;
  Buf := nil;
  SetLength(Buf, Length_);
  repeat
    N := FSrc.Read(Buf[0], Length_);
    if N <= 0 then
      Break;
    FDst.WriteBuffer(Buf[0], N);
  until False;
end;

{ copy the bytes of Src into a new Dst (the 'with open' blocks) }
procedure CopyData(const Src, Dst: string);
{$IFDEF UNIX}
var
  InFd, OutFd: LongInt;
begin
  { open the source first, so that an error leaves the target alone }
  InFd := OsOpenRead(Src);
  try
    try
      OutFd := OsOpenWrite(Dst);
    except
      on E: EShutilIsADirectoryError do
      begin
        { Issue 43219, raise a less confusing exception }
        if not PathExists(Dst) then
          raise EShutilFileNotFoundError.Create('Directory does not exist: ' +
            Dst)
        else
          raise;
      end;
    end;
    try
      OsCopyFd(InFd, OutFd, Src, Dst);
    finally
      fpClose(OutFd);
    end;
  finally
    fpClose(InFd);
  end;
end;
{$ELSE}
{ Win32 handles so the error is the one from the failing open, reported
  as CPython's open() does on Windows (C-runtime errno). Opening a
  directory for writing fails with ERROR_ACCESS_DENIED, which is
  CPython's [Errno 13] for copyfile onto a directory. }
var
  InH, OutH: THandle;
  Buf: array of Byte;
  N, W: DWORD;
begin
  Buf := nil;
  SetLength(Buf, 65536);
  InH := CreateFileW(PWideChar(UnicodeString(Src)), GENERIC_READ,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil,
    OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if InH = INVALID_HANDLE_VALUE then
    raise CrtErr(GetLastError, Src);
  try
    OutH := CreateFileW(PWideChar(UnicodeString(Dst)), GENERIC_WRITE, 0,
      nil, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
    if OutH = INVALID_HANDLE_VALUE then
      raise CrtErr(GetLastError, Dst);
    try
      repeat
        if not SH_ReadFile(InH, @Buf[0], Length(Buf), N, nil) then
          raise CrtErr(GetLastError, Src);
        if N > 0 then
          { less written than read means that the disk is full }
          if not SH_WriteFile(OutH, @Buf[0], N, W, nil) or (W <> N) then
            raise CrtErr(GetLastError, Dst);
      until N = 0;
    finally
      CloseHandle(OutH);
    end;
  finally
    CloseHandle(InH);
  end;
end;
{$ENDIF}

{ SrcRepr: repr() of the src argument (a DirEntry when copytree passes
  one: "<DirEntry 'name'>") }
function CopyFileImpl(const Src, Dst: string; FollowSymlinks: Boolean;
  const SrcRepr: string): string;
var
  St: TOsStat;
  Err, I: Integer;
  Fn: string;
begin
  PyAudit.AuditEvent('shutil.copyfile', [Src, Dst]);
  { copying a file onto itself would empty it }
  if SameFile(Src, Dst) then
    raise ESameFileError.Create(SrcRepr + ' and ' +
      ShutilPyRepr(Dst) + ' are the same file');
  for I := 0 to 1 do
  begin
    { a pipe would block for ever }
    if I = 0 then Fn := Src else Fn := Dst;
    if DoStat(Fn, True, St, Err) then
      if S_ISFIFO_(St.Mode) then
        raise ESpecialFileError.Create('`' + Fn + '` is a named pipe');
  end;
  { copy the link, not what it points to }
  if (not FollowSymlinks) and PathIsLink(Src) then
    OsSymlink(OsReadlink(Src), Dst)
  else
    CopyData(Src, Dst);
  Result := Dst;
end;

function CopyFile(const Src, Dst: string;
  FollowSymlinks: Boolean = True): string;
begin
  Result := CopyFileImpl(Src, Dst, FollowSymlinks, ShutilPyRepr(Src));
end;

procedure CopyMode(const Src, Dst: string; FollowSymlinks: Boolean = True);
var
  St: TOsStat;
begin
  PyAudit.AuditEvent('shutil.copymode', [Src, Dst]);
  { both are links: work on the links themselves }
  if (not FollowSymlinks) and PathIsLink(Src) and PathIsLink(Dst) then
  begin
    {$IFDEF WINDOWS}
    OsStat(Src, False, St);
    OsChmod(Dst, S_IMODE_(St.Mode));
    {$ENDIF}
    { no lchmod on Linux: nothing to do }
    Exit;
  end;
  { only the permissions }
  OsStat(Src, True, St);
  OsChmod(Dst, S_IMODE_(St.Mode));
end;

{$IFDEF LINUX}
{ _copyxattr: the extended attributes, of the links themselves if Follow is
  False. A file system or a right that is not there is no error }
procedure CopyXattrs(const Src, Dst: string; Follow: Boolean);
var
  Names: TStringArray;
  I: Integer;
begin
  Names := nil;
  try
    Names := OsPosix.ListXattr(Src, Follow);
  except
    on E: EPyOSError do
    begin
      if (E.Errno <> ESysEOPNOTSUPP) and (E.Errno <> ESysENODATA) and
        (E.Errno <> ESysEINVAL) then
        raise OsErr(E.Errno, Src);
      Exit;
    end;
  end;
  for I := 0 to High(Names) do
    try
      OsPosix.SetXattr(Dst, Names[I],
        OsPosix.GetXattr(Src, Names[I], Follow), 0, Follow);
    except
      on E: EPyOSError do
        if (E.Errno <> ESysEPERM) and (E.Errno <> ESysEOPNOTSUPP) and
          (E.Errno <> ESysENODATA) and (E.Errno <> ESysEINVAL) and
          (E.Errno <> ESysEACCES) then
          raise OsErr(E.Errno, Dst);
    end;
end;
{$ENDIF}

procedure CopyStat(const Src, Dst: string; FollowSymlinks: Boolean = True);
var
  Follow: Boolean;
  St: TOsStat;
begin
  PyAudit.AuditEvent('shutil.copystat', [Src, Dst]);
  { follow unless both are links }
  Follow := FollowSymlinks or not (PathIsLink(Src) and PathIsLink(Dst));
  OsStat(Src, Follow, St);
  OsUtimeNs(Dst, St.AtimeNs, St.MtimeNs, Follow);
  {$IFDEF LINUX}
  { before the chmod, as a file may be read-only after it }
  CopyXattrs(Src, Dst, Follow);
  {$ENDIF}
  {$IFDEF WINDOWS}
  if Follow then
    OsChmod(Dst, S_IMODE_(St.Mode))
  else
    OsChmod(Dst, S_IMODE_(St.Mode));
  {$ELSE}
  { os.chmod does not support follow_symlinks=False here: _nop }
  if Follow then
    OsChmod(Dst, S_IMODE_(St.Mode));
  {$ENDIF}
end;

function CopyImpl(const Src, Dst: string; FollowSymlinks: Boolean;
  const SrcRepr: string): string;
var
  D: string;
begin
  D := Dst;
  if PathIsDir(D) then
    { into a directory: under the same name }
    D := HostPath.Join([D, HostPath.BaseName(Src)]);
  CopyFileImpl(Src, D, FollowSymlinks, SrcRepr);
  { the permissions as well }
  CopyMode(Src, D, FollowSymlinks);
  Result := D;
end;

function Copy2Impl(const Src, Dst: string; FollowSymlinks: Boolean;
  const SrcRepr: string): string;
var
  D: string;
begin
  D := Dst;
  if PathIsDir(D) then
    D := HostPath.Join([D, HostPath.BaseName(Src)]);
  CopyFileImpl(Src, D, FollowSymlinks, SrcRepr);
  { permissions and times as well }
  CopyStat(Src, D, FollowSymlinks);
  Result := D;
end;

function Copy(const Src, Dst: string;
  FollowSymlinks: Boolean = True): string;
begin
  { the messages show the name in quotes }
  Result := CopyImpl(Src, Dst, FollowSymlinks, ShutilPyRepr(Src));
end;

function Copy2(const Src, Dst: string;
  FollowSymlinks: Boolean = True): string;
begin
  Result := Copy2Impl(Src, Dst, FollowSymlinks, ShutilPyRepr(Src));
end;

{ copy_function(srcobj, dstname): copytree passes the DirEntry to
  copy and copy2 (use_srcentry) }
procedure CallCopyFunction(CopyFunction: TShutilCopyFunc;
  const SrcName, EntryName, DstName: string);
var
  R: string;
begin
  if CopyFunction = @Copy2 then
    Copy2Impl(SrcName, DstName, True, '<DirEntry ' + ShutilPyRepr(EntryName)
      + '>')
  else if CopyFunction = @Copy then
    CopyImpl(SrcName, DstName, True, '<DirEntry ' + ShutilPyRepr(EntryName)
      + '>')
  else
  begin
    { a function of the program; its result is not needed }
    R := CopyFunction(SrcName, DstName, True);
    if R = '' then ;
  end;
end;

function TShutilIgnorePatterns.Ignored(const Dir: string;
  const Names: TStringArray): TStringArray;
var
  I, J, K: Integer;
  Dup: Boolean;
begin
  Result := nil;
  for I := 0 to High(Patterns) do
    for J := 0 to High(Names) do
      { a name that fits several patterns is listed once }
      if FnMatch.FnMatch(Names[J], Patterns[I],
        {$IFDEF WINDOWS}pfNt{$ELSE}pfPosix{$ENDIF}) then
      begin
        Dup := False;
        for K := 0 to High(Result) do
          if Result[K] = Names[J] then
            Dup := True;
        if not Dup then
        begin
          SetLength(Result, Length(Result) + 1);
          Result[High(Result)] := Names[J];
        end;
      end;
end;

function IgnorePatterns(const Patterns: array of string): TShutilIgnore;
var
  R: TShutilIgnorePatterns;
  I: Integer;
begin
  { the caller frees the object }
  R := TShutilIgnorePatterns.Create;
  SetLength(R.Patterns, Length(Patterns));
  for I := 0 to High(Patterns) do
    R.Patterns[I] := Patterns[I];
  Result := R;
end;

procedure AddItem(var Items: TShutilErrorItems; const Src, Dst,
  Why: string);
begin
  { one more error for the list at the end }
  SetLength(Items, Length(Items) + 1);
  Items[High(Items)].IsTuple := True;
  Items[High(Items)].Src := Src;
  Items[High(Items)].Dst := Dst;
  Items[High(Items)].Why := Why;
end;

{ errors.extend(err.args[0]) }
procedure ExtendItems(var Items: TShutilErrorItems; E: EShutilError);
var
  I: Integer;
  S: string;
begin
  if E.IsList then
  begin
    { the errors of a directory below }
    for I := 0 to High(E.Items) do
    begin
      SetLength(Items, Length(Items) + 1);
      Items[High(Items)] := E.Items[I];
    end;
  end
  else
  begin
    { a str argument: extend() adds its characters }
    S := E.Message;
    I := 1;
    while I <= Length(S) do
    begin
      SetLength(Items, Length(Items) + 1);
      Items[High(Items)].IsTuple := False;
      { one code point (UTF-8 sequence) }
      if (Ord(S[I]) and $E0) = $C0 then
        Items[High(Items)].S := System.Copy(S, I, 2)
      else if (Ord(S[I]) and $F0) = $E0 then
        Items[High(Items)].S := System.Copy(S, I, 3)
      else if (Ord(S[I]) and $F8) = $F0 then
        Items[High(Items)].S := System.Copy(S, I, 4)
      else
        Items[High(Items)].S := S[I];
      Inc(I, Length(Items[High(Items)].S));
    end;
  end;
end;

function DoCopyTree(const Src, Dst: string; Symlinks: Boolean;
  Ignore: TShutilIgnore; CopyFunction: TShutilCopyFunc;
  IgnoreDanglingSymlinks, DirsExistOk: Boolean): string; forward;

function CopyTreeEntries(const Entries: TOsDirEntries;
  const Src, Dst: string; Symlinks: Boolean; Ignore: TShutilIgnore;
  CopyFunction: TShutilCopyFunc; IgnoreDanglingSymlinks,
  DirsExistOk: Boolean): string;
var
  Names, IgnoredNames: TStringArray;
  Errors: TShutilErrorItems;
  I, K: Integer;
  SrcName, DstName, LinkTo: string;
  Skip: Boolean;
begin
  { ask which names to leave out }
  IgnoredNames := nil;
  if Ignore <> nil then
  begin
    Names := nil;
    SetLength(Names, Length(Entries));
    for I := 0 to High(Entries) do
      Names[I] := Entries[I].Name;
    IgnoredNames := Ignore.Ignored(Src, Names);
  end;
  { make the target first }
  OsMakedirs(Dst, DirsExistOk);
  Errors := nil;
  for I := 0 to High(Entries) do
  begin
    Skip := False;
    for K := 0 to High(IgnoredNames) do
      if IgnoredNames[K] = Entries[I].Name then
        Skip := True;
    if Skip then
      Continue;
    { the same name on both sides }
    SrcName := HostPath.Join([Src, Entries[I].Name]);
    DstName := HostPath.Join([Dst, Entries[I].Name]);
    { one bad file does not stop the others }
    try
      if EntryIsSymlink(Entries[I]) then
      begin
        { a link: copy it or what it points to }
        LinkTo := OsReadlink(SrcName);
        if Symlinks then
        begin
          OsSymlink(LinkTo, DstName);
          CopyStat(SrcName, DstName, not Symlinks);
        end
        else
        begin
          { the target does not exist; only leave it out when asked to }
          if (not PathExists(LinkTo)) and IgnoreDanglingSymlinks then
            Continue;
          if EntryIsDir(Entries[I]) then
            DoCopyTree(SrcName, DstName, Symlinks, Ignore, CopyFunction,
              IgnoreDanglingSymlinks, DirsExistOk)
          else
            CallCopyFunction(CopyFunction, SrcName, Entries[I].Name, DstName);
        end;
      end
      { a directory: go down }
      else if EntryIsDir(Entries[I]) then
        DoCopyTree(SrcName, DstName, Symlinks, Ignore, CopyFunction,
          IgnoreDanglingSymlinks, DirsExistOk)
      else
        CallCopyFunction(CopyFunction, SrcName, Entries[I].Name, DstName);
    except
      { a list from below }
      on E: EShutilError do
        ExtendItems(Errors, E);
      on E: EShutilOSError do
        { a single error }
        AddItem(Errors, SrcName, DstName, E.Message);
    end;
  end;
  try
    { the times last, as copying files changes them }
    CopyStat(Src, Dst);
  except
    on E: EShutilOSError do
      { Windows cannot set the times of all directories }
      if E.WinError = 0 then
        AddItem(Errors, Src, Dst, E.Message);
  end;
  { report all errors together }
  if Errors <> nil then
    raise EShutilError.CreateList(Errors);
  Result := Dst;
end;

function DoCopyTree(const Src, Dst: string; Symlinks: Boolean;
  Ignore: TShutilIgnore; CopyFunction: TShutilCopyFunc;
  IgnoreDanglingSymlinks, DirsExistOk: Boolean): string;
var
  Entries: TOsDirEntries;
begin
  PyAudit.AuditEvent('shutil.copytree', [Src, Dst]);
  { read the list before anything is changed }
  Entries := OsScandir(Src);
  Result := CopyTreeEntries(Entries, Src, Dst, Symlinks, Ignore,
    CopyFunction, IgnoreDanglingSymlinks, DirsExistOk);
end;

function CopyTreeEx(const Src, Dst: string; Symlinks: Boolean;
  Ignore: TShutilIgnore; CopyFunction: TShutilCopyFunc;
  IgnoreDanglingSymlinks: Boolean; DirsExistOk: Boolean): string;
begin
  if not Assigned(CopyFunction) then
    { Copy2 keeps the times }
    CopyFunction := @Copy2;
  Result := DoCopyTree(Src, Dst, Symlinks, Ignore, CopyFunction,
    IgnoreDanglingSymlinks, DirsExistOk);
end;

procedure CopyTree(const Src, Dst: string; Symlinks: Boolean = False;
  DirsExistOk: Boolean = False);
begin
  CopyTreeEx(Src, Dst, Symlinks, nil, nil, False, DirsExistOk);
end;

type
  TFuncIgnore = class(TShutilIgnore)
  public
    Fn: TIgnoreFunc;
    function Ignored(const Dir: string;
      const Names: TStringArray): TStringArray; override;
  end;

function TFuncIgnore.Ignored(const Dir: string;
  const Names: TStringArray): TStringArray;
begin
  { calls the function of the program }
  Result := Fn(Dir, Names);
end;

procedure CopyTreeIgnore(const Src, Dst: string; Symlinks: Boolean;
  IgnoreFn: TIgnoreFunc; DirsExistOk: Boolean);
var
  Ig: TFuncIgnore;
begin
  if not Assigned(IgnoreFn) then
  begin
    CopyTree(Src, Dst, Symlinks, DirsExistOk);
    Exit;
  end;
  Ig := TFuncIgnore.Create;
  try
    Ig.Fn := IgnoreFn;
    CopyTreeEx(Src, Dst, Symlinks, Ig, nil, False, DirsExistOk);
  finally
    Ig.Free;
  end;
end;

{ ---- rmtree ---- }

type
  TRmCtx = record
    IgnoreErrors: Boolean;
    OnExc: TShutilOnExc;
  end;

{ onexc(func, path, exc); False when the caller must re-raise }
function RmHandled(const Ctx: TRmCtx; const FuncName, Path: string;
  E: Exception): Boolean;
begin
  { pretend that nothing happened }
  if Ctx.IgnoreErrors then
    Exit(True);
  if Assigned(Ctx.OnExc) then
  begin
    { the program decides, and may raise an error itself }
    Ctx.OnExc(FuncName, Path, E);
    Exit(True);
  end;
  Result := False;
end;

{$IFDEF UNIX}
type
  TRmItem = record
    Func: string;            { 'lstat', 'close' or 'rmdir' }
    Fd: LongInt;
    Path: string;
    HasEntry: Boolean;
    EntryName: string;
  end;
  TRmStack = array of TRmItem;

procedure RmPush(var Stack: TRmStack; const Func: string; Fd: LongInt;
  const Path: string; HasEntry: Boolean; const EntryName: string);
{ the last one pushed is done first }
begin
  SetLength(Stack, Length(Stack) + 1);
  Stack[High(Stack)].Func := Func;
  Stack[High(Stack)].Fd := Fd;
  Stack[High(Stack)].Path := Path;
  Stack[High(Stack)].HasEntry := HasEntry;
  Stack[High(Stack)].EntryName := EntryName;
end;

function RmPop(var Stack: TRmStack): TRmItem;
begin
  Result := Stack[High(Stack)];
  SetLength(Stack, Length(Stack) - 1);
end;

{ _rmtree_safe_fd: the same steps over path names (the dir_fd calls
  become calls on the joined path; errors carry the names CPython's
  dir_fd calls report) }
procedure RmTreeSafeFdStep(var Stack: TRmStack; const Ctx: TRmCtx);
var
  It: TRmItem;
  Func, Name, FullName: string;
  OrigSt, FdSt: TOsStat;
  Err: Integer;
  TopFd: LongInt;
  Entries: TOsDirEntries;
  I: Integer;
  IsDir: Boolean;
begin
  { one step; it may push more }
  It := RmPop(Stack);
  Func := It.Func;
  { the name that an error shows }
  if It.HasEntry then Name := It.EntryName else Name := It.Path;
  try
    if Func = 'close' then
    begin
      if fpClose(It.Fd) <> 0 then
        raise OsErrNoFile(fpgeterrno);
      Exit;
    end;
    { it is empty by now }
    if Func = 'rmdir' then
    begin
      if fpRmdir(It.Path) <> 0 then
        raise OsErr(fpgeterrno, Name);
      Exit;
    end;
    { what it is now }
    if not DoStat(It.Path, False, OrigSt, Err) then
      raise OsErr(Err, Name);
    Func := 'open';
    { open it, then check that it is still the same }
    TopFd := fpOpen(It.Path, O_RDONLY or O_NONBLOCK);
    if TopFd < 0 then
      raise OsErr(fpgeterrno, Name);
    Func := 'islink';
    try
      if (not DoFStat(TopFd, FdSt)) or (FdSt.Ino <> OrigSt.Ino) or
        (FdSt.Dev <> OrigSt.Dev) then
        { it was replaced by a link in between }
        raise OsErrMsg('Cannot call rmtree on a symbolic link');
      { pushed first, so it runs after everything inside is gone }
      RmPush(Stack, 'rmdir', It.Fd, It.Path, It.HasEntry, It.EntryName);
    finally
      { the descriptor is always closed }
      RmPush(Stack, 'close', TopFd, It.Path, It.HasEntry, It.EntryName);
    end;
    Func := 'scandir';
    Entries := OsScandir(It.Path);
    for I := 0 to High(Entries) do
    begin
      FullName := HostPath.Join([It.Path, Entries[I].Name]);
      IsDir := (Entries[I].Kind = 1) or
        ((Entries[I].Kind = 0) and DoStat(FullName, False, FdSt, Err) and
        S_ISDIR_(FdSt.Mode));
      { a directory: put it on the stack for later }
      if IsDir then
      begin
        RmPush(Stack, 'lstat', TopFd, FullName, True, Entries[I].Name);
        Continue;
      end;
      try
        { everything else can be deleted at once }
        if fpUnlink(FullName) <> 0 then
          raise OsErr(fpgeterrno, Entries[I].Name);
      except
        on E: EShutilOSError do
          { the program may want to go on }
          if not RmHandled(Ctx, 'unlink', FullName, E) then
            raise;
      end;
    end;
  except
    on E: EShutilOSError do
    begin
      { errors show the whole path }
      E.SetFilename(It.Path);
      if not RmHandled(Ctx, Func, It.Path, E) then
        raise;
    end;
  end;
end;
{$ELSE}
{ os.walk(top, topdown=False, onerror) for _rmtree_unsafe }
procedure RmTreeUnsafeWalk(const Top: string; const Ctx: TRmCtx);
var
  Entries: TOsDirEntries;
  I: Integer;
  Full: string;

  { a junction counts as a file: _walk_symlinks_as_files }
  function IsRealDir(const E: TOsDirEntry): Boolean;
  begin
    Result := EntryIsDir(E, False) and not RmIsLink(E.Path);
  end;

begin
  try
    Entries := OsScandir(Top);
  except
    on E: EShutilOSError do
    begin
      if not RmHandled(Ctx, 'scandir', E.Filename, E) then
        raise;
      Exit;
    end;
  end;
  { walk into real directories first (bottom-up) }
  for I := 0 to High(Entries) do
    if IsRealDir(Entries[I]) then
      RmTreeUnsafeWalk(Entries[I].Path, Ctx);
  for I := 0 to High(Entries) do
  begin
    Full := HostPath.Join([Top, Entries[I].Name]);
    { the directories are empty now }
    if IsRealDir(Entries[I]) then
      try
        OsRmdir(Full);
      except
        on E: EShutilOSError do
          if not RmHandled(Ctx, 'rmdir', Full, E) then
            raise;
      end;
  end;
  for I := 0 to High(Entries) do
  begin
    Full := HostPath.Join([Top, Entries[I].Name]);
    { then the files and the links }
    if not IsRealDir(Entries[I]) then
      try
        OsUnlink(Full);
      except
        on E: EShutilOSError do
          if not RmHandled(Ctx, 'unlink', Full, E) then
            raise;
      end;
  end;
end;
{$ENDIF}

function RmTreeAvoidsSymlinkAttacks: Boolean;
begin
  {$IFDEF UNIX}
  Result := True;
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

procedure RmTreeEx(const Path: string; IgnoreErrors: Boolean;
  OnExc: TShutilOnExc);
var
  Ctx: TRmCtx;
  {$IFDEF UNIX}
  Stack: TRmStack;
  It: TRmItem;
  {$ENDIF}
begin
  PyAudit.AuditEvent('shutil.rmtree', [Path, nil]);
  Ctx.IgnoreErrors := IgnoreErrors;
  Ctx.OnExc := OnExc;
  {$IFDEF UNIX}
  Stack := nil;
  { start with the directory itself }
  RmPush(Stack, 'lstat', -1, Path, False, '');
  try
    while Length(Stack) > 0 do
      RmTreeSafeFdStep(Stack, Ctx);
  finally
    { after an error close what is still open }
    while Length(Stack) > 0 do
    begin
      It := RmPop(Stack);
      if It.Func <> 'close' then
        Continue;
      { there is nobody to tell about another error }
      if fpClose(It.Fd) <> 0 then
        ;
    end;
  end;
  {$ELSE}
  try
    { the target of a link must not be emptied }
    if RmIsLink(Path) then
      raise OsErrMsg('Cannot call rmtree on a symbolic link');
  except
    on E: EShutilOSError do
    begin
      if not RmHandled(Ctx, 'islink', Path, E) then
        raise;
      Exit;
    end;
  end;
  RmTreeUnsafeWalk(Path, Ctx);
  try
    { last of all the directory itself }
    OsRmdir(Path);
  except
    on E: EShutilOSError do
      if not RmHandled(Ctx, 'rmdir', Path, E) then
        raise;
  end;
  {$ENDIF}
end;

procedure RmTree(const Path: string; IgnoreErrors: Boolean = False);
begin
  RmTreeEx(Path, IgnoreErrors, nil);
end;

{ ---- move ---- }

function BaseNameStripped(const P: string): string;
var
  S: string;
begin
  S := P;
  {$IFDEF WINDOWS}
  { without the slashes at the end, or the name would be empty }
  while (S <> '') and (S[Length(S)] in ['\', '/']) do
  {$ELSE}
  while (S <> '') and (S[Length(S)] = '/') do
  {$ENDIF}
    SetLength(S, Length(S) - 1);
  Result := HostPath.BaseName(S);
end;

function DestInSrc(const Src, Dst: string): Boolean;
var
  S, D: string;
begin
  S := HostPath.AbsPath(Src);
  D := HostPath.AbsPath(Dst);
  { with a slash, so that "ab" is not taken for a part of "a" }
  if not AnsiEndsStr(HostPath.Sep, S) then
    S := S + HostPath.Sep;
  if not AnsiEndsStr(HostPath.Sep, D) then
    D := D + HostPath.Sep;
  { the source is the beginning of the target }
  Result := AnsiStartsStr(S, D);
end;

function Move(const Src, Dst: string;
  CopyFunction: TShutilCopyFunc = nil): string;
var
  RealDst, LinkTo: string;
begin
  PyAudit.AuditEvent('shutil.move', [Src, Dst]);
  if not Assigned(CopyFunction) then
    CopyFunction := @Copy2;
  RealDst := Dst;
  if PathIsDir(Dst) then
  begin
    { only the case of the name changes, on systems that ignore it }
    if SameFile(Src, Dst) and not PathIsLink(Src) then
    begin
      OsRename(Src, Dst);
      Exit('');
    end;
    { into the directory, under the same name }
    RealDst := HostPath.Join([Dst, BaseNameStripped(Src)]);
    if PathExists(RealDst) then
      raise EShutilError.Create('Destination path ''' + RealDst +
        ''' already exists');
  end;
  try
    { the quick way, on the same disk }
    OsRename(Src, RealDst);
  except
    { it failed, perhaps as the target is on another disk: copy }
    on EShutilOSError do
    begin
      { make the link again }
      if PathIsLink(Src) then
      begin
        LinkTo := OsReadlink(Src);
        OsSymlink(LinkTo, RealDst);
        OsUnlink(Src);
      end
      else if PathIsDir(Src) then
      begin
        { it would copy into itself without an end }
        if DestInSrc(Src, Dst) then
          raise EShutilError.Create('Cannot move a directory ''' + Src +
            ''' into itself ''' + Dst + '''.');
        { links are kept as links }
        CopyTreeEx(Src, RealDst, True, nil, CopyFunction, False, False);
        RmTree(Src);
      end
      else
      begin
        CopyFunction(Src, RealDst, True);
        OsUnlink(Src);
      end;
    end;
  end;
  Result := RealDst;
end;

{ ---- pwd / grp ---- }

{ getpwnam(name)[2] / getgrnam(name)[2] from /etc/passwd and /etc/group }
function LookupId(const DbPath, AName: string; out Id: Int64): Boolean;
{$IFDEF UNIX}
var
  SL: TStringList;
  I: Integer;
  F: TStringArray;
begin
  Result := False;
  Id := 0;
  if not FileExists(DbPath) then
    Exit;
  SL := TStringList.Create;
  try
    try
      { the file may be there but closed to us }
      SL.LoadFromFile(DbPath);
    except
      on EStreamError do
        Exit;
    end;
    for I := 0 to SL.Count - 1 do
    begin
      { name, password, number and so on }
      F := SL[I].Split([':']);
      if (Length(F) >= 3) and (F[0] = AName) then
        if TryStrToInt64(F[2], Id) then
          Exit(True);
    end;
  finally
    SL.Free;
  end;
end;
{$ELSE}
begin
  { no pwd/grp modules }
  Id := 0;
  Result := False;
end;
{$ENDIF}

function GetUid(const AName: string; out Id: Int64): Boolean;
begin
  Result := LookupId('/etc/passwd', AName, Id);
end;

function GetGid(const AName: string; out Id: Int64): Boolean;
begin
  Result := LookupId('/etc/group', AName, Id);
end;

{ ---- archives ---- }

type
  TArchiveFormat = record
    Name: string;
    Func: TShutilArchiveFunc;
    Extra: TShutilArgs;
    Description: string;
    SupportsRootDir: Boolean;
  end;
  TUnpackFormat = record
    Name: string;
    Extensions: TStringArray;
    Func: TShutilUnpackFunc;
    Extra: TShutilArgs;
    Description: string;
  end;

var
  ArchiveFormats: array of TArchiveFormat;
  UnpackFormats: array of TUnpackFormat;
  { _set_uid_gid's closure }
  TarUidSet, TarGidSet: Boolean;
  TarUid, TarGid: Int64;
  TarOwner, TarGroup: string;

function Arg(const Name, Value: string): TShutilArg;
begin
  Result.Name := Name;
  Result.Value := Value;
  Result.IsNone := False;
end;

function ArgNone(const Name: string): TShutilArg;
begin
  Result.Name := Name;
  Result.Value := '';
  Result.IsNone := True;
end;

function FindArg(const Args: TShutilArgs; const Name: string;
  out A: TShutilArg): Boolean;
var
  I: Integer;
begin
  { the last one wins, as in a Python dictionary }
  for I := High(Args) downto 0 do
    if Args[I].Name = Name then
    begin
      A := Args[I];
      Exit(True);
    end;
  A := ArgNone(Name);
  Result := False;
end;

function SetUidGid(Info: TTarInfo): TTarInfo;
begin
  { called for each file, to set the owner in the archive }
  if TarGidSet then
  begin
    Info.Gid := TarGid;
    Info.HasGid := True;
    Info.Gname := TarGroup;
    Info.HasGname := True;
  end;
  if TarUidSet then
  begin
    Info.Uid := TarUid;
    Info.HasUid := True;
    Info.Uname := TarOwner;
    Info.HasUname := True;
  end;
  Result := Info;
end;

{ nothing without a logger }
procedure LogTo(Logger: TShutilLog; Debug: Boolean; const Text: string);
begin
  if Assigned(Logger) then
    Logger(Debug, Text);
end;

function MakeTarball(const BaseName, BaseDir: string;
  const Kw: TShutilArchiveKw): string;
var
  A: TShutilArg;
  TarCompression, CompressExt, ArchiveName, ArchiveDir, Arc, BD: string;
  Tar: TTarFile;
begin
  FindArg(Kw.Extra, 'compress', A);
  { no compression }
  if A.IsNone then
    TarCompression := ''
  else if A.Value = 'gzip' then
    TarCompression := 'gz'
  else if (A.Value = 'bzip2') and Bz2X.Bz2Available then
    TarCompression := 'bz2'
  else if A.Value = 'xz' then
    TarCompression := 'xz'
  else
    raise EShutilValueError.Create('bad value for ''compress'', or ' +
      'compression format not supported : ' + A.Value);
  { the ending tells the compression }
  if (not A.IsNone) and (A.Value <> '') then
    CompressExt := '.' + TarCompression
  else
    CompressExt := '';
  ArchiveName := BaseName + '.tar' + CompressExt;
  ArchiveDir := HostPath.DirName(ArchiveName);
  { make the directory for the archive }
  if (ArchiveDir <> '') and not PathExists(ArchiveDir) then
  begin
    LogTo(Kw.Logger, False, 'creating ' + ArchiveDir);
    if not Kw.DryRun then
      OsMakedirs(ArchiveDir, False);
  end;
  LogTo(Kw.Logger, False, 'Creating tar archive');
  { a name that is not known leaves the owner as it is }
  TarUidSet := Kw.HasOwner and GetUid(Kw.Owner, TarUid);
  TarGidSet := Kw.HasGroup and GetGid(Kw.Group, TarGid);
  TarOwner := Kw.Owner;
  TarGroup := Kw.Group;
  if not Kw.DryRun then
  begin
    { write as a stream }
    Tar := TTarFile.Open(ArchiveName, 'w|' + TarCompression);
    try
      Arc := BaseDir;
      BD := BaseDir;
      if Kw.HasRootDir then
        { the names in the archive do not have the root }
        BD := HostPath.Join([Kw.RootDir, BaseDir]);
      try
        Tar.Add(BD, Arc, True, True, @SetUidGid);
      finally
        Tar.Close;
      end;
    finally
      Tar.Free;
    end;
  end;
  if Kw.HasRootDir then
    { a full path, as the caller may be somewhere else }
    ArchiveName := HostPath.AbsPath(ArchiveName);
  Result := ArchiveName;
end;

type
  TWalkItem = record
    DirPath: string;
    DirNames: TStringArray;
    FileNames: TStringArray;
  end;
  TWalkItems = array of TWalkItem;

{ os.walk(top) (topdown, errors ignored, symlinks not followed) }
procedure OsWalk(const Top: string; var Items: TWalkItems);
var
  Entries: TOsDirEntries;
  It: TWalkItem;
  I: Integer;
  P: string;
begin
  try
    Entries := OsScandir(Top);
  except
    { a directory that cannot be read is left out }
    on EShutilOSError do
      Exit;
  end;
  It.DirPath := Top;
  It.DirNames := nil;
  It.FileNames := nil;
  for I := 0 to High(Entries) do
    if EntryIsDir(Entries[I]) then
    begin
      SetLength(It.DirNames, Length(It.DirNames) + 1);
      It.DirNames[High(It.DirNames)] := Entries[I].Name;
    end
    else
    begin
      SetLength(It.FileNames, Length(It.FileNames) + 1);
      It.FileNames[High(It.FileNames)] := Entries[I].Name;
    end;
  { first the directory, then those inside }
  SetLength(Items, Length(Items) + 1);
  Items[High(Items)] := It;
  for I := 0 to High(It.DirNames) do
  begin
    P := HostPath.Join([Top, It.DirNames[I]]);
    { a link to a directory is listed but not entered }
    if not PathIsLink(P) then
      OsWalk(P, Items);
  end;
end;

function SortedStrings(const A: TStringArray): TStringArray;
var
  I, J: Integer;
  T: string;
begin
  Result := System.Copy(A);
  { insertion sort by bytes }
  for I := 1 to High(Result) do
  begin
    T := Result[I];
    J := I - 1;
    while (J >= 0) and (CompareStr(Result[J], T) > 0) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := T;
  end;
end;

function MakeZipfile(const BaseName, BaseDir: string;
  const Kw: TShutilArchiveKw): string;
var
  ZipFilename, ArchiveDir, ArcName, BD, ArcDirPath, P: string;
  Zf: TZipFile;
  Items: TWalkItems;
  I, J: Integer;
  Names: TStringArray;
begin
  { the ending is always added }
  ZipFilename := BaseName + '.zip';
  ArchiveDir := HostPath.DirName(BaseName);
  if (ArchiveDir <> '') and not PathExists(ArchiveDir) then
  begin
    LogTo(Kw.Logger, False, 'creating ' + ArchiveDir);
    if not Kw.DryRun then
      OsMakedirs(ArchiveDir, False);
  end;
  LogTo(Kw.Logger, False, 'creating ''' + ZipFilename + ''' and adding ''' +
    BaseDir + ''' to it');
  if not Kw.DryRun then
  begin
    Zf := TZipFile.Create(ZipFilename, 'w', ZIP_DEFLATED);
    try
      try
        ArcName := HostPath.NormPath(BaseDir);
        BD := BaseDir;
        if Kw.HasRootDir then
          BD := HostPath.Join([Kw.RootDir, BD]);
        BD := HostPath.NormPath(BD);
        { the directory itself, unless it is the current one }
        if ArcName <> HostPath.CurDirStr then
        begin
          Zf.Write(BD, ArcName);
          LogTo(Kw.Logger, False, 'adding ''' + BD + '''');
        end;
        Items := nil;
        OsWalk(BD, Items);
        for I := 0 to High(Items) do
        begin
          ArcDirPath := Items[I].DirPath;
          if Kw.HasRootDir then
            { the name in the archive begins at the root }
            ArcDirPath := HostPath.RelPath(ArcDirPath, Kw.RootDir);
          ArcDirPath := HostPath.NormPath(ArcDirPath);
          { directories have entries of their own, so empty ones are kept }
          Names := SortedStrings(Items[I].DirNames);
          for J := 0 to High(Names) do
          begin
            P := HostPath.Join([Items[I].DirPath, Names[J]]);
            Zf.Write(P, HostPath.Join([ArcDirPath, Names[J]]));
            LogTo(Kw.Logger, False, 'adding ''' + P + '''');
          end;
          for J := 0 to High(Items[I].FileNames) do
          begin
            P := HostPath.NormPath(HostPath.Join([Items[I].DirPath,
              Items[I].FileNames[J]]));
            { only real files }
            if PathIsFile(P) then
            begin
              Zf.Write(P, HostPath.Join([ArcDirPath,
                Items[I].FileNames[J]]));
              LogTo(Kw.Logger, False, 'adding ''' + P + '''');
            end;
          end;
        end;
      finally
        Zf.Close;
      end;
    finally
      Zf.Free;
    end;
  end;
  if Kw.HasRootDir then
    ZipFilename := HostPath.AbsPath(ZipFilename);
  Result := ZipFilename;
end;

function ArchiveIndex(const Name: string): Integer;
var
  I: Integer;
begin
  { the place in the list, or -1 }
  for I := 0 to High(ArchiveFormats) do
    if ArchiveFormats[I].Name = Name then
      Exit(I);
  Result := -1;
end;

function UnpackIndex(const Name: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(UnpackFormats) do
    if UnpackFormats[I].Name = Name then
      Exit(I);
  Result := -1;
end;

{ list.sort() of (name, description) / (name, extensions, description)
  tuples }
function CompareExts(const A, B: TStringArray): Integer;
var
  I: Integer;
begin
  { the first difference decides, then the length }
  for I := 0 to Min(High(A), High(B)) do
  begin
    Result := CompareStr(A[I], B[I]);
    if Result <> 0 then
      Exit;
  end;
  Result := Length(A) - Length(B);
end;

procedure SortInfos(var R: TShutilFormatInfos; WithExts: Boolean);
var
  I, J, C: Integer;
  T: TShutilFormatInfo;
begin
  for I := 1 to High(R) do
  begin
    T := R[I];
    J := I - 1;
    while J >= 0 do
    begin
      { the name, then the endings, then the description }
      C := CompareStr(R[J].Name, T.Name);
      if (C = 0) and WithExts then
        C := CompareExts(R[J].Extensions, T.Extensions);
      if C = 0 then
        C := CompareStr(R[J].Description, T.Description);
      if C <= 0 then
        Break;
      R[J + 1] := R[J];
      Dec(J);
    end;
    R[J + 1] := T;
  end;
end;

function GetArchiveFormats: TShutilFormatInfos;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ArchiveFormats));
  for I := 0 to High(ArchiveFormats) do
  { without the functions }
  begin
    Result[I].Name := ArchiveFormats[I].Name;
    Result[I].Description := ArchiveFormats[I].Description;
    Result[I].Extensions := nil;
  end;
  SortInfos(Result, False);
end;

procedure RegisterArchiveFormat(const Name: string;
  Func: TShutilArchiveFunc; const ExtraArgs: TShutilArgs;
  const Description: string = ''; SupportsRootDir: Boolean = False);
var
  I: Integer;
begin
  if not Assigned(Func) then
    raise EShutilTypeError.Create('The None object is not callable');
  I := ArchiveIndex(Name);
  { a new one; a known name is replaced }
  if I < 0 then
  begin
    SetLength(ArchiveFormats, Length(ArchiveFormats) + 1);
    I := High(ArchiveFormats);
  end;
  ArchiveFormats[I].Name := Name;
  ArchiveFormats[I].Func := Func;
  ArchiveFormats[I].Extra := System.Copy(ExtraArgs);
  ArchiveFormats[I].Description := Description;
  ArchiveFormats[I].SupportsRootDir := SupportsRootDir;
end;

procedure UnregisterArchiveFormat(const Name: string);
var
  I, J: Integer;
begin
  I := ArchiveIndex(Name);
  if I < 0 then
    raise EShutilKeyError.Create(ShutilPyRepr(Name));
  { close the gap }
  for J := I to High(ArchiveFormats) - 1 do
    ArchiveFormats[J] := ArchiveFormats[J + 1];
  SetLength(ArchiveFormats, Length(ArchiveFormats) - 1);
end;

function MakeArchive(const BaseName, Format: string;
  const RootDir: string = ''; HasRootDir: Boolean = False;
  const BaseDir: string = ''; HasBaseDir: Boolean = False;
  DryRun: Boolean = False; const Owner: string = '';
  HasOwner: Boolean = False; const Group: string = '';
  HasGroup: Boolean = False; Logger: TShutilLog = nil): string;
var
  I: Integer;
  Kw: TShutilArchiveKw;
  BD, BN, SaveCwd: string;
  St: TOsStat;
  HasSave: Boolean;
begin
  if PyAudit.Auditing then
    PyAudit.AuditEvent('shutil.make_archive', PyAudit.TAuditArgs.Create(
      PyAudit.AuditText(BaseName), PyAudit.AuditText(Format),
      PyAudit.AuditText(RootDir, HasRootDir),
      PyAudit.AuditText(BaseDir, HasBaseDir)));
  I := ArchiveIndex(Format);
  if I < 0 then
    raise EShutilValueError.Create('unknown archive format ''' + Format +
      '''');
  { everything that the function may want to know }
  Kw := Default(TShutilArchiveKw);
  Kw.DryRun := DryRun;
  Kw.Owner := Owner;
  Kw.HasOwner := HasOwner;
  Kw.Group := Group;
  Kw.HasGroup := HasGroup;
  Kw.Logger := Logger;
  Kw.Extra := System.Copy(ArchiveFormats[I].Extra);
  if HasBaseDir then BD := BaseDir else BD := HostPath.CurDirStr;
  BN := BaseName;
  HasSave := False;
  SaveCwd := '';
  if HasRootDir then
  begin
    { raises an error when it is not there }
    OsStat(RootDir, True, St);
    if not S_ISDIR_(St.Mode) then
      raise EShutilNotADirectoryError.CreateErrnoFile(20, 'Not a directory',
        RootDir);
    { the function can work from outside }
    if ArchiveFormats[I].SupportsRootDir then
    begin
      Kw.RootDir := RootDir;
      Kw.HasRootDir := True;
    end
    else
    begin
      { an old function needs the current directory changed }
      SaveCwd := OsGetcwd;
      HasSave := True;
      LogTo(Logger, True, 'changing into ''' + RootDir + '''');
      { the target must not move with it }
      BN := HostPath.AbsPath(BN);
      if not DryRun then
        OsChdir(RootDir);
    end;
  end;
  try
    Result := ArchiveFormats[I].Func(BN, BD, Kw);
  finally
    if HasSave then
    begin
      { also after an error }
      LogTo(Logger, True, 'changing back to ''' + SaveCwd + '''');
      OsChdir(SaveCwd);
    end;
  end;
end;

function GetUnpackFormats: TShutilFormatInfos;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(UnpackFormats));
  for I := 0 to High(UnpackFormats) do
  begin
    Result[I].Name := UnpackFormats[I].Name;
    Result[I].Extensions := System.Copy(UnpackFormats[I].Extensions);
    Result[I].Description := UnpackFormats[I].Description;
  end;
  SortInfos(Result, True);
end;

procedure RegisterUnpackFormat(const Name: string;
  const Extensions: array of string; Func: TShutilUnpackFunc;
  const ExtraArgs: TShutilArgs; const Description: string = '');
var
  I, J, K: Integer;
  Owner: string;
begin
  for K := 0 to High(Extensions) do
  { every ending can belong to one format only }
  begin
    Owner := '';
    for I := 0 to High(UnpackFormats) do
      for J := 0 to High(UnpackFormats[I].Extensions) do
        if UnpackFormats[I].Extensions[J] = Extensions[K] then
          Owner := UnpackFormats[I].Name;
    if Owner <> '' then
      raise ERegistryError.Create(Extensions[K] +
        ' is already registered for "' + Owner + '"');
  end;
  if not Assigned(Func) then
    raise EShutilTypeError.Create('The registered function must be a ' +
      'callable');
  I := UnpackIndex(Name);
  { a new one; a known name is replaced }
  if I < 0 then
  begin
    SetLength(UnpackFormats, Length(UnpackFormats) + 1);
    I := High(UnpackFormats);
  end;
  UnpackFormats[I].Name := Name;
  SetLength(UnpackFormats[I].Extensions, Length(Extensions));
  for K := 0 to High(Extensions) do
    UnpackFormats[I].Extensions[K] := Extensions[K];
  UnpackFormats[I].Func := Func;
  UnpackFormats[I].Extra := System.Copy(ExtraArgs);
  UnpackFormats[I].Description := Description;
end;

procedure UnregisterUnpackFormat(const Name: string);
var
  I, J: Integer;
begin
  I := UnpackIndex(Name);
  if I < 0 then
    raise EShutilKeyError.Create(ShutilPyRepr(Name));
  { close the gap }
  for J := I to High(UnpackFormats) - 1 do
    UnpackFormats[J] := UnpackFormats[J + 1];
  SetLength(UnpackFormats, Length(UnpackFormats) - 1);
end;

{ _ensure_directory }
procedure EnsureDirectory(const P: string);
var
  D: string;
begin
  D := HostPath.DirName(P);
  { only when it is not there yet }
  if not PathIsDir(D) then
    OsMakedirs(D, False);
end;

procedure UnpackZipfile(const Filename, ExtractDir: string;
  const Extra: TShutilArgs; const Filter: string; HasFilter: Boolean);
var
  Zip: TZipFile;
  Infos: TZipInfoArray;
  I, J: Integer;
  Name, TargetPath: string;
  Parts: TStringArray;
  Src: TZipExtFile;
  Data: string;
  {$IFDEF UNIX}
  Fd: LongInt;
  N, Done: TSsize;
  {$ELSE}
  FS: TFileStream;
  {$ENDIF}
begin
  { Python's function for zip files has no filter }
  if HasFilter then
    raise EShutilTypeError.Create('_unpack_zipfile() got an unexpected ' +
      'keyword argument ''filter''');
  if not IsZipFile(Filename) then
    raise EShutilReadError.Create(Filename + ' is not a zip file');
  Zip := TZipFile.Create(Filename);
  try
    try
      Zip.InfoList(Infos);
      for I := 0 to High(Infos) do
      begin
        Name := Infos[I].Filename;
        { names that would leave the directory are not unpacked }
        if AnsiStartsStr('/', Name) or (Pos('..', Name) > 0) then
          Continue;
        { zip files always use the slash }
        Parts := Name.Split(['/']);
        TargetPath := ExtractDir;
        for J := 0 to High(Parts) do
          TargetPath := HostPath.Join([TargetPath, Parts[J]]);
        if TargetPath = '' then
          Continue;
        EnsureDirectory(TargetPath);
        { a name with a slash at the end is a directory }
        if not AnsiEndsStr('/', Name) then
        begin
          Src := Zip.Open(Name);
          try
            {$IFDEF UNIX}
            Fd := OsOpenWrite(TargetPath);
            try
              repeat
                { piece by piece, as the file may be large }
                Data := Src.Read(COPY_BUFSIZE);
                if Data = '' then
                  Break;
                Done := 0;
                { a write may take only a part of the data }
                while Done < Length(Data) do
                begin
                  N := fpWrite(Fd, Data[Done + 1], Length(Data) - Done);
                  if N < 0 then
                    raise OsErrNoFile(fpgeterrno);
                  Inc(Done, N);
                end;
              until False;
            finally
              fpClose(Fd);
            end;
            {$ELSE}
            try
              FS := TFileStream.Create(TargetPath, fmCreate);
            except
              on EFCreateError do
                raise CrtErr(GetLastError, TargetPath);
            end;
            try
              repeat
                Data := Src.Read(COPY_BUFSIZE);
                if Data = '' then
                  Break;
                FS.WriteBuffer(Data[1], Length(Data));
              until False;
            finally
              FS.Free;
            end;
            {$ENDIF}
          finally
            Src.Close;
            Src.Free;
          end;
        end;
      end;
    finally
      Zip.Close;
    end;
  finally
    Zip.Free;
  end;
end;

procedure UnpackTarfile(const Filename, ExtractDir: string;
  const Extra: TShutilArgs; const Filter: string; HasFilter: Boolean);
var
  TarObj: TTarFile;
begin
  try
    { finds out the compression by itself }
    TarObj := TTarFile.Open(Filename);
  except
    on ETarError do
      raise EShutilReadError.Create(Filename +
        ' is not a compressed or uncompressed tar file');
  end;
  try
    try
      if HasFilter then
        TarObj.ExtractAll(ExtractDir, False, Filter)
      else
        TarObj.ExtractAll(ExtractDir, False, '');
    finally
      TarObj.Close;
    end;
  finally
    TarObj.Free;
  end;
end;

procedure UnpackArchive(const Filename: string;
  const ExtractDir: string = ''; HasExtractDir: Boolean = False;
  const Format: string = ''; const Filter: string = '';
  HasFilter: Boolean = False);
var
  ED, Fmt: string;
  I, J, K: Integer;
begin
  if PyAudit.Auditing then
    PyAudit.AuditEvent('shutil.unpack_archive', PyAudit.TAuditArgs.Create(
      PyAudit.AuditText(Filename),
      PyAudit.AuditText(ExtractDir, HasExtractDir),
      PyAudit.AuditText(Format, Format <> '')));
  { by default into the current directory }
  if HasExtractDir then ED := ExtractDir else ED := OsGetcwd;
  if Format <> '' then
  begin
    { the caller knows the format }
    I := UnpackIndex(Format);
    if I < 0 then
      raise EShutilValueError.Create('Unknown unpack format ''' + Format +
        '''');
    UnpackFormats[I].Func(Filename, ED, UnpackFormats[I].Extra, Filter,
      HasFilter);
  end
  else
  begin
    Fmt := '';
    { find it by the ending of the name }
    for J := 0 to High(UnpackFormats) do
    begin
      for K := 0 to High(UnpackFormats[J].Extensions) do
        if AnsiEndsStr(UnpackFormats[J].Extensions[K], Filename) then
        begin
          Fmt := UnpackFormats[J].Name;
          Break;
        end;
      if Fmt <> '' then
        Break;
    end;
    if Fmt = '' then
      raise EShutilReadError.Create('Unknown archive format ''' + Filename +
        '''');
    I := UnpackIndex(Fmt);
    UnpackFormats[I].Func(Filename, ED, UnpackFormats[I].Extra, Filter,
      HasFilter);
  end;
end;

{ ---- chown, get_terminal_size, which, disk_usage ---- }

function OwnerNone: TShutilOwner;
begin
  Result.Kind := okNone;
  Result.Id := 0;
  Result.Name := '';
end;

function OwnerId(Id: Int64): TShutilOwner;
begin
  Result.Kind := okId;
  Result.Id := Id;
  Result.Name := '';
end;

function OwnerName(const Name: string): TShutilOwner;
begin
  Result.Kind := okName;
  Result.Id := 0;
  Result.Name := Name;
end;

procedure Chown(const Path: string; const User, Group: TShutilOwner);
var
  U, G: Int64;
  { an owner as an argument of the audit event }
  function OwnerArg(constref Owner: TShutilOwner): TVarRec;
  begin
    if Owner.Kind = okId then
      Result := PyAudit.AuditInt(Owner.Id)
    else
      Result := PyAudit.AuditText(Owner.Name, Owner.Kind <> okNone);
  end;

begin
  if PyAudit.Auditing then
    PyAudit.AuditEvent('shutil.chown', PyAudit.TAuditArgs.Create(
      PyAudit.AuditText(Path), OwnerArg(User), OwnerArg(Group)));
  if (User.Kind = okNone) and (Group.Kind = okNone) then
    raise EShutilValueError.Create('user and/or group must be set');
  case User.Kind of
    { -1 leaves it as it is }
    okNone: U := -1;
    okId: U := User.Id;
  else
    { a name must be known on this computer }
    if not GetUid(User.Name, U) then
      raise EShutilLookupError.Create('no such user: ' +
        ShutilPyRepr(User.Name));
  end;
  case Group.Kind of
    okNone: G := -1;
    okId: G := Group.Id;
  else
    if not GetGid(Group.Name, G) then
      raise EShutilLookupError.Create('no such group: ' +
        ShutilPyRepr(Group.Name));
  end;
  {$IFDEF UNIX}
  if c_chown(PChar(Path), LongWord(U and $FFFFFFFF),
    LongWord(G and $FFFFFFFF)) <> 0 then
    raise OsErr(LibcErrno, Path);
  {$ELSE}
  if (U = G) and (Path = '') then ;
  raise EShutilAttributeError.Create('module ''os'' has no attribute ' +
    '''chown''');
  {$ENDIF}
end;

{ int(s) for a str: whitespace, sign, digits with single underscores }
function PyIntParse(const S: string; out V: Int64): Boolean;
var
  T: string;
  I: Integer;
  Neg: Boolean;
  Acc: QWord;
begin
  V := 0;
  { blanks around the number are allowed }
  T := Trim(S);
  Result := False;
  if T = '' then
    Exit;
  Neg := False;
  I := 1;
  if T[1] in ['+', '-'] then
  begin
    Neg := T[1] = '-';
    Inc(I);
  end;
  if (I > Length(T)) or not (T[I] in ['0'..'9']) then
    Exit;
  Acc := 0;
  while I <= Length(T) do
  begin
    { an underscore needs a digit on both sides }
    if T[I] = '_' then
    begin
      if (I = Length(T)) or not (T[I + 1] in ['0'..'9']) then
        Exit;
    end
    else if T[I] in ['0'..'9'] then
    begin
      { it would not fit }
      if Acc > QWord(High(Int64)) div 10 then
        Exit;
      Acc := Acc * 10 + QWord(Ord(T[I]) - 48);
    end
    else
      Exit;
    Inc(I);
  end;
  { int('012') is fine; Python rejects only '0_' style forms above }
  if Acc > QWord(High(Int64)) then
    Exit;
  V := Int64(Acc);
  if Neg then
    V := -V;
  Result := True;
end;

function GetTerminalSize(FallbackColumns: Integer = 80;
  FallbackLines: Integer = 24): TTerminalSize;
var
  Columns, Lines, V: Int64;
  SizeCols, SizeLines: Int64;
  Has: Boolean;
  {$IFDEF UNIX}
  WS: TWinSize;
  {$ENDIF}
begin
  { the variables come first, even when there is a terminal }
  if not PyIntParse(EnvGet('COLUMNS', Has), Columns) then
    Columns := 0;
  if not PyIntParse(EnvGet('LINES', Has), Lines) then
    Lines := 0;
  if (Columns <= 0) or (Lines <= 0) then
  begin
    SizeCols := FallbackColumns;
    SizeLines := FallbackLines;
    {$IFDEF UNIX}
    { ask the terminal of the standard output }
    if fpIOCtl(1, TIOCGWINSZ, @WS) = 0 then
    begin
      SizeCols := WS.ws_col;
      SizeLines := WS.ws_row;
    end;
    {$ENDIF}
    if Columns <= 0 then
    begin
      Columns := SizeCols;
      { some terminals say 0 }
      if Columns = 0 then
        Columns := FallbackColumns;
    end;
    if Lines <= 0 then
    begin
      Lines := SizeLines;
      if Lines = 0 then
        Lines := FallbackLines;
    end;
  end;
  V := Columns;
  Result.Columns := Integer(V);
  Result.Lines := Integer(Lines);
end;

{ _access_check }
function AccessCheck(const Fn: string; Mode: Integer): Boolean;
begin
  { a directory is not a program }
  Result := PathExists(Fn) and OsAccess(Fn, Mode) and not PathIsDir(Fn);
end;

function WhichEx(const Cmd: string; Mode: Integer; const Path: string;
  HasPath: Boolean): string;
var
  DT: TStringPair;
  C, P, Dir, NormDir, Name: string;
  Dirs, Files, Seen: TStringArray;
  I, J, K: Integer;
  Dup, HasEnv: Boolean;
  {$IFDEF WINDOWS}
  PathExtSource, NormCmd: string;
  Exts: TStringArray;
  E: string;
  InExt: Boolean;
  {$ENDIF}
begin
  Result := '';
  DT := HostPath.Split(Cmd);
  C := DT.Tail;
  { a name with a directory is looked for only there }
  if DT.Head <> '' then
  begin
    Dirs := nil;
    SetLength(Dirs, 1);
    Dirs[0] := DT.Head;
  end
  else
  begin
    if HasPath then
      P := Path
    else
    begin
      P := EnvGet('PATH', HasEnv);
      { no variable: the usual places }
      if not HasEnv then
        { os.confstr("CS_PATH"), else os.defpath }
        {$IFDEF UNIX}
        P := '/bin:/usr/bin';
        {$ELSE}
        P := '.;C:\bin';
        {$ENDIF}
    end;
    if P = '' then
      Exit('');
    Dirs := P.Split([HostPath.PathSepStr]);
    {$IFDEF WINDOWS}
    if ((Mode and SH_X_OK) = 0) or
      (SysUtils.GetEnvironmentVariable('NoDefaultCurrentDirectoryInExePath') = '')
      then
    begin
      { Windows looks in the current directory first }
      SetLength(Dirs, Length(Dirs) + 1);
      for I := High(Dirs) downto 1 do
        Dirs[I] := Dirs[I - 1];
      Dirs[0] := HostPath.CurDirStr;
    end;
    {$ENDIF}
  end;
  {$IFDEF WINDOWS}
  PathExtSource := SysUtils.GetEnvironmentVariable('PATHEXT');
  if PathExtSource = '' then
    PathExtSource := '.COM;.EXE;.BAT;.CMD;.VBS;.JS;.WS;.MSC';
  Exts := nil;
  for E in PathExtSource.Split([';']) do
    if E <> '' then
    begin
      SetLength(Exts, Length(Exts) + 1);
      { without the dot at the end }
      Exts[High(Exts)] := TrimRightSet(E, ['.']);
    end;
  Files := nil;
  for E in Exts do
  begin
    SetLength(Files, Length(Files) + 1);
    { try the name with each ending }
    Files[High(Files)] := C + E;
  end;
  NormCmd := UpperCase(C);
  InExt := False;
  for E in Exts do
    { the name has one of the endings already }
    if AnsiEndsStr(UpperCase(E), NormCmd) then
      InExt := True;
  if ((Mode and SH_X_OK) = 0) or InExt then
  begin
    { then try it as it is, before the others }
    SetLength(Files, Length(Files) + 1);
    for I := High(Files) downto 1 do
      Files[I] := Files[I - 1];
    Files[0] := C;
  end;
  {$ELSE}
  Files := nil;
  SetLength(Files, 1);
  Files[0] := C;
  {$ENDIF}
  Seen := nil;
  for I := 0 to High(Dirs) do
  begin
    Dir := Dirs[I];
    NormDir := HostPath.NormCase(Dir);
    Dup := False;
    { the same directory twice in the path }
    for K := 0 to High(Seen) do
      if Seen[K] = NormDir then
        Dup := True;
    if Dup then
      Continue;
    SetLength(Seen, Length(Seen) + 1);
    Seen[High(Seen)] := NormDir;
    for J := 0 to High(Files) do
    begin
      Name := HostPath.Join([Dir, Files[J]]);
      if AccessCheck(Name, Mode) then
        Exit(Name);
    end;
  end;
end;

function Which(const Cmd: string; PathEnv: string = ''): string;
begin
  if PathEnv = '' then
    { without a path take the one of the system }
    Result := WhichEx(Cmd, SH_F_OK or SH_X_OK, '', False)
  else
    Result := WhichEx(Cmd, SH_F_OK or SH_X_OK, PathEnv, True);
end;

function ReadU64At(const Buf: array of Byte; Off: Integer): UInt64;
var
  I: Integer;
begin
  Result := 0;
  { the lowest byte comes first }
  for I := 7 downto 0 do
    Result := (Result shl 8) or UInt64(Buf[Off + I]);
end;

function ReadU32At(const Buf: array of Byte; Off: Integer): UInt64;
var
  I: Integer;
begin
  Result := 0;
  for I := 3 downto 0 do
    Result := (Result shl 8) or UInt64(Buf[Off + I]);
end;

function DiskUsage(const Path: string): TDiskUsage;
{$IFDEF UNIX}
var
  Buf: array[0..511] of Byte;
  BSize, FrSize, Blocks, BFree, BAvail: UInt64;
begin
  FillChar(Buf, SizeOf(Buf), 0);
  { a buffer larger than the record of any system }
  if libc_statvfs(PChar(Path), @Buf[0]) <> 0 then
    raise OsErr(LibcErrno, Path);
  { the two block sizes come first }
  BSize := ReadU64At(Buf, 0);
  FrSize := ReadU64At(Buf, 8);
  {$IFDEF DARWIN}
  { Darwin statvfs: f_blocks/f_bfree/f_bavail are 32-bit }
  Blocks := ReadU32At(Buf, 16);
  BFree := ReadU32At(Buf, 20);
  BAvail := ReadU32At(Buf, 24);
  {$ELSE}
  Blocks := ReadU64At(Buf, 16);
  BFree := ReadU64At(Buf, 24);
  BAvail := ReadU64At(Buf, 32);
  {$ENDIF}
  { some systems leave the second one empty }
  if FrSize = 0 then
    FrSize := BSize;
  Result.Total := Int64(Blocks * FrSize);
  { what a normal user may use }
  Result.Free := Int64(BAvail * FrSize);
  Result.Used := Int64((Blocks - BFree) * FrSize);
end;
{$ELSE}
{$IFDEF WINDOWS}
var
  FreeToCaller, Total, TotalFree: QWord;
begin
  { nt._getdiskusage: the error carries no filename }
  if not SH_GetDiskFreeSpaceExW(PWideChar(UnicodeString(Path)),
    FreeToCaller, Total, TotalFree) then
    raise WinErr(GetLastError, '', False);
  Result.Total := Int64(Total);
  Result.Free := Int64(FreeToCaller);
  Result.Used := Int64(Total - FreeToCaller);
end;
{$ELSE}
begin
  raise EShutilAttributeError.Create('module ''shutil'' has no attribute ' +
    '''disk_usage''');
end;
{$ENDIF}
{$ENDIF}

procedure InitRegistries;
var
  A: TShutilArgs;
begin
  A := nil;
  { one function makes all kinds of tar files }
  SetLength(A, 1);
  A[0] := ArgNone('compress');
  RegisterArchiveFormat('tar', @MakeTarball, A, 'uncompressed tar file',
    True);
  A[0] := Arg('compress', 'gzip');
  RegisterArchiveFormat('gztar', @MakeTarball, A, 'gzip''ed tar-file', True);
  RegisterArchiveFormat('zip', @MakeZipfile, nil, 'ZIP file', True);
  { only when the library is there }
  if Bz2X.Bz2Available then
  begin
    A[0] := Arg('compress', 'bzip2');
    RegisterArchiveFormat('bztar', @MakeTarball, A, 'bzip2''ed tar-file',
      True);
  end;
  A[0] := Arg('compress', 'xz');
  RegisterArchiveFormat('xztar', @MakeTarball, A, 'xz''ed tar-file', True);
  { the endings tell the format when unpacking }
  RegisterUnpackFormat('tar', ['.tar'], @UnpackTarfile, nil,
    'uncompressed tar file');
  RegisterUnpackFormat('zip', ['.zip'], @UnpackZipfile, nil, 'ZIP file');
  RegisterUnpackFormat('gztar', ['.tar.gz', '.tgz'], @UnpackTarfile, nil,
    'gzip''ed tar-file');
  if Bz2X.Bz2Available then
    RegisterUnpackFormat('bztar', ['.tar.bz2', '.tbz2'], @UnpackTarfile, nil,
      'bzip2''ed tar-file');
  RegisterUnpackFormat('xztar', ['.tar.xz', '.txz'], @UnpackTarfile, nil,
    'xz''ed tar-file');
end;

procedure ResetShutilRegistries;
begin
  { for the tests: back to the start }
  ArchiveFormats := nil;
  UnpackFormats := nil;
  InitRegistries;
end;

initialization
  {$IFDEF WINDOWS}
  HostPath := OsPath.NtPathLib;
  {$ELSE}
  HostPath := OsPath.PosixPathLib;
  {$ENDIF}
  InitRegistries;

finalization
  HostPath.Free;
end.
