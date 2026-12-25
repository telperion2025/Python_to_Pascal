program test_NeuralNets;

{ Tests for the NeuralNets units. Goldens come from
  src/neuralnets_goldens.py, which is described there. Exits 1 if a check
  fails. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, PyTypes, TestKit, Json, NumpyRandom, NeuralNets,
  NeuralLayers, NeuralRecurrent, NeuralAttention, NeuralTraining,
  NeuralSeries;

{$I neuralnets_goldens.inc}

var
  G: TGraph;

{ ---- Goldens ---- }

function Golden(const Name: string): TDoubleArray;
var
  V: TJsonValue;
  I, K: Integer;
begin
  Result := nil;
  for I := 0 to High(NnNames) do
    if NnNames[I] = Name then
    begin
      V := Json.JsonParse(NnExpected[I]);
      SetLength(Result, Length(V.Items));
      for K := 0 to High(Result) do
        Result[K] := V.Items[K].NumberValue;
      Exit;
    end;
  TestKit.Check(False, 'no golden ' + Name);
end;

procedure Compare(const Name: string; const Actual: TDoubleArray;
  Tolerance: Double = 1e-10);
var
  Expected: TDoubleArray;
  Away: Double;
  I: Integer;
begin
  Expected := Golden(Name);
  TestKit.CheckInt(Length(Expected), Length(Actual), Name + ': length');
  if Length(Expected) <> Length(Actual) then
    Exit;
  Away := 0.0;
  for I := 0 to High(Expected) do
    Away := Math.Max(Away, Abs(Expected[I] - Actual[I]) / Math.Max(1.0,
      Abs(Expected[I])));
  TestKit.Check(Away <= Tolerance, Format('%s: away by %.3g', [Name, Away]));
end;

{ The generator of the Python script }
function Series(Count: Integer; Seed: Int64): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
  begin
    Seed := (Seed * 1103515245 + 12345) mod 2147483648;
    Result[I] := ((Seed shr 16) mod 2048 - 1024) / 1024;
  end;
end;

{ An input that wants a gradient; G frees it }
function Given(const Shape: array of Integer; Seed: Integer): TTensor;
begin
  Result := G.Input(Series(NeuralNets.ShapeSize(Shape), Seed), Shape);
  Result.NeedsGrad := True;
end;

procedure Fill(Module: TModule; Seed: Integer);
var
  Names: TStringArray;
  States: TTensors;
  I, K: Integer;
begin
  Names := Module.StateNames;
  States := Module.State;
  for I := 0 to High(States) do
  begin
    States[I].Data := Series(States[I].Size, Seed + I);
    for K := 0 to States[I].Size - 1 do
    begin
      States[I].Data[K] := States[I].Data[K] / 2;
      if Pos('running_var', Names[I]) > 0 then
        States[I].Data[K] := Abs(States[I].Data[K]) + 0.5;
    end;
  end;
end;

function Dot(const A, B: TDoubleArray): Double;
var
  I: Integer;
begin
  Result := 0.0;
  for I := 0 to High(A) do
    Result := Result + A[I] * B[I];
end;

{ The outputs, the gradients of the inputs and a digest of those of the
  parameters }
procedure Judge(const Name: string; const Outputs, Inputs: array of TTensor;
  Module: TModule = nil);
var
  Loss, T: TTensor;
  Seen: TDoubleArray;
  Parameters: TTensors;
  I: Integer;
begin
  Loss := nil;
  Seen := nil;
  for I := 0 to High(Outputs) do
  begin
    T := G.Sum(G.Mul(Outputs[I], G.Input(Series(Outputs[I].Size, 900 + I),
      Outputs[I].Shape)));
    if Loss = nil then
      Loss := T
    else
      Loss := G.Add(Loss, T);
    Seen := Concat(Seen, Outputs[I].Data);
  end;
  G.Backward(Loss);
  for T in Inputs do
  begin
    T.WantGrad;
    Seen := Concat(Seen, T.Grad);
  end;
  if Module <> nil then
  begin
    Parameters := Module.Parameters;
    for I := 0 to High(Parameters) do
    begin
      Parameters[I].WantGrad;
      Seen := Concat(Seen, TDoubleArray.Create(Dot(Parameters[I].Grad,
        Series(Parameters[I].Size, 700 + I))));
    end;
    Module.ClearGrads;
  end;
  Compare(Name, Seen);
  G.Clear;
end;

{ Names and shapes as in PyTorch, then the weights }
procedure Prepare(const Name: string; Module: TModule);
var
  Names: TStringArray;
  States: TTensors;
  Text: string;
  I: Integer;
begin
  Names := Module.StateNames;
  States := Module.State;
  Text := '';
  for I := 0 to High(Names) do
  begin
    if I > 0 then
      Text := Text + ';';
    Text := Text + Names[I] + ' ' + States[I].ShapeText;
  end;
  for I := 0 to High(NnNetworks) do
    if NnNetworks[I] = Name then
    begin
      TestKit.CheckStr(NnStates[I], Text, Name + ': names');
      Fill(Module, 100);
      Exit;
    end;
  TestKit.Check(False, 'no network ' + Name);
end;

procedure RunLayer(const Name: string; Layer: TLayer; const Shape: array of
  Integer);
var
  X: TTensor;
begin
  Prepare(Name, Layer);
  X := Given(Shape, 1);
  Judge(Name, [Layer.Forward(G, X)], [X], Layer);
  Layer.Free;
end;

{ ---- Operations ---- }

procedure TestOperations;
const
  cNames: array[0..12] of string = ('relu', 'leaky', 'elu', 'gelu',
    'sigmoid', 'tanh', 'softplus', 'exp', 'sin', 'cos', 'silu', 'abs',
    'square');
  cKinds: array[0..12] of TUnaryKind = (ukRelu, ukLeakyRelu, ukElu, ukGelu,
    ukSigmoid, ukTanh, ukSoftplus, ukExp, ukSin, ukCos, ukSilu, ukAbs,
    ukSquare);
  cParameters: array[0..12] of Double = (0, 0.1, 1, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 0);
var
  X, Y, Z, Mask: TTensor;
  I: Integer;
begin
  X := Given([3, 4], 11); Y := Given([4], 12);
  Judge('op add', [G.Add(X, Y)], [X, Y]);
  X := Given([4], 11); Y := Given([3, 4], 12);
  Judge('op sub', [G.Sub(X, Y)], [X, Y]);
  X := Given([2, 3, 4], 11); Y := Given([3, 1], 12);
  Judge('op mul', [G.Mul(X, Y)], [X, Y]);
  X := Given([3, 4], 11); Y := Given([3, 1], 12);
  Judge('op div', [G.Divide(X, G.Scale(Y, 1.0, 3.0))], [X, Y]);
  X := Given([3, 4], 11); Y := Given([3, 4], 12);
  Judge('op max2', [G.Maximum(X, Y)], [X, Y]);
  X := Given([3, 4], 11); Y := Given([4], 12);
  Judge('op min2', [G.Minimum(X, Y)], [X, Y]);
  for I := 0 to High(cNames) do
  begin
    X := Given([3, 4], 11);
    Judge('op ' + cNames[I], [G.Unary(G.Scale(X, 3.0), cKinds[I],
      cParameters[I])], [X]);
  end;
  X := Given([3, 4], 11);
  Judge('op log', [G.Log(G.Scale(X, 1.0, 2.0))], [X]);
  X := Given([3, 4], 11);
  Judge('op sqrt', [G.Sqrt(G.Scale(X, 1.0, 2.0))], [X]);
  X := Given([3, 4], 11);
  Judge('op lgamma', [G.Unary(G.Scale(X, 3.0, 3.5), ukLogGamma)], [X]);
  X := Given([2, 3, 4], 11); Y := Given([2, 4, 2], 12);
  Judge('op matmul', [G.MatMul(X, Y)], [X, Y]);
  X := Given([2, 1, 3, 4], 11); Y := Given([3, 4, 2], 12);
  Judge('op matmul wide', [G.MatMul(X, Y)], [X, Y]);
  X := Given([2, 3, 4], 11);
  Judge('op sum', [G.Sum(X, 1)], [X]);
  X := Given([2, 3, 4], 11);
  Judge('op mean', [G.Mean(X, -1, True)], [X]);
  X := Given([2, 3, 4], 11);
  Judge('op var', [G.Variance(X, 1)], [X]);
  X := Given([3, 4], 11);
  Judge('op var all', [G.Variance(X, 0, False, False)], [X]);
  X := Given([2, 3, 4], 11);
  Judge('op max', [G.MaxOf(X, 2)], [X]);
  X := Given([3, 4], 11);
  Judge('op min', [G.MinOf(X, 0, True)], [X]);
  X := Given([2, 3, 4], 11);
  Judge('op softmax', [G.Softmax(X, 1)], [X]);
  X := Given([3, 4], 11);
  Judge('op logsoftmax', [G.LogSoftmax(X)], [X]);
  X := Given([2, 3, 4], 11);
  Judge('op cumsum', [G.CumSum(X, 1)], [X]);
  X := Given([2, 3, 4], 11);
  Judge('op permute', [G.Permute(X, [2, 0, 1])], [X]);
  X := Given([2, 3, 2], 11); Y := Given([2, 1, 2], 12);
  Judge('op concat', [G.Concat([X, Y], 1)], [X, Y]);
  X := Given([3, 4], 11); Y := Given([3, 4], 12);
  Judge('op stack', [G.Stack([X, Y], 1)], [X, Y]);
  X := Given([2, 4, 2], 11);
  Judge('op slice', [G.Slice(X, 1, 1, 2)], [X]);
  X := Given([2, 3, 2], 11);
  Judge('op select', [G.Select(X, 1, TIntArray.Create(2, 0, 2))], [X]);
  X := Given([3, 1], 11);
  Judge('op expand', [G.Expand(X, [2, 3, 4])], [X]);
  X := Given([3, 4], 11);
  Judge('op pad', [G.Pad(X, 1, 2, 1)], [X]);
  X := Given([3, 4], 11);
  Mask := G.Input(Series(12, 5), [3, 4]);
  for I := 0 to 11 do
    Mask.Data[I] := Ord(Mask.Data[I] > 0.0);
  Judge('op masked', [G.MaskedFill(X, Mask, -2.0)], [X]);
  X := Given([2, 4, 9], 11); Y := Given([3, 4, 3], 12); Z := Given([3], 13);
  Judge('op conv', [G.Conv1d(X, Y, Z, 2, 2, 2, 2, 1)], [X, Y, Z]);
  X := Given([2, 4, 6], 11); Y := Given([4, 2, 3], 12);
  Judge('op conv groups', [G.Conv1d(X, Y, nil, 1, 0, 0, 1, 2)], [X, Y]);
  X := Given([2, 3, 8], 11);
  Judge('op maxpool', [G.MaxPool1d(X, 3, 2, 1)], [X]);
  X := Given([2, 2, 8], 11);
  Judge('op maxpool ceil', [G.MaxPool1d(X, 3, 2, 0, 1, True)], [X]);
  X := Given([2, 3, 8], 11);
  Judge('op avgpool', [G.AvgPool1d(X, 3, 2, 1)], [X]);
  X := Given([2, 3, 4], 11);
  Judge('op layernorm', [G.LayerNorm(X, 2)], [X]);
end;

{ What does not need PyTorch }
procedure TestGraph;
var
  X, Y, W: TTensor;
  Failed: Boolean;
  I, Zeros: Integer;
begin
  W := TTensor.Parameter([2]);
  W.Data[0] := 1.0;
  W.Data[1] := 2.0;
  { a tensor that is used twice gets both gradients; nothing goes past
    Detach }
  Y := G.Sum(G.Add(G.Mul(W, W), G.Mul(G.Detach(W), W)));
  G.Backward(Y);
  TestKit.CheckNear(10.0, Y.Item, 'w * w twice', 0.0);
  TestKit.CheckNear(3.0, W.Grad[0], 'its first gradient', 0.0);
  TestKit.CheckNear(6.0, W.Grad[1], 'its second gradient', 0.0);
  G.Clear;
  TestKit.CheckInt(0, G.TensorCount, 'Clear frees all');
  { nothing is recorded }
  G.Recording := False;
  Y := G.Sum(G.Square(W));
  TestKit.CheckBool(False, Y.NeedsGrad, 'no gradient without Recording');
  G.Recording := True;
  G.Clear;
  { dropout: about the share, the rest scaled up; nothing if not Training }
  X := G.Full([1000], 1.0);
  G.Training := True;
  Y := G.Dropout(X, 0.25);
  Zeros := 0;
  for I := 0 to 999 do
    if Y.Data[I] = 0.0 then
      Inc(Zeros)
    else if Abs(Y.Data[I] - 4.0 / 3.0) > 1e-12 then
      Zeros := 5000;
  TestKit.Check((Zeros > 200) and (Zeros < 300), 'dropout of a quarter');
  G.Training := False;
  TestKit.CheckNear(1000.0, G.Sum(G.Dropout(X, 0.25)).Item, 'no dropout',
    0.0);
  Failed := False;
  try
    G.Add(G.Zeros([2, 3]), G.Zeros([2]));
  except
    on ENeuralError do
      Failed := True;
  end;
  TestKit.Check(Failed, 'shapes that do not fit');
  G.Clear;
  W.Free;
end;

{ ---- Layers ---- }

procedure TestLayers;
var
  Layer: TLayer;
  Table: TEmbedding;
  Norm: TBatchNorm1d;
  X: TTensor;
  Before: TDoubleArray;
  Name: string;
  Failed: Boolean;
begin
  RunLayer('mlp', TSequential.Create([TLinear.Create(5, 4),
    TActivation.Create(ukRelu), TLayerNorm.Create([4]), TLinear.Create(4, 2,
    False)]), [3, 5]);
  Table := TEmbedding.Create(5, 3);
  Prepare('embedding', Table);
  Judge('embedding', [Table.Forward(G, TIntArray.Create(1, 4, 1, 0),
    [2, 2])], [], Table);
  Table.Free;
  Norm := TBatchNorm1d.Create(3);
  Prepare('batchnorm', Norm);
  G.Training := True;
  X := Given([4, 3, 5], 1);
  Judge('batchnorm', [Norm.Forward(G, X)], [X], Norm);
  Compare('batchnorm running', Concat(Norm.RunningMean.Data,
    Norm.RunningVar.Data));
  G.Training := False;
  X := Given([4, 3], 2);
  Judge('batchnorm eval', [Norm.Forward(G, X)], [X], Norm);
  Norm.Free;
  RunLayer('conv zeros', TConv1d.Create(3, 2, 3, 1, 2), [2, 3, 6]);
  RunLayer('conv replicate', TConv1d.Create(3, 2, 3, 1, 2, 1, 1, True,
    pdReplicate), [2, 3, 6]);
  RunLayer('conv circular', TConv1d.Create(3, 2, 3, 1, 2, 1, 1, True,
    pdCircular), [2, 3, 6]);
  RunLayer('causal', TConv1d.Causal(3, 2, 3, 2), [2, 3, 6]);

  { weights to a file and back }
  NeuralLayers.ManualSeed(7);
  Layer := TSequential.Create([TLinear.Create(3, 4), TBatchNorm1d.Create(4),
    TDropout.Create(0.5), TFlatten.Create, TLinear.Create(4, 1)]);
  TestKit.CheckInt(3 * 4 + 4 + 8 + 4 + 1, Layer.ParameterCount,
    'ParameterCount');
  Before := Layer.Snapshot;
  TestKit.CheckInt(29 + 8, Length(Before), 'Snapshot has the buffers too');
  Name := SysUtils.GetTempFileName('', 'nn');
  Layer.SaveWeights(Name);
  Fill(Layer, 3);
  Layer.LoadWeights(Name);
  TestKit.Check(Dot(Before, Before) = Dot(Before, Layer.Snapshot),
    'weights are the same after SaveWeights and LoadWeights');
  Layer.Free;
  Layer := TLinear.Create(3, 4);
  Failed := False;
  try
    Layer.LoadWeights(Name);
  except
    on ENeuralError do
      Failed := True;
  end;
  TestKit.Check(Failed, 'weights of another network');
  SysUtils.DeleteFile(Name);
  Layer.Free;
end;

procedure TestStart;
var
  T: TTensor;
  V, Most, Total: Double;
  Pass: Integer;
begin
  { bounds and spreads of the first weights }
  T := TTensor.Create([200, 100]);
  for Pass := 0 to 3 do
  begin
    case Pass of
      0: NeuralLayers.InitXavierUniform(T);
      1: NeuralLayers.InitKaimingUniform(T);
      2: NeuralLayers.InitXavierNormal(T);
      3: NeuralLayers.InitKaimingNormal(T);
    end;
    Most := 0.0;
    Total := 0.0;
    for V in T.Data do
    begin
      Most := Math.Max(Most, Abs(V));
      Total := Total + V * V;
    end;
    Total := Sqrt(Total / T.Size);
    case Pass of
      0: TestKit.CheckNear(Sqrt(6.0 / 300), Most, 'xavier uniform', 1e-3);
      1: TestKit.CheckNear(Sqrt(6.0 / 100), Most, 'kaiming uniform', 1e-3);
      2: TestKit.CheckNear(Sqrt(2.0 / 300), Total, 'xavier normal', 3e-3);
      3: TestKit.CheckNear(Sqrt(2.0 / 100), Total, 'kaiming normal', 5e-3);
    end;
  end;
  T.Free;
end;

{ ---- Recurrent networks ---- }

procedure RunRecurrent(const Name: string; Net: TRecurrent);
var
  X, Y: TTensor;
  Held: TRecurrentState;
begin
  Prepare(Name, Net);
  X := Given([2, 5, 3], 1);
  Held := NeuralRecurrent.EmptyState;
  Y := Net.Forward(G, X, Held);
  if Net.Kind = rkLstm then
    Judge(Name, [Y, Net.StackOf(G, Held.Hidden), Net.StackOf(G, Held.Cell)],
      [X], Net)
  else
    Judge(Name, [Y, Net.StackOf(G, Held.Hidden)], [X], Net);
  Net.Free;
end;

procedure TestRecurrent;
var
  Net: TRecurrent;
  Held: TRecurrentState;
  X, Whole, First, Second: TTensor;
begin
  RunRecurrent('rnn', TRecurrent.Create(rkRnn, 3, 4, 2));
  RunRecurrent('rnn relu', TRecurrent.Create(rkRnn, 3, 4, 1, False, 0.0,
    True));
  RunRecurrent('lstm', TRecurrent.Create(rkLstm, 3, 4));
  RunRecurrent('lstm deep', TRecurrent.Create(rkLstm, 3, 4, 2, True));
  RunRecurrent('gru', TRecurrent.Create(rkGru, 3, 4, 2));
  RunRecurrent('gru both', TRecurrent.Create(rkGru, 3, 4, 1, True));
  { in two parts with the state handed on it is the same }
  Net := TRecurrent.Create(rkLstm, 3, 4, 2);
  X := Given([2, 5, 3], 1);
  Held := NeuralRecurrent.EmptyState;
  Whole := Net.Forward(G, X, Held);
  Held := NeuralRecurrent.EmptyState;
  First := Net.Forward(G, G.Slice(X, 1, 0, 2), Held);
  Second := Net.Forward(G, G.Slice(X, 1, 2, 3), Held);
  TestKit.CheckNear(0.0, G.Sum(G.Abs(G.Sub(Whole, G.Concat([First, Second],
    1)))).Item, 'the state goes on', 1e-14);
  G.Clear;
  Net.Free;
end;

{ ---- Attention ---- }

procedure TestAttention;
const
  cNames: array[TScoring] of string = ('dot', 'scaled', 'general',
    'additive', 'concat');
var
  Kind: TScoring;
  Look: TAttention;
  Many: TMultiHeadAttention;
  Encoder: TTransformerEncoder;
  Decoder: TDecoderLayer;
  Places: TPositionalEncoding;
  Q, V, Y, Weights: TTensor;
  Wide: Integer;
  First: Boolean;
  Tail: string;
begin
  for Kind := Low(TScoring) to High(TScoring) do
  begin
    Wide := 3 + Ord(Kind >= scGeneral);
    Look := TAttention.Create(Kind, Wide, 3);
    Prepare('attention ' + cNames[Kind], Look);
    Q := Given([2, 3], 1);
    V := Given([2, 5, Wide], 2);
    Y := Look.Forward(G, Q, V, Weights);
    Judge('attention ' + cNames[Kind], [Y, Weights], [Q, V], Look);
    Look.Free;
  end;
  Many := TMultiHeadAttention.Create(8, 2);
  Prepare('multihead', Many);
  Q := Given([2, 3, 8], 1);
  V := Given([2, 5, 8], 2);
  Y := Many.Forward(G, Q, V, V, nil, Weights);
  Judge('multihead', [Y, Weights], [Q, V], Many);
  Many.Free;
  Many := TMultiHeadAttention.Create(6, 3);
  Prepare('multihead mask', Many);
  Q := Given([2, 5, 6], 1);
  Y := Many.Forward(G, Q, Q, Q, NeuralAttention.CausalMask(G, 5), Weights);
  Judge('multihead mask', [Y, Weights], [Q], Many);
  Many.Free;
  for First := False to True do
  begin
    Tail := '';
    if First then
      Tail := ' first';
    Encoder := TTransformerEncoder.Create(2, 8, 2, 12, 0.0, ukGelu, First);
    Prepare('encoder' + Tail, Encoder);
    Q := Given([2, 5, 8], 1);
    Judge('encoder' + Tail, [Encoder.Forward(G, Q,
      NeuralAttention.CausalMask(G, 5))], [Q], Encoder);
    Encoder.Free;
    Decoder := TDecoderLayer.Create(8, 2, 12, 0.0, ukRelu, First);
    Prepare('decoder' + Tail, Decoder);
    Q := Given([2, 5, 8], 1);
    V := Given([2, 3, 8], 2);
    Judge('decoder' + Tail, [Decoder.Forward(G, Q, V,
      NeuralAttention.CausalMask(G, 5))], [Q, V], Decoder);
    Decoder.Free;
  end;
  Q := Given([2, 3, 5], 11);
  Judge('op sparsemax', [NeuralAttention.Sparsemax(G, Q)], [Q]);
  Places := TPositionalEncoding.Create(4, 50);
  Y := Places.Forward(G, G.Zeros([1, 10, 4]));
  TestKit.CheckNear(Sin(9.0), Y.Data[36], 'position 9, sine', 1e-14);
  TestKit.CheckNear(Cos(0.09), Y.Data[39], 'position 9, slow cosine',
    1e-14);
  G.Clear;
  Places.Free;
end;

{ ---- Training ---- }

procedure RunLoss(const Name: string; Loss: TLoss; Counts: Boolean = False);
var
  X, Y, V: TTensor;
  I: Integer;
begin
  Y := G.Input(Series(12, 21), [3, 4]);
  if Counts then
    for I := 0 to 11 do
      Y.Data[I] := Floor((Y.Data[I] + 1.0) * 6.0);
  if (Loss.Width = 1) and not Counts then
    X := Given([3, 4], 22)
  else
    X := Given([3, 4, Loss.Width], 22);
  V := Loss.Value(G, X, Y);
  G.Backward(V);
  Compare('loss ' + Name, Concat(V.Data, X.Grad));
  G.Clear;
  Loss.Free;
end;

procedure TestLosses;
var
  Loss: TLoss;
  Row: TDoubleArray;
begin
  RunLoss('mse', TPointLoss.Create(plMse));
  RunLoss('mae', TPointLoss.Create(plMae));
  RunLoss('huber', TPointLoss.Create(plHuber, 0.4));
  RunLoss('mape', TPointLoss.Create(plMape));
  RunLoss('smape', TPointLoss.Create(plSmape));
  RunLoss('quantiles', TQuantileLoss.Create([0.1, 0.5, 0.9]));
  RunLoss('normal', TDistributionLoss.Create(dkNormal));
  RunLoss('student', TDistributionLoss.Create(dkStudentT));
  RunLoss('poisson', TDistributionLoss.Create(dkPoisson), True);
  RunLoss('negbinomial', TDistributionLoss.Create(dkNegBinomial), True);

  Loss := TQuantileLoss.Create([0.1, 0.5, 0.9]);
  Row := TDoubleArray.Create(1.0, 3.0, 7.0);
  TestKit.CheckNear(3.0, Loss.Point(Row), 'the median', 0.0);
  TestKit.CheckNear(5.0, Loss.Quantile(Row, 0.7), 'between quantiles',
    1e-12);
  Loss.Free;
  { log(e - 1) gives a spread of 1, but for the smallest one }
  Loss := TDistributionLoss.Create(dkNormal);
  Row := TDoubleArray.Create(10.0, Ln(Exp(1.0) - 1.0));
  TestKit.CheckNear(11.959964, Loss.Quantile(Row, 0.975), 'normal quantile',
    1e-5);
  Loss.Free;
  Loss := TDistributionLoss.Create(dkPoisson);
  Row := TDoubleArray.Create(Ln(Exp(4.0) - 1.0));
  TestKit.CheckNear(4.0, Loss.Quantile(Row, 0.5), 'Poisson median', 0.0);
  TestKit.CheckNear(8.0, Loss.Quantile(Row, 0.975), 'Poisson quantile',
    0.0);
  Loss.Free;
  { scipy.stats.t(3).ppf(0.9) and scipy.stats.nbinom(2, 0.2).ppf(0.9) }
  Loss := TDistributionLoss.Create(dkStudentT);
  Row := TDoubleArray.Create(Ln(Exp(1.0) - 1.0), 5.0, Ln(Exp(2.0) - 1.0));
  TestKit.CheckNear(5.0 + 2.0 * 1.63774435, Loss.Quantile(Row, 0.9),
    'Student t quantile', 1e-5);
  Loss.Free;
  Loss := TDistributionLoss.Create(dkNegBinomial);
  Row := TDoubleArray.Create(Ln(Exp(8.0) - 1.0), Ln(Exp(0.5) - 1.0));
  TestKit.CheckNear(16.0, Loss.Quantile(Row, 0.9), 'nbinom quantile', 0.0);
  Loss.Free;
end;

procedure RunOptimizer(const Name: string; Kind: TOptimizerKind; Rate,
  Momentum, Decay: Double; Nesterov: Boolean = False);
var
  W: TTensor;
  Optimizer: TOptimizer;
  Norms: TDoubleArray;
  I: Integer;
begin
  W := TTensor.Parameter([4, 2]);
  W.Data := Series(8, 31);
  Optimizer := TOptimizer.Create([W], Kind, Rate);
  Optimizer.Momentum := Momentum;
  Optimizer.Nesterov := Nesterov;
  if Decay >= 0.0 then
    Optimizer.WeightDecay := Decay;
  Norms := nil;
  SetLength(Norms, 12);
  for I := 0 to 11 do
  begin
    G.Backward(G.Scale(NeuralTraining.MseLoss(G, G.Tanh(G.MatMul(G.Input(
      Series(24, 32), [6, 4]), W)), G.Input(Series(12, 33), [6, 2])), 5.0));
    Norms[I] := NeuralTraining.ClipNorm([W], 1.0);
    Optimizer.Step;
    G.Clear;
  end;
  Compare('optim ' + Name, Concat(W.Data, Norms));
  Optimizer.Free;
  W.Free;
end;

procedure TestTraining;
const
  cLosses: array[0..16] of Double = (5, 4, 4.5, 4, 4.2, 4.1, 3.9, 3.8999,
    3.95, 4, 4, 4, 4, 4, 4, 4, 4);
var
  Rates: array[0..3] of TDoubleArray;
  Seen: TDoubleArray;
  Plateau: TPlateau;
  Watch: TEarlyStopping;
  Rate: Double;
  I: Integer;
begin
  RunOptimizer('sgd', omSgd, 0.1, 0.0, 0.0);
  RunOptimizer('momentum', omSgd, 0.1, 0.9, 0.02);
  RunOptimizer('nesterov', omSgd, 0.1, 0.9, 0.0, True);
  RunOptimizer('adam', omAdam, 0.05, 0.0, 0.02);
  RunOptimizer('adamw', omAdamW, 0.05, 0.0, -1.0);
  RunOptimizer('rmsprop', omRmsProp, 0.01, 0.5, 0.0);
  RunOptimizer('adagrad', omAdagrad, 0.1, 0.0, 0.0);
  for I := 0 to 2 do
    SetLength(Rates[I], 10);
  SetLength(Rates[3], 20);
  for I := 0 to 9 do
  begin
    Rates[0][I] := NeuralTraining.StepRate(0.1, I, 3, 0.5);
    Rates[1][I] := NeuralTraining.ExponentialRate(0.1, I, 0.9);
    Rates[2][I] := NeuralTraining.CosineRate(0.1, I, 9, 0.01);
  end;
  for I := 0 to 19 do
    Rates[3][I] := NeuralTraining.OneCycleRate(0.2, I, 20);
  Compare('rate step', Rates[0]);
  Compare('rate exponential', Rates[1]);
  Compare('rate cosine', Rates[2]);
  Compare('rate onecycle', Rates[3]);
  Plateau := NeuralTraining.NewPlateau(0.5, 2, 1e-4, 0.02);
  Rate := 0.1;
  Seen := nil;
  SetLength(Seen, Length(cLosses));
  for I := 0 to High(cLosses) do
  begin
    Rate := Plateau.Next(Rate, cLosses[I]);
    Seen[I] := Rate;
  end;
  Compare('rate plateau', Seen);
  { the peak of the transformer schedule is at the end of the warmup }
  TestKit.CheckNear(1.0 / Sqrt(512.0 * 4000.0), NeuralTraining.WarmupRate(
    512, 4000, 4000), 'warmup', 1e-15);
  Watch := NeuralTraining.NewEarlyStopping(2);
  for I := 0 to High(cLosses) do
  begin
    Watch.Improved(cLosses[I]);
    if Watch.Stop then
      Break;
  end;
  TestKit.CheckInt(3, I, 'stops after two epochs without a better one');
  TestKit.CheckInt(1, Watch.BestEpoch, 'the best epoch');
end;

{ A straight line and the classic exclusive or are learnt }
procedure TestLearning;
const
  cIn: array[0..7] of Double = (0, 0, 0, 1, 1, 0, 1, 1);
  cOut: array[0..3] of Double = (0, 1, 1, 0);
var
  Net: TSequential;
  Optimizer: TOptimizer;
  Loss: TTensor;
  I: Integer;
  Last: Double;
begin
  NeuralLayers.ManualSeed(3);
  Net := TSequential.Create([TLinear.Create(2, 8), TActivation.Create(
    ukTanh), TLinear.Create(8, 1)]);
  Optimizer := TOptimizer.Create(Net.Parameters, omAdam, 0.05);
  Last := 1.0;
  for I := 1 to 400 do
  begin
    Loss := NeuralTraining.MseLoss(G, Net.Forward(G, G.Input(cIn, [4, 2])),
      G.Input(cOut, [4, 1]));
    Last := Loss.Item;
    G.Backward(Loss);
    Optimizer.Step;
    G.Clear;
  end;
  TestKit.Check(Last < 1e-3, 'exclusive or');
  Optimizer.Free;
  Net.Free;
end;

{ ---- Series ---- }

{ The data of panel in the Python script }
function Panel: TSeriesData;
var
  S, I: Integer;
  V: TDoubleArray;
begin
  Result := TSeriesData.Create(8, 3);
  Result.Scaling := wsStandard;
  for S := 0 to 1 do
  begin
    V := Series(20, 41 + S);
    for I := 0 to High(V) do
      V[I] := V[I] * 10 + 30;
    Result.AddSeries(V);
    Result.AddPast(S, Series(20, 51 + S));
    Result.AddKnown(S, Series(20, 61 + S));
    Result.AddKnown(S, Series(20, 71 + S));
    Result.SetStatic(S, [S + 0.5]);
    Result.SetCodes(S, [1 + 3 * S]);
  end;
end;

procedure RunForecaster(const Name: string; Data: TSeriesData; Net:
  TForecaster);
var
  Chosen: TSeriesWindows;
begin
  Prepare(Name, Net);
  Chosen := nil;
  SetLength(Chosen, 2);
  Chosen[0].Series := 0;
  Chosen[0].Start := 1;
  Chosen[1].Series := 1;
  Chosen[1].Start := 5;
  Judge(Name, [Net.Forward(G, Data.Batch(G, Chosen))], [], Net);
  Net.Free;
end;

procedure TestForecasters;
var
  Data: TSeriesData;
  Point, Quantiles: TLoss;
  Options: TSequenceOptions;
begin
  Data := Panel;
  Point := TPointLoss.Create(plMse);
  Quantiles := TQuantileLoss.Create([0.1, 0.5, 0.9]);
  Options := NeuralSeries.NewSequenceOptions;
  Options.Hidden := 4;
  Options.Layers := 2;
  RunForecaster('sequence last', Data, TSequenceForecaster.Create(Data,
    Point, Options));
  Options.Head := hdAll;
  RunForecaster('sequence all', Data, TSequenceForecaster.Create(Data,
    Quantiles, Options));
  Options.Head := hdRecurrent;
  RunForecaster('sequence recurrent', Data, TSequenceForecaster.Create(Data,
    Point, Options));
  Options.Bidirectional := True;
  Options.Attention := True;
  Options.Scoring := scAdditive;
  RunForecaster('sequence attention', Data, TSequenceForecaster.Create(Data,
    Quantiles, Options));
  RunForecaster('sequence transformer', Data, TTransformerForecaster.Create(
    Data, Point, 6, 2, 2, 2, 0.0, ukRelu, 7));
  Point.Free;
  Quantiles.Free;
  Data.Free;
end;

procedure TestWindows;
var
  Data: TSeriesData;
  Chosen: TSeriesWindows;
  Batch: TSeriesBatch;
  Weights: TDoubleArray;
  Groups: TIntArray;
  Form: TSeriesShape;
  Rows: TDoubleRows;
  Sums: array[0..2] of Double;
  I: Integer;
  Failed: Boolean;
begin
  Data := TSeriesData.Create(4, 2);
  Data.AddSeries(Series(10, 1));
  Data.AddSeries(Series(17, 2));
  Data.AddSeries(Series(30, 3));
  Data.AddSeries(Series(20, 4));
  TestKit.CheckInt(5 + 12 + 25 + 15, Length(Data.Windows), 'all windows');
  TestKit.CheckInt(2 + 9 + 22 + 12, Length(Data.Windows(3)),
    'windows to learn from');
  Chosen := Data.Windows(3, True);
  TestKit.CheckInt(8, Length(Chosen), 'windows for a test');
  TestKit.CheckInt(3, Chosen[0].Start, 'the first of them');
  TestKit.CheckInt(3 + 6 + 13 + 8, Length(Data.Windows(0, False, 2)),
    'every second window');
  { pandas.cut([10, 17, 30, 20], 3): borders at 16.67 and 23.33 }
  Groups := Data.LengthGroups(3);
  TestKit.CheckInt(0, Groups[0], 'length group of 10');
  TestKit.CheckInt(1, Groups[1], 'length group of 17');
  TestKit.CheckInt(2, Groups[2], 'length group of 30');
  TestKit.CheckInt(1, Groups[3], 'length group of 20');
  Chosen := Data.Windows;
  Weights := Data.BalancedWeights(Chosen, Groups);
  Sums[0] := 0.0; Sums[1] := 0.0; Sums[2] := 0.0;
  for I := 0 to High(Chosen) do
    Sums[Groups[Chosen[I].Series]] := Sums[Groups[Chosen[I].Series]] +
      Weights[I];
  for I := 0 to 2 do
    TestKit.CheckNear(1.0, Sums[I], 'each group weighs the same', 1e-12);
  Data.Free;

  { scaling, and series side by side }
  Data := TSeriesData.Create(4, 1, True);
  Data.AddSeries(TDoubleArray.Create(1, 2, 3, 6, 9));
  Data.AddSeries(TDoubleArray.Create(5, 5, 5, 5, 7));
  Form := Data.Shape;
  TestKit.CheckInt(2, Form.Channels, 'two channels');
  Data.Scaling := wsRobust;
  Batch := Data.Batch(G, Data.Windows);
  TestKit.CheckStr('[1, 4, 2]', Batch.History.ShapeText, 'side by side');
  TestKit.CheckNear(2.5, Batch.Centre[0], 'median', 0.0);
  TestKit.CheckNear(1.0, Batch.Spread[0], 'median distance', 0.0);
  TestKit.CheckNear(1.0, Batch.Spread[1], 'a constant past', 0.0);
  TestKit.CheckNear(3.5, Batch.History.Data[6], 'scaled value', 0.0);
  TestKit.CheckNear(2.0, Batch.Target.Data[1], 'scaled target', 0.0);
  Data.Scaling := wsMinMax;
  Batch := Data.Batch(G, Data.Windows);
  TestKit.CheckNear(0.4, Batch.History.Data[4], 'least and largest', 1e-15);
  Data.Scaling := wsMean;
  Batch := Data.Batch(G, Data.Windows);
  TestKit.CheckNear(3.0, Batch.Target.Data[0], 'mean distance', 1e-15);
  Rows := NeuralSeries.Targets(Data, Data.Windows);
  TestKit.CheckNear(7.0, Rows[0][1], 'Targets', 0.0);
  Batch := Data.Batch(G, Data.LastWindows);
  TestKit.Check(Batch.Target = nil, 'no target past the end');
  Failed := False;
  try
    Data.AddSeries(Series(3, 1));
  except
    on ENeuralError do
      Failed := True;
  end;
  TestKit.Check(Failed, 'another length');
  G.Clear;
  Data.Free;
end;

{ The mean distance of forecasts from the targets }
function Away(const Rows, Truth: TDoubleRows): Double;
var
  B, I: Integer;
begin
  Result := 0.0;
  for B := 0 to High(Rows) do
    for I := 0 to High(Rows[B]) do
      Result := Result + Abs(Rows[B][I] - Truth[B][I]) / Length(Rows) /
        Length(Rows[B]);
end;

{ Three waves of period 12 that go up and down by 5, 10 and 15, with noise of
  up to a quarter, a half and three quarters }
procedure TestFit;
var
  Data: TSeriesData;
  Loss, Spread: TLoss;
  Options: TSequenceOptions;
  Fitting: TFitOptions;
  Report: TFitReport;
  Net: TForecaster;
  Train, Test: TSeriesWindows;
  Truth, Low, High_: TDoubleRows;
  Passes: specialize TArray<TDoubleRows>;
  V: TDoubleArray;
  S, I, Pass, Inside: Integer;
begin
  Data := TSeriesData.Create(12, 3);
  Data.Scaling := wsStandard;
  Data.AddScale := True;
  V := nil;
  SetLength(V, 80);
  for S := 0 to 2 do
  begin
    for I := 0 to High(V) do
      V[I] := (S + 1) * (20 + 5 * Sin(2 * Pi * (I + S) / 12) + Series(80, S +
        5)[I] / 4);
    Data.AddSeries(V);
    Data.SetCodes(S, [S]);
  end;
  Train := Data.Windows(15);
  Test := Data.Windows(15, True);
  Truth := NeuralSeries.Targets(Data, Test);
  Loss := TPointLoss.Create(plMse);
  Options := NeuralSeries.NewSequenceOptions;
  Options.Hidden := 12;
  Options.Kind := rkGru;
  Fitting := NeuralSeries.NewFitOptions;
  Fitting.LearningRate := 0.01;
  Fitting.Epochs := 12;
  Fitting.MaxNorm := 1.0;
  for Pass := 0 to 2 do
  begin
    NeuralLayers.ManualSeed(Pass);
    if Pass < 2 then
    begin
      Options.Head := THead(2 * Pass);
      Options.Attention := Pass = 1;
      Options.TeacherForcing := 0.5;
      Net := TSequenceForecaster.Create(Data, Loss, Options);
    end
    else
      Net := TTransformerForecaster.Create(Data, Loss, 12, 2, 1, 2, 0.1,
        ukGelu, 16);
    Report := NeuralSeries.Fit(Net, Data, Train, Test, Fitting);
    TestKit.CheckNear(MinValue(Report.Valid), NeuralSeries.LossOver(Net,
      Data, Test), 'the best weights are back', 1e-12);
    TestKit.Check(Away(NeuralSeries.ForecastPoints(Net, Data, Test), Truth)
      < 1.0, Format('network %d learns the waves', [Pass]));
    if Pass = 2 then
    begin
      Passes := NeuralSeries.ForecastWithDropout(Net, Data, Test, 3);
      TestKit.Check((Passes[0][0][0] <> Passes[1][0][0]) and
        (Passes[1][0][0] <> Passes[2][0][0]), 'dropout moves the forecast');
    end;
    Net.Free;
  end;
  Loss.Free;

  { a distribution: most targets are between the outer quantiles }
  Spread := TDistributionLoss.Create(dkNormal);
  Options.Head := hdAll;
  Options.Attention := False;
  NeuralLayers.ManualSeed(9);
  Net := TSequenceForecaster.Create(Data, Spread, Options);
  Fitting.Weights := Data.BalancedWeights(Train, TIntArray.Create(0, 1,
    2));
  Fitting.RatePatience := 2;
  Fitting.Draws := 200;
  NeuralSeries.Fit(Net, Data, Train, Test, Fitting);
  Low := NeuralSeries.ForecastQuantile(Net, Data, Test, 0.05);
  High_ := NeuralSeries.ForecastQuantile(Net, Data, Test, 0.95);
  Inside := 0;
  for S := 0 to High(Truth) do
    for I := 0 to 2 do
      Inc(Inside, Ord((Low[S][I] < Truth[S][I]) and (Truth[S][I] <
        High_[S][I])));
  TestKit.Check(Inside >= 0.7 * 3 * Length(Truth), 'targets between the ' +
    'quantiles');
  TestKit.CheckInt(3, Length(NeuralSeries.ForecastPoints(Net, Data,
    Data.LastWindows)[2]), 'past the end');
  Net.Free;
  Spread.Free;
  Data.Free;
end;

begin
  G := TGraph.Create(1);
  G.Training := False;
  try
    TestOperations;
    TestGraph;
    TestLayers;
    TestStart;
    TestRecurrent;
    TestAttention;
    TestLosses;
    TestTraining;
    TestLearning;
    TestForecasters;
    TestWindows;
    TestFit;
  finally
    G.Free;
  end;
  if TestKit.TestFinish > 0 then
    Halt(1);
end.
