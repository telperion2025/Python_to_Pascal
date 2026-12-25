unit ForecastClean;

{ Outliers and long gaps, after chapters 2 and 3 of "Modern Time Series
  Forecasting with Python" (2nd edition), and series made up from parts for
  trying things out, after chapter 1. Written from the descriptions there;
  no code of the book is used.

      Odd := ForecastClean.SeasonalEsdOutliers(Y, 48, 20);
      Y := ForecastClean.SeasonalInterpolate(ForecastClean.WithoutMarked(Y,
        Odd), 336);

  A missing value is NaN. The simple ways to fill a gap (last or next
  value, straight line, nearest value, spline) are in TablesTime and
  Tables; those here follow the season, so that they can fill days.

  Differences from the book:
    - SeasonalInterpolate draws a straight line or a cubic spline through
      what is left without the season; the book hands other names to
      pandas.
    - The made-up series draw from NumpyRandom and not with the package
      timesynth, whose numbers they do not repeat.

  Goldens: src/forecasttools_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, NumpyRandom;

type
  ECleanError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;
  TMarks = array of Boolean;

  TGapLine = (glLinear, glCubicSpline);

{ ---- Outliers ---- }
{ Farther than Limit standard deviations from the mean }
function DeviationOutliers(const Y: TDoubleArray; Limit: Double = 3.0):
  TMarks;
{ Farther than Factor quartile distances outside the quartiles }
function QuartileOutliers(const Y: TDoubleArray; Factor: Double = 1.5):
  TMarks;
{ What isolation trees separate soonest, as Share of all values. Width: how
  many values in a row are looked at together }
function ForestOutliers(const Y: TDoubleArray; Share: Double = 0.01;
  Width: Integer = 1; Seed: UInt32 = 0): TMarks;
{ Generalized extreme studentized deviate test for at most MaxCount
  outliers. Robust takes median and MAD instead of mean and standard
  deviation. }
function EsdOutliers(const Y: TDoubleArray; MaxCount: Integer;
  Alpha: Double = 0.05; Robust: Boolean = False): TMarks;
{ The same without the season, found by STL, and the median (S-H-ESD) }
function SeasonalEsdOutliers(const Y: TDoubleArray; Period, MaxCount: Integer;
  Alpha: Double = 0.05; Robust: Boolean = True): TMarks;
function CountMarks(const Marks: TMarks): Integer;
{ NaN in place of the marked values, to be filled like gaps }
function WithoutMarked(const Y: TDoubleArray; const Marks: TMarks):
  TDoubleArray;

{ ---- Gaps ---- }
{ The value one Period before, itself filled if need be. A gap in the first
  period takes the first value known for that place. }
function FillFromPeriodBefore(const Y: TDoubleArray; Period: Integer):
  TDoubleArray;
{ The mean of all values at the same place of the period. For half-hours 48
  is the profile of the day and 336 one for each weekday. }
function FillFromProfile(const Y: TDoubleArray; Period: Integer):
  TDoubleArray;
{ Takes off the profile of the period, draws a line through the gaps and
  puts the profile back }
function SeasonalInterpolate(const Y: TDoubleArray; Period: Integer;
  Line: TGapLine = glLinear): TDoubleArray;

{ ---- Made-up series ---- }
{ Each has Count values; Noise is a standard deviation }
function WhiteNoise(var R: TNumpyRandom; Count: Integer; Noise: Double = 1.0):
  TDoubleArray;
{ Red noise: each value keeps the share Tau of the one before }
function RedNoise(var R: TNumpyRandom; Count: Integer; Noise: Double = 1.0;
  Tau: Double = 0.8): TDoubleArray;
{ Amplitude * sin(2 pi Frequency t) }
function SineWave(Count: Integer; Amplitude, Frequency: Double): TDoubleArray;
{ A wave whose height and pace wander }
function PseudoPeriodic(var R: TNumpyRandom; Count: Integer; Amplitude,
  Frequency, AmplitudeNoise, FrequencyNoise: Double): TDoubleArray;
{ Y[t] = sum of Params[k] * Y[t - 1 - k] + noise }
function AutoRegressive(var R: TNumpyRandom; Count: Integer;
  const Params: array of Double; Noise: Double = 1.0): TDoubleArray;

implementation

uses
  Math, MathX, StatsModels, StatsTime, MachineLearning, MlTree, Tables,
  TablesTime;

function CheckRows(const Y: TDoubleArray; const What: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  { a missing value is NaN here, so this counts the values that are there }
  for I := 0 to High(Y) do
    if not Math.IsNan(Y[I]) then
      Inc(Result);
  if Result = 0 then
    raise ECleanError.Create(What + ': the series has no values');
end;

{ The values that are there }
function Known(const Y: TDoubleArray; const What: string): TDoubleArray;
var
  I, N: Integer;
begin
  Result := nil;
  { only the known values, in their order; their places are lost }
  SetLength(Result, CheckRows(Y, What));
  N := 0;
  for I := 0 to High(Y) do
    if not Math.IsNan(Y[I]) then
    begin
      Result[N] := Y[I];
      Inc(N);
    end;
end;

function MarkOutside(const Y: TDoubleArray; Lower, Upper: Double): TMarks;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Y));
  for I := 0 to High(Y) do
    { a missing value is not marked: it is a gap and not an outlier }
    if not Math.IsNan(Y[I]) then
      Result[I] := (Y[I] < Lower) or (Y[I] > Upper);
end;

{ With N - 1 in the denominator }
function SampleDeviation(const X: TDoubleArray): Double;
var
  Mean, V: Double;
begin
  if Length(X) < 2 then
    Exit(0.0);
  Mean := StatsModels.StatsMean(X);
  Result := 0.0;
  for V in X do
    { High(X) is N - 1 }
    Result := Result + Sqr(V - Mean) / High(X);
  Result := Sqrt(Result);
end;

function DeviationOutliers(const Y: TDoubleArray; Limit: Double): TMarks;
  { entry point }
var
  Seen: TDoubleArray;
  Mean, Spread: Double;
begin
  Seen := Known(Y, 'DeviationOutliers');
  Mean := StatsModels.StatsMean(Seen);
  { this far from the mean is still normal }
  Spread := Limit * SampleDeviation(Seen);
  Result := MarkOutside(Y, Mean - Spread, Mean + Spread);
end;

function QuartileOutliers(const Y: TDoubleArray; Factor: Double): TMarks;
  { entry point }
var
  Seen: TDoubleArray;
  Low, High, Spread: Double;
begin
  Seen := Known(Y, 'QuartileOutliers');
  Low := MachineLearning.Quantile(Seen, 0.25);
  High := MachineLearning.Quantile(Seen, 0.75);
  { the middle half of the values sets the scale, so outliers do not widen it
    }
  Spread := Factor * (High - Low);
  Result := MarkOutside(Y, Low - Spread, High + Spread);
end;

function ForestOutliers(const Y: TDoubleArray; Share: Double; Width: Integer;
  Seed: UInt32): TMarks;  { entry point }
var
  Forest: TIsolationForest;
  X: TMlMatrix;
  Rows, Found: TIntArray;
  I, K, N: Integer;
  Whole: Boolean;
begin
  if (Width < 1) or not ((Share > 0.0) and (Share <= 0.5)) then
    raise ECleanError.Create('ForestOutliers: the share is above 0 and at ' +
      'most 0.5, the width 1 or more');
  CheckRows(Y, 'ForestOutliers');
  Rows := nil;
  X := nil;
  SetLength(X, Width);
  { each row holds a value and the ones before it; the first values have too
    few before them }
  for I := Width - 1 to High(Y) do
  begin
    Whole := True;
    for K := 0 to Width - 1 do
      { a window with a gap is left out, as the forest needs whole rows }
      Whole := Whole and not Math.IsNan(Y[I - K]);
    if not Whole then
      Continue;
    N := Length(Rows);
    SetLength(Rows, N + 1);
    { the place of the row in the series }
    Rows[N] := I;
    for K := 0 to Width - 1 do
    begin
      SetLength(X[K], N + 1);
      X[K][N] := Y[I - K];
    end;
  end;
  if Rows = nil then
    raise ECleanError.Create('ForestOutliers: no whole window');
  Result := nil;
  SetLength(Result, Length(Y));
  Forest := TIsolationForest.Create(Share);
  try
    Forest.Seed := Seed;
    Forest.Fit(X);
    Found := Forest.Outliers(X);
  finally
    Forest.Free;
  end;
  { the forest gives 1 for an outlier; the values of incomplete windows stay
    unmarked }
  for I := 0 to High(Rows) do
    Result[Rows[I]] := Found[I] = 1;
end;

function EsdOutliers(const Y: TDoubleArray; MaxCount: Integer;
  Alpha: Double; Robust: Boolean): TMarks;  { entry point }
const
  { makes the MAD of a normal distribution its standard deviation }
  cMadScale = 1.4826022185056018;
var
  Rows, Order: TIntArray;
  Rest, Away: TDoubleArray;
  Middle, Spread, Far, P, T, Limit: Double;
  I, K, N, Worst, Found: Integer;
begin
  if (MaxCount < 1) or not ((Alpha > 0.0) and (Alpha < 1.0)) then
    raise ECleanError.Create('EsdOutliers: at least one outlier is looked ' +
      'for, and Alpha lies between 0 and 1');
  Rest := Known(Y, 'EsdOutliers');
  { N stays the number of values at the start, as the limits below need it }
  N := Length(Rest);
  { the t distribution needs a degree of freedom at the last step }
  if MaxCount > N - 3 then
    raise ECleanError.Create('EsdOutliers: too many outliers for the series');
  Rows := nil;
  SetLength(Rows, N);
  K := 0;
  { where each known value stands in the series }
  for I := 0 to High(Y) do
    if not Math.IsNan(Y[I]) then
    begin
      Rows[K] := I;
      Inc(K);
    end;
  Order := nil;
  Found := 0;
  Away := nil;
  { take the value furthest away, one at a time, and measure the rest again
    without it }
  for K := 1 to MaxCount do
  begin
    if Robust then
    begin
      { the median and the MAD: outliers move them far less than the mean and
        the deviation }
      Middle := StatsModels.StatsMedian(Rest);
      SetLength(Away, Length(Rest));
      for I := 0 to High(Rest) do
        Away[I] := Abs(Rest[I] - Middle);
      Spread := cMadScale * StatsModels.StatsMedian(Away);
    end
    else
    begin
      Middle := StatsModels.StatsMean(Rest);
      Spread := SampleDeviation(Rest);
    end;
    { all the rest is equal, so nothing is far away }
    if Spread = 0.0 then
      Break;
    Worst := 0;
    for I := 1 to High(Rest) do
      if Abs(Rest[I] - Middle) > Abs(Rest[Worst] - Middle) then
        Worst := I;
    { how many deviations the furthest value lies away }
    Far := Abs(Rest[Worst] - Middle) / Spread;
    SetLength(Order, K);
    { noted in order; how many of them count is known only at the end }
    Order[K - 1] := Rows[Worst];
    Delete(Rest, Worst, 1);
    Delete(Rows, Worst, 1);
    { the limit of Rosner for the generalized ESD test: Alpha is shared among
      all values and both sides }
    P := 1.0 - Alpha / (2.0 * (N - K + 1));
    T := StatsModels.StudentPpf(P, N - K - 1);
    Limit := (N - K) * T / Sqrt((N - K - 1 + Sqr(T)) * (N - K + 1));
    { the last one beyond its limit decides, also for those before }
    if Far > Limit then
      Found := K;
  end;
  Result := nil;
  SetLength(Result, Length(Y));
  for K := 0 to Found - 1 do
    Result[Order[K]] := True;
end;

function SeasonalEsdOutliers(const Y: TDoubleArray; Period,
  MaxCount: Integer; Alpha: Double; Robust: Boolean): TMarks;
  { entry point }
var
  Season, Rest: TDoubleArray;
  Middle: Double;
  I: Integer;
begin
  StatsModels.StatsCheckFinite(Y, 2 * Period, 'SeasonalEsdOutliers');
  { the robust form of STL, so that the outliers do not bend the season }
  Season := StatsTime.Stl(Y, Period, 7, True).Seasonal[0];
  { the median stands for the trend, as in the seasonal hybrid ESD test }
  Middle := StatsModels.StatsMedian(Y);
  Rest := nil;
  SetLength(Rest, Length(Y));
  for I := 0 to High(Y) do
    Rest[I] := Y[I] - Season[I] - Middle;
  Result := EsdOutliers(Rest, MaxCount, Alpha, Robust);
end;

function CountMarks(const Marks: TMarks): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(Marks) do
    Inc(Result, Ord(Marks[I]));
end;

function WithoutMarked(const Y: TDoubleArray; const Marks: TMarks):
  TDoubleArray;  { entry point }
var
  I: Integer;
begin
  if Length(Y) <> Length(Marks) then
    raise ECleanError.Create('WithoutMarked: one mark for each value');
  Result := Copy(Y);
  for I := 0 to High(Y) do
    { the marked values become gaps, for one of the functions that fill them }
    if Marks[I] then
      Result[I] := MathX.NaN;
end;

{ ---- Gaps ---- }

procedure CheckPeriod(Period: Integer; const What: string);
begin
  if Period < 1 then
    raise ECleanError.Create(What + ': the period is 1 or more');
end;

function FillFromPeriodBefore(const Y: TDoubleArray; Period: Integer):
  TDoubleArray;  { entry point }
var
  I: Integer;
begin
  CheckPeriod(Period, 'FillFromPeriodBefore');
  Result := Copy(Y);
  { forward, so that a value filled in here can fill the gap one period later
    }
  for I := Period to High(Y) do
    if Math.IsNan(Result[I]) then
      Result[I] := Result[I - Period];
  { gaps in the first period have nothing before them; they take the value
    after }
  for I := High(Y) - Period downto 0 do
    if Math.IsNan(Result[I]) then
      Result[I] := Result[I + Period];
end;

{ The mean of the values at each place; the mean of all where none is }
function ProfileOf(const Y: TDoubleArray; Period: Integer;
  const What: string): TDoubleArray;
var
  Counts: TIntArray;
  Mean: Double;
  I: Integer;
begin
  CheckPeriod(Period, What);
  Mean := StatsModels.StatsMean(Known(Y, What));
  Result := nil;
  Counts := nil;
  SetLength(Result, Period);
  SetLength(Counts, Period);
  { add up and count the known values of each place in the period }
  for I := 0 to High(Y) do
    if not Math.IsNan(Y[I]) then
    begin
      Result[I mod Period] := Result[I mod Period] + Y[I];
      Inc(Counts[I mod Period]);
    end;
  for I := 0 to Period - 1 do
    if Counts[I] > 0 then
      Result[I] := Result[I] / Counts[I]
    else
      Result[I] := Mean;
end;

function FillFromProfile(const Y: TDoubleArray; Period: Integer):
  TDoubleArray;  { entry point }
var
  Profile: TDoubleArray;
  I: Integer;
begin
  Profile := ProfileOf(Y, Period, 'FillFromProfile');
  Result := Copy(Y);
  for I := 0 to High(Y) do
    if Math.IsNan(Y[I]) then
      Result[I] := Profile[I mod Period];
end;

function SeasonalInterpolate(const Y: TDoubleArray; Period: Integer;
  Line: TGapLine): TDoubleArray;  { entry point }
const
  cMethods: array[TGapLine] of TTableInterpolation = (inLinear,
    inCubicSpline);
var
  Profile: TDoubleArray;
  T: TTable;
  Rest: TTableColumnData;
  I, First, Last: Integer;
begin
  { fill the gaps in what the season leaves over, and add the season again }
  Profile := ProfileOf(Y, Period, 'SeasonalInterpolate');
  Rest := nil;
  SetLength(Rest, Length(Y));
  First := -1;
  Last := -1;
  for I := 0 to High(Y) do
  begin
    Rest[I] := MathX.NaN;
    if Math.IsNan(Y[I]) then
      Continue;
    Rest[I] := Y[I] - Profile[I mod Period];
    if First < 0 then
      First := I;
    Last := I;
  end;
  { gaps at the ends keep the level there: a spline would run away }
  for I := 0 to First - 1 do
    Rest[I] := Rest[First];
  for I := Last + 1 to High(Y) do
    Rest[I] := Rest[Last];
  { the interpolation is one for tables, so a small table holds the series }
  T := Tables.TableCreate;
  Tables.TableAddColumn(T, 'rest', Rest);
  TablesTime.TableInterpolate(T, 'rest', 'rest', cMethods[Line], []);
  Rest := Tables.TableColumnValues(T, 'rest');
  Result := Copy(Y);
  for I := 0 to High(Y) do
    { only the gaps change }
    if Math.IsNan(Y[I]) then
      Result[I] := Rest[I] + Profile[I mod Period];
end;

{ ---- Made-up series ---- }

procedure CheckCount(Count: Integer);
begin
  if Count < 1 then
    raise ECleanError.Create('a series has a value or more');
end;

function WhiteNoise(var R: TNumpyRandom; Count: Integer; Noise: Double):
  TDoubleArray;  { entry point }
var
  I: Integer;
begin
  CheckCount(Count);
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I] := NumpyRandom.Normal(R, 0.0, Noise);
end;

function RedNoise(var R: TNumpyRandom; Count: Integer; Noise, Tau: Double):
  TDoubleArray;  { entry point }
var
  I: Integer;
begin
  if not (Abs(Tau) < 1.0) then
    raise ECleanError.Create('RedNoise: Tau lies between -1 and 1');
  Result := WhiteNoise(R, Count, Noise);
  { the spread stays Noise }
  { a share of the value before and new noise; the root keeps the variance the
    same }
  for I := 1 to High(Result) do
    Result[I] := Tau * Result[I - 1] + Sqrt(1.0 - Sqr(Tau)) * Result[I];
end;

function SineWave(Count: Integer; Amplitude, Frequency: Double):
  TDoubleArray;  { entry point }
var
  I: Integer;
begin
  CheckCount(Count);
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I] := Amplitude * Sin(2.0 * Pi * Frequency * I);
end;

function PseudoPeriodic(var R: TNumpyRandom; Count: Integer; Amplitude,
  Frequency, AmplitudeNoise, FrequencyNoise: Double): TDoubleArray;
  { entry point }
var
  I: Integer;
  Height, Pace: Double;
begin
  CheckCount(Count);
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
  begin
    { each value draws its own height and pace, so the wave is only roughly
      regular }
    Height := NumpyRandom.Normal(R, Amplitude, AmplitudeNoise);
    Pace := NumpyRandom.Normal(R, Frequency, FrequencyNoise);
    Result[I] := Height * Sin(2.0 * Pi * Pace * I);
  end;
end;

function AutoRegressive(var R: TNumpyRandom; Count: Integer;
  const Params: array of Double; Noise: Double): TDoubleArray;
  { entry point }
var
  I, K: Integer;
begin
  Result := WhiteNoise(R, Count, Noise);
  { the noise is in Result already; earlier values are complete when they are
    read }
  for I := 1 to High(Result) do
    for K := 0 to Math.Min(High(Params), I - 1) do
      Result[I] := Result[I] + Params[K] * Result[I - 1 - K];
end;

end.
