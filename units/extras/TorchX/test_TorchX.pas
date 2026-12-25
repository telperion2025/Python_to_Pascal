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
  A, B, R, Loss, TX, TY: TTensor;
  Sh: TIntArray;
  FDX, FDPlus, FDMinus: TDoubleArray;
  FDI: Integer;
  FDNum, FDAnalytic, FDEps: Double;
  Lin: TLinear;
  Seq: TSequential;
  Mod1: TModule;
  OptS: TSGD;
  OptA: TAdam;
  FFirstLoss, FFinalLoss: Double;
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

  { ---- part 2: softmax / losses / nn / optimizers ---- }

  { softmax values (probed float64) }
  A := TensorFloat([1, 2, 3, 1, 1, 1], [2, 3]);
  R := TensorSoftmax(A, 1);
  CheckNearV(0.09003057317038045, R.FlatAt(0),
    'softmax value golden');
  CheckNearV(0.6652409557748218, R.FlatAt(2),
    'softmax value2 golden');
  CheckNearV(0.3333333333333333, R.FlatAt(4),
    'softmax uniform golden');
  R.Free; A.Free;

  { softmax weighted grad (probed) }
  A := TensorParam([1, 2, 3, 1, 1, 1], [2, 3]);
  B := TensorFloat([1, 0, 0, 0, 2, 0], [2, 3]);
  R := TensorSoftmax(A, 1);
  Loss := TensorSumAll(TensorMul(R, B));
  TensorBackward(Loss);
  CheckNearV(0.08192506906499322, A.GradFlatAt(0),
    'softmax grad golden');
  CheckNearV(-0.059892024544818914, A.GradFlatAt(2),
    'softmax grad2 golden');
  CheckNearV(0.4444444444444445, A.GradFlatAt(4),
    'softmax grad3 golden');
  Loss.Free; R.Free; A.Free; B.Free;

  { log-softmax values + grad (probed) }
  A := TensorParam([1, 2, 3], [1, 3]);
  R := TensorLogSoftmax(A, 1);
  CheckNearV(-2.4076059644443806, R.FlatAt(0),
    'log_softmax value golden');
  CheckNearV(-0.4076059644443804, R.FlatAt(2),
    'log_softmax value2 golden');
  B := TensorFloat([1, 0, 0], [1, 3]);
  Loss := TensorSumAll(TensorMul(R, B));
  TensorBackward(Loss);
  CheckNearV(0.9099694268296196, A.GradFlatAt(0),
    'log_softmax grad golden');
  CheckNearV(-0.24472847105479764, A.GradFlatAt(1),
    'log_softmax grad2 golden');
  Loss.Free; R.Free; A.Free; B.Free;

  { cross-entropy value + grad (probed) }
  A := TensorParam([2, 0.5, -1, 0.1, 0.2, 0.3], [2, 3]);
  R := LossCrossEntropy(A, [0, 2]);
  CheckNearV(0.6216270724432006, R.FlatAt(0),
    'cross_entropy value golden');
  TensorBackward(R);
  CheckNearV(-0.10720148270536206, A.GradFlatAt(0),
    'cross_entropy grad golden');
  CheckNearV(0.08764519607001835, A.GradFlatAt(1),
    'cross_entropy grad2 golden');
  CheckNearV(-0.3164172994445372, A.GradFlatAt(5),
    'cross_entropy grad3 golden');
  R.Free; A.Free;

  { cross-entropy errors (probed messages) }
  A := TensorFloat([1, 1, 1, 1, 1, 1], [2, 3]);
  ResetCatch;
  try R := LossCrossEntropy(A, [0, 5]);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Target 5 is out of bounds.', EMsg,
    'cross_entropy label msg golden');
  ResetCatch;
  try R := LossCrossEntropy(A, [0]);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('Expected input batch_size (2) to match target batch_size (1)',
    EMsg, 'cross_entropy batch msg golden');
  A.Free;

  { MSE value + grad (probed) }
  A := TensorParam([1, 2, 4], [3]);
  B := TensorFloat([1, 1, 1], [3]);
  R := LossMSE(A, B);
  CheckNearV(3.3333333333333335, R.FlatAt(0), 'mse value golden');
  TensorBackward(R);
  CheckNearV(0.6666666666666666, A.GradFlatAt(1),
    'mse grad golden');
  CheckNearV(2.0, A.GradFlatAt(2), 'mse grad2 golden');
  R.Free; A.Free; B.Free;

  { L1 value (probed) + abs grad (probed) }
  A := TensorFloat([1, 2, 4], [3]);
  B := TensorFloat([1, 1, 1], [3]);
  R := LossL1(A, B);
  CheckNearV(1.3333333333333333, R.FlatAt(0), 'l1 value golden');
  R.Free; A.Free; B.Free;
  A := TensorParam([-2, 0, 3], [3]);
  R := TensorAbs(A);
  TensorBackward(TensorSumAll(R));
  Check((A.GradFlatAt(0) = -1) and (A.GradFlatAt(1) = 0) and
    (A.GradFlatAt(2) = 1), 'abs grad golden');
  R.Free; A.Free;

  { Linear forward with known weights (probed) }
  A := TensorParam([1, 0, -1, 0.5, 0.5, 0.5], [2, 3]);
  B := TensorParam([0.1, -0.2], [2]);
  Lin := TLinear.CreateWith(A, B);
  Check(Lin.ParamCount = 2, 'linear param count golden');
  Check((Lin.InFeatures = 3) and (Lin.OutFeatures = 2),
    'linear features golden');
  TX := TensorFloat([1, 2, 3], [1, 3]);
  R := Lin.Forward(TX);
  CheckNearV(-1.9, R.FlatAt(0), 'linear forward golden');
  CheckNearV(2.8, R.FlatAt(1), 'linear forward2 golden');
  TensorBackward(TensorSumAll(R));
  CheckNearV(2.0, A.GradFlatAt(1), 'linear weight grad golden');
  CheckNearV(1.0, B.GradFlatAt(0), 'linear bias grad golden');
  R.Free;

  { Sequential(Linear, ReLU) + training flag + ZeroGrad }
  Seq := TSequential.Create;
  Seq.AddModule(Lin);
  Mod1 := TReluModule.Create;
  Seq.AddModule(Mod1);
  Check(Length(Seq.ParametersList) = 2,
    'sequential params golden');
  R := Seq.Forward(TX);
  CheckNearV(0.0, R.FlatAt(0), 'sequential relu golden');
  CheckNearV(2.8, R.FlatAt(1), 'sequential relu2 golden');
  R.Free;
  Seq.SetTraining(False);
  Check((not Seq.IsTraining) and
    (not Seq.ModuleAt(0).IsTraining),
    'training flag propagation golden');
  Seq.SetTraining(True);
  Seq.ZeroGrad;
  Check(not A.HasGrad, 'module zerograd golden');
  Seq.Free;
  TX.Free;

  { seeded Linear reproducibility + bias zero }
  Lin := TLinear.Create(4, 3, 7);
  Check((Lin.BiasTensor.FlatAt(0) = 0) and
    (Lin.WeightTensor.Numel = 12), 'linear init golden');
  A := Lin.WeightTensor;
  Lin.Free;
  Lin := TLinear.Create(4, 3, 7);
  Check(A.FlatAt(0) = Lin.WeightTensor.FlatAt(0),
    'linear seeded reproducible golden');
  Lin.Free;

  { Flatten module shapes }
  A := TensorOnes([2, 3, 4]);
  Mod1 := TFlattenModule.Create;
  R := Mod1.Forward(A);
  CheckShape(R, [2, 12], 'flatten shape golden');
  R.Free;
  Mod1.Free;
  Mod1 := TFlattenModule.Create(0);
  R := Mod1.Forward(A);
  CheckShape(R, [24], 'flatten0 shape golden');
  R.Free; Mod1.Free; A.Free;

  { Sigmoid module smoke }
  Mod1 := TSigmoidModule.Create;
  A := TensorFloat([-1, 0, 1], [3]);
  R := Mod1.Forward(A);
  CheckNearV(0.5, R.FlatAt(1), 'sigmoid module golden');
  R.Free; A.Free; Mod1.Free;

  { SGD two steps with momentum (probed) }
  A := TensorParam([1, 2], [2]);
  B := TensorFloat([0.5, -1], [2]);
  OptS := TSGD.Create([A], 0.1, 0.9, 0);
  for FDI := 1 to 2 do
  begin
    OptS.ZeroGrad;
    Loss := TensorSumAll(TensorMul(A, B));
    TensorBackward(Loss);
    OptS.Step;
    if FDI = 1 then
    begin
      CheckNearV(0.95, A.FlatAt(0), 'sgd step1 golden');
      CheckNearV(2.1, A.FlatAt(1), 'sgd step1b golden');
    end
    else
    begin
      CheckNearV(0.855, A.FlatAt(0), 'sgd step2 golden');
      CheckNearV(2.29, A.FlatAt(1), 'sgd step2b golden');
    end;
    Loss.Free;
  end;
  OptS.Free; A.Free; B.Free;

  { SGD weight-decay step (probed) }
  A := TensorParam([1], [1]);
  B := TensorFloat([0.5], [1]);
  OptS := TSGD.Create([A], 0.1, 0, 0.1);
  Loss := TensorSumAll(TensorMul(A, B));
  TensorBackward(Loss);
  OptS.Step;
  CheckNearV(0.94, A.FlatAt(0), 'sgd wd golden');
  Loss.Free; OptS.Free; A.Free; B.Free;

  { Adam two steps (probed) }
  A := TensorParam([1], [1]);
  B := TensorFloat([0.5], [1]);
  OptA := TAdam.Create([A], 0.1);
  FDPlus := nil;
  SetLength(FDPlus, 2);
  FDPlus[0] := 0.900000002;
  FDPlus[1] := 0.8000000040000006;
  for FDI := 1 to 2 do
  begin
    OptA.ZeroGrad;
    Loss := TensorSumAll(TensorMul(A, B));
    TensorBackward(Loss);
    OptA.Step;
    CheckNearV(FDPlus[FDI - 1], A.FlatAt(0),
      Format('adam step%d golden', [FDI]));
    Loss.Free;
  end;
  OptA.Free; A.Free; B.Free;

  { Adam weight-decay step (probed) }
  A := TensorParam([1], [1]);
  B := TensorFloat([0.5], [1]);
  OptA := TAdam.Create([A], 0.1, 0.9, 0.999, 1e-8, 0.1);
  Loss := TensorSumAll(TensorMul(A, B));
  TensorBackward(Loss);
  OptA.Step;
  CheckNearV(0.9000000016666666, A.FlatAt(0),
    'adam wd golden');
  Loss.Free; OptA.Free; A.Free; B.Free;

  { end-to-end training: fit y = 2x + 1 with SGD }
  A := TensorParam([0], [1, 1]);
  B := TensorParam([0], [1]);
  Lin := TLinear.CreateWith(A, B);
  TX := TensorFloat([0, 1, 2, 3], [4, 1]);
  TY := TensorFloat([1, 3, 5, 7], [4, 1]);
  OptS := TSGD.Create(Lin.ParametersList, 0.05, 0.9, 0);
  for FDI := 1 to 100 do
  begin
    Lin.ZeroGrad;
    R := Lin.Forward(TX);
    Loss := LossMSE(R, TY);
    if FDI = 1 then
      FFirstLoss := Loss.FlatAt(0);
    TensorBackward(Loss);
    OptS.Step;
    R.Free;
  end;
  FFinalLoss := Loss.FlatAt(0);
  Check(FFinalLoss < FFirstLoss * 0.1,
    Format('training reduces loss (first %.6g final %.6g)',
      [FFirstLoss, FFinalLoss]));
  Check(Abs(A.FlatAt(0) - 2) < 0.5,
    Format('training recovers slope (got %.6g)', [A.FlatAt(0)]));
  Loss.Free; OptS.Free; Lin.Free; TX.Free; TY.Free;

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
  { whole numbers with a scalar: a division and a fraction give a float }
  A := TorchX.TensorInt([6, -3], [2]);
  R := TorchX.TensorDivScalar(A, 2);
  Check(R.IsFloat64 and (R.FlatAt(0) = 3) and (R.FlatAt(1) = -1.5),
    'int tensor / scalar');
  R.Free;
  R := TorchX.TensorScalarDiv(12, A);
  Check(R.IsFloat64 and (R.FlatAt(0) = 2) and (R.FlatAt(1) = -4),
    'scalar / int tensor');
  R.Free;
  R := TorchX.TensorScalarSub(10, A);
  Check(not R.IsFloat64 and (R.FlatAt(0) = 4) and (R.FlatAt(1) = 13),
    'scalar - int tensor');
  R.Free;
  R := TorchX.TensorAddScalar(A, 1.5);
  Check(R.IsFloat64 and (R.FlatAt(0) = 7.5) and (R.FlatAt(1) = -1.5),
    'int tensor + fraction');
  R.Free;
  R := TorchX.TensorMulScalar(A, 2);
  Check(not R.IsFloat64 and (R.FlatAt(0) = 12) and (R.FlatAt(1) = -6),
    'int tensor * whole number');
  R.Free; A.Free;

  if TestFinish <> 0 then
    Halt(1);
end.
