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
    - Depth pass 2026-12-17: the veneer adds HeapifyMaxG/HeappopMaxG/
      HeapreplaceMaxG and NSmallestG/NLargestG/MergeG; the comparator
      stands in for key= (compare key(A) with key(B)). Double compares
      follow Python's quiet float semantics (a NaN operand compares
      False and never traps). nsmallest/nlargest/merge on data with
      NaN keys are not covered: CPython's result there depends on its
      sorted()/min() shortcut paths, which are not ported.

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

{ Max-heap variants of the generic veneer (CPython _heapify_max /
  _heappop_max / _heapreplace_max). }
generic procedure HeapifyMaxG<T>(var H: specialize THeapArray<T>;
  Cmp: specialize THeapCompare<T>);
generic function HeappopMaxG<T>(var H: specialize THeapArray<T>;
  Cmp: specialize THeapCompare<T>): T;
generic function HeapreplaceMaxG<T>(var H: specialize THeapArray<T>;
  const Item: T; Cmp: specialize THeapCompare<T>): T;

{ nsmallest / nlargest / merge for any element type. The comparator
  plays the part of key= (compare key(A) with key(B)); ties keep
  CPython's order (first seen wins, earlier input first). }
type
  generic THeapArrays<T> = array of specialize THeapArray<T>;

generic procedure NSmallestG<T>(N: Integer;
  const Data: specialize THeapArray<T>;
  out Res: specialize THeapArray<T>; Cmp: specialize THeapCompare<T>);
generic procedure NLargestG<T>(N: Integer;
  const Data: specialize THeapArray<T>;
  out Res: specialize THeapArray<T>; Cmp: specialize THeapCompare<T>);
generic procedure MergeG<T>(const Inputs: specialize THeapArrays<T>;
  out Merged: specialize THeapArray<T>; Reverse: Boolean;
  Cmp: specialize THeapCompare<T>);

{ Sift helpers for the generic veneer (mirror core SiftDown/SiftUp). }
generic procedure HeapSiftDownG<T>(var H: specialize THeapArray<T>;
  StartPos, Pos: Integer; Cmp: specialize THeapCompare<T>);
generic procedure HeapSiftUpG<T>(var H: specialize THeapArray<T>;
  Pos: Integer; Cmp: specialize THeapCompare<T>);

{ Internal helpers of the generic veneer. They are in the interface
  only because FPC 3.2.2 specializes generic bodies in the caller's
  unit, which cannot see implementation-section symbols. }
type
  { (elem, order) / (key, order, elem) tuples; Src is merge's input index. }
  generic THeapEntryG<T> = record
    Elem: T;
    Order: Integer;
    Src: Integer;
  end;
  generic THeapEntryArrayG<T> = array of specialize THeapEntryG<T>;

generic procedure HeapSiftDownMaxG<T>(var H: specialize THeapArray<T>;
  StartPos, Pos: Integer; Cmp: specialize THeapCompare<T>);
generic procedure HeapSiftUpMaxG<T>(var H: specialize THeapArray<T>;
  Pos: Integer; Cmp: specialize THeapCompare<T>);
generic function EntryLessG<T>(constref L, R: specialize THeapEntryG<T>;
  Cmp: specialize THeapCompare<T>): Boolean;
generic procedure SiftDownEntG<T>(
  var E: specialize THeapEntryArrayG<T>;
  StartPos, Pos: Integer; MaxHeap: Boolean;
  Cmp: specialize THeapCompare<T>);
generic procedure SiftUpEntG<T>(
  var E: specialize THeapEntryArrayG<T>;
  Pos: Integer; MaxHeap: Boolean; Cmp: specialize THeapCompare<T>);
generic procedure HeapifyEntG<T>(
  var E: specialize THeapEntryArrayG<T>;
  MaxHeap: Boolean; Cmp: specialize THeapCompare<T>);
generic function PopEntG<T>(
  var E: specialize THeapEntryArrayG<T>;
  MaxHeap: Boolean; Cmp: specialize THeapCompare<T>): specialize THeapEntryG<T>;
generic function MakeEntG<T>(constref Value: T;
  Order, Src: Integer): specialize THeapEntryG<T>;
generic procedure ExtremeNG<T>(N: Integer;
  const Data: specialize THeapArray<T>;
  out Res: specialize THeapArray<T>; Cmp: specialize THeapCompare<T>;
  Largest: Boolean);

implementation

// ---- Python float comparison --------------------------------------
{ Python's float < and == are quiet: a NaN operand gives False and
  never raises. FPC's Double compare can trap on NaN (invalid
  operation), so NaN is tested on the bits first. }

function IsNaNBits(const D: Double): Boolean; inline;
var
  Q: QWord;
begin
  Move(D, Q, SizeOf(Q));
  { all bits of the exponent set, but something else too }
  Result := ((Q and QWord($7FF0000000000000)) = QWord($7FF0000000000000)) and
    ((Q and QWord($000FFFFFFFFFFFFF)) <> 0);
end;

function PyLess(const A, B: Double): Boolean; inline;
begin
  if IsNaNBits(A) or IsNaNBits(B) then
    Result := False
  else
    Result := A < B;
end;

function PyEqual(const A, B: Double): Boolean; inline;
begin
  if IsNaNBits(A) or IsNaNBits(B) then
    Result := False
  else
    Result := A = B;
end;

// ---- Private helpers: plain Double heaps (heapq.py _siftdown/_siftup) ----

procedure SiftDown(var Heap: TDoubleArray; StartPos, Pos: Integer);
var
  ParentPos: Integer;
  Parent, NewItem: Double;
begin
  { keep the item, and move the larger parents down }
  NewItem := Heap[Pos];
  while Pos > StartPos do
  begin
    { the parent of two children }
    ParentPos := (Pos - 1) shr 1;
    Parent := Heap[ParentPos];
    if PyLess(NewItem, Parent) then
    { the parent goes one step down }
    begin
      Heap[Pos] := Parent;
      Pos := ParentPos;
    end
    else
      Break;
  end;
  { the place that is free now }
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
  { the first of the two children }
  ChildPos := 2 * Pos + 1;
  while ChildPos < EndPos do
  begin
    RightPos := ChildPos + 1;
    { take the smaller child; the right one if they are equal }
    if (RightPos < EndPos) and not PyLess(Heap[ChildPos], Heap[RightPos]) then
      ChildPos := RightPos;
    { the child goes one step up }
    Heap[Pos] := Heap[ChildPos];
    Pos := ChildPos;
    ChildPos := 2 * Pos + 1;
  end;
  { it is at the bottom now, so move it up to its right place }
  Heap[Pos] := NewItem;
  SiftDown(Heap, StartPos, Pos);
end;

procedure SiftDownMax(var Heap: TDoubleArray; StartPos, Pos: Integer);
var
  ParentPos: Integer;
  Parent, NewItem: Double;
begin
  { as SiftDown, but the largest item comes first }
  NewItem := Heap[Pos];
  while Pos > StartPos do
  begin
    ParentPos := (Pos - 1) shr 1;
    Parent := Heap[ParentPos];
    if PyLess(Parent, NewItem) then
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
  { as SiftUp, but with the larger child }
  ChildPos := 2 * Pos + 1;
  while ChildPos < EndPos do
  begin
    RightPos := ChildPos + 1;
    if (RightPos < EndPos) and not PyLess(Heap[RightPos], Heap[ChildPos]) then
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
  { with equal keys the one that came first wins }
  if not PyEqual(L.KeyVal, R.KeyVal) then
    Result := PyLess(L.KeyVal, R.KeyVal)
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
  { as SiftDown, for entries and for both orders }
  NewItem := E[Pos];
  while Pos > StartPos do
  begin
    ParentPos := (Pos - 1) shr 1;
    Parent := E[ParentPos];
    if MaxHeap then
      ShouldMove := EntryLess(Parent, NewItem)
    else
      ShouldMove := EntryLess(NewItem, Parent);
    { this is the right place }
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
  { as SiftUp, for entries and for both orders }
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
  { all below the middle have no children, so begin there }
  for I := (Length(E) div 2) - 1 downto 0 do
    SiftUpDec(E, I, MaxHeap);
end;

{ Remove and return the root entry; heap order restored. }
function PopEntryDec(var E: TEntryArray; MaxHeap: Boolean): THeapEntry;
begin
  Result := E[0];
  { the last one goes to the front, and then to its right place }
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
  { the key is worked out only once for each value }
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
  { all below the middle have no children, so begin there }
  for I := (Length(Heap) div 2) - 1 downto 0 do
    SiftUp(Heap, I);
end;

procedure Heappush(var Heap: TDoubleArray; Item: Double);
begin
  SetLength(Heap, Length(Heap) + 1);
  Heap[High(Heap)] := Item;
  { at the end first, then up }
  SiftDown(Heap, 0, High(Heap));
end;

function Heappop(var Heap: TDoubleArray): Double;
var
  LastElt: Double;
begin
  if Length(Heap) = 0 then
    raise EHeapError.Create('index out of range');
  { the last one takes the place of the first one }
  LastElt := Heap[High(Heap)];
  SetLength(Heap, Length(Heap) - 1);
  if Length(Heap) > 0 then
  begin
    Result := Heap[0];
    Heap[0] := LastElt;
    SiftUp(Heap, 0);
  end
  else
    { it was the only one }
    Result := LastElt;
end;

function Heappushpop(var Heap: TDoubleArray; Item: Double): Double;
begin
  Result := Item;
  { the item itself is the smallest, so the heap stays as it is }
  if (Length(Heap) > 0) and PyLess(Heap[0], Item) then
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
  { always the old one, even if the new one is smaller }
  Result := Heap[0];
  Heap[0] := Item;
  SiftUp(Heap, 0);
end;

procedure HeapifyMax(var Heap: TDoubleArray);
var
  I: Integer;
begin
  { as Heapify, with the largest item first }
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
  { there may be fewer than the caller wants }
  if Take > Length(Data) then
    Take := Length(Data);
  if Take = 0 then
    Exit;
  { the worst of the best ones stands at the front }
  MaxHeap := not Largest;
  SetLength(E, Take);
  for I := 0 to Take - 1 do
  begin
    { the numbers fall, so that the first of equal ones wins }
    if Largest then
      E[I] := Decorate(Data[I], -I, 0, Key)
    else
      E[I] := Decorate(Data[I], I, 0, Key);
  end;
  HeapifyDec(E, MaxHeap);
  { the value that a new one has to beat }
  TopKey := E[0].KeyVal;
  if Largest then
    OrdCounter := -Take
  else
    OrdCounter := Take;
  { look at all others }
  for I := Take to High(Data) do
  begin
    if Assigned(Key) then
      KV := Key(Data[I])
    else
      KV := Data[I];
    { better than the worst one, so it takes its place }
    if (not Largest and PyLess(KV, TopKey)) or (Largest and PyLess(TopKey, KV)) then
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
    { the worst one comes out first, so fill from the end }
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
    { all inputs together }
    Inc(Total, Length(Inputs[I]));
  if Total = 0 then
    Exit;
  SetLength(Merged, Total);
  SetLength(Cursors, Length(Inputs));
  SetLength(E, 0);
  { the first value of each list goes into the heap }
  for I := 0 to High(Inputs) do
  begin
    if Length(Inputs[I]) > 0 then
    begin
      SetLength(E, Length(E) + 1);
      { so that equal values keep the order of the lists }
      if Reverse then
        E[High(E)] := Decorate(Inputs[I][0], -I, I, Key)
      else
        E[High(E)] := Decorate(Inputs[I][0], I, I, Key);
    end;
  end;
  HeapifyDec(E, Reverse);
  OutPos := 0;
  { while there are at least two lists }
  while Length(E) > 1 do
  begin
    Idx := E[0].Src;
    Merged[OutPos] := E[0].Elem;
    Inc(OutPos);
    Inc(Cursors[Idx]);
    { this list is at its end }
    if Cursors[Idx] >= Length(Inputs[Idx]) then
      PopEntryDec(E, Reverse)
    else
    begin
      { the next value of the same list }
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
  { the same as above, for any type and with a function to compare }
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
  { see SiftUp above }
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
  { all below the middle have no children, so begin there }
  for I := (Length(H) div 2) - 1 downto 0 do
    specialize HeapSiftUpG<T>(H, I, Cmp);
end;

generic procedure HeappushG<T>(var H: specialize THeapArray<T>;
  const Item: T; Cmp: specialize THeapCompare<T>);
begin
  { at the end first, then up }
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
  { the last one takes the place of the first one }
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
  { the item itself is the smallest, so the heap stays as it is }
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
  { always the old one, even if the new one is smaller }
  Result := H[0];
  H[0] := Item;
  specialize HeapSiftUpG<T>(H, 0, Cmp);
end;

generic procedure HeapSiftDownMaxG<T>(var H: specialize THeapArray<T>;
  StartPos, Pos: Integer; Cmp: specialize THeapCompare<T>);
var
  ParentPos: Integer;
  Parent, NewItem: T;
begin
  { as above, with the largest item first }
  NewItem := H[Pos];
  while Pos > StartPos do
  begin
    ParentPos := (Pos - 1) shr 1;
    Parent := H[ParentPos];
    if Cmp(Parent, NewItem) < 0 then
    begin
      H[Pos] := Parent;
      Pos := ParentPos;
    end
    else
      Break;
  end;
  H[Pos] := NewItem;
end;

generic procedure HeapSiftUpMaxG<T>(var H: specialize THeapArray<T>;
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
    if (RightPos < EndPos) and not (Cmp(H[RightPos], H[ChildPos]) < 0) then
      ChildPos := RightPos;
    H[Pos] := H[ChildPos];
    Pos := ChildPos;
    ChildPos := 2 * Pos + 1;
  end;
  H[Pos] := NewItem;
  specialize HeapSiftDownMaxG<T>(H, StartPos, Pos, Cmp);
end;

generic procedure HeapifyMaxG<T>(var H: specialize THeapArray<T>;
  Cmp: specialize THeapCompare<T>);
var
  I: Integer;
begin
  { all below the middle have no children, so begin there }
  for I := (Length(H) div 2) - 1 downto 0 do
    specialize HeapSiftUpMaxG<T>(H, I, Cmp);
end;

generic function HeappopMaxG<T>(var H: specialize THeapArray<T>;
  Cmp: specialize THeapCompare<T>): T;
var
  LastElt: T;
begin
  if Length(H) = 0 then
    raise EHeapError.Create('index out of range');
  { the last one takes the place of the first one }
  LastElt := H[High(H)];
  SetLength(H, Length(H) - 1);
  if Length(H) > 0 then
  begin
    Result := H[0];
    H[0] := LastElt;
    specialize HeapSiftUpMaxG<T>(H, 0, Cmp);
  end
  else
    Result := LastElt;
end;

generic function HeapreplaceMaxG<T>(var H: specialize THeapArray<T>;
  const Item: T; Cmp: specialize THeapCompare<T>): T;
begin
  if Length(H) = 0 then
    raise EHeapError.Create('index out of range');
  Result := H[0];
  H[0] := Item;
  specialize HeapSiftUpMaxG<T>(H, 0, Cmp);
end;

{ Tuple comparison (elem, order) < (elem', order'). }
generic function EntryLessG<T>(constref L, R: specialize THeapEntryG<T>;
  Cmp: specialize THeapCompare<T>): Boolean;
var
  C: Integer;
begin
  C := Cmp(L.Elem, R.Elem);
  if C <> 0 then
    { the function gives a number below, equal to or above 0 }
    Result := C < 0
  else
    Result := L.Order < R.Order;
end;

generic procedure SiftDownEntG<T>(
  var E: specialize THeapEntryArrayG<T>;
  StartPos, Pos: Integer; MaxHeap: Boolean;
  Cmp: specialize THeapCompare<T>);
var
  ParentPos: Integer;
  Parent, NewItem: specialize THeapEntryG<T>;
  ShouldMove: Boolean;
begin
  { as SiftDownDec, for any type }
  NewItem := E[Pos];
  while Pos > StartPos do
  begin
    ParentPos := (Pos - 1) shr 1;
    Parent := E[ParentPos];
    if MaxHeap then
      ShouldMove := specialize EntryLessG<T>(Parent, NewItem, Cmp)
    else
      ShouldMove := specialize EntryLessG<T>(NewItem, Parent, Cmp);
    if not ShouldMove then
      Break;
    E[Pos] := Parent;
    Pos := ParentPos;
  end;
  E[Pos] := NewItem;
end;

generic procedure SiftUpEntG<T>(
  var E: specialize THeapEntryArrayG<T>;
  Pos: Integer; MaxHeap: Boolean; Cmp: specialize THeapCompare<T>);
var
  EndPos, StartPos, ChildPos, RightPos: Integer;
  NewItem: specialize THeapEntryG<T>;
  TakeRight: Boolean;
begin
  { as SiftUpDec, for any type }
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
        TakeRight := not specialize EntryLessG<T>(E[RightPos], E[ChildPos], Cmp)
      else
        TakeRight := not specialize EntryLessG<T>(E[ChildPos], E[RightPos], Cmp);
      if TakeRight then
        ChildPos := RightPos;
    end;
    E[Pos] := E[ChildPos];
    Pos := ChildPos;
    ChildPos := 2 * Pos + 1;
  end;
  E[Pos] := NewItem;
  specialize SiftDownEntG<T>(E, StartPos, Pos, MaxHeap, Cmp);
end;

generic procedure HeapifyEntG<T>(
  var E: specialize THeapEntryArrayG<T>;
  MaxHeap: Boolean; Cmp: specialize THeapCompare<T>);
var
  I: Integer;
begin
  { all below the middle have no children, so begin there }
  for I := (Length(E) div 2) - 1 downto 0 do
    specialize SiftUpEntG<T>(E, I, MaxHeap, Cmp);
end;

{ Pop the root entry (heappop / _heappop_max on the decorated list). }
generic function PopEntG<T>(
  var E: specialize THeapEntryArrayG<T>;
  MaxHeap: Boolean; Cmp: specialize THeapCompare<T>): specialize THeapEntryG<T>;
begin
  Result := E[0];
  { the last one goes to the front, and then to its right place }
  E[0] := E[High(E)];
  SetLength(E, Length(E) - 1);
  if Length(E) > 0 then
    specialize SiftUpEntG<T>(E, 0, MaxHeap, Cmp);
end;

generic function MakeEntG<T>(constref Value: T;
  Order, Src: Integer): specialize THeapEntryG<T>;
begin
  Result := Default(specialize THeapEntryG<T>);
  Result.Elem := Value;
  Result.Order := Order;
  Result.Src := Src;
end;

generic procedure ExtremeNG<T>(N: Integer;
  const Data: specialize THeapArray<T>;
  out Res: specialize THeapArray<T>; Cmp: specialize THeapCompare<T>;
  Largest: Boolean);
var
  E: specialize THeapEntryArrayG<T> = nil;
  MaxHeap: Boolean;
  Take, I, OrdCounter, C: Integer;
  Top: T;
begin
  Res := nil;
  if N <= 0 then
    Exit;
  { the same steps as in ExtremeN }
  Take := N;
  if Take > Length(Data) then
    Take := Length(Data);
  if Take = 0 then
    Exit;
  { the worst of the best ones stands at the front }
  MaxHeap := not Largest;
  SetLength(E, Take);
  for I := 0 to Take - 1 do
    if Largest then
      E[I] := specialize MakeEntG<T>(Data[I], -I, 0)
    else
      E[I] := specialize MakeEntG<T>(Data[I], I, 0);
  specialize HeapifyEntG<T>(E, MaxHeap, Cmp);
  { the value that a new one has to beat }
  Top := E[0].Elem;
  if Largest then
    OrdCounter := -Take
  else
    OrdCounter := Take;
  for I := Take to High(Data) do
  begin
    if Largest then
      C := Cmp(Top, Data[I])
    else
      C := Cmp(Data[I], Top);
    { better than the worst one, so it takes its place }
    if C < 0 then
    begin
      E[0] := specialize MakeEntG<T>(Data[I], OrdCounter, 0);
      specialize SiftUpEntG<T>(E, 0, MaxHeap, Cmp);
      Top := E[0].Elem;
      if Largest then
        Dec(OrdCounter)
      else
        Inc(OrdCounter);
    end;
  end;
  { result.sort() / sort(reverse=True): pop into reverse slots. }
  SetLength(Res, Length(E));
  for I := High(Res) downto 0 do
    Res[I] := specialize PopEntG<T>(E, MaxHeap, Cmp).Elem;
end;

generic procedure NSmallestG<T>(N: Integer;
  const Data: specialize THeapArray<T>;
  out Res: specialize THeapArray<T>; Cmp: specialize THeapCompare<T>);
begin
  specialize ExtremeNG<T>(N, Data, Res, Cmp, False);
end;

generic procedure NLargestG<T>(N: Integer;
  const Data: specialize THeapArray<T>;
  out Res: specialize THeapArray<T>; Cmp: specialize THeapCompare<T>);
begin
  specialize ExtremeNG<T>(N, Data, Res, Cmp, True);
end;

generic procedure MergeG<T>(const Inputs: specialize THeapArrays<T>;
  out Merged: specialize THeapArray<T>; Reverse: Boolean;
  Cmp: specialize THeapCompare<T>);
var
  E: specialize THeapEntryArrayG<T> = nil;
  Cursors: array of Integer = nil;
  Total, OutPos, I, Idx, Ord: Integer;
begin
  Merged := nil;
  Total := 0;
  { the same steps as in Merge }
  for I := 0 to High(Inputs) do
    Inc(Total, Length(Inputs[I]));
  if Total = 0 then
    Exit;
  SetLength(Merged, Total);
  SetLength(Cursors, Length(Inputs));
  { the first value of each list goes into the heap }
  for I := 0 to High(Inputs) do
    if Length(Inputs[I]) > 0 then
    begin
      SetLength(E, Length(E) + 1);
      if Reverse then
        E[High(E)] := specialize MakeEntG<T>(Inputs[I][0], -I, I)
      else
        E[High(E)] := specialize MakeEntG<T>(Inputs[I][0], I, I);
    end;
  specialize HeapifyEntG<T>(E, Reverse, Cmp);
  OutPos := 0;
  while Length(E) > 1 do
  begin
    Idx := E[0].Src;
    Merged[OutPos] := E[0].Elem;
    Inc(OutPos);
    Inc(Cursors[Idx]);
    { this list is at its end }
    if Cursors[Idx] >= Length(Inputs[Idx]) then
      specialize PopEntG<T>(E, Reverse, Cmp)
    else
    begin
      Ord := E[0].Order;
      E[0] := specialize MakeEntG<T>(Inputs[Idx][Cursors[Idx]], Ord, Idx);
      specialize SiftUpEntG<T>(E, 0, Reverse, Cmp);
    end;
  end;
  { one list is left, so copy the rest of it }
  if Length(E) = 1 then
  begin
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

end.
