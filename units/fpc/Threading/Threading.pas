unit Threading;

{ Threading - Free Pascal translation of CPython 3.12 Lib/threading.py
  (PSF-2.0; see NOTICE.md and LICENSE-PSF.txt), over the primitives of
  Modules/_threadmodule.c that it imports from _thread.

  Translated from threading.py: RLock (the factory; the lock is
  _thread.RLock, see below), Condition (wait, wait_for, notify,
  notify_all with its waiter queue of allocated locks, _release_save /
  _acquire_restore / _is_owned taken from the lock when it has them),
  Semaphore, BoundedSemaphore, Event, Barrier (the filling / draining /
  resetting / broken state machine), BrokenBarrierError, _newname,
  the _active / _limbo registry under _active_limbo_lock, the shutdown
  locks, Thread (__init__ with the "Thread-N (target)" names and
  daemon inheritance, __repr__, start, run, _bootstrap_inner,
  _set_tstate_lock, _stop, _delete, join, _wait_for_tstate_lock, name,
  ident, native_id, is_alive, daemon), excepthook / __excepthook__ /
  ExceptHookArgs and _make_invoke_excepthook, Timer, _MainThread,
  _DummyThread, current_thread, active_count, enumerate, main_thread,
  _register_atexit and _shutdown.

  Translated from _threadmodule.c: lock (acquire with its argument
  checks and messages, release, locked, repr), RLock (acquire,
  release, _acquire_restore, _release_save, _is_owned, repr),
  get_ident, get_native_id, stack_size, TIMEOUT_MAX, _set_sentinel
  and _local (per-thread attribute dictionaries, dropped when their
  thread ends).

  Adaptations (see NOTICE.md):
  - A thread's target is a method: TThrTarget (no arguments) or
    TThrArgsTarget, which gets args and kwargs as TJsonValue (a tuple
    marked with StringX.PyTuple and an object). The " (target)" name
    suffix uses the method's published name (TObject.MethodName) or
    the name given to the constructor; without either there is no
    suffix, as for a callable without __name__. Subclasses override
    Run, as in Python.
  - Timeouts are Double seconds; THR_NONE stands for None. The values
    are checked with _thread's messages (NaN, out of range, negative,
    non-blocking with a timeout).
  - Waiting is a critical section plus an RTL event per lock, with
    millisecond waits rounded up; timed waits use a monotonic clock.
  - start_new_thread is the RTL's BeginThread (its default stack size
    when stack_size is 0) joined with WaitForThreadTerminate, not
    Classes.TThread: FPC 3.2.2's TThread.WaitFor can spin for ever
    when the thread finishes while the main thread waits (seen when
    the process is pinned to one CPU).
  - Condition accepts this unit's Lock and RLock only.
  - Exceptions are EThreadingError with the Python class in PyType
    (RuntimeError, ValueError, OverflowError, AttributeError,
    AssertionError, threading.BrokenBarrierError, SystemExit). Another
    exception raised by a target is reported by its class name.
  - excepthook prints "Exception in thread NAME:" and the exception
    line ("Type: message") to ThreadingStderr (nil = the process
    stderr); Pascal has no Python traceback to print before it.
    sys.excepthook, used when the hook itself fails, prints the same
    exception line.
  - ident and native_id are 0 while Python has None. get_native_id is
    gettid() on Linux and the thread id elsewhere.
  - local stores TJsonValue attributes (GetAttr/SetAttr/DelAttr/
    HasAttr); the __init__ of a subclass is the method InitThread.
  - Thread objects are freed by their owner after the thread ends;
    freeing waits for the thread. _DummyThread objects belong to the
    unit. _shutdown runs in the unit's finalization.
  - After a fork made with Os, its child has cleaned up by itself
    (_after_fork). A program that calls fpFork without Os calls
    ThreadingAfterFork in the child. The thread that goes on has its
    new native_id, where Python 3.12 keeps the old one.
  - Pascal does not tell isSet from is_set, notifyAll from notify_all,
    currentThread from current_thread or activeCount from
    active_count, so these old names are there without the warning
    that Python gives. GetName, SetName, IsDaemon and SetDaemon warn.
  - settrace, setprofile and their variants have no use without an
    interpreter to trace, and are not there.
  - Programs using this unit must list cthreads first in their uses
    clause on UNIX (FPC requirement). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, Json, StringX;

const
  { Python None for a timeout argument (any value below -1e299) }
  THR_NONE = -1.0e300;
  TIMEOUT_MAX = 9223372036.0;

type
  EThreadingError = class(Exception)
  public
    PyType: string;
    constructor CreatePy(const APyType, AMsg: string);
  end;
  { threading.BrokenBarrierError(RuntimeError) }
  EBrokenBarrierError = class(EThreadingError);

  { _thread.lock (threading.Lock) }
  TThrLock = class
  private
    FCS: TRTLCriticalSection;
    FEvent: PRTLEvent;
    FLocked: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    { Timeout -1 = unset (block), as in _thread }
    function Acquire(Blocking: Boolean = True; Timeout: Double = -1): Boolean;
    procedure Release;
    function Locked: Boolean;
    { _at_fork_reinit(): free, whoever held it. For the child of a fork }
    procedure AtForkReinit;
    function Repr: string;
  end;

  TThrRLockState = record
    Count: QWord;
    Owner: QWord;
  end;

  { _thread.RLock (threading.RLock()) }
  TThrRLock = class
  private
    FLock: TThrLock;
    FOwner: QWord;
    FCount: QWord;
  public
    constructor Create;
    destructor Destroy; override;
    function Acquire(Blocking: Boolean = True; Timeout: Double = -1): Boolean;
    procedure Release;
    procedure AcquireRestore(const State: TThrRLockState);
    function ReleaseSave: TThrRLockState;
    function IsOwned: Boolean;
    function RecursionCount: QWord;
    procedure AtForkReinit;
    function Repr: string;
  end;

  TThrPredicate = function: Boolean of object;

  TThrCondition = class
  private
    FLock: TObject;          { TThrLock or TThrRLock }
    FOwnsLock: Boolean;
    FWaiters: array of TThrLock;
    function ReleaseSave: TThrRLockState;
    procedure AcquireRestore(const X: TThrRLockState);
    procedure RemoveWaiter(W: TThrLock);
  public
    { ALock nil = a new RLock }
    constructor Create(ALock: TObject = nil);
    destructor Destroy; override;
    function Acquire(Blocking: Boolean = True; Timeout: Double = -1): Boolean;
    procedure Release;
    function IsOwned: Boolean;
    function Wait(Timeout: Double = THR_NONE): Boolean;
    function WaitFor(Predicate: TThrPredicate;
      Timeout: Double = THR_NONE): Boolean;
    procedure Notify(N: Int64 = 1);
    procedure NotifyAll;
    function WaiterCount: Integer;
    procedure AtForkReinit;
    function Repr: string;
    property Lock: TObject read FLock;
  end;

  TThrSemaphore = class
  protected
    FCond: TThrCondition;
    FValue: Int64;
  public
    constructor Create(AValue: Int64 = 1);
    destructor Destroy; override;
    function Acquire(Blocking: Boolean = True;
      Timeout: Double = THR_NONE): Boolean;
    procedure Release(N: Int64 = 1); virtual;
    function Repr: string; virtual;
    property Value: Int64 read FValue;
  end;

  TThrBoundedSemaphore = class(TThrSemaphore)
  private
    FInitialValue: Int64;
  public
    constructor Create(AValue: Int64 = 1);
    procedure Release(N: Int64 = 1); override;
    function Repr: string; override;
  end;

  TThrEvent = class
  private
    FCond: TThrCondition;
    FFlag: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    function IsSet: Boolean;
    procedure SetEvent;
    procedure Clear;
    function Wait(Timeout: Double = THR_NONE): Boolean;
    procedure AtForkReinit;
    function Repr: string;
  end;

  TThrAction = procedure of object;

  TThrBarrier = class
  private
    FCond: TThrCondition;
    FAction: TThrAction;
    FTimeout: Double;
    FParties: Int64;
    FState: Integer;  { 0 filling, 1 draining, -1 resetting, -2 broken }
    FCount: Int64;
    procedure Enter;
    procedure DoRelease;
    function StateNotFilling: Boolean;
    procedure DoWait(Timeout: Double);
    procedure DoExit;
    procedure DoBreak;
  public
    constructor Create(AParties: Int64; AAction: TThrAction = nil;
      ATimeout: Double = THR_NONE);
    destructor Destroy; override;
    function Wait(Timeout: Double = THR_NONE): Int64;
    procedure Reset;
    procedure Abort;
    function Parties: Int64;
    function NWaiting: Int64;
    function Broken: Boolean;
    function Repr: string;
  end;

  TThrTarget = procedure of object;
  TThrArgsTarget = procedure(const Args, Kwargs: TJsonValue) of object;
  TThrDaemon = (tdInherit, tdFalse, tdTrue);

  TThrThread = class;

  { The OS thread behind a started Thread: _thread.start_new_thread over
    the RTL's BeginThread, joined with WaitForThreadTerminate (not
    Classes.TThread, whose WaitFor can miss its Finished flag and spin
    for ever when the thread ends while it waits, as seen on one CPU) }
  TThrRunner = class
  private
    FOwner: TThrThread;
    FHandle: TThreadID;
    FJoined: Boolean;
    procedure Execute;
  public
    constructor CreateFor(AOwner: TThrThread; AStackSize: SizeUInt);
    procedure WaitFor;
    procedure Forget;
    destructor Destroy; override;
  end;

  TThrExceptHookArgs = record
    ExcType: string;        { the Python class name }
    ExcMessage: string;     { str(exc_value) }
    ExcValue: Exception;    { nil when there is none }
    Thread: TThrThread;     { nil = None }
  end;
  TThrExceptHook = procedure(const Args: TThrExceptHookArgs);

  TThrThread = class
  private
    FTarget: TThrTarget;
    FArgsTarget: TThrArgsTarget;
    FArgs, FKwargs: TJsonValue;
    FName: string;
    FDaemonic: Boolean;
    FIdent: QWord;
    FNativeId: Int64;
    FTStateLock: TThrLock;   { _tstate_lock (None = nil) }
    FSentinel: TThrLock;     { the lock _set_sentinel made }
    FStarted: TThrEvent;
    FIsStopped: Boolean;
    FOldExceptHook: TThrExceptHook;
    FRunner: TThrRunner;
    procedure Init(const AName: string; ADaemon: TThrDaemon;
      const ATargetName: string; HasTarget: Boolean);
    procedure PutName(const AName: string);
    procedure PutDaemon(ADaemon: Boolean);
    procedure Bootstrap;
    procedure BootstrapInner;
    procedure InvokeExceptHook(E: TObject);
  protected
    procedure SetIdent;
    procedure SetNativeId;
    procedure SetTStateLock;
    procedure Stop; virtual;
    procedure Delete;
    procedure WaitForTStateLock(Block: Boolean = True; Timeout: Double = -1);
    procedure ResetInternalLocks(Alive: Boolean);
    function PyClassName: string; virtual;
  public
    { Thread() for subclasses that override Run }
    constructor Create(const AName: string = '';
      ADaemon: TThrDaemon = tdInherit);
    constructor CreateTarget(ATarget: TThrTarget; const AName: string = '';
      ADaemon: TThrDaemon = tdInherit; const ATargetName: string = '');
    constructor CreateArgs(ATarget: TThrArgsTarget; const AArgs,
      AKwargs: TJsonValue; const AName: string = '';
      ADaemon: TThrDaemon = tdInherit; const ATargetName: string = '');
    destructor Destroy; override;
    function Repr: string;
    procedure Start;
    procedure Run; virtual;
    procedure Join(Timeout: Double = THR_NONE); virtual;
    function IsAlive: Boolean; virtual;
    { the old names for Name and Daemon, each with a DeprecationWarning }
    function GetName: string;
    procedure SetName(const AName: string);
    function IsDaemon: Boolean;
    procedure SetDaemon(ADaemon: Boolean);
    property Name: string read FName write PutName;
    property Daemon: Boolean read FDaemonic write PutDaemon;
    property Ident: QWord read FIdent;
    property NativeId: Int64 read FNativeId;
  end;
  TThrThreadArray = array of TThrThread;

  TThrTimer = class(TThrThread)
  private
    FInterval: Double;
    FFunction: TThrTarget;
    FArgsFunction: TThrArgsTarget;
    FTimerArgs, FTimerKwargs: TJsonValue;
    FFinished: TThrEvent;
  public
    constructor CreateTimer(AInterval: Double; AFunction: TThrTarget);
    constructor CreateTimerArgs(AInterval: Double; AFunction: TThrArgsTarget;
      const AArgs, AKwargs: TJsonValue);
    destructor Destroy; override;
    procedure Cancel;
    procedure Run; override;
    function PyClassName: string; override;
    property Interval: Double read FInterval write FInterval;
    property Finished: TThrEvent read FFinished;
  end;

  TThrMainThread = class(TThrThread)
  public
    constructor CreateMain;
    function PyClassName: string; override;
  end;

  TThrDummyThread = class(TThrThread)
  protected
    procedure Stop; override;
  public
    constructor CreateDummy;
    function IsAlive: Boolean; override;
    procedure Join(Timeout: Double = THR_NONE); override;
    function PyClassName: string; override;
  end;

  { _thread._local }
  TThrLocal = class
  private
    FIdents: array of QWord;
    FNames: array of TStringArray;
    FValues: array of array of TJsonValue;
    function Slot(AddIt: Boolean): Integer;
    procedure Drop(AIdent: QWord);
    procedure EnsureInit;
  protected
    { __init__ of a subclass: runs in each thread before its first use of
      the object, and in the thread that makes the object at once. If it
      raises, the thread has no attributes, and its next use tries again }
    procedure InitThread; virtual;
    function PyClassName: string; virtual;
  public
    constructor Create;
    destructor Destroy; override;
    procedure AfterConstruction; override;
    function GetAttr(const AName: string): TJsonValue;
    procedure SetAttr(const AName: string; const V: TJsonValue);
    procedure DelAttr(const AName: string);
    function HasAttr(const AName: string): Boolean;
  end;

var
  { threading.excepthook (nil = None) }
  ThreadingExceptHook: TThrExceptHook = nil;
  { where the hooks print (sys.stderr); nil = the process stderr }
  ThreadingStderr: TStream = nil;

function ThreadingGetIdent: QWord;
function ThreadingGetNativeId: Int64;
function ThreadingCurrentThread: TThrThread;
function ThreadingMainThread: TThrThread;
function ThreadingActiveCount: Integer;
function ThreadingEnumerate: TThrThreadArray;
{ stack_size() and stack_size(size) }
function ThreadingStackSize: Int64; overload;
function ThreadingStackSize(Size: Int64): Int64; overload;
procedure ThreadingDefaultExceptHook(const Args: TThrExceptHookArgs);
procedure ThreadingRegisterAtExit(Proc: TThrTarget);
{ _after_fork(), for the child of a fork: the thread that called it is the
  only one and becomes the main thread. Os calls it after OsFork and the
  other routines that fork }
procedure ThreadingAfterFork;
procedure ThreadingShutdown;
function ThreadingPyTypeOf(E: TObject): string;

implementation

uses
  {$IFDEF UNIX}BaseUnix,{$ENDIF}
  {$IFDEF WINDOWS}Windows,{$ENDIF}
  Math, Os, Warnings;

{ the RTL has no gettid(), so ask the kernel by the number of the call }
{$IFDEF LINUX}
function c_syscall(N: clong): clong; cdecl; varargs;
  external 'c' name 'syscall';
{$ENDIF}

{ one class for all errors; PyType holds the name that Python uses }
constructor EThreadingError.CreatePy(const APyType, AMsg: string);
begin
  inherited Create(AMsg);
  PyType := APyType;
end;

{ a timeout argument that stands for None (THR_NONE) }
function IsNone(T: Double): Boolean; inline;
begin
  Result := T < -1.0e299;
end;

{ raises the error with this Python name }
procedure PyRaise(const PyType, Msg: string);
begin
  raise EThreadingError.CreatePy(PyType, Msg);
end;

{ the name to show for any exception }
function ThreadingPyTypeOf(E: TObject): string;
begin
  if E is EThreadingError then
    Result := EThreadingError(E).PyType
  else
    Result := E.ClassName;
end;

{ an address as repr() shows it }
function AddrOf(O: TObject): string;
begin
  Result := '0x' + LowerCase(IntToHex(PtrUInt(O), 1));
end;

{ to the stream that a program has set, or to standard error }
procedure StderrWrite(const S: string);
begin
  if S = '' then
    Exit;
  if ThreadingStderr <> nil then
    ThreadingStderr.WriteBuffer(S[1], Length(S))
  else
  begin
    Write(ErrOutput, S);
    Flush(ErrOutput);
  end;
end;

{ a clock that never goes back, for the timeouts }
{ ---- time ---- }

function MonoTime: Double;
begin
  Result := GetTickCount64 / 1000.0;
end;

{ the locks, which Python has in C }
{ ---- _thread ---- }

{ a number that differs among the running threads }
function ThreadingGetIdent: QWord;
begin
  Result := QWord(PtrUInt(GetCurrentThreadId));
end;

{ the number that the system uses for the thread }
function ThreadingGetNativeId: Int64;
begin
{$IFDEF LINUX}
  {$IFDEF CPUX86_64}
  { the call has another number on each processor }
  Result := c_syscall(186);
  {$ELSE}
  {$IFDEF CPUAARCH64}
  Result := c_syscall(178);
  {$ELSE}
  Result := Int64(PtrUInt(GetCurrentThreadId));
  {$ENDIF}
  {$ENDIF}
{$ELSE}
  Result := Int64(PtrUInt(GetCurrentThreadId));
{$ENDIF}
end;

{ lock_acquire_parse_args: microseconds to wait, -1 = forever }
function ParseAcquire(Blocking: Boolean; Timeout: Double): Int64;
var
  Ns: Double;
begin
  { the same checks in the same order as Python }
  if IsNan(Timeout) then
    PyRaise('ValueError', 'Invalid value NaN (not a number)');
  Ns := Timeout * 1e9;
  if not ((Ns >= -9.223372036854775808e18) and
    (Ns < 9.223372036854775808e18)) then
    PyRaise('OverflowError', 'timestamp out of range for platform time_t');
  if (not Blocking) and (Timeout <> -1) then
    PyRaise('ValueError', 'can''t specify a timeout for a non-blocking call');
  if (Timeout < 0) and (Timeout <> -1) then
    PyRaise('ValueError', 'timeout value must be positive');
  if not Blocking then
    Result := 0
  else if Timeout = -1 then
    Result := -1
  else
    { _PyTime_ROUND_TIMEOUT rounds up }
    Result := Ceil(Timeout * 1e6);
end;

{ a flag guarded by a critical section, and an event to wait for changes }
constructor TThrLock.Create;
begin
  inherited Create;
  InitCriticalSection(FCS);
  FEvent := RTLEventCreate;
end;

destructor TThrLock.Destroy;
begin
  RTLEventDestroy(FEvent);
  DoneCriticalSection(FCS);
  inherited Destroy;
end;

{ takes the lock if it is free, without waiting }
function TryTake(L: TThrLock): Boolean;
begin
  EnterCriticalSection(L.FCS);
  try
    Result := not L.FLocked;
    if Result then
      L.FLocked := True;
  finally
    LeaveCriticalSection(L.FCS);
  end;
end;

{ acquire_timed: Us -1 waits forever, 0 tries once }
function AcquireTimed(L: TThrLock; Us: Int64): Boolean;
var
  Deadline, Left: Double;
  Ms: Int64;
begin
  if TryTake(L) then
    Exit(True);
  if Us = 0 then
    Exit(False);
  Deadline := MonoTime + Us / 1e6;
  while True do
  begin
    if Us < 0 then
      { look again each second at the latest, in case an event was missed }
      Ms := 1000
    else
    begin
      Left := Deadline - MonoTime;
      if Left <= 0 then
        { one last try when the time is up }
        Exit(TryTake(L));
      Ms := Ceil(Left * 1000);
      if Ms > 1000 then
        Ms := 1000;
      if Ms < 1 then
        Ms := 1;
    end;
    { the event only wakes the thread; another may take the lock first }
    RTLEventWaitFor(L.FEvent, Ms);
    if TryTake(L) then
      Exit(True);
  end;
end;

function TThrLock.Acquire(Blocking: Boolean; Timeout: Double): Boolean;
begin
  Result := AcquireTimed(Self, ParseAcquire(Blocking, Timeout));
end;

procedure TThrLock.AtForkReinit;
begin
  { new ones: a thread that is gone may have been inside the old ones }
  InitCriticalSection(FCS);
  FEvent := RTLEventCreate;
  FLocked := False;
end;

{ any thread may release the lock, not only the one that took it }
procedure TThrLock.Release;
begin
  EnterCriticalSection(FCS);
  try
    if not FLocked then
      PyRaise('RuntimeError', 'release unlocked lock');
    FLocked := False;
  finally
    LeaveCriticalSection(FCS);
  end;
  { outside the critical section, as the woken thread enters it at once }
  RTLEventSetEvent(FEvent);
end;

function TThrLock.Locked: Boolean;
begin
  EnterCriticalSection(FCS);
  Result := FLocked;
  LeaveCriticalSection(FCS);
end;

function TThrLock.Repr: string;
begin
  if Locked then
    Result := '<locked'
  else
    Result := '<unlocked';
  Result := Result + ' _thread.lock object at ' + AddrOf(Self) + '>';
end;

{ a lock that its owner can take again }
procedure TThrRLock.AtForkReinit;
begin
  FLock.AtForkReinit;
  FOwner := 0;
  FCount := 0;
end;

constructor TThrRLock.Create;
begin
  inherited Create;
  FLock := TThrLock.Create;
end;

destructor TThrRLock.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

function TThrRLock.Acquire(Blocking: Boolean; Timeout: Double): Boolean;
var
  Us: Int64;
  Tid: QWord;
begin
  Us := ParseAcquire(Blocking, Timeout);
  Tid := ThreadingGetIdent;
  { the owner only counts up }
  if (FCount > 0) and (FOwner = Tid) then
  begin
    if FCount = High(QWord) then
      PyRaise('OverflowError', 'Internal lock count overflowed');
    Inc(FCount);
    Exit(True);
  end;
  Result := AcquireTimed(FLock, Us);
  if Result then
  begin
    FOwner := Tid;
    FCount := 1;
  end;
end;

{ the lock is free when each Acquire has had its Release }
procedure TThrRLock.Release;
begin
  if (FCount = 0) or (FOwner <> ThreadingGetIdent) then
    PyRaise('RuntimeError', 'cannot release un-acquired lock');
  Dec(FCount);
  if FCount = 0 then
  begin
    FOwner := 0;
    FLock.Release;
  end;
end;

{ for Condition: takes the lock back with the old count }
procedure TThrRLock.AcquireRestore(const State: TThrRLockState);
begin
  AcquireTimed(FLock, -1);
  FOwner := State.Owner;
  FCount := State.Count;
end;

{ gives the lock up completely and tells how often it was held }
function TThrRLock.ReleaseSave: TThrRLockState;
begin
  if FCount = 0 then
    PyRaise('RuntimeError', 'cannot release un-acquired lock');
  Result.Owner := FOwner;
  Result.Count := FCount;
  FCount := 0;
  FOwner := 0;
  FLock.Release;
end;

function TThrRLock.IsOwned: Boolean;
begin
  Result := (FCount > 0) and (FOwner = ThreadingGetIdent);
end;

{ how often the calling thread holds the lock }
function TThrRLock.RecursionCount: QWord;
begin
  if FOwner = ThreadingGetIdent then
    Result := FCount
  else
    Result := 0;
end;

function TThrRLock.Repr: string;
begin
  if FCount > 0 then
    Result := '<locked'
  else
    Result := '<unlocked';
  Result := Result + ' _thread.RLock object owner=' + IntToStr(FOwner) +
    ' count=' + IntToStr(FCount) + ' at ' + AddrOf(Self) + '>';
end;

{ both kinds of lock can be used in a condition }
function LockRepr(L: TObject): string;
begin
  if L is TThrRLock then
    Result := TThrRLock(L).Repr
  else
    Result := TThrLock(L).Repr;
end;

{ ---- Condition ---- }

{ without a lock the condition makes its own RLock }
constructor TThrCondition.Create(ALock: TObject);
begin
  inherited Create;
  if ALock = nil then
  begin
    ALock := TThrRLock.Create;
    FOwnsLock := True;
  end
  else if not ((ALock is TThrLock) or (ALock is TThrRLock)) then
    PyRaise('TypeError', 'Condition needs a Lock or an RLock');
  FLock := ALock;
end;

procedure TThrCondition.AtForkReinit;
begin
  if FLock is TThrRLock then
    TThrRLock(FLock).AtForkReinit
  else
    TThrLock(FLock).AtForkReinit;
  FWaiters := nil;
end;

destructor TThrCondition.Destroy;
begin
  if FOwnsLock then
    FLock.Free;
  inherited Destroy;
end;

{ the same as for the lock itself }
function TThrCondition.Acquire(Blocking: Boolean; Timeout: Double): Boolean;
begin
  if FLock is TThrRLock then
    Result := TThrRLock(FLock).Acquire(Blocking, Timeout)
  else
    Result := TThrLock(FLock).Acquire(Blocking, Timeout);
end;

procedure TThrCondition.Release;
begin
  if FLock is TThrRLock then
    TThrRLock(FLock).Release
  else
    TThrLock(FLock).Release;
end;

{ what to remember of the lock while waiting }
function TThrCondition.ReleaseSave: TThrRLockState;
begin
  if FLock is TThrRLock then
    Result := TThrRLock(FLock).ReleaseSave
  else
  begin
    TThrLock(FLock).Release;           { No state to save }
    Result.Count := 0;
    Result.Owner := 0;
  end;
end;

procedure TThrCondition.AcquireRestore(const X: TThrRLockState);
begin
  if FLock is TThrRLock then
    TThrRLock(FLock).AcquireRestore(X)
  else
    TThrLock(FLock).Acquire;           { Ignore saved state }
end;

{ a plain lock has no owner, so being locked must do }
function TThrCondition.IsOwned: Boolean;
begin
  if FLock is TThrRLock then
    Exit(TThrRLock(FLock).IsOwned);
  { Return True if lock is owned by current_thread. }
  if TThrLock(FLock).Acquire(False) then
  begin
    TThrLock(FLock).Release;
    Result := False;
  end
  else
    Result := True;
end;

{ takes W out of the list, if it is there }
procedure TThrCondition.RemoveWaiter(W: TThrLock);
var
  I, J: Integer;
begin
  for I := 0 to High(FWaiters) do
    if FWaiters[I] = W then
    begin
      for J := I to High(FWaiters) - 1 do
        FWaiters[J] := FWaiters[J + 1];
      SetLength(FWaiters, Length(FWaiters) - 1);
      Exit;
    end;
end;

function TThrCondition.Wait(Timeout: Double): Boolean;
var
  Waiter: TThrLock;
  Saved: TThrRLockState;
  GotIt, Found: Boolean;
  I: Integer;
begin
  { the lock must be held, or a notification could be lost }
  if not IsOwned then
    PyRaise('RuntimeError', 'cannot wait on un-acquired lock');
  { each waiting thread has its own lock, already taken; notify frees it }
  Waiter := TThrLock.Create;
  Waiter.Acquire;
  SetLength(FWaiters, Length(FWaiters) + 1);
  FWaiters[High(FWaiters)] := Waiter;
  { from here on others can take the lock and notify }
  Saved := ReleaseSave;
  GotIt := False;
  try
    if IsNone(Timeout) then
    begin
      Waiter.Acquire;
      GotIt := True;
    end
    else if Timeout > 0 then
      GotIt := Waiter.Acquire(True, Timeout)
    else
      GotIt := Waiter.Acquire(False);
    Result := GotIt;
  { whatever happens, the caller gets the lock back }
  finally
    AcquireRestore(Saved);
    if not GotIt then
      RemoveWaiter(Waiter);
    { the waiter is gone from the queue either way (notify removed
      it, or we did); free it once nobody can release it }
    Found := False;
    for I := 0 to High(FWaiters) do
      if FWaiters[I] = Waiter then
        Found := True;
    if not Found then
      Waiter.Free;
  end;
end;

{ waits until Predicate is true; False when the time is up first }
function TThrCondition.WaitFor(Predicate: TThrPredicate;
  Timeout: Double): Boolean;
var
  EndTime, WaitTime: Double;
  HasEnd: Boolean;
begin
  HasEnd := False;
  EndTime := 0;
  WaitTime := Timeout;
  Result := Predicate();
  while not Result do
  begin
    if not IsNone(WaitTime) then
    begin
      { the end is fixed at the first wait }
      if not HasEnd then
      begin
        EndTime := MonoTime + WaitTime;
        HasEnd := True;
      end
      else
      begin
        WaitTime := EndTime - MonoTime;
        if WaitTime <= 0 then
          Break;
      end;
    end;
    Wait(WaitTime);
    Result := Predicate();
  end;
end;

{ wakes up to N threads, the longest waiting first }
procedure TThrCondition.Notify(N: Int64);
var
  Waiter: TThrLock;
begin
  if not IsOwned then
    PyRaise('RuntimeError', 'cannot notify on un-acquired lock');
  while (Length(FWaiters) > 0) and (N > 0) do
  begin
    Waiter := FWaiters[0];
    RemoveWaiter(Waiter);
    try
      Waiter.Release;
      Dec(N);
    { this waiter has been freed already; it does not count }
    except
      on EThreadingError do
        ;
    end;
  end;
end;

procedure TThrCondition.NotifyAll;
begin
  Notify(Length(FWaiters));
end;

function TThrCondition.WaiterCount: Integer;
begin
  Result := Length(FWaiters);
end;

function TThrCondition.Repr: string;
begin
  Result := '<Condition(' + LockRepr(FLock) + ', ' +
    IntToStr(Length(FWaiters)) + ')>';
end;

{ ---- Semaphore ---- }

{ the lock of the condition belongs to the semaphore }
constructor TThrSemaphore.Create(AValue: Int64);
begin
  inherited Create;
  if AValue < 0 then
    PyRaise('ValueError', 'semaphore initial value must be >= 0');
  FCond := TThrCondition.Create(TThrLock.Create);
  FCond.FOwnsLock := True;
  FValue := AValue;
end;

destructor TThrSemaphore.Destroy;
begin
  FCond.Free;
  inherited Destroy;
end;

function TThrSemaphore.Repr: string;
begin
  Result := '<threading.Semaphore at ' + AddrOf(Self) + ': value=' +
    IntToStr(FValue) + '>';
end;

function TThrSemaphore.Acquire(Blocking: Boolean; Timeout: Double): Boolean;
var
  EndTime: Double;
  HasEnd, Done: Boolean;
begin
  if (not Blocking) and (not IsNone(Timeout)) then
    PyRaise('ValueError', 'can''t specify timeout for non-blocking acquire');
  Result := False;
  HasEnd := False;
  EndTime := 0;
  FCond.Acquire;
  try
    Done := False;
    { the loop is needed, as another thread may take the value first }
    while FValue = 0 do
    begin
      if not Blocking then
      begin
        Done := True;
        Break;
      end;
      if not IsNone(Timeout) then
      begin
        { the remaining time gets less with each round }
        if not HasEnd then
        begin
          EndTime := MonoTime + Timeout;
          HasEnd := True;
        end
        else
        begin
          Timeout := EndTime - MonoTime;
          if Timeout <= 0 then
          begin
            Done := True;
            Break;
          end;
        end;
      end;
      FCond.Wait(Timeout);
    end;
    { the value is above 0 and the lock is held }
    if not Done then
    begin
      Dec(FValue);
      Result := True;
    end;
  finally
    FCond.Release;
  end;
end;

procedure TThrSemaphore.Release(N: Int64);
begin
  if N < 1 then
    PyRaise('ValueError', 'n must be one or more');
  FCond.Acquire;
  try
    Inc(FValue, N);
    FCond.Notify(N);
  finally
    FCond.Release;
  end;
end;

{ a release too many is an error with this one }
constructor TThrBoundedSemaphore.Create(AValue: Int64);
begin
  inherited Create(AValue);
  FInitialValue := AValue;
end;

function TThrBoundedSemaphore.Repr: string;
begin
  Result := '<threading.BoundedSemaphore at ' + AddrOf(Self) + ': value=' +
    IntToStr(FValue) + '/' + IntToStr(FInitialValue) + '>';
end;

procedure TThrBoundedSemaphore.Release(N: Int64);
begin
  if N < 1 then
    PyRaise('ValueError', 'n must be one or more');
  FCond.Acquire;
  try
    if FValue + N > FInitialValue then
      PyRaise('ValueError', 'Semaphore released too many times');
    Inc(FValue, N);
    FCond.Notify(N);
  finally
    FCond.Release;
  end;
end;

{ a flag that threads can wait for }
{ ---- Event ---- }

procedure TThrEvent.AtForkReinit;
begin
  FCond.AtForkReinit;
end;

constructor TThrEvent.Create;
begin
  inherited Create;
  FCond := TThrCondition.Create(TThrLock.Create);
  FCond.FOwnsLock := True;
  FFlag := False;
end;

destructor TThrEvent.Destroy;
begin
  FCond.Free;
  inherited Destroy;
end;

function TThrEvent.Repr: string;
begin
  Result := '<threading.Event at ' + AddrOf(Self) + ': ';
  if FFlag then
    Result := Result + 'set>'
  else
    Result := Result + 'unset>';
end;

function TThrEvent.IsSet: Boolean;
begin
  Result := FFlag;
end;

{ wakes all waiting threads }
procedure TThrEvent.SetEvent;
begin
  FCond.Acquire;
  try
    FFlag := True;
    FCond.NotifyAll;
  finally
    FCond.Release;
  end;
end;

procedure TThrEvent.Clear;
begin
  FCond.Acquire;
  try
    FFlag := False;
  finally
    FCond.Release;
  end;
end;

{ at once if the flag is set, else until it is or the time is up }
function TThrEvent.Wait(Timeout: Double): Boolean;
begin
  FCond.Acquire;
  try
    Result := FFlag;
    if not Result then
      Result := FCond.Wait(Timeout);
  finally
    FCond.Release;
  end;
end;

{ lets the threads go on when all have arrived }
{ ---- Barrier ---- }

constructor TThrBarrier.Create(AParties: Int64; AAction: TThrAction;
  ATimeout: Double);
begin
  inherited Create;
  if AParties < 1 then
    PyRaise('ValueError', 'parties must be >= 1');
  FCond := TThrCondition.Create(TThrLock.Create);
  FCond.FOwnsLock := True;
  FAction := AAction;
  FTimeout := ATimeout;
  FParties := AParties;
  { 0 filling, 1 draining, -1 resetting, -2 broken }
  FState := 0;
  FCount := 0;
end;

destructor TThrBarrier.Destroy;
begin
  FCond.Free;
  inherited Destroy;
end;

function TThrBarrier.Repr: string;
begin
  if Broken then
    Result := '<threading.Barrier at ' + AddrOf(Self) + ': broken>'
  else
    Result := '<threading.Barrier at ' + AddrOf(Self) + ': waiters=' +
      IntToStr(NWaiting) + '/' + IntToStr(Parties) + '>';
end;

{ used by all threads that find the barrier broken }
procedure RaiseBroken;
begin
  raise EBrokenBarrierError.CreatePy('threading.BrokenBarrierError', '');
end;

function TThrBarrier.Wait(Timeout: Double): Int64;
var
  Index: Int64;
begin
  { the timeout of the barrier unless another is given }
  if IsNone(Timeout) then
    Timeout := FTimeout;
  FCond.Acquire;
  try
    Enter; { Block while the barrier drains. }
    { each thread gets another number, from 0 up }
    Index := FCount;
    Inc(FCount);
    try
      if Index + 1 = FParties then
        { We release the barrier }
        DoRelease
      else
        { We wait until someone releases us }
        DoWait(Timeout);
      Result := Index;
    finally
      Dec(FCount);
      { Wake up any threads waiting for barrier to drain. }
      DoExit;
    end;
  finally
    FCond.Release;
  end;
end;

procedure TThrBarrier.Enter;
begin
  while (FState = -1) or (FState = 1) do
    { It is draining or resetting, wait until done }
    FCond.Wait;
  { see if the barrier is in a broken state }
  if FState < 0 then
    RaiseBroken;
end;

procedure TThrBarrier.DoRelease;
begin
  try
    if Assigned(FAction) then
      FAction();
    { enter draining state }
    FState := 1;
    FCond.NotifyAll;
  except
    { an exception during the _action handler.  Break and reraise }
    DoBreak;
    raise;
  end;
end;

{ a method, as WaitFor needs a predicate }
function TThrBarrier.StateNotFilling: Boolean;
begin
  Result := FState <> 0;
end;

procedure TThrBarrier.DoWait(Timeout: Double);
begin
  if not FCond.WaitFor(@StateNotFilling, Timeout) then
  begin
    { timed out.  Break the barrier }
    DoBreak;
    RaiseBroken;
  end;
  if FState < 0 then
    RaiseBroken;
end;

{ the last thread to leave opens the barrier again }
procedure TThrBarrier.DoExit;
begin
  if FCount = 0 then
    if (FState = -1) or (FState = 1) then
    begin
      { resetting or draining }
      FState := 0;
      FCond.NotifyAll;
    end;
end;

procedure TThrBarrier.Reset;
begin
  FCond.Acquire;
  try
    if FCount > 0 then
    begin
      if FState = 0 then
        { reset the barrier, waking up threads }
        FState := -1
      else if FState = -2 then
        { was broken, set it to reset state which clears when the last
          thread exits }
        FState := -1;
    end
    else
      FState := 0;
    FCond.NotifyAll;
  finally
    FCond.Release;
  end;
end;

{ all waiting threads get an error }
procedure TThrBarrier.Abort;
begin
  FCond.Acquire;
  try
    DoBreak;
  finally
    FCond.Release;
  end;
end;

procedure TThrBarrier.DoBreak;
begin
  FState := -2;
  FCond.NotifyAll;
end;

{ how many threads the barrier waits for }
function TThrBarrier.Parties: Int64;
begin
  Result := FParties;
end;

{ only the threads of the filling phase count }
function TThrBarrier.NWaiting: Int64;
begin
  if FState = 0 then
    Result := FCount
  else
    Result := 0;
end;

function TThrBarrier.Broken: Boolean;
begin
  Result := FState = -2;
end;

{ the lists of all threads, as module variables like in Python }
{ ---- the thread registry ---- }

var
  FCounter: LongInt = 0;
  FActiveLimboLock: TThrRLock = nil;
  FActive: TThrThreadArray;      { _active (by ident) }
  { threads that Start has made but that do not run yet }
  FLimbo: TThrThreadArray;
  FShutdownLocksLock: TThrLock = nil;
  { one lock for each thread that the end of the program must wait for }
  FShutdownLocks: array of TThrLock;
  FMainThread: TThrThread = nil;
  { made for threads that were started by other means }
  FDummies: TThrThreadArray;
  FStackSize: SizeUInt = 0;
  FAtExits: array of TThrTarget;
  FShuttingDown: Boolean = False;
  { guards the lists of thread-local data }
  { guards FLocals and FDangling }
  FLocalsLock: TRTLCriticalSection;
  { all thread objects, started or not }
  FDangling: TThrThreadArray;
  FLocals: array of TThrLocal;

{ each default name has a new number }
function NewName(const Template: string): string;
begin
  Result := Format(Template, [InterLockedIncrement(FCounter)]);
end;

{ the order of the others stays }
procedure RemoveFrom(var A: TThrThreadArray; T: TThrThread);
var
  I, J: Integer;
begin
  for I := 0 to High(A) do
    if A[I] = T then
    begin
      for J := I to High(A) - 1 do
        A[J] := A[J + 1];
      SetLength(A, Length(A) - 1);
      Exit;
    end;
end;

procedure AddTo(var A: TThrThreadArray; T: TThrThread);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := T;
end;

{ nil if no known thread has this number }
function ActiveByIdent(AIdent: QWord): TThrThread;
var
  I: Integer;
begin
  for I := 0 to High(FActive) do
    if FActive[I].FIdent = AIdent then
      Exit(FActive[I]);
  Result := nil;
end;

{ _active[ident] = thread }
procedure SetActive(T: TThrThread);
var
  I: Integer;
begin
  { numbers are used again after a thread has ended }
  for I := 0 to High(FActive) do
    if FActive[I].FIdent = T.FIdent then
    begin
      FActive[I] := T;
      Exit;
    end;
  AddTo(FActive, T);
end;

{ the caller holds FShutdownLocksLock }
procedure MaintainShutdownLocks;
var
  I, N: Integer;
begin
  { If a lock was released, the corresponding thread has exited }
  { move the others together at the front }
  N := 0;
  for I := 0 to High(FShutdownLocks) do
    if FShutdownLocks[I].Locked then
    begin
      FShutdownLocks[N] := FShutdownLocks[I];
      Inc(N);
    end;
  SetLength(FShutdownLocks, N);
end;

{ the lock is about to be freed, so forget it }
procedure DropShutdownLock(L: TThrLock);
var
  I, N: Integer;
begin
  FShutdownLocksLock.Acquire;
  try
    N := 0;
    for I := 0 to High(FShutdownLocks) do
      if FShutdownLocks[I] <> L then
      begin
        FShutdownLocks[N] := FShutdownLocks[I];
        Inc(N);
      end;
    SetLength(FShutdownLocks, N);
  finally
    FShutdownLocksLock.Release;
  end;
end;

{ data that each thread sees on its own }
{ ---- local ---- }

{ a thread has ended: throw its data away in all the objects }
procedure LocalsDrop(AIdent: QWord);
var
  I: Integer;
begin
  EnterCriticalSection(FLocalsLock);
  try
    for I := 0 to High(FLocals) do
      FLocals[I].Drop(AIdent);
  finally
    LeaveCriticalSection(FLocalsLock);
  end;
end;

{ the object goes into the list, so that LocalsDrop finds it }
constructor TThrLocal.Create;
begin
  inherited Create;
  EnterCriticalSection(FLocalsLock);
  try
    SetLength(FLocals, Length(FLocals) + 1);
    FLocals[High(FLocals)] := Self;
  finally
    LeaveCriticalSection(FLocalsLock);
  end;
end;

destructor TThrLocal.Destroy;
var
  I, J: Integer;
begin
  EnterCriticalSection(FLocalsLock);
  try
    for I := 0 to High(FLocals) do
      if FLocals[I] = Self then
      begin
        for J := I to High(FLocals) - 1 do
          FLocals[J] := FLocals[J + 1];
        SetLength(FLocals, Length(FLocals) - 1);
        Break;
      end;
  finally
    LeaveCriticalSection(FLocalsLock);
  end;
  inherited Destroy;
end;

{ one entry for each thread that has set something }
{ the calling thread's dictionary (caller holds FLocalsLock) }
function TThrLocal.Slot(AddIt: Boolean): Integer;
var
  Me: QWord;
  I: Integer;
begin
  Me := ThreadingGetIdent;
  for I := 0 to High(FIdents) do
    if FIdents[I] = Me then
      Exit(I);
  { reading does not make an entry }
  if not AddIt then
    Exit(-1);
  Result := Length(FIdents);
  SetLength(FIdents, Result + 1);
  SetLength(FNames, Result + 1);
  SetLength(FValues, Result + 1);
  FIdents[Result] := Me;
  FNames[Result] := nil;
  FValues[Result] := nil;
end;

{ closes the gap in all three arrays }
procedure TThrLocal.Drop(AIdent: QWord);
var
  I, J: Integer;
begin
  for I := 0 to High(FIdents) do
    if FIdents[I] = AIdent then
    begin
      for J := I to High(FIdents) - 1 do
      begin
        FIdents[J] := FIdents[J + 1];
        FNames[J] := FNames[J + 1];
        FValues[J] := FValues[J + 1];
      end;
      SetLength(FIdents, Length(FIdents) - 1);
      SetLength(FNames, Length(FNames) - 1);
      SetLength(FValues, Length(FValues) - 1);
      Exit;
    end;
end;

procedure NoAttr(const ClassText, AName: string);
begin
  PyRaise('AttributeError', '''' + ClassText +
    ''' object has no attribute ''' + AName + '''');
end;

procedure TThrLocal.InitThread;
begin
  { nothing for local itself }
end;

function TThrLocal.PyClassName: string;
begin
  Result := '_thread._local';
end;

procedure TThrLocal.AfterConstruction;
begin
  inherited AfterConstruction;
  EnsureInit;
end;

procedure TThrLocal.EnsureInit;
begin
  EnterCriticalSection(FLocalsLock);
  try
    if Slot(False) >= 0 then
      Exit;
    { first, because InitThread uses the attributes }
    Slot(True);
  finally
    LeaveCriticalSection(FLocalsLock);
  end;
  try
    InitThread;
  except
    EnterCriticalSection(FLocalsLock);
    Drop(ThreadingGetIdent);
    LeaveCriticalSection(FLocalsLock);
    raise;
  end;
end;

function TThrLocal.GetAttr(const AName: string): TJsonValue;
var
  S, I: Integer;
begin
  EnsureInit;
  EnterCriticalSection(FLocalsLock);
  try
    { no entry means that this thread has set nothing yet }
    S := Slot(False);
    if S >= 0 then
      for I := 0 to High(FNames[S]) do
        if FNames[S][I] = AName then
          Exit(FValues[S][I]);
  finally
    LeaveCriticalSection(FLocalsLock);
  end;
  { outside the critical section }
  NoAttr(PyClassName, AName);
  Result := JsonNull;
end;

procedure TThrLocal.SetAttr(const AName: string; const V: TJsonValue);
var
  S, I: Integer;
begin
  EnsureInit;
  EnterCriticalSection(FLocalsLock);
  try
    S := Slot(True);
    { replace the value, or add it at the end }
    for I := 0 to High(FNames[S]) do
      if FNames[S][I] = AName then
      begin
        FValues[S][I] := V;
        Exit;
      end;
    SetLength(FNames[S], Length(FNames[S]) + 1);
    SetLength(FValues[S], Length(FValues[S]) + 1);
    FNames[S][High(FNames[S])] := AName;
    FValues[S][High(FValues[S])] := V;
  finally
    LeaveCriticalSection(FLocalsLock);
  end;
end;

procedure TThrLocal.DelAttr(const AName: string);
var
  S, I, J: Integer;
begin
  EnsureInit;
  EnterCriticalSection(FLocalsLock);
  try
    S := Slot(False);
    if S >= 0 then
      for I := 0 to High(FNames[S]) do
        if FNames[S][I] = AName then
        begin
          for J := I to High(FNames[S]) - 1 do
          begin
            FNames[S][J] := FNames[S][J + 1];
            FValues[S][J] := FValues[S][J + 1];
          end;
          SetLength(FNames[S], Length(FNames[S]) - 1);
          SetLength(FValues[S], Length(FValues[S]) - 1);
          Exit;
        end;
  finally
    LeaveCriticalSection(FLocalsLock);
  end;
  NoAttr(PyClassName, AName);
end;

function TThrLocal.HasAttr(const AName: string): Boolean;
var
  S, I: Integer;
begin
  EnsureInit;
  Result := False;
  EnterCriticalSection(FLocalsLock);
  try
    S := Slot(False);
    if S >= 0 then
      for I := 0 to High(FNames[S]) do
        if FNames[S][I] = AName then
          Exit(True);
  finally
    LeaveCriticalSection(FLocalsLock);
  end;
end;

{ the thread object, with a runner that owns the thread of the system }
{ ---- Thread ---- }

{ the procedure that the system starts }
function RunnerMain(P: Pointer): PtrInt;
begin
  { _bootstrap_inner hands every exception to excepthook; anything that
    still escapes ends just this thread, as an RTL TThread would }
  try
    TThrRunner(P).Execute;
  except
  end;
  Result := 0;
end;

constructor TThrRunner.CreateFor(AOwner: TThrThread; AStackSize: SizeUInt);
var
  Id: TThreadID;
begin
  inherited Create;
  FOwner := AOwner;
  if AStackSize = 0 then
    AStackSize := DefaultStackSize;
  { BeginThread is used, as TThread would add its own exception handling }
  FHandle := BeginThread(@RunnerMain, Pointer(Self), Id, AStackSize);
  if FHandle = TThreadID(0) then
    raise EThread.Create('Failed to create new thread');
end;

{ a thread can be waited for only once }
procedure TThrRunner.WaitFor;
begin
  if FJoined then
    Exit;
  WaitForThreadTerminate(FHandle, 0);
  FJoined := True;
end;

{ waits for the end, so nothing uses the object afterwards }
procedure TThrRunner.Forget;
begin
  FHandle := TThreadID(0);
  FJoined := True;
end;

destructor TThrRunner.Destroy;
begin
  if FHandle <> TThreadID(0) then
  begin
    WaitFor;
    CloseThread(FHandle);
  end;
  inherited Destroy;
end;

procedure TThrRunner.Execute;
var
  O: TThrThread;
  Sentinel: TThrLock;
begin
  O := FOwner;
  try
    O.Bootstrap;
  finally
    { the thread state goes: its locals, then the sentinel lock that
      join() waits for; O may be freed as soon as that is released }
    LocalsDrop(ThreadingGetIdent);
    { keep the lock, as the owner may be gone in a moment }
    Sentinel := O.FSentinel;
    if (Sentinel <> nil) and Sentinel.Locked then
      Sentinel.Release;
  end;
end;

{ the common part of the constructors }
procedure TThrThread.Init(const AName: string; ADaemon: TThrDaemon;
  const ATargetName: string; HasTarget: Boolean);
var
  TargetName: string;
begin
  if AName <> '' then
    FName := AName
  else
  begin
    { a default name; with the name of the target, if that is known }
    FName := NewName('Thread-%d');
    if HasTarget then
    begin
      TargetName := ATargetName;
      if TargetName = '' then
      begin
        { only published methods have a name at run time }
        if Assigned(FTarget) then
          TargetName := TObject(TMethod(FTarget).Data).MethodName(
            TMethod(FTarget).Code)
        else if Assigned(FArgsTarget) then
          TargetName := TObject(TMethod(FArgsTarget).Data).MethodName(
            TMethod(FArgsTarget).Code);
      end;
      if TargetName <> '' then
        FName := FName + ' (' + TargetName + ')';
    end;
  end;
  { the default is taken from the thread that makes the new one }
  if ADaemon <> tdInherit then
    FDaemonic := ADaemon = tdTrue
  else
    FDaemonic := ThreadingCurrentThread.Daemon;
  FIdent := 0;
  FNativeId := 0;
  FTStateLock := nil;
  FStarted := TThrEvent.Create;
  FIsStopped := False;
  { for ThreadingAfterFork }
  EnterCriticalSection(FLocalsLock);
  SetLength(FDangling, Length(FDangling) + 1);
  FDangling[High(FDangling)] := Self;
  LeaveCriticalSection(FLocalsLock);
  { _make_invoke_excepthook }
  { kept, as the variable may be cleared when the program ends }
  FOldExceptHook := ThreadingExceptHook;
  if not Assigned(FOldExceptHook) then
    PyRaise('RuntimeError', 'threading.excepthook is None');
end;

{ a thread whose class overrides Run }
constructor TThrThread.Create(const AName: string; ADaemon: TThrDaemon);
begin
  inherited Create;
  FArgs := PyTuple([]);
  FKwargs := JsonObject(nil, []);
  Init(AName, ADaemon, '', False);
end;

{ a thread that calls a method without arguments }
constructor TThrThread.CreateTarget(ATarget: TThrTarget; const AName: string;
  ADaemon: TThrDaemon; const ATargetName: string);
begin
  inherited Create;
  FTarget := ATarget;
  FArgs := PyTuple([]);
  FKwargs := JsonObject(nil, []);
  Init(AName, ADaemon, ATargetName, Assigned(ATarget));
end;

{ a thread that calls a method with arguments in JSON values }
constructor TThrThread.CreateArgs(ATarget: TThrArgsTarget; const AArgs,
  AKwargs: TJsonValue; const AName: string; ADaemon: TThrDaemon;
  const ATargetName: string);
begin
  inherited Create;
  FArgsTarget := ATarget;
  FArgs := AArgs;
  if AKwargs.Kind = jkNull then
    FKwargs := JsonObject(nil, [])
  else
    FKwargs := AKwargs;
  Init(AName, ADaemon, ATargetName, Assigned(ATarget));
end;

{ waits for the thread, as it uses this object }
destructor TThrThread.Destroy;
var
  I: Integer;
begin
  EnterCriticalSection(FLocalsLock);
  for I := High(FDangling) downto 0 do
    if FDangling[I] = Self then
    begin
      FDangling[I] := FDangling[High(FDangling)];
      SetLength(FDangling, High(FDangling));
      Break;
    end;
  LeaveCriticalSection(FLocalsLock);
  if FRunner <> nil then
  begin
    FRunner.WaitFor;
    FreeAndNil(FRunner);
  end;
  if FSentinel <> nil then
  begin
    { the lock may still be in the list of the shutdown }
    DropShutdownLock(FSentinel);
    FreeAndNil(FSentinel);
  end;
  FStarted.Free;
  inherited Destroy;
end;

function TThrThread.PyClassName: string;
begin
  Result := 'Thread';
end;

function TThrThread.Repr: string;
var
  Status: string;
begin
  Status := 'initial';
  if FStarted.IsSet then
    Status := 'started';
  IsAlive; { easy way to get ._is_stopped set when appropriate }
  if FIsStopped then
    Status := 'stopped';
  if FDaemonic then
    Status := Status + ' daemon';
  if FIdent <> 0 then
    Status := Status + ' ' + IntToStr(FIdent);
  Result := '<' + PyClassName + '(' + FName + ', ' + Status + ')>';
end;

procedure TThrThread.Start;
begin
  if FStarted.IsSet then
    PyRaise('RuntimeError', 'threads can only be started once');
  FActiveLimboLock.Acquire;
  try
    AddTo(FLimbo, Self);
  finally
    FActiveLimboLock.Release;
  end;
  { limbo until the thread runs and enters itself }
  try
    FRunner := TThrRunner.CreateFor(Self, FStackSize);
  except
    FActiveLimboLock.Acquire;
    try
      RemoveFrom(FLimbo, Self);
    finally
      FActiveLimboLock.Release;
    end;
    PyRaise('RuntimeError', 'can''t start new thread');
  end;
  { wait until the thread has set its number }
  FStarted.Wait;
end;

{ descendants override this; the default calls the target }
procedure TThrThread.Run;
begin
  if Assigned(FTarget) then
    FTarget()
  else if Assigned(FArgsTarget) then
    FArgsTarget(FArgs, FKwargs);
end;

procedure TThrThread.Bootstrap;
begin
  BootstrapInner;
end;

procedure TThrThread.SetIdent;
begin
  FIdent := ThreadingGetIdent;
end;

procedure TThrThread.SetNativeId;
begin
  FNativeId := ThreadingGetNativeId;
end;

{ join() waits for this lock }
procedure TThrThread.SetTStateLock;
begin
  { _set_sentinel: a lock released when the thread state goes }
  FSentinel := TThrLock.Create;
  FTStateLock := FSentinel;
  FTStateLock.Acquire;
  { the program does not wait for daemon threads }
  if not Daemon then
  begin
    FShutdownLocksLock.Acquire;
    try
      MaintainShutdownLocks;
      SetLength(FShutdownLocks, Length(FShutdownLocks) + 1);
      FShutdownLocks[High(FShutdownLocks)] := FTStateLock;
    finally
      FShutdownLocksLock.Release;
    end;
  end;
end;

procedure TThrThread.BootstrapInner;
begin
  try
    SetIdent;
    SetTStateLock;
    SetNativeId;
    { lets Start in the other thread return }
    FStarted.SetEvent;
    FActiveLimboLock.Acquire;
    try
      SetActive(Self);
      RemoveFrom(FLimbo, Self);
    finally
      FActiveLimboLock.Release;
    end;
    try
      Run;
    except
      { no exception leaves the thread }
      on E: TObject do
        InvokeExceptHook(E);
    end;
  { in any case the thread is no longer listed }
  finally
    Delete;
  end;
end;

{ called by whoever notices first that the thread has ended }
procedure TThrThread.Stop;
begin
  FIsStopped := True;
  FTStateLock := nil;
  if not Daemon then
  begin
    FShutdownLocksLock.Acquire;
    try
      MaintainShutdownLocks;
    finally
      FShutdownLocksLock.Release;
    end;
  end;
end;

procedure TThrThread.Delete;
var
  T: TThrThread;
begin
  { the entry of this number, not simply Self }
  { Remove current thread from the dict of currently running threads. }
  FActiveLimboLock.Acquire;
  try
    T := ActiveByIdent(ThreadingGetIdent);
    if T = nil then
      PyRaise('KeyError', IntToStr(ThreadingGetIdent));
    RemoveFrom(FActive, T);
  finally
    FActiveLimboLock.Release;
  end;
end;

{ waits for the end of the thread }
procedure TThrThread.Join(Timeout: Double);
begin
  if not FStarted.IsSet then
    PyRaise('RuntimeError', 'cannot join thread before it is started');
  if Self = ThreadingCurrentThread then
    PyRaise('RuntimeError', 'cannot join current thread');
  if IsNone(Timeout) then
    WaitForTStateLock
  else
    WaitForTStateLock(True, Max(Timeout, 0));
end;

procedure TThrThread.WaitForTStateLock(Block: Boolean; Timeout: Double);
var
  L: TThrLock;
begin
  L := FTStateLock;
  { nil: the end has been noticed before }
  if L = nil then
    Exit;
  { the lock is free, so the thread is gone }
  if L.Acquire(Block, Timeout) then
  begin
    L.Release;
    Stop;
  end;
end;

procedure TThrThread.PutName(const AName: string);
begin
  FName := AName;
end;

function TThrThread.IsAlive: Boolean;
begin
  if FIsStopped or not FStarted.IsSet then
    Exit(False);
  { without waiting: just see if the lock is free }
  WaitForTStateLock(False);
  Result := not FIsStopped;
end;

procedure Deprecated(const Msg: string);
begin
  Warnings.Warn(Msg, EDeprecationWarning);
end;

function TThrThread.IsDaemon: Boolean;
begin
  Deprecated('isDaemon() is deprecated, get the daemon attribute instead');
  Result := Daemon;
end;

procedure TThrThread.SetDaemon(ADaemon: Boolean);
begin
  Deprecated('setDaemon() is deprecated, set the daemon attribute instead');
  Daemon := ADaemon;
end;

function TThrThread.GetName: string;
begin
  Deprecated('getName() is deprecated, get the name attribute instead');
  Result := Name;
end;

procedure TThrThread.SetName(const AName: string);
begin
  Deprecated('setName() is deprecated, set the name attribute instead');
  Name := AName;
end;

{ for the child of a fork: the locks may be held by threads that are gone }
procedure TThrThread.ResetInternalLocks(Alive: Boolean);
begin
  FStarted.AtForkReinit;
  if Alive then
  begin
    { nil once the program has ended its threads }
    if FTStateLock <> nil then
    begin
      FTStateLock.AtForkReinit;
      FTStateLock.Acquire;
    end;
    Exit;
  end;
  FIsStopped := True;
  FTStateLock := nil;
  if FRunner <> nil then
    { there is no such thread to wait for }
    FRunner.Forget;
end;

procedure TThrThread.PutDaemon(ADaemon: Boolean);
begin
  if FStarted.IsSet then
    PyRaise('RuntimeError', 'cannot set daemon status of active thread');
  FDaemonic := ADaemon;
end;

{ ---- excepthook ---- }

{ there is no traceback here, only the name and the message }
procedure ThreadingDefaultExceptHook(const Args: TThrExceptHookArgs);
var
  Name, Line: string;
begin
  { ending a thread with sys.exit is no error }
  if Args.ExcType = 'SystemExit' then
    Exit;
  if Args.Thread <> nil then
    Name := Args.Thread.Name
  else
    Name := IntToStr(ThreadingGetIdent);
  StderrWrite('Exception in thread ' + Name + ':'#10);
  if Args.ExcMessage = '' then
    Line := Args.ExcType
  else
    Line := Args.ExcType + ': ' + Args.ExcMessage;
  StderrWrite(Line + #10);
end;

{ collects what a hook gets to know }
function HookArgs(E: TObject; T: TThrThread): TThrExceptHookArgs;
begin
  Result.Thread := T;
  if E is Exception then
  begin
    Result.ExcValue := Exception(E);
    Result.ExcMessage := Exception(E).Message;
  end
  else
  begin
    Result.ExcValue := nil;
    Result.ExcMessage := '';
  end;
  Result.ExcType := ThreadingPyTypeOf(E);
end;

procedure TThrThread.InvokeExceptHook(E: TObject);
var
  Hook: TThrExceptHook;
  A: TThrExceptHookArgs;
  Msg: string;
begin
  try
    Hook := ThreadingExceptHook;
    { the variable was cleared: use the one from the start }
    if not Assigned(Hook) then
      Hook := FOldExceptHook;
    Hook(HookArgs(E, Self));
  { a hook that fails must not end the program }
  except
    on E2: TObject do
    begin
      StderrWrite('Exception in threading.excepthook:'#10);
      { sys.excepthook }
      A := HookArgs(E2, nil);
      if A.ExcMessage = '' then
        Msg := A.ExcType
      else
        Msg := A.ExcType + ': ' + A.ExcMessage;
      StderrWrite(Msg + #10);
    end;
  end;
end;

{ a thread that waits, then calls a function }
{ ---- Timer ---- }

constructor TThrTimer.CreateTimer(AInterval: Double; AFunction: TThrTarget);
begin
  inherited Create;
  FInterval := AInterval;
  FFunction := AFunction;
  FTimerArgs := PyTuple([]);
  FTimerKwargs := JsonObject(nil, []);
  FFinished := TThrEvent.Create;
end;

constructor TThrTimer.CreateTimerArgs(AInterval: Double;
  AFunction: TThrArgsTarget; const AArgs, AKwargs: TJsonValue);
begin
  inherited Create;
  FInterval := AInterval;
  FArgsFunction := AFunction;
  if AArgs.Kind = jkNull then
    FTimerArgs := JsonArray([])
  else
    FTimerArgs := AArgs;
  if AKwargs.Kind = jkNull then
    FTimerKwargs := JsonObject(nil, [])
  else
    FTimerKwargs := AKwargs;
  FFinished := TThrEvent.Create;
end;

{ the inherited destructor waits for the thread, which uses the event }
destructor TThrTimer.Destroy;
begin
  inherited Destroy;
  FFinished.Free;
end;

function TThrTimer.PyClassName: string;
begin
  Result := 'Timer';
end;

{ the waiting thread wakes up and sees that it is set }
procedure TThrTimer.Cancel;
begin
  FFinished.SetEvent;
end;

procedure TThrTimer.Run;
begin
  { True is not needed: the flag tells if Cancel was called }
  FFinished.Wait(FInterval);
  if not FFinished.IsSet then
  begin
    if Assigned(FFunction) then
      FFunction()
    else if Assigned(FArgsFunction) then
      FArgsFunction(FTimerArgs, FTimerKwargs);
  end;
  FFinished.SetEvent;
end;

{ the objects for threads that were not made here }
{ ---- _MainThread, _DummyThread ---- }

{ the thread that loads the unit; it runs already }
constructor TThrMainThread.CreateMain;
begin
  inherited Create('MainThread', tdFalse);
  SetTStateLock;
  FStarted.SetEvent;
  SetIdent;
  SetNativeId;
  FActiveLimboLock.Acquire;
  try
    SetActive(Self);
  finally
    FActiveLimboLock.Release;
  end;
end;

function TThrMainThread.PyClassName: string;
begin
  Result := '_MainThread';
end;

{ a daemon, as nobody knows when such a thread ends }
constructor TThrDummyThread.CreateDummy;
begin
  inherited Create(NewName('Dummy-%d'), tdTrue);
  FStarted.SetEvent;
  SetIdent;
  SetNativeId;
  FActiveLimboLock.Acquire;
  try
    SetActive(Self);
    AddTo(FDummies, Self);
  finally
    FActiveLimboLock.Release;
  end;
end;

{ nothing to stop, as its end cannot be seen }
procedure TThrDummyThread.Stop;
begin
end;

function TThrDummyThread.IsAlive: Boolean;
begin
  Result := True;
end;

procedure TThrDummyThread.Join(Timeout: Double);
begin
  PyRaise('AssertionError', 'cannot join a dummy thread');
end;

function TThrDummyThread.PyClassName: string;
begin
  Result := '_DummyThread';
end;

{ ---- module functions ---- }

function ThreadingCurrentThread: TThrThread;
begin
  FActiveLimboLock.Acquire;
  try
    { a thread that was started by other means gets a dummy object }
    Result := ActiveByIdent(ThreadingGetIdent);
  finally
    FActiveLimboLock.Release;
  end;
  if Result = nil then
    Result := TThrDummyThread.CreateDummy;
end;

function ThreadingMainThread: TThrThread;
begin
  Result := FMainThread;
end;

{ threads in limbo count as well }
function ThreadingActiveCount: Integer;
begin
  FActiveLimboLock.Acquire;
  try
    Result := Length(FActive) + Length(FLimbo);
  finally
    FActiveLimboLock.Release;
  end;
end;

{ a copy; the objects still belong to their owners }
function ThreadingEnumerate: TThrThreadArray;
var
  I: Integer;
begin
  FActiveLimboLock.Acquire;
  try
    Result := Copy(FActive);
    for I := 0 to High(FLimbo) do
      AddTo(Result, FLimbo[I]);
  finally
    FActiveLimboLock.Release;
  end;
end;

{ the least that CPython accepts }
const
  THREAD_STACK_MIN = $8000;

function ThreadingStackSize: Int64;
begin
  Result := FStackSize;
end;

{ gives the old size; the new one is for threads made from now on }
function ThreadingStackSize(Size: Int64): Int64;
begin
  Result := FStackSize;
  if Size < 0 then
    PyRaise('ValueError', 'size must be 0 or a positive value');
  if (Size <> 0) and (Size < THREAD_STACK_MIN) then
    PyRaise('ValueError', 'size not valid: ' + IntToStr(Size) + ' bytes');
  FStackSize := Size;
end;

{ called before the program waits for its threads }
procedure ThreadingRegisterAtExit(Proc: TThrTarget);
begin
  if FShuttingDown then
    PyRaise('RuntimeError', 'can''t register atexit after shutdown');
  SetLength(FAtExits, Length(FAtExits) + 1);
  FAtExits[High(FAtExits)] := Proc;
end;

{ to be called in the child of a fork }
procedure ThreadingAfterFork;
var
  T, Other: TThrThread;
begin
  { the old locks may be held by threads that do not exist here }
  FActiveLimboLock := TThrRLock.Create;
  FShutdownLocksLock := TThrLock.Create;
  InitCriticalSection(FLocalsLock);
  FShutdownLocks := nil;
  FShuttingDown := False;
  MainThreadID := GetCurrentThreadId;
  { only the thread that called fork goes on in the child }
  T := ActiveByIdent(ThreadingGetIdent);
  FActive := nil;
  FLimbo := nil;
  FDummies := nil;
  { whoever joins one of the others must not wait }
  for Other in Copy(FDangling) do
    if Other <> T then
      Other.ResetInternalLocks(False);
  if T = nil then
    T := TThrMainThread.CreateMain
  else
  begin
    T.ResetInternalLocks(True);
    if T is TThrDummyThread then
    begin
      { it is an object of the other class from now on; neither class has
        fields of its own }
      PPointer(T)^ := Pointer(TThrMainThread);
      T.FName := 'MainThread';
      T.FDaemonic := False;
      T.SetTStateLock;
    end;
    T.SetIdent;
    T.SetNativeId;
    SetActive(T);
  end;
  { whichever thread it was, it is the main one now }
  FMainThread := T;
end;

{ called at the end of the program: waits for all threads but daemons }
procedure ThreadingShutdown;
var
  I: Integer;
  TLock: TThrLock;
  Locks: array of TThrLock;
begin
  if FMainThread.FIsStopped then
    Exit;
  FShuttingDown := True;
  { the last registered comes first }
  for I := High(FAtExits) downto 0 do
    FAtExits[I]();
  if FMainThread.Ident = ThreadingGetIdent then
  begin
    TLock := FMainThread.FTStateLock;
    TLock.Release;
    FMainThread.Stop;
  end;
  { threads may start others meanwhile, so look until none is left }
  while True do
  begin
    FShutdownLocksLock.Acquire;
    try
      Locks := Copy(FShutdownLocks);
      FShutdownLocks := nil;
    finally
      FShutdownLocksLock.Release;
    end;
    if Length(Locks) = 0 then
      Break;
    for I := 0 to High(Locks) do
    begin
      { the lock is free when its thread has ended }
      Locks[I].Acquire;
      Locks[I].Release;
    end;
  end;
end;

var
  I: Integer;

{ the locks come first, as the main thread's object needs them }
initialization
  InitCriticalSection(FLocalsLock);
  ThreadingExceptHook := @ThreadingDefaultExceptHook;
  FActiveLimboLock := TThrRLock.Create;
  FShutdownLocksLock := TThrLock.Create;
  FMainThread := TThrMainThread.CreateMain;
  {$IFDEF UNIX}
  Os.OsRegisterAtFork(nil, @ThreadingAfterFork, nil);
  {$ENDIF}

finalization
  { wait before anything is freed }
  ThreadingShutdown;
  for I := 0 to High(FDummies) do
    FDummies[I].Free;
  FDummies := nil;
  FActive := nil;
  FLimbo := nil;
  FreeAndNil(FMainThread);
  FreeAndNil(FShutdownLocksLock);
  FreeAndNil(FActiveLimboLock);
  DoneCriticalSection(FLocalsLock);
end.
