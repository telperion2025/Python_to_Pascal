unit PaperTrading;

{ PaperTrading - an account that trades on quotes as they come in, with
  play money: orders, positions, profits, the measures of performance and
  risk on the way, and alerts when a limit is crossed.

  Takes the place of the paper trading account at Interactive Brokers in
  chapters 10 to 13 of "Python for Algorithmic Trading Cookbook". Own code;
  it connects to nothing and sends no order anywhere. The quotes come from
  a file, a generator or a source of your own, one call of Tick for each:

    Account := TPaperAccount.Create(Names, Portfolio.PortfolioOptions(
      100000, Portfolio.PerShare(0.005, 1), NoSlippage));
    for I := 0 to High(Quotes) do
    begin
      Account.Tick(Quotes[I].Asset, Quotes[I].Tick);
      if Wanted(I) then
        Account.OrderTargetPercent(0, 0.1);
    end;

  The orders are those of the unit Portfolio: OrderValue, OrderPercent,
  OrderTarget, OrderTargetValue and OrderTargetPercent are the five order
  methods that chapter 12 adds, with a limit, a stop or both.

  How it works:
    - An order is filled by the next quotes of its asset, all at once:
      who buys pays the ask, who sells gets the bid. Slippage and
      commission are added as set in the options.
    - A limit or a stop is compared with the same side.
    - Positions are valued at the middle of bid and ask.
    - TakeSnapshot remembers the value of the account; the measures go by
      the returns from one snapshot to the next. So the caller decides how
      often: each minute, each hundred ticks.

  Differences from the book:
    - The returns are those of the value of the account. The book takes the
      percentage change of the profit so far, which has no meaning when the
      profit is near 0 or changes its sign.
    - Nothing sleeps or runs in a thread: snapshots and alerts happen when
      they are called for, by the time in the quotes.

  Goldens for the measures: src/portfolio_goldens.py checks RiskMetrics;
  here the tests compare with numbers worked out by hand. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Portfolio, Indicators;

type
  TDoubleArray = PyTypes.TDoubleArray;
  TStringArray = PyTypes.TStringArray;

  { The Tick of the book }
  TTick = record
    Time: TDateTime;
    Bid, Ask: Double;
    BidSize, AskSize: Double;
  end;
  TTicks = array of TTick;

  TRiskMeasure = (rmConditionalValueAtRisk,  { of the returns }
    rmConditionalMoneyAtRisk,                { the same in money }
    rmDrawdown,                              { from the highest value }
    rmValue,                                 { of the account }
    rmDailyProfit,                           { since StartDay }
    rmGrossLeverage);

  TPaperAccount = class;
  TPaperFillEvent = procedure(Account: TPaperAccount; const Fill: TFill)
    of object;
  { After an order was placed, cancelled or filled }
  TPaperOrderEvent = procedure(Account: TPaperAccount;
    const Order: TPortfolioOrder) of object;
  TPaperTickEvent = procedure(Account: TPaperAccount; Asset: Integer;
    const Tick: TTick) of object;
  TPaperAlertEvent = procedure(Account: TPaperAccount;
    Measure: TRiskMeasure; Value, Threshold: Double) of object;

  TPaperAccount = class(TPortfolioAccount)
  private
    type
      TWatch = record
        Measure: TRiskMeasure;
        Threshold: Double;
        Interval, Last: TDateTime;
        Raised: Boolean;
      end;
    var
    FTicks: TTicks;              { the last one of each asset }
    FTime: TDateTime;
    FTimes: array of TDateTime;  { of each tick }
    FSnapshots: TDoubleArray;
    FCountOfSnapshots: Integer;
    FDayValue: Double;
    FWatches: array of TWatch;
    FOnFill: TPaperFillEvent;
    FOnOrder: TPaperOrderEvent;
    FOnTick: TPaperTickEvent;
    FOnAlert: TPaperAlertEvent;
    procedure ReportFills(First: Integer);
    procedure CheckWatches;
  public
    constructor Create(const AssetNames: TStringArray;
      const AOptions: TPortfolioOptions;
      const Multipliers: TDoubleArray = nil);
    { A new quote. Raises when it is older than the last one, or when the
      ask is below the bid. }
    procedure Tick(Asset: Integer; const Quote: TTick);
    function LastTick(Asset: Integer): TTick;
    function Order(Asset: Integer; Shares: Double; Limit: Double = 0;
      Stop: Double = 0): Integer; override;
    procedure Cancel(OrderId: Integer); override;
    { When an order was placed or filled: TimeOf(Order.Bar) }
    function TimeOf(TickNumber: Integer): TDateTime;

    { ---- Performance on the way ---- }
    { Remembers the value of the account and looks at the alerts }
    procedure TakeSnapshot;
    { Profits of the day count from here on; the start counts too }
    procedure StartDay;
    function DailyProfit: Double;
    { From one snapshot to the next }
    function SnapshotReturns: TDoubleArray;
    { ep.cum_returns(returns, 1) }
    function CumulativeReturns: TDoubleArray;
    function MaxDrawdown: Double;
    { These are for one return, not for a year: the time between the
      snapshots is not known. NaN before the second return. }
    function Volatility: Double;
    function SharpeRatio: Double;
    function OmegaRatio: Double;
    { The mean of the worst 5 percent of the returns, and that times the
      value of the account }
    function ConditionalValueAtRisk: Double;
    function ConditionalMoneyAtRisk: Double;
    function Measure(Which: TRiskMeasure): Double;

    { ---- Alerts ---- }
    { watch_cvar: calls OnAlert at a snapshot at which the measure is below
      the threshold (rmGrossLeverage: above it), then again after Interval,
      a part of a day, as long as it lasts. 0: at each snapshot. }
    procedure Watch(Which: TRiskMeasure; Threshold: Double;
      Interval: TDateTime = 0);

    property SnapshotCount: Integer read FCountOfSnapshots;
    property Time: TDateTime read FTime;
    property OnAlert: TPaperAlertEvent read FOnAlert write FOnAlert;
    property OnFill: TPaperFillEvent read FOnFill write FOnFill;
    property OnOrder: TPaperOrderEvent read FOnOrder write FOnOrder;
    property OnTick: TPaperTickEvent read FOnTick write FOnTick;
  end;

const
  cRiskMeasureNames: array[TRiskMeasure] of string = (
    'conditional value at risk', 'conditional money at risk', 'drawdown',
    'value of the account', 'profit of the day', 'gross leverage');

function MakeTick(Time: TDateTime; Bid, Ask: Double; BidSize: Double = 0;
  AskSize: Double = 0): TTick;
function NoSlippage: TSlippage;
function MidPrice(const Tick: TTick): Double;
{ The text of an alert, for a mail with the units Email and Smtplib }
function AlertText(Measure: TRiskMeasure; Value, Threshold: Double): string;

{ Bars of the middle prices, Seconds long each, from the full minute on
  when 60. A time without a tick has no bar. Volume counts the ticks.
  Starts holds the time of the start of each bar. }
function BarsFromTicks(const Ticks: TTicks; Seconds: Integer;
  out Starts: TDoubleArray): TPriceBars;

implementation

uses
  Math, MathX, RiskMetrics;

function MakeTick(Time: TDateTime; Bid, Ask, BidSize,
  AskSize: Double): TTick;
begin
  Result.Time := Time;
  Result.Bid := Bid;
  Result.Ask := Ask;
  Result.BidSize := BidSize;
  Result.AskSize := AskSize;
end;

function NoSlippage: TSlippage;
begin
  Result := Default(TSlippage);
end;

function MidPrice(const Tick: TTick): Double;
begin
  Result := (Tick.Bid + Tick.Ask) / 2.0;
end;

function AlertText(Measure: TRiskMeasure; Value, Threshold: Double): string;
var
  Settings: TFormatSettings;
begin
  Settings := SysUtils.DefaultFormatSettings;
  Settings.DecimalSeparator := '.';
  Result := SysUtils.Format('Risk alert: %s (%.6g) crossed threshold (%.6g)',
    [cRiskMeasureNames[Measure], Value, Threshold], Settings);
end;

procedure CheckTick(const Tick: TTick);  { entry point }
begin
  if Math.IsNan(Tick.Bid) or Math.IsNan(Tick.Ask) or
    Math.IsInfinite(Tick.Bid) or Math.IsInfinite(Tick.Ask) then
    raise EPortfolioError.Create('a quote needs a bid and an ask');
  if (Tick.Bid <= 0.0) or (Tick.Ask < Tick.Bid) then
    raise EPortfolioError.CreateFmt('a bid of %g and an ask of %g make no ' +
      'quote', [Tick.Bid, Tick.Ask]);
end;

{ ---- TPaperAccount ---- }

constructor TPaperAccount.Create(const AssetNames: TStringArray;
  const AOptions: TPortfolioOptions; const Multipliers: TDoubleArray);
begin
  inherited Create(AssetNames, AOptions, Multipliers);
  SetLength(FTicks, Length(AssetNames));
  FDayValue := AOptions.InitCash;
end;

procedure TPaperAccount.ReportFills(First: Integer);
var
  I: Integer;
  Fill: TFill;
begin
  for I := First to FillCount - 1 do
  begin
    Fill := FillAt(I);
    if FOnFill <> nil then
      FOnFill(Self, Fill);
    if (FOnOrder <> nil) and (Fill.Order >= 0) then
      FOnOrder(Self, OrderAt(Fill.Order));
  end;
end;

procedure TPaperAccount.Tick(Asset: Integer; const Quote: TTick);
  { entry point }
var
  Before: Integer;
begin
  if (Asset < 0) or (Asset > High(FTicks)) then
    raise EPortfolioError.CreateFmt('there is no asset %d', [Asset]);
  CheckTick(Quote);
  if (FBar >= 0) and (Quote.Time < FTime) then
    raise EPortfolioError.Create('a quote is older than the one before');
  Inc(FBar);
  if FBar = Length(FTimes) then
    SetLength(FTimes, 2 * FBar + 256);
  FTimes[FBar] := Quote.Time;
  FTime := Quote.Time;
  FTicks[Asset] := Quote;
  if FOnTick <> nil then
    FOnTick(Self, Asset, Quote);
  Before := FillCount;
  Trade(Asset, Quote.Ask, Quote.Bid, -1.0);
  Mark(Asset, MidPrice(Quote));
  if FillCount > Before then
    ReportFills(Before);
end;

function TPaperAccount.LastTick(Asset: Integer): TTick;  { entry point }
begin
  if not CanTrade(Asset) then
    raise EPortfolioError.CreateFmt('%s has no quote yet', [Assets[Asset]]);
  Result := FTicks[Asset];
end;

function TPaperAccount.Order(Asset: Integer; Shares, Limit,
  Stop: Double): Integer;
begin
  Result := inherited Order(Asset, Shares, Limit, Stop);
  if (Result >= 0) and (FOnOrder <> nil) then
    FOnOrder(Self, OrderAt(Result));
end;

procedure TPaperAccount.Cancel(OrderId: Integer);
var
  WasOpen: Boolean;
begin
  WasOpen := OrderAt(OrderId).Status = osOpen;
  inherited Cancel(OrderId);
  if WasOpen and (FOnOrder <> nil) then
    FOnOrder(Self, OrderAt(OrderId));
end;

function TPaperAccount.TimeOf(TickNumber: Integer): TDateTime;  { entry point }
begin
  if TickNumber > FBar then
    raise EPortfolioError.CreateFmt('there is no tick %d', [TickNumber]);
  if TickNumber < 0 then
    Exit(0.0);                   { placed before the first quote }
  Result := FTimes[TickNumber];
end;

{ ---- Performance on the way ---- }

procedure TPaperAccount.TakeSnapshot;
begin
  if FCountOfSnapshots = Length(FSnapshots) then
    SetLength(FSnapshots, 2 * FCountOfSnapshots + 64);
  FSnapshots[FCountOfSnapshots] := Value;
  Inc(FCountOfSnapshots);
  CheckWatches;
end;

procedure TPaperAccount.StartDay;
begin
  FDayValue := Value;
end;

function TPaperAccount.DailyProfit: Double;
begin
  Result := Value - FDayValue;
end;

function TPaperAccount.SnapshotReturns: TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  if FCountOfSnapshots < 2 then
    Exit;
  SetLength(Result, FCountOfSnapshots - 1);
  for I := 0 to High(Result) do
    if FSnapshots[I] = 0.0 then
      Result[I] := MathX.NaN
    else
      Result[I] := FSnapshots[I + 1] / FSnapshots[I] - 1.0;
end;

function TPaperAccount.CumulativeReturns: TDoubleArray;
begin
  Result := RiskMetrics.CumReturns(SnapshotReturns, 1.0);
end;

function TPaperAccount.MaxDrawdown: Double;
begin
  Result := RiskMetrics.MaxDrawdown(SnapshotReturns);
end;

function TPaperAccount.Volatility: Double;
begin
  { over a year of one period }
  Result := RiskMetrics.AnnualVolatility(SnapshotReturns, 1.0);
end;

function TPaperAccount.SharpeRatio: Double;
begin
  Result := RiskMetrics.SharpeRatio(SnapshotReturns, 0.0, 1.0);
end;

function TPaperAccount.OmegaRatio: Double;
begin
  Result := RiskMetrics.OmegaRatio(SnapshotReturns, 0.0, 0.0, 1.0);
end;

function TPaperAccount.ConditionalValueAtRisk: Double;
begin
  Result := RiskMetrics.ConditionalValueAtRisk(SnapshotReturns);
end;

function TPaperAccount.ConditionalMoneyAtRisk: Double;
begin
  Result := ConditionalValueAtRisk * Value;
end;

function TPaperAccount.Measure(Which: TRiskMeasure): Double;
var
  Highest: Double;
  I: Integer;
begin
  Result := MathX.NaN;
  case Which of
    rmConditionalValueAtRisk: Result := ConditionalValueAtRisk;
    rmConditionalMoneyAtRisk: Result := ConditionalMoneyAtRisk;
    rmDrawdown:
      begin
        Highest := Value;
        for I := 0 to FCountOfSnapshots - 1 do
          Highest := Math.Max(Highest, FSnapshots[I]);
        if Highest > 0.0 then
          Result := Value / Highest - 1.0;
      end;
    rmValue: Result := Value;
    rmDailyProfit: Result := DailyProfit;
    rmGrossLeverage: Result := GrossLeverage;
  end;
end;

{ ---- Alerts ---- }

procedure TPaperAccount.Watch(Which: TRiskMeasure; Threshold: Double;
  Interval: TDateTime);  { entry point }
var
  W: TWatch;
begin
  if Math.IsNan(Threshold) then
    raise EPortfolioError.Create('an alert needs a threshold');
  W := Default(TWatch);
  W.Measure := Which;
  W.Threshold := Threshold;
  W.Interval := Interval;
  SetLength(FWatches, Length(FWatches) + 1);
  FWatches[High(FWatches)] := W;
end;

procedure TPaperAccount.CheckWatches;
var
  I: Integer;
  X: Double;
  Crossed: Boolean;
begin
  for I := 0 to High(FWatches) do
  begin
    X := Measure(FWatches[I].Measure);
    if Math.IsNan(X) then
      Continue;
    if FWatches[I].Measure = rmGrossLeverage then
      Crossed := X > FWatches[I].Threshold
    else
      Crossed := X < FWatches[I].Threshold;
    if not Crossed then
    begin
      FWatches[I].Raised := False;
      Continue;
    end;
    { half a second for the rounding of times }
    if FWatches[I].Raised and (FTime - FWatches[I].Last <
      FWatches[I].Interval - 0.5 / 86400.0) then
      Continue;
    FWatches[I].Raised := True;
    FWatches[I].Last := FTime;
    if FOnAlert <> nil then
      FOnAlert(Self, FWatches[I].Measure, X, FWatches[I].Threshold);
  end;
end;

{ ---- Bars ---- }

function BarsFromTicks(const Ticks: TTicks; Seconds: Integer;
  out Starts: TDoubleArray): TPriceBars;  { entry point }
var
  I, Count: Integer;
  Number, Last: Int64;
  Price: Double;
begin
  if Seconds < 1 then
    raise EPortfolioError.Create('a bar takes a second at least');
  Starts := nil;
  Result := Default(TPriceBars);
  SetLength(Starts, Length(Ticks));
  SetLength(Result.Open, Length(Ticks));
  SetLength(Result.High, Length(Ticks));
  SetLength(Result.Low, Length(Ticks));
  SetLength(Result.Close, Length(Ticks));
  SetLength(Result.Volume, Length(Ticks));
  Count := 0;
  Last := 0;
  for I := 0 to High(Ticks) do
  begin
    CheckTick(Ticks[I]);
    Price := MidPrice(Ticks[I]);
    { in milliseconds, so that a full second is in its own bar }
    Number := Round(Ticks[I].Time * 86400000.0) div (1000 * Int64(Seconds));
    if (Count > 0) and (Number < Last) then
      raise EPortfolioError.Create('a quote is older than the one before');
    if (Count = 0) or (Number <> Last) then
    begin
      Starts[Count] := Number * Seconds / 86400.0;
      Result.Open[Count] := Price;
      Result.High[Count] := Price;
      Result.Low[Count] := Price;
      Inc(Count);
      Last := Number;
    end;
    Result.High[Count - 1] := Math.Max(Result.High[Count - 1], Price);
    Result.Low[Count - 1] := Math.Min(Result.Low[Count - 1], Price);
    Result.Close[Count - 1] := Price;
    Result.Volume[Count - 1] := Result.Volume[Count - 1] + 1.0;
  end;
  SetLength(Starts, Count);
  SetLength(Result.Open, Count);
  SetLength(Result.High, Count);
  SetLength(Result.Low, Count);
  SetLength(Result.Close, Count);
  SetLength(Result.Volume, Count);
end;

end.
