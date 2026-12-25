unit TablesBacktest;

{ TablesBacktest - the results of the units Backtest and RiskMetrics as
  tables, for TablesText to print or write and for Tables to go on with.

  With the table of the prices and the name of its column of dates the
  results have the dates of the bars, without them the numbers.

  Own infrastructure; the numbers are those of the two units. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Tables, Backtest, RiskMetrics;

{ pf.trades.records_readable: side, size, entry, entry_price, exit,
  exit_price, fees, profit, return, open }
function TableTrades(const R: TBacktestResult): TTable; overload;
function TableTrades(const R: TBacktestResult; const Prices: TTable;
  const DateCol: string): TTable; overload;
{ Adds the columns Prefix + 'shares', 'cash', 'value', 'returns' and
  'drawdown' to the table with the prices }
procedure TableAddBacktest(var T: TTable; const Prefix: string;
  const R: TBacktestResult);
{ pf.stats(): the columns 'measure' and Name; put several beside each other
  with TableMerge on 'measure' }
function TableStats(const S: TBacktestStats;
  const Name: string = 'value'): TTable;
{ pf.plotting.show_worst_drawdown_periods: drawdown, peak, valley,
  recovery }
function TableDrawdowns(const R: TDoubleArray;
  Count: Integer = 5): TTable; overload;
function TableDrawdowns(const R: TDoubleArray; const Prices: TTable;
  const DateCol: string; Count: Integer = 5): TTable; overload;
{ train_start, train_end, test_start, test_end, the parameters by name,
  train_score, test_score }
function TableWalkForward(const Steps: TWalkSteps;
  const ParamNames: array of string): TTable; overload;
function TableWalkForward(const Steps: TWalkSteps;
  const ParamNames: array of string; const Prices: TTable;
  const DateCol: string): TTable; overload;

{ Adds a column with the dates of Bars, or with their numbers when DateCol
  is empty; below 0 is missing }
procedure TableAddBars(var T: TTable; const Name: string;
  const Bars: array of Integer; const Prices: TTable;
  const DateCol: string);

implementation

uses
  MathX;

procedure TableAddBars(var T: TTable; const Name: string;
  const Bars: array of Integer; const Prices: TTable;
  const DateCol: string);  { entry point }
var
  C, Source: TTableColumn;
  I: Integer;
begin
  C := Default(TTableColumn);
  C.Name := Name;
  SetLength(C.Ints, Length(Bars));
  if DateCol = '' then
  begin
    C.Kind := tckInt;
    for I := 0 to High(Bars) do
    begin
      C.Ints[I] := Bars[I];
      if Bars[I] < 0 then
        C.Kind := tckFloat;      { whole numbers can not be missing }
    end;
    if C.Kind = tckFloat then
    begin
      SetLength(C.Data, Length(Bars));
      for I := 0 to High(Bars) do
        if Bars[I] < 0 then
          C.Data[I] := MathX.NaN
        else
          C.Data[I] := Bars[I];
      C.Ints := nil;
    end;
  end
  else
  begin
    Source := Tables.TableColumnOf(Prices, DateCol);
    if Source.Kind <> tckDate then
      raise EBacktestError.Create('the column ' + DateCol +
        ' does not hold dates');
    C.Kind := tckDate;
    for I := 0 to High(Bars) do
      if Bars[I] < 0 then
        C.Ints[I] := cTableMissing
      else if Bars[I] > High(Source.Ints) then
        raise EBacktestError.CreateFmt('no row for bar %d', [Bars[I]])
      else
        C.Ints[I] := Source.Ints[Bars[I]];
  end;
  Tables.TablePutColumn(T, C);
end;

function TableTrades(const R: TBacktestResult; const Prices: TTable;
  const DateCol: string): TTable;
var
  Sides: TTableStringData = nil;
  Opened, Closed: array of Integer;
  Size, EntryPrice, ExitPrice, Fees, Profit, Return: TTableColumnData;
  IsOpen: TTableMask = nil;
  I, Count: Integer;
  Trade: TTrade;
begin
  Count := Length(R.Trades);
  Opened := nil;
  Closed := nil;
  Size := nil;
  EntryPrice := nil;
  ExitPrice := nil;
  Fees := nil;
  Profit := nil;
  Return := nil;
  SetLength(Sides, Count);
  SetLength(Opened, Count);
  SetLength(Closed, Count);
  SetLength(Size, Count);
  SetLength(EntryPrice, Count);
  SetLength(ExitPrice, Count);
  SetLength(Fees, Count);
  SetLength(Profit, Count);
  SetLength(Return, Count);
  SetLength(IsOpen, Count);
  for I := 0 to Count - 1 do
  begin
    Trade := R.Trades[I];
    Sides[I] := 'long';
    if Trade.IsShort then
      Sides[I] := 'short';
    Opened[I] := Trade.EntryBar;
    Closed[I] := Trade.ExitBar;
    Size[I] := Trade.Size;
    EntryPrice[I] := Trade.EntryPrice;
    ExitPrice[I] := Trade.ExitPrice;
    Fees[I] := Trade.EntryFees + Trade.ExitFees;
    Profit[I] := Trade.Profit;
    Return[I] := Trade.Return;
    IsOpen[I] := Trade.IsOpen;
  end;
  Result := Tables.TableCreate;
  Tables.TableAddStringColumn(Result, 'side', Sides);
  Tables.TableAddColumn(Result, 'size', Size);
  TableAddBars(Result, 'entry', Opened, Prices, DateCol);
  Tables.TableAddColumn(Result, 'entry_price', EntryPrice);
  TableAddBars(Result, 'exit', Closed, Prices, DateCol);
  Tables.TableAddColumn(Result, 'exit_price', ExitPrice);
  Tables.TableAddColumn(Result, 'fees', Fees);
  Tables.TableAddColumn(Result, 'profit', Profit);
  Tables.TableAddColumn(Result, 'return', Return);
  Tables.TableAddBoolColumn(Result, 'open', IsOpen);
end;

function TableTrades(const R: TBacktestResult): TTable;
begin
  Result := TableTrades(R, Tables.TableCreate, '');
end;

procedure TableAddBacktest(var T: TTable; const Prefix: string;
  const R: TBacktestResult);  { entry point }

  procedure Put(const Name: string; const Values: TDoubleArray);
  var
    C: TTableColumn;
  begin
    C := Default(TTableColumn);
    C.Name := Prefix + Name;
    C.Kind := tckFloat;
    C.Data := TTableColumnData(Values);
    Tables.TablePutColumn(T, C);
  end;

begin
  if Length(R.Value) <> Tables.TableRowCount(T) then
    raise EBacktestError.CreateFmt('the backtest has %d bars and the table ' +
      '%d rows', [Length(R.Value), Tables.TableRowCount(T)]);
  Put('shares', R.Shares);
  Put('cash', R.Cash);
  Put('value', R.Value);
  Put('returns', R.Returns);
  Put('drawdown', RiskMetrics.DrawdownSeries(R.Returns));
end;

function TableStats(const S: TBacktestStats; const Name: string): TTable;
begin
  Result := Tables.TableCreate;
  Tables.TableAddStringColumn(Result, 'measure', TTableStringData.Create(
    'total_return', 'hold_return', 'annual_return', 'annual_volatility',
    'sharpe', 'sortino', 'calmar', 'max_drawdown', 'trades', 'open_trades',
    'win_rate', 'profit_factor', 'expectancy', 'fees_paid', 'exposure'));
  Tables.TableAddColumn(Result, Name, TTableColumnData.Create(
    S.TotalReturn, S.HoldReturn, S.AnnualReturn, S.AnnualVolatility,
    S.Sharpe, S.Sortino, S.Calmar, S.MaxDrawdown, S.Trades, S.OpenTrades,
    S.WinRate, S.ProfitFactor, S.Expectancy, S.FeesPaid, S.Exposure));
end;

function TableDrawdowns(const R: TDoubleArray; const Prices: TTable;
  const DateCol: string; Count: Integer): TTable;
var
  Found: TDrawdownArray;
  Depths: TTableColumnData = nil;
  Peaks, Valleys, Recoveries: array of Integer;
  I: Integer;
begin
  Found := RiskMetrics.TopDrawdowns(R, Count);
  Peaks := nil;
  Valleys := nil;
  Recoveries := nil;
  SetLength(Depths, Length(Found));
  SetLength(Peaks, Length(Found));
  SetLength(Valleys, Length(Found));
  SetLength(Recoveries, Length(Found));
  for I := 0 to High(Found) do
  begin
    Depths[I] := Found[I].Depth;
    Peaks[I] := Found[I].Peak;
    Valleys[I] := Found[I].Valley;
    Recoveries[I] := Found[I].Recovery;
  end;
  Result := Tables.TableCreate;
  Tables.TableAddColumn(Result, 'drawdown', Depths);
  TableAddBars(Result, 'peak', Peaks, Prices, DateCol);
  TableAddBars(Result, 'valley', Valleys, Prices, DateCol);
  TableAddBars(Result, 'recovery', Recoveries, Prices, DateCol);
end;

function TableDrawdowns(const R: TDoubleArray; Count: Integer): TTable;
begin
  Result := TableDrawdowns(R, Tables.TableCreate, '', Count);
end;

function TableWalkForward(const Steps: TWalkSteps;
  const ParamNames: array of string; const Prices: TTable;
  const DateCol: string): TTable;
const
  cEnds: array[0..3] of string = ('train_start', 'train_end', 'test_start',
    'test_end');
var
  Bars: array[0..3] of array of Integer;
  Values: TTableColumnData;
  I, J: Integer;
begin
  for J := 0 to 3 do
  begin
    Bars[J] := nil;
    SetLength(Bars[J], Length(Steps));
  end;
  for I := 0 to High(Steps) do
  begin
    Bars[0][I] := Steps[I].Split.TrainFirst;
    Bars[1][I] := Steps[I].Split.TrainLast;
    Bars[2][I] := Steps[I].Split.TestFirst;
    Bars[3][I] := Steps[I].Split.TestLast;
  end;
  Result := Tables.TableCreate;
  for J := 0 to 3 do
    TableAddBars(Result, cEnds[J], Bars[J], Prices, DateCol);
  for J := 0 to High(ParamNames) + 2 do
  begin
    Values := nil;
    SetLength(Values, Length(Steps));
    for I := 0 to High(Steps) do
      if J = High(ParamNames) + 1 then
        Values[I] := Steps[I].TrainScore
      else if J = High(ParamNames) + 2 then
        Values[I] := Steps[I].TestScore
      else if J <= High(Steps[I].Params) then
        Values[I] := Steps[I].Params[J]
      else
        Values[I] := MathX.NaN;
    if J <= High(ParamNames) then
      Tables.TableAddColumn(Result, ParamNames[J], Values)
    else if J = High(ParamNames) + 1 then
      Tables.TableAddColumn(Result, 'train_score', Values)
    else
      Tables.TableAddColumn(Result, 'test_score', Values);
  end;
end;

function TableWalkForward(const Steps: TWalkSteps;
  const ParamNames: array of string): TTable;
begin
  Result := TableWalkForward(Steps, ParamNames, Tables.TableCreate, '');
end;

end.
