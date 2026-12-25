unit Forecast;

{ Forecast - what all forecasting models share, and the simplest of them.

  The units follow the models that the book "Modern Time Series Forecasting
  with Python" (chapter 4) takes from statsforecast: Naive and SeasonalNaive
  are here, simple exponential smoothing, Holt, Holt-Winters and AutoETS in
  ForecastEts, ARIMA and AutoARIMA in ForecastArima. TablesForecast applies
  them to every series of a table.

  A series is an array with one value per step of time and no missing
  values; TablesTime can fill gaps first. A forecast has the mean and, for
  each step, the limits between which the value lies with a probability of
  Level percent. As in statsforecast they assume normal errors.

  Values above 1e150, and series with nothing above 1e-150 but zeros, raise
  EForecastError. The searches of EtsFit and AutoArima have fixed steps and
  tolerances, as in Python, so that the unit of the series can change which
  model they choose. Series with values far below 1 should be scaled up
  first; below about 1e-10 the limits of AutoETS are wrong.

  Naive, SeasonalNaive and MovingAverage are written after the documented
  behaviour of statsforecast 2.1.1 and of the book.

  Goldens: src/forecast_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EForecastError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;

  TForecast = record
    Mean, StdErr: TDoubleArray;
    Lower, Upper: TDoubleArray;  { the limits for Level }
    Level: Double;               { in percent }
  end;

const
  cDefaultLevel = 95.0;

{ The last value for all steps }
function Naive(const Y: TDoubleArray; Horizon: Integer;
  Level: Double = cDefaultLevel): TForecast;
{ The last Period values over and over }
function SeasonalNaive(const Y: TDoubleArray; Period, Horizon: Integer;
  Level: Double = cDefaultLevel): TForecast;
{ The mean of the last Window values, where each forecast counts as a value
  of the series for the next one. It has no limits. }
function MovingAverage(const Y: TDoubleArray; Window, Horizon: Integer):
  TForecast;

{ ---- Helpers for the units that build on this one ---- }
{ Mean and StdErr with the limits; Level 0 leaves the limits out }
function MakeForecast(const Mean, StdErr: TDoubleArray; Level: Double):
  TForecast;
{ Raises unless Y has MinCount finite values or more, of a size whose
  squares are numbers }
procedure CheckSeries(const Y: TDoubleArray; MinCount: Integer;
  const What: string);
procedure CheckHorizon(Horizon: Integer);
function IsConstantSeries(const Y: TDoubleArray): Boolean;

implementation

uses
  Math, StatsModels;

procedure CheckSeries(const Y: TDoubleArray; MinCount: Integer;
  const What: string);
const
  cLargest = 1e150;
  cSmallest = 1e-150;
var
  I: Integer;
  Largest: Double;
begin
  { Every model needs some values to learn from; What names it in the message
    }
  if Length(Y) < MinCount then
    raise EForecastError.CreateFmt('%s needs at least %d values, not %d',
      [What, MinCount, Length(Y)]);
  Largest := 0.0;
  for I := 0 to High(Y) do
  begin
    if Math.IsNan(Y[I]) or Math.IsInfinite(Y[I]) then
      raise EForecastError.CreateFmt('%s: value %d is missing or infinite',
        [What, I]);
    { The size of the series, for the two checks below. Squares of the values
      must stay within the range of Double. }
    Largest := Math.Max(Largest, System.Abs(Y[I]));
  end;
  if Largest > cLargest then
    raise EForecastError.CreateFmt('%s: the values are too large', [What]);
  if (Largest > 0.0) and (Largest < cSmallest) then
    raise EForecastError.CreateFmt('%s: the values are too small', [What]);
end;

procedure CheckHorizon(Horizon: Integer);
begin
  if Horizon < 1 then
    raise EForecastError.Create('the horizon must be at least 1');
end;

function IsConstantSeries(const Y: TDoubleArray): Boolean;
var
  I: Integer;
begin
  { Compared with the first value; one difference is enough }
  for I := 1 to High(Y) do
    if Y[I] <> Y[0] then
      Exit(False);
  Result := True;
end;

function MakeForecast(const Mean, StdErr: TDoubleArray; Level: Double):
  TForecast;
var
  I: Integer;
  Q: Double;
begin
  { A level of 100 percent would need infinite limits }
  if Math.IsNan(Level) or (Level < 0.0) or (Level >= 100.0) then
    raise EForecastError.Create('the level must lie between 0 and 100');
  Result.Mean := Mean;
  Result.StdErr := StdErr;
  Result.Lower := nil;
  Result.Upper := nil;
  Result.Level := Level;
  { 0 means that no limits are wanted }
  if Level = 0.0 then
    Exit;
  { How many deviations on each side enclose Level percent of a normal
    distribution, for instance 1.96 for 95 }
  Q := StatsModels.NormPpf(0.5 + Level / 200.0);
  SetLength(Result.Lower, Length(Mean));
  SetLength(Result.Upper, Length(Mean));
  for I := 0 to High(Mean) do
  begin
    Result.Lower[I] := Mean[I] - Q * StdErr[I];
    Result.Upper[I] := Mean[I] + Q * StdErr[I];
  end;
end;

{ Seasonal naive forecasts; the variance grows with every period }
function RepeatLast(const Y: TDoubleArray; Period, Horizon: Integer;
  Level: Double): TForecast;
var
  Mean: TDoubleArray = nil;
  StdErr: TDoubleArray = nil;
  I, N: Integer;
  Sum, Sigma: Double;
begin
  N := Length(Y);
  Sum := 0.0;
  { The errors that this method would have made in the past: each value
    against the one a season before }
  for I := Period to N - 1 do
    Sum := Sum + Sqr(Y[I] - Y[I - Period]);
  Sigma := 0.0;
  if N > Period then
    Sigma := System.Sqrt(Sum / (N - Period));
  SetLength(Mean, Horizon);
  SetLength(StdErr, Horizon);
  for I := 0 to Horizon - 1 do
  begin
    { The last season once more, as often as needed }
    Mean[I] := Y[N - Period + I mod Period];
    { A full season further on, one more error of the same size adds to the
      variance }
    StdErr[I] := Sigma * System.Sqrt(I div Period + 1);
  end;
  Result := MakeForecast(Mean, StdErr, Level);
end;

function Naive(const Y: TDoubleArray; Horizon: Integer; Level: Double):
  TForecast;
  { entry point }
begin
  CheckHorizon(Horizon);
  CheckSeries(Y, 1, 'Naive');
  { A season of one step: the last value stays }
  Result := RepeatLast(Y, 1, Horizon, Level);
end;

function SeasonalNaive(const Y: TDoubleArray; Period, Horizon: Integer;
  Level: Double): TForecast;
  { entry point }
begin
  CheckHorizon(Horizon);
  if Period < 1 then
    raise EForecastError.Create('the period must be at least 1');
  { One full season is needed, as it is what gets repeated }
  CheckSeries(Y, Period, 'SeasonalNaive');
  Result := RepeatLast(Y, Period, Horizon, Level);
end;

function MovingAverage(const Y: TDoubleArray; Window, Horizon: Integer):
  TForecast;
  { entry point }
var
  Values, Mean: TDoubleArray;
  I, J, N: Integer;
  Sum: Double;
begin
  CheckHorizon(Horizon);
  if Window < 1 then
    raise EForecastError.Create('the window must be at least 1');
  CheckSeries(Y, Window, 'MovingAverage');
  N := Length(Y);
  { The forecasts are written behind the values, since the later windows reach
    into them }
  Values := Copy(Y);
  SetLength(Values, N + Horizon);
  for I := N to N + Horizon - 1 do
  begin
    Sum := 0.0;
    for J := I - Window to I - 1 do
      Sum := Sum + Values[J];
    Values[I] := Sum / Window;
  end;
  Mean := Copy(Values, N, Horizon);
  { The method says nothing about its errors, so there are no limits }
  Result := MakeForecast(Mean, nil, 0.0);
end;

end.
