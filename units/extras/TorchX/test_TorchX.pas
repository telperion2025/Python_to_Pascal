program test_TorchX;

{ Console test runner for TorchX (units/extras). Gradient
  goldens from real PyTorch 2.2.2 in float64 (probed
  2026-12-11; default float32 probes differ in the last
  digits and are not used) and analytic derivatives.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, TestKit, TorchX;

var
  A, B, R, Loss: TTensor;
  Sh: TIntArray;
  FDX, FDPlus, FDMinus: TDoubleArray;
  FDI: Integer;
  FDNum, FDAnalytic, FDEps: Double;
  EMsg: string;
  Caught: Boolean;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
end;

procedure CheckShape(const T: TTensor;
  const Expected: array of Integer; const What: string);
var
  Got: TIntArray;
  I: Integer;
  Ok: Boolean;
begin
  T.GetShape(Got);
  Ok := Length(Got) = Length(Expected);
  if Ok then
    for I := 0 to High(Expected) do
      if Got[I] <> Expected[I] then
        Ok := False;
  Check(Ok, What + Format(' (got dimcount %d)', [Length(Got)]));
end;

procedure CheckNearV(Expected, Actual: Double;
  const What: string);
begin
  Check(Abs(Expected - Actual) <= 1e-9 * (1 + Abs(Expected)),
    What + Format(' (expected %.17g, got %.17g)',
      [Expected, Actual]));
end;

function BuildLoss(V: TTensor): TTensor;
begin
  Result := TensorSumAll(TensorAdd(
    TensorAdd(
      TensorTanh(TensorMulScalar(V, 1.5)),
      TensorExp(TensorNeg(V))),
    TensorAdd(
      TensorPowScalar(V, 2),
      TensorSigmoid(V))));
end;

begin
  { scalar + shapes }
  A := TensorScalar(1.5);
  Check((A.DimCount = 0) and (A.Numel = 1), 'scalar shape golden');
  CheckNearV(1.5, A.FlatAt(0), 'scalar value golden');
  A.Free;

  { pow scalar grad (probed: 12) }
  A := TensorParam([2.0], [1]);
  R := TensorPowScalar(A, 3);
  Loss := TensorSumAll(R);
  TensorBackward(Loss);
  CheckNearV(12.0, A.GradFlatAt(0), 'pow3 grad golden');
  Loss.Free; R.Free; A.Free;

  { matmul grads (probed) }
  A := TensorParam([1, 2, 3, 4], [2, 2]);
  B := TensorParam([5, 6, 7, 8], [2, 2]);
  R := TensorMatMul(A, B);
  CheckNearV(19.0, R.FlatAt(0), 'matmul value golden');
  Loss := TensorSumAll(R);
  TensorBackward(Loss);
  CheckNearV(11.0, A.GradFlatAt(0), 'matmul gradA00 golden');
  CheckNearV(15.0, A.GradFlatAt(1), 'matmul gradA01 golden');
  CheckNearV(4.0, B.GradFlatAt(0), 'matmul gradB00 golden');
  CheckNearV(6.0, B.GradFlatAt(3), 'matmul gradB11 golden');
  Loss.Free; R.Free; A.Free; B.Free;

  { matmul shape mismatch message }
  A := TensorFloat([1, 2, 3, 4, 5, 6], [2, 3]);
  B := TensorFloat([1, 2, 3, 4], [2, 2]);
  ResetCatch;
  try R := TensorMatMul(A, B);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('mat1 and mat2 shapes cannot be multiplied (2x3 and 2x2)',
    EMsg, 'matmul mismatch msg golden');
  A.Free; B.Free;

  { broadcast mul grads (probed) }
  A := TensorParam([1, 2, 3], [3]);
  B := TensorParam([10], [1]);
  R := TensorMul(A, B);
  Loss := TensorSumAll(R);
  TensorBackward(Loss);
  CheckNearV(10.0, A.GradFlatAt(2), 'broadcast mul gradA golden');
  CheckNearV(6.0, B.GradFlatAt(0), 'broadcast mul gradB golden');
  Loss.Free; R.Free; A.Free; B.Free;

  { relu grad at 0 is 0 (probed) }
  A := TensorParam([-1, 0, 2], [3]);
  R := TensorRelu(A);
  Loss := TensorSumAll(R);
  TensorBackward(Loss);
  Check((A.GradFlatAt(0) = 0) and (A.GradFlatAt(1) = 0) and
    (A.GradFlatAt(2) = 1), 'relu grad golden');
  Loss.Free; R.Free; A.Free;

  { unary grads (probed values) }
  A := TensorParam([0.5], [1]);
  R := TensorSigmoid(A);
  Loss := TensorSumAll(R);
  TensorBackward(Loss);
  CheckNearV(0.2350037122015945, A.GradFlatAt(0),
    'sigmoid grad golden');
  Loss.Free; R.Free; A.Free;

  A := TensorParam([0], [1]);
  R := TensorExp(A);
  TensorBackward(TensorSumAll(R));
  CheckNearV(1.0, A.GradFlatAt(0), 'exp grad golden');
  R.Free; A.Free;

  A := TensorParam([2], [1]);
  R := TensorLog(A);
  TensorBackward(TensorSumAll(R));
  CheckNearV(0.5, A.GradFlatAt(0), 'log grad golden');
  R.Free; A.Free;

  A := TensorParam([4], [1]);
  R := TensorSqrt(A);
  TensorBackward(TensorSumAll(R));
  CheckNearV(0.25, A.GradFlatAt(0), 'sqrt grad golden');
  R.Free; A.Free;

  A := TensorParam([0], [1]);
  R := TensorTanh(A);
  TensorBackward(TensorSumAll(R));
  CheckNearV(1.0, A.GradFlatAt(0), 'tanh grad golden');
  R.Free; A.Free;

  { pow tensor grads (probed) }
  A := TensorParam([2], [1]);
  B := TensorParam([3], [1]);
  R := TensorPow(A, B);
  TensorBackward(TensorSumAll(R));
  CheckNearV(12.0, A.GradFlatAt(0), 'pow tensor gradA golden');
  CheckNearV(5.545177444479562, B.GradFlatAt(0),
    'pow tensor gradB golden');
  R.Free; A.Free; B.Free;

  { scalar div grad (probed -1) }
  A := TensorParam([2], [1]);
  R := TensorScalarDiv(4, A);
  TensorBackward(TensorSumAll(R));
  CheckNearV(-1.0, A.GradFlatAt(0), 'scalar div grad golden');
  R.Free; A.Free;

  { clamp grad (probed [0,1,0]) }
  A := TensorParam([-1, 0, 1], [3]);
  R := TensorClamp(A, -0.5, 0.5);
  TensorBackward(TensorSumAll(R));
  Check((A.GradFlatAt(0) = 0) and (A.GradFlatAt(1) = 1) and
    (A.GradFlatAt(2) = 0), 'clamp grad golden');
  R.Free; A.Free;

  { mean axis grad (probed 0.5 everywhere) }
  A := TensorParam([1, 1, 1, 1, 1, 1], [2, 3]);
  R := TensorMeanAxis(A, 0);
  CheckShape(R, [3], 'mean axis shape golden');
  Loss := TensorSumAll(R);
  TensorBackward(Loss);
  CheckNearV(0.5, A.GradFlatAt(4), 'mean axis grad golden');
  Loss.Free; R.Free; A.Free;

  { sum axis keepdim shape }
  A := TensorOnes([2, 3]);
  R := TensorSumAxis(A, 1, True);
  CheckShape(R, [2, 1], 'sum keepdim shape golden');
  R.Free;
  R := TensorSumAxis(A, 1, False);
  CheckShape(R, [2], 'sum no keepdim shape golden');
  R.Free; A.Free;

  { reshape -1 + grad flow }
  A := TensorParam([1, 2, 3, 4, 5, 6], [2, 3]);
  R := TensorReshape(A, [-1]);
  CheckShape(R, [6], 'reshape -1 shape golden');
  TensorBackward(TensorSumAll(R));
  CheckNearV(1.0, A.GradFlatAt(5), 'reshape grad golden');
  R.Free; A.Free;

  { transpose values + grad shape }
  A := TensorParam([1, 2, 3, 4, 5, 6], [2, 3]);
  R := TensorTranspose(A, 0, 1);
  CheckShape(R, [3, 2], 'transpose shape golden');
  CheckNearV(4.0, R.FlatAt(1), 'transpose value golden');
  TensorBackward(TensorSumAll(R));
  CheckNearV(1.0, A.GradFlatAt(4), 'transpose grad golden');
  R.Free; A.Free;

  { composite analytic gradient }
  A := TensorParam([0.7], [1]);
  B := TensorParam([1.3], [1]);
  R := TensorAdd(
    TensorExp(TensorMul(A, B)),
    TensorPowScalar(A, 2));
  TensorBackward(TensorSumAll(R));
  CheckNearV(1.3 * Exp(0.7 * 1.3) + 2 * 0.7, A.GradFlatAt(0),
    'composite gradA golden');
  CheckNearV(0.7 * Exp(0.7 * 1.3), B.GradFlatAt(0),
    'composite gradB golden');
  R.Free; A.Free; B.Free;

  { backward errors }
  A := TensorParam([1, 2], [2]);
  ResetCatch;
  try TensorBackward(A);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('grad can be implicitly created only for scalar outputs',
    EMsg, 'backward nonscalar msg golden');
  A.Free;
  A := TensorFloat([1], [1]);
  ResetCatch;
  try TensorBackward(TensorSumAll(A));
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('element 0 of tensors does not require grad and does not have a grad_fn',
    EMsg, 'backward nograd msg golden');
  A.Free;

  { detach + no_grad }
  A := TensorParam([3], [1]);
  R := A.Detach;
  Check(not R.RequiresGrad, 'detach no grad golden');
  R.Free;
  SetGradEnabled(False);
  R := TensorMulScalar(A, 2);
  Check(not R.RequiresGrad, 'no_grad disables tape golden');
  SetGradEnabled(True);
  R.Free; A.Free;

  { int tensor path }
  A := TensorInt([1, 2], [2]);
  B := TensorInt([3, 4], [2]);
  R := TensorAdd(A, B);
  Check((R.FlatIntAt(0) = 4) and (R.FlatIntAt(1) = 6),
    'int add golden');
  Check(not R.IsFloat64, 'int dtype golden');
  R.Free; A.Free; B.Free;

  { factories }
  A := TensorZeros([2, 3]);
  Check((A.Numel = 6) and (A.FlatAt(5) = 0), 'zeros golden');
  A.Free;
  A := TensorEye(3);
  Check((A.FlatAt(0) = 1) and (A.FlatAt(1) = 0) and
    (A.FlatAt(4) = 1), 'eye golden');
  A.Free;
  A := TensorArange(0, 3, 1);
  Check((A.Numel = 3) and (A.FlatAt(2) = 2), 'arange golden');
  A.Free;
  A := TensorRandn([4], 42);
  B := TensorRandn([4], 42);
  Check(A.FlatAt(0) = B.FlatAt(0), 'randn seeded reproducible golden');
  A.Free; B.Free;

  { finite-difference cross-check (central diff, eps=1e-6) }
  begin
    SetLength(FDX, 3);
    FDX[0] := 0.3; FDX[1] := -0.7; FDX[2] := 1.2;
    FDEps := 1e-6;
    SetGradEnabled(False);
    for FDI := 0 to 2 do
    begin
      FDPlus := Copy(FDX); FDPlus[FDI] := FDPlus[FDI] + FDEps;
      FDMinus := Copy(FDX); FDMinus[FDI] := FDMinus[FDI] - FDEps;
      A := TensorFloat(FDPlus, [3]);
      R := BuildLoss(A);
      FDNum := R.FlatAt(0);
      R.Free; A.Free;
      A := TensorFloat(FDMinus, [3]);
      R := BuildLoss(A);
      FDNum := (FDNum - R.FlatAt(0)) / (2 * FDEps);
      R.Free; A.Free;
      SetGradEnabled(True);
      A := TensorParam(FDX, [3]);
      R := BuildLoss(A);
      TensorBackward(R);
      FDAnalytic := A.GradFlatAt(FDI);
      Check(Abs(FDNum - FDAnalytic) <=
        1e-5 * (1 + Abs(FDAnalytic)),
        Format('finite diff grad[%d] (numeric %.17g, analytic %.17g)',
          [FDI, FDNum, FDAnalytic]));
      R.Free; A.Free;
      SetGradEnabled(False);
    end;
    SetGradEnabled(True);
  end;

  TensorClearTape;
  if TestFinish <> 0 then
    Halt(1);
end.
