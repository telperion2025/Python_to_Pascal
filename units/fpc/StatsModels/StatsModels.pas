unit StatsModels;

{ StatsModels - regression and statistical tests.

  What the books on trading and on time series take from statsmodels
  0.14 and scipy.stats: ordinary least squares, the same over a moving
  window, White's test, the t-test, the rank correlations of Spearman and
  Kendall, and the Mann-Kendall trend test of pymannkendall 1.4. The unit
  StatsTime holds what belongs to time series, TablesStats connects both
  to Tables.

  Written after the documented definitions and checked against the Python
  packages; no source of them is translated here (StatsTime differs).

  A design matrix X is an array of columns, one array per regressor. As in
  statsmodels there is no intercept unless X has a column of ones, which
  AddConstant puts in front:

    X := StatsModels.AddConstant([X1, X2]);
    R := StatsModels.Ols(Y, X);            R.Params[0] is the intercept

  Least squares are solved by a QR decomposition followed by a singular
  value decomposition of R. That is the pseudo-inverse of statsmodels, so
  columns that depend on each other give the shortest solution and count
  once in the degrees of freedom.

  Differences from Python:
    - Ols needs at least as many observations as regressors.
    - RollingOls computes every window anew, as TableRolling does, so that
      no rounding error is carried along. A window whose regressors depend
      on each other gives missing values; statsmodels notices that only
      when the matrix is exactly singular.
    - With as many observations as regressors there are no standard
      errors; Python divides by zero.
    - The tests raise EStatsError on samples that are too small, where
      SciPy returns NaN with a warning.

  Not here: weighted and generalized least squares, robust covariances,
  formulas, logistic and other models, the printed summary (TableOlsCoefs
  of TablesStats gives its main table).

  Goldens: src/statsmodels_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EStatsError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;
  TIntArray = PyTypes.TIntArray;
  TStringArray = PyTypes.TStringArray;
  { Columns, each with one value per observation }
  TStatsMatrix = array of TDoubleArray;
  TAlternative = (altTwoSided, altLess, altGreater);

  { A coefficient per regressor, in the order of X }
  TOlsResult = record
    Names: TStringArray;         { of the regressors; set by TableOls }
    Params, StdErr, TValues, PValues: TDoubleArray;
    CovParams: TStatsMatrix;
    Fitted, Resid: TDoubleArray;
    NObs, DfModel, DfResid: Integer;
    HasConst: Boolean;           { the regressors contain a constant }
    Ssr, Ess, CenteredTss, UncenteredTss: Double;
    Scale: Double;               { variance of the residuals }
    RSquared, AdjRSquared: Double;  { uncentered without a constant }
    FValue, FPValue: Double;
    LogLik, Aic, Bic: Double;
    ConditionNumber: Double;
  end;

  { [regressor][observation]: the window that ends at the observation;
    NaN before the first full one }
  TRollingOlsResult = record
    Params, StdErr: TStatsMatrix;
    RSquared: TDoubleArray;
    NObs: TIntArray;             { observations used, 0 = no fit }
  end;

  THetWhiteResult = record
    LmStat, LmPValue, FStat, FPValue: Double;
  end;

  TTestResult = record
    Statistic, PValue: Double;
    Df: Double;                  { TTestInd }
  end;

  TMannKendallResult = record
    Trend: Integer;              { 1 increasing, -1 decreasing, 0 none }
    PValue, Z, Tau, S, VarS: Double;
    Slope, Intercept: Double;    { Theil-Sen }
  end;

{ ---- Distributions ---- }
{ Sf is the upper tail, 1 - cdf; Ppf the inverse of the cdf. }
function NormCdf(X: Double): Double;
function NormSf(X: Double): Double;
function NormPpf(P: Double): Double;
function StudentSf(T, Df: Double): Double;
function StudentPpf(P, Df: Double): Double;
function Chi2Sf(X, Df: Double): Double;
function FDistSf(F, DfNum, DfDen: Double): Double;

{ ---- Regression ---- }
{ sm.add_constant(X); X itself when it has a constant column }
function AddConstant(const X: TStatsMatrix): TStatsMatrix;
{ sm.OLS(Y, X).fit() }
function Ols(const Y: TDoubleArray; const X: TStatsMatrix): TOlsResult;
{ results.conf_int(Alpha) }
procedure OlsConfInt(const R: TOlsResult; out Lower, Upper: TDoubleArray;
  Alpha: Double = 0.05);
{ results.predict(X) }
function OlsPredict(const R: TOlsResult; const X: TStatsMatrix): TDoubleArray;
{ RollingOLS(Y, X, window=, min_nobs=, expanding=).fit(). Missing values
  are left out of their windows. MinObs 0 is the number of regressors. }
function RollingOls(const Y: TDoubleArray; const X: TStatsMatrix;
  Window: Integer; MinObs: Integer = 0;
  Expanding: Boolean = False): TRollingOlsResult;
{ .conf_int(Alpha), which uses the normal distribution }
procedure RollingOlsConfInt(const R: TRollingOlsResult;
  out Lower, Upper: TStatsMatrix; Alpha: Double = 0.05);
{ np.polyfit(X, Y, Degree): highest power first }
function PolyFit(const X, Y: TDoubleArray; Degree: Integer): TDoubleArray;
{ np.polyval }
function PolyVal(const Coefs: TDoubleArray; X: Double): Double;

{ ---- Tests ---- }
{ het_white(Resid, X); X needs a constant and another regressor }
function HetWhite(const Resid: TDoubleArray;
  const X: TStatsMatrix): THetWhiteResult;
{ scipy.stats.ttest_ind(A, B, equal_var=, alternative=) }
function TTestInd(const A, B: TDoubleArray; EqualVar: Boolean = True;
  Alternative: TAlternative = altTwoSided): TTestResult;
{ scipy.stats.spearmanr and kendalltau; NaN when one of them is constant }
function SpearmanR(const X, Y: TDoubleArray): TTestResult;
function KendallTau(const X, Y: TDoubleArray): TTestResult;
{ pymannkendall original_test; pre_whitening_modification_test with
  PreWhiten. Missing values are skipped. }
function MannKendall(const X: TDoubleArray; Alpha: Double = 0.05;
  PreWhiten: Boolean = False): TMannKendallResult;
{ seasonal_test: the slope is that of a whole period }
function MannKendallSeasonal(const X: TDoubleArray; Period: Integer;
  Alpha: Double = 0.05): TMannKendallResult;

{ ---- Helpers for the units that build on this one ---- }
function StatsMean(const X: TDoubleArray): Double;
{ Least squares without the statistics; Rank is that of X. Singular values
  below the share Cutoff of the largest one are left out. }
function LeastSquares(const Y: TDoubleArray; const X: TStatsMatrix;
  out Rank: Integer; Cutoff: Double = 1e-15): TDoubleArray;
{ The order that sorts X, equal values in their old order }
function StatsArgSort(const X: TDoubleArray): TIntArray;
{ 1 for the lowest; equal values share the mean of their ranks }
function AverageRanks(const X: TDoubleArray): TDoubleArray;
{ np.median }
function StatsMedian(const X: TDoubleArray): Double;
{ Raises unless X has MinCount finite values or more }
procedure StatsCheckFinite(const X: TDoubleArray; MinCount: Integer;
  const What: string);

implementation

uses
  Math, MathX, Statistics;

const
  cEps = 2.220446049250313e-16;
  cHalfLog2Pi = 0.91893853320467274178;

function MissingValue: Double;
begin
  Result := MathX.NaN;
end;

{ A / B as NumPy divides, without a trap }
function Quotient(A, B: Double): Double;
begin
  if Math.IsNan(A) or Math.IsNan(B) then
    Exit(MissingValue);
  if B <> 0.0 then
    Exit(A / B);
  if A = 0.0 then
    Exit(MissingValue);
  Result := MathX.Inf;
  if A < 0.0 then
    Result := -Result;
end;

{ ---- Distributions ---- }

function NormSf(X: Double): Double;
begin
  Result := 0.5 * MathX.Erfc(X / System.Sqrt(2.0));
end;

function NormCdf(X: Double): Double;
begin
  Result := NormSf(-X);
end;

function NormPpf(P: Double): Double;
begin
  if Math.IsNan(P) or (P < 0.0) or (P > 1.0) then
    Exit(MissingValue);
  if P = 0.0 then
    Exit(-MathX.Inf);
  if P = 1.0 then
    Exit(MathX.Inf);
  Result := Statistics.NormalDistInvCdf(Statistics.NormalDist(0.0, 1.0), P);
end;

{ ln(gamma(A)) without its leading terms (A - 1/2) ln A - A + ln(2 pi)/2 }
function GammaRest(A: Double): Double;
var
  S: Double;
begin
  if A < 10.0 then
    Exit(MathX.Lgamma(A) - ((A - 0.5) * System.Ln(A) - A + cHalfLog2Pi));
  S := 1.0 / (A * A);
  Result := (1.0 / 12.0 - S * (1.0 / 360.0 - S * (1.0 / 1260.0 -
    S * (1.0 / 1680.0 - S * (1.0 / 1188.0 - S * (691.0 / 360360.0)))))) / A;
end;

{ ln(X / X0), exact also where both are close }
function LogRatio(X, X0: Double): Double;
var
  R: Double;
begin
  R := X / X0;
  if (R < 0.5) or (R > 2.0) then
    Result := System.Ln(R)
  else
    Result := MathX.Log1p((X - X0) / X0);
end;

{ X^A * Y^B / Beta(A, B) with Y = 1 - X, both positive }
function BetaFactor(A, B, X, Y: Double): Double;
var
  S: Double;
begin
  S := A + B;
  Result := System.Sqrt(A / S * B / (2.0 * System.Pi)) *
    System.Exp(A * LogRatio(X, A / S) + B * LogRatio(Y, B / S) +
      GammaRest(S) - GammaRest(A) - GammaRest(B));
end;

function AwayFromZero(X: Double): Double;
begin
  if System.Abs(X) < 1e-300 then
    Result := 1e-300
  else
    Result := X;
end;

{ The regularized incomplete beta function I_X(A, B), Y = 1 - X, by its
  continued fraction }
function BetaInc(A, B, X, Y: Double): Double;
var
  C, D, H, Step, Term: Double;
  M, Half: Integer;
begin
  if X <= 0.0 then
    Exit(0.0);
  if Y <= 0.0 then
    Exit(1.0);
  if X > (A + 1.0) / (A + B + 2.0) then
    Exit(1.0 - BetaInc(B, A, Y, X));
  C := 1.0;
  D := 1.0 / AwayFromZero(1.0 - (A + B) * X / (A + 1.0));
  H := D;
  for M := 1 to 100000 do
  begin
    Step := 1.0;
    for Half := 0 to 1 do
    begin
      if Half = 0 then
        Term := M * (B - M) * X / ((A + 2.0 * M - 1.0) * (A + 2.0 * M))
      else
        Term := -(A + M) * (A + B + M) * X /
          ((A + 2.0 * M) * (A + 2.0 * M + 1.0));
      D := 1.0 / AwayFromZero(1.0 + Term * D);
      C := AwayFromZero(1.0 + Term / C);
      Step := D * C;
      H := H * Step;
    end;
    if System.Abs(Step - 1.0) < 1e-15 then
      Break;
  end;
  Result := BetaFactor(A, B, X, Y) * H / A;
end;

{ P(T > |T|) }
function StudentTail(T, Df: Double): Double;
var
  Sum: Double;
begin
  if System.Abs(T) > 1e150 then
    Exit(0.0);
  Sum := Df + T * T;
  Result := 0.5 * BetaInc(0.5 * Df, 0.5, Df / Sum, T * T / Sum);
end;

function StudentSf(T, Df: Double): Double;
begin
  if Math.IsNan(T) or Math.IsNan(Df) or (Df <= 0.0) then
    Exit(MissingValue);
  Result := StudentTail(T, Df);
  if T < 0.0 then
    Result := 1.0 - Result;
end;

function StudentPpf(P, Df: Double): Double;
var
  Tail, Low, High, T, Next, Sum, Found: Double;
  I: Integer;
begin
  if Math.IsNan(P) or Math.IsNan(Df) or (Df <= 0.0) or (P < 0.0) or
    (P > 1.0) then
    Exit(MissingValue);
  if P = 0.5 then
    Exit(0.0);
  Tail := Math.Min(P, 1.0 - P);
  if Tail = 0.0 then
    T := MathX.Inf
  else
  begin
    Low := 0.0;
    High := 1.0;
    while (StudentTail(High, Df) > Tail) and (High < 1e150) do
    begin
      Low := High;
      High := High * 2.0;
    end;
    T := 0.5 * (Low + High);
    for I := 1 to 200 do
    begin
      Found := StudentTail(T, Df);
      if Found > Tail then
        Low := T
      else
        High := T;
      { Newton's step; the density is the factor of BetaInc over T }
      Sum := Df + T * T;
      Next := T + Quotient((Found - Tail) * T,
        BetaFactor(0.5 * Df, 0.5, Df / Sum, T * T / Sum));
      if Math.IsNan(Next) or not ((Next > Low) and (Next < High)) then
        Next := 0.5 * (Low + High);
      if System.Abs(Next - T) <= 2.0 * cEps * T then
        Break;
      T := Next;
    end;
  end;
  if P < 0.5 then
    Result := -T
  else
    Result := T;
end;

{ The upper regularized incomplete gamma function is Chi2Sf(2X, 2A). }
function Chi2Sf(X, Df: Double): Double;
var
  A, Z, Factor, Sum, Term, B, C, D, Step: Double;
  I: Integer;
begin
  if Math.IsNan(X) or Math.IsNan(Df) or (Df <= 0.0) then
    Exit(MissingValue);
  if X <= 0.0 then
    Exit(1.0);
  if X > 1e6 + 10.0 * Df then
    Exit(0.0);
  A := 0.5 * Df;
  Z := 0.5 * X;
  Factor := System.Sqrt(A / (2.0 * System.Pi)) *
    System.Exp(A * LogRatio(Z, A) - (Z - A) - GammaRest(A));
  if Z < A + 1.0 then
  begin
    Term := 1.0 / A;
    Sum := Term;
    I := 0;
    repeat
      Inc(I);
      Term := Term * Z / (A + I);
      Sum := Sum + Term;
    until (Term < Sum * 1e-17) or (I = 100000);
    Exit(1.0 - Factor * Sum);
  end;
  B := Z + 1.0 - A;
  C := 1e300;
  D := 1.0 / B;
  Sum := D;
  for I := 1 to 100000 do
  begin
    Term := -I * (I - A);
    B := B + 2.0;
    D := 1.0 / AwayFromZero(Term * D + B);
    C := AwayFromZero(B + Term / C);
    Step := D * C;
    Sum := Sum * Step;
    if System.Abs(Step - 1.0) < 1e-15 then
      Break;
  end;
  Result := Factor * Sum;
end;

function FDistSf(F, DfNum, DfDen: Double): Double;
var
  Sum: Double;
begin
  if Math.IsNan(F) or Math.IsNan(DfNum) or Math.IsNan(DfDen) or
    (DfNum <= 0.0) or (DfDen <= 0.0) then
    Exit(MissingValue);
  if F <= 0.0 then
    Exit(1.0);
  if F > 1e150 then
    Exit(0.0);
  Sum := DfDen + DfNum * F;
  Result := BetaInc(0.5 * DfDen, 0.5 * DfNum, DfDen / Sum, DfNum * F / Sum);
end;

{ The p-value of a statistic from its two tails }
function TailPValue(Statistic, Upper, Lower: Double;
  Alternative: TAlternative): Double;
begin
  if Math.IsNan(Statistic) then
    Exit(MissingValue);
  case Alternative of
    altGreater: Result := Upper;
    altLess: Result := Lower;
  else
    Result := Math.Min(1.0, 2.0 * Math.Min(Upper, Lower));
  end;
end;

{ ---- Arrays ---- }

function StatsMean(const X: TDoubleArray): Double;
var
  I: Integer;
begin
  Result := 0.0;
  for I := 0 to High(X) do
    Result := Result + X[I];
  if Length(X) > 0 then
    Result := Result / Length(X)
  else
    Result := MissingValue;
end;

function Dot(const X, Y: TDoubleArray): Double;
var
  I: Integer;
begin
  Result := 0.0;
  for I := 0 to High(X) do
    Result := Result + X[I] * Y[I];
end;

{ The sum of (X - Mean)^2 }
function SquaredDeviations(const X: TDoubleArray; Mean: Double): Double;
var
  I: Integer;
begin
  Result := 0.0;
  for I := 0 to High(X) do
    Result := Result + Sqr(X[I] - Mean);
end;

procedure StatsCheckFinite(const X: TDoubleArray; MinCount: Integer;
  const What: string);
var
  I: Integer;
begin
  if Length(X) < MinCount then
    raise EStatsError.CreateFmt('%s needs at least %d values, not %d',
      [What, MinCount, Length(X)]);
  for I := 0 to High(X) do
    if Math.IsNan(X[I]) or Math.IsInfinite(X[I]) then
      raise EStatsError.Create(What + ' does not handle missing or ' +
        'infinite values');
end;

procedure CheckPair(const X, Y: TDoubleArray; MinCount: Integer;
  const What: string);
begin
  if Length(X) <> Length(Y) then
    raise EStatsError.CreateFmt('%s: the lengths %d and %d differ',
      [What, Length(X), Length(Y)]);
  StatsCheckFinite(X, MinCount, What);
  StatsCheckFinite(Y, MinCount, What);
end;

function StatsArgSort(const X: TDoubleArray): TIntArray;
var
  Other, Swap: TIntArray;
  N, Width, Start, Middle, Stop, I, J, K: Integer;
begin
  N := Length(X);
  Result := nil;
  Other := nil;
  SetLength(Result, N);
  SetLength(Other, N);
  for I := 0 to N - 1 do
    Result[I] := I;
  Width := 1;
  while Width < N do
  begin
    Start := 0;
    while Start < N do
    begin
      Middle := Math.Min(Start + Width, N);
      Stop := Math.Min(Middle + Width, N);
      I := Start;
      J := Middle;
      for K := Start to Stop - 1 do
        if (I < Middle) and ((J >= Stop) or
          (X[Result[I]] <= X[Result[J]])) then
        begin
          Other[K] := Result[I];
          Inc(I);
        end
        else
        begin
          Other[K] := Result[J];
          Inc(J);
        end;
      Start := Stop;
    end;
    Swap := Result;
    Result := Other;
    Other := Swap;
    Width := Width * 2;
  end;
end;

{ Reorders X so that X[K] is what a sorted X would have there, with
  nothing greater before it and nothing smaller behind }
procedure Select(var X: TDoubleArray; K: Integer);
var
  Low, High, I, J: Integer;
  Pivot, Swap: Double;
begin
  Low := 0;
  High := System.High(X);
  while Low < High do
  begin
    Pivot := X[Low + (High - Low) div 2];
    I := Low;
    J := High;
    repeat
      while X[I] < Pivot do
        Inc(I);
      while Pivot < X[J] do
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
    if K <= J then
      High := J
    else if K >= I then
      Low := I
    else
      Exit;
  end;
end;

{ Reorders X }
function MedianInPlace(var X: TDoubleArray): Double;
var
  N, I: Integer;
  Below: Double;
begin
  N := Length(X);
  if N = 0 then
    Exit(MissingValue);
  Select(X, N div 2);
  Result := X[N div 2];
  if Odd(N) then
    Exit;
  Below := X[0];
  for I := 1 to N div 2 - 1 do
    Below := Math.Max(Below, X[I]);
  Result := 0.5 * (Below + Result);
end;

function StatsMedian(const X: TDoubleArray): Double;
var
  Work: TDoubleArray;
begin
  Work := Copy(X);
  Result := MedianInPlace(Work);
end;

{ ---- Least squares ---- }

type
  TSolution = record
    Params: TDoubleArray;
    Inverse: TStatsMatrix;       { the pseudo-inverse of X'X }
    Rank: Integer;
    Condition: Double;
  end;

{ Makes X upper triangular by Householder reflections, applied to Y too }
procedure Triangularize(var X: TStatsMatrix; var Y: TDoubleArray);
var
  N, K, C, J, I: Integer;
  Norm, Scale, Head, S: Double;

  procedure Reflect(var Column: TDoubleArray);
  var
    R: Integer;
  begin
    S := Head * Column[C];
    for R := C + 1 to N - 1 do
      S := S + X[C][R] * Column[R];
    S := S * Scale;
    Column[C] := Column[C] - S * Head;
    for R := C + 1 to N - 1 do
      Column[R] := Column[R] - S * X[C][R];
  end;

begin
  N := Length(Y);
  K := Length(X);
  for C := 0 to K - 1 do
  begin
    Norm := 0.0;
    for I := C to N - 1 do
      Norm := Norm + Sqr(X[C][I]);
    Norm := System.Sqrt(Norm);
    if Norm = 0.0 then
      Continue;
    if X[C][C] > 0.0 then
      Norm := -Norm;
    Head := X[C][C] - Norm;
    Scale := -1.0 / (Norm * Head);
    for J := C + 1 to K - 1 do
      Reflect(X[J]);
    Reflect(Y);
    X[C][C] := Norm;
    for I := C + 1 to N - 1 do
      X[C][I] := 0.0;
  end;
end;

{ The shortest solution of min |Y - X B|, X with at least as many rows as
  columns: Householder QR, then a one-sided Jacobi SVD of the triangle }
function Solve(const Y: TDoubleArray; const X: TStatsMatrix;
  Cutoff: Double = 1e-15): TSolution;
var
  U, V: TStatsMatrix;
  Q, Squares: TDoubleArray;
  K, I, J, R, Sweep: Integer;
  Largest, Smallest, A, B, C, Zeta, T, Cosine, Sine, P: Double;
  Done: Boolean;
begin
  K := Length(X);
  U := nil;
  V := nil;
  Squares := nil;
  SetLength(U, K);
  for J := 0 to K - 1 do
    U[J] := Copy(X[J]);
  Q := Copy(Y);
  Triangularize(U, Q);
  SetLength(V, K, K);
  for J := 0 to K - 1 do
  begin
    SetLength(U[J], K);
    V[J][J] := 1.0;
  end;
  SetLength(Q, K);

  for Sweep := 1 to 60 do
  begin
    Done := True;
    for I := 0 to K - 2 do
      for J := I + 1 to K - 1 do
      begin
        A := Dot(U[I], U[I]);
        B := Dot(U[J], U[J]);
        C := Dot(U[I], U[J]);
        if (C = 0.0) or
          (System.Abs(C) <= 1e-16 * System.Sqrt(A) * System.Sqrt(B)) then
          Continue;
        Done := False;
        Zeta := (B - A) / (2.0 * C);
        if System.Abs(Zeta) > 1e100 then
          T := 0.5 / Zeta
        else
        begin
          T := 1.0 / (System.Abs(Zeta) + System.Sqrt(1.0 + Zeta * Zeta));
          if Zeta < 0.0 then
            T := -T;
        end;
        Cosine := 1.0 / System.Sqrt(1.0 + T * T);
        Sine := Cosine * T;
        for R := 0 to K - 1 do
        begin
          P := U[I][R];
          U[I][R] := Cosine * P - Sine * U[J][R];
          U[J][R] := Sine * P + Cosine * U[J][R];
          P := V[I][R];
          V[I][R] := Cosine * P - Sine * V[J][R];
          V[J][R] := Sine * P + Cosine * V[J][R];
        end;
      end;
    if Done then
      Break;
  end;

  SetLength(Squares, K);
  Largest := 0.0;
  for J := 0 to K - 1 do
  begin
    Squares[J] := Dot(U[J], U[J]);
    Largest := Math.Max(Largest, System.Sqrt(Squares[J]));
  end;
  Result := Default(TSolution);
  SetLength(Result.Params, K);
  SetLength(Result.Inverse, K, K);
  Smallest := Largest;
  for J := 0 to K - 1 do
  begin
    A := System.Sqrt(Squares[J]);
    Smallest := Math.Min(Smallest, A);
    if A > Largest * K * cEps then
      Inc(Result.Rank);
    { statsmodels drops singular values below the share 1e-15 }
    if A <= Largest * Cutoff then
      Continue;
    P := Dot(U[J], Q) / Squares[J];
    for I := 0 to K - 1 do
    begin
      Result.Params[I] := Result.Params[I] + V[J][I] * P;
      for R := 0 to K - 1 do
        Result.Inverse[I][R] := Result.Inverse[I][R] +
          V[J][I] * V[J][R] / Squares[J];
    end;
  end;
  Result.Condition := Quotient(Largest, Smallest);
end;

procedure CheckMatrix(const X: TStatsMatrix; NObs: Integer);
var
  J: Integer;
begin
  if Length(X) = 0 then
    raise EStatsError.Create('a regression needs at least one regressor');
  for J := 0 to High(X) do
    if Length(X[J]) <> NObs then
      raise EStatsError.CreateFmt(
        'regressor %d has %d values for %d observations',
        [J, Length(X[J]), NObs]);
end;

procedure CheckRegression(const Y: TDoubleArray; const X: TStatsMatrix);
var
  J: Integer;
begin
  CheckMatrix(X, Length(Y));
  StatsCheckFinite(Y, Length(X), 'a regression');
  for J := 0 to High(X) do
    StatsCheckFinite(X[J], Length(X), 'a regression');
end;

function LeastSquares(const Y: TDoubleArray; const X: TStatsMatrix;
  out Rank: Integer; Cutoff: Double): TDoubleArray;
var
  S: TSolution;
begin
  CheckRegression(Y, X);
  S := Solve(Y, X, Cutoff);
  Rank := S.Rank;
  Result := S.Params;
end;

function IsConstant(const X: TDoubleArray): Boolean;
var
  I: Integer;
begin
  for I := 1 to High(X) do
    if X[I] <> X[0] then
      Exit(False);
  Result := Length(X) > 0;
end;

function Ones(N: Integer): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, N);
  for I := 0 to N - 1 do
    Result[I] := 1.0;
end;

function WithOnes(const X: TStatsMatrix; N: Integer): TStatsMatrix;
var
  J: Integer;
begin
  Result := nil;
  SetLength(Result, Length(X) + 1);
  Result[0] := Ones(N);
  for J := 0 to High(X) do
    Result[J + 1] := X[J];
end;

function AddConstant(const X: TStatsMatrix): TStatsMatrix;
var
  J: Integer;
begin
  if Length(X) = 0 then
    raise EStatsError.Create('AddConstant needs at least one column');
  CheckMatrix(X, Length(X[0]));
  for J := 0 to High(X) do
    if IsConstant(X[J]) and (X[J][0] <> 0.0) then
      Exit(Copy(X));
  Result := WithOnes(X, Length(X[0]));
end;

{ Whether the regressors have a constant column or add up to one }
function HasConstant(const X: TStatsMatrix; Rank: Integer): Boolean;
var
  J, N: Integer;
begin
  for J := 0 to High(X) do
    if IsConstant(X[J]) and (X[J][0] <> 0.0) then
      Exit(True);
  N := Length(X[0]);
  Result := (N > Length(X)) and
    (Solve(Ones(N), WithOnes(X, N)).Rank = Rank);
end;

function Combine(const Params: TDoubleArray; const X: TStatsMatrix):
  TDoubleArray;
var
  I, J: Integer;
begin
  Result := nil;
  SetLength(Result, Length(X[0]));
  for J := 0 to High(X) do
    for I := 0 to High(Result) do
      Result[I] := Result[I] + Params[J] * X[J][I];
end;

function Ols(const Y: TDoubleArray; const X: TStatsMatrix): TOlsResult;
  { entry point }
var
  S: TSolution;
  K, I, J: Integer;
  Tss, HalfN: Double;
begin
  CheckRegression(Y, X);
  S := Solve(Y, X);
  K := Length(X);
  Result := Default(TOlsResult);
  Result.Params := S.Params;
  Result.NObs := Length(Y);
  Result.HasConst := HasConstant(X, S.Rank);
  Result.DfResid := Result.NObs - S.Rank;
  Result.DfModel := S.Rank - Ord(Result.HasConst);
  Result.ConditionNumber := S.Condition;
  Result.Fitted := Combine(S.Params, X);
  SetLength(Result.Resid, Length(Y));
  for I := 0 to High(Y) do
    Result.Resid[I] := Y[I] - Result.Fitted[I];

  Result.Ssr := Dot(Result.Resid, Result.Resid);
  Result.UncenteredTss := Dot(Y, Y);
  Result.CenteredTss := SquaredDeviations(Y, StatsMean(Y));
  if Result.HasConst then
    Tss := Result.CenteredTss
  else
    Tss := Result.UncenteredTss;
  Result.Ess := Tss - Result.Ssr;
  Result.RSquared := 1.0 - Quotient(Result.Ssr, Tss);
  if Result.DfResid = 0 then
  begin
    Result.Scale := MissingValue;
    Result.AdjRSquared := MissingValue;
  end
  else
  begin
    Result.Scale := Result.Ssr / Result.DfResid;
    Result.AdjRSquared := 1.0 - (Result.NObs - Ord(Result.HasConst)) /
      Result.DfResid * (1.0 - Result.RSquared);
  end;
  if Result.DfModel = 0 then
    Result.FValue := MissingValue
  else
    Result.FValue := Quotient(Result.Ess / Result.DfModel, Result.Scale);
  Result.FPValue := FDistSf(Result.FValue, Result.DfModel, Result.DfResid);

  HalfN := 0.5 * Result.NObs;
  if Result.Ssr > 0.0 then
    Result.LogLik := -HalfN * (System.Ln(2.0 * System.Pi) +
      System.Ln(Result.Ssr / Result.NObs) + 1.0)
  else
    Result.LogLik := MathX.Inf;
  Result.Aic := -2.0 * Result.LogLik + 2.0 * S.Rank;
  Result.Bic := -2.0 * Result.LogLik + System.Ln(Result.NObs) * S.Rank;

  Result.CovParams := S.Inverse;
  SetLength(Result.StdErr, K);
  SetLength(Result.TValues, K);
  SetLength(Result.PValues, K);
  for J := 0 to K - 1 do
  begin
    for I := 0 to K - 1 do
      if Math.IsNan(Result.Scale) or Math.IsInfinite(Result.Scale) then
        Result.CovParams[J][I] := MissingValue
      else
        Result.CovParams[J][I] := S.Inverse[J][I] * Result.Scale;
    if Math.IsNan(Result.CovParams[J][J]) then
      Result.StdErr[J] := MissingValue
    else
      Result.StdErr[J] := System.Sqrt(Result.CovParams[J][J]);
    Result.TValues[J] := Quotient(Result.Params[J], Result.StdErr[J]);
    if Math.IsNan(Result.TValues[J]) then
      Result.PValues[J] := MissingValue
    else
      Result.PValues[J] := 2.0 * StudentSf(System.Abs(Result.TValues[J]),
        Result.DfResid);
  end;
end;

procedure CheckAlpha(Alpha: Double);
begin
  if Math.IsNan(Alpha) or (Alpha <= 0.0) or (Alpha >= 1.0) then
    raise EStatsError.Create('Alpha must lie between 0 and 1');
end;

procedure OlsConfInt(const R: TOlsResult; out Lower, Upper: TDoubleArray;
  Alpha: Double);
var
  J: Integer;
  Q: Double;
begin
  CheckAlpha(Alpha);
  Lower := nil;
  Upper := nil;
  SetLength(Lower, Length(R.Params));
  SetLength(Upper, Length(R.Params));
  Q := StudentPpf(1.0 - 0.5 * Alpha, R.DfResid);
  for J := 0 to High(R.Params) do
    if Math.IsNan(R.StdErr[J]) then
    begin
      Lower[J] := MissingValue;
      Upper[J] := MissingValue;
    end
    else
    begin
      Lower[J] := R.Params[J] - Q * R.StdErr[J];
      Upper[J] := R.Params[J] + Q * R.StdErr[J];
    end;
end;

function OlsPredict(const R: TOlsResult; const X: TStatsMatrix):
  TDoubleArray;
begin
  if Length(X) <> Length(R.Params) then
    raise EStatsError.CreateFmt('the model has %d regressors, not %d',
      [Length(R.Params), Length(X)]);
  if Length(X) > 0 then
    CheckMatrix(X, Length(X[0]));
  Result := Combine(R.Params, X);
end;

function MissingColumns(K, N: Integer): TStatsMatrix;
var
  I, J: Integer;
begin
  Result := nil;
  SetLength(Result, K, N);
  for J := 0 to K - 1 do
    for I := 0 to N - 1 do
      Result[J][I] := MissingValue;
end;

function RollingOls(const Y: TDoubleArray; const X: TStatsMatrix;
  Window: Integer; MinObs: Integer; Expanding: Boolean):
  TRollingOlsResult;
  { entry point }
var
  N, K, I, J, Last, First, Used: Integer;
  Present: array of Boolean = nil;
  PartY: TDoubleArray;
  PartX: TStatsMatrix = nil;
  S: TSolution;
  Ssr, Tss: Double;
  HasConst: Boolean;

  { The present rows From..Stop of all columns; returns their number }
  function Take(From, Stop: Integer): Integer;
  var
    R, C: Integer;
  begin
    PartY := nil;
    SetLength(PartY, Stop - From + 1);
    for C := 0 to K - 1 do
    begin
      PartX[C] := nil;
      SetLength(PartX[C], Stop - From + 1);
    end;
    Result := 0;
    for R := From to Stop do
      if Present[R] then
      begin
        PartY[Result] := Y[R];
        for C := 0 to K - 1 do
          PartX[C][Result] := X[C][R];
        Inc(Result);
      end;
    SetLength(PartY, Result);
    for C := 0 to K - 1 do
      SetLength(PartX[C], Result);
  end;

begin
  N := Length(Y);
  K := Length(X);
  CheckMatrix(X, N);
  if MinObs = 0 then
    MinObs := K;
  if (MinObs < K) or (MinObs > Window) then
    raise EStatsError.CreateFmt('MinObs must be at least the number of ' +
      'regressors (%d) and at most the window (%d)', [K, Window]);
  SetLength(Present, N);
  SetLength(PartX, K);
  for I := 0 to N - 1 do
  begin
    Present[I] := not (Math.IsNan(Y[I]) or Math.IsInfinite(Y[I]));
    for J := 0 to K - 1 do
      if Math.IsNan(X[J][I]) or Math.IsInfinite(X[J][I]) then
        Present[I] := False;
  end;
  Result := Default(TRollingOlsResult);
  Result.Params := MissingColumns(K, N);
  Result.StdErr := MissingColumns(K, N);
  Result.RSquared := MissingColumns(1, N)[0];
  SetLength(Result.NObs, N);
  if Take(0, N - 1) < K then
    Exit;
  HasConst := HasConstant(PartX, Solve(PartY, PartX).Rank);

  if Expanding then
    First := MinObs - 1
  else
    First := Window - 1;
  for Last := First to N - 1 do
  begin
    Used := Take(Math.Max(0, Last - Window + 1), Last);
    if Used < MinObs then
      Continue;
    S := Solve(PartY, PartX);
    if S.Rank < K then
      Continue;
    Result.NObs[Last] := Used;
    Ssr := 0.0;
    for I := 0 to Used - 1 do
    begin
      Tss := PartY[I];
      for J := 0 to K - 1 do
        Tss := Tss - S.Params[J] * PartX[J][I];
      Ssr := Ssr + Sqr(Tss);
    end;
    if HasConst then
      Tss := SquaredDeviations(PartY, StatsMean(PartY))
    else
      Tss := Dot(PartY, PartY);
    Result.RSquared[Last] := 1.0 - Quotient(Ssr, Tss);
    for J := 0 to K - 1 do
    begin
      Result.Params[J][Last] := S.Params[J];
      if Used > K then
        Result.StdErr[J][Last] :=
          System.Sqrt(S.Inverse[J][J] * Ssr / (Used - K));
    end;
  end;
end;

procedure RollingOlsConfInt(const R: TRollingOlsResult;
  out Lower, Upper: TStatsMatrix; Alpha: Double);
var
  I, J: Integer;
  Q: Double;
begin
  CheckAlpha(Alpha);
  Lower := MissingColumns(Length(R.Params), Length(R.NObs));
  Upper := MissingColumns(Length(R.Params), Length(R.NObs));
  Q := NormPpf(1.0 - 0.5 * Alpha);
  for J := 0 to High(R.Params) do
    for I := 0 to High(R.NObs) do
      if not Math.IsNan(R.StdErr[J][I]) then
      begin
        Lower[J][I] := R.Params[J][I] - Q * R.StdErr[J][I];
        Upper[J][I] := R.Params[J][I] + Q * R.StdErr[J][I];
      end;
end;

function PolyFit(const X, Y: TDoubleArray; Degree: Integer): TDoubleArray;
var
  Powers: TStatsMatrix = nil;
  Norms: TDoubleArray = nil;
  I, J, Rank: Integer;
begin
  if Degree < 0 then
    raise EStatsError.Create('the degree must not be negative');
  CheckPair(X, Y, Degree + 1, 'PolyFit');
  SetLength(Powers, Degree + 1);
  SetLength(Norms, Degree + 1);
  Powers[Degree] := Ones(Length(X));
  for J := Degree - 1 downto 0 do
  begin
    SetLength(Powers[J], Length(X));
    for I := 0 to High(X) do
      Powers[J][I] := Powers[J + 1][I] * X[I];
  end;
  for J := 0 to Degree do
  begin
    Norms[J] := System.Sqrt(Dot(Powers[J], Powers[J]));
    if Norms[J] = 0.0 then
      Norms[J] := 1.0;
    for I := 0 to High(X) do
      Powers[J][I] := Powers[J][I] / Norms[J];
  end;
  Result := LeastSquares(Y, Powers, Rank);
  for J := 0 to Degree do
    Result[J] := Result[J] / Norms[J];
end;

function PolyVal(const Coefs: TDoubleArray; X: Double): Double;
var
  I: Integer;
begin
  Result := 0.0;
  for I := 0 to High(Coefs) do
    Result := Result * X + Coefs[I];
end;

{ ---- Tests ---- }

function HetWhite(const Resid: TDoubleArray; const X: TStatsMatrix):
  THetWhiteResult;
  { entry point }
var
  Squares: TDoubleArray = nil;
  Products: TStatsMatrix = nil;
  Fit: TOlsResult;
  I, J, R, Count: Integer;
  Found: Boolean;
begin
  CheckMatrix(X, Length(Resid));
  Found := False;
  for J := 0 to High(X) do
    if IsConstant(X[J]) and (X[J][0] <> 0.0) then
      Found := True;
  if not Found or (Length(X) < 2) then
    raise EStatsError.Create('White''s test needs a constant and at least ' +
      'one other regressor');
  SetLength(Squares, Length(Resid));
  for R := 0 to High(Resid) do
    Squares[R] := Sqr(Resid[R]);
  SetLength(Products, Length(X) * (Length(X) + 1) div 2, Length(Resid));
  Count := 0;
  for I := 0 to High(X) do
    for J := I to High(X) do
    begin
      for R := 0 to High(Resid) do
        Products[Count][R] := X[I][R] * X[J][R];
      Inc(Count);
    end;
  Fit := Ols(Squares, Products);
  Result.LmStat := Fit.NObs * Fit.RSquared;
  Result.LmPValue := Chi2Sf(Result.LmStat, Fit.DfModel);
  Result.FStat := Fit.FValue;
  Result.FPValue := Fit.FPValue;
end;

function TTestInd(const A, B: TDoubleArray; EqualVar: Boolean;
  Alternative: TAlternative): TTestResult;
  { entry point }
var
  MeanA, MeanB, VarA, VarB, Error: Double;
  NA, NB: Integer;
begin
  StatsCheckFinite(A, 2, 'TTestInd');
  StatsCheckFinite(B, 2, 'TTestInd');
  NA := Length(A);
  NB := Length(B);
  MeanA := StatsMean(A);
  MeanB := StatsMean(B);
  VarA := SquaredDeviations(A, MeanA) / (NA - 1);
  VarB := SquaredDeviations(B, MeanB) / (NB - 1);
  if EqualVar then
  begin
    Result.Df := NA + NB - 2.0;
    Error := System.Sqrt(((NA - 1) * VarA + (NB - 1) * VarB) / Result.Df *
      (1.0 / NA + 1.0 / NB));
  end
  else
  begin
    VarA := VarA / NA;
    VarB := VarB / NB;
    Error := System.Sqrt(VarA + VarB);
    Result.Df := Quotient(Sqr(VarA + VarB),
      Sqr(VarA) / (NA - 1) + Sqr(VarB) / (NB - 1));
    if Math.IsNan(Result.Df) then
      Result.Df := 1.0;
  end;
  Result.Statistic := Quotient(MeanA - MeanB, Error);
  if Math.IsNan(Result.Statistic) then
    Result.PValue := MissingValue
  else
    Result.PValue := TailPValue(Result.Statistic,
      StudentSf(Result.Statistic, Result.Df),
      StudentSf(-Result.Statistic, Result.Df), Alternative);
end;

{ Ranks from 1, the mean rank for equal values }
function AverageRanks(const X: TDoubleArray): TDoubleArray;
var
  Order: TIntArray;
  I, J, K: Integer;
begin
  Order := StatsArgSort(X);
  Result := nil;
  SetLength(Result, Length(X));
  I := 0;
  while I < Length(X) do
  begin
    J := I;
    while (J < High(X)) and (X[Order[J + 1]] = X[Order[I]]) do
      Inc(J);
    for K := I to J do
      Result[Order[K]] := 0.5 * (I + J) + 1.0;
    I := J + 1;
  end;
end;

function SpearmanR(const X, Y: TDoubleArray): TTestResult;
  { entry point }
var
  RankX, RankY: TDoubleArray;
  Mean, Sxy: Double;
  I: Integer;
begin
  CheckPair(X, Y, 3, 'SpearmanR');
  Result.Df := Length(X) - 2;
  if IsConstant(X) or IsConstant(Y) then
  begin
    Result.Statistic := MissingValue;
    Result.PValue := MissingValue;
    Exit;
  end;
  RankX := AverageRanks(X);
  RankY := AverageRanks(Y);
  Mean := 0.5 * (Length(X) + 1.0);
  Sxy := 0.0;
  for I := 0 to High(X) do
    Sxy := Sxy + (RankX[I] - Mean) * (RankY[I] - Mean);
  Result.Statistic := EnsureRange(Sxy /
    (System.Sqrt(SquaredDeviations(RankX, Mean)) *
     System.Sqrt(SquaredDeviations(RankY, Mean))), -1.0, 1.0);
  if System.Abs(Result.Statistic) = 1.0 then
    Result.PValue := 0.0
  else
    Result.PValue := 2.0 * StudentSf(System.Abs(Result.Statistic) *
      System.Sqrt(Result.Df / ((1.0 + Result.Statistic) *
      (1.0 - Result.Statistic))), Result.Df);
end;

{ The number of pairs I < J with X[I] > X[J] }
function CountInversions(const X: TDoubleArray): Int64;
var
  From, Into, Swap: TDoubleArray;
  N, Width, Start, Middle, Stop, I, J, K: Integer;
begin
  Result := 0;
  N := Length(X);
  From := Copy(X);
  Into := nil;
  SetLength(Into, N);
  Width := 1;
  while Width < N do
  begin
    Start := 0;
    while Start < N do
    begin
      Middle := Math.Min(Start + Width, N);
      Stop := Math.Min(Middle + Width, N);
      I := Start;
      J := Middle;
      for K := Start to Stop - 1 do
        if (I < Middle) and ((J >= Stop) or (From[I] <= From[J])) then
        begin
          Into[K] := From[I];
          Inc(I);
        end
        else
        begin
          Into[K] := From[J];
          Inc(J);
          Result := Result + (Middle - I);
        end;
      Start := Stop;
    end;
    Swap := From;
    From := Into;
    Into := Swap;
    Width := Width * 2;
  end;
end;

type
  TTieCounts = record
    Pairs: Int64;                { sum of t (t - 1) / 2 }
    Triples, Weighted: Double;   { t (t-1) (t-2); t (t-1) (2t + 5) }
  end;

{ Over the runs of equal values of X in the given order; with Also, runs
  that are equal in both }
function CountTies(const X, Also: TDoubleArray; const Order: TIntArray):
  TTieCounts;
var
  I, J: Integer;
  T: Double;
begin
  Result := Default(TTieCounts);
  I := 0;
  while I < Length(Order) do
  begin
    J := I + 1;
    while (J < Length(Order)) and (X[Order[J]] = X[Order[I]]) and
      ((Also = nil) or (Also[Order[J]] = Also[Order[I]])) do
      Inc(J);
    T := J - I;
    Result.Pairs := Result.Pairs + Int64(J - I) * (J - I - 1) div 2;
    Result.Triples := Result.Triples + T * (T - 1.0) * (T - 2.0);
    Result.Weighted := Result.Weighted + T * (T - 1.0) * (2.0 * T + 5.0);
    I := J;
  end;
end;

{ The chance of at most C discordant pairs of N, or as many concordant
  ones, among all orders of N different values }
function KendallExact(N: Integer; C: Int64): Double;
var
  Counts, Next: TDoubleArray;
  I, J, Last: Integer;
  Sum: Double;
begin
  if 4 * C >= Int64(N) * (N - 1) then
    Exit(1.0);
  Last := C;
  { Counts[I]: the share of the orders of J values with I inversions }
  Counts := nil;
  SetLength(Counts, Last + 1);
  Counts[0] := 1.0;
  for J := 2 to N do
  begin
    Next := nil;
    SetLength(Next, Last + 1);
    Sum := 0.0;
    for I := 0 to Last do
    begin
      Sum := Sum + Counts[I];
      if I >= J then
        Sum := Sum - Counts[I - J];
      Next[I] := Sum / J;
    end;
    Counts := Next;
  end;
  Result := 0.0;
  for I := 0 to Last do
    Result := Result + Counts[I];
  Result := Math.Min(1.0, 2.0 * Result);
end;

function KendallTau(const X, Y: TDoubleArray): TTestResult;
  { entry point }
var
  OrderX, OrderY, Order: TIntArray;
  Moved: TDoubleArray = nil;
  TiesX, TiesY, Both: TTieCounts;
  N, I: Integer;
  Total, Discordant, Score: Int64;
  Pairs, Variance: Double;
begin
  CheckPair(X, Y, 2, 'KendallTau');
  N := Length(X);
  Result.Df := MissingValue;
  Result.Statistic := MissingValue;
  Result.PValue := MissingValue;
  if IsConstant(X) or IsConstant(Y) then
    Exit;
  { sort by Y, then stably by X }
  OrderY := StatsArgSort(Y);
  SetLength(Moved, N);
  for I := 0 to N - 1 do
    Moved[I] := X[OrderY[I]];
  OrderX := StatsArgSort(Moved);
  Order := nil;
  SetLength(Order, N);
  for I := 0 to N - 1 do
    Order[I] := OrderY[OrderX[I]];
  for I := 0 to N - 1 do
    Moved[I] := Y[Order[I]];
  Discordant := CountInversions(Moved);
  TiesX := CountTies(X, nil, Order);
  TiesY := CountTies(Y, nil, OrderY);
  Both := CountTies(X, Y, Order);
  Total := Int64(N) * (N - 1) div 2;
  Score := Total - TiesX.Pairs - TiesY.Pairs + Both.Pairs - 2 * Discordant;
  Result.Statistic := EnsureRange(Score /
    System.Sqrt(Total - TiesX.Pairs) / System.Sqrt(Total - TiesY.Pairs),
    -1.0, 1.0);
  if (TiesX.Pairs = 0) and (TiesY.Pairs = 0) and
    ((N <= 33) or (Math.Min(Discordant, Total - Discordant) <= 1)) then
  begin
    Result.PValue := KendallExact(N,
      Math.Min(Discordant, Total - Discordant));
    Exit;
  end;
  Pairs := N * (N - 1.0);
  Variance := (Pairs * (2.0 * N + 5.0) - TiesX.Weighted - TiesY.Weighted) /
    18.0 + 2.0 * TiesX.Pairs * TiesY.Pairs / Pairs;
  if N > 2 then
    Variance := Variance + TiesX.Triples * TiesY.Triples /
      (9.0 * Pairs * (N - 2.0));
  Result.PValue := 2.0 * NormSf(System.Abs(Score) /
    System.Sqrt(Variance));
end;

function DropMissing(const X: TDoubleArray): TDoubleArray;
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

{ Adds S, the pairs that rise minus those that fall, its variance and the
  number of pairs }
procedure AddScore(const X: TDoubleArray; var S, VarS, Pairs: Double);
var
  Ties: TTieCounts;
  Total: Int64;
  N: Double;
begin
  Ties := CountTies(X, nil, StatsArgSort(X));
  N := Length(X);
  Total := Int64(Length(X)) * (Length(X) - 1) div 2;
  S := S + (Total - Ties.Pairs - 2 * CountInversions(X));
  VarS := VarS + (N * (N - 1.0) * (2.0 * N + 5.0) - Ties.Weighted) / 18.0;
  Pairs := Pairs + Total;
end;

{ The median slope of all pairs that are whole periods apart, per period }
procedure TheilSen(const X: TDoubleArray; Period: Integer;
  var R: TMannKendallResult);
var
  Slopes, Places: TDoubleArray;
  Count: Int64;
  I, J, N: Integer;
begin
  N := Length(X);
  Count := 0;
  for I := 0 to N - 1 do
    Count := Count + (N - 1 - I) div Period;
  if Count > High(Integer) then
    raise EStatsError.Create('the series is too long for its slope');
  Slopes := nil;
  Places := nil;
  SetLength(Slopes, Count);
  SetLength(Places, N);
  Count := 0;
  for I := 0 to N - 1 do
  begin
    if Math.IsNan(X[I]) then
      Continue;
    J := I + Period;
    while J < N do
    begin
      if not Math.IsNan(X[J]) then
      begin
        Slopes[Count] := (X[J] - X[I]) / ((J - I) div Period);
        Inc(Count);
      end;
      Inc(J, Period);
    end;
  end;
  SetLength(Slopes, Count);
  Count := 0;
  for I := 0 to N - 1 do
    if not Math.IsNan(X[I]) then
    begin
      Places[Count] := I;
      Inc(Count);
    end;
  SetLength(Places, Count);
  R.Slope := MedianInPlace(Slopes);
  if Math.IsNan(R.Slope) then
    R.Intercept := R.Slope
  else
    R.Intercept := StatsMedian(DropMissing(X)) -
      StatsMedian(Places) / Period * R.Slope;
end;

procedure FinishTrend(var R: TMannKendallResult; Pairs, Alpha: Double);
begin
  R.Tau := Quotient(R.S, Pairs);
  R.Z := 0.0;
  if R.S > 0.0 then
    R.Z := (R.S - 1.0) / System.Sqrt(R.VarS)
  else if R.S < 0.0 then
    R.Z := (R.S + 1.0) / System.Sqrt(R.VarS);
  R.PValue := 2.0 * NormSf(System.Abs(R.Z));
  R.Trend := 0;
  if System.Abs(R.Z) > NormPpf(1.0 - 0.5 * Alpha) then
    R.Trend := Math.Sign(R.Z);
end;

procedure CheckTrend(const X: TDoubleArray; Alpha: Double);
begin
  CheckAlpha(Alpha);
  StatsCheckFinite(DropMissing(X), 3, 'the Mann-Kendall test');
end;

function MannKendall(const X: TDoubleArray; Alpha: Double;
  PreWhiten: Boolean): TMannKendallResult;
  { entry point }
var
  Present, White: TDoubleArray;
  Mean, Lag, Pairs: Double;
  I: Integer;
begin
  CheckTrend(X, Alpha);
  Present := DropMissing(X);
  if PreWhiten and not IsConstant(Present) then
  begin
    { takes out the correlation with the value before }
    Mean := StatsMean(Present);
    Lag := 0.0;
    for I := 1 to High(Present) do
      Lag := Lag + (Present[I] - Mean) * (Present[I - 1] - Mean);
    Lag := Lag / SquaredDeviations(Present, Mean);
    White := nil;
    SetLength(White, High(Present));
    for I := 1 to High(Present) do
      White[I - 1] := Present[I] - Present[I - 1] * Lag;
    Present := White;
  end;
  Result := Default(TMannKendallResult);
  Pairs := 0.0;
  AddScore(Present, Result.S, Result.VarS, Pairs);
  FinishTrend(Result, Pairs, Alpha);
  TheilSen(X, 1, Result);
end;

function MannKendallSeasonal(const X: TDoubleArray; Period: Integer;
  Alpha: Double): TMannKendallResult;
  { entry point }
var
  Season: TDoubleArray;
  Pairs: Double;
  P, I, Count: Integer;
begin
  CheckTrend(X, Alpha);
  if (Period < 1) or (Period >= Length(X)) then
    raise EStatsError.Create('the period must be positive and shorter ' +
      'than the series');
  Result := Default(TMannKendallResult);
  Pairs := 0.0;
  for P := 0 to Period - 1 do
  begin
    Season := nil;
    Count := (High(X) - P) div Period + 1;
    SetLength(Season, Count);
    for I := 0 to Count - 1 do
      Season[I] := X[P + I * Period];
    AddScore(DropMissing(Season), Result.S, Result.VarS, Pairs);
  end;
  FinishTrend(Result, Pairs, Alpha);
  TheilSen(X, Period, Result);
end;

end.
