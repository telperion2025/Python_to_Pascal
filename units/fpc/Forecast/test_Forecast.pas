program test_Forecast;

{ Console test runner for Forecast, ForecastEts, ForecastArima,
  ForecastTheta, ForecastTbats, ForecastIntermittent, ForecastSeasons and
  TablesForecast.
  The first part runs the cases of forecast_goldens.inc, recorded from
  statsforecast and statsmodels by src/forecast_goldens.py, and of
  forecastmore_goldens.inc from src/forecastmore_goldens.py. The second part
  checks errors, limits, the optimizers and the columns of TablesForecast.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, PyTypes, TestKit, MathX, Json, Tables, TablesText,
  TablesTime, StatsModels, StatsTime, Forecast, ForecastOptim, ForecastEts,
  ForecastArima, ForecastTheta, ForecastTbats, ForecastIntermittent,
  ForecastSeasons, TablesForecast;

{$I forecast_goldens.inc}
{$I forecastmore_goldens.inc}

type
  TLists = array of TDoubleArray;

var
  Fixtures: TLists;

{ ---- Goldens ---- }

function ToFloats(const V: TJsonValue): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(V.Items));
  for I := 0 to High(Result) do
    Result[I] := V.Items[I].NumberValue;
end;

{ The largest difference, relative to the value or to a hundredth of the
  largest value for those that are small beside it }
function Distance(const Expected, Actual: TDoubleArray): Double;
var
  Largest, Size: Double;
  I: Integer;
begin
  if Length(Expected) <> Length(Actual) then
    Exit(MathX.Inf);
  Largest := 0.0;
  for I := 0 to High(Expected) do
    Largest := Math.Max(Largest, Abs(Expected[I]));
  Result := 0.0;
  for I := 0 to High(Expected) do
  begin
    if Math.IsNan(Actual[I]) or Math.IsInfinite(Actual[I]) then
      Exit(MathX.Inf);
    Size := Math.Max(Abs(Expected[I]), 1e-2 * Largest);
    if Size = 0.0 then
      Size := 1.0;
    Result := Math.Max(Result, Abs(Expected[I] - Actual[I]) / Size);
  end;
end;

procedure RunCase(const Spec, Expected, Tolerances: string);
var
  J, E, Allowed: TJsonValue;
  Next: Integer;
  Op: string;

  function Num(I: Integer): Double;
  begin
    Result := J.Items[I].NumberValue;
  end;

  function Whole(I: Integer): Integer;
  begin
    Result := Round(J.Items[I].NumberValue);
  end;

  function Fix(I: Integer): TDoubleArray;
  begin
    Result := Fixtures[Whole(I)];
  end;

  procedure Compare(const Values: TDoubleArray; Tol: Double);
  var
    Away: Double;
  begin
    { null: a tiny change of the series changes the result in Python }
    if Allowed.Items[Next].Kind = jkNull then
    begin
      Inc(Next);
      Exit;
    end;
    Away := Distance(ToFloats(E.Items[Next]), Values);
    Tol := Math.Max(Tol, Allowed.Items[Next].NumberValue);
    TestKit.Check(Away <= Tol, Format('%s: list %d is %.3g away',
      [Spec, Next, Away]));
    Inc(Next);
  end;

  procedure Compare(const Values: array of Double; Tol: Double);
  var
    A: TDoubleArray = nil;
    I: Integer;
  begin
    SetLength(A, Length(Values));
    for I := 0 to High(Values) do
      A[I] := Values[I];
    Compare(A, Tol);
  end;

  { Regressors: the fixtures of argument I, from value First on }
  function Regressors(I, First, Count: Integer): TStatsMatrix;
  var
    K: Integer;
  begin
    Result := nil;
    SetLength(Result, Length(J.Items[I].Items));
    for K := 0 to High(Result) do
      Result[K] := Copy(Fixtures[Round(
        J.Items[I].Items[K].NumberValue)], First, Count);
  end;

  procedure CompareForecast(const F: TForecast; Tol, SdTol: Double);
  begin
    Compare(F.Mean, Tol);
    Compare(F.StdErr, SdTol);
  end;

  procedure RunSes;
  var
    M: TSesModel;
  begin
    if Op = 'ses' then
      M := ForecastEts.SesFit(Fix(1), Num(2))
    else
      M := ForecastEts.SesFit(Fix(1));
    Compare(ForecastEts.SesForecast(M, 1).Mean, 1e-6);
    Compare(Copy(M.Fitted, 1, Length(M.Fitted)), 1e-6);
  end;

  procedure RunEts;
  var
    M: TEtsModel;
    Params: TDoubleArray = nil;
    P: Double;
  begin
    case Op of
      'holt': M := ForecastEts.Holt(Fix(1), J.Items[2].StringValue);
      'hw': M := ForecastEts.HoltWinters(Fix(1), Whole(2),
        J.Items[3].StringValue);
    else
      M := ForecastEts.EtsFit(Fix(1), Whole(2), J.Items[3].StringValue,
        TEtsDamping(Whole(4)));
    end;
    if Allowed.Items[0].Kind <> jkNull then
      TestKit.CheckStr(E.Items[0].Items[0].StringValue, M.Method, Spec);
    Next := 1;
    for P in [M.Alpha, M.Beta, M.Gamma, M.Phi] do
      if not Math.IsNan(P) then
      begin
        SetLength(Params, Length(Params) + 1);
        Params[High(Params)] := P;
      end;
    Compare(Params, 1e-6);
    Compare([M.LogLik, M.Aic, M.Aicc, M.Bic], 1e-8);
    Compare([M.Sigma2], 1e-6);
    CompareForecast(ForecastEts.EtsForecast(M,
      Whole(High(J.Items))), 1e-6, 1e-6);
    Compare(Copy(M.Fitted, 0, 15), 1e-6);
  end;

  procedure CompareArima(const M: TArimaModel; const F: TForecast);
  begin
    Compare([M.Order.P, M.Order.D, M.Order.Q, M.Order.SP, M.Order.SD,
      M.Order.SQ], 0);
    Compare(M.Coefs, 1e-3);
    Compare([M.LogLik, M.Aic, M.Aicc, M.Bic], 1e-6);
    Compare([M.Sigma2], 1e-4);
    CompareForecast(F, 1e-4, 1e-4);
    Compare(Copy(M.Resid, Length(M.Resid) - 5, 5), 1e-3);
  end;

  { The fast fit ends at the same likelihood or a better one. Where the
    likelihood is the same, so is the forecast. }
  procedure CompareFast(const Slow, Fast: TArimaModel;
    const F, G: TForecast);
  var
    I: Integer;
  begin
    if Math.IsNan(Slow.LogLik) then
      Exit;
    TestKit.Check(Fast.LogLik >= Slow.LogLik - 0.01,
      Format('%s: fast only %.6f, not %.6f', [Spec, Fast.LogLik,
      Slow.LogLik]));
    if Abs(Fast.LogLik - Slow.LogLik) > 0.01 then
      Exit;
    for I := 0 to High(F.Mean) do
    begin
      TestKit.CheckNear(0.0, (G.Mean[I] - F.Mean[I]) / F.StdErr[I],
        Spec + ' fast', 0.02);
      TestKit.CheckNear(1.0, G.StdErr[I] / F.StdErr[I], Spec + ' fast',
        0.02);
    end;
  end;

  procedure RunArima;
  var
    Fast: TArimaModel;
    F: TForecast;
    O: array[0..6] of Integer;
    M: TArimaModel;
    I, N: Integer;
  begin
    for I := 0 to 6 do
      O[I] := Round(J.Items[2].Items[I].NumberValue);
    N := Length(Fix(1));
    M := ForecastArima.ArimaFit(Fix(1), ForecastArima.ArimaOrder(O[0], O[1],
      O[2], O[3], O[4], O[5], O[6]), Whole(3) = 1, Whole(3) = 1,
      Regressors(4, 0, N));
    { where Python does not end reliably either }
    if Op = 'arima.likelihood' then
    begin
      TestKit.Check(M.LogLik >= E.Items[0].Items[0].NumberValue - Num(5),
        Format('%s: only %.4f', [Spec, M.LogLik]));
      Exit;
    end;
    F := ForecastArima.ArimaForecast(M, Whole(5), 95,
      Regressors(4, N, Whole(5)));
    CompareArima(M, F);
    Fast := ForecastArima.ArimaFitFast(Fix(1), M.Order, Whole(3) = 1,
      Whole(3) = 1, Regressors(4, 0, N));
    CompareFast(M, Fast, F, ForecastArima.ArimaForecast(Fast, Whole(5), 95,
      Regressors(4, N, Whole(5))));
  end;

  procedure RunAuto;
  var
    Options: TAutoArimaOptions;
    M, Fast: TArimaModel;
    F: TForecast;
    I, N, Value: Integer;
    Given: TJsonValue;
  begin
    Options := ForecastArima.AutoArimaOptions(Whole(2));
    Given := J.Items[5];
    for I := 0 to High(Given.Keys) do
    begin
      Value := 0;
      case Given.Values[I].Kind of
        jkBool: Value := Ord(Given.Values[I].BoolValue);
        jkNumber: Value := Round(Given.Values[I].NumberValue);
      end;
      case Given.Keys[I] of
        'approximation': Options.Approximation := Value = 1;
        'stepwise': Options.Stepwise := Value = 1;
        'allowmean': Options.AllowMean := Value = 1;
        'allowdrift': Options.AllowDrift := Value = 1;
        'd': Options.D := Value;
        'D': Options.SD := Value;
        'max_d': Options.MaxD := Value;
        'max_p': Options.MaxP := Value;
        'max_q': Options.MaxQ := Value;
        'max_P': Options.MaxSP := Value;
        'max_Q': Options.MaxSQ := Value;
        'max_order': Options.MaxOrder := Value;
        'start_p': Options.StartP := Value;
        'start_q': Options.StartQ := Value;
        'start_P': Options.StartSP := Value;
        'start_Q': Options.StartSQ := Value;
        'ic':
          if Given.Values[I].StringValue = 'bic' then
            Options.Criterion := acBic
          else
            Options.Criterion := acAic;
      else
        raise Exception.Create('unknown option ' + Given.Keys[I]);
      end;
    end;
    N := Length(Fix(1));
    M := ForecastArima.AutoArima(Fix(1), Options, Regressors(4, 0, N));
    F := ForecastArima.ArimaForecast(M, Whole(3), 95,
      Regressors(4, N, Whole(3)));
    CompareArima(M, F);
    Options.Fast := True;
    Fast := ForecastArima.AutoArima(Fix(1), Options, Regressors(4, 0, N));
    TestKit.CheckStr(ForecastArima.ArimaName(M),
      ForecastArima.ArimaName(Fast), Spec + ' fast');
    if ForecastArima.ArimaName(M) = ForecastArima.ArimaName(Fast) then
      CompareFast(M, Fast, F, ForecastArima.ArimaForecast(Fast, Whole(3), 95,
        Regressors(4, N, Whole(3))));
  end;

var
  F: TForecast;
begin
  J := Json.JsonParse(Spec);
  E := Json.JsonParse(Expected);
  Allowed := Json.JsonParse(Tolerances);
  Next := 0;
  Op := J.Items[0].StringValue;
  case Op of
    'naive', 'snaive':
      begin
        if Op = 'naive' then
          F := Forecast.Naive(Fix(1), Whole(3), 80)
        else
          F := Forecast.SeasonalNaive(Fix(1), Whole(2), Whole(3), 80);
        Compare(F.Mean, 1e-6);
        Compare(F.Lower, 1e-6);
        Compare(F.Upper, 1e-6);
      end;
    'average':
      Compare(Forecast.MovingAverage(Fix(1), Whole(2), Whole(3)).Mean,
        1e-11);
    'ses', 'ses.best': RunSes;
    'ets', 'holt', 'hw': RunEts;
    'arima', 'arima.likelihood': RunArima;
    'auto': RunAuto;
    'ndiffs': Compare([ForecastArima.DifferencesNeeded(Fix(1))], 0);
    'nsdiffs': Compare([ForecastArima.SeasonalDifferencesNeeded(Fix(1),
      Whole(2))], 0);
  else
    raise Exception.Create('unknown operation ' + Op);
  end;
end;

procedure RunGoldens;
var
  I: Integer;
begin
  SetLength(Fixtures, Length(ForecastFixtures));
  for I := 0 to High(Fixtures) do
    Fixtures[I] := ToFloats(Json.JsonParse(ForecastFixtures[I]));
  for I := 0 to High(ForecastCases) do
    try
      RunCase(ForecastCases[I], ForecastExpected[I], ForecastTolerances[I]);
    except
      on E: Exception do
        TestKit.Check(False, ForecastCases[I] + ' raises ' + E.ClassName +
          ': ' + E.Message);
    end;
end;

{ ---- Errors ---- }

type
  TAction = procedure;

const
  cSeries: array[0..11] of Double = (5, 7, 6, 9, 8, 11, 10, 12, 13, 12, 15,
    14);

procedure Raises(Action: TAction; const What: string);
var
  Raised: Boolean;
begin
  Raised := False;
  try
    Action();
  except
    on EForecastError do
      Raised := True;
  end;
  TestKit.Check(Raised, What + ' raises EForecastError');
end;

procedure NoSeries;
begin
  Forecast.Naive(nil, 2);
end;

procedure MissingValue;
begin
  ForecastEts.EtsFit([1, 2, MathX.NaN, 3, 4, 5, 6, 7], 1);
end;

procedure InfiniteValue;
begin
  ForecastArima.AutoArima([1, 2, MathX.Inf, 3, 4, 5, 6, 7],
    ForecastArima.AutoArimaOptions);
end;

procedure NoSteps;
begin
  Forecast.Naive(cSeries, 0);
end;

procedure WideLevel;
begin
  Forecast.Naive(cSeries, 1, 100);
end;

procedure LongSeason;
begin
  Forecast.SeasonalNaive(cSeries, 13, 2);
end;

procedure LongWindow;
begin
  Forecast.MovingAverage(cSeries, 13, 2);
end;

procedure WrongModel;
begin
  ForecastEts.EtsFit(cSeries, 4, 'AXA');
end;

procedure NegativeWithMultiplicative;
begin
  ForecastEts.EtsFit([-1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12], 1, 'MNN');
end;

procedure SeasonWithoutPeriod;
begin
  ForecastEts.EtsFit(cSeries, 1, 'ANA');
end;

procedure WrongAlpha;
begin
  ForecastEts.SesFit(cSeries, 1.5);
end;

procedure NegativeOrder;
begin
  ForecastArima.ArimaFit(cSeries, ForecastArima.ArimaOrder(-1, 0, 0));
end;

procedure SeasonalOrderAlone;
begin
  ForecastArima.ArimaFit(cSeries, ForecastArima.ArimaOrder(0, 0, 0, 1));
end;

procedure TooManyDifferences;
begin
  ForecastArima.ArimaFit(cSeries, ForecastArima.ArimaOrder(0, 0, 0, 0, 1, 0,
    12));
end;

procedure ShortRegressor;
begin
  ForecastArima.ArimaFit(cSeries, ForecastArima.ArimaOrder(0, 0, 0), True,
    False, [[1, 2, 3]]);
end;

procedure SameRegressors;
begin
  ForecastArima.ArimaFit(cSeries, ForecastArima.ArimaOrder(0, 0, 0), True,
    False, [[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12],
    [2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24]]);
end;

procedure ForecastWithoutRegressor;
begin
  ForecastArima.ArimaForecast(ForecastArima.ArimaFit(cSeries,
    ForecastArima.ArimaOrder(0, 0, 0), True, False,
    [[1, 5, 3, 4, 2, 6, 7, 1, 9, 10, 11, 12]]), 2);
end;

procedure NegativeMaximum;
var
  Options: TAutoArimaOptions;
begin
  Options := ForecastArima.AutoArimaOptions;
  Options.MaxP := -1;
  ForecastArima.AutoArima(cSeries, Options);
end;

procedure RunErrors;
begin
  Raises(@NoSeries, 'an empty series');
  Raises(@MissingValue, 'a missing value');
  Raises(@InfiniteValue, 'an infinite value');
  Raises(@NoSteps, 'a horizon of 0');
  Raises(@WideLevel, 'a level of 100');
  Raises(@LongSeason, 'a season longer than the series');
  Raises(@LongWindow, 'a window longer than the series');
  Raises(@WrongModel, 'an unknown ETS model');
  Raises(@NegativeWithMultiplicative, 'MNN with a negative value');
  Raises(@SeasonWithoutPeriod, 'ANA without a period');
  Raises(@WrongAlpha, 'an alpha above 1');
  Raises(@NegativeOrder, 'a negative order');
  Raises(@SeasonalOrderAlone, 'a seasonal order without a period');
  Raises(@TooManyDifferences, 'a difference as long as the series');
  Raises(@ShortRegressor, 'a short regressor');
  Raises(@SameRegressors, 'dependent regressors');
  Raises(@ForecastWithoutRegressor, 'a forecast without its regressor');
  Raises(@NegativeMaximum, 'a negative limit');
end;

{ ---- What Python has no equal for ---- }

type
  TValley = class
    function Banana(const X: TDoubleArray): Double;
    function Bowl(const X: TDoubleArray): Double;
  end;

function TValley.Banana(const X: TDoubleArray): Double;
begin
  Result := 100.0 * Sqr(X[1] - Sqr(X[0])) + Sqr(1.0 - X[0]);
end;

function TValley.Bowl(const X: TDoubleArray): Double;
begin
  Result := Sqr(X[0] - 3.0) + Sqr(X[1] + 1.0);
end;

procedure RunOptimizers;
var
  Valley: TValley;
  M: TMinimum;
begin
  Valley := TValley.Create;
  try
    M := ForecastOptim.Bfgs(@Valley.Banana, [-1.2, 1.0]);
    TestKit.CheckNear(1.0, M.X[0], 'Bfgs in the banana valley', 1e-4);
    TestKit.CheckNear(1.0, M.X[1], 'Bfgs in the banana valley', 1e-4);
    M := ForecastOptim.Bfgs(@Valley.Banana, [-1.2, 1.0], 1e-8, 0, True);
    TestKit.CheckNear(1.0, M.X[0], 'Bfgs with central differences', 1e-7);
    TestKit.CheckNear(1.0, M.X[1], 'Bfgs with central differences', 1e-7);
    M := ForecastOptim.Bfgs(@Valley.Banana, [-1.2, 1.0], 1e-5, 3);
    TestKit.CheckInt(1, M.Status, 'Bfgs stops at the limit');
    M := ForecastOptim.NelderMead(@Valley.Bowl, [0, 0], [-5, -5], [5, 5],
      1e-10);
    TestKit.CheckNear(3.0, M.X[0], 'NelderMead', 1e-3);
    TestKit.CheckNear(-1.0, M.X[1], 'NelderMead', 1e-3);
    M := ForecastOptim.NelderMead(@Valley.Bowl, [0, 0], [-5, 0], [2, 5],
      1e-10);
    TestKit.CheckNear(2.0, M.X[0], 'NelderMead at a limit', 1e-6);
    TestKit.CheckNear(0.0, M.X[1], 'NelderMead at a limit', 1e-6);
  finally
    Valley.Free;
  end;
end;

function Scaled(const Y: array of Double; Factor: Double): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Y));
  for I := 0 to High(Y) do
    Result[I] := Y[I] * Factor;
end;

procedure NaiveHuge;
begin
  Forecast.Naive(Scaled(cSeries, 1e200), 1);
end;

procedure EtsHuge;
begin
  ForecastEts.EtsFit(Scaled(cSeries, 1e200), 1);
end;

procedure ArimaTiny;
begin
  ForecastArima.AutoArima(Scaled(cSeries, 1e-300),
    ForecastArima.AutoArimaOptions);
end;

procedure ArimaHugeRegressor;
var
  X: TStatsMatrix = nil;
begin
  SetLength(X, 1);
  X[0] := Scaled(cSeries, 1e200);
  ForecastArima.AutoArima(cSeries, ForecastArima.AutoArimaOptions, X);
end;

procedure ArimaManyRegressors;
var
  X: TStatsMatrix = nil;
  I: Integer;
begin
  SetLength(X, Length(cSeries));
  for I := 0 to High(X) do
  begin
    SetLength(X[I], Length(cSeries));
    X[I][I] := 1.0;
  end;
  ForecastArima.AutoArima(cSeries, ForecastArima.AutoArimaOptions, X);
end;

{ Series that are too short, too large or otherwise extreme }
procedure RunExtremes;
const
  cShort: array[0..3] of array[0..3] of Double = ((1, 3, 2, 2.5),
    (10.2, 11.1, 9.7, 10.4), (1, -1, 1, -1), (5, 6, 8, 11));
  cFlat: array[0..7] of Double = (7, 7, 7, 7, 7, 7, 7, 7);
var
  M: TArimaModel;
  E: TEtsModel;
  F: TForecast;
  Y: TDoubleArray = nil;
  X: TStatsMatrix = nil;
  Next: TStatsMatrix = nil;
  Options: TAutoArimaOptions;
  Period, I, N: Integer;
begin
  Raises(@NaiveHuge, 'Naive of huge values');
  Raises(@EtsHuge, 'EtsFit of huge values');
  Raises(@ArimaTiny, 'AutoArima of tiny values');
  Raises(@ArimaHugeRegressor, 'AutoArima with a huge regressor');
  Raises(@ArimaManyRegressors, 'AutoArima with too many regressors');
  F := Forecast.Naive([0, 0, 0], 1);
  TestKit.CheckNear(0.0, F.Upper[0], 'Naive of zeros');
  F := Forecast.Naive(Scaled(cSeries, 1e140), 1);
  TestKit.CheckNear(1.0, F.Mean[0] / 1e140 / cSeries[High(cSeries)],
    'Naive of large values', 1e-12);

  { 3 or 4 values: more values than coefficients, so the limits are finite }
  for I := 0 to High(cShort) do
    for N := 3 to 4 do
    begin
      Y := Copy(Scaled(cShort[I], 1.0), 0, N);
      M := ForecastArima.AutoArima(Y, ForecastArima.AutoArimaOptions);
      TestKit.Check(M.NObs > Length(M.Coefs),
        'AutoArima of a short series has few coefficients');
      F := ForecastArima.ArimaForecast(M, 2);
      TestKit.Check(not Math.IsInfinite(F.StdErr[1]) and
        not Math.IsNan(F.StdErr[1]), 'AutoArima of a short series');
    end;
  { an order that is asked for is kept, without knowing the error }
  M := ForecastArima.ArimaFit([1, 3], ForecastArima.ArimaOrder(1, 0, 1));
  TestKit.Check(Math.IsInfinite(M.Aicc), 'AICc of a short series');
  F := ForecastArima.ArimaForecast(M, 1);
  TestKit.Check(Math.IsInfinite(F.StdErr[0]) and
    Math.IsInfinite(F.Upper[0]), 'limits of a short series');

  { a constant series with a regressor }
  SetLength(X, 1, Length(cFlat));
  SetLength(Next, 1, 2);
  for I := 0 to High(cFlat) do
    X[0][I] := I * I;
  for Period := 1 to 2 do
  begin
    if Period = 1 then
      M := ForecastArima.AutoArima(cFlat, ForecastArima.AutoArimaOptions, X)
    else
      M := ForecastArima.ArimaFit(cFlat, ForecastArima.ArimaOrder(1, 0, 0),
        True, False, X);
    TestKit.CheckInt(2, Length(M.Coefs), 'constant with a regressor');
    F := ForecastArima.ArimaForecast(M, 2, 95, Next);
    TestKit.CheckNear(7.0, F.Mean[1], 'constant with a regressor');
  end;

  { the search always reaches a model that fits }
  SetLength(Y, 40);
  for I := 0 to High(Y) do
    Y[I] := 50.0 + 0.1 * I + 8.0 * System.Sin(Pi * I / 2) + (I * I mod 7);
  Options := ForecastArima.AutoArimaOptions(4);
  Options.MaxModels := 1;
  M := ForecastArima.AutoArima(Y, Options);
  TestKit.CheckInt(1, M.Order.SD, 'AutoArima with one model');

  { multiplicative errors after a jump, whose variance grows without end }
  for I := 0 to High(Y) do
    Y[I] := 1.0 + 0.01 * (I mod 3) + Ord(I = 30) * 1e6;
  E := ForecastEts.EtsFit(Y, 1, 'MNN');
  F := ForecastEts.EtsForecast(E, 500);
  TestKit.Check(F.StdErr[0] > 0.0, 'EtsForecast after a jump');
  TestKit.Check(Math.IsInfinite(F.StdErr[499]), 'EtsForecast far ahead');
  TestKit.CheckNear(E.Level, F.Mean[499], 'EtsForecast far ahead');
end;

{ ArimaFitFast where it matters: a season of 60 }
procedure RunLongSeason;
const
  cSeason = 60;
var
  Y: TDoubleArray = nil;
  Orders: array[0..2] of TArimaOrder;
  Slow, Fast: TArimaModel;
  F, G: TForecast;
  Name: string;
  I, K: Integer;
begin
  SetLength(Y, 4 * cSeason);
  for I := 0 to High(Y) do
    Y[I] := 50.0 + 0.1 * I + 8.0 * System.Sin(2.0 * Pi * I / cSeason) +
      (I * I * 7 mod 11) / 4.0;
  Orders[0] := ForecastArima.ArimaOrder(1, 1, 1, 0, 1, 1, cSeason);
  Orders[1] := ForecastArima.ArimaOrder(1, 0, 1, 1, 0, 0, cSeason);
  Orders[2] := ForecastArima.ArimaOrder(0, 0, 0, 0, 1, 0, cSeason);
  for K := 0 to High(Orders) do
  begin
    Slow := ForecastArima.ArimaFit(Y, Orders[K], True, True);
    Fast := ForecastArima.ArimaFitFast(Y, Orders[K], True, True);
    Name := ForecastArima.ArimaName(Slow) + ' fast';
    TestKit.CheckStr(ForecastArima.ArimaName(Slow),
      ForecastArima.ArimaName(Fast), Name);
    TestKit.Check(Fast.LogLik >= Slow.LogLik - 0.01, Name);
    F := ForecastArima.ArimaForecast(Slow, 2 * cSeason);
    G := ForecastArima.ArimaForecast(Fast, 2 * cSeason);
    for I := 0 to High(F.Mean) do
    begin
      TestKit.CheckNear(0.0, (G.Mean[I] - F.Mean[I]) / F.StdErr[I], Name,
        0.02);
      TestKit.CheckNear(1.0, G.StdErr[I] / F.StdErr[I], Name, 0.02);
    end;
  end;
end;

procedure RunEdges;
var
  M: TArimaModel;
  E: TEtsModel;
  F: TForecast;
  Line: TDoubleArray = nil;
  Steps: TDoubleArray = nil;
  Trend: TStatsMatrix = nil;
  Options: TAutoArimaOptions;
  I: Integer;
begin
  { a constant series }
  F := ForecastEts.EtsForecast(ForecastEts.EtsFit([7, 7, 7, 7, 7, 7, 7, 7],
    1), 2);
  TestKit.CheckNear(7.0, F.Mean[1], 'EtsFit of a constant');
  TestKit.CheckNear(7.0, F.Upper[1], 'EtsFit of a constant');
  M := ForecastArima.AutoArima([7, 7, 7, 7, 7, 7, 7, 7],
    ForecastArima.AutoArimaOptions);
  F := ForecastArima.ArimaForecast(M, 2);
  TestKit.CheckNear(7.0, F.Mean[1], 'AutoArima of a constant');
  TestKit.CheckNear(0.0, F.StdErr[1], 'AutoArima of a constant');
  TestKit.CheckStr('ARIMA(0,0,0) with non-zero mean',
    ForecastArima.ArimaName(M), 'AutoArima of a constant');

  { a straight line, and one with a season }
  SetLength(Line, 24);
  SetLength(Steps, 24);
  for I := 0 to 23 do
  begin
    Line[I] := 3.0 + 2.0 * I;
    Steps[I] := I + 5.0 * (I mod 4);
  end;
  M := ForecastArima.AutoArima(Line, ForecastArima.AutoArimaOptions);
  TestKit.CheckStr('ARIMA(0,1,0) with drift', ForecastArima.ArimaName(M),
    'AutoArima of a line');
  F := ForecastArima.ArimaForecast(M, 3);
  TestKit.CheckNear(55.0, F.Mean[2], 'AutoArima of a line', 1e-9);
  M := ForecastArima.AutoArima(Steps, ForecastArima.AutoArimaOptions(4));
  TestKit.CheckStr('ARIMA(0,0,0)(0,1,0)[4] with drift',
    ForecastArima.ArimaName(M), 'AutoArima of steps');
  F := ForecastArima.ArimaForecast(M, 6);
  TestKit.CheckNear(29.0 + 5.0, F.Mean[5], 'AutoArima of steps', 1e-9);

  { a regressor that explains all but a little }
  SetLength(Trend, 1);
  Trend[0] := Line;
  for I := 0 to 23 do
    Steps[I] := 10.0 + 0.5 * Line[I] + 0.01 * (I mod 3);
  M := ForecastArima.ArimaFit(Steps, ForecastArima.ArimaOrder(0, 0, 0),
    True, False, Trend);
  TestKit.CheckStr('Regression with ARIMA(0,0,0) errors',
    ForecastArima.ArimaName(M), 'name with regressors');
  TestKit.CheckNear(0.5, M.Coefs[1], 'coefficient of a regressor', 1e-3);

  { limits }
  F := ForecastArima.ArimaForecast(ForecastArima.ArimaFit(cSeries,
    ForecastArima.ArimaOrder(0, 1, 0)), 1, 0);
  TestKit.CheckInt(0, Length(F.Lower), 'Level 0 leaves out the limits');
  Options := ForecastArima.AutoArimaOptions;
  Options.MaxModels := 1;
  M := ForecastArima.AutoArima(Line, Options);
  E := ForecastEts.EtsFit(Steps, 4, 'ZNA');
  TestKit.CheckInt(4, E.Period, 'EtsFit keeps the period');
  TestKit.CheckInt(1, ForecastArima.DifferencesNeeded(cSeries, 1),
    'DifferencesNeeded stops at the limit');
end;

{ ---- Tables ---- }

function DateText(const T: TTable; Row: Integer): string;
begin
  Result := Tables.TableDateToText(Tables.TableColumnOf(T, 'ds').Ints[Row]);
end;

procedure TableWithoutDates;
begin
  TablesForecast.TableForecast(TablesText.TableFromCsv('ds,y'#10'1,2'#10),
    [], 'ds', 'y', [fmNaive], 'D', 1, 2);
end;

procedure TableWithGap;
var
  T: TTable;
begin
  T := TablesTime.TableDateRange('ds', '2024-01-01', 3, 'D');
  Tables.TableAddColumn(T, 'y', [1, MathX.NaN, 3]);
  TablesForecast.TableForecast(T, [], 'ds', 'y', [fmNaive], 'D', 1, 2);
end;

procedure RunTables;
var
  T, Part, F: TTable;
  Values: TTableColumnData = nil;
  Names: TTableStringData = nil;
  Y: TDoubleArray = nil;
  Series: array[0..1] of TTable;
  E: TForecast;
  S, I: Integer;
begin
  SetLength(Values, 24);
  SetLength(Names, 24);
  for S := 0 to 1 do
  begin
    Part := TablesTime.TableDateRange('ds', '2022-01-01', 24, 'MS');
    for I := 0 to 23 do
    begin
      Names[I] := Chr(Ord('b') - S);
      Values[I] := 100.0 * (S + 1) + I + 10.0 * (I mod 12) +
        ((I * 7) mod 5);
    end;
    Tables.TableAddStringColumn(Part, 'shop', Names);
    Tables.TableAddColumn(Part, 'y', Copy(Values));
    Series[S] := Part;
  end;
  { the order of the rows does not matter }
  T := Tables.TableSortBy(Tables.TableConcat(Series), 'y', False);
  F := TablesForecast.TableForecast(T, ['shop'], 'ds', 'y',
    [fmNaive, fmSeasonalNaive, fmAutoEts, fmAutoArima], 'MS', 12, 3, 80);
  TestKit.CheckInt(6, Tables.TableRowCount(F), 'rows of TableForecast');
  TestKit.CheckStr('shop ds Naive Naive-lo-80 Naive-hi-80 SeasonalNaive ' +
    'SeasonalNaive-lo-80 SeasonalNaive-hi-80 AutoETS AutoETS-lo-80 ' +
    'AutoETS-hi-80 AutoARIMA AutoARIMA-lo-80 AutoARIMA-hi-80',
    string.Join(' ', Tables.TableColumnNames(F)), 'columns');
  TestKit.CheckStr('a a a b b b', string.Join(' ',
    Tables.TableColumnStrings(F, 'shop')), 'keys');
  TestKit.CheckStr('2024-02-01', DateText(F, 4), 'dates');
  { shop a has the values of the last round }
  SetLength(Y, 24);
  for I := 0 to 23 do
    Y[I] := Values[I];
  E := ForecastArima.ArimaForecast(ForecastArima.AutoArima(Y,
    ForecastArima.AutoArimaOptions(12)), 3, 80);
  for I := 0 to 2 do
  begin
    TestKit.CheckNear(Y[23], Tables.TableGet(F, I, 'Naive'), 'Naive');
    TestKit.CheckNear(Y[12 + I], Tables.TableGet(F, I, 'SeasonalNaive'),
      'SeasonalNaive');
    TestKit.CheckNear(E.Mean[I], Tables.TableGet(F, I, 'AutoARIMA'),
      'AutoARIMA');
    TestKit.CheckNear(E.Upper[I], Tables.TableGet(F, I, 'AutoARIMA-hi-80'),
      'AutoARIMA-hi-80');
  end;
  { no keys, no limits, and a last date between those of the frequency }
  F := TablesForecast.TableForecast(Series[0], [], 'ds', 'y',
    [fmSes, fmHolt, fmHoltWinters], 'QS', 4, 2, 0);
  TestKit.CheckStr('ds SESOpt Holt HoltWinters',
    string.Join(' ', Tables.TableColumnNames(F)), 'columns without limits');
  TestKit.CheckStr('2024-01-01 2024-04-01',
    DateText(F, 0) + ' ' + DateText(F, 1), 'dates');
  Raises(@TableWithoutDates, 'a table without dates');
  Raises(@TableWithGap, 'a table with a missing value');
end;

{ ---- Theta, TBATS, demand, seasons ---- }

function More(const Name: string): TDoubleArray;
var
  I: Integer;
begin
  for I := 0 to High(MoreNames) do
    if MoreNames[I] = Name then
      Exit(ToFloats(Json.JsonParse(MoreExpected[I])));
  TestKit.Check(False, 'no golden ' + Name);
  Result := nil;
end;

procedure CompareMore(const Name: string; const Parts: array of TDoubleArray;
  Tol: Double);
var
  All: TDoubleArray = nil;
  I, K, Next: Integer;
  Away: Double;
begin
  Next := 0;
  for I := 0 to High(Parts) do
  begin
    SetLength(All, Next + Length(Parts[I]));
    for K := 0 to High(Parts[I]) do
      All[Next + K] := Parts[I][K];
    Next := Length(All);
  end;
  Away := Distance(More(Name), All);
  TestKit.Check(Away <= Tol, Format('%s: %.3g away', [Name, Away]));
end;

function MoreSeriesAt(I: Integer): TDoubleArray;
begin
  Result := ToFloats(Json.JsonParse(MoreSeries[I]));
end;

procedure RunTheta;
const
  cSeries: array[0..3] of Integer = (0, 1, 2, 4);
  cPeriods: array[0..3] of Integer = (12, 1, 4, 12);
var
  Y: TDoubleArray;
  M: TThetaModel;
  F: TForecast;
  Kind: TThetaKind;
  Name: string;
  I: Integer;
begin
  for I := 0 to 3 do
  begin
    Y := MoreSeriesAt(cSeries[I]);
    for Kind in TThetaKind do
    begin
      M := ForecastTheta.ThetaFit(Y, cPeriods[I], Kind);
      F := ForecastTheta.ThetaForecast(M, 15);
      Name := Format('theta %d %s', [cSeries[I], cThetaNames[Kind]]);
      CompareMore(Name, [TDoubleArray.Create(Ord(M.Kind), M.FirstLevel,
        M.Alpha, M.Theta, M.Criterion), F.Mean], 1e-6);
      if Kind <> thAuto then
        { drawn at random in Python }
        CompareMore(Name + ' sd', [F.StdErr], 1.5e-2);
    end;
  end;
  { a straight line goes on, a constant stays }
  Y := TDoubleArray.Create(5, 5, 5, 5, 5, 5);
  F := ForecastTheta.ThetaForecast(ForecastTheta.ThetaFit(Y), 3);
  TestKit.CheckNear(5.0, F.Mean[2], 'Theta of a constant', 1e-9);
  TestKit.CheckNear(0.0, F.StdErr[2], 'its limits', 1e-9);
end;

procedure RunTbats;
const
  cSeries: array[0..3] of Integer = (0, 3, 4, 4);
  cFirst: array[0..3] of Integer = (12, 7, 12, 4);
  cChoices: array[Boolean] of TChoice = (chNo, chYes);
var
  Y, Periods, Seen, Errors: TDoubleArray;
  Options: TTbatsOptions;
  M: TTbatsModel;
  F: TForecast;
  Name: string;
  Expected: TDoubleArray;
  S, K, Same, All: Integer;
begin
  Same := 0;
  All := 0;
  for S := 0 to 3 do
  begin
    Y := MoreSeriesAt(cSeries[S]);
    case S of
      1: Periods := TDoubleArray.Create(28, 7);
      3: Periods := TDoubleArray.Create(4, 12);
    else
      Periods := TDoubleArray.Create(12);
    end;
    for K := 0 to 11 do
    begin
      Options := ForecastTbats.TbatsOptions;
      Options.BoxCox := cChoices[K >= 6];
      Options.Trend := cChoices[K mod 6 >= 2];
      Options.Damping := cChoices[K mod 6 >= 4];
      Options.ArmaErrors := Odd(K);
      M := ForecastTbats.TbatsFit(Y, Periods, Options);
      Name := Format('tbats %d %d %d%d%d%d', [cSeries[S], cFirst[S],
        Ord(K >= 6), Ord(K mod 6 >= 2), Ord(K mod 6 >= 4), Ord(Odd(K))]);
      Expected := More(Name);
      { The search ends in different places after the tiniest change. The
        model must be as good as that of Python, or nearly }
      TestKit.Check(M.Aic < Expected[0] + 3.0, Format('%s: AIC %.2f, not ' +
        '%.2f', [Name, M.Aic, Expected[0]]));
      Inc(All);
      if (Abs(M.Aic - Expected[0]) > 0.02) or (Length(M.Ar) <>
        Round(Expected[1])) or (Length(M.Ma) <> Round(Expected[2])) then
        Continue;
      Inc(Same);
      TestKit.CheckInt(Round(Expected[3]), M.Waves[0], Name + ': waves');
      F := ForecastTbats.TbatsForecast(M, 8, 0);
      if M.UsesBoxCox then
        F.Mean := StatsTime.BoxCox(F.Mean, M.Lambda);
      Errors := More(Name + ' f');
      Seen := Copy(Errors, 0, 8);
      TestKit.Check(Distance(Seen, F.Mean) < 1e-2, Format(
        '%s: forecast %.3g away', [Name, Distance(Seen, F.Mean)]));
      Seen := Copy(Errors, 8, 8);
      TestKit.Check(Distance(Seen, F.StdErr) < 2e-2, Format(
        '%s: errors %.3g away', [Name, Distance(Seen, F.StdErr)]));
    end;
  end;
  TestKit.Check(4 * Same >= 3 * All, Format('only %d of %d TBATS models ' +
    'are those of Python', [Same, All]));
  M := ForecastTbats.TbatsFit(MoreSeriesAt(0), [12]);
  F := ForecastTbats.TbatsForecast(M, 6, 80);
  CompareMore('tbats auto', [F.Mean, F.Lower, F.Upper], 1e-2);
  TestKit.CheckNear(M.Fitted[20] + M.Resid[20], MoreSeriesAt(0)[20],
    'fitted + error', 1e-9);
end;

procedure RunDemand;
var
  Y: TDoubleArray;
  Method: TIntermittentMethod;
  S: Integer;
  Interval, Variation: Double;
begin
  for S := 5 to 6 do
  begin
    Y := MoreSeriesAt(S);
    for Method in TIntermittentMethod do
      CompareMore(Format('demand %d %s', [S, cIntermittentNames[Method]]),
        [ForecastIntermittent.IntermittentForecast(Y, 1, Method, 0.2,
        0.1).Mean], 1e-6);
  end;
  TestKit.CheckNear(0.0, ForecastIntermittent.IntermittentForecast(
    TDoubleArray.Create(0, 0, 0), 2).Mean[1], 'no demand at all', 0.0);
  TestKit.CheckInt(Ord(dpIntermittent), Ord(
    ForecastIntermittent.DemandPattern(TDoubleArray.Create(0, 4, 0, 0, 5, 0),
    Interval, Variation)), 'pattern of demand');
  TestKit.CheckNear(3.0, Interval, 'interval of demand', 1e-12);
  TestKit.CheckNear(0.5 / 20.25, Variation, 'variation of demand', 1e-12);
end;

procedure RunSeasons;
var
  F: TForecast;
  D: TDecomposition;
  Y: TDoubleArray;
  Trend: TTrendMethod;
  I: Integer;
  Away: Double;
begin
  F := ForecastSeasons.MstlForecast(MoreSeriesAt(0), [12], 30);
  CompareMore('mstl 0', [F.Mean, F.Lower, F.Upper], 1e-3);
  F := ForecastSeasons.MstlForecast(MoreSeriesAt(3), [7, 28], 30);
  CompareMore('mstl 3', [F.Mean, F.Lower, F.Upper], 1e-3);
  F := ForecastSeasons.MstlForecast(MoreSeriesAt(4), [12], 30);
  CompareMore('mstl 4', [F.Mean, F.Lower, F.Upper], 1e-3);
  for Trend in TTrendMethod do
    TestKit.CheckInt(5, Length(ForecastSeasons.MstlForecast(MoreSeriesAt(4),
      [12], 5, Trend).Mean), 'MSTL with other trends');
  CompareMore('fft 0', [ForecastSeasons.FftForecast(MoreSeriesAt(0), 20,
    6).Mean], 1e-8);
  CompareMore('fft 1', [ForecastSeasons.FftForecast(MoreSeriesAt(1), 20,
    3).Mean], 1e-8);
  CompareMore('fft 3', [ForecastSeasons.FftForecast(MoreSeriesAt(3), 20, 1,
    False).Mean], 1e-8);
  { two seasons that are known, on a line }
  Y := nil;
  SetLength(Y, 400);
  for I := 0 to 399 do
    Y[I] := 3.0 + 0.01 * I + 2.0 * Sin(2.0 * Pi * I / 7.0) +
      Cos(2.0 * Pi * I / 40.0);
  D := ForecastSeasons.FourierDecompose(Y, [7, 40], [3, 4], 0.4);
  Away := 0.0;
  for I := 60 to 339 do
    Away := Math.Max(Away, Math.Max(Abs(D.Seasonal[0][I] -
      2.0 * Sin(2.0 * Pi * I / 7.0)), Abs(D.Trend[I] + D.Resid[I] +
      D.Seasonal[1][I] - 3.0 - 0.01 * I - Cos(2.0 * Pi * I / 40.0))));
  TestKit.Check(Away < 0.02, Format('waves split off: %.3g away', [Away]));
end;

procedure MoreErrors;
var
  Y: TDoubleArray;
  Step: Integer;
  Raised: Boolean;
begin
  Y := MoreSeriesAt(0);
  for Step := 0 to 9 do
  begin
    Raised := False;
    try
      case Step of
        0: ForecastTheta.ThetaFit(TDoubleArray.Create(1, 2, 3));
        1: ForecastTheta.ThetaFit(Y, 12, thAuto, 0.5);
        2: ForecastTheta.ThetaForecast(Default(TThetaModel), 3);
        3: ForecastTbats.TbatsFit(Y, []);
        4: ForecastTbats.TbatsFit(Y, [100]);
        5: ForecastTbats.TbatsForecast(Default(TTbatsModel), 3);
        6: ForecastIntermittent.IntermittentForecast(
             TDoubleArray.Create(1, -1), 2);
        7: ForecastSeasons.MstlForecast(Y, [80], 3);
        8: ForecastSeasons.FftForecast(Y, 3, 0);
        9: ForecastSeasons.FourierDecompose(Y, [12], [7]);
      end;
    except
      on E: EForecastError do
        Raised := True;
    end;
    TestKit.Check(Raised, Format('error %d of the further models', [Step]));
  end;
end;

begin
  RunGoldens;
  RunTheta;
  RunTbats;
  RunDemand;
  RunSeasons;
  MoreErrors;
  RunErrors;
  RunOptimizers;
  RunEdges;
  RunExtremes;
  RunLongSeason;
  RunTables;
  if TestKit.TestFinish > 0 then
    Halt(1);
end.
