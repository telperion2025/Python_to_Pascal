program test_NDArray;

{ Console test runner for the NDArray unit.
  Golden values were generated from real NumPy 2.5.4 on 2026-12-06.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}

uses
  SysUtils, NDArray;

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

var
  A, B, C, R: TNDArray;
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

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
