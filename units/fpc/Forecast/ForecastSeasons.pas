unit ForecastSeasons;

{ ForecastSeasons - forecasts from the parts of a series, and with waves.

  Three tools of "Modern Time Series Forecasting with Python":

    MstlForecast       splits off one or more seasons with MSTL, forecasts
                       the rest with a model that knows no season, and
                       repeats the last seasons (chapter 4)
    FftForecast        continues the strongest waves of the series, found by
                       a Fourier transform (chapter 4)
    FourierDecompose   trend by LOESS, seasons as sums of a few waves
                       (chapter 3). Unlike the averages of STL it needs few
                       cycles of a long season and gives smooth ones.

  MstlForecast gives the numbers of the model MSTL of statsforecast 2.1.1.
  The other two are written after the book, whose own code differs in
  details.

  Differences from the book:
    - FourierDecompose fits all seasons at the same time by least squares.
    - The seasons are given by their length in steps, not by names of parts
      of a date.

  Goldens: src/forecastmore_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  PyTypes, Forecast, StatsTime;

type
  TDoubleArray = Forecast.TDoubleArray;

  { The model for the series without its seasons }
  TTrendMethod = (tmEts, tmArima, tmTheta, tmHolt, tmNaive);

{ MSTL(season_length=Periods, trend_forecaster=) }
function MstlForecast(const Y: TDoubleArray;
  const Periods: array of Integer; Horizon: Integer;
  Trend: TTrendMethod = tmEts; Level: Double = cDefaultLevel): TForecast;

{ Takes off a straight line if Detrend, keeps the Waves strongest
  frequencies and continues them. The result has only Mean. }
function FftForecast(const Y: TDoubleArray; Horizon: Integer;
  Waves: Integer = 10; Detrend: Boolean = True): TForecast;

{ One season for each period, with Orders waves each. Frac is the share of
  the series that LOESS looks at for a value of the trend; it should span at
  least the longest season. }
function FourierDecompose(const Y: TDoubleArray;
  const Periods: array of Double; const Orders: array of Integer;
  Frac: Double = 0.3): TDecomposition;

implementation

uses
  Math, StatsModels, ForecastEts, ForecastArima, ForecastTheta;

function MstlForecast(const Y: TDoubleArray;
  const Periods: array of Integer; Horizon: Integer; Trend: TTrendMethod;
  Level: Double): TForecast;  { entry point }
var
  Parts: TDecomposition;
  Options: TStlOptions;
  Rest: TDoubleArray;
  Season: Double;
  I, S: Integer;
begin
  Forecast.CheckHorizon(Horizon);
  Forecast.CheckSeries(Y, 4, 'MstlForecast');
  if Length(Periods) = 0 then
    raise EForecastError.Create('MstlForecast needs at least one period');
  for I := 0 to High(Periods) do
    if (Periods[I] < 2) or (2 * Periods[I] > Length(Y)) then
      raise EForecastError.Create('a period must be at least 2, and the ' +
        'series twice as long');
  Options := StatsTime.StlOptions(Periods[0]);
  Options.SeasonalDeg := 0;
  Parts := StatsTime.Mstl(Y, Periods, [], Options);
  Rest := nil;
  SetLength(Rest, Length(Y));
  for I := 0 to High(Y) do
    Rest[I] := Parts.Trend[I] + Parts.Resid[I];
  case Trend of
    tmEts:
      Result := ForecastEts.EtsForecast(ForecastEts.EtsFit(Rest, 1, 'ZZN'),
        Horizon, Level);
    tmArima:
      Result := ForecastArima.ArimaForecast(ForecastArima.AutoArima(Rest,
        ForecastArima.AutoArimaOptions(1)), Horizon, Level);
    tmTheta:
      Result := ForecastTheta.ThetaForecast(ForecastTheta.ThetaFit(Rest),
        Horizon, Level);
    tmHolt:
      Result := ForecastEts.EtsForecast(ForecastEts.Holt(Rest), Horizon,
        Level);
  else
    Result := Forecast.Naive(Rest, Horizon, Level);
  end;
  for I := 0 to Horizon - 1 do
  begin
    Season := 0.0;
    for S := 0 to High(Parts.Seasonal) do
      Season := Season + Parts.Seasonal[S][Length(Y) - Parts.Periods[S] +
        I mod Parts.Periods[S]];
    Result.Mean[I] := Result.Mean[I] + Season;
    if Result.Lower <> nil then
    begin
      Result.Lower[I] := Result.Lower[I] + Season;
      Result.Upper[I] := Result.Upper[I] + Season;
    end;
  end;
end;

function FftForecast(const Y: TDoubleArray; Horizon, Waves: Integer;
  Detrend: Boolean): TForecast;  { entry point }
var
  Rest, Real, Imaginary, Power, Mean: TDoubleArray;
  Order: TIntArray;
  Line: TStatsMatrix;
  Coef: TDoubleArray;
  Angle, Weight, StepCos, StepSin, C, S, Held: Double;
  N, I, K, W, Rank: Integer;
begin
  Forecast.CheckHorizon(Horizon);
  Forecast.CheckSeries(Y, 4, 'FftForecast');
  if Waves < 1 then
    raise EForecastError.Create('Waves must be at least 1');
  N := Length(Y);
  Rest := Copy(Y);
  Coef := TDoubleArray.Create(0.0, 0.0);
  if Detrend then
  begin
    Line := nil;
    SetLength(Line, 2, N);
    for I := 0 to N - 1 do
    begin
      Line[0][I] := 1.0;
      Line[1][I] := I;
    end;
    Coef := StatsModels.LeastSquares(Y, Line, Rank);
    for I := 0 to N - 1 do
      Rest[I] := Y[I] - Coef[0] - Coef[1] * I;
  end;
  { The transform, one frequency after the other: turning the wave by a
    constant angle for each step }
  Real := nil;
  Imaginary := nil;
  Power := nil;
  SetLength(Real, N div 2 + 1);
  SetLength(Imaginary, N div 2 + 1);
  SetLength(Power, N div 2 + 1);
  for K := 0 to N div 2 do
  begin
    Angle := 2.0 * Pi * K / N;
    StepCos := Cos(Angle);
    StepSin := Sin(Angle);
    C := 1.0;
    S := 0.0;
    for I := 0 to N - 1 do
    begin
      Real[K] := Real[K] + Rest[I] * C;
      Imaginary[K] := Imaginary[K] - Rest[I] * S;
      if I and 255 = 255 then
      begin
        { against the rounding that adds up }
        C := Cos(Angle * (I + 1));
        S := Sin(Angle * (I + 1));
        Continue;
      end;
      Held := C * StepCos - S * StepSin;
      S := S * StepCos + C * StepSin;
      C := Held;
    end;
    Power[K] := -(Sqr(Real[K]) + Sqr(Imaginary[K]));
  end;
  Order := StatsModels.StatsArgSort(Power);
  Mean := nil;
  SetLength(Mean, Horizon);
  for I := 0 to Horizon - 1 do
  begin
    Mean[I] := Coef[0] + Coef[1] * (N + I);
    for W := 0 to Math.Min(Waves, Length(Order)) - 1 do
    begin
      K := Order[W];
      { each frequency but the first, and the last of an even count, stands
        for two }
      Weight := 2.0;
      if (K = 0) or (2 * K = N) then
        Weight := 1.0;
      Angle := 2.0 * Pi * K * I / N;
      Mean[I] := Mean[I] + Weight / N * (Real[K] * Cos(Angle) -
        Imaginary[K] * Sin(Angle));
    end;
  end;
  Result := Forecast.MakeForecast(Mean, nil, 0.0);
end;

function FourierDecompose(const Y: TDoubleArray;
  const Periods: array of Double; const Orders: array of Integer;
  Frac: Double): TDecomposition;  { entry point }
var
  Time, Rest, Coef: TDoubleArray;
  Terms, X: TStatsMatrix;
  Mean: Double;
  I, J, S, First, Rank: Integer;
begin
  Forecast.CheckSeries(Y, 4, 'FourierDecompose');
  if (Length(Periods) = 0) or (Length(Orders) <> Length(Periods)) then
    raise EForecastError.Create('FourierDecompose needs one order per ' +
      'period');
  Time := nil;
  SetLength(Time, Length(Y));
  for I := 0 to High(Y) do
    Time[I] := I;
  Result := Default(TDecomposition);
  Result.Observed := Copy(Y);
  Result.Trend := StatsTime.Lowess(Y, Time, Frac);
  Rest := nil;
  SetLength(Rest, Length(Y));
  for I := 0 to High(Y) do
    Rest[I] := Y[I] - Result.Trend[I];
  X := nil;
  SetLength(Result.Periods, Length(Periods));
  for S := 0 to High(Periods) do
  begin
    if not (Periods[S] >= 2.0) or (Orders[S] < 1) or
      (2.0 * Orders[S] > Periods[S]) then
      raise EForecastError.Create('a period must be at least 2, and it ' +
        'can have at most half as many waves');
    Result.Periods[S] := Round(Periods[S]);
    Terms := StatsTime.FourierTerms(Length(Y), Periods[S], Orders[S]);
    First := Length(X);
    SetLength(X, First + Length(Terms));
    for J := 0 to High(Terms) do
      X[First + J] := Terms[J];
  end;
  if Length(X) >= Length(Y) then
    raise EForecastError.Create('there are more waves than values');
  Coef := StatsModels.LeastSquares(Rest, X, Rank);
  SetLength(Result.Seasonal, Length(Periods), Length(Y));
  First := 0;
  for S := 0 to High(Periods) do
  begin
    for J := First to First + 2 * Orders[S] - 1 do
      for I := 0 to High(Y) do
        Result.Seasonal[S][I] := Result.Seasonal[S][I] + Coef[J] * X[J][I];
    First := First + 2 * Orders[S];
    { a season adds up to nothing: its mean belongs to the trend }
    Mean := StatsModels.StatsMean(Result.Seasonal[S]);
    for I := 0 to High(Y) do
    begin
      Result.Seasonal[S][I] := Result.Seasonal[S][I] - Mean;
      Result.Trend[I] := Result.Trend[I] + Mean;
      Rest[I] := Rest[I] - Result.Seasonal[S][I] - Mean;
    end;
  end;
  Result.Resid := Rest;
  SetLength(Result.Weights, Length(Y));
  for I := 0 to High(Y) do
    Result.Weights[I] := 1.0;
end;

end.
