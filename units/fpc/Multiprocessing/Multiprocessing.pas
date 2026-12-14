unit Multiprocessing;

{ Multiprocessing - Pascal port of CPython 3.12
  Lib/multiprocessing (context/process/connection subset)
  over POSIX fork(2).

  Deviations:
  - Only the 'fork' start method is available (POSIX);
    'spawn'/'forkserver' contexts raise ProcessError,
    and the module default method is 'fork' (CPython
    defaults to 'spawn' on macOS).
  - Process targets are objfpc method pointers taking
    TStringArray args (CPython targets are picklable
    callables taking arbitrary args; fork passes the
    object graph by memory copy, not pickle).
  - Connection.Send/Recv carry Pickle TPickleValue
    payloads (CPython arbitrary picklable objects).
  - Listener/Client (socket connections), Pool,
    Manager, JoinableQueue, sharedctypes, reduction
    registration and spawn/forkserver bootstrapping
    are not ported. Queue/SimpleQueue are ported with
    an in-process feeder thread and semaphore accounting
    (counts diverge after fork; multi-producer frame
    interleaving across processes is not locked).
  - Daemonic-process exit termination (atexit) and
    child-error traceback formatting are simplified:
    a failing target writes one line to stderr and the
    child exits with status 1.
  - Child exit flushes queue feeders (sentinel +
    join) before _exit, mirroring CPython's
    _exit_function; parent process exit does not run
    an equivalent atexit flush.
  - freeze_support is a no-op (POSIX). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Pickle;

type
  EMpProcessError = class(Exception);
  EMpTimeoutError = class(EMpProcessError);
  EMpValueError = class(Exception);
  EMpRuntimeError = class(Exception);
  EMpAssertionError = class(Exception);
  EMpEOFError = class(Exception);
  EMpOSError = class(Exception);
  EMpEmptyError = class(Exception);
  EMpFullError = class(Exception);

type
  TProcessTargetMethod = procedure(
    const Args: TStringArray) of object;

  TMpProcess = class;
  TMpProcessArray = array of TMpProcess;
  TMpQueue = class;
  TMpSimpleQueue = class;

  TMpProcess = class
  private
    FTarget: TProcessTargetMethod;
    FArgs: TStringArray;
    FName: string;
    FDaemon: Boolean;
    FPid: Int64;
    FExitCode: Int64;
    FExitCodeSet: Boolean;
    FClosed: Boolean;
    FStarted: Boolean;
    FAuthkey: string;
    FIsMain: Boolean;
    class var FCounter: Integer;
    class var FChildren: array of TMpProcess;
    class var FCurrent: TMpProcess;
    class var FCurrentDaemon: Boolean;
    procedure CheckClosed;
    function PollExit: Boolean;
    procedure DecodeStatus(Status: Integer);
    procedure ChildRun;
  public
    constructor Create(Target: TProcessTargetMethod;
      const Name: string = '';
      const Args: TStringArray = nil;
      Daemon: Boolean = False);
    destructor Destroy; override;
    property Name: string read FName write FName;
    function GetHasPid: Boolean;
    property HasPid: Boolean read GetHasPid;
    function PidValue: Int64;
    property Daemon: Boolean
      read FDaemon write FDaemon;
    property Authkey: string read FAuthkey;
    property IsMainProcess: Boolean read FIsMain;
    function HasExitCode: Boolean;
    function ExitCodeValue: Int64;
    procedure Start;
    procedure Join(TimeoutMs: Int64 = -1);
    function IsAlive: Boolean;
    procedure Terminate;
    procedure Kill;
    procedure Close;
    class function CurrentProcess: TMpProcess;
    class function ActiveChildren: TMpProcessArray;
    class procedure PruneChildren;
  end;

  TMpContext = class
  private
    FMethod: string;
  public
    constructor CreateMethod(const Method: string);
    property Method: string read FMethod;
    function NewProcess(Target: TProcessTargetMethod;
      const Name: string = '';
      const Args: TStringArray = nil;
      Daemon: Boolean = False): TMpProcess;
    function NewQueue(Maxsize: Integer = 0): TMpQueue;
    function NewSimpleQueue: TMpSimpleQueue;
  end;

  TMpConnection = class
  private
    FReadFd: Longint;
    FWriteFd: Longint;
    FClosed: Boolean;
    procedure CheckClosed;
    procedure CheckReadable;
    procedure CheckWritable;
    function ReadExact(Size: Integer;
      out Data: TByteArray): Integer;
    procedure WriteExact(const Data: TByteArray;
      Count: Integer);
  public
    constructor CreateEnds(ReadFd, WriteFd: Longint);
    destructor Destroy; override;
    function Fileno: Longint;
    procedure Close;
    function Poll(TimeoutSec: Double = 0.0): Boolean;
    procedure SendBytes(const Data: TByteArray);
    function RecvBytes: TByteArray;
    procedure Send(const Value: TPickleValue);
    function Recv: TPickleValue;
  end;

  TMpSimpleQueue = class
  private
    FReader: TMpConnection;
    FWriter: TMpConnection;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Put(const Value: TPickleValue);
    function Get: TPickleValue;
    function Empty: Boolean;
    procedure Close;
  end;

  TMpQueue = class
  private
    FReader: TMpConnection;
    FWriter: TMpConnection;
    FBuffer: array of TPickleValue;
    FBufferSentinel: array of Boolean;
    FBufferHead: Integer;
    FCrit: TObject;
    FWriteLock: TObject;
    FReadLock: TObject;
    FFeeder: TObject;
    FOpid: Int64;
    FClosed: Boolean;
    FMaxsize: Int64;
    FSemCount: Int64;
    FJoinCancelled: Boolean;
    FFeederError: string;
    class var FRegistry: array of TMpQueue;
    function ClosedMessage(const Suffix: string): string;
    procedure EnsureFeeder;
    procedure Enqueue(const Value: TPickleValue;
      Sentinel: Boolean);
    function Dequeue(out Value: TPickleValue;
      out Sentinel: Boolean): Boolean;
    procedure SemAcquire(Block: Boolean;
      TimeoutMs: Int64);
    procedure SemRelease;
  public
    constructor Create(Maxsize: Integer = 0);
    destructor Destroy; override;
    property FeederError: string read FFeederError;
    procedure Put(const Value: TPickleValue;
      Block: Boolean = True; TimeoutMs: Int64 = -1);
    procedure PutNowait(const Value: TPickleValue);
    function Get(Block: Boolean = True;
      TimeoutMs: Int64 = -1): TPickleValue;
    function GetNowait: TPickleValue;
    function Qsize: Integer;
    function Empty: Boolean;
    function Full: Boolean;
    procedure Close;
    procedure JoinThread;
    procedure CancelJoinThread;
    class procedure FlushAll;
  end;

function MpGetAllStartMethods: TStringArray;
function MpGetContext(const Method: string = ''): TMpContext;
function MpGetStartMethod(AllowNone: Boolean): string;
procedure MpSetStartMethod(const Method: string;
  Force: Boolean = False);
procedure MpPipe(Duplex: Boolean;
  out R, W: TMpConnection);
function MpCurrentProcess: TMpProcess;
function MpActiveChildren: TMpProcessArray;
function MpCpuCount: Integer;
procedure MpFreezeSupport;

implementation

uses
  Os, StringX, SyncObjs;

function c_fork: Longint; cdecl; external 'c' name 'fork';
function c__exit(status: Longint): Longint;
  cdecl; external 'c' name '_exit';
function c_pipe(fds: Pointer): Longint;
  cdecl; external 'c' name 'pipe';
function c_waitpid(pid: Longint; status: PLongint;
  options: Longint): Longint;
  cdecl; external 'c' name 'waitpid';
function c_kill(pid: Longint; sig: Longint): Longint;
  cdecl; external 'c' name 'kill';
function c_read(fd: Longint; buf: Pointer;
  count: Longint): Longint;
  cdecl; external 'c' name 'read';
function c_write(fd: Longint; buf: Pointer;
  count: Longint): Longint;
  cdecl; external 'c' name 'write';
function c_close(fd: Longint): Longint;
  cdecl; external 'c' name 'close';
function c_getpid: Longint;
  cdecl; external 'c' name 'getpid';
function c_dup(fd: Longint): Longint;
  cdecl; external 'c' name 'dup';

type
  TPollFdW = record
    Fd: Longint;
    Events: Smallint;
    Revents: Smallint;
  end;

function c_poll(fds: Pointer; nfds: Longint;
  timeout: Longint): Longint;
  cdecl; external 'c' name 'poll';

const
  MpWNoHang = 1;
  MpSigTerm = 15;
  MpSigKill = 9;
  MpPollIn = 1;

function StrToBytesM(const S: string): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, System.Length(S));
  for I := 1 to System.Length(S) do
    Result[I - 1] := Byte(S[I]);
end;

function BytesToStrM(const B: TByteArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B) do
    Result := Result + Chr(B[I]);
end;

function MakeAuthkeyM: string;
var
  B: TByteArray;
  I: Integer;
begin
  B := OsUrandom(32);
  if System.Length(B) <> 32 then
  begin
    SetLength(B, 32);
    for I := 0 to 31 do
      B[I] := Byte((GetTickCount64 shr (I mod 8)) +
        c_getpid + I * 37);
  end;
  Result := BytesToStrM(B);
end;

{ ---- TMpProcess ---- }

constructor TMpProcess.Create(Target: TProcessTargetMethod;
  const Name: string = '';
  const Args: TStringArray = nil;
  Daemon: Boolean = False);
begin
  inherited Create;
  FTarget := Target;
  FArgs := Args;
  if Name = '' then
  begin
    Inc(FCounter);
    FName := 'ForkProcess-' + IntToStr(FCounter);
  end
  else
    FName := Name;
  FDaemon := Daemon;
  FPid := -1;
  FExitCode := 0;
  FExitCodeSet := False;
  FClosed := False;
  FStarted := False;
  FIsMain := False;
  FAuthkey := MakeAuthkeyM;
end;

destructor TMpProcess.Destroy;
var
  I, W: Integer;
begin
  W := 0;
  for I := 0 to High(FChildren) do
    if FChildren[I] <> Self then
    begin
      FChildren[W] := FChildren[I];
      Inc(W);
    end;
  SetLength(FChildren, W);
  if FCurrent = Self then
    FCurrent := nil;
  inherited Destroy;
end;

procedure TMpProcess.CheckClosed;
begin
  if FClosed then
    raise EMpValueError.Create(
      'process object is closed');
end;

function TMpProcess.GetHasPid: Boolean;
begin
  CheckClosed;
  Result := FPid >= 0;
end;

function TMpProcess.PidValue: Int64;
begin
  CheckClosed;
  Result := FPid;
end;

function TMpProcess.HasExitCode: Boolean;
begin
  CheckClosed;
  if FExitCodeSet then
    Exit(True);
  Result := PollExit;
end;

function TMpProcess.ExitCodeValue: Int64;
begin
  CheckClosed;
  if FExitCodeSet then
    Exit(FExitCode);
  if PollExit then
    Exit(FExitCode);
  Result := -999999;
end;

procedure TMpProcess.DecodeStatus(Status: Integer);
var
  Sig: Integer;
begin
  FExitCodeSet := True;
  Sig := Status and $7F;
  if Sig = 0 then
    FExitCode := (Status shr 8) and $FF
  else
    FExitCode := -Sig;
end;

function TMpProcess.PollExit: Boolean;
var
  Status: Longint;
  R: Longint;
begin
  Result := False;
  if FExitCodeSet then
    Exit(True);
  if FPid < 0 then
    Exit(False);
  Status := 0;
  R := c_waitpid(Longint(FPid), @Status, MpWNoHang);
  if R = Longint(FPid) then
  begin
    DecodeStatus(Integer(Status));
    Exit(True);
  end;
  Result := False;
end;

procedure TMpProcess.ChildRun;
var
  Msg: string;
  B: TByteArray;
begin
  FCurrent := Self;
  FCurrentDaemon := FDaemon;
  try
    if TMethod(FTarget).Code <> nil then
      FTarget(FArgs);
  except
    on E: Exception do
    begin
      Msg := 'Process ' + FName + ': ' + E.ClassName +
        ': ' + E.Message + #10;
      B := StrToBytesM(Msg);
      if System.Length(B) > 0 then
        c_write(2, @B[0], System.Length(B));
      TMpQueue.FlushAll;
      c__exit(1);
    end;
  end;
  TMpQueue.FlushAll;
  c__exit(0);
end;

procedure TMpProcess.Start;
var
  Pid: Longint;
  N: Integer;
begin
  CheckClosed;
  if FIsMain then
    raise EMpAssertionError.Create(
      'cannot start a process with this method');
  if FStarted then
    raise EMpAssertionError.Create(
      'cannot start a process twice');
  if FCurrentDaemon then
    raise EMpAssertionError.Create(
      'daemonic processes are not allowed to have children');
  Pid := c_fork;
  if Pid < 0 then
    raise EMpProcessError.Create(
      'failed to fork process');
  if Pid = 0 then
    ChildRun;
  FPid := Pid;
  FStarted := True;
  N := System.Length(FChildren);
  SetLength(FChildren, N + 1);
  FChildren[N] := Self;
end;

procedure TMpProcess.Join(TimeoutMs: Int64 = -1);
var
  Status: Longint;
  R: Longint;
  Deadline: UInt64;
begin
  CheckClosed;
  if not FStarted then
    raise EMpAssertionError.Create(
      'can only join a started process');
  if FExitCodeSet then
    Exit;
  if TimeoutMs < 0 then
  begin
    while not FExitCodeSet do
    begin
      Status := 0;
      R := c_waitpid(Longint(FPid), @Status, 0);
      if R = Longint(FPid) then
        DecodeStatus(Integer(Status));
    end;
    Exit;
  end;
  Deadline := GetTickCount64 + UInt64(TimeoutMs);
  while not PollExit do
  begin
    if GetTickCount64 >= Deadline then
      Exit;
    Sleep(1);
  end;
end;

function TMpProcess.IsAlive: Boolean;
begin
  CheckClosed;
  if FPid < 0 then
    Exit(False);
  Result := not PollExit;
end;

procedure TMpProcess.Terminate;
begin
  if FPid >= 0 then
    c_kill(Longint(FPid), MpSigTerm);
end;

procedure TMpProcess.Kill;
begin
  if FPid >= 0 then
    c_kill(Longint(FPid), MpSigKill);
end;

procedure TMpProcess.Close;
begin
  if FClosed then
    Exit;
  if FStarted and (not PollExit) then
    raise EMpValueError.Create(
      'Cannot close a process while it is still running. ' +
      'You should first call join() or terminate().');
  FClosed := True;
  FTarget := nil;
end;

class function TMpProcess.CurrentProcess: TMpProcess;
begin
  if FCurrent = nil then
  begin
    FCurrent := TMpProcess.Create(nil, 'MainProcess');
    FCurrent.FIsMain := True;
    FCurrent.FPid := c_getpid;
    FCurrent.FStarted := True;
  end;
  Result := FCurrent;
end;

class procedure TMpProcess.PruneChildren;
var
  I, W: Integer;
begin
  W := 0;
  for I := 0 to High(FChildren) do
  begin
    if (not FChildren[I].FClosed) and
      (not FChildren[I].PollExit) then
    begin
      FChildren[W] := FChildren[I];
      Inc(W);
    end;
  end;
  SetLength(FChildren, W);
end;

class function TMpProcess.ActiveChildren: TMpProcessArray;
begin
  PruneChildren;
  Result := FChildren;
end;

{ ---- TMpContext ---- }

constructor TMpContext.CreateMethod(const Method: string);
begin
  inherited Create;
  if Method = 'fork' then
  begin
    FMethod := 'fork';
    Exit;
  end;
  if (Method = 'spawn') or (Method = 'forkserver') then
    raise EMpProcessError.Create(Format(
      'start method not available in this build: %s',
      [Method]));
  raise EMpValueError.Create(Format(
    'cannot find context for %s', [PythonReprStr(Method)]));
end;

function TMpContext.NewProcess(
  Target: TProcessTargetMethod;
  const Name: string = '';
  const Args: TStringArray = nil;
  Daemon: Boolean = False): TMpProcess;
begin
  Result := TMpProcess.Create(Target, Name, Args, Daemon);
end;

{ ---- TMpConnection ---- }

constructor TMpConnection.CreateEnds(ReadFd,
  WriteFd: Longint);
begin
  inherited Create;
  FReadFd := ReadFd;
  FWriteFd := WriteFd;
  FClosed := False;
end;

destructor TMpConnection.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TMpConnection.CheckClosed;
begin
  if FClosed then
    raise EMpValueError.Create(
      'I/O operation on closed pipe');
end;

procedure TMpConnection.CheckReadable;
begin
  if FReadFd < 0 then
    raise EMpOSError.Create(
      'connection is not readable');
end;

procedure TMpConnection.CheckWritable;
begin
  if FWriteFd < 0 then
    raise EMpOSError.Create(
      'connection is not writable');
end;

function TMpConnection.Fileno: Longint;
begin
  if FReadFd >= 0 then
    Result := FReadFd
  else
    Result := FWriteFd;
end;

procedure TMpConnection.Close;
begin
  if FClosed then
    Exit;
  FClosed := True;
  if FReadFd >= 0 then
    c_close(FReadFd);
  if (FWriteFd >= 0) and (FWriteFd <> FReadFd) then
    c_close(FWriteFd);
  FReadFd := -1;
  FWriteFd := -1;
end;

function TMpConnection.ReadExact(Size: Integer;
  out Data: TByteArray): Integer;
var
  Buf: TByteArray;
  Remaining, N: Integer;
begin
  Data := nil;
  SetLength(Buf, Size);
  Remaining := Size;
  Result := 0;
  while Remaining > 0 do
  begin
    N := Integer(c_read(FReadFd, @Buf[Size - Remaining],
      Remaining));
    if N = 0 then
    begin
      if Remaining = Size then
        Exit(0);
      SetLength(Data, Size - Remaining);
      if System.Length(Data) > 0 then
        Move(Buf[0], Data[0], System.Length(Data));
      Exit(-1);
    end;
    if N < 0 then
      Exit(-2);
    Inc(Result, N);
    Dec(Remaining, N);
  end;
  Data := Buf;
end;

procedure TMpConnection.WriteExact(const Data: TByteArray;
  Count: Integer);
var
  Off, N: Integer;
begin
  Off := 0;
  while Off < Count do
  begin
    N := Integer(c_write(FWriteFd, @Data[Off], Count - Off));
    if N <= 0 then
      raise EMpOSError.Create('Bad file descriptor');
    Inc(Off, N);
  end;
end;

procedure TMpConnection.SendBytes(const Data: TByteArray);
var
  Hdr: TByteArray;
  N: Int64;
  I: Integer;
begin
  CheckClosed;
  CheckWritable;
  N := System.Length(Data);
  SetLength(Hdr, 4);
  if N > $7FFFFFFF then
  begin
    Hdr[0] := Byte($FF);
    Hdr[1] := Byte($FF);
    Hdr[2] := Byte($FF);
    Hdr[3] := Byte($FF);
    WriteExact(Hdr, 4);
    SetLength(Hdr, 8);
    for I := 7 downto 0 do
    begin
      Hdr[I] := Byte(N and $FF);
      N := N shr 8;
    end;
    WriteExact(Hdr, 8);
  end
  else
  begin
    Hdr[0] := Byte((N shr 24) and $FF);
    Hdr[1] := Byte((N shr 16) and $FF);
    Hdr[2] := Byte((N shr 8) and $FF);
    Hdr[3] := Byte(N and $FF);
    if N > 16384 then
    begin
      WriteExact(Hdr, 4);
      WriteExact(Data, System.Length(Data));
    end
    else
    begin
      SetLength(Hdr, 4 + System.Length(Data));
      if System.Length(Data) > 0 then
        Move(Data[0], Hdr[4], System.Length(Data));
      WriteExact(Hdr, System.Length(Hdr));
    end;
  end;
end;

function TMpConnection.RecvBytes: TByteArray;
var
  Hdr: TByteArray;
  Size32: Int32;
  Size: Int64;
  RC: Integer;
  I: Integer;
begin
  CheckClosed;
  CheckReadable;
  RC := ReadExact(4, Hdr);
  if RC = 0 then
    raise EMpEOFError.Create('');
  if RC < 0 then
    raise EMpOSError.Create(
      'got end of file during message');
  Size32 := Int32(Hdr[0]) shl 24 or Int32(Hdr[1]) shl 16 or
    Int32(Hdr[2]) shl 8 or Int32(Hdr[3]);
  if Size32 = -1 then
  begin
    RC := ReadExact(8, Hdr);
    if RC < 0 then
      raise EMpOSError.Create(
        'got end of file during message');
    Size := 0;
    for I := 0 to 7 do
      Size := (Size shl 8) or Hdr[I];
  end
  else
    Size := Size32;
  if Size = 0 then
  begin
    Result := nil;
    Exit;
  end;
  RC := ReadExact(Integer(Size), Result);
  if RC < 0 then
    raise EMpOSError.Create(
      'got end of file during message');
end;

procedure TMpConnection.Send(const Value: TPickleValue);
var
  Data: TByteArray;
begin
  Data := PickleDumps(Value, 4);
  SendBytes(Data);
end;

function TMpConnection.Recv: TPickleValue;
var
  Data: TByteArray;
begin
  Data := RecvBytes;
  Result := PickleLoads(Data);
end;

function TMpConnection.Poll(TimeoutSec: Double = 0.0): Boolean;
var
  Pfd: TPollFdW;
  Ms: Longint;
  R: Integer;
begin
  CheckClosed;
  CheckReadable;
  Pfd.Fd := FReadFd;
  Pfd.Events := MpPollIn;
  Pfd.Revents := 0;
  if TimeoutSec < 0 then
    Ms := -1
  else
    Ms := Longint(Trunc(TimeoutSec * 1000.0 + 0.5));
  R := Integer(c_poll(@Pfd, 1, Ms));
  Result := (R > 0) and ((Pfd.Revents and MpPollIn) <> 0);
end;

{ ---- module functions ---- }

var
  MpDefaultMethod: string = '';
  MpMethodSet: Boolean = False;
  MpDefaultContext: TMpContext = nil;

function MpGetAllStartMethods: TStringArray;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := 'fork';
end;

function MpGetContext(const Method: string = ''): TMpContext;
begin
  if Method = '' then
  begin
    if MpDefaultContext = nil then
      MpDefaultContext := TMpContext.CreateMethod(
        MpGetStartMethod(False));
    Exit(MpDefaultContext);
  end;
  Result := TMpContext.CreateMethod(Method);
end;

function MpGetStartMethod(AllowNone: Boolean): string;
begin
  if MpMethodSet then
    Exit(MpDefaultMethod);
  if AllowNone then
    Exit('');
  Result := 'fork';
end;

procedure MpSetStartMethod(const Method: string;
  Force: Boolean = False);
var
  Tmp: TMpContext;
begin
  if MpMethodSet and (not Force) then
    raise EMpRuntimeError.Create(
      'context has already been set');
  Tmp := TMpContext.CreateMethod(Method);
  Tmp.Free;
  MpDefaultMethod := Method;
  MpMethodSet := True;
  FreeAndNil(MpDefaultContext);
end;

procedure MpPipe(Duplex: Boolean;
  out R, W: TMpConnection);
var
  Fds: array[0..1] of Longint;
begin
  if c_pipe(@Fds[0]) <> 0 then
    raise EMpOSError.Create('pipe failed');
  if Duplex then
  begin
    R := TMpConnection.CreateEnds(Fds[0], Fds[1]);
    W := TMpConnection.CreateEnds(c_dup(Fds[0]),
      c_dup(Fds[1]));
  end
  else
  begin
    R := TMpConnection.CreateEnds(Fds[0], -1);
    W := TMpConnection.CreateEnds(-1, Fds[1]);
  end;
end;

function MpCurrentProcess: TMpProcess;
begin
  Result := TMpProcess.CurrentProcess;
end;

function MpActiveChildren: TMpProcessArray;
begin
  Result := TMpProcess.ActiveChildren;
end;

function MpCpuCount: Integer;
begin
  Result := OsCpuCount;
end;

procedure MpFreezeSupport;
begin
end;

{ ---- queues ---- }

function TMpContext.NewQueue(
  Maxsize: Integer = 0): TMpQueue;
begin
  Result := TMpQueue.Create(Maxsize);
end;

function TMpContext.NewSimpleQueue: TMpSimpleQueue;
begin
  Result := TMpSimpleQueue.Create;
end;

constructor TMpSimpleQueue.Create;
var
  R, W: TMpConnection;
begin
  inherited Create;
  MpPipe(False, R, W);
  FReader := R;
  FWriter := W;
end;

destructor TMpSimpleQueue.Destroy;
begin
  FReader.Free;
  FWriter.Free;
  inherited Destroy;
end;

procedure TMpSimpleQueue.Put(const Value: TPickleValue);
var
  Data: TByteArray;
begin
  if FWriter.FClosed then
    raise EMpOSError.Create('handle is closed');
  Data := PickleDumps(Value, 4);
  FWriter.SendBytes(Data);
end;

function TMpSimpleQueue.Get: TPickleValue;
var
  Data: TByteArray;
begin
  Data := FReader.RecvBytes;
  Result := PickleLoads(Data);
end;

function TMpSimpleQueue.Empty: Boolean;
begin
  Result := not FReader.Poll(0.0);
end;

procedure TMpSimpleQueue.Close;
begin
  FReader.Close;
  FWriter.Close;
end;

type
  TQueueFeeder = class(TThread)
  public
    Q: TMpQueue;
    procedure Execute; override;
  end;

procedure TQueueFeeder.Execute;
var
  Crit: TCriticalSection;
  WLock: TCriticalSection;
  Val: TPickleValue;
  IsSentinel: Boolean;
  Data: TByteArray;
begin
  Crit := TCriticalSection(Q.FCrit);
  WLock := TCriticalSection(Q.FWriteLock);
  while True do
  begin
    Crit.Acquire;
    if not Q.Dequeue(Val, IsSentinel) then
    begin
      Crit.Release;
      Sleep(1);
      Continue;
    end;
    Crit.Release;
    if IsSentinel then
    begin
      Q.FReader.Close;
      Q.FWriter.Close;
      Break;
    end;
    try
      Data := PickleDumps(Val, 4);
      WLock.Acquire;
      try
        Q.FWriter.SendBytes(Data);
      finally
        WLock.Release;
      end;
    except
      on E: Exception do
      begin
        Q.FFeederError := E.ClassName + ': ' +
          E.Message;
        Break;
      end;
    end;
  end;
end;

function LowerHexPtr(V: PtrUInt): string; forward;

function TMpQueue.ClosedMessage(
  const Suffix: string): string;
begin
  Result := 'Queue <multiprocessing.queues.Queue object at 0x' +
    LowerHexPtr(PtrUInt(Self)) + '> ' + Suffix;
end;

function LowerHexPtr(V: PtrUInt): string;
const
  HD: string = '0123456789abcdef';
var
  Tmp: string;
  Started: Boolean;
  I: Integer;
  D: Integer;
begin
  if V = 0 then
    Exit('0');
  Tmp := '';
  Started := False;
  for I := 15 downto 0 do
  begin
    D := Integer((V shr (I * 4)) and 15);
    if (D <> 0) or Started then
    begin
      Tmp := Tmp + HD[D + 1];
      Started := True;
    end;
  end;
  Result := Tmp;
end;

constructor TMpQueue.Create(Maxsize: Integer = 0);
var
  R, W: TMpConnection;
begin
  inherited Create;
  MpPipe(False, R, W);
  FReader := R;
  FWriter := W;
  FBuffer := nil;
  FBufferSentinel := nil;
  FBufferHead := 0;
  FCrit := TCriticalSection.Create;
  FWriteLock := TCriticalSection.Create;
  FReadLock := TCriticalSection.Create;
  FFeeder := nil;
  FOpid := c_getpid;
  FClosed := False;
  if Maxsize <= 0 then
    FMaxsize := 0
  else
    FMaxsize := Maxsize;
  FSemCount := 0;
  FJoinCancelled := False;
  FFeederError := '';
  SetLength(FRegistry, System.Length(FRegistry) + 1);
  FRegistry[High(FRegistry)] := Self;
end;

destructor TMpQueue.Destroy;
var
  Feeder: TQueueFeeder;
  I, W: Integer;
begin
  W := 0;
  for I := 0 to High(FRegistry) do
    if FRegistry[I] <> Self then
    begin
      FRegistry[W] := FRegistry[I];
      Inc(W);
    end;
  SetLength(FRegistry, W);
  if FFeeder <> nil then
  begin
    Enqueue(PickleNone, True);
    Feeder := TQueueFeeder(FFeeder);
    Feeder.WaitFor;
    Feeder.Free;
    FFeeder := nil;
  end;
  FReader.Free;
  FWriter.Free;
  FCrit.Free;
  FWriteLock.Free;
  FReadLock.Free;
  inherited Destroy;
end;

procedure TMpQueue.EnsureFeeder;
var
  PidNow: Int64;
begin
  PidNow := c_getpid;
  if PidNow <> FOpid then
  begin
    FBuffer := nil;
    FBufferSentinel := nil;
    FBufferHead := 0;
    FFeeder := nil;
    FJoinCancelled := False;
    FClosed := False;
    FSemCount := 0;
    FOpid := PidNow;
  end;
  if FFeeder = nil then
  begin
    FFeeder := TQueueFeeder.Create(True);
    TQueueFeeder(FFeeder).Q := Self;
    TQueueFeeder(FFeeder).Start;
  end;
end;

procedure TMpQueue.Enqueue(const Value: TPickleValue;
  Sentinel: Boolean);
var
  N: Integer;
begin
  N := System.Length(FBuffer);
  SetLength(FBuffer, N + 1);
  SetLength(FBufferSentinel, N + 1);
  FBuffer[N] := Value;
  FBufferSentinel[N] := Sentinel;
end;

function TMpQueue.Dequeue(out Value: TPickleValue;
  out Sentinel: Boolean): Boolean;
begin
  Result := False;
  Value := PickleNone;
  Sentinel := False;
  if FBufferHead >= System.Length(FBuffer) then
    Exit;
  Value := FBuffer[FBufferHead];
  Sentinel := FBufferSentinel[FBufferHead];
  Inc(FBufferHead);
  if FBufferHead >= System.Length(FBuffer) then
  begin
    SetLength(FBuffer, 0);
    SetLength(FBufferSentinel, 0);
    FBufferHead := 0;
  end;
  Result := True;
end;

procedure TMpQueue.SemAcquire(Block: Boolean;
  TimeoutMs: Int64);
var
  Crit: TCriticalSection;
  Deadline: UInt64;
  Got: Boolean;
begin
  if FMaxsize <= 0 then
    Exit;
  Crit := TCriticalSection(FCrit);
  if not Block then
  begin
    Crit.Acquire;
    try
      if FSemCount < FMaxsize then
      begin
        Inc(FSemCount);
        Exit;
      end;
    finally
      Crit.Release;
    end;
    raise EMpFullError.Create('');
  end;
  if TimeoutMs >= 0 then
    Deadline := GetTickCount64 + UInt64(TimeoutMs)
  else
    Deadline := 0;
  while True do
  begin
    Got := False;
    Crit.Acquire;
    try
      if FSemCount < FMaxsize then
      begin
        Inc(FSemCount);
        Got := True;
      end;
    finally
      Crit.Release;
    end;
    if Got then
      Exit;
    if (TimeoutMs >= 0) and
      (GetTickCount64 >= Deadline) then
      raise EMpFullError.Create('');
    Sleep(1);
  end;
end;

procedure TMpQueue.SemRelease;
var
  Crit: TCriticalSection;
begin
  Crit := TCriticalSection(FCrit);
  Crit.Acquire;
  try
    if FSemCount > 0 then
      Dec(FSemCount);
  finally
    Crit.Release;
  end;
end;

procedure TMpQueue.Put(const Value: TPickleValue;
  Block: Boolean = True; TimeoutMs: Int64 = -1);
var
  Crit: TCriticalSection;
begin
  if FClosed then
    raise EMpValueError.Create(
      ClosedMessage('is closed'));
  SemAcquire(Block, TimeoutMs);
  Crit := TCriticalSection(FCrit);
  Crit.Acquire;
  try
    EnsureFeeder;
    Enqueue(Value, False);
  finally
    Crit.Release;
  end;
end;

procedure TMpQueue.PutNowait(const Value: TPickleValue);
begin
  Put(Value, False, 0);
end;

function TMpQueue.Get(Block: Boolean = True;
  TimeoutMs: Int64 = -1): TPickleValue;
var
  RLock: TCriticalSection;
  Deadline: UInt64;
  Data: TByteArray;
  RemainingMs: Int64;
  GotLock: Boolean;
begin
  if FClosed then
    raise EMpValueError.Create(
      ClosedMessage('is closed'));
  RLock := TCriticalSection(FReadLock);
  if Block and (TimeoutMs < 0) then
  begin
    RLock.Acquire;
    try
      Data := FReader.RecvBytes;
    finally
      RLock.Release;
    end;
    SemRelease;
    Result := PickleLoads(Data);
    Exit;
  end;
  if Block then
    Deadline := GetTickCount64 + UInt64(TimeoutMs)
  else
    Deadline := GetTickCount64;
  GotLock := False;
  while True do
  begin
    if RLock.TryEnter then
    begin
      GotLock := True;
      Break;
    end;
    if GetTickCount64 >= Deadline then
      Break;
    Sleep(1);
  end;
  if not GotLock then
    raise EMpEmptyError.Create('');
  try
    while True do
    begin
      if Block then
      begin
        if GetTickCount64 >= Deadline then
          raise EMpEmptyError.Create('');
        RemainingMs := Int64(Deadline - GetTickCount64);
        if FReader.Poll(RemainingMs / 1000.0) then
          Break;
      end
      else
      begin
        if not FReader.Poll(0.0) then
          raise EMpEmptyError.Create('');
        Break;
      end;
    end;
    Data := FReader.RecvBytes;
  finally
    RLock.Release;
  end;
  SemRelease;
  Result := PickleLoads(Data);
end;

function TMpQueue.GetNowait: TPickleValue;
begin
  Result := Get(False, 0);
end;

function TMpQueue.Qsize: Integer;
var
  Crit: TCriticalSection;
begin
  Crit := TCriticalSection(FCrit);
  Crit.Acquire;
  try
    Result := Integer(FSemCount);
  finally
    Crit.Release;
  end;
end;

function TMpQueue.Empty: Boolean;
begin
  Result := not FReader.Poll(0.0);
end;

function TMpQueue.Full: Boolean;
var
  Crit: TCriticalSection;
begin
  if FMaxsize <= 0 then
    Exit(False);
  Crit := TCriticalSection(FCrit);
  Crit.Acquire;
  try
    Result := FSemCount >= FMaxsize;
  finally
    Crit.Release;
  end;
end;

procedure TMpQueue.Close;
var
  Crit: TCriticalSection;
begin
  if FClosed then
    Exit;
  FClosed := True;
  Crit := TCriticalSection(FCrit);
  Crit.Acquire;
  try
    Enqueue(PickleNone, True);
  finally
    Crit.Release;
  end;
end;

procedure TMpQueue.JoinThread;
var
  Feeder: TQueueFeeder;
begin
  if not FClosed then
    raise EMpAssertionError.Create(
      ClosedMessage('not closed'));
  if FJoinCancelled then
    Exit;
  if FFeeder <> nil then
  begin
    Feeder := TQueueFeeder(FFeeder);
    Feeder.WaitFor;
    Feeder.Free;
    FFeeder := nil;
  end;
end;

procedure TMpQueue.CancelJoinThread;
begin
  FJoinCancelled := True;
end;

class procedure TMpQueue.FlushAll;
var
  I: Integer;
  Q: TMpQueue;
  Feeder: TQueueFeeder;
  Crit: TCriticalSection;
  PidNow: Int64;
begin
  PidNow := c_getpid;
  for I := 0 to High(FRegistry) do
  begin
    Q := FRegistry[I];
    if (Q = nil) or (Q.FOpid <> PidNow) or
      (Q.FFeeder = nil) then
      Continue;
    Crit := TCriticalSection(Q.FCrit);
    Crit.Acquire;
    try
      Q.Enqueue(PickleNone, True);
    finally
      Crit.Release;
    end;
    Feeder := TQueueFeeder(Q.FFeeder);
    Feeder.WaitFor;
    Feeder.Free;
    Q.FFeeder := nil;
  end;
end;

end.
