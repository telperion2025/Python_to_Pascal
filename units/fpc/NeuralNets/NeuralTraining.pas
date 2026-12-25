unit NeuralTraining;

{ What a network learns from: losses, optimisers and schedules for the
  learning rate. Chapters 11, 13 and 17 of "Modern Time Series Forecasting
  with Python" (2nd edition). Independent code; the optimisers take the same
  steps as those of torch.optim.

      Optimizer := TOptimizer.Create(Net.Parameters, omAdam, 0.001);
      Loss := NeuralTraining.MseLoss(G, Net.Forward(G, X), Y);
      G.Backward(Loss);
      NeuralTraining.ClipNorm(Net.Parameters, 1.0);
      Optimizer.Step;       // and clears the gradients
      G.Clear;

  A TLoss object says how many numbers the network has to give for each
  value (Width), what the loss is, and how to read a forecast, quantiles and
  samples out of these numbers. The four distributions are the normal,
  Student's t, Poisson and the negative binomial distribution.

  Goldens: src/neuralnets_goldens.py. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, NumpyRandom, NeuralNets;

type
  TTensor = NeuralNets.TTensor;
  TTensors = NeuralNets.TTensors;
  TGraph = NeuralNets.TGraph;
  TDoubleArray = PyTypes.TDoubleArray;
  TNumpyRandom = NumpyRandom.TNumpyRandom;

  { Output has the shape of Target if Width is 1, and else one axis more, of
    length Width, at the end }
  TLoss = class
  private
    FWidth: Integer;
  public
    constructor Create(AWidth: Integer = 1);
    function Value(G: TGraph; Output, Target: TTensor): TTensor; virtual;
      abstract;
    { The forecast in a row of Width numbers }
    function Point(const Row: TDoubleArray): Double; virtual;
    { The value that is not exceeded with probability Q }
    function Quantile(const Row: TDoubleArray; Q: Double): Double; virtual;
    property Width: Integer read FWidth;
  end;

  TPointLossKind = (plMse, plMae, plHuber, plSmape, plMape);

  TPointLoss = class(TLoss)
  private
    FKind: TPointLossKind;
    FDelta: Double;
  public
    constructor Create(AKind: TPointLossKind; ADelta: Double = 1.0);
    function Value(G: TGraph; Output, Target: TTensor): TTensor; override;
  end;

  { One number for each quantile. The mean over the quantiles and values of
    max(q * (y - f), (q - 1) * (y - f)) }
  TQuantileLoss = class(TLoss)
  private
    FQuantiles: TDoubleArray;
  public
    constructor Create(const Quantiles: array of Double);
    function Value(G: TGraph; Output, Target: TTensor): TTensor; override;
    { The quantile nearest to one half }
    function Point(const Row: TDoubleArray): Double; override;
    { Between the learnt quantiles on a straight line }
    function Quantile(const Row: TDoubleArray; Q: Double): Double; override;
  end;

  TDistributionKind = (dkNormal, dkStudentT, dkPoisson, dkNegBinomial);

  { The mean of minus the log likelihood. The parameters come out of the raw
    numbers of the network:
      normal     mean, softplus(spread)
      Student t  2 + softplus(degrees), centre, softplus(spread)
      Poisson    softplus(rate)
      negative binomial  softplus(mean), softplus(dispersion), with the
                 variance mean + dispersion * mean^2 }
  TDistributionLoss = class(TLoss)
  private
    FKind: TDistributionKind;
    function Settings(const Row: TDoubleArray): TDoubleArray;
    function CountChance(const Given: TDoubleArray; Count: Integer): Double;
  public
    constructor Create(AKind: TDistributionKind);
    function Value(G: TGraph; Output, Target: TTensor): TTensor; override;
    { The mean }
    function Point(const Row: TDoubleArray): Double; override;
    function Quantile(const Row: TDoubleArray; Q: Double): Double; override;
    function StdDev(const Row: TDoubleArray): Double;
  end;

  TOptimizerKind = (omSgd, omAdam, omAdamW, omRmsProp, omAdagrad);

  TOptimizer = class
  private
    FParameters: TTensors;
    FKind: TOptimizerKind;
    FFirst, FSecond: array of TDoubleArray;
    FSteps: Integer;
  public
    LearningRate: Double;
    { Of SGD and RMSprop; 0 }
    Momentum: Double;
    Nesterov: Boolean;
    { Of Adam; 0.9 and 0.999. Beta2 is alpha in RMSprop, 0.99 there. }
    Beta1, Beta2: Double;
    { 1e-8; 1e-10 for Adagrad }
    Epsilon: Double;
    { 0; 0.01 for AdamW }
    WeightDecay: Double;
    constructor Create(const Parameters: TTensors; Kind: TOptimizerKind;
      ALearningRate: Double);
    { One step down the gradients, which are cleared }
    procedure Step;
    property Steps: Integer read FSteps;
  end;

  { torch.optim.lr_scheduler.ReduceLROnPlateau with the relative threshold }
  TPlateau = record
    Factor, Threshold, MinRate, Best: Double;
    Patience, Bad: Integer;
    { The learning rate to go on with after an epoch with this loss }
    function Next(Rate, Loss: Double): Double;
  end;

  { Stop when nothing gets better any more }
  TEarlyStopping = record
    MinDelta, Best: Double;
    Patience, Bad, Epoch, BestEpoch: Integer;
    { True if this is the best so far, which is when to keep the weights }
    function Improved(Loss: Double): Boolean;
    function Stop: Boolean;
  end;

{ ---- Losses: means over all values ---- }
function MseLoss(G: TGraph; Output, Target: TTensor): TTensor;
function MaeLoss(G: TGraph; Output, Target: TTensor): TTensor;
{ torch's huber_loss: quadratic up to Delta, straight beyond }
function HuberLoss(G: TGraph; Output, Target: TTensor; Delta: Double = 1.0):
  TTensor;
{ |y - f| / |y|, where y is not 0 }
function MapeLoss(G: TGraph; Output, Target: TTensor): TTensor;
{ 2 |y - f| / (|y| + |f|) }
function SmapeLoss(G: TGraph; Output, Target: TTensor): TTensor;
{ One quantile Q }
function PinballLoss(G: TGraph; Output, Target: TTensor; Q: Double): TTensor;

{ ---- Gradients ---- }
{ The length of all gradients together }
function GradNorm(const Parameters: TTensors): Double;
{ Shortens them to MaxNorm; the result is the length before }
function ClipNorm(const Parameters: TTensors; MaxNorm: Double): Double;
procedure ClipValue(const Parameters: TTensors; Limit: Double);
procedure ClearGrads(const Parameters: TTensors);

{ ---- Learning rates for an epoch or a step, counted from 0 ---- }
function StepRate(Base: Double; Epoch, Every: Integer; Gamma: Double = 0.1):
  Double;
function ExponentialRate(Base: Double; Epoch: Integer; Gamma: Double):
  Double;
function CosineRate(Base: Double; Epoch, Period: Integer; MinRate: Double =
  0.0): Double;
{ torch's OneCycleLR, cosine: up to Peak during the share UpShare of the
  steps, then down }
function OneCycleRate(Peak: Double; Step, Steps: Integer; UpShare: Double =
  0.3; StartDivisor: Double = 25.0; FinalDivisor: Double = 1e4): Double;
{ That of "Attention Is All You Need"; Step from 1 }
function WarmupRate(Width, Step, Warmup: Integer): Double;

{ ---- Stopping ---- }
function NewPlateau(Factor: Double = 0.1; Patience: Integer = 10;
  Threshold: Double = 1e-4; MinRate: Double = 0.0): TPlateau;
function NewEarlyStopping(Patience: Integer = 3; MinDelta: Double = 0.0):
  TEarlyStopping;

implementation

uses
  Math, MathX, StatsModels;

{ ---- Losses ---- }

procedure SameSize(Output, Target: TTensor);
begin
  { without this check, repeated shapes would give a wrong loss unnoticed }
  if not NeuralNets.SameShape(Output.Shape, Target.Shape) then
    raise ENeuralError.CreateFmt('a loss of outputs %s against targets %s',
      [Output.ShapeText, Target.ShapeText]);
end;

function MseLoss(G: TGraph; Output, Target: TTensor): TTensor;
begin
  SameSize(Output, Target);
  Result := G.Mean(G.Square(G.Sub(Output, Target)));
end;

function MaeLoss(G: TGraph; Output, Target: TTensor): TTensor;
begin
  SameSize(Output, Target);
  Result := G.Mean(G.Abs(G.Sub(Output, Target)));
end;

function HuberLoss(G: TGraph; Output, Target: TTensor; Delta: Double):
  TTensor;  { entry point }
var
  Values, Slopes: TDoubleArray;
  Gap: Double;
  I: Integer;
begin
  SameSize(Output, Target);
  Values := nil;
  Slopes := nil;
  SetLength(Values, Output.Size);
  SetLength(Slopes, Output.Size);
  for I := 0 to High(Values) do
  begin
    Gap := Output.Data[I] - Target.Data[I];
    { small errors count by their square, large ones by their size }
    if Abs(Gap) <= Delta then
    begin
      Values[I] := 0.5 * Gap * Gap;
      Slopes[I] := Gap;
    end
    else
    begin
      { the line joins the parabola without a jump }
      Values[I] := Delta * (Abs(Gap) - 0.5 * Delta);
      Slopes[I] := Delta * Sign(Gap);
    end;
  end;
  { the slopes are given, so no further steps are recorded }
  Result := G.Mean(G.Custom(Output, Values, Slopes));
end;

{ 1 / |y|, and 0 where that has no value }
function Inverse(G: TGraph; Target: TTensor): TTensor;
var
  I: Integer;
begin
  Result := G.Zeros(Target.Shape);
  for I := 0 to Target.Size - 1 do
    { a target of 0 has no relative error and is left out }
    if Target.Data[I] <> 0.0 then
      Result.Data[I] := 1.0 / Abs(Target.Data[I]);
end;

function MapeLoss(G: TGraph; Output, Target: TTensor): TTensor;
begin
  SameSize(Output, Target);
  Result := G.Mean(G.Mul(G.Abs(G.Sub(Output, Target)), Inverse(G, Target)));
end;

function SmapeLoss(G: TGraph; Output, Target: TTensor): TTensor;
var
  Down: TTensor;
  Zero: TTensor;
  I: Integer;
begin
  SameSize(Output, Target);
  { the sum of both sizes, with the factor 2 at the end }
  Down := G.Add(G.Abs(Output), G.Abs(Target));
  { 0 / 0 counts as 0 }
  Zero := G.Zeros(Target.Shape);
  for I := 0 to Down.Size - 1 do
    if Down.Data[I] = 0.0 then
      { then the error is 0 as well, and 0 / 1 is 0 }
      Zero.Data[I] := 1.0;
  Result := G.Scale(G.Mean(G.Divide(G.Abs(G.Sub(Output, Target)),
    G.Add(Down, Zero))), 2.0);
end;

function PinballLoss(G: TGraph; Output, Target: TTensor; Q: Double): TTensor;
var
  Gap: TTensor;
begin
  SameSize(Output, Target);
  Gap := G.Sub(Target, Output);
  { too low costs Q, too high 1 - Q }
  Result := G.Mean(G.Maximum(G.Scale(Gap, Q), G.Scale(Gap, Q - 1.0)));
end;

constructor TLoss.Create(AWidth: Integer);
begin
  inherited Create;
  FWidth := AWidth;
end;

function TLoss.Point(const Row: TDoubleArray): Double;
begin
  { the first number is the value itself unless a class says otherwise }
  Result := Row[0];
end;

function TLoss.Quantile(const Row: TDoubleArray; Q: Double): Double;
  { entry point }
begin
  raise ENeuralError.CreateFmt('%s: this loss knows no quantiles (%g of %d ' +
    'numbers)', [ClassName, Q, Length(Row)]);
  Result := 0.0;
end;

constructor TPointLoss.Create(AKind: TPointLossKind; ADelta: Double);
begin
  inherited Create(1);
  FKind := AKind;
  FDelta := ADelta;
end;

function TPointLoss.Value(G: TGraph; Output, Target: TTensor): TTensor;
begin
  Result := nil;
  case FKind of
    plMse: Result := NeuralTraining.MseLoss(G, Output, Target);
    plMae: Result := NeuralTraining.MaeLoss(G, Output, Target);
    plHuber: Result := NeuralTraining.HuberLoss(G, Output, Target, FDelta);
    plSmape: Result := NeuralTraining.SmapeLoss(G, Output, Target);
    plMape: Result := NeuralTraining.MapeLoss(G, Output, Target);
  end;
end;

constructor TQuantileLoss.Create(const Quantiles: array of Double);
var
  I: Integer;
begin
  inherited Create(Length(Quantiles));
  if Length(Quantiles) = 0 then
    raise ENeuralError.Create('TQuantileLoss: no quantiles');
  SetLength(FQuantiles, Length(Quantiles));
  for I := 0 to High(Quantiles) do
  begin
    { ascending, so that Quantile can look between them }
    if not ((Quantiles[I] > 0.0) and (Quantiles[I] < 1.0)) or (I > 0) and
      (Quantiles[I] <= Quantiles[I - 1]) then
      raise ENeuralError.Create('TQuantileLoss: the quantiles have to rise ' +
        'between 0 and 1');
    FQuantiles[I] := Quantiles[I];
  end;
end;

function TQuantileLoss.Value(G: TGraph; Output, Target: TTensor): TTensor;
var
  Gap, Up: TTensor;
begin
  { one target against all quantiles }
  Gap := G.Sub(G.Unsqueeze(Target, Length(Target.Shape)), Output);
  Up := G.Input(FQuantiles, [FWidth]);
  Result := G.Mean(G.Maximum(G.Mul(Gap, Up), G.Mul(Gap, G.Scale(Up, 1.0,
    -1.0))));
end;

function TQuantileLoss.Point(const Row: TDoubleArray): Double;
var
  I, Best: Integer;
begin
  Best := 0;
  for I := 1 to High(FQuantiles) do
    { the quantile closest to the median }
    if Abs(FQuantiles[I] - 0.5) < Abs(FQuantiles[Best] - 0.5) then
      Best := I;
  Result := Row[Best];
end;

function TQuantileLoss.Quantile(const Row: TDoubleArray; Q: Double): Double;
var
  I: Integer;
begin
  if (Q < FQuantiles[0] - 1e-12) or (Q > FQuantiles[High(FQuantiles)] +
    1e-12) then
    raise ENeuralError.CreateFmt('TQuantileLoss: %g is outside the learnt ' +
      'quantiles', [Q]);
  I := 0;
  { the first learnt quantile that is not below Q }
  while (I < High(FQuantiles)) and (FQuantiles[I] < Q - 1e-12) do
    Inc(I);
  Result := Row[I];
  if (I > 0) and (FQuantiles[I] > Q + 1e-12) then
    { between two of them a straight line }
    Result := Row[I - 1] + (Row[I] - Row[I - 1]) * (Q - FQuantiles[I - 1]) /
      (FQuantiles[I] - FQuantiles[I - 1]);
end;

{ ---- Distributions ---- }

constructor TDistributionLoss.Create(AKind: TDistributionKind);
const
  { how many numbers of the output describe one value }
  cWidths: array[TDistributionKind] of Integer = (2, 3, 1, 2);
begin
  inherited Create(cWidths[AKind]);
  FKind := AKind;
end;

const
  cLeast = 1e-6;                 { so that no spread or rate is 0 }

function TDistributionLoss.Value(G: TGraph; Output, Target: TTensor):
  TTensor;
var
  Axis: Integer;
  Mu, Sigma, Nu, Alpha, Gap, R: TTensor;
  Row: TTensor;
  I: Integer;

  function Part(Index: Integer; Positive: Boolean): TTensor;
  begin
    { the softplus makes any number positive }
    Result := G.Squeeze(G.Slice(Output, Axis, Index, 1), Axis);
    if Positive then
      Result := G.Scale(G.Softplus(Result), 1.0, cLeast);
  end;

begin
  Axis := Length(Output.Shape) - 1;
  { the last axis holds the parameters }
  if (Axis < 1) or (Output.Shape[Axis] <> FWidth) then
    raise ENeuralError.CreateFmt('TDistributionLoss: %d numbers for each ' +
      'value, but the shape %s', [FWidth, Output.ShapeText]);
  Result := nil;
  case FKind of
    dkNormal:
      begin
        Mu := Part(0, False);
        Sigma := Part(1, True);
        SameSize(Mu, Target);
        { the distance in units of the deviation }
        Gap := G.Divide(G.Sub(Target, Mu), Sigma);
        { minus the logarithm of the density }
        Result := G.Scale(G.Add(G.Log(Sigma), G.Scale(G.Square(Gap), 0.5)),
          1.0, 0.5 * Ln(2.0 * Pi));
      end;
    dkStudentT:
      begin
        { more than 2 degrees of freedom, so that there is a variance }
        Nu := G.Scale(Part(0, True), 1.0, 2.0);
        Mu := Part(1, False);
        Sigma := Part(2, True);
        SameSize(Mu, Target);
        Gap := G.Divide(G.Sub(Target, Mu), Sigma);
        { log(1 + gap^2 / nu) * (nu + 1) / 2 }
        Result := G.Mul(G.Scale(Nu, 0.5, 0.5), G.Log(G.Scale(G.Divide(
          G.Square(Gap), Nu), 1.0, 1.0)));
        { the parts of the density that do not depend on the gap }
        Result := G.Add(Result, G.Add(G.Log(Sigma), G.Scale(G.Log(Nu), 0.5,
          0.5 * Ln(Pi))));
        Result := G.Add(Result, G.Sub(G.Unary(G.Scale(Nu, 0.5), ukLogGamma),
          G.Unary(G.Scale(Nu, 0.5, 0.5), ukLogGamma)));
      end;
    dkPoisson:
      begin
        Mu := Part(0, True);
        SameSize(Mu, Target);
        { ln(y!) does not depend on the network, so it needs no slope }
        Row := G.Zeros(Target.Shape);
        for I := 0 to Row.Size - 1 do
          Row.Data[I] := MathX.Lgamma(Target.Data[I] + 1.0);
        Result := G.Add(G.Sub(Mu, G.Mul(Target, G.Log(Mu))), Row);
      end;
    dkNegBinomial:
      begin
        Mu := Part(0, True);
        Alpha := Part(1, True);
        SameSize(Mu, Target);
        { the number of successes, which need not be whole }
        R := G.Divide(G.Full([1], 1.0), Alpha);
        Row := G.Zeros(Target.Shape);
        for I := 0 to Row.Size - 1 do
          Row.Data[I] := MathX.Lgamma(Target.Data[I] + 1.0);
        { lgamma(r) - lgamma(y + r) + lgamma(y + 1)
          + (r + y) log(r + mu) - r log(r) - y log(mu) }
        Result := G.Add(G.Sub(G.Unary(R, ukLogGamma), G.Unary(G.Add(R,
          Target), ukLogGamma)), Row);
        Result := G.Add(Result, G.Mul(G.Add(R, Target), G.Log(G.Add(R,
          Mu))));
        Result := G.Sub(Result, G.Add(G.Mul(R, G.Log(R)), G.Mul(Target,
          G.Log(Mu))));
      end;
  end;
  Result := G.Mean(Result);
end;

function SoftplusOf(X: Double): Double;
begin
  if X > 0.0 then
    { the same function as in the graph, but for single numbers }
    Result := X + MathX.Log1p(Exp(-X)) + cLeast
  else
    Result := MathX.Log1p(Exp(X)) + cLeast;
end;

{ The parameters themselves: Student's t as degrees, centre, spread }
function TDistributionLoss.Settings(const Row: TDoubleArray): TDoubleArray;
begin
  if Length(Row) <> FWidth then
    raise ENeuralError.CreateFmt('TDistributionLoss: %d numbers, not %d',
      [FWidth, Length(Row)]);
  Result := Copy(Row);
  { the raw numbers become what the distribution needs }
  case FKind of
    dkNormal:
      Result[1] := SoftplusOf(Row[1]);
    dkStudentT:
      begin
        Result[0] := 2.0 + SoftplusOf(Row[0]);
        Result[2] := SoftplusOf(Row[2]);
      end;
    dkPoisson:
      Result[0] := SoftplusOf(Row[0]);
    dkNegBinomial:
      begin
        Result[0] := SoftplusOf(Row[0]);
        Result[1] := SoftplusOf(Row[1]);
      end;
  end;
end;

function TDistributionLoss.Point(const Row: TDoubleArray): Double;
var
  Given: TDoubleArray;
begin
  Given := Settings(Row);
  { the centre of Student's t is its second number }
  if FKind = dkStudentT then
    Result := Given[1]
  else
    Result := Given[0];
end;

function TDistributionLoss.StdDev(const Row: TDoubleArray): Double;
var
  Given: TDoubleArray;
begin
  Given := Settings(Row);
  Result := 0.0;
  case FKind of
    dkNormal: Result := Given[1];
    { the variance of Student's t is wider by nu / (nu - 2) }
    dkStudentT: Result := Given[2] * Sqrt(Given[0] / (Given[0] - 2.0));
    dkPoisson: Result := Sqrt(Given[0]);
    { more than for Poisson, by Alpha times the square of the mean }
    dkNegBinomial: Result := Sqrt(Given[0] + Given[1] * Sqr(Given[0]));
  end;
end;

function TDistributionLoss.CountChance(const Given: TDoubleArray;
  Count: Integer): Double;
var
  R, Mu: Double;
begin
  Mu := Given[0];
  if FKind = dkPoisson then
    { by logarithms, as the factorial would overflow }
    Exit(Exp(Count * Ln(Mu) - Mu - MathX.Lgamma(Count + 1.0)));
  R := 1.0 / Given[1];
  Result := Exp(MathX.Lgamma(Count + R) - MathX.Lgamma(Count + 1.0) -
    MathX.Lgamma(R) + R * Ln(R / (R + Mu)) + Count * Ln(Mu / (R + Mu)));
end;

function TDistributionLoss.Quantile(const Row: TDoubleArray; Q: Double):
  Double;  { entry point }
const
  cMostCounts = 10000000;
var
  Given: TDoubleArray;
  Total: Double;
  Count: Integer;
begin
  if not ((Q > 0.0) and (Q < 1.0)) then
    raise ENeuralError.Create('Quantile: from 0 to 1, without the ends');
  Given := Settings(Row);
  Result := 0.0;
  case FKind of
    dkNormal:
      Result := Given[0] + Given[1] * StatsModels.NormPpf(Q);
    dkStudentT:
      Result := Given[1] + Given[2] * StatsModels.StudentPpf(Q, Given[0]);
    dkPoisson, dkNegBinomial:
      begin
        { counts have no formula: add up the chances until Q is reached }
        Count := 0;
        Total := CountChance(Given, 0);
        { the limit keeps a wild forecast from running for ever }
        while (Total < Q) and (Count < cMostCounts) do
        begin
          Inc(Count);
          Total := Total + CountChance(Given, Count);
        end;
        Result := Count;
      end;
  end;
end;

{ ---- Gradients ---- }

function GradNorm(const Parameters: TTensors): Double;
var
  T: TTensor;
  V, Total: Double;
begin
  { the length of all gradients taken as one vector }
  Total := 0.0;
  for T in Parameters do
    for V in T.Grad do
      Total := Total + V * V;
  Result := Sqrt(Total);
end;

function ClipNorm(const Parameters: TTensors; MaxNorm: Double): Double;
var
  T: TTensor;
  Factor: Double;
  I: Integer;
begin
  Result := NeuralTraining.GradNorm(Parameters);
  { as in PyTorch, with a little added against a division by 0 }
  Factor := MaxNorm / (Result + 1e-6);
  if Factor < 1.0 then
    { all gradients shrink by the same factor, so the direction stays }
    for T in Parameters do
      for I := 0 to High(T.Grad) do
        T.Grad[I] := T.Grad[I] * Factor;
end;

procedure ClipValue(const Parameters: TTensors; Limit: Double);
var
  T: TTensor;
  I: Integer;
begin
  for T in Parameters do
    for I := 0 to High(T.Grad) do
      { here each number by itself, which can change the direction }
      T.Grad[I] := Math.EnsureRange(T.Grad[I], -Limit, Limit);
end;

procedure ClearGrads(const Parameters: TTensors);
var
  T: TTensor;
begin
  for T in Parameters do
    T.ClearGrad;
end;

{ ---- Optimisers ---- }

constructor TOptimizer.Create(const Parameters: TTensors; Kind:
  TOptimizerKind; ALearningRate: Double);
begin
  inherited Create;
  FParameters := Copy(Parameters);
  FKind := Kind;
  LearningRate := ALearningRate;
  { the defaults of PyTorch }
  Beta1 := 0.9;
  Beta2 := 0.999;
  Epsilon := 1e-8;
  case Kind of
    omAdamW: WeightDecay := 0.01;
    omRmsProp: Beta2 := 0.99;
    omAdagrad: Epsilon := 1e-10;
  end;
  SetLength(FFirst, Length(FParameters));
  SetLength(FSecond, Length(FParameters));
end;

procedure TOptimizer.Step;  { entry point }
var
  P, I: Integer;
  T: TTensor;
  D, Fix1, Fix2: Double;
begin
  Inc(FSteps);
  { the averages start at 0 and are too small at first; this corrects it }
  Fix1 := 1.0 - Power(Beta1, FSteps);
  Fix2 := 1.0 - Power(Beta2, FSteps);
  for P := 0 to High(FParameters) do
  begin
    T := FParameters[P];
    if T.Grad = nil then
      Continue;                  { took no part, as in PyTorch }
    { the memory is made when it is first needed }
    if FSecond[P] = nil then
    begin
      SetLength(FFirst[P], T.Size);
      SetLength(FSecond[P], T.Size);
    end;
    for I := 0 to T.Size - 1 do
    begin
      D := T.Grad[I];
      if FKind = omAdamW then
        { AdamW shrinks the weights directly }
        T.Data[I] := T.Data[I] * (1.0 - LearningRate * WeightDecay)
      else
        { the others add the penalty to the gradient }
        D := D + WeightDecay * T.Data[I];
      case FKind of
        omSgd:
          if Momentum <> 0.0 then
          begin
            { the speed that was built up goes on }
            FFirst[P][I] := Momentum * FFirst[P][I] + D;
            if Nesterov then
              D := D + Momentum * FFirst[P][I]
            else
              D := FFirst[P][I];
          end;
        omAdam, omAdamW:
          begin
            { the average direction and the average square }
            FFirst[P][I] := Beta1 * FFirst[P][I] + (1.0 - Beta1) * D;
            FSecond[P][I] := Beta2 * FSecond[P][I] + (1.0 - Beta2) * D * D;
            { so each weight moves at its own pace }
            D := FFirst[P][I] / Fix1 / (Sqrt(FSecond[P][I] / Fix2) +
              Epsilon);
          end;
        omRmsProp:
          begin
            FSecond[P][I] := Beta2 * FSecond[P][I] + (1.0 - Beta2) * D * D;
            D := D / (Sqrt(FSecond[P][I]) + Epsilon);
            if Momentum <> 0.0 then
            begin
              FFirst[P][I] := Momentum * FFirst[P][I] + D;
              D := FFirst[P][I];
            end;
          end;
        omAdagrad:
          begin
            { all squares so far, so the steps become smaller and smaller }
            FSecond[P][I] := FSecond[P][I] + D * D;
            D := D / (Sqrt(FSecond[P][I]) + Epsilon);
          end;
      end;
      { downhill }
      T.Data[I] := T.Data[I] - LearningRate * D;
    end;
  end;
  { the next step starts from empty gradients }
  NeuralTraining.ClearGrads(FParameters);
end;

{ ---- Schedules ---- }

function StepRate(Base: Double; Epoch, Every: Integer; Gamma: Double):
  Double;
begin
  { every so many epochs the rate falls by the factor }
  Result := Base * Power(Gamma, Epoch div Every);
end;

function ExponentialRate(Base: Double; Epoch: Integer; Gamma: Double):
  Double;
begin
  Result := Base * Power(Gamma, Epoch);
end;

function CosineRate(Base: Double; Epoch, Period: Integer; MinRate: Double):
  Double;
begin
  { half a wave from the first rate down to the least }
  Result := MinRate + (Base - MinRate) * (1.0 + Cos(Pi * Epoch / Period)) /
    2.0;
end;

function OneCycleRate(Peak: Double; Step, Steps: Integer; UpShare,
  StartDivisor, FinalDivisor: Double): Double;
var
  Top, Last, Start, Finish: Double;

  function Between(A, B, Share: Double): Double;
  begin
    { half a wave from A to B }
    Result := B + (A - B) / 2.0 * (1.0 + Cos(Pi * Share));
  end;

begin
  Start := Peak / StartDivisor;
  { the end lies far below the start }
  Finish := Start / FinalDivisor;
  Top := UpShare * Steps - 1.0;
  Last := Steps - 1.0;
  { up to the peak, then down until the end }
  if Step <= Top then
    Result := Between(Start, Peak, Step / Top)
  else
    Result := Between(Peak, Finish, (Step - Top) / (Last - Top));
end;

function WarmupRate(Width, Step, Warmup: Integer): Double;
begin
  { rises in a line during the warm-up, then falls with the root of the steps
    }
  Result := Math.Min(1.0 / Sqrt(Step), Step * Power(Warmup, -1.5)) /
    Sqrt(Width);
end;

{ ---- Stopping ---- }

function NewPlateau(Factor: Double; Patience: Integer; Threshold, MinRate:
  Double): TPlateau;
begin
  Result.Factor := Factor;
  Result.Patience := Patience;
  Result.Threshold := Threshold;
  Result.MinRate := MinRate;
  Result.Best := Infinity;
  Result.Bad := 0;
end;

function TPlateau.Next(Rate, Loss: Double): Double;
begin
  Result := Rate;
  { better by more than the threshold }
  if Loss < Best * (1.0 - Threshold) then
  begin
    Best := Loss;
    Bad := 0;
  end
  else
    Inc(Bad);
  { too many epochs without progress: lower the rate }
  if Bad > Patience then
  begin
    Result := Math.Max(Rate * Factor, MinRate);
    { PyTorch leaves out changes that are too small to matter }
    if Rate - Result <= 1e-8 then
      Result := Rate;
    Bad := 0;
  end;
end;

function NewEarlyStopping(Patience: Integer; MinDelta: Double):
  TEarlyStopping;
begin
  Result.Patience := Patience;
  Result.MinDelta := MinDelta;
  Result.Best := Infinity;
  Result.Bad := 0;
  Result.Epoch := 0;
  Result.BestEpoch := -1;
end;

function TEarlyStopping.Improved(Loss: Double): Boolean;
begin
  { NaN is never better }
  Result := not IsNan(Loss) and (Loss < Best - MinDelta);
  if Result then
  begin
    Best := Loss;
    Bad := 0;
    { so that the best weights can be named later }
    BestEpoch := Epoch;
  end
  else
    Inc(Bad);
  Inc(Epoch);
end;

function TEarlyStopping.Stop: Boolean;
begin
  Result := Bad >= Patience;
end;

end.
