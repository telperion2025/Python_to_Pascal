program backtest_demo;

{ From a raw series to a forecast with limits (the ForecastTools units), as
  chapters 2, 6, 7, 9, 17 and 18 of "Modern Time Series Forecasting with
  Python" go about it: daily sales with a gap and two outliers are repaired,
  made stationary, forecast by three methods in a backtest, combined, and
  given limits by conformal prediction. Every step names its Python
  counterpart. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, PyTypes, MathX, NumpyRandom, Forecast, ForecastErrors,
  ForecastClean, ForecastTransform, ForecastValidate, ForecastCombine,
  ForecastSteps, ForecastConformal, MlLinear;

const
  { forty weeks; the last two are kept for the end }
  cDays = 280;
  cWeek = 7;
  cAhead = 14;

{ y = trend + season + noise, in quarters, so that every processor computes
  the same numbers }
{ values to begin with }
function Sales: TDoubleArray;
const
  cProfile: array[0..6] of Double = (-6, -4, -2, 0, 3, 9, 0);
var
  R: TNumpyRandom;
  Noise: TDoubleArray;
  I: Integer;
begin
  NumpyRandom.Seed(R, 20);
  { errors that keep 0.6 of the one before }
  Noise := ForecastClean.RedNoise(R, cDays, 2.5, 0.6);
  Result := nil;
  SetLength(Result, cDays);
  for I := 0 to cDays - 1 do
    { quarters are exact in binary }
    Result[I] := Round(4.0 * (80.0 + Noise[I])) / 4.0 + 0.125 * I +
      cProfile[I mod cWeek];
end;

{ ts.interpolate(...) on the series without its season }
{ spoils the series first and then repairs it }
function Repaired(const Y: TDoubleArray): TDoubleArray;
var
  Raw: TDoubleArray;
  Marks: TMarks;
  Trend: TDetrend;
  I: Integer;
begin
  Raw := Copy(Y);
  { two outliers and a gap }
  Raw[40] := Raw[40] + 30;
  Raw[121] := Raw[121] - 28;
  for I := 90 to 97 do
    Raw[I] := MathX.NaN;
  { the gap is filled with the season in mind, not by a straight line only }
  Result := ForecastClean.SeasonalInterpolate(Raw, cWeek);
  WriteLn(Format('Gap of 8 days filled, %.2f away from the truth',
    [ForecastErrors.ErrorOf(feMae, Copy(Y, 90, 8), Copy(Result, 90, 8))]));
  { the test compares with the median, so the trend has to go first }
  Trend := TDetrend.Create;
  try
    { at most five outliers }
    Marks := ForecastClean.SeasonalEsdOutliers(Trend.FitTransform(Result),
      cWeek, 5);
  finally
    Trend.Free;
  end;
  Write('Outliers on the days');
  for I := 0 to High(Marks) do
    if Marks[I] then
      Write(' ', I);
  WriteLn;
  { marked days become gaps and are filled in the same way }
  Result := ForecastClean.SeasonalInterpolate(ForecastClean.WithoutMarked(
    Result, Marks), cWeek);
end;

{ ---- The methods: each forecasts Horizon values from those of Y ---- }

function WeekBefore(const Y: TDoubleArray; Horizon: Integer): TDoubleArray;
begin
  Result := Forecast.SeasonalNaive(Y, cWeek, Horizon, 0).Mean;
end;

{ AutoStationaryTransformer, then a regression on the last 14 values }
{ both strategies share this }
function Steps(const Y: TDoubleArray; Horizon: Integer;
  Strategy: TStepStrategy): TDoubleArray;
var
  Work: TAutoStationary;
  Model: TStepForecaster;
begin
  Work := TAutoStationary.Create(cWeek);
  { a regression that is given the last 14 values }
  Model := TStepForecaster.Create(TLinearRegression.Create, Strategy, 14,
    Horizon);
  try
    { learns from the series without trend and season }
    Model.Fit(Work.FitTransform(Y));
    { the forecast gets both back }
    Result := Work.Inverse(Model.Predict, Length(Y));
  finally
    Model.Free;
    Work.Free;
  end;
end;

{ one model, whose forecast goes in again for the next day }
function Recursive(const Y: TDoubleArray; Horizon: Integer): TDoubleArray;
begin
  Result := Steps(Y, Horizon, ssRecursive);
end;

{ a model for each day ahead }
function Direct(const Y: TDoubleArray; Horizon: Integer): TDoubleArray;
begin
  Result := Steps(Y, Horizon, ssDirect);
end;

{ a method is a function, so they fit into a list }
const
  cMethods: array[0..2] of TForecastMethod = (@WeekBefore, @Recursive,
    @Direct);
  cNames: array[0..2] of string = ('a week before', 'recursive', 'direct');
var
  Y, Train, Truth, Mean: TDoubleArray;
  Folds: TFolds;
  Past: array[0..2] of TBacktest;
  Seen, Next: array[0..2] of TDoubleArray;
  Pool: TForecastPool;
  Best: TCombination;
  Limits: TLimits;
  Width: Double;
  I: Integer;
begin
  { the truth of the last fortnight is not shown to any method }
  Y := Repaired(Sales);
  Train := Copy(Y, 0, cDays - cAhead);
  Truth := Copy(Y, cDays - cAhead, cAhead);

  { TimeSeriesSplit(n_splits=8, test_size=14) }
  { eight fortnights one after the other; each time only what was before it is
    used }
  Folds := ForecastValidate.HoldoutFolds(Length(Train),
    Length(Train) - 8 * cAhead, cAhead);
  WriteLn;
  WriteLn('Backtest over ', Length(Folds), ' fortnights:   MAE   MASE   bias');
  for I := 0 to 2 do
  begin
    Past[I] := ForecastValidate.Backtest(Train, cMethods[I], Folds);
    { what it forecast in the past, and what it says now }
    Seen[I] := Past[I].Forecast;
    Next[I] := cMethods[I](Train, cAhead);
    WriteLn(Format('  %-24s%6.2f%7.2f%6.1f%%', [cNames[I],
      ForecastErrors.ErrorOf(feMae, Past[I].Actual, Seen[I]),
      ForecastErrors.ScaledError(Past[I].Actual, Seen[I], Train, cWeek),
      { bias: whether it is too high or too low on average }
      ForecastErrors.ErrorOf(feBias, Past[I].Actual, Seen[I])]));
  end;

  { greedy_optimization(objective, ensemble_forecasts) }
  { which of the methods are best when their mean is taken }
  Pool := TForecastPool.Create(Past[0].Actual, cNames, Seen);
  try
    Best := Pool.Greedy;
    WriteLn;
    WriteLn('Best combination: ', Pool.NamesOf(Best.Members));
  finally
    Pool.Free;
  end;
  { the mean of those that were chosen }
  Mean := ForecastCombine.CombineMean(ForecastCombine.Choose(Next,
    Best.Members));

  { the errors of the past tell how wide the limits have to be for nine of ten
    days }
  { ConformalPrediction(level=90).fit(calibration).predict(test) }
  Width := ForecastConformal.ConformalQuantile(
    ForecastConformal.ConformalScores(csResidual, Past[0].Actual,
    ForecastCombine.CombineMean(ForecastCombine.Choose(Seen,
    Best.Members))), 0.1);
  Limits := ForecastConformal.ConformalLimits(csResidual, Mean, Width);
  { did it work: how many of the true values are inside }
  WriteLn(Format('The next fortnight: MAE %.2f, %d of %d days within %.2f',
    [ForecastErrors.ErrorOf(feMae, Truth, Mean),
    Round(cAhead * ForecastErrors.Coverage(Truth, Limits.Lower,
    Limits.Upper)), cAhead, Width]));
end.
