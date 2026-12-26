unit StatsChecks;

{ StatsChecks - do the values look normal, and which rows decide the result
  of a regression? As in scipy.stats.shapiro, statsmodels' qqplot and
  results.get_influence():

    Test := StatsChecks.ShapiroWilk(Values);
    if Test.PValue < 0.05 then ...          // not normal

    Fit := StatsModels.Ols(Y, X);
    Influence := StatsChecks.OlsInfluence(Fit, X);
    if Influence.CooksDistance[Row] > 0.5 then ...

  The test of Shapiro and Wilk follows Royston's algorithm AS R94.
  Goldens: src/statschecks_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  PyTypes, StatsModels;

type
  { a value for each row }
  TOlsInfluence = record
    { how far the row lies from the others: hat_diag }
    Leverage: TDoubleArray;
    { how much all forecasts change without the row: cooks_d }
    CooksDistance: TDoubleArray;
    { residuals in standard deviations, taken with the row (standard_resid)
      and without it (student_resid) }
    StandardResid, StudentResid: TDoubleArray;
    { the change of its own forecast: dffits_internal, dffits }
    DfFitsInternal, DfFits: TDoubleArray;
    { [regressor][row]: the change of a coefficient, in standard errors }
    DfBetas: TStatsMatrix;
  end;

{ Statistic: near 1 for a normal distribution. At least 3 values; beyond
  5000 the p-value may not be accurate }
function ShapiroWilk(const X: TDoubleArray): TTestResult;

{ What sm.qqplot draws: the sorted values, and where a standard normal
  distribution would have them }
procedure NormalQuantiles(const X: TDoubleArray; out Theoretical, Sample:
  TDoubleArray);

{ X: the regressors that the fit was made with }
function OlsInfluence(const Fit: TOlsResult; const X: TStatsMatrix):
  TOlsInfluence;

implementation

uses
  Math, MathX;

function Polynomial(const C: array of Double; X: Double): Double;
var
  I: Integer;
begin
  Result := 0;
  { the method of Horner, from the highest power down }
  for I := High(C) downto 0 do
    Result := Result * X + C[I];
end;

function Sorted(const X: TDoubleArray): TDoubleArray;
var
  Order: TIntArray;
  I: Integer;
begin
  Order := StatsModels.StatsArgSort(X);
  Result := nil;
  SetLength(Result, Length(X));
  for I := 0 to High(X) do
    Result[I] := X[Order[I]];
end;

{ the weights of the lower half of N sorted values }
function ShapiroWeights(N: Integer): TDoubleArray;
var
  M: TDoubleArray;
  I, First: Integer;
  Sum, Root, Rsn, Rest, Share: Double;
begin
  Result := nil;
  SetLength(Result, N div 2);
  { for three values the weights are known exactly }
  if N = 3 then
  begin
    Result[0] := Sqrt(0.5);
    Exit;
  end;
  M := nil;
  SetLength(M, N div 2);
  Sum := 0;
  for I := 0 to High(M) do
  begin
    { about the values that a normal sample has at each rank }
    M[I] := StatsModels.NormPpf((I + 0.625) / (N + 0.25));
    { twice, for the upper half, which mirrors the lower one }
    Sum := Sum + 2 * Sqr(M[I]);
  end;
  Root := Sqrt(Sum);
  Rsn := 1 / Sqrt(N);
  { Royston corrects the outermost weights by polynomials in 1 / sqrt(N); M is
    negative here }
  Result[0] := Polynomial([0, 0.221157, -0.147981, -2.07119, 4.434685,
    -2.706056], Rsn) - M[0] / Root;
  { what the outermost pair leaves for the others }
  Rest := Sum - 2 * Sqr(M[0]);
  Share := 1 - 2 * Sqr(Result[0]);
  First := 1;
  { from 6 values on, the second weight is corrected too }
  if N > 5 then
  begin
    Result[1] := Polynomial([0, 0.042981, -0.293762, -1.752461, 5.682633,
      -3.582633], Rsn) - M[1] / Root;
    Rest := Rest - 2 * Sqr(M[1]);
    Share := Share - 2 * Sqr(Result[1]);
    First := 2;
  end;
  { the rest keeps its proportions; all squares together make 1 }
  for I := First to High(M) do
    Result[I] := -M[I] / Sqrt(Rest / Share);
end;

function ShapiroWilk(const X: TDoubleArray): TTestResult;
var
  Y, A: TDoubleArray;
  N, I: Integer;
  Range, Mean, Weight, SumA, SumX, SumAX, Root, Off, Z, Center, Spread,
    Limit: Double;
begin
  StatsModels.StatsCheckFinite(X, 3, 'ShapiroWilk');
  Y := Sorted(X);
  N := Length(Y);
  Range := Y[N - 1] - Y[0];
  if Range <= 0 then
  begin
    { nothing can be said }
    Result.Statistic := 1;
    Result.PValue := 1;
    Exit;
  end;
  Mean := 0;
  for I := 0 to N - 1 do
  begin
    { scaled by the range, which W does not depend on }
    Y[I] := Y[I] / Range;
    Mean := Mean + Y[I] / N;
  end;
  A := ShapiroWeights(N);
  SumA := 0;
  SumX := 0;
  SumAX := 0;
  for I := 0 to N - 1 do
  begin
    Weight := 0;
    { the lower half counts negative, the upper half positive, a value in the
      middle not at all }
    if I < N div 2 then
      Weight := -A[I]
    else if N - 1 - I < N div 2 then
      Weight := A[N - 1 - I];
    SumA := SumA + Sqr(Weight);
    SumX := SumX + Sqr(Y[I] - Mean);
    SumAX := SumAX + Weight * (Y[I] - Mean);
  end;
  { 1 - W, without the loss of digits near W = 1 }
  { W is the squared correlation of the values with the weights }
  Root := Sqrt(SumA * SumX);
  Off := (Root - SumAX) * (Root + SumAX) / (SumA * SumX);
  Result.Statistic := 1 - Off;
  { for three values the distribution of W is known, and W is at least 0.75 }
  if N = 3 then
  begin
    if Result.Statistic < 0.75 then
      Result.Statistic := 0.75;
    Result.PValue := Max(0.0, 6 / Pi *
      (ArcSin(Min(1.0, Sqrt(Result.Statistic))) - Pi / 3));
    Exit;
  end;
  { a perfect fit }
  if Off <= 0 then
  begin
    Result.PValue := 1;
    Exit;
  end;
  Z := Ln(Off);
  { a transform of 1 - W is about normal; its center and spread come from fits
    by Royston, for small and for larger samples }
  if N <= 11 then
  begin
    Limit := 0.459 * N - 2.273;
    { beyond what the transform can take: surely not normal }
    if Z >= Limit then
    begin
      Result.PValue := 1E-99;
      Exit;
    end;
    Z := -Ln(Limit - Z);
    Center := Polynomial([0.544, -0.39978, 0.025054, -6.714E-4], N);
    Spread := Exp(Polynomial([1.3822, -0.77857, 0.062767, -0.0020322], N));
  end
  else
  begin
    Center := Polynomial([-1.5861, -0.31082, -0.083751, 0.0038915], Ln(N));
    Spread := Exp(Polynomial([-0.4803, -0.082676, 0.0030302], Ln(N)));
  end;
  Result.PValue := StatsModels.NormSf((Z - Center) / Spread);
end;

procedure NormalQuantiles(const X: TDoubleArray; out Theoretical, Sample:
  TDoubleArray);
var
  I: Integer;
begin
  StatsModels.StatsCheckFinite(X, 1, 'NormalQuantiles');
  Sample := Sorted(X);
  Theoretical := nil;
  SetLength(Theoretical, Length(X));
  for I := 0 to High(X) do
    { the ranks divided by N + 1, so that neither 0 nor 1 occurs }
    Theoretical[I] := StatsModels.NormPpf((I + 1) / (Length(X) + 1));
end;

function OlsInfluence(const Fit: TOlsResult; const X: TStatsMatrix):
  TOlsInfluence;
var
  K, N, Row, I, J: Integer;
  { the row times the inverse of X'X }
  W: TDoubleArray;
  Hat, Resid, Without, Outside: Double;
begin
  K := Length(Fit.Params);
  N := Fit.NObs;
  if (Length(X) <> K) or (K = 0) or (Length(X[0]) <> N) then
    raise EStatsError.Create('OlsInfluence: X does not belong to the fit');
  { one row is left out, and a variance must still be possible }
  if Fit.DfResid < 2 then
    raise EStatsError.Create('OlsInfluence: too few rows');
  if Fit.Scale <= 0 then
    raise EStatsError.Create('OlsInfluence: the fit has no residuals');
  Result := Default(TOlsInfluence);
  SetLength(Result.Leverage, N);
  SetLength(Result.CooksDistance, N);
  SetLength(Result.StandardResid, N);
  SetLength(Result.StudentResid, N);
  SetLength(Result.DfFitsInternal, N);
  SetLength(Result.DfFits, N);
  SetLength(Result.DfBetas, K, N);
  W := nil;
  SetLength(W, K);
  for Row := 0 to N - 1 do
  begin
    Hat := 0;
    for I := 0 to K - 1 do
    begin
      W[I] := 0;
      for J := 0 to K - 1 do
        { CovParams is the inverse of X'X times the scale, which is taken out
          here }
        W[I] := W[I] + Fit.CovParams[I][J] / Fit.Scale * X[J][Row];
      Hat := Hat + W[I] * X[I][Row];
    end;
    { the leverage: how much the row pulls the fit towards itself }
    Result.Leverage[Row] := Hat;
    Resid := Fit.Resid[Row];
    Outside := 1 - Hat;
    if Outside < 1E-12 then
    begin
      { the fit goes through this row whatever its value is }
      Result.CooksDistance[Row] := MathX.NaN;
      Result.StandardResid[Row] := MathX.NaN;
      Result.StudentResid[Row] := MathX.NaN;
      Result.DfFitsInternal[Row] := MathX.NaN;
      Result.DfFits[Row] := MathX.NaN;
      for I := 0 to K - 1 do
        Result.DfBetas[I][Row] := MathX.NaN;
      Continue;
    end;
    { the variance of the residuals when the row is left out }
    { found without a new regression, from the residual and the leverage }
    Without := (Fit.Ssr - Sqr(Resid) / Outside) / (Fit.DfResid - 1);
    { the residual in units of its own deviation }
    Result.StandardResid[Row] := Resid / Sqrt(Fit.Scale * Outside);
    { how far all coefficients move together without this row }
    Result.CooksDistance[Row] := Sqr(Result.StandardResid[Row]) / K * Hat /
      Outside;
    Result.DfFitsInternal[Row] := Result.StandardResid[Row] *
      Sqrt(Hat / Outside);
    if Without <= 0 then
    begin
      Result.StudentResid[Row] := MathX.NaN;
      Result.DfFits[Row] := MathX.NaN;
      for I := 0 to K - 1 do
        Result.DfBetas[I][Row] := MathX.NaN;
      Continue;
    end;
    { the same residual, measured by a variance that the row itself has no
      part in }
    Result.StudentResid[Row] := Resid / Sqrt(Without * Outside);
    Result.DfFits[Row] := Result.StudentResid[Row] * Sqrt(Hat / Outside);
    for I := 0 to K - 1 do
      { how far each coefficient moves, in units of its standard error }
      Result.DfBetas[I][Row] := W[I] * Resid / Outside / Sqrt(Without *
        Fit.CovParams[I][I] / Fit.Scale);
  end;
end;

end.
