program forecast_demo;

{ Forecasts with Forecast, ForecastEts, ForecastArima and TablesForecast:
  the monthly airline passengers of 1949 to 1960, the last year held back.
  A seasonal naive forecast, AutoETS and AutoARIMA predict that year from
  the ones before, and the mean absolute error compares them, as in
  chapter 4 of "Modern Time Series Forecasting with Python". Every step
  names its Python counterpart. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, Tables, TablesText, TablesTime, Forecast, ForecastEts,
  ForecastArima, TablesForecast;

const
  { thousands of passengers (Box and Jenkins) }
  cPassengers: array[0..143] of Double = (
    112, 118, 132, 129, 121, 135, 148, 148, 136, 119, 104, 118,
    115, 126, 141, 135, 125, 149, 170, 170, 158, 133, 114, 140,
    145, 150, 178, 163, 172, 178, 199, 199, 184, 162, 146, 166,
    171, 180, 193, 181, 183, 218, 230, 242, 209, 191, 172, 194,
    196, 196, 236, 235, 229, 243, 264, 272, 237, 211, 180, 201,
    204, 188, 235, 227, 234, 264, 302, 293, 259, 229, 203, 229,
    242, 233, 267, 269, 270, 315, 364, 347, 312, 274, 237, 278,
    284, 277, 317, 313, 318, 374, 413, 405, 355, 306, 271, 306,
    315, 301, 356, 348, 355, 422, 465, 467, 404, 347, 305, 336,
    340, 318, 362, 348, 363, 435, 491, 505, 404, 359, 310, 337,
    360, 342, 406, 396, 420, 472, 548, 559, 463, 407, 362, 405,
    417, 391, 419, 461, 472, 535, 622, 606, 508, 461, 390, 432);
  { a year of twelve months, and the last twelve are kept for the comparison }
  cSeason = 12;
  cHeldBack = 12;

{ mean_absolute_error(Actual, Forecasts[Name]) }
{ both tables hold the same months in the same order }
function MeanAbsoluteError(const Actual, Forecasts: TTable;
  const Name: string): Double;
var
  I: Integer;
begin
  Result := 0.0;
  for I := 0 to Tables.TableRowCount(Actual) - 1 do
    Result := Result + Abs(Tables.TableGet(Actual, I, 'y') -
      Tables.TableGet(Forecasts, I, Name)) / Tables.TableRowCount(Actual);
end;

{ the decimal places are of no interest in passengers by the thousand }
{ df.round() }
procedure RoundAll(var T: TTable);
var
  C: TTableColumn;
  Name: string;
  I: Integer;
begin
  for Name in Tables.TableColumnNames(T) do
  begin
    C := Tables.TableColumnOf(T, Name);
    { dates and texts stay as they are }
    if C.Kind <> tckFloat then
      Continue;
    for I := 0 to High(C.Data) do
      C.Data[I] := Math.RoundTo(C.Data[I], 0);
    Tables.TablePutColumn(T, C);
  end;
end;

var
  Data, Train, Test, Forecasts, Shown: TTable;
  Y: TTableColumnData;
  Ets: TEtsModel;
  Arima: TArimaModel;
  Method: TForecastMethod;
begin
  { MS: the first day of each month }
  Data := TablesTime.TableDateRange('ds', '1949-01-01', Length(cPassengers),
    'MS');
  Tables.TableAddColumn(Data, 'y', cPassengers);
  { a negative end counts from the last row, as in Python }
  Train := Tables.TableSlice(Data, 0, -cHeldBack);
  Test := Tables.TableTail(Data, cHeldBack);

  { StatsForecast(models=[SeasonalNaive(12), AutoETS(12), AutoARIMA(12)],
    freq='MS').forecast(df=train, h=12) }
  { no keys: the table is one series. 0 at the end leaves the limits out }
  Forecasts := TablesForecast.TableForecast(Train, [], 'ds', 'y',
    [fmSeasonalNaive, fmAutoEts, fmAutoArima], 'MS', cSeason, cHeldBack, 0);
  Shown := Forecasts;
  Tables.TableAddColumn(Shown, 'actual', Tables.TableColumnValues(Test,
    { the true values beside the forecasts }
    'y'));
  RoundAll(Shown);
  WriteLn('forecasts for 1960 from the years before');
  WriteLn(TablesText.TableToText(Shown));
  WriteLn('mean absolute error');
  { which of the three was closest }
  for Method in [fmSeasonalNaive, fmAutoEts, fmAutoArima] do
    WriteLn('  ', cForecastNames[Method], ': ', MeanAbsoluteError(Test,
      Forecasts, cForecastNames[Method]):0:1);

  { the models that were chosen, and the next months with their limits }
  { now with all twelve years }
  Y := Tables.TableColumnValues(Data, 'y');
  Ets := ForecastEts.EtsFit(TDoubleArray(Y), cSeason);
  Arima := ForecastArima.AutoArima(TDoubleArray(Y),
    ForecastArima.AutoArimaOptions(cSeason));
  WriteLn;
  WriteLn('chosen for all years: ', Ets.Method, ' and ',
    ForecastArima.ArimaName(Arima));
  { without a level the limits are those of the unit }
  Shown := TablesForecast.TableForecast(Data, [], 'ds', 'y', [fmAutoArima],
    'MS', cSeason, 6);
  RoundAll(Shown);
  WriteLn(TablesText.TableToText(Shown));
end.
