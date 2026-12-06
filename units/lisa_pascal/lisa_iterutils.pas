unit lisa_iterutils;

{ lisa_iterutils - Lisa Pascal (Clascal-era) dialect itertools subset (M9).

  Down-port subset of units/fpc/IterUtils/IterUtils.pas (itself a
  port of CPython Modules/_itertoolsmodule.c, 3.12 branch SHA
  40533a4) to bounded 256-element buffers. Eager results replace
  lazy iterators, as in the FPC unit. Predicates and accumulate
  functions are kind enums instead of function pointers (Turbo
  Pascal procedural types are not used in these down-ports):
    pred kinds: 0 = truthy (nonzero), 1 = is negative, 2 = is
    positive, 3 = is zero
    op kinds:   0 = add, 1 = multiply, 2 = max, 3 = min

  Errors set lisa_LastError:
    0 = no error
    1 = negative count / repeat / take count
    2 = islice indices must be positive
    3 = batched(): incomplete batch (strict only)
    4 = buffer overflow (more than 256 results)

  Deferred in this subset: combinations / permutations / product /
  tee / groupby / starmap (see the FPC IterUtils unit).

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_iterutils (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC
  objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

const
  lisa_MaxItems = 256;
  lisa_ErrNone = 0;
  lisa_ErrNegativeCount = 1;
  lisa_ErrIslice = 2;
  lisa_ErrIncompleteBatch = 3;
  lisa_ErrOverflow = 4;

  lisa_PredTruthy = 0;
  lisa_PredNegative = 1;
  lisa_PredPositive = 2;
  lisa_PredZero = 3;

  lisa_OpAdd = 0;
  lisa_OpMul = 1;
  lisa_OpMax = 2;
  lisa_OpMin = 3;

type
  lisa_Buffer = record
    Data: array[0..lisa_MaxItems - 1] of Double;
    Count: Integer;
  end;

  lisa_BatchList = record
    Batches: array[0..63] of lisa_Buffer;
    Count: Integer;
  end;

var
  lisa_LastError: Integer;

procedure lisa_BufferInit(var B: lisa_Buffer);
function lisa_BufferAppend(var B: lisa_Buffer; V: Double): Boolean;

procedure lisa_CountN(Start: Double; Step: Double; N: Integer;
  var OutBuf: lisa_Buffer);
procedure lisa_CycleN(var A: lisa_Buffer; N: Integer;
  var OutBuf: lisa_Buffer);
procedure lisa_RepeatValue(X: Double; Times: Integer;
  var OutBuf: lisa_Buffer);
procedure lisa_Accumulate(var A: lisa_Buffer; OpKind: Integer;
  var OutBuf: lisa_Buffer);
procedure lisa_AccumulateInit(var A: lisa_Buffer; OpKind: Integer;
  Initial: Double; var OutBuf: lisa_Buffer);
procedure lisa_Chain2(var A: lisa_Buffer; var B: lisa_Buffer;
  var OutBuf: lisa_Buffer);
procedure lisa_Compress(var Data: lisa_Buffer; var Selectors: lisa_Buffer;
  var OutBuf: lisa_Buffer);
procedure lisa_DropWhile(PredKind: Integer; var A: lisa_Buffer;
  var OutBuf: lisa_Buffer);
procedure lisa_TakeWhile(PredKind: Integer; var A: lisa_Buffer;
  var OutBuf: lisa_Buffer);
procedure lisa_FilterFalse(PredKind: Integer; var A: lisa_Buffer;
  var OutBuf: lisa_Buffer);
procedure lisa_IsliceRange(var A: lisa_Buffer; Start: Integer;
  Stop: Integer; Step: Integer; var OutBuf: lisa_Buffer);
procedure lisa_Pairwise(var A: lisa_Buffer;
  var OutList: lisa_BatchList);
procedure lisa_Batched(var A: lisa_Buffer; N: Integer;
  Strict: Boolean; var OutList: lisa_BatchList);
procedure lisa_ZipLongest2(var A: lisa_Buffer; var B: lisa_Buffer;
  Fill: Double; var OutList: lisa_BatchList);

implementation

function ApplyPred(PredKind: Integer; X: Double): Boolean;
var
  Res: Boolean;
begin
  case PredKind of
    lisa_PredNegative: Res := X < 0.0;
    lisa_PredPositive: Res := X > 0.0;
    lisa_PredZero: Res := X = 0.0;
    else Res := X <> 0.0;
  end;
  ApplyPred := Res;
end;

function ApplyOp(OpKind: Integer; A: Double; B: Double): Double;
var
  Res: Double;
begin
  case OpKind of
    lisa_OpMul: Res := A * B;
    lisa_OpMax:
      if A > B then
        Res := A
      else
        Res := B;
    lisa_OpMin:
      if A < B then
        Res := A
      else
        Res := B;
    else
      Res := A + B;
  end;
  ApplyOp := Res;
end;

procedure lisa_BufferInit(var B: lisa_Buffer);
begin
  B.Count := 0;
end;

function lisa_BufferAppend(var B: lisa_Buffer; V: Double): Boolean;
begin
  lisa_LastError := lisa_ErrNone;
  if B.Count >= lisa_MaxItems then
  begin
    lisa_LastError := lisa_ErrOverflow;
    lisa_BufferAppend := False;
  end
  else
  begin
    B.Data[B.Count] := V;
    B.Count := B.Count + 1;
    lisa_BufferAppend := True;
  end;
end;

procedure lisa_CountN(Start: Double; Step: Double; N: Integer;
  var OutBuf: lisa_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  lisa_BufferInit(OutBuf);
  lisa_LastError := lisa_ErrNone;
  if N < 0 then
  begin
    lisa_LastError := lisa_ErrNegativeCount;
    Exit;
  end;
  for I := 1 to N do
  begin
    Ok := lisa_BufferAppend(OutBuf, Start + (I - 1) * Step);
    if not Ok then
      Exit;
  end;
end;

procedure lisa_CycleN(var A: lisa_Buffer; N: Integer;
  var OutBuf: lisa_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  lisa_BufferInit(OutBuf);
  lisa_LastError := lisa_ErrNone;
  if N < 0 then
  begin
    lisa_LastError := lisa_ErrNegativeCount;
    Exit;
  end;
  if A.Count = 0 then
    Exit;
  for I := 1 to N do
  begin
    Ok := lisa_BufferAppend(OutBuf, A.Data[(I - 1) mod A.Count]);
    if not Ok then
      Exit;
  end;
end;

procedure lisa_RepeatValue(X: Double; Times: Integer;
  var OutBuf: lisa_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  lisa_BufferInit(OutBuf);
  lisa_LastError := lisa_ErrNone;
  if Times < 0 then
  begin
    lisa_LastError := lisa_ErrNegativeCount;
    Exit;
  end;
  for I := 1 to Times do
  begin
    Ok := lisa_BufferAppend(OutBuf, X);
    if not Ok then
      Exit;
  end;
end;

procedure AccumulateCore(var A: lisa_Buffer; OpKind: Integer;
  HasInitial: Boolean; Initial: Double; var OutBuf: lisa_Buffer);
var
  I: Integer;
  Acc: Double;
  Ok: Boolean;
begin
  lisa_BufferInit(OutBuf);
  lisa_LastError := lisa_ErrNone;
  if HasInitial then
  begin
    Acc := Initial;
    Ok := lisa_BufferAppend(OutBuf, Acc);
    if not Ok then
      Exit;
    for I := 0 to A.Count - 1 do
    begin
      Acc := ApplyOp(OpKind, Acc, A.Data[I]);
      Ok := lisa_BufferAppend(OutBuf, Acc);
      if not Ok then
        Exit;
    end;
  end
  else if A.Count > 0 then
  begin
    Acc := A.Data[0];
    Ok := lisa_BufferAppend(OutBuf, Acc);
    if not Ok then
      Exit;
    for I := 1 to A.Count - 1 do
    begin
      Acc := ApplyOp(OpKind, Acc, A.Data[I]);
      Ok := lisa_BufferAppend(OutBuf, Acc);
      if not Ok then
        Exit;
    end;
  end;
end;

procedure lisa_Accumulate(var A: lisa_Buffer; OpKind: Integer;
  var OutBuf: lisa_Buffer);
begin
  AccumulateCore(A, OpKind, False, 0.0, OutBuf);
end;

procedure lisa_AccumulateInit(var A: lisa_Buffer; OpKind: Integer;
  Initial: Double; var OutBuf: lisa_Buffer);
begin
  AccumulateCore(A, OpKind, True, Initial, OutBuf);
end;

procedure lisa_Chain2(var A: lisa_Buffer; var B: lisa_Buffer;
  var OutBuf: lisa_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  lisa_BufferInit(OutBuf);
  lisa_LastError := lisa_ErrNone;
  for I := 0 to A.Count - 1 do
  begin
    Ok := lisa_BufferAppend(OutBuf, A.Data[I]);
    if not Ok then
      Exit;
  end;
  for I := 0 to B.Count - 1 do
  begin
    Ok := lisa_BufferAppend(OutBuf, B.Data[I]);
    if not Ok then
      Exit;
  end;
end;

procedure lisa_Compress(var Data: lisa_Buffer; var Selectors: lisa_Buffer;
  var OutBuf: lisa_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  lisa_BufferInit(OutBuf);
  lisa_LastError := lisa_ErrNone;
  for I := 0 to Data.Count - 1 do
    if I < Selectors.Count then
    begin
      if Selectors.Data[I] <> 0.0 then
      begin
        Ok := lisa_BufferAppend(OutBuf, Data.Data[I]);
        if not Ok then
          Exit;
      end;
    end;
end;

procedure lisa_DropWhile(PredKind: Integer; var A: lisa_Buffer;
  var OutBuf: lisa_Buffer);
var
  I: Integer;
  Dropping: Boolean;
  Ok: Boolean;
begin
  lisa_BufferInit(OutBuf);
  lisa_LastError := lisa_ErrNone;
  Dropping := True;
  for I := 0 to A.Count - 1 do
    if Dropping and ApplyPred(PredKind, A.Data[I]) then
    begin
      { skip while dropping }
    end
    else
    begin
      Dropping := False;
      Ok := lisa_BufferAppend(OutBuf, A.Data[I]);
      if not Ok then
        Exit;
    end;
end;

procedure lisa_TakeWhile(PredKind: Integer; var A: lisa_Buffer;
  var OutBuf: lisa_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  lisa_BufferInit(OutBuf);
  lisa_LastError := lisa_ErrNone;
  I := 0;
  while (I < A.Count) and ApplyPred(PredKind, A.Data[I]) do
  begin
    Ok := lisa_BufferAppend(OutBuf, A.Data[I]);
    if not Ok then
      Exit;
    Inc(I);
  end;
end;

procedure lisa_FilterFalse(PredKind: Integer; var A: lisa_Buffer;
  var OutBuf: lisa_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  lisa_BufferInit(OutBuf);
  lisa_LastError := lisa_ErrNone;
  for I := 0 to A.Count - 1 do
    if not ApplyPred(PredKind, A.Data[I]) then
    begin
      Ok := lisa_BufferAppend(OutBuf, A.Data[I]);
      if not Ok then
        Exit;
    end;
end;

procedure lisa_IsliceRange(var A: lisa_Buffer; Start: Integer;
  Stop: Integer; Step: Integer; var OutBuf: lisa_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  lisa_BufferInit(OutBuf);
  lisa_LastError := lisa_ErrNone;
  Ok := True;
  if (Start < 0) or (Stop < 0) or (Step <= 0) then
  begin
    lisa_LastError := lisa_ErrIslice;
    Exit;
  end;
  I := Start;
  while I < Stop do
  begin
    if I < A.Count then
      Ok := lisa_BufferAppend(OutBuf, A.Data[I]);
    if not Ok then
      Exit;
    Inc(I, Step);
  end;
end;

procedure lisa_Pairwise(var A: lisa_Buffer;
  var OutList: lisa_BatchList);
var
  I: Integer;
  Ok: Boolean;
begin
  OutList.Count := 0;
  lisa_LastError := lisa_ErrNone;
  for I := 0 to A.Count - 2 do
  begin
    if OutList.Count > 63 then
    begin
      lisa_LastError := lisa_ErrOverflow;
      Exit;
    end;
    lisa_BufferInit(OutList.Batches[OutList.Count]);
    Ok := lisa_BufferAppend(OutList.Batches[OutList.Count], A.Data[I]);
    Ok := lisa_BufferAppend(OutList.Batches[OutList.Count],
      A.Data[I + 1]) and Ok;
    if not Ok then
      Exit;
    Inc(OutList.Count);
  end;
end;

procedure lisa_Batched(var A: lisa_Buffer; N: Integer;
  Strict: Boolean; var OutList: lisa_BatchList);
var
  I, J: Integer;
  Ok: Boolean;
begin
  OutList.Count := 0;
  lisa_LastError := lisa_ErrNone;
  if N <= 0 then
  begin
    lisa_LastError := lisa_ErrNegativeCount;
    Exit;
  end;
  I := 0;
  while I < A.Count do
  begin
    if OutList.Count > 63 then
    begin
      lisa_LastError := lisa_ErrOverflow;
      Exit;
    end;
    lisa_BufferInit(OutList.Batches[OutList.Count]);
    J := 0;
    while (J < N) and (I < A.Count) do
    begin
      Ok := lisa_BufferAppend(OutList.Batches[OutList.Count],
        A.Data[I]);
      if not Ok then
        Exit;
      Inc(I);
      Inc(J);
    end;
    Inc(OutList.Count);
    if Strict and (J < N) then
    begin
      lisa_LastError := lisa_ErrIncompleteBatch;
      Exit;
    end;
  end;
end;

procedure lisa_ZipLongest2(var A: lisa_Buffer; var B: lisa_Buffer;
  Fill: Double; var OutList: lisa_BatchList);
var
  I, N, Idx: Integer;
  Ok: Boolean;
begin
  OutList.Count := 0;
  lisa_LastError := lisa_ErrNone;
  if A.Count >= B.Count then
    N := A.Count
  else
    N := B.Count;
  for I := 0 to N - 1 do
  begin
    Idx := OutList.Count;
    if Idx > 63 then
    begin
      lisa_LastError := lisa_ErrOverflow;
      Exit;
    end;
    lisa_BufferInit(OutList.Batches[Idx]);
    if I < A.Count then
      Ok := lisa_BufferAppend(OutList.Batches[Idx], A.Data[I])
    else
      Ok := lisa_BufferAppend(OutList.Batches[Idx], Fill);
    if I < B.Count then
      Ok := lisa_BufferAppend(OutList.Batches[Idx], B.Data[I]) and Ok
    else
      Ok := lisa_BufferAppend(OutList.Batches[Idx], Fill) and Ok;
    if not Ok then
      Exit;
    Inc(OutList.Count);
  end;
end;

end.
