unit StatsTime;

{ StatsTime - statistics of time series: decomposition into trend, season
  and rest, smoothing, autocorrelation, tests for a unit root and for
  stationarity, Box-Cox transforms and the spectrum.

  Stl and Lowess are translated from statsmodels 0.14.6
  (tsa/stl/_stl.pyx, (c) 2019 Kevin Sheppard, after the STL Fortran code
  of Cleveland and others in NETLIB; nonparametric/_smoothers_lowess.pyx).
  SeasonalDecompose, Mstl, Acf, Pacf, AdFuller and Kpss follow the Python
  code of statsmodels, and the constants of MacKinnon come from its
  tsa/adfvalues.py. License: BSD-3-Clause, see LICENSE-statsmodels.txt;
  the changes are listed in NOTICE.md.

  A series is an array with one value per step of time, without gaps.
  Missing values raise EStatsError, except in Lowess, which leaves them
  out. TablesTime can fill them first (TableAsFreq, TableInterpolate).

  Differences from Python:
    - Lowess returns the fitted values in the order of the data
      (return_sorted=False) and keeps the order of equal X.
    - Pacf solves the Yule-Walker equations by the Levinson-Durbin
      recursion ('ldadjusted' and 'ldbiased', equal to 'ywadjusted' and
      'ywmle' but for rounding).
    - AdFuller takes the models it compares from one decomposition, which
      gives the same choice of lags in much less time. With atNone and an
      even number of values it allows one lag less, because the longest
      model of statsmodels has no degree of freedom left there.
    - The Box-Cox searches run to full precision; statsmodels stops the
      one of Guerrero after 25 steps, SciPy at 1.5e-8.
    - Mstl leaves out periods of half the series or more, as statsmodels
      does with a warning; Periods of the result tells which were used.

  CheckSeasonality follows the description in the book "Modern Time Series
  Forecasting with Python" (chapter 7).

  Forecasting (exponential smoothing, ARIMA) is in units/fpc/Forecast.

  Not here: cointegration tests, plots.

  Goldens: src/statsmodels_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}
{$POINTERMATH ON}

interface

uses
  SysUtils, PyTypes, StatsModels;

type
  TDecomposeModel = (dmAdditive, dmMultiplicative);

  { Observed = Trend + the Seasonal ones + Resid, or their product }
  TDecomposition = record
    Observed, Trend, Resid: TDoubleArray;
    Seasonal: TStatsMatrix;      { one for each of Periods }
    Periods: TIntArray;
    Weights: TDoubleArray;       { 1, or less for outliers when Robust }
  end;

  { Made with StlOptions; 0 stands for the default of statsmodels. }
  TStlOptions = record
    Period: Integer;
    Seasonal, Trend, LowPass: Integer;  { lengths of the smoothers, odd }
    SeasonalDeg, TrendDeg, LowPassDeg: Integer;       { 0 or 1 }
    SeasonalJump, TrendJump, LowPassJump: Integer;
    Robust: Boolean;
    InnerIter, OuterIter: Integer;                    { -1 = default }
  end;

  { By lag, from lag 0; the bounds of the confidence interval }
  TAutoCorrelation = record
    Values, Lower, Upper: TDoubleArray;
  end;
  TPacfMethod = (pmYuleWalker, pmYuleWalkerMle, pmOls);

  { regression='n', 'c', 'ct', 'ctt' }
  TAdfTrend = (atNone, atConstant, atLinear, atQuadratic);
  TAdfAutoLag = (alAic, alBic, alTStat, alNone);
  TAdfResult = record
    Statistic, PValue: Double;
    UsedLag, NObs: Integer;
    Critical1, Critical5, Critical10: Double;
    IcBest: Double;              { NaN with alNone }
  end;

  TKpssResult = record
    Statistic: Double;
    PValue: Double;              { from 0.01 to 0.10, the ends of the table }
    Lags: Integer;
  end;

  TSeasonalityResult = record
    Seasonal: Boolean;
    Period: Integer;             { 0 when there is none }
  end;

const
  { extrapolate_trend='freq' }
  cExtrapolatePeriod = -1;

{ ---- Decomposition ---- }
{ seasonal_decompose(X, model=, filt=, period=, two_sided=,
  extrapolate_trend=). The trend is NaN at the ends unless extrapolated. }
function SeasonalDecompose(const X: TDoubleArray; Period: Integer;
  Model: TDecomposeModel = dmAdditive; ExtrapolateTrend: Integer = 0;
  TwoSided: Boolean = True; const Filter: TDoubleArray = nil):
  TDecomposition;
function StlOptions(Period: Integer; Seasonal: Integer = 7;
  Robust: Boolean = False): TStlOptions;
{ STL(X, ...).fit() }
function Stl(const X: TDoubleArray; const Options: TStlOptions):
  TDecomposition; overload;
function Stl(const X: TDoubleArray; Period: Integer; Seasonal: Integer = 7;
  Robust: Boolean = False): TDecomposition; overload;
{ MSTL(X, periods=, windows=, iterate=).fit(); Windows [] is the default.
  Options gives the rest; its Period and Seasonal are not used. }
function Mstl(const X: TDoubleArray; const Periods, Windows: array of Integer;
  const Options: TStlOptions; Iterate: Integer = 2): TDecomposition;
  overload;
function Mstl(const X: TDoubleArray; const Periods: array of Integer):
  TDecomposition; overload;
{ Regressors sin and cos of 2 pi k t / Period for k = 1 .. Order and
  t = Start, Start + 1, ... (statsmodels' Fourier) }
function FourierTerms(Count: Integer; Period: Double; Order: Integer;
  Start: Integer = 0): TStatsMatrix;
{ lowess(Y, X, frac=, it=, delta=, return_sorted=False) }
function Lowess(const Y, X: TDoubleArray; Frac: Double = 2.0 / 3.0;
  Iterations: Integer = 3; Delta: Double = 0.0): TDoubleArray;

{ ---- Autocorrelation ---- }
{ acf(X, nlags=, alpha=) with Bartlett's intervals. Lags -1 is the default
  of statsmodels, here and below. }
function Acf(const X: TDoubleArray; Lags: Integer = -1;
  Alpha: Double = 0.05): TAutoCorrelation;
{ pacf(X, nlags=, method=, alpha=) }
function Pacf(const X: TDoubleArray; Lags: Integer = -1;
  Method: TPacfMethod = pmYuleWalker; Alpha: Double = 0.05):
  TAutoCorrelation;
{ Whether the autocorrelation peaks significantly at Period; with Period 0
  the first lag where it does }
function CheckSeasonality(const X: TDoubleArray; MaxLag: Integer = 24;
  Period: Integer = 0; Alpha: Double = 0.05): TSeasonalityResult;

{ ---- Stationarity ---- }
{ adfuller(X, maxlag=, regression=, autolag=). A PValue below 0.05 speaks
  against a unit root, so for a stationary series. }
function AdFuller(const X: TDoubleArray; Trend: TAdfTrend = atConstant;
  AutoLag: TAdfAutoLag = alAic; MaxLag: Integer = -1): TAdfResult;
{ kpss(X, regression=, nlags=), with atConstant or atLinear; Lags -1 stands
  for 'auto'. The other way round than AdFuller: a PValue below 0.05 speaks
  against a stationary series. }
function Kpss(const X: TDoubleArray; Trend: TAdfTrend = atConstant;
  Lags: Integer = -1): TKpssResult;

{ ---- Transforms ---- }
{ scipy.special.boxcox and inv_boxcox; X must be positive }
function BoxCox(const X: TDoubleArray; Lambda: Double): TDoubleArray;
function InvBoxCox(const X: TDoubleArray; Lambda: Double): TDoubleArray;
{ The lambda that scipy.stats.boxcox finds }
function BoxCoxLambda(const X: TDoubleArray): Double;
{ Guerrero's lambda, for a steady spread over groups of Period values }
function GuerreroLambda(const X: TDoubleArray; Period: Integer = 4;
  Low: Double = -1.0; High: Double = 2.0): Double;

{ ---- Spectrum ---- }
{ scipy.signal.periodogram(X, SampleRate) }
procedure Periodogram(const X: TDoubleArray; out Freqs, Power: TDoubleArray;
  SampleRate: Double = 1.0);
{ -sum p ln p over the shares p of the periodogram. Normalize divides by
  its highest value, that of a flat spectrum. }
function SpectralEntropy(const X: TDoubleArray;
  Normalize: Boolean = False): Double;

implementation

uses
  Math, MathX;

procedure CheckSeries(const X: TDoubleArray; MinCount: Integer;
  const What: string);
begin
  StatsModels.StatsCheckFinite(X, MinCount, What);
end;

procedure CheckPositive(const X: TDoubleArray; const What: string);
var
  I: Integer;
begin
  for I := 0 to High(X) do
    if X[I] <= 0.0 then
      raise EStatsError.Create(What + ' needs values above zero');
end;

function Filled(N: Integer; Value: Double): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, N);
  for I := 0 to N - 1 do
    Result[I] := Value;
end;

{ ---- seasonal_decompose ---- }

{ convolution_filter }
function MovingAverage(const X, Filter: TDoubleArray; TwoSided: Boolean):
  TDoubleArray;
var
  M, Head, I, K: Integer;
  Sum: Double;
begin
  M := Length(Filter);
  { two-sided: the average belongs to the middle of the window, else to its
    last value }
  if TwoSided then
    Head := (M + 1) div 2 - 1
  else
    Head := M - 1;
  { places without a full window stay missing }
  Result := Filled(Length(X), MathX.NaN);
  for I := 0 to Length(X) - M do
  begin
    Sum := 0.0;
    for K := 0 to M - 1 do
      { the filter runs backwards, as in a convolution }
      Sum := Sum + Filter[K] * X[I + M - 1 - K];
    Result[I + Head] := Sum;
  end;
end;

{ Fits a line to Trend[First .. Stop - 1] and puts it on From .. Last }
procedure Extrapolate(var Trend: TDoubleArray; First, Stop, From,
  Last: Integer);
var
  Y: TDoubleArray;
  X: TStatsMatrix = nil;
  Line: TDoubleArray;
  I, Rank: Integer;
begin
  { no gap on this side }
  if From > Last then
    Exit;
  if Stop - First < 2 then
    raise EStatsError.Create('the trend is too short to extrapolate it');
  Y := Copy(Trend, First, Stop - First);
  SetLength(X, 2, Length(Y));
  for I := 0 to High(Y) do
  begin
    { the places count from the start of the series }
    X[0][I] := First + I;
    X[1][I] := 1.0;
  end;
  Line := StatsModels.LeastSquares(Y, X, Rank);
  { the line goes on over the gap }
  for I := From to Last do
    Trend[I] := Line[0] * I + Line[1];
end;

procedure ExtrapolateTrend(var Trend: TDoubleArray; Points: Integer);
var
  Front, Back: Integer;
begin
  { the first and the last place with a trend }
  Front := 0;
  while Math.IsNan(Trend[Front]) do
    Inc(Front);
  Back := High(Trend);
  while Math.IsNan(Trend[Back]) do
    Dec(Back);
  { a line through the points next to the gap, at the front and at the back }
  Extrapolate(Trend, Front, Math.Min(Front + Points, Back), 0, Front - 1);
  Extrapolate(Trend, Math.Max(Front, Back - Points), Back, Back + 1,
    High(Trend));
end;

function SeasonalDecompose(const X: TDoubleArray; Period: Integer;
  Model: TDecomposeModel; ExtrapolateTrend: Integer; TwoSided: Boolean;
  const Filter: TDoubleArray): TDecomposition;
  { entry point }
var
  Weights, Detrended, Means: TDoubleArray;
  N, I, P, Count: Integer;
  Mean: Double;
begin
  if Period < 1 then
    raise EStatsError.Create('the period must be positive');
  CheckSeries(X, 2 * Period, 'SeasonalDecompose with this period');
  if Model = dmMultiplicative then
    CheckPositive(X, 'a multiplicative decomposition');
  N := Length(X);
  Weights := Filter;
  if Weights = nil then
    { an average over one whole period removes the season }
    if Odd(Period) then
      Weights := Filled(Period, 1.0 / Period)
    else
    begin
      { an even period has no middle, so the average is one longer and its
        ends count half }
      Weights := Filled(Period + 1, 1.0 / Period);
      Weights[0] := 0.5 / Period;
      Weights[Period] := 0.5 / Period;
    end;
  if Length(Weights) > N then
    raise EStatsError.Create('the filter is longer than the series');

  Result := Default(TDecomposition);
  Result.Observed := Copy(X);
  Result.Weights := Filled(N, 1.0);
  Result.Trend := MovingAverage(X, Weights, TwoSided);
  { a constant stands for "one period" }
  if ExtrapolateTrend = cExtrapolatePeriod then
    ExtrapolateTrend := Period - 1;
  if ExtrapolateTrend < 0 then
    raise EStatsError.Create('ExtrapolateTrend must not be negative');
  if ExtrapolateTrend > 0 then
    StatsTime.ExtrapolateTrend(Result.Trend, ExtrapolateTrend + 1);

  Detrended := Filled(N, MathX.NaN);
  { what the trend leaves over }
  for I := 0 to N - 1 do
    if not Math.IsNan(Result.Trend[I]) then
      if Model = dmMultiplicative then
        Detrended[I] := X[I] / Result.Trend[I]
      else
        Detrended[I] := X[I] - Result.Trend[I];
  Means := Filled(Period, 0.0);
  { the mean of each place in the period }
  for P := 0 to Period - 1 do
  begin
    Count := 0;
    I := P;
    while I < N do
    begin
      if not Math.IsNan(Detrended[I]) then
      begin
        Means[P] := Means[P] + Detrended[I];
        Inc(Count);
      end;
      Inc(I, Period);
    end;
    if Count = 0 then
      raise EStatsError.Create('the filter leaves a part of the period ' +
        'without a trend');
    Means[P] := Means[P] / Count;
  end;
  { the season gets the mean 0, or 1 as a factor }
  Mean := StatsModels.StatsMean(Means);
  for P := 0 to Period - 1 do
    if Model = dmMultiplicative then
      Means[P] := Means[P] / Mean
    else
      Means[P] := Means[P] - Mean;

  SetLength(Result.Periods, 1);
  Result.Periods[0] := Period;
  SetLength(Result.Seasonal, 1, N);
  Result.Resid := Filled(N, MathX.NaN);
  for I := 0 to N - 1 do
  begin
    Result.Seasonal[0][I] := Means[I mod Period];
    { no trend here, so no residual either }
    if Math.IsNan(Detrended[I]) then
      Continue;
    if Model = dmMultiplicative then
      Result.Resid[I] := X[I] / Means[I mod Period] / Result.Trend[I]
    else
      Result.Resid[I] := Detrended[I] - Means[I mod Period];
  end;
end;

{ ---- STL ---- }

type
  { The names are those of the Fortran code: ns, nt and nl are the lengths
    of the smoothers, work its scratch rows. }
  TStlRun = record
    O: TStlOptions;
    N: Integer;
    Y, Season, Trend, Rw: TDoubleArray;
    UseRw: Boolean;
    Work: array[0..4] of TDoubleArray;
  end;

{ The local fit at Xs (from 1) over the points NLeft .. NRight; W is
  scratch. False when all weights are zero. }
function StlEst(Y: PDouble; N, Len, Deg, Xs, NLeft, NRight: Integer;
  W: PDouble; UseRw: Boolean; Rw: PDouble; out Ys: Double): Boolean;
var
  H, H1, H9, A, B, C, R: Double;
  J: Integer;
begin
  Ys := 0.0;
  { the distance to the furthest point of the window }
  H := Math.Max(Xs - NLeft, NRight - Xs);
  { a window longer than the series widens the weights }
  if Len > N then
    H := H + (Len - N) div 2;
  H9 := 0.999 * H;
  H1 := 0.001 * H;
  A := 0.0;
  for J := NLeft - 1 to NRight - 1 do
  begin
    W[J] := 0.0;
    R := System.Abs(J + 1 - Xs);
    { the tricube weight (1 - (distance / H)^3)^3, exactly 1 close by and 0 at
      the edge }
    if R <= H9 then
    begin
      if R <= H1 then
        W[J] := 1.0
      else
      begin
        R := R / H;
        R := 1.0 - R * R * R;
        W[J] := R * R * R;
      end;
      { outliers count less in the robust form }
      if UseRw then
        W[J] := W[J] * Rw[J];
      A := A + W[J];
    end;
  end;
  if A <= 0.0 then
    Exit(False);
  { the weights add up to 1 }
  for J := NLeft - 1 to NRight - 1 do
    W[J] := W[J] / A;
  { a straight line instead of a mean: tilt the weights by the distance from
    their centre }
  if (H > 0.0) and (Deg > 0) then
  begin
    A := 0.0;
    for J := NLeft - 1 to NRight - 1 do
      A := A + W[J] * (J + 1);
    B := Xs - A;
    C := 0.0;
    for J := NLeft - 1 to NRight - 1 do
      C := C + W[J] * Sqr(J + 1 - A);
    { not when all the weight lies in one place }
    if System.Sqrt(C) > 0.001 * (N - 1.0) then
    begin
      B := B / C;
      for J := NLeft - 1 to NRight - 1 do
        W[J] := W[J] * (B * (J + 1 - A) + 1.0);
    end;
  end;
  for J := NLeft - 1 to NRight - 1 do
    Ys := Ys + W[J] * Y[J];
  Result := True;
end;

{ Loess smoothing of Y into Ys, at every Jump-th point }
procedure StlEss(Y: PDouble; N, Len, Deg, Jump: Integer; UseRw: Boolean;
  Rw, Ys, Res: PDouble);
var
  I, J, K, NLeft, NRight, Half: Integer;
  Delta: Double;

  procedure FitAt(Place: Integer);
  var
    Value: Double;
  begin
    if StlEst(Y, N, Len, Deg, Place + 1, NLeft, NRight, Res, UseRw, Rw,
      Value) then
      Ys[Place] := Value
    else
      Ys[Place] := Y[Place];
  end;

begin
  if N < 2 then
  begin
    Ys[0] := Y[0];
    Exit;
  end;
  { a jump cannot be longer than the series }
  Jump := Math.Min(Jump, N - 1);
  NLeft := 1;
  NRight := Math.Min(Len, N);
  I := 0;
  { the window covers all points, so it stays the same for each }
  if Len >= N then
    while I < N do
    begin
      FitAt(I);
      Inc(I, Jump);
    end
  { the window moves along with the point, except near both ends }
  else if Jump = 1 then
  begin
    Half := (Len + 2) div 2;
    for I := 0 to N - 1 do
    begin
      if (I + 1 > Half) and (NRight <> N) then
      begin
        Inc(NLeft);
        Inc(NRight);
      end;
      FitAt(I);
    end;
  end
  else
  begin
    Half := (Len + 1) div 2;
    { with jumps the window is computed anew for each point }
    while I < N do
    begin
      if I + 1 < Half then
      begin
        NLeft := 1;
        NRight := Len;
      end
      else if I + 1 >= N - Half + 1 then
      begin
        NLeft := N - Len + 1;
        NRight := N;
      end
      else
      begin
        NLeft := I + 1 - Half + 1;
        NRight := Len + I + 1 - Half;
      end;
      FitAt(I);
      Inc(I, Jump);
    end;
  end;
  if Jump = 1 then
    Exit;
  { a straight line between the points that were fitted }
  I := 0;
  while I < N - Jump do
  begin
    Delta := (Ys[I + Jump] - Ys[I]) / Jump;
    for J := I to I + Jump - 1 do
      Ys[J] := Ys[I] + Delta * (J - I);
    Inc(I, Jump);
  end;
  { the last fitted point; the end of the series is fitted too and joined to
    it }
  K := ((N - 1) div Jump) * Jump + 1;
  if K <> N then
  begin
    FitAt(N - 1);
    if K <> N - 1 then
    begin
      Delta := (Ys[N - 1] - Ys[K - 1]) / (N - K);
      for J := K to N - 1 do
        Ys[J] := Ys[K - 1] + Delta * (J + 1 - K);
    end;
  end;
end;

{ Moving average of Len values; writes N - Len + 1 values }
procedure StlMa(X: PDouble; N, Len: Integer; Ave: PDouble);
var
  V: Double;
  I: Integer;
begin
  V := 0.0;
  for I := 0 to Len - 1 do
    V := V + X[I];
  { the first average in full; then add one value and drop one }
  Ave[0] := V / Len;
  for I := 1 to N - Len do
  begin
    V := V + (X[Len + I - 1] - X[I - 1]);
    Ave[I] := V / Len;
  end;
end;

{ Smooths each cycle subseries of Work[0] into Work[1], a period longer at
  both ends }
procedure StlSs(var S: TStlRun);
var
  Part, Smooth, PartRw, Scratch: PDouble;
  J, I, K, M: Integer;
  Value: Double;
begin
  Part := @S.Work[2][0];
  Smooth := @S.Work[3][0];
  PartRw := @S.Work[4][0];
  { not needed yet at this point, so it serves as scratch }
  Scratch := @S.Season[0];
  { all values with the same place in the period make up one short series }
  for J := 0 to S.O.Period - 1 do
  begin
    { how many values this one has }
    K := (S.N - (J + 1)) div S.O.Period + 1;
    for I := 0 to K - 1 do
      Part[I] := S.Work[0][I * S.O.Period + J];
    if S.UseRw then
      for I := 0 to K - 1 do
        PartRw[I] := S.Rw[I * S.O.Period + J];
    StlEss(Part, K, S.O.Seasonal, S.O.SeasonalDeg, S.O.SeasonalJump,
      S.UseRw, PartRw, Smooth + 1, Scratch);
    { one more value before the first, by going on with the local line }
    if StlEst(Part, K, S.O.Seasonal, S.O.SeasonalDeg, 0, 1,
      Math.Min(S.O.Seasonal, K), Scratch, S.UseRw, PartRw, Value) then
      Smooth[0] := Value
    else
      Smooth[0] := Smooth[1];
    { and one after the last }
    if StlEst(Part, K, S.O.Seasonal, S.O.SeasonalDeg, K + 1,
      Math.Max(1, K - S.O.Seasonal + 1), K, Scratch, S.UseRw, PartRw,
      Value) then
      Smooth[K + 1] := Value
    else
      Smooth[K + 1] := Smooth[K];
    { back to the order of time; index 0 is one period before the series }
    for M := 0 to K + 1 do
      S.Work[1][M * S.O.Period + J] := Smooth[M];
  end;
end;

procedure StlInner(var S: TStlRun);
var
  Round, I, Np, Long: Integer;
begin
  Np := S.O.Period;
  Long := S.N + 2 * Np;
  for Round := 1 to S.O.InnerIter do
  begin
    { without the trend, only the season and the rest are left }
    for I := 0 to S.N - 1 do
      S.Work[0][I] := S.Y[I] - S.Trend[I];
    StlSs(S);
    { the low-pass filter: three moving averages and a smoothing }
    StlMa(@S.Work[1][0], Long, Np, @S.Work[2][0]);
    StlMa(@S.Work[2][0], Long - Np + 1, Np, @S.Work[0][0]);
    StlMa(@S.Work[0][0], Long - 2 * Np + 2, 3, @S.Work[2][0]);
    StlEss(@S.Work[2][0], S.N, S.O.LowPass, S.O.LowPassDeg,
      S.O.LowPassJump, False, @S.Work[3][0], @S.Work[0][0], @S.Work[4][0]);
    for I := 0 to S.N - 1 do
    begin
      { what is left of the trend in the season is taken out }
      S.Season[I] := S.Work[1][Np + I] - S.Work[0][I];
      S.Work[0][I] := S.Y[I] - S.Season[I];
    end;
    { without the season, the trend can be smoothed again }
    StlEss(@S.Work[0][0], S.N, S.O.Trend, S.O.TrendDeg, S.O.TrendJump,
      S.UseRw, @S.Rw[0], @S.Trend[0], @S.Work[2][0]);
  end;
end;

{ Bisquare weights from the residuals }
procedure StlWeights(var S: TStlRun);
var
  I: Integer;
  Cut: Double;
begin
  for I := 0 to S.N - 1 do
    S.Rw[I] := System.Abs(S.Y[I] - (S.Trend[I] + S.Season[I]));
  { residuals beyond six times their median do not count at all }
  Cut := 6.0 * StatsModels.StatsMedian(S.Rw);
  for I := 0 to S.N - 1 do
    if (Cut = 0.0) or (S.Rw[I] <= 0.001 * Cut) then
      S.Rw[I] := 1.0
    else if S.Rw[I] <= 0.999 * Cut then
      S.Rw[I] := Sqr(1.0 - Sqr(S.Rw[I] / Cut))
    else
      S.Rw[I] := 0.0;
end;

function StlOptions(Period, Seasonal: Integer; Robust: Boolean):
  TStlOptions;
begin
  Result := Default(TStlOptions);
  Result.Period := Period;
  Result.Seasonal := Seasonal;
  Result.SeasonalDeg := 1;
  Result.TrendDeg := 1;
  Result.LowPassDeg := 1;
  Result.SeasonalJump := 1;
  Result.TrendJump := 1;
  Result.LowPassJump := 1;
  Result.Robust := Robust;
  { -1 stands for the usual number, set in CompleteOptions }
  Result.InnerIter := -1;
  Result.OuterIter := -1;
end;

{ Fills in the defaults and checks }
procedure CompleteOptions(var O: TStlOptions);

  procedure NeedOdd(Value, Least: Integer; const What: string);
  begin
    if not Odd(Value) or (Value < Least) then
      raise EStatsError.CreateFmt('%s must be odd and at least %d, not %d',
        [What, Least, Value]);
  end;

  procedure NeedRange(Value, Least, Most: Integer; const What: string);
  begin
    if (Value < Least) or (Value > Most) then
      raise EStatsError.CreateFmt('%s cannot be %d', [What, Value]);
  end;

begin
  if (O.Period < 2) or (O.Period > High(Integer) div 4) then
    raise EStatsError.Create('the period must be at least 2');
  if O.Seasonal = 0 then
    O.Seasonal := 7;
  NeedOdd(O.Seasonal, 3, 'Seasonal');
  if O.Trend = 0 then
  begin
    { the length that Cleveland recommends, made odd }
    O.Trend := Math.Ceil(1.5 * O.Period / (1.0 - 1.5 / O.Seasonal));
    if not Odd(O.Trend) then
      Inc(O.Trend);
  end;
  NeedOdd(O.Trend, Math.Max(3, O.Period + 1), 'Trend');
  if O.LowPass = 0 then
  begin
    O.LowPass := O.Period + 1;
    if not Odd(O.LowPass) then
      Inc(O.LowPass);
  end;
  NeedOdd(O.LowPass, Math.Max(3, O.Period + 1), 'LowPass');
  NeedRange(O.SeasonalDeg, 0, 1, 'SeasonalDeg');
  NeedRange(O.TrendDeg, 0, 1, 'TrendDeg');
  NeedRange(O.LowPassDeg, 0, 1, 'LowPassDeg');
  NeedRange(O.SeasonalJump, 1, MaxInt, 'SeasonalJump');
  NeedRange(O.TrendJump, 1, MaxInt, 'TrendJump');
  NeedRange(O.LowPassJump, 1, MaxInt, 'LowPassJump');
  { the outer rounds do most of the work in the robust form }
  if O.InnerIter < 0 then
    if O.Robust then
      O.InnerIter := 2
    else
      O.InnerIter := 5;
  if O.OuterIter < 0 then
    if O.Robust then
      O.OuterIter := 15
    else
      O.OuterIter := 0;
end;

function Stl(const X: TDoubleArray; const Options: TStlOptions):
  TDecomposition;
  { entry point }
var
  S: TStlRun;
  I, Round: Integer;
begin
  S := Default(TStlRun);
  S.O := Options;
  CompleteOptions(S.O);
  { every place in the cycle needs a value }
  CheckSeries(X, S.O.Period, 'Stl with this period');
  S.N := Length(X);
  S.Y := X;
  S.Season := Filled(S.N, 0.0);
  S.Trend := Filled(S.N, 0.0);
  S.Rw := Filled(S.N, 1.0);
  for I := 0 to High(S.Work) do
    S.Work[I] := Filled(S.N + 2 * S.O.Period, 0.0);
  { a first run without weights, then one for each outer round }
  StlInner(S);
  for Round := 1 to S.O.OuterIter do
  begin
    StlWeights(S);
    S.UseRw := True;
    StlInner(S);
  end;
  Result := Default(TDecomposition);
  Result.Observed := Copy(X);
  Result.Trend := S.Trend;
  Result.Weights := S.Rw;
  SetLength(Result.Seasonal, 1);
  Result.Seasonal[0] := S.Season;
  SetLength(Result.Periods, 1);
  Result.Periods[0] := S.O.Period;
  Result.Resid := Filled(S.N, 0.0);
  for I := 0 to S.N - 1 do
    Result.Resid[I] := X[I] - S.Season[I] - S.Trend[I];
end;

function Stl(const X: TDoubleArray; Period, Seasonal: Integer;
  Robust: Boolean): TDecomposition;
begin
  Result := Stl(X, StlOptions(Period, Seasonal, Robust));
end;

function Mstl(const X: TDoubleArray; const Periods, Windows:
  array of Integer; const Options: TStlOptions; Iterate: Integer):
  TDecomposition;
  { entry point }
var
  Lengths: TIntArray = nil;
  Used: TIntArray = nil;
  Rest: TDoubleArray;
  O: TStlOptions;
  One: TDecomposition;
  I, J, Round, Count, Swap: Integer;
begin
  if Length(Periods) = 0 then
    raise EStatsError.Create('Mstl needs a period');
  if (Length(Windows) > 0) and (Length(Windows) <> Length(Periods)) then
    raise EStatsError.Create('Periods and Windows differ in length');
  if Iterate < 1 then
    raise EStatsError.Create('Iterate must be positive');
  CheckSeries(X, 3, 'Mstl');
  SetLength(Used, Length(Periods));
  SetLength(Lengths, Length(Periods));
  for I := 0 to High(Periods) do
  begin
    Used[I] := Periods[I];
    if Length(Windows) > 0 then
      Lengths[I] := Windows[I]
    else
      Lengths[I] := 0;
  end;
  { insertion sort; the shortest period is taken out first }
  { by period, then window }
  for I := 1 to High(Used) do
    for J := I downto 1 do
      if (Used[J] < Used[J - 1]) or ((Used[J] = Used[J - 1]) and
        (Lengths[J] < Lengths[J - 1])) then
      begin
        Swap := Used[J];
        Used[J] := Used[J - 1];
        Used[J - 1] := Swap;
        Swap := Lengths[J];
        Lengths[J] := Lengths[J - 1];
        Lengths[J - 1] := Swap;
      end;
  if Length(Windows) = 0 then
    for I := 0 to High(Lengths) do
      { longer periods get smoother seasons }
      Lengths[I] := 11 + 4 * I;
  Count := 0;
  { a season must fit into the series twice }
  while (Count < Length(Used)) and (Used[Count] < Length(X) / 2) do
    Inc(Count);
  if Count = 0 then
    raise EStatsError.Create('no period is shorter than half the series');
  SetLength(Used, Count);
  { with one season there is nothing to refine }
  if Count = 1 then
    Iterate := 1;

  Result := Default(TDecomposition);
  Result.Observed := Copy(X);
  Result.Periods := Used;
  SetLength(Result.Seasonal, Count, Length(X));
  Rest := Copy(X);
  for Round := 1 to Iterate do
    { put this season back, estimate it again without the others, and take it
      off }
    for J := 0 to Count - 1 do
    begin
      for I := 0 to High(Rest) do
        Rest[I] := Rest[I] + Result.Seasonal[J][I];
      O := Options;
      O.Period := Used[J];
      O.Seasonal := Lengths[J];
      One := Stl(Rest, O);
      Result.Seasonal[J] := One.Seasonal[0];
      for I := 0 to High(Rest) do
        Rest[I] := Rest[I] - Result.Seasonal[J][I];
    end;
  Result.Trend := One.Trend;
  Result.Weights := One.Weights;
  Result.Resid := Rest;
  for I := 0 to High(Rest) do
    Rest[I] := Rest[I] - Result.Trend[I];
end;

function Mstl(const X: TDoubleArray; const Periods: array of Integer):
  TDecomposition;
begin
  Result := Mstl(X, Periods, [], StlOptions(2));
end;

function FourierTerms(Count: Integer; Period: Double; Order, Start: Integer):
  TStatsMatrix;
var
  I, K: Integer;
  Angle: Double;
begin
  if (Count < 1) or (Order < 1) or not (Period >= 2.0 * Order) then
    raise EStatsError.Create('FourierTerms needs a count, an order and a ' +
      'period of at least twice the order');
  Result := nil;
  SetLength(Result, 2 * Order, Count);
  for K := 1 to Order do
    for I := 0 to Count - 1 do
    begin
      { wave K turns K times in a period }
      Angle := 2.0 * System.Pi * K * ((I + Start) / Period);
      Result[2 * K - 2][I] := System.Sin(Angle);
      Result[2 * K - 1][I] := System.Cos(Angle);
    end;
end;

{ ---- LOWESS ---- }

{ The local line at I over Left .. Right - 1, or Y[I] where fewer than two
  points have weight }
function LowessFit(const X, Y, Robust: TDoubleArray; I, Left,
  Right: Integer; var W: TDoubleArray): Double;
var
  J, Weighty: Integer;
  Radius, Sum, Mean, Spread, D: Double;
begin
  { the distance to the furthest point of the window }
  Radius := Math.Max(X[I] - X[Left], X[Right - 1] - X[I]);
  { all points of the window lie at the same place }
  if Radius <= 0.0 then
    Exit(Y[I]);
  Sum := 0.0;
  Weighty := 0;
  for J := Left to Right - 1 do
  begin
    D := System.Abs(X[J] - X[I]) / Radius;
    { the tricube weight, times the weight against outliers }
    D := 1.0 - D * D * D;
    W[J] := D * D * D * Robust[J];
    Sum := Sum + W[J];
    if W[J] > 1e-12 then
      Inc(Weighty);
  end;
  if Weighty < 2 then
    Exit(Y[I]);
  Mean := 0.0;
  for J := Left to Right - 1 do
  begin
    W[J] := W[J] / Sum;
    Mean := Mean + W[J] * X[J];
  end;
  Spread := 0.0;
  for J := Left to Right - 1 do
    Spread := Spread + W[J] * Sqr(X[J] - Mean);
  { points that nearly coincide would divide by about 0 }
  Spread := Math.Max(Spread, 1e-12);
  Result := 0.0;
  for J := Left to Right - 1 do
    { the line at X[I], written as a weighted sum of the values }
    Result := Result + W[J] * (1.0 + (X[I] - Mean) * (X[J] - Mean) /
      Spread) * Y[J];
end;

{ Bisquare weights from the residuals }
function LowessWeights(const Y, Fit: TDoubleArray): TDoubleArray;
var
  Median: Double;
  J: Integer;
begin
  Result := Filled(Length(Y), 0.0);
  for J := 0 to High(Y) do
    Result[J] := System.Abs(Y[J] - Fit[J]);
  Median := StatsModels.StatsMedian(Result);
  for J := 0 to High(Y) do
  begin
    { most points fit perfectly: only those keep their weight }
    if Median = 0.0 then
      Result[J] := Ord(Result[J] > 0.0)
    else
      { the bisquare weight, 0 beyond six times the median }
      Result[J] := Math.Min(1.0, Result[J] / (6.0 * Median));
    Result[J] := Sqr(1.0 - Sqr(Result[J]));
  end;
end;

{ X sorted, without missing values }
function LowessSorted(const Y, X: TDoubleArray; Frac: Double;
  Iterations: Integer; Delta: Double): TDoubleArray;
var
  Robust, W: TDoubleArray;
  N, K, I, J, Last, Left, Right, Round: Integer;
  A: Double;
begin
  N := Length(X);
  { the number of points in each window }
  K := EnsureRange(System.Trunc(Frac * N + 1e-10), 2, N);
  Robust := Filled(N, 1.0);
  W := Filled(N, 0.0);
  Result := nil;
  { the first round is plain, the others give outliers less weight }
  for Round := 0 to Iterations do
  begin
    Result := Filled(N, 0.0);
    I := 0;
    Last := -1;
    Left := 0;
    Right := K;
    repeat
      { move on while the next point on the right is closer than the first on
        the left }
      while (Right < N) and (X[I] > (X[Left] + X[Right]) / 2.0) do
      begin
        Inc(Left);
        Inc(Right);
      end;
      Result[I] := LowessFit(X, Y, Robust, I, Left, Right, W);
      { points that were skipped because of Delta }
      if Last >= 0 then
        for J := Last + 1 to I - 1 do
        begin
          { a straight line between the fitted points }
          A := (X[J] - X[Last]) / (X[I] - X[Last]);
          Result[J] := A * Result[I] + (1.0 - A) * Result[Last];
        end;
      { the next point: the last one within Delta }
      Last := I;
      J := Last + 1;
      A := X[Last] + Delta;
      while (J < N) and (X[J] <= A) do
      begin
        { points at the same place have the same result }
        if X[J] = X[Last] then
        begin
          Result[J] := Result[Last];
          Last := J;
        end;
        Inc(J);
      end;
      { at the end the loop of the original stops at the last point }
      if J = N then
        J := N - 1;
      I := Math.Max(J - 1, Last + 1);
    until Last >= N - 1;
    Robust := LowessWeights(Y, Result);
  end;
end;

function Lowess(const Y, X: TDoubleArray; Frac: Double;
  Iterations: Integer; Delta: Double): TDoubleArray;
  { entry point }
var
  Places, Order: TIntArray;
  PartX, PartY, SortedX, SortedY, Fit: TDoubleArray;
  I, N: Integer;
begin
  if Length(X) <> Length(Y) then
    raise EStatsError.Create('Lowess: X and Y differ in length');
  if not ((Frac >= 0.0) and (Frac <= 1.0)) then
    raise EStatsError.Create('Frac must lie between 0 and 1');
  if (Iterations < 0) or not (Delta >= 0.0) then
    raise EStatsError.Create('Iterations and Delta must not be negative');
  Places := nil;
  PartX := nil;
  PartY := nil;
  SetLength(Places, Length(X));
  SetLength(PartX, Length(X));
  SetLength(PartY, Length(X));
  N := 0;
  { only complete points take part }
  for I := 0 to High(X) do
    if not (Math.IsNan(X[I]) or Math.IsInfinite(X[I]) or
      Math.IsNan(Y[I]) or Math.IsInfinite(Y[I])) then
    begin
      Places[N] := I;
      PartX[N] := X[I];
      PartY[N] := Y[I];
      Inc(N);
    end;
  if N < 2 then
    raise EStatsError.Create('Lowess needs at least 2 points');
  SetLength(PartX, N);
  SetLength(PartY, N);
  Order := StatsModels.StatsArgSort(PartX);
  SortedX := Filled(N, 0.0);
  SortedY := Filled(N, 0.0);
  for I := 0 to N - 1 do
  begin
    SortedX[I] := PartX[Order[I]];
    SortedY[I] := PartY[Order[I]];
  end;
  Fit := LowessSorted(SortedY, SortedX, Frac, Iterations, Delta);
  { back to the places in the input; the others stay missing }
  Result := Filled(Length(X), MathX.NaN);
  for I := 0 to N - 1 do
    Result[Places[Order[I]]] := Fit[I];
end;

{ ---- Autocorrelation ---- }

{ Sums of products Lag apart, over the deviations from the mean, divided by
  N, or by the number of products when Adjusted }
function AutoCovariance(const X: TDoubleArray; Lags: Integer;
  Adjusted: Boolean): TDoubleArray;
var
  D: TDoubleArray;
  Mean, Sum: Double;
  I, K, N: Integer;
begin
  N := Length(X);
  Mean := StatsModels.StatsMean(X);
  D := Filled(N, 0.0);
  for I := 0 to N - 1 do
    D[I] := X[I] - Mean;
  Result := Filled(Lags + 1, 0.0);
  for K := 0 to Lags do
  begin
    Sum := 0.0;
    { pairs of values that are K apart }
    for I := K to N - 1 do
      Sum := Sum + D[I] * D[I - K];
    if Adjusted then
      Result[K] := Sum / (N - K)
    else
      Result[K] := Sum / N;
  end;
end;

procedure CheckVaries(const X: TDoubleArray; MinCount: Integer;
  const What: string);
begin
  CheckSeries(X, MinCount, What);
  if MaxValue(X) = MinValue(X) then
    raise EStatsError.Create(What + ' needs a series that is not constant');
end;

{ NormPpf(1 - Alpha / 2) }
function NormalWidth(Alpha: Double): Double;
begin
  if not ((Alpha > 0.0) and (Alpha < 1.0)) then
    raise EStatsError.Create('Alpha must lie between 0 and 1');
  Result := StatsModels.NormPpf(1.0 - 0.5 * Alpha);
end;

function Acf(const X: TDoubleArray; Lags: Integer; Alpha: Double):
  TAutoCorrelation;
  { entry point }
var
  Z, First, Sum, Width: Double;
  K, N: Integer;
begin
  CheckVaries(X, 2, 'Acf');
  Z := NormalWidth(Alpha);
  N := Length(X);
  { the usual number of lags, as in statsmodels }
  if Lags = -1 then
    Lags := System.Trunc(10.0 * Math.Log10(N));
  if Lags < 0 then
    raise EStatsError.Create('Lags must not be negative');
  Lags := Math.Min(Lags, N - 1);
  Result.Values := AutoCovariance(X, Lags, False);
  Result.Lower := Filled(Lags + 1, 1.0);
  Result.Upper := Filled(Lags + 1, 1.0);
  First := Result.Values[0];
  Sum := 0.0;
  for K := 0 to Lags do
  begin
    { divided by the variance, so that lag 0 is 1 }
    Result.Values[K] := Result.Values[K] / First;
    if K = 0 then
      Continue;
    { Bartlett: the variance grows with the correlations before }
    Width := Z * System.Sqrt((1.0 + 2.0 * Sum) / N);
    Result.Lower[K] := Result.Values[K] - Width;
    Result.Upper[K] := Result.Values[K] + Width;
    Sum := Sum + Sqr(Result.Values[K]);
  end;
end;

{ Partial autocorrelations from autocovariances }
function LevinsonDurbin(const S: TDoubleArray): TDoubleArray;
var
  Phi, Before: TDoubleArray;
  Sigma, Sum: Double;
  J, K: Integer;
begin
  Result := Filled(Length(S), 1.0);
  Phi := Filled(Length(S), 0.0);
  Sigma := S[0];
  { the predictor with one lag more, from the one before }
  for K := 1 to High(S) do
  begin
    { what the shorter predictor does not explain at this lag }
    Sum := S[K];
    for J := 1 to K - 1 do
      Sum := Sum - Phi[J] * S[K - J];
    if Sigma = 0.0 then
      raise EStatsError.Create('the series follows its own past exactly');
    { this is the partial autocorrelation }
    Result[K] := Sum / Sigma;
    Before := Copy(Phi);
    for J := 1 to K - 1 do
      Phi[J] := Before[J] - Result[K] * Before[K - J];
    Phi[K] := Result[K];
    { the variance of the error of the longer predictor }
    Sigma := Sigma * (1.0 - Sqr(Result[K]));
  end;
end;

{ The last coefficient of the regression on a constant and K lags }
function PacfOls(const X: TDoubleArray; K: Integer): Double;
var
  Y: TDoubleArray;
  Past: TStatsMatrix = nil;
  J, Rank: Integer;
begin
  Y := Copy(X, K, Length(X) - K);
  SetLength(Past, K + 1);
  Past[0] := Filled(Length(Y), 1.0);
  { the column of each lag is the series, moved }
  for J := 1 to K do
    Past[J] := Copy(X, K - J, Length(Y));
  Result := StatsModels.LeastSquares(Y, Past, Rank)[K];
end;

function Pacf(const X: TDoubleArray; Lags: Integer; Method: TPacfMethod;
  Alpha: Double): TAutoCorrelation;
  { entry point }
var
  Width: Double;
  K, N: Integer;
begin
  CheckVaries(X, 4, 'Pacf');
  N := Length(X);
  { the same width for every lag, if there is no correlation }
  Width := NormalWidth(Alpha) / System.Sqrt(N);
  if Lags = -1 then
    Lags := Math.Max(1, Math.Min(System.Trunc(10.0 * Math.Log10(N)),
      N div 2 - 1));
  if (Lags < 1) or (Lags > N div 2) then
    raise EStatsError.Create('Pacf takes from 1 lag to half the length');
  if Method = pmOls then
  begin
    Result.Values := Filled(Lags + 1, 1.0);
    for K := 1 to Lags do
      Result.Values[K] := PacfOls(X, K);
  end
  else
    Result.Values := LevinsonDurbin(AutoCovariance(X, Lags,
      Method = pmYuleWalker));
  Result.Lower := Filled(Lags + 1, 1.0);
  Result.Upper := Filled(Lags + 1, 1.0);
  for K := 1 to Lags do
  begin
    Result.Lower[K] := Result.Values[K] - Width;
    Result.Upper[K] := Result.Values[K] + Width;
  end;
end;

function CheckSeasonality(const X: TDoubleArray; MaxLag, Period: Integer;
  Alpha: Double): TSeasonalityResult;
  { entry point }
var
  R: TAutoCorrelation;
  K: Integer;
begin
  { the period must have a neighbour on both sides }
  if (Period <> 0) and ((Period < 2) or (Period >= MaxLag)) then
    raise EStatsError.Create('the period must be at least 2 and below ' +
      'MaxLag');
  CheckVaries(X, 4, 'CheckSeasonality');
  R := Acf(X, MaxLag, Alpha);
  Result.Seasonal := False;
  Result.Period := 0;
  { the first lag that is higher than both neighbours and clearly above 0 }
  for K := 2 to High(R.Values) - 1 do
    if ((Period = 0) or (Period = K)) and
      (R.Values[K] > R.Values[K - 1]) and
      (R.Values[K] > R.Values[K + 1]) and (R.Lower[K] > 0.0) then
    begin
      Result.Seasonal := True;
      Result.Period := K;
      Exit;
    end;
end;

{ ---- Augmented Dickey-Fuller ---- }

const
  { MacKinnon (1994): the p-value is the normal cdf of a polynomial of the
    statistic, one for the left tail and one for the rest }
  cTauMax: array[TAdfTrend] of Double = (Infinity, 2.74, 0.7, 0.54);
  cTauMin: array[TAdfTrend] of Double = (-19.04, -18.83, -16.18, -17.17);
  cTauStar: array[TAdfTrend] of Double = (-1.04, -1.61, -2.89, -3.21);
  cTauSmall: array[TAdfTrend] of array[0..2] of Double = (
    (0.6344, 1.2378, 0.032496),
    (2.1659, 1.4412, 0.038269),
    (3.2512, 1.6047, 0.049588),
    (4.0003, 1.658, 0.048288));
  cTauLarge: array[TAdfTrend] of array[0..3] of Double = (
    (0.4797, 0.93557, -0.06999, 0.033066),
    (1.7339, 0.93202, -0.12745, -0.010368),
    (2.5261, 0.61654, -0.37956, -0.060285),
    (3.0778, 0.49529, -0.41477, -0.059359));
  { MacKinnon (2010): critical values at 1, 5 and 10 % as polynomials of
    1 / observations }
  cTau2010: array[TAdfTrend] of array[0..2] of array[0..3] of Double = (
    ((-2.56574, -2.2358, -3.627, 0.0),
     (-1.94100, -0.2686, -3.365, 31.223),
     (-1.61682, 0.2656, -2.714, 25.364)),
    ((-3.43035, -6.5393, -16.786, -79.433),
     (-2.86154, -2.8903, -4.234, -40.040),
     (-2.56677, -1.5384, -2.809, 0.0)),
    ((-3.95877, -9.0531, -28.428, -134.155),
     (-3.41049, -4.3904, -9.036, -45.374),
     (-3.12705, -2.5856, -3.925, -22.380)),
    ((-4.37113, -11.5882, -35.819, -334.047),
     (-3.83239, -5.9057, -12.490, -118.284),
     (-3.55326, -3.6596, -5.293, -63.559)));

{ C[0] + C[1] X + C[2] X^2 ... }
function Rising(const C: array of Double; X: Double): Double;
var
  I: Integer;
begin
  Result := 0.0;
  for I := High(C) downto 0 do
    Result := Result * X + C[I];
end;

function MacKinnonP(Statistic: Double; Trend: TAdfTrend): Double;
begin
  { beyond the range of the polynomials }
  if (Trend <> atNone) and (Statistic > cTauMax[Trend]) then
    Result := 1.0
  else if Statistic < cTauMin[Trend] then
    Result := 0.0
  else if Statistic <= cTauStar[Trend] then
    Result := StatsModels.NormCdf(Rising(cTauSmall[Trend], Statistic))
  else
    Result := StatsModels.NormCdf(Rising(cTauLarge[Trend], Statistic));
end;

{ The regression of the changes of X on the deterministic terms, the level
  before and Lags earlier changes }
procedure AdfModel(const X: TDoubleArray; Trend: TAdfTrend; Lags: Integer;
  out Y: TDoubleArray; out Past: TStatsMatrix);
var
  N, I, J, Terms: Integer;
begin
  N := Length(X) - 1 - Lags;
  { 0, 1, 2 or 3: nothing, a constant, a line, a parabola }
  Terms := Ord(Trend);
  Y := Filled(N, 0.0);
  Past := nil;
  SetLength(Past, Terms + 1 + Lags, N);
  for I := 0 to N - 1 do
  begin
    { the change is explained by the level before it and by earlier changes }
    Y[I] := X[I + Lags + 1] - X[I + Lags];
    for J := 0 to Terms - 1 do
      { the powers of time: 1, t, t^2 }
      Past[J][I] := Math.IntPower(I + 1, J);
    Past[Terms][I] := X[I + Lags];
    for J := 1 to Lags do
      Past[Terms + J][I] := X[I + Lags + 1 - J] - X[I + Lags - J];
  end;
end;

{ Orthogonalizes the regressors one after another (modified Gram-Schmidt,
  twice). Rest[K] is the sum of squares that K regressors leave of Y, and
  Share[K] what the last of them took away. }
procedure NestedFits(const Y: TDoubleArray; const X: TStatsMatrix;
  out Rest, Share: TDoubleArray);
var
  Q: TStatsMatrix = nil;
  R: TDoubleArray;
  I, J, K, Pass, N: Integer;
  S, Before, Norm: Double;
begin
  N := Length(Y);
  R := Copy(Y);
  Rest := Filled(Length(X) + 1, 0.0);
  Share := Filled(Length(X) + 1, 0.0);
  SetLength(Q, Length(X));
  for K := 0 to High(X) do
  { Q[K] will be the part of X[K] that the columns before do not contain }
  begin
    Q[K] := Copy(X[K]);
    Before := 0.0;
    for I := 0 to N - 1 do
      Before := Before + Sqr(Q[K][I]);
    { twice, as the first pass leaves rounding errors }
    for Pass := 1 to 2 do
      for J := 0 to K - 1 do
      begin
        S := 0.0;
        for I := 0 to N - 1 do
          S := S + Q[J][I] * Q[K][I];
        for I := 0 to N - 1 do
          Q[K][I] := Q[K][I] - S * Q[J][I];
      end;
    Norm := 0.0;
    for I := 0 to N - 1 do
      Norm := Norm + Sqr(Q[K][I]);
    { a regressor that the ones before determine adds nothing }
    if Norm <= Before * 1e-26 then
      Norm := 0.0
    else
      Norm := 1.0 / System.Sqrt(Norm);
    S := 0.0;
    for I := 0 to N - 1 do
    begin
      Q[K][I] := Q[K][I] * Norm;
      S := S + Q[K][I] * R[I];
    end;
    { what this column explains of Y }
    Share[K + 1] := Sqr(S);
    for I := 0 to N - 1 do
    begin
      R[I] := R[I] - S * Q[K][I];
      Rest[K + 1] := Rest[K + 1] + Sqr(R[I]);
    end;
  end;
end;

procedure TooRegular;
begin
  raise EStatsError.Create('AdFuller: the series follows its own past ' +
    'exactly');
end;

{ _autolag: the lag with the best criterion }
function ChooseLag(const X: TDoubleArray; Trend: TAdfTrend;
  AutoLag: TAdfAutoLag; MaxLag: Integer; out Best: Double): Integer;
var
  Y, Rest, Share: TDoubleArray;
  Past: TStatsMatrix;
  Lag, K, N: Integer;
  Value: Double;
begin
  { one model with all lags; every shorter one is a part of it }
  AdfModel(X, Trend, MaxLag, Y, Past);
  NestedFits(Y, Past, Rest, Share);
  N := Length(Y);
  { a model without errors has no test }
  for K := Ord(Trend) + 1 to High(Rest) do
    if Rest[K] <= 0.0 then
      TooRegular;
  Result := 0;
  Best := 0.0;
  if AutoLag = alTStat then
  begin
    { the longest model whose last lag is significant at 5 % }
    for Lag := MaxLag downto 0 do
    begin
      K := Ord(Trend) + 1 + Lag;
      { the t statistic of the last lag, from the two sums }
      Best := System.Sqrt(Share[K] / (Rest[K] / (N - K)));
      Result := Lag;
      if Best >= 1.6448536269514722 then
        Exit;
    end;
    Exit;
  end;
  for Lag := 0 to MaxLag do
  begin
    K := Ord(Trend) + 1 + Lag;
    { -2 log(likelihood), and then the price of the coefficients }
    Value := N * (System.Ln(2.0 * System.Pi) + System.Ln(Rest[K] / N) + 1.0);
    if AutoLag = alAic then
      Value := Value + 2.0 * K
    else
      Value := Value + System.Ln(N) * K;
    { the shortest of equal ones stays }
    if (Lag = 0) or (Value < Best) then
    begin
      Best := Value;
      Result := Lag;
    end;
  end;
end;

function AdFuller(const X: TDoubleArray; Trend: TAdfTrend;
  AutoLag: TAdfAutoLag; MaxLag: Integer): TAdfResult;
  { entry point }
var
  Y: TDoubleArray;
  Past: TStatsMatrix;
  Fit: TOlsResult;
  Most: Integer;
begin
  CheckVaries(X, 4, 'AdFuller');
  { as many lags as leave enough values for the regression }
  Most := Length(X) div 2 - Ord(Trend) - 1;
  if (Trend = atNone) and not Odd(Length(X)) then
    Dec(Most);
  if MaxLag = -1 then
    MaxLag := Math.Min(Most,
      { the rule of Schwert for the longest lag }
      Math.Ceil(12.0 * Math.Power(Length(X) / 100.0, 0.25)))
  else if MaxLag > Most then
    raise EStatsError.CreateFmt('MaxLag can be at most %d here', [Most]);
  if MaxLag < 0 then
    raise EStatsError.Create('the series is too short for AdFuller');
  Result.IcBest := MathX.NaN;
  Result.UsedLag := MaxLag;
  if AutoLag <> alNone then
    Result.UsedLag := ChooseLag(X, Trend, AutoLag, MaxLag, Result.IcBest);
  { again with the chosen lag, which leaves more values than the longest one }
  AdfModel(X, Trend, Result.UsedLag, Y, Past);
  Fit := StatsModels.Ols(Y, Past);
  { the test looks at the coefficient of the level before }
  Result.Statistic := Fit.TValues[Ord(Trend)];
  if Math.IsNan(Result.Statistic) or Math.IsInfinite(Result.Statistic) or
    (Fit.DfResid <> Length(Y) - Length(Past)) then
    TooRegular;
  Result.NObs := Length(Y);
  { its distribution is not that of Student, hence the tables }
  Result.PValue := MacKinnonP(Result.Statistic, Trend);
  Result.Critical1 := Rising(cTau2010[Trend][0], 1.0 / Result.NObs);
  Result.Critical5 := Rising(cTau2010[Trend][1], 1.0 / Result.NObs);
  Result.Critical10 := Rising(cTau2010[Trend][2], 1.0 / Result.NObs);
end;

{ The choice of lags of Hobijn and others (1998) }
function KpssLags(const Resid: TDoubleArray): Integer;
var
  I, K: Integer;
  S0, S1, Product: Double;
begin
  S0 := 0.0;
  for I := 0 to High(Resid) do
    { the variance, then the correlations of the first lags, with and without
      their lag as a factor }
    S0 := S0 + Sqr(Resid[I]);
  S0 := S0 / Length(Resid);
  S1 := 0.0;
  for K := 1 to System.Trunc(Math.Power(Length(Resid), 2.0 / 9.0)) do
  begin
    Product := 0.0;
    for I := K to High(Resid) do
      Product := Product + Resid[I] * Resid[I - K];
    Product := 2.0 * Product / Length(Resid);
    S0 := S0 + Product;
    S1 := S1 + K * Product;
  end;
  { a sum of zero gives more lags than there are }
  if System.Abs(S1) >= 1e9 * System.Abs(S0) then
    Exit(High(Resid));
  Result := Math.Min(High(Resid), System.Trunc(1.1447 *
    Math.Power(Sqr(S1 / S0) * Length(Resid), 1.0 / 3.0)));
end;

function Kpss(const X: TDoubleArray; Trend: TAdfTrend; Lags: Integer):
  TKpssResult;
  { entry point }
const
  cPValues: array[0..3] of Double = (0.10, 0.05, 0.025, 0.01);
  cCritical: array[Boolean, 0..3] of Double = (
    (0.347, 0.463, 0.574, 0.739), (0.119, 0.146, 0.176, 0.216));
var
  Resid: TDoubleArray;
  Line: TStatsMatrix = nil;
  I, K: Integer;
  Mean, Sum, Eta, Variance, Product: Double;
begin
  CheckVaries(X, 2 + Ord(Trend), 'Kpss');
  if not (Trend in [atConstant, atLinear]) then
    raise EStatsError.Create('Kpss works with atConstant or atLinear');
  if Lags >= Length(X) then
    raise EStatsError.Create('Kpss needs fewer lags than values');
  { the residuals around a line, or around the mean }
  if Trend = atLinear then
  begin
    SetLength(Line, 1, Length(X));
    for I := 0 to High(X) do
      Line[0][I] := I + 1;
    Resid := StatsModels.Ols(X, StatsModels.AddConstant(Line)).Resid;
  end
  else
  begin
    Resid := Copy(X);
    Mean := StatsModels.StatsMean(X);
    for I := 0 to High(X) do
      Resid[I] := X[I] - Mean;
  end;
  Sum := 0.0;
  Eta := 0.0;
  Variance := 0.0;
  { the sums of the residuals wander far away if the series does }
  for I := 0 to High(Resid) do
  begin
    Sum := Sum + Resid[I];
    Eta := Eta + Sqr(Sum);
    Variance := Variance + Sqr(Resid[I]);
  end;
  { a series that is a line up to rounding }
  if (Trend = atLinear) and
    (Variance <= 1e-26 * Sqr(Length(X) * StatsModels.StatsMean(X))) then
    raise EStatsError.Create('Kpss: the series is too regular');
  Result.Lags := Lags;
  if Lags < 0 then
    Result.Lags := KpssLags(Resid);
  { the long-run variance, with weights that fall to 0 (Bartlett) }
  for K := 1 to Result.Lags do
  begin
    Product := 0.0;
    for I := K to High(Resid) do
      Product := Product + Resid[I] * Resid[I - K];
    Variance := Variance + 2.0 * Product * (1.0 - K / (Result.Lags + 1.0));
  end;
  Result.Statistic := Eta / Length(X) / Variance;
  { below 0.01 and above 0.10 the table ends, so the value stays at its limit
    }
  Result.PValue := cPValues[3];
  if Result.Statistic <= cCritical[Trend = atLinear][0] then
    Result.PValue := cPValues[0]
  else
    { a straight line between two entries of the table }
    for I := 0 to 2 do
      if Result.Statistic < cCritical[Trend = atLinear][I + 1] then
      begin
        Result.PValue := cPValues[I] + (cPValues[I + 1] - cPValues[I]) *
          (Result.Statistic - cCritical[Trend = atLinear][I]) /
          (cCritical[Trend = atLinear][I + 1] -
          cCritical[Trend = atLinear][I]);
        Break;
      end;
end;

{ ---- Box-Cox ---- }

{ (exp(Lambda * LogX) - 1) / Lambda }
function PowerOfLog(LogX, Lambda: Double): Double;
begin
  { the limit for a lambda of 0 }
  if System.Abs(Lambda) < 1e-19 then
    Result := LogX
  else
    { Expm1 keeps the digits for a small lambda }
    Result := MathX.Expm1(Lambda * LogX) / Lambda;
end;

function BoxCox(const X: TDoubleArray; Lambda: Double): TDoubleArray;
var
  I: Integer;
begin
  CheckSeries(X, 0, 'BoxCox');
  CheckPositive(X, 'BoxCox');
  Result := Filled(Length(X), 0.0);
  for I := 0 to High(X) do
    Result[I] := PowerOfLog(System.Ln(X[I]), Lambda);
end;

function InvBoxCox(const X: TDoubleArray; Lambda: Double): TDoubleArray;
var
  I: Integer;
begin
  CheckSeries(X, 0, 'InvBoxCox');
  Result := Filled(Length(X), 0.0);
  for I := 0 to High(X) do
    if Lambda = 0.0 then
      Result[I] := System.Exp(X[I])
    else if Lambda * X[I] <= -1.0 then
      { no positive value has this transform }
      Result[I] := MathX.NaN
    else
      Result[I] := System.Exp(MathX.Log1p(Lambda * X[I]) / Lambda);
end;

type
  TObjective = function(Lambda: Double; const Data: TStatsMatrix): Double;

{ Brent's minimum search between Low and High }
function Minimize(F: TObjective; const Data: TStatsMatrix;
  Low, High: Double): Double;
const
  cGolden = 0.3819660112501051;
var
  X, W, V, FX, FW, FV, U, FU, Step, Older, Middle, Tol, P, Q, R: Double;
  I: Integer;
  Golden: Boolean;
begin
  { the golden section is the start }
  X := Low + cGolden * (High - Low);
  W := X;
  V := X;
  { X is the best place, W the second best, V the one before }
  FX := F(X, Data);
  FW := FX;
  FV := FX;
  Step := 0.0;
  Older := 0.0;
  for I := 1 to 200 do
  begin
    { the end is reached when the interval is small enough around X }
    Middle := 0.5 * (Low + High);
    Tol := 1e-9 * System.Abs(X) + 1e-10;
    if System.Abs(X - Middle) <= 2.0 * Tol - 0.5 * (High - Low) then
      Break;
    Golden := True;
    if System.Abs(Older) > Tol then
    begin
      { a parabola through the best three }
      R := (X - W) * (FX - FV);
      Q := (X - V) * (FX - FW);
      P := (X - V) * Q - (X - W) * R;
      Q := 2.0 * (Q - R);
      { P / Q is the step to the lowest point of the parabola }
      if Q > 0.0 then
        P := -P;
      Q := System.Abs(Q);
      { take it only if it stays inside and moves less than half the step
        before the last }
      if (System.Abs(P) < System.Abs(0.5 * Q * Older)) and
        (P > Q * (Low - X)) and (P < Q * (High - X)) then
      begin
        Older := Step;
        Step := P / Q;
        U := X + Step;
        { not too close to the ends }
        if (U - Low < 2.0 * Tol) or (High - U < 2.0 * Tol) then
          if X < Middle then
            Step := Tol
          else
            Step := -Tol;
        Golden := False;
      end;
    end;
    { no good parabola: a golden section of the longer side }
    if Golden then
    begin
      if X >= Middle then
        Older := Low - X
      else
        Older := High - X;
      Step := cGolden * Older;
    end;
    { never evaluate closer to X than the tolerance }
    if System.Abs(Step) >= Tol then
      U := X + Step
    else if Step > 0.0 then
      U := X + Tol
    else
      U := X - Tol;
    FU := F(U, Data);
    { better than X: it becomes the new best place, and the old one an end of
      the interval }
    if FU <= FX then
    begin
      if U >= X then
        Low := X
      else
        High := X;
      V := W;
      FV := FW;
      W := X;
      FW := FX;
      X := U;
      FX := FU;
    end
    { worse: U itself becomes an end }
    else
    begin
      if U < X then
        Low := U
      else
        High := U;
      if (FU <= FW) or (W = X) then
      begin
        V := W;
        FV := FW;
        W := U;
        FW := FU;
      end
      else if (FU <= FV) or (V = X) or (V = W) then
      begin
        V := U;
        FV := FU;
      end;
    end;
  end;
  Result := X;
end;

function Variance(const X: TDoubleArray): Double;
var
  Mean: Double;
  I: Integer;
begin
  Mean := StatsModels.StatsMean(X);
  Result := 0.0;
  for I := 0 to High(X) do
    Result := Result + Sqr(X[I] - Mean);
{ the sum of the squares; the callers divide it where they need to }
end;

{ The log-likelihood of Box-Cox, negated and without constants. Data[0]
  has the logarithms minus their mean, which takes the term
  (Lambda - 1) sum(ln x) out and keeps the powers small. }
function BoxCoxLoss(Lambda: Double; const Data: TStatsMatrix): Double;
var
  Y: TDoubleArray;
  I: Integer;
begin
  Y := Filled(Length(Data[0]), 0.0);
  for I := 0 to High(Y) do
    Y[I] := PowerOfLog(Data[0][I], Lambda);
  Result := System.Ln(Variance(Y));
end;

function BoxCoxLambda(const X: TDoubleArray): Double;
  { entry point }
var
  Data: TStatsMatrix = nil;
  I: Integer;
  Mean, Largest, Low, High, Middle: Double;
begin
  CheckVaries(X, 2, 'BoxCoxLambda');
  CheckPositive(X, 'BoxCoxLambda');
  SetLength(Data, 1, Length(X));
  for I := 0 to System.High(X) do
    Data[0][I] := System.Ln(X[I]);
  Mean := StatsModels.StatsMean(Data[0]);
  Largest := 0.0;
  for I := 0 to System.High(X) do
  begin
    Data[0][I] := Data[0][I] - Mean;
    Largest := Math.Max(Largest, System.Abs(Data[0][I]));
  end;
  if Largest = 0.0 then
    raise EStatsError.Create('BoxCoxLambda needs values that differ more');
  { widen the search until the best value lies inside; the powers stay
    below exp(300) }
  Low := -2.0;
  High := 2.0;
  repeat
    Low := Math.Max(Low, -300.0 / Largest);
    High := Math.Min(High, 300.0 / Largest);
    Result := Minimize(@BoxCoxLoss, Data, Low, High);
    { a result close to a limit asks for a wider search }
    Middle := 0.01 * (High - Low);
    if (Result - Low < Middle) and (Low > -300.0 / Largest) then
      Low := Low * 4.0
    else if (High - Result < Middle) and (High < 300.0 / Largest) then
      High := High * 4.0
    else
      Break;
  until False;
end;

{ The coefficient of variation of spread / mean^(1 - Lambda) over the
  groups; Data has the spreads and the means }
function GuerreroLoss(Lambda: Double; const Data: TStatsMatrix): Double;
var
  Ratio: TDoubleArray;
  I: Integer;
begin
  Ratio := Filled(Length(Data[0]), 0.0);
  for I := 0 to High(Ratio) do
    { the logarithm of the mean avoids a power }
    Ratio[I] := Data[0][I] * System.Exp((Lambda - 1.0) * Data[1][I]);
  Result := System.Sqrt(Variance(Ratio) / High(Ratio)) /
    StatsModels.StatsMean(Ratio);
end;

function GuerreroLambda(const X: TDoubleArray; Period: Integer;
  Low, High: Double): Double;
  { entry point }
var
  Data: TStatsMatrix = nil;
  Group: TDoubleArray;
  Groups, G, First: Integer;
  Mean: Double;
begin
  if Period < 2 then
    raise EStatsError.Create('the period must be at least 2');
  if not (Low < High) then
    raise EStatsError.Create('Low must be below High');
  CheckVaries(X, 2 * Period, 'GuerreroLambda with this period');
  CheckPositive(X, 'GuerreroLambda');
  Groups := Length(X) div Period;
  { the last whole groups; the oldest values are left out }
  First := Length(X) - Groups * Period;
  SetLength(Data, 2, Groups);
  Mean := 0.0;
  for G := 0 to Groups - 1 do
  begin
    Group := Copy(X, First + G * Period, Period);
    { the deviation of the group, with Period - 1 }
    Data[0][G] := System.Sqrt(Variance(Group) / (Period - 1));
    { logarithms, relative to the first group: the scale has no effect }
    Data[1][G] := System.Ln(StatsModels.StatsMean(Group));
    if G = 0 then
      Mean := Data[1][0];
    Data[1][G] := Data[1][G] - Mean;
  end;
  if MaxValue(Data[0]) = 0.0 then
    raise EStatsError.Create('GuerreroLambda: no group varies');
  Result := Minimize(@GuerreroLoss, Data, Low, High);
end;

{ ---- Spectrum ---- }

{ In place, the length a power of 2 }
procedure FftPower2(var Re, Im: TDoubleArray);
var
  N, I, J, Half, Step, K, Bit: Integer;
  Cosines, Sines: TDoubleArray;
  Wr, Wi, Tr, Ti: Double;
begin
  N := Length(Re);
  { swap each value with the one at the mirrored bits of its place }
  J := 0;
  for I := 1 to N - 1 do
  begin
    Bit := N shr 1;
    while (J and Bit) <> 0 do
    begin
      J := J xor Bit;
      Bit := Bit shr 1;
    end;
    J := J or Bit;
    if I < J then
    begin
      Tr := Re[I];
      Re[I] := Re[J];
      Re[J] := Tr;
      Ti := Im[I];
      Im[I] := Im[J];
      Im[J] := Ti;
    end;
  end;
  { the angles are needed again and again }
  Cosines := Filled(N div 2, 0.0);
  Sines := Filled(N div 2, 0.0);
  for I := 0 to N div 2 - 1 do
  begin
    Cosines[I] := System.Cos(2.0 * System.Pi * I / N);
    Sines[I] := -System.Sin(2.0 * System.Pi * I / N);
  end;
  { join transforms of the length Half to twice that length }
  Half := 1;
  while Half < N do
  begin
    Step := N div (2 * Half);
    I := 0;
    while I < N do
    begin
      for K := 0 to Half - 1 do
      begin
        { the turn for this place, then a sum and a difference }
        Wr := Cosines[K * Step];
        Wi := Sines[K * Step];
        J := I + K + Half;
        Tr := Re[J] * Wr - Im[J] * Wi;
        Ti := Re[J] * Wi + Im[J] * Wr;
        Re[J] := Re[I + K] - Tr;
        Im[J] := Im[I + K] - Ti;
        Re[I + K] := Re[I + K] + Tr;
        Im[I + K] := Im[I + K] + Ti;
      end;
      Inc(I, 2 * Half);
    end;
    Half := Half * 2;
  end;
end;

{ |DFT(X)|^2 for a length of any kind, by Bluestein's convolution }
function SquaredDft(const X: TDoubleArray): TDoubleArray;
var
  N, M, I: Integer;
  Cosines, Sines, Ar, Ai, Br, Bi: TDoubleArray;
  Angle, T: Double;
begin
  N := Length(X);
  M := 1;
  { long enough for the convolution without wrapping around }
  while M < 2 * N do
    M := M * 2;
  Cosines := Filled(N, 0.0);
  Sines := Filled(N, 0.0);
  Ar := Filled(M, 0.0);
  Ai := Filled(M, 0.0);
  Br := Filled(M, 0.0);
  Bi := Filled(M, 0.0);
  for I := 0 to N - 1 do
  begin
    { i^2 modulo 2n keeps the angle small }
    Angle := System.Pi * ((Int64(I) * I) mod (2 * Int64(N))) / N;
    Cosines[I] := System.Cos(Angle);
    Sines[I] := System.Sin(Angle);
    { the series times a chirp, whose frequency rises evenly }
    Ar[I] := X[I] * Cosines[I];
    Ai[I] := -X[I] * Sines[I];
    Br[I] := Cosines[I];
    Bi[I] := Sines[I];
    { the chirp is the same in both directions of time }
    if I > 0 then
    begin
      Br[M - I] := Cosines[I];
      Bi[M - I] := Sines[I];
    end;
  end;
  FftPower2(Ar, Ai);
  FftPower2(Br, Bi);
  { the product of the transforms is the transform of the convolution }
  for I := 0 to M - 1 do
  begin
    T := Ar[I] * Br[I] - Ai[I] * Bi[I];
    { the conjugate, so that a forward transform inverts }
    Ai[I] := -(Ar[I] * Bi[I] + Ai[I] * Br[I]);
    Ar[I] := T;
  end;
  FftPower2(Ar, Ai);
  { the last factor of Bluestein has the length 1 }
  Result := Filled(N, 0.0);
  for I := 0 to N - 1 do
    { M, because the inverse transform has no factor of its own }
    Result[I] := Sqr(Ar[I] / M) + Sqr(Ai[I] / M);
end;

procedure Periodogram(const X: TDoubleArray; out Freqs, Power: TDoubleArray;
  SampleRate: Double);
  { entry point }
var
  D, Squares: TDoubleArray;
  Mean: Double;
  I, N: Integer;
begin
  CheckSeries(X, 1, 'Periodogram');
  if not (SampleRate > 0.0) then
    raise EStatsError.Create('the sample rate must be positive');
  N := Length(X);
  { without the mean, which would hide everything else at frequency 0 }
  Mean := StatsModels.StatsMean(X);
  D := Filled(N, 0.0);
  for I := 0 to N - 1 do
    D[I] := X[I] - Mean;
  Squares := SquaredDft(D);
  Freqs := Filled(N div 2 + 1, 0.0);
  Power := Filled(N div 2 + 1, 0.0);
  for I := 0 to N div 2 do
  begin
    Freqs[I] := I * SampleRate / N;
    Power[I] := Squares[I] / (SampleRate * N);
    { the negative frequencies, which 0 and the highest one lack }
    if (I > 0) and (2 * I <> N) then
      Power[I] := 2.0 * Power[I];
  end;
end;

function SpectralEntropy(const X: TDoubleArray; Normalize: Boolean): Double;
  { entry point }
var
  Freqs, Power: TDoubleArray;
  Total, P: Double;
  I: Integer;
begin
  CheckVaries(X, 2, 'SpectralEntropy');
  Periodogram(X, Freqs, Power);
  Total := Sum(Power);
  Result := 0.0;
  for I := 0 to High(Power) do
  begin
    { the share of each frequency in the power }
    P := Power[I] / Total;
    if P > 0.0 then
      Result := Result - P * System.Ln(P);
  end;
  { divided by the entropy of white noise }
  if Normalize then
    Result := Result / System.Ln(Length(Power));
end;

end.
