unit NeuralSeries;

{ Neural networks that forecast time series: windows over many series,
  training with early stopping, and the general models of chapters 13 to 15
  of "Modern Time Series Forecasting with Python" (2nd edition). Independent
  code.

      Data := TSeriesData.Create(48, 12);         // window and horizon
      Data.AddSeries(Values);                     // one or many
      Data.Scaling := wsStandard;
      Loss := TPointLoss.Create(plMse);
      Net := TSequenceForecaster.Create(Data, Loss, NewSequenceOptions);
      Report := NeuralSeries.Fit(Net, Data, Data.Windows(24, False),
        Data.Windows(24, True), NewFitOptions);
      Rows := NeuralSeries.ForecastPoints(Net, Data, Data.LastWindows);

  One network learns from all series at once (a global model). What tells
  them apart comes in as features: past ones, which are known up to now;
  known ones, such as the calendar, which are known for the horizon too;
  numbers and categories for each series, which do not change with time.

  Scaling works on each window by itself, from its past only, as
  EncoderNormalizer in PyTorch Forecasting and scaler_type in
  neuralforecast. The loss is that of the scaled values. AddScale gives the
  network the logarithm of the spread and the scaled centre as two more
  static numbers, so that it still knows how large the series is.

  The recurrent forecaster sees, next to each value, the known features of
  the step after it, because that is the one to be forecast.

  Not here: data loaders with worker processes, training on several devices,
  callbacks and logging of PyTorch Lightning. Fit is a plain loop. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, NumpyRandom, NeuralNets, NeuralLayers, NeuralRecurrent,
  NeuralAttention, NeuralTraining;

type
  TDoubleRows = array of TDoubleArray;

  TSeriesWindow = record
    Series, Start: Integer;      { Start is the first value of the past }
  end;
  TSeriesWindows = array of TSeriesWindow;

  { By mean and standard deviation; median and median distance from it;
    least and largest value; only the mean distance from 0 }
  TWindowScaling = (wsNone, wsStandard, wsRobust, wsMinMax, wsMean);

  { The windows of one step. B is their number, W the window, H the horizon.
    If the series are taken together, each has a place N at the end of
    History and Target, and before the features of Past and Known. }
  TSeriesBatch = record
    Rows: Integer;
    History: TTensor;            { [B, W] or [B, W, N] }
    Target: TTensor;             { [B, H] or [B, H, N]; nil past the end }
    Past: TTensor;               { [B, W, P] or [B, W, N, P], or nil }
    Known: TTensor;              { [B, W + H, K] or [B, W + H, N, K] }
    Static: TTensor;             { [B, S] or [N, S], or nil }
    Codes: TIntArray;            { categories: all of the first row, ... }
    Centre, Spread: TDoubleArray;{ B, or B * N }
  end;

  { What a network has to know of the data }
  TSeriesShape = record
    Window, Horizon: Integer;
    Channels: Integer;           { N, or 1 }
    Past, Known, Static: Integer;
    Cards: TIntArray;            { how many categories each column has }
  end;

  TSeriesData = class
  private
    FWindow, FHorizon: Integer;
    FTogether: Boolean;
    FValues: TDoubleRows;
    FPast, FKnown: array of TDoubleRows;
    FStatic: TDoubleRows;
    FCodes: array of TIntArray;
    procedure CheckSeries(Index: Integer);
    procedure CheckAlike;
    procedure ScaleOf(const X: TDoubleArray; Start: Integer; out Centre,
      Spread: Double);
  public
    Scaling: TWindowScaling;     { wsNone }
    AddScale: Boolean;
    { Together: all series, which are then as long as each other, are the
      channels of one series, for networks that mix them }
    constructor Create(AWindow, AHorizon: Integer; ATogether: Boolean =
      False);
    { The result is the number of the series, from 0 }
    function AddSeries(const Values: TDoubleArray): Integer;
    { As long as the series }
    procedure AddPast(Series: Integer; const Column: TDoubleArray);
    { As long as the series, or longer by the horizon to forecast on }
    procedure AddKnown(Series: Integer; const Column: TDoubleArray);
    procedure SetStatic(Series: Integer; const Numbers: array of Double);
    { Categories, from 0 }
    procedure SetCodes(Series: Integer; const Codes: array of Integer);
    function SeriesCount: Integer;
    function Shape: TSeriesShape;
    { Windows with a target. HeldBack values at the end of each series are
      kept for a test: Test takes the windows whose whole target is among
      them, and otherwise no target touches them. }
    function Windows(HeldBack: Integer = 0; Test: Boolean = False; Stride:
      Integer = 1): TSeriesWindows;
    { One for each series, to forecast what comes after its end }
    function LastWindows: TSeriesWindows;
    function Batch(G: TGraph; const Chosen: TSeriesWindows): TSeriesBatch;
    { Groups of series by length, in Count steps of the same width, as
      pandas.cut }
    function LengthGroups(Count: Integer): TIntArray;
    { 1 / the number of windows in the same group: with these as Weights
      each group is drawn equally often. Groups has one for each series. }
    function BalancedWeights(const Chosen: TSeriesWindows; const Groups:
      TIntArray): TDoubleArray;
    property Window: Integer read FWindow;
    property Horizon: Integer read FHorizon;
    property Together: Boolean read FTogether;
  end;

  { Any network that turns a batch into a forecast [B, H], or [B, H, N] if
    the series are taken together, with one axis more for a Loss with more
    than one number for each value. It does not own the loss. }
  TForecaster = class(TModule)
  private
    FLoss: TLoss;
    FShape: TSeriesShape;
    FTables: array of TEmbedding;
  protected
    { Rows for the categories, min(50, (count + 1) div 2) wide each }
    procedure MakeEmbeddings;
    { Static numbers and embeddings side by side: [B, StaticWidth] }
    function StaticInputs(G: TGraph; const Batch: TSeriesBatch): TTensor;
    function StaticWidth: Integer;
    { [B, H * Width] as an output }
    function Shaped(G: TGraph; X: TTensor): TTensor;
  public
    constructor Create(Data: TSeriesData; ALoss: TLoss);
    function Forward(G: TGraph; const Batch: TSeriesBatch): TTensor; virtual;
      abstract;
    { What Fit makes small; a network may add a term of its own }
    function LossOf(G: TGraph; const Batch: TSeriesBatch): TTensor; virtual;
    property Loss: TLoss read FLoss;
    property SeriesShape: TSeriesShape read FShape;
  end;

  { From the last hidden state; from all hidden states; or by a second
    recurrent network, step by step }
  THead = (hdLast, hdAll, hdRecurrent);

  TSequenceOptions = record
    Kind: TRecurrentKind;        { rkLstm }
    Hidden, Layers: Integer;     { 32, 1 }
    Bidirectional: Boolean;
    Dropout: Double;
    Head: THead;                 { hdLast }
    { For hdRecurrent: how often the decoder is given the true value while
      it learns, and whether it looks back at the encoder }
    TeacherForcing: Double;
    Attention: Boolean;
    Scoring: TScoring;
  end;

  { Encoder and head of chapters 13 to 15. With one layer, hdLast and a
    horizon of 1 it is the single step RNN. The decoder is fed its own
    forecast, for more than one number the middle one: that needs a point,
    quantile, normal or Student t loss. }
  TSequenceForecaster = class(TForecaster)
  private
    FOptions: TSequenceOptions;
    FEncoder, FDecoder: TRecurrent;
    FAttention: TAttention;
    FHead: TLinear;
    FMiddle: Integer;
    { Weights of the last Forward, [B, W] for each step, freed with G }
    FWeights: TTensors;
  public
    constructor Create(Data: TSeriesData; ALoss: TLoss; const Options:
      TSequenceOptions);
    function Forward(G: TGraph; const Batch: TSeriesBatch): TTensor;
      override;
    property AttentionWeights: TTensors read FWeights;
  end;

  { The decoder-only transformer of chapter 14 }
  TTransformerForecaster = class(TForecaster)
  private
    FProject: TLinear;
    FPlaces: TPositionalEncoding;
    FEncoder: TTransformerEncoder;
    FHead: TSequential;
  public
    constructor Create(Data: TSeriesData; ALoss: TLoss; Width: Integer = 32;
      Heads: Integer = 4; Layers: Integer = 2; Multiplier: Integer = 4;
      Dropout: Double = 0.1; Activation: TUnaryKind = ukRelu; Between:
      Integer = 100);
    function Forward(G: TGraph; const Batch: TSeriesBatch): TTensor;
      override;
  end;

  TFitOptions = record
    Epochs, BatchSize: Integer;  { 20, 32 }
    { Windows drawn for an epoch, or 0 for each one once }
    Draws: Integer;
    { For each training window how often it is drawn; nil for equally often }
    Weights: TDoubleArray;
    Optimizer: TOptimizerKind;   { omAdam }
    LearningRate, WeightDecay: Double;   { 0.001, 0 }
    MaxNorm: Double;             { 0 for no clipping }
    { Epochs without a better loss of the test windows before it stops, and
      before the learning rate is divided by 10; 0 for never }
    Patience, RatePatience: Integer;
    Seed: UInt32;
  end;

  TFitReport = record
    { The loss of each epoch; Valid is nil without test windows }
    Train, Valid: TDoubleArray;
    BestEpoch: Integer;          { from 0; its weights are the final ones }
  end;

function NewSequenceOptions: TSequenceOptions;
function NewFitOptions: TFitOptions;

function Fit(Net: TForecaster; Data: TSeriesData; const Train, Valid:
  TSeriesWindows; const Options: TFitOptions): TFitReport;

{ The mean loss of these windows, without learning }
function LossOver(Net: TForecaster; Data: TSeriesData; const Chosen:
  TSeriesWindows): Double;

{ ---- Forecasts in the units of the series ----
  A row for each window. If the series are taken together it has the first
  step of all series, then the second one, ... }
function ForecastPoints(Net: TForecaster; Data: TSeriesData; const Chosen:
  TSeriesWindows): TDoubleRows;
function ForecastQuantile(Net: TForecaster; Data: TSeriesData; const Chosen:
  TSeriesWindows; Q: Double): TDoubleRows;
{ Monte Carlo dropout: Count forecasts with dropout left on, as a table
  [pass][window][step] }
function ForecastWithDropout(Net: TForecaster; Data: TSeriesData;
  const Chosen: TSeriesWindows; Count: Integer; Seed: UInt32 = 0):
  specialize TArray<TDoubleRows>;
{ The true values, in the same rows }
function Targets(Data: TSeriesData; const Chosen: TSeriesWindows):
  TDoubleRows;

implementation

uses
  Math, StatsModels;

{ ---- TSeriesData ---- }

constructor TSeriesData.Create(AWindow, AHorizon: Integer;
  ATogether: Boolean);
begin
  inherited Create;
  if (AWindow < 1) or (AHorizon < 1) then
    raise ENeuralError.Create('TSeriesData: the window and the horizon are ' +
      '1 or more');
  FWindow := AWindow;
  FHorizon := AHorizon;
  FTogether := ATogether;
end;

function TSeriesData.SeriesCount: Integer;
begin
  Result := Length(FValues);
end;

procedure CheckNumbers(const Column: TDoubleArray);
var
  V: Double;
begin
  { a single NaN would spoil all weights }
  for V in Column do
    if IsNan(V) or IsInfinite(V) then
      raise ENeuralError.Create('TSeriesData: a value is missing or not ' +
        'finite; fill gaps first');
end;

function TSeriesData.AddSeries(const Values: TDoubleArray): Integer;
  { entry point }
begin
  CheckNumbers(Values);
  { series that are taken together share their windows }
  if FTogether and (FValues <> nil) and (Length(Values) <> Length(
    FValues[0])) then
    raise ENeuralError.Create('TSeriesData: series that are taken together ' +
      'have the same length');
  Result := Length(FValues);
  SetLength(FValues, Result + 1);
  SetLength(FPast, Result + 1);
  SetLength(FKnown, Result + 1);
  SetLength(FStatic, Result + 1);
  SetLength(FCodes, Result + 1);
  FValues[Result] := Copy(Values);
end;

procedure TSeriesData.CheckSeries(Index: Integer);
begin
  if (Index < 0) or (Index > High(FValues)) then
    raise ENeuralError.CreateFmt('TSeriesData: no series %d', [Index]);
end;

procedure TSeriesData.AddPast(Series: Integer; const Column: TDoubleArray);
  { entry point }
begin
  CheckSeries(Series);
  CheckNumbers(Column);
  { a longer column is allowed; the rest is not used }
  if Length(Column) < Length(FValues[Series]) then
    raise ENeuralError.Create('AddPast: shorter than the series');
  SetLength(FPast[Series], Length(FPast[Series]) + 1);
  FPast[Series][High(FPast[Series])] := Copy(Column);
end;

procedure TSeriesData.AddKnown(Series: Integer; const Column: TDoubleArray);
  { entry point }
begin
  CheckSeries(Series);
  CheckNumbers(Column);
  { known features may reach into the future, where the forecast needs them }
  if Length(Column) < Length(FValues[Series]) then
    raise ENeuralError.Create('AddKnown: shorter than the series');
  SetLength(FKnown[Series], Length(FKnown[Series]) + 1);
  FKnown[Series][High(FKnown[Series])] := Copy(Column);
end;

procedure TSeriesData.SetStatic(Series: Integer; const Numbers: array of
  Double);
var
  I: Integer;
begin
  CheckSeries(Series);
  SetLength(FStatic[Series], Length(Numbers));
  for I := 0 to High(Numbers) do
    FStatic[Series][I] := Numbers[I];
end;

procedure TSeriesData.SetCodes(Series: Integer; const Codes: array of
  Integer);  { entry point }
var
  Code: Integer;
begin
  CheckSeries(Series);
  for Code in Codes do
    { the numbers are rows in a table }
    if Code < 0 then
      raise ENeuralError.Create('SetCodes: categories count from 0');
  FCodes[Series] := NeuralNets.IntsOf(Codes);
end;

{ All series have the same features }
procedure TSeriesData.CheckAlike;
var
  S: Integer;
begin
  if FValues = nil then
    raise ENeuralError.Create('TSeriesData: no series');
  { a network has a fixed number of inputs }
  for S := 1 to High(FValues) do
    if (Length(FPast[S]) <> Length(FPast[0])) or (Length(FKnown[S]) <>
      Length(FKnown[0])) or (Length(FStatic[S]) <> Length(FStatic[0])) or
      (Length(FCodes[S]) <> Length(FCodes[0])) then
      raise ENeuralError.CreateFmt('TSeriesData: series %d has other ' +
        'features than series 0', [S]);
end;

function TSeriesData.Shape: TSeriesShape;
var
  S, C: Integer;
begin
  CheckAlike;
  Result := Default(TSeriesShape);
  Result.Window := FWindow;
  Result.Horizon := FHorizon;
  Result.Channels := 1;
  { together the series are channels of one input, otherwise rows }
  if FTogether then
    Result.Channels := Length(FValues);
  Result.Past := Length(FPast[0]);
  Result.Known := Length(FKnown[0]);
  Result.Static := Length(FStatic[0]);
  { the logarithm of the spread and the relative centre }
  if AddScale and not FTogether then
    Inc(Result.Static, 2);
  SetLength(Result.Cards, Length(FCodes[0]));
  for S := 0 to High(FValues) do
    for C := 0 to High(Result.Cards) do
      { the largest code decides how many rows the table needs }
      Result.Cards[C] := Math.Max(Result.Cards[C], FCodes[S][C] + 1);
end;

function TSeriesData.Windows(HeldBack: Integer; Test: Boolean;
  Stride: Integer): TSeriesWindows;  { entry point }
var
  S, First, Last, Start, N, Count: Integer;
begin
  if (HeldBack < 0) or (Stride < 1) then
    raise ENeuralError.Create('Windows: a setting is out of range');
  CheckAlike;
  Result := nil;
  Count := 0;
  for S := 0 to High(FValues) do
  begin
    { together there is one window for all series }
    if FTogether and (S > 0) then
      Break;
    N := Length(FValues[S]);
    First := 0;
    { the last start whose horizon still ends before the rows that are held
      back }
    Last := N - HeldBack - FWindow - FHorizon;
    if Test then
    begin
      { the test begins where the first forecast falls into the held back
        rows; its window may reach back }
      First := Math.Max(0, N - HeldBack - FWindow);
      Last := N - FWindow - FHorizon;
    end;
    Start := First;
    while Start <= Last do
    begin
      if Count = Length(Result) then
        SetLength(Result, 2 * Count + 16);
      Result[Count].Series := S;
      Result[Count].Start := Start;
      Inc(Count);
      { with a stride the windows overlap less }
      Inc(Start, Stride);
    end;
  end;
  SetLength(Result, Count);
end;

function TSeriesData.LastWindows: TSeriesWindows;  { entry point }
var
  S: Integer;
begin
  CheckAlike;
  Result := nil;
  SetLength(Result, Length(FValues));
  if FTogether then
    SetLength(Result, 1);
  for S := 0 to High(Result) do
  begin
    Result[S].Series := S;
    { ends with the last value, so its horizon is the real future }
    Result[S].Start := Length(FValues[S]) - FWindow;
    if Result[S].Start < 0 then
      raise ENeuralError.CreateFmt('LastWindows: series %d is shorter than ' +
        'the window', [S]);
  end;
end;

procedure TSeriesData.ScaleOf(const X: TDoubleArray; Start: Integer;
  out Centre, Spread: Double);
var
  Part, Away: TDoubleArray;
  V, Low, High_: Double;
  I: Integer;
begin
  Centre := 0.0;
  Spread := 1.0;
  if Scaling = wsNone then
    Exit;
  { only the window: the scale must not know what comes later }
  Part := Copy(X, Start, FWindow);
  case Scaling of
    wsStandard:
      begin
        Spread := 0.0;
        for V in Part do
          Centre := Centre + V / FWindow;
        for V in Part do
          Spread := Spread + Sqr(V - Centre) / FWindow;
        Spread := Sqrt(Spread);
      end;
    wsRobust:
      begin
        Centre := StatsModels.StatsMedian(Part);
        Away := Copy(Part);
        for I := 0 to High(Away) do
          { the median distance from the median, which outliers do not move }
          Away[I] := Abs(Away[I] - Centre);
        Spread := StatsModels.StatsMedian(Away);
      end;
    wsMinMax:
      begin
        Low := Part[0];
        High_ := Part[0];
        for V in Part do
        begin
          Low := Math.Min(Low, V);
          High_ := Math.Max(High_, V);
        end;
        { the lowest value becomes 0, the highest 1 }
        Centre := Low;
        Spread := High_ - Low;
      end;
    wsMean:
      begin
        { only the size is taken out, the centre stays 0 }
        Spread := 0.0;
        for V in Part do
          Spread := Spread + Abs(V) / FWindow;
      end;
  end;
  { a constant past }
  if Spread <= 1e-12 * Math.Max(1.0, Abs(Centre)) then
    Spread := 1.0;
end;

function TSeriesData.Batch(G: TGraph; const Chosen: TSeriesWindows):
  TSeriesBatch;  { entry point }
var
  Form: TSeriesShape;
  B, N, S, Start, T, C, Scale: Integer;
  HasTarget: Boolean;

  { a table with the channels, if there are any, before the last axis }
  function Table(Steps, Columns: Integer): TTensor;
  begin
    if FTogether then
      Result := G.Zeros([Length(Chosen), Steps, Form.Channels, Columns])
    else
      Result := G.Zeros([Length(Chosen), Steps, Columns]);
  end;

  function Plain(Steps: Integer): TTensor;
  begin
    if FTogether then
      Result := G.Zeros([Length(Chosen), Steps, Form.Channels])
    else
      Result := G.Zeros([Length(Chosen), Steps]);
  end;

  { the place of a step of row B and channel N, for Steps steps a row }
  function At(Steps, Step: Integer): Integer;
  begin
    { rows first, then steps, then channels }
    Result := (B * Steps + Step) * Form.Channels + N;
  end;

begin
  Form := Shape;
  if Chosen = nil then
    raise ENeuralError.Create('Batch: no windows');
  Result := Default(TSeriesBatch);
  Result.Rows := Length(Chosen);
  HasTarget := True;
  for B := 0 to High(Chosen) do
  begin
    CheckSeries(Chosen[B].Series);
    T := Length(FValues[Chosen[B].Series]);
    if (Chosen[B].Start < 0) or (Chosen[B].Start + FWindow > T) then
      raise ENeuralError.Create('Batch: a window outside of its series');
    { one window without a future is enough to leave the targets out }
    HasTarget := HasTarget and (Chosen[B].Start + FWindow + FHorizon <= T);
  end;
  Result.History := Plain(FWindow);
  if HasTarget then
    Result.Target := Plain(FHorizon);
  if Form.Past > 0 then
    Result.Past := Table(FWindow, Form.Past);
  { known features cover the window and the horizon }
  if Form.Known > 0 then
    Result.Known := Table(FWindow + FHorizon, Form.Known);
  if Form.Static > 0 then
    if FTogether then
      Result.Static := G.Zeros([Form.Channels, Form.Static])
    else
      Result.Static := G.Zeros([Result.Rows, Form.Static]);
  { kept to bring the forecasts back to the original scale }
  SetLength(Result.Centre, Result.Rows * Form.Channels);
  SetLength(Result.Spread, Result.Rows * Form.Channels);
  if not FTogether then
    SetLength(Result.Codes, Result.Rows * Length(Form.Cards));
  for B := 0 to High(Chosen) do
    for N := 0 to Form.Channels - 1 do
    begin
      S := Chosen[B].Series;
      { together the channels are the series }
      if FTogether then
        S := N;
      Start := Chosen[B].Start;
      Scale := B * Form.Channels + N;
      ScaleOf(FValues[S], Start, Result.Centre[Scale], Result.Spread[Scale]);
      for T := 0 to FWindow - 1 do
        Result.History.Data[At(FWindow, T)] := (FValues[S][Start + T] -
          Result.Centre[Scale]) / Result.Spread[Scale];
      if HasTarget then
        for T := 0 to FHorizon - 1 do
          { the target has the scale of its window }
          Result.Target.Data[At(FHorizon, T)] := (FValues[S][Start + FWindow
            + T] - Result.Centre[Scale]) / Result.Spread[Scale];
      for C := 0 to Form.Past - 1 do
        for T := 0 to FWindow - 1 do
          Result.Past.Data[At(FWindow, T) * Form.Past + C] :=
            FPast[S][C][Start + T];
      for C := 0 to Form.Known - 1 do
      begin
        { a forecast cannot do without them }
        if Start + FWindow + FHorizon > Length(FKnown[S][C]) then
          raise ENeuralError.CreateFmt('Batch: a known feature of series ' +
            '%d ends before the horizon', [S]);
        for T := 0 to FWindow + FHorizon - 1 do
          Result.Known.Data[At(FWindow + FHorizon, T) * Form.Known + C] :=
            FKnown[S][C][Start + T];
      end;
      { together the static numbers are the same for all rows }
      if not FTogether or (B = 0) then
      begin
        for C := 0 to High(FStatic[S]) do
          Result.Static.Data[Scale * Form.Static + C] := FStatic[S][C];
        if AddScale and not FTogether then
        begin
          { the network sees how large the series was before scaling }
          Result.Static.Data[(Scale + 1) * Form.Static - 2] := Ln(
            Result.Spread[Scale]);
          Result.Static.Data[(Scale + 1) * Form.Static - 1] :=
            Result.Centre[Scale] / Result.Spread[Scale];
        end;
      end;
      if not FTogether then
        for C := 0 to High(Form.Cards) do
          Result.Codes[B * Length(Form.Cards) + C] := FCodes[S][C];
    end;
end;

function TSeriesData.LengthGroups(Count: Integer): TIntArray;
  { entry point }
var
  Least, Most, S: Integer;
begin
  if Count < 1 then
    raise ENeuralError.Create('LengthGroups: 1 group or more');
  Result := nil;
  SetLength(Result, Length(FValues));
  Least := MaxInt;
  Most := 0;
  for S := 0 to High(FValues) do
  begin
    Least := Math.Min(Least, Length(FValues[S]));
    Most := Math.Max(Most, Length(FValues[S]));
  end;
  { a length on a border belongs to the lower group }
  { the same length everywhere: one group }
  if Most > Least then
    for S := 0 to High(FValues) do
      { rounded up, so that a border belongs to the group below }
      Result[S] := Math.Max(0, ((Length(FValues[S]) - Least) * Count + Most
        - Least - 1) div (Most - Least) - 1);
end;

function TSeriesData.BalancedWeights(const Chosen: TSeriesWindows;
  const Groups: TIntArray): TDoubleArray;  { entry point }
var
  Counts: TIntArray;
  I: Integer;
begin
  if Length(Groups) <> Length(FValues) then
    raise ENeuralError.Create('BalancedWeights: one group for each series');
  Counts := nil;
  SetLength(Counts, Math.MaxIntValue(Groups) + 1);
  for I := 0 to High(Chosen) do
    { how many windows each group has }
    Inc(Counts[Groups[Chosen[I].Series]]);
  Result := nil;
  SetLength(Result, Length(Chosen));
  for I := 0 to High(Chosen) do
    { rare groups get a higher weight, so that all count the same }
    Result[I] := 1.0 / Counts[Groups[Chosen[I].Series]];
end;

{ ---- TForecaster ---- }

constructor TForecaster.Create(Data: TSeriesData; ALoss: TLoss);
begin
  inherited Create;
  FLoss := ALoss;
  FShape := Data.Shape;
end;

procedure TForecaster.MakeEmbeddings;
var
  I: Integer;
begin
  SetLength(FTables, Length(FShape.Cards));
  for I := 0 to High(FTables) do
  begin
    { half the number of categories, at most 50: a common rule }
    FTables[I] := TEmbedding.Create(FShape.Cards[I], Math.Min(50,
      (FShape.Cards[I] + 1) div 2));
    Own('embeddings.' + IntToStr(I), FTables[I]);
  end;
end;

function TForecaster.StaticWidth: Integer;
var
  Table: TEmbedding;
begin
  Result := FShape.Static;
  for Table in FTables do
    { each table adds its width }
    Inc(Result, Table.Weight.Shape[1]);
end;

function TForecaster.StaticInputs(G: TGraph; const Batch: TSeriesBatch):
  TTensor;
var
  Parts: TTensors;
  Column: TIntArray;
  I, B: Integer;
begin
  Parts := nil;
  if Batch.Static <> nil then
    Parts := TTensors.Create(Batch.Static);
  Column := nil;
  SetLength(Column, Batch.Rows);
  for I := 0 to High(FTables) do
  begin
    for B := 0 to Batch.Rows - 1 do
      Column[B] := Batch.Codes[B * Length(FTables) + I];
    { the vector of the category for each row }
    Parts := Concat(Parts, TTensors.Create(FTables[I].Forward(G, Column,
      [Batch.Rows])));
  end;
  if Parts = nil then
    Result := nil
  else
    Result := G.Concat(Parts, 1);
end;

function TForecaster.Shaped(G: TGraph; X: TTensor): TTensor;
begin
  { with one number per value, the shape is right already }
  if FLoss.Width = 1 then
    Result := X
  else
    Result := G.Reshape(X, [X.Shape[0], FShape.Horizon, FLoss.Width]);
end;

function TForecaster.LossOf(G: TGraph; const Batch: TSeriesBatch): TTensor;
begin
  Result := FLoss.Value(G, Forward(G, Batch), Batch.Target);
end;

{ ---- TSequenceForecaster ---- }

function NewSequenceOptions: TSequenceOptions;
begin
  Result := Default(TSequenceOptions);
  Result.Kind := rkLstm;
  Result.Hidden := 32;
  Result.Layers := 1;
  Result.Head := hdLast;
  Result.Scoring := scScaledDot;
end;

{ The number that stands for the value itself }
function MiddleOf(Loss: TLoss): Integer;
var
  Row: TDoubleArray;
  I: Integer;
begin
  { Point of a row that counts up gives the place of the number }
  Row := nil;
  SetLength(Row, Loss.Width);
  { 100 is added so that a loss that gives 0 by itself can be told apart }
  for I := 0 to High(Row) do
    Row[I] := I + 100.0;
  Result := Round(Loss.Point(Row)) - 100;
  if (Result < 0) or (Result >= Loss.Width) then
    Result := 0;
end;

constructor TSequenceForecaster.Create(Data: TSeriesData; ALoss: TLoss;
  const Options: TSequenceOptions);  { entry point }
var
  Common, Wide, Outputs: Integer;
begin
  inherited Create(Data, ALoss);
  if FShape.Channels > 1 then
    raise ENeuralError.Create('TSequenceForecaster: takes one series at a ' +
      'time');
  if Options.Attention and (Options.Head <> hdRecurrent) then
    raise ENeuralError.Create('TSequenceForecaster: attention needs a ' +
      'recurrent decoder');
  FOptions := Options;
  FMiddle := MiddleOf(ALoss);
  MakeEmbeddings;
  { the value, known features and static numbers, for the encoder and the
    decoder }
  Common := 1 + FShape.Known + StaticWidth;
  FEncoder := TRecurrent.Create(Options.Kind, Common + FShape.Past,
    Options.Hidden, Options.Layers, Options.Bidirectional, Options.Dropout);
  Own('encoder', FEncoder);
  { both directions together }
  Wide := Options.Hidden * FEncoder.Directions;
  Outputs := FShape.Horizon * FLoss.Width;
  case Options.Head of
    hdLast:
      FHead := TLinear.Create(Wide, Outputs);
    hdAll:
      { all steps of the window at once }
      FHead := TLinear.Create(Wide * FShape.Window, Outputs);
    hdRecurrent:
      begin
        if Options.Attention then
        begin
          FAttention := TAttention.Create(Options.Scoring, Wide, Wide);
          Own('attention', FAttention);
          { the decoder also sees what the attention found }
          Inc(Common, Wide);
        end;
        { as wide as the encoder with both directions, since it goes on from
          its state }
        FDecoder := TRecurrent.Create(Options.Kind, Common, Wide,
          Options.Layers, False, Options.Dropout);
        Own('decoder', FDecoder);
        FHead := TLinear.Create(Wide, FLoss.Width);
      end;
  end;
  Own('fc', FHead);
end;

function TSequenceForecaster.Forward(G: TGraph; const Batch: TSeriesBatch):
  TTensor;
var
  Static, X, Value, Look, Weights: TTensor;
  Parts, Seen: TTensors;
  Held: TRecurrentState;
  W, Step: Integer;

  procedure Put(T: TTensor);
  begin
    if T <> nil then
      Parts := Concat(Parts, TTensors.Create(T));
  end;

  { both directions of a layer side by side, for the decoder }
  function Join(const States: TTensors): TTensors;
  var
    I: Integer;
  begin
    if FEncoder.Directions = 1 then
      Exit(States);
    Result := nil;
    SetLength(Result, Length(States) div 2);
    for I := 0 to High(Result) do
      Result[I] := G.Concat([States[2 * I], States[2 * I + 1]], 1);
  end;

begin
  W := FShape.Window;
  FWeights := nil;
  Static := StaticInputs(G, Batch);
  Parts := TTensors.Create(G.Unsqueeze(Batch.History, 2));
  if Batch.Known <> nil then
    { the features of the next step, whose value is to be forecast }
    Put(G.Slice(Batch.Known, 1, 1, W));
  if Static <> nil then
    { the static numbers repeat at each step }
    Put(G.Expand(G.Unsqueeze(Static, 1), [Batch.Rows, W, Static.Shape[1]]));
  Put(Batch.Past);
  Held := NeuralRecurrent.EmptyState;
  X := FEncoder.Forward(G, G.Concat(Parts, 2), Held);
  case FOptions.Head of
    hdLast:
      { only the last step goes to the head }
      Exit(Shaped(G, FHead.Forward(G, G.Squeeze(G.Slice(X, 1, W - 1, 1),
        1))));
    hdAll:
      Exit(Shaped(G, FHead.Forward(G, G.Reshape(X, [Batch.Rows, -1]))));
  end;
  Held.Hidden := Join(Held.Hidden);
  Held.Cell := Join(Held.Cell);
  { the decoder starts with the last known value }
  Value := G.Slice(Batch.History, 1, W - 1, 1);
  Seen := nil;
  SetLength(Seen, FShape.Horizon);
  { step by step, each one from the forecast before }
  for Step := 0 to FShape.Horizon - 1 do
  begin
    Parts := TTensors.Create(Value);
    if Batch.Known <> nil then
      { the features of the step that is forecast now }
      Put(G.Squeeze(G.Slice(Batch.Known, 1, W + Step, 1), 1));
    Put(Static);
    if FAttention <> nil then
    begin
      { the last layer asks which steps of the window matter }
      Look := FAttention.Forward(G, Held.Hidden[High(Held.Hidden)], X,
        Weights);
      Put(Look);
      FWeights := Concat(FWeights, TTensors.Create(Weights));
    end;
    Value := FDecoder.Forward(G, G.Unsqueeze(G.Concat(Parts, 1), 1), Held);
    Value := FHead.Forward(G, G.Squeeze(Value, 1));
    Seen[Step] := Value;
    { teacher forcing: sometimes go on from the true value, only while
      training }
    if G.Training and (Batch.Target <> nil) and (NumpyRandom.RandomSample(
      G.Random) < FOptions.TeacherForcing) then
      Value := G.Slice(Batch.Target, 1, Step, 1)
    else if FLoss.Width > 1 then
      { of several numbers, only the value itself goes on }
      Value := G.Slice(Value, 1, FMiddle, 1);
  end;
  if FLoss.Width = 1 then
    Result := G.Concat(Seen, 1)
  else
    Result := G.Stack(Seen, 1);
end;

{ ---- TTransformerForecaster ---- }

constructor TTransformerForecaster.Create(Data: TSeriesData; ALoss: TLoss;
  Width, Heads, Layers, Multiplier: Integer; Dropout: Double;
  Activation: TUnaryKind; Between: Integer);  { entry point }
begin
  inherited Create(Data, ALoss);
  if FShape.Channels > 1 then
    raise ENeuralError.Create('TTransformerForecaster: takes one series at ' +
      'a time');
  MakeEmbeddings;
  FProject := TLinear.Create(1 + FShape.Past + FShape.Known + StaticWidth,
    { without a bias, as the positions are added right after }
    Width, False);
  Own('input_projection', FProject);
  FPlaces := TPositionalEncoding.Create(Width, FShape.Window, Dropout);
  Own('pos_encoder', FPlaces);
  FEncoder := TTransformerEncoder.Create(Layers, Width, Heads, Width *
    Multiplier, Dropout, Activation);
  Own('transformer_encoder', FEncoder);
  FHead := TSequential.Create([TLinear.Create(Width, Between),
    TActivation.Create(ukRelu), TLinear.Create(Between, FShape.Horizon *
    FLoss.Width)]);
  Own('decoder', FHead);
end;

function TTransformerForecaster.Forward(G: TGraph; const Batch:
  TSeriesBatch): TTensor;
var
  X, Static: TTensor;
  Parts: TTensors;
  W: Integer;

  procedure Put(T: TTensor);
  begin
    if T <> nil then
      Parts := Concat(Parts, TTensors.Create(T));
  end;

begin
  W := FShape.Window;
  Static := StaticInputs(G, Batch);
  Parts := TTensors.Create(G.Unsqueeze(Batch.History, 2));
  if Batch.Known <> nil then
    { the features of the next step, as above }
    Put(G.Slice(Batch.Known, 1, 1, W));
  if Static <> nil then
    Put(G.Expand(G.Unsqueeze(Static, 1), [Batch.Rows, W, Static.Shape[1]]));
  Put(Batch.Past);
  X := FPlaces.Forward(G, FProject.Forward(G, G.Concat(Parts, 2)));
  { no step may look at later ones }
  X := FEncoder.Forward(G, X, NeuralAttention.CausalMask(G, W));
  { the last step has seen the whole window }
  Result := Shaped(G, FHead.Forward(G, G.Squeeze(G.Slice(X, 1, W - 1, 1),
    1)));
end;

{ ---- Training ---- }

function NewFitOptions: TFitOptions;
begin
  Result := Default(TFitOptions);
  Result.Epochs := 20;
  Result.BatchSize := 32;
  Result.Optimizer := omAdam;
  Result.LearningRate := 0.001;
  Result.Patience := 5;
end;

function LossOver(Net: TForecaster; Data: TSeriesData; const Chosen:
  TSeriesWindows): Double;
const
  cRows = 128;
var
  G: TGraph;
  Part: TSeriesWindows;
  First: Integer;
begin
  if Chosen = nil then
    raise ENeuralError.Create('LossOver: no windows');
  Result := 0.0;
  G := TGraph.Create;
  try
    { only values are needed, so nothing is recorded }
    G.Recording := False;
    G.Training := False;
    First := 0;
    while First < Length(Chosen) do
    begin
      Part := Copy(Chosen, First, cRows);
      { weighted by the rows, as the last part is smaller }
      Result := Result + Net.LossOf(G, Data.Batch(G, Part)).Item *
        Length(Part) / Length(Chosen);
      { the tensors of this part are no longer needed }
      G.Clear;
      Inc(First, cRows);
    end;
  finally
    G.Free;
  end;
end;

function Fit(Net: TForecaster; Data: TSeriesData; const Train, Valid:
  TSeriesWindows; const Options: TFitOptions): TFitReport;  { entry point }
var
  G: TGraph;
  Optimizer: TOptimizer;
  Random: TNumpyRandom;
  Watch: TEarlyStopping;
  Plateau: TPlateau;
  Parameters: TTensors;
  Loss: TTensor;
  Order: TIntArray;
  Part: TSeriesWindows;
  Best, Ladder: TDoubleArray;
  Total, Seen: Double;
  Epoch, First, I, Rows: Integer;

  { the first rung of the ladder above a random height }
  function Draw: Integer;
  var
    Height: Double;
    Low, High_, Middle: Integer;
  begin
    if Ladder = nil then
      { without weights every window has the same chance }
      Exit(NumpyRandom.RandInt(Random, 0, Length(Train)));
    { a wider rung is hit more often }
    Height := NumpyRandom.RandomSample(Random) * Ladder[High(Ladder)];
    Low := 0;
    High_ := High(Ladder);
    while Low < High_ do
    begin
      Middle := (Low + High_) div 2;
      if Ladder[Middle] > Height then
        High_ := Middle
      else
        Low := Middle + 1;
    end;
    Result := Low;
  end;

begin
  if Train = nil then
    raise ENeuralError.Create('Fit: no windows to learn from');
  if (Options.Epochs < 1) or (Options.BatchSize < 1) or (Options.Draws < 0)
    then
    raise ENeuralError.Create('Fit: a setting is out of range');
  if (Options.Weights <> nil) and (Length(Options.Weights) <>
    Length(Train)) then
    raise ENeuralError.Create('Fit: one weight for each window');
  Result := Default(TFitReport);
  Best := nil;
  Ladder := nil;
  if Options.Weights <> nil then
  begin
    { the running sums of the weights are the rungs }
    SetLength(Ladder, Length(Train));
    Total := 0.0;
    for I := 0 to High(Ladder) do
    begin
      Total := Total + Options.Weights[I];
      Ladder[I] := Total;
    end;
  end;
  Random := Default(TNumpyRandom);
  NumpyRandom.Seed(Random, Options.Seed);
  Parameters := Net.Parameters;
  { nothing left over from an earlier use }
  Net.ClearGrads;
  Watch := NeuralTraining.NewEarlyStopping(Options.Patience);
  Plateau := NeuralTraining.NewPlateau(0.1, Options.RatePatience);
  { another seed than for the order of the windows }
  G := TGraph.Create(Options.Seed + 1);
  Optimizer := TOptimizer.Create(Parameters, Options.Optimizer,
    Options.LearningRate);
  try
    { 0 keeps the default of the optimiser }
    if Options.WeightDecay <> 0.0 then
      Optimizer.WeightDecay := Options.WeightDecay;
    G.Training := True;
    for Epoch := 0 to Options.Epochs - 1 do
    begin
      if (Options.Draws = 0) and (Ladder = nil) then
        { each window once, in random order }
        Order := NumpyRandom.Permutation(Random, Length(Train))
      else
      begin
        Rows := Options.Draws;
        if Rows = 0 then
          Rows := Length(Train);
        Order := nil;
        SetLength(Order, Rows);
        for I := 0 to High(Order) do
          Order[I] := Draw;
      end;
      Total := 0.0;
      First := 0;
      while First < Length(Order) do
      begin
        Rows := Math.Min(Options.BatchSize, Length(Order) - First);
        Part := nil;
        SetLength(Part, Rows);
        for I := 0 to Rows - 1 do
          Part[I] := Train[Order[First + I]];
        Loss := Net.LossOf(G, Data.Batch(G, Part));
        { the mean over the whole epoch }
        Total := Total + Loss.Item * Rows / Length(Order);
        G.Backward(Loss);
        { the gradients are in the parameters now; the rest can go }
        G.Clear;
        if Options.MaxNorm > 0.0 then
          NeuralTraining.ClipNorm(Parameters, Options.MaxNorm);
        Optimizer.Step;
        Inc(First, Rows);
      end;
      Result.Train := Concat(Result.Train, TDoubleArray.Create(Total));
      { without windows for validation, the training loss decides }
      Seen := Total;
      if Valid <> nil then
      begin
        Seen := NeuralSeries.LossOver(Net, Data, Valid);
        Result.Valid := Concat(Result.Valid, TDoubleArray.Create(Seen));
      end;
      if IsNan(Seen) then
        raise ENeuralError.CreateFmt('Fit: the loss of epoch %d is not a ' +
          'number; try a lower learning rate', [Epoch]);
      if Watch.Improved(Seen) then
        { keep the best weights, not the last ones }
        Best := Net.Snapshot;
      if (Options.Patience > 0) and Watch.Stop then
        Break;
      if Options.RatePatience > 0 then
        Optimizer.LearningRate := Plateau.Next(Optimizer.LearningRate,
          Seen);
    end;
    if Best <> nil then
      { also when all epochs were used }
      Net.Restore(Best);
    Result.BestEpoch := Watch.BestEpoch;
  finally
    Optimizer.Free;
    G.Free;
  end;
end;

{ ---- Forecasts ---- }

{ Q below 0 asks for the point forecast }
function Run(Net: TForecaster; Data: TSeriesData; const Chosen:
  TSeriesWindows; Q: Double; Dropout: Boolean; Seed: UInt32): TDoubleRows;
const
  cRows = 128;
var
  G: TGraph;
  Part: TSeriesWindows;
  Batch: TSeriesBatch;
  Seen: TTensor;
  Row: TDoubleArray;
  V: Double;
  First, B, I, N, Channels, Values, Scale: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Chosen));
  Channels := Net.SeriesShape.Channels;
  Values := Net.SeriesShape.Horizon * Channels;
  N := Net.Loss.Width;
  G := TGraph.Create(Seed);
  try
    G.Recording := False;
    G.Training := Dropout;
    { dropout stays on for the spread, while batch normalisation keeps its
      numbers }
    G.DropoutOnly := Dropout;
    First := 0;
    while First < Length(Chosen) do
    begin
      Part := Copy(Chosen, First, cRows);
      Batch := Data.Batch(G, Part);
      { a forecast must not see the target }
      Batch.Target := nil;
      Seen := Net.Forward(G, Batch);
      if Seen.Size <> Length(Part) * Values * N then
        raise ENeuralError.CreateFmt('the network gave the shape %s',
          [Seen.ShapeText]);
      for B := 0 to High(Part) do
      begin
        SetLength(Result[First + B], Values);
        for I := 0 to Values - 1 do
        begin
          Row := Copy(Seen.Data, (B * Values + I) * N, N);
          if Q < 0.0 then
            V := Net.Loss.Point(Row)
          else
            V := Net.Loss.Quantile(Row, Q);
          { values alternate between the channels }
          Scale := B * Channels + I mod Channels;
          { back to the original scale }
          Result[First + B][I] := V * Batch.Spread[Scale] +
            Batch.Centre[Scale];
        end;
      end;
      G.Clear;
      Inc(First, cRows);
    end;
  finally
    G.Free;
  end;
end;

function ForecastPoints(Net: TForecaster; Data: TSeriesData; const Chosen:
  TSeriesWindows): TDoubleRows;
begin
  Result := Run(Net, Data, Chosen, -1.0, False, 0);
end;

function ForecastQuantile(Net: TForecaster; Data: TSeriesData; const Chosen:
  TSeriesWindows; Q: Double): TDoubleRows;  { entry point }
begin
  if not ((Q > 0.0) and (Q < 1.0)) then
    raise ENeuralError.Create('ForecastQuantile: from 0 to 1, without the ' +
      'ends');
  Result := Run(Net, Data, Chosen, Q, False, 0);
end;

function ForecastWithDropout(Net: TForecaster; Data: TSeriesData;
  const Chosen: TSeriesWindows; Count: Integer; Seed: UInt32):
  specialize TArray<TDoubleRows>;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Count);
  for I := 0 to Count - 1 do
    { each run drops other values, so the forecasts differ }
    Result[I] := Run(Net, Data, Chosen, -1.0, True, Seed + UInt32(I));
end;

function Targets(Data: TSeriesData; const Chosen: TSeriesWindows):
  TDoubleRows;
var
  B, T, S, N, Channels: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Chosen));
  Channels := 1;
  if Data.Together then
    Channels := Data.SeriesCount;
  for B := 0 to High(Chosen) do
  begin
    SetLength(Result[B], Data.Horizon * Channels);
    for T := 0 to Data.Horizon - 1 do
      for N := 0 to Channels - 1 do
      begin
        S := Chosen[B].Series;
        if Data.Together then
          S := N;
        if Chosen[B].Start + Data.Window + T > High(Data.FValues[S]) then
          raise ENeuralError.Create('Targets: a window past the end of its ' +
            'series');
        { in the original scale, to be compared with the forecasts }
        Result[B][T * Channels + N] := Data.FValues[S][Chosen[B].Start +
          Data.Window + T];
      end;
  end;
end;

end.
