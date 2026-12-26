unit NeuralMixers;

{ Forecasting networks without attention or recurrence: linear layers and
  mixers. Chapter 16 of "Modern Time Series Forecasting with Python" (2nd
  edition).

    TLinearForecaster   LTSF-Linear in its three forms: plain, D-Linear
                        (trend and rest apart) and N-Linear (from the last
                        value)
    TTideForecaster     TiDE: residual blocks that take in all features
    TMixerForecaster    TSMixer, and with features TSMixerx: mixes the
                        steps and the series in turn

  TMixerForecaster needs a TSeriesData that takes its series together; the
  others see one series at a time.

  Written after the models DLinear, NLinear, TiDE, TSMixer and TSMixerx of
  neuralforecast (Nixtla, Apache License 2.0), so that they compute the same
  with the same weights. Goldens: src/neuralforecast_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, NeuralNets, NeuralLayers, NeuralTraining, NeuralSeries;

type
  TLinearKind = (lkPlain, lkTrend, lkLast);

  TLinearForecaster = class(TForecaster)
  private
    FKind: TLinearKind;
    FAverage: Integer;
    FTrend, FRest: TLinear;
  public
    { Average is the width of the moving average of lkTrend, an odd number }
    constructor Create(Data: TSeriesData; ALoss: TLoss; Kind: TLinearKind =
      lkTrend; Average: Integer = 25);
    function Forward(G: TGraph; const Batch: TSeriesBatch): TTensor;
      override;
  end;

  { Two layers next to a straight way around them }
  TResidualBlock = class(TLayer)
  private
    FNorm: TLayerNorm;
    FFirst, FSecond, FAround: TLinear;
    FDropout: Double;
  public
    constructor Create(Inputs, Hidden, Outputs: Integer; Dropout: Double;
      WithNorm: Boolean);
    function Forward(G: TGraph; X: TTensor): TTensor; override;
  end;

  TTideOptions = record
    Hidden: Integer;             { 512 }
    StepWidth: Integer;          { numbers for each step to decode: 32 }
    StepHidden: Integer;         { of the last block: 128 }
    FeatureWidth: Integer;       { features of a step shrink to: 4 }
    Encoders, Decoders: Integer; { 1, 1 }
    Dropout: Double;             { 0.3 }
    LayerNorm: Boolean;          { True }
  end;

  TTideForecaster = class(TForecaster)
  private
    FPast, FKnown, FStep: TResidualBlock;
    FDense, FDecoder: TSequential;
    FAround: TLinear;
    FOptions: TTideOptions;
  public
    constructor Create(Data: TSeriesData; ALoss: TLoss; const Options:
      TTideOptions);
    function Forward(G: TGraph; const Batch: TSeriesBatch): TTensor;
      override;
  end;

  { Reversible instance normalization (RevIN) of X [batch, steps, columns]:
    takes the mean and spread of each column out and puts them back;
    FromLast takes out the last value instead of the mean }
  TReversibleNorm = class(TModule)
  private
    FWeight, FBias, FMean, FSpread: TTensor;
    FEpsilon: Double;
    FFromLast: Boolean;
    function Safe(G: TGraph): TTensor;
  public
    { With a factor and a shift for each column that are learnt, in tensors
      of the given shape; [] for none }
    constructor Create(const Affine: array of Integer; FromLast: Boolean =
      False; Epsilon: Double = 1e-5);
    function Normalize(G: TGraph; X: TTensor): TTensor;
    { X [batch, any, columns], in the same graph as Normalize }
    function Denormalize(G: TGraph; X: TTensor): TTensor;
  end;

  TMixerOptions = record
    Blocks, Width: Integer;      { 2, 64 }
    Dropout: Double;             { 0.9 in TSMixer, 0 in TSMixerx }
    Reversible: Boolean;         { True }
  end;

  TMixerForecaster = class(TForecaster)
  private
    FNorm: TReversibleNorm;
    FBlocks: array of TModule;
    FHistory, FAhead, FStatic, FFirst: TModule;
    FProject, FOut: TLinear;
    FWithFeatures: Boolean;
    function RunPlain(G: TGraph; X: TTensor): TTensor;
    function RunWithFeatures(G: TGraph; X: TTensor; const Batch:
      TSeriesBatch): TTensor;
  public
    { WithFeatures builds TSMixerx, also if the data has no features }
    constructor Create(Data: TSeriesData; ALoss: TLoss; const Options:
      TMixerOptions; WithFeatures: Boolean);
    function Forward(G: TGraph; const Batch: TSeriesBatch): TTensor;
      override;
  end;

function NewTideOptions: TTideOptions;
function NewMixerOptions: TMixerOptions;

{ X [batch, steps, columns] without its moving average over Width steps,
  which is Trend; the ends are repeated }
function Decompose(G: TGraph; X: TTensor; Width: Integer; out Trend:
  TTensor): TTensor;

implementation

uses
  Math;

function Decompose(G: TGraph; X: TTensor; Width: Integer; out Trend:
  TTensor): TTensor;  { entry point }
var
  Places: TIntArray;
  I, Steps: Integer;
begin
  { an odd number has a middle }
  if (Width < 1) or not Odd(Width) then
    raise ENeuralError.Create('Decompose: the moving average takes an odd ' +
      'number of steps');
  Steps := X.Shape[1];
  Places := NeuralNets.CountUp(Steps + Width - 1, -(Width div 2));
  for I := 0 to High(Places) do
    { beyond both ends the first and the last value are repeated }
    Places[I] := Math.EnsureRange(Places[I], 0, Steps - 1);
  { the average runs along the last axis }
  Trend := G.Transpose(G.AvgPool1d(G.Transpose(G.Select(X, 1, Places)),
    Width, 1));
  { the season is what the trend leaves over }
  Result := G.Sub(X, Trend);
end;

procedure CheckSingle(const Form: TSeriesShape; const Name: string);
begin
  if Form.Channels > 1 then
    raise ENeuralError.Create(Name + ': takes one series at a time');
end;

{ ---- Linear forecasts ---- }

constructor TLinearForecaster.Create(Data: TSeriesData; ALoss: TLoss;
  Kind: TLinearKind; Average: Integer);  { entry point }
var
  Outputs: Integer;
begin
  inherited Create(Data, ALoss);
  CheckSingle(SeriesShape, 'TLinearForecaster');
  if not Odd(Average) or (Average < 1) then
    raise ENeuralError.Create('TLinearForecaster: the moving average takes ' +
      'an odd number of steps');
  FKind := Kind;
  FAverage := Average;
  Outputs := SeriesShape.Horizon * Loss.Width;
  { one layer for the trend and one for the rest }
  if Kind = lkTrend then
  begin
    FTrend := TLinear.Create(SeriesShape.Window, Outputs);
    Own('linear_trend', FTrend);
    FRest := TLinear.Create(SeriesShape.Window, Outputs);
    Own('linear_season', FRest);
  end
  else
  begin
    FRest := TLinear.Create(SeriesShape.Window, Outputs);
    Own('linear', FRest);
  end;
end;

function TLinearForecaster.Forward(G: TGraph; const Batch: TSeriesBatch):
  TTensor;
var
  X, Trend, Last: TTensor;
begin
  X := Batch.History;
  case FKind of
    lkPlain:
      Result := FRest.Forward(G, X);
    lkTrend:
      begin
        X := G.Squeeze(NeuralMixers.Decompose(G, G.Unsqueeze(X, 2), FAverage,
          Trend), 2);
        Result := G.Add(FTrend.Forward(G, G.Squeeze(Trend, 2)),
          FRest.Forward(G, X));
      end;
    else
      begin
        { the last value is taken off and added again, so a new level does no
          harm }
        Last := G.Slice(X, 1, SeriesShape.Window - 1, 1);
        Result := G.Add(FRest.Forward(G, G.Sub(X, Last)), Last);
      end;
  end;
  Result := Shaped(G, Result);
end;

{ ---- TiDE ---- }

constructor TResidualBlock.Create(Inputs, Hidden, Outputs: Integer;
  Dropout: Double; WithNorm: Boolean);
begin
  inherited Create;
  FDropout := Dropout;
  if WithNorm then
  begin
    FNorm := TLayerNorm.Create([Outputs]);
    Own('norm', FNorm);
  end;
  FFirst := TLinear.Create(Inputs, Hidden);
  Own('lin1', FFirst);
  FSecond := TLinear.Create(Hidden, Outputs);
  Own('lin2', FSecond);
  { a direct way around both layers }
  FAround := TLinear.Create(Inputs, Outputs);
  Own('skip', FAround);
end;

function TResidualBlock.Forward(G: TGraph; X: TTensor): TTensor;
begin
  Result := FSecond.Forward(G, G.Relu(FFirst.Forward(G, X)));
  Result := G.Add(G.Dropout(Result, FDropout), FAround.Forward(G, X));
  if FNorm <> nil then
    Result := FNorm.Forward(G, Result);
end;

function NewTideOptions: TTideOptions;
begin
  Result.Hidden := 512;
  Result.StepWidth := 32;
  Result.StepHidden := 128;
  Result.FeatureWidth := 4;
  Result.Encoders := 1;
  Result.Decoders := 1;
  Result.Dropout := 0.3;
  Result.LayerNorm := True;
end;

constructor TTideForecaster.Create(Data: TSeriesData; ALoss: TLoss;
  const Options: TTideOptions);  { entry point }
var
  Form: TSeriesShape;
  Inputs, Outputs, I: Integer;

  function Block(Ins, Hidden, Outs: Integer): TResidualBlock;
  begin
    Result := TResidualBlock.Create(Ins, Hidden, Outs, Options.Dropout,
      Options.LayerNorm);
  end;

begin
  inherited Create(Data, ALoss);
  Form := SeriesShape;
  CheckSingle(Form, 'TTideForecaster');
  if (Options.Encoders < 1) or (Options.Decoders < 1) then
    raise ENeuralError.Create('TTideForecaster: one encoder and one decoder ' +
      'or more');
  FOptions := Options;
  MakeEmbeddings;
  { the values and static features in one row }
  Inputs := Form.Window + StaticWidth;
  if Form.Past > 0 then
  begin
    { the features of each step are first made few }
    FPast := Block(Form.Past, Options.Hidden, Options.FeatureWidth);
    Own('hist_exog_projection', FPast);
    Inc(Inputs, Form.Window * Options.FeatureWidth);
  end;
  if Form.Known > 0 then
  begin
    FKnown := Block(Form.Known, Options.Hidden, Options.FeatureWidth);
    Own('futr_exog_projection', FKnown);
    Inc(Inputs, (Form.Window + Form.Horizon) * Options.FeatureWidth);
  end;
  FDense := TSequential.Create([]);
  Own('dense_encoder', FDense);
  for I := 1 to Options.Encoders do
  begin
    { the first layer takes all inputs, later ones the hidden width }
    FDense.Append(Block(Inputs, Options.Hidden, Options.Hidden));
    Inputs := Options.Hidden;
  end;
  FDecoder := TSequential.Create([]);
  Own('dense_decoder', FDecoder);
  for I := 1 to Options.Decoders do
  begin
    Outputs := Options.Hidden;
    { the last one gives a small vector for each step of the horizon }
    if I = Options.Decoders then
      Outputs := Options.StepWidth * Form.Horizon;
    FDecoder.Append(Block(Options.Hidden, Options.Hidden, Outputs));
  end;
  { the last block works on each step by itself, with its known features }
  FStep := Block(Options.StepWidth + Ord(Form.Known > 0) *
    Options.FeatureWidth, Options.StepHidden, Loss.Width);
  Own('temporal_decoder', FStep);
  { a plain linear forecast is added to everything }
  FAround := TLinear.Create(Form.Window, Form.Horizon * Loss.Width);
  Own('global_skip', FAround);
end;

function TTideForecaster.Forward(G: TGraph; const Batch: TSeriesBatch):
  TTensor;
var
  Parts: TTensors;
  Known, Static, X: TTensor;
  H: Integer;

  procedure Put(T: TTensor);
  begin
    Parts := Concat(Parts, TTensors.Create(G.Reshape(T, [Batch.Rows, -1])));
  end;

begin
  H := SeriesShape.Horizon;
  { everything about the past, and the known future }
  Parts := TTensors.Create(Batch.History);
  if FPast <> nil then
    Put(FPast.Forward(G, Batch.Past));
  Known := nil;
  if FKnown <> nil then
  begin
    Known := FKnown.Forward(G, Batch.Known);
    Put(Known);
  end;
  Static := StaticInputs(G, Batch);
  if Static <> nil then
    Put(Static);
  X := FDecoder.Forward(G, FDense.Forward(G, G.Concat(Parts, 1)));
  X := G.Reshape(X, [Batch.Rows, H, FOptions.StepWidth]);
  if Known <> nil then
    { only the known features of the horizon }
    X := G.Concat([X, G.Slice(Known, 1, SeriesShape.Window, H)], 2);
  X := G.Reshape(FStep.Forward(G, X), [Batch.Rows, H * Loss.Width]);
  Result := Shaped(G, G.Add(X, FAround.Forward(G, Batch.History)));
end;

{ ---- RevIN ---- }

constructor TReversibleNorm.Create(const Affine: array of Integer;
  FromLast: Boolean; Epsilon: Double);
var
  I: Integer;
begin
  inherited Create;
  FEpsilon := Epsilon;
  FFromLast := FromLast;
  if Length(Affine) > 0 then
  begin
    FWeight := NewParameter('affine_weight', Affine);
    FBias := NewParameter('affine_bias', Affine);
    for I := 0 to FWeight.Size - 1 do
      { at first the factor changes nothing }
      FWeight.Data[I] := 1.0;
  end;
end;

function TReversibleNorm.Normalize(G: TGraph; X: TTensor): TTensor;
begin
  { no gradient goes through the mean and the spread }
  Result := G.Detach(X);
  if FFromLast then
    { the last value of the window instead of the mean }
    FMean := G.Slice(Result, 1, X.Shape[1] - 1, 1)
  else
    FMean := G.Mean(Result, 1, True);
  FSpread := G.Sqrt(G.Scale(G.Variance(Result, 1, True, False), 1.0,
    FEpsilon));
  Result := G.Divide(G.Sub(X, FMean), FSpread);
  if FWeight <> nil then
    Result := G.Add(G.Mul(Result, FWeight), FBias);
end;

{ A weight that is nearly 0 counts as Epsilon }
function TReversibleNorm.Safe(G: TGraph): TTensor;
var
  Values, Slopes: TDoubleArray;
  I: Integer;
begin
  Values := Copy(FWeight.Data);
  Slopes := nil;
  SetLength(Slopes, Length(Values));
  for I := 0 to High(Values) do
    { the slope is 1 where the weight is used as it is }
    if Abs(Values[I]) > FEpsilon then
      Slopes[I] := 1.0
    { the sign is kept }
    else if Values[I] < 0.0 then
      Values[I] := -FEpsilon
    else
      Values[I] := FEpsilon;
  Result := G.Custom(FWeight, Values, Slopes);
end;

function TReversibleNorm.Denormalize(G: TGraph; X: TTensor): TTensor;
begin
  Result := X;
  if FWeight <> nil then
    { the reverse of Normalize, in the reverse order }
    Result := G.Divide(G.Sub(X, FBias), Safe(G));
  Result := G.Add(G.Mul(Result, FSpread), FMean);
end;

{ ---- TSMixer ---- }

type
  { Mixes the steps, then the series, of X [batch, steps, series] }
  TPlainBlock = class(TModule)
  private
    FStepNorm, FSeriesNorm: TBatchNorm1d;
    FSteps, FSeries1, FSeries2: TLinear;
    FDropout: Double;
  public
    constructor Create(Steps, Series, Width: Integer; Dropout: Double);
    function Forward(G: TGraph; X: TTensor): TTensor;
  end;

  { The two halves of a block of TSMixerx, X [batch, horizon, columns] }
  TStepMixer = class(TModule)
  private
    FNorm: TLayerNorm;
    FLinear: TLinear;
    FDropout: Double;
  public
    constructor Create(Steps, Columns: Integer; Dropout: Double);
    function Forward(G: TGraph; X: TTensor): TTensor;
  end;

  TColumnMixer = class(TModule)
  private
    FNorm: TLayerNorm;
    FFirst, FSecond, FAround: TLinear;
    FDropout: Double;
  public
    constructor Create(Steps, Inputs, Outputs, Width: Integer; Dropout:
      Double);
    function Forward(G: TGraph; X: TTensor): TTensor;
  end;

  { Both, with the static features beside X if there are any }
  TFeatureBlock = class(TModule)
  private
    FStatic, FColumns: TColumnMixer;
    FSteps: TStepMixer;
  public
    constructor Create(Steps, Inputs, Width, Statics: Integer; Dropout:
      Double);
    function Forward(G: TGraph; X, Static: TTensor): TTensor;
  end;

constructor TPlainBlock.Create(Steps, Series, Width: Integer;
  Dropout: Double);
begin
  inherited Create;
  FDropout := Dropout;
  { the momentum and the epsilon of the original }
  FStepNorm := TBatchNorm1d.Create(Series * Steps, 0.01, 0.001);
  Own('temporal_mixer.temporal_norm', FStepNorm);
  FSteps := TLinear.Create(Steps, Steps);
  Own('temporal_mixer.temporal_lin', FSteps);
  FSeriesNorm := TBatchNorm1d.Create(Series * Steps, 0.01, 0.001);
  Own('feature_mixer.feature_norm', FSeriesNorm);
  FSeries1 := TLinear.Create(Series, Width);
  Own('feature_mixer.feature_lin_1', FSeries1);
  FSeries2 := TLinear.Create(Width, Series);
  Own('feature_mixer.feature_lin_2', FSeries2);
end;

function TPlainBlock.Forward(G: TGraph; X: TTensor): TTensor;
var
  Rows, Steps, Series: Integer;
  Y: TTensor;
begin
  Rows := X.Shape[0];
  Steps := X.Shape[1];
  Series := X.Shape[2];
  { the steps of all series in one row for the normalisation }
  Y := FStepNorm.Forward(G, G.Reshape(G.Transpose(X), [Rows, -1]));
  { each series: a mix of its steps }
  Y := G.Relu(FSteps.Forward(G, G.Reshape(Y, [Rows, Series, Steps])));
  X := G.Add(X, G.Dropout(G.Transpose(Y), FDropout));
  Y := FSeriesNorm.Forward(G, G.Reshape(X, [Rows, -1]));
  { each step: a mix of the series }
  Y := G.Relu(FSeries1.Forward(G, G.Reshape(Y, [Rows, Steps, Series])));
  Y := FSeries2.Forward(G, G.Dropout(Y, FDropout));
  Result := G.Add(X, G.Dropout(Y, FDropout));
end;

constructor TStepMixer.Create(Steps, Columns: Integer; Dropout: Double);
begin
  inherited Create;
  FDropout := Dropout;
  FNorm := TLayerNorm.Create([Steps, Columns]);
  Own('temporal_norm', FNorm);
  FLinear := TLinear.Create(Steps, Steps);
  Own('temporal_lin', FLinear);
end;

function TStepMixer.Forward(G: TGraph; X: TTensor): TTensor;
begin
  { the layer mixes the last axis, so the steps go there }
  Result := G.Transpose(G.Relu(FLinear.Forward(G, G.Transpose(X))));
  Result := FNorm.Forward(G, G.Add(G.Dropout(Result, FDropout), X));
end;

constructor TColumnMixer.Create(Steps, Inputs, Outputs, Width: Integer;
  Dropout: Double);
begin
  inherited Create;
  FDropout := Dropout;
  FFirst := TLinear.Create(Inputs, Width);
  Own('feature_lin_1', FFirst);
  FSecond := TLinear.Create(Width, Outputs);
  Own('feature_lin_2', FSecond);
  { only if the widths differ }
  if Inputs <> Outputs then
  begin
    FAround := TLinear.Create(Inputs, Outputs);
    Own('project_residual', FAround);
  end;
  FNorm := TLayerNorm.Create([Steps, Outputs]);
  Own('feature_norm', FNorm);
end;

function TColumnMixer.Forward(G: TGraph; X: TTensor): TTensor;
begin
  Result := G.Dropout(G.Relu(FFirst.Forward(G, X)), FDropout);
  Result := G.Dropout(FSecond.Forward(G, Result), FDropout);
  if FAround <> nil then
    X := FAround.Forward(G, X);
  Result := FNorm.Forward(G, G.Add(Result, X));
end;

constructor TFeatureBlock.Create(Steps, Inputs, Width, Statics: Integer;
  Dropout: Double);
begin
  inherited Create;
  if Statics > 0 then
  begin
    FStatic := TColumnMixer.Create(Steps, Statics, Width, Width, Dropout);
    Own('feature_mixer_stat', FStatic);
    { the static features join the others }
    Inc(Inputs, Width);
  end;
  FSteps := TStepMixer.Create(Steps, Inputs, Dropout);
  Own('temporal_mixer', FSteps);
  FColumns := TColumnMixer.Create(Steps, Inputs, Width, Width, Dropout);
  Own('feature_mixer', FColumns);
end;

{ Static [1, horizon, columns] }
function TFeatureBlock.Forward(G: TGraph; X, Static: TTensor): TTensor;
var
  Beside: TTensor;
begin
  if FStatic <> nil then
  begin
    Beside := FStatic.Forward(G, Static);
    { the same for all rows }
    X := G.Concat([X, G.Expand(Beside, [X.Shape[0], Beside.Shape[1],
      Beside.Shape[2]])], 2);
  end;
  Result := FColumns.Forward(G, FSteps.Forward(G, X));
end;

function NewMixerOptions: TMixerOptions;
begin
  Result.Blocks := 2;
  Result.Width := 64;
  Result.Dropout := 0.0;
  Result.Reversible := True;
end;

constructor TMixerForecaster.Create(Data: TSeriesData; ALoss: TLoss;
  const Options: TMixerOptions; WithFeatures: Boolean);  { entry point }
var
  Form: TSeriesShape;
  I, N, H, Inputs, Statics: Integer;
begin
  inherited Create(Data, ALoss);
  Form := SeriesShape;
  { the mixing across series needs them all at once }
  if not Data.Together then
    raise ENeuralError.Create('TMixerForecaster: the data has to take its ' +
      'series together');
  if not WithFeatures and (Form.Past + Form.Known + Form.Static > 0) then
    raise ENeuralError.Create('TMixerForecaster: the data has features; ' +
      'they need WithFeatures');
  if Length(Form.Cards) > 0 then
    raise ENeuralError.Create('TMixerForecaster: takes no categories');
  { a distribution cannot be moved back by the mean and the spread }
  if Options.Reversible and (Loss is TDistributionLoss) then
    raise ENeuralError.Create('TMixerForecaster: Reversible does not fit ' +
      'a distribution');
  FWithFeatures := WithFeatures;
  N := Form.Channels;
  H := Form.Horizon;
  { one factor and one shift for each series }
  if Options.Reversible then
  begin
    FNorm := TReversibleNorm.Create([1, 1, N]);
    Own('norm', FNorm);
  end;
  SetLength(FBlocks, Options.Blocks);
  if not WithFeatures then
  begin
    for I := 0 to Options.Blocks - 1 do
    begin
      FBlocks[I] := TPlainBlock.Create(Form.Window, N, Options.Width,
        Options.Dropout);
      Own('mixing_layers.' + IntToStr(I), FBlocks[I]);
    end;
    { from the steps of the window to those of the horizon }
    FOut := TLinear.Create(Form.Window, H * Loss.Width);
    Own('out', FOut);
    Exit;
  end;
  { with features, the window is brought to the length of the horizon first }
  FProject := TLinear.Create(Form.Window, H);
  Own('temporal_projection', FProject);
  { the values, the past features and the known ones of every series }
  FHistory := TColumnMixer.Create(H, N * (1 + Form.Past + Form.Known),
    Options.Width, Options.Width, Options.Dropout);
  Own('feature_mixer_hist', FHistory);
  Inputs := Options.Width;
  if Form.Known > 0 then
  begin
    FAhead := TColumnMixer.Create(H, N * Form.Known, Options.Width,
      Options.Width, Options.Dropout);
    Own('feature_mixer_futr', FAhead);
    Inc(Inputs, Options.Width);
  end;
  { the static features of all series together }
  Statics := N * Form.Static;
  if Statics > 0 then
  begin
    FStatic := TColumnMixer.Create(H, Statics, Options.Width, Options.Width,
      Options.Dropout);
    Own('feature_mixer_stat', FStatic);
    Inc(Inputs, Options.Width);
  end;
  FFirst := TFeatureBlock.Create(H, Inputs, Options.Width, 0,
    Options.Dropout);
  Own('first_mixing', FFirst);
  for I := 0 to Options.Blocks - 1 do
  begin
    FBlocks[I] := TFeatureBlock.Create(H, Options.Width, Options.Width,
      Statics, Options.Dropout);
    Own('mixing_block.' + IntToStr(I), FBlocks[I]);
  end;
  FOut := TLinear.Create(Options.Width, Loss.Width * N);
  Own('out', FOut);
end;

{ Both give [batch, horizon, series, numbers] }
function TMixerForecaster.RunPlain(G: TGraph; X: TTensor): TTensor;
var
  Block: TModule;
begin
  { the shape stays the same from block to block }
  for Block in FBlocks do
    X := TPlainBlock(Block).Forward(G, X);
  { [batch, series, horizon, numbers] }
  X := G.Reshape(FOut.Forward(G, G.Transpose(X)), [X.Shape[0], X.Shape[2],
    SeriesShape.Horizon, Loss.Width]);
  Result := G.Permute(X, [0, 2, 1, 3]);
end;

function TMixerForecaster.RunWithFeatures(G: TGraph; X: TTensor;
  const Batch: TSeriesBatch): TTensor;
var
  Form: TSeriesShape;
  Static, Beside: TTensor;
  Block: TModule;
  Rows: Integer;
begin
  Form := SeriesShape;
  Rows := Batch.Rows;
  { [batch, steps, features, series] }
  X := G.Unsqueeze(X, 2);
  if Batch.Past <> nil then
    X := G.Concat([X, G.Transpose(Batch.Past)], 2);
  if Batch.Known <> nil then
    X := G.Concat([X, G.Transpose(G.Slice(Batch.Known, 1, 0, Form.Window))],
      2);
  { features and series in one axis }
  X := G.Transpose(G.Reshape(X, [Rows, Form.Window, -1]));
  { from the window to the horizon }
  X := G.Transpose(FProject.Forward(G, X));
  X := TColumnMixer(FHistory).Forward(G, X);
  { the known features of the horizon }
  if FAhead <> nil then
    X := G.Concat([X, TColumnMixer(FAhead).Forward(G, G.Reshape(G.Transpose(
      G.Slice(Batch.Known, 1, Form.Window, Form.Horizon)), [Rows,
      Form.Horizon, -1]))], 2);
  Static := nil;
  if FStatic <> nil then
  begin
    { the same static numbers at every step }
    Static := G.Expand(G.Reshape(Batch.Static, [1, 1, -1]), [1,
      Form.Horizon, Batch.Static.Size]);
    Beside := TColumnMixer(FStatic).Forward(G, Static);
    X := G.Concat([X, G.Expand(Beside, [Rows, Form.Horizon, Beside.Shape[
      2]])], 2);
  end;
  X := TFeatureBlock(FFirst).Forward(G, X, nil);
  for Block in FBlocks do
    X := TFeatureBlock(Block).Forward(G, X, Static);
  Result := G.Reshape(FOut.Forward(G, X), [Rows, Form.Horizon,
    Form.Channels, Loss.Width]);
end;

function TMixerForecaster.Forward(G: TGraph; const Batch: TSeriesBatch):
  TTensor;
var
  X: TTensor;
  Form: TSeriesShape;
begin
  Form := SeriesShape;
  X := Batch.History;
  if FNorm <> nil then
    X := FNorm.Normalize(G, X);
  if FWithFeatures then
    X := RunWithFeatures(G, X, Batch)
  else
    X := RunPlain(G, X);
  if FNorm <> nil then
  begin
    { the series have to be the last axis }
    X := G.Reshape(G.Transpose(X), [Batch.Rows, Form.Horizon * Loss.Width,
      Form.Channels]);
    X := G.Transpose(G.Reshape(FNorm.Denormalize(G, X), [Batch.Rows,
      Form.Horizon, Loss.Width, Form.Channels]));
  end;
  if Loss.Width = 1 then
    X := G.Squeeze(X, 3);
  Result := X;
end;

end.
