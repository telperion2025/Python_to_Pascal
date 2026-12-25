program test_ForecastTools;

{ Tests for the ForecastTools units. Goldens come from
  src/forecasttools_goldens.py, which is described there. Exits 1 if a check
  fails. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, PyTypes, TestKit, MathX, Json, NumpyRandom, StatsModels,
  StatsTime, Tables, TablesTime, MachineLearning, MlLinear, MlTree, ForecastErrors,
  ForecastValidate, ForecastTransform, ForecastClean, ForecastCombine,
  ForecastSteps, ForecastConformal, ForecastHierarchy, TablesFeatures,
  SeriesFeatures;

{$I forecasttools_goldens.inc}

var
  Series: array of TDoubleArray;

{ ---- Goldens ---- }

function ToFloats(const Text: string): TDoubleArray;
var
  V: TJsonValue;
  I: Integer;
begin
  V := Json.JsonParse(Text);
  Result := nil;
  SetLength(Result, Length(V.Items));
  for I := 0 to High(Result) do
    if V.Items[I].Kind = jkNull then
      Result[I] := MathX.NaN
    else
      Result[I] := V.Items[I].NumberValue;
end;

function Golden(const Name: string): TDoubleArray;
var
  I: Integer;
begin
  for I := 0 to High(FtNames) do
    if FtNames[I] = Name then
      Exit(ToFloats(FtExpected[I]));
  TestKit.Check(False, 'no golden ' + Name);
  Result := nil;
end;

{ The largest difference, relative to the value if that is above 1 }
procedure Compare(const Name: string; const Actual: TDoubleArray;
  Tol: Double = 1e-9);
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
    if Math.IsNan(Expected[I]) or Math.IsNan(Actual[I]) then
    begin
      if Math.IsNan(Expected[I]) <> Math.IsNan(Actual[I]) then
        Away := MathX.Inf;
    end
    else
      Away := Math.Max(Away, Abs(Expected[I] - Actual[I]) /
        Math.Max(1.0, Abs(Expected[I])));
  TestKit.Check(Away <= Tol, Format('%s: %.3g away', [Name, Away]));
end;

function Join(const Parts: array of TDoubleArray): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Parts) do
    Result := Concat(Result, Parts[I]);
end;

function Reals(const Values: TIntArray): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Values));
  for I := 0 to High(Values) do
    Result[I] := Values[I];
end;

function One(Value: Double): TDoubleArray;
begin
  Result := TDoubleArray.Create(Value);
end;

{ The rows of a golden that holds a matrix }
function Matrix(const Name: string; Rows: Integer): TStatsMatrix;
var
  All: TDoubleArray;
  I, N: Integer;
begin
  All := Golden(Name);
  N := Length(All) div Rows;
  Result := nil;
  SetLength(Result, Rows);
  for I := 0 to Rows - 1 do
    Result[I] := Copy(All, I * N, N);
end;

{ ---- Tests ---- }

procedure TestErrors;
var
  Y, F, G, Seen: TDoubleArray;
  What: TForecastError;
  Against: TRelativeError;
  I: Integer;
begin
  Y := Series[0];
  F := Series[4];
  G := Series[5];
  Seen := nil;
  for What in TForecastError do
    Seen := Concat(Seen, One(ForecastErrors.ErrorOf(What, Y, F)));
  Compare('errors', Seen);
  Seen := nil;
  for Against in TRelativeError do
    Seen := Concat(Seen, One(ForecastErrors.ErrorAgainst(Against, Y, F, G)));
  Compare('relative', Seen);
  Compare('scaled', TDoubleArray.Create(ForecastErrors.ScaledError(Y, F,
    Series[1], 7), ForecastErrors.ScaledError(Y, F, Series[1], 7, True)));
  Compare('tracking', ForecastErrors.TrackingSignals(Y, F, 12));
  Seen := Copy(F);
  G := Copy(F);
  for I := 0 to High(F) do
  begin
    Seen[I] := F[I] - 1.5;
    G[I] := F[I] + 1.5;
  end;
  Compare('limits', TDoubleArray.Create(ForecastErrors.Coverage(Y, Seen, G),
    ForecastErrors.AverageLength(Seen, G), ForecastErrors.IntervalScore(Y,
    Seen, G, 0.1)));

  { zeros }
  Y := TDoubleArray.Create(0, 2);
  F := TDoubleArray.Create(1, 2);
  TestKit.Check(ForecastErrors.ErrorOf(feMape, Y, F) = MathX.Inf,
    'MAPE of a zero');
  TestKit.Check(Math.IsNan(ForecastErrors.ErrorOf(feMape, Y, Y)),
    'MAPE 0 / 0');
  TestKit.CheckNear(100.0, ForecastErrors.ErrorOf(feSmape, Y, F),
    'sMAPE of a zero', 1e-12);
  TestKit.CheckNear(0.0, ForecastErrors.ErrorOf(feGmae, Y, F),
    'geometric mean with a zero', 0.0);
end;

function LastWeek(const Y: TDoubleArray; Horizon: Integer): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Horizon);
  for I := 0 to Horizon - 1 do
    Result[I] := Y[Length(Y) - 7 + I mod 7];
end;

procedure TestValidate;
var
  Folds: TFolds;
  Seen: TDoubleArray;
  I: Integer;
begin
  Compare('kaboudan', TDoubleArray.Create(ForecastValidate.KaboudanMetric(
    Series[0], @LastWeek, 5), ForecastValidate.KaboudanMetric(Series[0],
    @LastWeek, 5, 5, 0.5, 1, True)));
  Folds := ForecastValidate.HoldoutFolds(140, 100, 10);
  TestKit.CheckInt(4, Length(Folds), 'holdout folds');
  Compare('backtest', One(ForecastValidate.BacktestError(Series[0],
    @LastWeek, Folds)));
  Compare('variation', One(ForecastValidate.CoefficientOfVariation(
    Series[0])));

  Folds := ForecastValidate.HoldoutFolds(30, 10, 5, 3, True, 2);
  TestKit.CheckInt(5, Length(Folds), 'rolling folds');
  TestKit.CheckInt(12, Folds[4].Train[0], 'rolling: first row');
  TestKit.CheckInt(10, Length(Folds[4].Train), 'rolling: rows');
  TestKit.CheckInt(24, Folds[4].Test[0], 'rolling: test');

  Seen := nil;
  Folds := ForecastValidate.BlockedFolds(30, 4, 2);
  for I := 0 to High(Folds) do
    Seen := Concat(Seen, TDoubleArray.Create(Folds[I].Test[0],
      Folds[I].Test[High(Folds[I].Test)]));
  Compare('blocked', Seen);
  TestKit.CheckInt(30 - 8 - 4, Length(Folds[1].Train), 'gap on both sides');

  Folds := ForecastValidate.RandomHoldoutFolds(60, 20, 8, 6, 1);
  TestKit.CheckInt(6, Length(Folds), 'random folds');
  for I := 0 to High(Folds) do
  begin
    TestKit.CheckInt(Folds[I].Test[0] - 1,
      Folds[I].Train[High(Folds[I].Train)], 'random fold: no hole');
    if I > 0 then
      TestKit.Check(Folds[I].Test[0] > Folds[I - 1].Test[0],
        'random folds in order');
  end;
end;

procedure TestTransforms;
var
  Y, Z, Back: TDoubleArray;
  Trend: TTrendResult;
  Detrend: TDetrend;
  Deseason: TDeseason;
  Auto: TAutoStationary;
  Work: TTransform;
  Kind, I: Integer;
begin
  for I := 0 to 2 do
  begin
    Trend := ForecastTransform.CheckTrend(Series[I]);
    Compare('checks ' + IntToStr(I), TDoubleArray.Create(
      Ord(ForecastTransform.HasUnitRoot(Series[I])), Trend.Slope,
      Trend.PValue, Ord(Trend.Deterministic),
      Ord(ForecastTransform.HasUnevenSpread(Series[I]))));
  end;
  Trend := ForecastTransform.CheckTrend(Series[0], 0.05, True, 7);
  TestKit.Check(Trend.HasTrend and Trend.Increasing, 'seasonal trend');

  Y := Series[0];
  Kind := 1;
  while Kind <= 3 do
  begin
    Detrend := TDetrend.Create(Kind);
    try
      Z := Detrend.FitTransform(Y);
      Back := nil;
      SetLength(Back, 10);
      Compare('detrend ' + IntToStr(Kind), Concat(Z, Detrend.Inverse(Back,
        140)), 1e-8);
      if Kind = 1 then
      begin
        Deseason := TDeseason.Create(7);
        try
          Deseason.Fit(Z);
          Compare('deseason', Deseason.Profile);
        finally
          Deseason.Free;
        end;
        Deseason := TDeseason.Create(7, 2);
        try
          Deseason.Fit(Z);
          Compare('deseason waves', Deseason.Profile);
        finally
          Deseason.Free;
        end;
      end;
    finally
      Detrend.Free;
    end;
    Inc(Kind, 2);
  end;

  { there and back again: all at once, and the last values as a forecast }
  for Kind := 0 to 8 do
  begin
    case Kind of
      0: Work := TDifference.Create;
      1: Work := TDifference.Create(7);
      2: Work := TDetrend.Create(2);
      3: Work := TDeseason.Create(7);
      4: Work := TDeseason.Create(8, 4);
      5: Work := TLogTransform.Create;
      6: Work := TBoxCoxTransform.Create(7);
      7: Work := TBoxCoxTransform.Create(0.4, False);
    else
      Work := TAutoStationary.Create(7);
    end;
    try
      Z := Work.FitTransform(Y);
      Back := Work.Inverse(Z, 0);
      for I := 0 to High(Y) do
        if Abs(Back[I] - Y[I]) > 1e-9 then
          TestKit.CheckNear(Y[I], Back[I], Work.ClassName + ': back', 1e-9);
      Work.Fit(Copy(Y, 0, 120));
      Z := Work.Transform(Copy(Y, 120, 20), 120);
      Back := Work.Inverse(Z, 120);
      TestKit.CheckInt(20, Length(Back), Work.ClassName + ': length');
      for I := 0 to High(Back) do
        TestKit.CheckNear(Y[120 + I], Back[I], Work.ClassName + ': ahead',
          1e-9);
    finally
      Work.Free;
    end;
  end;

  Work := TBoxCoxTransform.Create(7, lmLikelihood);
  try
    Work.Fit(Y);
    Compare('likelihood', One((Work as TBoxCoxTransform).Lambda), 1e-6);
  finally
    Work.Free;
  end;

  Auto := TAutoStationary.Create;
  try
    Auto.Fit(Series[0]);
    TestKit.Check(Auto.Detrend <> nil, 'auto: trend');
    TestKit.Check(Auto.Deseason <> nil, 'auto: season');
    TestKit.Check(Auto.BoxCox = nil, 'auto: even spread');
    Z := Auto.FitTransform(Series[2]);
    TestKit.Check(Auto.BoxCox <> nil, 'auto: uneven spread');
    TestKit.CheckNear(Series[2][99], Auto.Inverse(Z, 0)[99],
      'auto: lifted', 1e-8);
  finally
    Auto.Free;
  end;
end;

function Marked(const Marks: TMarks): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Marks) do
    if Marks[I] then
      Result := Concat(Result, One(I));
end;

procedure TestClean;
var
  Y, Rest, Gap, Season, V: TDoubleArray;
  Marks: TMarks;
  R: TNumpyRandom;
  I: Integer;
begin
  Y := Series[3];
  Compare('deviation', Marked(ForecastClean.DeviationOutliers(Y, 2)));
  Compare('quartile', Marked(ForecastClean.QuartileOutliers(Y, 0.5)));
  Compare('esd', Marked(ForecastClean.EsdOutliers(Y, 10)));
  Season := StatsTime.Stl(Y, 7, 7, True).Seasonal[0];
  Rest := Copy(Y);
  for I := 0 to High(Rest) do
    Rest[I] := Rest[I] - Season[I];
  Compare('esd robust', Marked(ForecastClean.EsdOutliers(Rest, 10, 0.05,
    True)));
  Marks := ForecastClean.SeasonalEsdOutliers(Y, 7, 10);
  Compare('seasonal esd', Marked(Marks));
  for I in TIntArray.Create(20, 61, 62, 110) do
    TestKit.Check(Marks[I], 'planted outlier ' + IntToStr(I));
  Rest := ForecastClean.WithoutMarked(Y, Marks);
  TestKit.Check(Math.IsNan(Rest[20]) and (Rest[19] = Y[19]),
    'marked values are gone');
  Marks := ForecastClean.ForestOutliers(Y, 0.03);
  TestKit.Check(Marks[20] and Marks[61], 'isolated values');
  TestKit.Check(ForecastClean.CountMarks(Marks) <= 5, 'share of outliers');

  Gap := Copy(Y);
  for I := 40 to 51 do
    Gap[I] := MathX.NaN;
  Gap[3] := MathX.NaN;
  Gap[90] := MathX.NaN;
  Compare('fill before', ForecastClean.FillFromPeriodBefore(Gap, 7));
  Compare('fill profile', ForecastClean.FillFromProfile(Gap, 7));
  Compare('fill linear', ForecastClean.SeasonalInterpolate(Gap, 7));
  Compare('fill spline', ForecastClean.SeasonalInterpolate(Gap, 7,
    glCubicSpline));
  Gap := Copy(Y);
  Gap[0] := MathX.NaN;
  Gap[139] := MathX.NaN;
  Rest := ForecastClean.SeasonalInterpolate(Gap, 7, glCubicSpline);
  TestKit.Check(not Math.IsNan(Rest[0]) and not Math.IsNan(Rest[139]),
    'gaps at the ends');

  NumpyRandom.Seed(R, 3);
  Rest := ForecastClean.RedNoise(R, 20000, 2.0, 0.7);
  TestKit.CheckNear(2.0, Sqrt(StatsTime.BoxCox(One(1.0 +
    Sqr(ForecastErrors.ErrorOf(feRmse, Rest, ForecastClean.SineWave(20000,
    0, 0)))), 1)[0]), 'spread of red noise', 0.06);
  TestKit.CheckNear(0.7, StatsTime.Acf(Rest, 2).Values[1], 'its memory',
    0.02);
  Rest := ForecastClean.AutoRegressive(R, 20000, [1.5, -0.75]);
  V := StatsTime.Pacf(Rest, 3).Values;
  TestKit.CheckNear(-0.75, V[2], 'autoregression', 0.02);
  TestKit.CheckNear(0.0, V[3], 'its order', 0.03);
  Rest := ForecastClean.PseudoPeriodic(R, 50, 2, 0.1, 0, 0);
  TestKit.CheckNear(ForecastClean.SineWave(50, 2, 0.1)[7], Rest[7],
    'a steady wave', 1e-12);
end;

{ pd.date_range('2023-12-30 22:15', periods=30, freq='11h') }
function TablesTimeRange: TTable;
begin
  Result := TablesTime.TableDateRange('at', '2023-12-30 22:15', 30, '11h');
end;

procedure TestFeatures;
const
  cKeys: array[0..0] of string = ('id');
var
  T, D: TTable;
  Ids: TTableStringData;
  Names: TStringArray;
  I: Integer;

  function Values(const Source: TTable): TDoubleArray;
  var
    Name: string;
  begin
    Result := nil;
    for Name in Names do
      Result := Concat(Result, TDoubleArray(Tables.TableColumnValues(
        Source, Name)));
  end;

begin
  T := Tables.TableCreate;
  Ids := nil;
  SetLength(Ids, 140);
  for I := 0 to 139 do
    Ids[I] := Chr(Ord('a') + I div 70);
  Tables.TableAddStringColumn(T, 'id', Ids);
  Tables.TableAddColumn(T, 'y', TTableColumnData(Series[0]));
  Names := TablesFeatures.AddLags(T, 'y', [1, 7], cKeys);
  TestKit.CheckStr('y_lag_7', Names[1], 'name of a lag');
  Compare('lags', Values(T));
  Names := TablesFeatures.AddRolling(T, 'y', [5], [gaMean, gaStd], cKeys);
  TestKit.CheckStr('y_rolling_5_std', Names[1], 'name of a window');
  Compare('rolling', Values(T));
  Names := TablesFeatures.AddSeasonalRolling(T, 'y', [7], [3], [gaMean,
    gaStd], cKeys);
  TestKit.CheckStr('y_7_seasonal_rolling_3_mean', Names[0],
    'name of a seasonal window');
  Compare('seasonal', Values(T));
  Names := Concat(TablesFeatures.AddEwma(T, 'y', [10], cKeys),
    TablesFeatures.AddEwmaAlpha(T, 'y', [0.2], cKeys));
  TestKit.CheckStr('y_ewma_alpha_0.2', Names[1], 'name of an EWMA');
  Compare('ewma', Values(T));
  TestKit.CheckInt(10, Tables.TableColumnCount(T), 'no helper stays');

  D := TablesTimeRange;
  Names := TablesFeatures.AddCalendar(D, 'at', 'h');
  TestKit.CheckInt(15, Length(Names), 'parts of a date');
  Names := TStringArray.Create('at_month', 'at_week', 'at_day',
    'at_dayofweek', 'at_dayofyear', 'at_is_weekend', 'at_hour');
  Tables.TableConvert(D, 'at_is_weekend', tckFloat);
  Names := Concat(Names, TablesFeatures.AddElapsed(D, 'at'));
  Ids := TTableStringData(TablesFeatures.AddFourier(D, 'at_hour', 24, 2));
  TestKit.CheckStr('at_hour_sin_2', Ids[1], 'name of a wave');
  Names := Concat(Names, TStringArray.Create(Ids[1], Ids[3]));
  Compare('calendar', Values(D));
  D := TablesTimeRange;
  TestKit.CheckInt(1, Length(TablesFeatures.AddCalendar(D, 'at', 'YS')),
    'yearly');
  D := TablesTimeRange;
  TestKit.CheckInt(15, Length(TablesFeatures.AddCalendar(D, 'at', '30min'))
    - 1, 'half-hourly');
end;

procedure TestCombine;
var
  Pool: TForecastPool;
  Sets: TForecastSet;
  C, Best: TCombination;
  Weights: TDoubleArray;
  I: Integer;
  Cooling: TCooling;
begin
  Sets := nil;
  SetLength(Sets, Length(FtPool));
  for I := 0 to High(FtPool) do
    Sets[I] := ToFloats(FtPool[I]);
  Compare('median', ForecastCombine.CombineMedian(Sets));
  Pool := TForecastPool.Create(Series[0], ['a', 'b', 'c', 'd', 'e'], Sets);
  try
    C := Pool.Greedy;
    Compare('greedy', Concat(Reals(C.Members), One(C.Score)));
    Best := Pool.Best;
    TestKit.CheckStr('d', Pool.NamesOf(Best.Members), 'best single one');
    C := Pool.HillClimb(20, 4);
    TestKit.Check(C.Score <= Best.Score, 'hill climbing');
    TestKit.CheckNear(Pool.ErrorOfMean(C.Members), C.Score,
      'its score', 1e-12);
    C := Pool.HillClimb(20, 4, srRandom);
    TestKit.Check(Length(C.Members) >= 1, 'from a random start');
    for Cooling in TCooling do
    begin
      C := Pool.Anneal(30, 4, 0.5, 0.0001, Cooling);
      TestKit.Check(C.Score <= Best.Score, 'annealing');
      TestKit.CheckNear(Pool.ErrorOfMean(C.Members), C.Score,
        'its score', 1e-12);
    end;
    { the mean absolute error is not smooth }
    Weights := Pool.OptimalWeights;
    TestKit.CheckNear(1.0, Math.Sum(Weights), 'sum of the weights', 1e-12);
    TestKit.Check(ForecastErrors.ErrorOf(feMae, Series[0],
      ForecastCombine.CombineWeighted(Sets, Weights)) <
      Golden('weights mae')[0] * 1.01, 'weights for the absolute error');
  finally
    Pool.Free;
  end;
  Pool := TForecastPool.Create(Series[0], ['a', 'b', 'c', 'd', 'e'], Sets,
    feMse);
  try
    Weights := Pool.OptimalWeights;
    Compare('weights', Concat(Weights, One(ForecastErrors.ErrorOf(feMse,
      Series[0], ForecastCombine.CombineWeighted(Sets, Weights)))), 1e-3);
  finally
    Pool.Free;
  end;
end;

procedure TestSteps;
const
  cNames: array[TStepStrategy] of string = ('recursive', 'direct', 'dirrec',
    'blocks', 'rectify');
  cCounts: array[TStepStrategy] of Integer = (1, 6, 6, 3, 7);
var
  S: TStepStrategy;
  F: TStepForecaster;
begin
  for S in TStepStrategy do
  begin
    F := TStepForecaster.Create(TLinearRegression.Create, S, 9, 6, 3);
    try
      F.Fit(Series[0]);
      TestKit.CheckInt(cCounts[S], F.ModelCount, cNames[S] + ': models');
      Compare(cNames[S], F.Predict, 1e-7);
      TestKit.CheckNear(F.Predict[5], F.Predict(Series[0])[5],
        cNames[S] + ': from a history', 1e-9);
    finally
      F.Free;
    end;
    F := TStepForecaster.Create(TRandomForest.Create(5), S, 9, 6, 3);
    try
      F.Fit(Series[0]);
      TestKit.CheckInt(6, Length(F.Predict), cNames[S] + ' with trees');
    finally
      F.Free;
    end;
  end;
end;

procedure TestConformal;
const
  cNames: array[TConformalScore] of string = ('residual', 'quantile',
    'uncertainty');
var
  Kind: TConformalScore;
  Low, High_, Spread, A, B, S, Seen: TDoubleArray;
  Limits: TLimits;
  Online: TOnlineConformal;
  Lower, Upper: Double;
  I, Round: Integer;
begin
  Low := Copy(Series[4]);
  High_ := Copy(Series[4]);
  Spread := Copy(Series[4]);
  for I := 0 to High(Low) do
  begin
    Low[I] := Low[I] - 1 - 0.01 * I;
    High_[I] := High_[I] + 0.5 + 0.01 * I;
    Spread[I] := 1 + 0.01 * I;
  end;
  for Kind in TConformalScore do
  begin
    A := Series[4];
    B := Spread;
    if Kind = csQuantile then
    begin
      A := Low;
      B := High_;
    end;
    S := ForecastConformal.ConformalScores(Kind, Copy(Series[0], 0, 90),
      Copy(A, 0, 90), Copy(B, 0, 90));
    Compare('scores ' + cNames[Kind], S);
    Compare('width ' + cNames[Kind], TDoubleArray.Create(
      ForecastConformal.ConformalQuantile(S, 0.05),
      ForecastConformal.ConformalQuantile(S, 0.1),
      ForecastConformal.ConformalQuantile(S, 0.2)));
    Limits := ForecastConformal.ConformalLimits(Kind, Copy(A, 90, 50),
      ForecastConformal.ConformalQuantile(S, 0.1), Copy(B, 90, 50));
    TestKit.Check(ForecastErrors.Coverage(Copy(Series[0], 90, 50),
      Limits.Lower, Limits.Upper) >= 0.8, 'coverage ' + cNames[Kind]);
  end;
  TestKit.Check(ForecastConformal.ConformalQuantile(TDoubleArray.Create(1, 2,
    3), 0.1) = MathX.Inf, 'too few scores');

  S := ForecastConformal.ConformalScores(csResidual, Series[0], Series[4]);
  Compare('weighted', TDoubleArray.Create(
    ForecastConformal.WeightedQuantile(Copy(S, 50, 40),
    ForecastConformal.DecayWeights(40, 0.8), 0.1),
    ForecastConformal.WeightedQuantile(Copy(S, 50, 40),
    ForecastConformal.DecayWeights(40, 0.8), 0.3)));
  for Round := 0 to 1 do
  begin
    Online := TOnlineConformal.Create(csResidual, Copy(S, 0, 90));
    try
      Online.Gamma := 0.05;
      Online.Momentum := 0.95 * Round;
      Seen := nil;
      for I := 90 to 139 do
      begin
        Online.Predict(Series[4][I], 0, Lower, Upper);
        Seen := Concat(Seen, TDoubleArray.Create(0.5 * (Upper - Lower),
          Online.Alpha));
        Online.Update(Series[0][I]);
      end;
      if Round = 0 then
        Compare('aci', Seen)
      else
        Compare('aci momentum', Seen);
      Online.Window := 40;
      Online.Decay := 0.8;
      Online.Predict(10, 0, Lower, Upper);
      TestKit.CheckNear(ForecastConformal.WeightedQuantile(Copy(S, 100, 40),
        ForecastConformal.DecayWeights(40, 0.8), Online.Alpha),
        Upper - 10, 'window and weights', 1e-9);
    finally
      Online.Free;
    end;
  end;
  TestKit.CheckNear(2.0, ForecastConformal.DeviationFromLimit(10 +
    2 * StatsModels.NormPpf(0.95), 10, 90), 'deviation from a limit', 1e-12);
end;

procedure TestHierarchy;
const
  cNames: array[TReconcileMethod] of string = ('bottom_up',
    'average_proportions', 'proportion_averages', 'forecast_proportions',
    'ols', 'wls_struct', 'wls_var', 'mint_shrink');
var
  H: THierarchy;
  Past, Fitted, Base, Good: TSeriesSet;
  Method: TReconcileMethod;
begin
  H := ForecastHierarchy.MakeHierarchy([TStringArray.Create('N', 'N', 'S',
    'S', 'S'), TStringArray.Create('a', 'b', 'c', 'd', 'e')]);
  TestKit.CheckInt(8, Length(H.Names), 'series of the hierarchy');
  TestKit.CheckStr('S', H.Names[2], 'a group');
  Past := ForecastHierarchy.SumUp(H, Matrix('hier past', 5));
  TestKit.CheckNear(0.0, ForecastHierarchy.Incoherence(H, Past),
    'sums add up', 0.0);
  Fitted := Matrix('hier fitted', 8);
  Base := Matrix('hier base', 8);
  TestKit.Check(ForecastHierarchy.Incoherence(H, Base) > 1,
    'forecasts do not');
  for Method in TReconcileMethod do
  begin
    Good := ForecastHierarchy.Reconcile(H, Base, Method, Past, Fitted);
    Compare('hier ' + cNames[Method], Join(Good), 1e-7);
    TestKit.CheckNear(0.0, ForecastHierarchy.Incoherence(H, Good),
      cNames[Method] + ' adds up', 1e-9);
  end;
  { groups that cross }
  H := ForecastHierarchy.MakeHierarchy([TStringArray.Create('N', 'N', 'S',
    'S'), TStringArray.Create('x', 'y', 'x', 'y'), TStringArray.Create('a',
    'b', 'c', 'd')]);
  TestKit.CheckInt(9, Length(H.Names), 'crossed groups');
  Base := ForecastHierarchy.SumUp(H, [One(1), One(2), One(3), One(4)]);
  Base[0][0] := 12;
  Good := ForecastHierarchy.Reconcile(H, Base, rmOls);
  TestKit.CheckNear(0.0, ForecastHierarchy.Incoherence(H, Good),
    'crossed groups add up', 1e-9);
end;

{ ---- What must not work ---- }

type
  TBad = procedure;

procedure Expect(Bad: TBad; Kind: ExceptClass; const What: string);
begin
  try
    Bad();
    TestKit.Check(False, What + ': no exception');
  except
    on E: Exception do
      TestKit.Check(E is Kind, What + ': ' + E.ClassName + ' ' + E.Message);
  end;
end;

procedure BadLengths;
begin
  ForecastErrors.ErrorOf(feMae, One(1), TDoubleArray.Create(1, 2));
end;

procedure BadHoldout;
begin
  ForecastValidate.HoldoutFolds(10, 8, 3);
end;

procedure BadFold;
begin
  ForecastValidate.Backtest(Series[0], @LastWeek, MachineLearning.KFold(140,
    5));
end;

procedure BadUnfitted;
var
  T: TDetrend;
begin
  T := TDetrend.Create;
  try
    T.Transform(Series[0]);
  finally
    T.Free;
  end;
end;

procedure BadDifference;
var
  T: TDifference;
begin
  T := TDifference.Create(7);
  try
    T.Fit(Series[0]);
    T.Inverse(One(1), 200);
  finally
    T.Free;
  end;
end;

procedure BadLog;
var
  T: TLogTransform;
begin
  T := TLogTransform.Create(False);
  try
    T.Fit(TDoubleArray.Create(1, 0));
  finally
    T.Free;
  end;
end;

procedure BadGap;
begin
  ForecastClean.FillFromProfile(TDoubleArray.Create(MathX.NaN, MathX.NaN), 1);
end;

procedure BadAlpha;
begin
  ForecastConformal.ConformalQuantile(Series[0], 1.5);
end;

procedure BadBlocks;
begin
  TStepForecaster.Create(TLinearRegression.Create, ssBlocks, 5, 7, 3).Free;
end;

procedure BadWeights;
begin
  ForecastCombine.CombineWeighted(TForecastSet.Create(Series[0]),
    TDoubleArray.Create(1, 2));
end;

procedure BadLag;
var
  T: TTable;
begin
  T := Tables.TableCreate;
  Tables.TableAddColumn(T, 'y', TTableColumnData(Series[0]));
  TablesFeatures.AddLags(T, 'y', [0], []);
end;

procedure TestSeriesFeatures;
var
  All: array of TDoubleArray;
  X: SeriesFeatures.TFeatureTable;
  Parts: SeriesFeatures.TPartition;
  R: TNumpyRandom;
  What: TSeriesFeature;
  Seen: array[0..10] of Integer;
  I, J: Integer;
begin
  All := nil;
  SetLength(All, Length(Series) + 2);
  for I := 0 to High(Series) do
    All[I] := Series[I];
  SetLength(All[6], 25);
  for I := 0 to 24 do
    All[6][I] := Round(Series[0][I] / 8) - 4;
  All[7] := TDoubleArray.Create(1, 2, -3, 0.5, 9);
  X := SeriesFeatures.FeatureTable(All, 100);
  for I := 0 to High(X) do
    Compare('traits ' + IntToStr(I), X[I]);
  TestKit.CheckInt(Length(FtFeatures), Length(X[0]), 'traits: number');
  for What in TSeriesFeature do
    TestKit.CheckStr(FtFeatures[Ord(What)], SeriesFeatures.FeatureName(What),
      'traits: name');

  { constant, and without a single value above 0 }
  X := SeriesFeatures.FeatureTable([TDoubleArray.Create(4, 4, 4, 4),
    TDoubleArray.Create(0, 0, 0)]);
  TestKit.CheckNear(0, X[0][Ord(sfSkewness)], 'constant: skewness');
  TestKit.CheckNear(0, X[0][Ord(sfEntropy)], 'constant: entropy');
  TestKit.CheckNear(1, X[0][Ord(sfAutocorrelation)], 'constant: lag');
  TestKit.CheckNear(4, X[0][Ord(sfPercentile80)], 'constant: percentile');
  TestKit.CheckNear(1.5, X[0][Ord(sfCentroid)], 'constant: centroid');
  TestKit.CheckNear(0, X[1][Ord(sfCentroid)], 'zeros: centroid');

  NumpyRandom.Seed(R, 4);
  Parts := SeriesFeatures.RandomPartition(R, 11, 3);
  TestKit.CheckInt(3, Length(Parts), 'random partition');
  TestKit.CheckInt(4, Length(Parts[0]), 'random partition: first');
  TestKit.CheckInt(3, Length(Parts[2]), 'random partition: last');
  for I := 0 to High(Seen) do
    Seen[I] := 0;
  for I := 0 to High(Parts) do
    for J := 0 to High(Parts[I]) do
      Inc(Seen[Parts[I][J]]);
  for I := 0 to High(Seen) do
    TestKit.CheckInt(1, Seen[I], 'random partition: each once');
  Parts := SeriesFeatures.PartitionBy([2, 0, 2, 2]);
  TestKit.CheckInt(3, Length(Parts), 'partition by label');
  TestKit.CheckInt(1, Parts[0][0], 'partition by label: 0');
  TestKit.CheckInt(0, Length(Parts[1]), 'partition by label: 1');
  TestKit.CheckInt(3, Parts[2][2], 'partition by label: 2');
end;

procedure BadSeries;
begin
  SeriesFeatures.FeaturesOf(TDoubleArray.Create(1, MathX.NaN, 2));
end;

procedure BadParts;
var
  R: TNumpyRandom;
begin
  NumpyRandom.Seed(R, 1);
  SeriesFeatures.RandomPartition(R, 2, 3);
end;

procedure BadNames;
begin
  ForecastHierarchy.MakeHierarchy([TStringArray.Create('a', 'a')]);
end;

procedure TestBad;
begin
  Expect(@BadLengths, EErrorMeasureError, 'lengths');
  Expect(@BadHoldout, EValidateError, 'holdout');
  Expect(@BadFold, EValidateError, 'fold');
  Expect(@BadUnfitted, ETransformError, 'unfitted');
  Expect(@BadDifference, ETransformError, 'difference');
  Expect(@BadLog, ETransformError, 'logarithm');
  Expect(@BadGap, ECleanError, 'only gaps');
  Expect(@BadAlpha, EConformalError, 'alpha');
  Expect(@BadBlocks, EStepsError, 'blocks');
  Expect(@BadWeights, ECombineError, 'weights');
  Expect(@BadLag, EFeatureError, 'lag');
  Expect(@BadSeries, ESeriesFeatureError, 'missing value');
  Expect(@BadParts, ESeriesFeatureError, 'too many groups');
  Expect(@BadNames, EHierarchyError, 'names');
end;

var
  I: Integer;
begin
  SetLength(Series, Length(FtSeries));
  for I := 0 to High(FtSeries) do
    Series[I] := ToFloats(FtSeries[I]);
  TestErrors;
  TestValidate;
  TestTransforms;
  TestClean;
  TestFeatures;
  TestCombine;
  TestSteps;
  TestConformal;
  TestHierarchy;
  TestSeriesFeatures;
  TestBad;
  if TestKit.TestFinish > 0 then
    Halt(1);
end.
