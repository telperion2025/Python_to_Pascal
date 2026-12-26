unit Statistics;

{ Statistics - Free Pascal port of Python's statistics module (M1).

  Translated from CPython Lib/statistics.py (3.12 branch, SHA db108b3),
  per the Python_to_Pascal doctrine: translate the source as closely as
  possible; documented behaviour fills gaps. See NOTICE.md for attribution
  and the change summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  v0.1 scope:
    - Float-only data (open arrays of Double). Python's exact-Fraction
      machinery (_sum/_ss partials keyed by denominator) is substituted by
      MathX.Fsum (CPython math.fsum port incl. specials) plus a two-pass
      deviation sum, and dot products by MathX.SumProd; this preserves
      observable results for float inputs while avoiding a Fraction
      dependency until the BigNum unit exists. Note EMathError from
      MathX may escape mean-like entry points on intermediate overflow
      (CPython raises OverflowError there).
    - NormalDist is implemented; samples() is NormalDistSamples /
      NormalDistSamplesSeeded via RandomX.Gauss. Operator syntax and
      __repr__/__hash__ have no core analogue (named functions
      NormalDistAdd/... instead; record assignment copies state). FPC traps EInvalidOp on ordered comparisons with
      NaN: NormalDist guards NaN before comparisons, other routines in
      this unit do not yet (documented follow-up, see MathX NOTICE).
    - correlation(method='ranked') (Spearman) is implemented via a
      private _rank translation (ties averaged, ranks centred on zero);
      bisection comes from the Bisect unit.
    - Mode/Multimode support floats only (Python's nominal/string mode is
      a StringX follow-up).
    - linear_regression proportional mode is implemented as in CPython
      (uncentred fit through the origin; intercept 0.0).
    - Python optional arguments are split into separate routines
      (fmean/harmonic_mean weights -> FMeanWeighted/HarmonicMeanWeighted;
      variance/pvariance/stdev/pstdev centre -> *WithXbar/*WithMu) so the
      portable core needs no default parameters for down-porting.
    - HarmonicMean checks for negatives up front, unlike CPython's lazy
      _fail_neg: HarmonicMean([0, -1]) raises here, returns 0 in Python.
    - Stdev/Pstdev use Sqrt in Double (CPython: correctly-rounded sqrt of
      the exact fraction); results may differ by <= 1 ulp.

  Layers: this unit is entirely portable core. The FPC veneer (generic
  containers, for-in iterators) is deferred until the first unit that
  needs it. Down-port seams to document for Lisa/Mac/Turbo targets:
    - open-array parameters -> pointer+count parameters
    - default parameter values -> explicit overloads
    - dynamic arrays (TDoubleArray, out Modes/Cuts) -> caller buffers
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, RandomX, PyTypes;

type
  { Public dynamic-array type. Down-level ports substitute caller buffers. }
  TDoubleArray = PyTypes.TDoubleArray;

  { StatisticsError is a subclass of ValueError in Python; the closest
    Pascal kin is an argument-range error. }
  EStatisticsError = class(EArgumentException);

  { Result of LinearRegression (Python: namedtuple LinearRegression). }
  TLinearRegression = record
    Slope: Double;
    Intercept: Double;
  end;

  { NormalDist(mu, sigma) - Python class with __slots__; here a record
    plus functions. Create via NormalDist() so sigma >= 0 is validated;
    record assignment copies state (Python __getstate__ analogue). }
  TNormalDist = record
    Mu: Double;
    Sigma: Double;
  end;

  { quantiles(method=...): 'exclusive' (default) or 'inclusive'. }
  TQuantileMethod = (qmExclusive, qmInclusive);

  { correlation(method=...): 'linear' (default, Pearson) or 'ranked'
    (Spearman). }
  TCorrelationMethod = (cmLinear, cmRanked);

// === Measures of central tendency (averages) ===

function Mean(const Data: array of Double): Double;
function FMean(const Data: array of Double): Double;
function FMeanWeighted(const Data, Weights: array of Double): Double;
function GeometricMean(const Data: array of Double): Double;
function HarmonicMean(const Data: array of Double): Double;
function HarmonicMeanWeighted(const Data, Weights: array of Double): Double;
function Median(const Data: array of Double): Double;
function MedianLow(const Data: array of Double): Double;
function MedianHigh(const Data: array of Double): Double;
function MedianGrouped(const Data: array of Double;
  Interval: Double = 1.0): Double;
function Mode(const Data: array of Double): Double;
procedure Multimode(const Data: array of Double; out Modes: TDoubleArray);
procedure Quantiles(const Data: array of Double; out Cuts: TDoubleArray;
  N: Integer = 4; Method: TQuantileMethod = qmExclusive);

// === Measures of spread ===

function Variance(const Data: array of Double): Double;
function VarianceWithXbar(const Data: array of Double; Xbar: Double): Double;
function Pvariance(const Data: array of Double): Double;
function PvarianceWithMu(const Data: array of Double; Mu: Double): Double;
function Stdev(const Data: array of Double): Double;
function StdevWithXbar(const Data: array of Double; Xbar: Double): Double;
function Pstdev(const Data: array of Double): Double;
function PstdevWithMu(const Data: array of Double; Mu: Double): Double;

// === Statistics for relations between two inputs ===

function Covariance(const X, Y: array of Double): Double;
function Correlation(const X, Y: array of Double;
  Method: TCorrelationMethod = cmLinear): Double;
function LinearRegression(const X, Y: array of Double;
  Proportional: Boolean = False): TLinearRegression;

// === Normal distribution ===

function NormalDist(Mu: Double = 0.0; Sigma: Double = 1.0): TNormalDist;
function NormalDistFromSamples(const Data: array of Double): TNormalDist;
function NormalDistPdf(const D: TNormalDist; X: Double): Double;
function NormalDistCdf(const D: TNormalDist; X: Double): Double;
function NormalDistInvCdf(const D: TNormalDist; P: Double): Double;
procedure NormalDistQuantiles(const D: TNormalDist;
  out Cuts: TDoubleArray; N: Integer = 4);
function NormalDistOverlap(const A, B: TNormalDist): Double;
function NormalDistZscore(const D: TNormalDist; X: Double): Double;
{ samples(): Python draws via Random.gauss (stateful); the seeded form
  mirrors samples(n, seed=...) with a fresh RandomX state. }
procedure NormalDistSamples(const D: TNormalDist;
  var State: TRandomState; N: Integer; out Result: TDoubleArray);
procedure NormalDistSamplesSeeded(const D: TNormalDist; N: Integer;
  Seed: Int64; out Result: TDoubleArray);
{ Python properties .mean/.median/.mode/.stdev/.variance }
function NormalDistMean(const D: TNormalDist): Double;
function NormalDistMedian(const D: TNormalDist): Double;
function NormalDistMode(const D: TNormalDist): Double;
function NormalDistStdev(const D: TNormalDist): Double;
function NormalDistVariance(const D: TNormalDist): Double;
{ Python operator adaptations (__add__/__sub__/__mul__/__truediv__/
  __neg__/__eq__; __pos__ is the identity copy) }
function NormalDistAdd(const A, B: TNormalDist): TNormalDist;
function NormalDistAddConst(const D: TNormalDist; C: Double): TNormalDist;
function NormalDistSub(const A, B: TNormalDist): TNormalDist;
function NormalDistSubConst(const D: TNormalDist; C: Double): TNormalDist;
function NormalDistMul(const D: TNormalDist; C: Double): TNormalDist;
function NormalDistDiv(const D: TNormalDist; C: Double): TNormalDist;
function NormalDistNeg(const D: TNormalDist): TNormalDist;
function NormalDistEqual(const A, B: TNormalDist): Boolean;

implementation

uses
  Math, Bisect, MathX;

// ---- Private utilities ----------------------------------------------

{ Exact summation and dot products are delegated to the MathX unit
  (MathX.Fsum / MathX.SumProd, the CPython math.fsum / math.sumprod
  ports). }

{ _sum with a supplied centre: exact sum of squared deviations from Xbar,
  plus the count. Two-pass float translation of _ss(data, c). }
procedure SSWithCentre(const Data: array of Double; Xbar: Double;
  out SS: Double; out Count: Integer);
var
  Devs: array of Double = nil;
  I: Integer;
begin
  Count := Length(Data);
  SetLength(Devs, Count);
  { the squares are summed without rounding errors }
  for I := 0 to Count - 1 do
    Devs[I] := Sqr(Data[I] - Xbar);
  SS := FSum(Devs);
end;

{ _ss without a centre: float translation using the two-pass algorithm
  (mean first, then squared deviations) rather than Python's
  Fraction-exact count*sxx-sx*sx form, which has poor numeric properties
  once Fractions are replaced by floats. Returns mean in C and sum of
  squared deviations in SS. }
procedure SSCentred(const Data: array of Double;
  out SS: Double; out C: Double; out Count: Integer);
begin
  Count := Length(Data);
  { nothing to divide by }
  if Count = 0 then
  begin
    SS := 0.0;
    C := 0.0;
    Exit;
  end;
  C := FSum(Data) / Count;
  SSWithCentre(Data, C, SS, { out } Count);
end;

{ _fail_neg: verify no negative weights/values. }
procedure FailNeg(const Data: array of Double; const ErrMsg: string);
var
  I: Integer;
begin
  for I := 0 to High(Data) do
    if Data[I] < 0 then
      raise EStatisticsError.Create(ErrMsg);
end;

{ sorted(): private ascending quicksort (portable core; observable
  behaviour equals Python's sorted() for doubles; NaN placement is
  unspecified, as with CPython sorted() on NaN keys). Replaced the
  original O(n^2) insertion sort after bench_statistics exposed it
  (200k elements: seconds vs milliseconds); sorted output identical. }
procedure QuickSortDoubles(var A: array of Double; L, R: Integer);
var
  I, J: Integer;
  P, T: Double;
begin
  { Recurse into the smaller partition and loop on the larger, so
    recursion depth stays O(log n) even for unbalanced splits. }
  while L < R do
  begin
    I := L;
    J := R;
    { the value in the middle is the limit between the two parts }
    P := A[(L + R) div 2];
    repeat
      while A[I] < P do
        Inc(I);
      while A[J] > P do
        Dec(J);
      if I <= J then
      begin
        T := A[I];
        A[I] := A[J];
        A[J] := T;
        Inc(I);
        Dec(J);
      end;
    { all of the left part is now below all of the right part }
    until I > J;
    if (J - L) < (R - I) then
    begin
      if L < J then
        QuickSortDoubles(A, L, J);
      L := I;
    end
    else
    begin
      if I < R then
        QuickSortDoubles(A, I, R);
      R := J;
    end;
  end;
end;

procedure SortDoubles(var A: array of Double);
begin
  if Length(A) > 1 then
    QuickSortDoubles(A, Low(A), High(A));
end;

function SortedCopy(const Data: array of Double): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Data));
  for I := 0 to High(Data) do
    Result[I] := Data[I];
  SortDoubles(Result);
end;

{ _rank(data, start=Start): ranks with ties averaged (statistics.py).
  Lowest value gets rank Start; equal values share the average of the
  ranks they span. Only the correlation(method='ranked') settings are
  needed here (reverse=False, ties='average'). }
function RankData(const Data: array of Double; Start: Double): TDoubleArray;
var
  Idx: array of Integer = nil;
  N, I, J, K, GroupStart, GroupSize, TmpIdx: Integer;
  RankBase, Rank: Double;
begin
  Result := nil;
  N := Length(Data);
  SetLength(Result, N);
  SetLength(Idx, N);
  for I := 0 to N - 1 do
    Idx[I] := I;
  { insertion-sort the indices by data value; ties are averaged below }
  { only the places move, the data stays as it is }
  for I := 1 to N - 1 do
  begin
    TmpIdx := Idx[I];
    J := I - 1;
    while (J >= 0) and (Data[Idx[J]] > Data[TmpIdx]) do
    begin
      Idx[J + 1] := Idx[J];
      Dec(J);
    end;
    Idx[J + 1] := TmpIdx;
  end;
  { the first rank minus one }
  RankBase := Start - 1.0;
  GroupStart := 0;
  while GroupStart < N do
  begin
    { count how many are equal }
    GroupSize := 1;
    while (GroupStart + GroupSize < N) and
        (Data[Idx[GroupStart + GroupSize]] = Data[Idx[GroupStart]]) do
      Inc(GroupSize);
    { the middle of the ranks that they cover }
    Rank := RankBase + (GroupSize + 1) / 2.0;
    for K := GroupStart to GroupStart + GroupSize - 1 do
      Result[Idx[K]] := Rank;
    RankBase := RankBase + GroupSize;
    GroupStart := GroupStart + GroupSize;
  end;
end;

{ Bisection is delegated to the Bisect unit (BisectLeft/BisectRight);
  see MedianGrouped for the use site. }

// ---- Measures of central tendency -----------------------------------

function Mean(const Data: array of Double): Double;
var
  N: Integer;
begin
  N := Length(Data);
  if N < 1 then
    raise EStatisticsError.Create('mean requires at least one data point');
  { the exact sum, rounded only at the end }
  Result := FSum(Data) / N;
end;

function FMean(const Data: array of Double): Double;
begin
  { Python's fmean is the float fast path of mean; identical here. }
  Result := Mean(Data);
end;

function FMeanWeighted(const Data, Weights: array of Double): Double;
var
  Num, Den: Double;
begin
  if Length(Data) <> Length(Weights) then
    raise EStatisticsError.Create('data and weights must be the same length');
  if Length(Data) = 0 then
    raise EStatisticsError.Create('fmean requires at least one data point');
  Num := SumProd(Data, Weights);
  Den := FSum(Weights);
  if Den = 0.0 then
    raise EStatisticsError.Create('sum of weights must be non-zero');
  Result := Num / Den;
end;

function GeometricMean(const Data: array of Double): Double;
var
  Logs: array of Double = nil;
  I: Integer;
begin
  if Length(Data) = 0 then
    raise EStatisticsError.Create(
      'geometric mean requires a non-empty dataset containing positive numbers');
  SetLength(Logs, Length(Data));
  { the sum of the logarithms replaces the product }
  for I := 0 to High(Data) do
  begin
    { the logarithm needs a number above zero }
    if Data[I] <= 0 then
      raise EStatisticsError.Create(
        'geometric mean requires a non-empty dataset containing positive numbers');
    Logs[I] := Ln(Data[I]);
  end;
  Result := Exp(FMean(Logs));
end;

function HarmonicMean(const Data: array of Double): Double;
var
  Recips: array of Double = nil;
  I: Integer;
begin
  if Length(Data) < 1 then
    raise EStatisticsError.Create(
      'harmonic_mean requires at least one data point');
  FailNeg(Data, 'harmonic mean does not support negative values');
  SetLength(Recips, Length(Data));
  for I := 0 to High(Data) do
  begin
    if Data[I] = 0 then
    begin
      Result := 0.0;   { Python: ZeroDivisionError path returns 0 }
      Exit;
    end;
    Recips[I] := 1.0 / Data[I];
  end;
  Result := Length(Data) / FSum(Recips);
end;

function HarmonicMeanWeighted(const Data, Weights: array of Double): Double;
var
  Recips: array of Double = nil;
  SumWeights, Total: Double;
  I: Integer;
begin
  if Length(Data) < 1 then
    raise EStatisticsError.Create(
      'harmonic_mean requires at least one data point');
  if Length(Data) <> Length(Weights) then
    raise EStatisticsError.Create('Number of weights does not match data size');
  FailNeg(Weights, 'harmonic mean does not support negative values');
  FailNeg(Data, 'harmonic mean does not support negative values');
  SumWeights := FSum(Weights);
  SetLength(Recips, Length(Data));
  for I := 0 to High(Data) do
  begin
    { without weight the value does not matter, not even zero }
    if Weights[I] = 0 then
      Recips[I] := 0.0
    else if Data[I] = 0 then
    begin
      Result := 0.0;   { ZeroDivisionError path returns 0 }
      Exit;
    end
    else
      Recips[I] := Weights[I] / Data[I];
  end;
  Total := FSum(Recips);
  if Total <= 0 then
    raise EStatisticsError.Create('Weighted sum must be positive');
  Result := SumWeights / Total;
end;

function Median(const Data: array of Double): Double;
var
  S: TDoubleArray;
  N, I: Integer;
begin
  S := SortedCopy(Data);
  N := Length(S);
  if N = 0 then
    raise EStatisticsError.Create('no median for empty data');
  { one in the middle, or the middle of two }
  if N mod 2 = 1 then
    Result := S[N div 2]
  else
  begin
    I := N div 2;
    Result := (S[I - 1] + S[I]) / 2;
  end;
end;

function MedianLow(const Data: array of Double): Double;
var
  S: TDoubleArray;
  N: Integer;
begin
  S := SortedCopy(Data);
  N := Length(S);
  if N = 0 then
    raise EStatisticsError.Create('no median for empty data');
  if N mod 2 = 1 then
    Result := S[N div 2]
  else
    Result := S[N div 2 - 1];
end;

function MedianHigh(const Data: array of Double): Double;
var
  S: TDoubleArray;
  N: Integer;
begin
  S := SortedCopy(Data);
  N := Length(S);
  if N = 0 then
    raise EStatisticsError.Create('no median for empty data');
  Result := S[N div 2];
end;

function MedianGrouped(const Data: array of Double; Interval: Double): Double;
var
  S: TDoubleArray;
  N, I, J, CF, F: Integer;
  X, L: Double;
begin
  S := SortedCopy(Data);
  N := Length(S);
  if N = 0 then
    raise EStatisticsError.Create('no median for empty data');
  X := S[N div 2];
  I := BisectLeft(S, X);
  J := BisectRight(S, X, I);
  L := X - Interval / 2.0;   { lower limit of the median interval }
  CF := I;                   { cumulative frequency of preceding interval }
  F := J - I;                { number of elements in the median interval }
  { as if the values were spread evenly over the interval }
  Result := L + Interval * (N / 2 - CF) / F;
end;

function Mode(const Data: array of Double): Double;
var
  Modes: TDoubleArray;
begin
  Multimode(Data, Modes);
  if Length(Modes) = 0 then
    raise EStatisticsError.Create('no mode for empty data');
  { the first of several }
  Result := Modes[0];
end;

{ Counter(...).most_common translated as: frequency table (linear scan on a
  value/count list, preserving first-encounter order), then max count. }
procedure Multimode(const Data: array of Double; out Modes: TDoubleArray);
var
  Values: array of Double = nil;
  Counts: array of Integer = nil;
  Distinct, MaxCount, I, J: Integer;
  Found: Boolean;
begin
  { the list of different values, in the order they came }
  SetLength(Modes, 0);
  Distinct := 0;
  SetLength(Values, Length(Data));
  SetLength(Counts, Length(Data));
  for I := 0 to High(Data) do
  begin
    Found := False;
    for J := 0 to Distinct - 1 do
      if Values[J] = Data[I] then
      begin
        Inc(Counts[J]);
        Found := True;
        Break;
      end;
    if not Found then
    begin
      Values[Distinct] := Data[I];
      Counts[Distinct] := 1;
      Inc(Distinct);
    end;
  end;
  { no data at all }
  if Distinct = 0 then
    Exit;
  MaxCount := 0;
  for I := 0 to Distinct - 1 do
    if Counts[I] > MaxCount then
      MaxCount := Counts[I];
  SetLength(Modes, 0);
  for I := 0 to Distinct - 1 do
    if Counts[I] = MaxCount then
    begin
      SetLength(Modes, Length(Modes) + 1);
      Modes[High(Modes)] := Values[I];
    end;
end;

procedure Quantiles(const Data: array of Double; out Cuts: TDoubleArray;
  N: Integer; Method: TQuantileMethod);
var
  S: TDoubleArray;
  LD, M, I, J, Delta: Integer;
  Interpolated: Double;
begin
  SetLength(Cuts, 0);
  if N < 1 then
    raise EStatisticsError.Create('n must be at least 1');
  S := SortedCopy(Data);
  LD := Length(S);
  if LD < 2 then
    raise EStatisticsError.Create('must have at least two data points');
  { the smallest and the largest are part of the whole }
  if Method = qmInclusive then
  begin
    M := LD - 1;
    for I := 1 to N - 1 do
    begin
      J := (I * M) div N;
      Delta := (I * M) mod N;
      Interpolated := (S[J] * (N - Delta) + S[J + 1] * Delta) / N;
      SetLength(Cuts, Length(Cuts) + 1);
      Cuts[High(Cuts)] := Interpolated;
    end;
    Exit;
  end;
  { qmExclusive }
  { larger and smaller values are possible }
  M := LD + 1;
  for I := 1 to N - 1 do
  begin
    J := (I * M) div N;                       { rescale i to m/n }
    if J < 1 then
      J := 1
    else if J > LD - 1 then
      J := LD - 1;                            { clamp to 1 .. LD-1 }
    Delta := I * M - J * N;                   { exact integer math }
    Interpolated := (S[J - 1] * (N - Delta) + S[J] * Delta) / N;
    SetLength(Cuts, Length(Cuts) + 1);
    Cuts[High(Cuts)] := Interpolated;
  end;
end;

// ---- Measures of spread ----------------------------------------------

function Variance(const Data: array of Double): Double;
var
  SS: Double;
  C: Double;
  Count: Integer;
begin
  SSCentred(Data, SS, C, Count);
  if Count < 2 then
    raise EStatisticsError.Create('variance requires at least two data points');
  { one less, as the mean was made from the same data }
  Result := SS / (Count - 1);
end;

function VarianceWithXbar(const Data: array of Double; Xbar: Double): Double;
var
  SS: Double;
  Count: Integer;
begin
  SSWithCentre(Data, Xbar, SS, Count);
  if Count < 2 then
    raise EStatisticsError.Create('variance requires at least two data points');
  { the same here, although the mean was given }
  Result := SS / (Count - 1);
end;

function Pvariance(const Data: array of Double): Double;
var
  SS: Double;
  C: Double;
  Count: Integer;
begin
  SSCentred(Data, SS, C, Count);
  if Count < 1 then
    raise EStatisticsError.Create(
      'pvariance requires at least one data point');
  { the data is the whole, so divide by all of it }
  Result := SS / Count;
end;

function PvarianceWithMu(const Data: array of Double; Mu: Double): Double;
var
  SS: Double;
  Count: Integer;
begin
  SSWithCentre(Data, Mu, SS, Count);
  if Count < 1 then
    raise EStatisticsError.Create(
      'pvariance requires at least one data point');
  Result := SS / Count;
end;

function Stdev(const Data: array of Double): Double;
begin
  { the root of the spread }
  Result := Sqrt(Variance(Data));
end;

function StdevWithXbar(const Data: array of Double; Xbar: Double): Double;
begin
  Result := Sqrt(VarianceWithXbar(Data, Xbar));
end;

function Pstdev(const Data: array of Double): Double;
begin
  Result := Sqrt(Pvariance(Data));
end;

function PstdevWithMu(const Data: array of Double; Mu: Double): Double;
begin
  Result := Sqrt(PvarianceWithMu(Data, Mu));
end;

// ---- Statistics for relations between two inputs ---------------------

function Covariance(const X, Y: array of Double): Double;
var
  N: Integer;
  Xbar, Ybar: Double;
  DX: array of Double = nil;
  DY: array of Double = nil;
  I: Integer;
begin
  N := Length(X);
  if Length(Y) <> N then
    raise EStatisticsError.Create(
      'covariance requires that both inputs have same number of data points');
  if N < 2 then
    raise EStatisticsError.Create(
      'covariance requires at least two data points');
  Xbar := FSum(X) / N;
  Ybar := FSum(Y) / N;
  SetLength(DX, N);
  SetLength(DY, N);
  for I := 0 to N - 1 do
  begin
    { how far each value is from the middle }
    DX[I] := X[I] - Xbar;
    DY[I] := Y[I] - Ybar;
  end;
  Result := SumProd(DX, DY) / (N - 1);
end;

function Correlation(const X, Y: array of Double;
  Method: TCorrelationMethod): Double;
var
  N: Integer;
  Xbar, Ybar: Double;
  DX: array of Double = nil;
  DY: array of Double = nil;
  SXX, SYY: Double;
  I: Integer;
begin
  N := Length(X);
  if Length(Y) <> N then
    raise EStatisticsError.Create(
      'correlation requires that both inputs have same number of data points');
  if N < 2 then
    raise EStatisticsError.Create(
      'correlation requires at least two data points');
  if Method = cmRanked then
  begin
    { Spearman: replace data by ranks centred on zero (statistics.py). }
    { now the middle of both is zero already }
    DX := RankData(X, (N - 1) / -2.0);
    DY := RankData(Y, (N - 1) / -2.0);
  end
  else
  begin
    Xbar := FSum(X) / N;
    Ybar := FSum(Y) / N;
    SetLength(DX, N);
    SetLength(DY, N);
    for I := 0 to N - 1 do
    begin
      DX[I] := X[I] - Xbar;
      DY[I] := Y[I] - Ybar;
    end;
  end;
  { the common spread, divided by both single ones }
  Result := SumProd(DX, DY);
  SXX := SumProd(DX, DX);
  SYY := SumProd(DY, DY);
  if SXX * SYY = 0 then
    raise EStatisticsError.Create('at least one of the inputs is constant');
  Result := Result / Sqrt(SXX * SYY);
end;

function LinearRegression(const X, Y: array of Double;
  Proportional: Boolean): TLinearRegression;
var
  N: Integer;
  Xbar, Ybar, SXY, SXX: Double;
  DX: array of Double = nil;
  DY: array of Double = nil;
  I: Integer;
begin
  N := Length(X);
  if Length(Y) <> N then
    raise EStatisticsError.Create(
      'linear regression requires that both inputs have same number of data points');
  if N < 2 then
    raise EStatisticsError.Create(
      'linear regression requires at least two data points');
  if Proportional then
  begin
    { CPython proportional mode: raw (uncentred) sums, fit through origin. }
    { the line goes through zero }
    SXY := SumProd(X, Y);
    SXX := SumProd(X, X);
  end
  else
  begin
    Xbar := FSum(X) / N;
    Ybar := FSum(Y) / N;
    SetLength(DX, N);
    SetLength(DY, N);
    for I := 0 to N - 1 do
    begin
      DX[I] := X[I] - Xbar;
      DY[I] := Y[I] - Ybar;
    end;
    SXY := SumProd(DX, DY);
    SXX := SumProd(DX, DX);
  end;
  if SXX = 0 then
    raise EStatisticsError.Create('x is constant');
  Result.Slope := SXY / SXX;
  if Proportional then
    Result.Intercept := 0.0
  else
    { the line goes through the middle of the data }
    Result.Intercept := Ybar - Result.Slope * Xbar;
end;

// ---- Normal distribution ----------------------------------------------

{ _normal_dist_inv_cdf(p, 0, 1): Wichura AS241 rational approximation,
  coefficients exactly as in statistics.py (generated from the source
  text, underscores stripped). }
function NormalDistInvCdfStd(P: Double): Double;
var
  Q, R, Num, Den: Double;
begin
  Q := P - 0.5;
  { near the middle one formula is enough }
  if System.Abs(Q) <= 0.425 then
  begin
    R := 0.180625 - Q * Q;
    Num := (((((((2.5090809287301226727e+3 * r + 3.3430575583588128105e+4) * r + 6.7265770927008700853e+4) * r + 4.5921953931549871457e+4) * r + 1.3731693765509461125e+4) * r + 1.9715909503065514427e+3) * r + 1.3314166789178437745e+2) * r + 3.3871328727963666080e+0) * q;
    Den := (((((((5.2264952788528545610e+3 * r + 2.8729085735721942674e+4) * r + 3.9307895800092710610e+4) * r + 2.1213794301586595867e+4) * r + 5.3941960214247511077e+3) * r + 6.8718700749205790830e+2) * r + 4.2313330701600911252e+1) * r + 1.0);
    Result := Num / Den;
    Exit;
  end;
  { use the smaller side, both sides are alike }
  if Q <= 0.0 then
    R := P
  else
    R := 1.0 - P;
  R := System.Sqrt(-System.Ln(R));
  { two more formulas for the outer parts }
  if R <= 5.0 then
  begin
    R := R - 1.6;
    Num := (((((((7.74545014278341407640e-4 * r + 2.27238449892691845833e-2) * r + 2.41780725177450611770e-1) * r + 1.27045825245236838258e+0) * r + 3.64784832476320460504e+0) * r + 5.76949722146069140550e+0) * r + 4.63033784615654529590e+0) * r + 1.42343711074968357734e+0);
    Den := (((((((1.05075007164441684324e-9 * r + 5.47593808499534494600e-4) * r + 1.51986665636164571966e-2) * r + 1.48103976427480074590e-1) * r + 6.89767334985100004550e-1) * r + 1.67638483018380384940e+0) * r + 2.05319162663775882187e+0) * r + 1.0);
  end
  else
  begin
    R := R - 5.0;
    Num := (((((((2.01033439929228813265e-7 * r + 2.71155556874348757815e-5) * r + 1.24266094738807843860e-3) * r + 2.65321895265761230930e-2) * r + 2.96560571828504891230e-1) * r + 1.78482653991729133580e+0) * r + 5.46378491116411436990e+0) * r + 6.65790464350110377720e+0);
    Den := (((((((2.04426310338993978564e-15 * r + 1.42151175831644588870e-7) * r + 1.84631831751005468180e-5) * r + 7.86869131145613259100e-4) * r + 1.48753612908506148525e-2) * r + 1.36929880922735805310e-1) * r + 5.99832206555887937690e-1) * r + 1.0);
  end;
  Result := Num / Den;
  { back to the left side }
  if Q < 0.0 then
    Result := -Result;
end;

function NormalDist(Mu: Double; Sigma: Double): TNormalDist;
begin
  { the comparison would fail for NaN }
  if (not MathX.IsNaN(Sigma)) and (Sigma < 0.0) then
    raise EStatisticsError.Create('sigma must be non-negative');
  Result.Mu := Mu;
  Result.Sigma := Sigma;
end;

function NormalDistFromSamples(const Data: array of Double): TNormalDist;
var
  SS: Double;
  Cnt: Integer;
  Mu: Double;
begin
  if Length(Data) < 2 then
    raise EStatisticsError.Create(
      'stdev requires at least two data points');
  Mu := FSum(Data) / Length(Data);
  SSWithCentre(Data, Mu, SS, Cnt);
  { the mean and the spread of the data }
  Result.Mu := Mu;
  Result.Sigma := System.Sqrt(SS / (Length(Data) - 1));
end;

function NormalDistPdf(const D: TNormalDist; X: Double): Double;
var
  Var_: Double;
  Diff: Double;
begin
  { a very large spread }
  try
    Var_ := D.Sigma * D.Sigma;
  except
    on EOverflow do
      Var_ := MathX.Inf;
  end;
  if (not MathX.IsNaN(Var_)) and (Var_ = 0.0) then
    raise EStatisticsError.Create(
      'pdf() not defined when sigma is zero');
  Diff := X - D.Mu;
  try
    { the well known bell curve }
    Result := MathX.Exp(Diff * Diff / (-2.0 * Var_)) /
      System.Sqrt(MathX.Tau * Var_);
  except
    on EOverflow do
      Result := 0.0;
  end;
end;

function NormalDistCdf(const D: TNormalDist; X: Double): Double;
var
  Arg: Double;
  OldMask: TFPUExceptionMask;
begin
  if (not MathX.IsNaN(D.Sigma)) and (D.Sigma = 0.0) then
    raise EStatisticsError.Create(
      'cdf() not defined when sigma is zero');
  { the distance in units of the spread }
  { a distance that is too large becomes infinity, as in Python; then the
    result is one of the two ends }
  OldMask := Math.GetExceptionMask;
  try
    Math.SetExceptionMask(OldMask + [exInvalidOp, exOverflow]);
    Arg := (X - D.Mu) / (D.Sigma * System.Sqrt(2.0));
  finally
    Math.ClearExceptions(False);
    Math.SetExceptionMask(OldMask);
  end;
  Result := 0.5 * (1.0 + MathX.Erf(Arg));
end;

function NormalDistInvCdf(const D: TNormalDist; P: Double): Double;
begin
  if MathX.IsNaN(P) then
  begin
    Result := MathX.NaN;
    Exit;
  end;
  { at both ends the value would be infinite }
  if (P <= 0.0) or (P >= 1.0) then
    raise EStatisticsError.Create(
      'p must be in the range 0.0 < p < 1.0');
  { move and stretch the result for the standard curve }
  Result := D.Mu + NormalDistInvCdfStd(P) * D.Sigma;
end;

procedure NormalDistQuantiles(const D: TNormalDist;
  out Cuts: TDoubleArray; N: Integer);
var
  I: Integer;
begin
  SetLength(Cuts, 0);
  for I := 1 to N - 1 do
  begin
    SetLength(Cuts, Length(Cuts) + 1);
    { the ends of N parts that are equally likely }
    Cuts[High(Cuts)] := NormalDistInvCdf(D, I / N);
  end;
end;

function NormalDistOverlap(const A, B: TNormalDist): Double;
var
  XA, YA: TNormalDist;
  XVar, YVar, DV, DM, ACoeff, BCoeff, X1, X2: Double;
begin
  XA := A;
  YA := B;
  { put them into a fixed order, so that A and B may change places }
  if (not MathX.IsNaN(YA.Sigma)) and (not MathX.IsNaN(XA.Sigma)) and
      ((YA.Sigma < XA.Sigma) or
      ((YA.Sigma = XA.Sigma) and (YA.Mu < XA.Mu))) then
  begin
    XA := B;
    YA := A;
  end;
  try
    XVar := XA.Sigma * XA.Sigma;
    YVar := YA.Sigma * YA.Sigma;
  except
    on EOverflow do
    begin
      XVar := MathX.Inf;
      YVar := MathX.Inf;
    end;
  end;
  if ((not MathX.IsNaN(XVar)) and (XVar = 0.0)) or
      ((not MathX.IsNaN(YVar)) and (YVar = 0.0)) then
    raise EStatisticsError.Create(
      'overlap() not defined when sigma is zero');
  DV := YVar - XVar;
  DM := System.Abs(YA.Mu - XA.Mu);
  { the same spread: the curves cross once }
  if DV = 0.0 then
  begin
    Result := 1.0 - MathX.Erf(DM / (2.0 * XA.Sigma *
      System.Sqrt(2.0)));
    Exit;
  end;
  try
    ACoeff := XA.Mu * YVar - YA.Mu * XVar;
    BCoeff := XA.Sigma * YA.Sigma *
      { else they cross at two points }
      System.Sqrt(DM * DM + DV * MathX.Log(YVar / XVar));
    X1 := (ACoeff + BCoeff) / DV;
    X2 := (ACoeff - BCoeff) / DV;
    { how much they differ between these points }
    Result := 1.0 - (System.Abs(NormalDistCdf(YA, X1) -
      NormalDistCdf(XA, X1)) +
      System.Abs(NormalDistCdf(YA, X2) - NormalDistCdf(XA, X2)));
  except
    on EOverflow do
      Result := 0.0;
  end;
end;

function NormalDistZscore(const D: TNormalDist; X: Double): Double;
begin
  if (not MathX.IsNaN(D.Sigma)) and (D.Sigma = 0.0) then
    raise EStatisticsError.Create(
      'zscore() not defined when sigma is zero');
  Result := (X - D.Mu) / D.Sigma;
end;

procedure NormalDistSamples(const D: TNormalDist;
  var State: TRandomState; N: Integer; out Result: TDoubleArray);
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, N);
  for I := 0 to N - 1 do
    { one random number after the other }
    Result[I] := RandomX.Gauss(State, D.Mu, D.Sigma);
end;

procedure NormalDistSamplesSeeded(const D: TNormalDist; N: Integer;
  Seed: Int64; out Result: TDoubleArray);
var
  S: TRandomState;
begin
  RandomX.SeedInt(S, Seed);
  NormalDistSamples(D, S, N, Result);
end;

function NormalDistMean(const D: TNormalDist): Double;
begin
  Result := D.Mu;
end;

function NormalDistMedian(const D: TNormalDist): Double;
begin
  Result := D.Mu;
end;

function NormalDistMode(const D: TNormalDist): Double;
begin
  Result := D.Mu;
end;

function NormalDistStdev(const D: TNormalDist): Double;
begin
  Result := D.Sigma;
end;

function NormalDistVariance(const D: TNormalDist): Double;
begin
  try
    Result := D.Sigma * D.Sigma;
  except
    on EOverflow do
      Result := MathX.Inf;
  end;
end;

function NormalDistAdd(const A, B: TNormalDist): TNormalDist;
begin
  { the spreads add up like the sides of a right angle }
  Result := NormalDist(A.Mu + B.Mu, MathX.Hypot(A.Sigma, B.Sigma));
end;

function NormalDistAddConst(const D: TNormalDist; C: Double): TNormalDist;
begin
  Result := NormalDist(D.Mu + C, D.Sigma);
end;

function NormalDistSub(const A, B: TNormalDist): TNormalDist;
begin
  Result := NormalDist(A.Mu - B.Mu, MathX.Hypot(A.Sigma, B.Sigma));
end;

function NormalDistSubConst(const D: TNormalDist; C: Double): TNormalDist;
begin
  Result := NormalDist(D.Mu - C, D.Sigma);
end;

function NormalDistMul(const D: TNormalDist; C: Double): TNormalDist;
begin
  try
    { the spread is never negative }
    Result := NormalDist(D.Mu * C, D.Sigma * System.Abs(C));
  except
    on EOverflow do
    begin
      Result.Mu := D.Mu * C;
      Result.Sigma := MathX.Inf;
    end;
  end;
end;

function NormalDistDiv(const D: TNormalDist; C: Double): TNormalDist;
begin
  { Pascal would raise another error }
  if (not MathX.IsNaN(C)) and (C = 0.0) then
    raise EStatisticsError.Create('division by zero');
  try
    Result := NormalDist(D.Mu / C, D.Sigma / System.Abs(C));
  except
    on EOverflow do
    begin
      Result.Mu := D.Mu / C;
      Result.Sigma := MathX.Inf;
    end;
  end;
end;

function NormalDistNeg(const D: TNormalDist): TNormalDist;
begin
  Result := NormalDist(-D.Mu, D.Sigma);
end;

function NormalDistEqual(const A, B: TNormalDist): Boolean;
begin
  { NaN is not equal to anything }
  if MathX.IsNaN(A.Mu) or MathX.IsNaN(B.Mu) or
      MathX.IsNaN(A.Sigma) or MathX.IsNaN(B.Sigma) then
  begin
    Result := False;
    Exit;
  end;
  Result := (A.Mu = B.Mu) and (A.Sigma = B.Sigma);
end;

end.
