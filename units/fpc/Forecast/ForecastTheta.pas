unit ForecastTheta;

{ ForecastTheta - forecasts with the Theta method.

  The method splits a series into two: a straight line, which carries the
  long run, and a series whose bends are Theta times as strong, which
  carries the short run and is forecast by exponential smoothing. It won the
  M3 competition and is one of the baselines of "Modern Time Series
  Forecasting with Python" (chapter 4):

    Model := ForecastTheta.ThetaFit(Sales, 12);
    F := ForecastTheta.ThetaForecast(Model, 24);

  Like AutoTheta of statsforecast, ThetaFit tries four models and keeps the
  one with the smallest squared error:

    thStandard          the line is fitted once, Theta is 2 (STM)
    thOptimized         Theta is fitted too (OTM)
    thDynamic           the line follows the series, Theta is 2 (DSTM)
    thDynamicOptimized  both (DOTM)

  A series with a season is first divided by it, or the season is taken off
  where the series is not above 0.

  Translated from: statsforecast 2.1.1 (python/statsforecast/theta.py,
  src/theta.cpp), Apache-2.0, see LICENSE-statsforecast.txt.

  Differences from statsforecast:
    - The limits follow from the equations of the model. statsforecast draws
      200 random paths, in which the line moves for all four models, with a
      recursion that differs from the one of the fitted model; and with a
      season it applies the season to the spread of the errors twice.
    - Only the errors one step ahead are computed, which makes the fit
      faster but leaves out the measure amse.

  Not here: distributions other than the normal one, fixed Alpha or first
  level.

  Goldens: src/forecastmore_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  PyTypes, Forecast;

type
  TDoubleArray = Forecast.TDoubleArray;

  TThetaKind = (thStandard, thOptimized, thDynamic, thDynamicOptimized,
    thAuto);

  { What the model knows after a number of values }
  TThetaState = record
    Level: Double;
    Mean: Double;              { of the series so far }
    Start, Slope: Double;      { the line }
  end;

  TThetaModel = record
    Kind: TThetaKind;
    Alpha, Theta: Double;
    FirstLevel: Double;
    { The sum of the squared errors without the first three, divided by the
      mean size of the series: only good for comparing models }
    Criterion: Double;
    Period: Integer;
    { The last season; empty if the series has none }
    Seasonal: TDoubleArray;
    Multiplicative: Boolean;
    Count: Integer;
    State: TThetaState;
    { of the errors after the season is taken off }
    Sigma: Double;
    Fitted, Resid: TDoubleArray;
  end;

const
  { Such as DOTM }
  cThetaNames: array[TThetaKind] of string = ('STM', 'OTM', 'DSTM', 'DOTM',
    'Auto');

{ AutoTheta(season_length=Period, model=).fit(Y). Theta 0: found by the
  fit, or 2 for the kinds that say so. Multiplicative: the season is a
  factor if the series allows it. }
function ThetaFit(const Y: TDoubleArray; Period: Integer = 1;
  Kind: TThetaKind = thAuto; Theta: Double = 0.0;
  Multiplicative: Boolean = True): TThetaModel;
function ThetaForecast(const Model: TThetaModel; Horizon: Integer;
  Level: Double = cDefaultLevel): TForecast;

implementation

uses
  Math, MathX, StatsModels, StatsTime, ForecastOptim;

type
  TThetaSearch = class
  private
    FY: TDoubleArray;
    FDynamic: Boolean;
    FFindTheta: Boolean;
    FTheta: Double;
    FSize: Double;             { the mean absolute value }
    { The straight line through all values }
    FStart, FSlope: Double;
    function Objective(const X: TDoubleArray): Double;
  public
    constructor Create(const Y: TDoubleArray; Dynamic, FindTheta: Boolean;
      Theta: Double);
    { The criterion, and the fitted values if Fitted is not nil }
    function Run(FirstLevel, Alpha, Theta: Double; out State: TThetaState;
      Fitted: PDouble): Double;
  end;

{ The forecast of value I (from 0) }
function NextValue(const S: TThetaState; I: Integer; Power, Alpha,
  Theta: Double): Double; inline;
begin
  Result := S.Level + (1.0 - 1.0 / Theta) * (S.Start * Power +
    S.Slope * (1.0 - Power * (1.0 - Alpha)) / Alpha);
end;

{ Value I has come }
procedure Learn(var S: TThetaState; I: Integer; Value, Alpha: Double;
  Dynamic: Boolean); inline;
var
  Before: Double;
begin
  Before := S.Mean;
  S.Level := Alpha * Value + (1.0 - Alpha) * S.Level;
  S.Mean := (I * Before + Value) / (I + 1.0);
  if Dynamic then
  begin
    S.Slope := ((I - 1.0) * S.Slope + 6.0 * (Value - Before) / (I + 1.0)) /
      (I + 2.0);
    S.Start := S.Mean - S.Slope * (I + 2.0) / 2.0;
  end;
end;

constructor TThetaSearch.Create(const Y: TDoubleArray; Dynamic,
  FindTheta: Boolean; Theta: Double);
var
  Mean, Weighted, N: Double;
  I: Integer;
begin
  inherited Create;
  FY := Y;
  FDynamic := Dynamic;
  FFindTheta := FindTheta;
  FTheta := Theta;
  N := Length(Y);
  Mean := StatsModels.StatsMean(Y);
  Weighted := 0.0;
  FSize := 0.0;
  for I := 0 to High(Y) do
  begin
    Weighted := Weighted + Y[I] * (I + 1);
    FSize := FSize + Abs(Y[I]);
  end;
  FSize := Math.Max(1e-10, FSize / N);
  Weighted := Weighted / N;
  FSlope := 6.0 * (2.0 * Weighted - (N + 1.0) * Mean) / (N * N - 1.0);
  FStart := Mean - (N + 1.0) * FSlope / 2.0;
end;

function TThetaSearch.Run(FirstLevel, Alpha, Theta: Double;
  out State: TThetaState; Fitted: PDouble): Double;
var
  Forecast, Power: Double;
  I: Integer;
begin
  State.Mean := FY[0];
  if FDynamic then
  begin
    State.Start := FY[0];
    State.Slope := 0.0;
    Forecast := FY[0];
  end
  else
  begin
    State.Start := FStart;
    State.Slope := FSlope;
    Forecast := FirstLevel + (1.0 - 1.0 / Theta) * (FStart + FSlope);
  end;
  State.Level := Alpha * FY[0] + (1.0 - Alpha) * FirstLevel;
  if Fitted <> nil then
    Fitted[0] := Forecast;
  Result := 0.0;
  Power := 1.0;
  for I := 1 to High(FY) do
  begin
    Power := Power * (1.0 - Alpha);
    if Power < 1e-300 then
      Power := 0.0;
    Forecast := NextValue(State, I, Power, Alpha, Theta);
    if Fitted <> nil then
      Fitted[I] := Forecast;
    if I >= 3 then
      Result := Result + Sqr(FY[I] - Forecast);
    Learn(State, I, FY[I], Alpha, FDynamic);
  end;
  Result := Result / FSize;
end;

function TThetaSearch.Objective(const X: TDoubleArray): Double;
var
  State: TThetaState;
  Theta: Double;
begin
  Theta := FTheta;
  if FFindTheta then
    Theta := X[2];
  Result := Run(X[0], X[1], Theta, State, nil);
end;

function FitKind(const Y: TDoubleArray; Kind: TThetaKind; Theta: Double):
  TThetaModel;
var
  Search: TThetaSearch;
  X, Lower, Upper: TDoubleArray;
  Best: TMinimum;
  Free: Boolean;
begin
  Free := (Kind in [thOptimized, thDynamicOptimized]) and (Theta = 0.0);
  if Kind in [thStandard, thDynamic] then
    Theta := 2.0;
  X := TDoubleArray.Create(Y[0] / 2.0, 0.5);
  Lower := TDoubleArray.Create(-1e10, 0.1);
  Upper := TDoubleArray.Create(1e10, 0.99);
  if Free then
  begin
    X := TDoubleArray.Create(X[0], X[1], 2.0);
    Lower := TDoubleArray.Create(Lower[0], Lower[1], 1.0);
    Upper := TDoubleArray.Create(Upper[0], Upper[1], 1e10);
  end;
  Result := Default(TThetaModel);
  Result.Kind := Kind;
  Search := TThetaSearch.Create(Y, Kind in [thDynamic, thDynamicOptimized],
    Free, Theta);
  try
    if Forecast.IsConstantSeries(Y) then
    begin
      if Free then
        Theta := 2.0;
      Result.FirstLevel := Y[0] / Theta;
      Result.Alpha := 0.5;
    end
    else
    begin
      Best := ForecastOptim.NelderMead(@Search.Objective, X, Lower, Upper);
      Result.FirstLevel := Best.X[0];
      Result.Alpha := Best.X[1];
      if Free then
        Theta := Best.X[2];
    end;
    Result.Theta := Theta;
    SetLength(Result.Fitted, Length(Y));
    Result.Criterion := Search.Run(Result.FirstLevel, Result.Alpha, Theta,
      Result.State, @Result.Fitted[0]);
  finally
    Search.Free;
  end;
end;

{ Is the value of a season ago closer to today's than chance explains? }
function HasSeason(const Y: TDoubleArray; Period: Integer): Boolean;
var
  R: TDoubleArray;
  Sum: Double;
  I: Integer;
begin
  Result := False;
  if (Period < 4) or (Length(Y) < 2 * Period) or
    Forecast.IsConstantSeries(Y) then
    Exit;
  R := StatsTime.Acf(Y, Period).Values;
  Sum := 0.0;
  for I := 1 to Period - 1 do
    Sum := Sum + Sqr(R[I]);
  Result := Abs(R[Period]) / Sqrt((1.0 + 2.0 * Sum) / Length(Y)) >
    StatsModels.NormPpf(0.95);
end;

{ The errors without the first three have this deviation }
function SigmaOf(const Y, Fitted: TDoubleArray): Double;
var
  Errors: TDoubleArray;
  Mean: Double;
  I, First: Integer;
begin
  First := 3;
  if Length(Y) < 5 then
    First := 0;
  Errors := nil;
  SetLength(Errors, Length(Y) - First);
  for I := 0 to High(Errors) do
    Errors[I] := Y[I + First] - Fitted[I + First];
  Mean := StatsModels.StatsMean(Errors);
  Result := 0.0;
  for I := 0 to High(Errors) do
    Result := Result + Sqr(Errors[I] - Mean);
  Result := Sqrt(Result / High(Errors));
end;

function ThetaFit(const Y: TDoubleArray; Period: Integer; Kind: TThetaKind;
  Theta: Double; Multiplicative: Boolean): TThetaModel;  { entry point }
var
  Rest, Season: TDoubleArray;
  Trial: TThetaModel;
  K: TThetaKind;
  I: Integer;
  Seasonal: Boolean;
begin
  Forecast.CheckSeries(Y, 4, 'ThetaFit');
  if Period < 1 then
    raise EForecastError.Create('the period must be at least 1');
  if (Theta <> 0.0) and not (Theta >= 1.0) then
    raise EForecastError.Create('Theta must be at least 1, or 0');
  Rest := Copy(Y);
  Season := nil;
  Seasonal := HasSeason(Y, Period);
  if Seasonal then
  begin
    Multiplicative := Multiplicative and (Math.MinValue(Y) > 0.0);
    if Multiplicative then
    begin
      Season := StatsTime.SeasonalDecompose(Y, Period,
        dmMultiplicative).Seasonal[0];
      Multiplicative := Math.MinValue(Season) >= 0.01;
    end;
    if not Multiplicative then
      Season := StatsTime.SeasonalDecompose(Y, Period).Seasonal[0];
    for I := 0 to High(Y) do
      if Multiplicative then
        Rest[I] := Y[I] / Season[I]
      else
        Rest[I] := Y[I] - Season[I];
  end;
  if Kind = thAuto then
  begin
    Result := FitKind(Rest, thStandard, Theta);
    for K := thOptimized to thDynamicOptimized do
    begin
      Trial := FitKind(Rest, K, Theta);
      if Trial.Criterion < Result.Criterion then
        Result := Trial;
    end;
  end
  else
    Result := FitKind(Rest, Kind, Theta);
  Result.Period := Period;
  Result.Count := Length(Y);
  Result.Multiplicative := Seasonal and Multiplicative;
  Result.Sigma := SigmaOf(Rest, Result.Fitted);
  SetLength(Result.Resid, Length(Y));
  if Seasonal then
    Result.Seasonal := Copy(Season, Length(Y) - Period, Period);
  for I := 0 to High(Y) do
  begin
    if Seasonal then
      if Multiplicative then
        Result.Fitted[I] := Result.Fitted[I] * Season[I]
      else
        Result.Fitted[I] := Result.Fitted[I] + Season[I];
    Result.Resid[I] := Y[I] - Result.Fitted[I];
  end;
end;

{ The forecasts from a state, each taken for the value itself }
function Continued(State: TThetaState; First, Horizon: Integer;
  const Model: TThetaModel): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Horizon);
  for I := 0 to Horizon - 1 do
  begin
    Result[I] := NextValue(State, First + I,
      Math.Power(1.0 - Model.Alpha, First + I), Model.Alpha, Model.Theta);
    Learn(State, First + I, Result[I], Model.Alpha, Model.Kind in
      [thDynamic, thDynamicOptimized]);
  end;
end;

function ThetaForecast(const Model: TThetaModel; Horizon: Integer;
  Level: Double): TForecast;  { entry point }
var
  Mean, StdErr, Echo: TDoubleArray;
  Shock: TThetaState;
  I, K: Integer;
  S: Double;
begin
  Forecast.CheckHorizon(Horizon);
  if Model.Count = 0 then
    raise EForecastError.Create('the model is not fitted yet');
  Mean := Continued(Model.State, Model.Count, Horizon, Model);
  StdErr := nil;
  SetLength(StdErr, Horizon);
  for I := 0 to Horizon - 1 do
    StdErr[I] := 1.0;
  { The equations are linear: an error of 1 at step I changes the later
    forecasts by its echo }
  for I := 0 to Horizon - 2 do
  begin
    Shock := Default(TThetaState);
    Learn(Shock, Model.Count + I, 1.0, Model.Alpha, Model.Kind in
      [thDynamic, thDynamicOptimized]);
    Echo := Continued(Shock, Model.Count + I + 1, Horizon - I - 1, Model);
    for K := 0 to High(Echo) do
      StdErr[I + 1 + K] := StdErr[I + 1 + K] + Sqr(Echo[K]);
  end;
  for I := 0 to Horizon - 1 do
  begin
    StdErr[I] := Model.Sigma * Sqrt(StdErr[I]);
    if Model.Seasonal <> nil then
    begin
      S := Model.Seasonal[I mod Model.Period];
      if Model.Multiplicative then
      begin
        Mean[I] := Mean[I] * S;
        StdErr[I] := StdErr[I] * S;
      end
      else
        Mean[I] := Mean[I] + S;
    end;
  end;
  Result := Forecast.MakeForecast(Mean, StdErr, Level);
end;

end.
