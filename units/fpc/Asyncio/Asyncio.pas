unit Asyncio;

{ Asyncio - Free Pascal port of Python's package asyncio.

  Translated from CPython 3.12 (PSF-2.0; see NOTICE.md and LICENSE-PSF.txt):
  the parts of Lib/asyncio for the event loop and what runs in it, which are
  events, base_events, selector_events (the loop itself), unix_events
  (signals), futures, tasks, coroutines, locks, queues, timeouts, taskgroups,
  runners, staggered, threads and exceptions.

  Coroutines are real ones: each has a stack of its own (unit Fibers), so an
  "async def" is an ordinary Pascal procedure or function that calls Await,
  AsyncSleep, Lock.Acquire and so on, at any depth. Coro makes a coroutine
  object of it, for AsyncRun, AsyncCreateTask, AsyncGather and the like;
  "await f(x)" is just a call.

  Adaptations:
  - What can be called is a method or a procedure, also a nested one, without
    arguments, or a function that takes a tuple and returns a value, as
    TJsonValue. A nested one must not be used after the procedure around it
    has ended.
  - Results are TJsonValue; an exception among them, as gather() returns with
    return_exceptions, is AsyncExcValue.
  - Futures, tasks, coroutines and handles are interfaces and free
    themselves. Loops, locks, queues, groups and the other classes are freed
    by their owner. Tasks that still wait when their loop is freed are ended
    then, which runs their finally blocks.
  - None as a timeout or a time is ASYNC_NONE.
  - A stored exception is raised as a copy, because Pascal frees an exception
    after its handler: of the whole object, or only of its message when its
    class has a destructor.
  - CancelledError is a descendant of Exception like all others. "on E:
    Exception" catches it, so a coroutine that does this has to raise it
    again.
  - "async with" is a call of Enter and Leave, or for timeouts and groups Run
    with the body.
  - loop.time() and the selector can be replaced by overriding Time and
    SelectEvents.
  - The current thread's handler for SIGINT is put back after Runner.Run as
    it was found.
  - "yield" of an asynchronous generator is a call of AsyncYield, at any
    depth in its procedure. One that is left in the middle without a loop
    that could close it gets its GeneratorExit at once.
  - Places in the code, as debug mode and Task.PrintStack show them, are
    addresses, and files and lines in a program compiled with -gl. GetStack
    gives all calls down to the one that waits, where Python has only the
    first. The texts of coroutines and callbacks have no place.
  - Left out: the C accelerator, and python -m asyncio, which reads Python.
  - On Windows unit AsyncNet makes the proactor loop the class of new
    loops, as Python does. What Python does not have on Windows, as Unix
    sockets and signal handlers, raises NotImplementedError here too.
  - Programs using this unit must list cthreads first in their uses clause on
    Unix. }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, ExceptionGroups, Json, ContextVars,
  Threading, Futures, Selectors, SocketX, Fibers;

const
  ASYNC_NONE = THR_NONE;
  ASYNC_THREAD_JOIN_TIMEOUT = 300.0;

type
  { ---- exceptions ---- }

  EAsyncCancelledError = class(EPyError)
  public
    HasArgs: Boolean;       { CancelledError('') is not CancelledError() }
    function PyName: string; override;
  end;
  EAsyncInvalidStateError = class(EPyError)
    function PyName: string; override;
  end;
  EAsyncSendfileNotAvailableError = class(EPyRuntimeError)
    function PyName: string; override;
  end;
  EAsyncIncompleteReadError = class(EPyEOFError)
  public
    Partial: RawByteString;
    Expected: Int64;        { -1 for None }
    constructor CreateRead(const APartial: RawByteString; AExpected: Int64);
    function PyName: string; override;
  end;
  EAsyncLimitOverrunError = class(EPyError)
  public
    Consumed: Int64;
    constructor CreateLimit(const Msg: string; AConsumed: Int64);
    function PyName: string; override;
  end;
  EAsyncBrokenBarrierError = class(EPyRuntimeError)
    function PyName: string; override;
  end;
  EAsyncQueueEmpty = class(EPyError)
    function PyName: string; override;
  end;
  EAsyncQueueFull = class(EPyError)
    function PyName: string; override;
  end;
  { thrown into a coroutine that is closed }
  EAsyncGeneratorExit = class(EPyError)
    function PyName: string; override;
  end;

  { the end of an asynchronous generator, where a coroutine has to tell it }
  EAsyncStopAsyncIteration = class(EPyError)
    function PyName: string; override;
  end;

  { a stored exception; it belongs to the object }
  IAsyncExc = ExceptionGroups.IExceptionBox;
  TAsyncExc = ExceptionGroups.TExceptionBox;
  TAsyncExcArray = ExceptionGroups.TExceptionBoxArray;

  { ExceptionGroup, or BaseExceptionGroup with a CancelledError in it }
  EAsyncExceptionGroup = ExceptionGroups.EExceptionGroup;

  { ---- what can be called ---- }

  { places in the program, as extract_stack() gives them: the newest call is
    the last one }
  TAsyncFrames = array of CodePointer;

  TAsyncProc = procedure of object;
  TAsyncNestedProc = procedure is nested;
  TAsyncFunc = function(const Args: TJsonValue): TJsonValue of object;
  TAsyncNestedFunc = function(const Args: TJsonValue): TJsonValue is nested;

  TAsyncFnKind = (fkNone, fkProc, fkNestedProc, fkFunc, fkNestedFunc);

  { a procedure or function with its arguments and a name for texts }
  TAsyncFn = record
    Kind: TAsyncFnKind;
    Proc: TAsyncProc;
    NestedProc: TAsyncNestedProc;
    Func: TAsyncFunc;
    NestedFunc: TAsyncNestedFunc;
    Args: TJsonValue;
    Name: string;
    { lives as long as this record, for the object of a method }
    Keep: IInterface;
  end;
  TAsyncFnArray = array of TAsyncFn;

  TAsyncLoop = class;
  TAsyncFuture = class;
  TAsyncTask = class;
  TAsyncHandle = class;
  TAsyncCoroutine = class;

  { a coroutine, a future or a task }
  IAwaitable = interface
    function Obj: TObject;
    function AwaitIt: TJsonValue;
  end;

  ICoroutine = interface(IAwaitable)
    function Name: string;
    procedure Close;
    function Impl: TAsyncCoroutine;
  end;

  { An asynchronous generator: a procedure that gives values with AsyncYield,
    and may await in between. When the program lets go of one in the middle,
    the loop closes it. }
  IAsyncGenerator = interface
    { __anext__: False at the end. "async for" is while Gen.Next(V) do }
    function Next(out V: TJsonValue): Boolean;
    { asend: V is the result of the AsyncYield that waits }
    function Send(const V: TJsonValue; out Res: TJsonValue): Boolean;
    { athrow: raises E, which it takes over, at the AsyncYield that waits }
    function Throw(E: Exception; out Res: TJsonValue): Boolean;
    { aclose: runs the finally blocks }
    procedure Close;
    { the same as coroutines, for tasks; at the end they raise
      EAsyncStopAsyncIteration }
    function NextCoro: ICoroutine;
    function SendCoro(const V: TJsonValue): ICoroutine;
    function ThrowCoro(E: Exception): ICoroutine;
    function CloseCoro: ICoroutine;
    function Name: string;
    function Running: Boolean;
    function Repr: string;
    function Impl: TObject;
  end;

  { a context of ContextVars that is freed with its last user }
  IAsyncContext = interface
    function Context: TContext;
  end;

  IAsyncFuture = interface;

  { a callback with all it needs }
  IAsyncCallable = interface
    procedure Invoke(const Fut: IAsyncFuture);
    function Same(const Other: IAsyncCallable): Boolean;
    function Describe: string;
    { repr() of the task when this is a step of one, else '' }
    function TaskText: string;
    function Obj: TObject;
  end;

  TAsyncDoneCallback = procedure(const Fut: IAsyncFuture) of object;
  TAsyncNestedDone = procedure(const Fut: IAsyncFuture) is nested;

  IAsyncFuture = interface(IAwaitable)
    function GetLoop: TAsyncLoop;
    function Cancel(const Msg: string = ''): Boolean;
    function Cancelled: Boolean;
    function Done: Boolean;
    function GetResult: TJsonValue;
    { nil for None; it belongs to the future }
    function GetException: Exception;
    { GetException as a box }
    function GetExc: IAsyncExc;
    procedure SetResult(const V: TJsonValue);
    { takes the exception over }
    procedure SetException(E: Exception);
    procedure SetExc(const E: IAsyncExc);
    procedure AddDoneCallback(Fn: TAsyncDoneCallback;
      const Context: IAsyncContext = nil);
    procedure AddDoneCallback(Fn: TAsyncNestedDone;
      const Context: IAsyncContext = nil);
    function RemoveDoneCallback(Fn: TAsyncDoneCallback): Integer;
    procedure AddCallable(const Fn: IAsyncCallable;
      const Context: IAsyncContext = nil);
    function RemoveCallable(const Fn: IAsyncCallable): Integer;
    function Repr: string;
    function Impl: TAsyncFuture;
  end;
  TAsyncFutureArray = array of IAsyncFuture;

  IAsyncTask = interface(IAsyncFuture)
    function GetName: string;
    procedure SetName(const Name: string);
    function GetCoro: ICoroutine;
    function GetContext: IAsyncContext;
    function Cancelling: Integer;
    function Uncancel: Integer;
    { where the coroutine waits, or where it failed; the newest call is the
      last one. Limit -1 is no limit. }
    function GetStack(Limit: Integer = -1): TAsyncFrames;
    { what print_stack() writes }
    function FormatStack(Limit: Integer = -1): string;
    { to standard error }
    procedure PrintStack(Limit: Integer = -1);
    function TaskImpl: TAsyncTask;
  end;
  TAsyncTaskArray = array of IAsyncTask;

  IAsyncHandle = interface
    procedure Cancel;
    function Cancelled: Boolean;
    function GetContext: IAsyncContext;
    function Repr: string;
    { loop time of a timer, ASYNC_NONE for other handles }
    function When: Double;
    function Impl: TAsyncHandle;
  end;

  { ---- implementations ---- }

  TAsyncCallable = class(TInterfacedObject, IAsyncCallable)
  public
    procedure Invoke(const Fut: IAsyncFuture); virtual; abstract;
    function Same(const Other: IAsyncCallable): Boolean; virtual;
    function Describe: string; virtual;
    function TaskText: string; virtual;
    function Obj: TObject;
  end;

  { a method with the future as its argument; Keep lives as long }
  TAsyncMethodCallable = class(TAsyncCallable)
  private
    FFn: TAsyncDoneCallback;
    FName: string;
    FKeep: IInterface;
  public
    constructor Create(Fn: TAsyncDoneCallback; const Name: string = '';
      const Keep: IInterface = nil);
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Same(const Other: IAsyncCallable): Boolean; override;
    function Describe: string; override;
    function TaskText: string; override;
  end;

  TAsyncCoroState = (csCreated, csSuspended, csRunning, csClosed);
  TAsyncStepResult = (srYielded, srReturned, srRaised);

  TAsyncCoroutine = class(TInterfacedObject, IAwaitable, ICoroutine)
  private
    FFn: TAsyncFn;
    FState: TAsyncCoroState;
    FFiber: TFiber;
    FYielded: IAsyncFuture;
    FThrown: IAsyncExc;
    FValue: TJsonValue;
    FError: IAsyncExc;
    FGenerator: TObject;    { a TAsyncGenCore when this is its body }
    FQuiet: Boolean;        { no warning when nobody awaits it }
    FOrigin: TAsyncFrames;  { where it was made, in debug mode }
    FFrames: TAsyncFrames;  { where it waits, or where it failed }
    procedure Body;
    procedure Suspend(const Fut: IAsyncFuture);
  public
    constructor Create(const Fn: TAsyncFn);
    destructor Destroy; override;
    { send(None), or throw() with an exception. Fut is nil when the
      coroutine only gives way. }
    function Step(const Thrown: IAsyncExc; out Fut: IAsyncFuture):
      TAsyncStepResult;
    function Obj: TObject;
    function AwaitIt: TJsonValue;
    function Name: string;
    procedure Close;
    function Impl: TAsyncCoroutine;
    { cr_origin }
    property Origin: TAsyncFrames read FOrigin;
    property State: TAsyncCoroState read FState;
    property Value: TJsonValue read FValue;
    property Error: IAsyncExc read FError;
  end;

  { tells whether a loop still exists }
  IAsyncLoopRef = interface
    function Loop: TAsyncLoop;
    { call_soon_threadsafe, unless the loop is closed or gone }
    function Post(const Fn: IAsyncCallable; const Fut: IAsyncFuture):
      Boolean;
    procedure Drop;
  end;

  TAsyncGenResult = (grValue, grEnded, grRaised);

  { the generator itself }
  TAsyncGenCore = class(TInterfacedObject)
  private
    FCoro: TAsyncCoroutine;
    FKeepCoro: ICoroutine;
    FRef: IAsyncLoopRef;    { the loop it was first used in }
    FSent, FValue: TJsonValue;
    FHasValue, FRunning, FClosed, FHooksDone, FFinalized: Boolean;
    function Go(Thrown: IAsyncExc): TAsyncGenResult;
    function Unwrap(Res: TAsyncGenResult; out V: TJsonValue): Boolean;
    procedure RaiseError;
    function Send(const V: TJsonValue; IsSend: Boolean;
      out Res: TJsonValue): Boolean;
    function Throw(const E: IAsyncExc; out Res: TJsonValue): Boolean;
    function ThrowEarly(const E: IAsyncExc; Kind: Integer;
      out Res: TJsonValue): Boolean;
    procedure Close;
  public
    constructor Create(const Fn: TAsyncFn);
    destructor Destroy; override;
  end;

  { what the program holds; the generator lives longer when it has to be
    closed after that }
  TAsyncGenerator = class(TInterfacedObject, IAsyncGenerator)
  private
    FCore: TAsyncGenCore;
    FKeepCore: IInterface;
    procedure InitHooks;
  public
    constructor Create(ACore: TAsyncGenCore);
    destructor Destroy; override;
    function Next(out V: TJsonValue): Boolean;
    function Send(const V: TJsonValue; out Res: TJsonValue): Boolean;
    function Throw(E: Exception; out Res: TJsonValue): Boolean;
    procedure Close;
    function NextCoro: ICoroutine;
    function SendCoro(const V: TJsonValue): ICoroutine;
    function ThrowCoro(E: Exception): ICoroutine;
    function CloseCoro: ICoroutine;
    function Name: string;
    function Running: Boolean;
    function Repr: string;
    function Impl: TObject;
  end;

  TAsyncFutureState = (fsPending, fsCancelled, fsFinished);

  TAsyncFutureCallback = record
    Fn: IAsyncCallable;
    Context: IAsyncContext;
  end;

  TAsyncFuture = class(TInterfacedObject, IAwaitable, IAsyncFuture)
  private
    FRef: IAsyncLoopRef;
    FState: TAsyncFutureState;
    FResult: TJsonValue;
    FExc: IAsyncExc;
    FCallbacks: array of TAsyncFutureCallback;
    FCancelMessage: string;
    FHasCancelMessage: Boolean;
    FCancelledExc: IAsyncExc;
    FLogTraceback: Boolean;
    FSourceTraceback: TAsyncFrames;
    procedure ScheduleCallbacks;
    procedure CheckPending;
  protected
    function ClassText: string; virtual;
    function ReprInfo: TStringArray; virtual;
    procedure DoSetResult(const V: TJsonValue);
    procedure DoSetExc(const E: IAsyncExc);
    function DoCancel(const Msg: string; HasMsg: Boolean): Boolean;
  public
    constructor Create(ALoop: TAsyncLoop);
    destructor Destroy; override;
    function Obj: TObject;
    function AwaitIt: TJsonValue;
    function GetLoop: TAsyncLoop;
    function Cancel(const Msg: string = ''): Boolean; virtual;
    function Cancelled: Boolean;
    function Done: Boolean;
    function GetResult: TJsonValue;
    function GetException: Exception;
    function GetExc: IAsyncExc;
    procedure SetResult(const V: TJsonValue); virtual;
    procedure SetException(E: Exception);
    procedure SetExc(const E: IAsyncExc); virtual;
    procedure AddDoneCallback(Fn: TAsyncDoneCallback;
      const Context: IAsyncContext = nil);
    procedure AddDoneCallback(Fn: TAsyncNestedDone;
      const Context: IAsyncContext = nil);
    function RemoveDoneCallback(Fn: TAsyncDoneCallback): Integer;
    procedure AddCallable(const Fn: IAsyncCallable;
      const Context: IAsyncContext = nil);
    function RemoveCallable(const Fn: IAsyncCallable): Integer;
    function Repr: string;
    function Impl: TAsyncFuture;
    function MakeCancelledError: IAsyncExc;
    { where the future was made, in debug mode }
    property SourceTraceback: TAsyncFrames read FSourceTraceback;
    { False stops the message about an exception nobody looked at }
    property LogTraceback: Boolean read FLogTraceback write FLogTraceback;
  end;

  TAsyncTask = class(TAsyncFuture, IAsyncTask)
  private
    FName: string;
    FCoro: ICoroutine;
    FContext: IAsyncContext;
    FCancelsRequested: Integer;
    FMustCancel: Boolean;
    FFutWaiter: IAsyncFuture;
    FLogDestroyPending: Boolean;
    FRegistered: Boolean;
    FPrev, FNext: TAsyncTask;
    FEagerExc: IAsyncExc;
    procedure Step(Thrown: IAsyncExc);
    procedure StepRun(const Thrown: IAsyncExc);
    procedure Wakeup(const Fut: IAsyncFuture);
    procedure StepSoon(const Thrown: IAsyncExc);
    procedure EagerStart;
    procedure EagerRun(Arg: Pointer);
    procedure Unlink;
    procedure Abandon;
  protected
    function ClassText: string; override;
    function ReprInfo: TStringArray; override;
  public
    constructor CreateTask(ALoop: TAsyncLoop; const ACoro: ICoroutine;
      const AName: string = ''; const AContext: IAsyncContext = nil;
      EagerStart_: Boolean = False);
    destructor Destroy; override;
    function Cancel(const Msg: string = ''): Boolean; override;
    procedure SetResult(const V: TJsonValue); override;
    procedure SetExc(const E: IAsyncExc); override;
    function GetName: string;
    procedure SetName(const Name: string);
    function GetCoro: ICoroutine;
    function GetContext: IAsyncContext;
    function Cancelling: Integer;
    function Uncancel: Integer;
    function GetStack(Limit: Integer = -1): TAsyncFrames;
    function FormatStack(Limit: Integer = -1): string;
    procedure PrintStack(Limit: Integer = -1);
    function TaskImpl: TAsyncTask;
  end;

  TAsyncHandle = class(TInterfacedObject, IAsyncHandle)
  private
    FLoop: TAsyncLoop;
    FFn: IAsyncCallable;
    FFut: IAsyncFuture;
    FContext: IAsyncContext;
    FCancelled: Boolean;
    FIsTimer, FScheduled: Boolean;
    FWhen: Double;
    FRepr: string;
    FSourceTraceback: TAsyncFrames;
    procedure RunIn(Arg: Pointer);
    procedure Run;
  public
    constructor Create(ALoop: TAsyncLoop; const Fn: IAsyncCallable;
      const Fut: IAsyncFuture; const Context: IAsyncContext);
    procedure Cancel;
    function Cancelled: Boolean;
    function GetContext: IAsyncContext;
    function Repr: string;
    function When: Double;
    function Impl: TAsyncHandle;
    property SourceTraceback: TAsyncFrames read FSourceTraceback;
  end;

  { the argument of an exception handler: message, exception (nil for none)
    and the texts of the other objects, by the names Python gives them }
  TAsyncErrorContext = record
    Message: string;
    Exc: Exception;
    Names, Texts: TStringArray;
  end;

  TAsyncExceptionHandler = procedure(Loop: TAsyncLoop;
    const Context: TAsyncErrorContext) of object;
  TAsyncTaskFactory = function(Loop: TAsyncLoop; const Coro: ICoroutine;
    const Context: IAsyncContext): IAsyncTask;

  TAsyncSignalHandler = record
    Signum: Integer;
    Handle: IAsyncHandle;
  end;

  { the event loop }
  TAsyncLoop = class
  private
    FRef: IAsyncLoopRef;
    FLock: TRTLCriticalSection;
    FReady: array of IAsyncHandle;
    FReadyHead, FReadyCount: Integer;
    FScheduled: array of IAsyncHandle;
    FTimerCancelledCount: Integer;
    FClosed, FStopping, FDebug: Boolean;
    FThreadId: QWord;
    FCurrentHandle: IAsyncHandle;
    FCurrentTask: TAsyncTask;
    FFirstTask: TAsyncTask;
    FExceptionHandler: TAsyncExceptionHandler;
    FTaskFactory: TAsyncTaskFactory;
    FDefaultExecutor: TThreadPoolExecutor;
    FOldExecutors: TList;
    FExecutorShutdownCalled: Boolean;
    FSelector: TBaseSelectorImpl;
    FSSock, FCSock: TPySocket;
    FSignals: array of TAsyncSignalHandler;
    FUsesSignals, FSignalWakes, FWakeupSet: Boolean;
    FShutdownJob: TObject;
    FAsyncGens: TFPList;    { of TAsyncGenerator, in the order of first use }
    FAsyncGensShutdown: Boolean;
    procedure NoteGenerator(Gen: TAsyncGenerator);
    procedure ForgetGenerator(Gen: TAsyncGenerator);
    procedure Append(const H: IAsyncHandle);
    function PopReady: IAsyncHandle;
    procedure CheckRunning;
    procedure CheckThread;
    procedure ClearQueues;
    procedure ReadFromSelf;
    procedure IgnoreSignal(Signum: Integer);
    procedure ProcessEvents(const Events: TSelectorReadyArray);
    procedure WakeForSignals;
    procedure SetDebug(Value: Boolean);
    function StartJob(Executor: TThreadPoolExecutor; const Fn: TAsyncFn;
      const Context: IAsyncContext): IAsyncFuture;
  protected
    ClockResolution: Double;
    { the name in Repr; the proactor loop gives ProactorEventLoop }
    function ClassText: string; virtual;
    { select() of the selector }
    function SelectEvents(Timeout: Double; HasTimeout: Boolean):
      TSelectorReadyArray; virtual;
    procedure WriteToSelf;
    procedure CheckClosed;
    procedure RunOnce; virtual;
    { make the selector and log it; the proactor loop has none }
    procedure MakeSelector; virtual;
    { watch the self pipe; the proactor loop reads it otherwise }
    procedure WatchSelf; virtual;
    { close the self pipe sockets under the lock that WriteToSelf uses }
    procedure CloseSelfSockets;
    { a byte that is not zero is the number of a signal }
    procedure HandleSignal(Signum: Integer);
    { _add_reader and _add_writer with EVENT_READ or EVENT_WRITE }
    function SetEvents(Fd, Event: Integer; const Fn: IAsyncCallable):
      IAsyncHandle; virtual;
    function ClearEvents(Fd, Event: Integer): Boolean;
    function HasEvent(Fd, Event: Integer): Boolean;
    { raises when a transport uses Fd }
    procedure CheckFd(Fd: Integer); virtual;
    property Selector: TBaseSelectorImpl read FSelector;
    { the self pipe, for a descendant that reads it otherwise }
    property SSock: TPySocket read FSSock;
    property CSock: TPySocket read FCSock;
  public
    { seconds; a slower callback is reported in debug mode }
    SlowCallbackDuration: Double;
    constructor Create; virtual;
    destructor Destroy; override;
    function Repr: string;
    function Time: Double; virtual;
    procedure RunForever; virtual;
    { a coroutine, future or task }
    function RunUntilComplete(const What: IAwaitable): TJsonValue;
    procedure Stop;
    procedure Close; virtual;
    function IsRunning: Boolean;
    function IsClosed: Boolean;

    function CallCallable(const Fn: IAsyncCallable; const Fut: IAsyncFuture;
      const Context: IAsyncContext = nil): IAsyncHandle;
    function CallCallableAt(AWhen: Double; const Fn: IAsyncCallable;
      const Fut: IAsyncFuture; const Context: IAsyncContext = nil):
      IAsyncHandle;
    function CallSoon(const Fn: TAsyncFn; const Context: IAsyncContext = nil):
      IAsyncHandle;
    function CallSoon(Fn: TAsyncProc): IAsyncHandle;
    function CallSoonThreadsafe(const Fn: TAsyncFn;
      const Context: IAsyncContext = nil): IAsyncHandle;
    function CallSoonThreadsafe(Fn: TAsyncProc): IAsyncHandle;
    function CallLater(Delay: Double; const Fn: TAsyncFn;
      const Context: IAsyncContext = nil): IAsyncHandle;
    function CallLater(Delay: Double; Fn: TAsyncProc): IAsyncHandle;
    function CallAt(AWhen: Double; const Fn: TAsyncFn;
      const Context: IAsyncContext = nil): IAsyncHandle;
    function CallAt(AWhen: Double; Fn: TAsyncProc): IAsyncHandle;

    function CreateFuture: IAsyncFuture;
    function CreateTask(const Coro: ICoroutine; const Name: string = '';
      const Context: IAsyncContext = nil): IAsyncTask;
    property TaskFactory: TAsyncTaskFactory read FTaskFactory
      write FTaskFactory;

    { file descriptors; on Windows sockets }
    function AddReader(Fd: Integer; const Fn: TAsyncFn): IAsyncHandle;
      virtual;
    function RemoveReader(Fd: Integer): Boolean; virtual;
    function AddWriter(Fd: Integer; const Fn: TAsyncFn): IAsyncHandle;
      virtual;
    function RemoveWriter(Fd: Integer): Boolean; virtual;

    { Unix, in the main thread }
    procedure AddSignalHandler(Signum: Integer; const Fn: TAsyncFn);
    function RemoveSignalHandler(Signum: Integer): Boolean;

    { Executor nil is the default one. Fn runs in another thread. }
    function RunInExecutor(Executor: TThreadPoolExecutor;
      const Fn: TAsyncFn): IAsyncFuture;
    { the loop takes the executor over }
    procedure SetDefaultExecutor(Executor: TThreadPoolExecutor);
    { awaits }
    procedure ShutdownDefaultExecutor(Timeout: Double = ASYNC_NONE);

    { awaits: closes the asynchronous generators that are left }
    procedure ShutdownAsyncGens;

    procedure CallExceptionHandler(const Context: TAsyncErrorContext;
      const RunIn_: IAsyncContext = nil);
    procedure DefaultExceptionHandler(const Context: TAsyncErrorContext);
    property ExceptionHandler: TAsyncExceptionHandler read FExceptionHandler
      write FExceptionHandler;
    property Debug: Boolean read FDebug write SetDebug;
    property Ref: IAsyncLoopRef read FRef;
  end;
  TAsyncLoopClass = class of TAsyncLoop;
  TAsyncLoopFactory = function: TAsyncLoop;

  { which loop a thread has, and what a new one is. The program frees a
    policy of its own, after AsyncSetEventLoopPolicy(nil). }
  TAsyncPolicy = class
  private
    FNumber: LongInt;
    FOwned: TFPList;
  public
    { the watcher of child processes that the program set; see AsyncNet }
    Watcher: TObject;
    constructor Create;
    destructor Destroy; override;
    { makes a loop in the main thread when none was ever set, with a
      DeprecationWarning; the policy frees that one }
    function GetEventLoop: TAsyncLoop; virtual;
    procedure SetEventLoop(Loop: TAsyncLoop); virtual;
    function NewEventLoop: TAsyncLoop; virtual;
  end;

  { ---- locks ---- }

  { what belongs to one loop from its first wait on }
  TAsyncLoopBound = class
  private
    FBound: IAsyncLoopRef;
  protected
    function BoundLoop: TAsyncLoop;
    function TypeText: string; virtual; abstract;
    function Extra: string; virtual; abstract;
  public
    function Repr: string; virtual;
  end;

  TAsyncLock = class(TAsyncLoopBound)
  private
    FWaiters: TAsyncFutureArray;
    FLocked: Boolean;
    procedure WakeUpFirst;
  protected
    function TypeText: string; override;
    function Extra: string; override;
  public
    function Locked: Boolean;
    procedure Acquire;
    procedure Release;
  end;

  TAsyncEvent = class(TAsyncLoopBound)
  private
    FWaiters: TAsyncFutureArray;
    FValue: Boolean;
  protected
    function TypeText: string; override;
    function Extra: string; override;
  public
    function IsSet: Boolean;
    procedure SetEvent;
    procedure Clear;
    procedure Wait;
  end;

  TAsyncPredicate = function: Boolean of object;
  TAsyncNestedPredicate = function: Boolean is nested;

  TAsyncCondition = class(TAsyncLoopBound)
  private
    FLock: TAsyncLock;
    FOwnsLock: Boolean;
    FWaiters: TAsyncFutureArray;
  protected
    function TypeText: string; override;
    function Extra: string; override;
  public
    { nil: a lock of its own }
    constructor Create(ALock: TAsyncLock = nil);
    destructor Destroy; override;
    function Locked: Boolean;
    procedure Acquire;
    procedure Release;
    procedure Wait;
    procedure WaitFor(Predicate: TAsyncPredicate); overload;
    procedure WaitFor(Predicate: TAsyncNestedPredicate); overload;
    procedure Notify(N: Integer = 1);
    procedure NotifyAll;
    property Lock: TAsyncLock read FLock;
  end;

  TAsyncSemaphore = class(TAsyncLoopBound)
  private
    FWaiters: TAsyncFutureArray;
    FValue: Int64;
    procedure WakeUpNext;
  protected
    function TypeText: string; override;
    function Extra: string; override;
  public
    constructor Create(AValue: Int64 = 1);
    function Locked: Boolean;
    procedure Acquire;
    procedure Release; virtual;
    property Value: Int64 read FValue;
  end;

  TAsyncBoundedSemaphore = class(TAsyncSemaphore)
  private
    FBoundValue: Int64;
  protected
    function TypeText: string; override;
  public
    constructor Create(AValue: Int64 = 1);
    procedure Release; override;
  end;

  TAsyncBarrierState = (bsFilling, bsDraining, bsResetting, bsBroken);

  TAsyncBarrier = class(TAsyncLoopBound)
  private
    FCond: TAsyncCondition;
    FParties, FCount: Integer;
    FState: TAsyncBarrierState;
  protected
    function TypeText: string; override;
    function Extra: string; override;
  public
    constructor Create(AParties: Integer);
    destructor Destroy; override;
    function Wait: Integer;
    procedure Reset;
    procedure Abort;
    function Parties: Integer;
    function NWaiting: Integer;
    function Broken: Boolean;
  end;

  TAsyncQueue = class(TAsyncLoopBound)
  private
    FMaxSize: Integer;
    FGetters, FPutters: TAsyncFutureArray;
    FUnfinished: Integer;
    FFinished: TAsyncEvent;
    procedure WakeUpNext(var Waiters: TAsyncFutureArray);
  protected
    { the items are Items_[Head..] }
    Items_: array of TJsonValue;
    Head: Integer;
    function TypeText: string; override;
    function Extra: string; override;
    function TakeItem: TJsonValue; virtual;
    procedure AddItem(const Item: TJsonValue); virtual;
  public
    constructor Create(AMaxSize: Integer = 0);
    destructor Destroy; override;
    { repr() and str() }
    function Repr: string; override;
    function Str: string;
    function QSize: Integer;
    function Empty: Boolean;
    function Full: Boolean;
    procedure Put(const Item: TJsonValue);
    procedure PutNowait(const Item: TJsonValue);
    function Get: TJsonValue;
    function GetNowait: TJsonValue;
    procedure TaskDone;
    procedure Join;
    property MaxSize: Integer read FMaxSize;
  end;

  { the smallest item first, by the order of Python }
  TAsyncPriorityQueue = class(TAsyncQueue)
  protected
    function TypeText: string; override;
    function TakeItem: TJsonValue; override;
    procedure AddItem(const Item: TJsonValue); override;
  end;

  TAsyncLifoQueue = class(TAsyncQueue)
  protected
    function TypeText: string; override;
    function TakeItem: TJsonValue; override;
  end;

  { ---- timeouts and groups ---- }

  TAsyncTimeoutState = (tsCreated, tsEntered, tsExpiring, tsExpired,
    tsExited);

  TAsyncTimeout = class
  private
    FState: TAsyncTimeoutState;
    FHandle: IAsyncHandle;
    FTask: IAsyncTask;
    FWhen: Double;
    FCancelling: Integer;
    procedure OnTimeout;
  public
    { a time of the loop, or ASYNC_NONE }
    constructor CreateAt(AWhen: Double);
    function When: Double;
    procedure Reschedule(AWhen: Double);
    function Expired: Boolean;
    function Repr: string;
    procedure Enter;
    { E is the exception that leaves the block, nil for none. If Leave
      returns, E goes on: raise it again. }
    procedure Leave(E: Exception);
    { async with }
    procedure Run(Block: TAsyncProc); overload;
    procedure Run(Block: TAsyncNestedProc); overload;
  end;

  TAsyncTaskGroup = class
  private
    FEntered, FExiting, FAborting, FParentCancelRequested: Boolean;
    FLoop: TAsyncLoop;
    FParentTask: IAsyncTask;
    FTasks: TAsyncTaskArray;
    FErrors: TAsyncExcArray;
    FBaseError: IAsyncExc;
    FOnCompleted: IAsyncFuture;
    procedure AbortAll;
    procedure DoLeave(E: Exception);
    procedure OnTaskDone(const Fut: IAsyncFuture);
  public
    function Repr: string;
    procedure Enter;
    { as TAsyncTimeout.Leave }
    procedure Leave(E: Exception);
    procedure Run(Block: TAsyncProc); overload;
    procedure Run(Block: TAsyncNestedProc); overload;
    function CreateTask(const Coro: ICoroutine; const Name: string = '';
      const Context: IAsyncContext = nil): IAsyncTask;
  end;

  { as_completed(): Next waits for one more, in the order they end }
  TAsyncAsCompleted = class
  private
    FKeep: IInterface;
    FJob: TObject;
    FLeft: Integer;
  public
    constructor Create(const What: array of IAwaitable;
      Timeout: Double = ASYNC_NONE);
    destructor Destroy; override;
    { False when there is nothing left. Raises the exception of what ended,
      or TimeoutError. }
    function Next(out Value: TJsonValue): Boolean;
    property Left: Integer read FLeft;
  end;

  TAsyncRunnerState = (rsCreated, rsInitialized, rsClosed);
  TAsyncDebug = (adDefault, adOff, adOn);

  TAsyncRunner = class
  private
    FState: TAsyncRunnerState;
    FDebug: TAsyncDebug;
    FFactory: TAsyncLoopFactory;
    FLoop: TAsyncLoop;
    FContext: IAsyncContext;
    FInterrupts: Integer;
    FSetLoop: Boolean;
    FMain: IAsyncTask;
    procedure Init;
    procedure OnSigint(Signum: Integer);
  public
    constructor Create(ADebug: TAsyncDebug = adDefault;
      AFactory: TAsyncLoopFactory = nil);
    { closes }
    destructor Destroy; override;
    procedure Close;
    { it belongs to the runner }
    function GetLoop: TAsyncLoop;
    function Run(const Coro: ICoroutine;
      const Context: IAsyncContext = nil): TJsonValue;
  end;

  { the result of a coroutine for another thread; Future belongs to it }
  IAsyncRemote = interface
    function Future: Futures.TFuture;
    { waits; raises what the coroutine raised }
    function GetResult(Timeout: Double = ASYNC_NONE): TJsonValue;
    function Cancel: Boolean;
    function Done: Boolean;
  end;

  TAsyncRaceResult = record
    Winner: Integer;         { -1 for None }
    Value: TJsonValue;
    Exceptions: TAsyncExcArray;
  end;

var
  { the class of AsyncNewEventLoop }
  AsyncLoopClass: TAsyncLoopClass = TAsyncLoop;
  { the number in the name of the last task without a name of its own }
  AsyncTaskNameCounter: LongInt = 0;
  { set by what has signal handlers that loops have to call }
  AsyncUsesSignals: Boolean = False;
  { attach_loop() of a watcher of child processes }
  AsyncAttachWatcher: procedure(Watcher: TObject; Loop: TAsyncLoop) = nil;

{ ---- functions with their arguments ---- }

function AsyncFn(Proc: TAsyncProc; const Name: string = ''): TAsyncFn;
  overload;
function AsyncFn(Proc: TAsyncNestedProc; const Name: string = ''): TAsyncFn;
  overload;
function AsyncFn(Func: TAsyncFunc; const Args: array of const;
  const Name: string = ''): TAsyncFn; overload;
function AsyncFn(Func: TAsyncNestedFunc; const Args: array of const;
  const Name: string = ''): TAsyncFn; overload;
function AsyncCall(const Fn: TAsyncFn): TJsonValue;
function AsyncDescribe(const Fn: TAsyncFn): string;

{ ---- coroutines ---- }

function Coro(const Fn: TAsyncFn): ICoroutine; overload;
function Coro(Proc: TAsyncProc; const Name: string = ''): ICoroutine;
  overload;
function Coro(Proc: TAsyncNestedProc; const Name: string = ''): ICoroutine;
  overload;
function Coro(Func: TAsyncFunc; const Args: array of const;
  const Name: string = ''): ICoroutine; overload;
function Coro(Func: TAsyncNestedFunc; const Args: array of const;
  const Name: string = ''): ICoroutine; overload;

{ waits for a coroutine, future or task and returns its result }
function Await(const What: IAwaitable): TJsonValue;
{ ---- asynchronous generators ---- }

{ a generator object; nothing runs before the first Next }
function AsyncGen(const Fn: TAsyncFn): IAsyncGenerator; overload;
function AsyncGen(Proc: TAsyncProc; const Name: string = ''):
  IAsyncGenerator; overload;
function AsyncGen(Proc: TAsyncNestedProc; const Name: string = ''):
  IAsyncGenerator; overload;
function AsyncGen(Func: TAsyncFunc; const Args: array of const;
  const Name: string = ''): IAsyncGenerator; overload;
function AsyncGen(Func: TAsyncNestedFunc; const Args: array of const;
  const Name: string = ''): IAsyncGenerator; overload;
{ yield, in the procedure of a generator: gives V and waits for the next
  value to be asked for. The result is what Send brings, else null. }
function AsyncYield(const V: TJsonValue): TJsonValue;

{ True inside a coroutine }
function AsyncInCoroutine: Boolean;

{ ---- loops ---- }

function AsyncGetRunningLoop: TAsyncLoop;
{ nil without one }
function AsyncRunningLoop: TAsyncLoop;
function AsyncGetEventLoop: TAsyncLoop;
procedure AsyncSetEventLoop(Loop: TAsyncLoop);
function AsyncGetEventLoopPolicy: TAsyncPolicy;
{ nil for the default one }
procedure AsyncSetEventLoopPolicy(Policy: TAsyncPolicy);
function AsyncNewEventLoop: TAsyncLoop;
function AsyncCopyContext: IAsyncContext;

function AsyncRun(const Main: ICoroutine; Debug: TAsyncDebug = adDefault;
  Factory: TAsyncLoopFactory = nil): TJsonValue;

{ ---- tasks ---- }

function AsyncCreateTask(const What: ICoroutine; const Name: string = '';
  const Context: IAsyncContext = nil): IAsyncTask;
{ a TaskFactory that runs a task at once until it waits }
function AsyncEagerTaskFactory(Loop: TAsyncLoop; const What: ICoroutine;
  const Context: IAsyncContext): IAsyncTask;
function AsyncEnsureFuture(const What: IAwaitable; Loop: TAsyncLoop = nil):
  IAsyncFuture;
{ nil outside of a task }
function AsyncCurrentTask(Loop: TAsyncLoop = nil): IAsyncTask;
{ in the order they were made }
function AsyncAllTasks(Loop: TAsyncLoop = nil): TAsyncTaskArray;
procedure AsyncSleep(Delay: Double);
function AsyncSleep(Delay: Double; const Value: TJsonValue): TJsonValue;
function AsyncGather(const What: array of IAwaitable;
  ReturnExceptions: Boolean = False): IAsyncFuture;
{ ReturnWhen is FIRST_COMPLETED, FIRST_EXCEPTION or ALL_COMPLETED of the
  Futures unit }
procedure AsyncWait(const What: array of IAsyncFuture; out Done,
  Pending: TAsyncFutureArray; Timeout: Double = ASYNC_NONE;
  const ReturnWhen: string = ALL_COMPLETED);
function AsyncWaitFor(const What: IAwaitable; Timeout: Double): TJsonValue;
function AsyncShield(const What: IAwaitable): IAsyncFuture;
{ timeout() and timeout_at(); freed by the caller }
function AsyncTimeout(Delay: Double): TAsyncTimeout;
function AsyncTimeoutAt(When: Double): TAsyncTimeout;
{ from another thread }
function AsyncRunCoroutineThreadsafe(const What: ICoroutine;
  Loop: TAsyncLoop): IAsyncRemote;
{ runs Fn in a thread and waits for it }
function AsyncToThread(const Fn: TAsyncFn): TJsonValue;
function AsyncStaggeredRace(const Fns: array of TAsyncFn; Delay: Double):
  TAsyncRaceResult;

{ ---- for other units with transports ---- }

procedure AsyncSetResultUnlessCancelled(const Fut: IAsyncFuture;
  const V: TJsonValue);
{ the argument of CallExceptionHandler }
function AsyncErrorContext(const Message: string; Exc: Exception):
  TAsyncErrorContext;
procedure AsyncAddText(var Context: TAsyncErrorContext; const Name,
  Text: string);
{ SystemExit and KeyboardInterrupt }
function AsyncIsBaseError(E: Exception): Boolean;

{ ---- exceptions ---- }

{ the exception that is being handled; the box takes it over }
function AsyncCaptureExc: IAsyncExc;
{ the text of some frames, a line for each }
function AsyncFormatFrames(const Frames: TAsyncFrames): string;
{ a copy of E }
function AsyncCopyExc(E: Exception): Exception;
function AsyncBoxCopy(E: Exception): IAsyncExc;
{ repr(E) and the name of its Python class }
function AsyncExcRepr(E: Exception): string;
function AsyncExcName(E: Exception): string;
{ an exception as a value, in the results of AsyncGather }
function AsyncExcValue(E: Exception): TJsonValue;
function AsyncIsExcValue(const V: TJsonValue): Boolean;
{ repr(V), also with exceptions in it }
function AsyncValueRepr(const V: TJsonValue): string;

implementation

uses
  Math, StringX, ReprLib, Logging, Warnings, Signal,
  PyOperator, FormatX;

{$I aio_debug.inc}
{$I aio_base.inc}
{$I aio_futures.inc}
{$I aio_policy.inc}
{$I aio_loop.inc}
{$I aio_tasks.inc}
{$I aio_generators.inc}
{$I aio_sync.inc}

initialization
  InitCriticalSection(RefLock);
  ExceptionGroups.ExceptionNameHook := @AsyncExcName;

finalization
  FreeAndNil(DefaultPolicy);
  DoneCriticalSection(RefLock);
end.
