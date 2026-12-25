program test_PaperTrading;

{ Console test runner for PaperTrading, RelativeValue and TradeStore.
  The signals of the crack spread and the bars are compared with
  papertrading_goldens.inc, recorded from pandas by
  src/papertrading_goldens.py; the account, its alerts and its database
  with numbers worked out by hand.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, TestKit, PyTypes, Tables, Indicators, RiskMetrics,
  Portfolio, PaperTrading, RelativeValue, TradeStore;

{$I papertrading_goldens.inc}

type
  TAction = procedure;

  TListener = class
    Alerts: Integer;
    Last: string;
    Orders, Fills: Integer;
    procedure Alert(Account: TPaperAccount; Measure: TRiskMeasure;
      Value, Threshold: Double);
    procedure Order(Account: TPaperAccount; const Order: TPortfolioOrder);
    procedure Fill(Account: TPaperAccount; const Fill: TFill);
  end;

procedure TListener.Alert(Account: TPaperAccount; Measure: TRiskMeasure;
  Value, Threshold: Double);
begin
  Inc(Alerts);
  Last := PaperTrading.AlertText(Measure, Value, Threshold);
end;

procedure TListener.Order(Account: TPaperAccount;
  const Order: TPortfolioOrder);
begin
  Inc(Orders);
end;

procedure TListener.Fill(Account: TPaperAccount; const Fill: TFill);
begin
  Inc(Fills);
end;

function Near(A, B: Double; Tol: Double = 1e-9): Boolean;
begin
  if Math.IsNan(A) or Math.IsNan(B) then
    Exit(Math.IsNan(A) and Math.IsNan(B));
  Result := Abs(A - B) <= Tol * Math.Max(1.0, Abs(B));
end;

function NewAccount(const Commission: TCommission): TPaperAccount;
begin
  Result := TPaperAccount.Create(TStringArray.Create('PSX', 'OPT'),
    Portfolio.PortfolioOptions(10000, Commission, PaperTrading.NoSlippage),
    TDoubleArray.Create(1, 100));
end;

{ Seconds after half past nine }
function At(Seconds: Integer): TDateTime;
begin
  Result := EncodeDate(2024, 3, 1) + (34200 + Seconds) / 86400.0;
end;

procedure Send(Account: TPaperAccount; Asset, Seconds: Integer; Bid,
  Ask: Double);
begin
  Account.Tick(Asset, PaperTrading.MakeTick(At(Seconds), Bid, Ask, 5, 7));
end;

procedure RunCrack;
var
  Columns: array[0..7] of TDoubleArray;
  Spread, Ranks, Signal, Other: TDoubleArray;
  Holdings: PyTypes.TIntArray;
  I, K, Changes: Integer;
begin
  for K := 0 to 7 do
  begin
    Columns[K] := nil;
    SetLength(Columns[K], Length(CrackRows));
    for I := 0 to High(CrackRows) do
      Columns[K][I] := CrackRows[I][K];
  end;
  Spread := RelativeValue.CrackSpread(Columns[0], Columns[1], Columns[2]);
  Ranks := RelativeValue.RollingPercentRank(Columns[4], CrackWindow);
  Other := RelativeValue.RollingPercentRank(Columns[3], CrackWindow);
  Signal := RelativeValue.RankSpreadSignal(Columns[3], Columns[4],
    CrackWindow);
  for I := 0 to High(CrackRows) do
    TestKit.Check(Near(Spread[I], CrackRows[I][4]) and
      Near(Ranks[I], CrackRows[I][5]) and Near(Other[I], CrackRows[I][6])
      and Near(Signal[I], CrackRows[I][7], 1e-7),
      Format('crack spread, row %d: %g for %g', [I, Signal[I],
      CrackRows[I][7]]));
  Holdings := RelativeValue.HoldingsOf(Signal, 1.5);
  Changes := 0;
  for I := 1 to High(Holdings) do
    if Holdings[I] <> Holdings[I - 1] then
    begin
      Inc(Changes);
      if Holdings[I] = 1 then
        TestKit.Check(Signal[I] <= -1.5, 'bought at a low signal')
      else if Holdings[I] = -1 then
        TestKit.Check(Signal[I] >= 1.5, 'sold at a high signal')
      else
        TestKit.Check(Signal[I] * Holdings[I - 1] >= 0, 'closed at 0');
    end;
  TestKit.Check(Changes > 4, 'the strategy trades');
  TestKit.CheckInt(1, RelativeValue.NextHolding(-0.5, 1), 'long is kept');
  TestKit.CheckInt(-1, RelativeValue.NextHolding(Math.NaN, -1),
    'no signal');
end;

procedure RunBars;
var
  Ticks: TTicks = nil;
  Bars: TPriceBars;
  Starts: TDoubleArray;
  I: Integer;
begin
  SetLength(Ticks, Length(TickRows));
  for I := 0 to High(Ticks) do
    Ticks[I] := PaperTrading.MakeTick(TickRows[I][0] / 86400.0,
      TickRows[I][1], TickRows[I][2]);
  Bars := PaperTrading.BarsFromTicks(Ticks, 60, Starts);
  TestKit.CheckInt(Length(BarRows), Length(Starts), 'bars');
  for I := 0 to Math.Min(High(BarRows), High(Starts)) do
    TestKit.Check(Near(Starts[I] * 86400.0, BarRows[I][0]) and
      Near(Bars.Open[I], BarRows[I][1]) and
      Near(Bars.High[I], BarRows[I][2]) and
      Near(Bars.Low[I], BarRows[I][3]) and
      Near(Bars.Close[I], BarRows[I][4]) and
      (Bars.Volume[I] = BarRows[I][5]), Format('bar %d', [I]));
end;

procedure RunAccount;
var
  Account: TPaperAccount;
  Listener: TListener;
  Id: Integer;
begin
  Listener := TListener.Create;
  Account := NewAccount(Portfolio.PerShare(0.005, 1));
  try
    Account.OnOrder := @Listener.Order;
    Account.OnFill := @Listener.Fill;
    Send(Account, 0, 0, 99, 101);
    { half of 10000 at the middle of 100 }
    Id := Account.OrderTargetPercent(0, 0.5);
    TestKit.CheckInt(50, Account.OrderAt(Id).Amount, 'shares wanted');
    Send(Account, 1, 1, 2, 2.2);
    TestKit.Check(Account.HasOpenOrders(0), 'waits for its own asset');
    Send(Account, 0, 2, 100, 102);
    { bought at the ask: 50 * 102 and a dollar; worth 50 * 101 }
    TestKit.Check(Near(Account.Cash, 10000 - 5100 - 1) and
      Near(Account.Value, 9949), 'bought at the ask');
    TestKit.Check(Near(Account.UnrealizedProfit, -51), 'open profit');
    TestKit.Check(Near(Account.TimeOf(Account.FillAt(0).Bar), At(2)) and
      Near(Account.TimeOf(Account.OrderAt(Id).Bar), At(0)), 'times');
    { a stop below: the bid has to reach it }
    Id := Account.OrderTarget(0, 0, 0, 98);
    Send(Account, 0, 3, 98.5, 99);
    TestKit.Check(Account.HasOpenOrders(0), 'the stop is not reached');
    Send(Account, 0, 4, 97.5, 98);
    TestKit.Check(not Account.HasOpenOrders(0) and
      Near(Account.FillAt(1).Price, 97.5), 'sold at the bid');
    TestKit.Check(Near(Account.RealizedProfit, -50 * 4.5 - 2),
      'closed profit');
    { a limit: the ask has to come down to it }
    Id := Account.Order(1, 2, 2.05);
    Send(Account, 1, 5, 2.0, 2.1);
    TestKit.Check(Account.HasOpenOrders(1), 'the limit is not reached');
    Account.Cancel(Id);
    Account.Cancel(Id);
    Id := Account.Order(1, 2, 2.15);
    Send(Account, 1, 6, 2.0, 2.1);
    { two contracts for a hundred shares }
    TestKit.Check(Near(Account.PositionValue(1), 410) and
      Near(Account.FillAt(2).Price, 2.1), 'contracts');
    TestKit.CheckInt(3, Listener.Fills, 'fills reported');
    { four placed, one cancelled, three filled }
    TestKit.CheckInt(8, Listener.Orders, 'orders reported');
    TestKit.Check(Near(PaperTrading.MidPrice(Account.LastTick(1)), 2.05),
      'last tick');
  finally
    Account.Free;
    Listener.Free;
  end;
end;

procedure RunMeasures;
var
  Account: TPaperAccount;
  Listener: TListener;
  I: Integer;
  Returns: TDoubleArray;
  Mean, Squares, Prices: Double;
const
  { the middle price of a hundred shares held from the first one on }
  cPrices: array[0..5] of Double = (10, 11, 10, 9, 9.5, 12);
begin
  Listener := TListener.Create;
  Account := NewAccount(Portfolio.PerTrade(0));
  try
    Account.OnAlert := @Listener.Alert;
    Account.Order(0, 1000);
    Account.Watch(rmConditionalMoneyAtRisk, -900, 2 / 86400);
    Account.Watch(rmGrossLeverage, 1.5);
    TestKit.Check(Math.IsNan(Account.Volatility), 'no volatility yet');
    for I := 0 to 5 do
    begin
      Send(Account, 0, I, cPrices[I], cPrices[I]);
      if I = 0 then
        Account.StartDay;
      Account.TakeSnapshot;
      case I of
        1, 2: TestKit.CheckInt(I - 1, Listener.Alerts, 'alerts');
        { two seconds have to go by }
        3: TestKit.CheckInt(1, Listener.Alerts, 'no alert so soon');
        4: TestKit.CheckInt(2, Listener.Alerts, 'alert again');
      end;
    end;
    { all of the money in shares: the returns are those of the price }
    Returns := Account.SnapshotReturns;
    Mean := 0;
    Prices := 0;
    for I := 0 to High(Returns) do
    begin
      Mean := Mean + Returns[I] / 5;
      Prices := Prices + Abs(Returns[I] - (cPrices[I + 1] / cPrices[I] -
        1));
    end;
    TestKit.Check((Length(Returns) = 5) and (Prices < 1e-12), 'returns');
    Squares := 0;
    for I := 0 to High(Returns) do
      Squares := Squares + Sqr(Returns[I] - Mean) / 4;
    TestKit.Check(Near(Account.Volatility, Sqrt(Squares)), 'volatility');
    TestKit.Check(Near(Account.SharpeRatio, Mean / Sqrt(Squares)),
      'Sharpe ratio');
    TestKit.Check(Near(Account.CumulativeReturns[4], 1.2), 'cumulative');
    TestKit.Check(Near(Account.MaxDrawdown, 9 / 11 - 1), 'drawdown');
    TestKit.Check(Near(Account.OmegaRatio, (0.1 + 0.5 / 9 + 2.5 / 9.5) /
      (1 / 11 + 0.1)), 'Omega ratio');
    TestKit.Check(Near(Account.ConditionalValueAtRisk, -0.1) and
      Near(Account.ConditionalMoneyAtRisk, -1200), 'value at risk');
    TestKit.Check(Near(Account.DailyProfit, 2000), 'profit of the day');
    TestKit.Check(Near(Account.Measure(rmDrawdown), 0) and
      Near(Account.Measure(rmGrossLeverage), 1), 'measures now');
    TestKit.CheckStr('Risk alert: drawdown (-0.25) crossed threshold ' +
      '(-0.2)', PaperTrading.AlertText(rmDrawdown, -0.25, -0.2), 'text');
    TestKit.CheckInt(6, Account.SnapshotCount, 'snapshots');
  finally
    Account.Free;
    Listener.Free;
  end;
end;

procedure RunStore;
var
  Account: TPaperAccount;
  Store: TTradeStore;
  T: TTable;
begin
  Store := TTradeStore.Create(':memory:');
  Account := NewAccount(Portfolio.PerTrade(1));
  try
    Store.Attach(Account);
    Send(Account, 0, 0, 99, 101);
    Account.Order(0, 10);
    Account.Order(0, -5, 200, 0);
    Send(Account, 0, 2, 100, 102);
    Account.CancelAll(0);
    T := Store.Read('bid_ask_data');
    TestKit.Check((Tables.TableRowCount(T) = 2) and
      (Tables.TableCellText(T, 1, 'timestamp') = '2024-03-01 09:30:02') and
      Near(Tables.TableGet(T, 1, 'ask_size'), 7), 'quotes');
    T := Store.Read('open_orders');
    TestKit.Check((Tables.TableRowCount(T) = 4) and
      (Tables.TableGetString(T, 1, 'order_type') = 'LMT') and
      (Tables.TableGetString(T, 1, 'action') = 'SELL') and
      Tables.TableIsMissing(T, 0, 'limit_price') and
      (Tables.TableGetString(T, 2, 'status') = 'filled') and
      (Tables.TableGetString(T, 3, 'status') = 'cancelled'), 'orders');
    T := Store.Read('trades');
    TestKit.Check((Tables.TableRowCount(T) = 1) and
      Near(Tables.TableGet(T, 0, 'price'), 102) and
      Near(Tables.TableGet(T, 0, 'placed_price'), 100) and
      (Tables.TableCellText(T, 0, 'placed') = '2024-03-01 09:30:00') and
      (Tables.TableGetInt(T, 0, 'quantity') = 10) and
      Near(Tables.TableGet(T, 0, 'commission'), 1), 'trades');
  finally
    Account.Free;
    Store.Free;
  end;
end;

{ ---- Errors ---- }

procedure Try3(Bid, Ask: Double; Seconds: Integer);
var
  Account: TPaperAccount;
begin
  Account := NewAccount(Portfolio.PerTrade(1));
  try
    Send(Account, 0, 5, 1, 1);
    Send(Account, 0, Seconds, Bid, Ask);
  finally
    Account.Free;
  end;
end;

procedure Crossed;
begin
  Try3(2, 1, 6);
end;

procedure TooOld;
begin
  Try3(1, 1, 4);
end;

procedure NoQuote;
begin
  Try3(Math.NaN, 1, 6);
end;

procedure NoBar;
var
  Starts: TDoubleArray;
begin
  PaperTrading.BarsFromTicks(nil, 0, Starts);
end;

procedure BadThreshold;
begin
  RelativeValue.NextHolding(1, 0, 0);
end;

procedure BadWindow;
begin
  RelativeValue.RollingPercentRank(nil, 0);
end;

procedure UnequalLengths;
begin
  RelativeValue.CrackSpread(TDoubleArray.Create(1), nil, nil);
end;

procedure Raises(Action: TAction; Kind: ExceptClass; const What: string);
begin
  try
    Action();
    TestKit.Check(False, What + ' should raise');
  except
    on X: Exception do
      TestKit.Check(X is Kind, What + ' raised ' + X.ClassName);
  end;
end;

begin
  RunCrack;
  RunBars;
  RunAccount;
  RunMeasures;
  RunStore;
  Raises(@Crossed, EPortfolioError, 'an ask below the bid');
  Raises(@TooOld, EPortfolioError, 'an old quote');
  Raises(@NoQuote, EPortfolioError, 'a quote without a bid');
  Raises(@NoBar, EPortfolioError, 'bars of no length');
  Raises(@BadThreshold, ERelativeValueError, 'a threshold of 0');
  Raises(@BadWindow, ERelativeValueError, 'a window of 0');
  Raises(@UnequalLengths, ERelativeValueError, 'unequal lengths');
  if TestKit.TestFinish > 0 then
    Halt(1);
end.
