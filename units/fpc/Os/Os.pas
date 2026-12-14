unit Os;

{ Os - Pascal port of a scoped subset of CPython 3.12
  Lib/os.py (the posix surface): environment access over
  libc environ, process ids, working directory, mkdir /
  rmdir / remove / rename / link / symlink / readlink,
  listdir/scandir, access(), fd-level open/read/write/
  lseek/close, urandom, cpu_count and times.

  Errors raise EOsOSError whose message renders like
  CPython's OSError ('[Errno n] message: path' with the
  path repr'd; the Errno field carries the errno).

  Documented gaps:
  - No fork/exec/wait, pipes-as-processes, spawn, system/
    popen, path-like bytes variants (everything is str),
    walk/topdown (use listdir), or the Windows surface.
  - OsTimes elapsed is CLOCK_MONOTONIC seconds (as in
    CPython); user/system times derive from libc times()
    with sysconf(_SC_CLK_TCK) tick conversion.
  - Environ keys/values may not contain NUL (libc limits,
    as in CPython).
  - Text is byte strings (UTF-8 assumed for str). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EOsOSError = class(Exception)
  public
    ErrCode: Integer;
    constructor Create(ErrNo: Integer;
      const Msg, Path: string);
  end;
  EOsValueError = class(Exception);
  EOsKeyError = class(Exception)
  public
    Key: string;
    constructor CreateKey(const K: string);
  end;

const
  OsSep = '/';
  OsPathSep = ':';
  OsLinesep = #10;
  OsCurDir = '.';
  OsParDir = '..';
  OsAltSep = '';
  OsDevNull = '/dev/null';
  OsName = 'posix';

  F_OK = 0;
  X_OK = 1;
  W_OK = 2;
  R_OK = 4;

  SEEK_SET = 0;
  SEEK_CUR = 1;
  SEEK_END = 2;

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
{$else}
  O_RDONLY = 0;
  O_WRONLY = 1;
  O_RDWR = 2;
  O_APPEND = $400;
  O_CREAT = $40;
  O_EXCL = $80;
  O_TRUNC = $200;
  O_DIRECTORY = $10000;
  O_NOFOLLOW = $20000;
  O_NONBLOCK = $800;
  O_SYNC = $101000;
{$endif}

function OsGetenv(const Key: string;
  const Default: string = ''): string;
function OsGetenvHas(const Key: string;
  out Value: string): Boolean;

type
  TOsEnviron = class
  public
    function Get(const Key: string;
      const Default: string = ''): string;
    function GetHas(const Key: string;
      out Value: string): Boolean;
    procedure SetEnv(const Key, Value: string);
    procedure DelEnv(const Key: string);
    function Contains(const Key: string): Boolean;
    function Keys: TStringArray;
    procedure ClearEnviron;
  end;

var
  OsEnviron: TOsEnviron;

function OsGetcwd: string;
procedure OsChdir(const Path: string);
procedure OsMkdir(const Path: string;
  Mode: Integer = $1FF);
procedure OsRmdir(const Path: string);
procedure OsRemove(const Path: string);
procedure OsRename(const Src, Dst: string);
procedure OsReplace(const Src, Dst: string);
procedure OsLink(const Src, Dst: string);
procedure OsSymlink(const Target, Path: string);
function OsReadlink(const Path: string): string;
type
  TScandirEntry = record
    Name: string;
    Path: string;
    Ino: Int64;
  end;
  TScandirEntryArray = array of TScandirEntry;

function OsListdir(const Path: string = '.'): TStringArray;
function OsScandir(const Path: string = '.'): TScandirEntryArray;

function OsScandirIsFile(const E: TScandirEntry;
  FollowLinks: Boolean = True): Boolean;
function OsScandirIsDir(const E: TScandirEntry;
  FollowLinks: Boolean = True): Boolean;
function OsScandirIsSymlink(const E: TScandirEntry): Boolean;

function OsAccess(const Path: string; Mode: Integer): Boolean;
function OsGetpid: Integer;
function OsGetppid: Integer;
function OsGetuid: Integer;
function OsGeteuid: Integer;
function OsGetgid: Integer;
function OsGetegid: Integer;
function OsCpuCount: Integer;
function OsUrandom(Count: Integer): TByteArray;

type
  TOsTimes = record
    User: Double;
    System: Double;
    ChildrenUser: Double;
    ChildrenSystem: Double;
    Elapsed: Double;
  end;

function OsTimes: TOsTimes;

function OsOpen(const Path: string;
  Flags: Integer; Mode: Integer = $1B6): Integer;
function OsRead(Fd: Integer; Count: Integer): TByteArray;
function OsWrite(Fd: Integer; const Data: TByteArray): Integer;
function OsClose(Fd: Integer): Boolean;
function OsLseek(Fd: Integer; Offset: Int64;
  Whence: Integer): Int64;

implementation

uses
  BaseUnix, StringX, Stat;

{ ---- error rendering ---- }

var
  libc_environ_var: PPChar; external 'c' name 'environ';

function libc_strerror_o(ErrNum: Integer): PChar; cdecl;
  external 'c' name 'strerror';
function libc_getenv_o(Name: PChar): PChar; cdecl;
  external 'c' name 'getenv';
function libc_setenv_o(Name, Value: PChar;
  Overwrite: Integer): Integer; cdecl;
  external 'c' name 'setenv';
function libc_unsetenv_o(Name: PChar): Integer; cdecl;
  external 'c' name 'unsetenv';
function libc_getcwd_o(Buf: PChar; Size: Integer): PChar; cdecl;
  external 'c' name 'getcwd';
function libc_open_o(Path: PChar; Flags: Integer;
  Mode: Integer): Integer; cdecl;
  external 'c' name 'open';
function libc_read_o(Fd: Integer; Buf: Pointer;
  Count: Integer): Integer; cdecl;
  external 'c' name 'read';
function libc_write_o(Fd: Integer; const Buf: Pointer;
  Count: Integer): Integer; cdecl;
  external 'c' name 'write';
function libc_close_o(Fd: Integer): Integer; cdecl;
  external 'c' name 'close';
function libc_lseek_o(Fd: Integer; Offset: Int64;
  Whence: Integer): Int64; cdecl;
  external 'c' name 'lseek';
function libc_getpid_o: Integer; cdecl;
  external 'c' name 'getpid';
function libc_getuid_o: Integer; cdecl;
  external 'c' name 'getuid';
function libc_geteuid_o: Integer; cdecl;
  external 'c' name 'geteuid';
function libc_getgid_o: Integer; cdecl;
  external 'c' name 'getgid';
function libc_getegid_o: Integer; cdecl;
  external 'c' name 'getegid';
function libc_sysconf_o(Name: Integer): Int64; cdecl;
  external 'c' name 'sysconf';
function libc_time_o(T: Pointer): Int64; cdecl;
  external 'c' name 'time';
function libc_times_o(Buf: Pointer): Int64; cdecl;
  external 'c' name 'times';

constructor EOsOSError.Create(ErrNo: Integer;
  const Msg, Path: string);
begin
  inherited Create('');
  ErrCode := ErrNo;
  if Path = '' then
    Message := Format('[Errno %d] %s', [ErrNo, Msg])
  else
    Message := Format('[Errno %d] %s: %s',
      [ErrNo, Msg, PythonReprStr(Path)]);
end;

constructor EOsKeyError.CreateKey(const K: string);
begin
  Key := K;
  inherited Create(PythonReprStr(K));
end;

function RaiseOSError(const Path: string): EOsOSError;
var
  ErrNo: Integer;
  ErrMsg: string;
begin
  ErrNo := FpGetErrNo;
  ErrMsg := StrPas(libc_strerror_o(ErrNo));
  Result := EOsOSError.Create(ErrNo, ErrMsg, Path);
end;

{ ---- environ ---- }

function OsGetenvHas(const Key: string;
  out Value: string): Boolean;
var
  P: PChar;
begin
  P := libc_getenv_o(PChar(Key));
  if P = nil then
  begin
    Value := '';
    Exit(False);
  end;
  Value := StrPas(P);
  Result := True;
end;

function OsGetenv(const Key: string;
  const Default: string = ''): string;
begin
  if not OsGetenvHas(Key, Result) then
    Result := Default;
end;

function TOsEnviron.Get(const Key: string;
  const Default: string = ''): string;
begin
  Result := OsGetenv(Key, Default);
end;

function TOsEnviron.GetHas(const Key: string;
  out Value: string): Boolean;
begin
  Result := OsGetenvHas(Key, Value);
end;

procedure TOsEnviron.SetEnv(const Key, Value: string);
begin
  if Key = '' then
    raise EOsOSError.Create(22, 'Invalid argument', '');
  if Pos('=', Key) > 0 then
    raise EOsValueError.Create(
      'illegal environment variable name');
  libc_setenv_o(PChar(Key), PChar(Value), 1);
end;

procedure TOsEnviron.DelEnv(const Key: string);
var
  V: string;
begin
  if not OsGetenvHas(Key, V) then
    raise EOsKeyError.CreateKey(Key);
  libc_unsetenv_o(PChar(Key));
end;

function TOsEnviron.Contains(const Key: string): Boolean;
var
  V: string;
begin
  Result := OsGetenvHas(Key, V);
end;

function TOsEnviron.Keys: TStringArray;
var
  Arr: PPChar;
  S: string;
  I: Integer;
begin
  Result := nil;
  Arr := libc_environ_var;
  I := 0;
  while Arr[I] <> nil do
  begin
    S := StrPas(Arr[I]);
    if Pos('=', S) > 0 then
    begin
      SetLength(Result, System.Length(Result) + 1);
      Result[High(Result)] :=
        Copy(S, 1, Pos('=', S) - 1);
    end;
    Inc(I);
  end;
end;

procedure TOsEnviron.ClearEnviron;
var
  KS: TStringArray;
  I: Integer;
begin
  KS := Keys;
  for I := 0 to High(KS) do
    libc_unsetenv_o(PChar(KS[I]));
end;

{ ---- cwd / dirs / files ---- }

function OsGetcwd: string;
var
  Buf: array[0..4095] of Char;
  P: PChar;
begin
  P := libc_getcwd_o(@Buf[0], System.Length(Buf));
  if P = nil then
    raise RaiseOSError('');
  Result := StrPas(P);
end;

procedure OsChdir(const Path: string);
begin
  if FpChdir(PChar(Path)) <> 0 then
    raise RaiseOSError(Path);
end;

procedure OsMkdir(const Path: string;
  Mode: Integer = $1FF);
begin
  if FpMkdir(PChar(Path), Mode) <> 0 then
    raise RaiseOSError(Path);
end;

procedure OsRmdir(const Path: string);
begin
  if FpRmdir(PChar(Path)) <> 0 then
    raise RaiseOSError(Path);
end;

procedure OsRemove(const Path: string);
begin
  if FpUnlink(PChar(Path)) <> 0 then
    raise RaiseOSError(Path);
end;

procedure OsRename(const Src, Dst: string);
begin
  if FpRename(PChar(Src), PChar(Dst)) <> 0 then
    raise RaiseOSError(Src);
end;

procedure OsReplace(const Src, Dst: string);
begin
  OsRename(Src, Dst);
end;

procedure OsLink(const Src, Dst: string);
begin
  if FpLink(PChar(Src), PChar(Dst)) <> 0 then
    raise RaiseOSError(Src);
end;

procedure OsSymlink(const Target, Path: string);
begin
  if FpSymlink(PChar(Target), PChar(Path)) <> 0 then
    raise RaiseOSError(Path);
end;

function OsReadlink(const Path: string): string;
var
  Buf: array[0..4095] of Char;
  N: Integer;
begin
  N := FpReadlink(PChar(Path), @Buf[0], System.Length(Buf));
  if N < 0 then
    raise RaiseOSError(Path);
  SetLength(Result, N);
  Move(Buf[0], Result[1], N);
end;

function OsListdir(const Path: string = '.'): TStringArray;
var
  Dir: PDir;
  Ent: PDirEnt;
  Name: string;
begin
  Result := nil;
  Dir := FpOpendir(PChar(Path));
  if Dir = nil then
    raise RaiseOSError(Path);
  try
    while True do
    begin
{$IFDEF LINUX}
      Ent := FpReaddir(Dir^);
{$ELSE}
      Ent := FpReaddir(Dir);
{$ENDIF}
      if Ent = nil then
        Break;
      Name := StrPas(@Ent^.d_name[0]);
      if (Name = '.') or (Name = '..') then
        Continue;
      SetLength(Result, System.Length(Result) + 1);
      Result[High(Result)] := Name;
    end;
  finally
{$IFDEF LINUX}
    FpClosedir(Dir^);
{$ELSE}
    FpClosedir(Dir);
{$ENDIF}
  end;
end;

function OsScandir(const Path: string = '.'): TScandirEntryArray;
var
  Dir: PDir;
  Ent: PDirEnt;
  Name, JoinBase: string;
begin
  Result := nil;
  Dir := FpOpendir(PChar(Path));
  if Dir = nil then
    raise RaiseOSError(Path);
  try
    while True do
    begin
{$IFDEF LINUX}
      Ent := FpReaddir(Dir^);
{$ELSE}
      Ent := FpReaddir(Dir);
{$ENDIF}
      if Ent = nil then
        Break;
      Name := StrPas(@Ent^.d_name[0]);
      if (Name = '.') or (Name = '..') then
        Continue;
      SetLength(Result, System.Length(Result) + 1);
      Result[High(Result)].Name := Name;
      if Path = '.' then
        JoinBase := Name
      else if (System.Length(Path) > 0) and
        (Path[System.Length(Path)] = '/') then
        JoinBase := Path + Name
      else
        JoinBase := Path + '/' + Name;
      Result[High(Result)].Path := JoinBase;
      Result[High(Result)].Ino := Ent^.d_fileno;
    end;
  finally
{$IFDEF LINUX}
    FpClosedir(Dir^);
{$ELSE}
    FpClosedir(Dir);
{$ENDIF}
  end;
end;

function OsScandirIsFile(const E: TScandirEntry;
  FollowLinks: Boolean = True): Boolean;
var
  V: TStatResult;
begin
  try
    V := StatFile(E.Path, FollowLinks);
  except
    Exit(False);
  end;
  Result := StatIsReg(Integer(V.Mode));
end;

function OsScandirIsDir(const E: TScandirEntry;
  FollowLinks: Boolean = True): Boolean;
var
  V: TStatResult;
begin
  try
    V := StatFile(E.Path, FollowLinks);
  except
    Exit(False);
  end;
  Result := StatIsDir(Integer(V.Mode));
end;

function OsScandirIsSymlink(const E: TScandirEntry): Boolean;
var
  V: TStatResult;
begin
  try
    V := StatFile(E.Path, False);
  except
    Exit(False);
  end;
  Result := StatIsLnk(Integer(V.Mode));
end;

function OsAccess(const Path: string; Mode: Integer): Boolean;
begin
  Result := FpAccess(PChar(Path), Mode) = 0;
end;

function OsGetpid: Integer;
begin
  Result := libc_getpid_o;
end;

function OsGetppid: Integer;
begin
  Result := FpGetppid;
end;

function OsGetuid: Integer;
begin
  Result := libc_getuid_o;
end;

function OsGeteuid: Integer;
begin
  Result := libc_geteuid_o;
end;

function OsGetgid: Integer;
begin
  Result := libc_getgid_o;
end;

function OsGetegid: Integer;
begin
  Result := libc_getegid_o;
end;

function OsCpuCount: Integer;
var
  V: Int64;
begin
{$ifdef darwin}
  V := libc_sysconf_o(58);
{$else}
  V := libc_sysconf_o(84);
{$endif}
  if V <= 0 then
    Result := 0
  else
    Result := Integer(V);
end;

function OsUrandom(Count: Integer): TByteArray;
var
  FS: TFileStream;
  Got: Integer;
begin
  Result := nil;
  if Count <= 0 then
    Exit;
  SetLength(Result, Count);
  FS := TFileStream.Create('/dev/urandom',
    fmOpenRead or fmShareDenyNone);
  try
    Got := 0;
    while Got < Count do
    begin
      FS.Seek(Got, soFromBeginning);
      Inc(Got, FS.Read(Result[Got], Count - Got));
    end;
  finally
    FS.Free;
  end;
end;

type
  TTms = record
    Utime: Int64;
    Stime: Int64;
    Cutime: Int64;
    Cstime: Int64;
  end;

var
  GOsStartUnix: Int64 = 0;

function libc_clock_gettime_o(Clk: Integer;
  TS: Pointer): Integer; cdecl;
  external 'c' name 'clock_gettime';

type
  TTimespecO = record
    Sec: Int64;
    Nsec: Int64;
  end;

function OsTimes: TOsTimes;
var
  T: TTms;
  Ticks: Int64;
  TS: TTimespecO;
begin
  Ticks := libc_sysconf_o(2);
  if Ticks <= 0 then
    Ticks := 100;
  libc_times_o(@T);
  Result.User := Double(T.Utime) / Double(Ticks);
  Result.System := Double(T.Stime) / Double(Ticks);
  Result.ChildrenUser := Double(T.Cutime) / Double(Ticks);
  Result.ChildrenSystem := Double(T.Cstime) / Double(Ticks);
{$ifdef darwin}
  if libc_clock_gettime_o(6, @TS) <> 0 then
{$else}
  if libc_clock_gettime_o(1, @TS) <> 0 then
{$endif}
    TS.Sec := 0;
  Result.Elapsed := Double(TS.Sec) +
    Double(TS.Nsec) * 1.0E-9;
end;

function OsOpen(const Path: string;
  Flags: Integer; Mode: Integer = $1B6): Integer;
begin
  Result := libc_open_o(PChar(Path), Flags, Mode);
  if Result < 0 then
    raise RaiseOSError(Path);
end;

function OsRead(Fd: Integer; Count: Integer): TByteArray;
var
  N: Integer;
begin
  Result := nil;
  if Count <= 0 then
    Exit;
  SetLength(Result, Count);
  N := libc_read_o(Fd, @Result[0], Count);
  if N < 0 then
  begin
    Result := nil;
    raise EOsOSError.Create(FpGetErrNo,
      StrPas(libc_strerror_o(FpGetErrNo)), '');
  end;
  SetLength(Result, N);
end;

function OsWrite(Fd: Integer;
  const Data: TByteArray): Integer;
begin
  if System.Length(Data) = 0 then
    Exit(0);
  Result := libc_write_o(Fd, @Data[0], System.Length(Data));
  if Result < 0 then
    raise EOsOSError.Create(FpGetErrNo,
      StrPas(libc_strerror_o(FpGetErrNo)), '');
end;

function OsClose(Fd: Integer): Boolean;
begin
  Result := libc_close_o(Fd) = 0;
end;

function OsLseek(Fd: Integer; Offset: Int64;
  Whence: Integer): Int64;
begin
  Result := libc_lseek_o(Fd, Offset, Whence);
  if Result < 0 then
    raise EOsOSError.Create(FpGetErrNo,
      StrPas(libc_strerror_o(FpGetErrNo)), '');
end;

initialization
  OsEnviron := TOsEnviron.Create;
  GOsStartUnix := libc_time_o(nil);

end.
