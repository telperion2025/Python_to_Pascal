program trading_demo;

{ Indicators and backtests with Indicators, Backtest, RiskMetrics and their
  tables: a made-up share over two years of trading days, its moving
  averages, RSI and MACD, the crossover strategy against holding the share,
  the worst losses on the way, and a walk-forward test of the choice of the
  averages, as in chapters 6 and 9 of "Python for Algorithmic Trading
  Cookbook". Every step names its Python counterpart. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, RandomX, Tables, TablesText, TablesTime, StatsModels,
  Indicators, TablesIndicators, RiskMetrics, Backtest, TablesBacktest;

const
  { two years of trading days }
  cDays = 504;

{ A random walk whose direction changes slowly, in place of
  vbt.YFData.download }
function MadeUpPrices: TTable;
var
  Open, High, Low, Close, Volume: TTableColumnData;
  State: TRandomState;
  Last, Drift: Double;
  I: Integer;
begin
  RandomX.SeedInt(State, 7);
  Open := nil;
  High := nil;
  Low := nil;
  Close := nil;
  Volume := nil;
  SetLength(Open, cDays);
  SetLength(High, cDays);
  SetLength(Low, cDays);
  SetLength(Close, cDays);
  SetLength(Volume, cDays);
  Last := 100.0;
  for I := 0 to cDays - 1 do
  begin
    { the direction goes up and down in waves of 120 days }
    Drift := 0.0005 + 0.004 * Sin(2 * Pi * I / 120);
    { opens near the last close }
    Open[I] := Math.RoundTo(Last * Exp(RandomX.Gauss(State, 0, 0.003)), -2);
    Close[I] := Math.RoundTo(Open[I] * Exp(RandomX.Gauss(State, Drift,
      0.012)), -2);
    { the highest price is never below the open and the close, the lowest
      never above }
    High[I] := Math.RoundTo(Math.Max(Open[I], Close[I]) *
      Exp(Abs(RandomX.Gauss(State, 0, 0.005))), -2);
    Low[I] := Math.RoundTo(Math.Min(Open[I], Close[I]) *
      Exp(-Abs(RandomX.Gauss(State, 0, 0.005))), -2);
    Volume[I] := 1000 * RandomX.RandInt(State, 500, 3000);
    Last := Close[I];
  end;
  { B: business days }
  Result := TablesTime.TableDateRange('date', '2023-01-02', cDays, 'B');
  Tables.TableAddColumn(Result, 'open', Open);
  Tables.TableAddColumn(Result, 'high', High);
  Tables.TableAddColumn(Result, 'low', Low);
  Tables.TableAddColumn(Result, 'close', Close);
  Tables.TableAddColumn(Result, 'volume', Volume);
end;

{ df.round(Digits) }
function Rounded(const T: TTable; Digits: Integer): TTable;
var
  C: TTableColumn;
  Name: string;
  I: Integer;
begin
  { T itself stays as it is, because each column is copied }
  Result := T;
  for Name in Tables.TableColumnNames(T) do
  begin
    C := Tables.TableColumnOf(T, Name);
    if C.Kind <> tckFloat then
      Continue;
    C.Data := Copy(C.Data);
    for I := 0 to High(C.Data) do
      { missing values stay missing }
      if not (Math.IsNan(C.Data[I]) or Math.IsInfinite(C.Data[I])) then
        C.Data[I] := Math.RoundTo(C.Data[I], -Digits);
    Tables.TablePutColumn(Result, C);
  end;
end;

var
  Data, Stats: TTable;
  Bars: TPriceBars;
  Entries, Exits: TSignalArray;
  Options: TBacktestOptions;
  Crossover, Hold: TBacktestResult;
  Steps: TWalkSteps;
  Train, Test: TDoubleArray;
  T: TTestResult;
  I, Count: Integer;
begin
  Data := MadeUpPrices;
  { talib.SMA(close, 10), talib.RSI(close, 14), talib.MACD(close) ... }
  { the prices are found by their names in the table }
  TablesIndicators.TableAddIndicator(Data, 'sma10', ikSma, 10, []);
  TablesIndicators.TableAddIndicator(Data, 'sma30', ikSma, 30, []);
  TablesIndicators.TableAddIndicator(Data, 'rsi', ikRsi, 14, []);
  TablesIndicators.TableAddIndicator(Data, 'atr', ikAtr, 14, []);
  TablesIndicators.TableAddMacd(Data, '', []);
  WriteLn('the last days with their indicators');
  WriteLn(TablesText.TableToText(Rounded(Tables.TableTail(
    Tables.TableSelectColumns(Data, ['date', 'close', 'sma10', 'sma30',
    { the last five rows }
    'rsi', 'atr', 'macd', 'signal']), 5), 2)));

  { entries = fast_ma.ma_crossed_above(slow_ma), exits the opposite; an
    average is known at the close, so the order waits for the next open }
  Bars := TablesIndicators.TableBars(Data);
  Backtest.MaCrossover(Bars, TDoubleArray.Create(10, 30), Entries, Exits);
  { one day later: the crossing is only known when the day is over }
  Entries := Indicators.ShiftSignals(Entries);
  Exits := Indicators.ShiftSignals(Exits);
  { vbt.Portfolio.from_signals(close, entries, exits, price=open,
    fees=0.001, init_cash=10000) }
  { a commission of a tenth of a percent }
  Options := Backtest.BacktestOptions(0.001, bdLong, 10000);
  { the orders are filled at the open }
  Crossover := Backtest.BacktestSignals(Bars.Close, Entries, Exits, Options,
    Bars.Open);
  { vbt.Portfolio.from_holding(...) }
  Hold := Backtest.BacktestHold(Bars.Close, Options);

  WriteLn('trades of the crossover of 10 and 30 days');
  WriteLn(TablesText.TableToText(Rounded(Tables.TableSelectColumns(
    TablesBacktest.TableTrades(Crossover, Data, 'date'), ['entry',
    'entry_price', 'exit', 'exit_price', 'profit', 'return', 'open']), 3)));
  { both results side by side }
  Stats := Tables.TableMerge(TablesBacktest.TableStats(
    Backtest.BacktestStats(Crossover), 'crossover'),
    TablesBacktest.TableStats(Backtest.BacktestStats(Hold), 'hold'),
    ['measure'], jkLeft);
  WriteLn('the crossover against holding the share');
  WriteLn(TablesText.TableToText(Rounded(Stats, 3)));

  { pf.plotting.show_worst_drawdown_periods(returns, top=3) }
  WriteLn('the worst losses of the crossover');
  WriteLn(TablesText.TableToText(Rounded(TablesBacktest.TableDrawdowns(
    Crossover.Returns, Data, 'date', 3), 3)));

  { prices.vbt.rolling_split(...), then the best averages of each training
    period on the test period after it }
  { for the search also falling prices may be used }
  Options.Direction := bdBoth;
  { all pairs of 5, 10 ... 30 days; five periods of 250 days, the last 80 of
    each for the test }
  Steps := Backtest.WalkForward(Bars, @Backtest.MaCrossover,
    Backtest.ParamPairs(5, 30, 5), Backtest.RollingSplits(cDays, 5, 250,
    80), Options);
  WriteLn('walk-forward test, scores are Sharpe ratios');
  WriteLn(TablesText.TableToText(Rounded(TablesBacktest.TableWalkForward(
    Steps, ['fast', 'slow'], Data, 'date'), 2)));
  { stats.ttest_ind(a=test, b=train, alternative='greater') }
  Train := nil;
  Test := nil;
  SetLength(Train, Length(Steps));
  SetLength(Test, Length(Steps));
  Count := 0;
  for I := 0 to High(Steps) do
    { a test period without a trade has no score }
    if not Math.IsNan(Steps[I].TestScore) then
    begin
      Train[Count] := Steps[I].TrainScore;
      Test[Count] := Steps[I].TestScore;
      Inc(Count);
    end;
  SetLength(Train, Count);
  SetLength(Test, Count);
  { are the scores of the tests higher than those of the training, as by
    chance they would not be }
  T := StatsModels.TTestInd(Test, Train, True, altGreater);
  WriteLn('test above training: t = ', T.Statistic:0:2, ', p = ',
    T.PValue:0:3);
end.
