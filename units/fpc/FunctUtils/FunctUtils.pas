unit FunctUtils;

{ FunctUtils - Free Pascal port of Python's functools (core subset).

  Translated from CPython Lib/functools.py (3.12 branch, SHA 40533a4):
  reduce, partial (as records + call helpers) and cmp_to_key (as the
  stable SortWithComparator / SortByKey routines). See NOTICE.md for
  attribution and the change summary (PSF-2.0; full license text in
  LICENSE-PSF.txt).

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
      the single argument type is fixed. cached_property,
      singledispatch, total_ordering, wraps/update_wrapper and
      partialmethod remain unported (descriptor/dynamic-dispatch
      machinery the portable core cannot express).
    - SortWithComparator is stable, like Python's sort through
      cmp_to_key; SortByKey is likewise stable.
    - Argument order follows the repository data-first convention
      (Reduce(A, Func) vs Python reduce(func, iterable)).
    - Errors map to EFunctError with CPython 3.12 messages.

  Layers: this unit is entirely portable core. The FPC veneer is deferred.
  Down-port seams:
    - open-array parameters -> pointer+count parameters
    - default parameter values -> explicit overloads
    - dynamic arrays (TDoubleArray) -> caller buffers + count
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, HashMap, PyTypes;

type
  EFunctError = class(EArgumentException);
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
      'reduce() of empty sequence with no initial value');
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
  for I := 0 to High(C.Order) do
    if C.Order[I] = X then
    begin
      for J := I to High(C.Order) - 1 do
        C.Order[J] := C.Order[J + 1];
      C.Order[High(C.Order)] := X;
      Exit;
    end;
end;

procedure CacheEvictLRU(var C: TLRUCache);
var
  I: Integer;
begin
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
  if (not C.Unbounded) and (C.MaxSize = 0) then
  begin
    Inc(C.Misses);
    Result := C.Func(X);
    Exit;
  end;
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
    SetLength(C.Order, Length(C.Order) + 1);
    C.Order[High(C.Order)] := X;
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
    Result := -1
  else
    Result := C.MaxSize;
end;

function LRUCacheIsUnbounded(const C: TLRUCache): Boolean;
begin
  Result := C.Unbounded;
end;

end.
