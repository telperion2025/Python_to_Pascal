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
      if R.Holdings[I][J] > 0.0 then
        Result.Longs[J] := Result.Longs[J] + R.Holdings[I][J]
      else
        Result.Shorts[J] := Result.Shorts[J] + R.Holdings[I][J];
    Result.Longs[J] := Quotient(Result.Longs[J], R.Value[J]);
    Result.Shorts[J] := Quotient(Result.Shorts[J], R.Value[J]);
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
  for I := 0 to High(Parts) do
  begin
    for J := 0 to High(Parts[I]) do
    begin
      if Math.IsNan(Parts[I][J]) then
        Continue;
      X := Parts[I][J];
      case Kind of
        tpShort: X := -X;
        tpBoth: X := Abs(X);
      end;
      Extreme[I] := Math.Max(Extreme[I], X);
    end;
    if Extreme[I] = 0.0 then
      Extreme[I] := MathX.NaN;
  end;
  Order := Factors.TopAssets(Extreme, Count);
  Result := nil;
  SetLength(Result, Length(Order));
  for I := 0 to High(Order) do
  begin
    Result[I].Asset := Order[I];
    Result[I].Part := Extreme[Order[I]];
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
  SetLength(Result, SectorCount + 1);
  for I := 0 to SectorCount do
    SetLength(Result[I], Length(R.Value));
  for I := 0 to High(R.Holdings) do
  begin
    Sector := SectorOf[I];
    if Sector >= SectorCount then
      raise EPortfolioError.CreateFmt('there is no sector %d', [Sector]);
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
  Result := TradedValue(R);
  Gross := NewValues(Length(R.Value));
  for I := 0 to High(R.Holdings) do
    for J := 0 to High(Gross) do
      Gross[J] := Gross[J] + Abs(R.Holdings[I][J]);
  for J := 0 to High(Result) do
  begin
    if Base = tbValue then
      Divisor := R.Value[J]
    else if J = 0 then
      Divisor := Gross[0] / 2.0
    else
      Divisor := (Gross[J - 1] + Gross[J]) / 2.0;
    if Result[J] <> 0.0 then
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
  Scale := InitCash / Start;
  Shares := nil;
  SetLength(Shares, Length(R.Holdings));
  for I := 0 to High(Shares) do
    SetLength(Shares[I], Length(R.Value));
  for I := 0 to High(R.Fills) do
    Shares[R.Fills[I].Asset][R.Fills[I].Bar] :=
      Shares[R.Fills[I].Asset][R.Fills[I].Bar] + Abs(R.Fills[I].Amount);
  Growth := RiskMetrics.CumReturns(R.Returns, InitCash);
  Result := NewValues(Length(R.Value));
  for J := 0 to High(Result) do
  begin
    Penalty := 0.0;
    for I := 0 to High(Shares) do
    begin
      Traded := Scale * Shares[I][J];
      Price := Market.Close[I][J];
      if (Traded = 0.0) or Math.IsNan(Price) or
        Math.IsNan(Market.Volume[I][J]) then
        Continue;
      if Market.Volume[I][J] > 0.0 then
        Penalty := Penalty + Sqr(Traded / Market.Volume[I][J]) * Impact *
          Price * R.Multipliers[I] * Traded;
    end;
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
      rsQuarter: NumberNow := (Month + 2) div 3;
      rsWeek:
        begin
          { an ISO week belongs to the year of its Thursday }
          Thursday := Int(Days[I]) + 3.0 - (DayOfWeek(Days[I]) + 5) mod 7;
          DecodeDate(Thursday, Year, Month, Day);
          YearNow := Year;
          NumberNow := Trunc(Thursday - EncodeDate(Year, 1, 1)) div 7 + 1;
        end;
    end;
    if (Count = 0) or (Result[Count - 1].Year <> YearNow) or
      (Result[Count - 1].Number <> NumberNow) then
    begin
      Result[Count].Year := YearNow;
      Result[Count].Number := NumberNow;
      Result[Count].Return := 0.0;
      Inc(Count);
    end;
    if not Math.IsNan(Returns[I]) then
      Result[Count - 1].Return :=
        (1.0 + Result[Count - 1].Return) * (1.0 + Returns[I]) - 1.0;
  end;
  SetLength(Result, Count);
end;

function FindBars(const Days: TDayArray; First, Last: TDateTime;
  out FirstBar, LastBar: Integer): Boolean;
begin
  FirstBar := 0;
  while (FirstBar <= High(Days)) and (Days[FirstBar] < First) do
    Inc(FirstBar);
  LastBar := High(Days);
  while (LastBar >= 0) and (Days[LastBar] > Last) do
    Dec(LastBar);
  Result := FirstBar <= LastBar;
end;

function FindBars(const Days: TDayArray; const Period: TMarketPeriod;
  out FirstBar, LastBar: Integer): Boolean;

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
  Result := Mean - 2.0 * Sqrt(Squares / (Length(X) - 1));
end;

function Measure(const Returns, Benchmark: TDoubleArray;
  Field: TPerformanceField): Double;
begin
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
  Result.GrossLeverage := MathX.NaN;
  Result.DailyTurnover := MathX.NaN;
  Result.Alpha := Measure(Returns, Benchmark, pfAlpha);
  Result.Beta := Measure(Returns, Benchmark, pfBeta);
end;

function Performance(const R: TPortfolioResult;
  const Benchmark: TDoubleArray): TPerformance;
begin
  Result := Performance(R, 0, High(R.Value), Benchmark);
end;

{ The bars from First to Last as a result of their own }
function PartOf(const R: TPortfolioResult; First, Last: Integer):
  TPortfolioResult;
var
  I, Count: Integer;
begin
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
  Result := Performance(Part.Returns, Copy(Benchmark, First,
    Last - First + 1));
  Exposed := Exposure(Part);
  Result.GrossLeverage := MeanOf(Exposed.Gross);
  if Part.Fills <> nil then
    Result.DailyTurnover := MeanOf(Turnover(Part));
end;

function PerformanceValue(const P: TPerformance;
  Field: TPerformanceField): Double;
begin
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
  if Field in [pfGrossLeverage, pfDailyTurnover] then
    raise EPortfolioError.Create('Bootstrap: this measure needs the ' +
      'positions, not the returns');
  if (Field in [pfAlpha, pfBeta]) and (Benchmark = nil) then
    raise EPortfolioError.Create('Bootstrap: alpha and beta need a ' +
      'benchmark');
  if (Count < 0) or (Length(Returns) = 0) then
    raise EPortfolioError.Create('Bootstrap: there is nothing to draw');
  RandomX.SeedInt(State, Seed);
  X := NewValues(Length(Returns));
  B := NewValues(Length(Benchmark));
  Result := NewValues(Count);
  for I := 0 to Count - 1 do
  begin
    for J := 0 to High(X) do
    begin
      Row := RandomX.RandBelow(State, Length(X));
      X[J] := Returns[Row];
      if Benchmark <> nil then
        B[J] := Benchmark[Row];
    end;
    Result[I] := Measure(X, B, Field);
  end;
end;

{ ---- Round trips ---- }

type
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
  First := 0;
  LotCount := 0;
  SetLength(Lots, Count);
  for I := 0 to Count - 1 do
  begin
    Left := Trades[I].Shares;
    if (First < LotCount) and ((Lots[First].Shares > 0) <> (Left > 0)) then
    begin
      Trip.Asset := Asset;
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
        Profit := Profit + Part * (Trades[I].Price - Lots[First].Price);
        Invested := Invested + Abs(Part) * Lots[First].Price;
        Lots[First].Shares := Lots[First].Shares - Part;
        Left := Left + Part;
        if Lots[First].Shares = 0 then
          Inc(First);
      end;
      Trip.Profit := Profit * Multiplier;
      Trip.Return := Profit / Invested;
      Trip.AccountReturn := Quotient(Trip.Profit, Value[Trip.CloseBar]);
      SetLength(Trips, Length(Trips) + 1);
      Trips[High(Trips)] := Trip;
    end;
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
    if (Count > 0) and (Trades[Count - 1].Bar = Bar) and
      ((Trades[Count - 1].Shares > 0) = (Shares > 0)) then
    begin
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
  SetLength(Trades, Length(R.Fills) + 1);
  for Asset := 0 to High(R.Holdings) do
  begin
    Count := 0;
    Held := 0;
    for I := 0 to High(R.Fills) do
      if R.Fills[I].Asset = Asset then
      begin
        Held := Held + R.Fills[I].Amount;
        AddTrade(R.Fills[I].Bar, R.Fills[I].Amount, R.Fills[I].Price);
      end;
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
  Result.ShortestDuration := High(Integer);
  for I := 0 to High(Trips) do
  begin
    if (Filter <> tfAll) and (Trips[I].IsLong <> (Filter = tfLong)) then
      Continue;
    Append(Profits, Trips[I].Profit);
    Append(Returns, Trips[I].AccountReturn);
    Lasted := Trips[I].CloseBar - Trips[I].OpenBar;
    Append(Durations, Lasted);
    Result.LongestDuration := Math.Max(Result.LongestDuration, Lasted);
    Result.ShortestDuration := Math.Min(Result.ShortestDuration, Lasted);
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
  Result.Even := Result.Count - Result.Winning - Result.Losing;
  Result.PercentProfitable := Quotient(Result.Winning, Result.Count);
  Result.TotalProfit := SumOf(Profits);
  Result.GrossProfit := SumOf(Wins);
  Result.GrossLoss := SumOf(Losses);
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
  Result.LargestWinning := MathX.NaN;
  Result.LargestLosing := MathX.NaN;
  Result.BestReturn := MathX.NaN;
  Result.WorstReturn := MathX.NaN;
  if Result.Count = 0 then
  begin
    Result.ShortestDuration := 0;
    Exit;
  end;
  Result.LargestWinning := Math.MaxValue(Profits);
  Result.LargestLosing := Math.MinValue(Profits);
  Result.BestReturn := Math.MaxValue(Returns);
  Result.WorstReturn := Math.MinValue(Returns);
end;

end.
