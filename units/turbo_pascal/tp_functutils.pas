unit tp_functutils;

{ tp_functutils - Turbo Pascal dialect functools subset (M9).

  Down-port subset of units/fpc/FunctUtils/FunctUtils.pas
  (itself a port of CPython Lib/functools.py): reduce (+initial),
  partial as a record, stable sorts (comparator/key kinds as
  enums instead of function pointers — Turbo Pascal procedural
  types are not used in these down-ports), and an LRU cache for
  unary Double->Double functions over tp_hashmap with
  bit-encoded Double keys (CPython 3.12 eviction/statistics
  semantics: negative maxsize disables, unbounded and default-128
  constructors, clear resets statistics). cached_property,
  singledispatch, total_ordering, wraps/partialmethod remain
  documented gaps, as in the FPC unit.

  Errors set tp_FLastError: 1 = reduce of empty sequence,
  2 = capacity.

  Verified here by compiling and running with FPC in tp mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode tp}

interface

uses tp_mathx, tp_hashmap;

const
  tp_OpAdd = 0;
  tp_OpMul = 1;
  tp_OpMax = 2;
  tp_OpMin = 3;
  tp_OpPow = 4;

  tp_CmpAsc = 0;
  tp_CmpDesc = 1;

  tp_KeyIdentity = 0;
  tp_KeyAbs = 1;
  tp_KeyNeg = 2;
  tp_KeySquare = 3;

  tp_FnIdentity = 0;
  tp_FnSquare = 1;
  tp_FnNegate = 2;
  tp_FnDouble = 3;

  tp_FErrNone = 0;
  tp_FErrEmpty = 1;
  tp_FErrCapacity = 2;

type
  tp_PartialBinary = record
    OpKind: Integer;
    Arg1: Double;
    Arg2: Double;
    HasArg2: Boolean;
  end;

  tp_LRUCache = record
    FuncKind: Integer;
    MaxSize: LongInt;
    Unbounded: Boolean;
    Map: tp_Map;
    Order: array[0..255] of Double;
    OrderCount: Integer;
    Hits: Int64;
    Misses: Int64;
  end;

var
  tp_FLastError: Integer;

function tp_ApplyOp(OpKind: Integer; A: Double; B: Double): Double;
function tp_Reduce(var B: tp_DBuffer; OpKind: Integer): Double;
function tp_ReduceInit(var B: tp_DBuffer; OpKind: Integer;
  Initial: Double): Double;
procedure tp_MakePartialBinary(OpKind: Integer; Arg1: Double;
  var P: tp_PartialBinary);
procedure tp_MakePartialBinary2(OpKind: Integer; Arg1: Double;
  Arg2: Double; var P: tp_PartialBinary);
function tp_CallPartialBinary(var P: tp_PartialBinary): Double;
function tp_CallPartialBinaryWith(var P: tp_PartialBinary;
  Arg2: Double): Double;
procedure tp_SortWithComparator(var B: tp_DBuffer;
  CmpKind: Integer; var OutBuf: tp_DBuffer);
procedure tp_SortByKey(var B: tp_DBuffer; KeyKind: Integer;
  var OutBuf: tp_DBuffer);
function tp_LRUCreate(FuncKind: Integer; MaxSize: LongInt;
  var C: tp_LRUCache): Boolean;
function tp_LRUCreateUnbounded(FuncKind: Integer;
  var C: tp_LRUCache): Boolean;
function tp_LRUCreateDefault(FuncKind: Integer;
  var C: tp_LRUCache): Boolean;
function tp_LRUCall(var C: tp_LRUCache; X: Double): Double;
procedure tp_LRUClear(var C: tp_LRUCache);
function tp_LRUHits(var C: tp_LRUCache): Int64;
function tp_LRUMisses(var C: tp_LRUCache): Int64;
function tp_LRUSize(var C: tp_LRUCache): Integer;
function tp_LRUMaxSize(var C: tp_LRUCache): LongInt;
function tp_LRUIsUnbounded(var C: tp_LRUCache): Boolean;

implementation

function tp_ApplyOp(OpKind: Integer; A: Double; B: Double): Double;
var
  R: Double;
begin
  case OpKind of
    tp_OpMul: R := A * B;
    tp_OpMax:
      if A > B then
        R := A
      else
        R := B;
    tp_OpMin:
      if A < B then
        R := A
      else
        R := B;
    tp_OpPow: R := tp_Pow(A, B);
    else R := A + B;
  end;
  tp_ApplyOp := R;
end;

function tp_Reduce(var B: tp_DBuffer; OpKind: Integer): Double;
var
  I: Integer;
  Acc: Double;
begin
  tp_FLastError := tp_FErrNone;
  tp_Reduce := 0.0;
  if B.Count = 0 then
  begin
    tp_FLastError := tp_FErrEmpty;
    Exit;
  end;
  Acc := B.Data[0];
  for I := 1 to B.Count - 1 do
    Acc := tp_ApplyOp(OpKind, Acc, B.Data[I]);
  tp_Reduce := Acc;
end;

function tp_ReduceInit(var B: tp_DBuffer; OpKind: Integer;
  Initial: Double): Double;
var
  I: Integer;
  Acc: Double;
begin
  tp_FLastError := tp_FErrNone;
  Acc := Initial;
  for I := 0 to B.Count - 1 do
    Acc := tp_ApplyOp(OpKind, Acc, B.Data[I]);
  tp_ReduceInit := Acc;
end;

procedure tp_MakePartialBinary(OpKind: Integer; Arg1: Double;
  var P: tp_PartialBinary);
begin
  P.OpKind := OpKind;
  P.Arg1 := Arg1;
  P.Arg2 := 0.0;
  P.HasArg2 := False;
  tp_FLastError := tp_FErrNone;
end;

procedure tp_MakePartialBinary2(OpKind: Integer; Arg1: Double;
  Arg2: Double; var P: tp_PartialBinary);
begin
  tp_MakePartialBinary(OpKind, Arg1, P);
  P.Arg2 := Arg2;
  P.HasArg2 := True;
end;

function tp_CallPartialBinary(var P: tp_PartialBinary): Double;
begin
  tp_FLastError := tp_FErrNone;
  if not P.HasArg2 then
  begin
    tp_FLastError := tp_FErrEmpty;
    tp_CallPartialBinary := 0.0;
    Exit;
  end;
  tp_CallPartialBinary := tp_ApplyOp(P.OpKind, P.Arg1, P.Arg2);
end;

function tp_CallPartialBinaryWith(var P: tp_PartialBinary;
  Arg2: Double): Double;
begin
  tp_FLastError := tp_FErrNone;
  tp_CallPartialBinaryWith := tp_ApplyOp(P.OpKind, P.Arg1, Arg2);
end;

procedure CopyBuf(var B: tp_DBuffer; var OutBuf: tp_DBuffer);
var
  I: Integer;
begin
  OutBuf.Count := B.Count;
  for I := 0 to B.Count - 1 do
    OutBuf.Data[I] := B.Data[I];
end;

procedure tp_SortWithComparator(var B: tp_DBuffer;
  CmpKind: Integer; var OutBuf: tp_DBuffer);
var
  I, J: Integer;
  V: Double;
  ShouldShift: Boolean;
begin
  tp_FLastError := tp_FErrNone;
  CopyBuf(B, OutBuf);
  for I := 1 to OutBuf.Count - 1 do
  begin
    V := OutBuf.Data[I];
    J := I - 1;
    while J >= 0 do
    begin
      if CmpKind = tp_CmpDesc then
        ShouldShift := OutBuf.Data[J] < V
      else
        ShouldShift := OutBuf.Data[J] > V;
      if ShouldShift then
      begin
        OutBuf.Data[J + 1] := OutBuf.Data[J];
        Dec(J);
      end
      else
        Break;
    end;
    OutBuf.Data[J + 1] := V;
  end;
end;

function ApplyKey(KeyKind: Integer; X: Double): Double;
var
  R: Double;
begin
  case KeyKind of
    tp_KeyAbs: R := tp_Fabs(X);
    tp_KeyNeg: R := -X;
    tp_KeySquare: R := X * X;
    else R := X;
  end;
  ApplyKey := R;
end;

procedure tp_SortByKey(var B: tp_DBuffer; KeyKind: Integer;
  var OutBuf: tp_DBuffer);
var
  Keys: tp_DBuffer;
  I, J: Integer;
  V, KV: Double;
  Ok: Boolean;
begin
  tp_FLastError := tp_FErrNone;
  CopyBuf(B, OutBuf);
  Keys.Count := B.Count;
  for I := 0 to B.Count - 1 do
    Keys.Data[I] := ApplyKey(KeyKind, B.Data[I]);
  Ok := True;
  for I := 1 to OutBuf.Count - 1 do
  begin
    V := OutBuf.Data[I];
    KV := Keys.Data[I];
    J := I - 1;
    while (J >= 0) and (Keys.Data[J] > KV) do
    begin
      OutBuf.Data[J + 1] := OutBuf.Data[J];
      Keys.Data[J + 1] := Keys.Data[J];
      Dec(J);
    end;
    OutBuf.Data[J + 1] := V;
    Keys.Data[J + 1] := KV;
  end;
end;

function ApplyFunc(FuncKind: Integer; X: Double): Double;
var
  R: Double;
begin
  case FuncKind of
    tp_FnSquare: R := X * X;
    tp_FnNegate: R := -X;
    tp_FnDouble: R := 2.0 * X;
    else R := X;
  end;
  ApplyFunc := R;
end;

function KeyString(X: Double): string;
var
  Bytes: array[0..7] of Byte;
  S: string;
  I: Integer;
begin
  Move(X, Bytes, 8);
  S := '';
  for I := 0 to 7 do
    S := S + Chr(Bytes[I]);
  KeyString := S;
end;

function tp_LRUCreate(FuncKind: Integer; MaxSize: LongInt;
  var C: tp_LRUCache): Boolean;
begin
  tp_FLastError := tp_FErrNone;
  C.FuncKind := FuncKind;
  if MaxSize < 0 then
    C.MaxSize := 0
  else
    C.MaxSize := MaxSize;
  C.Unbounded := False;
  tp_MapInit(C.Map);
  C.OrderCount := 0;
  C.Hits := 0;
  C.Misses := 0;
  tp_LRUCreate := True;
end;

function tp_LRUCreateUnbounded(FuncKind: Integer;
  var C: tp_LRUCache): Boolean;
begin
  tp_LRUCreateUnbounded := tp_LRUCreate(FuncKind, 0, C);
  C.Unbounded := True;
end;

function tp_LRUCreateDefault(FuncKind: Integer;
  var C: tp_LRUCache): Boolean;
begin
  tp_LRUCreateDefault := tp_LRUCreate(FuncKind, 128, C);
end;

procedure CacheTouch(var C: tp_LRUCache; X: Double);
var
  I, J: Integer;
  Found: Boolean;
begin
  Found := False;
  for I := 0 to C.OrderCount - 1 do
    if C.Order[I] = X then
      Found := True;
  if not Found then
    Exit;
  for I := 0 to C.OrderCount - 1 do
    if C.Order[I] = X then
    begin
      for J := I to C.OrderCount - 2 do
        C.Order[J] := C.Order[J + 1];
      C.Order[C.OrderCount - 1] := X;
    end;
end;

procedure CacheEvictLRU(var C: tp_LRUCache);
var
  I: Integer;
begin
  tp_MapDelete(C.Map, KeyString(C.Order[0]));
  for I := 0 to C.OrderCount - 2 do
    C.Order[I] := C.Order[I + 1];
  Dec(C.OrderCount);
end;

function tp_LRUCall(var C: tp_LRUCache; X: Double): Double;
var
  V: Double;
  Found: Boolean;
begin
  tp_FLastError := tp_FErrNone;
  if (not C.Unbounded) and (C.MaxSize = 0) then
  begin
    Inc(C.Misses);
    tp_LRUCall := ApplyFunc(C.FuncKind, X);
    Exit;
  end;
  Found := tp_MapGet(C.Map, KeyString(X), V);
  if Found then
  begin
    Inc(C.Hits);
    CacheTouch(C, X);
    tp_LRUCall := V;
    Exit;
  end;
  Inc(C.Misses);
  V := ApplyFunc(C.FuncKind, X);
  tp_MapPut(C.Map, KeyString(X), V);
  if C.OrderCount < 256 then
  begin
    C.Order[C.OrderCount] := X;
    Inc(C.OrderCount);
  end;
  if (not C.Unbounded) and (C.OrderCount > C.MaxSize) then
    CacheEvictLRU(C);
  tp_LRUCall := V;
end;

procedure tp_LRUClear(var C: tp_LRUCache);
begin
  tp_MapClear(C.Map);
  C.OrderCount := 0;
  C.Hits := 0;
  C.Misses := 0;
end;

function tp_LRUHits(var C: tp_LRUCache): Int64;
begin
  tp_LRUHits := C.Hits;
end;

function tp_LRUMisses(var C: tp_LRUCache): Int64;
begin
  tp_LRUMisses := C.Misses;
end;

function tp_LRUSize(var C: tp_LRUCache): Integer;
begin
  tp_LRUSize := C.OrderCount;
end;

function tp_LRUMaxSize(var C: tp_LRUCache): LongInt;
var
  R: LongInt;
begin
  if C.Unbounded then
    R := -1
  else
    R := C.MaxSize;
  tp_LRUMaxSize := R;
end;

function tp_LRUIsUnbounded(var C: tp_LRUCache): Boolean;
begin
  tp_LRUIsUnbounded := C.Unbounded;
end;

end.
