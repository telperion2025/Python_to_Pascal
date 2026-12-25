unit MachineLearning;

{ MachineLearning - regression models, and what goes around them.

  What "Modern Time Series Forecasting with Python" takes from
  scikit-learn, category_encoders and LightGBM to forecast with machine
  learning. This unit has the parts that all models share; the models are in
  units of their own:

    MlLinear    least squares, ridge, lasso, elastic net
    MlTree      decision tree, random forest, isolation forest
    MlBoost     gradient boosting as LightGBM does it
    MlNgboost   gradient boosting that forecasts a distribution
    MlCluster   k-means, t-SNE, dynamic time warping
    MlSearch    grid search, random search, tree-structured Parzen estimator
    MlInspect   which feature matters, and how

  Every model is a TRegressor and is used the same way:

    Model := MlTree.TRandomForest.Create;
    try
      Model.Fit(X, Y);
      Forecast := Model.Predict(XTest);
    finally
      Model.Free;
    end;

  X is an array of columns, one array per feature, as in StatsModels. NaN is
  a missing value. TablesLearn takes X and Y out of a table.

  TPipeline puts a model behind the preparation of its features: fill what is
  missing, scale, fit. That is the MLModel class with its ModelConfig and
  MissingValueConfig in the book.

  Written after the documented behaviour of scikit-learn 1.10 and
  category_encoders 2.13 and checked against them; no source of them is
  translated in this unit (MlTree and MlBoost differ).

  Differences from Python:
    - A column that a scaler finds constant is only centred, as in
      scikit-learn; a column without any value stays missing.
    - The robust scaler takes the quartiles of the values that are there.
    - One-hot codes are 0 and 1 in one column per category. The first column
      can be left out, which makes them dummy variables.
    - Categories are texts. An empty text is a category like any other.

  Not here: classification, sparse matrices, models with several targets
  (fit one model per target), models saved to files.

  Goldens: src/machinelearning_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, StatsModels, NumpyRandom;

type
  EMlError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;
  TIntArray = PyTypes.TIntArray;
  TStringArray = PyTypes.TStringArray;
  { Columns, each with one value per row }
  TMlMatrix = StatsModels.TStatsMatrix;

  { A model that forecasts a number from features }
  TRegressor = class
  public
    { Learn Y from X. W: the weight of each row, nil: all the same. }
    procedure Fit(const X: TMlMatrix; const Y: TDoubleArray;
      const W: TDoubleArray = nil); virtual; abstract;
    function Predict(const X: TMlMatrix): TDoubleArray; virtual; abstract;
    { How much each feature contributes to the fitted model; nil for a model
      that has no such measure of its own }
    function Importance: TDoubleArray; virtual;
    { The same settings, nothing learned. The caller frees it. }
    function Clone: TRegressor; virtual; abstract;
  end;

  TScalerKind = (
    skNone,
    skStandard,    { mean 0, standard deviation 1 }
    skMinMax,      { from 0 to 1 }
    skRobust);     { median 0, distance of the quartiles 1 }

  { Puts columns on a common scale. Missing values stay missing. }
  TScaler = class
  private
    FKind: TScalerKind;
    FCenter, FScale: TDoubleArray;
    procedure CheckColumns(const X: TMlMatrix);
  public
    constructor Create(AKind: TScalerKind = skStandard);
    procedure Fit(const X: TMlMatrix);
    function Transform(const X: TMlMatrix): TMlMatrix;
    function Inverse(const X: TMlMatrix): TMlMatrix;
    property Kind: TScalerKind read FKind;
    { Transform gives (x - Center) / Scale }
    property Center: TDoubleArray read FCenter;
    property Scale: TDoubleArray read FScale;
  end;

  TEncoderKind = (
    ekOrdinal,     { 1, 2, 3 in the order of appearance; unknown: -1 }
    ekOneHot,      { one column per category; unknown: all 0 }
    ekCount,       { how often it occurs; unknown: 0 }
    ekFrequency,   { its share of all rows; unknown: 0 }
    ekTarget);     { the mean of Y for it, drawn to the overall mean }

  { Turns a column of categories into numbers }
  TCategoryEncoder = class
  private
    FKind: TEncoderKind;
    FCategories: TStringArray;
    FValues: TDoubleArray;
    FUnknown: Double;
  public
    { ekTarget: with MinSamplesLeaf rows a category's own mean counts half;
      the smaller Smoothing, the faster the change around that number }
    MinSamplesLeaf: Double;
    Smoothing: Double;
    { ekOneHot: no column for the first category }
    DropFirst: Boolean;
    constructor Create(AKind: TEncoderKind);
    { Y is needed for ekTarget only }
    procedure Fit(const Values: TStringArray; const Y: TDoubleArray = nil);
    { ekOneHot gives several columns, the others one }
    function Transform(const Values: TStringArray): TMlMatrix;
    { The names of these columns: Prefix, or Prefix_Category }
    function Names(const Prefix: string): TStringArray;
    property Kind: TEncoderKind read FKind;
    { In the order of appearance }
    property Categories: TStringArray read FCategories;
  end;

  TFillKind = (
    fkNone,
    fkMean,        { the mean of the rows that Fit has seen }
    fkZero,
    fkForward,     { the last value before, then the mean }
    fkBackward);   { the first value after, then the mean }
  TFillKinds = array of TFillKind;

  { Fills what is missing, scales, and hands the result to a model }
  TPipeline = class(TRegressor)
  private
    FModel: TRegressor;
    FScaler: TScaler;
    FScaling: TScalerKind;
    FFills: TFillKinds;
    FMeans: TDoubleArray;
    function Prepare(const X: TMlMatrix): TMlMatrix;
  public
    { Fills: one per column, one for all columns, or nil for none. The
      pipeline frees the model. }
    constructor Create(AModel: TRegressor; AScaling: TScalerKind;
      const AFills: array of TFillKind);
    destructor Destroy; override;
    procedure Fit(const X: TMlMatrix; const Y: TDoubleArray;
      const W: TDoubleArray = nil); override;
    function Predict(const X: TMlMatrix): TDoubleArray; override;
    function Importance: TDoubleArray; override;
    function Clone: TRegressor; override;
    property Model: TRegressor read FModel;
  end;

  TErrorMeasure = (
    emMae,         { mean absolute error }
    emMse,         { mean squared error }
    emRmse,        { its square root }
    emMape,        { mean absolute error relative to the value }
    emMedianAe,    { median absolute error }
    emR2);         { share of the variance explained: higher is better }

  { The rows of one round of a validation }
  TFold = record
    Train, Test: TIntArray;
  end;
  TFolds = array of TFold;

{ ---- Matrices ---- }

function MatrixRows(const X: TMlMatrix): Integer;
{ These rows of a matrix, or of a column }
function TakeRows(const X: TMlMatrix; const Rows: TIntArray): TMlMatrix;
function TakeValues(const Y: TDoubleArray;
  const Rows: TIntArray): TDoubleArray;
{ These columns }
function TakeColumns(const X: TMlMatrix; const Columns: TIntArray): TMlMatrix;
{ The columns of A, then those of B }
function JoinColumns(const A, B: TMlMatrix): TMlMatrix;
{ Raises EMlError unless all columns have as many rows as Y and W }
procedure CheckData(const X: TMlMatrix; const Y, W: TDoubleArray);
{ Raises EMlError on a value that is missing or infinite }
procedure CheckNoMissing(const X: TMlMatrix);

{ ---- Errors ---- }

function MeasureError(const Actual, Forecast: TDoubleArray;
  Measure: TErrorMeasure): Double;
{ The mean loss of a forecast of the quantile Q }
function PinballLoss(const Actual, Forecast: TDoubleArray;
  Q: Double): Double;

{ ---- Validation ---- }

{ Count rows in Splits parts; each is the test part once }
function KFold(Count, Splits: Integer): TFolds;
{ The same with the rows in the random order of KFold(shuffle=True) }
function KFoldShuffled(Count, Splits: Integer; ASeed: UInt32): TFolds;
{ Each test part lies after its training rows. TestSize 0: Count divided by
  Splits + 1; MaxTrain 0: all rows before; Gap: rows left out between. }
function TimeSeriesSplit(Count, Splits: Integer; MaxTrain: Integer = 0;
  TestSize: Integer = 0; Gap: Integer = 0): TFolds;
{ The error of the model in each fold; the model itself stays unfitted }
function CrossValidate(Model: TRegressor; const X: TMlMatrix;
  const Y: TDoubleArray; const Folds: TFolds;
  Measure: TErrorMeasure = emMae): TDoubleArray;
{ Forecasts for all rows, each from a model that has not seen it. NaN for
  rows that are in no test part. }
function CrossValPredict(Model: TRegressor; const X: TMlMatrix;
  const Y: TDoubleArray; const Folds: TFolds): TDoubleArray;

{ The value below which the share Q of the values lies, with straight lines
  between the values as numpy.percentile draws them }
function Quantile(const Values: TDoubleArray; Q: Double): Double;

implementation

uses
  Math, MathX, HashMap;

{ ---- Matrices ---- }

function MatrixRows(const X: TMlMatrix): Integer;
begin
  { a matrix is a list of columns, so the first column knows the number of
    rows }
  if Length(X) = 0 then
    Result := 0
  else
    Result := Length(X[0]);
end;

function TakeValues(const Y: TDoubleArray;
  const Rows: TIntArray): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Rows));
  for I := 0 to High(Rows) do
    Result[I] := Y[Rows[I]];
end;

function TakeRows(const X: TMlMatrix; const Rows: TIntArray): TMlMatrix;
var
  J: Integer;
begin
  Result := nil;
  SetLength(Result, Length(X));
  for J := 0 to High(X) do
    Result[J] := TakeValues(X[J], Rows);
end;

function TakeColumns(const X: TMlMatrix; const Columns: TIntArray): TMlMatrix;
var
  J: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Columns));
  for J := 0 to High(Columns) do
    { the columns are shared, not copied; the models never write into them }
    Result[J] := X[Columns[J]];
end;

function JoinColumns(const A, B: TMlMatrix): TMlMatrix;
var
  J: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A) + Length(B));
  for J := 0 to High(A) do
    Result[J] := A[J];
  for J := 0 to High(B) do
    Result[Length(A) + J] := B[J];
end;

procedure CheckData(const X: TMlMatrix; const Y, W: TDoubleArray);
  { entry point }
var
  I, J: Integer;
begin
  if Length(X) = 0 then
    raise EMlError.Create('a model needs at least one feature');
  if Length(Y) = 0 then
    raise EMlError.Create('a model needs at least one row');
  for J := 0 to High(X) do
    if Length(X[J]) <> Length(Y) then
      raise EMlError.CreateFmt('column %d has %d rows, the target %d',
        [J, Length(X[J]), Length(Y)]);
  if (W <> nil) and (Length(W) <> Length(Y)) then
    raise EMlError.CreateFmt('%d weights for %d rows',
      [Length(W), Length(Y)]);
  { a missing target cannot teach anything; missing features are the matter of
    the model }
  for I := 0 to High(Y) do
    if Math.IsNan(Y[I]) or Math.IsInfinite(Y[I]) then
      raise EMlError.CreateFmt('row %d of the target has no finite value',
        [I]);
  for I := 0 to High(W) do
    { written so that a weight of 0 is allowed: such a row counts for nothing
      }
    if Math.IsNan(W[I]) or Math.IsInfinite(W[I]) or (W[I] < 0.0) then
      raise EMlError.CreateFmt('weight %d is not a finite number from 0 on',
        [I]);
end;

procedure CheckNoMissing(const X: TMlMatrix);  { entry point }
var
  I, J: Integer;
begin
  for J := 0 to High(X) do
    for I := 0 to High(X[J]) do
      if Math.IsNan(X[J][I]) or Math.IsInfinite(X[J][I]) then
        raise EMlError.CreateFmt(
          'row %d of column %d has no finite value; fill it first', [I, J]);
end;

function Quantile(const Values: TDoubleArray; Q: Double): Double;
  { entry point }
var
  Order: TIntArray;
  Position, Low, Part: Double;
  I: Integer;
begin
  if Length(Values) = 0 then
    raise EMlError.Create('there is no quantile of nothing');
  if not ((Q >= 0.0) and (Q <= 1.0)) then
    raise EMlError.Create('a quantile lies between 0 and 1');
  Order := StatsModels.StatsArgSort(Values);
  { the place may lie between two values, as in numpy }
  Position := Q * High(Values);
  I := Trunc(Position);
  Low := Values[Order[I]];
  if I = High(Values) then
    { the largest value has no neighbour above }
    Exit(Low);
  Part := Position - I;
  { start from the closer end, as numpy does, so that the digits agree }
  if Part < 0.5 then
    Result := Low + (Values[Order[I + 1]] - Low) * Part
  else
    Result := Values[Order[I + 1]] -
      (Values[Order[I + 1]] - Low) * (1.0 - Part);
end;

{ ---- TRegressor ---- }

function TRegressor.Importance: TDoubleArray;
begin
  Result := nil;
end;

{ ---- TScaler ---- }

constructor TScaler.Create(AKind: TScalerKind);
begin
  inherited Create;
  FKind := AKind;
end;

{ The values of a column that are not missing }
function Present(const Column: TDoubleArray): TDoubleArray;
var
  I, N: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Column));
  N := 0;
  for I := 0 to High(Column) do
    if not Math.IsNan(Column[I]) then
    begin
      Result[N] := Column[I];
      Inc(N);
    end;
  SetLength(Result, N);
end;

procedure TScaler.Fit(const X: TMlMatrix);
var
  Values: TDoubleArray;
  Mean, Sum, Smallest, Largest: Double;
  I, J: Integer;
begin
  SetLength(FCenter, Length(X));
  SetLength(FScale, Length(X));
  for J := 0 to High(X) do
  begin
    { without a change by default: (x - 0) / 1 }
    FCenter[J] := 0.0;
    FScale[J] := 1.0;
    Values := Present(X[J]);
    if (Length(Values) = 0) or (FKind = skNone) then
      Continue;
    case FKind of
      skStandard:
        begin
          Mean := StatsModels.StatsMean(Values);
          Sum := 0.0;
          for I := 0 to High(Values) do
            Sum := Sum + Sqr(Values[I] - Mean);
          FCenter[J] := Mean;
          { divided by N, not N - 1, as in scikit-learn }
          FScale[J] := Sqrt(Sum / Length(Values));
        end;
      skMinMax:
        begin
          Smallest := Values[0];
          Largest := Values[0];
          for I := 1 to High(Values) do
          begin
            if Values[I] < Smallest then
              Smallest := Values[I];
            if Values[I] > Largest then
              Largest := Values[I];
          end;
          FCenter[J] := Smallest;
          FScale[J] := Largest - Smallest;
        end;
      skRobust:
        begin
          FCenter[J] := StatsModels.StatsMedian(Values);
          { the middle half of the values, on which outliers have no influence
            }
          FScale[J] := Quantile(Values, 0.75) - Quantile(Values, 0.25);
        end;
    end;
    { rounding leaves a constant column with a tiny deviation }
    if FScale[J] <= 1e-15 * Math.Max(1.0, Abs(FCenter[J])) then
      { a constant column becomes 0 and is not divided by 0 }
      FScale[J] := 1.0;
  end;
end;

procedure TScaler.CheckColumns(const X: TMlMatrix);
begin
  if Length(X) <> Length(FScale) then
    raise EMlError.CreateFmt('the scaler was fitted to %d columns, not %d',
      [Length(FScale), Length(X)]);
end;

function TScaler.Transform(const X: TMlMatrix): TMlMatrix;  { entry point }
var
  I, J: Integer;
begin
  CheckColumns(X);
  Result := nil;
  SetLength(Result, Length(X));
  for J := 0 to High(X) do
  begin
    SetLength(Result[J], Length(X[J]));
    for I := 0 to High(X[J]) do
      if Math.IsNan(X[J][I]) then
        Result[J][I] := MathX.NaN
      else
        Result[J][I] := (X[J][I] - FCenter[J]) / FScale[J];
  end;
end;

function TScaler.Inverse(const X: TMlMatrix): TMlMatrix;  { entry point }
var
  I, J: Integer;
begin
  CheckColumns(X);
  Result := nil;
  SetLength(Result, Length(X));
  for J := 0 to High(X) do
  begin
    SetLength(Result[J], Length(X[J]));
    for I := 0 to High(X[J]) do
      if Math.IsNan(X[J][I]) then
        Result[J][I] := MathX.NaN
      else
        Result[J][I] := X[J][I] * FScale[J] + FCenter[J];
  end;
end;

{ ---- TCategoryEncoder ---- }

constructor TCategoryEncoder.Create(AKind: TEncoderKind);
begin
  inherited Create;
  FKind := AKind;
  { the defaults of the category_encoders package }
  MinSamplesLeaf := 20.0;
  Smoothing := 10.0;
end;

{ For each value the number of its category, -1 if it is not in the list.
  With Grow the list takes up what it does not have. }
function CategoryCodes(const Values: TStringArray; var List: TStringArray;
  Grow: Boolean): TIntArray;
var
  Map: HashMap.THashMap;
  Slot: Double;
  I, Count, Code: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Values));
  Count := Length(List);
  { a hash map from the text to its number, so that long lists stay fast }
  HashMap.HashMapInit(Map);
  for I := 0 to High(List) do
    HashMap.HashMapPutString(Map, List[I], I);
  for I := 0 to High(Values) do
  begin
    if HashMap.HashMapGetString(Map, Values[I], Slot) then
      Code := Round(Slot)
    else
    begin
      Code := -1;
      if Grow then
      begin
        Code := Count;
        { more room than needed, so that the list is not copied for each new
          entry }
        if Count = Length(List) then
          SetLength(List, 2 * Count + 8);
        List[Count] := Values[I];
        Inc(Count);
        HashMap.HashMapPutString(Map, Values[I], Code);
      end;
    end;
    Result[I] := Code;
  end;
  { cut the spare room off }
  SetLength(List, Count);
end;

procedure TCategoryEncoder.Fit(const Values: TStringArray;
  const Y: TDoubleArray);  { entry point }
var
  Codes, Counts: TIntArray;
  Sums: TDoubleArray;
  Mean, Share: Double;
  I: Integer;
begin
  if Length(Values) = 0 then
    raise EMlError.Create('an encoder needs at least one row');
  if (FKind = ekTarget) and (Length(Y) <> Length(Values)) then
    raise EMlError.CreateFmt('target encoding needs a target for each of ' +
      'the %d rows', [Length(Values)]);
  if (FKind = ekTarget) and not (Smoothing > 0.0) then
    raise EMlError.Create('Smoothing must be above 0');
  { the numbers follow the order in which the categories appear }
  FCategories := nil;
  Codes := CategoryCodes(Values, FCategories, True);
  FValues := nil;
  SetLength(FValues, Length(FCategories));
  { stands for a category that Fit has not seen }
  FUnknown := 0.0;
  Counts := nil;
  SetLength(Counts, Length(FCategories));
  for I := 0 to High(Codes) do
    Inc(Counts[Codes[I]]);
  case FKind of
    ekOrdinal:
      begin
        FUnknown := -1.0;
        for I := 0 to High(FValues) do
          { the numbers start at 1 }
          FValues[I] := I + 1;
      end;
    ekOneHot: ;
    ekCount:
      for I := 0 to High(FValues) do
        FValues[I] := Counts[I];
    ekFrequency:
      for I := 0 to High(FValues) do
        FValues[I] := Counts[I] / Length(Values);
    ekTarget:
      begin
        Mean := StatsModels.StatsMean(Y);
        FUnknown := Mean;
        Sums := nil;
        SetLength(Sums, Length(FCategories));
        for I := 0 to High(Codes) do
          Sums[Codes[I]] := Sums[Codes[I]] + Y[I];
        for I := 0 to High(FValues) do
        begin
          { the more rows a category has, the more its own mean counts; the
            rest comes from the overall mean }
          Share := 1.0 / (1.0 + Exp(Math.Min(700.0,
            (MinSamplesLeaf - Counts[I]) / Smoothing)));
          FValues[I] := Mean * (1.0 - Share) + Sums[I] / Counts[I] * Share;
        end;
      end;
  end;
end;

function TCategoryEncoder.Transform(const Values: TStringArray): TMlMatrix;
  { entry point }
var
  Known: TStringArray;
  Codes: TIntArray;
  I, J, First: Integer;
begin
  if Length(FCategories) = 0 then
    raise EMlError.Create('the encoder is not fitted yet');
  Known := FCategories;
  { without Grow, what is not in the list gets -1 }
  Codes := CategoryCodes(Values, Known, False);
  Result := nil;
  if FKind = ekOneHot then
  begin
    { the first column can be left out, as it follows from the others }
    First := Ord(DropFirst);
    SetLength(Result, Length(FCategories) - First);
    for J := 0 to High(Result) do
    begin
      SetLength(Result[J], Length(Values));
      for I := 0 to High(Values) do
        { an unknown category gives 0 in every column }
        Result[J][I] := Ord(Codes[I] = J + First);
    end;
    Exit;
  end;
  SetLength(Result, 1);
  SetLength(Result[0], Length(Values));
  for I := 0 to High(Values) do
    if Codes[I] < 0 then
      Result[0][I] := FUnknown
    else
      Result[0][I] := FValues[Codes[I]];
end;

function TCategoryEncoder.Names(const Prefix: string): TStringArray;
var
  J, First: Integer;
begin
  Result := nil;
  if FKind <> ekOneHot then
  begin
    SetLength(Result, 1);
    Result[0] := Prefix;
    Exit;
  end;
  First := Ord(DropFirst);
  SetLength(Result, Math.Max(0, Length(FCategories) - First));
  for J := 0 to High(Result) do
    Result[J] := Prefix + '_' + FCategories[J + First];
end;

{ ---- TPipeline ---- }

constructor TPipeline.Create(AModel: TRegressor; AScaling: TScalerKind;
  const AFills: array of TFillKind);
var
  I: Integer;
begin
  inherited Create;
  FModel := AModel;
  FScaling := AScaling;
  { the pipeline owns the model and the scaler and frees both }
  FScaler := TScaler.Create(AScaling);
  SetLength(FFills, Length(AFills));
  for I := 0 to High(AFills) do
    FFills[I] := AFills[I];
end;

destructor TPipeline.Destroy;
begin
  FScaler.Free;
  FModel.Free;
  inherited Destroy;
end;

function TPipeline.Prepare(const X: TMlMatrix): TMlMatrix;
var
  Kind: TFillKind;
  Last: Double;
  I, J: Integer;
begin
  { the means exist only after Fit, one for each column }
  if Length(X) <> Length(FMeans) then
    raise EMlError.CreateFmt('the model was fitted to %d columns, not %d',
      [Length(FMeans), Length(X)]);
  Result := nil;
  SetLength(Result, Length(X));
  for J := 0 to High(X) do
  begin
    Kind := fkNone;
    { one kind of filling is meant for all columns }
    if Length(FFills) = 1 then
      Kind := FFills[0]
    else if Length(FFills) > 1 then
      Kind := FFills[J];
    if Kind = fkNone then
    begin
      Result[J] := X[J];
      Continue;
    end;
    { a copy, so that the matrix of the caller stays as it is }
    Result[J] := Copy(X[J]);
    Last := MathX.NaN;
    { carry the last known value on }
    if Kind = fkForward then
      for I := 0 to High(Result[J]) do
        if Math.IsNan(Result[J][I]) then
          Result[J][I] := Last
        else
          Last := Result[J][I];
    { the same, from the end }
    if Kind = fkBackward then
      for I := High(Result[J]) downto 0 do
        if Math.IsNan(Result[J][I]) then
          Result[J][I] := Last
        else
          Last := Result[J][I];
    { what is still missing: the start of a forward filling, or a filling with
      the mean or 0 }
    if Kind = fkZero then
      Last := 0.0
    else
      Last := FMeans[J];
    for I := 0 to High(Result[J]) do
      if Math.IsNan(Result[J][I]) then
        Result[J][I] := Last;
  end;
end;

procedure TPipeline.Fit(const X: TMlMatrix; const Y: TDoubleArray;
  const W: TDoubleArray);  { entry point }
var
  Ready: TMlMatrix;
  Values: TDoubleArray;
  J: Integer;
begin
  CheckData(X, Y, W);
  if (Length(FFills) > 1) and (Length(FFills) <> Length(X)) then
    raise EMlError.CreateFmt('%d kinds of filling for %d columns',
      [Length(FFills), Length(X)]);
  SetLength(FMeans, Length(X));
  for J := 0 to High(X) do
  begin
    Values := Present(X[J]);
    if Length(Values) = 0 then
      { a column without any value is filled with 0 }
      FMeans[J] := 0.0
    else
      FMeans[J] := StatsModels.StatsMean(Values);
  end;
  { fill first, then scale: the scaler must see what the model will see }
  Ready := Prepare(X);
  if FScaling <> skNone then
  begin
    { the scale comes from the training rows only, so nothing leaks from the
      test }
    FScaler.Fit(Ready);
    Ready := FScaler.Transform(Ready);
  end;
  FModel.Fit(Ready, Y, W);
end;

function TPipeline.Predict(const X: TMlMatrix): TDoubleArray;
var
  Ready: TMlMatrix;
begin
  { the means and scales of the training, not those of the new rows }
  Ready := Prepare(X);
  if FScaling <> skNone then
    Ready := FScaler.Transform(Ready);
  Result := FModel.Predict(Ready);
end;

function TPipeline.Importance: TDoubleArray;
begin
  Result := FModel.Importance;
end;

function TPipeline.Clone: TRegressor;
begin
  { a copy with the same settings, but not fitted }
  Result := TPipeline.Create(FModel.Clone, FScaling, FFills);
end;

{ ---- Errors ---- }

procedure CheckPair(const Actual, Forecast: TDoubleArray);
begin
  if Length(Actual) = 0 then
    raise EMlError.Create('there is no error of nothing');
  if Length(Actual) <> Length(Forecast) then
    raise EMlError.CreateFmt('%d values and %d forecasts',
      [Length(Actual), Length(Forecast)]);
end;

function MeasureError(const Actual, Forecast: TDoubleArray;
  Measure: TErrorMeasure): Double;  { entry point }
var
  Errors: TDoubleArray;
  Sum, Mean, Spread: Double;
  I: Integer;
begin
  CheckPair(Actual, Forecast);
  Errors := nil;
  SetLength(Errors, Length(Actual));
  for I := 0 to High(Actual) do
    Errors[I] := Abs(Actual[I] - Forecast[I]);
  { the median is no sum, so it goes its own way }
  if Measure = emMedianAe then
    Exit(StatsModels.StatsMedian(Errors));
  Sum := 0.0;
  for I := 0 to High(Errors) do
    case Measure of
      emMae:
        Sum := Sum + Errors[I];
      emMape:
        { the smallest step of a Double, as scikit-learn has it }
        Sum := Sum + Errors[I] /
          Math.Max(Abs(Actual[I]), 2.220446049250313e-16);
    else
      { the root and R squared are taken at the end }
      Sum := Sum + Sqr(Errors[I]);
    end;
  if Measure = emR2 then
  begin
    Mean := StatsModels.StatsMean(Actual);
    Spread := 0.0;
    for I := 0 to High(Actual) do
      Spread := Spread + Sqr(Actual[I] - Mean);
    if Spread = 0.0 then
      { constant values: perfect or useless }
      Exit(Ord(Sum = 0.0));
    Exit(1.0 - Sum / Spread);
  end;
  Result := Sum / Length(Errors);
  if Measure = emRmse then
    Result := Sqrt(Result);
end;

function PinballLoss(const Actual, Forecast: TDoubleArray;
  Q: Double): Double;  { entry point }
var
  Difference: Double;
  I: Integer;
begin
  CheckPair(Actual, Forecast);
  if not ((Q >= 0.0) and (Q <= 1.0)) then
    raise EMlError.Create('a quantile lies between 0 and 1');
  Result := 0.0;
  for I := 0 to High(Actual) do
  begin
    Difference := Actual[I] - Forecast[I];
    { a forecast below the value costs Q, one above it 1 - Q }
    if Difference >= 0.0 then
      Result := Result + Q * Difference
    else
      Result := Result + (Q - 1.0) * Difference;
  end;
  Result := Result / Length(Actual);
end;

{ ---- Validation ---- }

function FoldsOf(const Order: TIntArray; Splits: Integer): TFolds;
var
  InTest: array of Boolean;
  Count, Size, Start, F, I, A, B: Integer;
begin
  Count := Length(Order);
  if (Splits < 2) or (Splits > Count) then
    raise EMlError.CreateFmt('%d parts of %d rows; there must be at least ' +
      '2 parts and a row for each', [Splits, Count]);
  Result := nil;
  SetLength(Result, Splits);
  Start := 0;
  for F := 0 to Splits - 1 do
  begin
    { the first parts take one row more if the division leaves a rest }
    Size := Count div Splits + Ord(F < Count mod Splits);
    InTest := nil;
    SetLength(InTest, Count);
    for I := Start to Start + Size - 1 do
      InTest[Order[I]] := True;
    SetLength(Result[F].Test, Size);
    SetLength(Result[F].Train, Count - Size);
    A := 0;
    B := 0;
    { both lists stay in ascending order, also after shuffling }
    for I := 0 to Count - 1 do
      if InTest[I] then
      begin
        Result[F].Test[A] := I;
        Inc(A);
      end
      else
      begin
        Result[F].Train[B] := I;
        Inc(B);
      end;
    Start := Start + Size;
  end;
end;

function KFold(Count, Splits: Integer): TFolds;  { entry point }
var
  Order: TIntArray;
  I: Integer;
begin
  Order := nil;
  SetLength(Order, Math.Max(0, Count));
  for I := 0 to High(Order) do
    Order[I] := I;
  Result := FoldsOf(Order, Splits);
end;

function KFoldShuffled(Count, Splits: Integer; ASeed: UInt32): TFolds;
  { entry point }
var
  R: TNumpyRandom;
begin
  NumpyRandom.Seed(R, ASeed);
  Result := FoldsOf(NumpyRandom.Permutation(R, Math.Max(0, Count)), Splits);
end;

function RowRange(First, Count: Integer): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    Result[I] := First + I;
end;

function TimeSeriesSplit(Count, Splits: Integer; MaxTrain: Integer;
  TestSize: Integer; Gap: Integer): TFolds;  { entry point }
var
  F, Start, Last, First: Integer;
begin
  if Splits < 1 then
    raise EMlError.Create('there must be at least one split');
  if (MaxTrain < 0) or (TestSize < 0) or (Gap < 0) then
    raise EMlError.Create('sizes must not be below 0');
  if TestSize = 0 then
    { all parts are equally long, and the first one is only for training }
    TestSize := Count div (Splits + 1);
  if (TestSize = 0) or (Count - Gap - TestSize * Splits <= 0) then
    raise EMlError.CreateFmt('%d rows are too few for %d splits with %d ' +
      'test rows and a gap of %d', [Count, Splits, TestSize, Gap]);
  Result := nil;
  SetLength(Result, Splits);
  for F := 0 to Splits - 1 do
  begin
    { the tests are the last rows; each split trains on all that lies before }
    Start := Count - (Splits - F) * TestSize;
    { the gap keeps rows out that share information with the test }
    Last := Start - Gap;
    First := 0;
    if (MaxTrain > 0) and (Last > MaxTrain) then
      First := Last - MaxTrain;
    Result[F].Train := RowRange(First, Last - First);
    Result[F].Test := RowRange(Start, TestSize);
  end;
end;

function FoldForecast(Model: TRegressor; const X: TMlMatrix;
  const Y: TDoubleArray; const Fold: TFold): TDoubleArray;
var
  Copied: TRegressor;
begin
  { a fresh model for each part, so that nothing is left from the one before }
  Copied := Model.Clone;
  try
    Copied.Fit(TakeRows(X, Fold.Train), TakeValues(Y, Fold.Train));
    Result := Copied.Predict(TakeRows(X, Fold.Test));
  finally
    Copied.Free;
  end;
end;

function CrossValidate(Model: TRegressor; const X: TMlMatrix;
  const Y: TDoubleArray; const Folds: TFolds;
  Measure: TErrorMeasure): TDoubleArray;  { entry point }
var
  F: Integer;
begin
  CheckData(X, Y, nil);
  Result := nil;
  SetLength(Result, Length(Folds));
  for F := 0 to High(Folds) do
    Result[F] := MeasureError(TakeValues(Y, Folds[F].Test),
      FoldForecast(Model, X, Y, Folds[F]), Measure);
end;

function CrossValPredict(Model: TRegressor; const X: TMlMatrix;
  const Y: TDoubleArray; const Folds: TFolds): TDoubleArray;  { entry point }
var
  Part: TDoubleArray;
  F, I: Integer;
begin
  CheckData(X, Y, nil);
  Result := nil;
  SetLength(Result, Length(Y));
  { rows that are in no test stay missing }
  for I := 0 to High(Result) do
    Result[I] := MathX.NaN;
  for F := 0 to High(Folds) do
  begin
    Part := FoldForecast(Model, X, Y, Folds[F]);
    for I := 0 to High(Part) do
      Result[Folds[F].Test[I]] := Part[I];
  end;
end;

end.
