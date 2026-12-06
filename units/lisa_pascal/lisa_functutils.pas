unit lisa_functutils;

{ lisa_functutils - Lisa Pascal (Clascal-era) dialect functools subset (M9).

  Down-port subset of units/fpc/FunctUtils/FunctUtils.pas
  (itself a port of CPython Lib/functools.py): reduce (+initial),
  partial as a record, stable sorts (comparator/key kinds as
  enums instead of function pointers — Turbo Pascal procedural
  types are not used in these down-ports), and an LRU cache for
  unary Double->Double functions over lisa_hashmap with
  bit-encoded Double keys (CPython 3.12 eviction/statistics
  semantics: negative maxsize disables, unbounded and default-128
  constructors, clear resets statistics). cached_property,
  singledispatch, total_ordering, wraps/partialmethod remain
  documented gaps, as in the FPC unit.

  Errors set lisa_FLastError: 1 = reduce of empty sequence,
  2 = capacity.

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_functutils (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC
  objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

uses lisa_mathx, lisa_hashmap;

const
  lisa_OpAdd = 0;
  lisa_OpMul = 1;
  lisa_OpMax = 2;
  lisa_OpMin = 3;
  lisa_OpPow = 4;

  lisa_CmpAsc = 0;
  lisa_CmpDesc = 1;

  lisa_KeyIdentity = 0;
  lisa_KeyAbs = 1;
  lisa_KeyNeg = 2;
  lisa_KeySquare = 3;

  lisa_FnIdentity = 0;
  lisa_FnSquare = 1;
  lisa_FnNegate = 2;
  lisa_FnDouble = 3;

  lisa_FErrNone = 0;
  lisa_FErrEmpty = 1;
  lisa_FErrCapacity = 2;

type
  lisa_PartialBinary = record
    OpKind: Integer;
    Arg1: Double;
    Arg2: Double;
    HasArg2: Boolean;
  end;

  lisa_LRUCache = record
    FuncKind: Integer;
    MaxSize: LongInt;
    Unbounded: Boolean;
    Map: lisa_Map;
    Order: array[0..255] of Double;
    OrderCount: Integer;
    Hits: Int64;
    Misses: Int64;
  end;

var
  lisa_FLastError: Integer;

function lisa_ApplyOp(OpKind: Integer; A: Double; B: Double): Double;
function lisa_Reduce(var B: lisa_DBuffer; OpKind: Integer): Double;
function lisa_ReduceInit(var B: lisa_DBuffer; OpKind: Integer;
  Initial: Double): Double;
procedure lisa_MakePartialBinary(OpKind: Integer; Arg1: Double;
  var P: lisa_PartialBinary);
procedure lisa_MakePartialBinary2(OpKind: Integer; Arg1: Double;
  Arg2: Double; var P: lisa_PartialBinary);
function lisa_CallPartialBinary(var P: lisa_PartialBinary): Double;
function lisa_CallPartialBinaryWith(var P: lisa_PartialBinary;
  Arg2: Double): Double;
procedure lisa_SortWithComparator(var B: lisa_DBuffer;
  CmpKind: Integer; var OutBuf: lisa_DBuffer);
procedure lisa_SortByKey(var B: lisa_DBuffer; KeyKind: Integer;
  var OutBuf: lisa_DBuffer);
function lisa_LRUCreate(FuncKind: Integer; MaxSize: LongInt;
  var C: lisa_LRUCache): Boolean;
function lisa_LRUCreateUnbounded(FuncKind: Integer;
  var C: lisa_LRUCache): Boolean;
function lisa_LRUCreateDefault(FuncKind: Integer;
  var C: lisa_LRUCache): Boolean;
function lisa_LRUCall(var C: lisa_LRUCache; X: Double): Double;
procedure lisa_LRUClear(var C: lisa_LRUCache);
function lisa_LRUHits(var C: lisa_LRUCache): Int64;
function lisa_LRUMisses(var C: lisa_LRUCache): Int64;
function lisa_LRUSize(var C: lisa_LRUCache): Integer;
function lisa_LRUMaxSize(var C: lisa_LRUCache): LongInt;
function lisa_LRUIsUnbounded(var C: lisa_LRUCache): Boolean;

implementation

function lisa_ApplyOp(OpKind: Integer; A: Double; B: Double): Double;
var
  R: Double;
begin
  case OpKind of
    lisa_OpMul: R := A * B;
    lisa_OpMax:
      if A > B then
        R := A
      else
        R := B;
    lisa_OpMin:
      if A < B then
        R := A
      else
        R := B;
    lisa_OpPow: R := lisa_Pow(A, B);
    else R := A + B;
  end;
  lisa_ApplyOp := R;
end;

function lisa_Reduce(var B: lisa_DBuffer; OpKind: Integer): Double;
var
  I: Integer;
  Acc: Double;
begin
  lisa_FLastError := lisa_FErrNone;
  lisa_Reduce := 0.0;
  if B.Count = 0 then
  begin
    lisa_FLastError := lisa_FErrEmpty;
    Exit;
  end;
  Acc := B.Data[0];
  for I := 1 to B.Count - 1 do
    Acc := lisa_ApplyOp(OpKind, Acc, B.Data[I]);
  lisa_Reduce := Acc;
end;

function lisa_ReduceInit(var B: lisa_DBuffer; OpKind: Integer;
  Initial: Double): Double;
var
  I: Integer;
  Acc: Double;
begin
  lisa_FLastError := lisa_FErrNone;
  Acc := Initial;
  for I := 0 to B.Count - 1 do
    Acc := lisa_ApplyOp(OpKind, Acc, B.Data[I]);
  lisa_ReduceInit := Acc;
end;

procedure lisa_MakePartialBinary(OpKind: Integer; Arg1: Double;
  var P: lisa_PartialBinary);
begin
  P.OpKind := OpKind;
  P.Arg1 := Arg1;
  P.Arg2 := 0.0;
  P.HasArg2 := False;
  lisa_FLastError := lisa_FErrNone;
end;

procedure lisa_MakePartialBinary2(OpKind: Integer; Arg1: Double;
  Arg2: Double; var P: lisa_PartialBinary);
begin
  lisa_MakePartialBinary(OpKind, Arg1, P);
  P.Arg2 := Arg2;
  P.HasArg2 := True;
end;

function lisa_CallPartialBinary(var P: lisa_PartialBinary): Double;
begin
  lisa_FLastError := lisa_FErrNone;
  if not P.HasArg2 then
  begin
    lisa_FLastError := lisa_FErrEmpty;
    lisa_CallPartialBinary := 0.0;
    Exit;
  end;
  lisa_CallPartialBinary := lisa_ApplyOp(P.OpKind, P.Arg1, P.Arg2);
end;

function lisa_CallPartialBinaryWith(var P: lisa_PartialBinary;
  Arg2: Double): Double;
begin
  lisa_FLastError := lisa_FErrNone;
  lisa_CallPartialBinaryWith := lisa_ApplyOp(P.OpKind, P.Arg1, Arg2);
end;

procedure CopyBuf(var B: lisa_DBuffer; var OutBuf: lisa_DBuffer);
var
  I: Integer;
begin
  OutBuf.Count := B.Count;
  for I := 0 to B.Count - 1 do
    OutBuf.Data[I] := B.Data[I];
end;

procedure lisa_SortWithComparator(var B: lisa_DBuffer;
  CmpKind: Integer; var OutBuf: lisa_DBuffer);
var
  I, J: Integer;
  V: Double;
  ShouldShift: Boolean;
begin
  lisa_FLastError := lisa_FErrNone;
  CopyBuf(B, OutBuf);
  for I := 1 to OutBuf.Count - 1 do
  begin
    V := OutBuf.Data[I];
    J := I - 1;
    while J >= 0 do
    begin
      if CmpKind = lisa_CmpDesc then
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
    lisa_KeyAbs: R := lisa_Fabs(X);
    lisa_KeyNeg: R := -X;
    lisa_KeySquare: R := X * X;
    else R := X;
  end;
  ApplyKey := R;
end;

procedure lisa_SortByKey(var B: lisa_DBuffer; KeyKind: Integer;
  var OutBuf: lisa_DBuffer);
var
  Keys: lisa_DBuffer;
  I, J: Integer;
  V, KV: Double;
  Ok: Boolean;
begin
  lisa_FLastError := lisa_FErrNone;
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
    lisa_FnSquare: R := X * X;
    lisa_FnNegate: R := -X;
    lisa_FnDouble: R := 2.0 * X;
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

function lisa_LRUCreate(FuncKind: Integer; MaxSize: LongInt;
  var C: lisa_LRUCache): Boolean;
begin
  lisa_FLastError := lisa_FErrNone;
  C.FuncKind := FuncKind;
  if MaxSize < 0 then
    C.MaxSize := 0
  else
    C.MaxSize := MaxSize;
  C.Unbounded := False;
  lisa_MapInit(C.Map);
  C.OrderCount := 0;
  C.Hits := 0;
  C.Misses := 0;
  lisa_LRUCreate := True;
end;

function lisa_LRUCreateUnbounded(FuncKind: Integer;
  var C: lisa_LRUCache): Boolean;
begin
  lisa_LRUCreateUnbounded := lisa_LRUCreate(FuncKind, 0, C);
  C.Unbounded := True;
end;

function lisa_LRUCreateDefault(FuncKind: Integer;
  var C: lisa_LRUCache): Boolean;
begin
  lisa_LRUCreateDefault := lisa_LRUCreate(FuncKind, 128, C);
end;

procedure CacheTouch(var C: lisa_LRUCache; X: Double);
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

procedure CacheEvictLRU(var C: lisa_LRUCache);
var
  I: Integer;
begin
  lisa_MapDelete(C.Map, KeyString(C.Order[0]));
  for I := 0 to C.OrderCount - 2 do
    C.Order[I] := C.Order[I + 1];
  Dec(C.OrderCount);
end;

function lisa_LRUCall(var C: lisa_LRUCache; X: Double): Double;
var
  V: Double;
  Found: Boolean;
begin
  lisa_FLastError := lisa_FErrNone;
  if (not C.Unbounded) and (C.MaxSize = 0) then
  begin
    Inc(C.Misses);
    lisa_LRUCall := ApplyFunc(C.FuncKind, X);
    Exit;
  end;
  Found := lisa_MapGet(C.Map, KeyString(X), V);
  if Found then
  begin
    Inc(C.Hits);
    CacheTouch(C, X);
    lisa_LRUCall := V;
    Exit;
  end;
  Inc(C.Misses);
  V := ApplyFunc(C.FuncKind, X);
  lisa_MapPut(C.Map, KeyString(X), V);
  if C.OrderCount < 256 then
  begin
    C.Order[C.OrderCount] := X;
    Inc(C.OrderCount);
  end;
  if (not C.Unbounded) and (C.OrderCount > C.MaxSize) then
    CacheEvictLRU(C);
  lisa_LRUCall := V;
end;

procedure lisa_LRUClear(var C: lisa_LRUCache);
begin
  lisa_MapClear(C.Map);
  C.OrderCount := 0;
  C.Hits := 0;
  C.Misses := 0;
end;

function lisa_LRUHits(var C: lisa_LRUCache): Int64;
begin
  lisa_LRUHits := C.Hits;
end;

function lisa_LRUMisses(var C: lisa_LRUCache): Int64;
begin
  lisa_LRUMisses := C.Misses;
end;

function lisa_LRUSize(var C: lisa_LRUCache): Integer;
begin
  lisa_LRUSize := C.OrderCount;
end;

function lisa_LRUMaxSize(var C: lisa_LRUCache): LongInt;
var
  R: LongInt;
begin
  if C.Unbounded then
    R := -1
  else
    R := C.MaxSize;
  lisa_LRUMaxSize := R;
end;

function lisa_LRUIsUnbounded(var C: lisa_LRUCache): Boolean;
begin
  lisa_LRUIsUnbounded := C.Unbounded;
end;

end.
