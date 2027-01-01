  { ---- ctypes structures ---- }

  TMpStructType = class;

  TMpStructField = record
    Name: string;
    TypeCode: Char;
    Struct: TMpStructType;       { instead of a type code }
    Count: Int64;                { of an array, else -1 }
    Offset: Int64;
  end;

  { ctypes.Structure or Union: fields at the places where C has them. The
    type must live as long as the objects that use it. }
  TMpStructType = class
  private
    FName: string;
    FUnion: Boolean;
    FSize: Int64;
    FAlign: Integer;
    FFields: array of TMpStructField;
    procedure AddField(const F: TMpStructField; ASize: Int64;
      AAlign: Integer);
    function GetState: TPickleValue;
    function IndexOf(const AName: string): Integer;
  public
    { used by this unit: a type from another process }
    constructor CreateState(const State: TPickleValue);
    constructor Create(const AName: string; AUnion: Boolean = False);
    { adds a field with a type code of the module array, or with a structure
      in it; Count makes an array of it. They return the type, so that one
      call can follow the other. }
    function Field(const AName: string; ATypeCode: Char;
      Count: Int64 = -1): TMpStructType;
    function Field(const AName: string; AStruct: TMpStructType;
      Count: Int64 = -1): TMpStructType;
    { like C, with the gaps }
    property Size: Int64 read FSize;
    property Alignment: Integer read FAlign;
    property Name: string read FName;
    function FieldNames: TStringArray;
  end;

  { RawValue(Type, ...), or a part of another one }
  TMpRawStruct = class(TMpRaw)
  private
    FType: TMpStructType;
    FPart: Pointer;              { the memory, if it is that of another }
    function Locate(const AName: string): Integer;
    function GetField(const AName: string): TPickleValue;
    procedure SetField(const AName: string; const V: TPickleValue);
  protected
    function GetData: Pointer; override;
    function GetState: TPickleValue; override;
    procedure SetState(const State: TPickleValue); override;
    function CName: string; override;
  public
    { used by this unit: see Part }
    constructor CreatePart(AType: TMpStructType; P: Pointer);
    { the values of the first fields; the others are zero }
    constructor Create(AType: TMpStructType; const Values: array of const);
    constructor CreateTuple(AType: TMpStructType;
      const Values: TPickleValue);
    { sets the fields in their order }
    procedure Assign(const Values: TPickleValue);
    { a structure that is a field, or element I of an array of them, as an
      object that uses the same memory; the caller frees it }
    function Part(const AName: string; I: Int64 = 0): TMpRawStruct;
    function Repr: string; override;
    property StructType: TMpStructType read FType;
    { arrays are lists, those with the code c bytes; a structure is a tuple
      of its fields }
    property Fields[const AName: string]: TPickleValue read GetField
      write SetField; default;
  end;

  { RawArray(Type, ...) }
  TMpRawStructArray = class(TMpRaw)
  private
    FType: TMpStructType;
    FItems: array of TMpRawStruct;
    function GetItem(I: Int64): TMpRawStruct;
  protected
    function GetState: TPickleValue; override;
    procedure SetState(const State: TPickleValue); override;
    function CName: string; override;
  public
    constructor Create(AType: TMpStructType; ALength: Int64);
    { a list of tuples with the values of the fields }
    constructor Create(AType: TMpStructType; const Initial: TPickleValue);
    destructor Destroy; override;
    function Repr: string; override;
    property Len: Int64 read FLength;
    { they belong to the array }
    property Items[I: Int64]: TMpRawStruct read GetItem; default;
  end;

  { Value(Type, ...): each access to a field takes the lock }
  TMpStruct = class(TMpSynchronized)
  private
    function GetObj: TMpRawStruct;
    function GetField(const AName: string): TPickleValue;
    procedure SetField(const AName: string; const V: TPickleValue);
  protected
    function PyType: string; override;
  public
    constructor Create(AType: TMpStructType; const Values: array of const;
      ALock: TMpSemLock = nil; ACtx: TMpContext = nil);
    property Obj: TMpRawStruct read GetObj;
    property Fields[const AName: string]: TPickleValue read GetField
      write SetField; default;
  end;

  { Array(Type, ...): the lock is only held while an element is looked up,
    as in Python, so use Acquire for more }
  TMpStructArray = class(TMpSynchronized)
  private
    function GetObj: TMpRawStructArray;
    function GetLen: Int64;
    function GetItem(I: Int64): TMpRawStruct;
  protected
    function PyType: string; override;
  public
    constructor Create(AType: TMpStructType; const Initial: TPickleValue;
      ALock: TMpSemLock = nil; ACtx: TMpContext = nil);
    constructor Create(AType: TMpStructType; ALength: Int64);
    property Obj: TMpRawStructArray read GetObj;
    property Len: Int64 read GetLen;
    property Items[I: Int64]: TMpRawStruct read GetItem; default;
  end;
