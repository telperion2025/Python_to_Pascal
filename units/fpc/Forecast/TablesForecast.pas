unit TablesForecast;

{ TablesForecast - forecasts for every series of a table, as
  StatsForecast(models, freq).forecast(df, h, level) makes them.

  The table is in the long format: a row for each series and time, with the
  key columns that name the series, a date and a value.

    F := TablesForecast.TableForecast(Sales, ['store'], 'ds', 'y',
      [fmSeasonalNaive, fmAutoEts, fmAutoArima], 'MS', 12, 6);

  gives the next 6 months of each store. The columns have the names that
  statsforecast uses: AutoARIMA, AutoARIMA-lo-95, AutoARIMA-hi-95.

  The dates must be regular and without gaps, which is not checked;
  TableAsFreq of TablesTime makes them so. The series are computed one
  after the other. License: Apache-2.0, see LICENSE-statsforecast.txt. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  Tables, Forecast;

type
  TForecastMethod = (fmNaive, fmSeasonalNaive, fmSes, fmHolt, fmHoltWinters,
    fmAutoEts, fmAutoArima, fmTheta, fmTbats, fmMstl);

const
  { fmSes finds its alpha itself }
  cForecastNames: array[TForecastMethod] of string = ('Naive',
    'SeasonalNaive', 'SESOpt', 'Holt', 'HoltWinters', 'AutoETS',
    'AutoARIMA', 'AutoTheta', 'AutoTBATS', 'MSTL');

{ One forecast. Period is the length of the season, which fmNaive, fmSes
  and fmHolt do not use. }
function ForecastBy(Method: TForecastMethod; const Y: TDoubleArray; Period,
  Horizon: Integer; Level: Double = cDefaultLevel): TForecast;

{ The forecasts for Horizon steps of Freq, a frequency of TablesTime such
  as 'D', 'h' or 'MS'. Without Keys the table is a single series. Level 0
  leaves the limits out. }
function TableForecast(const T: TTable; const Keys: array of string;
  const DateCol, YCol: string; const Methods: array of TForecastMethod;
  const Freq: string; Period, Horizon: Integer;
  Level: Double = cDefaultLevel): TTable;

implementation

uses
  SysUtils, TablesTime, ForecastEts, ForecastArima, ForecastTheta,
  ForecastTbats, ForecastSeasons;

function ForecastBy(Method: TForecastMethod; const Y: TDoubleArray; Period,
  Horizon: Integer; Level: Double): TForecast;
begin
  { Fits the method to the series and forecasts with it. All have the same
    shape here, so that a table can hold several beside each other. }
  case Method of
    fmNaive:
      Result := Forecast.Naive(Y, Horizon, Level);
    fmSeasonalNaive:
      Result := Forecast.SeasonalNaive(Y, Period, Horizon, Level);
    fmSes:
      Result := ForecastEts.SesForecast(ForecastEts.SesFit(Y), Horizon,
        Level);
    fmHolt:
      Result := ForecastEts.EtsForecast(ForecastEts.Holt(Y), Horizon,
        Level);
    fmHoltWinters:
      Result := ForecastEts.EtsForecast(ForecastEts.HoltWinters(Y, Period),
        Horizon, Level);
    fmAutoEts:
      Result := ForecastEts.EtsForecast(ForecastEts.EtsFit(Y, Period),
        Horizon, Level);
    fmTheta:
      Result := ForecastTheta.ThetaForecast(ForecastTheta.ThetaFit(Y,
        Period), Horizon, Level);
    fmTbats:
      Result := ForecastTbats.TbatsForecast(ForecastTbats.TbatsFit(Y,
        [Period]), Horizon, Level);
    fmMstl:
      Result := ForecastSeasons.MstlForecast(Y, [Period], Horizon, tmEts,
        Level);
  else
    Result := ForecastArima.ArimaForecast(ForecastArima.AutoArima(Y,
      ForecastArima.AutoArimaOptions(Period)), Horizon, Level);
  end;
end;

{ The Horizon dates of the frequency after Last }
function NextDates(const Name, Freq: string; Last: Int64; Horizon: Integer):
  TTableStringData;
var
  Dates: TTableIntData;
  First, I: Integer;
begin
  { Without the last date nothing can be counted on from it }
  if Last = cTableMissing then
    raise EForecastError.Create('a date is missing');
  { One date more than needed, as the first one may be Last itself }
  Dates := Tables.TableColumnOf(TablesTime.TableDateRange(Name,
    Tables.TableDateToText(Last), Horizon + 1, Freq), Name).Ints;
  { the range starts with Last if that is a date of the frequency }
  First := Ord(Dates[0] = Last);
  Result := nil;
  SetLength(Result, Horizon);
  for I := 0 to Horizon - 1 do
    Result[I] := Tables.TableDateToText(Dates[First + I]);
end;

{ The forecasts for a table with a single series }
function OneSeries(const T: TTable; const Keys: array of string;
  const DateCol, YCol: string; const Methods: array of TForecastMethod;
  const Freq: string; Period, Horizon: Integer; Level: Double): TTable;
var
  Sorted: TTable;
  Rows: TTableRowIndex = nil;
  Y: TDoubleArray;
  F: TForecast;
  Method: TForecastMethod;
  Dot: TFormatSettings;
  Suffix: string;
  I: Integer;
begin
  { The models need the values in the order of time }
  Sorted := Tables.TableSortBy(T, DateCol, True);
  Y := TDoubleArray(Tables.TableColumnValues(Sorted, YCol));
  Result := Tables.TableCreate;
  if Length(Keys) > 0 then
  begin
    { The keys are the same in all rows of a series, so the first row is taken
      Horizon times }
    SetLength(Rows, Horizon);
    for I := 0 to Horizon - 1 do
      Rows[I] := 0;
    Result := Tables.TableTakeRows(Tables.TableSelectColumns(Sorted,
      Keys), Rows);
  end;
  Tables.TableAddDateColumn(Result, DateCol, NextDates(DateCol, Freq,
    Tables.TableColumnOf(Sorted, DateCol).Ints[High(Y)], Horizon));
  { The names of the columns must not depend on the settings of the computer }
  Dot := DefaultFormatSettings;
  Dot.DecimalSeparator := '.';
  Suffix := FloatToStr(Level, Dot);
  { One column for each method, and two more for its limits }
  for Method in Methods do
  begin
    F := ForecastBy(Method, Y, Period, Horizon, Level);
    Tables.TableAddColumn(Result, cForecastNames[Method],
      TTableColumnData(F.Mean));
    if Level = 0.0 then
      Continue;
    Tables.TableAddColumn(Result, cForecastNames[Method] + '-lo-' + Suffix,
      TTableColumnData(F.Lower));
    Tables.TableAddColumn(Result, cForecastNames[Method] + '-hi-' + Suffix,
      TTableColumnData(F.Upper));
  end;
end;

function TableForecast(const T: TTable; const Keys: array of string;
  const DateCol, YCol: string; const Methods: array of TForecastMethod;
  const Freq: string; Period, Horizon: Integer; Level: Double): TTable;
  { entry point }
var
  Series: TTableRowGroups;
  Parts: array of TTable = nil;
  Part: TTable;
  Name, Key: string;
  I: Integer;
begin
  Forecast.CheckHorizon(Horizon);
  if Tables.TableRowCount(T) = 0 then
    raise EForecastError.Create('TableForecast: the table is empty');
  if Tables.TableColumnKindOf(T, DateCol) <> tckDate then
    raise EForecastError.CreateFmt('TableForecast: %s holds no dates',
      [DateCol]);
  { Without keys the whole table is one series }
  if Length(Keys) = 0 then
    Exit(OneSeries(T, Keys, DateCol, YCol, Methods, Freq, Period, Horizon,
      Level));
  Series := Tables.TableGroupRows(T, Keys);
  SetLength(Parts, Length(Series));
  for I := 0 to High(Series) do
  begin
    { The rows of this series only }
    Part := Tables.TableTakeRows(T, Series[I]);
    try
      Parts[I] := OneSeries(Part, Keys, DateCol, YCol, Methods, Freq,
        Period, Horizon, Level);
    except
      { With many series an error is of little use without the name of the one
        it is in }
      on E: EForecastError do
      begin
        Name := '';
        for Key in Keys do
          Name := Name + ' ' + Tables.TableCellText(Part, 0, Key);
        raise EForecastError.CreateFmt('series%s: %s', [Name, E.Message]);
      end;
    end;
  end;
  Result := Tables.TableConcat(Parts);
end;

end.
