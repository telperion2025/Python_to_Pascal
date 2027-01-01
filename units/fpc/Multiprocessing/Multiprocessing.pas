unit Multiprocessing;

{ Multiprocessing - Free Pascal port of Python's package multiprocessing.

  Translated from CPython 3.12 (PSF-2.0; see NOTICE.md and LICENSE-PSF.txt):
  Lib/multiprocessing process, context, popen_fork, popen_spawn_posix,
  popen_forkserver, popen_spawn_win32, spawn, forkserver, util,
  resource_tracker, synchronize, queues, connection, reduction,
  resource_sharer, heap, sharedctypes, shared_memory, pool and managers, and
  Modules/_multiprocessing/semaphore.c.

  A function that runs in another process is a plain Pascal function that
  gets its arguments as a tuple:

    procedure Work(const Args: TPickleValue);

    P := TMpProcess.Create(@Work, [Q, 3]);

  Values are TPickleValue (unit Pickle), which other processes, also Python
  ones, read and write as pickles. An object of this unit in the arguments,
  a queue or a lock, comes out of them with MpObj(Args.Items[0]).

  Python finds the function in the new process by its name. This port does so
  too where the new process does not share memory with the old one, which are
  the start methods "spawn" (the only one on Windows) and "forkserver" (on
  Linux), and all calls through a pool or a manager. Such functions are made
  known with MpRegister('Work', @Work), and with these two the program starts
  with these calls and then with MpFreezeSupport, like a frozen Python
  program.

  Adaptations:
  - Objects are freed by their owner. Freeing a queue waits for its feeder
    thread, unless CancelJoinThread was called. What a new process got as
    its arguments lives as long as it.
  - None as a timeout is MP_NONE. A key or name '' is None, and so are 0 for
    MaxTasksPerChild and ChunkSize. An Initial value None is one that is
    left out.
  - Functions with keyword arguments have a parameter more, a dict. MpArgv
    has the arguments of the main program, also in its children.
  - A class with a Run of its own can only be started with "fork".
  - An exception from another process is raised as the class of the same name
    (EPyValueError for ValueError), or as EMpOtherError with the name. It has
    a text and no other arguments.
  - A connection, a proxy, shared memory or a socket (as TMpSocket) can go
    through a queue or pipe to a process that runs already, on Linux and
    Windows. Locks, queues and values can only be given to a new process, as
    in Python.
  - The structures of ctypes are described at run time (TMpStructType), with
    the gaps that C has. A list does where ctypes wants a tuple. Pointers and
    bit fields are not there.
  - An exception in a callback of a pool is printed. In Python it ends the
    thread for the results, so that the pool hangs.
  - A function without a registered name is an error of its task.
  - An index of a TMpShareableList before its start raises IndexError; Python
    reads other parts of the memory then.
  - Managers: a type of their own is a descendant of TMpManaged or a function
    that gives one, and names its methods in Exposed. The objects of managers
    understand each other only in programs with this unit: Python sends slices
    and exceptions as objects of its own. Pipes, listeners and clients work
    between the two for all values that the unit Pickle has.
  - The resource tracker and the fork server are this program, which starts
    itself with an option that no program should use (--multiprocessing-...);
    the initialization of this unit and MpFreezeSupport see it. Instead of
    modules, the fork server preloads by calling registered functions.
  - The tracker only keeps shared memory for the program that has made it. In
    Python 3.12 a program that attaches to the memory of another one removes
    it when it ends.
  - A library (not a program) has no tracker.
  - The serializer "xmlrpclib" of managers is in the unit MpXmlRpc.
  - SIGPIPE is ignored from the first pipe on, as in Python.
  - After a fork in a program with threads the child gets its memory from the
    C library, because the heap of Free Pascal may be locked.
  - Programs using this unit must list cthreads first in their uses clause on
    Unix. }

{$mode objfpc}{$H+}
{$modeswitch nestedprocvars}
{$MINFPCONSTPREC 64}

interface

uses
  {$IFDEF UNIX}
  BaseUnix, UnixType, Unix,
  {$ELSE}
  Windows,
  {$ENDIF}
  SysUtils, Classes, PyTypes, PyErrors, Pickle, Threading, SocketX;

const
  { None as a timeout }
  MP_NONE = THR_NONE;
  { a bound of a slice that is left out }
  MP_DEFAULT = Low(Int64);
  { a pool with as many processes as there are processors }
  MP_CPUS = Low(Integer);

type
  TMpHandle = PtrInt;          { a file descriptor or a Windows handle }

  { ---- exceptions ---- }

  EMpProcessError = class(EPyError)
    function PyName: string; override;
  end;
  EMpBufferTooShort = class(EMpProcessError)
  public
    Data: TByteArray;
    function PyName: string; override;
  end;
  EMpTimeoutError = class(EMpProcessError)
    function PyName: string; override;
  end;
  EMpAuthenticationError = class(EMpProcessError)
    function PyName: string; override;
  end;
  { queue.Empty and queue.Full }
  EMpEmpty = class(EPyError)
    function PyName: string; override;
  end;
  EMpFull = class(EPyError)
    function PyName: string; override;
  end;
  EMpPicklingError = class(EPyError)
    function PyName: string; override;
  end;
  EMpMaybeEncodingError = class(EPyError)
    function PyName: string; override;
  end;
  EMpRemoteError = class(EPyError)
    function PyName: string; override;
  end;
  EMpBrokenBarrierError = class(EPyRuntimeError)
    function PyName: string; override;
  end;
  { an exception from another process whose class is not known here }
  EMpOtherError = class(EPyError)
  private
    FName: string;
  public
    constructor CreateNamed(const AName, Msg: string);
    function PyName: string; override;
  end;
  { sys.exit(code) }
  EMpSystemExit = class(EPyError)
  public
    Code: TPickleValue;
    function PyName: string; override;
  end;

  { ---- functions and values ---- }

  TMpFunc = function(const Args: TPickleValue): TPickleValue;
  TMpProc = procedure(const Args: TPickleValue);
  { with keyword arguments, which are a dict }
  TMpKwFunc = function(const Args, Kwds: TPickleValue): TPickleValue;
  TMpKwProc = procedure(const Args, Kwds: TPickleValue);
  { one of these }
  TMpCallable = record
    Func: TMpFunc;
    Proc: TMpProc;
    KwFunc: TMpKwFunc;
    KwProc: TMpKwProc;
  end;

  TMpContext = class;

  { what can be an argument for another process }
  TMpObject = class
  private
    FPrev, FNext: TMpObject;
    FListed: Boolean;
  protected
    { called in a forked child }
    procedure AfterFork; virtual;
    procedure WatchForks;
    { __reduce__ and __setstate__ }
    function GetState: TPickleValue; virtual;
    procedure SetState(const State: TPickleValue); virtual;
    function PyType: string; virtual;
    function PyModule: string; virtual;
    procedure AssertSpawning;
  public
    constructor Create;
    { an object without its state, for SetState }
    constructor CreateBare; virtual;
    destructor Destroy; override;
    function Repr: string; virtual;
  end;
  TMpObjectClass = class of TMpObject;
  TMpObjects = array of TObject;

  { ---- processes ---- }

  TMpDaemon = (mdInherit, mdFalse, mdTrue);

  TMpProcess = class;

  { a started process }
  TMpPopen = class
  private
    FReturnCode: Integer;
    FHasReturnCode: Boolean;
    FPid: Integer;
    FSentinel, FOther: TMpHandle;
    {$IFDEF UNIX}
    FFds: array of LongInt;
    { it is not a child of this process }
    FForkserver: Boolean;
    procedure SendSignal(Sig: Integer);
    procedure LaunchFork(P: TMpProcess);
    procedure LaunchSpawn(P: TMpProcess);
    {$IFDEF LINUX}
    procedure LaunchForkserver(P: TMpProcess);
    function WaitForkserver(Timeout: Double): Boolean;
    {$ENDIF}
    function PollFlag(Flag: Integer): Boolean;
    {$ELSE}
    procedure Launch(P: TMpProcess);
    {$ENDIF}
    function DuplicateForChild(H: TMpHandle): TMpHandle;
  public
    constructor Create(P: TMpProcess; const Method: string);
    destructor Destroy; override;
    { these give False for None }
    function Poll: Boolean;
    function Wait(Timeout: Double = MP_NONE): Boolean;
    procedure Terminate;
    procedure Kill;
    property ReturnCode: Integer read FReturnCode;
    property Pid: Integer read FPid;
  end;

  TMpProcess = class(TMpObject)
  private
    FTarget: TMpCallable;
    FArgs, FKwargs: TPickleValue;
    FIdentity: array of Integer;
    FAuthkey: RawByteString;
    FDaemon: Boolean;
    FParentPid: Integer;
    FParentName, FName, FStartMethod: string;
    FPopen: TMpPopen;
    FClosed, FIsMain, FStarted: Boolean;
    procedure CheckClosed;
    procedure SetDaemon(ADaemon: Boolean);
    function GetPid: Integer;
    function Bootstrap(ParentSentinel: TMpHandle): Integer;
    { the start method it uses }
    function Method: string;
    procedure Discard;
  protected
    function GetState: TPickleValue; override;
    procedure SetState(const State: TPickleValue); override;
    function PyType: string; override;
    procedure Init(const AName: string; ADaemon: TMpDaemon;
      ACtx: TMpContext);
  public
    { for descendants that override Run, which can only be forked }
    constructor Create(const AName: string = '';
      ADaemon: TMpDaemon = mdInherit; ACtx: TMpContext = nil);
    constructor Create(ATarget: TMpProc; const AArgs: array of const;
      const AName: string = ''; ADaemon: TMpDaemon = mdInherit;
      ACtx: TMpContext = nil);
    constructor CreateTuple(ATarget: TMpProc; const AArgs: TPickleValue;
      const AName: string = ''; ADaemon: TMpDaemon = mdInherit;
      ACtx: TMpContext = nil);
    { with a tuple and a dict of keyword arguments }
    constructor Create(ATarget: TMpKwProc; const AArgs,
      AKwargs: TPickleValue; const AName: string = '';
      ADaemon: TMpDaemon = mdInherit; ACtx: TMpContext = nil);
    { closes; does not wait for a running process }
    destructor Destroy; override;
    procedure Run; virtual;
    procedure Start;
    procedure Terminate;
    procedure Kill;
    procedure Join(Timeout: Double = MP_NONE);
    function IsAlive: Boolean;
    procedure Close;
    { exitcode; False for None }
    function GetExitCode(out Code: Integer): Boolean;
    function ExitCode: Integer;
    { the handle that becomes ready when the process ends }
    function Sentinel: TMpHandle;
    function Repr: string; override;
    property Name: string read FName write FName;
    property Daemon: Boolean read FDaemon write SetDaemon;
    property Authkey: RawByteString read FAuthkey write FAuthkey;
    { 0 before the start }
    property Pid: Integer read GetPid;
    { '' if it is that of the default context at the start }
    property StartMethod: string read FStartMethod;
  end;
  TMpProcessArray = array of TMpProcess;

  { parent_process() }
  TMpParentProcess = class
  private
    FName: string;
    FPid: Integer;
    FSentinel: TMpHandle;
  public
    function IsAlive: Boolean;
    procedure Join(Timeout: Double = MP_NONE);
    function Repr: string;
    property Name: string read FName;
    property Pid: Integer read FPid;
    property Sentinel: TMpHandle read FSentinel;
  end;

  { ---- locks ---- }

  TMpSemLock = class(TMpObject)
  private
    FHandle: Pointer;
    FKind, FMaxValue, FCount: Integer;
    FLastTid: QWord;
    FName: string;
    FHasName, FIsForkCtx: Boolean;
    FPid: Integer;
    FCleanup: TObject;
    function GetValue: Integer;
  protected
    procedure AfterFork; override;
    function GetState: TPickleValue; override;
    procedure SetState(const State: TPickleValue); override;
    procedure Open(AKind, AValue, AMaxValue: Integer; ACtx: TMpContext);
    function OwnerText(out Counted: string): string;
  public
    destructor Destroy; override;
    function Acquire(Block: Boolean = True; Timeout: Double = MP_NONE):
      Boolean;
    procedure Release;
    { the calling thread holds it }
    function IsMine: Boolean;
    function IsZero: Boolean;
    { acquires minus releases of this process }
    property Count: Integer read FCount;
    property Handle: Pointer read FHandle;
  end;

  TMpSemaphore = class(TMpSemLock)
  protected
    function PyType: string; override;
  public
    constructor Create(AValue: Integer = 1; ACtx: TMpContext = nil);
    function Repr: string; override;
    property Value: Integer read GetValue;
  end;

  TMpBoundedSemaphore = class(TMpSemaphore)
  protected
    function PyType: string; override;
  public
    constructor Create(AValue: Integer = 1; ACtx: TMpContext = nil);
    function Repr: string; override;
  end;

  TMpLock = class(TMpSemLock)
  protected
    function PyType: string; override;
  public
    constructor Create(ACtx: TMpContext = nil);
    function Repr: string; override;
  end;

  TMpRLock = class(TMpSemLock)
  protected
    function PyType: string; override;
  public
    constructor Create(ACtx: TMpContext = nil);
    function Repr: string; override;
  end;

  TMpPredicate = function: Boolean of object;
  TMpNestedPredicate = function: Boolean is nested;

  TMpCondition = class(TMpObject)
  private
    FLock: TMpSemLock;
    FOwnsLock: Boolean;
    FSleeping, FWoken, FWait: TMpSemaphore;
  protected
    function GetState: TPickleValue; override;
    procedure SetState(const State: TPickleValue); override;
    function PyType: string; override;
  public
    { without a lock it gets an RLock of its own }
    constructor Create(ALock: TMpSemLock = nil; ACtx: TMpContext = nil);
    destructor Destroy; override;
    function Acquire(Block: Boolean = True; Timeout: Double = MP_NONE):
      Boolean;
    procedure Release;
    function Wait(Timeout: Double = MP_NONE): Boolean;
    function WaitFor(Predicate: TMpPredicate; Timeout: Double = MP_NONE):
      Boolean; overload;
    function WaitFor(Predicate: TMpNestedPredicate;
      Timeout: Double = MP_NONE): Boolean; overload;
    procedure Notify(N: Integer = 1);
    procedure NotifyAll;
    function Repr: string; override;
    property Lock: TMpSemLock read FLock;
  end;

  TMpEvent = class(TMpObject)
  private
    FCond: TMpCondition;
    FFlag: TMpSemaphore;
  protected
    function GetState: TPickleValue; override;
    procedure SetState(const State: TPickleValue); override;
    function PyType: string; override;
  public
    constructor Create(ACtx: TMpContext = nil);
    destructor Destroy; override;
    function IsSet: Boolean;
    procedure SetEvent;
    procedure Clear;
    function Wait(Timeout: Double = MP_NONE): Boolean;
    function Repr: string; override;
  end;

  { ---- connections ---- }

  { any handle, for MpWait }
  TMpHandleBox = class
  public
    Handle: TMpHandle;
    constructor Create(AHandle: TMpHandle);
  end;

  TMpConnection = class(TMpObject)
  private
    FHandle: TMpHandle;
    FClosed, FReadable, FWritable: Boolean;
    FSerializer: string;
    procedure CheckClosed;
    procedure CheckReadable;
    procedure CheckWritable;
    procedure BadMessageLength;
  protected
    function GetState: TPickleValue; override;
    procedure SetState(const State: TPickleValue); override;
    procedure DoClose; virtual; abstract;
    procedure DoSend(Buf: PByte; Size: Int64); virtual; abstract;
    { MaxSize -1 for none; False if the message is longer }
    function DoRecv(MaxSize: Int64; out Data: TByteArray): Boolean;
      virtual; abstract;
    function DoPoll(Timeout: Double): Boolean; virtual;
    function PyType: string; override;
    function PyModule: string; override;
  public
    constructor Create(AHandle: TMpHandle; AReadable: Boolean = True;
      AWritable: Boolean = True); virtual;
    destructor Destroy; override;
    procedure Send(const V: TPickleValue);
    function Recv: TPickleValue;
    procedure SendBytes(const Data: TByteArray; Offset: Int64 = 0);
    procedure SendBytes(const Data: TByteArray; Offset, Size: Int64);
    procedure SendBytes(const Data: RawByteString);
    function RecvBytes: TByteArray;
    function RecvBytes(MaxLength: Int64): TByteArray;
    { into Data from Offset on; returns the size }
    function RecvBytesInto(var Data: TByteArray; Offset: Int64 = 0): Int64;
    function RecvBytesStr: RawByteString;
    function Poll(Timeout: Double = 0): Boolean;
    function Fileno: TMpHandle;
    procedure Close;
    property Closed: Boolean read FClosed;
    property Readable: Boolean read FReadable;
    property Writable: Boolean read FWritable;
  end;
  TMpConnectionClass = class of TMpConnection;

  { over a file descriptor, on Windows a socket }
  TMpStreamConnection = class(TMpConnection)
  private
    procedure WriteAll(Buf: PByte; Size: Int64);
    procedure ReadAll(Buf: PByte; Size: Int64);
  protected
    {$IFDEF WINDOWS}
    function GetState: TPickleValue; override;
    procedure SetState(const State: TPickleValue); override;
    {$ENDIF}
    procedure DoClose; override;
    procedure DoSend(Buf: PByte; Size: Int64); override;
    function DoRecv(MaxSize: Int64; out Data: TByteArray): Boolean;
      override;
  end;

  {$IFDEF WINDOWS}
  { over a named pipe }
  TMpPipeConnection = class(TMpConnection)
  private
    FGotEmpty: Boolean;
  protected
    procedure DoClose; override;
    procedure DoSend(Buf: PByte; Size: Int64); override;
    function DoRecv(MaxSize: Int64; out Data: TByteArray): Boolean;
      override;
    function DoPoll(Timeout: Double): Boolean; override;
    function PyType: string; override;
  end;
  {$ENDIF}

  { a socket as an argument, or for a queue or a pipe }
  TMpSocket = class(TMpObject)
  private
    FSocket: TPySocket;
    FOwned: Boolean;
  protected
    {$IF DEFINED(LINUX) OR DEFINED(WINDOWS)}
    function GetState: TPickleValue; override;
    procedure SetState(const State: TPickleValue); override;
    {$ENDIF}
    function PyType: string; override;
  public
    { if Owned, it frees the socket }
    constructor Create(ASocket: TPySocket; AOwned: Boolean = False);
    destructor Destroy; override;
    { the socket, which then belongs to the caller }
    function Detach: TPySocket;
    function Repr: string; override;
    property Socket: TPySocket read FSocket;
  end;

  TMpListenerImpl = class;

  { An address is a tuple (host, port), or the name of a Unix socket or
    Windows pipe; PickleNone lets the listener choose. }
  TMpListener = class
  private
    FImpl: TMpListenerImpl;
    FAuthkey: RawByteString;
    function GetAddress: TPickleValue;
    function GetLastAccepted: TPickleValue;
  public
    { Family is AF_INET, AF_UNIX, AF_PIPE or '' for the one of the address }
    constructor Create(const AAddress: TPickleValue;
      const AFamily: string = ''; ABacklog: Integer = 1;
      const AAuthkey: RawByteString = '');
    constructor Create;
    destructor Destroy; override;
    function Accept: TMpConnection;
    procedure Close;
    property Address: TPickleValue read GetAddress;
    property LastAccepted: TPickleValue read GetLastAccepted;
  end;

  TMpListenerImpl = class
  protected
    FAddress, FLastAccepted: TPickleValue;
  public
    function Accept: TMpConnection; virtual; abstract;
    procedure Close; virtual; abstract;
  end;

  { ---- queues ---- }

  TMpQueueFeeder = class;

  TMpQueue = class(TMpObject)
  private
    FMaxSize: Integer;
    FReader, FWriter: TMpConnection;
    FRLock, FWLock: TMpLock;
    FSem: TMpBoundedSemaphore;
    FNotEmpty: TThrCondition;
    FNotEmptyLock: TThrLock;
    FBuffer: array of TPickleValue;
    FHead: Integer;
    FSentinel: Boolean;          { after the buffer }
    FFeeder: TMpQueueFeeder;
    FJoinCancelled, FClosed, FAbandoned, FIgnoreEpipe: Boolean;
    FCloser, FJoiner: TObject;
    procedure Reset;
    procedure StartThread;
    procedure Append(const V: TPickleValue);
    function Next(out V: TPickleValue): Boolean;
    procedure FinalClose;
    procedure FinalJoin;
    procedure CheckOpen;
  protected
    procedure AfterFork; override;
    function GetState: TPickleValue; override;
    procedure SetState(const State: TPickleValue); override;
    function PyType: string; override;
    function PyModule: string; override;
    procedure Feed;
    { the feeder could not send Item; writes to stderr }
    procedure OnFeederError(E: Exception; const Item: TPickleValue);
      virtual;
  public
    constructor Create(AMaxSize: Integer = 0; ACtx: TMpContext = nil);
    destructor Destroy; override;
    procedure FreeInstance; override;
    procedure Put(const V: TPickleValue; Block: Boolean = True;
      Timeout: Double = MP_NONE); virtual;
    procedure PutNowait(const V: TPickleValue);
    function Get(Block: Boolean = True; Timeout: Double = MP_NONE):
      TPickleValue;
    function GetNowait: TPickleValue;
    function QSize: Integer;
    function Empty: Boolean;
    function Full: Boolean;
    procedure Close;
    procedure JoinThread;
    procedure CancelJoinThread;
    { after the death of a reader: closes also when the feeder hangs }
    procedure TerminateBroken;
    { the feeder says nothing when no process reads any more }
    property IgnoreEpipe: Boolean read FIgnoreEpipe write FIgnoreEpipe;
  end;

  TMpQueueFeeder = class(TThrThread)
  private
    FQueue: TMpQueue;
  public
    procedure Run; override;
  end;

  TMpJoinableQueue = class(TMpQueue)
  private
    FUnfinished: TMpSemaphore;
    FCond: TMpCondition;
  protected
    function GetState: TPickleValue; override;
    procedure SetState(const State: TPickleValue); override;
    function PyType: string; override;
  public
    constructor Create(AMaxSize: Integer = 0; ACtx: TMpContext = nil);
    destructor Destroy; override;
    procedure Put(const V: TPickleValue; Block: Boolean = True;
      Timeout: Double = MP_NONE); override;
    procedure TaskDone;
    procedure Join;
  end;

  TMpSimpleQueue = class(TMpObject)
  private
    FReader, FWriter: TMpConnection;
    FRLock, FWLock: TMpLock;
  protected
    function GetState: TPickleValue; override;
    procedure SetState(const State: TPickleValue); override;
    function PyType: string; override;
    function PyModule: string; override;
  public
    constructor Create(ACtx: TMpContext = nil);
    destructor Destroy; override;
    procedure Close;
    function Empty: Boolean;
    function Get: TPickleValue;
    procedure Put(const V: TPickleValue);
    { the end that gets the values, for MpWait }
    property Reader: TMpConnection read FReader;
  end;

  {$I mp_memory_decl.inc}
  {$I mp_struct_decl.inc}
  {$I mp_pool_decl.inc}
  {$I mp_managers_decl.inc}
  {$I mp_managed_decl.inc}

  { ---- contexts ---- }

  { makes objects for one start method; the caller frees them }
  TMpContext = class
  private
    FName: string;           { '' for the default context }
    function GetStartMethod: string;
  public
    function NewProcess(ATarget: TMpProc; const AArgs: array of const;
      const AName: string = ''; ADaemon: TMpDaemon = mdInherit): TMpProcess;
    function NewLock: TMpLock;
    function NewRLock: TMpRLock;
    function NewCondition(ALock: TMpSemLock = nil): TMpCondition;
    function NewSemaphore(Value: Integer = 1): TMpSemaphore;
    function NewBoundedSemaphore(Value: Integer = 1): TMpBoundedSemaphore;
    function NewEvent: TMpEvent;
    function NewBarrier(Parties: Integer; Action: TMpProc = nil;
      Timeout: Double = MP_NONE): TMpBarrier;
    function NewQueue(MaxSize: Integer = 0): TMpQueue;
    function NewJoinableQueue(MaxSize: Integer = 0): TMpJoinableQueue;
    function NewSimpleQueue: TMpSimpleQueue;
    function NewPool(Processes: Integer = MP_CPUS;
      Initializer: TMpProc = nil):
      TMpPool;
    function NewValue(TypeCode: Char; const Initial: TPickleValue):
      TMpValue;
    function NewArray(TypeCode: Char; const Initial: TPickleValue):
      TMpArray;
    { started }
    function NewManager: TMpManager;
    { 'fork', 'spawn' or 'forkserver' }
    property StartMethod: string read GetStartMethod;
  end;

{ ---- values ---- }

{ a tuple or list of numbers, strings, booleans and TMpObjects; a
  TPickleValue is given by its address }
function MpArgs(const A: array of const): TPickleValue;
function MpList(const A: array of const): TPickleValue;
{ an object as a value, and back }
function MpRef(Obj: TMpObject): TPickleValue;
function MpObj(const V: TPickleValue): TMpObject;
function MpIsObj(const V: TPickleValue): Boolean;
{ integers, also booleans, else TypeError }
function MpInt(const V: TPickleValue): Int64;
function MpFloat(const V: TPickleValue): Double;
function MpBytes(const S: RawByteString): TPickleValue;
{ the contents of str, bytes and bytearray }
function MpText(const V: TPickleValue): RawByteString;
{ repr(V) and type(V).__name__ }
function MpRepr(const V: TPickleValue): string;
function MpTypeName(const V: TPickleValue): string;
{ a == b, and a < b, which can raise TypeError }
function MpEqual(const A, B: TPickleValue): Boolean;
function MpLess(const A, B: TPickleValue): Boolean;
{ pickles, with the objects in them }
function MpDumps(const V: TPickleValue): TByteArray;
function MpLoads(const Data: TByteArray): TPickleValue;

{ ---- functions for other processes ---- }

procedure MpRegister(const Name: string; Func: TMpFunc); overload;
procedure MpRegister(const Name: string; Proc: TMpProc); overload;
procedure MpRegister(const Name: string; Func: TMpKwFunc); overload;
procedure MpRegister(const Name: string; Proc: TMpKwProc); overload;
{ a class of the program; the name is that of the class }
procedure MpRegisterClass(AClass: TMpObjectClass);
{ in a process that was spawned: does its work and ends it }
procedure MpFreezeSupport;

{ ---- processes ---- }

function MpCurrentProcess: TMpProcess;
{ nil in the main process }
function MpParentProcess: TMpParentProcess;
function MpActiveChildren: TMpProcessArray;
function MpCpuCount: Integer;
{ sys.argv: the arguments of the first process, also in all others }
function MpArgv: TStringArray;
{ sys.exit() for a target: with a number, or with a text for stderr }
procedure MpExit(Code: Integer = 0);
procedure MpExit(const Text: string);

{ ---- contexts ---- }

{ '' for the default one }
function MpGetContext(const Method: string = ''): TMpContext;
{ '' if none was set and AllowNone }
function MpGetStartMethod(AllowNone: Boolean = False): string;
procedure MpSetStartMethod(const Method: string; Force: Boolean = False);
function MpGetAllStartMethods: TStringArray;
{ the program for "spawn", which is this one by default }
procedure MpSetExecutable(const Path: string);
function MpGetExecutable: string;
{ functions that the fork server calls once, before it forks the first
  process, by their names; unknown ones are left out }
procedure MpSetForkserverPreload(const Names: array of string);

{$IFDEF UNIX}
{ ---- the resource tracker ---- }

{ It is a process that removes the semaphores and shared memory that killed
  processes leave behind, and starts by itself when it is needed. RType is
  'semaphore' or 'shared_memory'. }
procedure MpTrackerEnsureRunning;
function MpTrackerGetFd: LongInt;
procedure MpTrackerRegister(const Name, RType: string);
procedure MpTrackerUnregister(const Name, RType: string);
{$ENDIF}
{$IFDEF LINUX}
procedure MpForkserverEnsureRunning;
{$ENDIF}

{ ---- connections ---- }

{ B is the writer and A the reader if not Duplex }
procedure MpPipe(out A, B: TMpConnection; Duplex: Boolean = True);
function MpClient(const Address: TPickleValue; const Family: string = '';
  const Authkey: RawByteString = ''): TMpConnection;
function MpInetAddress(const Host: string; Port: Integer): TPickleValue;
{ connections, sockets, processes (their end) and TMpHandleBoxes that are
  ready, in the order of Objects }
function MpWait(const Objects: array of TObject; Timeout: Double = MP_NONE):
  TMpObjects;
{ the digest for a challenge, in the forms of Python 3.12 and older ones }
procedure MpDeliverChallenge(C: TMpConnection; const Authkey: RawByteString;
  const DigestName: string = 'sha256');
procedure MpAnswerChallenge(C: TMpConnection; const Authkey: RawByteString);

{ a handle for another process, over a connection to it: on Unix a socket,
  that is a pipe with Duplex }
procedure MpSendHandle(C: TMpConnection; Handle: TMpHandle;
  DestinationPid: Integer);
function MpRecvHandle(C: TMpConnection): TMpHandle;
{ ends the thread that hands out connections and sockets which were sent,
  and closes those that nobody has fetched }
procedure MpStopSharer(Timeout: Double = MP_NONE);

{ sharedctypes.copy: a new object with the same contents }
function MpCopyRaw(Obj: TMpRaw): TMpRaw;

{ another form than pickles for what a manager and its clients send; the
  unit MpXmlRpc has the one named xmlrpclib }
type
  TMpDumps = function(const V: TPickleValue): TByteArray;
  TMpLoads = function(const Data: TByteArray): TPickleValue;
  TMpSerializer = record
    Name: string;
    Dumps: TMpDumps;
    Loads: TMpLoads;
  end;

procedure MpRegisterSerializer(const Name: string; Dumps: TMpDumps;
  Loads: TMpLoads);

{ ---- util ---- }

const
  MP_SUBDEBUG = 5;
  MP_SUBWARNING = 25;

{ messages of this unit go to the logger "multiprocessing" from the first
  of these calls on }
procedure MpGetLogger;
procedure MpLogToStderr(Level: Integer = 0);

{ repr() of an exception, and its Python class }
function MpExcRepr(E: Exception): string;
function MpExcName(E: Exception): string;

{$I mp_functions_decl.inc}

implementation

uses
  {$IFDEF UNIX}InitC, Os, {$ENDIF}{$IFDEF LINUX}Syscall, {$ENDIF}
  Math, BigNum, StringX, Json, HashLib, Signal, Logging, Traceback,
  Tempfile, Secrets, Warnings;

{$I mp_base.inc}
{$I mp_tracker.inc}
{$I mp_sync.inc}
{$I mp_connection.inc}
{$I mp_queues.inc}
{$I mp_process.inc}
{$I mp_forkserver.inc}
{$I mp_reduction.inc}
{$I mp_memory.inc}
{$I mp_struct.inc}
{$I mp_pool.inc}
{$I mp_managers.inc}
{$I mp_managed.inc}

initialization
  InitBase;
  {$IFDEF UNIX}
  if (ParamStr(1) = TRACKER_OPTION) and (ParamCount = 2) then
    { does not come back }
    RunTracker(StrToInt(ParamStr(2)));
  {$ENDIF}
  InitProcess;
  InitMemory;
  InitManagers;

finalization
  DoneProcess;
  DropStates(PickleNone);
  DoneMemory;
  {$IFDEF UNIX}
  StopTracker;
  {$ENDIF}
  DoneBase;
end.
