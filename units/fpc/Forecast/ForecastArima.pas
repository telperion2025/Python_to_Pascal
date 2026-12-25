unit ForecastArima;

{ ForecastArima - ARIMA models with seasons, a mean or drift and
  regressors, and AutoARIMA, which chooses the orders.

    M := ForecastArima.ArimaFit(Y, ForecastArima.ArimaOrder(2, 1, 1,
      0, 1, 0, 12));
    M := ForecastArima.AutoArima(Y, ForecastArima.AutoArimaOptions(12));
    F := ForecastArima.ArimaForecast(M, 24);

  Translated from statsforecast 2.1.1 (python/statsforecast/arima.py and
  src/arima.cpp, Nixtla), which follows arima of R and auto.arima of the R
  package forecast. License: Apache-2.0, see LICENSE-statsforecast.txt;
  the changes are listed in NOTICE.md. The parameters come from the
  conditional sum of squares first and then from the exact likelihood by a
  Kalman filter ('CSS-ML').

  Differences from Python:
    - statsforecast 2.1.1 keeps the state covariance of one evaluation of
      the likelihood as the start of the next. With differences the diffuse
      start is lost and the likelihood is wrong: for the airline passengers
      with (2,1,1)(0,1,0)[12] it gives an AIC of 1028.05, while R,
      statsmodels and this unit give 1017.85. The goldens come from
      statsforecast with that repaired.
    - The likelihood is that of the series after the differences. A filter
      over the series itself, as there and in R, comes to the same but for
      its start variance of 1e6, which should be infinite.
    - The start covariance of the filter follows from the autocovariances
      instead of Gardner's algorithm, which is inexact near a unit root.
    - When the first step gives a model that is not stationary, ArimaFit
      starts the second from one nearby and from zeros, and takes the
      better result; statsforecast returns NaN. AutoArima leaves such a
      model out, as there.
    - AutoArima takes one difference less when a regressor would become
      constant, as in R; statsforecast looks at the wrong columns for the
      season.
    - The AICc is infinite when the series is too short for its correction,
      and AutoArima leaves out models without more values than
      coefficients. In statsforecast and R the correction then turns
      negative and favours the models with the most coefficients.
    - With regressors a constant series gives a model that has them, with
      coefficients of 0, so that ArimaForecast takes them.
    - Missing values raise EForecastError; TablesTime can fill them.

  The time of ArimaFit grows fast with the length of the season: with a
  season of 365 and 800 values it takes 6 to 45 seconds, and AutoArima fits
  dozens of models. ArimaFitFast, and AutoArima with the option Fast, take
  1 to 2 seconds for each. They are not from Python. The likelihood is the
  same, but computed by the recursions of M. Morf, G. S. Sidhu and
  T. Kailath ("Some New Algorithms for Recursive Estimation in Constant,
  Linear, Discrete-Time Systems", 1974), which need vectors in place of
  matrices; the search takes its slopes from both sides of a point. The
  slow likelihood confirms the result, and takes over if rounding has
  spoilt the fast one. For ordinary series the forecasts agree with those
  of ArimaFit to a small part of the standard error. Where the likelihood
  has several peaks, as for very short or exactly regular series, either
  of them can find the higher one.

  Not here: standard errors of the coefficients, the methods 'CSS' and
  'ML' alone, fixed coefficients, other distributions than the normal one,
  other tests than KPSS and the strength of the season, simulation and
  conformal intervals.

  Goldens: src/forecast_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  PyTypes, StatsModels, Forecast;

type
  TDoubleArray = Forecast.TDoubleArray;
  TStringArray = PyTypes.TStringArray;
  TStatsMatrix = StatsModels.TStatsMatrix;

  { (P,D,Q)(SP,SD,SQ)[Period]: autoregressive terms, differences and
    moving average terms, then the same for the season }
  TArimaOrder = record
    P, D, Q: Integer;
    SP, SD, SQ: Integer;
    Period: Integer;
  end;

  TArimaModel = record
    Order: TArimaOrder;
    HasMean, HasDrift: Boolean;
    Names: TStringArray;         { ar1, ma1, sar1, sma1, intercept, drift,
                                   ex_1 and so on }
    Coefs: TDoubleArray;
    Sigma2: Double;              { infinite without more values than Coefs }
    LogLik, Aic, Aicc, Bic: Double;
    NObs: Integer;               { without those that differences cost }
    Fitted, Resid: TDoubleArray; { the residuals are standardized }
    { For the forecast: the polynomials multiplied out, the state after the
      last value and its covariance }
    Phi, Theta, Delta: TDoubleArray;
    State: TDoubleArray;
    Covariance: TStatsMatrix;
    Count: Integer;              { values in the series }
  end;

  TArimaCriterion = (acAicc, acAic, acBic);

  { Made with AutoArimaOptions }
  TAutoArimaOptions = record
    Period: Integer;
    D, SD: Integer;              { differences; -1 lets tests decide }
    MaxP, MaxQ, MaxSP, MaxSQ: Integer;
    MaxOrder: Integer;           { of P + Q + SP + SQ, if not Stepwise }
    MaxD, MaxSD: Integer;
    StartP, StartQ, StartSP, StartSQ: Integer;
    Criterion: TArimaCriterion;
    Stepwise: Boolean;           { tries only the neighbours of the best }
    MaxModels: Integer;          { if Stepwise; at least the first 5 }
    { compares the models by the conditional sum of squares, which is
      faster }
    Approximation: Boolean;
    { fits every model as ArimaFitFast does }
    Fast: Boolean;
    AllowDrift, AllowMean: Boolean;
  end;

function ArimaOrder(P, D, Q: Integer; SP: Integer = 0; SD: Integer = 0;
  SQ: Integer = 0; Period: Integer = 1): TArimaOrder;
{ ARIMA(order=, season_length=, seasonal_order=, include_mean=,
  include_drift=).fit(Y, X). The mean needs a model without differences,
  the drift one with a single difference; otherwise they are left out. X
  has a column for each regressor. }
function ArimaFit(const Y: TDoubleArray; const Order: TArimaOrder;
  IncludeMean: Boolean = True; IncludeDrift: Boolean = False;
  const X: TStatsMatrix = nil): TArimaModel;
{ The model of ArimaFit in a fraction of the time when the season is long.
  The results can differ a little; see above. }
function ArimaFitFast(const Y: TDoubleArray; const Order: TArimaOrder;
  IncludeMean: Boolean = True; IncludeDrift: Boolean = False;
  const X: TStatsMatrix = nil): TArimaModel;

function AutoArimaOptions(Period: Integer = 1): TAutoArimaOptions;
{ AutoARIMA(season_length=, ...).fit(Y, X) }
function AutoArima(const Y: TDoubleArray; const Options: TAutoArimaOptions;
  const X: TStatsMatrix = nil): TArimaModel;

{ .predict(h=Horizon, X=, level=[Level]). X has the regressors of the next
  Horizon steps. }
function ArimaForecast(const Model: TArimaModel; Horizon: Integer;
  Level: Double = cDefaultLevel; const X: TStatsMatrix = nil): TForecast;
{ Such as 'ARIMA(2,1,1)(0,1,0)[12] with drift' }
function ArimaName(const Model: TArimaModel): string;

{ ndiffs(Y, max_d=): how many differences until the KPSS test finds the
  series stationary }
function DifferencesNeeded(const Y: TDoubleArray; MaxD: Integer = 2):
  Integer;
{ nsdiffs(Y, period=, max_D=): the same for the season, which must be
  strong in a decomposition by STL }
function SeasonalDifferencesNeeded(const Y: TDoubleArray; Period: Integer;
  MaxD: Integer = 1): Integer;

implementation

uses
  Math, SysUtils, MathX, StatsTime, ForecastOptim;

const
  { the variance at the start of what is not known at all: the values that the
    differences subtract }
  cDiffuse = 1e6;
  { a variance from here on is one of the start, not of the series }
  cLargeGain = 1e4;
  { the search ends when a step gains less than this part of the value }
  cTolerance = 1e-8;
  cMaxIterations = 100;
  { the search visits models that overflow. These masks let such a result
    become infinite or NaN, which the code tests, instead of an exception. }
  cAllExceptions = [exInvalidOp, exDenormalized, exZeroDivide, exOverflow,
    exUnderflow, exPrecision];

type
  TIntArray = PyTypes.TIntArray;

function IsUsual(X: Double): Boolean;
begin
  Result := not (Math.IsNan(X) or Math.IsInfinite(X));
end;

function Zeros(N: Integer): TDoubleArray;
begin
  Result := nil;
  SetLength(Result, N);
end;

{ The positions of the values that are not zero }
function Used(const X: TDoubleArray): TIntArray;
var
  I, N: Integer;
begin
  Result := nil;
  SetLength(Result, Length(X));
  N := 0;
  for I := 0 to High(X) do
    if X[I] <> 0.0 then
    begin
      Result[N] := I;
      Inc(N);
    end;
  SetLength(Result, N);
end;

function Difference(const X: TDoubleArray; Lag, Times: Integer):
  TDoubleArray;
var
  I, K: Integer;
begin
  { a copy, since the loop writes in place }
  Result := Copy(X);
  for K := 1 to Times do
  begin
    { forward through the series: X[I + Lag] still has its old value when it
      is read }
    for I := 0 to High(Result) - Lag do
      Result[I] := Result[I + Lag] - Result[I];
    { each difference costs Lag values at the start }
    SetLength(Result, Math.Max(0, Length(Result) - Lag));
  end;
end;

function AllDifferences(const X: TDoubleArray; const Order: TArimaOrder):
  TDoubleArray;
begin
  { the plain differences first, then the seasonal ones; the order does not
    change the result, only its rounding }
  Result := Difference(Difference(X, 1, Order.D), Order.Period, Order.SD);
end;

{ ---- Coefficients ---- }

{ partrans: any numbers to the coefficients of a stationary model }
procedure MakeStationary(var C: TDoubleArray; First, Count: Integer);
var
  Work: TDoubleArray;
  J, K: Integer;
begin
  { tanh brings every number between -1 and 1; read as partial
    autocorrelations these always make a stationary model }
  for J := First to First + Count - 1 do
    C[J] := Math.TanH(C[J]);
  { the recursion of Durbin and Levinson: from the model with J coefficients
    to the one with J + 1 }
  for J := 1 to Count - 1 do
  begin
    Work := Copy(C, First, J);
    for K := 0 to J - 1 do
      C[First + K] := Work[K] - C[First + J] * Work[J - K - 1];
  end;
end;

{ The partial autocorrelations of an autoregressive model; False when it
  is not stationary }
function PartialsOf(var C: TDoubleArray; First, Count: Integer): Boolean;
var
  Work: TDoubleArray;
  J, K: Integer;
  A: Double;
begin
  { the same recursion backwards, from the last coefficient to the first }
  for J := Count - 1 downto 0 do
  begin
    { the last coefficient of each model is its partial autocorrelation }
    A := C[First + J];
    { a partial autocorrelation of 1 or more means a root on or inside the
      unit circle }
    if Math.IsNan(A) or (System.Abs(A) >= 1.0) then
      Exit(False);
    Work := Copy(C, First, J);
    for K := 0 to J - 1 do
      C[First + K] := (Work[K] + A * Work[J - K - 1]) / (1.0 - A * A);
  end;
  Result := True;
end;

{ The inverse of MakeStationary. If the model is not stationary it returns
  False, and the roots move away from 0 until it is. }
function FreeForm(var C: TDoubleArray; First, Count: Integer): Boolean;
var
  Given: TDoubleArray;
  J: Integer;
  Factor: Double;
begin
  Given := Copy(C, First, Count);
  Result := True;
  { a model that is not stationary has no free form }
  while not PartialsOf(C, First, Count) do
  begin
    Result := False;
    Factor := 1.0;
    { lag J + 1 times 0.95^(J + 1): every root moves away from 0 by the factor
      1 / 0.95 }
    for J := 0 to Count - 1 do
    begin
      Factor := Factor * 0.95;
      if IsUsual(Given[J]) then
        Given[J] := Given[J] * Factor
      else
        Given[J] := 0.0;
      { PartialsOf has changed C, so all of it is set again }
      C[First + J] := Given[J];
    end;
  end;
  for J := First to First + Count - 1 do
    C[J] := Math.ArcTanH(C[J]);
end;

{ Whether 1 - C[0] z - C[1] z^2 ... has a root closer to 0 than 1.01. As
  in statsforecast a single coefficient passes. }
function RootTooNear(const C: TDoubleArray): Boolean;
var
  Scaled: TDoubleArray;
  Last, J: Integer;
  Power: Double;
begin
  Last := High(C);
  { coefficients of about 0 at the end add no root }
  while (Last >= 0) and (System.Abs(C[Last]) <= 1e-8) do
    Dec(Last);
  { none left, or a single one }
  if Last <= 0 then
    Exit(False);
  Scaled := Copy(C, 0, Last + 1);
  Power := 1.0;
  { lag J + 1 times 1.01^(J + 1) moves every root closer to 0 by that factor }
  for J := 0 to Last do
  begin
    Power := Power * 1.01;
    Scaled[J] := Scaled[J] * Power;
  end;
  { stationary after that means that all roots were beyond 1.01 }
  Result := not PartialsOf(Scaled, 0, Last + 1);
end;

{ The polynomial whose lags the differences subtract: -(1 - B)^D
  (1 - B^Period)^SD without the leading 1 }
function DeltaOf(const Order: TArimaOrder): TDoubleArray;
var
  Full: TDoubleArray;

  procedure Multiply(Lag: Integer);
  var
    Old: TDoubleArray;
    I: Integer;
  begin
    { Full times (1 - B^Lag): the old polynomial less itself, Lag places on }
    Old := Copy(Full);
    SetLength(Full, Length(Old) + Lag);
    for I := Length(Old) to High(Full) do
      Full[I] := 0.0;
    for I := 0 to High(Old) do
      Full[I + Lag] := Full[I + Lag] - Old[I];
  end;

var
  I: Integer;
begin
  { start with the polynomial 1 }
  Full := nil;
  SetLength(Full, 1);
  Full[0] := 1.0;
  for I := 1 to Order.D do
    Multiply(1);
  for I := 1 to Order.SD do
    Multiply(Order.Period);
  { without the leading 1, and with the sign turned: the filter adds these
    terms to the difference to get the value back }
  Result := Copy(Full, 1, High(Full));
  for I := 0 to High(Result) do
    Result[I] := -Result[I];
end;

{ ---- Kalman filter ---- }

{ What an error of 1 adds to each element of the state }
function ImpulseOf(const Phi, Theta: TDoubleArray): TDoubleArray;
var
  I: Integer;
begin
  { the state needs a place for each autoregressive lag, and for the error
    with each moving average lag }
  Result := Zeros(Math.Max(Length(Phi), Length(Theta) + 1));
  Result[0] := 1.0;
  for I := 0 to High(Theta) do
    Result[I + 1] := Theta[I];
end;

{ Solves A X = B in place by elimination with pivots; False when A is
  singular }
function Solve(var A: TStatsMatrix; var B: TDoubleArray): Boolean;
var
  I, J, K, Best: Integer;
  Row: TDoubleArray;
  C: Double;
begin
  for K := 0 to High(B) do
  begin
    { the row with the largest number in this column is the pivot }
    Best := K;
    for I := K + 1 to High(B) do
      if System.Abs(A[I][K]) > System.Abs(A[Best][K]) then
        Best := I;
    { no pivot: the rows depend on each other, or the numbers are spoilt }
    if (A[Best][K] = 0.0) or not IsUsual(A[Best][K]) then
      Exit(False);
    { swapping two rows only moves references }
    Row := A[K];
    A[K] := A[Best];
    A[Best] := Row;
    C := B[K];
    B[K] := B[Best];
    B[Best] := C;
    { remove unknown K from the rows below }
    for I := K + 1 to High(B) do
    begin
      C := A[I][K] / A[K][K];
      { the matrix has many zeros, which need no work }
      if C = 0.0 then
        Continue;
      { column K itself is not cleared, since nothing reads it again }
      for J := K + 1 to High(B) do
        A[I][J] := A[I][J] - C * A[K][J];
      B[I] := B[I] - C * B[K];
    end;
  end;
  { the last unknown first, then the ones before it from those known }
  for K := High(B) downto 0 do
  begin
    for J := K + 1 to High(B) do
      B[K] := B[K] - A[K][J] * B[J];
    B[K] := B[K] / A[K][K];
  end;
  Result := True;
end;

{ The covariance P of the state X of a stationary model. As X[i] is
  R[i] E + Phi[i] Y + X[i+1], the last two of the step before,
    P[i][j] = R[i] R[j] + Phi[i] Phi[j] P[0][0] + Phi[i] P[0][j+1] +
      Phi[j] P[0][i+1] + P[i+1][j+1],
  and the first row follows from the autocovariances of the series, which
  the equations of Yule and Walker give. }
function StationaryCovariance(const Phi, Impulse: TDoubleArray;
  out P: TStatsMatrix): Boolean;
var
  A: TStatsMatrix = nil;
  Gamma, Psi, Row: TDoubleArray;
  PhiUsed: TIntArray;
  R, I, J, K: Integer;
  S: Double;
begin
  R := Length(Impulse);
  PhiUsed := Used(Phi);
  { what an error of 1 adds to the series I steps later }
  Psi := Copy(Impulse);
  for I := 1 to R - 1 do
    for K := 0 to High(PhiUsed) do
      if PhiUsed[K] < I then
        Psi[I] := Psi[I] + Phi[PhiUsed[K]] * Psi[I - PhiUsed[K] - 1];
  { the autocovariances }
  Gamma := Zeros(Length(Phi) + 1);
  SetLength(A, Length(Gamma), Length(Gamma));
  { the equation of lag I: Gamma[I] less the sum of Phi[K] Gamma[|I - K|],
    with K a lag, is what the errors shared by both values give }
  for I := 0 to High(Gamma) do
  begin
    { the side of the errors }
    for J := I to R - 1 do
      Gamma[I] := Gamma[I] + Impulse[J] * Psi[J - I];
    A[I][I] := 1.0;
    for K := 0 to High(PhiUsed) do
    begin
      { autocovariances are the same forwards and backwards, so negative lags
        fold back }
      J := System.Abs(I - PhiUsed[K] - 1);
      { two lags can fold to the same column, so this adds up }
      A[I][J] := A[I][J] - Phi[PhiUsed[K]];
    end;
  end;
  if not Solve(A, Gamma) then
    Exit(False);
  { the first row; the element after the last is 0 }
  Row := Zeros(R + 1);
  for I := 0 to R - 1 do
  begin
    S := 0.0;
    { the covariance of the series with element I of the state: the errors
      that they share }
    for K := I to R - 1 do
      S := S + Impulse[K] * Psi[K - I];
    { and the earlier values of the series that they share }
    for K := I to High(Phi) do
      S := S + Phi[K] * Gamma[K - I + 1];
    if not IsUsual(S) then
      Exit(False);
    Row[I] := S;
  end;
  { the series must have a variance above 0 }
  if Row[0] <= 0.0 then
    Exit(False);
  P := nil;
  SetLength(P, R, R);
  { from the last element back, as each needs the one down and right of it }
  for I := R - 1 downto 1 do
    for J := R - 1 downto I do
    begin
      { the error of this step, in both elements }
      S := Impulse[I] * Impulse[J];
      { what element I and J take over from I + 1 and J + 1 }
      if J < R - 1 then
        S := S + P[I + 1][J + 1];
      { beyond the last lag the coefficient is 0 }
      if I < Length(Phi) then
        S := S + Phi[I] * Row[J + 1];
      if J < Length(Phi) then
        S := S + Phi[J] * (Row[I + 1] + Phi[I] * Row[0]);
      P[I][J] := S;
      P[J][I] := S;
    end;
  for J := 0 to R - 1 do
  begin
    P[0][J] := Row[J];
    P[J][0] := Row[J];
  end;
  Result := True;
end;

type
  { The state-space form of the model. The state has R values for the
    ARMA part and the last values of the series for the differences. }
  TFilter = class
  private
    FPhi, FImpulse, FDelta: TDoubleArray;
    FPhiUsed, FDeltaUsed: TIntArray;
    FR, FD: Integer;
    FSize: Integer;              { of the covariance: FR + FD, or FR }
    FState, FNewState, FM: TDoubleArray;
    FP, FNewP, FWork: TStatsMatrix;
    FGain: Double;
    { Leaves the covariance of the last FD elements of the state out }
    procedure Reduce;
    procedure PredictState;
    procedure PredictCovariance;
    { The covariance of the state with the next value, and its variance }
    procedure FindGain;
    function Observed: Double;
  public
    constructor Create(const Phi, Theta, Delta: TDoubleArray);
    { The standardized residuals; nil when the model cannot be used. After
      as many values as the differences cost, those that they subtract are
      known and have no covariance but rounding: Fast leaves it out. }
    function Run(const Y: TDoubleArray; Fast: Boolean): TDoubleArray;
    procedure Forecast(Mean, Variance: PDouble; Horizon: Integer);
  end;

constructor TFilter.Create(const Phi, Theta, Delta: TDoubleArray);
begin
  inherited Create;
  FPhi := Phi;
  FDelta := Delta;
  FD := Length(Delta);
  FR := Math.Max(Length(Phi), Length(Theta) + 1);
  FSize := FR + FD;
  FPhiUsed := Used(Phi);
  FDeltaUsed := Used(Delta);
  FImpulse := ImpulseOf(Phi, Theta);
  { the state: the ARMA part first, then the last FD values of the series }
  FState := Zeros(FR + FD);
  FNewState := Zeros(FR + FD);
  FM := Zeros(FR + FD);
  SetLength(FP, FR + FD, FR + FD);
  SetLength(FNewP, FR + FD, FR + FD);
  SetLength(FWork, FR + FD, FR + FD);
end;

procedure TFilter.PredictState;
var
  I, K: Integer;
begin
  { each element of the ARMA part moves up one place }
  for I := 0 to FR - 2 do
    FNewState[I] := FState[I + 1];
  FNewState[FR - 1] := 0.0;
  { the value of the series now, times the coefficient of each lag }
  for K := 0 to High(FPhiUsed) do
    FNewState[FPhiUsed[K]] := FNewState[FPhiUsed[K]] +
      FPhi[FPhiUsed[K]] * FState[0];
  if FD = 0 then
    Exit;
  { the known values of the series move down one place }
  for I := FR + 1 to FR + FD - 1 do
    FNewState[I] := FState[I - 1];
  { the newest one is the difference plus the values that it subtracts, which
    undoes the differences }
  FNewState[FR] := FState[0];
  for K := 0 to High(FDeltaUsed) do
    FNewState[FR] := FNewState[FR] + FDelta[FDeltaUsed[K]] *
      FState[FR + FDeltaUsed[K]];
end;

{ FNewP := T FP T' + V }
procedure TFilter.PredictCovariance;
var
  I, J, K, L, Size: Integer;
  C: Double;
  From, Target: PDouble;
begin
  Size := FSize;
  { T FP, row by row }
  { T moves rows up, as PredictState moves elements }
  for I := 0 to FR - 2 do
    Move(FP[I + 1][0], FWork[I][0], Size * SizeOf(Double));
  FillChar(FWork[FR - 1][0], Size * SizeOf(Double), 0);
  { row 0, times the coefficient, into the row of each lag }
  for K := 0 to High(FPhiUsed) do
  begin
    C := FPhi[FPhiUsed[K]];
    From := @FP[0][0];
    Target := @FWork[FPhiUsed[K]][0];
    for J := 0 to Size - 1 do
      Target[J] := Target[J] + C * From[J];
  end;
  if Size > FR then
  begin
    { the rows for the past values move down }
    for I := FR + 1 to Size - 1 do
      Move(FP[I - 1][0], FWork[I][0], Size * SizeOf(Double));
    Move(FP[0][0], FWork[FR][0], Size * SizeOf(Double));
    for K := 0 to High(FDeltaUsed) do
    begin
      C := FDelta[FDeltaUsed[K]];
      From := @FP[FR + FDeltaUsed[K]][0];
      Target := @FWork[FR][0];
      for J := 0 to Size - 1 do
        Target[J] := Target[J] + C * From[J];
    end;
  end;
  { times T' }
  { the same moves again, now along the columns of each row }
  for I := 0 to Size - 1 do
  begin
    From := @FWork[I][0];
    Target := @FNewP[I][0];
    for J := 0 to FR - 2 do
      Target[J] := From[J + 1];
    Target[FR - 1] := 0.0;
    for K := 0 to High(FPhiUsed) do
    begin
      L := FPhiUsed[K];
      Target[L] := Target[L] + FPhi[L] * From[0];
    end;
    if Size > FR then
    begin
      for J := FR + 1 to Size - 1 do
        Target[J] := From[J - 1];
      C := From[0];
      for K := 0 to High(FDeltaUsed) do
        C := C + FDelta[FDeltaUsed[K]] * From[FR + FDeltaUsed[K]];
      Target[FR] := C;
    end;
  end;
  { V: the covariance of the new error, which only the ARMA part gets }
  for I := 0 to FR - 1 do
    { many elements are 0 in a seasonal model }
    if FImpulse[I] <> 0.0 then
      for J := 0 to FR - 1 do
        FNewP[I][J] := FNewP[I][J] + FImpulse[I] * FImpulse[J];
end;

procedure TFilter.FindGain;
var
  I, K: Integer;
  S: Double;
begin
  { without differences the value is the first element of the state }
  if FSize = FR then
  begin
    for I := 0 to FR - 1 do
      FM[I] := FNewP[I][0];
    FGain := FM[0];
    Exit;
  end;
  for I := 0 to High(FM) do
  begin
    { otherwise it is the first element plus the past values times FDelta }
    S := FNewP[I][0];
    for K := 0 to High(FDeltaUsed) do
      S := S + FNewP[I][FR + FDeltaUsed[K]] * FDelta[FDeltaUsed[K]];
    FM[I] := S;
  end;
  FGain := FM[0];
  { the variance of the value: the same sum once more over the covariances }
  for K := 0 to High(FDeltaUsed) do
    FGain := FGain + FDelta[FDeltaUsed[K]] * FM[FR + FDeltaUsed[K]];
end;

{ The value that FNewState predicts }
function TFilter.Observed: Double;
var
  K: Integer;
begin
  Result := FNewState[0];
  for K := 0 to High(FDeltaUsed) do
    Result := Result + FDelta[FDeltaUsed[K]] * FNewState[FR +
      FDeltaUsed[K]];
end;

procedure TFilter.Reduce;
var
  I: Integer;
begin
  { from now on only the ARMA part has a covariance }
  FSize := FR;
  for I := 0 to FR + FD - 1 do
    if I < FR then
      { the ARMA part with the past values }
      FillChar(FP[I][FR], FD * SizeOf(Double), 0)
    else
    begin
      { the past values with everything }
      FillChar(FP[I][0], Length(FP[I]) * SizeOf(Double), 0);
      FM[I] := 0.0;
    end;
end;

function TFilter.Run(const Y: TDoubleArray; Fast: Boolean): TDoubleArray;
var
  Start: TStatsMatrix;
  I, J, L: Integer;
  E, C: Double;
begin
  Result := Zeros(Length(Y));
  { before the first value the ARMA part has its long-run covariance }
  if not StationaryCovariance(FPhi, FImpulse, Start) then
    Exit(nil);
  for I := 0 to FR - 1 do
    for J := 0 to FR - 1 do
      FNewP[I][J] := Start[I][J];
  { nothing is known of the values before the start }
  for I := FR to FR + FD - 1 do
    FNewP[I][I] := cDiffuse;
  for L := 0 to High(Y) do
  begin
    { after FD values all that the differences subtract is known }
    if Fast and (FD > 0) and (L = FD) then
      Reduce;
    PredictState;
    { FNewP is already set for the first value }
    if L > 0 then
      PredictCovariance;
    FindGain;
    { the error of the forecast of this value }
    E := Y[L] - Observed;
    { divided by its standard deviation, so that all have the same scale }
    Result[L] := E / System.Sqrt(FGain);
    if not IsUsual(Result[L]) then
      Exit(nil);
    for I := 0 to High(FState) do
    begin
      { the Kalman gain: how far each element follows the error }
      C := FM[I] / FGain;
      FState[I] := FNewState[I] + C * E;
      if I < FSize then
        for J := 0 to FSize - 1 do
          { what is known of the value reduces the covariance }
          FP[I][J] := FNewP[I][J] - C * FM[J];
    end;
  end;
end;

procedure TFilter.Forecast(Mean, Variance: PDouble; Horizon: Integer);
var
  H: Integer;
  SwapState: TDoubleArray;
  SwapP: TStatsMatrix;
begin
  { without new values the prediction of each step is the state of the next,
    and the variance only grows }
  for H := 0 to Horizon - 1 do
  begin
    PredictState;
    PredictCovariance;
    FindGain;
    Mean[H] := Observed;
    Variance[H] := FGain;
    { swap the arrays instead of copying them }
    SwapState := FState;
    FState := FNewState;
    FNewState := SwapState;
    SwapP := FP;
    FP := FNewP;
    FNewP := SwapP;
  end;
end;

{ The sums of the likelihood of a series without differences. The filter
  knows the first element of the state after each value, which leaves
  P[i][j] := R[i] R[j] + P[i+1][j+1] - P[i+1][0] P[j+1][0] / P[0][0].
  Once the first row of P has kept its values for as many steps as it is
  long, all of P stays. }
function Likelihood(const W, Phi, Impulse: TDoubleArray; out Squares,
  SumLog: Double; out Count: Integer): Boolean;
var
  P, V: TStatsMatrix;
  State, Row: TDoubleArray;
  PhiUsed: TIntArray;
  Target, From: PDouble;
  I, J, L, R, Same: Integer;
  E, F, C, Limit: Double;
begin
  Squares := 0.0;
  { the sum of the logarithms of the variances }
  SumLog := 0.0;
  Count := 0;
  if not StationaryCovariance(Phi, Impulse, P) then
    Exit(False);
  R := Length(Impulse);
  PhiUsed := Used(Phi);
  { one element more, always 0, for the last one to take over }
  State := Zeros(R + 1);
  { the covariance of the value with the state }
  Row := Copy(P[0]);
  V := nil;
  SetLength(V, R, R);
  for I := 0 to R - 1 do
    { V: what a new error adds to the covariance }
    for J := 0 to R - 1 do
      V[I][J] := Impulse[I] * Impulse[J];
  { for how many steps the row has not changed }
  Same := 0;
  for L := 0 to High(W) do
  begin
    F := Row[0];
    { the variance of the forecast must be above 0 }
    if Math.IsNan(F) or (F <= 0.0) then
      Exit(False);
    E := W[L] - State[0];
    { a variance this large says that the value was not predictable; it is no
      part of the likelihood }
    if F < cLargeGain then
    begin
      Inc(Count);
      Squares := Squares + E * E / F;
      SumLog := SumLog + System.Ln(F);
    end;
    C := E / F;
    for I := 0 to R - 2 do
      { correct each element by the error and move it up }
      State[I] := State[I + 1] + C * Row[I + 1];
    State[R - 1] := 0.0;
    for I := 0 to High(PhiUsed) do
      { the value itself is known, so it is used and not its prediction }
      State[PhiUsed[I]] := State[PhiUsed[I]] + Phi[PhiUsed[I]] * W[L];
    { the covariance has settled; only the state goes on }
    if Same >= R then
      Continue;
    { only the part right of the diagonal is kept }
    for I := 0 to R - 2 do
    begin
      { the part of the covariance that the value explains }
      C := Row[I + 1] / F;
      Target := @P[I][0];
      From := @P[I + 1][0];
      for J := I to R - 2 do
        Target[J] := V[I][J] + From[J + 1] - C * Row[J + 1];
      { the element after the last is 0 }
      Target[R - 1] := V[I][R - 1];
    end;
    P[R - 1][R - 1] := V[R - 1][R - 1];
    { up to rounding the same as before }
    Limit := 1e-15 * F;
    Inc(Same);
    for J := 0 to R - 1 do
    begin
      { written with "not" so that NaN counts as a change }
      if not (System.Abs(P[0][J] - Row[J]) <= Limit) then
        Same := 0;
      Row[J] := P[0][J];
    end;
  end;
  { False when the sums overflowed, or when no value counted }
  Result := (Count > 0) and IsUsual(Squares) and IsUsual(SumLog);
end;

{ ---- The same likelihood, faster ---- }

{ The autocovariances of an autoregressive model with errors of variance 1,
  for the lags 0 to Last. The partial autocorrelations give them in
  Length(Phi)^2 steps; False when the model is not stationary. }
function AutoCovariances(const Phi: TDoubleArray; const PhiUsed: TIntArray;
  Last: Integer; out Gamma: TDoubleArray): Boolean;
var
  Partials, Coefs, Old: TDoubleArray;
  I, J: Integer;
  C, S, Variance: Double;
begin
  Gamma := nil;
  Partials := Copy(Phi);
  { the variance of the series is the product of 1 / (1 - partial^2) }
  if not PartialsOf(Partials, 0, Length(Partials)) then
    Exit(False);
  Variance := 1.0;
  for J := 0 to High(Partials) do
    { the two factors apart keep more digits than 1 - partial^2 near 1 }
    Variance := Variance / ((1.0 - Partials[J]) * (1.0 + Partials[J]));
  Gamma := Zeros(Last + 1);
  Gamma[0] := Variance;
  { Coefs has the best predictor from the last J - 1 values, and Variance
    that of its error }
  Coefs := Zeros(Length(Phi));
  Old := Zeros(Length(Phi));
  for J := 1 to Math.Min(Last, Length(Phi)) do
  begin
    C := Partials[J - 1];
    { the part of this autocovariance that the newest lag adds }
    S := C * Variance;
    for I := 0 to J - 2 do
      S := S + Coefs[I] * Gamma[J - 1 - I];
    Gamma[J] := S;
    { a partial autocorrelation of 0 changes neither the predictor nor its
      error }
    if C <> 0.0 then
    begin
      Move(Coefs[0], Old[0], (J - 1) * SizeOf(Double));
      { Durbin and Levinson again: the predictor with one lag more }
      for I := 0 to J - 2 do
        Coefs[I] := Old[I] - C * Old[J - 2 - I];
      Coefs[J - 1] := C;
      Variance := Variance * (1.0 - C) * (1.0 + C);
    end;
  end;
  { beyond the last coefficient each follows from those before by the equation
    of the model itself }
  for J := Length(Phi) + 1 to Last do
    for I := 0 to High(PhiUsed) do
      Gamma[J] := Gamma[J] + Phi[PhiUsed[I]] * Gamma[J - PhiUsed[I] - 1];
  Result := IsUsual(Variance) and IsUsual(Gamma[0]);
end;

{ The first row of StationaryCovariance }
function StationaryRow(const Phi, Impulse: TDoubleArray;
  const PhiUsed: TIntArray; out Row: TDoubleArray): Boolean;
var
  Pure, Gamma, Psi: TDoubleArray;
  ImpulseUsed: TIntArray;
  R, I, J, K, L: Integer;
begin
  Row := nil;
  R := Length(Impulse);
  { the series with the errors alone, without a moving average }
  if not AutoCovariances(Phi, PhiUsed, Length(Phi) + R, Pure) then
    Exit(False);
  ImpulseUsed := Used(Impulse);
  { the moving average of the autoregressive series }
  Gamma := Zeros(Length(Phi) + 1);
  { the errors that the moving average mixes: each pair of lags adds the
    autocovariance at their distance }
  for I := 0 to High(ImpulseUsed) do
    for J := 0 to High(ImpulseUsed) do
    begin
      L := ImpulseUsed[I] - ImpulseUsed[J];
      for K := 0 to High(Gamma) do
        Gamma[K] := Gamma[K] + Impulse[ImpulseUsed[I]] *
          Impulse[ImpulseUsed[J]] * Pure[System.Abs(K + L)];
    end;
  { what an error of 1 adds to the series I steps later }
  Psi := Copy(Impulse);
  for I := 1 to R - 1 do
    for K := 0 to High(PhiUsed) do
      if PhiUsed[K] < I then
        Psi[I] := Psi[I] + Phi[PhiUsed[K]] * Psi[I - PhiUsed[K] - 1];
  Row := Zeros(R);
  { the covariance of the value with the errors in each element }
  for K := 0 to High(ImpulseUsed) do
    for I := 0 to ImpulseUsed[K] do
      Row[I] := Row[I] + Impulse[ImpulseUsed[K]] * Psi[ImpulseUsed[K] - I];
  { and with the earlier values in each element }
  for K := 0 to High(PhiUsed) do
    for I := 0 to PhiUsed[K] do
      Row[I] := Row[I] + Phi[PhiUsed[K]] * Gamma[PhiUsed[K] - I + 1];
  Result := IsUsual(Row[0]) and (Row[0] > 0.0);
end;

{ X := T X, the move of the state to the next value }
procedure Advance(var X: TDoubleArray; const Phi: TDoubleArray;
  const PhiUsed: TIntArray);
var
  First: Double;
  I: Integer;
begin
  { element 0 is overwritten by the move but still needed }
  First := X[0];
  if Length(X) > 1 then
    Move(X[1], X[0], High(X) * SizeOf(Double));
  X[High(X)] := 0.0;
  for I := 0 to High(PhiUsed) do
    X[PhiUsed[I]] := X[PhiUsed[I]] + Phi[PhiUsed[I]] * First;
end;

{ Likelihood by the recursions of Morf, Sidhu and Kailath, named after
  Chandrasekhar. When the filter starts from the stationary covariance, P
  changes from step to step by Scale * Change * Change', so that vectors
  take the place of the matrix. Gain is T P Z'. False also when rounding
  spoils the result. }
function FastLikelihood(const W, Phi, Impulse: TDoubleArray; out Squares,
  SumLog: Double; out Count: Integer): Boolean;
var
  State, Gain, Change: TDoubleArray;
  PhiUsed: TIntArray;
  I, L: Integer;
  E, F, C, First, Scale: Double;
begin
  Squares := 0.0;
  SumLog := 0.0;
  Count := 0;
  PhiUsed := Used(Phi);
  { the first row of the covariance is the covariance of the value with the
    state }
  if not StationaryRow(Phi, Impulse, PhiUsed, Gain) then
    Exit(False);
  { its first element is the variance of the first forecast }
  F := Gain[0];
  { a gain is for the next state, so it moves with it }
  Advance(Gain, Phi, PhiUsed);
  Change := Copy(Gain);
  { after the first value the covariance falls by Gain Gain' / F }
  Scale := -1.0 / F;
  State := Zeros(Length(Impulse));
  for L := 0 to High(W) do
  begin
    if Math.IsNan(F) or (F <= 0.0) then
      Exit(False);
    E := W[L] - State[0];
    { the same three sums as in Likelihood }
    if F < cLargeGain then
    begin
      Inc(Count);
      Squares := Squares + E * E / F;
      SumLog := SumLog + System.Ln(F);
    end;
    { predict, then correct by the error }
    Advance(State, Phi, PhiUsed);
    C := E / F;
    for I := 0 to High(State) do
      State[I] := State[I] + C * Gain[I];
    { the next variance and gain }
    First := Change[0];
    C := Scale * First;
    { no change in the value itself: the variance and the gain stay }
    if C = 0.0 then
    begin
      Advance(Change, Phi, PhiUsed);
      Continue;
    end;
    { all of these use the F before this step, so the order matters }
    Scale := Scale + C * C / F;
    { the variance falls towards that of the errors }
    F := F + C * First;
    Advance(Change, Phi, PhiUsed);
    for I := 0 to High(Gain) do
      Gain[I] := Gain[I] + C * Change[I];
    { with the new F and the new gain }
    C := First / F;
    for I := 0 to High(Gain) do
      Change[I] := Change[I] - C * Gain[I];
  end;
  Result := (Count > 0) and IsUsual(Squares) and IsUsual(SumLog);
end;

{ ---- Fitting ---- }

type
  TArimaSearch = class
  private
    FY: TDoubleArray;
    FOrder: TArimaOrder;
    FDelta: TDoubleArray;
    FRegressors: TStatsMatrix;
    { FY and FRegressors after the differences }
    FW: TDoubleArray;
    FZ: TStatsMatrix;
    FArma: Integer;              { number of ARMA coefficients }
    FFast: Boolean;
    { of the last call of CssObjective }
    FCssVariance: Double;
    { The polynomials multiplied out }
    procedure Expand(const Coefs: TDoubleArray; out Phi, Theta:
      TDoubleArray);
    procedure Stationary(var Coefs: TDoubleArray);
    { The series without the part of the regressors }
    function Rest(const Y, Coefs: TDoubleArray; const X: TStatsMatrix):
      TDoubleArray;
    function CssObjective(const Coefs: TDoubleArray): Double;
    function MlObjective(const Raw: TDoubleArray): Double;
    { The likelihood is the largest here; Usual unless the first step was
      not stationary }
    function Maximize(const Start: TDoubleArray; Usual: Boolean): TMinimum;
    function StartValues: TDoubleArray;
    { The coefficients with the logarithm of their likelihood }
    procedure SetResult(const Coefs: TDoubleArray; Value: Double;
      var Model: TArimaModel);
  public
    constructor Create(const Y: TDoubleArray; const Order: TArimaOrder;
      const Regressors: TStatsMatrix; Fast: Boolean = False);
    { 'CSS-ML', but for what Finish adds. Strict raises when the first step
      is not stationary. }
    procedure Fit(Strict: Boolean; var Model: TArimaModel);
    { The filter with the final coefficients: the residuals, their variance
      and the state after the last value }
    procedure Finish(Estimated: Integer; var Model: TArimaModel);
    { 'CSS', for the comparison of models only }
    procedure FitCss(var Model: TArimaModel);
    procedure UseFixed(const Coefs: TDoubleArray; var Model: TArimaModel);
  end;

constructor TArimaSearch.Create(const Y: TDoubleArray;
  const Order: TArimaOrder; const Regressors: TStatsMatrix; Fast: Boolean);
var
  J: Integer;
begin
  inherited Create;
  FFast := Fast;
  { the arrays are shared, not copied: nothing here writes to them }
  FY := Y;
  FOrder := Order;
  FRegressors := Regressors;
  FArma := Order.P + Order.Q + Order.SP + Order.SQ;
  FDelta := DeltaOf(Order);
  { at least one value must be left after the differences }
  if Length(Y) <= Length(FDelta) then
    raise EForecastError.Create('the series is too short for these ' +
      'differences');
  FW := AllDifferences(Y, Order);
  SetLength(FZ, Length(Regressors));
  { a regressor goes through the same differences as the series, so that its
    coefficient keeps its meaning }
  for J := 0 to High(FZ) do
    FZ[J] := AllDifferences(Regressors[J], Order);
end;

procedure TArimaSearch.Expand(const Coefs: TDoubleArray;
  out Phi, Theta: TDoubleArray);
var
  I, J, S, First: Integer;
begin
  S := FOrder.Period;
  { (1 - Phi)(1 - seasonal Phi) has terms up to the sum of both lags }
  Phi := Zeros(FOrder.P + S * FOrder.SP);
  Theta := Zeros(FOrder.Q + S * FOrder.SQ);
  { lag I + 1 is at index I }
  for I := 0 to FOrder.P - 1 do
    Phi[I] := Coefs[I];
  for I := 0 to FOrder.Q - 1 do
    Theta[I] := Coefs[FOrder.P + I];
  First := FOrder.P + FOrder.Q;
  for J := 0 to FOrder.SP - 1 do
  begin
    { the seasonal lag alone }
    Phi[(J + 1) * S - 1] := Phi[(J + 1) * S - 1] + Coefs[First + J];
    for I := 0 to FOrder.P - 1 do
      { the products of both; for Phi their sign turns, as both factors
        subtract }
      Phi[(J + 1) * S + I] := Phi[(J + 1) * S + I] -
        Coefs[I] * Coefs[First + J];
  end;
  Inc(First, FOrder.SP);
  for J := 0 to FOrder.SQ - 1 do
  { the moving average adds in both factors, so the products add as well }
  begin
    Theta[(J + 1) * S - 1] := Theta[(J + 1) * S - 1] + Coefs[First + J];
    for I := 0 to FOrder.Q - 1 do
      Theta[(J + 1) * S + I] := Theta[(J + 1) * S + I] +
        Coefs[FOrder.P + I] * Coefs[First + J];
  end;
end;

procedure TArimaSearch.Stationary(var Coefs: TDoubleArray);
begin
  { the coefficients lie in the order ar, ma, sar, sma; only ar and sar need
    this }
  MakeStationary(Coefs, 0, FOrder.P);
  MakeStationary(Coefs, FOrder.P + FOrder.Q, FOrder.SP);
end;

function TArimaSearch.Rest(const Y, Coefs: TDoubleArray;
  const X: TStatsMatrix): TDoubleArray;
var
  I, J: Integer;
begin
  Result := Copy(Y);
  for J := 0 to High(X) do
    for I := 0 to High(Result) do
      { the coefficients of the regressors follow those of the ARMA part }
      Result[I] := Result[I] - Coefs[FArma + J] * X[J][I];
end;

{ Half the logarithm of the mean squared error, given the first values }
function TArimaSearch.CssObjective(const Coefs: TDoubleArray): Double;
var
  W, Phi, Theta, Resid: TDoubleArray;
  PhiUsed, ThetaUsed: TIntArray;
  L, K, Skip, N: Integer;
  E, Sum: Double;
begin
  Expand(Coefs, Phi, Theta);
  PhiUsed := Used(Phi);
  ThetaUsed := Used(Theta);
  W := Rest(FW, Coefs, FZ);
  { the first values have no complete past and only serve as the past of
    others }
  Skip := FOrder.P + FOrder.Period * FOrder.SP;
  Resid := Zeros(Length(W));
  Sum := 0.0;
  N := 0;
  for L := Skip to High(W) do
  begin
    { the error is the value less what its past predicts }
    E := W[L];
    for K := 0 to High(PhiUsed) do
      E := E - Phi[PhiUsed[K]] * W[L - PhiUsed[K] - 1];
    for K := 0 to High(ThetaUsed) do
    begin
      { the errors before the first one count as 0. The lags rise, so the rest
        is out of reach too. }
      if ThetaUsed[K] >= L - Skip then
        Break;
      E := E - Theta[ThetaUsed[K]] * Resid[L - ThetaUsed[K] - 1];
    end;
    Resid[L] := E;
    Sum := Sum + E * E;
    Inc(N);
  end;
  if N = 0 then
    raise EForecastError.Create('the series is too short for this model');
  FCssVariance := Sum / N;
  if not IsUsual(Sum) then
    { the search needs a number it can compare, so a model that overflows gets
      a very large one }
    Result := Math.MaxDouble
  else if Sum = 0.0 then
    { a perfect fit }
    Result := -MathX.Inf
  else
    Result := 0.5 * System.Ln(FCssVariance);
end;

{ -log(likelihood) / N without its constant }
function TArimaSearch.MlObjective(const Raw: TDoubleArray): Double;
var
  Coefs, Phi, Theta, W, Impulse: TDoubleArray;
  Squares, SumLog: Double;
  Count: Integer;
begin
  { the search moves freely; the model gets the stationary coefficients }
  Coefs := Copy(Raw);
  Stationary(Coefs);
  Expand(Coefs, Phi, Theta);
  W := Rest(FW, Coefs, FZ);
  Impulse := ImpulseOf(Phi, Theta);
  { the slow filter takes over when the fast one gives up }
  if not (FFast and FastLikelihood(W, Phi, Impulse, Squares, SumLog,
    Count)) then
    if not Likelihood(W, Phi, Impulse, Squares, SumLog, Count) then
      Exit(MathX.Inf);
  if Squares = 0.0 then
    Exit(-MathX.Inf);
  { the best variance for these coefficients is Squares / Count, which leaves
    this }
  Result := 0.5 * (System.Ln(Squares / Count) + SumLog / Count);
end;

{ Zeros, and the regression of the differenced series }
function TArimaSearch.StartValues: TDoubleArray;
var
  Coefs: TDoubleArray;
  J, Rank: Integer;
begin
  { 0 for the ARMA part; also a good start when there is no regressor }
  Result := Zeros(FArma + Length(FZ));
  if Length(FZ) = 0 then
    Exit;
  if Length(FW) < Length(FZ) then
    raise EForecastError.Create('the series is too short for its ' +
      'regressors');
  { least squares ignores that the errors are correlated, which is near enough
    for a start }
  Coefs := StatsModels.LeastSquares(FW, FZ, Rank);
  if Rank < Length(FZ) then
    raise EForecastError.Create('the regressors depend on each other');
  for J := 0 to High(FZ) do
    Result[FArma + J] := Coefs[J];
end;

procedure TArimaSearch.SetResult(const Coefs: TDoubleArray; Value: Double;
  var Model: TArimaModel);
begin
  Model.Coefs := Coefs;
  Expand(Coefs, Model.Phi, Model.Theta);
  Model.Delta := FDelta;
  Model.Count := Length(FY);
  Model.NObs := Length(FW);
  { Value is half the logarithm of the variance and so on, per value; this
    adds the constant of the normal distribution }
  Model.LogLik := -0.5 * Model.NObs * (2.0 * Value + 1.0 +
    System.Ln(2.0 * System.Pi));
end;

procedure TArimaSearch.Finish(Estimated: Integer; var Model: TArimaModel);
var
  Filter: TFilter;
  Sum: Double;
  I: Integer;
begin
  Filter := TFilter.Create(Model.Phi, Model.Theta, FDelta);
  try
    { the filter runs over the series itself, not its differences, and so
      gives a residual for each value }
    Model.Resid := Filter.Run(Rest(FY, Model.Coefs, FRegressors), FFast);
    if Model.Resid = nil then
      raise EForecastError.Create('the model does not fit the series');
    { the filter keeps the state after the last value, from which
      ArimaForecast starts }
    Model.State := Filter.FState;
    Model.Covariance := Filter.FP;
  finally
    Filter.Free;
  end;
  Model.Fitted := Copy(FY);
  Sum := 0.0;
  for I := 0 to High(FY) do
  begin
    { the standardized residual is taken as the error, as in Python }
    Model.Fitted[I] := FY[I] - Model.Resid[I];
    Sum := Sum + Sqr(Model.Resid[I]);
  end;
  { the variance with a correction for the coefficients }
  if Model.NObs > Estimated then
    Model.Sigma2 := Sum / (Model.NObs - Estimated)
  else
    Model.Sigma2 := MathX.Inf;
end;

{ The criteria from -2 log(likelihood), with K parameters }
procedure SetCriteria(var Model: TArimaModel; Deviance: Double; K: Integer);
begin
  { smaller is better: each parameter must gain more likelihood than it costs
    }
  Model.Aic := Deviance + 2.0 * K;
  Model.Bic := Deviance + K * System.Ln(Model.NObs);
  { the correction of the AIC for short series }
  if Model.NObs - K - 1 > 0 then
    Model.Aicc := Model.Aic + 2.0 * K * (K + 1) / (Model.NObs - K - 1)
  else
    Model.Aicc := MathX.Inf;
end;

function TArimaSearch.Maximize(const Start: TDoubleArray; Usual: Boolean):
  TMinimum;
var
  Other: TMinimum;
begin
  { no coefficients: there is nothing to search for }
  if Length(Start) = 0 then
  begin
    Result := Default(TMinimum);
    Result.Value := MlObjective(nil);
    Exit;
  end;
  Result := ForecastOptim.Bfgs(@MlObjective, Start, cTolerance,
    cMaxIterations, FFast);
  { one start is enough after a normal first step }
  if Usual then
    Exit;
  { the start was moved to a stationary model nearby, which may be a bad
    place, so try zeros too }
  Other := ForecastOptim.Bfgs(@MlObjective, StartValues, cTolerance,
    cMaxIterations, FFast);
  if Other.Value < Result.Value then
    Result := Other;
end;

procedure TArimaSearch.Fit(Strict: Boolean; var Model: TArimaModel);
const
  { a larger difference between the two likelihoods means that rounding has
    spoilt the fast one }
  cAgree = 1e-8;
var
  Start: TDoubleArray;
  Best: TMinimum;
  Usual: Boolean;
  Slow: Double;
begin
  Start := StartValues;
  Usual := True;
  if Length(Start) > 0 then
  begin
    { the first step: the quick sum of squares brings the start close }
    Best := ForecastOptim.Bfgs(@CssObjective, Start, cTolerance,
      cMaxIterations);
    { status 1 means out of iterations; then the plain start is kept }
    if Best.Status <> 1 then
      Start := Best.X;
    { from coefficients to the free numbers that the second step moves }
    Usual := FreeForm(Start, 0, FOrder.P);
    if not FreeForm(Start, FOrder.P + FOrder.Q, FOrder.SP) then
      Usual := False;
    if Strict and not Usual then
      raise EForecastError.Create('the model is not stationary');
  end;
  { the second step: the exact likelihood }
  Best := Maximize(Start, Usual);
  if FFast then
  begin
    { check the value of the fast likelihood with the slow one }
    FFast := False;
    Slow := MlObjective(Best.X);
    if IsUsual(Slow) and (System.Abs(Slow - Best.Value) <= cAgree) then
      Best.Value := Slow
    { the slow one exists but differs: go on from here with it }
    else if IsUsual(Slow) then
      Best := Maximize(Best.X, True)
    { the slow one does not exist here: search from the start with it }
    else
      Best := Maximize(Start, Usual);
    FFast := True;
  end;
  if Math.IsNan(Best.Value) or (Best.Value = MathX.Inf) then
    raise EForecastError.Create('the likelihood of the model does not ' +
      'exist');
  { back from the free numbers to the coefficients }
  Stationary(Best.X);
  SetResult(Best.X, Best.Value, Model);
  { one parameter more for the variance }
  SetCriteria(Model, -2.0 * Model.LogLik, Length(Best.X) + 1);
end;

procedure TArimaSearch.FitCss(var Model: TArimaModel);
var
  Best: TMinimum;
begin
  Best.X := StartValues;
  if Length(Best.X) > 0 then
    Best := ForecastOptim.Bfgs(@CssObjective, Best.X, cTolerance,
      cMaxIterations);
  { once more at the best point, as FCssVariance is that of the last call }
  CssObjective(Best.X);
  Model.Coefs := Best.X;
  Expand(Best.X, Model.Phi, Model.Theta);
  Model.NObs := Length(FW);
  Model.Sigma2 := FCssVariance;
  if (FCssVariance <= 0.0) or not IsUsual(FCssVariance) then
    raise EForecastError.Create('the model does not fit the series');
  { not a true likelihood, but enough to compare models with each other }
  SetCriteria(Model, Model.NObs * System.Ln(FCssVariance),
    Length(Best.X) + 1);
end;

procedure TArimaSearch.UseFixed(const Coefs: TDoubleArray;
  var Model: TArimaModel);
begin
  { only the coefficients are given; there is no search and no likelihood }
  SetResult(Coefs, 0.0, Model);
  Finish(0, Model);
  { so what follows from the likelihood is not known }
  Model.LogLik := MathX.NaN;
  Model.Aic := MathX.NaN;
  Model.Aicc := MathX.NaN;
  Model.Bic := MathX.NaN;
end;

{ ---- Models ---- }

function ArimaOrder(P, D, Q, SP, SD, SQ, Period: Integer): TArimaOrder;
begin
  Result.P := P;
  Result.D := D;
  Result.Q := Q;
  Result.SP := SP;
  Result.SD := SD;
  Result.SQ := SQ;
  Result.Period := Period;
end;

{ The regressors with the mean or the drift in front; sets the names }
function AllRegressors(var Model: TArimaModel; N: Integer;
  const X: TStatsMatrix): TStatsMatrix;
var
  I: Integer;

  procedure AddName(const Name: string);
  begin
    SetLength(Model.Names, Length(Model.Names) + 1);
    Model.Names[High(Model.Names)] := Name;
  end;

  procedure AddColumn(const Name: string; First, Step: Double);
  var
    Column: TDoubleArray;
    K: Integer;
  begin
    Column := Zeros(N);
    for K := 0 to N - 1 do
      Column[K] := First + K * Step;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := Column;
    AddName(Name);
  end;

begin
  Result := nil;
  Model.Names := nil;
  { the names in the order of the coefficients }
  for I := 1 to Model.Order.P do
    AddName('ar' + IntToStr(I));
  for I := 1 to Model.Order.Q do
    AddName('ma' + IntToStr(I));
  for I := 1 to Model.Order.SP do
    AddName('sar' + IntToStr(I));
  for I := 1 to Model.Order.SQ do
    AddName('sma' + IntToStr(I));
  { a mean is a regressor of ones }
  if Model.HasMean then
    AddColumn('intercept', 1.0, 0.0);
  { the drift is the regressor 1, 2, 3 ... }
  if Model.HasDrift then
    AddColumn('drift', 1.0, 1.0);
  for I := 0 to High(X) do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := X[I];
    AddName('ex_' + IntToStr(I + 1));
  end;
end;

procedure CheckOrder(const Order: TArimaOrder);
begin
  if (Order.P < 0) or (Order.D < 0) or (Order.Q < 0) or (Order.SP < 0) or
    (Order.SD < 0) or (Order.SQ < 0) then
    raise EForecastError.Create('an order cannot be negative');
  if Order.Period < 1 then
    raise EForecastError.Create('the period must be at least 1');
  { with a period of 1 the seasonal lags are the plain ones }
  if (Order.Period = 1) and (Order.SP + Order.SD + Order.SQ > 0) then
    raise EForecastError.Create('seasonal terms need a period above 1');
end;

procedure CheckRegressors(const X: TStatsMatrix; N: Integer);
var
  J: Integer;
begin
  for J := 0 to High(X) do
  begin
    { a matrix here is a list of columns, one for each regressor }
    if Length(X[J]) <> N then
      raise EForecastError.CreateFmt('regressor %d has %d values, not %d',
        [J, Length(X[J]), N]);
    Forecast.CheckSeries(X[J], N, 'a regressor');
  end;
end;

type
  TFitMode = (fmFull, fmStrict, fmCss);

{ The model without what FinishModel adds }
function FitModel(const Y: TDoubleArray; const Order: TArimaOrder;
  Constant: Boolean; const X: TStatsMatrix; Mode: TFitMode; Fast: Boolean):
  TArimaModel;
var
  Search: TArimaSearch;
begin
  Result := Default(TArimaModel);
  Result.Order := Order;
  { a constant is the mean of a series without differences and the slope of
    one with a single difference; with two it would be a curve and is left out
    }
  Result.HasMean := Constant and (Order.D + Order.SD = 0);
  Result.HasDrift := Constant and (Order.D + Order.SD = 1);
  Search := TArimaSearch.Create(Y, Order,
    AllRegressors(Result, Length(Y), X), Fast);
  try
    if Mode = fmCss then
      Search.FitCss(Result)
    else
      Search.Fit(Mode = fmStrict, Result);
  finally
    Search.Free;
  end;
end;

procedure FinishModel(const Y: TDoubleArray; const X: TStatsMatrix;
  Fast: Boolean; var Model: TArimaModel);
var
  Search: TArimaSearch;
begin
  Search := TArimaSearch.Create(Y, Model.Order,
    AllRegressors(Model, Length(Y), X), Fast);
  try
    { the regressors are the same as in FitModel, so the names are set to the
      same }
    Search.Finish(Length(Model.Coefs), Model);
  finally
    Search.Free;
  end;
end;

{ (0,D,0)(0,SD,0) with a given mean or drift, and regressors without
  effect }
function FixedModel(const Y: TDoubleArray; const Order: TArimaOrder;
  Constant: Boolean; Value: Double; const X: TStatsMatrix = nil):
  TArimaModel;
var
  Search: TArimaSearch;
  Coefs: TDoubleArray = nil;
begin
  Result := Default(TArimaModel);
  Result.Order := Order;
  Result.HasMean := Constant and (Order.D + Order.SD = 0);
  Result.HasDrift := Constant and (Order.D + Order.SD = 1);
  { the coefficients of the regressors stay 0 }
  SetLength(Coefs, Ord(Constant) + Length(X));
  if Constant then
    Coefs[0] := Value;
  Search := TArimaSearch.Create(Y, Order,
    AllRegressors(Result, Length(Y), X));
  try
    Search.UseFixed(Coefs, Result);
  finally
    Search.Free;
  end;
end;

function FitOrder(const Y: TDoubleArray; const Order: TArimaOrder;
  IncludeMean, IncludeDrift: Boolean; const X: TStatsMatrix;
  Fast: Boolean): TArimaModel;
var
  Mask: TFPUExceptionMask;
  Constant: Boolean;
begin
  CheckOrder(Order);
  Forecast.CheckSeries(Y, 2, 'ArimaFit');
  CheckRegressors(X, Length(Y));
  { the caller has two switches, of which the differences choose one }
  Constant := IncludeDrift;
  if Order.D + Order.SD = 0 then
    Constant := IncludeMean;
  { a constant series has a variance of 0 and no likelihood; its mean says it
    all }
  if Forecast.IsConstantSeries(Y) then
    Exit(FixedModel(Y, ArimaOrder(0, 0, 0), True, Y[0], X));
  Mask := Math.SetExceptionMask(cAllExceptions);
  try
    Result := FitModel(Y, Order, Constant, X, fmFull, Fast);
    FinishModel(Y, X, Fast, Result);
  finally
    { clear what the search left behind before the exceptions are on again }
    Math.ClearExceptions(False);
    Math.SetExceptionMask(Mask);
  end;
end;

function ArimaFit(const Y: TDoubleArray; const Order: TArimaOrder;
  IncludeMean, IncludeDrift: Boolean; const X: TStatsMatrix): TArimaModel;
  { entry point }
begin
  Result := FitOrder(Y, Order, IncludeMean, IncludeDrift, X, False);
end;

function ArimaFitFast(const Y: TDoubleArray; const Order: TArimaOrder;
  IncludeMean, IncludeDrift: Boolean; const X: TStatsMatrix): TArimaModel;
  { entry point }
begin
  Result := FitOrder(Y, Order, IncludeMean, IncludeDrift, X, True);
end;

function ArimaName(const Model: TArimaModel): string;
begin
  with Model.Order do
  begin
    Result := Format('ARIMA(%d,%d,%d)', [P, D, Q]);
    if (Period > 1) and (SP + SD + SQ > 0) then
      Result := Result + Format('(%d,%d,%d)[%d]', [SP, SD, SQ, Period]);
  end;
  if Length(Model.Names) > 0 then
    { the regressors come last, so the last name tells }
    if Copy(Model.Names[High(Model.Names)], 1, 3) = 'ex_' then
      Exit('Regression with ' + Result + ' errors');
  if Model.HasMean then
    Result := Result + ' with non-zero mean'
  else if Model.HasDrift then
    Result := Result + ' with drift'
  else if Model.Order.D + Model.Order.SD = 0 then
    Result := Result + ' with zero mean';
end;

{ ---- Forecasts ---- }

function ArimaForecast(const Model: TArimaModel; Horizon: Integer;
  Level: Double; const X: TStatsMatrix): TForecast;
  { entry point }
var
  Mean, StdErr: TDoubleArray;
  Filter: TFilter;
  I, J, K: Integer;
begin
  Forecast.CheckHorizon(Horizon);
  { K: the coefficients without those of the regressors }
  K := Length(Model.Coefs) - Length(X);
  { the count must match, or a coefficient would go to the wrong column }
  if (K < 0) or (K <> Model.Order.P + Model.Order.Q + Model.Order.SP +
    Model.Order.SQ + Ord(Model.HasMean) + Ord(Model.HasDrift)) then
    raise EForecastError.Create('the forecast needs the same regressors ' +
      'as the model');
  CheckRegressors(X, Horizon);
  Mean := Zeros(Horizon);
  StdErr := Zeros(Horizon);
  Filter := TFilter.Create(Model.Phi, Model.Theta, Model.Delta);
  try
    { start where the series ended }
    for I := 0 to High(Model.State) do
    begin
      Filter.FState[I] := Model.State[I];
      for J := 0 to High(Model.State) do
        { copied, since the filter writes to it }
        Filter.FP[I][J] := Model.Covariance[I][J];
    end;
    Filter.Forecast(@Mean[0], @StdErr[0], Horizon);
  finally
    Filter.Free;
  end;
  { K is now the place of the mean or drift }
  if Model.HasMean or Model.HasDrift then
    Dec(K);
  for I := 0 to Horizon - 1 do
  begin
    { no estimate of the variance: every interval is infinite }
    if Math.IsInfinite(Model.Sigma2) then
      StdErr[I] := Model.Sigma2
    else
      { the filter works with errors of variance 1 }
      StdErr[I] := System.Sqrt(StdErr[I] * Model.Sigma2);
    if Model.HasMean then
      Mean[I] := Mean[I] + Model.Coefs[K]
    else if Model.HasDrift then
      { the drift goes on counting where the series stopped }
      Mean[I] := Mean[I] + Model.Coefs[K] * (Model.Count + I + 1);
    for J := 0 to High(X) do
      Mean[I] := Mean[I] + X[J][I] *
        Model.Coefs[Length(Model.Coefs) - Length(X) + J];
  end;
  Result := Forecast.MakeForecast(Mean, StdErr, Level);
end;

{ ---- Tests for differences ---- }

function DifferencesNeeded(const Y: TDoubleArray; MaxD: Integer): Integer;
  { entry point }
var
  X: TDoubleArray;

  function Wandering: Boolean;
  begin
    { the KPSS test takes the series as stationary; below 0.05 it rejects
      that. The number of lags is the one of the R package forecast. }
    Result := (Length(X) > 1) and (StatsTime.Kpss(X, atConstant,
      Math.Floor(3.0 * System.Sqrt(Length(X)) / 13.0)).PValue < 0.05);
  end;

begin
  Forecast.CheckSeries(Y, 1, 'DifferencesNeeded');
  X := Copy(Y);
  Result := 0;
  if Forecast.IsConstantSeries(X) then
    Exit;
  { difference until the test no longer rejects }
  while (Result < MaxD) and Wandering do
  begin
    Inc(Result);
    { statsforecast drops one value more than the difference costs }
    X := Copy(Difference(X, 1, 1), 1, Length(X));
    if Forecast.IsConstantSeries(X) then
      Exit;
  end;
end;

{ seas_heuristic: how much of the variance the season explains }
function SeasonalStrength(const X: TDoubleArray; Period: Integer): Double;
var
  Options: TStlOptions;
  D: TDecomposition;
  I: Integer;
  Both: TDoubleArray;

  function Variance(const V: TDoubleArray): Double;
  var
    K: Integer;
    Mean: Double;
  begin
    Mean := StatsModels.StatsMean(V);
    Result := 0.0;
    for K := 0 to High(V) do
      Result := Result + Sqr(V[K] - Mean);
  { a sum of squares; the count cancels in the quotient }
  end;

begin
  { 11 is the window of the season; degree 0 makes it a moving average }
  Options := StatsTime.StlOptions(Period, 11);
  Options.SeasonalDeg := 0;
  D := StatsTime.Stl(X, Options);
  { the season and the rest together, without the trend }
  Both := Copy(D.Resid);
  for I := 0 to High(Both) do
    Both[I] := Both[I] + D.Seasonal[0][I];
  Result := Variance(Both);
  if Result > 0.0 then
    { near 1 when the rest is small next to the season }
    Result := 1.0 - Variance(D.Resid) / Result;
end;

function SeasonalDifferencesNeeded(const Y: TDoubleArray; Period,
  MaxD: Integer): Integer;
  { entry point }
var
  X: TDoubleArray;
begin
  Forecast.CheckSeries(Y, 1, 'SeasonalDifferencesNeeded');
  if Period < 2 then
    raise EForecastError.Create('the period must be at least 2');
  Result := 0;
  X := Copy(Y);
  { two whole seasons are needed to see one }
  while (Result < MaxD) and (Length(X) >= 2 * Period) and
    not Forecast.IsConstantSeries(X) and
    { 0.64 is the limit of the R package forecast }
    (SeasonalStrength(X, Period) > 0.64) do
  begin
    Inc(Result);
    X := Difference(X, Period, 1);
  end;
end;

{ ---- AutoARIMA ---- }

function AutoArimaOptions(Period: Integer): TAutoArimaOptions;
begin
  Result := Default(TAutoArimaOptions);
  Result.Period := Period;
  { -1 stands for "find out by a test" }
  Result.D := -1;
  Result.SD := -1;
  Result.MaxP := 5;
  Result.MaxQ := 5;
  Result.MaxSP := 2;
  Result.MaxSQ := 2;
  Result.MaxOrder := 5;
  Result.MaxD := 2;
  Result.MaxSD := 1;
  Result.StartP := 2;
  Result.StartQ := 2;
  Result.StartSP := 1;
  Result.StartSQ := 1;
  Result.Criterion := acAicc;
  Result.Stepwise := True;
  Result.MaxModels := 94;
  Result.AllowDrift := True;
  Result.AllowMean := True;
end;

type
  { P, Q, SP and SQ of a model, and whether it has a mean or drift }
  TCandidate = record
    P, Q, SP, SQ: Integer;
    Constant: Boolean;
    Value: Double;               { of the criterion }
  end;

  TOrderSearch = class
  private
    FY: TDoubleArray;
    FX: TStatsMatrix;
    FOptions: TAutoArimaOptions;
    FTried: array of TCandidate;
    FBest: TArimaModel;
    FBestValue: Double;
    { Fits the model if it is new and allowed; True when it is better than
      all before }
    function TryModel(P, Q, SP, SQ: Integer; Constant: Boolean): Boolean;
    { Fits it and gives the criterion, infinity when it does not suit }
    function Assess(const C: TCandidate; Css: Boolean;
      out Model: TArimaModel): Double;
    procedure SearchAll(MayBeConstant: Boolean);
    procedure SearchSteps(Constant, MayBeConstant: Boolean);
    { After an approximate search: the best that also has a likelihood }
    procedure Refit;
  end;

function TOrderSearch.Assess(const C: TCandidate; Css: Boolean;
  out Model: TArimaModel): Double;
var
  Mode: TFitMode;
  Negative: TDoubleArray;
  I: Integer;
begin
  { in the search a model that is not stationary is left out }
  Mode := fmStrict;
  if Css then
    Mode := fmCss;
  Result := MathX.Inf;
  try
    Model := FitModel(FY, ArimaOrder(C.P, FOptions.D, C.Q, C.SP,
      FOptions.SD, C.SQ, FOptions.Period), C.Constant, FX, Mode,
      FOptions.Fast);
  except
    on EForecastError do
      { a model that cannot be fitted keeps the value infinity and is never
        chosen }
      Exit;
  end;
  { roots near the unit circle make a model unstable, and its likelihood
    doubtful }
  if (Model.NObs <= Length(Model.Coefs)) or RootTooNear(Model.Phi) then
    Exit;
  Negative := Copy(Model.Theta);
  for I := 0 to High(Negative) do
    { RootTooNear expects 1 - C[0] z ..., while the moving average is 1 +
      Theta[0] z ... }
    Negative[I] := -Negative[I];
  if RootTooNear(Negative) then
    Exit;
  case FOptions.Criterion of
    acAic: Result := Model.Aic;
    acBic: Result := Model.Bic;
  else
    Result := Model.Aicc;
  end;
  { NaN compares as neither better nor worse; infinity is always worse }
  if Math.IsNan(Result) then
    Result := MathX.Inf;
  { the rest is only needed for the best }
  if Css or (Result >= FBestValue) then
    Exit;
  try
    FinishModel(FY, FX, FOptions.Fast, Model);
  except
    on EForecastError do
      Result := MathX.Inf;
  end;
end;

function TOrderSearch.TryModel(P, Q, SP, SQ: Integer; Constant: Boolean):
  Boolean;
const
  cFirstModels = 5;  { those that SearchSteps starts with }
var
  C: TCandidate;
  Model: TArimaModel;
  I: Integer;
begin
  Result := False;
  { outside of the limits }
  if (P < 0) or (P > FOptions.MaxP) or (Q < 0) or (Q > FOptions.MaxQ) or
    (SP < 0) or (SP > FOptions.MaxSP) or (SQ < 0) or
    (SQ > FOptions.MaxSQ) then
    Exit;
  { enough models tried }
  if FOptions.Stepwise and
    (Length(FTried) >= Math.Max(cFirstModels, FOptions.MaxModels)) then
    Exit;
  { a model that was tried before cannot be better than the best }
  for I := 0 to High(FTried) do
    if (FTried[I].P = P) and (FTried[I].Q = Q) and (FTried[I].SP = SP) and
      (FTried[I].SQ = SQ) and (FTried[I].Constant = Constant) then
      Exit;
  C.P := P;
  C.Q := Q;
  C.SP := SP;
  C.SQ := SQ;
  C.Constant := Constant;
  C.Value := Assess(C, FOptions.Approximation, Model);
  { kept also when it did not suit, so that it is not tried again }
  SetLength(FTried, Length(FTried) + 1);
  FTried[High(FTried)] := C;
  { only a strictly better value wins, so the first of two equal ones stays }
  if C.Value < FBestValue then
  begin
    FBestValue := C.Value;
    FBest := Model;
    Result := True;
  end;
end;

procedure TOrderSearch.SearchAll(MayBeConstant: Boolean);
var
  P, Q, SP, SQ: Integer;
  Constant: Boolean;
begin
  for P := 0 to FOptions.MaxP do
    for Q := 0 to FOptions.MaxQ do
      for SP := 0 to FOptions.MaxSP do
        for SQ := 0 to FOptions.MaxSQ do
          if P + Q + SP + SQ <= FOptions.MaxOrder then
            { without the constant first, then with it }
            for Constant := False to MayBeConstant do
              TryModel(P, Q, SP, SQ, Constant);
end;

procedure TOrderSearch.SearchSteps(Constant, MayBeConstant: Boolean);
type
  TMove = record
    P, Q, SP, SQ: Integer;
  end;
const
  { in the order of auto.arima }
  cMoves: array[0..15] of TMove = (
    (P: 0; Q: 0; SP: -1; SQ: 0), (P: 0; Q: 0; SP: 0; SQ: -1),
    (P: 0; Q: 0; SP: 1; SQ: 0), (P: 0; Q: 0; SP: 0; SQ: 1),
    (P: 0; Q: 0; SP: -1; SQ: -1), (P: 0; Q: 0; SP: -1; SQ: 1),
    (P: 0; Q: 0; SP: 1; SQ: -1), (P: 0; Q: 0; SP: 1; SQ: 1),
    (P: -1; Q: 0; SP: 0; SQ: 0), (P: 0; Q: -1; SP: 0; SQ: 0),
    (P: 1; Q: 0; SP: 0; SQ: 0), (P: 0; Q: 1; SP: 0; SQ: 0),
    (P: -1; Q: -1; SP: 0; SQ: 0), (P: -1; Q: 1; SP: 0; SQ: 0),
    (P: 1; Q: -1; SP: 0; SQ: 0), (P: 1; Q: 1; SP: 0; SQ: 0));
var
  P, Q, SP, SQ, I: Integer;
  Improved: Boolean;

  procedure Consider(NewP, NewQ, NewSP, NewSQ: Integer; C: Boolean);
  begin
    { a better model becomes the centre of the search }
    if TryModel(NewP, NewQ, NewSP, NewSQ, C) then
    begin
      P := NewP;
      Q := NewQ;
      SP := NewSP;
      SQ := NewSQ;
    end;
  end;

begin
  { the five first models: the start, nothing, only ar, only ma, and nothing
    without a constant }
  P := Math.Min(FOptions.StartP, FOptions.MaxP);
  Q := Math.Min(FOptions.StartQ, FOptions.MaxQ);
  SP := Math.Min(FOptions.StartSP, FOptions.MaxSP);
  SQ := Math.Min(FOptions.StartSQ, FOptions.MaxSQ);
  TryModel(P, Q, SP, SQ, Constant);
  Consider(0, 0, 0, 0, Constant);
  Consider(Ord(FOptions.MaxP > 0), 0, Ord(FOptions.MaxSP > 0), 0, Constant);
  Consider(0, Ord(FOptions.MaxQ > 0), 0, Ord(FOptions.MaxSQ > 0), Constant);
  if Constant then
    Consider(0, 0, 0, 0, False);
  { as in Python the search goes on with the mean or drift even if the
    model without it was the best }
  repeat
    Improved := False;
    { try the neighbours; at the first better one, move there and start over }
    for I := 0 to High(cMoves) do
      if TryModel(P + cMoves[I].P, Q + cMoves[I].Q, SP + cMoves[I].SP,
        SQ + cMoves[I].SQ, Constant) then
      begin
        Inc(P, cMoves[I].P);
        Inc(Q, cMoves[I].Q);
        Inc(SP, cMoves[I].SP);
        Inc(SQ, cMoves[I].SQ);
        Improved := True;
        Break;
      end;
    { no neighbour is better: try the same orders with or without the constant
      }
    if not Improved and MayBeConstant and
      TryModel(P, Q, SP, SQ, not Constant) then
    begin
      Constant := not Constant;
      Improved := True;
    end;
  until not Improved;
end;

procedure TOrderSearch.Refit;
var
  Values: TDoubleArray = nil;
  Order: StatsModels.TIntArray;
  Model: TArimaModel;
  I: Integer;
begin
  SetLength(Values, Length(FTried));
  { rank the models by the approximate value }
  for I := 0 to High(FTried) do
    Values[I] := FTried[I].Value;
  Order := StatsModels.StatsArgSort(Values);
  { none has an exact value yet }
  FBestValue := MathX.Inf;
  for I := 0 to High(Order) do
  begin
    FBestValue := Assess(FTried[Order[I]], False, Model);
    { the first with an exact value is taken, as in the R package }
    if FBestValue < MathX.Inf then
    begin
      FBest := Model;
      Exit;
    end;
  end;
end;

{ The part of Y that the regressors do not explain, for the tests }
function WithoutRegressors(const Y: TDoubleArray; const X: TStatsMatrix):
  TDoubleArray;
var
  Varying: TStatsMatrix = nil;
  Fit: TOlsResult;
  J: Integer;
begin
  { a constant regressor says the same as the mean and would make the
    regression singular }
  for J := 0 to High(X) do
    if not Forecast.IsConstantSeries(X[J]) then
    begin
      SetLength(Varying, Length(Varying) + 1);
      Varying[High(Varying)] := X[J];
    end;
  if Length(Varying) = 0 then
    Exit(Y);
  { a plain regression with a constant }
  Fit := StatsModels.Ols(Y, StatsModels.AddConstant(Varying));
  { fewer degrees of freedom than regressors: one follows from the others }
  if Fit.DfModel < Length(Varying) then
    raise EForecastError.Create('the regressors depend on each other');
  Result := Fit.Resid;
end;

{ Whether a regressor that varies no longer does after the differences }
function RegressorVanishes(const X: TStatsMatrix; Period, SD, D: Integer):
  Boolean;
var
  J: Integer;
begin
  Result := False;
  for J := 0 to High(X) do
    if not Forecast.IsConstantSeries(X[J]) then
      Result := Result or Forecast.IsConstantSeries(
        Difference(Difference(X[J], Period, SD), 1, D));
end;

{ A series that is constant after differencing }
function SimpleModel(const Y, Differenced: TDoubleArray; D, SD,
  Period: Integer): TArimaModel;
var
  Drift: Double;
begin
  { all differences are the same, so the first is the drift }
  Drift := Differenced[0];
  if SD > 0 then
    { a seasonal difference spans Period steps }
    Drift := Drift / Period;
  if SD = 0 then
    Period := 1;
  Result := FixedModel(Y, ArimaOrder(0, D, 0, 0, SD, 0, Period),
    D + SD = 1, Drift);
end;

function AutoArima(const Y: TDoubleArray; const Options: TAutoArimaOptions;
  const X: TStatsMatrix): TArimaModel;
  { entry point }
var
  Search: TOrderSearch;
  O: TAutoArimaOptions;
  Rest: TDoubleArray;
  Mask: TFPUExceptionMask;
  MayBeConstant: Boolean;
begin
  Forecast.CheckSeries(Y, 3, 'AutoArima');
  CheckRegressors(X, Length(Y));
  { the caller's options are kept; O is a copy }
  O := Options;
  if (O.Period < 1) or (O.MaxP < 0) or (O.MaxQ < 0) or (O.MaxSP < 0) or
    (O.MaxSQ < 0) or (O.MaxModels < 1) or (O.StartP < 0) or
    (O.StartQ < 0) or (O.StartSP < 0) or (O.StartSQ < 0) then
    raise EForecastError.Create('AutoArima: an option is out of range');
  { a constant series needs no search }
  if Forecast.IsConstantSeries(Y) then
    Exit(FixedModel(Y, ArimaOrder(0, 0, 0), O.AllowMean, Y[0], X));
  if Length(Y) <= Length(X) + 1 then
    raise EForecastError.Create('the series is too short for its regressors');

  { the differences }
  { the tests look at what is left after the regressors }
  Rest := WithoutRegressors(Y, X);
  { without a season there is no seasonal difference }
  if O.Period = 1 then
    O.SD := 0
  { a negative number asks for the test }
  else if O.SD < 0 then
  begin
    O.SD := 0;
    if Length(Rest) > 2 * O.Period then
      O.SD := SeasonalDifferencesNeeded(Rest, O.Period, O.MaxSD);
  end;
  { only a tested number is reduced; one that the caller gave stays }
  if (Options.SD < 0) and (O.SD > 0) and
    RegressorVanishes(X, O.Period, O.SD, 0) then
    Dec(O.SD);
  if O.SD > 0 then
    Rest := Difference(Rest, O.Period, O.SD);
  { the plain differences are tested after the seasonal ones }
  if O.D < 0 then
  begin
    O.D := 0;
    if Length(Rest) > 1 then
      O.D := DifferencesNeeded(Rest, O.MaxD);
    if (O.D > 0) and RegressorVanishes(X, O.Period, O.SD, O.D) then
      Dec(O.D);
  end;
  Rest := Difference(Rest, 1, O.D);
  if Length(Rest) = 0 then
    raise EForecastError.Create('AutoArima: the series is too short');
  { nothing is left to model but a constant step }
  if (Length(X) = 0) and Forecast.IsConstantSeries(Rest) then
    Exit(SimpleModel(Y, Rest, O.D, O.SD, O.Period));

  { the limits }
  { too short for the correction of the AICc }
  if Length(Y) <= 3 then
    O.Criterion := acAic;
  { no more lags than the series can support }
  O.MaxP := Math.Min(O.MaxP, Length(Y) div 3);
  O.MaxQ := Math.Min(O.MaxQ, Length(Y) div 3);
  O.MaxSP := Math.Min(O.MaxSP, Length(Y) div (3 * O.Period));
  O.MaxSQ := Math.Min(O.MaxSQ, Length(Y) div (3 * O.Period));
  if O.Period > 1 then
  begin
    { a plain lag as long as the season would be the same as the seasonal one
      }
    O.MaxP := Math.Min(O.MaxP, O.Period - 1);
    O.MaxQ := Math.Min(O.MaxQ, O.Period - 1);
  end
  else
  begin
    O.MaxSP := 0;
    O.MaxSQ := 0;
  end;
  { a short series starts with small models }
  if Length(Y) < 10 then
  begin
    O.StartP := Math.Min(O.StartP, 1);
    O.StartQ := Math.Min(O.StartQ, 1);
    O.StartSP := 0;
    O.StartSQ := 0;
  end;
  { the constant is a mean or a drift, by the number of differences }
  MayBeConstant := (O.AllowMean and (O.D + O.SD = 0)) or
    (O.AllowDrift and (O.D + O.SD = 1));

  { the search meets models that overflow; see cAllExceptions }
  Mask := Math.SetExceptionMask(cAllExceptions);
  Search := TOrderSearch.Create;
  try
    Search.FY := Y;
    Search.FX := X;
    Search.FOptions := O;
    Search.FBestValue := MathX.Inf;
    if O.Stepwise then
      Search.SearchSteps(MayBeConstant, MayBeConstant)
    else
      Search.SearchAll(MayBeConstant);
    { the search used the sum of squares; the best must have a likelihood }
    if O.Approximation then
      Search.Refit;
    if Search.FBestValue = MathX.Inf then
      raise EForecastError.Create('no ARIMA model fits the series');
    Result := Search.FBest;
  finally
    Search.Free;
    Math.ClearExceptions(False);
    Math.SetExceptionMask(Mask);
  end;
end;

end.
