program longseason_demo;

{ Three ways to forecast a series with a long season: daily values with a
  yearly cycle, the last 90 days held back.
  1. ARIMA with the season of 365 days itself, fitted by ArimaFitFast; the
     standard ArimaFit gives the same model and takes many times as long.
  2. MSTL takes the season off, and AutoArima forecasts the rest.
  3. AutoArima with sines and cosines of the year as regressors.
  The mean absolute error of each is compared with that of the values one
  year before. The series is made up: a trend, a smooth cycle, a week of
  high demand each December and errors that fade slowly. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  Math, PyTypes, StatsModels, StatsTime, Forecast, ForecastArima;

const
  cYear = 365;
  cDays = 4 * cYear;
  cHeldBack = 90;
  cTrain = cDays - cHeldBack;

{ the made-up values }
function MakeSeries: TDoubleArray;
var
  Day, I: Integer;
  Error: Double;
begin
  Result := nil;
  SetLength(Result, cDays);
  { always the same numbers }
  RandSeed := 1949;
  Error := 0.0;
  for I := 0 to cDays - 1 do
  begin
    Day := I mod cYear;
    { an error keeps 0.6 of the one before and adds something new }
    Error := 0.6 * Error + Math.RandG(0.0, 2.0);
    { a level, a slow rise and one wave a year }
    Result[I] := 200.0 + 0.03 * I + 25.0 * Sin(2.0 * Pi * Day / cYear) +
      Error;
    { the week before Christmas or so }
    if (Day >= 350) and (Day < 357) then
      Result[I] := Result[I] + 30.0;
  end;
end;

{ prints the mean absolute error of one method }
procedure Show(const Name: string; const Actual, Predicted: TDoubleArray);
var
  I: Integer;
  Sum: Double;
begin
  Sum := 0.0;
  for I := 0 to cHeldBack - 1 do
    Sum := Sum + Abs(Actual[cTrain + I] - Predicted[I]);
  WriteLn(Name:26, Sum / cHeldBack:8:1);
end;

{ The forecast of the rest, and the season of the last year again }
function WithoutSeason(const Train: TDoubleArray): TDoubleArray;
var
  Parts: TDecomposition;
  Rest: TDoubleArray;
  I: Integer;
begin
  { the parts of the series: trend, season and rest }
  Parts := StatsTime.Mstl(Train, [cYear]);
  Rest := Copy(Train);
  for I := 0 to High(Rest) do
    Rest[I] := Rest[I] - Parts.Seasonal[0][I];
  { what is left without the season is forecast by ARIMA }
  Result := ForecastArima.ArimaForecast(ForecastArima.AutoArima(Rest,
    ForecastArima.AutoArimaOptions), cHeldBack).Mean;
  { the season is assumed to be the same as a year before }
  for I := 0 to High(Result) do
    Result[I] := Result[I] + Parts.Seasonal[0][cTrain - cYear + I];
end;

{ the season as three pairs of waves instead of 365 numbers }
function WithFourierTerms(const Train: TDoubleArray): TDoubleArray;
const
  cOrder = 3;
begin
  Result := ForecastArima.ArimaForecast(ForecastArima.AutoArima(Train,
    { the waves for the past, and those for the days to come, which go on
      where the past ended }
    ForecastArima.AutoArimaOptions, StatsTime.FourierTerms(cTrain, cYear,
    cOrder)), cHeldBack, 95, StatsTime.FourierTerms(cHeldBack, cYear,
    cOrder, cTrain)).Mean;
end;

var
  Y, Train: TDoubleArray;
  Model: TArimaModel;
begin
  Y := MakeSeries;
  Train := Copy(Y, 0, cTrain);
  { one autoregressive term, and one seasonal moving average term of 365 days
    }
  Model := ForecastArima.ArimaFitFast(Train, ForecastArima.ArimaOrder(1, 0,
    0, 0, 1, 1, cYear), True, True);
  WriteLn('mean absolute error over the last ', cHeldBack, ' days');
  Show('the year before', Y, Forecast.SeasonalNaive(Train, cYear,
    cHeldBack).Mean);
  Show('ARIMA with a long season', Y, ForecastArima.ArimaForecast(Model,
    cHeldBack).Mean);
  Show('MSTL and ARIMA', Y, WithoutSeason(Train));
  Show('ARIMA with Fourier terms', Y, WithFourierTerms(Train));
end.
