unit RiskMetrics;

{ RiskMetrics - performance and risk of a series of returns: Sharpe,
  Sortino, Calmar and Omega ratio, drawdowns, value at risk, alpha and
  beta and others.

  What "Python for Algorithmic Trading Cookbook" takes from Empyrical and
  Pyfolio (chapters 9 and 12). Written from the definitions, not
  translated; the conventions are those of empyrical-reloaded 0.7.3 and
  pyfolio-reloaded 0.10.3, whose results the tests compare with.

  Returns are simple ones, 0.01 for one percent, one for each period.
  Missing values, such as the first one of a pct_change, are left out;
  infinite ones raise ERiskError. PeriodsPerYear is 252 for trading days,
  52 for weeks, 12 for months; 1 leaves a ratio as it is.

  A result that has no meaning is NaN: too few returns, a Sharpe ratio of
  returns that are all equal, a Calmar ratio without a drawdown. The Omega
  ratio of returns that are never negative is infinite.

  Differences from Empyrical:
    - AnnualReturn counts the returns that are there; Empyrical counts
      missing ones as periods too.
    - Ratios whose divisor is 0 are NaN, not infinite.
    - Alpha and Beta leave out a period when either of the returns is
      missing.

  Goldens: src/backtest_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  ERiskError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;

  { A fall from a peak: the numbers of the periods. Peak is the last one
    before the fall, or 0 when the first return is part of it. }
  TDrawdown = record
    Peak, Valley: Integer;
    Recovery: Integer;           { -1 while the peak is not reached again }
    Depth: Double;               { -0.2 for a loss of 20 percent }
  end;
  TDrawdownArray = array of TDrawdown;

{ ---- Returns ---- }
{ ep.cum_returns(R, Start): with Start 0 the return since the beginning,
  else the value of an investment of Start }
function CumReturns(const R: TDoubleArray; Start: Double = 0): TDoubleArray;
{ ep.cum_returns_final }
function TotalReturn(const R: TDoubleArray): Double;
{ ep.annual_return, the compound annual growth rate }
function AnnualReturn(const R: TDoubleArray;
  PeriodsPerYear: Double = 252): Double;

{ ---- Risk ---- }
{ ep.annual_volatility }
function AnnualVolatility(const R: TDoubleArray;
  PeriodsPerYear: Double = 252): Double;
{ ep.downside_risk }
function DownsideRisk(const R: TDoubleArray; Required: Double = 0;
  PeriodsPerYear: Double = 252): Double;
{ ep.value_at_risk and conditional_value_at_risk: the return that the worst
  Cutoff of all periods stay below, and the mean of those }
function ValueAtRisk(const R: TDoubleArray; Cutoff: Double = 0.05): Double;
function ConditionalValueAtRisk(const R: TDoubleArray;
  Cutoff: Double = 0.05): Double;
{ ep.tail_ratio: the 95th percentile over the 5th }
function TailRatio(const R: TDoubleArray): Double;
{ scipy.stats.skew and kurtosis (0 for a normal distribution) }
function ReturnSkew(const R: TDoubleArray): Double;
function ReturnKurtosis(const R: TDoubleArray): Double;

{ ---- Drawdowns ---- }
{ ep.drawdown_series: 0 at a peak, below it the loss since then }
function DrawdownSeries(const R: TDoubleArray): TDoubleArray;
{ ep.max_drawdown }
function MaxDrawdown(const R: TDoubleArray): Double;
{ pf.timeseries.get_top_drawdowns: the deepest first }
function TopDrawdowns(const R: TDoubleArray;
  Count: Integer = 10): TDrawdownArray;

{ ---- Ratios ---- }
{ ep.sharpe_ratio; RiskFree is a return per period }
function SharpeRatio(const R: TDoubleArray; RiskFree: Double = 0;
  PeriodsPerYear: Double = 252): Double;
{ ep.sortino_ratio }
function SortinoRatio(const R: TDoubleArray; Required: Double = 0;
  PeriodsPerYear: Double = 252): Double;
{ ep.calmar_ratio }
function CalmarRatio(const R: TDoubleArray;
  PeriodsPerYear: Double = 252): Double;
{ ep.omega_ratio; Required is a return per year }
function OmegaRatio(const R: TDoubleArray; RiskFree: Double = 0;
  Required: Double = 0; PeriodsPerYear: Double = 252): Double;
{ ep.stability_of_timeseries: R squared of a line through the logarithm of
  the value }
function Stability(const R: TDoubleArray): Double;

{ ---- Against a benchmark ---- }
{ ep.beta, alpha and excess_sharpe }
function Beta(const R, Benchmark: TDoubleArray): Double;
function Alpha(const R, Benchmark: TDoubleArray; RiskFree: Double = 0;
  PeriodsPerYear: Double = 252): Double;
function ExcessSharpe(const R, Benchmark: TDoubleArray): Double;

{ ---- Moving windows ---- }
{ pf.timeseries.rolling_volatility and rolling_sharpe; the window counts
  missing values, and has no result then }
function RollingVolatility(const R: TDoubleArray; Window: Integer = 66;
  PeriodsPerYear: Double = 252): TDoubleArray;
function RollingSharpe(const R: TDoubleArray; Window: Integer = 66;
  PeriodsPerYear: Double = 252): TDoubleArray;

implementation

uses
  Math, MathX, StatsModels;

{ ---- Private helpers ---- }

procedure CheckFinite(const R: TDoubleArray);  { entry point }
var
  I: Integer;
begin
  for I := 0 to High(R) do
    if Math.IsInfinite(R[I]) then
      raise ERiskError.CreateFmt('infinite return at period %d', [I]);
end;

{ The returns that are there, less Minus }
function Present(const R: TDoubleArray; Minus: Double = 0.0): TDoubleArray;
var
  I, Count: Integer;
begin
  CheckFinite(R);
  Result := nil;
  SetLength(Result, Length(R));
  Count := 0;
  for I := 0 to High(R) do
    if not Math.IsNan(R[I]) then
    begin
      Result[Count] := R[I] - Minus;
      Inc(Count);
    end;
  SetLength(Result, Count);
end;

{ The sum of the powers of the distances from the mean }
function Moment(const X: TDoubleArray; Mean: Double; Power: Integer): Double;
var
  I: Integer;
begin
  Result := 0.0;
  for I := 0 to High(X) do
    Result := Result + Math.IntPower(X[I] - Mean, Power);
end;

{ Whether there are two values that differ }
function Varies(const X: TDoubleArray): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to High(X) do
    if X[I] <> X[0] then
      Exit(True);
end;

{ Sample standard deviation, exactly 0 for equal values; NaN of less than
  two }
function Deviation(const X: TDoubleArray): Double;
begin
  if Length(X) < 2 then
    Exit(MathX.NaN);
  if not Varies(X) then
    Exit(0.0);
  Result := Sqrt(Moment(X, StatsModels.StatsMean(X), 2) / High(X));
end;

{ A / B, and NaN when that has no meaning }
function Ratio(A, B: Double): Double;
begin
  if Math.IsNan(A) or Math.IsNan(B) then
    Exit(MathX.NaN);
  if B = 0.0 then
    Exit(MathX.NaN);
  Result := A / B;
end;

{ np.percentile(X, 100 * Q) }
function Quantile(const X: TDoubleArray; Q: Double): Double;
var
  Order: TIntArray;
  Place: Double;
  I: Integer;
begin
  if X = nil then
    Exit(MathX.NaN);
  Order := StatsModels.StatsArgSort(X);
  Place := Q * High(X);
  I := Math.Min(Trunc(Place), High(X));
  Result := X[Order[I]];
  if I < High(X) then
    Result := Result + (X[Order[I + 1]] - Result) * (Place - I);
end;

procedure CheckCutoff(Cutoff: Double);  { entry point }
begin
  if Math.IsNan(Cutoff) or (Cutoff < 0.0) or (Cutoff > 1.0) then
    raise ERiskError.Create('the cutoff must be from 0 to 1');
end;

{ ---- Returns ---- }

function CumReturns(const R: TDoubleArray; Start: Double): TDoubleArray;
var
  I: Integer;
  Value: Double;
begin
  CheckFinite(R);
  Result := nil;
  SetLength(Result, Length(R));
  Value := 1.0;
  for I := 0 to High(R) do
  begin
    if not Math.IsNan(R[I]) then
      Value := Value * (1.0 + R[I]);
    if Start = 0.0 then
      Result[I] := Value - 1.0
    else
      Result[I] := Value * Start;
  end;
end;

function TotalReturn(const R: TDoubleArray): Double;
var
  Sums: TDoubleArray;
begin
  Sums := CumReturns(Present(R));
  if Sums = nil then
    Exit(MathX.NaN);
  Result := Sums[High(Sums)];
end;

function AnnualReturn(const R: TDoubleArray; PeriodsPerYear: Double):
  Double;
var
  Value: Double;
begin
  Value := 1.0 + TotalReturn(R);
  if Math.IsNan(Value) then
    Exit(Value);
  if Value < 0.0 then
    Exit(MathX.NaN);
  Result := Math.Power(Value, PeriodsPerYear / Length(Present(R))) - 1.0;
end;

{ ---- Risk ---- }

function AnnualVolatility(const R: TDoubleArray;
  PeriodsPerYear: Double): Double;
begin
  Result := Deviation(Present(R)) * Sqrt(PeriodsPerYear);
end;

function DownsideRisk(const R: TDoubleArray; Required: Double;
  PeriodsPerYear: Double): Double;
var
  X: TDoubleArray;
  I: Integer;
begin
  X := Present(R, Required);
  if X = nil then
    Exit(MathX.NaN);
  Result := 0.0;
  for I := 0 to High(X) do
    Result := Result + Sqr(Math.Min(X[I], 0.0));
  Result := Sqrt(Result / Length(X) * PeriodsPerYear);
end;

function ValueAtRisk(const R: TDoubleArray; Cutoff: Double): Double;
begin
  CheckCutoff(Cutoff);
  Result := Quantile(Present(R), Cutoff);
end;

function ConditionalValueAtRisk(const R: TDoubleArray;
  Cutoff: Double): Double;
var
  X: TDoubleArray;
  Order: TIntArray;
  I, Last: Integer;
begin
  CheckCutoff(Cutoff);
  X := Present(R);
  if X = nil then
    Exit(MathX.NaN);
  Order := StatsModels.StatsArgSort(X);
  Last := Trunc(High(X) * Cutoff);
  Result := 0.0;
  for I := 0 to Last do
    Result := Result + X[Order[I]] / (Last + 1);
end;

function TailRatio(const R: TDoubleArray): Double;
var
  X: TDoubleArray;
begin
  X := Present(R);
  Result := Ratio(Abs(Quantile(X, 0.95)), Abs(Quantile(X, 0.05)));
end;

function ReturnSkew(const R: TDoubleArray): Double;
var
  X: TDoubleArray;
  Mean, Variance: Double;
begin
  X := Present(R);
  if not Varies(X) then
    Exit(MathX.NaN);
  Mean := StatsModels.StatsMean(X);
  Variance := Moment(X, Mean, 2) / Length(X);
  Result := Ratio(Moment(X, Mean, 3) / Length(X), Variance * Sqrt(Variance));
end;

function ReturnKurtosis(const R: TDoubleArray): Double;
var
  X: TDoubleArray;
  Mean, Variance: Double;
begin
  X := Present(R);
  if not Varies(X) then
    Exit(MathX.NaN);
  Mean := StatsModels.StatsMean(X);
  Variance := Moment(X, Mean, 2) / Length(X);
  Result := Ratio(Moment(X, Mean, 4) / Length(X), Sqr(Variance)) - 3.0;
end;

{ ---- Drawdowns ---- }

function DrawdownSeries(const R: TDoubleArray): TDoubleArray;
var
  I: Integer;
  Peak: Double;
begin
  Result := CumReturns(R, 1.0);
  Peak := 1.0;
  for I := 0 to High(Result) do
  begin
    Peak := Math.Max(Peak, Result[I]);
    Result[I] := (Result[I] - Peak) / Peak;
  end;
end;

function MaxDrawdown(const R: TDoubleArray): Double;
var
  X: TDoubleArray;
begin
  X := DrawdownSeries(Present(R));
  if X = nil then
    Exit(MathX.NaN);
  Result := Math.MinValue(X);
end;

function TopDrawdowns(const R: TDoubleArray; Count: Integer):
  TDrawdownArray;
var
  Under, Depths: TDoubleArray;
  Order: TIntArray;
  Found: TDrawdownArray = nil;
  D: TDrawdown;
  I: Integer;
begin
  Under := DrawdownSeries(R);
  I := 0;
  while I <= High(Under) do
  begin
    if Under[I] = 0.0 then
    begin
      Inc(I);
      Continue;
    end;
    D.Peak := Math.Max(I - 1, 0);
    D.Valley := I;
    while (I <= High(Under)) and (Under[I] < 0.0) do
    begin
      if Under[I] < Under[D.Valley] then
        D.Valley := I;
      Inc(I);
    end;
    D.Depth := Under[D.Valley];
    D.Recovery := I;
    if I > High(Under) then
      D.Recovery := -1;
    SetLength(Found, Length(Found) + 1);
    Found[High(Found)] := D;
  end;
  Depths := nil;
  SetLength(Depths, Length(Found));
  for I := 0 to High(Found) do
    Depths[I] := Found[I].Depth;
  Order := StatsModels.StatsArgSort(Depths);
  Result := nil;
  SetLength(Result, Math.Max(0, Math.Min(Count, Length(Found))));
  for I := 0 to High(Result) do
    Result[I] := Found[Order[I]];
end;

{ ---- Ratios ---- }

function SharpeRatio(const R: TDoubleArray; RiskFree: Double;
  PeriodsPerYear: Double): Double;
var
  X: TDoubleArray;
begin
  X := Present(R, RiskFree);
  if X = nil then
    Exit(MathX.NaN);
  Result := Ratio(StatsModels.StatsMean(X), Deviation(X)) *
    Sqrt(PeriodsPerYear);
end;

function SortinoRatio(const R: TDoubleArray; Required: Double;
  PeriodsPerYear: Double): Double;
var
  X: TDoubleArray;
begin
  X := Present(R, Required);
  if Length(X) < 2 then
    Exit(MathX.NaN);
  Result := Ratio(StatsModels.StatsMean(X) * PeriodsPerYear,
    DownsideRisk(R, Required, PeriodsPerYear));
end;

function CalmarRatio(const R: TDoubleArray; PeriodsPerYear: Double): Double;
begin
  Result := Ratio(AnnualReturn(R, PeriodsPerYear), Abs(MaxDrawdown(R)));
end;

function OmegaRatio(const R: TDoubleArray; RiskFree, Required: Double;
  PeriodsPerYear: Double): Double;
var
  X: TDoubleArray;
  I: Integer;
  Gain, Loss, Threshold: Double;
begin
  if Required <= -1.0 then
    Exit(MathX.NaN);
  Threshold := Required;
  if PeriodsPerYear <> 1.0 then
    Threshold := Math.Power(1.0 + Required, 1.0 / PeriodsPerYear) - 1.0;
  X := Present(R, RiskFree + Threshold);
  if Length(X) < 2 then
    Exit(MathX.NaN);
  Gain := 0.0;
  Loss := 0.0;
  for I := 0 to High(X) do
    if X[I] > 0.0 then
      Gain := Gain + X[I]
    else
      Loss := Loss - X[I];
  if Loss > 0.0 then
    Result := Gain / Loss
  else if Gain > 0.0 then
    Result := Math.Infinity
  else
    Result := MathX.NaN;
end;

function Stability(const R: TDoubleArray): Double;  { entry point }
var
  X: TDoubleArray;
  I: Integer;
  Total, MeanX, MeanY, Sxx, Sxy, Syy: Double;
begin
  X := Present(R);
  if Length(X) < 2 then
    Exit(MathX.NaN);
  Total := 0.0;
  for I := 0 to High(X) do
  begin
    if X[I] <= -1.0 then
      Exit(MathX.NaN);
    Total := Total + MathX.Log1p(X[I]);
    X[I] := Total;
  end;
  MeanX := High(X) / 2.0;
  MeanY := StatsModels.StatsMean(X);
  Sxx := 0.0;
  Sxy := 0.0;
  Syy := 0.0;
  for I := 0 to High(X) do
  begin
    Sxx := Sxx + Sqr(I - MeanX);
    Sxy := Sxy + (I - MeanX) * (X[I] - MeanY);
    Syy := Syy + Sqr(X[I] - MeanY);
  end;
  Result := Ratio(Sqr(Sxy), Sxx * Syy);
end;

{ ---- Against a benchmark ---- }

{ The periods where both returns are there }
procedure Pairs(const R, Benchmark: TDoubleArray; out A, B: TDoubleArray);
  { entry point }
var
  I, Count: Integer;
begin
  if Length(R) <> Length(Benchmark) then
    raise ERiskError.CreateFmt('%d returns, but %d of the benchmark',
      [Length(R), Length(Benchmark)]);
  CheckFinite(R);
  CheckFinite(Benchmark);
  A := nil;
  B := nil;
  SetLength(A, Length(R));
  SetLength(B, Length(R));
  Count := 0;
  for I := 0 to High(R) do
    if not (Math.IsNan(R[I]) or Math.IsNan(Benchmark[I])) then
    begin
      A[Count] := R[I];
      B[Count] := Benchmark[I];
      Inc(Count);
    end;
  SetLength(A, Count);
  SetLength(B, Count);
end;

function Beta(const R, Benchmark: TDoubleArray): Double;
var
  A, B: TDoubleArray;
  I: Integer;
  Mean, Together, Alone: Double;
begin
  Pairs(R, Benchmark, A, B);
  if not Varies(B) then
    Exit(MathX.NaN);
  Mean := StatsModels.StatsMean(B);
  Together := 0.0;
  Alone := 0.0;
  for I := 0 to High(A) do
  begin
    Together := Together + (B[I] - Mean) * A[I];
    Alone := Alone + Sqr(B[I] - Mean);
  end;
  Result := Ratio(Together, Alone);
end;

function Alpha(const R, Benchmark: TDoubleArray; RiskFree: Double;
  PeriodsPerYear: Double): Double;
var
  A, B: TDoubleArray;
  Slope, Rest: Double;
begin
  Slope := Beta(R, Benchmark);
  if Math.IsNan(Slope) then
    Exit(Slope);
  Pairs(R, Benchmark, A, B);
  Rest := StatsModels.StatsMean(A) - RiskFree -
    Slope * (StatsModels.StatsMean(B) - RiskFree);
  if Rest < -1.0 then
    Exit(MathX.NaN);
  Result := Math.Power(1.0 + Rest, PeriodsPerYear) - 1.0;
end;

function ExcessSharpe(const R, Benchmark: TDoubleArray): Double;
var
  A, B: TDoubleArray;
  I: Integer;
begin
  Pairs(R, Benchmark, A, B);
  for I := 0 to High(A) do
    A[I] := A[I] - B[I];
  Result := SharpeRatio(A, 0.0, 1.0);
end;

{ ---- Moving windows ---- }

type
  TWindowMeasure = function(const R: TDoubleArray;
    PeriodsPerYear: Double): Double;

function OverWindows(const R: TDoubleArray; Window: Integer;
  PeriodsPerYear: Double; Measure: TWindowMeasure): TDoubleArray;
  { entry point }
var
  Part: TDoubleArray;
  I: Integer;
begin
  if Window < 2 then
    raise ERiskError.CreateFmt('the window must be at least 2, not %d',
      [Window]);
  Result := nil;
  SetLength(Result, Length(R));
  for I := 0 to High(R) do
  begin
    Result[I] := MathX.NaN;
    if I < Window - 1 then
      Continue;
    Part := Present(Copy(R, I - Window + 1, Window));
    if Length(Part) = Window then
      Result[I] := Measure(Part, PeriodsPerYear);
  end;
end;

function PlainSharpe(const R: TDoubleArray; PeriodsPerYear: Double): Double;
begin
  Result := SharpeRatio(R, 0.0, PeriodsPerYear);
end;

function RollingVolatility(const R: TDoubleArray; Window: Integer;
  PeriodsPerYear: Double): TDoubleArray;
begin
  Result := OverWindows(R, Window, PeriodsPerYear, @AnnualVolatility);
end;

function RollingSharpe(const R: TDoubleArray; Window: Integer;
  PeriodsPerYear: Double): TDoubleArray;
begin
  Result := OverWindows(R, Window, PeriodsPerYear, @PlainSharpe);
end;

end.
