unit ForecastTbats;

{ ForecastTbats - forecasts for series with several or long seasons.

  TBATS stands for its parts: trigonometric seasons, the transformation of
  Box and Cox, ARMA errors, trend and season. Each season is a sum of a few
  sine waves that may change slowly, so a period of hundreds of values, or
  one that is not a whole number, is no problem. It is one of the baselines
  of "Modern Time Series Forecasting with Python" (chapter 4):

    Model := ForecastTbats.TbatsFit(Use, [48, 336]);
    F := ForecastTbats.TbatsForecast(Model, 96);

  Like AutoTBATS of statsforecast, TbatsFit chooses the number of waves by
  regression, tries the models with and without the transformation, trend,
  damping and ARMA errors, and keeps the one with the lowest AIC (De Livera,
  Hyndman and Snyder, 2011).

  Translated from: statsforecast 2.1.1 (python/statsforecast/tbats.py,
  src/tbats.cpp), Apache-2.0, see LICENSE-statsforecast.txt.

  Differences from statsforecast:
    - The equations are computed term by term instead of with matrices,
      which gives the same numbers in less time.
    - The first values of a series that are missing are not skipped: a
      missing value raises an error.
    - When the search with ARMA errors ends at a worse place than the one
      without them, it starts again from there. Python keeps the model
      without ARMA errors.

  Not here: BATS, the older form without waves.

  Goldens: src/forecastmore_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  PyTypes, Forecast;

type
  TDoubleArray = Forecast.TDoubleArray;
  TIntArray = PyTypes.TIntArray;

  { No, yes, or what the AIC prefers }
  TChoice = (chNo, chYes, chAuto);

  TTbatsOptions = record
    BoxCox: TChoice;           { not possible if a value is not above 0 }
    LowestLambda, HighestLambda: Double;
    Trend: TChoice;
    Damping: TChoice;          { of the trend }
    ArmaErrors: Boolean;       { try them; kept if the AIC is lower }
  end;

  TTbatsModel = record
    { The parts }
    UsesBoxCox, HasTrend, IsDamped: Boolean;
    Periods: TDoubleArray;
    Waves: TIntArray;          { how many each season has }
    Lambda, Alpha, Beta, Phi: Double;
    { One for each season }
    Gamma1, Gamma2: TDoubleArray;
    Ar, Ma: TDoubleArray;
    Aic, Sigma2: Double;       { of the transformed series }
    { After the last value: level, slope, waves, ARMA }
    State: TDoubleArray;
    Fitted, Resid: TDoubleArray;
  end;

function TbatsOptions: TTbatsOptions;
{ AutoTBATS(season_length=Periods).fit(Y) }
function TbatsFit(const Y: TDoubleArray; const Periods: array of Double):
  TTbatsModel; overload;
function TbatsFit(const Y: TDoubleArray; const Periods: array of Double;
  const Options: TTbatsOptions): TTbatsModel; overload;
{ With the transformation, the forecast is the middle of the distribution
  (its median), and StdErr belongs to the transformed values }
function TbatsForecast(const Model: TTbatsModel; Horizon: Integer;
  Level: Double = cDefaultLevel): TForecast;
{ The way in which R prints them, such as 'TBATS(0.4, (2,1), 0.98, <12,4>)':
  Lambda, ARMA orders, damping (- for no trend), seasons with their waves }
function TbatsName(const Model: TTbatsModel): string;

implementation

uses
  SysUtils, Math, MathX, StatsModels, StatsTime, ForecastOptim,
  ForecastArima;

const
  cForbidden = 1e20;

type
  TMatrix = array of TDoubleArray;

  { The size of the parts of the state, and the angles of the waves }
  TLayout = record
    Trend: Integer;            { 0 or 1 }
    Waves: Integer;            { of all seasons }
    Ar, Ma: Integer;
    Size: Integer;
    Cosines, Sines: TDoubleArray;
    Season: TIntArray;         { of each wave }
    { The places in the state }
    First, Second: TIntArray;  { the two halves of each wave }
    ArAt, MaAt: Integer;
  end;

  TParameters = record
    Lambda, Alpha, Beta, Phi: Double;
    Gamma1, Gamma2, Ar, Ma: TDoubleArray;
  end;

{ ---- The transformation, also for negative values ---- }

function Transformed(X, Lambda: Double): Double;
begin
  if Lambda = 0.0 then
  begin
    if X <= 0.0 then
      Exit(MathX.NaN);
    Exit(Ln(X));
  end;
  Result := Math.Power(Abs(X), Lambda);
  if X < 0.0 then
    Result := -Result;
  Result := (Result - 1.0) / Lambda;
end;

function TransformedBack(X, Lambda: Double): Double;
begin
  if Lambda = 0.0 then
    Exit(Exp(Math.Min(700.0, X)));
  Result := Lambda * X + 1.0;
  if Result < 0.0 then
    Result := -Math.Power(-Result, 1.0 / Lambda)
  else if Result > 0.0 then
    Result := Math.Power(Result, 1.0 / Lambda);
end;

{ ---- Eigenvalues ---- }

{ The largest absolute value of an eigenvalue. A is lost. Elementary
  similarity transformations to Hessenberg form, then the QR algorithm with
  double shifts (after Martin, Peters and Wilkinson, 1970). }
function SpectralRadius(var A: TMatrix): Double;
var
  N, M, I, J, K, L, Low, Last, Tries: Integer;
  X, Y, Z, W, P, Q, R, S, T, Norm, U, V: Double;

  procedure Found(Real, Imaginary: Double);
  begin
    Result := Math.Max(Result, Sqrt(Sqr(Real) + Sqr(Imaginary)));
  end;

begin
  Result := 0.0;
  N := Length(A);
  { to Hessenberg form }
  for M := 1 to N - 2 do
  begin
    X := 0.0;
    I := M;
    for J := M to N - 1 do
      if Abs(A[J][M - 1]) > Abs(X) then
      begin
        X := A[J][M - 1];
        I := J;
      end;
    if I <> M then
    begin
      for J := M - 1 to N - 1 do
      begin
        Y := A[I][J];
        A[I][J] := A[M][J];
        A[M][J] := Y;
      end;
      for J := 0 to N - 1 do
      begin
        Y := A[J][I];
        A[J][I] := A[J][M];
        A[J][M] := Y;
      end;
    end;
    if X <> 0.0 then
      for I := M + 1 to N - 1 do
      begin
        Y := A[I][M - 1];
        if Y = 0.0 then
          Continue;
        Y := Y / X;
        A[I][M - 1] := 0.0;
        for J := M to N - 1 do
          A[I][J] := A[I][J] - Y * A[M][J];
        for J := 0 to N - 1 do
          A[J][M] := A[J][M] + Y * A[J][I];
      end;
  end;
  Norm := 0.0;
  for I := 0 to N - 1 do
    for J := Math.Max(I - 1, 0) to N - 1 do
      Norm := Norm + Abs(A[I][J]);
  Last := N - 1;
  T := 0.0;
  while Last >= 0 do
  begin
    Tries := 0;
    repeat
      Low := Last;
      while Low >= 1 do
      begin
        S := Abs(A[Low - 1][Low - 1]) + Abs(A[Low][Low]);
        if S = 0.0 then
          S := Norm;
        if Abs(A[Low][Low - 1]) <= 1e-16 * S then
        begin
          A[Low][Low - 1] := 0.0;
          Break;
        end;
        Dec(Low);
      end;
      X := A[Last][Last];
      if Low = Last then
      begin
        Found(X + T, 0.0);
        Dec(Last);
        Break;
      end;
      Y := A[Last - 1][Last - 1];
      W := A[Last][Last - 1] * A[Last - 1][Last];
      if Low = Last - 1 then
      begin
        P := 0.5 * (Y - X);
        Q := P * P + W;
        Z := Sqrt(Abs(Q));
        X := X + T;
        if Q >= 0.0 then
        begin
          if P < 0.0 then
            Z := P - Z
          else
            Z := P + Z;
          Found(X + Z, 0.0);
          if Z <> 0.0 then
            Found(X - W / Z, 0.0);
        end
        else
          Found(X + P, Z);
        Dec(Last, 2);
        Break;
      end;
      if Tries >= 60 then
        Exit(MathX.Inf);
      if (Tries = 10) or (Tries = 20) then
      begin
        T := T + X;
        for I := 0 to Last do
          A[I][I] := A[I][I] - X;
        S := Abs(A[Last][Last - 1]) + Abs(A[Last - 1][Last - 2]);
        X := 0.75 * S;
        Y := X;
        W := -0.4375 * S * S;
      end;
      Inc(Tries);
      M := Last - 2;
      P := 0.0;
      Q := 0.0;
      R := 0.0;
      while M >= Low do
      begin
        Z := A[M][M];
        R := X - Z;
        S := Y - Z;
        P := (R * S - W) / A[M + 1][M] + A[M][M + 1];
        Q := A[M + 1][M + 1] - Z - R - S;
        R := A[M + 2][M + 1];
        S := Abs(P) + Abs(Q) + Abs(R);
        P := P / S;
        Q := Q / S;
        R := R / S;
        if M = Low then
          Break;
        U := Abs(A[M][M - 1]) * (Abs(Q) + Abs(R));
        V := Abs(P) * (Abs(A[M - 1][M - 1]) + Abs(Z) +
          Abs(A[M + 1][M + 1]));
        if U <= 1e-16 * V then
          Break;
        Dec(M);
      end;
      for I := M + 2 to Last do
      begin
        A[I][I - 2] := 0.0;
        if I > M + 2 then
          A[I][I - 3] := 0.0;
      end;
      for K := M to Last - 1 do
      begin
        if K <> M then
        begin
          P := A[K][K - 1];
          Q := A[K + 1][K - 1];
          R := 0.0;
          if K <> Last - 1 then
            R := A[K + 2][K - 1];
          X := Abs(P) + Abs(Q) + Abs(R);
          if X = 0.0 then
            Continue;
          P := P / X;
          Q := Q / X;
          R := R / X;
        end;
        S := Sqrt(P * P + Q * Q + R * R);
        if P < 0.0 then
          S := -S;
        if S = 0.0 then
          Continue;
        if K = M then
        begin
          if Low <> M then
            A[K][K - 1] := -A[K][K - 1];
        end
        else
          A[K][K - 1] := -S * X;
        P := P + S;
        X := P / S;
        Y := Q / S;
        Z := R / S;
        Q := Q / P;
        R := R / P;
        for J := K to Last do
        begin
          P := A[K][J] + Q * A[K + 1][J];
          if K <> Last - 1 then
          begin
            P := P + R * A[K + 2][J];
            A[K + 2][J] := A[K + 2][J] - P * Z;
          end;
          A[K + 1][J] := A[K + 1][J] - P * Y;
          A[K][J] := A[K][J] - P * X;
        end;
        L := Math.Min(Last, K + 3);
        for I := Low to L do
        begin
          P := X * A[I][K] + Y * A[I][K + 1];
          if K <> Last - 1 then
          begin
            P := P + Z * A[I][K + 2];
            A[I][K + 2] := A[I][K + 2] - P * R;
          end;
          A[I][K + 1] := A[I][K + 1] - P * Q;
          A[I][K] := A[I][K] - P;
        end;
      end;
    until False;
  end;
end;

{ Does 1 + C[0] x + C[1] x^2 ... have a root within the circle of 1.01? }
function RootTooNear(const C: TDoubleArray; Sign: Double): Boolean;
var
  Companion: TMatrix;
  Used, I: Integer;
begin
  Used := Length(C);
  while (Used > 0) and not (Abs(C[Used - 1]) > 1e-8) do
    Dec(Used);
  if Used = 0 then
    Exit(False);
  Companion := nil;
  SetLength(Companion, Used, Used);
  for I := 0 to Used - 1 do
  begin
    Companion[0][I] := -Sign * C[I];
    if I > 0 then
      Companion[I][I - 1] := 1.0;
  end;
  { its eigenvalues are the inverse roots }
  Result := SpectralRadius(Companion) > 1.0 / 1.01;
end;

{ ---- The model ---- }

function MakeLayout(const Periods: TDoubleArray; const Waves: TIntArray;
  Trend: Boolean; ArCount, MaCount: Integer): TLayout;
var
  S, J, W, Place: Integer;
begin
  Result := Default(TLayout);
  Result.Trend := Ord(Trend);
  for S := 0 to High(Waves) do
    Result.Waves := Result.Waves + Waves[S];
  SetLength(Result.Cosines, Result.Waves);
  SetLength(Result.Sines, Result.Waves);
  SetLength(Result.Season, Result.Waves);
  SetLength(Result.First, Result.Waves);
  SetLength(Result.Second, Result.Waves);
  W := 0;
  Place := 1 + Result.Trend;
  for S := 0 to High(Waves) do
  begin
    for J := 0 to Waves[S] - 1 do
    begin
      Result.Cosines[W] := Cos(2.0 * Pi * (J + 1) / Periods[S]);
      Result.Sines[W] := Sin(2.0 * Pi * (J + 1) / Periods[S]);
      Result.Season[W] := S;
      Result.First[W] := Place + J;
      Result.Second[W] := Place + Waves[S] + J;
      Inc(W);
    end;
    Place := Place + 2 * Waves[S];
  end;
  Result.Ar := ArCount;
  Result.Ma := MaCount;
  Result.ArAt := Place;
  Result.MaAt := Place + ArCount;
  Result.Size := Place + ArCount + MaCount;
end;

{ The forecast of the next value, of which Noise comes from the errors
  before }
function NextValue(const L: TLayout; const P: TParameters;
  const X: TDoubleArray; out Noise: Double): Double;
var
  I: Integer;
begin
  Result := X[0];
  if L.Trend = 1 then
    Result := Result + P.Phi * X[1];
  for I := 0 to L.Waves - 1 do
    Result := Result + X[L.First[I]];
  Noise := 0.0;
  for I := 0 to L.Ar - 1 do
    Noise := Noise + P.Ar[I] * X[L.ArAt + I];
  for I := 0 to L.Ma - 1 do
    Noise := Noise + P.Ma[I] * X[L.MaAt + I];
  Result := Result + Noise;
end;

{ The state after a value that was Error above its forecast }
procedure Advance(const L: TLayout; const P: TParameters;
  var X: TDoubleArray; Noise, Error: Double);
var
  Shock, A, B: Double;
  I: Integer;
begin
  Shock := Noise + Error;
  if L.Trend = 1 then
  begin
    X[0] := X[0] + P.Phi * X[1];
    X[1] := P.Phi * X[1] + P.Beta * Shock;
  end;
  X[0] := X[0] + P.Alpha * Shock;
  for I := 0 to L.Waves - 1 do
  begin
    A := X[L.First[I]];
    B := X[L.Second[I]];
    X[L.First[I]] := L.Cosines[I] * A + L.Sines[I] * B +
      P.Gamma1[L.Season[I]] * Shock;
    X[L.Second[I]] := L.Cosines[I] * B - L.Sines[I] * A +
      P.Gamma2[L.Season[I]] * Shock;
  end;
  for I := L.Ar - 1 downto 1 do
    X[L.ArAt + I] := X[L.ArAt + I - 1];
  if L.Ar > 0 then
    X[L.ArAt] := Shock;
  for I := L.Ma - 1 downto 1 do
    X[L.MaAt + I] := X[L.MaAt + I - 1];
  if L.Ma > 0 then
    X[L.MaAt] := Error;
end;

{ The errors for the series; X goes from the first state to the last }
function ErrorsOf(const L: TLayout; const P: TParameters;
  const Y: TDoubleArray; var X: TDoubleArray): TDoubleArray;
var
  Noise: Double;
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Y));
  for I := 0 to High(Y) do
  begin
    Result[I] := Y[I] - NextValue(L, P, X, Noise);
    Advance(L, P, X, Noise, Result[I]);
  end;
end;

{ Row times D, the matrix that takes a state to the next if the value is
  known }
function TimesD(const L: TLayout; const P: TParameters;
  const Row: TDoubleArray): TDoubleArray;
var
  Shock, Total: Double;
  I: Integer;
begin
  Result := nil;
  SetLength(Result, L.Size);
  { what a shock of 1, and an error of 1, does to the result }
  Shock := P.Alpha * Row[0];
  if L.Trend = 1 then
    Shock := Shock + P.Beta * Row[1];
  for I := 0 to L.Waves - 1 do
    Shock := Shock + P.Gamma1[L.Season[I]] * Row[L.First[I]] +
      P.Gamma2[L.Season[I]] * Row[L.Second[I]];
  if L.Ar > 0 then
    Shock := Shock + Row[L.ArAt];
  Total := Shock;
  if L.Ma > 0 then
    Total := Total + Row[L.MaAt];
  Result[0] := Row[0] - Total;
  if L.Trend = 1 then
    Result[1] := P.Phi * (Row[0] + Row[1] - Total);
  for I := 0 to L.Waves - 1 do
  begin
    Result[L.First[I]] := L.Cosines[I] * Row[L.First[I]] -
      L.Sines[I] * Row[L.Second[I]] - Total;
    Result[L.Second[I]] := L.Sines[I] * Row[L.First[I]] +
      L.Cosines[I] * Row[L.Second[I]];
  end;
  for I := 0 to L.Ar - 1 do
  begin
    Result[L.ArAt + I] := (Shock - Total) * P.Ar[I];
    if I < L.Ar - 1 then
      Result[L.ArAt + I] := Result[L.ArAt + I] + Row[L.ArAt + I + 1];
  end;
  for I := 0 to L.Ma - 1 do
  begin
    Result[L.MaAt + I] := (Shock - Total) * P.Ma[I];
    if I < L.Ma - 1 then
      Result[L.MaAt + I] := Result[L.MaAt + I] + Row[L.MaAt + I + 1];
  end;
end;

function Admissible(const L: TLayout; const P: TParameters): Boolean;
var
  D: TMatrix;
  Unit_: TDoubleArray;
  I: Integer;
begin
  Result := False;
  if (L.Trend = 1) and ((P.Phi < 0.8) or (P.Phi > 1.0)) then
    Exit;
  if RootTooNear(P.Ar, -1.0) or RootTooNear(P.Ma, 1.0) then
    Exit;
  D := nil;
  SetLength(D, L.Size);
  for I := 0 to L.Size - 1 do
  begin
    Unit_ := nil;
    SetLength(Unit_, L.Size);
    Unit_[I] := 1.0;
    D[I] := TimesD(L, P, Unit_);
  end;
  Result := SpectralRadius(D) < 1.01;
end;

{ ---- Fitting ---- }

type
  TTbatsSearch = class
  private
    FY, FTransformed: TDoubleArray;
    FLogSum: Double;
    FLayout: TLayout;
    FBoxCox, FDamped: Boolean;
    FLowest, FHighest: Double;
    FSeasons: Integer;
    FStart: TDoubleArray;      { the first state, in the units of Y }
    FScale: TDoubleArray;
    function Unpack(const X: TDoubleArray): TParameters;
    function StartState(Lambda: Double; out X: TDoubleArray): Boolean;
    function Objective(const X: TDoubleArray): Double;
  end;

function TTbatsSearch.Unpack(const X: TDoubleArray): TParameters;
var
  Next: Integer;

  function Take: Double;
  begin
    Result := X[Next] * FScale[Next];
    Inc(Next);
  end;

  function TakeMany(Count: Integer): TDoubleArray;
  var
    I: Integer;
  begin
    Result := nil;
    SetLength(Result, Count);
    for I := 0 to Count - 1 do
      Result[I] := Take;
  end;

begin
  Next := 0;
  Result := Default(TParameters);
  Result.Lambda := 1.0;
  if FBoxCox then
    Result.Lambda := Take;
  Result.Alpha := Take;
  if FLayout.Trend = 1 then
  begin
    Result.Beta := Take;
    Result.Phi := 1.0;
    if FDamped then
      Result.Phi := Take;
  end;
  Result.Gamma1 := TakeMany(FSeasons);
  Result.Gamma2 := TakeMany(FSeasons);
  Result.Ar := TakeMany(FLayout.Ar);
  Result.Ma := TakeMany(FLayout.Ma);
end;

function TTbatsSearch.StartState(Lambda: Double; out X: TDoubleArray):
  Boolean;
var
  I: Integer;
begin
  Result := True;
  X := Copy(FStart);
  if not FBoxCox then
    Exit;
  for I := 0 to High(X) do
  begin
    X[I] := Transformed(X[I], Lambda);
    if Math.IsNan(X[I]) then
      Exit(False);
  end;
  for I := 0 to High(FY) do
    FTransformed[I] := Transformed(FY[I], Lambda);
end;

function TTbatsSearch.Objective(const X: TDoubleArray): Double;
var
  P: TParameters;
  State: TDoubleArray;
  Error, Sum, Noise: Double;
  I: Integer;
begin
  P := Unpack(X);
  if FBoxCox and ((P.Lambda < FLowest) or (P.Lambda > FHighest)) then
    Exit(cForbidden);
  if not Admissible(FLayout, P) or not StartState(P.Lambda, State) then
    Exit(cForbidden);
  Sum := 0.0;
  for I := 0 to High(FTransformed) do
  begin
    Error := FTransformed[I] - NextValue(FLayout, P, State, Noise);
    Sum := Sum + Error * Error;
    if not (Sum < 1e200) then
      Exit(cForbidden);
    Advance(FLayout, P, State, Noise, Error);
  end;
  Result := Length(FY) * Ln(Math.Max(Sum, 1e-300));
  if FBoxCox then
    Result := Result - 2.0 * (P.Lambda - 1.0) * FLogSum;
end;

{ The number of sine waves that a season needs. Z loses the season. }
function CountWaves(var Z: TDoubleArray; Period: Double): Integer;
var
  X, Used: TStatsMatrix;
  Rest, Coef, Best: TDoubleArray;
  Sum, Aic, BestAic, Residual: Double;
  Window, Most, H, I, J, Rank, Failures: Integer;
begin
  Window := Trunc(2.0 * Period);
  Most := Math.Min(Trunc(Period / 2.0), Length(Z));
  if Most = 0 then
    Exit(1);
  Rest := nil;
  SetLength(Rest, Length(Z));
  Sum := 0.0;
  for I := 0 to High(Z) do
  begin
    Sum := Sum + Z[I];
    if I >= Window then
      Sum := Sum - Z[I - Window];
    Rest[I] := Z[I] - Sum / Math.Min(I + 1, Window);
  end;
  X := nil;
  SetLength(X, 2 * Most, Length(Z));
  Used := nil;
  Best := nil;
  Result := 0;
  BestAic := MathX.Inf;
  Failures := 0;
  for H := 1 to Most do
  begin
    for I := 0 to High(Z) do
    begin
      X[2 * H - 2][I] := Cos(2.0 * Pi * H * I / Period);
      X[2 * H - 1][I] := Sin(2.0 * Pi * H * I / Period);
    end;
    Aic := MathX.Inf;
    Coef := nil;
    if 2 * H < Length(Z) then
    begin
      Used := Copy(X, 0, 2 * H);
      Coef := StatsModels.LeastSquares(Rest, Used, Rank);
      if Rank = 2 * H then
      begin
        Sum := 0.0;
        for I := 0 to High(Z) do
        begin
          Residual := Rest[I];
          for J := 0 to High(Coef) do
            Residual := Residual - Coef[J] * Used[J][I];
          Sum := Sum + Residual * Residual;
        end;
        Aic := Length(Z) * Ln(Math.Max(1e-300, Sum / Length(Z))) + 4.0 * H;
      end;
    end;
    if Aic < BestAic then
    begin
      BestAic := Aic;
      Result := H;
      Best := Coef;
      Failures := 0;
    end
    else
    begin
      Inc(Failures);
      if Failures >= 2 then
        Break;
    end;
  end;
  if Result = 0 then
    Exit(1);
  for I := 0 to High(Z) do
    for J := 0 to High(Best) do
      Z[I] := Z[I] - Best[J] * X[J][I];
end;

{ The search starts at the usual values, or at those of the model From when
  it has any }
function FitOne(const Y, Periods: TDoubleArray; const Waves: TIntArray;
  BoxCox, Trend, Damped: Boolean; ArCount, MaCount: Integer;
  const Options: TTbatsOptions; const From: TTbatsModel): TTbatsModel;
var
  Search: TTbatsSearch;
  P: TParameters;
  L: TLayout;
  X, Scale, Errors, Row, State: TDoubleArray;
  Rows: TStatsMatrix;
  Best: TMinimum;
  Border: Double;
  Seen, I, J, Rank, Unknowns: Integer;
  Again: Boolean;

  procedure Add(Value, Step: Double);
  begin
    SetLength(X, Length(X) + 1);
    SetLength(Scale, Length(X));
    X[High(X)] := Value / Step;
    Scale[High(X)] := Step;
  end;

begin
  Again := Length(From.Resid) > 0;
  Search := TTbatsSearch.Create;
  try
    L := MakeLayout(Periods, Waves, Trend, ArCount, MaCount);
    Search.FY := Y;
    Search.FTransformed := Copy(Y);
    Search.FLayout := L;
    Search.FBoxCox := BoxCox;
    Search.FDamped := Damped;
    Search.FSeasons := Length(Waves);
    Search.FLowest := Options.LowestLambda;
    Search.FHighest := Options.HighestLambda;
    P := Default(TParameters);
    P.Lambda := 1.0;
    X := nil;
    Scale := nil;
    if BoxCox then
    begin
      P.Lambda := StatsTime.GuerreroLambda(Y,
        Math.Max(2, Trunc(Math.MaxValue(Periods))), Options.LowestLambda,
        Options.HighestLambda);
      if Again then
        P.Lambda := From.Lambda;
      { from the very border the search would not get away }
      Border := 6.610698e-5 * (Options.HighestLambda - Options.LowestLambda);
      P.Lambda := Math.Min(Options.HighestLambda - Border,
        Math.Max(Options.LowestLambda + Border, P.Lambda));
      for I := 0 to High(Y) do
      begin
        Search.FTransformed[I] := Transformed(Y[I], P.Lambda);
        Search.FLogSum := Search.FLogSum + Ln(Y[I]);
      end;
      Add(P.Lambda, 0.001);
    end;
    P.Alpha := 0.09;
    if Again then
      P.Alpha := From.Alpha;
    Add(P.Alpha, 0.01);
    if Trend then
    begin
      P.Beta := 0.05;
      if Again then
        P.Beta := From.Beta;
      Add(P.Beta, 0.01);
      P.Phi := 1.0;
      if Damped then
      begin
        P.Phi := 0.999;
        if Again then
          P.Phi := From.Phi;
        Add(P.Phi, 0.01);
      end;
    end;
    SetLength(P.Gamma1, Length(Waves));
    SetLength(P.Gamma2, Length(Waves));
    if Again then
    begin
      P.Gamma1 := Copy(From.Gamma1);
      P.Gamma2 := Copy(From.Gamma2);
    end;
    for I := 0 to High(Waves) do
      Add(P.Gamma1[I], 1e-5);
    for I := 0 to High(Waves) do
      Add(P.Gamma2[I], 1e-5);
    SetLength(P.Ar, ArCount);
    SetLength(P.Ma, MaCount);
    for I := 1 to ArCount + MaCount do
      Add(0.0, 0.1);

    { The first state: that with the smallest errors, by regression }
    State := nil;
    SetLength(State, L.Size);
    Errors := ErrorsOf(L, P, Search.FTransformed, State);
    Seen := L.Size - ArCount - MaCount;
    Rows := nil;
    SetLength(Rows, Seen, Length(Y));
    Row := nil;
    SetLength(Row, L.Size);
    Row[0] := 1.0;
    if Trend then
      Row[1] := P.Phi;
    for I := 0 to L.Waves - 1 do
      Row[L.First[I]] := 1.0;
    for I := 0 to High(Y) do
    begin
      if I > 0 then
        Row := TimesD(L, P, Row);
      for J := 0 to Seen - 1 do
        Rows[J][I] := Row[J];
    end;
    State := StatsModels.LeastSquares(Errors, Rows, Rank);
    SetLength(State, L.Size);
    if BoxCox then
      for I := 0 to High(State) do
        State[I] := TransformedBack(State[I], P.Lambda);
    Search.FStart := State;
    Search.FScale := Scale;

    Best := ForecastOptim.NelderMeadPlain(@Search.Objective, X, 1e-4,
      100 * Length(X) * Length(X));
    if Best.Value >= cForbidden then
      raise EForecastError.Create('TbatsFit: no model fits the series');
    P := Search.Unpack(Best.X);
    Search.StartState(P.Lambda, State);
    Errors := ErrorsOf(L, P, Search.FTransformed, State);
  finally
    Search.Free;
  end;
  Unknowns := Length(X) + L.Size;
  if BoxCox and (P.Lambda = 1.0) then
    Dec(Unknowns);
  if Trend and (Abs(P.Beta) < 1e-8) then
    Dec(Unknowns);
  if Trend and (P.Phi = 1.0) then
    Dec(Unknowns);
  Result := Default(TTbatsModel);
  Result.UsesBoxCox := BoxCox;
  Result.HasTrend := Trend;
  Result.IsDamped := Damped;
  Result.Periods := Periods;
  Result.Waves := Waves;
  Result.Lambda := P.Lambda;
  Result.Alpha := P.Alpha;
  Result.Beta := P.Beta;
  Result.Phi := P.Phi;
  Result.Gamma1 := P.Gamma1;
  Result.Gamma2 := P.Gamma2;
  Result.Ar := P.Ar;
  Result.Ma := P.Ma;
  Result.Aic := Best.Value + 2.0 * Unknowns;
  Result.State := State;
  { for now the errors of the transformed series: the ARMA search needs
    them }
  Result.Resid := Errors;
  for I := 0 to High(Errors) do
    Result.Sigma2 := Result.Sigma2 + Sqr(Errors[I]) / Length(Errors);
end;

function FitWithErrors(const Y, Periods: TDoubleArray;
  const Waves: TIntArray; BoxCox, Trend, Damped: Boolean;
  const Options: TTbatsOptions): TTbatsModel;
var
  Search: TAutoArimaOptions;
  Order: TArimaOrder;
  Second: TTbatsModel;
begin
  Result := FitOne(Y, Periods, Waves, BoxCox, Trend, Damped, 0, 0, Options,
    Default(TTbatsModel));
  if not Options.ArmaErrors or Forecast.IsConstantSeries(Result.Resid) then
    Exit;
  Search := ForecastArima.AutoArimaOptions(1);
  Search.MaxD := 0;
  Search.Approximation := Length(Y) > 150;
  Order := ForecastArima.AutoArima(Result.Resid, Search).Order;
  if (Order.P = 0) and (Order.Q = 0) then
    Exit;
  Second := FitOne(Y, Periods, Waves, BoxCox, Trend, Damped, Order.P,
    Order.Q, Options, Default(TTbatsModel));
  { Without its ARMA terms this is the first model, so that it can't fit
    worse; each term costs 4, for itself and its first state. When it does,
    the search got stuck, and starts again where the first model ended. }
  if Second.Aic > Result.Aic + 4.0 * (Order.P + Order.Q) + 0.01 then
    Second := FitOne(Y, Periods, Waves, BoxCox, Trend, Damped, Order.P,
      Order.Q, Options, Result);
  if Second.Aic < Result.Aic then
    Result := Second;
end;

function TbatsOptions: TTbatsOptions;
begin
  Result.BoxCox := chAuto;
  Result.LowestLambda := 0.0;
  Result.HighestLambda := 1.0;
  Result.Trend := chAuto;
  Result.Damping := chAuto;
  Result.ArmaErrors := True;
end;

function TbatsFit(const Y: TDoubleArray; const Periods: array of Double):
  TTbatsModel;
begin
  Result := TbatsFit(Y, Periods, TbatsOptions);
end;

function TbatsFit(const Y: TDoubleArray; const Periods: array of Double;
  const Options: TTbatsOptions): TTbatsModel;  { entry point }
var
  Sorted, Rest: TDoubleArray;
  Waves: TIntArray;
  Order: TIntArray;
  Trial: TTbatsModel;
  BoxCox: TChoice;
  UseBoxCox, UseTrend, UseDamping: Boolean;
  I, B: Integer;
  T: TChoice;
  Fitted: Double;
begin
  Forecast.CheckSeries(Y, 8, 'TbatsFit');
  if Length(Periods) = 0 then
    raise EForecastError.Create('TbatsFit needs at least one period');
  Rest := nil;
  SetLength(Rest, Length(Periods));
  for I := 0 to High(Periods) do
  begin
    if not (Periods[I] >= 2.0) or (2.0 * Periods[I] > Length(Y)) then
      raise EForecastError.Create('a period must be at least 2, and the ' +
        'series twice as long');
    Rest[I] := Periods[I];
  end;
  if (Options.Trend = chNo) and (Options.Damping = chYes) then
    raise EForecastError.Create('there is no damping without a trend');
  if Forecast.IsConstantSeries(Y) then
    raise EForecastError.Create('TbatsFit: the series is constant');
  Order := StatsModels.StatsArgSort(Rest);
  Sorted := nil;
  SetLength(Sorted, Length(Rest));
  for I := 0 to High(Order) do
    Sorted[I] := Rest[Order[I]];
  BoxCox := Options.BoxCox;
  if Math.MinValue(Y) <= 0.0 then
    BoxCox := chNo;
  Waves := nil;
  SetLength(Waves, Length(Sorted));
  Rest := Copy(Y);
  for I := 0 to High(Sorted) do
    Waves[I] := CountWaves(Rest, Sorted[I]);
  Result := Default(TTbatsModel);
  Result.Aic := MathX.Inf;
  for B := 1 downto 0 do
  begin
    UseBoxCox := B = 1;
    if (UseBoxCox and (BoxCox = chNo)) or
      (not UseBoxCox and (BoxCox = chYes)) then
      Continue;
    { damped trend, trend, neither }
    for T := chAuto downto chNo do
    begin
      UseTrend := T <> chNo;
      UseDamping := T = chAuto;
      if (UseTrend and (Options.Trend = chNo)) or
        (not UseTrend and (Options.Trend = chYes)) or
        (UseDamping and (Options.Damping = chNo)) or
        (not UseDamping and (Options.Damping = chYes)) then
        Continue;
      Trial := FitWithErrors(Y, Sorted, Waves, UseBoxCox, UseTrend,
        UseDamping, Options);
      if Trial.Aic < Result.Aic then
        Result := Trial;
    end;
  end;
  { errors and fitted values in the units of the series }
  SetLength(Result.Fitted, Length(Y));
  for I := 0 to High(Y) do
  begin
    if Result.UsesBoxCox then
      Fitted := TransformedBack(Transformed(Y[I], Result.Lambda) -
        Result.Resid[I], Result.Lambda)
    else
      Fitted := Y[I] - Result.Resid[I];
    Result.Fitted[I] := Fitted;
    Result.Resid[I] := Y[I] - Fitted;
  end;
end;

function TbatsForecast(const Model: TTbatsModel; Horizon: Integer;
  Level: Double): TForecast;  { entry point }
var
  L: TLayout;
  P: TParameters;
  X, Shock, Mean, StdErr: TDoubleArray;
  Noise, Sum: Double;
  I: Integer;
begin
  Forecast.CheckHorizon(Horizon);
  if Model.State = nil then
    raise EForecastError.Create('the model is not fitted yet');
  L := MakeLayout(Model.Periods, Model.Waves, Model.HasTrend,
    Length(Model.Ar), Length(Model.Ma));
  P.Lambda := Model.Lambda;
  P.Alpha := Model.Alpha;
  P.Beta := Model.Beta;
  P.Phi := Model.Phi;
  P.Gamma1 := Model.Gamma1;
  P.Gamma2 := Model.Gamma2;
  P.Ar := Model.Ar;
  P.Ma := Model.Ma;
  X := Copy(Model.State);
  Shock := nil;
  SetLength(Shock, L.Size);
  Mean := nil;
  StdErr := nil;
  SetLength(Mean, Horizon);
  SetLength(StdErr, Horizon);
  Sum := 1.0;
  for I := 0 to Horizon - 1 do
  begin
    Mean[I] := NextValue(L, P, X, Noise);
    Advance(L, P, X, Noise, 0.0);
    { what is left of an error of 1 at the first step }
    if I = 0 then
      Advance(L, P, Shock, 0.0, 1.0)
    else
    begin
      Sum := Sum + Sqr(NextValue(L, P, Shock, Noise));
      Advance(L, P, Shock, Noise, 0.0);
    end;
    StdErr[I] := Sqrt(Model.Sigma2 * Sum);
  end;
  Result := Forecast.MakeForecast(Mean, StdErr, Level);
  if Model.UsesBoxCox then
  begin
    for I := 0 to Horizon - 1 do
      Result.Mean[I] := TransformedBack(Result.Mean[I], Model.Lambda);
    for I := 0 to High(Result.Lower) do
    begin
      Result.Lower[I] := TransformedBack(Result.Lower[I], Model.Lambda);
      Result.Upper[I] := TransformedBack(Result.Upper[I], Model.Lambda);
    end;
  end;
end;

function TbatsName(const Model: TTbatsModel): string;
var
  Point: TFormatSettings;
  I: Integer;
begin
  Point := DefaultFormatSettings;
  Point.DecimalSeparator := '.';
  Result := Format('TBATS(%.3g, (%d,%d), ', [Model.Lambda,
    Length(Model.Ar), Length(Model.Ma)], Point);
  if Model.IsDamped then
    Result := Result + Format('%.3g', [Model.Phi], Point)
  else if Model.HasTrend then
    Result := Result + '1'
  else
    Result := Result + '-';
  Result := Result + ', ';
  for I := 0 to High(Model.Waves) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + Format('<%.6g,%d>', [Model.Periods[I],
      Model.Waves[I]], Point);
  end;
  Result := Result + ')';
end;

end.
