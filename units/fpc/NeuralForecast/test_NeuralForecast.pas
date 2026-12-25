program test_NeuralForecast;

{ Tests for the NeuralForecast units. Goldens come from
  src/neuralforecast_goldens.py, which is described there. Exits 1 if a check
  fails. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, PyTypes, TestKit, Json, NeuralNets, NeuralLayers,
  NeuralRecurrent, NeuralTraining, NeuralSeries, NeuralBeats, NeuralMixers,
  NeuralFormers, NeuralFusion;

{$I neuralforecast_goldens.inc}

type
  TFeature = (ftPast, ftKnown, ftStatic);
  TFeatures = set of TFeature;

const
  cAll = [ftPast, ftKnown, ftStatic];

var
  G: TGraph;
  Point, Quantiles: TLoss;

{ ---- Goldens ---- }

{ The generator of the Python script }
function Series(Count: Integer; Seed: Int64): TDoubleArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
  begin
    Seed := (Seed * 1103515245 + 12345) mod 2147483648;
    Result[I] := ((Seed shr 16) mod 2048 - 1024) / 1024;
  end;
end;

function Dot(const A, B: TDoubleArray): Double;
var
  I: Integer;
begin
  Result := 0.0;
  for I := 0 to High(A) do
    Result := Result + A[I] * B[I];
end;

{ The data of batch in the Python script }
function Panel(Channels: Integer; Features: TFeatures): TSeriesData;
var
  S, I: Integer;
  V: TDoubleArray;
begin
  Result := TSeriesData.Create(8, 3, Channels > 1);
  Result.Scaling := wsStandard;
  for S := 0 to Math.Max(Channels, 2) - 1 do
  begin
    V := Series(20, 41 + S);
    for I := 0 to High(V) do
      V[I] := V[I] * 10 + 30;
    Result.AddSeries(V);
    if ftPast in Features then
      Result.AddPast(S, Series(20, 51 + S));
    if ftKnown in Features then
    begin
      Result.AddKnown(S, Series(20, 61 + S));
      Result.AddKnown(S, Series(20, 71 + S));
    end;
    if ftStatic in Features then
      if Channels > 1 then
        Result.SetStatic(S, [S + 0.5, S / 2 - 0.25])
      else
        Result.SetStatic(S, [S + 0.5, S - 0.25]);
  end;
end;

{ Names and shapes of the weights, the forecast, and a digest of all
  gradients. Frees the network and the data. The original has the functions
  of N-BEATS in single precision, hence its Tolerance. }
procedure Run(const Name: string; Data: TSeriesData; Net: TForecaster;
  Training: Boolean = True; Tolerance: Double = 1e-9);
var
  Weights: TTensors;
  Names: TStringArray;
  Chosen: TSeriesWindows;
  Expected, Seen: TDoubleArray;
  Y: TTensor;
  V: TJsonValue;
  Text: string;
  Away: Double;
  I, Which: Integer;
begin
  Which := High(NfNames);
  while (Which >= 0) and (NfNames[Which] <> Name) do
    Dec(Which);
  if Which < 0 then
  begin
    TestKit.Check(False, 'no golden ' + Name);
    Exit;
  end;
  Weights := Net.Parameters;
  Names := Net.ParameterNames;
  Text := '';
  for I := 0 to High(Names) do
  begin
    if I > 0 then
      Text := Text + ';';
    Text := Text + Names[I] + ' ' + Weights[I].ShapeText;
    Weights[I].Data := Series(Weights[I].Size, 100 + I);
  end;
  for Y in Weights do
    for I := 0 to Y.Size - 1 do
      Y.Data[I] := Y.Data[I] / 2;
  TestKit.CheckStr(NfWeights[Which], Text, Name + ': weights');
  Chosen := nil;
  SetLength(Chosen, 2);
  Chosen[0].Series := 0;
  Chosen[0].Start := 1;
  Chosen[1].Series := Ord(not Data.Together);
  Chosen[1].Start := 5;
  G.Training := Training;
  Y := Net.Forward(G, Data.Batch(G, Chosen));
  G.Backward(G.Sum(G.Mul(Y, G.Input(Series(Y.Size, 900), Y.Shape))));
  Seen := Copy(Y.Data);
  for I := 0 to High(Weights) do
  begin
    Weights[I].WantGrad;
    Seen := Concat(Seen, TDoubleArray.Create(Dot(Weights[I].Grad, Series(
      Weights[I].Size, 700 + I))));
  end;
  G.Clear;
  V := Json.JsonParse(NfExpected[Which]);
  Expected := nil;
  SetLength(Expected, Length(V.Items));
  for I := 0 to High(Expected) do
    Expected[I] := V.Items[I].NumberValue;
  TestKit.CheckInt(Length(Expected), Length(Seen), Name + ': length');
  if Length(Expected) = Length(Seen) then
  begin
    Away := 0.0;
    for I := 0 to High(Expected) do
      Away := Math.Max(Away, Abs(Expected[I] - Seen[I]) / Math.Max(1.0,
        Abs(Expected[I])));
    TestKit.Check(Away <= Tolerance, Format('%s: away by %.3g', [Name, Away]));
  end;
  Net.Free;
  Data.Free;
end;

{ ---- N-BEATS and N-HiTS ---- }

procedure TestBeats;
var
  Data: TSeriesData;
  Beats: TBeatsOptions;
  Hits: THitsOptions;
  M: TTensor;
begin
  Beats := NeuralBeats.NewBeatsOptions;
  Beats.Width := 5;
  Beats.Layers := 2;
  Beats.Blocks := 2;
  Data := Panel(1, []);
  Run('nbeats', Data, TBeatsForecaster.Create(Data, Point, Beats), True,
    1e-7);
  Beats.Blocks := 1;
  Beats.Degree := 3;
  Beats.Legendre := True;
  Beats.Activation := ukTanh;
  Data := Panel(1, []);
  Run('nbeats legendre', Data, TBeatsForecaster.Create(Data, Quantiles,
    Beats), True,
    1e-7);
  Beats.Degree := 2;
  Beats.Legendre := False;
  Beats.Activation := ukRelu;
  Beats.Stacks[1] := stExogenous;
  Beats.Stacks[2] := stTrend;
  Data := Panel(1, cAll);
  Run('nbeatsx', Data, TBeatsForecaster.Create(Data, Point, Beats), True,
    1e-7);

  Hits := NeuralBeats.NewHitsOptions;
  Hits.Width := 5;
  Hits.Layers := 2;
  Hits.Pool := TIntArray.Create(3, 1, 1);
  Hits.Every := TIntArray.Create(2, 1, 1);
  Data := Panel(1, []);
  Run('nhits', Data, THitsForecaster.Create(Data, Point, Hits));
  Hits.AveragePool := True;
  Hits.Interpolation := ipNearest;
  Data := Panel(1, cAll);
  Run('nhits features', Data, THitsForecaster.Create(Data, Quantiles, Hits));
  Hits.AveragePool := False;
  Hits.Interpolation := ipCubic;
  Hits.Pool := TIntArray.Create(2);
  Hits.Every := TIntArray.Create(1);
  Hits.Layers := 1;
  Data := Panel(1, []);
  Run('nhits cubic', Data, THitsForecaster.Create(Data, Point, Hits));

  { interpolate([1, 2, 4], size=6, mode='linear'), and each column of a
    cubic one adds up to 1 }
  M := NeuralBeats.InterpolationMatrix(3, 6, ipLinear);
  TestKit.CheckNear(1.25, M.Data[1] + 2 * M.Data[7] + 4 * M.Data[13],
    'between the first two', 1e-15);
  TestKit.CheckNear(4.0, M.Data[5] + 2 * M.Data[11] + 4 * M.Data[17],
    'at the end', 1e-15);
  M.Free;
  M := NeuralBeats.InterpolationMatrix(3, 7, ipCubic);
  TestKit.CheckNear(1.0, M.Data[2] + M.Data[9] + M.Data[16], 'cubic',
    1e-14);
  M.Free;
end;

{ ---- Linear networks and mixers ---- }

procedure TestMixers;
var
  Data: TSeriesData;
  Tide: TTideOptions;
  Mixer: TMixerOptions;
begin
  Data := Panel(1, []);
  Run('dlinear', Data, TLinearForecaster.Create(Data, Point, lkTrend, 5));
  Data := Panel(1, []);
  Run('dlinear quantiles', Data, TLinearForecaster.Create(Data, Quantiles,
    lkTrend, 3));
  Data := Panel(1, []);
  Run('nlinear', Data, TLinearForecaster.Create(Data, Point, lkLast));

  Tide := NeuralMixers.NewTideOptions;
  Tide.Hidden := 5;
  Tide.StepWidth := 4;
  Tide.StepHidden := 3;
  Tide.FeatureWidth := 2;
  Tide.Dropout := 0.0;
  Tide.LayerNorm := False;
  Data := Panel(1, []);
  Run('tide', Data, TTideForecaster.Create(Data, Point, Tide));
  Tide.LayerNorm := True;
  Tide.Encoders := 2;
  Tide.Decoders := 2;
  Data := Panel(1, cAll);
  Run('tide features', Data, TTideForecaster.Create(Data, Quantiles, Tide));

  Mixer := NeuralMixers.NewMixerOptions;
  Mixer.Width := 4;
  Data := Panel(3, []);
  Run('tsmixer', Data, TMixerForecaster.Create(Data, Point, Mixer, False));
  Data := Panel(3, cAll);
  Run('tsmixerx', Data, TMixerForecaster.Create(Data, Point, Mixer, True));
  Mixer.Reversible := False;
  Data := Panel(3, []);
  Run('tsmixer eval', Data, TMixerForecaster.Create(Data, Quantiles, Mixer,
    False), False);
  Data := Panel(3, []);
  Run('tsmixerx bare', Data, TMixerForecaster.Create(Data, Quantiles, Mixer,
    True));
end;

{ ---- Transformers ---- }

procedure TestFormers;
var
  Data: TSeriesData;
  Auto: TAutoformerOptions;
  Patch: TPatchOptions;
  Inverted: TInvertedOptions;
begin
  Auto := NeuralFormers.NewAutoformerOptions;
  Auto.Width := 6;
  Auto.Heads := 2;
  Auto.Inner := 5;
  Auto.Dropout := 0.0;
  Auto.Average := 3;
  Auto.Factor := 1.0;
  Auto.Start := 0.6;
  Data := Panel(1, []);
  Run('autoformer', Data, TAutoformerForecaster.Create(Data, Point, Auto));
  Auto.Factor := 2.0;
  Auto.Start := 0.3;
  Auto.Decoders := 2;
  Auto.Activation := ukRelu;
  Data := Panel(1, [ftKnown]);
  Run('autoformer eval', Data, TAutoformerForecaster.Create(Data, Quantiles,
    Auto), False);

  Patch := NeuralFormers.NewPatchOptions;
  Patch.Layers := 2;
  Patch.Heads := 2;
  Patch.Width := 6;
  Patch.Inner := 5;
  Patch.Dropout := 0.0;
  Patch.Patch := 4;
  Patch.Stride := 2;
  Data := Panel(1, []);
  Run('patchtst', Data, TPatchForecaster.Create(Data, Point, Patch));
  Patch.Patch := 3;
  Patch.Stride := 3;
  Patch.Affine := True;
  Patch.FromLast := False;
  Patch.ResidualAttention := False;
  Data := Panel(1, []);
  Run('patchtst affine', Data, TPatchForecaster.Create(Data, Quantiles,
    Patch), False);

  Inverted := NeuralFormers.NewInvertedOptions;
  Inverted.Width := 6;
  Inverted.Heads := 2;
  Inverted.Inner := 5;
  Inverted.Dropout := 0.0;
  Data := Panel(3, []);
  Run('itransformer', Data, TInvertedForecaster.Create(Data, Point,
    Inverted));
  Inverted.Normalize := False;
  Data := Panel(3, [ftKnown]);
  Run('itransformer known', Data, TInvertedForecaster.Create(Data,
    Quantiles, Inverted));
end;

procedure TestFusion;
var
  Data: TSeriesData;
  Options: TFusionOptions;
begin
  Options := NeuralFusion.NewFusionOptions;
  Options.Width := 4;
  Options.Heads := 2;
  Options.Dropout := 0.0;
  Data := Panel(1, []);
  Run('tft', Data, TFusionForecaster.Create(Data, Point, Options));
  Options.Layers := 2;
  Data := Panel(1, cAll);
  Run('tft features', Data, TFusionForecaster.Create(Data, Quantiles,
    Options));
  Options.Layers := 1;
  Options.Kind := rkGru;
  Data := Panel(1, [ftStatic]);
  Run('tft gru', Data, TFusionForecaster.Create(Data, Point, Options));
end;

{ ---- Learning ---- }

{ The value follows a known feature that a wave does not explain: a network
  that is given it does well, and the fusion transformer names it }
procedure TestLearning;
var
  Data: TSeriesData;
  Fitting: TFitOptions;
  Net: TForecaster;
  Beats: TBeatsOptions;
  Fusion: TFusionOptions;
  Mixer: TMixerOptions;
  Inverted: TInvertedOptions;
  Report: TFusionReport;
  Rows, Truth: TDoubleRows;
  Train, Test: TSeriesWindows;
  Switch, Noise, V: TDoubleArray;
  S, I, B, Pass: Integer;
  Away: Double;

  procedure Learn(const Name: string; Limit: Double);
  var
    B, I: Integer;
  begin
    NeuralSeries.Fit(Net, Data, Train, Test, Fitting);
    Rows := NeuralSeries.ForecastPoints(Net, Data, Test);
    Away := 0.0;
    for B := 0 to High(Rows) do
      for I := 0 to High(Rows[B]) do
        Away := Away + Abs(Rows[B][I] - Truth[B][I]) / Length(Rows) /
          Length(Rows[B]);
    TestKit.Check(Away < Limit, Format('%s learns: away by %.2f', [Name,
      Away]));
  end;

begin
  Fitting := NeuralSeries.NewFitOptions;
  Fitting.LearningRate := 0.01;
  Fitting.Epochs := 15;
  for Pass := 0 to 1 do
  begin
    { one by one with the feature; together without }
    Data := TSeriesData.Create(12, 4, Pass = 1);
    Data.Scaling := wsStandard;
    for S := 0 to 1 do
    begin
      Switch := Series(90, 3 + S);
      Noise := Series(90, 13 + S);
      V := nil;
      SetLength(V, 86);
      for I := 0 to High(Switch) do
        Switch[I] := Ord(Switch[I] > 0.3);
      for I := 0 to High(V) do
      begin
        V[I] := 50 + 4 * Sin(Pi * (I + 2 * S) / 6) + Noise[I] / 4;
        if Pass = 0 then
          V[I] := V[I] + 6 * Switch[I];
      end;
      Data.AddSeries(V);
      if Pass = 0 then
      begin
        Data.AddKnown(S, Switch);
        Data.AddKnown(S, Noise);
      end;
    end;
    Train := Data.Windows(16);
    Test := Data.Windows(16, True);
    Truth := NeuralSeries.Targets(Data, Test);
    NeuralLayers.ManualSeed(5);
    if Pass = 0 then
    begin
      Beats := NeuralBeats.NewBeatsOptions;
      Beats.Width := 32;
      Net := TBeatsForecaster.Create(Data, Point, Beats);
      Learn('N-BEATSx', 1.6);
      { the parts add up to the forecast }
      Rows := NeuralSeries.ForecastPoints(Net, Data, Test);
      G.Training := False;
      Net.Forward(G, Data.Batch(G, Test));
      Away := 0.0;
      for B := 0 to High(TBeatsForecaster(Net).Parts) do
        Away := Away + TBeatsForecaster(Net).Parts[B].Data[0];
      G.Clear;
      V := Data.Batch(G, Test).Centre;
      TestKit.CheckNear(Rows[0][0], Away * Data.Batch(G, Test).Spread[0] +
        V[0], 'the parts of the forecast', 1e-9);
      G.Clear;
      Net.Free;
      Fusion := NeuralFusion.NewFusionOptions;
      Fusion.Width := 8;
      Fusion.Heads := 2;
      Fusion.Dropout := 0.0;
      Net := TFusionForecaster.Create(Data, Point, Fusion);
      Learn('TFT', 1.6);
      Report := TFusionForecaster(Net).Explain(Data, Test);
      TestKit.CheckInt(3, Length(Report.Past), 'features of the past');
      TestKit.CheckNear(1.0, Report.Known[0] + Report.Known[1],
        'weights of the features', 1e-9);
      TestKit.Check(Report.Known[0] > Report.Known[1], 'the feature that ' +
        'matters weighs more');
      TestKit.CheckNear(1.0, Sum(Report.Attention[3]), 'weights of the ' +
        'steps', 1e-9);
      TestKit.CheckNear(0.0, Report.Attention[0][13], 'no look ahead', 0.0);
    end
    else
    begin
      Mixer := NeuralMixers.NewMixerOptions;
      Mixer.Width := 8;
      Net := TMixerForecaster.Create(Data, Point, Mixer, False);
      Learn('TSMixer', 1.0);
      Net.Free;
      Inverted := NeuralFormers.NewInvertedOptions;
      Inverted.Width := 16;
      Inverted.Heads := 2;
      Inverted.Inner := 16;
      Inverted.Layers := 1;
      Net := TInvertedForecaster.Create(Data, Quantiles, Inverted);
      Learn('iTransformer', 1.0);
      TestKit.CheckInt(8, Length(NeuralSeries.ForecastQuantile(Net, Data,
        Data.LastWindows, 0.9)[0]), 'both series past the end');
    end;
    Net.Free;
    Data.Free;
  end;
end;

procedure TestRefusals;
var
  Data: TSeriesData;
  Net: TForecaster;
  Failed: Integer;
begin
  Failed := 0;
  Net := nil;
  Data := Panel(1, []);
  try
    Net := TMixerForecaster.Create(Data, Point, NeuralMixers.
      NewMixerOptions, False);
  except
    on ENeuralError do
      Inc(Failed);
  end;
  Net.Free;
  Net := nil;
  Data.Free;
  Data := Panel(1, [ftPast]);
  try
    Net := TPatchForecaster.Create(Data, Point, NeuralFormers.
      NewPatchOptions);
  except
    on ENeuralError do
      Inc(Failed);
  end;
  Net.Free;
  Data.Free;
  TestKit.CheckInt(2, Failed, 'data that does not fit the network');
end;

begin
  G := TGraph.Create;
  Point := TPointLoss.Create(plMae);
  Quantiles := TQuantileLoss.Create([0.1, 0.5, 0.9]);
  try
    TestBeats;
    TestMixers;
    TestFormers;
    TestFusion;
    TestLearning;
    TestRefusals;
  finally
    Quantiles.Free;
    Point.Free;
    G.Free;
  end;
  if TestKit.TestFinish > 0 then
    Halt(1);
end.
