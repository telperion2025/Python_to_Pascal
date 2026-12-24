program torch_demo;

{ TorchX demo: fit y = 2x + 1 by gradient descent with a
  Linear layer, MSE loss and SGD (momentum). Deterministic:
  weights start at 0, so the run is reproducible. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, TorchX, Json;

var
  W, B, X, Y, R, Loss: TTensor;
  Lin: TLinear;
  Opt: TSGD;
  I: Integer;
  FirstLoss: Double;

begin
  W := TorchX.TensorParam([0], [1, 1]);
  B := TorchX.TensorParam([0], [1]);
  Lin := TLinear.CreateWith(W, B);
  X := TorchX.TensorFloat([0, 1, 2, 3], [4, 1]);
  Y := TorchX.TensorFloat([1, 3, 5, 7], [4, 1]);
  Opt := TSGD.Create(Lin.ParametersList, 0.05, 0.9, 0);
  FirstLoss := 0;
  for I := 1 to 100 do
  begin
    Lin.ZeroGrad;
    R := Lin.Forward(X);
    Loss := TorchX.LossMSE(R, Y);
    if I = 1 then
      FirstLoss := Loss.FlatAt(0);
    TorchX.TensorBackward(Loss);
    Opt.Step;
    R.Free;
  end;
  WriteLn('initial loss: ', Json.PythonFloatRepr(FirstLoss));
  WriteLn('final loss:   ',
    Json.PythonFloatRepr(Loss.FlatAt(0)));
  WriteLn('learned w = ', Json.PythonFloatRepr(W.FlatAt(0)),
    '  b = ', Json.PythonFloatRepr(B.FlatAt(0)),
    '  (true: w=2, b=1)');
  Loss.Free;
  Opt.Free;
  Lin.Free;
  X.Free;
  Y.Free;
end.
