unit ForecastValidate;

{ Trying out a forecasting method on the past, and judging beforehand how
  well a series can be forecast, after chapters 4 and 20 of "Modern Time
  Series Forecasting with Python" (2nd edition). Written from the
  description there; no code of the book is used.

      Folds := ForecastValidate.HoldoutFolds(Length(Y), 336, 48);
      WriteLn(ForecastValidate.BacktestError(Y, @MyMethod, Folds, feMae));

  The folds are those of MachineLearning, so CrossValidate takes them as
  well. MachineLearning also has KFold, KFoldShuffled and TimeSeriesSplit.

  Kaboudan's measure compares the errors for a series with those after its
  blocks have been shuffled: a series without any pattern loses nothing by
  that. The shuffle draws from NumpyRandom.

  Goldens: src/forecasttools_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, MachineLearning, NumpyRandom, ForecastErrors;

type
  EValidateError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;
  TFolds = MachineLearning.TFolds;

  { The next Horizon values after those of Y }
  TForecastMethod = function(const Y: TDoubleArray; Horizon: Integer):
    TDoubleArray;

  { The values of the test parts, one after the other }
  TBacktest = record
    Rows: TIntArray;
    Actual, Forecast: TDoubleArray;
  end;

{ ---- Folds ---- }
{ Test parts of Horizon rows; the first begins behind TrainSize rows (and
  the Gap), the others Step rows later each time (0: Horizon, so without
  overlap). Rolling: each training part has the last TrainSize rows only,
  instead of all. }
function HoldoutFolds(Count, TrainSize, Horizon: Integer; Step: Integer = 0;
  Rolling: Boolean = False; Gap: Integer = 0): TFolds;
{ Repeated holdout: Repeats test parts of Horizon rows that begin at random
  places behind TrainSize rows, in the order of time }
function RandomHoldoutFolds(Count, TrainSize, Horizon, Repeats: Integer;
  Seed: UInt32; Rolling: Boolean = False): TFolds;
{ Blocked cross-validation: Splits blocks, each the test part once, trained
  with the rows on both sides except Gap rows next to it (hv-blocked) }
function BlockedFolds(Count, Splits: Integer; Gap: Integer = 0): TFolds;

{ ---- Backtests ---- }
{ The method sees the training part of each fold, which must be a piece of
  the series that ends before the test part }
function Backtest(const Y: TDoubleArray; Method: TForecastMethod;
  const Folds: TFolds): TBacktest;
function BacktestError(const Y: TDoubleArray; Method: TForecastMethod;
  const Folds: TFolds; Measure: TForecastError = feMae): Double;

{ ---- Can the series be forecast? ---- }
{ Standard deviation by mean. Above 0.7 (0.49 when squared) it is said to
  be hard. }
function CoefficientOfVariation(const Y: TDoubleArray): Double;
{ Standard deviation of what a decomposition leaves over, by the mean of the
  series }
function ResidualVariability(const Y, Resid: TDoubleArray): Double;
{ 1 - errors before / errors after shuffling blocks of BlockSize values, as
  squared sums. High for a series that can be forecast. Modified takes the
  root of the ratio and no value below 0. The last (1 - Start) of the
  series is forecast in FoldCount parts. }
function KaboudanMetric(const Y: TDoubleArray; Method: TForecastMethod;
  Seed: UInt32; BlockSize: Integer = 5; Start: Double = 0.5;
  FoldCount: Integer = 1; Modified: Boolean = False): Double;
{ Y with its blocks in random order; the values left over stay at the end }
function ShuffleBlocks(const Y: TDoubleArray; BlockSize: Integer;
  var R: TNumpyRandom): TDoubleArray;

implementation

uses
  Math, StatsModels;

function Range(First, Last: Integer): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Math.Max(0, Last - First + 1));
  for I := 0 to High(Result) do
    Result[I] := First + I;
end;

procedure CheckSizes(Count, TrainSize, Horizon: Integer);
begin
  if (TrainSize < 1) or (Horizon < 1) then
    raise EValidateError.Create('the parts for training and testing need ' +
      'a row or more');
  { Int64, so that huge numbers cannot overflow }
  if Int64(TrainSize) + Horizon > Count then
    raise EValidateError.CreateFmt('%d rows are too few for %d to train and ' +
      '%d to test', [Count, TrainSize, Horizon]);
end;

function HoldoutFolds(Count, TrainSize, Horizon: Integer; Step: Integer;
  Rolling: Boolean; Gap: Integer): TFolds;  { entry point }
var
  Origin, First: Integer;
begin
  if (Gap < 0) or (Step < 0) then
    raise EValidateError.Create('HoldoutFolds: a negative step or gap');
  CheckSizes(Count, TrainSize, Horizon);
  { by default the test parts follow each other without overlap }
  if Step = 0 then
    Step := Horizon;
  Result := nil;
  Origin := TrainSize;
  { Origin is the first row after the training part }
  while Int64(Origin) + Gap + Horizon <= Count do
  begin
    SetLength(Result, Length(Result) + 1);
    { the training part grows, or keeps its length and moves along }
    First := 0;
    if Rolling then
      First := Origin - TrainSize;
    Result[High(Result)].Train := Range(First, Origin - 1);
    Result[High(Result)].Test := Range(Origin + Gap, Origin + Gap +
      Horizon - 1);
    { the next origin }
    Inc(Origin, Step);
  end;
  if Result = nil then
    raise EValidateError.Create('HoldoutFolds: too few rows for the gap');
end;

function RandomHoldoutFolds(Count, TrainSize, Horizon, Repeats: Integer;
  Seed: UInt32; Rolling: Boolean): TFolds;  { entry point }
var
  R: TNumpyRandom;
  Origins: TIntArray;
  Places, I, J, Held, First: Integer;
begin
  CheckSizes(Count, TrainSize, Horizon);
  { so many starts leave room for both parts }
  Places := Count - TrainSize - Horizon + 1;
  if (Repeats < 1) or (Repeats > Places) then
    raise EValidateError.CreateFmt('RandomHoldoutFolds: from 1 to %d ' +
      'repeats are possible', [Places]);
  NumpyRandom.Seed(R, Seed);
  { distinct places, drawn without order }
  Origins := NumpyRandom.ChoiceDistinct(R, Places, Repeats);
  { insertion sort, so that the folds go forward in time }
  for I := 1 to High(Origins) do
  begin
    Held := Origins[I];
    J := I - 1;
    while (J >= 0) and (Origins[J] > Held) do
    begin
      Origins[J + 1] := Origins[J];
      Dec(J);
    end;
    Origins[J + 1] := Held;
  end;
  Result := nil;
  SetLength(Result, Repeats);
  { an expanding training part starts at row 0, a rolling one at the drawn
    place }
  for I := 0 to High(Origins) do
  begin
    First := 0;
    if Rolling then
      First := Origins[I];
    Result[I].Train := Range(First, Origins[I] + TrainSize - 1);
    Result[I].Test := Range(Origins[I] + TrainSize, Origins[I] + TrainSize +
      Horizon - 1);
  end;
end;

function BlockedFolds(Count, Splits: Integer; Gap: Integer): TFolds;
  { entry point }
var
  First, Last, I: Integer;
begin
  if Gap < 0 then
    raise EValidateError.Create('BlockedFolds: a negative gap');
  { the test parts of scikit-learn's KFold }
  Result := MachineLearning.KFold(Count, Splits);
  for I := 0 to High(Result) do
  begin
    First := Result[I].Test[0];
    Last := Result[I].Test[High(Result[I].Test)];
    { all rows but the test part and the gap on both sides of it }
    Result[I].Train := Concat(Range(0, First - Gap - 1), Range(Last + Gap +
      1, Count - 1));
    if Result[I].Train = nil then
      raise EValidateError.Create('BlockedFolds: the gap leaves nothing to ' +
        'train');
  end;
end;

function Backtest(const Y: TDoubleArray; Method: TForecastMethod;
  const Folds: TFolds): TBacktest;  { entry point }
var
  Fold: TFold;
  Seen: TDoubleArray;
  First, Last, Ahead, I, N: Integer;
begin
  Result := Default(TBacktest);
  for Fold in Folds do
  begin
    if (Fold.Train = nil) or (Fold.Test = nil) then
      raise EValidateError.Create('Backtest: a fold without rows');
    { a method for time series needs a whole piece of the series, followed by
      what it forecasts }
    First := Fold.Train[0];
    Last := Fold.Train[High(Fold.Train)];
    if (Last - First <> High(Fold.Train)) or (Fold.Test[0] <= Last) or
      (Fold.Test[High(Fold.Test)] > High(Y)) or (First < 0) then
      raise EValidateError.Create('Backtest: a fold must train with a ' +
        'piece of the series and test with later values');
    { up to the last row of the test; a gap is forecast too, but not measured
      }
    Ahead := Fold.Test[High(Fold.Test)] - Last;
    Seen := Method(Copy(Y, First, Length(Fold.Train)), Ahead);
    { more values than needed are fine }
    if Length(Seen) < Ahead then
      raise EValidateError.CreateFmt('Backtest: the method gave %d values ' +
        'instead of %d', [Length(Seen), Ahead]);
    { append the rows of this fold }
    N := Length(Result.Rows);
    SetLength(Result.Rows, N + Length(Fold.Test));
    SetLength(Result.Actual, Length(Result.Rows));
    SetLength(Result.Forecast, Length(Result.Rows));
    for I := 0 to High(Fold.Test) do
    begin
      Result.Rows[N + I] := Fold.Test[I];
      Result.Actual[N + I] := Y[Fold.Test[I]];
      { Seen[0] is the value after the last training row }
      Result.Forecast[N + I] := Seen[Fold.Test[I] - Last - 1];
    end;
  end;
end;

function BacktestError(const Y: TDoubleArray; Method: TForecastMethod;
  const Folds: TFolds; Measure: TForecastError): Double;  { entry point }
var
  Seen: TBacktest;
begin
  Seen := Backtest(Y, Method, Folds);
  Result := ForecastErrors.ErrorOf(Measure, Seen.Actual, Seen.Forecast);
end;

{ With N in the denominator }
function Deviation(const X: TDoubleArray): Double;
var
  Mean, V: Double;
begin
  Mean := StatsModels.StatsMean(X);
  Result := 0.0;
  for V in X do
    Result := Result + Sqr(V - Mean) / Length(X);
  Result := Sqrt(Result);
end;

function ByMean(Value: Double; const Y: TDoubleArray): Double;
begin
  { a deviation in relation to the level of the series }
  Result := StatsModels.StatsMean(Y);
  if Result = 0.0 then
    raise EValidateError.Create('the mean of the series is 0');
  Result := Value / Result;
end;

function CoefficientOfVariation(const Y: TDoubleArray): Double;
  { entry point }
begin
  StatsModels.StatsCheckFinite(Y, 1, 'CoefficientOfVariation');
  Result := ByMean(Deviation(Y), Y);
end;

function ResidualVariability(const Y, Resid: TDoubleArray): Double;
  { entry point }
begin
  StatsModels.StatsCheckFinite(Y, 1, 'ResidualVariability');
  StatsModels.StatsCheckFinite(Resid, 1, 'ResidualVariability');
  { the part of the variation that the model did not explain }
  Result := ByMean(Deviation(Resid), Y);
end;

function ShuffleBlocks(const Y: TDoubleArray; BlockSize: Integer;
  var R: TNumpyRandom): TDoubleArray;  { entry point }
var
  Order: TIntArray;
  B, I: Integer;
begin
  if BlockSize < 1 then
    raise EValidateError.Create('ShuffleBlocks: a block has a value or more');
  Result := Copy(Y);
  { no whole block, nothing to shuffle }
  if Length(Y) < BlockSize then
    Exit;
  { only whole blocks change places; what is left at the end stays there }
  Order := NumpyRandom.Permutation(R, Length(Y) div BlockSize);
  { the order within a block stays, so it keeps its short patterns }
  for B := 0 to High(Order) do
    for I := 0 to BlockSize - 1 do
      Result[B * BlockSize + I] := Y[Order[B] * BlockSize + I];
end;

function KaboudanMetric(const Y: TDoubleArray; Method: TForecastMethod;
  Seed: UInt32; BlockSize: Integer; Start: Double; FoldCount: Integer;
  Modified: Boolean): Double;  { entry point }
var
  R: TNumpyRandom;
  Folds: TFolds;
  First, Size: Integer;
  Before, After: Double;
begin
  StatsModels.StatsCheckFinite(Y, 2, 'KaboudanMetric');
  if not ((Start > 0.0) and (Start < 1.0)) or (FoldCount < 1) then
    raise EValidateError.Create('KaboudanMetric: Start lies between 0 and 1,' +
      ' and there is a fold or more');
  { the part before Start is always for training }
  First := Trunc(Start * Length(Y));
  { the size of a test part, rounded down; the training part takes the rest }
  Size := (Length(Y) - First) div FoldCount;
  Folds := HoldoutFolds(Length(Y), Length(Y) - Size * FoldCount, Size);
  NumpyRandom.Seed(R, Seed);
  { both have the same number of values, so means do for sums }
  { a method that has learned something loses it when the blocks are shuffled
    }
  Before := BacktestError(Y, Method, Folds, feMse);
  After := BacktestError(ShuffleBlocks(Y, BlockSize, R), Method, Folds,
    feMse);
  if After = 0.0 then
    raise EValidateError.Create('KaboudanMetric: there are no errors to ' +
      'compare with');
  Result := Before / After;
  { the root compares errors instead of their squares, and a score below 0 is
    cut off }
  if Modified then
    Result := Math.Max(0.0, 1.0 - Sqrt(Result))
  else
    Result := 1.0 - Result;
end;

end.
