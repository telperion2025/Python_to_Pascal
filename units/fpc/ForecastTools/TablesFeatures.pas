unit TablesFeatures;

{ Features for models that learn to forecast from a table, after chapter 6
  of "Modern Time Series Forecasting with Python" (2nd edition). Written
  from the descriptions there; no code of the book is used.

      Names := TablesFeatures.AddLags(T, 'use', [1, 2, 48], ['house']);
      Names := Concat(Names, TablesFeatures.AddRolling(T, 'use', [6, 48],
        [gaMean, gaStd], ['house']));
      Names := Concat(Names, TablesFeatures.AddCalendar(T, 'time', '30min'));

  Each routine returns the names of its new columns, ready for
  TablesLearn.TableMatrix. The rows of each series must be in the order of
  time and without gaps (see TableAsFreq in TablesTime); Keys are the
  columns that tell the series apart, [] if there is only one.

  Shift is the number of steps to stay away from the row: 1 to forecast the
  next value without looking at it, more for a model that forecasts farther
  ahead.

  Categories become numbers with TableEncode in TablesLearn.

  Goldens: src/forecasttools_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Tables;

type
  EFeatureError = class(EArgumentException);
  TStringArray = PyTypes.TStringArray;

{ use_lag_1, use_lag_2, ... }
function AddLags(var T: TTable; const Column: string;
  const Lags: array of Integer; const Keys: array of string): TStringArray;
{ use_rolling_6_mean, use_rolling_6_std, ...: over the last values }
function AddRolling(var T: TTable; const Column: string;
  const Windows: array of Integer; const Aggs: array of TGroupAgg;
  const Keys: array of string; Shift: Integer = 1): TStringArray;
{ use_48_seasonal_rolling_3_mean, ...: over the values at the same place in
  the last periods. Shift counts periods. }
function AddSeasonalRolling(var T: TTable; const Column: string;
  const Periods, Windows: array of Integer; const Aggs: array of TGroupAgg;
  const Keys: array of string; Shift: Integer = 1): TStringArray;
{ use_ewma_span_48, ...: means where earlier values count less }
function AddEwma(var T: TTable; const Column: string;
  const Spans: array of Double; const Keys: array of string;
  Shift: Integer = 1): TStringArray;
{ use_ewma_alpha_0.2, ... }
function AddEwmaAlpha(var T: TTable; const Column: string;
  const Alphas: array of Double; const Keys: array of string;
  Shift: Integer = 1): TStringArray;

{ The parts of the date that change with this frequency, as time_month,
  time_hour and so on: for 'Y' the year; for 'Q' and 'M' also quarter and
  month; for 'W' the week as well; for 'D' the days of the month, week and
  year and the weekend; for 'h' the hour; for 'min' the minute. A number in
  front ('30min') is allowed. }
function AddCalendar(var T: TTable; const DateCol, Freq: string):
  TStringArray;
{ time_elapsed: seconds since 1970, for trees to find a trend }
function AddElapsed(var T: TTable; const DateCol: string): TStringArray;
{ time_hour_sin_1, time_hour_cos_1, ...: waves of a calendar column that
  begins anew after Period, 24 for an hour }
function AddFourier(var T: TTable; const Column: string; Period: Double;
  Terms: Integer): TStringArray;

implementation

uses
  Math, MathX, StrUtils, TablesTime;

const
  { a column for the time of the work only; the name should not be in use }
  cHelper = '__shifted__';

procedure Append(var Names: TStringArray; const Name: string);
begin
  SetLength(Names, Length(Names) + 1);
  Names[High(Names)] := Name;
end;

procedure CheckShift(Shift: Integer);
begin
  if Shift < 0 then
    raise EFeatureError.Create('a shift below 0 would show the future');
end;

function AggName(Agg: TGroupAgg): string;
begin
  { the names that pandas uses for them }
  case Agg of
    gaSum:
      Result := 'sum';
    gaMean:
      Result := 'mean';
    gaMin:
      Result := 'min';
    gaMax:
      Result := 'max';
    gaMedian:
      Result := 'median';
    gaStd:
      Result := 'std';
    gaVar:
      Result := 'var';
    gaSkew:
      Result := 'skew';
    gaKurtosis:
      Result := 'kurt';
  else
    raise EFeatureError.Create('this statistic is not for windows');
  end;
end;

function AddLags(var T: TTable; const Column: string;
  const Lags: array of Integer; const Keys: array of string): TStringArray;
  { entry point }
var
  Lag: Integer;
begin
  Result := nil;
  for Lag in Lags do
  begin
    if Lag < 1 then
      raise EFeatureError.Create('AddLags: a lag is 1 or more');
    Append(Result, Column + '_lag_' + IntToStr(Lag));
    { shifted within each group, so that no group sees the values of another }
    TablesTime.TableShift(T, Result[High(Result)], Column, Lag, Keys);
  end;
end;

function KeysOf(const Keys: array of string): TTableStringData;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Keys));
  for I := 0 to High(Keys) do
    Result[I] := Keys[I];
end;

function AddRolling(var T: TTable; const Column: string;
  const Windows: array of Integer; const Aggs: array of TGroupAgg;
  const Keys: array of string; Shift: Integer): TStringArray;
  { entry point }
var
  Window: TTableWindow;
  Size: Integer;
  Agg: TGroupAgg;
begin
  CheckShift(Shift);
  Result := nil;
  { shift first: a window that contains the value of its own row would give
    the answer away }
  TablesTime.TableShift(T, cHelper, Column, Shift, Keys);
  try
    for Size in Windows do
      for Agg in Aggs do
      begin
        Append(Result, Column + '_rolling_' + IntToStr(Size) + '_' +
          AggName(Agg));
        Window := TablesTime.TableWindow(Size);
        Window.Keys := KeysOf(Keys);
        TablesTime.TableRolling(T, Result[High(Result)], cHelper, Window,
          Agg);
      end;
  finally
    Tables.TableDropColumn(T, cHelper);
  end;
end;

function AddSeasonalRolling(var T: TTable; const Column: string;
  const Periods, Windows: array of Integer; const Aggs: array of TGroupAgg;
  const Keys: array of string; Shift: Integer): TStringArray;
  { entry point }
var
  Window: TTableWindow;
  Period, Size: Integer;
  Agg: TGroupAgg;
begin
  CheckShift(Shift);
  Result := nil;
  for Period in Periods do
  begin
    if Period < 1 then
      raise EFeatureError.Create('AddSeasonalRolling: a period is 1 or more');
    { the shift counts in whole periods here }
    TablesTime.TableShift(T, cHelper, Column, Shift * Period, Keys);
    try
      for Size in Windows do
        for Agg in Aggs do
        begin
          Append(Result, Column + '_' + IntToStr(Period) +
            '_seasonal_rolling_' + IntToStr(Size) + '_' + AggName(Agg));
          Window := TablesTime.TableWindow(Size);
          { the window takes every Period-th row }
          Window.Step := Period;
          Window.Keys := KeysOf(Keys);
          TablesTime.TableRolling(T, Result[High(Result)], cHelper, Window,
            Agg);
        end;
    finally
      Tables.TableDropColumn(T, cHelper);
    end;
  end;
end;

procedure AddWeighted(var T: TTable; const NewName, Column: string;
  Weights: TTableEwm; const Keys: array of string; Shift: Integer);
begin
  CheckShift(Shift);
  TablesTime.TableShift(T, cHelper, Column, Shift, Keys);
  try
    Weights.Keys := KeysOf(Keys);
    TablesTime.TableEwmApply(T, NewName, cHelper, Weights, gaMean);
  finally
    Tables.TableDropColumn(T, cHelper);
  end;
end;

function NumberName(Value: Double): string;
begin
  { six digits at most, and always a point }
  Result := FloatToStrF(Value, ffGeneral, 6, 0, DefaultFormatSettings);
  Result := StringReplace(Result, DefaultFormatSettings.DecimalSeparator, '.',
    []);
end;

function AddEwma(var T: TTable; const Column: string;
  const Spans: array of Double; const Keys: array of string; Shift: Integer):
  TStringArray;  { entry point }
var
  Span: Double;
begin
  Result := nil;
  for Span in Spans do
  begin
    Append(Result, Column + '_ewma_span_' + NumberName(Span));
    { the weights by span; see AddEwmaAlpha for those by factor }
    AddWeighted(T, Result[High(Result)], Column,
      TablesTime.TableEwmSpan(Span), Keys, Shift);
  end;
end;

function AddEwmaAlpha(var T: TTable; const Column: string;
  const Alphas: array of Double; const Keys: array of string;
  Shift: Integer): TStringArray;  { entry point }
var
  Alpha: Double;
begin
  Result := nil;
  for Alpha in Alphas do
  begin
    Append(Result, Column + '_ewma_alpha_' + NumberName(Alpha));
    AddWeighted(T, Result[High(Result)], Column,
      TablesTime.TableEwmAlpha(Alpha), Keys, Shift);
  end;
end;

type
  TFrequency = (fqYear, fqQuarter, fqMonth, fqWeek, fqDay, fqHour, fqMinute,
    fqSecond);

function FrequencyOf(const Freq: string): TFrequency;
const
  { the older names of pandas and the newer ones }
  cNames: array[0..20] of string = ('A', 'Y', 'YE', 'YS', 'Q', 'QE', 'QS',
    'M', 'ME', 'MS', 'W', 'D', 'B', 'H', 'h', 'T', 'min', 'S', 's', 'BME',
    'BMS');
  cKinds: array[0..20] of TFrequency = (fqYear, fqYear, fqYear, fqYear,
    fqQuarter, fqQuarter, fqQuarter, fqMonth, fqMonth, fqMonth, fqWeek,
    fqDay, fqDay, fqHour, fqHour, fqMinute, fqMinute, fqSecond, fqSecond,
    fqMonth, fqMonth);
var
  Name: string;
  I: Integer;
begin
  { a multiple such as in 15min says nothing about the kind }
  Name := TrimLeftSet(Freq, ['0'..'9']);
  { 'W-SUN', 'Q-DEC' }
  if Pos('-', Name) > 0 then
    Name := Copy(Name, 1, Pos('-', Name) - 1);
  for I := 0 to High(cNames) do
    if cNames[I] = Name then
      Exit(cKinds[I]);
  raise EFeatureError.CreateFmt('AddCalendar: unknown frequency "%s"',
    [Freq]);
end;

function AddCalendar(var T: TTable; const DateCol, Freq: string):
  TStringArray;  { entry point }
type
  TPart = record
    Name: string;
    Part: TTableDatePart;
    First: TFrequency;           { from this frequency on }
  end;
const
  cParts: array[0..15] of TPart = (
    (Name: 'year'; Part: dpYear; First: fqYear),
    (Name: 'is_year_start'; Part: dpIsYearStart; First: fqQuarter),
    (Name: 'is_year_end'; Part: dpIsYearEnd; First: fqQuarter),
    (Name: 'quarter'; Part: dpQuarter; First: fqQuarter),
    (Name: 'is_quarter_start'; Part: dpIsQuarterStart; First: fqMonth),
    (Name: 'is_quarter_end'; Part: dpIsQuarterEnd; First: fqMonth),
    (Name: 'month'; Part: dpMonth; First: fqMonth),
    (Name: 'is_month_start'; Part: dpIsMonthStart; First: fqWeek),
    (Name: 'is_month_end'; Part: dpIsMonthEnd; First: fqWeek),
    (Name: 'week'; Part: dpIsoWeek; First: fqWeek),
    (Name: 'day'; Part: dpDay; First: fqDay),
    (Name: 'dayofweek'; Part: dpDayOfWeek; First: fqDay),
    (Name: 'dayofyear'; Part: dpDayOfYear; First: fqDay),
    (Name: 'hour'; Part: dpHour; First: fqHour),
    (Name: 'minute'; Part: dpMinute; First: fqMinute),
    (Name: 'second'; Part: dpSecond; First: fqSecond));
var
  Kind: TFrequency;
  Weekend: TTableMask;
  Days: TTableColumn;
  I: Integer;
begin
  Kind := FrequencyOf(Freq);
  Result := nil;
  for I := 0 to High(cParts) do
    { parts that are the same in every row at this frequency are left out }
    if Kind >= cParts[I].First then
    begin
      Append(Result, DateCol + '_' + cParts[I].Name);
      Tables.TableAddDatePart(T, Result[High(Result)], DateCol,
        cParts[I].Part);
    end;
  { only days and shorter steps can tell a weekend }
  if Kind >= fqDay then
  begin
    Days := Tables.TableColumnOf(T, DateCol + '_dayofweek');
    Weekend := nil;
    SetLength(Weekend, T.RowCount);
    for I := 0 to T.RowCount - 1 do
      { the days count from Monday, which is 0 }
      Weekend[I] := Days.Ints[I] >= 5;
    Append(Result, DateCol + '_is_weekend');
    Tables.TableAddBoolColumn(T, Result[High(Result)], Weekend);
  end;
end;

function AddElapsed(var T: TTable; const DateCol: string): TStringArray;
  { entry point }
var
  Dates: TTableColumn;
  Seconds: TTableColumnData;
  I: Integer;
begin
  Dates := Tables.TableColumnOf(T, DateCol);
  if Dates.Kind <> tckDate then
    raise EFeatureError.CreateFmt('AddElapsed: %s does not hold dates',
      [DateCol]);
  Seconds := nil;
  SetLength(Seconds, T.RowCount);
  for I := 0 to T.RowCount - 1 do
    { a missing date stays missing }
    if Dates.Ints[I] = cTableMissing then
      Seconds[I] := MathX.NaN
    else
      { the dates are microseconds since 1970 }
      Seconds[I] := Dates.Ints[I] / 1e6;
  Result := nil;
  Append(Result, DateCol + '_elapsed');
  Tables.TableAddColumn(T, Result[0], Seconds);
end;

function AddFourier(var T: TTable; const Column: string; Period: Double;
  Terms: Integer): TStringArray;  { entry point }
var
  Values, Waves: TTableColumnData;
  K, I: Integer;
  Cosine: Boolean;
  Angle: Double;
begin
  if not (Period > 0.0) or (Terms < 1) then
    raise EFeatureError.Create('AddFourier: a period and a wave are needed');
  Values := Tables.TableColumnValues(T, Column);
  Result := nil;
  { all sines first, then all cosines }
  for Cosine := False to True do
    for K := 1 to Terms do
    begin
      Waves := nil;
      SetLength(Waves, Length(Values));
      for I := 0 to High(Values) do
      begin
        if Math.IsNan(Values[I]) then
        begin
          Waves[I] := MathX.NaN;
          Continue;
        end;
        { wave K goes through K turns in a period }
        Angle := 2.0 * Pi * K * Values[I] / Period;
        if Cosine then
          Waves[I] := Cos(Angle)
        else
          Waves[I] := Sin(Angle);
      end;
      Append(Result, Column + '_' + IfThen(Cosine, 'cos', 'sin') + '_' +
        IntToStr(K));
      Tables.TableAddColumn(T, Result[High(Result)], Waves);
    end;
end;

end.
