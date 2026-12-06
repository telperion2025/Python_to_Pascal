program test_tp_ndarray;

{ Console test runner for the tp_ndarray unit (Turbo Pascal).
  Goldens mirror NumPy behaviour (see FPC NDArray tests).
  Build: fpc test_tp_ndarray.pas
  Exits 0 on success, 1 on failure. }

{$mode tp}

uses tp_ndarray;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  A, B, R: tp_NdVal;
  Flat: tp_FlatData;
  I: Integer;

procedure Check(Cond: Boolean; Msg: TMsg);
begin
  if Cond then
    PassCount := PassCount + 1
  else
  begin
    FailCount := FailCount + 1;
    WriteLn('FAIL: ', Msg);
  end;
end;

procedure CheckNear(Expected, Actual: Double; Msg: TMsg);
var
  Diff: Double;
begin
  Diff := Expected - Actual;
  if Diff < 0.0 then
    Diff := -Diff;
  Check(Diff <= 1.0E-12, Msg);
end;

procedure CheckFlat(var X: tp_NdVal;
  const Expected: array of Double; N: Integer; Msg: TMsg);
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := tp_NDSize(X) = N;
  if Ok then
    for I := 0 to N - 1 do
      if X.Data[I] <> Expected[I] then
        Ok := False;
  Check(Ok, Msg);
end;

procedure Fill123456;
begin
  Flat.Count := 6;
  for I := 0 to 5 do
    Flat.Data[I] := I + 1;
  tp_NDFromFlat(Flat, 2, 3, 0, A);
end;

begin
  PassCount := 0;
  FailCount := 0;

  Check(tp_NDInit(A, 2, 3, 0), 'init 2x3 ok');
  Check(tp_NDDims(A) = 2, 'dims golden');
  Check(tp_NDShapeDim(A, 1) = 3, 'shape dim golden');
  Check(tp_NDShapeDim(A, -1) = 3, 'shape dim negative axis golden');
  tp_NDZeros(A);
  CheckNear(0.0, tp_NDSumAll(A), 'zeros sum golden');
  tp_NDOnes(A);
  CheckNear(6.0, tp_NDSumAll(A), 'ones sum golden');
  tp_NDFill(A, 7.5);
  CheckNear(7.5, A.Data[5], 'fill golden');

  Fill123456;
  Check(tp_NDSize(A) = 6, 'size golden');
  CheckNear(5.0, tp_NDGet3(A, 1, 1, 0), 'get golden');
  Check(tp_NDSet3(A, 0, 2, 0, 30.0), 'set ok');
  CheckNear(30.0, tp_NDGet3(A, 0, 2, 0), 'get after set golden');
  Fill123456;

  tp_NDArange(1.0, 8.0, 2.0, R);
  CheckFlat(R, [1.0, 3.0, 5.0, 7.0], 4, 'arange golden');

  tp_NDAddScalar(A, 1.0, R);
  CheckFlat(R, [2.0, 3.0, 4.0, 5.0, 6.0, 7.0], 6, 'add scalar golden');
  tp_NDMulScalar(A, 2.0, R);
  CheckFlat(R, [2.0, 4.0, 6.0, 8.0, 10.0, 12.0], 6, 'mul scalar golden');
  tp_NDNeg(A, R);
  CheckFlat(R, [-1.0, -2.0, -3.0, -4.0, -5.0, -6.0], 6, 'neg golden');

  Flat.Count := 6;
  for I := 0 to 5 do
    Flat.Data[I] := 10.0 * (I + 1);
  tp_NDFromFlat(Flat, 2, 3, 0, B);
  tp_NDAdd(A, B, R);
  CheckFlat(R, [11.0, 22.0, 33.0, 44.0, 55.0, 66.0], 6,
    'add same shape golden');
  tp_NDInit(B, 2, 0, 0);
  tp_NDAdd(A, B, R);
  Check(tp_LastError = tp_NErrMismatch, 'shape mismatch error');

  CheckNear(21.0, tp_NDSumAll(A), 'sum all golden');
  CheckNear(3.5, tp_NDMeanAll(A), 'mean all golden');
  CheckNear(1.0, tp_NDMinAll(A), 'min all golden');
  CheckNear(6.0, tp_NDMaxAll(A), 'max all golden');
  Check(tp_NDSumAxis(A, 0, R), 'sum axis0 ok');
  CheckFlat(R, [5.0, 7.0, 9.0], 3, 'sum axis0 golden');
  Check(tp_NDSumAxis(A, 1, R), 'sum axis1 ok');
  CheckFlat(R, [6.0, 15.0], 2, 'sum axis1 golden');
  Check(tp_NDMeanAxis(A, -1, R), 'mean axis ok');
  CheckFlat(R, [2.0, 5.0], 2, 'mean axis golden');
  Check(tp_NDMinAxis(A, 0, R), 'min axis ok');
  CheckFlat(R, [1.0, 2.0, 3.0], 3, 'min axis golden');
  Check(tp_NDMaxAxis(A, 1, R), 'max axis ok');
  CheckFlat(R, [3.0, 6.0], 2, 'max axis golden');

  { 3-D sum axis1: arange 24 reshape 2x3x4 }
  Flat.Count := 24;
  for I := 0 to 23 do
    Flat.Data[I] := I;
  tp_NDFromFlat(Flat, 2, 3, 4, A);
  Check(tp_NDSumAxis(A, 1, R), 'sum axis 3d ok');
  CheckFlat(R, [12.0, 15.0, 18.0, 21.0, 48.0, 51.0, 54.0, 57.0], 8,
    'sum axis 3d golden');
  tp_NDTranspose(A, R);
  Check((tp_NDShapeDim(R, 0) = 4) and (tp_NDShapeDim(R, 2) = 2),
    'transpose 3d shape golden');
  CheckFlat(R, [0.0, 12.0, 4.0, 16.0, 8.0, 20.0,
    1.0, 13.0, 5.0, 17.0, 9.0, 21.0,
    2.0, 14.0, 6.0, 18.0, 10.0, 22.0,
    3.0, 15.0, 7.0, 19.0, 11.0, 23.0], 24, 'transpose 3d golden');

  Fill123456;
  tp_NDTranspose(A, R);
  CheckFlat(R, [1.0, 4.0, 2.0, 5.0, 3.0, 6.0], 6, 'transpose 2d golden');
  Check(tp_NDReshape(A, -1, 0, 0, R), 'reshape -1 ok');
  Check((tp_NDDims(R) = 1) and (tp_NDShapeDim(R, 0) = 6),
    'reshape -1 shape golden');
  Check(tp_NDReshape(A, 3, 2, 0, R), 'reshape 3x2 ok');
  CheckFlat(R, [1.0, 2.0, 3.0, 4.0, 5.0, 6.0], 6, 'reshape data golden');
  Check(not tp_NDReshape(A, 4, 2, 0, R), 'bad reshape fails');
  tp_NDFlatten(A, R);
  CheckFlat(R, [1.0, 2.0, 3.0, 4.0, 5.0, 6.0], 6, 'flatten golden');

  { Matmul }
  Flat.Count := 4;
  Flat.Data[0] := 1.0;
  Flat.Data[1] := 2.0;
  Flat.Data[2] := 3.0;
  Flat.Data[3] := 4.0;
  tp_NDFromFlat(Flat, 2, 2, 0, A);
  Flat.Data[0] := 5.0;
  Flat.Data[1] := 6.0;
  Flat.Data[2] := 7.0;
  Flat.Data[3] := 8.0;
  tp_NDFromFlat(Flat, 2, 2, 0, B);
  Check(tp_NDMatMul(A, B, R), 'matmul ok');
  CheckFlat(R, [19.0, 22.0, 43.0, 50.0], 4, 'matmul golden');

  { Concat }
  Fill123456;
  Check(tp_NDConcatenate(A, A, 0, R), 'concat axis0 ok');
  CheckFlat(R, [1.0, 2.0, 3.0, 4.0, 5.0, 6.0,
    1.0, 2.0, 3.0, 4.0, 5.0, 6.0], 12, 'concat axis0 golden');
  Check(tp_NDConcatenate(A, A, 1, R), 'concat axis1 ok');
  CheckFlat(R, [1.0, 2.0, 3.0, 1.0, 2.0, 3.0,
    4.0, 5.0, 6.0, 4.0, 5.0, 6.0], 12, 'concat axis1 golden');

  Check(tp_NDEqual(A, A), 'equal golden');
  Check(not tp_NDEqual(A, B), 'not equal golden');

  { Broadcasting goldens }
  Fill123456;
  Flat.Count := 3;
  Flat.Data[0] := 10.0;
  Flat.Data[1] := 20.0;
  Flat.Data[2] := 30.0;
  tp_NDFromFlat(Flat, 3, 0, 0, B);
  tp_NDAdd(A, B, R);
  CheckFlat(R, [11.0, 22.0, 33.0, 14.0, 25.0, 36.0], 6,
    'broadcast add golden');
  Flat.Count := 2;
  Flat.Data[0] := 2.0;
  Flat.Data[1] := 3.0;
  tp_NDFromFlat(Flat, 2, 1, 0, B);
  tp_NDMul(A, B, R);
  CheckFlat(R, [2.0, 4.0, 6.0, 12.0, 15.0, 18.0], 6,
    'broadcast mul column golden');
  Flat.Count := 2;
  Flat.Data[0] := 1.0;
  Flat.Data[1] := 2.0;
  tp_NDFromFlat(Flat, 2, 0, 0, B);
  tp_NDAdd(A, B, R);
  Check(tp_LastError = tp_NErrMismatch,
    'broadcast incompatible error');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
