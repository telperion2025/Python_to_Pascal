unit NDArray;

{ NDArray - N-dimensional float64 array core (own infrastructure unit, M7).

  NumPy-shaped design (PLAN M7): contiguous row-major storage, shape
  tuples up to 8 dimensions, broadcasting binary operations, axis
  reductions, reshape with -1 inference, transpose (axes reversed),
  concatenate, and 2-D matmul. This is the warm-up toward the
  NumPy-class stack; ArrayX is the typed byte-buffer warm-up beneath it.

  v0.1 scope / documented adaptations (deviations from NumPy, noted
  here per the working contract):
    - dtype is float64 only (Double). Integer/bool arrays, casting
      rules and dtype promotion are out of scope.
    - No views: every operation returns a fresh array; reshape and
      transpose copy. NumPy views/aliases are not modelled; record
      assignment shares the underlying dynamic arrays until a routine
      rewrites them (use NDArrayCopy for a deep copy).
    - Slicing/indexing with slices, masks or fancy indices is deferred;
      element access is NDArrayGet/NDArraySet with a full index tuple.
    - Broadcasting follows NumPy trailing-alignment rules.
    - Error messages approximate NumPy's; all raise ENDArrayError.
    - arange length follows NumPy's ceil((stop-start)/step) rule.
    - Optional NumPy flags (endpoint= for linspace) are explicit
      overloads, per project convention.

  Golden values in the test runner come from real NumPy 2.5.4 output
  (run 2026-12-06; basic-op semantics are stable across NumPy 1.x/2.x).
  This unit is original project work (MIT); no CPython source is ported.

  Layers: this unit is entirely portable core. Down-port seams:
    - open-array parameters -> pointer+count parameters
    - dynamic arrays -> caller buffers + count
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, PyTypes;

type
  ENDArrayError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;
  TIntArray = PyTypes.TIntArray;

  TNDArray = record
    Data: TDoubleArray;   { row-major, contiguous }
    Shape: TIntArray;     { 1..8 dimensions }
  end;

const
  ND_MAX_DIMS = 8;

{ ---- Construction ---- }
function NDArrayZeros(const Shape: array of Integer): TNDArray;
function NDArrayOnes(const Shape: array of Integer): TNDArray;
function NDArrayFull(const Shape: array of Integer; Value: Double): TNDArray;
function NDArrayFromFlat(const Data: array of Double;
  const Shape: array of Integer): TNDArray;
function NDArrayArange(Start, Stop, Step: Double): TNDArray;
function NDArrayLinspace(Start, Stop: Double; N: Integer): TNDArray;
function NDArrayLinspaceEndpoint(Start, Stop: Double; N: Integer;
  Endpoint: Boolean): TNDArray;
function NDArrayEye(N: Integer): TNDArray;
function NDArrayEyeNM(N, M: Integer): TNDArray;
function NDArrayCopy(const A: TNDArray): TNDArray;

{ ---- Shape / access ---- }
function NDArraySize(const A: TNDArray): Integer;
function NDArrayDimCount(const A: TNDArray): Integer;
function NDArrayShapeDim(const A: TNDArray; Axis: Integer): Integer;
function NDArrayOffset(const Shape, Indices: array of Integer): Integer;
function NDArrayGet(const A: TNDArray;
  const Indices: array of Integer): Double;
procedure NDArraySet(var A: TNDArray;
  const Indices: array of Integer; Value: Double);

{ ---- Elementwise (broadcasting) ---- }
function NDArrayAdd(const A, B: TNDArray): TNDArray;
function NDArraySub(const A, B: TNDArray): TNDArray;
function NDArrayMul(const A, B: TNDArray): TNDArray;
function NDArrayDiv(const A, B: TNDArray): TNDArray;
function NDArrayAddScalar(const A: TNDArray; V: Double): TNDArray;
function NDArraySubScalar(const A: TNDArray; V: Double): TNDArray;
function NDArrayMulScalar(const A: TNDArray; V: Double): TNDArray;
function NDArrayDivScalar(const A: TNDArray; V: Double): TNDArray;
function NDArrayNeg(const A: TNDArray): TNDArray;

{ ---- Reductions ---- }
function NDArraySumAll(const A: TNDArray): Double;
function NDArrayMeanAll(const A: TNDArray): Double;
function NDArrayMinAll(const A: TNDArray): Double;
function NDArrayMaxAll(const A: TNDArray): Double;
function NDArrayArgMinFlat(const A: TNDArray): Integer;
function NDArrayArgMaxFlat(const A: TNDArray): Integer;
function NDArraySumAxis(const A: TNDArray; Axis: Integer): TNDArray;
function NDArrayMeanAxis(const A: TNDArray; Axis: Integer): TNDArray;
function NDArrayMinAxis(const A: TNDArray; Axis: Integer): TNDArray;
function NDArrayMaxAxis(const A: TNDArray; Axis: Integer): TNDArray;

{ ---- Shape manipulation / linear algebra ---- }
function NDArrayReshape(const A: TNDArray;
  const NewShape: array of Integer): TNDArray;
function NDArrayFlatten(const A: TNDArray): TNDArray;
function NDArrayTranspose(const A: TNDArray): TNDArray;
function NDArrayMatMul(const A, B: TNDArray): TNDArray;
function NDArrayConcatenate(const A, B: TNDArray; Axis: Integer): TNDArray;

{ ---- Comparison ---- }
function NDArrayEqual(const A, B: TNDArray): Boolean;
function NDArrayAllClose(const A, B: TNDArray; Tol: Double): Boolean;

implementation

{ ---- Private helpers ---- }

procedure ValidateShape(const Shape: array of Integer);  { entry point }
var
  I: Integer;
begin
  if Length(Shape) = 0 then
    raise ENDArrayError.Create('shape must have at least one dimension');
  if Length(Shape) > ND_MAX_DIMS then
    raise ENDArrayError.CreateFmt(
      'shape has %d dimensions; maximum is %d',
      [Length(Shape), ND_MAX_DIMS]);
  for I := 0 to High(Shape) do
    if Shape[I] < 0 then
      raise ENDArrayError.CreateFmt(
        'negative dimension %d in shape', [Shape[I]]);
end;

function ShapeSize(const Shape: array of Integer): Integer;  { entry point }
var
  I: Integer;
begin
  Result := 1;
  for I := 0 to High(Shape) do
    Result := Result * Shape[I];
end;

function ShapeToIntArray(const Shape: array of Integer): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Shape));
  for I := 0 to High(Shape) do
    Result[I] := Shape[I];
end;

procedure ValidateArray(const A: TNDArray);  { entry point }
var
  Expected: Integer;
begin
  ValidateShape(A.Shape);
  Expected := ShapeSize(A.Shape);
  if Length(A.Data) <> Expected then
    raise ENDArrayError.CreateFmt(
      'array data length %d does not match shape size %d',
      [Length(A.Data), Expected]);
end;

function MakeArray(const Shape: array of Integer): TNDArray;
begin
  ValidateShape(Shape);
  Result.Shape := ShapeToIntArray(Shape);
  Result.Data := nil;
  SetLength(Result.Data, ShapeSize(Shape));
end;

procedure Decompose(Linear: Integer; const Shape: array of Integer;
  out Indices: TIntArray);
var
  Axis: Integer;
begin
  Indices := nil;
  SetLength(Indices, Length(Shape));
  for Axis := High(Shape) downto 0 do
  begin
    Indices[Axis] := Linear mod Shape[Axis];
    Linear := Linear div Shape[Axis];
  end;
end;

function OffsetOf(const Shape, Indices: array of Integer): Integer;
var
  Axis: Integer;
begin
  Result := 0;
  for Axis := 0 to High(Shape) do
    Result := Result * Shape[Axis] + Indices[Axis];
end;

function NormalizeAxis(Axis, NDims: Integer): Integer;  { entry point }
begin
  if Axis < 0 then
    Inc(Axis, NDims);
  if (Axis < 0) or (Axis >= NDims) then
    raise ENDArrayError.CreateFmt(
      'axis %d is out of bounds for array of dimension %d',
      [Axis, NDims]);
  Result := Axis;
end;

procedure CheckNonEmpty(const A: TNDArray);  { entry point }
begin
  if NDArraySize(A) = 0 then
    raise ENDArrayError.Create('zero-size array to reduction operation');
end;

{ ---- Construction ---- }

function NDArrayZeros(const Shape: array of Integer): TNDArray;
var
  I: Integer;
begin
  Result := MakeArray(Shape);
  for I := 0 to High(Result.Data) do
    Result.Data[I] := 0.0;
end;

function NDArrayOnes(const Shape: array of Integer): TNDArray;
begin
  Result := NDArrayFull(Shape, 1.0);
end;

function NDArrayFull(const Shape: array of Integer; Value: Double): TNDArray;
var
  I: Integer;
begin
  Result := MakeArray(Shape);
  for I := 0 to High(Result.Data) do
    Result.Data[I] := Value;
end;

function NDArrayFromFlat(const Data: array of Double;
  const Shape: array of Integer): TNDArray;
var
  I: Integer;
begin
  ValidateShape(Shape);
  if Length(Data) <> ShapeSize(Shape) then
    raise ENDArrayError.CreateFmt(
      'cannot create array of size %d from %d values',
      [ShapeSize(Shape), Length(Data)]);
  Result.Shape := ShapeToIntArray(Shape);
  Result.Data := nil;
  SetLength(Result.Data, Length(Data));
  for I := 0 to High(Data) do
    Result.Data[I] := Data[I];
end;

function NDArrayArange(Start, Stop, Step: Double): TNDArray;
var
  N, I: Integer;
  Span: Double;
begin
  if Step = 0.0 then
    raise ENDArrayError.Create('arange step must not be zero');
  Span := (Stop - Start) / Step;
  if Span <= 0 then
    N := 0
  else
    N := Integer(Trunc(Span));
    if N < Span then
      Inc(N);
  Result.Shape := nil;
  SetLength(Result.Shape, 1);
  Result.Shape[0] := N;
  Result.Data := nil;
  SetLength(Result.Data, N);
  for I := 0 to N - 1 do
    Result.Data[I] := Start + I * Step;
end;

function NDArrayLinspace(Start, Stop: Double; N: Integer): TNDArray;
begin
  Result := NDArrayLinspaceEndpoint(Start, Stop, N, True);
end;

function NDArrayLinspaceEndpoint(Start, Stop: Double; N: Integer;
  Endpoint: Boolean): TNDArray;
var
  I: Integer;
  Divisor: Integer;
begin
  if N < 0 then
    raise ENDArrayError.CreateFmt('linspace count %d is negative', [N]);
  Result.Shape := nil;
  SetLength(Result.Shape, 1);
  Result.Shape[0] := N;
  Result.Data := nil;
  SetLength(Result.Data, N);
  if N = 0 then
    Exit;
  if Endpoint then
    Divisor := N - 1
  else
    Divisor := N;
  if Divisor = 0 then
  begin
    Result.Data[0] := Start;
    Exit;
  end;
  for I := 0 to N - 1 do
    Result.Data[I] := Start + (Stop - Start) * I / Divisor;
end;

function NDArrayEye(N: Integer): TNDArray;
begin
  Result := NDArrayEyeNM(N, N);
end;

function NDArrayEyeNM(N, M: Integer): TNDArray;
var
  R, C: Integer;
begin
  if (N < 0) or (M < 0) then
    raise ENDArrayError.Create('eye dimensions must be non-negative');
  Result := NDArrayZeros([N, M]);
  for R := 0 to N - 1 do
    for C := 0 to M - 1 do
      if R = C then
        Result.Data[R * M + C] := 1.0;
end;

function NDArrayCopy(const A: TNDArray): TNDArray;
var
  I: Integer;
begin
  ValidateArray(A);
  Result.Shape := ShapeToIntArray(A.Shape);
  Result.Data := nil;
  SetLength(Result.Data, Length(A.Data));
  for I := 0 to High(A.Data) do
    Result.Data[I] := A.Data[I];
end;

{ ---- Shape / access ---- }

function NDArraySize(const A: TNDArray): Integer;
begin
  ValidateArray(A);
  Result := Length(A.Data);
end;

function NDArrayDimCount(const A: TNDArray): Integer;
begin
  ValidateArray(A);
  Result := Length(A.Shape);
end;

function NDArrayShapeDim(const A: TNDArray; Axis: Integer): Integer;
begin
  ValidateArray(A);
  Result := A.Shape[NormalizeAxis(Axis, Length(A.Shape))];
end;

function NDArrayOffset(const Shape, Indices: array of Integer): Integer;
var
  Axis: Integer;
begin
  ValidateShape(Shape);
  if Length(Indices) <> Length(Shape) then
    raise ENDArrayError.CreateFmt(
      'index has %d dimensions but array has %d',
      [Length(Indices), Length(Shape)]);
  for Axis := 0 to High(Shape) do
    if (Indices[Axis] < 0) or (Indices[Axis] >= Shape[Axis]) then
      raise ENDArrayError.CreateFmt(
        'index %d is out of bounds for axis %d with size %d',
        [Indices[Axis], Axis, Shape[Axis]]);
  Result := OffsetOf(Shape, Indices);
end;

function NDArrayGet(const A: TNDArray;
  const Indices: array of Integer): Double;
begin
  ValidateArray(A);
  Result := A.Data[NDArrayOffset(A.Shape, Indices)];
end;

procedure NDArraySet(var A: TNDArray;
  const Indices: array of Integer; Value: Double);
begin
  ValidateArray(A);
  A.Data[NDArrayOffset(A.Shape, Indices)] := Value;
end;

{ ---- Elementwise (broadcasting) ---- }

function IntArrayToStr(const Shape: array of Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Shape) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + IntToStr(Shape[I]);
  end;
end;

procedure BuildFullIndex(const ReducedIdx: array of Integer;
  Axis, AxisValue: Integer; out Idx: TIntArray);
var
  I, J: Integer;
begin
  Idx := nil;
  SetLength(Idx, Length(ReducedIdx) + 1);
  J := 0;
  for I := 0 to High(Idx) do
    if I = Axis then
      Idx[I] := AxisValue
    else
    begin
      Idx[I] := ReducedIdx[J];
      Inc(J);
    end;
end;

function BroadcastShape(const AShape, BShape: array of Integer): TIntArray;
var
  NDims, I, OffsetA, OffsetB, DimA, DimB: Integer;
begin
  NDims := Length(AShape);
  if Length(BShape) > NDims then
    NDims := Length(BShape);
  Result := nil;
  SetLength(Result, NDims);
  for I := 0 to NDims - 1 do
  begin
    OffsetA := I - (NDims - Length(AShape));
    OffsetB := I - (NDims - Length(BShape));
    if OffsetA < 0 then
      DimA := 1
    else
      DimA := AShape[OffsetA];
    if OffsetB < 0 then
      DimB := 1
    else
      DimB := BShape[OffsetB];
    if DimA = DimB then
      Result[I] := DimA
    else if DimA = 1 then
      Result[I] := DimB
    else if DimB = 1 then
      Result[I] := DimA
    else
      raise ENDArrayError.CreateFmt(
        'operands could not be broadcast together with shapes (%s) (%s)',
        [IntArrayToStr(AShape), IntArrayToStr(BShape)]);
  end;
end;

function OperandOffset(const OperandShape, ResultIndices: array of Integer;
  ResultNDims: Integer): Integer;
var
  Axis, ResultAxis: Integer;
  Idx: Integer;
begin
  Result := 0;
  for Axis := 0 to High(OperandShape) do
  begin
    ResultAxis := ResultNDims - Length(OperandShape) + Axis;
    Idx := ResultIndices[ResultAxis];
    if OperandShape[Axis] = 1 then
      Idx := 0;
    Result := Result * OperandShape[Axis] + Idx;
  end;
end;

function Elementwise(const A, B: TNDArray; Op: Integer): TNDArray;
var
  BShape: TIntArray;
  Total, I: Integer;
  Idx: TIntArray;
  AV, BV: Double;
begin
  ValidateArray(A);
  ValidateArray(B);
  BShape := BroadcastShape(A.Shape, B.Shape);
  Result := MakeArray(BShape);
  Total := Length(Result.Data);
  for I := 0 to Total - 1 do
  begin
    Decompose(I, BShape, Idx);
    AV := A.Data[OperandOffset(A.Shape, Idx, Length(BShape))];
    BV := B.Data[OperandOffset(B.Shape, Idx, Length(BShape))];
    case Op of
      0: Result.Data[I] := AV + BV;
      1: Result.Data[I] := AV - BV;
      2: Result.Data[I] := AV * BV;
      else Result.Data[I] := AV / BV;
    end;
  end;
end;

function NDArrayAdd(const A, B: TNDArray): TNDArray;
begin
  Result := Elementwise(A, B, 0);
end;

function NDArraySub(const A, B: TNDArray): TNDArray;
begin
  Result := Elementwise(A, B, 1);
end;

function NDArrayMul(const A, B: TNDArray): TNDArray;
begin
  Result := Elementwise(A, B, 2);
end;

function NDArrayDiv(const A, B: TNDArray): TNDArray;
begin
  Result := Elementwise(A, B, 3);
end;

function Scaled(const A: TNDArray; Op: Integer; V: Double): TNDArray;
var
  I: Integer;
begin
  ValidateArray(A);
  Result := NDArrayCopy(A);
  for I := 0 to High(Result.Data) do
    case Op of
      0: Result.Data[I] := Result.Data[I] + V;
      1: Result.Data[I] := Result.Data[I] - V;
      2: Result.Data[I] := Result.Data[I] * V;
      else Result.Data[I] := Result.Data[I] / V;
    end;
end;

function NDArrayAddScalar(const A: TNDArray; V: Double): TNDArray;
begin
  Result := Scaled(A, 0, V);
end;

function NDArraySubScalar(const A: TNDArray; V: Double): TNDArray;
begin
  Result := Scaled(A, 1, V);
end;

function NDArrayMulScalar(const A: TNDArray; V: Double): TNDArray;
begin
  Result := Scaled(A, 2, V);
end;

function NDArrayDivScalar(const A: TNDArray; V: Double): TNDArray;
begin
  Result := Scaled(A, 3, V);
end;

function NDArrayNeg(const A: TNDArray): TNDArray;
begin
  Result := NDArrayMulScalar(A, -1.0);
end;

{ ---- Reductions ---- }

function NDArraySumAll(const A: TNDArray): Double;
var
  I: Integer;
begin
  ValidateArray(A);
  Result := 0.0;
  for I := 0 to High(A.Data) do
    Result := Result + A.Data[I];
end;

function NDArrayMeanAll(const A: TNDArray): Double;
begin
  ValidateArray(A);
  CheckNonEmpty(A);
  Result := NDArraySumAll(A) / Length(A.Data);
end;

function NDArrayMinAll(const A: TNDArray): Double;
var
  I: Integer;
begin
  ValidateArray(A);
  CheckNonEmpty(A);
  Result := A.Data[0];
  for I := 1 to High(A.Data) do
    if A.Data[I] < Result then
      Result := A.Data[I];
end;

function NDArrayMaxAll(const A: TNDArray): Double;
var
  I: Integer;
begin
  ValidateArray(A);
  CheckNonEmpty(A);
  Result := A.Data[0];
  for I := 1 to High(A.Data) do
    if A.Data[I] > Result then
      Result := A.Data[I];
end;

function NDArrayArgMinFlat(const A: TNDArray): Integer;
var
  I: Integer;
begin
  ValidateArray(A);
  CheckNonEmpty(A);
  Result := 0;
  for I := 1 to High(A.Data) do
    if A.Data[I] < A.Data[Result] then
      Result := I;
end;

function NDArrayArgMaxFlat(const A: TNDArray): Integer;
var
  I: Integer;
begin
  ValidateArray(A);
  CheckNonEmpty(A);
  Result := 0;
  for I := 1 to High(A.Data) do
    if A.Data[I] > A.Data[Result] then
      Result := I;
end;

function ReduceAxis(const A: TNDArray; Axis: Integer; Op: Integer): TNDArray;
var
  NDims, NormAxis, I, J, AxisLen: Integer;
  RShape: TIntArray;
  Idx, RIdx: TIntArray;
  V: Double;
  First: Boolean;
begin
  ValidateArray(A);
  NDims := Length(A.Shape);
  NormAxis := NormalizeAxis(Axis, NDims);
  if NDims = 1 then
  begin
    { reducing the only axis yields a 0-d result in NumPy; we return
      shape [1] with the scalar instead (documented adaptation) }
    RShape := nil;
    SetLength(RShape, 1);
    RShape[0] := 1;
  end
  else
  begin
    RShape := nil;
    SetLength(RShape, NDims - 1);
    J := 0;
    for I := 0 to NDims - 1 do
      if I <> NormAxis then
      begin
        RShape[J] := A.Shape[I];
        Inc(J);
      end;
  end;
  Result := MakeArray(RShape);
  AxisLen := A.Shape[NormAxis];
  if (Op <> 0) and (AxisLen = 0) then
    raise ENDArrayError.Create(
      'zero-size array to reduction operation');
  First := True;
  for I := 0 to High(Result.Data) do
  begin
    { accumulate over the axis: iterate full indices and pick those
      whose non-axis coordinates equal this result element }
    Decompose(I, RShape, RIdx);
    if NDims = 1 then
    begin
      if Op = 0 then
        Result.Data[I] := NDArraySumAll(A)
      else if Op = 1 then
        Result.Data[I] := NDArrayMeanAll(A)
      else if Op = 2 then
        Result.Data[I] := NDArrayMinAll(A)
      else
        Result.Data[I] := NDArrayMaxAll(A);
      Continue;
    end;
    J := 0;
    V := 0.0;
    First := True;
    while J < AxisLen do
    begin
      Idx := nil;
      SetLength(Idx, NDims);
      BuildFullIndex(RIdx, NormAxis, J, Idx);
      case Op of
        0: V := V + A.Data[OffsetOf(A.Shape, Idx)];
        1: V := V + A.Data[OffsetOf(A.Shape, Idx)];
        2:
          if First then
            V := A.Data[OffsetOf(A.Shape, Idx)]
          else if A.Data[OffsetOf(A.Shape, Idx)] < V then
            V := A.Data[OffsetOf(A.Shape, Idx)];
        3:
          if First then
            V := A.Data[OffsetOf(A.Shape, Idx)]
          else if A.Data[OffsetOf(A.Shape, Idx)] > V then
            V := A.Data[OffsetOf(A.Shape, Idx)];
      end;
      First := False;
      Inc(J);
    end;
    if Op = 1 then
      V := V / AxisLen;
    Result.Data[I] := V;
  end;
end;

function NDArraySumAxis(const A: TNDArray; Axis: Integer): TNDArray;
begin
  Result := ReduceAxis(A, Axis, 0);
end;

function NDArrayMeanAxis(const A: TNDArray; Axis: Integer): TNDArray;
begin
  Result := ReduceAxis(A, Axis, 1);
end;

function NDArrayMinAxis(const A: TNDArray; Axis: Integer): TNDArray;
begin
  Result := ReduceAxis(A, Axis, 2);
end;

function NDArrayMaxAxis(const A: TNDArray; Axis: Integer): TNDArray;
begin
  Result := ReduceAxis(A, Axis, 3);
end;

{ ---- Shape manipulation / linear algebra ---- }

function NDArrayReshape(const A: TNDArray;
  const NewShape: array of Integer): TNDArray;
var
  I, Total, UnknownAxis, KnownProduct: Integer;
begin
  ValidateArray(A);
  if Length(NewShape) = 0 then
    raise ENDArrayError.Create('shape must have at least one dimension');
  if Length(NewShape) > ND_MAX_DIMS then
    raise ENDArrayError.CreateFmt(
      'shape has %d dimensions; maximum is %d',
      [Length(NewShape), ND_MAX_DIMS]);
  for I := 0 to High(NewShape) do
    if NewShape[I] < -1 then
      raise ENDArrayError.CreateFmt(
        'negative dimension %d in shape', [NewShape[I]]);
  Total := Length(A.Data);
  UnknownAxis := -1;
  KnownProduct := 1;
  for I := 0 to High(NewShape) do
  begin
    if NewShape[I] = -1 then
    begin
      if UnknownAxis >= 0 then
        raise ENDArrayError.Create(
          'can only specify one unknown dimension (-1)');
      UnknownAxis := I;
    end
    else
      KnownProduct := KnownProduct * NewShape[I];
  end;
  Result.Shape := ShapeToIntArray(NewShape);
  if UnknownAxis >= 0 then
  begin
    if (KnownProduct = 0) or (Total mod KnownProduct <> 0) then
      raise ENDArrayError.CreateFmt(
        'cannot reshape array of size %d into shape (%s)',
        [Total, IntArrayToStr(NewShape)]);
    Result.Shape[UnknownAxis] := Total div KnownProduct;
  end
  else if KnownProduct <> Total then
    raise ENDArrayError.CreateFmt(
      'cannot reshape array of size %d into shape (%s)',
      [Total, IntArrayToStr(NewShape)]);
  Result.Data := nil;
  SetLength(Result.Data, Total);
  for I := 0 to Total - 1 do
    Result.Data[I] := A.Data[I];
end;

function NDArrayFlatten(const A: TNDArray): TNDArray;
begin
  ValidateArray(A);
  Result := NDArrayReshape(A, [Length(A.Data)]);
end;

function NDArrayTranspose(const A: TNDArray): TNDArray;
var
  NDims, I, Axis: Integer;
  TShape: TIntArray;
  Idx, TIdx: TIntArray;
begin
  ValidateArray(A);
  NDims := Length(A.Shape);
  TShape := nil;
  SetLength(TShape, NDims);
  for Axis := 0 to NDims - 1 do
    TShape[Axis] := A.Shape[NDims - 1 - Axis];
  Result := MakeArray(TShape);
  for I := 0 to High(Result.Data) do
  begin
    Decompose(I, TShape, TIdx);
    Idx := nil;
    SetLength(Idx, NDims);
    for Axis := 0 to NDims - 1 do
      Idx[Axis] := TIdx[NDims - 1 - Axis];
    Result.Data[I] := A.Data[OffsetOf(A.Shape, Idx)];
  end;
end;

function NDArrayMatMul(const A, B: TNDArray): TNDArray;
var
  M, K, N, I, J, P: Integer;
  Acc: Double;
begin
  ValidateArray(A);
  ValidateArray(B);
  if (Length(A.Shape) <> 2) or (Length(B.Shape) <> 2) then
    raise ENDArrayError.Create('matmul: operands must be 2-D in v0.1');
  M := A.Shape[0];
  K := A.Shape[1];
  if B.Shape[0] <> K then
    raise ENDArrayError.CreateFmt(
      'matmul: dimension mismatch (%d x %d) @ (%d x %d)',
      [M, K, B.Shape[0], B.Shape[1]]);
  N := B.Shape[1];
  Result := NDArrayZeros([M, N]);
  for I := 0 to M - 1 do
    for J := 0 to N - 1 do
    begin
      Acc := 0.0;
      for P := 0 to K - 1 do
        Acc := Acc + A.Data[I * K + P] * B.Data[P * N + J];
      Result.Data[I * N + J] := Acc;
    end;
end;

function NDArrayConcatenate(const A, B: TNDArray; Axis: Integer): TNDArray;
var
  NDims, NormAxis, I, AxisI: Integer;
  NShape: TIntArray;
  Idx: TIntArray;
  BIdx: TIntArray;
begin
  ValidateArray(A);
  ValidateArray(B);
  if Length(A.Shape) <> Length(B.Shape) then
    raise ENDArrayError.Create(
      'concatenate: arrays must have the same number of dimensions');
  NDims := Length(A.Shape);
  NormAxis := NormalizeAxis(Axis, NDims);
  for AxisI := 0 to NDims - 1 do
    if (AxisI <> NormAxis) and (A.Shape[AxisI] <> B.Shape[AxisI]) then
      raise ENDArrayError.CreateFmt(
        'concatenate: dimension %d mismatch (%d vs %d)',
        [AxisI, A.Shape[AxisI], B.Shape[AxisI]]);
  NShape := ShapeToIntArray(A.Shape);
  NShape[NormAxis] := A.Shape[NormAxis] + B.Shape[NormAxis];
  Result := MakeArray(NShape);
  for I := 0 to High(Result.Data) do
  begin
    Decompose(I, NShape, Idx);
    if Idx[NormAxis] < A.Shape[NormAxis] then
      Result.Data[I] := A.Data[OffsetOf(A.Shape, Idx)]
    else
    begin
      BIdx := nil;
      SetLength(BIdx, NDims);
      for AxisI := 0 to NDims - 1 do
        BIdx[AxisI] := Idx[AxisI];
      BIdx[NormAxis] := Idx[NormAxis] - A.Shape[NormAxis];
      Result.Data[I] := B.Data[OffsetOf(B.Shape, BIdx)];
    end;
  end;
end;

{ ---- Comparison ---- }

function NDArrayEqual(const A, B: TNDArray): Boolean;
var
  I: Integer;
begin
  ValidateArray(A);
  ValidateArray(B);
  Result := Length(A.Shape) = Length(B.Shape);
  if not Result then
    Exit;
  for I := 0 to High(A.Shape) do
    if A.Shape[I] <> B.Shape[I] then
    begin
      Result := False;
      Exit;
    end;
  for I := 0 to High(A.Data) do
    if A.Data[I] <> B.Data[I] then
    begin
      Result := False;
      Exit;
    end;
  Result := True;
end;

function NDArrayAllClose(const A, B: TNDArray; Tol: Double): Boolean;
var
  I: Integer;
  Diff: Double;
begin
  ValidateArray(A);
  ValidateArray(B);
  if Length(A.Shape) <> Length(B.Shape) then
    Exit(False);
  for I := 0 to High(A.Shape) do
    if A.Shape[I] <> B.Shape[I] then
      Exit(False);
  for I := 0 to High(A.Data) do
  begin
    Diff := A.Data[I] - B.Data[I];
    if Diff < 0 then
      Diff := -Diff;
    if Diff > Tol then
      Exit(False);
  end;
  Result := True;
end;

end.
