unit MlNgboost;

{ MlNgboost - gradient boosting that forecasts a distribution.

  TNgboost is NGBRegressor of ngboost 0.7 with its normal distribution: for
  every row it forecasts a mean and a standard deviation, and with them an
  interval. The book on time series uses it as its first example of
  probabilistic forecasting (chapter 17):

    Model := MlNgboost.TNgboost.Create;
    try
      Model.Fit(X, Y);
      Model.Interval(XTest, 0.9, Lower, Upper);
    finally
      Model.Free;
    end;

  Each round fits one small tree to the natural gradient of the mean and
  one to that of the logarithm of the standard deviation, then looks for a
  good length of the step (Duan and others: "NGBoost: Natural Gradient
  Boosting for Probabilistic Prediction", 2020).

  With LogNormal the logarithm of the target is normal: for targets that
  are always positive. Mean, Deviation and Predict then refer to the
  logarithm, Interval to the target itself.

  Written after the paper and checked against ngboost; no source is
  translated here.

  Not here: other distributions, the CRP score as the loss, drawing rows
  and features at random, base models other than trees.

  Goldens: src/machinelearning_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, MachineLearning, MlTree;

type
  TNgboost = class(TRegressor)
  private
    FMeanTrees, FDeviationTrees: TRegressionTrees;
    FScales: TDoubleArray;
    FFirstMean, FFirstLog: Double;
    FFeatureCount: Integer;
  public
    Rounds: Integer;           { n_estimators }
    LearningRate: Double;
    MaxDepth: Integer;         { of the trees }
    MinSamplesLeaf: Integer;
    { Stop when the mean step is shorter than this }
    Tolerance: Double;
    LogNormal: Boolean;
    constructor Create(ARounds: Integer = 500; ALearningRate: Double = 0.01);
    procedure Fit(const X: TMlMatrix; const Y: TDoubleArray;
      const W: TDoubleArray = nil); override;
    { The distribution of each row }
    procedure Distribution(const X: TMlMatrix;
      out Mean, Deviation: TDoubleArray);
    { The mean of each row }
    function Predict(const X: TMlMatrix): TDoubleArray; override;
    { The value that is not exceeded with probability Q }
    function PredictQuantile(const X: TMlMatrix; Q: Double): TDoubleArray;
    { The range that holds the share Level, as much missing on either side }
    procedure Interval(const X: TMlMatrix; Level: Double;
      out Lower, Upper: TDoubleArray);
    { The importance of the features for the mean }
    function Importance: TDoubleArray; override;
    function Clone: TRegressor; override;
  end;

{ The mean negative log likelihood of values under normal distributions }
function NormalLoss(const Y, Mean, Deviation: TDoubleArray;
  const W: TDoubleArray = nil): Double;

implementation

uses
  Math, MathX, StatsModels;

const
  cHalfLog2Pi = 0.91893853320467274178;

{ LogDev: the logarithms of the deviations. Infinite if a step was so large
  that the loss cannot be computed. }
function LossOf(const Y, Mean, LogDev, W: TDoubleArray): Double;
var
  Sum, Total, Weight, Exponent: Double;
  I: Integer;
begin
  Sum := 0.0;
  Total := 0.0;
  Weight := 1.0;
  for I := 0 to High(Y) do
  begin
    if W <> nil then
      Weight := W[I];
    Exponent := -2.0 * LogDev[I];
    { beyond this the exponential or the square would overflow }
    if (Abs(Exponent) > 600.0) or (Abs(Y[I] - Mean[I]) > 1e100) then
      Exit(MathX.Inf);
    { the negative logarithm of the normal density }
    Sum := Sum + Weight * (0.5 * Sqr(Y[I] - Mean[I]) * Exp(Exponent) +
      LogDev[I] + cHalfLog2Pi);
    Total := Total + Weight;
  end;
  Result := Sum / Total;
end;

function NormalLoss(const Y, Mean, Deviation: TDoubleArray;
  const W: TDoubleArray): Double;  { entry point }
var
  Logs: TDoubleArray;
  I: Integer;
begin
  if (Length(Y) = 0) or (Length(Mean) <> Length(Y)) or
    (Length(Deviation) <> Length(Y)) or
    ((W <> nil) and (Length(W) <> Length(Y))) then
    raise EMlError.Create('values, means and deviations must have the ' +
      'same length, at least 1');
  Logs := nil;
  SetLength(Logs, Length(Y));
  for I := 0 to High(Y) do
  begin
    { also refuses NaN }
    if not (Deviation[I] > 0.0) then
      raise EMlError.Create('a deviation must be above 0');
    Logs[I] := Ln(Deviation[I]);
  end;
  Result := LossOf(Y, Mean, Logs, W);
end;

constructor TNgboost.Create(ARounds: Integer; ALearningRate: Double);
begin
  inherited Create;
  Rounds := ARounds;
  LearningRate := ALearningRate;
  MaxDepth := 3;
  MinSamplesLeaf := 1;
  Tolerance := 1e-4;
end;

function Moved(const From, Step: TDoubleArray; Scale: Double): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(From));
  { minus, as the trees learn the slope of the loss }
  for I := 0 to High(From) do
    Result[I] := From[I] - Scale * Step[I];
end;

procedure TNgboost.Fit(const X: TMlMatrix; const Y: TDoubleArray;
  const W: TDoubleArray);  { entry point }
var
  Tree: TDecisionTree;
  Target, Mean, LogDev, Slope, MeanStep, DevStep: TDoubleArray;
  Center, Spread, First, Loss, Scale, StepLength: Double;
  R, I: Integer;
begin
  MachineLearning.CheckData(X, Y, W);
  if (Rounds < 1) or not (LearningRate > 0.0) then
    raise EMlError.Create('Rounds must be at least 1 and LearningRate ' +
      'above 0');
  Target := Y;
  { log-normal means that the logarithm has a normal distribution }
  if LogNormal then
  begin
    Target := nil;
    SetLength(Target, Length(Y));
    for I := 0 to High(Y) do
    begin
      if not (Y[I] > 0.0) then
        raise EMlError.CreateFmt('LogNormal needs targets above 0; row %d ' +
          'has none', [I]);
      Target[I] := Ln(Y[I]);
    end;
  end;
  { every forecast starts from the mean and the deviation of all rows }
  Center := StatsModels.StatsMean(Target);
  Spread := 0.0;
  for I := 0 to High(Target) do
    Spread := Spread + Sqr(Target[I] - Center);
  if not (Spread > 0.0) then
    raise EMlError.Create('the target is the same everywhere: there is no ' +
      'deviation to forecast');
  FFirstMean := Center;
  { half the logarithm of the variance is that of the deviation }
  FFirstLog := 0.5 * Ln(Spread / Length(Target));
  FFeatureCount := Length(X);
  FMeanTrees := nil;
  FDeviationTrees := nil;
  FScales := nil;
  Mean := nil;
  LogDev := nil;
  Slope := nil;
  SetLength(Mean, Length(Y));
  SetLength(LogDev, Length(Y));
  SetLength(Slope, Length(Y));
  for I := 0 to High(Y) do
  begin
    Mean[I] := FFirstMean;
    LogDev[I] := FFirstLog;
  end;
  SetLength(FMeanTrees, Rounds);
  SetLength(FDeviationTrees, Rounds);
  SetLength(FScales, Rounds);
  Tree := TDecisionTree.Create(MaxDepth);
  try
    Tree.MinSamplesLeaf := MinSamplesLeaf;
    for R := 0 to Rounds - 1 do
    begin
      { The natural gradient: the slope, seen through the information that
        the distribution has about its parameters }
      for I := 0 to High(Y) do
        { for the mean this is just its error }
        Slope[I] := Mean[I] - Target[I];
      Tree.Fit(X, Slope, W);
      FMeanTrees[R] := Tree.Trees[0];
      MeanStep := Tree.Predict(X);
      for I := 0 to High(Y) do
        { for the logarithm of the deviation: 0 when the error is as large as
          expected }
        Slope[I] := 0.5 * (1.0 - Sqr(Mean[I] - Target[I]) *
          Exp(-2.0 * LogDev[I]));
      Tree.Fit(X, Slope, W);
      FDeviationTrees[R] := Tree.Trees[0];
      DevStep := Tree.Predict(X);
      { the mean length of a step, to see whether there is still progress }
      StepLength := 0.0;
      for I := 0 to High(Y) do
        StepLength := StepLength + Sqrt(Sqr(MeanStep[I]) + Sqr(DevStep[I]));
      StepLength := StepLength / Length(Y);
      { Double the step while the loss falls, then halve it until it is
        below the loss at the start }
      First := LossOf(Target, Mean, LogDev, W);
      Scale := 1.0;
      while True do
      begin
        Loss := LossOf(Target, Moved(Mean, MeanStep, Scale),
          Moved(LogDev, DevStep, Scale), W);
        { the first step that is too long ends the doubling }
        if (Loss > First) or (Scale > 256.0) then
          Break;
        Scale := 2.0 * Scale;
      end;
      while not (StepLength * Scale < Tolerance) and
        not (LossOf(Target, Moved(Mean, MeanStep, Scale),
        Moved(LogDev, DevStep, Scale), W) < First) do
        Scale := 0.5 * Scale;
      FScales[R] := Scale;
      { only a part of the best step, against overfitting }
      Mean := Moved(Mean, MeanStep, LearningRate * Scale);
      LogDev := Moved(LogDev, DevStep, LearningRate * Scale);
      { the steps have become tiny, so the later rounds are not needed }
      if StepLength < Tolerance then
      begin
        SetLength(FMeanTrees, R + 1);
        SetLength(FDeviationTrees, R + 1);
        SetLength(FScales, R + 1);
        Break;
      end;
    end;
  finally
    Tree.Free;
  end;
end;

procedure TNgboost.Distribution(const X: TMlMatrix;
  out Mean, Deviation: TDoubleArray);  { entry point }
var
  Step: Double;
  R, I: Integer;
begin
  if FScales = nil then
    raise EMlError.Create('the model is not fitted yet');
  if Length(X) <> FFeatureCount then
    raise EMlError.CreateFmt('the model was fitted to %d columns, not %d',
      [FFeatureCount, Length(X)]);
  Mean := nil;
  Deviation := nil;
  SetLength(Mean, Length(X[0]));
  SetLength(Deviation, Length(X[0]));
  for I := 0 to High(Mean) do
  begin
    { the same sums as during Fit }
    Mean[I] := FFirstMean;
    Deviation[I] := FFirstLog;
  end;
  for R := 0 to High(FScales) do
  begin
    Step := LearningRate * FScales[R];
    for I := 0 to High(Mean) do
    begin
      { the trees compare in single precision }
      Mean[I] := Mean[I] - Step * FMeanTrees[R][
        MlTree.TreeLeaf(FMeanTrees[R], X, I, True)].Value;
      Deviation[I] := Deviation[I] - Step * FDeviationTrees[R][
        MlTree.TreeLeaf(FDeviationTrees[R], X, I, True)].Value;
    end;
  end;
  { from the logarithm to the deviation; it is always above 0 }
  for I := 0 to High(Deviation) do
    Deviation[I] := Exp(Deviation[I]);
end;

function TNgboost.Predict(const X: TMlMatrix): TDoubleArray;
var
  Deviation: TDoubleArray;
begin
  Distribution(X, Result, Deviation);
end;

function TNgboost.PredictQuantile(const X: TMlMatrix;
  Q: Double): TDoubleArray;  { entry point }
var
  Deviation: TDoubleArray;
  Z: Double;
  I: Integer;
begin
  if not ((Q > 0.0) and (Q < 1.0)) then
    raise EMlError.Create('a quantile lies between 0 and 1');
  { the quantile of the normal distribution with mean 0 and deviation 1 }
  Z := StatsModels.NormPpf(Q);
  Distribution(X, Result, Deviation);
  for I := 0 to High(Result) do
  begin
    Result[I] := Result[I] + Z * Deviation[I];
    { the logarithm keeps the order, so quantiles can be converted directly }
    if LogNormal then
      Result[I] := Exp(Result[I]);
  end;
end;

procedure TNgboost.Interval(const X: TMlMatrix; Level: Double;
  out Lower, Upper: TDoubleArray);  { entry point }
begin
  if not ((Level > 0.0) and (Level < 1.0)) then
    raise EMlError.Create('Level must lie between 0 and 1');
  { the same share is left out on both sides }
  Lower := PredictQuantile(X, 0.5 - 0.5 * Level);
  Upper := PredictQuantile(X, 0.5 + 0.5 * Level);
end;

function TNgboost.Importance: TDoubleArray;
var
  Total: Double;
  R, I: Integer;
begin
  if FScales = nil then
    raise EMlError.Create('the model is not fitted yet');
  Result := nil;
  SetLength(Result, FFeatureCount);
  { every tree counts by the length of its step }
  for R := 0 to High(FMeanTrees) do
  begin
    { only the trees for the mean count here }
    Total := 0.0;
    for I := 0 to High(FMeanTrees[R]) do
      if FMeanTrees[R][I].Feature >= 0 then
        Total := Total + FMeanTrees[R][I].Gain;
    if Total > 0.0 then
      { a leaf has no feature }
      for I := 0 to High(FMeanTrees[R]) do
        if FMeanTrees[R][I].Feature >= 0 then
          Result[FMeanTrees[R][I].Feature] :=
            Result[FMeanTrees[R][I].Feature] +
            FScales[R] * FMeanTrees[R][I].Gain / Total;
  end;
  Total := 0.0;
  for I := 0 to High(Result) do
    Total := Total + Result[I];
  if Total > 0.0 then
    for I := 0 to High(Result) do
      Result[I] := Result[I] / Total;
end;

function TNgboost.Clone: TRegressor;
var
  R: TNgboost;
begin
  R := TNgboost.Create(Rounds, LearningRate);
  R.MaxDepth := MaxDepth;
  R.MinSamplesLeaf := MinSamplesLeaf;
  R.Tolerance := Tolerance;
  R.LogNormal := LogNormal;
  Result := R;
end;

end.
