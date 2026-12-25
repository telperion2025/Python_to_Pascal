program test_NDArray;

{ Console test runner for the NDArray unit.
  Golden values were generated from real NumPy 2.5.4 on 2026-12-06
  (float scope) and 2026-12-10 (int64/bool dtype scope).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, NDArray;

var
  PassCount, FailCount: Integer;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure CheckNear(Expected, Actual: Double; const What: string);
var
  Diff: Double;
begin
  Diff := Expected - Actual;
  if Diff < 0 then
    Diff := -Diff;
  Check(Diff <= 1.0e-12, Format('%s (expected %.17g, got %.17g)',
    [What, Expected, Actual]));
end;

procedure CheckArray(const Expected: array of Double;
  const Actual: TNDArray; const What: string);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := Length(Actual.Data) = Length(Expected);
  if Ok then
    for I := 0 to High(Expected) do
    begin
      if Abs(Expected[I] - Actual.Data[I]) > 1.0e-12 then
        Ok := False;
    end;
  Check(Ok, What);
end;

procedure CheckShape(const Expected: array of Integer;
  const Actual: TNDArray; const What: string);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := Length(Actual.Shape) = Length(Expected);
  if Ok then
    for I := 0 to High(Expected) do
      if Actual.Shape[I] <> Expected[I] then
        Ok := False;
  Check(Ok, What);
end;

procedure CheckIntArray(const Expected: array of Int64;
  const Actual: TNDArray; const What: string);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := (Actual.Dtype = dtInt64) and (Length(Actual.IntData) = Length(Expected));
  if Ok then
    for I := 0 to High(Expected) do
      if Actual.IntData[I] <> Expected[I] then
        Ok := False;
  Check(Ok, What);
end;

procedure CheckBoolArray(const Expected: array of Boolean;
  const Actual: TNDArray; const What: string);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := (Actual.Dtype = dtBool) and (Length(Actual.BoolData) = Length(Expected));
  if Ok then
    for I := 0 to High(Expected) do
      if Actual.BoolData[I] <> Expected[I] then
        Ok := False;
  Check(Ok, What);
end;

var
  A, B, C, R: TNDArray;
  AI, BI, AB: TNDArray;
  Raised: Boolean;

begin
  PassCount := 0;
  FailCount := 0;

  // Construction goldens (NumPy)
  A := NDArrayZeros([2, 3]);
  CheckShape([2, 3], A, 'zeros shape golden');
  CheckArray([0.0, 0.0, 0.0, 0.0, 0.0, 0.0], A, 'zeros data golden');
  CheckArray([1.0, 1.0, 1.0], NDArrayOnes([3]), 'ones golden');
  CheckArray([7.5, 7.5, 7.5, 7.5, 7.5, 7.5, 7.5, 7.5],
    NDArrayFull([4, 2], 7.5), 'full golden');
  CheckArray([1.0, 3.0, 5.0, 7.0],
    NDArrayArange(1.0, 8.0, 2.0), 'arange golden');
  CheckArray([0.0, 0.25, 0.5, 0.75],
    NDArrayArange(0.0, 1.0, 0.25), 'arange fraction golden');
  Check(NDArraySize(NDArrayArange(8.0, 1.0, 2.0)) = 0,
    'arange reversed empty golden');
  CheckArray([0.0, 0.25, 0.5, 0.75, 1.0],
    NDArrayLinspace(0.0, 1.0, 5), 'linspace golden');
  CheckArray([0.0, 0.2, 0.4, 0.6000000000000001, 0.8],
    NDArrayLinspaceEndpoint(0.0, 1.0, 5, False),
    'linspace no-endpoint golden');
  CheckArray([0.0], NDArrayLinspace(0.0, 1.0, 1), 'linspace n=1 golden');
  CheckArray([1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0],
    NDArrayEye(3), 'eye golden');
  CheckArray([1.0, 0.0, 0.0, 0.0, 1.0, 0.0],
    NDArrayEyeNM(2, 3), 'eye 2x3 golden');

  // Access
  A := NDArrayFromFlat([1.0, 2.0, 3.0, 4.0, 5.0, 6.0], [2, 3]);
  CheckNear(5.0, NDArrayGet(A, [1, 1]), 'get golden');
  NDArraySet(A, [0, 2], 30.0);
  CheckNear(30.0, NDArrayGet(A, [0, 2]), 'set golden');
  NDArraySet(A, [0, 2], 3.0);
  Check(NDArraySize(A) = 6, 'size');
  Check(NDArrayDimCount(A) = 2, 'dim count');
  Check(NDArrayShapeDim(A, -1) = 3, 'shape dim negative axis');
  Raised := False;
  try
    NDArrayGet(A, [2, 0]);
  except
    on E: ENDArrayError do
      Raised := True;
  end;
  Check(Raised, 'get out of bounds raises');
  Raised := False;
  try
    NDArrayFromFlat([1.0, 2.0], [2, 3]);
  except
    on E: ENDArrayError do
      Raised := True;
  end;
  Check(Raised, 'fromflat size mismatch raises');
  Raised := False;
  try
    NDArrayArange(0.0, 1.0, 0.0);
  except
    on E: ENDArrayError do
      Raised := True;
  end;
  Check(Raised, 'arange zero step raises');

  // Elementwise + broadcasting goldens
  B := NDArrayFromFlat([10.0, 20.0, 30.0], [3]);
  R := NDArrayAdd(A, B);
  CheckArray([11.0, 22.0, 33.0, 14.0, 25.0, 36.0], R,
    'broadcast add golden');
  CheckShape([2, 3], R, 'broadcast add shape golden');
  R := NDArrayMul(A, NDArrayFromFlat([2.0, 3.0], [2, 1]));
  CheckArray([2.0, 4.0, 6.0, 12.0, 15.0, 18.0], R,
    'broadcast mul column golden');
  CheckArray([0.0, 1.0, 2.0, 3.0, 4.0, 5.0],
    NDArraySubScalar(A, 1.0), 'sub scalar golden');
  CheckArray([0.5, 1.0, 1.5, 2.0, 2.5, 3.0],
    NDArrayDivScalar(A, 2.0), 'div scalar golden');
  CheckArray([-1.0, -2.0, -3.0, -4.0, -5.0, -6.0],
    NDArrayNeg(A), 'neg golden');
  Raised := False;
  try
    NDArrayAdd(A, NDArrayFromFlat([1.0, 2.0], [2]));
  except
    on E: ENDArrayError do
      Raised := True;
  end;
  Check(Raised, 'incompatible broadcast raises');

  // Reductions goldens
  CheckNear(21.0, NDArraySumAll(A), 'sum all golden');
  CheckNear(3.5, NDArrayMeanAll(A), 'mean all golden');
  CheckNear(1.0, NDArrayMinAll(A), 'min all golden');
  CheckNear(6.0, NDArrayMaxAll(A), 'max all golden');
  Check(NDArrayArgMinFlat(A) = 0, 'argmin golden');
  Check(NDArrayArgMaxFlat(A) = 5, 'argmax golden');
  CheckArray([5.0, 7.0, 9.0], NDArraySumAxis(A, 0), 'sum axis0 golden');
  CheckArray([6.0, 15.0], NDArraySumAxis(A, 1), 'sum axis1 golden');
  CheckArray([2.0, 5.0], NDArrayMeanAxis(A, -1),
    'mean axis -1 golden');
  CheckArray([1.0, 2.0, 3.0], NDArrayMinAxis(A, 0), 'min axis0 golden');
  CheckArray([3.0, 6.0], NDArrayMaxAxis(A, 1), 'max axis1 golden');
  C := NDArrayReshape(NDArrayFromFlat(
    [0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0,
     8.0, 9.0, 10.0, 11.0, 12.0, 13.0, 14.0, 15.0,
     16.0, 17.0, 18.0, 19.0, 20.0, 21.0, 22.0, 23.0], [24]), [2, 3, 4]);
  CheckArray([12.0, 15.0, 18.0, 21.0, 48.0, 51.0, 54.0, 57.0],
    NDArraySumAxis(C, 1), 'sum axis1 3d golden');
  Raised := False;
  try
    NDArraySumAxis(A, 2);
  except
    on E: ENDArrayError do
      Raised := True;
  end;
  Check(Raised, 'bad axis raises');
  Raised := False;
  try
    NDArrayMeanAll(NDArrayZeros([0]));
  except
    on E: ENDArrayError do
      Raised := True;
  end;
  Check(Raised, 'mean of empty raises');

  // Shape manipulation / linear algebra goldens
  CheckArray([0.0, 12.0, 4.0, 16.0, 8.0, 20.0,
    1.0, 13.0, 5.0, 17.0, 9.0, 21.0,
    2.0, 14.0, 6.0, 18.0, 10.0, 22.0,
    3.0, 15.0, 7.0, 19.0, 11.0, 23.0],
    NDArrayTranspose(C), 'transpose 3d golden');
  CheckArray([1.0, 4.0, 2.0, 5.0, 3.0, 6.0],
    NDArrayTranspose(A), 'transpose 2d golden');
  R := NDArrayReshape(A, [-1]);
  CheckShape([6], R, 'reshape -1 shape golden');
  CheckArray([1.0, 2.0, 3.0, 4.0, 5.0, 6.0], R, 'reshape -1 data golden');
  CheckArray([1.0, 2.0, 3.0, 4.0, 5.0, 6.0],
    NDArrayFlatten(A), 'flatten golden');
  Raised := False;
  try
    NDArrayReshape(A, [4, 2]);
  except
    on E: ENDArrayError do
      Raised := True;
  end;
  Check(Raised, 'bad reshape raises');
  R := NDArrayMatMul(
    NDArrayFromFlat([1.0, 2.0, 3.0, 4.0], [2, 2]),
    NDArrayFromFlat([5.0, 6.0, 7.0, 8.0], [2, 2]));
  CheckArray([19.0, 22.0, 43.0, 50.0], R, 'matmul golden');
  Raised := False;
  try
    NDArrayMatMul(A, A);
  except
    on E: ENDArrayError do
      Raised := True;
  end;
  Check(Raised, 'matmul mismatch raises');
  CheckArray([1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0],
    NDArrayConcatenate(A, A, 0), 'concat axis0 golden');
  CheckArray([1.0, 2.0, 3.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 4.0, 5.0, 6.0],
    NDArrayConcatenate(A, A, 1), 'concat axis1 golden');

  // Comparison / copy
  Check(NDArrayEqual(A, NDArrayCopy(A)), 'equal copy golden');
  Check(NDArrayAllClose(A, NDArrayAddScalar(A, 0.0), 1.0e-9),
    'allclose golden');
  Check(not NDArrayAllClose(A, NDArrayAddScalar(A, 1.0), 1.0e-9),
    'allclose false golden');
  B := NDArrayCopy(A);
  NDArraySet(B, [0, 0], 999.0);
  CheckNear(1.0, NDArrayGet(A, [0, 0]), 'copy is deep');

  // Dtypes: int64 / bool (goldens from real NumPy 2.5.4, 2026-12-10)
  Check(NDArrayDtypeOf(A) = dtFloat64, 'dtype default float64 golden');
  CheckShape([2, 3], NDArrayZerosInt([2, 3]), 'zeros int shape golden');
  CheckIntArray([0, 0, 0, 0, 0, 0], NDArrayZerosInt([2, 3]), 'zeros int golden');
  CheckIntArray([1, 1, 1], NDArrayOnesInt([3]), 'ones int golden');
  CheckIntArray([-7, -7, -7, -7], NDArrayFullInt([2, 2], -7), 'full int golden');
  CheckIntArray([1, 3, 5, 7], NDArrayArangeInt(1, 8, 2), 'arange int golden');
  CheckIntArray([8, 6, 4, 2], NDArrayArangeInt(8, 1, -2),
    'arange int negative step golden');
  CheckIntArray([0, -2, -4, -6], NDArrayArangeInt(0, -7, -2),
    'arange int negative partial golden');
  CheckIntArray([0], NDArrayArangeInt(0, 3, 10), 'arange int big step golden');
  Check(NDArraySize(NDArrayArangeInt(8, 1, 2)) = 0,
    'arange int reversed empty golden');
  Raised := False;
  try
    NDArrayArangeInt(0, 10, 0);
  except
    on E: ENDArrayError do
      Raised := True;
  end;
  Check(Raised, 'arange int zero step raises');

  AI := NDArrayFromFlatInt([1, -2, 3, -4, 5, -6], [2, 3]);
  Check(NDArrayGetInt(AI, [1, 0]) = -4, 'get int golden');
  NDArraySetInt(AI, [0, 1], 20);
  Check(NDArrayGetInt(AI, [0, 1]) = 20, 'set int golden');
  NDArraySetInt(AI, [0, 1], -2);
  CheckIntArray([11, 22, 33, 14, 25, 36],
    NDArrayAddInt(NDArrayFromFlatInt([1, 2, 3, 4, 5, 6], [2, 3]),
      NDArrayFromFlatInt([10, 20, 30], [3])),
    'broadcast add int golden');
  CheckIntArray([2, 4, 6, 12, 15, 18],
    NDArrayMulInt(NDArrayFromFlatInt([1, 2, 3, 4, 5, 6], [2, 3]),
      NDArrayFromFlatInt([2, 3], [2, 1])), 'broadcast mul int golden');
  CheckIntArray([9, 18, 27],
    NDArraySubInt(NDArrayFromFlatInt([10, 20, 30], [3]),
      NDArrayFromFlatInt([1, 2, 3], [3])), 'sub int golden');
  CheckIntArray([-1, 2, -3],
    NDArrayNegInt(NDArrayFromFlatInt([1, -2, 3], [3])), 'neg int golden');
  CheckIntArray([6, 7, 8],
    NDArrayAddScalarInt(NDArrayFromFlatInt([1, 2, 3], [3]), 5),
    'add scalar int golden');
  CheckIntArray([-4, -3, -2],
    NDArraySubScalarInt(NDArrayFromFlatInt([1, 2, 3], [3]), 5),
    'sub scalar int golden');
  CheckIntArray([3, 6, 9],
    NDArrayMulScalarInt(NDArrayFromFlatInt([1, 2, 3], [3]), 3),
    'mul scalar int golden');
  R := NDArrayDivInt(NDArrayFromFlatInt([7, 8], [2]),
    NDArrayFromFlatInt([2, 4], [2]));
  Check(R.Dtype = dtFloat64, 'div int dtype float64 golden');
  CheckArray([3.5, 2.0], R, 'div int golden');
  R := NDArrayDivInt(NDArrayFromFlatInt([1, 0], [2]),
    NDArrayFromFlatInt([0, 0], [2]));
  Check(IsInfinite(R.Data[0]) and (R.Data[0] > 0), 'div int by zero inf golden');
  Check(IsNan(R.Data[1]), 'div int zero by zero nan golden');
  Check(IsInfinite(NDArrayDiv(NDArrayFromFlat([1.0], [1]),
    NDArrayZeros([1])).Data[0]), 'float div by zero inf golden');

  // int64 wrap-on-overflow (NumPy semantics), also under -Co
  Check(NDArrayGetInt(NDArrayAddInt(NDArrayFromFlatInt(
    [9223372036854775807], [1]), NDArrayFromFlatInt([1], [1])), [0]) =
    -9223372036854775807 - 1, 'add int overflow wraps golden');
  Check(NDArrayGetInt(NDArrayMulInt(NDArrayFromFlatInt(
    [4611686018427387904], [1]), NDArrayFromFlatInt([4], [1])), [0]) = 0,
    'mul int overflow wraps golden');
  Check(NDArrayGetInt(NDArrayNegInt(NDArrayFromFlatInt(
    [-9223372036854775807 - 1], [1])), [0]) = -9223372036854775807 - 1,
    'neg int min wraps golden');
  Check(NDArraySumAllInt(NDArrayFromFlatInt(
    [9223372036854775807, 1], [2])) = -9223372036854775807 - 1,
    'sum int overflow wraps golden');

  Check(NDArray.NDArraySumAllInt(NDArray.NDArrayFromFlatInt([], [0])) = 0,
    'sum of an empty int array');
  Check(NDArray.NDArraySumAllBool(NDArray.NDArrayFromFlatBool([], [0])) = 0,
    'sum of an empty bool array');

  // int reductions
  AI := NDArrayFromFlatInt([1, 2, 3, 4, 5, 6], [2, 3]);
  Check(NDArraySumAllInt(AI) = 21, 'sum all int golden');
  CheckNear(21.0, NDArraySumAll(AI), 'sum all over int golden');
  CheckNear(2.5, NDArrayMeanAll(NDArrayFromFlatInt([1, 2, 3, 4], [4])),
    'mean all over int golden');
  Check(NDArrayMinAllInt(NDArrayFromFlatInt([3, -1, 2], [3])) = -1,
    'min all int golden');
  Check(NDArrayMaxAllInt(NDArrayFromFlatInt([3, -1, 2], [3])) = 3,
    'max all int golden');
  Check(NDArrayArgMinFlatInt(NDArrayFromFlatInt([3, -1, 2], [3])) = 1,
    'argmin int golden');
  Check(NDArrayArgMaxFlatInt(NDArrayFromFlatInt([3, 9, 2], [3])) = 1,
    'argmax int golden');
  CheckIntArray([5, 7, 9], NDArraySumAxisInt(AI, 0), 'sum axis0 int golden');
  CheckIntArray([6, 15], NDArraySumAxisInt(AI, 1), 'sum axis1 int golden');
  CheckIntArray([0, 1, 2],
    NDArrayMinAxisInt(NDArrayFromFlatInt([3, 1, 2, 0, 5, 4], [2, 3]), 0),
    'min axis0 int golden');
  CheckIntArray([3, 5],
    NDArrayMaxAxisInt(NDArrayFromFlatInt([3, 1, 2, 0, 5, 4], [2, 3]), 1),
    'max axis1 int golden');

  // conversions
  CheckIntArray([1, -1, 2, -2, 0],
    NDArrayToInt64(NDArrayFromFlat([1.9, -1.9, 2.5, -2.5, 0.0], [5])),
    'float to int trunc golden');
  CheckArray([1.0, -2.0],
    NDArrayToFloat64(NDArrayFromFlatInt([1, -2], [2])), 'int to float golden');
  CheckIntArray([1, 0, 1],
    NDArrayToInt64(NDArrayFromFlatBool([True, False, True], [3])),
    'bool to int golden');
  CheckBoolArray([False, True, True],
    NDArrayToBool(NDArrayFromFlatInt([0, 3, -2], [3])), 'int to bool golden');
  CheckBoolArray([False, True, True],
    NDArrayToBool(NDArrayFromFlat([0.0, 0.5, -1.25], [3])),
    'float to bool golden');

  // bool constructors / logic / reductions
  CheckBoolArray([False, False, False], NDArrayZerosBool([3]),
    'zeros bool golden');
  CheckBoolArray([True, True], NDArrayOnesBool([2]), 'ones bool golden');
  CheckBoolArray([True, True, True, True], NDArrayFullBool([2, 2], True),
    'full bool golden');
  AB := NDArrayFromFlatBool([True, False, True], [3]);
  Check(NDArrayGetBool(AB, [2]), 'get bool golden');
  NDArraySetBool(AB, [1], True);
  Check(NDArrayGetBool(AB, [1]), 'set bool golden');
  NDArraySetBool(AB, [1], False);
  CheckBoolArray([True, False, False],
    NDArrayLogicalAnd(AB, NDArrayFromFlatBool([True, True, False], [3])),
    'logical and golden');
  CheckBoolArray([True, False, True],
    NDArrayLogicalOr(AB, NDArrayFromFlatBool([False, False, True], [3])),
    'logical or golden');
  CheckBoolArray([False, True, False], NDArrayLogicalNot(AB),
    'logical not golden');
  CheckBoolArray([True, False, False, False],
    NDArrayLogicalAnd(NDArrayFromFlatBool([True, False], [2, 1]),
      NDArrayFromFlatBool([True, False], [2])), 'logical and broadcast golden');
  Check(NDArraySumAllBool(NDArrayFromFlatBool(
    [True, False, True, True], [4])) = 3, 'sum bool golden');
  CheckNear(3.0, NDArraySumAll(NDArrayFromFlatBool(
    [True, False, True, True], [4])), 'sum all over bool golden');

  // shape ops preserve dtype
  CheckIntArray([1, 4, 2, 5, 3, 6],
    NDArrayTranspose(NDArrayFromFlatInt([1, 2, 3, 4, 5, 6], [2, 3])),
    'transpose int golden');
  CheckShape([6], NDArrayReshape(AI, [-1]), 'reshape int shape golden');
  CheckIntArray([1, 2, 3, 4, 5, 6], NDArrayFlatten(AI), 'flatten int golden');
  CheckIntArray([1, 2, 3, 4, 5, 6],
    NDArrayConcatenate(NDArrayFromFlatInt([1, 2, 3], [1, 3]),
      NDArrayFromFlatInt([4, 5, 6], [1, 3]), 0), 'concat int golden');
  BI := NDArrayCopy(AI);
  Check(NDArrayEqual(AI, BI), 'equal int copy golden');
  NDArraySetInt(BI, [0, 0], 999);
  Check(NDArrayGetInt(AI, [0, 0]) = 1, 'int copy is deep');
  Check(not NDArrayEqual(AI, NDArrayToFloat64(AI)),
    'equal cross-dtype false golden');
  Check(NDArrayEqual(AB, NDArrayCopy(AB)), 'equal bool copy golden');

  // dtype guards raise
  Raised := False;
  try
    NDArrayAdd(AI, AI);
  except
    on E: ENDArrayError do
      Raised := True;
  end;
  Check(Raised, 'float add on int raises');
  Raised := False;
  try
    NDArrayAddInt(A, A);
  except
    on E: ENDArrayError do
      Raised := True;
  end;
  Check(Raised, 'int add on float raises');
  Raised := False;
  try
    NDArrayGetInt(A, [0, 0]);
  except
    on E: ENDArrayError do
      Raised := True;
  end;
  Check(Raised, 'get int on float raises');
  Raised := False;
  try
    NDArrayGet(AI, [0, 0]);
  except
    on E: ENDArrayError do
      Raised := True;
  end;
  Check(Raised, 'get float on int raises');
  Raised := False;
  try
    NDArrayMinAll(AI);
  except
    on E: ENDArrayError do
      Raised := True;
  end;
  Check(Raised, 'float min on int raises');
  Raised := False;
  try
    NDArrayMatMul(AI, AI);
  except
    on E: ENDArrayError do
      Raised := True;
  end;
  Check(Raised, 'matmul on int raises');
  Raised := False;
  try
    NDArrayConcatenate(AI, A, 0);
  except
    on E: ENDArrayError do
      Raised := True;
  end;
  Check(Raised, 'concat mixed dtype raises');
  Raised := False;
  try
    NDArrayLogicalAnd(AI, AI);
  except
    on E: ENDArrayError do
      Raised := True;
  end;
  Check(Raised, 'logical and on int raises');
  Raised := False;
  try
    NDArrayAddScalar(AI, 1.0);
  except
    on E: ENDArrayError do
      Raised := True;
  end;
  Check(Raised, 'float scalar add on int raises');
  Raised := False;
  try
    NDArraySumAxis(AI, 0);
  except
    on E: ENDArrayError do
      Raised := True;
  end;
  Check(Raised, 'float sum axis on int raises');
  Raised := False;
  try
    NDArrayMeanAxis(AI, 1);
  except
    on E: ENDArrayError do
      Raised := True;
  end;
  Check(Raised, 'float mean axis on int raises');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
