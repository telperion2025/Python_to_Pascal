unit MlInspect;

{ MlInspect - which features a model uses, and how.

  The ways that the book on time series describes for looking into a
  forecasting model (chapter 10):

    PermutationImportance    how much worse is the model when the values of
                             one feature are shuffled
    DropColumnImportance     how much worse is a model that never saw it
    PartialDependence        the mean forecast when a feature is set to one
                             value everywhere, for several values
    ConditionalExpectation   the same for each row by itself (ICE)
    ShapValues               the forecast of each row as a sum of shares,
                             one for each feature (SHAP, for trees)
    ExplainRow               a simple linear model of what the model does
                             near one row (LIME)

  The importance that a model keeps itself is TRegressor.Importance. All
  others work with any TRegressor, only ShapValues needs trees.

  Written after the documentation of scikit-learn 1.10 and lime 0.2 and
  after "Consistent Individualized Feature Attribution for Tree Ensembles"
  (Lundberg, Erion and Lee, 2018); no source is translated here.

  Differences:
    - Importances are the rise of an error. scikit-learn reports the fall of
      a score, which is the same number for negated errors.
    - ExplainRow leaves features as they are (discretize_continuous=False)
      and uses all of them.

  Not here: SHAP for models other than trees and for pairs of features, the
  charts of the shap package.

  Goldens: src/machinelearning_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, MachineLearning, NumpyRandom, MlLinear, MlTree;

type
  TRowExplanation = record
    { The share of each feature, for a step of one standard deviation }
    Effects: TDoubleArray;
    Intercept: Double;
    { The forecast of the simple model, and how well it describes the
      model around the row: 1 is perfect }
    Forecast, Fit: Double;
  end;

{ The rise of the error, the mean over Repeats; Spread is its standard
  deviation. The model must be fitted. }
function PermutationImportance(Model: TRegressor; const X: TMlMatrix;
  const Y: TDoubleArray; out Spread: TDoubleArray;
  Measure: TErrorMeasure = emMae; Repeats: Integer = 5;
  ASeed: UInt32 = 0): TDoubleArray;
{ The rise of the error on the test rows when a copy of the model is fitted
  without the column. The model itself is not changed. }
function DropColumnImportance(Model: TRegressor; const X: TMlMatrix;
  const Y: TDoubleArray; const XTest: TMlMatrix; const YTest: TDoubleArray;
  Measure: TErrorMeasure = emMae): TDoubleArray;

{ Values of a column to look at: all, or Count with equal distances between
  the lowest and the highest 5 percent }
function GridOf(const Values: TDoubleArray; Count: Integer = 100):
  TDoubleArray;
function PartialDependence(Model: TRegressor; const X: TMlMatrix;
  Column: Integer; const Values: TDoubleArray): TDoubleArray;
{ One column per value }
function ConditionalExpectation(Model: TRegressor; const X: TMlMatrix;
  Column: Integer; const Values: TDoubleArray): TMlMatrix;

{ Expected is the mean forecast over the training rows. For each row
  Expected + the sum over its columns is the forecast. }
function ShapValues(Model: TTreeEnsemble; const X: TMlMatrix;
  out Expected: Double): TMlMatrix;
{ The mean size of the shares of each feature }
function MeanSize(const Shares: TMlMatrix): TDoubleArray;

{ Train says how far the features spread; Row holds one value for each }
function ExplainRow(Model: TRegressor; const Train: TMlMatrix;
  const Row: TDoubleArray; Samples: Integer = 5000; ASeed: UInt32 = 0):
  TRowExplanation;

implementation

uses
  Math, StatsModels;

{ The error, turned round for the measure where higher is better }
function LossBy(const Y, Forecast: TDoubleArray;
  Measure: TErrorMeasure): Double;
begin
  Result := MachineLearning.MeasureError(Y, Forecast, Measure);
  if Measure = emR2 then
    Result := -Result;
end;

procedure CheckColumn(const X: TMlMatrix; Column: Integer);
begin
  if (Column < 0) or (Column > High(X)) then
    raise EMlError.CreateFmt('there is no column %d', [Column]);
end;

function PermutationImportance(Model: TRegressor; const X: TMlMatrix;
  const Y: TDoubleArray; out Spread: TDoubleArray;
  Measure: TErrorMeasure; Repeats: Integer; ASeed: UInt32): TDoubleArray;
  { entry point }
var
  R: TNumpyRandom;
  Shuffled: TMlMatrix;
  Order: TIntArray;
  Rises: TDoubleArray;
  First, Sum: Double;
  ColumnSeed: UInt32;
  J, K, I: Integer;
begin
  MachineLearning.CheckData(X, Y, nil);
  if Repeats < 1 then
    raise EMlError.Create('Repeats must be at least 1');
  { the error with the columns as they are }
  First := LossBy(Y, Model.Predict(X), Measure);
  NumpyRandom.Seed(R, ASeed);
  { every column gets the same random numbers, as in scikit-learn }
  ColumnSeed := NumpyRandom.RandInt(R, 0, Int64(2147483648));
  Result := nil;
  Spread := nil;
  SetLength(Result, Length(X));
  SetLength(Spread, Length(X));
  Rises := nil;
  SetLength(Rises, Repeats);
  for J := 0 to High(X) do
  begin
    NumpyRandom.Seed(R, ColumnSeed);
    Order := nil;
    SetLength(Order, Length(Y));
    for I := 0 to High(Order) do
      Order[I] := I;
    { only the list of columns is copied, so one column can be replaced }
    Shuffled := Copy(X);
    for K := 0 to Repeats - 1 do
    begin
      NumpyRandom.Shuffle(R, Order);
      { shuffling breaks the link between this feature and the target, but
        keeps its values }
      Shuffled[J] := MachineLearning.TakeValues(Shuffled[J], Order);
      Rises[K] := LossBy(Y, Model.Predict(Shuffled), Measure) - First;
    end;
    Result[J] := StatsModels.StatsMean(Rises);
    Sum := 0.0;
    for K := 0 to Repeats - 1 do
      { the deviation over the repeats }
      Sum := Sum + Sqr(Rises[K] - Result[J]);
    Spread[J] := Sqrt(Sum / Repeats);
  end;
end;

function DropColumnImportance(Model: TRegressor; const X: TMlMatrix;
  const Y: TDoubleArray; const XTest: TMlMatrix; const YTest: TDoubleArray;
  Measure: TErrorMeasure): TDoubleArray;  { entry point }
var
  Copied: TRegressor;
  Columns: TIntArray;
  First: Double;
  J, K: Integer;

  function Error(const Train, Test: TMlMatrix): Double;
  begin
    Copied := Model.Clone;
    try
      Copied.Fit(Train, Y);
      Result := LossBy(YTest, Copied.Predict(Test), Measure);
    finally
      Copied.Free;
    end;
  end;

begin
  MachineLearning.CheckData(X, Y, nil);
  MachineLearning.CheckData(XTest, YTest, nil);
  if (Length(X) < 2) or (Length(XTest) <> Length(X)) then
    raise EMlError.Create('there must be two columns or more, the same for ' +
      'training and test');
  { the model with all columns is the measure for the others }
  First := Error(X, XTest);
  Result := nil;
  SetLength(Result, Length(X));
  Columns := nil;
  SetLength(Columns, Length(X) - 1);
  for J := 0 to High(X) do
  begin
    for K := 0 to High(Columns) do
      { all columns but J }
      Columns[K] := K + Ord(K >= J);
    { above 0: the model gets worse without this column }
    Result[J] := Error(MachineLearning.TakeColumns(X, Columns),
      MachineLearning.TakeColumns(XTest, Columns)) - First;
  end;
end;

{ ---- Dependence on one feature ---- }

function GridOf(const Values: TDoubleArray; Count: Integer): TDoubleArray;
  { entry point }
var
  Order: TIntArray;
  Sorted: TDoubleArray;
  Low, High: Double;
  I, Unique: Integer;
begin
  if (Values = nil) or (Count < 2) then
    raise EMlError.Create('a grid needs values, and Count must be at ' +
      'least 2');
  for I := 0 to System.High(Values) do
    if Math.IsNan(Values[I]) then
      raise EMlError.Create('a grid cannot be built from missing values');
  { the different values in ascending order }
  Order := StatsModels.StatsArgSort(Values);
  Sorted := MachineLearning.TakeValues(Values, Order);
  Result := nil;
  SetLength(Result, Length(Sorted));
  Unique := 0;
  for I := 0 to System.High(Sorted) do
    if (I = 0) or (Sorted[I] <> Sorted[I - 1]) then
    begin
      Result[Unique] := Sorted[I];
      Inc(Unique);
    end;
  SetLength(Result, Unique);
  { few different values: take them all }
  if Unique < Count then
    Exit;
  { leave out the tails, where there are few rows }
  Low := MachineLearning.Quantile(Values, 0.05);
  High := MachineLearning.Quantile(Values, 0.95);
  if Low = High then
    raise EMlError.Create('nearly all values are the same: there is no ' +
      'range to look at');
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I] := Low + I * ((High - Low) / (Count - 1));
  { exactly the end, without rounding }
  Result[Count - 1] := High;
end;

function ConditionalExpectation(Model: TRegressor; const X: TMlMatrix;
  Column: Integer; const Values: TDoubleArray): TMlMatrix;  { entry point }
var
  Changed: TMlMatrix;
  I, K, Rows: Integer;
begin
  Rows := MachineLearning.MatrixRows(X);
  CheckColumn(X, Column);
  Changed := Copy(X);
  Result := nil;
  SetLength(Result, Length(Values));
  for K := 0 to High(Values) do
  begin
    Changed[Column] := nil;
    SetLength(Changed[Column], Rows);
    for I := 0 to Rows - 1 do
      { all rows get the same value in this column, everything else stays }
      Changed[Column][I] := Values[K];
    Result[K] := Model.Predict(Changed);
  end;
end;

function PartialDependence(Model: TRegressor; const X: TMlMatrix;
  Column: Integer; const Values: TDoubleArray): TDoubleArray;
var
  Curves: TMlMatrix;
  K: Integer;
begin
  Curves := ConditionalExpectation(Model, X, Column, Values);
  Result := nil;
  SetLength(Result, Length(Curves));
  for K := 0 to High(Curves) do
    { the mean of the curves of all rows }
    Result[K] := StatsModels.StatsMean(Curves[K]);
end;

{ ---- SHAP ---- }

type
  { One step on the way from the root to a leaf }
  TStep = record
    Feature: Integer;
    Without: Double;    { the share of the rows that come this way if the
                          feature is unknown }
    With_: Double;      { 1 if the row itself comes this way, else 0 }
    Weight: Double;
  end;
  TPath = array of TStep;

procedure Extend(var Path: TPath; Without, With_: Double; Feature: Integer);
var
  Last, I: Integer;
begin
  Last := Length(Path);
  SetLength(Path, Last + 1);
  Path[Last].Feature := Feature;
  Path[Last].Without := Without;
  Path[Last].With_ := With_;
  { the first step has the full weight, later ones get theirs below }
  Path[Last].Weight := Ord(Last = 0);
  for I := Last - 1 downto 0 do
  begin
    Path[I + 1].Weight := Path[I + 1].Weight +
      { the weights stand for sets of features of each size, with and without
        the new one }
      With_ * Path[I].Weight * (I + 1) / (Last + 1);
    Path[I].Weight := Without * Path[I].Weight * (Last - I) / (Last + 1);
  end;
end;

{ Undo Extend for the step Index }
procedure Unwind(var Path: TPath; Index: Integer);
var
  Next, Held, Without, With_: Double;
  Last, I: Integer;
begin
  Last := High(Path);
  Without := Path[Index].Without;
  With_ := Path[Index].With_;
  Next := Path[Last].Weight;
  for I := Last - 1 downto 0 do
    { the row can come this way; otherwise only the other part of Extend was
      there }
    if With_ <> 0.0 then
    begin
      Held := Path[I].Weight;
      Path[I].Weight := Next * (Last + 1) / ((I + 1) * With_);
      Next := Held - Path[I].Weight * Without * (Last - I) / (Last + 1);
    end
    else
      Path[I].Weight := Path[I].Weight * (Last + 1) / (Without * (Last - I));
  { close the gap in the list, while the weights already fit }
  for I := Index to Last - 1 do
  begin
    Path[I].Feature := Path[I + 1].Feature;
    Path[I].Without := Path[I + 1].Without;
    Path[I].With_ := Path[I + 1].With_;
  end;
  SetLength(Path, Last);
end;

{ the sum of the weights after Unwind, without changing the path }
function UnwoundSum(const Path: TPath; Index: Integer): Double;
var
  Next, Part, Without, With_: Double;
  Last, I: Integer;
begin
  Last := High(Path);
  Without := Path[Index].Without;
  With_ := Path[Index].With_;
  Next := Path[Last].Weight;
  Result := 0.0;
  for I := Last - 1 downto 0 do
    if With_ <> 0.0 then
    begin
      Part := Next * (Last + 1) / ((I + 1) * With_);
      Result := Result + Part;
      Next := Path[I].Weight - Part * Without * (Last - I) / (Last + 1);
    end
    else
      Result := Result + Path[I].Weight * (Last + 1) / (Without * (Last - I));
end;

type
  TShapWalk = record
    Tree: TRegressionTree;
    Row: TDoubleArray;
    Shares: TDoubleArray;
  end;

procedure Walk(var W: TShapWalk; Node: Integer; Path: TPath;
  Without, With_: Double; Feature: Integer);
var
  Hot, Cold, I: Integer;
  BeforeWithout, BeforeWith: Double;
begin
  { a copy of its own, as both sides change the path }
  SetLength(Path, Length(Path));
  Extend(Path, Without, With_, Feature);
  if W.Tree[Node].Feature < 0 then
  begin
    { at a leaf every feature on the way gets its share; step 0 is the root
      and has none }
    for I := 1 to High(Path) do
      W.Shares[Path[I].Feature] := W.Shares[Path[I].Feature] +
        UnwoundSum(Path, I) * (Path[I].With_ - Path[I].Without) *
        W.Tree[Node].Value;
    Exit;
  end;
  { the hot side is the one the row takes }
  if MlTree.GoesLeft(W.Tree[Node], W.Row[W.Tree[Node].Feature]) then
  begin
    Hot := W.Tree[Node].Left;
    Cold := W.Tree[Node].Right;
  end
  else
  begin
    Hot := W.Tree[Node].Right;
    Cold := W.Tree[Node].Left;
  end;
  BeforeWithout := 1.0;
  BeforeWith := 1.0;
  { a feature that was asked before counts once: take its step back and join
    it to the new one }
  for I := 1 to High(Path) do
    if Path[I].Feature = W.Tree[Node].Feature then
    begin
      BeforeWithout := Path[I].Without;
      BeforeWith := Path[I].With_;
      Unwind(Path, I);
      Break;
    end;
  { a side without rows has no share }
  if W.Tree[Hot].Cover > 0.0 then
    Walk(W, Hot, Path, BeforeWithout * W.Tree[Hot].Cover /
      W.Tree[Node].Cover, BeforeWith, W.Tree[Node].Feature);
  { the row does not come this way, but it would for an unknown feature }
  if W.Tree[Cold].Cover > 0.0 then
    Walk(W, Cold, Path, BeforeWithout * W.Tree[Cold].Cover /
      W.Tree[Node].Cover, 0.0, W.Tree[Node].Feature);
end;

function ShapValues(Model: TTreeEnsemble; const X: TMlMatrix;
  out Expected: Double): TMlMatrix;  { entry point }
var
  W: TShapWalk;
  T, I, J: Integer;
  Value: Double;
begin
  Model.CheckFitted(X);
  Result := nil;
  SetLength(Result, Length(X));
  for J := 0 to High(X) do
    SetLength(Result[J], Length(X[0]));
  { the forecast if nothing is known: the mean of all leaves, by their rows }
  Expected := Model.Base;
  for T := 0 to High(Model.Trees) do
    for I := 0 to High(Model.Trees[T]) do
      if Model.Trees[T][I].Feature < 0 then
        Expected := Expected + Model.Factor * Model.Trees[T][I].Value *
          Model.Trees[T][I].Cover / Model.Trees[T][0].Cover;
  W := Default(TShapWalk);
  SetLength(W.Row, Length(X));
  for I := 0 to High(X[0]) do
  begin
    for J := 0 to High(X) do
    begin
      Value := X[J][I];
      { the trees were grown with single precision, so the row is rounded
        alike }
      if Model.SinglePrecision and not Math.IsNan(Value) then
        Value := Single(Value);
      W.Row[J] := Value;
    end;
    W.Shares := nil;
    SetLength(W.Shares, Length(X));
    for T := 0 to High(Model.Trees) do
    begin
      W.Tree := Model.Trees[T];
      { no feature belongs to the root, hence -1 }
      Walk(W, 0, nil, 1.0, 1.0, -1);
    end;
    for J := 0 to High(X) do
      Result[J][I] := Model.Factor * W.Shares[J];
  end;
end;

function MeanSize(const Shares: TMlMatrix): TDoubleArray;  { entry point }
var
  I, J, Rows: Integer;
begin
  Rows := MachineLearning.MatrixRows(Shares);
  Result := nil;
  SetLength(Result, Length(Shares));
  for J := 0 to High(Shares) do
  begin
    for I := 0 to Rows - 1 do
      { the size matters, not the direction }
      Result[J] := Result[J] + Abs(Shares[J][I]);
    Result[J] := Result[J] / Rows;
  end;
end;

{ ---- LIME ---- }

function ExplainRow(Model: TRegressor; const Train: TMlMatrix;
  const Row: TDoubleArray; Samples: Integer; ASeed: UInt32):
  TRowExplanation;  { entry point }
var
  R: TNumpyRandom;
  Scaler: TScaler;
  Simple: TRidge;
  Scaled, Around: TMlMatrix;
  Forecast, Near, Fitted: TDoubleArray;
  Mean, Total, Residual, Whole, Distance, Width: Double;
  I, J: Integer;
begin
  if (Length(Row) <> Length(Train)) or (Row = nil) or (Samples < 2) then
    raise EMlError.Create('Row needs one value per column, and Samples ' +
      'must be at least 2');
  MachineLearning.CheckNoMissing(Train);
  Scaler := nil;
  Simple := nil;
  try
    Scaler := TScaler.Create(skStandard);
    Scaler.Fit(Train);
    NumpyRandom.Seed(R, ASeed);
    Around := nil;
    SetLength(Around, Length(Train));
    for J := 0 to High(Train) do
      SetLength(Around[J], Samples);
    { random rows around, with the mean and the deviation of each column }
    for I := 0 to Samples - 1 do
      for J := 0 to High(Train) do
        Around[J][I] := NumpyRandom.StandardNormal(R) * Scaler.Scale[J] +
          Scaler.Center[J];
    for J := 0 to High(Train) do
      { sample 0 is the row itself }
      Around[J][0] := Row[J];
    Forecast := Model.Predict(Around);
    Scaled := Scaler.Transform(Around);
    { the closer to the row, the more a sample counts }
    { the usual width of the lime package }
    Width := 0.75 * Sqrt(Length(Train));
    Near := nil;
    SetLength(Near, Samples);
    for I := 0 to Samples - 1 do
    begin
      Distance := 0.0;
      for J := 0 to High(Train) do
        Distance := Distance + Sqr(Scaled[J][I] - Scaled[J][0]);
      Near[I] := Exp(-Math.Min(700.0, 0.5 * Distance / Sqr(Width)));
    end;
    { a simple model that holds only near the row }
    Simple := TRidge.Create(1.0);
    Simple.Fit(Scaled, Forecast, Near);
    Fitted := Simple.Predict(Scaled);
    Result.Effects := Copy(Simple.Coef);
    Result.Intercept := Simple.Intercept;
    Result.Forecast := Fitted[0];
    { how well the simple model follows the real one, weighted by closeness }
    Mean := 0.0;
    Total := 0.0;
    for I := 0 to Samples - 1 do
    begin
      Mean := Mean + Near[I] * Forecast[I];
      Total := Total + Near[I];
    end;
    Mean := Mean / Total;
    Residual := 0.0;
    Whole := 0.0;
    for I := 0 to Samples - 1 do
    begin
      Residual := Residual + Near[I] * Sqr(Forecast[I] - Fitted[I]);
      Whole := Whole + Near[I] * Sqr(Forecast[I] - Mean);
    end;
    Result.Fit := 1.0;
    if Whole > 0.0 then
      Result.Fit := 1.0 - Residual / Whole;
  finally
    Simple.Free;
    Scaler.Free;
  end;
end;

end.
