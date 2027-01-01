  { ---- managers ---- }

  { An object in the process of a manager. Each client is served by its own
    thread, so a descendant with data of its own needs a lock. }
  TMpManaged = class
  private
    FRefs, FBusy: Integer;
    FOwned, FKept: Boolean;
  public
    constructor Create(const Args, Kwds: TPickleValue); virtual;
    { the names of the methods that proxies may call }
    function Exposed: TStringArray; virtual;
    function Call(const Method: string; const Args, Kwds: TPickleValue):
      TPickleValue; virtual;
    { for a method that gives a new proxy: its object and type id }
    function CallNew(const Method: string; const Args, Kwds: TPickleValue;
      out TypeId: string): TMpManaged; virtual;
    { what GetValue of the proxy gives }
    function Value: TPickleValue; virtual;
    function Repr: string; virtual;
  end;
  TMpManagedClass = class of TMpManaged;
  { gives an object, always the same or a new one; it is not freed }
  TMpFactory = function(const Args: TPickleValue): TMpManaged;

  TMpManagerState = class
  private
    FRefs: Integer;
    FValue: (msInitial, msStarted, msShutdown);
  public
    procedure AddRef;
    procedure DropRef;
  end;

  { an object of a manager, seen from another process; a proxy that comes
    out of a queue or another proxy belongs to who takes it }
  TMpProxy = class(TMpObject)
  private
    FTypeId, FId: string;
    FAddress: TPickleValue;
    FAuthkey: RawByteString;
    FSerializer: string;
    FState: TMpManagerState;
    FSerial: Int64;
    FCounted: Boolean;
    FFinal: TObject;
    procedure Init(const ATypeId, AId: string;
      const AAddress: TPickleValue; const AAuthkey: RawByteString;
      const ASerializer: string; AState: TMpManagerState; AIncRef: Boolean);
    procedure IncRef;
    procedure DecRef;
    function GetConnection: TMpConnection;
    procedure Connect;
  protected
    procedure AfterFork; override;
    function GetState: TPickleValue; override;
    procedure SetState(const State: TPickleValue); override;
    function PyType: string; override;
  public
    destructor Destroy; override;
    { calls a method of the object with positional arguments }
    function Call(const Method: string; const Args: array of const):
      TPickleValue;
    function CallMethod(const Method: string; const Args,
      Kwds: TPickleValue): TPickleValue;
    { a copy of the object }
    function GetValue: TPickleValue;
    { str(), which is the repr() of the object }
    function Str: string;
    function Repr: string; override;
    property TypeId: string read FTypeId;
    property Id: string read FId;
  end;
  TMpProxyClass = class of TMpProxy;

  TMpPoolProxy = class;

  { gives the keys of a dict one by one }
  TMpIteratorProxy = class(TMpProxy)
  protected
    function PyType: string; override;
  public
    function Next(out V: TPickleValue): Boolean;
  end;

  { an index is an integer; MP_DEFAULT is None in a slice }
  TMpListProxy = class(TMpProxy)
  private
    function GetItem(I: Int64): TPickleValue;
    procedure SetItem(I: Int64; const V: TPickleValue);
  protected
    function PyType: string; override;
  public
    function Len: Int64;
    function Contains(const V: TPickleValue): Boolean;
    { list + V, list * N and reversed(list), as new lists }
    function Add(const V: TPickleValue): TPickleValue;
    function Mul(N: Int64): TPickleValue;
    function Reversed: TPickleValue;
    procedure IMul(N: Int64);
    procedure Append(const V: TPickleValue);
    procedure Extend(const V: TPickleValue);
    procedure Insert(I: Int64; const V: TPickleValue);
    function Pop(I: Int64 = -1): TPickleValue;
    procedure Remove(const V: TPickleValue);
    function IndexOf(const V: TPickleValue): Int64;
    function CountOf(const V: TPickleValue): Int64;
    procedure Reverse;
    procedure Sort(Descending: Boolean = False);
    procedure Delete(I: Int64);
    function Slice(Start: Int64 = MP_DEFAULT; Stop: Int64 = MP_DEFAULT;
      Step: Int64 = 1): TPickleValue;
    procedure SetSlice(Start, Stop, Step: Int64; const V: TPickleValue);
    procedure DeleteSlice(Start, Stop: Int64; Step: Int64 = 1);
    property Items[I: Int64]: TPickleValue read GetItem write SetItem;
      default;
  end;

  TMpDictProxy = class(TMpProxy)
  private
    function GetItem(const Key: TPickleValue): TPickleValue;
    procedure SetItem(const Key, V: TPickleValue);
    function GetNamed(const Key: string): TPickleValue;
    procedure SetNamed(const Key: string; const V: TPickleValue);
  protected
    function PyType: string; override;
  public
    function Len: Int64;
    function Contains(const Key: TPickleValue): Boolean;
    procedure Delete(const Key: TPickleValue);
    function Get(const Key: TPickleValue): TPickleValue;
    function Get(const Key, Default_: TPickleValue): TPickleValue;
    function Pop(const Key: TPickleValue): TPickleValue;
    function Pop(const Key, Default_: TPickleValue): TPickleValue;
    function PopItem: TPickleValue;
    function SetDefault(const Key, Default_: TPickleValue): TPickleValue;
    { with a dict or pairs }
    procedure Update(const V: TPickleValue);
    procedure Clear;
    function Copy: TPickleValue;
    { lists }
    function Keys: TPickleValue;
    function Values: TPickleValue;
    function Pairs: TPickleValue;
    function Iterate: TMpIteratorProxy;
    property Items[const Key: TPickleValue]: TPickleValue read GetItem
      write SetItem; default;
    { with a str as the key }
    property Named[const Key: string]: TPickleValue read GetNamed
      write SetNamed;
  end;

  TMpNamespaceProxy = class(TMpProxy)
  private
    function GetAttr(const Name: string): TPickleValue;
    procedure SetAttr(const Name: string; const V: TPickleValue);
  protected
    function PyType: string; override;
  public
    procedure DelAttr(const Name: string);
    property Attr[const Name: string]: TPickleValue read GetAttr
      write SetAttr; default;
  end;

  TMpValueProxy = class(TMpProxy)
  private
    function Read: TPickleValue;
    procedure Write(const V: TPickleValue);
  protected
    function PyType: string; override;
  public
    property Value: TPickleValue read Read write Write;
  end;

  { slices are lists }
  TMpArrayProxy = class(TMpProxy)
  private
    function GetItem(I: Int64): TPickleValue;
    procedure SetItem(I: Int64; const V: TPickleValue);
  protected
    function PyType: string; override;
  public
    function Len: Int64;
    function Slice(Start: Int64 = MP_DEFAULT; Stop: Int64 = MP_DEFAULT;
      Step: Int64 = 1): TPickleValue;
    property Items[I: Int64]: TPickleValue read GetItem write SetItem;
      default;
  end;

  { queue.Queue }
  TMpQueueProxy = class(TMpProxy)
  public
    procedure Put(const V: TPickleValue; Block: Boolean = True;
      Timeout: Double = MP_NONE);
    procedure PutNowait(const V: TPickleValue);
    function Get(Block: Boolean = True; Timeout: Double = MP_NONE):
      TPickleValue;
    function GetNowait: TPickleValue;
    function QSize: Int64;
    function Empty: Boolean;
    function Full: Boolean;
    procedure TaskDone;
    procedure Join;
  end;

  { of Lock, RLock, Semaphore and BoundedSemaphore }
  TMpAcquirerProxy = class(TMpProxy)
  protected
    function PyType: string; override;
  public
    function Acquire(Block: Boolean = True; Timeout: Double = MP_NONE):
      Boolean;
    procedure Release;
  end;

  TMpConditionProxy = class(TMpAcquirerProxy)
  protected
    function PyType: string; override;
  public
    function Wait(Timeout: Double = MP_NONE): Boolean;
    function WaitFor(Predicate: TMpNestedPredicate;
      Timeout: Double = MP_NONE): Boolean;
    procedure Notify(N: Integer = 1);
    procedure NotifyAll;
  end;

  TMpEventProxy = class(TMpProxy)
  protected
    function PyType: string; override;
  public
    function IsSet: Boolean;
    procedure SetEvent;
    procedure Clear;
    function Wait(Timeout: Double = MP_NONE): Boolean;
  end;

  TMpBarrierProxy = class(TMpProxy)
  private
    function GetParties: Int64;
    function GetWaiting: Int64;
    function GetBroken: Boolean;
  protected
    function PyType: string; override;
  public
    function Wait(Timeout: Double = MP_NONE): Int64;
    procedure Reset;
    procedure Abort;
    property Parties: Int64 read GetParties;
    property Waiting: Int64 read GetWaiting;
    property Broken: Boolean read GetBroken;
  end;

  { the server of a manager in this process, from TMpManager.GetServer }
  TMpServer = class
  private
    FListener: TMpListener;
    FAuthkey: RawByteString;
    FSerializer: string;
    FLock: TThrLock;
    FStop: TThrEvent;
    FObjects: TStringList;
    FThreads: TList;
    procedure Accepter;
    function CreateObject(const TypeId: string; const Args,
      Kwds: TPickleValue): TPickleValue;
    function Track(Obj: TMpManaged; const TypeId: string): TPickleValue;
    procedure IncRef(const Id: string);
    procedure DecRef(const Id: string);
    function Find(const Id: string): TMpManaged;
    procedure Finish(Obj: TMpManaged);
    function DebugInfo: string;
    procedure HandleRequest(C: TMpConnection);
    procedure ServeClient(C: TMpConnection);
    function Answer(const Request: TPickleValue): TPickleValue;
    function GetAddress: TPickleValue;
  protected
    { what a client asks the server itself }
    function PublicCall(C: TMpConnection; const Name: string; const Args,
      Kwds: TPickleValue): TPickleValue; virtual;
  public
    constructor Create(const AAddress: TPickleValue;
      const AAuthkey: RawByteString); virtual;
    destructor Destroy; override;
    { returns when a client shuts it down }
    procedure ServeForever;
    property Address: TPickleValue read GetAddress;
  end;
  TMpServerClass = class of TMpServer;

  { SyncManager }
  TMpManager = class
  private
    FAddress: TPickleValue;
    FAuthkey: RawByteString;
    FCtx: TMpContext;
    FState: TMpManagerState;
    FTimeout: Double;
    FProcess: TMpProcess;
    FFinal: TObject;
    FSerializer: string;
    procedure DoShutdown;
    function Ask(const Name: string; const Args: array of const):
      TPickleValue;
  protected
    function PyType: string; virtual;
    function ServerClass: TMpServerClass; virtual;
    function HasType(const TypeId: string): Boolean; virtual;
    procedure NeedInitial(ForServer: Boolean); virtual;
  public
    { Address None lets it choose, Authkey '' is that of the process. The
      Serializer 'xmlrpclib' needs the unit MpXmlRpc. }
    constructor Create(const AAddress: TPickleValue;
      const AAuthkey: RawByteString = ''; ACtx: TMpContext = nil;
      ShutdownTimeout: Double = 1.0; const ASerializer: string = 'pickle');
      virtual;
    constructor Create;
    { shuts it down }
    destructor Destroy; override;
    { starts the process of the server }
    procedure Start(Initializer: TMpProc = nil);
    procedure Start(Initializer: TMpProc; const InitArgs: array of const);
    { uses a server that is already there }
    procedure Connect;
    function GetServer: TMpServer;
    procedure Shutdown;
    procedure Join(Timeout: Double = MP_NONE);
    { an object of a registered type; the caller frees the proxies }
    function New(const TypeId: string; const Args: array of const):
      TMpProxy;
    function NewTuple(const TypeId: string; const Args,
      Kwds: TPickleValue): TMpProxy;
    function NewList: TMpListProxy;
    function NewList(const Initial: TPickleValue): TMpListProxy;
    function NewDict: TMpDictProxy;
    function NewDict(const Initial: TPickleValue): TMpDictProxy;
    { with the attributes of a dict }
    function NewNamespace: TMpNamespaceProxy;
    function NewNamespace(const Attributes: TPickleValue):
      TMpNamespaceProxy;
    function NewValue(TypeCode: Char; const V: TPickleValue):
      TMpValueProxy;
    function NewArray(TypeCode: Char; const V: TPickleValue):
      TMpArrayProxy;
    function NewQueue(MaxSize: Integer = 0): TMpQueueProxy;
    function NewJoinableQueue(MaxSize: Integer = 0): TMpQueueProxy;
    function NewEvent: TMpEventProxy;
    function NewLock: TMpAcquirerProxy;
    function NewRLock: TMpAcquirerProxy;
    function NewSemaphore(Value: Integer = 1): TMpAcquirerProxy;
    function NewBoundedSemaphore(Value: Integer = 1): TMpAcquirerProxy;
    function NewCondition: TMpConditionProxy;
    function NewBarrier(Parties: Integer; Timeout: Double = MP_NONE):
      TMpBarrierProxy;
    function NewPool(Processes: Integer = MP_CPUS;
      Initializer: TMpProc = nil): TMpPoolProxy;
    function NewPool(Processes: Integer; Initializer: TMpProc;
      const InitArgs: array of const; MaxTasksPerChild: Integer = 0):
      TMpPoolProxy;
    function NumberOfObjects: Integer;
    function DebugInfo: string;
    function Repr: string;
    property Address: TPickleValue read FAddress;
    { nil without a server of its own }
    property Process: TMpProcess read FProcess;
  end;

