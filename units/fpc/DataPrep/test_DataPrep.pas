program test_DataPrep;

{ Tests of the unit DataPrep against scikit-learn, feature_engine and
  category_encoders. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, Json, Tables, TablesText, MachineLearning, MlLinear,
  MlTree, TablesLearn, Neighbors, DataPrep, TestKit;

var
  Train, Test: TTable;
  StepCount: Integer = 0;

function Numbers(const Text: string): TDoubleArray;
var
  Parts: TStringArray;
  I: Integer;
begin
  Result := nil;
  Parts := Text.Split([' ']);
  SetLength(Result, Length(Parts));
  for I := 0 to High(Parts) do
    Result[I] := Json.PythonFloatParse(Parts[I]);
end;

procedure CheckNumbers(const Expected: string; const Got: TDoubleArray;
  const What: string);
var
  Wanted: TDoubleArray;
  I: Integer;
begin
  Wanted := Numbers(Expected);
  TestKit.CheckInt(Length(Got), Length(Wanted), What + ': count');
  if Length(Got) = Length(Wanted) then
    for I := 0 to High(Got) do
      TestKit.CheckNear(Wanted[I], Got[I], What + ' ' + IntToStr(I),
        1E-9 * (1 + Abs(Wanted[I])));
end;

{ one check for each column }
procedure CheckTable(const Expected: string; const Got: TTable;
  const What: string; Tolerance: Double);
var
  Wanted: TTable;
  Name, Fault, Text: string;
  Row: Integer;
  A, B: TDoubleArray;
begin
  Wanted := TablesText.TableFromCsv(Expected);
  TestKit.CheckStr(string.Join('|', Tables.TableColumnNames(Wanted)),
    string.Join('|', Tables.TableColumnNames(Got)), What + ': columns');
  TestKit.CheckInt(Got.RowCount, Wanted.RowCount, What + ': rows');
  if (Got.RowCount <> Wanted.RowCount) or
    (Length(Got.Columns) <> Length(Wanted.Columns)) then
    Exit;
  for Name in Tables.TableColumnNames(Wanted) do
  begin
    if Tables.TableFindColumn(Got, Name) < 0 then
      Continue;
    Fault := '';
    if Tables.TableColumnKindOf(Wanted, Name) in [tckFloat, tckInt] then
    begin
      A := Tables.TableColumnValues(Wanted, Name);
      B := Tables.TableColumnValues(Got, Name);
      for Row := 0 to High(A) do
        if Tables.TableIsNaN(A[Row]) or Tables.TableIsNaN(B[Row]) then
        begin
          if Tables.TableIsNaN(A[Row]) <> Tables.TableIsNaN(B[Row]) then
            Fault := Format('row %d: one is missing', [Row]);
        end
        else if Abs(A[Row] - B[Row]) > Tolerance * (1 + Abs(A[Row])) then
          Fault := Format('row %d: %.15g instead of %.15g', [Row, B[Row],
            A[Row]]);
    end
    else
      for Row := 0 to Wanted.RowCount - 1 do
      begin
        Text := Tables.TableCellText(Got, Row, Name);
        if (Tables.TableIsMissing(Wanted, Row, Name) <>
          Tables.TableIsMissing(Got, Row, Name)) or
          (Tables.TableCellText(Wanted, Row, Name) <> Text) then
          Fault := Format('row %d: %s', [Row, Text]);
      end;
    TestKit.CheckStr('', Fault, What + ': ' + Name);
  end;
end;

procedure SetTables(const TrainText, TestText: string);
begin
  Train := TablesText.TableFromCsv(TrainText);
  Test := TablesText.TableFromCsv(TestText);
end;

{ Frees Step }
procedure CheckStep(Step: TTableStep; const TrainText, TestText: string;
  Tolerance: Double);
var
  Copy_: TTableStep;
  What: string;
begin
  Inc(StepCount);
  What := Format('step %d, %s', [StepCount, Step.ClassName]);
  Copy_ := Step.Clone;
  try
    CheckTable(TrainText, Step.FitTransform(Train), What, Tolerance);
    CheckTable(TestText, Step.Transform(Test), What + ' later', Tolerance);
    Copy_.Fit(Train);
    CheckTable(TestText, Copy_.Transform(Test), What + ' copy', Tolerance);
  finally
    Copy_.Free;
    Step.Free;
  end;
end;

procedure CheckRounds(const Columns: array of string; Most, Expected:
  Integer);
var
  Step: TModelFillStep;
begin
  Step := TModelFillStep.Create(Columns, TLinearRegression.Create, Most);
  try
    Step.Fit(Train);
    TestKit.CheckInt(Step.RoundsDone, Expected, 'rounds');
  finally
    Step.Free;
  end;
end;

{ Columns: the names for each step, with commas }
function Joined(const Steps: array of TTableStep;
  const Columns: array of string): TTableStep;
var
  Parts: TColumnSteps;
  I: Integer;
begin
  Parts := TColumnSteps.Create(True);
  for I := 0 to High(Steps) do
    Parts.Add(Steps[I], Columns[I].Split([',']));
  Result := Parts;
end;

{ leaves the parts in Train and Test }
procedure CheckSplit(const All: string; Share: Double; Seed: UInt32;
  const First, Second: string);
begin
  DataPrep.TrainTestSplit(TablesText.TableFromCsv(All), Share, Seed, Train,
    Test);
  CheckTable(First, Train, 'split: train', 0);
  CheckTable(Second, Test, 'split: test', 0);
end;

procedure CheckModel(Scaled: Boolean; const Forecast, Errors, Shares:
  string);
var
  Parts: TColumnSteps;
  Model: TTableModel;
  Folds: TFolds;
begin
  Parts := TColumnSteps.Create;
  Parts.Add(TScaleStep.Create([]), ['gpa', 'income', 'aged']);
  Parts.Add(TOrdinalStep.Create('gender', []), ['gender']);
  Model := TTableModel.Create(TStepChain.Create([Parts,
    TKnnFillStep.Create([], 5)]), TRidge.Create(1), Scaled);
  try
    Folds := MachineLearning.KFoldShuffled(Train.RowCount, 5, 0);
    CheckNumbers(Errors, Model.CrossValidate(Train, 'wage', Folds, emMae),
      'mean absolute errors');
    CheckNumbers(Shares, Model.CrossValidate(Train, 'wage', Folds, emR2),
      'explained shares');
    Model.Fit(Train, 'wage');
    TestKit.CheckStr('gpa,income,aged,gender',
      string.Join(',', Model.Features), 'features');
    CheckNumbers(Forecast, Model.Predict(Test), 'forecast');
    { the target is not needed }
    CheckNumbers(Forecast, Model.Predict(Tables.TableSelectColumns(Test,
      ['gender', 'aged', 'income', 'gpa'])), 'forecast without target');
  finally
    Model.Free;
  end;
end;

{$I dataprep_goldens.inc}

{ random forests as the model that fills gaps }
procedure TestForest;
var
  T, Filled: TTable;
  Step: TModelFillStep;
  Values: TDoubleArray;
  Row, I: Integer;
  Forest: TRandomForest;
begin
  { B is twice A; every seventh value is taken away }
  T := Tables.TableCreate;
  Values := nil;
  SetLength(Values, 140);
  for Row := 0 to 139 do
    Values[Row] := (Row * 37) mod 140;
  Tables.TableAddColumn(T, 'a', Values);
  for Row := 0 to 139 do
    if Row mod 7 = 0 then
      Values[Row] := Tables.TableNaN
    else
      Values[Row] := 2 * Values[Row];
  Tables.TableAddColumn(T, 'b', Values);
  Forest := TRandomForest.Create(20);
  Step := TModelFillStep.Create([], Forest, 3);
  try
    Filled := Step.FitTransform(T);
    I := 0;
    for Row := 0 to 139 do
      if Abs(Tables.TableGet(Filled, Row, 'b') -
        2 * Tables.TableGet(Filled, Row, 'a')) > 15 then
        Inc(I);
    TestKit.CheckInt(I, 0, 'forest: values far away');
  finally
    Step.Free;
  end;
end;

procedure CheckRefused(Step: TTableStep; const T: TTable;
  const Expected: string);
var
  Text: string;
begin
  Text := 'nothing';
  try
    try
      Step.FitTransform(T);
    except
      on E: EMlError do
        Text := E.Message;
    end;
  finally
    Step.Free;
  end;
  TestKit.CheckStr(Expected, Text, 'refused');
end;

procedure TestRefused;
var
  T, First, Second: TTable;
  Step: TTableStep;
  Text: string;
  Parts: TColumnSteps;
begin
  T := TablesText.TableFromCsv('a,b,c'#10'1,x,'#10'0,y,'#10'3,x,'#10);
  CheckRefused(TFormulaStep.Create(['a'], fkLog), T,
    'The column a has values for which this formula is not defined: 0');
  CheckRefused(TFormulaStep.Create(['a'], fkReciprocal), T,
    'The column a has values for which this formula is not defined: 0');
  CheckRefused(TFormulaStep.Create(['a'], fkBoxCox), T,
    'The column a has values that are not above 0');
  CheckRefused(TScaleStep.Create(['b']), T, 'The column b is of the kind ' +
    Tables.TableKindName(tckString) + ', with which this step cannot work');
  CheckRefused(TBinStep.Create(['c'], bkWidth, 3), T,
    'The column c has no values');
  CheckRefused(TModelFillStep.Create(['a', 'c'], TLinearRegression.Create),
    T, 'The column c has no values');
  CheckRefused(TOrdinalStep.Create('b', ['x']), T,
    'Found unknown category y in column b');
  Parts := TColumnSteps.Create;
  Parts.Add(nil, ['a', 'b']);
  Parts.Add(nil, ['a']);
  CheckRefused(Parts, T, 'Two steps give a column a');
  Step := TScaleStep.Create([]);
  try
    Text := 'nothing';
    try
      Step.Transform(T);
    except
      on E: EMlError do
        Text := E.Message;
    end;
    TestKit.CheckStr('This step is not fitted, or found no columns', Text,
      'not fitted');
  finally
    Step.Free;
  end;
  Text := 'nothing';
  try
    DataPrep.TrainTestSplit(T, 0.9, 1, First, Second);
  except
    on E: EMlError do
      Text := E.Message;
  end;
  TestKit.CheckStr('With n_samples=3 the resulting train set will be empty',
    Text, 'split');
end;

begin
  AllGoldens;
  TestForest;
  TestRefused;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
