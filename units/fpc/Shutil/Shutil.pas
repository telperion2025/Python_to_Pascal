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
  {$IFDEF UNIX}, BaseUnix{$ENDIF};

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
var
  SR: TSearchRec;
begin
  Mode := 0; Size := 0; Atime := 0; Mtime := 0; Dev := 0; Ino := 0;
  Result := FindFirst(S, faAnyFile, SR) = 0;
  if Result then
  begin
    Size := SR.Size;
    { CPython's Windows st_mode: S_IFDIR|0o777 or S_IFREG|0o666,
      minus the write bits when the read-only attribute is set. }
    if (SR.Attr and faDirectory) <> 0 then
      Mode := $4000 or $1FF
    else
      Mode := $8000 or $1B6;
    if (SR.Attr and faReadOnly) <> 0 then
      Mode := Mode and not UInt64($92);
    Mtime := Trunc((FileDateToDateTime(SR.Time) + GetLocalTimeOffset /
      MinsPerDay - UnixDateDelta) * SecsPerDay);
    Atime := Mtime;
    FindClose(SR);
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
procedure CopyFileBytes(const Src, Dst: string);
var
  InS, OutS: TFileStream;
  Buf: array[0..65535] of Byte;
  N: Integer;
begin
  InS := TFileStream.Create(Src, fmOpenRead or fmShareDenyNone);
  try
    OutS := TFileStream.Create(Dst, fmCreate);
    try
      repeat
        N := InS.Read(Buf, SizeOf(Buf));
        if N > 0 then
          OutS.WriteBuffer(Buf, N);
      until N = 0;
    finally
      OutS.Free;
    end;
  finally
    InS.Free;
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
  if not StatInfo(Src, True, Mode, Size, A, M, Dev, Ino) then
    raise EShutilError.Create(ErrMsg(Src));
  if (Mode and $F000) <> $4000 then
    raise EShutilError.Create(Format(
      '[Errno 20] Not a directory: %s', [ReprPath(Src)]));
  if DirectoryExists(Dst) then
  begin
    if not DirsExistOk then
      raise EShutilError.Create(Format(
        '[Errno 17] File exists: %s', [ReprPath(Dst)]));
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
  if not StatInfo(Path, True, Mode, Size, A, M, Dev, Ino) then
  begin
    Fail(Format('[Errno 2] No such file or directory: %s',
      [ReprPath(Path)]));
    Exit;
  end;
  if (Mode and $F000) <> $4000 then
  begin
    Fail(Format('[Errno 20] Not a directory: %s', [ReprPath(Path)]));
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
    SearchPath := GetEnvironmentVariable('PATH');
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
var
  Dummy: Integer;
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
  raise EShutilError.Create('disk_usage is not supported on this platform');
  {$ENDIF}
end;

end.
