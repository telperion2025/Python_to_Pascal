program test_Neighbors;

{ Tests of the unit Neighbors against scikit-learn. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, Json, Tables, MachineLearning, MlCluster, Neighbors,
  TestKit;

var
  Train, Test: TMlMatrix;
  Target: TDoubleArray;

function Numbers(const Text: string): TDoubleArray;
var
  Parts: TStringArray;
  I: Integer;
begin
  Result := nil;
  Parts := Text.Split([' ']);
  SetLength(Result, Length(Parts));
  for I := 0 to High(Parts) do
    if Parts[I] = 'nan' then
      Result[I] := Tables.TableNaN
    else
      Result[I] := Json.PythonFloatParse(Parts[I]);
end;

function Matrix(Rows, Columns: Integer; const Text: string): TMlMatrix;
var
  Values: TDoubleArray;
  C: Integer;
begin
  Result := nil;
  Values := Numbers(Text);
  SetLength(Result, Columns);
  for C := 0 to Columns - 1 do
    Result[C] := Copy(Values, C * Rows, Rows);
end;

procedure SetTrain(Rows, Columns: Integer; const Text: string);
begin
  Train := Matrix(Rows, Columns, Text);
end;

procedure SetTest(Rows, Columns: Integer; const Text: string);
begin
  Test := Matrix(Rows, Columns, Text);
end;

procedure SetY(const Text: string);
begin
  Target := Numbers(Text);
end;

procedure CheckAll(const Expected: string; const Got: TDoubleArray;
  const What: string);
var
  Wanted: TDoubleArray;
  I: Integer;
begin
  Wanted := Numbers(Expected);
  TestKit.CheckInt(Length(Wanted), Length(Got), What + ', count');
  for I := 0 to High(Wanted) do
    if I < Length(Got) then
      TestKit.CheckNear(Wanted[I], Got[I], Format('%s, %d', [What, I]),
        1e-7);
end;

function Flat(const Rows: TRowLists): TDoubleArray;
var
  I, K: Integer;
begin
  Result := nil;
  for I := 0 to High(Rows) do
    for K := 0 to High(Rows[I]) do
      Insert(Rows[I][K], Result, Length(Result));
end;

function FlatReals(const Rows: TDistanceLists): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(Rows) do
    Insert(Rows[I], Result, Length(Result));
end;

function Reals(const Values: TIntArray): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Values));
  for I := 0 to High(Values) do
    Result[I] := Values[I];
end;

function Columns(const X: TMlMatrix): TDoubleArray;
var
  C: Integer;
begin
  Result := nil;
  for C := 0 to High(X) do
    Insert(X[C], Result, Length(Result));
end;

procedure CheckNearest(Metric: TNeighborMetric; Count: Integer;
  const Rows, Distances: string);
var
  Search: TNeighborSearch;
  GotRows: TRowLists;
  GotDistances: TDistanceLists;
begin
  Search := TNeighborSearch.Create(Train, Metric);
  try
    Search.Nearest(Test, Count, GotRows, GotDistances);
    CheckAll(Rows, Flat(GotRows), 'nearest rows');
    CheckAll(Distances, FlatReals(GotDistances), 'their distances');
  finally
    Search.Free;
  end;
end;

procedure CheckOthers(Metric: TNeighborMetric; Count: Integer;
  const Rows, Distances: string);
var
  Search: TNeighborSearch;
  GotRows: TRowLists;
  GotDistances: TDistanceLists;
begin
  Search := TNeighborSearch.Create(Train, Metric);
  try
    Search.NearestOthers(Count, GotRows, GotDistances);
    CheckAll(Rows, Flat(GotRows), 'other rows');
    CheckAll(Distances, FlatReals(GotDistances), 'their distances');
  finally
    Search.Free;
  end;
end;

procedure CheckWithin(Metric: TNeighborMetric; Radius: Double;
  const Counts: string);
var
  Search: TNeighborSearch;
  Rows: TRowLists;
  Got: TDoubleArray;
  I: Integer;
begin
  Search := TNeighborSearch.Create(Train, Metric);
  try
    Rows := Search.Within(Test, Radius);
    Got := nil;
    for I := 0 to High(Rows) do
      Insert(Length(Rows[I]), Got, I);
    CheckAll(Counts, Got, 'rows within');
  finally
    Search.Free;
  end;
end;

procedure CheckModels(Metric: TNeighborMetric; Weights: TNeighborWeights;
  const Values, Shares, Classes: string);
var
  Model: TKnnRegressor;
  Again: TRegressor;
  Classifier: TKnnClassifier;
  Mixed: TMlMatrix;
  Head: TDoubleArray;
  Labels: TIntArray;
  I, C: Integer;
begin
  Mixed := nil;
  Labels := nil;
  SetLength(Mixed, Length(Test));
  for C := 0 to High(Test) do
  begin
    Mixed[C] := Copy(Test[C]);
    { not Insert(Copy(...), ...), which FPC 3.2.2 compiles wrongly for
      64-bit Windows }
    Head := Copy(Train[C], 0, 2);
    Insert(Head, Mixed[C], Length(Mixed[C]));
  end;
  SetLength(Labels, Length(Target));
  for I := 0 to High(Target) do
    if Target[I] >= 1 then
      Labels[I] := 3
    else if Target[I] >= -1.5 then
      Labels[I] := 1
    else
      Labels[I] := -1;
  Again := nil;
  Classifier := nil;
  Model := TKnnRegressor.Create(6);
  try
    Model.Metric := Metric;
    Model.Weights := Weights;
    Model.Fit(Train, Target);
    CheckAll(Values, Model.Predict(Mixed), 'values');
    Again := Model.Clone;
    Again.Fit(Train, Target);
    CheckAll(Values, Again.Predict(Mixed), 'values of the clone');
    Classifier := TKnnClassifier.Create(6);
    Classifier.Metric := Metric;
    Classifier.Weights := Weights;
    Classifier.Fit(Train, Labels);
    CheckAll('-1 1 3', Reals(Classifier.Classes), 'the classes');
    CheckAll(Shares, Columns(Classifier.Probabilities(Mixed)),
      'probabilities');
    CheckAll(Classes, Reals(Classifier.Predict(Mixed)), 'classes');
  finally
    Classifier.Free;
    Again.Free;
    Model.Free;
  end;
end;

procedure CheckOutliers(Score: TKnnScore; const Scores, Outliers: string;
  Threshold: Double; const Others: string);
var
  Finder: TKnnOutliers;
begin
  Finder := TKnnOutliers.Create(0.1);
  try
    Finder.Score := Score;
    Finder.Fit(Train);
    CheckAll(Scores, Finder.Scores, 'scores');
    CheckAll(Outliers, Reals(Finder.Outliers), 'outliers');
    TestKit.CheckNear(Threshold, Finder.Threshold, 'threshold', 1e-9);
    CheckAll(Others, Finder.Decision(Test), 'scores of other rows');
    TestKit.CheckInt(Ord(Finder.Decision(Test)[0] > Threshold),
      Finder.Predict(Test)[0], 'the first of them');
  finally
    Finder.Free;
  end;
end;

procedure CheckImputer(Count: Integer; Weights: TNeighborWeights;
  const Filled, Others: string);
var
  Imputer: TKnnImputer;
begin
  Imputer := TKnnImputer.Create(Count);
  try
    Imputer.Weights := Weights;
    Imputer.Fit(Train);
    CheckAll(Filled, Columns(Imputer.Transform(Train)), 'filled');
    CheckAll(Others, Columns(Imputer.Transform(Test)), 'filled others');
  finally
    Imputer.Free;
  end;
end;

{$I neighbors_goldens.inc}

{ the tree must find what looking at all rows finds, also with many rows at
  the same distance }
procedure CheckTree;
var
  X: TMlMatrix;
  Search: TNeighborSearch;
  Rows: TRowLists;
  Distances: TDistanceLists;
  All: TMlMatrix;
  I, K, C, Best, Row: Integer;
  Seed: Int64;
  Taken: array of Boolean;
begin
  X := nil;
  Taken := nil;
  SetLength(X, 2, 400);
  Seed := 7;
  for C := 0 to 1 do
    for I := 0 to 399 do
    begin
      Seed := (Seed * 1103515245 + 12345) mod 2147483648;
      X[C][I] := (Seed shr 16) mod 12;
    end;
  All := MlCluster.PairDistances(X);
  Search := TNeighborSearch.Create(X);
  try
    TestKit.CheckInt(400, Search.RowCount, 'rows');
    Search.Nearest(X, 9, Rows, Distances);
    for Row := 0 to 399 do
    begin
      Taken := nil;
      SetLength(Taken, 400);
      for K := 0 to 8 do
      begin
        Best := -1;
        for I := 0 to 399 do
          if not Taken[I] and ((Best < 0) or (All[Row][I] < All[Row][Best]))
            then
            Best := I;
        Taken[Best] := True;
        if Rows[Row][K] <> Best then
          TestKit.CheckInt(Best, Rows[Row][K], Format('row %d, %d',
            [Row, K]));
      end;
    end;
    TestKit.Check(True, 'ties');
  finally
    Search.Free;
  end;
end;

procedure CheckErrors;
var
  Search: TNeighborSearch;
  Rows: TRowLists;
  Distances: TDistanceLists;
  X: TMlMatrix;
  Model: TKnnRegressor;
begin
  X := Matrix(3, 1, '1 2 4');
  Model := nil;
  Search := TNeighborSearch.Create(X);
  try
    try
      Search.Nearest(X, 4, Rows, Distances);
      TestKit.Check(False, 'too many');
    except
      on E: EMlError do
        TestKit.CheckStr('Expected n_neighbors <= n_samples_fit, but' +
          ' n_neighbors = 4, n_samples_fit = 3', E.Message, 'too many');
    end;
    try
      Search.Nearest(Matrix(1, 1, 'nan'), 1, Rows, Distances);
      TestKit.Check(False, 'missing');
    except
      on E: EMlError do
        TestKit.Check(True, 'missing');
    end;
    Model := TKnnRegressor.Create;
    try
      Model.Predict(X);
      TestKit.Check(False, 'not fitted');
    except
      on E: EMlError do
        TestKit.CheckStr('The model is not fitted', E.Message, 'not fitted');
    end;
  finally
    Model.Free;
    Search.Free;
  end;
end;

begin
  AllGoldens;
  CheckTree;
  CheckErrors;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
