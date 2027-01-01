unit VmSeq;

{ VmSeq - tuple, list, dict, set, slice, range and the iterators of the
  virtual machine.

  A translation of Objects/tupleobject.c, listobject.c (with its sort),
  dictobject.c (the methods and the views; the table is in VmCore),
  setobject.c, sliceobject.c, rangeobject.c, iterobject.c, enumobject.c and
  of map, filter and zip of Python/bltinmodule.c of CPython v3.12.13. Sets
  keep the order of CPython, as their table is the same.

  Adaptations:
  - The freelists of tupleobject.c and listobject.c are not ported; Pascal
    manages the memory.
  - The sort keeps the keys in a Pascal array, not in the temp array of
    MergeState; the algorithm (galloping, powersort) is the same.
  - __reduce__ of the iterators looks up iter in the module builtins,
    which VmEval makes; until then ImportModule is nil.
  - Sizes (__sizeof__) are those of a 64-bit CPython. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, VmCore, VmTypes, BigNum, PyHash;

type
  TSetEntry = record
    Key: TRef;
    Hash: Int64;
  end;

  { PySetObject, set and frozenset: the table of setobject.c with its linear
    probes, so that the order is the same }
  TVmSet = class(TVmObj)
  public
    Table: array of TSetEntry;
    Mask, Fill, Used: Int64;
    { changes with every change of the set }
    Version: QWord;
    HashV: Int64;
    HashDone: Boolean;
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

var
  tySlice, tyRange, tySet, tyFrozenSet, tyDictKeys, tyDictValues,
    tyDictItems, tyEnumerate, tyReversed, tyMap, tyFilter, tyZip,
    tySeqIter, tyCallIter: TVmType;
  tyTupleIter, tyListIter, tyListRevIter, tyRangeIter,
    tyLongRangeIter: TVmType;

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
  V(Ob(Start));
  V(Ob(Stop));
  V(Ob(Step));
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
  V(Ob(Start));
  V(Ob(Stop));
  V(Ob(Step));
  V(Ob(Len));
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
  V(Ob(Seq));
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
  V(Ob(Call));
  V(Ob(Sentinel));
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
  V(Ob(Start));
  V(Ob(Step));
  V(Ob(Len));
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
    Result := Tuple2(Ob(F), Ob(Tuple2(Ob(It.Seq), Ob(NewInt(It.Index)))))
  else
    Result := Tuple2(Ob(F), Ob(EmptyTuple));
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
  Refs: TRefs;
  I: Integer;
begin
  { fast path: list or tuple }
  if IsList(O) then
  begin
    if O = L then
    begin
      Refs := Copy(L.A, 0, L.Count);
      for I := 0 to High(Refs) do
        L.Append(Ob(Refs[I]));
      Exit;
    end;
    with TVmList(O) do
      for I := 0 to Count - 1 do
        L.Append(Item(I));
    Exit;
  end;
  if IsTuple(O) then
  begin
    with TVmTuple(O) do
      for I := 0 to Count - 1 do
        L.Append(Item(I));
    Exit;
  end;
  if not IsIterable(O) then
    raise TypeErr('''' + O.Typ.Name + ''' object is not iterable');
  It := Iter(O);
  while True do
  begin
    X := IterNext(Ob(It));
    if X = nil then
      Break;
    L.Append(Ob(X));
  end;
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
  CheckNoKw('pop', A);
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
  P: TObjs;
  Value: TVmObj;
  I, Cnt: Integer;
begin
  L := TVmList(S);
  P := ParseKw('count', A, ['value'], 1, 1);
  Value := P[0];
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
  P: TObjs;
  Value: TVmObj;
  I: Integer;
begin
  L := TVmList(S);
  P := ParseKw('remove', A, ['value'], 1, 1);
  Value := P[0];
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
  Res: Int64;
begin
  CheckNoKw('__sizeof__', A);
  CheckPos('__sizeof__', A, 0, 0);
  L := TVmList(S);
  Res := 64 + Int64(System.Length(L.A)) * 8;
  Result := NewInt(Res);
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
  St, Sp, Step, SLen, Cur: Int64;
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
        Garbage[J] := L.A[Cur];
        { move the step-1 items after cur one place to the left }
        if Cur + Step >= L.Count then
          L.Delete(Cur, L.Count - Cur - 1)
        else
          L.Delete(Cur, Step - 1);
        Inc(Cur, Step);
        Inc(J);
      end;
      { remove the slice items themselves, from the end }
      Cur := St;
      for J := 0 to SLen - 1 do
      begin
        L.Delete(Cur, 1);
        Inc(Cur, Step - 1);
      end;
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
    Result := Tuple2(Ob(F), Ob(Tuple2(Ob(It.Seq), Ob(NewInt(It.Index)))))
  else
  begin
    Result := Tuple2(Ob(F), Ob(Tuple1(Ob(NewList))));
  end;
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
    Result := Tuple2(Ob(F), Ob(Tuple2(Ob(It.Seq), Ob(NewInt(It.Index)))))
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

{ safe_object_compare: PyObject_RichCompareBool(v, w, Py_LT).
  Checks that the list was not modified during the sort, as C does by
  comparing ms->listlen with the current size before every comparison. }
var
  SortList: TVmList = nil;
  SortSavedLen: Integer = 0;

function SafeCompare(X, Y: TVmObj): Boolean;
begin
  if (SortList <> nil) and (SortList.Count <> SortSavedLen) then
    raise ValueErr('list modified during sort');
  Result := CompareBool(X, Y, opLt);
end;

var
  CurCompare: function(X, Y: TVmObj): Boolean;

{ ISLT(X, Y): True if X < Y; raises on error }
function IsLt(X, Y: TVmObj): Boolean;
begin
  Result := CurCompare(X, Y);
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
      if IsLt(Ob(Pivot), Ob(Lo.Keys[P])) then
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
  if IsLt(Ob(Lo.Keys[Idx]), Ob(Lo.Keys[Idx - 1])) then
  begin
    Descending := True;
    Inc(Idx);
    while Idx < Hi do
    begin
      if not IsLt(Ob(Lo.Keys[Idx]), Ob(Lo.Keys[Idx - 1])) then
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
      if IsLt(Ob(Lo.Keys[Idx]), Ob(Lo.Keys[Idx - 1])) then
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
  if IsLt(Ob(A[ABase + Hint]), Key) then
  begin
    { a[hint] < key -- gallop right }
    MaxOfs := N - Hint;
    while Ofset < MaxOfs do
    begin
      if IsLt(Ob(A[ABase + Hint + Ofset]), Key) then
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
      if IsLt(Ob(A[ABase + Hint - Ofset]), Key) then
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
    if IsLt(Ob(A[ABase + M]), Key) then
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
  if IsLt(Key, Ob(A[ABase + Hint])) then
  begin
    { key < a[hint] -- gallop left }
    MaxOfs := Hint + 1;
    while Ofset < MaxOfs do
    begin
      if IsLt(Key, Ob(A[ABase + Hint - Ofset])) then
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
      if IsLt(Key, Ob(A[ABase + Hint + Ofset])) then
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
    if IsLt(Key, Ob(A[ABase + M])) then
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
      if IsLt(Ob(Ssb.Keys[Ssb.Base]), Ob(Ssa.Keys[Ssa.Base])) then
        K := 1;
      if K = 1 then
      begin
        SortCopyIncr(Dest, Ssb);
        Inc(BCount);
        ACount := 0;
        Dec(Nb);
        if Nb = 0 then
        begin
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
      if IsLt(Ob(Ssb.Keys[Ssb.Base]), Ob(Ssa.Keys[Ssa.Base])) then
        K := 1;
      if K = 1 then
      begin
        SortCopyDecr(Dest, Ssa);
        Inc(ACount);
        BCount := 0;
        Dec(Na);
        if Na = 0 then
        begin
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
  Keys: TRefs;
  HasKey: Boolean;
  KeyFunc: TVmObj;
  KR: TRef;
begin
  SavedCount := L.Count;
  SavedA := L.A;
  if SavedCount < 2 then
    Exit;
  HasKey := (Key <> nil) and (Key <> NoneO);
  KeyFunc := Key;
  if HasKey then
  begin
    { compute the keys }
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
  Lo.Base := 0;
  MS.Keys := Lo.Keys;
  MS.Values := Lo.Values;
  MS.HasValues := Lo.HasValues;
  MS.ListLen := SavedCount;
  MS.MinGallop := MIN_GALLOP;
  MS.N := 0;
  CurCompare := @SafeCompare;
  L.Sorting := True;
  L.Changed := False;
  SortList := L;
  SortSavedLen := SavedCount;
  try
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
  finally
    SortList := nil;
    L.Sorting := False;
    if L.Changed then
      raise ValueErr('list modified during sort');
    if Reverse and (SavedCount > 1) then
      ReverseSlice(SavedA, 0, SavedCount);
    { put the sorted items back }
    L.A := SavedA;
    L.Count := SavedCount;
    L.Changed := True;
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

{ get_len_of_range: the number of items, as Int64; -1 on overflow }
function GetLenOfRange(Lo, Hi, Step: Int64): Int64;
begin
  if (Step > 0) and (Lo < Hi) then
    Result := 1 + (Hi - 1 - Lo) div Step
  else if (Step < 0) and (Lo > Hi) then
    Result := 1 + (Lo - 1 - Hi) div (-Step)
  else
    Result := 0;
end;

{ compute_range_length: the length as a Python int, also for big ints }
function ComputeRangeLength(Start, Stop, Step: TVmObj): TRef;
var
  LStart, LStop, LStep: Int64;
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
    Result := NewInt(GetLenOfRange(LStart, LStop, LStep));
    Exit;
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
    raise ValueErr(ReprS(V) + ' is not in range');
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
  LStart, LStop, LStep, ULen: Int64;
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
    { check for overflow of lstart + ulen * lstep }
    if ULen > 0 then
    begin
      if LStep > 0 then
      begin
        if LStop > High(Int64) - (LStep - 1) then
          Ok := False;
      end
      else
      begin
        if LStop < Low(Int64) + (-1 - LStep) then
          Ok := False;
      end;
    end;
  end;
  if Ok then
  begin
    It := TVmRangeIter.Create(tyRangeIter);
    It.Start := LStart;
    It.Step := LStep;
    It.Len := ULen;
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
  Result := Tuple2(Ob(F), Ob(Tuple2(Ob(RangeR), NoneO)));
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
  Result := Tuple2(Ob(F), Ob(Tuple2(Ob(RangeR), NoneO)));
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
  LStart, LStop, LStep, ULen, NewStart, NewStop: Int64;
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
    if LStep = Low(Int64) then
      Ok := False
    else if LStep > 0 then
    begin
      if LStart - Low(Int64) < LStep then
        Ok := False;
    end
    else
    begin
      if High(Int64) - LStart < -LStep then
        Ok := False;
    end;
    if Ok then
    begin
      ULen := GetLenOfRange(LStart, LStop, LStep);
      NewStop := LStart - LStep;
      NewStart := NewStop + ULen * LStep;
      It := TVmRangeIter.Create(tyRangeIter);
      It.Start := NewStart;
      It.Step := -LStep;
      It.Len := ULen;
      Result := It;
      Exit;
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
    Result := Tuple2(Ob(F), Ob(Tuple2(Ob(It.Seq), Ob(NewInt(It.Index)))))
  else
    Result := Tuple2(Ob(F), Ob(EmptyTuple));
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
    Result := Tuple2(Ob(F), Ob(EmptyTuple));
end;

{ ==== stubs for the next run: set, dict, views, enumerate, reversed,
  map, filter, zip ==== }

procedure TVmSet.Traverse(V: TVisit);
begin
  raise VmCore.SystemErr('not written');
end;

procedure TVmSet.ClearRefs;
begin
  raise VmCore.SystemErr('not written');
end;

function TVmSet.Has(K: TVmObj): Boolean;
begin
  raise VmCore.SystemErr('not written');
  Result := False;
end;

procedure TVmSet.Add(K: TVmObj);
begin
  raise VmCore.SystemErr('not written');
end;

function TVmSet.Discard(K: TVmObj): Boolean;
begin
  raise VmCore.SystemErr('not written');
  Result := False;
end;

procedure TVmSet.Clear;
begin
  raise VmCore.SystemErr('not written');
end;

function TVmSet.Next(var Pos: Int64; out K: TVmObj): Boolean;
begin
  raise VmCore.SystemErr('not written');
  Result := False;
end;

function NewSet(Frozen: Boolean): TRef;
begin
  raise VmCore.SystemErr('not written');
  Result := nil;
end;

function SetOf(O: TVmObj; Frozen: Boolean): TRef;
begin
  raise VmCore.SystemErr('not written');
  Result := nil;
end;

procedure DictUpdate(D: TVmDict; O: TVmObj);
begin
  raise VmCore.SystemErr('not written');
end;

procedure DictMergeCall(D: TVmDict; O, F: TVmObj);
begin
  raise VmCore.SystemErr('not written');
end;

function DictView(D: TVmObj; T: TVmType): TRef;
begin
  raise VmCore.SystemErr('not written');
  Result := nil;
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
  AddMethod(T, 'remove', @ListRemoveM, mkAny);
  AddMethod(T, 'clear', @ListClearM, mkNoArgs);
  AddMethod(T, 'copy', @ListCopyM, mkNoArgs);
  AddMethod(T, 'count', @ListCountM, mkAny);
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
  T := tyListIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @ListIterNext;
  AddMethod(T, '__length_hint__', @ListIterLen, mkNoArgs);
  AddMethod(T, '__reduce__', @ListIterReduce, mkNoArgs);
  AddMethod(T, '__setstate__', @ListIterSetState, mkOne);
  ReadyType(T);
  { list reverse iterator }
  tyListRevIter := NewStatic('list_reverseiterator', nil, TVmSeqIter, []);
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
  T := tySeqIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @SeqIterNext;
  AddMethod(T, '__length_hint__', @SeqIterLen, mkNoArgs);
  AddMethod(T, '__reduce__', @SeqIterReduce, mkNoArgs);
  AddMethod(T, '__setstate__', @SeqIterSetState, mkOne);
  ReadyType(T);
  { callable iterator }
  tyCallIter := NewStatic('callable_iterator', nil, TVmCallIter, []);
  T := tyCallIter;
  T.S[sIter] := @VmTypes.MakeSelfIter;
  T.S[sNext] := @CallIterNext;
  AddMethod(T, '__reduce__', @CallIterReduce, mkNoArgs);
  ReadyType(T);
end;

procedure InitSets;
begin
  { the next run }
end;

procedure InitDicts;
begin
  { the next run }
end;

procedure InitMisc;
begin
  { the next run: enumerate, reversed, map, filter, zip }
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
