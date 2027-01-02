unit Os;

{ Os - Free Pascal translation of CPython 3.12 Lib/os.py (PSF-2.0; see
  NOTICE.md and LICENSE-PSF.txt), over the functions of
  Modules/posixmodule.c that it imports from posix (POSIX) or nt
  (Windows).

  Translated from os.py: the path constants (curdir, pardir, sep,
  altsep, extsep, pathsep, linesep, defpath, devnull, name), makedirs,
  removedirs, renames, walk (the 3.12 stack form), _execvpe with
  execvp / execvpe, get_exec_path, _Environ (with
  the upper-case keys of nt), getenv, _spawnvef with spawnv /
  spawnve / spawnvp (POSIX; nt has _wspawnv and _wspawnve).

  Following posixmodule.c (its checks, error values and messages):
  stat / lstat / fstat and stat_result, DirEntry and scandir (with
  d_type on POSIX, FindFirstFileW on Windows), listdir, getcwd,
  chdir, mkdir, rmdir, remove / unlink, rename, replace, link,
  symlink, readlink, access, chmod, utime, truncate, umask, putenv,
  unsetenv, strerror, open (non-inheritable, as PEP 446 says), close,
  closerange, read, write, lseek, pread / pwrite (POSIX), dup, dup2,
  pipe, isatty, fsync, ftruncate, get_inheritable / set_inheritable,
  get_blocking / set_blocking, getpid, getppid, the
  uid and gid functions, getgroups, kill, fork, register_at_fork,
  execv, execve, waitpid, wait (POSIX), the W* status helpers,
  waitstatus_to_exitcode, _exit, system, uname, getloadavg, times,
  cpu_count, urandom. On Windows, stat builds st_mode the way
  win32_xstat does (attribute bits, 0o111 for .exe/.bat/.cmd/.com),
  and Win32 failures are OSError with winerror; the fd functions use
  the C runtime (msvcrt) as CPython uses its own, with the invalid
  parameter handler silenced (_Py_BEGIN_SUPPRESS_IPH); symlink checks
  whether the target is a directory (_check_dirW); truncate keeps
  os_truncate_impl's test of _chsize_s, so a negative length passes.

  Adaptations (see NOTICE.md):
  - str paths only (no bytes paths, path-like objects, dir_fd or fd
    arguments in place of paths); text is UTF-8 and is passed to the
    Windows wide API as UTF-16.
  - Errors are PyErrors' exceptions: EPyOSError subclasses picked by
    errno (FileNotFoundError, ...) with CPython's text, EPyValueError,
    EPyKeyError.
  - stat_result is the record TOsStatResult; OsStatRepr gives its
    repr. DirEntry is the record TOsDirEntry; its methods are the
    OsEntry* functions, and it caches nothing (CPython caches stat()).
  - walk is the iterator TOsWalk: Next gives (dirpath, dirnames,
    filenames), and in top-down mode the caller may edit Dirs before
    the next call, as with the list walk yields. onerror is a method.
  - environ is OsEnviron, a TOsEnviron built from the process
    environment at start-up; its Python mapping methods are Get,
    GetItem, SetItem, DelItem, Contains, Len, Keys, Values, Copy,
    SetDefault and Repr.
  - fwalk, the functions with dir_fd and the others that only Unix
    has (statvfs, sched_*, the extended attributes, terminals and
    sessions) are in OsPosix, and popen and fdopen are in OsPopen.
  - What only Windows has (startfile, add_dll_directory, listdrives,
    listvolumes, listmounts, the inheritance of handles, getlogin) is in
    OsNt.
  - The names are strings with the same bytes here, so PathLike, fspath,
    environb, getenvb, fsencode and fsdecode have nothing to do. A list
    of arguments is an open array, so execl, spawnl and their kin are
    execv and spawnv. On Windows there is no fork, wait, uid or gid,
    uname and getloadavg, as in nt.
  - The functions of register_at_fork are run by OsFork, and so by every
    unit that uses it. A callback is a procedure; nil is no argument.
  - Programs that fork must take care with threads, as in C. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors;

const
  {$IFDEF WINDOWS}
  OsName = 'nt';
  OsSep = '\';
  OsAltSep = '/';
  OsPathSep = ';';
  OsLinesep = #13#10;
  OsDefPath = '.;C:\bin';
  OsDevNull = 'nul';
  {$ELSE}
  OsName = 'posix';
  OsSep = '/';
  OsAltSep = '';
  OsPathSep = ':';
  OsLinesep = #10;
  OsDefPath = '/bin:/usr/bin';
  OsDevNull = '/dev/null';
  {$ENDIF}
  OsCurDir = '.';
  OsParDir = '..';
  OsExtSep = '.';

  F_OK = 0;
  X_OK = 1;
  W_OK = 2;
  R_OK = 4;

  SEEK_SET = 0;
  SEEK_CUR = 1;
  SEEK_END = 2;

{$IFDEF WINDOWS}
  O_RDONLY = $0000;
  O_WRONLY = $0001;
  O_RDWR = $0002;
  O_APPEND = $0008;
  O_CREAT = $0100;
  O_TRUNC = $0200;
  O_EXCL = $0400;
  O_TEXT = $4000;
  O_BINARY = $8000;
  O_NOINHERIT = $0080;
  O_TEMPORARY = $0040;
  O_RANDOM = $0010;
  O_SEQUENTIAL = $0020;
  O_SHORT_LIVED = $1000;

  P_WAIT = 0;
  P_NOWAIT = 1;
  P_NOWAITO = 3;
  P_DETACH = 4;
  P_OVERLAY = 2;
{$ELSE}
{$ifdef darwin}
  O_RDONLY = $0000;
  O_WRONLY = $0001;
  O_RDWR = $0002;
  O_APPEND = $0008;
  O_CREAT = $0200;
  O_EXCL = $0800;
  O_TRUNC = $0400;
  O_DIRECTORY = $100000;
  O_NOFOLLOW = $0100;
  O_NONBLOCK = $0004;
  O_SYNC = $0080;
  O_CLOEXEC = $1000000;
  O_NOCTTY = $20000;
{$else}
  O_RDONLY = 0;
  O_WRONLY = 1;
  O_RDWR = 2;
  O_APPEND = $400;
  O_CREAT = $40;
  O_EXCL = $80;
  O_TRUNC = $200;
  {$ifdef cpuaarch64}
  O_DIRECTORY = $4000;
  O_NOFOLLOW = $8000;
  {$else}
  O_DIRECTORY = $10000;
  O_NOFOLLOW = $20000;
  {$endif}
  O_NONBLOCK = $800;
  O_SYNC = $101000;
  O_CLOEXEC = $80000;
  O_NOCTTY = $100;
{$endif}
  O_NDELAY = O_NONBLOCK;

  P_WAIT = 0;
  P_NOWAIT = 1;
  P_NOWAITO = 1;

  WNOHANG = 1;
  WUNTRACED = 2;
{$ENDIF}

type
  { what register_at_fork() takes }
  TOsForkHook = procedure;

type
  { os.stat_result }
  TOsStatResult = record
    st_mode: Int64;
    st_ino: QWord;
    st_dev: QWord;
    st_nlink: Int64;
    st_uid: Int64;
    st_gid: Int64;
    st_size: Int64;
    st_atime, st_mtime, st_ctime: Double;
    st_atime_ns, st_mtime_ns, st_ctime_ns: Int64;
    { integer seconds: the tuple items 7..9 }
    st_atime_i, st_mtime_i, st_ctime_i: Int64;
    st_blocks: Int64;         { POSIX }
    st_blksize: Int64;        { POSIX }
    st_rdev: QWord;           { POSIX }
    st_file_attributes: LongWord;  { Windows }
    st_reparse_tag: LongWord;      { Windows }
  end;

  { os.DirEntry }
  TOsDirEntry = record
    Name: string;
    Path: string;
    Ino: QWord;
    DType: Integer;           { POSIX d_type; -1 unknown }
    {$IFDEF WINDOWS}
    Attributes: LongWord;
    ReparseTag: LongWord;
    WinStat: TOsStatResult;   { from the find data, lstat() }
    {$ENDIF}
  end;
  TOsDirEntryArray = array of TOsDirEntry;

  { os.times_result }
  TOsTimes = record
    User: Double;
    System: Double;
    ChildrenUser: Double;
    ChildrenSystem: Double;
    Elapsed: Double;
  end;

  { os.uname_result }
  TOsUname = record
    Sysname, Nodename, Release, Version, Machine: string;
  end;

  TOsWalkError = procedure(E: EPyOSError) of object;

  { os.walk(top, topdown, onerror, followlinks) }
  TOsWalk = class
  private
    FStack: TList;
    FTopDown: Boolean;
    FOnError: TOsWalkError;
    FFollowLinks: Boolean;
    FDirs, FFiles: TStringList;
    FPending: Boolean;
    FPendingTop: string;
    procedure Push(const APath: string);
    procedure PushTuple(const ATop: string; ADirs, AFiles: TStringList);
  public
    constructor Create(const ATop: string; ATopDown: Boolean = True;
      AOnError: TOsWalkError = nil; AFollowLinks: Boolean = False);
    destructor Destroy; override;
    { the next (dirpath, dirnames, filenames); False when done. Dirs
      and Files belong to the walk; in top-down mode, removing names
      from Dirs before the next call prunes the walk }
    function Next(out DirPath: string; out Dirs, Files: TStringList): Boolean;
  end;

  { os.environ }
  TOsEnviron = class
  private
    FKeys, FValues: TStringList;
    function IndexOfKey(const Key: string): Integer;
  public
    constructor Create;
    destructor Destroy; override;
    { environ[key]; KeyError when missing }
    function GetItem(const Key: string): string;
    function Get(const Key: string; const Default: string = ''): string;
    function GetHas(const Key: string; out Value: string): Boolean;
    procedure SetItem(const Key, Value: string);
    procedure DelItem(const Key: string);
    function Contains(const Key: string): Boolean;
    function Len: Integer;
    function Keys: TStringArray;
    function Values: TStringArray;
    function SetDefault(const Key, Value: string): string;
    function Repr: string;
    { copy(): parallel key and value arrays }
    procedure Copy(out AKeys, AValues: TStringArray);
    procedure Clear;
    { reread the process environment (not CPython API) }
    procedure Reload;
  end;

var
  OsEnviron: TOsEnviron;

{ ---- environment ---- }
function OsGetenv(const Key: string; const Default: string = ''): string;
function OsGetenvHas(const Key: string; out Value: string): Boolean;
procedure OsPutenv(const Key, Value: string);
procedure OsUnsetenv(const Key: string);
{ get_exec_path(env): Env nil = os.environ; PATH taken from it }
function OsGetExecPath: TStringArray; overload;
function OsGetExecPath(const EnvKeys, EnvValues: array of string)
  : TStringArray; overload;

{ ---- files and directories ---- }
function OsGetcwd: string;
procedure OsChdir(const Path: string);
procedure OsMkdir(const Path: string; Mode: Integer = $1FF);
procedure OsMakedirs(const Name: string; Mode: Integer = $1FF;
  ExistOk: Boolean = False);
procedure OsRmdir(const Path: string);
procedure OsRemovedirs(const Name: string);
procedure OsRemove(const Path: string);
procedure OsUnlink(const Path: string);
procedure OsRename(const Src, Dst: string);
procedure OsRenames(const Old, New: string);
procedure OsReplace(const Src, Dst: string);
procedure OsLink(const Src, Dst: string);
procedure OsSymlink(const Target, Path: string;
  TargetIsDirectory: Boolean = False);
function OsReadlink(const Path: string): string;
function OsListdir(const Path: string = '.'): TStringArray;
function OsScandir(const Path: string = '.'): TOsDirEntryArray;
function OsStat(const Path: string; FollowSymlinks: Boolean = True)
  : TOsStatResult;
function OsLstat(const Path: string): TOsStatResult;
function OsFstat(Fd: Integer): TOsStatResult;
function OsStatRepr(const S: TOsStatResult): string;
function OsAccess(const Path: string; Mode: Integer): Boolean;
procedure OsChmod(const Path: string; Mode: Integer;
  FollowSymlinks: Boolean = True);
{ utime(path) (now), utime(path, (atime, mtime)), utime(path, ns=..) }
procedure OsUtimeNow(const Path: string);
procedure OsUtime(const Path: string; ATime, MTime: Double);
procedure OsUtimeNs(const Path: string; ATimeNs, MTimeNs: Int64);
procedure OsTruncate(const Path: string; Length: Int64);
function OsUmask(Mask: Integer): Integer;

{ DirEntry methods }
function OsEntryIsDir(const E: TOsDirEntry;
  FollowSymlinks: Boolean = True): Boolean;
function OsEntryIsFile(const E: TOsDirEntry;
  FollowSymlinks: Boolean = True): Boolean;
function OsEntryIsSymlink(const E: TOsDirEntry): Boolean;
function OsEntryIsJunction(const E: TOsDirEntry): Boolean;
function OsEntryStat(const E: TOsDirEntry;
  FollowSymlinks: Boolean = True): TOsStatResult;
function OsEntryInode(const E: TOsDirEntry): QWord;
function OsEntryRepr(const E: TOsDirEntry): string;
{ the former names }
function OsScandirIsFile(const E: TOsDirEntry;
  FollowLinks: Boolean = True): Boolean;
function OsScandirIsDir(const E: TOsDirEntry;
  FollowLinks: Boolean = True): Boolean;
function OsScandirIsSymlink(const E: TOsDirEntry): Boolean;

{ ---- file descriptors ---- }
function OsOpen(const Path: string; Flags: Integer;
  Mode: Integer = $1FF): Integer;
procedure OsClose(Fd: Integer);
procedure OsCloserange(FdLow, FdHigh: Integer);
function OsRead(Fd: Integer; Count: Integer): TByteArray;
function OsWrite(Fd: Integer; const Data: TByteArray): Integer;
function OsLseek(Fd: Integer; Offset: Int64; Whence: Integer): Int64;
function OsDup(Fd: Integer): Integer;
function OsDup2(Fd, Fd2: Integer; Inheritable: Boolean = True): Integer;
procedure OsPipe(out ReadFd, WriteFd: Integer);
function OsIsatty(Fd: Integer): Boolean;
{ is_valid_fd of pylifecycle.c: whether the fd is open }
function OsIsValidFd(Fd: Integer): Boolean;
procedure OsFsync(Fd: Integer);
procedure OsFtruncate(Fd: Integer; Length: Int64);
function OsGetInheritable(Fd: Integer): Boolean;
procedure OsSetInheritable(Fd: Integer; Inheritable: Boolean);
{ on Windows for pipes only }
function OsGetBlocking(Fd: Integer): Boolean;
procedure OsSetBlocking(Fd: Integer; Blocking: Boolean);
{$IFNDEF WINDOWS}
function OsPread(Fd: Integer; Count: Integer; Offset: Int64): TByteArray;
function OsPwrite(Fd: Integer; const Data: TByteArray; Offset: Int64)
  : Integer;
{$ENDIF}

{ ---- processes ---- }
function OsGetpid: Integer;
procedure OsKill(Pid, Sig: Integer);
function OsSystem(const Command: string): Integer;
function OsSpawnv(Mode: Integer; const Path: string;
  const Args: array of string): Int64;
function OsSpawnve(Mode: Integer; const Path: string;
  const Args: array of string;
  const EnvKeys, EnvValues: array of string): Int64;
function OsGetppid: Integer;
procedure OsExecv(const Path: string; const Args: array of string);
procedure OsExecve(const Path: string; const Args: array of string;
  const EnvKeys, EnvValues: array of string);
procedure OsExecvp(const FileName: string; const Args: array of string);
procedure OsExecvpe(const FileName: string; const Args: array of string;
  const EnvKeys, EnvValues: array of string);
{$IFNDEF WINDOWS}
function OsGetuid: Integer;
function OsGeteuid: Integer;
function OsGetgid: Integer;
function OsGetegid: Integer;
function OsGetgroups: TIntArray;
{ register_at_fork(): called by OsFork before the fork, and after it on
  each side }
procedure OsRegisterAtFork(Before, AfterInChild,
  AfterInParent: TOsForkHook);
{ PyOS_BeforeFork, PyOS_AfterFork_Child and PyOS_AfterFork_Parent, for units
  that call fork() themselves }
procedure OsBeforeFork;
procedure OsAfterForkInChild;
procedure OsAfterForkInParent;
function OsFork: Integer;
{ waitpid(pid, options) -> (pid, status) }
function OsWaitpid(Pid, Options: Integer; out Status: Integer): Integer;
function OsWait(out Status: Integer): Integer;
function OsSpawnvp(Mode: Integer; const FileName: string;
  const Args: array of string): Int64;
function OsUname: TOsUname;
procedure OsGetloadavg(out L1, L5, L15: Double);
function WIFEXITED(Status: Integer): Boolean;
function WEXITSTATUS(Status: Integer): Integer;
function WIFSIGNALED(Status: Integer): Boolean;
function WTERMSIG(Status: Integer): Integer;
function WIFSTOPPED(Status: Integer): Boolean;
function WSTOPSIG(Status: Integer): Integer;
{$ELSE}
{ waitpid(pid, options) -> (pid, status) over _cwait }
function OsWaitpid(Pid: Int64; Options: Integer; out Status: Integer): Int64;
{$ENDIF}
function OsWaitstatusToExitcode(Status: Integer): Integer;
procedure OsExit(Code: Integer);
function OsTimes: TOsTimes;
function OsCpuCount: Integer;
function OsUrandom(Count: Integer): TByteArray;
function OsStrerror(Code: Integer): string;

implementation

{$IFDEF DARWIN}
{ the nanoseconds have other names in BaseUnix.TStat there }
{$MACRO ON}
{$DEFINE st_atime_nsec := st_atimensec}
{$DEFINE st_mtime_nsec := st_mtimensec}
{$DEFINE st_ctime_nsec := st_ctimensec}
{$ENDIF}

uses
  {$IFDEF WINDOWS}Windows,{$ELSE}BaseUnix, Unix,{$ENDIF}
  Math, StringX, OsPath;

function R(const Path: string): string; inline;
begin
  Result := PythonReprStr(Path);
end;

{ the rules for paths of this system }
function PathLib: TPathLib;
begin
  {$IFDEF WINDOWS}
  Result := NtPathLib;
  {$ELSE}
  Result := PosixPathLib;
  {$ENDIF}
end;

{$IFDEF WINDOWS}

{ ---- the Windows backend ---- }

function crt_wopen(Path: PWideChar; Flags, Mode: Integer): Integer; cdecl;
  external 'msvcrt.dll' name '_wopen';
function crt_read(Fd: Integer; Buf: Pointer; Count: LongWord): Integer;
  cdecl; external 'msvcrt.dll' name '_read';
function crt_write(Fd: Integer; Buf: Pointer; Count: LongWord): Integer;
  cdecl; external 'msvcrt.dll' name '_write';
function crt_lseeki64(Fd: Integer; Offset: Int64; Whence: Integer): Int64;
  cdecl; external 'msvcrt.dll' name '_lseeki64';
function crt_close(Fd: Integer): Integer; cdecl;
  external 'msvcrt.dll' name '_close';
function crt_dup(Fd: Integer): Integer; cdecl;
  external 'msvcrt.dll' name '_dup';
function crt_dup2(Fd, Fd2: Integer): Integer; cdecl;
  external 'msvcrt.dll' name '_dup2';
function crt_isatty(Fd: Integer): Integer; cdecl;
  external 'msvcrt.dll' name '_isatty';
function crt_commit(Fd: Integer): Integer; cdecl;
  external 'msvcrt.dll' name '_commit';
function crt_chsize_s(Fd: Integer; Size: Int64): Integer; cdecl;
  external 'msvcrt.dll' name '_chsize_s';
function crt_get_osfhandle(Fd: Integer): PtrInt; cdecl;
  external 'msvcrt.dll' name '_get_osfhandle';
function crt_open_osfhandle(H: PtrInt; Flags: Integer): Integer; cdecl;
  external 'msvcrt.dll' name '_open_osfhandle';
function crt_errno: PInteger; cdecl;
  external 'msvcrt.dll' name '_errno';
function crt_umask(Mask: Integer): Integer; cdecl;
  external 'msvcrt.dll' name '_umask';
function crt_wsystem(Cmd: PWideChar): Integer; cdecl;
  external 'msvcrt.dll' name '_wsystem';
function crt_wspawnv(Mode: Integer; Path: PWideChar;
  Argv: PPWideChar): PtrInt; cdecl;
  external 'msvcrt.dll' name '_wspawnv';
function crt_wspawnve(Mode: Integer; Path: PWideChar;
  Argv, Envp: PPWideChar): PtrInt; cdecl;
  external 'msvcrt.dll' name '_wspawnve';
function crt_wexecv(Path: PWideChar; Argv: PPWideChar): PtrInt; cdecl;
  external 'msvcrt.dll' name '_wexecv';
function crt_wexecve(Path: PWideChar; Argv, Envp: PPWideChar): PtrInt;
  cdecl; external 'msvcrt.dll' name '_wexecve';
function crt_cwait(Status: PInteger; Pid: PtrInt; Action: Integer): PtrInt;
  cdecl; external 'msvcrt.dll' name '_cwait';
function RtlGenRandom(Buf: Pointer; Len: ULONG): BOOLEAN; stdcall;
  external 'advapi32.dll' name 'SystemFunction036';
function W_CreateSymbolicLinkW(Link, Target: PWideChar;
  Flags: DWORD): BOOLEAN; stdcall;
  external 'kernel32.dll' name 'CreateSymbolicLinkW';
function W_CreateHardLinkW(Link, Target: PWideChar;
  Sec: Pointer): BOOL; stdcall;
  external 'kernel32.dll' name 'CreateHardLinkW';
function W_GetActiveProcessorCount(Group: Word): DWORD; stdcall;
  external 'kernel32.dll' name 'GetActiveProcessorCount';
function W_SetFilePointerEx(H: THandle; Distance: Int64;
  NewPos: PInt64; Method: DWORD): BOOL; stdcall;
  external 'kernel32.dll' name 'SetFilePointerEx';

const
  FILE_FLAG_OPEN_REPARSE_POINT_ = $00200000;
  FILE_FLAG_BACKUP_SEMANTICS_ = $02000000;
  FILE_ATTRIBUTE_REPARSE_POINT_ = $400;
  IO_REPARSE_TAG_SYMLINK = $A000000C;
  IO_REPARSE_TAG_MOUNT_POINT = $A0000003;
  FSCTL_GET_REPARSE_POINT = $000900A8;
  SYMBOLIC_LINK_FLAG_DIRECTORY = 1;
  SYMBOLIC_LINK_FLAG_ALLOW_UNPRIVILEGED_CREATE = 2;
  HANDLE_FLAG_INHERIT_ = 1;
  ERROR_FILE_NOT_FOUND_ = 2;
  ERROR_PATH_NOT_FOUND_ = 3;
  { the list of codes that Windows gives back in GetLastError }
  ERROR_ACCESS_DENIED_ = 5;
  ERROR_SHARING_VIOLATION_ = 32;
  ERROR_ALREADY_EXISTS_ = 183;
  ERROR_INVALID_PARAMETER_ = 87;

{ str <-> wide for the Windows API. The strings hold UTF-8 bytes
  whatever code page they are labelled with (the RTL's default is the
  ANSI code page), so no RTL code-page conversion may touch them. }
function WS(const S: RawByteString): UnicodeString;
var
  N: SizeUInt;
begin
  Result := '';
  if S = '' then
    Exit;
  { never more units than bytes, and one for the end }
  SetLength(Result, Length(S) + 1);
  N := Utf8ToUnicode(PUnicodeChar(Result), Length(S) + 1, PChar(S),
    Length(S));
  if N = 0 then
    N := 1;
  { the end mark does not belong to the text }
  SetLength(Result, N - 1);
end;

function US(const W: UnicodeString): string;
var
  N: SizeUInt;
begin
  Result := '';
  if W = '' then
    Exit;
  { at most three bytes for one unit }
  SetLength(Result, Length(W) * 3 + 1);
  N := UnicodeToUtf8(PChar(Result), Length(W) * 3 + 1, PUnicodeChar(W),
    Length(W));
  if N = 0 then
    N := 1;
  SetLength(Result, N - 1);
end;

function WinErr(const Path: string; const Path2: string = ''): EPyOSError;
var
  P2: string;
begin
  { the message can name one path or two }
  P2 := '';
  if Path2 <> '' then
    P2 := R(Path2);
  Result := PyWindowsError(GetLastError, R(Path), P2);
end;

function WinErrNoPath: EPyOSError;
begin
  Result := PyWindowsError(GetLastError);
end;

function CrtErr: EPyOSError;
begin
  Result := PyOSError(crt_errno^);
end;

function CrtPathErr(const Path: string): EPyOSError;
begin
  Result := PyOSError(crt_errno^, R(Path));
end;

const
  S_IFDIR_ = $4000;
  S_IFREG_ = $8000;
  S_IFLNK_ = $A000;
  S_IFCHR_ = $2000;
  S_IFIFO_ = $1000;
  { from 1601 to 1970, in steps of 100 ns }
  EPOCH_DIFF = 116444736000000000;

procedure FileTimeTo(const Ft: TFileTime; out Secs: Double; out Ns: Int64;
  out ISecs: Int64);
var
  T: Int64;
begin
  { FILE_TIME_to_time_t_nsec: C division, so toward zero }
  T := (Int64(Ft.dwHighDateTime) shl 32) or Ft.dwLowDateTime;
  T := T - EPOCH_DIFF;
  ISecs := T div 10000000;
  { a step has 100 ns }
  Ns := ISecs * 1000000000 + (T mod 10000000) * 100;
  Secs := ISecs + (T mod 10000000) * 100 * 1e-9;
end;

function AttributesToMode(Attr: DWORD): Int64;
begin
  if (Attr and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
    Result := S_IFDIR_ or $49  { 0o111 }
  else
    Result := S_IFREG_;
  if (Attr and FILE_ATTRIBUTE_READONLY) <> 0 then
    Result := Result or $124   { 0o444 }
  else
    Result := Result or $1B6;  { 0o666 }
end;

function IsExecExt(const Path: string): Boolean;
var
  E: string;
begin
  E := LowerCase(ExtractFileExt(Path));
  Result := (E = '.bat') or (E = '.cmd') or (E = '.exe') or (E = '.com');
end;

procedure InfoToStat(const Info: TByHandleFileInformation; Tag: DWORD;
  out S: TOsStatResult);
begin
  FillChar(S, SizeOf(S), 0);
  S.st_mode := AttributesToMode(Info.dwFileAttributes);
  { the number comes in two halves }
  S.st_size := (Int64(Info.nFileSizeHigh) shl 32) or Info.nFileSizeLow;
  S.st_dev := Info.dwVolumeSerialNumber;
  S.st_rdev := S.st_dev;
  FileTimeTo(Info.ftCreationTime, S.st_ctime, S.st_ctime_ns, S.st_ctime_i);
  FileTimeTo(Info.ftLastWriteTime, S.st_mtime, S.st_mtime_ns, S.st_mtime_i);
  FileTimeTo(Info.ftLastAccessTime, S.st_atime, S.st_atime_ns,
    S.st_atime_i);
  S.st_nlink := Info.nNumberOfLinks;
  S.st_ino := (QWord(Info.nFileIndexHigh) shl 32) or Info.nFileIndexLow;
  S.st_file_attributes := Info.dwFileAttributes;
  S.st_reparse_tag := Tag;
  { a link is shown as such, not as a file }
  if ((Info.dwFileAttributes and FILE_ATTRIBUTE_REPARSE_POINT_) <> 0) and
    (Tag = IO_REPARSE_TAG_SYMLINK) then
    S.st_mode := (S.st_mode and not $F000) or S_IFLNK_;
end;

procedure FindDataToStat(const D: TWin32FindDataW; out S: TOsStatResult);
begin
  FillChar(S, SizeOf(S), 0);
  S.st_mode := AttributesToMode(D.dwFileAttributes);
  S.st_size := (Int64(D.nFileSizeHigh) shl 32) or D.nFileSizeLow;
  FileTimeTo(D.ftCreationTime, S.st_ctime, S.st_ctime_ns, S.st_ctime_i);
  FileTimeTo(D.ftLastWriteTime, S.st_mtime, S.st_mtime_ns, S.st_mtime_i);
  FileTimeTo(D.ftLastAccessTime, S.st_atime, S.st_atime_ns, S.st_atime_i);
  { find data has no link count, inode or device: DirEntry.stat()
    leaves them 0 on Windows }
  S.st_file_attributes := D.dwFileAttributes;
  if (D.dwFileAttributes and FILE_ATTRIBUTE_REPARSE_POINT_) <> 0 then
  begin
    S.st_reparse_tag := D.dwReserved0;
    if D.dwReserved0 = IO_REPARSE_TAG_SYMLINK then
      S.st_mode := (S.st_mode and not $F000) or S_IFLNK_;
  end;
end;

type
  TFileAttributeTagInfo = record
    FileAttributes: DWORD;
    ReparseTag: DWORD;
  end;

function W_GetFileInformationByHandleEx(H: THandle; InfoClass: Integer;
  Info: Pointer; Size: DWORD): BOOL; stdcall;
  external 'kernel32.dll' name 'GetFileInformationByHandleEx';

const
  FileAttributeTagInfo = 9;

function IsReparseTagNameSurrogate(Tag: DWORD): Boolean;
begin
  { this bit tells that it only stands for something else }
  Result := (Tag and $20000000) <> 0;
end;

{ attributes_from_dir: the find data of the path itself }
function AttributesFromDir(const Path: string; out S: TOsStatResult)
  : Boolean;
var
  FD: TWin32FindDataW;
  FH: THandle;
begin
  FH := FindFirstFileW(PWideChar(WS(Path)), FD);
  if FH = INVALID_HANDLE_VALUE then
    Exit(False);
  { only the first answer is wanted }
  Windows.FindClose(FH);
  FindDataToStat(FD, S);
  Result := True;
end;

{ win32_xstat_impl, without the special cases for console devices and
  unhandled reparse points }
function WinStat(const Path: string; Traverse: Boolean;
  out S: TOsStatResult): Boolean;
var
  H: THandle;
  Flags: DWORD;
  Info: TByHandleFileInformation;
  TagInfo: TFileAttributeTagInfo;
  Err, FType: DWORD;
begin
  FillChar(S, SizeOf(S), 0);
  { the flag is needed to open a directory }
  Flags := FILE_ATTRIBUTE_NORMAL or FILE_FLAG_BACKUP_SEMANTICS_;
  if not Traverse then
    Flags := Flags or FILE_FLAG_OPEN_REPARSE_POINT_;
  H := CreateFileW(PWideChar(WS(Path)), FILE_READ_ATTRIBUTES, 0, nil,
    OPEN_EXISTING, Flags, 0);
  if H = INVALID_HANDLE_VALUE then
  begin
    { Either the path doesn't exist, or the caller lacks access }
    Err := GetLastError;
    if (Err = ERROR_ACCESS_DENIED_) or (Err = ERROR_SHARING_VIOLATION_) then
    begin
      { Try reading the parent directory }
      if not AttributesFromDir(Path, S) then
      begin
        case GetLastError of
          ERROR_FILE_NOT_FOUND_, ERROR_PATH_NOT_FOUND_, 21, 67: ;
        else
          SetLastError(Err);
        end;
        Exit(False);
      end;
      if (S.st_file_attributes and FILE_ATTRIBUTE_REPARSE_POINT_) <> 0 then
        if Traverse or not IsReparseTagNameSurrogate(S.st_reparse_tag) then
        begin
          { The stat call has to traverse but cannot, so fail }
          SetLastError(Err);
          Exit(False);
        end;
      Exit(True);
    end;
    Exit(False);
  end;
  try
    FillChar(TagInfo, SizeOf(TagInfo), 0);
    if not Traverse then
    begin
      { Without traverse, a reparse point that is not a name surrogate
        (a link) is opened again, traversing }
      if not W_GetFileInformationByHandleEx(H, FileAttributeTagInfo,
        @TagInfo, SizeOf(TagInfo)) then
      begin
        if GetLastError <> ERROR_INVALID_PARAMETER_ then
          Exit(False);
        TagInfo.ReparseTag := 0;
      end
      else if ((TagInfo.FileAttributes and FILE_ATTRIBUTE_REPARSE_POINT_)
        <> 0) and not IsReparseTagNameSurrogate(TagInfo.ReparseTag) then
      begin
        CloseHandle(H);
        H := INVALID_HANDLE_VALUE;
        Exit(WinStat(Path, True, S));
      end;
    end;
    FType := GetFileType(H);
    { a console, a pipe or something like that }
    if FType <> FILE_TYPE_DISK then
    begin
      if (FType = FILE_TYPE_UNKNOWN) and (GetLastError <> 0) then
        Exit(False);
      FillChar(S, SizeOf(S), 0);
      if FType = FILE_TYPE_CHAR then
        S.st_mode := S_IFCHR_
      else if FType = FILE_TYPE_PIPE then
        S.st_mode := S_IFIFO_;
      Exit(True);
    end;
    if not GetFileInformationByHandle(H, Info) then
      Exit(False);
    InfoToStat(Info, TagInfo.ReparseTag, S);
    { Set S_IEXEC if it is an .exe, .bat, ... }
    if ((Info.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) = 0) and
      IsExecExt(Path) then
      S.st_mode := S.st_mode or $49;
    Result := True;
  finally
    if H <> INVALID_HANDLE_VALUE then
      CloseHandle(H);
  end;
end;

type
  TInvalidParamHandler = procedure(Expr, Func, F: PWideChar; Line: DWORD;
    Res: PtrUInt); cdecl;

{ _Py_BEGIN_SUPPRESS_IPH: a bad fd gives EBADF, not the CRT's abort }
procedure NoInvalidParam(Expr, Func, F: PWideChar; Line: DWORD;
  Res: PtrUInt); cdecl;
begin
end;

procedure SuppressIPH;
var
  M: HMODULE;
  SetH: function(H: TInvalidParamHandler): TInvalidParamHandler; cdecl;
begin
  { tell the C library to keep quiet about bad numbers }
  M := GetModuleHandle('msvcrt.dll');
  if M = 0 then
    Exit;
  Pointer(SetH) := GetProcAddress(M, '_set_invalid_parameter_handler');
  if Assigned(SetH) then
    SetH(@NoInvalidParam);
end;

{$ELSE}

{ ---- the POSIX backend ---- }

var
  libc_environ_var: PPChar; external 'c' name 'environ';

function raw_setenv(Name, Value: PChar; Overwrite: Integer): Integer; cdecl;
  external 'c' name 'setenv';
function raw_unsetenv(Name: PChar): Integer; cdecl;
  external 'c' name 'unsetenv';
function libc_system(Cmd: PChar): Integer; cdecl;
  external 'c' name 'system';
function libc_getloadavg(L: PDouble; N: Integer): Integer; cdecl;
  external 'c' name 'getloadavg';
function libc_sysconf(Name: Integer): clong; cdecl;
  external 'c' name 'sysconf';
function libc_times(Buf: Pointer): clong; cdecl;
  external 'c' name 'times';
function raw_utimensat(DirFd: Integer; Path: PChar; Times: Pointer;
  Flags: Integer): Integer; cdecl;
  external 'c' name 'utimensat';
{$IFDEF DARWIN}
function raw_pipe(Fds: PInteger): Integer; cdecl;
  external 'c' name 'pipe';
function raw_dup2(Fd, Fd2: Integer): Integer; cdecl;
  external 'c' name 'dup2';
{ macOS has no pipe2 and dup3: the flag is set afterwards, as os.pipe and
  os.dup2 of CPython do it there; O_CLOEXEC is the only flag used }
function raw_pipe2(Fds: PInteger; Flags: Integer): Integer;
begin
  Result := raw_pipe(Fds);
  if (Result = 0) and (Flags and O_CLOEXEC <> 0) then
  begin
    FpFcntl(Fds[0], F_SETFD, 1);
    FpFcntl(Fds[1], F_SETFD, 1);
  end;
end;

function raw_dup3(Fd, Fd2, Flags: Integer): Integer;
begin
  Result := raw_dup2(Fd, Fd2);
  if (Result >= 0) and (Flags and O_CLOEXEC <> 0) then
    FpFcntl(Result, F_SETFD, 1);
end;

{$ELSE}
function raw_pipe2(Fds: PInteger; Flags: Integer): Integer; cdecl;
  external 'c' name 'pipe2';
function raw_dup3(Fd, Fd2, Flags: Integer): Integer; cdecl;
  external 'c' name 'dup3';
{$ENDIF}
function raw_pread(Fd: Integer; Buf: Pointer; Count: SizeUInt;
  Offset: Int64): SizeInt; cdecl;
  external 'c' name {$IFDEF DARWIN}'pread'{$ELSE}'pread64'{$ENDIF};
function raw_pwrite(Fd: Integer; Buf: Pointer; Count: SizeUInt;
  Offset: Int64): SizeInt; cdecl;
  external 'c' name {$IFDEF DARWIN}'pwrite'{$ELSE}'pwrite64'{$ENDIF};
function raw_getgroups(Size: Integer; List: PInteger): Integer; cdecl;
  external 'c' name 'getgroups';
procedure libc_exit(Code: Integer); cdecl; external 'c' name '_exit';
function libc_lchmod(Path: PChar; Mode: Integer): Integer; cdecl;
  external 'c' name 'chmod';
function raw_truncate(Path: PChar; Len: Int64): Integer; cdecl;
  external 'c' name {$IFDEF DARWIN}'truncate'{$ELSE}'truncate64'{$ENDIF};
function libc_isatty(Fd: Integer): Integer; cdecl;
  external 'c' name 'isatty';
function libc_clock_gettime(Clk: Integer; Ts: Pointer): Integer; cdecl;
  external 'c' name 'clock_gettime';

function libc_errno_location: PInteger; cdecl;
  external 'c' name
  {$IFDEF DARWIN}'__error'{$ELSE}'__errno_location'{$ENDIF};

{ libc calls set the C errno; the RTL's fpgeterrno is another variable }
function libc_setenv(Name, Value: PChar; Overwrite: Integer): Integer;
begin
  Result := raw_setenv(Name, Value, Overwrite);
  if Result < 0 then
    { pass the code on to where the errors are read }
    fpseterrno(libc_errno_location^);
end;

function libc_unsetenv(Name: PChar): Integer;
begin
  Result := raw_unsetenv(Name);
  if Result < 0 then
    fpseterrno(libc_errno_location^);
end;

function libc_utimensat(DirFd: Integer; Path: PChar; Times: Pointer;
  Flags: Integer): Integer;
begin
  Result := raw_utimensat(DirFd, Path, Times, Flags);
  if Result < 0 then
    fpseterrno(libc_errno_location^);
end;

function libc_truncate(Path: PChar; Len: Int64): Integer;
begin
  Result := raw_truncate(Path, Len);
  if Result < 0 then
    fpseterrno(libc_errno_location^);
end;

function libc_dup3(Fd, Fd2, Flags: Integer): Integer;
begin
  Result := raw_dup3(Fd, Fd2, Flags);
  if Result < 0 then
    fpseterrno(libc_errno_location^);
end;

function libc_pipe2(Fds: PInteger; Flags: Integer): Integer;
begin
  Result := raw_pipe2(Fds, Flags);
  if Result < 0 then
    fpseterrno(libc_errno_location^);
end;

function libc_pread(Fd: Integer; Buf: Pointer; Count: SizeUInt;
  Offset: Int64): SizeInt;
begin
  Result := raw_pread(Fd, Buf, Count, Offset);
  if Result < 0 then
    fpseterrno(libc_errno_location^);
end;

function libc_pwrite(Fd: Integer; Buf: Pointer; Count: SizeUInt;
  Offset: Int64): SizeInt;
begin
  Result := raw_pwrite(Fd, Buf, Count, Offset);
  if Result < 0 then
    fpseterrno(libc_errno_location^);
end;

function libc_getgroups(Size: Integer; List: PInteger): Integer;
begin
  Result := raw_getgroups(Size, List);
  if Result < 0 then
    fpseterrno(libc_errno_location^);
end;

const
  { paths start in the current directory }
  AT_FDCWD = {$IFDEF DARWIN}-2{$ELSE}-100{$ENDIF};
  { the link itself, not what it points to }
  AT_SYMLINK_NOFOLLOW = {$IFDEF DARWIN}$20{$ELSE}$100{$ENDIF};
  UTIME_NOW = {$IFDEF DARWIN}-1{$ELSE}(1 shl 30) - 1{$ENDIF};
  F_DUPFD_CLOEXEC = {$IFDEF DARWIN}67{$ELSE}1030{$ENDIF};
  FD_CLOEXEC = 1;
  {$IFDEF LINUX}
  SC_CLK_TCK = 2;
  SC_NPROCESSORS_ONLN = 84;
  {$ELSE}
  SC_CLK_TCK = 3;
  SC_NPROCESSORS_ONLN = 58;
  {$ENDIF}

function PosixErr(const Path: string = ''; const Path2: string = '')
  : EPyOSError;
var
  P1, P2: string;
begin
  P1 := '';
  P2 := '';
  if Path <> '' then
    P1 := R(Path);
  if Path2 <> '' then
    P2 := R(Path2);
  Result := PyOSError(fpgeterrno, P1, P2);
end;

{ an error for a call given a path (the path is in the message even
  when it is empty) }
function PathErr(const Path: string; const Path2: string = ''): EPyOSError;
var
  P2: string;
begin
  P2 := '';
  if Path2 <> '' then
    P2 := R(Path2);
  Result := PyOSError(fpgeterrno, R(Path), P2);
end;

function FdErr: EPyOSError;
begin
  Result := PyOSError(fpgeterrno);
end;

procedure FillStat(const St: BaseUnix.Stat; out S: TOsStatResult);
var
  A, M, C: Int64;
begin
  FillChar(S, SizeOf(S), 0);
  { the RTL declares the time fields unsigned; they are time_t }
  { before 1970 the time is below 0 }
  A := Int64(St.st_atime);
  M := Int64(St.st_mtime);
  C := Int64(St.st_ctime);
  S.st_mode := St.st_mode;
  S.st_ino := St.st_ino;
  S.st_dev := St.st_dev;
  S.st_nlink := Int64(St.st_nlink);
  S.st_uid := St.st_uid;
  S.st_gid := St.st_gid;
  S.st_size := Int64(St.st_size);
  S.st_atime_i := A;
  S.st_mtime_i := M;
  S.st_ctime_i := C;
  S.st_atime := A + Int64(St.st_atime_nsec) * 1e-9;
  S.st_mtime := M + Int64(St.st_mtime_nsec) * 1e-9;
  S.st_ctime := C + Int64(St.st_ctime_nsec) * 1e-9;
  S.st_atime_ns := A * 1000000000 + Int64(St.st_atime_nsec);
  S.st_mtime_ns := M * 1000000000 + Int64(St.st_mtime_nsec);
  S.st_ctime_ns := C * 1000000000 + Int64(St.st_ctime_nsec);
  S.st_blocks := Int64(St.st_blocks);
  S.st_blksize := Int64(St.st_blksize);
  S.st_rdev := St.st_rdev;
end;

function CStrings(const A: array of string): PPChar;
var
  I: Integer;
begin
  { one more for the empty pointer at the end }
  Result := AllocMem((Length(A) + 1) * SizeOf(PChar));
  for I := 0 to High(A) do
    Result[I] := StrNew(PChar(A[I]));
  Result[Length(A)] := nil;
end;

procedure FreeCStrings(P: PPChar);
var
  I: Integer;
begin
  I := 0;
  while P[I] <> nil do
  begin
    StrDispose(P[I]);
    Inc(I);
  end;
  FreeMem(P);
end;

{$ENDIF}

{ ---- stat ---- }

function OsStat(const Path: string; FollowSymlinks: Boolean): TOsStatResult;
{$IFNDEF WINDOWS}
var
  St: BaseUnix.Stat;
  Rc: cint;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  if not WinStat(Path, FollowSymlinks, Result) then
    raise WinErr(Path);
  {$ELSE}
  FillChar(St, SizeOf(St), 0);
  if FollowSymlinks then
    Rc := fpStat(PChar(Path), St)
  else
    Rc := fpLStat(PChar(Path), St);
  { the error text names the path }
  if Rc <> 0 then
    raise PathErr(Path);
  FillStat(St, Result);
  {$ENDIF}
end;

function OsLstat(const Path: string): TOsStatResult;
begin
  Result := OsStat(Path, False);
end;

function OsFstat(Fd: Integer): TOsStatResult;
{$IFDEF WINDOWS}
var
  H: THandle;
  Info: TByHandleFileInformation;
  T: DWORD;
{$ELSE}
var
  St: BaseUnix.Stat;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  H := THandle(crt_get_osfhandle(Fd));
  { _Py_fstat_noraise sets ERROR_INVALID_HANDLE }
  if H = INVALID_HANDLE_VALUE then
    raise PyWindowsError(6);
  FillChar(Result, SizeOf(Result), 0);
  T := GetFileType(H);
  { only a real file has all the data }
  if T = FILE_TYPE_DISK then
  begin
    if not GetFileInformationByHandle(H, Info) then
      raise WinErrNoPath;
    InfoToStat(Info, 0, Result);
  end
  else if T = FILE_TYPE_CHAR then
    Result.st_mode := S_IFCHR_
  else if T = FILE_TYPE_PIPE then
    Result.st_mode := S_IFIFO_;
  {$ELSE}
  FillChar(St, SizeOf(St), 0);
  if fpFStat(Fd, St) <> 0 then
    raise FdErr;
  FillStat(St, Result);
  {$ENDIF}
end;

function OsStatRepr(const S: TOsStatResult): string;
begin
  { the ten fields that Python shows }
  Result := Format('os.stat_result(st_mode=%d, st_ino=%d, st_dev=%d, ' +
    'st_nlink=%d, st_uid=%d, st_gid=%d, st_size=%d, st_atime=%d, ' +
    'st_mtime=%d, st_ctime=%d)', [S.st_mode, S.st_ino, S.st_dev,
    S.st_nlink, S.st_uid, S.st_gid, S.st_size, S.st_atime_i, S.st_mtime_i,
    S.st_ctime_i]);
end;

{ ---- environ ---- }

{$IFDEF WINDOWS}
function crt_wputenv(Env: PWideChar): Integer; cdecl;
  external 'msvcrt.dll' name '_wputenv';

{ win32_putenv(name, value): value '' with Unset for unsetenv }
procedure Win32Putenv(const Key, Value: string; Unset: Boolean);
var
  Env: UnicodeString;
begin
  { Search from index 1 because on Windows starting '=' is allowed for
    defining hidden environment variables }
  if (Key = '') or (Pos('=', Copy(Key, 2, MaxInt)) > 0) then
    raise EPyValueError.Create('illegal environment variable name');
  { a name without a value takes the variable away }
  if Unset then
    Env := WS(Key) + '='
  else
    Env := WS(Key) + '=' + WS(Value);
  if Pos(WideChar(0), Env) > 0 then
    raise EPyValueError.Create('embedded null character');
  if crt_wputenv(PWideChar(Env)) <> 0 then
    raise CrtErr;
end;
{$ENDIF}

procedure OsPutenv(const Key, Value: string);
begin
  {$IFDEF WINDOWS}
  Win32Putenv(Key, Value, False);
  {$ELSE}
  { the names go through PyUnicode_FSConverter first }
  if (Pos(#0, Key) > 0) or (Pos(#0, Value) > 0) then
    raise EPyValueError.Create('embedded null byte');
  if Pos('=', Key) > 0 then
    raise EPyValueError.Create('illegal environment variable name');
  { 1 means that an old value is replaced }
  if libc_setenv(PChar(Key), PChar(Value), 1) <> 0 then
    raise FdErr;
  {$ENDIF}
end;

procedure OsUnsetenv(const Key: string);
begin
  {$IFDEF WINDOWS}
  Win32Putenv(Key, '', True);
  {$ELSE}
  if Pos(#0, Key) > 0 then
    raise EPyValueError.Create('embedded null byte');
  if libc_unsetenv(PChar(Key)) <> 0 then
    raise FdErr;
  {$ENDIF}
end;

{ the key as _Environ stores it (encodekey) }
function EncodeKey(const Key: string): string;
begin
  {$IFDEF WINDOWS}
  { names do not care for big and small letters on Windows }
  Result := US(WideUpperCase(WS(Key)));
  {$ELSE}
  Result := Key;
  {$ENDIF}
end;

constructor TOsEnviron.Create;
begin
  inherited Create;
  { names and values side by side, in the order of the system }
  FKeys := TStringList.Create;
  FValues := TStringList.Create;
  Reload;
end;

destructor TOsEnviron.Destroy;
begin
  FKeys.Free;
  FValues.Free;
  inherited Destroy;
end;

procedure TOsEnviron.Reload;
var
  {$IFDEF WINDOWS}
  P, Q: PWideChar;
  {$ELSE}
  P: PPChar;
  {$ENDIF}
  S, K: string;
  I: Integer;
begin
  FKeys.Clear;
  FValues.Clear;
  {$IFDEF WINDOWS}
  P := GetEnvironmentStringsW;
  if P = nil then
    Exit;
  Q := P;
  try
    { the texts stand one after the other, an empty one ends the list }
    while Q^ <> #0 do
    begin
      S := US(UnicodeString(Q));
      Inc(Q, StrLen(Q) + 1);
      { the nt start-up skips names that start with '=' (drive cwds) }
      I := Pos('=', System.Copy(S, 2, MaxInt));
      if I = 0 then
        Continue;
      I := I + 1;
      K := EncodeKey(System.Copy(S, 1, I - 1));
      if IndexOfKey(K) >= 0 then
        Continue;
      FKeys.Add(K);
      FValues.Add(System.Copy(S, I + 1, MaxInt));
    end;
  finally
    FreeEnvironmentStringsW(P);
  end;
  {$ELSE}
  { the list of the C library, which also has later changes }
  P := libc_environ_var;
  if P = nil then
    Exit;
  while P^ <> nil do
  begin
    S := StrPas(P^);
    Inc(P);
    I := Pos('=', S);
    if I = 0 then
      Continue;
    K := System.Copy(S, 1, I - 1);
    { convertenviron keeps the first of duplicate names }
    if IndexOfKey(K) >= 0 then
      Continue;
    FKeys.Add(K);
    FValues.Add(System.Copy(S, I + 1, MaxInt));
  end;
  {$ENDIF}
end;

function TOsEnviron.IndexOfKey(const Key: string): Integer;
var
  I: Integer;
begin
  { few enough for a simple search }
  for I := 0 to FKeys.Count - 1 do
    if FKeys[I] = Key then
      Exit(I);
  Result := -1;
end;

function TOsEnviron.GetItem(const Key: string): string;
var
  I: Integer;
begin
  I := IndexOfKey(EncodeKey(Key));
  if I < 0 then
    raise EPyKeyError.Create(R(Key));
  Result := FValues[I];
end;

function TOsEnviron.GetHas(const Key: string; out Value: string): Boolean;
var
  I: Integer;
begin
  I := IndexOfKey(EncodeKey(Key));
  Result := I >= 0;
  if Result then
    Value := FValues[I]
  else
    Value := '';
end;

function TOsEnviron.Get(const Key: string; const Default: string): string;
begin
  if not GetHas(Key, Result) then
    Result := Default;
end;

procedure TOsEnviron.SetItem(const Key, Value: string);
var
  K: string;
  I: Integer;
begin
  K := EncodeKey(Key);
  { first for the system, as that can fail }
  OsPutenv(K, Value);
  I := IndexOfKey(K);
  if I >= 0 then
    FValues[I] := Value
  else
  begin
    FKeys.Add(K);
    FValues.Add(Value);
  end;
end;

procedure TOsEnviron.DelItem(const Key: string);
var
  K: string;
  I: Integer;
begin
  K := EncodeKey(Key);
  { also when it is not in our list, as in Python }
  OsUnsetenv(K);
  I := IndexOfKey(K);
  if I < 0 then
    raise EPyKeyError.Create(R(Key));
  FKeys.Delete(I);
  FValues.Delete(I);
end;

function TOsEnviron.Contains(const Key: string): Boolean;
begin
  Result := IndexOfKey(EncodeKey(Key)) >= 0;
end;

function TOsEnviron.Len: Integer;
begin
  Result := FKeys.Count;
end;

function TOsEnviron.Keys: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, FKeys.Count);
  for I := 0 to FKeys.Count - 1 do
    Result[I] := FKeys[I];
end;

function TOsEnviron.Values: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, FValues.Count);
  for I := 0 to FValues.Count - 1 do
    Result[I] := FValues[I];
end;

function TOsEnviron.SetDefault(const Key, Value: string): string;
begin
  if not Contains(Key) then
    SetItem(Key, Value);
  { the value that was there wins }
  Result := GetItem(Key);
end;

function TOsEnviron.Repr: string;
var
  I: Integer;
begin
  Result := 'environ({';
  for I := 0 to FKeys.Count - 1 do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + R(FKeys[I]) + ': ' + R(FValues[I]);
  end;
  Result := Result + '})';
end;

procedure TOsEnviron.Copy(out AKeys, AValues: TStringArray);
begin
  AKeys := Keys;
  AValues := Values;
end;

procedure TOsEnviron.Clear;
begin
  { MutableMapping.clear: popitem() until empty, from the front }
  while FKeys.Count > 0 do
    DelItem(FKeys[0]);
end;

function OsGetenvHas(const Key: string; out Value: string): Boolean;
begin
  Result := OsEnviron.GetHas(Key, Value);
end;

function OsGetenv(const Key: string; const Default: string): string;
begin
  Result := OsEnviron.Get(Key, Default);
end;

function SplitPath(const S: string): TStringArray;
begin
  Result := S.Split([OsPathSep]);
  { an empty text is one empty folder, not no folder }
  if S = '' then
  begin
    SetLength(Result, 1);
    Result[0] := '';
  end;
end;

function OsGetExecPath: TStringArray;
var
  P: string;
begin
  if not OsEnviron.GetHas('PATH', P) then
    { without PATH a few usual folders are searched }
    P := OsDefPath;
  Result := SplitPath(P);
end;

function OsGetExecPath(const EnvKeys, EnvValues: array of string)
  : TStringArray;
var
  I: Integer;
  P: string;
  Found: Boolean;
begin
  Found := False;
  P := '';
  for I := 0 to High(EnvKeys) do
    if EnvKeys[I] = 'PATH' then
    begin
      P := EnvValues[I];
      Found := True;
    end;
  if not Found then
    P := OsDefPath;
  Result := SplitPath(P);
end;

{ ---- files and directories ---- }

function OsGetcwd: string;
{$IFDEF WINDOWS}
var
  Buf: array[0..32767] of WideChar;
  N: DWORD;
begin
  N := GetCurrentDirectoryW(Length(Buf), @Buf[0]);
  if N = 0 then
    raise WinErrNoPath;
  { only to give the result a value before }
  SetString(Result, nil, 0);
  Result := US(Copy(UnicodeString(PWideChar(@Buf[0])), 1, N));
end;
{$ELSE}
var
  Buf: array[0..4095] of Char;
begin
  if fpGetCwd(@Buf[0], SizeOf(Buf)) = nil then
    raise FdErr;
  Result := StrPas(@Buf[0]);
end;
{$ENDIF}

procedure OsChdir(const Path: string);
begin
  {$IFDEF WINDOWS}
  if not SetCurrentDirectoryW(PWideChar(WS(Path))) then
    raise WinErr(Path);
  {$ELSE}
  if fpChdir(PChar(Path)) <> 0 then
    raise PathErr(Path);
  {$ENDIF}
end;

procedure OsMkdir(const Path: string; Mode: Integer);
begin
  {$IFDEF WINDOWS}
  if not CreateDirectoryW(PWideChar(WS(Path)), nil) then
    raise WinErr(Path);
  {$ELSE}
  if fpMkdir(PChar(Path), Mode) <> 0 then
    raise PathErr(Path);
  {$ENDIF}
end;

function PathExists(const P: string): Boolean;
begin
  try
    OsStat(P);
    Result := True;
  except
    on EPyOSError do
      Result := False;
  end;
end;

function PathIsDir(const P: string): Boolean;
begin
  try
    { the bits for the kind of file }
    Result := (OsStat(P).st_mode and $F000) = $4000;
  except
    on EPyOSError do
      Result := False;
  end;
end;

function PathIsLink(const P: string): Boolean;
begin
  try
    Result := (OsLstat(P).st_mode and $F000) = $A000;
  except
    on EPyOSError do
      Result := False;
  end;
end;

procedure OsMakedirs(const Name: string; Mode: Integer; ExistOk: Boolean);
var
  HT: TStringPair;
  Head, Tail: string;
begin
  { the last part is the new folder, the rest must exist }
  HT := PathLib.Split(Name);
  Head := HT.Head;
  Tail := HT.Tail;
  { the name ends with a slash, so split once more }
  if Tail = '' then
  begin
    HT := PathLib.Split(Head);
    Head := HT.Head;
    Tail := HT.Tail;
  end;
  if (Head <> '') and (Tail <> '') and not PathExists(Head) then
  begin
    try
      { first all folders above, with the usual rights }
      OsMakedirs(Head, $1FF, ExistOk);
    except
      { Defeats race condition when another thread created the path }
      on EPyFileExistsError do ;
    end;
    { xxx/newdir/. exists if xxx/newdir exists }
    if Tail = OsCurDir then
      Exit;
  end;
  try
    OsMkdir(Name, Mode);
  except
    on EPyOSError do
      { Cannot rely on checking for EEXIST, since the operating system
        could give priority to other errors like EACCES or EROFS }
      if not ExistOk or not PathIsDir(Name) then
        raise;
  end;
end;

procedure OsRmdir(const Path: string);
begin
  {$IFDEF WINDOWS}
  if not RemoveDirectoryW(PWideChar(WS(Path))) then
    raise WinErr(Path);
  {$ELSE}
  if fpRmdir(PChar(Path)) <> 0 then
    raise PathErr(Path);
  {$ENDIF}
end;

procedure OsRemovedirs(const Name: string);
var
  HT: TStringPair;
  Head, Tail: string;
begin
  { this one must work, the ones above only if they are empty }
  OsRmdir(Name);
  HT := PathLib.Split(Name);
  Head := HT.Head;
  Tail := HT.Tail;
  if Tail = '' then
  begin
    HT := PathLib.Split(Head);
    Head := HT.Head;
    Tail := HT.Tail;
  end;
  while (Head <> '') and (Tail <> '') do
  begin
    try
      OsRmdir(Head);
    except
      { not empty, so stop here }
      on EPyOSError do
        Break;
    end;
    HT := PathLib.Split(Head);
    Head := HT.Head;
    Tail := HT.Tail;
  end;
end;

procedure OsRemove(const Path: string);
{$IFDEF WINDOWS}
var
  Attr: DWORD;
  Ok: Boolean;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  Ok := DeleteFileW(PWideChar(WS(Path)));
  if not Ok and (GetLastError = ERROR_ACCESS_DENIED_) then
  begin
    { a directory symlink or junction is removed with RemoveDirectory }
    Attr := GetFileAttributesW(PWideChar(WS(Path)));
    if (Attr <> $FFFFFFFF) and
      ((Attr and FILE_ATTRIBUTE_DIRECTORY) <> 0) and
      ((Attr and FILE_ATTRIBUTE_REPARSE_POINT_) <> 0) then
      Ok := RemoveDirectoryW(PWideChar(WS(Path)))
    else
      SetLastError(ERROR_ACCESS_DENIED_);
  end;
  if not Ok then
    raise WinErr(Path);
  {$ELSE}
  if fpUnlink(PChar(Path)) <> 0 then
    raise PathErr(Path);
  {$ENDIF}
end;

procedure OsUnlink(const Path: string);
begin
  OsRemove(Path);
end;

procedure DoRename(const Src, Dst: string; Replace: Boolean);
{$IFDEF WINDOWS}
var
  Flags: DWORD;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  Flags := 0;
  if Replace then
    { as on Unix, the old file goes away }
    Flags := MOVEFILE_REPLACE_EXISTING;
  if not MoveFileExW(PWideChar(WS(Src)), PWideChar(WS(Dst)), Flags) then
    raise PyWindowsError(GetLastError, R(Src), R(Dst));
  {$ELSE}
  if fpRename(PChar(Src), PChar(Dst)) <> 0 then
    raise PyOSError(fpgeterrno, R(Src), R(Dst));
  {$ENDIF}
end;

procedure OsRename(const Src, Dst: string);
begin
  DoRename(Src, Dst, False);
end;

procedure OsReplace(const Src, Dst: string);
begin
  DoRename(Src, Dst, True);
end;

procedure OsRenames(const Old, New: string);
var
  HT: TStringPair;
begin
  { make the folders for the new name }
  HT := PathLib.Split(New);
  if (HT.Head <> '') and (HT.Tail <> '') and not PathExists(HT.Head) then
    OsMakedirs(HT.Head);
  OsRename(Old, New);
  HT := PathLib.Split(Old);
  { the old folders, if they are empty now }
  if (HT.Head <> '') and (HT.Tail <> '') then
    try
      OsRemovedirs(HT.Head);
    except
      { there is still something in them }
      on EPyOSError do ;
    end;
end;

procedure OsLink(const Src, Dst: string);
begin
  {$IFDEF WINDOWS}
  if not W_CreateHardLinkW(PWideChar(WS(Dst)), PWideChar(WS(Src)), nil) then
    raise PyWindowsError(GetLastError, R(Src), R(Dst));
  {$ELSE}
  if fpLink(PChar(Src), PChar(Dst)) <> 0 then
    raise PyOSError(fpgeterrno, R(Src), R(Dst));
  {$ENDIF}
end;

{$IFDEF WINDOWS}
{ _check_dirW: is src, taken relative to the directory of dest, a
  directory? }
function CheckDirW(const Src, Dest: string): Boolean;
var
  I: Integer;
  Parent, Resolved: string;
  Attr: DWORD;
begin
  { dest_parent = os.path.dirname(dest) }
  I := Length(Dest);
  while (I > 0) and not (Dest[I] in ['\', '/']) do
    Dec(I);
  if I > 0 then
    Parent := Copy(Dest, 1, I - 1)
  else
    Parent := '';
  { src_resolved = os.path.join(dest_parent, src) }
  if (Parent = '') or ((Src <> '') and (Src[1] in ['\', '/'])) or
    ((Length(Src) >= 2) and (Src[2] = ':')) then
    Resolved := Src
  { the target is seen from the folder of the link }
  else
    Resolved := Parent + '\' + Src;
  Attr := GetFileAttributesW(PWideChar(WS(Resolved)));
  Result := (Attr <> $FFFFFFFF) and
    ((Attr and FILE_ATTRIBUTE_DIRECTORY) <> 0);
end;
{$ENDIF}

procedure OsSymlink(const Target, Path: string; TargetIsDirectory: Boolean);
{$IFDEF WINDOWS}
var
  Flags: DWORD;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  Flags := SYMBOLIC_LINK_FLAG_ALLOW_UNPRIVILEGED_CREATE;
  { if src is a directory, ensure target_is_directory==1 }
  if CheckDirW(Target, Path) then
    TargetIsDirectory := True;
  if TargetIsDirectory then
    Flags := Flags or SYMBOLIC_LINK_FLAG_DIRECTORY;
  if not W_CreateSymbolicLinkW(PWideChar(WS(Path)), PWideChar(WS(Target)),
    Flags) then
    raise PyWindowsError(GetLastError, R(Target), R(Path));
  {$ELSE}
  if fpSymlink(PChar(Target), PChar(Path)) <> 0 then
    raise PyOSError(fpgeterrno, R(Target), R(Path));
  {$ENDIF}
end;

function OsReadlink(const Path: string): string;
{$IFDEF WINDOWS}
var
  H: THandle;
  Buf: array[0..16383] of Byte;
  Got: DWORD;
  Tag: DWORD;
  Off, Len: Word;
  P: PWideChar;
  W: UnicodeString;
begin
  { open the link itself, not what it points to }
  H := CreateFileW(PWideChar(WS(Path)), 0, 0, nil, OPEN_EXISTING,
    FILE_FLAG_OPEN_REPARSE_POINT_ or FILE_FLAG_BACKUP_SEMANTICS_, 0);
  if H = INVALID_HANDLE_VALUE then
    raise WinErr(Path);
  try
    if not DeviceIoControl(H, FSCTL_GET_REPARSE_POINT, nil, 0, @Buf[0],
      SizeOf(Buf), Got, nil) then
      raise WinErr(Path);
  finally
    CloseHandle(H);
  end;
  Tag := PDWORD(@Buf[0])^;
  { REPARSE_DATA_BUFFER: tag, length, reserved, then the substitute and
    print name offsets and lengths }
  if Tag = IO_REPARSE_TAG_SYMLINK then
  begin
    { where the name begins and how long it is, in bytes }
    Off := PWord(@Buf[8])^;
    Len := PWord(@Buf[10])^;
    P := PWideChar(@Buf[20 + Off]);
  end
  else if Tag = IO_REPARSE_TAG_MOUNT_POINT then
  begin
    Off := PWord(@Buf[8])^;
    Len := PWord(@Buf[10])^;
    P := PWideChar(@Buf[16 + Off]);
  end
  else
  begin
    raise EPyValueError.Create('not a symbolic link');
  end;
  { two bytes for each unit }
  SetString(W, P, Len div 2);
  { the \??\ prefix of the substitute name becomes \\?\ }
  if Copy(W, 1, 4) = '\??\' then
    W := '\\?\' + Copy(W, 5, MaxInt);
  Result := US(W);
end;
{$ELSE}
var
  Buf: array[0..4095] of Char;
  N: SizeInt;
begin
  { the answer has no end mark }
  N := fpReadLink(PChar(Path), @Buf[0], SizeOf(Buf));
  if N < 0 then
    raise PathErr(Path);
  SetString(Result, PChar(@Buf[0]), N);
end;
{$ENDIF}

{ ---- scandir and listdir ---- }

function JoinEntry(const Dir, Name: string): string;
begin
  { DirEntry path: join(scandir_path, name) }
  {$IFDEF WINDOWS}
  { after the colon of a drive no slash is needed }
  if (Dir <> '') and not (Dir[Length(Dir)] in ['\', '/', ':']) then
    Result := Dir + '\' + Name
  else
    Result := Dir + Name;
  {$ELSE}
  if (Dir <> '') and (Dir[Length(Dir)] <> '/') then
    Result := Dir + '/' + Name
  else
    Result := Dir + Name;
  {$ENDIF}
end;

function OsScandir(const Path: string): TOsDirEntryArray;
var
  N: Integer;
{$IFDEF WINDOWS}
  FD: TWin32FindDataW;
  H: THandle;
  Pat, Name: string;
  E: TOsDirEntry;
{$ELSE}
  D: pDir;
  Ent: pDirent;
  Name: string;
{$ENDIF}
begin
  Result := nil;
  N := 0;
  {$IFDEF WINDOWS}
  if Path = '' then
  begin
    { as CPython's path conversion leaves it: the path is not found }
    SetLastError(ERROR_PATH_NOT_FOUND_);
    raise WinErr(Path);
  end;
  Pat := Path;
  if (Pat <> '') and not (Pat[Length(Pat)] in ['\', '/', ':']) then
    Pat := Pat + '\*.*'
  else
    Pat := Pat + '*.*';
  H := FindFirstFileW(PWideChar(WS(Pat)), FD);
  if H = INVALID_HANDLE_VALUE then
  begin
    { an empty drive has not even the dot entries }
    if GetLastError = ERROR_FILE_NOT_FOUND_ then
      Exit;
    raise WinErr(Path);
  end;
  try
    repeat
      Name := US(UnicodeString(PWideChar(@FD.cFileName[0])));
      if (Name = '.') or (Name = '..') then
        Continue;
      FillChar(E, SizeOf(E), 0);
      E.Name := Name;
      E.Path := JoinEntry(Path, Name);
      E.DType := -1;
      E.Attributes := FD.dwFileAttributes;
      if (FD.dwFileAttributes and FILE_ATTRIBUTE_REPARSE_POINT_) <> 0 then
        E.ReparseTag := FD.dwReserved0;
      FindDataToStat(FD, E.WinStat);
      { more room in big steps }
      if N = Length(Result) then
        SetLength(Result, N * 2 + 8);
      Result[N] := E;
      Inc(N);
    until not FindNextFileW(H, FD);
    if GetLastError <> ERROR_NO_MORE_FILES then
      raise WinErr(Path);
  finally
    Windows.FindClose(H);
  end;
  {$ELSE}
  D := fpOpenDir(PChar(Path));
  if D = nil then
    raise PathErr(Path);
  try
    repeat
      { to tell an error from the end of the list }
      fpseterrno(0);
      Ent := fpReadDir(D^);
      if Ent = nil then
      begin
        if fpgeterrno <> 0 then
          raise PathErr(Path);
        Break;
      end;
      Name := StrPas(PChar(@Ent^.d_name[0]));
      if (Name = '.') or (Name = '..') then
        Continue;
      if N = Length(Result) then
        SetLength(Result, N * 2 + 8);
      Result[N].Name := Name;
      Result[N].Path := JoinEntry(Path, Name);
      { this comes for free, so later questions are quick }
      Result[N].Ino := Ent^.d_fileno;
      Result[N].DType := Ent^.d_type;
      Inc(N);
    until False;
  finally
    fpCloseDir(D^);
  end;
  {$ENDIF}
  { cut off the room that is left }
  SetLength(Result, N);
end;

function OsListdir(const Path: string): TStringArray;
var
  E: TOsDirEntryArray;
  I: Integer;
begin
  E := OsScandir(Path);
  Result := nil;
  SetLength(Result, Length(E));
  for I := 0 to High(E) do
    Result[I] := E[I].Name;
end;

{$IFNDEF WINDOWS}
const
  DT_UNKNOWN = 0;
  DT_DIR = 4;
  DT_REG = 8;
  DT_LNK = 10;
{$ENDIF}

function OsEntryStat(const E: TOsDirEntry; FollowSymlinks: Boolean)
  : TOsStatResult;
begin
  {$IFDEF WINDOWS}
  { the lstat() result comes from the find data }
  if FollowSymlinks and OsEntryIsSymlink(E) then
    Result := OsStat(E.Path)
  else
    Result := E.WinStat;
  {$ELSE}
  Result := OsStat(E.Path, FollowSymlinks);
  {$ENDIF}
end;

function OsEntryIsSymlink(const E: TOsDirEntry): Boolean;
begin
  {$IFDEF WINDOWS}
  Result := ((E.Attributes and FILE_ATTRIBUTE_REPARSE_POINT_) <> 0) and
    (E.ReparseTag = IO_REPARSE_TAG_SYMLINK);
  {$ELSE}
  { not all file systems tell the kind }
  if E.DType <> DT_UNKNOWN then
    Result := E.DType = DT_LNK
  else
    Result := (OsLstat(E.Path).st_mode and $F000) = $A000;
  {$ENDIF}
end;

function OsEntryIsJunction(const E: TOsDirEntry): Boolean;
begin
  {$IFDEF WINDOWS}
  Result := ((E.Attributes and FILE_ATTRIBUTE_REPARSE_POINT_) <> 0) and
    (E.ReparseTag = IO_REPARSE_TAG_MOUNT_POINT);
  {$ELSE}
  Result := False;
  {$ENDIF}
end;

{ DirEntry_test_mode }
function TestMode(const E: TOsDirEntry; FollowSymlinks: Boolean;
  ModeBits: Int64): Boolean;
var
  St: TOsStatResult;
  NeedStat: Boolean;
begin
  {$IFDEF WINDOWS}
  { for a link look at what it points to }
  NeedStat := FollowSymlinks and OsEntryIsSymlink(E);
  {$ELSE}
  NeedStat := (E.DType = DT_UNKNOWN) or
    (FollowSymlinks and OsEntryIsSymlink(E));
  {$ENDIF}
  if NeedStat then
  begin
    try
      St := OsEntryStat(E, FollowSymlinks);
    except
      on EPyFileNotFoundError do
        Exit(False);
    end;
    Exit((St.st_mode and $F000) = ModeBits);
  end
  else if OsEntryIsSymlink(E) then
    Exit(False);
  {$IFDEF WINDOWS}
  if ModeBits = $4000 then
    Result := (E.Attributes and FILE_ATTRIBUTE_DIRECTORY) <> 0
  else
    Result := (E.Attributes and FILE_ATTRIBUTE_DIRECTORY) = 0;
  {$ELSE}
  { no extra call is needed }
  if ModeBits = $4000 then
    Result := E.DType = DT_DIR
  else
    Result := E.DType = DT_REG;
  {$ENDIF}
end;

function OsEntryIsDir(const E: TOsDirEntry; FollowSymlinks: Boolean)
  : Boolean;
begin
  Result := TestMode(E, FollowSymlinks, $4000);
end;

function OsEntryIsFile(const E: TOsDirEntry; FollowSymlinks: Boolean)
  : Boolean;
begin
  Result := TestMode(E, FollowSymlinks, $8000);
end;

function OsEntryInode(const E: TOsDirEntry): QWord;
begin
  {$IFDEF WINDOWS}
  Result := OsLstat(E.Path).st_ino;
  {$ELSE}
  Result := E.Ino;
  {$ENDIF}
end;

function OsEntryRepr(const E: TOsDirEntry): string;
begin
  Result := '<DirEntry ' + R(E.Name) + '>';
end;

function OsScandirIsFile(const E: TOsDirEntry; FollowLinks: Boolean)
  : Boolean;
begin
  Result := OsEntryIsFile(E, FollowLinks);
end;

function OsScandirIsDir(const E: TOsDirEntry; FollowLinks: Boolean)
  : Boolean;
begin
  Result := OsEntryIsDir(E, FollowLinks);
end;

function OsScandirIsSymlink(const E: TOsDirEntry): Boolean;
begin
  Result := OsEntryIsSymlink(E);
end;

{ ---- walk ---- }

type
  TWalkItem = class
    IsTuple: Boolean;
    Top: string;
    Dirs, Files: TStringList;
    destructor Destroy; override;
  end;

destructor TWalkItem.Destroy;
begin
  Dirs.Free;
  Files.Free;
  inherited Destroy;
end;

constructor TOsWalk.Create(const ATop: string; ATopDown: Boolean;
  AOnError: TOsWalkError; AFollowLinks: Boolean);
begin
  inherited Create;
  { the last one added is the next one }
  FStack := TList.Create;
  FTopDown := ATopDown;
  FOnError := AOnError;
  FFollowLinks := AFollowLinks;
  Push(ATop);
end;

destructor TOsWalk.Destroy;
var
  I: Integer;
begin
  for I := 0 to FStack.Count - 1 do
    TObject(FStack[I]).Free;
  FStack.Free;
  FDirs.Free;
  FFiles.Free;
  inherited Destroy;
end;

procedure TOsWalk.Push(const APath: string);
var
  W: TWalkItem;
begin
  W := TWalkItem.Create;
  W.Top := APath;
  FStack.Add(W);
end;

{ a folder that is finished, with its lists }
procedure TOsWalk.PushTuple(const ATop: string; ADirs, AFiles: TStringList);
var
  W: TWalkItem;
begin
  W := TWalkItem.Create;
  W.IsTuple := True;
  W.Top := ATop;
  W.Dirs := ADirs;
  W.Files := AFiles;
  FStack.Add(W);
end;

function TOsWalk.Next(out DirPath: string; out Dirs, Files: TStringList)
  : Boolean;
var
  W: TWalkItem;
  Top, NewPath: string;
  DirL, NonDirs, WalkDirs: TStringList;
  Entries: TOsDirEntryArray;
  E: TOsDirEntry;
  IsDir, IsSymlink, WalkInto: Boolean;
  I: Integer;
begin
  if FPending then
  begin
    { the rest of the top-down step: traverse into sub-directories,
      reading Dirs after the caller has seen (and maybe edited) it }
    FPending := False;
    for I := FDirs.Count - 1 downto 0 do
    begin
      NewPath := PathLib.Join([FPendingTop, FDirs[I]]);
      { bpo-23605: islink() is used instead of caching
        entry.is_symlink() during the scandir loop because the caller
        can replace the directory entry during the yield above }
      if FFollowLinks or not PathIsLink(NewPath) then
        Push(NewPath);
    end;
  end;
  { the lists of the previous result go now }
  FreeAndNil(FDirs);
  FreeAndNil(FFiles);
  DirPath := '';
  Dirs := nil;
  Files := nil;
  { until something can be given back }
  while FStack.Count > 0 do
  begin
    W := TWalkItem(FStack[FStack.Count - 1]);
    FStack.Delete(FStack.Count - 1);
    if W.IsTuple then
    begin
      { all below it has been seen, so give it back now }
      DirPath := W.Top;
      FDirs := W.Dirs;
      FFiles := W.Files;
      W.Dirs := nil;
      W.Files := nil;
      W.Free;
      Dirs := FDirs;
      Files := FFiles;
      Exit(True);
    end;
    Top := W.Top;
    W.Free;
    try
      Entries := OsScandir(Top);
    except
      on Ex: EPyOSError do
      begin
        { the program can look at the error; the walk goes on }
        if Assigned(FOnError) then
          FOnError(Ex);
        Continue;
      end;
    end;
    DirL := TStringList.Create;
    NonDirs := TStringList.Create;
    WalkDirs := TStringList.Create;
    try
      for E in Entries do
      begin
        try
          IsDir := OsEntryIsDir(E);
        except
          on EPyOSError do
            { something that cannot be looked at counts as a file }
            IsDir := False;
        end;
        if IsDir then
          DirL.Add(E.Name)
        else
          NonDirs.Add(E.Name);
        if not FTopDown and IsDir then
        begin
          { Bottom-up: traverse into sub-directory, but exclude symlinks
            to directories if followlinks is False }
          if FFollowLinks then
            WalkInto := True
          else
          begin
            try
              IsSymlink := OsEntryIsSymlink(E);
            except
              on EPyOSError do
                IsSymlink := False;
            end;
            WalkInto := not IsSymlink;
          end;
          if WalkInto then
            WalkDirs.Add(E.Path);
        end;
      end;
      if FTopDown then
      begin
        { Yield before sub-directory traversal if going top down }
        DirPath := Top;
        FDirs := DirL;
        FFiles := NonDirs;
        DirL := nil;
        NonDirs := nil;
        FPending := True;
        FPendingTop := Top;
        Dirs := FDirs;
        Files := FFiles;
        Exit(True);
      end
      else
      begin
        { Yield after sub-directory traversal if going bottom up }
        { below all its folders, so it comes after them }
        PushTuple(Top, DirL, NonDirs);
        DirL := nil;
        NonDirs := nil;
        { Traverse into sub-directories }
        { from the end, so that the first one comes first }
        for I := WalkDirs.Count - 1 downto 0 do
          Push(WalkDirs[I]);
      end;
    finally
      DirL.Free;
      NonDirs.Free;
      WalkDirs.Free;
    end;
  end;
  Result := False;
end;

{ ---- access, chmod, utime, truncate, umask ---- }

function OsAccess(const Path: string; Mode: Integer): Boolean;
{$IFDEF WINDOWS}
var
  Attr: DWORD;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  Attr := GetFileAttributesW(PWideChar(WS(Path)));
  if Attr = $FFFFFFFF then
    Exit(False);
  { the read-only attribute only matters for files }
  Result := not (((Mode and W_OK) <> 0) and
    ((Attr and FILE_ATTRIBUTE_DIRECTORY) = 0) and
    ((Attr and FILE_ATTRIBUTE_READONLY) <> 0));
  {$ELSE}
  Result := fpAccess(PChar(Path), Mode) = 0;
  {$ENDIF}
end;

procedure OsChmod(const Path: string; Mode: Integer; FollowSymlinks: Boolean);
{$IFDEF WINDOWS}
var
  Attr: DWORD;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  { win32_lchmod / the follow path: only the read-only attribute }
  Attr := GetFileAttributesW(PWideChar(WS(Path)));
  if Attr = $FFFFFFFF then
    raise WinErr(Path);
  if (Mode and $80) <> 0 then   { S_IWRITE }
    Attr := Attr and not FILE_ATTRIBUTE_READONLY
  else
    Attr := Attr or FILE_ATTRIBUTE_READONLY;
  if not SetFileAttributesW(PWideChar(WS(Path)), Attr) then
    raise WinErr(Path);
  {$ELSE}
  if not FollowSymlinks then
    raise EPyNotImplementedError.Create(
      'chmod: follow_symlinks unavailable on this platform');
  if fpChmod(PChar(Path), Mode) <> 0 then
    raise PathErr(Path);
  {$ENDIF}
end;

{$IFDEF WINDOWS}
procedure SetTimes(const Path: string; const A, M: TFileTime);
var
  H: THandle;
begin
  H := CreateFileW(PWideChar(WS(Path)), FILE_WRITE_ATTRIBUTES, 0, nil,
    OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS_, 0);
  if H = INVALID_HANDLE_VALUE then
    raise WinErr(Path);
  try
    { the time of creation stays }
    if not SetFileTime(H, nil, @A, @M) then
      raise WinErrNoPath;
  finally
    CloseHandle(H);
  end;
end;

function NsToFileTime(Ns: Int64): TFileTime;
var
  Sec, Rem, T: Int64;
begin
  { the ns split with floor division, then _Py_time_t_to_FILE_TIME }
  Sec := Ns div 1000000000;
  Rem := Ns mod 1000000000;
  if Rem < 0 then
  begin
    Dec(Sec);
    Inc(Rem, 1000000000);
  end;
  { Windows counts steps of 100 ns from 1601 on }
  T := (Sec + 11644473600) * 10000000 + Rem div 100;
  Result.dwLowDateTime := DWORD(T and $FFFFFFFF);
  Result.dwHighDateTime := DWORD(T shr 32);
end;
{$ELSE}
type
  TTimespec2 = array[0..1] of record
    Sec: Int64;
    Nsec: Int64;
  end;

procedure DoUtimens(const Path: string; Times: Pointer);
begin
  { see the comment in os_utime_impl about not putting the filename in
    the error here }
  if libc_utimensat(AT_FDCWD, PChar(Path), Times, 0) <> 0 then
    raise FdErr;
end;
{$ENDIF}

procedure OsUtimeNs(const Path: string; ATimeNs, MTimeNs: Int64);
{$IFNDEF WINDOWS}
var
  T: TTimespec2;
{$ENDIF}

  procedure Split(Ns: Int64; out S, N: Int64);
  begin
    { floor division, as _PyTime_AsTimespec does }
    S := Ns div 1000000000;
    N := Ns mod 1000000000;
    if N < 0 then
    begin
      Dec(S);
      Inc(N, 1000000000);
    end;
  end;

begin
  {$IFDEF WINDOWS}
  SetTimes(Path, NsToFileTime(ATimeNs), NsToFileTime(MTimeNs));
  {$ELSE}
  Split(ATimeNs, T[0].Sec, T[0].Nsec);
  Split(MTimeNs, T[1].Sec, T[1].Nsec);
  DoUtimens(Path, @T);
  {$ENDIF}
end;

{ _PyTime_ObjectToTimespec with _PyTime_ROUND_FLOOR }
function SecsToNs(T: Double): Int64;
var
  IntPart, FloatPart: Double;
begin
  { whole seconds and the rest, also right below 0 }
  IntPart := Int(T);
  FloatPart := (T - IntPart) * 1e9;
  FloatPart := Floor(FloatPart);
  if FloatPart >= 1e9 then
  begin
    FloatPart := FloatPart - 1e9;
    IntPart := IntPart + 1.0;
  end
  else if FloatPart < 0 then
  begin
    FloatPart := FloatPart + 1e9;
    IntPart := IntPart - 1.0;
  end;
  Result := Trunc(IntPart) * 1000000000 + Trunc(FloatPart);
end;

procedure OsUtime(const Path: string; ATime, MTime: Double);
begin
  OsUtimeNs(Path, SecsToNs(ATime), SecsToNs(MTime));
end;

procedure OsUtimeNow(const Path: string);
{$IFDEF WINDOWS}
var
  Now_: TFileTime;
  St: TSystemTime;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  GetSystemTime(St);
  SystemTimeToFileTime(St, Now_);
  SetTimes(Path, Now_, Now_);
  {$ELSE}
  { without times the system takes its own clock }
  DoUtimens(Path, nil);
  {$ENDIF}
end;

procedure OsTruncate(const Path: string; Length: Int64);
{$IFDEF WINDOWS}
var
  Fd, Rc: Integer;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  Fd := crt_wopen(PWideChar(WS(Path)), O_WRONLY or O_BINARY or O_NOINHERIT,
    0);
  if Fd < 0 then
    raise CrtPathErr(Path);
  { as os_truncate_impl: _chsize_s returns a positive errno on failure,
    which its 'result < 0' test never sees, so a bad length passes }
  Rc := crt_chsize_s(Fd, Length);
  crt_close(Fd);
  if Rc < 0 then
  begin
    crt_errno^ := Rc;
    raise CrtPathErr(Path);
  end;
  {$ELSE}
  if libc_truncate(PChar(Path), Length) <> 0 then
    raise PathErr(Path);
  {$ENDIF}
end;

function OsUmask(Mask: Integer): Integer;
begin
  {$IFDEF WINDOWS}
  Result := crt_umask(Mask);
  {$ELSE}
  Result := fpUmask(Mask);
  {$ENDIF}
end;

{ ---- file descriptors ---- }

function OsOpen(const Path: string; Flags: Integer; Mode: Integer): Integer;
begin
  {$IFDEF WINDOWS}
  { child processes do not get it, as in Python }
  Result := crt_wopen(PWideChar(WS(Path)), Flags or O_NOINHERIT, Mode);
  if Result < 0 then
    raise CrtPathErr(Path);
  {$ELSE}
  repeat
    Result := fpOpen(PChar(Path), Flags or O_CLOEXEC, Mode);
  { a signal came in between, so try again }
  until (Result >= 0) or (fpgeterrno <> ESysEINTR);
  if Result < 0 then
    raise PathErr(Path);
  {$ENDIF}
end;

procedure OsClose(Fd: Integer);
begin
  {$IFDEF WINDOWS}
  if crt_close(Fd) <> 0 then
    raise CrtErr;
  {$ELSE}
  if fpClose(Fd) <> 0 then
    raise FdErr;
  {$ENDIF}
end;

procedure OsCloserange(FdLow, FdHigh: Integer);
var
  I: Integer;
begin
  { errors are ignored }
  for I := FdLow to FdHigh - 1 do
    {$IFDEF WINDOWS}
    crt_close(I);
    {$ELSE}
    fpClose(I);
    {$ENDIF}
end;

function OsRead(Fd: Integer; Count: Integer): TByteArray;
var
  N: SizeInt;
begin
  Result := nil;
  if Count < 0 then
  begin
    {$IFDEF WINDOWS}
    crt_errno^ := 22;
    raise PyOSError(22);
    {$ELSE}
    fpseterrno(ESysEINVAL);
    raise FdErr;
    {$ENDIF}
  end;
  { a zero count still calls read(), which checks the fd }
  { one more, so that there is an address also for a count of 0 }
  SetLength(Result, Count + 1);
  {$IFDEF WINDOWS}
  N := crt_read(Fd, @Result[0], Count);
  if N < 0 then
    raise CrtErr;
  {$ELSE}
  repeat
    N := fpRead(Fd, Result[0], Count);
  until (N >= 0) or (fpgeterrno <> ESysEINTR);
  if N < 0 then
    raise FdErr;
  {$ENDIF}
  { fewer bytes can come }
  SetLength(Result, N);
end;

function OsWrite(Fd: Integer; const Data: TByteArray): Integer;
var
  Dummy: Byte;
begin
  Dummy := 0;
  {$IFDEF WINDOWS}
  { an empty array has no address, so use another one }
  if Length(Data) = 0 then
    Result := crt_write(Fd, @Dummy, 0)
  else
    Result := crt_write(Fd, @Data[0], Length(Data));
  if Result < 0 then
    raise CrtErr;
  {$ELSE}
  repeat
    if Length(Data) = 0 then
      Result := fpWrite(Fd, Dummy, 0)
    else
      Result := fpWrite(Fd, Data[0], Length(Data));
  until (Result >= 0) or (fpgeterrno <> ESysEINTR);
  if Result < 0 then
    raise FdErr;
  {$ENDIF}
end;

function OsLseek(Fd: Integer; Offset: Int64; Whence: Integer): Int64;
begin
  {$IFDEF WINDOWS}
  Result := crt_lseeki64(Fd, Offset, Whence);
  if Result < 0 then
    raise CrtErr;
  {$ELSE}
  Result := fpLseek(Fd, Offset, Whence);
  if Result < 0 then
    raise FdErr;
  {$ENDIF}
end;

function OsDup(Fd: Integer): Integer;
begin
  {$IFDEF WINDOWS}
  Result := crt_dup(Fd);
  if Result < 0 then
    raise CrtErr;
  OsSetInheritable(Result, False);
  {$ELSE}
  { the copy is not for child processes }
  Result := fpFcntl(Fd, F_DUPFD_CLOEXEC, 0);
  if Result < 0 then
    raise FdErr;
  {$ENDIF}
end;

function OsDup2(Fd, Fd2: Integer; Inheritable: Boolean): Integer;
begin
  {$IFDEF WINDOWS}
  if crt_dup2(Fd, Fd2) < 0 then
    raise CrtErr;
  if not Inheritable then
    OsSetInheritable(Fd2, False);
  Result := Fd2;
  {$ELSE}
  if Inheritable then
    { the simple call makes it open for child processes }
    Result := fpDup2(Fd, Fd2)
  else
    Result := libc_dup3(Fd, Fd2, O_CLOEXEC);
  if Result < 0 then
    raise FdErr;
  {$ENDIF}
end;

procedure OsPipe(out ReadFd, WriteFd: Integer);
{$IFDEF WINDOWS}
var
  Sa: TSecurityAttributes;
  Rh, Wh: THandle;
{$ELSE}
var
  Fds: array[0..1] of Integer;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  FillChar(Sa, SizeOf(Sa), 0);
  Sa.nLength := SizeOf(Sa);
  Sa.bInheritHandle := False;
  if not CreatePipe(Rh, Wh, @Sa, 0) then
    raise WinErrNoPath;
  { from now on the C library owns the handles }
  ReadFd := crt_open_osfhandle(PtrInt(Rh), O_RDONLY);
  WriteFd := crt_open_osfhandle(PtrInt(Wh), O_WRONLY);
  { give back whatever was made }
  if (ReadFd < 0) or (WriteFd < 0) then
  begin
    if ReadFd >= 0 then
      crt_close(ReadFd)
    else
      CloseHandle(Rh);
    if WriteFd >= 0 then
      crt_close(WriteFd)
    else
      CloseHandle(Wh);
    raise CrtErr;
  end;
  {$ELSE}
  { both ends at once, not for child processes }
  if libc_pipe2(@Fds[0], O_CLOEXEC) <> 0 then
    raise FdErr;
  ReadFd := Fds[0];
  WriteFd := Fds[1];
  {$ENDIF}
end;

function OsIsatty(Fd: Integer): Boolean;
begin
  {$IFDEF WINDOWS}
  Result := crt_isatty(Fd) <> 0;
  {$ELSE}
  Result := libc_isatty(Fd) = 1;
  {$ENDIF}
end;

{ is_valid_fd of pylifecycle.c: whether the fd is open; on Linux and
  macOS fcntl(fd, F_GETFD), on Windows _get_osfhandle and GetFileType }
function OsIsValidFd(Fd: Integer): Boolean;
{$IFDEF WINDOWS}
var
  H: THandle;
{$ENDIF}
begin
  if Fd < 0 then
    Exit(False);
  {$IFDEF WINDOWS}
  H := THandle(crt_get_osfhandle(Fd));
  Result := (H <> INVALID_HANDLE_VALUE) and
    (GetFileType(H) <> FILE_TYPE_UNKNOWN);
  {$ELSE}
  Result := fpFcntl(Fd, F_GETFD) >= 0;
  {$ENDIF}
end;

procedure OsFsync(Fd: Integer);
begin
  {$IFDEF WINDOWS}
  if crt_commit(Fd) <> 0 then
    raise CrtErr;
  {$ELSE}
  if fpFsync(Fd) <> 0 then
    raise FdErr;
  {$ENDIF}
end;

procedure OsFtruncate(Fd: Integer; Length: Int64);
begin
  {$IFDEF WINDOWS}
  if crt_chsize_s(Fd, Length) <> 0 then
    raise CrtErr;
  {$ELSE}
  if fpFtruncate(Fd, Length) <> 0 then
    raise FdErr;
  {$ENDIF}
end;

function OsGetInheritable(Fd: Integer): Boolean;
{$IFDEF WINDOWS}
var
  H: THandle;
  Flags: DWORD;
{$ELSE}
var
  Flags: cint;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  H := THandle(crt_get_osfhandle(Fd));
  if H = INVALID_HANDLE_VALUE then
    raise PyOSError(9);
  if not GetHandleInformation(H, @Flags) then
    raise WinErrNoPath;
  Result := (Flags and HANDLE_FLAG_INHERIT_) <> 0;
  {$ELSE}
  Flags := fpFcntl(Fd, F_GETFD);
  if Flags < 0 then
    raise FdErr;
  { the bit says that it is closed there }
  Result := (Flags and FD_CLOEXEC) = 0;
  {$ENDIF}
end;

procedure OsSetInheritable(Fd: Integer; Inheritable: Boolean);
{$IFDEF WINDOWS}
var
  H: THandle;
  Flags: DWORD;
{$ELSE}
var
  Flags: cint;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  H := THandle(crt_get_osfhandle(Fd));
  if H = INVALID_HANDLE_VALUE then
    raise PyOSError(9);
  if Inheritable then
    Flags := HANDLE_FLAG_INHERIT_
  else
    Flags := 0;
  if not SetHandleInformation(H, HANDLE_FLAG_INHERIT_, Flags) then
    raise WinErrNoPath;
  {$ELSE}
  Flags := fpFcntl(Fd, F_GETFD);
  if Flags < 0 then
    raise FdErr;
  if Inheritable then
    Flags := Flags and not FD_CLOEXEC
  else
    { only this bit changes }
    Flags := Flags or FD_CLOEXEC;
  if fpFcntl(Fd, F_SETFD, Flags) < 0 then
    raise FdErr;
  {$ENDIF}
end;

{$IFDEF WINDOWS}
{ the state of the pipe behind the descriptor }
function PipeState(Fd: Integer; out H: THandle): DWORD;
begin
  H := THandle(crt_get_osfhandle(Fd));
  if H = INVALID_HANDLE_VALUE then
    raise PyErrors.PyOSError(9);
  if not GetNamedPipeHandleStateW(H, @Result, nil, nil, nil, nil, 0) then
    raise WinErrNoPath;
end;

function OsGetBlocking(Fd: Integer): Boolean;
var
  H: THandle;
begin
  Result := PipeState(Fd, H) and PIPE_NOWAIT = 0;
end;

procedure OsSetBlocking(Fd: Integer; Blocking: Boolean);
var
  H: THandle;
  Mode: DWORD;
begin
  Mode := PipeState(Fd, H) and not PIPE_NOWAIT;
  if not Blocking then
    Mode := Mode or PIPE_NOWAIT;
  if not SetNamedPipeHandleState(H, @Mode, nil, nil) then
    raise WinErrNoPath;
end;
{$ENDIF}

{$IFNDEF WINDOWS}
function OsPread(Fd: Integer; Count: Integer; Offset: Int64): TByteArray;
var
  N: SizeInt;
begin
  Result := nil;
  if Count < 0 then
  begin
    fpseterrno(ESysEINVAL);
    raise FdErr;
  end;
  SetLength(Result, Count + 1);
  repeat
    N := libc_pread(Fd, @Result[0], Count, Offset);
  until (N >= 0) or (fpgeterrno <> ESysEINTR);
  if N < 0 then
    raise FdErr;
  SetLength(Result, N);
end;

function OsPwrite(Fd: Integer; const Data: TByteArray; Offset: Int64)
  : Integer;
var
  Dummy: Byte;
begin
  Dummy := 0;
  repeat
    if Length(Data) = 0 then
      Result := libc_pwrite(Fd, @Dummy, 0, Offset)
    else
      Result := libc_pwrite(Fd, @Data[0], Length(Data), Offset);
  until (Result >= 0) or (fpgeterrno <> ESysEINTR);
  if Result < 0 then
    raise FdErr;
end;

function OsGetBlocking(Fd: Integer): Boolean;
var
  Flags: cint;
begin
  Flags := fpFcntl(Fd, F_GETFL);
  if Flags < 0 then
    raise FdErr;
  { the bit says that a call does not wait }
  Result := (Flags and O_NONBLOCK) = 0;
end;

procedure OsSetBlocking(Fd: Integer; Blocking: Boolean);
var
  Flags: cint;
begin
  Flags := fpFcntl(Fd, F_GETFL);
  if Flags < 0 then
    raise FdErr;
  if Blocking then
    Flags := Flags and not O_NONBLOCK
  else
    Flags := Flags or O_NONBLOCK;
  if fpFcntl(Fd, F_SETFL, Flags) < 0 then
    raise FdErr;
end;
{$ENDIF}

{ ---- processes ---- }

function OsGetpid: Integer;
begin
  {$IFDEF WINDOWS}
  Result := GetCurrentProcessId;
  {$ELSE}
  Result := fpGetpid;
  {$ENDIF}
end;

procedure OsKill(Pid, Sig: Integer);
{$IFDEF WINDOWS}
var
  H: THandle;
{$ENDIF}
begin
  {$IFDEF WINDOWS}
  { CTRL_C_EVENT (0) and CTRL_BREAK_EVENT (1) go to the console group;
    any other signal terminates the process with that exit code }
  if (Sig = 0) or (Sig = 1) then
  begin
    if not GenerateConsoleCtrlEvent(Sig, Pid) then
      raise WinErrNoPath;
    Exit;
  end;
  H := OpenProcess(PROCESS_ALL_ACCESS, False, Pid);
  if H = 0 then
    raise WinErrNoPath;
  try
    if not TerminateProcess(H, Sig) then
      raise WinErrNoPath;
  finally
    CloseHandle(H);
  end;
  {$ELSE}
  if fpKill(Pid, Sig) <> 0 then
    raise FdErr;
  {$ENDIF}
end;

function OsSystem(const Command: string): Integer;
begin
  {$IFDEF WINDOWS}
  Result := crt_wsystem(PWideChar(WS(Command)));
  {$ELSE}
  Result := libc_system(PChar(Command));
  {$ENDIF}
end;

{$IFDEF WINDOWS}
type
  { the texts, and the list of pointers to them that ends with nil }
  TWideList = record
    Texts: array of UnicodeString;
    P: array of PWideChar;
  end;

function WideList(const Items: array of string): TWideList;
var
  I: Integer;
begin
  Result := Default(TWideList);
  SetLength(Result.Texts, Length(Items));
  SetLength(Result.P, Length(Items) + 1);
  for I := 0 to High(Items) do
  begin
    Result.Texts[I] := WS(Items[I]);
    Result.P[I] := PWideChar(Result.Texts[I]);
  end;
end;

{ parse_envlist }
function WideEnv(const EnvKeys, EnvValues: array of string): TWideList;
var
  Items: array of string;
  I: Integer;
begin
  Items := nil;
  SetLength(Items, Length(EnvKeys));
  for I := 0 to High(EnvKeys) do
  begin
    if (EnvKeys[I] = '') or (Pos('=', EnvKeys[I], 2) > 0) then
      raise EPyValueError.Create('illegal environment variable name');
    Items[I] := EnvKeys[I] + '=' + EnvValues[I];
  end;
  Result := WideList(Items);
end;

function OsSpawnv(Mode: Integer; const Path: string;
  const Args: array of string): Int64;
var
  A: TWideList;
begin
  if Length(Args) = 0 then
    raise EPyValueError.Create('spawnv() arg 2 cannot be empty');
  if Args[0] = '' then
    raise EPyValueError.Create('spawnv() arg 2 first element cannot be empty');
  A := WideList(Args);
  if Mode = P_OVERLAY then
    { the value that the C library has for it }
    Mode := 2;
  Result := crt_wspawnv(Mode, PWideChar(WS(Path)), @A.P[0]);
  if Result = -1 then
    raise CrtErr;
end;

function OsSpawnve(Mode: Integer; const Path: string;
  const Args: array of string;
  const EnvKeys, EnvValues: array of string): Int64;
var
  A, E: TWideList;
begin
  if Length(Args) = 0 then
    raise EPyValueError.Create('spawnve() arg 2 cannot be empty');
  if Args[0] = '' then
    raise EPyValueError.Create('spawnv() arg 2 first element cannot be empty');
  A := WideList(Args);
  E := WideEnv(EnvKeys, EnvValues);
  if Mode = P_OVERLAY then
    { the value that the C library has for it }
    Mode := 2;
  Result := crt_wspawnve(Mode, PWideChar(WS(Path)), @A.P[0], @E.P[0]);
  if Result = -1 then
    raise CrtErr;
end;

procedure OsExecv(const Path: string; const Args: array of string);
var
  A: TWideList;
begin
  if Length(Args) = 0 then
    raise EPyValueError.Create('execv() arg 2 must not be empty');
  if Args[0] = '' then
    raise EPyValueError.Create('execv() arg 2 first element cannot be empty');
  A := WideList(Args);
  { comes back only after an error }
  crt_wexecv(PWideChar(WS(Path)), @A.P[0]);
  raise CrtErr;
end;

procedure OsExecve(const Path: string; const Args: array of string;
  const EnvKeys, EnvValues: array of string);
var
  A, E: TWideList;
begin
  if Length(Args) = 0 then
    raise EPyValueError.Create('execve: argv must not be empty');
  if Args[0] = '' then
    raise EPyValueError.Create(
      'execve: argv first element cannot be empty');
  A := WideList(Args);
  E := WideEnv(EnvKeys, EnvValues);
  crt_wexecve(PWideChar(WS(Path)), @A.P[0], @E.P[0]);
  raise CrtPathErr(Path);
end;

{ win32_getppid. CPython takes the number from PssQuerySnapshot; this is where
  that has it from, and it is there on older systems too }
function NtQueryInformationProcess(Process: THandle; InfoClass: LongInt;
  Info: Pointer; Size: ULONG; ReturnSize: PULONG): LongInt; stdcall;
  external 'ntdll.dll' name 'NtQueryInformationProcess';
function RtlNtStatusToDosError(Status: LongInt): ULONG; stdcall;
  external 'ntdll.dll' name 'RtlNtStatusToDosError';

function OsGetppid: Integer;
var
  { PROCESS_BASIC_INFORMATION: the last of its six fields is the parent }
  Info: array[0..5] of PtrUInt;
  Status: LongInt;
begin
  Info[5] := 0;
  { 0 is ProcessBasicInformation }
  Status := NtQueryInformationProcess(GetCurrentProcess, 0, @Info[0],
    SizeOf(Info), nil);
  if Status < 0 then
    raise PyErrors.PyWindowsError(RtlNtStatusToDosError(Status));
  Result := Integer(Info[5]);
end;

function OsWaitpid(Pid: Int64; Options: Integer; out Status: Integer): Int64;
var
  St: Integer;
begin
  St := 0;
  Result := crt_cwait(@St, Pid, Options);
  if Result = -1 then
    raise CrtErr;
  { shift the status left a byte so this is more like the POSIX
    waitpid }
  Status := Integer(LongWord(St) shl 8);
end;
{$ELSE}
function OsGetppid: Integer;
begin
  Result := fpGetppid;
end;

function OsGetuid: Integer;
begin
  Result := fpGetuid;
end;

function OsGeteuid: Integer;
begin
  Result := fpGeteuid;
end;

function OsGetgid: Integer;
begin
  Result := fpGetgid;
end;

function OsGetegid: Integer;
begin
  Result := fpGetegid;
end;

function OsGetgroups: TIntArray;
var
  N: Integer;
begin
  Result := nil;
  { first ask only how many there are }
  N := libc_getgroups(0, nil);
  if N < 0 then
    raise FdErr;
  SetLength(Result, N);
  if N > 0 then
  begin
    N := libc_getgroups(N, @Result[0]);
    if N < 0 then
      raise FdErr;
    SetLength(Result, N);
  end;
end;

type
  TOsForkHooks = array of TOsForkHook;

var
  GBeforeFork, GAfterInChild, GAfterInParent: TOsForkHooks;

procedure AddForkHook(var List: TOsForkHooks;
  Hook: TOsForkHook);
begin
  if Hook = nil then
    Exit;
  SetLength(List, Length(List) + 1);
  List[High(List)] := Hook;
end;

procedure OsRegisterAtFork(Before, AfterInChild, AfterInParent: TOsForkHook);
begin
  if (Before = nil) and (AfterInChild = nil) and (AfterInParent = nil) then
    { DOWNPORT: raise -> error code }
    raise EPyTypeError.Create('At least one argument is required.');
  AddForkHook(GBeforeFork, Before);
  AddForkHook(GAfterInChild, AfterInChild);
  AddForkHook(GAfterInParent, AfterInParent);
end;

procedure OsBeforeFork;
var
  I: Integer;
begin
  { the last one registered comes first }
  for I := High(GBeforeFork) downto 0 do
    GBeforeFork[I]();
end;

procedure OsAfterForkInChild;
var
  I: Integer;
begin
  for I := 0 to High(GAfterInChild) do
    GAfterInChild[I]();
end;

procedure OsAfterForkInParent;
var
  I: Integer;
begin
  for I := 0 to High(GAfterInParent) do
    GAfterInParent[I]();
end;

function OsFork: Integer;
var
  Code: Integer;
begin
  OsBeforeFork;
  Result := fpFork;
  Code := fpGetErrno;
  if Result = 0 then
    OsAfterForkInChild
  else
    OsAfterForkInParent;
  if Result < 0 then
    raise PyErrors.PyOSError(Code);
end;

procedure OsExecv(const Path: string; const Args: array of string);
var
  A: PPChar;
begin
  if Length(Args) = 0 then
    raise EPyValueError.Create('execv() arg 2 must not be empty');
  if Args[0] = '' then
    raise EPyValueError.Create('execv() arg 2 first element cannot be empty');
  A := CStrings(Args);
  try
    { comes back only after an error }
    fpExecv(PChar(Path), A);
  finally
    FreeCStrings(A);
  end;
  raise FdErr;
end;

function EnvStrings(const EnvKeys, EnvValues: array of string): PPChar;
var
  S: array of string;
  I: Integer;
begin
  S := nil;
  SetLength(S, Length(EnvKeys));
  for I := 0 to High(EnvKeys) do
  begin
    if (EnvKeys[I] = '') or (Pos('=', EnvKeys[I], 2) > 0) then
      raise EPyValueError.Create('illegal environment variable name');
    { the form that the system wants }
    S[I] := EnvKeys[I] + '=' + EnvValues[I];
  end;
  Result := CStrings(S);
end;

procedure OsExecve(const Path: string; const Args: array of string;
  const EnvKeys, EnvValues: array of string);
var
  A, E: PPChar;
begin
  if Length(Args) = 0 then
    raise EPyValueError.Create('execve: argv must not be empty');
  if Args[0] = '' then
    raise EPyValueError.Create(
      'execve: argv first element cannot be empty');
  A := CStrings(Args);
  E := EnvStrings(EnvKeys, EnvValues);
  try
    fpExecve(PChar(Path), A, E);
  finally
    FreeCStrings(A);
    FreeCStrings(E);
  end;
  raise PathErr(Path);
end;

function OsWaitpid(Pid, Options: Integer; out Status: Integer): Integer;
var
  St: cint;
begin
  St := 0;
  repeat
    { a signal came in between, so try again }
    Result := fpWaitPid(Pid, St, Options);
  until (Result >= 0) or (fpgeterrno <> ESysEINTR);
  if Result < 0 then
    raise FdErr;
  Status := St;
end;

function OsWait(out Status: Integer): Integer;
begin
  Result := OsWaitpid(-1, 0, Status);
end;

{ _spawnvef(mode, file, args, env, func) }
function SpawnImpl(Mode: Integer; const FileName: string;
  const Args: array of string; HasEnv, Search: Boolean;
  const EnvKeys, EnvValues: array of string): Int64;
var
  Pid, WPid, Sts: Integer;
begin
  if Length(Args) = 0 then
    raise EPyValueError.Create('spawnv() arg 2 cannot be empty');
  Pid := OsFork;
  if Pid = 0 then
  begin
    { Child }
    try
      if Search then
      begin
        if HasEnv then
          OsExecvpe(FileName, Args, EnvKeys, EnvValues)
        else
          OsExecvp(FileName, Args);
      end
      else if HasEnv then
        OsExecve(FileName, Args, EnvKeys, EnvValues)
      else
        OsExecv(FileName, Args);
    except
      { never go back into the code of the parent }
      libc_exit(127);
    end;
    libc_exit(127);
  end;
  { Parent }
  if Mode = P_NOWAIT then
    Exit(Pid);
  while True do
  begin
    WPid := OsWaitpid(Pid, 0, Sts);
    { only stopped, so it still runs }
    if WIFSTOPPED(Sts) then
      Continue;
    Exit(OsWaitstatusToExitcode(Sts));
  end;
  Result := WPid;
end;

function OsSpawnv(Mode: Integer; const Path: string;
  const Args: array of string): Int64;
begin
  Result := SpawnImpl(Mode, Path, Args, False, False, [], []);
end;

function OsSpawnve(Mode: Integer; const Path: string;
  const Args: array of string;
  const EnvKeys, EnvValues: array of string): Int64;
begin
  Result := SpawnImpl(Mode, Path, Args, True, False, EnvKeys, EnvValues);
end;

function OsSpawnvp(Mode: Integer; const FileName: string;
  const Args: array of string): Int64;
begin
  Result := SpawnImpl(Mode, FileName, Args, False, True, [], []);
end;

function OsUname: TOsUname;
var
  U: UtsName;
begin
  FillChar(U, SizeOf(U), 0);
  if fpUname(U) <> 0 then
    raise FdErr;
  { the texts end with a zero byte }
  Result.Sysname := StrPas(PChar(@U.Sysname[0]));
  Result.Nodename := StrPas(PChar(@U.Nodename[0]));
  Result.Release := StrPas(PChar(@U.Release[0]));
  Result.Version := StrPas(PChar(@U.Version[0]));
  Result.Machine := StrPas(PChar(@U.Machine[0]));
end;

procedure OsGetloadavg(out L1, L5, L15: Double);
var
  L: array[0..2] of Double;
begin
  if libc_getloadavg(@L[0], 3) <> 3 then
    raise EPyOSError.Create('Load averages are unobtainable');
  L1 := L[0];
  L5 := L[1];
  L15 := L[2];
end;

function WIFEXITED(Status: Integer): Boolean;
begin
  { the low bits hold the signal, 0 for none }
  Result := (Status and $7F) = 0;
end;

function WEXITSTATUS(Status: Integer): Integer;
begin
  Result := (Status shr 8) and $FF;
end;

function WIFSIGNALED(Status: Integer): Boolean;
var
  T: Integer;
begin
  T := Status and $7F;
  Result := (T <> 0) and (T <> $7F);
end;

function WTERMSIG(Status: Integer): Integer;
begin
  Result := Status and $7F;
end;

function WIFSTOPPED(Status: Integer): Boolean;
begin
  { this value stands for a process that was stopped }
  Result := (Status and $FF) = $7F;
end;

function WSTOPSIG(Status: Integer): Integer;
begin
  Result := WEXITSTATUS(Status);
end;
{$ENDIF}

{ os.waitstatus_to_exitcode }
const
  ENOENT_ = 2;
  ENOTDIR_ = 20;

{ _execvpe(file, args, env=None) }
procedure ExecvpeImpl(const FileName: string; const Args: array of string;
  HasEnv: Boolean; const EnvKeys, EnvValues: array of string);
var
  PathList: TStringArray;
  Dir, FullName: string;
  SavedErr: EPyOSError;
  E: EPyOSError;
begin
  { a name with a folder is not searched }
  if PathLib.DirName(FileName) <> '' then
  begin
    if HasEnv then
      OsExecve(FileName, Args, EnvKeys, EnvValues)
    else
      OsExecv(FileName, Args);
    Exit;
  end;
  SavedErr := nil;
  if HasEnv then
    PathList := OsGetExecPath(EnvKeys, EnvValues)
  else
    PathList := OsGetExecPath;
  try
    { try one folder after the other }
    for Dir in PathList do
    begin
      FullName := PathLib.Join([Dir, FileName]);
      try
        if HasEnv then
          OsExecve(FullName, Args, EnvKeys, EnvValues)
        else
          OsExecv(FullName, Args);
      except
        on Ex: EPyOSError do
        begin
          E := Ex;
          { not there is normal; keep the first other error }
          if (E.Errno <> ENOENT_) and (E.Errno <> ENOTDIR_) and
            (SavedErr = nil) then
          begin
            SavedErr := EPyOSError(AcquireExceptionObject);
          end;
        end;
      end;
    end;
  except
    SavedErr.Free;
    raise;
  end;
  if SavedErr <> nil then
    raise SavedErr;
  { the last error: ENOENT for the last directory }
  raise PyErrors.PyOSError(ENOENT_, R(FileName));
end;

procedure OsExecvp(const FileName: string; const Args: array of string);
begin
  ExecvpeImpl(FileName, Args, False, [], []);
end;

procedure OsExecvpe(const FileName: string; const Args: array of string;
  const EnvKeys, EnvValues: array of string);
begin
  ExecvpeImpl(FileName, Args, True, EnvKeys, EnvValues);
end;

function OsWaitstatusToExitcode(Status: Integer): Integer;
begin
  {$IFDEF WINDOWS}
  { the status is the exit code shifted left by 8 bits }
  Result := Integer(LongWord(Status) shr 8);
  {$ELSE}
  if WIFEXITED(Status) then
    Exit(WEXITSTATUS(Status));
  if WIFSIGNALED(Status) then
    { below 0 for a signal, as in Python }
    Exit(-WTERMSIG(Status));
  if WIFSTOPPED(Status) then
    raise EPyValueError.CreateFmt('process stopped by delivery of signal %d',
      [WSTOPSIG(Status)]);
  raise EPyValueError.CreateFmt('invalid wait status: %d', [Status]);
  {$ENDIF}
end;

procedure OsExit(Code: Integer);
begin
  {$IFDEF WINDOWS}
  ExitProcess(Code);
  {$ELSE}
  libc_exit(Code);
  {$ENDIF}
end;

function OsTimes: TOsTimes;
{$IFDEF WINDOWS}
var
  C, E, K, U: TFileTime;

  function Secs(const F: TFileTime): Double;
  begin
    { steps of 100 ns }
    Result := ((Int64(F.dwHighDateTime) shl 32) or F.dwLowDateTime) * 1e-7;
  end;

begin
  FillChar(Result, SizeOf(Result), 0);
  if not GetProcessTimes(GetCurrentProcess, C, E, K, U) then
    raise WinErrNoPath;
  Result.User := Secs(U);
  Result.System := Secs(K);
end;
{$ELSE}
type
  TTms = record
    Utime, Stime, CUtime, CStime: clong;
  end;
var
  T: TTms;
  Ticks: Double;
  C: clong;
begin
  FillChar(T, SizeOf(T), 0);
  C := libc_times(@T);
  if C = -1 then
    raise FdErr;
  { how many steps a second has }
  Ticks := libc_sysconf(SC_CLK_TCK);
  Result.User := T.Utime / Ticks;
  Result.System := T.Stime / Ticks;
  Result.ChildrenUser := T.CUtime / Ticks;
  Result.ChildrenSystem := T.CStime / Ticks;
  Result.Elapsed := C / Ticks;
end;
{$ENDIF}

function OsCpuCount: Integer;
begin
  {$IFDEF WINDOWS}
  { of all groups of processors }
  Result := W_GetActiveProcessorCount($FFFF);
  {$ELSE}
  Result := libc_sysconf(SC_NPROCESSORS_ONLN);
  if Result < 1 then
    Result := 0;
  {$ENDIF}
end;

function OsUrandom(Count: Integer): TByteArray;
{$IFNDEF WINDOWS}
var
  Fd, Got, N: Integer;
{$ENDIF}
begin
  Result := nil;
  if Count < 0 then
    raise EPyValueError.Create('negative argument not allowed');
  SetLength(Result, Count);
  if Count = 0 then
    Exit;
  {$IFDEF WINDOWS}
  if not RtlGenRandom(@Result[0], Count) then
    raise WinErrNoPath;
  {$ELSE}
  { the random numbers of the system }
  Fd := fpOpen('/dev/urandom', O_RDONLY or O_CLOEXEC);
  if Fd < 0 then
    raise PathErr('/dev/urandom');
  try
    Got := 0;
    while Got < Count do
    begin
      { fewer bytes can come at once }
      N := fpRead(Fd, Result[Got], Count - Got);
      if N < 0 then
      begin
        if fpgeterrno = ESysEINTR then
          Continue;
        raise FdErr;
      end;
      { this file never ends, so something is wrong }
      if N = 0 then
        raise PyOSError(ESysEIO);
      Inc(Got, N);
    end;
  finally
    fpClose(Fd);
  end;
  {$ENDIF}
end;

function OsStrerror(Code: Integer): string;
begin
  Result := PyStrError(Code);
end;

initialization
  {$IFDEF WINDOWS}
  SuppressIPH;
  {$ENDIF}
  OsEnviron := TOsEnviron.Create;

finalization
  FreeAndNil(OsEnviron);
end.
