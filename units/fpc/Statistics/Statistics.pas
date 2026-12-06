unit Statistics;

{ Statistics - Free Pascal port of Python's statistics module (M1).

  Translated from CPython Lib/statistics.py (3.12 branch, SHA db108b3),
  per the Python_to_Pascal doctrine: translate the source as closely as
  possible; documented behaviour fills gaps. See NOTICE.md for attribution
  and the change summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  v0.1 scope:
    - Float-only data (open arrays of Double). Python's exact-Fraction
      machinery (_sum/_ss partials keyed by denominator) is substituted by
      exact compensated summation (Shewchuk fsum) plus a two-pass
      deviation sum; this preserves observable results for float inputs
      while avoiding a Fraction dependency until the BigNum unit exists.
    - NormalDist is deferred (depends on the RandomX unit and erf; see
      PLAN.md M2+).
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

interface

uses
  SysUtils;

type
  { Public dynamic-array type. Down-level ports substitute caller buffers. }
  TDoubleArray = array of Double;

  { StatisticsError is a subclass of ValueError in Python; the closest
    Pascal kin is an argument-range error. }
  EStatisticsError = class(EArgumentException);

  { Result of LinearRegression (Python: namedtuple LinearRegression). }
  TLinearRegression = record
    Slope: Double;
    Intercept: Double;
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

implementation

uses
  Math, Bisect;

// ---- Private utilities ----------------------------------------------

{ fsum: exact floating point summation (Shewchuk's algorithm, the same one
  behind Python's math.fsum; finite inputs only - non-finite values are not
  special-cased as in CPython and propagate through the partials). Partials
  are non-overlapping, increasing magnitudes; consumed partials are compacted
  away in place and the running sum replaces them (partials[W:] = [X]).
  The final pass sums the partials exactly from the top (largest) down,
  stopping when the sum becomes inexact, with CPython's half-even fix-up. }
function FSum(const Data: array of Double): Double;
var
  Partials: array of Double = nil;
  X, Y, Hi, Lo, Yr: Double;
  I, J, K, N, W, Cap: Integer;

  procedure Grow;
  begin
    if K >= Cap then
    begin
      Cap := Cap * 2;
      SetLength(Partials, Cap);
    end;
  end;

begin
  Cap := 16;
  SetLength(Partials, Cap);
  K := 0;
  for I := 0 to High(Data) do
  begin
    X := Data[I];
    W := 0;
    N := K;   { inner loop runs over the partials present on entry }
    for J := 0 to N - 1 do
    begin
      Y := Partials[J];
      if Abs(X) < Abs(Y) then
      begin
        Lo := X; X := Y; Y := Lo;   { swap so |X| >= |Y| }
      end;
      Hi := X + Y;
      Yr := Hi - X;
      Lo := Y - Yr;
      if Lo <> 0.0 then
      begin
        Partials[W] := Lo;
        Inc(W);
      end;
      X := Hi;
    end;
    K := W;   { consumed partials are dropped: partials[W:] = [X] }
    if X <> 0.0 then
    begin
      Grow;
      Partials[K] := X;
      Inc(K);
    end;
  end;
  { Final pass: sum the non-overlapping partials from the top down,
    stopping when the sum becomes inexact. }
  Result := 0.0;
  Lo := 0.0;
  if K > 0 then
  begin
    Dec(K);
    Result := Partials[K];
    while K > 0 do
    begin
      Dec(K);
      X := Result;
      Y := Partials[K];
      Hi := X + Y;
      Yr := Hi - X;
      Lo := Y - Yr;
      Result := Hi;
      if Lo <> 0.0 then
        Break;
    end;
    { Half-even fix-up across multiple partials (as in CPython). }
    if (K > 0) and (((Lo < 0.0) and (Partials[K - 1] < 0.0)) or
        ((Lo > 0.0) and (Partials[K - 1] > 0.0))) then
    begin
      Y := Lo * 2.0;
      X := Result + Y;
      Yr := X - Result;
      if Y = Yr then
        Result := X;
    end;
  end;
end;

{ sumprod: compensated dot product (Neumaier accumulation), stand-in for
  Python 3.12 math.sumprod. }
function SumProd(const X, Y: array of Double): Double;
var
  S, C, P, T: Double;
  I: Integer;
begin
  S := 0.0;
  C := 0.0;
  for I := 0 to High(X) do
  begin
    P := X[I] * Y[I];
    T := S + P;
    if Abs(S) >= Abs(P) then
      C := C + ((S - T) + P)
    else
      C := C + ((P - T) + S);
    S := T;
  end;
  Result := S + C;
end;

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

{ sorted(): a private ascending insertion sort (portable core; observable
  behaviour equals Python's sorted() for doubles). }
procedure SortDoubles(var A: array of Double);
var
  I, J: Integer;
  V: Double;
begin
  for I := 1 + Low(A) to High(A) do
  begin
    V := A[I];
    J := I - 1;
    while (J >= Low(A)) and (A[J] > V) do
    begin
      A[J + 1] := A[J];
      Dec(J);
    end;
    A[J + 1] := V;
  end;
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
  RankBase := Start - 1.0;
  GroupStart := 0;
  while GroupStart < N do
  begin
    GroupSize := 1;
    while (GroupStart + GroupSize < N) and
        (Data[Idx[GroupStart + GroupSize]] = Data[Idx[GroupStart]]) do
      Inc(GroupSize);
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
  for I := 0 to High(Data) do
  begin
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
  Result := L + Interval * (N / 2 - CF) / F;
end;

function Mode(const Data: array of Double): Double;
var
  Modes: TDoubleArray;
begin
  Multimode(Data, Modes);
  if Length(Modes) = 0 then
    raise EStatisticsError.Create('no mode for empty data');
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
    Result.Intercept := Ybar - Result.Slope * Xbar;
end;

end.
