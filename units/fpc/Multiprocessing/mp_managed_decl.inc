  { ---- pools and shared memory of a manager ---- }

  { AutoProxy[AsyncResult] }
  TMpAsyncResultProxy = class(TMpProxy)
  public
    function Ready: Boolean;
    function Successful: Boolean;
    procedure Wait(Timeout: Double = MP_NONE);
    function Get(Timeout: Double = MP_NONE): TPickleValue;
  end;

  { a pool in the process of the manager; functions need their names from
    MpRegister. The caller frees the proxies that it gets. }
  TMpPoolProxy = class(TMpProxy)
  private
    function CallMap(const Method: string; Func: TMpFunc;
      const Items: TPickleValue; ChunkSize: Int64): TPickleValue;
  protected
    function PyType: string; override;
  public
    function Apply(Func: TMpFunc; const Args: TPickleValue): TPickleValue;
    function Apply(Func: TMpKwFunc; const Args, Kwds: TPickleValue):
      TPickleValue;
    function ApplyAsync(Func: TMpFunc; const Args: TPickleValue):
      TMpAsyncResultProxy;
    function ApplyAsync(Func: TMpKwFunc; const Args, Kwds: TPickleValue):
      TMpAsyncResultProxy;
    function Map(Func: TMpFunc; const Items: TPickleValue;
      ChunkSize: Int64 = 0): TPickleValue;
    function MapAsync(Func: TMpFunc; const Items: TPickleValue;
      ChunkSize: Int64 = 0): TMpAsyncResultProxy;
    function StarMap(Func: TMpFunc; const Items: TPickleValue;
      ChunkSize: Int64 = 0): TPickleValue;
    function StarMapAsync(Func: TMpFunc; const Items: TPickleValue;
      ChunkSize: Int64 = 0): TMpAsyncResultProxy;
    function IMap(Func: TMpFunc; const Items: TPickleValue;
      ChunkSize: Int64 = 1): TMpIteratorProxy;
    function IMapUnordered(Func: TMpFunc; const Items: TPickleValue;
      ChunkSize: Int64 = 1): TMpIteratorProxy;
    procedure Close;
    procedure Terminate;
    procedure Join;
  end;

  { its server also keeps the names of pieces of shared memory }
  TMpSharedMemoryServer = class(TMpServer)
  private
    FSegments: TStringList;
    procedure DestroySegment(const AName: string);
  protected
    function PublicCall(C: TMpConnection; const Name: string; const Args,
      Kwds: TPickleValue): TPickleValue; override;
  public
    constructor Create(const AAddress: TPickleValue;
      const AAuthkey: RawByteString); override;
    destructor Destroy; override;
  end;

  { Removes the shared memory that it has made when it is shut down. It has
    no other objects than those of types of the program. }
  TMpSharedMemoryManager = class(TMpManager)
  protected
    function PyType: string; override;
    function ServerClass: TMpServerClass; override;
    function HasType(const TypeId: string): Boolean; override;
    procedure NeedInitial(ForServer: Boolean); override;
  public
    constructor Create(const AAddress: TPickleValue;
      const AAuthkey: RawByteString = ''; ACtx: TMpContext = nil;
      ShutdownTimeout: Double = 1.0; const ASerializer: string = 'pickle');
      override;
    destructor Destroy; override;
    { the caller frees the objects, the manager the memory }
    function SharedMemory(Size: Int64): TMpSharedMemory;
    function ShareableList(const Sequence: TPickleValue): TMpShareableList;
    { the names of what it keeps }
    function ListSegments: TStringArray;
    procedure ReleaseSegment(const AName: string);
  end;
