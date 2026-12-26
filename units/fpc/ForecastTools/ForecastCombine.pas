unit ForecastCombine;

{ Combining the forecasts of several methods, after chapter 9 of "Modern
  Time Series Forecasting with Python" (2nd edition). Written from the
  steps listed there; no code of the book is used.

      Pool := TForecastPool.Create(Actual, ['ETS', 'Theta', 'GBM'],
        [Ets, Theta, Gbm], feMae);
      Best := Pool.Greedy;
      WriteLn(Best.Score);
      Mix := ForecastCombine.CombineMean(ForecastCombine.Choose([NewEts,
        NewTheta, NewGbm], Best.Members));

  The pool judges by a validation set, which the methods have not learned
  from. Stacking, a model that learns from the forecasts of others, needs no
  unit of its own: the forecasts are the features of a TRegressor (see
  CrossValPredict in MachineLearning for clean ones).

  Differences from the book:
    - The random choices draw from NumpyRandom. The rules are those of the
      book, not the order in which its code draws, so that other
      combinations may come out of the same seed.
    - Annealing keeps the best combination it has met, not the last one.

  Goldens: src/forecasttools_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, StatsModels, ForecastErrors;

type
  ECombineError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;
  TIntArray = PyTypes.TIntArray;
  TStringArray = PyTypes.TStringArray;
  { One forecast for each method }
  TForecastSet = StatsModels.TStatsMatrix;

  TStartRule = (srBest, srRandom);
  TCooling = (coLinear, coGeometric);

  TCombination = record
    Members: TIntArray;          { in the order of joining }
    Score: Double;               { the error of their mean }
  end;

  TForecastPool = class
  private
    FActual: TDoubleArray;
    FNames: TStringArray;
    FForecasts: TForecastSet;
    FMeasure: TForecastError;
    function WeightError(const X: TDoubleArray): Double;
    function Start(Rule: TStartRule; First: Integer): TCombination;
  public
    constructor Create(const AActual: TDoubleArray; const ANames: array of
      string; const AForecasts: array of TDoubleArray; AMeasure:
      TForecastError = feMae);
    { The error of the mean of these methods. For a measure with a sign, its
      distance from 0. }
    function ErrorOfMean(const Members: TIntArray): Double;
    { The best single one }
    function Best: TCombination;
    { Adds the one that helps most until none helps }
    function Greedy: TCombination;
    { Tries Iterations random ones and keeps each that helps }
    function HillClimb(Iterations: Integer; Seed: UInt32;
      Rule: TStartRule = srBest): TCombination;
    { The same, but takes a worse one with a chance that falls from FromChance
      to ToChance, to get out of dead ends }
    function Anneal(Iterations: Integer; Seed: UInt32;
      FromChance: Double = 0.5; ToChance: Double = 0.0001;
      Cooling: TCooling = coGeometric; Rule: TStartRule = srBest):
      TCombination;
    { The weights with the smallest error: 0 or more, with the sum 1 }
    function OptimalWeights: TDoubleArray;
    { 'ETS, GBM' }
    function NamesOf(const Members: TIntArray): string;
    property Names: TStringArray read FNames;
  end;

function CombineMean(const Forecasts: TForecastSet): TDoubleArray;
function CombineMedian(const Forecasts: TForecastSet): TDoubleArray;
{ The sum of each forecast times its weight }
function CombineWeighted(const Forecasts: TForecastSet;
  const Weights: TDoubleArray): TDoubleArray;
{ These of the forecasts }
function Choose(const Forecasts: array of TDoubleArray;
  const Members: TIntArray): TForecastSet;

implementation

uses
  Math, NumpyRandom, ForecastOptim;

procedure CheckSet(const Forecasts: array of TDoubleArray);
var
  I: Integer;
begin
  if Length(Forecasts) = 0 then
    raise ECombineError.Create('no forecasts to combine');
  { every forecast must cover the same steps }
  for I := 1 to High(Forecasts) do
    if Length(Forecasts[I]) <> Length(Forecasts[0]) then
      raise ECombineError.Create('the forecasts differ in length');
end;

function CombineWeighted(const Forecasts: TForecastSet;
  const Weights: TDoubleArray): TDoubleArray;  { entry point }
var
  I, K: Integer;
begin
  CheckSet(Forecasts);
  if Length(Weights) <> Length(Forecasts) then
    raise ECombineError.Create('CombineWeighted: one weight for each ' +
      'forecast');
  Result := nil;
  SetLength(Result, Length(Forecasts[0]));
  { the weights need not add up to 1; that is up to the caller }
  for K := 0 to High(Forecasts) do
    for I := 0 to High(Result) do
      Result[I] := Result[I] + Weights[K] * Forecasts[K][I];
end;

function CombineMean(const Forecasts: TForecastSet): TDoubleArray;
  { entry point }
var
  Weights: TDoubleArray;
  K: Integer;
begin
  Weights := nil;
  SetLength(Weights, Length(Forecasts));
  for K := 0 to High(Weights) do
    Weights[K] := 1.0 / Length(Forecasts);
  Result := CombineWeighted(Forecasts, Weights);
end;

function CombineMedian(const Forecasts: TForecastSet): TDoubleArray;
  { entry point }
var
  Row: TDoubleArray;
  I, K: Integer;
begin
  CheckSet(Forecasts);
  Result := nil;
  Row := nil;
  SetLength(Result, Length(Forecasts[0]));
  SetLength(Row, Length(Forecasts));
  { the median of each step over all forecasts }
  for I := 0 to High(Result) do
  begin
    for K := 0 to High(Row) do
      Row[K] := Forecasts[K][I];
    Result[I] := StatsModels.StatsMedian(Row);
  end;
end;

function Choose(const Forecasts: array of TDoubleArray;
  const Members: TIntArray): TForecastSet;  { entry point }
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Members));
  for I := 0 to High(Members) do
  begin
    if (Members[I] < 0) or (Members[I] > High(Forecasts)) then
      raise ECombineError.Create('Choose: there is no such forecast');
    Result[I] := Forecasts[Members[I]];
  end;
end;

{ ---- TForecastPool ---- }

constructor TForecastPool.Create(const AActual: TDoubleArray;
  const ANames: array of string; const AForecasts: array of TDoubleArray;
  AMeasure: TForecastError);
var
  I: Integer;
begin
  inherited Create;
  CheckSet(AForecasts);
  if Length(ANames) <> Length(AForecasts) then
    raise ECombineError.Create('TForecastPool: one name for each forecast');
  if Length(AActual) <> Length(AForecasts[0]) then
    raise ECombineError.Create('TForecastPool: the forecasts are not as ' +
      'long as the series');
  { checked and copied, so that later changes to the arrays do no harm }
  StatsModels.StatsCheckFinite(AActual, 1, 'TForecastPool');
  FActual := Copy(AActual);
  FMeasure := AMeasure;
  SetLength(FNames, Length(ANames));
  SetLength(FForecasts, Length(ANames));
  for I := 0 to High(ANames) do
  begin
    StatsModels.StatsCheckFinite(AForecasts[I], 1, 'TForecastPool');
    FNames[I] := ANames[I];
    FForecasts[I] := Copy(AForecasts[I]);
  end;
end;

function TForecastPool.ErrorOfMean(const Members: TIntArray): Double;
  { entry point }
begin
  { the size of the error: a bias below 0 is as bad as one above }
  Result := Abs(ForecastErrors.ErrorOf(FMeasure, FActual, CombineMean(
    Choose(FForecasts, Members))));
  if Math.IsNan(Result) then
    raise ECombineError.Create('TForecastPool: the measure gives no number ' +
      'for this series');
end;

function TForecastPool.Best: TCombination;  { entry point }
var
  Score: Double;
  I: Integer;
begin
  Result := Default(TCombination);
  for I := 0 to High(FNames) do
  begin
    Score := ErrorOfMean(TIntArray.Create(I));
    { the first of two equal ones stays }
    if (Result.Members = nil) or (Score < Result.Score) then
    begin
      Result.Members := TIntArray.Create(I);
      Result.Score := Score;
    end;
  end;
end;

function TForecastPool.Start(Rule: TStartRule; First: Integer):
  TCombination;
begin
  { start with the best single forecast, or with the one that the caller drew
    }
  if Rule = srBest then
    Exit(Best);
  Result.Members := TIntArray.Create(First);
  Result.Score := ErrorOfMean(Result.Members);
end;

function Without(const Items: TIntArray; const Taken: TIntArray): TIntArray;
var
  Item, Other: Integer;
  Found: Boolean;
begin
  Result := nil;
  for Item in Items do
  begin
    Found := False;
    for Other in Taken do
      Found := Found or (Other = Item);
    if not Found then
      Result := Concat(Result, TIntArray.Create(Item));
  end;
end;

function Everyone(Count: Integer): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I] := I;
end;

function TForecastPool.Greedy: TCombination;  { entry point }
var
  Rest, Trial: TIntArray;
  Next, Item: Integer;
  Score, Lowest: Double;
begin
  { start with the best one and add what helps the most }
  Result := Best;
  Rest := Without(Everyone(Length(FNames)), Result.Members);
  while Rest <> nil do
  begin
    Next := -1;
    { a member must make the mean better, not just as good }
    Lowest := Result.Score;
    for Item in Rest do
    begin
      Trial := Concat(Result.Members, TIntArray.Create(Item));
      Score := ErrorOfMean(Trial);
      if Score < Lowest then
      begin
        Lowest := Score;
        Next := Item;
      end;
    end;
    { nothing helps any more }
    if Next < 0 then
      Break;
    Result.Members := Concat(Result.Members, TIntArray.Create(Next));
    Result.Score := Lowest;
    Rest := Without(Rest, TIntArray.Create(Next));
  end;
end;

function TForecastPool.HillClimb(Iterations: Integer; Seed: UInt32;
  Rule: TStartRule): TCombination;  { entry point }
var
  R: TNumpyRandom;
  Rest, Trial: TIntArray;
  Score: Double;
  I, Item: Integer;
begin
  NumpyRandom.Seed(R, Seed);
  Result := Start(Rule, NumpyRandom.RandInt(R, 0, Length(FNames)));
  Rest := Without(Everyone(Length(FNames)), Result.Members);
  for I := 1 to Iterations do
  begin
    if Rest = nil then
      Break;
    { try one of those left at random; it stays only if the mean gets better }
    Item := Rest[NumpyRandom.RandInt(R, 0, Length(Rest))];
    Trial := Concat(Result.Members, TIntArray.Create(Item));
    Score := ErrorOfMean(Trial);
    if Score < Result.Score then
    begin
      Result.Members := Trial;
      Result.Score := Score;
      Rest := Without(Rest, TIntArray.Create(Item));
    end;
  end;
end;

function TForecastPool.Anneal(Iterations: Integer; Seed: UInt32; FromChance,
  ToChance: Double; Cooling: TCooling; Rule: TStartRule): TCombination;
  { entry point }
var
  R: TNumpyRandom;
  Current: TCombination;
  Rest, Trial: TIntArray;
  Score, Worse, Hot, Cold, Heat: Double;
  I, K, Item, Count: Integer;
begin
  if (Iterations < 1) or not ((FromChance < 1.0) and (ToChance > 0.0) and
    (FromChance >= ToChance)) then
    raise ECombineError.Create('Anneal: the chances fall and lie between 0 ' +
      'and 1');
  { the seed makes the run repeatable }
  NumpyRandom.Seed(R, Seed);
  Current := Start(Rule, NumpyRandom.RandInt(R, 0, Length(FNames)));
  { Current may get worse on its way; Result keeps the best that was seen }
  Result := Current;
  Rest := Without(Everyone(Length(FNames)), Current.Members);
  { The heat belongs to the typical loss of a bad step: a worse one of that
    size is taken with FromChance at the start and ToChance at the end }
  Worse := 0.0;
  Count := 0;
  { how much worse the mean gets on average when a wrong member is added }
  for Item in Rest do
  begin
    Score := ErrorOfMean(Concat(Current.Members, TIntArray.Create(Item))) -
      Current.Score;
    if Score > 0.0 then
    begin
      Worse := Worse + Score;
      Inc(Count);
    end;
  end;
  if Count > 0 then
    Worse := Worse / Count;
  { exp(-Worse / Hot) is FromChance, solved for Hot }
  Hot := -Worse / Ln(FromChance);
  Cold := -Worse / Ln(ToChance);
  for I := 0 to Iterations - 1 do
  begin
    if Rest = nil then
      Break;
    { cool down from Hot to Cold, by equal steps or by equal factors }
    Heat := Hot;
    if (Iterations > 1) and (Worse > 0.0) then
      if Cooling = coLinear then
        Heat := Hot + (Cold - Hot) * I / (Iterations - 1)
      else
        Heat := Hot * Math.Power(Cold / Hot, I / (Iterations - 1));
    K := NumpyRandom.RandInt(R, 0, Length(Rest));
    Item := Rest[K];
    Trial := Concat(Current.Members, TIntArray.Create(Item));
    Score := ErrorOfMean(Trial);
    { a step that does not help is refused, unless the drawn number says
      otherwise. The limit keeps Exp from underflowing. }
    if (Score >= Current.Score) and ((Heat <= 0.0) or
      (NumpyRandom.RandomSample(R) >= Exp(Math.Max(-700.0, (Current.Score -
      Score) / Heat)))) then
      Continue;
    Current.Members := Trial;
    Current.Score := Score;
    { a member stays in for good; this search only adds }
    Delete(Rest, K, 1);
    if Score < Result.Score then
      Result := Current;
  end;
end;

{ The squares by their sum: any X gives weights that are allowed }
function WeightsOf(const X: TDoubleArray): TDoubleArray;
var
  Sum, V: Double;
  I: Integer;
begin
  Sum := 0.0;
  { squares cannot be negative, and the sum brings them to 1 }
  for V in X do
    Sum := Sum + Sqr(V);
  Result := nil;
  SetLength(Result, Length(X));
  for I := 0 to High(X) do
    if Sum > 0.0 then
      Result[I] := Sqr(X[I]) / Sum
    else
      Result[I] := 1.0 / Length(X);
end;

function TForecastPool.WeightError(const X: TDoubleArray): Double;
begin
  Result := Abs(ForecastErrors.ErrorOf(FMeasure, FActual, CombineWeighted(
    FForecasts, WeightsOf(X))));
end;

function TForecastPool.OptimalWeights: TDoubleArray;  { entry point }
var
  X: TDoubleArray;
  Lowest: TMinimum;
  Before, V: Double;
  Round, I: Integer;
begin
  { the search begins with equal weights }
  X := nil;
  SetLength(X, Length(FNames));
  for I := 0 to High(X) do
    X[I] := 1.0;
  { the simplex may collapse early where the error has edges: start again
    until that no longer helps }
  { the error of equal weights is what has to be beaten }
  Before := ErrorOfMean(Everyone(Length(FNames)));
  for Round := 1 to 20 do
  begin
    Lowest := ForecastOptim.NelderMeadPlain(@WeightError, X, 1e-9,
      400 * Length(X));
    X := WeightsOf(Lowest.X);
    { back from weights to the numbers whose squares they are }
    for I := 0 to High(X) do
      X[I] := Sqrt(X[I]);
    { a weight of 0 would keep its corner at 0 }
    for I := 0 to High(X) do
      if X[I] < 1e-3 then
        X[I] := 1e-3;
    { the gain of this round is not worth another }
    if Before - Lowest.Value <= 1e-10 * Before then
      Break;
    Before := Lowest.Value;
  end;
  Result := WeightsOf(Lowest.X);
  V := 0.0;
  { weights of about nothing become 0, and the rest is scaled to 1 again }
  for I := 0 to High(Result) do
  begin
    if Result[I] < 1e-9 then
      Result[I] := 0.0;
    V := V + Result[I];
  end;
  for I := 0 to High(Result) do
    Result[I] := Result[I] / V;
end;

function TForecastPool.NamesOf(const Members: TIntArray): string;
var
  Item: Integer;
begin
  Result := '';
  for Item in Members do
  begin
    if Result <> '' then
      Result := Result + ', ';
    Result := Result + FNames[Item];
  end;
end;

end.
