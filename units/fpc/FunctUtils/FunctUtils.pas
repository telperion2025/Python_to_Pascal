unit FunctUtils;

{ FunctUtils - Free Pascal port of Python's functools.

  Translated from CPython Lib/functools.py (3.12 branch, SHA 40533a4):
  reduce, partial (as records + call helpers) and cmp_to_key (as the
  stable SortWithComparator / SortByKey routines). See NOTICE.md for
  attribution and the change summary (PSF-2.0; full license text in
  LICENSE-PSF.txt).

  Depth pass 2026-12-17: an FPC veneer over the value model (TJsonValue,
  callables as function pointers) ports the rest of functools: reduce
  (ReduceV/ReduceVInit), partial with *args/**keywords and flattening
  (TPartial), lru_cache/cache with the C key rules, typed=, cache_info
  and cache_clear (TLRUCacheV, CacheV), cmp_to_key over values
  (SortWithComparatorV), total_ordering (TTotalOrdering, the derived
  formulas of Lib/functools.py), singledispatch (TSingleDispatch) and
  update_wrapper/WRAPPER_ASSIGNMENTS/WRAPPER_UPDATES over attribute
  dicts. Since 2026-12-25: partialmethod (TPartialMethod),
  singledispatchmethod (TSingleDispatchMethod), cached_property
  (TCachedProperty, over the __dict__ that the object gives it), and
  singledispatch's choice among abstract classes (_c3_mro, _compose_mro
  and _find_impl over collections.abc and numbers). These classes are
  called with the object that Python's descriptor protocol would find.
  Since 2026-12-27: the key objects of cmp_to_key (TCmpKey),
  cache_parameters(), and .registry and unions of classes for
  singledispatch.
  The reduce messages now say
  'empty iterable', as CPython 3.12 does (the v0.1 text and its test
  said 'empty sequence', which is the pre-3.12 wording).

  v0.1 scope / adaptations:
    - partial becomes an explicit record (TPartialBinary): func with
      the first argument preset, the second supplied at call time
      (CallPartialBinaryWith) or preset too (CallPartialBinary).
      Python's arbitrary *args/**keywords partial has no
      portable-core analogue.
    - lru_cache is ported for unary Double->Double functions as
      TLRUCache (HashMap-backed): LRUCacheCreate (bounded; a negative
      maxsize disables caching, as in CPython 3.12),
      LRUCacheCreateUnbounded (Python maxsize=None) and
      LRUCacheCreateDefault (Python's default maxsize=128), plus
      hit/miss/size/maxsize accessors and LRUCacheClear (resets the
      statistics, as cache_clear does). typed=True is inapplicable:
      the single argument type is fixed.
    - SortWithComparator is stable, like Python's sort through
      cmp_to_key; SortByKey is likewise stable.
    - Argument order follows the repository data-first convention
      (Reduce(A, Func) vs Python reduce(func, iterable)).
    - Errors map to EFunctError with CPython 3.12 messages.

  Layers: the Double routines are portable core; the value-model
  routines after the "FPC veneer" marker are FPC-only.
  Down-port seams:
    - open-array parameters -> pointer+count parameters
    - default parameter values -> explicit overloads
    - dynamic arrays (TDoubleArray) -> caller buffers + count
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, HashMap, PyTypes, Json;

type
  EFunctError = class(EArgumentException);
  { CPython's exception classes, for the value-model routines. }
  EFunctTypeError = class(EFunctError);
  EFunctValueError = class(EFunctError);
  EFunctAttributeError = class(EFunctError);
  EFunctRuntimeError = class(EFunctError);
  EFunctIndexError = class(EFunctError);
  TJsonValueArray = array of TJsonValue;
  TDoubleArray = PyTypes.TDoubleArray;
  TUnaryFunc = function(const X: Double): Boolean;
  TBinaryFunc = function(const A, B: Double): Double;
  TCompareFunc = function(const A, B: Double): Integer;
  TKeyFunc = function(const X: Double): Double;

{ reduce(function, iterable[, initializer]) from functools. }
function Reduce(const A: array of Double; Func: TBinaryFunc): Double;
function ReduceInit(const A: array of Double; Func: TBinaryFunc;
  Initial: Double): Double;

{ functools.partial adaptations (see header). }
type
  TPartialBinary = record
    Func: TBinaryFunc;
    Arg1: Double;
    Arg2: Double;
    HasArg2: Boolean;
  end;

function MakePartialBinary(Func: TBinaryFunc; Arg1: Double): TPartialBinary;
function MakePartialBinary2(Func: TBinaryFunc;
  Arg1, Arg2: Double): TPartialBinary;
function CallPartialBinary(const P: TPartialBinary): Double;
function CallPartialBinaryWith(const P: TPartialBinary;
  Arg2: Double): Double;

{ functools.cmp_to_key adaptations: stable sorts driven by a
  comparator (negative = A first) or a key function (nil = identity). }
procedure SortWithComparator(const A: array of Double;
  Cmp: TCompareFunc; out Result: TDoubleArray);
procedure SortByKey(const A: array of Double; Key: TKeyFunc;
  out Result: TDoubleArray);

{ functools.lru_cache adaptation (unary Double->Double). The cache
  record must not be copied by value after use (the HashMap inside is
  shared by assignment, as elsewhere in the stack). }
type
  TLRUCache = record
    Func: TKeyFunc;
    MaxSize: Integer;        { 0 = caching disabled }
    Unbounded: Boolean;
    Map: THashMap;           { Double key -> computed value }
    Order: TDoubleArray;     { keys, LRU first, MRU last }
    Hits: Int64;
    Misses: Int64;
  end;

function LRUCacheCreate(Func: TKeyFunc; MaxSize: Integer): TLRUCache;
function LRUCacheCreateUnbounded(Func: TKeyFunc): TLRUCache;
function LRUCacheCreateDefault(Func: TKeyFunc): TLRUCache;
function LRUCacheCall(var C: TLRUCache; X: Double): Double;
procedure LRUCacheClear(var C: TLRUCache);
function LRUCacheHits(const C: TLRUCache): Int64;
function LRUCacheMisses(const C: TLRUCache): Int64;
function LRUCacheSize(const C: TLRUCache): Integer;
function LRUCacheMaxSize(const C: TLRUCache): Integer;
function LRUCacheIsUnbounded(const C: TLRUCache): Boolean;

{ ==== FPC veneer over the value model (depth pass 2026-12-17) ====
  The Double routines above stay as they are. The routines below
  port the rest of functools for any Python value, modelled as
  TJsonValue (None, bool, int, float, str, list, dict with str
  keys), with callables as plain function pointers. }
type
  { Keyword arguments in call order (a Python dict of str keys). }
  TPyKwArgs = record
    Names: TStringArray;
    Values: array of TJsonValue;
  end;

  TPyCallable = function(const Args: array of TJsonValue;
    const Kw: TPyKwArgs): TJsonValue;
  TPyBinary = function(const A, B: TJsonValue): TJsonValue;
  TPyCompare = function(const A, B: TJsonValue): Integer;

function NoKw: TPyKwArgs;
function MakeKw(const Names: array of string;
  const Values: array of TJsonValue): TPyKwArgs;
{ The dict merge of A then B: A's keys in order with B's values where B has them,
  then B's new keys. }
function MergeKw(const A, B: TPyKwArgs): TPyKwArgs;

{ reduce(function, iterable[, initial]) over values. }
function ReduceV(Func: TPyBinary; const Items: array of TJsonValue): TJsonValue;
function ReduceVInit(Func: TPyBinary; const Items: array of TJsonValue;
  const Initial: TJsonValue): TJsonValue;

type
  { functools.partial (Modules/_functoolsmodule.c partial_new and
    partial_call): a partial of a partial is flattened. }
  TPartial = class
  private
    FFunc: TPyCallable;
    FArgs: array of TJsonValue;
    FKeywords: TPyKwArgs;
    function GetArg(I: Integer): TJsonValue;
    function GetArgCount: Integer;
  public
    constructor Create(AFunc: TPyCallable; const AArgs: array of TJsonValue;
      const AKeywords: TPyKwArgs);
    constructor CreateFrom(P: TPartial; const AArgs: array of TJsonValue;
      const AKeywords: TPyKwArgs);
    function Call(const CallArgs: array of TJsonValue;
      const CallKw: TPyKwArgs): TJsonValue;
    property Func: TPyCallable read FFunc;
    property ArgCount: Integer read GetArgCount;
    property Args[I: Integer]: TJsonValue read GetArg;
    property Keywords: TPyKwArgs read FKeywords;
  end;

  { functools.lru_cache / functools.cache over a TPyCallable, with
    the C implementation's key rules (_functoolsmodule.c
    lru_cache_make_key): untyped one-argument int/str calls use the
    bare value as key, everything else the argument tuple, so f(1)
    and f(1.0) are different entries while f(1.0) and f(True) share
    one. Unhashable arguments (list, dict) raise EFunctTypeError
    'unhashable type: ...'. NaN arguments are not supported (CPython
    compares them by identity). }
  TPyCacheInfo = record
    Hits, Misses: Int64;
    MaxSize: Int64;       { -1 = None (unbounded) }
    CurrSize: Int64;
  end;

  TLRUCacheV = class
  private
    type
      TEntry = record
        Key: string;
        Result: TJsonValue;
        Prev, Next: Integer;  { recency list, -1 = end }
        Used: Boolean;
      end;
    var
      FFunc: TPyCallable;
      FMaxSize: Int64;      { -1 = unbounded }
      FTyped: Boolean;
      FEntries: array of TEntry;
      FFree: array of Integer;
      FSlots: array of Integer;
      FHead, FTail: Integer; { LRU first, MRU last }
      FCount: Integer;
      FHits, FMisses: Int64;
    function MakeKey(const Args: array of TJsonValue;
      const Kw: TPyKwArgs): string;
    function Find(const Key: string): Integer;
    procedure Rehash;
    procedure Unlink(I: Integer);
    procedure AppendMRU(I: Integer);
    procedure Insert(const Key: string; const R: TJsonValue);
    procedure RemoveKey(I: Integer);
  public
    { MaxSize < 0 means 0, as in CPython; use CreateUnbounded for None. }
    constructor Create(AFunc: TPyCallable; MaxSize: Int64 = 128;
      Typed: Boolean = False);
    constructor CreateUnbounded(AFunc: TPyCallable; Typed: Boolean = False);
    function Call(const Args: array of TJsonValue;
      const Kw: TPyKwArgs): TJsonValue;
    function CacheInfo: TPyCacheInfo;
    procedure CacheClear;
    function Typed: Boolean;
    { cache_parameters(): a dict with maxsize and typed }
    function CacheParameters: TJsonValue;
  end;

{ functools.cache(func) = lru_cache(maxsize=None)(func). }
function CacheV(AFunc: TPyCallable): TLRUCacheV;

{ cmp_to_key for value lists: a stable sort by a comparator
  (negative = A first), as list.sort(key=cmp_to_key(cmp)). }
procedure SortWithComparatorV(const Items: array of TJsonValue;
  Cmp: TPyCompare; out Sorted: TJsonValueArray);

type
  { cmp_to_key(mycmp)(obj): a value whose comparisons ask Cmp. Compare is
    the answer of Cmp itself, and = and the others look at its sign.
    Python refuses hash() of it }
  TCmpKey = record
    Obj: TJsonValue;
    Cmp: TPyCompare;
    function Compare(const Other: TCmpKey): Integer;
    class operator = (const A, B: TCmpKey): Boolean;
    class operator <> (const A, B: TCmpKey): Boolean;
    class operator < (const A, B: TCmpKey): Boolean;
    class operator > (const A, B: TCmpKey): Boolean;
    class operator <= (const A, B: TCmpKey): Boolean;
    class operator >= (const A, B: TCmpKey): Boolean;
  end;

function CmpToKey(Cmp: TPyCompare; const Obj: TJsonValue): TCmpKey;

type
  { functools.total_ordering. A comparison returns False, True or
    NotImplemented. }
  TOrderResult = (orFalse, orTrue, orNotImplemented);
  TOrderOp = (ooLt, ooLe, ooGt, ooGe);
  TRichCompare = function(const A, B: TJsonValue): TOrderResult;
  TValueEqual = function(const A, B: TJsonValue): Boolean;

  TTotalOrdering = class
  private
    FOps: array[TOrderOp] of TRichCompare;
    FDefined: array[TOrderOp] of Boolean;
    FRoot: TOrderOp;
    FEq: TValueEqual;
    function Root(const A, B: TJsonValue): TOrderResult;
  public
    { Ops holds the comparisons the class defines (nil = not defined);
      Eq is the class's ==. Raises EFunctValueError when none is
      defined. }
    constructor Create(LtFn, LeFn, GtFn, GeFn: TRichCompare;
      Eq: TValueEqual);
    function Compare(Op: TOrderOp; const A, B: TJsonValue): TOrderResult;
    property RootOp: TOrderOp read FRoot;
  end;

  { functools.singledispatch over the value model's types. A class is
    registered by its name: object, NoneType, bool, int, float, str, list
    or dict, or an abstract class of collections.abc or numbers with its
    module ('collections.abc.Mapping', 'numbers.Integral'). A type without
    a function of its own takes that of the nearest class, as _find_impl
    chooses it; EFunctRuntimeError is raised where two abstract classes
    fit equally well. }
  TSingleDispatch = class
  private
    FName: string;
    FTypes: TStringArray;
    FFuncs: array of TPyCallable;
  public
    constructor Create(const FuncName: string; Default: TPyCallable);
    procedure Register(const TypeName: string; Fn: TPyCallable);
    { register(A | B, Fn), a union of classes }
    procedure Register(const TypeNames: array of string; Fn: TPyCallable);
    { the classes in .registry, in the order in which they came }
    function Registry: TStringArray;
    function DispatchFor(const TypeName: string): TPyCallable;
    function Call(const Args: array of TJsonValue;
      const Kw: TPyKwArgs): TJsonValue;
  end;

{ The class that a singledispatch function with these classes registered
  (object is always there) dispatches TypeName to. }
function DispatchClass(const TypeName: string;
  const Registered: array of string): string;

type
  { A method for partialmethod and singledispatchmethod: Obj is self (or,
    of a class method, whatever stands for the class). }
  TPyMethod = function(Obj: TObject; const Args: array of TJsonValue;
    const Kw: TPyKwArgs): TJsonValue;

  { functools.partialmethod: Call(Obj, ...) is obj.method(...). A
    partialmethod of a partialmethod is flattened. }
  TPartialMethod = class
  private
    FFunc: TPyMethod;
    FArgs: array of TJsonValue;
    FKeywords: TPyKwArgs;
    function GetArg(I: Integer): TJsonValue;
    function GetArgCount: Integer;
  public
    constructor Create(AFunc: TPyMethod; const AArgs: array of TJsonValue;
      const AKeywords: TPyKwArgs);
    constructor CreateFrom(P: TPartialMethod;
      const AArgs: array of TJsonValue; const AKeywords: TPyKwArgs);
    function Call(Obj: TObject; const CallArgs: array of TJsonValue;
      const CallKw: TPyKwArgs): TJsonValue;
    property Func: TPyMethod read FFunc;
    property ArgCount: Integer read GetArgCount;
    property Args[I: Integer]: TJsonValue read GetArg;
    property Keywords: TPyKwArgs read FKeywords;
  end;

  { functools.singledispatchmethod: the type of the first argument after
    self chooses the method. }
  TSingleDispatchMethod = class
  private
    FTypes: TStringArray;
    FFuncs: array of TPyMethod;
  public
    constructor Create(Default: TPyMethod);
    procedure Register(const TypeName: string; Fn: TPyMethod);
    function DispatchFor(const TypeName: string): TPyMethod;
    function Call(Obj: TObject; const Args: array of TJsonValue;
      const Kw: TPyKwArgs): TJsonValue;
  end;

  TPyGetter = function(Obj: TObject): TJsonValue;

  { functools.cached_property. The value is kept in the instance's
    __dict__, a dict that the object has as a TJsonValue; to compute it
    again, take the name out of that dict (del obj.name). }
  TCachedProperty = class
  private
    FFunc: TPyGetter;
    FAttrName: string;
    FNamed: Boolean;
  public
    constructor Create(AFunc: TPyGetter);
    { __set_name__: what the class body does with the attribute's name }
    procedure SetName(const Name: string);
    { __get__ of an instance whose __dict__ is InstanceDict; Obj goes to
      the function }
    function Get(Obj: TObject; var InstanceDict: TJsonValue): TJsonValue;
    property AttrName: string read FAttrName;
  end;

{ The Python type name of a value (NoneType, bool, int, float, str,
  list, dict). }
function PyTypeName(const V: TJsonValue): string;

{ functools.update_wrapper on attribute dicts (a function's
  __dict__-like view of __module__, __name__, ...): copies each
  assigned attribute Wrapped has, updates each updated attribute (a
  dict) from Wrapped's (missing -> empty dict), then sets __wrapped__. }
function WrapperAssignments: TStringArray;
function WrapperUpdates: TStringArray;
procedure UpdateWrapper(var Wrapper: TJsonValue; const Wrapped: TJsonValue);
procedure UpdateWrapperWith(var Wrapper: TJsonValue;
  const Wrapped: TJsonValue; const Assigned, Updated: TStringArray);

implementation

// ---- Reduce ---------------------------------------------------------------

function Reduce(const A: array of Double; Func: TBinaryFunc): Double;
var
  I: Integer;
begin
  if not Assigned(Func) then
    raise EFunctError.Create('reduce func must not be nil');
  if Length(A) = 0 then
    raise EFunctError.Create(
      'reduce() of empty iterable with no initial value');
  { the first value is the start }
  Result := A[0];
  for I := 1 to High(A) do
    Result := Func(Result, A[I]);
end;

function ReduceInit(const A: array of Double; Func: TBinaryFunc;
  Initial: Double): Double;
var
  I: Integer;
begin
  if not Assigned(Func) then
    raise EFunctError.Create('reduce func must not be nil');
  Result := Initial;
  for I := 0 to High(A) do
    Result := Func(Result, A[I]);
end;

// ---- Partial ----------------------------------------------------------------


function MakePartialBinary(Func: TBinaryFunc;
  Arg1: Double): TPartialBinary;
begin
  if not Assigned(Func) then
    raise EFunctError.Create('partial func must not be nil');
  Result.Func := Func;
  Result.Arg1 := Arg1;
  { not given yet }
  Result.Arg2 := 0.0;
  Result.HasArg2 := False;
end;

function MakePartialBinary2(Func: TBinaryFunc;
  Arg1, Arg2: Double): TPartialBinary;
begin
  Result := MakePartialBinary(Func, Arg1);
  Result.Arg2 := Arg2;
  Result.HasArg2 := True;
end;


function CallPartialBinary(const P: TPartialBinary): Double;
begin
  { the second one must be there now }
  if not P.HasArg2 then
    raise EFunctError.Create('partial requires 2 arguments');
  Result := P.Func(P.Arg1, P.Arg2);
end;

function CallPartialBinaryWith(const P: TPartialBinary;
  Arg2: Double): Double;
begin
  Result := P.Func(P.Arg1, Arg2);
end;

// ---- cmp_to_key adaptations ---------------------------------------------------

procedure SortWithComparator(const A: array of Double;
  Cmp: TCompareFunc; out Result: TDoubleArray);
var
  I, J: Integer;
  V: Double;
begin
  if not Assigned(Cmp) then
    raise EFunctError.Create('comparator must not be nil');
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := A[I];
  { stable insertion sort by comparator }
  for I := 1 to High(Result) do
  begin
    V := Result[I];
    J := I - 1;
    { only move those that are really larger, so equal ones keep their order }
    while (J >= 0) and (Cmp(Result[J], V) > 0) do
    begin
      Result[J + 1] := Result[J];
      Dec(J);
    end;
    Result[J + 1] := V;
  end;
end;

procedure SortByKey(const A: array of Double; Key: TKeyFunc;
  out Result: TDoubleArray);
var
  Keys: TDoubleArray = nil;
  I, J: Integer;
  KV, V: Double;
begin
  Result := nil;
  SetLength(Result, Length(A));
  SetLength(Keys, Length(A));
  for I := 0 to High(A) do
  begin
    Result[I] := A[I];
    { without a key the value itself counts }
    if Assigned(Key) then
      Keys[I] := Key(A[I])
    else
      Keys[I] := A[I];
  end;
  { stable insertion sort by key }
  for I := 1 to High(Result) do
  begin
    V := Result[I];
    KV := Keys[I];
    J := I - 1;
    { values and keys move together }
    while (J >= 0) and (Keys[J] > KV) do
    begin
      Result[J + 1] := Result[J];
      Keys[J + 1] := Keys[J];
      Dec(J);
    end;
    Result[J + 1] := V;
    Keys[J + 1] := KV;
  end;
end;

// ---- lru_cache adaptation ----------------------------------------------------

procedure CacheTouch(var C: TLRUCache; X: Double);
var
  I, J: Integer;
begin
  { look for the value, then close the gap }
  for I := 0 to High(C.Order) do
    if C.Order[I] = X then
    begin
      for J := I to High(C.Order) - 1 do
        C.Order[J] := C.Order[J + 1];
      { the last one is the one used last }
      C.Order[High(C.Order)] := X;
      Exit;
    end;
end;

procedure CacheEvictLRU(var C: TLRUCache);
var
  I: Integer;
begin
  { the first one was not used for the longest time }
  HashMapDelete(C.Map, DoubleKeyBytes(C.Order[0]));
  for I := 0 to High(C.Order) - 1 do
    C.Order[I] := C.Order[I + 1];
  SetLength(C.Order, Length(C.Order) - 1);
end;

function LRUCacheCreate(Func: TKeyFunc; MaxSize: Integer): TLRUCache;
begin
  if not Assigned(Func) then
    raise EFunctError.Create('lru_cache func must not be nil');
  Result.Func := Func;
  if MaxSize < 0 then
    MaxSize := 0;  { CPython 3.12: negative maxsize behaves as 0 }
  Result.MaxSize := MaxSize;
  Result.Unbounded := False;
  HashMapInit(Result.Map);
  Result.Order := nil;
  Result.Hits := 0;
  Result.Misses := 0;
end;

function LRUCacheCreateUnbounded(Func: TKeyFunc): TLRUCache;
begin
  Result := LRUCacheCreate(Func, 0);
  Result.Unbounded := True;
end;

function LRUCacheCreateDefault(Func: TKeyFunc): TLRUCache;
begin
  Result := LRUCacheCreate(Func, 128);
end;

function LRUCacheCall(var C: TLRUCache; X: Double): Double;
var
  Found: Boolean;
begin
  if Assigned(C.Func) = False then
    raise EFunctError.Create('lru_cache func must not be nil');
  { a cache without room only counts }
  if (not C.Unbounded) and (C.MaxSize = 0) then
  begin
    Inc(C.Misses);
    Result := C.Func(X);
    Exit;
  end;
  { also gives the result, if there is one }
  Found := HashMapGetDouble(C.Map, X, Result);
  if Found then
  begin
    Inc(C.Hits);
    CacheTouch(C, X);
  end
  else
  begin
    Inc(C.Misses);
    Result := C.Func(X);
    HashMapPutDouble(C.Map, X, Result);
    { a new one is the last one used }
    SetLength(C.Order, Length(C.Order) + 1);
    C.Order[High(C.Order)] := X;
    { one too many now }
    if (not C.Unbounded) and (Length(C.Order) > C.MaxSize) then
      CacheEvictLRU(C);
  end;
end;

procedure LRUCacheClear(var C: TLRUCache);
begin
  HashMapClear(C.Map);
  C.Order := nil;
  C.Hits := 0;
  C.Misses := 0;
end;

function LRUCacheHits(const C: TLRUCache): Int64;
begin
  Result := C.Hits;
end;

function LRUCacheMisses(const C: TLRUCache): Int64;
begin
  Result := C.Misses;
end;

function LRUCacheSize(const C: TLRUCache): Integer;
begin
  Result := Length(C.Order);
end;

function LRUCacheMaxSize(const C: TLRUCache): Integer;
begin
  if C.Unbounded then
    { -1 stands for None }
    Result := -1
  else
    Result := C.MaxSize;
end;

function LRUCacheIsUnbounded(const C: TLRUCache): Boolean;
begin
  Result := C.Unbounded;
end;


// ==== FPC veneer over the value model (depth pass 2026-12-17) ====

function NoKw: TPyKwArgs;
begin
  Result.Names := nil;
  Result.Values := nil;
end;

function MakeKw(const Names: array of string;
  const Values: array of TJsonValue): TPyKwArgs;
var
  I: Integer;
begin
  Result := NoKw;
  SetLength(Result.Names, Length(Names));
  SetLength(Result.Values, Length(Names));
  for I := 0 to High(Names) do
  begin
    Result.Names[I] := Names[I];
    Result.Values[I] := Values[I];
  end;
end;

function MergeKw(const A, B: TPyKwArgs): TPyKwArgs;
var
  I, J: Integer;
  Found: Boolean;
begin
  Result := NoKw;
  { a copy, as A must stay as it was }
  Result.Names := Copy(A.Names, 0, Length(A.Names));
  Result.Values := Copy(A.Values, 0, Length(A.Values));
  for I := 0 to High(B.Names) do
  begin
    Found := False;
    for J := 0 to High(Result.Names) do
      { the same name: B wins }
      if Result.Names[J] = B.Names[I] then
      begin
        Result.Values[J] := B.Values[I];
        Found := True;
        Break;
      end;
    { a new name comes at the end }
    if not Found then
    begin
      SetLength(Result.Names, Length(Result.Names) + 1);
      SetLength(Result.Values, Length(Result.Values) + 1);
      Result.Names[High(Result.Names)] := B.Names[I];
      Result.Values[High(Result.Values)] := B.Values[I];
    end;
  end;
end;

function PyTypeName(const V: TJsonValue): string;
begin
  case V.Kind of
    jkNull: Result := 'NoneType';
    jkBool: Result := 'bool';
    jkNumber:
      { Json has one kind for both }
      if V.IsInt then
        Result := 'int'
      else
        Result := 'float';
    jkString: Result := 'str';
    jkArray: Result := 'list';
    jkObject: Result := 'dict';
  else
    Result := 'object';
  end;
end;

// ---- reduce ----

function ReduceV(Func: TPyBinary; const Items: array of TJsonValue): TJsonValue;
var
  I: Integer;
begin
  if not Assigned(Func) then
    raise EFunctError.Create('reduce func must not be nil');
  if Length(Items) = 0 then
    raise EFunctTypeError.Create(
      'reduce() of empty iterable with no initial value');
  { the first value is the start }
  Result := Items[0];
  for I := 1 to High(Items) do
    Result := Func(Result, Items[I]);
end;

function ReduceVInit(Func: TPyBinary; const Items: array of TJsonValue;
  const Initial: TJsonValue): TJsonValue;
var
  I: Integer;
begin
  if not Assigned(Func) then
    raise EFunctError.Create('reduce func must not be nil');
  Result := Initial;
  for I := 0 to High(Items) do
    Result := Func(Result, Items[I]);
end;

// ---- partial ----

constructor TPartial.Create(AFunc: TPyCallable;
  const AArgs: array of TJsonValue; const AKeywords: TPyKwArgs);
var
  I: Integer;
begin
  inherited Create;
  if not Assigned(AFunc) then
    raise EFunctTypeError.Create('the first argument must be callable');
  FFunc := AFunc;
  SetLength(FArgs, Length(AArgs));
  for I := 0 to High(AArgs) do
    FArgs[I] := AArgs[I];
  { a copy of its own }
  FKeywords := MergeKw(NoKw, AKeywords);
end;

constructor TPartial.CreateFrom(P: TPartial;
  const AArgs: array of TJsonValue; const AKeywords: TPyKwArgs);
var
  I, N: Integer;
begin
  inherited Create;
  FFunc := P.FFunc;
  { first the old arguments, then the new ones }
  N := Length(P.FArgs);
  SetLength(FArgs, N + Length(AArgs));
  for I := 0 to N - 1 do
    FArgs[I] := P.FArgs[I];
  for I := 0 to High(AArgs) do
    FArgs[N + I] := AArgs[I];
  { the new names win }
  FKeywords := MergeKw(P.FKeywords, AKeywords);
end;

function TPartial.GetArg(I: Integer): TJsonValue;
begin
  Result := FArgs[I];
end;

function TPartial.GetArgCount: Integer;
begin
  Result := Length(FArgs);
end;

function TPartial.Call(const CallArgs: array of TJsonValue;
  const CallKw: TPyKwArgs): TJsonValue;
var
  All: array of TJsonValue = nil;
  I, N: Integer;
begin
  { the fixed arguments come first }
  N := Length(FArgs);
  SetLength(All, N + Length(CallArgs));
  for I := 0 to N - 1 do
    All[I] := FArgs[I];
  for I := 0 to High(CallArgs) do
    All[N + I] := CallArgs[I];
  { names from the call win }
  Result := FFunc(All, MergeKw(FKeywords, CallKw));
end;

// ---- lru_cache ----

{ An element of a cache key, equal exactly when the Python values
  compare equal (1 == 1.0 == True, 0.0 == -0.0). }
function KeyPart(const V: TJsonValue): string;
var
  D: Double;
begin
  case V.Kind of
    jkNull: Result := 'N';
    { True is equal to 1, so both get the letter n }
    jkBool: Result := 'n' + IntToStr(Ord(V.BoolValue));
    jkNumber:
      if V.IsInt then
        Result := 'n' + IntToStr(V.IntValue)
      else
      begin
        D := V.NumberValue;
        { a whole number is equal to the same int }
        if (D = Int(D)) and (D >= -9223372036854775808.0) and
          (D < 9223372036854775808.0) then
          Result := 'n' + IntToStr(Trunc(D))
        else
          Result := 'f' + IntToHex(PInt64(@D)^, 16);  { exact bits }
      end;
    { with the length, so no text can look like two parts }
    jkString: Result := 's' + IntToStr(Length(V.StringValue)) + ':' +
      V.StringValue;
  else
    raise EFunctTypeError.Create(Format('unhashable type: ''%s''',
      [PyTypeName(V)]));
  end;
end;

function KeyHash(const S: string): LongWord;
var
  I: Integer;
begin
  { the hash FNV-1a, which must be allowed to overflow }
  Result := 2166136261;
  {$PUSH}{$Q-}{$R-}
  for I := 1 to Length(S) do
  begin
    Result := Result xor Ord(S[I]);
    Result := Result * 16777619;
  end;
  {$POP}
end;

constructor TLRUCacheV.Create(AFunc: TPyCallable; MaxSize: Int64;
  Typed: Boolean);
var
  I: Integer;
begin
  inherited Create;
  if not Assigned(AFunc) then
    raise EFunctTypeError.Create('Expected first argument to be an ' +
      'integer, a callable, or None');
  FFunc := AFunc;
  if MaxSize < 0 then
    MaxSize := 0;
  FMaxSize := MaxSize;
  FTyped := Typed;
  FHead := -1;
  FTail := -1;
  { the size must be a power of 2 }
  SetLength(FSlots, 16);
  for I := 0 to High(FSlots) do
    FSlots[I] := -1;
end;

constructor TLRUCacheV.CreateUnbounded(AFunc: TPyCallable; Typed: Boolean);
begin
  Create(AFunc, 0, Typed);
  { -1 stands for None }
  FMaxSize := -1;
end;

function CacheV(AFunc: TPyCallable): TLRUCacheV;
begin
  Result := TLRUCacheV.CreateUnbounded(AFunc, False);
end;

function TLRUCacheV.CacheParameters: TJsonValue;
var
  Size, IsTyped: TJsonValue;
begin
  Size := Json.JsonNull;
  { -1 stands for None }
  if FMaxSize >= 0 then
    Size := Json.JsonInt(FMaxSize);
  IsTyped := Json.JsonBool(FTyped);
  Result := Json.JsonObject(TStringArray.Create('maxsize', 'typed'),
    [Size, IsTyped]);
end;

function TLRUCacheV.Typed: Boolean;
begin
  Result := FTyped;
end;

{ lru_cache_make_key: the bare argument for an untyped call with one
  exact int or str argument and no keywords, else the tuple args +
  (kwd_mark,) + keyword items [+ argument types]. }
function TLRUCacheV.MakeKey(const Args: array of TJsonValue;
  const Kw: TPyKwArgs): string;
var
  I: Integer;
begin
  { the most common case gets a short key }
  if (not FTyped) and (Length(Kw.Names) = 0) and (Length(Args) = 1) and
    ((Args[0].Kind = jkString) or
     ((Args[0].Kind = jkNumber) and Args[0].IsInt)) then
    Exit('B' + KeyPart(Args[0]));
  { a letter of its own, so it cannot be equal to the short form }
  Result := 'T';
  for I := 0 to High(Args) do
    Result := Result + '|' + KeyPart(Args[I]);
  if Length(Kw.Names) > 0 then
  begin
    { marks where the names begin }
    Result := Result + '|M';
    for I := 0 to High(Kw.Names) do
      Result := Result + '|s' + IntToStr(Length(Kw.Names[I])) + ':' +
        Kw.Names[I] + '|' + KeyPart(Kw.Values[I]);
  end;
  { with types 1 and 1.0 are two entries }
  if FTyped then
  begin
    for I := 0 to High(Args) do
      Result := Result + '|t' + PyTypeName(Args[I]);
    for I := 0 to High(Kw.Values) do
      Result := Result + '|t' + PyTypeName(Kw.Values[I]);
  end;
end;

function TLRUCacheV.Find(const Key: string): Integer;
var
  Mask, Slot: LongWord;
begin
  { the size is a power of 2, so this is the same as mod }
  Mask := LongWord(Length(FSlots) - 1);
  Slot := KeyHash(Key) and Mask;
  while FSlots[Slot] <> -1 do
  begin
    if (FSlots[Slot] >= 0) and (FEntries[FSlots[Slot]].Key = Key) then
      Exit(FSlots[Slot]);
    { the next place, and from the end back to the start }
    Slot := (Slot + 1) and Mask;
  end;
  Result := -1;
end;

procedure TLRUCacheV.Rehash;
var
  I: Integer;
  Mask, Slot: LongWord;
begin
  { at most half full, so there are always free places }
  while 2 * (FCount + 1) > Length(FSlots) do
    SetLength(FSlots, 2 * Length(FSlots));
  { empty it and put all in again }
  for I := 0 to High(FSlots) do
    FSlots[I] := -1;
  Mask := LongWord(Length(FSlots) - 1);
  for I := 0 to High(FEntries) do
    if FEntries[I].Used then
    begin
      Slot := KeyHash(FEntries[I].Key) and Mask;
      while FSlots[Slot] <> -1 do
        Slot := (Slot + 1) and Mask;
      FSlots[Slot] := I;
    end;
end;

procedure TLRUCacheV.Unlink(I: Integer);
begin
  { the one before now leads to the one after }
  if FEntries[I].Prev >= 0 then
    FEntries[FEntries[I].Prev].Next := FEntries[I].Next
  else
    FHead := FEntries[I].Next;
  if FEntries[I].Next >= 0 then
    FEntries[FEntries[I].Next].Prev := FEntries[I].Prev
  else
    FTail := FEntries[I].Prev;
end;

procedure TLRUCacheV.AppendMRU(I: Integer);
begin
  { behind the last one, which was used just before }
  FEntries[I].Prev := FTail;
  FEntries[I].Next := -1;
  if FTail >= 0 then
    FEntries[FTail].Next := I
  else
    FHead := I;
  FTail := I;
end;

procedure TLRUCacheV.Insert(const Key: string; const R: TJsonValue);
var
  I: Integer;
  Mask, Slot: LongWord;
begin
  { first take a place that was given back }
  if Length(FFree) > 0 then
  begin
    I := FFree[High(FFree)];
    SetLength(FFree, Length(FFree) - 1);
  end
  else
  begin
    SetLength(FEntries, Length(FEntries) + 1);
    I := High(FEntries);
  end;
  FEntries[I].Key := Key;
  FEntries[I].Result := R;
  FEntries[I].Used := True;
  AppendMRU(I);
  Inc(FCount);
  { also makes it larger }
  if 2 * (FCount + 1) > Length(FSlots) then
    Rehash
  else
  begin
    Mask := LongWord(Length(FSlots) - 1);
    Slot := KeyHash(Key) and Mask;
    while FSlots[Slot] >= 0 do
      Slot := (Slot + 1) and Mask;
    FSlots[Slot] := I;
  end;
end;

procedure TLRUCacheV.RemoveKey(I: Integer);
begin
  { out of the order first }
  Unlink(I);
  FEntries[I].Used := False;
  FEntries[I].Key := '';
  { let go of the value }
  FEntries[I].Result := JsonNull;
  SetLength(FFree, Length(FFree) + 1);
  FFree[High(FFree)] := I;
  Dec(FCount);
  { a gap in the table would break the search }
  Rehash;
end;

function TLRUCacheV.Call(const Args: array of TJsonValue;
  const Kw: TPyKwArgs): TJsonValue;
var
  Key: string;
  I: Integer;
begin
  if FMaxSize = 0 then
  begin
    { uncached_lru_cache_wrapper }
    Inc(FMisses);
    Exit(FFunc(Args, Kw));
  end;
  Key := MakeKey(Args, Kw);
  I := Find(Key);
  if I >= 0 then
  begin
    { without a limit the order does not matter }
    if FMaxSize > 0 then
    begin
      Unlink(I);
      AppendMRU(I);
    end;
    Inc(FHits);
    Exit(FEntries[I].Result);
  end;
  { count before the call, as Python does }
  Inc(FMisses);
  Result := FFunc(Args, Kw);
  { the function can have called itself }
  if Find(Key) >= 0 then
    Exit;  { added meanwhile by a reentrant call }
  if (FMaxSize > 0) and (FCount >= FMaxSize) then
    RemoveKey(FHead);  { evict the least recently used entry }
  Insert(Key, Result);
end;

function TLRUCacheV.CacheInfo: TPyCacheInfo;
begin
  { a copy of the numbers }
  Result.Hits := FHits;
  Result.Misses := FMisses;
  Result.MaxSize := FMaxSize;
  Result.CurrSize := FCount;
end;

procedure TLRUCacheV.CacheClear;
var
  I: Integer;
begin
  FEntries := nil;
  FFree := nil;
  for I := 0 to High(FSlots) do
    FSlots[I] := -1;
  FHead := -1;
  FTail := -1;
  FCount := 0;
  FHits := 0;
  FMisses := 0;
end;

// ---- cmp_to_key ----

procedure SortWithComparatorV(const Items: array of TJsonValue;
  Cmp: TPyCompare; out Sorted: TJsonValueArray);
var
  Tmp: TJsonValueArray = nil;

  procedure MergeSort(Lo, Hi: Integer);
  var
    Mid, I, J, K: Integer;
  begin
    { none or one value }
    if Hi - Lo < 2 then
      Exit;
    { first both halves, then put them together }
    Mid := (Lo + Hi) div 2;
    MergeSort(Lo, Mid);
    MergeSort(Mid, Hi);
    I := Lo;
    J := Mid;
    K := Lo;
    while (I < Mid) and (J < Hi) do
    begin
      { take from the right only when strictly smaller: stable }
      if Cmp(Sorted[J], Sorted[I]) < 0 then
      begin
        Tmp[K] := Sorted[J];
        Inc(J);
      end
      else
      begin
        Tmp[K] := Sorted[I];
        Inc(I);
      end;
      Inc(K);
    end;
    { what is left of one half }
    while I < Mid do
    begin
      Tmp[K] := Sorted[I];
      Inc(I);
      Inc(K);
    end;
    while J < Hi do
    begin
      Tmp[K] := Sorted[J];
      Inc(J);
      Inc(K);
    end;
    for K := Lo to Hi - 1 do
      Sorted[K] := Tmp[K];
  end;

var
  I: Integer;
begin
  if not Assigned(Cmp) then
    raise EFunctError.Create('comparator must not be nil');
  Sorted := nil;
  SetLength(Sorted, Length(Items));
  SetLength(Tmp, Length(Items));
  for I := 0 to High(Items) do
    { work on a copy }
    Sorted[I] := Items[I];
  MergeSort(0, Length(Sorted));
end;

{ ---- cmp_to_key ---- }

function CmpToKey(Cmp: TPyCompare; const Obj: TJsonValue): TCmpKey;
begin
  if not Assigned(Cmp) then
    raise EFunctError.Create('comparator must not be nil');
  Result.Cmp := Cmp;
  Result.Obj := Obj;
end;

function TCmpKey.Compare(const Other: TCmpKey): Integer;
begin
  Result := Cmp(Obj, Other.Obj);
end;

class operator TCmpKey.= (const A, B: TCmpKey): Boolean;
begin
  Result := A.Compare(B) = 0;
end;

class operator TCmpKey.<> (const A, B: TCmpKey): Boolean;
begin
  Result := A.Compare(B) <> 0;
end;

class operator TCmpKey.< (const A, B: TCmpKey): Boolean;
begin
  Result := A.Compare(B) < 0;
end;

class operator TCmpKey.> (const A, B: TCmpKey): Boolean;
begin
  Result := A.Compare(B) > 0;
end;

class operator TCmpKey.<= (const A, B: TCmpKey): Boolean;
begin
  Result := A.Compare(B) <= 0;
end;

class operator TCmpKey.>= (const A, B: TCmpKey): Boolean;
begin
  Result := A.Compare(B) >= 0;
end;

// ---- total_ordering ----

constructor TTotalOrdering.Create(LtFn, LeFn, GtFn, GeFn: TRichCompare;
  Eq: TValueEqual);
var
  Op: TOrderOp;
begin
  inherited Create;
  FOps[ooLt] := LtFn;
  FOps[ooLe] := LeFn;
  FOps[ooGt] := GtFn;
  FOps[ooGe] := GeFn;
  FEq := Eq;
  for Op := Low(TOrderOp) to High(TOrderOp) do
    FDefined[Op] := Assigned(FOps[Op]);
  { root = max(roots) by name: '__lt__' > '__le__' > '__gt__' > '__ge__' }
  if FDefined[ooLt] then
    FRoot := ooLt
  else if FDefined[ooLe] then
    FRoot := ooLe
  else if FDefined[ooGt] then
    FRoot := ooGt
  else if FDefined[ooGe] then
    FRoot := ooGe
  else
    raise EFunctValueError.Create(
      'must define at least one ordering operation: < > <= >=');
end;

{ the one that the user has defined, the others follow from it }
function TTotalOrdering.Root(const A, B: TJsonValue): TOrderResult;
begin
  Result := FOps[FRoot](A, B);
end;

function BoolRes(B: Boolean): TOrderResult;
begin
  if B then
    Result := orTrue
  else
    Result := orFalse;
end;

function TTotalOrdering.Compare(Op: TOrderOp;
  const A, B: TJsonValue): TOrderResult;
var
  R: TOrderResult;
  T: Boolean;
begin
  { the user has it, so nothing has to be derived }
  if FDefined[Op] then
    Exit(FOps[Op](A, B));
  R := Root(A, B);
  { the two cannot be compared }
  if R = orNotImplemented then
    Exit(R);
  T := R = orTrue;
  { the names at the right are those of Python }
  case FRoot of
    ooLt:
      case Op of
        ooGt: Result := BoolRes((not T) and not FEq(A, B));  { _gt_from_lt }
        ooLe: Result := BoolRes(T or FEq(A, B));             { _le_from_lt }
      else
        Result := BoolRes(not T);                            { _ge_from_lt }
      end;
    ooLe:
      case Op of
        ooGe: Result := BoolRes((not T) or FEq(A, B));       { _ge_from_le }
        ooLt: Result := BoolRes(T and not FEq(A, B));        { _lt_from_le }
      else
        Result := BoolRes(not T);                            { _gt_from_le }
      end;
    ooGt:
      case Op of
        ooLt: Result := BoolRes((not T) and not FEq(A, B));  { _lt_from_gt }
        ooGe: Result := BoolRes(T or FEq(A, B));             { _ge_from_gt }
      else
        Result := BoolRes(not T);                            { _le_from_gt }
      end;
  else
    case Op of
      ooLe: Result := BoolRes((not T) or FEq(A, B));         { _le_from_ge }
      ooGt: Result := BoolRes(T and not FEq(A, B));          { _gt_from_ge }
    else
      Result := BoolRes(not T);                              { _lt_from_ge }
    end;
  end;
end;

// ---- singledispatch ----

// ---- which class singledispatch takes ----

type
  { a class: its name, and the classes that are its bases, its __mro__,
    its __subclasses__() and those that issubclass() is true for }
  TClassRow = record
    Name, Bases, Mro, Subclasses, Supers: string;
    Abstract: Boolean;
  end;
  TClassList = array of Integer;
  TClassLists = array of TClassList;

{$I functools_classes.inc}

function ClassList(const Numbers: string): TClassList;
var
  Parts: TStringArray;
  I: Integer;
begin
  Result := nil;
  if Numbers = '' then
    Exit;
  Parts := Numbers.Split([' ']);
  SetLength(Result, Length(Parts));
  for I := 0 to High(Parts) do
    Result[I] := StrToInt(Parts[I]);
end;

function ClassIndex(const Name: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(ClassTable) do
    if ClassTable[I].Name = Name then
      Exit(I);
  Result := -1;
end;

function Has(const L: TClassList; C: Integer): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(L) do
    if L[I] = C then
      Exit(True);
  Result := False;
end;

procedure Add(var L: TClassList; C: Integer);
begin
  SetLength(L, Length(L) + 1);
  L[High(L)] := C;
end;

procedure AddList(var Lists: TClassLists; const L: TClassList);
begin
  SetLength(Lists, Length(Lists) + 1);
  Lists[High(Lists)] := Copy(L);
end;

function IsSubclass(C, Base: Integer): Boolean;
begin
  Result := Has(ClassList(ClassTable[C].Supers), Base);
end;

function Mro(C: Integer): TClassList;
begin
  Result := ClassList(ClassTable[C].Mro);
end;

{ _c3_merge }
function C3Merge(const Lists: TClassLists): TClassList;
var
  Sequences: TClassLists;
  I, J, N, Candidate: Integer;
begin
  Result := nil;
  { the lists get shorter, so work on a copy }
  Sequences := Copy(Lists);
  repeat
    { purge empty sequences }
    N := 0;
    for I := 0 to High(Sequences) do
      if Length(Sequences[I]) > 0 then
      begin
        Sequences[N] := Sequences[I];
        Inc(N);
      end;
    SetLength(Sequences, N);
    if N = 0 then
      Exit;
    { find merge candidates among seq heads }
    Candidate := -1;
    for I := 0 to High(Sequences) do
    begin
      Candidate := Sequences[I][0];
      for J := 0 to High(Sequences) do
        { it must not come behind the first place in any list }
        if Has(Copy(Sequences[J], 1, MaxInt), Candidate) then
        begin
          { reject the current head, it appears later }
          Candidate := -1;
          Break;
        end;
      if Candidate >= 0 then
        Break;
    end;
    if Candidate < 0 then
      { DOWNPORT: raise -> error code }
      raise EFunctRuntimeError.Create('Inconsistent hierarchy');
    Add(Result, Candidate);
    { remove the chosen candidate }
    { it is always at the start }
    for I := 0 to High(Sequences) do
      if Sequences[I][0] = Candidate then
        Sequences[I] := Copy(Sequences[I], 1, MaxInt);
  until False;
end;

{ _c3_mro }
function C3Mro(C: Integer; const Abcs: TClassList): TClassList;
var
  Bases, Rest, ExplicitBases, AbstractBases, OtherBases, Own: TClassList;
  Lists: TClassLists;
  I, J, Boundary: Integer;
  ByBase: Boolean;
begin
  Bases := ClassList(ClassTable[C].Bases);
  { Bases up to the last explicit ABC are considered first. }
  Boundary := 0;
  for I := 0 to High(Bases) do
    { the last one that is abstract counts }
    if ClassTable[Bases[I]].Abstract then
      Boundary := I + 1;
  ExplicitBases := Copy(Bases, 0, Boundary);
  OtherBases := Copy(Bases, Boundary, MaxInt);
  AbstractBases := nil;
  Rest := nil;
  for I := 0 to High(Abcs) do
  begin
    ByBase := False;
    for J := 0 to High(Bases) do
      if IsSubclass(Bases[J], Abcs[I]) then
        ByBase := True;
    { If the class introduces behaviour described by an ABC, insert said ABC
      to its MRO. }
    if IsSubclass(C, Abcs[I]) and not ByBase then
      Add(AbstractBases, Abcs[I])
    else
      Add(Rest, Abcs[I]);
  end;
  Own := nil;
  { the class itself comes first }
  Add(Own, C);
  Lists := nil;
  AddList(Lists, Own);
  { then the orders of all bases }
  for I := 0 to High(ExplicitBases) do
    AddList(Lists, C3Mro(ExplicitBases[I], Rest));
  for I := 0 to High(AbstractBases) do
    AddList(Lists, C3Mro(AbstractBases[I], Rest));
  for I := 0 to High(OtherBases) do
    AddList(Lists, C3Mro(OtherBases[I], Rest));
  { and at last the bases in their own order }
  AddList(Lists, ExplicitBases);
  AddList(Lists, AbstractBases);
  AddList(Lists, OtherBases);
  Result := C3Merge(Lists);
end;

{ _compose_mro }
function ComposeMro(C: Integer; const Types: TClassList): TClassList;
var
  Bases, Related, Useful, Composed, Subclasses, SubMro: TClassList;
  Found: TClassLists;
  I, J, K: Integer;
  StrictBase: Boolean;
begin
  Bases := Mro(C);
  Related := nil;
  for I := 0 to High(Types) do
    { the class behaves like it, but it is no real base }
    if not Has(Bases, Types[I]) and IsSubclass(C, Types[I]) then
      Add(Related, Types[I]);
  { Remove entries which are strict bases of other entries (they will end up
    in the MRO anyway). }
  Useful := nil;
  for I := 0 to High(Related) do
  begin
    StrictBase := False;
    for J := 0 to High(Related) do
      if (Related[J] <> Related[I]) and Has(Mro(Related[J]), Related[I]) then
        StrictBase := True;
    if not StrictBase then
      Add(Useful, Related[I]);
  end;
  { Subclasses of the ABCs in Useful which are also implemented by the class
    can be used to stabilize ABC ordering. }
  Composed := nil;
  for I := 0 to High(Useful) do
  begin
    Found := nil;
    Subclasses := ClassList(ClassTable[Useful[I]].Subclasses);
    for J := 0 to High(Subclasses) do
      if not Has(Bases, Subclasses[J]) and IsSubclass(C, Subclasses[J]) then
      begin
        SubMro := nil;
        { only those that are of use }
        for K in Mro(Subclasses[J]) do
          if Has(Useful, K) then
            Add(SubMro, K);
        AddList(Found, SubMro);
      end;
    if Found = nil then
    begin
      Add(Composed, Useful[I]);
      Continue;
    end;
    { Favor subclasses with the biggest number of useful bases }
    for J := 1 to High(Found) do
    { sort them by length, the longest first }
    begin
      SubMro := Found[J];
      K := J - 1;
      while (K >= 0) and (Length(Found[K]) < Length(SubMro)) do
      begin
        Found[K + 1] := Found[K];
        Dec(K);
      end;
      Found[K + 1] := SubMro;
    end;
    for J := 0 to High(Found) do
      { each one once }
      for K in Found[J] do
        if not Has(Composed, K) then
          Add(Composed, K);
  end;
  Result := C3Mro(C, Composed);
end;

function ClassRepr(C: Integer): string;
begin
  Result := '<class ''' + ClassTable[C].Name + '''>';
end;

{ dispatch, and _find_impl }
function DispatchClass(const TypeName: string;
  const Registered: array of string): string;
var
  C, I, T, Match: Integer;
  Types, OwnMro: TClassList;
begin
  { the class itself is registered }
  for I := 0 to High(Registered) do
    if Registered[I] = TypeName then
      Exit(TypeName);
  { its own row in the table }
  C := ClassIndex(TypeName);
  { not known, or object itself }
  if C <= 0 then
    Exit('object');
  Types := nil;
  { object is always there }
  Add(Types, ClassIndex('object'));
  for I := 0 to High(Registered) do
  begin
    T := ClassIndex(Registered[I]);
    if (T >= 0) and not Has(Types, T) then
      Add(Types, T);
  end;
  OwnMro := Mro(C);
  Match := -1;
  { the first one in this order that is registered }
  for T in ComposeMro(C, Types) do
  begin
    if Match >= 0 then
    begin
      { If the match is an implicit ABC but there is another unrelated,
        equally matching implicit ABC, refuse the temptation to guess. }
      if Has(Types, T) and not Has(OwnMro, T) and not Has(OwnMro, Match) and
        not IsSubclass(Match, T) then
        { DOWNPORT: raise -> error code }
        raise EFunctRuntimeError.Create('Ambiguous dispatch: ' +
          ClassRepr(Match) + ' or ' + ClassRepr(T));
      Break;
    end;
    if Has(Types, T) then
      Match := T;
  end;
  Result := ClassTable[Match].Name;
end;

constructor TSingleDispatch.Create(const FuncName: string;
  Default: TPyCallable);
begin
  inherited Create;
  FName := FuncName;
  { the function for all other types }
  Register('object', Default);
end;

procedure TSingleDispatch.Register(const TypeName: string; Fn: TPyCallable);
var
  I: Integer;
begin
  { a new function for a type we have }
  for I := 0 to High(FTypes) do
    if FTypes[I] = TypeName then
    begin
      FFuncs[I] := Fn;
      Exit;
    end;
  SetLength(FTypes, Length(FTypes) + 1);
  SetLength(FFuncs, Length(FFuncs) + 1);
  FTypes[High(FTypes)] := TypeName;
  FFuncs[High(FFuncs)] := Fn;
end;

procedure TSingleDispatch.Register(const TypeNames: array of string;
  Fn: TPyCallable);
var
  I: Integer;
begin
  for I := 0 to High(TypeNames) do
    Register(TypeNames[I], Fn);
end;

function TSingleDispatch.Registry: TStringArray;
begin
  Result := System.Copy(FTypes);
end;

function TSingleDispatch.DispatchFor(const TypeName: string): TPyCallable;
var
  Chosen: string;
  I: Integer;
begin
  Result := nil;
  Chosen := DispatchClass(TypeName, FTypes);
  for I := 0 to High(FTypes) do
    if FTypes[I] = Chosen then
      Exit(FFuncs[I]);
end;

function TSingleDispatch.Call(const Args: array of TJsonValue;
  const Kw: TPyKwArgs): TJsonValue;
begin
  if Length(Args) = 0 then
    raise EFunctTypeError.Create(FName +
      ' requires at least 1 positional argument');
  { the type of the first argument decides }
  Result := DispatchFor(PyTypeName(Args[0]))(Args, Kw);
end;

// ---- update_wrapper ----

function WrapperAssignments: TStringArray;
begin
  Result := nil;
  SetLength(Result, 6);
  Result[0] := '__module__';
  Result[1] := '__name__';
  Result[2] := '__qualname__';
  Result[3] := '__doc__';
  Result[4] := '__annotations__';
  Result[5] := '__type_params__';
end;

function WrapperUpdates: TStringArray;
begin
  Result := nil;
  SetLength(Result, 1);
  Result[0] := '__dict__';
end;

function AttrIndex(const D: TJsonValue; const Name: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(D.Keys) do
    if D.Keys[I] = Name then
      Exit(I);
  Result := -1;
end;

procedure SetAttr(var D: TJsonValue; const Name: string;
  const V: TJsonValue);
var
  I: Integer;
begin
  { only this one place changes if it is there }
  I := AttrIndex(D, Name);
  if I < 0 then
  begin
    SetLength(D.Keys, Length(D.Keys) + 1);
    SetLength(D.Values, Length(D.Values) + 1);
    I := High(D.Keys);
    D.Keys[I] := Name;
  end;
  D.Values[I] := V;
end;

procedure UpdateWrapper(var Wrapper: TJsonValue; const Wrapped: TJsonValue);
begin
  UpdateWrapperWith(Wrapper, Wrapped, WrapperAssignments, WrapperUpdates);
end;

procedure UpdateWrapperWith(var Wrapper: TJsonValue;
  const Wrapped: TJsonValue; const Assigned, Updated: TStringArray);
var
  I, J, K, W: Integer;
  Src, Dst: TJsonValue;
begin
  { a name that is not there is left out, as in Python }
  for I := 0 to High(Assigned) do
  begin
    J := AttrIndex(Wrapped, Assigned[I]);
    if J >= 0 then
      SetAttr(Wrapper, Assigned[I], Wrapped.Values[J]);
  end;
  { these are dicts and are put together }
  for I := 0 to High(Updated) do
  begin
    W := AttrIndex(Wrapper, Updated[I]);
    if W < 0 then
      raise EFunctAttributeError.Create(Format(
        'object has no attribute ''%s''', [Updated[I]]));
    { a copy, which goes back at the end }
    Dst := Wrapper.Values[W];
    if Dst.Kind <> jkObject then
      raise EFunctAttributeError.Create(Format(
        '''%s'' object has no attribute ''update''', [PyTypeName(Dst)]));
    J := AttrIndex(Wrapped, Updated[I]);
    if J >= 0 then
    begin
      Src := Wrapped.Values[J];
      if Src.Kind in [jkNull, jkBool, jkNumber] then
        raise EFunctTypeError.Create(Format(
          '''%s'' object is not iterable', [PyTypeName(Src)]));
      if Src.Kind <> jkObject then
        raise EFunctTypeError.Create(
          'update_wrapper: the updated attribute must be a dict');
      for K := 0 to High(Src.Keys) do
        SetAttr(Dst, Src.Keys[K], Src.Values[K]);
    end;
    { now with the new names }
    Wrapper.Values[W] := Dst;
  end;
  { so the inner function can be found }
  SetAttr(Wrapper, '__wrapped__', Wrapped);
end;

// ---- partialmethod ----

constructor TPartialMethod.Create(AFunc: TPyMethod;
  const AArgs: array of TJsonValue; const AKeywords: TPyKwArgs);
var
  I: Integer;
begin
  inherited Create;
  if not Assigned(AFunc) then
    { DOWNPORT: raise -> error code }
    raise EFunctTypeError.Create('None is not callable or a descriptor');
  FFunc := AFunc;
  SetLength(FArgs, Length(AArgs));
  for I := 0 to High(AArgs) do
    FArgs[I] := AArgs[I];
  { a copy of its own }
  FKeywords := MergeKw(NoKw, AKeywords);
end;

constructor TPartialMethod.CreateFrom(P: TPartialMethod;
  const AArgs: array of TJsonValue; const AKeywords: TPyKwArgs);
var
  I, N: Integer;
begin
  inherited Create;
  FFunc := P.FFunc;
  { first the old arguments, then the new ones }
  N := Length(P.FArgs);
  SetLength(FArgs, N + Length(AArgs));
  for I := 0 to N - 1 do
    FArgs[I] := P.FArgs[I];
  for I := 0 to High(AArgs) do
    FArgs[N + I] := AArgs[I];
  FKeywords := MergeKw(P.FKeywords, AKeywords);
end;

function TPartialMethod.GetArg(I: Integer): TJsonValue;
begin
  Result := FArgs[I];
end;

function TPartialMethod.GetArgCount: Integer;
begin
  Result := Length(FArgs);
end;

function TPartialMethod.Call(Obj: TObject;
  const CallArgs: array of TJsonValue; const CallKw: TPyKwArgs): TJsonValue;
var
  All: array of TJsonValue = nil;
  I, N: Integer;
begin
  { the fixed arguments come first }
  N := Length(FArgs);
  SetLength(All, N + Length(CallArgs));
  for I := 0 to N - 1 do
    All[I] := FArgs[I];
  for I := 0 to High(CallArgs) do
    All[N + I] := CallArgs[I];
  { names from the call win }
  Result := FFunc(Obj, All, MergeKw(FKeywords, CallKw));
end;

// ---- singledispatchmethod ----

constructor TSingleDispatchMethod.Create(Default: TPyMethod);
begin
  inherited Create;
  if not Assigned(Default) then
    { DOWNPORT: raise -> error code }
    raise EFunctTypeError.Create('None is not callable or a descriptor');
  { the function for all other types }
  Register('object', Default);
end;

procedure TSingleDispatchMethod.Register(const TypeName: string;
  Fn: TPyMethod);
var
  I: Integer;
begin
  { a new function for a type we have }
  for I := 0 to High(FTypes) do
    if FTypes[I] = TypeName then
    begin
      FFuncs[I] := Fn;
      Exit;
    end;
  SetLength(FTypes, Length(FTypes) + 1);
  SetLength(FFuncs, Length(FFuncs) + 1);
  FTypes[High(FTypes)] := TypeName;
  FFuncs[High(FFuncs)] := Fn;
end;

function TSingleDispatchMethod.DispatchFor(
  const TypeName: string): TPyMethod;
var
  Chosen: string;
  I: Integer;
begin
  Result := nil;
  Chosen := DispatchClass(TypeName, FTypes);
  for I := 0 to High(FTypes) do
    if FTypes[I] = Chosen then
      Exit(FFuncs[I]);
end;

function TSingleDispatchMethod.Call(Obj: TObject;
  const Args: array of TJsonValue; const Kw: TPyKwArgs): TJsonValue;
begin
  if Length(Args) = 0 then
    { args[0]; DOWNPORT: raise -> error code }
    raise EFunctIndexError.Create('tuple index out of range');
  { the type of the first argument decides }
  Result := DispatchFor(PyTypeName(Args[0]))(Obj, Args, Kw);
end;

// ---- cached_property ----

constructor TCachedProperty.Create(AFunc: TPyGetter);
begin
  inherited Create;
  FFunc := AFunc;
end;

procedure TCachedProperty.SetName(const Name: string);
begin
  { the first name counts }
  if not FNamed then
  begin
    FAttrName := Name;
    FNamed := True;
  end
  else if Name <> FAttrName then
    { DOWNPORT: raise -> error code }
    raise EFunctTypeError.CreateFmt('Cannot assign the same ' +
      'cached_property to two different names (''%s'' and ''%s'').',
      [FAttrName, Name]);
end;

function TCachedProperty.Get(Obj: TObject;
  var InstanceDict: TJsonValue): TJsonValue;
var
  I: Integer;
  OwnerName: string;
begin
  if not FNamed then
    { DOWNPORT: raise -> error code }
    raise EFunctTypeError.Create('Cannot use cached_property instance ' +
      'without calling __set_name__ on it.');
  if InstanceDict.Kind <> jkObject then
  begin
    OwnerName := 'NoneType';
    { the error names the class }
    if Obj <> nil then
      OwnerName := Obj.ClassName;
    { DOWNPORT: raise -> error code }
    raise EFunctTypeError.CreateFmt('No ''__dict__'' attribute on ''%s'' ' +
      'instance to cache ''%s'' property.', [OwnerName, FAttrName]);
  end;
  { kept from an earlier call }
  I := AttrIndex(InstanceDict, FAttrName);
  if I >= 0 then
    Exit(InstanceDict.Values[I]);
  Result := FFunc(Obj);
  { the next call finds it there }
  SetAttr(InstanceDict, FAttrName, Result);
end;

end.
