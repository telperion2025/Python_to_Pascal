unit NeuralFusion;

{ The Temporal Fusion Transformer: recurrent layers, attention over the
  whole window and gates that choose among the features. Chapter 16 of
  "Modern Time Series Forecasting with Python" (2nd edition).

      Net := TFusionForecaster.Create(Data, Loss, NewFusionOptions);
      NeuralSeries.Fit(Net, Data, Train, Test, Options);
      Report := Net.Explain(Data, Test);

  Explain tells how much weight the network gives to each feature and to
  each step of the past, which is what this network is known for.

  Written after the model TFT of neuralforecast (Nixtla, Apache License
  2.0), so that it computes the same with the same weights. Goldens:
  src/neuralforecast_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, NeuralNets, NeuralLayers, NeuralRecurrent,
  NeuralTraining, NeuralSeries;

type
  TFusionOptions = record
    Width, Heads: Integer;       { 128, 4 }
    Layers: Integer;             { of the recurrent networks: 1 }
    Kind: TRecurrentKind;        { rkLstm, or rkGru }
    Dropout: Double;             { 0.1 }
    AttentionDropout: Double;    { 0 }
    Activation: TUnaryKind;      { ukElu }
  end;

  { A linear layer of twice the width, one half of which opens the other }
  TGatedUnit = class(TModule)
  private
    FLinear: TLinear;
  public
    constructor Create(Inputs, Outputs: Integer);
    function Forward(G: TGraph; X: TTensor): TTensor;
  end;

  { Gated residual network. Outputs 0 keeps the width; Context 0 for none }
  TGatedResidual = class(TModule)
  private
    FNorm: TLayerNorm;
    FFirst, FContext, FSecond, FAround: TLinear;
    FGate: TGatedUnit;
    FDropout: Double;
    FActivation: TUnaryKind;
  public
    constructor Create(Inputs, Hidden, Outputs, Context: Integer;
      Dropout: Double; Activation: TUnaryKind);
    { X [batch, steps, inputs] with Context [batch, width] or nil; without a
      context X may have any axes }
    function Forward(G: TGraph; X, Context: TTensor): TTensor;
  end;

  { Softmax weights for the features, and their weighted sum }
  TFeatureChoice = class(TModule)
  private
    FJoint: TGatedResidual;
    FEach: array of TGatedResidual;
  public
    constructor Create(Width, Features: Integer; Dropout: Double;
      Activation: TUnaryKind);
    { X [..., features, width] to [..., width]; Weights [..., features] }
    function Forward(G: TGraph; X, Context: TTensor; out Weights: TTensor):
      TTensor;
  end;

  { Means over windows and steps; each row of weights adds up to 1 }
  TFusionReport = record
    { The past features, the known ones, then the series itself. Without
      known features the last value stands in for one. }
    Past: TDoubleArray;
    Known: TDoubleArray;
    { Static numbers, then the columns of the embeddings }
    Static: TDoubleArray;
    { For each step of the horizon the weights of all W + H steps }
    Attention: TDoubleRows;
  end;

  TFusionForecaster = class(TForecaster)
  private
    FOptions: TFusionOptions;
    { a factor and a shift [features, width] for each number }
    FStaticIn, FKnownIn, FPastIn, FValueIn: array[0..1] of TTensor;
    FStaticChoice, FPastChoice, FKnownChoice: TFeatureChoice;
    FContexts: array of TGatedResidual;
    FEncoder, FDecoder: TRecurrent;
    FGate, FAttentionGate, FLastGate: TGatedUnit;
    FNorm, FAttentionNorm, FLastNorm: TLayerNorm;
    FEnrich, FThink: TGatedResidual;
    FRoles, FJoin, FOut: TLinear;
    FPastWeights, FKnownWeights, FStaticWeights, FAttention: TTensor;
    function Spread(G: TGraph; X: TTensor; const Into: array of TTensor):
      TTensor;
    function Attend(G: TGraph; X: TTensor): TTensor;
  public
    constructor Create(Data: TSeriesData; ALoss: TLoss; const Options:
      TFusionOptions);
    function Forward(G: TGraph; const Batch: TSeriesBatch): TTensor;
      override;
    function Explain(Data: TSeriesData; const Chosen: TSeriesWindows):
      TFusionReport;
  end;

function NewFusionOptions: TFusionOptions;

implementation

uses
  Math, NeuralAttention;

const
  cEpsilon = 1e-3;               { of all layer normalizations }

function NewFusionOptions: TFusionOptions;
begin
  Result.Width := 128;
  Result.Heads := 4;
  Result.Layers := 1;
  Result.Kind := rkLstm;
  Result.Dropout := 0.1;
  Result.AttentionDropout := 0.0;
  Result.Activation := ukElu;
end;

constructor TGatedUnit.Create(Inputs, Outputs: Integer);
begin
  inherited Create;
  { twice as wide: one half is the content, the other one its gate }
  FLinear := TLinear.Create(Inputs, 2 * Outputs);
  Own('lin', FLinear);
end;

function TGatedUnit.Forward(G: TGraph; X: TTensor): TTensor;
var
  Axis, N: Integer;
begin
  X := FLinear.Forward(G, X);
  Axis := High(X.Shape);
  N := X.Shape[Axis] div 2;
  { a gate near 0 shuts the content off }
  Result := G.Mul(G.Slice(X, Axis, 0, N), G.Sigmoid(G.Slice(X, Axis, N,
    N)));
end;

constructor TGatedResidual.Create(Inputs, Hidden, Outputs, Context: Integer;
  Dropout: Double; Activation: TUnaryKind);
begin
  inherited Create;
  FDropout := Dropout;
  FActivation := Activation;
  { a single output is not normalised, as it would always be 0 }
  if Outputs <> 1 then
  begin
    { Outputs = 0 means as wide as inside }
    FNorm := TLayerNorm.Create([Math.IfThen(Outputs = 0, Hidden, Outputs)],
      cEpsilon);
    Own('layer_norm.ln', FNorm);
  end;
  FFirst := TLinear.Create(Inputs, Hidden);
  Own('lin_a', FFirst);
  { only a unit with a context needs these weights }
  if Context > 0 then
  begin
    FContext := TLinear.Create(Context, Hidden, False);
    Own('lin_c', FContext);
  end;
  FSecond := TLinear.Create(Hidden, Hidden);
  Own('lin_i', FSecond);
  FGate := TGatedUnit.Create(Hidden, Math.IfThen(Outputs = 0, Hidden,
    Outputs));
  Own('glu', FGate);
  { a different width needs a way around the unit }
  if Outputs > 0 then
  begin
    FAround := TLinear.Create(Inputs, Outputs);
    Own('out_proj', FAround);
  end;
end;

function TGatedResidual.Forward(G: TGraph; X, Context: TTensor): TTensor;
begin
  Result := FFirst.Forward(G, X);
  if (Context <> nil) and (FContext <> nil) then
    { the context is the same at every step }
    Result := G.Add(Result, G.Unsqueeze(FContext.Forward(G, Context), 1));
  Result := FSecond.Forward(G, G.Unary(Result, FActivation, 1.0));
  { the gate can close the whole unit }
  Result := FGate.Forward(G, G.Dropout(Result, FDropout));
  if FAround <> nil then
    X := FAround.Forward(G, X);
  { what goes around is added, so a closed unit changes nothing }
  Result := G.Add(Result, X);
  if FNorm <> nil then
    Result := FNorm.Forward(G, Result);
end;

constructor TFeatureChoice.Create(Width, Features: Integer; Dropout: Double;
  Activation: TUnaryKind);
var
  I: Integer;
begin
  inherited Create;
  { this unit looks at all features and gives a weight to each }
  FJoint := TGatedResidual.Create(Width * Features, Width, Features, Width,
    0.0, Activation);
  Own('joint_grn', FJoint);
  SetLength(FEach, Features);
  for I := 0 to Features - 1 do
  begin
    { and each feature has a unit of its own }
    FEach[I] := TGatedResidual.Create(Width, Width, 0, 0, Dropout,
      Activation);
    Own('var_grns.' + IntToStr(I), FEach[I]);
  end;
end;

function TFeatureChoice.Forward(G: TGraph; X, Context: TTensor; out Weights:
  TTensor): TTensor;
var
  Parts: TTensors;
  Shape: TIntArray;
  Axis, I: Integer;
begin
  Axis := High(X.Shape) - 1;
  Shape := Copy(X.Shape, 0, Axis);
  { the features side by side in one row }
  Shape := Concat(Shape, TIntArray.Create(-1));
  { the weights of the features add up to 1 }
  Weights := G.Softmax(FJoint.Forward(G, G.Reshape(X, Shape), Context));
  Parts := nil;
  SetLength(Parts, Length(FEach));
  for I := 0 to High(FEach) do
    Parts[I] := FEach[I].Forward(G, G.Squeeze(G.Slice(X, Axis, I, 1), Axis),
      nil);
  { the features added up by their weights }
  Result := G.Sum(G.Mul(G.Stack(Parts, Axis), G.Unsqueeze(Weights, Axis +
    1)), Axis);
end;

constructor TFusionForecaster.Create(Data: TSeriesData; ALoss: TLoss;
  const Options: TFusionOptions);  { entry point }
var
  Form: TSeriesShape;
  Known, Fixed, I, Count, W: Integer;

  procedure Numbers(var Into: array of TTensor; Features: Integer;
    const Name: string);
  begin
    Into[0] := NewParameter('embedding.' + Name + '_vectors', [Features,
      W]);
    { a vector and a shift for each feature }
    NeuralLayers.InitXavierNormal(Into[0]);
    Into[1] := NewParameter('embedding.' + Name + '_bias', [Features, W]);
  end;

begin
  inherited Create(Data, ALoss);
  Form := SeriesShape;
  W := Options.Width;
  if Form.Channels > 1 then
    raise ENeuralError.Create('TFusionForecaster: takes one series at a ' +
      'time');
  if (Options.Heads < 1) or (W mod Options.Heads <> 0) or (Options.Layers <
    1) or (Options.Kind = rkRnn) then
    raise ENeuralError.Create('TFusionForecaster: a setting is out of ' +
      'range');
  FOptions := Options;
  MakeEmbeddings;
  Fixed := StaticWidth;
  { without known features, the last value takes their place }
  Known := Math.Max(1, Form.Known);
  if Fixed > 0 then
    Numbers(FStaticIn, Fixed, 'stat_exog_embedding');
  Numbers(FKnownIn, Known, 'futr_exog_embedding');
  if Form.Past > 0 then
    Numbers(FPastIn, Form.Past, 'hist_exog_embedding');
  Numbers(FValueIn, 1, 'tgt_embedding');
  if Fixed > 0 then
  begin
    { which static features matter }
    FStaticChoice := TFeatureChoice.Create(W, Fixed, Options.Dropout,
      Options.Activation);
    Own('static_encoder.vsn', FStaticChoice);
    { for the choice of features, for the attention, and the first states }
    { an LSTM needs two states for each layer, a GRU one }
    Count := 2 + Options.Layers * (1 + Ord(Options.Kind = rkLstm));
    SetLength(FContexts, Count);
    for I := 0 to Count - 1 do
    begin
      FContexts[I] := TGatedResidual.Create(W, W, 0, 0, Options.Dropout,
        ukElu);
      Own('static_encoder.context_grns.' + IntToStr(I), FContexts[I]);
    end;
  end;
  { the past has known features, past ones and the series itself }
  FPastChoice := TFeatureChoice.Create(W, Known + Form.Past + 1,
    Options.Dropout, Options.Activation);
  Own('temporal_encoder.history_vsn', FPastChoice);
  FEncoder := TRecurrent.Create(Options.Kind, W, W, Options.Layers);
  Own('temporal_encoder.history_encoder', FEncoder);
  FDecoder := TRecurrent.Create(Options.Kind, W, W, Options.Layers);
  Own('temporal_encoder.future_encoder', FDecoder);
  FKnownChoice := TFeatureChoice.Create(W, Known, Options.Dropout,
    Options.Activation);
  Own('temporal_encoder.future_vsn', FKnownChoice);
  { the gate around the encoder and the decoder }
  FGate := TGatedUnit.Create(W, W);
  Own('temporal_encoder.input_gate', FGate);
  FNorm := TLayerNorm.Create([W], cEpsilon);
  Own('temporal_encoder.input_gate_ln', FNorm);
  FEnrich := TGatedResidual.Create(W, W, 0, W, Options.Dropout,
    Options.Activation);
  Own('temporal_fusion_decoder.enrichment_grn', FEnrich);
  { queries and keys for each head, but only one set of values }
  FRoles := TLinear.Create(W, (2 * Options.Heads + 1) * (W div
    Options.Heads), False);
  Own('temporal_fusion_decoder.attention.qkv_linears', FRoles);
  FJoin := TLinear.Create(W div Options.Heads, W, False);
  Own('temporal_fusion_decoder.attention.out_proj', FJoin);
  FAttentionGate := TGatedUnit.Create(W, W);
  Own('temporal_fusion_decoder.attention_gate', FAttentionGate);
  FAttentionNorm := TLayerNorm.Create([W], cEpsilon);
  Own('temporal_fusion_decoder.attention_ln', FAttentionNorm);
  FThink := TGatedResidual.Create(W, W, 0, 0, Options.Dropout,
    Options.Activation);
  Own('temporal_fusion_decoder.positionwise_grn', FThink);
  FLastGate := TGatedUnit.Create(W, W);
  Own('temporal_fusion_decoder.decoder_gate', FLastGate);
  FLastNorm := TLayerNorm.Create([W], cEpsilon);
  Own('temporal_fusion_decoder.decoder_ln', FLastNorm);
  { as many numbers as the loss needs }
  FOut := TLinear.Create(W, Loss.Width);
  Own('output_adapter', FOut);
end;

{ X [..., features] to [..., features, width] }
function TFusionForecaster.Spread(G: TGraph; X: TTensor; const Into: array
  of TTensor): TTensor;
begin
  { a number times the vector of its feature, plus the shift }
  Result := G.Add(G.Mul(G.Unsqueeze(X, Length(X.Shape)), Into[0]), Into[1]);
end;

{ Heads with their own queries and keys, but the same values, so that their
  weights can be averaged }
function TFusionForecaster.Attend(G: TGraph; X: TTensor): TTensor;
var
  All, Q, K, V: TTensor;
  Rows, Steps, Heads, Wide: Integer;
begin
  Rows := X.Shape[0];
  Steps := X.Shape[1];
  Heads := FOptions.Heads;
  Wide := FOptions.Width div Heads;
  { one layer for all three, cut into parts }
  All := FRoles.Forward(G, X);
  Q := G.Transpose(G.Reshape(G.Slice(All, 2, 0, Heads * Wide), [Rows, Steps,
    Heads, Wide]), 1, 2);
  K := G.Transpose(G.Reshape(G.Slice(All, 2, Heads * Wide, Heads * Wide),
    [Rows, Steps, Heads, Wide]), 1, 2);
  V := G.Unsqueeze(G.Slice(All, 2, 2 * Heads * Wide, Wide), 1);
  Result := NeuralAttention.ScaledDotProduct(G, Q, K, V,
    { no step may look at later ones }
    NeuralAttention.CausalMask(G, Steps), FOptions.AttentionDropout,
    FAttention);
  { the heads have the same values, so their mean makes sense }
  Result := G.Dropout(FJoin.Forward(G, G.Mean(Result, 1)),
    FOptions.Dropout);
end;

function TFusionForecaster.Forward(G: TGraph; const Batch: TSeriesBatch):
  TTensor;
var
  Known, Static, Past, Ahead, Joined, Steps, Enriched, X: TTensor;
  Context, Enrichment: TTensor;
  Held: TRecurrentState;
  W, H, I, N: Integer;
begin
  W := SeriesShape.Window;
  H := SeriesShape.Horizon;
  Known := Batch.Known;
  if Known = nil then
    Known := G.Expand(G.Unsqueeze(G.Slice(Batch.History, 1, W - 1, 1), 2),
      [Batch.Rows, W + H, 1]);
  Known := Spread(G, Known, FKnownIn);
  Static := StaticInputs(G, Batch);
  Held := NeuralRecurrent.EmptyState;
  Context := nil;
  Enrichment := nil;
  FStaticWeights := nil;
  if Static <> nil then
  { the static features have an influence in four places }
  begin
    X := FStaticChoice.Forward(G, Spread(G, Static, FStaticIn), nil,
      FStaticWeights);
    { on the choice of features at each step }
    Context := FContexts[0].Forward(G, X, nil);
    { on what goes into the attention }
    Enrichment := FContexts[1].Forward(G, X, nil);
    N := FOptions.Layers;
    SetLength(Held.Hidden, N);
    for I := 0 to N - 1 do
      { and on the first states of the encoder }
      Held.Hidden[I] := FContexts[2 + I].Forward(G, X, nil);
    if FOptions.Kind = rkLstm then
    begin
      SetLength(Held.Cell, N);
      for I := 0 to N - 1 do
        Held.Cell[I] := FContexts[2 + N + I].Forward(G, X, nil);
    end;
  end;
  { the known features of the past and the series side by side }
  Past := G.Concat([G.Slice(Known, 1, 0, W), Spread(G, G.Unsqueeze(
    Batch.History, 2), FValueIn)], 2);
  if Batch.Past <> nil then
    Past := G.Concat([Spread(G, Batch.Past, FPastIn), Past], 2);
  Past := FPastChoice.Forward(G, Past, Context, FPastWeights);
  { Held goes on into the decoder }
  X := FEncoder.Forward(G, Past, Held);
  Ahead := FKnownChoice.Forward(G, G.Slice(Known, 1, W, H), Context,
    FKnownWeights);
  X := G.Concat([X, FDecoder.Forward(G, Ahead, Held)], 1);
  Joined := G.Concat([Past, Ahead], 1);
  { the gate decides how much of the recurrent part is added }
  Steps := FNorm.Forward(G, G.Add(FGate.Forward(G, X), Joined));
  Enriched := FEnrich.Forward(G, Steps, Enrichment);
  { all steps are looked at, but only the horizon is needed }
  X := G.Slice(Attend(G, Enriched), 1, W, H);
  X := FAttentionNorm.Forward(G, G.Add(FAttentionGate.Forward(G, X),
    G.Slice(Enriched, 1, W, H)));
  X := FLastGate.Forward(G, FThink.Forward(G, X, nil));
  { around the whole attention }
  X := FLastNorm.Forward(G, G.Add(X, G.Slice(Steps, 1, W, H)));
  Result := FOut.Forward(G, X);
  if Loss.Width = 1 then
    Result := G.Squeeze(Result, 2);
end;

function TFusionForecaster.Explain(Data: TSeriesData; const Chosen:
  TSeriesWindows): TFusionReport;  { entry point }
const
  cRows = 128;
var
  G: TGraph;
  Part: TSeriesWindows;
  First, W, H, I, K, Head: Integer;
  Share: Double;

  { adds the mean over all but the last axis, times the share of this part }
  procedure Gather(var Total: TDoubleArray; T: TTensor);
  var
    N, J: Integer;
  begin
    if T = nil then
      Exit;
    N := T.Dim(-1);
    if Total = nil then
      SetLength(Total, N);
    for J := 0 to T.Size - 1 do
      { the mean over rows and steps, weighted by the size of this part }
      Total[J mod N] := Total[J mod N] + T.Data[J] * Share * N / T.Size;
  end;

begin
  if Chosen = nil then
    raise ENeuralError.Create('Explain: no windows');
  Result := Default(TFusionReport);
  W := SeriesShape.Window;
  H := SeriesShape.Horizon;
  SetLength(Result.Attention, H, W + H);
  G := TGraph.Create;
  try
    G.Recording := False;
    G.Training := False;
    First := 0;
    while First < Length(Chosen) do
    begin
      Part := Copy(Chosen, First, cRows);
      Share := Length(Part) / Length(Chosen);
      Forward(G, Data.Batch(G, Part));
      Gather(Result.Past, FPastWeights);
      Gather(Result.Known, FKnownWeights);
      Gather(Result.Static, FStaticWeights);
      { the mean over all windows and heads }
      for Head := 0 to Length(Part) * FOptions.Heads - 1 do
        for I := 0 to H - 1 do
          for K := 0 to W + H - 1 do
            Result.Attention[I][K] := Result.Attention[I][K] +
              { only the rows of the horizon, which look at all steps }
              FAttention.Data[(Head * (W + H) + W + I) * (W + H) + K] /
              Length(Chosen) / FOptions.Heads;
      G.Clear;
      Inc(First, cRows);
    end;
  finally
    G.Free;
    { the tensors are gone with the graph, so forget them }
    FPastWeights := nil;
    FKnownWeights := nil;
    FStaticWeights := nil;
    FAttention := nil;
  end;
end;

end.
