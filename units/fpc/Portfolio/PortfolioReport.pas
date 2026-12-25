unit PortfolioReport;

{ PortfolioReport - what a portfolio held, how much of it was borrowed, how
  often it was turned over, and what each round trip of buying and selling
  earned; the returns of each week, month, quarter and year, and of the
  crises of the past.

  What chapter 9 of "Python for Algorithmic Trading Cookbook" does with
  Pyfolio. Own code, not translated; the numbers agree with
  pyfolio-reloaded 0.10.3 and empyrical-reloaded 0.7.3. The measures of the
  returns alone, such as the Sharpe ratio and the drawdowns, are in
  RiskMetrics (units/fpc/Backtest).

  Most functions take the outcome of a simulation (unit Portfolio) and
  return a value for each bar. Days is the date of each bar.

  A round trip is a purchase and the sale that ends it, or the other way
  round for a short position. When the lots were bought at different
  prices, the first one is sold first. Each fill that reduces a position
  makes one round trip, which can end several lots.

  Differences from Pyfolio:
    - A round trip lasts a number of bars; with Days take the difference of
      the dates.
    - The value of the account is cash plus positions, so there is no
      column for the cash.
    - A sector without a number is Unknown and counts as a sector of its
      own.
    - Profits of round trips are before commissions, as in Pyfolio.
    - Bootstrap draws other samples, since the random numbers differ.

  Goldens: src/portfolio_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Factors, MarketCalendar, Portfolio;

type
  TDoubleArray = PyTypes.TDoubleArray;
  TIntArray = PyTypes.TIntArray;
  TPanel = Factors.TPanel;
  TDayArray = MarketCalendar.TDayArray;

  { The parts of the account, 1 being all of its value; Shorts is below 0 }
  TExposure = record
    Longs, Shorts, Net, Gross: TDoubleArray;
  end;

  { For each bar the largest and the median long and short position, as
    parts of the account; NaN without one }
  TConcentration = record
    MaxLong, MedianLong, MedianShort, MaxShort: TDoubleArray;
  end;

  TTopPosition = record
    Asset: Integer;
    Part: Double;                { of the account, at its most extreme }
  end;
  TTopPositions = array of TTopPosition;
  TTopKind = (tpLong, tpShort, tpBoth);

  TTurnoverBase = (tbPositions, tbValue);

  TReturnSpan = (rsWeek, rsMonth, rsQuarter, rsYear);
  TSpanReturn = record
    Year: Integer;               { of rsWeek: the ISO year }
    Number: Integer;             { of the week, month or quarter; 0 }
    Return: Double;
  end;
  TSpanReturns = array of TSpanReturn;

  TRoundTrip = record
    Asset: Integer;
    IsLong: Boolean;
    OpenBar, CloseBar: Integer;
    Profit: Double;
    Return: Double;              { over the money put in }
    AccountReturn: Double;       { over the value of the account }
  end;
  TRoundTrips = array of TRoundTrip;

  { NaN where there is no such trade }
  TRoundTripStats = record
    Count, Winning, Losing, Even: Integer;
    PercentProfitable: Double;   { from 0 to 1, as in Pyfolio }
    TotalProfit, GrossProfit, GrossLoss, ProfitFactor: Double;
    AvgProfit, AvgWinning, AvgLosing, WinLossRatio: Double;
    LargestWinning, LargestLosing: Double;
    { AccountReturn }
    AvgReturn, AvgWinningReturn, AvgLosingReturn: Double;
    MedianReturn, MedianWinningReturn, MedianLosingReturn: Double;
    BestReturn, WorstReturn: Double;
    { bars }
    AvgDuration, MedianDuration: Double;
    LongestDuration, ShortestDuration: Integer;
  end;
  TTripFilter = (tfAll, tfLong, tfShort);

  TMarketPeriod = record
    Name: string;
    First, Last: Integer;        { yyyymmdd }
  end;

  { pf.timeseries.perf_stats; NaN where the input for it was not given }
  TPerformance = record
    AnnualReturn, CumulativeReturn, AnnualVolatility, Sharpe, Calmar,
    Stability, MaxDrawdown, Omega, Sortino, Skew, Kurtosis, TailRatio,
    DailyValueAtRisk, GrossLeverage, DailyTurnover, Alpha, Beta: Double;
  end;
  TPerformanceField = (pfAnnualReturn, pfCumulativeReturn,
    pfAnnualVolatility, pfSharpe, pfCalmar, pfStability, pfMaxDrawdown,
    pfOmega, pfSortino, pfSkew, pfKurtosis, pfTailRatio,
    pfDailyValueAtRisk, pfGrossLeverage, pfDailyTurnover, pfAlpha, pfBeta);

const
  { pyfolio.interesting_periods }
  cMarketPeriods: array[0..19] of TMarketPeriod = (
    (Name: 'Dotcom'; First: 20000310; Last: 20000910),
    (Name: 'Lehman'; First: 20080801; Last: 20081001),
    (Name: '9/11'; First: 20010911; Last: 20011011),
    (Name: 'US downgrade/European Debt Crisis'; First: 20110805;
      Last: 20110905),
    (Name: 'Fukushima'; First: 20110316; Last: 20110416),
    (Name: 'US Housing'; First: 20030108; Last: 20030208),
    (Name: 'EZB IR Event'; First: 20120910; Last: 20121010),
    (Name: 'Aug07'; First: 20070801; Last: 20070901),
    (Name: 'Mar08'; First: 20080301; Last: 20080401),
    (Name: 'Sept08'; First: 20080901; Last: 20081001),
    (Name: '2009Q1'; First: 20090101; Last: 20090301),
    (Name: '2009Q2'; First: 20090301; Last: 20090601),
    (Name: 'Flash Crash'; First: 20100505; Last: 20100510),
    (Name: 'Apr14'; First: 20140401; Last: 20140501),
    (Name: 'Oct14'; First: 20141001; Last: 20141101),
    (Name: 'Fall2015'; First: 20150815; Last: 20150930),
    (Name: 'Low Volatility Bull Market'; First: 20050101; Last: 20070801),
    (Name: 'GFC Crash'; First: 20070801; Last: 20090401),
    (Name: 'Recovery'; First: 20090401; Last: 20130101),
    (Name: 'New Normal'; First: 20130101; Last: 20180921));
  cPerformanceNames: array[TPerformanceField] of string = (
    'Annual return', 'Cumulative returns', 'Annual volatility',
    'Sharpe ratio', 'Calmar ratio', 'Stability', 'Max drawdown',
    'Omega ratio', 'Sortino ratio', 'Skew', 'Kurtosis', 'Tail ratio',
    'Daily value at risk', 'Gross leverage', 'Daily turnover', 'Alpha',
    'Beta');

{ ---- Holdings ---- }
{ plot_exposures and plot_gross_leverage }
function Exposure(const R: TPortfolioResult): TExposure;
{ plot_holdings and plot_long_short_holdings: the number of positions }
function CountHoldings(const R: TPortfolioResult;
  Kind: TTopKind = tpBoth): TIntArray;
{ pf.pos.get_percent_alloc: [Asset][Bar] }
function PercentAllocation(const R: TPortfolioResult): TPanel;
{ pf.pos.get_top_long_short_abs }
function TopPositions(const R: TPortfolioResult; Kind: TTopKind = tpBoth;
  Count: Integer = 10): TTopPositions;
{ pf.pos.get_max_median_position_concentration }
function Concentration(const R: TPortfolioResult): TConcentration;
{ pf.pos.get_sector_exposures: the money in each of the sectors. SectorOf
  holds the number of the sector of each asset, from 0 on, or -1 when it is
  unknown; that is the last series of the result, Result[SectorCount]. }
function SectorExposure(const R: TPortfolioResult;
  const SectorOf: TIntArray; SectorCount: Integer): TPanel;

{ ---- Costs ---- }
{ The money traded on each bar }
function TradedValue(const R: TPortfolioResult): TDoubleArray;
{ pf.txn.get_turnover: over the mean of the positions of this bar and the
  one before, or over the value of the account }
function Turnover(const R: TPortfolioResult;
  Base: TTurnoverBase = tbPositions): TDoubleArray;
{ pf.txn.adjust_returns_for_slippage: the returns if each dollar traded
  had cost that many basis points more. plot_slippage_sweep and
  plot_slippage_sensitivity repeat this for several of them. }
function ReturnsAfterSlippage(const R: TPortfolioResult;
  BasisPoints: Double): TDoubleArray;
{ pf.capacity.apply_slippage_penalty, for plot_capacity_sweep: the returns
  with InitCash as the money at the start instead of R's, when each trade
  moves the price by Impact times the square of its part of the volume }
function ReturnsAtCapital(const R: TPortfolioResult;
  const Market: TMarketData; InitCash: Double;
  Impact: Double = 0.1): TDoubleArray;

{ ---- Returns over time ---- }
{ ep.aggregate_returns }
function ReturnsBySpan(const Returns: TDoubleArray; const Days: TDayArray;
  Span: TReturnSpan): TSpanReturns;
{ extract_interesting_date_ranges: the first and the last bar of a time,
  both days included. False when no bar is in it. }
function FindBars(const Days: TDayArray; First, Last: TDateTime;
  out FirstBar, LastBar: Integer): Boolean; overload;
function FindBars(const Days: TDayArray; const Period: TMarketPeriod;
  out FirstBar, LastBar: Integer): Boolean; overload;

{ ---- Performance ---- }
{ pf.timeseries.perf_stats. Benchmark nil: no alpha and beta. }
function Performance(const Returns: TDoubleArray;
  const Benchmark: TDoubleArray = nil): TPerformance; overload;
{ With the leverage and the turnover too }
function Performance(const R: TPortfolioResult;
  const Benchmark: TDoubleArray = nil): TPerformance; overload;
{ The bars from First to Last only: show_perf_stats(live_start_date=)
  shows the bars before a day, those from it on, and all }
function Performance(const R: TPortfolioResult; First, Last: Integer;
  const Benchmark: TDoubleArray = nil): TPerformance; overload;
function PerformanceValue(const P: TPerformance;
  Field: TPerformanceField): Double;
{ perf_stats_bootstrap: the measure for Count samples of the returns, each
  drawn at random with repetition; plot_perf_stats shows their spread }
function Bootstrap(const Returns, Benchmark: TDoubleArray;
  Field: TPerformanceField; Count: Integer = 1000;
  Seed: Int64 = 1): TDoubleArray;

{ ---- Round trips ---- }
{ pf.round_trips.extract_round_trips(transactions, portfolio_value=).
  WithOpen ends the positions that are left at the last bar with its price,
  as add_closing_transactions does. In the order of the assets. }
function RoundTrips(const R: TPortfolioResult;
  WithOpen: Boolean = False): TRoundTrips;
{ Those of one asset, or of a sector }
function TripsOfAsset(const Trips: TRoundTrips; Asset: Integer):
  TRoundTrips;
function TripsOfSector(const Trips: TRoundTrips; const SectorOf: TIntArray;
  Sector: Integer): TRoundTrips;
{ gen_round_trip_stats }
function RoundTripStats(const Trips: TRoundTrips;
  Filter: TTripFilter = tfAll): TRoundTripStats;

implementation

uses
  Math, MathX, RandomX, StatsModels, RiskMetrics;

{ ---- Helpers ---- }

procedure CheckDays(const Days: TDayArray; Count: Integer);  { entry point }
begin
  { The routines that work with dates need one for each bar }
  if Length(Days) <> Count then
    raise EPortfolioError.CreateFmt('%d days for %d bars', [Length(Days),
      Count]);
end;

{ A over B; NaN when B is 0 }
function Quotient(A, B: Double): Double;
begin
  if B = 0.0 then
    Exit(MathX.NaN);
  Result := A / B;
end;

{ The mean and, below, the median of an empty list are NaN: there is just
  nothing to show }
function MeanOf(const X: TDoubleArray): Double;
begin
  if Length(X) = 0 then
    Exit(MathX.NaN);
  Result := StatsModels.StatsMean(X);
end;

function MedianOf(const X: TDoubleArray): Double;
begin
  if Length(X) = 0 then
    Exit(MathX.NaN);
  Result := StatsModels.StatsMedian(X);
end;

{ Lengthens the list by one; the lists in this unit are short }
procedure Append(var X: TDoubleArray; Value: Double);
begin
  SetLength(X, Length(X) + 1);
  X[High(X)] := Value;
end;

function NewValues(Count: Integer): TDoubleArray;
begin
  Result := nil;
  SetLength(Result, Count);
end;

{ ---- Holdings ---- }

function Exposure(const R: TPortfolioResult): TExposure;
var
  I, J: Integer;
begin
  Result.Longs := NewValues(Length(R.Value));
  Result.Shorts := NewValues(Length(R.Value));
  Result.Net := NewValues(Length(R.Value));
  Result.Gross := NewValues(Length(R.Value));
  for J := 0 to High(R.Value) do
  begin
    for I := 0 to High(R.Holdings) do
      { Holdings of short positions are below 0 }
      if R.Holdings[I][J] > 0.0 then
        Result.Longs[J] := Result.Longs[J] + R.Holdings[I][J]
      else
        Result.Shorts[J] := Result.Shorts[J] + R.Holdings[I][J];
    { As parts of the account, whose value counts the cash too }
    Result.Longs[J] := Quotient(Result.Longs[J], R.Value[J]);
    Result.Shorts[J] := Quotient(Result.Shorts[J], R.Value[J]);
    { Longs and shorts cancel out in the net and add up in the gross exposure;
      Shorts is below 0 }
    Result.Net[J] := Result.Longs[J] + Result.Shorts[J];
    Result.Gross[J] := Result.Longs[J] - Result.Shorts[J];
  end;
end;

function CountHoldings(const R: TPortfolioResult; Kind: TTopKind): TIntArray;
var
  I, J: Integer;
begin
  Result := nil;
  SetLength(Result, Length(R.Value));
  for I := 0 to High(R.Holdings) do
    for J := 0 to High(R.Value) do
      { Long positions unless only short ones are asked for, and the other way
        round. A holding of 0 counts for neither. }
      if ((R.Holdings[I][J] > 0.0) and (Kind <> tpShort)) or
        ((R.Holdings[I][J] < 0.0) and (Kind <> tpLong)) then
        Inc(Result[J]);
end;

function PercentAllocation(const R: TPortfolioResult): TPanel;
var
  I, J: Integer;
begin
  Result := nil;
  SetLength(Result, Length(R.Holdings));
  for I := 0 to High(Result) do
  begin
    SetLength(Result[I], Length(R.Value));
    for J := 0 to High(R.Value) do
      { NaN on a bar on which the account is worth nothing }
      Result[I][J] := Quotient(R.Holdings[I][J], R.Value[J]);
  end;
end;

function TopPositions(const R: TPortfolioResult; Kind: TTopKind;
  Count: Integer): TTopPositions;
var
  Parts: TPanel;
  Extreme: TDoubleArray;
  Order: TIntArray;
  I, J: Integer;
  X: Double;
begin
  Parts := PercentAllocation(R);
  Extreme := NewValues(Length(Parts));
  { For each asset the largest part it ever had }
  for I := 0 to High(Parts) do
  begin
    for J := 0 to High(Parts[I]) do
    begin
      if Math.IsNan(Parts[I][J]) then
        Continue;
      X := Parts[I][J];
      { Turned so that the largest number is always the most extreme one }
      case Kind of
        tpShort: X := -X;
        tpBoth: X := Abs(X);
      end;
      Extreme[I] := Math.Max(Extreme[I], X);
    end;
    { Never held in the way that was asked for: NaN keeps it out of the list }
    if Extreme[I] = 0.0 then
      Extreme[I] := MathX.NaN;
  end;
  { The largest first; assets without a value are left out }
  Order := Factors.TopAssets(Extreme, Count);
  Result := nil;
  SetLength(Result, Length(Order));
  for I := 0 to High(Order) do
  begin
    Result[I].Asset := Order[I];
    Result[I].Part := Extreme[Order[I]];
    { Back to the sign of a short position }
    if Kind = tpShort then
      Result[I].Part := -Result[I].Part;
  end;
end;

function Concentration(const R: TPortfolioResult): TConcentration;
var
  Parts: TPanel;
  Longs, Shorts: TDoubleArray;
  I, J: Integer;
begin
  Parts := PercentAllocation(R);
  Result.MaxLong := NewValues(Length(R.Value));
  Result.MedianLong := NewValues(Length(R.Value));
  Result.MedianShort := NewValues(Length(R.Value));
  Result.MaxShort := NewValues(Length(R.Value));
  for J := 0 to High(R.Value) do
  { The long and the short positions of this bar }
  begin
    Longs := nil;
    Shorts := nil;
    for I := 0 to High(Parts) do
      if not Math.IsNan(Parts[I][J]) then
        if Parts[I][J] > 0.0 then
          Append(Longs, Parts[I][J])
        else if Parts[I][J] < 0.0 then
          Append(Shorts, Parts[I][J]);
    Result.MedianLong[J] := MedianOf(Longs);
    Result.MedianShort[J] := MedianOf(Shorts);
    Result.MaxLong[J] := MathX.NaN;
    Result.MaxShort[J] := MathX.NaN;
    { Without any the value stays NaN; the largest short position is the
      lowest number }
    if Longs <> nil then
      Result.MaxLong[J] := Math.MaxValue(Longs);
    if Shorts <> nil then
      Result.MaxShort[J] := Math.MinValue(Shorts);
  end;
end;

procedure CheckSectors(const SectorOf: TIntArray; AssetCount: Integer);
  { entry point }
begin
  if Length(SectorOf) <> AssetCount then
    raise EPortfolioError.CreateFmt('%d sectors for %d assets',
      [Length(SectorOf), AssetCount]);
end;

function SectorExposure(const R: TPortfolioResult;
  const SectorOf: TIntArray; SectorCount: Integer): TPanel;  { entry point }
var
  I, J, Sector: Integer;
begin
  CheckSectors(SectorOf, Length(R.Holdings));
  Result := nil;
  { One series more than sectors, for the assets without one }
  SetLength(Result, SectorCount + 1);
  for I := 0 to SectorCount do
    SetLength(Result[I], Length(R.Value));
  for I := 0 to High(R.Holdings) do
  begin
    Sector := SectorOf[I];
    if Sector >= SectorCount then
      raise EPortfolioError.CreateFmt('there is no sector %d', [Sector]);
    { Below 0 stands for unknown }
    if Sector < 0 then
      Sector := SectorCount;
    for J := 0 to High(R.Value) do
      Result[Sector][J] := Result[Sector][J] + R.Holdings[I][J];
  end;
end;

{ ---- Costs ---- }

function TradedValue(const R: TPortfolioResult): TDoubleArray;
var
  I: Integer;
begin
  Result := NewValues(Length(R.Value));
  { Purchases and sales both count, so the amount is taken without its sign; a
    multiplier makes contracts into money }
  for I := 0 to High(R.Fills) do
    Result[R.Fills[I].Bar] := Result[R.Fills[I].Bar] +
      Abs(R.Fills[I].Amount) * R.Fills[I].Price *
      R.Multipliers[R.Fills[I].Asset];
end;

function Turnover(const R: TPortfolioResult;
  Base: TTurnoverBase): TDoubleArray;
var
  Gross: TDoubleArray;
  I, J: Integer;
  Divisor: Double;
begin
  { The money that changed hands, over the money that was there }
  Result := TradedValue(R);
  Gross := NewValues(Length(R.Value));
  for I := 0 to High(R.Holdings) do
    for J := 0 to High(Gross) do
      Gross[J] := Gross[J] + Abs(R.Holdings[I][J]);
  for J := 0 to High(Result) do
  begin
    { Either the value of the account, or the mean of the positions before and
      after the bar. Before the first bar there were none, so that is half of
      those after it. }
    if Base = tbValue then
      Divisor := R.Value[J]
    else if J = 0 then
      Divisor := Gross[0] / 2.0
    else
      Divisor := (Gross[J - 1] + Gross[J]) / 2.0;
    { No trade stays 0, whatever the divisor is }
    if Result[J] <> 0.0 then
      { Everything was sold on a bar between two without positions }
      if Divisor = 0.0 then
        Result[J] := Math.Infinity
      else
        Result[J] := Result[J] / Divisor;
  end;
end;

function ReturnsAfterSlippage(const R: TPortfolioResult;
  BasisPoints: Double): TDoubleArray;
var
  Traded: TDoubleArray;
  J: Integer;
begin
  { A basis point is 0.0001 of the money that changed hands }
  Traded := TradedValue(R);
  Result := NewValues(Length(R.Value));
  for J := 0 to High(Result) do
    Result[J] := R.Returns[J] -
      Quotient(Traded[J] * 0.0001 * BasisPoints, R.Value[J]);
end;

function ReturnsAtCapital(const R: TPortfolioResult;
  const Market: TMarketData; InitCash, Impact: Double): TDoubleArray;
  { entry point }
var
  Shares: TPanel;
  Growth: TDoubleArray;
  Scale, Traded, Price, Penalty, Start: Double;
  I, J: Integer;
begin
  if Market.Volume = nil then
    raise EPortfolioError.Create('the market data have no volume');
  if Length(R.Value) = 0 then
    Exit(nil);
  if (Length(Market.Close) <> Length(R.Holdings)) or
    (Factors.PanelBars(Market.Close) < Length(R.Value)) or
    (Factors.PanelBars(Market.Volume) < Length(R.Value)) then
    raise EPortfolioError.Create('the market data do not fit the result');
  { the money at the start of the simulation }
  Start := R.Value[0] / (1.0 + R.Returns[0]);
  { How many times larger the account is than the simulated one, and with it
    each order }
  Scale := InitCash / Start;
  Shares := nil;
  SetLength(Shares, Length(R.Holdings));
  for I := 0 to High(Shares) do
    SetLength(Shares[I], Length(R.Value));
  { How many shares of each asset were traded on each bar }
  for I := 0 to High(R.Fills) do
    Shares[R.Fills[I].Asset][R.Fills[I].Bar] :=
      Shares[R.Fills[I].Asset][R.Fills[I].Bar] + Abs(R.Fills[I].Amount);
  { The value of the larger account without the extra costs }
  Growth := RiskMetrics.CumReturns(R.Returns, InitCash);
  Result := NewValues(Length(R.Value));
  for J := 0 to High(Result) do
  begin
    { The cost of all trades on this bar, in money }
    Penalty := 0.0;
    for I := 0 to High(Shares) do
    begin
      Traded := Scale * Shares[I][J];
      Price := Market.Close[I][J];
      { Nothing was traded, or price or volume is not known }
      if (Traded = 0.0) or Math.IsNan(Price) or
        Math.IsNan(Market.Volume[I][J]) then
        Continue;
      { The price moves with the square of the share in the volume; the
        product is that part of the money traded }
      if Market.Volume[I][J] > 0.0 then
        Penalty := Penalty + Sqr(Traded / Market.Volume[I][J]) * Impact *
          Price * R.Multipliers[I] * Traded;
    end;
    { The cost as a part of the account }
    Result[J] := R.Returns[J] - Quotient(Penalty, Growth[J]);
  end;
end;

{ ---- Returns over time ---- }

function ReturnsBySpan(const Returns: TDoubleArray; const Days: TDayArray;
  Span: TReturnSpan): TSpanReturns;
var
  I, Count, YearNow, NumberNow: Integer;
  Year, Month, Day: Word;
  Thursday: TDateTime;
begin
  { Each day falls into a span with a year and a number; days that follow each
    other in the same span are compounded }
  CheckDays(Days, Length(Returns));
  Result := nil;
  SetLength(Result, Length(Returns));
  Count := 0;
  for I := 0 to High(Returns) do
  begin
    DecodeDate(Days[I], Year, Month, Day);
    YearNow := Year;
    NumberNow := 0;
    case Span of
      rsMonth: NumberNow := Month;
      { Months 1 to 3 are quarter 1, and so on }
      rsQuarter: NumberNow := (Month + 2) div 3;
      rsWeek:
        begin
          { an ISO week belongs to the year of its Thursday }
          Thursday := Int(Days[I]) + 3.0 - (DayOfWeek(Days[I]) + 5) mod 7;
          DecodeDate(Thursday, Year, Month, Day);
          YearNow := Year;
          { Whole weeks since the start of the year of that Thursday }
          NumberNow := Trunc(Thursday - EncodeDate(Year, 1, 1)) div 7 + 1;
        end;
    end;
    { A new span starts when year or number changes }
    if (Count = 0) or (Result[Count - 1].Year <> YearNow) or
      (Result[Count - 1].Number <> NumberNow) then
    begin
      Result[Count].Year := YearNow;
      Result[Count].Number := NumberNow;
      Result[Count].Return := 0.0;
      Inc(Count);
    end;
    { A missing return changes nothing }
    if not Math.IsNan(Returns[I]) then
      Result[Count - 1].Return :=
        (1.0 + Result[Count - 1].Return) * (1.0 + Returns[I]) - 1.0;
  end;
  SetLength(Result, Count);
end;

function FindBars(const Days: TDayArray; First, Last: TDateTime;
  out FirstBar, LastBar: Integer): Boolean;
begin
  { The first bar on or after First, the last one on or before Last }
  FirstBar := 0;
  while (FirstBar <= High(Days)) and (Days[FirstBar] < First) do
    Inc(FirstBar);
  LastBar := High(Days);
  while (LastBar >= 0) and (Days[LastBar] > Last) do
    Dec(LastBar);
  { False when the days do not reach into the period at all }
  Result := FirstBar <= LastBar;
end;

function FindBars(const Days: TDayArray; const Period: TMarketPeriod;
  out FirstBar, LastBar: Integer): Boolean;

  { A number yyyymmdd as a date }
  function DateOf(Number: Integer): TDateTime;
  begin
    Result := EncodeDate(Number div 10000, Number div 100 mod 100,
      Number mod 100);
  end;

begin
  Result := FindBars(Days, DateOf(Period.First), DateOf(Period.Last),
    FirstBar, LastBar);
end;

{ ---- Performance ---- }

{ The mean less two deviations, pf.timeseries.value_at_risk }
function DailyRisk(const X: TDoubleArray): Double;
var
  I: Integer;
  Mean, Squares: Double;
begin
  if Length(X) < 2 then
    Exit(MathX.NaN);
  Mean := StatsModels.StatsMean(X);
  Squares := 0.0;
  for I := 0 to High(X) do
    Squares := Squares + Sqr(X[I] - Mean);
  { Below this value a return falls only rarely, if they are spread normally }
  Result := Mean - 2.0 * Sqrt(Squares / (Length(X) - 1));
end;

function Measure(const Returns, Benchmark: TDoubleArray;
  Field: TPerformanceField): Double;
begin
  { Stays NaN for measures that need more than the returns }
  Result := MathX.NaN;
  if Length(Returns) = 0 then
    Exit;
  case Field of
    pfAnnualReturn: Result := RiskMetrics.AnnualReturn(Returns);
    pfCumulativeReturn: Result := RiskMetrics.TotalReturn(Returns);
    pfAnnualVolatility: Result := RiskMetrics.AnnualVolatility(Returns);
    pfSharpe: Result := RiskMetrics.SharpeRatio(Returns);
    pfCalmar: Result := RiskMetrics.CalmarRatio(Returns);
    pfStability: Result := RiskMetrics.Stability(Returns);
    pfMaxDrawdown: Result := RiskMetrics.MaxDrawdown(Returns);
    pfOmega: Result := RiskMetrics.OmegaRatio(Returns);
    pfSortino: Result := RiskMetrics.SortinoRatio(Returns);
    pfSkew: Result := RiskMetrics.ReturnSkew(Returns);
    pfKurtosis: Result := RiskMetrics.ReturnKurtosis(Returns);
    pfTailRatio: Result := RiskMetrics.TailRatio(Returns);
    pfDailyValueAtRisk: Result := DailyRisk(Returns);
    { These two compare with a benchmark and need one }
    pfAlpha:
      if Benchmark <> nil then
        Result := RiskMetrics.Alpha(Returns, Benchmark);
    pfBeta:
      if Benchmark <> nil then
        Result := RiskMetrics.Beta(Returns, Benchmark);
  end;
end;

procedure CheckBenchmark(const Returns, Benchmark: TDoubleArray);
  { entry point }
begin
  if (Benchmark <> nil) and (Length(Benchmark) <> Length(Returns)) then
    raise EPortfolioError.CreateFmt('%d returns of the benchmark for %d ' +
      'bars', [Length(Benchmark), Length(Returns)]);
end;

function Performance(const Returns,
  Benchmark: TDoubleArray): TPerformance;
begin
  { First the measures that the returns alone decide }
  CheckBenchmark(Returns, Benchmark);
  Result.AnnualReturn := Measure(Returns, nil, pfAnnualReturn);
  Result.CumulativeReturn := Measure(Returns, nil, pfCumulativeReturn);
  Result.AnnualVolatility := Measure(Returns, nil, pfAnnualVolatility);
  Result.Sharpe := Measure(Returns, nil, pfSharpe);
  Result.Calmar := Measure(Returns, nil, pfCalmar);
  Result.Stability := Measure(Returns, nil, pfStability);
  Result.MaxDrawdown := Measure(Returns, nil, pfMaxDrawdown);
  Result.Omega := Measure(Returns, nil, pfOmega);
  Result.Sortino := Measure(Returns, nil, pfSortino);
  Result.Skew := Measure(Returns, nil, pfSkew);
  Result.Kurtosis := Measure(Returns, nil, pfKurtosis);
  Result.TailRatio := Measure(Returns, nil, pfTailRatio);
  Result.DailyValueAtRisk := Measure(Returns, nil, pfDailyValueAtRisk);
  { Not known from the returns; the version that takes a result fills them in
    }
  Result.GrossLeverage := MathX.NaN;
  Result.DailyTurnover := MathX.NaN;
  Result.Alpha := Measure(Returns, Benchmark, pfAlpha);
  Result.Beta := Measure(Returns, Benchmark, pfBeta);
end;

function Performance(const R: TPortfolioResult;
  const Benchmark: TDoubleArray): TPerformance;
begin
  { All bars }
  Result := Performance(R, 0, High(R.Value), Benchmark);
end;

{ The bars from First to Last as a result of their own }
function PartOf(const R: TPortfolioResult; First, Last: Integer):
  TPortfolioResult;
var
  I, Count: Integer;
begin
  { Everything that belongs to a bar is cut to those from First to Last }
  Count := Last - First + 1;
  Result := Default(TPortfolioResult);
  Result.Assets := R.Assets;
  Result.Multipliers := R.Multipliers;
  Result.Value := Copy(R.Value, First, Count);
  Result.Cash := Copy(R.Cash, First, Count);
  Result.Returns := Copy(R.Returns, First, Count);
  SetLength(Result.Holdings, Length(R.Holdings));
  for I := 0 to High(R.Holdings) do
    Result.Holdings[I] := Copy(R.Holdings[I], First, Count);
  { The fills in that time, their bars counted from the new start }
  SetLength(Result.Fills, Length(R.Fills));
  Count := 0;
  for I := 0 to High(R.Fills) do
    if (R.Fills[I].Bar >= First) and (R.Fills[I].Bar <= Last) then
    begin
      Result.Fills[Count] := R.Fills[I];
      Result.Fills[Count].Bar := R.Fills[I].Bar - First;
      Inc(Count);
    end;
  SetLength(Result.Fills, Count);
end;

function Performance(const R: TPortfolioResult; First, Last: Integer;
  const Benchmark: TDoubleArray): TPerformance;  { entry point }
var
  Part: TPortfolioResult;
  Exposed: TExposure;
begin
  CheckBenchmark(R.Value, Benchmark);
  if (First < 0) or (Last > High(R.Value)) or (First > Last) then
    raise EPortfolioError.CreateFmt('there are no bars from %d to %d',
      [First, Last]);
  Part := PartOf(R, First, Last);
  { Copy of a missing benchmark is nil again, which means none }
  Result := Performance(Part.Returns, Copy(Benchmark, First,
    Last - First + 1));
  Exposed := Exposure(Part);
  Result.GrossLeverage := MeanOf(Exposed.Gross);
  { Without any trade the turnover is not known rather than 0 }
  if Part.Fills <> nil then
    Result.DailyTurnover := MeanOf(Turnover(Part));
end;

function PerformanceValue(const P: TPerformance;
  Field: TPerformanceField): Double;
begin
  { The record by the name of a field, for loops over all of them }
  Result := MathX.NaN;
  case Field of
    pfAnnualReturn: Result := P.AnnualReturn;
    pfCumulativeReturn: Result := P.CumulativeReturn;
    pfAnnualVolatility: Result := P.AnnualVolatility;
    pfSharpe: Result := P.Sharpe;
    pfCalmar: Result := P.Calmar;
    pfStability: Result := P.Stability;
    pfMaxDrawdown: Result := P.MaxDrawdown;
    pfOmega: Result := P.Omega;
    pfSortino: Result := P.Sortino;
    pfSkew: Result := P.Skew;
    pfKurtosis: Result := P.Kurtosis;
    pfTailRatio: Result := P.TailRatio;
    pfDailyValueAtRisk: Result := P.DailyValueAtRisk;
    pfGrossLeverage: Result := P.GrossLeverage;
    pfDailyTurnover: Result := P.DailyTurnover;
    pfAlpha: Result := P.Alpha;
    pfBeta: Result := P.Beta;
  end;
end;

function Bootstrap(const Returns, Benchmark: TDoubleArray;
  Field: TPerformanceField; Count: Integer; Seed: Int64): TDoubleArray;
  { entry point }
var
  State: TRandomState;
  X, B: TDoubleArray;
  I, J, Row: Integer;
begin
  CheckBenchmark(Returns, Benchmark);
  { These measures can not be worked out from drawn returns }
  if Field in [pfGrossLeverage, pfDailyTurnover] then
    raise EPortfolioError.Create('Bootstrap: this measure needs the ' +
      'positions, not the returns');
  if (Field in [pfAlpha, pfBeta]) and (Benchmark = nil) then
    raise EPortfolioError.Create('Bootstrap: alpha and beta need a ' +
      'benchmark');
  if (Count < 0) or (Length(Returns) = 0) then
    raise EPortfolioError.Create('Bootstrap: there is nothing to draw');
  { The same seed gives the same samples }
  RandomX.SeedInt(State, Seed);
  X := NewValues(Length(Returns));
  B := NewValues(Length(Benchmark));
  Result := NewValues(Count);
  for I := 0 to Count - 1 do
  begin
    { Draws as many bars as there are, each of them any number of times }
    for J := 0 to High(X) do
    begin
      { Return and benchmark are taken from the same bar, so that they still
        belong together }
      Row := RandomX.RandBelow(State, Length(X));
      X[J] := Returns[Row];
      if Benchmark <> nil then
        B[J] := Benchmark[Row];
    end;
    { The spread of these results shows how much the measure owes to chance }
    Result[I] := Measure(X, B, Field);
  end;
end;

{ ---- Round trips ---- }

type
  { Shares that were bought or sold at one price and are still there }
  TLot = record
    Shares: Int64;               { below 0 when sold short }
    Price: Double;
    Bar: Integer;
  end;

{ The round trips of one asset from its trades, each on one bar and side }
procedure AddTrips(const Trades: array of TLot; Count, Asset: Integer;
  Multiplier: Double; const Value: TDoubleArray; var Trips: TRoundTrips);
var
  Lots: array of TLot = nil;
  First, LotCount, I: Integer;
  Left, Part: Int64;
  Profit, Invested: Double;
  Trip: TRoundTrip;
begin
  { The open lots are those from First to LotCount - 1, the oldest first }
  First := 0;
  LotCount := 0;
  SetLength(Lots, Count);
  for I := 0 to Count - 1 do
  begin
    { What is left of this trade once it has closed older lots }
    Left := Trades[I].Shares;
    { The other direction than the open lots: it closes some of them, and that
      is one round trip }
    if (First < LotCount) and ((Lots[First].Shares > 0) <> (Left > 0)) then
    begin
      Trip.Asset := Asset;
      { Sold now, so what is closed was bought before }
      Trip.IsLong := Left < 0;
      Trip.OpenBar := Lots[First].Bar;
      Trip.CloseBar := Trades[I].Bar;
      Profit := 0.0;
      Invested := 0.0;
      while (Left <> 0) and (First < LotCount) do
      begin
        { above 0 for a long lot }
        Part := Math.Min(Abs(Left), Abs(Lots[First].Shares)) *
          Math.Sign(Lots[First].Shares);
        { Part has the sign of the lot, so a fall in price is a profit for a
          short one }
        Profit := Profit + Part * (Trades[I].Price - Lots[First].Price);
        Invested := Invested + Abs(Part) * Lots[First].Price;
        Lots[First].Shares := Lots[First].Shares - Part;
        { Left goes towards 0, as Part has the other sign }
        Left := Left + Part;
        { The lot is used up; go on with the next one }
        if Lots[First].Shares = 0 then
          Inc(First);
      end;
      Trip.Profit := Profit * Multiplier;
      { Over the money that the lots took at the start }
      Trip.Return := Profit / Invested;
      Trip.AccountReturn := Quotient(Trip.Profit, Value[Trip.CloseBar]);
      SetLength(Trips, Length(Trips) + 1);
      Trips[High(Trips)] := Trip;
    end;
    { A trade in the same direction, or more than there was to close: the rest
      is a new lot }
    if Left <> 0 then
    begin
      Lots[LotCount] := Trades[I];
      Lots[LotCount].Shares := Left;
      Inc(LotCount);
    end;
  end;
end;

function RoundTrips(const R: TPortfolioResult;
  WithOpen: Boolean): TRoundTrips;
var
  Trades: array of TLot = nil;
  Held: Int64;
  Asset, I, Count, Last: Integer;

  { Trades of a bar in the same direction count as one }
  procedure AddTrade(Bar: Integer; Shares: Int64; Price: Double);
  var
    Money: Double;
  begin
    { Purchases and sales on the same bar stay apart }
    if (Count > 0) and (Trades[Count - 1].Bar = Bar) and
      ((Trades[Count - 1].Shares > 0) = (Shares > 0)) then
    begin
      { The mean price of both, weighted by their shares }
      Money := Trades[Count - 1].Shares * Trades[Count - 1].Price +
        Shares * Price;
      Trades[Count - 1].Shares := Trades[Count - 1].Shares + Shares;
      Trades[Count - 1].Price := Money / Trades[Count - 1].Shares;
      Exit;
    end;
    Trades[Count].Bar := Bar;
    Trades[Count].Shares := Shares;
    Trades[Count].Price := Price;
    Inc(Count);
  end;

begin
  Result := nil;
  Last := High(R.Value);
  if Last < 0 then
    Exit;
  { One place more, for the sale at the end that closes what is open }
  SetLength(Trades, Length(R.Fills) + 1);
  for Asset := 0 to High(R.Holdings) do
  begin
    Count := 0;
    Held := 0;
    for I := 0 to High(R.Fills) do
      if R.Fills[I].Asset = Asset then
      begin
        { The position after all fills }
        Held := Held + R.Fills[I].Amount;
        AddTrade(R.Fills[I].Bar, R.Fills[I].Amount, R.Fills[I].Price);
      end;
    { Closes what is still open with a trade at the last price, which follows
      from the value of the position }
    if WithOpen and (Held <> 0) then
      AddTrade(Last, -Held, R.Holdings[Asset][Last] /
        (Held * R.Multipliers[Asset]));
    AddTrips(Trades, Count, Asset, R.Multipliers[Asset], R.Value, Result);
  end;
end;

function TripsOfAsset(const Trips: TRoundTrips;
  Asset: Integer): TRoundTrips;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Trips) do
    if Trips[I].Asset = Asset then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Trips[I];
    end;
end;

function TripsOfSector(const Trips: TRoundTrips; const SectorOf: TIntArray;
  Sector: Integer): TRoundTrips;  { entry point }
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Trips) do
  begin
    if Trips[I].Asset > High(SectorOf) then
      raise EPortfolioError.CreateFmt('asset %d has no sector',
        [Trips[I].Asset]);
    { Asset has been checked just before }
    if SectorOf[Trips[I].Asset] = Sector then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Trips[I];
    end;
  end;
end;

function RoundTripStats(const Trips: TRoundTrips;
  Filter: TTripFilter): TRoundTripStats;
var
  Profits, Wins, Losses: TDoubleArray;
  Returns, WinReturns, LossReturns, Durations: TDoubleArray;
  I, Lasted: Integer;

  function SumOf(const X: TDoubleArray): Double;
  var
    K: Integer;
  begin
    Result := 0.0;
    for K := 0 to High(X) do
      Result := Result + X[K];
  end;

begin
  Result := Default(TRoundTripStats);
  Profits := nil;
  Wins := nil;
  Losses := nil;
  Returns := nil;
  WinReturns := nil;
  LossReturns := nil;
  Durations := nil;
  { So that the first trip is shorter in any case }
  Result.ShortestDuration := High(Integer);
  for I := 0 to High(Trips) do
  begin
    { The other side than the one asked for }
    if (Filter <> tfAll) and (Trips[I].IsLong <> (Filter = tfLong)) then
      Continue;
    Append(Profits, Trips[I].Profit);
    Append(Returns, Trips[I].AccountReturn);
    Lasted := Trips[I].CloseBar - Trips[I].OpenBar;
    Append(Durations, Lasted);
    Result.LongestDuration := Math.Max(Result.LongestDuration, Lasted);
    Result.ShortestDuration := Math.Min(Result.ShortestDuration, Lasted);
    { A trip that earned exactly 0 is neither won nor lost }
    if Trips[I].Profit > 0.0 then
    begin
      Append(Wins, Trips[I].Profit);
      Append(WinReturns, Trips[I].AccountReturn);
    end
    else if Trips[I].Profit < 0.0 then
    begin
      Append(Losses, Trips[I].Profit);
      Append(LossReturns, Trips[I].AccountReturn);
    end;
  end;
  Result.Count := Length(Profits);
  Result.Winning := Length(Wins);
  Result.Losing := Length(Losses);
  { What is neither }
  Result.Even := Result.Count - Result.Winning - Result.Losing;
  Result.PercentProfitable := Quotient(Result.Winning, Result.Count);
  Result.TotalProfit := SumOf(Profits);
  Result.GrossProfit := SumOf(Wins);
  Result.GrossLoss := SumOf(Losses);
  { The losses are below 0, so the sign is turned. NaN without any loss. }
  Result.ProfitFactor := Quotient(Result.GrossProfit, -Result.GrossLoss);
  Result.AvgProfit := MeanOf(Profits);
  Result.AvgWinning := MeanOf(Wins);
  Result.AvgLosing := MeanOf(Losses);
  Result.WinLossRatio := MathX.NaN;
  if (Wins <> nil) and (Losses <> nil) then
    Result.WinLossRatio := Result.AvgWinning / -Result.AvgLosing;
  Result.AvgReturn := MeanOf(Returns);
  Result.AvgWinningReturn := MeanOf(WinReturns);
  Result.AvgLosingReturn := MeanOf(LossReturns);
  Result.MedianReturn := MedianOf(Returns);
  Result.MedianWinningReturn := MedianOf(WinReturns);
  Result.MedianLosingReturn := MedianOf(LossReturns);
  Result.AvgDuration := MeanOf(Durations);
  Result.MedianDuration := MedianOf(Durations);
  { Stay NaN when there are no trips }
  Result.LargestWinning := MathX.NaN;
  Result.LargestLosing := MathX.NaN;
  Result.BestReturn := MathX.NaN;
  Result.WorstReturn := MathX.NaN;
  { Do not show the number that ShortestDuration began with }
  if Result.Count = 0 then
  begin
    Result.ShortestDuration := 0;
    Exit;
  end;
  { Over all trips, so the "largest winning" one can be a loss if there are
    only losses }
  Result.LargestWinning := Math.MaxValue(Profits);
  Result.LargestLosing := Math.MinValue(Profits);
  Result.BestReturn := Math.MaxValue(Returns);
  Result.WorstReturn := Math.MinValue(Returns);
end;

end.
