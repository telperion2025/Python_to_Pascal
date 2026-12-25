unit NeuralBeats;

{ N-BEATS, N-BEATSx and N-HiTS: forecasts as a sum of what small fully
  connected blocks add one after the other. Chapter 16 of "Modern Time
  Series Forecasting with Python" (2nd edition).

      Net := TBeatsForecaster.Create(Data, Loss, NewBeatsOptions);
      NeuralSeries.Fit(Net, Data, Train, Test, Options);

  Each block looks at what the blocks before it could not explain, takes its
  own explanation of the past away from it and adds its forecast. A block
  can be bound to a polynomial trend or to harmonics, and Parts then tells
  how much of the forecast is trend and season.

  If the data has features, the same network is N-BEATSx: every block sees
  them, and a stack of the kind stExogenous explains the past by the known
  and static ones. N-HiTS pools the past, coarser in the first stacks, and
  makes few numbers there that are interpolated over the horizon.

  Written after the models NBEATS, NBEATSx and NHITS of neuralforecast
  (Nixtla, Apache License 2.0), so that they compute the same with the same
  weights; also in that the first two linear layers of a block have no
  activation between them. Goldens: src/neuralforecast_goldens.py.

  Not here: weights shared between the blocks of a stack, the bases other
  than polynomials and Legendre polynomials. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, NeuralNets, NeuralLayers, NeuralTraining, NeuralSeries;

type
  TBeatsStack = (stIdentity, stTrend, stSeasonality, stExogenous);

  TBeatsOptions = record
    Stacks: array of TBeatsStack;    { identity, trend, seasonality }
    Blocks: Integer;             { in each stack: 1 }
    Width, Layers: Integer;      { of each block: 512, 3 }
    Activation: TUnaryKind;      { ukRelu }
    Dropout: Double;             { 0 }
    Degree: Integer;             { of the trend: 2 }
    Legendre: Boolean;           { instead of powers of the time }
    Harmonics: Integer;          { 2 }
  end;

  TInterpolation = (ipNearest, ipLinear, ipCubic);

  THitsOptions = record
    { One for each stack: how many values are pooled, 2 2 1, and for how many
      steps of the horizon there is one number, 4 2 1 }
    Pool, Every: TIntArray;
    AveragePool: Boolean;        { instead of the largest value }
    Interpolation: TInterpolation;   { ipLinear }
    Blocks, Width, Layers: Integer;  { 1, 512, 3 }
    Activation: TUnaryKind;
    Dropout: Double;
  end;

  { Common to both: residuals and the sum }
  TStackForecaster = class(TForecaster)
  private
    FBlocks: array of TSequential;
    FParts: TTensors;
    FInputs: Integer;
    { What a block sees next to the past, and what it makes of its numbers;
      Forecast is [B, H, Q] }
    function Seen(G: TGraph; Block: Integer; Residual, Past, Known, Static:
      TTensor): TTensor; virtual; abstract;
    procedure Explain(G: TGraph; Block: Integer; Theta, Known, Static:
      TTensor; out Backcast, Forecast: TTensor); virtual; abstract;
    procedure AddBlock(Inputs, Outputs, Width, Layers: Integer; Activation:
      TUnaryKind; Dropout: Double);
  public
    function Forward(G: TGraph; const Batch: TSeriesBatch): TTensor;
      override;
    { What the last Forward was the sum of: the last value, then a tensor
      [B, H, Q] for each block. Freed with G. }
    property Parts: TTensors read FParts;
  end;

  TBeatsForecaster = class(TStackForecaster)
  private
    FKinds: array of TBeatsStack;
    { [functions, W] and [functions, H] }
    FBack, FAhead: array of TTensor;
    function Seen(G: TGraph; Block: Integer; Residual, Past, Known, Static:
      TTensor): TTensor; override;
    procedure Explain(G: TGraph; Block: Integer; Theta, Known, Static:
      TTensor; out Backcast, Forecast: TTensor); override;
  public
    constructor Create(Data: TSeriesData; ALoss: TLoss; const Options:
      TBeatsOptions);
    destructor Destroy; override;
  end;

  THitsForecaster = class(TStackForecaster)
  private
    FOptions: THitsOptions;
    FStackOf: TIntArray;
    FSpread: array of TTensor;   { [numbers, H] for each stack }
    function Pooled(G: TGraph; X: TTensor; Width: Integer): TTensor;
    function Seen(G: TGraph; Block: Integer; Residual, Past, Known, Static:
      TTensor): TTensor; override;
    procedure Explain(G: TGraph; Block: Integer; Theta, Known, Static:
      TTensor; out Backcast, Forecast: TTensor); override;
  public
    constructor Create(Data: TSeriesData; ALoss: TLoss; const Options:
      THitsOptions);
    destructor Destroy; override;
  end;

function NewBeatsOptions: TBeatsOptions;
function NewHitsOptions: THitsOptions;

{ What torch.nn.functional.interpolate does, as a matrix [From, Into] }
function InterpolationMatrix(From, Into: Integer; Kind: TInterpolation):
  TTensor;

implementation

uses
  Math;

{ ---- The common part ---- }

procedure TStackForecaster.AddBlock(Inputs, Outputs, Width, Layers: Integer;
  Activation: TUnaryKind; Dropout: Double);
var
  Block: TSequential;
  I: Integer;
begin
  if (Width < 1) or (Layers < 1) then
    raise ENeuralError.Create('a block has one layer or more');
  Block := TSequential.Create([TLinear.Create(Inputs, Width)]);
  { the number of the block, as in the names of neuralforecast }
  Own('blocks.' + IntToStr(Length(FBlocks)) + '.layers', Block);
  SetLength(FBlocks, Length(FBlocks) + 1);
  FBlocks[High(FBlocks)] := Block;
  for I := 1 to Layers do
  begin
    Block.Append(TLinear.Create(Width, Width));
    Block.Append(TActivation.Create(Activation));
    if Dropout > 0.0 then
      Block.Append(TDropout.Create(Dropout));
  end;
  { no activation at the end, as the block may give negative numbers }
  Block.Append(TLinear.Create(Width, Outputs));
end;

function TStackForecaster.Forward(G: TGraph; const Batch: TSeriesBatch):
  TTensor;
var
  Residual, Back, Ahead, Static: TTensor;
  Order: TIntArray;
  I, W: Integer;
begin
  W := SeriesShape.Window;
  { the original shows the past to its blocks in reverse, the latest value
    first }
  Order := nil;
  SetLength(Order, W);
  for I := 0 to W - 1 do
    Order[I] := W - 1 - I;
  Residual := G.Select(Batch.History, 1, Order);
  Static := StaticInputs(G, Batch);
  { the first forecast is the last known value, for every step ahead }
  Result := G.Expand(G.Unsqueeze(G.Slice(Batch.History, 1, W - 1, 1), 2),
    [Batch.Rows, SeriesShape.Horizon, Loss.Width]);
  FParts := TTensors.Create(Result);
  for I := 0 to High(FBlocks) do
  begin
    { a block explains a part of the past and says what follows from it }
    Explain(G, I, FBlocks[I].Forward(G, Seen(G, I, Residual, Batch.Past,
      Batch.Known, Static)), Batch.Known, Static, Back, Ahead);
    { the next block sees only what is left over }
    Residual := G.Sub(Residual, Back);
    Result := G.Add(Result, Ahead);
    { the parts are kept, so that the forecast can be taken apart }
    FParts := Concat(FParts, TTensors.Create(Ahead));
  end;
  if Loss.Width = 1 then
    Result := G.Squeeze(Result, 2);
end;

procedure CheckSingle(const Form: TSeriesShape; const Name: string);
begin
  if Form.Channels > 1 then
    raise ENeuralError.Create(Name + ': takes one series at a time');
end;

{ ---- N-BEATS ---- }

function NewBeatsOptions: TBeatsOptions;
begin
  Result := Default(TBeatsOptions);
  { the usual order: anything, then a trend, then a season }
  SetLength(Result.Stacks, 3);
  Result.Stacks[0] := stIdentity;
  Result.Stacks[1] := stTrend;
  Result.Stacks[2] := stSeasonality;
  Result.Blocks := 1;
  Result.Width := 512;
  Result.Layers := 3;
  Result.Activation := ukRelu;
  Result.Degree := 2;
  Result.Harmonics := 2;
end;

{ [Degree + 1, Count] }
function TrendRows(Count, Degree: Integer; Legendre: Boolean): TTensor;
var
  I, K: Integer;
  X, Before, Now, Next: Double;
begin
  Result := TTensor.Create([Degree + 1, Count]);
  for I := 0 to Count - 1 do
  begin
    { the time from 0 to just below 1 }
    X := I / Count;
    if Legendre then
    begin
      { the polynomials of Legendre belong to the range from -1 to 1 }
      X := -1.0;
      if Count > 1 then
        X := -1.0 + 2.0 * I / (Count - 1);
    end;
    Before := 0.0;
    Now := 1.0;
    for K := 0 to Degree do
    begin
      { row K holds the power K of the time }
      Result.Data[K * Count + I] := Now;
      if Legendre then
        { the next polynomial of Legendre from the two before }
        Next := ((2 * K + 1) * X * Now - K * Before) / (K + 1)
      else
        Next := Now * X;
      Before := Now;
      Now := Next;
    end;
  end;
end;

{ Cosines, then sines, of 1 and Frequencies - 1 more periods }
function SeasonRows(Count, Horizon, Harmonics, Frequencies, Direction:
  Integer): TTensor;
var
  I, K: Integer;
  Frequency, Angle: Double;
begin
  Result := TTensor.Create([2 * Frequencies, Count]);
  for K := 0 to Frequencies - 1 do
  begin
    Frequency := 0.0;
    { the first pair is constant: a cosine of 1 and a sine of 0 }
    if K > 0 then
      Frequency := (Harmonics + K - 1) / Harmonics;
    for I := 0 to Count - 1 do
    begin
      { one period is as long as the horizon; the past runs in the other
        direction }
      Angle := Direction * 2.0 * Pi * I / Horizon * Frequency;
      Result.Data[K * Count + I] := Cos(Angle);
      Result.Data[(Frequencies + K) * Count + I] := Sin(Angle);
    end;
  end;
end;

constructor TBeatsForecaster.Create(Data: TSeriesData; ALoss: TLoss;
  const Options: TBeatsOptions);  { entry point }
var
  Kind: TBeatsStack;
  Form: TSeriesShape;
  I, N, Count, Outputs, Fixed: Integer;
begin
  inherited Create(Data, ALoss);
  Form := SeriesShape;
  CheckSingle(Form, 'TBeatsForecaster');
  if (Length(Options.Stacks) = 0) or (Options.Blocks < 1) or
    (Options.Degree < 0) or (Options.Harmonics < 1) then
    raise ENeuralError.Create('TBeatsForecaster: a setting is out of range');
  MakeEmbeddings;
  Fixed := StaticWidth;
  { all that a block can see, in one row }
  FInputs := Form.Window * (1 + Form.Past) + Form.Known * (Form.Window +
    Form.Horizon) + Fixed;
  for Kind in Options.Stacks do
    for I := 1 to Options.Blocks do
    begin
      N := Length(FKinds);
      SetLength(FKinds, N + 1);
      SetLength(FBack, N + 1);
      SetLength(FAhead, N + 1);
      FKinds[N] := Kind;
      Outputs := 0;
      case Kind of
        stIdentity:
          { every step of the past and the future gets its own number }
          Outputs := Form.Window + Form.Horizon * Loss.Width;
        stTrend:
          begin
            FBack[N] := TrendRows(Form.Window, Options.Degree,
              Options.Legendre);
            FAhead[N] := TrendRows(Form.Horizon, Options.Degree,
              Options.Legendre);
            { the numbers for the past, and those for each number of the loss
              }
            Outputs := (Options.Degree + 1) * (1 + Loss.Width);
          end;
        stSeasonality:
          begin
            { as many frequencies as the horizon can tell apart }
            Count := (Options.Harmonics * Form.Horizon + 1) div 2 -
              (Options.Harmonics - 1);
            if Count < 1 then
              raise ENeuralError.Create('TBeatsForecaster: the horizon is ' +
                'too short for a season');
            FBack[N] := SeasonRows(Form.Window, Form.Horizon,
              Options.Harmonics, Count, -1);
            FAhead[N] := SeasonRows(Form.Horizon, Form.Horizon,
              Options.Harmonics, Count, 1);
            Outputs := 2 * Count * (1 + Loss.Width);
          end;
        stExogenous:
          begin
            if (Form.Known + Fixed = 0) or (Loss.Width > 1) then
              raise ENeuralError.Create('TBeatsForecaster: an exogenous ' +
                'stack needs known or static features and a loss with one ' +
                'number');
            { a factor for each feature, one set for the past and one for the
              future }
            Outputs := 2 * (Form.Known + Fixed);
          end;
      end;
      AddBlock(FInputs, Outputs, Options.Width, Options.Layers,
        Options.Activation, Options.Dropout);
    end;
end;

destructor TBeatsForecaster.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FBack) do
  begin
    { the rows of functions are fixed, so they are no parameters }
    FBack[I].Free;
    FAhead[I].Free;
  end;
  inherited Destroy;
end;

{ Tensors in one row for each window, side by side }
function Flat(G: TGraph; const Tables: array of TTensor): TTensor;
var
  Parts: TTensors;
  T: TTensor;
begin
  Parts := nil;
  { a kind of feature that is missing is left out }
  for T in Tables do
    if T <> nil then
      Parts := Concat(Parts, TTensors.Create(G.Reshape(T, [T.Shape[0],
        -1])));
  if Length(Parts) = 1 then
    Result := Parts[0]
  else
    Result := G.Concat(Parts, 1);
end;

function TBeatsForecaster.Seen(G: TGraph; Block: Integer; Residual, Past,
  Known, Static: TTensor): TTensor;
begin
  Result := Flat(G, [Residual, Past, Known, Static]);
end;

procedure TBeatsForecaster.Explain(G: TGraph; Block: Integer; Theta, Known,
  Static: TTensor; out Backcast, Forecast: TTensor);
var
  Form: TSeriesShape;
  Rows, N: Integer;
  Table: TTensor;
begin
  Form := SeriesShape;
  Rows := Theta.Shape[0];
  case FKinds[Block] of
    stIdentity:
      begin
        Backcast := G.Slice(Theta, 1, 0, Form.Window);
        { the first numbers belong to the past, the rest to the horizon }
        Forecast := G.Reshape(G.Slice(Theta, 1, Form.Window, Form.Horizon *
          Loss.Width), [Rows, Form.Horizon, Loss.Width]);
      end;
    stTrend, stSeasonality:
      begin
        N := FBack[Block].Shape[0];
        { a sum of the functions, with the numbers of the block as factors }
        Backcast := G.MatMul(G.Slice(Theta, 1, 0, N), FBack[Block]);
        Forecast := G.Reshape(G.Slice(Theta, 1, N, N * Loss.Width), [Rows,
          N, Loss.Width]);
        Forecast := G.MatMul(G.Transpose(FAhead[Block]), Forecast);
      end;
    else
      begin
        { the features are the functions: [B, W + H, N] }
        Table := Known;
        if Static <> nil then
        begin
          { static features are the same at every step }
          Table := G.Expand(G.Unsqueeze(Static, 1), [Rows, Form.Window +
            Form.Horizon, Static.Shape[1]]);
          if Known <> nil then
            Table := G.Concat([Known, Table], 2);
        end;
        N := Table.Shape[2];
        { the first set of numbers belongs to the horizon, the second one to
          the past }
        Table := G.MatMul(Table, G.Stack([G.Slice(Theta, 1, N, N),
          G.Slice(Theta, 1, 0, N)], 2));
        Backcast := G.Squeeze(G.Slice(G.Slice(Table, 1, 0, Form.Window), 2,
          0, 1), 2);
        Forecast := G.Slice(G.Slice(Table, 1, Form.Window, Form.Horizon), 2,
          1, 1);
      end;
  end;
end;

{ ---- N-HiTS ---- }

function NewHitsOptions: THitsOptions;
begin
  Result := Default(THitsOptions);
  { coarse pools first, so that the first stacks see only slow changes }
  Result.Pool := TIntArray.Create(2, 2, 1);
  Result.Every := TIntArray.Create(4, 2, 1);
  Result.Interpolation := ipLinear;
  Result.Blocks := 1;
  Result.Width := 512;
  Result.Layers := 3;
  Result.Activation := ukRelu;
end;

function InterpolationMatrix(From, Into: Integer; Kind: TInterpolation):
  TTensor;  { entry point }
const
  cBend = -0.75;                 { as in PyTorch }
var
  I, First: Integer;
  Place, Share: Double;

  procedure Put(Index: Integer; Weight: Double);
  begin
    { a place beyond the ends takes the value at the end }
    Index := Math.EnsureRange(Index, 0, From - 1) * Into + I;
    Result.Data[Index] := Result.Data[Index] + Weight;
  end;

  function Cubic(X: Double): Double;
  begin
    X := Abs(X);
    { the usual curve through four neighbours, by their distance }
    if X <= 1.0 then
      Result := ((cBend + 2.0) * X - (cBend + 3.0)) * X * X + 1.0
    else
      Result := ((X - 5.0) * X + 8.0) * X * cBend - 4.0 * cBend;
  end;

begin
  if (From < 1) or (Into < 1) then
    raise ENeuralError.Create('InterpolationMatrix: sizes are 1 or more');
  Result := TTensor.Create([From, Into]);
  for I := 0 to Into - 1 do
  begin
    { the middle of each new place in units of the old ones }
    Place := (I + 0.5) * From / Into - 0.5;
    case Kind of
      ipNearest:
        Put(I * From div Into, 1.0);
      ipLinear:
        begin
          { before the middle of the first place its value goes on }
          Place := Math.Max(Place, 0.0);
          First := Floor(Place);
          { the closer neighbour gets the larger share }
          Put(First, 1.0 - (Place - First));
          Put(First + 1, Place - First);
        end;
      ipCubic:
        begin
          First := Floor(Place);
          Share := Place - First;
          { two neighbours on either side }
          Put(First - 1, Cubic(Share + 1.0));
          Put(First, Cubic(Share));
          Put(First + 1, Cubic(1.0 - Share));
          Put(First + 2, Cubic(2.0 - Share));
        end;
    end;
  end;
end;

constructor THitsForecaster.Create(Data: TSeriesData; ALoss: TLoss;
  const Options: THitsOptions);  { entry point }
var
  Form: TSeriesShape;
  Stack, I, Past, Ahead, Numbers: Integer;
begin
  inherited Create(Data, ALoss);
  Form := SeriesShape;
  CheckSingle(Form, 'THitsForecaster');
  if (Length(Options.Pool) = 0) or (Length(Options.Pool) <> Length(
    Options.Every)) or (Options.Blocks < 1) then
    raise ENeuralError.Create('THitsForecaster: Pool and Every have one ' +
      'number for each stack');
  FOptions := Options;
  MakeEmbeddings;
  SetLength(FSpread, Length(Options.Pool));
  for Stack := 0 to High(Options.Pool) do
  begin
    if (Options.Pool[Stack] < 1) or (Options.Every[Stack] < 1) then
      raise ENeuralError.Create('THitsForecaster: Pool and Every are 1 or ' +
        'more');
    { rounded up, as the last pool may be shorter }
    Past := (Form.Window - 1) div Options.Pool[Stack] + 1;
    Ahead := (Form.Window + Form.Horizon - 1) div Options.Pool[Stack] + 1;
    { so few numbers describe the whole horizon; the rest is interpolated }
    Numbers := Math.Max(1, Form.Horizon div Options.Every[Stack]);
    FSpread[Stack] := NeuralBeats.InterpolationMatrix(Numbers, Form.Horizon,
      Options.Interpolation);
    for I := 1 to Options.Blocks do
    begin
      { which stack each block belongs to }
      FStackOf := Concat(FStackOf, TIntArray.Create(Stack));
      AddBlock(Past * (1 + Form.Past) + Ahead * Form.Known + StaticWidth,
        Form.Window + Numbers * Loss.Width, Options.Width, Options.Layers,
        Options.Activation, Options.Dropout);
    end;
  end;
end;

destructor THitsForecaster.Destroy;
var
  T: TTensor;
begin
  { fixed tables, not parameters }
  for T in FSpread do
    T.Free;
  inherited Destroy;
end;

{ X [B, steps, columns], over the steps; the last pool may be shorter }
function THitsForecaster.Pooled(G: TGraph; X: TTensor; Width: Integer):
  TTensor;
var
  Weights: TTensor;
  I, Steps, Last: Integer;
begin
  { nothing to do for a width of 1 }
  if (X = nil) or (Width = 1) then
    Exit(X);
  { the pools run along the last axis }
  X := G.Transpose(X);
  if not FOptions.AveragePool then
    Exit(G.Transpose(G.MaxPool1d(X, Width, Width, 0, 1, True)));
  Steps := X.Shape[2];
  Weights := G.Zeros([Steps, (Steps - 1) div Width + 1]);
  for I := 0 to Steps - 1 do
  begin
    { the end of this pool, at most the end of the steps }
    Last := Math.Min(Steps, (I div Width + 1) * Width);
    { every step in a pool counts the same }
    Weights.Data[I * Weights.Shape[1] + I div Width] := 1.0 / (Last - I div
      Width * Width);
  end;
  Result := G.Transpose(G.MatMul(X, Weights));
end;

function THitsForecaster.Seen(G: TGraph; Block: Integer; Residual, Past,
  Known, Static: TTensor): TTensor;
var
  Width: Integer;
begin
  Width := FOptions.Pool[FStackOf[Block]];
  Result := Flat(G, [Pooled(G, G.Unsqueeze(Residual, 2), Width), Pooled(G,
    Past, Width), Pooled(G, Known, Width), Static]);
end;

procedure THitsForecaster.Explain(G: TGraph; Block: Integer; Theta, Known,
  Static: TTensor; out Backcast, Forecast: TTensor);
var
  Spread: TTensor;
begin
  Spread := FSpread[FStackOf[Block]];
  Backcast := G.Slice(Theta, 1, 0, SeriesShape.Window);
  Forecast := G.Reshape(G.Slice(Theta, 1, SeriesShape.Window, Spread.Shape[0]
    * Loss.Width), [Theta.Shape[0], Loss.Width, Spread.Shape[0]]);
  { from the few numbers to all steps of the horizon }
  Forecast := G.Transpose(G.MatMul(Forecast, Spread));
end;

end.
