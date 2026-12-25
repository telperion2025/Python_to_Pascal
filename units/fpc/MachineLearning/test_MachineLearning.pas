program test_MachineLearning;

{ Console test runner for NumpyRandom, MachineLearning, MlLinear, MlTree,
  MlBoost, MlNgboost, MlCluster, MlSearch, MlInspect and TablesLearn.
  The first part compares with machinelearning_goldens.inc, recorded from
  scikit-learn, LightGBM, NGBoost, Optuna, shap and others by
  src/machinelearning_goldens.py. The second part checks what has no
  counterpart there, errors and limits.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, PyTypes, TestKit, MathX, Json, StatsModels, NumpyRandom,
  MachineLearning, MlLinear, MlTree, MlBoost, MlNgboost, MlCluster, MlSearch,
  MlInspect, Tables, TablesText, TablesLearn;

{$I machinelearning_goldens.inc}

var
  { The tables: four columns, with gaps, target and weights; and a larger one
    with six }
  X, Gaps, Big: TMlMatrix;
  Y, W, BigY, BigW: TDoubleArray;

{ ---- Goldens ---- }

function ToFloats(const Text: string): TDoubleArray;
var
  V: TJsonValue;
  I: Integer;
begin
  V := Json.JsonParse(Text);
  Result := nil;
  SetLength(Result, Length(V.Items));
  for I := 0 to High(Result) do
    if V.Items[I].Kind = jkNull then
      Result[I] := MathX.NaN
    else
      Result[I] := V.Items[I].NumberValue;
end;

function Golden(const Name: string): TDoubleArray;
var
  I: Integer;
begin
  for I := 0 to High(MlNames) do
    if MlNames[I] = Name then
      Exit(ToFloats(MlExpected[I]));
  TestKit.Check(False, 'no golden ' + Name);
  Result := nil;
end;

{ The largest difference, relative to the value if that is above 1 }
procedure Compare(const Name: string; const Actual: TDoubleArray;
  Tol: Double = 1e-9);
var
  Expected: TDoubleArray;
  Away: Double;
  I: Integer;
begin
  Expected := Golden(Name);
  TestKit.CheckInt(Length(Expected), Length(Actual), Name + ': length');
  if Length(Expected) <> Length(Actual) then
    Exit;
  Away := 0.0;
  for I := 0 to High(Expected) do
    if Math.IsNan(Expected[I]) or Math.IsNan(Actual[I]) then
    begin
      if Math.IsNan(Expected[I]) <> Math.IsNan(Actual[I]) then
        Away := MathX.Inf;
    end
    else
      Away := Math.Max(Away, Abs(Expected[I] - Actual[I]) /
        Math.Max(1.0, Abs(Expected[I])));
  TestKit.Check(Away <= Tol, Format('%s: %.3g away', [Name, Away]));
end;

function Join(const Parts: array of TDoubleArray): TDoubleArray;
var
  I, K, Next: Integer;
begin
  Next := 0;
  for I := 0 to High(Parts) do
    Next := Next + Length(Parts[I]);
  Result := nil;
  SetLength(Result, Next);
  Next := 0;
  for I := 0 to High(Parts) do
    for K := 0 to High(Parts[I]) do
    begin
      Result[Next] := Parts[I][K];
      Inc(Next);
    end;
end;

function Numbers(const Values: array of Double): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Values));
  for I := 0 to High(Values) do
    Result[I] := Values[I];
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

function Texts(const Values: array of string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Values));
  for I := 0 to High(Values) do
    Result[I] := Values[I];
end;

{ The first rows of every column }
function FirstRows(const A: TMlMatrix; Count: Integer): TMlMatrix;
var
  J: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for J := 0 to High(A) do
    Result[J] := Copy(A[J], 0, Count);
end;

procedure LoadData;
var
  I: Integer;
begin
  SetLength(X, 4);
  SetLength(Gaps, 4);
  SetLength(Big, 6);
  for I := 0 to 3 do
  begin
    X[I] := ToFloats(MlData[I]);
    Gaps[I] := ToFloats(MlData[4 + I]);
  end;
  Y := ToFloats(MlData[8]);
  W := ToFloats(MlData[9]);
  for I := 0 to 5 do
    Big[I] := ToFloats(MlData[10 + I]);
  BigY := ToFloats(MlData[16]);
  BigW := ToFloats(MlData[17]);
end;

procedure TestRandom;
var
  R: TNumpyRandom;
  All: TDoubleArray;

  procedure Put(Value: Double);
  begin
    SetLength(All, Length(All) + 1);
    All[High(All)] := Value;
  end;

var
  I: Integer;
begin
  All := nil;
  NumpyRandom.Seed(R, 42);
  for I := 1 to 3 do
    Put(NumpyRandom.RandomSample(R));
  for I := 1 to 3 do
    Put(NumpyRandom.Uniform(R, -2, 5));
  for I := 1 to 5 do
    Put(NumpyRandom.RandInt(R, 0, 10));
  All := Join([All, Reals(NumpyRandom.RandInts(R, 3, 2000000000, 3))]);
  for I := 1 to 5 do
    Put(NumpyRandom.StandardNormal(R));
  for I := 1 to 2 do
    Put(NumpyRandom.Normal(R, 3, 2));
  All := Join([All, Reals(NumpyRandom.Permutation(R, 12)),
    Reals(NumpyRandom.ChoiceDistinct(R, 20, 6)),
    Reals(NumpyRandom.ChoiceWeighted(R, Numbers([0.1, 0.2, 0.3, 0.4]),
    6))]);
  for I := 1 to 2 do
    Put(NumpyRandom.RandInt(R, 0, 2147483647));
  Compare('random', All);
end;

procedure TestPreparation;
const
  cNames: array[TScalerKind] of string = ('', 'standard', 'minmax',
    'robust');
  cEncoders: array[TEncoderKind] of string = ('ordinal', 'onehot', 'count',
    'frequency', 'target');
var
  Scaler: TScaler;
  Encoder: TCategoryEncoder;
  Back: TMlMatrix;
  Cities, Seen: TStringArray;
  Forecast: TDoubleArray;
  Line: TLinearRegression;
  Kind: TScalerKind;
  Way: TEncoderKind;
  Model: TRidge;
  I: Integer;
  Away: Double;

  function AllOf(const Folds: TFolds): TDoubleArray;
  var
    K: Integer;
  begin
    Result := nil;
    for K := 0 to High(Folds) do
      Result := Join([Result, Reals(Folds[K].Train),
        Reals(Folds[K].Test)]);
  end;

begin
  for Kind := skStandard to skRobust do
  begin
    Scaler := TScaler.Create(Kind);
    try
      Scaler.Fit(Gaps);
      Back := Scaler.Transform(Gaps);
      Compare(cNames[Kind], Join(Back));
      Back := Scaler.Inverse(Back);
      Away := 0.0;
      for I := 0 to High(Back[1]) do
        if not Math.IsNan(Gaps[1][I]) then
          Away := Math.Max(Away, Abs(Back[1][I] - Gaps[1][I]));
      TestKit.Check(Away < 1e-12, cNames[Kind] + ' and back');
    finally
      Scaler.Free;
    end;
  end;
  Cities := Texts(['York', 'Bath', 'York', 'Ely', 'Bath', 'York', 'York',
    'Ely', 'Hull', 'York']);
  Seen := Texts(['York', 'Bath', 'York', 'Ely', 'Rye']);
  for Way := Low(TEncoderKind) to High(TEncoderKind) do
  begin
    Encoder := TCategoryEncoder.Create(Way);
    try
      Encoder.MinSamplesLeaf := 2;
      Encoder.Smoothing := 1.5;
      Encoder.Fit(Cities, Numbers([3, 5, 4, 9, 6, 2, 5, 8, 7, 4]));
      Compare(cEncoders[Way], Join(Encoder.Transform(Seen)));
      if Way = ekOneHot then
      begin
        TestKit.CheckStrArray(['city_York', 'city_Bath', 'city_Ely',
          'city_Hull'], Encoder.Names('city'), 'names of the columns');
        Encoder.DropFirst := True;
        TestKit.CheckInt(3, Length(Encoder.Transform(Seen)),
          'first category dropped');
      end;
    finally
      Encoder.Free;
    end;
  end;
  Line := TLinearRegression.Create;
  try
    Line.Fit(X, Y);
    Forecast := Line.Predict(X);
  finally
    Line.Free;
  end;
  Compare('errors', Numbers([
    MachineLearning.MeasureError(Y, Forecast, emMae),
    MachineLearning.MeasureError(Y, Forecast, emMse),
    MachineLearning.MeasureError(Y, Forecast, emRmse),
    MachineLearning.MeasureError(Y, Forecast, emMape),
    MachineLearning.MeasureError(Y, Forecast, emMedianAe),
    MachineLearning.MeasureError(Y, Forecast, emR2),
    MachineLearning.PinballLoss(Y, Forecast, 0.3),
    MachineLearning.Quantile(Y, 0.37)]));
  Compare('kfold', AllOf(MachineLearning.KFold(14, 4)));
  Compare('kfold shuffled', AllOf(MachineLearning.KFoldShuffled(14, 4, 9)));
  Compare('time split', AllOf(MachineLearning.TimeSeriesSplit(23, 4)));
  Compare('time split limits', AllOf(MachineLearning.TimeSeriesSplit(25, 3,
    6, 4, 2)));
  Model := TRidge.Create;
  try
    Compare('cross predict', MachineLearning.CrossValPredict(Model, X, Y,
      MachineLearning.KFold(Length(Y), 5)));
    TestKit.CheckInt(5, Length(MachineLearning.CrossValidate(Model, X, Y,
      MachineLearning.KFold(Length(Y), 5))), 'one error per fold');
  finally
    Model.Free;
  end;
end;

procedure TestLinear;
var
  Line: TLinearRegression;
  Ridge: TRidge;
  RidgeCv: TRidgeCv;
  Net: TElasticNet;
  Lasso: TElasticNetCv;
begin
  Line := TLinearRegression.Create;
  Ridge := TRidge.Create(3);
  RidgeCv := TRidgeCv.Create([0.1, 1, 10, 100]);
  Net := TElasticNet.Create(0.1, 0.3);
  Lasso := TElasticNetCv.Create;
  try
    Line.Fit(X, Y);
    Compare('linear', Join([Numbers([Line.Intercept]), Line.Coef]));
    Line.FitIntercept := False;
    Line.Fit(X, Y, W);
    Compare('linear weights', Line.Coef);
    Ridge.Fit(X, Y, W);
    Compare('ridge', Join([Numbers([Ridge.Intercept]), Ridge.Coef]));
    RidgeCv.Fit(X, Y);
    Compare('ridge cv', Join([Numbers([RidgeCv.Alpha, RidgeCv.Intercept]),
      RidgeCv.Coef, Numbers([RidgeCv.BestError])]));
    Net.Tolerance := 1e-14;
    Net.MaxIterations := 100000;
    Net.Fit(X, Y);
    Compare('elastic', Join([Numbers([Net.Intercept]), Net.Coef]));
    Lasso.Tolerance := 1e-13;
    Lasso.MaxIterations := 100000;
    Lasso.Fit(X, Y);
    Compare('lasso cv', Join([Numbers([Lasso.Alpha, Lasso.Intercept]),
      Lasso.Coef]));
  finally
    Line.Free;
    Ridge.Free;
    RidgeCv.Free;
    Net.Free;
    Lasso.Free;
  end;
end;

procedure TestTrees;
var
  D: TMlMatrix;
  Kind: string;
  Tree: TDecisionTree;
  Forest: TRandomForest;
  Isolation: TIsolationForest;
  I, K, Count: Integer;
begin
  for K := 0 to 1 do
  begin
    D := X;
    Kind := '';
    if K = 1 then
    begin
      D := Gaps;
      Kind := ' gaps';
    end;
    Tree := TDecisionTree.Create(4);
    Forest := TRandomForest.Create(12);
    Isolation := TIsolationForest.Create(0.05);
    try
      Tree.Fit(D, Y, W);
      Compare('tree' + Kind, Join([Tree.Predict(D), Tree.Importance]));
      Tree.MaxDepth := 5;
      Tree.MaxFeatures := 0.5;
      Tree.RandomSplits := True;
      Tree.Seed := 7;
      Tree.Fit(D, Y);
      Compare('extra tree' + Kind, Tree.Predict(D));
      Forest.MaxFeatures := 0.6;
      Forest.MinSamplesLeaf := 3;
      Forest.Seed := 42;
      Forest.Fit(D, Y);
      Compare('forest' + Kind, Join([Forest.Predict(D), Forest.Importance]));
      Isolation.TreeCount := 20;
      Isolation.Seed := 5;
      Isolation.Fit(D);
      Compare('isolation' + Kind, Join([Isolation.Scores(D),
        Numbers([Isolation.Offset])]));
      Count := 0;
      for I in Isolation.Outliers(D) do
        Count := Count + I;
      TestKit.CheckInt(8, Count, 'outliers' + Kind);
    finally
      Tree.Free;
      Forest.Free;
      Isolation.Free;
    end;
  end;
end;

{ Fits, compares and frees the model }
procedure CompareBoost(const Name: string; Model: TGradientBoosting;
  Rows: Integer; const Weights: TDoubleArray);
var
  Forecast, Splits: TDoubleArray;
begin
  try
    Model.Fit(FirstRows(Big, Rows), Copy(BigY, 0, Rows), Weights);
    Forecast := Model.Predict(Big);
    Splits := Model.Importance;
    Model.ImportanceByGain := True;
    { LightGBM keeps the gains in single precision }
    Compare(Name, Join([Copy(Forecast, 0, 40),
      Numbers([Math.Sum(Forecast)]), Splits]), 1e-9);
    Compare(Name + ' gain', Model.Importance, 1e-5);
  finally
    Model.Free;
  end;
end;

procedure TestBoost;
var
  M: TGradientBoosting;
  Valid: TMlMatrix;
  J: Integer;

  procedure Run(const Name: string; const Weights: TDoubleArray = nil);
  begin
    CompareBoost(Name, M, Length(BigY), Weights);
    M := TGradientBoosting.Create(20);
  end;

begin
  M := TGradientBoosting.Create(20);
  Run('boost');
  M.Seed := 42;
  M.FeatureShare := 0.6;
  M.RowShare := 0.7;
  M.RowEvery := 2;
  Run('boost drawn');
  M.Seed := 1;
  M.FeatureShare := 0.3;
  M.RowShare := 0.4;
  M.RowEvery := 1;
  M.LeafCount := 63;
  Run('boost half');
  M.Objective := boAbsolute;
  Run('boost absolute');
  M.Objective := boHuber;
  M.L1 := 1.5;
  M.L2 := 2.5;
  M.MinGain := 0.1;
  Run('boost huber');
  M.Objective := boQuantile;
  M.QuantileLevel := 0.2;
  M.MaxDepth := 3;
  Run('boost quantile');
  Run('boost weights', BigW);
  M.Objective := boAbsolute;
  Run('boost absolute weights', BigW);
  M.Categorical := TIntArray.Create(2, 5);
  Run('boost categories');
  M.Categorical := TIntArray.Create(2, 3, 5);
  M.MinSamplesLeaf := 5;
  M.LeafCount := 80;
  M.MaxBins := 60;
  Run('boost many categories');
  M.TreeCount := 300;
  M.LearningRate := 0.4;
  Valid := nil;
  SetLength(Valid, Length(Big));
  for J := 0 to High(Big) do
    Valid[J] := Copy(Big[J], 700, 200);
  M.StopEarly(Valid, Copy(BigY, 700, 200), 5);
  CompareBoost('boost early', M, 700, nil);
end;

procedure TestNgboost;
var
  M: TNgboost;
  Mean, Deviation, Lower, Upper, Positive, LogLower, LogUpper: TDoubleArray;
  I: Integer;
  Away: Double;
begin
  M := TNgboost.Create(40, 0.05);
  try
    M.Fit(X, Y);
    M.Distribution(X, Mean, Deviation);
    M.Interval(X, 0.9, Lower, Upper);
    Compare('ngboost', Join([Mean, Deviation, Lower, Upper]), 1e-8);
    { Two features often split the few rows of a node equally well. Which one
      is taken then depends on the last digit. }
    Compare('ngboost importance', M.Importance, 5e-3);
    { The logarithm of the target: the same model }
    Positive := nil;
    SetLength(Positive, Length(Y));
    for I := 0 to High(Y) do
      Positive[I] := Exp(Y[I]);
    M.LogNormal := True;
    M.Fit(X, Positive);
    M.Interval(X, 0.9, LogLower, LogUpper);
    Away := 0.0;
    for I := 0 to High(Y) do
      Away := Math.Max(Away, Math.Max(Abs(Ln(LogLower[I]) - Lower[I]),
        Abs(Ln(LogUpper[I]) - Upper[I])));
    TestKit.Check(Away < 1e-6, 'intervals of a positive target');
    M.LogNormal := False;
    M.Rounds := 10;
    M.Fit(X, Y, W);
    M.Distribution(X, Mean, Deviation);
    Compare('ngboost weights', Join([Mean, Deviation]), 1e-8);
    TestKit.CheckNear(0.5 * Ln(2.0 * Pi) + 0.5, MlNgboost.NormalLoss(
      Numbers([1]), Numbers([0]), Numbers([1])), 'loss', 1e-12);
  finally
    M.Free;
  end;
end;

procedure TestCluster;
var
  M: TKMeans;
  Options: TTsneOptions;
  Squares, Groups, Apart: TMlMatrix;
  Near, All, A, B: TDoubleArray;
  Labels, Medoids: TIntArray;
  Loss, Cost, Lowest: Double;
  I, J, K: Integer;

  procedure Run(const Name: string; Count, Tries: Integer; Seed: UInt32);
  begin
    M.ClusterCount := Count;
    M.Tries := Tries;
    M.Seed := Seed;
    M.Fit(X);
    Compare(Name, Join([Reals(M.Labels), Join(M.Centers),
      Numbers([M.Inertia, M.Iterations])]));
    TestKit.CheckInt(M.Labels[7], M.Predict(X)[7], Name + ': nearest');
  end;

  function CostOf(M1, M2, M3: Integer): Double;
  var
    R: Integer;
  begin
    Result := 0.0;
    for R := 0 to High(Apart) do
      Result := Result + Math.Min(Apart[R][M1], Math.Min(Apart[R][M2],
        Apart[R][M3]));
  end;

begin
  M := TKMeans.Create;
  try
    Run('kmeans', 3, 1, 0);
    Run('kmeans tries', 5, 3, 7);
    Run('kmeans many', 40, 1, 1);
  finally
    M.Free;
  end;
  Compare('cosine', Join(MlCluster.PairDistances(FirstRows(X, 20),
    meCosine)));
  Squares := MlCluster.PairDistances(X);
  for I := 0 to High(Squares) do
    for J := 0 to High(Squares) do
      Squares[I][J] := Sqr(Squares[I][J]);
  Squares := MlCluster.JointProbabilities(Squares, 15);
  { The shares are tiny: compare them with the largest. scikit-learn
    computes them in single precision. }
  All := Golden('neighbours');
  Loss := 0.0;
  Lowest := 0.0;
  for I := 0 to 9 do
    for J := 0 to High(Squares) do
      if I <> J then
      begin
        Lowest := Math.Max(Lowest, All[I * Length(Squares) + J]);
        Loss := Math.Max(Loss, Abs(All[I * Length(Squares) + J] -
          Squares[I][J]));
      end;
  TestKit.Check(Loss < 1e-4 * Lowest, 'neighbours of t-SNE');
  Options := MlCluster.TsneDefaults;
  Options.Perplexity := 15;
  Near := Golden('tsne');
  { A change of the start by a ten-millionth moves the loss of scikit-learn
    between 0.66 and 0.75 }
  TestKit.CheckInt(2, Length(MlCluster.TsneEmbed(X, Options, Loss)),
    't-SNE: a plane');
  TestKit.Check(Loss < 1.15 * Near[0], Format('t-SNE: %.4f is left', [Loss]));

  A := Copy(X[0], 0, 25);
  B := Copy(X[1], 30, 25);
  Groups := nil;
  SetLength(Groups, 5);
  for I := 0 to 4 do
    Groups[I] := Copy(X[0], I * 10, 10);
  Compare('dtw', Join([Numbers([MlCluster.DtwDistance(A, B),
    MlCluster.DtwDistance(A, B, 6)]), Join(MlCluster.DtwDistances(Groups))]));

  { Medoids: no other three rows are better }
  Apart := MlCluster.PairDistances(FirstRows(X, 25));
  Labels := MlCluster.KMedoids(Apart, 3, Medoids);
  Cost := 0.0;
  for I := 0 to 24 do
    Cost := Cost + Apart[I][Medoids[Labels[I]]];
  Lowest := MathX.Inf;
  for I := 0 to 22 do
    for J := I + 1 to 23 do
      for K := J + 1 to 24 do
        Lowest := Math.Min(Lowest, CostOf(I, J, K));
  TestKit.CheckNear(Lowest, Cost, 'medoids', 1e-9);
end;

procedure TestSearch;
var
  Space: TSearchSpace;
  Study: TParzenStudy;
  S: TSettings;
  All: TDoubleArray;
  Value: Double;
  I: Integer;

  function AllOf(const List: TSettingsArray; const Names: array of string):
    TDoubleArray;
  var
    K, N, Next: Integer;
  begin
    Result := nil;
    SetLength(Result, Length(List) * Length(Names));
    Next := 0;
    for K := 0 to High(List) do
      for N := 0 to High(Names) do
      begin
        Result[Next] := List[K].AsReal(Names[N]);
        Inc(Next);
      end;
  end;

begin
  Space := TSearchSpace.Create;
  try
    Space.AddNumbers('b', [1, 2, 3]);
    Space.AddNumbers('a', [0, 1, 2]);
    Compare('grid', AllOf(MlSearch.Grid(Space), ['a', 'b']));
    Compare('drawn lists', AllOf(MlSearch.Draw(Space, 5, 42), ['a', 'b']));
    TestKit.CheckInt(9, Length(MlSearch.Draw(Space, 50)), 'no more exist');
  finally
    Space.Free;
  end;
  Space := TSearchSpace.Create;
  try
    Space.AddInteger('num', 10, 99);
    Space.AddNumbers('obj', [0, 1, 2]);
    Space.AddReal('col', 0.5, 1);
    Space.AddNumbers('z', [0, 1, 2, 3, 4, 5, 6]);
    Compare('drawn', AllOf(MlSearch.Draw(Space, 12, 42), ['col', 'num',
      'obj', 'z']));
  finally
    Space.Free;
  end;
  Study := nil;
  Space := TSearchSpace.Create;
  try
    Space.AddInteger('leaves', 10, 100);
    Space.AddReal('rate', 1e-3, 0.5, True);
    Space.AddChoice('kind', ['a', 'b', 'c']);
    Space.AddReal('share', 0.5, 1);
    Space.AddInteger('size', 1, 400, 1, True);
    Space.AddSteps('step', 0, 1, 0.125);
    Study := TParzenStudy.Create(Space, 7);
    All := nil;
    for I := 1 to 70 do
    begin
      S := Study.Ask;
      Value := Sqr(S.AsInteger('leaves') - 40) / 900.0 +
        Sqr(Ln(S.AsReal('rate')) + 3.0);
      if S.AsText('kind') = 'a' then
        Value := Value + 0.5
      else if S.AsText('kind') = 'c' then
        Value := Value + 1.0;
      Value := Value + S.AsReal('share') * S.AsReal('step') +
        Ln(S.AsReal('size')) * 0.1;
      Study.Tell(S, Value);
      All := Join([All, S.Values]);
    end;
    Compare('parzen', All, 1e-6);
    TestKit.CheckNear(Math.MinValue(Study.Results), Study.BestValue,
      'the best result', 0.0);
    TestKit.CheckStr('leaves', Study.Best.Names[0], 'the best settings');
  finally
    Study.Free;
    Space.Free;
  end;
  Space := TSearchSpace.Create;
  try
    Space.AddChoice('loss', ['mae', 'mse']);
    Space.AddNumbers('rate', [0.1]);
    TestKit.CheckStr('loss=mse, rate=0.1', MlSearch.Grid(Space)[1].Describe,
      'settings as text');
  finally
    Space.Free;
  end;
end;

procedure TestInspect;
var
  Forest: TRandomForest;
  Boost: TGradientBoosting;
  Rises, Spread, Values, Forecast, Row: TDoubleArray;
  Curves, Shares: TMlMatrix;
  Explained: TRowExplanation;
  Expected, Sum: Double;
  J: Integer;
begin
  Forest := TRandomForest.Create(8);
  Boost := TGradientBoosting.Create(20);
  try
    Forest.MinSamplesLeaf := 5;
    Forest.MaxFeatures := 0.6;
    Forest.Seed := 1;
    Forest.Fit(X, Y);
    Rises := MlInspect.PermutationImportance(Forest, X, Y, Spread, emMae, 4,
      3);
    Compare('permutation', Join([Rises, Spread]));
    Rises := MlInspect.DropColumnImportance(Forest, X, Y, X, Y);
    TestKit.Check((Rises[0] > Rises[1]) and (Rises[0] > Rises[2]),
      'the first column matters most');
    Values := MlInspect.GridOf(X[0], 15);
    Curves := MlInspect.ConditionalExpectation(Forest, X, 0, Values);
    Row := nil;
    SetLength(Row, 45);
    for J := 0 to 44 do
      Row[J] := Curves[J mod 15][J div 15];
    Compare('dependence', Join([Values, MlInspect.PartialDependence(Forest,
      X, 0, Values), Row]));
    Compare('dependence all', MlInspect.PartialDependence(Forest, X, 3,
      MlInspect.GridOf(X[3], 15)));
    Shares := MlInspect.ShapValues(Forest, FirstRows(X, 25), Expected);
    Compare('shap', Join([Numbers([Expected]), Join(Shares)]));
    Forecast := Forest.Predict(X);
    Sum := Expected;
    for J := 0 to 3 do
      Sum := Sum + Shares[J][9];
    TestKit.CheckNear(Forecast[9], Sum, 'the shares add up', 1e-9);
    TestKit.CheckInt(4, Length(MlInspect.MeanSize(Shares)), 'mean sizes');
    Row := nil;
    SetLength(Row, 4);
    for J := 0 to 3 do
      Row[J] := X[J][0];
    Explained := MlInspect.ExplainRow(Forest, X, Row, 300, 4);
    Compare('lime', Join([Explained.Effects, Numbers([Explained.Intercept,
      Explained.Forecast, Explained.Fit])]));

    Boost.Fit(Big, BigY);
    Shares := MlInspect.ShapValues(Boost, FirstRows(Big, 25), Expected);
    Compare('shap boost', Join([Numbers([Expected]), Join(Shares)]), 1e-7);
    Boost.Categorical := TIntArray.Create(2, 5);
    Boost.Fit(Big, BigY);
    Shares := MlInspect.ShapValues(Boost, FirstRows(Big, 25), Expected);
    Compare('shap categories', Join([Numbers([Expected]), Join(Shares)]),
      1e-7);
  finally
    Forest.Free;
    Boost.Free;
  end;
end;

{ ---- What has no counterpart ---- }

procedure TestPipeline;
var
  Filled, Copied: TRegressor;
  A, B: TDoubleArray;
begin
  Filled := TPipeline.Create(TRidge.Create(0.5), skStandard, [fkMean]);
  Copied := nil;
  try
    Filled.Fit(Gaps, Y);
    A := Filled.Predict(Gaps);
    TestKit.Check(MachineLearning.MeasureError(Y, A, emR2) > 0.5,
      'a pipeline learns from a table with gaps');
    Copied := Filled.Clone;
    Copied.Fit(Gaps, Y);
    B := Copied.Predict(Gaps);
    TestKit.CheckNear(A[3], B[3], 'a copy learns the same', 0.0);
  finally
    Copied.Free;
    Filled.Free;
  end;
  Filled := TPipeline.Create(TLinearRegression.Create, skNone,
    [fkForward, fkBackward]);
  try
    Filled.Fit(TMlMatrix.Create(Numbers([1, MathX.NaN, 3, 4]),
      Numbers([2, 1, MathX.NaN, 0])), Numbers([1, 1, 3, 4]));
    A := Filled.Predict(TMlMatrix.Create(Numbers([5, MathX.NaN]),
      Numbers([MathX.NaN, 1])));
    TestKit.CheckNear(A[0], A[1], 'values before and after', 1e-9);
  finally
    Filled.Free;
  end;
end;

procedure TestTables;
var
  T: TTable;
  Encoder: TCategoryEncoder;
  Model: TRidge;
  Names: TStringArray;
begin
  T := TablesText.TableFromCsv('day,city,size,open,used'#10 +
    'Mon,York,1,1,3'#10'Tue,Bath,2,0,5'#10'Wed,York,,1,4'#10);
  Encoder := TCategoryEncoder.Create(ekOneHot);
  Model := TRidge.Create;
  try
    TablesLearn.TableEncode(T, 'city', Encoder, True);
    Names := TablesLearn.FeatureNames(T, ['used']);
    TestKit.CheckStrArray(['size', 'open', 'city_York', 'city_Bath'], Names,
      'features of a table');
    TestKit.CheckNear(1.0, TablesLearn.TableMatrix(T, Names)[2][2],
      'encoded column', 0.0);
    TestKit.Check(Math.IsNan(TablesLearn.TableMatrix(T, Names)[0][2]),
      'a missing value stays missing');
    Names := Copy(Names, 1, 3);
    Model.Fit(TablesLearn.TableMatrix(T, Names), TablesLearn.TableTarget(T,
      'used'));
    TestKit.CheckInt(3, Length(TablesLearn.TablePredict(Model, T, Names)),
      'forecasts for a table');
    TestKit.CheckStr('b', Tables.TableGetString(TablesLearn.ImportanceTable(
      Texts(['a', 'b']), Numbers([0.25, 0.75])), 0, 'feature'),
      'the most important first');
    try
      TablesLearn.TableTarget(T, 'day');
      TestKit.Check(False, 'text as a target');
    except
      on E: EMlError do
        TestKit.Check(True, 'text as a target');
    end;
  finally
    Model.Free;
    Encoder.Free;
  end;
end;

procedure TestErrors;
var
  Model: TRegressor;
  Search: TSearchSpace;
  Medoids: TIntArray;
  Loss: Double;
  Step: Integer;
  Raised: Boolean;
  Options: TTsneOptions;
begin
  Options := MlCluster.TsneDefaults;
  for Step := 0 to 16 do
  begin
    Raised := False;
    Model := TGradientBoosting.Create;
    Search := TSearchSpace.Create;
    try
      try
        case Step of
          0: Model.Predict(X);
          1: Model.Fit(X, Copy(Y, 1, 10));
          2: Model.Fit(nil, nil);
          3: MachineLearning.CheckNoMissing(Gaps);
          4: MachineLearning.KFold(3, 4);
          5: MachineLearning.TimeSeriesSplit(4, 5);
          6: MachineLearning.PinballLoss(Y, Y, 1.5);
          7: MlCluster.TsneEmbed(FirstRows(X, 20), Options, Loss);
          8: MlCluster.DtwDistance(nil, Y);
          9: MlCluster.DtwDistance(Y, Copy(Y, 0, 10), 5);
          10: MlCluster.KMedoids(X, 2, Medoids);
          11: Search.AddInteger('a', 5, 1);
          12: Search.AddReal('a', 0, 1, True);
          13: MlSearch.Grid(Search);
          14:
          begin
            Search.AddReal('a', 0, 1);
            MlSearch.Grid(Search);
          end;
          15: MlSearch.Draw(Search, 1)[0].AsReal('b');
          16: MlInspect.PartialDependence(Model, X, 4, Y);
        end;
      except
        on E: EMlError do
          Raised := True;
      end;
      TestKit.Check(Raised, Format('error %d', [Step]));
    finally
      Search.Free;
      Model.Free;
    end;
  end;
end;

begin
  LoadData;
  TestRandom;
  TestPreparation;
  TestLinear;
  TestTrees;
  TestBoost;
  TestNgboost;
  TestCluster;
  TestSearch;
  TestInspect;
  TestPipeline;
  TestTables;
  TestErrors;
  if TestKit.TestFinish > 0 then
    Halt(1);
end.
