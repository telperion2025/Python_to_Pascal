unit mac_iterutils;

{ mac_iterutils - Macintosh Pascal dialect itertools subset (M9).

  Down-port subset of units/fpc/IterUtils/IterUtils.pas (itself a
  port of CPython Modules/_itertoolsmodule.c, 3.12 branch SHA
  40533a4) to bounded 256-element buffers. Eager results replace
  lazy iterators, as in the FPC unit. Predicates and accumulate
  functions are kind enums instead of function pointers (Turbo
  Pascal procedural types are not used in these down-ports):
    pred kinds: 0 = truthy (nonzero), 1 = is negative, 2 = is
    positive, 3 = is zero
    op kinds:   0 = add, 1 = multiply, 2 = max, 3 = min

  Errors set mac_LastError:
    0 = no error
    1 = negative count / repeat / take count
    2 = islice indices must be positive
    3 = batched(): incomplete batch (strict only)
    4 = buffer overflow (more than 256 results)

  Deferred in this subset: combinations / permutations / product /
  tee / groupby / starmap (see the FPC IterUtils unit).

  Verified here by compiling and running with FPC in macpas mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode macpas}

interface

const
  mac_MaxItems = 256;
  mac_ErrNone = 0;
  mac_ErrNegativeCount = 1;
  mac_ErrIslice = 2;
  mac_ErrIncompleteBatch = 3;
  mac_ErrOverflow = 4;

  mac_PredTruthy = 0;
  mac_PredNegative = 1;
  mac_PredPositive = 2;
  mac_PredZero = 3;

  mac_OpAdd = 0;
  mac_OpMul = 1;
  mac_OpMax = 2;
  mac_OpMin = 3;

type
  mac_Buffer = record
    Data: array[0..mac_MaxItems - 1] of Double;
    Count: Integer;
  end;

  mac_BatchList = record
    Batches: array[0..63] of mac_Buffer;
    Count: Integer;
  end;

var
  mac_LastError: Integer;

procedure mac_BufferInit(var B: mac_Buffer);
function mac_BufferAppend(var B: mac_Buffer; V: Double): Boolean;

procedure mac_CountN(Start: Double; Step: Double; N: Integer;
  var OutBuf: mac_Buffer);
procedure mac_CycleN(var A: mac_Buffer; N: Integer;
  var OutBuf: mac_Buffer);
procedure mac_RepeatValue(X: Double; Times: Integer;
  var OutBuf: mac_Buffer);
procedure mac_Accumulate(var A: mac_Buffer; OpKind: Integer;
  var OutBuf: mac_Buffer);
procedure mac_AccumulateInit(var A: mac_Buffer; OpKind: Integer;
  Initial: Double; var OutBuf: mac_Buffer);
procedure mac_Chain2(var A: mac_Buffer; var B: mac_Buffer;
  var OutBuf: mac_Buffer);
procedure mac_Compress(var Data: mac_Buffer; var Selectors: mac_Buffer;
  var OutBuf: mac_Buffer);
procedure mac_DropWhile(PredKind: Integer; var A: mac_Buffer;
  var OutBuf: mac_Buffer);
procedure mac_TakeWhile(PredKind: Integer; var A: mac_Buffer;
  var OutBuf: mac_Buffer);
procedure mac_FilterFalse(PredKind: Integer; var A: mac_Buffer;
  var OutBuf: mac_Buffer);
procedure mac_IsliceRange(var A: mac_Buffer; Start: Integer;
  Stop: Integer; Step: Integer; var OutBuf: mac_Buffer);
procedure mac_Pairwise(var A: mac_Buffer;
  var OutList: mac_BatchList);
procedure mac_Batched(var A: mac_Buffer; N: Integer;
  Strict: Boolean; var OutList: mac_BatchList);
procedure mac_ZipLongest2(var A: mac_Buffer; var B: mac_Buffer;
  Fill: Double; var OutList: mac_BatchList);

implementation

function ApplyPred(PredKind: Integer; X: Double): Boolean;
var
  Res: Boolean;
begin
  case PredKind of
    mac_PredNegative: Res := X < 0.0;
    mac_PredPositive: Res := X > 0.0;
    mac_PredZero: Res := X = 0.0;
    else Res := X <> 0.0;
  end;
  ApplyPred := Res;
end;

function ApplyOp(OpKind: Integer; A: Double; B: Double): Double;
var
  Res: Double;
begin
  case OpKind of
    mac_OpMul: Res := A * B;
    mac_OpMax:
      if A > B then
        Res := A
      else
        Res := B;
    mac_OpMin:
      if A < B then
        Res := A
      else
        Res := B;
    else
      Res := A + B;
  end;
  ApplyOp := Res;
end;

procedure mac_BufferInit(var B: mac_Buffer);
begin
  B.Count := 0;
end;

function mac_BufferAppend(var B: mac_Buffer; V: Double): Boolean;
begin
  mac_LastError := mac_ErrNone;
  if B.Count >= mac_MaxItems then
  begin
    mac_LastError := mac_ErrOverflow;
    mac_BufferAppend := False;
  end
  else
  begin
    B.Data[B.Count] := V;
    B.Count := B.Count + 1;
    mac_BufferAppend := True;
  end;
end;

procedure mac_CountN(Start: Double; Step: Double; N: Integer;
  var OutBuf: mac_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  mac_BufferInit(OutBuf);
  mac_LastError := mac_ErrNone;
  if N < 0 then
  begin
    mac_LastError := mac_ErrNegativeCount;
    Exit;
  end;
  for I := 1 to N do
  begin
    Ok := mac_BufferAppend(OutBuf, Start + (I - 1) * Step);
    if not Ok then
      Exit;
  end;
end;

procedure mac_CycleN(var A: mac_Buffer; N: Integer;
  var OutBuf: mac_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  mac_BufferInit(OutBuf);
  mac_LastError := mac_ErrNone;
  if N < 0 then
  begin
    mac_LastError := mac_ErrNegativeCount;
    Exit;
  end;
  if A.Count = 0 then
    Exit;
  for I := 1 to N do
  begin
    Ok := mac_BufferAppend(OutBuf, A.Data[(I - 1) mod A.Count]);
    if not Ok then
      Exit;
  end;
end;

procedure mac_RepeatValue(X: Double; Times: Integer;
  var OutBuf: mac_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  mac_BufferInit(OutBuf);
  mac_LastError := mac_ErrNone;
  if Times < 0 then
  begin
    mac_LastError := mac_ErrNegativeCount;
    Exit;
  end;
  for I := 1 to Times do
  begin
    Ok := mac_BufferAppend(OutBuf, X);
    if not Ok then
      Exit;
  end;
end;

procedure AccumulateCore(var A: mac_Buffer; OpKind: Integer;
  HasInitial: Boolean; Initial: Double; var OutBuf: mac_Buffer);
var
  I: Integer;
  Acc: Double;
  Ok: Boolean;
begin
  mac_BufferInit(OutBuf);
  mac_LastError := mac_ErrNone;
  if HasInitial then
  begin
    Acc := Initial;
    Ok := mac_BufferAppend(OutBuf, Acc);
    if not Ok then
      Exit;
    for I := 0 to A.Count - 1 do
    begin
      Acc := ApplyOp(OpKind, Acc, A.Data[I]);
      Ok := mac_BufferAppend(OutBuf, Acc);
      if not Ok then
        Exit;
    end;
  end
  else if A.Count > 0 then
  begin
    Acc := A.Data[0];
    Ok := mac_BufferAppend(OutBuf, Acc);
    if not Ok then
      Exit;
    for I := 1 to A.Count - 1 do
    begin
      Acc := ApplyOp(OpKind, Acc, A.Data[I]);
      Ok := mac_BufferAppend(OutBuf, Acc);
      if not Ok then
        Exit;
    end;
  end;
end;

procedure mac_Accumulate(var A: mac_Buffer; OpKind: Integer;
  var OutBuf: mac_Buffer);
begin
  AccumulateCore(A, OpKind, False, 0.0, OutBuf);
end;

procedure mac_AccumulateInit(var A: mac_Buffer; OpKind: Integer;
  Initial: Double; var OutBuf: mac_Buffer);
begin
  AccumulateCore(A, OpKind, True, Initial, OutBuf);
end;

procedure mac_Chain2(var A: mac_Buffer; var B: mac_Buffer;
  var OutBuf: mac_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  mac_BufferInit(OutBuf);
  mac_LastError := mac_ErrNone;
  for I := 0 to A.Count - 1 do
  begin
    Ok := mac_BufferAppend(OutBuf, A.Data[I]);
    if not Ok then
      Exit;
  end;
  for I := 0 to B.Count - 1 do
  begin
    Ok := mac_BufferAppend(OutBuf, B.Data[I]);
    if not Ok then
      Exit;
  end;
end;

procedure mac_Compress(var Data: mac_Buffer; var Selectors: mac_Buffer;
  var OutBuf: mac_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  mac_BufferInit(OutBuf);
  mac_LastError := mac_ErrNone;
  for I := 0 to Data.Count - 1 do
    if I < Selectors.Count then
    begin
      if Selectors.Data[I] <> 0.0 then
      begin
        Ok := mac_BufferAppend(OutBuf, Data.Data[I]);
        if not Ok then
          Exit;
      end;
    end;
end;

procedure mac_DropWhile(PredKind: Integer; var A: mac_Buffer;
  var OutBuf: mac_Buffer);
var
  I: Integer;
  Dropping: Boolean;
  Ok: Boolean;
begin
  mac_BufferInit(OutBuf);
  mac_LastError := mac_ErrNone;
  Dropping := True;
  for I := 0 to A.Count - 1 do
    if Dropping and ApplyPred(PredKind, A.Data[I]) then
    begin
      { skip while dropping }
    end
    else
    begin
      Dropping := False;
      Ok := mac_BufferAppend(OutBuf, A.Data[I]);
      if not Ok then
        Exit;
    end;
end;

procedure mac_TakeWhile(PredKind: Integer; var A: mac_Buffer;
  var OutBuf: mac_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  mac_BufferInit(OutBuf);
  mac_LastError := mac_ErrNone;
  I := 0;
  while (I < A.Count) and ApplyPred(PredKind, A.Data[I]) do
  begin
    Ok := mac_BufferAppend(OutBuf, A.Data[I]);
    if not Ok then
      Exit;
    Inc(I);
  end;
end;

procedure mac_FilterFalse(PredKind: Integer; var A: mac_Buffer;
  var OutBuf: mac_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  mac_BufferInit(OutBuf);
  mac_LastError := mac_ErrNone;
  for I := 0 to A.Count - 1 do
    if not ApplyPred(PredKind, A.Data[I]) then
    begin
      Ok := mac_BufferAppend(OutBuf, A.Data[I]);
      if not Ok then
        Exit;
    end;
end;

procedure mac_IsliceRange(var A: mac_Buffer; Start: Integer;
  Stop: Integer; Step: Integer; var OutBuf: mac_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  mac_BufferInit(OutBuf);
  mac_LastError := mac_ErrNone;
  Ok := True;
  if (Start < 0) or (Stop < 0) or (Step <= 0) then
  begin
    mac_LastError := mac_ErrIslice;
    Exit;
  end;
  I := Start;
  while I < Stop do
  begin
    if I < A.Count then
      Ok := mac_BufferAppend(OutBuf, A.Data[I]);
    if not Ok then
      Exit;
    Inc(I, Step);
  end;
end;

procedure mac_Pairwise(var A: mac_Buffer;
  var OutList: mac_BatchList);
var
  I: Integer;
  Ok: Boolean;
begin
  OutList.Count := 0;
  mac_LastError := mac_ErrNone;
  for I := 0 to A.Count - 2 do
  begin
    if OutList.Count > 63 then
    begin
      mac_LastError := mac_ErrOverflow;
      Exit;
    end;
    mac_BufferInit(OutList.Batches[OutList.Count]);
    Ok := mac_BufferAppend(OutList.Batches[OutList.Count], A.Data[I]);
    Ok := mac_BufferAppend(OutList.Batches[OutList.Count],
      A.Data[I + 1]) and Ok;
    if not Ok then
      Exit;
    Inc(OutList.Count);
  end;
end;

procedure mac_Batched(var A: mac_Buffer; N: Integer;
  Strict: Boolean; var OutList: mac_BatchList);
var
  I, J: Integer;
  Ok: Boolean;
begin
  OutList.Count := 0;
  mac_LastError := mac_ErrNone;
  if N <= 0 then
  begin
    mac_LastError := mac_ErrNegativeCount;
    Exit;
  end;
  I := 0;
  while I < A.Count do
  begin
    if OutList.Count > 63 then
    begin
      mac_LastError := mac_ErrOverflow;
      Exit;
    end;
    mac_BufferInit(OutList.Batches[OutList.Count]);
    J := 0;
    while (J < N) and (I < A.Count) do
    begin
      Ok := mac_BufferAppend(OutList.Batches[OutList.Count],
        A.Data[I]);
      if not Ok then
        Exit;
      Inc(I);
      Inc(J);
    end;
    Inc(OutList.Count);
    if Strict and (J < N) then
    begin
      mac_LastError := mac_ErrIncompleteBatch;
      Exit;
    end;
  end;
end;

procedure mac_ZipLongest2(var A: mac_Buffer; var B: mac_Buffer;
  Fill: Double; var OutList: mac_BatchList);
var
  I, N, Idx: Integer;
  Ok: Boolean;
begin
  OutList.Count := 0;
  mac_LastError := mac_ErrNone;
  if A.Count >= B.Count then
    N := A.Count
  else
    N := B.Count;
  for I := 0 to N - 1 do
  begin
    Idx := OutList.Count;
    if Idx > 63 then
    begin
      mac_LastError := mac_ErrOverflow;
      Exit;
    end;
    mac_BufferInit(OutList.Batches[Idx]);
    if I < A.Count then
      Ok := mac_BufferAppend(OutList.Batches[Idx], A.Data[I])
    else
      Ok := mac_BufferAppend(OutList.Batches[Idx], Fill);
    if I < B.Count then
      Ok := mac_BufferAppend(OutList.Batches[Idx], B.Data[I]) and Ok
    else
      Ok := mac_BufferAppend(OutList.Batches[Idx], Fill) and Ok;
    if not Ok then
      Exit;
    Inc(OutList.Count);
  end;
end;

end.
