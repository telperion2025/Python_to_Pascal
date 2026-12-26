unit ForecastEts;

{ ForecastEts - exponential smoothing: simple, Holt, Holt-Winters, and
  AutoETS, which chooses among all of them.

  A model has three letters, as in statsforecast: the error is A (additive)
  or M (multiplicative), the trend N (none) or A, the season N, A or M.
  Z lets the corrected information criterion (AICc) choose. A trend may
  also be damped.

    M := ForecastEts.EtsFit(Sales, 12);              AutoETS
    M := ForecastEts.HoltWinters(Sales, 12);         additive
    F := ForecastEts.EtsForecast(M, 24);

  Translated from statsforecast 2.1.1 (python/statsforecast/ets.py,
  src/ets.cpp and src/ses.cpp, Nixtla). License: Apache-2.0, see
  LICENSE-statsforecast.txt; the changes are listed in NOTICE.md.

  As there, the parameters are found by at most 1000 steps of a simplex
  method that stops early, so they are close to the best ones but not
  exact, and a model that EtsFit tries narrows the limits of beta and gamma
  for those it tries after it.

  Differences from Python:
    - A damped trend adds slope * (phi + phi^2 + ... + phi^h) to the
      level, as the model says. statsforecast 2.1.1 adds slope *
      (phi + phi + phi^2 + ... + phi^(h-1)).
    - The standard errors of all models come from the variance of the
      forecast that follows from the model. statsforecast 2.1.1 differs
      for models with a season beyond the first period, and for MAA: there
      it uses the number of periods in the whole horizon for every step,
      multiplies alpha by beta, and keeps the first step's mean for the
      multiplicative season. A simulation agrees with the results here
      (src/forecast_goldens.py).
    - Standard errors that are too large for a number are infinite.
    - A constant series gives its value with a standard error of 0.
    - Only the likelihood is a criterion, and parameters cannot be fixed.

  Not here: a multiplicative trend, which statsforecast leaves out of
  AutoETS too, other distributions than the normal one, simulation and
  conformal intervals.

  Goldens: src/forecast_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  Forecast;

type
  TDoubleArray = Forecast.TDoubleArray;

  TEtsDamping = (edAuto, edDamped, edNotDamped);
  TEtsPart = (epNone, epAdditive, epMultiplicative);

  TEtsModel = record
    Method: string;              { such as 'ETS(A,Ad,M)' }
    Error, Trend, Season: TEtsPart;
    Damped: Boolean;
    Period: Integer;             { 1 without a season }
    Alpha, Beta, Gamma, Phi: Double;  { NaN when not in the model }
    { After the last value. Seasonal[0] is the newest, so the next step
      has Seasonal[Period - 1]. }
    Level, Slope: Double;
    Seasonal: TDoubleArray;
    LogLik, Aic, Aicc, Bic: Double;
    Sigma2: Double;              { variance of the errors }
    ParamCount: Integer;
    Fitted: TDoubleArray;        { one step ahead }
    Resid: TDoubleArray;         { of the model: relative with error M }
  end;

  { Simple exponential smoothing without a likelihood }
  TSesModel = record
    Alpha, Level, Sigma: Double;
    Fitted: TDoubleArray;        { the first is NaN }
  end;

{ AutoETS(season_length=Period, model=, damped=).fit(Y) }
function EtsFit(const Y: TDoubleArray; Period: Integer;
  const Model: string = 'ZZZ'; Damping: TEtsDamping = edAuto): TEtsModel;
{ Holt(error_type=).fit(Y): a trend, damped if that is better }
function Holt(const Y: TDoubleArray; const ErrorType: string = 'A'):
  TEtsModel;
{ HoltWinters(season_length=, error_type=).fit(Y); the season is of the
  same type as the error }
function HoltWinters(const Y: TDoubleArray; Period: Integer;
  const ErrorType: string = 'A'): TEtsModel;
{ .predict(h=Horizon, level=[Level]); Level 0 leaves the limits out }
function EtsForecast(const Model: TEtsModel; Horizon: Integer;
  Level: Double = cDefaultLevel): TForecast;

{ SimpleExponentialSmoothing(alpha=).fit(Y) }
function SesFit(const Y: TDoubleArray; Alpha: Double): TSesModel; overload;
{ SimpleExponentialSmoothingOptimized().fit(Y): the alpha between 0.01 and
  0.99 with the smallest squared errors }
function SesFit(const Y: TDoubleArray): TSesModel; overload;
function SesForecast(const Model: TSesModel; Horizon: Integer;
  Level: Double = cDefaultLevel): TForecast;

implementation

uses
  Math, SysUtils, MathX, StatsModels, StatsTime, ForecastOptim;

const
  { Stand-ins for division by a number close to 0 }
  cSmall = 1e-10;
  cHuge = 1e10;
  { The bounds within which the parameters are sought }
  cLowest = 0.0001;              { of alpha, beta and gamma }
  cHighest = 0.9999;
  cPhiLow = 0.8;
  cPhiHigh = 0.98;
  { With these masked a search may try parameters that lead to infinity; it
    sees a bad result there, not an exception }
  cAllExceptions = [exInvalidOp, exDenormalized, exZeroDivide, exOverflow,
    exUnderflow, exPrecision];

type
  { The highest beta and gamma }
  TBounds = record
    Beta, Gamma: Double;
  end;

  { One model while its parameters are sought. The unknowns are Alpha,
    Beta, Gamma and Phi, as far as the model has them, then the level, the
    slope and the seasonal values but the last. }
  TEtsSearch = class
  private
    FY: TDoubleArray;
    FError, FTrend, FSeason: TEtsPart;
    FDamped: Boolean;
    FPeriod: Integer;
    { the seasonal values, a ring that starts at FNewest }
    FRing: TDoubleArray;
    FNewest: Integer;
    FAlpha, FBeta, FGamma, FPhi: Double;
    FLevel, FSlope: Double;
    FErrors, FFitted: TDoubleArray;
    FKeep: Boolean;
    procedure TakeParams(const X: TDoubleArray);
    function Run: Double;
    function Objective(const X: TDoubleArray): Double;
  public
    { The model; False when the series is too short for it }
    function Fit(const Y: TDoubleArray; var Bounds: TBounds;
      out Model: TEtsModel): Boolean;
  end;

procedure TEtsSearch.TakeParams(const X: TDoubleArray);
var
  J, K: Integer;
  Sum: Double;

  { The unknowns lie in X one after the other; which there are depends on the
    model }
  function Next: Double;
  begin
    Result := X[J];
    Inc(J);
  end;

begin
  { What the model does not have gets the value that has no effect }
  J := 0;
  FAlpha := Next;
  FBeta := 0.0;
  FGamma := 0.0;
  FPhi := 1.0;
  if FTrend <> epNone then
    FBeta := Next;
  if FSeason <> epNone then
    FGamma := Next;
  if FDamped then
    FPhi := Next;
  FLevel := Next;
  FSlope := 0.0;
  if FTrend <> epNone then
    FSlope := Next;
  { The ring starts anew for each run }
  FNewest := 0;
  if FSeason = epNone then
    Exit;
  { the last one makes the sum 0 or, if multiplicative, the period }
  Sum := 0.0;
  for K := 0 to FPeriod - 2 do
  begin
    FRing[K] := Next;
    Sum := Sum + FRing[K];
  end;
  FRing[FPeriod - 1] := -Sum;
  if FSeason = epMultiplicative then
    FRing[FPeriod - 1] := FPeriod - Sum;
end;

{ Smooths the series; -2 times the logarithm of the likelihood, without
  its constant }
function TEtsSearch.Run: Double;
var
  I, Oldest, N: Integer;
  Before, Growth, Season, P, T, F, E, Sum, SumLog: Double;
begin
  N := Length(FY);
  Sum := 0.0;
  SumLog := 0.0;
  Season := 0.0;
  Oldest := 0;
  for I := 0 to N - 1 do
  begin
    { one step ahead }
    Growth := FPhi * FSlope;
    { The level so far plus the damped slope is the forecast without the
      season }
    Before := FLevel + Growth;
    F := Before;
    if FSeason <> epNone then
    begin
      { The seasonal value of the same time one cycle ago is the oldest one.
        It stands before the newest in the ring. }
      Oldest := FNewest - 1;
      if Oldest < 0 then
        Oldest := FPeriod - 1;
      Season := FRing[Oldest];
      if FSeason = epAdditive then
        F := F + Season
      else
        F := F * Season;
    end;
    { The error in the unit of the series }
    E := FY[I] - F;
    { Here as a part of the forecast; the likelihood then has the logarithm of
      each forecast, too }
    if FError = epMultiplicative then
    begin
      if System.Abs(F) < cSmall then
        E := E / (F + cSmall)
      else
        E := E / F;
      if F <> 0.0 then
        SumLog := SumLog + System.Ln(System.Abs(F))
      else
        SumLog := SumLog + System.Ln(1e-8);
    end;
    Sum := Sum + E * E;
    { The search needs the sum only; the single errors are kept in the last
      run }
    if FKeep then
    begin
      FErrors[I] := E;
      FFitted[I] := F;
    end;

    { the new level, slope and season }
    P := FY[I];
    if FSeason = epAdditive then
      P := P - Season
    { The value without its season; a divisor of 0 gives a number too large to
      win }
    else if FSeason = epMultiplicative then
      if System.Abs(Season) < cSmall then
        P := cHuge
      else
        P := P / Season;
    { The level before this step }
    T := FLevel;
    FLevel := Before + FAlpha * (P - Before);
    { Beta is that of the state equations, where it belongs to the error and
      not to the change of the level; so it is divided by Alpha here }
    if FTrend <> epNone then
      FSlope := Growth + (FBeta / FAlpha) * (FLevel - T - Growth);
    if FSeason <> epNone then
    { What the season would have been, given the level, and a step towards
      that }
    begin
      if FSeason = epAdditive then
        T := FY[I] - Before
      else if System.Abs(Before) < cSmall then
        T := cHuge
      else
        T := FY[I] / Before;
      FRing[Oldest] := Season + FGamma * (T - Season);
      { The new seasonal value takes the place of the oldest }
      FNewest := Oldest;
    end;
  end;
  { Such parameters are no good; infinity makes the search leave them }
  if Math.IsNan(Sum) or Math.IsInfinite(Sum) or Math.IsNan(SumLog) then
    Exit(MathX.Inf);
  if Sum > 0.0 then
    { A perfect fit has no logarithm; a tiny number stands in }
    Result := N * System.Ln(Sum)
  else
    Result := N * System.Ln(1e-8);
  if FError = epMultiplicative then
    Result := Result + 2.0 * SumLog;
end;

function TEtsSearch.Objective(const X: TDoubleArray): Double;
var
  K: Integer;
begin
  TakeParams(X);
  { A factor below 0 would turn the series upside down }
  if FSeason = epMultiplicative then
    for K := 0 to FPeriod - 1 do
      if FRing[K] < 0.0 then
        Exit(MathX.Inf);
  { A bound from below, so that a perfect fit does not run away }
  Result := Math.Max(Run, -1e10);
end;

{ ---- Starting values ---- }

{ The seasonal component of a first, rough decomposition }
function RoughSeason(const Y: TDoubleArray; Period: Integer;
  Season: TEtsPart): TDoubleArray;
var
  X: TStatsMatrix = nil;
  Coefs: TDoubleArray;
  Model: TDecomposeModel;
  I, N, Rank: Integer;
  Line: Double;
begin
  N := Length(Y);
  { Long enough for the usual decomposition by moving means }
  if N >= 3 * Period then
  begin
    Model := dmAdditive;
    if Season = epMultiplicative then
      Model := dmMultiplicative;
    Exit(StatsTime.SeasonalDecompose(Y, Period, Model).Seasonal[0]);
  end;
  { too short: a line and one wave }
  SetLength(X, 4, N);
  { A line plus a cosine and a sine with the period }
  for I := 0 to N - 1 do
  begin
    X[0][I] := 1.0;
    X[1][I] := I + 1;
    X[2][I] := System.Cos(2.0 * System.Pi * (I + 1) / Period);
    X[3][I] := System.Sin(2.0 * System.Pi * (I + 1) / Period);
  end;
  { With a period of 2 the sine is 0 everywhere }
  if Period = 2 then
    SetLength(X, 3);
  Coefs := StatsModels.LeastSquares(Y, X, Rank);
  Result := nil;
  SetLength(Result, N);
  for I := 0 to N - 1 do
  begin
    { The season is what the line leaves over, as a difference or as a factor
      }
    Line := Coefs[0] + Coefs[1] * X[1][I];
    if Season = epAdditive then
      Result[I] := Y[I] - Line
    else
      Result[I] := Y[I] / Line;
  end;
end;

{ initstate: the level, the slope and the seasonal values but the last }
function InitialState(const Y: TDoubleArray; Period: Integer;
  Trend, Season: TEtsPart): TDoubleArray;
var
  Rough, Adjusted, Coefs: TDoubleArray;
  X: TStatsMatrix = nil;
  I, Count, Start, Rank: Integer;
  Sum: Double;
begin
  Result := nil;
  { Behind the level, and the slope if there is one, follow the seasonal
    values }
  Start := 1 + Ord(Trend <> epNone);
  Adjusted := Copy(Y);
  SetLength(Result, Start);
  if Season <> epNone then
  begin
    Rough := RoughSeason(Y, Period, Season);
    SetLength(Result, Start + Period - 1);
    Sum := 0.0;
    { The newest first, from the first cycle, which is the state before the
      series starts }
    for I := 1 to Period - 1 do
    begin
      Result[Start + I - 1] := Rough[Period - I];
      { Not too close to 0 or below it }
      if Season = epMultiplicative then
        Result[Start + I - 1] := Math.Max(Rough[Period - I], 1e-2);
      Sum := Sum + Result[Start + I - 1];
    end;
    { All factors together, with the one left out, must add up to the period,
      so that one stays above 0 }
    if (Season = epMultiplicative) and (Sum > Period) then
      for I := Start to High(Result) do
        Result[I] := Result[I] / (Sum + 1e-2 * (Period - 1));
    { The series without its season, to find level and slope from }
    for I := 0 to High(Y) do
      if Season = epAdditive then
        Adjusted[I] := Y[I] - Rough[I]
      else
        Adjusted[I] := Y[I] / Math.Max(Rough[I], 1e-2);
  end
  else
    Period := 1;
  { The start of the series only: two cycles or ten values }
  Count := Math.Min(Math.Max(10, 2 * Period), Length(Y));
  SetLength(Adjusted, Count);
  if Trend = epNone then
  begin
    { Without a trend the level is the mean }
    Result[0] := StatsModels.StatsMean(Adjusted);
    Exit;
  end;
  { With one, a line through these values: the level is its value at the time
    0 }
  SetLength(X, 2, Count);
  for I := 0 to Count - 1 do
  begin
    X[0][I] := 1.0;
    X[1][I] := I + 1;
  end;
  Coefs := StatsModels.LeastSquares(Adjusted, X, Rank);
  Result[0] := Coefs[0];
  Result[1] := Coefs[1];
  { a first forecast of 0 does not suit multiplicative errors }
  if System.Abs(Coefs[0] + Coefs[1]) < 1e-8 then
  begin
    Result[0] := Coefs[0] * (1.0 + 1e-3);
    Result[1] := Coefs[1] * (1.0 - 1e-3);
  end;
end;

{ ---- One model ---- }

procedure SetCriteria(var Model: TEtsModel; Lik: Double; N: Integer);
var
  K: Integer;
begin
  { Each parameter must earn its place by a better fit }
  K := Model.ParamCount;
  { The likelihood came as -2 times its logarithm }
  Model.LogLik := -0.5 * Lik;
  Model.Aic := Lik + 2.0 * K;
  Model.Bic := Lik + System.Ln(N) * K;
  { AICc is stricter than AIC for short series, and not defined for very short
    ones }
  if N - K - 1 <> 0 then
    Model.Aicc := Model.Aic + 2.0 * K * (K + 1) / (N - K - 1)
  else
    Model.Aicc := MathX.Inf;
end;

function NameOfModel(const Model: TEtsModel): string;
const
  cLetters: array[TEtsPart] of string = ('N', 'A', 'M');
begin
  Result := 'ETS(' + cLetters[Model.Error] + ',' + cLetters[Model.Trend];
  if Model.Damped then
    Result := Result + 'd';
  Result := Result + ',' + cLetters[Model.Season] + ')';
end;

function TEtsSearch.Fit(const Y: TDoubleArray; var Bounds: TBounds;
  out Model: TEtsModel): Boolean;
var
  Start, Low, High, State: TDoubleArray;
  Best: TMinimum;
  Alpha, Beta, Gamma, Lik, Sum: Double;
  I: Integer;

  procedure Add(Value, Least, Most: Double);
  var
    K: Integer;
  begin
    { Each unknown has a starting value and two bounds }
    K := Length(Start);
    SetLength(Start, K + 1);
    SetLength(Low, K + 1);
    SetLength(High, K + 1);
    Start[K] := Value;
    Low[K] := Least;
    High[K] := Most;
  end;

begin
  Model := Default(TEtsModel);
  FY := Y;
  if FSeason = epNone then
    FPeriod := 1;
  Start := nil;
  Low := nil;
  High := nil;
  { initparam }
  { The start for Alpha is small for long periods, where each value says less
    about the level }
  Alpha := cLowest + 0.2 * (cHighest - cLowest) / FPeriod;
  Add(Alpha, cLowest, cHighest);
  if FTrend <> epNone then
  { Beta must stay below Alpha and Gamma below 1 - Alpha. The bounds stay for
    the models that are tried after this one, as in statsforecast. }
  begin
    Bounds.Beta := Math.Min(Bounds.Beta, Alpha);
    Beta := cLowest + 0.1 * (Bounds.Beta - cLowest);
    Add(Beta, cLowest, Bounds.Beta);
  end;
  if FSeason <> epNone then
  begin
    Bounds.Gamma := Math.Min(Bounds.Gamma, 1.0 - Alpha);
    Gamma := cLowest + 0.05 * (Bounds.Gamma - cLowest);
    Add(Gamma, cLowest, Bounds.Gamma);
  end;
  if FDamped then
    Add(cPhiLow + 0.99 * (cPhiHigh - cPhiLow), cPhiLow, cPhiHigh);
  State := InitialState(Y, FPeriod, FTrend, FSeason);
  { Level, slope and seasonal values may have any size }
  for I := 0 to System.High(State) do
    Add(State[I], -MathX.Inf, MathX.Inf);
  { As many unknowns as values can not be fitted }
  if Length(Start) >= Length(Y) - 1 then
    Exit(False);

  SetLength(FRing, FPeriod);
  FKeep := False;
  Best := ForecastOptim.NelderMead(@Objective, Start, Low, High);
  FKeep := True;
  FErrors := nil;
  FFitted := nil;
  SetLength(FErrors, Length(Y));
  SetLength(FFitted, Length(Y));
  { Once more with the best parameters, to keep errors and fitted values }
  TakeParams(Best.X);
  Lik := Run;
  if Math.IsInfinite(Lik) then
    Exit(False);

  Model.Error := FError;
  Model.Trend := FTrend;
  Model.Season := FSeason;
  Model.Damped := FDamped;
  Model.Method := NameOfModel(Model);
  Model.Period := FPeriod;
  Model.Alpha := FAlpha;
  { NaN shows that the model has no such parameter }
  Model.Beta := MathX.NaN;
  Model.Gamma := MathX.NaN;
  Model.Phi := MathX.NaN;
  if FTrend <> epNone then
    Model.Beta := FBeta;
  if FSeason <> epNone then
    Model.Gamma := FGamma;
  if FDamped then
    Model.Phi := FPhi;
  Model.Level := FLevel;
  Model.Slope := FSlope;
  if FSeason <> epNone then
  begin
    SetLength(Model.Seasonal, FPeriod);
    { The ring from the newest value on, so that the forecasts need no FNewest
      }
    for I := 0 to FPeriod - 1 do
      Model.Seasonal[I] := FRing[(FNewest + I) mod FPeriod];
  end;
  Model.Fitted := FFitted;
  Model.Resid := FErrors;
  { One more for the variance of the errors }
  Model.ParamCount := Length(Start) + 1;
  SetCriteria(Model, Lik, Length(Y));
  Sum := 0.0;
  for I := 0 to System.High(FErrors) do
    Sum := Sum + Sqr(FErrors[I]);
  { The variance of the errors, for which each parameter costs a value }
  I := Length(Y) - Model.ParamCount - 1;
  if I <= 0 then
    Model.Sigma2 := MathX.Inf
  else
    Model.Sigma2 := Sum / I;
  Result := True;
end;

{ ---- ets_f ---- }

{ The value of the series, with errors of 0. The criteria say nothing here. }
function ConstantModel(const Y: TDoubleArray): TEtsModel;
var
  I: Integer;
begin
  Result := Default(TEtsModel);
  Result.Error := epAdditive;
  Result.Method := NameOfModel(Result);
  Result.Period := 1;
  Result.Alpha := cHighest;
  Result.Beta := MathX.NaN;
  Result.Gamma := MathX.NaN;
  Result.Phi := MathX.NaN;
  Result.Level := Y[0];
  Result.ParamCount := 3;
  Result.Fitted := Copy(Y);
  SetLength(Result.Resid, Length(Y));
  for I := 0 to High(Y) do
    Result.Resid[I] := 0.0;
  Result.LogLik := MathX.NaN;
  Result.Aic := MathX.NaN;
  Result.Aicc := MathX.NaN;
  Result.Bic := MathX.NaN;
end;

{ The letters of a model; N and Z both give epNone here, the caller tells them
  apart }
function PartOf(Letter: Char; const Allowed: string): TEtsPart;
begin
  if Pos(Letter, Allowed) = 0 then
    raise EForecastError.CreateFmt('''%s'' is not one of %s here',
      [Letter, Allowed]);
  case Letter of
    'A': Result := epAdditive;
    'M': Result := epMultiplicative;
  else
    Result := epNone;
  end;
end;

{ Tries the allowed models in the order of statsforecast }
function BestModel(const Y: TDoubleArray; Period: Integer;
  const Model: string; Damping: TEtsDamping; Positive: Boolean): TEtsModel;
var
  Search: TEtsSearch;
  Bounds: TBounds;
  Error, Trend, Season: TEtsPart;
  Damped, Found: Boolean;
  Trial: TEtsModel;

  function Wanted(Index: Integer; Part: TEtsPart): Boolean;
  const
    cLetters: array[TEtsPart] of Char = ('N', 'A', 'M');
  begin
    Result := (Model[Index] = 'Z') or (Model[Index] = cLetters[Part]);
  end;

begin
  { The bounds are shared by all trials and only get narrower }
  Bounds.Beta := cHighest;
  Bounds.Gamma := cHighest;
  Found := False;
  Result := Default(TEtsModel);
  for Error := epAdditive to epMultiplicative do
    for Trend := epNone to epAdditive do
      for Season := epNone to epMultiplicative do
        for Damped := True downto False do
        begin
          { Leaves out what was not asked for and what makes no sense: damping
            without a trend, additive errors with a season of factors, factors
            in a series that is not above 0, a season without a period }
          if not (Wanted(1, Error) and Wanted(2, Trend) and
            Wanted(3, Season)) or (Damped and (Trend = epNone)) or
            (Damped and (Damping = edNotDamped)) or
            (not Damped and (Damping = edDamped)) or
            ((Error = epAdditive) and (Season = epMultiplicative)) or
            (not Positive and ((Error = epMultiplicative) or
              (Season = epMultiplicative))) or
            ((Season <> epNone) and (Period = 1)) then
            Continue;
          Search := TEtsSearch.Create;
          try
            Search.FError := Error;
            Search.FTrend := Trend;
            Search.FSeason := Season;
            Search.FDamped := Damped;
            Search.FPeriod := Period;
            { The lowest AICc wins }
            if Search.Fit(Y, Bounds, Trial) and
              not Math.IsInfinite(Trial.Aicc) and
              (not Found or (Trial.Aicc < Result.Aicc)) then
            begin
              Result := Trial;
              Found := True;
            end;
          finally
            Search.Free;
          end;
        end;
  if not Found then
    raise EForecastError.Create('no model fits; the series may be too ' +
      'short');
end;

function EtsFit(const Y: TDoubleArray; Period: Integer;
  const Model: string; Damping: TEtsDamping): TEtsModel;
  { entry point }
var
  Letters: string;
  Mask: TFPUExceptionMask;
  Positive: Boolean;
  I, Least: Integer;
begin
  Forecast.CheckSeries(Y, 1, 'EtsFit');
  if Length(Model) <> 3 then
    raise EForecastError.Create('a model has three letters, such as ZZZ');
  if Period < 1 then
    raise EForecastError.Create('the period must be at least 1');
  { A copy, as the season may be crossed out below }
  Letters := Model;
  { These calls are there to check the letters }
  PartOf(Letters[1], 'AMZ');
  PartOf(Letters[2], 'NAZ');
  if (PartOf(Letters[3], 'NAMZ') <> epNone) and (Period = 1) then
    raise EForecastError.Create('a season needs a period above 1');
  if (Letters[1] = 'A') and (Letters[3] = 'M') then
    raise EForecastError.Create('additive errors do not go with a ' +
      'multiplicative season');
  if (Letters[2] = 'N') and (Damping = edDamped) then
    raise EForecastError.Create('only a trend can be damped');
  if Forecast.IsConstantSeries(Y) then
    Exit(ConstantModel(Y));
  { Not even one full cycle, so there is no season to be seen }
  if Length(Y) <= Period then
    Letters[3] := 'N';
  Positive := True;
  for I := 0 to High(Y) do
    Positive := Positive and (Y[I] > 0.0);
  if not Positive and ((Letters[1] = 'M') or (Letters[3] = 'M')) then
    raise EForecastError.Create('a multiplicative model needs values ' +
      'above zero');
  { How many values the unknowns of the model take }
  Least := 7 + 2 * Ord(Letters[2] = 'A') + 2 * Ord(Letters[3] in ['A', 'M']) +
    Ord(Damping = edDamped);
  if Length(Y) < Least then
    raise EForecastError.CreateFmt('this model needs at least %d values',
      [Least]);
  { See cAllExceptions; the old state comes back in any case }
  Mask := Math.SetExceptionMask(cAllExceptions);
  try
    Result := BestModel(Y, Period, Letters, Damping, Positive);
  finally
    Math.ClearExceptions(False);
    Math.SetExceptionMask(Mask);
  end;
end;

function Holt(const Y: TDoubleArray; const ErrorType: string): TEtsModel;
begin
  { AAN or MAN, with or without damping }
  Result := EtsFit(Y, 1, ErrorType + 'AN');
end;

function HoltWinters(const Y: TDoubleArray; Period: Integer;
  const ErrorType: string): TEtsModel;
begin
  { AAA or MAM }
  Result := EtsFit(Y, Period, ErrorType + 'A' + ErrorType);
end;

{ ---- Forecasts ---- }

type
  TPair = array[0..1] of Double;
  TBlock = array[0..1] of TPair;
  TBlocks = array of array of TBlock;

{ Matrices of 2 by 2, for level and slope }
function Multiply(const A, B: TBlock): TBlock;
var
  I, J: Integer;
begin
  for I := 0 to 1 do
    for J := 0 to 1 do
      Result[I][J] := A[I][0] * B[0][J] + A[I][1] * B[1][J];
end;

{ The transposed matrix }
function Turned(const A: TBlock): TBlock;
var
  I, J: Integer;
begin
  for I := 0 to 1 do
    for J := 0 to 1 do
      Result[I][J] := A[J][I];
end;

function Scaled(const A: TBlock; Factor: Double): TBlock;
var
  I, J: Integer;
begin
  for I := 0 to 1 do
    for J := 0 to 1 do
      Result[I][J] := Factor * A[I][J];
end;

function Sum(const A, B: TBlock): TBlock;
var
  I, J: Integer;
begin
  for I := 0 to 1 do
    for J := 0 to 1 do
      Result[I][J] := A[I][J] + B[I][J];
end;

{ The variances for errors and season that are both multiplicative (class 3
  of Hyndman and others, 2008). The state is the product of the level and
  the slope with each seasonal value, M[season]. With an error E one step
  takes it to (F0 + F1 E + F2 E^2) M, which gives a recursion for its mean
  and its covariance V, here in blocks for each pair of seasonal values. }
function SeasonalVariances(const Model: TEtsModel; Horizon: Integer):
  TDoubleArray;
var
  F, G: TBlock;
  Move: array[0..2] of array[Boolean] of TBlock;
  V: TBlocks = nil;
  W: TBlocks = nil;
  M: array of TPair = nil;
  N: array of TPair = nil;
  Last, S, T, H, I, FromS, FromT: Integer;
  Mean, S2, Phi, Beta: Double;
  B, Outer: TBlock;

  { Move[A] X Move[B]' }
  function Moved(A, C: Integer; const X: TBlock): TBlock;
  begin
    { S = 0 and T = 0 pick the matrices for the season that the step has just
      passed }
    Result := Multiply(Multiply(Move[A][S = 0], X), Turned(Move[C][T = 0]));
  end;

begin
  S2 := Model.Sigma2;
  Phi := 1.0;
  Beta := 0.0;
  if Model.Trend <> epNone then
    Beta := Model.Beta;
  if Model.Damped then
    Phi := Model.Phi;
  { F moves the state one step on: the level grows by the damped slope, which
    shrinks }
  F[0][0] := 1.0;
  F[0][1] := Phi;
  F[1][0] := 0.0;
  F[1][1] := Phi;
  { G is what an error adds: to the level by Alpha and to the slope by Beta }
  G[0][0] := Model.Alpha;
  G[0][1] := Model.Alpha * Phi;
  G[1][0] := Beta;
  G[1][1] := Beta * Phi;
  { True is for the season that the step has just passed }
  { Move[K] belongs to the error to the power K }
  Move[0][False] := F;
  Move[0][True] := F;
  Move[1][False] := G;
  Move[1][True] := Sum(G, Scaled(F, Model.Gamma));
  Move[2][False] := Scaled(G, 0.0);
  Move[2][True] := Scaled(G, Model.Gamma);

  Last := Model.Period - 1;
  { At the start the state is known exactly, so V is 0 and M is the state
    itself }
  SetLength(V, Last + 1, Last + 1);
  SetLength(W, Last + 1, Last + 1);
  SetLength(M, Last + 1);
  SetLength(N, Last + 1);
  for S := 0 to Last do
  begin
    M[S][0] := Model.Level * Model.Seasonal[S];
    M[S][1] := Model.Slope * Model.Seasonal[S];
  end;
  Result := nil;
  SetLength(Result, Horizon);
  for H := 0 to Horizon - 1 do
  begin
    { The season whose turn it is stands last. Its mean is the forecast, and
      from V follows the variance. }
    Mean := M[Last][0] + Phi * M[Last][1];
    B := V[Last][Last];
    Result[H] := (1.0 + S2) * (B[0][0] + Phi * (B[0][1] + B[1][0]) +
      Phi * Phi * B[1][1]) + S2 * Mean * Mean;
    { The last step needs no state after it }
    if H = Horizon - 1 then
      Break;
    for S := 0 to Last do
    begin
      { The seasons move on by one place in each step }
      FromS := (S + Last) mod (Last + 1);
      for T := 0 to Last do
      begin
        FromT := (T + Last) mod (Last + 1);
        B := V[FromS][FromT];
        { The products of the two means: the errors act on the mean of the
          state, not on its variance only }
        for I := 0 to 1 do
        begin
          Outer[I][0] := M[FromS][I] * M[FromT][0];
          Outer[I][1] := M[FromS][I] * M[FromT][1];
        end;
        { First the variance that was there, then what the error of this step
          adds, sorted by the powers of the error. E has the variance S2, and
          its fourth power the mean 3 S2 ^ 2. }
        W[S][T] := Moved(0, 0, B);
        W[S][T] := Sum(W[S][T], Scaled(Moved(1, 1, Sum(B, Outer)), S2));
        if S = 0 then
          W[S][T] := Sum(W[S][T], Scaled(Moved(2, 0, B), S2));
        if T = 0 then
          W[S][T] := Sum(W[S][T], Scaled(Moved(0, 2, B), S2));
        if (S = 0) and (T = 0) then
          W[S][T] := Sum(W[S][T], Scaled(Moved(2, 2,
            Sum(Scaled(B, 3.0), Scaled(Outer, 2.0))), S2 * S2));
      end;
      { The mean of the new state; the square of the error has the mean S2 }
      for I := 0 to 1 do
        N[S][I] := (Move[0][S = 0][I][0] + S2 * Move[2][S = 0][I][0]) *
          M[FromS][0] + (Move[0][S = 0][I][1] +
          S2 * Move[2][S = 0][I][1]) * M[FromS][1];
    end;
    { Only now take the new state over, as all of the old one was needed until
      here }
    for S := 0 to Last do
    begin
      M[S] := N[S];
      for T := 0 to Last do
        V[S][T] := W[S][T];
    end;
  end;
end;

{ The variances of all other models. An error E changes the forecast J
  steps later by Weight[J] E, times the forecast if it is multiplicative. }
function OtherVariances(const Model: TEtsModel; const Mean: TDoubleArray):
  TDoubleArray;
var
  Weight: TDoubleArray = nil;
  Theta: TDoubleArray = nil;
  H, J: Integer;
  Phi, Power, Growth, Sum: Double;
begin
  SetLength(Weight, Length(Mean));
  Phi := 1.0;
  if Model.Damped then
    Phi := Model.Phi;
  Power := 1.0;
  { Growth is the sum of the damped slopes: how much a change of the slope has
    added up to after J steps }
  Growth := 0.0;
  for J := 1 to High(Weight) do
  begin
    { An error stays in the level by Alpha, in the slope by Beta for each
      step, and in the season by Gamma whenever that comes round }
    Weight[J] := Model.Alpha;
    if Model.Trend <> epNone then
    begin
      Power := Power * Phi;
      Growth := Growth + Power;
      Weight[J] := Weight[J] + Model.Beta * Growth;
    end;
    if (Model.Season <> epNone) and (J mod Model.Period = 0) then
      Weight[J] := Weight[J] + Model.Gamma;
  end;
  Result := nil;
  SetLength(Result, Length(Mean));
  SetLength(Theta, Length(Mean));
  Sum := 1.0;
  { Additive errors: the squares of the weights of all errors before the step
    add up }
  for H := 0 to High(Mean) do
    if Model.Error = epAdditive then
    begin
      if H > 0 then
        Sum := Sum + Sqr(Weight[H]);
      Result[H] := Model.Sigma2 * Sum;
    end
    else
    begin
      { Multiplicative ones: each error also has the size of the forecast at
        its time, so the sum runs over the expected squares, Theta, of the
        earlier steps }
      Sum := 0.0;
      for J := 1 to H do
        Sum := Sum + Sqr(Weight[J]) * Theta[H - J];
      Theta[H] := Sqr(Mean[H]) + Model.Sigma2 * Sum;
      Result[H] := Model.Sigma2 * (Theta[H] + Sum);
    end;
end;

function EtsForecast(const Model: TEtsModel; Horizon: Integer;
  Level: Double): TForecast;
  { entry point }
var
  Mean: TDoubleArray = nil;
  Spread: TDoubleArray;
  Mask: TFPUExceptionMask;
  I: Integer;
  Phi, Power, Growth, Season: Double;
begin
  Forecast.CheckHorizon(Horizon);
  SetLength(Mean, Horizon);
  Phi := 1.0;
  if Model.Damped then
    Phi := Model.Phi;
  Power := 1.0;
  Growth := 0.0;
  for I := 0 to Horizon - 1 do
  begin
    { A damped slope adds less with every step }
    Power := Power * Phi;
    Growth := Growth + Power;
    { The states after the last value, moved on without further errors }
    Mean[I] := Model.Level + Growth * Model.Slope;
    if Model.Season = epNone then
      Continue;
    { The newest value stands first, so the cycle runs backwards through the
      list }
    Season := Model.Seasonal[Model.Period - 1 - I mod Model.Period];
    if Model.Season = epAdditive then
      Mean[I] := Mean[I] + Season
    else
      Mean[I] := Mean[I] * Season;
  end;
  { the variances of a model with large multiplicative errors can grow
    beyond every number }
  Mask := Math.SetExceptionMask(cAllExceptions);
  try
    if Model.Season = epMultiplicative then
      Spread := SeasonalVariances(Model, Horizon)
    else
      Spread := OtherVariances(Model, Mean);
    for I := 0 to Horizon - 1 do
      { The sum of infinite parts of different sign; what is certain is that
        it is too large }
      if Math.IsNan(Spread[I]) then
        Spread[I] := MathX.Inf
      else
        Spread[I] := System.Sqrt(Spread[I]);
  finally
    Math.ClearExceptions(False);
    Math.SetExceptionMask(Mask);
  end;
  Result := Forecast.MakeForecast(Mean, Spread, Level);
end;

{ ---- Simple exponential smoothing ---- }

{ The level after the last value and the sum of squared errors }
function Smooth(const Y: TDoubleArray; Alpha: Double; out Squares: Double;
  Fitted: PDouble = nil): Double;
var
  I: Integer;
begin
  Squares := 0.0;
  { The first value is the first level, and so it has no error }
  Result := Y[0];
  for I := 1 to High(Y) do
  begin
    { The forecast of each value is the level before it. The pointer moves
      first, as value 0 has none. }
    if Fitted <> nil then
    begin
      Inc(Fitted);
      Fitted^ := Result;
    end;
    Squares := Squares + Sqr(Y[I] - Result);
    Result := Alpha * Y[I] + (1.0 - Alpha) * Result;
  end;
end;

function SesFit(const Y: TDoubleArray; Alpha: Double): TSesModel;
  { entry point }
var
  Squares: Double;
begin
  Forecast.CheckSeries(Y, 1, 'SesFit');
  if Math.IsNan(Alpha) or (Alpha < 0.0) or (Alpha > 1.0) then
    raise EForecastError.Create('alpha must lie between 0 and 1');
  Result.Alpha := Alpha;
  Result.Fitted := nil;
  SetLength(Result.Fitted, Length(Y));
  { Nothing comes before the first value }
  Result.Fitted[0] := MathX.NaN;
  Result.Level := Smooth(Y, Alpha, Squares, @Result.Fitted[0]);
  Result.Sigma := 0.0;
  if Length(Y) > 1 then
    { The mean squared error one step ahead }
    Result.Sigma := System.Sqrt(Squares / (Length(Y) - 1));
end;

function SesFit(const Y: TDoubleArray): TSesModel;
  { entry point }
var
  A, B, C, D, FC, FD, Golden: Double;
begin
  Forecast.CheckSeries(Y, 1, 'SesFit');
  { golden section }
  { The range is divided so that one of the two inner points can be used again
    after each step }
  Golden := (System.Sqrt(5.0) + 1.0) / 2.0;
  A := 0.01;
  B := 0.99;
  C := B - (B - A) / Golden;
  D := A + (B - A) / Golden;
  Smooth(Y, C, FC);
  Smooth(Y, D, FD);
  while (B - A >= 1e-12) and (FC <> FD) do
    { The lower sum tells which end to give up }
    if FC < FD then
    begin
      B := D;
      D := C;
      FD := FC;
      C := B - (B - A) / Golden;
      Smooth(Y, C, FC);
    end
    else
    begin
      A := C;
      C := D;
      FC := FD;
      D := A + (B - A) / Golden;
      Smooth(Y, D, FD);
    end;
  Result := SesFit(Y, (A + B) / 2.0);
end;

function SesForecast(const Model: TSesModel; Horizon: Integer;
  Level: Double): TForecast;
  { entry point }
var
  Mean: TDoubleArray = nil;
  StdErr: TDoubleArray = nil;
  I: Integer;
begin
  Forecast.CheckHorizon(Horizon);
  SetLength(Mean, Horizon);
  SetLength(StdErr, Horizon);
  for I := 0 to Horizon - 1 do
  begin
    Mean[I] := Model.Level;
    { The errors of all steps before add up, each weakened by Alpha }
    StdErr[I] := Model.Sigma * System.Sqrt(1.0 + I * Sqr(Model.Alpha));
  end;
  Result := Forecast.MakeForecast(Mean, StdErr, Level);
end;

end.
