unit NeuralAttention;

{ Attention and transformers. Chapter 14 of "Modern Time Series Forecasting
  with Python" (2nd edition). Independent code; the layers with a counterpart
  in torch.nn have its parameter names and compute the same.

  TAttention lets a decoder look back over the states of an encoder, with
  one of five ways to score how well a query fits a key. TMultiHeadAttention
  is nn.MultiheadAttention, TEncoderLayer nn.TransformerEncoderLayer and
  TDecoderLayer nn.TransformerDecoderLayer, all with batch_first=True.

  A mask is a tensor of 0 and 1, and 1 means "may not look at this", as a
  Boolean mask in PyTorch. CausalMask hides the future.

  Goldens: src/neuralnets_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, NeuralNets, NeuralLayers;

type
  { dot product; divided by the root of the width; query * W * key;
    v * tanh(W1 query + W2 key); v * tanh(W [query, key]) }
  TScoring = (scDot, scScaledDot, scGeneral, scAdditive, scConcat);

  TAttention = class(TModule)
  private
    FScoring: TScoring;
    FMatrix, FScale: TTensor;
    FQuery, FValues: TLinear;
  public
    { The dot products need two equal widths }
    constructor Create(AScoring: TScoring; EncoderWidth, DecoderWidth:
      Integer);
    { Query [batch, decoder], Values [batch, time, encoder]. The result is
      [batch, encoder]; Weights [batch, time] add up to 1. }
    function Forward(G: TGraph; Query, Values: TTensor; out Weights:
      TTensor): TTensor;
  end;

  TMultiHeadAttention = class(TModule)
  private
    FWidth, FHeads: Integer;
    FDropout: Double;
    FInWeight, FInBias: TTensor;
    FOut: TLinear;
  public
    constructor Create(Width, Heads: Integer; Dropout: Double = 0.0);
    { Query [batch, m, width], Key and Value [batch, n, width]; Mask [m, n]
      or nil. Weights [batch, m, n] are the mean over the heads. }
    function Forward(G: TGraph; Query, Key, Value, Mask: TTensor;
      out Weights: TTensor): TTensor;
  end;

  { Adds sines and cosines of the place to X [batch, time, width] }
  TPositionalEncoding = class(TLayer)
  private
    FTable: TTensor;
    FDropout: Double;
  public
    constructor Create(Width: Integer; MaxLength: Integer = 5000;
      Dropout: Double = 0.0);
    destructor Destroy; override;
    function Forward(G: TGraph; X: TTensor): TTensor; override;
  end;

  TEncoderLayer = class(TModule)
  private
    FAttention: TMultiHeadAttention;
    FLinear1, FLinear2: TLinear;
    FNorm1, FNorm2: TLayerNorm;
    FKind: TUnaryKind;
    FDropout: Double;
    FNormFirst: Boolean;
  public
    constructor Create(Width, Heads: Integer; Inner: Integer = 2048;
      Dropout: Double = 0.1; Activation: TUnaryKind = ukRelu;
      NormFirst: Boolean = False);
    function Forward(G: TGraph; X, Mask: TTensor): TTensor;
  end;

  { nn.TransformerEncoder: layers of the same kind, one after the other }
  TTransformerEncoder = class(TModule)
  private
    FLayers: array of TEncoderLayer;
  public
    constructor Create(Layers, Width, Heads: Integer; Inner: Integer = 2048;
      Dropout: Double = 0.1; Activation: TUnaryKind = ukRelu;
      NormFirst: Boolean = False);
    function Forward(G: TGraph; X, Mask: TTensor): TTensor;
  end;

  TDecoderLayer = class(TModule)
  private
    FSelf, FCross: TMultiHeadAttention;
    FLinear1, FLinear2: TLinear;
    FNorm1, FNorm2, FNorm3: TLayerNorm;
    FKind: TUnaryKind;
    FDropout: Double;
    FNormFirst: Boolean;
  public
    constructor Create(Width, Heads: Integer; Inner: Integer = 2048;
      Dropout: Double = 0.1; Activation: TUnaryKind = ukRelu;
      NormFirst: Boolean = False);
    { Memory is what the encoder made; Mask hides parts of X from X }
    function Forward(G: TGraph; X, Memory, Mask: TTensor): TTensor;
  end;

{ [Size, Size] with 1 above the diagonal }
function CausalMask(G: TGraph; Size: Integer): TTensor;

{ Softmax(Q K' / sqrt(width)) V over the last two axes, any axes before }
function ScaledDotProduct(G: TGraph; Q, K, V, Mask: TTensor; Dropout: Double;
  out Weights: TTensor): TTensor;

{ sin(place / 10000^(i / width)) for even i, cos for odd: [Length, Width] }
function SinusoidTable(Count, Width: Integer): TTensor;

implementation

uses
  Math;

function CausalMask(G: TGraph; Size: Integer): TTensor;
var
  I, J: Integer;
begin
  Result := G.Zeros([Size, Size]);
  for I := 0 to Size - 1 do
    for J := I + 1 to Size - 1 do
      Result.Data[I * Size + J] := 1.0;
end;

function ScaledDotProduct(G: TGraph; Q, K, V, Mask: TTensor; Dropout: Double;
  out Weights: TTensor): TTensor;  { entry point }
begin
  Weights := G.Scale(G.MatMul(Q, G.Transpose(K)), 1.0 / Sqrt(Q.Dim(-1)));
  if Mask <> nil then
    Weights := G.MaskedFill(Weights, Mask, NegInfinity);
  Weights := G.Dropout(G.Softmax(Weights), Dropout);
  Result := G.MatMul(Weights, V);
end;

function SinusoidTable(Count, Width: Integer): TTensor;
var
  Place, I: Integer;
  Angle: Double;
begin
  Result := TTensor.Create([Count, Width]);
  for Place := 0 to Count - 1 do
    for I := 0 to Width - 1 do
    begin
      Angle := Place * Exp(-Ln(10000.0) * (I - I mod 2) / Width);
      if I mod 2 = 0 then
        Result.Data[Place * Width + I] := Sin(Angle)
      else
        Result.Data[Place * Width + I] := Cos(Angle);
    end;
end;

{ ---- TAttention ---- }

constructor TAttention.Create(AScoring: TScoring; EncoderWidth,
  DecoderWidth: Integer);  { entry point }
begin
  inherited Create;
  FScoring := AScoring;
  case FScoring of
    scDot, scScaledDot:
      if EncoderWidth <> DecoderWidth then
        raise ENeuralError.Create('TAttention: a dot product needs an ' +
          'encoder and a decoder of the same width');
    scGeneral:
      begin
        FMatrix := NewParameter('W', [DecoderWidth, EncoderWidth]);
        NeuralLayers.InitUniform(FMatrix, -0.1, 0.1);
      end;
    scAdditive:
      begin
        FScale := NewParameter('v', [DecoderWidth]);
        NeuralLayers.InitUniform(FScale, -0.1, 0.1);
        FQuery := TLinear.Create(DecoderWidth, DecoderWidth);
        Own('W_q', FQuery);
        FValues := TLinear.Create(EncoderWidth, DecoderWidth);
        Own('W_v', FValues);
      end;
    scConcat:
      begin
        FScale := NewParameter('v', [DecoderWidth]);
        NeuralLayers.InitUniform(FScale, -0.1, 0.1);
        FQuery := TLinear.Create(DecoderWidth + EncoderWidth, DecoderWidth);
        Own('W', FQuery);
      end;
  end;
end;

function TAttention.Forward(G: TGraph; Query, Values: TTensor;
  out Weights: TTensor): TTensor;
var
  Column, Scores: TTensor;
begin
  if (Length(Query.Shape) <> 2) or (Length(Values.Shape) <> 3) or
    (Query.Shape[0] <> Values.Shape[0]) then
    raise ENeuralError.CreateFmt('TAttention: a query %s for values %s',
      [Query.ShapeText, Values.ShapeText]);
  Scores := nil;
  case FScoring of
    scDot, scScaledDot, scGeneral:
      begin
        Column := Query;
        if FScoring = scGeneral then
          Column := G.MatMul(Query, FMatrix);
        Scores := G.Squeeze(G.MatMul(Values, G.Unsqueeze(Column, 2)), 2);
        if FScoring = scScaledDot then
          Scores := G.Scale(Scores, 1.0 / Sqrt(Query.Shape[1]));
      end;
    scAdditive, scConcat:
      begin
        Column := G.Unsqueeze(Query, 1);
        if FScoring = scAdditive then
          Scores := G.Add(FQuery.Forward(G, Column), FValues.Forward(G,
            Values))
        else
          Scores := FQuery.Forward(G, G.Concat([G.Expand(Column,
            [Query.Shape[0], Values.Shape[1], Query.Shape[1]]), Values], 2));
        Scores := G.Sum(G.Mul(G.Tanh(Scores), FScale), 2);
      end;
  end;
  Weights := G.Softmax(Scores);
  Result := G.Squeeze(G.MatMul(G.Unsqueeze(Weights, 1), Values), 1);
end;

{ ---- TMultiHeadAttention ---- }

constructor TMultiHeadAttention.Create(Width, Heads: Integer;
  Dropout: Double);
var
  Bound: Double;
  I: Integer;
begin
  inherited Create;
  if (Heads < 1) or (Width < 1) or (Width mod Heads <> 0) then
    raise ENeuralError.Create('TMultiHeadAttention: the width has to be a ' +
      'multiple of the number of heads');
  FWidth := Width;
  FHeads := Heads;
  FDropout := Dropout;
  FInWeight := NewParameter('in_proj_weight', [3 * Width, Width]);
  Bound := Sqrt(6.0 / (4 * Width));
  NeuralLayers.InitUniform(FInWeight, -Bound, Bound);
  FInBias := NewParameter('in_proj_bias', [3 * Width]);
  FOut := TLinear.Create(Width, Width);
  Own('out_proj', FOut);
  for I := 0 to Width - 1 do
    FOut.Bias.Data[I] := 0.0;
end;

function TMultiHeadAttention.Forward(G: TGraph; Query, Key, Value, Mask:
  TTensor; out Weights: TTensor): TTensor;

  { [batch, heads, places, width of a head] }
  function Heads(X: TTensor; Index: Integer): TTensor;
  begin
    Result := G.Linear(X, G.Slice(FInWeight, 0, Index * FWidth, FWidth),
      G.Slice(FInBias, 0, Index * FWidth, FWidth));
    Result := G.Transpose(G.Reshape(Result, [X.Shape[0], X.Shape[1], FHeads,
      FWidth div FHeads]), 1, 2);
  end;

begin
  Result := NeuralAttention.ScaledDotProduct(G, Heads(Query, 0), Heads(Key,
    1), Heads(Value, 2), Mask, FDropout, Weights);
  Weights := G.Mean(Weights, 1);
  Result := G.Reshape(G.Transpose(Result, 1, 2), [Query.Shape[0],
    Query.Shape[1], FWidth]);
  Result := FOut.Forward(G, Result);
end;

{ ---- Positions ---- }

constructor TPositionalEncoding.Create(Width, MaxLength: Integer;
  Dropout: Double);
begin
  inherited Create;
  FDropout := Dropout;
  FTable := NeuralAttention.SinusoidTable(MaxLength, Width);
end;

destructor TPositionalEncoding.Destroy;
begin
  FTable.Free;
  inherited Destroy;
end;

function TPositionalEncoding.Forward(G: TGraph; X: TTensor): TTensor;
begin
  Result := G.Dropout(G.Add(X, G.Slice(FTable, 0, 0, X.Shape[1])),
    FDropout);
end;

{ ---- Transformer layers ---- }

constructor TEncoderLayer.Create(Width, Heads, Inner: Integer;
  Dropout: Double; Activation: TUnaryKind; NormFirst: Boolean);
begin
  inherited Create;
  FKind := Activation;
  FDropout := Dropout;
  FNormFirst := NormFirst;
  FAttention := TMultiHeadAttention.Create(Width, Heads, Dropout);
  Own('self_attn', FAttention);
  FLinear1 := TLinear.Create(Width, Inner);
  Own('linear1', FLinear1);
  FLinear2 := TLinear.Create(Inner, Width);
  Own('linear2', FLinear2);
  FNorm1 := TLayerNorm.Create([Width]);
  Own('norm1', FNorm1);
  FNorm2 := TLayerNorm.Create([Width]);
  Own('norm2', FNorm2);
end;

function TEncoderLayer.Forward(G: TGraph; X, Mask: TTensor): TTensor;

  function Look(A: TTensor): TTensor;
  var
    Weights: TTensor;
  begin
    Result := G.Dropout(FAttention.Forward(G, A, A, A, Mask, Weights),
      FDropout);
  end;

  function Think(A: TTensor): TTensor;
  begin
    Result := G.Dropout(G.Unary(FLinear1.Forward(G, A), FKind), FDropout);
    Result := G.Dropout(FLinear2.Forward(G, Result), FDropout);
  end;

begin
  if FNormFirst then
  begin
    Result := G.Add(X, Look(FNorm1.Forward(G, X)));
    Result := G.Add(Result, Think(FNorm2.Forward(G, Result)));
  end
  else
  begin
    Result := FNorm1.Forward(G, G.Add(X, Look(X)));
    Result := FNorm2.Forward(G, G.Add(Result, Think(Result)));
  end;
end;

constructor TTransformerEncoder.Create(Layers, Width, Heads, Inner: Integer;
  Dropout: Double; Activation: TUnaryKind; NormFirst: Boolean);
var
  I: Integer;
begin
  inherited Create;
  SetLength(FLayers, Layers);
  for I := 0 to Layers - 1 do
  begin
    FLayers[I] := TEncoderLayer.Create(Width, Heads, Inner, Dropout,
      Activation, NormFirst);
    Own('layers.' + IntToStr(I), FLayers[I]);
  end;
end;

function TTransformerEncoder.Forward(G: TGraph; X, Mask: TTensor): TTensor;
var
  Layer: TEncoderLayer;
begin
  Result := X;
  for Layer in FLayers do
    Result := Layer.Forward(G, Result, Mask);
end;

constructor TDecoderLayer.Create(Width, Heads, Inner: Integer;
  Dropout: Double; Activation: TUnaryKind; NormFirst: Boolean);
begin
  inherited Create;
  FKind := Activation;
  FDropout := Dropout;
  FNormFirst := NormFirst;
  FSelf := TMultiHeadAttention.Create(Width, Heads, Dropout);
  Own('self_attn', FSelf);
  FCross := TMultiHeadAttention.Create(Width, Heads, Dropout);
  Own('multihead_attn', FCross);
  FLinear1 := TLinear.Create(Width, Inner);
  Own('linear1', FLinear1);
  FLinear2 := TLinear.Create(Inner, Width);
  Own('linear2', FLinear2);
  FNorm1 := TLayerNorm.Create([Width]);
  Own('norm1', FNorm1);
  FNorm2 := TLayerNorm.Create([Width]);
  Own('norm2', FNorm2);
  FNorm3 := TLayerNorm.Create([Width]);
  Own('norm3', FNorm3);
end;

function TDecoderLayer.Forward(G: TGraph; X, Memory, Mask: TTensor):
  TTensor;

  function Look(A: TTensor): TTensor;
  var
    Weights: TTensor;
  begin
    Result := G.Dropout(FSelf.Forward(G, A, A, A, Mask, Weights), FDropout);
  end;

  function LookBack(A: TTensor): TTensor;
  var
    Weights: TTensor;
  begin
    Result := G.Dropout(FCross.Forward(G, A, Memory, Memory, nil, Weights),
      FDropout);
  end;

  function Think(A: TTensor): TTensor;
  begin
    Result := G.Dropout(G.Unary(FLinear1.Forward(G, A), FKind), FDropout);
    Result := G.Dropout(FLinear2.Forward(G, Result), FDropout);
  end;

begin
  if FNormFirst then
  begin
    Result := G.Add(X, Look(FNorm1.Forward(G, X)));
    Result := G.Add(Result, LookBack(FNorm2.Forward(G, Result)));
    Result := G.Add(Result, Think(FNorm3.Forward(G, Result)));
  end
  else
  begin
    Result := FNorm1.Forward(G, G.Add(X, Look(X)));
    Result := FNorm2.Forward(G, G.Add(Result, LookBack(Result)));
    Result := FNorm3.Forward(G, G.Add(Result, Think(Result)));
  end;
end;

end.
