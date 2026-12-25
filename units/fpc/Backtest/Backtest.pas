unit Backtest;

{ Backtest - simulates a trading strategy on past prices: from the signals
  to enter and to leave to orders, trades and the value of the account, and
  from there to the choice of parameters and walk-forward tests.

  What chapter 6 of "Python for Algorithmic Trading Cookbook" does with
  VectorBT. Own code, not translated; where VectorBT 1.2.3 has the same
  feature the numbers agree with it.

  How a simulation runs:
    - One asset. The account starts with InitCash and puts all of its cash
      into each position, or buys Size shares; parts of shares are allowed.
    - An entry while the position is open does nothing, nor does an exit
      without one, nor an entry and an exit on the same bar.
    - bdLong buys on an entry and sells on an exit. bdShort sells short on
      an entry and buys back on an exit. bdBoth is always in the market
      after the first signal: long from an entry, short from an exit.
    - A short position is at most as large as the free cash.
    - An order costs Fees times its value and FixedFees. Slippage makes
      the price worse by that part of it.
    - A position that is open at the end stays open; its trade counts with
      the last close.

  An order is filled at the close of the bar of its signal. A signal that
  is computed from that close would not be known in time, so shift it by a
  bar, or fill the order at the next open:

    Entries := Indicators.ShiftSignals(Entries);
    Exits := Indicators.ShiftSignals(Exits);
    R := Backtest.BacktestSignals(Bars.Close, Entries, Exits, Options,
      Bars.Open);

  Differences from VectorBT:
    - PeriodsPerYear is 252, the trading days; VectorBT takes 365 for
      daily bars.
    - A loss of all the money ends the simulation: the position is closed,
      Ruined is set and no more orders follow. VectorBT goes on with a
      negative value.
    - The short position of a given Size is limited by the cash too.
    - A position is always closed as a whole, even if the fees take more
      cash than there is.

  Not here: interest and the cost of borrowing shares. The unit Portfolio
  has several assets in one account, orders by weight and stop orders.

  Goldens: src/backtest_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Indicators;

type
  EBacktestError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;
  TSignalArray = Indicators.TSignalArray;
  TPriceBars = Indicators.TPriceBars;

  TBacktestDirection = (bdLong, bdShort, bdBoth);

  TBacktestOptions = record
    InitCash: Double;
    Fees: Double;                { 0.001 is 0.1 percent of each order }
    FixedFees: Double;           { for each order }
    Slippage: Double;            { 0.001 is 0.1 percent of the price }
    Size: Double;                { shares; 0 = all of the cash }
    Direction: TBacktestDirection;
    PeriodsPerYear: Double;
  end;

  TOrder = record
    Bar: Integer;
    Size: Double;                { below 0 for a sale }
    Price: Double;               { with slippage }
    Fees: Double;
  end;
  TOrderArray = array of TOrder;

  TTrade = record
    IsShort, IsOpen: Boolean;
    Size: Double;
    EntryBar, ExitBar: Integer;  { of an open trade: the last bar }
    EntryPrice, ExitPrice: Double;
    EntryFees, ExitFees: Double;
    Profit: Double;              { after fees }
    Return: Double;              { Profit over the value at the entry }
  end;
  TTradeArray = array of TTrade;

  TBacktestResult = record
    Options: TBacktestOptions;
    Close: TDoubleArray;
    { after each bar: shares (below 0 when short), cash, their value
      together, and its change since the bar before }
    Shares, Cash, Value, Returns: TDoubleArray;
    Orders: TOrderArray;
    Trades: TTradeArray;
    Ruined: Boolean;
  end;

  { WinRate, ProfitFactor and Expectancy are of the closed trades; NaN
    without any. ProfitFactor is infinite without a loss. }
  TBacktestStats = record
    TotalReturn, AnnualReturn, AnnualVolatility: Double;
    HoldReturn: Double;          { of buying on the first bar, no fees }
    Sharpe, Sortino, Calmar, MaxDrawdown: Double;
    Trades, OpenTrades: Integer;
    WinRate: Double;             { from 0 to 1 }
    ProfitFactor: Double;        { sum of the profits over the losses }
    Expectancy: Double;          { mean profit of a trade }
    FeesPaid: Double;
    Exposure: Double;            { part of the bars with a position }
  end;

  { Sets the signals of a strategy for given parameters }
  TStrategy = procedure(const Bars: TPriceBars; const Params: TDoubleArray;
    out Entries, Exits: TSignalArray);
  TParamGrid = array of TDoubleArray;    { a row for each combination }
  TBacktestMetric = (bmSharpe, bmSortino, bmCalmar, bmTotalReturn);

  TOptimizeResult = record
    Scores: TDoubleArray;        { one for each row of the grid }
    Best: Integer;               { the row; -1 when all scores are NaN }
  end;

  { Numbers of bars, both ends included }
  TWalkSplit = record
    TrainFirst, TrainLast, TestFirst, TestLast: Integer;
  end;
  TWalkSplits = array of TWalkSplit;
  TWalkStep = record
    Split: TWalkSplit;
    Params: TDoubleArray;        { the best ones of the training bars }
    TrainScore, TestScore: Double;
  end;
  TWalkSteps = array of TWalkStep;

{ ---- Simulation ---- }
function BacktestOptions(Fees: Double = 0;
  Direction: TBacktestDirection = bdLong;
  InitCash: Double = 100): TBacktestOptions;
{ vbt.Portfolio.from_signals(Close, Entries, Exits, price=Fill, ...); Fill
  nil is the close }
function BacktestSignals(const Close: TDoubleArray;
  const Entries, Exits: TSignalArray; const Options: TBacktestOptions;
  const Fill: TDoubleArray = nil): TBacktestResult;
{ vbt.Portfolio.from_holding: buys on the first bar }
function BacktestHold(const Close: TDoubleArray;
  const Options: TBacktestOptions): TBacktestResult;
{ The signals of a strategy, acted on as they come }
function BacktestStrategy(const Bars: TPriceBars; Strategy: TStrategy;
  const Params: TDoubleArray; const Options: TBacktestOptions):
  TBacktestResult;
{ pf.stats() }
function BacktestStats(const R: TBacktestResult): TBacktestStats;

{ ---- Strategies of the book ---- }
{ Params: the fast and the slow period. Enters when the fast average
  crosses above the slow one and leaves when it crosses below, on the bar
  of the crossing, as chapter 6 does. }
procedure MaCrossover(const Bars: TPriceBars; const Params: TDoubleArray;
  out Entries, Exits: TSignalArray);
{ Params: the period and the multiplier. Enters a bar after the trend has
  turned up and leaves a bar after it has turned down. }
procedure SuperTrendSignals(const Bars: TPriceBars;
  const Params: TDoubleArray; out Entries, Exits: TSignalArray);
{ Params: the period, the lower and the upper level. Enters when the RSI
  rises above the lower level and leaves when it falls below the upper.
  Not from the book. }
procedure RsiReversal(const Bars: TPriceBars; const Params: TDoubleArray;
  out Entries, Exits: TSignalArray);

{ ---- Choice of parameters ---- }
{ All pairs of the numbers First to Last with the smaller one in front, as
  vbt.MA.run_combs takes them }
function ParamPairs(First, Last: Integer; Step: Integer = 1): TParamGrid;
{ Each value of A with each of B }
function ParamProduct(const A, B: array of Double): TParamGrid;
{ Tries all rows of the grid. The highest score is the best one, of equal
  ones the first. }
function Optimize(const Bars: TPriceBars; Strategy: TStrategy;
  const Grid: TParamGrid; const Options: TBacktestOptions;
  Metric: TBacktestMetric = bmSharpe): TOptimizeResult;
{ prices.vbt.rolling_split(n=Count, window_len=WindowLen,
  set_lens=(TestLen,), left_to_right=False): Count windows spread evenly
  over the bars, each with TestLen bars for the test at its end }
function RollingSplits(BarCount, Count, WindowLen, TestLen: Integer):
  TWalkSplits;
{ Takes the best parameters of the training bars of each split and tries
  them on the test bars after them. The indicators start anew there, as in
  the book, so TestLen must be longer than their periods. }
function WalkForward(const Bars: TPriceBars; Strategy: TStrategy;
  const Grid: TParamGrid; const Splits: TWalkSplits;
  const Options: TBacktestOptions; Metric: TBacktestMetric = bmSharpe):
  TWalkSteps;

implementation

uses
  Math, MathX, RiskMetrics;

{ ---- Simulation ---- }

function BacktestOptions(Fees: Double; Direction: TBacktestDirection;
  InitCash: Double): TBacktestOptions;
begin
  { Size, FixedFees and Slippage stay 0: all of the cash, and no other costs }
  Result := Default(TBacktestOptions);
  Result.InitCash := InitCash;
  Result.Fees := Fees;
  Result.Direction := Direction;
  Result.PeriodsPerYear := 252;
end;

{ Refuses options with which the simulation would divide by 0 or earn money
  from its costs }
procedure CheckOptions(const O: TBacktestOptions);  { entry point }

  { One option: a finite number, not below 0, and above 0 if Positive }
  procedure Check(Value: Double; Positive: Boolean; const Name: string);
  begin
    if Math.IsNan(Value) or Math.IsInfinite(Value) or (Value < 0.0) or
      (Positive and (Value = 0.0)) then
      raise EBacktestError.Create(Name + ' has no valid value');
  end;

begin
  Check(O.InitCash, True, 'InitCash');
  Check(O.Fees, False, 'Fees');
  Check(O.FixedFees, False, 'FixedFees');
  Check(O.Slippage, False, 'Slippage');
  Check(O.Size, False, 'Size');
  Check(O.PeriodsPerYear, True, 'PeriodsPerYear');
  { With a slippage of 1 or more a sale would bring nothing at all }
  if O.Slippage >= 1.0 then
    raise EBacktestError.Create('Slippage must be below 1');
end;

{ Prices must be there for each bar and above 0. A gap must be filled by the
  caller, who knows how; to skip it here would hide it. }
procedure CheckPrices(const Prices: TDoubleArray; Count: Integer;
  const Name: string);  { entry point }
var
  I: Integer;
begin
  if Length(Prices) <> Count then
    raise EBacktestError.CreateFmt('%d prices to fill orders for %d bars',
      [Length(Prices), Count]);
  for I := 0 to High(Prices) do
  begin
    if Math.IsNan(Prices[I]) or Math.IsInfinite(Prices[I]) then
      raise EBacktestError.CreateFmt('%s price at bar %d is missing or ' +
        'infinite', [Name, I]);
    if Prices[I] <= 0.0 then
      raise EBacktestError.CreateFmt('%s price at bar %d is not above 0',
        [Name, I]);
  end;
end;

type
  { The state of the account while the simulation runs }
  TAccount = record
    Cash, Shares: Double;
    Trade: TTrade;               { the open one, when Shares <> 0 }
  end;

{ Ends the open trade at Price, with Fees as its part of the costs }
procedure FinishTrade(var A: TAccount; var R: TBacktestResult; Bar: Integer;
  Price, Fees: Double; StaysOpen: Boolean);
var
  Gain: Double;
begin
  A.Trade.ExitBar := Bar;
  A.Trade.ExitPrice := Price;
  A.Trade.ExitFees := Fees;
  A.Trade.IsOpen := StaysOpen;
  { Before the fees: the change of the price times the shares. Whoever has
    sold short earns when the price falls. }
  Gain := (Price - A.Trade.EntryPrice) * A.Trade.Size;
  if A.Trade.IsShort then
    Gain := -Gain;
  A.Trade.Profit := Gain - A.Trade.EntryFees - Fees;
  { In relation to the money that the position took at its start }
  A.Trade.Return := A.Trade.Profit / (A.Trade.EntryPrice * A.Trade.Size);
  { The trade is finished and goes into the list; the account keeps its copy
    only until the next one opens }
  SetLength(R.Trades, Length(R.Trades) + 1);
  R.Trades[High(R.Trades)] := A.Trade;
end;

{ One order that closes the open position, if any, and opens a new one with
  Side 1 (long) or -1 (short); Side 0 opens none }
procedure PlaceOrder(var A: TAccount; var R: TBacktestResult; Bar: Integer;
  Price: Double; Side: Integer);
var
  Way: Integer;
  Closing, Opening, Total, Most, Fees: Double;
  Order: TOrder;
begin
  { Way is the direction of the order, Side that of the position after it.
    They differ when a position is only closed: then Side is 0 and Way the
    opposite of the position. }
  Way := Side;                   { 1 = buy }
  if A.Shares > 0.0 then
    Way := -1
  else if A.Shares < 0.0 then
    Way := 1;
  { Slippage is always to the disadvantage: higher when buying, lower when
    selling }
  Price := Price * (1.0 + Way * R.Options.Slippage);
  { One order does both, closing the old position and opening the new one, so
    that its fixed fees are paid once }
  Closing := Abs(A.Shares);
  Opening := 0.0;
  if Side <> 0 then
  begin
    { what the cash allows, once the position is closed }
    { To buy: the cash must pay the price and the fees of all shares of the
      order. Those that close a short position come first; what is left over
      opens the new one. }
    if Side > 0 then
      Most := (A.Cash - R.Options.FixedFees) /
        (Price * (1.0 + R.Options.Fees)) - Closing
    else
      { To sell short: the cash there will be after the sale of the old
        position, and shares for no more than that }
      Most := (A.Cash + Closing * Price * (1.0 - R.Options.Fees) -
        R.Options.FixedFees) / (Price * (1.0 + R.Options.Fees));
    { Fees can take more than there is; then no position is opened }
    Opening := Math.Max(Most, 0.0);
    { A fixed Size is a wish that the cash can limit }
    if R.Options.Size > 0.0 then
      Opening := Math.Min(Opening, R.Options.Size);
  end;
  Total := Closing + Opening;
  if Total = 0.0 then
    Exit;
  { On the whole order, both parts of it }
  Fees := Total * Price * R.Options.Fees + R.Options.FixedFees;
  Order.Bar := Bar;
  Order.Size := Way * Total;
  Order.Price := Price;
  Order.Fees := Fees;
  { The order is noted before the trade it closes }
  SetLength(R.Orders, Length(R.Orders) + 1);
  R.Orders[High(R.Orders)] := Order;
  { The closed trade bears the part of the fees that belongs to its shares;
    the rest goes to the new trade below }
  if Closing > 0.0 then
    FinishTrade(A, R, Bar, Price, Fees * (Closing / Total), False);
  { Buying takes cash, selling brings it, the fees always go }
  A.Cash := A.Cash - Way * Total * Price - Fees;
  A.Shares := Side * Opening;
  if (Side > 0) and (R.Options.Size = 0.0) and (Opening > 0.0) then
    A.Cash := 0.0;               { all of it, without a rest of rounding }
  { Start the record of the new trade; FinishTrade fills in the rest }
  if Opening > 0.0 then
  begin
    A.Trade := Default(TTrade);
    A.Trade.IsShort := Side < 0;
    A.Trade.Size := Opening;
    A.Trade.EntryBar := Bar;
    A.Trade.EntryPrice := Price;
    A.Trade.EntryFees := Fees * (Opening / Total);
  end;
end;

function BacktestSignals(const Close: TDoubleArray;
  const Entries, Exits: TSignalArray; const Options: TBacktestOptions;
  const Fill: TDoubleArray): TBacktestResult;  { entry point }
var
  Account: TAccount;
  I, Count, Now, Wanted: Integer;
  Value, Before, Price: Double;
begin
  { All checks come first, so that nothing is computed from half of the data }
  CheckOptions(Options);
  Count := Length(Close);
  CheckPrices(Close, Count, 'the closing');
  if Fill <> nil then
    CheckPrices(Fill, Count, 'the filling');
  if (Length(Entries) <> Count) or (Length(Exits) <> Count) then
    raise EBacktestError.CreateFmt('%d prices, but %d entries and %d exits',
      [Count, Length(Entries), Length(Exits)]);
  Result := Default(TBacktestResult);
  Result.Options := Options;
  { The series is shared, not copied: dynamic arrays count their references }
  Result.Close := Close;
  SetLength(Result.Shares, Count);
  SetLength(Result.Cash, Count);
  SetLength(Result.Value, Count);
  SetLength(Result.Returns, Count);
  Account := Default(TAccount);
  Account.Cash := Options.InitCash;
  { The value after the bar before; the return of the first bar is measured
    from the cash paid in }
  Before := Options.InitCash;
  for I := 0 to Count - 1 do
  begin
    { The positions are 1 (long), 0 (none) and -1 (short): Now is the one
      there is, Wanted the one after this bar }
    Now := Math.Sign(Account.Shares);
    Wanted := Now;
    { Both signals or neither: nothing changes }
    if Entries[I] <> Exits[I] then
      case Options.Direction of
        { Exactly one of the signals is set here. For bdLong and bdShort an
          entry gives the position and an exit gives 0. }
        bdLong: Wanted := Ord(Entries[I]);
        bdShort: Wanted := -Ord(Entries[I]);
        { 1 for an entry, -1 for an exit: always one side or the other }
        bdBoth: Wanted := Ord(Entries[I]) - Ord(Exits[I]);
      end;
    { The same position again needs no order: an entry while it is open does
      nothing }
    if (Wanted <> Now) and not Result.Ruined then
    begin
      Price := Close[I];
      { The next open, for instance, instead of the close of this bar }
      if Fill <> nil then
        Price := Fill[I];
      PlaceOrder(Account, Result, I, Price, Wanted);
    end;
    { Valued at the close, whatever price the order had. Shares are below 0
      when short, and so count as a debt. }
    Value := Account.Cash + Account.Shares * Close[I];
    { A short position can lose more than everything. Close it at this price,
      so that the loss stays what it is now. }
    if (Value <= 0.0) and not Result.Ruined then
    begin
      Result.Ruined := True;
      if Account.Shares <> 0.0 then
        { No fees: this is not an order but the end of the account }
        FinishTrade(Account, Result, I, Close[I], 0.0, False);
      Account.Shares := 0.0;
      Account.Cash := Value;
    end;
    Result.Shares[I] := Account.Shares;
    Result.Cash[I] := Account.Cash;
    Result.Value[I] := Value;
    { After the ruin the value stays as it is and the returns are 0 }
    if Before > 0.0 then
      Result.Returns[I] := (Value - Before) / Before
    else
      Result.Returns[I] := 0.0;
    Before := Value;
  end;
  { The position at the end is valued at the last close and marked as open; no
    order is made up for it }
  if Account.Shares <> 0.0 then
    FinishTrade(Account, Result, Count - 1, Close[Count - 1], 0.0, True);
end;

function BacktestHold(const Close: TDoubleArray;
  const Options: TBacktestOptions): TBacktestResult;
var
  Entries, Exits: TSignalArray;
begin
  Entries := nil;
  Exits := nil;
  SetLength(Entries, Length(Close));
  SetLength(Exits, Length(Close));
  { A single entry on the first bar and never an exit. Without any bars there
    is nothing to buy. }
  if Entries <> nil then
    Entries[0] := True;
  Result := BacktestSignals(Close, Entries, Exits, Options);
end;

function BacktestStrategy(const Bars: TPriceBars; Strategy: TStrategy;
  const Params: TDoubleArray; const Options: TBacktestOptions):
  TBacktestResult;
var
  Entries, Exits: TSignalArray;
begin
  { The strategy sees the prices and gives the signals; it knows nothing about
    cash or costs }
  Strategy(Bars, Params, Entries, Exits);
  Result := BacktestSignals(Bars.Close, Entries, Exits, Options);
end;

function BacktestStats(const R: TBacktestResult): TBacktestStats;
var
  I, Closed, Wins, Held: Integer;
  Gains, Losses: Double;
begin
  Result := Default(TBacktestStats);
  { These three stay NaN without any bars }
  Result.TotalReturn := MathX.NaN;
  Result.HoldReturn := MathX.NaN;
  Result.Exposure := MathX.NaN;
  Held := 0;
  for I := 0 to High(R.Shares) do
    { Bars at whose end there was a position }
    Inc(Held, Ord(R.Shares[I] <> 0.0));
  if Length(R.Value) > 0 then
  begin
    { From the money paid in to the last value }
    Result.TotalReturn := R.Value[High(R.Value)] / R.Options.InitCash - 1.0;
    { What the price itself did in that time, as a comparison }
    Result.HoldReturn := R.Close[High(R.Close)] / R.Close[0] - 1.0;
    Result.Exposure := Held / Length(R.Shares);
  end;
  { The measures of risk come from the returns of the bars, not from the
    trades }
  Result.AnnualReturn := RiskMetrics.AnnualReturn(R.Returns,
    R.Options.PeriodsPerYear);
  Result.AnnualVolatility := RiskMetrics.AnnualVolatility(R.Returns,
    R.Options.PeriodsPerYear);
  Result.Sharpe := RiskMetrics.SharpeRatio(R.Returns, 0,
    R.Options.PeriodsPerYear);
  Result.Sortino := RiskMetrics.SortinoRatio(R.Returns, 0,
    R.Options.PeriodsPerYear);
  Result.Calmar := RiskMetrics.CalmarRatio(R.Returns,
    R.Options.PeriodsPerYear);
  Result.MaxDrawdown := RiskMetrics.MaxDrawdown(R.Returns);
  { Default has set the sum to 0 }
  for I := 0 to High(R.Orders) do
    Result.FeesPaid := Result.FeesPaid + R.Orders[I].Fees;
  Wins := 0;
  Gains := 0.0;
  Losses := 0.0;
  Result.Trades := Length(R.Trades);
  for I := 0 to High(R.Trades) do
    { An open trade has no result yet, so it counts neither as won nor as lost
      }
    if R.Trades[I].IsOpen then
      Inc(Result.OpenTrades)
    { A trade that ends at exactly 0 counts with the losses, but adds nothing
      to them }
    else if R.Trades[I].Profit > 0.0 then
    begin
      Inc(Wins);
      Gains := Gains + R.Trades[I].Profit;
    end
    else
      { The losses are summed up as a number above 0 }
      Losses := Losses - R.Trades[I].Profit;
  Closed := Result.Trades - Result.OpenTrades;
  Result.WinRate := MathX.NaN;
  Result.ProfitFactor := MathX.NaN;
  Result.Expectancy := MathX.NaN;
  { Means need one closed trade at least }
  if Closed > 0 then
  begin
    Result.WinRate := Wins / Closed;
    Result.Expectancy := (Gains - Losses) / Closed;
  end;
  { Without a loss the factor is infinite, and without a profit too it stays
    NaN }
  if Losses > 0.0 then
    Result.ProfitFactor := Gains / Losses
  else if Gains > 0.0 then
    Result.ProfitFactor := Math.Infinity;
end;

{ ---- Strategies of the book ---- }

procedure CheckParams(const Params: TDoubleArray; Count: Integer;
  const Name: string);  { entry point }
begin
  { The parameters come as a plain list of numbers, so at least their count is
    checked }
  if Length(Params) <> Count then
    raise EBacktestError.CreateFmt('%s takes %d parameters, not %d',
      [Name, Count, Length(Params)]);
end;

procedure MaCrossover(const Bars: TPriceBars; const Params: TDoubleArray;
  out Entries, Exits: TSignalArray);
var
  Fast, Slow: TDoubleArray;
begin
  CheckParams(Params, 2, 'MaCrossover');
  { Parameters are Double for all strategies; a period is a whole number }
  Fast := Indicators.Sma(Bars.Close, Round(Params[0]));
  Slow := Indicators.Sma(Bars.Close, Round(Params[1]));
  Entries := Indicators.CrossedAbove(Fast, Slow);
  Exits := Indicators.CrossedBelow(Fast, Slow);
end;

procedure SuperTrendSignals(const Bars: TPriceBars;
  const Params: TDoubleArray; out Entries, Exits: TSignalArray);
var
  R: TSuperTrendResult;
begin
  CheckParams(Params, 2, 'SuperTrendSignals');
  R := Indicators.SuperTrend(Bars.High, Bars.Low, Bars.Close,
    Round(Params[0]), Params[1]);
  { Long holds a value while the trend is up and NaN else, so HasValue gives
    True on each bar of the trend. The shift by a bar uses the signal only
    once it is known. }
  Entries := Indicators.ShiftSignals(Indicators.HasValue(R.Long));
  Exits := Indicators.ShiftSignals(Indicators.HasValue(R.Short));
end;

procedure RsiReversal(const Bars: TPriceBars; const Params: TDoubleArray;
  out Entries, Exits: TSignalArray);
var
  R: TDoubleArray;
begin
  CheckParams(Params, 3, 'RsiReversal');
  R := Indicators.Rsi(Bars.Close, Round(Params[0]));
  { Back above the lower level: the fall is over. Back below the upper one:
    the rise is. }
  Entries := Indicators.CrossedAbove(R, Params[1]);
  Exits := Indicators.CrossedBelow(R, Params[2]);
end;

{ ---- Choice of parameters ---- }

function ParamPairs(First, Last, Step: Integer): TParamGrid;
  { entry point }
var
  A, B, Count: Integer;
begin
  if Step < 1 then
    { With a Step of 0 the loops would never end }
    raise EBacktestError.Create('Step must be at least 1');
  Result := nil;
  Count := 0;
  A := First;
  { A is the smaller number of the pair; B starts behind it, so no pair comes
    twice }
  while A <= Last do
  begin
    B := A + Step;
    while B <= Last do
    begin
      { Grows in steps, as the number of pairs is not known beforehand }
      if Count = Length(Result) then
        SetLength(Result, 2 * Count + 16);
      SetLength(Result[Count], 2);
      Result[Count][0] := A;
      Result[Count][1] := B;
      Inc(Count);
      Inc(B, Step);
    end;
    Inc(A, Step);
  end;
  { Cut to the pairs that were found }
  SetLength(Result, Count);
end;

function ParamProduct(const A, B: array of Double): TParamGrid;
var
  I, J, K: Integer;
begin
  Result := nil;
  { The second length is that of each row: a pair }
  SetLength(Result, Length(A) * Length(B), 2);
  K := 0;
  for I := 0 to High(A) do
    for J := 0 to High(B) do
    begin
      Result[K][0] := A[I];
      Result[K][1] := B[J];
      Inc(K);
    end;
end;

{ The number by which two results are compared }
function Score(const R: TBacktestResult; Metric: TBacktestMetric): Double;
var
  Years: Double;
begin
  Years := R.Options.PeriodsPerYear;
  { For all of these measures a higher number is better }
  Result := MathX.NaN;
  case Metric of
    bmSharpe: Result := RiskMetrics.SharpeRatio(R.Returns, 0, Years);
    bmSortino: Result := RiskMetrics.SortinoRatio(R.Returns, 0, Years);
    bmCalmar: Result := RiskMetrics.CalmarRatio(R.Returns, Years);
    bmTotalReturn: Result := RiskMetrics.TotalReturn(R.Returns);
  end;
end;

function Optimize(const Bars: TPriceBars; Strategy: TStrategy;
  const Grid: TParamGrid; const Options: TBacktestOptions;
  Metric: TBacktestMetric): TOptimizeResult;  { entry point }
var
  I: Integer;
begin
  if Length(Grid) = 0 then
    raise EBacktestError.Create('no parameters to try');
  Result.Scores := nil;
  SetLength(Result.Scores, Length(Grid));
  Result.Best := -1;
  for I := 0 to High(Grid) do
  begin
    { A whole simulation for each row of the grid }
    Result.Scores[I] := Score(BacktestStrategy(Bars, Strategy, Grid[I],
      Options), Metric);
    { No result, for instance no trade at all: such a row can not win. NaN
      must be sorted out before the comparisons, where it raises an exception.
      }
    if Math.IsNan(Result.Scores[I]) then
      Continue;
    if Result.Best < 0 then
      Result.Best := I
    { Only a higher score replaces the best one, so the first of equal ones
      stays }
    else if Result.Scores[I] > Result.Scores[Result.Best] then
      Result.Best := I;
  end;
end;

function RollingSplits(BarCount, Count, WindowLen, TestLen: Integer):
  TWalkSplits;  { entry point }
var
  I, First: Integer;
begin
  { Both parts need one bar at least }
  if (TestLen < 1) or (TestLen >= WindowLen) then
    raise EBacktestError.Create('TestLen must be from 1 to WindowLen - 1');
  { There are BarCount - WindowLen + 1 places where a window can start }
  if (Count < 1) or (Count > BarCount - WindowLen + 1) then
    raise EBacktestError.CreateFmt('no %d different windows of %d bars in ' +
      '%d bars', [Count, WindowLen, BarCount]);
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
  begin
    First := 0;
    if Count > 1 then
      { The first window starts at bar 0 and the last one ends at the last
        bar; the others lie evenly between them and may overlap }
      First := Round(I * ((BarCount - WindowLen) / (Count - 1)));
    { The test follows directly on the training and shares no bar with it }
    Result[I].TrainFirst := First;
    Result[I].TrainLast := First + WindowLen - TestLen - 1;
    Result[I].TestFirst := First + WindowLen - TestLen;
    Result[I].TestLast := First + WindowLen - 1;
  end;
end;

function WalkForward(const Bars: TPriceBars; Strategy: TStrategy;
  const Grid: TParamGrid; const Splits: TWalkSplits;
  const Options: TBacktestOptions; Metric: TBacktestMetric): TWalkSteps;
var
  I: Integer;
  S: TWalkSplit;
  Found: TOptimizeResult;
begin
  Result := nil;
  SetLength(Result, Length(Splits));
  for I := 0 to High(Splits) do
  begin
    S := Splits[I];
    Result[I].Split := S;
    { NaN remains when no row of the grid gives a score }
    Result[I].TrainScore := MathX.NaN;
    Result[I].TestScore := MathX.NaN;
    { Only the training bars take part in the choice, so the test bars are new
      to the parameters }
    Found := Optimize(Indicators.SliceBars(Bars, S.TrainFirst, S.TrainLast),
      Strategy, Grid, Options, Metric);
    { Nothing to test }
    if Found.Best < 0 then
      Continue;
    { A copy, so that the caller can change it without changing the grid }
    Result[I].Params := Copy(Grid[Found.Best]);
    Result[I].TrainScore := Found.Scores[Found.Best];
    { The same measure on the bars that the choice has not seen }
    Result[I].TestScore := Score(BacktestStrategy(Indicators.SliceBars(Bars,
      S.TestFirst, S.TestLast), Strategy, Grid[Found.Best], Options),
      Metric);
  end;
end;

end.
