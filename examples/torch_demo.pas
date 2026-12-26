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
  { the parameters that are learned: one weight and one bias, both 0 }
  W := TorchX.TensorParam([0], [1, 1]);
  B := TorchX.TensorParam([0], [1]);
  { the layer computes X * W + B }
  Lin := TLinear.CreateWith(W, B);
  { four examples with one feature each, and the values of 2x + 1 }
  X := TorchX.TensorFloat([0, 1, 2, 3], [4, 1]);
  Y := TorchX.TensorFloat([1, 3, 5, 7], [4, 1]);
  { a learning rate of 0.05 and a momentum of 0.9, without weight decay }
  Opt := TSGD.Create(Lin.ParametersList, 0.05, 0.9, 0);
  FirstLoss := 0;
  for I := 1 to 100 do
  begin
    { gradients add up, so those of the last step are cleared }
    Lin.ZeroGrad;
    { the forecast, and how far it is from the truth }
    R := Lin.Forward(X);
    Loss := TorchX.LossMSE(R, Y);
    if I = 1 then
      FirstLoss := Loss.FlatAt(0);
    { the gradients of the loss for W and B }
    TorchX.TensorBackward(Loss);
    { moves W and B a little against their gradients }
    Opt.Step;
    R.Free;
  end;
  WriteLn('initial loss: ', Json.PythonFloatRepr(FirstLoss));
  WriteLn('final loss:   ',
    Json.PythonFloatRepr(Loss.FlatAt(0)));
  WriteLn('learned w = ', Json.PythonFloatRepr(W.FlatAt(0)),
    '  b = ', Json.PythonFloatRepr(B.FlatAt(0)),
    '  (true: w=2, b=1)');
  { a module does not free its parameters: W and B stay until the program ends
    }
  Loss.Free;
  Opt.Free;
  Lin.Free;
  X.Free;
  Y.Free;
end.
