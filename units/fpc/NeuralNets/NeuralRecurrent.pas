unit NeuralRecurrent;

{ Recurrent networks: RNN, LSTM and GRU as torch.nn.RNN, LSTM and GRU with
  batch_first=True. Chapter 12 of "Modern Time Series Forecasting with
  Python" (2nd edition). Independent code.

      Net := TRecurrent.Create(rkLstm, 3, 32, 2);
      Seen := Net.Forward(G, X, Held);    // [batch, time, 32]

  Held is empty for a start from zeros, and holds the last state
  afterwards, so that a decoder can go on from there.

  Goldens: src/neuralnets_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, NeuralNets, NeuralLayers;

type
  TRecurrentKind = (rkRnn, rkLstm, rkGru);

  { One [batch, hidden] for each layer; with two directions the one that
    runs forward, then the one that runs backward. Cell is for rkLstm. }
  TRecurrentState = record
    Hidden, Cell: TTensors;
  end;

  TRecurrent = class(TModule)
  private
    FKind: TRecurrentKind;
    FInputs, FHidden, FLayers, FDirections: Integer;
    FDropout: Double;
    FRelu: Boolean;
    { for each layer and direction: input weights, hidden weights, biases }
    FWeights: array of array[0..3] of TTensor;
    function Run(G: TGraph; X: TTensor; Cell: Integer; Backward: Boolean;
      var H, C: TTensor): TTensor;
  public
    { Dropout between the layers. Relu instead of tanh, for rkRnn. }
    constructor Create(AKind: TRecurrentKind; AInputs, AHidden: Integer;
      ALayers: Integer = 1; ABidirectional: Boolean = False;
      ADropout: Double = 0.0; ARelu: Boolean = False);
    { X [batch, time, inputs]; the result [batch, time, hidden * directions]
      has the hidden state of the last layer at every step }
    function Forward(G: TGraph; X: TTensor; var Held: TRecurrentState):
      TTensor;
    { torch's h_n and c_n: [layers * directions, batch, hidden] }
    function StackOf(G: TGraph; const Parts: TTensors): TTensor;
    property Kind: TRecurrentKind read FKind;
    property HiddenSize: Integer read FHidden;
    property Directions: Integer read FDirections;
  end;

{ A state of zeros }
function EmptyState: TRecurrentState;

implementation

function EmptyState: TRecurrentState;
begin
  Result := Default(TRecurrentState);
end;

constructor TRecurrent.Create(AKind: TRecurrentKind; AInputs, AHidden,
  ALayers: Integer; ABidirectional: Boolean; ADropout: Double;
  ARelu: Boolean);
const
  { how many blocks of weights each kind has: plain, LSTM, GRU }
  cGates: array[TRecurrentKind] of Integer = (1, 4, 3);
var
  Layer, D, N, K, Wide: Integer;
  Tail: string;
begin
  inherited Create;
  if (AInputs < 1) or (AHidden < 1) or (ALayers < 1) then
    raise ENeuralError.Create('TRecurrent: sizes are 1 or more');
  if not ((ADropout >= 0.0) and (ADropout < 1.0)) then
    raise ENeuralError.Create('TRecurrent: the dropout is from 0 to below 1');
  FKind := AKind;
  FInputs := AInputs;
  FHidden := AHidden;
  FLayers := ALayers;
  FDirections := 1 + Ord(ABidirectional);
  FDropout := ADropout;
  FRelu := ARelu;
  SetLength(FWeights, FLayers * FDirections);
  { all gates lie in one matrix, one below the other }
  Wide := cGates[FKind] * FHidden;
  for Layer := 0 to FLayers - 1 do
    for D := 0 to FDirections - 1 do
    begin
      { the number counts the layers, and within them the directions }
      N := Layer * FDirections + D;
      Tail := '_l' + IntToStr(Layer);
      if D = 1 then
        { the names of PyTorch, so that its weights can be loaded }
        Tail := Tail + '_reverse';
      { the first layer sees the inputs, later ones the layer below, from both
        directions }
      if Layer = 0 then
        FWeights[N][0] := NewParameter('weight_ih' + Tail, [Wide, FInputs])
      else
        FWeights[N][0] := NewParameter('weight_ih' + Tail, [Wide, FHidden *
          FDirections]);
      FWeights[N][1] := NewParameter('weight_hh' + Tail, [Wide, FHidden]);
      FWeights[N][2] := NewParameter('bias_ih' + Tail, [Wide]);
      FWeights[N][3] := NewParameter('bias_hh' + Tail, [Wide]);
      for K := 0 to 3 do
        { the distribution of PyTorch }
        NeuralLayers.InitUniform(FWeights[N][K], -1.0 / Sqrt(FHidden),
          1.0 / Sqrt(FHidden));
    end;
end;

function TRecurrent.Run(G: TGraph; X: TTensor; Cell: Integer;
  Backward: Boolean; var H, C: TTensor): TTensor;
var
  All, Now, Past, Gates, Fresh, Keep: TTensor;
  Seen: TTensors;
  Steps, Step, T: Integer;

  function Part(From: TTensor; Index: Integer): TTensor;
  begin
    { the block of one gate }
    Result := G.Slice(From, 1, Index * FHidden, FHidden);
  end;

begin
  Steps := X.Shape[1];
  { the inputs of all steps at once }
  All := G.Linear(X, FWeights[Cell][0], FWeights[Cell][2]);
  Seen := nil;
  SetLength(Seen, Steps);
  for Step := 0 to Steps - 1 do
  begin
    { the reversed network starts with the last step }
    T := Step;
    if Backward then
      T := Steps - 1 - Step;
    Now := G.Squeeze(G.Slice(All, 1, T, 1), 1);
    { what the last step hands on }
    Past := G.Linear(H, FWeights[Cell][1], FWeights[Cell][3]);
    case FKind of
      rkRnn:
        if FRelu then
          H := G.Relu(G.Add(Now, Past))
        else
          H := G.Tanh(G.Add(Now, Past));
      rkLstm:
        begin
          { input, forget, cell, output }
          Now := G.Add(Now, Past);
          Gates := G.Sigmoid(Now);
          { forget a part of the memory and add a part of the new content }
          C := G.Add(G.Mul(Part(Gates, 1), C), G.Mul(Part(Gates, 0),
            G.Tanh(Part(Now, 2))));
          { show a part of the memory }
          H := G.Mul(Part(Gates, 3), G.Tanh(C));
        end;
      rkGru:
        begin
          { reset, update, new }
          Gates := G.Sigmoid(G.Add(Now, Past));
          { the reset gate decides how much of the past goes into the new
            content }
          Fresh := G.Tanh(G.Add(Part(Now, 2), G.Mul(Part(Gates, 0),
            Part(Past, 2))));
          Keep := Part(Gates, 1);
          { Keep * H + (1 - Keep) * Fresh }
          H := G.Add(Fresh, G.Mul(Keep, G.Sub(H, Fresh)));
        end;
    end;
    { stored at the place of the step, also when it runs backwards }
    Seen[T] := H;
  end;
  Result := G.Stack(Seen, 1);
end;

function TRecurrent.Forward(G: TGraph; X: TTensor; var Held:
  TRecurrentState): TTensor;  { entry point }
var
  Next: TRecurrentState;
  Both: array[0..1] of TTensor;
  H, C: TTensor;
  Layer, D, N: Integer;
begin
  if (Length(X.Shape) <> 3) or (X.Shape[2] <> FInputs) or (X.Shape[1] = 0)
    then
    raise ENeuralError.CreateFmt('TRecurrent: %d inputs, but the shape %s',
      [FInputs, X.ShapeText]);
  Next := EmptyState;
  SetLength(Next.Hidden, Length(FWeights));
  if FKind = rkLstm then
    SetLength(Next.Cell, Length(FWeights));
  { either no state at all, or one for each cell }
  if (Held.Hidden <> nil) and (Length(Held.Hidden) <> Length(FWeights)) or
    (Held.Hidden <> nil) and (FKind = rkLstm) and (Length(Held.Cell) <>
    Length(FWeights)) then
    raise ENeuralError.Create('TRecurrent: the state is that of another ' +
      'network');
  Result := X;
  for Layer := 0 to FLayers - 1 do
  begin
    { dropout lies between the layers, not after the last one }
    if Layer > 0 then
      Result := G.Dropout(Result, FDropout);
    for D := 0 to FDirections - 1 do
    begin
      N := Layer * FDirections + D;
      C := nil;
      if Held.Hidden <> nil then
      begin
        H := Held.Hidden[N];
        if FKind = rkLstm then
          C := Held.Cell[N];
      end
      else
      begin
        { without a given state it starts with zeros }
        H := G.Zeros([X.Shape[0], FHidden]);
        if FKind = rkLstm then
          C := G.Zeros([X.Shape[0], FHidden]);
      end;
      Both[D] := Run(G, Result, N, D = 1, H, C);
      Next.Hidden[N] := H;
      if FKind = rkLstm then
        Next.Cell[N] := C;
    end;
    if FDirections = 2 then
      { both directions side by side }
      Result := G.Concat(Both, 2)
    else
      Result := Both[0];
  end;
  { the caller gets the state after the last step, to go on from there }
  Held := Next;
end;

function TRecurrent.StackOf(G: TGraph; const Parts: TTensors): TTensor;
begin
  Result := G.Stack(Parts, 0);
end;

end.
