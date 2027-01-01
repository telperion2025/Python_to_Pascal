  { ---- pools ---- }

  TMpCallback = procedure(const Value: TPickleValue) of object;
  TMpErrorCallback = procedure(E: Exception) of object;
  { gives the next value; False at the end }
  TMpSource = function(out V: TPickleValue): Boolean of object;

  { what a pool has been asked for; the caller frees it }
  TMpPoolJob = class
  private
    FJob: Int64;
    FCache: TObject;         { nil when it is done }
    procedure Done;
    procedure DoSet(I: Int64; Success: Boolean; const V: TPickleValue);
      virtual; abstract;
  public
    constructor Create(ACache: TObject);
    destructor Destroy; override;
  end;

  { ApplyResult and MapResult }
  TMpAsyncResult = class(TMpPoolJob)
  private
    FEvent: TThrEvent;
    FSuccess, FIsMap: Boolean;
    FValue: TPickleValue;
    FCallback: TMpCallback;
    FErrorCallback: TMpErrorCallback;
    FChunkSize, FLeft: Int64;
    FTraceback: string;
    procedure Fail(const V: TPickleValue);
    procedure DoSet(I: Int64; Success: Boolean; const V: TPickleValue);
      override;
  public
    constructor Create(ACache: TObject; ACallback: TMpCallback;
      AErrorCallback: TMpErrorCallback);
    constructor CreateMap(ACache: TObject; AChunkSize, ALength: Int64;
      ACallback: TMpCallback; AErrorCallback: TMpErrorCallback);
    destructor Destroy; override;
    function Ready: Boolean;
    { without an exception }
    function Successful: Boolean;
    procedure Wait(Timeout: Double = MP_NONE);
    { the value; raises what the function has raised }
    function Get(Timeout: Double = MP_NONE): TPickleValue;
    function Repr: string;
    { the traceback of that exception in the worker }
    property RemoteTraceback: string read FTraceback;
  end;

  { the results of IMap and IMapUnordered, as they come }
  TMpIMapIterator = class(TMpPoolJob)
  private
    FLock: TThrLock;
    FCond: TThrCondition;
    FItems, FUnsorted: array of TPickleValue;
    FNumbers: array of Int64;
    FHead: Integer;
    FIndex, FLength: Int64;
    FUnordered, FChunked, FFailed: Boolean;
    FChunk: TPickleValue;
    FChunkPos: Integer;
    procedure DoSet(I: Int64; Success: Boolean; const V: TPickleValue);
      override;
    procedure SetTotal(N: Int64);
    function NextItem(out V: TPickleValue; Timeout: Double): Boolean;
  public
    constructor Create(ACache: TObject; AUnordered, AChunked: Boolean);
    destructor Destroy; override;
    { False at the end; raises what the function has raised }
    function Next(out V: TPickleValue; Timeout: Double = MP_NONE): Boolean;
  end;

  TMpPoolState = (psInit, psRun, psClose, psTerminate);

  TMpPool = class
  private
    FState, FWorkersState, FTasksState, FResultsState: TMpPoolState;
    FCtx: TMpContext;
    FCount, FMaxTasks: Integer;
    FInitializer: TMpCallable;
    FInitArgs: TPickleValue;
    FWorkers: array of TMpProcess;
    FInQueue, FOutQueue, FNotifier: TMpSimpleQueue;
    FTasks: TObject;
    FCache: TObject;
    FWorkerHandler, FTaskHandler, FResultHandler: TThrThread;
    FFinal: TObject;
    procedure CheckRunning;
    procedure HandleWorkers;
    procedure HandleTasks;
    procedure HandleResults;
    procedure DoTerminate;
    function GetSequence(Mode: Integer; const Fn: TMpCallable;
      const Args: TPickleValue; ChunkSize: Int64): TObject;
    function DoApply(const Fn: TMpCallable; const Args, Kwds: TPickleValue;
      Callback: TMpCallback; ErrorCallback: TMpErrorCallback):
      TMpAsyncResult;
    function DoMap(Mode: Integer; const Fn: TMpCallable;
      const Items: TPickleValue; ChunkSize: Int64; Callback: TMpCallback;
      ErrorCallback: TMpErrorCallback): TMpAsyncResult;
    function DoIMap(const Fn: TMpCallable; const Items: TPickleValue;
      Source: TMpSource; ChunkSize: Int64; Unordered: Boolean):
      TMpIMapIterator;
    function WaitAndFree(R: TMpAsyncResult): TPickleValue;
    procedure Repopulate;
  protected
    { these differ in a pool of threads }
    procedure SetupQueues; virtual;
    procedure PutTask(const V: TPickleValue); virtual;
    function GetResult: TPickleValue; virtual;
    procedure PutResult(const V: TPickleValue); virtual;
    procedure DrainResults; virtual;
    procedure HelpFinish; virtual;
    function WorkerCount: Integer; virtual;
    procedure AddWorker; virtual;
    function JoinExited: Boolean; virtual;
    procedure WaitForUpdates; virtual;
    procedure TerminateWorkers; virtual;
    procedure JoinWorkers; virtual;
    function PoolRef(const Fn: TMpCallable): TPickleValue; virtual;
    function PyType: string; virtual;
  public
    { MaxTasksPerChild 0 is None }
    constructor Create(Processes: Integer = MP_CPUS;
      Initializer: TMpProc = nil);
    constructor Create(Processes: Integer; Initializer: TMpProc;
      const InitArgs: array of const; MaxTasksPerChild: Integer = 0;
      ACtx: TMpContext = nil);
    { used by this unit: the initializer with a tuple for it }
    constructor CreateTuple(Processes: Integer;
      const Initializer: TMpCallable; const InitArgs: TPickleValue;
      MaxTasksPerChild: Integer; ACtx: TMpContext);
    { terminates it, if it still runs }
    destructor Destroy; override;
    { Func(*Args) }
    function Apply(Func: TMpFunc; const Args: TPickleValue): TPickleValue;
    function ApplyAsync(Func: TMpFunc; const Args: TPickleValue;
      Callback: TMpCallback = nil; ErrorCallback: TMpErrorCallback = nil):
      TMpAsyncResult;
    { Func(*Args, **Kwds) }
    function Apply(Func: TMpKwFunc; const Args, Kwds: TPickleValue):
      TPickleValue;
    function ApplyAsync(Func: TMpKwFunc; const Args, Kwds: TPickleValue;
      Callback: TMpCallback = nil; ErrorCallback: TMpErrorCallback = nil):
      TMpAsyncResult;
    { Func(Item) for all items; ChunkSize 0 is None }
    function Map(Func: TMpFunc; const Items: TPickleValue;
      ChunkSize: Int64 = 0): TPickleValue;
    function MapAsync(Func: TMpFunc; const Items: TPickleValue;
      ChunkSize: Int64 = 0; Callback: TMpCallback = nil;
      ErrorCallback: TMpErrorCallback = nil): TMpAsyncResult;
    { Func(*Item) }
    function StarMap(Func: TMpFunc; const Items: TPickleValue;
      ChunkSize: Int64 = 0): TPickleValue;
    function StarMapAsync(Func: TMpFunc; const Items: TPickleValue;
      ChunkSize: Int64 = 0; Callback: TMpCallback = nil;
      ErrorCallback: TMpErrorCallback = nil): TMpAsyncResult;
    function IMap(Func: TMpFunc; const Items: TPickleValue;
      ChunkSize: Int64 = 1): TMpIMapIterator;
    { Source is called in a thread of the pool }
    function IMap(Func: TMpFunc; Source: TMpSource;
      ChunkSize: Int64 = 1): TMpIMapIterator;
    function IMapUnordered(Func: TMpFunc; const Items: TPickleValue;
      ChunkSize: Int64 = 1): TMpIMapIterator;
    function IMapUnordered(Func: TMpFunc; Source: TMpSource;
      ChunkSize: Int64 = 1): TMpIMapIterator;
    { no more tasks }
    procedure Close;
    procedure Terminate;
    { waits for the workers, after Close or Terminate }
    procedure Join;
    function Repr: string;
  end;

  { the same with threads of this process; functions need no names }
  TMpThreadPool = class(TMpPool)
  private
    FIn, FOut: TObject;
    FThreads: array of TThrThread;
  protected
    procedure SetupQueues; override;
    procedure PutTask(const V: TPickleValue); override;
    function GetResult: TPickleValue; override;
    procedure PutResult(const V: TPickleValue); override;
    procedure DrainResults; override;
    procedure HelpFinish; override;
    function WorkerCount: Integer; override;
    procedure AddWorker; override;
    function JoinExited: Boolean; override;
    procedure WaitForUpdates; override;
    procedure TerminateWorkers; override;
    procedure JoinWorkers; override;
    function PoolRef(const Fn: TMpCallable): TPickleValue; override;
    function PyType: string; override;
  public
    destructor Destroy; override;
  end;

