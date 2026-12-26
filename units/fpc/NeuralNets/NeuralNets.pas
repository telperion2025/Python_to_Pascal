unit NeuralNets;

{ Tensors that remember how they were computed, so that the gradient of a
  result follows by itself: what torch.Tensor, its operations and
  loss.backward() do in PyTorch, as far as the networks of chapters 11 to
  17 of "Modern Time Series Forecasting with Python" (2nd edition) need it.
  Independent code; PyTorch was only run to compare the results.

      G := TGraph.Create;
      W := TTensor.Parameter([3]);
      Loss := G.Mean(G.Square(G.Sub(G.MatMul(X, W2), Y)));
      G.Backward(Loss);              // W.Grad has the gradient
      G.Clear;                       // frees all that G has made

  The units on top of this one: NeuralLayers (linear, embedding, dropout,
  normalization, convolution), NeuralRecurrent (RNN, LSTM, GRU),
  NeuralAttention (attention, transformers), NeuralTraining (losses,
  optimizers, schedules) and NeuralSeries (windows over time series and
  models that forecast them). The networks made for forecasting, such as
  N-BEATS and the Temporal Fusion Transformer, are in the folder
  NeuralForecast.

  A TGraph makes the tensors of one step, owns them and frees them with
  Clear. Parameters belong to the layers and outlive it. While Recording is
  off nothing is kept for gradients (torch.no_grad), while Training is off
  dropout passes everything through (module.eval).

  Values are doubles, in rows: the last axis runs fastest. An axis may be
  counted from the end, -1 being the last.

  Differences from PyTorch:
    - Only doubles, only the processor, one thread. For large networks this
      is slow; TorchX in units/extras is a smaller sibling over NDArray for
      two-axis tensors.
    - No views: Reshape, Slice and so on give copies.
    - Backward starts from a single number and can be called once per graph.

  Goldens: src/neuralnets_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, NumpyRandom;

type
  ENeuralError = class(EArgumentException);
  TDoubleArray = PyTypes.TDoubleArray;
  TIntArray = PyTypes.TIntArray;

  TTensor = class;
  TTensors = array of TTensor;
  { Adds to the gradients of the parents what follows from that of T }
  TBackward = procedure(T: TTensor);

  TTensor = class
  private
    FParents: TTensors;
    FBackward: TBackward;
    FInts: TIntArray;            { what FBackward has to know besides }
    FMore: TIntArray;
    FReals: TDoubleArray;
    FNeedsGrad: Boolean;
    FKind: Integer;
  public
    Shape: TIntArray;
    Data: TDoubleArray;
    { As long as Data, or nil before the first gradient }
    Grad: TDoubleArray;
    constructor Create(const AShape: array of Integer);
    { A tensor of zeros that wants a gradient; the caller owns it }
    constructor Parameter(const AShape: array of Integer);
    function Size: Integer;
    { The length of an axis }
    function Dim(Axis: Integer): Integer;
    { 'torch.Size([2, 3])' without the words: '[2, 3]' }
    function ShapeText: string;
    { The value of a tensor with one element }
    function Item: Double;
    { Grad, made of zeros if there is none yet }
    procedure WantGrad;
    procedure ClearGrad;
    property NeedsGrad: Boolean read FNeedsGrad write FNeedsGrad;
  end;

  TUnaryKind = (ukRelu, ukLeakyRelu, ukElu, ukGelu, ukSigmoid, ukTanh,
    ukSoftplus, ukExp, ukLog, ukSqrt, ukSquare, ukAbs, ukSin, ukCos,
    ukLogGamma, ukSilu);

  TGraph = class
  private
    FMade: TTensors;
    FCount: Integer;
    function Make(const AShape: array of Integer; const Parents: array of
      TTensor; ABackward: TBackward): TTensor;
    function Binary(Kind: Integer; A, B: TTensor): TTensor;
    function MinMax(A: TTensor; Axis, Sign: Integer; Keep: Boolean): TTensor;
  public
    Recording: Boolean;
    Training: Boolean;
    { Batch normalization goes on by its running values while Training: for
      Monte Carlo dropout }
    DropoutOnly: Boolean;
    { Draws for dropout and the like }
    Random: TNumpyRandom;
    constructor Create(ASeed: UInt32 = 0);
    destructor Destroy; override;
    { Frees every tensor that this graph has made }
    procedure Clear;
    { Gradients for all parameters behind Loss, added to those they have }
    procedure Backward(Loss: TTensor);

    { ---- Making tensors ---- }
    function Input(const Data: TDoubleArray; const Shape: array of Integer):
      TTensor;
    function Full(const Shape: array of Integer; Value: Double): TTensor;
    function Zeros(const Shape: array of Integer): TTensor;
    { The same values, cut off from what is before (detach) }
    function Detach(A: TTensor): TTensor;

    { ---- Two tensors; a missing axis or one of length 1 is repeated ---- }
    function Add(A, B: TTensor): TTensor;
    function Sub(A, B: TTensor): TTensor;
    function Mul(A, B: TTensor): TTensor;
    function Divide(A, B: TTensor): TTensor;
    { torch.maximum, torch.minimum; equal values share the gradient }
    function Maximum(A, B: TTensor): TTensor;
    function Minimum(A, B: TTensor): TTensor;

    { ---- Each value by itself ---- }
    { A * Factor + Shift }
    function Scale(A: TTensor; Factor: Double; Shift: Double = 0.0): TTensor;
    function Neg(A: TTensor): TTensor;
    { Parameter: the slope of ukLeakyRelu (0.01), the alpha of ukElu (1) }
    function Unary(A: TTensor; Kind: TUnaryKind; Parameter: Double = 0.0):
      TTensor;
    function Relu(A: TTensor): TTensor;
    function Gelu(A: TTensor): TTensor;
    function Sigmoid(A: TTensor): TTensor;
    function Tanh(A: TTensor): TTensor;
    function Softplus(A: TTensor): TTensor;
    function Exp(A: TTensor): TTensor;
    function Log(A: TTensor): TTensor;
    function Sqrt(A: TTensor): TTensor;
    function Square(A: TTensor): TTensor;
    function Abs(A: TTensor): TTensor;
    { Value where Mask, which is repeated as in Add, is not 0 }
    function MaskedFill(A: TTensor; Mask: TTensor; Value: Double): TTensor;
    { Each value is 0 with the chance Share, the others grow to make up for
      it; only while Training }
    function Dropout(A: TTensor; Share: Double): TTensor;

    { ---- Matrices ---- }
    { The last two axes are matrices, those before are repeated as in Add }
    function MatMul(A, B: TTensor): TTensor;
    { X * Weight' + Bias, Weight [out, in], Bias [out] or nil (F.linear) }
    function Linear(X, Weight, Bias: TTensor): TTensor;

    { ---- Along an axis ---- }
    function Sum(A: TTensor): TTensor; overload;
    function Mean(A: TTensor): TTensor; overload;
    { Keep: the axis stays, with the length 1 }
    function Sum(A: TTensor; Axis: Integer; Keep: Boolean = False): TTensor;
      overload;
    function Mean(A: TTensor; Axis: Integer; Keep: Boolean = False): TTensor;
      overload;
    { With N - 1 in the denominator if Sample }
    function Variance(A: TTensor; Axis: Integer; Keep: Boolean = False;
      Sample: Boolean = True): TTensor;
    function MaxOf(A: TTensor; Axis: Integer; Keep: Boolean = False): TTensor;
    function MinOf(A: TTensor; Axis: Integer; Keep: Boolean = False): TTensor;
    function Softmax(A: TTensor; Axis: Integer = -1): TTensor;
    function LogSoftmax(A: TTensor): TTensor;
    function CumSum(A: TTensor; Axis: Integer): TTensor;

    { ---- Shape ---- }
    { One length may be -1: what is left }
    function Reshape(A: TTensor; const AShape: array of Integer): TTensor;
    function Permute(A: TTensor; const Order: array of Integer): TTensor;
    function Transpose(A: TTensor; Axis1: Integer = -2; Axis2: Integer = -1):
      TTensor;
    { A new axis of length 1 before this one; -1: after the last }
    function Unsqueeze(A: TTensor; Axis: Integer): TTensor;
    function Squeeze(A: TTensor; Axis: Integer): TTensor;
    function Concat(const Parts: array of TTensor; Axis: Integer): TTensor;
    { A new axis along which the parts lie }
    function Stack(const Parts: array of TTensor; Axis: Integer): TTensor;
    { Count places from Start, which may be counted from the end }
    function Slice(A: TTensor; Axis, Start, Count: Integer): TTensor;
    { The places Indices in this order, any of them as often as wanted }
    function Select(A: TTensor; Axis: Integer; const Indices: TIntArray):
      TTensor;
    { Repeats axes of length 1; new ones may come in front }
    function Expand(A: TTensor; const AShape: array of Integer): TTensor;
    { Zeros before and after }
    function Pad(A: TTensor; Axis, Before, After: Integer): TTensor;

    { ---- Kernels ---- }
    { Rows of Weight [count, width] for the numbers Indices, which are laid
      out as Shape }
    function Embedding(Weight: TTensor; const Indices: TIntArray;
      const AShape: array of Integer): TTensor;
    { X [batch, channels, length], Weight [out, in / Groups, width] }
    function Conv1d(X, Weight, Bias: TTensor; Stride, PadBefore, PadAfter,
      Dilation, Groups: Integer): TTensor;
    { Over the last axis }
    function MaxPool1d(X: TTensor; Width, Stride: Integer; Padding: Integer =
      0; Dilation: Integer = 1; CeilMode: Boolean = False): TTensor;
    function AvgPool1d(X: TTensor; Width, Stride: Integer; Padding: Integer =
      0): TTensor;
    { Mean 0 and variance 1 over the last Axes axes }
    function LayerNorm(X: TTensor; Axes: Integer = 1; Epsilon: Double =
      1e-5): TTensor;
    { A number computed elsewhere, with its derivatives: the result has the
      shape of A, and Slopes is d result / d A for each value }
    function Custom(A: TTensor; const Values, Slopes: TDoubleArray): TTensor;

    property TensorCount: Integer read FCount;
  end;

function ShapeSize(const Shape: array of Integer): Integer;
function SameShape(const A, B: TIntArray): Boolean;
function IntsOf(const Values: array of Integer): TIntArray;
{ 0, 1, 2 ... }
function CountUp(Count: Integer; First: Integer = 0): TIntArray;

implementation

uses
  Math, MathX;

const
  cAdd = 0;
  cSub = 1;
  cMul = 2;
  cDiv = 3;
  cMax = 4;
  cMin = 5;

{ ---- Shapes ---- }

function ShapeSize(const Shape: array of Integer): Integer;
var
  N: Integer;
begin
  { no axes at all: a single number, so the size is 1 }
  Result := 1;
  for N in Shape do
    Result := Result * N;
end;

function SameShape(const A, B: TIntArray): Boolean;
var
  I: Integer;
begin
  { [3] and [1, 3] have the same size but are not the same shape }
  if Length(A) <> Length(B) then
    Exit(False);
  for I := 0 to High(A) do
    if A[I] <> B[I] then
      Exit(False);
  Result := True;
end;

function IntsOf(const Values: array of Integer): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Values));
  for I := 0 to High(Values) do
    Result[I] := Values[I];
end;

function CountUp(Count: Integer; First: Integer): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  { a negative number gives an empty list }
  SetLength(Result, Math.Max(0, Count));
  for I := 0 to High(Result) do
    Result[I] := First + I;
end;

function TextOf(const Shape: TIntArray): string;
var
  I: Integer;
begin
  Result := '[';
  for I := 0 to High(Shape) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + IntToStr(Shape[I]);
  end;
  Result := Result + ']';
end;

{ From 0; Count is the number of axes }
function AxisOf(Axis, Count: Integer): Integer;
begin
  Result := Axis;
  { -1 is the last axis }
  if Result < 0 then
    Inc(Result, Count);
  if (Result < 0) or (Result >= Count) then
    raise ENeuralError.CreateFmt('axis %d of a tensor with %d axes', [Axis,
      Count]);
end;

{ How many places before the axis, and after it }
procedure Around(const Shape: TIntArray; Axis: Integer; out Before, After:
  Integer);
var
  I: Integer;
begin
  Before := 1;
  After := 1;
  for I := 0 to Axis - 1 do
    Before := Before * Shape[I];
  for I := Axis + 1 to High(Shape) do
    After := After * Shape[I];
end;

{ The result of repeating A and B against each other. The values are looked
  at in rows of Inner values; row R starts at RowsA[R] and RowsB[R], and
  within it the places grow by StepA and StepB, 0 or 1. }
procedure Broadcast(const A, B: TIntArray; out Shape, RowsA, RowsB:
  TIntArray; out Inner, StepA, StepB: Integer);
var
  Axes, I, K, N, OA, OB, SizeA, SizeB, Rows, R, Last: Integer;
  DimA, DimB, StrideA, StrideB, At: TIntArray;
begin
  { the shorter shape gets axes of length 1 in front, as in numpy }
  Axes := Math.Max(Length(A), Length(B));
  Shape := nil;
  DimA := nil;
  DimB := nil;
  StrideA := nil;
  StrideB := nil;
  SetLength(Shape, Axes);
  SetLength(DimA, Axes);
  SetLength(DimB, Axes);
  SetLength(StrideA, Axes);
  SetLength(StrideB, Axes);
  SizeA := 1;
  SizeB := 1;
  for I := Axes - 1 downto 0 do
  begin
    DimA[I] := 1;
    DimB[I] := 1;
    K := I - (Axes - Length(A));
    if K >= 0 then
      DimA[I] := A[K];
    K := I - (Axes - Length(B));
    if K >= 0 then
      DimB[I] := B[K];
    { two lengths fit if they are equal or if one of them is 1 }
    if (DimA[I] <> DimB[I]) and (DimA[I] <> 1) and (DimB[I] <> 1) then
      raise ENeuralError.CreateFmt('shapes %s and %s do not fit together',
        [TextOf(A), TextOf(B)]);
    Shape[I] := Math.Max(DimA[I], DimB[I]);
    if (DimA[I] = 0) or (DimB[I] = 0) then
      Shape[I] := 0;
    { an axis of length 1 is repeated, so its stride stays 0 }
    if DimA[I] > 1 then
      StrideA[I] := SizeA;
    if DimB[I] > 1 then
      StrideB[I] := SizeB;
    SizeA := SizeA * DimA[I];
    SizeB := SizeB * DimB[I];
  end;
  { the last axes on which both run together, or one stands still, form one
    long row }
  Inner := 1;
  StepA := 1;
  StepB := 1;
  Last := Axes;
  if Axes > 0 then
  begin
    Last := Axes - 1;
    Inner := Shape[Last];
    StepA := Ord(DimA[Last] > 1);
    StepB := Ord(DimB[Last] > 1);
    { an axis of length 1 goes with either }
    if Inner = 1 then
    begin
      StepA := 1;
      StepB := 1;
    end;
    { join the axis in front as long as its rows follow without a gap in A and
      in B }
    while (Last > 0) and (Shape[Last - 1] > 0) and (Inner > 0) and
      (StrideA[Last - 1] = StepA * Inner) and
      (StrideB[Last - 1] = StepB * Inner) do
    begin
      Dec(Last);
      Inner := Inner * Shape[Last];
    end;
  end;
  { the remaining axes give the number of rows }
  Rows := 1;
  for I := 0 to Last - 1 do
    Rows := Rows * Shape[I];
  if Inner = 0 then
    Rows := 0;
  RowsA := nil;
  RowsB := nil;
  SetLength(RowsA, Rows);
  SetLength(RowsB, Rows);
  At := nil;
  SetLength(At, Last);
  OA := 0;
  OB := 0;
  { count through the axes as a clock does, and move the starts along }
  for R := 0 to Rows - 1 do
  begin
    RowsA[R] := OA;
    RowsB[R] := OB;
    N := Last - 1;
    while N >= 0 do
    begin
      Inc(At[N]);
      Inc(OA, StrideA[N]);
      Inc(OB, StrideB[N]);
      if At[N] < Shape[N] then
        Break;
      { this axis is full: back to its start, and on with the one before }
      Dec(OA, StrideA[N] * Shape[N]);
      Dec(OB, StrideB[N] * Shape[N]);
      At[N] := 0;
      Dec(N);
    end;
  end;
end;

{ ---- TTensor ---- }

constructor TTensor.Create(const AShape: array of Integer);
var
  N: Integer;
begin
  inherited Create;
  for N in AShape do
    if N < 0 then
      raise ENeuralError.Create('a tensor has no axis of negative length');
  Shape := IntsOf(AShape);
  { SetLength fills the values with 0 }
  SetLength(Data, ShapeSize(AShape));
end;

constructor TTensor.Parameter(const AShape: array of Integer);
begin
  Create(AShape);
  FNeedsGrad := True;
end;

function TTensor.Size: Integer;
begin
  Result := Length(Data);
end;

function TTensor.Dim(Axis: Integer): Integer;
begin
  Result := Shape[AxisOf(Axis, Length(Shape))];
end;

function TTensor.ShapeText: string;
begin
  Result := TextOf(Shape);
end;

function TTensor.Item: Double;
begin
  { the size counts, so [1, 1] is fine as well }
  if Length(Data) <> 1 then
    raise ENeuralError.CreateFmt('a tensor of the shape %s is not one number',
      [ShapeText]);
  Result := Data[0];
end;

procedure TTensor.WantGrad;
begin
  { only once, so that a gradient that is there already stays }
  if Grad = nil then
    SetLength(Grad, Length(Data));
end;

procedure TTensor.ClearGrad;
begin
  Grad := nil;
end;

{ ---- TGraph ---- }

{ the seed is for the dropout only; weights have their own generator }
constructor TGraph.Create(ASeed: UInt32);
begin
  inherited Create;
  Recording := True;
  Training := True;
  NumpyRandom.Seed(Random, ASeed);
end;

destructor TGraph.Destroy;
begin
  Clear;
  inherited Destroy;
end;

procedure TGraph.Clear;
var
  I: Integer;
begin
  { every tensor that the graph made; parameters belong to their modules }
  for I := 0 to FCount - 1 do
    FMade[I].Free;
  FCount := 0;
end;

function TGraph.Make(const AShape: array of Integer; const Parents: array of
  TTensor; ABackward: TBackward): TTensor;
var
  I: Integer;
begin
  Result := TTensor.Create(AShape);
  { the list doubles, since a graph makes many tensors }
  if FCount = Length(FMade) then
    SetLength(FMade, 2 * FCount + 64);
  FMade[FCount] := Result;
  Inc(FCount);
  { without recording there is no way back, which saves memory and time }
  if not Recording then
    Exit;
  { a gradient is needed if one of the parents needs one }
  for I := 0 to High(Parents) do
    if (Parents[I] <> nil) and Parents[I].FNeedsGrad then
      Result.FNeedsGrad := True;
  if not Result.FNeedsGrad then
    Exit;
  Result.FBackward := ABackward;
  SetLength(Result.FParents, Length(Parents));
  for I := 0 to High(Parents) do
    Result.FParents[I] := Parents[I];
end;

procedure TGraph.Backward(Loss: TTensor);  { entry point }
var
  I, K: Integer;
  T: TTensor;
begin
  { the gradient of several numbers would not be defined }
  if Loss.Size <> 1 then
    raise ENeuralError.CreateFmt('Backward starts from one number, not from ' +
      'the shape %s', [Loss.ShapeText]);
  if not Loss.FNeedsGrad then
    raise ENeuralError.Create('Backward: nothing behind the loss wants a ' +
      'gradient');
  Loss.WantGrad;
  { the slope of the loss with respect to itself }
  Loss.Grad[0] := Loss.Grad[0] + 1.0;
  { parents were made before their children }
  { so from the last tensor to the first, each one is complete before it hands
    on }
  for I := FCount - 1 downto 0 do
  begin
    T := FMade[I];
    { not on the way to the loss, or an input }
    if (T.Grad = nil) or (T.FBackward = nil) then
      Continue;
    for K := 0 to High(T.FParents) do
      if (T.FParents[K] <> nil) and T.FParents[K].FNeedsGrad then
        { the parents get their place for the gradient first }
        T.FParents[K].WantGrad;
    T.FBackward(T);
    { once is enough: a second call would count it twice }
    T.FBackward := nil;
  end;
end;

{ The gradient of a parent, nil if it wants none }
function GradOf(T: TTensor; Parent: Integer): TDoubleArray;
begin
  { the callers skip a parent that gives nil }
  Result := nil;
  if (T.FParents[Parent] <> nil) and T.FParents[Parent].FNeedsGrad then
    Result := T.FParents[Parent].Grad;
end;

function TGraph.Input(const Data: TDoubleArray; const Shape: array of
  Integer): TTensor;
begin
  if Length(Data) <> ShapeSize(Shape) then
    raise ENeuralError.CreateFmt('Input: %d values for the shape %s',
      [Length(Data), TextOf(IntsOf(Shape))]);
  Result := Make(Shape, [], nil);
  { a copy, so that later changes of the caller do no harm }
  Result.Data := Copy(Data);
end;

function TGraph.Full(const Shape: array of Integer; Value: Double): TTensor;
var
  I: Integer;
begin
  Result := Make(Shape, [], nil);
  for I := 0 to High(Result.Data) do
    Result.Data[I] := Value;
end;

function TGraph.Zeros(const Shape: array of Integer): TTensor;
begin
  Result := Make(Shape, [], nil);
end;

function TGraph.Detach(A: TTensor): TTensor;
begin
  { without parents, so no gradient goes back from here }
  Result := Make(A.Shape, [], nil);
  Result.Data := Copy(A.Data);
end;

{ ---- Two tensors ---- }

procedure BinaryBackward(T: TTensor);
var
  Shape, RowsA, RowsB: TIntArray;
  A, B: TTensor;
  GA, GB: TDoubleArray;
  Inner, StepA, StepB, R, I, PA, PB, P: Integer;
  G, SlopeA, SlopeB: Double;
begin
  A := T.FParents[0];
  B := T.FParents[1];
  GA := GradOf(T, 0);
  GB := GradOf(T, 1);
  { the same rows as on the way forward }
  Broadcast(A.Shape, B.Shape, Shape, RowsA, RowsB, Inner, StepA, StepB);
  P := 0;
  for R := 0 to High(RowsA) do
  begin
    PA := RowsA[R];
    PB := RowsB[R];
    for I := 0 to Inner - 1 do
    begin
      { G is the slope of the loss with respect to the result; the chain rule
        does the rest }
      G := T.Grad[P];
      SlopeA := G;
      SlopeB := G;
      case T.FKind of
        cSub:
          SlopeB := -G;
        cMul:
          begin
            SlopeA := G * B.Data[PB];
            SlopeB := G * A.Data[PA];
          end;
        cDiv:
          begin
            SlopeA := G / B.Data[PB];
            { -a / b^2, and a / b is the result }
            SlopeB := -SlopeA * T.Data[P];
          end;
        cMax, cMin:
          { equal values share the slope, as in PyTorch }
          if A.Data[PA] = B.Data[PB] then
          begin
            SlopeA := 0.5 * G;
            SlopeB := SlopeA;
          end
          else if (A.Data[PA] > B.Data[PB]) = (T.FKind = cMax) then
            SlopeB := 0.0
          else
            SlopeA := 0.0;
      end;
      { added, not set: a repeated value collects the slopes of all its places
        }
      if GA <> nil then
        GA[PA] := GA[PA] + SlopeA;
      if GB <> nil then
        GB[PB] := GB[PB] + SlopeB;
      Inc(PA, StepA);
      Inc(PB, StepB);
      Inc(P);
    end;
  end;
end;

function TGraph.Binary(Kind: Integer; A, B: TTensor): TTensor;
var
  Shape, RowsA, RowsB: TIntArray;
  X, Y, Z: PDouble;
  Inner, StepA, StepB, R, I: Integer;
begin
  Broadcast(A.Shape, B.Shape, Shape, RowsA, RowsB, Inner, StepA, StepB);
  Result := Make(Shape, [A, B], @BinaryBackward);
  Result.FKind := Kind;
  if Result.Data = nil then
    Exit;
  { pointers, as this is one of the inner loops of a network }
  Z := @Result.Data[0];
  for R := 0 to High(RowsA) do
  begin
    X := @A.Data[RowsA[R]];
    Y := @B.Data[RowsB[R]];
    case Kind of
      cAdd:
        { with a step of 0 the same value is used again and again }
        for I := 0 to Inner - 1 do
          Z[I] := X[I * StepA] + Y[I * StepB];
      cSub:
        for I := 0 to Inner - 1 do
          Z[I] := X[I * StepA] - Y[I * StepB];
      cMul:
        for I := 0 to Inner - 1 do
          Z[I] := X[I * StepA] * Y[I * StepB];
      cDiv:
        for I := 0 to Inner - 1 do
          Z[I] := X[I * StepA] / Y[I * StepB];
      cMax:
        for I := 0 to Inner - 1 do
          Z[I] := Math.Max(X[I * StepA], Y[I * StepB]);
    else
      for I := 0 to Inner - 1 do
        Z[I] := Math.Min(X[I * StepA], Y[I * StepB]);
    end;
    Inc(Z, Inner);
  end;
end;

function TGraph.Add(A, B: TTensor): TTensor;
begin
  Result := Binary(cAdd, A, B);
end;

function TGraph.Sub(A, B: TTensor): TTensor;
begin
  Result := Binary(cSub, A, B);
end;

function TGraph.Mul(A, B: TTensor): TTensor;
begin
  Result := Binary(cMul, A, B);
end;

function TGraph.Divide(A, B: TTensor): TTensor;
begin
  Result := Binary(cDiv, A, B);
end;

function TGraph.Maximum(A, B: TTensor): TTensor;
begin
  Result := Binary(cMax, A, B);
end;

function TGraph.Minimum(A, B: TTensor): TTensor;
begin
  Result := Binary(cMin, A, B);
end;

{ ---- Each value by itself ---- }

{ The slopes are in FReals, or there is one for all }
procedure SlopeBackward(T: TTensor);
var
  G: TDoubleArray;
  I: Integer;
begin
  { the slopes were stored on the way forward }
  G := T.FParents[0].Grad;
  if Length(T.FReals) = Length(G) then
    for I := 0 to High(G) do
      G[I] := G[I] + T.Grad[I] * T.FReals[I]
  else
    for I := 0 to High(G) do
      G[I] := G[I] + T.Grad[I] * T.FReals[0];
end;

function TGraph.Custom(A: TTensor; const Values, Slopes: TDoubleArray):
  TTensor;
begin
  if (Length(Values) <> A.Size) or (Length(Slopes) <> A.Size) then
    raise ENeuralError.Create('Custom: a value and a slope for each value of ' +
      'the tensor');
  { the caller knows the slope of its own function }
  Result := Make(A.Shape, [A], @SlopeBackward);
  Result.Data := Copy(Values);
  Result.FReals := Slopes;
end;

function TGraph.Scale(A: TTensor; Factor, Shift: Double): TTensor;
var
  I: Integer;
begin
  Result := Make(A.Shape, [A], @SlopeBackward);
  { one slope is enough, and the shift does not change it }
  Result.FReals := TDoubleArray.Create(Factor);
  for I := 0 to High(A.Data) do
    Result.Data[I] := A.Data[I] * Factor + Shift;
end;

function TGraph.Neg(A: TTensor): TTensor;
begin
  Result := Scale(A, -1.0);
end;

{ The derivative of the logarithm of the gamma function }
function Digamma(X: Double): Double;
var
  Y: Double;
begin
  if X <= 0.0 then
    raise ENeuralError.Create('ukLogGamma is for values above 0');
  Result := 0.0;
  { the function at X from the function at X + 1, until the series is exact }
  while X < 10.0 do
  begin
    Result := Result - 1.0 / X;
    X := X + 1.0;
  end;
  { the series for large X with the numbers of Bernoulli }
  Y := 1.0 / Sqr(X);
  Result := Result + Ln(X) - 0.5 / X - Y * (1.0 / 12.0 - Y * (1.0 / 120.0 -
    Y * (1.0 / 252.0 - Y * (1.0 / 240.0 - Y * (1.0 / 132.0)))));
end;

function TGraph.Unary(A: TTensor; Kind: TUnaryKind; Parameter: Double):
  TTensor;
const
  cRootHalf = 0.70710678118654752440;
  cDensity = 0.39894228040143267794;      { 1 / sqrt(2 pi) }
var
  I: Integer;
  X, Y, S: Double;
  Slopes: TDoubleArray;
begin
  Result := Make(A.Shape, [A], @SlopeBackward);
  Slopes := nil;
  SetLength(Slopes, A.Size);
  { the defaults of PyTorch }
  if (Kind = ukLeakyRelu) and (Parameter = 0.0) then
    Parameter := 0.01;
  if (Kind = ukElu) and (Parameter = 0.0) then
    Parameter := 1.0;
  for I := 0 to High(A.Data) do
  begin
    X := A.Data[I];
    Y := 0.0;
    S := 0.0;
    { Y is the value and S its slope }
    case Kind of
      ukRelu:
        if X > 0.0 then
        begin
          Y := X;
          S := 1.0;
        end;
      ukLeakyRelu:
        if X > 0.0 then
        begin
          Y := X;
          S := 1.0;
        end
        else
        begin
          Y := X * Parameter;
          S := Parameter;
        end;
      ukElu:
        if X > 0.0 then
        begin
          Y := X;
          S := 1.0;
        end
        else
        begin
          { A (e^x - 1), whose slope is A e^x }
          S := Parameter * System.Exp(X);
          Y := S - Parameter;
        end;
      ukGelu:
        begin
          { x times the probability of a normal number below x }
          S := 0.5 * MathX.Erfc(-X * cRootHalf);
          Y := X * S;
          { beyond 38 the density is 0 in a Double }
          if System.Abs(X) < 38.0 then
            S := S + X * cDensity * System.Exp(-0.5 * X * X);
        end;
      ukSigmoid, ukSilu:
        begin
          { two forms of the same function, so that the exponential never
            overflows }
          if X >= 0.0 then
            Y := 1.0 / (1.0 + System.Exp(-Math.Min(X, 700.0)))
          else
          begin
            Y := System.Exp(Math.Max(X, -700.0));
            Y := Y / (1.0 + Y);
          end;
          { the slope follows from the value }
          S := Y * (1.0 - Y);
          if Kind = ukSilu then
          begin
            S := Y + X * S;
            Y := X * Y;
          end;
        end;
      ukTanh:
        begin
          Y := Math.Tanh(X);
          S := 1.0 - Y * Y;
        end;
      ukSoftplus:
        { beyond 35 the function is x up to rounding }
        if X > 35.0 then
        begin
          Y := X;
          S := 1.0;
        end
        else if X > -700.0 then
        begin
          S := System.Exp(X);
          { ln(1 + e^x), whose slope is the sigmoid }
          Y := MathX.Log1p(S);
          S := S / (1.0 + S);
        end;
      ukExp:
        begin
          Y := System.Exp(X);
          S := Y;
        end;
      ukLog:
        begin
          Y := Ln(X);
          S := 1.0 / X;
        end;
      ukSqrt:
        begin
          Y := System.Sqrt(X);
          { infinite at 0, as in PyTorch }
          S := 0.5 / Y;
        end;
      ukSquare:
        begin
          Y := X * X;
          S := 2.0 * X;
        end;
      ukAbs:
        begin
          Y := System.Abs(X);
          { 0 at 0 }
          S := Math.Sign(X);
        end;
      ukSin:
        begin
          Y := System.Sin(X);
          S := System.Cos(X);
        end;
      ukCos:
        begin
          Y := System.Cos(X);
          S := -System.Sin(X);
        end;
      ukLogGamma:
        begin
          Y := MathX.LGamma(X);
          S := Digamma(X);
        end;
    end;
    Result.Data[I] := Y;
    Slopes[I] := S;
  end;
  { the slopes are only kept when there is a way back }
  if Result.FNeedsGrad then
    Result.FReals := Slopes;
end;

function TGraph.Relu(A: TTensor): TTensor;
begin
  Result := Unary(A, ukRelu);
end;

function TGraph.Gelu(A: TTensor): TTensor;
begin
  Result := Unary(A, ukGelu);
end;

function TGraph.Sigmoid(A: TTensor): TTensor;
begin
  Result := Unary(A, ukSigmoid);
end;

function TGraph.Tanh(A: TTensor): TTensor;
begin
  Result := Unary(A, ukTanh);
end;

function TGraph.Softplus(A: TTensor): TTensor;
begin
  Result := Unary(A, ukSoftplus);
end;

function TGraph.Exp(A: TTensor): TTensor;
begin
  Result := Unary(A, ukExp);
end;

function TGraph.Log(A: TTensor): TTensor;
begin
  Result := Unary(A, ukLog);
end;

function TGraph.Sqrt(A: TTensor): TTensor;
begin
  Result := Unary(A, ukSqrt);
end;

function TGraph.Square(A: TTensor): TTensor;
begin
  Result := Unary(A, ukSquare);
end;

function TGraph.Abs(A: TTensor): TTensor;
begin
  Result := Unary(A, ukAbs);
end;

function TGraph.MaskedFill(A: TTensor; Mask: TTensor; Value: Double):
  TTensor;
var
  Shape, RowsA, RowsB: TIntArray;
  Inner, StepA, StepB, R, I, P: Integer;
begin
  Broadcast(A.Shape, Mask.Shape, Shape, RowsA, RowsB, Inner, StepA, StepB);
  { the mask may be repeated, the tensor may not }
  if not SameShape(Shape, A.Shape) then
    raise ENeuralError.Create('MaskedFill: the mask is larger than the ' +
      'tensor');
  Result := Make(A.Shape, [A], @SlopeBackward);
  Result.Data := Copy(A.Data);
  SetLength(Result.FReals, A.Size);
  P := 0;
  for R := 0 to High(RowsA) do
    for I := 0 to Inner - 1 do
    begin
      { a covered place has the slope 0, as its value does not depend on A }
      if Mask.Data[RowsB[R] + I * StepB] <> 0.0 then
        Result.Data[P] := Value
      else
        Result.FReals[P] := 1.0;
      Inc(P);
    end;
  { with one value there is one slope, which SlopeBackward finds as well }
end;

function TGraph.Dropout(A: TTensor; Share: Double): TTensor;
var
  I: Integer;
begin
  if not ((Share >= 0.0) and (Share < 1.0)) then
    raise ENeuralError.Create('Dropout: the share is from 0 to below 1');
  { forecasts use all values }
  if not Training or (Share = 0.0) then
    Exit(A);
  Result := Make(A.Shape, [A], @SlopeBackward);
  SetLength(Result.FReals, A.Size);
  for I := 0 to High(A.Data) do
    { the others stay 0 }
    if NumpyRandom.RandomSample(Random) >= Share then
    begin
      { enlarged, so that the sum stays the same on average }
      Result.FReals[I] := 1.0 / (1.0 - Share);
      Result.Data[I] := A.Data[I] * Result.FReals[I];
    end;
end;

{ ---- Matrices ---- }

function DotOf(X, Y: PDouble; Count: Integer): Double; inline;
var
  S0, S1, S2, S3: Double;
  I: Integer;
begin
  { four sums side by side, which the processor can compute at the same time }
  S0 := 0.0;
  S1 := 0.0;
  S2 := 0.0;
  S3 := 0.0;
  I := 0;
  while I + 3 < Count do
  begin
    S0 := S0 + X[I] * Y[I];
    S1 := S1 + X[I + 1] * Y[I + 1];
    S2 := S2 + X[I + 2] * Y[I + 2];
    S3 := S3 + X[I + 3] * Y[I + 3];
    Inc(I, 4);
  end;
  { the rest, up to three values }
  while I < Count do
  begin
    S0 := S0 + X[I] * Y[I];
    Inc(I);
  end;
  Result := (S0 + S1) + (S2 + S3);
end;

{ Y := Y + Factor * X }
procedure AddScaled(Y, X: PDouble; Factor: Double; Count: Integer); inline;
var
  I: Integer;
begin
  { zeros are frequent after a Relu }
  if Factor = 0.0 then
    Exit;
  I := 0;
  while I + 3 < Count do
  begin
    Y[I] := Y[I] + Factor * X[I];
    Y[I + 1] := Y[I + 1] + Factor * X[I + 1];
    Y[I + 2] := Y[I + 2] + Factor * X[I + 2];
    Y[I + 3] := Y[I + 3] + Factor * X[I + 3];
    Inc(I, 4);
  end;
  while I < Count do
  begin
    Y[I] := Y[I] + Factor * X[I];
    Inc(I);
  end;
end;

{ FInts, FMore: where the matrices of A and B start }
procedure MatMulBackward(T: TTensor);
var
  A, B: TTensor;
  GA, GB: TDoubleArray;
  N, K, M, Batch, I, J, PA, PB: Integer;
  G: PDouble;
begin
  A := T.FParents[0];
  B := T.FParents[1];
  GA := GradOf(T, 0);
  GB := GradOf(T, 1);
  N := A.Dim(-2);
  K := A.Dim(-1);
  M := B.Dim(-1);
  if T.Data = nil then
    Exit;
  G := @T.Grad[0];
  for Batch := 0 to High(T.FInts) do
  begin
    PA := T.FInts[Batch];
    PB := T.FMore[Batch];
    { the gradient of A is G B', that of B is A' G }
    for I := 0 to N - 1 do
    begin
      for J := 0 to K - 1 do
      begin
        if GA <> nil then
          GA[PA + J] := GA[PA + J] + DotOf(G, @B.Data[PB + J * M], M);
        if GB <> nil then
          { row by row, so that the values are read in the order of the memory
            }
          AddScaled(@GB[PB + J * M], G, A.Data[PA + J], M);
      end;
      Inc(PA, K);
      Inc(G, M);
    end;
  end;
end;

function TGraph.MatMul(A, B: TTensor): TTensor;  { entry point }
var
  Shape, RowsA, RowsB: TIntArray;
  Inner, StepA, StepB, N, K, M, R, I, J, Batch, PA: Integer;
  Y: PDouble;
begin
  if (Length(A.Shape) < 2) or (Length(B.Shape) < 2) or (A.Dim(-1) <>
    B.Dim(-2)) then
    raise ENeuralError.CreateFmt('MatMul: shapes %s and %s', [A.ShapeText,
      B.ShapeText]);
  N := A.Dim(-2);
  K := A.Dim(-1);
  M := B.Dim(-1);
  { the axes before the last two are repeated like those of two tensors }
  Broadcast(Copy(A.Shape, 0, Length(A.Shape) - 2), Copy(B.Shape, 0,
    Length(B.Shape) - 2), Shape, RowsA, RowsB, Inner, StepA, StepB);
  Batch := Length(RowsA) * Inner;
  Result := Make(System.Concat(Shape, IntsOf([N, M])), [A, B],
    @MatMulBackward);
  SetLength(Result.FInts, Batch);
  SetLength(Result.FMore, Batch);
  for R := 0 to High(RowsA) do
    for I := 0 to Inner - 1 do
    begin
      { here the start is counted in matrices, so times the size of one }
      Result.FInts[R * Inner + I] := (RowsA[R] + I * StepA) * N * K;
      Result.FMore[R * Inner + I] := (RowsB[R] + I * StepB) * K * M;
    end;
  if Result.Data = nil then
    Exit;
  Y := @Result.Data[0];
  for R := 0 to Batch - 1 do
  begin
    PA := Result.FInts[R];
    { a row of the result is a sum of rows of B }
    for I := 0 to N - 1 do
    begin
      for J := 0 to K - 1 do
        AddScaled(Y, @B.Data[Result.FMore[R] + J * M], A.Data[PA + J], M);
      Inc(PA, K);
      Inc(Y, M);
    end;
  end;
end;

procedure LinearBackward(T: TTensor);
var
  X, W: TTensor;
  GX, GW, GB: TDoubleArray;
  Ins, Outs, R, O: Integer;
  G: Double;
begin
  X := T.FParents[0];
  W := T.FParents[1];
  GX := GradOf(T, 0);
  GW := GradOf(T, 1);
  GB := GradOf(T, 2);
  Outs := W.Shape[0];
  Ins := W.Shape[1];
  if Outs * Ins = 0 then
    Exit;
  { all axes but the last one count as rows }
  for R := 0 to X.Size div Ins - 1 do
    for O := 0 to Outs - 1 do
    begin
      G := T.Grad[R * Outs + O];
      if GX <> nil then
        { the row of weights of this output, times its slope }
        AddScaled(@GX[R * Ins], @W.Data[O * Ins], G, Ins);
      if GW <> nil then
        AddScaled(@GW[O * Ins], @X.Data[R * Ins], G, Ins);
      if GB <> nil then
        GB[O] := GB[O] + G;
    end;
end;

function TGraph.Linear(X, Weight, Bias: TTensor): TTensor;  { entry point }
var
  Shape: TIntArray;
  Ins, Outs, R, O: Integer;
begin
  { a layer has a weight for each pair of output and input }
  if (Length(Weight.Shape) <> 2) or (Length(X.Shape) = 0) or (X.Dim(-1) <>
    Weight.Shape[1]) then
    raise ENeuralError.CreateFmt('Linear: values %s and weights %s',
      [X.ShapeText, Weight.ShapeText]);
  Outs := Weight.Shape[0];
  Ins := Weight.Shape[1];
  if (Bias <> nil) and (Bias.Size <> Outs) then
    raise ENeuralError.Create('Linear: one bias for each output');
  { the shape stays, only the last axis changes its length }
  Shape := Copy(X.Shape);
  Shape[High(Shape)] := Outs;
  Result := Make(Shape, [X, Weight, Bias], @LinearBackward);
  if Ins = 0 then
    Exit;
  for R := 0 to X.Size div Ins - 1 do
    for O := 0 to Outs - 1 do
    begin
      { each output is the product of its weights and the inputs }
      Result.Data[R * Outs + O] := DotOf(@X.Data[R * Ins],
        @Weight.Data[O * Ins], Ins);
      if Bias <> nil then
        Result.Data[R * Outs + O] := Result.Data[R * Outs + O] +
          Bias.Data[O];
    end;
end;

{ ---- Along an axis ---- }

procedure SumAllBackward(T: TTensor);
var
  G: TDoubleArray;
  I: Integer;
begin
  G := T.FParents[0].Grad;
  for I := 0 to High(G) do
    { every value has the same slope: 1 for a sum, 1 / N for a mean }
    G[I] := G[I] + T.Grad[0] * T.FReals[0];
end;

function TGraph.Sum(A: TTensor): TTensor;
var
  I: Integer;
begin
  Result := Make([], [A], @SumAllBackward);
  Result.FReals := TDoubleArray.Create(1.0);
  for I := 0 to High(A.Data) do
    Result.Data[0] := Result.Data[0] + A.Data[I];
end;

function TGraph.Mean(A: TTensor): TTensor;
begin
  if A.Size = 0 then
    raise ENeuralError.Create('Mean: the tensor is empty');
  Result := Sum(A);
  Result.FReals[0] := 1.0 / A.Size;
  Result.Data[0] := Result.Data[0] / A.Size;
end;

{ FInts: before, length, after }
procedure SumAxisBackward(T: TTensor);
var
  G: TDoubleArray;
  B, K, I, N, After: Integer;
begin
  G := T.FParents[0].Grad;
  N := T.FInts[1];
  After := T.FInts[2];
  for B := 0 to T.FInts[0] - 1 do
    for K := 0 to N - 1 do
      for I := 0 to After - 1 do
        { each sum hands its slope to all values that went into it }
        G[(B * N + K) * After + I] := G[(B * N + K) * After + I] +
          T.Grad[B * After + I] * T.FReals[0];
end;

{ The shape without the axis, or with 1 there }
function Reduced(const Shape: TIntArray; Axis: Integer; Keep: Boolean):
  TIntArray;
begin
  Result := Copy(Shape);
  if Keep then
    Result[Axis] := 1
  else
    { the axis is gone }
    Delete(Result, Axis, 1);
end;

function TGraph.Sum(A: TTensor; Axis: Integer; Keep: Boolean): TTensor;
var
  Before, After, N, B, K, I: Integer;
begin
  Axis := AxisOf(Axis, Length(A.Shape));
  Around(A.Shape, Axis, Before, After);
  N := A.Shape[Axis];
  Result := Make(Reduced(A.Shape, Axis, Keep), [A], @SumAxisBackward);
  Result.FReals := TDoubleArray.Create(1.0);
  Result.FInts := IntsOf([Before, N, After]);
  for B := 0 to Before - 1 do
    for K := 0 to N - 1 do
      for I := 0 to After - 1 do
        { B counts the blocks before the axis, I the places after it }
        Result.Data[B * After + I] := Result.Data[B * After + I] +
          A.Data[(B * N + K) * After + I];
end;

function TGraph.Mean(A: TTensor; Axis: Integer; Keep: Boolean): TTensor;
var
  I, N: Integer;
begin
  N := A.Dim(Axis);
  if N = 0 then
    raise ENeuralError.Create('Mean: the axis is empty');
  Result := Sum(A, Axis, Keep);
  Result.FReals[0] := 1.0 / N;
  for I := 0 to High(Result.Data) do
    Result.Data[I] := Result.Data[I] / N;
end;

function TGraph.Variance(A: TTensor; Axis: Integer; Keep, Sample: Boolean):
  TTensor;
var
  N: Integer;
begin
  N := A.Dim(Axis);
  if N <= Ord(Sample) then
    raise ENeuralError.Create('Variance: too few values');
  { the mean of the squared distances; Sample divides by N - 1 }
  Result := Scale(Sum(Square(Sub(A, Mean(A, Axis, True))), Axis, Keep),
    1.0 / (N - Ord(Sample)));
end;

{ FMore: where in the parent each value comes from }
procedure PickBackward(T: TTensor);
var
  G: TDoubleArray;
  I: Integer;
begin
  G := T.FParents[0].Grad;
  for I := 0 to High(T.FMore) do
    { -1 means that the value comes from nowhere }
    if T.FMore[I] >= 0 then
      G[T.FMore[I]] := G[T.FMore[I]] + T.Grad[I];
end;

function TGraph.MinMax(A: TTensor; Axis, Sign: Integer; Keep: Boolean):
  TTensor;
var
  Before, After, N, B, K, I, P, Best: Integer;
begin
  Axis := AxisOf(Axis, Length(A.Shape));
  Around(A.Shape, Axis, Before, After);
  N := A.Shape[Axis];
  if N = 0 then
    raise ENeuralError.Create('MaxOf, MinOf: the axis is empty');
  Result := Make(Reduced(A.Shape, Axis, Keep), [A], @PickBackward);
  SetLength(Result.FMore, Result.Size);
  for B := 0 to Before - 1 do
    for I := 0 to After - 1 do
    begin
      Best := B * N * After + I;
      for K := 1 to N - 1 do
      begin
        P := (B * N + K) * After + I;
        { the sign turns the search for the largest into one for the smallest
          }
        if Sign * A.Data[P] > Sign * A.Data[Best] then
          Best := P;
      end;
      Result.Data[B * After + I] := A.Data[Best];
      { only the value that was chosen gets a slope }
      Result.FMore[B * After + I] := Best;
    end;
end;

function TGraph.MaxOf(A: TTensor; Axis: Integer; Keep: Boolean): TTensor;
begin
  Result := MinMax(A, Axis, 1, Keep);
end;

function TGraph.MinOf(A: TTensor; Axis: Integer; Keep: Boolean): TTensor;
begin
  Result := MinMax(A, Axis, -1, Keep);
end;

{ FKind: 1 for the logarithm }
procedure SoftmaxBackward(T: TTensor);
var
  G: TDoubleArray;
  N, R, I, P: Integer;
  Sum: Double;
begin
  G := T.FParents[0].Grad;
  N := T.Dim(-1);
  for R := 0 to T.Size div N - 1 do
  begin
    P := R * N;
    Sum := 0.0;
    if T.FKind = 1 then
    begin
      for I := P to P + N - 1 do
        Sum := Sum + T.Grad[I];
      for I := P to P + N - 1 do
        { for the logarithm: the slope less the share times the sum of all
          slopes }
        G[I] := G[I] + T.Grad[I] - T.FReals[I] * Sum;
    end
    else
    begin
      for I := P to P + N - 1 do
        Sum := Sum + T.Grad[I] * T.Data[I];
      for I := P to P + N - 1 do
        { each share grows with its own value and shrinks with all others }
        G[I] := G[I] + T.Data[I] * (T.Grad[I] - Sum);
    end;
  end;
end;

{ Shares of a row; one far below the largest value counts for nothing }
procedure SharesOf(const Data: TDoubleArray; First, Count: Integer;
  var Shares: TDoubleArray; out Largest, All: Double);
var
  I: Integer;
begin
  Largest := Data[First];
  for I := First + 1 to First + Count - 1 do
    Largest := Math.Max(Largest, Data[I]);
  All := 0.0;
  for I := First to First + Count - 1 do
  begin
    Shares[I] := 0.0;
    if Data[I] > Largest - 700.0 then
      { the largest value is taken off first, so that nothing overflows }
      Shares[I] := System.Exp(Data[I] - Largest);
    All := All + Shares[I];
  end;
  for I := First to First + Count - 1 do
    Shares[I] := Shares[I] / All;
end;

function TGraph.Softmax(A: TTensor; Axis: Integer): TTensor;
var
  N, R: Integer;
  Largest, All: Double;
begin
  Axis := AxisOf(Axis, Length(A.Shape));
  { other axes are moved to the end and back }
  if Axis <> High(A.Shape) then
    Exit(Transpose(Softmax(Transpose(A, Axis, -1)), Axis, -1));
  Result := Make(A.Shape, [A], @SoftmaxBackward);
  N := A.Dim(-1);
  if A.Size > 0 then
    for R := 0 to A.Size div N - 1 do
      SharesOf(A.Data, R * N, N, Result.Data, Largest, All);
end;

function TGraph.LogSoftmax(A: TTensor): TTensor;
var
  N, R, I: Integer;
  Largest, All: Double;
begin
  Result := Make(A.Shape, [A], @SoftmaxBackward);
  Result.FKind := 1;
  SetLength(Result.FReals, A.Size);
  N := A.Dim(-1);
  if A.Size > 0 then
    for R := 0 to A.Size div N - 1 do
    begin
      SharesOf(A.Data, R * N, N, Result.FReals, Largest, All);
      for I := R * N to R * N + N - 1 do
        { from the sums directly, so that tiny shares do not become the
          logarithm of 0 }
        Result.Data[I] := A.Data[I] - Largest - Ln(All);
    end;
end;

procedure CumSumBackward(T: TTensor);
var
  G: TDoubleArray;
  B, K, I, N, After, P: Integer;
  Sum: Double;
begin
  G := T.FParents[0].Grad;
  N := T.FInts[1];
  After := T.FInts[2];
  for B := 0 to T.FInts[0] - 1 do
    for I := 0 to After - 1 do
    begin
      Sum := 0.0;
      { a value is in all later sums, so its slope is the sum from there to
        the end }
      for K := N - 1 downto 0 do
      begin
        P := (B * N + K) * After + I;
        Sum := Sum + T.Grad[P];
        G[P] := G[P] + Sum;
      end;
    end;
end;

function TGraph.CumSum(A: TTensor; Axis: Integer): TTensor;
var
  Before, After, N, B, K, I, P: Integer;
begin
  Axis := AxisOf(Axis, Length(A.Shape));
  Around(A.Shape, Axis, Before, After);
  N := A.Shape[Axis];
  Result := Make(A.Shape, [A], @CumSumBackward);
  Result.FInts := IntsOf([Before, N, After]);
  Result.Data := Copy(A.Data);
  for B := 0 to Before - 1 do
    for K := 1 to N - 1 do
      for I := 0 to After - 1 do
      begin
        P := (B * N + K) * After + I;
        { the value of one step before is After places back }
        Result.Data[P] := Result.Data[P] + Result.Data[P - After];
      end;
end;

{ ---- Shape ---- }

procedure SameBackward(T: TTensor);
var
  G: TDoubleArray;
  I: Integer;
begin
  G := T.FParents[0].Grad;
  for I := 0 to High(G) do
    G[I] := G[I] + T.Grad[I];
end;

function TGraph.Reshape(A: TTensor; const AShape: array of Integer): TTensor;
var
  Shape: TIntArray;
  I, Open, Known: Integer;
begin
  Shape := IntsOf(AShape);
  Open := -1;
  Known := 1;
  for I := 0 to High(Shape) do
    { one axis may be left open }
    if (Shape[I] = -1) and (Open < 0) then
      Open := I
    else
      Known := Known * Shape[I];
  if (Open >= 0) and (Known > 0) then
    { its length follows from the others }
    Shape[Open] := A.Size div Known;
  if ShapeSize(Shape) <> A.Size then
    raise ENeuralError.CreateFmt('Reshape: %s does not become %s',
      [A.ShapeText, TextOf(IntsOf(AShape))]);
  Result := Make(Shape, [A], @SameBackward);
  Result.Data := Copy(A.Data);
end;

function TGraph.Permute(A: TTensor; const Order: array of Integer): TTensor;
var
  Shape, Strides, Steps, At, Used: TIntArray;
  Axes, I, P, N, Size: Integer;
begin
  Axes := Length(A.Shape);
  if Length(Order) <> Axes then
    raise ENeuralError.Create('Permute: name every axis once');
  Shape := nil;
  Strides := nil;
  Steps := nil;
  At := nil;
  Used := nil;
  SetLength(Shape, Axes);
  SetLength(Strides, Axes);
  SetLength(Steps, Axes);
  SetLength(At, Axes);
  SetLength(Used, Axes);
  Size := 1;
  { how far apart the values of each axis lie }
  for I := Axes - 1 downto 0 do
  begin
    Strides[I] := Size;
    Size := Size * A.Shape[I];
  end;
  for I := 0 to Axes - 1 do
  begin
    N := AxisOf(Order[I], Axes);
    { no axis twice }
    if Used[N] = 1 then
      raise ENeuralError.Create('Permute: name every axis once');
    Used[N] := 1;
    Shape[I] := A.Shape[N];
    Steps[I] := Strides[N];
  end;
  Result := Make(Shape, [A], @PickBackward);
  SetLength(Result.FMore, A.Size);
  P := 0;
  { count through the new shape and follow along in the old order }
  for I := 0 to A.Size - 1 do
  begin
    Result.Data[I] := A.Data[P];
    Result.FMore[I] := P;
    N := Axes - 1;
    while N >= 0 do
    begin
      Inc(At[N]);
      Inc(P, Steps[N]);
      if At[N] < Shape[N] then
        Break;
      { the axis is full: back to its start }
      Dec(P, Steps[N] * Shape[N]);
      At[N] := 0;
      Dec(N);
    end;
  end;
end;

function TGraph.Transpose(A: TTensor; Axis1, Axis2: Integer): TTensor;
var
  Order: TIntArray;
begin
  Order := CountUp(Length(A.Shape));
  Axis1 := AxisOf(Axis1, Length(A.Shape));
  Axis2 := AxisOf(Axis2, Length(A.Shape));
  { all axes stay but these two }
  Order[Axis1] := Axis2;
  Order[Axis2] := Axis1;
  Result := Permute(A, Order);
end;

function TGraph.Unsqueeze(A: TTensor; Axis: Integer): TTensor;
var
  Shape: TIntArray;
begin
  { the new axis may also be the last one, hence + 1 }
  Axis := AxisOf(Axis, Length(A.Shape) + 1);
  Shape := Copy(A.Shape);
  Insert(1, Shape, Axis);
  Result := Reshape(A, Shape);
end;

function TGraph.Squeeze(A: TTensor; Axis: Integer): TTensor;
begin
  Axis := AxisOf(Axis, Length(A.Shape));
  if A.Shape[Axis] <> 1 then
    raise ENeuralError.CreateFmt('Squeeze: the axis has the length %d',
      [A.Shape[Axis]]);
  Result := Reshape(A, Reduced(A.Shape, Axis, False));
end;

{ FInts: before, length after the axis, then the lengths of the parts }
procedure ConcatBackward(T: TTensor);
var
  G: TDoubleArray;
  Part, B, I, N, After, Row, First: Integer;
begin
  After := T.FInts[1];
  Row := 0;
  for Part := 0 to High(T.FParents) do
    { the length of a row that all parts share }
    Inc(Row, T.FInts[2 + Part] * After);
  First := 0;
  for Part := 0 to High(T.FParents) do
  begin
    G := GradOf(T, Part);
    N := T.FInts[2 + Part] * After;
    if G <> nil then
      for B := 0 to T.FInts[0] - 1 do
        for I := 0 to N - 1 do
          { each part takes its piece of the row }
          G[B * N + I] := G[B * N + I] + T.Grad[B * Row + First + I];
    Inc(First, N);
  end;
end;

function TGraph.Concat(const Parts: array of TTensor; Axis: Integer):
  TTensor;  { entry point }
var
  Shape, Lengths: TIntArray;
  Before, After, Part, B, N, Row, First, I: Integer;
begin
  if Length(Parts) = 0 then
    raise ENeuralError.Create('Concat: no parts');
  Shape := Copy(Parts[0].Shape);
  Axis := AxisOf(Axis, Length(Shape));
  Around(Shape, Axis, Before, After);
  Lengths := nil;
  SetLength(Lengths, Length(Parts));
  Shape[Axis] := 0;
  for Part := 0 to High(Parts) do
  begin
    if Length(Parts[Part].Shape) <> Length(Shape) then
      raise ENeuralError.Create('Concat: the parts have different axes');
    { all axes but this one have to agree }
    for I := 0 to High(Shape) do
      if (I <> Axis) and (Parts[Part].Shape[I] <> Shape[I]) then
        raise ENeuralError.CreateFmt('Concat: %s does not fit to %s',
          [Parts[Part].ShapeText, Parts[0].ShapeText]);
    Lengths[Part] := Parts[Part].Shape[Axis];
    Inc(Shape[Axis], Lengths[Part]);
  end;
  Result := Make(Shape, Parts, @ConcatBackward);
  Result.FInts := System.Concat(IntsOf([Before, After]), Lengths);
  Row := Shape[Axis] * After;
  First := 0;
  for Part := 0 to High(Parts) do
  begin
    N := Lengths[Part] * After;
    if N > 0 then
      { row by row, one part next to the other }
      for B := 0 to Before - 1 do
        Move(Parts[Part].Data[B * N], Result.Data[B * Row + First], N *
          SizeOf(Double));
    Inc(First, N);
  end;
end;

function TGraph.Stack(const Parts: array of TTensor; Axis: Integer): TTensor;
var
  Thick: TTensors;
  I: Integer;
begin
  Thick := nil;
  SetLength(Thick, Length(Parts));
  for I := 0 to High(Parts) do
    { each part gets a new axis, along which they are joined }
    Thick[I] := Unsqueeze(Parts[I], Axis);
  Result := Concat(Thick, Axis);
end;

function TGraph.Select(A: TTensor; Axis: Integer; const Indices: TIntArray):
  TTensor;
var
  Shape: TIntArray;
  Before, After, N, B, K, I, P, Place: Integer;
begin
  Axis := AxisOf(Axis, Length(A.Shape));
  Around(A.Shape, Axis, Before, After);
  N := A.Shape[Axis];
  Shape := Copy(A.Shape);
  Shape[Axis] := Length(Indices);
  Result := Make(Shape, [A], @PickBackward);
  SetLength(Result.FMore, Result.Size);
  P := 0;
  for B := 0 to Before - 1 do
    for K := 0 to High(Indices) do
    begin
      { every place is checked, as a wrong one would read foreign memory }
      if (Indices[K] < 0) or (Indices[K] >= N) then
        raise ENeuralError.CreateFmt('Select: place %d of %d', [Indices[K],
          N]);
      Place := (B * N + Indices[K]) * After;
      for I := 0 to After - 1 do
      begin
        Result.Data[P] := A.Data[Place + I];
        { a place can be taken several times; its slopes add up }
        Result.FMore[P] := Place + I;
        Inc(P);
      end;
    end;
end;

{ FInts: blocks, length of a block, distance between blocks, first place }
procedure SliceBackward(T: TTensor);
var
  G: TDoubleArray;
  B, I, Long, From, Place: Integer;
begin
  G := T.FParents[0].Grad;
  Long := T.FInts[1];
  for B := 0 to T.FInts[0] - 1 do
  begin
    From := B * Long;
    Place := T.FInts[3] + B * T.FInts[2];
    for I := 0 to Long - 1 do
      G[Place + I] := G[Place + I] + T.Grad[From + I];
  end;
end;

function TGraph.Slice(A: TTensor; Axis, Start, Count: Integer): TTensor;
var
  Shape: TIntArray;
  Before, After, N, B: Integer;
begin
  Axis := AxisOf(Axis, Length(A.Shape));
  Around(A.Shape, Axis, Before, After);
  N := A.Shape[Axis];
  { a negative start counts from the end }
  if Start < 0 then
    Inc(Start, N);
  if (Start < 0) or (Count < 0) or (Start > N - Count) then
    raise ENeuralError.CreateFmt('Slice: %d places from %d of %d', [Count,
      Start, N]);
  Shape := Copy(A.Shape);
  Shape[Axis] := Count;
  Result := Make(Shape, [A], @SliceBackward);
  Result.FInts := TIntArray.Create(Before, Count * After, N * After, Start *
    After);
  if Result.Data <> nil then
    for B := 0 to Before - 1 do
      { whole blocks at once }
      Move(A.Data[(B * N + Start) * After], Result.Data[B * Count * After],
        Count * After * SizeOf(Double));
end;

function TGraph.Expand(A: TTensor; const AShape: array of Integer): TTensor;
var
  Shape: TIntArray;
  I, K: Integer;
begin
  Shape := IntsOf(AShape);
  for I := 0 to High(Shape) do
  begin
    K := I - (Length(Shape) - Length(A.Shape));
    { -1 keeps the length of that axis }
    if (Shape[I] = -1) and (K >= 0) then
      Shape[I] := A.Shape[K];
  end;
  { adding zeros of the wanted shape repeats the values }
  Result := Add(A, Zeros(Shape));
  if not SameShape(Result.Shape, Shape) then
    raise ENeuralError.CreateFmt('Expand: %s does not become %s',
      [A.ShapeText, TextOf(Shape)]);
end;

function TGraph.Pad(A: TTensor; Axis, Before, After: Integer): TTensor;
var
  Shape, Tail: TIntArray;
begin
  Axis := AxisOf(Axis, Length(A.Shape));
  if (Before < 0) or (After < 0) then
    raise ENeuralError.Create('Pad: the numbers are 0 or more');
  Shape := Copy(A.Shape);
  Tail := Copy(A.Shape);
  Shape[Axis] := Before;
  Tail[Axis] := After;
  { zeros in front and behind }
  Result := Concat([Zeros(Shape), A, Zeros(Tail)], Axis);
end;

{ ---- Kernels ---- }

procedure EmbeddingBackward(T: TTensor);
var
  G: TDoubleArray;
  Width, I, K: Integer;
begin
  G := T.FParents[0].Grad;
  Width := T.Dim(-1);
  for I := 0 to High(T.FInts) do
    for K := 0 to Width - 1 do
      { a row that was looked up several times collects all its slopes }
      G[T.FInts[I] * Width + K] := G[T.FInts[I] * Width + K] +
        T.Grad[I * Width + K];
end;

function TGraph.Embedding(Weight: TTensor; const Indices: TIntArray;
  const AShape: array of Integer): TTensor;
var
  Width, I, K: Integer;
begin
  if (Length(Weight.Shape) <> 2) or (ShapeSize(AShape) <> Length(Indices))
    then
    raise ENeuralError.Create('Embedding: the numbers do not fill the shape');
  Width := Weight.Shape[1];
  Result := Make(System.Concat(IntsOf(AShape), IntsOf([Width])), [Weight],
    @EmbeddingBackward);
  Result.FInts := Copy(Indices);
  { each number stands for a row of the weights }
  for I := 0 to High(Indices) do
  begin
    if (Indices[I] < 0) or (Indices[I] >= Weight.Shape[0]) then
      raise ENeuralError.CreateFmt('Embedding: number %d of %d',
        [Indices[I], Weight.Shape[0]]);
    for K := 0 to Width - 1 do
      Result.Data[I * Width + K] := Weight.Data[Indices[I] * Width + K];
  end;
end;

{ Calls for each weight the values it meets. FInts: stride, padding,
  dilation, groups. Forward adds weight * X to Y; backward the reverse. }
procedure RunConv(X, Weight, Y, GX, GW: PDouble; Batch, Ins, Long, Outs,
  Width, Steps: Integer; const Settings: TIntArray; Forward: Boolean);
var
  B, O, C, K, S, GroupIns, GroupOuts, First, Last, Shift, Stride,
    Dilation: Integer;
  Source, Target, Slope: PDouble;
  W, Sum: Double;
begin
  Stride := Settings[0];
  Dilation := Settings[2];
  { each group of outputs sees only its group of inputs }
  GroupIns := Ins div Settings[3];
  GroupOuts := Outs div Settings[3];
  for B := 0 to Batch - 1 do
    for O := 0 to Outs - 1 do
    begin
      Target := Y + (B * Outs + O) * Steps;
      for C := 0 to GroupIns - 1 do
      begin
        { the channel of the inputs, whose group follows from the output }
        S := (B * Ins + (O div GroupOuts) * GroupIns + C) * Long;
        for K := 0 to Width - 1 do
        begin
          { the steps whose place Step * Stride + Shift is within X }
          Shift := K * Dilation - Settings[1];
          First := 0;
          if Shift < 0 then
            First := (-Shift + Stride - 1) div Stride;
          Last := -1;
          if Long - 1 - Shift >= 0 then
            Last := Math.Min(Steps - 1, (Long - 1 - Shift) div Stride);
          if Last < First then
            Continue;
          Source := X + S + Shift;
          W := Weight[(O * GroupIns + C) * Width + K];
          { the bounds are known, so the inner loops need no test }
          if Forward then
          begin
            while First <= Last do
            begin
              Target[First] := Target[First] + W * Source[First * Stride];
              Inc(First);
            end;
            Continue;
          end;
          Sum := 0.0;
          if GX <> nil then
            Slope := GX + S + Shift
          else
            Slope := nil;
          while First <= Last do
          begin
            { the slope of a weight: all pairs of input and output that it
              joined }
            Sum := Sum + Target[First] * Source[First * Stride];
            if Slope <> nil then
              Slope[First * Stride] := Slope[First * Stride] + W *
                Target[First];
            Inc(First);
          end;
          if GW <> nil then
            GW[(O * GroupIns + C) * Width + K] := GW[(O * GroupIns + C) *
              Width + K] + Sum;
        end;
      end;
    end;
end;

function PointerTo(const Data: TDoubleArray): PDouble;
begin
  Result := nil;
  if Data <> nil then
    Result := @Data[0];
end;

procedure ConvBackward(T: TTensor);
var
  X, W: TTensor;
  GB: TDoubleArray;
  Steps, B, O, I: Integer;
begin
  X := T.FParents[0];
  W := T.FParents[1];
  Steps := T.Dim(-1);
  { here the outputs are the slopes of the result }
  RunConv(PointerTo(X.Data), PointerTo(W.Data), PointerTo(T.Grad),
    PointerTo(GradOf(T, 0)), PointerTo(GradOf(T, 1)), X.Shape[0], X.Shape[1],
    X.Shape[2], W.Shape[0], W.Shape[2], Steps, T.FInts, False);
  GB := GradOf(T, 2);
  if GB <> nil then
    { the bias went into every step of its channel }
    for B := 0 to X.Shape[0] - 1 do
      for O := 0 to High(GB) do
        for I := 0 to Steps - 1 do
          GB[O] := GB[O] + T.Grad[(B * Length(GB) + O) * Steps + I];
end;

function TGraph.Conv1d(X, Weight, Bias: TTensor; Stride, PadBefore, PadAfter,
  Dilation, Groups: Integer): TTensor;  { entry point }
var
  Outs, Steps, B, O, I, Room: Integer;
begin
  if (Length(X.Shape) <> 3) or (Length(Weight.Shape) <> 3) or (Stride < 1) or
    (Dilation < 1) or (Groups < 1) or (PadBefore < 0) or (PadAfter < 0) then
    raise ENeuralError.Create('Conv1d: values and weights have three axes');
  Outs := Weight.Shape[0];
  if (Weight.Shape[1] * Groups <> X.Shape[1]) or (Outs mod Groups <> 0) then
    raise ENeuralError.CreateFmt('Conv1d: values %s and weights %s',
      [X.ShapeText, Weight.ShapeText]);
  { the dilated kernel is Dilation * (Width - 1) + 1 places long }
  Room := X.Shape[2] + PadBefore + PadAfter - Dilation * (Weight.Shape[2] -
    1) - 1;
  if Room < 0 then
    raise ENeuralError.Create('Conv1d: the kernel is wider than the values');
  { one step more for each stride that fits }
  Steps := Room div Stride + 1;
  Result := Make([X.Shape[0], Outs, Steps], [X, Weight, Bias],
    @ConvBackward);
  Result.FInts := IntsOf([Stride, PadBefore, Dilation, Groups]);
  RunConv(PointerTo(X.Data), PointerTo(Weight.Data), PointerTo(Result.Data),
    nil, nil, X.Shape[0], X.Shape[1], X.Shape[2], Outs, Weight.Shape[2],
    Steps, Result.FInts, True);
  if Bias <> nil then
    for B := 0 to X.Shape[0] - 1 do
      for O := 0 to Outs - 1 do
        for I := 0 to Steps - 1 do
          Result.Data[(B * Outs + O) * Steps + I] := Result.Data[(B * Outs +
            O) * Steps + I] + Bias.Data[O];
end;

function TGraph.MaxPool1d(X: TTensor; Width, Stride, Padding,
  Dilation: Integer; CeilMode: Boolean): TTensor;
var
  Shape: TIntArray;
  Long, Steps, Room, R, S, K, P, Best: Integer;
begin
  if (Width < 1) or (Stride < 1) or (Dilation < 1) or (2 * Padding > Width)
    or (Padding < 0) then
    raise ENeuralError.Create('MaxPool1d: a setting is out of range');
  Long := X.Dim(-1);
  { the same rule for the steps as in Conv1d }
  Room := Long + 2 * Padding - Dilation * (Width - 1) - 1;
  if Room < 0 then
    raise ENeuralError.Create('MaxPool1d: the window is wider than the ' +
      'values');
  Steps := Room div Stride + 1;
  { a last window that is not full must still begin within the values }
  if CeilMode and (Room mod Stride > 0) and (Steps * Stride < Long + Padding)
    then
    Inc(Steps);
  Shape := Copy(X.Shape);
  Shape[High(Shape)] := Steps;
  Result := Make(Shape, [X], @PickBackward);
  SetLength(Result.FMore, Result.Size);
  for R := 0 to X.Size div Long - 1 do
    for S := 0 to Steps - 1 do
    begin
      { places outside of the values do not take part }
      Best := -1;
      for K := 0 to Width - 1 do
      begin
        P := S * Stride + K * Dilation - Padding;
        if (P < 0) or (P >= Long) then
          Continue;
        P := R * Long + P;
        if (Best < 0) or (X.Data[P] > X.Data[Best]) then
          Best := P;
      end;
      Result.Data[R * Steps + S] := X.Data[Best];
      Result.FMore[R * Steps + S] := Best;
    end;
end;

procedure AvgPoolBackward(T: TTensor);
var
  G: TDoubleArray;
  Long, Steps, R, S, K, P: Integer;
begin
  G := T.FParents[0].Grad;
  Long := T.FParents[0].Dim(-1);
  Steps := T.Dim(-1);
  for R := 0 to Length(G) div Long - 1 do
    for S := 0 to Steps - 1 do
      for K := 0 to T.FInts[0] - 1 do
      begin
        P := S * T.FInts[1] + K - T.FInts[2];
        if (P >= 0) and (P < Long) then
          { each value in the window has an equal share }
          G[R * Long + P] := G[R * Long + P] + T.Grad[R * Steps + S] /
            T.FInts[0];
      end;
end;

function TGraph.AvgPool1d(X: TTensor; Width, Stride, Padding: Integer):
  TTensor;
var
  Shape: TIntArray;
  Long, Steps, R, S, K, P: Integer;
  Total: Double;
begin
  Long := X.Dim(-1);
  if (Width < 1) or (Stride < 1) or (Padding < 0) or (2 * Padding > Width) or
    (Long + 2 * Padding < Width) then
    raise ENeuralError.Create('AvgPool1d: a setting is out of range');
  { the padding counts as zeros, so the divisor is always Width }
  Steps := (Long + 2 * Padding - Width) div Stride + 1;
  Shape := Copy(X.Shape);
  Shape[High(Shape)] := Steps;
  Result := Make(Shape, [X], @AvgPoolBackward);
  Result.FInts := IntsOf([Width, Stride, Padding]);
  for R := 0 to X.Size div Long - 1 do
    for S := 0 to Steps - 1 do
    begin
      Total := 0.0;
      for K := 0 to Width - 1 do
      begin
        P := S * Stride + K - Padding;
        if (P >= 0) and (P < Long) then
          Total := Total + X.Data[R * Long + P];
      end;
      Result.Data[R * Steps + S] := Total / Width;
    end;
end;

{ FReals: one by the standard deviation of each row }
procedure LayerNormBackward(T: TTensor);
var
  G: TDoubleArray;
  N, R, I, P: Integer;
  Mean, Along: Double;
begin
  G := T.FParents[0].Grad;
  N := T.FInts[0];
  for R := 0 to High(T.FReals) do
  begin
    P := R * N;
    Mean := 0.0;
    Along := 0.0;
    for I := P to P + N - 1 do
    begin
      { the mean of the slopes, and their share along the result itself }
      Mean := Mean + T.Grad[I] / N;
      Along := Along + T.Grad[I] * T.Data[I] / N;
    end;
    for I := P to P + N - 1 do
      { a shift or a stretch of the row has no effect, so both are taken out }
      G[I] := G[I] + T.FReals[R] * (T.Grad[I] - Mean - Along * T.Data[I]);
  end;
end;

function TGraph.LayerNorm(X: TTensor; Axes: Integer; Epsilon: Double):
  TTensor;
var
  N, R, I, P: Integer;
  Middle, Spread: Double;
begin
  if (Axes < 1) or (Axes > Length(X.Shape)) then
    raise ENeuralError.Create('LayerNorm: too many axes');
  { so many values form one row }
  N := ShapeSize(Copy(X.Shape, Length(X.Shape) - Axes, Axes));
  Result := Make(X.Shape, [X], @LayerNormBackward);
  Result.FInts := IntsOf([N]);
  if X.Size = 0 then
    Exit;
  SetLength(Result.FReals, X.Size div N);
  for R := 0 to High(Result.FReals) do
  begin
    P := R * N;
    Middle := 0.0;
    for I := P to P + N - 1 do
      Middle := Middle + X.Data[I];
    Middle := Middle / N;
    Spread := 0.0;
    for I := P to P + N - 1 do
      Spread := Spread + Sqr(X.Data[I] - Middle);
    { Epsilon keeps a constant row from a division by 0 }
    Result.FReals[R] := 1.0 / System.Sqrt(Spread / N + Epsilon);
    for I := P to P + N - 1 do
      Result.Data[I] := (X.Data[I] - Middle) * Result.FReals[R];
  end;
end;

end.
