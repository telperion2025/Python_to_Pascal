unit DataPrep;

{ DataPrep - steps that make a table ready for a model, as in sklearn
  (preprocessing, impute, compose, pipeline) and feature_engine (selection,
  encoding, transformation, discretisation).

  A step learns from the training rows and then changes any table the same
  way:

    DataPrep.TrainTestSplit(T, 0.3, 0, Train, Test);
    Step := TOneHotStep.Create(['gender'], 0, True);
    Train := Step.FitTransform(Train);
    Test := Step.Transform(Test);

  Steps are put together, and with a model they are one:

    Numbers_ := TStepChain.Create([TOutlierStep.Create([], 2),
      TScaleStep.Create([])]);
    Groups := TColumnSteps.Create;
    Groups.Add(Numbers_, ['gpamath', 'parentincome']);
    Groups.Add(TOneHotStep.Create([], 0, True), ['gender']);
    Model := TTableModel.Create(TStepChain.Create([Groups,
      TKnnFillStep.Create([], 5)]), TLinearRegression.Create, True);
    Errors := Model.CrossValidate(Train, 'wageincome20',
      MachineLearning.KFoldShuffled(Train.RowCount, 10, 0), emMae);

  Columns: [] means every column that the step can work with; for steps with
  numbers these are tckFloat and tckInt. A step owns the steps and models it
  is made of.

  Differences from the packages: TDropCorrelatedStep looks at the columns
  from left to right, where feature_engine takes them by name since version
  1.9. A missing category gives 0 in all columns of TOneHotStep instead of
  an error. TModelFillStep forecasts numbers only.

  Goldens: src/dataprep_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Tables, MachineLearning, Neighbors;

type
  TTableStep = class
  protected
    FWanted: TStringArray;
    { those that Fit has seen }
    FColumns: TStringArray;
    { nil: Kinds of the table }
    function Choose(const T: TTable; Kinds: TTableColumnKinds):
      TStringArray;
    procedure CheckFitted;
  public
    constructor Create(const Columns: array of string);
    procedure Fit(const T: TTable); virtual; abstract;
    function Transform(const T: TTable): TTable; virtual; abstract;
    function FitTransform(const T: TTable): TTable; virtual;
    { the same settings, nothing learned; the caller frees it }
    function Clone: TTableStep; virtual; abstract;
    property Used: TStringArray read FColumns;
  end;

  { ---- leaving columns out }

  TDropStep = class(TTableStep)
  protected
    FDropped: TStringArray;
  public
    function Transform(const T: TTable): TTable; override;
    property Dropped: TStringArray read FDropped;
  end;

  { columns with the same value in all rows, or in the share Share of them }
  TDropConstantStep = class(TDropStep)
  private
    FShare: Double;
  public
    constructor Create(const Columns: array of string; Share: Double = 1);
    procedure Fit(const T: TTable); override;
    function Clone: TTableStep; override;
  end;

  { columns that are equal to one before }
  TDropDuplicateStep = class(TDropStep)
  public
    procedure Fit(const T: TTable); override;
    function Clone: TTableStep; override;
  end;

  { columns that go up and down with one before: a correlation beyond
    Threshold, taken over the rows that have both values }
  TDropCorrelatedStep = class(TDropStep)
  private
    FThreshold: Double;
    FRanks: Boolean;
  public
    { Ranks: Spearman's correlation instead of Pearson's }
    constructor Create(const Columns: array of string;
      Threshold: Double = 0.8; Ranks: Boolean = False);
    procedure Fit(const T: TTable); override;
    function Clone: TTableStep; override;
  end;

  { ---- categories }

  { a column of 0 and 1 for each category, called column_category, at the end
    of the table. TopCount: only for the most frequent ones; 0 for all.
    DropLast: not for the last one, whose rows have 0 in the others. }
  TOneHotStep = class(TTableStep)
  private
    FTopCount: Integer;
    FDropLast: Boolean;
    { of each column }
    FCategories: array of TStringArray;
  public
    constructor Create(const Columns: array of string;
      TopCount: Integer = 0; DropLast: Boolean = False);
    procedure Fit(const T: TTable); override;
    function Transform(const T: TTable): TTable; override;
    function Clone: TTableStep; override;
  end;

  { 0, 1, 2 for the categories in this order; [] for their sorted order }
  TOrdinalStep = class(TTableStep)
  private
    FGiven, FCategories: TStringArray;
  public
    constructor Create(const Column: string;
      const Categories: array of string);
    procedure Fit(const T: TTable); override;
    function Transform(const T: TTable): TTable; override;
    function Clone: TTableStep; override;
  end;

  { few columns for many categories: col_0 to col_(Count - 1), in front of
    the others; each category adds 1 to the one that its MD5 chooses }
  THashStep = class(TTableStep)
  private
    FCount: Integer;
  public
    constructor Create(const Columns: array of string; Count: Integer = 8);
    procedure Fit(const T: TTable); override;
    function Transform(const T: TTable): TTable; override;
    function Clone: TTableStep; override;
  end;

  { ---- numbers }

  { fkBoxCox and fkYeoJohnson choose the exponent that makes the values most
    like a normal distribution. fkLog, fkLog10, fkBoxCox: only above 0 }
  TFormulaKind = (fkLog, fkLog10, fkReciprocal, fkBoxCox, fkYeoJohnson);

  TFormulaStep = class(TTableStep)
  private
    FKind: TFormulaKind;
    FLambdas: TDoubleArray;
  public
    constructor Create(const Columns: array of string;
      Kind: TFormulaKind = fkLog);
    procedure Fit(const T: TTable); override;
    function Transform(const T: TTable): TTable; override;
    function Clone: TTableStep; override;
    { of each of Used }
    property Lambdas: TDoubleArray read FLambdas;
  end;

  { bkWidth: all bins as wide; bkFrequency: about as many rows in each;
    bkKMeans: values near each other }
  TBinKind = (bkWidth, bkFrequency, bkKMeans);
  TBinEdges = array of TDoubleArray;

  { the number of the bin, from 0 }
  TBinStep = class(TTableStep)
  private
    FKind: TBinKind;
    FCount: Integer;
    FEdges: TBinEdges;
  public
    constructor Create(const Columns: array of string; Kind: TBinKind;
      Count: Integer = 10);
    procedure Fit(const T: TTable); override;
    function Transform(const T: TTable): TTable; override;
    function Clone: TTableStep; override;
    { of each of Used, from the least to the greatest value; the first and
      the last bin also take what lies beyond }
    property Edges: TBinEdges read FEdges;
  end;

  TScaleStep = class(TTableStep)
  private
    FScaler: TScaler;
  public
    constructor Create(const Columns: array of string;
      Kind: TScalerKind = skStandard);
    destructor Destroy; override;
    procedure Fit(const T: TTable); override;
    function Transform(const T: TTable): TTable; override;
    function Clone: TTableStep; override;
    property Scaler: TScaler read FScaler;
  end;

  { Values farther than Threshold times the distance of the quartiles outside
    of them become missing. The quartiles are those of the table that is
    changed, as in the class OutlierTrans of the "Python Data Cleaning
    Cookbook". }
  TOutlierStep = class(TTableStep)
  private
    FThreshold: Double;
  public
    constructor Create(const Columns: array of string;
      Threshold: Double = 1.5);
    procedure Fit(const T: TTable); override;
    function Transform(const T: TTable): TTable; override;
    function Clone: TTableStep; override;
  end;

  { ---- missing values }

  { frMostFrequent also for text; of several the lowest }
  TFillRule = (frMean, frMedian, frMostFrequent, frConstant);

  TFillStep = class(TTableStep)
  private
    FRule: TFillRule;
    FConstant: Double;
    FNumbers: TDoubleArray;
    FTexts: TStringArray;
  public
    constructor Create(const Columns: array of string; Rule: TFillRule;
      Constant: Double = 0);
    procedure Fit(const T: TTable); override;
    function Transform(const T: TTable): TTable; override;
    function Clone: TTableStep; override;
  end;

  { the mean of the nearest rows (see TKnnImputer) }
  TKnnFillStep = class(TTableStep)
  private
    FImputer: TKnnImputer;
  public
    constructor Create(const Columns: array of string;
      Neighbors: Integer = 5; Weights: TNeighborWeights = kwUniform);
    destructor Destroy; override;
    procedure Fit(const T: TTable); override;
    function Transform(const T: TTable): TTable; override;
    function Clone: TTableStep; override;
  end;

  { Forecasts each column with missing values from the others, in several
    rounds, as IterativeImputer does; with a TRandomForest it is the method
    of MissForest. Start: what stands there before the first round. The
    rounds end early when no value changes by more than Tolerance times the
    largest one. }
  TModelFillStep = class(TTableStep)
  private
    FModel: TRegressor;
    FRounds: Integer;
    FTolerance: Double;
    FStart: TFillRule;
    FStarts: TDoubleArray;
    { the columns that had missing values, those with the fewest first }
    FOrder: TIntArray;
    { one for each of FOrder, round after round }
    FModels: array of TRegressor;
    FRoundsDone: Integer;
    procedure Clear;
    function Started(const X: TMlMatrix): TMlMatrix;
    function Run(const X: TMlMatrix; Learning: Boolean): TMlMatrix;
  public
    constructor Create(const Columns: array of string; Model: TRegressor;
      Rounds: Integer = 10; Start: TFillRule = frMean;
      Tolerance: Double = 0.001);
    destructor Destroy; override;
    procedure Fit(const T: TTable); override;
    function Transform(const T: TTable): TTable; override;
    function FitTransform(const T: TTable): TTable; override;
    function Clone: TTableStep; override;
    property RoundsDone: Integer read FRoundsDone;
  end;

  { ---- steps of steps }

  { one after the other }
  TStepChain = class(TTableStep)
  private
    FSteps: array of TTableStep;
  public
    constructor Create(const Steps: array of TTableStep);
    destructor Destroy; override;
    procedure Fit(const T: TTable); override;
    function Transform(const T: TTable): TTable; override;
    function FitTransform(const T: TTable): TTable; override;
    function Clone: TTableStep; override;
  end;

  { each step for its own columns; the results stand side by side }
  TColumnSteps = class(TTableStep)
  private
    type
      TPart = record
        Step: TTableStep;
        Columns: TStringArray;
      end;
    var
    FParts: array of TPart;
    FKeepRest: Boolean;
    function Join(const T: TTable; Fitting: Boolean): TTable;
  public
    { KeepRest: the other columns follow as they are }
    constructor Create(KeepRest: Boolean = False);
    destructor Destroy; override;
    { Step nil: these columns as they are }
    procedure Add(Step: TTableStep; const Columns: array of string);
    procedure Fit(const T: TTable); override;
    function Transform(const T: TTable): TTable; override;
    function FitTransform(const T: TTable): TTable; override;
    function Clone: TTableStep; override;
  end;

  { steps, then a model with all columns that come out of them }
  TTableModel = class
  private
    FSteps: TTableStep;
    FModel: TRegressor;
    FScaleTarget: Boolean;
    FTarget: string;
    FFeatures: TStringArray;
    FCenter, FScale: Double;
    function Prepared(const T: TTable): TMlMatrix;
  public
    { Steps may be nil. ScaleTarget: the model learns the target with mean 0
      and standard deviation 1; forecasts are on its own scale }
    constructor Create(Steps: TTableStep; Model: TRegressor;
      ScaleTarget: Boolean = False);
    destructor Destroy; override;
    { from all columns of T but Target }
    procedure Fit(const T: TTable; const Target: string);
    function Predict(const T: TTable): TTableColumnData;
    function Clone: TTableModel;
    { the error in each fold, steps and model learned anew each time }
    function CrossValidate(const T: TTable; const Target: string;
      const Folds: TFolds; Measure: TErrorMeasure): TDoubleArray;
    property Model: TRegressor read FModel;
    property Features: TStringArray read FFeatures;
  end;

{ The same rows as sklearn's train_test_split(random_state=Seed): the share
  TestShare, rounded up, for the test }
procedure TrainTestSplit(const T: TTable; TestShare: Double; Seed: UInt32;
  out Train, Test: TTable);

implementation

uses
  Math, HashLib, NumpyRandom, StatsModels, StatsTime, TablesLearn;

type
  TTexts = array of TStringArray;

function Listed(const Names: array of string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Names));
  for I := 0 to High(Names) do
    Result[I] := Names[I];
end;

{ from the end; -1 when it is not there }
function PlaceOf(const Name: string; const Names: TStringArray): Integer;
begin
  Result := High(Names);
  while (Result >= 0) and (Names[Result] <> Name) do
    Dec(Result);
end;

{ the numbers that are not missing }
function PresentOf(const Values: TDoubleArray): TDoubleArray;
var
  I, N: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Values));
  N := 0;
  for I := 0 to High(Values) do
    if not Tables.TableIsNaN(Values[I]) then
    begin
      Result[N] := Values[I];
      Inc(N);
    end;
  SetLength(Result, N);
end;

procedure PutNumbers(var T: TTable; const Name: string;
  const Values: TDoubleArray);
var
  C: TTableColumn;
begin
  { replaces a column of the same name, or adds a new one }
  C := Default(TTableColumn);
  C.Name := Name;
  C.Kind := tckFloat;
  C.Data := Values;
  Tables.TablePutColumn(T, C);
end;

procedure PutInts(var T: TTable; const Name: string;
  const Values: TTableIntData);
var
  C: TTableColumn;
begin
  C := Default(TTableColumn);
  C.Name := Name;
  C.Kind := tckInt;
  C.Ints := Values;
  Tables.TablePutColumn(T, C);
end;

{ ---- TTableStep }

constructor TTableStep.Create(const Columns: array of string);
begin
  inherited Create;
  FWanted := Listed(Columns);
end;

function TTableStep.Choose(const T: TTable; Kinds: TTableColumnKinds):
  TStringArray;
var
  Name: string;
begin
  { no names given: all columns that the step can work with }
  if FWanted = nil then
    Exit(Tables.TableColumnsOfKind(T, Kinds));
  Result := FWanted;
  { a column asked for by name must have a fitting kind }
  for Name in FWanted do
    if not (Tables.TableColumnKindOf(T, Name) in Kinds) then
      raise EMlError.CreateFmt('The column %s is of the kind %s, with which' +
        ' this step cannot work', [Name,
        Tables.TableKindName(Tables.TableColumnKindOf(T, Name))]);
end;

procedure TTableStep.CheckFitted;
begin
  if FColumns = nil then
    raise EMlError.Create('This step is not fitted, or found no columns');
end;

function TTableStep.FitTransform(const T: TTable): TTable;
begin
  Fit(T);
  Result := Transform(T);
end;

const
  cAllKinds = [Low(TTableColumnKind)..High(TTableColumnKind)];

{ ---- leaving columns out }

function TDropStep.Transform(const T: TTable): TTable;
begin
  { the copy, so that the table of the caller stays as it is }
  CheckFitted;
  Result := Tables.TableCopy(T);
  Tables.TableDropColumns(Result, FDropped);
end;

constructor TDropConstantStep.Create(const Columns: array of string;
  Share: Double);
begin
  inherited Create(Columns);
  FShare := Share;
end;

procedure TDropConstantStep.Fit(const T: TTable);
var
  Name: string;
  Counts: TTable;
begin
  FColumns := Choose(T, cAllKinds);
  FDropped := nil;
  for Name in FColumns do
  begin
    { a missing value is a value here }
    Counts := Tables.TableValueCounts(T, Name, False, False);
    { the first row is the most frequent value }
    if (Counts.RowCount > 0) and
      (Tables.TableGet(Counts, 0, 'count') >= FShare * T.RowCount) then
      { constant enough to be left out }
      Insert(Name, FDropped, Length(FDropped));
  end;
  { rather an error than an empty table }
  if (FDropped <> nil) and (Length(FDropped) = Length(T.Columns)) then
    raise EMlError.Create('The resulting table would have no columns');
end;

function TDropConstantStep.Clone: TTableStep;
begin
  Result := TDropConstantStep.Create(FWanted, FShare);
end;

procedure TDropDuplicateStep.Fit(const T: TTable);
var
  I, K, Row: Integer;
  Same: Boolean;
begin
  FColumns := Choose(T, cAllKinds);
  FDropped := nil;
  for I := 0 to High(FColumns) do
    for K := 0 to I - 1 do
    begin
      { a column that is left out already is no reason to leave out another }
      if PlaceOf(FColumns[K], FDropped) >= 0 then
        Continue;
      Same := True;
      { equal when the same cells are missing and the others have the same
        text }
      for Row := 0 to T.RowCount - 1 do
        if (Tables.TableIsMissing(T, Row, FColumns[I]) <>
          Tables.TableIsMissing(T, Row, FColumns[K])) or
          (Tables.TableCellText(T, Row, FColumns[I]) <>
          Tables.TableCellText(T, Row, FColumns[K])) then
        begin
          Same := False;
          Break;
        end;
      { the first of two equal columns stays }
      if Same then
      begin
        Insert(FColumns[I], FDropped, Length(FDropped));
        Break;
      end;
    end;
end;

function TDropDuplicateStep.Clone: TTableStep;
begin
  Result := TDropDuplicateStep.Create(FWanted);
end;

constructor TDropCorrelatedStep.Create(const Columns: array of string;
  Threshold: Double; Ranks: Boolean);
begin
  inherited Create(Columns);
  FThreshold := Threshold;
  FRanks := Ranks;
end;

{ 0 when it cannot be told }
{ only rows where both columns have a value count }
function Correlation(const A, B: TDoubleArray; Ranks: Boolean): Double;
var
  X, Y: TDoubleArray;
  I, N: Integer;
  MeanX, MeanY, XX, YY, XY: Double;
begin
  X := nil;
  Y := nil;
  SetLength(X, Length(A));
  SetLength(Y, Length(A));
  N := 0;
  for I := 0 to High(A) do
    if not Tables.TableIsNaN(A[I]) and not Tables.TableIsNaN(B[I]) then
    begin
      X[N] := A[I];
      Y[N] := B[I];
      Inc(N);
    end;
  SetLength(X, N);
  SetLength(Y, N);
  Result := 0;
  if N < 2 then
    Exit;
  { Spearman instead of Pearson: the same formula on the ranks }
  if Ranks then
  begin
    X := StatsModels.AverageRanks(X);
    Y := StatsModels.AverageRanks(Y);
  end;
  MeanX := StatsModels.StatsMean(X);
  MeanY := StatsModels.StatsMean(Y);
  XX := 0;
  YY := 0;
  XY := 0;
  for I := 0 to N - 1 do
  begin
    XX := XX + Sqr(X[I] - MeanX);
    YY := YY + Sqr(Y[I] - MeanY);
    XY := XY + (X[I] - MeanX) * (Y[I] - MeanY);
  end;
  { a constant column has no correlation }
  if (XX > 0) and (YY > 0) then
    Result := XY / Sqrt(XX) / Sqrt(YY);
end;

procedure TDropCorrelatedStep.Fit(const T: TTable);
var
  Values: array of TDoubleArray;
  I, K: Integer;
begin
  FColumns := Choose(T, cTableNumericKinds);
  FDropped := nil;
  Values := nil;
  SetLength(Values, Length(FColumns));
  { all columns at once, as each is compared with many }
  for I := 0 to High(FColumns) do
    Values[I] := Tables.TableColumnValues(T, FColumns[I]);
  for I := 0 to High(FColumns) do
    { the first of two similar columns stays, the later ones go }
    if PlaceOf(FColumns[I], FDropped) < 0 then
      for K := I + 1 to High(FColumns) do
        if (PlaceOf(FColumns[K], FDropped) < 0) and
          (Abs(Correlation(Values[I], Values[K], FRanks)) > FThreshold) then
          Insert(FColumns[K], FDropped, Length(FDropped));
end;

function TDropCorrelatedStep.Clone: TTableStep;
begin
  Result := TDropCorrelatedStep.Create(FWanted, FThreshold, FRanks);
end;

{ ---- categories }

constructor TOneHotStep.Create(const Columns: array of string;
  TopCount: Integer; DropLast: Boolean);
begin
  inherited Create(Columns);
  FTopCount := TopCount;
  FDropLast := DropLast;
end;

procedure TOneHotStep.Fit(const T: TTable);
var
  Values: TTable;
  I, Row, N: Integer;
begin
  { columns of numbers only when they were asked for by name }
  FColumns := Choose(T, cAllKinds - cTableNumericKinds);
  { a number can be a category, too }
  FCategories := nil;
  SetLength(FCategories, Length(FColumns));
  for I := 0 to High(FColumns) do
  begin
    { in the order of appearance, or by their frequency }
    if FTopCount > 0 then
      Values := Tables.TableValueCounts(T, FColumns[I])
    else
      Values := Tables.TableUnique(T, FColumns[I]);
    N := 0;
    SetLength(FCategories[I], Values.RowCount);
    for Row := 0 to Values.RowCount - 1 do
      if not Tables.TableIsMissing(Values, Row, FColumns[I]) then
      begin
        FCategories[I][N] := Tables.TableCellText(Values, Row, FColumns[I]);
        Inc(N);
      end;
    { the rare categories get no column of their own }
    if FTopCount > 0 then
      N := Min(N, FTopCount)
    { all zeros then mean the last category }
    else if FDropLast and (N > 0) then
      Dec(N);
    SetLength(FCategories[I], N);
  end;
end;

function TOneHotStep.Transform(const T: TTable): TTable;
var
  I, K, Row, Place: Integer;
  Marks: array of TTableIntData;
  Name: string;
begin
  CheckFitted;
  Result := Tables.TableCopy(T);
  { the columns of marks take the place of the texts }
  Tables.TableDropColumns(Result, FColumns);
  { the number of rows would be lost if no column were left }
  Result.RowCount := T.RowCount;
  for I := 0 to High(FColumns) do
  begin
    Marks := nil;
    SetLength(Marks, Length(FCategories[I]), T.RowCount);
    for Row := 0 to T.RowCount - 1 do
      { a missing value has 0 in every column }
      if not Tables.TableIsMissing(T, Row, FColumns[I]) then
      begin
        Place := PlaceOf(Tables.TableCellText(T, Row, FColumns[I]),
          FCategories[I]);
        { so does a category that was not there when fitting }
        if Place >= 0 then
          Marks[Place][Row] := 1;
      end;
    for K := 0 to High(Marks) do
    begin
      Name := FColumns[I] + '_' + FCategories[I][K];
      PutInts(Result, Name, Marks[K]);
    end;
  end;
end;

function TOneHotStep.Clone: TTableStep;
begin
  Result := TOneHotStep.Create(FWanted, FTopCount, FDropLast);
end;

constructor TOrdinalStep.Create(const Column: string;
  const Categories: array of string);
begin
  inherited Create([Column]);
  FGiven := Listed(Categories);
end;

procedure TOrdinalStep.Fit(const T: TTable);
var
  Values: TTable;
  Row: Integer;
begin
  FColumns := Choose(T, cAllKinds);
  { the order may be given, for sizes such as small, medium, large }
  FCategories := FGiven;
  if FGiven <> nil then
    Exit;
  { or it is the sorted order of the values }
  Values := Tables.TableSortBy(Tables.TableUnique(T, FColumns[0]),
    FColumns[0], True);
  for Row := 0 to Values.RowCount - 1 do
    if not Tables.TableIsMissing(Values, Row, FColumns[0]) then
      Insert(Tables.TableCellText(Values, Row, FColumns[0]), FCategories,
        Length(FCategories));
end;

function TOrdinalStep.Transform(const T: TTable): TTable;
var
  Places: TTableIntData;
  Row: Integer;
  Text: string;
begin
  CheckFitted;
  Result := Tables.TableCopy(T);
  Places := nil;
  SetLength(Places, T.RowCount);
  for Row := 0 to T.RowCount - 1 do
  begin
    { a missing value stays missing }
    Places[Row] := cTableMissing;
    if Tables.TableIsMissing(T, Row, FColumns[0]) then
      Continue;
    Text := Tables.TableCellText(T, Row, FColumns[0]);
    Places[Row] := PlaceOf(Text, FCategories);
    if Places[Row] < 0 then
      raise EMlError.CreateFmt('Found unknown category %s in column %s',
        [Text, FColumns[0]]);
  end;
  PutInts(Result, FColumns[0], Places);
end;

function TOrdinalStep.Clone: TTableStep;
begin
  Result := TOrdinalStep.Create(FWanted[0], FGiven);
end;

constructor THashStep.Create(const Columns: array of string;
  Count: Integer);
begin
  inherited Create(Columns);
  if Count < 1 then
    raise EMlError.Create('At least one column is needed');
  FCount := Count;
end;

procedure THashStep.Fit(const T: TTable);
begin
  FColumns := Choose(T, cAllKinds);
  if FWanted = nil then
    { numbers are only hashed if they were asked for }
    FColumns := Choose(T, [tckString, tckCategory]);
end;

function THashStep.Transform(const T: TTable): TTable;
var
  Sums: array of TTableIntData;
  Rest: TTable;
  Name: string;
  Hash: THashState;
  Digest: TByteArray;
  Row, I: Integer;
  Place: Int64;
begin
  CheckFitted;
  Sums := nil;
  SetLength(Sums, FCount, T.RowCount);
  for Name in FColumns do
    for Row := 0 to T.RowCount - 1 do
    begin
      { a missing value adds nothing }
      if Tables.TableIsMissing(T, Row, Name) then
        Continue;
      Hash := HashLib.Md5(HashLib.StrToBytes(
        Tables.TableCellText(T, Row, Name)));
      try
        Digest := Hash.Digest;
      finally
        Hash.Free;
      end;
      { the digest as one large number, modulo the number of columns }
      Place := 0;
      for I := 0 to High(Digest) do
        { step by step, so that the number stays small }
        Place := (Place * 256 + Digest[I]) mod FCount;
      { different texts can share a column; that is the price of a fixed width
        }
      Inc(Sums[Place][Row]);
    end;
  { the new columns come first, as in category_encoders }
  Result := Tables.TableCreate;
  Result.RowCount := T.RowCount;
  for I := 0 to High(Sums) do
    PutInts(Result, 'col_' + IntToStr(I), Sums[I]);
  Rest := Tables.TableCopy(T);
  Tables.TableDropColumns(Rest, FColumns);
  for I := 0 to High(Rest.Columns) do
    Tables.TablePutColumn(Result, Rest.Columns[I]);
end;

function THashStep.Clone: TTableStep;
begin
  Result := THashStep.Create(FWanted, FCount);
end;

{ ---- numbers }

constructor TFormulaStep.Create(const Columns: array of string;
  Kind: TFormulaKind);
begin
  inherited Create(Columns);
  FKind := Kind;
end;

function YeoJohnsonOf(X, Lambda: Double): Double;
begin
  { like Box-Cox for X + 1, but with a mirrored branch below 0 }
  if X >= 0 then
    { the limits at the two exponents where the formula would divide by 0 }
    if Abs(Lambda) < 2.220446049250313e-16 then
      Result := LnXP1(X)
    else
      Result := (Exp(Lambda * LnXP1(X)) - 1) / Lambda
  else if Abs(Lambda - 2) < 2.220446049250313e-16 then
    Result := -LnXP1(-X)
  else
    Result := -(Exp((2 - Lambda) * LnXP1(-X)) - 1) / (2 - Lambda);
end;

{ the exponent with the greatest likelihood }
function YeoJohnsonLambda(const X: TDoubleArray): Double;

  function Likelihood(Lambda: Double): Double;
  var
    Y: TDoubleArray;
    I: Integer;
    Mean, Sum, Logs, Largest: Double;
  begin
    { a very large exponent would leave the range of numbers }
    Largest := 0;
    for I := 0 to High(X) do
      if X[I] >= 0 then
        Largest := Max(Largest, Lambda * LnXP1(X[I]))
      else
        Largest := Max(Largest, (2 - Lambda) * LnXP1(-X[I]));
    if Largest > 300 then
      Exit(-1E300);
    Y := nil;
    SetLength(Y, Length(X));
    Logs := 0;
    for I := 0 to High(X) do
    { the logarithm of the slope, which belongs to the likelihood }
    begin
      Y[I] := YeoJohnsonOf(X[I], Lambda);
      Logs := Logs + Sign(X[I]) * LnXP1(Abs(X[I]));
    end;
    Mean := StatsModels.StatsMean(Y);
    Sum := 0;
    for I := 0 to High(Y) do
      Sum := Sum + Sqr(Y[I] - Mean);
    Sum := Sum / Length(X);
    { all values equal: no spread, so no likelihood }
    if Sum <= 0 then
      Exit(-1E300);
    { that of a normal distribution after the change }
    Result := -Length(X) / 2 * Ln(Sum) + (Lambda - 1) * Logs;
  end;

const
  cGolden = 0.6180339887498949;
var
  Low_, High_, A, B, AtA, AtB: Double;
  I: Integer;
begin
  { a golden section search }
  Low_ := -2;
  High_ := 2;
  { it has one top: widen the range until that lies inside }
  while (Likelihood(Low_) > Likelihood(Low_ + 0.01)) and (Low_ > -100) do
    Low_ := 2 * Low_;
  while (Likelihood(High_) > Likelihood(High_ - 0.01)) and (High_ < 100) do
    High_ := 2 * High_;
  { two places inside, which divide the range in the golden ratio }
  A := High_ - cGolden * (High_ - Low_);
  B := Low_ + cGolden * (High_ - Low_);
  AtA := Likelihood(A);
  AtB := Likelihood(B);
  for I := 1 to 60 do
    { the top is not above B, so one of the two places can be used again }
    if AtA > AtB then
    begin
      High_ := B;
      B := A;
      AtB := AtA;
      A := High_ - cGolden * (High_ - Low_);
      AtA := Likelihood(A);
    end
    else
    begin
      Low_ := A;
      A := B;
      AtA := AtB;
      B := Low_ + cGolden * (High_ - Low_);
      AtB := Likelihood(B);
    end;
  Result := (Low_ + High_) / 2;
end;

procedure TFormulaStep.Fit(const T: TTable);
var
  I: Integer;
  Values: TDoubleArray;
begin
  FColumns := Choose(T, cTableNumericKinds);
  FLambdas := nil;
  SetLength(FLambdas, Length(FColumns));
  { only these two formulas have something to learn }
  if FKind in [fkBoxCox, fkYeoJohnson] then
    for I := 0 to High(FColumns) do
    begin
      Values := PresentOf(Tables.TableColumnValues(T, FColumns[I]));
      if Length(Values) < 2 then
        raise EMlError.CreateFmt('The column %s has too few values',
          [FColumns[I]]);
      if FKind = fkYeoJohnson then
        FLambdas[I] := YeoJohnsonLambda(Values)
      else
      begin
        { a power of a negative number is not defined }
        if MinValue(Values) <= 0 then
          raise EMlError.CreateFmt('The column %s has values that are not' +
            ' above 0', [FColumns[I]]);
        FLambdas[I] := StatsTime.BoxCoxLambda(Values);
      end;
    end;
end;

function TFormulaStep.Transform(const T: TTable): TTable;
var
  Values: TDoubleArray;
  I, Row: Integer;
  V: Double;
begin
  CheckFitted;
  Result := Tables.TableCopy(T);
  for I := 0 to High(FColumns) do
  begin
    Values := Tables.TableColumnValues(T, FColumns[I]);
    for Row := 0 to High(Values) do
    begin
      V := Values[Row];
      { what is missing stays missing }
      if Tables.TableIsNaN(V) then
        Continue;
      { better an error than an infinite value }
      if ((V <= 0) and (FKind in [fkLog, fkLog10, fkBoxCox])) or
        ((V = 0) and (FKind = fkReciprocal)) then
        raise EMlError.CreateFmt('The column %s has values for which this' +
          ' formula is not defined: %g', [FColumns[I], V]);
      case FKind of
        fkLog: V := Ln(V);
        fkLog10: V := Log10(V);
        fkReciprocal: V := 1 / V;
        fkYeoJohnson: V := YeoJohnsonOf(V, FLambdas[I]);
        fkBoxCox:
          { the limit of the formula below }
          if FLambdas[I] = 0 then
            V := Ln(V)
          else
            V := (Exp(FLambdas[I] * Ln(V)) - 1) / FLambdas[I];
      end;
      Values[Row] := V;
    end;
    PutNumbers(Result, FColumns[I], Values);
  end;
end;

function TFormulaStep.Clone: TTableStep;
begin
  Result := TFormulaStep.Create(FWanted, FKind);
end;

constructor TBinStep.Create(const Columns: array of string; Kind: TBinKind;
  Count: Integer);
begin
  inherited Create(Columns);
  if Count < 2 then
    raise EMlError.Create('At least two bins are needed');
  FKind := Kind;
  FCount := Count;
end;

{ the centers of KMeans(init=Centers, n_init=1) in one dimension }
procedure MoveCenters(const X: TDoubleArray; var Centers: TDoubleArray);
var
  Labels, Before: TIntArray;
  Sums, Sizes: TDoubleArray;
  Round_, I, K, Best, Far: Integer;
  Mean, Limit, Shift, D, Least: Double;
  Moved: Boolean;
begin
  Labels := nil;
  Before := nil;
  Sums := nil;
  Sizes := nil;
  SetLength(Labels, Length(X));
  SetLength(Before, Length(X));
  Mean := StatsModels.StatsMean(X);
  Limit := 0;
  for I := 0 to High(X) do
  { the variance times 1E-4 is the tolerance of scikit-learn }
  begin
    Limit := Limit + Sqr(X[I] - Mean);
    { no value belongs to a center yet }
    Before[I] := -1;
  end;
  Limit := Limit / Length(X) * 1E-4;
  for Round_ := 1 to 300 do
  begin
    Sums := nil;
    Sizes := nil;
    SetLength(Sums, Length(Centers));
    SetLength(Sizes, Length(Centers));
    { each value goes to its closest center }
    for I := 0 to High(X) do
    begin
      Best := 0;
      Least := Sqr(X[I] - Centers[0]);
      for K := 1 to High(Centers) do
      begin
        D := Sqr(X[I] - Centers[K]);
        if D < Least then
        begin
          Least := D;
          Best := K;
        end;
      end;
      Labels[I] := Best;
      Sums[Best] := Sums[Best] + X[I];
      Sizes[Best] := Sizes[Best] + 1;
    end;
    { a center without values gets the value farthest from its own }
    for K := 0 to High(Centers) do
      if Sizes[K] = 0 then
      begin
        Far := -1;
        Least := -1;
        for I := 0 to High(X) do
        begin
          D := Sqr(X[I] - Centers[Labels[I]]);
          { a center must not lose its last value }
          if (D > Least) and (Sizes[Labels[I]] > 1) then
          begin
            Least := D;
            Far := I;
          end;
        end;
        { no value can be spared }
        if Far < 0 then
          Continue;
        { the value moves from its old center to the empty one }
        Sums[Labels[Far]] := Sums[Labels[Far]] - X[Far];
        Sizes[Labels[Far]] := Sizes[Labels[Far]] - 1;
        Sums[K] := X[Far];
        Sizes[K] := 1;
      end;
    { the centers move to the mean of their values }
    Shift := 0;
    for K := 0 to High(Centers) do
      if Sizes[K] > 0 then
      begin
        Shift := Shift + Sqr(Sums[K] / Sizes[K] - Centers[K]);
        Centers[K] := Sums[K] / Sizes[K];
      end;
    Moved := False;
    for I := 0 to High(X) do
      Moved := Moved or (Labels[I] <> Before[I]);
    { stop when no value has changed its center, or the centers hardly moved }
    if not Moved or (Shift <= Limit) then
      Break;
    Before := Copy(Labels);
  end;
end;

procedure SortNumbers(var X: TDoubleArray);
var
  I, K: Integer;
  V: Double;
begin
  { insertion sort, as there are only a few }
  for I := 1 to High(X) do
  begin
    V := X[I];
    K := I;
    while (K > 0) and (X[K - 1] > V) do
    begin
      X[K] := X[K - 1];
      Dec(K);
    end;
    X[K] := V;
  end;
end;

procedure TBinStep.Fit(const T: TTable);
var
  Values, Centers, Edges_: TDoubleArray;
  I, K, N: Integer;
  Least, Most: Double;
begin
  FColumns := Choose(T, cTableNumericKinds);
  FEdges := nil;
  SetLength(FEdges, Length(FColumns));
  for I := 0 to High(FColumns) do
  begin
    Values := PresentOf(Tables.TableColumnValues(T, FColumns[I]));
    if Values = nil then
      raise EMlError.CreateFmt('The column %s has no values',
        [FColumns[I]]);
    Least := MinValue(Values);
    Most := MaxValue(Values);
    Edges_ := nil;
    SetLength(Edges_, FCount + 1);
    for K := 0 to FCount do
      { the same number of values in each bin, or the same width }
      if FKind = bkFrequency then
        Edges_[K] := MachineLearning.Quantile(Values, K / FCount)
      else
        Edges_[K] := Least + (Most - Least) * K / FCount;
    { the centers start in the middle of bins with the same width }
    if (FKind = bkKMeans) and (Most > Least) then
    begin
      Centers := nil;
      SetLength(Centers, FCount);
      for K := 0 to FCount - 1 do
        Centers[K] := (Edges_[K] + Edges_[K + 1]) / 2;
      { the borders lie halfway between two centers }
      MoveCenters(Values, Centers);
      SortNumbers(Centers);
      for K := 1 to FCount - 1 do
        Edges_[K] := (Centers[K - 1] + Centers[K]) / 2;
    end;
    { bins without a width are left out }
    N := 1;
    for K := 1 to FCount do
      if Edges_[K] > Edges_[N - 1] then
      begin
        Edges_[N] := Edges_[K];
        Inc(N);
      end;
    SetLength(Edges_, N);
    FEdges[I] := Edges_;
  end;
end;

function TBinStep.Transform(const T: TTable): TTable;
var
  Values: TDoubleArray;
  Bins: TTableIntData;
  I, Row, K: Integer;
begin
  CheckFitted;
  Result := Tables.TableCopy(T);
  for I := 0 to High(FColumns) do
  begin
    Values := Tables.TableColumnValues(T, FColumns[I]);
    Bins := nil;
    SetLength(Bins, Length(Values));
    for Row := 0 to High(Values) do
    begin
      Bins[Row] := cTableMissing;
      if Tables.TableIsNaN(Values[Row]) then
        { values outside of the edges go to the first or the last bin }
        Continue;
      { a value on an edge belongs to the bin below, but to the one above
        with bkKMeans, as in the packages }
      K := 0;
      while (K < High(FEdges[I]) - 1) and
        ((Values[Row] > FEdges[I][K + 1]) or ((FKind = bkKMeans) and
        { the last bin has no border above it }
        (Values[Row] = FEdges[I][K + 1]))) do
        Inc(K);
      Bins[Row] := K;
    end;
    PutInts(Result, FColumns[I], Bins);
  end;
end;

function TBinStep.Clone: TTableStep;
begin
  Result := TBinStep.Create(FWanted, FKind, FCount);
end;

{ the columns of a table, changed }
function WithMatrix(const T: TTable; const Names: TStringArray;
  const X: TMlMatrix): TTable;
var
  I: Integer;
begin
  Result := Tables.TableCopy(T);
  for I := 0 to High(Names) do
    PutNumbers(Result, Names[I], X[I]);
end;

constructor TScaleStep.Create(const Columns: array of string;
  Kind: TScalerKind);
begin
  inherited Create(Columns);
  FScaler := TScaler.Create(Kind);
end;

destructor TScaleStep.Destroy;
begin
  FScaler.Free;
  inherited Destroy;
end;

procedure TScaleStep.Fit(const T: TTable);
begin
  FColumns := Choose(T, cTableNumericKinds);
  FScaler.Fit(TablesLearn.TableMatrix(T, FColumns));
end;

function TScaleStep.Transform(const T: TTable): TTable;
begin
  CheckFitted;
  Result := WithMatrix(T, FColumns, FScaler.Transform(
    { fitted and applied to the same columns, in the same order }
    TablesLearn.TableMatrix(T, FColumns)));
end;

function TScaleStep.Clone: TTableStep;
begin
  Result := TScaleStep.Create(FWanted, FScaler.Kind);
end;

constructor TOutlierStep.Create(const Columns: array of string;
  Threshold: Double);
begin
  inherited Create(Columns);
  FThreshold := Threshold;
end;

procedure TOutlierStep.Fit(const T: TTable);
begin
  { nothing to learn: the quartiles come from the table that is changed }
  FColumns := Choose(T, cTableNumericKinds);
end;

function TOutlierStep.Transform(const T: TTable): TTable;
var
  Name: string;
  Values, Present: TDoubleArray;
  First, Third, Range_: Double;
  Row: Integer;
begin
  CheckFitted;
  Result := Tables.TableCopy(T);
  for Name in FColumns do
  begin
    Values := Tables.TableColumnValues(T, Name);
    Present := PresentOf(Values);
    if Present <> nil then
    begin
      { the usual rule by the range between the quartiles }
      First := MachineLearning.Quantile(Present, 0.25);
      Third := MachineLearning.Quantile(Present, 0.75);
      Range_ := FThreshold * (Third - First);
      for Row := 0 to High(Values) do
        if not Tables.TableIsNaN(Values[Row]) then
          { an outlier becomes a missing value, for a later step to fill }
          if (Values[Row] > Third + Range_) or
            (Values[Row] < First - Range_) then
            Values[Row] := Tables.TableNaN;
    end;
    PutNumbers(Result, Name, Values);
  end;
end;

function TOutlierStep.Clone: TTableStep;
begin
  Result := TOutlierStep.Create(FWanted, FThreshold);
end;

{ ---- missing values }

{ NaN when there is no value }
function FillFor(const Values: TDoubleArray; Rule: TFillRule;
  Constant: Double): Double;
var
  Present: TDoubleArray;
  Order: TIntArray;
  I, Run, Longest: Integer;
begin
  { even for a column without any value }
  if Rule = frConstant then
    Exit(Constant);
  Present := PresentOf(Values);
  if Present = nil then
    Exit(Tables.TableNaN);
  case Rule of
    frMean: Result := StatsModels.StatsMean(Present);
    frMedian: Result := StatsModels.StatsMedian(Present);
  else
    { the most frequent value: the longest run in sorted order }
    Order := StatsModels.StatsArgSort(Present);
    Result := Present[Order[0]];
    Run := 0;
    Longest := 0;
    for I := 0 to High(Order) do
    begin
      if (I > 0) and (Present[Order[I]] = Present[Order[I - 1]]) then
        Inc(Run)
      else
        Run := 1;
      { only a longer run wins, so of equal ones the lowest value }
      if Run > Longest then
      begin
        Longest := Run;
        Result := Present[Order[I]];
      end;
    end;
  end;
end;

constructor TFillStep.Create(const Columns: array of string;
  Rule: TFillRule; Constant: Double);
begin
  inherited Create(Columns);
  FRule := Rule;
  FConstant := Constant;
end;

procedure TFillStep.Fit(const T: TTable);
var
  I, Row: Integer;
  Counts: TTable;
  Text: string;
begin
  { the most frequent value exists for texts as well }
  if FRule = frMostFrequent then
    FColumns := Choose(T, cAllKinds - [tckDate, tckDuration])
  else
    FColumns := Choose(T, cTableNumericKinds);
  FNumbers := nil;
  FTexts := nil;
  SetLength(FNumbers, Length(FColumns));
  SetLength(FTexts, Length(FColumns));
  for I := 0 to High(FColumns) do
    if Tables.TableColumnKindOf(T, FColumns[I]) in
      [tckString, tckCategory] then
    begin
      { the most frequent text; of equal ones the first in the alphabet }
      Counts := Tables.TableValueCounts(T, FColumns[I]);
      for Row := 0 to Counts.RowCount - 1 do
      begin
        { the counts fall, so nothing more to look at }
        if Tables.TableGet(Counts, Row, 'count') <
          Tables.TableGet(Counts, 0, 'count') then
          Break;
        Text := Tables.TableCellText(Counts, Row, FColumns[I]);
        if (Row = 0) or (Text < FTexts[I]) then
          FTexts[I] := Text;
      end;
    end
    else
      FNumbers[I] := FillFor(Tables.TableColumnValues(T, FColumns[I]),
        FRule, FConstant);
end;

function TFillStep.Transform(const T: TTable): TTable;
var
  I, Row: Integer;
  Name: string;
begin
  CheckFitted;
  Result := Tables.TableCopy(T);
  for I := 0 to High(FColumns) do
  begin
    Name := FColumns[I];
    for Row := 0 to T.RowCount - 1 do
      if Tables.TableIsMissing(T, Row, Name) then
        if Tables.TableColumnKindOf(T, Name) in [tckString, tckCategory]
          then
          Tables.TableSetString(Result, Row, Name, FTexts[I])
        { a column that had no values when fitting stays as it is }
        else if not Tables.TableIsNaN(FNumbers[I]) then
          Tables.TableSet(Result, Row, Name, FNumbers[I]);
  end;
end;

function TFillStep.Clone: TTableStep;
begin
  Result := TFillStep.Create(FWanted, FRule, FConstant);
end;

constructor TKnnFillStep.Create(const Columns: array of string;
  Neighbors: Integer; Weights: TNeighborWeights);
begin
  inherited Create(Columns);
  FImputer := TKnnImputer.Create(Neighbors);
  { the imputer does the work, on the columns as a matrix }
  FImputer.Weights := Weights;
end;

destructor TKnnFillStep.Destroy;
begin
  FImputer.Free;
  inherited Destroy;
end;

procedure TKnnFillStep.Fit(const T: TTable);
begin
  FColumns := Choose(T, cTableNumericKinds);
  FImputer.Fit(TablesLearn.TableMatrix(T, FColumns));
end;

function TKnnFillStep.Transform(const T: TTable): TTable;
begin
  CheckFitted;
  Result := WithMatrix(T, FColumns, FImputer.Transform(
    TablesLearn.TableMatrix(T, FColumns)));
end;

function TKnnFillStep.Clone: TTableStep;
begin
  Result := TKnnFillStep.Create(FWanted, FImputer.Neighbors,
    FImputer.Weights);
end;

constructor TModelFillStep.Create(const Columns: array of string;
  Model: TRegressor; Rounds: Integer; Start: TFillRule; Tolerance: Double);
begin
  inherited Create(Columns);
  { a pattern: each fit gets its own copy }
  FModel := Model;
  FRounds := Rounds;
  FStart := Start;
  FTolerance := Tolerance;
end;

destructor TModelFillStep.Destroy;
begin
  Clear;
  FModel.Free;
  inherited Destroy;
end;

procedure TModelFillStep.Clear;
var
  I: Integer;
begin
  { the copies that were fitted }
  for I := 0 to High(FModels) do
    FModels[I].Free;
  FModels := nil;
end;

{ the missing values replaced by FStarts }
function TModelFillStep.Started(const X: TMlMatrix): TMlMatrix;
var
  C, Row: Integer;
begin
  Result := nil;
  SetLength(Result, Length(X));
  for C := 0 to High(X) do
  begin
    Result[C] := Copy(X[C]);
    for Row := 0 to High(X[C]) do
      if Tables.TableIsNaN(X[C][Row]) then
        Result[C][Row] := FStarts[C];
  end;
end;

function TModelFillStep.Run(const X: TMlMatrix; Learning: Boolean):
  { each column with gaps is forecast from all the others, round after round }
  TMlMatrix;
var
  Missing, Known, Others: array of TIntArray;
  Round_, I, C, K, Row: Integer;
  Model: TRegressor;
  Forecast: TDoubleArray;
  Rest: TMlMatrix;
  Change, Largest: Double;
  Before: TMlMatrix;

  procedure Add(var List: TIntArray; Value: Integer);
  begin
    SetLength(List, Length(List) + 1);
    List[High(List)] := Value;
  end;

begin
  Result := Started(X);
  Missing := nil;
  Known := nil;
  Others := nil;
  SetLength(Missing, Length(X));
  SetLength(Known, Length(X));
  SetLength(Others, Length(X));
  Largest := 0;
  for C := 0 to High(X) do
  { the rows with a value to learn from, and those to fill }
  begin
    for Row := 0 to High(X[C]) do
      if Tables.TableIsNaN(X[C][Row]) then
        Add(Missing[C], Row)
      else
      begin
        Add(Known[C], Row);
        { the change below is measured against the largest known value }
        Largest := Max(Largest, Abs(X[C][Row]));
      end;
    for K := 0 to High(X) do
      if K <> C then
        Add(Others[C], K);
  end;
  if Learning then
    FRoundsDone := 0;
  { a new table needs the same rounds as in learning }
  for Round_ := 1 to IfThen(Learning, FRounds, FRoundsDone) do
  begin
    Before := nil;
    SetLength(Before, Length(X));
    { what the last round has given, for the comparison }
    for I := 0 to High(FOrder) do
      Before[FOrder[I]] := Copy(Result[FOrder[I]]);
    for I := 0 to High(FOrder) do
    begin
      C := FOrder[I];
      { the other columns, with all that is filled so far }
      Rest := MachineLearning.TakeColumns(Result, Others[C]);
      if Learning then
      begin
        { one model for each column and each round }
        Model := FModel.Clone;
        SetLength(FModels, Length(FModels) + 1);
        FModels[High(FModels)] := Model;
        Model.Fit(MachineLearning.TakeRows(Rest, Known[C]),
          MachineLearning.TakeValues(Result[C], Known[C]));
      end
      else
        { the models are stored round after round }
        Model := FModels[(Round_ - 1) * Length(FOrder) + I];
      { nothing to fill here, but the model may be needed for another table }
      if Missing[C] = nil then
        Continue;
      Forecast := Model.Predict(MachineLearning.TakeRows(Rest,
        Missing[C]));
      for K := 0 to High(Missing[C]) do
        Result[C][Missing[C][K]] := Forecast[K];
    end;
    if Learning then
    begin
      FRoundsDone := Round_;
      { the largest change that one row has seen in all its columns }
      Change := 0;
      for Row := 0 to MachineLearning.MatrixRows(X) - 1 do
      begin
        Forecast := nil;
        SetLength(Forecast, 1);
        for I := 0 to High(FOrder) do
          Forecast[0] := Forecast[0] + Abs(Result[FOrder[I]][Row] -
            Before[FOrder[I]][Row]);
        Change := Max(Change, Forecast[0]);
      end;
      { little has changed, so more rounds would not help }
      if Change < FTolerance * Largest then
        Break;
    end;
  end;
end;

procedure TModelFillStep.Fit(const T: TTable);
begin
  { fitting needs all the rounds anyway }
  FitTransform(T);
end;

function TModelFillStep.FitTransform(const T: TTable): TTable;
var
  X: TMlMatrix;
  Counts: TIntArray;
  C, K, Row: Integer;
begin
  Clear;
  FColumns := Choose(T, cTableNumericKinds);
  X := TablesLearn.TableMatrix(T, FColumns);
  FStarts := nil;
  FOrder := nil;
  Counts := nil;
  SetLength(FStarts, Length(X));
  SetLength(Counts, Length(X));
  for C := 0 to High(X) do
  begin
    { the first guess, to have a number everywhere }
    FStarts[C] := FillFor(X[C], FStart, 0);
    if Tables.TableIsNaN(FStarts[C]) then
      raise EMlError.CreateFmt('The column %s has no values',
        [FColumns[C]]);
    for Row := 0 to High(X[C]) do
      if Tables.TableIsNaN(X[C][Row]) then
        Inc(Counts[C]);
  end;
  { complete columns first, as they are also forecast for a table that lacks
    values there }
  for C := 0 to High(X) do
  { insertion by the number of gaps, the fewest first }
  begin
    K := Length(FOrder);
    while (K > 0) and (Counts[FOrder[K - 1]] > Counts[C]) do
      Dec(K);
    Insert(C, FOrder, K);
  end;
  { a single column has no others to learn from }
  if Length(X) < 2 then
    FOrder := nil;
  Result := WithMatrix(T, FColumns, Run(X, True));
end;

function TModelFillStep.Transform(const T: TTable): TTable;
begin
  CheckFitted;
  Result := WithMatrix(T, FColumns, Run(TablesLearn.TableMatrix(T,
    FColumns), False));
{ with the models learnt before }
end;

function TModelFillStep.Clone: TTableStep;
begin
  Result := TModelFillStep.Create(FWanted, FModel.Clone, FRounds, FStart,
    FTolerance);
end;

{ ---- steps of steps }

constructor TStepChain.Create(const Steps: array of TTableStep);
var
  I: Integer;
begin
  inherited Create([]);
  SetLength(FSteps, Length(Steps));
  { the chain owns the steps from now on }
  for I := 0 to High(Steps) do
    FSteps[I] := Steps[I];
end;

destructor TStepChain.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FSteps) do
    FSteps[I].Free;
  inherited Destroy;
end;

procedure TStepChain.Fit(const T: TTable);
begin
  FitTransform(T);
end;

function TStepChain.FitTransform(const T: TTable): TTable;
var
  I: Integer;
begin
  { each step is fitted to what the one before has made }
  Result := T;
  for I := 0 to High(FSteps) do
    Result := FSteps[I].FitTransform(Result);
end;

function TStepChain.Transform(const T: TTable): TTable;
var
  I: Integer;
begin
  Result := T;
  for I := 0 to High(FSteps) do
    Result := FSteps[I].Transform(Result);
end;

function TStepChain.Clone: TTableStep;
var
  Copies: array of TTableStep;
  I: Integer;
begin
  Copies := nil;
  SetLength(Copies, Length(FSteps));
  for I := 0 to High(FSteps) do
    Copies[I] := FSteps[I].Clone;
  Result := TStepChain.Create(Copies);
end;

constructor TColumnSteps.Create(KeepRest: Boolean);
begin
  inherited Create([]);
  FKeepRest := KeepRest;
end;

destructor TColumnSteps.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FParts) do
    FParts[I].Step.Free;
  inherited Destroy;
end;

procedure TColumnSteps.Add(Step: TTableStep; const Columns: array of string);
begin
  { the step belongs to this object now; nil passes the columns on }
  SetLength(FParts, Length(FParts) + 1);
  FParts[High(FParts)].Step := Step;
  FParts[High(FParts)].Columns := Listed(Columns);
end;

function TColumnSteps.Join(const T: TTable; Fitting: Boolean): TTable;
var
  I, C: Integer;
  Part, Rest: TTable;
begin
  Result := Tables.TableCreate;
  Result.RowCount := T.RowCount;
  Rest := Tables.TableCopy(T);
  for I := 0 to High(FParts) do
  begin
    { each step sees only its own columns }
    Part := Tables.TableSelectColumns(T, FParts[I].Columns);
    if FParts[I].Step <> nil then
      if Fitting then
        Part := FParts[I].Step.FitTransform(Part)
      else
        Part := FParts[I].Step.Transform(Part);
    for C := 0 to High(Part.Columns) do
    begin
      { two columns of one name could not be told apart }
      if Tables.TableFindColumn(Result, Part.Columns[C].Name) >= 0 then
        raise EMlError.CreateFmt('Two steps give a column %s',
          [Part.Columns[C].Name]);
      Tables.TablePutColumn(Result, Part.Columns[C]);
    end;
    for C := 0 to High(FParts[I].Columns) do
      { two steps may use the same column, so it may be gone already }
      if Tables.TableFindColumn(Rest, FParts[I].Columns[C]) >= 0 then
        Tables.TableDropColumn(Rest, FParts[I].Columns[C]);
  end;
  if FKeepRest then
    { the columns that no step has used come last }
    for C := 0 to High(Rest.Columns) do
      Tables.TablePutColumn(Result, Rest.Columns[C]);
end;

procedure TColumnSteps.Fit(const T: TTable);
begin
  Join(T, True);
end;

function TColumnSteps.FitTransform(const T: TTable): TTable;
begin
  Result := Join(T, True);
end;

function TColumnSteps.Transform(const T: TTable): TTable;
begin
  Result := Join(T, False);
end;

function TColumnSteps.Clone: TTableStep;
var
  Copy_: TColumnSteps;
  I: Integer;
begin
  Copy_ := TColumnSteps.Create(FKeepRest);
  for I := 0 to High(FParts) do
    { a part without a step only passes its columns on }
    if FParts[I].Step = nil then
      Copy_.Add(nil, FParts[I].Columns)
    else
      Copy_.Add(FParts[I].Step.Clone, FParts[I].Columns);
  Result := Copy_;
end;

{ ---- TTableModel }

constructor TTableModel.Create(Steps: TTableStep; Model: TRegressor;
  ScaleTarget: Boolean);
begin
  inherited Create;
  FSteps := Steps;
  FModel := Model;
  FScaleTarget := ScaleTarget;
  { 1 and 0: the target as it is }
  FScale := 1;
end;

destructor TTableModel.Destroy;
begin
  FSteps.Free;
  FModel.Free;
  inherited Destroy;
end;

procedure TTableModel.Fit(const T: TTable; const Target: string);
var
  Work: TTable;
  Y: TDoubleArray;
  Scaler: TScaler;
  Column: TMlMatrix;
begin
  FTarget := Target;
  Y := TablesLearn.TableTarget(T, Target);
  Work := Tables.TableCopy(T);
  { the steps must not see the target }
  Tables.TableDropColumn(Work, Target);
  if FSteps <> nil then
    Work := FSteps.FitTransform(Work);
  { the names in their order, so that new tables give the same matrix }
  FFeatures := Tables.TableColumnNames(Work);
  FCenter := 0;
  FScale := 1;
  { to a mean of 0 and a spread of 1, and back in Predict }
  if FScaleTarget then
  begin
    Column := nil;
    SetLength(Column, 1);
    Column[0] := Y;
    Scaler := TScaler.Create(skStandard);
    try
      Scaler.Fit(Column);
      Y := Scaler.Transform(Column)[0];
      FCenter := Scaler.Center[0];
      FScale := Scaler.Scale[0];
    finally
      Scaler.Free;
    end;
  end;
  FModel.Fit(TablesLearn.TableMatrix(Work, FFeatures), Y);
end;

function TTableModel.Prepared(const T: TTable): TMlMatrix;
var
  Work: TTable;
begin
  if FFeatures = nil then
    raise EMlError.Create('The model is not fitted');
  Work := Tables.TableCopy(T);
  { a table for a forecast may have the target or not }
  if Tables.TableFindColumn(Work, FTarget) >= 0 then
    Tables.TableDropColumn(Work, FTarget);
  if FSteps <> nil then
    Work := FSteps.Transform(Work);
  { by the names from Fit, whatever the order in this table }
  Result := TablesLearn.TableMatrix(Work, FFeatures);
end;

function TTableModel.Predict(const T: TTable): TTableColumnData;
var
  I: Integer;
begin
  Result := FModel.Predict(Prepared(T));
  for I := 0 to High(Result) do
    { back to the units of the target }
    Result[I] := Result[I] * FScale + FCenter;
end;

function TTableModel.Clone: TTableModel;
var
  Steps: TTableStep;
begin
  Steps := nil;
  if FSteps <> nil then
    Steps := FSteps.Clone;
  Result := TTableModel.Create(Steps, FModel.Clone, FScaleTarget);
end;

function TTableModel.CrossValidate(const T: TTable; const Target: string;
  const Folds: TFolds; Measure: TErrorMeasure): TDoubleArray;
var
  I: Integer;
  Copy_: TTableModel;
  Test: TTable;
begin
  Result := nil;
  SetLength(Result, Length(Folds));
  for I := 0 to High(Folds) do
  begin
    { a fresh copy for each fold, so that the steps learn from its rows alone
      }
    Copy_ := Self.Clone;
    try
      Copy_.Fit(Tables.TableTakeRows(T, Folds[I].Train), Target);
      Test := Tables.TableTakeRows(T, Folds[I].Test);
      Result[I] := MachineLearning.MeasureError(
        TablesLearn.TableTarget(Test, Target), Copy_.Predict(Test),
        Measure);
    finally
      Copy_.Free;
    end;
  end;
end;

procedure TrainTestSplit(const T: TTable; TestShare: Double; Seed: UInt32;
  out Train, Test: TTable);
var
  Random_: TNumpyRandom;
  Order: TIntArray;
  Count: Integer;
begin
  { as in train_test_split of scikit-learn, which rounds the test up }
  if not ((TestShare > 0) and (TestShare < 1)) then
    raise EMlError.Create('The share for the test lies between 0 and 1');
  Count := Ceil(TestShare * T.RowCount);
  if (Count = 0) or (Count >= T.RowCount) then
    raise EMlError.CreateFmt('With n_samples=%d the resulting train set' +
      ' will be empty', [T.RowCount]);
  NumpyRandom.Seed(Random_, Seed);
  { the same seed gives the same rows as in Python }
  Order := NumpyRandom.Permutation(Random_, T.RowCount);
  { the first ones for the test, the rest for training }
  Test := Tables.TableTakeRows(T, Copy(Order, 0, Count));
  Train := Tables.TableTakeRows(T, Copy(Order, Count, T.RowCount - Count));
end;

end.
