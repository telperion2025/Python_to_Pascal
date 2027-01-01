unit PickleObjects;

{ PickleObjects - the whole of Python's pickle module, over objects.

  The unit Pickle works with values: a list that stands at two places is
  two lists there. Here each value is an object with an identity, as in
  Python, so that shared and circular structures, objects of classes,
  persistent ids and out-of-band buffers can be read and written. Ported
  from CPython 3.12.13 (Modules/_pickle.c, Lib/pickle.py, Lib/copyreg.py
  and Lib/_compat_pickle.py); what Dumps writes is byte for byte what
  pickle.dumps writes for the same objects.

    var
      G: TPickleGraph;
      L: TPickleObject;
      Data: TByteArray;
    begin
      G := TPickleGraph.Create;
      L := G.List([1, 'two', 3.5]);
      L.Append(L);                       // a list that holds itself
      Data := G.Dumps(L);                // pickle.dumps(l)
      L := G.Loads(Data);                // L[3] = L
      G.Free;                            // frees all objects of the graph
    end.

  Objects: a TPickleGraph makes them and owns them: None, Bool, Int, Float,
  Str, Bytes, ByteArray, List, Tuple, Dict, NewSet, FrozenSet, Global (a
  class or function, by its module and name), Instance (an object of a
  class), Buffer (pickle.PickleBuffer) and Value (a date, time, datetime,
  timedelta or zone of the unit Pickle). Numbers, texts and Booleans of
  Pascal become objects by themselves where an array of TPickleArg is
  taken. ToValue and FromValue change to the values of the unit Pickle.

  Classes: an object of any Python class can be read, looked into and
  written again, without the class: its attributes are Attr['name'], the
  items of a subclass of list or dict are the items of the object, and
  Args has what its class was called with. Nothing of Python is run.
  PickleClass(Module, Name) says more about a class: which built-in class
  it is made of, and the Pascal class that stands for it:

    procedure GetPoint(Obj: TObject; State: TPickleObject);
    begin
      State.Attr['x'] := State.Graph.Int(TPoint3(Obj).X);
    end;
    procedure SetPoint(Obj: TObject; State: TPickleObject);
    begin
      TPoint3(Obj).X := State.Attr['x'].AsInt;
    end;
    ...
    RegisterPickleClass(TPoint3, 'geometry', 'Point', nil, @GetPoint,
      @SetPoint);
    Data := G.Dumps(G.Wrap(MyPoint));
    MyPoint := G.Loads(Data).Obj as TPoint3;

  Without GetPoint and SetPoint the published properties of the class are
  its attributes. Objects that Loads makes belong to the caller.

  TPickler and TUnpickler are the classes of pickle: several objects in one
  stream with one memo, Fast, FixImports, the encoding of the strings of
  Python 2, PersistentId and PersistentLoad, FindClass, ReducerOverride and
  a dispatch table of their own, BufferCallback and the buffers. Their
  methods are virtual, as subclasses are the way to use them in Python.
  copyreg.pickle() is RegisterClassReducer, and the extension codes of the
  unit CopyReg are used once the unit PickleCopyReg is in the program.

  Differences:
  - A class is known only by its name. REDUCE and NEWOBJ make an instance
    that remembers the call; dumping it writes the same call again. So
    __setstate__, __reduce__ and the like are not run: a state that is not
    a dict of attributes stays as it is, in State. RegisterPickleFunction
    gives a Python function (such as a state setter) a Pascal body.
  - Protocols 0 and 1 write the built-in class an object is made of. It is
    the one PickleClass says; if that says nothing, it is list or dict when
    the object has such items, tuple (or int, float, str, bytes) when that
    was the argument of __new__, or else object.
  - A str is UTF-8; surrogates are three bytes, as surrogatepass writes.
  - The order of a set is the order of adding, for Pascal has no hash().
  - READONLY_BUFFER makes a bytes object of a bytearray, not a memoryview. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, BigNum, PickleCodec, Pickle;

type
  EPickleError = PickleCodec.EPickleError;
  EPicklingError = PickleCodec.EPicklingError;
  EUnpicklingError = PickleCodec.EUnpicklingError;
  EPickleEOFError = PickleCodec.EPickleEOFError;
  EPickleValueError = PickleCodec.EPickleValueError;
  EPickleTypeError = PickleCodec.EPickleTypeError;
  EPickleAttributeError = PickleCodec.EPickleAttributeError;
  EPickleKeyError = class(PickleCodec.EPickleError);
  EPickleRuntimeError = class(PickleCodec.EPickleError);
  EPickleRecursionError = class(EPickleRuntimeError);

  TPickleKind = (poNone, poBool, poInt, poFloat, poStr, poBytes,
    poByteArray, poList, poTuple, poDict, poSet, poFrozenSet,
    { a class, a function or another thing with a name }
    poGlobal,
    { an object of a class }
    poInstance,
    { pickle.PickleBuffer }
    poBuffer,
    { a date, time, datetime, timedelta, timezone or ZoneInfo }
    poValue);

  TPickleGraph = class;
  TPickleObject = class;
  TPickleObjectArray = array of TPickleObject;

  { how an instance was made }
  TPickleHow = (
    { Cls.__new__(Cls, *Args, **Kwargs) }
    phNew,
    { Cls(*Args); Cls may also be a function }
    phCall);

  { an object, or a simple value that becomes one }
  TPickleArg = record
    Kind: (paObject, paBool, paInt, paFloat, paStr);
    Obj: TPickleObject;
    I: Int64;
    F: Double;
    S: string;
    class operator :=(A: TPickleObject): TPickleArg;
    class operator :=(A: Boolean): TPickleArg;
    class operator :=(A: Int64): TPickleArg;
    class operator :=(A: LongInt): TPickleArg;
    class operator :=(A: Double): TPickleArg;
    class operator :=(const A: string): TPickleArg;
    class operator :=(A: Char): TPickleArg;
  end;

  TPickleObject = class
  private
    FGraph: TPickleGraph;
    FKind: TPickleKind;
    FText: string;
    FNumber: TBigNum;
    FFloat: Double;
    FItems: TPickleObjectArray;
    FValues: TPickleObjectArray;
    FCount, FValueCount: Integer;
    { open addressing over the keys of a dict or set: places + 1 }
    FSlots: array of Integer;
    FValue: Pickle.TPickleValue;
    FZone: TPickleObject;
    FModule: string;
    FReadOnly: Boolean;
    { an instance }
    FHow: TPickleHow;
    FCls, FArgs, FKwargs, FAttrs, FSlotAttrs, FState: TPickleObject;
    FListItems, FDictItems: Boolean;
    FObj: TObject;
    function GetItem(Index: Integer): TPickleObject;
    procedure SetItem(Index: Integer; AValue: TPickleObject);
    function GetAttr(const AName: string): TPickleObject;
    procedure SetAttr(const AName: string; AValue: TPickleObject);
    function GetKey(Index: Integer): TPickleObject;
    function GetMapped(Index: Integer): TPickleObject;
    procedure Grow(AItem: TPickleObject);
    function Find(AKey: TPickleObject; out Slot: Integer): Integer;
    procedure Rehash(Size: Integer);
    function HasKeys: Boolean;
  public
    { str(type(obj).__name__), as messages have it }
    function TypeName: string;
    { the value of a simple object; EPickleTypeError for other kinds }
    function AsBool: Boolean;
    function AsInt: Int64;
    function AsBig: TBigNum;
    function AsFloat: Double;
    { a str, the bytes of a bytes, bytearray or buffer }
    function AsStr: string;
    function AsBytes: TByteArray;
    { the values of the unit Pickle. An object that holds itself, or that is
      of a class the other unit doesn't know, raises EPickleTypeError }
    function ToValue: Pickle.TPickleValue;
    { len() }
    property Count: Integer read FCount;
    { lists, and instances of a subclass of list }
    procedure Append(const A: TPickleArg);
    { dicts, and instances of a subclass of dict }
    procedure Put(const AKey, AValue: TPickleArg);
    function Lookup(const AKey: TPickleArg): TPickleObject;
    function Remove(const AKey: TPickleArg): Boolean;
    { sets: False if it was there }
    function Add(const A: TPickleArg): Boolean;
    function Contains(const A: TPickleArg): Boolean;
    { the class or function of an instance, and what it was called with }
    property Cls: TPickleObject read FCls;
    property How: TPickleHow read FHow;
    property Args: TPickleObject read FArgs;
    property Kwargs: TPickleObject read FKwargs;
    { its __dict__, a dict; nil if it has no attributes }
    property Attributes: TPickleObject read FAttrs;
    { the attributes in __slots__, a dict or nil }
    property SlotAttributes: TPickleObject read FSlotAttrs write FSlotAttrs;
    { a state for the __setstate__ of the class: nil for the usual one }
    property State: TPickleObject read FState write FState;
    { the Pascal object that it stands for }
    property Obj: TObject read FObj;
    { a buffer: True if its data can't be written to }
    property ReadOnly: Boolean read FReadOnly;
    { a global: its module, and its name, with points if it is inside a
      class }
    property ModuleName: string read FModule;
    property Name: string read FText;
    property Kind: TPickleKind read FKind;
    property Graph: TPickleGraph read FGraph;
    { the items of a list, tuple, set or dict (its keys) }
    property Items[Index: Integer]: TPickleObject read GetItem write SetItem;
      default;
    property Keys[Index: Integer]: TPickleObject read GetKey;
    property Values[Index: Integer]: TPickleObject read GetMapped;
    { an attribute of an instance, or a value of a dict with this key. nil
      if there is none; EPickleAttributeError is for Python }
    property Attr[const AName: string]: TPickleObject read GetAttr
      write SetAttr;
  end;

  { what __reduce_ex__ gives }
  TPickleReduce = record
    { not '': the object is the global of this name }
    Name: string;
    Func, Args, State: TPickleObject;
    { the fourth and fifth part: a list or nil, and a dict or nil }
    ListItems, DictItems: TPickleObject;
    Setter: TPickleObject;
  end;

  TPickler = class;
  TUnpickler = class;

  TPickleMake = function(Cls: TPickleObject; Args: TPickleObject): TObject;
  TPickleState = procedure(AObj: TObject; State: TPickleObject);
  TPickleReducer = function(P: TPickler; O: TPickleObject): TPickleReduce;
  TPickleFunction = function(U: TUnpickler; Args: TPickleObject):
    TPickleObject;

  { what this program knows about a class of Python }
  TPickleClassInfo = class
  private
    FModule, FName: string;
  public
    { the built-in class it is made of; poInstance stands for object }
    Base: TPickleKind;
    { a collections.namedtuple: its items are the arguments of __new__ }
    NamedTuple: Boolean;
    { an enum: a call with equal arguments gives the same object }
    ByValue: Boolean;
    { it has a __setstate__: the state is never taken for attributes }
    OwnState: Boolean;
    PascalClass: TClass;
    OnMake: TPickleMake;
    OnGetState, OnSetState: TPickleState;
    property ModuleName: string read FModule;
    property Name: string read FName;
  end;

  TPickleGraph = class
  private
    FObjects: TFPList;
    FNone, FTrue, FFalse, FEmptyStr, FEmptyBytes, FEmptyTuple: TPickleObject;
    FLatin: array[Byte] of TPickleObject;
    FByte: array[Byte] of TPickleObject;
    { dicts: texts, globals, objects by value, zones }
    FTexts, FGlobals, FByValue, FZones: TPickleObject;
    { Pascal objects and the objects that stand for them }
    FWrapped: TStringList;
    { True for what isn't to be freed }
    function Make(AKind: TPickleKind): TPickleObject;
    function MakeText(AKind: TPickleKind; const S: string): TPickleObject;
    function FindWrapped(AObj: TObject): TPickleObject;
    procedure KeepWrapped(AObj: TObject; O: TPickleObject);
  public
    constructor Create;
    destructor Destroy; override;
    function None: TPickleObject;
    function Bool(V: Boolean): TPickleObject;
    function Int(V: Int64): TPickleObject;
    function BigInt(const V: TBigNum): TPickleObject;
    function Float(V: Double): TPickleObject;
    { a new str, and the one str with this text, as sys.intern() gives }
    function Str(const S: string): TPickleObject;
    function Intern(const S: string): TPickleObject;
    function Bytes(const Data: TByteArray): TPickleObject;
    function Bytes(const S: string): TPickleObject;
    function ByteArray(const Data: TByteArray): TPickleObject;
    function ByteArray(const S: string): TPickleObject;
    function List: TPickleObject;
    function List(const AItems: array of TPickleArg): TPickleObject;
    function Tuple(const AItems: array of TPickleArg): TPickleObject;
    { keys and values in turn }
    function Dict: TPickleObject;
    function Dict(const Pairs: array of TPickleArg): TPickleObject;
    function NewSet: TPickleObject;
    function NewSet(const AItems: array of TPickleArg): TPickleObject;
    function FrozenSet(const AItems: array of TPickleArg): TPickleObject;
    { always the same object for the same names }
    function Global(const AModule, AName: string): TPickleObject;
    { an object of a class, made by Cls.__new__(Cls, *Args) }
    function Instance(const AModule, AName: string): TPickleObject;
    function Instance(const AModule, AName: string;
      const AArgs: array of TPickleArg): TPickleObject;
    { the same, made by the call Func(*Args) }
    function CallOf(const AModule, AName: string;
      const AArgs: array of TPickleArg): TPickleObject;
    function Buffer(const Data: TByteArray; AReadOnly: Boolean = False):
      TPickleObject;
    { a value of the unit Pickle. Dates and the like keep their kind }
    function FromValue(const V: Pickle.TPickleValue): TPickleObject;
    { the object that stands for a Pascal object of a registered class;
      always the same one. nil becomes None }
    function Wrap(AObj: TObject): TPickleObject;
    function Arg(const A: TPickleArg): TPickleObject;
    { pickle.dumps and pickle.loads }
    function Dumps(O: TPickleObject; Protocol: Integer = 4;
      FixImports: Boolean = True): TByteArray;
    function Loads(const Data: TByteArray): TPickleObject;
    procedure DumpToFile(O: TPickleObject; const FileName: string;
      Protocol: Integer = 4);
    function LoadFromFile(const FileName: string): TPickleObject;
  end;

  { a map from objects to their number }
  TPickleMemo = class
  private
    FKeys: array of TPickleObject;
    FNumbers: array of Int64;
    FCount: Integer;
    function Place(O: TPickleObject): Integer;
  public
    procedure Clear;
    procedure Put(O: TPickleObject; Number: Int64);
    function Find(O: TPickleObject; out Number: Int64): Boolean;
    property Count: Integer read FCount;
  end;

  { True keeps the data of the buffer in the pickle }
  TPickleBufferCallback = function(Buffer: TPickleObject): Boolean of object;

  TPickler = class
  private
    FGraph, FTemp: TPickleGraph;
    FStream: TStream;
    FFrame: TMemoryStream;
    FProto: Integer;
    FBin, FFixImports, FFast: Boolean;
    FMemo: TPickleMemo;
    FFastNesting: Integer;
    FFastMemo: TFPList;
    FDispatch: TStringList;
    FBufferCallback: TPickleBufferCallback;
    FDepth: Integer;
    procedure Write(const Data: TByteArray);
    procedure WriteOp(Op: Byte);
    procedure WriteText(const S: string);
    procedure CommitFrame(Force: Boolean);
    procedure WriteLarge(const Header: TByteArray; const Payload: string);
    procedure MemoPut(O: TPickleObject);
    procedure MemoGet(Number: Int64);
    procedure FastEnter(O: TPickleObject);
    procedure FastLeave(O: TPickleObject);
    procedure Save(O: TPickleObject; PersSave: Boolean = False);
    procedure SaveInt(const V: TBigNum);
    procedure SaveFloat(V: Double);
    procedure SaveStr(O: TPickleObject);
    procedure SaveBytesData(O: TPickleObject);
    procedure SaveByteArrayData(O: TPickleObject);
    procedure SaveBytes(O: TPickleObject);
    procedure SaveByteArray(O: TPickleObject);
    procedure SaveBuffer(O: TPickleObject);
    procedure SaveTuple(O: TPickleObject);
    procedure BatchList(O: TPickleObject; Exact: Boolean);
    procedure BatchDict(O: TPickleObject; Exact: Boolean);
    procedure SaveList(O: TPickleObject);
    procedure SaveDict(O: TPickleObject);
    procedure SaveSet(O: TPickleObject);
    procedure SaveFrozenSet(O: TPickleObject);
    procedure SaveGlobal(O: TPickleObject; const AName: string);
    function NewStr(const S: string): TPickleObject;
    function NewBytes(const S: string): TPickleObject;
    procedure SaveCall(Func: TPickleObject;
      const AArgs: array of TPickleArg; O: TPickleObject);
    function SavePersistent(O: TPickleObject): Boolean;
    function ReduceValue(O: TPickleObject): TPickleReduce;
    function FindReducer(O: TPickleObject): TPickleReducer;
  protected
    { persistent_id(): nil for an object that is pickled as usual }
    function PersistentId(O: TPickleObject): TPickleObject; virtual;
    { reducer_override(): False for NotImplemented }
    function ReducerOverride(O: TPickleObject; out R: TPickleReduce):
      Boolean; virtual;
  public
    { Protocol -1 is the highest one. The stream is not freed }
    constructor Create(AGraph: TPickleGraph; AStream: TStream;
      Protocol: Integer = 4; AFixImports: Boolean = True;
      ABufferCallback: TPickleBufferCallback = nil);
    destructor Destroy; override;
    procedure Dump(O: TPickleObject);
    procedure ClearMemo;
    { save_reduce() }
    procedure SaveReduce(const R: TPickleReduce; O: TPickleObject);
    { object.__reduce_ex__(protocol) }
    function ReduceEx(O: TPickleObject): TPickleReduce;
    { dispatch_table[Cls] = Func. From the first call on, the global table
      is not used }
    procedure RegisterReducer(const AModule, AName: string;
      Func: TPickleReducer);
    { no memo: for old programs. Circular objects raise an error }
    property Fast: Boolean read FFast write FFast;
    property Protocol: Integer read FProto;
    property Memo: TPickleMemo read FMemo;
    { objects that live as long as the memo, for a ReducerOverride }
    property Temporary: TPickleGraph read FTemp;
    property Graph: TPickleGraph read FGraph;
  end;

  TUnpickler = class
  private
    FGraph: TPickleGraph;
    FStream: TStream;
    FData: string;
    FPos, FLen: Int64;
    FSeekable, FHasBuffers: Boolean;
    FProto: Integer;
    FFixImports: Boolean;
    FEncoding, FErrors: string;
    FStack: TPickleObjectArray;
    FTop: Integer;
    FMarks: array of Integer;
    FMemo: TPickleObjectArray;
    FMemoCount: Integer;
    { numbers that are too large for the array }
    FFar: TPickleObject;
    FBuffers: TPickleObjectArray;
    FNextBuffer: Integer;
    FMade: TFPList;
    function Fence: Integer;
    function Fill(N: Int64): Boolean;
    function ReadRaw(N: Int64): TByteArray;
    function ReadByte: Integer;
    function ReadUInt(N: Integer): UInt64;
    function ReadLine: TByteArray;
    function ReadName(Ascii: Boolean): string;
    procedure Underflow;
    procedure Push(O: TPickleObject);
    function Pop: TPickleObject;
    function Marker: TPickleObjectArray;
    procedure MemoPut(Number: Int64; O: TPickleObject);
    function MemoGet(Number: Int64): TPickleObject;
    procedure PutTop(Number: Int64);
    function TextOf(const Data: TByteArray): TPickleObject;
    procedure DoAppend(const AItems: TPickleObjectArray);
    procedure DoSetItems(const AItems: TPickleObjectArray);
    procedure DoAddItems(const AItems: TPickleObjectArray);
    procedure DoReduce;
    procedure DoNew(WithKwargs: Boolean);
    procedure DoBuild;
    procedure MakeObject(O: TPickleObject);
    function Instantiate(ACls, AArgs: TPickleObject): TPickleObject;
    function Reconstruct(AArgs: TPickleObject): TPickleObject;
    function LoadNext(out Res: TPickleObject): Boolean;
  protected
    { persistent_load() }
    function PersistentLoad(Pid: TPickleObject): TPickleObject; virtual;
    { find_class(): raise an error here for what must not be read. The
      names are those of Python 3 already }
    function FindClass(const AModule, AName: string): TPickleObject;
      virtual;
  public
    { The stream stands behind the pickle after Load, if it can seek. With
      Encoding 'bytes' the strings of Python 2 become bytes. }
    constructor Create(AGraph: TPickleGraph; AStream: TStream;
      AFixImports: Boolean = True; const AEncoding: string = 'ASCII';
      const AErrors: string = 'strict');
    destructor Destroy; override;
    { the out-of-band buffers, in the order of the callback }
    procedure SetBuffers(const ABuffers: array of TPickleArg);
    function Load: TPickleObject;
    { what Func(*Args) gives. Func is a global, or an object that can be
      called; nothing of Python is run }
    function CallObject(Func, AArgs: TPickleObject): TPickleObject;
    property Graph: TPickleGraph read FGraph;
  end;

{ what the program knows about a class; made at the first call }
function PickleClass(const AModule, AName: string): TPickleClassInfo;
{ the same, nil if nothing was said about the class }
function FindPickleClass(const AModule, AName: string): TPickleClassInfo;
{ The Pascal class stands for the Python class from now on. AMake nil makes the
  object with the plain TObject.Create, so a class whose own constructor
  has work to do needs an AMake; AGet and ASet nil use the published properties. }
function RegisterPickleClass(AClass: TClass; const AModule, AName: string;
  AMake: TPickleMake = nil; AGet: TPickleState = nil;
  ASet: TPickleState = nil): TPickleClassInfo;
{ a function of Python that Loads runs in Pascal }
procedure RegisterPickleFunction(const AModule, AName: string;
  Func: TPickleFunction);
{ copyreg.pickle(Cls, Func); nil takes it away }
procedure RegisterClassReducer(const AModule, AName: string;
  Func: TPickleReducer);
{ a part of a TPickleReduce with nothing in it }
function NoReduce: TPickleReduce;
{ the published properties of an object as attributes, and back }
procedure GetPublished(AObj: TObject; State: TPickleObject);
procedure SetPublished(AObj: TObject; State: TPickleObject);
{ a == b; objects of classes are equal only to themselves }
function PickleSame(A, B: TPickleObject): Boolean;

type
  { copyreg's extension registry; the unit PickleCopyReg sets these }
  TPickleExtensionCode = function(const AModule, AName: string): Int64;
  TPickleExtensionName = function(Code: Int64; out AModule, AName: string):
    Boolean;

var
  PickleExtensionCode: TPickleExtensionCode = nil;
  PickleExtensionName: TPickleExtensionName = nil;

implementation

uses
  TypInfo, Json, Codecs;

{$I pickle_names.inc}

const
  BATCHSIZE = 1000;
  FAST_NESTING_LIMIT = 50;
  { about 64 KB for one frame }
  FRAME_SIZE_TARGET = 65536;
  HIGHEST_PROTOCOL = 5;
  { deeper than this, Python raises RecursionError }
  MAX_DEPTH = 5000;

  { the names of the built-in classes }
  KindNames: array[TPickleKind] of string = ('NoneType', 'bool', 'int',
    'float', 'str', 'bytes', 'bytearray', 'list', 'tuple', 'dict', 'set',
    'frozenset', 'type', 'object', 'pickle.PickleBuffer', 'datetime');

var
  { the tables of this unit; names as 'module' #0 'name' }
  ClassInfos, Functions, Reducers: TStringList;

function FullName(const AModule, AName: string): string;
begin
  Result := AModule + #0 + AName;
end;

function NewTable: TStringList;
begin
  Result := TStringList.Create;
  Result.CaseSensitive := True;
  Result.UseLocale := False;
  Result.Sorted := True;
end;

{ ---- TPickleArg ---- }

class operator TPickleArg.:=(A: TPickleObject): TPickleArg;
begin
  Result.Kind := paObject;
  Result.Obj := A;
  Result.S := '';
  Result.I := 0;
  Result.F := 0;
end;

class operator TPickleArg.:=(A: Boolean): TPickleArg;
begin
  Result := TPickleArg(TPickleObject(nil));
  Result.Kind := paBool;
  Result.I := Ord(A);
end;

class operator TPickleArg.:=(A: Int64): TPickleArg;
begin
  Result := TPickleArg(TPickleObject(nil));
  Result.Kind := paInt;
  Result.I := A;
end;

class operator TPickleArg.:=(A: LongInt): TPickleArg;
begin
  Result := TPickleArg(Int64(A));
end;

class operator TPickleArg.:=(A: Double): TPickleArg;
begin
  Result := TPickleArg(TPickleObject(nil));
  Result.Kind := paFloat;
  Result.F := A;
end;

class operator TPickleArg.:=(const A: string): TPickleArg;
begin
  Result := TPickleArg(TPickleObject(nil));
  Result.Kind := paStr;
  Result.S := A;
end;

class operator TPickleArg.:=(A: Char): TPickleArg;
begin
  Result := TPickleArg(string(A));
end;

{ ---- equality and hashes ---- }

function IsNumber(O: TPickleObject): Boolean;
begin
  Result := O.FKind in [poBool, poInt, poFloat];
end;

{ an int or a bool as a whole number }
function WholeOf(O: TPickleObject): TBigNum;
begin
  Result := O.FNumber;
end;

function SameNumber(A, B: TPickleObject): Boolean;
var
  Swap: TPickleObject;
begin
  if (A.FKind = poFloat) and (B.FKind = poFloat) then
    Exit(A.FFloat = B.FFloat);
  if B.FKind = poFloat then
  begin
    Swap := A;
    A := B;
    B := Swap;
  end;
  if A.FKind <> poFloat then
    Exit(BigNum.BigEqual(WholeOf(A), WholeOf(B)));
  { infinities and NaN are no whole numbers }
  if (PickleCodec.FloatBitsOf(A.FFloat) shr 52) and $7FF = $7FF then
    Exit(False);
  if Frac(A.FFloat) <> 0 then
    Exit(False);
  Result := BigNum.BigEqual(BigNum.BigFromDoubleExact(A.FFloat),
    WholeOf(B));
end;

function PickleSame(A, B: TPickleObject): Boolean;
var
  N, Slot: Integer;
begin
  if A = B then
    Exit(True);
  if (A = nil) or (B = nil) then
    Exit(False);
  if IsNumber(A) and IsNumber(B) then
    Exit(SameNumber(A, B));
  { bytes and bytearray, set and frozenset compare by what they hold }
  if (A.FKind in [poBytes, poByteArray]) and
    (B.FKind in [poBytes, poByteArray]) then
    Exit(A.FText = B.FText);
  if (A.FKind in [poSet, poFrozenSet]) and
    (B.FKind in [poSet, poFrozenSet]) then
  begin
    if A.FCount <> B.FCount then
      Exit(False);
    for N := 0 to A.FCount - 1 do
      if B.Find(A.FItems[N], Slot) < 0 then
        Exit(False);
    Exit(True);
  end;
  if A.FKind <> B.FKind then
    Exit(False);
  case A.FKind of
    poStr:
      Result := A.FText = B.FText;
    poList, poTuple:
      begin
        if A.FCount <> B.FCount then
          Exit(False);
        for N := 0 to A.FCount - 1 do
          if not PickleSame(A.FItems[N], B.FItems[N]) then
            Exit(False);
        Result := True;
      end;
    poDict:
      begin
        if A.FCount <> B.FCount then
          Exit(False);
        for N := 0 to A.FCount - 1 do
        begin
          Slot := B.Find(A.FItems[N], Slot);
          if (Slot < 0) or
            not PickleSame(A.FValues[N], B.FValues[Slot]) then
            Exit(False);
        end;
        Result := True;
      end;
    poValue:
      Result := Pickle.PickleEqual(A.FValue, B.FValue);
  else
    { the same object, or nothing }
    Result := False;
  end;
end;

{ hashes may run over }
{$push}{$Q-}{$R-}

function TextHash(const S: string): LongWord;
var
  N: Integer;
begin
  { FNV-1a }
  Result := 2166136261;
  for N := 1 to Length(S) do
  begin
    Result := Result xor Ord(S[N]);
    Result := LongWord(UInt64(Result) * 16777619 and $FFFFFFFF);
  end;
end;

function PointerHash(P: Pointer): LongWord;
begin
  { the lowest bits of an address are always 0 }
  Result := LongWord((UInt64(PtrUInt(P)) shr 4) * 2654435761 and $FFFFFFFF);
end;

function HashOf(O: TPickleObject): LongWord;
var
  N: Integer;
  V: Int64;
begin
  case O.FKind of
    poBool, poInt, poFloat:
      begin
        { equal numbers of two kinds need the same hash }
        if O.FKind = poFloat then
        begin
          if Abs(O.FFloat) >= 9.0e15 then
            Exit(11);
          if not (Abs(O.FFloat) < 9.0e15) or (Frac(O.FFloat) <> 0) then
            Exit(13);
          V := Trunc(O.FFloat);
        end
        else if not BigNum.BigTryToInt64(WholeOf(O), V) or
          (V >= 9000000000000000) or (V <= -9000000000000000) then
          Exit(11);
        Result := LongWord((V xor (V shr 29)) * 2654435761 and $FFFFFFFF);
      end;
    poStr, poBytes:
      Result := TextHash(O.FText);
    poTuple:
      begin
        Result := 3430008;
        for N := 0 to O.FCount - 1 do
          Result := LongWord((UInt64(Result) * 1000003 +
            HashOf(O.FItems[N])) and $FFFFFFFF);
      end;
    poFrozenSet:
      begin
        { the order must not count }
        Result := 1927868237;
        for N := 0 to O.FCount - 1 do
          Result := Result xor HashOf(O.FItems[N]);
      end;
    poValue:
      Result := Ord(O.FValue.Kind) * 31 + LongWord(O.FValue.DTDay);
    poList, poDict, poSet, poByteArray:
      raise EPickleTypeError.Create('unhashable type: ''' +
        O.TypeName + '''');
  else
    Result := PointerHash(O);
  end;
end;

{$pop}

{ ---- TPickleObject ---- }

function TPickleObject.HasKeys: Boolean;
begin
  Result := (FKind in [poDict, poSet, poFrozenSet]) or FDictItems;
end;

function TPickleObject.TypeName: string;
var
  At: Integer;
begin
  Result := KindNames[FKind];
  if FKind = poValue then
    Result := Pickle.PickleTypeName(FValue)
  else if (FKind = poInstance) and (FCls <> nil) then
  begin
    Result := FCls.FText;
    { only the last name }
    repeat
      At := Pos('.', Result);
      System.Delete(Result, 1, At);
    until At = 0;
  end;
end;

procedure WrongKind(O: TPickleObject; const Wanted: string);
begin
  raise EPickleTypeError.Create('expected ' + Wanted + ', got ''' +
    O.TypeName + '''');
end;

function TPickleObject.AsBool: Boolean;
begin
  case FKind of
    poNone: Result := False;
    poBool, poInt: Result := not BigNum.BigIsZero(FNumber);
    poFloat: Result := FFloat <> 0;
    poStr, poBytes, poByteArray: Result := FText <> '';
    poList, poTuple, poDict, poSet, poFrozenSet: Result := FCount > 0;
  else
    Result := True;
  end;
end;

function TPickleObject.AsBig: TBigNum;
begin
  if not (FKind in [poBool, poInt]) then
    WrongKind(Self, 'int');
  Result := FNumber;
end;

function TPickleObject.AsInt: Int64;
begin
  if not BigNum.BigTryToInt64(AsBig, Result) then
    raise PickleCodec.EPickleOverflowError.Create(
      'int too large to convert');
end;

function TPickleObject.AsFloat: Double;
begin
  if FKind = poFloat then
    Result := FFloat
  else
    Result := BigNum.BigToDouble(AsBig);
end;

function TPickleObject.AsStr: string;
begin
  if not (FKind in [poStr, poBytes, poByteArray, poBuffer]) then
    WrongKind(Self, 'str');
  Result := FText;
end;

function TPickleObject.AsBytes: TByteArray;
begin
  if not (FKind in [poBytes, poByteArray, poBuffer]) then
    WrongKind(Self, 'bytes');
  Result := PickleCodec.TextBytes(FText);
end;

procedure TPickleObject.Grow(AItem: TPickleObject);
begin
  if FCount = Length(FItems) then
    SetLength(FItems, FCount + FCount div 2 + 4);
  FItems[FCount] := AItem;
  Inc(FCount);
end;

procedure TPickleObject.Rehash(Size: Integer);
var
  N, At: Integer;
begin
  FSlots := nil;
  if Size = 0 then
    Exit;
  SetLength(FSlots, Size);
  for N := 0 to FCount - 1 do
  begin
    At := HashOf(FItems[N]) and LongWord(Size - 1);
    { all keys are different, so only look for a free place }
    while FSlots[At] <> 0 do
      At := (At + 1) and (Size - 1);
    FSlots[At] := N + 1;
  end;
end;

{ the place of a key, or -1 and the slot where it would go }
function TPickleObject.Find(AKey: TPickleObject; out Slot: Integer): Integer;
var
  Mask: Integer;
begin
  Result := -1;
  if Length(FSlots) = 0 then
    Rehash(8);
  Mask := High(FSlots);
  Slot := HashOf(AKey) and LongWord(Mask);
  while FSlots[Slot] <> 0 do
  begin
    if PickleSame(FItems[FSlots[Slot] - 1], AKey) then
      Exit(FSlots[Slot] - 1);
    Slot := (Slot + 1) and Mask;
  end;
end;

procedure TPickleObject.Append(const A: TPickleArg);
begin
  if FKind = poInstance then
  begin
    if FDictItems then
      WrongKind(Self, 'list');
    FListItems := True;
  end
  else if FKind <> poList then
    WrongKind(Self, 'list');
  Grow(FGraph.Arg(A));
end;

procedure PutPair(D, AKey, AValue: TPickleObject);
var
  At, Slot: Integer;
begin
  At := D.Find(AKey, Slot);
  if At >= 0 then
  begin
    { the old key stays }
    D.FValues[At] := AValue;
    Exit;
  end;
  D.Grow(AKey);
  if Length(D.FValues) < Length(D.FItems) then
    SetLength(D.FValues, Length(D.FItems));
  D.FValues[D.FCount - 1] := AValue;
  D.FSlots[Slot] := D.FCount;
  if D.FCount * 3 > Length(D.FSlots) * 2 then
    D.Rehash(Length(D.FSlots) * 4);
end;

function AddItem(S, AItem: TPickleObject): Boolean;
var
  Slot: Integer;
begin
  Result := S.Find(AItem, Slot) < 0;
  if not Result then
    Exit;
  S.Grow(AItem);
  S.FSlots[Slot] := S.FCount;
  if S.FCount * 3 > Length(S.FSlots) * 2 then
    S.Rehash(Length(S.FSlots) * 4);
end;

procedure TPickleObject.Put(const AKey, AValue: TPickleArg);
begin
  if (FKind = poInstance) and not FListItems then
    FDictItems := True
  else if FKind <> poDict then
    WrongKind(Self, 'dict');
  PutPair(Self, FGraph.Arg(AKey), FGraph.Arg(AValue));
end;

function TPickleObject.Lookup(const AKey: TPickleArg): TPickleObject;
var
  At, Slot: Integer;
begin
  Result := nil;
  if not ((FKind = poDict) or FDictItems) then
    Exit;
  At := Find(FGraph.Arg(AKey), Slot);
  if At >= 0 then
    Result := FValues[At];
end;

function TPickleObject.Remove(const AKey: TPickleArg): Boolean;
var
  At, Slot, N: Integer;
begin
  if not HasKeys then
    WrongKind(Self, 'dict or set');
  At := Find(FGraph.Arg(AKey), Slot);
  Result := At >= 0;
  if not Result then
    Exit;
  for N := At to FCount - 2 do
  begin
    FItems[N] := FItems[N + 1];
    if FValues <> nil then
      FValues[N] := FValues[N + 1];
  end;
  Dec(FCount);
  Rehash(Length(FSlots));
end;

function TPickleObject.Add(const A: TPickleArg): Boolean;
begin
  if FKind <> poSet then
    WrongKind(Self, 'set');
  Result := AddItem(Self, FGraph.Arg(A));
end;

function TPickleObject.Contains(const A: TPickleArg): Boolean;
var
  O: TPickleObject;
  N, Slot: Integer;
begin
  O := FGraph.Arg(A);
  if HasKeys then
    Exit(Find(O, Slot) >= 0);
  Result := False;
  for N := 0 to FCount - 1 do
    if PickleSame(FItems[N], O) then
      Exit(True);
end;

procedure CheckIndex(O: TPickleObject; Index: Integer);
begin
  if (Index < 0) or (Index >= O.FCount) then
    raise PickleCodec.EPickleIndexError.Create(O.TypeName +
      ' index out of range');
end;

function TPickleObject.GetItem(Index: Integer): TPickleObject;
begin
  CheckIndex(Self, Index);
  Result := FItems[Index];
end;

procedure TPickleObject.SetItem(Index: Integer; AValue: TPickleObject);
begin
  if (FKind <> poList) and not FListItems then
    WrongKind(Self, 'list');
  CheckIndex(Self, Index);
  FItems[Index] := AValue;
end;

function TPickleObject.GetKey(Index: Integer): TPickleObject;
begin
  if not HasKeys then
    WrongKind(Self, 'dict');
  Result := GetItem(Index);
end;

function TPickleObject.GetMapped(Index: Integer): TPickleObject;
begin
  if not ((FKind = poDict) or FDictItems) then
    WrongKind(Self, 'dict');
  CheckIndex(Self, Index);
  Result := FValues[Index];
end;

function TPickleObject.GetAttr(const AName: string): TPickleObject;
begin
  if FKind = poDict then
    Exit(Lookup(AName));
  Result := nil;
  if FAttrs <> nil then
    Result := FAttrs.Lookup(AName);
  if (Result = nil) and (FSlotAttrs <> nil) then
    Result := FSlotAttrs.Lookup(AName);
end;

procedure TPickleObject.SetAttr(const AName: string; AValue: TPickleObject);
var
  Slot: Integer;
begin
  if FKind = poDict then
  begin
    PutPair(Self, FGraph.Intern(AName), AValue);
    Exit;
  end;
  if FKind <> poInstance then
    WrongKind(Self, 'an object of a class');
  if (FSlotAttrs <> nil) and
    (FSlotAttrs.Find(FGraph.Intern(AName), Slot) >= 0) then
  begin
    PutPair(FSlotAttrs, FGraph.Intern(AName), AValue);
    Exit;
  end;
  if FAttrs = nil then
    FAttrs := FGraph.Dict;
  PutPair(FAttrs, FGraph.Intern(AName), AValue);
end;

function ValueOf(O: TPickleObject; Depth: Integer): Pickle.TPickleValue;
var
  N: Integer;
  Item, Other: Pickle.TPickleValue;
begin
  if Depth > 900 then
    raise EPickleTypeError.Create(
      'an object that holds itself is no value');
  case O.FKind of
    poNone: Result := Pickle.PickleNone;
    poBool: Result := Pickle.PickleBool(O.AsBool);
    poInt: Result := Pickle.PickleBigInt(O.FNumber);
    poFloat: Result := Pickle.PickleFloat(O.FFloat);
    poStr: Result := Pickle.PickleStr(O.FText);
    poBytes: Result := Pickle.PickleBytes(O.AsBytes);
    poByteArray: Result := Pickle.PickleByteArray(O.AsBytes);
    poGlobal: Result := Pickle.PickleGlobal(O.FModule, O.FText);
    poValue: Result := O.FValue;
    poList, poTuple, poSet, poFrozenSet:
      begin
        case O.FKind of
          poList: Result := Pickle.PickleList;
          poTuple: Result := Pickle.PickleTuple;
          poSet: Result := Pickle.PickleSet;
        else
          Result := Pickle.PickleFrozenSet;
        end;
        SetLength(Result.Items, O.FCount);
        for N := 0 to O.FCount - 1 do
        begin
          Item := ValueOf(O.FItems[N], Depth + 1);
          Result.Items[N] := Item;
        end;
      end;
    poDict:
      begin
        Result := Pickle.PickleDict;
        SetLength(Result.Keys, O.FCount);
        SetLength(Result.DictValues, O.FCount);
        for N := 0 to O.FCount - 1 do
        begin
          Item := ValueOf(O.FItems[N], Depth + 1);
          Other := ValueOf(O.FValues[N], Depth + 1);
          Result.Keys[N] := Item;
          Result.DictValues[N] := Other;
        end;
      end;
  else
    begin
      Result := Pickle.PickleNone;
      raise EPickleTypeError.Create('a ''' + O.TypeName +
        ''' object is no value of the unit Pickle');
    end;
  end;
end;

function TPickleObject.ToValue: Pickle.TPickleValue;
begin
  Result := ValueOf(Self, 0);
end;

{ Types written in C make their name anew for each question; the names of
  Python classes and functions are interned. This matters only to a program
  that pickles an equal str as well. }
function MadeInC(const AModule, AName: string): Boolean;
begin
  Result := (AModule = 'builtins') or (AModule = 'datetime') or
    (AModule = 'itertools') or (AModule = '_codecs') or
    ((AModule = 'array') and (AName = 'array')) or
    ((AModule = 'collections') and ((AName = 'OrderedDict') or
    (AName = 'deque') or (AName = 'defaultdict')));
end;

{ ---- TPickleGraph ---- }

constructor TPickleGraph.Create;
begin
  inherited Create;
  FObjects := TFPList.Create;
  FWrapped := TStringList.Create;
  FWrapped.Sorted := True;
  FNone := Make(poNone);
  FTrue := Make(poBool);
  FTrue.FNumber := BigNum.BigFromInt64(1);
  FFalse := Make(poBool);
  { as in Python, there is only one of each of these }
  FEmptyStr := Make(poStr);
  FEmptyBytes := Make(poBytes);
  FEmptyTuple := Make(poTuple);
  FTexts := Make(poDict);
  FGlobals := Make(poDict);
  FByValue := Make(poDict);
  FZones := Make(poDict);
end;

destructor TPickleGraph.Destroy;
var
  N: Integer;
begin
  if FObjects <> nil then
    for N := 0 to FObjects.Count - 1 do
      TObject(FObjects[N]).Free;
  FObjects.Free;
  FWrapped.Free;
  inherited Destroy;
end;

function TPickleGraph.Make(AKind: TPickleKind): TPickleObject;
begin
  Result := TPickleObject.Create;
  Result.FGraph := Self;
  Result.FKind := AKind;
  FObjects.Add(Result);
end;

function TPickleGraph.MakeText(AKind: TPickleKind; const S: string):
  TPickleObject;
begin
  Result := Make(AKind);
  Result.FText := S;
end;

function TPickleGraph.None: TPickleObject;
begin
  Result := FNone;
end;

function TPickleGraph.Bool(V: Boolean): TPickleObject;
begin
  if V then
    Result := FTrue
  else
    Result := FFalse;
end;

function TPickleGraph.Int(V: Int64): TPickleObject;
begin
  Result := Make(poInt);
  Result.FNumber := BigNum.BigFromInt64(V);
end;

function TPickleGraph.BigInt(const V: TBigNum): TPickleObject;
begin
  Result := Make(poInt);
  Result.FNumber := V;
end;

function TPickleGraph.Float(V: Double): TPickleObject;
begin
  Result := Make(poFloat);
  Result.FFloat := V;
end;

{ the code of the only character, if it is a Latin-1 one, or else -1 }
function LatinChar(const S: string): Integer;
begin
  Result := -1;
  if (Length(S) = 1) and (S[1] < #$80) then
    Result := Ord(S[1])
  else if (Length(S) = 2) and (S[1] in [#$C2, #$C3]) then
    Result := ((Ord(S[1]) and 3) shl 6) or (Ord(S[2]) and $3F);
end;

function TPickleGraph.Str(const S: string): TPickleObject;
var
  Code: Integer;
begin
  if S = '' then
    Exit(FEmptyStr);
  Code := LatinChar(S);
  { Python has one object for each of these }
  if Code >= 0 then
  begin
    if FLatin[Code] = nil then
      FLatin[Code] := MakeText(poStr, S);
    Exit(FLatin[Code]);
  end;
  Result := MakeText(poStr, S);
end;

function TPickleGraph.Intern(const S: string): TPickleObject;
var
  At, Slot: Integer;
begin
  Result := Str(S);
  if (S = '') or (LatinChar(S) >= 0) then
    Exit;
  At := FTexts.Find(Result, Slot);
  if At >= 0 then
    Result := FTexts.FValues[At]
  else
    PutPair(FTexts, Result, Result);
end;

function TPickleGraph.Bytes(const S: string): TPickleObject;
begin
  if S = '' then
    Exit(FEmptyBytes);
  if Length(S) = 1 then
  begin
    if FByte[Ord(S[1])] = nil then
      FByte[Ord(S[1])] := MakeText(poBytes, S);
    Exit(FByte[Ord(S[1])]);
  end;
  Result := MakeText(poBytes, S);
end;

function TPickleGraph.Bytes(const Data: TByteArray): TPickleObject;
begin
  Result := Bytes(PickleCodec.BytesToText(Data));
end;

function TPickleGraph.ByteArray(const S: string): TPickleObject;
begin
  Result := MakeText(poByteArray, S);
end;

function TPickleGraph.ByteArray(const Data: TByteArray): TPickleObject;
begin
  Result := MakeText(poByteArray, PickleCodec.BytesToText(Data));
end;

function TPickleGraph.List: TPickleObject;
begin
  Result := Make(poList);
end;

function TPickleGraph.List(const AItems: array of TPickleArg):
  TPickleObject;
var
  N: Integer;
begin
  Result := Make(poList);
  for N := 0 to High(AItems) do
    Result.Grow(Arg(AItems[N]));
end;

function TPickleGraph.Tuple(const AItems: array of TPickleArg):
  TPickleObject;
var
  N: Integer;
begin
  if Length(AItems) = 0 then
    Exit(FEmptyTuple);
  Result := Make(poTuple);
  for N := 0 to High(AItems) do
    Result.Grow(Arg(AItems[N]));
end;

function TupleOf(G: TPickleGraph; const AItems: TPickleObjectArray;
  From: Integer = 0): TPickleObject;
begin
  if Length(AItems) <= From then
    Exit(G.FEmptyTuple);
  Result := G.Make(poTuple);
  Result.FItems := Copy(AItems, From, Length(AItems) - From);
  Result.FCount := Length(Result.FItems);
end;

function TPickleGraph.Dict: TPickleObject;
begin
  Result := Make(poDict);
end;

function TPickleGraph.Dict(const Pairs: array of TPickleArg): TPickleObject;
var
  N: Integer;
begin
  if Odd(Length(Pairs)) then
    raise EPickleTypeError.Create('a key without a value');
  Result := Make(poDict);
  for N := 0 to Length(Pairs) div 2 - 1 do
    PutPair(Result, Arg(Pairs[N * 2]), Arg(Pairs[N * 2 + 1]));
end;

function TPickleGraph.NewSet: TPickleObject;
begin
  Result := Make(poSet);
end;

function TPickleGraph.NewSet(const AItems: array of TPickleArg):
  TPickleObject;
var
  N: Integer;
begin
  Result := Make(poSet);
  for N := 0 to High(AItems) do
    AddItem(Result, Arg(AItems[N]));
end;

function TPickleGraph.FrozenSet(const AItems: array of TPickleArg):
  TPickleObject;
begin
  Result := NewSet(AItems);
  Result.FKind := poFrozenSet;
end;

function TPickleGraph.Global(const AModule, AName: string): TPickleObject;
var
  Key: TPickleObject;
  At, Slot: Integer;
begin
  Key := MakeText(poStr, FullName(AModule, AName));
  At := FGlobals.Find(Key, Slot);
  if At >= 0 then
  begin
    { the key was the last object made }
    FObjects.Delete(FObjects.Count - 1);
    Key.Free;
    Exit(FGlobals.FValues[At]);
  end;
  Result := MakeText(poGlobal, AName);
  Result.FModule := AModule;
  { a program that has the class has interned its names }
  Intern(AModule);
  if not MadeInC(AModule, AName) then
    Intern(AName);
  PutPair(FGlobals, Key, Result);
end;

function MakeInstance(G: TPickleGraph; ACls, AArgs: TPickleObject;
  AHow: TPickleHow): TPickleObject;
begin
  Result := G.Make(poInstance);
  Result.FCls := ACls;
  Result.FArgs := AArgs;
  Result.FHow := AHow;
end;

function TPickleGraph.Instance(const AModule, AName: string;
  const AArgs: array of TPickleArg): TPickleObject;
var
  Info: TPickleClassInfo;
begin
  Result := MakeInstance(Self, Global(AModule, AName), Tuple(AArgs), phNew);
  Info := FindPickleClass(AModule, AName);
  if Info = nil then
    Exit;
  Result.FListItems := Info.Base = poList;
  Result.FDictItems := Info.Base = poDict;
end;

function TPickleGraph.Instance(const AModule, AName: string): TPickleObject;
begin
  Result := Instance(AModule, AName, []);
end;

{ for enums: the object that an equal call gave before }
function Shared(G: TPickleGraph; O: TPickleObject): TPickleObject;
var
  Info: TPickleClassInfo;
  Key: TPickleObject;
  At, Slot: Integer;
begin
  Result := O;
  if O.FCls.FKind <> poGlobal then
    Exit;
  Info := FindPickleClass(O.FCls.FModule, O.FCls.FText);
  if (Info = nil) or not Info.ByValue then
    Exit;
  Key := TupleOf(G, [O.FCls, O.FArgs]);
  At := G.FByValue.Find(Key, Slot);
  if At >= 0 then
    Result := G.FByValue.FValues[At]
  else
    PutPair(G.FByValue, Key, O);
end;

function TPickleGraph.CallOf(const AModule, AName: string;
  const AArgs: array of TPickleArg): TPickleObject;
begin
  Result := Shared(Self, MakeInstance(Self, Global(AModule, AName),
    Tuple(AArgs), phCall));
end;

function TPickleGraph.Buffer(const Data: TByteArray; AReadOnly: Boolean):
  TPickleObject;
begin
  Result := MakeText(poBuffer, PickleCodec.BytesToText(Data));
  Result.FReadOnly := AReadOnly;
end;

{ a date, time, datetime, timedelta or zone }
function MakeValue(G: TPickleGraph; const V: Pickle.TPickleValue):
  TPickleObject;
var
  Key: TPickleObject;
  Name: string;
  At, Slot: Integer;
begin
  Name := '';
  { timezone.utc and the zones of the cache are there only once }
  if V.Kind = pkTZOffset then
    case V.DTZoneKind of
      pzOffset:
        if V.DTOffsetMicros = 0 then
          Name := 'utc';
      pzZoneInfo:
        Name := 'key ' + V.DTZoneName;
    end;
  if Name <> '' then
  begin
    Key := G.MakeText(poStr, Name);
    At := G.FZones.Find(Key, Slot);
    if At >= 0 then
      Exit(G.FZones.FValues[At]);
    Result := G.Make(poValue);
    PutPair(G.FZones, Key, Result);
  end
  else
    Result := G.Make(poValue);
  Result.FValue := V;
  if (V.Kind in [pkDateTime, pkTime]) and V.DTHasTZ then
    Result.FZone := MakeValue(G, Pickle.PickleZoneOf(V));
end;

function TPickleGraph.FromValue(const V: Pickle.TPickleValue):
  TPickleObject;
var
  N: Integer;
begin
  case V.Kind of
    pkNone: Result := None;
    pkBool: Result := Bool(V.BoolValue);
    pkInt: Result := BigInt(V.IntValue);
    pkFloat: Result := Float(V.FloatValue);
    { equal texts are one object, as the unit Pickle has it }
    pkStr: Result := Intern(V.StringValue);
    pkBytes: Result := Bytes(V.DataValue);
    pkByteArray: Result := ByteArray(V.DataValue);
    pkGlobal: Result := Global(V.GlobalModule, V.GlobalName);
    pkList, pkTuple, pkSet, pkFrozenSet:
      begin
        if (V.Kind = pkTuple) and (Length(V.Items) = 0) then
          Exit(FEmptyTuple);
        Result := Make(poList);
        if V.Kind in [pkSet, pkFrozenSet] then
          Result.FKind := poSet;
        for N := 0 to High(V.Items) do
          if Result.FKind = poSet then
            AddItem(Result, FromValue(V.Items[N]))
          else
            Result.Grow(FromValue(V.Items[N]));
        if V.Kind = pkTuple then
          Result.FKind := poTuple
        else if V.Kind = pkFrozenSet then
          Result.FKind := poFrozenSet;
      end;
    pkDict:
      begin
        Result := Make(poDict);
        for N := 0 to High(V.Keys) do
          PutPair(Result, FromValue(V.Keys[N]), FromValue(V.DictValues[N]));
      end;
    pkDateTime, pkDate, pkTime, pkTimedelta, pkTZOffset:
      Result := MakeValue(Self, V);
  else
    begin
      Result := nil;
      raise EPicklingError.Create('unsupported pickle value kind');
    end;
  end;
end;

function TPickleGraph.Arg(const A: TPickleArg): TPickleObject;
begin
  case A.Kind of
    paBool: Result := Bool(A.I <> 0);
    paInt: Result := Int(A.I);
    paFloat: Result := Float(A.F);
    { as literals in a Python program, equal texts are one object }
    paStr: Result := Intern(A.S);
  else
    begin
      Result := A.Obj;
      if Result = nil then
        Result := FNone;
    end;
  end;
end;

{ ---- Pascal objects ---- }

function PointerText(P: Pointer): string;
begin
  Result := IntToHex(PtrUInt(P), SizeOf(Pointer) * 2);
end;

function TPickleGraph.FindWrapped(AObj: TObject): TPickleObject;
var
  At: Integer;
begin
  Result := nil;
  if FWrapped.Find(PointerText(AObj), At) then
    Result := TPickleObject(FWrapped.Objects[At]);
end;

procedure TPickleGraph.KeepWrapped(AObj: TObject; O: TPickleObject);
begin
  O.FObj := AObj;
  FWrapped.AddObject(PointerText(AObj), O);
end;

function InfoOfPascal(AClass: TClass): TPickleClassInfo;
var
  N: Integer;
begin
  Result := nil;
  for N := 0 to ClassInfos.Count - 1 do
    if TPickleClassInfo(ClassInfos.Objects[N]).PascalClass = AClass then
      Exit(TPickleClassInfo(ClassInfos.Objects[N]));
end;

function TPickleGraph.Wrap(AObj: TObject): TPickleObject;
var
  Info: TPickleClassInfo;
begin
  if AObj = nil then
    Exit(FNone);
  if AObj is TPickleObject then
    Exit(TPickleObject(AObj));
  Result := FindWrapped(AObj);
  if Result <> nil then
    Exit;
  Info := InfoOfPascal(AObj.ClassType);
  if Info = nil then
    raise EPicklingError.Create('the class ' + AObj.ClassName +
      ' is not registered: see RegisterPickleClass');
  Result := Instance(Info.ModuleName, Info.Name);
  KeepWrapped(AObj, Result);
end;

procedure GetPublished(AObj: TObject; State: TPickleObject);
var
  List: PPropList;
  N, Number: Integer;
  Info: PPropInfo;
  G: TPickleGraph;
  V: TPickleObject;
begin
  G := State.Graph;
  List := nil;
  Number := TypInfo.GetPropList(AObj, List);
  try
    for N := 0 to Number - 1 do
    begin
      Info := List^[N];
      case Info^.PropType^.Kind of
        tkInteger, tkInt64, tkQWord, tkEnumeration, tkSet:
          V := G.Int(TypInfo.GetOrdProp(AObj, Info));
        tkBool:
          V := G.Bool(TypInfo.GetOrdProp(AObj, Info) <> 0);
        tkFloat:
          V := G.Float(TypInfo.GetFloatProp(AObj, Info));
        tkSString, tkLString, tkAString, tkWString, tkUString:
          V := G.Str(TypInfo.GetStrProp(AObj, Info));
        tkChar:
          V := G.Str(Chr(TypInfo.GetOrdProp(AObj, Info)));
        tkClass:
          V := G.Wrap(TypInfo.GetObjectProp(AObj, Info));
      else
        { events and the like are not stored }
        Continue;
      end;
      State.Attr[Info^.Name] := V;
    end;
  finally
    FreeMem(List);
  end;
end;

procedure SetPublished(AObj: TObject; State: TPickleObject);
var
  N: Integer;
  Info: PPropInfo;
  V: TPickleObject;
begin
  if State.Kind <> poDict then
    raise EUnpicklingError.Create('state is not a dictionary');
  for N := 0 to State.Count - 1 do
  begin
    Info := TypInfo.GetPropInfo(AObj, State.Keys[N].AsStr);
    V := State.Values[N];
    { an attribute that the Pascal class doesn't have }
    if (Info = nil) or (Info^.SetProc = nil) then
      Continue;
    case Info^.PropType^.Kind of
      tkInteger, tkInt64, tkQWord, tkEnumeration, tkSet, tkBool:
        if V.Kind in [poInt, poBool] then
          TypInfo.SetOrdProp(AObj, Info, V.AsInt);
      tkFloat:
        if V.Kind in [poInt, poBool, poFloat] then
          TypInfo.SetFloatProp(AObj, Info, V.AsFloat);
      tkSString, tkLString, tkAString, tkWString, tkUString:
        if V.Kind = poStr then
          TypInfo.SetStrProp(AObj, Info, V.AsStr);
      tkChar:
        if (V.Kind = poStr) and (Length(V.AsStr) = 1) then
          TypInfo.SetOrdProp(AObj, Info, Ord(V.AsStr[1]));
      tkClass:
        if (V.Kind = poNone) or (V.Obj <> nil) then
          TypInfo.SetObjectProp(AObj, Info, V.Obj);
    end;
  end;
end;

{ ---- what is known about classes ---- }

function FindPickleClass(const AModule, AName: string): TPickleClassInfo;
var
  At: Integer;
begin
  Result := nil;
  if ClassInfos.Find(FullName(AModule, AName), At) then
    Result := TPickleClassInfo(ClassInfos.Objects[At]);
end;

function PickleClass(const AModule, AName: string): TPickleClassInfo;
begin
  Result := FindPickleClass(AModule, AName);
  if Result <> nil then
    Exit;
  Result := TPickleClassInfo.Create;
  Result.FModule := AModule;
  Result.FName := AName;
  Result.Base := poInstance;
  ClassInfos.AddObject(FullName(AModule, AName), Result);
end;

function RegisterPickleClass(AClass: TClass; const AModule, AName: string;
  AMake: TPickleMake; AGet, ASet: TPickleState): TPickleClassInfo;
begin
  Result := PickleClass(AModule, AName);
  Result.PascalClass := AClass;
  Result.OnMake := AMake;
  Result.OnGetState := AGet;
  Result.OnSetState := ASet;
end;

procedure PutPointer(List: TStringList; const Key: string; P: Pointer);
var
  At: Integer;
begin
  if List.Find(Key, At) then
    List.Delete(At);
  if P <> nil then
    List.AddObject(Key, TObject(P));
end;

function FindPointer(List: TStringList; const Key: string): Pointer;
var
  At: Integer;
begin
  Result := nil;
  if List.Find(Key, At) then
    Result := Pointer(List.Objects[At]);
end;

procedure RegisterPickleFunction(const AModule, AName: string;
  Func: TPickleFunction);
begin
  PutPointer(Functions, FullName(AModule, AName), Pointer(Func));
end;

procedure RegisterClassReducer(const AModule, AName: string;
  Func: TPickleReducer);
begin
  PutPointer(Reducers, FullName(AModule, AName), Pointer(Func));
end;

function NoReduce: TPickleReduce;
begin
  Result.Name := '';
  Result.Func := nil;
  Result.Args := nil;
  Result.State := nil;
  Result.ListItems := nil;
  Result.DictItems := nil;
  Result.Setter := nil;
end;

{ ---- TPickleMemo ---- }

function TPickleMemo.Place(O: TPickleObject): Integer;
begin
  Result := PointerHash(O) and LongWord(High(FKeys));
  while (FKeys[Result] <> nil) and (FKeys[Result] <> O) do
    Result := (Result + 1) and High(FKeys);
end;

procedure TPickleMemo.Clear;
begin
  FKeys := nil;
  FNumbers := nil;
  FCount := 0;
end;

procedure TPickleMemo.Put(O: TPickleObject; Number: Int64);
var
  OldKeys: array of TPickleObject;
  OldNumbers: array of Int64;
  N, At: Integer;
begin
  if FCount * 3 >= Length(FKeys) * 2 then
  begin
    OldKeys := FKeys;
    OldNumbers := FNumbers;
    FKeys := nil;
    FNumbers := nil;
    { a power of two, as Place wants it }
    N := 64;
    if Length(OldKeys) > 0 then
      N := Length(OldKeys) * 2;
    SetLength(FKeys, N);
    SetLength(FNumbers, N);
    for N := 0 to High(OldKeys) do
      if OldKeys[N] <> nil then
      begin
        At := Place(OldKeys[N]);
        FKeys[At] := OldKeys[N];
        FNumbers[At] := OldNumbers[N];
      end;
  end;
  At := Place(O);
  if FKeys[At] = nil then
    Inc(FCount);
  FKeys[At] := O;
  FNumbers[At] := Number;
end;

function TPickleMemo.Find(O: TPickleObject; out Number: Int64): Boolean;
var
  At: Integer;
begin
  Number := 0;
  if FCount = 0 then
    Exit(False);
  At := Place(O);
  Result := FKeys[At] <> nil;
  if Result then
    Number := FNumbers[At];
end;

{$I picklewriter.inc}
{$I picklereader.inc}

{ ---- the functions of the module ---- }

function TPickleGraph.Dumps(O: TPickleObject; Protocol: Integer;
  FixImports: Boolean): TByteArray;
var
  P: TPickler;
  S: TMemoryStream;
begin
  Result := nil;
  S := TMemoryStream.Create;
  try
    P := TPickler.Create(Self, S, Protocol, FixImports);
    try
      P.Dump(O);
    finally
      P.Free;
    end;
    SetLength(Result, S.Size);
    if S.Size > 0 then
      Move(S.Memory^, Result[0], S.Size);
  finally
    S.Free;
  end;
end;

function TPickleGraph.Loads(const Data: TByteArray): TPickleObject;
var
  U: TUnpickler;
  S: TMemoryStream;
begin
  S := TMemoryStream.Create;
  try
    if Length(Data) > 0 then
      S.WriteBuffer(Data[0], Length(Data));
    S.Position := 0;
    U := TUnpickler.Create(Self, S);
    try
      Result := U.Load;
    finally
      U.Free;
    end;
  finally
    S.Free;
  end;
end;

procedure TPickleGraph.DumpToFile(O: TPickleObject; const FileName: string;
  Protocol: Integer);
var
  F: TFileStream;
  P: TPickler;
begin
  F := TFileStream.Create(FileName, fmCreate);
  try
    P := TPickler.Create(Self, F, Protocol);
    try
      P.Dump(O);
    finally
      P.Free;
    end;
  finally
    F.Free;
  end;
end;

function TPickleGraph.LoadFromFile(const FileName: string): TPickleObject;
var
  F: TFileStream;
  U: TUnpickler;
begin
  F := TFileStream.Create(FileName, fmOpenRead or fmShareDenyNone);
  try
    U := TUnpickler.Create(Self, F);
    try
      Result := U.Load;
    finally
      U.Free;
    end;
  finally
    F.Free;
  end;
end;

procedure FreeInfos;
var
  N: Integer;
begin
  for N := 0 to ClassInfos.Count - 1 do
    ClassInfos.Objects[N].Free;
  ClassInfos.Free;
  Functions.Free;
  Reducers.Free;
end;

initialization
  ClassInfos := NewTable;
  Functions := NewTable;
  Reducers := NewTable;

finalization
  FreeInfos;
end.
