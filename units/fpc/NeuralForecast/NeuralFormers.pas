unit NeuralFormers;

{ Transformers made for time series. Chapter 16 of "Modern Time Series
  Forecasting with Python" (2nd edition).

    TAutoformerForecaster   Autoformer: takes the trend out in every layer
                            and looks for periods instead of single steps
    TPatchForecaster        PatchTST: attention between patches of a series
    TInvertedForecaster     iTransformer: attention between the series, each
                            of which is one token

  TInvertedForecaster needs a TSeriesData that takes its series together;
  the others see one series at a time. The plain transformer is in
  NeuralSeries.

  Written after the models Autoformer, PatchTST and iTransformer of
  neuralforecast (Nixtla, Apache License 2.0), so that they compute the same
  with the same weights. Goldens: src/neuralforecast_goldens.py.

  Difference: the auto-correlation is added up directly instead of by a fast
  Fourier transform, which gives the same numbers and is quick enough for
  windows of a few hundred steps. If the decoder has an odd number of steps
  (Start of the window and horizon) the original loses one of them in the
  transform, and its numbers are others. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, NeuralNets, NeuralLayers, NeuralTraining,
  NeuralAttention, NeuralSeries, NeuralMixers;

type
  TAutoformerOptions = record
    Width, Heads: Integer;       { 128, 4 }
    Inner: Integer;              { width between the two linear layers: 32 }
    Encoders, Decoders: Integer; { 2, 1 }
    Average: Integer;            { steps of the moving average: 25 }
    Factor: Double;              { Factor * ln(steps) periods are used: 3 }
    Start: Double;               { share of the window that the decoder
                                   starts from: 0.5 }
    Dropout: Double;             { 0.05 }
    Activation: TUnaryKind;      { ukGelu }
  end;

  { Attention, or auto-correlation, with a linear layer for each role }
  TRoles = class(TModule)
  private
    FQuery, FKey, FValue, FOut: TLinear;
    FHeads: Integer;
  public
    constructor Create(Width, Heads: Integer);
    { Q [batch, m, width], K and V [batch, n, width] }
    function Attend(G: TGraph; Q, K: TTensor; Dropout: Double): TTensor;
    function Correlate(G: TGraph; Q, K: TTensor; Factor: Double): TTensor;
  end;

  TAutoformerForecaster = class(TForecaster)
  private
    FOptions: TAutoformerOptions;
    FStart: Integer;
    FEncodeValue, FDecodeValue: TConv1d;
    FEncodeKnown, FDecodeKnown, FOut: TLinear;
    FEncoders, FDecoders: array of TModule;
    FEncoderNorm, FDecoderNorm: TLayerNorm;
    function Embed(G: TGraph; X, Known: TTensor; Value: TConv1d; Mark:
      TLinear): TTensor;
  public
    constructor Create(Data: TSeriesData; ALoss: TLoss; const Options:
      TAutoformerOptions);
    function Forward(G: TGraph; const Batch: TSeriesBatch): TTensor;
      override;
  end;

  TPatchOptions = record
    Patch, Stride: Integer;      { 16, 8 }
    Width, Heads, Inner: Integer;{ 128, 16, 256 }
    Layers: Integer;             { 3 }
    Dropout: Double;             { 0.2 }
    Activation: TUnaryKind;      { ukGelu }
    ResidualAttention: Boolean;  { scores are added to those of the layer
                                   before: True }
    Reversible, Affine: Boolean; { True, False }
    FromLast: Boolean;           { Reversible takes out the last value, not
                                   the mean: True }
  end;

  TPatchForecaster = class(TForecaster)
  private
    FOptions: TPatchOptions;
    FPatches: Integer;
    FNorm: TReversibleNorm;
    FPlaces: TTensor;
    FProject, FHead: TLinear;
    FLayers: array of TModule;
  public
    constructor Create(Data: TSeriesData; ALoss: TLoss; const Options:
      TPatchOptions);
    function Forward(G: TGraph; const Batch: TSeriesBatch): TTensor;
      override;
  end;

  TInvertedOptions = record
    Width, Heads, Inner: Integer;{ 512, 8, 2048 }
    Layers: Integer;             { 2 }
    Dropout: Double;             { 0.1 }
    Normalize: Boolean;          { True }
  end;

  TInvertedForecaster = class(TForecaster)
  private
    FOptions: TInvertedOptions;
    FValue, FKnown, FOut: TLinear;
    FLayers: array of TModule;
    FNorm: TLayerNorm;
  public
    { Known features become tokens of their own }
    constructor Create(Data: TSeriesData; ALoss: TLoss; const Options:
      TInvertedOptions);
    function Forward(G: TGraph; const Batch: TSeriesBatch): TTensor;
      override;
  end;

function NewAutoformerOptions: TAutoformerOptions;
function NewPatchOptions: TPatchOptions;
function NewInvertedOptions: TInvertedOptions;

implementation

uses
  Math;

{ ---- Roles ---- }

constructor TRoles.Create(Width, Heads: Integer);
begin
  inherited Create;
  if (Heads < 1) or (Width mod Heads <> 0) then
    raise ENeuralError.Create('the width has to be a multiple of the number ' +
      'of heads');
  FHeads := Heads;
  FQuery := TLinear.Create(Width, Width);
  Own('query_projection', FQuery);
  FKey := TLinear.Create(Width, Width);
  Own('key_projection', FKey);
  FValue := TLinear.Create(Width, Width);
  Own('value_projection', FValue);
  FOut := TLinear.Create(Width, Width);
  Own('out_projection', FOut);
end;

{ [batch, heads, places, width of a head] }
function InHeads(G: TGraph; X: TTensor; Heads: Integer): TTensor;
begin
  { cut the width into heads and move them before the places }
  Result := G.Transpose(G.Reshape(X, [X.Shape[0], X.Shape[1], Heads,
    X.Shape[2] div Heads]), 1, 2);
end;

function FromHeads(G: TGraph; X: TTensor): TTensor;
begin
  { the heads side by side again }
  Result := G.Reshape(G.Transpose(X, 1, 2), [X.Shape[0], X.Shape[2], -1]);
end;

function TRoles.Attend(G: TGraph; Q, K: TTensor; Dropout: Double): TTensor;
var
  Weights: TTensor;
begin
  Result := NeuralAttention.ScaledDotProduct(G, InHeads(G, FQuery.Forward(G,
    Q), FHeads), InHeads(G, FKey.Forward(G, K), FHeads), InHeads(G,
    FValue.Forward(G, K), FHeads), nil, Dropout, Weights);
  Result := FOut.Forward(G, FromHeads(G, Result));
end;

function TRoles.Correlate(G: TGraph; Q, K: TTensor; Factor: Double):
  TTensor;
var
  V, Scores, Zero, Weights: TTensor;
  Places, Lags, Best: TIntArray;
  Rows, Steps, Width, Count, B, I, T, Lag: Integer;

  { the Count largest of Steps values from First, the largest one first }
  function Largest(const Values: TDoubleArray; First: Integer): TIntArray;
  var
    Taken: array of Boolean;
    N, C, Found: Integer;
  begin
    Result := nil;
    SetLength(Result, Count);
    Taken := nil;
    SetLength(Taken, Steps);
    { only a few are wanted, so there is no need to sort all }
    for N := 0 to Count - 1 do
    begin
      Found := -1;
      for C := 0 to Steps - 1 do
        { the first one of equal values }
        if not Taken[C] and ((Found < 0) or (Values[First + C] >
          Values[First + Found])) then
          Found := C;
      Taken[Found] := True;
      Result[N] := Found;
    end;
  end;

begin
  V := FValue.Forward(G, K);
  K := FKey.Forward(G, K);
  Q := FQuery.Forward(G, Q);
  Rows := Q.Shape[0];
  Steps := Q.Shape[1];
  Width := Q.Shape[2];
  { both sides must have the same number of steps }
  if K.Shape[1] < Steps then
  begin
    { too short: go on with zeros }
    Zero := G.Zeros([Rows, Steps - K.Shape[1], Width]);
    K := G.Concat([K, Zero], 1);
    V := G.Concat([V, Zero], 1);
  end
  { too long: the first steps only }
  else if K.Shape[1] > Steps then
  begin
    K := G.Slice(K, 1, 0, Steps);
    V := G.Slice(V, 1, 0, Steps);
  end;
  { for each lag the sum of Q[t + lag] * K[t], over a circle of steps and as
    a mean over heads and their widths: [batch, lags] }
  Places := nil;
  SetLength(Places, Steps * Steps);
  for Lag := 0 to Steps - 1 do
    for T := 0 to Steps - 1 do
      { in a table of all products of Q and K, a lag is a diagonal that goes
        around }
      Places[Lag * Steps + T] := (T + Lag) mod Steps * Steps + T;
  Scores := G.Reshape(G.MatMul(Q, G.Transpose(K)), [Rows, -1]);
  Scores := G.Reshape(G.Select(Scores, 1, Places), [Rows, Steps, Steps]);
  Scores := G.Scale(G.Sum(Scores, 2), 1.0 / Width);
  { about the logarithm of the number of steps, as in the original }
  Count := Math.EnsureRange(Trunc(Factor * Ln(Steps)), 1, Steps);
  Lags := nil;
  { the choice itself has no slope, hence Detach }
  if G.Training then
  begin
    { one choice of lags for the whole batch }
    Best := Largest(G.Mean(G.Detach(Scores), 0).Data, 0);
    for B := 0 to Rows - 1 do
      Lags := Concat(Lags, Best);
  end
  else
    for B := 0 to Rows - 1 do
      Lags := Concat(Lags, Largest(Scores.Data, B * Steps));
  Places := nil;
  SetLength(Places, Length(Lags));
  for I := 0 to High(Lags) do
    { the place of each chosen lag in the list of all scores }
    Places[I] := I div Count * Steps + Lags[I];
  { the chosen lags share the weight }
  Weights := G.Softmax(G.Reshape(G.Select(G.Reshape(Scores, [-1]), 0,
    Places), [Rows, Count]));
  { the values, moved by each lag: [batch, lags, steps, width] }
  Places := nil;
  SetLength(Places, Rows * Count * Steps);
  for I := 0 to High(Lags) do
    for T := 0 to Steps - 1 do
      { a lag of 3 brings the value of three steps later to each step }
      Places[I * Steps + T] := I div Count * Steps + (T + Lags[I]) mod
        Steps;
  V := G.Reshape(G.Select(G.Reshape(V, [Rows * Steps, Width]), 0, Places),
    [Rows, Count, Steps, Width]);
  { the sum over the lags, by their weights }
  Result := G.Sum(G.Mul(V, G.Reshape(Weights, [Rows, Count, 1, 1])), 1);
  Result := FOut.Forward(G, Result);
end;

{ ---- Autoformer ---- }

type
  TAutoEncoder = class(TModule)
  private
    FRoles: TRoles;
    FFirst, FSecond: TLinear;
  public
    constructor Create(const Options: TAutoformerOptions);
    function Forward(G: TGraph; X: TTensor; const Options:
      TAutoformerOptions): TTensor;
  end;

  TAutoDecoder = class(TModule)
  private
    FSelf, FCross: TRoles;
    FFirst, FSecond: TLinear;
    FProject: TConv1d;
  public
    constructor Create(const Options: TAutoformerOptions; Outputs: Integer);
    { Trend is what this layer adds to the trend }
    function Forward(G: TGraph; X, Memory: TTensor; const Options:
      TAutoformerOptions; out Trend: TTensor): TTensor;
  end;

function NewAutoformerOptions: TAutoformerOptions;
begin
  Result.Width := 128;
  Result.Heads := 4;
  Result.Inner := 32;
  Result.Encoders := 2;
  Result.Decoders := 1;
  Result.Average := 25;
  Result.Factor := 3.0;
  Result.Start := 0.5;
  Result.Dropout := 0.05;
  Result.Activation := ukGelu;
end;

{ The two linear layers of every transformer }
function Think(G: TGraph; X: TTensor; First, Second: TLinear; Activation:
  TUnaryKind; Dropout: Double): TTensor;
begin
  { out to the inner width, and back }
  Result := G.Dropout(G.Unary(First.Forward(G, X), Activation), Dropout);
  Result := G.Dropout(Second.Forward(G, Result), Dropout);
end;

constructor TAutoEncoder.Create(const Options: TAutoformerOptions);
begin
  inherited Create;
  FRoles := TRoles.Create(Options.Width, Options.Heads);
  Own('attention', FRoles);
  FFirst := TLinear.Create(Options.Width, Options.Inner, False);
  Own('conv1', FFirst);
  FSecond := TLinear.Create(Options.Inner, Options.Width, False);
  Own('conv2', FSecond);
end;

function TAutoEncoder.Forward(G: TGraph; X: TTensor; const Options:
  TAutoformerOptions): TTensor;
var
  Trend: TTensor;
begin
  { what is added is found by comparing the series with itself, moved in time
    }
  X := G.Add(X, G.Dropout(FRoles.Correlate(G, X, X, Options.Factor),
    Options.Dropout));
  { the trend is taken out after each part; the encoder does not need it }
  X := NeuralMixers.Decompose(G, X, Options.Average, Trend);
  Result := NeuralMixers.Decompose(G, G.Add(X, Think(G, X, FFirst, FSecond,
    Options.Activation, Options.Dropout)), Options.Average, Trend);
end;

constructor TAutoDecoder.Create(const Options: TAutoformerOptions;
  Outputs: Integer);
begin
  inherited Create;
  FSelf := TRoles.Create(Options.Width, Options.Heads);
  Own('self_attention', FSelf);
  FCross := TRoles.Create(Options.Width, Options.Heads);
  Own('cross_attention', FCross);
  FFirst := TLinear.Create(Options.Width, Options.Inner, False);
  Own('conv1', FFirst);
  FSecond := TLinear.Create(Options.Inner, Options.Width, False);
  Own('conv2', FSecond);
  FProject := TConv1d.Create(Options.Width, Outputs, 3, 1, 1, 1, 1, False,
    pdCircular);
  Own('projection', FProject);
end;

function TAutoDecoder.Forward(G: TGraph; X, Memory: TTensor; const Options:
  TAutoformerOptions; out Trend: TTensor): TTensor;
var
  Trends: array[0..2] of TTensor;
begin
  X := NeuralMixers.Decompose(G, G.Add(X, G.Dropout(FSelf.Correlate(G, X, X,
    { first the season of the decoder itself, then that of the encoder }
    Options.Factor), Options.Dropout)), Options.Average, Trends[0]);
  X := NeuralMixers.Decompose(G, G.Add(X, G.Dropout(FCross.Correlate(G, X,
    Memory, Options.Factor), Options.Dropout)), Options.Average, Trends[1]);
  Result := NeuralMixers.Decompose(G, G.Add(X, Think(G, X, FFirst, FSecond,
    Options.Activation, Options.Dropout)), Options.Average, Trends[2]);
  { all three trends are part of the forecast }
  Trend := G.Add(G.Add(Trends[0], Trends[1]), Trends[2]);
  { back to the numbers that the loss needs }
  Trend := G.Transpose(FProject.Forward(G, G.Transpose(Trend)));
end;

procedure CheckSingle(const Form: TSeriesShape; const Name: string);
begin
  if Form.Channels > 1 then
    raise ENeuralError.Create(Name + ': takes one series at a time');
end;

constructor TAutoformerForecaster.Create(Data: TSeriesData; ALoss: TLoss;
  const Options: TAutoformerOptions);  { entry point }
var
  Form: TSeriesShape;
  I: Integer;
begin
  inherited Create(Data, ALoss);
  Form := SeriesShape;
  CheckSingle(Form, 'TAutoformerForecaster');
  if Form.Past + Form.Static + Length(Form.Cards) > 0 then
    raise ENeuralError.Create('TAutoformerForecaster: takes only known ' +
      'features');
  FOptions := Options;
  { how much of the end of the past the decoder sees }
  FStart := Ceil(Form.Window * Options.Start);
  if (FStart < 1) or (FStart >= Form.Window) then
    raise ENeuralError.Create('TAutoformerForecaster: Start is a share of ' +
      'the window, below 1');
  { a small kernel turns the values into the width of the network }
  FEncodeValue := TConv1d.Create(1, Options.Width, 3, 1, 1, 1, 1, False,
    pdCircular);
  NeuralLayers.InitKaimingNormal(FEncodeValue.Weight);
  Own('enc_embedding.value_embedding.tokenConv', FEncodeValue);
  { only if there are known features }
  if Form.Known > 0 then
  begin
    FEncodeKnown := TLinear.Create(Form.Known, Options.Width, False);
    Own('enc_embedding.temporal_embedding.embed', FEncodeKnown);
  end;
  FDecodeValue := TConv1d.Create(1, Options.Width, 3, 1, 1, 1, 1, False,
    pdCircular);
  NeuralLayers.InitKaimingNormal(FDecodeValue.Weight);
  Own('dec_embedding.value_embedding.tokenConv', FDecodeValue);
  if Form.Known > 0 then
  begin
    FDecodeKnown := TLinear.Create(Form.Known, Options.Width, False);
    Own('dec_embedding.temporal_embedding.embed', FDecodeKnown);
  end;
  SetLength(FEncoders, Options.Encoders);
  for I := 0 to High(FEncoders) do
  begin
    FEncoders[I] := TAutoEncoder.Create(Options);
    Own('encoder.attn_layers.' + IntToStr(I), FEncoders[I]);
  end;
  FEncoderNorm := TLayerNorm.Create([Options.Width]);
  Own('encoder.norm.layernorm', FEncoderNorm);
  SetLength(FDecoders, Options.Decoders);
  for I := 0 to High(FDecoders) do
  begin
    FDecoders[I] := TAutoDecoder.Create(Options, Loss.Width);
    Own('decoder.layers.' + IntToStr(I), FDecoders[I]);
  end;
  FDecoderNorm := TLayerNorm.Create([Options.Width]);
  Own('decoder.norm.layernorm', FDecoderNorm);
  FOut := TLinear.Create(Options.Width, Loss.Width);
  Own('decoder.projection', FOut);
end;

function TAutoformerForecaster.Embed(G: TGraph; X, Known: TTensor;
  Value: TConv1d; Mark: TLinear): TTensor;
begin
  { the kernels run along the last axis, so the steps go there and back }
  Result := G.Transpose(Value.Forward(G, G.Transpose(X)));
  if Mark <> nil then
    Result := G.Add(Result, Mark.Forward(G, Known));
  Result := G.Dropout(Result, FOptions.Dropout);
end;

{ A layer normalization that leaves the season: less its mean over time }
function SeasonNorm(G: TGraph; X: TTensor; Norm: TLayerNorm): TTensor;
begin
  Result := Norm.Forward(G, X);
  Result := G.Sub(Result, G.Mean(Result, 1, True));
end;

function TAutoformerForecaster.Forward(G: TGraph; const Batch:
  TSeriesBatch): TTensor;
var
  X, Season, Trend, More, Memory, Known, Ahead: TTensor;
  Layer: TModule;
  W, H: Integer;
begin
  W := SeriesShape.Window;
  H := SeriesShape.Horizon;
  X := G.Unsqueeze(Batch.History, 2);
  Season := NeuralMixers.Decompose(G, X, FOptions.Average, Trend);
  { the decoder starts from the end of the past; what follows is empty for
    the season and the mean of the past for the trend }
  Trend := G.Concat([G.Slice(Trend, 1, W - FStart, FStart), G.Expand(G.Mean(
    X, 1, True), [Batch.Rows, H, 1])], 1);
  Season := G.Concat([G.Slice(Season, 1, W - FStart, FStart), G.Zeros([
    Batch.Rows, H, 1])], 1);
  Known := nil;
  Ahead := nil;
  if Batch.Known <> nil then
  begin
    { the encoder sees the past, the decoder its end and the horizon }
    Known := G.Slice(Batch.Known, 1, 0, W);
    Ahead := G.Slice(Batch.Known, 1, W - FStart, FStart + H);
  end;
  Memory := Embed(G, X, Known, FEncodeValue, FEncodeKnown);
  for Layer in FEncoders do
    Memory := TAutoEncoder(Layer).Forward(G, Memory, FOptions);
  Memory := SeasonNorm(G, Memory, FEncoderNorm);
  X := Embed(G, Season, Ahead, FDecodeValue, FDecodeKnown);
  for Layer in FDecoders do
  begin
    X := TAutoDecoder(Layer).Forward(G, X, Memory, FOptions, More);
    { the trend is collected layer by layer }
    Trend := G.Add(Trend, More);
  end;
  X := FOut.Forward(G, SeasonNorm(G, X, FDecoderNorm));
  { the start was only for orientation; the forecast lies behind it }
  Result := G.Slice(G.Add(X, Trend), 1, FStart, H);
  if Loss.Width = 1 then
    Result := G.Squeeze(Result, 2);
end;

{ ---- PatchTST ---- }

type
  { A table that is learnt: a number for each place and width }
  TPlaceTable = class(TModule)
  public
    Table: TTensor;
    constructor Create(Places, Width: Integer);
  end;

  TPatchLayer = class(TModule)
  private
    FQuery, FKey, FValue, FOut, FFirst, FSecond: TLinear;
    FNorm1, FNorm2: TBatchNorm1d;
  public
    constructor Create(const Options: TPatchOptions);
    { Scores are those of the layer before, or nil, then those of this one }
    function Forward(G: TGraph; X: TTensor; const Options: TPatchOptions;
      var Scores: TTensor): TTensor;
  end;

function NewPatchOptions: TPatchOptions;
begin
  Result.Patch := 16;
  Result.Stride := 8;
  Result.Width := 128;
  Result.Heads := 16;
  Result.Inner := 256;
  Result.Layers := 3;
  Result.Dropout := 0.2;
  Result.Activation := ukGelu;
  Result.ResidualAttention := True;
  Result.Reversible := True;
  Result.Affine := False;
  Result.FromLast := True;
end;

constructor TPlaceTable.Create(Places, Width: Integer);
begin
  inherited Create;
  Table := NewParameter('W_pos', [Places, Width]);
  NeuralLayers.InitUniform(Table, -0.02, 0.02);
end;

constructor TPatchLayer.Create(const Options: TPatchOptions);
begin
  inherited Create;
  FQuery := TLinear.Create(Options.Width, Options.Width);
  Own('self_attn.W_Q', FQuery);
  FKey := TLinear.Create(Options.Width, Options.Width);
  Own('self_attn.W_K', FKey);
  FValue := TLinear.Create(Options.Width, Options.Width);
  Own('self_attn.W_V', FValue);
  FOut := TLinear.Create(Options.Width, Options.Width);
  Own('self_attn.to_out.0', FOut);
  FNorm1 := TBatchNorm1d.Create(Options.Width);
  Own('norm_attn.1', FNorm1);
  FFirst := TLinear.Create(Options.Width, Options.Inner);
  Own('ff.0', FFirst);
  FSecond := TLinear.Create(Options.Inner, Options.Width);
  Own('ff.3', FSecond);
  FNorm2 := TBatchNorm1d.Create(Options.Width);
  Own('norm_ffn.1', FNorm2);
end;

function TPatchLayer.Forward(G: TGraph; X: TTensor; const Options:
  TPatchOptions; var Scores: TTensor): TTensor;
var
  Y, Now: TTensor;

  function Norm(Layer: TBatchNorm1d; A: TTensor): TTensor;
  begin
    { the channels are axis 1 for the batch normalisation }
    Result := G.Transpose(Layer.Forward(G, G.Transpose(A)));
  end;

begin
  { the scores of the attention, not yet as shares }
  Now := G.Scale(G.MatMul(InHeads(G, FQuery.Forward(G, X), Options.Heads),
    G.Transpose(InHeads(G, FKey.Forward(G, X), Options.Heads))), 1.0 / Sqrt(
    Options.Width div Options.Heads));
  { each layer adds to the scores of the one before }
  if Options.ResidualAttention then
  begin
    if Scores <> nil then
      Now := G.Add(Now, Scores);
    Scores := Now;
  end;
  { now as shares, applied to the values }
  Y := FOut.Forward(G, FromHeads(G, G.MatMul(G.Softmax(Now), InHeads(G,
    FValue.Forward(G, X), Options.Heads))));
  { dropout once in the attention and once behind it, as in the original }
  Y := G.Dropout(G.Dropout(Y, Options.Dropout), Options.Dropout);
  X := Norm(FNorm1, G.Add(X, Y));
  Y := G.Dropout(G.Unary(FFirst.Forward(G, X), Options.Activation),
    Options.Dropout);
  Y := G.Dropout(FSecond.Forward(G, Y), Options.Dropout);
  Result := Norm(FNorm2, G.Add(X, Y));
end;

constructor TPatchForecaster.Create(Data: TSeriesData; ALoss: TLoss;
  const Options: TPatchOptions);  { entry point }
var
  Form: TSeriesShape;
  Places: TPlaceTable;
  I: Integer;
begin
  inherited Create(Data, ALoss);
  Form := SeriesShape;
  CheckSingle(Form, 'TPatchForecaster');
  if Form.Past + Form.Known + Form.Static + Length(Form.Cards) > 0 then
    raise ENeuralError.Create('TPatchForecaster: takes no features');
  if (Options.Patch < 1) or (Options.Stride < 1) or (Options.Heads < 1) or
    (Options.Width mod Options.Heads <> 0) then
    raise ENeuralError.Create('TPatchForecaster: a setting is out of range');
  { a distribution cannot be moved back by the mean and the spread }
  if Options.Reversible and (Loss is TDistributionLoss) then
    raise ENeuralError.Create('TPatchForecaster: Reversible does not fit a ' +
      'distribution');
  FOptions := Options;
  { a patch cannot be longer than the window with its extension }
  FOptions.Patch := Math.Min(Options.Patch, Form.Window + Options.Stride);
  { the last value is repeated for one more patch }
  { the number of patches, the extra one included }
  FPatches := (Form.Window - FOptions.Patch) div Options.Stride + 2;
  if FOptions.Patch > Form.Window then
    FPatches := 1;
  if Options.Reversible then
  begin
    { a factor and a shift that are learnt, or none }
    if Options.Affine then
      FNorm := TReversibleNorm.Create([1], Options.FromLast)
    else
      FNorm := TReversibleNorm.Create([], Options.FromLast);
    Own('model.revin_layer', FNorm);
  end;
  Places := TPlaceTable.Create(FPatches, Options.Width);
  Own('model.backbone', Places);
  FPlaces := Places.Table;
  FProject := TLinear.Create(FOptions.Patch, Options.Width);
  Own('model.backbone.W_P', FProject);
  SetLength(FLayers, Options.Layers);
  for I := 0 to High(FLayers) do
  begin
    FLayers[I] := TPatchLayer.Create(FOptions);
    Own('model.backbone.encoder.layers.' + IntToStr(I), FLayers[I]);
  end;
  FHead := TLinear.Create(Options.Width * FPatches, Form.Horizon *
    Loss.Width);
  Own('model.head.linear', FHead);
end;

function TPatchForecaster.Forward(G: TGraph; const Batch: TSeriesBatch):
  TTensor;
var
  X, Scores: TTensor;
  Places: TIntArray;
  Layer: TModule;
  I: Integer;
begin
  X := Batch.History;
  if FNorm <> nil then
    X := G.Squeeze(FNorm.Normalize(G, G.Unsqueeze(X, 2)), 2);
  Places := nil;
  SetLength(Places, FPatches * FOptions.Patch);
  for I := 0 to High(Places) do
    { the places of each patch; beyond the end the last value is repeated }
    Places[I] := Math.Min(SeriesShape.Window - 1, I div FOptions.Patch *
      FOptions.Stride + I mod FOptions.Patch);
  X := G.Reshape(G.Select(X, 1, Places), [Batch.Rows, FPatches,
    FOptions.Patch]);
  { the numbers of a patch become one token, and its place is added }
  X := G.Dropout(G.Add(FProject.Forward(G, X), FPlaces), FOptions.Dropout);
  Scores := nil;
  for Layer in FLayers do
    X := TPatchLayer(Layer).Forward(G, X, FOptions, Scores);
  { the head takes the numbers of a place side by side }
  X := FHead.Forward(G, G.Reshape(G.Transpose(X), [Batch.Rows, -1]));
  if FNorm <> nil then
    X := G.Squeeze(FNorm.Denormalize(G, G.Unsqueeze(X, 2)), 2);
  Result := Shaped(G, X);
end;

{ ---- iTransformer ---- }

type
  TInvertedLayer = class(TModule)
  private
    FRoles: TRoles;
    FFirst, FSecond: TLinear;
    FNorm1, FNorm2: TLayerNorm;
  public
    constructor Create(const Options: TInvertedOptions);
    function Forward(G: TGraph; X: TTensor; Dropout: Double): TTensor;
  end;

function NewInvertedOptions: TInvertedOptions;
begin
  Result.Width := 512;
  Result.Heads := 8;
  Result.Inner := 2048;
  Result.Layers := 2;
  Result.Dropout := 0.1;
  Result.Normalize := True;
end;

constructor TInvertedLayer.Create(const Options: TInvertedOptions);
begin
  inherited Create;
  FRoles := TRoles.Create(Options.Width, Options.Heads);
  Own('attention', FRoles);
  FFirst := TLinear.Create(Options.Width, Options.Inner);
  Own('conv1', FFirst);
  FSecond := TLinear.Create(Options.Inner, Options.Width);
  Own('conv2', FSecond);
  FNorm1 := TLayerNorm.Create([Options.Width]);
  Own('norm1', FNorm1);
  FNorm2 := TLayerNorm.Create([Options.Width]);
  Own('norm2', FNorm2);
end;

function TInvertedLayer.Forward(G: TGraph; X: TTensor; Dropout: Double):
  TTensor;
begin
  { the series look at each other, as each token is a whole series }
  X := FNorm1.Forward(G, G.Add(X, G.Dropout(FRoles.Attend(G, X, X, Dropout),
    Dropout)));
  Result := FNorm2.Forward(G, G.Add(X, Think(G, X, FFirst, FSecond, ukGelu,
    Dropout)));
end;

constructor TInvertedForecaster.Create(Data: TSeriesData; ALoss: TLoss;
  const Options: TInvertedOptions);  { entry point }
var
  Form: TSeriesShape;
  I: Integer;
begin
  inherited Create(Data, ALoss);
  Form := SeriesShape;
  { without other series there would be nothing to compare }
  if not Data.Together then
    raise ENeuralError.Create('TInvertedForecaster: the data has to take ' +
      'its series together');
  if Form.Past + Form.Static + Length(Form.Cards) > 0 then
    raise ENeuralError.Create('TInvertedForecaster: takes only known ' +
      'features');
  if Options.Normalize and (Loss is TDistributionLoss) then
    raise ENeuralError.Create('TInvertedForecaster: Normalize does not fit ' +
      'a distribution');
  FOptions := Options;
  { the whole past of a series goes into its token }
  FValue := TLinear.Create(Form.Window, Options.Width);
  Own('enc_embedding.value_embedding', FValue);
  if Form.Known > 0 then
  begin
    FKnown := TLinear.Create(Form.Window + Form.Horizon, Options.Width);
    Own('futr_embedding', FKnown);
  end;
  SetLength(FLayers, Options.Layers);
  for I := 0 to High(FLayers) do
  begin
    FLayers[I] := TInvertedLayer.Create(Options);
    Own('encoder.attn_layers.' + IntToStr(I), FLayers[I]);
  end;
  FNorm := TLayerNorm.Create([Options.Width]);
  Own('encoder.norm', FNorm);
  FOut := TLinear.Create(Options.Width, Form.Horizon * Loss.Width);
  Own('projector', FOut);
end;

function TInvertedForecaster.Forward(G: TGraph; const Batch: TSeriesBatch):
  TTensor;
var
  X, Mean, Spread, Tokens: TTensor;
  Form: TSeriesShape;
  Layer: TModule;
begin
  Form := SeriesShape;
  X := Batch.History;
  { each window is normalised by itself }
  Mean := G.Mean(X, 1, True);
  { a little is added, so that a constant series causes no division by 0 }
  Spread := G.Sqrt(G.Scale(G.Variance(X, 1, True, False), 1.0, 1e-5));
  if FOptions.Normalize then
    X := G.Divide(G.Sub(X, Mean), Spread);
  { one token for each series }
  X := G.Dropout(FValue.Forward(G, G.Transpose(X)), FOptions.Dropout);
  if FKnown <> nil then
  begin
    { [batch, steps, series, features]: all features of the first series,
      then those of the next one }
    Tokens := G.Transpose(G.Reshape(Batch.Known, [Batch.Rows, Form.Window +
      Form.Horizon, -1]));
    X := G.Concat([X, G.Dropout(FKnown.Forward(G, Tokens),
      FOptions.Dropout)], 1);
  end;
  { the tokens of known features take part like those of series }
  for Layer in FLayers do
    X := TInvertedLayer(Layer).Forward(G, X, FOptions.Dropout);
  X := FOut.Forward(G, FNorm.Forward(G, X));
  { [batch, horizon * numbers, series] }
  { the tokens of the features are dropped at the end }
  X := G.Transpose(G.Slice(X, 1, 0, Form.Channels));
  if FOptions.Normalize then
    { back to the scale of the window }
    X := G.Add(G.Mul(X, Spread), Mean);
  if Loss.Width = 1 then
    Result := X
  else
    { the numbers of the loss belong at the end }
    Result := G.Transpose(G.Reshape(X, [Batch.Rows, Form.Horizon,
      Loss.Width, Form.Channels]));
end;

end.
