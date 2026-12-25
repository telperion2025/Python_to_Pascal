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
  SysUtils, PyTypes, NeuralNets, NeuralLayers;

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

{ Like softmax over the last axis, but gives most places a weight of exactly
  0: the point of the simplex that is nearest to X (Martins and Astudillo) }
function Sparsemax(G: TGraph; X: TTensor): TTensor;

{ sin(place / 10000^(i / width)) for even i, cos for odd: [Length, Width] }
function SinusoidTable(Count, Width: Integer): TTensor;

implementation

uses
  Generics.Collections, Math;

function CausalMask(G: TGraph; Size: Integer): TTensor;
var
  I, J: Integer;
begin
  Result := G.Zeros([Size, Size]);
  { 1 marks what must not be seen: every later step }
  for I := 0 to Size - 1 do
    for J := I + 1 to Size - 1 do
      Result.Data[I * Size + J] := 1.0;
end;

function ScaledDotProduct(G: TGraph; Q, K, V, Mask: TTensor; Dropout: Double;
  out Weights: TTensor): TTensor;  { entry point }
begin
  { the root keeps the products from growing with the width }
  Weights := G.Scale(G.MatMul(Q, G.Transpose(K)), 1.0 / Sqrt(Q.Dim(-1)));
  if Mask <> nil then
    { minus infinity becomes a weight of exactly 0 }
    Weights := G.MaskedFill(Weights, Mask, NegInfinity);
  Weights := G.Dropout(G.Softmax(Weights), Dropout);
  Result := G.MatMul(Weights, V);
end;

function Sparsemax(G: TGraph; X: TTensor): TTensor;  { entry point }
var
  Kept, Counts: TTensor;
  Row: TDoubleArray;
  Total, V: Double;
  N, R, I, K: Integer;
begin
  { the K largest values of a row share the weight }
  N := X.Dim(-1);
  Kept := G.Zeros(X.Shape);
  Counts := G.Zeros([X.Size div N, 1]);
  { look for the K largest values of each row }
  for R := 0 to X.Size div N - 1 do
  begin
    Row := Copy(X.Data, R * N, N);
    { ascending, so the loop runs from the end }
    specialize TArrayHelper<Double>.Sort(Row);
    Total := 0.0;
    K := 0;
    for I := N - 1 downto 0 do
    begin
      Total := Total + Row[I];
      { this value would get a negative weight, so it is left out }
      if 1.0 + (N - I) * Row[I] <= Total then
      begin
        Total := Total - Row[I];
        Break;
      end;
      Inc(K);
    end;
    { the amount that all weights are lowered by, so that they add up to 1 }
    V := (Total - 1.0) / K;
    for I := 0 to N - 1 do
      { only the choice is found here; the result below is computed in the
        graph for its slopes }
      Kept.Data[R * N + I] := Ord(X.Data[R * N + I] > V);
    Counts.Data[R] := 1.0 / K;
  end;
  Counts := G.Reshape(Counts, G.Sum(X, -1, True).Shape);
  { the same formula again: x - (sum of the kept ones - 1) / K, and 0 below }
  Result := G.Relu(G.Sub(X, G.Mul(G.Scale(G.Sum(G.Mul(X, Kept), -1, True),
    1.0, -1.0), Counts)));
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
      { pairs of columns share a frequency, from 1 down to about 1 / 10000 }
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
        { a full matrix joins both widths, so they may differ }
        FMatrix := NewParameter('W', [DecoderWidth, EncoderWidth]);
        NeuralLayers.InitUniform(FMatrix, -0.1, 0.1);
      end;
    scAdditive:
      begin
        FScale := NewParameter('v', [DecoderWidth]);
        { the kinds with tanh compare in the width of the decoder }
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
        { one query for each row of the batch }
        Column := Query;
        if FScoring = scGeneral then
          Column := G.MatMul(Query, FMatrix);
        { the product of the query with each step }
        Scores := G.Squeeze(G.MatMul(Values, G.Unsqueeze(Column, 2)), 2);
        if FScoring = scScaledDot then
          Scores := G.Scale(Scores, 1.0 / Sqrt(Query.Shape[1]));
      end;
    scAdditive, scConcat:
      begin
        { the query joins each step }
        Column := G.Unsqueeze(Query, 1);
        if FScoring = scAdditive then
          Scores := G.Add(FQuery.Forward(G, Column), FValues.Forward(G,
            { repeated along the steps by Add itself }
            Values))
        else
          Scores := FQuery.Forward(G, G.Concat([G.Expand(Column,
            [Query.Shape[0], Values.Shape[1], Query.Shape[1]]), Values], 2));
        { v tells how much each part of the width counts }
        Scores := G.Sum(G.Mul(G.Tanh(Scores), FScale), 2);
      end;
  end;
  { the weights of all steps add up to 1 }
  Weights := G.Softmax(Scores);
  { the mean of the values with these weights }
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
  { the heads share the width equally }
  if (Heads < 1) or (Width < 1) or (Width mod Heads <> 0) then
    raise ENeuralError.Create('TMultiHeadAttention: the width has to be a ' +
      'multiple of the number of heads');
  FWidth := Width;
  FHeads := Heads;
  FDropout := Dropout;
  { one matrix for queries, keys and values, as PyTorch stores it }
  FInWeight := NewParameter('in_proj_weight', [3 * Width, Width]);
  { the distribution of Xavier for the whole matrix of 3 * Width rows }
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
    { the third of the matrix for this use }
    Result := G.Linear(X, G.Slice(FInWeight, 0, Index * FWidth, FWidth),
      G.Slice(FInBias, 0, Index * FWidth, FWidth));
    { cut the width into heads and move them before the steps }
    Result := G.Transpose(G.Reshape(Result, [X.Shape[0], X.Shape[1], FHeads,
      FWidth div FHeads]), 1, 2);
  end;

begin
  Result := NeuralAttention.ScaledDotProduct(G, Heads(Query, 0), Heads(Key,
    1), Heads(Value, 2), Mask, FDropout, Weights);
  { the mean over the heads, as PyTorch reports it }
  Weights := G.Mean(Weights, 1);
  { the heads side by side again }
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
  { the table is no parameter, so it is freed here }
  FTable := NeuralAttention.SinusoidTable(MaxLength, Width);
end;

destructor TPositionalEncoding.Destroy;
begin
  FTable.Free;
  inherited Destroy;
end;

function TPositionalEncoding.Forward(G: TGraph; X: TTensor): TTensor;
begin
  { as many rows as the input has steps }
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
    { queries, keys and values are all the same: the layer looks at itself }
    Result := G.Dropout(FAttention.Forward(G, A, A, A, Mask, Weights),
      FDropout);
  end;

  function Think(A: TTensor): TTensor;
  begin
    { two dense layers for each step by itself }
    Result := G.Dropout(G.Unary(FLinear1.Forward(G, A), FKind), FDropout);
    Result := G.Dropout(FLinear2.Forward(G, Result), FDropout);
  end;

begin
  if FNormFirst then
  begin
    { normalised before each part: the sum itself is never normalised }
    Result := G.Add(X, Look(FNorm1.Forward(G, X)));
    Result := G.Add(Result, Think(FNorm2.Forward(G, Result)));
  end
  else
  begin
    { normalised after each part, as in the first transformers }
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
  { each layer works on what the one before made }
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
    { the queries come from the decoder, keys and values from the encoder }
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
    { three parts here: look at itself, look at the encoder, think }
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
