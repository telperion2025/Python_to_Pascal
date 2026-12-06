unit tp_iterutils;

{ tp_iterutils - Turbo Pascal dialect itertools subset (M9).

  Down-port subset of units/fpc/IterUtils/IterUtils.pas (itself a
  port of CPython Modules/_itertoolsmodule.c, 3.12 branch SHA
  40533a4) to bounded 256-element buffers. Eager results replace
  lazy iterators, as in the FPC unit. Predicates and accumulate
  functions are kind enums instead of function pointers (Turbo
  Pascal procedural types are not used in these down-ports):
    pred kinds: 0 = truthy (nonzero), 1 = is negative, 2 = is
    positive, 3 = is zero
    op kinds:   0 = add, 1 = multiply, 2 = max, 3 = min

  Errors set tp_LastError:
    0 = no error
    1 = negative count / repeat / take count
    2 = islice indices must be positive
    3 = batched(): incomplete batch (strict only)
    4 = buffer overflow (more than 256 results)

  Deferred in this subset: combinations / permutations / product /
  tee / groupby / starmap (see the FPC IterUtils unit).

  Verified here by compiling and running with FPC in tp mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode tp}

interface

const
  tp_MaxItems = 256;
  tp_ErrNone = 0;
  tp_ErrNegativeCount = 1;
  tp_ErrIslice = 2;
  tp_ErrIncompleteBatch = 3;
  tp_ErrOverflow = 4;

  tp_PredTruthy = 0;
  tp_PredNegative = 1;
  tp_PredPositive = 2;
  tp_PredZero = 3;

  tp_OpAdd = 0;
  tp_OpMul = 1;
  tp_OpMax = 2;
  tp_OpMin = 3;

type
  tp_Buffer = record
    Data: array[0..tp_MaxItems - 1] of Double;
    Count: Integer;
  end;

  tp_BatchList = record
    Batches: array[0..63] of tp_Buffer;
    Count: Integer;
  end;

var
  tp_LastError: Integer;

procedure tp_BufferInit(var B: tp_Buffer);
function tp_BufferAppend(var B: tp_Buffer; V: Double): Boolean;

procedure tp_CountN(Start: Double; Step: Double; N: Integer;
  var OutBuf: tp_Buffer);
procedure tp_CycleN(var A: tp_Buffer; N: Integer;
  var OutBuf: tp_Buffer);
procedure tp_RepeatValue(X: Double; Times: Integer;
  var OutBuf: tp_Buffer);
procedure tp_Accumulate(var A: tp_Buffer; OpKind: Integer;
  var OutBuf: tp_Buffer);
procedure tp_AccumulateInit(var A: tp_Buffer; OpKind: Integer;
  Initial: Double; var OutBuf: tp_Buffer);
procedure tp_Chain2(var A: tp_Buffer; var B: tp_Buffer;
  var OutBuf: tp_Buffer);
procedure tp_Compress(var Data: tp_Buffer; var Selectors: tp_Buffer;
  var OutBuf: tp_Buffer);
procedure tp_DropWhile(PredKind: Integer; var A: tp_Buffer;
  var OutBuf: tp_Buffer);
procedure tp_TakeWhile(PredKind: Integer; var A: tp_Buffer;
  var OutBuf: tp_Buffer);
procedure tp_FilterFalse(PredKind: Integer; var A: tp_Buffer;
  var OutBuf: tp_Buffer);
procedure tp_IsliceRange(var A: tp_Buffer; Start: Integer;
  Stop: Integer; Step: Integer; var OutBuf: tp_Buffer);
procedure tp_Pairwise(var A: tp_Buffer;
  var OutList: tp_BatchList);
procedure tp_Batched(var A: tp_Buffer; N: Integer;
  Strict: Boolean; var OutList: tp_BatchList);
procedure tp_ZipLongest2(var A: tp_Buffer; var B: tp_Buffer;
  Fill: Double; var OutList: tp_BatchList);

implementation

function ApplyPred(PredKind: Integer; X: Double): Boolean;
var
  Res: Boolean;
begin
  case PredKind of
    tp_PredNegative: Res := X < 0.0;
    tp_PredPositive: Res := X > 0.0;
    tp_PredZero: Res := X = 0.0;
    else Res := X <> 0.0;
  end;
  ApplyPred := Res;
end;

function ApplyOp(OpKind: Integer; A: Double; B: Double): Double;
var
  Res: Double;
begin
  case OpKind of
    tp_OpMul: Res := A * B;
    tp_OpMax:
      if A > B then
        Res := A
      else
        Res := B;
    tp_OpMin:
      if A < B then
        Res := A
      else
        Res := B;
    else
      Res := A + B;
  end;
  ApplyOp := Res;
end;

procedure tp_BufferInit(var B: tp_Buffer);
begin
  B.Count := 0;
end;

function tp_BufferAppend(var B: tp_Buffer; V: Double): Boolean;
begin
  tp_LastError := tp_ErrNone;
  if B.Count >= tp_MaxItems then
  begin
    tp_LastError := tp_ErrOverflow;
    tp_BufferAppend := False;
  end
  else
  begin
    B.Data[B.Count] := V;
    B.Count := B.Count + 1;
    tp_BufferAppend := True;
  end;
end;

procedure tp_CountN(Start: Double; Step: Double; N: Integer;
  var OutBuf: tp_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  tp_BufferInit(OutBuf);
  tp_LastError := tp_ErrNone;
  if N < 0 then
  begin
    tp_LastError := tp_ErrNegativeCount;
    Exit;
  end;
  for I := 1 to N do
  begin
    Ok := tp_BufferAppend(OutBuf, Start + (I - 1) * Step);
    if not Ok then
      Exit;
  end;
end;

procedure tp_CycleN(var A: tp_Buffer; N: Integer;
  var OutBuf: tp_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  tp_BufferInit(OutBuf);
  tp_LastError := tp_ErrNone;
  if N < 0 then
  begin
    tp_LastError := tp_ErrNegativeCount;
    Exit;
  end;
  if A.Count = 0 then
    Exit;
  for I := 1 to N do
  begin
    Ok := tp_BufferAppend(OutBuf, A.Data[(I - 1) mod A.Count]);
    if not Ok then
      Exit;
  end;
end;

procedure tp_RepeatValue(X: Double; Times: Integer;
  var OutBuf: tp_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  tp_BufferInit(OutBuf);
  tp_LastError := tp_ErrNone;
  if Times < 0 then
  begin
    tp_LastError := tp_ErrNegativeCount;
    Exit;
  end;
  for I := 1 to Times do
  begin
    Ok := tp_BufferAppend(OutBuf, X);
    if not Ok then
      Exit;
  end;
end;

procedure AccumulateCore(var A: tp_Buffer; OpKind: Integer;
  HasInitial: Boolean; Initial: Double; var OutBuf: tp_Buffer);
var
  I: Integer;
  Acc: Double;
  Ok: Boolean;
begin
  tp_BufferInit(OutBuf);
  tp_LastError := tp_ErrNone;
  if HasInitial then
  begin
    Acc := Initial;
    Ok := tp_BufferAppend(OutBuf, Acc);
    if not Ok then
      Exit;
    for I := 0 to A.Count - 1 do
    begin
      Acc := ApplyOp(OpKind, Acc, A.Data[I]);
      Ok := tp_BufferAppend(OutBuf, Acc);
      if not Ok then
        Exit;
    end;
  end
  else if A.Count > 0 then
  begin
    Acc := A.Data[0];
    Ok := tp_BufferAppend(OutBuf, Acc);
    if not Ok then
      Exit;
    for I := 1 to A.Count - 1 do
    begin
      Acc := ApplyOp(OpKind, Acc, A.Data[I]);
      Ok := tp_BufferAppend(OutBuf, Acc);
      if not Ok then
        Exit;
    end;
  end;
end;

procedure tp_Accumulate(var A: tp_Buffer; OpKind: Integer;
  var OutBuf: tp_Buffer);
begin
  AccumulateCore(A, OpKind, False, 0.0, OutBuf);
end;

procedure tp_AccumulateInit(var A: tp_Buffer; OpKind: Integer;
  Initial: Double; var OutBuf: tp_Buffer);
begin
  AccumulateCore(A, OpKind, True, Initial, OutBuf);
end;

procedure tp_Chain2(var A: tp_Buffer; var B: tp_Buffer;
  var OutBuf: tp_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  tp_BufferInit(OutBuf);
  tp_LastError := tp_ErrNone;
  for I := 0 to A.Count - 1 do
  begin
    Ok := tp_BufferAppend(OutBuf, A.Data[I]);
    if not Ok then
      Exit;
  end;
  for I := 0 to B.Count - 1 do
  begin
    Ok := tp_BufferAppend(OutBuf, B.Data[I]);
    if not Ok then
      Exit;
  end;
end;

procedure tp_Compress(var Data: tp_Buffer; var Selectors: tp_Buffer;
  var OutBuf: tp_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  tp_BufferInit(OutBuf);
  tp_LastError := tp_ErrNone;
  for I := 0 to Data.Count - 1 do
    if I < Selectors.Count then
    begin
      if Selectors.Data[I] <> 0.0 then
      begin
        Ok := tp_BufferAppend(OutBuf, Data.Data[I]);
        if not Ok then
          Exit;
      end;
    end;
end;

procedure tp_DropWhile(PredKind: Integer; var A: tp_Buffer;
  var OutBuf: tp_Buffer);
var
  I: Integer;
  Dropping: Boolean;
  Ok: Boolean;
begin
  tp_BufferInit(OutBuf);
  tp_LastError := tp_ErrNone;
  Dropping := True;
  for I := 0 to A.Count - 1 do
    if Dropping and ApplyPred(PredKind, A.Data[I]) then
    begin
      { skip while dropping }
    end
    else
    begin
      Dropping := False;
      Ok := tp_BufferAppend(OutBuf, A.Data[I]);
      if not Ok then
        Exit;
    end;
end;

procedure tp_TakeWhile(PredKind: Integer; var A: tp_Buffer;
  var OutBuf: tp_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  tp_BufferInit(OutBuf);
  tp_LastError := tp_ErrNone;
  I := 0;
  while (I < A.Count) and ApplyPred(PredKind, A.Data[I]) do
  begin
    Ok := tp_BufferAppend(OutBuf, A.Data[I]);
    if not Ok then
      Exit;
    Inc(I);
  end;
end;

procedure tp_FilterFalse(PredKind: Integer; var A: tp_Buffer;
  var OutBuf: tp_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  tp_BufferInit(OutBuf);
  tp_LastError := tp_ErrNone;
  for I := 0 to A.Count - 1 do
    if not ApplyPred(PredKind, A.Data[I]) then
    begin
      Ok := tp_BufferAppend(OutBuf, A.Data[I]);
      if not Ok then
        Exit;
    end;
end;

procedure tp_IsliceRange(var A: tp_Buffer; Start: Integer;
  Stop: Integer; Step: Integer; var OutBuf: tp_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  tp_BufferInit(OutBuf);
  tp_LastError := tp_ErrNone;
  Ok := True;
  if (Start < 0) or (Stop < 0) or (Step <= 0) then
  begin
    tp_LastError := tp_ErrIslice;
    Exit;
  end;
  I := Start;
  while I < Stop do
  begin
    if I < A.Count then
      Ok := tp_BufferAppend(OutBuf, A.Data[I]);
    if not Ok then
      Exit;
    Inc(I, Step);
  end;
end;

procedure tp_Pairwise(var A: tp_Buffer;
  var OutList: tp_BatchList);
var
  I: Integer;
  Ok: Boolean;
begin
  OutList.Count := 0;
  tp_LastError := tp_ErrNone;
  for I := 0 to A.Count - 2 do
  begin
    if OutList.Count > 63 then
    begin
      tp_LastError := tp_ErrOverflow;
      Exit;
    end;
    tp_BufferInit(OutList.Batches[OutList.Count]);
    Ok := tp_BufferAppend(OutList.Batches[OutList.Count], A.Data[I]);
    Ok := tp_BufferAppend(OutList.Batches[OutList.Count],
      A.Data[I + 1]) and Ok;
    if not Ok then
      Exit;
    Inc(OutList.Count);
  end;
end;

procedure tp_Batched(var A: tp_Buffer; N: Integer;
  Strict: Boolean; var OutList: tp_BatchList);
var
  I, J: Integer;
  Ok: Boolean;
begin
  OutList.Count := 0;
  tp_LastError := tp_ErrNone;
  if N <= 0 then
  begin
    tp_LastError := tp_ErrNegativeCount;
    Exit;
  end;
  I := 0;
  while I < A.Count do
  begin
    if OutList.Count > 63 then
    begin
      tp_LastError := tp_ErrOverflow;
      Exit;
    end;
    tp_BufferInit(OutList.Batches[OutList.Count]);
    J := 0;
    while (J < N) and (I < A.Count) do
    begin
      Ok := tp_BufferAppend(OutList.Batches[OutList.Count],
        A.Data[I]);
      if not Ok then
        Exit;
      Inc(I);
      Inc(J);
    end;
    Inc(OutList.Count);
    if Strict and (J < N) then
    begin
      tp_LastError := tp_ErrIncompleteBatch;
      Exit;
    end;
  end;
end;

procedure tp_ZipLongest2(var A: tp_Buffer; var B: tp_Buffer;
  Fill: Double; var OutList: tp_BatchList);
var
  I, N, Idx: Integer;
  Ok: Boolean;
begin
  OutList.Count := 0;
  tp_LastError := tp_ErrNone;
  if A.Count >= B.Count then
    N := A.Count
  else
    N := B.Count;
  for I := 0 to N - 1 do
  begin
    Idx := OutList.Count;
    if Idx > 63 then
    begin
      tp_LastError := tp_ErrOverflow;
      Exit;
    end;
    tp_BufferInit(OutList.Batches[Idx]);
    if I < A.Count then
      Ok := tp_BufferAppend(OutList.Batches[Idx], A.Data[I])
    else
      Ok := tp_BufferAppend(OutList.Batches[Idx], Fill);
    if I < B.Count then
      Ok := tp_BufferAppend(OutList.Batches[Idx], B.Data[I]) and Ok
    else
      Ok := tp_BufferAppend(OutList.Batches[Idx], Fill) and Ok;
    if not Ok then
      Exit;
    Inc(OutList.Count);
  end;
end;

end.
