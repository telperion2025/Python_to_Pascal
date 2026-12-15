unit Shutil;

{ Shutil - Free Pascal port of Python's shutil module (subset).

  Translated from CPython Lib/shutil.py documented behavior
  (3.12 branch, SHA 40533a4): copyfile/copymode/copystat/copy/
  copy2/copytree/rmtree/move/which/disk_usage, built on the
  PathLib concrete-path surface and Unix syscalls (via BaseUnix
  on Unix; SysUtils fallbacks on Windows).

  Documented adaptations:
    - Errors raise EShutilError with CPython-style
      "[Errno N] ..." messages (ESameFileError for same-file).
    - copytree's ignore callable is an optional procedural type;
      its errors are raised on the first failure rather than
      collected into shutil.Error's list.
    - rmtree's onerror/onexc hooks and read-only retry handling
      are not ported (IgnoreErrors only); rmtree on a symlink
      raises EShutilError with CPython 3.12's message
      "[Errno None] None: '<path>'".
    - copymode/copystat with FollowSymlinks=False on Unix apply
      to the target as far as the OS allows (chmod follows the
      link; utime uses utimensat AT_SYMLINK_NOFOLLOW via libc
      when available, else follows).
    - make_archive/unpack_archive and chown are not ported.
    - disk_usage reads the first statvfs fields through libc
      (Unix only; raises EShutilError elsewhere). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PathLib;

type
  EShutilError = class(EArgumentException);
  ESameFileError = class(EShutilError);

  TIgnoreFunc = function(const Dir: string;
    const Names: TStringArray): TStringArray;

  TDiskUsage = record
    Total: Int64;
    Used: Int64;
    Free: Int64;
  end;

procedure CopyFile(const Src, Dst: string; FollowSymlinks: Boolean = True);
procedure CopyMode(const Src, Dst: string; FollowSymlinks: Boolean = True);
procedure CopyStat(const Src, Dst: string; FollowSymlinks: Boolean = True);
procedure Copy(const Src, Dst: string; FollowSymlinks: Boolean = True);
procedure Copy2(const Src, Dst: string; FollowSymlinks: Boolean = True);
procedure CopyTree(const Src, Dst: string; Symlinks: Boolean = False;
  DirsExistOk: Boolean = False);
procedure CopyTreeIgnore(const Src, Dst: string; Symlinks: Boolean;
  IgnoreFn: TIgnoreFunc; DirsExistOk: Boolean);
procedure RmTree(const Path: string; IgnoreErrors: Boolean = False);
procedure Move(const Src, Dst: string);
function Which(const Cmd: string; PathEnv: string = ''): string;
function DiskUsage(const Path: string): TDiskUsage;
function SameFile(const A, B: string): Boolean;

implementation

uses
  Classes, StrUtils
  {$IFDEF UNIX}, BaseUnix{$ENDIF}
  {$IFDEF WINDOWS}, Windows{$ENDIF};

function ReprPath(const S: string): string;
var
  I, B: Integer;
begin
  Result := '''';
  for I := 1 to Length(S) do
  begin
    B := Byte(Ord(S[I]));
    case B of
      39: Result := Result + '\''';
      92: Result := Result + '\\';
      10: Result := Result + '\n';
      13: Result := Result + '\r';
      9: Result := Result + '\t';
    else
      if (B < 32) or (B = 127) then
        Result := Result + Format('\x%.2x', [B])
      else
        Result := Result + S[I];
    end;
  end;
  Result := Result + '''';
end;

{$IFDEF WINDOWS}
{ Win32 calls used directly; declared here so the code does not depend on
  how a given FPC Windows unit declares them (var or pointer params). }
const
  SH_FILE_READ_ATTRIBUTES = $80;
  SH_FILE_FLAG_BACKUP_SEMANTICS = $02000000;
  SH_FILE_FLAG_OPEN_REPARSE_POINT = $00200000;
  SH_FILE_ATTRIBUTE_REPARSE_POINT = $400;
  SH_IO_REPARSE_TAG_SYMLINK = $A000000C;
  SH_INVALID_FILE_ATTRIBUTES = DWORD($FFFFFFFF);
  SH_ERROR_PATH_NOT_FOUND = 3;
  SH_ERROR_ALREADY_EXISTS = 183;
  SH_ERROR_DIRECTORY = 267;

function SH_GetFileInformationByHandle(H: THandle;
  out Info: BY_HANDLE_FILE_INFORMATION): LongBool;
  stdcall; external 'kernel32.dll' name 'GetFileInformationByHandle';
function SH_FindFirstFileW(FileName: PWideChar;
  out FD: WIN32_FIND_DATAW): THandle;
  stdcall; external 'kernel32.dll' name 'FindFirstFileW';
function SH_GetFileAttributesW(FileName: PWideChar): DWORD;
  stdcall; external 'kernel32.dll' name 'GetFileAttributesW';
function SH_ReadFile(H: THandle; Buf: Pointer; ToRead: DWORD;
  out Done: DWORD; Ovl: Pointer): LongBool;
  stdcall; external 'kernel32.dll' name 'ReadFile';
function SH_WriteFile(H: THandle; Buf: Pointer; ToWrite: DWORD;
  out Done: DWORD; Ovl: Pointer): LongBool;
  stdcall; external 'kernel32.dll' name 'WriteFile';
function SH_GetDiskFreeSpaceExW(Dir: PWideChar;
  out FreeToCaller, Total, TotalFree: QWord): LongBool;
  stdcall; external 'kernel32.dll' name 'GetDiskFreeSpaceExW';

{ CPython strips trailing dots, CR and LF from FormatMessage text. }
function WinErrorText(Code: DWORD): string;
begin
  Result := SysErrorMessage(Code);
  while (Length(Result) > 0) and
    (Result[Length(Result)] in ['.', #13, #10, ' ']) do
    SetLength(Result, Length(Result) - 1);
end;

{ OSError raised from a Win32 call: [WinError n] text: 'path' }
function WinErrMsg(Code: DWORD; const Path: string): string;
begin
  Result := Format('[WinError %d] %s: %s',
    [Code, WinErrorText(Code), ReprPath(Path)]);
end;

{ The C runtime's open() maps Win32 errors to errno (_dosmaperr); this is
  what CPython's open(), and so shutil.copyfile, reports on Windows. }
function CrtErrMsg(Code: DWORD; const Path: string): string;
var
  N: Integer;
  T: string;
begin
  case Code of
    ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND, ERROR_INVALID_DRIVE,
    ERROR_BAD_NETPATH, ERROR_BAD_PATHNAME, ERROR_FILENAME_EXCED_RANGE:
      begin N := 2; T := 'No such file or directory'; end;
    ERROR_ACCESS_DENIED, ERROR_SHARING_VIOLATION, ERROR_LOCK_VIOLATION,
    ERROR_WRITE_PROTECT:
      begin N := 13; T := 'Permission denied'; end;
    ERROR_FILE_EXISTS, ERROR_ALREADY_EXISTS:
      begin N := 17; T := 'File exists'; end;
    ERROR_DISK_FULL, ERROR_HANDLE_DISK_FULL:
      begin N := 28; T := 'No space left on device'; end;
  else
    begin N := 22; T := 'Invalid argument'; end;
  end;
  Result := Format('[Errno %d] %s: %s', [N, T, ReprPath(Path)]);
end;

function FileTimeToUnix(const FT: TFileTime): Int64;
begin
  Result := ((Int64(FT.dwHighDateTime) shl 32) or
    Int64(FT.dwLowDateTime) - 116444736000000000) div 10000000;
end;
{$ENDIF}

function ErrMsg(const Path: string): string;
var
  ErrNo: Integer;
begin
  {$IFDEF WINDOWS}
  ErrNo := GetLastOSError;
  {$ELSE}
  ErrNo := BaseUnix.FpGetErrno;
  {$ENDIF}
  Result := Format('[Errno %d] %s: %s',
    [ErrNo, SysErrorMessage(ErrNo), ReprPath(Path)]);
end;

function StatInfo(const S: string; Follow: Boolean;
  out Mode, Size: UInt64; out Atime, Mtime: Int64;
  out Dev, Ino: UInt64): Boolean;
{$IFNDEF WINDOWS}
var
  St: BaseUnix.Stat;
  R: Integer;
begin
  Result := False;
  if Follow then
    R := BaseUnix.FpStat(S, St)
  else
    R := BaseUnix.FpLstat(S, St);
  if R <> 0 then
    Exit;
  Mode := St.st_mode;
  Size := St.st_size;
  Atime := St.st_atime;
  Mtime := St.st_mtime;
  Dev := St.st_dev;
  Ino := St.st_ino;
  Result := True;
end;
{$ELSE}
{ As CPython's os.stat/os.lstat on Windows: GetFileInformationByHandle on
  a handle opened with FILE_FLAG_BACKUP_SEMANTICS (directories too);
  st_dev/st_ino from the volume serial and file index, so samefile works;
  lstat opens a symlink itself (FILE_FLAG_OPEN_REPARSE_POINT) and reports
  S_IFLNK. }
var
  H, FH: THandle;
  Info: BY_HANDLE_FILE_INFORMATION;
  FD: WIN32_FIND_DATAW;
  Attr, Flags: DWORD;
  IsLink: Boolean;
begin
  Mode := 0; Size := 0; Atime := 0; Mtime := 0; Dev := 0; Ino := 0;
  Result := False;
  IsLink := False;
  if not Follow then
  begin
    Attr := SH_GetFileAttributesW(PWideChar(UnicodeString(S)));
    if Attr = SH_INVALID_FILE_ATTRIBUTES then
      Exit;
    if (Attr and SH_FILE_ATTRIBUTE_REPARSE_POINT) <> 0 then
    begin
      FH := SH_FindFirstFileW(PWideChar(UnicodeString(S)), FD);
      if FH <> INVALID_HANDLE_VALUE then
      begin
        Windows.FindClose(FH);
        IsLink := FD.dwReserved0 = SH_IO_REPARSE_TAG_SYMLINK;
      end;
    end;
  end;
  Flags := SH_FILE_FLAG_BACKUP_SEMANTICS;
  if IsLink then
    Flags := Flags or SH_FILE_FLAG_OPEN_REPARSE_POINT;
  H := CreateFileW(PWideChar(UnicodeString(S)), SH_FILE_READ_ATTRIBUTES,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil,
    OPEN_EXISTING, Flags, 0);
  if H = INVALID_HANDLE_VALUE then
    Exit;
  try
    if not SH_GetFileInformationByHandle(H, Info) then
      Exit;
    { CPython attributes_to_mode }
    if (Info.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
      Mode := $4000 or $49
    else
      Mode := $8000;
    if (Info.dwFileAttributes and FILE_ATTRIBUTE_READONLY) <> 0 then
      Mode := Mode or $124
    else
      Mode := Mode or $1B6;
    if IsLink then
      Mode := (Mode and not UInt64($F000)) or $A000;
    Size := (UInt64(Info.nFileSizeHigh) shl 32) or
      UInt64(Info.nFileSizeLow);
    Dev := Info.dwVolumeSerialNumber;
    Ino := (UInt64(Info.nFileIndexHigh) shl 32) or
      UInt64(Info.nFileIndexLow);
    Atime := FileTimeToUnix(Info.ftLastAccessTime);
    Mtime := FileTimeToUnix(Info.ftLastWriteTime);
    Result := True;
  finally
    CloseHandle(H);
  end;
end;
{$ENDIF}

function IsDirFollow(const S: string): Boolean;
var
  Mode, Size, Dev, Ino: UInt64;
  A, M: Int64;
begin
  Result := StatInfo(S, True, Mode, Size, A, M, Dev, Ino) and
    ((Mode and $F000) = $4000);
end;

function IsLinkPath(const S: string): Boolean;
var
  Mode, Size, Dev, Ino: UInt64;
  A, M: Int64;
begin
  Result := StatInfo(S, False, Mode, Size, A, M, Dev, Ino) and
    ((Mode and $F000) = $A000);
end;

function SameFile(const A, B: string): Boolean;
var
  MA, MB, SA, SB, DA, DB, IA, IB: UInt64;
  TA, TB, TA2, TB2: Int64;
begin
  Result := False;
  if not StatInfo(A, True, MA, SA, TA, TA2, DA, IA) then
    Exit;
  if not StatInfo(B, True, MB, SB, TB, TB2, DB, IB) then
    Exit;
  Result := (DA = DB) and (IA = IB);
end;

{$IFNDEF WINDOWS}
procedure CopyFileBytes(const Src, Dst: string);
{ Direct syscalls so the errno captured for the error message is
  the one from the failing open/read/write, unclobbered by stream
  teardown during exception unwinding. }
var
  InFd, OutFd, N, W, Off: Integer;
  Buf: array[0..65535] of Byte;
  Msg: string;
begin
  InFd := BaseUnix.FpOpen(Src, BaseUnix.O_RDONLY);
  if InFd < 0 then
    raise EShutilError.Create(ErrMsg(Src));
  OutFd := BaseUnix.FpOpen(Dst,
    BaseUnix.O_WRONLY or BaseUnix.O_CREAT or BaseUnix.O_TRUNC, $1B6);
  if OutFd < 0 then
  begin
    Msg := ErrMsg(Dst);
    BaseUnix.FpClose(InFd);
    raise EShutilError.Create(Msg);
  end;
  try
    repeat
      N := BaseUnix.FpRead(InFd, @Buf[0], SizeOf(Buf));
      if N < 0 then
        raise EShutilError.Create(ErrMsg(Src));
      Off := 0;
      while Off < N do
      begin
        W := BaseUnix.FpWrite(OutFd, @Buf[Off], N - Off);
        if W < 0 then
          raise EShutilError.Create(ErrMsg(Dst));
        Inc(Off, W);
      end;
    until N = 0;
  finally
    BaseUnix.FpClose(InFd);
    BaseUnix.FpClose(OutFd);
  end;
end;
{$ELSE}
{ Win32 handles so the error is the one from the failing open, reported
  as CPython's open() does on Windows (C-runtime errno, CrtErrMsg).
  Opening a directory for writing fails with ERROR_ACCESS_DENIED, which is
  CPython's [Errno 13] for copyfile onto a directory. }
procedure CopyFileBytes(const Src, Dst: string);
var
  InH, OutH: THandle;
  Buf: array[0..65535] of Byte;
  N, W: DWORD;
begin
  InH := CreateFileW(PWideChar(UnicodeString(Src)), GENERIC_READ,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil,
    OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if InH = INVALID_HANDLE_VALUE then
    raise EShutilError.Create(CrtErrMsg(GetLastError, Src));
  try
    OutH := CreateFileW(PWideChar(UnicodeString(Dst)), GENERIC_WRITE, 0,
      nil, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
    if OutH = INVALID_HANDLE_VALUE then
      raise EShutilError.Create(CrtErrMsg(GetLastError, Dst));
    try
      repeat
        if not SH_ReadFile(InH, @Buf[0], SizeOf(Buf), N, nil) then
          raise EShutilError.Create(CrtErrMsg(GetLastError, Src));
        if N > 0 then
          if not SH_WriteFile(OutH, @Buf[0], N, W, nil) or (W <> N) then
            raise EShutilError.Create(CrtErrMsg(GetLastError, Dst));
      until N = 0;
    finally
      CloseHandle(OutH);
    end;
  finally
    CloseHandle(InH);
  end;
end;
{$ENDIF}

procedure CopyFile(const Src, Dst: string; FollowSymlinks: Boolean = True);
var
  Mode, Size, Dev, Ino: UInt64;
  A, M: Int64;
  Dest: string;
  Target: string;
  Buf: array[0..4095] of Byte;
  N: Integer;
begin
  try
    if SameFile(Src, Dst) then
      raise ESameFileError.Create(Format(
        '%s and %s are the same file', [ReprPath(Src), ReprPath(Dst)]));
    Dest := Dst;
    if (not FollowSymlinks) and StatInfo(Src, False, Mode, Size, A, M, Dev, Ino) and
      ((Mode and $F000) = $A000) then
    begin
      N := 0;
      {$IFNDEF WINDOWS}
      N := BaseUnix.FpReadlink(PChar(Src), PChar(@Buf[0]), SizeOf(Buf));
      {$ENDIF}
      if N > 0 then
      begin
        SetLength(Target, N);
        System.Move(Buf[0], Target[1], N);
        {$IFNDEF WINDOWS}
        if BaseUnix.FpSymlink(PChar(Target), PChar(Dest)) <> 0 then
          raise EShutilError.Create(ErrMsg(Dest));
        {$ELSE}
        CopyFileBytes(Src, Dest);
        {$ENDIF}
        Exit;
      end;
    end;
    CopyFileBytes(Src, Dest);
  except
    on E: ESameFileError do
      raise;
    on E: EShutilError do
      raise;
    on EFCreateError do
      raise EShutilError.Create(ErrMsg(Src));
    on EFOpenError do
      raise EShutilError.Create(ErrMsg(Src));
  end;
end;

procedure CopyMode(const Src, Dst: string; FollowSymlinks: Boolean = True);
var
  Mode, Size, Dev, Ino: UInt64;
  A, M: Int64;
begin
  if not StatInfo(Src, True, Mode, Size, A, M, Dev, Ino) then
    raise EShutilError.Create(ErrMsg(Src));
  {$IFNDEF WINDOWS}
  if BaseUnix.FpChmod(PChar(Dst), Mode and $FFF) <> 0 then
    raise EShutilError.Create(ErrMsg(Dst));
  {$ELSE}
  { Windows has no POSIX mode bits; copymode is a no-op there. }
  {$ENDIF}
  FollowSymlinks := FollowSymlinks;
end;

procedure CopyStat(const Src, Dst: string; FollowSymlinks: Boolean = True);
var
  Mode, Size, Dev, Ino: UInt64;
  A, M: Int64;
  {$IFNDEF WINDOWS}
  U: utimbuf;
  {$ENDIF}
begin
  CopyMode(Src, Dst, FollowSymlinks);
  if not StatInfo(Src, FollowSymlinks, Mode, Size, A, M, Dev, Ino) then
    raise EShutilError.Create(ErrMsg(Src));
  {$IFNDEF WINDOWS}
  U.actime := A;
  U.modtime := M;
  if BaseUnix.FpUtime(PChar(Dst), @U) <> 0 then
    raise EShutilError.Create(ErrMsg(Dst));
  {$ELSE}
  { M is UTC epoch seconds; FileSetDate takes local time. }
  FileSetDate(Dst, DateTimeToFileDate(UnixDateDelta + M / SecsPerDay
    - GetLocalTimeOffset / MinsPerDay));
  {$ENDIF}
end;

procedure Copy(const Src, Dst: string; FollowSymlinks: Boolean = True);
var
  Dest: string;
begin
  Dest := Dst;
  if DirectoryExists(Dst) then
    Dest := IncludeTrailingPathDelimiter(Dst) + ExtractFileName(Src);
  CopyFile(Src, Dest, FollowSymlinks);
  CopyMode(Src, Dest, FollowSymlinks);
end;

procedure Copy2(const Src, Dst: string; FollowSymlinks: Boolean = True);
var
  Dest: string;
begin
  Dest := Dst;
  if DirectoryExists(Dst) then
    Dest := IncludeTrailingPathDelimiter(Dst) + ExtractFileName(Src);
  CopyFile(Src, Dest, FollowSymlinks);
  CopyStat(Src, Dest, FollowSymlinks);
end;

procedure CopyTreeIgnore(const Src, Dst: string; Symlinks: Boolean;
  IgnoreFn: TIgnoreFunc; DirsExistOk: Boolean);
var
  Names, Ignored: TStringArray;
  I, J: Integer;
  SPath, DPath: string;
  Mode, Size, Dev, Ino: UInt64;
  A, M: Int64;
  IsLink: Boolean;
  Listed: Boolean;
  LinkText: string;
  Buf: array[0..4095] of Byte;
  N: Integer;

  function IsIgnored(const N: string): Boolean;
  var
    K: Integer;
  begin
    Result := False;
    for K := 0 to High(Ignored) do
      if Ignored[K] = N then
        Exit(True);
  end;

begin
  { CPython copytree: os.scandir(src), then os.makedirs(dst). On Windows
    those report Win32 errors ([WinError 3/267/183]). }
  if not StatInfo(Src, True, Mode, Size, A, M, Dev, Ino) then
    {$IFDEF WINDOWS}
    raise EShutilError.Create(WinErrMsg(SH_ERROR_PATH_NOT_FOUND, Src));
    {$ELSE}
    raise EShutilError.Create(ErrMsg(Src));
    {$ENDIF}
  if (Mode and $F000) <> $4000 then
    {$IFDEF WINDOWS}
    raise EShutilError.Create(WinErrMsg(SH_ERROR_DIRECTORY, Src));
    {$ELSE}
    raise EShutilError.Create(Format(
      '[Errno 20] Not a directory: %s', [ReprPath(Src)]));
    {$ENDIF}
  if DirectoryExists(Dst) then
  begin
    if not DirsExistOk then
      {$IFDEF WINDOWS}
      raise EShutilError.Create(WinErrMsg(SH_ERROR_ALREADY_EXISTS, Dst));
      {$ELSE}
      raise EShutilError.Create(Format(
        '[Errno 17] File exists: %s', [ReprPath(Dst)]));
      {$ENDIF}
  end
  else
  begin
    PathMkDir(PathCreate(Dst), True, False);
  end;
  Names := PathIterDir(PathCreate(Src));
  Ignored := nil;
  if Assigned(IgnoreFn) then
    Ignored := IgnoreFn(Src, Names);
  for I := 0 to High(Names) do
  begin
    if IsIgnored(Names[I]) then
      Continue;
    SPath := IncludeTrailingPathDelimiter(Src) + Names[I];
    DPath := IncludeTrailingPathDelimiter(Dst) + Names[I];
    IsLink := StatInfo(SPath, False, Mode, Size, A, M, Dev, Ino) and
      ((Mode and $F000) = $A000);
    if IsLink and Symlinks then
    begin
      LinkText := '';
      {$IFNDEF WINDOWS}
      N := BaseUnix.FpReadlink(PChar(SPath), PChar(@Buf[0]), SizeOf(Buf));
      if N > 0 then
      begin
        SetLength(LinkText, N);
        System.Move(Buf[0], LinkText[1], N);
      end;
      if (LinkText <> '') and
        (BaseUnix.FpSymlink(PChar(LinkText), PChar(DPath)) <> 0) then
        raise EShutilError.Create(ErrMsg(DPath));
      {$ENDIF}
      Continue;
    end;
    Listed := StatInfo(SPath, True, Mode, Size, A, M, Dev, Ino);
    if Listed and ((Mode and $F000) = $4000) then
      CopyTreeIgnore(SPath, DPath, Symlinks, IgnoreFn, DirsExistOk)
    else
      Copy2(SPath, DPath, Symlinks);
    J := I;
  end;
  CopyStat(Src, Dst, Symlinks);
end;

procedure CopyTree(const Src, Dst: string; Symlinks: Boolean = False;
  DirsExistOk: Boolean = False);
begin
  CopyTreeIgnore(Src, Dst, Symlinks, nil, DirsExistOk);
end;

procedure RmTree(const Path: string; IgnoreErrors: Boolean = False);
var
  Mode, Size, Dev, Ino: UInt64;
  A, M: Int64;
  Names: TStringArray;
  I: Integer;
  Child: string;

  procedure Fail(const Msg: string);
  begin
    if IgnoreErrors then
      Exit;
    raise EShutilError.Create(Msg);
  end;

begin
  if IsLinkPath(Path) then
  begin
    if IgnoreErrors then
      Exit;
    raise EShutilError.Create(Format(
      '[Errno None] None: %s', [ReprPath(Path)]));
  end;
  { CPython rmtree scans with os.scandir: Win32 errors on Windows. }
  if not StatInfo(Path, True, Mode, Size, A, M, Dev, Ino) then
  begin
    {$IFDEF WINDOWS}
    Fail(WinErrMsg(SH_ERROR_PATH_NOT_FOUND, Path));
    {$ELSE}
    Fail(Format('[Errno 2] No such file or directory: %s',
      [ReprPath(Path)]));
    {$ENDIF}
    Exit;
  end;
  if (Mode and $F000) <> $4000 then
  begin
    {$IFDEF WINDOWS}
    Fail(WinErrMsg(SH_ERROR_DIRECTORY, Path));
    {$ELSE}
    Fail(Format('[Errno 20] Not a directory: %s', [ReprPath(Path)]));
    {$ENDIF}
    Exit;
  end;
  Names := PathIterDir(PathCreate(Path));
  for I := 0 to High(Names) do
  begin
    Child := IncludeTrailingPathDelimiter(Path) + Names[I];
    if IsDirFollow(Child) and not IsLinkPath(Child) then
      RmTree(Child, IgnoreErrors)
    else
    begin
      try
        PathUnlink(PathCreate(Child));
      except
        on E: EPathLibError do
          if not IgnoreErrors then
            raise EShutilError.Create(E.Message);
      end;
    end;
  end;
  try
    PathRmDir(PathCreate(Path));
  except
    on E: EPathLibError do
      if not IgnoreErrors then
        raise EShutilError.Create(E.Message);
  end;
end;

procedure Move(const Src, Dst: string);
var
  Dest: string;
  IsDir: Boolean;
begin
  Dest := Dst;
  if DirectoryExists(Dst) then
    Dest := IncludeTrailingPathDelimiter(Dst) + ExtractFileName(Src);
  if SameFile(Src, Dest) then
    Exit;
  if RenameFile(Src, Dest) then
    Exit;
  IsDir := IsDirFollow(Src);
  if IsDir then
  begin
    CopyTree(Src, Dest, False, True);
    RmTree(Src, False);
  end
  else
  begin
    Copy2(Src, Dest, True);
    PathUnlink(PathCreate(Src));
  end;
end;

function Which(const Cmd: string; PathEnv: string = ''): string;
{$IFDEF WINDOWS}
{ CPython 3.12 shutil.which on Windows: PATH split on ';', the current
  directory searched first, and every PATHEXT extension tried; the bare
  name is tried first only if it already ends in a PATHEXT extension
  (gh-109590), otherwise last. 'Executable' means it exists and is not a
  directory (os.access X_OK checks only existence on Windows). }
const
  DefaultPathExt = '.COM;.EXE;.BAT;.CMD;.VBS;.JS;.WS;.MSC';
var
  SearchPath, PathExt, Dir, Key, Candidate, Ext: string;
  Dirs, Exts, Files, Seen: TStringArray;
  I, J, K: Integer;
  Mode, Size, Dev, Ino: UInt64;
  A, M: Int64;
  HasExt, Dup: Boolean;

  function IsRunnable(const P: string): Boolean;
  begin
    Result := StatInfo(P, True, Mode, Size, A, M, Dev, Ino) and
      ((Mode and $F000) <> $4000);
  end;

  function JoinWin(const D, F: string): string;
  begin
    if (D <> '') and (D[Length(D)] in ['\', '/', ':']) then
      Result := D + F
    else if D = '' then
      Result := F
    else
      Result := D + '\' + F;
  end;

begin
  Result := '';
  if (Pos('/', Cmd) > 0) or (Pos('\', Cmd) > 0) then
  begin
    if IsRunnable(Cmd) then
      Exit(Cmd);
    Exit('');
  end;
  PathExt := SysUtils.GetEnvironmentVariable('PATHEXT');
  if PathExt = '' then
    PathExt := DefaultPathExt;
  Exts := nil;
  for Ext in SplitString(PathExt, ';') do
    if Ext <> '' then
    begin
      SetLength(Exts, Length(Exts) + 1);
      Exts[High(Exts)] := Ext;
    end;
  HasExt := False;
  for Ext in Exts do
    if UpperCase(ExtractFileExt(Cmd)) = UpperCase(Ext) then
      HasExt := True;
  Files := nil;
  if HasExt then
  begin
    SetLength(Files, 1);
    Files[0] := Cmd;
  end;
  for Ext in Exts do
  begin
    SetLength(Files, Length(Files) + 1);
    Files[High(Files)] := Cmd + Ext;
  end;
  if not HasExt then
  begin
    SetLength(Files, Length(Files) + 1);
    Files[High(Files)] := Cmd;
  end;
  SearchPath := PathEnv;
  if SearchPath = '' then
    SearchPath := SysUtils.GetEnvironmentVariable('PATH');
  Dirs := nil;
  SetLength(Dirs, 1);
  Dirs[0] := '.';
  for Dir in SplitString(SearchPath, ';') do
  begin
    SetLength(Dirs, Length(Dirs) + 1);
    Dirs[High(Dirs)] := Dir;
  end;
  Seen := nil;
  for I := 0 to High(Dirs) do
  begin
    Key := LowerCase(StringReplace(Dirs[I], '/', '\', [rfReplaceAll]));
    Dup := False;
    for K := 0 to High(Seen) do
      if Seen[K] = Key then
        Dup := True;
    if Dup then
      Continue;
    SetLength(Seen, Length(Seen) + 1);
    Seen[High(Seen)] := Key;
    for J := 0 to High(Files) do
    begin
      Candidate := JoinWin(Dirs[I], Files[J]);
      if IsRunnable(Candidate) then
        Exit(Candidate);
    end;
  end;
end;
{$ELSE}
var
  SearchPath, Dir: string;
  Parts: TStringArray;
  I: Integer;
  Candidate: string;
  Mode, Size, Dev, Ino: UInt64;
  A, M: Int64;
begin
  Result := '';
  if Pos('/', Cmd) > 0 then
  begin
    if StatInfo(Cmd, True, Mode, Size, A, M, Dev, Ino) and
      ((Mode and $F000) <> $4000) then
    begin
      {$IFNDEF WINDOWS}
      if BaseUnix.FpAccess(PChar(Cmd), 1) = 0 then
        Exit(Cmd);
      {$ELSE}
      Exit(Cmd);
      {$ENDIF}
    end;
    Exit('');
  end;
  SearchPath := PathEnv;
  if SearchPath = '' then
    SearchPath := SysUtils.GetEnvironmentVariable('PATH');
  Parts := SplitString(SearchPath, ':');
  for I := 0 to High(Parts) do
  begin
    Dir := Parts[I];
    if Dir = '' then
      Dir := '.';
    Candidate := IncludeTrailingPathDelimiter(Dir) + Cmd;
    if StatInfo(Candidate, True, Mode, Size, A, M, Dev, Ino) and
      ((Mode and $F000) <> $4000) then
    begin
      {$IFNDEF WINDOWS}
      if BaseUnix.FpAccess(PChar(Candidate), 1) = 0 then
        Exit(Candidate);
      {$ELSE}
      Exit(Candidate);
      {$ENDIF}
    end;
  end;
end;
{$ENDIF}

{$IFDEF UNIX}
function libc_statvfs(Path: PChar; Buf: Pointer): Integer;
  cdecl; external 'c' name 'statvfs';
{$ENDIF}

function ReadU64At(const Buf: array of Byte; Off: Integer): UInt64;
var
  I: Integer;
begin
  Result := 0;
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
  BSize, FrSize, Blocks, BFree, BAvail, Mode, Size, Dev, Ino: UInt64;
  Atime, Mtime: Int64;
{$ELSE}
{$IFDEF WINDOWS}
var
  FreeToCaller, Total, TotalFree: QWord;
  Err: DWORD;
{$ENDIF}
{$ENDIF}
begin
  {$IFDEF UNIX}
  { Pre-check existence: libc statvfs sets the C errno, which
    FpGetErrno does not observe on Linux (probed in CI: stale
    errno 13 instead of 2). CPython raises FileNotFoundError
    for a missing path via os.statvfs. }
  if not StatInfo(Path, True, Mode, Size, Atime, Mtime, Dev, Ino) then
    raise EShutilError.Create(Format(
      '[Errno 2] No such file or directory: %s', [ReprPath(Path)]));
  FillChar(Buf, SizeOf(Buf), 0);
  if libc_statvfs(PChar(Path), @Buf[0]) <> 0 then
    raise EShutilError.Create(ErrMsg(Path));
  BSize := ReadU64At(Buf, 0);
  FrSize := ReadU64At(Buf, 8);
  {$IFDEF DARWIN}
  { Darwin statvfs: f_blocks/f_bfree/f_bavail are 32-bit (fsblkcnt_t
    is unsigned int there; unsigned long on Linux/glibc). }
  Blocks := ReadU32At(Buf, 16);
  BFree := ReadU32At(Buf, 20);
  BAvail := ReadU32At(Buf, 24);
  {$ELSE}
  Blocks := ReadU64At(Buf, 16);
  BFree := ReadU64At(Buf, 24);
  BAvail := ReadU64At(Buf, 32);
  {$ENDIF}
  if FrSize = 0 then
    FrSize := BSize;
  { CPython shutil.disk_usage (POSIX): free = f_bavail * f_frsize,
    used = (f_blocks - f_bfree) * f_frsize. }
  Result.Total := Int64(Blocks * FrSize);
  Result.Free := Int64(BAvail * FrSize);
  Result.Used := Int64((Blocks - BFree) * FrSize);
  {$ELSE}
  {$IFDEF WINDOWS}
  { CPython nt._getdiskusage: GetDiskFreeSpaceExW; free is the space
    available to the caller and used = total - free. The error carries
    no filename ([WinError 3] ...). }
  if not SH_GetDiskFreeSpaceExW(PWideChar(UnicodeString(Path)),
    FreeToCaller, Total, TotalFree) then
  begin
    Err := GetLastError;
    raise EShutilError.Create(Format('[WinError %d] %s',
      [Err, WinErrorText(Err)]));
  end;
  Result.Total := Int64(Total);
  Result.Free := Int64(FreeToCaller);
  Result.Used := Int64(Total - FreeToCaller);
  {$ELSE}
  raise EShutilError.Create('disk_usage is not supported on this platform');
  {$ENDIF}
  {$ENDIF}
end;

end.
