unit TablesIndicators;

{ TablesIndicators - the indicators of the unit Indicators as columns of a
  table.

  The table has a row per bar, oldest first, with the prices in columns
  called 'open', 'high', 'low', 'close' and 'volume', as OpenBB returns
  them; other names go into a TPriceColumns. Keys names the columns that
  tell several series apart, such as 'symbol', as in TablesTime; [] is one
  series. A column of the same name is replaced.

    TablesIndicators.TableAddIndicator(T, 'rsi', ikRsi, 14, ['symbol']);

  Own infrastructure; the results are those of the unit Indicators. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Tables, Indicators;

type
  { The first group reads the close, the second also high and low, the
    last also the volume. }
  TIndicatorKind = (ikSma, ikEma, ikWma, ikMomentum, ikRoc, ikRsi,
    ikStdDev, ikZScore, ikHighest, ikLowest, ikVolatility,
    ikAtr, ikNatr, ikPlusDi, ikMinusDi, ikAdx, ikWilliamsR, ikCci,
    ikParkinson,
    ikVwap, ikMfi, ikObv);       { ikObv has no period }

  TPriceColumns = record
    Open, High, Low, Close, Volume: string;
  end;

{ 'open', 'high', 'low', 'close', 'volume' with another close, such as
  'adj_close' }
function PriceColumns(const Close: string = 'close'): TPriceColumns;
{ The columns that the table has; the others are nil. Raises without the
  close. }
function TableBars(const T: TTable): TPriceBars; overload;
function TableBars(const T: TTable; const Columns: TPriceColumns):
  TPriceBars; overload;

procedure TableAddIndicator(var T: TTable; const NewName: string;
  Kind: TIndicatorKind; Period: Integer; const Keys: array of string);
  overload;
procedure TableAddIndicator(var T: TTable; const NewName: string;
  Kind: TIndicatorKind; Period: Integer; const Keys: array of string;
  const Columns: TPriceColumns); overload;
{ The columns Prefix + 'macd', 'signal' and 'hist' }
procedure TableAddMacd(var T: TTable; const Prefix: string;
  const Keys: array of string; Fast: Integer = 12; Slow: Integer = 26;
  Signal: Integer = 9);
{ Prefix + 'upper', 'middle' and 'lower' }
procedure TableAddBollinger(var T: TTable; const Prefix: string;
  const Keys: array of string; Period: Integer = 20; Width: Double = 2.0);
{ Prefix + 'k' and 'd' }
procedure TableAddStochastic(var T: TTable; const Prefix: string;
  const Keys: array of string; KPeriod: Integer = 14; KSmooth: Integer = 3;
  DSmooth: Integer = 3);
{ Prefix + 'trend' and 'direction' }
procedure TableAddSuperTrend(var T: TTable; const Prefix: string;
  const Keys: array of string; Period: Integer = 7;
  Multiplier: Double = 3.0);

implementation

uses
  MathX;

type
  TSeriesList = array of TDoubleArray;
  { The new columns of one series }
  TBarsFunction = function(const Bars: TPriceBars;
    const Numbers: array of Double): TSeriesList;

function PriceColumns(const Close: string): TPriceColumns;
begin
  { The names of columns in the tables of this library; only that of the close
    changes, as some tables have an adjusted one }
  Result.Open := 'open';
  Result.High := 'high';
  Result.Low := 'low';
  Result.Close := Close;
  Result.Volume := 'volume';
end;

function TableBars(const T: TTable; const Columns: TPriceColumns):
  TPriceBars;

  function Values(const Name: string): TDoubleArray;
  begin
    { A missing column gives nil, for indicators that do not need it }
    if Tables.TableFindColumn(T, Name) < 0 then
      Exit(nil);
    Result := TDoubleArray(Tables.TableColumnValues(T, Name));
  end;

begin
  Result.Open := Values(Columns.Open);
  Result.High := Values(Columns.High);
  Result.Low := Values(Columns.Low);
  { raises when there is no such column }
  Result.Close := TDoubleArray(Tables.TableColumnValues(T, Columns.Close));
  Result.Volume := Values(Columns.Volume);
end;

function TableBars(const T: TTable): TPriceBars;
begin
  Result := TableBars(T, PriceColumns);
end;

{ Runs F for each series and puts what it returns into the columns Names }
procedure AddColumns(var T: TTable; const Names: array of string;
  F: TBarsFunction; const Numbers: array of Double;
  const Keys: array of string; const Columns: TPriceColumns);
var
  Rows: TTableRowGroups;
  Found: TSeriesList;
  C: TTableColumn;
  New: array of TTableColumn = nil;
  Part: TTable;
  G, I, J: Integer;
begin
  { First the new columns, all missing, so that a group may leave rows without
    a value }
  SetLength(New, Length(Names));
  for J := 0 to High(Names) do
  begin
    C := Default(TTableColumn);
    C.Name := Names[J];
    C.Kind := tckFloat;
    SetLength(C.Data, Tables.TableRowCount(T));
    for I := 0 to High(C.Data) do
      C.Data[I] := MathX.NaN;
    New[J] := C;
  end;
  { With keys, the rows of each group, such as each share, are a series of
    their own }
  if Length(Keys) > 0 then
    Rows := Tables.TableGroupRows(T, Keys)
  else
  begin
    { Without keys all rows are one group }
    Rows := nil;
    SetLength(Rows, 1, Tables.TableRowCount(T));
    for I := 0 to High(Rows[0]) do
      Rows[0][I] := I;
  end;
  for G := 0 to High(Rows) do
  begin
    { The rows of the group in their order make up a series of prices }
    Part := Tables.TableTakeRows(T, Rows[G]);
    Found := F(TableBars(Part, Columns), Numbers);
    for J := 0 to High(Names) do
      for I := 0 to High(Rows[G]) do
        { Each value goes back to the row of the table that its bar came from
          }
        New[J].Data[Rows[G][I]] := Found[J][I];
  end;
  { Only now is the table changed; an error above leaves it as it was }
  for J := 0 to High(Names) do
    Tables.TablePutColumn(T, New[J]);
end;

function RunIndicator(const Bars: TPriceBars;
  const Numbers: array of Double): TSeriesList;
var
  P: Integer;
  R: TDoubleArray;
begin
  { The numbers come as Double: the kind of the indicator first, then the
    period }
  P := Round(Numbers[1]);
  case TIndicatorKind(Round(Numbers[0])) of
    ikSma: R := Indicators.Sma(Bars.Close, P);
    ikEma: R := Indicators.Ema(Bars.Close, P);
    ikWma: R := Indicators.Wma(Bars.Close, P);
    ikMomentum: R := Indicators.Momentum(Bars.Close, P);
    ikRoc: R := Indicators.Roc(Bars.Close, P);
    ikRsi: R := Indicators.Rsi(Bars.Close, P);
    ikStdDev: R := Indicators.StdDev(Bars.Close, P);
    ikZScore: R := Indicators.ZScore(Bars.Close, P);
    ikHighest: R := Indicators.Highest(Bars.Close, P);
    ikLowest: R := Indicators.Lowest(Bars.Close, P);
    ikVolatility: R := Indicators.Volatility(Bars.Close, P);
    ikAtr: R := Indicators.Atr(Bars.High, Bars.Low, Bars.Close, P);
    ikNatr: R := Indicators.Natr(Bars.High, Bars.Low, Bars.Close, P);
    ikPlusDi: R := Indicators.PlusDi(Bars.High, Bars.Low, Bars.Close, P);
    ikMinusDi: R := Indicators.MinusDi(Bars.High, Bars.Low, Bars.Close, P);
    ikAdx: R := Indicators.Adx(Bars.High, Bars.Low, Bars.Close, P);
    ikWilliamsR:
      R := Indicators.WilliamsR(Bars.High, Bars.Low, Bars.Close, P);
    ikCci: R := Indicators.Cci(Bars.High, Bars.Low, Bars.Close, P);
    ikParkinson: R := Indicators.Parkinson(Bars.High, Bars.Low, P);
    ikVwap: R := Indicators.Vwap(Bars.Close, Bars.Volume, P);
    ikMfi: R := Indicators.Mfi(Bars.High, Bars.Low, Bars.Close,
      Bars.Volume, P);
    ikObv: R := Indicators.Obv(Bars.Close, Bars.Volume);
  end;
  { One new column only; the list is for indicators with several }
  Result := nil;
  SetLength(Result, 1);
  Result[0] := R;
end;

procedure TableAddIndicator(var T: TTable; const NewName: string;
  Kind: TIndicatorKind; Period: Integer; const Keys: array of string;
  const Columns: TPriceColumns);  { entry point }
begin
  { an absent column would give nil, which is a series without bars }
  if Kind in [ikAtr .. ikParkinson, ikMfi] then
  begin
    { These calls are there for their check only: they raise when the column
      is missing }
    Tables.TableColumnOf(T, Columns.High);
    Tables.TableColumnOf(T, Columns.Low);
  end;
  if Kind in [ikVwap .. ikObv] then
    Tables.TableColumnOf(T, Columns.Volume);
  AddColumns(T, [NewName], @RunIndicator, [Ord(Kind), Period], Keys,
    Columns);
end;

procedure TableAddIndicator(var T: TTable; const NewName: string;
  Kind: TIndicatorKind; Period: Integer; const Keys: array of string);
begin
  TableAddIndicator(T, NewName, Kind, Period, Keys, PriceColumns);
end;

function RunMacd(const Bars: TPriceBars;
  const Numbers: array of Double): TSeriesList;
var
  R: TMacdResult;
begin
  { The numbers in the order in which TableAddMacd gives them }
  R := Indicators.Macd(Bars.Close, Round(Numbers[0]), Round(Numbers[1]),
    Round(Numbers[2]));
  Result := nil;
  SetLength(Result, 3);
  { In the order of the names in TableAddMacd }
  Result[0] := R.Macd;
  Result[1] := R.Signal;
  Result[2] := R.Hist;
end;

procedure TableAddMacd(var T: TTable; const Prefix: string;
  const Keys: array of string; Fast, Slow, Signal: Integer);
begin
  AddColumns(T, [Prefix + 'macd', Prefix + 'signal', Prefix + 'hist'],
    @RunMacd, [Fast, Slow, Signal], Keys, PriceColumns);
end;

function RunBollinger(const Bars: TPriceBars;
  const Numbers: array of Double): TSeriesList;
var
  R: TBandsResult;
begin
  R := Indicators.Bollinger(Bars.Close, Round(Numbers[0]), Numbers[1]);
  Result := nil;
  SetLength(Result, 3);
  { In the order of the names in TableAddBollinger }
  Result[0] := R.Upper;
  Result[1] := R.Middle;
  Result[2] := R.Lower;
end;

procedure TableAddBollinger(var T: TTable; const Prefix: string;
  const Keys: array of string; Period: Integer; Width: Double);
begin
  AddColumns(T, [Prefix + 'upper', Prefix + 'middle', Prefix + 'lower'],
    @RunBollinger, [Period, Width], Keys, PriceColumns);
end;

function RunStochastic(const Bars: TPriceBars;
  const Numbers: array of Double): TSeriesList;
var
  R: TStochasticResult;
begin
  R := Indicators.Stochastic(Bars.High, Bars.Low, Bars.Close,
    Round(Numbers[0]), Round(Numbers[1]), Round(Numbers[2]));
  Result := nil;
  SetLength(Result, 2);
  Result[0] := R.K;
  Result[1] := R.D;
end;

procedure TableAddStochastic(var T: TTable; const Prefix: string;
  const Keys: array of string; KPeriod, KSmooth, DSmooth: Integer);
  { entry point }
begin
  { Raises if one of the two is missing }
  Tables.TableColumnOf(T, 'high');
  Tables.TableColumnOf(T, 'low');
  AddColumns(T, [Prefix + 'k', Prefix + 'd'], @RunStochastic,
    [KPeriod, KSmooth, DSmooth], Keys, PriceColumns);
end;

function RunSuperTrend(const Bars: TPriceBars;
  const Numbers: array of Double): TSeriesList;
var
  R: TSuperTrendResult;
  I: Integer;
begin
  R := Indicators.SuperTrend(Bars.High, Bars.Low, Bars.Close,
    Round(Numbers[0]), Numbers[1]);
  Result := nil;
  SetLength(Result, 2, Length(R.Trend));
  Result[0] := R.Trend;
  { The direction becomes Double, as all new columns hold such numbers }
  for I := 0 to High(R.Direction) do
    Result[1][I] := R.Direction[I];
end;

procedure TableAddSuperTrend(var T: TTable; const Prefix: string;
  const Keys: array of string; Period: Integer; Multiplier: Double);
  { entry point }
begin
  { Raises if one of the two is missing }
  Tables.TableColumnOf(T, 'high');
  Tables.TableColumnOf(T, 'low');
  AddColumns(T, [Prefix + 'trend', Prefix + 'direction'], @RunSuperTrend,
    [Period, Multiplier], Keys, PriceColumns);
end;

end.
