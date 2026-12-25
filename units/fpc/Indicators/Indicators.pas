unit Indicators;

{ Indicators - technical indicators of price series: moving averages, RSI,
  MACD, Bollinger bands, the stochastic oscillator, true range, ADX,
  SuperTrend, volatility and others, and the crossings of two series.

  What "Python for Algorithmic Trading Cookbook" takes from TA-Lib,
  VectorBT, pandas and Zipline, and the other indicators in common use.
  Written from the definitions of the indicators, not translated; the
  conventions (how a smoothing starts, where the first value stands) are
  those of TA-Lib 0.8.4, observed by running it.

  A series is an array with one value per bar, oldest first. The result
  has the same length, with NaN before the first bar that has enough bars
  behind it. The input may start with missing values, so that indicators
  can be taken of indicators; a missing or infinite value after the first
  one raises EIndicatorError. TableFillForward of Tables can fill gaps.
  Every value depends only on its own bar and those before it.

  Differences from TA-Lib:
    - Sma, StdDev and Bollinger do not carry rounding errors along: a
      window of equal prices has exactly that mean and the deviation 0,
      so that a flat price gives no false crossings.
    - Values below 1e-14 are not taken for 0, nor in Mfi a flow of money
      below 1. Series of very small prices give the same as larger ones.
    - Macd raises when Fast is not shorter than Slow; TA-Lib swaps them.
    - Natr over one bar is in percent too; TA-Lib gives the true range.

  As in TA-Lib, Rsi is 50 while the price has not moved at all, but Mfi
  and the stochastic oscillator are 0 then, as if the price had fallen.

  Goldens: src/indicators_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EIndicatorError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;
  TIntArray = PyTypes.TIntArray;
  { One Boolean per bar }
  TSignalArray = array of Boolean;

  { The columns of a price table; those that are not known are nil. }
  TPriceBars = record
    Open, High, Low, Close, Volume: TDoubleArray;
  end;

  TMacdResult = record
    Macd, Signal, Hist: TDoubleArray;   { Hist = Macd - Signal }
  end;
  TBandsResult = record
    Upper, Middle, Lower: TDoubleArray;
  end;
  TStochasticResult = record
    K, D: TDoubleArray;
  end;
  TSuperTrendResult = record
    Trend: TDoubleArray;         { the band that is valid }
    Direction: TIntArray;        { 1 up, -1 down }
    Long, Short: TDoubleArray;   { Trend where up and where down, else NaN }
  end;

{ ---- Averages ---- }
{ talib.SMA, vbt.MA.run(X, Period).ma }
function Sma(const X: TDoubleArray; Period: Integer): TDoubleArray;
{ talib.EMA: starts with the mean of the first Period values }
function Ema(const X: TDoubleArray; Period: Integer): TDoubleArray;
{ talib.WMA: weights 1, 2 .. Period }
function Wma(const X: TDoubleArray; Period: Integer): TDoubleArray;
{ (Price * Volume).rolling(Period).sum() / Volume.rolling(Period).sum(),
  the VWAP of Zipline; NaN for a window without volume }
function Vwap(const Price, Volume: TDoubleArray;
  Period: Integer): TDoubleArray;

{ ---- Momentum ---- }
{ talib.MOM and ROC: the change over Period bars, in units and in percent }
function Momentum(const X: TDoubleArray; Period: Integer = 10): TDoubleArray;
function Roc(const X: TDoubleArray; Period: Integer = 10): TDoubleArray;
{ talib.RSI, smoothed as by Wilder }
function Rsi(const X: TDoubleArray; Period: Integer = 14): TDoubleArray;
{ talib.MACD; the three series start together }
function Macd(const X: TDoubleArray; Fast: Integer = 12; Slow: Integer = 26;
  Signal: Integer = 9): TMacdResult;
{ talib.STOCH(fastk_period=KPeriod, slowk_period=KSmooth,
  slowd_period=DSmooth) with simple averages. KSmooth 1 is STOCHF. }
function Stochastic(const High, Low, Close: TDoubleArray;
  KPeriod: Integer = 14; KSmooth: Integer = 3;
  DSmooth: Integer = 3): TStochasticResult;
{ talib.WILLR: from -100 to 0 }
function WilliamsR(const High, Low, Close: TDoubleArray;
  Period: Integer = 14): TDoubleArray;
{ talib.CCI }
function Cci(const High, Low, Close: TDoubleArray;
  Period: Integer = 14): TDoubleArray;

{ ---- Trend ---- }
{ talib.PLUS_DI, MINUS_DI and ADX; Period from 2 }
function PlusDi(const High, Low, Close: TDoubleArray;
  Period: Integer = 14): TDoubleArray;
function MinusDi(const High, Low, Close: TDoubleArray;
  Period: Integer = 14): TDoubleArray;
function Adx(const High, Low, Close: TDoubleArray;
  Period: Integer = 14): TDoubleArray;
{ The SuperTrend of the book: the bands lie Multiplier times the ATR above
  and below the middle of the bar. The trend counts as up until the close
  falls below the lower band for the first time. }
function SuperTrend(const High, Low, Close: TDoubleArray;
  Period: Integer = 7; Multiplier: Double = 3.0): TSuperTrendResult;

{ ---- Volume ---- }
{ talib.OBV: starts with the first volume }
function Obv(const Close, Volume: TDoubleArray): TDoubleArray;
{ talib.MFI }
function Mfi(const High, Low, Close, Volume: TDoubleArray;
  Period: Integer = 14): TDoubleArray;

{ ---- Ranges and volatility ---- }
{ talib.MEDPRICE and TYPPRICE }
function MedianPrice(const High, Low: TDoubleArray): TDoubleArray;
function TypicalPrice(const High, Low, Close: TDoubleArray): TDoubleArray;
{ talib.TRANGE, ATR and NATR (in percent of the close) }
function TrueRange(const High, Low, Close: TDoubleArray): TDoubleArray;
function Atr(const High, Low, Close: TDoubleArray;
  Period: Integer = 14): TDoubleArray;
function Natr(const High, Low, Close: TDoubleArray;
  Period: Integer = 14): TDoubleArray;
{ X.rolling(Period).std(ddof=Ddof); Ddof 0 is talib.STDDEV }
function StdDev(const X: TDoubleArray; Period: Integer;
  Ddof: Integer = 1): TDoubleArray;
{ talib.BBANDS with a simple average }
function Bollinger(const X: TDoubleArray; Period: Integer = 20;
  Width: Double = 2.0): TBandsResult;
{ (X - mean) / std over the last Period bars, the measure of the book for
  a return to the mean; NaN where the window is flat }
function ZScore(const X: TDoubleArray; Period: Integer): TDoubleArray;
{ X.rolling(Period).max() and min(); talib.MAX and MIN }
function Highest(const X: TDoubleArray; Period: Integer): TDoubleArray;
function Lowest(const X: TDoubleArray; Period: Integer): TDoubleArray;
{ X.pct_change().rolling(Period).std() * sqrt(PeriodsPerYear) }
function Volatility(const X: TDoubleArray; Period: Integer = 22;
  PeriodsPerYear: Double = 252): TDoubleArray;
{ The estimate of Parkinson from high and low, per year }
function Parkinson(const High, Low: TDoubleArray; Period: Integer = 14;
  PeriodsPerYear: Double = 252): TDoubleArray;
{ (X - X.mean()) / X.std() over the whole series, as the book does with
  Parkinson's estimate. Unlike the others it knows the future: use it to
  study a factor, not to trade on it. }
function Standardize(const X: TDoubleArray): TDoubleArray;

{ ---- Returns ---- }
{ X.pct_change(Periods) and np.log(X / X.shift(Periods)) }
function SimpleReturns(const X: TDoubleArray;
  Periods: Integer = 1): TDoubleArray;
function LogReturns(const X: TDoubleArray;
  Periods: Integer = 1): TDoubleArray;
{ X.pct_change(Periods).shift(-Periods): what the next Periods bars will
  bring, to test a factor against }
function ForwardReturns(const X: TDoubleArray;
  Periods: Integer = 1): TDoubleArray;

{ ---- Signals ---- }
{ vbt's ma_crossed_above and ma_crossed_below: true on the first bar with
  A above B after one with A below B. Equal values in between do not
  matter; a missing value starts anew. }
function CrossedAbove(const A, B: TDoubleArray): TSignalArray; overload;
function CrossedAbove(const A: TDoubleArray; Level: Double): TSignalArray;
  overload;
function CrossedBelow(const A, B: TDoubleArray): TSignalArray; overload;
function CrossedBelow(const A: TDoubleArray; Level: Double): TSignalArray;
  overload;
{ True where there is a value }
function HasValue(const X: TDoubleArray): TSignalArray;
{ .vbt.signals.fshift(Bars): what is known after a bar is acted on later }
function ShiftSignals(const S: TSignalArray; Bars: Integer = 1): TSignalArray;

{ ---- Bars ---- }
function PriceBars(const Open, High, Low, Close: TDoubleArray;
  const Volume: TDoubleArray = nil): TPriceBars;
{ Bars First to Last, both included }
function SliceBars(const Bars: TPriceBars; First, Last: Integer): TPriceBars;

implementation

uses
  Math, MathX;

{ ---- Private helpers ---- }

function NewSeries(Count: Integer): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I] := MathX.NaN;
end;

{ The first bar where all of the series have a value, or their length.
  Raises unless they are of equal length and complete from there on. }
function FirstBar(const Series: array of TDoubleArray): Integer;
  { entry point }
var
  I, J, Count: Integer;
  Missing: Boolean;
begin
  Count := Length(Series[0]);
  for J := 1 to High(Series) do
    if Length(Series[J]) <> Count then
      raise EIndicatorError.CreateFmt('series of different length: %d and ' +
        '%d values', [Count, Length(Series[J])]);
  Result := Count;
  for I := 0 to Count - 1 do
  begin
    Missing := False;
    for J := 0 to High(Series) do
    begin
      if Math.IsInfinite(Series[J][I]) then
        raise EIndicatorError.CreateFmt('infinite value at bar %d', [I]);
      Missing := Missing or Math.IsNan(Series[J][I]);
    end;
    if not Missing then
      Result := Math.Min(Result, I)
    else if Result < I then
      raise EIndicatorError.CreateFmt('missing value at bar %d, after the ' +
        'start of the series; fill it first', [I]);
  end;
end;

procedure CheckPeriod(Period: Integer; Least: Integer = 1);  { entry point }
begin
  if Period < Least then
    raise EIndicatorError.CreateFmt('the period must be at least %d, not %d',
      [Least, Period]);
end;

{ Total + Rest is the sum, Rest what does not fit into Total (Knuth) }
procedure AddExactly(var Total, Rest: Double; X: Double);
var
  Sum, Part: Double;
begin
  Sum := Total + X;
  Part := Sum - Total;
  Rest := Rest + ((Total - (Sum - Part)) + (X - Part));
  Total := Sum;
end;

{ Means of the windows of a series that is complete from bar First on }
function RollingMean(const X: TDoubleArray; First,
  Period: Integer): TDoubleArray;
var
  I, Same: Integer;
  Total, Rest: Double;
begin
  Result := NewSeries(Length(X));
  Total := 0.0;
  Rest := 0.0;
  Same := 0;
  for I := First to High(X) do
  begin
    if (I > First) and (X[I] = X[I - 1]) then
      Inc(Same)
    else
      Same := 1;
    AddExactly(Total, Rest, X[I]);
    if I - First >= Period then
      AddExactly(Total, Rest, -X[I - Period]);
    if I - First >= Period - 1 then
      if Same >= Period then
        Result[I] := X[I]
      else
        Result[I] := (Total + Rest) / Period;
  end;
end;

{ Exponential average that starts at bar First + Period - 1 }
function RollingEma(const X: TDoubleArray; First,
  Period: Integer): TDoubleArray;
var
  I: Integer;
  Value, Weight: Double;
begin
  Result := NewSeries(Length(X));
  if Length(X) - First < Period then
    Exit;
  Value := 0.0;
  for I := First to First + Period - 1 do
    Value := Value + X[I];
  Value := Value / Period;
  Result[First + Period - 1] := Value;
  Weight := 2.0 / (Period + 1);
  for I := First + Period to High(X) do
  begin
    Value := Value + (X[I] - Value) * Weight;
    Result[I] := Value;
  end;
end;

{ The average of Wilder: the mean of the first Period values, then each
  new value with the weight 1 / Period }
function WilderAverage(const X: TDoubleArray; First,
  Period: Integer): TDoubleArray;
var
  I: Integer;
  Value: Double;
begin
  Result := NewSeries(Length(X));
  if Length(X) - First < Period then
    Exit;
  Value := 0.0;
  for I := First to First + Period - 1 do
    Value := Value + X[I];
  Value := Value / Period;
  Result[First + Period - 1] := Value;
  for I := First + Period to High(X) do
  begin
    Value := (Value * (Period - 1) + X[I]) / Period;
    Result[I] := Value;
  end;
end;

{ Highest (Sign = 1) or lowest (Sign = -1) values of the windows }
function RollingExtreme(const X: TDoubleArray; First, Period: Integer;
  Sign: Integer): TDoubleArray;
var
  I, J, Best: Integer;
begin
  Result := NewSeries(Length(X));
  Best := -1;
  for I := First + Period - 1 to High(X) do
  begin
    if Best <= I - Period then
    begin
      Best := I - Period + 1;
      for J := Best + 1 to I do
        if Sign * X[J] >= Sign * X[Best] then
          Best := J;
    end
    else if Sign * X[I] >= Sign * X[Best] then
      Best := I;
    Result[I] := X[Best];
  end;
end;

{ 100 * Part / Whole, and 0 of nothing }
function Percent(Part, Whole: Double): Double;
begin
  if Whole = 0.0 then
    Result := 0.0
  else
    Result := 100.0 * (Part / Whole);
end;

{ ---- Averages ---- }

function Sma(const X: TDoubleArray; Period: Integer): TDoubleArray;
begin
  CheckPeriod(Period);
  Result := RollingMean(X, FirstBar([X]), Period);
end;

function Ema(const X: TDoubleArray; Period: Integer): TDoubleArray;
begin
  CheckPeriod(Period);
  Result := RollingEma(X, FirstBar([X]), Period);
end;

function Wma(const X: TDoubleArray; Period: Integer): TDoubleArray;
var
  I, J, First: Integer;
  Total: Double;
begin
  CheckPeriod(Period);
  First := FirstBar([X]);
  Result := NewSeries(Length(X));
  for I := First + Period - 1 to High(X) do
  begin
    { from the last value, so that equal ones give exactly that value }
    Total := 0.0;
    for J := 1 to Period - 1 do
      Total := Total + (X[I - Period + J] - X[I]) * J;
    Result[I] := X[I] + Total / (0.5 * Period * (Period + 1.0));
  end;
end;

function Vwap(const Price, Volume: TDoubleArray;
  Period: Integer): TDoubleArray;
var
  I, J, First: Integer;
  Money, Total: Double;
begin
  CheckPeriod(Period);
  First := FirstBar([Price, Volume]);
  Result := NewSeries(Length(Price));
  for I := First + Period - 1 to High(Price) do
  begin
    Money := 0.0;
    Total := 0.0;
    for J := I - Period + 1 to I do
    begin
      Money := Money + Price[J] * Volume[J];
      Total := Total + Volume[J];
    end;
    if Total <> 0.0 then
      Result[I] := Money / Total;
  end;
end;

{ ---- Momentum ---- }

function Momentum(const X: TDoubleArray; Period: Integer): TDoubleArray;
var
  I: Integer;
begin
  CheckPeriod(Period);
  Result := NewSeries(Length(X));
  for I := FirstBar([X]) + Period to High(X) do
    Result[I] := X[I] - X[I - Period];
end;

function Roc(const X: TDoubleArray; Period: Integer): TDoubleArray;
var
  I: Integer;
begin
  CheckPeriod(Period);
  Result := NewSeries(Length(X));
  for I := FirstBar([X]) + Period to High(X) do
    Result[I] := Percent(X[I] - X[I - Period], X[I - Period]);
end;

function Rsi(const X: TDoubleArray; Period: Integer): TDoubleArray;
var
  Gains, Losses: TDoubleArray;
  I, First: Integer;
begin
  CheckPeriod(Period, 2);
  First := FirstBar([X]);
  Gains := NewSeries(Length(X));
  Losses := NewSeries(Length(X));
  for I := First + 1 to High(X) do
  begin
    Gains[I] := Math.Max(X[I] - X[I - 1], 0.0);
    Losses[I] := Math.Max(X[I - 1] - X[I], 0.0);
  end;
  Gains := WilderAverage(Gains, First + 1, Period);
  Losses := WilderAverage(Losses, First + 1, Period);
  Result := NewSeries(Length(X));
  for I := First + Period to High(X) do
    if Gains[I] + Losses[I] = 0.0 then
      Result[I] := 50.0
    else
      Result[I] := Percent(Gains[I], Gains[I] + Losses[I]);
end;

function Macd(const X: TDoubleArray; Fast, Slow, Signal: Integer):
  TMacdResult;  { entry point }
var
  FastLine, SlowLine: TDoubleArray;
  I, First, Start: Integer;
begin
  CheckPeriod(Fast);
  CheckPeriod(Signal);
  if Fast >= Slow then
    raise EIndicatorError.CreateFmt('Fast must be shorter than Slow, not ' +
      '%d and %d', [Fast, Slow]);
  First := FirstBar([X]);
  { both averages have their first value on the same bar }
  FastLine := RollingEma(X, First + Slow - Fast, Fast);
  SlowLine := RollingEma(X, First, Slow);
  Result.Macd := NewSeries(Length(X));
  Result.Hist := NewSeries(Length(X));
  Start := First + Slow - 1;
  for I := Start to High(X) do
    Result.Macd[I] := FastLine[I] - SlowLine[I];
  Result.Signal := RollingEma(Result.Macd, Math.Min(Start, Length(X)),
    Signal);
  for I := Start to High(X) do
    if I < Start + Signal - 1 then
      Result.Macd[I] := MathX.NaN
    else
      Result.Hist[I] := Result.Macd[I] - Result.Signal[I];
end;

{ Where the close lies between the lowest and highest price, in percent }
function RawStochastic(const High, Low, Close: TDoubleArray; First,
  Period: Integer): TDoubleArray;
var
  Top, Bottom: TDoubleArray;
  I: Integer;
begin
  Top := RollingExtreme(High, First, Period, 1);
  Bottom := RollingExtreme(Low, First, Period, -1);
  Result := NewSeries(Length(Close));
  for I := First + Period - 1 to System.High(Close) do
    Result[I] := Percent(Close[I] - Bottom[I], Top[I] - Bottom[I]);
end;

function Stochastic(const High, Low, Close: TDoubleArray; KPeriod, KSmooth,
  DSmooth: Integer): TStochasticResult;
var
  I, First, Start: Integer;
begin
  CheckPeriod(KPeriod);
  CheckPeriod(KSmooth);
  CheckPeriod(DSmooth);
  First := FirstBar([High, Low, Close]);
  Start := First + KPeriod - 1;
  Result.K := RollingMean(RawStochastic(High, Low, Close, First, KPeriod),
    Start, KSmooth);
  Start := Start + KSmooth - 1;
  Result.D := RollingMean(Result.K, Start, DSmooth);
  for I := Start to Math.Min(Start + DSmooth - 2, System.High(Close)) do
    Result.K[I] := MathX.NaN;
end;

function WilliamsR(const High, Low, Close: TDoubleArray;
  Period: Integer): TDoubleArray;
var
  Top, Bottom: TDoubleArray;
  I, First: Integer;
begin
  CheckPeriod(Period);
  First := FirstBar([High, Low, Close]);
  Top := RollingExtreme(High, First, Period, 1);
  Bottom := RollingExtreme(Low, First, Period, -1);
  Result := NewSeries(Length(Close));
  for I := First + Period - 1 to System.High(Close) do
    Result[I] := Percent(Close[I] - Top[I], Top[I] - Bottom[I]);
end;

function Cci(const High, Low, Close: TDoubleArray;
  Period: Integer): TDoubleArray;
var
  Price, Mean: TDoubleArray;
  I, J, First: Integer;
  Deviation: Double;
begin
  CheckPeriod(Period, 2);
  Price := TypicalPrice(High, Low, Close);
  First := FirstBar([Price]);
  Mean := RollingMean(Price, First, Period);
  Result := NewSeries(Length(Price));
  for I := First + Period - 1 to System.High(Price) do
  begin
    Deviation := 0.0;
    for J := I - Period + 1 to I do
      Deviation := Deviation + Abs(Price[J] - Mean[I]);
    if Deviation = 0.0 then
      Result[I] := 0.0
    else
      Result[I] := (Price[I] - Mean[I]) / (0.015 * (Deviation / Period));
  end;
end;

{ ---- Trend ---- }

type
  { The directional movement up and down and the true range, smoothed as by
    Wilder: sums, of which each new bar takes 1 / Period away }
  TDirectional = record
    Up, Down, Range: TDoubleArray;
    First: Integer;              { the first bar with a value }
  end;

function Directional(const High, Low, Close: TDoubleArray;
  Period: Integer): TDirectional;
var
  Ranges: TDoubleArray;
  I, First: Integer;
  Up, Down, Range, Rise, Fall, Keep: Double;
begin
  CheckPeriod(Period, 2);
  First := FirstBar([High, Low, Close]);
  Ranges := TrueRange(High, Low, Close);
  Result.Up := NewSeries(Length(Close));
  Result.Down := NewSeries(Length(Close));
  Result.Range := NewSeries(Length(Close));
  Result.First := First + Period;
  Up := 0.0;
  Down := 0.0;
  Range := 0.0;
  for I := First + 1 to System.High(Close) do
  begin
    Keep := 1.0;
    if I >= Result.First then
      Keep := 1.0 - 1.0 / Period;
    Up := Up * Keep;
    Down := Down * Keep;
    Range := Range * Keep + Ranges[I];
    { only the larger of the two movements counts }
    Rise := High[I] - High[I - 1];
    Fall := Low[I - 1] - Low[I];
    if (Fall > 0.0) and (Rise < Fall) then
      Down := Down + Fall
    else if (Rise > 0.0) and (Rise > Fall) then
      Up := Up + Rise;
    if I >= Result.First then
    begin
      Result.Up[I] := Up;
      Result.Down[I] := Down;
      Result.Range[I] := Range;
    end;
  end;
end;

function PlusDi(const High, Low, Close: TDoubleArray;
  Period: Integer): TDoubleArray;
var
  D: TDirectional;
  I: Integer;
begin
  D := Directional(High, Low, Close, Period);
  Result := NewSeries(Length(Close));
  for I := D.First to System.High(Close) do
    Result[I] := Percent(D.Up[I], D.Range[I]);
end;

function MinusDi(const High, Low, Close: TDoubleArray;
  Period: Integer): TDoubleArray;
var
  D: TDirectional;
  I: Integer;
begin
  D := Directional(High, Low, Close, Period);
  Result := NewSeries(Length(Close));
  for I := D.First to System.High(Close) do
    Result[I] := Percent(D.Down[I], D.Range[I]);
end;

function Adx(const High, Low, Close: TDoubleArray;
  Period: Integer): TDoubleArray;
var
  D: TDirectional;
  I: Integer;
  Value, Index: Double;
  Moved: Boolean;
begin
  D := Directional(High, Low, Close, Period);
  Result := NewSeries(Length(Close));
  Value := 0.0;
  for I := D.First to System.High(Close) do
  begin
    Moved := D.Up[I] + D.Down[I] > 0.0;
    Index := Percent(Abs(D.Up[I] - D.Down[I]), D.Up[I] + D.Down[I]);
    if I < D.First + Period then
      Value := Value + Index / Period
    else if Moved then
      Value := (Value * (Period - 1) + Index) / Period;
    if I >= D.First + Period - 1 then
      Result[I] := Value;
  end;
end;

function SuperTrend(const High, Low, Close: TDoubleArray; Period: Integer;
  Multiplier: Double): TSuperTrendResult;  { entry point }
var
  Middle, Range: TDoubleArray;
  I, Start, Count: Integer;
  Upper, Lower, LastUpper, LastLower: Double;
begin
  if Math.IsNan(Multiplier) or Math.IsInfinite(Multiplier) or
    (Multiplier < 0.0) then
    raise EIndicatorError.Create('the multiplier must be 0 or more');
  Range := Atr(High, Low, Close, Period);
  Middle := MedianPrice(High, Low);
  Count := Length(Close);
  Result.Trend := NewSeries(Count);
  Result.Long := NewSeries(Count);
  Result.Short := NewSeries(Count);
  Result.Direction := nil;
  SetLength(Result.Direction, Count);
  for I := 0 to Count - 1 do
    Result.Direction[I] := 1;
  Start := FirstBar([High, Low, Close]) + Period;
  LastUpper := 0.0;
  LastLower := 0.0;
  for I := Start to Count - 1 do
  begin
    Upper := Middle[I] + Multiplier * Range[I];
    Lower := Middle[I] - Multiplier * Range[I];
    if I > Start then
      if Close[I] > LastUpper then
        Result.Direction[I] := 1
      else if Close[I] < LastLower then
        Result.Direction[I] := -1
      else
      begin
        { while the trend lasts, its band does not move back }
        Result.Direction[I] := Result.Direction[I - 1];
        if Result.Direction[I] > 0 then
          Lower := Math.Max(Lower, LastLower)
        else
          Upper := Math.Min(Upper, LastUpper);
      end;
    if Result.Direction[I] > 0 then
    begin
      Result.Trend[I] := Lower;
      Result.Long[I] := Lower;
    end
    else
    begin
      Result.Trend[I] := Upper;
      Result.Short[I] := Upper;
    end;
    LastUpper := Upper;
    LastLower := Lower;
  end;
end;

{ ---- Volume ---- }

function Obv(const Close, Volume: TDoubleArray): TDoubleArray;
var
  I, First: Integer;
  Total: Double;
begin
  First := FirstBar([Close, Volume]);
  Result := NewSeries(Length(Close));
  Total := 0.0;
  for I := First to High(Close) do
  begin
    if (I = First) or (Close[I] > Close[I - 1]) then
      Total := Total + Volume[I]
    else if Close[I] < Close[I - 1] then
      Total := Total - Volume[I];
    Result[I] := Total;
  end;
end;

function Mfi(const High, Low, Close, Volume: TDoubleArray;
  Period: Integer): TDoubleArray;
var
  Price: TDoubleArray;
  I, J, First: Integer;
  Up, Down: Double;
begin
  CheckPeriod(Period, 2);
  First := FirstBar([High, Low, Close, Volume]);
  Price := TypicalPrice(High, Low, Close);
  Result := NewSeries(Length(Close));
  for I := First + Period to System.High(Close) do
  begin
    Up := 0.0;
    Down := 0.0;
    for J := I - Period + 1 to I do
      if Price[J] > Price[J - 1] then
        Up := Up + Price[J] * Volume[J]
      else if Price[J] < Price[J - 1] then
        Down := Down + Price[J] * Volume[J];
    Result[I] := Percent(Up, Up + Down);
  end;
end;

{ ---- Ranges and volatility ---- }

function MedianPrice(const High, Low: TDoubleArray): TDoubleArray;
var
  I: Integer;
begin
  Result := NewSeries(Length(High));
  for I := FirstBar([High, Low]) to System.High(High) do
    Result[I] := (High[I] + Low[I]) / 2.0;
end;

function TypicalPrice(const High, Low, Close: TDoubleArray): TDoubleArray;
var
  I: Integer;
begin
  Result := NewSeries(Length(High));
  for I := FirstBar([High, Low, Close]) to System.High(High) do
    Result[I] := (High[I] + Low[I] + Close[I]) / 3.0;
end;

function TrueRange(const High, Low, Close: TDoubleArray): TDoubleArray;
var
  I: Integer;
begin
  Result := NewSeries(Length(Close));
  for I := FirstBar([High, Low, Close]) + 1 to System.High(Close) do
    Result[I] := Math.Max(High[I] - Low[I], Math.Max(
      Abs(High[I] - Close[I - 1]), Abs(Low[I] - Close[I - 1])));
end;

function Atr(const High, Low, Close: TDoubleArray;
  Period: Integer): TDoubleArray;
var
  First: Integer;
begin
  CheckPeriod(Period);
  First := FirstBar([High, Low, Close]);
  Result := WilderAverage(TrueRange(High, Low, Close), First + 1, Period);
end;

function Natr(const High, Low, Close: TDoubleArray;
  Period: Integer): TDoubleArray;
var
  I: Integer;
begin
  Result := Atr(High, Low, Close, Period);
  for I := FirstBar([High, Low, Close]) + Period to System.High(Close) do
    Result[I] := Percent(Result[I], Close[I]);
end;

function StdDev(const X: TDoubleArray; Period, Ddof: Integer): TDoubleArray;
  { entry point }
var
  Mean: TDoubleArray;
  I, J, First: Integer;
  Total: Double;
begin
  CheckPeriod(Period);
  if (Ddof < 0) or (Ddof >= Period) then
    raise EIndicatorError.CreateFmt('Ddof must be from 0 to %d, not %d',
      [Period - 1, Ddof]);
  First := FirstBar([X]);
  Mean := RollingMean(X, First, Period);
  Result := NewSeries(Length(X));
  for I := First + Period - 1 to High(X) do
  begin
    Total := 0.0;
    for J := I - Period + 1 to I do
      Total := Total + Sqr(X[J] - Mean[I]);
    Result[I] := Sqrt(Total / (Period - Ddof));
  end;
end;

function Bollinger(const X: TDoubleArray; Period: Integer;
  Width: Double): TBandsResult;
var
  Deviation: TDoubleArray;
  I: Integer;
begin
  Deviation := StdDev(X, Period, 0);
  Result.Middle := Sma(X, Period);
  Result.Upper := NewSeries(Length(X));
  Result.Lower := NewSeries(Length(X));
  for I := FirstBar([X]) + Period - 1 to High(X) do
  begin
    Result.Upper[I] := Result.Middle[I] + Width * Deviation[I];
    Result.Lower[I] := Result.Middle[I] - Width * Deviation[I];
  end;
end;

function ZScore(const X: TDoubleArray; Period: Integer): TDoubleArray;
var
  Mean, Deviation: TDoubleArray;
  I: Integer;
begin
  CheckPeriod(Period, 2);
  Mean := Sma(X, Period);
  Deviation := StdDev(X, Period);
  Result := NewSeries(Length(X));
  for I := FirstBar([X]) + Period - 1 to High(X) do
    if Deviation[I] > 0.0 then
      Result[I] := (X[I] - Mean[I]) / Deviation[I];
end;

function Highest(const X: TDoubleArray; Period: Integer): TDoubleArray;
begin
  CheckPeriod(Period);
  Result := RollingExtreme(X, FirstBar([X]), Period, 1);
end;

function Lowest(const X: TDoubleArray; Period: Integer): TDoubleArray;
begin
  CheckPeriod(Period);
  Result := RollingExtreme(X, FirstBar([X]), Period, -1);
end;

function Volatility(const X: TDoubleArray; Period: Integer;
  PeriodsPerYear: Double): TDoubleArray;
var
  I, First: Integer;
begin
  CheckPeriod(Period, 2);
  First := FirstBar([X]);
  Result := StdDev(SimpleReturns(X), Period);
  for I := First + Period to High(X) do
    Result[I] := Result[I] * Sqrt(PeriodsPerYear);
end;

function Parkinson(const High, Low: TDoubleArray; Period: Integer;
  PeriodsPerYear: Double): TDoubleArray;  { entry point }
var
  Squares: TDoubleArray;
  I, First: Integer;
begin
  CheckPeriod(Period);
  First := FirstBar([High, Low]);
  Squares := NewSeries(Length(High));
  for I := First to System.High(High) do
  begin
    if (High[I] <= 0.0) or (Low[I] <= 0.0) then
      raise EIndicatorError.CreateFmt('price of 0 or less at bar %d', [I]);
    Squares[I] := Sqr(Ln(High[I] / Low[I])) / (4.0 * Ln(2.0));
  end;
  Result := RollingMean(Squares, First, Period);
  for I := First + Period - 1 to System.High(High) do
    { the rest of a rounding must not become a negative mean }
    Result[I] := Sqrt(PeriodsPerYear * Math.Max(Result[I], 0.0));
end;

function Standardize(const X: TDoubleArray): TDoubleArray;
var
  I, First, Count: Integer;
  Mean, Deviation: TDoubleArray;
begin
  First := FirstBar([X]);
  Count := Length(X) - First;
  Result := NewSeries(Length(X));
  if Count < 2 then
    Exit;
  { one window over all values }
  Mean := RollingMean(X, First, Count);
  Deviation := StdDev(X, Count);
  if Deviation[High(X)] > 0.0 then
    for I := First to High(X) do
      Result[I] := (X[I] - Mean[High(X)]) / Deviation[High(X)];
end;

{ ---- Returns ---- }

function SimpleReturns(const X: TDoubleArray; Periods: Integer):
  TDoubleArray;  { entry point }
var
  I: Integer;
begin
  CheckPeriod(Periods);
  Result := NewSeries(Length(X));
  for I := FirstBar([X]) + Periods to High(X) do
  begin
    if X[I - Periods] = 0.0 then
      raise EIndicatorError.CreateFmt('no return on the price 0 at bar %d',
        [I - Periods]);
    Result[I] := X[I] / X[I - Periods] - 1.0;
  end;
end;

function LogReturns(const X: TDoubleArray; Periods: Integer): TDoubleArray;
  { entry point }
var
  I, First: Integer;
begin
  CheckPeriod(Periods);
  First := FirstBar([X]);
  Result := NewSeries(Length(X));
  for I := First to High(X) do
  begin
    if X[I] <= 0.0 then
      raise EIndicatorError.CreateFmt('price of 0 or less at bar %d', [I]);
    if I >= First + Periods then
      Result[I] := Ln(X[I] / X[I - Periods]);
  end;
end;

function ForwardReturns(const X: TDoubleArray; Periods: Integer):
  TDoubleArray;
var
  Past: TDoubleArray;
  I: Integer;
begin
  Past := SimpleReturns(X, Periods);
  Result := NewSeries(Length(X));
  for I := 0 to High(X) - Periods do
    Result[I] := Past[I + Periods];
end;

{ ---- Signals ---- }

function CrossedAbove(const A, B: TDoubleArray): TSignalArray;
  { entry point }
var
  I: Integer;
  WasBelow: Boolean;
begin
  if Length(A) <> Length(B) then
    raise EIndicatorError.CreateFmt('series of different length: %d and ' +
      '%d values', [Length(A), Length(B)]);
  Result := nil;
  SetLength(Result, Length(A));
  WasBelow := False;
  for I := 0 to High(A) do
  begin
    Result[I] := False;
    if Math.IsNan(A[I]) or Math.IsNan(B[I]) then
      WasBelow := False
    else if A[I] < B[I] then
      WasBelow := True
    else if A[I] > B[I] then
    begin
      Result[I] := WasBelow;
      WasBelow := False;
    end;
  end;
end;

function Constant(Value: Double; Count: Integer): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I] := Value;
end;

function CrossedAbove(const A: TDoubleArray; Level: Double): TSignalArray;
begin
  Result := CrossedAbove(A, Constant(Level, Length(A)));
end;

function CrossedBelow(const A, B: TDoubleArray): TSignalArray;
begin
  Result := CrossedAbove(B, A);
end;

function CrossedBelow(const A: TDoubleArray; Level: Double): TSignalArray;
begin
  Result := CrossedAbove(Constant(Level, Length(A)), A);
end;

function HasValue(const X: TDoubleArray): TSignalArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(X));
  for I := 0 to High(X) do
    Result[I] := not Math.IsNan(X[I]);
end;

function ShiftSignals(const S: TSignalArray; Bars: Integer): TSignalArray;
  { entry point }
var
  I: Integer;
begin
  if Bars < 0 then
    raise EIndicatorError.Create('a signal cannot be acted on before it ' +
      'is known');
  Result := nil;
  SetLength(Result, Length(S));
  for I := 0 to High(S) do
    Result[I] := (I >= Bars) and S[I - Bars];
end;

{ ---- Bars ---- }

function PriceBars(const Open, High, Low, Close, Volume: TDoubleArray):
  TPriceBars;
begin
  Result.Open := Open;
  Result.High := High;
  Result.Low := Low;
  Result.Close := Close;
  Result.Volume := Volume;
end;

function SliceBars(const Bars: TPriceBars; First, Last: Integer): TPriceBars;
  { entry point }

  function Part(const X: TDoubleArray): TDoubleArray;
  begin
    if X = nil then
      Exit(nil);
    if (First < 0) or (Last > High(X)) or (Last < First) then
      raise EIndicatorError.CreateFmt('no bars %d to %d in a series of %d',
        [First, Last, Length(X)]);
    Result := Copy(X, First, Last - First + 1);
  end;

begin
  Result.Open := Part(Bars.Open);
  Result.High := Part(Bars.High);
  Result.Low := Part(Bars.Low);
  Result.Close := Part(Bars.Close);
  Result.Volume := Part(Bars.Volume);
end;

end.
