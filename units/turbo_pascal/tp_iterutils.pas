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

  Deferred in this subset: tee (see the FPC IterUtils unit).
  Combinations/permutations/product/groupby/starmap are included
  with op/key kinds as enums instead of function pointers.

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
  tp_ErrArgs = 5;

  tp_PredTruthy = 0;
  tp_PredNegative = 1;
  tp_PredPositive = 2;
  tp_PredZero = 3;

  tp_OpAdd = 0;
  tp_OpMul = 1;
  tp_OpMax = 2;
  tp_OpMin = 3;
  tp_OpPow = 4;

type
  tp_Buffer = record
    Data: array[0..tp_MaxItems - 1] of Double;
    Count: Integer;
  end;

  tp_BatchList = record
    Batches: array[0..63] of tp_Buffer;
    Count: Integer;
  end;

  tp_Group = record
    Key: Double;
    Items: tp_Buffer;
  end;

  tp_GroupList = record
    Groups: array[0..63] of tp_Group;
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
procedure tp_Combinations(var A: tp_Buffer; R: LongInt;
  var OutList: tp_BatchList);
procedure tp_CombinationsWithReplacement(var A: tp_Buffer;
  R: LongInt; var OutList: tp_BatchList);
procedure tp_Permutations(var A: tp_Buffer; R: LongInt;
  var OutList: tp_BatchList);
procedure tp_Product(var Inputs: tp_BatchList;
  var OutList: tp_BatchList);
procedure tp_GroupBy(var A: tp_Buffer; KeyKind: Integer;
  var Groups: tp_GroupList);
procedure tp_Starmap(OpKind: Integer; var Pairs: tp_BatchList;
  var OutBuf: tp_Buffer);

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
  I: LongInt;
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
    tp_OpPow:
      begin
        if B = Trunc(B) then
        begin
          Res := 1.0;
          for I := 1 to Integer(Trunc(B)) do
            Res := Res * A;
          if B < 0.0 then
            Res := 1.0 / Res;
        end
        else if A > 0.0 then
          Res := Exp(B * Ln(A))
        else
          Res := 0.0;
      end;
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


{ ---- Combinations / permutations / product / groupby / starmap ---- }

procedure EmitIndices(var A: tp_Buffer; var Idx: array of Integer;
  R: Integer; var OutList: tp_BatchList);
var
  J: Integer;
  Ok: Boolean;
begin
  if OutList.Count > 63 then
  begin
    tp_LastError := tp_ErrOverflow;
    Exit;
  end;
  tp_BufferInit(OutList.Batches[OutList.Count]);
  for J := 0 to R - 1 do
  begin
    Ok := tp_BufferAppend(OutList.Batches[OutList.Count],
      A.Data[Idx[J]]);
    if not Ok then
      Exit;
  end;
  Inc(OutList.Count);
end;

procedure tp_Combinations(var A: tp_Buffer; R: LongInt;
  var OutList: tp_BatchList);
var
  Idx: array[0..63] of Integer;
  N, RR, I, J: Integer;
  Done: Boolean;
begin
  OutList.Count := 0;
  tp_LastError := tp_ErrNone;
  if R < 0 then
  begin
    tp_LastError := tp_ErrNegativeCount;
    Exit;
  end;
  N := A.Count;
  RR := Integer(R);
  if RR > N then
    Exit;
  if RR > 64 then
  begin
    tp_LastError := tp_ErrOverflow;
    Exit;
  end;
  for I := 0 to RR - 1 do
    Idx[I] := I;
  EmitIndices(A, Idx, RR, OutList);
  if RR = 0 then
    Exit;
  Done := False;
  while not Done and (tp_LastError = tp_ErrNone) do
  begin
    I := RR - 1;
    while (I >= 0) and (Idx[I] = I + (N - RR)) do
      Dec(I);
    if I < 0 then
      Done := True
    else
    begin
      Inc(Idx[I]);
      for J := I + 1 to RR - 1 do
        Idx[J] := Idx[J - 1] + 1;
      EmitIndices(A, Idx, RR, OutList);
    end;
  end;
end;

procedure tp_CombinationsWithReplacement(var A: tp_Buffer;
  R: LongInt; var OutList: tp_BatchList);
var
  Idx: array[0..63] of Integer;
  N, RR, I: Integer;
  Done: Boolean;
begin
  OutList.Count := 0;
  tp_LastError := tp_ErrNone;
  if R < 0 then
  begin
    tp_LastError := tp_ErrNegativeCount;
    Exit;
  end;
  N := A.Count;
  RR := Integer(R);
  if RR > 64 then
  begin
    tp_LastError := tp_ErrOverflow;
    Exit;
  end;
  if (RR > 0) and (N = 0) then
    Exit;
  for I := 0 to RR - 1 do
    Idx[I] := 0;
  EmitIndices(A, Idx, RR, OutList);
  if RR = 0 then
    Exit;
  Done := False;
  while not Done and (tp_LastError = tp_ErrNone) do
  begin
    I := RR - 1;
    while (I >= 0) and (Idx[I] = N - 1) do
      Dec(I);
    if I < 0 then
      Done := True
    else
    begin
      Inc(Idx[I]);
      Inc(I);
      while I < RR do
      begin
        Idx[I] := Idx[I - 1];
        Inc(I);
      end;
      EmitIndices(A, Idx, RR, OutList);
    end;
  end;
end;

procedure tp_Permutations(var A: tp_Buffer; R: LongInt;
  var OutList: tp_BatchList);
var
  Idx: array[0..63] of Integer;
  Used: array[0..255] of Boolean;
  N, RR, I: Integer;

  procedure Gen(Pos: Integer);
  var
    I: Integer;
  begin
    if tp_LastError <> tp_ErrNone then
      Exit;
    if Pos = RR then
    begin
      EmitIndices(A, Idx, RR, OutList);
      Exit;
    end;
    for I := 0 to N - 1 do
      if not Used[I] then
      begin
        Used[I] := True;
        Idx[Pos] := I;
        Gen(Pos + 1);
        Used[I] := False;
        if tp_LastError <> tp_ErrNone then
          Exit;
      end;
  end;

begin
  OutList.Count := 0;
  tp_LastError := tp_ErrNone;
  if R < 0 then
  begin
    tp_LastError := tp_ErrNegativeCount;
    Exit;
  end;
  N := A.Count;
  RR := Integer(R);
  if RR > N then
    Exit;
  if RR > 64 then
  begin
    tp_LastError := tp_ErrOverflow;
    Exit;
  end;
  for I := 0 to 255 do
    Used[I] := False;
  Gen(0);
end;

procedure tp_Product(var Inputs: tp_BatchList;
  var OutList: tp_BatchList);
var
  Counters: array[0..63] of Integer;
  I: Integer;
  Done: Boolean;
  Ok: Boolean;
begin
  OutList.Count := 0;
  tp_LastError := tp_ErrNone;
  for I := 0 to Inputs.Count - 1 do
  begin
    Counters[I] := 0;
    if Inputs.Batches[I].Count = 0 then
      Exit;
  end;
  if Inputs.Count > 64 then
  begin
    tp_LastError := tp_ErrOverflow;
    Exit;
  end;
  Done := False;
  while not Done do
  begin
    if OutList.Count > 63 then
    begin
      tp_LastError := tp_ErrOverflow;
      Exit;
    end;
    tp_BufferInit(OutList.Batches[OutList.Count]);
    for I := 0 to Inputs.Count - 1 do
    begin
      Ok := tp_BufferAppend(OutList.Batches[OutList.Count],
        Inputs.Batches[I].Data[Counters[I]]);
      if not Ok then
        Exit;
    end;
    Inc(OutList.Count);
    I := Inputs.Count - 1;
    Done := True;
    while I >= 0 do
    begin
      Inc(Counters[I]);
      if Counters[I] < Inputs.Batches[I].Count then
      begin
        Done := False;
        I := -1;
      end
      else
      begin
        Counters[I] := 0;
        Dec(I);
      end;
    end;
  end;
end;

procedure tp_GroupBy(var A: tp_Buffer; KeyKind: Integer;
  var Groups: tp_GroupList);
var
  I: Integer;
  K: Double;
  Ok: Boolean;
begin
  Groups.Count := 0;
  tp_LastError := tp_ErrNone;
  for I := 0 to A.Count - 1 do
  begin
    K := 0.0;
    case KeyKind of
      tp_PredNegative:
        if A.Data[I] < 0.0 then
          K := 1.0;
      tp_PredPositive:
        if A.Data[I] > 0.0 then
          K := 1.0;
      tp_PredZero:
        if A.Data[I] = 0.0 then
          K := 1.0;
      else
        K := A.Data[I];
    end;
    if (Groups.Count = 0) or
        (Groups.Groups[Groups.Count - 1].Key <> K) then
    begin
      if Groups.Count >= 64 then
      begin
        tp_LastError := tp_ErrOverflow;
        Exit;
      end;
      Groups.Groups[Groups.Count].Key := K;
      tp_BufferInit(Groups.Groups[Groups.Count].Items);
      Inc(Groups.Count);
    end;
    Ok := tp_BufferAppend(
      Groups.Groups[Groups.Count - 1].Items, A.Data[I]);
    if not Ok then
      Exit;
  end;
end;

procedure tp_Starmap(OpKind: Integer; var Pairs: tp_BatchList;
  var OutBuf: tp_Buffer);
var
  I: Integer;
  Ok: Boolean;
begin
  tp_BufferInit(OutBuf);
  tp_LastError := tp_ErrNone;
  for I := 0 to Pairs.Count - 1 do
  begin
    if Pairs.Batches[I].Count < 2 then
    begin
      tp_LastError := tp_ErrArgs;
      Exit;
    end;
    Ok := tp_BufferAppend(OutBuf, ApplyOp(OpKind,
      Pairs.Batches[I].Data[0], Pairs.Batches[I].Data[1]));
    if not Ok then
      Exit;
  end;
end;

end.
