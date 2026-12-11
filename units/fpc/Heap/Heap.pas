unit Heap;

{ Heap - Free Pascal port of Python's heapq module.

  Translated from CPython Lib/heapq.py (whose algorithms the C module
  Modules/_heapqmodule.c implements identically), 3.12 branch,
  SHA 40533a4, per the Python_to_Pascal doctrine: translate the source
  as closely as possible; documented behaviour fills gaps. Sift
  routines follow _siftdown/_siftup (and _max variants) step for step,
  so internal heap arrangements match CPython's exactly. See NOTICE.md
  for attribution and the change summary (PSF-2.0; full license text
  in LICENSE-PSF.txt).

  v0.1 scope:
    - Float-only data (open arrays / dynamic arrays of Double), like
      Statistics and Bisect.
    - nlargest/nsmallest run CPython's decorated (key, order) heap
      algorithm unified for key/no-key; the n==1 and n>=len shortcut
      paths in CPython are observably equivalent to the general path
      used here (first-wins and stable tie order are preserved by the
      order counters), so only the general path is ported.
    - merge is eager: Python's lazy generator over *iterables becomes
      Merge(Inputs: array of TDoubleArray; out Merged; ...) which
      materialises the whole output. Tie order matches CPython
      (earlier input first), including reverse=True.
    - CPython's private _heapify_max/_heappop_max/_heapreplace_max are
      ported as HeapifyMax/HeappopMax/HeapreplaceMax (merge and the
      extreme-value routines are built on them in the source).
    - Error mapping: CPython raises IndexError 'index out of range'
      for pops/replaces on an empty heap; here EHeapError.
    - FPC generic veneer (original addition, 2026-12-10): HeapifyG /
      HeappushG / HeappopG / HeappushpopG / HeapreplaceG for any element
      type with a comparator (specialize at call site). The layer gloss
      "entirely portable core" below predates it; generics are FPC-only.

  Layers: this unit is entirely portable core. The FPC veneer is deferred.
  Down-port seams:
    - open-array parameters -> pointer+count parameters
    - default parameter values -> explicit overloads
    - dynamic arrays (TDoubleArray) -> caller buffers + count
    - exceptions -> error codes (raise sites are marked)
    - TKeyFunction function pointer -> per-target equivalent or dropped }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  { Public dynamic-array type (same shape as Statistics/Bisect). }
  TDoubleArray = PyTypes.TDoubleArray;

  { CPython raises IndexError here; mapped to a project exception. }
  EHeapError = class(EArgumentException);

  { key= function: extracts the comparison key from one element. }
  TKeyFunction = function(const Value: Double): Double;

procedure Heapify(var Heap: TDoubleArray);
procedure Heappush(var Heap: TDoubleArray; Item: Double);
function Heappop(var Heap: TDoubleArray): Double;
function Heappushpop(var Heap: TDoubleArray; Item: Double): Double;
function Heapreplace(var Heap: TDoubleArray; Item: Double): Double;

{ Max-heap variants (CPython _heapify_max / _heappop_max /
  _heapreplace_max). }
procedure HeapifyMax(var Heap: TDoubleArray);
function HeappopMax(var Heap: TDoubleArray): Double;
function HeapreplaceMax(var Heap: TDoubleArray; Item: Double): Double;

procedure NSmallest(N: Integer; const Data: array of Double;
  out Result: TDoubleArray; Key: TKeyFunction = nil);
procedure NLargest(N: Integer; const Data: array of Double;
  out Result: TDoubleArray; Key: TKeyFunction = nil);

{ Merge sorted inputs into one sorted output (CPython heapq.merge).
  Inputs must each be sorted ascending, or descending when Reverse. }
procedure Merge(const Inputs: array of TDoubleArray;
  out Merged: TDoubleArray; Reverse: Boolean = False;
  Key: TKeyFunction = nil);

{ --- FPC generic veneer (original addition, not CPython-derived) ---
  Type-parameterized min-heap mirroring the core algorithms (heapq
  heapify/heappush/heappop/heappushpop/heapreplace). Comparator
  returns <0/0/>0; specialize at call site, e.g.
  `specialize HeappushG<string>(H, X, @Cmp)` with Heap in uses. }
type
  generic THeapCompare<T> = function(constref A, B: T): Integer;
  { FPC 3.2.2 cannot parse a qualified generic specialization
    (specialize PyTypes.TGenArray<T>) in signatures, so this unit
    declares its generic array type locally. Specializations are
    structurally identical to PyTypes arrays (verified by the
    interop checks in test_Heap). }
  generic THeapArray<T> = array of T;

generic procedure HeapifyG<T>(var H: specialize THeapArray<T>;
  Cmp: specialize THeapCompare<T>);
generic procedure HeappushG<T>(var H: specialize THeapArray<T>;
  const Item: T; Cmp: specialize THeapCompare<T>);
generic function HeappopG<T>(var H: specialize THeapArray<T>;
  Cmp: specialize THeapCompare<T>): T;
generic function HeappushpopG<T>(var H: specialize THeapArray<T>;
  const Item: T; Cmp: specialize THeapCompare<T>): T;
generic function HeapreplaceG<T>(var H: specialize THeapArray<T>;
  const Item: T; Cmp: specialize THeapCompare<T>): T;

{ Sift helpers for the generic veneer (mirror core SiftDown/SiftUp). }
generic procedure HeapSiftDownG<T>(var H: specialize THeapArray<T>;
  StartPos, Pos: Integer; Cmp: specialize THeapCompare<T>);
generic procedure HeapSiftUpG<T>(var H: specialize THeapArray<T>;
  Pos: Integer; Cmp: specialize THeapCompare<T>);

implementation

// ---- Private helpers: plain Double heaps (heapq.py _siftdown/_siftup) ----

procedure SiftDown(var Heap: TDoubleArray; StartPos, Pos: Integer);
var
  ParentPos: Integer;
  Parent, NewItem: Double;
begin
  NewItem := Heap[Pos];
  while Pos > StartPos do
  begin
    ParentPos := (Pos - 1) shr 1;
    Parent := Heap[ParentPos];
    if NewItem < Parent then
    begin
      Heap[Pos] := Parent;
      Pos := ParentPos;
    end
    else
      Break;
  end;
  Heap[Pos] := NewItem;
end;

procedure SiftUp(var Heap: TDoubleArray; Pos: Integer);
var
  EndPos, StartPos, ChildPos, RightPos: Integer;
  NewItem: Double;
begin
  EndPos := Length(Heap);
  StartPos := Pos;
  NewItem := Heap[Pos];
  ChildPos := 2 * Pos + 1;
  while ChildPos < EndPos do
  begin
    RightPos := ChildPos + 1;
    if (RightPos < EndPos) and not (Heap[ChildPos] < Heap[RightPos]) then
      ChildPos := RightPos;
    Heap[Pos] := Heap[ChildPos];
    Pos := ChildPos;
    ChildPos := 2 * Pos + 1;
  end;
  Heap[Pos] := NewItem;
  SiftDown(Heap, StartPos, Pos);
end;

procedure SiftDownMax(var Heap: TDoubleArray; StartPos, Pos: Integer);
var
  ParentPos: Integer;
  Parent, NewItem: Double;
begin
  NewItem := Heap[Pos];
  while Pos > StartPos do
  begin
    ParentPos := (Pos - 1) shr 1;
    Parent := Heap[ParentPos];
    if Parent < NewItem then
    begin
      Heap[Pos] := Parent;
      Pos := ParentPos;
    end
    else
      Break;
  end;
  Heap[Pos] := NewItem;
end;

procedure SiftUpMax(var Heap: TDoubleArray; Pos: Integer);
var
  EndPos, StartPos, ChildPos, RightPos: Integer;
  NewItem: Double;
begin
  EndPos := Length(Heap);
  StartPos := Pos;
  NewItem := Heap[Pos];
  ChildPos := 2 * Pos + 1;
  while ChildPos < EndPos do
  begin
    RightPos := ChildPos + 1;
    if (RightPos < EndPos) and not (Heap[RightPos] < Heap[ChildPos]) then
      ChildPos := RightPos;
    Heap[Pos] := Heap[ChildPos];
    Pos := ChildPos;
    ChildPos := 2 * Pos + 1;
  end;
  Heap[Pos] := NewItem;
  SiftDownMax(Heap, StartPos, Pos);
end;

// ---- Private helpers: decorated entries for nlargest/nsmallest/merge ----

type
  THeapEntry = record
    KeyVal: Double;
    Order: Integer;
    Elem: Double;
    Src: Integer;
  end;
  TEntryArray = array of THeapEntry;

function EntryLess(const L, R: THeapEntry): Boolean;
begin
  if L.KeyVal <> R.KeyVal then
    Result := L.KeyVal < R.KeyVal
  else
    Result := L.Order < R.Order;
end;

procedure SiftDownDec(var E: TEntryArray; StartPos, Pos: Integer;
  MaxHeap: Boolean);
var
  ParentPos: Integer;
  Parent, NewItem: THeapEntry;
  ShouldMove: Boolean;
begin
  NewItem := E[Pos];
  while Pos > StartPos do
  begin
    ParentPos := (Pos - 1) shr 1;
    Parent := E[ParentPos];
    if MaxHeap then
      ShouldMove := EntryLess(Parent, NewItem)
    else
      ShouldMove := EntryLess(NewItem, Parent);
    if not ShouldMove then
      Break;
    E[Pos] := Parent;
    Pos := ParentPos;
  end;
  E[Pos] := NewItem;
end;

procedure SiftUpDec(var E: TEntryArray; Pos: Integer; MaxHeap: Boolean);
var
  EndPos, StartPos, ChildPos, RightPos: Integer;
  NewItem: THeapEntry;
begin
  EndPos := Length(E);
  StartPos := Pos;
  NewItem := E[Pos];
  ChildPos := 2 * Pos + 1;
  while ChildPos < EndPos do
  begin
    RightPos := ChildPos + 1;
    if RightPos < EndPos then
    begin
      if MaxHeap then
      begin
        if not EntryLess(E[RightPos], E[ChildPos]) then
          ChildPos := RightPos;
      end
      else
      begin
        if not EntryLess(E[ChildPos], E[RightPos]) then
          ChildPos := RightPos;
      end;
    end;
    E[Pos] := E[ChildPos];
    Pos := ChildPos;
    ChildPos := 2 * Pos + 1;
  end;
  E[Pos] := NewItem;
  SiftDownDec(E, StartPos, Pos, MaxHeap);
end;

procedure HeapifyDec(var E: TEntryArray; MaxHeap: Boolean);
var
  I: Integer;
begin
  for I := (Length(E) div 2) - 1 downto 0 do
    SiftUpDec(E, I, MaxHeap);
end;

{ Remove and return the root entry; heap order restored. }
function PopEntryDec(var E: TEntryArray; MaxHeap: Boolean): THeapEntry;
begin
  Result := E[0];
  E[0] := E[High(E)];
  SetLength(E, Length(E) - 1);
  if Length(E) > 0 then
    SiftUpDec(E, 0, MaxHeap);
end;

function Decorate(const Value: Double; Order: Integer; Src: Integer;
  Key: TKeyFunction): THeapEntry;
begin
  Result.Elem := Value;
  Result.Order := Order;
  Result.Src := Src;
  if Assigned(Key) then
    Result.KeyVal := Key(Value)
  else
    Result.KeyVal := Value;
end;

// ---- Bodies: plain heap operations ---------------------------------

procedure Heapify(var Heap: TDoubleArray);
var
  I: Integer;
begin
  for I := (Length(Heap) div 2) - 1 downto 0 do
    SiftUp(Heap, I);
end;

procedure Heappush(var Heap: TDoubleArray; Item: Double);
begin
  SetLength(Heap, Length(Heap) + 1);
  Heap[High(Heap)] := Item;
  SiftDown(Heap, 0, High(Heap));
end;

function Heappop(var Heap: TDoubleArray): Double;
var
  LastElt: Double;
begin
  if Length(Heap) = 0 then
    raise EHeapError.Create('index out of range');
  LastElt := Heap[High(Heap)];
  SetLength(Heap, Length(Heap) - 1);
  if Length(Heap) > 0 then
  begin
    Result := Heap[0];
    Heap[0] := LastElt;
    SiftUp(Heap, 0);
  end
  else
    Result := LastElt;
end;

function Heappushpop(var Heap: TDoubleArray; Item: Double): Double;
begin
  Result := Item;
  if (Length(Heap) > 0) and (Heap[0] < Item) then
  begin
    Result := Heap[0];
    Heap[0] := Item;
    SiftUp(Heap, 0);
  end;
end;

function Heapreplace(var Heap: TDoubleArray; Item: Double): Double;
begin
  if Length(Heap) = 0 then
    raise EHeapError.Create('index out of range');
  Result := Heap[0];
  Heap[0] := Item;
  SiftUp(Heap, 0);
end;

procedure HeapifyMax(var Heap: TDoubleArray);
var
  I: Integer;
begin
  for I := (Length(Heap) div 2) - 1 downto 0 do
    SiftUpMax(Heap, I);
end;

function HeappopMax(var Heap: TDoubleArray): Double;
var
  LastElt: Double;
begin
  if Length(Heap) = 0 then
    raise EHeapError.Create('index out of range');
  LastElt := Heap[High(Heap)];
  SetLength(Heap, Length(Heap) - 1);
  if Length(Heap) > 0 then
  begin
    Result := Heap[0];
    Heap[0] := LastElt;
    SiftUpMax(Heap, 0);
  end
  else
    Result := LastElt;
end;

function HeapreplaceMax(var Heap: TDoubleArray; Item: Double): Double;
begin
  if Length(Heap) = 0 then
    raise EHeapError.Create('index out of range');
  Result := Heap[0];
  Heap[0] := Item;
  SiftUpMax(Heap, 0);
end;

// ---- Bodies: nlargest / nsmallest ----------------------------------

procedure ExtremeN(N: Integer; const Data: array of Double;
  out Result: TDoubleArray; Key: TKeyFunction; Largest: Boolean);
var
  E: TEntryArray = nil;
  MaxHeap: Boolean;
  Take, I, OrdCounter: Integer;
  KV, TopKey: Double;
begin
  Result := nil;
  if N <= 0 then
    Exit;
  Take := N;
  if Take > Length(Data) then
    Take := Length(Data);
  if Take = 0 then
    Exit;
  MaxHeap := not Largest;
  SetLength(E, Take);
  for I := 0 to Take - 1 do
  begin
    if Largest then
      E[I] := Decorate(Data[I], -I, 0, Key)
    else
      E[I] := Decorate(Data[I], I, 0, Key);
  end;
  HeapifyDec(E, MaxHeap);
  TopKey := E[0].KeyVal;
  if Largest then
    OrdCounter := -Take
  else
    OrdCounter := Take;
  for I := Take to High(Data) do
  begin
    if Assigned(Key) then
      KV := Key(Data[I])
    else
      KV := Data[I];
    if (not Largest and (KV < TopKey)) or (Largest and (TopKey < KV)) then
    begin
      E[0] := Decorate(Data[I], OrdCounter, 0, Key);
      SiftUpDec(E, 0, MaxHeap);
      TopKey := E[0].KeyVal;
      if Largest then
        Dec(OrdCounter)
      else
        Inc(OrdCounter);
    end;
  end;
  { Pop the heap into reverse slots: the final order CPython's
    result.sort()/sort(reverse=True) would produce. }
  SetLength(Result, Length(E));
  for I := High(Result) downto 0 do
    Result[I] := PopEntryDec(E, MaxHeap).Elem;
end;

procedure NSmallest(N: Integer; const Data: array of Double;
  out Result: TDoubleArray; Key: TKeyFunction);
begin
  ExtremeN(N, Data, Result, Key, False);
end;

procedure NLargest(N: Integer; const Data: array of Double;
  out Result: TDoubleArray; Key: TKeyFunction);
begin
  ExtremeN(N, Data, Result, Key, True);
end;

// ---- Bodies: merge ---------------------------------------------------

procedure Merge(const Inputs: array of TDoubleArray;
  out Merged: TDoubleArray; Reverse: Boolean; Key: TKeyFunction);
var
  E: TEntryArray = nil;
  Cursors: array of Integer = nil;
  Total, OutPos, I, Idx: Integer;
begin
  Merged := nil;
  Total := 0;
  for I := 0 to High(Inputs) do
    Inc(Total, Length(Inputs[I]));
  if Total = 0 then
    Exit;
  SetLength(Merged, Total);
  SetLength(Cursors, Length(Inputs));
  SetLength(E, 0);
  for I := 0 to High(Inputs) do
  begin
    if Length(Inputs[I]) > 0 then
    begin
      SetLength(E, Length(E) + 1);
      if Reverse then
        E[High(E)] := Decorate(Inputs[I][0], -I, I, Key)
      else
        E[High(E)] := Decorate(Inputs[I][0], I, I, Key);
    end;
  end;
  HeapifyDec(E, Reverse);
  OutPos := 0;
  while Length(E) > 1 do
  begin
    Idx := E[0].Src;
    Merged[OutPos] := E[0].Elem;
    Inc(OutPos);
    Inc(Cursors[Idx]);
    if Cursors[Idx] >= Length(Inputs[Idx]) then
      PopEntryDec(E, Reverse)
    else
    begin
      E[0] := Decorate(Inputs[Idx][Cursors[Idx]],
        E[0].Order, Idx, Key);
      SiftUpDec(E, 0, Reverse);
    end;
  end;
  if Length(E) = 1 then
  begin
    { Fast case: single iterator remains; append it wholesale. }
    Idx := E[0].Src;
    Merged[OutPos] := E[0].Elem;
    Inc(OutPos);
    Inc(Cursors[Idx]);
    while Cursors[Idx] < Length(Inputs[Idx]) do
    begin
      Merged[OutPos] := Inputs[Idx][Cursors[Idx]];
      Inc(OutPos);
      Inc(Cursors[Idx]);
    end;
  end;
end;

// ---- FPC generic veneer bodies (faithful transliterations) ----

generic procedure HeapSiftDownG<T>(var H: specialize THeapArray<T>;
  StartPos, Pos: Integer; Cmp: specialize THeapCompare<T>);
var
  ParentPos: Integer;
  Parent, NewItem: T;
begin
  NewItem := H[Pos];
  while Pos > StartPos do
  begin
    ParentPos := (Pos - 1) shr 1;
    Parent := H[ParentPos];
    if Cmp(NewItem, Parent) < 0 then
    begin
      H[Pos] := Parent;
      Pos := ParentPos;
    end
    else
      Break;
  end;
  H[Pos] := NewItem;
end;

generic procedure HeapSiftUpG<T>(var H: specialize THeapArray<T>;
  Pos: Integer; Cmp: specialize THeapCompare<T>);
var
  EndPos, StartPos, ChildPos, RightPos: Integer;
  NewItem: T;
begin
  EndPos := Length(H);
  StartPos := Pos;
  NewItem := H[Pos];
  ChildPos := 2 * Pos + 1;
  while ChildPos < EndPos do
  begin
    RightPos := ChildPos + 1;
    if (RightPos < EndPos) and not (Cmp(H[ChildPos], H[RightPos]) < 0) then
      ChildPos := RightPos;
    H[Pos] := H[ChildPos];
    Pos := ChildPos;
    ChildPos := 2 * Pos + 1;
  end;
  H[Pos] := NewItem;
  specialize HeapSiftDownG<T>(H, StartPos, Pos, Cmp);
end;

generic procedure HeapifyG<T>(var H: specialize THeapArray<T>;
  Cmp: specialize THeapCompare<T>);
var
  I: Integer;
begin
  for I := (Length(H) div 2) - 1 downto 0 do
    specialize HeapSiftUpG<T>(H, I, Cmp);
end;

generic procedure HeappushG<T>(var H: specialize THeapArray<T>;
  const Item: T; Cmp: specialize THeapCompare<T>);
begin
  SetLength(H, Length(H) + 1);
  H[High(H)] := Item;
  specialize HeapSiftDownG<T>(H, 0, High(H), Cmp);
end;

generic function HeappopG<T>(var H: specialize THeapArray<T>;
  Cmp: specialize THeapCompare<T>): T;
var
  LastElt: T;
begin
  if Length(H) = 0 then
    raise EHeapError.Create('index out of range');
  LastElt := H[High(H)];
  SetLength(H, Length(H) - 1);
  if Length(H) > 0 then
  begin
    Result := H[0];
    H[0] := LastElt;
    specialize HeapSiftUpG<T>(H, 0, Cmp);
  end
  else
    Result := LastElt;
end;

generic function HeappushpopG<T>(var H: specialize THeapArray<T>;
  const Item: T; Cmp: specialize THeapCompare<T>): T;
begin
  Result := Item;
  if (Length(H) > 0) and (Cmp(H[0], Item) < 0) then
  begin
    Result := H[0];
    H[0] := Item;
    specialize HeapSiftUpG<T>(H, 0, Cmp);
  end;
end;

generic function HeapreplaceG<T>(var H: specialize THeapArray<T>;
  const Item: T; Cmp: specialize THeapCompare<T>): T;
begin
  if Length(H) = 0 then
    raise EHeapError.Create('index out of range');
  Result := H[0];
  H[0] := Item;
  specialize HeapSiftUpG<T>(H, 0, Cmp);
end;

end.
