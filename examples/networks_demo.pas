program networks_demo;

{ Neural networks that forecast (the NeuralNets and NeuralForecast units), as
  chapters 13 to 17 of "Modern Time Series Forecasting with Python" go about
  it: one network learns daily sales in six shops at once. Its forecasts are
  compared with those of the same weekday a week before, a network of our own
  tells how sure it is, and the Temporal Fusion Transformer tells what it
  looks at. Networks end a little differently on every processor, so only
  the comparisons are printed. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, PyTypes, NumpyRandom, NeuralNets, NeuralLayers,
  NeuralRecurrent, NeuralTraining, NeuralSeries, NeuralBeats, NeuralMixers,
  NeuralFormers, NeuralFusion;

const
  { so many shops and days; the past that a network sees, and the days it
    forecasts }
  cShops = 6;
  cDays = 140;
  cWindow = 21;
  cAhead = 7;
  cTestDays = 28;

type
  { D-NonLinear of chapter 17: D-Linear with a third, curved part and
    dropout. A network of one's own is a descendant of TForecaster. }
  TCurvedForecaster = class(TForecaster)
  private
    FTrend, FSeason, FCurve: TSequential;
  public
    constructor Create(Data: TSeriesData; ALoss: TLoss; Dropout: Double);
    function Forward(G: TGraph; const Batch: TSeriesBatch): TTensor;
      override;
  end;

{ three small networks, each for its own part of the series }
constructor TCurvedForecaster.Create(Data: TSeriesData; ALoss: TLoss;
  Dropout: Double);
begin
  inherited Create(Data, ALoss);
  { one weight for each day of the past and each day to forecast }
  FTrend := TSequential.Create([TDropout.Create(Dropout), TLinear.Create(
    Data.Window, Data.Horizon)]);
  { Own tells the base class about them, so that their weights are trained and
    freed }
  Own('linear_trend', FTrend);
  FSeason := TSequential.Create([TDropout.Create(Dropout), TLinear.Create(
    Data.Window, Data.Horizon)]);
  Own('seasonality', FSeason);
  { the same with a layer in between that can bend }
  FCurve := TSequential.Create([TDropout.Create(Dropout), TLinear.Create(
    Data.Window, 32), TActivation.Create(ukRelu), TDropout.Create(Dropout),
    TLinear.Create(32, Data.Horizon)]);
  Own('non_linear_block', FCurve);
end;

{ G records what is computed, for the gradients }
function TCurvedForecaster.Forward(G: TGraph; const Batch: TSeriesBatch):
  TTensor;
var
  Trend, Season: TTensor;
begin
  { the mean of seven days is the trend, the rest is the season }
  Season := NeuralMixers.Decompose(G, G.Unsqueeze(Batch.History, 2), 7,
    Trend);
  { the third part sees the history as it is }
  Result := G.Add(G.Add(FTrend.Forward(G, G.Squeeze(Trend, 2)),
    FSeason.Forward(G, G.Squeeze(Season, 2))), FCurve.Forward(G,
    Batch.History));
end;

{ which days have a discount; the same in all shops }
var
  Discount: TDoubleArray;

{ Two kinds of shops with weeks of their own, a trend, noise, and days with
  a discount that sell more; in quarters, so that every processor starts
  from the same numbers }
function MakeShops: TSeriesData;
const
  cWeeks: array[0..1, 0..6] of Double = ((-4, -3, -1, 0, 4, 8, -4),
    (3, 2, 2, 1, 0, -4, -4));
var
  R: TNumpyRandom;
  Values: TDoubleArray;
  Shop, Day: Integer;
begin
  NumpyRandom.Seed(R, 8);
  { longer than the sales: the days to forecast are known as well }
  Discount := nil;
  SetLength(Discount, cDays + cAhead);
  for Day := 0 to High(Discount) do
    { about one day in eight }
    Discount[Day] := Ord(NumpyRandom.RandInt(R, 0, 8) = 0);
  Result := TSeriesData.Create(cWindow, cAhead);
  { each window is brought to the same size, so that small and large shops
    look alike }
  Result.Scaling := wsStandard;
  Values := nil;
  SetLength(Values, cDays);
  { every second shop has the other kind of week }
  for Shop := 0 to cShops - 1 do
  begin
    for Day := 0 to cDays - 1 do
      Values[Day] := 40 + 10 * Shop + 0.0625 * Day + cWeeks[Shop mod 2][Day
        mod 7] + 6 * Discount[Day] + Round(4 * NumpyRandom.Normal(R, 0, 1.5))
        / 4;
    Result.AddSeries(Values);
    { what is known in advance, and the kind of shop }
    Result.AddKnown(Shop, Discount);
    Result.SetCodes(Shop, [Shop mod 2]);
  end;
end;

{ The same shops without features, for networks that take none; Together
  makes them the channels of one series }
function WithoutFeatures(From: TSeriesData; Together: Boolean): TSeriesData;
var
  Rows: TDoubleRows;
  Window: TSeriesWindows;
  Values: TDoubleArray;
  Shop, Day: Integer;
begin
  Result := TSeriesData.Create(cWindow, cAhead, Together);
  Result.Scaling := wsStandard;
  for Shop := 0 to From.SeriesCount - 1 do
  begin
    { all targets one after the other give the days after the first window }
    Window := nil;
    { windows that follow each other without a gap }
    SetLength(Window, (cDays - cWindow) div cAhead);
    for Day := 0 to High(Window) do
    begin
      Window[Day].Series := Shop;
      Window[Day].Start := Day * cAhead;
    end;
    Rows := NeuralSeries.Targets(From, Window);
    Values := nil;
    for Day := 0 to High(Rows) do
      Values := Concat(Values, Rows[Day]);
    Result.AddSeries(Values);
  end;
end;

{ the mean absolute error over all windows }
function MeanError(const Rows, Truth: TDoubleRows): Double;
var
  B, I: Integer;
begin
  Result := 0.0;
  for B := 0 to High(Rows) do
    for I := 0 to High(Rows[B]) do
      Result := Result + Abs(Rows[B][I] - Truth[B][I]) / Length(Rows) /
        Length(Rows[B]);
end;

{ what any network has to beat }
{ The mean error of "as a week before" }
function NaiveError(Data: TSeriesData): Double;
var
  Test, Before: TSeriesWindows;
  I: Integer;
begin
  Test := Data.Windows(cTestDays, True);
  Before := Copy(Test);
  { the targets that lie seven days earlier }
  for I := 0 to High(Before) do
    Dec(Before[I].Start, 7);
  Result := MeanError(NeuralSeries.Targets(Data, Before),
    NeuralSeries.Targets(Data, Test));
end;

{ Trains the network and tells whether it is better by a tenth or more }
procedure Compare(const Name: string; Net: TForecaster; Data: TSeriesData;
  Epochs: Integer; BatchSize: Integer = 32);
var
  Options: TFitOptions;
  Test: TSeriesWindows;
  Error: Double;
begin
  { the options that all networks here share }
  Options := NeuralSeries.NewFitOptions;
  Options.LearningRate := 0.01;
  Options.Epochs := Epochs;
  Options.BatchSize := BatchSize;
  { the windows of the last four weeks are for the test }
  Test := Data.Windows(cTestDays, True);
  { trains on the windows before, with the others to check on }
  NeuralSeries.Fit(Net, Data, Data.Windows(cTestDays), Test, Options);
  Error := MeanError(NeuralSeries.ForecastPoints(Net, Data, Test),
    NeuralSeries.Targets(Data, Test));
  Write(Format('  %-27s %6d weights, ', [Name, Net.ParameterCount]));
  { only the comparison is printed, because the digits differ between
    processors }
  if Error < 0.9 * NaiveError(Data) then
    WriteLn('better')
  else
    WriteLn('not better');
end;

var
  Data, Bare, Together: TSeriesData;
  Loss, Quantiles: TLoss;
  Net: TForecaster;
  Sequence: TSequenceOptions;
  Beats: TBeatsOptions;
  Hits: THitsOptions;
  Mixer: TMixerOptions;
  Patch: TPatchOptions;
  Fusion: TFusionOptions;
  Report: TFusionReport;
  Passes: specialize TArray<TDoubleRows>;
  Low, High_, Truth: TDoubleRows;
  Test: TSeriesWindows;
  Inside, B, I: Integer;
begin
  { the same sales in three forms: with features, without, and as one series
    with six channels }
  Data := MakeShops;
  Bare := WithoutFeatures(Data, False);
  Together := WithoutFeatures(Data, True);
  { the middle of the forecast, and a loss that gives a lower and an upper
    limit too }
  Loss := TPointLoss.Create(plMae);
  Quantiles := TQuantileLoss.Create([0.05, 0.5, 0.95]);
  { the weights at the start are random, but the same on each run }
  NeuralLayers.ManualSeed(1);

  WriteLn('Sales in ', cShops, ' shops, the next ', cAhead,
    ' days from the last ', cWindow, '.');
  WriteLn('Mean error against that of the same weekday a week before:');
  WriteLn;
  WriteLn('With the days of discounts and the kind of shop');
  { a recurrent network that reads the past and then writes the days one by
    one }
  Sequence := NeuralSeries.NewSequenceOptions;
  Sequence.Kind := rkGru;
  Sequence.Hidden := 16;
  Sequence.Head := hdRecurrent;
  Sequence.Attention := True;
  { half of the time it is shown the true value of the day before while it
    learns }
  Sequence.TeacherForcing := 0.5;
  Net := TSequenceForecaster.Create(Data, Loss, Sequence);
  Compare('GRU with attention', Net, Data, 8);
  Net.Free;
  { blocks that each explain a part and hand on the rest }
  Beats := NeuralBeats.NewBeatsOptions;
  Beats.Width := 32;
  Net := TBeatsForecaster.Create(Data, Loss, Beats);
  Compare('N-BEATSx', Net, Data, 8);
  Net.Free;
  { the same idea with several speeds }
  Hits := NeuralBeats.NewHitsOptions;
  Hits.Width := 32;
  Net := THitsForecaster.Create(Data, Loss, Hits);
  Compare('N-HiTS', Net, Data, 8);
  Net.Free;
  { a small transformer that weighs its features }
  Fusion := NeuralFusion.NewFusionOptions;
  Fusion.Width := 8;
  Fusion.Heads := 2;
  Fusion.Dropout := 0.0;
  Net := TFusionForecaster.Create(Data, Quantiles, Fusion);
  Compare('Temporal Fusion Transformer', Net, Data, 12, 16);

  { it can tell what it used }
  Test := Data.Windows(cTestDays, True);
  Report := TFusionForecaster(Net).Explain(Data, Test);
  WriteLn;
  WriteLn('The transformer weighs ', Length(Report.Past), ' features of ' +
    'the past and ', Length(Report.Known), ' of the days to come.');
  { the range between the two outer quantiles }
  Low := NeuralSeries.ForecastQuantile(Net, Data, Test, 0.05);
  High_ := NeuralSeries.ForecastQuantile(Net, Data, Test, 0.95);
  Truth := NeuralSeries.Targets(Data, Test);
  Inside := 0;
  { counts the days inside it }
  for B := 0 to High(Truth) do
    for I := 0 to cAhead - 1 do
      Inc(Inside, Ord((Low[B][I] <= Truth[B][I]) and (Truth[B][I] <=
        High_[B][I])));
  WriteLn('More than 70 % of the days are between its 5 % and 95 % ' +
    'quantiles: ', Inside > 0.7 * cAhead * Length(Truth));
  Net.Free;

  WriteLn;
  WriteLn('From the sales alone');
  { these get no features }
  Net := TLinearForecaster.Create(Bare, Loss, lkTrend, 7);
  Compare('D-Linear', Net, Bare, 8);
  Net.Free;
  { a week is a patch, that is, one word for the transformer }
  Patch := NeuralFormers.NewPatchOptions;
  Patch.Patch := 7;
  Patch.Stride := 7;
  Patch.Width := 16;
  Patch.Heads := 2;
  Patch.Inner := 32;
  Patch.Layers := 1;
  Net := TPatchForecaster.Create(Bare, Loss, Patch);
  Compare('PatchTST', Net, Bare, 8);
  Net.Free;
  Mixer := NeuralMixers.NewMixerOptions;
  Mixer.Width := 16;
  { sees all shops at the same time }
  Net := TMixerForecaster.Create(Together, Loss, Mixer, False);
  Compare('TSMixer, all shops at once', Net, Together, 20);
  Net.Free;
  { the network from the beginning of this program }
  Net := TCurvedForecaster.Create(Bare, Loss, 0.1);
  Compare('our own network', Net, Bare, 8);

  { Monte Carlo dropout: many forecasts with dropout left on }
  Test := Bare.LastWindows;
  Passes := NeuralSeries.ForecastWithDropout(Net, Bare, Test, 20);
  WriteLn;
  WriteLn('With dropout left on our own network gives ', Length(Passes),
    { the first day of the first window in two passes }
    ' forecasts that differ: ', Passes[0][0][0] <> Passes[1][0][0]);
  Net.Free;

  { the loss and the data were used by all networks, so they go last }
  Quantiles.Free;
  Loss.Free;
  Together.Free;
  Bare.Free;
  Data.Free;
end.
