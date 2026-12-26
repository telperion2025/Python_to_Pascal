program baselines_demo;

{ Strong and simple forecasts (ForecastTheta, ForecastTbats, ForecastSeasons,
  ForecastIntermittent), as in chapter 4 of "Modern Time Series Forecasting
  with Python": five weeks of hourly energy use with a daily and a weekly
  season. Four methods forecast the last two days from the weeks before.
  Then a spare part that is seldom sold, where Croston's method and its
  relatives estimate the demand per day. Every step names its Python
  counterpart. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, NumpyRandom, Forecast, ForecastTheta, ForecastTbats,
  ForecastSeasons, ForecastIntermittent;

const
  { five weeks of hours; two days are held back }
  cHours = 5 * 168;
  cHeldBack = 48;
  { a part sold on 8 of 30 days }
  cSold: array[0..29] of Double = (0, 0, 3, 0, 0, 0, 2, 0, 0, 0, 0, 4, 0, 0,
    3, 0, 0, 0, 0, 2, 0, 0, 5, 0, 0, 3, 0, 0, 0, 2);

{ the made-up hourly use }
function HourlyUse: TDoubleArray;
var
  R: TNumpyRandom;
  Hour, Rest: Double;
  I: Integer;
begin
  NumpyRandom.Seed(R, 11);
  Result := nil;
  SetLength(Result, cHours);
  Rest := 0.0;
  for I := 0 to cHours - 1 do
  begin
    { the hour as an angle: one turn a day }
    Hour := 2.0 * Pi * (I mod 24) / 24.0;
    Rest := 0.6 * Rest + NumpyRandom.Normal(R, 0, 1.2);
    { the last digits of a sine differ between processors: leave them out }
    Result[I] := 60.0 - 14.0 * Cos(Hour) - 6.0 * Sin(2.0 * Hour) + Rest;
    { the weekend }
    { Saturday and Sunday need less }
    if (I div 24) mod 7 >= 5 then
      Result[I] := Result[I] - 9.0;
    Result[I] := Round(4.0 * Result[I]) / 4.0;
  end;
end;

var
  Use, Train: TDoubleArray;

{ the held back hours come right after the training part }
{ mean_absolute_error(test, forecast) }
function ErrorOf(const F: TForecast): Double;
var
  I: Integer;
begin
  Result := 0.0;
  for I := 0 to cHeldBack - 1 do
    Result := Result + Abs(Use[Length(Train) + I] - F.Mean[I]) / cHeldBack;
end;

{ one line: the error, and how many hours were inside the limits }
procedure Show(const Name: string; const F: TForecast);
var
  Inside, I: Integer;
begin
  Inside := 0;
  for I := 0 to cHeldBack - 1 do
    Inside := Inside + Ord((Use[Length(Train) + I] >= F.Lower[I]) and
      (Use[Length(Train) + I] <= F.Upper[I]));
  WriteLn(Format('  %-16s%6.2f%8d of %d', [Name, ErrorOf(F), Inside,
    cHeldBack]));
end;

{ these are only used below }
var
  Model: TTbatsModel;
  Options: TTbatsOptions;
  Theta: TForecast;
  Part: TDoubleArray;
  Method: TIntermittentMethod;
  Interval, Variation: Double;
  I: Integer;
begin
  Use := HourlyUse;
  Train := Copy(Use, 0, cHours - cHeldBack);
  WriteLn('Mean absolute error over two days, and the hours within the');
  WriteLn('limits of 90 percent:');
  { SeasonalNaive(season_length=168) }
  { 168 hours are a week }
  Show('a week before', Forecast.SeasonalNaive(Train, 168, cHeldBack, 90));
  { AutoTheta(season_length=24) }
  Theta := ForecastTheta.ThetaForecast(ForecastTheta.ThetaFit(Train, 24),
    cHeldBack, 90);
  Show('Theta', Theta);
  { MSTL(season_length=[24, 168]) }
  Show('MSTL', ForecastSeasons.MstlForecast(Train, [24, 168], cHeldBack,
    tmEts, 90));
  { TBATS(season_length=[24, 168], use_boxcox=False, use_trend=False) }
  { a plain model is enough here and is found much faster }
  Options := ForecastTbats.TbatsOptions;
  Options.BoxCox := chNo;
  Options.Trend := chNo;
  Options.ArmaErrors := False;
  Model := ForecastTbats.TbatsFit(Train, [24, 168], Options);
  WriteLn;
  { its search ends elsewhere after the smallest change, so no digits here }
  if ErrorOf(ForecastTbats.TbatsForecast(Model, cHeldBack, 90)) <
    0.5 * ErrorOf(Theta) then
    WriteLn('TBATS, which knows both seasons, errs less than half as much ' +
      'as Theta.');
  WriteLn('Sine waves of TBATS: ', Model.Waves[0], ' for the day, ',
    Model.Waves[1], ' for the week');
  WriteLn;

  Part := nil;
  SetLength(Part, Length(cSold));
  { an open array becomes a dynamic one }
  for I := 0 to High(cSold) do
    Part[I] := cSold[I];
  { whether the demand comes seldom, varies a lot, or both }
  if ForecastIntermittent.DemandPattern(Part, Interval, Variation) =
    dpIntermittent then
    WriteLn(Format('The part is sold every %.1f days. Its demand per day:',
      [Interval]));
  for Method in TIntermittentMethod do
    WriteLn(Format('  %-18s%6.3f', [cIntermittentNames[Method],
      ForecastIntermittent.IntermittentForecast(Part, 1, Method).Mean[0]]));
end.
