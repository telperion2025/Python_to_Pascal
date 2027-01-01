  { ---- shared memory ---- }

  { a piece of the memory that all processes share }
  TMpBuffer = class(TMpObject)
  private
    FArena: TMpObject;
    FStart, FStop, FSize: Int64;
    FPid: Integer;
    function GetMemory: Pointer;
  protected
    function GetState: TPickleValue; override;
    procedure SetState(const State: TPickleValue); override;
  public
    constructor Create(ASize: Int64);
    destructor Destroy; override;
    property Memory: Pointer read GetMemory;
    property Size: Int64 read FSize;
  end;

  { threading.Barrier between processes }
  TMpBarrier = class(TMpObject)
  private
    FParties: Integer;
    FAction: TMpProc;
    FTimeout: Double;
    FCond: TMpCondition;
    FBuffer: TMpBuffer;
    FState, FCount: PLongInt;
    procedure Enter;
    procedure DoRelease;
    procedure DoWait(Timeout: Double);
    procedure DoBreak;
    function GetWaiting: Integer;
    function GetBroken: Boolean;
  protected
    function GetState: TPickleValue; override;
    procedure SetState(const State: TPickleValue); override;
    function PyType: string; override;
  public
    { Action runs in one of the processes when all have come }
    constructor Create(AParties: Integer; AAction: TMpProc = nil;
      ATimeout: Double = MP_NONE; ACtx: TMpContext = nil);
    destructor Destroy; override;
    { returns a number from 0 to Parties - 1, different in each process }
    function Wait(Timeout: Double = MP_NONE): Integer;
    procedure Reset;
    procedure Abort;
    function Repr: string; override;
    property Parties: Integer read FParties;
    property Waiting: Integer read GetWaiting;
    property Broken: Boolean read GetBroken;
  end;

  { A ctypes object in shared memory. The type codes are those of the
    module array: c b B h H i I l L q Q f d, and u for a wchar_t. }
  TMpRaw = class(TMpObject)
  private
    FTypeCode: Char;
    FItemSize: Integer;
    FLength: Int64;          { -1 for a single value }
    FBuffer: TMpBuffer;
    procedure Allocate(ATypeCode: Char; ALength: Int64);
    procedure AllocateBytes(N: Int64);
    function ByteSize: Int64;
  protected
    function GetData: Pointer; virtual;
    function CName: string; virtual;
    function GetState: TPickleValue; override;
    procedure SetState(const State: TPickleValue); override;
  public
    destructor Destroy; override;
    property TypeCode: Char read FTypeCode;
    { the memory, for quick access }
    property Data: Pointer read GetData;
  end;

  TMpRawValue = class(TMpRaw)
  private
    function GetValue: TPickleValue;
    procedure SetValue(const V: TPickleValue);
  public
    { Initial None leaves it zero }
    constructor Create(ATypeCode: Char; const Initial: TPickleValue);
    constructor Create(ATypeCode: Char);
    function Repr: string; override;
    property Value: TPickleValue read GetValue write SetValue;
  end;

  TMpRawArray = class(TMpRaw)
  private
    function GetItem(I: Int64): TPickleValue;
    procedure SetItem(I: Int64; const V: TPickleValue);
    function GetValue: TPickleValue;
    procedure SetValue(const V: TPickleValue);
    function GetRaw: TPickleValue;
    procedure SetRaw(const V: TPickleValue);
    function Locate(I: Int64): Pointer;
  public
    { a number of zeros, or the values }
    constructor Create(ATypeCode: Char; const Initial: TPickleValue);
    constructor Create(ATypeCode: Char; ALength: Int64);
    function Repr: string; override;
    { [Start:Stop:Step]; a list, or bytes for c and str for u }
    function Slice(Start: Int64 = MP_DEFAULT; Stop: Int64 = MP_DEFAULT;
      Step: Int64 = 1): TPickleValue;
    procedure SetSlice(Start, Stop, Step: Int64; const V: TPickleValue);
    property Len: Int64 read FLength;
    property Items[I: Int64]: TPickleValue read GetItem write SetItem;
      default;
    { only for c: the bytes up to the first zero, and all }
    property Value: TPickleValue read GetValue write SetValue;
    property Raw: TPickleValue read GetRaw write SetRaw;
  end;

  { with a lock }
  TMpSynchronized = class(TMpObject)
  private
    FObj: TMpRaw;
    FLock: TMpSemLock;
    FOwnsLock: Boolean;
    procedure Init(ALock: TMpSemLock; ACtx: TMpContext);
  protected
    function GetState: TPickleValue; override;
    procedure SetState(const State: TPickleValue); override;
  public
    destructor Destroy; override;
    procedure Acquire;
    procedure Release;
    function Repr: string; override;
    property Lock: TMpSemLock read FLock;
  end;

  TMpValue = class(TMpSynchronized)
  private
    function GetObj: TMpRawValue;
    function GetValue: TPickleValue;
    procedure SetValue(const V: TPickleValue);
    function GetInt: Int64;
    procedure SetInt(V: Int64);
    function GetFloat: Double;
    procedure SetFloat(V: Double);
  protected
    function PyType: string; override;
  public
    { without a lock it gets an RLock of its own }
    constructor Create(ATypeCode: Char; const Initial: TPickleValue;
      ALock: TMpSemLock = nil; ACtx: TMpContext = nil);
    constructor Create(ATypeCode: Char);
    property Obj: TMpRawValue read GetObj;
    property Value: TPickleValue read GetValue write SetValue;
    property AsInt: Int64 read GetInt write SetInt;
    property AsFloat: Double read GetFloat write SetFloat;
  end;

  TMpArray = class(TMpSynchronized)
  private
    function GetObj: TMpRawArray;
    function GetLen: Int64;
    function GetItem(I: Int64): TPickleValue;
    procedure SetItem(I: Int64; const V: TPickleValue);
    function GetValue: TPickleValue;
    procedure SetValue(const V: TPickleValue);
    function GetRaw: TPickleValue;
    procedure SetRaw(const V: TPickleValue);
  protected
    function PyType: string; override;
  public
    constructor Create(ATypeCode: Char; const Initial: TPickleValue;
      ALock: TMpSemLock = nil; ACtx: TMpContext = nil);
    constructor Create(ATypeCode: Char; ALength: Int64);
    function Slice(Start: Int64 = MP_DEFAULT; Stop: Int64 = MP_DEFAULT;
      Step: Int64 = 1): TPickleValue;
    procedure SetSlice(Start, Stop, Step: Int64; const V: TPickleValue);
    property Obj: TMpRawArray read GetObj;
    property Len: Int64 read GetLen;
    property Items[I: Int64]: TPickleValue read GetItem write SetItem;
      default;
    property Value: TPickleValue read GetValue write SetValue;
    property Raw: TPickleValue read GetRaw write SetRaw;
  end;

  { shared memory with a name }
  TMpSharedMemory = class(TMpObject)
  private
    FName: string;
    FSize: Int64;
    FBuf: PByte;
    FHandle: TMpHandle;
    FCreated: Boolean;
    function GetName: string;
    procedure Open(const AName: string; ACreate: Boolean; ASize: Int64);
  protected
    function GetState: TPickleValue; override;
    procedure SetState(const State: TPickleValue); override;
    function PyType: string; override;
    procedure Check;
  public
    { '' as the name chooses one, for a new one }
    constructor Create(const AName: string = ''; ACreate: Boolean = False;
      ASize: Int64 = 0);
    destructor Destroy; override;
    { buf[Offset:Offset + Count] }
    function ReadBytes(Offset, Count: Int64): RawByteString;
    procedure WriteBytes(Offset: Int64; const S: RawByteString);
    procedure Close;
    { removes the name }
    procedure Unlink;
    function Repr: string; override;
    property Name: string read GetName;
    { on some systems more than was asked for }
    property Size: Int64 read FSize;
    { nil after Close }
    property Buf: PByte read FBuf;
  end;

  { a list of int, float, bool, str, bytes and None in shared memory }
  TMpShareableList = class(TMpObject)
  private
    FShm: TMpSharedMemory;
    FLen: Int64;
    FOffsets: array of Int64;
    procedure Attach(const AName: string);
    function DataStart: Int64;
    function FormatStart: Int64;
    function CodeStart: Int64;
    function PyOffset(Position: Int64): Int64;
    function GetPacking(Position: Int64): string;
    procedure SetPacking(Position: Int64; const Fmt: string;
      const V: TPickleValue);
    procedure Pack(const Fmt: string; Offset: Int64; const V: TPickleValue);
    function GetItem(I: Int64): TPickleValue;
    procedure SetItem(I: Int64; const V: TPickleValue);
    function GetFormat: string;
  protected
    function GetState: TPickleValue; override;
    procedure SetState(const State: TPickleValue); override;
    function PyType: string; override;
  public
    { a new one with the values of a list or tuple }
    constructor Create(const Sequence: TPickleValue;
      const AName: string = '');
    { an existing one }
    constructor Create(const AName: string);
    destructor Destroy; override;
    function Len: Int64;
    function CountOf(const V: TPickleValue): Integer;
    function IndexOf(const V: TPickleValue): Integer;
    function AsList: TPickleValue;
    function Repr: string; override;
    property Items[I: Int64]: TPickleValue read GetItem write SetItem;
      default;
    property Format: string read GetFormat;
    property Shm: TMpSharedMemory read FShm;
  end;

