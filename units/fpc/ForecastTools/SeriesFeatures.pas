unit SeriesFeatures;

{ Many series described by a row of features each, and split into groups that
  get a model of their own: the partitioning of chapter 10 of "Modern Time
  Series Forecasting with Python" (2nd edition).

      X := SeriesFeatures.FeatureTable(Houses);
      Scaler.Fit(X);
      Options := MlCluster.TsneDefaults;
      Place := MlCluster.TsneEmbed(Scaler.Transform(X), Options, Loss);
      Means := TKMeans.Create(3);
      Means.Fit(Place);
      Groups := SeriesFeatures.PartitionBy(Means.Labels);

  The features are those of the statistical and temporal domains of tsfel
  0.3.0, in its order and by its definitions, written from the formulas; no
  code of it is included. RandomPartition splits without looking at the
  series, PartitionBy by any label: a cluster, or a property that is known.

  Differences: "ECDF" (the first ten steps of the empirical distribution,
  which are the same for all series of one length) is left out. A constant
  series has skewness, kurtosis and entropy 0 instead of NaN, so that it can
  be clustered. For a series that ends on its first value, tsfel takes that
  value for the percentiles and their counts; here they are computed as for
  any other. The shares of the percentiles, the bins and the neighbourhood
  are fixed at the values tsfel uses by default. RandomPartition draws like
  numpy and not like the module random.

  Not here: the spectral domain.

  Goldens: src/forecasttools_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, StatsModels, NumpyRandom;

type
  ESeriesFeatureError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;
  TIntArray = PyTypes.TIntArray;
  TFeatureTable = StatsModels.TStatsMatrix;
  TPartition = array of TIntArray;

  TSeriesFeature = (
    { statistical }
    sfAbsoluteEnergy,      { sum of the squares }
    sfAveragePower,        { that by the time it takes }
    sfPercentile20,        { the largest value among the lowest 20 % }
    sfPercentile80,
    sfPercentileCount20,   { how many values these are }
    sfPercentileCount80,
    sfEntropy,             { of the values, by the largest possible; 1 if all
                             values differ }
    sfHistogramMode,       { middle of the fullest of ten bins }
    sfInterquartileRange,
    sfKurtosis,            { excess, 0 for the normal distribution }
    sfMax,
    sfMean,
    sfMeanDeviation,       { mean absolute deviation from the mean }
    sfMedian,
    sfMedianDeviation,     { median absolute deviation from the median }
    sfMin,
    sfPeakToPeak,
    sfRootMeanSquare,
    sfSkewness,
    sfStdDev,
    sfVariance,
    { temporal }
    sfAreaUnderCurve,      { of the absolute values }
    sfAutocorrelation,     { first lag with an autocorrelation below 1/e; NaN
                             if there is none in the first third }
    sfCentroid,            { mean time, weighted with the squares }
    sfLempelZiv,           { complexity of "above the mean or not" }
    sfMeanAbsDiff,
    sfMeanDiff,
    sfMedianAbsDiff,
    sfMedianDiff,
    sfNegativeTurning,     { number of local minima }
    sfPeaks,               { values above their ten neighbours on each side }
    sfPositiveTurning,     { number of local maxima }
    sfDistance,            { length of the drawn line }
    sfSlope,               { of the straight line fitted to the series }
    sfSumAbsDiff,
    sfZeroCrossings);

{ The name of a feature as tsfel gives it, such as "Peak to peak distance" }
function FeatureName(What: TSeriesFeature): string;
{ All features of a series, in the order of TSeriesFeature. Rate: values per
  unit of time (tsfel: fs), for sfAveragePower, sfAreaUnderCurve and
  sfCentroid. At least 3 values, none missing }
function FeaturesOf(const Y: TDoubleArray; Rate: Double = 1.0): TDoubleArray;
{ A row for each series }
function FeatureTable(const Series: array of TDoubleArray;
  Rate: Double = 1.0): TFeatureTable;

{ The numbers 0 to Count - 1 shuffled and dealt out to Parts groups }
function RandomPartition(var R: TNumpyRandom; Count, Parts: Integer):
  TPartition;
{ Group G holds the places that have the label G, in ascending order }
function PartitionBy(const Labels: array of Integer): TPartition;

implementation

uses
  Math, MathX;

{ the names of the package tsfel, in the order of TSeriesFeature }
const
  cNames: array[TSeriesFeature] of string = (
    'Absolute energy', 'Average power', 'ECDF Percentile_0',
    'ECDF Percentile_1', 'ECDF Percentile Count_0',
    'ECDF Percentile Count_1', 'Entropy', 'Histogram mode',
    'Interquartile range', 'Kurtosis', 'Max', 'Mean',
    'Mean absolute deviation', 'Median', 'Median absolute deviation', 'Min',
    'Peak to peak distance', 'Root mean square', 'Skewness',
    'Standard deviation', 'Variance', 'Area under the curve',
    'Autocorrelation', 'Centroid', 'Lempel-Ziv complexity',
    'Mean absolute diff', 'Mean diff', 'Median absolute diff', 'Median diff',
    'Negative turning points', 'Neighbourhood peaks',
    'Positive turning points', 'Signal distance', 'Slope',
    'Sum absolute diff', 'Zero crossing rate');
  { the histogram has ten bins }
  cBins = 10;
  { a peak must be higher than ten values on each side }
  cNeighbours = 10;

function FeatureName(What: TSeriesFeature): string;
begin
  Result := cNames[What];
end;

function Sorted(const X: TDoubleArray): TDoubleArray;

  procedure SortPart(First, Last: Integer);
  var
    I, J: Integer;
    Pivot, Kept: Double;
  begin
    while First < Last do
    begin
      { quicksort with the value in the middle as the pivot }
      Pivot := Result[First + (Last - First) div 2];
      I := First;
      J := Last;
      repeat
        while Result[I] < Pivot do
          Inc(I);
        while Result[J] > Pivot do
          Dec(J);
        if I <= J then
        begin
          Kept := Result[I];
          Result[I] := Result[J];
          Result[J] := Kept;
          Inc(I);
          Dec(J);
        end;
      until I > J;
      { the shorter part by a call, so that the depth stays small }
      if J - First < Last - I then
      begin
        SortPart(First, J);
        First := I;
      end
      else
      begin
        SortPart(I, Last);
        Last := J;
      end;
    end;
  end;

begin
  Result := Copy(X);
  SortPart(0, High(Result));
end;

{ Linear between the values, as numpy.percentile }
function QuantileOf(const Ordered: TDoubleArray; Share: Double): Double;
var
  Place: Double;
  Below: Integer;
begin
  { the place may lie between two values }
  Place := Share * High(Ordered);
  Below := Trunc(Place);
  Result := Ordered[Below];
  if Below < High(Ordered) then
    Result := Result + (Place - Below) * (Ordered[Below + 1] - Result);
end;

function MedianOf(const X: TDoubleArray): Double;
begin
  Result := QuantileOf(Sorted(X), 0.5);
end;

function MeanOf(const X: TDoubleArray): Double;
begin
  Result := Math.Sum(X) / Length(X);
end;

{ How many of the Count smallest values make up at most this share }
function CountUpTo(Count: Integer; Share: Double): Integer;
begin
  Result := 0;
  { rounded to a Double, as numpy compares it }
  while (Result < Count) and (Double((Result + 1) / Count) <= Share) do
    Inc(Result);
end;

{ Values count as equal if they agree to about ten digits }
function EntropyOf(const Ordered: TDoubleArray): Double;
var
  Step, Share: Double;
  First, I: Integer;
begin
  Result := 0.0;
  { the values are rounded to multiples of this step }
  Step := 1e-10 * Math.Max(Abs(Ordered[0]), Abs(Ordered[High(Ordered)]));
  if Step = 0.0 then
    Exit;
  First := 0;
  { Ordered is sorted, so equal values stand together; the last round closes
    the last group }
  for I := 1 to Length(Ordered) do
    if (I = Length(Ordered)) or
      (Round(Ordered[I] / Step) <> Round(Ordered[First] / Step)) then
    begin
      { the share of this value; a frequent one says little }
      Share := (I - First) / Length(Ordered);
      Result := Result - Share * Log2(Share);
      First := I;
    end;
  { divided by the largest possible entropy, so that the result lies between 0
    and 1 }
  Result := Result / Log2(Length(Ordered));
end;

function ModeOf(const Y: TDoubleArray; Low, High: Double): Double;
var
  Edges: array[0..cBins] of Double;
  Counts: array[0..cBins - 1] of Integer;
  Value: Double;
  I, Bin, Best: Integer;
begin
  { all values are equal: a range of 1 around them, as numpy does }
  if Low = High then
  begin
    Low := Low - 0.5;
    High := High + 0.5;
  end;
  { the edges are computed as numpy does, to put values on an edge into the
    same bin }
  for I := 0 to cBins do
    Edges[I] := Low + I * ((High - Low) / cBins);
  Edges[cBins] := High;
  for I := 0 to cBins - 1 do
    Counts[I] := 0;
  for Value in Y do
  begin
    { a first guess, then moved by one when rounding was off }
    Bin := Math.Min(Trunc((Value - Low) / (High - Low) * cBins), cBins - 1);
    if Value < Edges[Bin] then
      Dec(Bin)
    else if (Bin < cBins - 1) and (Value >= Edges[Bin + 1]) then
      Inc(Bin);
    Inc(Counts[Bin]);
  end;
  Best := 0;
  { the first of the fullest bins }
  for I := 1 to cBins - 1 do
    if Counts[I] > Counts[Best] then
      Best := I;
  { its middle }
  Result := (Edges[Best] + Edges[Best + 1]) / 2;
end;

{ Each lag is averaged over the pairs it has }
function LagOfDecay(const Y: TDoubleArray; Mean, Variance: Double): Double;
var
  Lag, I: Integer;
  Total: Double;
begin
  { the first lag whose autocorrelation falls below 1 / e }
  for Lag := 1 to Length(Y) div 3 do
  begin
    Total := 0.0;
    for I := Lag to High(Y) do
      Total := Total + (Y[I] - Mean) * (Y[I - Lag] - Mean);
    if Total / (Length(Y) - Lag) / Variance < Exp(-1.0) then
      Exit(Lag);
  end;
  { it never does within a third of the series }
  Result := MathX.NaN;
end;

{ The series is cut into pieces, each the shortest that has not come before;
  the number of pieces by the length. The pieces are kept as a tree with a
  branch for each of the two signs }
function ComplexityOf(const Y: TDoubleArray; Threshold: Double): Double;
var
  Next: array of array[Boolean] of Integer;
  Used, Place, I: Integer;
  Above: Boolean;
begin
  { the branches; 0 means that there is none yet }
  Next := nil;
  SetLength(Next, Length(Y) + 1);
  Used := 0;
  Place := 0;
  for I := 0 to High(Y) do
  begin
    { each value is reduced to above or not above }
    Above := Y[I] > Threshold;
    { this piece came before, so make it longer }
    if Next[Place][Above] > 0 then
      Place := Next[Place][Above]
    else
    { a new piece: note it and begin the next at the root }
    begin
      Inc(Used);
      Next[Place][Above] := Used;
      Place := 0;
    end;
  end;
  Result := Used / Length(Y);
end;

function PeaksOf(const Y: TDoubleArray): Integer;
var
  I, Away: Integer;
  Peak: Boolean;
begin
  Result := 0;
  { only values with ten neighbours on each side }
  for I := cNeighbours to High(Y) - cNeighbours do
  begin
    Peak := True;
    for Away := 1 to cNeighbours do
      Peak := Peak and (Y[I] > Y[I - Away]) and (Y[I] > Y[I + Away]);
    if Peak then
      Inc(Result);
  end;
end;

function FeaturesOf(const Y: TDoubleArray; Rate: Double): TDoubleArray;
  { entry point }
var
  F: array[TSeriesFeature] of Double;
  Ordered, Steps, Sizes, Away: TDoubleArray;
  Mean, Median, Middle, Squares, Third, Fourth, Timed, Cross, D: Double;
  Count, I: Integer;
  What: TSeriesFeature;
begin
  Count := Length(Y);
  if Count < 3 then
    raise ESeriesFeatureError.Create('a series needs at least 3 values');
  if not (Rate > 0.0) then
    raise ESeriesFeatureError.Create('Rate must be above 0');
  { one bad value would spoil nearly every feature }
  for I := 0 to Count - 1 do
    if Math.IsNan(Y[I]) or Math.IsInfinite(Y[I]) then
      raise ESeriesFeatureError.CreateFmt('value %d is missing or infinite',
        [I]);
  for What in TSeriesFeature do
    F[What] := 0.0;
  Ordered := Sorted(Y);
  Mean := MeanOf(Y);
  Median := QuantileOf(Ordered, 0.5);

  Away := nil;
  SetLength(Away, Count);
  { the middle of the time axis }
  Middle := (Count - 1) / 2;
  Squares := 0.0;
  Third := 0.0;
  Fourth := 0.0;
  Timed := 0.0;
  Cross := 0.0;
  { everything that one pass over the values can collect }
  for I := 0 to Count - 1 do
  begin
    F[sfAbsoluteEnergy] := F[sfAbsoluteEnergy] + Sqr(Y[I]);
    { the time in seconds, weighted by the energy }
    Timed := Timed + I / Rate * Sqr(Y[I]);
    D := Y[I] - Mean;
    F[sfMeanDeviation] := F[sfMeanDeviation] + Abs(D) / Count;
    Squares := Squares + Sqr(D);
    Third := Third + Sqr(D) * D;
    Fourth := Fourth + Sqr(Sqr(D));
    Cross := Cross + (I - Middle) * D;
    Away[I] := Abs(Y[I] - Median);
  end;
  { the energy per second }
  F[sfAveragePower] := F[sfAbsoluteEnergy] / ((Count - 1) / Rate);
  { the values below which 20 and 80 percent of the values lie }
  F[sfPercentileCount20] := CountUpTo(Count, 0.2);
  F[sfPercentileCount80] := CountUpTo(Count, 0.8);
  F[sfPercentile20] := Ordered[Math.Max(CountUpTo(Count, 0.2) - 1, 0)];
  F[sfPercentile80] := Ordered[Math.Max(CountUpTo(Count, 0.8) - 1, 0)];
  F[sfEntropy] := EntropyOf(Ordered);
  F[sfHistogramMode] := ModeOf(Y, Ordered[0], Ordered[Count - 1]);
  F[sfInterquartileRange] := QuantileOf(Ordered, 0.75) -
    QuantileOf(Ordered, 0.25);
  F[sfMax] := Ordered[Count - 1];
  F[sfMean] := Mean;
  F[sfMedian] := Median;
  F[sfMedianDeviation] := MedianOf(Away);
  F[sfMin] := Ordered[0];
  F[sfPeakToPeak] := Ordered[Count - 1] - Ordered[0];
  F[sfRootMeanSquare] := Sqrt(F[sfAbsoluteEnergy] / Count);
  F[sfVariance] := Squares / Count;
  F[sfStdDev] := Sqrt(F[sfVariance]);
  { a constant series has no shape: its skewness and kurtosis stay 0 }
  if Ordered[0] < Ordered[Count - 1] then
  begin
    F[sfSkewness] := Third / Count / (F[sfVariance] * F[sfStdDev]);
    { less the 3 of a normal distribution }
    F[sfKurtosis] := Fourth / Count / Sqr(F[sfVariance]) - 3;
    F[sfAutocorrelation] := LagOfDecay(Y, Mean, F[sfVariance]);
  end
  else
    F[sfAutocorrelation] := 1;
  if F[sfAbsoluteEnergy] > 0.0 then
    { the point in time around which the energy lies }
    F[sfCentroid] := Timed / F[sfAbsoluteEnergy];
  F[sfLempelZiv] := ComplexityOf(Y, Mean);
  F[sfPeaks] := PeaksOf(Y);
  { the slope of the regression line; the divisor is the sum of the squared
    distances in time }
  F[sfSlope] := Cross / (Count * (Sqr(Double(Count)) - 1) / 12);

  Steps := nil;
  Sizes := nil;
  SetLength(Steps, Count - 1);
  SetLength(Sizes, Count - 1);
  { the same for the steps between neighbours }
  for I := 0 to Count - 2 do
  begin
    D := Y[I + 1] - Y[I];
    Steps[I] := D;
    Sizes[I] := Abs(D);
    { the area by trapezoids, over the size of the values }
    F[sfAreaUnderCurve] := F[sfAreaUnderCurve] +
      (Abs(Y[I]) + Abs(Y[I + 1])) / 2 / Rate;
    F[sfSumAbsDiff] := F[sfSumAbsDiff] + Abs(D);
    { the length of the line through the points, each one step apart }
    F[sfDistance] := F[sfDistance] + Sqrt(1 + Sqr(D));
    { the sign changes; reaching or leaving 0 counts too }
    if Math.Sign(Y[I]) <> Math.Sign(Y[I + 1]) then
      F[sfZeroCrossings] := F[sfZeroCrossings] + 1;
    if I > 0 then
      { down and then up is a low, up and then down a high }
      if (Steps[I - 1] < 0.0) and (D > 0.0) then
        F[sfNegativeTurning] := F[sfNegativeTurning] + 1
      else if (Steps[I - 1] > 0.0) and (D < 0.0) then
        F[sfPositiveTurning] := F[sfPositiveTurning] + 1;
  end;
  F[sfMeanAbsDiff] := F[sfSumAbsDiff] / (Count - 1);
  { the steps between add up to the last value less the first }
  F[sfMeanDiff] := (Y[Count - 1] - Y[0]) / (Count - 1);
  F[sfMedianAbsDiff] := MedianOf(Sizes);
  F[sfMedianDiff] := MedianOf(Steps);

  Result := nil;
  SetLength(Result, Ord(High(TSeriesFeature)) + 1);
  for What in TSeriesFeature do
    Result[Ord(What)] := F[What];
end;

function FeatureTable(const Series: array of TDoubleArray; Rate: Double):
  TFeatureTable;  { entry point }
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Series));
  for I := 0 to High(Series) do
    Result[I] := FeaturesOf(Series[I], Rate);
end;

function RandomPartition(var R: TNumpyRandom; Count, Parts: Integer):
  TPartition;  { entry point }
var
  Order: TIntArray;
  I: Integer;
begin
  if (Parts < 1) or (Parts > Count) then
    raise ESeriesFeatureError.CreateFmt(
      '%d series cannot be split into %d groups', [Count, Parts]);
  { shuffle and deal out like cards, so that the sizes differ by one at most }
  Order := NumpyRandom.Permutation(R, Count);
  Result := nil;
  SetLength(Result, Parts);
  for I := 0 to Count - 1 do
    Insert(Order[I], Result[I mod Parts], Length(Result[I mod Parts]));
end;

function PartitionBy(const Labels: array of Integer): TPartition;
  { entry point }
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Labels) do
  begin
    if Labels[I] < 0 then
      raise ESeriesFeatureError.Create('labels count from 0');
    if Labels[I] > High(Result) then
      { groups without a member stay empty }
      SetLength(Result, Labels[I] + 1);
    Insert(I, Result[Labels[I]], Length(Result[Labels[I]]));
  end;
end;

end.
