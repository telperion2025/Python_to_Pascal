unit CollectionsX;

{ CollectionsX - Free Pascal port of Python's collections container types.

  Translated from CPython Lib/collections/__init__.py (3.12 branch,
  SHA 40533a4) and Modules/_collectionsmodule.c (v3.12.13): deque, Counter, defaultdict, ChainMap and the
  OrderedDict operations HashMap already provides, per the
  Python_to_Pascal doctrine. See NOTICE.md for attribution and the
  change summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  Counter, defaultdict, OrderedDict, ChainMap, UserDict and UserList for
  keys and values of any type are in the unit PyDicts; the records here
  hold Doubles and strings.

  v0.2 scope / adaptations:
    - deque comes in two forms. TPyDeque<T> (2026-12-23) holds elements
      of any type: Modules/_collectionsmodule.c translated as a class
      over a ring buffer in place of its linked blocks, so that both
      ends are O(1) and indexing is too. It has every method and
      operator but pickling and __class_getitem__, raises the exceptions
      of PyErrors, and compares and prints elements with functions the
      caller may set (Python: their ==, < and repr). The caller frees it.
      The record TDeque of v0.1 holds Doubles in a normalised array
      (AppendLeft/PopLeft are O(n) shifts).
    - Counter comes in Double-key (CounterD) and string-key
      (CounterS) forms over HashMap; counts are stored as Doubles in
      the map (exact to 2^53). Full operation set in both forms:
      update/subtract (iterable and mapping), total, most_common,
      elements, binary +,-,|,|& operators (CounterAddOp etc. drop
      non-positive counts), unary +/-, inplace variants (keep-positive
      semantics), comparisons with missing-counts-as-zero,
      fromkeys (raises the CPython NotImplementedError message), repr.
    - missing Counter counts read as 0, as in CPython.
    - namedtuple is a dynamic record analogue (typename + field
      names + tagged Double/String values) rather than a generated
      tuple subclass; validation, construction (_make/__new__/by
      name), _fields/_field_defaults/_replace/_asdict, indexing,
      count/index and repr messages transliterate namedtuple() in
      Lib/collections/__init__.py. Values can also be None, bool, int,
      float, tuples, lists and other namedtuples (2026-12-28);
      NamedTupleLess is their order.
    - UserDict(string keys -> Double values), UserList(Double) and
      UserString transliterate the mapping/
      sequence wrappers including MutableMapping/MutableSequence
      mixin operations (pop/setdefault/popitem/update/copy/...).
    - defaultdict and ChainMap exist in Double-key form (v0.1) and
      string-key form (v0.2; ChainMap parents/new_child/len/keys/
      pop/popitem/delete/clear/fromkeys/repr included).
    - Numeric reprs (Counter/UserDict/UserList/namedtuple values,
      index-error messages) print integral Doubles as ints -
      documented adaptation matching CPython outputs for int
      inputs; non-integral values use Json.PythonFloatRepr.
    - UserString has the methods of str through the unit PyStr, so
      that indices and lengths count characters. format and
      format_map are UserStringFormat, over the Formatter of StringX;
      %-formatting delegates to FormatX.
    - Errors map to ECollectionsError with CPython 3.12 messages
      (TPyDeque: to the exceptions of PyErrors).

  Layers: portable core, but for TPyDeque, which uses generics (FPC only).
  Down-port seams:
    - open-array parameters -> pointer+count parameters
    - default parameter values -> explicit overloads
    - dynamic arrays -> caller buffers + count
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, TypInfo, HashMap, PyTypes, FormatX, PyErrors, IterUtils, Json,
  PyStr;

type
  ECollectionsError = class(EArgumentException);
  TStringArray = PyTypes.TStringArray;
  TInt64Array = PyTypes.TInt64Array;

{ ---- deque ---- }

type
  TDeque = record
    Items: TDoubleArray;
    MaxLen: Integer; { 0 = unbounded }
  end;

function NewDeque(MaxLen: Integer = 0): TDeque;
function DequeLength(const D: TDeque): Integer;
procedure DequeAppend(var D: TDeque; V: Double);
procedure DequeAppendLeft(var D: TDeque; V: Double);
function DequePop(var D: TDeque): Double;
function DequePopLeft(var D: TDeque): Double;
procedure DequeExtend(var D: TDeque; const A: array of Double);
procedure DequeExtendLeft(var D: TDeque; const A: array of Double);
procedure DequeRotate(var D: TDeque; N: Integer = 1);
procedure DequeClear(var D: TDeque);
procedure DequeReverse(var D: TDeque);
function DequeGet(const D: TDeque; Index: Integer): Double;
function DequeCount(const D: TDeque; V: Double): Integer;
procedure DequeRemove(var D: TDeque; V: Double);

{ ---- deque of any type (see the header) ---- }

const
  { maxlen=None }
  DequeUnbounded = Low(SizeInt);

type
  { collections.deque with elements of type T:

      type
        TNames = specialize TPyDeque<string>;
      var
        D: TNames;
      ...
      D := TNames.Create(['a', 'b'], 10);
      D.AppendLeft('c');
      for S in D do

    It is a class, as Python's deque is an object: two variables can hold
    the same deque, and the last user frees it. It does not free elements
    that are objects. OnEqual, OnCompare and OnRepr are the elements'
    ==, < and repr(); they need only be set for the types that Free
    Pascal cannot compare by value, such as records. }
  generic TPyDeque<T> = class
  public type
    TItems = specialize TArray<T>;
    IIter = specialize IPyIterator<T>;
    TEqual = function(const A, B: T): Boolean;
    TCompare = function(const A, B: T): Integer;
    TRepr = function(const X: T): string;
  private
    FItems: TItems;       { a ring: FCount items from FLeft on }
    FLeft, FCount, FMaxLen: SizeInt;
    FState: QWord;        { changes when an iterator becomes invalid }
    FInRepr: Boolean;
    FOnEqual: TEqual;
    FOnCompare: TCompare;
    FOnRepr: TRepr;
    function Slot(I: SizeInt): SizeInt;
    procedure Grow;
    function CheckedIndex(I: SizeInt): SizeInt;
    function GetItem(I: SizeInt): T;
    procedure SetItem(I: SizeInt; const V: T);
    function ItemsEqual(const A, B: T): Boolean;
    function ItemsCompare(const A, B: T): Integer;
    function ItemRepr(const V: T): string;
    procedure CheckState(State: QWord);
    function FirstDifference(Other: specialize TPyDeque<T>): SizeInt;
  public
    { deque(maxlen=MaxLen); a negative MaxLen other than DequeUnbounded
      raises EPyValueError }
    constructor Create(AMaxLen: SizeInt = DequeUnbounded); overload;
    constructor Create(const Items: array of T;
      AMaxLen: SizeInt = DequeUnbounded); overload;
    constructor Create(const Items: IIter;
      AMaxLen: SizeInt = DequeUnbounded); overload;

    procedure Append(const V: T);
    procedure AppendLeft(const V: T);
    function Pop: T;
    function PopLeft: T;
    procedure Extend(const Items: array of T); overload;
    procedure Extend(const Items: IIter); overload;
    procedure Extend(Other: specialize TPyDeque<T>); overload;
    procedure ExtendLeft(const Items: array of T); overload;
    procedure ExtendLeft(const Items: IIter); overload;
    procedure Clear;
    procedure Rotate(N: Int64 = 1);
    procedure Reverse;
    procedure Insert(Index: SizeInt; const V: T);
    { del d[Index] }
    procedure Delete(Index: SizeInt);
    procedure Remove(const V: T);
    { d *= N }
    procedure IMul(N: Int64);

    { len(d) }
    function Len: SizeInt;
    function Count(const V: T): SizeInt;
    function Index(const V: T; Start: SizeInt = 0;
      Stop: SizeInt = High(SizeInt)): SizeInt;
    { V in d }
    function Contains(const V: T): Boolean;
    { d.copy(), d + Other and d * N: new deques, which the caller frees }
    function Copy: specialize TPyDeque<T>;
    function Add(Other: specialize TPyDeque<T>): specialize TPyDeque<T>;
    function Mul(N: Int64): specialize TPyDeque<T>;
    { the comparisons ==, <, <=, > and >= }
    function Eq(Other: specialize TPyDeque<T>): Boolean;
    function Lt(Other: specialize TPyDeque<T>): Boolean;
    function Le(Other: specialize TPyDeque<T>): Boolean;
    function Gt(Other: specialize TPyDeque<T>): Boolean;
    function Ge(Other: specialize TPyDeque<T>): Boolean;

    { iter(d) and reversed(d); the deque must outlive them, and changing
      it makes the next MoveNext raise EPyRuntimeError }
    function Iter: IIter;
    function Reversed: IIter;
    function GetEnumerator: IIter;
    { list(d) }
    function ToArray: TItems;
    function Repr: string;
    function ToString: ansistring; override;
    function Equals(Obj: TObject): Boolean; override;
    { raises EPyTypeError: a deque cannot be a key }
    function GetHashCode: PtrInt; override;

    property Items[I: SizeInt]: T read GetItem write SetItem; default;
    property MaxLen: SizeInt read FMaxLen;
    property OnEqual: TEqual read FOnEqual write FOnEqual;
    property OnCompare: TCompare read FOnCompare write FOnCompare;
    property OnRepr: TRepr read FOnRepr write FOnRepr;
  end;

  generic TDequeIterator<T> = class(specialize TPyIterator<T>)
  public type
    TDequeT = specialize TPyDeque<T>;
  private
    FDeque: TDequeT;
    FState: QWord;
    FIndex, FCounter: SizeInt;
    FReversed: Boolean;
  protected
    function GetNext(out Value: T): Boolean; override;
  public
    constructor Create(ADeque: TDequeT; AReversed: Boolean);
  end;

  TStrDeque = specialize TPyDeque<string>;
  TIntDeque = specialize TPyDeque<Int64>;
  TObjDeque = specialize TPyDeque<TObject>;

{ repr() of a value given by its type: str, int, float and bool as in
  Python, None for a nil object, an object's ToString, and <type name>
  for the types that need a function of their own }
function ValueRepr(Info: PTypeInfo; Value: Pointer): string;

{ ---- Counter (Double keys) ---- }

type
  TCounterD = record
    Map: THashMap;
  end;

function NewCounterD: TCounterD;
function CounterFromDoubles(const A: array of Double): TCounterD;
procedure CounterAddElem(var C: TCounterD; V: Double);
procedure CounterUpdate(var C: TCounterD; const A: array of Double);
procedure CounterSubtractFrom(var C: TCounterD;
  const A: array of Double);
function CounterGetD(const C: TCounterD; V: Double): Integer;
procedure CounterSetD(var C: TCounterD; V: Double; N: Integer);
function CounterTotalD(const C: TCounterD): Int64;
procedure CounterMostCommonAllD(const C: TCounterD;
  out Keys: TDoubleArray; out Counts: TInt64Array);
procedure CounterMostCommonD(const C: TCounterD; N: Integer;
  out Keys: TDoubleArray; out Counts: TInt64Array);
procedure CounterElementsD(const C: TCounterD;
  out Result: TDoubleArray);
function CounterAddOpD(const A, B: TCounterD): TCounterD;
function CounterSubOpD(const A, B: TCounterD): TCounterD;
function CounterMaxOpD(const A, B: TCounterD): TCounterD;
function CounterMinOpD(const A, B: TCounterD): TCounterD;

{ ---- Counter (string keys) ---- }

type
  TCounterS = record
    Map: THashMap;
  end;

function NewCounterS: TCounterS;
function CounterFromStrings(const A: array of string): TCounterS;
procedure CounterAddElemS(var C: TCounterS; const V: string);
procedure CounterUpdateS(var C: TCounterS; const A: array of string);
function CounterGetS(const C: TCounterS; const V: string): Integer;
procedure CounterMostCommonAllS(const C: TCounterS;
  out Keys: TStringArray; out Counts: TInt64Array);
procedure CounterMostCommonS(const C: TCounterS; N: Integer;
  out Keys: TStringArray; out Counts: TInt64Array);
procedure CounterElementsS(const C: TCounterS;
  out Result: TStringArray);

{ ---- defaultdict / ChainMap / OrderedDict ---- }

type
  TFactoryFunc = function: Double;

  TDefaultDict = record
    Map: THashMap;
    Factory: TFactoryFunc;
  end;

  { OrderedDict is HashMap with its insertion-order semantics;
    OrderedMoveToEnd lives in the HashMap unit. }
  TOrderedDict = THashMap;

  TChainMap = record
    Maps: array of THashMap;
  end;

function NewDefaultDict(Factory: TFactoryFunc): TDefaultDict;
function DefaultDictGet(var D: TDefaultDict; Key: Double): Double;
procedure DefaultDictSet(var D: TDefaultDict; Key: Double;
  Value: Double);

function NewChainMap(const First: THashMap): TChainMap;
procedure ChainMapNewChild(var C: TChainMap; const M: THashMap);
function ChainMapGetDouble(const C: TChainMap; Key: Double;
  out Value: Double): Boolean;
procedure ChainMapPutDouble(var C: TChainMap; Key: Double;
  Value: Double);

{ ---- deque additions ---- }

function DequeIndex(const D: TDeque; V: Double): Integer;
function DequeIndexRange(const D: TDeque; V: Double;
  Start, Stop: Integer): Integer;
procedure DequeInsert(var D: TDeque; Index: Integer; V: Double);
procedure DequeSet(var D: TDeque; Index: Integer; V: Double);
function DequeCopy(const D: TDeque): TDeque;

{ ---- Counter additions (shared semantics) ---- }

function CounterPosD(const C: TCounterD): TCounterD;
function CounterNegD(const C: TCounterD): TCounterD;
procedure CounterIAddD(var C: TCounterD; const Other: TCounterD);
procedure CounterISubD(var C: TCounterD; const Other: TCounterD);
procedure CounterIIorD(var C: TCounterD; const Other: TCounterD);
procedure CounterIIandD(var C: TCounterD; const Other: TCounterD);
function CounterEqD(const A, B: TCounterD): Boolean;
function CounterLeD(const A, B: TCounterD): Boolean;
function CounterLtD(const A, B: TCounterD): Boolean;
function CounterGeD(const A, B: TCounterD): Boolean;
function CounterGtD(const A, B: TCounterD): Boolean;
procedure CounterUpdateMapD(var C: TCounterD; const M: THashMap);
procedure CounterDelD(var C: TCounterD; V: Double);
procedure CounterFromKeysD;
function CounterReprD(const C: TCounterD): string;

procedure CounterSubtractFromS(var C: TCounterS;
  const A: array of string);
procedure CounterSetS(var C: TCounterS; const V: string; N: Integer);
function CounterTotalS(const C: TCounterS): Int64;
procedure CounterUpdateMapS(var C: TCounterS; const M: THashMap);
procedure CounterDelS(var C: TCounterS; const V: string);
function CounterAddOpS(const A, B: TCounterS): TCounterS;
function CounterSubOpS(const A, B: TCounterS): TCounterS;
function CounterMaxOpS(const A, B: TCounterS): TCounterS;
function CounterMinOpS(const A, B: TCounterS): TCounterS;
function CounterPosS(const C: TCounterS): TCounterS;
function CounterNegS(const C: TCounterS): TCounterS;
procedure CounterIAddS(var C: TCounterS; const Other: TCounterS);
procedure CounterISubS(var C: TCounterS; const Other: TCounterS);
procedure CounterIIorS(var C: TCounterS; const Other: TCounterS);
procedure CounterIIandS(var C: TCounterS; const Other: TCounterS);
function CounterEqS(const A, B: TCounterS): Boolean;
function CounterLeS(const A, B: TCounterS): Boolean;
function CounterLtS(const A, B: TCounterS): Boolean;
function CounterGeS(const A, B: TCounterS): Boolean;
function CounterGtS(const A, B: TCounterS): Boolean;
procedure CounterFromKeysS;
function CounterReprS(const C: TCounterS): string;

{ ---- defaultdict (string keys) ---- }

type
  TFactoryFuncS = function: string;

  TDefaultDictS = record
    Keys: TStringArray;
    Values: TStringArray;
    Factory: TFactoryFuncS;
  end;

function NewDefaultDictS(Factory: TFactoryFuncS): TDefaultDictS;
function DefaultDictGetS(var D: TDefaultDictS;
  const Key: string): string;
procedure DefaultDictSetS(var D: TDefaultDictS; const Key: string;
  const Value: string);

{ ---- ChainMap (string keys) ---- }

type
  TChainMapS = record
    Maps: array of THashMap;
  end;

function NewChainMapS(const First: THashMap): TChainMapS;
function NewChainMapSEmpty: TChainMapS;
procedure ChainMapSNewChild(var C: TChainMapS; const M: THashMap);
procedure ChainMapSNewChildEmpty(var C: TChainMapS);
function ChainMapSParents(const C: TChainMapS): TChainMapS;
function ChainMapGetS(const C: TChainMapS; const Key: string;
  out Value: Double): Boolean;
procedure ChainMapPutS(var C: TChainMapS; const Key: string;
  Value: Double);
function ChainMapContainsS(const C: TChainMapS;
  const Key: string): Boolean;
function ChainMapLenS(const C: TChainMapS): Integer;
procedure ChainMapKeysS(const C: TChainMapS; out Keys: TStringArray);
procedure ChainMapDeleteS(var C: TChainMapS; const Key: string);
procedure ChainMapPopItemS(var C: TChainMapS; out Key: string;
  out Value: Double);
function ChainMapPopS(var C: TChainMapS; const Key: string;
  out Value: Double): Boolean;
procedure ChainMapClearS(var C: TChainMapS);
function ChainMapFromKeysS(const Keys: TStringArray;
  Value: Double): TChainMapS;
function ChainMapReprS(const C: TChainMapS): string;

{ ---- UserDict (string keys, Double values) ---- }

type
  TUserDict = record
    Data: THashMap;
  end;

function NewUserDict: TUserDict;
function UserDictFromMap(const M: THashMap): TUserDict;
function UserDictLen(const U: TUserDict): Integer;
function UserDictContains(const U: TUserDict;
  const Key: string): Boolean;
function UserDictGetItem(const U: TUserDict;
  const Key: string): Double;
function UserDictGet(const U: TUserDict; const Key: string;
  Default: Double): Double;
procedure UserDictSet(var U: TUserDict; const Key: string;
  Value: Double);
procedure UserDictDel(var U: TUserDict; const Key: string);
procedure UserDictKeys(const U: TUserDict; out Keys: TStringArray);
function UserDictPop(var U: TUserDict; const Key: string;
  out Value: Double): Boolean;
function UserDictPopDefault(var U: TUserDict; const Key: string;
  Default: Double; out Value: Double): Boolean;
procedure UserDictPopItem(var U: TUserDict; out Key: string;
  out Value: Double);
function UserDictSetDefault(var U: TUserDict; const Key: string;
  Value: Double): Double;
procedure UserDictUpdateMap(var U: TUserDict; const M: THashMap);
procedure UserDictUpdatePairs(var U: TUserDict;
  const Keys: TStringArray; const Values: TDoubleArray);
procedure UserDictClear(var U: TUserDict);
function UserDictCopy(const U: TUserDict): TUserDict;
function UserDictFromKeys(const Keys: TStringArray;
  Value: Double): TUserDict;
function UserDictOr(const A, B: TUserDict): TUserDict;
procedure UserDictIOr(var A: TUserDict; const B: TUserDict);
function UserDictEq(const A, B: TUserDict): Boolean;
function UserDictRepr(const U: TUserDict): string;

{ ---- UserList (Double elements) ---- }

type
  TUserList = record
    Data: TDoubleArray;
  end;

function NewUserList(const A: array of Double): TUserList;
function UserListLen(const L: TUserList): Integer;
function UserListGet(const L: TUserList; Index: Integer): Double;
procedure UserListSet(var L: TUserList; Index: Integer; V: Double);
procedure UserListDel(var L: TUserList; Index: Integer);
function UserListSlice(const L: TUserList; Start, Stop: Integer;
  Step: Integer = 1): TUserList;
procedure UserListAppend(var L: TUserList; V: Double);
procedure UserListInsert(var L: TUserList; Index: Integer; V: Double);
function UserListPop(var L: TUserList; Index: Integer = -1): Double;
procedure UserListRemove(var L: TUserList; V: Double);
procedure UserListClear(var L: TUserList);
function UserListCopy(const L: TUserList): TUserList;
function UserListCount(const L: TUserList; V: Double): Integer;
function UserListIndex(const L: TUserList; V: Double): Integer;
function UserListIndexRange(const L: TUserList; V: Double;
  Start, Stop: Integer): Integer;
procedure UserListReverse(var L: TUserList);
procedure UserListSort(var L: TUserList; Reverse: Boolean = False);
procedure UserListExtend(var L: TUserList;
  const A: array of Double);
function UserListAdd(const A, B: TUserList): TUserList;
function UserListMul(const L: TUserList; N: Integer): TUserList;
function UserListIAdd(var L: TUserList;
  const A: array of Double): TUserList;
function UserListIMul(var L: TUserList; N: Integer): TUserList;
function UserListCompare(const A, B: TUserList): Integer;
function UserListEq(const A, B: TUserList): Boolean;
function UserListRepr(const L: TUserList): string;
function UserListContains(const L: TUserList; V: Double): Boolean;

{ ---- UserString, with the methods of the unit PyStr ---- }

type
  TUserString = record
    Data: string;
  end;

function NewUserString(const S: string): TUserString;
function UserStringLen(const U: TUserString): Integer;
function UserStringData(const U: TUserString): string;
function UserStringReprOf(const U: TUserString): string;
function UserStringCompare(const U: TUserString;
  const S: string): Integer;
function UserStringEq(const U: TUserString;
  const S: string): Boolean;
function UserStringContains(const U: TUserString;
  const Sub: string): Boolean;
function UserStringGetChar(const U: TUserString;
  Index: Integer): string;
function UserStringSlice(const U: TUserString; Start, Stop: Integer;
  Step: Integer = 1): TUserString;
function UserStringAdd(const U: TUserString;
  const S: string): TUserString;
function UserStringMul(const U: TUserString; N: Integer): TUserString;
function UserStringCapitalize(const U: TUserString): string;
function UserStringLower(const U: TUserString): string;
function UserStringUpper(const U: TUserString): string;
function UserStringSwapcase(const U: TUserString): string;
function UserStringTitle(const U: TUserString): string;
function UserStringCasefold(const U: TUserString): string;
{ with a table of PyStr.MakeTrans }
function UserStringTranslate(const U: TUserString;
  const Table: TStrTable): string;
function UserStringSplitLines(const U: TUserString;
  KeepEnds: Boolean = False): TStringArray;
function UserStringCenter(const U: TUserString; Width: Integer;
  Fill: string = ' '): string;
function UserStringLjust(const U: TUserString; Width: Integer;
  Fill: string = ' '): string;
function UserStringRjust(const U: TUserString; Width: Integer;
  Fill: string = ' '): string;
function UserStringZfill(const U: TUserString;
  Width: Integer): string;
function UserStringCountSub(const U: TUserString;
  const Sub: string): Integer;
function UserStringCountRange(const U: TUserString;
  const Sub: string; Start, Stop: Integer): Integer;
function UserStringFind(const U: TUserString;
  const Sub: string): Integer;
function UserStringRFind(const U: TUserString;
  const Sub: string): Integer;
function UserStringIndexSub(const U: TUserString;
  const Sub: string): Integer;
function UserStringRIndexSub(const U: TUserString;
  const Sub: string): Integer;
function UserStringStartswith(const U: TUserString;
  const Prefix: string): Boolean;
function UserStringStartswithAt(const U: TUserString;
  const Prefix: string; Start, Stop: Integer): Boolean;
function UserStringStartswithAny(const U: TUserString;
  const Prefixes: TStringArray): Boolean;
function UserStringEndswith(const U: TUserString;
  const Suffix: string): Boolean;
function UserStringEndswithAt(const U: TUserString;
  const Suffix: string; Start, Stop: Integer): Boolean;
function UserStringStrip(const U: TUserString;
  const Chars: string = ''): string;
function UserStringLstrip(const U: TUserString;
  const Chars: string = ''): string;
function UserStringRstrip(const U: TUserString;
  const Chars: string = ''): string;
function UserStringRemoveprefix(const U: TUserString;
  const Prefix: string): string;
function UserStringRemovesuffix(const U: TUserString;
  const Suffix: string): string;
function UserStringReplace(const U: TUserString; const OldS,
  NewS: string; Count: Integer = -1): string;
procedure UserStringPartition(const U: TUserString;
  const Sep: string; out Before, SepOut, After: string);
procedure UserStringRPartition(const U: TUserString;
  const Sep: string; out Before, SepOut, After: string);
function UserStringSplitWS(const U: TUserString;
  Maxsplit: Integer = -1): TStringArray;
function UserStringRSplitWS(const U: TUserString;
  Maxsplit: Integer = -1): TStringArray;
function UserStringSplitSep(const U: TUserString; const Sep: string;
  Maxsplit: Integer = -1): TStringArray;
function UserStringRSplitSep(const U: TUserString; const Sep: string;
  Maxsplit: Integer = -1): TStringArray;
function UserStringJoin(const U: TUserString;
  const Items: TStringArray): string;
function UserStringExpandTabs(const U: TUserString;
  TabSize: Integer = 8): string;
function UserStringIsAlpha(const U: TUserString): Boolean;
function UserStringIsAlnum(const U: TUserString): Boolean;
function UserStringIsAscii(const U: TUserString): Boolean;
function UserStringIsDecimal(const U: TUserString): Boolean;
function UserStringIsDigit(const U: TUserString): Boolean;
function UserStringIsIdentifier(const U: TUserString): Boolean;
function UserStringIsLower(const U: TUserString): Boolean;
function UserStringIsNumeric(const U: TUserString): Boolean;
function UserStringIsPrintable(const U: TUserString): Boolean;
function UserStringIsSpace(const U: TUserString): Boolean;
function UserStringIsTitle(const U: TUserString): Boolean;
function UserStringIsUpper(const U: TUserString): Boolean;
function UserStringEncode(const U: TUserString): TByteArray;
function UserStringToInt(const U: TUserString): Int64;
function UserStringToFloat(const U: TUserString): Double;
function UserStringMod(const U: TUserString;
  const Args: array of FormatX.TFormatArg): string;
{ format(), and with the mapping alone format_map() }
function UserStringFormat(const U: TUserString;
  const Args: array of TJsonValue; const Names: TStringArray;
  const Values: array of TJsonValue): string;

{ ---- namedtuple (dynamic record analogue) ---- }

type
  { nvkDouble is printed as an int if it is a whole number, nvkFloat
    always as a float }
  TNamedValueKind = (nvkDouble, nvkString, nvkNone, nvkBool, nvkInt,
    nvkFloat, nvkTuple, nvkList, nvkNamedTuple);

  TNamedValue = record
    Kind: TNamedValueKind;
    D: Double;                       { nvkDouble, nvkFloat }
    S: string;                       { nvkString; the type's name }
    I: Int64;                        { nvkInt; nvkBool as 0 or 1 }
    { the last three kinds: their values, and for nvkNamedTuple also the
      field names and the defaults of the type }
    Items: array of TNamedValue;
    Names: TStringArray;
    Defaults: array of TNamedValue;
  end;

  TNamedValueArray = array of TNamedValue;

  TNamedTupleType = record
    TypeName: string;
    FieldNames: TStringArray;
    Defaults: TNamedValueArray; { aligned to the trailing fields }
  end;

  TNamedTuple = record
    Typ: TNamedTupleType;
    Values: TNamedValueArray;
  end;

function NamedDouble(V: Double): TNamedValue;
function NamedString(const V: string): TNamedValue;
function NamedNone: TNamedValue;
function NamedBool(V: Boolean): TNamedValue;
function NamedInt(V: Int64): TNamedValue;
function NamedFloat(V: Double): TNamedValue;
{ a tuple and a list as a value }
function NamedPlainTuple(const Values: array of TNamedValue): TNamedValue;
function NamedList(const Values: array of TNamedValue): TNamedValue;
{ a namedtuple as a value of another one, and back }
function NamedNested(const N: TNamedTuple): TNamedValue;
function NamedTupleOfValue(const V: TNamedValue): TNamedTuple;
function NamedValueRepr(const V: TNamedValue): string;
function NamedValueEqual(const A, B: TNamedValue): Boolean;
{ A < B; raises ECollectionsError for values without an order }
function NamedValueLess(const A, B: TNamedValue): Boolean;
function NamedTupleTypeOf(const TypeName: string;
  const FieldNames: TStringArray;
  const Defaults: TNamedValueArray; Rename: Boolean): TNamedTupleType;
function NamedTupleTypeFromFieldString(const TypeName: string;
  const FieldString: string;
  const Defaults: TNamedValueArray; Rename: Boolean): TNamedTupleType;
function NamedTupleMake(const T: TNamedTupleType;
  const Values: array of TNamedValue): TNamedTuple;
function NamedTupleNew(const T: TNamedTupleType;
  const Values: array of TNamedValue): TNamedTuple;
function NamedTupleNewByName(const T: TNamedTupleType;
  const Names: TStringArray;
  const Values: array of TNamedValue): TNamedTuple;
function NamedTupleLen(const N: TNamedTuple): Integer;
function NamedTupleGetIndex(const N: TNamedTuple;
  Index: Integer): TNamedValue;
function NamedTupleGetField(const N: TNamedTuple;
  const Name: string): TNamedValue;
function NamedTupleFields(const T: TNamedTupleType): TStringArray;
procedure NamedTupleFieldDefaults(const T: TNamedTupleType;
  out Names: TStringArray; out Values: TNamedValueArray);
function NamedTupleReplace(const N: TNamedTuple;
  const Names: TStringArray;
  const Values: array of TNamedValue): TNamedTuple;
procedure NamedTupleAsDict(const N: TNamedTuple;
  out Names: TStringArray; out Values: TNamedValueArray);
function NamedTupleCountValue(const N: TNamedTuple;
  const V: TNamedValue): Integer;
function NamedTupleIndexValue(const N: TNamedTuple;
  const V: TNamedValue): Integer;
function NamedTupleIndexRange(const N: TNamedTuple;
  const V: TNamedValue; Start, Stop: Integer): Integer;
function NamedTupleEqual(const A, B: TNamedTuple): Boolean;
function NamedTupleEqualValues(const N: TNamedTuple;
  const Values: array of TNamedValue): Boolean;
{ A < B, as tuples }
function NamedTupleLess(const A, B: TNamedTuple): Boolean;
function NamedTupleRepr(const N: TNamedTuple): string;

implementation

uses
  Math, MathX, StringX, Csv;

// ---- deque ----------------------------------------------------------------

function NewDeque(MaxLen: Integer): TDeque;
begin
  if MaxLen < 0 then
    raise ECollectionsError.Create('maxlen must be non-negative');
  { no items yet; MaxLen stays with the record and is applied at each append }
  Result.Items := nil;
  Result.MaxLen := MaxLen;
end;

function DequeLength(const D: TDeque): Integer;
begin
  Result := Length(D.Items);
end;

procedure DequeTrimRight(var D: TDeque);
begin
  { 0 means that there is no limit }
  if (D.MaxLen > 0) and (Length(D.Items) > D.MaxLen) then
    SetLength(D.Items, D.MaxLen);
end;

procedure DequeDropLeftmost(var D: TDeque);
begin
  { move all items but the first one place to the left }
  if Length(D.Items) > 1 then
    Move(D.Items[1], D.Items[0],
      (Length(D.Items) - 1) * SizeOf(Double));
  SetLength(D.Items, Length(D.Items) - 1);
end;

procedure DequeAppend(var D: TDeque; V: Double);
begin
  { grow first, then drop from the other end when the limit is passed }
  SetLength(D.Items, Length(D.Items) + 1);
  D.Items[High(D.Items)] := V;
  if (D.MaxLen > 0) and (Length(D.Items) > D.MaxLen) then
    DequeDropLeftmost(D);
end;

procedure DequeAppendLeft(var D: TDeque; V: Double);
begin
  SetLength(D.Items, Length(D.Items) + 1);
  { make room at the front; Move copes with the overlap }
  if Length(D.Items) > 1 then
    Move(D.Items[0], D.Items[1],
      (Length(D.Items) - 1) * SizeOf(Double));
  D.Items[0] := V;
  { a deque that is full loses its last item }
  DequeTrimRight(D);
end;

function DequePop(var D: TDeque): Double;
begin
  if Length(D.Items) = 0 then
    raise ECollectionsError.Create('pop from an empty deque');
  Result := D.Items[High(D.Items)];
  SetLength(D.Items, Length(D.Items) - 1);
end;

function DequePopLeft(var D: TDeque): Double;
begin
  if Length(D.Items) = 0 then
    raise ECollectionsError.Create('pop from an empty deque');
  Result := D.Items[0];
  DequeDropLeftmost(D);
end;

procedure DequeExtend(var D: TDeque; const A: array of Double);
var
  I: Integer;
begin
  for I := 0 to High(A) do
    DequeAppend(D, A[I]);
end;

procedure DequeExtendLeft(var D: TDeque; const A: array of Double);
var
  I: Integer;
begin
  { one at a time, so the items end up in reverse order, as in Python }
  for I := 0 to High(A) do
    DequeAppendLeft(D, A[I]);
end;

procedure DequeRotate(var D: TDeque; N: Integer);
var
  L, R, I: Integer;
  Tmp: TDoubleArray = nil;
begin
  L := Length(D.Items);
  if L = 0 then
    Exit;
  { bring N into 0..L-1; "mod" keeps the sign of N in Pascal }
  R := ((N mod L) + L) mod L;
  if R = 0 then
    Exit;
  SetLength(Tmp, L);
  { the item at place I comes from R places before it }
  for I := 0 to L - 1 do
    Tmp[I] := D.Items[(I - R + L) mod L];
  D.Items := Tmp;
end;

procedure DequeClear(var D: TDeque);
begin
  D.Items := nil;
end;

procedure DequeReverse(var D: TDeque);
var
  I, J: Integer;
  Tmp: Double;
begin
  { swap from both ends towards the middle }
  I := 0;
  J := High(D.Items);
  while I < J do
  begin
    Tmp := D.Items[I];
    D.Items[I] := D.Items[J];
    D.Items[J] := Tmp;
    Inc(I);
    Dec(J);
  end;
end;

function DequeGet(const D: TDeque; Index: Integer): Double;
var
  Idx: Integer;
begin
  Idx := Index;
  { a negative index counts from the end }
  if Idx < 0 then
    Inc(Idx, Length(D.Items));
  if (Idx < 0) or (Idx > High(D.Items)) then
    raise ECollectionsError.Create('deque index out of range');
  Result := D.Items[Idx];
end;

function DequeCount(const D: TDeque; V: Double): Integer;
var
  I: Integer;
begin
  Result := 0;
  { NaN equals nothing, itself included }
  if MathX.IsNaN(V) then
    Exit;
  for I := 0 to High(D.Items) do
    if (not MathX.IsNaN(D.Items[I])) and (D.Items[I] = V) then
      Inc(Result);
end;

procedure DequeRemove(var D: TDeque; V: Double);
var
  I, Idx: Integer;
begin
  Idx := -1;
  { the first match only }
  if not MathX.IsNaN(V) then
    for I := 0 to High(D.Items) do
      if (not MathX.IsNaN(D.Items[I])) and (D.Items[I] = V) then
      begin
        Idx := I;
        Break;
      end;
  if Idx < 0 then
    raise ECollectionsError.Create('deque.remove(x): x not in deque');
  { close the gap }
  if Idx < High(D.Items) then
    Move(D.Items[Idx + 1], D.Items[Idx],
      (Length(D.Items) - Idx - 1) * SizeOf(Double));
  SetLength(D.Items, Length(D.Items) - 1);
end;

// ---- Counter helpers -----------------------------------------------------------

procedure CounterFromMapOrder(const CMap: THashMap;
  out KeysBytes: TBytesArray; out Values: TDoubleArray);
begin
  { both lists follow the order in which the keys came in }
  HashMapKeys(CMap, KeysBytes);
  HashMapValues(CMap, Values);
end;

procedure StableSortByCountDesc(var Counts: TInt64Array;
  var Order: array of Integer);
var
  I, J, TmpI: Integer;
  TmpC: Int64;
begin
  { insertion sort; Order moves along with Counts }
  for I := 1 to High(Order) do
  begin
    TmpI := Order[I];
    TmpC := Counts[I];
    J := I - 1;
    { "<" and not "<=": equal counts keep their order, as most_common()
      promises }
    while (J >= 0) and (Counts[J] < TmpC) do
    begin
      Counts[J + 1] := Counts[J];
      Order[J + 1] := Order[J];
      Dec(J);
    end;
    Counts[J + 1] := TmpC;
    Order[J + 1] := TmpI;
  end;
end;

// ---- Counter (Double keys) ------------------------------------------------------

function NewCounterD: TCounterD;
begin
  { a record on the stack holds chance values, so every field is set }
  Result.Map.Keys := nil;
  Result.Map.Values := nil;
  Result.Map.Used := nil;
  Result.Map.Tomb := nil;
  Result.Map.Order := nil;
  Result.Map.Count := 0;
  Result.Map.TombCount := 0;
  HashMapInit(Result.Map);
end;

function CounterFromDoubles(const A: array of Double): TCounterD;
var
  I: Integer;
begin
  Result := NewCounterD;
  for I := 0 to High(A) do
    CounterAddElem(Result, A[I]);
end;

procedure CounterAddElem(var C: TCounterD; V: Double);
var
  Cur: Double;
begin
  { a key that is missing starts at 1 }
  if HashMapGetDouble(C.Map, V, Cur) then
    HashMapPutDouble(C.Map, V, Cur + 1)
  else
    HashMapPutDouble(C.Map, V, 1);
end;

procedure CounterUpdate(var C: TCounterD; const A: array of Double);
var
  I: Integer;
begin
  for I := 0 to High(A) do
    CounterAddElem(C, A[I]);
end;

procedure CounterSubtractFrom(var C: TCounterD;
  const A: array of Double);
var
  I: Integer;
  Cur: Double;
begin
  for I := 0 to High(A) do
  begin
    if HashMapGetDouble(C.Map, A[I], Cur) then
      HashMapPutDouble(C.Map, A[I], Cur - 1)
    { a count may become negative, as in Python }
    else
      HashMapPutDouble(C.Map, A[I], -1);
  end;
end;

function CounterGetD(const C: TCounterD; V: Double): Integer;
var
  Cur: Double;
begin
  if HashMapGetDouble(C.Map, V, Cur) then
    Result := System.Trunc(Cur)
  else
    { a missing key counts as 0 and is not added }
    Result := 0;
end;

procedure CounterSetD(var C: TCounterD; V: Double; N: Integer);
begin
  HashMapPutDouble(C.Map, V, N);
end;

function CounterTotalD(const C: TCounterD): Int64;
var
  Vals: TDoubleArray;
  I: Integer;
begin
  HashMapValues(C.Map, Vals);
  Result := 0;
  for I := 0 to High(Vals) do
    Result := Result + System.Trunc(Vals[I]);
end;

procedure CounterMostCommonAllD(const C: TCounterD;
  out Keys: HashMap.TDoubleArray; out Counts: TInt64Array);
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  Order: array of Integer = nil;
  I: Integer;
  D: Double;
  Bits: UInt64;
begin
  { the keys come as bytes, with the counts in the same order }
  CounterFromMapOrder(C.Map, KB, Vals);
  SetLength(Order, Length(KB));
  Counts := nil;
  SetLength(Counts, Length(KB));
  for I := 0 to High(KB) do
  begin
    { Order remembers where each count came from }
    Order[I] := I;
    Counts[I] := System.Trunc(Vals[I]);
  end;
  StableSortByCountDesc(Counts, Order);
  Keys := nil;
  SetLength(Keys, Length(KB));
  for I := 0 to High(KB) do
  begin
    Bits := 0;
    { the key is the 8 bytes of the Double }
    Move(KB[Order[I]][0], Bits, 8);
    Move(Bits, D, SizeOf(D));
    Keys[I] := D;
  end;
end;

procedure CounterMostCommonD(const C: TCounterD; N: Integer;
  out Keys: HashMap.TDoubleArray; out Counts: TInt64Array);
var
  AllKeys: TDoubleArray;
  AllCounts: TInt64Array;
  Take, I: Integer;
begin
  Keys := nil;
  Counts := nil;
  { 0 or less gives nothing }
  if N <= 0 then
    Exit;
  CounterMostCommonAllD(C, AllKeys, AllCounts);
  Take := N;
  { no more than there are }
  if Take > Length(AllKeys) then
    Take := Length(AllKeys);
  SetLength(Keys, Take);
  SetLength(Counts, Take);
  for I := 0 to Take - 1 do
  begin
    Keys[I] := AllKeys[I];
    Counts[I] := AllCounts[I];
  end;
end;

procedure CounterElementsD(const C: TCounterD;
  out Result: HashMap.TDoubleArray);
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  I, J, K: Integer;
  Bits: UInt64;
  D: Double;
  N: Int64;
begin
  Result := nil;
  CounterFromMapOrder(C.Map, KB, Vals);
  for I := 0 to High(KB) do
  begin
    N := System.Trunc(Vals[I]);
    { negative counts and zeros are left out }
    if N <= 0 then
      Continue;
    Bits := 0;
    Move(KB[I][0], Bits, 8);
    Move(Bits, D, SizeOf(D));
    { the key as many times as its count }
    for J := 1 to N do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := D;
    end;
  end;
end;

function CounterCombineD(const A, B: TCounterD;
  Op: Integer): TCounterD;
var
  KeysA, KeysB: TDoubleArray;
  CountsA, CountsB: TInt64Array;
  I, J: Integer;
  Found: Boolean;
  VA, VB, VR: Int64;
begin
  Result := NewCounterD;
  HashMapInit(Result.Map);
  CounterMostCommonAllD(A, KeysA, CountsA);
  CounterMostCommonAllD(B, KeysB, CountsB);
  { first the keys of A, with their partner in B if there is one }
  for I := 0 to High(KeysA) do
  begin
    VA := CountsA[I];
    VB := 0;
    Found := False;
    for J := 0 to High(KeysB) do
      if KeysB[J] = KeysA[I] then
      begin
        VB := CountsB[J];
        Found := True;
      end;
    { 0 adds, 1 subtracts, 2 takes the larger and 3 the smaller count }
    case Op of
      0: VR := VA + VB;
      1: VR := VA - VB;
      2: if VA > VB then VR := VA else VR := VB;
      else
        if VA < VB then VR := VA else VR := VB;
    end;
    { only positive counts survive, as with Python's operators }
    if VR > 0 then
      CounterSetD(Result, KeysA[I], Integer(VR));
  end;
  { then the keys that only B has; A counts as 0 for them }
  for I := 0 to High(KeysB) do
  begin
    Found := False;
    for J := 0 to High(KeysA) do
      if KeysA[J] = KeysB[I] then
        Found := True;
    if not Found then
    begin
      VB := CountsB[I];
      case Op of
        0: VR := VB;
        1: VR := -VB;
        2: VR := VB;
        else
          { the smaller count can not be positive here }
          VR := 0;
      end;
      if VR > 0 then
        CounterSetD(Result, KeysB[I], Integer(VR));
    end;
  end;
end;

function CounterAddOpD(const A, B: TCounterD): TCounterD;
begin
  Result := CounterCombineD(A, B, 0);
end;

function CounterSubOpD(const A, B: TCounterD): TCounterD;
begin
  Result := CounterCombineD(A, B, 1);
end;

function CounterMaxOpD(const A, B: TCounterD): TCounterD;
begin
  Result := CounterCombineD(A, B, 2);
end;

function CounterMinOpD(const A, B: TCounterD): TCounterD;
begin
  Result := CounterCombineD(A, B, 3);
end;

// ---- Counter (string keys) ------------------------------------------------------

function NewCounterS: TCounterS;
begin
  Result.Map.Keys := nil;
  Result.Map.Values := nil;
  Result.Map.Used := nil;
  Result.Map.Tomb := nil;
  Result.Map.Order := nil;
  Result.Map.Count := 0;
  Result.Map.TombCount := 0;
  HashMapInit(Result.Map);
end;

function CounterFromStrings(const A: array of string): TCounterS;
var
  I: Integer;
begin
  Result := NewCounterS;
  for I := 0 to High(A) do
    CounterAddElemS(Result, A[I]);
end;

procedure CounterAddElemS(var C: TCounterS; const V: string);
var
  Cur: Double;
begin
  if HashMapGetString(C.Map, V, Cur) then
    HashMapPutString(C.Map, V, Cur + 1)
  else
    HashMapPutString(C.Map, V, 1);
end;

procedure CounterUpdateS(var C: TCounterS; const A: array of string);
var
  I: Integer;
begin
  for I := 0 to High(A) do
    CounterAddElemS(C, A[I]);
end;

function CounterGetS(const C: TCounterS; const V: string): Integer;
var
  Cur: Double;
begin
  if HashMapGetString(C.Map, V, Cur) then
    Result := System.Trunc(Cur)
  else
    Result := 0;
end;

procedure CounterRankedS(const C: TCounterS;
  out Keys: TStringArray; out Counts: TInt64Array);
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  Order: array of Integer = nil;
  I: Integer;
begin
  CounterFromMapOrder(C.Map, KB, Vals);
  SetLength(Order, Length(KB));
  Counts := nil;
  SetLength(Counts, Length(KB));
  for I := 0 to High(KB) do
  begin
    Order[I] := I;
    Counts[I] := System.Trunc(Vals[I]);
  end;
  StableSortByCountDesc(Counts, Order);
  Keys := nil;
  SetLength(Keys, Length(KB));
  for I := 0 to High(KB) do
  begin
    { turn the bytes back into a string }
    SetLength(Keys[I], Length(KB[Order[I]]));
    Move(KB[Order[I]][0], Keys[I][1], Length(KB[Order[I]]));
  end;
end;

procedure CounterMostCommonAllS(const C: TCounterS;
  out Keys: TStringArray; out Counts: TInt64Array);
begin
  CounterRankedS(C, Keys, Counts);
end;

procedure CounterMostCommonS(const C: TCounterS; N: Integer;
  out Keys: TStringArray; out Counts: TInt64Array);
var
  AllKeys: TStringArray;
  AllCounts: TInt64Array;
  Take, I: Integer;
begin
  Keys := nil;
  Counts := nil;
  if N <= 0 then
    Exit;
  CounterRankedS(C, AllKeys, AllCounts);
  Take := N;
  if Take > Length(AllKeys) then
    Take := Length(AllKeys);
  SetLength(Keys, Take);
  SetLength(Counts, Take);
  for I := 0 to Take - 1 do
  begin
    Keys[I] := AllKeys[I];
    Counts[I] := AllCounts[I];
  end;
end;

procedure CounterElementsS(const C: TCounterS;
  out Result: TStringArray);
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  I, J: Integer;
  S: string;
  N: Int64;
begin
  Result := nil;
  CounterFromMapOrder(C.Map, KB, Vals);
  for I := 0 to High(KB) do
  begin
    N := System.Trunc(Vals[I]);
    if N <= 0 then
      Continue;
    S := '';
    { turn the bytes back into a string }
    SetLength(S, Length(KB[I]));
    Move(KB[I][0], S[1], Length(KB[I]));
    { the key as many times as its count }
    for J := 1 to N do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := S;
    end;
  end;
end;

// ---- defaultdict ----------------------------------------------------------------

function NewDefaultDict(Factory: TFactoryFunc): TDefaultDict;
begin
  { set every field, as the result may hold chance values }
  Result.Map.Keys := nil;
  Result.Map.Values := nil;
  Result.Map.Used := nil;
  Result.Map.Tomb := nil;
  Result.Map.Order := nil;
  Result.Map.Count := 0;
  Result.Map.TombCount := 0;
  HashMapInit(Result.Map);
  Result.Factory := Factory;
end;

function DefaultDictGet(var D: TDefaultDict; Key: Double): Double;
begin
  { a key that exists needs no factory }
  if HashMapGetDouble(D.Map, Key, Result) then
    Exit;
  { without a factory a missing key gets 0 }
  if Assigned(D.Factory) then
    Result := D.Factory()
  else
    Result := 0.0;
  { as in Python, reading a missing key stores it }
  HashMapPutDouble(D.Map, Key, Result);
end;

procedure DefaultDictSet(var D: TDefaultDict; Key: Double;
  Value: Double);
begin
  HashMapPutDouble(D.Map, Key, Value);
end;

// ---- ChainMap -------------------------------------------------------------------

function NewChainMap(const First: THashMap): TChainMap;
begin
  { the first map shares its arrays with the variable of the caller }
  Result.Maps := nil;
  SetLength(Result.Maps, 1);
  Result.Maps[0] := First;
end;

procedure ChainMapNewChild(var C: TChainMap; const M: THashMap);
var
  I: Integer;
begin
  SetLength(C.Maps, Length(C.Maps) + 1);
  { the new map goes to the front, so it is searched first }
  for I := High(C.Maps) downto 1 do
    C.Maps[I] := C.Maps[I - 1];
  C.Maps[0] := M;
end;

function ChainMapGetDouble(const C: TChainMap; Key: Double;
  out Value: Double): Boolean;
var
  I: Integer;
begin
  Result := False;
  Value := 0.0;
  { the first map that has the key wins }
  for I := 0 to High(C.Maps) do
    if HashMapGetDouble(C.Maps[I], Key, Value) then
    begin
      Result := True;
      Exit;
    end;
end;

procedure ChainMapPutDouble(var C: TChainMap; Key: Double;
  Value: Double);
begin
  { writing only ever touches the first map }
  if Length(C.Maps) = 0 then
    raise ECollectionsError.Create('chain map has no maps');
  HashMapPutDouble(C.Maps[0], Key, Value);
end;


// ---- shared helpers for the v0.2 additions --------------------------------

{ repr(S) }
function PyReprStr(const S: string): string;
begin
  Result := StringX.PythonReprStr(S);
end;

function NumRepr(V: Double): string;
begin
  { Integral Doubles print as ints (documented adaptation: the
    numeric containers here hold Doubles, but CPython examples
    overwhelmingly use int counts/elements). }
  { up to 2^53 every whole number is exact in a Double }
  if (V <= 9007199254740992.0) and (V >= -9007199254740992.0) and
    (V = System.Trunc(V)) then
    Result := IntToStr(System.Trunc(V))
  else
    Result := Json.PythonFloatRepr(V);
end;

function StrFromKeyBytes(const KB: TByteArray): string;
begin
  Result := '';
  SetLength(Result, Length(KB));
  { Result[1] exists only when there is something to copy }
  if Length(KB) > 0 then
    Move(KB[0], Result[1], Length(KB));
end;

function DoubleFromKeyBytes(const KB: TByteArray): Double;
var
  Bits: UInt64;
begin
  Bits := 0;
  { fewer than 8 bytes is no Double key: the result is 0 }
  if Length(KB) >= 8 then
    Move(KB[0], Bits, 8);
  Move(Bits, Result, SizeOf(Result));
end;

procedure MapCopyEntries(var Dest: THashMap; const Src: THashMap);
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  I: Integer;
  Key: string;
begin
  { clear whatever the target held before }
  Dest.Keys := nil;
  Dest.Values := nil;
  Dest.Used := nil;
  Dest.Tomb := nil;
  Dest.Order := nil;
  Dest.Count := 0;
  Dest.TombCount := 0;
  Dest.HashFunc := nil;
  Dest.EqualFunc := nil;
  HashMapInit(Dest);
  HashMapKeys(Src, KB);
  HashMapValues(Src, Vals);
  for I := 0 to High(KB) do
  begin
    { the bytes are copied as they are, so Double keys survive as well }
    Key := StrFromKeyBytes(KB[I]);
    HashMapPutString(Dest, Key, Vals[I]);
  end;
end;

function MapReprS(const M: THashMap): string;
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  I: Integer;
begin
  HashMapKeys(M, KB);
  HashMapValues(M, Vals);
  Result := '{';
  for I := 0 to High(KB) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PyReprStr(StrFromKeyBytes(KB[I])) +
      ': ' + NumRepr(Vals[I]);
  end;
  Result := Result + '}';
end;

function SliceIndices(Len, Start, Stop, Step: Integer;
  HasStart, HasStop: Boolean): TIntArray;
{ Transliteration of slice.indices() for one dimension. }
var
  Lo, Hi, I: Integer;
begin
  Result := nil;
  if Step = 0 then
    raise ECollectionsError.Create('slice step cannot be zero');
  if Step > 0 then
  begin
    Lo := 0;
    Hi := Len;
    if HasStart then
    { a missing start means the beginning }
    begin
      Lo := Start;
      { negative places count from the end, then come the limits }
      if Lo < 0 then
        Lo := Lo + Len;
      if Lo < 0 then
        Lo := 0
      else if Lo > Len then
        Lo := Len;
    end;
    { a missing stop means the end }
    if HasStop then
    begin
      Hi := Stop;
      if Hi < 0 then
        Hi := Hi + Len;
      if Hi < 0 then
        Hi := 0
      else if Hi > Len then
        Hi := Len;
    end;
    { every Step-th place before Hi }
    I := Lo;
    while I < Hi do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := I;
      I := I + Step;
    end;
  end
  else
  begin
    { going backwards: from the last item down to the first }
    Lo := Len - 1;
    Hi := -1;
    if HasStart then
    begin
      Lo := Start;
      if Lo < 0 then
        Lo := Lo + Len;
      if Lo < 0 then
        { -1 stands for the place before the first item }
        Lo := -1
      else if Lo >= Len then
        Lo := Len - 1;
    end;
    if HasStop then
    begin
      Hi := Stop;
      if Hi < 0 then
        Hi := Hi + Len;
      if Hi < 0 then
        Hi := -1
      else if Hi >= Len then
        Hi := Len - 1;
    end;
    { every place above Hi, going down }
    I := Lo;
    while I > Hi do
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := I;
      I := I + Step;
    end;
  end;
end;

procedure NormRange(Len, Start, Stop: Integer;
  out Lo, Hi: Integer);
begin
  { the same limits as in a slice with step 1 }
  Lo := Start;
  if Lo < 0 then
    Lo := Lo + Len;
  if Lo < 0 then
    Lo := 0;
  if Lo > Len then
    Lo := Len;
  Hi := Stop;
  if Hi < 0 then
    Hi := Hi + Len;
  if Hi < 0 then
    Hi := 0;
  if Hi > Len then
    Hi := Len;
end;

function ContainsStr(const A: TStringArray; const S: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(A) do
    if A[I] = S then
      Exit(True);
end;

// ---- deque additions -------------------------------------------------------------

function DequeIndexRange(const D: TDeque; V: Double;
  Start, Stop: Integer): Integer;
var
  Lo, Hi, I: Integer;
begin
  NormRange(Length(D.Items), Start, Stop, Lo, Hi);
  if not MathX.IsNaN(V) then
    for I := Lo to Hi - 1 do
      { the first match in the range }
      if (not MathX.IsNaN(D.Items[I])) and (D.Items[I] = V) then
        Exit(I);
  raise ECollectionsError.Create(
    Format('%s is not in deque', [NumRepr(V)]));
end;

function DequeIndex(const D: TDeque; V: Double): Integer;
begin
  Result := DequeIndexRange(D, V, 0, Length(D.Items));
end;

procedure DequeInsert(var D: TDeque; Index: Integer; V: Double);
var
  Idx, I: Integer;
begin
  { out of range goes to the nearest end, as with list.insert() }
  Idx := Index;
  if Idx < 0 then
    Idx := Idx + Length(D.Items);
  if Idx < 0 then
    Idx := 0;
  if Idx > Length(D.Items) then
    Idx := Length(D.Items);
  SetLength(D.Items, Length(D.Items) + 1);
  { make room at Idx, starting at the end }
  for I := High(D.Items) downto Idx + 1 do
    D.Items[I] := D.Items[I - 1];
  D.Items[Idx] := V;
  { over the limit: drop an item at the end away from the insertion }
  if (D.MaxLen > 0) and (Length(D.Items) > D.MaxLen) then
  begin
    if Idx <= 0 then
      SetLength(D.Items, D.MaxLen)
    else
      DequeDropLeftmost(D);
  end;
end;

procedure DequeSet(var D: TDeque; Index: Integer; V: Double);
var
  Idx: Integer;
begin
  Idx := Index;
  { a negative index counts from the end }
  if Idx < 0 then
    Idx := Idx + Length(D.Items);
  if (Idx < 0) or (Idx > High(D.Items)) then
    raise ECollectionsError.Create('deque index out of range');
  D.Items[Idx] := V;
end;

function DequeCopy(const D: TDeque): TDeque;
var
  I: Integer;
begin
  Result.MaxLen := D.MaxLen;
  Result.Items := nil;
  { copy the items one by one, so the two do not share an array }
  SetLength(Result.Items, Length(D.Items));
  for I := 0 to High(D.Items) do
    Result.Items[I] := D.Items[I];
end;

// ---- Counter additions (Double) --------------------------------------------------

procedure CounterKeepPositiveD(var C: TCounterD);
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  I: Integer;
  ToDel: TDoubleArray;
begin
  HashMapKeys(C.Map, KB);
  HashMapValues(C.Map, Vals);
  { collect first, as the map must not change while it is being read }
  ToDel := nil;
  for I := 0 to High(KB) do
    if not (Vals[I] > 0) then
    begin
      SetLength(ToDel, Length(ToDel) + 1);
      ToDel[High(ToDel)] := DoubleFromKeyBytes(KB[I]);
    end;
  { now delete them }
  for I := 0 to High(ToDel) do
    HashMapDelete(C.Map, DoubleKeyBytes(ToDel[I]));
end;

function CounterPosD(const C: TCounterD): TCounterD;
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  I: Integer;
begin
  Result := NewCounterD;
  HashMapKeys(C.Map, KB);
  HashMapValues(C.Map, Vals);
  for I := 0 to High(KB) do
    { zeros and negative counts are left out }
    if Vals[I] > 0 then
      HashMapPutDouble(Result.Map, DoubleFromKeyBytes(KB[I]), Vals[I]);
end;

function CounterNegD(const C: TCounterD): TCounterD;
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  I: Integer;
begin
  Result := NewCounterD;
  HashMapKeys(C.Map, KB);
  HashMapValues(C.Map, Vals);
  for I := 0 to High(KB) do
    { only negative counts are positive after the change of sign }
    if Vals[I] < 0 then
      HashMapPutDouble(Result.Map, DoubleFromKeyBytes(KB[I]), -Vals[I]);
end;

procedure CounterIAddD(var C: TCounterD; const Other: TCounterD);
var
  Keys: TDoubleArray;
  Counts: TInt64Array;
  I: Integer;
  Cur: Double;
begin
  CounterMostCommonAllD(Other, Keys, Counts);
  { add up, a missing count being 0 }
  for I := 0 to High(Keys) do
  begin
    if HashMapGetDouble(C.Map, Keys[I], Cur) then
      HashMapPutDouble(C.Map, Keys[I], Cur + Counts[I])
    else
      HashMapPutDouble(C.Map, Keys[I], Counts[I]);
  end;
  { the result keeps only positive counts }
  CounterKeepPositiveD(C);
end;

procedure CounterISubD(var C: TCounterD; const Other: TCounterD);
var
  Keys: TDoubleArray;
  Counts: TInt64Array;
  I: Integer;
  Cur: Double;
begin
  CounterMostCommonAllD(Other, Keys, Counts);
  { subtract, a missing count being 0 }
  for I := 0 to High(Keys) do
  begin
    if HashMapGetDouble(C.Map, Keys[I], Cur) then
      HashMapPutDouble(C.Map, Keys[I], Cur - Counts[I])
    else
      HashMapPutDouble(C.Map, Keys[I], -Counts[I]);
  end;
  CounterKeepPositiveD(C);
end;

procedure CounterIIorD(var C: TCounterD; const Other: TCounterD);
var
  Keys: TDoubleArray;
  Counts: TInt64Array;
  I: Integer;
  Cur: Double;
begin
  CounterMostCommonAllD(Other, Keys, Counts);
  for I := 0 to High(Keys) do
  begin
    { the larger of the two counts }
    if HashMapGetDouble(C.Map, Keys[I], Cur) then
    begin
      if Counts[I] > Cur then
        HashMapPutDouble(C.Map, Keys[I], Counts[I]);
    end
    else
      HashMapPutDouble(C.Map, Keys[I], Counts[I]);
  end;
  CounterKeepPositiveD(C);
end;

procedure CounterIIandD(var C: TCounterD; const Other: TCounterD);
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  I: Integer;
  Key, OV: Double;
begin
  HashMapKeys(C.Map, KB);
  HashMapValues(C.Map, Vals);
  for I := 0 to High(KB) do
  begin
    Key := DoubleFromKeyBytes(KB[I]);
    { a key that Other lacks counts as 0 and is dropped below }
    OV := CounterGetD(Other, Key);
    if OV < Vals[I] then
      HashMapPutDouble(C.Map, Key, OV)
    else
      HashMapPutDouble(C.Map, Key, Vals[I]);
  end;
  CounterKeepPositiveD(C);
end;

function CounterCmpAllD(const A, B: TCounterD; Mode: Integer): Boolean;
{ Mode: 0 eq, 1 le, 2 ge. Missing counts read as 0 (transliteration
  of the __eq__/__le__/__ge__ generators over both counters). }
var
  AK, BK: TDoubleArray;
  CA, CB: TInt64Array;
  I, J: Integer;
  VA, VB: Double;
  Found: Boolean;

  procedure Cmp(V1, V2: Double);
  begin
    { one failed comparison makes the whole answer False }
    if Mode = 0 then
      Result := Result and (V1 = V2)
    else if Mode = 1 then
      Result := Result and (V1 <= V2)
    else
      Result := Result and (V1 >= V2);
  end;

begin
  Result := True;
  CounterMostCommonAllD(A, AK, CA);
  CounterMostCommonAllD(B, BK, CB);
  { all keys of A }
  for I := 0 to High(AK) do
  begin
    VA := CounterGetD(A, AK[I]);
    VB := CounterGetD(B, AK[I]);
    Cmp(VA, VB);
  end;
  { and the keys that only B has }
  for I := 0 to High(BK) do
  begin
    Found := False;
    for J := 0 to High(AK) do
      if AK[J] = BK[I] then
        Found := True;
    if not Found then
    begin
      VA := CounterGetD(A, BK[I]);
      VB := CounterGetD(B, BK[I]);
      Cmp(VA, VB);
    end;
  end;
end;

function CounterEqD(const A, B: TCounterD): Boolean;
begin
  Result := CounterCmpAllD(A, B, 0);
end;

function CounterLeD(const A, B: TCounterD): Boolean;
begin
  Result := CounterCmpAllD(A, B, 1);
end;

function CounterLtD(const A, B: TCounterD): Boolean;
begin
  { less in at least one count and more in none }
  Result := CounterLeD(A, B) and not CounterEqD(A, B);
end;

function CounterGeD(const A, B: TCounterD): Boolean;
begin
  Result := CounterCmpAllD(A, B, 2);
end;

function CounterGtD(const A, B: TCounterD): Boolean;
begin
  Result := CounterGeD(A, B) and not CounterEqD(A, B);
end;

procedure CounterUpdateMapD(var C: TCounterD; const M: THashMap);
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  I: Integer;
  Key, Cur: Double;
begin
  { the counts of the map are added to those of the counter }
  HashMapKeys(M, KB);
  HashMapValues(M, Vals);
  for I := 0 to High(KB) do
  begin
    Key := DoubleFromKeyBytes(KB[I]);
    if HashMapGetDouble(C.Map, Key, Cur) then
      HashMapPutDouble(C.Map, Key, Cur + Vals[I])
    else
      HashMapPutDouble(C.Map, Key, Vals[I]);
  end;
end;

procedure CounterDelD(var C: TCounterD; V: Double);
begin
  { a missing key is no error, unlike with a dict }
  HashMapDelete(C.Map, DoubleKeyBytes(V));
end;

procedure CounterFromKeysD;
begin
  raise ECollectionsError.Create(
    'Counter.fromkeys() is undefined.  Use Counter(iterable) instead.');
end;

function CounterReprD(const C: TCounterD): string;
var
  Keys: TDoubleArray;
  Counts: TInt64Array;
  I: Integer;
begin
  { an empty counter has no braces }
  if HashMapCount(C.Map) = 0 then
    Exit('Counter()');
  { the largest count first, as in Python }
  CounterMostCommonAllD(C, Keys, Counts);
  Result := 'Counter({';
  for I := 0 to High(Keys) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + NumRepr(Keys[I]) + ': ' + IntToStr(Counts[I]);
  end;
  Result := Result + '})';
end;

// ---- Counter additions (string keys) -------------------------------------------

procedure CounterSubtractFromS(var C: TCounterS;
  const A: array of string);
var
  I: Integer;
  Cur: Double;
begin
  for I := 0 to High(A) do
  begin
    { a missing key goes from 0 to -1 }
    if HashMapGetString(C.Map, A[I], Cur) then
      HashMapPutString(C.Map, A[I], Cur - 1)
    else
      HashMapPutString(C.Map, A[I], -1);
  end;
end;

procedure CounterSetS(var C: TCounterS; const V: string; N: Integer);
begin
  HashMapPutString(C.Map, V, N);
end;

function CounterTotalS(const C: TCounterS): Int64;
var
  Vals: TDoubleArray;
  I: Integer;
begin
  HashMapValues(C.Map, Vals);
  Result := 0;
  for I := 0 to High(Vals) do
    Result := Result + System.Trunc(Vals[I]);
end;

procedure CounterUpdateMapS(var C: TCounterS; const M: THashMap);
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  I: Integer;
  Key: string;
  Cur: Double;
begin
  { the counts of the map are added to those of the counter }
  HashMapKeys(M, KB);
  HashMapValues(M, Vals);
  for I := 0 to High(KB) do
  begin
    Key := StrFromKeyBytes(KB[I]);
    if HashMapGetString(C.Map, Key, Cur) then
      HashMapPutString(C.Map, Key, Cur + Vals[I])
    else
      HashMapPutString(C.Map, Key, Vals[I]);
  end;
end;

procedure CounterDelS(var C: TCounterS; const V: string);
begin
  { a missing key is no error, unlike with a dict }
  HashMapDelete(C.Map, StringKeyBytes(V));
end;

function CounterCombineS(const A, B: TCounterS; Op: Integer): TCounterS;
var
  KeysA, KeysB: TStringArray;
  CountsA, CountsB: TInt64Array;
  I, J: Integer;
  Found: Boolean;
  VA, VB, VR: Int64;
begin
  Result := NewCounterS;
  CounterRankedS(A, KeysA, CountsA);
  CounterRankedS(B, KeysB, CountsB);
  { first the keys of A, with their partner in B if there is one }
  for I := 0 to High(KeysA) do
  begin
    VA := CountsA[I];
    VB := 0;
    Found := False;
    for J := 0 to High(KeysB) do
      if KeysB[J] = KeysA[I] then
      begin
        VB := CountsB[J];
        Found := True;
      end;
    { 0 adds, 1 subtracts, 2 takes the larger and 3 the smaller count }
    case Op of
      0: VR := VA + VB;
      1: VR := VA - VB;
      2: if VA > VB then VR := VA else VR := VB;
      else
        if VA < VB then VR := VA else VR := VB;
    end;
    { only positive counts survive }
    if VR > 0 then
      CounterSetS(Result, KeysA[I], Integer(VR));
  end;
  { then the keys that only B has; A counts as 0 for them }
  for I := 0 to High(KeysB) do
  begin
    Found := False;
    for J := 0 to High(KeysA) do
      if KeysA[J] = KeysB[I] then
        Found := True;
    if not Found then
    begin
      VB := CountsB[I];
      case Op of
        0: VR := VB;
        1: VR := -VB;
        2: VR := VB;
        else
          VR := 0;
      end;
      if VR > 0 then
        CounterSetS(Result, KeysB[I], Integer(VR));
    end;
  end;
end;

function CounterAddOpS(const A, B: TCounterS): TCounterS;
begin
  Result := CounterCombineS(A, B, 0);
end;

function CounterSubOpS(const A, B: TCounterS): TCounterS;
begin
  Result := CounterCombineS(A, B, 1);
end;

function CounterMaxOpS(const A, B: TCounterS): TCounterS;
begin
  Result := CounterCombineS(A, B, 2);
end;

function CounterMinOpS(const A, B: TCounterS): TCounterS;
begin
  Result := CounterCombineS(A, B, 3);
end;

function CounterPosS(const C: TCounterS): TCounterS;
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  I: Integer;
begin
  Result := NewCounterS;
  HashMapKeys(C.Map, KB);
  HashMapValues(C.Map, Vals);
  { zeros and negative counts are left out }
  for I := 0 to High(KB) do
    if Vals[I] > 0 then
      HashMapPutString(Result.Map, StrFromKeyBytes(KB[I]), Vals[I]);
end;

function CounterNegS(const C: TCounterS): TCounterS;
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  I: Integer;
begin
  Result := NewCounterS;
  HashMapKeys(C.Map, KB);
  HashMapValues(C.Map, Vals);
  { only negative counts are positive after the change of sign }
  for I := 0 to High(KB) do
    if Vals[I] < 0 then
      HashMapPutString(Result.Map, StrFromKeyBytes(KB[I]), -Vals[I]);
end;

procedure CounterKeepPositiveS(var C: TCounterS);
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  I: Integer;
  ToDel: TStringArray;
begin
  HashMapKeys(C.Map, KB);
  HashMapValues(C.Map, Vals);
  { collect first, as the map must not change while it is being read }
  ToDel := nil;
  for I := 0 to High(KB) do
    if not (Vals[I] > 0) then
    begin
      SetLength(ToDel, Length(ToDel) + 1);
      ToDel[High(ToDel)] := StrFromKeyBytes(KB[I]);
    end;
  { now delete them }
  for I := 0 to High(ToDel) do
    HashMapDelete(C.Map, StringKeyBytes(ToDel[I]));
end;

procedure CounterIAddS(var C: TCounterS; const Other: TCounterS);
var
  Keys: TStringArray;
  Counts: TInt64Array;
  I: Integer;
  Cur: Double;
begin
  CounterRankedS(Other, Keys, Counts);
  { add up, a missing count being 0 }
  for I := 0 to High(Keys) do
  begin
    if HashMapGetString(C.Map, Keys[I], Cur) then
      HashMapPutString(C.Map, Keys[I], Cur + Counts[I])
    else
      HashMapPutString(C.Map, Keys[I], Counts[I]);
  end;
  { the result keeps only positive counts }
  CounterKeepPositiveS(C);
end;

procedure CounterISubS(var C: TCounterS; const Other: TCounterS);
var
  Keys: TStringArray;
  Counts: TInt64Array;
  I: Integer;
  Cur: Double;
begin
  CounterRankedS(Other, Keys, Counts);
  { subtract, a missing count being 0 }
  for I := 0 to High(Keys) do
  begin
    if HashMapGetString(C.Map, Keys[I], Cur) then
      HashMapPutString(C.Map, Keys[I], Cur - Counts[I])
    else
      HashMapPutString(C.Map, Keys[I], -Counts[I]);
  end;
  CounterKeepPositiveS(C);
end;

procedure CounterIIorS(var C: TCounterS; const Other: TCounterS);
var
  Keys: TStringArray;
  Counts: TInt64Array;
  I: Integer;
  Cur: Double;
begin
  CounterRankedS(Other, Keys, Counts);
  for I := 0 to High(Keys) do
  begin
    { the larger of the two counts }
    if HashMapGetString(C.Map, Keys[I], Cur) then
    begin
      if Counts[I] > Cur then
        HashMapPutString(C.Map, Keys[I], Counts[I]);
    end
    else
      HashMapPutString(C.Map, Keys[I], Counts[I]);
  end;
  CounterKeepPositiveS(C);
end;

procedure CounterIIandS(var C: TCounterS; const Other: TCounterS);
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  I: Integer;
  Key: string;
  OV: Double;
begin
  HashMapKeys(C.Map, KB);
  HashMapValues(C.Map, Vals);
  for I := 0 to High(KB) do
  begin
    Key := StrFromKeyBytes(KB[I]);
    { a key that Other lacks counts as 0 and is dropped below }
    OV := CounterGetS(Other, Key);
    if OV < Vals[I] then
      HashMapPutString(C.Map, Key, OV)
    else
      HashMapPutString(C.Map, Key, Vals[I]);
  end;
  CounterKeepPositiveS(C);
end;

function CounterCmpAllS(const A, B: TCounterS; Mode: Integer): Boolean;
var
  AK, BK: TStringArray;
  CA, CB: TInt64Array;
  I, J: Integer;
  VA, VB: Double;
  Found: Boolean;

  procedure CmpS(V1, V2: Double);
  begin
    { 0 equal, 1 less or equal, 2 greater or equal }
    if Mode = 0 then
      Result := Result and (V1 = V2)
    else if Mode = 1 then
      Result := Result and (V1 <= V2)
    else
      Result := Result and (V1 >= V2);
  end;

begin
  Result := True;
  CounterRankedS(A, AK, CA);
  CounterRankedS(B, BK, CB);
  { all keys of A }
  for I := 0 to High(AK) do
  begin
    VA := CounterGetS(A, AK[I]);
    VB := CounterGetS(B, AK[I]);
    CmpS(VA, VB);
  end;
  { and the keys that only B has }
  for I := 0 to High(BK) do
  begin
    Found := False;
    for J := 0 to High(AK) do
      if AK[J] = BK[I] then
        Found := True;
    if not Found then
    begin
      VA := CounterGetS(A, BK[I]);
      VB := CounterGetS(B, BK[I]);
      CmpS(VA, VB);
    end;
  end;
end;

function CounterEqS(const A, B: TCounterS): Boolean;
begin
  Result := CounterCmpAllS(A, B, 0);
end;

function CounterLeS(const A, B: TCounterS): Boolean;
begin
  Result := CounterCmpAllS(A, B, 1);
end;

function CounterLtS(const A, B: TCounterS): Boolean;
begin
  { less in at least one count and more in none }
  Result := CounterLeS(A, B) and not CounterEqS(A, B);
end;

function CounterGeS(const A, B: TCounterS): Boolean;
begin
  Result := CounterCmpAllS(A, B, 2);
end;

function CounterGtS(const A, B: TCounterS): Boolean;
begin
  Result := CounterGeS(A, B) and not CounterEqS(A, B);
end;

procedure CounterFromKeysS;
begin
  raise ECollectionsError.Create(
    'Counter.fromkeys() is undefined.  Use Counter(iterable) instead.');
end;

function CounterReprS(const C: TCounterS): string;
var
  Keys: TStringArray;
  Counts: TInt64Array;
  I: Integer;
begin
  { an empty counter has no braces }
  if HashMapCount(C.Map) = 0 then
    Exit('Counter()');
  CounterRankedS(C, Keys, Counts);
  Result := 'Counter({';
  for I := 0 to High(Keys) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + PyReprStr(Keys[I]) + ': ' +
      IntToStr(Counts[I]);
  end;
  Result := Result + '})';
end;

// ---- defaultdict (string keys) --------------------------------------------------

function NewDefaultDictS(Factory: TFactoryFuncS): TDefaultDictS;
begin
  { two lists side by side, in order of insertion }
  Result.Keys := nil;
  Result.Values := nil;
  Result.Factory := Factory;
end;

function DDIdxOf(const D: TDefaultDictS; const Key: string): Integer;
var
  I: Integer;
begin
  { a plain search from the front }
  Result := -1;
  for I := 0 to High(D.Keys) do
    if D.Keys[I] = Key then
      Exit(I);
end;

function DefaultDictGetS(var D: TDefaultDictS;
  const Key: string): string;
var
  Idx: Integer;
begin
  Idx := DDIdxOf(D, Key);
  { a key that exists needs no factory }
  if Idx >= 0 then
    Exit(D.Values[Idx]);
  { without a factory a missing key gets an empty string }
  if Assigned(D.Factory) then
    Result := D.Factory()
  else
    Result := '';
  { as in Python, reading a missing key stores it }
  SetLength(D.Keys, Length(D.Keys) + 1);
  SetLength(D.Values, Length(D.Values) + 1);
  D.Keys[High(D.Keys)] := Key;
  D.Values[High(D.Values)] := Result;
end;

procedure DefaultDictSetS(var D: TDefaultDictS; const Key: string;
  const Value: string);
var
  Idx: Integer;
begin
  Idx := DDIdxOf(D, Key);
  { replace a value in its place }
  if Idx >= 0 then
  begin
    D.Values[Idx] := Value;
    Exit;
  end;
  { a new key goes to the end }
  SetLength(D.Keys, Length(D.Keys) + 1);
  SetLength(D.Values, Length(D.Values) + 1);
  D.Keys[High(D.Keys)] := Key;
  D.Values[High(D.Values)] := Value;
end;

// ---- ChainMap (string keys) -------------------------------------------------------

function NewChainMapS(const First: THashMap): TChainMapS;
begin
  Result.Maps := nil;
  { a chain always has at least one map }
  SetLength(Result.Maps, 1);
  Result.Maps[0] := First;
end;

function NewChainMapSEmpty: TChainMapS;
var
  M: THashMap;
begin
  HashMapInit(M);
  Result := NewChainMapS(M);
end;

procedure ChainMapSNewChild(var C: TChainMapS; const M: THashMap);
var
  I: Integer;
begin
  SetLength(C.Maps, Length(C.Maps) + 1);
  { the new map goes to the front, so it is searched first }
  for I := High(C.Maps) downto 1 do
    C.Maps[I] := C.Maps[I - 1];
  C.Maps[0] := M;
end;

procedure ChainMapSNewChildEmpty(var C: TChainMapS);
var
  M: THashMap;
begin
  HashMapInit(M);
  ChainMapSNewChild(C, M);
end;

function ChainMapSParents(const C: TChainMapS): TChainMapS;
var
  I: Integer;
begin
  Result.Maps := nil;
  { with one map only, the parents are a chain with one empty map }
  if Length(C.Maps) <= 1 then
  begin
    Result := NewChainMapSEmpty;
    Exit;
  end;
  SetLength(Result.Maps, Length(C.Maps) - 1);
  { all maps but the first }
  for I := 1 to High(C.Maps) do
    Result.Maps[I - 1] := C.Maps[I];
end;

function ChainMapGetS(const C: TChainMapS; const Key: string;
  out Value: Double): Boolean;
var
  I: Integer;
begin
  Result := False;
  Value := 0.0;
  { the first map that has the key wins }
  for I := 0 to High(C.Maps) do
    if HashMapGetString(C.Maps[I], Key, Value) then
      Exit(True);
end;

procedure ChainMapPutS(var C: TChainMapS; const Key: string;
  Value: Double);
begin
  { writing only ever touches the first map }
  if Length(C.Maps) = 0 then
    raise ECollectionsError.Create('chain map has no maps');
  HashMapPutString(C.Maps[0], Key, Value);
end;

function ChainMapContainsS(const C: TChainMapS;
  const Key: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(C.Maps) do
    if HashMapContains(C.Maps[I], StringKeyBytes(Key)) then
      Exit(True);
end;

procedure ChainMapKeysS(const C: TChainMapS; out Keys: TStringArray);
{ Transliteration of ChainMap.__iter__: fold maps reversed(self.maps)
  into one dict - key order follows that fold. }
var
  I, J: Integer;
  KB: TBytesArray;
  Key: string;
begin
  Keys := nil;
  for I := High(C.Maps) downto 0 do
  begin
    HashMapKeys(C.Maps[I], KB);
    for J := 0 to High(KB) do
    begin
      Key := StrFromKeyBytes(KB[J]);
      { a key that several maps have is listed once }
      if not ContainsStr(Keys, Key) then
      begin
        SetLength(Keys, Length(Keys) + 1);
        Keys[High(Keys)] := Key;
      end;
    end;
  end;
end;

function ChainMapLenS(const C: TChainMapS): Integer;
var
  Keys: TStringArray;
begin
  ChainMapKeysS(C, Keys);
  Result := Length(Keys);
end;

procedure ChainMapDeleteS(var C: TChainMapS; const Key: string);
begin
  { only the first map is searched, as in Python }
  if (Length(C.Maps) = 0) or
    not HashMapDelete(C.Maps[0], StringKeyBytes(Key)) then
    raise ECollectionsError.Create(Format(
      'Key not found in the first mapping: %s',
      [PyReprStr(Key)]));
end;

procedure ChainMapPopItemS(var C: TChainMapS; out Key: string;
  out Value: Double);
var
  KB: TBytesArray;
begin
  Key := '';
  Value := 0.0;
  if Length(C.Maps) = 0 then
    raise ECollectionsError.Create('No keys found in the first mapping.');
  HashMapKeys(C.Maps[0], KB);
  if Length(KB) = 0 then
    raise ECollectionsError.Create('No keys found in the first mapping.');
  { dict.popitem() removes the last-inserted item (LIFO) }
  Key := StrFromKeyBytes(KB[High(KB)]);
  HashMapGetString(C.Maps[0], Key, Value);
  HashMapDelete(C.Maps[0], StringKeyBytes(Key));
end;

function ChainMapPopS(var C: TChainMapS; const Key: string;
  out Value: Double): Boolean;
begin
  { only the first map is searched }
  if (Length(C.Maps) > 0) and
    HashMapGetString(C.Maps[0], Key, Value) then
  begin
    HashMapDelete(C.Maps[0], StringKeyBytes(Key));
    Exit(True);
  end;
  { a Boolean result is never False here: a missing key raises }
  Value := 0.0;
  raise ECollectionsError.Create(Format(
    'Key not found in the first mapping: %s',
    [PyReprStr(Key)]));
end;

procedure ChainMapClearS(var C: TChainMapS);
begin
  { the other maps stay as they are }
  if Length(C.Maps) > 0 then
    HashMapClear(C.Maps[0]);
end;

function ChainMapFromKeysS(const Keys: TStringArray;
  Value: Double): TChainMapS;
var
  M: THashMap;
  I: Integer;
begin
  HashMapInit(M);
  for I := 0 to High(Keys) do
    HashMapPutString(M, Keys[I], Value);
  Result := NewChainMapS(M);
end;

function ChainMapReprS(const C: TChainMapS): string;
var
  I: Integer;
begin
  Result := 'ChainMap(';
  { the maps in the order in which they are searched }
  for I := 0 to High(C.Maps) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + MapReprS(C.Maps[I]);
  end;
  Result := Result + ')';
end;

// ---- UserDict ---------------------------------------------------------------------

function NewUserDict: TUserDict;
begin
  { set every field, as the result may hold chance values }
  Result.Data.Keys := nil;
  Result.Data.Values := nil;
  Result.Data.Used := nil;
  Result.Data.Tomb := nil;
  Result.Data.Order := nil;
  Result.Data.Count := 0;
  Result.Data.TombCount := 0;
  Result.Data.HashFunc := nil;
  Result.Data.EqualFunc := nil;
  HashMapInit(Result.Data);
end;

function UserDictFromMap(const M: THashMap): TUserDict;
begin
  { set every field, then copy, so that the two share nothing }
  Result.Data.Keys := nil;
  Result.Data.Values := nil;
  Result.Data.Used := nil;
  Result.Data.Tomb := nil;
  Result.Data.Order := nil;
  Result.Data.Count := 0;
  Result.Data.TombCount := 0;
  Result.Data.HashFunc := nil;
  Result.Data.EqualFunc := nil;
  MapCopyEntries(Result.Data, M);
end;

function UserDictLen(const U: TUserDict): Integer;
begin
  Result := HashMapCount(U.Data);
end;

function UserDictContains(const U: TUserDict;
  const Key: string): Boolean;
begin
  Result := HashMapContains(U.Data, StringKeyBytes(Key));
end;

function UserDictGetItem(const U: TUserDict;
  const Key: string): Double;
begin
  if not HashMapGetString(U.Data, Key, Result) then
    { Python's KeyError shows the key only }
    raise ECollectionsError.Create(PyReprStr(Key));
end;

function UserDictGet(const U: TUserDict; const Key: string;
  Default: Double): Double;
begin
  if not HashMapGetString(U.Data, Key, Result) then
    Result := Default;
end;

procedure UserDictSet(var U: TUserDict; const Key: string;
  Value: Double);
begin
  HashMapPutString(U.Data, Key, Value);
end;

procedure UserDictDel(var U: TUserDict; const Key: string);
begin
  if not HashMapDelete(U.Data, StringKeyBytes(Key)) then
    raise ECollectionsError.Create(PyReprStr(Key));
end;

procedure UserDictKeys(const U: TUserDict; out Keys: TStringArray);
var
  KB: TBytesArray;
  I: Integer;
begin
  HashMapKeys(U.Data, KB);
  Keys := nil;
  SetLength(Keys, Length(KB));
  for I := 0 to High(KB) do
    Keys[I] := StrFromKeyBytes(KB[I]);
end;

function UserDictPop(var U: TUserDict; const Key: string;
  out Value: Double): Boolean;
begin
  { a missing key is reported through the result, not by an exception }
  Result := HashMapGetString(U.Data, Key, Value);
  if Result then
    HashMapDelete(U.Data, StringKeyBytes(Key))
  else
    Value := 0.0;
end;

function UserDictPopDefault(var U: TUserDict; const Key: string;
  Default: Double; out Value: Double): Boolean;
begin
  Result := UserDictPop(U, Key, Value);
  if not Result then
    Value := Default;
end;

procedure UserDictPopItem(var U: TUserDict; out Key: string;
  out Value: Double);
var
  KB: TBytesArray;
begin
  Key := '';
  Value := 0.0;
  HashMapKeys(U.Data, KB);
  if Length(KB) = 0 then
    { Python's KeyError has no text here either }
    raise ECollectionsError.Create('');
  { MutableMapping.popitem() removes the first item }
  Key := StrFromKeyBytes(KB[0]);
  HashMapGetString(U.Data, Key, Value);
  HashMapDelete(U.Data, StringKeyBytes(Key));
end;

function UserDictSetDefault(var U: TUserDict; const Key: string;
  Value: Double): Double;
begin
  { a value that exists is kept }
  if HashMapGetString(U.Data, Key, Result) then
    Exit;
  Result := Value;
  HashMapPutString(U.Data, Key, Value);
end;

procedure UserDictUpdateMap(var U: TUserDict; const M: THashMap);
var
  KB: TBytesArray;
  Vals: TDoubleArray;
  I: Integer;
begin
  HashMapKeys(M, KB);
  HashMapValues(M, Vals);
  for I := 0 to High(KB) do
    { values of the map replace those that exist }
    HashMapPutString(U.Data, StrFromKeyBytes(KB[I]), Vals[I]);
end;

procedure UserDictUpdatePairs(var U: TUserDict;
  const Keys: TStringArray; const Values: TDoubleArray);
var
  I: Integer;
begin
  { each key needs its value }
  if Length(Keys) <> Length(Values) then
    raise ECollectionsError.Create('update pairs length mismatch');
  for I := 0 to High(Keys) do
    HashMapPutString(U.Data, Keys[I], Values[I]);
end;

procedure UserDictClear(var U: TUserDict);
begin
  HashMapClear(U.Data);
end;

function UserDictCopy(const U: TUserDict): TUserDict;
begin
  { set every field, then copy, so that the two share nothing }
  Result.Data.Keys := nil;
  Result.Data.Values := nil;
  Result.Data.Used := nil;
  Result.Data.Tomb := nil;
  Result.Data.Order := nil;
  Result.Data.Count := 0;
  Result.Data.TombCount := 0;
  Result.Data.HashFunc := nil;
  Result.Data.EqualFunc := nil;
  MapCopyEntries(Result.Data, U.Data);
end;

function UserDictFromKeys(const Keys: TStringArray;
  Value: Double): TUserDict;
var
  I: Integer;
begin
  Result := NewUserDict;
  for I := 0 to High(Keys) do
    HashMapPutString(Result.Data, Keys[I], Value);
end;

function UserDictOr(const A, B: TUserDict): TUserDict;
begin
  { B wins for keys that both have }
  Result := UserDictCopy(A);
  UserDictUpdateMap(Result, B.Data);
end;

procedure UserDictIOr(var A: TUserDict; const B: TUserDict);
begin
  UserDictUpdateMap(A, B.Data);
end;

function UserDictEq(const A, B: TUserDict): Boolean;
var
  Keys: TStringArray;
  I: Integer;
  VA, VB: Double;
begin
  Result := False;
  { the same number of keys, so checking those of A is enough }
  if UserDictLen(A) <> UserDictLen(B) then
    Exit;
  UserDictKeys(A, Keys);
  for I := 0 to High(Keys) do
  begin
    { the order of the keys does not matter }
    if not HashMapGetString(B.Data, Keys[I], VB) then
      Exit;
    HashMapGetString(A.Data, Keys[I], VA);
    if VA <> VB then
      Exit;
  end;
  Result := True;
end;

function UserDictRepr(const U: TUserDict): string;
begin
  Result := MapReprS(U.Data);
end;

// ---- UserList ---------------------------------------------------------------------

function NewUserList(const A: array of Double): TUserList;
var
  I: Integer;
begin
  Result.Data := nil;
  { a copy, so the list is independent of the array given }
  SetLength(Result.Data, Length(A));
  for I := 0 to High(A) do
    Result.Data[I] := A[I];
end;

function UserListLen(const L: TUserList): Integer;
begin
  Result := Length(L.Data);
end;

function ULNormIndex(const L: TUserList; Index: Integer;
  const ErrMsg: string): Integer;
begin
  Result := Index;
  { a negative index counts from the end }
  if Result < 0 then
    Result := Result + Length(L.Data);
  if (Result < 0) or (Result > High(L.Data)) then
    raise ECollectionsError.Create(ErrMsg);
end;

function UserListGet(const L: TUserList; Index: Integer): Double;
begin
  Result := L.Data[ULNormIndex(L, Index, 'list index out of range')];
end;

procedure UserListSet(var L: TUserList; Index: Integer; V: Double);
begin
  L.Data[ULNormIndex(L, Index,
    'list assignment index out of range')] := V;
end;

procedure UserListDel(var L: TUserList; Index: Integer);
var
  Idx, I: Integer;
begin
  Idx := ULNormIndex(L, Index, 'list assignment index out of range');
  { close the gap }
  for I := Idx to Length(L.Data) - 2 do
    L.Data[I] := L.Data[I + 1];
  SetLength(L.Data, Length(L.Data) - 1);
end;

function UserListSlice(const L: TUserList; Start, Stop: Integer;
  Step: Integer = 1): TUserList;
var
  Idx: TIntArray;
  I: Integer;
begin
  { the places first, then the items at them }
  Idx := SliceIndices(Length(L.Data), Start, Stop, Step, True, True);
  Result.Data := nil;
  SetLength(Result.Data, Length(Idx));
  for I := 0 to High(Idx) do
    Result.Data[I] := L.Data[Idx[I]];
end;

procedure UserListAppend(var L: TUserList; V: Double);
begin
  SetLength(L.Data, Length(L.Data) + 1);
  L.Data[High(L.Data)] := V;
end;

procedure UserListInsert(var L: TUserList; Index: Integer; V: Double);
var
  Idx, I: Integer;
begin
  Idx := Index;
  { out of range goes to the nearest end }
  if Idx < 0 then
    Idx := Idx + Length(L.Data);
  if Idx < 0 then
    Idx := 0;
  if Idx > Length(L.Data) then
    Idx := Length(L.Data);
  SetLength(L.Data, Length(L.Data) + 1);
  { make room at Idx, starting at the end }
  for I := High(L.Data) downto Idx + 1 do
    L.Data[I] := L.Data[I - 1];
  L.Data[Idx] := V;
end;

function UserListPop(var L: TUserList; Index: Integer = -1): Double;
var
  Idx: Integer;
begin
  { an empty list has its own message }
  if Length(L.Data) = 0 then
    raise ECollectionsError.Create('pop from empty list');
  Idx := ULNormIndex(L, Index, 'pop index out of range');
  Result := L.Data[Idx];
  UserListDel(L, Idx);
end;

procedure UserListRemove(var L: TUserList; V: Double);
var
  I: Integer;
begin
  { the first match only }
  for I := 0 to High(L.Data) do
    if L.Data[I] = V then
    begin
      UserListDel(L, I);
      Exit;
    end;
  raise ECollectionsError.Create('list.remove(x): x not in list');
end;

procedure UserListClear(var L: TUserList);
begin
  L.Data := nil;
end;

function UserListCopy(const L: TUserList): TUserList;
begin
  { a real copy; assigning the record alone would share the array }
  Result.Data := nil;
  SetLength(Result.Data, Length(L.Data));
  if Length(L.Data) > 0 then
    Move(L.Data[0], Result.Data[0], Length(L.Data) * SizeOf(Double));
end;

function UserListCount(const L: TUserList; V: Double): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(L.Data) do
    if L.Data[I] = V then
      Inc(Result);
end;

function UserListIndexRange(const L: TUserList; V: Double;
  Start, Stop: Integer): Integer;
var
  Lo, Hi, I: Integer;
begin
  { the range is brought within the list, never an error }
  NormRange(Length(L.Data), Start, Stop, Lo, Hi);
  for I := Lo to Hi - 1 do
    if L.Data[I] = V then
      Exit(I);
  raise ECollectionsError.Create(
    Format('%s is not in list', [NumRepr(V)]));
end;

function UserListIndex(const L: TUserList; V: Double): Integer;
begin
  Result := UserListIndexRange(L, V, 0, Length(L.Data));
end;

procedure UserListReverse(var L: TUserList);
var
  I, J: Integer;
  Tmp: Double;
begin
  I := 0;
  J := High(L.Data);
  { swap from both ends towards the middle }
  while I < J do
  begin
    Tmp := L.Data[I];
    L.Data[I] := L.Data[J];
    L.Data[J] := Tmp;
    Inc(I);
    Dec(J);
  end;
end;

procedure UserListSort(var L: TUserList; Reverse: Boolean = False);
var
  I, J: Integer;
  Tmp: Double;
  NeedSwap: Boolean;
begin
  { insertion sort }
  for I := 1 to High(L.Data) do
  begin
    Tmp := L.Data[I];
    J := I - 1;
    while J >= 0 do
    begin
      { a strict comparison leaves equal items in their order }
      if Reverse then
        NeedSwap := L.Data[J] < Tmp
      else
        NeedSwap := L.Data[J] > Tmp;
      if not NeedSwap then
        Break;
      L.Data[J + 1] := L.Data[J];
      Dec(J);
    end;
    L.Data[J + 1] := Tmp;
  end;
end;

procedure UserListExtend(var L: TUserList;
  const A: array of Double);
var
  I: Integer;
begin
  for I := 0 to High(A) do
    UserListAppend(L, A[I]);
end;

function UserListAdd(const A, B: TUserList): TUserList;
var
  I: Integer;
begin
  Result.Data := nil;
  SetLength(Result.Data, Length(A.Data) + Length(B.Data));
  for I := 0 to High(A.Data) do
    Result.Data[I] := A.Data[I];
  for I := 0 to High(B.Data) do
    Result.Data[Length(A.Data) + I] := B.Data[I];
end;

function UserListMul(const L: TUserList; N: Integer): TUserList;
var
  I, R: Integer;
begin
  Result.Data := nil;
  { 0 or a negative number gives an empty list }
  if N <= 0 then
    Exit;
  SetLength(Result.Data, Length(L.Data) * N);
  { the whole list N times, one behind the other }
  for R := 0 to N - 1 do
    for I := 0 to High(L.Data) do
      Result.Data[R * Length(L.Data) + I] := L.Data[I];
end;

function UserListIAdd(var L: TUserList;
  const A: array of Double): TUserList;
begin
  UserListExtend(L, A);
  Result := L;
end;

function UserListIMul(var L: TUserList; N: Integer): TUserList;
begin
  L := UserListMul(L, N);
  Result := L;
end;

function UserListCompare(const A, B: TUserList): Integer;
var
  I, M: Integer;
begin
  M := Length(A.Data);
  if Length(B.Data) < M then
    M := Length(B.Data);
  { the first difference decides }
  for I := 0 to M - 1 do
  begin
    if A.Data[I] < B.Data[I] then
      Exit(-1);
    if A.Data[I] > B.Data[I] then
      Exit(1);
  end;
  { otherwise the shorter list is the smaller one }
  if Length(A.Data) < Length(B.Data) then
    Exit(-1);
  if Length(A.Data) > Length(B.Data) then
    Exit(1);
  Result := 0;
end;

function UserListEq(const A, B: TUserList): Boolean;
begin
  Result := UserListCompare(A, B) = 0;
end;

function UserListRepr(const L: TUserList): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(L.Data) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + NumRepr(L.Data[I]);
  end;
  Result := Result + ']';
end;

function UserListContains(const L: TUserList; V: Double): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(L.Data) do
    if L.Data[I] = V then
      Exit(True);
end;

// ---- UserString -------------------------------------------------------------------

{ The methods are those of the unit PyStr. }

function NewUserString(const S: string): TUserString;
begin
  Result.Data := S;
end;

function UserStringLen(const U: TUserString): Integer;
begin
  Result := PyStr.Len(U.Data);
end;

function UserStringData(const U: TUserString): string;
begin
  Result := U.Data;
end;

function UserStringReprOf(const U: TUserString): string;
begin
  Result := PyReprStr(U.Data);
end;

function UserStringCompare(const U: TUserString;
  const S: string): Integer;
begin
  { the bytes of UTF-8 have the order of the characters }
  Result := CompareStr(U.Data, S);
end;

function UserStringEq(const U: TUserString;
  const S: string): Boolean;
begin
  Result := U.Data = S;
end;

function UserStringContains(const U: TUserString;
  const Sub: string): Boolean;
begin
  Result := PyStr.Find(U.Data, Sub) >= 0;
end;

function UserStringGetChar(const U: TUserString;
  Index: Integer): string;
begin
  try
    Result := PyStr.CharAt(U.Data, Index);
  except
    on E: EPyIndexError do
      raise ECollectionsError.Create(E.Message);
  end;
end;

function UserStringSlice(const U: TUserString; Start, Stop: Integer;
  Step: Integer = 1): TUserString;
var
  Chars: TStringArray;
  Idx: TIntArray;
  I: Integer;
begin
  Chars := PyStr.Chars(U.Data);
  { the places first, then the characters at them }
  Idx := SliceIndices(Length(Chars), Start, Stop, Step, True, True);
  Result.Data := '';
  for I := 0 to High(Idx) do
    Result.Data := Result.Data + Chars[Idx[I]];
end;

function UserStringAdd(const U: TUserString;
  const S: string): TUserString;
begin
  Result.Data := U.Data + S;
end;

function UserStringMul(const U: TUserString; N: Integer): TUserString;
var
  I: Integer;
begin
  Result.Data := '';
  { no pass at all for 0 or a negative N }
  for I := 1 to N do
    Result.Data := Result.Data + U.Data;
end;

function UserStringLower(const U: TUserString): string;
begin
  Result := PyStr.Lower(U.Data);
end;

function UserStringUpper(const U: TUserString): string;
begin
  Result := PyStr.Upper(U.Data);
end;

function UserStringSwapcase(const U: TUserString): string;
begin
  Result := PyStr.SwapCase(U.Data);
end;

function UserStringCapitalize(const U: TUserString): string;
begin
  Result := PyStr.Capitalize(U.Data);
end;

function UserStringTitle(const U: TUserString): string;
begin
  Result := PyStr.Title(U.Data);
end;

function UserStringCasefold(const U: TUserString): string;
begin
  Result := PyStr.CaseFold(U.Data);
end;

function UserStringTranslate(const U: TUserString;
  const Table: TStrTable): string;
begin
  Result := PyStr.Translate(U.Data, Table);
end;

function UserStringSplitLines(const U: TUserString;
  KeepEnds: Boolean = False): TStringArray;
begin
  Result := PyStr.SplitLines(U.Data, KeepEnds);
end;

function UserStringCenter(const U: TUserString; Width: Integer;
  Fill: string = ' '): string;
begin
  try
    Result := PyStr.Center(U.Data, Width, Fill);
  except
    on E: EPyTypeError do
      raise ECollectionsError.Create(E.Message);
  end;
end;

function UserStringLjust(const U: TUserString; Width: Integer;
  Fill: string = ' '): string;
begin
  try
    Result := PyStr.LJust(U.Data, Width, Fill);
  except
    on E: EPyTypeError do
      raise ECollectionsError.Create(E.Message);
  end;
end;

function UserStringRjust(const U: TUserString; Width: Integer;
  Fill: string = ' '): string;
begin
  try
    Result := PyStr.RJust(U.Data, Width, Fill);
  except
    on E: EPyTypeError do
      raise ECollectionsError.Create(E.Message);
  end;
end;

function UserStringZfill(const U: TUserString;
  Width: Integer): string;
begin
  Result := PyStr.ZFill(U.Data, Width);
end;

function UserStringCountRange(const U: TUserString;
  const Sub: string; Start, Stop: Integer): Integer;
begin
  Result := PyStr.Count(U.Data, Sub, Start, Stop);
end;

function UserStringCountSub(const U: TUserString;
  const Sub: string): Integer;
begin
  Result := PyStr.Count(U.Data, Sub);
end;

function UserStringFind(const U: TUserString;
  const Sub: string): Integer;
begin
  Result := PyStr.Find(U.Data, Sub);
end;

function UserStringRFind(const U: TUserString;
  const Sub: string): Integer;
begin
  Result := PyStr.RFind(U.Data, Sub);
end;

function UserStringIndexSub(const U: TUserString;
  const Sub: string): Integer;
begin
  Result := PyStr.Find(U.Data, Sub);
  if Result < 0 then
    raise ECollectionsError.Create('substring not found');
end;

function UserStringRIndexSub(const U: TUserString;
  const Sub: string): Integer;
begin
  Result := PyStr.RFind(U.Data, Sub);
  if Result < 0 then
    raise ECollectionsError.Create('substring not found');
end;

function UserStringStartswith(const U: TUserString;
  const Prefix: string): Boolean;
begin
  Result := PyStr.StartsWith(U.Data, Prefix);
end;

function UserStringStartswithAt(const U: TUserString;
  const Prefix: string; Start, Stop: Integer): Boolean;
begin
  Result := PyStr.StartsWith(U.Data, Prefix, Start, Stop);
end;

function UserStringStartswithAny(const U: TUserString;
  const Prefixes: TStringArray): Boolean;
begin
  Result := PyStr.StartsWith(U.Data, Prefixes);
end;

function UserStringEndswith(const U: TUserString;
  const Suffix: string): Boolean;
begin
  Result := PyStr.EndsWith(U.Data, Suffix);
end;

function UserStringEndswithAt(const U: TUserString;
  const Suffix: string; Start, Stop: Integer): Boolean;
begin
  Result := PyStr.EndsWith(U.Data, Suffix, Start, Stop);
end;

{ Chars = '' is strip() without an argument }
function UserStringStrip(const U: TUserString;
  const Chars: string = ''): string;
begin
  if Chars = '' then
    Result := PyStr.Strip(U.Data)
  else
    Result := PyStr.Strip(U.Data, Chars);
end;

function UserStringLstrip(const U: TUserString;
  const Chars: string = ''): string;
begin
  if Chars = '' then
    Result := PyStr.LStrip(U.Data)
  else
    Result := PyStr.LStrip(U.Data, Chars);
end;

function UserStringRstrip(const U: TUserString;
  const Chars: string = ''): string;
begin
  if Chars = '' then
    Result := PyStr.RStrip(U.Data)
  else
    Result := PyStr.RStrip(U.Data, Chars);
end;

function UserStringRemoveprefix(const U: TUserString;
  const Prefix: string): string;
begin
  Result := PyStr.RemovePrefix(U.Data, Prefix);
end;

function UserStringRemovesuffix(const U: TUserString;
  const Suffix: string): string;
begin
  Result := PyStr.RemoveSuffix(U.Data, Suffix);
end;

function UserStringReplace(const U: TUserString; const OldS,
  NewS: string; Count: Integer = -1): string;
begin
  Result := PyStr.Replace(U.Data, OldS, NewS, Count);
end;

procedure USCheckSep(const Sep: string);
begin
  if Sep = '' then
    raise ECollectionsError.Create('empty separator');
end;

procedure UserStringPartition(const U: TUserString;
  const Sep: string; out Before, SepOut, After: string);
begin
  USCheckSep(Sep);
  PyStr.Partition(U.Data, Sep, Before, SepOut, After);
end;

procedure UserStringRPartition(const U: TUserString;
  const Sep: string; out Before, SepOut, After: string);
begin
  USCheckSep(Sep);
  PyStr.RPartition(U.Data, Sep, Before, SepOut, After);
end;

function UserStringSplitWS(const U: TUserString;
  Maxsplit: Integer = -1): TStringArray;
begin
  Result := PyStr.Split(U.Data, Maxsplit);
end;

function UserStringRSplitWS(const U: TUserString;
  Maxsplit: Integer = -1): TStringArray;
begin
  Result := PyStr.RSplit(U.Data, Maxsplit);
end;

function UserStringSplitSep(const U: TUserString; const Sep: string;
  Maxsplit: Integer = -1): TStringArray;
begin
  USCheckSep(Sep);
  Result := PyStr.Split(U.Data, Sep, Maxsplit);
end;

function UserStringRSplitSep(const U: TUserString; const Sep: string;
  Maxsplit: Integer = -1): TStringArray;
begin
  USCheckSep(Sep);
  Result := PyStr.RSplit(U.Data, Sep, Maxsplit);
end;

function UserStringJoin(const U: TUserString;
  const Items: TStringArray): string;
begin
  Result := PyStr.Join(U.Data, Items);
end;

function UserStringExpandTabs(const U: TUserString;
  TabSize: Integer = 8): string;
begin
  Result := PyStr.ExpandTabs(U.Data, TabSize);
end;

function UserStringIsAlpha(const U: TUserString): Boolean;
begin
  Result := PyStr.IsAlpha(U.Data);
end;

function UserStringIsDigit(const U: TUserString): Boolean;
begin
  Result := PyStr.IsDigit(U.Data);
end;

function UserStringIsDecimal(const U: TUserString): Boolean;
begin
  Result := PyStr.IsDecimal(U.Data);
end;

function UserStringIsNumeric(const U: TUserString): Boolean;
begin
  Result := PyStr.IsNumeric(U.Data);
end;

function UserStringIsAlnum(const U: TUserString): Boolean;
begin
  Result := PyStr.IsAlnum(U.Data);
end;

function UserStringIsSpace(const U: TUserString): Boolean;
begin
  Result := PyStr.IsSpace(U.Data);
end;

function UserStringIsAscii(const U: TUserString): Boolean;
begin
  Result := PyStr.IsAscii(U.Data);
end;

function UserStringIsLower(const U: TUserString): Boolean;
begin
  Result := PyStr.IsLower(U.Data);
end;

function UserStringIsUpper(const U: TUserString): Boolean;
begin
  Result := PyStr.IsUpper(U.Data);
end;

function UserStringIsPrintable(const U: TUserString): Boolean;
begin
  Result := PyStr.IsPrintable(U.Data);
end;

function UserStringIsIdentifier(const U: TUserString): Boolean;
begin
  Result := StringX.PythonIsIdentifier(U.Data);
end;

function UserStringIsTitle(const U: TUserString): Boolean;
begin
  Result := PyStr.IsTitle(U.Data);
end;

function UserStringEncode(const U: TUserString): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(U.Data));
  { the bytes are UTF-8 already }
  for I := 1 to Length(U.Data) do
    Result[I - 1] := Byte(Ord(U.Data[I]));
end;

function UserStringToInt(const U: TUserString): Int64;
begin
  if not StringX.PythonIntOfStr(U.Data, Result) then
    raise ECollectionsError.Create(Format(
      'invalid literal for int() with base 10: %s',
      [PyReprStr(U.Data)]));
end;

function UserStringToFloat(const U: TUserString): Double;
begin
  try
    Result := Csv.PyFloatFromStr(U.Data);
  except
    on E: EArgumentException do
      raise ECollectionsError.Create(E.Message);
  end;
end;

function UserStringMod(const U: TUserString;
  const Args: array of FormatX.TFormatArg): string;
begin
  { the same rules as for "%" with a plain string }
  Result := FormatX.FormatPercent(U.Data, Args);
end;

function UserStringFormat(const U: TUserString;
  const Args: array of TJsonValue; const Names: TStringArray;
  const Values: array of TJsonValue): string;
var
  F: StringX.TStringFormatter;
begin
  F := StringX.TStringFormatter.Create;
  try
    Result := F.Format(U.Data, Args, Names, Values);
  finally
    F.Free;
  end;
end;

// ---- namedtuple ---------------------------------------------------------------------

{ a value of a kind, in which the other fields are empty }
function NewNamedValue(Kind: TNamedValueKind): TNamedValue;
begin
  Result := Default(TNamedValue);
  Result.Kind := Kind;
end;

function NamedDouble(V: Double): TNamedValue;
begin
  Result := NewNamedValue(nvkDouble);
  Result.D := V;
end;

function NamedString(const V: string): TNamedValue;
begin
  Result := NewNamedValue(nvkString);
  Result.S := V;
end;

function NamedNone: TNamedValue;
begin
  Result := NewNamedValue(nvkNone);
end;

function NamedBool(V: Boolean): TNamedValue;
begin
  Result := NewNamedValue(nvkBool);
  Result.I := Ord(V);
end;

function NamedInt(V: Int64): TNamedValue;
begin
  Result := NewNamedValue(nvkInt);
  Result.I := V;
end;

function NamedFloat(V: Double): TNamedValue;
begin
  Result := NewNamedValue(nvkFloat);
  Result.D := V;
end;

function NamedPlainTuple(const Values: array of TNamedValue): TNamedValue;
var
  I: Integer;
begin
  Result := NewNamedValue(nvkTuple);
  SetLength(Result.Items, Length(Values));
  for I := 0 to High(Values) do
    Result.Items[I] := Values[I];
end;

function NamedList(const Values: array of TNamedValue): TNamedValue;
begin
  Result := NamedPlainTuple(Values);
  Result.Kind := nvkList;
end;

function NamedNested(const N: TNamedTuple): TNamedValue;
var
  I: Integer;
begin
  Result := NamedPlainTuple(N.Values);
  Result.Kind := nvkNamedTuple;
  Result.S := N.Typ.TypeName;
  Result.Names := N.Typ.FieldNames;
  SetLength(Result.Defaults, Length(N.Typ.Defaults));
  for I := 0 to High(N.Typ.Defaults) do
    Result.Defaults[I] := N.Typ.Defaults[I];
end;

function NamedTupleOfValue(const V: TNamedValue): TNamedTuple;
var
  I: Integer;
begin
  if V.Kind <> nvkNamedTuple then
    raise ECollectionsError.Create('the value is not a namedtuple');
  Result := Default(TNamedTuple);
  Result.Typ.TypeName := V.S;
  Result.Typ.FieldNames := V.Names;
  SetLength(Result.Typ.Defaults, Length(V.Defaults));
  for I := 0 to High(V.Defaults) do
    Result.Typ.Defaults[I] := V.Defaults[I];
  SetLength(Result.Values, Length(V.Items));
  for I := 0 to High(V.Items) do
    Result.Values[I] := V.Items[I];
end;

function NamedValueRepr(const V: TNamedValue): string;
var
  I: Integer;
begin
  case V.Kind of
    nvkString: Result := PyReprStr(V.S);
    nvkNone: Result := 'None';
    nvkBool:
      if V.I <> 0 then
        Result := 'True'
      else
        Result := 'False';
    nvkInt: Result := IntToStr(V.I);
    nvkFloat: Result := Json.PythonFloatRepr(V.D);
    nvkTuple, nvkList, nvkNamedTuple:
      begin
        Result := '';
        for I := 0 to High(V.Items) do
        begin
          if I > 0 then
            Result := Result + ', ';
          if V.Kind = nvkNamedTuple then
            Result := Result + V.Names[I] + '=';
          Result := Result + NamedValueRepr(V.Items[I]);
        end;
        { a tuple of one item needs its comma }
        if (V.Kind = nvkTuple) and (Length(V.Items) = 1) then
          Result := Result + ',';
        if V.Kind = nvkList then
          Result := '[' + Result + ']'
        else if V.Kind = nvkNamedTuple then
          Result := V.S + '(' + Result + ')'
        else
          Result := '(' + Result + ')';
      end;
  else
    Result := NumRepr(V.D);
  end;
end;

const
  { the values that Python compares as numbers }
  NamedNumbers = [nvkDouble, nvkFloat, nvkInt, nvkBool];

{ below 0, 0 or over 0; 2 if one is a NaN }
function CompareNamedNumbers(const A, B: TNamedValue): Integer;

  { an Int64 with a Double, without a loss of digits }
  function CompareMixed(I: Int64; D: Double): Integer;
  begin
    if MathX.IsNan(D) then
      Result := 2
    else if D >= 9223372036854775808.0 then
      Result := -1
    else if D < -9223372036854775808.0 then
      Result := 1
    else if I <> System.Trunc(D) then
      Result := CompareValue(I, System.Trunc(D))
    else
      { the digits after the point decide }
      Result := CompareValue(0.0, Frac(D), 0.0);
  end;

var
  IntA, IntB: Boolean;
begin
  IntA := A.Kind in [nvkInt, nvkBool];
  IntB := B.Kind in [nvkInt, nvkBool];
  if IntA and IntB then
    Result := CompareValue(A.I, B.I)
  else if IntA then
    Result := CompareMixed(A.I, B.D)
  else if IntB then
  begin
    Result := CompareMixed(B.I, A.D);
    if Result <> 2 then
      Result := -Result;
  end
  else if MathX.IsNan(A.D) or MathX.IsNan(B.D) then
    Result := 2
  else
    Result := CompareValue(A.D, B.D, 0.0);
end;

function NamedValueEqual(const A, B: TNamedValue): Boolean;
var
  I: Integer;
begin
  if (A.Kind in NamedNumbers) and (B.Kind in NamedNumbers) then
    Exit(CompareNamedNumbers(A, B) = 0);
  Result := False;
  { a namedtuple is a tuple, whatever its type; a list is not }
  if (A.Kind in [nvkTuple, nvkNamedTuple]) <>
    (B.Kind in [nvkTuple, nvkNamedTuple]) then
    Exit;
  if (A.Kind <> B.Kind) and not (A.Kind in [nvkTuple, nvkNamedTuple]) then
    Exit;
  case A.Kind of
    nvkString: Result := A.S = B.S;
    nvkNone: Result := True;
  else
    if Length(A.Items) <> Length(B.Items) then
      Exit;
    for I := 0 to High(A.Items) do
      if not NamedValueEqual(A.Items[I], B.Items[I]) then
        Exit;
    Result := True;
  end;
end;

{ type(V).__name__ }
function NamedKindName(const V: TNamedValue): string;
begin
  case V.Kind of
    nvkString: Result := 'str';
    nvkNone: Result := 'NoneType';
    nvkBool: Result := 'bool';
    nvkInt: Result := 'int';
    nvkTuple: Result := 'tuple';
    nvkList: Result := 'list';
    nvkNamedTuple: Result := V.S;
  else
    Result := 'float';
    { a whole number stands for an int }
    if (V.Kind = nvkDouble) and (Pos('.', NumRepr(V.D)) = 0) then
      Result := 'int';
  end;
end;

function NamedValueLess(const A, B: TNamedValue): Boolean;
var
  I: Integer;
  TupleA, TupleB: Boolean;
begin
  if (A.Kind in NamedNumbers) and (B.Kind in NamedNumbers) then
    Exit(CompareNamedNumbers(A, B) < 0);
  if (A.Kind = nvkString) and (B.Kind = nvkString) then
    Exit(CompareStr(A.S, B.S) < 0);
  TupleA := A.Kind in [nvkTuple, nvkNamedTuple];
  TupleB := B.Kind in [nvkTuple, nvkNamedTuple];
  if not ((TupleA and TupleB) or
    ((A.Kind = nvkList) and (B.Kind = nvkList))) then
    raise ECollectionsError.CreateFmt('''<'' not supported between ' +
      'instances of ''%s'' and ''%s''',
      [NamedKindName(A), NamedKindName(B)]);
  { the first items that differ decide, and then the length }
  for I := 0 to Min(High(A.Items), High(B.Items)) do
    if not NamedValueEqual(A.Items[I], B.Items[I]) then
      Exit(NamedValueLess(A.Items[I], B.Items[I]));
  Result := Length(A.Items) < Length(B.Items);
end;

function NamedTupleLess(const A, B: TNamedTuple): Boolean;
begin
  Result := NamedValueLess(NamedPlainTuple(A.Values),
    NamedPlainTuple(B.Values));
end;

function NTIsKeyword(const S: string): Boolean;
const
  { the hard keywords of Python 3.12 }
  Keywords: array[0..34] of string = (
    'False', 'None', 'True', 'and', 'as', 'assert', 'async', 'await',
    'break', 'class', 'continue', 'def', 'del', 'elif', 'else',
    'except', 'finally', 'for', 'from', 'global', 'if', 'import', 'in',
    'is', 'lambda', 'nonlocal', 'not', 'or', 'pass', 'raise', 'return',
    'try', 'while', 'with', 'yield');
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(Keywords) do
    if Keywords[I] = S then
      Exit(True);
end;

function NTStartsUnderscore(const S: string): Boolean;
begin
  Result := (Length(S) >= 1) and (S[1] = '_');
end;

function NamedTupleTypeOf(const TypeName: string;
  const FieldNames: TStringArray;
  const Defaults: TNamedValueArray; Rename: Boolean): TNamedTupleType;
var
  Fields: TStringArray;
  Seen: TStringArray;
  I, J: Integer;
  Name: string;
begin
  { copy field names }
  Fields := nil;
  SetLength(Fields, Length(FieldNames));
  for I := 0 to High(FieldNames) do
    Fields[I] := FieldNames[I];
  if Rename then
  begin
    Seen := nil;
    for I := 0 to High(Fields) do
    begin
      Name := Fields[I];
      { a name that can not be used becomes _0, _1 and so on }
      if not StringX.PythonIsIdentifier(Name) or NTIsKeyword(Name) or
        NTStartsUnderscore(Name) or ContainsStr(Seen, Name) then
        Fields[I] := '_' + IntToStr(I);
      { the original name counts for later duplicates, as in Python }
      SetLength(Seen, Length(Seen) + 1);
      Seen[High(Seen)] := Name;
    end;
  end;
  { typename + fields identifier/keyword validation }
  { -1 stands for the name of the type }
  for J := -1 to High(Fields) do
  begin
    if J < 0 then
      Name := TypeName
    else
      Name := Fields[J];
    if not StringX.PythonIsIdentifier(Name) then
      raise ECollectionsError.Create(Format(
        'Type names and field names must be valid identifiers: %s',
        [PyReprStr(Name)]));
    if NTIsKeyword(Name) then
      raise ECollectionsError.Create(Format(
        'Type names and field names cannot be a keyword: %s',
        [PyReprStr(Name)]));
  end;
  Seen := nil;
  for I := 0 to High(Fields) do
  begin
    Name := Fields[I];
    { rename makes such names itself }
    if NTStartsUnderscore(Name) and not Rename then
      raise ECollectionsError.Create(Format(
        'Field names cannot start with an underscore: %s',
        [PyReprStr(Name)]));
    if ContainsStr(Seen, Name) then
      raise ECollectionsError.Create(Format(
        'Encountered duplicate field name: %s',
        [PyReprStr(Name)]));
    SetLength(Seen, Length(Seen) + 1);
    Seen[High(Seen)] := Name;
  end;
  { defaults belong to the last fields }
  if Length(Defaults) > Length(Fields) then
    raise ECollectionsError.Create(
      'Got more default values than field names');
  Result.TypeName := TypeName;
  Result.FieldNames := Fields;
  { a copy, so the type is independent of the arrays given }
  Result.Defaults := nil;
  SetLength(Result.Defaults, Length(Defaults));
  for I := 0 to High(Defaults) do
    Result.Defaults[I] := Defaults[I];
end;

function NamedTupleTypeFromFieldString(const TypeName: string;
  const FieldString: string;
  const Defaults: TNamedValueArray; Rename: Boolean): TNamedTupleType;
var
  Fields: TStringArray;
begin
  { field_names.replace(',', ' ').split() }
  Fields := PyStr.Split(PyStr.Replace(FieldString, ',', ' '));
  Result := NamedTupleTypeOf(TypeName, Fields, Defaults, Rename);
end;

function NTMissingMessage(const TypeName: string;
  const Names: TStringArray): string;
var
  I: Integer;
  GP: string;
begin
  GP := '';
  for I := 0 to High(Names) do
  begin
    { "a", "a and b", "a, b, and c", as in Python's message }
    if I > 0 then
    begin
      if I < High(Names) then
        GP := GP + ', '
      else if High(Names) > 1 then
        GP := GP + ', and '
      else
        GP := GP + ' and ';
    end;
    GP := GP + PyReprStr(Names[I]);
  end;
  if Length(Names) = 1 then
    Result := Format('%s.__new__() missing 1 required positional argument: %s',
      [TypeName, GP])
  else
    Result := Format('%s.__new__() missing %d required positional arguments: %s',
      [TypeName, Length(Names), GP]);
end;

function NamedTupleMake(const T: TNamedTupleType;
  const Values: array of TNamedValue): TNamedTuple;
var
  I: Integer;
begin
  { no defaults here: _make() needs every value }
  if Length(Values) <> Length(T.FieldNames) then
    raise ECollectionsError.Create(Format(
      'Expected %d arguments, got %d',
      [Length(T.FieldNames), Length(Values)]));
  Result.Typ := T;
  Result.Values := nil;
  SetLength(Result.Values, Length(Values));
  for I := 0 to High(Values) do
    Result.Values[I] := Values[I];
end;

function NamedTupleNew(const T: TNamedTupleType;
  const Values: array of TNamedValue): TNamedTuple;
var
  N, Given, I, Di: Integer;
  Missing: TStringArray;
begin
  N := Length(T.FieldNames);
  Given := Length(Values);
  { Python counts the class itself as an argument }
  if Given > N then
    raise ECollectionsError.Create(Format(
      '%s.__new__() takes %d positional arguments but %d were given',
      [T.TypeName, N + 1, Given + 1]));
  Result.Typ := T;
  Result.Values := nil;
  SetLength(Result.Values, N);
  Missing := nil;
  for I := 0 to Given - 1 do
    Result.Values[I] := Values[I];
  { the fields without a value take their default }
  for I := Given to N - 1 do
  begin
    { the defaults belong to the last fields }
    Di := I - (N - Length(T.Defaults));
    if Di >= 0 then
      Result.Values[I] := T.Defaults[Di]
    else
    begin
      { collect all missing names for one message }
      SetLength(Missing, Length(Missing) + 1);
      Missing[High(Missing)] := T.FieldNames[I];
    end;
  end;
  if Length(Missing) > 0 then
    raise ECollectionsError.Create(
      NTMissingMessage(T.TypeName, Missing));
end;

function NamedTupleNewByName(const T: TNamedTupleType;
  const Names: TStringArray;
  const Values: array of TNamedValue): TNamedTuple;
var
  N, I, J, Idx: Integer;
  Filled: array of Boolean;
  Missing: TStringArray;
begin
  if Length(Names) <> Length(Values) then
    raise ECollectionsError.Create('names/values length mismatch');
  N := Length(T.FieldNames);
  Result.Typ := T;
  Result.Values := nil;
  SetLength(Result.Values, N);
  { marks which fields have a value }
  Filled := nil;
  SetLength(Filled, N);
  for I := 0 to High(Names) do
  begin
    Idx := -1;
    { find the field by its name }
    for J := 0 to High(T.FieldNames) do
      if T.FieldNames[J] = Names[I] then
        Idx := J;
    if Idx < 0 then
      raise ECollectionsError.Create(Format(
        '%s.__new__() got an unexpected keyword argument %s',
        [T.TypeName, PyReprStr(Names[I])]));
    if Filled[Idx] then
      raise ECollectionsError.Create(Format(
        '%s.__new__() got multiple values for argument %s',
        [T.TypeName, PyReprStr(Names[I])]));
    Filled[Idx] := True;
    Result.Values[Idx] := Values[I];
  end;
  Missing := nil;
  { fields that were not named take their default }
  for I := 0 to N - 1 do
  begin
    if Filled[I] then
      Continue;
    { the defaults belong to the last fields }
    J := I - (N - Length(T.Defaults));
    if J >= 0 then
      Result.Values[I] := T.Defaults[J]
    else
    begin
      SetLength(Missing, Length(Missing) + 1);
      Missing[High(Missing)] := T.FieldNames[I];
    end;
  end;
  if Length(Missing) > 0 then
    raise ECollectionsError.Create(
      NTMissingMessage(T.TypeName, Missing));
end;

function NamedTupleLen(const N: TNamedTuple): Integer;
begin
  Result := Length(N.Values);
end;

function NamedTupleGetIndex(const N: TNamedTuple;
  Index: Integer): TNamedValue;
var
  Idx: Integer;
begin
  Idx := Index;
  { a negative index counts from the end }
  if Idx < 0 then
    Idx := Idx + Length(N.Values);
  if (Idx < 0) or (Idx > High(N.Values)) then
    raise ECollectionsError.Create('tuple index out of range');
  Result := N.Values[Idx];
end;

function NamedTupleGetField(const N: TNamedTuple;
  const Name: string): TNamedValue;
var
  I, Idx: Integer;
  SQ: Char;
begin
  Idx := -1;
  for I := 0 to High(N.Typ.FieldNames) do
    if N.Typ.FieldNames[I] = Name then
      Idx := I;
  if Idx < 0 then
  begin
    SQ := Chr(39);
    raise ECollectionsError.Create(SQ + N.Typ.TypeName + SQ +
      ' object has no attribute ' + SQ + Name + SQ);
  end;
  Result := N.Values[Idx];
end;

function NamedTupleFields(const T: TNamedTupleType): TStringArray;
var
  I: Integer;
begin
  { a copy, so the caller can not change the type }
  Result := nil;
  SetLength(Result, Length(T.FieldNames));
  for I := 0 to High(T.FieldNames) do
    Result[I] := T.FieldNames[I];
end;

procedure NamedTupleFieldDefaults(const T: TNamedTupleType;
  out Names: TStringArray; out Values: TNamedValueArray);
var
  I, Base: Integer;
begin
  Names := nil;
  Values := nil;
  { the defaults belong to the last fields }
  Base := Length(T.FieldNames) - Length(T.Defaults);
  SetLength(Names, Length(T.Defaults));
  SetLength(Values, Length(T.Defaults));
  for I := 0 to High(T.Defaults) do
  begin
    Names[I] := T.FieldNames[Base + I];
    Values[I] := T.Defaults[I];
  end;
end;

function NamedTupleReplace(const N: TNamedTuple;
  const Names: TStringArray;
  const Values: array of TNamedValue): TNamedTuple;
var
  I, J, Idx: Integer;
  Unknown: TStringArray;
  ListRepr: string;
begin
  if Length(Names) <> Length(Values) then
    raise ECollectionsError.Create('names/values length mismatch');
  Result.Typ := N.Typ;
  Result.Values := nil;
  SetLength(Result.Values, Length(N.Values));
  { copy first, so the tuple given stays as it is }
  for J := 0 to High(N.Values) do
    Result.Values[J] := N.Values[J];
  Unknown := nil;
  for I := 0 to High(Names) do
  begin
    Idx := -1;
    for J := 0 to High(N.Typ.FieldNames) do
      if N.Typ.FieldNames[J] = Names[I] then
        Idx := J;
    if Idx < 0 then
    { collect all unknown names for one message }
    begin
      SetLength(Unknown, Length(Unknown) + 1);
      Unknown[High(Unknown)] := Names[I];
    end
    else
      Result.Values[Idx] := Values[I];
  end;
  if Length(Unknown) > 0 then
  begin
    { the names appear as a Python list }
    ListRepr := '[';
    for I := 0 to High(Unknown) do
    begin
      if I > 0 then
        ListRepr := ListRepr + ', ';
      ListRepr := ListRepr + PyReprStr(Unknown[I]);
    end;
    ListRepr := ListRepr + ']';
    raise ECollectionsError.Create(Format(
      'Got unexpected field names: %s', [ListRepr]));
  end;
end;

procedure NamedTupleAsDict(const N: TNamedTuple;
  out Names: TStringArray; out Values: TNamedValueArray);
var
  I: Integer;
begin
  Names := NamedTupleFields(N.Typ);
  Values := nil;
  SetLength(Values, Length(N.Values));
  for I := 0 to High(N.Values) do
    Values[I] := N.Values[I];
end;

function NamedTupleCountValue(const N: TNamedTuple;
  const V: TNamedValue): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(N.Values) do
    if NamedValueEqual(N.Values[I], V) then
      Inc(Result);
end;

function NamedTupleIndexRange(const N: TNamedTuple;
  const V: TNamedValue; Start, Stop: Integer): Integer;
var
  Lo, Hi, I: Integer;
begin
  { the range is brought within the tuple, never an error }
  NormRange(Length(N.Values), Start, Stop, Lo, Hi);
  for I := Lo to Hi - 1 do
    if NamedValueEqual(N.Values[I], V) then
      Exit(I);
  raise ECollectionsError.Create('tuple.index(x): x not in tuple');
end;

function NamedTupleIndexValue(const N: TNamedTuple;
  const V: TNamedValue): Integer;
begin
  Result := NamedTupleIndexRange(N, V, 0, Length(N.Values));
end;

function NamedTupleEqual(const A, B: TNamedTuple): Boolean;
var
  I: Integer;
begin
  Result := False;
  { only the values count, not the names, as Python compares plain tuples }
  if Length(A.Values) <> Length(B.Values) then
    Exit;
  for I := 0 to High(A.Values) do
    if not NamedValueEqual(A.Values[I], B.Values[I]) then
      Exit;
  Result := True;
end;

function NamedTupleEqualValues(const N: TNamedTuple;
  const Values: array of TNamedValue): Boolean;
var
  I: Integer;
begin
  Result := False;
  if Length(N.Values) <> Length(Values) then
    Exit;
  for I := 0 to High(Values) do
    if not NamedValueEqual(N.Values[I], Values[I]) then
      Exit;
  Result := True;
end;

function NamedTupleRepr(const N: TNamedTuple): string;
var
  I: Integer;
begin
  Result := N.Typ.TypeName + '(';
  for I := 0 to High(N.Values) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + N.Typ.FieldNames[I] + '=' +
      NamedValueRepr(N.Values[I]);
  end;
  Result := Result + ')';
end;

// ---- deque of any type ------------------------------------------------------

function ValueRepr(Info: PTypeInfo; Value: Pointer): string;
var
  Obj: TObject;
begin
  { Value points to the item; Info tells how to read it }
  case Info^.Kind of
    tkAString, tkLString:
      Result := PyReprStr(PAnsiString(Value)^);
    tkUString:
      Result := PyReprStr(UTF8Encode(PUnicodeString(Value)^));
    tkChar:
      Result := PyReprStr(PAnsiChar(Value)^);
    tkInt64:
      Result := IntToStr(PInt64(Value)^);
    tkQWord:
      Result := IntToStr(PQWord(Value)^);
    tkInteger:
      { the size of the type decides how many bytes are read }
      case GetTypeData(Info)^.OrdType of
        otSByte: Result := IntToStr(PShortInt(Value)^);
        otUByte: Result := IntToStr(PByte(Value)^);
        otSWord: Result := IntToStr(PSmallInt(Value)^);
        otUWord: Result := IntToStr(PWord(Value)^);
        otULong: Result := IntToStr(PLongWord(Value)^);
      else
        Result := IntToStr(PLongInt(Value)^);
      end;
    tkBool:
      if PByte(Value)^ <> 0 then
        Result := 'True'
      else
        Result := 'False';
    tkFloat:
      case GetTypeData(Info)^.FloatType of
        ftDouble: Result := Json.PythonFloatRepr(PDouble(Value)^);
        ftSingle: Result := Json.PythonFloatRepr(PSingle(Value)^);
      { for example Currency and Extended have no Python equal }
      else
        Result := '<' + Info^.Name + '>';
      end;
    tkClass:
      begin
        Obj := TObject(PPointer(Value)^);
        if Obj = nil then
          Result := 'None'
        else
          Result := Obj.ToString;
      end;
  else
    Result := '<' + Info^.Name + '>';
  end;
end;

constructor TPyDeque.Create(AMaxLen: SizeInt);
begin
  inherited Create;
  { only the special value for "no limit" may be negative }
  if (AMaxLen < 0) and (AMaxLen <> DequeUnbounded) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('maxlen must be non-negative');
  FMaxLen := AMaxLen;
end;

constructor TPyDeque.Create(const Items: array of T; AMaxLen: SizeInt);
begin
  Create(AMaxLen);
  Extend(Items);
end;

constructor TPyDeque.Create(const Items: IIter; AMaxLen: SizeInt);
begin
  Create(AMaxLen);
  Extend(Items);
end;

function TPyDeque.Slot(I: SizeInt): SizeInt;
begin
  Result := FLeft + I;
  { the ring goes on at the beginning of the array }
  if Result >= Length(FItems) then
    Dec(Result, Length(FItems));
end;

procedure TPyDeque.Grow;
var
  Bigger: TItems;
  I: SizeInt;
begin
  Bigger := nil;
  { double the room, so that appending stays cheap on average }
  SetLength(Bigger, Length(FItems) * 2 + 8);
  { the items are lined up from place 0 in the new array }
  for I := 0 to FCount - 1 do
    Bigger[I] := FItems[Slot(I)];
  FItems := Bigger;
  FLeft := 0;
end;

procedure TPyDeque.Append(const V: T);
var
  Item: T;
begin
  Item := V;    { V may be an item of the deque }
  Inc(FState);
  { maxlen=0 keeps nothing }
  if FMaxLen = 0 then
    Exit;
  { full: the item at the other end goes }
  if FCount = FMaxLen then
    PopLeft;
  if FCount = Length(FItems) then
    Grow;
  Inc(FCount);
  FItems[Slot(FCount - 1)] := Item;
end;

procedure TPyDeque.AppendLeft(const V: T);
var
  Item: T;
begin
  Item := V;
  Inc(FState);
  if FMaxLen = 0 then
    Exit;
  if FCount = FMaxLen then
    Pop;
  if FCount = Length(FItems) then
    Grow;
  { step back over the start of the array }
  if FLeft = 0 then
    FLeft := Length(FItems);
  Dec(FLeft);
  Inc(FCount);
  FItems[FLeft] := Item;
end;

function TPyDeque.Pop: T;
var
  I: SizeInt;
begin
  if FCount = 0 then
    { DOWNPORT: raise -> error code }
    raise EPyIndexError.Create('pop from an empty deque');
  I := Slot(FCount - 1);
  Result := FItems[I];
  { release a string or an interface at once }
  FItems[I] := Default(T);
  Dec(FCount);
  Inc(FState);
end;

function TPyDeque.PopLeft: T;
begin
  if FCount = 0 then
    { DOWNPORT: raise -> error code }
    raise EPyIndexError.Create('pop from an empty deque');
  Result := FItems[FLeft];
  { release a string or an interface at once }
  FItems[FLeft] := Default(T);
  FLeft := Slot(1);
  Dec(FCount);
  Inc(FState);
end;

procedure TPyDeque.Extend(const Items: array of T);
var
  I: SizeInt;
begin
  if FMaxLen <> 0 then
    for I := 0 to High(Items) do
      Append(Items[I]);
end;

procedure TPyDeque.Extend(const Items: IIter);
begin
  while Items.MoveNext do
    { with maxlen=0 the iterator is still used up, as in Python }
    if FMaxLen <> 0 then
      Append(Items.Current);
end;

procedure TPyDeque.Extend(Other: specialize TPyDeque<T>);
begin
  { a deque must not change while it is being read, so copy it first }
  if Other = Self then
    Extend(ToArray)
  else
    Extend(Other.Iter);
end;

procedure TPyDeque.ExtendLeft(const Items: array of T);
var
  I: SizeInt;
begin
  if FMaxLen <> 0 then
    for I := 0 to High(Items) do
      AppendLeft(Items[I]);
end;

procedure TPyDeque.ExtendLeft(const Items: IIter);
begin
  { with maxlen=0 the iterator is still used up, as in Python }
  while Items.MoveNext do
    if FMaxLen <> 0 then
      AppendLeft(Items.Current);
end;

procedure TPyDeque.Clear;
begin
  if FCount = 0 then
    Exit;
  FItems := nil;
  FLeft := 0;
  FCount := 0;
  Inc(FState);
end;

procedure TPyDeque.Rotate(N: Int64);
var
  HalfLen, I, J: SizeInt;
begin
  { nothing to turn }
  if FCount <= 1 then
    Exit;
  { go the shorter way round }
  HalfLen := FCount shr 1;
  if (N > HalfLen) or (N < -HalfLen) then
  begin
    { at most one whole turn }
    N := N mod FCount;
    if N > HalfLen then
      Dec(N, FCount)
    else if N < -HalfLen then
      Inc(N, FCount);
  end;
  Inc(FState);
  if FCount = Length(FItems) then
  begin
    { the ring is full: only its start moves }
    FLeft := FLeft - N;
    if FLeft < 0 then
      Inc(FLeft, FCount)
    else if FLeft >= FCount then
      Dec(FLeft, FCount);
    Exit;
  end;
  { to the right: the last item moves to the front }
  while N > 0 do
  begin
    I := Slot(FCount - 1);
    if FLeft = 0 then
      { step back over the start of the array }
      FLeft := Length(FItems);
    Dec(FLeft);
    FItems[FLeft] := FItems[I];
    FItems[I] := Default(T);
    Dec(N);
  end;
  { to the left: the first item moves to the end }
  while N < 0 do
  begin
    I := FLeft;
    J := Slot(FCount);
    FItems[J] := FItems[I];
    FItems[I] := Default(T);
    FLeft := Slot(1);
    Inc(N);
  end;
end;

procedure TPyDeque.Reverse;
var
  I, A, B: SizeInt;
  Tmp: T;
begin
  { swap from both ends towards the middle }
  for I := 0 to FCount shr 1 - 1 do
  begin
    A := Slot(I);
    B := Slot(FCount - 1 - I);
    Tmp := FItems[A];
    FItems[A] := FItems[B];
    FItems[B] := Tmp;
  end;
end;

procedure TPyDeque.Insert(Index: SizeInt; const V: T);
var
  Item: T;
begin
  { a full deque refuses, while append() drops an item }
  if FCount = FMaxLen then
    { DOWNPORT: raise -> error code }
    raise EPyIndexError.Create('deque already at its maximum size');
  Item := V;
  { beyond the ends it is a plain append }
  if Index >= FCount then
    Append(Item)
  else if (Index <= -FCount) or (Index = 0) then
    AppendLeft(Item)
  else
  begin
    { turn the place to the front, add the item, turn back }
    Rotate(-Index);
    if Index < 0 then
      Append(Item)
    else
      AppendLeft(Item);
    Rotate(Index);
  end;
end;

procedure TPyDeque.Delete(Index: SizeInt);
begin
  Index := CheckedIndex(Index);
  { turn the item to the front, take it off, turn back }
  Rotate(-Index);
  PopLeft;
  Rotate(Index);
end;

procedure TPyDeque.CheckState(State: QWord);
begin
  { FState changes with every change of the deque }
  if State <> FState then
    { DOWNPORT: raise -> error code }
    raise EPyRuntimeError.Create('deque mutated during iteration');
end;

procedure TPyDeque.Remove(const V: T);
var
  I: SizeInt;
  State: QWord;
  Found: Boolean;
begin
  State := FState;
  for I := 0 to FCount - 1 do
  begin
    { the comparison may call code of the user, which may change the deque }
    Found := ItemsEqual(FItems[Slot(I)], V);
    if State <> FState then
      { an IndexError here, unlike in index() and count()
        DOWNPORT: raise -> error code }
      raise EPyIndexError.Create('deque mutated during iteration');
    if Found then
    begin
      Delete(I);
      Exit;
    end;
  end;
  { DOWNPORT: raise -> error code }
  raise EPyValueError.Create(ItemRepr(V) + ' is not in deque');
end;

procedure TPyDeque.IMul(N: Int64);
var
  Seq: TItems;
  I, Size: Int64;
begin
  Size := FCount;
  { nothing to repeat }
  if (Size = 0) or (N = 1) then
    Exit;
  if N <= 0 then
  begin
    Clear;
    Exit;
  end;
  { the length would not fit into SizeInt }
  if Size > High(SizeInt) div N then
    { DOWNPORT: raise -> error code }
    raise EPyMemoryError.Create('');
  Seq := ToArray;
  { only the last maxlen items stay, so more passes would be wasted }
  if (FMaxLen >= 0) and (N * Size > FMaxLen) then
    N := (FMaxLen + Size - 1) div Size;
  for I := 1 to N - 1 do
    Extend(Seq);
end;

function TPyDeque.Len: SizeInt;
begin
  Result := FCount;
end;

function TPyDeque.Count(const V: T): SizeInt;
var
  I: SizeInt;
  State: QWord;
begin
  Result := 0;
  State := FState;
  for I := 0 to FCount - 1 do
  begin
    if ItemsEqual(FItems[Slot(I)], V) then
      Inc(Result);
    { checked after the comparison, as it may call code of the user }
    CheckState(State);
  end;
end;

function TPyDeque.Index(const V: T; Start, Stop: SizeInt): SizeInt;
var
  I: SizeInt;
  State: QWord;
begin
  State := FState;
  { the limits are treated as in a slice }
  if Start < 0 then
  begin
    Inc(Start, FCount);
    if Start < 0 then
      Start := 0;
  end;
  if Stop < 0 then
  begin
    Inc(Stop, FCount);
    if Stop < 0 then
      Stop := 0;
  end;
  if Stop > FCount then
    Stop := FCount;
  for I := Start to Stop - 1 do
  begin
    if ItemsEqual(FItems[Slot(I)], V) then
      Exit(I);
    CheckState(State);
  end;
  { DOWNPORT: raise -> error code }
  raise EPyValueError.Create(ItemRepr(V) + ' is not in deque');
end;

function TPyDeque.Contains(const V: T): Boolean;
var
  I: SizeInt;
  State: QWord;
begin
  State := FState;
  for I := 0 to FCount - 1 do
  begin
    if ItemsEqual(FItems[Slot(I)], V) then
      { a match counts even if the comparison changed the deque }
      Exit(True);
    CheckState(State);
  end;
  Result := False;
end;

function TPyDeque.Copy: specialize TPyDeque<T>;
begin
  Result := specialize TPyDeque<T>.Create(FMaxLen);
  { the functions for comparing and printing go along }
  Result.FOnEqual := FOnEqual;
  Result.FOnCompare := FOnCompare;
  Result.FOnRepr := FOnRepr;
  Result.Extend(Self);
end;

function TPyDeque.Add(
  Other: specialize TPyDeque<T>): specialize TPyDeque<T>;
begin
  Result := Self.Copy;
  Result.Extend(Other);
end;

function TPyDeque.Mul(N: Int64): specialize TPyDeque<T>;
begin
  Result := Self.Copy;
  try
    Result.IMul(N);
  { do not leak the copy }
  except
    Result.Free;
    raise;
  end;
end;

function TPyDeque.CheckedIndex(I: SizeInt): SizeInt;
begin
  { a negative index counts from the end }
  if I < 0 then
    Inc(I, FCount);
  if (I < 0) or (I >= FCount) then
    { DOWNPORT: raise -> error code }
    raise EPyIndexError.Create('deque index out of range');
  Result := I;
end;

function TPyDeque.GetItem(I: SizeInt): T;
begin
  Result := FItems[Slot(CheckedIndex(I))];
end;

procedure TPyDeque.SetItem(I: SizeInt; const V: T);
begin
  FItems[Slot(CheckedIndex(I))] := V;
end;

function TPyDeque.ItemsEqual(const A, B: T): Boolean;
begin
  { the function of the caller comes first }
  if Assigned(FOnEqual) then
    Result := FOnEqual(A, B)
  else
    Result := specialize TIterDefault<T>.Equal(A, B);
end;

function TPyDeque.ItemsCompare(const A, B: T): Integer;
begin
  if Assigned(FOnCompare) then
    Result := FOnCompare(A, B)
  else
    Result := specialize TIterDefault<T>.Compare(A, B);
end;

function TPyDeque.ItemRepr(const V: T): string;
begin
  if Assigned(FOnRepr) then
    Result := FOnRepr(V)
  else
    Result := ValueRepr(TypeInfo(T), @V);
end;

function TPyDeque.FirstDifference(
  Other: specialize TPyDeque<T>): SizeInt;
begin
  Result := 0;
  { stops at the first difference or at the shorter end }
  while (Result < FCount) and (Result < Other.FCount) and
    ItemsEqual(FItems[Slot(Result)],
      Other.FItems[Other.Slot(Result)]) do
    Inc(Result);
end;

function TPyDeque.Eq(Other: specialize TPyDeque<T>): Boolean;
begin
  { a deque equals itself, even with NaN inside }
  Result := (Other = Self) or ((FCount = Other.FCount) and
    (FirstDifference(Other) = FCount));
end;

function TPyDeque.Lt(Other: specialize TPyDeque<T>): Boolean;
var
  I: SizeInt;
begin
  I := FirstDifference(Other);
  { the first difference decides }
  if (I < FCount) and (I < Other.FCount) then
    Result := ItemsCompare(Self[I], Other[I]) < 0
  else
    { otherwise the shorter one is the smaller }
    Result := FCount < Other.FCount;
end;

function TPyDeque.Le(Other: specialize TPyDeque<T>): Boolean;
var
  I: SizeInt;
begin
  { the first difference decides }
  I := FirstDifference(Other);
  if (I < FCount) and (I < Other.FCount) then
    Result := ItemsCompare(Self[I], Other[I]) <= 0
  else
    Result := FCount <= Other.FCount;
end;

function TPyDeque.Gt(Other: specialize TPyDeque<T>): Boolean;
begin
  { a > b is b < a }
  Result := Other.Lt(Self);
end;

function TPyDeque.Ge(Other: specialize TPyDeque<T>): Boolean;
begin
  Result := Other.Le(Self);
end;

function TPyDeque.Iter: IIter;
begin
  Result := specialize TDequeIterator<T>.Create(Self, False);
end;

function TPyDeque.Reversed: IIter;
begin
  Result := specialize TDequeIterator<T>.Create(Self, True);
end;

function TPyDeque.GetEnumerator: IIter;
begin
  Result := Iter;
end;

function TPyDeque.ToArray: TItems;
var
  I: SizeInt;
begin
  Result := nil;
  SetLength(Result, FCount);
  { in order from the left, not as they lie in the ring }
  for I := 0 to FCount - 1 do
    Result[I] := FItems[Slot(I)];
end;

function TPyDeque.Repr: string;
var
  I: SizeInt;
begin
  { a deque can be an item of itself }
  if FInRepr then
    Exit('[...]');
  FInRepr := True;
  try
    Result := 'deque([';
    for I := 0 to FCount - 1 do
    begin
      if I > 0 then
        Result := Result + ', ';
      Result := Result + ItemRepr(FItems[Slot(I)]);
    end;
    Result := Result + ']';
    { a limit is part of what Python shows }
    if FMaxLen >= 0 then
      Result := Result + ', maxlen=' + IntToStr(FMaxLen);
    Result := Result + ')';
  finally
    FInRepr := False;
  end;
end;

function TPyDeque.ToString: ansistring;
begin
  Result := Repr;
end;

function TPyDeque.Equals(Obj: TObject): Boolean;
begin
  Result := (Obj = Self) or ((Obj is specialize TPyDeque<T>) and
    Eq(specialize TPyDeque<T>(Obj)));
end;

function TPyDeque.GetHashCode: PtrInt;
begin
  Result := 0;
  { DOWNPORT: raise -> error code }
  raise EPyTypeError.Create('unhashable type: ''collections.deque''');
end;

constructor TDequeIterator.Create(ADeque: TDequeT; AReversed: Boolean);
begin
  inherited Create;
  FDeque := ADeque;
  { the state at the start tells later whether the deque was changed }
  FState := ADeque.FState;
  FCounter := ADeque.FCount;
  FReversed := AReversed;
  { the forward iterator starts at 0 }
  if AReversed then
    FIndex := FCounter - 1;
end;

function TDequeIterator.GetNext(out Value: T): Boolean;
begin
  Value := Default(T);
  { dequereviter_next looks at the counter first, dequeiter_next at the
    state }
  if FReversed and (FCounter = 0) then
    Exit(False);
  { after a change the iterator is finished for good }
  if FDeque.FState <> FState then
    FCounter := 0;
  FDeque.CheckState(FState);
  if FCounter = 0 then
    Exit(False);
  Value := FDeque.FItems[FDeque.Slot(FIndex)];
  if FReversed then
    Dec(FIndex)
  else
    Inc(FIndex);
  Dec(FCounter);
  Result := True;
end;

end.
