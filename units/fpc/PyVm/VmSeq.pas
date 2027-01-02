unit VmSeq;

{ VmSeq - tuple, list, dict, set, slice, range and the iterators of the
  virtual machine.

  A translation of Objects/tupleobject.c, listobject.c (with its sort),
  dictobject.c (the methods and the views; the table is in VmCore),
  setobject.c, sliceobject.c, rangeobject.c, iterobject.c, enumobject.c and
  of map, filter and zip of Python/bltinmodule.c of CPython 3.12.13. Sets
  keep the order of CPython, as their table is the same.

  Adaptations:
  - The freelists of tupleobject.c and listobject.c are not ported; Pascal
    manages the memory.
  - The sort keeps the keys in a Pascal array, not in the temp array of
    MergeState; the algorithm (galloping, powersort) is the same.
    list_sort_impl takes the items out of the list, so the list is
    empty while it sorts; a mutation only sets Changed, and at the end
    "list modified during sort" is raised only when nothing else went
    wrong. The items go back in every case, also after an exception.
    The compare function lives in the merge state, so a sort inside a
    key function or a comparison runs independently.
  - __reduce__ of the iterators looks up iter (and reversed) in the
    module builtins through ImportModule, which VmEval sets; until
    then it is nil and the reduce cannot run. The shapes are those of
    3.12.13, with the state as a third element where C has one.
  - Sizes (__sizeof__) are those of a 64-bit CPython. The capacity of
    a list is its allocated and follows the growth pattern of
    list_resize, so a list __sizeof__ is 40 + 8 * capacity; the 16
    bytes of the gc header are not counted.
  - A set table is always a dynamic array: there is no smalltable, and
    a resize rebuilds the whole table, which gives the same layout.
  - An empty place of a set table has Key nil and Hash 0, a dummy Key
    nil and Hash -1; no key hashes to -1, for PyHash maps it to -2.
  - The cached hash of a frozenset is dropped on every mutation, and
    the version of a set changes with every change; CPython relies on
    frozensets not being mutated.
  - The __sizeof__ of a dict is computed from its current count;
    CPython keeps the high-water mark of its insertion count.
  - set, frozenset, map and filter reject keyword arguments
    unconditionally; CPython exempts subtypes with their own __init__.
  - The overflow guards of rangeobject.c compare as unsigned, as
    there, so that no guard itself overflows. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}
{$goto on}

interface

uses
  SysUtils, PyTypes, VmCore, VmTypes, BigNum, PyHash;

type
  TSetEntry = record
    Key: TRef;
    Hash: Int64;
  end;

  { PySetObject, set and frozenset: the table of setobject.c with its linear
    probes, so that the order is the same. An empty place has Key nil and
    Hash 0, a dummy (a deleted key) has Key nil and Hash -1; no hash of a
    key is ever -1, for PyHash turns it into -2 }
  TVmSet = class(TVmObj)
  public
    Table: array of TSetEntry;
    Mask, Fill, Used: Int64;
    { changes with every change of the set }
    Version: QWord;
    HashV: Int64;
    HashDone: Boolean;
    { where pop looks next }
    Finger: Int64;
    constructor Create(AType: TVmType); override;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
    function Has(K: TVmObj): Boolean;
    procedure Add(K: TVmObj);
    { False: it was not there }
    function Discard(K: TVmObj): Boolean;
    procedure Clear;
    { the next key from Pos on, in the order of the table }
    function Next(var Pos: Int64; out K: TVmObj): Boolean;
  end;

  TVmSlice = class(TVmObj)
  public
    Start, Stop, Step: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { rangeobject: start, stop, step and the computed length, all ints }
  TVmRange = class(TVmObj)
  public
    Start, Stop, Step, Len: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { seqiterobject and the iterators of tuple and list: the sequence and the
    index; Seq is nil when the iterator is exhausted }
  TVmSeqIter = class(TVmObj)
  public
    Seq: TRef;
    Index: Int64;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { calliterobject: the callable and the sentinel; Call is nil when the
    iterator is exhausted }
  TVmCallIter = class(TVmObj)
  public
    Call, Sentinel: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { _PyRangeIterObject: C longs; Len = 0 when exhausted }
  TVmRangeIter = class(TVmObj)
  public
    Start, Step, Len: Int64;
  end;

  { longrangeiterobject: Python ints }
  TVmLongRangeIter = class(TVmObj)
  public
    Start, Step, Len: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { setiterobject: the set, its used count when the iterator was made, the
    place in the table and the number of keys left; Set is nil when the
    iterator is exhausted }
  TVmSetIter = class(TVmObj)
  public
    Sets: TRef;
    SiUsed, SiPos, Len: Int64;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { dictiterobject: the dict, its used count when the iterator was made,
    the place in the entries and the number left; Dict is nil when the
    iterator is exhausted. Res is the tuple that item iterators give
    again and again while nobody but the iterator holds it }
  TVmDictIter = class(TVmObj)
  public
    Dict: TRef;
    DiUsed, DiPos, Len: Int64;
    Res: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { _PyDictViewObject: the dict of a keys, values or items view }
  TVmDictView = class(TVmObj)
  public
    Dict: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { enumobject: the count, the iterator and the tuple that next gives again
    and again; LongIndex is the count as an int when it does not fit }
  TVmEnum = class(TVmObj)
  public
    Index: Int64;
    Sit, Res, LongIndex: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { reversedobject: the place and the sequence; Seq is nil when the
    iterator is exhausted }
  TVmReversed = class(TVmObj)
  public
    Index: Int64;
    Seq: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { mapobject: the function and the tuple of its iterators }
  TVmMap = class(TVmObj)
  public
    Func, Iters: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { filterobject: the function (None keeps the true items) and the iterator }
  TVmFilter = class(TVmObj)
  public
    Func, It: TRef;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

  { zipobject: the tuple of iterators, the tuple that next gives again and
    again, and strict }
  TVmZip = class(TVmObj)
  public
    Iters, Res: TRef;
    TupleSize: Int64;
    IsStrict: Boolean;
    procedure Traverse(V: TVisit); override;
    procedure ClearRefs; override;
  end;

var
  tySlice, tyRange, tySet, tyFrozenSet, tyDictKeys, tyDictValues,
    tyDictItems, tyEnumerate, tyReversed, tyMap, tyFilter, tyZip,
    tySeqIter, tyCallIter: TVmType;
  tyTupleIter, tyListIter, tyListRevIter, tyRangeIter,
    tyLongRangeIter: TVmType;
  tySetIter, tyDictKeyIter, tyDictValueIter, tyDictItemIter,
    tyDictRevKeyIter, tyDictRevValueIter, tyDictRevItemIter: TVmType;

function NewSet(Frozen: Boolean): TRef;
function SetOf(O: TVmObj; Frozen: Boolean): TRef;
function NewSlice(Start, Stop, Step: TVmObj): TRef;
{ PySlice_Unpack and PySlice_AdjustIndices: N is the number of items }
procedure SliceIndices(S: TVmSlice; Len: Int64; out Start, Stop, Step,
  N: Int64);
function NewRange(Start, Stop, Step: TVmObj): TRef;
{ list.sort(key=, reverse=): Key may be nil }
procedure SortListKey(L: TVmList; Key: TVmObj; Reverse: Boolean);
procedure ListExtend(L: TVmList; O: TVmObj);
{ dict.update(O) for one argument }
procedure DictUpdate(D: TVmDict; O: TVmObj);
{ dict___sizeof__ of dictobject.c, for the subclasses that add their
  own size to it }
function DictSizeofM(S: TVmObj; const A: TArgs): TRef;
{ for f(**O): TypeError for a key that is there already, with the name of the
  function F }
procedure DictMergeCall(D: TVmDict; O, F: TVmObj);
function DictView(D: TVmObj; T: TVmType): TRef;
{ iter(Callable, Sentinel) }
function NewCallIter(F, Sentinel: TVmObj): TRef;
procedure InitSeq;

implementation

uses
  StringX;

{ ---- TVmSlice ---- }

procedure TVmSlice.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Start);
  VmCore.PyVisit(V, Stop);
  VmCore.PyVisit(V, Step);
end;

procedure TVmSlice.ClearRefs;
begin
  inherited ClearRefs;
  Start := nil;
  Stop := nil;
  Step := nil;
end;

{ ---- TVmRange ---- }

procedure TVmRange.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Start);
  VmCore.PyVisit(V, Stop);
  VmCore.PyVisit(V, Step);
  VmCore.PyVisit(V, Len);
end;

procedure TVmRange.ClearRefs;
begin
  inherited ClearRefs;
  Start := nil;
  Stop := nil;
  Step := nil;
  Len := nil;
end;

{ ---- TVmSeqIter ---- }

procedure TVmSeqIter.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Seq);
end;

procedure TVmSeqIter.ClearRefs;
begin
  inherited ClearRefs;
  Seq := nil;
end;

{ ---- TVmCallIter ---- }

procedure TVmCallIter.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Call);
  VmCore.PyVisit(V, Sentinel);
end;

procedure TVmCallIter.ClearRefs;
begin
  inherited ClearRefs;
  Call := nil;
  Sentinel := nil;
end;

{ ---- TVmLongRangeIter ---- }

procedure TVmLongRangeIter.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Start);
  VmCore.PyVisit(V, Step);
  VmCore.PyVisit(V, Len);
end;

procedure TVmLongRangeIter.ClearRefs;
begin
  inherited ClearRefs;
  Start := nil;
  Step := nil;
  Len := nil;
end;

{ ==== tuple: Objects/tupleobject.c ==== }

function TupleRepr(S: TVmObj): TRef;
var
  T: TVmTuple;
  I, N: Integer;
  R: string;
  E: TRef;
begin
  T := TVmTuple(S);
  N := T.Count;
  if N = 0 then
    Exit(NewStr('()'));
  if not ReprEnter(S) then
    Exit(NewStr('(...)'));
  try
    R := '(';
    for I := 0 to N - 1 do
    begin
      if I > 0 then
        R := R + ', ';
      E := VmCore.Repr(T.Item(I));
      R := R + SRef(E);
    end;
    if N = 1 then
      R := R + ',';
    R := R + ')';
    Result := NewStr(R);
  finally
    ReprLeave(S);
  end;
end;

function TupleHash(S: TVmObj): Int64;
var
  T: TVmTuple;
  I, N: Integer;
  Hs: array of Int64;
begin
  T := TVmTuple(S);
  N := T.Count;
  SetLength(Hs, N);
  for I := 0 to N - 1 do
    Hs[I] := HashOf(T.Item(I));
  Result := PyHash.HashTuple(Hs);
end;

function TupleLen(S: TVmObj): Int64;
begin
  Result := TVmTuple(S).Count;
end;

function TupleContains(S, V: TVmObj): Boolean;
var
  T: TVmTuple;
  I: Integer;
begin
  T := TVmTuple(S);
  Result := False;
  for I := 0 to T.Count - 1 do
    if CompareBool(T.Item(I), V, opEq) then
      Exit(True);
end;

function TupleItem(S: TVmObj; I: Int64): TRef;
var
  T: TVmTuple;
begin
  T := TVmTuple(S);
  if (I < 0) or (I >= T.Count) then
    raise IndexErr('tuple index out of range');
  Result := T.A[I];
end;

function TupleConcat(A, B: TVmObj): TRef;
var
  TA, TB: TVmTuple;
  R: TRefs;
  I, NA, NB: Integer;
begin
  if not IsTuple(B) then
    raise TypeErr('can only concatenate tuple (not "' + B.Typ.Name +
      '") to tuple');
  TA := TVmTuple(A);
  TB := TVmTuple(B);
  NA := TA.Count;
  NB := TB.Count;
  if (NA = 0) and (B.Typ = tyTuple) then
    Exit(B);
  if (NB = 0) and (A.Typ = tyTuple) then
    Exit(A);
  R := nil;
  SetLength(R, NA + NB);
  for I := 0 to NA - 1 do
    R[I] := TA.A[I];
  for I := 0 to NB - 1 do
    R[NA + I] := TB.A[I];
  Result := NewTuple(R);
end;

function TupleRepeat(S: TVmObj; N: Int64): TRef;
var
  T: TVmTuple;
  R: TRefs;
  I, J, C, OutSize: Integer;
begin
  T := TVmTuple(S);
  C := T.Count;
  if (C = 0) or (N = 1) then
  begin
    if S.Typ = tyTuple then
      Exit(S);
  end;
  if (C = 0) or (N <= 0) then
    Exit(EmptyTuple);
  if C > High(Integer) div N then
    raise VmCore.ErrOf(exMemoryError, '');
  OutSize := C * N;
  R := nil;
  SetLength(R, OutSize);
  if C = 1 then
    for I := 0 to OutSize - 1 do
      R[I] := T.A[0]
  else
    for I := 0 to N - 1 do
      for J := 0 to C - 1 do
        R[I * C + J] := T.A[J];
  Result := NewTuple(R);
end;

function TupleRich(A, B: TVmObj; Op: Integer): TRef;
var
  TA, TB: TVmTuple;
  I, VL, WL: Integer;
  K: Boolean;
begin
  if not IsTuple(A) or not IsTuple(B) then
    Exit(NotImplO);
  TA := TVmTuple(A);
  TB := TVmTuple(B);
  VL := TA.Count;
  WL := TB.Count;
  I := 0;
  while (I < VL) and (I < WL) do
  begin
    K := CompareBool(TA.Item(I), TB.Item(I), opEq);
    if not K then
      Break;
    Inc(I);
  end;
  if (I >= VL) or (I >= WL) then
  begin
    { compare sizes }
    case Op of
      opLt: Result := NewBool(VL < WL);
      opLe: Result := NewBool(VL <= WL);
      opEq: Result := NewBool(VL = WL);
      opNe: Result := NewBool(VL <> WL);
      opGt: Result := NewBool(VL > WL);
      opGe: Result := NewBool(VL >= WL);
    end;
    Exit;
  end;
  if Op = opEq then
    Exit(FalseO);
  if Op = opNe then
    Exit(TrueO);
  Result := RichCompare(TA.Item(I), TB.Item(I), Op);
end;

function TupleSubscript(S, Item: TVmObj): TRef;
var
  T: TVmTuple;
  I: Int64;
  SL: TVmSlice;
  St, Sp, Step, SLen, Cur: Int64;
  R: TRefs;
  J: Integer;
begin
  T := TVmTuple(S);
  if HasIndex(Item) then
  begin
    I := SeqIndex(Item);
    if I < 0 then
      Inc(I, T.Count);
    Exit(TupleItem(S, I));
  end;
  if Item is TVmSlice then
  begin
    SL := TVmSlice(Item);
    SliceIndices(SL, T.Count, St, Sp, Step, SLen);
    if SLen <= 0 then
      Exit(EmptyTuple);
    if (St = 0) and (Step = 1) and (SLen = T.Count) and
      (S.Typ = tyTuple) then
      Exit(S);
    R := nil;
    SetLength(R, SLen);
    Cur := St;
    for J := 0 to SLen - 1 do
    begin
      R[J] := T.A[Cur];
      Inc(Cur, Step);
    end;
    Result := NewTuple(R);
    Exit;
  end;
  raise TypeErr('tuple indices must be integers or slices, not ' +
    Item.Typ.Name);
end;

function TupleIndexM(S: TVmObj; const A: TArgs): TRef;
var
  T: TVmTuple;
  P: TObjs;
  Value: TVmObj;
  Start, Stop, I: Int64;
begin
  if A.NKw > 0 then
    CheckNoKw('tuple.index', A);
  T := TVmTuple(S);
  P := ParseKw('index', A, ['value', 'start', 'stop'], 1, 1);
  Value := P[0];
  if P[1] = nil then
    Start := 0
  else
    Start := SeqIndex(P[1]);
  if P[2] = nil then
    Stop := High(Int64)
  else
    Stop := SeqIndex(P[2]);
  if Start < 0 then
  begin
    Inc(Start, T.Count);
    if Start < 0 then
      Start := 0;
  end;
  if Stop < 0 then
    Inc(Stop, T.Count)
  else if Stop > T.Count then
    Stop := T.Count;
  I := Start;
  while I < Stop do
  begin
    if CompareBool(T.Item(I), Value, opEq) then
      Exit(NewInt(I));
    Inc(I);
  end;
  raise ValueErr('tuple.index(x): x not in tuple');
end;

function TupleCountM(S: TVmObj; const A: TArgs): TRef;
var
  T: TVmTuple;
  P: TObjs;
  Value: TVmObj;
  I, Cnt: Integer;
begin
  if A.NKw > 0 then
    CheckNoKw('tuple.count', A);
  T := TVmTuple(S);
  P := ParseKw('count', A, ['value'], 1, 1);
  Value := P[0];
  Cnt := 0;
  for I := 0 to T.Count - 1 do
    if CompareBool(T.Item(I), Value, opEq) then
      Inc(Cnt);
  Result := NewInt(Cnt);
end;

function TupleGetNewArgs(S: TVmObj; const A: TArgs): TRef;
var
  T: TVmTuple;
begin
  T := TVmTuple(S);
  Result := Tuple1(Ob(NewTuple(Copy(T.A, 0, T.Count))));
end;

function TupleSubtypeNew(T: TVmType; Iterable: TVmObj): TRef; forward;

function TupleNew(T: TVmType; const A: TArgs): TRef;
var
  It: TVmObj;
begin
  CheckNoKw('tuple', A);
  CheckPos('tuple', A, 0, 1);
  if T <> tyTuple then
  begin
    { tuple_subtype_new: make an exact tuple, then copy into the subtype }
    if A.N = 0 then
      It := nil
    else
      It := A.Arg(0);
    Result := TupleSubtypeNew(T, It);
    Exit;
  end;
  if A.N = 0 then
    Exit(EmptyTuple);
  Result := ToTuple(A.Arg(0));
end;

function TupleSubtypeNew(T: TVmType; Iterable: TVmObj): TRef;
var
  Tmp, NewObj: TRef;
  TT: TVmTuple;
  I, N: Integer;
begin
  if Iterable = nil then
    Tmp := EmptyTuple
  else
    Tmp := ToTuple(Iterable);
  TT := TVmTuple(Ob(Tmp));
  N := TT.Count;
  NewObj := Alloc(T);
  SetLength(TVmTuple(Ob(NewObj)).A, N);
  for I := 0 to N - 1 do
    TVmTuple(Ob(NewObj)).A[I] := TT.A[I];
  Ob(NewObj).Track;
  Result := NewObj;
end;

{ ---- tuple iterator ---- }

function TupleIterNew(Seq: TVmObj): TRef;
var
  It: TVmSeqIter;
begin
  It := TVmSeqIter.Create(tyTupleIter);
  It.Index := 0;
  It.Seq := Seq;
  Result := It;
  It.Track;
end;

function TupleIterNext(S: TVmObj): TRef;
var
  It: TVmSeqIter;
  T: TVmTuple;
begin
  It := TVmSeqIter(S);
  if It.Seq = nil then
    Exit(nil);
  T := TVmTuple(Ob(It.Seq));
  if It.Index < T.Count then
  begin
    Result := T.A[It.Index];
    Inc(It.Index);
    Exit;
  end;
  It.Seq := nil;
  Result := nil;
end;

function TupleIterLen(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmSeqIter;
  L: Int64;
begin
  It := TVmSeqIter(S);
  L := 0;
  if It.Seq <> nil then
    L := TVmTuple(Ob(It.Seq)).Count - It.Index;
  Result := NewInt(L);
end;

function TupleIterReduce(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmSeqIter;
  M, F: TRef;
begin
  It := TVmSeqIter(S);
  M := ImportModule('builtins');
  F := GetAttrS(Ob(M), 'iter');
  if It.Seq <> nil then
    { tupleiter_reduce: (iter, (seq,), index) }
    Result := Tuple3(Ob(F), Ob(Tuple1(Ob(It.Seq))),
      Ob(NewInt(It.Index)))
  else
    { Py_BuildValue("N(())", iter): (iter, ((),)) }
    Result := Tuple2(Ob(F), Ob(Tuple1(Ob(EmptyTuple))));
end;

function TupleIterSetState(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmSeqIter;
  Idx: Int64;
begin
  CheckPos('__setstate__', A, 1, 1);
  It := TVmSeqIter(S);
  Idx := IntVal(A.Arg(0));
  if It.Seq <> nil then
  begin
    if Idx < 0 then
      Idx := 0
    else if Idx > TVmTuple(Ob(It.Seq)).Count then
      Idx := TVmTuple(Ob(It.Seq)).Count;
    It.Index := Idx;
  end;
  Result := NoneO;
end;

{ ==== slice: Objects/sliceobject.c ==== }

function NewSlice(Start, Stop, Step: TVmObj): TRef;
var
  O: TVmSlice;
begin
  O := TVmSlice.Create(tySlice);
  if Start = nil then
    O.Start := NoneO
  else
    O.Start := Start;
  if Stop = nil then
    O.Stop := NoneO
  else
    O.Stop := Stop;
  if Step = nil then
    O.Step := NoneO
  else
    O.Step := Step;
  Result := O;
  O.Track;
end;

{ _PyEval_SliceIndex: an index for a slice, clipped to the range of Int64 }
function SliceIndexOf(V: TVmObj): Int64;
var
  R: TRef;
begin
  if not HasIndex(V) then
    raise TypeErr('slice indices must be integers or None or have an ' +
      '__index__ method');
  R := Index(V);
  with TVmInt(Ob(R)) do
  begin
    if not IsBig then
      Exit(V);
    if Big.Negative then
      Exit(Low(Int64))
    else
      Exit(High(Int64));
  end;
end;

{ PySlice_Unpack }
procedure SliceUnpack(S: TVmSlice; out Start, Stop, Step: Int64);
begin
  if Ob(S.Step) = NoneO then
    Step := 1
  else
  begin
    Step := SliceIndexOf(Ob(S.Step));
    if Step = 0 then
      raise ValueErr('slice step cannot be zero');
    if Step < -High(Int64) then
      Step := -High(Int64);
  end;
  if Ob(S.Start) = NoneO then
    if Step < 0 then
      Start := High(Int64)
    else
      Start := 0
  else
    Start := SliceIndexOf(Ob(S.Start));
  if Ob(S.Stop) = NoneO then
    if Step < 0 then
      Stop := Low(Int64)
    else
      Stop := High(Int64)
  else
    Stop := SliceIndexOf(Ob(S.Stop));
end;

{ PySlice_AdjustIndices: returns the length of the slice }
function SliceAdjust(Len: Int64; var Start, Stop: Int64; Step: Int64): Int64;
begin
  if Start < 0 then
  begin
    Inc(Start, Len);
    if Start < 0 then
      if Step < 0 then
        Start := -1
      else
        Start := 0;
  end
  else if Start >= Len then
    if Step < 0 then
      Start := Len - 1
    else
      Start := Len;
  if Stop < 0 then
  begin
    Inc(Stop, Len);
    if Stop < 0 then
      if Step < 0 then
        Stop := -1
      else
        Stop := 0;
  end
  else if Stop >= Len then
    if Step < 0 then
      Stop := Len - 1
    else
      Stop := Len;
  if Step < 0 then
  begin
    if Stop < Start then
      Exit((Start - Stop - 1) div (-Step) + 1);
  end
  else
  begin
    if Start < Stop then
      Exit((Stop - Start - 1) div Step + 1);
  end;
  Result := 0;
end;

procedure SliceIndices(S: TVmSlice; Len: Int64; out Start, Stop, Step,
  N: Int64);
begin
  SliceUnpack(S, Start, Stop, Step);
  N := SliceAdjust(Len, Start, Stop, Step);
end;

function SliceNew(T: TVmType; const A: TArgs): TRef;
var
  Start, Stop, Step: TVmObj;
begin
  CheckNoKw('slice', A);
  if A.N < 1 then
    raise TypeErr(Format('slice expected at least %d argument, got %d',
      [1, A.N]));
  if A.N > 3 then
    raise TypeErr(Format('slice expected at most %d arguments, got %d',
      [3, A.N]));
  Start := A.Arg(0);
  Stop := nil;
  Step := nil;
  if A.N >= 2 then
    Stop := A.Arg(1);
  if A.N >= 3 then
    Step := A.Arg(2);
  { This swapping of stop and start is to maintain similarity with
    range(). }
  if Stop = nil then
  begin
    Stop := Start;
    Start := nil;
  end;
  Result := NewSlice(Start, Stop, Step);
end;

function SliceRepr(S: TVmObj): TRef;
var
  SL: TVmSlice;
begin
  SL := TVmSlice(S);
  Result := NewStr('slice(' + ReprS(Ob(SL.Start)) + ', ' +
    ReprS(Ob(SL.Stop)) + ', ' + ReprS(Ob(SL.Step)) + ')');
end;

function SliceHash(S: TVmObj): Int64;
{ slicehash from Objects/sliceobject.c: like tuplehash but without the
  final "acc += len ^ (Prime5 ^ 3527539)" step. }
var
  SL: TVmSlice;
  Acc: QWord;
  Lane: Int64;
const
  Prime1 = Int64(-7046029288634856825);
  Prime2 = Int64(-4417276706812531889);
  Prime5 = 2870177450012600261;
begin
  {$PUSH}{$Q-}{$R-}
  { the arithmetic wraps around, as Py_uhash_t does in C }
  SL := TVmSlice(S);
  Acc := QWord(Prime5);
  Lane := HashOf(Ob(SL.Start));
  Acc := Acc + QWord(Lane) * QWord(Prime2);
  Acc := RolQWord(Acc, 31);
  Acc := Acc * QWord(Prime1);
  Lane := HashOf(Ob(SL.Stop));
  Acc := Acc + QWord(Lane) * QWord(Prime2);
  Acc := RolQWord(Acc, 31);
  Acc := Acc * QWord(Prime1);
  Lane := HashOf(Ob(SL.Step));
  Acc := Acc + QWord(Lane) * QWord(Prime2);
  Acc := RolQWord(Acc, 31);
  Acc := Acc * QWord(Prime1);
  if Acc = High(QWord) then
    Result := 1546275796
  else
    Result := Int64(Acc);
  {$POP}
end;

function SliceRich(A, B: TVmObj; Op: Integer): TRef;
var
  SA, SB: TVmSlice;
  T1, T2: TRef;
begin
  if not (A is TVmSlice) or not (B is TVmSlice) then
    Exit(NotImplO);
  if A = B then
  begin
    case Op of
      opEq, opLe, opGe: Exit(TrueO);
      else
        Exit(FalseO);
    end;
  end;
  SA := TVmSlice(A);
  SB := TVmSlice(B);
  T1 := Tuple3(Ob(SA.Start), Ob(SA.Stop), Ob(SA.Step));
  T2 := Tuple3(Ob(SB.Start), Ob(SB.Stop), Ob(SB.Step));
  Result := RichCompare(Ob(T1), Ob(T2), Op);
end;

function SliceGetStart(S: TVmObj): TRef;
begin
  Result := TVmSlice(S).Start;
end;

function SliceGetStop(S: TVmObj): TRef;
begin
  Result := TVmSlice(S).Stop;
end;

function SliceGetStep(S: TVmObj): TRef;
begin
  Result := TVmSlice(S).Step;
end;

{ _PySlice_GetLongIndices: like SliceIndices but with big ints }
procedure SliceLongIndices(S: TVmSlice; Length: TVmObj;
  out Start, Stop, Step: TRef);
var
  St, Sp, Stp: TRef;
  Lower, Upper: TRef;
  StepNeg: Boolean;
  Cmp: Boolean;
  Tmp: TRef;

  function EvalIdx(V: TVmObj): TRef;
  begin
    if not HasIndex(V) then
      raise TypeErr('slice indices must be integers or None or have an ' +
        '__index__ method');
    Result := Index(V);
  end;

begin
  { step }
  if Ob(S.Step) = NoneO then
  begin
    Stp := NewInt(1);
    StepNeg := False;
  end
  else
  begin
    Stp := EvalIdx(Ob(S.Step));
    if CompareBool(Ob(Stp), Ob(NewInt(0)), opEq) then
      raise ValueErr('slice step cannot be zero');
    StepNeg := CompareBool(Ob(Stp), Ob(NewInt(0)), opLt);
  end;
  { lower and upper bounds }
  if StepNeg then
  begin
    Lower := NewInt(-1);
    Upper := Binary(Length, Ob(Lower), nbAdd);
  end
  else
  begin
    Lower := NewInt(0);
    Upper := Length;
  end;
  { start }
  if Ob(S.Start) = NoneO then
    if StepNeg then
      St := Upper
    else
      St := Lower
  else
  begin
    St := EvalIdx(Ob(S.Start));
    if CompareBool(Ob(St), Ob(NewInt(0)), opLt) then
    begin
      Tmp := Binary(Ob(St), Length, nbAdd);
      St := Tmp;
      Cmp := CompareBool(Ob(St), Ob(Lower), opLt);
      if Cmp then
        St := Lower;
    end
    else
    begin
      Cmp := CompareBool(Ob(St), Ob(Upper), opGt);
      if Cmp then
        St := Upper;
    end;
  end;
  { stop }
  if Ob(S.Stop) = NoneO then
    if StepNeg then
      Sp := Lower
    else
      Sp := Upper
  else
  begin
    Sp := EvalIdx(Ob(S.Stop));
    if CompareBool(Ob(Sp), Ob(NewInt(0)), opLt) then
    begin
      Tmp := Binary(Ob(Sp), Length, nbAdd);
      Sp := Tmp;
      Cmp := CompareBool(Ob(Sp), Ob(Lower), opLt);
      if Cmp then
        Sp := Lower;
    end
    else
    begin
      Cmp := CompareBool(Ob(Sp), Ob(Upper), opGt);
      if Cmp then
        Sp := Upper;
    end;
  end;
  Start := St;
  Stop := Sp;
  Step := Stp;
end;

function SliceIndicesM(S: TVmObj; const A: TArgs): TRef;
var
  SL: TVmSlice;
  Len: TRef;
  St, Sp, Stp: TRef;
begin
  CheckPos('indices', A, 1, 1);
  SL := TVmSlice(S);
  Len := Index(A.Arg(0));
  if CompareBool(Ob(Len), Ob(NewInt(0)), opLt) then
    raise ValueErr('length should not be negative');
  SliceLongIndices(SL, Ob(Len), St, Sp, Stp);
  Result := Tuple3(Ob(St), Ob(Sp), Ob(Stp));
end;

function SliceReduce(S: TVmObj; const A: TArgs): TRef;
var
  SL: TVmSlice;
begin
  SL := TVmSlice(S);
  Result := Tuple2(S.Typ,
    Ob(Tuple3(Ob(SL.Start), Ob(SL.Stop), Ob(SL.Step))));
end;

{ ==== list: Objects/listobject.c ==== }

function ListRepr(S: TVmObj): TRef;
var
  L: TVmList;
  I: Integer;
  R: string;
  E: TRef;
begin
  L := TVmList(S);
  if L.Count = 0 then
    Exit(NewStr('[]'));
  if not ReprEnter(S) then
    Exit(NewStr('[...]'));
  try
    R := '[';
    I := 0;
    while I < L.Count do
    begin
      if I > 0 then
        R := R + ', ';
      E := VmCore.Repr(L.Item(I));
      R := R + SRef(E);
      Inc(I);
    end;
    R := R + ']';
    Result := NewStr(R);
  finally
    ReprLeave(S);
  end;
end;

function ListLen(S: TVmObj): Int64;
begin
  Result := TVmList(S).Count;
end;

function ListContains(S, V: TVmObj): Boolean;
var
  L: TVmList;
  I: Integer;
  Item: TRef;
begin
  L := TVmList(S);
  Result := False;
  I := 0;
  while I < L.Count do
  begin
    Item := L.A[I];
    if CompareBool(Ob(Item), V, opEq) then
      Exit(True);
    Inc(I);
  end;
end;

function ListItem(S: TVmObj; I: Int64): TRef;
var
  L: TVmList;
begin
  L := TVmList(S);
  if (I < 0) or (I >= L.Count) then
    raise IndexErr('list index out of range');
  Result := L.A[I];
end;

{ list_slice: a new list with the items ilow..ihigh-1 }
function ListSlice(L: TVmList; ILow, IHigh: Int64): TRef;
var
  R: TRefs;
  I, N: Integer;
begin
  N := IHigh - ILow;
  if N <= 0 then
    Exit(NewList);
  R := nil;
  SetLength(R, N);
  for I := 0 to N - 1 do
    R[I] := L.A[ILow + I];
  Result := ListOf(R);
end;

function ListConcat(A, B: TVmObj): TRef;
var
  LA, LB: TVmList;
  R: TRefs;
  I, NA, NB: Integer;
begin
  if not IsList(B) then
    raise TypeErr('can only concatenate list (not "' + B.Typ.Name +
      '") to list');
  LA := TVmList(A);
  LB := TVmList(B);
  NA := LA.Count;
  NB := LB.Count;
  R := nil;
  SetLength(R, NA + NB);
  for I := 0 to NA - 1 do
    R[I] := LA.A[I];
  for I := 0 to NB - 1 do
    R[NA + I] := LB.A[I];
  Result := ListOf(R);
end;

function ListRepeat(S: TVmObj; N: Int64): TRef;
var
  L: TVmList;
  R: TRefs;
  I, J, C, OutSize: Integer;
begin
  L := TVmList(S);
  C := L.Count;
  if (C = 0) or (N <= 0) then
    Exit(NewList);
  if C > High(Integer) div N then
    raise VmCore.ErrOf(exMemoryError, '');
  OutSize := C * N;
  R := nil;
  SetLength(R, OutSize);
  if C = 1 then
    for I := 0 to OutSize - 1 do
      R[I] := L.A[0]
  else
    for I := 0 to N - 1 do
      for J := 0 to C - 1 do
        R[I * C + J] := L.A[J];
  Result := ListOf(R);
end;

{ list_ass_slice: a[ilow:ihigh] = v, or del a[ilow:ihigh] if v is nil }
procedure ListAssSlice(L: TVmList; ILow, IHigh: Int64; V: TVmObj);
var
  VRefs: TRefs;
  N, NOrig, D, I, K: Integer;
  Recycle: TRefs;
  SelfCopy: TRef;
begin
  if V = nil then
  begin
    N := 0;
    VRefs := nil;
  end
  else
  begin
    if V = L then
    begin
      { a[i:j] = a: copy first }
      SelfCopy := ListSlice(L, 0, L.Count);
      ListAssSlice(L, ILow, IHigh, Ob(SelfCopy));
      Exit;
    end;
    if not IsIterable(V) then
      raise TypeErr('can only assign an iterable');
    VRefs := ToRefsMsg(V, 'can only assign an iterable');
    N := Length(VRefs);
  end;
  if ILow < 0 then
    ILow := 0
  else if ILow > L.Count then
    ILow := L.Count;
  if IHigh < ILow then
    IHigh := ILow
  else if IHigh > L.Count then
    IHigh := L.Count;
  NOrig := IHigh - ILow;
  D := N - NOrig;
  if L.Count + D = 0 then
  begin
    L.Clear;
    Exit;
  end;
  { recycle the items that are removed }
  Recycle := nil;
  SetLength(Recycle, NOrig);
  for I := 0 to NOrig - 1 do
    Recycle[I] := L.A[ILow + I];
  if D < 0 then
    L.Delete(ILow, -D)
  else if D > 0 then
  begin
    { make room: insert D nil slots at ihigh }
    for I := 1 to D do
      L.Insert(IHigh, nil);
  end;
  { put the new items in }
  for K := 0 to N - 1 do
    L.A[ILow + K] := VRefs[K];
  L.Changed := True;
  Recycle := nil;
end;

function ListInplaceRepeat(S: TVmObj; N: Int64): TRef;
var
  L: TVmList;
  R: TRefs;
  I, J, C, OutSize: Integer;
begin
  L := TVmList(S);
  C := L.Count;
  if (C = 0) or (N = 1) then
    Exit(S);
  if N < 1 then
  begin
    L.Clear;
    Exit(S);
  end;
  if C > High(Integer) div N then
    raise VmCore.ErrOf(exMemoryError, '');
  OutSize := C * N;
  R := nil;
  SetLength(R, OutSize);
  for I := 0 to C - 1 do
    R[I] := L.A[I];
  if C = 1 then
    for I := C to OutSize - 1 do
      R[I] := L.A[0]
  else
    for I := 1 to N - 1 do
      for J := 0 to C - 1 do
        R[I * C + J] := L.A[J];
  L.A := R;
  L.Count := OutSize;
  L.Changed := True;
  Result := S;
end;

procedure ListAssItem(S: TVmObj; I: Int64; V: TVmObj);
var
  L: TVmList;
begin
  L := TVmList(S);
  if (I < 0) or (I >= L.Count) then
    raise IndexErr('list assignment index out of range');
  if V = nil then
    ListAssSlice(L, I, I + 1, nil)
  else
  begin
    L.A[I] := V;
    L.Changed := True;
  end;
end;

function ListInsertM(S: TVmObj; const A: TArgs): TRef;
var
  L: TVmList;
  Idx: Int64;
begin
  CheckPos('insert', A, 2, 2);
  L := TVmList(S);
  Idx := IntVal(A.Arg(0));
  L.Insert(Idx, A.Arg(1));
  Result := NoneO;
end;

function ListClearM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoKw('clear', A);
  CheckPos('clear', A, 0, 0);
  TVmList(S).Clear;
  Result := NoneO;
end;

function ListCopyM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoKw('copy', A);
  CheckPos('copy', A, 0, 0);
  Result := ListSlice(TVmList(S), 0, TVmList(S).Count);
end;

function ListAppendM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckPos('append', A, 1, 1);
  TVmList(S).Append(A.Arg(0));
  Result := NoneO;
end;

procedure ListExtend(L: TVmList; O: TVmObj);
var
  It, X: TRef;
  N, M: Int64;
  I: Int64;
begin
  M := L.Count;
  { the fast path of list_extend: an exact list or tuple, or the list
    itself; the items are copied, not appended one by one }
  if (O.Typ = tyList) or (O.Typ = tyTuple) or (O = L) then
  begin
    if O.Typ = tyTuple then
      N := TVmTuple(O).Count
    else
      N := TVmList(O).Count;
    if N = 0 then
      Exit;
    if System.Length(L.A) = 0 then
      { list_preallocate_exact: the granularity of the allocator
        makes room for an odd count pointless, so it rounds up to
        the nearest even number }
      SetLength(L.A, (N + 1) and not 1)
    else
      ListResize(L, M + N);
    if O.Typ = tyTuple then
      for I := 0 to N - 1 do
        L.A[M + I] := TVmTuple(O).A[I]
    else
      for I := 0 to N - 1 do
        L.A[M + I] := TVmList(O).A[I];
    L.Count := M + N;
    L.Changed := True;
    Exit;
  end;
  if not IsIterable(O) then
    raise TypeErr('''' + O.Typ.Name + ''' object is not iterable');
  It := Iter(O);
  { the slow path: guess the size, and cut the list back when the
    guess was too large }
  N := LenHint(O, 8);
  if System.Length(L.A) = 0 then
  begin
    if N > 0 then
      SetLength(L.A, (N + 1) and not 1);
  end
  else
    ListResize(L, M + N);
  while True do
  begin
    X := IterNext(Ob(It));
    if X = nil then
      Break;
    if L.Count < System.Length(L.A) then
    begin
      L.A[L.Count] := Ob(X);
      Inc(L.Count);
      L.Changed := True;
    end
    else
      L.Append(Ob(X));
  end;
  if L.Count < System.Length(L.A) then
    ListResize(L, L.Count);
end;

function ListExtendM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckPos('extend', A, 1, 1);
  ListExtend(TVmList(S), A.Arg(0));
  Result := NoneO;
end;

function ListInplaceConcat(A, B: TVmObj): TRef;
begin
  ListExtend(TVmList(A), B);
  Result := A;
end;

function ListPopM(S: TVmObj; const A: TArgs): TRef;
var
  L: TVmList;
  Idx: Int64;
  V: TRef;
begin
  { list_pop is METH_FASTCALL: cfunction_check_kwargs says the
    qualified name }
  CheckNoKw('list.pop', A);
  if A.N > 1 then
    raise TypeErr(Format('pop expected at most 1 argument, got %d',
      [A.N]));
  L := TVmList(S);
  if L.Count = 0 then
    raise IndexErr('pop from empty list');
  if A.N = 0 then
    Idx := -1
  else
    Idx := IntVal(A.Arg(0));
  if Idx < 0 then
    Inc(Idx, L.Count);
  if (Idx < 0) or (Idx >= L.Count) then
    raise IndexErr('pop index out of range');
  V := L.A[Idx];
  L.Delete(Idx, 1);
  Result := V;
end;

{ reverse a slice of the array in place }
procedure ReverseSlice(var A: TRefs; Lo, Hi: Integer);
var
  T: TRef;
begin
  Dec(Hi);
  while Lo < Hi do
  begin
    T := A[Lo];
    A[Lo] := A[Hi];
    A[Hi] := T;
    Inc(Lo);
    Dec(Hi);
  end;
end;

function ListReverseM(S: TVmObj; const A: TArgs): TRef;
var
  L: TVmList;
begin
  CheckNoKw('reverse', A);
  CheckPos('reverse', A, 0, 0);
  L := TVmList(S);
  if L.Count > 1 then
  begin
    ReverseSlice(L.A, 0, L.Count);
    L.Changed := True;
  end;
  Result := NoneO;
end;

function ListIndexM(S: TVmObj; const A: TArgs): TRef;
var
  L: TVmList;
  P: TObjs;
  Value: TVmObj;
  Start, Stop, I: Int64;
begin
  if A.NKw > 0 then
    CheckNoKw('list.index', A);
  L := TVmList(S);
  P := ParseKw('index', A, ['value', 'start', 'stop'], 1, 1);
  Value := P[0];
  if P[1] = nil then
    Start := 0
  else
    Start := SeqIndex(P[1]);
  if P[2] = nil then
    Stop := High(Int64)
  else
    Stop := SeqIndex(P[2]);
  if Start < 0 then
  begin
    Inc(Start, L.Count);
    if Start < 0 then
      Start := 0;
  end;
  if Stop < 0 then
  begin
    Inc(Stop, L.Count);
    if Stop < 0 then
      Stop := 0;
  end;
  I := Start;
  while (I < Stop) and (I < L.Count) do
  begin
    if CompareBool(L.Item(I), Value, opEq) then
      Exit(NewInt(I));
    Inc(I);
  end;
  raise ValueErr(ReprS(Value) + ' is not in list');
end;

function ListCountM(S: TVmObj; const A: TArgs): TRef;
var
  L: TVmList;
  Value: TVmObj;
  I, Cnt: Integer;
begin
  L := TVmList(S);
  Value := A.Arg(0);
  Cnt := 0;
  for I := 0 to L.Count - 1 do
  begin
    if L.Item(I) = Value then
    begin
      Inc(Cnt);
      Continue;
    end;
    if CompareBool(L.Item(I), Value, opEq) then
      Inc(Cnt);
  end;
  Result := NewInt(Cnt);
end;

function ListRemoveM(S: TVmObj; const A: TArgs): TRef;
var
  L: TVmList;
  Value: TVmObj;
  I: Integer;
begin
  L := TVmList(S);
  Value := A.Arg(0);
  for I := 0 to L.Count - 1 do
    if CompareBool(L.Item(I), Value, opEq) then
    begin
      ListAssSlice(L, I, I + 1, nil);
      Exit(NoneO);
    end;
  raise ValueErr('list.remove(x): x not in list');
end;

function ListRich(A, B: TVmObj; Op: Integer): TRef;
var
  LA, LB: TVmList;
  I: Integer;
  K: Boolean;
begin
  if not IsList(A) or not IsList(B) then
    Exit(NotImplO);
  LA := TVmList(A);
  LB := TVmList(B);
  if (LA.Count <> LB.Count) and (Op in [opEq, opNe]) then
  begin
    if Op = opEq then
      Exit(FalseO)
    else
      Exit(TrueO);
  end;
  I := 0;
  while (I < LA.Count) and (I < LB.Count) do
  begin
    if LA.Item(I) = LB.Item(I) then
    begin
      Inc(I);
      Continue;
    end;
    K := CompareBool(LA.Item(I), LB.Item(I), opEq);
    if not K then
      Break;
    Inc(I);
  end;
  if (I >= LA.Count) or (I >= LB.Count) then
  begin
    case Op of
      opLt: Result := NewBool(LA.Count < LB.Count);
      opLe: Result := NewBool(LA.Count <= LB.Count);
      opEq: Result := NewBool(LA.Count = LB.Count);
      opNe: Result := NewBool(LA.Count <> LB.Count);
      opGt: Result := NewBool(LA.Count > LB.Count);
      opGe: Result := NewBool(LA.Count >= LB.Count);
    end;
    Exit;
  end;
  if Op = opEq then
    Exit(FalseO);
  if Op = opNe then
    Exit(TrueO);
  Result := RichCompare(LA.Item(I), LB.Item(I), Op);
end;

procedure ListInit(S: TVmObj; const A: TArgs);
var
  L: TVmList;
begin
  CheckNoKw('list', A);
  CheckPos('list', A, 0, 1);
  L := TVmList(S);
  L.Clear;
  if A.N > 0 then
    ListExtend(L, A.Arg(0));
end;

function ListSizeofM(S: TVmObj; const A: TArgs): TRef;
var
  L: TVmList;
begin
  CheckNoKw('__sizeof__', A);
  CheckPos('__sizeof__', A, 0, 0);
  L := TVmList(S);
  { list___sizeof___impl: _PyObject_SIZE(list) is 40 and the 16 bytes
    of the gc header are not counted; the capacity of A is the
    allocated of CPython, with the growth pattern of list_resize }
  Result := NewInt(40 + Int64(System.Length(L.A)) * 8);
end;

function ListSubscript(S, Item: TVmObj): TRef;
var
  L: TVmList;
  I: Int64;
  SL: TVmSlice;
  St, Sp, Step, SLen, Cur: Int64;
  R: TRefs;
  J: Integer;
begin
  L := TVmList(S);
  if HasIndex(Item) then
  begin
    I := SeqIndex(Item);
    if I < 0 then
      Inc(I, L.Count);
    Exit(ListItem(S, I));
  end;
  if Item is TVmSlice then
  begin
    SL := TVmSlice(Item);
    SliceIndices(SL, L.Count, St, Sp, Step, SLen);
    if SLen <= 0 then
      Exit(NewList);
    if Step = 1 then
      Exit(ListSlice(L, St, Sp));
    R := nil;
    SetLength(R, SLen);
    Cur := St;
    for J := 0 to SLen - 1 do
    begin
      R[J] := L.A[Cur];
      Inc(Cur, Step);
    end;
    Result := ListOf(R);
    Exit;
  end;
  raise TypeErr('list indices must be integers or slices, not ' +
    Item.Typ.Name);
end;

{ adjust_slice_indexes: like SliceIndices, but stop=start for empty slices }
function AdjustSliceIndexes(L: TVmList; var Start, Stop: Int64;
  Step: Int64): Int64;
begin
  Result := SliceAdjust(L.Count, Start, Stop, Step);
  if ((Step < 0) and (Start < Stop)) or
    ((Step > 0) and (Start > Stop)) then
    Stop := Start;
end;

procedure ListAssSubscript(S, Item, Value: TVmObj);
var
  L: TVmList;
  I: Int64;
  SL: TVmSlice;
  St, Sp, Step, SLen, Cur, Lim: Int64;
  Seq: TRef;
  SeqRefs: TRefs;
  J: Integer;
  Garbage: TRefs;
begin
  L := TVmList(S);
  if HasIndex(Item) then
  begin
    I := SeqIndex(Item);
    if I < 0 then
      Inc(I, L.Count);
    ListAssItem(S, I, Value);
    Exit;
  end;
  if Item is TVmSlice then
  begin
    SL := TVmSlice(Item);
    SliceUnpack(SL, St, Sp, Step);
    if Value = nil then
    begin
      { delete slice }
      SLen := AdjustSliceIndexes(L, St, Sp, Step);
      if Step = 1 then
      begin
        ListAssSlice(L, St, Sp, nil);
        Exit;
      end;
      if SLen <= 0 then
        Exit;
      if Step < 0 then
      begin
        Sp := St + 1;
        St := Sp + Step * (SLen - 1) - 1;
        Step := -Step;
      end;
      Garbage := nil;
      SetLength(Garbage, SLen);
      Cur := St;
      J := 0;
      while Cur < Sp do
      begin
        { raw copy, as PyList_GET_ITEM: Garbage takes the reference }
        Move(L.A[Cur], Garbage[J], SizeOf(Pointer));
        Lim := Step - 1;
        if Cur + Step >= L.Count then
          Lim := L.Count - Cur - 1;
        { memmove the step-1 items after cur to cur - J, as C does }
        if Lim > 0 then
          Move(L.A[Cur + 1], L.A[Cur - J], Lim * SizeOf(Pointer));
        Inc(Cur, Step);
        Inc(J);
      end;
      { move the tail after the last slice item }
      Cur := St + SLen * Step;
      if Cur < L.Count then
        Move(L.A[Cur], L.A[Cur - SLen],
          (L.Count - Cur) * SizeOf(Pointer));
      { drop the tail pointers and shrink the list }
      for J := L.Count - SLen to L.Count - 1 do
        Pointer(L.A[J]) := nil;
      Dec(L.Count, SLen);
      Garbage := nil;
      L.Changed := True;
      Exit;
    end;
    { assign slice }
    if Value = L then
      Seq := ListSlice(L, 0, L.Count)
    else
    begin
      if not IsIterable(Value) then
        raise TypeErr('must assign iterable to extended slice');
      Seq := ToTuple(Value);
    end;
    SeqRefs := ToRefs(Ob(Seq));
    SLen := AdjustSliceIndexes(L, St, Sp, Step);
    if Step = 1 then
    begin
      ListAssSlice(L, St, Sp, Ob(Seq));
      Exit;
    end;
    if Length(SeqRefs) <> SLen then
      raise ValueErr(Format('attempt to assign sequence of size %d to ' +
        'extended slice of size %d', [Length(SeqRefs), SLen]));
    if SLen = 0 then
      Exit;
    Cur := St;
    for J := 0 to SLen - 1 do
    begin
      L.A[Cur] := SeqRefs[J];
      Inc(Cur, Step);
    end;
    L.Changed := True;
    Exit;
  end;
  raise TypeErr('list indices must be integers or slices, not ' +
    Item.Typ.Name);
end;

{ ---- list iterator ---- }

function ListIterNew(Seq: TVmObj): TRef;
var
  It: TVmSeqIter;
begin
  It := TVmSeqIter.Create(tyListIter);
  It.Index := 0;
  It.Seq := Seq;
  Result := It;
  It.Track;
end;

function ListIterNext(S: TVmObj): TRef;
var
  It: TVmSeqIter;
  L: TVmList;
begin
  It := TVmSeqIter(S);
  if It.Seq = nil then
    Exit(nil);
  L := TVmList(Ob(It.Seq));
  if It.Index < L.Count then
  begin
    Result := L.A[It.Index];
    Inc(It.Index);
    Exit;
  end;
  It.Seq := nil;
  Result := nil;
end;

function ListIterLen(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmSeqIter;
  L: Int64;
begin
  It := TVmSeqIter(S);
  L := 0;
  if It.Seq <> nil then
  begin
    L := TVmList(Ob(It.Seq)).Count - It.Index;
    if L < 0 then
      L := 0;
  end;
  Result := NewInt(L);
end;

function ListIterReduce(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmSeqIter;
  M, F: TRef;
begin
  It := TVmSeqIter(S);
  M := ImportModule('builtins');
  F := GetAttrS(Ob(M), 'iter');
  if It.Seq <> nil then
    { listiter_reduce_general: (iter, (seq,), index) }
    Result := Tuple3(Ob(F), Ob(Tuple1(Ob(It.Seq))),
      Ob(NewInt(It.Index)))
  else
    { an empty iterator reduces with a new empty list: (iter, ([],)) }
    Result := Tuple2(Ob(F), Ob(Tuple1(Ob(NewList))));
end;

function ListIterSetState(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmSeqIter;
  Idx: Int64;
begin
  CheckPos('__setstate__', A, 1, 1);
  It := TVmSeqIter(S);
  Idx := IntVal(A.Arg(0));
  if It.Seq <> nil then
  begin
    if Idx < 0 then
      Idx := 0
    else if Idx > TVmList(Ob(It.Seq)).Count then
      Idx := TVmList(Ob(It.Seq)).Count;
    It.Index := Idx;
  end;
  Result := NoneO;
end;

{ ---- list reverse iterator ---- }

function ListRevIterNew(Seq: TVmObj): TRef;
var
  It: TVmSeqIter;
begin
  It := TVmSeqIter.Create(tyListRevIter);
  It.Index := TVmList(Seq).Count - 1;
  It.Seq := Seq;
  Result := It;
  It.Track;
end;

function ListRevIterNext(S: TVmObj): TRef;
var
  It: TVmSeqIter;
  L: TVmList;
  Idx: Int64;
begin
  It := TVmSeqIter(S);
  if It.Seq = nil then
    Exit(nil);
  L := TVmList(Ob(It.Seq));
  Idx := It.Index;
  if (Idx >= 0) and (Idx < L.Count) then
  begin
    Result := L.A[Idx];
    Dec(It.Index);
    Exit;
  end;
  It.Index := -1;
  It.Seq := nil;
  Result := nil;
end;

function ListRevIterLen(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmSeqIter;
  L: Int64;
begin
  It := TVmSeqIter(S);
  L := It.Index + 1;
  if (It.Seq = nil) or (TVmList(Ob(It.Seq)).Count < L) then
    L := 0;
  Result := NewInt(L);
end;

function ListRevIterReduce(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmSeqIter;
  M, F: TRef;
begin
  It := TVmSeqIter(S);
  M := ImportModule('builtins');
  F := GetAttrS(Ob(M), 'reversed');
  if It.Seq <> nil then
    { (reversed, (seq,), index) }
    Result := Tuple3(Ob(F), Ob(Tuple1(Ob(It.Seq))),
      Ob(NewInt(It.Index)))
  else
    Result := Tuple2(Ob(F), Ob(Tuple1(Ob(NewList))));
end;

function ListRevIterSetState(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmSeqIter;
  Idx: Int64;
begin
  CheckPos('__setstate__', A, 1, 1);
  It := TVmSeqIter(S);
  Idx := IntVal(A.Arg(0));
  if It.Seq <> nil then
  begin
    if Idx < -1 then
      Idx := -1
    else if Idx > TVmList(Ob(It.Seq)).Count - 1 then
      Idx := TVmList(Ob(It.Seq)).Count - 1;
    It.Index := Idx;
  end;
  Result := NoneO;
end;

function ListReversedM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoKw('__reversed__', A);
  CheckPos('__reversed__', A, 0, 0);
  Result := ListRevIterNew(S);
end;

{ ==== timsort: the sort of listobject.c ==== }

const
  MIN_GALLOP = 7;
  MAX_MERGE_PENDING = 64;

type
  { a slice of keys and, if HasKey, of the matching values }
  TSortSlice = record
    Keys: TRefs;
    Values: TRefs;
    HasValues: Boolean;
    Base: Integer;
  end;

  TRun = record
    Base: Integer;
    Len: Int64;
    Power: Integer;
  end;

  TMergeState = record
    MinGallop: Int64;
    ListLen: Int64;
    Keys: TRefs;
    Values: TRefs;
    HasValues: Boolean;
    Pending: array[0..MAX_MERGE_PENDING - 1] of TRun;
    N: Integer;
    { the compare function: True if X < Y }
    Compare: function(X, Y: TVmObj): Boolean;
  end;

{ safe_object_compare: PyObject_RichCompareBool(v, w, Py_LT). There
  is no check of the list here: CPython detects a mutation only at
  the end of list_sort_impl, through the Changed flag of the list }
function SortCompare(X, Y: TVmObj): Boolean;
begin
  Result := CompareBool(X, Y, opLt);
end;

{ ISLT(X, Y): True if X < Y; raises on error. The compare function
  is in the merge state, so a sort inside a key function or a
  comparison does not disturb the sort that is running }
function IsLt(var MS: TMergeState; X, Y: TVmObj): Boolean;
begin
  Result := MS.Compare(X, Y);
end;

procedure SortCopy(var Dst: TSortSlice; DI: Integer;
  const Src: TSortSlice; SI: Integer);
begin
  Dst.Keys[Dst.Base + DI] := Src.Keys[Src.Base + SI];
  if Dst.HasValues then
    Dst.Values[Dst.Base + DI] := Src.Values[Src.Base + SI];
end;

procedure SortCopyIncr(var Dst, Src: TSortSlice);
begin
  Dst.Keys[Dst.Base] := Src.Keys[Src.Base];
  if Dst.HasValues then
    Dst.Values[Dst.Base] := Src.Values[Src.Base];
  Inc(Dst.Base);
  Inc(Src.Base);
end;

procedure SortCopyDecr(var Dst, Src: TSortSlice);
begin
  Dst.Keys[Dst.Base] := Src.Keys[Src.Base];
  if Dst.HasValues then
    Dst.Values[Dst.Base] := Src.Values[Src.Base];
  Dec(Dst.Base);
  Dec(Src.Base);
end;

procedure SortMemcpy(var Dst: TSortSlice; DI: Integer;
  const Src: TSortSlice; SI: Integer; N: Integer);
var
  I: Integer;
begin
  for I := 0 to N - 1 do
  begin
    Dst.Keys[Dst.Base + DI + I] := Src.Keys[Src.Base + SI + I];
    if Dst.HasValues then
      Dst.Values[Dst.Base + DI + I] := Src.Values[Src.Base + SI + I];
  end;
end;

procedure SortMemmove(var Dst: TSortSlice; DI: Integer;
  const Src: TSortSlice; SI: Integer; N: Integer);
var
  I: Integer;
begin
  if (Dst.Keys = Src.Keys) and (Dst.Base + DI > Src.Base + SI) then
    for I := N - 1 downto 0 do
    begin
      Dst.Keys[Dst.Base + DI + I] := Src.Keys[Src.Base + SI + I];
      if Dst.HasValues then
        Dst.Values[Dst.Base + DI + I] := Src.Values[Src.Base + SI + I];
    end
  else
    for I := 0 to N - 1 do
    begin
      Dst.Keys[Dst.Base + DI + I] := Src.Keys[Src.Base + SI + I];
      if Dst.HasValues then
        Dst.Values[Dst.Base + DI + I] := Src.Values[Src.Base + SI + I];
    end;
end;

procedure SortAdvance(var S: TSortSlice; N: Integer);
begin
  Inc(S.Base, N);
end;

{ binarysort: binary insertion sort of lo[0..hi), with [lo, start) sorted }
function BinarySort(var MS: TMergeState; var Lo: TSortSlice;
  Hi, Start: Integer): Boolean;
var
  L, R, P: Integer;
  Pivot: TRef;
  PivotVal: TRef;
begin
  Result := False;
  if Lo.Base = Start then
    Inc(Start);
  while Start < Hi do
  begin
    L := Lo.Base;
    R := Start;
    Pivot := Lo.Keys[Start];
    while L < R do
    begin
      P := L + ((R - L) div 2);
      if IsLt(MS, Ob(Pivot), Ob(Lo.Keys[P])) then
        R := P
      else
        L := P + 1;
    end;
    { slide over to make room }
    P := Start;
    while P > L do
    begin
      Lo.Keys[P] := Lo.Keys[P - 1];
      Dec(P);
    end;
    Lo.Keys[L] := Pivot;
    if Lo.HasValues then
    begin
      PivotVal := Lo.Values[Start];
      P := Start;
      while P > L do
      begin
        Lo.Values[P] := Lo.Values[P - 1];
        Dec(P);
      end;
      Lo.Values[L] := PivotVal;
    end;
    Inc(Start);
  end;
  Result := True;
end;

{ count_run: the length of the run at lo; Descending tells the direction }
{ C passes lo by value; we use a local index and never touch Lo.Base }
function CountRun(var MS: TMergeState; const Lo: TSortSlice; Hi: Integer;
  out Descending: Boolean): Int64;
var
  N: Int64;
  Idx: Integer;
begin
  Descending := False;
  Idx := Lo.Base + 1;
  if Idx >= Hi then
    Exit(1);
  N := 2;
  if IsLt(MS, Ob(Lo.Keys[Idx]), Ob(Lo.Keys[Idx - 1])) then
  begin
    Descending := True;
    Inc(Idx);
    while Idx < Hi do
    begin
      if not IsLt(MS, Ob(Lo.Keys[Idx]), Ob(Lo.Keys[Idx - 1])) then
        Break;
      Inc(Idx);
      Inc(N);
    end;
  end
  else
  begin
    Inc(Idx);
    while Idx < Hi do
    begin
      if IsLt(MS, Ob(Lo.Keys[Idx]), Ob(Lo.Keys[Idx - 1])) then
        Break;
      Inc(Idx);
      Inc(N);
    end;
  end;
  Result := N;
end;

{ gallop_left: the position where key belongs in the sorted a[0..n) }
function GallopLeft(var MS: TMergeState; Key: TVmObj;
  const A: TRefs; ABase: Integer; N, Hint: Int64): Int64;
var
  Ofset, LastOfs, K, M, MaxOfs: Int64;
begin
  LastOfs := 0;
  Ofset := 1;
  if IsLt(MS, Ob(A[ABase + Hint]), Key) then
  begin
    { a[hint] < key -- gallop right }
    MaxOfs := N - Hint;
    while Ofset < MaxOfs do
    begin
      if IsLt(MS, Ob(A[ABase + Hint + Ofset]), Key) then
      begin
        LastOfs := Ofset;
        Ofset := (Ofset shl 1) + 1;
      end
      else
        Break;
    end;
    if Ofset > MaxOfs then
      Ofset := MaxOfs;
    Inc(LastOfs, Hint);
    Inc(Ofset, Hint);
  end
  else
  begin
    { key <= a[hint] -- gallop left }
    MaxOfs := Hint + 1;
    while Ofset < MaxOfs do
    begin
      if IsLt(MS, Ob(A[ABase + Hint - Ofset]), Key) then
        Break;
      LastOfs := Ofset;
      Ofset := (Ofset shl 1) + 1;
    end;
    if Ofset > MaxOfs then
      Ofset := MaxOfs;
    K := LastOfs;
    LastOfs := Hint - Ofset;
    Ofset := Hint - K;
  end;
  Inc(LastOfs);
  while LastOfs < Ofset do
  begin
    M := LastOfs + ((Ofset - LastOfs) div 2);
    if IsLt(MS, Ob(A[ABase + M]), Key) then
      LastOfs := M + 1
    else
      Ofset := M;
  end;
  Result := Ofset;
end;

{ gallop_right: like gallop_left, but right of equal elements }
function GallopRight(var MS: TMergeState; Key: TVmObj;
  const A: TRefs; ABase: Integer; N, Hint: Int64): Int64;
var
  Ofset, LastOfs, K, M, MaxOfs: Int64;
begin
  LastOfs := 0;
  Ofset := 1;
  if IsLt(MS, Key, Ob(A[ABase + Hint])) then
  begin
    { key < a[hint] -- gallop left }
    MaxOfs := Hint + 1;
    while Ofset < MaxOfs do
    begin
      if IsLt(MS, Key, Ob(A[ABase + Hint - Ofset])) then
      begin
        LastOfs := Ofset;
        Ofset := (Ofset shl 1) + 1;
      end
      else
        Break;
    end;
    if Ofset > MaxOfs then
      Ofset := MaxOfs;
    K := LastOfs;
    LastOfs := Hint - Ofset;
    Ofset := Hint - K;
  end
  else
  begin
    { a[hint] <= key -- gallop right }
    MaxOfs := N - Hint;
    while Ofset < MaxOfs do
    begin
      if IsLt(MS, Key, Ob(A[ABase + Hint + Ofset])) then
        Break;
      LastOfs := Ofset;
      Ofset := (Ofset shl 1) + 1;
    end;
    if Ofset > MaxOfs then
      Ofset := MaxOfs;
    Inc(LastOfs, Hint);
    Inc(Ofset, Hint);
  end;
  Inc(LastOfs);
  while LastOfs < Ofset do
  begin
    M := LastOfs + ((Ofset - LastOfs) div 2);
    if IsLt(MS, Key, Ob(A[ABase + M])) then
      Ofset := M
    else
      LastOfs := M + 1;
  end;
  Result := Ofset;
end;

{ merge_lo: merge ssa[0..na) with ssb[0..nb), na <= nb }
function MergeLo(var MS: TMergeState; var Ssa: TSortSlice; Na: Int64;
  var Ssb: TSortSlice; Nb: Int64): Boolean;
var
  Dest, TmpA: TSortSlice;
  K, ACount, BCount, MinGallop: Int64;
  I: Integer;
begin
  Result := False;
  { copy ssa to temp }
  TmpA.Keys := nil;
  SetLength(TmpA.Keys, Na);
  TmpA.HasValues := Ssa.HasValues;
  if Ssa.HasValues then
    SetLength(TmpA.Values, Na);
  TmpA.Base := 0;
  for I := 0 to Na - 1 do
  begin
    TmpA.Keys[I] := Ssa.Keys[Ssa.Base + I];
    if Ssa.HasValues then
      TmpA.Values[I] := Ssa.Values[Ssa.Base + I];
  end;
  Dest := Ssa;
  Ssa := TmpA;
  SortCopyIncr(Dest, Ssb);
  Dec(Nb);
  if Nb = 0 then
  begin
    { Fail: copy the rest of the temp back }
    if Na > 0 then
      SortMemcpy(Dest, 0, Ssa, 0, Na);
    Result := True;
    Exit;
  end;
  if Na = 1 then
  begin
    { CopyB: the last element of ssa belongs at the end }
    SortMemmove(Dest, 0, Ssb, 0, Nb);
    SortCopy(Dest, Nb, Ssa, 0);
    Result := True;
    Exit;
  end;
  MinGallop := MS.MinGallop;
  while True do
  begin
    ACount := 0;
    BCount := 0;
    while True do
    begin
      K := 0;
      if IsLt(MS, Ob(Ssb.Keys[Ssb.Base]), Ob(Ssa.Keys[Ssa.Base])) then
        K := 1;
      if K = 1 then
      begin
        SortCopyIncr(Dest, Ssb);
        Inc(BCount);
        ACount := 0;
        Dec(Nb);
        if Nb = 0 then
        begin
          if Na > 0 then
            SortMemcpy(Dest, 0, Ssa, 0, Na);
          Result := True;
          Exit;
        end;
        if BCount >= MinGallop then
          Break;
      end
      else
      begin
        SortCopyIncr(Dest, Ssa);
        Inc(ACount);
        BCount := 0;
        Dec(Na);
        if Na = 1 then
        begin
          SortMemmove(Dest, 0, Ssb, 0, Nb);
          SortCopy(Dest, Nb, Ssa, 0);
          Result := True;
          Exit;
        end;
        if ACount >= MinGallop then
          Break;
      end;
    end;
    Inc(MinGallop);
    repeat
      if MinGallop > 1 then
        Dec(MinGallop);
      MS.MinGallop := MinGallop;
      K := GallopRight(MS, Ob(Ssb.Keys[Ssb.Base]), Ssa.Keys, Ssa.Base,
        Na, 0);
      ACount := K;
      if K > 0 then
      begin
        SortMemcpy(Dest, 0, Ssa, 0, K);
        SortAdvance(Dest, K);
        SortAdvance(Ssa, K);
        Dec(Na, K);
        if Na = 1 then
        begin
          SortMemmove(Dest, 0, Ssb, 0, Nb);
          SortCopy(Dest, Nb, Ssa, 0);
          Result := True;
          Exit;
        end;
        if Na = 0 then
        begin
          Result := True;
          Exit;
        end;
      end;
      SortCopyIncr(Dest, Ssb);
      Dec(Nb);
      if Nb = 0 then
      begin
        if Na > 0 then
          SortMemcpy(Dest, 0, Ssa, 0, Na);
        Result := True;
        Exit;
      end;
      K := GallopLeft(MS, Ob(Ssa.Keys[Ssa.Base]), Ssb.Keys, Ssb.Base,
        Nb, 0);
      BCount := K;
      if K > 0 then
      begin
        SortMemmove(Dest, 0, Ssb, 0, K);
        SortAdvance(Dest, K);
        SortAdvance(Ssb, K);
        Dec(Nb, K);
        if Nb = 0 then
        begin
          if Na > 0 then
            SortMemcpy(Dest, 0, Ssa, 0, Na);
          Result := True;
          Exit;
        end;
      end;
      SortCopyIncr(Dest, Ssa);
      Dec(Na);
      if Na = 1 then
      begin
        SortMemmove(Dest, 0, Ssb, 0, Nb);
        SortCopy(Dest, Nb, Ssa, 0);
        Result := True;
        Exit;
      end;
    until (ACount < MIN_GALLOP) and (BCount < MIN_GALLOP);
    Inc(MinGallop);
    MS.MinGallop := MinGallop;
  end;
end;

{ merge_hi: merge ssa[0..na) with ssb[0..nb), na >= nb }
function MergeHi(var MS: TMergeState; var Ssa: TSortSlice; Na: Int64;
  var Ssb: TSortSlice; Nb: Int64): Boolean;
var
  Dest, BaseA, BaseB, TmpB: TSortSlice;
  K, ACount, BCount, MinGallop: Int64;
  I: Integer;
begin
  Result := False;
  { copy ssb to temp }
  TmpB.Keys := nil;
  SetLength(TmpB.Keys, Nb);
  TmpB.HasValues := Ssb.HasValues;
  if Ssb.HasValues then
    SetLength(TmpB.Values, Nb);
  TmpB.Base := 0;
  for I := 0 to Nb - 1 do
  begin
    TmpB.Keys[I] := Ssb.Keys[Ssb.Base + I];
    if Ssb.HasValues then
      TmpB.Values[I] := Ssb.Values[Ssb.Base + I];
  end;
  Dest := Ssb;
  Inc(Dest.Base, Nb - 1);
  BaseA := Ssa;
  BaseB := TmpB;
  Ssb := TmpB;
  Inc(Ssb.Base, Nb - 1);
  SortAdvance(Ssa, Na - 1);
  SortCopyDecr(Dest, Ssa);
  Dec(Na);
  if Na = 0 then
  begin
    { Fail: copy the rest of the temp back }
    if Nb > 0 then
      SortMemcpy(Dest, -(Nb - 1), BaseB, 0, Nb);
    Result := True;
    Exit;
  end;
  if Nb = 1 then
  begin
    { CopyA }
    SortMemmove(Dest, 1 - Na, Ssa, 1 - Na, Na);
    SortAdvance(Dest, -Na);
    SortAdvance(Ssa, -Na);
    SortCopy(Dest, 0, Ssb, 0);
    Result := True;
    Exit;
  end;
  MinGallop := MS.MinGallop;
  while True do
  begin
    ACount := 0;
    BCount := 0;
    while True do
    begin
      K := 0;
      if IsLt(MS, Ob(Ssb.Keys[Ssb.Base]), Ob(Ssa.Keys[Ssa.Base])) then
        K := 1;
      if K = 1 then
      begin
        SortCopyDecr(Dest, Ssa);
        Inc(ACount);
        BCount := 0;
        Dec(Na);
        if Na = 0 then
        begin
          if Nb > 0 then
            SortMemcpy(Dest, -(Nb - 1), BaseB, 0, Nb);
          Result := True;
          Exit;
        end;
        if ACount >= MinGallop then
          Break;
      end
      else
      begin
        SortCopyDecr(Dest, Ssb);
        Inc(BCount);
        ACount := 0;
        Dec(Nb);
        if Nb = 1 then
        begin
          SortMemmove(Dest, 1 - Na, Ssa, 1 - Na, Na);
          SortAdvance(Dest, -Na);
          SortAdvance(Ssa, -Na);
          SortCopy(Dest, 0, Ssb, 0);
          Result := True;
          Exit;
        end;
        if BCount >= MinGallop then
          Break;
      end;
    end;
    Inc(MinGallop);
    repeat
      if MinGallop > 1 then
        Dec(MinGallop);
      MS.MinGallop := MinGallop;
      K := GallopRight(MS, Ob(Ssb.Keys[Ssb.Base]), BaseA.Keys,
        BaseA.Base, Na, Na - 1);
      K := Na - K;
      ACount := K;
      if K > 0 then
      begin
        SortAdvance(Dest, -K);
        SortAdvance(Ssa, -K);
        SortMemmove(Dest, 1, Ssa, 1, K);
        Dec(Na, K);
        if Na = 0 then
        begin
          if Nb > 0 then
            SortMemcpy(Dest, -(Nb - 1), BaseB, 0, Nb);
          Result := True;
          Exit;
        end;
      end;
      SortCopyDecr(Dest, Ssb);
      Dec(Nb);
      if Nb = 1 then
      begin
        SortMemmove(Dest, 1 - Na, Ssa, 1 - Na, Na);
        SortAdvance(Dest, -Na);
        SortAdvance(Ssa, -Na);
        SortCopy(Dest, 0, Ssb, 0);
        Result := True;
        Exit;
      end;
      K := GallopLeft(MS, Ob(Ssa.Keys[Ssa.Base]), BaseB.Keys,
        BaseB.Base, Nb, Nb - 1);
      K := Nb - K;
      BCount := K;
      if K > 0 then
      begin
        SortAdvance(Dest, -K);
        SortAdvance(Ssb, -K);
        SortMemcpy(Dest, 1, Ssb, 1, K);
        Dec(Nb, K);
        if Nb = 1 then
        begin
          SortMemmove(Dest, 1 - Na, Ssa, 1 - Na, Na);
          SortAdvance(Dest, -Na);
          SortAdvance(Ssa, -Na);
          SortCopy(Dest, 0, Ssb, 0);
          Result := True;
          Exit;
        end;
        if Nb = 0 then
        begin
          Result := True;
          Exit;
        end;
      end;
      SortCopyDecr(Dest, Ssa);
      Dec(Na);
      if Na = 0 then
      begin
        if Nb > 0 then
          SortMemcpy(Dest, -(Nb - 1), BaseB, 0, Nb);
        Result := True;
        Exit;
      end;
    until (ACount < MIN_GALLOP) and (BCount < MIN_GALLOP);
    Inc(MinGallop);
    MS.MinGallop := MinGallop;
  end;
end;

{ merge_at: merge the runs at i and i+1 }
function MergeAt(var MS: TMergeState; I: Integer): Boolean;
var
  Ssa, Ssb: TSortSlice;
  Na, Nb, K: Int64;
begin
  Ssa.Keys := MS.Keys;
  Ssa.Values := MS.Values;
  Ssa.HasValues := MS.HasValues;
  Ssa.Base := MS.Pending[I].Base;
  Na := MS.Pending[I].Len;
  Ssb.Keys := MS.Keys;
  Ssb.Values := MS.Values;
  Ssb.HasValues := MS.HasValues;
  Ssb.Base := MS.Pending[I + 1].Base;
  Nb := MS.Pending[I + 1].Len;
  MS.Pending[I].Len := Na + Nb;
  if I = MS.N - 3 then
    MS.Pending[I + 1] := MS.Pending[I + 2];
  Dec(MS.N);
  K := GallopRight(MS, Ob(Ssb.Keys[Ssb.Base]), Ssa.Keys, Ssa.Base, Na, 0);
  SortAdvance(Ssa, K);
  Dec(Na, K);
  if Na = 0 then
    Exit(True);
  Nb := GallopLeft(MS, Ob(Ssa.Keys[Ssa.Base + Na - 1]), Ssb.Keys,
    Ssb.Base, Nb, Nb - 1);
  if Nb <= 0 then
    Exit(Nb = 0);
  if Na <= Nb then
    Result := MergeLo(MS, Ssa, Na, Ssb, Nb)
  else
    Result := MergeHi(MS, Ssa, Na, Ssb, Nb);
end;

{ powerloop: the "power" of a run, for the powersort merge strategy }
function PowerLoop(S1, N1, N2, N: Int64): Integer;
var
  A, B: Int64;
begin
  Result := 0;
  A := 2 * S1 + N1;
  B := A + N1 + N2;
  while True do
  begin
    Inc(Result);
    if A >= N then
    begin
      Dec(A, N);
      Dec(B, N);
    end
    else if B >= N then
      Break;
    A := A shl 1;
    B := B shl 1;
  end;
end;

{ found_new_run: powersort: merge runs with greater power }
function FoundNewRun(var MS: TMergeState; N2: Int64): Boolean;
var
  S1, N1: Int64;
  Power: Integer;
begin
  Result := True;
  if MS.N > 0 then
  begin
    S1 := MS.Pending[MS.N - 1].Base;
    N1 := MS.Pending[MS.N - 1].Len;
    Power := PowerLoop(S1, N1, N2, MS.ListLen);
    while (MS.N > 1) and (MS.Pending[MS.N - 2].Power > Power) do
      if not MergeAt(MS, MS.N - 2) then
        Exit(False);
    MS.Pending[MS.N - 1].Power := Power;
  end;
end;

{ merge_force_collapse: merge all runs until one remains }
function MergeForceCollapse(var MS: TMergeState): Boolean;
var
  N: Integer;
begin
  Result := True;
  while MS.N > 1 do
  begin
    N := MS.N - 2;
    if (N > 0) and (MS.Pending[N - 1].Len < MS.Pending[N + 1].Len) then
      Dec(N);
    if not MergeAt(MS, N) then
      Exit(False);
  end;
end;

{ merge_compute_minrun }
function ComputeMinRun(N: Int64): Int64;
var
  R: Int64;
begin
  R := 0;
  while N >= 64 do
  begin
    R := R or (N and 1);
    N := N shr 1;
  end;
  Result := N + R;
end;

procedure ReverseSortSlice(var S: TSortSlice; N: Integer);
begin
  ReverseSlice(S.Keys, S.Base, S.Base + N);
  if S.HasValues then
    ReverseSlice(S.Values, S.Base, S.Base + N);
end;

{ list_sort_impl: the adaptive, stable, natural mergesort }
procedure SortListKey(L: TVmList; Key: TVmObj; Reverse: Boolean);
var
  MS: TMergeState;
  Lo: TSortSlice;
  NRemaining, MinRun, N: Int64;
  I: Integer;
  Descending: Boolean;
  Force: Int64;
  SavedCount: Integer;
  SavedA: TRefs;
  SavedChanged, SavedSorting: Boolean;
  Keys: TRefs;
  HasKey: Boolean;
  KeyFunc: TVmObj;
  KR: TRef;
  KeysDone, Succeeded, Modified: Boolean;
begin
  SavedCount := L.Count;
  SavedA := L.A;
  SavedChanged := L.Changed;
  SavedSorting := L.Sorting;
  { list_sort_impl takes the items out: the list is empty while it
    sorts, and a mutation only marks it changed }
  L.A := nil;
  L.Count := 0;
  L.Sorting := True;
  L.Changed := False;
  HasKey := (Key <> nil) and (Key <> NoneO);
  KeyFunc := Key;
  KeysDone := False;
  Succeeded := False;
  try
    if HasKey then
    begin
      { the key is called for every element, also for one }
      Keys := nil;
      SetLength(Keys, SavedCount);
      for I := 0 to SavedCount - 1 do
      begin
        KR := Call1(KeyFunc, Ob(SavedA[I]));
        Keys[I] := KR;
      end;
      Lo.Keys := Keys;
      Lo.Values := SavedA;
      Lo.HasValues := True;
    end
    else
    begin
      Keys := nil;
      Lo.Keys := SavedA;
      Lo.Values := nil;
      Lo.HasValues := False;
    end;
    KeysDone := True;
    Lo.Base := 0;
    MS.Keys := Lo.Keys;
    MS.Values := Lo.Values;
    MS.HasValues := Lo.HasValues;
    MS.ListLen := SavedCount;
    MS.MinGallop := MIN_GALLOP;
    MS.N := 0;
    MS.Compare := @SortCompare;
    if SavedCount >= 2 then
    begin
      NRemaining := SavedCount;
      { reverse sort stability: reverse, sort, reverse }
      if Reverse then
      begin
        if HasKey then
          ReverseSlice(Keys, 0, SavedCount);
        ReverseSlice(SavedA, 0, SavedCount);
      end;
      MinRun := ComputeMinRun(NRemaining);
      repeat
        Lo.Base := SavedCount - NRemaining;
        N := CountRun(MS, Lo, SavedCount, Descending);
        if Descending then
          ReverseSortSlice(Lo, N);
        if N < MinRun then
        begin
          if NRemaining <= MinRun then
            Force := NRemaining
          else
            Force := MinRun;
          if not BinarySort(MS, Lo, Lo.Base + Force, Lo.Base + N) then
            Exit;
          N := Force;
        end;
        if not FoundNewRun(MS, N) then
          Exit;
        MS.Pending[MS.N].Base := Lo.Base;
        MS.Pending[MS.N].Len := N;
        Inc(MS.N);
        Dec(NRemaining, N);
      until NRemaining = 0;
      if not MergeForceCollapse(MS) then
        Exit;
    end;
    Succeeded := True;
  finally
    { fail: only once the key calls are done; a key error goes
      straight to the restore, as keyfunc_fail does in C }
    Modified := False;
    if KeysDone then
    begin
      if Reverse and (SavedCount > 1) then
        ReverseSlice(SavedA, 0, SavedCount);
      Modified := L.Changed;
    end;
    { keyfunc_fail: the items go back in every case, also after an
      exception; what the list holds now was put there during the
      sort and is let go }
    L.A := nil;
    L.Count := 0;
    L.A := SavedA;
    L.Count := SavedCount;
    L.Sorting := SavedSorting;
    L.Changed := SavedChanged;
    if Modified and Succeeded then
      raise ValueErr('list modified during sort');
  end;
end;

{ sorted(list): the hook of VmTypes.SortList }
procedure SortListPlain(L: TVmList);
begin
  SortListKey(L, nil, False);
end;

function ListSortM(S: TVmObj; const A: TArgs): TRef;
var
  L: TVmList;
  P: TObjs;
  KeyObj: TVmObj;
  Rev: Boolean;
begin
  L := TVmList(S);
  P := ParseKw('sort', A, ['key', 'reverse'], 0, 0);
  KeyObj := P[0];
  if (P[1] = nil) or (P[1] = NoneO) then
    Rev := False
  else
    Rev := Truth(P[1]);
  if (KeyObj = nil) or (KeyObj = NoneO) then
    KeyObj := nil;
  SortListKey(L, KeyObj, Rev);
  Result := NoneO;
end;

{ ==== range: Objects/rangeobject.c ==== }

{ get_len_of_range: the number of items, in unsigned arithmetic as
  there; the result always fits a QWord }
function GetLenOfRange(Lo, Hi, Step: Int64): QWord;
begin
  {$PUSH}{$Q-}{$R-}
  { the arithmetic wraps around, as unsigned long does in C }
  if (Step > 0) and (Lo < Hi) then
    Result := 1 + (QWord(Hi) - 1 - QWord(Lo)) div QWord(Step)
  else if (Step < 0) and (Lo > Hi) then
    Result := 1 + (QWord(Lo) - 1 - QWord(Hi)) div (QWord(0) - QWord(Step))
  else
    Result := 0;
  {$POP}
end;

{ compute_range_length: the length as a Python int, also for big ints }
function ComputeRangeLength(Start, Stop, Step: TVmObj): TRef;
var
  LStart, LStop, LStep: Int64;
  ULen: QWord;
  Ok: Boolean;
  Lo, Hi, St: TRef;
  Cmp: Boolean;
  Tmp1, Diff, Tmp2: TRef;
begin
  { fast path: all fit in Int64 }
  Ok := True;
  if TVmInt(Start).IsBig then
    Ok := False
  else
    LStart := TVmInt(Start).V;
  if TVmInt(Stop).IsBig then
    Ok := False
  else
    LStop := TVmInt(Stop).V;
  if TVmInt(Step).IsBig then
    Ok := False
  else
    LStep := TVmInt(Step).V;
  if Ok then
  begin
    ULen := GetLenOfRange(LStart, LStop, LStep);
    { compute_range_length_long: a length too large for a long goes
      the slow way }
    if ULen <= QWord(High(Int64)) then
    begin
      Result := NewInt(Int64(ULen));
      Exit;
    end;
  end;
  { slow path: Python objects }
  Cmp := CompareBool(Step, Ob(NewInt(0)), opGt);
  if Cmp then
  begin
    Lo := Start;
    Hi := Stop;
    St := Step;
  end
  else
  begin
    Lo := Stop;
    Hi := Start;
    St := Unary(Step, nbNeg);
  end;
  if CompareBool(Ob(Lo), Ob(Hi), opGe) then
    Exit(NewInt(0));
  Tmp1 := Binary(Ob(Hi), Ob(Lo), nbSub);
  Diff := Binary(Ob(Tmp1), Ob(NewInt(1)), nbSub);
  Tmp2 := Binary(Ob(Diff), Ob(St), nbFloorDiv);
  Result := Binary(Ob(Tmp2), Ob(NewInt(1)), nbAdd);
end;

function NewRange(Start, Stop, Step: TVmObj): TRef;
var
  O: TVmRange;
  LenRef: TRef;
begin
  LenRef := ComputeRangeLength(Start, Stop, Step);
  O := TVmRange.Create(tyRange);
  O.Start := Start;
  O.Stop := Stop;
  O.Step := Step;
  O.Len := LenRef;
  Result := O;
end;

{ validate_step: the step as an int, or ValueError }
function ValidateStep(Step: TVmObj): TRef;
begin
  if Step = nil then
    Exit(NewInt(1));
  Result := Index(Step);
  if CompareBool(Ob(Result), Ob(NewInt(0)), opEq) then
    raise ValueErr('range() arg 3 must not be zero');
end;

function RangeNew(T: TVmType; const A: TArgs): TRef;
var
  Start, Stop, Step: TRef;
begin
  CheckNoKw('range', A);
  case A.N of
    0:
      raise TypeErr('range expected at least 1 argument, got 0');
    1:
      begin
        Stop := Index(A.Arg(0));
        Start := NewInt(0);
        Step := NewInt(1);
      end;
    2:
      begin
        Start := Index(A.Arg(0));
        Stop := Index(A.Arg(1));
        Step := ValidateStep(nil);
      end;
    3:
      begin
        Start := Index(A.Arg(0));
        Stop := Index(A.Arg(1));
        Step := ValidateStep(A.Arg(2));
      end;
    else
      raise TypeErr(Format('range expected at most 3 arguments, got %d',
        [A.N]));
  end;
  Result := NewRange(Ob(Start), Ob(Stop), Ob(Step));
end;

function RangeLen(S: TVmObj): Int64;
begin
  Result := IntVal(Ob(TVmRange(S).Len));
end;

{ compute_item: start + i * step }
function ComputeItem(R: TVmRange; I: TVmObj): TRef;
var
  Incr: TRef;
begin
  if CompareBool(Ob(R.Step), Ob(NewInt(1)), opEq) then
    Exit(Binary(Ob(R.Start), I, nbAdd));
  Incr := Binary(I, Ob(R.Step), nbMul);
  Result := Binary(Ob(R.Start), Ob(Incr), nbAdd);
end;

{ compute_range_item: the item at the index arg, with its errors }
function ComputeRangeItem(R: TVmRange; Arg: TVmObj): TRef;
var
  I: TRef;
  Cmp: Boolean;
begin
  if CompareBool(Arg, Ob(NewInt(0)), opLt) then
    I := Binary(Ob(R.Len), Arg, nbAdd)
  else
    I := Arg;
  Cmp := CompareBool(Ob(I), Ob(NewInt(0)), opLt);
  if not Cmp then
    Cmp := CompareBool(Ob(I), Ob(R.Len), opGe);
  if Cmp then
    raise IndexErr('range object index out of range');
  Result := ComputeItem(R, Ob(I));
end;

function RangeItem(S: TVmObj; I: Int64): TRef;
var
  R: TVmRange;
  Arg: TRef;
begin
  R := TVmRange(S);
  Arg := NewInt(I);
  Result := ComputeRangeItem(R, Ob(Arg));
end;

{ compute_slice: a range sliced by a slice object }
function ComputeSlice(R: TVmRange; Sl: TVmSlice): TRef;
var
  St, Sp, Stp: TRef;
  SubStart, SubStop, SubStep: TRef;
begin
  SliceLongIndices(Sl, Ob(R.Len), St, Sp, Stp);
  SubStep := Binary(Ob(R.Step), Ob(Stp), nbMul);
  SubStart := ComputeItem(R, Ob(St));
  SubStop := ComputeItem(R, Ob(Sp));
  Result := NewRange(Ob(SubStart), Ob(SubStop), Ob(SubStep));
end;

function RangeSubscript(S, Item: TVmObj): TRef;
var
  R: TVmRange;
  I: TRef;
begin
  R := TVmRange(S);
  if HasIndex(Item) then
  begin
    I := Index(Item);
    Result := ComputeRangeItem(R, Ob(I));
    Exit;
  end;
  if Item is TVmSlice then
    Exit(ComputeSlice(R, TVmSlice(Item)));
  raise TypeErr('range indices must be integers or slices, not ' +
    Item.Typ.Name);
end;

{ range_contains_long: is ob in the range, for an int ob }
function RangeContainsLong(R: TVmRange; Obj: TVmObj): Boolean;
var
  Cmp1, Cmp2, Cmp3: Boolean;
  Tmp1, Tmp2: TRef;
begin
  Cmp1 := CompareBool(VmCore.Ob(R.Step), VmCore.Ob(NewInt(0)), opGt);
  if Cmp1 then
  begin
    Cmp2 := CompareBool(VmCore.Ob(R.Start), Obj, opLe);
    Cmp3 := CompareBool(Obj, VmCore.Ob(R.Stop), opLt);
  end
  else
  begin
    Cmp2 := CompareBool(Obj, VmCore.Ob(R.Start), opLe);
    Cmp3 := CompareBool(VmCore.Ob(R.Stop), Obj, opLt);
  end;
  if not Cmp2 or not Cmp3 then
    Exit(False);
  Tmp1 := Binary(Obj, VmCore.Ob(R.Start), nbSub);
  Tmp2 := Binary(VmCore.Ob(Tmp1), VmCore.Ob(R.Step), nbMod);
  Result := CompareBool(VmCore.Ob(Tmp2), VmCore.Ob(NewInt(0)), opEq);
end;

function RangeContains(S, V: TVmObj): Boolean;
var
  R: TVmRange;
  It, X: TRef;
begin
  R := TVmRange(S);
  if IsInt(V) then
    Exit(RangeContainsLong(R, V));
  { fall back to iteration }
  Result := False;
  It := Iter(S);
  while True do
  begin
    X := IterNext(Ob(It));
    if X = nil then
      Break;
    if CompareBool(Ob(X), V, opEq) then
      Exit(True);
  end;
end;

{ range_equals: are two ranges equal }
function RangeEquals(R0, R1: TVmRange): Boolean;
begin
  if R0 = R1 then
    Exit(True);
  if not CompareBool(Ob(R0.Len), Ob(R1.Len), opEq) then
    Exit(False);
  if not Truth(Ob(R0.Len)) then
    Exit(True);
  if not CompareBool(Ob(R0.Start), Ob(R1.Start), opEq) then
    Exit(False);
  if CompareBool(Ob(R0.Len), Ob(NewInt(1)), opEq) then
    Exit(True);
  Result := CompareBool(Ob(R0.Step), Ob(R1.Step), opEq);
end;

function RangeRich(A, B: TVmObj; Op: Integer): TRef;
var
  Eq: Boolean;
begin
  if not (B is TVmRange) then
    Exit(NotImplO);
  case Op of
    opEq, opNe:
      begin
        Eq := RangeEquals(TVmRange(A), TVmRange(B));
        if Op = opNe then
          Eq := not Eq;
        Result := NewBool(Eq);
      end;
    else
      Result := NotImplO;
  end;
end;

function RangeHash(S: TVmObj): Int64;
var
  R: TVmRange;
  T: TRef;
  H: Int64;
begin
  R := TVmRange(S);
  if not Truth(Ob(R.Len)) then
    T := Tuple3(Ob(R.Len), NoneO, NoneO)
  else if CompareBool(Ob(R.Len), Ob(NewInt(1)), opEq) then
    T := Tuple3(Ob(R.Len), Ob(R.Start), NoneO)
  else
    T := Tuple3(Ob(R.Len), Ob(R.Start), Ob(R.Step));
  H := HashOf(Ob(T));
  Result := H;
end;

function RangeCountM(S: TVmObj; const A: TArgs): TRef;
var
  R: TVmRange;
  V: TVmObj;
  It, X: TRef;
  Cnt: Int64;
begin
  CheckPos('count', A, 1, 1);
  R := TVmRange(S);
  V := A.Arg(0);
  if IsInt(V) then
  begin
    if RangeContainsLong(R, V) then
      Exit(NewInt(1))
    else
      Exit(NewInt(0));
  end;
  Cnt := 0;
  It := Iter(S);
  while True do
  begin
    X := IterNext(Ob(It));
    if X = nil then
      Break;
    if CompareBool(Ob(X), V, opEq) then
      Inc(Cnt);
  end;
  Result := NewInt(Cnt);
end;

function RangeIndexM(S: TVmObj; const A: TArgs): TRef;
var
  R: TVmRange;
  V: TVmObj;
  It, X: TRef;
  Idx: Int64;
  Sub: TRef;
begin
  CheckPos('index', A, 1, 1);
  R := TVmRange(S);
  V := A.Arg(0);
  if not IsInt(V) then
  begin
    Idx := 0;
    It := Iter(S);
    while True do
    begin
      X := IterNext(Ob(It));
      if X = nil then
        Break;
      if CompareBool(Ob(X), V, opEq) then
        Exit(NewInt(Idx));
      Inc(Idx);
    end;
    raise ValueErr('sequence.index(x): x not in sequence');
  end;
  if not RangeContainsLong(R, V) then
    raise ValueErr(ReprS(V) + ' is not in range');
  Sub := Binary(V, Ob(R.Start), nbSub);
  if CompareBool(Ob(R.Step), Ob(NewInt(1)), opEq) then
    Exit(Sub);
  Result := Binary(Ob(Sub), Ob(R.Step), nbFloorDiv);
end;

function RangeRepr(S: TVmObj): TRef;
var
  R: TVmRange;
  IStep: Int64;
begin
  R := TVmRange(S);
  if TVmInt(Ob(R.Step)).IsBig then
    IStep := -1
  else
    IStep := TVmInt(Ob(R.Step)).V;
  if IStep = 1 then
    Result := NewStr('range(' + ReprS(Ob(R.Start)) + ', ' +
      ReprS(Ob(R.Stop)) + ')')
  else
    Result := NewStr('range(' + ReprS(Ob(R.Start)) + ', ' +
      ReprS(Ob(R.Stop)) + ', ' + ReprS(Ob(R.Step)) + ')');
end;

function RangeReduce(S: TVmObj; const A: TArgs): TRef;
var
  R: TVmRange;
begin
  R := TVmRange(S);
  Result := Tuple2(S.Typ,
    Ob(Tuple3(Ob(R.Start), Ob(R.Stop), Ob(R.Step))));
end;

function RangeBool(S: TVmObj): Boolean;
begin
  Result := Truth(Ob(TVmRange(S).Len));
end;

function RangeGetStart(S: TVmObj): TRef;
begin
  Result := TVmRange(S).Start;
end;

function RangeGetStop(S: TVmObj): TRef;
begin
  Result := TVmRange(S).Stop;
end;

function RangeGetStep(S: TVmObj): TRef;
begin
  Result := TVmRange(S).Step;
end;

{ ---- range iterator (fast, C longs) ---- }

function LongRangeIterNew(R: TVmRange): TRef; forward;

function RangeIterNew(R: TVmRange): TRef;
var
  It: TVmRangeIter;
  LStart, LStop, LStep: Int64;
  ULen: QWord;
  Ok: Boolean;
begin
  { if all fields fit in Int64, use the fast iterator }
  Ok := not TVmInt(Ob(R.Start)).IsBig and
    not TVmInt(Ob(R.Stop)).IsBig and
    not TVmInt(Ob(R.Step)).IsBig and
    not TVmInt(Ob(R.Len)).IsBig;
  if Ok then
  begin
    LStart := TVmInt(Ob(R.Start)).V;
    LStop := TVmInt(Ob(R.Stop)).V;
    LStep := TVmInt(Ob(R.Step)).V;
    ULen := GetLenOfRange(LStart, LStop, LStep);
    { range_iter: a length too large for a long goes the long way }
    if ULen > QWord(High(Int64)) then
      Ok := False;
    { check for overflow of lstart + ulen * lstep }
    if Ok and (ULen > 0) then
    begin
      if LStep > 0 then
      begin
        if LStop > High(Int64) - (LStep - 1) then
          Ok := False;
      end
      else
      begin
        if LStop < (-1 - LStep) - High(Int64) - 1 then
          Ok := False;
      end;
    end;
  end;
  if Ok then
  begin
    It := TVmRangeIter.Create(tyRangeIter);
    It.Start := LStart;
    It.Step := LStep;
    It.Len := Int64(ULen);
    Result := It;
    Exit;
  end;
  { long range iterator }
  Result := LongRangeIterNew(R);
end;

function RangeIterNext(S: TVmObj): TRef;
var
  It: TVmRangeIter;
  Res: Int64;
begin
  It := TVmRangeIter(S);
  if It.Len > 0 then
  begin
    Res := It.Start;
    It.Start := Res + It.Step;
    Dec(It.Len);
    Result := NewInt(Res);
    Exit;
  end;
  Result := nil;
end;

function RangeIterLen(S: TVmObj; const A: TArgs): TRef;
begin
  Result := NewInt(TVmRangeIter(S).Len);
end;

function RangeIterReduce(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmRangeIter;
  M, F: TRef;
  StartR, StopR, StepR, RangeR: TRef;
begin
  It := TVmRangeIter(S);
  M := ImportModule('builtins');
  F := GetAttrS(Ob(M), 'iter');
  StartR := NewInt(It.Start);
  StopR := NewInt(It.Start + It.Len * It.Step);
  StepR := NewInt(It.Step);
  RangeR := NewRange(Ob(StartR), Ob(StopR), Ob(StepR));
  { rangeiter_reduce: (iter, (range,), None) }
  Result := Tuple3(Ob(F), Ob(Tuple1(Ob(RangeR))), NoneO);
end;

function RangeIterSetState(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmRangeIter;
  Idx: Int64;
begin
  CheckPos('__setstate__', A, 1, 1);
  It := TVmRangeIter(S);
  Idx := IntVal(A.Arg(0));
  if Idx < 0 then
    Idx := 0
  else if Idx > It.Len then
    Idx := It.Len;
  It.Start := It.Start + Idx * It.Step;
  Dec(It.Len, Idx);
  Result := NoneO;
end;

{ ---- long range iterator (Python ints) ---- }

function LongRangeIterNew(R: TVmRange): TRef;
var
  It: TVmLongRangeIter;
begin
  It := TVmLongRangeIter.Create(tyLongRangeIter);
  It.Start := R.Start;
  It.Step := R.Step;
  It.Len := R.Len;
  Result := It;
end;

function LongRangeIterNext(S: TVmObj): TRef;
var
  It: TVmLongRangeIter;
  NewStart, NewLen: TRef;
  Res: TRef;
begin
  It := TVmLongRangeIter(S);
  if not CompareBool(Ob(It.Len), Ob(NewInt(0)), opGt) then
    Exit(nil);
  NewStart := Binary(Ob(It.Start), Ob(It.Step), nbAdd);
  NewLen := Binary(Ob(It.Len), Ob(NewInt(1)), nbSub);
  Res := It.Start;
  It.Start := NewStart;
  It.Len := NewLen;
  Result := Res;
end;

function LongRangeIterLen(S: TVmObj; const A: TArgs): TRef;
begin
  Result := TVmLongRangeIter(S).Len;
end;

function LongRangeIterReduce(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmLongRangeIter;
  M, F: TRef;
  Product, StopR, RangeR: TRef;
begin
  It := TVmLongRangeIter(S);
  M := ImportModule('builtins');
  F := GetAttrS(Ob(M), 'iter');
  Product := Binary(Ob(It.Len), Ob(It.Step), nbMul);
  StopR := Binary(Ob(It.Start), Ob(Product), nbAdd);
  RangeR := NewRange(Ob(It.Start), Ob(StopR), Ob(It.Step));
  Result := Tuple3(Ob(F), Ob(Tuple1(Ob(RangeR))), NoneO);
end;

function LongRangeIterSetState(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmLongRangeIter;
  State: TVmObj;
  Product, NewStart, NewLen: TRef;
begin
  CheckPos('__setstate__', A, 1, 1);
  It := TVmLongRangeIter(S);
  State := A.Arg(0);
  { clip the value }
  if CompareBool(State, Ob(NewInt(0)), opLt) then
    State := Ob(NewInt(0))
  else if CompareBool(Ob(It.Len), State, opLt) then
    State := Ob(It.Len);
  Product := Binary(State, Ob(It.Step), nbMul);
  NewStart := Binary(Ob(It.Start), Ob(Product), nbAdd);
  NewLen := Binary(Ob(It.Len), State, nbSub);
  It.Start := NewStart;
  It.Len := NewLen;
  Result := NoneO;
end;

function RangeIter(S: TVmObj): TRef;
begin
  Result := RangeIterNew(TVmRange(S));
end;

function RangeReverseM(S: TVmObj; const A: TArgs): TRef;
var
  R: TVmRange;
  LStart, LStop, LStep, NewStart, NewStop: Int64;
  ULen: QWord;
  Ok: Boolean;
  It: TVmRangeIter;
  LIt: TVmLongRangeIter;
  Diff, Product, Sum: TRef;
begin
  CheckNoKw('__reversed__', A);
  CheckPos('__reversed__', A, 0, 0);
  R := TVmRange(S);
  { fast path: all fit in Int64 }
  Ok := not TVmInt(Ob(R.Start)).IsBig and
    not TVmInt(Ob(R.Stop)).IsBig and
    not TVmInt(Ob(R.Step)).IsBig;
  if Ok then
  begin
    LStart := TVmInt(Ob(R.Start)).V;
    LStop := TVmInt(Ob(R.Stop)).V;
    LStep := TVmInt(Ob(R.Step)).V;
    { range_reverse: check for possible overflow of -LStep }
    if LStep = Low(Int64) then
      Ok := False
    else if LStep > 0 then
    begin
      { overflow of LStart - LStep below Low(Int64); both sides are
        compared as unsigned, as there }
      {$PUSH}{$Q-}{$R-}
      if QWord(LStart) - QWord(Low(Int64)) < QWord(LStep) then
        Ok := False;
      {$POP}
    end
    else
    begin
      { overflow of LStart - LStep above High(Int64) }
      {$PUSH}{$Q-}{$R-}
      if QWord(High(Int64)) - QWord(LStart) < QWord(0) - QWord(LStep) then
        Ok := False;
      {$POP}
    end;
    if Ok then
    begin
      ULen := GetLenOfRange(LStart, LStop, LStep);
      if ULen > QWord(High(Int64)) then
        Ok := False
      else
      begin
        NewStop := LStart - LStep;
        { new_start = new_stop + ulen * lstep, in unsigned arithmetic
          as there }
        {$PUSH}{$Q-}{$R-}
        NewStart := Int64(QWord(NewStop) + ULen * QWord(LStep));
        {$POP}
        It := TVmRangeIter.Create(tyRangeIter);
        It.Start := NewStart;
        It.Step := -LStep;
        It.Len := Int64(ULen);
        Result := It;
        Exit;
      end;
    end;
  end;
  { long path }
  LIt := TVmLongRangeIter.Create(tyLongRangeIter);
  LIt.Len := R.Len;
  Diff := Binary(Ob(R.Len), Ob(NewInt(1)), nbSub);
  Product := Binary(Ob(Diff), Ob(R.Step), nbMul);
  Sum := Binary(Ob(R.Start), Ob(Product), nbAdd);
  LIt.Start := Sum;
  LIt.Step := Unary(Ob(R.Step), nbNeg);
  Result := LIt;
end;

{ ==== iterobject.c: the sequence iterator and the callable iterator ==== }

function SeqIterNew(Seq: TVmObj): TRef;
var
  It: TVmSeqIter;
begin
  It := TVmSeqIter.Create(tySeqIter);
  It.Index := 0;
  It.Seq := Seq;
  Result := It;
  It.Track;
end;

function SeqIterNext(S: TVmObj): TRef;
var
  It: TVmSeqIter;
  Res: TRef;
begin
  It := TVmSeqIter(S);
  if It.Seq = nil then
    Exit(nil);
  if It.Index = High(Int64) then
    raise OverflowErr('iter index too large');
  try
    Res := SeqItem(Ob(It.Seq), It.Index);
    Inc(It.Index);
    Result := Res;
  except
    on E: EVmError do
    begin
      if ErrIs(E, exIndexError) or ErrIs(E, exStopIteration) then
      begin
        It.Seq := nil;
        Result := nil;
      end
      else
        raise;
    end;
  end;
end;

function SeqIterLen(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmSeqIter;
  SeqSize, L: Int64;
begin
  It := TVmSeqIter(S);
  if It.Seq <> nil then
  begin
    if (Ob(It.Seq).Typ.S[sqLen] <> nil) or
      (Ob(It.Seq).Typ.S[mpLen] <> nil) then
    begin
      SeqSize := LenOf(Ob(It.Seq));
      L := SeqSize - It.Index;
      if L >= 0 then
        Exit(NewInt(L));
    end
    else
      Exit(NotImplO);
  end;
  Result := NewInt(0);
end;

function SeqIterReduce(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmSeqIter;
  M, F: TRef;
begin
  It := TVmSeqIter(S);
  M := ImportModule('builtins');
  F := GetAttrS(Ob(M), 'iter');
  if It.Seq <> nil then
    { iter_reduce: (iter, (seq,), index) }
    Result := Tuple3(Ob(F), Ob(Tuple1(Ob(It.Seq))),
      Ob(NewInt(It.Index)))
  else
    Result := Tuple2(Ob(F), Ob(Tuple1(Ob(EmptyTuple))));
end;

function SeqIterSetState(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmSeqIter;
  Idx: Int64;
begin
  CheckPos('__setstate__', A, 1, 1);
  It := TVmSeqIter(S);
  Idx := IntVal(A.Arg(0));
  if It.Seq <> nil then
  begin
    if Idx < 0 then
      Idx := 0;
    It.Index := Idx;
  end;
  Result := NoneO;
end;

{ ---- callable iterator ---- }

function NewCallIter(F, Sentinel: TVmObj): TRef;
var
  It: TVmCallIter;
begin
  It := TVmCallIter.Create(tyCallIter);
  It.Call := F;
  It.Sentinel := Sentinel;
  Result := It;
  It.Track;
end;

function CallIterNext(S: TVmObj): TRef;
var
  It: TVmCallIter;
  Res: TRef;
  Ok: Boolean;
begin
  It := TVmCallIter(S);
  if It.Call = nil then
    Exit(nil);
  try
    Res := Call0(Ob(It.Call));
  except
    on E: EVmError do
    begin
      if ErrIs(E, exStopIteration) then
      begin
        It.Call := nil;
        It.Sentinel := nil;
        Result := nil;
        Exit;
      end;
      raise;
    end;
  end;
  if It.Sentinel <> nil then
  begin
    Ok := CompareBool(Ob(It.Sentinel), Ob(Res), opEq);
    if not Ok then
      Exit(Res);
    It.Call := nil;
    It.Sentinel := nil;
    Result := nil;
    Exit;
  end;
  Result := Res;
end;

function CallIterReduce(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmCallIter;
  M, F: TRef;
begin
  It := TVmCallIter(S);
  M := ImportModule('builtins');
  F := GetAttrS(Ob(M), 'iter');
  if (It.Call <> nil) and (It.Sentinel <> nil) then
    Result := Tuple2(Ob(F), Ob(Tuple2(Ob(It.Call), Ob(It.Sentinel))))
  else
    { calliter_reduce: Py_BuildValue("N(())", iter) }
    Result := Tuple2(Ob(F), Ob(Tuple1(Ob(EmptyTuple))));
end;

{ ==== set: Objects/setobject.c ==== }

{$PUSH}{$Q-}{$R-}
{ the hash arithmetic must wrap around, as size_t does in C }

const
  { PySet_MINSIZE, LINEAR_PROBES and PERTURB_SHIFT of setobject.c }
  SetMinSize = 8;
  LinearProbes = 9;
  PerturbShift = 5;

constructor TVmSet.Create(AType: TVmType);
begin
  inherited Create(AType);
  Mask := SetMinSize - 1;
  SetLength(Table, SetMinSize);
end;

{ set_lookkey: the place of K in the table, or of the empty place where it
  would go. A comparison that changes the set starts the search again }
function SetLookKey(S: TVmSet; K: TVmObj; H: Int64): Int64;
var
  P: QWord;
  I, J, Probes: Int64;
  Keep: TRef;
  Ver: QWord;
  KStr: Boolean;
label
  Again;
begin
  KStr := K.Typ = tyStr;
Again:
  P := QWord(H);
  I := Int64(P and QWord(S.Mask));
  while True do
  begin
    Probes := 0;
    if I + LinearProbes <= S.Mask then
      Probes := LinearProbes;
    J := I;
    while True do
    begin
      if (S.Table[J].Key = nil) and (S.Table[J].Hash = 0) then
        Exit(J);
      if S.Table[J].Hash = H then
      begin
        if Ob(S.Table[J].Key) = K then
          Exit(J);
        if KStr and (Ob(S.Table[J].Key).Typ = tyStr) then
        begin
          if TVmStr(Ob(S.Table[J].Key)).S = TVmStr(K).S then
            Exit(J);
        end
        else
        begin
          Ver := S.Version;
          Keep := S.Table[J].Key;
          if CompareBool(Ob(Keep), K, opEq) then
          begin
            if Ver <> S.Version then
              goto Again;
            Exit(J);
          end;
          if Ver <> S.Version then
            goto Again;
        end;
      end;
      if Probes = 0 then
        Break;
      Dec(Probes);
      Inc(J);
    end;
    P := P shr PerturbShift;
    I := Int64((QWord(I) * 5 + P + 1) and QWord(S.Mask));
  end;
end;

{ set_insert_clean: put K into a table that does not have it yet }
procedure SetInsertClean(S: TVmSet; const K: TRef; H: Int64);
var
  P: QWord;
  I, J: Int64;
begin
  P := QWord(H);
  I := Int64(P and QWord(S.Mask));
  while True do
  begin
    if S.Table[I].Key = nil then
    begin
      S.Table[I].Key := K;
      S.Table[I].Hash := H;
      Exit;
    end;
    if I + LinearProbes <= S.Mask then
      for J := 1 to LinearProbes do
        if S.Table[I + J].Key = nil then
        begin
          S.Table[I + J].Key := K;
          S.Table[I + J].Hash := H;
          Exit;
        end;
    P := P shr PerturbShift;
    I := Int64((QWord(I) * 5 + P + 1) and QWord(S.Mask));
  end;
end;

{ set_table_resize: a new table for at least MinUsed keys, with all the
  keys back in it; the dummies go away }
procedure SetTableResize(S: TVmSet; MinUsed: Int64);
var
  NewSize, I: Int64;
  Old: array of TSetEntry;
begin
  NewSize := SetMinSize;
  while NewSize <= MinUsed do
    NewSize := NewSize * 2;
  Old := S.Table;
  S.Table := nil;
  SetLength(S.Table, NewSize);
  S.Mask := NewSize - 1;
  S.Fill := S.Used;
  for I := 0 to High(Old) do
    if Old[I].Key <> nil then
      SetInsertClean(S, Old[I].Key, Old[I].Hash);
  Old := nil;
  Inc(S.Version);
end;

{ set_add_entry: put K with the hash H into the table, unless it is
  there already }
procedure SetAddEntry(S: TVmSet; K: TVmObj; H: Int64);
var
  P: QWord;
  I, J, Probes, FreeSlot: Int64;
  Keep: TRef;
  Ver: QWord;
  KStr: Boolean;
label
  Again, FoundUnused, FoundActive;
begin
  KStr := K.Typ = tyStr;
Again:
  P := QWord(H);
  I := Int64(P and QWord(S.Mask));
  FreeSlot := -1;
  while True do
  begin
    Probes := 0;
    if I + LinearProbes <= S.Mask then
      Probes := LinearProbes;
    J := I;
    while True do
    begin
      if (S.Table[J].Key = nil) and (S.Table[J].Hash = 0) then
        goto FoundUnused;
      if S.Table[J].Hash = H then
      begin
        if Ob(S.Table[J].Key) = K then
          goto FoundActive;
        if KStr and (Ob(S.Table[J].Key).Typ = tyStr) then
        begin
          if TVmStr(Ob(S.Table[J].Key)).S = TVmStr(K).S then
            goto FoundActive;
        end
        else
        begin
          Ver := S.Version;
          Keep := S.Table[J].Key;
          if CompareBool(Ob(Keep), K, opEq) then
          begin
            if Ver <> S.Version then
              goto Again;
            goto FoundActive;
          end;
          if Ver <> S.Version then
            goto Again;
        end;
      end
      else if (S.Table[J].Key = nil) and (S.Table[J].Hash = -1) then
        FreeSlot := J;
      if Probes = 0 then
        Break;
      Dec(Probes);
      Inc(J);
    end;
    P := P shr PerturbShift;
    I := Int64((QWord(I) * 5 + P + 1) and QWord(S.Mask));
  end;
FoundUnused:
  begin
    if FreeSlot >= 0 then
    begin
      Inc(S.Used);
      S.Table[FreeSlot].Key := K;
      S.Table[FreeSlot].Hash := H;
      Inc(S.Version);
      S.HashDone := False;
      Exit;
    end;
    Inc(S.Fill);
    Inc(S.Used);
    S.Table[J].Key := K;
    S.Table[J].Hash := H;
    Inc(S.Version);
    S.HashDone := False;
    if S.Fill * 5 < S.Mask * 3 then
      Exit;
    if S.Used > 50000 then
      SetTableResize(S, S.Used * 2)
    else
      SetTableResize(S, S.Used * 4);
  end;
FoundActive:
  begin
    { K was there already }
  end;
end;

{ set_contains_entry with a known hash }
function SetContainsEntry(S: TVmSet; K: TVmObj; H: Int64): Boolean;
begin
  Result := S.Table[SetLookKey(S, K, H)].Key <> nil;
end;

{ set_discard_entry with a known hash: False when K was not there }
function SetDiscardEntry(S: TVmSet; K: TVmObj; H: Int64): Boolean;
var
  I: Int64;
  Old: TRef;
begin
  I := SetLookKey(S, K, H);
  Result := S.Table[I].Key <> nil;
  if not Result then
    Exit;
  Inc(S.Version);
  Old := S.Table[I].Key;
  S.Table[I].Key := nil;
  S.Table[I].Hash := -1;
  Dec(S.Used);
  S.HashDone := False;
  Old := nil;
end;

{$POP}

procedure TVmSet.Traverse(V: TVisit);
var
  I: Int64;
begin
  inherited Traverse(V);
  for I := 0 to Mask do
    if Table[I].Key <> nil then
      VmCore.PyVisit(V, Table[I].Key);
end;

procedure TVmSet.ClearRefs;
begin
  inherited ClearRefs;
  Clear;
end;

function TVmSet.Has(K: TVmObj): Boolean;
begin
  Result := SetContainsEntry(Self, K, HashOf(K));
end;

procedure TVmSet.Add(K: TVmObj);
begin
  SetAddEntry(Self, K, HashOf(K));
end;

function TVmSet.Discard(K: TVmObj): Boolean;
begin
  Result := SetDiscardEntry(Self, K, HashOf(K));
end;

procedure TVmSet.Clear;
var
  Old: array of TSetEntry;
begin
  Inc(Version);
  Old := Table;
  Table := nil;
  SetLength(Table, SetMinSize);
  Mask := SetMinSize - 1;
  Fill := 0;
  Used := 0;
  Finger := 0;
  HashDone := False;
  Old := nil;
end;

function TVmSet.Next(var Pos: Int64; out K: TVmObj): Boolean;
var
  I: Int64;
begin
  I := Pos;
  while (I <= Mask) and (Table[I].Key = nil) do
    Inc(I);
  Pos := I + 1;
  if I > Mask then
  begin
    K := nil;
    Exit(False);
  end;
  K := Ob(Table[I].Key);
  Result := True;
end;

{ set_merge: all the keys of Other into S, keeping the table order of
  setobject.c }
procedure SetMerge(S, Other: TVmSet);
var
  I: Int64;
begin
  if (Other = S) or (Other.Used = 0) then
    Exit;
  if (S.Fill + Other.Used) * 5 >= S.Mask * 3 then
    SetTableResize(S, (S.Used + Other.Used) * 2);
  if (S.Fill = 0) and (S.Mask = Other.Mask) and
    (Other.Fill = Other.Used) then
  begin
    { two tables of the same size, the other without dummies: copy }
    for I := 0 to Other.Mask do
      if Other.Table[I].Key <> nil then
      begin
        S.Table[I].Key := Other.Table[I].Key;
        S.Table[I].Hash := Other.Table[I].Hash;
      end;
    S.Fill := Other.Fill;
    S.Used := Other.Used;
    Inc(S.Version);
    S.HashDone := False;
    Exit;
  end;
  if S.Fill = 0 then
  begin
    { an empty table: insert each key as set_insert_clean does }
    S.Fill := Other.Used;
    S.Used := Other.Used;
    for I := 0 to Other.Mask do
      if Other.Table[I].Key <> nil then
        SetInsertClean(S, Other.Table[I].Key, Other.Table[I].Hash);
    Inc(S.Version);
    S.HashDone := False;
    Exit;
  end;
  for I := 0 to Other.Mask do
    if Other.Table[I].Key <> nil then
      SetAddEntry(S, Ob(Other.Table[I].Key), Other.Table[I].Hash);
end;

{ set_update_internal: add everything that Other gives }
procedure SetUpdateInternal(S: TVmSet; Other: TVmObj);
var
  It, X: TRef;
  D: TVmDict;
  I: Integer;
begin
  if Other is TVmSet then
  begin
    SetMerge(S, TVmSet(Other));
    Exit;
  end;
  if Other.Typ = tyDict then
  begin
    D := TVmDict(Other);
    if (S.Fill + D.Count) * 5 >= S.Mask * 3 then
      SetTableResize(S, (S.Used + D.Count) * 2);
    for I := 0 to D.EntryCount - 1 do
      if D.Entries[I].Key <> nil then
        SetAddEntry(S, Ob(D.Entries[I].Key), D.Entries[I].Hash);
    Exit;
  end;
  It := Iter(Other);
  while True do
  begin
    X := IterNext(Ob(It));
    if X = nil then
      Break;
    SetAddEntry(S, Ob(X), HashOf(Ob(X)));
  end;
end;

{ make_new_set: a new set of the type T, filled from Iterable if it is
  not nil }
function MakeNewSet(T: TVmType; Iterable: TVmObj): TRef;
var
  S: TVmSet;
begin
  Result := Alloc(T);
  S := TVmSet(Ob(Result));
  Ob(Result).Track;
  if Iterable <> nil then
    SetUpdateInternal(S, Iterable);
end;

function NewSet(Frozen: Boolean): TRef;
begin
  if Frozen then
    Result := MakeNewSet(tyFrozenSet, nil)
  else
    Result := MakeNewSet(tySet, nil);
end;

function SetOf(O: TVmObj; Frozen: Boolean): TRef;
begin
  if Frozen then
    Result := MakeNewSet(tyFrozenSet, O)
  else
    Result := MakeNewSet(tySet, O);
end;

{ make_new_set_basetype: the type that a copy or an operation of a set
  makes }
function SetBaseType(T: TVmType): TVmType;
begin
  if (T <> tySet) and (T <> tyFrozenSet) then
  begin
    if T.IsSub(tySet) then
      Exit(tySet);
    Exit(tyFrozenSet);
  end;
  Result := T;
end;

{ set_copy }
function SetCopyOf(S: TVmObj): TRef;
begin
  Result := MakeNewSet(SetBaseType(S.Typ), S);
end;

{ set_pop: remove and return the key at the finger }
function SetPopOf(S: TVmSet): TRef;
var
  I: Int64;
  K: TRef;
begin
  if S.Used = 0 then
    raise ErrOf(exKeyError, 'pop from an empty set');
  I := S.Finger and S.Mask;
  while S.Table[I].Key = nil do
  begin
    Inc(I);
    if I > S.Mask then
      I := 0;
  end;
  K := S.Table[I].Key;
  S.Table[I].Key := nil;
  S.Table[I].Hash := -1;
  Dec(S.Used);
  S.Finger := I + 1;
  Inc(S.Version);
  S.HashDone := False;
  Result := K;
end;

{ set_issubset of two sets }
function SetIsSubset(S, Other: TVmSet): Boolean;
var
  I: Int64;
begin
  if S.Used > Other.Used then
    Exit(False);
  for I := 0 to S.Mask do
    if S.Table[I].Key <> nil then
      if not SetContainsEntry(Other, Ob(S.Table[I].Key),
        S.Table[I].Hash) then
        Exit(False);
  Result := True;
end;

{ the equality of two sets, as set_richcompare does for Py_EQ }
function SetEqBool(A, B: TVmSet): Boolean;
begin
  if A.Used <> B.Used then
    Exit(False);
  if A.HashDone and B.HashDone and (A.HashV <> B.HashV) then
    Exit(False);
  Result := SetIsSubset(A, B);
end;

{ set_intersection of a set and anything }
function SetIntersectionOf(S: TVmObj; Other: TVmObj): TRef;
var
  SO, OO, Big, Small: TVmSet;
  R: TRef;
  RS: TVmSet;
  It, X: TRef;
  I: Int64;
  H: Int64;
begin
  SO := TVmSet(S);
  if Other = S then
    Exit(SetCopyOf(S));
  R := MakeNewSet(SetBaseType(S.Typ), nil);
  RS := TVmSet(Ob(R));
  if Other is TVmSet then
  begin
    OO := TVmSet(Other);
    { iterate the smaller of the two }
    if OO.Used > SO.Used then
    begin
      Big := OO;
      Small := SO;
    end
    else
    begin
      Big := SO;
      Small := OO;
    end;
    for I := 0 to Small.Mask do
      if Small.Table[I].Key <> nil then
        if SetContainsEntry(Big, Ob(Small.Table[I].Key),
          Small.Table[I].Hash) then
          SetAddEntry(RS, Ob(Small.Table[I].Key), Small.Table[I].Hash);
    Exit(R);
  end;
  It := Iter(Other);
  while True do
  begin
    X := IterNext(Ob(It));
    if X = nil then
      Break;
    H := HashOf(Ob(X));
    if SetContainsEntry(SO, Ob(X), H) then
    begin
      SetAddEntry(RS, Ob(X), H);
      if RS.Used >= SO.Used then
        Break;
    end;
  end;
  Result := R;
end;

{ set_difference_update_internal }
procedure SetDiffUpdateInternal(S: TVmSet; Other: TVmObj);
var
  OO: TVmSet;
  Tmp, It, X: TRef;
  I: Int64;
begin
  if Other = S then
  begin
    S.Clear;
    Exit;
  end;
  if Other is TVmSet then
  begin
    OO := TVmSet(Other);
    if (OO.Used shr 3) > S.Used then
    begin
      { the other set is much larger: discard the intersection }
      Tmp := SetIntersectionOf(S, Other);
      try
        OO := TVmSet(Ob(Tmp));
        for I := 0 to OO.Mask do
          if OO.Table[I].Key <> nil then
            SetDiscardEntry(S, Ob(OO.Table[I].Key), OO.Table[I].Hash);
      finally
        Tmp := nil;
      end;
    end
    else
      for I := 0 to OO.Mask do
        if OO.Table[I].Key <> nil then
          SetDiscardEntry(S, Ob(OO.Table[I].Key), OO.Table[I].Hash);
  end
  else
  begin
    It := Iter(Other);
    while True do
    begin
      X := IterNext(Ob(It));
      if X = nil then
        Break;
      S.Discard(Ob(X));
    end;
  end;
  { if more than a quarter of the places are dummies, resize them away }
  if (S.Fill - S.Used) <= S.Mask div 4 then
    Exit;
  if S.Used > 50000 then
    SetTableResize(S, S.Used * 2)
  else
    SetTableResize(S, S.Used * 4);
end;

{ set_copy_and_difference }
function SetCopyAndDifference(S: TVmObj; Other: TVmObj): TRef;
var
  R: TRef;
begin
  R := SetCopyOf(S);
  SetDiffUpdateInternal(TVmSet(Ob(R)), Other);
  Result := R;
end;

{ set_difference of a set and anything }
function SetDifferenceOf(S: TVmObj; Other: TVmObj): TRef;
var
  SO, OO: TVmSet;
  R: TRef;
  RS: TVmSet;
  D: TVmDict;
  I: Int64;
  OtherSize: Int64;
begin
  SO := TVmSet(S);
  if Other is TVmSet then
    OtherSize := TVmSet(Other).Used
  else if Other.Typ = tyDict then
    OtherSize := TVmDict(Other).Count
  else
    Exit(SetCopyAndDifference(S, Other));
  { much more in so than in other: copy so and discard the common keys }
  if (SO.Used shr 2) > OtherSize then
    Exit(SetCopyAndDifference(S, Other));
  R := MakeNewSet(SetBaseType(S.Typ), nil);
  RS := TVmSet(Ob(R));
  if Other.Typ = tyDict then
  begin
    D := TVmDict(Other);
    for I := 0 to SO.Mask do
      if SO.Table[I].Key <> nil then
        if D.GetH(Ob(SO.Table[I].Key), SO.Table[I].Hash) = nil then
          SetAddEntry(RS, Ob(SO.Table[I].Key), SO.Table[I].Hash);
    Exit(R);
  end;
  OO := TVmSet(Other);
  for I := 0 to SO.Mask do
    if SO.Table[I].Key <> nil then
      if not SetContainsEntry(OO, Ob(SO.Table[I].Key),
        SO.Table[I].Hash) then
        SetAddEntry(RS, Ob(SO.Table[I].Key), SO.Table[I].Hash);
  Result := R;
end;

{ set_swap_bodies: switch the contents of two sets }
procedure SetSwapBodies(A, B: TVmSet);
var
  T: array of TSetEntry;
  TF, TU, TM: Int64;
  HV: Int64;
  HD: Boolean;
begin
  T := A.Table;
  A.Table := B.Table;
  B.Table := T;
  TF := A.Fill;
  A.Fill := B.Fill;
  B.Fill := TF;
  TU := A.Used;
  A.Used := B.Used;
  B.Used := TU;
  TM := A.Mask;
  A.Mask := B.Mask;
  B.Mask := TM;
  if A.Typ.IsSub(tyFrozenSet) and B.Typ.IsSub(tyFrozenSet) then
  begin
    HV := A.HashV;
    A.HashV := B.HashV;
    B.HashV := HV;
    HD := A.HashDone;
    A.HashDone := B.HashDone;
    B.HashDone := HD;
  end
  else
  begin
    A.HashDone := False;
    B.HashDone := False;
  end;
  Inc(A.Version);
  Inc(B.Version);
end;

{ set_symmetric_difference_update }
procedure SetSymDiffUpdateInternal(S: TVmSet; Other: TVmObj);
var
  OO: TVmSet;
  OS: TRef;
  D: TVmDict;
  I: Int64;
  Found: Boolean;
begin
  if Other = S then
  begin
    S.Clear;
    Exit;
  end;
  if Other.Typ = tyDict then
  begin
    D := TVmDict(Other);
    for I := 0 to D.EntryCount - 1 do
      if D.Entries[I].Key <> nil then
      begin
        Found := SetDiscardEntry(S, Ob(D.Entries[I].Key),
          D.Entries[I].Hash);
        if not Found then
          SetAddEntry(S, Ob(D.Entries[I].Key), D.Entries[I].Hash);
      end;
    Exit;
  end;
  if Other is TVmSet then
    OS := Other
  else
    OS := MakeNewSet(SetBaseType(S.Typ), Other);
  try
    OO := TVmSet(Ob(OS));
    for I := 0 to OO.Mask do
      if OO.Table[I].Key <> nil then
      begin
        Found := SetDiscardEntry(S, Ob(OO.Table[I].Key),
          OO.Table[I].Hash);
        if not Found then
          SetAddEntry(S, Ob(OO.Table[I].Key), OO.Table[I].Hash);
      end;
  finally
    OS := nil;
  end;
end;

{ set_isdisjoint of a set and anything }
function SetIsDisjointOf(S: TVmObj; Other: TVmObj): Boolean;
var
  SO, OO, Big, Small: TVmSet;
  It, X: TRef;
  I: Int64;
begin
  SO := TVmSet(S);
  if Other = S then
    Exit(SO.Used = 0);
  if (Other.Typ = tySet) or (Other.Typ = tyFrozenSet) then
  begin
    OO := TVmSet(Other);
    if OO.Used > SO.Used then
    begin
      Big := OO;
      Small := SO;
    end
    else
    begin
      Big := SO;
      Small := OO;
    end;
    for I := 0 to Small.Mask do
      if Small.Table[I].Key <> nil then
        if SetContainsEntry(Big, Ob(Small.Table[I].Key),
          Small.Table[I].Hash) then
          Exit(False);
    Exit(True);
  end;
  It := Iter(Other);
  while True do
  begin
    X := IterNext(Ob(It));
    if X = nil then
      Break;
    if SO.Has(Ob(X)) then
      Exit(False);
  end;
  Result := True;
end;

{ ---- the slots of set and frozenset ---- }

function SetRepr(S: TVmObj): TRef;
var
  SO: TVmSet;
  R: string;
  E: TRef;
  Pos: Int64;
  K: TVmObj;
  First: Boolean;
begin
  SO := TVmSet(S);
  if not ReprEnter(S) then
    Exit(NewStr(S.Typ.Name + '(...)'));
  try
    if SO.Used = 0 then
      Exit(NewStr(S.Typ.Name + '()'));
    R := '';
    First := True;
    Pos := 0;
    while SO.Next(Pos, K) do
    begin
      if not First then
        R := R + ', ';
      First := False;
      E := VmCore.Repr(K);
      R := R + SRef(E);
    end;
    if S.Typ = tySet then
      Result := NewStr('{' + R + '}')
    else
      Result := NewStr(S.Typ.Name + '({' + R + '})');
  finally
    ReprLeave(S);
  end;
end;

function SetLen(S: TVmObj): Int64;
begin
  Result := TVmSet(S).Used;
end;

function SetIterNew(S: TVmObj): TRef;
var
  It: TVmSetIter;
  SO: TVmSet;
begin
  SO := TVmSet(S);
  It := TVmSetIter.Create(tySetIter);
  It.Sets := S;
  It.SiUsed := SO.Used;
  It.SiPos := 0;
  It.Len := SO.Used;
  Result := It;
  It.Track;
end;

{ set_contains: an unhashable set is looked up as a frozenset }
function SetContains(S, V: TVmObj): Boolean;
var
  Tmp: TRef;
begin
  try
    Result := TVmSet(S).Has(V);
  except
    on E: EVmError do
    begin
      if not (V is TVmSet) or not ErrIs(E, exTypeError) then
        raise;
      Tmp := MakeNewSet(tyFrozenSet, V);
      Result := TVmSet(S).Has(Ob(Tmp));
    end;
  end;
end;

function SetRich(A, B: TVmObj; Op: Integer): TRef;
var
  VA, VB: TVmSet;
begin
  if not (A is TVmSet) or not (B is TVmSet) then
    Exit(NotImplO);
  VA := TVmSet(A);
  VB := TVmSet(B);
  case Op of
    opEq:
      Result := NewBool(SetEqBool(VA, VB));
    opNe:
      Result := NewBool(not SetEqBool(VA, VB));
    opLe:
      Result := NewBool(SetIsSubset(VA, VB));
    opGe:
      Result := NewBool(SetIsSubset(VB, VA));
    opLt:
      if VA.Used >= VB.Used then
        Result := FalseO
      else
        Result := NewBool(SetIsSubset(VA, VB));
    opGt:
      if VA.Used <= VB.Used then
        Result := FalseO
      else
        Result := NewBool(SetIsSubset(VB, VA));
  else
    Result := NotImplO;
  end;
end;

function SetOr(A, B: TVmObj): TRef;
var
  R: TRef;
begin
  if not (A is TVmSet) or not (B is TVmSet) then
    Exit(NotImplO);
  R := SetCopyOf(A);
  if A <> B then
    SetUpdateInternal(TVmSet(Ob(R)), B);
  Result := R;
end;

function SetAnd(A, B: TVmObj): TRef;
begin
  if not (A is TVmSet) or not (B is TVmSet) then
    Exit(NotImplO);
  Result := SetIntersectionOf(A, B);
end;

function SetSub(A, B: TVmObj): TRef;
begin
  if not (A is TVmSet) or not (B is TVmSet) then
    Exit(NotImplO);
  Result := SetDifferenceOf(A, B);
end;

function SetXor(A, B: TVmObj): TRef;
var
  R: TRef;
begin
  if not (A is TVmSet) or not (B is TVmSet) then
    Exit(NotImplO);
  R := MakeNewSet(SetBaseType(A.Typ), B);
  SetSymDiffUpdateInternal(TVmSet(Ob(R)), A);
  Result := R;
end;

function SetIOr(A, B: TVmObj): TRef;
begin
  if not (A is TVmSet) or not (B is TVmSet) then
    Exit(NotImplO);
  SetUpdateInternal(TVmSet(A), B);
  Result := A;
end;

function SetIAnd(A, B: TVmObj): TRef;
var
  R: TRef;
begin
  if not (A is TVmSet) or not (B is TVmSet) then
    Exit(NotImplO);
  R := SetIntersectionOf(A, B);
  SetSwapBodies(TVmSet(A), TVmSet(Ob(R)));
  Result := A;
end;

function SetISub(A, B: TVmObj): TRef;
begin
  if not (A is TVmSet) or not (B is TVmSet) then
    Exit(NotImplO);
  SetDiffUpdateInternal(TVmSet(A), B);
  Result := A;
end;

function SetIXor(A, B: TVmObj): TRef;
begin
  if not (A is TVmSet) or not (B is TVmSet) then
    Exit(NotImplO);
  SetSymDiffUpdateInternal(TVmSet(A), B);
  Result := A;
end;

{ set_new: the arguments go to set_init, as in CPython }
function SetNew(T: TVmType; const A: TArgs): TRef;
begin
  Result := MakeNewSet(T, nil);
end;

{ set_init }
procedure SetInit(S: TVmObj; const A: TArgs);
var
  SO: TVmSet;
begin
  CheckNoKw('set', A);
  CheckPos(S.Typ.Name, A, 0, 1);
  SO := TVmSet(S);
  if SO.Fill <> 0 then
    SO.Clear;
  SO.HashDone := False;
  if A.N = 0 then
    Exit;
  SetUpdateInternal(SO, A.Arg(0));
end;

{ frozenset_new: frozenset(f) of an exact frozenset is f itself }
function FrozenSetNew(T: TVmType; const A: TArgs): TRef;
var
  It: TVmObj;
begin
  CheckNoKw('frozenset', A);
  CheckPos('frozenset', A, 0, 1);
  if A.N = 0 then
    It := nil
  else
    It := A.Arg(0);
  if T <> tyFrozenSet then
    Exit(MakeNewSet(T, It));
  if (It <> nil) and (It.Typ = tyFrozenSet) then
    Exit(It);
  Result := MakeNewSet(tyFrozenSet, It);
end;

{$PUSH}{$Q-}{$R-}

{ _shuffle_bits of setobject.c }
function ShuffleBits(H: QWord): QWord;
begin
  Result := ((H xor 89869747) xor (H shl 16)) * 3644798167;
end;

{ frozenset_hash }
function FrozenSetHash(S: TVmObj): Int64;
var
  SO: TVmSet;
  H: QWord;
  I: Int64;
begin
  SO := TVmSet(S);
  if SO.HashDone then
    Exit(SO.HashV);
  H := 0;
  for I := 0 to SO.Mask do
    H := H xor ShuffleBits(QWord(SO.Table[I].Hash));
  { remove the effect of an odd number of empty and of dummy places }
  if ((SO.Mask + 1 - SO.Fill) and 1) <> 0 then
    H := H xor ShuffleBits(0);
  if ((SO.Fill - SO.Used) and 1) <> 0 then
    H := H xor ShuffleBits(QWord(-1));
  H := H xor (QWord(SO.Used + 1) * 1927868237);
  H := H xor ((H shr 11) xor (H shr 25));
  H := H * 69069 + 907133923;
  if H = QWord(-1) then
    H := 590923713;
  SO.HashV := Int64(H);
  SO.HashDone := True;
  Result := SO.HashV;
end;

{$POP}

{ ---- the methods of set and frozenset ---- }

function SetAddM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckPos('add', A, 1, 1);
  TVmSet(S).Add(A.Arg(0));
  Result := NoneO;
end;

function SetClearM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoKw('clear', A);
  CheckPos('clear', A, 0, 0);
  TVmSet(S).Clear;
  Result := NoneO;
end;

function SetContainsM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckPos('__contains__', A, 1, 1);
  Result := NewBool(SetContains(S, A.Arg(0)));
end;

function SetCopyM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoKw('copy', A);
  CheckPos('copy', A, 0, 0);
  Result := SetCopyOf(S);
end;

function FrozenSetCopyM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoKw('copy', A);
  CheckPos('copy', A, 0, 0);
  if S.Typ = tyFrozenSet then
    Exit(S);
  Result := SetCopyOf(S);
end;

function SetDiscardM(S: TVmObj; const A: TArgs): TRef;
var
  Tmp: TRef;
begin
  CheckPos('discard', A, 1, 1);
  try
    TVmSet(S).Discard(A.Arg(0));
  except
    on E: EVmError do
    begin
      if not (A.Arg(0) is TVmSet) or not ErrIs(E, exTypeError) then
        raise;
      Tmp := MakeNewSet(tyFrozenSet, A.Arg(0));
      TVmSet(S).Discard(Ob(Tmp));
    end;
  end;
  Result := NoneO;
end;

function SetRemoveM(S: TVmObj; const A: TArgs): TRef;
var
  Tmp: TRef;
  Found: Boolean;
begin
  CheckPos('remove', A, 1, 1);
  try
    Found := TVmSet(S).Discard(A.Arg(0));
  except
    on E: EVmError do
    begin
      if not (A.Arg(0) is TVmSet) or not ErrIs(E, exTypeError) then
        raise;
      Tmp := MakeNewSet(tyFrozenSet, A.Arg(0));
      Found := TVmSet(S).Discard(Ob(Tmp));
    end;
  end;
  if not Found then
    raise KeyErr(A.Arg(0));
  Result := NoneO;
end;

function SetPopM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoKw('pop', A);
  CheckPos('pop', A, 0, 0);
  Result := SetPopOf(TVmSet(S));
end;

function SetUnionM(S: TVmObj; const A: TArgs): TRef;
var
  R: TRef;
  I: Integer;
begin
  CheckNoKw('union', A);
  R := SetCopyOf(S);
  for I := 0 to A.N - 1 do
    if A.Arg(I) <> S then
      SetUpdateInternal(TVmSet(Ob(R)), A.Arg(I));
  Result := R;
end;

function SetUpdateM(S: TVmObj; const A: TArgs): TRef;
var
  I: Integer;
begin
  CheckNoKw('update', A);
  for I := 0 to A.N - 1 do
    SetUpdateInternal(TVmSet(S), A.Arg(I));
  Result := NoneO;
end;

function SetIntersectionM(S: TVmObj; const A: TArgs): TRef;
var
  R: TRef;
  I: Integer;
begin
  CheckNoKw('intersection', A);
  if A.N = 0 then
    Exit(SetCopyOf(S));
  R := SetIntersectionOf(S, A.Arg(0));
  for I := 1 to A.N - 1 do
    R := SetIntersectionOf(Ob(R), A.Arg(I));
  Result := R;
end;

function SetIntersectionUpdateM(S: TVmObj; const A: TArgs): TRef;
var
  R: TRef;
  I: Integer;
begin
  CheckNoKw('intersection_update', A);
  if A.N = 0 then
    R := SetCopyOf(S)
  else
  begin
    R := SetIntersectionOf(S, A.Arg(0));
    for I := 1 to A.N - 1 do
      R := SetIntersectionOf(Ob(R), A.Arg(I));
  end;
  SetSwapBodies(TVmSet(S), TVmSet(Ob(R)));
  Result := NoneO;
end;

function SetDifferenceM(S: TVmObj; const A: TArgs): TRef;
var
  R: TRef;
  I: Integer;
begin
  CheckNoKw('difference', A);
  if A.N = 0 then
    Exit(SetCopyOf(S));
  R := SetDifferenceOf(S, A.Arg(0));
  for I := 1 to A.N - 1 do
    SetDiffUpdateInternal(TVmSet(Ob(R)), A.Arg(I));
  Result := R;
end;

function SetDifferenceUpdateM(S: TVmObj; const A: TArgs): TRef;
var
  I: Integer;
begin
  CheckNoKw('difference_update', A);
  for I := 0 to A.N - 1 do
    SetDiffUpdateInternal(TVmSet(S), A.Arg(I));
  Result := NoneO;
end;

function SetSymDiffM(S: TVmObj; const A: TArgs): TRef;
var
  R: TRef;
begin
  CheckPos('symmetric_difference', A, 1, 1);
  R := MakeNewSet(SetBaseType(S.Typ), A.Arg(0));
  SetSymDiffUpdateInternal(TVmSet(Ob(R)), S);
  Result := R;
end;

function SetSymDiffUpdateM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckPos('symmetric_difference_update', A, 1, 1);
  SetSymDiffUpdateInternal(TVmSet(S), A.Arg(0));
  Result := NoneO;
end;

function SetIsDisjointM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckPos('isdisjoint', A, 1, 1);
  Result := NewBool(SetIsDisjointOf(S, A.Arg(0)));
end;

function SetIsSubsetM(S: TVmObj; const A: TArgs): TRef;
var
  Tmp: TRef;
begin
  CheckPos('issubset', A, 1, 1);
  if A.Arg(0) is TVmSet then
    Exit(NewBool(SetIsSubset(TVmSet(S), TVmSet(A.Arg(0)))));
  Tmp := SetIntersectionOf(S, A.Arg(0));
  Result := NewBool(TVmSet(Ob(Tmp)).Used = TVmSet(S).Used);
end;

function SetIsSupersetM(S: TVmObj; const A: TArgs): TRef;
var
  SO: TVmSet;
  It, X: TRef;
begin
  CheckPos('issuperset', A, 1, 1);
  SO := TVmSet(S);
  if A.Arg(0) is TVmSet then
    Exit(NewBool(SetIsSubset(TVmSet(A.Arg(0)), SO)));
  It := Iter(A.Arg(0));
  while True do
  begin
    X := IterNext(Ob(It));
    if X = nil then
      Break;
    if not SO.Has(Ob(X)) then
      Exit(FalseO);
  end;
  Result := TrueO;
end;

function SetReduceM(S: TVmObj; const A: TArgs): TRef;
var
  Keys, Args, State: TRef;
begin
  CheckNoKw('__reduce__', A);
  CheckPos('__reduce__', A, 0, 0);
  Keys := ListOf(ToRefs(S));
  Args := Tuple1(Ob(Keys));
  State := VmTypes.ObjectGetState(S, False);
  Result := Tuple3(S.Typ, Ob(Args), Ob(State));
end;

function SetSizeofM(S: TVmObj; const A: TArgs): TRef;
var
  SO: TVmSet;
  Res: Int64;
begin
  CheckNoKw('__sizeof__', A);
  CheckPos('__sizeof__', A, 0, 0);
  SO := TVmSet(S);
  { sizeof(PySetObject) of a 64-bit CPython, smalltable included; a
    larger table is malloc'd and counts (mask + 1) setentry of 16 bytes }
  Res := 200;
  if System.Length(SO.Table) > SetMinSize then
    Res := Res + System.Length(SO.Table) * 16;
  Result := NewInt(Res);
end;

{ ---- the set iterator ---- }

procedure TVmSetIter.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Sets);
end;

procedure TVmSetIter.ClearRefs;
begin
  inherited ClearRefs;
  Sets := nil;
end;

function SetIterNext(S: TVmObj): TRef;
var
  It: TVmSetIter;
  SO: TVmSet;
  I: Int64;
begin
  It := TVmSetIter(S);
  if It.Sets = nil then
    Exit(nil);
  SO := TVmSet(Ob(It.Sets));
  if It.SiUsed <> SO.Used then
  begin
    It.SiUsed := -1; { sticky }
    raise RuntimeErr('Set changed size during iteration');
  end;
  I := It.SiPos;
  while (I <= SO.Mask) and (SO.Table[I].Key = nil) do
    Inc(I);
  It.SiPos := I + 1;
  if I > SO.Mask then
  begin
    It.Sets := nil;
    Exit(nil);
  end;
  Dec(It.Len);
  Result := SO.Table[I].Key;
end;

function SetIterLenM(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmSetIter;
  L: Int64;
begin
  CheckNoKw('__length_hint__', A);
  CheckPos('__length_hint__', A, 0, 0);
  It := TVmSetIter(S);
  L := 0;
  if (It.Sets <> nil) and (It.SiUsed = TVmSet(Ob(It.Sets)).Used) then
    L := It.Len;
  Result := NewInt(L);
end;

function SetIterReduceM(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmSetIter;
  TmpRef, X, L, M, F: TRef;
  Refs: TRefs;
  N: Integer;
begin
  CheckNoKw('__reduce__', A);
  CheckPos('__reduce__', A, 0, 0);
  It := TVmSetIter(S);
  { a copy of the iterator, iterated into a list }
  TmpRef := TVmSetIter.Create(It.Typ);
  with TVmSetIter(Ob(TmpRef)) do
  begin
    Sets := It.Sets;
    SiUsed := It.SiUsed;
    SiPos := It.SiPos;
    Len := It.Len;
  end;
  Refs := nil;
  N := 0;
  while True do
  begin
    X := SetIterNext(Ob(TmpRef));
    if X = nil then
      Break;
    if N = Length(Refs) then
      SetLength(Refs, N + N div 2 + 8);
    Refs[N] := X;
    Inc(N);
  end;
  SetLength(Refs, N);
  L := ListOf(Refs);
  M := ImportModule('builtins');
  F := GetAttrS(Ob(M), 'iter');
  Result := Tuple2(Ob(F), Ob(Tuple1(Ob(L))));
end;

{ ==== dict: Objects/dictobject.c (the methods and the views; the table
  is in VmCore) ==== }

procedure TVmDictIter.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Dict);
  VmCore.PyVisit(V, Res);
end;

procedure TVmDictIter.ClearRefs;
begin
  inherited ClearRefs;
  Dict := nil;
  Res := nil;
end;

procedure TVmDictView.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Dict);
end;

procedure TVmDictView.ClearRefs;
begin
  inherited ClearRefs;
  Dict := nil;
end;

{ dictiter_new: an iterator of the kind T over D; Rev makes a reverse
  iterator }
function DictIterNewOf(D: TVmDict; T: TVmType; Rev: Boolean): TRef;
var
  It: TVmDictIter;
begin
  It := TVmDictIter.Create(T);
  It.Dict := D;
  It.DiUsed := D.Count;
  It.Len := D.Count;
  if Rev then
    It.DiPos := D.EntryCount - 1
  else
    It.DiPos := 0;
  if (T = tyDictItemIter) or (T = tyDictRevItemIter) then
    It.Res := Tuple2(NoneO, NoneO);
  Result := It;
  It.Track;
end;

{ dict_iter }
function DictIterNew(S: TVmObj): TRef;
begin
  Result := DictIterNewOf(TVmDict(S), tyDictKeyIter, False);
end;

{ dict_merge: merge O into D. Override is 1 to replace, 0 to keep what is
  there, and 2 to raise KeyError for a key that is there already }
procedure DictMerge(D: TVmDict; O: TVmObj; Override: Integer);
var
  Keys, It, Key, Value: TRef;
begin
  if (O is TVmDict) and (O.Typ.S[sIter] = CodePointer(@DictIterNew)) then
  begin
    { a concrete dict whose iterator is not overridden: the clone and
      the one big resize of dict_merge are in MergeDict }
    D.MergeDict(TVmDict(O), Override);
    Exit;
  end;
  { the generic way: the keys of O, and O[key] }
  Keys := CallMethod(O, 'keys', []);
  It := Iter(Ob(Keys));
  while True do
  begin
    Key := IterNext(Ob(It));
    if Key = nil then
      Break;
    if Override <> 1 then
    begin
      if D.Get(Ob(Key)) <> nil then
      begin
        if Override = 0 then
          Continue;
        raise KeyErr(Ob(Key));
      end;
    end;
    Value := GetItem(O, Ob(Key));
    D.Put(Ob(Key), Ob(Value));
  end;
end;

{ PyDict_MergeFromSeq2: merge the pairs that Seq2 gives }
procedure DictMergeFromSeq2(D: TVmDict; Seq2: TVmObj; Override: Integer);
var
  It, Item: TRef;
  Refs: TRefs;
  I: Integer;
  K, V: TVmObj;
begin
  It := Iter(Seq2);
  I := 0;
  while True do
  begin
    Item := IterNext(Ob(It));
    if Item = nil then
      Break;
    try
      Refs := ToRefs(Ob(Item));
    except
      on E: EVmError do
      begin
        if not ErrIs(E, exTypeError) then
          raise;
        raise TypeErr(Format('cannot convert dictionary update ' +
          'sequence element #%d to a sequence', [I]));
      end;
    end;
    if Length(Refs) <> 2 then
      raise ValueErr(Format('dictionary update sequence element #%d ' +
        'has length %d; 2 is required', [I, Length(Refs)]));
    K := Ob(Refs[0]);
    V := Ob(Refs[1]);
    if Override <> 0 then
      D.Put(K, V)
    else if D.Get(K) = nil then
      D.Put(K, V);
    Inc(I);
  end;
end;

{ dict_update_arg: update D from the one argument O }
procedure DictUpdate(D: TVmDict; O: TVmObj);
var
  F: TRef;
begin
  if O.Typ = tyDict then
  begin
    DictMerge(D, O, 1);
    Exit;
  end;
  F := TryAttrS(O, 'keys');
  if F <> nil then
  begin
    DictMerge(D, O, 1);
    Exit;
  end;
  DictMergeFromSeq2(D, O, 1);
end;

{ for f(**O): a key that is there already is a TypeError with the name
  of the function F, as format_kwargs_error makes it }
procedure DictMergeCall(D: TVmDict; O, F: TVmObj);
begin
  try
    DictMerge(D, O, 2);
  except
    on E: EVmError do
    begin
      if not ErrIs(E, exKeyError) then
        raise;
      if (EVmError(E).Exc.Args <> nil) and
        (TupleOf(EVmError(E).Exc.Args).Count = 1) then
        raise TypeErr(FuncStr(F) + ' got multiple values for keyword ' +
          'argument ''' +
          StrS(TupleOf(EVmError(E).Exc.Args).Item(0)) + '''');
      raise;
    end;
  end;
end;

{ _PyDictView_New }
function DictView(D: TVmObj; T: TVmType): TRef;
var
  V: TVmDictView;
begin
  if not (D is TVmDict) then
    raise TypeErr(Format('%s() requires a dict argument, not ''%s''',
      [T.Name, D.Typ.Name]));
  V := TVmDictView.Create(T);
  V.Dict := D;
  Result := V;
  V.Track;
end;

{ ---- the slots of dict ---- }

function DictRepr(S: TVmObj): TRef;
var
  D: TVmDict;
  R: string;
  Pos: Integer;
  K, V: TVmObj;
  E: TRef;
  First: Boolean;
begin
  D := TVmDict(S);
  if not ReprEnter(S) then
    Exit(NewStr('{...}'));
  try
    if D.Count = 0 then
      Exit(NewStr('{}'));
    R := '{';
    First := True;
    Pos := 0;
    while D.Next(Pos, K, V) do
    begin
      if not First then
        R := R + ', ';
      First := False;
      E := VmCore.Repr(K);
      R := R + SRef(E) + ': ';
      E := VmCore.Repr(V);
      R := R + SRef(E);
    end;
    Result := NewStr(R + '}');
  finally
    ReprLeave(S);
  end;
end;

function DictLen(S: TVmObj): Int64;
begin
  Result := TVmDict(S).Count;
end;

{ dict_subscript }
function DictSubscript(S, Key: TVmObj): TRef;
var
  D: TVmDict;
  V: TVmObj;
  M: TRef;
begin
  D := TVmDict(S);
  V := D.Get(Key);
  if V <> nil then
    Exit(V);
  if S.Typ <> tyDict then
  begin
    { a subclass: look up __missing__ }
    M := LookupSpecial(S, '__missing__');
    if M <> nil then
      Exit(Call1(Ob(M), Key));
  end;
  raise KeyErr(Key);
end;

{ dict_ass_sub: V is nil for a deletion }
procedure DictAssSub(S, K, V: TVmObj);
var
  D: TVmDict;
begin
  D := TVmDict(S);
  if V = nil then
  begin
    if not D.Del(K) then
      raise KeyErr(K);
  end
  else
    D.Put(K, V);
end;

{ dict___contains__ and PyDict_Contains }
function DictContains(S, Key: TVmObj): Boolean;
begin
  Result := TVmDict(S).Get(Key) <> nil;
end;

{ dict_equal: the same keys, and equal values }
function DictEqual(D1, D2: TVmDict): Boolean;
var
  I: Integer;
  K, V1, V2: TVmObj;
begin
  if D1.Count <> D2.Count then
    Exit(False);
  for I := 0 to D1.EntryCount - 1 do
    if D1.Entries[I].Key <> nil then
    begin
      K := Ob(D1.Entries[I].Key);
      V1 := Ob(D1.Entries[I].Value);
      V2 := D2.GetH(K, D1.Entries[I].Hash);
      if V2 = nil then
        Exit(False);
      if not CompareBool(V1, V2, opEq) then
        Exit(False);
    end;
  Result := True;
end;

{ dict_richcompare }
function DictRich(A, B: TVmObj; Op: Integer): TRef;
begin
  if not (A is TVmDict) or not (B is TVmDict) then
    Exit(NotImplO);
  if Op = opEq then
    Exit(NewBool(DictEqual(TVmDict(A), TVmDict(B))));
  if Op = opNe then
    Exit(NewBool(not DictEqual(TVmDict(A), TVmDict(B))));
  Result := NotImplO;
end;

{ dict_new: the arguments go to dict_init, as in CPython }
function DictNew(T: TVmType; const A: TArgs): TRef;
begin
  Result := Alloc(T);
  Ob(Result).Track;
end;

{ dict_init, which is dict_update_common with the name "dict" }
procedure DictInit(S: TVmObj; const A: TArgs);
var
  D: TVmDict;
  I: Integer;
begin
  D := TVmDict(S);
  if A.N > 1 then
    raise TypeErr(Format('dict expected at most 1 argument, got %d',
      [A.N]));
  if A.N = 1 then
    DictUpdate(D, A.Arg(0));
  for I := 0 to A.NKw - 1 do
  begin
    if not IsStr(A.Kw.Item(I)) then
      raise TypeErr('keywords must be strings');
    D.Put(A.Kw.Item(I), A.Arg(A.N + I));
  end;
end;

{ PyDict_Copy: an empty dict copies to a new empty dict; a dict whose
  type does not override __iter__ and whose entries are at least two
  thirds used clones its table, dummies included; otherwise the active
  entries are merged into a fresh dict, which compacts the dummies }
function DictCopyPort(D: TVmDict): TRef;
var
  R: TVmDict;
  Pos: Integer;
  K, V: TVmObj;
begin
  if D.Count = 0 then
    Exit(NewDict);
  if (D.Typ.S[sIter] = CodePointer(@DictIterNew)) and
    (D.Count >= (D.EntryCount * 2) div 3) then
  begin
    Result := NewDict;
    DictOf(Result).Assign(D);
    Exit;
  end;
  R := DictOf(NewDict);
  Pos := 0;
  while D.Next(Pos, K, V) do
    R.Put(K, V);
  Result := R;
end;

{ dict_or }
function DictOr(A, B: TVmObj): TRef;
var
  R: TRef;
begin
  if not (A is TVmDict) or not (B is TVmDict) then
    Exit(NotImplO);
  R := DictCopyPort(TVmDict(A));
  DictUpdate(TVmDict(Ob(R)), B);
  Result := R;
end;

{ dict_ior }
function DictIOR(A, B: TVmObj): TRef;
begin
  DictUpdate(TVmDict(A), B);
  Result := A;
end;

{ ---- the methods of dict ---- }

function DictContainsM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckPos('__contains__', A, 1, 1);
  Result := NewBool(DictContains(S, A.Arg(0)));
end;

function DictGetItemM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckPos('__getitem__', A, 1, 1);
  Result := DictSubscript(S, A.Arg(0));
end;

function DictGetM(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmDict;
  P: TObjs;
  V: TVmObj;
begin
  if A.NKw > 0 then
    CheckNoKw('dict.get', A);
  P := ParseKw('get', A, ['key', 'default'], 1, 2);
  D := TVmDict(S);
  V := D.Get(P[0]);
  if V <> nil then
    Exit(V);
  if P[1] = nil then
    Exit(NoneO);
  Result := P[1];
end;

function DictSetDefaultM(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmDict;
  P: TObjs;
  V, Def: TVmObj;
begin
  if A.NKw > 0 then
    CheckNoKw('dict.setdefault', A);
  P := ParseKw('setdefault', A, ['key', 'default'], 1, 2);
  D := TVmDict(S);
  if P[1] = nil then
    Def := NoneO
  else
    Def := P[1];
  V := D.Get(P[0]);
  if V <> nil then
    Exit(V);
  D.Put(P[0], Def);
  Result := Def;
end;

{ _PyDict_Pop }
function DictPopM(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmDict;
  P: TObjs;
  V: TRef;
  VO: TVmObj;
begin
  if A.NKw > 0 then
    CheckNoKw('dict.pop', A);
  P := ParseKw('pop', A, ['key', 'default'], 1, 2);
  D := TVmDict(S);
  V := nil;
  if D.Count <> 0 then
  begin
    VO := D.Get(P[0]);
    if VO <> nil then
      V := VO;
  end;
  if V = nil then
  begin
    if P[1] <> nil then
      Exit(P[1]);
    raise KeyErr(P[0]);
  end;
  D.Del(P[0]);
  Result := V;
end;

{ dict_popitem: the last pair that is still there }
function DictPopItemM(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmDict;
  I: Integer;
  K, V: TRef;
begin
  CheckNoKw('popitem', A);
  CheckPos('popitem', A, 0, 0);
  D := TVmDict(S);
  if D.Count = 0 then
    raise ErrOf(exKeyError, 'popitem(): dictionary is empty');
  I := D.EntryCount - 1;
  while (I >= 0) and (D.Entries[I].Key = nil) do
    Dec(I);
  K := D.Entries[I].Key;
  V := D.Entries[I].Value;
  D.DeleteAt(I);
  Result := Tuple2(Ob(K), Ob(V));
end;

function DictKeysM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoKw('keys', A);
  CheckPos('keys', A, 0, 0);
  Result := DictView(S, tyDictKeys);
end;

function DictItemsM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoKw('items', A);
  CheckPos('items', A, 0, 0);
  Result := DictView(S, tyDictItems);
end;

function DictValuesM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoKw('values', A);
  CheckPos('values', A, 0, 0);
  Result := DictView(S, tyDictValues);
end;

{ dict_update, which is dict_update_common with the name "update" }
function DictUpdateM(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmDict;
  I: Integer;
begin
  D := TVmDict(S);
  if A.N > 1 then
    raise TypeErr(Format('update expected at most 1 argument, got %d',
      [A.N]));
  if A.N = 1 then
    DictUpdate(D, A.Arg(0));
  for I := 0 to A.NKw - 1 do
  begin
    if not IsStr(A.Kw.Item(I)) then
      raise TypeErr('keywords must be strings');
    D.Put(A.Kw.Item(I), A.Arg(A.N + I));
  end;
  Result := NoneO;
end;

{ _PyDict_FromKeys; S is the class, for fromkeys is a classmethod }
function DictFromKeysM(S: TVmObj; const A: TArgs): TRef;
var
  P: TObjs;
  D, It, Key: TRef;
  DD: TVmDict;
  Value: TVmObj;
  I: Integer;
begin
  if A.NKw > 0 then
    CheckNoKw('dict.fromkeys', A);
  P := ParseKw('fromkeys', A, ['iterable', 'value'], 1, 2);
  if P[1] = nil then
    Value := NoneO
  else
    Value := P[1];
  D := Call0(S);
  DD := DictOf(D);
  if (Ob(D).Typ = tyDict) and (DD.Count = 0) then
  begin
    { the fast paths for an exact dict and an exact set }
    if P[0].Typ = tyDict then
    begin
      with TVmDict(P[0]) do
        for I := 0 to EntryCount - 1 do
          if Entries[I].Key <> nil then
            DD.Put(Ob(Entries[I].Key), Value);
      Exit(D);
    end;
    if (P[0].Typ = tySet) or (P[0].Typ = tyFrozenSet) then
    begin
      with TVmSet(P[0]) do
        for I := 0 to Mask do
          if Table[I].Key <> nil then
            DD.Put(Ob(Table[I].Key), Value);
      Exit(D);
    end;
  end;
  It := Iter(P[0]);
  while True do
  begin
    Key := IterNext(Ob(It));
    if Key = nil then
      Break;
    if Ob(D).Typ = tyDict then
      DD.Put(Ob(Key), Value)
    else
      SetItem(Ob(D), Ob(Key), Value);
  end;
  Result := D;
end;

function DictClearM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoKw('clear', A);
  CheckPos('clear', A, 0, 0);
  TVmDict(S).Clear;
  Result := NoneO;
end;

function DictCopyM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoKw('copy', A);
  CheckPos('copy', A, 0, 0);
  Result := DictCopyPort(TVmDict(S));
end;

function DictReversedM(S: TVmObj; const A: TArgs): TRef;
begin
  CheckNoKw('__reversed__', A);
  CheckPos('__reversed__', A, 0, 0);
  Result := DictIterNewOf(TVmDict(S), tyDictRevKeyIter, True);
end;

{ _PyDict_SizeOf, after the model of a 64-bit CPython: the object, and
  the keys with their indices and their entries. The size of the keys is
  computed from the number of items; CPython keeps the high-water mark
  of the insertions, which this table does not record }
function DictSizeofM(S: TVmObj; const A: TArgs): TRef;
var
  D: TVmDict;
  Res, Size, Usable, Log2IB: Int64;
begin
  CheckNoKw('__sizeof__', A);
  CheckPos('__sizeof__', A, 0, 0);
  D := TVmDict(S);
  Res := 48; { sizeof(PyDictObject) }
  if D.TableSize < 8 then
    Exit(NewInt(Res)); { the empty keys are shared }
  { _PyDict_SizeOf counts the keys when dk_refcnt is 1, which holds
    for every dict of this machine; _PyDict_KeysSize is sizeof
    (PyDictKeysObject), plus the indices, plus USABLE_FRACTION of
    entries. The table does not shrink on deletion: the dummy
    entries consume it, as DK_SIZE(keys) does }
  Size := D.TableSize;
  Usable := Size * 2 div 3;
  { dk_log2_index_bytes: 1 byte indices up to 0xff, then 2, 4, 8 }
  if Size <= $FF then
    Log2IB := 0
  else if Size <= $FFFF then
    Log2IB := 1
  else if Size <= $FFFFFFFF then
    Log2IB := 2
  else
    Log2IB := 3;
  Res := Res + 32 + (Size shl Log2IB);
  { unicode entries are 16 bytes, general entries 24 }
  if D.General then
    Res := Res + Usable * 24
  else
    Res := Res + Usable * 16;
  Result := NewInt(Res);
end;

{ ---- the dict iterators ---- }

{ the scan of dictiter_iternextkey and its siblings: the next entry that
  is still there, or -1 }
function DictIterScan(It: TVmDictIter; D: TVmDict): Integer;
var
  I: Integer;
begin
  if It.DiUsed <> D.Count then
  begin
    It.DiUsed := -1; { sticky }
    raise RuntimeErr('dictionary changed size during iteration');
  end;
  I := It.DiPos;
  while (I < D.EntryCount) and (D.Entries[I].Key = nil) do
    Inc(I);
  if I >= D.EntryCount then
  begin
    It.Dict := nil;
    Exit(-1);
  end;
  { we found an element, but did not expect it }
  if It.Len = 0 then
  begin
    It.Dict := nil;
    raise RuntimeErr('dictionary keys changed during iteration');
  end;
  It.DiPos := I + 1;
  Dec(It.Len);
  Result := I;
end;

function DictKeyIterNext(S: TVmObj): TRef;
var
  It: TVmDictIter;
  D: TVmDict;
  I: Integer;
begin
  It := TVmDictIter(S);
  if It.Dict = nil then
    Exit(nil);
  D := TVmDict(Ob(It.Dict));
  I := DictIterScan(It, D);
  if I < 0 then
    Exit(nil);
  Result := D.Entries[I].Key;
end;

function DictValueIterNext(S: TVmObj): TRef;
var
  It: TVmDictIter;
  D: TVmDict;
  I: Integer;
begin
  It := TVmDictIter(S);
  if It.Dict = nil then
    Exit(nil);
  D := TVmDict(Ob(It.Dict));
  I := DictIterScan(It, D);
  if I < 0 then
    Exit(nil);
  Result := D.Entries[I].Value;
end;

function DictItemIterNext(S: TVmObj): TRef;
var
  It: TVmDictIter;
  D: TVmDict;
  I: Integer;
  R: TVmTuple;
begin
  It := TVmDictIter(S);
  if It.Dict = nil then
    Exit(nil);
  D := TVmDict(Ob(It.Dict));
  I := DictIterScan(It, D);
  if I < 0 then
    Exit(nil);
  { give the same tuple again while only the iterator holds it }
  R := TVmTuple(Ob(It.Res));
  if R.RefCount = 1 then
  begin
    R.A[0] := D.Entries[I].Key;
    R.A[1] := D.Entries[I].Value;
    R.Track;
    Result := It.Res;
  end
  else
    Result := Tuple2(Ob(D.Entries[I].Key), Ob(D.Entries[I].Value));
end;

{ dictreviter_iternext }
function DictRevIterNext(S: TVmObj): TRef;
var
  It: TVmDictIter;
  D: TVmDict;
  I: Integer;
  R: TVmTuple;
begin
  It := TVmDictIter(S);
  if It.Dict = nil then
    Exit(nil);
  D := TVmDict(Ob(It.Dict));
  if It.DiUsed <> D.Count then
  begin
    It.DiUsed := -1; { sticky }
    raise RuntimeErr('dictionary changed size during iteration');
  end;
  I := It.DiPos;
  while (I >= 0) and (D.Entries[I].Key = nil) do
    Dec(I);
  if I < 0 then
  begin
    It.Dict := nil;
    Exit(nil);
  end;
  It.DiPos := I - 1;
  Dec(It.Len);
  if It.Typ = tyDictRevKeyIter then
    Exit(D.Entries[I].Key);
  if It.Typ = tyDictRevValueIter then
    Exit(D.Entries[I].Value);
  R := TVmTuple(Ob(It.Res));
  if R.RefCount = 1 then
  begin
    R.A[0] := D.Entries[I].Key;
    R.A[1] := D.Entries[I].Value;
    R.Track;
    Result := It.Res;
  end
  else
    Result := Tuple2(Ob(D.Entries[I].Key), Ob(D.Entries[I].Value));
end;

{ dictiter_len }
function DictIterLenM(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmDictIter;
  L: Int64;
begin
  CheckNoKw('__length_hint__', A);
  CheckPos('__length_hint__', A, 0, 0);
  It := TVmDictIter(S);
  L := 0;
  if (It.Dict <> nil) and (It.DiUsed = TVmDict(Ob(It.Dict)).Count) then
    L := It.Len;
  Result := NewInt(L);
end;

{ dictiter_reduce: a copy of the iterator, iterated into a list }
function DictIterReduceM(S: TVmObj; const A: TArgs): TRef;
var
  It: TVmDictIter;
  TmpRef, X, L, M, F: TRef;
  Refs: TRefs;
  N: Integer;
begin
  CheckNoKw('__reduce__', A);
  CheckPos('__reduce__', A, 0, 0);
  It := TVmDictIter(S);
  TmpRef := TVmDictIter.Create(It.Typ);
  with TVmDictIter(Ob(TmpRef)) do
  begin
    Dict := It.Dict;
    DiUsed := It.DiUsed;
    DiPos := It.DiPos;
    Len := It.Len;
    Res := It.Res;
  end;
  Refs := nil;
  N := 0;
  while True do
  begin
    X := IterNext(Ob(TmpRef));
    if X = nil then
      Break;
    if N = Length(Refs) then
      SetLength(Refs, N + N div 2 + 8);
    Refs[N] := X;
    Inc(N);
  end;
  SetLength(Refs, N);
  L := ListOf(Refs);
  M := ImportModule('builtins');
  F := GetAttrS(Ob(M), 'iter');
  Result := Tuple2(Ob(F), Ob(Tuple1(Ob(L))));
end;

{ ---- the views ---- }

{ dictview_len }
function DictViewLen(S: TVmObj): Int64;
var
  DV: TVmDictView;
begin
  DV := TVmDictView(S);
  if DV.Dict = nil then
    Exit(0);
  Result := TVmDict(Ob(DV.Dict)).Count;
end;

{ dictview_repr }
function DictViewRepr(S: TVmObj): TRef;
var
  Seq, R: TRef;
begin
  if not ReprEnter(S) then
    Exit(NewStr('...'));
  try
    Seq := ListOf(ToRefs(S));
    R := VmCore.Repr(Ob(Seq));
    Result := NewStr(S.Typ.Name + '(' + SRef(R) + ')');
  finally
    ReprLeave(S);
  end;
end;

{ all_contained_in: every item of Self is in Other }
function AllContainedIn(Self, Other: TVmObj): Boolean;
var
  It, X: TRef;
begin
  It := Iter(Self);
  while True do
  begin
    X := IterNext(Ob(It));
    if X = nil then
      Break;
    if not Contains(Other, Ob(X)) then
      Exit(False);
  end;
  Result := True;
end;

{ dictview_richcompare, for the keys and the items views }
function DictViewRich(A, B: TVmObj; Op: Integer): TRef;
var
  LenA, LenB: Int64;
  Ok: Boolean;
begin
  { PyAnySet_Check and PyDictViewSet_Check accept subclasses; the type
    test must not be exact }
  if not (B is TVmSet) and not B.Typ.IsSub(tyDictKeys) and
    not B.Typ.IsSub(tyDictItems) then
    Exit(NotImplO);
  LenA := LenOf(A);
  LenB := LenOf(B);
  Ok := False;
  case Op of
    opEq:
      if LenA = LenB then
        Ok := AllContainedIn(A, B);
    opNe:
      begin
        if LenA = LenB then
          Ok := AllContainedIn(A, B);
        Ok := not Ok;
      end;
    opLt:
      if LenA < LenB then
        Ok := AllContainedIn(A, B);
    opLe:
      if LenA <= LenB then
        Ok := AllContainedIn(A, B);
    opGt:
      if LenA > LenB then
        Ok := AllContainedIn(B, A);
    opGe:
      if LenA >= LenB then
        Ok := AllContainedIn(B, A);
  end;
  Result := NewBool(Ok);
end;

{ dictkeys_contains }
function DictKeysContains(S, V: TVmObj): Boolean;
var
  DV: TVmDictView;
begin
  DV := TVmDictView(S);
  if DV.Dict = nil then
    Exit(False);
  Result := TVmDict(Ob(DV.Dict)).Get(V) <> nil;
end;

{ dictitems_contains }
function DictItemsContains(S, V: TVmObj): Boolean;
var
  DV: TVmDictView;
  T: TVmTuple;
  Found: TVmObj;
begin
  DV := TVmDictView(S);
  if DV.Dict = nil then
    Exit(False);
  if not IsTuple(V) then
    Exit(False);
  T := TVmTuple(V);
  if T.Count <> 2 then
    Exit(False);
  Found := TVmDict(Ob(DV.Dict)).Get(T.Item(0));
  if Found = nil then
    Exit(False);
  Result := CompareBool(Found, T.Item(1), opEq);
end;

{ dictviews_to_set: a set of the items of the view }
function DictViewToSet(S: TVmObj): TRef;
var
  DV: TVmDictView;
begin
  DV := TVmDictView(S);
  if (S.Typ = tyDictKeys) and (Ob(DV.Dict).Typ = tyDict) then
    { PySet_New has a fast path for the dict itself }
    Result := SetOf(Ob(DV.Dict), False)
  else
    Result := SetOf(S, False);
end;

{ dictviews_sub }
function DictViewsSub(A, B: TVmObj): TRef;
var
  R: TRef;
begin
  R := DictViewToSet(A);
  SetDiffUpdateInternal(TVmSet(Ob(R)), B);
  Result := R;
end;

{ _PyDictView_Intersect }
function DictViewIntersect(A, B: TVmObj): TRef;
var
  Self, Other, Tmp: TVmObj;
  LenSelf, LenOther: Int64;
  R: TRef;
  RS: TVmSet;
  It, X: TRef;
  Found: Boolean;
begin
  { the interpreter swaps the parameters when the view is on the right }
  Self := A;
  Other := B;
  if (Self.Typ <> tyDictKeys) and (Self.Typ <> tyDictItems) then
  begin
    Self := B;
    Other := A;
  end;
  LenSelf := LenOf(Self);
  { an exact set that is not smaller: reuse its intersection }
  if (Other.Typ = tySet) and (LenSelf <= LenOf(Other)) then
    Exit(CallMethod(Other, 'intersection', [Self]));
  { a view that is bigger: swap them }
  if (Other.Typ = tyDictKeys) or (Other.Typ = tyDictItems) then
  begin
    LenOther := LenOf(Other);
    if LenOther > LenSelf then
    begin
      Tmp := Self;
      Self := Other;
      Other := Tmp;
    end;
  end;
  R := NewSet(False);
  RS := TVmSet(Ob(R));
  It := Iter(Other);
  while True do
  begin
    X := IterNext(Ob(It));
    if X = nil then
      Break;
    if Self.Typ = tyDictKeys then
      Found := DictKeysContains(Self, Ob(X))
    else
      Found := DictItemsContains(Self, Ob(X));
    if Found then
      RS.Add(Ob(X));
  end;
  Result := R;
end;

{ dictviews_or }
function DictViewsOr(A, B: TVmObj): TRef;
var
  R: TRef;
begin
  R := DictViewToSet(A);
  SetUpdateInternal(TVmSet(Ob(R)), B);
  Result := R;
end;

{ dictitems_xor }
function DictItemsXor(A, B: TVmObj): TRef;
var
  D1, D2, Temp: TVmDict;
  TempRef, R, Pair, Remaining: TRef;
  RS: TVmSet;
  Pos: Integer;
  K, V1, V2: TVmObj;
  ToDelete: Boolean;
begin
  D1 := TVmDict(Ob(TVmDictView(A).Dict));
  D2 := TVmDict(Ob(TVmDictView(B).Dict));
  TempRef := D1.CopyDict;
  Temp := TVmDict(Ob(TempRef));
  R := NewSet(False);
  RS := TVmSet(Ob(R));
  Pos := 0;
  while D2.Next(Pos, K, V2) do
  begin
    V1 := Temp.Get(K);
    if V1 = nil then
      ToDelete := False
    else
      ToDelete := CompareBool(V1, V2, opEq);
    if ToDelete then
      Temp.Del(K)
    else
    begin
      Pair := Tuple2(K, V2);
      RS.Add(Ob(Pair));
    end;
  end;
  Remaining := CallMethod(Ob(TempRef), 'items', []);
  SetUpdateInternal(RS, Ob(Remaining));
  Result := R;
end;

{ dictviews_xor }
function DictViewsXor(A, B: TVmObj): TRef;
var
  R: TRef;
begin
  if (A.Typ = tyDictItems) and (B.Typ = tyDictItems) then
    Exit(DictItemsXor(A, B));
  R := DictViewToSet(A);
  SetSymDiffUpdateInternal(TVmSet(Ob(R)), B);
  Result := R;
end;

{ dictviews_isdisjoint }
function DictViewsIsDisjointM(S: TVmObj; const A: TArgs): TRef;
var
  Self, Other, Tmp: TVmObj;
  It, X: TRef;
  LenSelf, LenOther: Int64;
begin
  CheckPos('isdisjoint', A, 1, 1);
  Self := S;
  Other := A.Arg(0);
  if Self = Other then
    Exit(NewBool(LenOf(Self) = 0));
  { iterate the shorter, when the other is a set or a view }
  if (Other is TVmSet) or (Other.Typ = tyDictKeys) or
    (Other.Typ = tyDictItems) then
  begin
    LenSelf := LenOf(Self);
    LenOther := LenOf(Other);
    if LenOther > LenSelf then
    begin
      Tmp := Self;
      Self := Other;
      Other := Tmp;
    end;
  end;
  It := Iter(Other);
  while True do
  begin
    X := IterNext(Ob(It));
    if X = nil then
      Break;
    if Contains(Self, Ob(X)) then
      Exit(FalseO);
  end;
  Result := TrueO;
end;

{ dictview_mapping: the dict of the view, as a mappingproxy }
function DictViewMapping(S: TVmObj): TRef;
begin
  Result := VmTypes.NewMappingProxy(Ob(TVmDictView(S).Dict));
end;

{ the iterators of the views }
function DictKeysViewIter(S: TVmObj): TRef;
var
  DV: TVmDictView;
begin
  DV := TVmDictView(S);
  if DV.Dict = nil then
    Exit(NoneO);
  Result := DictIterNewOf(TVmDict(Ob(DV.Dict)), tyDictKeyIter, False);
end;

function DictItemsViewIter(S: TVmObj): TRef;
var
  DV: TVmDictView;
begin
  DV := TVmDictView(S);
  if DV.Dict = nil then
    Exit(NoneO);
  Result := DictIterNewOf(TVmDict(Ob(DV.Dict)), tyDictItemIter, False);
end;

function DictValuesViewIter(S: TVmObj): TRef;
var
  DV: TVmDictView;
begin
  DV := TVmDictView(S);
  if DV.Dict = nil then
    Exit(NoneO);
  Result := DictIterNewOf(TVmDict(Ob(DV.Dict)), tyDictValueIter, False);
end;

{ the __reversed__ methods of the views }
function DictKeysReversedM(S: TVmObj; const A: TArgs): TRef;
var
  DV: TVmDictView;
begin
  CheckNoKw('__reversed__', A);
  CheckPos('__reversed__', A, 0, 0);
  DV := TVmDictView(S);
  if DV.Dict = nil then
    Exit(NoneO);
  Result := DictIterNewOf(TVmDict(Ob(DV.Dict)), tyDictRevKeyIter, True);
end;

function DictItemsReversedM(S: TVmObj; const A: TArgs): TRef;
var
  DV: TVmDictView;
begin
  CheckNoKw('__reversed__', A);
  CheckPos('__reversed__', A, 0, 0);
  DV := TVmDictView(S);
  if DV.Dict = nil then
    Exit(NoneO);
  Result := DictIterNewOf(TVmDict(Ob(DV.Dict)), tyDictRevItemIter, True);
end;

function DictValuesReversedM(S: TVmObj; const A: TArgs): TRef;
var
  DV: TVmDictView;
begin
  CheckNoKw('__reversed__', A);
  CheckPos('__reversed__', A, 0, 0);
  DV := TVmDictView(S);
  if DV.Dict = nil then
    Exit(NoneO);
  Result := DictIterNewOf(TVmDict(Ob(DV.Dict)), tyDictRevValueIter, True);
end;

{ ==== enumerate and reversed: Objects/enumobject.c ==== }

procedure TVmEnum.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Sit);
  VmCore.PyVisit(V, Res);
  VmCore.PyVisit(V, LongIndex);
end;

procedure TVmEnum.ClearRefs;
begin
  inherited ClearRefs;
  Sit := nil;
  Res := nil;
  LongIndex := nil;
end;

procedure TVmReversed.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Seq);
end;

procedure TVmReversed.ClearRefs;
begin
  inherited ClearRefs;
  Seq := nil;
end;

{ enum_new_impl }
function EnumNewOf(T: TVmType; Iterable, Start: TVmObj): TRef;
var
  E: TVmEnum;
  S: TRef;
  Idx: Int64;
begin
  E := TVmEnum.Create(T);
  Result := E;
  if Start <> nil then
  begin
    S := Index(Start);
    try
      Idx := IndexInt(Ob(S));
      E.LongIndex := nil;
    except
      on Er: EVmError do
      begin
        if not ErrIs(Er, exOverflowError) then
          raise;
        { an index that does not fit: count it with Python ints }
        Idx := High(Int64);
        E.LongIndex := S;
      end;
    end;
    E.Index := Idx;
  end
  else
  begin
    E.Index := 0;
    E.LongIndex := nil;
  end;
  E.Sit := Iter(Iterable);
  E.Res := Tuple2(NoneO, NoneO);
  E.Track;
end;

{ enumerate_vectorcall: iterable and start, by position or by name }
function EnumNew(T: TVmType; const A: TArgs): TRef;
var
  Iter, Start: TVmObj;
  Kw0, Kw1: string;
begin
  Iter := nil;
  Start := nil;
  if A.Total = 2 then
  begin
    if A.NKw = 1 then
    begin
      if SOf(A.Kw.Item(0)) <> 'start' then
        raise TypeErr(Format('''%s'' is an invalid keyword argument for ' +
          'enumerate()', [SOf(A.Kw.Item(0))]));
      Iter := A.Arg(0);
      Start := A.Arg(1);
    end
    else if A.NKw = 2 then
    begin
      Kw0 := SOf(A.Kw.Item(0));
      Kw1 := SOf(A.Kw.Item(1));
      if Kw0 = 'start' then
      begin
        if Kw1 <> 'iterable' then
          raise TypeErr(Format('''%s'' is an invalid keyword argument for ' +
            'enumerate()', [Kw1]));
        Iter := A.Arg(1);
        Start := A.Arg(0);
      end
      else
      begin
        if Kw0 <> 'iterable' then
          raise TypeErr(Format('''%s'' is an invalid keyword argument for ' +
            'enumerate()', [Kw0]));
        if Kw1 <> 'start' then
          raise TypeErr(Format('''%s'' is an invalid keyword argument for ' +
            'enumerate()', [Kw1]));
        Iter := A.Arg(0);
        Start := A.Arg(1);
      end;
    end
    else
    begin
      Iter := A.Arg(0);
      Start := A.Arg(1);
    end;
  end
  else if A.Total = 1 then
  begin
    if A.NKw = 1 then
      if SOf(A.Kw.Item(0)) <> 'iterable' then
        raise TypeErr(Format('''%s'' is an invalid keyword argument for ' +
          'enumerate()', [SOf(A.Kw.Item(0))]));
    Iter := A.Arg(0);
  end
  else if A.Total = 0 then
    raise TypeErr('enumerate() missing required argument ''iterable''')
  else
    raise TypeErr(Format('enumerate() takes at most 2 arguments (%d given)',
      [A.Total]));
  Result := EnumNewOf(T, Iter, Start);
end;

{ enum_next_long: the count does not fit in an Int64 }
function EnumNextLong(E: TVmEnum; Item: TRef): TRef;
var
  NextIndex, Stepped: TRef;
  R: TVmTuple;
begin
  if E.LongIndex = nil then
    E.LongIndex := Ob(NewInt(High(Int64)));
  NextIndex := E.LongIndex;
  Stepped := Binary(Ob(NextIndex), Ob(NewInt(1)), nbAdd);
  E.LongIndex := Stepped;
  R := TVmTuple(Ob(E.Res));
  if R.RefCount = 1 then
  begin
    R.A[0] := Ob(NextIndex);
    R.A[1] := Ob(Item);
    R.Track;
    Result := E.Res;
  end
  else
    Result := Tuple2(Ob(NextIndex), Ob(Item));
end;

{ enum_next }
function EnumNext(S: TVmObj): TRef;
var
  E: TVmEnum;
  Item, Idx: TRef;
  R: TVmTuple;
begin
  E := TVmEnum(S);
  if E.Sit = nil then
    Exit(nil);
  Item := IterNext(Ob(E.Sit));
  if Item = nil then
    Exit(nil);
  if E.Index = High(Int64) then
    Exit(EnumNextLong(E, Item));
  Idx := NewInt(E.Index);
  Inc(E.Index);
  R := TVmTuple(Ob(E.Res));
  if R.RefCount = 1 then
  begin
    R.A[0] := Ob(Idx);
    R.A[1] := Ob(Item);
    R.Track;
    Result := E.Res;
  end
  else
    Result := Tuple2(Ob(Idx), Ob(Item));
end;

{ enum_reduce }
function EnumReduceM(S: TVmObj; const A: TArgs): TRef;
var
  E: TVmEnum;
begin
  CheckNoKw('__reduce__', A);
  CheckPos('__reduce__', A, 0, 0);
  E := TVmEnum(S);
  if E.LongIndex <> nil then
    Result := Tuple2(S.Typ, Ob(Tuple2(Ob(E.Sit), Ob(E.LongIndex))))
  else
    Result := Tuple2(S.Typ,
      Ob(Tuple2(Ob(E.Sit), Ob(NewInt(E.Index)))));
end;

{ reversed_new_impl }
function ReversedNew(T: TVmType; const A: TArgs): TRef;
var
  Seq: TVmObj;
  M: TRef;
  N: Int64;
  R: TVmReversed;
begin
  CheckNoKw('reversed', A);
  CheckPos('reversed', A, 1, 1);
  Seq := A.Arg(0);
  M := LookupSpecial(Seq, '__reversed__');
  if M <> nil then
  begin
    if Ob(M) = NoneO then
      raise TypeErr('''' + Copy(Seq.Typ.Name, 1, 200) +
        ''' object is not reversible');
    Exit(Call0(Ob(M)));
  end;
  if Seq.Typ.S[sqItem] = nil then
    raise TypeErr('''' + Copy(Seq.Typ.Name, 1, 200) +
      ''' object is not reversible');
  N := LenOf(Seq);
  R := TVmReversed.Create(T);
  R.Index := N - 1;
  R.Seq := Seq;
  Result := R;
  R.Track;
end;

{ reversed_next }
function ReversedNext(S: TVmObj): TRef;
var
  R: TVmReversed;
  Item: TRef;
begin
  R := TVmReversed(S);
  if (R.Index >= 0) and (R.Seq <> nil) then
  begin
    try
      Item := SeqItem(Ob(R.Seq), R.Index);
      Dec(R.Index);
      Exit(Item);
    except
      on E: EVmError do
        if not ErrIs(E, exIndexError) and not ErrIs(E, exStopIteration) then
          raise;
    end;
  end;
  R.Index := -1;
  R.Seq := nil;
  Result := nil;
end;

{ reversed_len }
function ReversedLenM(S: TVmObj; const A: TArgs): TRef;
var
  R: TVmReversed;
  SeqSize, Pos: Int64;
begin
  CheckNoKw('__length_hint__', A);
  CheckPos('__length_hint__', A, 0, 0);
  R := TVmReversed(S);
  if R.Seq = nil then
    Exit(NewInt(0));
  SeqSize := LenOf(Ob(R.Seq));
  Pos := R.Index + 1;
  if SeqSize < Pos then
    Exit(NewInt(0));
  Result := NewInt(Pos);
end;

{ reversed_reduce }
function ReversedReduceM(S: TVmObj; const A: TArgs): TRef;
var
  R: TVmReversed;
begin
  CheckNoKw('__reduce__', A);
  CheckPos('__reduce__', A, 0, 0);
  R := TVmReversed(S);
  if R.Seq <> nil then
    { reversed_reduce: (reversed, (seq,), index) }
    Result := Tuple3(S.Typ, Ob(Tuple1(Ob(R.Seq))),
      Ob(NewInt(R.Index)))
  else
    { Py_BuildValue("O(())", type): (reversed, ((),)) }
    Result := Tuple2(S.Typ, Ob(Tuple1(Ob(EmptyTuple))));
end;

{ reversed_setstate }
function ReversedSetStateM(S: TVmObj; const A: TArgs): TRef;
var
  R: TVmReversed;
  Idx, N: Int64;
begin
  CheckPos('__setstate__', A, 1, 1);
  R := TVmReversed(S);
  Idx := IndexInt(A.Arg(0));
  if R.Seq <> nil then
  begin
    N := LenOf(Ob(R.Seq));
    if Idx < -1 then
      Idx := -1
    else if Idx > N - 1 then
      Idx := N - 1;
    R.Index := Idx;
  end;
  Result := NoneO;
end;

{ ==== map, filter and zip: Python/bltinmodule.c ==== }

procedure TVmMap.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Func);
  VmCore.PyVisit(V, Iters);
end;

procedure TVmMap.ClearRefs;
begin
  inherited ClearRefs;
  Func := nil;
  Iters := nil;
end;

procedure TVmFilter.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, It);
  VmCore.PyVisit(V, Func);
end;

procedure TVmFilter.ClearRefs;
begin
  inherited ClearRefs;
  It := nil;
  Func := nil;
end;

procedure TVmZip.Traverse(V: TVisit);
begin
  inherited Traverse(V);
  VmCore.PyVisit(V, Iters);
  VmCore.PyVisit(V, Res);
end;

procedure TVmZip.ClearRefs;
begin
  inherited ClearRefs;
  Iters := nil;
  Res := nil;
end;

{ map_new }
function MapNew(T: TVmType; const A: TArgs): TRef;
var
  M: TVmMap;
  Refs: TRefs;
  I: Integer;
begin
  CheckNoKw('map', A);
  if A.N < 2 then
    raise TypeErr('map() must have at least two arguments.');
  SetLength(Refs, A.N - 1);
  for I := 1 to A.N - 1 do
    Refs[I - 1] := Iter(A.Arg(I));
  M := TVmMap.Create(T);
  M.Func := A.Arg(0);
  M.Iters := NewTuple(Refs);
  Result := M;
  M.Track;
end;

{ map_next }
function MapNext(S: TVmObj): TRef;
var
  M: TVmMap;
  It: TVmTuple;
  Refs: TRefs;
  I, N: Integer;
  X: TRef;
begin
  M := TVmMap(S);
  It := TupleOf(M.Iters);
  N := It.Count;
  SetLength(Refs, N);
  for I := 0 to N - 1 do
  begin
    X := IterNext(It.Item(I));
    if X = nil then
      Exit(nil);
    Refs[I] := X;
  end;
  Result := CallRefs(Ob(M.Func), Refs);
end;

{ map_reduce }
function MapReduceM(S: TVmObj; const A: TArgs): TRef;
var
  M: TVmMap;
  It: TVmTuple;
  Refs: TRefs;
  I, N: Integer;
begin
  CheckNoKw('__reduce__', A);
  CheckPos('__reduce__', A, 0, 0);
  M := TVmMap(S);
  It := TupleOf(M.Iters);
  N := It.Count;
  SetLength(Refs, N + 1);
  Refs[0] := M.Func;
  for I := 0 to N - 1 do
    Refs[I + 1] := It.A[I];
  Result := Tuple2(S.Typ, Ob(NewTuple(Refs)));
end;

{ filter_new }
function FilterNew(T: TVmType; const A: TArgs): TRef;
var
  F: TVmFilter;
  It: TRef;
begin
  CheckNoKw('filter', A);
  CheckPos('filter', A, 2, 2);
  It := Iter(A.Arg(1));
  F := TVmFilter.Create(T);
  F.Func := A.Arg(0);
  F.It := It;
  Result := F;
  F.Track;
end;

{ filter_next }
function FilterNext(S: TVmObj): TRef;
var
  F: TVmFilter;
  Item, Good: TRef;
  Ok, CheckTrue: Boolean;
begin
  F := TVmFilter(S);
  { None and the bool type itself keep the true items }
  CheckTrue := (Ob(F.Func) = NoneO) or (Ob(F.Func) = tyBool);
  while True do
  begin
    Item := IterNext(Ob(F.It));
    if Item = nil then
      Exit(nil);
    if CheckTrue then
      Ok := Truth(Ob(Item))
    else
    begin
      Good := Call1(Ob(F.Func), Ob(Item));
      Ok := Truth(Ob(Good));
    end;
    if Ok then
      Exit(Item);
  end;
end;

{ filter_reduce }
function FilterReduceM(S: TVmObj; const A: TArgs): TRef;
var
  F: TVmFilter;
begin
  CheckNoKw('__reduce__', A);
  CheckPos('__reduce__', A, 0, 0);
  F := TVmFilter(S);
  Result := Tuple2(S.Typ, Ob(Tuple2(Ob(F.Func), Ob(F.It))));
end;

{ zip_new: any number of iterables, and the keyword strict }
function ZipNew(T: TVmType; const A: TArgs): TRef;
var
  Z: TVmZip;
  Refs, ResRefs: TRefs;
  I, N: Integer;
  Strict: Boolean;
begin
  Strict := False;
  for I := 0 to A.NKw - 1 do
  begin
    if SOf(A.Kw.Item(I)) <> 'strict' then
      raise TypeErr(Format('''%s'' is an invalid keyword argument for ' +
        'zip()', [SOf(A.Kw.Item(I))]));
    Strict := Truth(A.Arg(A.N + I));
  end;
  N := A.N;
  SetLength(Refs, N);
  for I := 0 to N - 1 do
    Refs[I] := Iter(A.Arg(I));
  SetLength(ResRefs, N);
  for I := 0 to N - 1 do
    ResRefs[I] := NoneO;
  Z := TVmZip.Create(T);
  Z.Iters := NewTuple(Refs);
  Z.TupleSize := N;
  Z.Res := NewTuple(ResRefs);
  Z.IsStrict := Strict;
  Result := Z;
  Z.Track;
end;

{ the check of zip_next when strict is on and an iterator is exhausted:
  I is the place that came up short }
function ZipStrictCheck(Z: TVmZip; It: TVmTuple; I: Integer): TRef;
var
  J: Integer;
  Item: TRef;
  Plural: string;
begin
  if I > 0 then
  begin
    if I = 1 then
      Plural := ' '
    else
      Plural := 's 1-';
    raise ValueErr(Format('zip() argument %d is shorter than argument%s%d',
      [I + 1, Plural, I]));
  end;
  for J := 1 to Z.TupleSize - 1 do
  begin
    Item := IterNext(It.Item(J));
    if Item <> nil then
    begin
      if J = 1 then
        Plural := ' '
      else
        Plural := 's 1-';
      raise ValueErr(Format('zip() argument %d is longer than argument%s%d',
        [J + 1, Plural, J]));
    end;
  end;
  Result := nil;
end;

{ zip_next }
function ZipNext(S: TVmObj): TRef;
var
  Z: TVmZip;
  It, R: TVmTuple;
  ResRef, Item: TRef;
  Refs: TRefs;
  I: Integer;
begin
  Z := TVmZip(S);
  if Z.TupleSize = 0 then
    Exit(nil);
  It := TupleOf(Z.Iters);
  if Ob(Z.Res).RefCount = 1 then
  begin
    { give the same tuple again while only the zip holds it }
    R := TVmTuple(Ob(Z.Res));
    for I := 0 to Z.TupleSize - 1 do
    begin
      Item := IterNext(It.Item(I));
      if Item = nil then
      begin
        if Z.IsStrict then
          Exit(ZipStrictCheck(Z, It, I));
        Exit(nil);
      end;
      R.A[I] := Ob(Item);
    end;
    R.Track;
    Result := Z.Res;
    Exit;
  end;
  SetLength(Refs, Z.TupleSize);
  for I := 0 to Z.TupleSize - 1 do
  begin
    Item := IterNext(It.Item(I));
    if Item = nil then
    begin
      if Z.IsStrict then
        Exit(ZipStrictCheck(Z, It, I));
      Exit(nil);
    end;
    Refs[I] := Item;
  end;
  ResRef := NewTuple(Refs);
  Result := ResRef;
end;

{ zip_reduce }
function ZipReduceM(S: TVmObj; const A: TArgs): TRef;
var
  Z: TVmZip;
begin
  CheckNoKw('__reduce__', A);
  CheckPos('__reduce__', A, 0, 0);
  Z := TVmZip(S);
  if Z.IsStrict then
    Result := Tuple3(S.Typ, Ob(Z.Iters), TrueO)
  else
    Result := Tuple2(S.Typ, Ob(Z.Iters));
end;

{ zip_setstate }
function ZipSetStateM(S: TVmObj; const A: TArgs): TRef;
var
  Z: TVmZip;
begin
  CheckPos('__setstate__', A, 1, 1);
  Z := TVmZip(S);
  Z.IsStrict := Truth(A.Arg(0));
  Result := NoneO;
end;

{ ==== Init ==== }

procedure InitTuple;
var
  T: TVmType;
begin
  T := tyTuple;
  T.S[sRepr] := @TupleRepr;
  T.S[sHash] := @TupleHash;
  T.S[sRich] := @TupleRich;
  T.S[sqLen] := @TupleLen;
  T.S[mpLen] := @TupleLen;
  T.S[sqConcat] := @TupleConcat;
  T.S[sqRepeat] := @TupleRepeat;
  T.S[sqItem] := @TupleItem;
  T.S[sqContains] := @TupleContains;
  T.S[mpSub] := @TupleSubscript;
  T.S[sIter] := @TupleIterNew;
  T.S[sNew] := @TupleNew;
  AddMethod(T, 'index', @TupleIndexM, mkAny);
  AddMethod(T, 'count', @TupleCountM, mkAny);
  AddMethod(T, '__getnewargs__', @TupleGetNewArgs, mkNoArgs);
  AddClassMethod(T, '__class_getitem__', @VmTypes.GetClassItem, mkOne);
  T.Doc := 'Built-in immutable sequence.'#10#10 +
    'If no argument is given, the constructor returns an empty tuple.'#10 +
    'If iterable is specified the tuple is initialized from iterable''s '#10 +
    'items.'#10#10 +
    'If the argument is a tuple, the return value is the same object.'#10;
  ReadyType(T);
  { tuple iterator }
  tyTupleIter := NewStatic('tuple_iterator', nil, TVmSeqIter, []);
  tyTupleIter.BasicSize := 32;
  T := tyTupleIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @TupleIterNext;
  AddMethod(T, '__length_hint__', @TupleIterLen, mkNoArgs);
  AddMethod(T, '__reduce__', @TupleIterReduce, mkNoArgs);
  AddMethod(T, '__setstate__', @TupleIterSetState, mkOne);
  ReadyType(T);
end;

procedure InitList;
var
  T: TVmType;
begin
  T := tyList;
  T.S[sRepr] := @ListRepr;
  T.S[sRich] := @ListRich;
  T.S[sqLen] := @ListLen;
  T.S[mpLen] := @ListLen;
  T.S[sqConcat] := @ListConcat;
  T.S[sqRepeat] := @ListRepeat;
  T.S[sqItem] := @ListItem;
  T.S[sqAss] := @ListAssItem;
  T.S[sqContains] := @ListContains;
  T.S[sqIConcat] := @ListInplaceConcat;
  T.S[sqIRepeat] := @ListInplaceRepeat;
  T.S[mpSub] := @ListSubscript;
  T.S[mpAss] := @ListAssSubscript;
  T.S[sIter] := @ListIterNew;
  T.S[sNew] := @VmTypes.GenericNew;
  T.S[sInit] := @ListInit;
  T.S[sHash] := @HashNotImpl;
  AddMethod(T, 'append', @ListAppendM, mkOne);
  AddMethod(T, 'extend', @ListExtendM, mkOne);
  AddMethod(T, 'insert', @ListInsertM, mkPos, 2, 2);
  AddMethod(T, 'pop', @ListPopM, mkAny);
  AddMethod(T, 'remove', @ListRemoveM, mkOne);
  AddMethod(T, 'clear', @ListClearM, mkNoArgs);
  AddMethod(T, 'copy', @ListCopyM, mkNoArgs);
  AddMethod(T, 'count', @ListCountM, mkOne);
  AddMethod(T, 'index', @ListIndexM, mkAny);
  AddMethod(T, 'reverse', @ListReverseM, mkNoArgs);
  AddMethod(T, 'sort', @ListSortM, mkAny);
  AddMethod(T, '__sizeof__', @ListSizeofM, mkNoArgs);
  AddMethod(T, '__reversed__', @ListReversedM, mkNoArgs);
  AddClassMethod(T, '__class_getitem__', @VmTypes.GetClassItem, mkOne);
  T.Doc := 'Built-in mutable sequence.'#10#10 +
    'If no argument is given, the constructor creates a new empty list.'#10 +
    'The argument must be an iterable if specified.'#10;
  ReadyType(T);
  VmTypes.SortList := @SortListPlain;
  { list iterator }
  tyListIter := NewStatic('list_iterator', nil, TVmSeqIter, []);
  tyListIter.BasicSize := 32;
  T := tyListIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @ListIterNext;
  AddMethod(T, '__length_hint__', @ListIterLen, mkNoArgs);
  AddMethod(T, '__reduce__', @ListIterReduce, mkNoArgs);
  AddMethod(T, '__setstate__', @ListIterSetState, mkOne);
  ReadyType(T);
  { list reverse iterator }
  tyListRevIter := NewStatic('list_reverseiterator', nil, TVmSeqIter, []);
  tyListRevIter.BasicSize := 32;
  T := tyListRevIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @ListRevIterNext;
  AddMethod(T, '__length_hint__', @ListRevIterLen, mkNoArgs);
  AddMethod(T, '__reduce__', @ListRevIterReduce, mkNoArgs);
  AddMethod(T, '__setstate__', @ListRevIterSetState, mkOne);
  ReadyType(T);
end;

procedure InitSlice;
var
  T: TVmType;
begin
  tySlice := NewStatic('slice', nil, TVmSlice, []);
  tySlice.BasicSize := 40;
  T := tySlice;
  T.S[sNew] := @SliceNew;
  T.S[sRepr] := @SliceRepr;
  T.S[sHash] := @SliceHash;
  T.S[sRich] := @SliceRich;
  AddGet(T, 'start', @SliceGetStart, nil, True);
  AddGet(T, 'stop', @SliceGetStop, nil, True);
  AddGet(T, 'step', @SliceGetStep, nil, True);
  AddMethod(T, 'indices', @SliceIndicesM, mkOne);
  AddMethod(T, '__reduce__', @SliceReduce, mkNoArgs);
  T.Doc := 'slice(stop)'#10'slice(start, stop[, step])'#10#10 +
    'Create a slice object.  This is used for extended slicing (e.g. '#10 +
    'a[0:10:2]).';
  ReadyType(T);
end;

procedure InitRange;
var
  T: TVmType;
begin
  tyRange := NewStatic('range', nil, TVmRange, [tfSequence]);
  tyRange.BasicSize := 48;
  tyRange.Flags := tyRange.Flags - [tfGC];
  T := tyRange;
  T.S[sNew] := @RangeNew;
  T.S[sRepr] := @RangeRepr;
  T.S[sHash] := @RangeHash;
  T.S[sRich] := @RangeRich;
  T.S[sqLen] := @RangeLen;
  T.S[mpLen] := @RangeLen;
  T.S[sqItem] := @RangeItem;
  T.S[sqContains] := @RangeContains;
  T.S[mpSub] := @RangeSubscript;
  T.S[nbBool] := @RangeBool;
  T.S[sIter] := @RangeIter;
  AddGet(T, 'start', @RangeGetStart, nil, True);
  AddGet(T, 'stop', @RangeGetStop, nil, True);
  AddGet(T, 'step', @RangeGetStep, nil, True);
  AddMethod(T, 'count', @RangeCountM, mkOne);
  AddMethod(T, 'index', @RangeIndexM, mkOne);
  AddMethod(T, '__reversed__', @RangeReverseM, mkNoArgs);
  AddMethod(T, '__reduce__', @RangeReduce, mkNoArgs);
  T.Doc := 'range(stop) -> range object'#10 +
    'range(start, stop[, step]) -> range object'#10#10 +
    'Return an object that produces a sequence of integers from start '#10 +
    '(inclusive) to stop (exclusive) by step.'#10;
  ReadyType(T);
  { range iterator (fast) }
  tyRangeIter := NewStatic('range_iterator', nil, TVmRangeIter, []);
  tyRangeIter.BasicSize := 40;
  tyRangeIter.Flags := tyRangeIter.Flags - [tfGC];
  T := tyRangeIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @RangeIterNext;
  AddMethod(T, '__length_hint__', @RangeIterLen, mkNoArgs);
  AddMethod(T, '__reduce__', @RangeIterReduce, mkNoArgs);
  AddMethod(T, '__setstate__', @RangeIterSetState, mkOne);
  ReadyType(T);
  { long range iterator }
  tyLongRangeIter := NewStatic('longrange_iterator', nil,
    TVmLongRangeIter, []);
  tyLongRangeIter.BasicSize := 40;
  tyLongRangeIter.Flags := tyLongRangeIter.Flags - [tfGC];
  T := tyLongRangeIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @LongRangeIterNext;
  AddMethod(T, '__length_hint__', @LongRangeIterLen, mkNoArgs);
  AddMethod(T, '__reduce__', @LongRangeIterReduce, mkNoArgs);
  AddMethod(T, '__setstate__', @LongRangeIterSetState, mkOne);
  ReadyType(T);
end;

procedure InitIters;
var
  T: TVmType;
begin
  VmCore.SeqIterNew := @SeqIterNew;
  { sequence iterator }
  tySeqIter := NewStatic('iterator', nil, TVmSeqIter, []);
  tySeqIter.BasicSize := 32;
  T := tySeqIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @SeqIterNext;
  AddMethod(T, '__length_hint__', @SeqIterLen, mkNoArgs);
  AddMethod(T, '__reduce__', @SeqIterReduce, mkNoArgs);
  AddMethod(T, '__setstate__', @SeqIterSetState, mkOne);
  ReadyType(T);
  { callable iterator }
  tyCallIter := NewStatic('callable_iterator', nil, TVmCallIter, []);
  tyCallIter.BasicSize := 32;
  T := tyCallIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @CallIterNext;
  AddMethod(T, '__reduce__', @CallIterReduce, mkNoArgs);
  ReadyType(T);
end;

procedure InitSets;
var
  T: TVmType;
begin
  tySet := NewStatic('set', nil, TVmSet, [tfBase, tfWeak]);
  tySet.BasicSize := 200;
  T := tySet;
  T.S[sRepr] := @SetRepr;
  T.S[sHash] := @HashNotImpl;
  T.S[sRich] := @SetRich;
  T.S[sqLen] := @SetLen;
  T.S[sqContains] := @SetContains;
  T.S[sIter] := @SetIterNew;
  T.S[sNew] := @SetNew;
  T.S[sInit] := @SetInit;
  T.S[nbSub] := @SetSub;
  T.S[nbAnd] := @SetAnd;
  T.S[nbXor] := @SetXor;
  T.S[nbOr] := @SetOr;
  T.S[niSub] := @SetISub;
  T.S[niAnd] := @SetIAnd;
  T.S[niXor] := @SetIXor;
  T.S[niOr] := @SetIOr;
  AddMethod(T, 'add', @SetAddM, mkOne);
  AddMethod(T, 'clear', @SetClearM, mkNoArgs);
  AddMethod(T, '__contains__', @SetContainsM, mkOne);
  AddMethod(T, 'copy', @SetCopyM, mkNoArgs);
  AddMethod(T, 'discard', @SetDiscardM, mkOne);
  AddMethod(T, 'difference', @SetDifferenceM, mkAny);
  AddMethod(T, 'difference_update', @SetDifferenceUpdateM, mkAny);
  AddMethod(T, 'intersection', @SetIntersectionM, mkAny);
  AddMethod(T, 'intersection_update', @SetIntersectionUpdateM, mkAny);
  AddMethod(T, 'isdisjoint', @SetIsDisjointM, mkOne);
  AddMethod(T, 'issubset', @SetIsSubsetM, mkOne);
  AddMethod(T, 'issuperset', @SetIsSupersetM, mkOne);
  AddMethod(T, 'pop', @SetPopM, mkNoArgs);
  AddMethod(T, '__reduce__', @SetReduceM, mkNoArgs);
  AddMethod(T, 'remove', @SetRemoveM, mkOne);
  AddMethod(T, '__sizeof__', @SetSizeofM, mkNoArgs);
  AddMethod(T, 'symmetric_difference', @SetSymDiffM, mkOne);
  AddMethod(T, 'symmetric_difference_update', @SetSymDiffUpdateM, mkOne);
  AddMethod(T, 'union', @SetUnionM, mkAny);
  AddMethod(T, 'update', @SetUpdateM, mkAny);
  AddClassMethod(T, '__class_getitem__', @VmTypes.GetClassItem, mkOne);
  T.Doc := 'set() -> new empty set object'#10 +
    'set(iterable) -> new set object'#10#10 +
    'Build an unordered collection of unique elements.';
  ReadyType(T);
  { frozenset }
  tyFrozenSet := NewStatic('frozenset', nil, TVmSet, [tfBase, tfWeak]);
  tyFrozenSet.BasicSize := 200;
  T := tyFrozenSet;
  T.S[sRepr] := @SetRepr;
  T.S[sHash] := @FrozenSetHash;
  T.S[sRich] := @SetRich;
  T.S[sqLen] := @SetLen;
  T.S[sqContains] := @SetContains;
  T.S[sIter] := @SetIterNew;
  T.S[sNew] := @FrozenSetNew;
  T.S[nbSub] := @SetSub;
  T.S[nbAnd] := @SetAnd;
  T.S[nbXor] := @SetXor;
  T.S[nbOr] := @SetOr;
  AddMethod(T, '__contains__', @SetContainsM, mkOne);
  AddMethod(T, 'copy', @FrozenSetCopyM, mkNoArgs);
  AddMethod(T, 'difference', @SetDifferenceM, mkAny);
  AddMethod(T, 'intersection', @SetIntersectionM, mkAny);
  AddMethod(T, 'isdisjoint', @SetIsDisjointM, mkOne);
  AddMethod(T, 'issubset', @SetIsSubsetM, mkOne);
  AddMethod(T, 'issuperset', @SetIsSupersetM, mkOne);
  AddMethod(T, '__reduce__', @SetReduceM, mkNoArgs);
  AddMethod(T, '__sizeof__', @SetSizeofM, mkNoArgs);
  AddMethod(T, 'symmetric_difference', @SetSymDiffM, mkOne);
  AddMethod(T, 'union', @SetUnionM, mkAny);
  AddClassMethod(T, '__class_getitem__', @VmTypes.GetClassItem, mkOne);
  T.Doc := 'frozenset() -> empty frozenset object'#10 +
    'frozenset(iterable) -> frozenset object'#10#10 +
    'Build an immutable unordered collection of unique elements.';
  ReadyType(T);
  { set iterator }
  tySetIter := NewStatic('set_iterator', nil, TVmSetIter, []);
  tySetIter.BasicSize := 48;
  T := tySetIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @SetIterNext;
  AddMethod(T, '__length_hint__', @SetIterLenM, mkNoArgs);
  AddMethod(T, '__reduce__', @SetIterReduceM, mkNoArgs);
  ReadyType(T);
end;

procedure InitDicts;
var
  T: TVmType;
begin
  T := tyDict;
  T.S[sRepr] := @DictRepr;
  T.S[sHash] := @HashNotImpl;
  T.S[sRich] := @DictRich;
  T.S[mpLen] := @DictLen;
  T.S[mpSub] := @DictSubscript;
  T.S[mpAss] := @DictAssSub;
  T.S[sqContains] := @DictContains;
  T.S[sIter] := @DictIterNew;
  T.S[sNew] := @DictNew;
  T.S[sInit] := @DictInit;
  T.S[nbOr] := @DictOr;
  T.S[niOr] := @DictIOR;
  AddMethod(T, '__contains__', @DictContainsM, mkOne);
  AddMethod(T, '__getitem__', @DictGetItemM, mkOne);
  AddMethod(T, '__sizeof__', @DictSizeofM, mkNoArgs);
  AddMethod(T, 'get', @DictGetM, mkAny);
  AddMethod(T, 'setdefault', @DictSetDefaultM, mkAny);
  AddMethod(T, 'pop', @DictPopM, mkAny);
  AddMethod(T, 'popitem', @DictPopItemM, mkNoArgs);
  AddMethod(T, 'keys', @DictKeysM, mkNoArgs);
  AddMethod(T, 'items', @DictItemsM, mkNoArgs);
  AddMethod(T, 'values', @DictValuesM, mkNoArgs);
  AddMethod(T, 'update', @DictUpdateM, mkAny);
  AddMethod(T, 'clear', @DictClearM, mkNoArgs);
  AddMethod(T, 'copy', @DictCopyM, mkNoArgs);
  AddMethod(T, '__reversed__', @DictReversedM, mkNoArgs);
  AddClassMethod(T, 'fromkeys', @DictFromKeysM, mkAny);
  AddClassMethod(T, '__class_getitem__', @VmTypes.GetClassItem, mkOne);
  T.Doc := 'dict() -> new empty dictionary'#10 +
    'dict(mapping) -> new dictionary initialized from a mapping object''s'#10 +
    '    (key, value) pairs'#10 +
    'dict(iterable) -> new dictionary initialized as if via:'#10 +
    '    d = {}'#10 +
    '    for k, v in iterable:'#10 +
    '        d[k] = v'#10 +
    'dict(**kwargs) -> new dictionary initialized with the name=value' +
    ' pairs'#10 +
    '    in the keyword argument list.  For example:  dict(one=1, two=2)';
  ReadyType(T);
  { the dict iterators }
  tyDictKeyIter := NewStatic('dict_keyiterator', nil, TVmDictIter, []);
  tyDictKeyIter.BasicSize := 56;
  T := tyDictKeyIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @DictKeyIterNext;
  AddMethod(T, '__length_hint__', @DictIterLenM, mkNoArgs);
  AddMethod(T, '__reduce__', @DictIterReduceM, mkNoArgs);
  ReadyType(T);
  tyDictValueIter := NewStatic('dict_valueiterator', nil, TVmDictIter, []);
  tyDictValueIter.BasicSize := 56;
  T := tyDictValueIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @DictValueIterNext;
  AddMethod(T, '__length_hint__', @DictIterLenM, mkNoArgs);
  AddMethod(T, '__reduce__', @DictIterReduceM, mkNoArgs);
  ReadyType(T);
  tyDictItemIter := NewStatic('dict_itemiterator', nil, TVmDictIter, []);
  tyDictItemIter.BasicSize := 56;
  T := tyDictItemIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @DictItemIterNext;
  AddMethod(T, '__length_hint__', @DictIterLenM, mkNoArgs);
  AddMethod(T, '__reduce__', @DictIterReduceM, mkNoArgs);
  ReadyType(T);
  tyDictRevKeyIter := NewStatic('dict_reversekeyiterator', nil,
    TVmDictIter, []);
  tyDictRevKeyIter.BasicSize := 56;
  T := tyDictRevKeyIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @DictRevIterNext;
  AddMethod(T, '__length_hint__', @DictIterLenM, mkNoArgs);
  AddMethod(T, '__reduce__', @DictIterReduceM, mkNoArgs);
  ReadyType(T);
  tyDictRevValueIter := NewStatic('dict_reversevalueiterator', nil,
    TVmDictIter, []);
  tyDictRevValueIter.BasicSize := 56;
  T := tyDictRevValueIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @DictRevIterNext;
  AddMethod(T, '__length_hint__', @DictIterLenM, mkNoArgs);
  AddMethod(T, '__reduce__', @DictIterReduceM, mkNoArgs);
  ReadyType(T);
  tyDictRevItemIter := NewStatic('dict_reverseitemiterator', nil,
    TVmDictIter, []);
  tyDictRevItemIter.BasicSize := 56;
  T := tyDictRevItemIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @DictRevIterNext;
  AddMethod(T, '__length_hint__', @DictIterLenM, mkNoArgs);
  AddMethod(T, '__reduce__', @DictIterReduceM, mkNoArgs);
  ReadyType(T);
  { the views }
  tyDictKeys := NewStatic('dict_keys', nil, TVmDictView, []);
  tyDictKeys.BasicSize := 24;
  T := tyDictKeys;
  T.S[sRepr] := @DictViewRepr;
  T.S[sRich] := @DictViewRich;
  T.S[sqLen] := @DictViewLen;
  T.S[sqContains] := @DictKeysContains;
  T.S[sIter] := @DictKeysViewIter;
  T.S[nbSub] := @DictViewsSub;
  T.S[nbAnd] := @DictViewIntersect;
  T.S[nbXor] := @DictViewsXor;
  T.S[nbOr] := @DictViewsOr;
  AddMethod(T, 'isdisjoint', @DictViewsIsDisjointM, mkOne);
  AddMethod(T, '__reversed__', @DictKeysReversedM, mkNoArgs);
  AddGet(T, 'mapping', @DictViewMapping, nil);
  ReadyType(T);
  tyDictItems := NewStatic('dict_items', nil, TVmDictView, []);
  tyDictItems.BasicSize := 24;
  T := tyDictItems;
  T.S[sRepr] := @DictViewRepr;
  T.S[sRich] := @DictViewRich;
  T.S[sqLen] := @DictViewLen;
  T.S[sqContains] := @DictItemsContains;
  T.S[sIter] := @DictItemsViewIter;
  T.S[nbSub] := @DictViewsSub;
  T.S[nbAnd] := @DictViewIntersect;
  T.S[nbXor] := @DictViewsXor;
  T.S[nbOr] := @DictViewsOr;
  AddMethod(T, 'isdisjoint', @DictViewsIsDisjointM, mkOne);
  AddMethod(T, '__reversed__', @DictItemsReversedM, mkNoArgs);
  AddGet(T, 'mapping', @DictViewMapping, nil);
  ReadyType(T);
  tyDictValues := NewStatic('dict_values', nil, TVmDictView, []);
  tyDictValues.BasicSize := 24;
  T := tyDictValues;
  T.S[sRepr] := @DictViewRepr;
  T.S[sqLen] := @DictViewLen;
  T.S[sIter] := @DictValuesViewIter;
  AddMethod(T, '__reversed__', @DictValuesReversedM, mkNoArgs);
  AddGet(T, 'mapping', @DictViewMapping, nil);
  ReadyType(T);
end;

procedure InitMisc;
var
  T: TVmType;
begin
  { enumerate }
  tyEnumerate := NewStatic('enumerate', nil, TVmEnum, [tfBase]);
  tyEnumerate.BasicSize := 56;
  T := tyEnumerate;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @EnumNext;
  T.S[sNew] := @EnumNew;
  AddMethod(T, '__reduce__', @EnumReduceM, mkNoArgs);
  AddClassMethod(T, '__class_getitem__', @VmTypes.GetClassItem, mkOne);
  T.Doc := 'Return an enumerate object.'#10#10 +
    'The enumerate object yields pairs containing a count (from start, '#10 +
    'which defaults to zero) and a value yielded by the iterable argument.';
  ReadyType(T);
  { reversed }
  tyReversed := NewStatic('reversed', nil, TVmReversed, [tfBase]);
  tyReversed.BasicSize := 32;
  T := tyReversed;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @ReversedNext;
  T.S[sNew] := @ReversedNew;
  AddMethod(T, '__length_hint__', @ReversedLenM, mkNoArgs);
  AddMethod(T, '__reduce__', @ReversedReduceM, mkNoArgs);
  AddMethod(T, '__setstate__', @ReversedSetStateM, mkOne);
  T.Doc := 'Return a reverse iterator over the values of the given sequence.';
  ReadyType(T);
  { map }
  tyMap := NewStatic('map', nil, TVmMap, [tfBase]);
  tyMap.BasicSize := 32;
  T := tyMap;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @MapNext;
  T.S[sNew] := @MapNew;
  AddMethod(T, '__reduce__', @MapReduceM, mkNoArgs);
  T.Doc := 'map(func, *iterables) --> map object'#10#10 +
    'Make an iterator that computes the function using arguments from '#10 +
    'each of the iterables.  Stops when the shortest iterable is exhausted.';
  ReadyType(T);
  { filter }
  tyFilter := NewStatic('filter', nil, TVmFilter, [tfBase]);
  tyFilter.BasicSize := 32;
  T := tyFilter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @FilterNext;
  T.S[sNew] := @FilterNew;
  AddMethod(T, '__reduce__', @FilterReduceM, mkNoArgs);
  T.Doc := 'filter(function or None, iterable) --> filter object'#10#10 +
    'Return an iterator yielding those items of iterable for which '#10 +
    'function(item) is true. If function is None, return the items that '#10 +
    'are true.';
  ReadyType(T);
  { zip }
  tyZip := NewStatic('zip', nil, TVmZip, [tfBase]);
  tyZip.BasicSize := 48;
  T := tyZip;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @ZipNext;
  T.S[sNew] := @ZipNew;
  AddMethod(T, '__reduce__', @ZipReduceM, mkNoArgs);
  AddMethod(T, '__setstate__', @ZipSetStateM, mkOne);
  T.Doc := 'zip(*iterables, strict=False) --> Yield tuples until an input '#10 +
    'is exhausted.'#10#10 +
    'The zip object yields n-length tuples, where n is the number of '#10 +
    'iterables passed as positional arguments to zip().';
  ReadyType(T);
end;

procedure InitSeq;
begin
  InitTuple;
  InitList;
  InitSlice;
  InitRange;
  InitIters;
  InitSets;
  InitDicts;
  InitMisc;
end;

end.
