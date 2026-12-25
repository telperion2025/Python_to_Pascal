program learning_demo;

{ Forecasting with models that learn from features (MachineLearning and its
  companions), as in chapters 5, 8 and 10 of "Modern Time Series Forecasting
  with Python": two years of daily energy use become a table with the use of
  earlier days, the temperature and the weekday. A ridge regression, a random
  forest and gradient boosting are compared on the last eight weeks with the
  use of the same weekday a week before. A search then looks for better
  settings, and SHAP says which features a forecast rests on. Every step
  names its Python counterpart. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, PyTypes, NumpyRandom, Tables, TablesText, MachineLearning,
  MlLinear, MlTree, MlBoost, MlNgboost, MlSearch, MlInspect, TablesLearn;

const
  cDays = 730;
  cHeldBack = 56;
  cWeekdays: array[0..6] of string = ('Mon', 'Tue', 'Wed', 'Thu', 'Fri',
    'Sat', 'Sun');

{ The use follows the cold, the weekend, and a little the day before }
function EnergyTable: TTable;
var
  R: TNumpyRandom;
  Cold, Heat: Double;
  Used, Lag1, Lag7, Temperature: TTableColumnData;
  Weekday: TTableStringData;
  I: Integer;
begin
  NumpyRandom.Seed(R, 7);
  Used := nil;
  Lag1 := nil;
  Lag7 := nil;
  Temperature := nil;
  Weekday := nil;
  SetLength(Used, cDays);
  SetLength(Lag1, cDays);
  SetLength(Lag7, cDays);
  SetLength(Temperature, cDays);
  SetLength(Weekday, cDays);
  Cold := 0.0;
  for I := 0 to cDays - 1 do
  begin
    Cold := 0.7 * Cold + NumpyRandom.Normal(R, 0, 2);
    { Quarters are exact in binary. With other fractions the last digit may
      differ between processors, which is enough for a tree to choose the
      other one of two equally good splits. }
    Temperature[I] := Round(4.0 * (10.0 - 9.0 * Cos(2.0 * Pi * I / 365.25) -
      Cold)) / 4.0;
    Weekday[I] := cWeekdays[I mod 7];
    Heat := 20.0 + 1.5 * Math.Max(0.0, 15.0 - Temperature[I]);
    if I mod 7 >= 5 then
      Heat := Heat * 1.2;
    Used[I] := Round(4.0 * (Heat + NumpyRandom.Normal(R, 0, 1.5))) / 4.0;
    { df['used'].shift(1), shift(7) }
    Lag1[I] := Tables.TableNaN;
    Lag7[I] := Tables.TableNaN;
    if I >= 1 then
      Lag1[I] := Used[I - 1];
    if I >= 7 then
      Lag7[I] := Used[I - 7];
  end;
  Result := Tables.TableCreate;
  Tables.TableAddColumn(Result, 'used', Used);
  Tables.TableAddColumn(Result, 'lag 1', Lag1);
  Tables.TableAddColumn(Result, 'lag 7', Lag7);
  Tables.TableAddColumn(Result, 'temperature', Temperature);
  Tables.TableAddStringColumn(Result, 'weekday', Weekday);
end;

var
  All, Train, Test, Shares: TTable;
  Encoder: TCategoryEncoder;
  Features: TStringArray;
  X, XTest: TMlMatrix;
  Y, YTest, Lower, Upper: TDoubleArray;
  Best: TSettings;

{ model.fit(X, y); mean_absolute_error(y_test, model.predict(X_test)).
  Frees the model. }
procedure Compare(const Name: string; Model: TRegressor);
begin
  try
    Model.Fit(X, Y);
    WriteLn(Format('  %-20s%6.2f', [Name, MachineLearning.MeasureError(YTest,
      Model.Predict(XTest), emMae)]));
  finally
    Model.Free;
  end;
end;

{ A study of Optuna: the error is that of a validation with folds that
  follow the training days }
function Search: TSettings;
var
  Space: TSearchSpace;
  Study: TParzenStudy;
  Model: TGradientBoosting;
  Settings: TSettings;
  Errors: TDoubleArray;
  I: Integer;
begin
  Study := nil;
  Space := TSearchSpace.Create;
  try
    Space.AddInteger('leaves', 4, 40);
    Space.AddReal('rate', 0.02, 0.3, True);
    Study := TParzenStudy.Create(Space, 42);
    for I := 1 to 15 do
    begin
      Settings := Study.Ask;
      Model := TGradientBoosting.Create(60, Settings.AsReal('rate'));
      try
        Model.LeafCount := Settings.AsInteger('leaves');
        Errors := MachineLearning.CrossValidate(Model, X, Y,
          MachineLearning.TimeSeriesSplit(Length(Y), 3));
      finally
        Model.Free;
      end;
      Study.Tell(Settings, Math.Mean(Errors));
    end;
    Result := Study.Best;
  finally
    Study.Free;
    Space.Free;
  end;
end;

procedure Explain;
var
  Model: TGradientBoosting;
  Expected: Double;
begin
  Model := TGradientBoosting.Create(60, Best.AsReal('rate'));
  try
    Model.LeafCount := Best.AsInteger('leaves');
    Model.Fit(X, Y);
    WriteLn(Format('  %-20s%6.2f', ['boosting, tuned',
      MachineLearning.MeasureError(YTest, Model.Predict(XTest), emMae)]));
    { shap.TreeExplainer(model).shap_values(X_test) }
    Shares := TablesLearn.ImportanceTable(Features, MlInspect.MeanSize(
      MlInspect.ShapValues(Model, XTest, Expected)));
  finally
    Model.Free;
  end;
end;

procedure Intervals;
var
  Model: TNgboost;
  I, Inside: Integer;
begin
  { NGBRegressor(n_estimators=100, learning_rate=0.02) }
  Model := TNgboost.Create(100, 0.02);
  try
    Model.Fit(X, Y);
    Model.Interval(XTest, 0.9, Lower, Upper);
  finally
    Model.Free;
  end;
  Inside := 0;
  for I := 0 to High(YTest) do
    Inside := Inside + Ord((YTest[I] >= Lower[I]) and
      (YTest[I] <= Upper[I]));
  WriteLn('Of ', Length(YTest), ' days, ', Inside, ' lie in the range that ',
    'NGBoost gives nine tenths.');
end;

var
  I: Integer;
begin
  All := EnergyTable;
  { TargetEncoder: a weekday becomes the mean use on that day }
  Encoder := TCategoryEncoder.Create(ekTarget);
  try
    Train := Tables.TableHead(All, cDays - cHeldBack);
    Test := Tables.TableTail(All, cHeldBack);
    TablesLearn.TableEncode(Train, 'weekday', Encoder, True, 'used');
    TablesLearn.TableEncode(Test, 'weekday', Encoder, False);
  finally
    Encoder.Free;
  end;
  Features := TablesLearn.FeatureNames(Train, ['used']);
  X := TablesLearn.TableMatrix(Train, Features);
  Y := TablesLearn.TableTarget(Train, 'used');
  XTest := TablesLearn.TableMatrix(Test, Features);
  YTest := TablesLearn.TableTarget(Test, 'used');

  WriteLn('Mean absolute error over the last ', cHeldBack, ' days:');
  WriteLn(Format('  %-20s%6.2f', ['a week before',
    MachineLearning.MeasureError(YTest, TablesLearn.TableTarget(Test,
    'lag 7'), emMae)]));
  { make_pipeline(SimpleImputer(), StandardScaler(), Ridge()) }
  Compare('ridge regression', TPipeline.Create(TRidge.Create, skStandard,
    [fkMean]));
  Compare('random forest', TRandomForest.Create(60));
  Compare('gradient boosting', TGradientBoosting.Create(60));
  Best := Search;
  Explain;
  WriteLn;
  WriteLn('Settings found: ', Best.AsInteger('leaves'), ' leaves, rate ',
    Best.AsReal('rate'): 0: 3);
  WriteLn;
  WriteLn('What the forecasts rest on:');
  for I := 0 to Tables.TableRowCount(Shares) - 1 do
    WriteLn(Format('  %-20s%6.2f', [Tables.TableGetString(Shares, I,
      'feature'), Tables.TableGet(Shares, I, 'importance')]));
  WriteLn;
  Intervals;
end.
