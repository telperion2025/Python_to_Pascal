unit Futures;

{ Futures - Free Pascal translation of CPython 3.12
  Lib/concurrent/futures/_base.py and thread.py (PSF-2.0; see NOTICE.md
  and LICENSE-PSF.txt), over this repository's Threading unit.

  Translated from _base.py: the state constants and their descriptions,
  Error, CancelledError, InvalidStateError, BrokenExecutor, the waiters
  (_Waiter, _AsCompletedWaiter, _FirstCompletedWaiter,
  _AllCompletedWaiter), _AcquireFutures (ordered by address, as by id),
  _create_and_install_waiters, _yield_finished_futures, as_completed,
  wait with DoneAndNotDoneFutures, _result_or_cancel, Future (__repr__,
  cancel, cancelled, running, done, add_done_callback, result,
  exception, set_running_or_notify_cancel, set_result, set_exception,
  _invoke_callbacks logging to the "concurrent.futures" logger) and
  Executor (map with its result_iterator, shutdown).

  Translated from thread.py: _threads_queues, _shutdown,
  _global_shutdown_lock, _python_exit (registered with
  threading._register_atexit), _WorkItem, _worker, BrokenThreadPool and
  ThreadPoolExecutor (__init__ with the max_workers default and the
  "ThreadPoolExecutor-N" prefix counter, submit, _adjust_thread_count
  with the idle semaphore, _initializer_failed, shutdown with
  cancel_futures). queue.SimpleQueue (C, Modules/_queuemodule.c) is
  translated as TFutSimpleQueue: put, get, get_nowait, empty, qsize.

  Adaptations (see NOTICE.md):
  - Callables are methods: a task is TFutFn (args tuple and kwargs
    object as TJsonValue, returning a TJsonValue), a done callback is
    TFutCallback, an initializer TFutInitializer. Values are TJsonValue
    records; None is JSON null.
  - The state constants are FUT_PENDING .. FUT_FINISHED (Pascal names
    are case-blind, and Future has methods Running and Cancelled).
  - Pascal's implicit Result forbids a method named Result: Future's
    result() is GetResult and exception() is GetException.
  - A future keeps the exception's Python class name and message
    (TFutExc); result() raises a new exception of that class each time
    (EThreadingError with PyType, or this unit's classes). exception()
    returns the TFutExc; Present = False stands for None.
  - max_workers=None is FUT_DEFAULT_WORKERS; the default uses
    TThread.ProcessorCount for os.cpu_count().
  - Timeouts are Double seconds with FUT_NONE (Threading.THR_NONE) for
    None, checked as the Threading unit checks them.
  - Generators are iterator objects: as_completed returns
    TFutAsCompleted and map returns TFutMapIterator (Next/Close; the
    body starts at the first Next, as a generator's does, and Close or
    Free runs its finally clause). Sets are lists without duplicates,
    in the order given.
  - Python's weakref to the executor: an executor is freed by its
    owner, and freeing it shuts it down and waits for its threads (the
    weakref callback's job), so a worker's executor_reference() is
    always the executor.
  - The futures of an executor are freed with it, or, with AutoFree
    set, after their work.
  - The callback-failure log message is formatted before logging
    (record.msg holds the Future's repr instead of %r with an args
    tuple); the logged text is the same.
  - ProcessPoolExecutor is in the unit FuturesProcess.
  - Not ported: fork support (os.register_at_fork), __class_getitem__.
  - Programs using this unit must list cthreads first in their uses
    clause on UNIX (FPC requirement). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, Json, StringX, Threading, Logging;

const
  FUT_NONE = THR_NONE;

  FIRST_COMPLETED = 'FIRST_COMPLETED';
  FIRST_EXCEPTION = 'FIRST_EXCEPTION';
  ALL_COMPLETED = 'ALL_COMPLETED';
  FUT_AS_COMPLETED = '_AS_COMPLETED';

  FUT_PENDING = 'PENDING';
  FUT_RUNNING = 'RUNNING';
  FUT_CANCELLED = 'CANCELLED';
  FUT_CANCELLED_AND_NOTIFIED = 'CANCELLED_AND_NOTIFIED';
  FUT_FINISHED = 'FINISHED';

type
  { concurrent.futures.Error and its subclasses; TimeoutError is the
    builtin (EThreadingError with PyType 'TimeoutError') }
  EFuturesError = class(EThreadingError);
  ECancelledError = class(EFuturesError);
  EInvalidStateError = class(EFuturesError);
  { BrokenExecutor(RuntimeError) }
  EBrokenExecutor = class(EThreadingError);
  EBrokenThreadPool = class(EBrokenExecutor);
  { of the unit FuturesProcess }
  EBrokenProcessPool = class(EBrokenExecutor);

  { a stored exception: its Python class name and str() }
  TFutExc = record
    Present: Boolean;
    PyType: string;
    Message: string;
  end;

  TFuture = class;
  TFutureArray = array of TFuture;

  TFutFn = function(const Args, Kwargs: TJsonValue): TJsonValue of object;
  TFutCallback = procedure(F: TFuture) of object;
  TFutInitializer = procedure(const InitArgs: TJsonValue) of object;

  { _Waiter }
  TFutWaiter = class
  public
    Event: TThrEvent;
    FinishedFutures: TList;
    constructor Create;
    destructor Destroy; override;
    procedure AddResult(F: TFuture); virtual;
    procedure AddException(F: TFuture); virtual;
    procedure AddCancelled(F: TFuture); virtual;
  end;

  TFutAsCompletedWaiter = class(TFutWaiter)
  public
    Lock: TThrLock;
    constructor Create;
    destructor Destroy; override;
    procedure AddResult(F: TFuture); override;
    procedure AddException(F: TFuture); override;
    procedure AddCancelled(F: TFuture); override;
  end;

  TFutFirstCompletedWaiter = class(TFutWaiter)
  public
    procedure AddResult(F: TFuture); override;
    procedure AddException(F: TFuture); override;
    procedure AddCancelled(F: TFuture); override;
  end;

  TFutAllCompletedWaiter = class(TFutWaiter)
  private
    procedure DecrementPendingCalls;
  public
    NumPendingCalls: Integer;
    StopOnException: Boolean;
    Lock: TThrLock;
    constructor Create(ANumPendingCalls: Integer; AStopOnException: Boolean);
    destructor Destroy; override;
    procedure AddResult(F: TFuture); override;
    procedure AddException(F: TFuture); override;
    procedure AddCancelled(F: TFuture); override;
  end;

  TFuture = class
  private
    FCondition: TThrCondition;
    FState: string;
    FResult: TJsonValue;
    FException: TFutExc;
    FWaiters: TList;
    FDoneCallbacks: array of TFutCallback;
    FAutoFree: Boolean;
    procedure InvokeCallbacks;
    function GetResultInner: TJsonValue;
    function StateIn(const A, B: string; const C: string = '';
      const D: string = ''): Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    function Repr: string;
    function Cancel: Boolean;
    function Cancelled: Boolean;
    function Running: Boolean;
    function Done: Boolean;
    procedure AddDoneCallback(Fn: TFutCallback);
    { result(timeout) }
    function GetResult(Timeout: Double = FUT_NONE): TJsonValue;
    { exception(timeout) }
    function GetException(Timeout: Double = FUT_NONE): TFutExc;
    function SetRunningOrNotifyCancel: Boolean;
    procedure SetResult(const AResult: TJsonValue);
    procedure SetException(const APyType, AMessage: string); overload;
    procedure SetException(E: TObject); overload;
    property State: string read FState;
    { the executor frees the future when its work item is finished, and not
      only with itself: for futures nobody looks at after their callbacks }
    property AutoFree: Boolean read FAutoFree write FAutoFree;
    property Condition: TThrCondition read FCondition;
  end;

  { DoneAndNotDoneFutures }
  TFutDoneAndNotDone = record
    Done: TFutureArray;
    NotDone: TFutureArray;
  end;

  { as_completed(fs, timeout): the generator }
  TFutAsCompleted = class
  private
    FFs: TFutureArray;          { fs (the set) }
    FTimeout: Double;
    FEndTime: Double;
    FTotal: Integer;
    FPending: TFutureArray;
    FFinished: TFutureArray;    { the batch being yielded }
    FInPending: Boolean;        { the batch also leaves pending }
    FWaiter: TFutAsCompletedWaiter;
    FStage: Integer;            { 0 not started, 1 running, 2 done }
    function YieldFinished(out F: TFuture): Boolean;
    procedure Finish;
  public
    constructor Create(const Fs: array of TFuture; Timeout: Double = FUT_NONE);
    destructor Destroy; override;
    { next(): False once exhausted (StopIteration) }
    function Next(out F: TFuture): Boolean;
    procedure Close;
  end;

  TFutExecutor = class;

  { the result_iterator of Executor.map }
  TFutMapIterator = class
  private
    FFs: TFutureArray;          { reversed; popped from the end }
    FTimeout: Double;
    FEndTime: Double;
    FStage: Integer;
    procedure Finish;
  public
    { the time runs from here on }
    constructor Create(Timeout: Double);
    destructor Destroy; override;
    { the futures of the calls, which are freed with their executor }
    procedure SetFutures(const Fs: TFutureArray);
    function Next(out V: TJsonValue): Boolean; virtual;
    procedure Close;
  end;

  TFutExecutor = class
  public
    function Submit(Fn: TFutFn; const Args: array of TJsonValue): TFuture;
      overload;
    function Submit(Fn: TFutFn; const Args: TJsonValue;
      const Kwargs: TJsonValue): TFuture; overload; virtual;
    { map(fn, *iterables, timeout=None, chunksize=1) }
    function Map(Fn: TFutFn; const Iterables: array of TJsonValue;
      Timeout: Double = FUT_NONE; ChunkSize: Integer = 1): TFutMapIterator;
    procedure Shutdown(Wait: Boolean = True;
      CancelFutures: Boolean = False); virtual;
  end;

  { queue.SimpleQueue; items are objects, nil stands for None }
  TFutSimpleQueue = class
  private
    FLock: TThrLock;
    FItems: TList;
    FHead: Integer;
    FCount: TThrSemaphore;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Put(Item: TObject);
    function Get: TObject;
    { get_nowait(); False for queue.Empty }
    function GetNowait(out Item: TObject): Boolean;
    function Empty: Boolean;
    function QSize: Integer;
  end;

  TThreadPoolExecutor = class;

  { _WorkItem }
  TFutWorkItem = class
  public
    Future: TFuture;
    Fn: TFutFn;
    Args, Kwargs: TJsonValue;
    constructor Create(AFuture: TFuture; AFn: TFutFn;
      const AArgs, AKwargs: TJsonValue);
    procedure Run;
  end;

  { the thread running _worker }
  TFutWorkerThread = class(TThrThread)
  private
    FExecutor: TThreadPoolExecutor;
    FWorkQueue: TFutSimpleQueue;
    FInitializer: TFutInitializer;
    FInitArgs: TJsonValue;
  public
    constructor CreateWorker(const AName: string;
      AExecutor: TThreadPoolExecutor; AWorkQueue: TFutSimpleQueue;
      AInitializer: TFutInitializer; const AInitArgs: TJsonValue);
    procedure Run; override;
  end;

  TThreadPoolExecutor = class(TFutExecutor)
  private
    FMaxWorkers: Integer;
    FWorkQueue: TFutSimpleQueue;
    FIdleSemaphore: TThrSemaphore;
    FThreads: TList;
    FBroken: string;            { '' = False }
    FShutdown: Boolean;
    FShutdownLock: TThrLock;
    FThreadNamePrefix: string;
    FInitializer: TFutInitializer;
    FInitArgs: TJsonValue;
    FFutures: TList;            { every future submitted, freed with us }
    procedure AdjustThreadCount;
    procedure InitializerFailed;
    procedure Finished(F: TFuture);
  public
    { max_workers <= 0 is an error; FUT_DEFAULT_WORKERS stands for None }
    constructor Create(AMaxWorkers: Integer = Low(Integer);
      const AThreadNamePrefix: string = '';
      AInitializer: TFutInitializer = nil); overload;
    constructor Create(AMaxWorkers: Integer; const AThreadNamePrefix: string;
      AInitializer: TFutInitializer; const AInitArgs: TJsonValue); overload;
    destructor Destroy; override;
    function Submit(Fn: TFutFn; const Args: TJsonValue;
      const Kwargs: TJsonValue): TFuture; override;
    procedure Shutdown(Wait: Boolean = True;
      CancelFutures: Boolean = False); override;
    function ThreadCount: Integer;
    function Thread(I: Integer): TThrThread;
    property MaxWorkers: Integer read FMaxWorkers;
    property ThreadNamePrefix: string read FThreadNamePrefix;
    property WorkQueue: TFutSimpleQueue read FWorkQueue;
    property IdleSemaphore: TThrSemaphore read FIdleSemaphore;
    property IsShutdown: Boolean read FShutdown;
    { '' while not broken }
    property Broken: string read FBroken;
  end;

const
  { ThreadPoolExecutor(max_workers=None) }
  FUT_DEFAULT_WORKERS = Low(Integer);

{ as_completed and wait }
function FuturesAsCompleted(const Fs: array of TFuture;
  Timeout: Double = FUT_NONE): TFutAsCompleted;
function FuturesWait(const Fs: array of TFuture; Timeout: Double = FUT_NONE;
  const ReturnWhen: string = ALL_COMPLETED): TFutDoneAndNotDone;
{ raise the stored exception (as result() does) }
procedure FuturesRaise(const X: TFutExc);
{ _STATE_TO_DESCRIPTION_MAP }
function FuturesStateDescription(const AState: string): string;
{ the Python class name of a value, as __class__.__name__ }
function FuturesTypeName(const V: TJsonValue): string;

implementation

var
  { made at the first use }
  Logger: TLogLogger = nil;

function FutLogger: TLogLogger;
begin
  if Logger = nil then
    Logger := LogGetLogger('concurrent.futures');
  Result := Logger;
end;

function AddrOf(O: TObject): string;
begin
  Result := '0x' + LowerCase(IntToHex(PtrUInt(O), 1));
end;

function MonoTime: Double;
begin
  Result := GetTickCount64 / 1000.0;
end;

function IsNone(T: Double): Boolean; inline;
begin
  { a value that no caller will ever use stands for None }
  Result := T < -1.0e299;
end;

function FuturesStateDescription(const AState: string): string;
begin
  if AState = FUT_PENDING then
    Result := 'pending'
  else if AState = FUT_RUNNING then
    Result := 'running'
  else if (AState = FUT_CANCELLED) or (AState = FUT_CANCELLED_AND_NOTIFIED) then
    Result := 'cancelled'
  else if AState = FUT_FINISHED then
    Result := 'finished'
  else
    raise EThreadingError.CreatePy('KeyError', PythonReprStr(AState));
end;

function FuturesTypeName(const V: TJsonValue): string;
begin
  { the name of the Python type for a JSON value }
  case V.Kind of
    jkNull: Result := 'NoneType';
    jkBool: Result := 'bool';
    jkNumber:
      if V.IsInt then
        Result := 'int'
      else
        Result := 'float';
    jkString: Result := 'str';
    jkArray:
      if IsPyTuple(V) then
        Result := 'tuple'
      else
        Result := 'list';
    jkObject: Result := 'dict';
  else
    Result := 'object';
  end;
end;

procedure FuturesRaise(const X: TFutExc);
begin
  { the class of the exception follows the name }
  if X.PyType = 'CancelledError' then
    raise ECancelledError.CreatePy(X.PyType, X.Message)
  else if X.PyType = 'InvalidStateError' then
    raise EInvalidStateError.CreatePy(X.PyType, X.Message)
  else if X.PyType = 'BrokenThreadPool' then
    raise EBrokenThreadPool.CreatePy(X.PyType, X.Message)
  else if X.PyType = 'BrokenProcessPool' then
    raise EBrokenProcessPool.CreatePy(X.PyType, X.Message)
  else if X.PyType = 'BrokenExecutor' then
    raise EBrokenExecutor.CreatePy(X.PyType, X.Message)
  else if X.PyType = 'Error' then
    raise EFuturesError.CreatePy(X.PyType, X.Message)
  { all others get one class, but keep their name }
  else
    raise EThreadingError.CreatePy(X.PyType, X.Message);
end;

function ExcOf(const APyType, AMessage: string): TFutExc;
begin
  Result.Present := True;
  Result.PyType := APyType;
  Result.Message := AMessage;
end;

function NoExc: TFutExc;
begin
  Result.Present := False;
  Result.PyType := '';
  Result.Message := '';
end;

function IsBaseOnly(E: TObject): Boolean;
var
  T: string;
begin
  { BaseException subclasses that "except Exception" lets through }
  T := ThreadingPyTypeOf(E);
  { these end a program or a thread }
  Result := (T = 'SystemExit') or (T = 'KeyboardInterrupt') or
    (T = 'GeneratorExit');
end;

{ exc_info for an exception object, with its Python class name }
function ExcKw(E: TObject): TLogKw;
var
  Msg: string;
begin
  { other objects can be raised too, but have no text }
  if E is Exception then
    Msg := Exception(E).Message
  else
    Msg := '';
  Result := LogKwExcInfo(LogExcInfo(ThreadingPyTypeOf(E), Msg));
end;

function PyTupleOf(const V: TJsonValue): TJsonValue;
begin
  { anything else counts as no arguments }
  if V.Kind = jkArray then
    Result := V
  else
    Result := PyTuple([]);
end;

{ ---- _Waiter ---- }

constructor TFutWaiter.Create;
begin
  inherited Create;
  Event := TThrEvent.Create;
  FinishedFutures := TList.Create;
end;

destructor TFutWaiter.Destroy;
begin
  FinishedFutures.Free;
  Event.Free;
  inherited Destroy;
end;

procedure TFutWaiter.AddResult(F: TFuture);
begin
  FinishedFutures.Add(F);
end;

procedure TFutWaiter.AddException(F: TFuture);
begin
  { the caller looks at the future to see how it ended }
  FinishedFutures.Add(F);
end;

procedure TFutWaiter.AddCancelled(F: TFuture);
begin
  FinishedFutures.Add(F);
end;

constructor TFutAsCompletedWaiter.Create;
begin
  inherited Create;
  Lock := TThrLock.Create;
end;

destructor TFutAsCompletedWaiter.Destroy;
begin
  Lock.Free;
  inherited Destroy;
end;

procedure TFutAsCompletedWaiter.AddResult(F: TFuture);
begin
  Lock.Acquire;
  try
    { the list and the event have to change together }
    inherited AddResult(F);
    Event.SetEvent;
  finally
    Lock.Release;
  end;
end;

procedure TFutAsCompletedWaiter.AddException(F: TFuture);
begin
  Lock.Acquire;
  try
    inherited AddException(F);
    Event.SetEvent;
  finally
    Lock.Release;
  end;
end;

procedure TFutAsCompletedWaiter.AddCancelled(F: TFuture);
begin
  Lock.Acquire;
  try
    inherited AddCancelled(F);
    Event.SetEvent;
  finally
    Lock.Release;
  end;
end;

procedure TFutFirstCompletedWaiter.AddResult(F: TFuture);
begin
  inherited AddResult(F);
  Event.SetEvent;
end;

procedure TFutFirstCompletedWaiter.AddException(F: TFuture);
begin
  inherited AddException(F);
  Event.SetEvent;
end;

procedure TFutFirstCompletedWaiter.AddCancelled(F: TFuture);
begin
  inherited AddCancelled(F);
  Event.SetEvent;
end;

constructor TFutAllCompletedWaiter.Create(ANumPendingCalls: Integer;
  AStopOnException: Boolean);
begin
  { these have to be ready before the class above uses them }
  NumPendingCalls := ANumPendingCalls;
  StopOnException := AStopOnException;
  Lock := TThrLock.Create;
  inherited Create;
end;

destructor TFutAllCompletedWaiter.Destroy;
begin
  Lock.Free;
  inherited Destroy;
end;

procedure TFutAllCompletedWaiter.DecrementPendingCalls;
begin
  Lock.Acquire;
  try
    { the last one wakes the caller }
    Dec(NumPendingCalls);
    if NumPendingCalls = 0 then
      Event.SetEvent;
  finally
    Lock.Release;
  end;
end;

procedure TFutAllCompletedWaiter.AddResult(F: TFuture);
begin
  inherited AddResult(F);
  DecrementPendingCalls;
end;

procedure TFutAllCompletedWaiter.AddException(F: TFuture);
begin
  inherited AddException(F);
  { one error is enough, if the caller wants that }
  if StopOnException then
    Event.SetEvent
  else
    DecrementPendingCalls;
end;

procedure TFutAllCompletedWaiter.AddCancelled(F: TFuture);
begin
  inherited AddCancelled(F);
  DecrementPendingCalls;
end;

{ ---- _AcquireFutures and helpers ---- }

{ set(fs): the distinct futures, in the order given }
function SetOf(const Fs: array of TFuture): TFutureArray;
var
  I, J, N: Integer;
  Dup: Boolean;
begin
  Result := nil;
  SetLength(Result, Length(Fs));
  N := 0;
  for I := 0 to High(Fs) do
  { a simple search, as the lists are short }
  begin
    Dup := False;
    for J := 0 to N - 1 do
      if Result[J] = Fs[I] then
      begin
        Dup := True;
        Break;
      end;
    if not Dup then
    begin
      Result[N] := Fs[I];
      Inc(N);
    end;
  end;
  SetLength(Result, N);
end;

function IndexIn(const Fs: TFutureArray; F: TFuture): Integer;
var
  I: Integer;
begin
  for I := 0 to High(Fs) do
    if Fs[I] = F then
      Exit(I);
  Result := -1;
end;

procedure RemoveFrom(var Fs: TFutureArray; F: TFuture);
var
  I, J: Integer;
begin
  I := IndexIn(Fs, F);
  if I < 0 then
    { the text that Python gives for a missing entry }
    raise EThreadingError.CreatePy('KeyError', '<Future>');
  for J := I to High(Fs) - 1 do
    Fs[J] := Fs[J + 1];
  SetLength(Fs, Length(Fs) - 1);
end;

{ sorted(futures, key=id) }
function SortedById(const Fs: TFutureArray): TFutureArray;
var
  I, J: Integer;
  T: TFuture;
begin
  Result := Copy(Fs);
  for I := 1 to High(Result) do
  begin
    T := Result[I];
    { move larger ones up until the place is found }
    J := I - 1;
    while (J >= 0) and (PtrUInt(Result[J]) > PtrUInt(T)) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := T;
  end;
end;

procedure AcquireFutures(const Fs: TFutureArray);
var
  F: TFuture;
begin
  { always in the same order, or two threads could wait for each other }
  for F in SortedById(Fs) do
    F.FCondition.Acquire;
end;

procedure ReleaseFutures(const Fs: TFutureArray);
var
  F: TFuture;
begin
  for F in SortedById(Fs) do
    F.FCondition.Release;
end;

function IsDoneState(const S: string): Boolean;
begin
  Result := (S = FUT_CANCELLED_AND_NOTIFIED) or (S = FUT_FINISHED);
end;

function CreateAndInstallWaiters(const Fs: TFutureArray;
  const ReturnWhen: string): TFutWaiter;
var
  F: TFuture;
  PendingCount: Integer;
begin
  if ReturnWhen = FUT_AS_COMPLETED then
    Result := TFutAsCompletedWaiter.Create
  else if ReturnWhen = FIRST_COMPLETED then
    Result := TFutFirstCompletedWaiter.Create
  else
  begin
    PendingCount := 0;
    { those that are done already are not waited for }
    for F in Fs do
      if not IsDoneState(F.FState) then
        Inc(PendingCount);
    if ReturnWhen = FIRST_EXCEPTION then
      Result := TFutAllCompletedWaiter.Create(PendingCount, True)
    else if ReturnWhen = ALL_COMPLETED then
      Result := TFutAllCompletedWaiter.Create(PendingCount, False)
    { a word that has no meaning }
    else
      raise EThreadingError.CreatePy('ValueError',
        'Invalid return condition: ' + PythonReprStr(ReturnWhen));
  end;
  { each future tells the waiter when it is done }
  for F in Fs do
    F.FWaiters.Add(Result);
end;

procedure RemoveWaiter(F: TFuture; W: TFutWaiter);
begin
  { the list belongs to the lock of the future }
  F.FCondition.Acquire;
  try
    if F.FWaiters.IndexOf(W) < 0 then
      raise EThreadingError.CreatePy('ValueError',
        'list.remove(x): x not in list');
    F.FWaiters.Remove(W);
  finally
    F.FCondition.Release;
  end;
end;

{ ---- as_completed ---- }

function FuturesAsCompleted(const Fs: array of TFuture;
  Timeout: Double): TFutAsCompleted;
begin
  Result := TFutAsCompleted.Create(Fs, Timeout);
end;

constructor TFutAsCompleted.Create(const Fs: array of TFuture;
  Timeout: Double);
begin
  inherited Create;
  FFs := SetOf(Fs);
  FTimeout := Timeout;
end;

destructor TFutAsCompleted.Destroy;
begin
  Close;
  inherited Destroy;
end;

{ one step of _yield_finished_futures over FFinished }
function TFutAsCompleted.YieldFinished(out F: TFuture): Boolean;
begin
  F := nil;
  { nothing is ready right now }
  if Length(FFinished) = 0 then
    Exit(False);
  { the last one, as Python takes them from the end }
  F := FFinished[High(FFinished)];
  { it is given only once }
  RemoveFrom(FFs, F);
  if FInPending then
    RemoveFrom(FPending, F);
  RemoveWaiter(F, FWaiter);
  SetLength(FFinished, Length(FFinished) - 1);
  Result := True;
end;

{ the finally clause }
procedure TFutAsCompleted.Finish;
var
  F: TFuture;
begin
  { not begun, or ended already }
  if FStage <> 1 then
    Exit;
  FStage := 2;
  try
    { those that were not given to the caller }
    for F in FFs do
      RemoveWaiter(F, FWaiter);
  finally
    FreeAndNil(FWaiter);
  end;
end;

function TFutAsCompleted.Next(out F: TFuture): Boolean;
var
  Done: TFutureArray;
  G: TFuture;
  I, N: Integer;
  WaitTimeout: Double;
begin
  F := nil;
  { it has come to its end }
  if FStage = 2 then
    Exit(False);
  if FStage = 0 then
  begin
    { the body up to the try }
    if not IsNone(FTimeout) then
      { the time at which the patience ends }
      FEndTime := FTimeout + MonoTime;
    FTotal := Length(FFs);
    AcquireFutures(FFs);
    try
      Done := nil;
      FPending := nil;
      { those that are done at the start are given first }
      for G in FFs do
        if IsDoneState(G.FState) then
        begin
          SetLength(Done, Length(Done) + 1);
          Done[High(Done)] := G;
        end
        else
        begin
          SetLength(FPending, Length(FPending) + 1);
          FPending[High(FPending)] := G;
        end;
      FWaiter := TFutAsCompletedWaiter(
        CreateAndInstallWaiters(FFs, FUT_AS_COMPLETED));
    finally
      ReleaseFutures(FFs);
    end;
    { the first ones do not stand in the list of pending ones }
    FFinished := Done;
    FInPending := False;
    FStage := 1;
  end;
  try
    { one that is ready already }
    if YieldFinished(F) then
      Exit(True);
    while Length(FPending) > 0 do
    begin
      if IsNone(FTimeout) then
        WaitTimeout := FUT_NONE
      else
      begin
        WaitTimeout := FEndTime - MonoTime;
        { the time is up, and some are still not done }
        if WaitTimeout < 0 then
          raise EThreadingError.CreatePy('TimeoutError',
            Format('%d (of %d) futures unfinished',
            [Length(FPending), FTotal]));
      end;
      FWaiter.Event.Wait(WaitTimeout);
      { take over what came in while waiting }
      FWaiter.Lock.Acquire;
      try
        N := FWaiter.FinishedFutures.Count;
        SetLength(FFinished, N);
        { finished.reverse() }
        for I := 0 to N - 1 do
          FFinished[I] := TFuture(FWaiter.FinishedFutures[N - 1 - I]);
        FWaiter.FinishedFutures.Clear;
        FWaiter.Event.Clear;
      finally
        FWaiter.Lock.Release;
      end;
      { all others come from the list of pending ones }
      FInPending := True;
      if YieldFinished(F) then
        Exit(True);
    end;
  except
    Finish;
    raise;
  end;
  Finish;
  Result := False;
end;

procedure TFutAsCompleted.Close;
begin
  { GeneratorExit at the yield runs the finally clause }
  Finish;
  { also if nobody has asked for the first one }
  FStage := 2;
end;

{ ---- wait ---- }

function FuturesWait(const Fs: array of TFuture; Timeout: Double;
  const ReturnWhen: string): TFutDoneAndNotDone;
var
  S, Done, NotDone: TFutureArray;
  F: TFuture;
  W: TFutWaiter;
  I: Integer;
  Any: Boolean;
begin
  S := SetOf(Fs);
  W := nil;
  AcquireFutures(S);
  try
    Done := nil;
    NotDone := nil;
    for F in S do
      if IsDoneState(F.FState) then
      begin
        SetLength(Done, Length(Done) + 1);
        Done[High(Done)] := F;
      end
      else
      begin
        SetLength(NotDone, Length(NotDone) + 1);
        NotDone[High(NotDone)] := F;
      end;
    Result.Done := Done;
    { the caller gets these if nothing else is needed }
    Result.NotDone := NotDone;
    { one that is done is enough }
    if (ReturnWhen = FIRST_COMPLETED) and (Length(Done) > 0) then
      Exit
    else if (ReturnWhen = FIRST_EXCEPTION) and (Length(Done) > 0) then
    begin
      Any := False;
      { look for one that ended with an error }
      for F in Done do
        if not F.Cancelled and F.GetException.Present then
          Any := True;
      if Any then
        Exit;
    end;
    { all are done already }
    if Length(Done) = Length(S) then
      Exit;
    W := CreateAndInstallWaiters(S, ReturnWhen);
  finally
    ReleaseFutures(S);
  end;
  try
    { the lock is not held while waiting }
    W.Event.Wait(Timeout);
    for F in S do
      RemoveWaiter(F, W);
    { done.update(waiter.finished_futures) }
    { take in those that came while waiting }
    for I := 0 to W.FinishedFutures.Count - 1 do
    begin
      F := TFuture(W.FinishedFutures[I]);
      if IndexIn(Done, F) < 0 then
      begin
        SetLength(Done, Length(Done) + 1);
        Done[High(Done)] := F;
      end;
    end;
  finally
    W.Free;
  end;
  NotDone := nil;
  { all others are not done }
  for F in S do
    if IndexIn(Done, F) < 0 then
    begin
      SetLength(NotDone, Length(NotDone) + 1);
      NotDone[High(NotDone)] := F;
    end;
  Result.Done := Done;
  Result.NotDone := NotDone;
end;

{ _result_or_cancel }
function ResultOrCancel(Fut: TFuture; Timeout: Double): TJsonValue;
begin
  try
    Result := Fut.GetResult(Timeout);
  finally
    { no effect if it is done, but it stops one that is late }
    Fut.Cancel;
  end;
end;

{ ---- Future ---- }

constructor TFuture.Create;
begin
  inherited Create;
  FCondition := TThrCondition.Create;
  FState := FUT_PENDING;
  FResult := JsonNull;
  FException := NoExc;
  FWaiters := TList.Create;
end;

destructor TFuture.Destroy;
begin
  FWaiters.Free;
  FCondition.Free;
  inherited Destroy;
end;

function TFuture.StateIn(const A, B: string; const C: string;
  const D: string): Boolean;
begin
  Result := (FState = A) or (FState = B) or
    ((C <> '') and (FState = C)) or ((D <> '') and (FState = D));
end;

procedure TFuture.InvokeCallbacks;
var
  I: Integer;
begin
  { in the order in which they were added }
  for I := 0 to High(FDoneCallbacks) do
    try
      FDoneCallbacks[I](Self);
    except
      on E: TObject do
      begin
        { these have to end the program }
        if IsBaseOnly(E) then
          raise;
        { all other errors go to the log, and the next one is called }
        FutLogger.Exception('exception calling callback for ' + Repr, [],
          ExcKw(E));
      end;
    end;
end;

function TFuture.Repr: string;
begin
  FCondition.Acquire;
  try
    if FState = FUT_FINISHED then
    begin
      { the error, or else the type of the result }
      if FException.Present then
        Exit(Format('<Future at %s state=%s raised %s>',
          [AddrOf(Self), FuturesStateDescription(FState),
          FException.PyType]))
      else
        Exit(Format('<Future at %s state=%s returned %s>',
          [AddrOf(Self), FuturesStateDescription(FState),
          FuturesTypeName(FResult)]));
    end;
    Result := Format('<Future at %s state=%s>',
      [AddrOf(Self), FuturesStateDescription(FState)]);
  finally
    FCondition.Release;
  end;
end;

function TFuture.Cancel: Boolean;
begin
  FCondition.Acquire;
  try
    { too late, as it is running or done }
    if StateIn(FUT_RUNNING, FUT_FINISHED) then
      Exit(False);
    { it was cancelled before }
    if StateIn(FUT_CANCELLED, FUT_CANCELLED_AND_NOTIFIED) then
      Exit(True);
    FState := FUT_CANCELLED;
    { wake all that wait for the result }
    FCondition.NotifyAll;
  finally
    FCondition.Release;
  end;
  { without the lock, as they may use the future }
  InvokeCallbacks;
  Result := True;
end;

function TFuture.Cancelled: Boolean;
begin
  FCondition.Acquire;
  try
    Result := StateIn(FUT_CANCELLED, FUT_CANCELLED_AND_NOTIFIED);
  finally
    FCondition.Release;
  end;
end;

function TFuture.Running: Boolean;
begin
  FCondition.Acquire;
  try
    Result := FState = FUT_RUNNING;
  finally
    FCondition.Release;
  end;
end;

function TFuture.Done: Boolean;
begin
  FCondition.Acquire;
  try
    Result := StateIn(FUT_CANCELLED, FUT_CANCELLED_AND_NOTIFIED, FUT_FINISHED);
  finally
    FCondition.Release;
  end;
end;

function TFuture.GetResultInner: TJsonValue;
begin
  { the error goes to the one who asks for the result }
  if FException.Present then
    FuturesRaise(FException);
  Result := FResult;
end;

procedure TFuture.AddDoneCallback(Fn: TFutCallback);
begin
  FCondition.Acquire;
  try
    { not done, so keep it for later }
    if not StateIn(FUT_CANCELLED, FUT_CANCELLED_AND_NOTIFIED, FUT_FINISHED) then
    begin
      SetLength(FDoneCallbacks, Length(FDoneCallbacks) + 1);
      FDoneCallbacks[High(FDoneCallbacks)] := Fn;
      Exit;
    end;
  finally
    FCondition.Release;
  end;
  { done already, so call it at once }
  try
    Fn(Self);
  except
    on E: TObject do
    begin
      if IsBaseOnly(E) then
        raise;
      FutLogger.Exception('exception calling callback for ' + Repr, [],
        ExcKw(E));
    end;
  end;
end;

function TFuture.GetResult(Timeout: Double): TJsonValue;
begin
  FCondition.Acquire;
  try
    if StateIn(FUT_CANCELLED, FUT_CANCELLED_AND_NOTIFIED) then
      raise ECancelledError.CreatePy('CancelledError', '')
    else if FState = FUT_FINISHED then
      Exit(GetResultInner);
    { one wait only; it returns early when the state changes }
    FCondition.Wait(Timeout);
    if StateIn(FUT_CANCELLED, FUT_CANCELLED_AND_NOTIFIED) then
      raise ECancelledError.CreatePy('CancelledError', '')
    else if FState = FUT_FINISHED then
      Exit(GetResultInner)
    else
      { the time is up }
      raise EThreadingError.CreatePy('TimeoutError', '');
  finally
    FCondition.Release;
  end;
end;

function TFuture.GetException(Timeout: Double): TFutExc;
begin
  FCondition.Acquire;
  try
    if StateIn(FUT_CANCELLED, FUT_CANCELLED_AND_NOTIFIED) then
      raise ECancelledError.CreatePy('CancelledError', '')
    else if FState = FUT_FINISHED then
      Exit(FException);
    FCondition.Wait(Timeout);
    if StateIn(FUT_CANCELLED, FUT_CANCELLED_AND_NOTIFIED) then
      raise ECancelledError.CreatePy('CancelledError', '')
    else if FState = FUT_FINISHED then
      Exit(FException)
    else
      raise EThreadingError.CreatePy('TimeoutError', '');
  finally
    FCondition.Release;
  end;
end;

function TFuture.SetRunningOrNotifyCancel: Boolean;
var
  I: Integer;
begin
  FCondition.Acquire;
  try
    { a worker has found the wish to cancel }
    if FState = FUT_CANCELLED then
    begin
      FState := FUT_CANCELLED_AND_NOTIFIED;
      for I := 0 to FWaiters.Count - 1 do
        TFutWaiter(FWaiters[I]).AddCancelled(Self);
      Exit(False);
    end
    { the usual case: the work begins now }
    else if FState = FUT_PENDING then
    begin
      FState := FUT_RUNNING;
      Exit(True);
    end
    else
    begin
      { the same work was taken twice, which should never happen }
      FutLogger.Critical('Future %s in unexpected state: %s',
        [IntToStr(PtrUInt(Self)), FState]);
      raise EThreadingError.CreatePy('RuntimeError',
        'Future in unexpected state');
    end;
  finally
    FCondition.Release;
  end;
end;

procedure TFuture.SetResult(const AResult: TJsonValue);
var
  I: Integer;
begin
  FCondition.Acquire;
  try
    { a future gets its result only once }
    if StateIn(FUT_CANCELLED, FUT_CANCELLED_AND_NOTIFIED, FUT_FINISHED) then
      raise EInvalidStateError.CreatePy('InvalidStateError',
        FState + ': ' + Repr);
    FResult := AResult;
    FState := FUT_FINISHED;
    { first those that wait for several futures }
    for I := 0 to FWaiters.Count - 1 do
      TFutWaiter(FWaiters[I]).AddResult(Self);
    FCondition.NotifyAll;
  finally
    FCondition.Release;
  end;
  { without the lock, as they may use the future }
  InvokeCallbacks;
end;

procedure TFuture.SetException(const APyType, AMessage: string);
var
  I: Integer;
begin
  FCondition.Acquire;
  try
    { a future ends only once }
    if StateIn(FUT_CANCELLED, FUT_CANCELLED_AND_NOTIFIED, FUT_FINISHED) then
      raise EInvalidStateError.CreatePy('InvalidStateError',
        FState + ': ' + Repr);
    FException := ExcOf(APyType, AMessage);
    FState := FUT_FINISHED;
    { first those that wait for several futures }
    for I := 0 to FWaiters.Count - 1 do
      TFutWaiter(FWaiters[I]).AddException(Self);
    FCondition.NotifyAll;
  finally
    FCondition.Release;
  end;
  InvokeCallbacks;
end;

procedure TFuture.SetException(E: TObject);
var
  Msg: string;
begin
  if E is Exception then
    Msg := Exception(E).Message
  else
    Msg := '';
  SetException(ThreadingPyTypeOf(E), Msg);
end;

{ ---- Executor ---- }

function TFutExecutor.Submit(Fn: TFutFn;
  const Args: array of TJsonValue): TFuture;
var
  Kw: TJsonValue;
begin
  { no arguments with a name }
  Kw := JsonObject(nil, []);
  Result := Submit(Fn, PyTuple(Args), Kw);
end;

function TFutExecutor.Submit(Fn: TFutFn; const Args: TJsonValue;
  const Kwargs: TJsonValue): TFuture;
begin
  Result := nil;
  { a class below has to do it }
  raise EThreadingError.CreatePy('NotImplementedError', '');
end;

function TFutExecutor.Map(Fn: TFutFn; const Iterables: array of TJsonValue;
  Timeout: Double; ChunkSize: Integer): TFutMapIterator;
var
  N, I, J: Integer;
  Args: array of TJsonValue;
  Fs: TFutureArray;
begin
  Result := TFutMapIterator.Create(Timeout);
  { zip(*iterables) }
  { the shortest list tells how many calls there are }
  N := -1;
  for I := 0 to High(Iterables) do
    if (N < 0) or (Length(Iterables[I].Items) < N) then
      N := Length(Iterables[I].Items);
  if N < 0 then
    N := 0;
  Fs := nil;
  try
    for J := 0 to N - 1 do
    begin
      { one argument from each list }
      Args := nil;
      SetLength(Args, Length(Iterables));
      for I := 0 to High(Iterables) do
        Args[I] := Iterables[I].Items[J];
      SetLength(Fs, Length(Fs) + 1);
      Fs[High(Fs)] := Submit(Fn, Args);
    end;
  except
    { the calls that were made before the error go on }
    Result.Free;
    raise;
  end;
  Result.SetFutures(Fs);
end;

procedure TFutExecutor.Shutdown(Wait: Boolean; CancelFutures: Boolean);
begin
end;

{ ---- the map result_iterator ---- }

constructor TFutMapIterator.Create(Timeout: Double);
begin
  inherited Create;
  FTimeout := Timeout;
  if not IsNone(Timeout) then
    FEndTime := Timeout + MonoTime;
end;

procedure TFutMapIterator.SetFutures(const Fs: TFutureArray);
var
  I: Integer;
begin
  { fs.reverse() happens in result_iterator }
  SetLength(FFs, Length(Fs));
  for I := 0 to High(Fs) do
    FFs[I] := Fs[High(Fs) - I];
end;

destructor TFutMapIterator.Destroy;
begin
  { the futures belong to their executor }
  Close;
  inherited Destroy;
end;

procedure TFutMapIterator.Finish;
var
  F: TFuture;
begin
  if FStage = 2 then
    Exit;
  FStage := 2;
  { the caller wants no more results, so cancel the rest }
  for F in FFs do
    F.Cancel;
end;

function TFutMapIterator.Next(out V: TJsonValue): Boolean;
var
  F: TFuture;
begin
  V := JsonNull;
  if FStage = 2 then
    Exit(False);
  FStage := 1;
  try
    { the next one stands at the end }
    if Length(FFs) > 0 then
    begin
      F := FFs[High(FFs)];
      SetLength(FFs, Length(FFs) - 1);
      if IsNone(FTimeout) then
        V := ResultOrCancel(F, FUT_NONE)
      else
        { the time counts for all results together }
        V := ResultOrCancel(F, FEndTime - MonoTime);
      Exit(True);
    end;
  except
    Finish;
    raise;
  end;
  Finish;
  Result := False;
end;

procedure TFutMapIterator.Close;
begin
  { before the first result nothing is cancelled }
  if FStage = 1 then
    Finish;
  FStage := 2;
end;

{ ---- queue.SimpleQueue ---- }

constructor TFutSimpleQueue.Create;
begin
  inherited Create;
  FLock := TThrLock.Create;
  FItems := TList.Create;
  { counts the entries, so that a reader can wait }
  FCount := TThrSemaphore.Create(0);
end;

destructor TFutSimpleQueue.Destroy;
begin
  FCount.Free;
  FItems.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TFutSimpleQueue.Put(Item: TObject);
begin
  FLock.Acquire;
  try
    FItems.Add(Item);
  finally
    FLock.Release;
  end;
  { wake one reader, after the entry is in the list }
  FCount.Release;
end;

function TakeHead(Q: TFutSimpleQueue): TObject;
begin
  Q.FLock.Acquire;
  try
    Result := TObject(Q.FItems[Q.FHead]);
    Inc(Q.FHead);
    { all were taken, so begin at the front again }
    if Q.FHead = Q.FItems.Count then
    begin
      Q.FItems.Clear;
      Q.FHead := 0;
    end;
  finally
    Q.FLock.Release;
  end;
end;

function TFutSimpleQueue.Get: TObject;
begin
  { waits until there is an entry }
  FCount.Acquire;
  Result := TakeHead(Self);
end;

function TFutSimpleQueue.GetNowait(out Item: TObject): Boolean;
begin
  Item := nil;
  { does not wait }
  Result := FCount.Acquire(False);
  if Result then
    Item := TakeHead(Self);
end;

function TFutSimpleQueue.Empty: Boolean;
begin
  Result := QSize = 0;
end;

function TFutSimpleQueue.QSize: Integer;
begin
  FLock.Acquire;
  try
    Result := FItems.Count - FHead;
  finally
    FLock.Release;
  end;
end;

{ ---- thread.py module state ---- }

type
  TFutThreadQueue = record
    Thread: TThrThread;
    Queue: TFutSimpleQueue;
  end;

  TFutExitHook = class
    procedure PythonExit;
  end;

var
  ThreadsQueues: array of TFutThreadQueue;
  GShutdown: Boolean = False;
  GlobalShutdownLock: TThrLock = nil;
  ExitHook: TFutExitHook = nil;
  ExecutorCounter: Integer = 0;
  { a process forked from this one has the lists, but not the threads }
  OwnerPid: SizeUInt = 0;

procedure TFutExitHook.PythonExit;
var
  Items: array of TFutThreadQueue;
  I: Integer;
begin
  if GetProcessID <> OwnerPid then
    Exit;
  GlobalShutdownLock.Acquire;
  try
    { no new work from now on }
    GShutdown := True;
    Items := Copy(ThreadsQueues);
  finally
    GlobalShutdownLock.Release;
  end;
  for I := 0 to High(Items) do
    { nil wakes a worker, which then sees that it has to end }
    Items[I].Queue.Put(nil);
  for I := 0 to High(Items) do
    { wait until each worker has ended }
    Items[I].Thread.Join;
end;

procedure AddThreadQueue(T: TThrThread; Q: TFutSimpleQueue);
begin
  GlobalShutdownLock.Acquire;
  try
    SetLength(ThreadsQueues, Length(ThreadsQueues) + 1);
    ThreadsQueues[High(ThreadsQueues)].Thread := T;
    ThreadsQueues[High(ThreadsQueues)].Queue := Q;
  finally
    GlobalShutdownLock.Release;
  end;
end;

{ the weak-key entry goes with its thread }
procedure DropThreadQueue(T: TThrThread);
var
  I, J: Integer;
begin
  GlobalShutdownLock.Acquire;
  try
    for I := High(ThreadsQueues) downto 0 do
      { take it out and close the gap }
      if ThreadsQueues[I].Thread = T then
      begin
        for J := I to High(ThreadsQueues) - 1 do
          ThreadsQueues[J] := ThreadsQueues[J + 1];
        SetLength(ThreadsQueues, Length(ThreadsQueues) - 1);
      end;
  finally
    GlobalShutdownLock.Release;
  end;
end;

{ ---- _WorkItem ---- }

constructor TFutWorkItem.Create(AFuture: TFuture; AFn: TFutFn;
  const AArgs, AKwargs: TJsonValue);
begin
  inherited Create;
  Future := AFuture;
  Fn := AFn;
  Args := AArgs;
  Kwargs := AKwargs;
end;

procedure TFutWorkItem.Run;
var
  R: TJsonValue;
begin
  { it was cancelled while it was waiting }
  if not Future.SetRunningOrNotifyCancel then
    Exit;
  try
    R := Fn(Args, Kwargs);
  except
    on E: TObject do
    begin
      { the error belongs to the future, so the worker goes on }
      Future.SetException(E);
      Exit;
    end;
  end;
  Future.SetResult(R);
end;

{ ---- _worker ---- }

constructor TFutWorkerThread.CreateWorker(const AName: string;
  AExecutor: TThreadPoolExecutor; AWorkQueue: TFutSimpleQueue;
  AInitializer: TFutInitializer; const AInitArgs: TJsonValue);
begin
  inherited Create(AName);
  FExecutor := AExecutor;
  FWorkQueue := AWorkQueue;
  FInitializer := AInitializer;
  FInitArgs := AInitArgs;
end;

procedure TFutWorkerThread.Run;
var
  WorkItem: TObject;
  Executor: TThreadPoolExecutor;
  F: TFuture;
begin
  if Assigned(FInitializer) then
  begin
    try
      FInitializer(FInitArgs);
    except
      { also those that are no Exception }
      on E: TObject do
      begin
        FutLogger.Critical('Exception in initializer:', [], ExcKw(E));
        Executor := FExecutor;
        if Executor <> nil then
          { no worker can start any more, so all waiting work fails }
          Executor.InitializerFailed;
        Exit;
      end;
    end;
  end;
  try
    while True do
    begin
      { try without waiting first }
      if not FWorkQueue.GetNowait(WorkItem) then
      begin
        Executor := FExecutor;
        if Executor <> nil then
          { tell Submit that this worker has nothing to do }
          Executor.FIdleSemaphore.Release;
        WorkItem := FWorkQueue.Get;
      end;
      if WorkItem <> nil then
      begin
        { the item is freed below, but the future is still needed }
        F := TFutWorkItem(WorkItem).Future;
        try
          TFutWorkItem(WorkItem).Run;
        finally
          WorkItem.Free;
        end;
        FExecutor.Finished(F);
        Continue;
      end;
      Executor := FExecutor;
      if GShutdown or (Executor = nil) or Executor.FShutdown then
      begin
        if Executor <> nil then
          { so that Submit refuses new work }
          Executor.FShutdown := True;
        { pass the sign on, as each worker takes one }
        FWorkQueue.Put(nil);
        Exit;
      end;
    end;
  except
    on E: TObject do
      FutLogger.Critical('Exception in worker', [], ExcKw(E));
  end;
end;

{ ---- ThreadPoolExecutor ---- }

constructor TThreadPoolExecutor.Create(AMaxWorkers: Integer;
  const AThreadNamePrefix: string; AInitializer: TFutInitializer);
begin
  Create(AMaxWorkers, AThreadNamePrefix, AInitializer, PyTuple([]));
end;

constructor TThreadPoolExecutor.Create(AMaxWorkers: Integer;
  const AThreadNamePrefix: string; AInitializer: TFutInitializer;
  const AInitArgs: TJsonValue);
var
  N: Integer;
begin
  inherited Create;
  if AMaxWorkers = FUT_DEFAULT_WORKERS then
  begin
    { as in Python: a few more than there are processors, up to 32 }
    N := TThread.ProcessorCount;
    if N < 1 then
      N := 1;
    AMaxWorkers := N + 4;
    if AMaxWorkers > 32 then
      AMaxWorkers := 32;
  end;
  if AMaxWorkers <= 0 then
    raise EThreadingError.CreatePy('ValueError',
      'max_workers must be greater than 0');
  { threads are made when they are needed }
  FMaxWorkers := AMaxWorkers;
  FWorkQueue := TFutSimpleQueue.Create;
  FIdleSemaphore := TThrSemaphore.Create(0);
  FThreads := TList.Create;
  FFutures := TList.Create;
  { '' stands for a pool that works }
  FBroken := '';
  FShutdown := False;
  FShutdownLock := TThrLock.Create;
  if AThreadNamePrefix <> '' then
    FThreadNamePrefix := AThreadNamePrefix
  else
  begin
    { a number for each pool without a name }
    FThreadNamePrefix := Format('ThreadPoolExecutor-%d', [ExecutorCounter]);
    Inc(ExecutorCounter);
  end;
  FInitializer := AInitializer;
  FInitArgs := PyTupleOf(AInitArgs);
end;

destructor TThreadPoolExecutor.Destroy;
var
  I: Integer;
  O: TObject;
begin
  if FThreads <> nil then
  begin
    { the weakref callback puts None; then the threads end }
    if FWorkQueue <> nil then
    begin
      Shutdown(True);
    end;
    for I := 0 to FThreads.Count - 1 do
    begin
      DropThreadQueue(TThrThread(FThreads[I]));
      TObject(FThreads[I]).Free;
    end;
    FThreads.Free;
  end;
  if FWorkQueue <> nil then
  begin
    { work that no thread has taken }
    while FWorkQueue.GetNowait(O) do
      O.Free;
    FWorkQueue.Free;
  end;
  if FFutures <> nil then
  begin
    { all futures that were not freed before }
    for I := 0 to FFutures.Count - 1 do
      TObject(FFutures[I]).Free;
    FFutures.Free;
  end;
  FIdleSemaphore.Free;
  FShutdownLock.Free;
  inherited Destroy;
end;

{ a worker is done with F }
procedure TThreadPoolExecutor.Finished(F: TFuture);
begin
  { most futures live as long as the pool }
  if not F.FAutoFree then
    Exit;
  FShutdownLock.Acquire;
  try
    FFutures.Remove(F);
  finally
    FShutdownLock.Release;
  end;
  F.Free;
end;

function TThreadPoolExecutor.Submit(Fn: TFutFn; const Args: TJsonValue;
  const Kwargs: TJsonValue): TFuture;
var
  W: TFutWorkItem;
begin
  { always this lock first, then the global one }
  FShutdownLock.Acquire;
  try
    GlobalShutdownLock.Acquire;
    try
      { the reason why there is no work any more }
      if FBroken <> '' then
        raise EBrokenThreadPool.CreatePy('BrokenThreadPool', FBroken);
      if FShutdown then
        raise EThreadingError.CreatePy('RuntimeError',
          'cannot schedule new futures after shutdown');
      if GShutdown then
        raise EThreadingError.CreatePy('RuntimeError',
          'cannot schedule new futures after interpreter shutdown');
      Result := TFuture.Create;
      { the pool frees it }
      FFutures.Add(Result);
      W := TFutWorkItem.Create(Result, Fn, Args, Kwargs);
      FWorkQueue.Put(W);
      AdjustThreadCount;
    finally
      GlobalShutdownLock.Release;
    end;
  finally
    FShutdownLock.Release;
  end;
end;

procedure TThreadPoolExecutor.AdjustThreadCount;
var
  NumThreads: Integer;
  ThreadName: string;
  T: TFutWorkerThread;
begin
  { if idle threads are available, don't spin new threads }
  if FIdleSemaphore.Acquire(True, 0) then
    Exit;
  NumThreads := FThreads.Count;
  { one thread more for each piece of work, up to the limit }
  if NumThreads < FMaxWorkers then
  begin
    ThreadName := Format('%s_%d', [FThreadNamePrefix, NumThreads]);
    T := TFutWorkerThread.CreateWorker(ThreadName, Self, FWorkQueue,
      FInitializer, FInitArgs);
    try
      T.Start;
    except
      { the system has no more threads }
      T.Free;
      raise;
    end;
    FThreads.Add(T);
    { _threads_queues is guarded by the global lock, which submit holds }
    SetLength(ThreadsQueues, Length(ThreadsQueues) + 1);
    ThreadsQueues[High(ThreadsQueues)].Thread := T;
    ThreadsQueues[High(ThreadsQueues)].Queue := FWorkQueue;
  end;
end;

procedure TThreadPoolExecutor.InitializerFailed;
var
  WorkItem: TObject;
begin
  FShutdownLock.Acquire;
  try
    FBroken := 'A thread initializer failed, the thread pool ' +
      { all that waits will never be done }
      'is not usable anymore';
    while FWorkQueue.GetNowait(WorkItem) do
      if WorkItem <> nil then
      begin
        try
          TFutWorkItem(WorkItem).Future.SetException('BrokenThreadPool',
            FBroken);
        finally
          WorkItem.Free;
        end;
      end;
  finally
    FShutdownLock.Release;
  end;
end;

procedure TThreadPoolExecutor.Shutdown(Wait: Boolean; CancelFutures: Boolean);
var
  WorkItem: TObject;
  I: Integer;
begin
  FShutdownLock.Acquire;
  try
    { Submit refuses new work from here on }
    FShutdown := True;
    if CancelFutures then
      { drain all work items from the queue, and then cancel their
        associated futures }
      while FWorkQueue.GetNowait(WorkItem) do
        if WorkItem <> nil then
        begin
          try
            TFutWorkItem(WorkItem).Future.Cancel;
          finally
            WorkItem.Free;
          end;
        end;
    { send a wake-up to prevent threads calling FWorkQueue.Get
      indefinitely }
    FWorkQueue.Put(nil);
  finally
    FShutdownLock.Release;
  end;
  { each thread ends when the work is done }
  if Wait then
    for I := 0 to FThreads.Count - 1 do
      TThrThread(FThreads[I]).Join;
end;

function TThreadPoolExecutor.ThreadCount: Integer;
begin
  Result := FThreads.Count;
end;

function TThreadPoolExecutor.Thread(I: Integer): TThrThread;
begin
  Result := TThrThread(FThreads[I]);
end;

initialization
  OwnerPid := GetProcessID;
  GlobalShutdownLock := TThrLock.Create;
  ExitHook := TFutExitHook.Create;
  { so that all workers end before the program does }
  ThreadingRegisterAtExit(@ExitHook.PythonExit);

finalization
  { after threading._shutdown has run the exit hook }
  FreeAndNil(ExitHook);
end.
