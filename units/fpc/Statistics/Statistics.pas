unit Statistics;

{ Statistics - Free Pascal port of Python's statistics module (M1).

  Translated from CPython Lib/statistics.py (3.12 branch, SHA db108b3),
  per the Python_to_Pascal doctrine: translate the source as closely as
  possible; documented behaviour fills gaps. See NOTICE.md for attribution
  and the change summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  This unit takes floats (open arrays of Double). Data of whole numbers of any
  size, Fractions, Decimals and mixtures of them is the subject of the unit
  StatisticsExact.

  Adaptations:
    - The sums of _sum and _ss are exact, as in Python, and are rounded once.
      Where Python keeps one partial sum for each denominator, this unit
      keeps one for each exponent of a Double, and then puts them together
      as whole numbers of the BigNum unit.
    - Python gives inf where an intermediate result of the median or of the
      quantiles is too large; here this raises EOverflow. A result that is
      too large for a float raises EFractionError or EMathError
      (OverflowError in Python).
    - stdev of data with an infinity or NaN is an AttributeError in Python;
      here it is an EStatisticsError with the same message.
    - Data to sort must not hold NaN: Free Pascal raises EInvalidOp when NaN
      is compared.
    - Python optional arguments are split into separate routines
      (fmean/harmonic_mean weights -> FMeanWeighted/HarmonicMeanWeighted;
      variance/pvariance/stdev/pstdev centre -> *WithXbar/*WithMu) so the
      portable core needs no default parameters for down-porting.
    - NormalDist is a record with functions; samples() is NormalDistSamples /
      NormalDistSamplesSeeded via RandomX.Gauss. Record assignment copies
      the state (__getstate__, __pos__).
    - exp, log and erf come from MathX; their last digit can differ from
      that of the C library.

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
  SysUtils, RandomX, BigNum, PyTypes;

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

{ _float_sqrt_of_frac: the square root of N / M, correctly rounded }
function FloatSqrtOfFrac(const N, M: TBigNum): Double;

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
{ constant - distribution (__rsub__) }
function NormalDistRSubConst(C: Double; const D: TNormalDist): TNormalDist;
{ __repr__: NormalDist(mu=0.0, sigma=1.0) }
function NormalDistRepr(const D: TNormalDist): string;
{ __hash__, that of a 64-bit Python. NaN has no fixed hash there; here it
  counts as 0 }
function NormalDistHash(const D: TNormalDist): Int64;

implementation

uses
  Math, Bisect, MathX, Fractions, Json;

// ---- Private utilities ----------------------------------------------

type
  { An exact sum of Doubles: Num * 2**Scale. When the data holds an infinity
    or NaN, only their sum counts, and it is in Special. }
  TExactSum = record
    IsSpecial: Boolean;
    Special: Double;
    Num: TBigNum;
    Scale: Integer;
  end;

  { one partial sum for each exponent }
  TPartials = array of Int64;

const
  { so many products of two halves of a mantissa fit into an Int64 }
  FlushEvery = 256;

{ a value as Mant * 2**(E - 1075); False for infinity and NaN }
function SplitDouble(V: Double; out Mant: Int64; out E: Integer): Boolean;
var
  Bits: UInt64;
begin
  Bits := 0;
  Move(V, Bits, SizeOf(Bits));
  E := Integer((Bits shr 52) and $7FF);
  Mant := Int64(Bits and UInt64($FFFFFFFFFFFFF));
  Result := E <> $7FF;
  if E = 0 then
    E := 1
  else
    Mant := Mant or (Int64(1) shl 52);
  if (Bits shr 63) <> 0 then
    Mant := -Mant;
end;

{ move the partial sums into Total, which counts units of
  2**(Step * First - 1075 * Step + Extra) }
procedure Flush(var Partials: TPartials; First, Step, Extra: Integer;
  var Total: TBigNum);
var
  E: Integer;
begin
  for E := First to High(Partials) do
    if Partials[E] <> 0 then
    begin
      Total := BigNum.BigAdd(Total, BigNum.BigShl(
        BigNum.BigFromInt64(Partials[E]),
        UInt32(Step * (E - First) + Extra)));
      Partials[E] := 0;
    end;
end;

{ the smallest and the largest exponent of the finite values }
procedure ExponentRange(const Data: array of Double;
  out First, Last: Integer);
var
  I, E: Integer;
  Mant: Int64;
begin
  First := 2047;
  Last := 0;
  for I := 0 to High(Data) do
    if SplitDouble(Data[I], Mant, E) and (Mant <> 0) then
    begin
      if E < First then
        First := E;
      if E > Last then
        Last := E;
    end;
  if Last = 0 then
    First := 0;
end;

{ _sum(data) }
function ExactSum(const Data: array of Double): TExactSum;
var
  Partials: TPartials = nil;
  First, Last, I, E, Pending: Integer;
  Mant: Int64;
begin
  Result.IsSpecial := False;
  Result.Special := 0.0;
  Result.Num := BigNum.BigZero;
  ExponentRange(Data, First, Last);
  Result.Scale := First - 1075;
  SetLength(Partials, Last + 1);
  Pending := 0;
  for I := 0 to High(Data) do
  begin
    if not SplitDouble(Data[I], Mant, E) then
    begin
      Result.IsSpecial := True;
      Result.Special := Result.Special + Data[I];
    end
    else if Mant <> 0 then
    begin
      Inc(Partials[E], Mant);
      Inc(Pending);
      if Pending = FlushEvery then
      begin
        Flush(Partials, First, 1, 0, Result.Num);
        Pending := 0;
      end;
    end;
  end;
  Flush(Partials, First, 1, 0, Result.Num);
end;

{ the exact sum of the squares of the finite values, in units of
  2**(2 * scale of ExactSum) }
function ExactSquares(const Data: array of Double): TBigNum;
var
  High2, Mid, Low2: TPartials;
  First, Last, I, E, Pending: Integer;
  Mant, A, B: Int64;

  procedure FlushAll;
  begin
    Flush(High2, First, 2, 54, Result);
    { the product in the middle counts twice }
    Flush(Mid, First, 2, 28, Result);
    Flush(Low2, First, 2, 0, Result);
    Pending := 0;
  end;

begin
  Result := BigNum.BigZero;
  ExponentRange(Data, First, Last);
  High2 := nil;
  Mid := nil;
  Low2 := nil;
  SetLength(High2, Last + 1);
  SetLength(Mid, Last + 1);
  SetLength(Low2, Last + 1);
  Pending := 0;
  for I := 0 to High(Data) do
    if SplitDouble(Data[I], Mant, E) and (Mant <> 0) then
    begin
      Mant := Abs(Mant);
      A := Mant shr 27;
      B := Mant and ((Int64(1) shl 27) - 1);
      Inc(High2[E], A * A);
      Inc(Mid[E], A * B);
      Inc(Low2[E], B * B);
      Inc(Pending);
      if Pending = FlushEvery then
        FlushAll;
    end;
  FlushAll;
end;

{ Num * 2**Scale / Den, not in its shortest form }
function MakeRatio(const Num: TBigNum; Scale: Integer;
  const Den: TBigNum): TFraction;
begin
  Result.Num := Num;
  Result.Den := Den;
  if Scale >= 0 then
    Result.Num := BigNum.BigShl(Num, UInt32(Scale))
  else
    Result.Den := BigNum.BigShl(Den, UInt32(-Scale));
end;

{ the sum divided by a whole number, as a float }
function DivideSum(const S: TExactSum; Den: Int64): Double;
begin
  if S.IsSpecial then
    Result := S.Special / Den
  else
    Result := Fractions.FractionToDouble(MakeRatio(S.Num, S.Scale,
      BigNum.BigFromInt64(Den)));
end;

type
  { what _ss gives: the sum of the squares of the deviations, and the mean }
  TDeviations = record
    IsSpecial: Boolean;
    Special: Double;
    SS, C: TFraction;
  end;

{ infinities and NaN go through the additions as in Python }
function MaskFloatErrors: TFPUExceptionMask;
begin
  Result := Math.GetExceptionMask;
  Math.SetExceptionMask(Result + [exInvalidOp, exZeroDivide, exOverflow]);
end;

procedure RestoreFloatErrors(const Mask: TFPUExceptionMask);
begin
  Math.ClearExceptions(False);
  Math.SetExceptionMask(Mask);
end;

{ _ss(data, c): _sum((d := x - c) * d for x in data) }
function SSWithCentre(const Data: array of Double;
  Centre: Double): TDeviations;
var
  Squares: array of Double = nil;
  I: Integer;
  D: Double;
  S: TExactSum;
begin
  SetLength(Squares, Length(Data));
  for I := 0 to High(Data) do
  begin
    D := Data[I] - Centre;
    Squares[I] := D * D;
  end;
  S := ExactSum(Squares);
  Result.IsSpecial := S.IsSpecial;
  Result.Special := S.Special;
  Result.C := Fractions.FractionInt(0);
  Result.SS := MakeRatio(S.Num, S.Scale, BigNum.BigFromInt64(1));
end;

{ _ss(data) }
function SSCentred(const Data: array of Double): TDeviations;
var
  Sx: TExactSum;
  Count: TBigNum;
begin
  Sx := ExactSum(Data);
  Result.IsSpecial := Sx.IsSpecial;
  Result.Special := Sx.Special;
  Result.SS := Fractions.FractionInt(0);
  Result.C := Result.SS;
  if (Length(Data) = 0) or Sx.IsSpecial then
    Exit;
  Count := BigNum.BigFromInt64(Length(Data));
  { This formula has poor numeric properties for floats, but with fractions
    it is exact: ssd = (count * sxx - sx * sx) / count }
  Result.SS := MakeRatio(BigNum.BigSub(
    BigNum.BigMul(Count, ExactSquares(Data)),
    BigNum.BigMul(Sx.Num, Sx.Num)), 2 * Sx.Scale, Count);
  Result.C := MakeRatio(Sx.Num, Sx.Scale, Count);
end;

{ _convert(ss / den, float) }
function DeviationsDiv(const D: TDeviations; Den: Integer): Double;
begin
  if D.IsSpecial then
    Result := D.Special / Den
  else
    Result := Fractions.FractionToDouble(MakeRatio(D.SS.Num, 0,
      BigNum.BigMul(D.SS.Den, BigNum.BigFromInt64(Den))));
end;

{ _float_sqrt_of_frac(ss / den) }
function DeviationsRoot(const D: TDeviations; Den: Integer): Double;
begin
  if D.IsSpecial then
    { DOWNPORT: raise -> error code }
    raise EStatisticsError.Create(
      '''float'' object has no attribute ''numerator''');
  Result := FloatSqrtOfFrac(D.SS.Num,
    BigNum.BigMul(D.SS.Den, BigNum.BigFromInt64(Den)));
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

{ order the places by their values; equal values keep their order }
procedure SortIndices(const Data: array of Double; var Idx: array of Integer);
var
  Other: array of Integer = nil;
  Width, Left, Middle, Right, I, J, K, N: Integer;
begin
  { merge runs of twice the width in each round }
  N := Length(Idx);
  SetLength(Other, N);
  Width := 1;
  while Width < N do
  begin
    Left := 0;
    while Left < N do
    begin
      Middle := Min(Left + Width, N);
      Right := Min(Middle + Width, N);
      I := Left;
      J := Middle;
      for K := Left to Right - 1 do
        if (I < Middle) and ((J >= Right) or
            (Data[Idx[I]] <= Data[Idx[J]])) then
        begin
          Other[K] := Idx[I];
          Inc(I);
        end
        else
        begin
          Other[K] := Idx[J];
          Inc(J);
        end;
      Left := Right;
    end;
    for K := 0 to N - 1 do
      Idx[K] := Other[K];
    Width := Width * 2;
  end;
end;

{ _rank(data, start=Start): ranks with ties averaged (statistics.py).
  Lowest value gets rank Start; equal values share the average of the
  ranks they span. Only the correlation(method='ranked') settings are
  needed here (reverse=False, ties='average'). }
function RankData(const Data: array of Double; Start: Double): TDoubleArray;
var
  Idx: array of Integer = nil;
  N, I, K, GroupStart, GroupSize: Integer;
  RankBase, Rank: Double;
begin
  Result := nil;
  N := Length(Data);
  SetLength(Result, N);
  SetLength(Idx, N);
  for I := 0 to N - 1 do
    Idx[I] := I;
  { only the places move, the data stays as it is }
  SortIndices(Data, Idx);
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
  Mask: TFPUExceptionMask;
begin
  if Length(Data) < 1 then
    raise EStatisticsError.Create('mean requires at least one data point');
  Mask := MaskFloatErrors;
  try
    { the exact sum, rounded only at the end }
    Result := DivideSum(ExactSum(Data), Length(Data));
  finally
    RestoreFloatErrors(Mask);
  end;
end;

function FMean(const Data: array of Double): Double;
begin
  if Length(Data) = 0 then
    raise EStatisticsError.Create('fmean requires at least one data point');
  { rounded twice: the sum, and then the quotient }
  Result := MathX.Fsum(Data) / Length(Data);
end;

function FMeanWeighted(const Data, Weights: array of Double): Double;
var
  Num, Den: Double;
begin
  if Length(Data) <> Length(Weights) then
    raise EStatisticsError.Create('data and weights must be the same length');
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

{ the common part of both forms; Weights is empty for equal weights }
function HarmonicCore(const Data, Weights: array of Double;
  const SumWeights: TExactSum): Double;
const
  ErrMsg = 'harmonic mean does not support negative values';
var
  Recips: array of Double = nil;
  I: Integer;
  Weight: Double;
  Total: TExactSum;
begin
  SetLength(Recips, Length(Data));
  Weight := 1.0;
  for I := 0 to High(Data) do
  begin
    { _fail_neg is lazy: a zero that comes before a negative value ends the
      loop first }
    if (not MathX.IsNaN(Data[I])) and (Data[I] < 0) then
      raise EStatisticsError.Create(ErrMsg);
    if Length(Weights) > 0 then
      Weight := Weights[I];
    { without weight the value does not matter, not even zero }
    if (not MathX.IsNaN(Weight)) and (Weight = 0) then
      Recips[I] := 0.0
    else if (not MathX.IsNaN(Data[I])) and (Data[I] = 0) then
      Exit(0.0)
    else
      Recips[I] := Weight / Data[I];
  end;
  Total := ExactSum(Recips);
  if Total.IsSpecial then
  begin
    if (not MathX.IsNaN(Total.Special)) and (Total.Special <= 0) then
      raise EStatisticsError.Create('Weighted sum must be positive');
    if SumWeights.IsSpecial then
      Result := SumWeights.Special / Total.Special
    else
      Result := DivideSum(SumWeights, 1) / Total.Special;
    Exit;
  end;
  if BigNum.BigSign(Total.Num) <= 0 then
    raise EStatisticsError.Create('Weighted sum must be positive');
  if SumWeights.IsSpecial then
    Exit(SumWeights.Special / DivideSum(Total, 1));
  { sum_weights / total, rounded once }
  Result := Fractions.FractionToDouble(MakeRatio(SumWeights.Num,
    SumWeights.Scale - Total.Scale, Total.Num));
end;

function HarmonicMean(const Data: array of Double): Double;
var
  Count: TExactSum;
  Mask: TFPUExceptionMask;
begin
  if Length(Data) < 1 then
    raise EStatisticsError.Create(
      'harmonic_mean requires at least one data point');
  if Length(Data) = 1 then
  begin
    if (not MathX.IsNaN(Data[0])) and (Data[0] < 0) then
      raise EStatisticsError.Create(
        'harmonic mean does not support negative values');
    Exit(Data[0]);
  end;
  Count.IsSpecial := False;
  Count.Special := 0.0;
  Count.Num := BigNum.BigFromInt64(Length(Data));
  Count.Scale := 0;
  Mask := MaskFloatErrors;
  try
    Result := HarmonicCore(Data, [], Count);
  finally
    RestoreFloatErrors(Mask);
  end;
end;

function HarmonicMeanWeighted(const Data, Weights: array of Double): Double;
var
  I: Integer;
  Mask: TFPUExceptionMask;
begin
  if Length(Data) < 1 then
    raise EStatisticsError.Create(
      'harmonic_mean requires at least one data point');
  if Length(Data) <> Length(Weights) then
    raise EStatisticsError.Create('Number of weights does not match data size');
  for I := 0 to High(Weights) do
    if (not MathX.IsNaN(Weights[I])) and (Weights[I] < 0) then
      raise EStatisticsError.Create(
        'harmonic mean does not support negative values');
  Mask := MaskFloatErrors;
  try
    Result := HarmonicCore(Data, Weights, ExactSum(Weights));
  finally
    RestoreFloatErrors(Mask);
  end;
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
  LD, I: Integer;
  M, J, Delta: Int64;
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

function FloatSqrtOfFrac(const N, M: TBigNum): Double;
const
  { For 53 bit precision floats, the bit width used here is 109. }
  SqrtBitWidth = 2 * 53 + 3;
var
  Q: Integer;
  F: TFraction;

  { _integer_sqrt_of_frac_rto: the root of A / B, rounded to odd }
  function RootToOdd(const A, B: TBigNum): TBigNum;
  var
    Quotient, Rest: TBigNum;
  begin
    BigNum.BigFloorDivMod(A, B, Quotient, Rest);
    Result := BigNum.BigISqrt(Quotient);
    if not BigNum.BigEqual(BigNum.BigMul(BigNum.BigMul(Result, Result), B),
        A) and not Odd(Result.Limbs[0]) then
      Result := BigNum.BigAdd(Result, BigNum.BigFromInt64(1));
  end;

begin
  if BigNum.BigIsZero(N) then
    Exit(0.0);
  Q := BigNum.BigBitLength(N) - BigNum.BigBitLength(M) - SqrtBitWidth;
  { a floor division by 2 }
  if Q < 0 then
    Q := -((1 - Q) div 2)
  else
    Q := Q div 2;
  if Q >= 0 then
    F := MakeRatio(RootToOdd(N, BigNum.BigShl(M, UInt32(2 * Q))), Q,
      BigNum.BigFromInt64(1))
  else
    F := MakeRatio(RootToOdd(BigNum.BigShl(N, UInt32(-2 * Q)), M), Q,
      BigNum.BigFromInt64(1));
  Result := Fractions.FractionToDouble(F);
end;

{ With xbar given, the mean of the data is not computed. The variance of a
  sample divides by one less, as the mean was made from the same data. }

function Variance(const Data: array of Double): Double;
var
  Mask: TFPUExceptionMask;
begin
  if Length(Data) < 2 then
    raise EStatisticsError.Create(
      'variance requires at least two data points');
  Mask := MaskFloatErrors;
  try
    Result := DeviationsDiv(SSCentred(Data), Length(Data) - 1);
  finally
    RestoreFloatErrors(Mask);
  end;
end;

function VarianceWithXbar(const Data: array of Double; Xbar: Double): Double;
var
  Mask: TFPUExceptionMask;
begin
  if Length(Data) < 2 then
    raise EStatisticsError.Create(
      'variance requires at least two data points');
  Mask := MaskFloatErrors;
  try
    Result := DeviationsDiv(SSWithCentre(Data, Xbar), Length(Data) - 1);
  finally
    RestoreFloatErrors(Mask);
  end;
end;

function Pvariance(const Data: array of Double): Double;
var
  Mask: TFPUExceptionMask;
begin
  if Length(Data) < 1 then
    raise EStatisticsError.Create(
      'pvariance requires at least one data point');
  Mask := MaskFloatErrors;
  try
    Result := DeviationsDiv(SSCentred(Data), Length(Data));
  finally
    RestoreFloatErrors(Mask);
  end;
end;

function PvarianceWithMu(const Data: array of Double; Mu: Double): Double;
var
  Mask: TFPUExceptionMask;
begin
  if Length(Data) < 1 then
    raise EStatisticsError.Create(
      'pvariance requires at least one data point');
  Mask := MaskFloatErrors;
  try
    Result := DeviationsDiv(SSWithCentre(Data, Mu), Length(Data));
  finally
    RestoreFloatErrors(Mask);
  end;
end;

function Stdev(const Data: array of Double): Double;
var
  Mask: TFPUExceptionMask;
begin
  if Length(Data) < 2 then
    raise EStatisticsError.Create(
      'stdev requires at least two data points');
  Mask := MaskFloatErrors;
  try
    Result := DeviationsRoot(SSCentred(Data), Length(Data) - 1);
  finally
    RestoreFloatErrors(Mask);
  end;
end;

function StdevWithXbar(const Data: array of Double; Xbar: Double): Double;
var
  Mask: TFPUExceptionMask;
begin
  if Length(Data) < 2 then
    raise EStatisticsError.Create(
      'stdev requires at least two data points');
  Mask := MaskFloatErrors;
  try
    Result := DeviationsRoot(SSWithCentre(Data, Xbar), Length(Data) - 1);
  finally
    RestoreFloatErrors(Mask);
  end;
end;

function Pstdev(const Data: array of Double): Double;
var
  Mask: TFPUExceptionMask;
begin
  if Length(Data) < 1 then
    raise EStatisticsError.Create(
      'pstdev requires at least one data point');
  Mask := MaskFloatErrors;
  try
    Result := DeviationsRoot(SSCentred(Data), Length(Data));
  finally
    RestoreFloatErrors(Mask);
  end;
end;

function PstdevWithMu(const Data: array of Double; Mu: Double): Double;
var
  Mask: TFPUExceptionMask;
begin
  if Length(Data) < 1 then
    raise EStatisticsError.Create(
      'pstdev requires at least one data point');
  Mask := MaskFloatErrors;
  try
    Result := DeviationsRoot(SSWithCentre(Data, Mu), Length(Data));
  finally
    RestoreFloatErrors(Mask);
  end;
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

{ _mean_stdev }
function NormalDistFromSamples(const Data: array of Double): TNormalDist;
var
  D: TDeviations;
  Mask: TFPUExceptionMask;
begin
  if Length(Data) < 2 then
    raise EStatisticsError.Create(
      'stdev requires at least two data points');
  Mask := MaskFloatErrors;
  try
    D := SSCentred(Data);
    if D.IsSpecial then
    begin
      { Handle Nans and Infs gracefully }
      Result.Mu := D.Special;
      Result.Sigma := D.Special / D.Special;
    end
    else
    begin
      Result.Mu := Fractions.FractionToDouble(D.C);
      Result.Sigma := DeviationsRoot(D, Length(Data) - 1);
    end;
  finally
    RestoreFloatErrors(Mask);
  end;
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

function NormalDistRSubConst(C: Double; const D: TNormalDist): TNormalDist;
begin
  Result := NormalDistNeg(NormalDistSubConst(D, C));
end;

function NormalDistRepr(const D: TNormalDist): string;
begin
  Result := 'NormalDist(mu=' + Json.PythonFloatRepr(D.Mu) + ', sigma=' +
    Json.PythonFloatRepr(D.Sigma) + ')';
end;

{ float.__hash__ }
function FloatHash(V: Double): Int64;
begin
  if MathX.IsNaN(V) then
    Result := 0
  else if MathX.IsInf(V) then
    Result := 314159 * Math.Sign(V)
  else
    Result := Fractions.FractionHash(Fractions.FractionFromDouble(V));
end;

{$PUSH}{$Q-}{$R-}
{ tuple.__hash__: the xxHash of the hashes of both numbers }
function NormalDistHash(const D: TNormalDist): Int64;
const
  Prime1 = UInt64($9E3779B185EBCA87);
  Prime2 = UInt64($C2B2AE3D27D4EB4F);
  Prime5 = UInt64($27D4EB2F165667C5);
var
  Acc: UInt64;

  procedure Lane(H: Int64);
  begin
    Acc := Acc + UInt64(H) * Prime2;
    Acc := (Acc shl 31) or (Acc shr 33);
    Acc := Acc * Prime1;
  end;

begin
  Acc := Prime5;
  Lane(FloatHash(D.Mu));
  Lane(FloatHash(D.Sigma));
  Acc := Acc + (UInt64(2) xor (Prime5 xor UInt64(3527539)));
  if Acc = High(UInt64) then
    Exit(1546275796);
  Result := Int64(Acc);
end;
{$POP}

end.
