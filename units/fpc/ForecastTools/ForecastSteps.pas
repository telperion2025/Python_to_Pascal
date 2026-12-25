unit ForecastSteps;

{ Forecasting several steps ahead with a model that knows one number only,
  after chapter 18 of "Modern Time Series Forecasting with Python" (2nd
  edition). Written from the descriptions there.

      Steps := TStepForecaster.Create(TLinearRegression.Create, ssDirect, 28, 14);
      Steps.Fit(Y);
      Ahead := Steps.Predict;
      Steps.Free;

  The features are the last Window values (the first column is the last
  value). Any TRegressor of MachineLearning can be the model.

  Differences from the book, whose code is only sketched there:
    - ssRectify gives the direct model of each step the recursive forecast
      for that step, not those for all steps.
    - The joint strategies need a model with several outputs, which a
      TRegressor is not; they belong to neural networks.

  Goldens: src/forecasttools_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, MachineLearning;

type
  EStepsError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;

  TStepStrategy = (
    ssRecursive,   { one model for the next value; its forecast becomes a
                     value for the one after }
    ssDirect,      { one model for each step }
    ssDirRec,      { one for each step, which also sees the forecasts of the
                     steps before }
    ssBlocks,      { Block direct models, used again for each block (IBD) }
    ssRectify);    { a recursive model, then direct ones that correct it }

  TStepForecaster = class
  private
    FModel: TRegressor;
    FStrategy: TStepStrategy;
    FWindow, FHorizon, FBlock: Integer;
    FModels: array of TRegressor;
    FRecursive: TRegressor;
    FLast: TDoubleArray;
    procedure Clear;
    function Lags(const Y: TDoubleArray; Rows: Integer): TMlMatrix;
    function Learn(const X: TMlMatrix; const Y: TDoubleArray; Step: Integer):
      TRegressor;
    function Recursion(Model: TRegressor; const X: TMlMatrix;
      Steps: Integer): TMlMatrix;
  public
    { The forecaster frees the model, which itself is never fitted. Block is
      for ssBlocks; the horizon must be a multiple of it. }
    constructor Create(AModel: TRegressor; AStrategy: TStepStrategy;
      AWindow, AHorizon: Integer; ABlock: Integer = 1);
    destructor Destroy; override;
    procedure Fit(const Y: TDoubleArray);
    { The values after those that Fit has seen }
    function Predict: TDoubleArray; overload;
    { The values after History, with the models as they are }
    function Predict(const History: TDoubleArray): TDoubleArray; overload;
    { How many models have been fitted }
    function ModelCount: Integer;
  end;

implementation

uses
  StatsModels;

constructor TStepForecaster.Create(AModel: TRegressor;
  AStrategy: TStepStrategy; AWindow, AHorizon, ABlock: Integer);
begin
  inherited Create;
  FModel := AModel;
  { owned from here on, so Destroy frees it when the constructor raises }
  if AModel = nil then
    raise EStepsError.Create('TStepForecaster: no model');
  if (AWindow < 1) or (AHorizon < 1) or (ABlock < 1) then
    raise EStepsError.Create('TStepForecaster: window, horizon and block ' +
      'are 1 or more');
  if (AStrategy = ssBlocks) and (AHorizon mod ABlock <> 0) then
    raise EStepsError.Create('TStepForecaster: the horizon is not a ' +
      'multiple of the block');
  FStrategy := AStrategy;
  FWindow := AWindow;
  FHorizon := AHorizon;
  FBlock := ABlock;
end;

destructor TStepForecaster.Destroy;
{ the trained models, then the one that they were cloned from }
begin
  Clear;
  FModel.Free;
  inherited Destroy;
end;

procedure TStepForecaster.Clear;
var
  I: Integer;
begin
  for I := 0 to High(FModels) do
    FModels[I].Free;
  FModels := nil;
  FreeAndNil(FRecursive);
end;

{ Row t: Y[t + Window - 1], Y[t + Window - 2], ... }
function TStepForecaster.Lags(const Y: TDoubleArray; Rows: Integer):
  TMlMatrix;
var
  I, K: Integer;
begin
  Result := nil;
  SetLength(Result, FWindow, Rows);
  { a column for each lag, the newest value first }
  for K := 0 to FWindow - 1 do
    for I := 0 to Rows - 1 do
      Result[K][I] := Y[I + FWindow - 1 - K];
end;

{ A model for the value Step steps after the window. X has a row for every
  window; the last ones have no such value yet. }
function TStepForecaster.Learn(const X: TMlMatrix; const Y: TDoubleArray;
  Step: Integer): TRegressor;
var
  Part: TMlMatrix;
  Rows, K: Integer;
begin
  { so many windows have a value Step steps later }
  Rows := Length(Y) - FWindow - Step + 1;
  Part := nil;
  { the last rows have no answer yet, so they are cut off }
  SetLength(Part, Length(X));
  for K := 0 to High(X) do
    Part[K] := Copy(X[K], 0, Rows);
  { a model of its own, so that the others stay as they are }
  Result := FModel.Clone;
  try
    Result.Fit(Part, Copy(Y, FWindow + Step - 1, Rows));
  { the clone is not lost when the training fails }
  except
    Result.Free;
    raise;
  end;
end;

{ Columns: the forecasts for the next steps after each row }
function TStepForecaster.Recursion(Model: TRegressor; const X: TMlMatrix;
  Steps: Integer): TMlMatrix;
var
  Moved: TMlMatrix;
  Step: Integer;
begin
  Result := nil;
  SetLength(Result, Steps);
  { the window starts with known values and fills up with forecasts }
  Moved := X;
  for Step := 0 to Steps - 1 do
  begin
    Result[Step] := Model.Predict(Moved);
    { the forecast becomes the newest lag, and the oldest one drops out }
    Moved := Concat(TMlMatrix.Create(Result[Step]), Copy(Moved, 0,
      FWindow - 1));
  end;
end;

procedure TStepForecaster.Fit(const Y: TDoubleArray);  { entry point }
var
  X, Path: TMlMatrix;
  Step, Count: Integer;
begin
  StatsModels.StatsCheckFinite(Y, 1, 'TStepForecaster');
  if Length(Y) <= FWindow + FHorizon then
    raise EStepsError.CreateFmt('TStepForecaster: %d values are too few for ' +
      'a window of %d and %d steps', [Length(Y), FWindow, FHorizon]);
  { forget the models of an earlier Fit }
  Clear;
  { a row for each window that has at least one value after it }
  X := Lags(Y, Length(Y) - FWindow);
  { how many models the strategy needs }
  case FStrategy of
    ssRecursive:
      Count := 1;
    ssBlocks:
      Count := FBlock;
  else
    Count := FHorizon;
  end;
  { a recursive forecast first, which the other models then correct }
  if FStrategy = ssRectify then
  begin
    FRecursive := Learn(X, Y, 1);
    Path := Recursion(FRecursive, X, FHorizon);
  end;
  SetLength(FModels, Count);
  { one model for each step }
  for Step := 1 to Count do
    if FStrategy = ssRectify then
      { the forecast of the recursion is one more column }
      FModels[Step - 1] := Learn(Concat(X, TMlMatrix.Create(Path[Step - 1])),
        Y, Step)
    else
    begin
      FModels[Step - 1] := Learn(X, Y, Step);
      { the forecasts of this step are a column for the models of the later
        ones }
      if (FStrategy = ssDirRec) and (Step < Count) then
        X := Concat(X, TMlMatrix.Create(FModels[Step - 1].Predict(X)));
    end;
  { kept for Predict without a history }
  FLast := Copy(Y, Length(Y) - FWindow, FWindow);
end;

function TStepForecaster.Predict: TDoubleArray;
begin
  if FModels = nil then
    raise EStepsError.Create('TStepForecaster: Fit comes first');
  Result := Predict(FLast);
end;

function TStepForecaster.Predict(const History: TDoubleArray): TDoubleArray;
  { entry point }
var
  Seen: TDoubleArray;
  X, Path: TMlMatrix;
  Step: Integer;
begin
  if FModels = nil then
    raise EStepsError.Create('TStepForecaster: Fit comes first');
  StatsModels.StatsCheckFinite(History, FWindow, 'TStepForecaster');
  { only the last window counts }
  Seen := Copy(History, Length(History) - FWindow, FWindow);
  X := Lags(Seen, 1);
  Result := nil;
  SetLength(Result, FHorizon);
  { the path of one model that feeds on its own forecasts }
  if FStrategy in [ssRecursive, ssRectify] then
  begin
    if FStrategy = ssRectify then
      Path := Recursion(FRecursive, X, FHorizon)
    else
      Path := Recursion(FModels[0], X, FHorizon);
    for Step := 0 to FHorizon - 1 do
      Result[Step] := Path[Step][0];
    { the recursion is the whole answer }
    if FStrategy = ssRecursive then
      Exit;
  end;
  for Step := 0 to FHorizon - 1 do
    case FStrategy of
      ssRectify:
        Result[Step] := FModels[Step].Predict(Concat(X, TMlMatrix.Create(
          Path[Step])))[0];
      { each forecast is a column for the next model, as in Fit }
      ssDirRec:
        begin
          Result[Step] := FModels[Step].Predict(X)[0];
          X := Concat(X, TMlMatrix.Create(TDoubleArray.Create(
            Result[Step])));
        end;
    else
      { a model for each step, or the models of a block again and again }
      Result[Step] := FModels[Step mod Length(FModels)].Predict(X)[0];
      { at the end of a block the window moves over the values just forecast }
      if (FStrategy = ssBlocks) and ((Step + 1) mod FBlock = 0) then
      begin
        Seen := Concat(Seen, Copy(Result, Step + 1 - FBlock, FBlock));
        Seen := Copy(Seen, Length(Seen) - FWindow, FWindow);
        X := Lags(Seen, 1);
      end;
    end;
end;

function TStepForecaster.ModelCount: Integer;
begin
  Result := Length(FModels) + Ord(FRecursive <> nil);
end;

end.
