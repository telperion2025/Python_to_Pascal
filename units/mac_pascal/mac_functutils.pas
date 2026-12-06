unit mac_functutils;

{ mac_functutils - Macintosh Pascal dialect functools subset (M9).

  Down-port subset of units/fpc/FunctUtils/FunctUtils.pas
  (itself a port of CPython Lib/functools.py): reduce (+initial),
  partial as a record, stable sorts (comparator/key kinds as
  enums instead of function pointers — Turbo Pascal procedural
  types are not used in these down-ports), and an LRU cache for
  unary Double->Double functions over mac_hashmap with
  bit-encoded Double keys (CPython 3.12 eviction/statistics
  semantics: negative maxsize disables, unbounded and default-128
  constructors, clear resets statistics). cached_property,
  singledispatch, total_ordering, wraps/partialmethod remain
  documented gaps, as in the FPC unit.

  Errors set mac_FLastError: 1 = reduce of empty sequence,
  2 = capacity.

  Verified here by compiling and running with FPC in macpas mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode macpas}

interface

uses mac_mathx, mac_hashmap;

const
  mac_OpAdd = 0;
  mac_OpMul = 1;
  mac_OpMax = 2;
  mac_OpMin = 3;
  mac_OpPow = 4;

  mac_CmpAsc = 0;
  mac_CmpDesc = 1;

  mac_KeyIdentity = 0;
  mac_KeyAbs = 1;
  mac_KeyNeg = 2;
  mac_KeySquare = 3;

  mac_FnIdentity = 0;
  mac_FnSquare = 1;
  mac_FnNegate = 2;
  mac_FnDouble = 3;

  mac_FErrNone = 0;
  mac_FErrEmpty = 1;
  mac_FErrCapacity = 2;

type
  mac_PartialBinary = record
    OpKind: Integer;
    Arg1: Double;
    Arg2: Double;
    HasArg2: Boolean;
  end;

  mac_LRUCache = record
    FuncKind: Integer;
    MaxSize: LongInt;
    Unbounded: Boolean;
    Map: mac_Map;
    Order: array[0..255] of Double;
    OrderCount: Integer;
    Hits: Int64;
    Misses: Int64;
  end;

var
  mac_FLastError: Integer;

function mac_ApplyOp(OpKind: Integer; A: Double; B: Double): Double;
function mac_Reduce(var B: mac_DBuffer; OpKind: Integer): Double;
function mac_ReduceInit(var B: mac_DBuffer; OpKind: Integer;
  Initial: Double): Double;
procedure mac_MakePartialBinary(OpKind: Integer; Arg1: Double;
  var P: mac_PartialBinary);
procedure mac_MakePartialBinary2(OpKind: Integer; Arg1: Double;
  Arg2: Double; var P: mac_PartialBinary);
function mac_CallPartialBinary(var P: mac_PartialBinary): Double;
function mac_CallPartialBinaryWith(var P: mac_PartialBinary;
  Arg2: Double): Double;
procedure mac_SortWithComparator(var B: mac_DBuffer;
  CmpKind: Integer; var OutBuf: mac_DBuffer);
procedure mac_SortByKey(var B: mac_DBuffer; KeyKind: Integer;
  var OutBuf: mac_DBuffer);
function mac_LRUCreate(FuncKind: Integer; MaxSize: LongInt;
  var C: mac_LRUCache): Boolean;
function mac_LRUCreateUnbounded(FuncKind: Integer;
  var C: mac_LRUCache): Boolean;
function mac_LRUCreateDefault(FuncKind: Integer;
  var C: mac_LRUCache): Boolean;
function mac_LRUCall(var C: mac_LRUCache; X: Double): Double;
procedure mac_LRUClear(var C: mac_LRUCache);
function mac_LRUHits(var C: mac_LRUCache): Int64;
function mac_LRUMisses(var C: mac_LRUCache): Int64;
function mac_LRUSize(var C: mac_LRUCache): Integer;
function mac_LRUMaxSize(var C: mac_LRUCache): LongInt;
function mac_LRUIsUnbounded(var C: mac_LRUCache): Boolean;

implementation

function mac_ApplyOp(OpKind: Integer; A: Double; B: Double): Double;
var
  R: Double;
begin
  case OpKind of
    mac_OpMul: R := A * B;
    mac_OpMax:
      if A > B then
        R := A
      else
        R := B;
    mac_OpMin:
      if A < B then
        R := A
      else
        R := B;
    mac_OpPow: R := mac_Pow(A, B);
    else R := A + B;
  end;
  mac_ApplyOp := R;
end;

function mac_Reduce(var B: mac_DBuffer; OpKind: Integer): Double;
var
  I: Integer;
  Acc: Double;
begin
  mac_FLastError := mac_FErrNone;
  mac_Reduce := 0.0;
  if B.Count = 0 then
  begin
    mac_FLastError := mac_FErrEmpty;
    Exit;
  end;
  Acc := B.Data[0];
  for I := 1 to B.Count - 1 do
    Acc := mac_ApplyOp(OpKind, Acc, B.Data[I]);
  mac_Reduce := Acc;
end;

function mac_ReduceInit(var B: mac_DBuffer; OpKind: Integer;
  Initial: Double): Double;
var
  I: Integer;
  Acc: Double;
begin
  mac_FLastError := mac_FErrNone;
  Acc := Initial;
  for I := 0 to B.Count - 1 do
    Acc := mac_ApplyOp(OpKind, Acc, B.Data[I]);
  mac_ReduceInit := Acc;
end;

procedure mac_MakePartialBinary(OpKind: Integer; Arg1: Double;
  var P: mac_PartialBinary);
begin
  P.OpKind := OpKind;
  P.Arg1 := Arg1;
  P.Arg2 := 0.0;
  P.HasArg2 := False;
  mac_FLastError := mac_FErrNone;
end;

procedure mac_MakePartialBinary2(OpKind: Integer; Arg1: Double;
  Arg2: Double; var P: mac_PartialBinary);
begin
  mac_MakePartialBinary(OpKind, Arg1, P);
  P.Arg2 := Arg2;
  P.HasArg2 := True;
end;

function mac_CallPartialBinary(var P: mac_PartialBinary): Double;
begin
  mac_FLastError := mac_FErrNone;
  if not P.HasArg2 then
  begin
    mac_FLastError := mac_FErrEmpty;
    mac_CallPartialBinary := 0.0;
    Exit;
  end;
  mac_CallPartialBinary := mac_ApplyOp(P.OpKind, P.Arg1, P.Arg2);
end;

function mac_CallPartialBinaryWith(var P: mac_PartialBinary;
  Arg2: Double): Double;
begin
  mac_FLastError := mac_FErrNone;
  mac_CallPartialBinaryWith := mac_ApplyOp(P.OpKind, P.Arg1, Arg2);
end;

procedure CopyBuf(var B: mac_DBuffer; var OutBuf: mac_DBuffer);
var
  I: Integer;
begin
  OutBuf.Count := B.Count;
  for I := 0 to B.Count - 1 do
    OutBuf.Data[I] := B.Data[I];
end;

procedure mac_SortWithComparator(var B: mac_DBuffer;
  CmpKind: Integer; var OutBuf: mac_DBuffer);
var
  I, J: Integer;
  V: Double;
  ShouldShift: Boolean;
begin
  mac_FLastError := mac_FErrNone;
  CopyBuf(B, OutBuf);
  for I := 1 to OutBuf.Count - 1 do
  begin
    V := OutBuf.Data[I];
    J := I - 1;
    while J >= 0 do
    begin
      if CmpKind = mac_CmpDesc then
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
    mac_KeyAbs: R := mac_Fabs(X);
    mac_KeyNeg: R := -X;
    mac_KeySquare: R := X * X;
    else R := X;
  end;
  ApplyKey := R;
end;

procedure mac_SortByKey(var B: mac_DBuffer; KeyKind: Integer;
  var OutBuf: mac_DBuffer);
var
  Keys: mac_DBuffer;
  I, J: Integer;
  V, KV: Double;
  Ok: Boolean;
begin
  mac_FLastError := mac_FErrNone;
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
    mac_FnSquare: R := X * X;
    mac_FnNegate: R := -X;
    mac_FnDouble: R := 2.0 * X;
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

function mac_LRUCreate(FuncKind: Integer; MaxSize: LongInt;
  var C: mac_LRUCache): Boolean;
begin
  mac_FLastError := mac_FErrNone;
  C.FuncKind := FuncKind;
  if MaxSize < 0 then
    C.MaxSize := 0
  else
    C.MaxSize := MaxSize;
  C.Unbounded := False;
  mac_MapInit(C.Map);
  C.OrderCount := 0;
  C.Hits := 0;
  C.Misses := 0;
  mac_LRUCreate := True;
end;

function mac_LRUCreateUnbounded(FuncKind: Integer;
  var C: mac_LRUCache): Boolean;
begin
  mac_LRUCreateUnbounded := mac_LRUCreate(FuncKind, 0, C);
  C.Unbounded := True;
end;

function mac_LRUCreateDefault(FuncKind: Integer;
  var C: mac_LRUCache): Boolean;
begin
  mac_LRUCreateDefault := mac_LRUCreate(FuncKind, 128, C);
end;

procedure CacheTouch(var C: mac_LRUCache; X: Double);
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

procedure CacheEvictLRU(var C: mac_LRUCache);
var
  I: Integer;
begin
  mac_MapDelete(C.Map, KeyString(C.Order[0]));
  for I := 0 to C.OrderCount - 2 do
    C.Order[I] := C.Order[I + 1];
  Dec(C.OrderCount);
end;

function mac_LRUCall(var C: mac_LRUCache; X: Double): Double;
var
  V: Double;
  Found: Boolean;
begin
  mac_FLastError := mac_FErrNone;
  if (not C.Unbounded) and (C.MaxSize = 0) then
  begin
    Inc(C.Misses);
    mac_LRUCall := ApplyFunc(C.FuncKind, X);
    Exit;
  end;
  Found := mac_MapGet(C.Map, KeyString(X), V);
  if Found then
  begin
    Inc(C.Hits);
    CacheTouch(C, X);
    mac_LRUCall := V;
    Exit;
  end;
  Inc(C.Misses);
  V := ApplyFunc(C.FuncKind, X);
  mac_MapPut(C.Map, KeyString(X), V);
  if C.OrderCount < 256 then
  begin
    C.Order[C.OrderCount] := X;
    Inc(C.OrderCount);
  end;
  if (not C.Unbounded) and (C.OrderCount > C.MaxSize) then
    CacheEvictLRU(C);
  mac_LRUCall := V;
end;

procedure mac_LRUClear(var C: mac_LRUCache);
begin
  mac_MapClear(C.Map);
  C.OrderCount := 0;
  C.Hits := 0;
  C.Misses := 0;
end;

function mac_LRUHits(var C: mac_LRUCache): Int64;
begin
  mac_LRUHits := C.Hits;
end;

function mac_LRUMisses(var C: mac_LRUCache): Int64;
begin
  mac_LRUMisses := C.Misses;
end;

function mac_LRUSize(var C: mac_LRUCache): Integer;
begin
  mac_LRUSize := C.OrderCount;
end;

function mac_LRUMaxSize(var C: mac_LRUCache): LongInt;
var
  R: LongInt;
begin
  if C.Unbounded then
    R := -1
  else
    R := C.MaxSize;
  mac_LRUMaxSize := R;
end;

function mac_LRUIsUnbounded(var C: mac_LRUCache): Boolean;
begin
  mac_LRUIsUnbounded := C.Unbounded;
end;

end.
