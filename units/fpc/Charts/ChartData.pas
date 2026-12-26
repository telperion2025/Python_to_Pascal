unit ChartData;

{ ChartData - the numbers behind the charts: bins, box plots, densities,
  the line through a cloud of points, bootstrap samples, and round places
  for the ticks of an axis.

  Own code after the definitions of NumPy's histogram, Matplotlib's
  boxplot_stats, SciPy's gaussian_kde, statsmodels' get_prediction and
  pandas' bootstrap_plot; the numbers agree with theirs. The unit Charts
  draws them.

  Values that are NaN are left out, as pandas does before it plots.

  Difference from seaborn: the band of a regression is the exact one of
  the straight line with normal errors, not one from resampling, so it is
  the same each time.

  Goldens: src/charts_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EChartError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;
  TStringArray = PyTypes.TStringArray;

  THistogramBins = record
    Edges: TDoubleArray;         { one more than the counts }
    Counts: TDoubleArray;
  end;
  TBoxNumbers = record
    Low, Q1, Median, Q3, High: Double;  { Low and High: the whiskers }
    Outliers: TDoubleArray;
    Count: Integer;
  end;
  TCurve = record
    X, Y: TDoubleArray;
  end;
  TRegressionLine = record
    Slope, Intercept: Double;
    Correlation: Double;
    { the line and its band at evenly spaced places }
    X, Y, Low, High: TDoubleArray;
  end;
  TBootstrap = record
    Means, Medians, MidRanges: TDoubleArray;
  end;

{ X without the missing values }
function Present(const X: TDoubleArray): TDoubleArray;
{ np.histogram(X, bins=Bins) }
function Histogram(const X: TDoubleArray; Bins: Integer = 10):
  THistogramBins;
{ matplotlib.cbook.boxplot_stats(X): whiskers at the last values within
  Whisker quartile distances of the box }
function BoxNumbers(const X: TDoubleArray; Whisker: Double = 1.5):
  TBoxNumbers;
{ scipy.stats.gaussian_kde(X) at Points places from Cut bandwidths below
  the smallest value to as many above the largest }
function Density(const X: TDoubleArray; Points: Integer = 200;
  Cut: Double = 3): TCurve;
{ The least squares line through the points, with the band in which the
  mean of Y lies with this confidence }
function Regression(const X, Y: TDoubleArray; Confidence: Double = 0.95;
  Points: Integer = 100): TRegressionLine;
{ pd.plotting.bootstrap_plot: the mean, median and midrange of Samples
  random picks of Size values each; the picks are those of Python's random
  after random.seed(Seed) }
function BootstrapSamples(const X: TDoubleArray; Seed: Int64;
  Size: Integer = 50; Samples: Integer = 500): TBootstrap;
{ The place below which a share P of Student's distribution lies }
function StudentQuantile(P, Freedom: Double): Double;
{ Round numbers from Lo to Hi, at most Count of them: steps of 1, 2, 2.5
  or 5 times a power of ten }
function RoundTicks(Lo, Hi: Double; Count: Integer = 6): TDoubleArray;
{ The first days of months or years, or days, from Lo to Hi, with labels
  as long as the step needs: 2024, 2024-03 or 2024-03-15 }
function DateTicks(Lo, Hi: TDateTime; Count: Integer;
  out Labels: TStringArray): TDoubleArray;

implementation

uses
  Math, DateUtils, MathX, RandomX;

function Present(const X: TDoubleArray): TDoubleArray;
var
  I, N: Integer;
begin
  Result := nil;
  SetLength(Result, Length(X));
  N := 0;
  for I := 0 to High(X) do
    if not Math.IsNan(X[I]) then
    begin
      Result[N] := X[I];
      Inc(N);
    end;
  SetLength(Result, N);
end;

{ The values that are there; at least Least of them, none infinite }
function Values(const X: TDoubleArray; Least: Integer): TDoubleArray;
  { entry point }
var
  I: Integer;
begin
  Result := Present(X);
  if Length(Result) < Least then
    raise EChartError.CreateFmt('%d values where %d are needed',
      [Length(Result), Least]);
  for I := 0 to High(Result) do
    if Math.IsInfinite(Result[I]) then
      raise EChartError.Create('an infinite value');
end;

procedure Sort(var X: TDoubleArray);

  procedure Part(L, R: Integer);
  var
    I, J: Integer;
    Middle, Swap: Double;
  begin
    I := L;
    J := R;
    { the value in the middle, not a copy of its place, as that may move }
    Middle := X[L + (R - L) div 2];
    repeat
      while X[I] < Middle do
        Inc(I);
      while X[J] > Middle do
        Dec(J);
      if I <= J then
      begin
        Swap := X[I];
        X[I] := X[J];
        X[J] := Swap;
        Inc(I);
        Dec(J);
      end;
    until I > J;
    if L < J then
      Part(L, J);
    if I < R then
      Part(I, R);
  end;

begin
  if Length(X) > 1 then
    Part(0, High(X));
end;

{ np.percentile of sorted values }
function SortedQuantile(const X: TDoubleArray; Q: Double): Double;
var
  Place, Part: Double;
  I: Integer;
begin
  Place := Q * High(X);
  { the place between two values; rounding must not lead beyond the end }
  I := Math.Min(Trunc(Place), High(X));
  Part := Place - I;
  Result := X[I];
  if I < High(X) then
    Result := Result + (X[I + 1] - X[I]) * Part;
end;

function Histogram(const X: TDoubleArray; Bins: Integer): THistogramBins;
  { entry point }
var
  V: TDoubleArray;
  I, K: Integer;
  Lo, Hi: Double;
{ the rules of np.histogram }
begin
  if Bins < 1 then
    raise EChartError.Create('Bins must be 1 or more');
  V := Values(X, 1);
  Lo := V[0];
  Hi := V[0];
  for I := 1 to High(V) do
  begin
    Lo := Math.Min(Lo, V[I]);
    Hi := Math.Max(Hi, V[I]);
  end;
  { one value alone gets a range of 1 around it }
  if Lo = Hi then
  begin
    Lo := Lo - 0.5;
    Hi := Hi + 0.5;
  end;
  Result := Default(THistogramBins);
  SetLength(Result.Edges, Bins + 1);
  SetLength(Result.Counts, Bins);
  for I := 0 to Bins - 1 do
  begin
    Result.Edges[I] := Lo + I * ((Hi - Lo) / Bins);
    Result.Counts[I] := 0.0;
  end;
  { exactly the highest value, without rounding }
  Result.Edges[Bins] := Hi;
  for I := 0 to High(V) do
  begin
    { a first guess by division; the last edge belongs to the last bin }
    K := Math.Min(Trunc((V[I] - Lo) / (Hi - Lo) * Bins), Bins - 1);
    { rounding may have put it one bin too far }
    if (K > 0) and (V[I] < Result.Edges[K]) then
      Dec(K)
    else if (K < Bins - 1) and (V[I] >= Result.Edges[K + 1]) then
      Inc(K);
    Result.Counts[K] := Result.Counts[K] + 1.0;
  end;
end;

function BoxNumbers(const X: TDoubleArray; Whisker: Double): TBoxNumbers;
var
  V: TDoubleArray;
  I, N: Integer;
  Reach: Double;
begin
  V := Values(X, 1);
  Sort(V);
  Result := Default(TBoxNumbers);
  Result.Count := Length(V);
  Result.Q1 := SortedQuantile(V, 0.25);
  Result.Median := SortedQuantile(V, 0.5);
  Result.Q3 := SortedQuantile(V, 0.75);
  { the farthest that a whisker may reach }
  Reach := Whisker * (Result.Q3 - Result.Q1);
  Result.Low := Result.Q1;
  Result.High := Result.Q3;
  { the whisker ends at a value, the lowest one within reach }
  for I := 0 to High(V) do
    if V[I] >= Result.Q1 - Reach then
    begin
      Result.Low := Math.Min(V[I], Result.Q1);
      Break;
    end;
  { the same from above }
  for I := High(V) downto 0 do
    if V[I] <= Result.Q3 + Reach then
    begin
      Result.High := Math.Max(V[I], Result.Q3);
      Break;
    end;
  N := 0;
  SetLength(Result.Outliers, Length(V));
  { all beyond the whiskers }
  for I := 0 to High(V) do
    if (V[I] < Result.Low) or (V[I] > Result.High) then
    begin
      Result.Outliers[N] := V[I];
      Inc(N);
    end;
  SetLength(Result.Outliers, N);
end;

function MeanOf(const X: TDoubleArray): Double;
var
  I: Integer;
begin
  Result := 0.0;
  for I := 0 to High(X) do
    Result := Result + X[I];
  Result := Result / Length(X);
end;

{ The sum of (X - its mean) * (Y - its mean) }
function Products(const X, Y: TDoubleArray): Double;
var
  I: Integer;
  MeanX, MeanY: Double;
begin
  MeanX := MeanOf(X);
  MeanY := MeanOf(Y);
  Result := 0.0;
  for I := 0 to High(X) do
    Result := Result + (X[I] - MeanX) * (Y[I] - MeanY);
end;

function Density(const X: TDoubleArray; Points: Integer;
  Cut: Double): TCurve;  { entry point }
var
  V: TDoubleArray;
  I, J: Integer;
  Width, Lo, Hi, Sum: Double;
begin
  if Points < 2 then
    raise EChartError.Create('Points must be 2 or more');
  V := Values(X, 2);
  Sort(V);
  { Scott's rule }
  { the standard deviation times N to the power of -1/5 }
  Width := Sqrt(Products(V, V) / High(V)) * Math.Power(Length(V), -0.2);
  if Width <= 0.0 then
    raise EChartError.Create('all values are equal');
  { beyond the outermost values the curve goes on for a while }
  Lo := V[0] - Cut * Width;
  Hi := V[High(V)] + Cut * Width;
  Result := Default(TCurve);
  SetLength(Result.X, Points);
  SetLength(Result.Y, Points);
  for I := 0 to Points - 1 do
  begin
    Result.X[I] := Lo + (Hi - Lo) * I / (Points - 1);
    Sum := 0.0;
    { a small normal curve around each value; their mean is the density }
    for J := 0 to High(V) do
      Sum := Sum + Exp(-0.5 * Sqr((Result.X[I] - V[J]) / Width));
    { so that the area below the curve is 1 }
    Result.Y[I] := Sum / (Length(V) * Width * Sqrt(2.0 * Pi));
  end;
end;

{ The regularized incomplete beta function, by its continued fraction }
function BetaShare(A, B, X: Double): Double;
const
  Tiny = 1e-300;
var
  M: Integer;
  C, D, F, Term, Front: Double;
begin
  if X <= 0.0 then
    Exit(0.0);
  if X >= 1.0 then
    Exit(1.0);
  { the fraction converges fast on one side only; the other one by symmetry }
  if X > (A + 1.0) / (A + B + 2.0) then
    Exit(1.0 - BetaShare(B, A, 1.0 - X));
  { by logarithms, as the gamma function itself would overflow }
  Front := Exp(MathX.Lgamma(A + B) - MathX.Lgamma(A) - MathX.Lgamma(B) +
    A * Ln(X) + B * Ln(1.0 - X)) / A;
  { the method of Lentz: numerator and denominator side by side }
  C := 1.0;
  D := 1.0 / Math.Max(1.0 - (A + B) * X / (A + 1.0), Tiny);
  F := D;
  for M := 1 to 500 do
  begin
    { the even step of the fraction }
    Term := M * (B - M) * X / ((A + 2.0 * M - 1.0) * (A + 2.0 * M));
    D := 1.0 + Term * D;
    { a zero would stop the method, so it is replaced by something tiny }
    if Abs(D) < Tiny then
      D := Tiny;
    C := 1.0 + Term / C;
    if Abs(C) < Tiny then
      C := Tiny;
    D := 1.0 / D;
    F := F * D * C;
    { the odd step }
    Term := -(A + M) * (A + B + M) * X / ((A + 2.0 * M) *
      (A + 2.0 * M + 1.0));
    D := 1.0 + Term * D;
    if Abs(D) < Tiny then
      D := Tiny;
    C := 1.0 + Term / C;
    if Abs(C) < Tiny then
      C := Tiny;
    D := 1.0 / D;
    F := F * D * C;
    { a further step would change nothing }
    if Abs(D * C - 1.0) < 1e-16 then
      Break;
  end;
  Result := Front * F;
end;

function StudentQuantile(P, Freedom: Double): Double;  { entry point }
var
  Tail, Lo, Hi, Middle: Double;
  I: Integer;
begin
  if not (Freedom > 0.0) or not (P > 0.0) or not (P < 1.0) then
    raise EChartError.Create('P must lie between 0 and 1 and Freedom ' +
      'above 0');
  { the middle of a symmetric distribution }
  if P = 0.5 then
    Exit(0.0);
  { only the upper side is searched, the lower one is its mirror }
  Tail := 2.0 * Math.Min(P, 1.0 - P);
  { both tails beyond T together are BetaShare(F / 2, 1 / 2, F /
    (F + T * T)) }
  Lo := 0.0;
  Hi := 1.0;
  { double the upper end until the quantile lies below it }
  while (BetaShare(Freedom / 2.0, 0.5, Freedom / (Freedom + Hi * Hi)) >
    Tail) and (Hi < 1e150) do
    Hi := Hi * 2.0;
  for I := 1 to 200 do
  begin
    { then halve the range }
    Middle := (Lo + Hi) / 2.0;
    { no number lies between the two any more }
    if (Middle <= Lo) or (Middle >= Hi) then
      Break;
    if BetaShare(Freedom / 2.0, 0.5, Freedom / (Freedom + Middle *
      Middle)) > Tail then
      { more than wanted lies beyond Middle, so the quantile is farther out }
      Lo := Middle
    else
      Hi := Middle;
  end;
  Result := (Lo + Hi) / 2.0;
  if P < 0.5 then
    Result := -Result;
end;

function Regression(const X, Y: TDoubleArray; Confidence: Double;
  Points: Integer): TRegressionLine;  { entry point }
var
  A, B: TDoubleArray;
  I, N: Integer;
  SquaresX, SquaresY, Both, Left, Error, MeanX, Lo, Hi, Half: Double;
begin
  if Length(X) <> Length(Y) then
    raise EChartError.CreateFmt('%d values of X and %d of Y', [Length(X),
      Length(Y)]);
  if Points < 2 then
    raise EChartError.Create('Points must be 2 or more');
  if not (Confidence > 0.0) or not (Confidence < 1.0) then
    raise EChartError.Create('Confidence must lie between 0 and 1');
  { the pairs that are whole }
  A := nil;
  B := nil;
  SetLength(A, Length(X));
  SetLength(B, Length(X));
  N := 0;
  for I := 0 to High(X) do
    if not Math.IsNan(X[I]) and not Math.IsNan(Y[I]) then
    begin
      A[N] := X[I];
      B[N] := Y[I];
      Inc(N);
    end;
  SetLength(A, N);
  SetLength(B, N);
  { two for the line and one more, to have an error at all }
  A := Values(A, 3);
  B := Values(B, 3);
  SquaresX := Products(A, A);
  SquaresY := Products(B, B);
  Both := Products(A, B);
  if SquaresX <= 0.0 then
    raise EChartError.Create('all values of X are equal');
  Result := Default(TRegressionLine);
  MeanX := MeanOf(A);
  { least squares }
  Result.Slope := Both / SquaresX;
  Result.Intercept := MeanOf(B) - Result.Slope * MeanX;
  { a level line has no correlation }
  Result.Correlation := MathX.NaN;
  if SquaresY > 0.0 then
    Result.Correlation := Both / Sqrt(SquaresX * SquaresY);
  Left := 0.0;
  Lo := A[0];
  Hi := A[0];
  for I := 0 to N - 1 do
  begin
    { the squares of what the line does not explain }
    Left := Left + Sqr(B[I] - Result.Intercept - Result.Slope * A[I]);
    Lo := Math.Min(Lo, A[I]);
    Hi := Math.Max(Hi, A[I]);
  end;
  { two degrees of freedom are used up by the line }
  Error := Sqrt(Left / (N - 2)) * StudentQuantile(0.5 + Confidence / 2.0,
    N - 2);
  SetLength(Result.X, Points);
  SetLength(Result.Y, Points);
  SetLength(Result.Low, Points);
  SetLength(Result.High, Points);
  for I := 0 to Points - 1 do
  begin
    Result.X[I] := Lo + (Hi - Lo) * I / (Points - 1);
    Result.Y[I] := Result.Intercept + Result.Slope * Result.X[I];
    { the line is known best at the mean of X and worse farther out }
    Half := Error * Sqrt(1.0 / N + Sqr(Result.X[I] - MeanX) / SquaresX);
    Result.Low[I] := Result.Y[I] - Half;
    Result.High[I] := Result.Y[I] + Half;
  end;
end;

function BootstrapSamples(const X: TDoubleArray; Seed: Int64; Size,
  Samples: Integer): TBootstrap;  { entry point }
var
  State: RandomX.TRandomState;
  Places: RandomX.TIndexArray;
  V, Pick: TDoubleArray;
  I, J: Integer;
begin
  V := Values(X, 1);
  if (Size < 1) or (Size > Length(V)) or (Samples < 1) then
    raise EChartError.CreateFmt('samples of %d from %d values',
      [Size, Length(V)]);
  Result := Default(TBootstrap);
  SetLength(Result.Means, Samples);
  SetLength(Result.Medians, Samples);
  SetLength(Result.MidRanges, Samples);
  { the generator of Python, so the same seed gives the same samples }
  State := Default(RandomX.TRandomState);
  RandomX.SeedInt(State, Seed);
  Pick := nil;
  SetLength(Pick, Size);
  for I := 0 to Samples - 1 do
  begin
    { without repetition within a sample, as random.sample does }
    Places := RandomX.SampleIndices(State, Length(V), Size);
    for J := 0 to Size - 1 do
      Pick[J] := V[Places[J]];
    Sort(Pick);
    Result.Means[I] := MeanOf(Pick);
    Result.Medians[I] := SortedQuantile(Pick, 0.5);
    { halfway between the lowest and the highest value }
    Result.MidRanges[I] := (Pick[0] + Pick[Size - 1]) / 2.0;
  end;
end;

function RoundTicks(Lo, Hi: Double; Count: Integer): TDoubleArray;
  { entry point }
const
  cSteps: array[0..3] of Double = (1, 2, 2.5, 5);
var
  Step, Unit10: Double;
  First, Last: Int64;
  I, K: Integer;
begin
  if Math.IsNan(Lo) or Math.IsNan(Hi) or Math.IsInfinite(Lo) or
    Math.IsInfinite(Hi) then
    raise EChartError.Create('an axis needs two ends');
  if not (Lo < Hi) or (Count < 1) then
    raise EChartError.Create('Lo must be below Hi and Count 1 or more');
  { with so little between them, the ticks could not be told apart }
  if (Hi - Lo) < 1e-12 * Math.Max(Abs(Lo), Abs(Hi)) then
    raise EChartError.Create('the ends of the axis are too close');
  Result := nil;
  { the power of 10 at or below the wanted step }
  Unit10 := Math.IntPower(10.0, Math.Floor(Math.Log10((Hi - Lo) /
    Count)));
  repeat
    { the first step that gives no more ticks than wanted }
    for K := 0 to High(cSteps) do
    begin
      Step := cSteps[K] * Unit10;
      { a tiny tolerance, so that a tick on the end itself is not lost }
      First := Math.Ceil64(Lo / Step - 1e-9);
      Last := Math.Floor64(Hi / Step + 1e-9);
      if Last - First + 1 <= Count then
      begin
        { no round number between the ends }
        if Last < First then
          Exit;
        SetLength(Result, Last - First + 1);
        for I := 0 to High(Result) do
          { a multiple of the step, without errors that add up }
          Result[I] := (First + I) * Step;
        Exit;
      end;
    end;
    { none of them: ten times as large }
    Unit10 := Unit10 * 10.0;
  until False;
end;

function DateTicks(Lo, Hi: TDateTime; Count: Integer;
  out Labels: TStringArray): TDoubleArray;  { entry point }
const
  cMonths: array[0..11] of Integer = (1, 2, 3, 6, 12, 24, 60, 120, 240,
    600, 1200, 6000);
  cDays: array[0..3] of Integer = (1, 2, 7, 14);
var
  I, K, N: Integer;
  Month, First, Last: Integer;
  Mask: string;
begin
  if not (Lo < Hi) or (Count < 1) then
    raise EChartError.Create('Lo must be before Hi and Count 1 or more');
  { the calendar of FPC begins and ends near these }
  if (Lo < EncodeDate(1, 1, 2)) or (Hi > EncodeDate(9000, 1, 1)) then
    raise EChartError.Create('dates out of range');
  Result := nil;
  Labels := nil;
  Mask := 'yyyy"-"mm"-"dd';
  { whole days as long as they fit, then months and years }
  for K := 0 to High(cDays) do
  begin
    First := Math.Ceil(Lo);
    Last := Math.Floor(Hi);
    if (Last >= First) and ((Last - First) div cDays[K] + 1 <= Count) then
    begin
      SetLength(Result, (Last - First) div cDays[K] + 1);
      for I := 0 to High(Result) do
        Result[I] := First + I * cDays[K];
      Break;
    end;
  end;
  if Result = nil then
    for K := 0 to High(cMonths) do
    begin
      { months since the year 0 }
      { rounded up to a multiple of the step, so years begin in January }
      Month := YearOf(Lo) * 12 + MonthOf(Lo) - 1;
      Month := (Month + cMonths[K] - 1) div cMonths[K] * cMonths[K];
      { the first of that month may lie before Lo }
      if EncodeDate(Month div 12, Month mod 12 + 1, 1) < Lo then
        Month := Month + cMonths[K];
      N := 0;
      SetLength(Result, Count + 1);
      { one more than allowed is tried, to see whether they fit }
      while (N <= Count) and (Month div 12 <= 9999) do
      begin
        Result[N] := EncodeDate(Month div 12, Month mod 12 + 1, 1);
        if Result[N] > Hi then
          Break;
        Inc(N);
        Month := Month + cMonths[K];
      end;
      if N <= Count then
      begin
        SetLength(Result, N);
        { months only as year and month, years only as the year }
        Mask := 'yyyy"-"mm';
        if cMonths[K] >= 12 then
          Mask := 'yyyy';
        Break;
      end;
    end;
  SetLength(Labels, Length(Result));
  for I := 0 to High(Result) do
    Labels[I] := FormatDateTime(Mask, Result[I]);
end;

end.
