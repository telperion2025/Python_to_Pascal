unit NDArray;

{ NDArray - N-dimensional float64 array core (own infrastructure unit, M7).

  NumPy-shaped design (PLAN M7): contiguous row-major storage, shape
  tuples up to 8 dimensions, broadcasting binary operations, axis
  reductions, reshape with -1 inference, transpose (axes reversed),
  concatenate, and 2-D matmul. This is the warm-up toward the
  NumPy-class stack; ArrayX is the typed byte-buffer warm-up beneath it.

  v0.1 scope / documented adaptations (deviations from NumPy, noted
  here per the working contract):
    - dtype is float64 by default; int64 and bool arrays added
      2026-12-10 (constructors, conversions, elementwise int ops with
      wrap-on-overflow, bool logic, int reductions). No NumPy-style
      promotion: mixed-dtype operands raise. Int/int division is a
      true divide to float64 (by zero yields +/-Inf/NaN as in NumPy).
      SumAll/MeanAll accept any dtype. MatMul/linspace/AllClose and
      the float axis reductions remain float-only.
      Zero-initialised records default to dtFloat64.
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
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  ENDArrayError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;
  TIntArray = PyTypes.TIntArray;

  TNDArrayDtype = (dtFloat64, dtInt64, dtBool);

  TNDArray = record
    Data: TDoubleArray;          { float64 storage }
    IntData: TInt64Array;        { int64 storage }
    BoolData: array of Boolean;  { bool storage }
    Shape: TIntArray;            { 1..8 dimensions }
    Dtype: TNDArrayDtype;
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

{ ---- Dtypes: int64 / bool (added 2026-12-10) ---- }
function NDArrayDtypeOf(const A: TNDArray): TNDArrayDtype;
function NDArrayZerosInt(const Shape: array of Integer): TNDArray;
function NDArrayOnesInt(const Shape: array of Integer): TNDArray;
function NDArrayFullInt(const Shape: array of Integer; Value: Int64): TNDArray;
function NDArrayFromFlatInt(const Data: array of Int64;
  const Shape: array of Integer): TNDArray;
function NDArrayArangeInt(Start, Stop, Step: Int64): TNDArray;
function NDArrayZerosBool(const Shape: array of Integer): TNDArray;
function NDArrayOnesBool(const Shape: array of Integer): TNDArray;
function NDArrayFullBool(const Shape: array of Integer; Value: Boolean): TNDArray;
function NDArrayFromFlatBool(const Data: array of Boolean;
  const Shape: array of Integer): TNDArray;

function NDArrayToInt64(const A: TNDArray): TNDArray;
function NDArrayToFloat64(const A: TNDArray): TNDArray;
function NDArrayToBool(const A: TNDArray): TNDArray;

function NDArrayGetInt(const A: TNDArray;
  const Indices: array of Integer): Int64;
procedure NDArraySetInt(var A: TNDArray;
  const Indices: array of Integer; Value: Int64);
function NDArrayGetBool(const A: TNDArray;
  const Indices: array of Integer): Boolean;
procedure NDArraySetBool(var A: TNDArray;
  const Indices: array of Integer; Value: Boolean);

function NDArrayAddInt(const A, B: TNDArray): TNDArray;
function NDArraySubInt(const A, B: TNDArray): TNDArray;
function NDArrayMulInt(const A, B: TNDArray): TNDArray;
function NDArrayDivInt(const A, B: TNDArray): TNDArray;  { true divide -> float64 }
function NDArrayNegInt(const A: TNDArray): TNDArray;
function NDArrayAddScalarInt(const A: TNDArray; V: Int64): TNDArray;
function NDArraySubScalarInt(const A: TNDArray; V: Int64): TNDArray;
function NDArrayMulScalarInt(const A: TNDArray; V: Int64): TNDArray;

function NDArrayLogicalAnd(const A, B: TNDArray): TNDArray;
function NDArrayLogicalOr(const A, B: TNDArray): TNDArray;
function NDArrayLogicalNot(const A: TNDArray): TNDArray;

function NDArraySumAllInt(const A: TNDArray): Int64;
function NDArraySumAllBool(const A: TNDArray): Int64;
function NDArrayMinAllInt(const A: TNDArray): Int64;
function NDArrayMaxAllInt(const A: TNDArray): Int64;
function NDArrayArgMinFlatInt(const A: TNDArray): Integer;
function NDArrayArgMaxFlatInt(const A: TNDArray): Integer;
function NDArraySumAxisInt(const A: TNDArray; Axis: Integer): TNDArray;
function NDArrayMinAxisInt(const A: TNDArray; Axis: Integer): TNDArray;
function NDArrayMaxAxisInt(const A: TNDArray; Axis: Integer): TNDArray;

implementation

{ ---- Private helpers ---- }

{ 0 is a valid length: an array without elements }
procedure ValidateShape(const Shape: array of Integer);  { entry point }
var
  I: Integer;
begin
  if Length(Shape) = 0 then
    { NumPy allows a 0-d array; here a scalar is an array of shape [1] }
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

{ the number of elements }
function ShapeSize(const Shape: array of Integer): Integer;  { entry point }
var
  I: Integer;
begin
  Result := 1;
  for I := 0 to High(Shape) do
    Result := Result * Shape[I];
end;

{ the length of the one array that the dtype uses }
function ActiveLength(const A: TNDArray): Integer;
begin
  case A.Dtype of
    dtInt64: Result := Length(A.IntData);
    dtBool: Result := Length(A.BoolData);
  else
    Result := Length(A.Data);
  end;
end;

function DtypeName(D: TNDArrayDtype): string;
begin
  case D of
    dtInt64: Result := 'int64';
    dtBool: Result := 'bool';
  else
    Result := 'float64';
  end;
end;

procedure RequireDtype(const A: TNDArray; Expected: TNDArrayDtype;
  const What: string);
begin
  if A.Dtype <> Expected then
    raise ENDArrayError.CreateFmt(
      '%s: dtype mismatch (expected %s, got %s)',
      [What, DtypeName(Expected), DtypeName(A.Dtype)]);
{ the message names the operation, as in "matmul: dtype mismatch" }
end;

{ an open array as a dynamic one }
function ShapeToIntArray(const Shape: array of Integer): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Shape));
  for I := 0 to High(Shape) do
    Result[I] := Shape[I];
end;

{ the fields are public, so data and shape might not fit; every public routine
  checks this first }
procedure ValidateArray(const A: TNDArray);  { entry point }
var
  Expected: Integer;
begin
  ValidateShape(A.Shape);
  Expected := ShapeSize(A.Shape);
  if ActiveLength(A) <> Expected then
    raise ENDArrayError.CreateFmt(
      'array data length %d does not match shape size %d',
      [ActiveLength(A), Expected]);
end;

function MakeArrayDtype(const Shape: array of Integer;
  Dtype: TNDArrayDtype): TNDArray;
begin
  ValidateShape(Shape);
  Result.Shape := ShapeToIntArray(Shape);
  Result.Dtype := Dtype;
  { only the array of the dtype is used, the others stay nil }
  Result.Data := nil;
  Result.IntData := nil;
  Result.BoolData := nil;
  { SetLength fills with zeros or False }
  case Dtype of
    dtInt64: SetLength(Result.IntData, ShapeSize(Shape));
    dtBool: SetLength(Result.BoolData, ShapeSize(Shape));
  else
    SetLength(Result.Data, ShapeSize(Shape));
  end;
end;

{ the element as a float: True is 1; integers beyond 2^53 are rounded }
function ElemAsDouble(const A: TNDArray; Lin: Integer): Double;
begin
  case A.Dtype of
    dtInt64: Result := Double(A.IntData[Lin]);
    dtBool:
      if A.BoolData[Lin] then
        Result := 1.0
      else
        Result := 0.0;
  else
    Result := A.Data[Lin];
  end;
end;

{ NumPy true-divide semantics: FPC traps 1/0 and 0/0 at runtime, whereas
  NumPy returns +/-Inf / NaN. Sign of zero denominators is honoured. }
function SignBitD(X: Double): Boolean;
var
  Bits: Int64;
begin
  { the sign bit of a Double is that of an Int64 with the same bits }
  Move(X, Bits, SizeOf(Bits));
  Result := Bits < 0;
end;

function IsInfiniteD(X: Double): Boolean;
var
  Bits: Int64;
begin
  Move(X, Bits, SizeOf(Bits));
  { without the sign bit; the fraction must be zero, or it is a NaN }
  Result := (Bits and Int64($7FFFFFFFFFFFFFFF)) = Int64($7FF0000000000000);
end;

function TrueDivide(A, B: Double): Double;
var
  Bits: Int64;
begin
  if B = 0.0 then
  begin
    { 0 / 0 and NaN / 0 give NaN }
    if (A = 0.0) or (A <> A) then
    begin
      Bits := Int64($7FF8000000000000);
      Move(Bits, Result, SizeOf(Result));
    end
    else
    begin
      { anything else over zero is infinite, with the sign of the quotient;
        -0.0 counts as negative }
      Bits := Int64($7FF0000000000000);
      Move(Bits, Result, SizeOf(Result));
      if SignBitD(A) xor SignBitD(B) then
        Result := -Result;
    end;
  end
  { infinity over infinity has no value }
  else if IsInfiniteD(A) and IsInfiniteD(B) then
  begin
    Bits := Int64($7FF8000000000000);
    Move(Bits, Result, SizeOf(Result));
  end
  else
    Result := A / B;
end;

{ a copy of the elements, so the two arrays do not share storage }
procedure CopyStorage(var Dst: TNDArray; const Src: TNDArray);
var
  I: Integer;
begin
  Dst.Dtype := Src.Dtype;
  Dst.Data := nil;
  Dst.IntData := nil;
  Dst.BoolData := nil;
  case Src.Dtype of
    dtInt64:
      begin
        SetLength(Dst.IntData, Length(Src.IntData));
        for I := 0 to High(Src.IntData) do
          Dst.IntData[I] := Src.IntData[I];
      end;
    dtBool:
      begin
        SetLength(Dst.BoolData, Length(Src.BoolData));
        for I := 0 to High(Src.BoolData) do
          Dst.BoolData[I] := Src.BoolData[I];
      end;
  else
    begin
      SetLength(Dst.Data, Length(Src.Data));
      for I := 0 to High(Src.Data) do
        Dst.Data[I] := Src.Data[I];
    end;
  end;
end;

function MakeArray(const Shape: array of Integer): TNDArray;
begin
  Result := MakeArrayDtype(Shape, dtFloat64);
end;

{ the indices of the element with the number Linear, in C order: the last axis
  runs fastest }
procedure Decompose(Linear: Integer; const Shape: array of Integer;
  out Indices: TIntArray);
var
  Axis: Integer;
begin
  Indices := nil;
  SetLength(Indices, Length(Shape));
  for Axis := High(Shape) downto 0 do
  begin
    { the digits of a number whose base differs from place to place }
    Indices[Axis] := Linear mod Shape[Axis];
    Linear := Linear div Shape[Axis];
  end;
end;

{ the inverse of Decompose; the indices are not checked }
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
  { -1 is the last axis }
  if Axis < 0 then
    Inc(Axis, NDims);
  if (Axis < 0) or (Axis >= NDims) then
    raise ENDArrayError.CreateFmt(
      'axis %d is out of bounds for array of dimension %d',
      [Axis, NDims]);
  Result := Axis;
end;

{ the smallest element or the mean of nothing is not defined }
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
  Result.Dtype := dtFloat64;
  Result.IntData := nil;
  Result.BoolData := nil;
  Result.Data := nil;
  { a copy; the caller's array stays free }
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
  { the number of steps, with a fraction; it is negative when Step leads away
    from Stop }
  Span := (Stop - Start) / Step;
  if Span <= 0 then
    N := 0
  else
    { round up, since Stop itself is not reached }
    N := Integer(Trunc(Span));
    if N < Span then
      Inc(N);
  Result.Shape := nil;
  SetLength(Result.Shape, 1);
  Result.Shape[0] := N;
  Result.Dtype := dtFloat64;
  Result.IntData := nil;
  Result.BoolData := nil;
  Result.Data := nil;
  SetLength(Result.Data, N);
  for I := 0 to N - 1 do
    { a product rather than a running sum, so rounding errors do not add up }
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
  Result.Dtype := dtFloat64;
  Result.IntData := nil;
  Result.BoolData := nil;
  Result.Data := nil;
  SetLength(Result.Data, N);
  if N = 0 then
    Exit;
  { with the end point N values have N - 1 gaps between them }
  if Endpoint then
    Divisor := N - 1
  else
    Divisor := N;
  { a single value }
  if Divisor = 0 then
  begin
    Result.Data[0] := Start;
    Exit;
  end;
  for I := 0 to N - 1 do
    { multiply first, divide last: this gives Stop exactly at the end in the
      usual cases }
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
        { row-major: row R starts at R * M }
        Result.Data[R * M + C] := 1.0;
end;

function NDArrayCopy(const A: TNDArray): TNDArray;
begin
  ValidateArray(A);
  Result.Shape := ShapeToIntArray(A.Shape);
  CopyStorage(Result, A);
end;

{ ---- Shape / access ---- }

function NDArraySize(const A: TNDArray): Integer;
begin
  ValidateArray(A);
  Result := ActiveLength(A);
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

{ the checked form of OffsetOf; negative indices are not taken }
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
  RequireDtype(A, dtFloat64, 'NDArrayGet');
  Result := A.Data[NDArrayOffset(A.Shape, Indices)];
end;

procedure NDArraySet(var A: TNDArray;
  const Indices: array of Integer; Value: Double);
begin
  ValidateArray(A);
  RequireDtype(A, dtFloat64, 'NDArraySet');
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

{ the full index from the index of a reduced array: AxisValue is put in at the
  place Axis }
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

{ the shape of the result when A and B are combined: the shapes are written
  flush right and a missing axis counts as 1 }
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
    { the axis of A that stands under the result axis I; negative if A has
      none there }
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
    { equal lengths fit, and a length of 1 is stretched to the other }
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

{ the element of an operand that belongs to a place in the result }
function OperandOffset(const OperandShape, ResultIndices: array of Integer;
  ResultNDims: Integer): Integer;
var
  Axis, ResultAxis: Integer;
  Idx: Integer;
begin
  Result := 0;
  for Axis := 0 to High(OperandShape) do
  begin
    { flush right again }
    ResultAxis := ResultNDims - Length(OperandShape) + Axis;
    Idx := ResultIndices[ResultAxis];
    { an axis of length 1 is stretched: its only element is used every time }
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
  RequireDtype(A, dtFloat64, 'elementwise');
  RequireDtype(B, dtFloat64, 'elementwise');
  { raises when the shapes do not fit }
  BShape := BroadcastShape(A.Shape, B.Shape);
  Result := MakeArray(BShape);
  Total := Length(Result.Data);
  for I := 0 to Total - 1 do
  begin
    Decompose(I, BShape, Idx);
    AV := A.Data[OperandOffset(A.Shape, Idx, Length(BShape))];
    BV := B.Data[OperandOffset(B.Shape, Idx, Length(BShape))];
    { 0 add, 1 subtract, 2 multiply, 3 divide }
    case Op of
      0: Result.Data[I] := AV + BV;
      1: Result.Data[I] := AV - BV;
      2: Result.Data[I] := AV * BV;
      else Result.Data[I] := TrueDivide(AV, BV);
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
  RequireDtype(A, dtFloat64, 'scaled');
  Result := NDArrayCopy(A);
  for I := 0 to High(Result.Data) do
    { the same numbers as in Elementwise }
    case Op of
      0: Result.Data[I] := Result.Data[I] + V;
      1: Result.Data[I] := Result.Data[I] - V;
      2: Result.Data[I] := Result.Data[I] * V;
      else Result.Data[I] := TrueDivide(Result.Data[I], V);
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
  RequireDtype(A, dtFloat64, 'NDArrayNeg');
  Result := NDArrayMulScalar(A, -1.0);
end;

{ ---- Reductions ---- }

function NDArraySumAll(const A: TNDArray): Double;
var
  I: Integer;
begin
  ValidateArray(A);
  { a plain sum; NumPy adds in pairs, so the last digits can differ. No
    elements give 0 }
  Result := 0.0;
  for I := 0 to ActiveLength(A) - 1 do
    Result := Result + ElemAsDouble(A, I);
end;

function NDArrayMeanAll(const A: TNDArray): Double;
begin
  ValidateArray(A);
  CheckNonEmpty(A);
  Result := NDArraySumAll(A) / ActiveLength(A);
end;

function NDArrayMinAll(const A: TNDArray): Double;
var
  I: Integer;
begin
  ValidateArray(A);
  RequireDtype(A, dtFloat64, 'NDArrayMinAll');
  CheckNonEmpty(A);
  Result := A.Data[0];
  for I := 1 to High(A.Data) do
    { a NaN is never smaller, so NaNs are passed over unless the first element
      is one }
    if A.Data[I] < Result then
      Result := A.Data[I];
end;

function NDArrayMaxAll(const A: TNDArray): Double;
var
  I: Integer;
begin
  ValidateArray(A);
  RequireDtype(A, dtFloat64, 'NDArrayMaxAll');
  CheckNonEmpty(A);
  Result := A.Data[0];
  for I := 1 to High(A.Data) do
    if A.Data[I] > Result then
      Result := A.Data[I];
end;

{ the number of the first smallest element in the flattened array }
function NDArrayArgMinFlat(const A: TNDArray): Integer;
var
  I: Integer;
begin
  ValidateArray(A);
  RequireDtype(A, dtFloat64, 'NDArrayArgMinFlat');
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
  RequireDtype(A, dtFloat64, 'NDArrayArgMaxFlat');
  CheckNonEmpty(A);
  Result := 0;
  for I := 1 to High(A.Data) do
    if A.Data[I] > A.Data[Result] then
      Result := I;
end;

{ Op: 0 sum, 1 mean, 2 smallest, 3 largest }
function ReduceAxis(const A: TNDArray; Axis: Integer; Op: Integer): TNDArray;
var
  NDims, NormAxis, I, J, AxisLen: Integer;
  RShape: TIntArray;
  Idx, RIdx: TIntArray;
  V: Double;
  First: Boolean;
begin
  ValidateArray(A);
  RequireDtype(A, dtFloat64, 'axis reduction');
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
    { the shape without the axis that is reduced }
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
  { the sum over nothing is 0, the other three are not defined }
  if (Op <> 0) and (AxisLen = 0) then
    raise ENDArrayError.Create(
      'zero-size array to reduction operation');
  First := True;
  for I := 0 to High(Result.Data) do
  begin
    { accumulate over the axis: iterate full indices and pick those
      whose non-axis coordinates equal this result element }
    Decompose(I, RShape, RIdx);
    { a single axis: the whole array is reduced }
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
    { J runs along the axis; First lets the first element start the search for
      the extreme }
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
    { the mean is the sum so far over the length }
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
    { -1 is allowed and stands for the length that follows from the others }
    if NewShape[I] < -1 then
      raise ENDArrayError.CreateFmt(
        'negative dimension %d in shape', [NewShape[I]]);
  Total := ActiveLength(A);
  UnknownAxis := -1;
  { the product of the lengths that are given }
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
    { the elements must divide evenly }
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
  { the order in memory stays the same, only the shape changes; the data are
    copied }
  CopyStorage(Result, A);
end;

function NDArrayFlatten(const A: TNDArray): TNDArray;
begin
  ValidateArray(A);
  Result := NDArrayReshape(A, [ActiveLength(A)]);
end;

{ the axes in reverse order, like A.T }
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
  Result := MakeArrayDtype(TShape, A.Dtype);
  for I := 0 to ActiveLength(Result) - 1 do
  begin
    Decompose(I, TShape, TIdx);
    Idx := nil;
    SetLength(Idx, NDims);
    for Axis := 0 to NDims - 1 do
      { the element (i, j, k) of the result is (k, j, i) of A }
      Idx[Axis] := TIdx[NDims - 1 - Axis];
    case A.Dtype of
      dtInt64: Result.IntData[I] := A.IntData[OffsetOf(A.Shape, Idx)];
      dtBool: Result.BoolData[I] := A.BoolData[OffsetOf(A.Shape, Idx)];
    else
      Result.Data[I] := A.Data[OffsetOf(A.Shape, Idx)];
    end;
  end;
end;

function NDArrayMatMul(const A, B: TNDArray): TNDArray;
var
  M, K, N, I, J, P: Integer;
  Acc: Double;
begin
  ValidateArray(A);
  ValidateArray(B);
  RequireDtype(A, dtFloat64, 'matmul');
  RequireDtype(B, dtFloat64, 'matmul');
  if (Length(A.Shape) <> 2) or (Length(B.Shape) <> 2) then
    raise ENDArrayError.Create('matmul: operands must be 2-D in v0.1');
  M := A.Shape[0];
  { the inner length must be the same on both sides }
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
        { row I of A times column J of B }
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
  { only the lengths along Axis may differ }
  for AxisI := 0 to NDims - 1 do
    if (AxisI <> NormAxis) and (A.Shape[AxisI] <> B.Shape[AxisI]) then
      raise ENDArrayError.CreateFmt(
        'concatenate: dimension %d mismatch (%d vs %d)',
        [AxisI, A.Shape[AxisI], B.Shape[AxisI]]);
  if A.Dtype <> B.Dtype then
    raise ENDArrayError.Create('concatenate: dtype mismatch');
  NShape := ShapeToIntArray(A.Shape);
  { A comes first, then B }
  NShape[NormAxis] := A.Shape[NormAxis] + B.Shape[NormAxis];
  Result := MakeArrayDtype(NShape, A.Dtype);
  for I := 0 to ActiveLength(Result) - 1 do
  begin
    Decompose(I, NShape, Idx);
    { this place lies in A; the index is the same there }
    if Idx[NormAxis] < A.Shape[NormAxis] then
    begin
      case A.Dtype of
        dtInt64: Result.IntData[I] := A.IntData[OffsetOf(A.Shape, Idx)];
        dtBool: Result.BoolData[I] := A.BoolData[OffsetOf(A.Shape, Idx)];
      else
        Result.Data[I] := A.Data[OffsetOf(A.Shape, Idx)];
      end;
    end
    else
    begin
      BIdx := nil;
      SetLength(BIdx, NDims);
      for AxisI := 0 to NDims - 1 do
        BIdx[AxisI] := Idx[AxisI];
      { behind A: count from the start of B }
      BIdx[NormAxis] := Idx[NormAxis] - A.Shape[NormAxis];
      case A.Dtype of
        dtInt64: Result.IntData[I] := B.IntData[OffsetOf(B.Shape, BIdx)];
        dtBool: Result.BoolData[I] := B.BoolData[OffsetOf(B.Shape, BIdx)];
      else
        Result.Data[I] := B.Data[OffsetOf(B.Shape, BIdx)];
      end;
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
  { int64 and float64 are different, even with equal numbers }
  if A.Dtype <> B.Dtype then
  begin
    Result := False;
    Exit;
  end;
  case A.Dtype of
    dtInt64:
      for I := 0 to High(A.IntData) do
        if A.IntData[I] <> B.IntData[I] then
        begin
          Result := False;
          Exit;
        end;
    dtBool:
      for I := 0 to High(A.BoolData) do
        if A.BoolData[I] <> B.BoolData[I] then
        begin
          Result := False;
          Exit;
        end;
  else
    for I := 0 to High(A.Data) do
      { a NaN is unlike everything, itself included }
      if A.Data[I] <> B.Data[I] then
      begin
        Result := False;
        Exit;
      end;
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
  RequireDtype(A, dtFloat64, 'NDArrayAllClose');
  RequireDtype(B, dtFloat64, 'NDArrayAllClose');
  { no broadcasting here }
  if Length(A.Shape) <> Length(B.Shape) then
    Exit(False);
  for I := 0 to High(A.Shape) do
    if A.Shape[I] <> B.Shape[I] then
      Exit(False);
  { an absolute tolerance only, unlike np.allclose }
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

{ ---- Dtypes: int64 / bool (added 2026-12-10) ---- }

function NDArrayDtypeOf(const A: TNDArray): TNDArrayDtype;
begin
  ValidateArray(A);
  Result := A.Dtype;
end;

function NDArrayZerosInt(const Shape: array of Integer): TNDArray;
begin
  Result := MakeArrayDtype(Shape, dtInt64);
end;

function NDArrayOnesInt(const Shape: array of Integer): TNDArray;
var
  I: Integer;
begin
  Result := MakeArrayDtype(Shape, dtInt64);
  for I := 0 to High(Result.IntData) do
    Result.IntData[I] := 1;
end;

function NDArrayFullInt(const Shape: array of Integer; Value: Int64): TNDArray;
var
  I: Integer;
begin
  Result := MakeArrayDtype(Shape, dtInt64);
  for I := 0 to High(Result.IntData) do
    Result.IntData[I] := Value;
end;

{ the values are copied }
function NDArrayFromFlatInt(const Data: array of Int64;
  const Shape: array of Integer): TNDArray;
var
  I: Integer;
begin
  ValidateShape(Shape);
  if Length(Data) <> ShapeSize(Shape) then
    raise ENDArrayError.CreateFmt(
      'cannot create array of size %d from %d values',
      [ShapeSize(Shape), Length(Data)]);
  Result := MakeArrayDtype(Shape, dtInt64);
  for I := 0 to High(Data) do
    Result.IntData[I] := Data[I];
end;

function Sign64(V: Int64): Integer;
begin
  if V > 0 then
    Result := 1
  else if V < 0 then
    Result := -1
  else
    Result := 0;
end;

{ whole steps from Start up to, but not including, Stop }
function NDArrayArangeInt(Start, Stop, Step: Int64): TNDArray;
var
  N, I: Integer;
  Diff: Int64;
begin
  if Step = 0 then
    raise ENDArrayError.Create('arange step must not be zero');
  Diff := Stop - Start;
  { the step leads away from Stop, or there is nothing to walk }
  if ((Diff > 0) and (Step < 0)) or ((Diff < 0) and (Step > 0)) or (Diff = 0) then
    N := 0
  else
  begin
    { ceil(Diff / Step) for same-sign values, truncating division }
    N := Integer((Diff + Step - Sign64(Step)) div Step);
    if N < 0 then
      N := 0;
  end;
  Result.Shape := nil;
  SetLength(Result.Shape, 1);
  Result.Shape[0] := N;
  Result.Dtype := dtInt64;
  Result.Data := nil;
  Result.BoolData := nil;
  Result.IntData := nil;
  SetLength(Result.IntData, N);
  for I := 0 to N - 1 do
    Result.IntData[I] := Start + Int64(I) * Step;
end;

function NDArrayZerosBool(const Shape: array of Integer): TNDArray;
begin
  Result := MakeArrayDtype(Shape, dtBool);
end;

function NDArrayOnesBool(const Shape: array of Integer): TNDArray;
var
  I: Integer;
begin
  Result := MakeArrayDtype(Shape, dtBool);
  for I := 0 to High(Result.BoolData) do
    Result.BoolData[I] := True;
end;

function NDArrayFullBool(const Shape: array of Integer; Value: Boolean): TNDArray;
var
  I: Integer;
begin
  Result := MakeArrayDtype(Shape, dtBool);
  for I := 0 to High(Result.BoolData) do
    Result.BoolData[I] := Value;
end;

function NDArrayFromFlatBool(const Data: array of Boolean;
  const Shape: array of Integer): TNDArray;
var
  I: Integer;
begin
  ValidateShape(Shape);
  if Length(Data) <> ShapeSize(Shape) then
    raise ENDArrayError.CreateFmt(
      'cannot create array of size %d from %d values',
      [ShapeSize(Shape), Length(Data)]);
  Result := MakeArrayDtype(Shape, dtBool);
  for I := 0 to High(Data) do
    Result.BoolData[I] := Data[I];
end;

function NDArrayToInt64(const A: TNDArray): TNDArray;
var
  I: Integer;
begin
  ValidateArray(A);
  Result := MakeArrayDtype(A.Shape, dtInt64);
  for I := 0 to ActiveLength(A) - 1 do
    case A.Dtype of
      { the fraction is cut off, towards zero }
      dtFloat64: Result.IntData[I] := Trunc(A.Data[I]);
      dtInt64: Result.IntData[I] := A.IntData[I];
    else
      if A.BoolData[I] then
        Result.IntData[I] := 1
      else
        Result.IntData[I] := 0;
    end;
end;

function NDArrayToFloat64(const A: TNDArray): TNDArray;
var
  I: Integer;
begin
  ValidateArray(A);
  Result := MakeArray(A.Shape);
  for I := 0 to ActiveLength(A) - 1 do
    Result.Data[I] := ElemAsDouble(A, I);
end;

function NDArrayToBool(const A: TNDArray): TNDArray;
var
  I: Integer;
begin
  ValidateArray(A);
  Result := MakeArrayDtype(A.Shape, dtBool);
  for I := 0 to ActiveLength(A) - 1 do
    { everything but 0 is True; NaN too, as in NumPy }
    Result.BoolData[I] := ElemAsDouble(A, I) <> 0.0;
end;

function NDArrayGetInt(const A: TNDArray;
  const Indices: array of Integer): Int64;
begin
  ValidateArray(A);
  RequireDtype(A, dtInt64, 'NDArrayGetInt');
  Result := A.IntData[NDArrayOffset(A.Shape, Indices)];
end;

procedure NDArraySetInt(var A: TNDArray;
  const Indices: array of Integer; Value: Int64);
begin
  ValidateArray(A);
  RequireDtype(A, dtInt64, 'NDArraySetInt');
  A.IntData[NDArrayOffset(A.Shape, Indices)] := Value;
end;

function NDArrayGetBool(const A: TNDArray;
  const Indices: array of Integer): Boolean;
begin
  ValidateArray(A);
  RequireDtype(A, dtBool, 'NDArrayGetBool');
  Result := A.BoolData[NDArrayOffset(A.Shape, Indices)];
end;

procedure NDArraySetBool(var A: TNDArray;
  const Indices: array of Integer; Value: Boolean);
begin
  ValidateArray(A);
  RequireDtype(A, dtBool, 'NDArraySetBool');
  A.BoolData[NDArrayOffset(A.Shape, Indices)] := Value;
end;

{$OVERFLOWCHECKS OFF}
{ int64 wraps around without an error in NumPy, so the checks are off here }
function ElementwiseInt(const A, B: TNDArray; Op: Integer): TNDArray;
var
  BShape: TIntArray;
  Total, I: Integer;
  Idx: TIntArray;
  AV, BV: Int64;
begin
  ValidateArray(A);
  ValidateArray(B);
  RequireDtype(A, dtInt64, 'elementwise int');
  RequireDtype(B, dtInt64, 'elementwise int');
  BShape := BroadcastShape(A.Shape, B.Shape);
  Result := MakeArrayDtype(BShape, dtInt64);
  Total := Length(Result.IntData);
  { the same steps as in Elementwise }
  for I := 0 to Total - 1 do
  begin
    Decompose(I, BShape, Idx);
    AV := A.IntData[OperandOffset(A.Shape, Idx, Length(BShape))];
    BV := B.IntData[OperandOffset(B.Shape, Idx, Length(BShape))];
    case Op of
      0: Result.IntData[I] := AV + BV;
      1: Result.IntData[I] := AV - BV;
    else
      Result.IntData[I] := AV * BV;
    end;
  end;
end;

{$OVERFLOWCHECKS ON}

{$OVERFLOWCHECKS OFF}
function NDArrayAddInt(const A, B: TNDArray): TNDArray;
begin
  Result := ElementwiseInt(A, B, 0);
end;

function NDArraySubInt(const A, B: TNDArray): TNDArray;
begin
  Result := ElementwiseInt(A, B, 1);
end;

function NDArrayMulInt(const A, B: TNDArray): TNDArray;
begin
  Result := ElementwiseInt(A, B, 2);
end;
{$OVERFLOWCHECKS ON}

{ always a float64, as with / in NumPy }
function NDArrayDivInt(const A, B: TNDArray): TNDArray;
var
  BShape: TIntArray;
  Total, I: Integer;
  Idx: TIntArray;
begin
  ValidateArray(A);
  ValidateArray(B);
  RequireDtype(A, dtInt64, 'NDArrayDivInt');
  RequireDtype(B, dtInt64, 'NDArrayDivInt');
  BShape := BroadcastShape(A.Shape, B.Shape);
  Result := MakeArray(BShape);
  Total := Length(Result.Data);
  for I := 0 to Total - 1 do
  begin
    Decompose(I, BShape, Idx);
    Result.Data[I] := TrueDivide(
      Double(A.IntData[OperandOffset(A.Shape, Idx, Length(BShape))]),
      Double(B.IntData[OperandOffset(B.Shape, Idx, Length(BShape))]));
  end;
end;

{$OVERFLOWCHECKS OFF}
function NDArrayNegInt(const A: TNDArray): TNDArray;
var
  I: Integer;
begin
  ValidateArray(A);
  RequireDtype(A, dtInt64, 'NDArrayNegInt');
  Result := MakeArrayDtype(A.Shape, dtInt64);
  for I := 0 to High(A.IntData) do
    { the lowest Int64 stays negative, as in NumPy }
    Result.IntData[I] := -A.IntData[I];
end;

function NDArrayAddScalarInt(const A: TNDArray; V: Int64): TNDArray;
var
  I: Integer;
begin
  ValidateArray(A);
  RequireDtype(A, dtInt64, 'NDArrayAddScalarInt');
  Result := MakeArrayDtype(A.Shape, dtInt64);
  for I := 0 to High(A.IntData) do
    Result.IntData[I] := A.IntData[I] + V;
end;

function NDArraySubScalarInt(const A: TNDArray; V: Int64): TNDArray;
var
  I: Integer;
begin
  ValidateArray(A);
  RequireDtype(A, dtInt64, 'NDArraySubScalarInt');
  Result := MakeArrayDtype(A.Shape, dtInt64);
  for I := 0 to High(A.IntData) do
    Result.IntData[I] := A.IntData[I] - V;
end;

function NDArrayMulScalarInt(const A: TNDArray; V: Int64): TNDArray;
var
  I: Integer;
begin
  ValidateArray(A);
  RequireDtype(A, dtInt64, 'NDArrayMulScalarInt');
  Result := MakeArrayDtype(A.Shape, dtInt64);
  for I := 0 to High(A.IntData) do
    Result.IntData[I] := A.IntData[I] * V;
end;
{$OVERFLOWCHECKS ON}

function ElementwiseBool(const A, B: TNDArray; Op: Integer): TNDArray;
var
  BShape: TIntArray;
  Total, I: Integer;
  Idx: TIntArray;
  AV, BV: Boolean;
begin
  ValidateArray(A);
  ValidateArray(B);
  RequireDtype(A, dtBool, 'logical op');
  RequireDtype(B, dtBool, 'logical op');
  BShape := BroadcastShape(A.Shape, B.Shape);
  Result := MakeArrayDtype(BShape, dtBool);
  Total := Length(Result.BoolData);
  for I := 0 to Total - 1 do
  begin
    Decompose(I, BShape, Idx);
    AV := A.BoolData[OperandOffset(A.Shape, Idx, Length(BShape))];
    BV := B.BoolData[OperandOffset(B.Shape, Idx, Length(BShape))];
    { 0 and, else or }
    if Op = 0 then
      Result.BoolData[I] := AV and BV
    else
      Result.BoolData[I] := AV or BV;
  end;
end;

function NDArrayLogicalAnd(const A, B: TNDArray): TNDArray;
begin
  Result := ElementwiseBool(A, B, 0);
end;

function NDArrayLogicalOr(const A, B: TNDArray): TNDArray;
begin
  Result := ElementwiseBool(A, B, 1);
end;

function NDArrayLogicalNot(const A: TNDArray): TNDArray;
var
  I: Integer;
begin
  ValidateArray(A);
  RequireDtype(A, dtBool, 'NDArrayLogicalNot');
  Result := MakeArrayDtype(A.Shape, dtBool);
  for I := 0 to High(A.BoolData) do
    Result.BoolData[I] := not A.BoolData[I];
end;

{$OVERFLOWCHECKS OFF}
function NDArraySumAllInt(const A: TNDArray): Int64;
var
  I: Integer;
begin
  ValidateArray(A);
  RequireDtype(A, dtInt64, 'NDArraySumAllInt');
  { unlike NDArraySumAll this raises for an array without elements }
  CheckNonEmpty(A);
  Result := 0;
  for I := 0 to High(A.IntData) do
    Result := Result + A.IntData[I];
end;
{$OVERFLOWCHECKS ON}

{ the number of True values }
function NDArraySumAllBool(const A: TNDArray): Int64;
var
  I: Integer;
begin
  ValidateArray(A);
  RequireDtype(A, dtBool, 'NDArraySumAllBool');
  CheckNonEmpty(A);
  Result := 0;
  for I := 0 to High(A.BoolData) do
    if A.BoolData[I] then
      Inc(Result);
end;

function NDArrayMinAllInt(const A: TNDArray): Int64;
var
  I: Integer;
begin
  ValidateArray(A);
  RequireDtype(A, dtInt64, 'NDArrayMinAllInt');
  CheckNonEmpty(A);
  Result := A.IntData[0];
  for I := 1 to High(A.IntData) do
    if A.IntData[I] < Result then
      Result := A.IntData[I];
end;

function NDArrayMaxAllInt(const A: TNDArray): Int64;
var
  I: Integer;
begin
  ValidateArray(A);
  RequireDtype(A, dtInt64, 'NDArrayMaxAllInt');
  CheckNonEmpty(A);
  Result := A.IntData[0];
  for I := 1 to High(A.IntData) do
    if A.IntData[I] > Result then
      Result := A.IntData[I];
end;

function NDArrayArgMinFlatInt(const A: TNDArray): Integer;
var
  I: Integer;
begin
  ValidateArray(A);
  RequireDtype(A, dtInt64, 'NDArrayArgMinFlatInt');
  CheckNonEmpty(A);
  Result := 0;
  for I := 1 to High(A.IntData) do
    if A.IntData[I] < A.IntData[Result] then
      Result := I;
end;

function NDArrayArgMaxFlatInt(const A: TNDArray): Integer;
var
  I: Integer;
begin
  ValidateArray(A);
  RequireDtype(A, dtInt64, 'NDArrayArgMaxFlatInt');
  CheckNonEmpty(A);
  Result := 0;
  for I := 1 to High(A.IntData) do
    if A.IntData[I] > A.IntData[Result] then
      Result := I;
end;

{$OVERFLOWCHECKS OFF}
{ Op: 0 sum, 1 smallest, 2 largest; otherwise as ReduceAxis }
function ReduceAxisInt(const A: TNDArray; Axis: Integer; Op: Integer): TNDArray;
var
  NDims, NormAxis, I, J, AxisLen: Integer;
  RShape: TIntArray;
  Idx, RIdx: TIntArray;
  V: Int64;
  First: Boolean;
begin
  ValidateArray(A);
  RequireDtype(A, dtInt64, 'axis reduction (int)');
  NDims := Length(A.Shape);
  NormAxis := NormalizeAxis(Axis, NDims);
  if NDims = 1 then
  begin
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
  Result := MakeArrayDtype(RShape, dtInt64);
  AxisLen := A.Shape[NormAxis];
  if (Op <> 0) and (AxisLen = 0) then
    raise ENDArrayError.Create('zero-size array to reduction operation');
  for I := 0 to High(Result.IntData) do
  begin
    Decompose(I, RShape, RIdx);
    { a single axis: reduce the whole array }
    if NDims = 1 then
    begin
      if Op = 0 then
        Result.IntData[I] := NDArraySumAllInt(A)
      else if Op = 1 then
        Result.IntData[I] := NDArrayMinAllInt(A)
      else
        Result.IntData[I] := NDArrayMaxAllInt(A);
      Continue;
    end;
    J := 0;
    V := 0;
    First := True;
    while J < AxisLen do
    begin
      Idx := nil;
      SetLength(Idx, NDims);
      BuildFullIndex(RIdx, NormAxis, J, Idx);
      case Op of
        0: V := V + A.IntData[OffsetOf(A.Shape, Idx)];
        1:
          if First then
            V := A.IntData[OffsetOf(A.Shape, Idx)]
          else if A.IntData[OffsetOf(A.Shape, Idx)] < V then
            V := A.IntData[OffsetOf(A.Shape, Idx)];
      else
        if First then
          V := A.IntData[OffsetOf(A.Shape, Idx)]
        else if A.IntData[OffsetOf(A.Shape, Idx)] > V then
          V := A.IntData[OffsetOf(A.Shape, Idx)];
      end;
      First := False;
      Inc(J);
    end;
    Result.IntData[I] := V;
  end;
end;

{$OVERFLOWCHECKS ON}

function NDArraySumAxisInt(const A: TNDArray; Axis: Integer): TNDArray;
begin
  Result := ReduceAxisInt(A, Axis, 0);
end;

function NDArrayMinAxisInt(const A: TNDArray; Axis: Integer): TNDArray;
begin
  Result := ReduceAxisInt(A, Axis, 1);
end;

function NDArrayMaxAxisInt(const A: TNDArray; Axis: Integer): TNDArray;
begin
  Result := ReduceAxisInt(A, Axis, 2);
end;

end.
