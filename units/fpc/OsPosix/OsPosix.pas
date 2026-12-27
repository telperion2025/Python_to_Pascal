unit OsPosix;

{ OsPosix - the functions of Python's os module that only Unix has, and that
  the unit Os leaves out: the ones that start at an open directory (dir_fd),
  fwalk, and the thin layer over the C library.

  Translated from CPython 3.12.13 Lib/os.py (fwalk) and
  Modules/posixmodule.c (the rest). See NOTICE.md for attribution and the
  change summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  What is here:
    - with dir_fd: open, stat, access, chmod, chown, link, mkdir, mkfifo,
      mknod, readlink, rename, rmdir, symlink, unlink and utime. Their names
      end in At, and the first argument is the open directory, or AT_FDCWD
      for the current one.
    - with an open directory: listdir, scandir, and the methods of its
      entries (EntryStatAt, EntryIsDirAt, EntryIsFileAt, EntryIsSymlinkAt).
    - fwalk, as the class TFwalk.
    - files: chown, lchown, fchown, fchmod, fchdir, chroot, mkfifo, mknod,
      major, minor, makedev, statvfs, fstatvfs, the four functions of the
      extended attributes, lockf, posix_fallocate, posix_fadvise, fdatasync,
      sync, sendfile, splice, readv, writev, preadv, pwritev, pipe2,
      copy_file_range, getrandom, memfd_create, eventfd, eventfd_read and eventfd_write.
    - terminals: get_terminal_size, ttyname, ctermid, openpty, login_tty,
      forkpty, tcgetpgrp and tcsetpgrp.
    - processes: posix_spawn, posix_spawnp, the process groups and sessions, killpg, nice, getpriority,
      setpriority, the user and group ids, getgrouplist, initgroups,
      setgroups, getlogin, wait3, wait4, waitid, WCOREDUMP, WIFCONTINUED,
      pidfd_open, unshare, setns and abort.
    - the scheduler: the sched_* functions.
    - sysconf, confstr, pathconf and fpathconf, by name or by number.

  Adaptations:
    - Python has these functions on Unix only. The unit compiles on Windows,
      where it is empty.
    - A path is a string with the bytes of the name. Where Python takes an
      open file in place of the path, there is an overload with a number.
    - An entry from ScanDirFd keeps no reference to the directory, so its
      methods are functions that take the directory too. Nothing is cached.
    - fwalk is an iterator, as TOsWalk of Os is: Next gives the next step,
      and in top-down mode the caller may change Dirs before the next call.
    - A tuple or a structseq is a record. sched_param is its only field, the
      priority. None from confstr and waitid is False from the function.
    - chmod has no follow_symlinks=False, which Linux does not support, and
      Python raises NotImplementedError for it.
    - The keyword arguments of posix_spawn are the record TSpawnOptions,
      and the tuples of file_actions are made by SpawnOpen, SpawnClose and
      SpawnDup2.
    - The sets of functions that take a dir_fd and so on are lists of names.
    - The numbers of the constants are those of Linux. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

{$IFDEF UNIX}

uses
  SysUtils, Classes, PyTypes, PyErrors, Os;

const
  { the current directory, where an open directory is asked for }
  AT_FDCWD = -100;

  { exit codes from sysexits.h }
  EX_OK = 0;
  EX_USAGE = 64;
  EX_DATAERR = 65;
  EX_NOINPUT = 66;
  EX_NOUSER = 67;
  EX_NOHOST = 68;
  EX_UNAVAILABLE = 69;
  EX_SOFTWARE = 70;
  EX_OSERR = 71;
  EX_OSFILE = 72;
  EX_CANTCREAT = 73;
  EX_IOERR = 74;
  EX_TEMPFAIL = 75;
  EX_PROTOCOL = 76;
  EX_NOPERM = 77;
  EX_CONFIG = 78;

  { for lockf }
  F_ULOCK = 0;
  F_LOCK = 1;
  F_TLOCK = 2;
  F_TEST = 3;

  { more flags of open }
  O_ACCMODE = 3;
  O_DSYNC = $1000;
  O_ASYNC = $2000;
  O_NOATIME = $40000;
  O_PATH = $200000;
{$IFDEF CPUAARCH64}
  O_DIRECT = $10000;
  O_TMPFILE = $404000;
{$ELSE}
  O_DIRECT = $4000;
  O_TMPFILE = $410000;
{$ENDIF}

  { places in a file with holes }
  SEEK_DATA = 3;
  SEEK_HOLE = 4;

  { for posix_fadvise }
  POSIX_FADV_NORMAL = 0;
  POSIX_FADV_RANDOM = 1;
  POSIX_FADV_SEQUENTIAL = 2;
  POSIX_FADV_WILLNEED = 3;
  POSIX_FADV_DONTNEED = 4;
  POSIX_FADV_NOREUSE = 5;

  SPLICE_F_MOVE = 1;
  SPLICE_F_NONBLOCK = 2;
  SPLICE_F_MORE = 4;

  { the flags of a mounted file system, in f_flag of statvfs }
  ST_RDONLY = 1;
  ST_NOSUID = 2;
  ST_NODEV = 4;
  ST_NOEXEC = 8;
  ST_SYNCHRONOUS = 16;
  ST_MANDLOCK = 64;
  ST_WRITE = 128;
  ST_APPEND = 256;
  ST_NOATIME = 1024;
  ST_NODIRATIME = 2048;
  ST_RELATIME = 4096;

  { for setxattr }
  XATTR_CREATE = 1;
  XATTR_REPLACE = 2;
  XATTR_SIZE_MAX = 65536;

  EFD_SEMAPHORE = 1;
  EFD_NONBLOCK = $800;
  EFD_CLOEXEC = $80000;

  MFD_CLOEXEC = 1;
  MFD_ALLOW_SEALING = 2;
  MFD_HUGETLB = 4;
  { the sizes of the pages that MFD_HUGETLB asks for }
  MFD_HUGE_SHIFT = 26;
  MFD_HUGE_MASK = 63;
  MFD_HUGE_64KB = 16 shl MFD_HUGE_SHIFT;
  MFD_HUGE_512KB = 19 shl MFD_HUGE_SHIFT;
  MFD_HUGE_1MB = 20 shl MFD_HUGE_SHIFT;
  MFD_HUGE_2MB = 21 shl MFD_HUGE_SHIFT;
  MFD_HUGE_8MB = 23 shl MFD_HUGE_SHIFT;
  MFD_HUGE_16MB = 24 shl MFD_HUGE_SHIFT;
  MFD_HUGE_32MB = 25 shl MFD_HUGE_SHIFT;
  MFD_HUGE_256MB = 28 shl MFD_HUGE_SHIFT;
  MFD_HUGE_512MB = 29 shl MFD_HUGE_SHIFT;
  MFD_HUGE_1GB = 30 shl MFD_HUGE_SHIFT;
  MFD_HUGE_2GB = LongWord(31) shl MFD_HUGE_SHIFT;
  MFD_HUGE_16GB = LongWord(34) shl MFD_HUGE_SHIFT;

  { for getrandom }
  GRND_NONBLOCK = 1;
  GRND_RANDOM = 2;

  { the kinds of a file action of posix_spawn }
  POSIX_SPAWN_OPEN = 0;
  POSIX_SPAWN_CLOSE = 1;
  POSIX_SPAWN_DUP2 = 2;

  { for libraries that are loaded while the program runs }
  RTLD_LOCAL = 0;
  RTLD_LAZY = 1;
  RTLD_NOW = 2;
  RTLD_NOLOAD = 4;
  RTLD_DEEPBIND = 8;
  RTLD_GLOBAL = $100;
  RTLD_NODELETE = $1000;

  NGROUPS_MAX = 65536;
  TMP_MAX = 238328;

  { os.supports_dir_fd and its kin }
  SUPPORTS_DIR_FD: array[0..14] of string = ('access', 'chmod', 'chown',
    'link', 'mkdir', 'mkfifo', 'mknod', 'open', 'readlink', 'rename',
    'rmdir', 'stat', 'symlink', 'unlink', 'utime');
  SUPPORTS_EFFECTIVE_IDS: array[0..0] of string = ('access');
  SUPPORTS_FD: array[0..10] of string = ('chdir', 'chmod', 'chown',
    'execve', 'listdir', 'pathconf', 'scandir', 'stat', 'statvfs',
    'truncate', 'utime');
  SUPPORTS_FOLLOW_SYMLINKS: array[0..4] of string = ('access', 'chown',
    'link', 'stat', 'utime');

  { for getpriority and setpriority }
  PRIO_PROCESS = 0;
  PRIO_PGRP = 1;
  PRIO_USER = 2;

  SCHED_OTHER = 0;
  SCHED_FIFO = 1;
  SCHED_RR = 2;
  SCHED_BATCH = 3;
  SCHED_IDLE = 5;
  SCHED_RESET_ON_FORK = $40000000;

  { for waitid: what to wait for, }
  P_ALL = 0;
  P_PID = 1;
  P_PGID = 2;
  P_PIDFD = 3;
  { the options, }
  WSTOPPED = 2;
  WEXITED = 4;
  WCONTINUED = 8;
  WNOWAIT = $1000000;
  { and what has happened }
  CLD_EXITED = 1;
  CLD_KILLED = 2;
  CLD_DUMPED = 3;
  CLD_TRAPPED = 4;
  CLD_STOPPED = 5;
  CLD_CONTINUED = 6;

  { for unshare and setns }
  CLONE_VM = $100;
  CLONE_FS = $200;
  CLONE_FILES = $400;
  CLONE_SIGHAND = $800;
  CLONE_THREAD = $10000;
  CLONE_NEWNS = $20000;
  CLONE_SYSVSEM = $40000;
  CLONE_NEWUTS = $4000000;
  CLONE_NEWIPC = $8000000;
  CLONE_NEWUSER = $10000000;
  CLONE_NEWPID = $20000000;
  CLONE_NEWNET = $40000000;

const
  { None for an offset }
  cNoOffset = Low(Int64);

type
  { a tuple in the file_actions of posix_spawn }
  TSpawnFileAction = record
    Kind: Integer;
    Fd, NewFd: Integer;
    Path: string;
    Flags, Mode: Integer;
  end;

  { the keyword arguments of posix_spawn }
  TSpawnOptions = record
    FileActions: array of TSpawnFileAction;
    HasSetPGroup: Boolean;
    SetPGroup: Integer;
    ResetIds, SetSid: Boolean;
    HasSetSigMask, HasSetSigDef: Boolean;
    SetSigMask, SetSigDef: TIntArray;
    { scheduler=(policy, sched_param(priority)); the policy may be None }
    HasScheduler, HasSchedPolicy: Boolean;
    SchedPolicy, SchedPriority: Integer;
  end;

type
  { os.terminal_size }
  TTerminalSize = record
    Columns, Lines: Integer;
    function Repr: string;
  end;

  { os.statvfs_result }
  TStatVfsResult = record
    f_bsize, f_frsize: QWord;
    f_blocks, f_bfree, f_bavail: QWord;
    f_files, f_ffree, f_favail: QWord;
    f_flag, f_namemax, f_fsid: QWord;
    function Repr: string;
  end;

  { resource.struct_rusage; the names are the ones of Python }
  TRusage = record
    ru_utime, ru_stime: Double;
    ru_maxrss, ru_ixrss, ru_idrss, ru_isrss, ru_minflt, ru_majflt, ru_nswap,
    ru_inblock, ru_oublock, ru_msgsnd, ru_msgrcv, ru_nsignals, ru_nvcsw,
    ru_nivcsw: Int64;
  end;

  { posix.waitid_result }
  TWaitIdResult = record
    si_pid, si_uid, si_signo, si_status, si_code: Int64;
    function Repr: string;
  end;

  { one name of sysconf, confstr or pathconf }
  TConfName = record
    Name: string;
    Value: Integer;
  end;

  { the directories that fwalk still has to do }
  TFwalkAction = (faWalk, faYield, faClose);

  TFwalkItem = class
  public
    Action: TFwalkAction;
    { faWalk }
    IsRoot: Boolean;
    DirFd: Integer;
    TopPath, TopName: string;
    HasEntry: Boolean;
    { faYield; for faClose only the number is used }
    Dirs, NonDirs: TStringList;
    TopFd: Integer;
    destructor Destroy; override;
  end;

  { Directory tree generator, like TOsWalk, that gives the open directory
    too. It is safe against changes of the links while it runs, when
    FollowSymlinks is False. DirFd is open until the next call of Next; use
    Os.OsDup to keep it longer. }
  TFwalk = class
  private
    FStack: TList;
    FTopDown, FFollow: Boolean;
    FOnError: TOsWalkError;
    FDirs, FNonDirs: TStringList;
    FPending: Boolean;
    FPendingFd: Integer;
    FPendingPath: string;
    procedure PushWalk(IsRoot: Boolean; DirFd: Integer; const TopPath,
      TopName: string; HasEntry: Boolean);
    function Pop: TFwalkItem;
    procedure PushChildren;
    { one item of kind faWalk; True when there is something to give back }
    function Step(Item: TFwalkItem; out ResPath: string; out ResFd: Integer):
      Boolean;
  public
    constructor Create(const Top: string = '.'; TopDown: Boolean = True;
      OnError: TOsWalkError = nil; FollowSymlinks: Boolean = False;
      DirFd: Integer = AT_FDCWD);
    destructor Destroy; override;
    { the next (dirpath, dirnames, filenames, dirfd); False when done. The
      lists belong to the walk. }
    function Next(out DirPath: string; out Dirs, Files: TStringList;
      out DirFd: Integer): Boolean;
  end;

{ ---- paths that start at an open directory ---- }

{ The new descriptor is not inherited by other programs }
function OpenAt(DirFd: Integer; const Path: string; Flags: Integer;
  Mode: Integer = &777): Integer;
function StatAt(DirFd: Integer; const Path: string;
  FollowSymlinks: Boolean = True): TOsStatResult;
{ EffectiveIds asks for the effective user, not for the real one }
function AccessAt(DirFd: Integer; const Path: string; Mode: Integer;
  EffectiveIds: Boolean = False; FollowSymlinks: Boolean = True): Boolean;
procedure ChmodAt(DirFd: Integer; const Path: string; Mode: Integer);
procedure ChownAt(DirFd: Integer; const Path: string; Uid, Gid: Int64;
  FollowSymlinks: Boolean = True);
procedure LinkAt(SrcDirFd: Integer; const Src: string; DstDirFd: Integer;
  const Dst: string; FollowSymlinks: Boolean = True);
procedure MkdirAt(DirFd: Integer; const Path: string; Mode: Integer = &777);
procedure MkfifoAt(DirFd: Integer; const Path: string;
  Mode: Integer = &666);
procedure MknodAt(DirFd: Integer; const Path: string; Mode: Integer = &600;
  Device: QWord = 0);
function ReadlinkAt(DirFd: Integer; const Path: string): string;
procedure RenameAt(SrcDirFd: Integer; const Src: string;
  DstDirFd: Integer; const Dst: string);
procedure RmdirAt(DirFd: Integer; const Path: string);
{ Src is the text of the link, and Dst its name in the directory }
procedure SymlinkAt(const Src: string; DirFd: Integer; const Dst: string);
procedure UnlinkAt(DirFd: Integer; const Path: string);
{ utime: with the time of now, or with the two times in nanoseconds }
procedure UtimeNowAt(DirFd: Integer; const Path: string;
  FollowSymlinks: Boolean = True);
procedure UtimeNsAt(DirFd: Integer; const Path: string;
  ATimeNs, MTimeNs: Int64; FollowSymlinks: Boolean = True);

{ ---- the files of an open directory ---- }

function ListdirFd(Fd: Integer): TStringArray;
{ The path of an entry is its name only }
function ScandirFd(Fd: Integer): TOsDirEntryArray;
function EntryStatAt(DirFd: Integer; const E: TOsDirEntry;
  FollowSymlinks: Boolean = True): TOsStatResult;
function EntryIsDirAt(DirFd: Integer; const E: TOsDirEntry;
  FollowSymlinks: Boolean = True): Boolean;
function EntryIsFileAt(DirFd: Integer; const E: TOsDirEntry;
  FollowSymlinks: Boolean = True): Boolean;
function EntryIsSymlinkAt(DirFd: Integer; const E: TOsDirEntry): Boolean;

{ ---- files ---- }

{ -1 for Uid or Gid leaves that one as it is }
procedure Chown(const Path: string; Uid, Gid: Int64;
  FollowSymlinks: Boolean = True);
procedure LChown(const Path: string; Uid, Gid: Int64);
procedure FChown(Fd: Integer; Uid, Gid: Int64);
procedure FChmod(Fd: Integer; Mode: Integer);
procedure FChdir(Fd: Integer);
procedure Chroot(const Path: string);
procedure Mkfifo(const Path: string; Mode: Integer = &666);
procedure Mknod(const Path: string; Mode: Integer = &600;
  Device: QWord = 0);
{ the two parts of a device number }
function Major(Device: QWord): Int64;
function Minor(Device: QWord): Int64;
function MakeDev(AMajor, AMinor: Int64): QWord;

function StatVfs(const Path: string): TStatVfsResult;
function FStatVfs(Fd: Integer): TStatVfsResult;

function GetXattr(const Path, Attribute: string;
  FollowSymlinks: Boolean = True): TByteArray; overload;
function GetXattr(Fd: Integer; const Attribute: string): TByteArray;
  overload;
procedure SetXattr(const Path, Attribute: string; const Value: TByteArray;
  Flags: Integer = 0; FollowSymlinks: Boolean = True); overload;
procedure SetXattr(Fd: Integer; const Attribute: string;
  const Value: TByteArray; Flags: Integer = 0); overload;
function ListXattr(const Path: string = '.';
  FollowSymlinks: Boolean = True): TStringArray; overload;
function ListXattr(Fd: Integer): TStringArray; overload;
procedure RemoveXattr(const Path, Attribute: string;
  FollowSymlinks: Boolean = True); overload;
procedure RemoveXattr(Fd: Integer; const Attribute: string); overload;

{ Command is one of F_LOCK, F_TLOCK, F_ULOCK and F_TEST }
procedure Lockf(Fd, Command: Integer; Length: Int64);
procedure PosixFallocate(Fd: Integer; Offset, Length: Int64);
procedure PosixFadvise(Fd: Integer; Offset, Length: Int64; Advice: Integer);
procedure FDataSync(Fd: Integer);
procedure Sync;
{ copy from one descriptor to another inside the system; the number of bytes
  that were sent. Without an offset, reading goes on where InFd stands. }
function SendFile(OutFd, InFd: Integer; Offset: Int64; Count: SizeUInt):
  Int64; overload;
function SendFile(OutFd, InFd: Integer; Count: SizeUInt): Int64; overload;
{ one of the two must be a pipe; an offset of -1 is None }
function Splice(Src, Dst: Integer; Count: SizeUInt; OffsetSrc: Int64 = -1;
  OffsetDst: Int64 = -1; Flags: LongWord = 0): Int64;
{ read into the buffers one after the other, as long as they are }
function ReadV(Fd: Integer; const Buffers: array of TByteArray): Int64;
function WriteV(Fd: Integer; const Buffers: array of TByteArray): Int64;
function PReadV(Fd: Integer; const Buffers: array of TByteArray;
  Offset: Int64): Int64;
function PWriteV(Fd: Integer; const Buffers: array of TByteArray;
  Offset: Int64): Int64;
procedure Pipe2(out ReadFd, WriteFd: Integer; Flags: Integer);
{ an offset of cNoOffset is None: go on where the file stands }
function CopyFileRange(Src, Dst: Integer; Count: Int64;
  OffsetSrc: Int64 = cNoOffset; OffsetDst: Int64 = cNoOffset): Int64;
{ at most Size bytes }
function GetRandom(Size: Int64; Flags: LongWord = 0): TByteArray;
{ a file that has no name in any directory }
function MemfdCreate(const Name: string; Flags: LongWord = MFD_CLOEXEC):
  Integer;
function EventFd(InitVal: LongWord; Flags: Integer = EFD_CLOEXEC): Integer;
function EventFdRead(Fd: Integer): QWord;
procedure EventFdWrite(Fd: Integer; Value: QWord);

{ ---- terminals ---- }

function GetTerminalSize(Fd: Integer = 1): TTerminalSize;
function TtyName(Fd: Integer): string;
{ the name of the terminal that controls the process }
function CTermId: string;
procedure OpenPty(out MasterFd, SlaveFd: Integer);
{ make the terminal the standard streams of a new session }
procedure LoginTty(Fd: Integer);
{ a child with a new terminal; 0 in the child }
function ForkPty(out MasterFd: Integer): Integer;
function TcGetPgrp(Fd: Integer): Integer;
procedure TcSetPgrp(Fd, PGid: Integer);

{ ---- processes ---- }

{ the tuples in file_actions }
function SpawnOpen(Fd: Integer; const Path: string;
  Flags, Mode: Integer): TSpawnFileAction;
function SpawnClose(Fd: Integer): TSpawnFileAction;
function SpawnDup2(Fd, NewFd: Integer): TSpawnFileAction;
{ no file actions, and nothing changed }
function SpawnOptions: TSpawnOptions;
{ start a program; gives the number of the process }
function PosixSpawn(const Path: string; const Args: array of string;
  const EnvKeys, EnvValues: array of string;
  const Options: TSpawnOptions): Integer; overload;
function PosixSpawn(const Path: string; const Args: array of string;
  const EnvKeys, EnvValues: array of string): Integer; overload;
{ the same, but the program is looked for in PATH }
function PosixSpawnP(const Path: string; const Args: array of string;
  const EnvKeys, EnvValues: array of string;
  const Options: TSpawnOptions): Integer; overload;
function PosixSpawnP(const Path: string; const Args: array of string;
  const EnvKeys, EnvValues: array of string): Integer; overload;
function GetPGid(Pid: Integer): Integer;
function GetPGrp: Integer;
procedure SetPGid(Pid, PGrp: Integer);
procedure SetPGrp;
function GetSid(Pid: Integer): Integer;
procedure SetSid;
procedure KillPg(PGid, Sig: Integer);
{ add to the niceness; gives the new one }
function Nice(Increment: Integer): Integer;
function GetPriority(Which, Who: Integer): Integer;
procedure SetPriority(Which, Who, Priority: Integer);
procedure SetUid(Uid: Int64);
procedure SetGid(Gid: Int64);
procedure SetEUid(Uid: Int64);
procedure SetEGid(Gid: Int64);
procedure SetReUid(RUid, EUid: Int64);
procedure SetReGid(RGid, EGid: Int64);
procedure SetResUid(RUid, EUid, SUid: Int64);
procedure SetResGid(RGid, EGid, SGid: Int64);
procedure GetResUid(out RUid, EUid, SUid: Int64);
procedure GetResGid(out RGid, EGid, SGid: Int64);
procedure SetGroups(const Groups: array of Int64);
procedure InitGroups(const UserName: string; Gid: Int64);
function GetGroupList(const User: string; Group: Int64): TInt64Array;
function GetLogin: string;
{ the number of the child, or 0 with WNOHANG when none is ready }
function Wait3(Options: Integer; out Status: Integer; out Usage: TRusage):
  Integer;
function Wait4(Pid, Options: Integer; out Status: Integer;
  out Usage: TRusage): Integer;
{ False for None: with WNOHANG, no child is ready }
function WaitId(IdType, Id, Options: Integer; out Info: TWaitIdResult):
  Boolean;
function WCOREDUMP(Status: Integer): Boolean;
function WIFCONTINUED(Status: Integer): Boolean;
function PidFdOpen(Pid: Integer; Flags: LongWord = 0): Integer;
procedure Unshare(Flags: Integer);
procedure SetNs(Fd: Integer; NsType: Integer = 0);
{ end the process at once with SIGABRT }
procedure Abort;

{ ---- the scheduler ---- }

function SchedGetPriorityMin(Policy: Integer): Integer;
function SchedGetPriorityMax(Policy: Integer): Integer;
function SchedGetScheduler(Pid: Integer): Integer;
procedure SchedSetScheduler(Pid, Policy, Priority: Integer);
function SchedGetParam(Pid: Integer): Integer;
procedure SchedSetParam(Pid, Priority: Integer);
function SchedRrGetInterval(Pid: Integer): Double;
procedure SchedYield;
{ the processors that a process may use, in order }
function SchedGetAffinity(Pid: Integer): TIntArray;
procedure SchedSetAffinity(Pid: Integer; const Mask: array of Integer);

{ ---- the limits of the system ---- }

function Sysconf(const Name: string): Int64; overload;
function Sysconf(Name: Integer): Int64; overload;
{ False for None: the name has no value }
function Confstr(const Name: string; out Value: string): Boolean; overload;
function Confstr(Name: Integer; out Value: string): Boolean; overload;
function Pathconf(const Path, Name: string): Int64; overload;
function Pathconf(const Path: string; Name: Integer): Int64; overload;
function FPathconf(Fd: Integer; const Name: string): Int64; overload;
function FPathconf(Fd, Name: Integer): Int64; overload;

{$I os_posix_tables.inc}

{$ENDIF}

implementation

{$IFDEF UNIX}

uses
  UnixType, StringX, OsPath;

{ ---- the C library ---- }

type
  TTimeSpec2 = array[0..1] of record
    Sec: time_t;
    NSec: clong;
  end;

  TTimeVal2 = record
    Sec: time_t;
    USec: clong;
  end;

  { struct dirent64 }
  PDirent64 = ^TDirent64;
  TDirent64 = packed record
    Ino: QWord;
    Off: Int64;
    RecLen: Word;
    Kind: Byte;
    Name: array[0..255] of AnsiChar;
  end;

  { struct statvfs64 }
  TStatVfs64 = record
    BSize, FrSize: culong;
    Blocks, BFree, BAvail, Files, FFree, FAvail: QWord;
    FsId: culong;
    {$IFNDEF CPU64}
    Unused: cint;
    {$ENDIF}
    Flag, NameMax: culong;
    Spare: array[0..5] of cint;
  end;

  { struct rusage }
  TCRusage = record
    UTime, STime: TTimeVal2;
    Rest: array[0..13] of clong;
  end;

  { siginfo_t, as waitid fills it }
  TSigInfo = record
    Signo, Errno, Code: cint;
    {$IFDEF CPU64}
    Pad: cint;
    {$ENDIF}
    Pid: cint;
    Uid: cuint;
    Status: cint;
    Rest: array[0..127] of Byte;
  end;

  TIoVec = record
    Base: Pointer;
    Len: size_t;
  end;
  TIoVecArray = array of TIoVec;

  { struct winsize }
  TWinSize = record
    Row, Col, XPixel, YPixel: Word;
  end;

const
  AT_SYMLINK_NOFOLLOW = $100;
  { the same number for two functions }
  AT_REMOVEDIR = $200;
  AT_EACCESS = $200;
  AT_SYMLINK_FOLLOW = $400;
  UTIME_NOW = (1 shl 30) - 1;
  XATTR_LIST_MAX = 65536;
  TIOCSCTTY = $540E;
  TIOCGWINSZ = $5413;
  C_EINTR = 4;
  C_EINVAL = 22;
  C_ERANGE = 34;
  { the kinds of an entry }
  DT_UNKNOWN = 0;
  DT_DIR = 4;
  DT_REG = 8;
  DT_LNK = 10;
{$IFDEF CPUAARCH64}
  NR_GETRANDOM = 278;
  NR_COPY_FILE_RANGE = 285;
  NR_MKNODAT = 33;
  NR_MEMFD_CREATE = 279;
{$ELSE}
  {$IFDEF CPUI386}
  NR_GETRANDOM = 355;
  NR_COPY_FILE_RANGE = 377;
  NR_MKNODAT = 297;
  NR_MEMFD_CREATE = 356;
  {$ELSE}
  NR_GETRANDOM = 318;
  NR_COPY_FILE_RANGE = 326;
  NR_MKNODAT = 259;
  NR_MEMFD_CREATE = 319;
  {$ENDIF}
{$ENDIF}
  NR_PIDFD_OPEN = 434;

function c_errno: PInteger; cdecl;
  external 'c' name '__errno_location';
{ for the calls that older C libraries have no function for }
function c_syscall(Nr, A, B, C, D: clong): clong; cdecl; varargs;
  external 'c' name 'syscall';
function c_openat(DirFd: cint; Path: PChar; Flags: cint; Mode: cint): cint;
  cdecl; external 'c' name 'openat64';
function c_close(Fd: cint): cint; cdecl; external 'c' name 'close';
function c_faccessat(DirFd: cint; Path: PChar; Mode, Flags: cint): cint;
  cdecl; external 'c' name 'faccessat';
function c_fchmodat(DirFd: cint; Path: PChar; Mode, Flags: cint): cint;
  cdecl; external 'c' name 'fchmodat';
function c_fchownat(DirFd: cint; Path: PChar; Uid, Gid: cuint;
  Flags: cint): cint; cdecl; external 'c' name 'fchownat';
function c_linkat(SrcFd: cint; Src: PChar; DstFd: cint; Dst: PChar;
  Flags: cint): cint; cdecl; external 'c' name 'linkat';
function c_mkdirat(DirFd: cint; Path: PChar; Mode: cint): cint; cdecl;
  external 'c' name 'mkdirat';
function c_mkfifoat(DirFd: cint; Path: PChar; Mode: cint): cint; cdecl;
  external 'c' name 'mkfifoat';
function c_readlinkat(DirFd: cint; Path, Buf: PChar; Size: size_t): ssize_t;
  cdecl; external 'c' name 'readlinkat';
function c_renameat(SrcFd: cint; Src: PChar; DstFd: cint; Dst: PChar): cint;
  cdecl; external 'c' name 'renameat';
function c_symlinkat(Src: PChar; DirFd: cint; Dst: PChar): cint; cdecl;
  external 'c' name 'symlinkat';
function c_unlinkat(DirFd: cint; Path: PChar; Flags: cint): cint; cdecl;
  external 'c' name 'unlinkat';
function c_utimensat(DirFd: cint; Path: PChar; Times: Pointer;
  Flags: cint): cint; cdecl; external 'c' name 'utimensat';
function c_fdopendir(Fd: cint): Pointer; cdecl;
  external 'c' name 'fdopendir';
function c_readdir(Dir: Pointer): PDirent64; cdecl;
  external 'c' name 'readdir64';
procedure c_rewinddir(Dir: Pointer); cdecl; external 'c' name 'rewinddir';
function c_closedir(Dir: Pointer): cint; cdecl;
  external 'c' name 'closedir';
function c_fchmod(Fd, Mode: cint): cint; cdecl; external 'c' name 'fchmod';
function c_fchown(Fd: cint; Uid, Gid: cuint): cint; cdecl;
  external 'c' name 'fchown';
function c_fchdir(Fd: cint): cint; cdecl; external 'c' name 'fchdir';
function c_chroot(Path: PChar): cint; cdecl; external 'c' name 'chroot';
function c_statvfs(Path: PChar; out Buf: TStatVfs64): cint; cdecl;
  external 'c' name 'statvfs64';
function c_fstatvfs(Fd: cint; out Buf: TStatVfs64): cint; cdecl;
  external 'c' name 'fstatvfs64';
function c_getxattr(Path, Name: PChar; Value: Pointer; Size: size_t):
  ssize_t; cdecl; external 'c' name 'getxattr';
function c_lgetxattr(Path, Name: PChar; Value: Pointer; Size: size_t):
  ssize_t; cdecl; external 'c' name 'lgetxattr';
function c_fgetxattr(Fd: cint; Name: PChar; Value: Pointer; Size: size_t):
  ssize_t; cdecl; external 'c' name 'fgetxattr';
function c_setxattr(Path, Name: PChar; Value: Pointer; Size: size_t;
  Flags: cint): cint; cdecl; external 'c' name 'setxattr';
function c_lsetxattr(Path, Name: PChar; Value: Pointer; Size: size_t;
  Flags: cint): cint; cdecl; external 'c' name 'lsetxattr';
function c_fsetxattr(Fd: cint; Name: PChar; Value: Pointer; Size: size_t;
  Flags: cint): cint; cdecl; external 'c' name 'fsetxattr';
function c_listxattr(Path, List: PChar; Size: size_t): ssize_t; cdecl;
  external 'c' name 'listxattr';
function c_llistxattr(Path, List: PChar; Size: size_t): ssize_t; cdecl;
  external 'c' name 'llistxattr';
function c_flistxattr(Fd: cint; List: PChar; Size: size_t): ssize_t; cdecl;
  external 'c' name 'flistxattr';
function c_removexattr(Path, Name: PChar): cint; cdecl;
  external 'c' name 'removexattr';
function c_lremovexattr(Path, Name: PChar): cint; cdecl;
  external 'c' name 'lremovexattr';
function c_fremovexattr(Fd: cint; Name: PChar): cint; cdecl;
  external 'c' name 'fremovexattr';
function c_lockf(Fd, Cmd: cint; Len: Int64): cint; cdecl;
  external 'c' name 'lockf64';
function c_posix_fallocate(Fd: cint; Offset, Len: Int64): cint; cdecl;
  external 'c' name 'posix_fallocate64';
function c_posix_fadvise(Fd: cint; Offset, Len: Int64; Advice: cint): cint;
  cdecl; external 'c' name 'posix_fadvise64';
function c_fdatasync(Fd: cint): cint; cdecl; external 'c' name 'fdatasync';
procedure c_sync; cdecl; external 'c' name 'sync';
function c_sendfile(OutFd, InFd: cint; Offset: PInt64; Count: size_t):
  ssize_t; cdecl; external 'c' name 'sendfile64';
function c_splice(InFd: cint; InOff: PInt64; OutFd: cint; OutOff: PInt64;
  Len: size_t; Flags: cuint): ssize_t; cdecl; external 'c' name 'splice';
function c_readv(Fd: cint; Iov: Pointer; Count: cint): ssize_t; cdecl;
  external 'c' name 'readv';
function c_writev(Fd: cint; Iov: Pointer; Count: cint): ssize_t; cdecl;
  external 'c' name 'writev';
function c_preadv(Fd: cint; Iov: Pointer; Count: cint; Offset: Int64):
  ssize_t; cdecl; external 'c' name 'preadv64';
function c_pwritev(Fd: cint; Iov: Pointer; Count: cint; Offset: Int64):
  ssize_t; cdecl; external 'c' name 'pwritev64';
function c_pipe2(Fds: PInteger; Flags: cint): cint; cdecl;
  external 'c' name 'pipe2';
function c_eventfd(InitVal: cuint; Flags: cint): cint; cdecl;
  external 'c' name 'eventfd';
function c_eventfd_read(Fd: cint; out Value: QWord): cint; cdecl;
  external 'c' name 'eventfd_read';
function c_eventfd_write(Fd: cint; Value: QWord): cint; cdecl;
  external 'c' name 'eventfd_write';
function c_ioctl(Fd: cint; Request: culong; Arg: Pointer): cint; cdecl;
  external 'c' name 'ioctl';
function c_ttyname_r(Fd: cint; Buf: PChar; Size: size_t): cint; cdecl;
  external 'c' name 'ttyname_r';
function c_ctermid(Buf: PChar): PChar; cdecl; external 'c' name 'ctermid';
function c_posix_openpt(Flags: cint): cint; cdecl;
  external 'c' name 'posix_openpt';
function c_grantpt(Fd: cint): cint; cdecl; external 'c' name 'grantpt';
function c_unlockpt(Fd: cint): cint; cdecl; external 'c' name 'unlockpt';
function c_ptsname_r(Fd: cint; Buf: PChar; Size: size_t): cint; cdecl;
  external 'c' name 'ptsname_r';
function c_dup2(Fd, Fd2: cint): cint; cdecl; external 'c' name 'dup2';
function c_tcgetpgrp(Fd: cint): cint; cdecl; external 'c' name 'tcgetpgrp';
function c_tcsetpgrp(Fd, PGid: cint): cint; cdecl;
  external 'c' name 'tcsetpgrp';
function c_getpgid(Pid: cint): cint; cdecl; external 'c' name 'getpgid';
function c_getpgrp: cint; cdecl; external 'c' name 'getpgrp';
function c_setpgid(Pid, PGid: cint): cint; cdecl;
  external 'c' name 'setpgid';
function c_getsid(Pid: cint): cint; cdecl; external 'c' name 'getsid';
function c_setsid: cint; cdecl; external 'c' name 'setsid';
function c_killpg(PGid, Sig: cint): cint; cdecl; external 'c' name 'killpg';
function c_nice(Inc: cint): cint; cdecl; external 'c' name 'nice';
function c_getpriority(Which, Who: cint): cint; cdecl;
  external 'c' name 'getpriority';
function c_setpriority(Which, Who, Prio: cint): cint; cdecl;
  external 'c' name 'setpriority';
function c_setuid(Id: cuint): cint; cdecl; external 'c' name 'setuid';
function c_setgid(Id: cuint): cint; cdecl; external 'c' name 'setgid';
function c_seteuid(Id: cuint): cint; cdecl; external 'c' name 'seteuid';
function c_setegid(Id: cuint): cint; cdecl; external 'c' name 'setegid';
function c_setreuid(R, E: cuint): cint; cdecl; external 'c' name 'setreuid';
function c_setregid(R, E: cuint): cint; cdecl; external 'c' name 'setregid';
function c_setresuid(R, E, S: cuint): cint; cdecl;
  external 'c' name 'setresuid';
function c_setresgid(R, E, S: cuint): cint; cdecl;
  external 'c' name 'setresgid';
function c_getresuid(out R, E, S: cuint): cint; cdecl;
  external 'c' name 'getresuid';
function c_getresgid(out R, E, S: cuint): cint; cdecl;
  external 'c' name 'getresgid';
function c_setgroups(Count: size_t; List: Pointer): cint; cdecl;
  external 'c' name 'setgroups';
function c_initgroups(User: PChar; Gid: cuint): cint; cdecl;
  external 'c' name 'initgroups';
function c_getgrouplist(User: PChar; Gid: cuint; List: Pointer;
  var Count: cint): cint; cdecl; external 'c' name 'getgrouplist';
function c_getlogin: PChar; cdecl; external 'c' name 'getlogin';
function c_wait4(Pid: cint; out Status: cint; Options: cint;
  out Usage: TCRusage): cint; cdecl; external 'c' name 'wait4';
function c_waitid(IdType: cint; Id: cuint; var Info: TSigInfo;
  Options: cint): cint; cdecl; external 'c' name 'waitid';
function c_unshare(Flags: cint): cint; cdecl; external 'c' name 'unshare';
function c_setns(Fd, NsType: cint): cint; cdecl; external 'c' name 'setns';
procedure c_abort; cdecl; external 'c' name 'abort';
function c_sched_get_priority_min(Policy: cint): cint; cdecl;
  external 'c' name 'sched_get_priority_min';
function c_sched_get_priority_max(Policy: cint): cint; cdecl;
  external 'c' name 'sched_get_priority_max';
function c_sched_getscheduler(Pid: cint): cint; cdecl;
  external 'c' name 'sched_getscheduler';
function c_sched_setscheduler(Pid, Policy: cint; var Param: cint): cint;
  cdecl; external 'c' name 'sched_setscheduler';
function c_sched_getparam(Pid: cint; out Param: cint): cint; cdecl;
  external 'c' name 'sched_getparam';
function c_sched_setparam(Pid: cint; var Param: cint): cint; cdecl;
  external 'c' name 'sched_setparam';
function c_sched_rr_get_interval(Pid: cint; out T: TTimeSpec2): cint;
  cdecl; external 'c' name 'sched_rr_get_interval';
function c_sched_yield: cint; cdecl; external 'c' name 'sched_yield';
function c_sched_getaffinity(Pid: cint; Size: size_t; Mask: Pointer): cint;
  cdecl; external 'c' name 'sched_getaffinity';
function c_sched_setaffinity(Pid: cint; Size: size_t; Mask: Pointer): cint;
  cdecl; external 'c' name 'sched_setaffinity';
function c_posix_spawn(out Pid: cint; Path: PChar; Actions, Attr: Pointer;
  Argv, Envp: PPChar): cint; cdecl; external 'c' name 'posix_spawn';
function c_posix_spawnp(out Pid: cint; Path: PChar; Actions, Attr: Pointer;
  Argv, Envp: PPChar): cint; cdecl; external 'c' name 'posix_spawnp';
function c_actions_init(Actions: Pointer): cint; cdecl;
  external 'c' name 'posix_spawn_file_actions_init';
function c_actions_destroy(Actions: Pointer): cint; cdecl;
  external 'c' name 'posix_spawn_file_actions_destroy';
function c_actions_addopen(Actions: Pointer; Fd: cint; Path: PChar;
  Flags: cint; Mode: cuint): cint; cdecl;
  external 'c' name 'posix_spawn_file_actions_addopen';
function c_actions_addclose(Actions: Pointer; Fd: cint): cint; cdecl;
  external 'c' name 'posix_spawn_file_actions_addclose';
function c_actions_adddup2(Actions: Pointer; Fd, NewFd: cint): cint; cdecl;
  external 'c' name 'posix_spawn_file_actions_adddup2';
function c_attr_init(Attr: Pointer): cint; cdecl;
  external 'c' name 'posix_spawnattr_init';
function c_attr_destroy(Attr: Pointer): cint; cdecl;
  external 'c' name 'posix_spawnattr_destroy';
function c_attr_setflags(Attr: Pointer; Flags: csshort): cint; cdecl;
  external 'c' name 'posix_spawnattr_setflags';
function c_attr_setpgroup(Attr: Pointer; PGroup: cint): cint; cdecl;
  external 'c' name 'posix_spawnattr_setpgroup';
function c_attr_setsigmask(Attr, SigSet: Pointer): cint; cdecl;
  external 'c' name 'posix_spawnattr_setsigmask';
function c_attr_setsigdefault(Attr, SigSet: Pointer): cint; cdecl;
  external 'c' name 'posix_spawnattr_setsigdefault';
function c_attr_setschedpolicy(Attr: Pointer; Policy: cint): cint; cdecl;
  external 'c' name 'posix_spawnattr_setschedpolicy';
function c_attr_setschedparam(Attr: Pointer; var Param: cint): cint; cdecl;
  external 'c' name 'posix_spawnattr_setschedparam';
function c_sigemptyset(SigSet: Pointer): cint; cdecl;
  external 'c' name 'sigemptyset';
function c_sigaddset(SigSet: Pointer; Sig: cint): cint; cdecl;
  external 'c' name 'sigaddset';
function c_sysconf(Name: cint): clong; cdecl; external 'c' name 'sysconf';
function c_confstr(Name: cint; Buf: PChar; Size: size_t): size_t; cdecl;
  external 'c' name 'confstr';
function c_pathconf(Path: PChar; Name: cint): clong; cdecl;
  external 'c' name 'pathconf';
function c_fpathconf(Fd, Name: cint): clong; cdecl;
  external 'c' name 'fpathconf';

{ ---- errors ---- }

{ posix_error(): the text of errno only }
function PosixError: EPyOSError;
begin
  Result := PyErrors.PyOSError(c_errno^);
end;

{ path_error() and path_error2(): the paths too }
function PathError(const Path: string): EPyOSError; overload;
begin
  Result := PyErrors.PyOSError(c_errno^, StringX.PythonReprStr(Path));
end;

{ for an open file in place of the path }
function PathError(Fd: Integer): EPyOSError; overload;
begin
  Result := PyErrors.PyOSError(c_errno^, IntToStr(Fd));
end;

function PathError2(const Src, Dst: string): EPyOSError;
begin
  Result := PyErrors.PyOSError(c_errno^, StringX.PythonReprStr(Src),
    StringX.PythonReprStr(Dst));
end;

{ C would stop at the zero byte and use another file }
procedure CheckPath(const Path: string; const Func: string = '';
  const Arg: string = 'path');
begin
  if Pos(#0, Path) > 0 then
  begin
    { DOWNPORT: raise -> error code }
    if Func = '' then
      raise EPyValueError.Create('embedded null byte');
    raise EPyValueError.Create(Func + ': embedded null character in ' + Arg);
  end;
end;

{ -1 when a call failed for another reason than a signal }
procedure CheckPosix(Rc: Int64);
begin
  if Rc < 0 then
    { DOWNPORT: raise -> error code }
    raise PosixError;
end;

function Interrupted(Rc: Int64): Boolean;
begin
  Result := (Rc < 0) and (c_errno^ = C_EINTR);
end;

{ _Py_Uid_Converter and _Py_Gid_Converter: -1 stands for "no change". For
  a number that is too large Python says "less than minimum" as well. }
function IdOf(Id: Int64; const What: string): cuint;
begin
  if (Id < -1) or (Id > High(cuint)) then
    { DOWNPORT: raise -> error code }
    raise EPyOverflowError.Create(What + ' is less than minimum');
  if Id = -1 then
    Result := High(cuint)
  else
    Result := cuint(Id);
end;

{ _PyLong_FromUid: the largest number is shown as -1 }
function IdToInt(Id: cuint): Int64;
begin
  if Id = High(cuint) then
    Result := -1
  else
    Result := Id;
end;

{ ---- paths that start at an open directory ---- }

function OpenAt(DirFd: Integer; const Path: string; Flags, Mode: Integer):
  Integer;
begin
  CheckPath(Path, 'open');
  repeat
    Result := c_openat(DirFd, PChar(Path), Flags or Os.O_CLOEXEC, Mode);
  until not Interrupted(Result);
  if Result < 0 then
    { DOWNPORT: raise -> error code }
    raise PathError(Path);
end;

function StatAt(DirFd: Integer; const Path: string;
  FollowSymlinks: Boolean): TOsStatResult;
var
  Fd: cint;
  Flags: Integer;
begin
  CheckPath(Path, 'stat');
  { a descriptor that only names the file; it needs no right to read, and it
    works with every version of the C library }
  Flags := O_PATH or Os.O_CLOEXEC;
  if not FollowSymlinks then
    Flags := Flags or Os.O_NOFOLLOW;
  Fd := c_openat(DirFd, PChar(Path), Flags, 0);
  if Fd < 0 then
    { DOWNPORT: raise -> error code }
    raise PathError(Path);
  try
    Result := Os.OsFstat(Fd);
  finally
    c_close(Fd);
  end;
end;

function AccessAt(DirFd: Integer; const Path: string; Mode: Integer;
  EffectiveIds, FollowSymlinks: Boolean): Boolean;
var
  Flags: cint;
begin
  CheckPath(Path, 'access');
  Flags := 0;
  if EffectiveIds then
    Flags := Flags or AT_EACCESS;
  if not FollowSymlinks then
    Flags := Flags or AT_SYMLINK_NOFOLLOW;
  Result := c_faccessat(DirFd, PChar(Path), Mode, Flags) = 0;
end;

procedure ChmodAt(DirFd: Integer; const Path: string; Mode: Integer);
begin
  CheckPath(Path, 'chmod');
  if c_fchmodat(DirFd, PChar(Path), Mode, 0) <> 0 then
    { DOWNPORT: raise -> error code }
    raise PathError(Path);
end;

procedure ChownAt(DirFd: Integer; const Path: string; Uid, Gid: Int64;
  FollowSymlinks: Boolean);
var
  Flags: cint;
begin
  CheckPath(Path, 'chown');
  Flags := 0;
  if not FollowSymlinks then
    Flags := AT_SYMLINK_NOFOLLOW;
  if c_fchownat(DirFd, PChar(Path), IdOf(Uid, 'uid'), IdOf(Gid, 'gid'),
    Flags) <> 0 then
    { DOWNPORT: raise -> error code }
    raise PathError(Path);
end;

procedure LinkAt(SrcDirFd: Integer; const Src: string; DstDirFd: Integer;
  const Dst: string; FollowSymlinks: Boolean);
var
  Flags: cint;
begin
  CheckPath(Src, 'link', 'src');
  CheckPath(Dst, 'link', 'dst');
  { with no directory at all Python calls link(), which on Linux does not
    follow the link }
  Flags := 0;
  if FollowSymlinks and ((SrcDirFd <> AT_FDCWD) or
    (DstDirFd <> AT_FDCWD)) then
    Flags := AT_SYMLINK_FOLLOW;
  if c_linkat(SrcDirFd, PChar(Src), DstDirFd, PChar(Dst), Flags) <> 0 then
    { DOWNPORT: raise -> error code }
    raise PathError2(Src, Dst);
end;

procedure MkdirAt(DirFd: Integer; const Path: string; Mode: Integer);
begin
  CheckPath(Path, 'mkdir');
  if c_mkdirat(DirFd, PChar(Path), Mode) <> 0 then
    { DOWNPORT: raise -> error code }
    raise PathError(Path);
end;

procedure MkfifoAt(DirFd: Integer; const Path: string; Mode: Integer);
var
  Rc: cint;
begin
  CheckPath(Path, 'mkfifo');
  repeat
    Rc := c_mkfifoat(DirFd, PChar(Path), Mode);
  until not Interrupted(Rc);
  { the message of Python has no path here }
  CheckPosix(Rc);
end;

procedure MknodAt(DirFd: Integer; const Path: string; Mode: Integer;
  Device: QWord);
var
  Rc: clong;
begin
  CheckPath(Path, 'mknod');
  repeat
    Rc := c_syscall(NR_MKNODAT, DirFd, clong(PtrInt(PChar(Path))), Mode,
      clong(Device));
  until not Interrupted(Rc);
  CheckPosix(Rc);
end;

function ReadlinkAt(DirFd: Integer; const Path: string): string;
const
  { MAXPATHLEN }
  MaxPathLen = 4096;
var
  N: ssize_t;
begin
  CheckPath(Path, 'readlink');
  Result := '';
  SetLength(Result, MaxPathLen);
  N := c_readlinkat(DirFd, PChar(Path), PChar(Result), MaxPathLen);
  if N < 0 then
    { DOWNPORT: raise -> error code }
    raise PathError(Path);
  SetLength(Result, N);
end;

procedure RenameAt(SrcDirFd: Integer; const Src: string;
  DstDirFd: Integer; const Dst: string);
begin
  CheckPath(Src, 'rename', 'src');
  CheckPath(Dst, 'rename', 'dst');
  if c_renameat(SrcDirFd, PChar(Src), DstDirFd, PChar(Dst)) <> 0 then
    { DOWNPORT: raise -> error code }
    raise PathError2(Src, Dst);
end;

procedure RmdirAt(DirFd: Integer; const Path: string);
begin
  CheckPath(Path, 'rmdir');
  if c_unlinkat(DirFd, PChar(Path), AT_REMOVEDIR) <> 0 then
    { DOWNPORT: raise -> error code }
    raise PathError(Path);
end;

procedure SymlinkAt(const Src: string; DirFd: Integer; const Dst: string);
begin
  CheckPath(Src, 'symlink', 'src');
  CheckPath(Dst, 'symlink', 'dst');
  if c_symlinkat(PChar(Src), DirFd, PChar(Dst)) <> 0 then
    { DOWNPORT: raise -> error code }
    raise PathError2(Src, Dst);
end;

procedure UnlinkAt(DirFd: Integer; const Path: string);
begin
  CheckPath(Path, 'unlink');
  if c_unlinkat(DirFd, PChar(Path), 0) <> 0 then
    { DOWNPORT: raise -> error code }
    raise PathError(Path);
end;

procedure DoUtime(DirFd: Integer; const Path: string;
  const T: TTimeSpec2; FollowSymlinks: Boolean);
var
  Flags: cint;
begin
  CheckPath(Path, 'utime');
  Flags := 0;
  if not FollowSymlinks then
    Flags := AT_SYMLINK_NOFOLLOW;
  { the message of Python has no path here }
  CheckPosix(c_utimensat(DirFd, PChar(Path), @T, Flags));
end;

procedure UtimeNowAt(DirFd: Integer; const Path: string;
  FollowSymlinks: Boolean);
var
  T: TTimeSpec2;
begin
  T[0].Sec := 0;
  T[0].NSec := UTIME_NOW;
  T[1] := T[0];
  DoUtime(DirFd, Path, T, FollowSymlinks);
end;

procedure UtimeNsAt(DirFd: Integer; const Path: string;
  ATimeNs, MTimeNs: Int64; FollowSymlinks: Boolean);
const
  Billion = 1000000000;
var
  T: TTimeSpec2;

  { divmod(Ns, 10**9), so that the rest is never below 0 }
  procedure Split(Ns: Int64; I: Integer);
  var
    Q, M: Int64;
  begin
    Q := Ns div Billion;
    M := Ns mod Billion;
    if M < 0 then
    begin
      Inc(M, Billion);
      Dec(Q);
    end;
    T[I].Sec := Q;
    T[I].NSec := M;
  end;

begin
  Split(ATimeNs, 0);
  Split(MTimeNs, 1);
  DoUtime(DirFd, Path, T, FollowSymlinks);
end;

{ ---- the files of an open directory ---- }

function ScandirFd(Fd: Integer): TOsDirEntryArray;
var
  Copy: cint;
  Dir: Pointer;
  Ent: PDirent64;
  Name: string;
  N: Integer;
begin
  Result := nil;
  N := 0;
  { closedir closes the descriptor, so it gets one of its own }
  Copy := Os.OsDup(Fd);
  Dir := c_fdopendir(Copy);
  if Dir = nil then
  begin
    N := c_errno^;
    c_close(Copy);
    c_errno^ := N;
    { DOWNPORT: raise -> error code }
    raise PathError(Fd);
  end;
  try
    repeat
      { to tell an error from the end of the list }
      c_errno^ := 0;
      Ent := c_readdir(Dir);
      if Ent = nil then
      begin
        if c_errno^ <> 0 then
          { DOWNPORT: raise -> error code }
          raise PathError(Fd);
        Break;
      end;
      Name := StrPas(PChar(@Ent^.Name[0]));
      if (Name = '.') or (Name = '..') then
        Continue;
      { more room in big steps }
      if N = Length(Result) then
        SetLength(Result, N * 2 + 8);
      Result[N].Name := Name;
      Result[N].Path := Name;
      Result[N].Ino := Ent^.Ino;
      Result[N].DType := Ent^.Kind;
      Inc(N);
    until False;
  finally
    { the position belongs to both descriptors; the next reader starts at
      the beginning }
    c_rewinddir(Dir);
    c_closedir(Dir);
  end;
  SetLength(Result, N);
end;

function ListdirFd(Fd: Integer): TStringArray;
var
  Entries: TOsDirEntryArray;
  I: Integer;
begin
  Entries := ScandirFd(Fd);
  Result := nil;
  SetLength(Result, Length(Entries));
  for I := 0 to High(Entries) do
    Result[I] := Entries[I].Name;
end;

function EntryStatAt(DirFd: Integer; const E: TOsDirEntry;
  FollowSymlinks: Boolean): TOsStatResult;
begin
  Result := StatAt(DirFd, E.Name, FollowSymlinks);
end;

{ DirEntry_test_mode: the kind from the directory where that is enough }
function EntryTestMode(DirFd: Integer; const E: TOsDirEntry;
  Follow: Boolean; ModeBits: Integer): Boolean;
begin
  if (E.DType = DT_UNKNOWN) or (Follow and (E.DType = DT_LNK)) then
  begin
    try
      Result := (EntryStatAt(DirFd, E, Follow).st_mode and $F000) =
        ModeBits;
    except
      { the file is gone, or the link points to nothing }
      on EPyFileNotFoundError do
        Result := False;
    end;
  end
  else if ModeBits = $4000 then
    Result := E.DType = DT_DIR
  else if ModeBits = $8000 then
    Result := E.DType = DT_REG
  else
    Result := E.DType = DT_LNK;
end;

function EntryIsDirAt(DirFd: Integer; const E: TOsDirEntry;
  FollowSymlinks: Boolean): Boolean;
begin
  Result := EntryTestMode(DirFd, E, FollowSymlinks, $4000);
end;

function EntryIsFileAt(DirFd: Integer; const E: TOsDirEntry;
  FollowSymlinks: Boolean): Boolean;
begin
  Result := EntryTestMode(DirFd, E, FollowSymlinks, $8000);
end;

function EntryIsSymlinkAt(DirFd: Integer; const E: TOsDirEntry): Boolean;
begin
  Result := EntryTestMode(DirFd, E, False, $A000);
end;

{ ---- fwalk ---- }

destructor TFwalkItem.Destroy;
begin
  Dirs.Free;
  NonDirs.Free;
  inherited Destroy;
end;

constructor TFwalk.Create(const Top: string; TopDown: Boolean;
  OnError: TOsWalkError; FollowSymlinks: Boolean; DirFd: Integer);
begin
  inherited Create;
  { the last one added is the next one }
  FStack := TList.Create;
  FTopDown := TopDown;
  FOnError := OnError;
  FFollow := FollowSymlinks;
  PushWalk(True, DirFd, Top, Top, False);
end;

destructor TFwalk.Destroy;
var
  Item: TFwalkItem;
begin
  { close any file descriptors still on the stack }
  while FStack.Count > 0 do
  begin
    Item := Pop;
    if Item.Action = faClose then
      c_close(Item.TopFd);
    Item.Free;
  end;
  FStack.Free;
  FDirs.Free;
  FNonDirs.Free;
  inherited Destroy;
end;

procedure TFwalk.PushWalk(IsRoot: Boolean; DirFd: Integer; const TopPath,
  TopName: string; HasEntry: Boolean);
var
  Item: TFwalkItem;
begin
  Item := TFwalkItem.Create;
  Item.Action := faWalk;
  Item.IsRoot := IsRoot;
  Item.DirFd := DirFd;
  Item.TopPath := TopPath;
  Item.TopName := TopName;
  Item.HasEntry := HasEntry;
  FStack.Add(Item);
end;

function TFwalk.Pop: TFwalkItem;
begin
  Result := TFwalkItem(FStack[FStack.Count - 1]);
  FStack.Delete(FStack.Count - 1);
end;

{ the rest of the top-down step, after the caller has seen the lists and has
  maybe changed them }
procedure TFwalk.PushChildren;
var
  I: Integer;
  Base: string;
begin
  { add a trailing slash }
  Base := OsPath.PosixPathLib.Join([FPendingPath, '']);
  for I := FDirs.Count - 1 downto 0 do
    PushWalk(False, FPendingFd, Base + FDirs[I], FDirs[I], False);
end;

function TFwalk.Step(Item: TFwalkItem; out ResPath: string;
  out ResFd: Integer): Boolean;
var
  OrigSt, TopSt: TOsStatResult;
  TopFd: Integer;
  CloseItem, YieldItem: TFwalkItem;
  Entries: TOsDirEntryArray;
  E: TOsDirEntry;
  Dirs, NonDirs: TStringList;
  Base: string;
  I: Integer;
begin
  Result := False;
  ResPath := '';
  ResFd := -1;
  OrigSt := Default(TOsStatResult);
  try
    { to guard against symlink races, the usual lstat, open, fstat }
    if not FFollow then
      OrigSt := StatAt(Item.DirFd, Item.TopName, False);
    TopFd := OpenAt(Item.DirFd, Item.TopName, Os.O_RDONLY or
      Os.O_NONBLOCK);
  except
    on Err: EPyOSError do
    begin
      { the top directory must be there }
      if Item.IsRoot then
        raise;
      if Assigned(FOnError) then
        FOnError(Err);
      Exit;
    end;
  end;
  { closed when all below it is done }
  CloseItem := TFwalkItem.Create;
  CloseItem.Action := faClose;
  CloseItem.TopFd := TopFd;
  FStack.Add(CloseItem);
  if not FFollow then
  begin
    if Item.IsRoot and ((OrigSt.st_mode and $F000) <> $4000) then
      Exit;
    TopSt := Os.OsFstat(TopFd);
    if (OrigSt.st_ino <> TopSt.st_ino) or
      (OrigSt.st_dev <> TopSt.st_dev) then
      Exit;
  end;
  Entries := ScandirFd(TopFd);
  Dirs := TStringList.Create;
  NonDirs := TStringList.Create;
  try
    for E in Entries do
    begin
      try
        if EntryIsDirAt(TopFd, E) then
          Dirs.Add(E.Name)
        else
          NonDirs.Add(E.Name);
      except
        on EPyOSError do
        begin
          { add dangling symlinks, ignore disappeared files }
          try
            if EntryIsSymlinkAt(TopFd, E) then
              NonDirs.Add(E.Name);
          except
            on EPyOSError do
              Continue;
          end;
        end;
      end;
    end;
    if FTopDown then
    begin
      { given back now; its directories follow at the next call }
      ResPath := Item.TopPath;
      ResFd := TopFd;
      FDirs := Dirs;
      FNonDirs := NonDirs;
      Dirs := nil;
      NonDirs := nil;
      FPending := True;
      FPendingFd := TopFd;
      FPendingPath := Item.TopPath;
      Exit(True);
    end;
    { given back after all its directories }
    YieldItem := TFwalkItem.Create;
    YieldItem.Action := faYield;
    YieldItem.TopPath := Item.TopPath;
    YieldItem.TopFd := TopFd;
    YieldItem.Dirs := Dirs;
    YieldItem.NonDirs := NonDirs;
    Dirs := nil;
    NonDirs := nil;
    FStack.Add(YieldItem);
    Base := OsPath.PosixPathLib.Join([Item.TopPath, '']);
    { from the end, so that the first one comes first }
    for I := YieldItem.Dirs.Count - 1 downto 0 do
      PushWalk(False, TopFd, Base + YieldItem.Dirs[I], YieldItem.Dirs[I],
        True);
  finally
    Dirs.Free;
    NonDirs.Free;
  end;
end;

function TFwalk.Next(out DirPath: string; out Dirs, Files: TStringList;
  out DirFd: Integer): Boolean;
var
  Item: TFwalkItem;
begin
  Result := False;
  DirPath := '';
  Dirs := nil;
  Files := nil;
  DirFd := -1;
  if FPending then
  begin
    FPending := False;
    PushChildren;
  end;
  { the lists of the previous step go now }
  FreeAndNil(FDirs);
  FreeAndNil(FNonDirs);
  while not Result and (FStack.Count > 0) do
  begin
    Item := Pop;
    try
      case Item.Action of
        faClose:
          Os.OsClose(Item.TopFd);
        faYield:
          begin
            DirPath := Item.TopPath;
            DirFd := Item.TopFd;
            FDirs := Item.Dirs;
            FNonDirs := Item.NonDirs;
            Item.Dirs := nil;
            Item.NonDirs := nil;
            Result := True;
          end;
        faWalk:
          Result := Step(Item, DirPath, DirFd);
      end;
    finally
      Item.Free;
    end;
  end;
  Dirs := FDirs;
  Files := FNonDirs;
end;

{ ---- files ---- }

procedure Chown(const Path: string; Uid, Gid: Int64;
  FollowSymlinks: Boolean);
begin
  ChownAt(AT_FDCWD, Path, Uid, Gid, FollowSymlinks);
end;

procedure LChown(const Path: string; Uid, Gid: Int64);
begin
  CheckPath(Path, 'lchown');
  ChownAt(AT_FDCWD, Path, Uid, Gid, False);
end;

procedure FChown(Fd: Integer; Uid, Gid: Int64);
var
  Rc: cint;
begin
  repeat
    Rc := c_fchown(Fd, IdOf(Uid, 'uid'), IdOf(Gid, 'gid'));
  until not Interrupted(Rc);
  CheckPosix(Rc);
end;

procedure FChmod(Fd: Integer; Mode: Integer);
var
  Rc: cint;
begin
  repeat
    Rc := c_fchmod(Fd, Mode);
  until not Interrupted(Rc);
  CheckPosix(Rc);
end;

procedure FChdir(Fd: Integer);
var
  Rc: cint;
begin
  repeat
    Rc := c_fchdir(Fd);
  until not Interrupted(Rc);
  CheckPosix(Rc);
end;

procedure Chroot(const Path: string);
begin
  CheckPath(Path, 'chroot');
  if c_chroot(PChar(Path)) <> 0 then
    { DOWNPORT: raise -> error code }
    raise PathError(Path);
end;

procedure Mkfifo(const Path: string; Mode: Integer);
begin
  MkfifoAt(AT_FDCWD, Path, Mode);
end;

procedure Mknod(const Path: string; Mode: Integer; Device: QWord);
begin
  MknodAt(AT_FDCWD, Path, Mode, Device);
end;

{ gnu_dev_major: the low 12 bits start at bit 8, the others at bit 44 }
function Major(Device: QWord): Int64;
begin
  Result := IdToInt(cuint((Device shr 8) and $FFF) or
    cuint((Device shr 32) and QWord($FFFFF000)));
end;

{ gnu_dev_minor: the low 8 bits, and the others from bit 20 on }
function Minor(Device: QWord): Int64;
begin
  Result := IdToInt(cuint(Device and $FF) or
    cuint((Device shr 12) and QWord($FFFFFF00)));
end;

function MakeDev(AMajor, AMinor: Int64): QWord;
var
  A, I: QWord;
begin
  { -1 is the largest number of 32 bits }
  A := QWord(AMajor) and QWord($FFFFFFFF);
  I := QWord(AMinor) and QWord($FFFFFFFF);
  Result := ((A and $FFF) shl 8) or ((A and QWord($FFFFF000)) shl 32) or
    (I and $FF) or ((I and QWord($FFFFFF00)) shl 12);
end;

function TStatVfsResult.Repr: string;
begin
  { f_fsid is an attribute only, as in Python }
  Result := 'os.statvfs_result(f_bsize=' + UIntToStr(f_bsize) +
    ', f_frsize=' + UIntToStr(f_frsize) +
    ', f_blocks=' + UIntToStr(f_blocks) +
    ', f_bfree=' + UIntToStr(f_bfree) +
    ', f_bavail=' + UIntToStr(f_bavail) +
    ', f_files=' + UIntToStr(f_files) +
    ', f_ffree=' + UIntToStr(f_ffree) +
    ', f_favail=' + UIntToStr(f_favail) +
    ', f_flag=' + UIntToStr(f_flag) +
    ', f_namemax=' + UIntToStr(f_namemax) + ')';
end;

function VfsResult(const B: TStatVfs64): TStatVfsResult;
begin
  Result.f_bsize := B.BSize;
  Result.f_frsize := B.FrSize;
  Result.f_blocks := B.Blocks;
  Result.f_bfree := B.BFree;
  Result.f_bavail := B.BAvail;
  Result.f_files := B.Files;
  Result.f_ffree := B.FFree;
  Result.f_favail := B.FAvail;
  Result.f_flag := B.Flag;
  Result.f_namemax := B.NameMax;
  Result.f_fsid := B.FsId;
end;

function StatVfs(const Path: string): TStatVfsResult;
var
  B: TStatVfs64;
begin
  CheckPath(Path, 'statvfs');
  if c_statvfs(PChar(Path), B) <> 0 then
    { DOWNPORT: raise -> error code }
    raise PathError(Path);
  Result := VfsResult(B);
end;

function FStatVfs(Fd: Integer): TStatVfsResult;
var
  B: TStatVfs64;
  Rc: cint;
begin
  repeat
    Rc := c_fstatvfs(Fd, B);
  until not Interrupted(Rc);
  CheckPosix(Rc);
  Result := VfsResult(B);
end;

{ ---- extended attributes ---- }

const
  { first a small buffer, then the largest that Linux allows }
  XattrSizes: array[0..1] of Integer = (128, XATTR_SIZE_MAX);
  XattrListSizes: array[0..1] of Integer = (256, XATTR_LIST_MAX);

function GetXattr(const Path, Attribute: string;
  FollowSymlinks: Boolean): TByteArray;
var
  Size: Integer;
  N: ssize_t;
begin
  CheckPath(Path, 'getxattr');
  CheckPath(Attribute, 'getxattr', 'attribute');
  for Size in XattrSizes do
  begin
    Result := nil;
    SetLength(Result, Size);
    if FollowSymlinks then
      N := c_getxattr(PChar(Path), PChar(Attribute), @Result[0], Size)
    else
      N := c_lgetxattr(PChar(Path), PChar(Attribute), @Result[0], Size);
    if N >= 0 then
    begin
      SetLength(Result, N);
      Exit;
    end;
    { it does not fit, so try the next size }
    if c_errno^ <> C_ERANGE then
      Break;
  end;
  { DOWNPORT: raise -> error code }
  raise PathError(Path);
end;

function GetXattr(Fd: Integer; const Attribute: string): TByteArray;
var
  Size: Integer;
  N: ssize_t;
begin
  CheckPath(Attribute, 'getxattr', 'attribute');
  for Size in XattrSizes do
  begin
    Result := nil;
    SetLength(Result, Size);
    N := c_fgetxattr(Fd, PChar(Attribute), @Result[0], Size);
    if N >= 0 then
    begin
      SetLength(Result, N);
      Exit;
    end;
    if c_errno^ <> C_ERANGE then
      Break;
  end;
  { DOWNPORT: raise -> error code }
  raise PathError(Fd);
end;

procedure SetXattr(const Path, Attribute: string; const Value: TByteArray;
  Flags: Integer; FollowSymlinks: Boolean);
var
  Rc: cint;
begin
  CheckPath(Path, 'setxattr');
  CheckPath(Attribute, 'setxattr', 'attribute');
  if FollowSymlinks then
    Rc := c_setxattr(PChar(Path), PChar(Attribute), Pointer(Value),
      Length(Value), Flags)
  else
    Rc := c_lsetxattr(PChar(Path), PChar(Attribute), Pointer(Value),
      Length(Value), Flags);
  if Rc <> 0 then
    { DOWNPORT: raise -> error code }
    raise PathError(Path);
end;

procedure SetXattr(Fd: Integer; const Attribute: string;
  const Value: TByteArray; Flags: Integer);
begin
  CheckPath(Attribute, 'setxattr', 'attribute');
  if c_fsetxattr(Fd, PChar(Attribute), Pointer(Value), Length(Value),
    Flags) <> 0 then
    { DOWNPORT: raise -> error code }
    raise PathError(Fd);
end;

{ the names stand one after the other, each with a zero byte at its end }
function SplitNames(const Buf: string; Len: SizeInt): TStringArray;
var
  Start, I: SizeInt;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Len do
    if Buf[I] = #0 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Copy(Buf, Start, I - Start);
      Start := I + 1;
    end;
end;

function ListXattr(const Path: string; FollowSymlinks: Boolean):
  TStringArray;
var
  Size: Integer;
  N: ssize_t;
  Buf: string;
begin
  CheckPath(Path, 'listxattr');
  for Size in XattrListSizes do
  begin
    Buf := '';
    SetLength(Buf, Size);
    if FollowSymlinks then
      N := c_listxattr(PChar(Path), PChar(Buf), Size)
    else
      N := c_llistxattr(PChar(Path), PChar(Buf), Size);
    if N >= 0 then
      Exit(SplitNames(Buf, N));
    if c_errno^ <> C_ERANGE then
      Break;
  end;
  { DOWNPORT: raise -> error code }
  raise PathError(Path);
end;

function ListXattr(Fd: Integer): TStringArray;
var
  Size: Integer;
  N: ssize_t;
  Buf: string;
begin
  for Size in XattrListSizes do
  begin
    Buf := '';
    SetLength(Buf, Size);
    N := c_flistxattr(Fd, PChar(Buf), Size);
    if N >= 0 then
      Exit(SplitNames(Buf, N));
    if c_errno^ <> C_ERANGE then
      Break;
  end;
  { DOWNPORT: raise -> error code }
  raise PathError(Fd);
end;

procedure RemoveXattr(const Path, Attribute: string;
  FollowSymlinks: Boolean);
var
  Rc: cint;
begin
  CheckPath(Path, 'removexattr');
  CheckPath(Attribute, 'removexattr', 'attribute');
  if FollowSymlinks then
    Rc := c_removexattr(PChar(Path), PChar(Attribute))
  else
    Rc := c_lremovexattr(PChar(Path), PChar(Attribute));
  if Rc <> 0 then
    { DOWNPORT: raise -> error code }
    raise PathError(Path);
end;

procedure RemoveXattr(Fd: Integer; const Attribute: string);
begin
  CheckPath(Attribute, 'removexattr', 'attribute');
  if c_fremovexattr(Fd, PChar(Attribute)) <> 0 then
    { DOWNPORT: raise -> error code }
    raise PathError(Fd);
end;

{ ---- the contents of files ---- }

procedure Lockf(Fd, Command: Integer; Length: Int64);
var
  Rc: cint;
begin
  repeat
    Rc := c_lockf(Fd, Command, Length);
  until not Interrupted(Rc);
  CheckPosix(Rc);
end;

{ these two give the number of the error back, and leave errno alone }
procedure CheckResult(Code: cint);
begin
  if Code <> 0 then
  begin
    c_errno^ := Code;
    { DOWNPORT: raise -> error code }
    raise PosixError;
  end;
end;

procedure PosixFallocate(Fd: Integer; Offset, Length: Int64);
var
  Rc: cint;
begin
  repeat
    Rc := c_posix_fallocate(Fd, Offset, Length);
  until Rc <> C_EINTR;
  CheckResult(Rc);
end;

procedure PosixFadvise(Fd: Integer; Offset, Length: Int64; Advice: Integer);
var
  Rc: cint;
begin
  repeat
    Rc := c_posix_fadvise(Fd, Offset, Length, Advice);
  until Rc <> C_EINTR;
  CheckResult(Rc);
end;

procedure FDataSync(Fd: Integer);
var
  Rc: cint;
begin
  repeat
    Rc := c_fdatasync(Fd);
  until not Interrupted(Rc);
  CheckPosix(Rc);
end;

procedure Sync;
begin
  c_sync;
end;

function SendFile(OutFd, InFd: Integer; Offset: Int64; Count: SizeUInt):
  Int64;
begin
  repeat
    Result := c_sendfile(OutFd, InFd, @Offset, Count);
  until not Interrupted(Result);
  CheckPosix(Result);
end;

function SendFile(OutFd, InFd: Integer; Count: SizeUInt): Int64;
begin
  repeat
    Result := c_sendfile(OutFd, InFd, nil, Count);
  until not Interrupted(Result);
  CheckPosix(Result);
end;

function Splice(Src, Dst: Integer; Count: SizeUInt; OffsetSrc,
  OffsetDst: Int64; Flags: LongWord): Int64;
var
  PSrc, PDst: PInt64;
begin
  PSrc := nil;
  PDst := nil;
  { None: the position of the file itself }
  if OffsetSrc <> -1 then
    PSrc := @OffsetSrc;
  if OffsetDst <> -1 then
    PDst := @OffsetDst;
  repeat
    Result := c_splice(Src, PSrc, Dst, PDst, Count, Flags);
  until not Interrupted(Result);
  CheckPosix(Result);
end;

{ iov_setup: where the buffers are, and how long }
function IovOf(const Buffers: array of TByteArray): TIoVecArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Buffers));
  for I := 0 to High(Buffers) do
  begin
    Result[I].Base := Pointer(Buffers[I]);
    Result[I].Len := Length(Buffers[I]);
  end;
end;

function ReadV(Fd: Integer; const Buffers: array of TByteArray): Int64;
var
  Iov: TIoVecArray;
begin
  Iov := IovOf(Buffers);
  repeat
    Result := c_readv(Fd, Pointer(Iov), Length(Iov));
  until not Interrupted(Result);
  CheckPosix(Result);
end;

function WriteV(Fd: Integer; const Buffers: array of TByteArray): Int64;
var
  Iov: TIoVecArray;
begin
  Iov := IovOf(Buffers);
  repeat
    Result := c_writev(Fd, Pointer(Iov), Length(Iov));
  until not Interrupted(Result);
  CheckPosix(Result);
end;

function PReadV(Fd: Integer; const Buffers: array of TByteArray;
  Offset: Int64): Int64;
var
  Iov: TIoVecArray;
begin
  Iov := IovOf(Buffers);
  repeat
    Result := c_preadv(Fd, Pointer(Iov), Length(Iov), Offset);
  until not Interrupted(Result);
  CheckPosix(Result);
end;

function PWriteV(Fd: Integer; const Buffers: array of TByteArray;
  Offset: Int64): Int64;
var
  Iov: TIoVecArray;
begin
  Iov := IovOf(Buffers);
  repeat
    Result := c_pwritev(Fd, Pointer(Iov), Length(Iov), Offset);
  until not Interrupted(Result);
  CheckPosix(Result);
end;

procedure Pipe2(out ReadFd, WriteFd: Integer; Flags: Integer);
var
  Fds: array[0..1] of Integer;
begin
  CheckPosix(c_pipe2(@Fds[0], Flags));
  ReadFd := Fds[0];
  WriteFd := Fds[1];
end;

function CopyFileRange(Src, Dst: Integer; Count, OffsetSrc,
  OffsetDst: Int64): Int64;
var
  PSrc, PDst: PInt64;
begin
  if Count < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('negative value for ''count'' not allowed');
  PSrc := nil;
  PDst := nil;
  if OffsetSrc <> cNoOffset then
    PSrc := @OffsetSrc;
  if OffsetDst <> cNoOffset then
    PDst := @OffsetDst;
  repeat
    Result := c_syscall(NR_COPY_FILE_RANGE, Src, clong(PtrInt(PSrc)), Dst,
      clong(PtrInt(PDst)), clong(Count), clong(0));
  until not Interrupted(Result);
  CheckPosix(Result);
end;

function GetRandom(Size: Int64; Flags: LongWord): TByteArray;
var
  N: Int64;
begin
  Result := nil;
  if Size < 0 then
    { DOWNPORT: raise -> error code }
    raise PyErrors.PyOSError(C_EINVAL);
  SetLength(Result, Size);
  repeat
    N := c_syscall(NR_GETRANDOM, clong(PtrInt(Pointer(Result))),
      clong(Size), clong(Flags), 0);
  until not Interrupted(N);
  CheckPosix(N);
  SetLength(Result, N);
end;

function MemfdCreate(const Name: string; Flags: LongWord): Integer;
begin
  CheckPath(Name);
  Result := c_syscall(NR_MEMFD_CREATE, clong(PtrInt(PChar(Name))),
    clong(Flags), 0, 0);
  CheckPosix(Result);
end;

function EventFd(InitVal: LongWord; Flags: Integer): Integer;
begin
  Result := c_eventfd(InitVal, Flags);
  CheckPosix(Result);
end;

function EventFdRead(Fd: Integer): QWord;
begin
  CheckPosix(c_eventfd_read(Fd, Result));
end;

procedure EventFdWrite(Fd: Integer; Value: QWord);
begin
  CheckPosix(c_eventfd_write(Fd, Value));
end;

{ ---- terminals ---- }

function TTerminalSize.Repr: string;
begin
  Result := 'os.terminal_size(columns=' + IntToStr(Columns) + ', lines=' +
    IntToStr(Lines) + ')';
end;

function GetTerminalSize(Fd: Integer): TTerminalSize;
var
  W: TWinSize;
begin
  CheckPosix(c_ioctl(Fd, TIOCGWINSZ, @W));
  Result.Columns := W.Col;
  Result.Lines := W.Row;
end;

function TtyName(Fd: Integer): string;
var
  Buf: array[0..4095] of AnsiChar;
begin
  CheckResult(c_ttyname_r(Fd, @Buf[0], SizeOf(Buf)));
  Result := StrPas(PChar(@Buf[0]));
end;

function CTermId: string;
var
  { L_ctermid }
  Buf: array[0..8] of AnsiChar;
begin
  if c_ctermid(@Buf[0]) = nil then
    { DOWNPORT: raise -> error code }
    raise PosixError;
  Result := StrPas(PChar(@Buf[0]));
end;

procedure OpenPty(out MasterFd, SlaveFd: Integer);
var
  Name: array[0..4095] of AnsiChar;
  Code: Integer;
begin
  SlaveFd := -1;
  MasterFd := c_posix_openpt(Os.O_RDWR or Os.O_NOCTTY);
  CheckPosix(MasterFd);
  { the same steps as openpty() of the C library, which older versions have
    in a library of its own }
  if (c_grantpt(MasterFd) = 0) and (c_unlockpt(MasterFd) = 0) and
    (c_ptsname_r(MasterFd, @Name[0], SizeOf(Name)) = 0) then
    SlaveFd := c_openat(AT_FDCWD, @Name[0], Os.O_RDWR or Os.O_NOCTTY, 0);
  if SlaveFd < 0 then
  begin
    Code := c_errno^;
    c_close(MasterFd);
    c_errno^ := Code;
    { DOWNPORT: raise -> error code }
    raise PosixError;
  end;
  Os.OsSetInheritable(MasterFd, False);
  Os.OsSetInheritable(SlaveFd, False);
end;

procedure LoginTty(Fd: Integer);
var
  I: Integer;
begin
  { establish a new session }
  CheckPosix(c_setsid);
  { the tty becomes the controlling terminal }
  CheckPosix(c_ioctl(Fd, TIOCSCTTY, nil));
  { the tty becomes stdin, stdout and stderr }
  for I := 0 to 2 do
    CheckPosix(c_dup2(Fd, I));
  if Fd > 2 then
    c_close(Fd);
end;

function ForkPty(out MasterFd: Integer): Integer;
var
  SlaveFd: Integer;
begin
  OpenPty(MasterFd, SlaveFd);
  Result := Os.OsFork;
  if Result = 0 then
  begin
    { the child keeps only its own end }
    c_close(MasterFd);
    MasterFd := -1;
    LoginTty(SlaveFd);
  end
  else
    c_close(SlaveFd);
end;

function TcGetPgrp(Fd: Integer): Integer;
begin
  Result := c_tcgetpgrp(Fd);
  CheckPosix(Result);
end;

procedure TcSetPgrp(Fd, PGid: Integer);
begin
  CheckPosix(c_tcsetpgrp(Fd, PGid));
end;

{ ---- processes ---- }

type
  { the objects of the C library, with room to spare }
  TSpawnBuffer = array[0..127] of QWord;
  TSigSetBuffer = array[0..15] of QWord;

const
  SPAWN_RESETIDS = 1;
  SPAWN_SETPGROUP = 2;
  SPAWN_SETSIGDEF = 4;
  SPAWN_SETSIGMASK = 8;
  SPAWN_SETSCHEDPARAM = $10;
  SPAWN_SETSCHEDULER = $20;
  SPAWN_SETSID = $80;
  PY_NSIG = 65;

function SpawnOpen(Fd: Integer; const Path: string;
  Flags, Mode: Integer): TSpawnFileAction;
begin
  Result.Kind := POSIX_SPAWN_OPEN;
  Result.Fd := Fd;
  Result.NewFd := -1;
  Result.Path := Path;
  Result.Flags := Flags;
  Result.Mode := Mode;
end;

function SpawnClose(Fd: Integer): TSpawnFileAction;
begin
  Result := SpawnOpen(Fd, '', 0, 0);
  Result.Kind := POSIX_SPAWN_CLOSE;
end;

function SpawnDup2(Fd, NewFd: Integer): TSpawnFileAction;
begin
  Result := SpawnOpen(Fd, '', 0, 0);
  Result.Kind := POSIX_SPAWN_DUP2;
  Result.NewFd := NewFd;
end;

function SpawnOptions: TSpawnOptions;
begin
  Result := Default(TSpawnOptions);
end;

{ a function that gives the number of its error }
procedure CheckCode(Code: cint);
begin
  if Code <> 0 then
    { DOWNPORT: raise -> error code }
    raise PyErrors.PyOSError(Code);
end;

{ _Py_Sigset_Converter }
procedure SigSetOf(const Signals: array of Integer; out S: TSigSetBuffer);
var
  Sig: Integer;
begin
  S := Default(TSigSetBuffer);
  c_sigemptyset(@S);
  for Sig in Signals do
  begin
    if (Sig <= 0) or (Sig >= PY_NSIG) then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.CreateFmt(
        'signal number %d out of range [1; %d]', [Sig, PY_NSIG - 1]);
    { Python only warns about the signals that the C library keeps }
    c_sigaddset(@S, Sig);
  end;
end;

{ parse_file_actions }
procedure FillActions(const List: array of TSpawnFileAction;
  Actions: Pointer);
var
  I: Integer;
begin
  for I := 0 to High(List) do
    case List[I].Kind of
      POSIX_SPAWN_OPEN:
        begin
          CheckPath(List[I].Path);
          CheckCode(c_actions_addopen(Actions, List[I].Fd,
            PChar(List[I].Path), List[I].Flags, List[I].Mode));
        end;
      POSIX_SPAWN_CLOSE:
        CheckCode(c_actions_addclose(Actions, List[I].Fd));
      POSIX_SPAWN_DUP2:
        CheckCode(c_actions_adddup2(Actions, List[I].Fd, List[I].NewFd));
    else
      { DOWNPORT: raise -> error code }
      raise EPyTypeError.Create('Unknown file_actions identifier');
    end;
end;

{ parse_posix_spawn_flags }
procedure FillAttr(const O: TSpawnOptions; Attr: Pointer);
var
  Flags: Integer;
  S: TSigSetBuffer;
  Priority: cint;
begin
  Flags := 0;
  if O.HasSetPGroup then
  begin
    CheckCode(c_attr_setpgroup(Attr, O.SetPGroup));
    Flags := Flags or SPAWN_SETPGROUP;
  end;
  if O.ResetIds then
    Flags := Flags or SPAWN_RESETIDS;
  if O.SetSid then
    Flags := Flags or SPAWN_SETSID;
  if O.HasSetSigMask then
  begin
    SigSetOf(O.SetSigMask, S);
    CheckCode(c_attr_setsigmask(Attr, @S));
    Flags := Flags or SPAWN_SETSIGMASK;
  end;
  if O.HasSetSigDef then
  begin
    SigSetOf(O.SetSigDef, S);
    CheckCode(c_attr_setsigdefault(Attr, @S));
    Flags := Flags or SPAWN_SETSIGDEF;
  end;
  if O.HasScheduler then
  begin
    if O.HasSchedPolicy then
    begin
      CheckCode(c_attr_setschedpolicy(Attr, O.SchedPolicy));
      Flags := Flags or SPAWN_SETSCHEDULER;
    end;
    Priority := O.SchedPriority;
    CheckCode(c_attr_setschedparam(Attr, Priority));
    Flags := Flags or SPAWN_SETSCHEDPARAM;
  end;
  CheckCode(c_attr_setflags(Attr, Flags));
end;

{ py_posix_spawn }
function DoSpawn(const FuncName, Path: string; Search: Boolean;
  const Args, EnvKeys, EnvValues: array of string;
  const Options: TSpawnOptions): Integer;
var
  Env: array of string;
  Argv, Envp: array of PChar;
  Actions, Attr: TSpawnBuffer;
  PActions: Pointer;
  I: Integer;
  Pid, Code: cint;
begin
  CheckPath(Path, FuncName);
  if Length(Args) = 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(FuncName + ': argv must not be empty');
  Argv := nil;
  SetLength(Argv, Length(Args) + 1);
  for I := 0 to High(Args) do
  begin
    CheckPath(Args[I]);
    Argv[I] := PChar(Args[I]);
  end;
  if Args[0] = '' then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create(FuncName +
      ': argv first element cannot be empty');
  Env := nil;
  Envp := nil;
  SetLength(Env, Length(EnvKeys));
  SetLength(Envp, Length(EnvKeys) + 1);
  for I := 0 to High(EnvKeys) do
  begin
    CheckPath(EnvKeys[I]);
    CheckPath(EnvValues[I]);
    if (EnvKeys[I] = '') or (Pos('=', EnvKeys[I], 2) > 0) then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('illegal environment variable name');
    Env[I] := EnvKeys[I] + '=' + EnvValues[I];
    Envp[I] := PChar(Env[I]);
  end;
  Actions := Default(TSpawnBuffer);
  Attr := Default(TSpawnBuffer);
  PActions := nil;
  if Length(Options.FileActions) > 0 then
  begin
    CheckCode(c_actions_init(@Actions));
    PActions := @Actions;
  end;
  try
    if PActions <> nil then
      FillActions(Options.FileActions, PActions);
    CheckCode(c_attr_init(@Attr));
    try
      FillAttr(Options, @Attr);
      if Search then
        Code := c_posix_spawnp(Pid, PChar(Path), PActions, @Attr,
          PPChar(Argv), PPChar(Envp))
      else
        Code := c_posix_spawn(Pid, PChar(Path), PActions, @Attr,
          PPChar(Argv), PPChar(Envp));
    finally
      c_attr_destroy(@Attr);
    end;
  finally
    if PActions <> nil then
      c_actions_destroy(PActions);
  end;
  if Code <> 0 then
    { DOWNPORT: raise -> error code }
    raise PyErrors.PyOSError(Code, StringX.PythonReprStr(Path));
  Result := Pid;
end;

function PosixSpawn(const Path: string; const Args: array of string;
  const EnvKeys, EnvValues: array of string;
  const Options: TSpawnOptions): Integer;
begin
  Result := DoSpawn('posix_spawn', Path, False, Args, EnvKeys, EnvValues,
    Options);
end;

function PosixSpawn(const Path: string; const Args: array of string;
  const EnvKeys, EnvValues: array of string): Integer;
begin
  Result := DoSpawn('posix_spawn', Path, False, Args, EnvKeys, EnvValues,
    SpawnOptions);
end;

function PosixSpawnP(const Path: string; const Args: array of string;
  const EnvKeys, EnvValues: array of string;
  const Options: TSpawnOptions): Integer;
begin
  Result := DoSpawn('posix_spawnp', Path, True, Args, EnvKeys, EnvValues,
    Options);
end;

function PosixSpawnP(const Path: string; const Args: array of string;
  const EnvKeys, EnvValues: array of string): Integer;
begin
  Result := DoSpawn('posix_spawnp', Path, True, Args, EnvKeys, EnvValues,
    SpawnOptions);
end;

function GetPGid(Pid: Integer): Integer;
begin
  Result := c_getpgid(Pid);
  CheckPosix(Result);
end;

function GetPGrp: Integer;
begin
  Result := c_getpgrp;
end;

procedure SetPGid(Pid, PGrp: Integer);
begin
  CheckPosix(c_setpgid(Pid, PGrp));
end;

procedure SetPGrp;
begin
  CheckPosix(c_setpgid(0, 0));
end;

function GetSid(Pid: Integer): Integer;
begin
  Result := c_getsid(Pid);
  CheckPosix(Result);
end;

procedure SetSid;
begin
  CheckPosix(c_setsid);
end;

procedure KillPg(PGid, Sig: Integer);
begin
  CheckPosix(c_killpg(PGid, Sig));
end;

function Nice(Increment: Integer): Integer;
begin
  { -1 can be a niceness too, so errno decides }
  c_errno^ := 0;
  Result := c_nice(Increment);
  if (Result = -1) and (c_errno^ <> 0) then
    { DOWNPORT: raise -> error code }
    raise PosixError;
end;

function GetPriority(Which, Who: Integer): Integer;
begin
  c_errno^ := 0;
  Result := c_getpriority(Which, Who);
  if c_errno^ <> 0 then
    { DOWNPORT: raise -> error code }
    raise PosixError;
end;

procedure SetPriority(Which, Who, Priority: Integer);
begin
  CheckPosix(c_setpriority(Which, Who, Priority));
end;

procedure SetUid(Uid: Int64);
begin
  CheckPosix(c_setuid(IdOf(Uid, 'uid')));
end;

procedure SetGid(Gid: Int64);
begin
  CheckPosix(c_setgid(IdOf(Gid, 'gid')));
end;

procedure SetEUid(Uid: Int64);
begin
  CheckPosix(c_seteuid(IdOf(Uid, 'uid')));
end;

procedure SetEGid(Gid: Int64);
begin
  CheckPosix(c_setegid(IdOf(Gid, 'gid')));
end;

procedure SetReUid(RUid, EUid: Int64);
begin
  CheckPosix(c_setreuid(IdOf(RUid, 'uid'), IdOf(EUid, 'uid')));
end;

procedure SetReGid(RGid, EGid: Int64);
begin
  CheckPosix(c_setregid(IdOf(RGid, 'gid'), IdOf(EGid, 'gid')));
end;

procedure SetResUid(RUid, EUid, SUid: Int64);
begin
  CheckPosix(c_setresuid(IdOf(RUid, 'uid'), IdOf(EUid, 'uid'),
    IdOf(SUid, 'uid')));
end;

procedure SetResGid(RGid, EGid, SGid: Int64);
begin
  CheckPosix(c_setresgid(IdOf(RGid, 'gid'), IdOf(EGid, 'gid'),
    IdOf(SGid, 'gid')));
end;

procedure GetResUid(out RUid, EUid, SUid: Int64);
var
  R, E, S: cuint;
begin
  CheckPosix(c_getresuid(R, E, S));
  RUid := IdToInt(R);
  EUid := IdToInt(E);
  SUid := IdToInt(S);
end;

procedure GetResGid(out RGid, EGid, SGid: Int64);
var
  R, E, S: cuint;
begin
  CheckPosix(c_getresgid(R, E, S));
  RGid := IdToInt(R);
  EGid := IdToInt(E);
  SGid := IdToInt(S);
end;

procedure SetGroups(const Groups: array of Int64);
const
  { MAX_GROUPS }
  MaxGroups = 65536;
var
  List: array of cuint;
  I: Integer;
begin
  if Length(Groups) > MaxGroups then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('too many groups');
  List := nil;
  SetLength(List, Length(Groups));
  for I := 0 to High(Groups) do
    List[I] := IdOf(Groups[I], 'gid');
  CheckPosix(c_setgroups(Length(List), Pointer(List)));
end;

procedure InitGroups(const UserName: string; Gid: Int64);
begin
  CheckPath(UserName);
  CheckPosix(c_initgroups(PChar(UserName), IdOf(Gid, 'gid')));
end;

function GetGroupList(const User: string; Group: Int64): TInt64Array;
var
  List: array of cuint;
  Count, Old: cint;
  I: Integer;
  Gid: cuint;
begin
  CheckPath(User);
  Gid := IdOf(Group, 'gid');
  List := nil;
  Count := 64;
  repeat
    Old := Count;
    SetLength(List, Count);
    if c_getgrouplist(PChar(User), Gid, @List[0], Count) <> -1 then
      Break;
    { the C library tells how many there are; if not, take twice as many }
    if Count <= Old then
      Count := Old * 2;
  until False;
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I] := IdToInt(List[I]);
end;

function GetLogin: string;
var
  Name: PChar;
begin
  c_errno^ := 0;
  Name := c_getlogin();
  if Name = nil then
  begin
    { DOWNPORT: raise -> error code }
    if c_errno^ <> 0 then
      raise PosixError;
    raise EPyOSError.Create('unable to determine login name');
  end;
  Result := StrPas(Name);
end;

function UsageOf(const U: TCRusage): TRusage;
begin
  Result.ru_utime := U.UTime.Sec + U.UTime.USec * 0.000001;
  Result.ru_stime := U.STime.Sec + U.STime.USec * 0.000001;
  Result.ru_maxrss := U.Rest[0];
  Result.ru_ixrss := U.Rest[1];
  Result.ru_idrss := U.Rest[2];
  Result.ru_isrss := U.Rest[3];
  Result.ru_minflt := U.Rest[4];
  Result.ru_majflt := U.Rest[5];
  Result.ru_nswap := U.Rest[6];
  Result.ru_inblock := U.Rest[7];
  Result.ru_oublock := U.Rest[8];
  Result.ru_msgsnd := U.Rest[9];
  Result.ru_msgrcv := U.Rest[10];
  Result.ru_nsignals := U.Rest[11];
  Result.ru_nvcsw := U.Rest[12];
  Result.ru_nivcsw := U.Rest[13];
end;

function Wait4(Pid, Options: Integer; out Status: Integer;
  out Usage: TRusage): Integer;
var
  U: TCRusage;
begin
  { nothing is filled in when no child is ready }
  U := Default(TCRusage);
  Status := 0;
  repeat
    Result := c_wait4(Pid, Status, Options, U);
  until not Interrupted(Result);
  CheckPosix(Result);
  Usage := UsageOf(U);
end;

function Wait3(Options: Integer; out Status: Integer; out Usage: TRusage):
  Integer;
begin
  Result := Wait4(-1, Options, Status, Usage);
end;

function TWaitIdResult.Repr: string;
begin
  Result := 'posix.waitid_result(si_pid=' + IntToStr(si_pid) + ', si_uid=' +
    IntToStr(si_uid) + ', si_signo=' + IntToStr(si_signo) + ', si_status=' +
    IntToStr(si_status) + ', si_code=' + IntToStr(si_code) + ')';
end;

function WaitId(IdType, Id, Options: Integer; out Info: TWaitIdResult):
  Boolean;
var
  Si: TSigInfo;
  Rc: cint;
begin
  Info := Default(TWaitIdResult);
  Si := Default(TSigInfo);
  repeat
    Rc := c_waitid(IdType, cuint(Id), Si, Options);
  until not Interrupted(Rc);
  CheckPosix(Rc);
  Result := Si.Pid <> 0;
  if not Result then
    Exit;
  Info.si_pid := Si.Pid;
  Info.si_uid := IdToInt(Si.Uid);
  Info.si_signo := Si.Signo;
  Info.si_status := Si.Status;
  Info.si_code := Si.Code;
end;

function WCOREDUMP(Status: Integer): Boolean;
begin
  Result := (Status and $80) <> 0;
end;

function WIFCONTINUED(Status: Integer): Boolean;
begin
  Result := Status = $FFFF;
end;

function PidFdOpen(Pid: Integer; Flags: LongWord): Integer;
begin
  Result := c_syscall(NR_PIDFD_OPEN, Pid, clong(Flags), 0, 0);
  CheckPosix(Result);
end;

procedure Unshare(Flags: Integer);
begin
  CheckPosix(c_unshare(Flags));
end;

procedure SetNs(Fd, NsType: Integer);
begin
  CheckPosix(c_setns(Fd, NsType));
end;

procedure Abort;
begin
  c_abort;
end;

{ ---- the scheduler ---- }

function SchedGetPriorityMin(Policy: Integer): Integer;
begin
  Result := c_sched_get_priority_min(Policy);
  CheckPosix(Result);
end;

function SchedGetPriorityMax(Policy: Integer): Integer;
begin
  Result := c_sched_get_priority_max(Policy);
  CheckPosix(Result);
end;

function SchedGetScheduler(Pid: Integer): Integer;
begin
  Result := c_sched_getscheduler(Pid);
  CheckPosix(Result);
end;

procedure SchedSetScheduler(Pid, Policy, Priority: Integer);
var
  Param: cint;
begin
  Param := Priority;
  CheckPosix(c_sched_setscheduler(Pid, Policy, Param));
end;

function SchedGetParam(Pid: Integer): Integer;
begin
  CheckPosix(c_sched_getparam(Pid, Result));
end;

procedure SchedSetParam(Pid, Priority: Integer);
var
  Param: cint;
begin
  Param := Priority;
  CheckPosix(c_sched_setparam(Pid, Param));
end;

function SchedRrGetInterval(Pid: Integer): Double;
var
  T: TTimeSpec2;
begin
  { the call fills in the first one }
  CheckPosix(c_sched_rr_get_interval(Pid, T));
  Result := T[0].Sec + 1e-9 * T[0].NSec;
end;

procedure SchedYield;
begin
  CheckPosix(c_sched_yield);
end;

const
  { NCPUS_START: the processors that the first mask has room for }
  NCpusStart = 1024;

function SchedGetAffinity(Pid: Integer): TIntArray;
var
  Mask: array of Byte;
  I, N: Integer;
begin
  Mask := nil;
  SetLength(Mask, NCpusStart div 8);
  while c_sched_getaffinity(Pid, Length(Mask), @Mask[0]) <> 0 do
  begin
    if c_errno^ <> C_EINVAL then
      { DOWNPORT: raise -> error code }
      raise PosixError;
    { the system has more processors than that }
    if Length(Mask) > High(Integer) div 16 then
      { DOWNPORT: raise -> error code }
      raise EPyOverflowError.Create(
        'could not allocate a large enough CPU set');
    N := Length(Mask) * 2;
    Mask := nil;
    SetLength(Mask, N);
  end;
  Result := nil;
  for I := 0 to Length(Mask) * 8 - 1 do
    if (Mask[I div 8] and (1 shl (I mod 8))) <> 0 then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := I;
    end;
end;

procedure SchedSetAffinity(Pid: Integer; const Mask: array of Integer);
var
  Bits: array of Byte;
  Cpu, N: Integer;
begin
  Bits := nil;
  SetLength(Bits, NCpusStart div 8);
  for Cpu in Mask do
  begin
    { DOWNPORT: raise -> error code }
    if Cpu < 0 then
      raise EPyValueError.Create('negative CPU number');
    if Cpu > High(Integer) - 1 then
      raise EPyOverflowError.Create('CPU number too large');
    { grow the mask to fit the number }
    N := Length(Bits);
    while Cpu div 8 >= N do
      N := N * 2;
    if N > Length(Bits) then
      SetLength(Bits, N);
    Bits[Cpu div 8] := Bits[Cpu div 8] or (1 shl (Cpu mod 8));
  end;
  CheckPosix(c_sched_setaffinity(Pid, Length(Bits), @Bits[0]));
end;

{ ---- the limits of the system ---- }

{ conv_confname: the number of a name; the tables are in order }
function ConfNumber(const Table: array of TConfName; const Name: string):
  Integer;
var
  Lo, Hi, Mid, Cmp: Integer;
begin
  Lo := 0;
  Hi := Length(Table);
  while Lo < Hi do
  begin
    Mid := (Lo + Hi) div 2;
    Cmp := CompareStr(Name, Table[Mid].Name);
    if Cmp < 0 then
      Hi := Mid
    else if Cmp > 0 then
      Lo := Mid + 1
    else
      Exit(Table[Mid].Value);
  end;
  { DOWNPORT: raise -> error code }
  raise EPyValueError.Create('unrecognized configuration name');
end;

function Sysconf(const Name: string): Int64;
begin
  Result := Sysconf(ConfNumber(SysconfNames, Name));
end;

function Sysconf(Name: Integer): Int64;
begin
  { -1 without an error: there is no limit }
  c_errno^ := 0;
  Result := c_sysconf(Name);
  if (Result = -1) and (c_errno^ <> 0) then
    { DOWNPORT: raise -> error code }
    raise PosixError;
end;

function Confstr(const Name: string; out Value: string): Boolean;
begin
  Result := Confstr(ConfNumber(ConfstrNames, Name), Value);
end;

function Confstr(Name: Integer; out Value: string): Boolean;
var
  Len: size_t;
begin
  Value := '';
  c_errno^ := 0;
  Len := c_confstr(Name, nil, 0);
  if Len = 0 then
  begin
    if c_errno^ <> 0 then
      { DOWNPORT: raise -> error code }
      raise PosixError;
    Exit(False);
  end;
  SetLength(Value, Len);
  c_confstr(Name, PChar(Value), Len);
  { the zero byte at the end does not belong to the text }
  SetLength(Value, Len - 1);
  Result := True;
end;

function Pathconf(const Path, Name: string): Int64;
begin
  Result := Pathconf(Path, ConfNumber(PathconfNames, Name));
end;

function Pathconf(const Path: string; Name: Integer): Int64;
begin
  CheckPath(Path, 'pathconf');
  c_errno^ := 0;
  Result := c_pathconf(PChar(Path), Name);
  if (Result = -1) and (c_errno^ <> 0) then
  begin
    { DOWNPORT: raise -> error code }
    if c_errno^ = C_EINVAL then
      { could be a path or name problem }
      raise PosixError;
    raise PathError(Path);
  end;
end;

function FPathconf(Fd: Integer; const Name: string): Int64;
begin
  Result := FPathconf(Fd, ConfNumber(PathconfNames, Name));
end;

function FPathconf(Fd, Name: Integer): Int64;
begin
  c_errno^ := 0;
  Result := c_fpathconf(Fd, Name);
  if (Result = -1) and (c_errno^ <> 0) then
    { DOWNPORT: raise -> error code }
    raise PosixError;
end;

{$ENDIF}

end.
