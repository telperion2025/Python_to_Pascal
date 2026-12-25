unit NeuralLayers;

{ The building blocks of neural networks: modules that own their
  parameters, as torch.nn has them. Chapters 11 and 12 of "Modern Time
  Series Forecasting with Python" (2nd edition). Independent code.

      NeuralLayers.ManualSeed(42);
      Net := TSequential.Create([TLinear.Create(24, 32),
        TActivation.Create(ukRelu), TLinear.Create(32, 1)]);
      Y := Net.Forward(G, X);

  A module frees its parameters and the modules in it. ParameterNames and
  their order are those of state_dict() in PyTorch, so that weights can be
  carried over. SaveWeights and LoadWeights use a JSON file with a name, a
  shape and the values for each parameter.

  New modules draw their first weights from one generator for the program
  (ManualSeed), with the distributions of PyTorch but other numbers. It must
  not be used by several threads at once.

  Goldens: src/neuralnets_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, NumpyRandom, NeuralNets;

type
  TTensor = NeuralNets.TTensor;
  TTensors = NeuralNets.TTensors;
  TGraph = NeuralNets.TGraph;
  TDoubleArray = PyTypes.TDoubleArray;
  TIntArray = PyTypes.TIntArray;
  TStringArray = PyTypes.TStringArray;

  TModule = class
  private
    FNames: TStringArray;        { of parameters and modules, '' for the
                                   first kind of entry below }
    FTensors: TTensors;          { nil for a module }
    FModules: array of TModule;  { nil for a parameter }
    FTrained: array of Boolean;
    function AddEntry(const Name: string; Tensor: TTensor; Module: TModule;
      Trained: Boolean): Integer;
    procedure Collect(const Prefix: string; All: Boolean;
      var Names: TStringArray; var Tensors: TTensors);
  protected
    { A new parameter of zeros, owned by this module }
    function NewParameter(const Name: string; const Shape: array of
      Integer): TTensor;
    { Values that are kept with the weights but not trained }
    function NewBuffer(const Name: string; const Shape: array of Integer):
      TTensor;
    { From now on this module owns the other one }
    procedure Own(const Name: string; Module: TModule);
  public
    destructor Destroy; override;
    { All that is trained, of the modules in this one as well }
    function Parameters: TTensors;
    function ParameterNames: TStringArray;
    function ParameterCount: Integer;
    { Parameters and buffers: state_dict() }
    function State: TTensors;
    function StateNames: TStringArray;
    procedure ClearGrads;
    { All values of State in one row, and back again }
    function Snapshot: TDoubleArray;
    procedure Restore(const Values: TDoubleArray);
    procedure SaveWeights(const FileName: string);
    procedure LoadWeights(const FileName: string);
  end;

  { A module that turns one tensor into another }
  TLayer = class(TModule)
  public
    function Forward(G: TGraph; X: TTensor): TTensor; virtual; abstract;
  end;

  { X * Weight' + Bias over the last axis }
  TLinear = class(TLayer)
  public
    Weight, Bias: TTensor;       { Bias may be nil }
    constructor Create(Inputs, Outputs: Integer; WithBias: Boolean = True);
    function Forward(G: TGraph; X: TTensor): TTensor; override;
  end;

  { A row of Width numbers for each of Count categories }
  TEmbedding = class(TModule)
  public
    Weight: TTensor;
    constructor Create(Count, Width: Integer);
    { The result has the axes of Shape, then Width }
    function Forward(G: TGraph; const Indices: TIntArray; const Shape: array
      of Integer): TTensor;
  end;

  TActivation = class(TLayer)
  private
    FKind: TUnaryKind;
    FParameter: Double;
  public
    constructor Create(AKind: TUnaryKind; AParameter: Double = 0.0);
    function Forward(G: TGraph; X: TTensor): TTensor; override;
  end;

  TDropout = class(TLayer)
  private
    FShare: Double;
  public
    constructor Create(AShare: Double);
    function Forward(G: TGraph; X: TTensor): TTensor; override;
  end;

  { Over the last axis or the last few }
  TLayerNorm = class(TLayer)
  private
    FAxes: Integer;
    FEpsilon: Double;
  public
    Weight, Bias: TTensor;
    constructor Create(const Shape: array of Integer; Epsilon: Double =
      1e-5);
    function Forward(G: TGraph; X: TTensor): TTensor; override;
  end;

  { X [batch, channels] or [batch, channels, length]: each channel over the
    batch while Training, by the running mean and variance otherwise }
  TBatchNorm1d = class(TLayer)
  private
    FMomentum, FEpsilon: Double;
  public
    Weight, Bias, RunningMean, RunningVar: TTensor;
    constructor Create(Channels: Integer; Momentum: Double = 0.1;
      Epsilon: Double = 1e-5);
    function Forward(G: TGraph; X: TTensor): TTensor; override;
  end;

  TPadding = (pdZeros, pdReplicate, pdCircular);

  { X [batch, channels, length] }
  TConv1d = class(TLayer)
  private
    FStride, FBefore, FAfter, FDilation, FGroups: Integer;
    FPadding: TPadding;
  public
    Weight, Bias: TTensor;
    constructor Create(Inputs, Outputs, Width: Integer; Stride: Integer = 1;
      Pad: Integer = 0; Dilation: Integer = 1; Groups: Integer = 1;
      WithBias: Boolean = True; Padding: TPadding = pdZeros);
    { Padding before only, so that no output sees what comes later }
    constructor Causal(Inputs, Outputs, Width: Integer; Dilation: Integer =
      1);
    function Forward(G: TGraph; X: TTensor): TTensor; override;
  end;

  TMaxPool1d = class(TLayer)
  private
    FWidth, FStride, FPad: Integer;
  public
    constructor Create(Width, Stride: Integer; Pad: Integer = 0);
    function Forward(G: TGraph; X: TTensor): TTensor; override;
  end;

  TAvgPool1d = class(TMaxPool1d)
  public
    function Forward(G: TGraph; X: TTensor): TTensor; override;
  end;

  { [batch, all the rest] }
  TFlatten = class(TLayer)
  public
    function Forward(G: TGraph; X: TTensor): TTensor; override;
  end;

  { One after the other; they are called '0', '1', ... }
  TSequential = class(TLayer)
  private
    FLayers: array of TLayer;
  public
    constructor Create(const Layers: array of TLayer);
    procedure Append(Layer: TLayer);
    function Forward(G: TGraph; X: TTensor): TTensor; override;
  end;

{ The generator that new modules draw from }
procedure ManualSeed(Value: UInt32);

{ ---- First weights ---- }
procedure InitUniform(T: TTensor; Low, High: Double);
procedure InitNormal(T: TTensor; Mean, StdDev: Double);
{ Glorot: by inputs and outputs, for sigmoid and tanh }
procedure InitXavierUniform(T: TTensor; Gain: Double = 1.0);
procedure InitXavierNormal(T: TTensor; Gain: Double = 1.0);
{ He: by the inputs, for ReLU and its relatives }
procedure InitKaimingUniform(T: TTensor; NegativeSlope: Double = 0.0);
procedure InitKaimingNormal(T: TTensor; NegativeSlope: Double = 0.0);

implementation

uses
  Classes, Math, Json;

var
  Generator: TNumpyRandom;

procedure ManualSeed(Value: UInt32);
begin
  { this generator belongs to the unit, so all networks share it }
  NumpyRandom.Seed(Generator, Value);
end;

procedure InitUniform(T: TTensor; Low, High: Double);  { entry point }
var
  I: Integer;
begin
  for I := 0 to T.Size - 1 do
    T.Data[I] := NumpyRandom.Uniform(Generator, Low, High);
end;

procedure InitNormal(T: TTensor; Mean, StdDev: Double);  { entry point }
var
  I: Integer;
begin
  for I := 0 to T.Size - 1 do
    T.Data[I] := NumpyRandom.Normal(Generator, Mean, StdDev);
end;

procedure Fans(T: TTensor; out Ins, Outs: Integer);
var
  I: Integer;
begin
  if Length(T.Shape) < 2 then
    raise ENeuralError.Create('this distribution is for weights with two ' +
      'axes or more');
  { PyTorch puts the outputs first }
  Outs := T.Shape[0];
  Ins := T.Shape[1];
  { a kernel counts with each of its places }
  for I := 2 to High(T.Shape) do
  begin
    Outs := Outs * T.Shape[I];
    Ins := Ins * T.Shape[I];
  end;
end;

procedure InitXavierUniform(T: TTensor; Gain: Double);  { entry point }
var
  Ins, Outs: Integer;
  Bound: Double;
begin
  Fans(T, Ins, Outs);
  { keeps the variance of values and slopes about the same from layer to layer
    }
  Bound := Gain * Sqrt(6.0 / (Ins + Outs));
  InitUniform(T, -Bound, Bound);
end;

procedure InitXavierNormal(T: TTensor; Gain: Double);  { entry point }
var
  Ins, Outs: Integer;
begin
  Fans(T, Ins, Outs);
  InitNormal(T, 0.0, Gain * Sqrt(2.0 / (Ins + Outs)));
end;

procedure InitKaimingUniform(T: TTensor; NegativeSlope: Double);
  { entry point }
var
  Ins, Outs: Integer;
  Bound: Double;
begin
  Fans(T, Ins, Outs);
  { made for Relu, which drops half of the values }
  Bound := Sqrt(6.0 / ((1.0 + Sqr(NegativeSlope)) * Ins));
  InitUniform(T, -Bound, Bound);
end;

procedure InitKaimingNormal(T: TTensor; NegativeSlope: Double);
  { entry point }
var
  Ins, Outs: Integer;
begin
  Fans(T, Ins, Outs);
  InitNormal(T, 0.0, Sqrt(2.0 / ((1.0 + Sqr(NegativeSlope)) * Ins)));
end;

{ ---- TModule ---- }

destructor TModule.Destroy;
var
  I: Integer;
begin
  { a module owns its tensors and its parts }
  for I := 0 to High(FNames) do
  begin
    FTensors[I].Free;
    FModules[I].Free;
  end;
  inherited Destroy;
end;

function TModule.AddEntry(const Name: string; Tensor: TTensor; Module:
  TModule; Trained: Boolean): Integer;
begin
  { one list for tensors and parts, in the order in which they were made }
  Result := Length(FNames);
  SetLength(FNames, Result + 1);
  SetLength(FTensors, Result + 1);
  SetLength(FModules, Result + 1);
  SetLength(FTrained, Result + 1);
  FNames[Result] := Name;
  FTensors[Result] := Tensor;
  FModules[Result] := Module;
  FTrained[Result] := Trained;
end;

function TModule.NewParameter(const Name: string; const Shape: array of
  Integer): TTensor;
begin
  Result := TTensor.Parameter(Shape);
  { trained: the optimiser changes it }
  AddEntry(Name, Result, nil, True);
end;

function TModule.NewBuffer(const Name: string; const Shape: array of
  Integer): TTensor;
begin
  Result := TTensor.Create(Shape);
  { kept with the weights, but not trained }
  AddEntry(Name, Result, nil, False);
end;

procedure TModule.Own(const Name: string; Module: TModule);
begin
  if Module <> nil then
    AddEntry(Name, nil, Module, False);
end;

{ PyTorch lists the parameters of a module before those of its parts }
procedure TModule.Collect(const Prefix: string; All: Boolean;
  var Names: TStringArray; var Tensors: TTensors);
var
  I, N: Integer;
  Kind: Boolean;
begin
  { first what is trained, then the buffers if All is set }
  for Kind := True downto False do
    for I := 0 to High(FNames) do
      if (FTensors[I] <> nil) and (FTrained[I] = Kind) and (All or Kind) then
      begin
        N := Length(Names);
        SetLength(Names, N + 1);
        SetLength(Tensors, N + 1);
        Names[N] := Prefix + FNames[I];
        Tensors[N] := FTensors[I];
      end;
  for I := 0 to High(FNames) do
    if FModules[I] <> nil then
      { the names of the parts are joined with points, as in PyTorch }
      FModules[I].Collect(Prefix + FNames[I] + '.', All, Names, Tensors);
end;

function TModule.Parameters: TTensors;
var
  Names: TStringArray;
begin
  Names := nil;
  Result := nil;
  Collect('', False, Names, Result);
end;

function TModule.ParameterNames: TStringArray;
var
  Tensors: TTensors;
begin
  Tensors := nil;
  Result := nil;
  Collect('', False, Result, Tensors);
end;

function TModule.State: TTensors;
var
  Names: TStringArray;
begin
  Names := nil;
  Result := nil;
  Collect('', True, Names, Result);
end;

function TModule.StateNames: TStringArray;
var
  Tensors: TTensors;
begin
  Tensors := nil;
  Result := nil;
  Collect('', True, Result, Tensors);
end;

function TModule.ParameterCount: Integer;
var
  T: TTensor;
begin
  Result := 0;
  for T in Parameters do
    Inc(Result, T.Size);
end;

procedure TModule.ClearGrads;
var
  T: TTensor;
begin
  { not left over from an earlier step }
  for T in Parameters do
    T.ClearGrad;
end;

function TModule.Snapshot: TDoubleArray;
var
  T: TTensor;
begin
  Result := nil;
  { the buffers too, since they belong to the state of the network }
  for T in State do
    Result := Concat(Result, T.Data);
end;

procedure TModule.Restore(const Values: TDoubleArray);  { entry point }
var
  T: TTensor;
  First: Integer;
begin
  First := 0;
  { check the number before anything changes }
  for T in State do
    Inc(First, T.Size);
  if First <> Length(Values) then
    raise ENeuralError.CreateFmt('Restore: %d values for %d places',
      [Length(Values), First]);
  First := 0;
  for T in State do
  begin
    T.Data := Copy(Values, First, T.Size);
    Inc(First, T.Size);
  end;
end;

procedure TModule.SaveWeights(const FileName: string);  { entry point }
var
  Lines: TStringList;
  Names: TStringArray;
  Tensors: TTensors;
  Text: string;
  Settings: TFormatSettings;
  I, K: Integer;
begin
  Settings := DefaultFormatSettings;
  { JSON wants a point, whatever the country settings say }
  Settings.DecimalSeparator := '.';
  Names := StateNames;
  Tensors := State;
  Lines := TStringList.Create;
  try
    Lines.LineBreak := #10;
    Lines.Add('{');
    for I := 0 to High(Names) do
    begin
      { written by hand, as the files are large and simple }
      Text := '"' + Names[I] + '": {"shape": ' + Tensors[I].ShapeText +
        ', "data": [';
      Lines.Add(Text);
      Text := '';
      for K := 0 to Tensors[I].Size - 1 do
      begin
        { 17 digits give back exactly the same number }
        Text := Text + FloatToStrF(Tensors[I].Data[K], ffGeneral, 17, 0,
          Settings);
        if K < Tensors[I].Size - 1 then
          Text := Text + ',';
        { eight numbers in a line, so that the lines do not get too long }
        if (K mod 8 = 7) or (K = Tensors[I].Size - 1) then
        begin
          Lines.Add(Text);
          Text := '';
        end;
      end;
      Text := ']}';
      if I < High(Names) then
        Text := Text + ',';
      Lines.Add(Text);
    end;
    Lines.Add('}');
    Lines.SaveToFile(FileName);
  finally
    Lines.Free;
  end;
end;

procedure TModule.LoadWeights(const FileName: string);  { entry point }
var
  Lines: TStringList;
  Root, Shape, Entry: TJsonValue;
  Names: TStringArray;
  Tensors: TTensors;
  Values, Numbers: TDoubleArray;
  I, K: Integer;

  procedure Refuse(const Why: string);
  begin
    raise ENeuralError.CreateFmt('LoadWeights: %s %s', [Names[I], Why]);
  end;

begin
  Names := StateNames;
  Tensors := State;
  Lines := TStringList.Create;
  try
    Lines.LoadFromFile(FileName);
    Root := Json.JsonParse(Lines.Text);
  finally
    Lines.Free;
  end;
  { look at everything before any weight changes }
  Values := nil;
  Shape := Default(TJsonValue);
  Entry := Default(TJsonValue);
  for I := 0 to High(Names) do
  begin
    try
      Shape := Json.JsonGet(Json.JsonGet(Root, Names[I]), 'shape');
      Entry := Json.JsonGet(Json.JsonGet(Root, Names[I]), 'data');
    except
      on Exception do
        Refuse('is missing');
    end;
    { compared as text, which has the same form as in the file }
    if Json.JsonDump(Shape) <> Tensors[I].ShapeText then
      Refuse('has another shape');
    if Length(Entry.Items) <> Tensors[I].Size then
      Refuse('has another number of values');
    Numbers := nil;
    SetLength(Numbers, Tensors[I].Size);
    for K := 0 to High(Numbers) do
      Numbers[K] := Entry.Items[K].NumberValue;
    Values := Concat(Values, Numbers);
  end;
  Restore(Values);
end;

{ ---- Layers ---- }

constructor TLinear.Create(Inputs, Outputs: Integer; WithBias: Boolean);
var
  Bound: Double;
begin
  inherited Create;
  Weight := NewParameter('weight', [Outputs, Inputs]);
  { the distribution that PyTorch has for dense layers }
  Bound := 1.0 / Sqrt(Math.Max(1, Inputs));
  InitUniform(Weight, -Bound, Bound);
  if WithBias then
  begin
    Bias := NewParameter('bias', [Outputs]);
    InitUniform(Bias, -Bound, Bound);
  end;
end;

function TLinear.Forward(G: TGraph; X: TTensor): TTensor;
begin
  Result := G.Linear(X, Weight, Bias);
end;

constructor TEmbedding.Create(Count, Width: Integer);
begin
  inherited Create;
  Weight := NewParameter('weight', [Count, Width]);
  InitNormal(Weight, 0.0, 1.0);
end;

function TEmbedding.Forward(G: TGraph; const Indices: TIntArray;
  const Shape: array of Integer): TTensor;
begin
  Result := G.Embedding(Weight, Indices, Shape);
end;

constructor TActivation.Create(AKind: TUnaryKind; AParameter: Double);
begin
  inherited Create;
  FKind := AKind;
  FParameter := AParameter;
end;

function TActivation.Forward(G: TGraph; X: TTensor): TTensor;
begin
  Result := G.Unary(X, FKind, FParameter);
end;

constructor TDropout.Create(AShare: Double);
begin
  inherited Create;
  if not ((AShare >= 0.0) and (AShare < 1.0)) then
    raise ENeuralError.Create('TDropout: the share is from 0 to below 1');
  FShare := AShare;
end;

function TDropout.Forward(G: TGraph; X: TTensor): TTensor;
begin
  Result := G.Dropout(X, FShare);
end;

constructor TLayerNorm.Create(const Shape: array of Integer;
  Epsilon: Double);
var
  I: Integer;
begin
  inherited Create;
  FAxes := Length(Shape);
  FEpsilon := Epsilon;
  Weight := NewParameter('weight', Shape);
  Bias := NewParameter('bias', Shape);
  { the factor starts at 1 and the shift at 0, so at first nothing changes }
  for I := 0 to Weight.Size - 1 do
    Weight.Data[I] := 1.0;
end;

function TLayerNorm.Forward(G: TGraph; X: TTensor): TTensor;
begin
  { after normalising, the network may choose its own scale }
  Result := G.Add(G.Mul(G.LayerNorm(X, FAxes, FEpsilon), Weight), Bias);
end;

constructor TBatchNorm1d.Create(Channels: Integer; Momentum, Epsilon:
  Double);
var
  I: Integer;
begin
  inherited Create;
  FMomentum := Momentum;
  FEpsilon := Epsilon;
  Weight := NewParameter('weight', [Channels]);
  Bias := NewParameter('bias', [Channels]);
  RunningMean := NewBuffer('running_mean', [Channels]);
  RunningVar := NewBuffer('running_var', [Channels]);
  for I := 0 to Channels - 1 do
  begin
    { the same start, and a variance of 1 until data have been seen }
    Weight.Data[I] := 1.0;
    RunningVar.Data[I] := 1.0;
  end;
end;

function TBatchNorm1d.Forward(G: TGraph; X: TTensor): TTensor;
var
  Rows, Flat, Mean, Spread, Factor, Shift: TTensor;
  Shape: TIntArray;
  I, N: Integer;
begin
  if (Length(X.Shape) < 2) or (Length(X.Shape) > 3) or (X.Shape[1] <>
    Weight.Size) then
    raise ENeuralError.CreateFmt('TBatchNorm1d: %d channels, but the shape ' +
      '%s', [Weight.Size, X.ShapeText]);
  { the channels are axis 1, everything else is repeated }
  Shape := NeuralNets.IntsOf([1, Weight.Size]);
  if Length(X.Shape) = 3 then
    Shape := NeuralNets.IntsOf([1, Weight.Size, 1]);
  Factor := G.Reshape(Weight, Shape);
  Shift := G.Reshape(Bias, Shape);
  { while training, the numbers of this batch count }
  if G.Training and not G.DropoutOnly then
  begin
    Rows := X;
    { all steps of all rows together give the numbers of a channel }
    if Length(X.Shape) = 3 then
      Rows := G.Transpose(X, 1, 2);
    Flat := G.Reshape(Rows, [-1, Weight.Size]);
    N := Flat.Shape[0];
    Mean := G.Mean(Flat, 0);
    Spread := G.Variance(Flat, 0, False, False);
    for I := 0 to Weight.Size - 1 do
    begin
      { moves slowly towards the data; the variance is that of a sample here }
      RunningMean.Data[I] := (1.0 - FMomentum) * RunningMean.Data[I] +
        FMomentum * Mean.Data[I];
      RunningVar.Data[I] := (1.0 - FMomentum) * RunningVar.Data[I] +
        FMomentum * Spread.Data[I] * N / Math.Max(1, N - 1);
    end;
  end
  else
  begin
    { for forecasts, the numbers collected during training }
    Mean := RunningMean;
    Spread := RunningVar;
  end;
  Mean := G.Reshape(Mean, Shape);
  { Epsilon keeps a constant channel from a division by 0 }
  Spread := G.Sqrt(G.Scale(G.Reshape(Spread, Shape), 1.0, FEpsilon));
  Result := G.Add(G.Mul(G.Divide(G.Sub(X, Mean), Spread), Factor), Shift);
end;

constructor TConv1d.Create(Inputs, Outputs, Width, Stride, Pad, Dilation,
  Groups: Integer; WithBias: Boolean; Padding: TPadding);
var
  Bound: Double;
begin
  inherited Create;
  if (Inputs < 1) or (Width < 1) or (Groups < 1) or (Inputs mod Groups <> 0)
    then
    raise ENeuralError.Create('TConv1d: a setting is out of range');
  FStride := Stride;
  FBefore := Pad;
  FAfter := Pad;
  FDilation := Dilation;
  FGroups := Groups;
  FPadding := Padding;
  Weight := NewParameter('weight', [Outputs, Inputs div Groups, Width]);
  Bound := 1.0 / Sqrt(Inputs div Groups * Width);
  InitUniform(Weight, -Bound, Bound);
  if WithBias then
  begin
    Bias := NewParameter('bias', [Outputs]);
    InitUniform(Bias, -Bound, Bound);
  end;
end;

constructor TConv1d.Causal(Inputs, Outputs, Width, Dilation: Integer);
begin
  { all padding in front, so that no step sees the future }
  Create(Inputs, Outputs, Width, 1, (Width - 1) * Dilation, Dilation);
  FAfter := 0;
end;

function TConv1d.Forward(G: TGraph; X: TTensor): TTensor;
var
  Places: TIntArray;
  I, N: Integer;
begin
  { zeros are what Conv1d adds itself }
  if (FPadding = pdZeros) or (FBefore + FAfter = 0) then
    Exit(G.Conv1d(X, Weight, Bias, FStride, FBefore, FAfter, FDilation,
      FGroups));
  N := X.Dim(-1);
  { the places to read, those outside included }
  Places := NeuralNets.CountUp(FBefore + N + FAfter, -FBefore);
  for I := 0 to High(Places) do
    if FPadding = pdReplicate then
      { replicate: the first and the last value are repeated }
      Places[I] := Math.EnsureRange(Places[I], 0, N - 1)
    else
      { circular: go on from the other end }
      Places[I] := (Places[I] + N) mod N;
  Result := G.Conv1d(G.Select(X, -1, Places), Weight, Bias, FStride, 0, 0,
    FDilation, FGroups);
end;

constructor TMaxPool1d.Create(Width, Stride, Pad: Integer);
begin
  inherited Create;
  FWidth := Width;
  FStride := Stride;
  FPad := Pad;
end;

function TMaxPool1d.Forward(G: TGraph; X: TTensor): TTensor;
begin
  Result := G.MaxPool1d(X, FWidth, FStride, FPad);
end;

function TAvgPool1d.Forward(G: TGraph; X: TTensor): TTensor;
begin
  Result := G.AvgPool1d(X, FWidth, FStride, FPad);
end;

function TFlatten.Forward(G: TGraph; X: TTensor): TTensor;
begin
  { everything but the rows in one axis }
  Result := G.Reshape(X, [X.Dim(0), -1]);
end;

constructor TSequential.Create(const Layers: array of TLayer);
var
  Layer: TLayer;
begin
  inherited Create;
  for Layer in Layers do
    Append(Layer);
end;

procedure TSequential.Append(Layer: TLayer);
begin
  { the layers are named by their numbers, as in PyTorch }
  Own(IntToStr(Length(FLayers)), Layer);
  SetLength(FLayers, Length(FLayers) + 1);
  FLayers[High(FLayers)] := Layer;
end;

function TSequential.Forward(G: TGraph; X: TTensor): TTensor;
var
  Layer: TLayer;
begin
  Result := X;
  for Layer in FLayers do
    Result := Layer.Forward(G, Result);
end;

initialization
  { the same weights in every run, unless the program sets its own seed }
  ManualSeed(0);
end.
