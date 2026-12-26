program papertrading_demo;

{ Options and a simulated account, as in chapters 10 to 13 of "Python for
  Algorithmic Trading Cookbook" with the units Options, PaperTrading,
  RelativeValue, TradeStore and TablesSql. An iron condor and its Greeks;
  a refiner's share traded against the crack spread on made-up quotes, with
  a limit on the risk; and the trades read back from the database. No
  broker is involved: the account lives in this program.
  Every step names its Python counterpart. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, RandomX, PyTypes, Tables, TablesText, TablesSql, Options,
  Portfolio, PaperTrading, RelativeValue, TradeStore;

const
  cQuotes = 400;                 { one a minute }
  { the signal looks at so many quotes }
  cWindow = 30;

type
  { counts the alerts and prints the first }
  TReporter = class
    Alerts: Integer;
    procedure Alert(Account: TPaperAccount; Measure: TRiskMeasure; Value,
      Threshold: Double);
  end;

procedure TReporter.Alert(Account: TPaperAccount; Measure: TRiskMeasure;
  Value, Threshold: Double);
begin
  Inc(Alerts);
  { the others would say the same }
  if Alerts = 1 then
    WriteLn(FormatDateTime('hh":"nn', Account.Time), ' ',
      cRiskMeasureNames[Measure], ' below ', Threshold:0:0);
end;

{ bs(flag, S, K, t, r, sigma), the Greeks and the position }
{ sells the put and the call near the price and buys those further out, which
  limits the loss }
procedure IronCondor;
const
  { long put, short put, short call, long call }
  cStrikes: array[0..3] of Double = (85, 95, 105, 115);
  cYears = 45 / 365;
  cRate = 0.04;
  cVolatility = 0.25;
var
  Premiums: array[0..3] of Double;
  Legs: TLegs;
  Limits: TPayoffLimits;
  Greeks: TGreeks;
  Kind: TOptionKind;
  I: Integer;
begin
  WriteLn('an iron condor on a share at 100');
  for I := 0 to 3 do
  begin
    Kind := okPut;
    { the upper two are calls }
    if I > 1 then
      Kind := okCall;
    Premiums[I] := Options.OptionPrice(Kind, 100, cStrikes[I], cYears,
      cRate, cVolatility);
  end;
  Legs := Options.ShortIronCondor(cStrikes, Premiums);
  Limits := Options.PayoffLimits(Legs);
  { a position that brings money has a negative cost }
  WriteLn('  received', -Options.PositionCost(Legs):8:3);
  WriteLn('  most    ', Limits.MaxProfit:8:3);
  WriteLn('  least   ', Limits.MaxLoss:8:3);
  { between these two prices the position earns something }
  WriteLn('  pays from ', Limits.BreakEvens[0]:0:2, ' to ',
    Limits.BreakEvens[1]:0:2);
  Greeks := Options.PositionGreeks(Legs, 100, cYears, cRate, cVolatility);
  WriteLn('  delta ', Greeks.Delta:0:4, ', gamma ', Greeks.Gamma:0:4,
    ', theta ', Greeks.Theta:0:4, ', vega ', Greeks.Vega:0:4);
  { the price that was made with 0.25 gives 0.25 again }
  WriteLn('  implied volatility of the short put ',
    Options.ImpliedVolatility(okPut, Premiums[1], 100, 95, cYears,
    cRate):0:4);
end;

{ trades one share when it has moved away from what it should follow }
procedure RefinerAgainstCrackSpread;
var
  Oil, Gasoline, Heating, Refiner, Crack, Signal: TDoubleArray;
  State: TRandomState;
  Account: TPaperAccount;
  Store: TTradeStore;
  Reporter: TReporter;
  I, Holding, Next: Integer;
  Base: Double;
begin
  { quotes: the refiner follows the crack spread, with moods of its own }
  RandomX.SeedInt(State, 21);
  SetLength(Oil, cQuotes);
  SetLength(Gasoline, cQuotes);
  SetLength(Heating, cQuotes);
  SetLength(Refiner, cQuotes);
  Base := 0;
  for I := 0 to cQuotes - 1 do
  begin
    { the common walk of all four }
    Base := Base + RandomX.Gauss(State, 0, 0.05);
    Oil[I] := 75 + 0.2 * Base;
    Gasoline[I] := 92 + Base;
    Heating[I] := 104 + 0.7 * Base + RandomX.Gauss(State, 0, 0.02);
    { the sine is the mood: it goes away and comes back }
    Refiner[I] := Math.RoundTo(140 + 0.8 * Base + 0.5 * Sin(I / 14) +
      RandomX.Gauss(State, 0, 0.03), -2);
  end;
  { what a refinery earns: gasoline and heating oil less crude oil }
  Crack := RelativeValue.CrackSpread(Heating, Gasoline, Oil);
  { how far the rank of the share is from that of the spread }
  Signal := RelativeValue.RankSpreadSignal(Refiner, Crack, cWindow);

  WriteLn;
  WriteLn('a refiner against the crack spread');
  Reporter := TReporter.Create;
  Store := TTradeStore.Create(':memory:');
  { an account with one share, 100000 in cash and a commission for each share;
    orders are filled without slippage }
  Account := TPaperAccount.Create(TStringArray.Create('REFINER'),
    Portfolio.PortfolioOptions(100000, Portfolio.PerShare(0.005, 1),
    PaperTrading.NoSlippage));
  try
    { every quote, order and trade goes to the database }
    Store.Attach(Account);
    { app.watch_cvar(threshold, interval) in a thread }
    Account.OnAlert := @Reporter.Alert;
    { at most once in an hour }
    Account.Watch(rmConditionalMoneyAtRisk, -60, 1 / 24);
    Holding := 0;
    { one quote a minute from half past nine }
    for I := 0 to cQuotes - 1 do
    begin
      { one cent between what is bid and what is asked }
      Account.Tick(0, PaperTrading.MakeTick(EncodeDate(2024, 3, 1) +
        EncodeTime(9, 30, 0, 0) + I / 1440, Refiner[I] - 0.01, Refiner[I] +
        0.01, 300, 200));
      { the profit of the day counts from here }
      if I = 0 then
        Account.StartDay;
      Account.TakeSnapshot;
      { 1 long, -1 short, 0 nothing }
      Next := RelativeValue.NextHolding(Signal[I], Holding, 1.8);
      { order_target_percent(contract, market, percent) }
      { an order only when something changes: nine tenths of the account }
      if Next <> Holding then
        Account.OrderTargetPercent(0, 0.9 * Next);
      Holding := Next;
    end;
    WriteLn('profit of the day ', Account.DailyProfit:0:2);
    WriteLn('largest drawdown  ', Account.MaxDrawdown * 100:0:3, '%');
    WriteLn('alerts            ', Reporter.Alerts);
    WriteLn;
    WriteLn('the first trades');
    { pd.read_sql('SELECT ... FROM trades', connection) }
    { the table knows when an order was placed and at which price it was
      filled }
    WriteLn(TablesText.TableToText(TablesSql.TableReadSql(Store.Connection,
      'SELECT time(timestamp) AS time, action, quantity, price, ' +
      'round(placed_price, 2) AS placed_price, ' +
      'round(price - placed_price, 2) AS slippage FROM trades LIMIT 6',
      [])));
    WriteLn(TablesText.TableToText(TablesSql.TableReadSql(Store.Connection,
      'SELECT action, count(*) AS trades, sum(quantity) AS shares ' +
      'FROM trades GROUP BY action', [])));
  finally
    { the account writes into the store, so it goes first }
    Account.Free;
    Store.Free;
    Reporter.Free;
  end;
end;

begin
  IronCondor;
  RefinerAgainstCrackSpread;
end.
