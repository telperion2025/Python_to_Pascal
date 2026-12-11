unit TorchX;

{ TorchX - tensor + autograd core in the style of PyTorch
  (original implementation, units/extras).

  Built on the NDArray unit (float64/int64 storage,
  broadcasting ops, reductions, matmul). Reverse-mode
  autograd uses an explicit tape of operation records with
  broadcast-aware gradient reduction (sum-to-shape), verified
  against real PyTorch 2.2.2 gradients (probed 2026-12-11)
  and finite differences.

  Scope: float64/int64 tensors over NDArray shapes (scalar
  tensors have shape []), elementwise binary/scalar ops,
  unary exp/log/sqrt/tanh/sigmoid/relu/clamp/pow, 2-D matmul,
  sum/mean reductions, reshape, 2-axis transpose, detach,
  factories (zeros/ones/full/arange/linspace/eye/randn with
  own SplitMix64+Box-Muller RNG - sequences do not match
  PyTorch's). No in-place ops, no views (ops copy), no
  min/max reductions, no autograd through int tensors. The
  tape is cleared by each backward() unless retained.

  Part 2 adds softmax/log-softmax, MSE/L1/cross-entropy
  losses, nn-style modules (Linear over 2-D inputs,
  Sequential, ReLU/Sigmoid/Tanh activations, Flatten) and
  SGD/Adam optimizers, verified against PyTorch 2.2.2
  float64. Documented deviations: Linear weight init is
  randn scaled by sqrt(1/in_features) with zero bias (not
  PyTorch's kaiming-uniform values), optimizers capture
  their parameter list at construction, and there are no
  dropout/embedding/convolution modules, LR schedulers or
  in-place parameter updates outside the optimizers. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, NDArray;

type
  ETorchError = class(Exception);

  TTensor = class
  private
    FData: TNDArray;
    FShape: TIntArray;
    FIsFloat: Boolean;
    FRequiresGrad: Boolean;
    FIsLeaf: Boolean;
    FGrad: TNDArray;
    FHasGrad: Boolean;
  public
    constructor Create(const Data: TNDArray;
      const Shape: TIntArray; IsFloat: Boolean;
      RequiresGrad: Boolean; IsLeaf: Boolean);
    destructor Destroy; override;
    function Numel: Integer;
    function DimCount: Integer;
    procedure GetShape(out Shape: TIntArray);
    function IsFloat64: Boolean;
    function RequiresGrad: Boolean;
    function IsLeaf: Boolean;
    function FlatAt(Index: Integer): Double;
    function FlatIntAt(Index: Integer): Int64;
    function HasGrad: Boolean;
    function GradFlatAt(Index: Integer): Double;
    procedure ZeroGrad;
    function Clone: TTensor;
    function Detach: TTensor;
  end;

function TensorFloat(const Data: array of Double;
  const Shape: array of Integer): TTensor;
function TensorInt(const Data: array of Int64;
  const Shape: array of Integer): TTensor;
function TensorScalar(V: Double): TTensor;
function TensorParam(const Data: array of Double;
  const Shape: array of Integer): TTensor;
function TensorZeros(const Shape: array of Integer): TTensor;
function TensorOnes(const Shape: array of Integer): TTensor;
function TensorFull(const Shape: array of Integer;
  V: Double): TTensor;
function TensorEye(N: Integer): TTensor;
function TensorArange(Start, Stop, Step: Double): TTensor;
function TensorLinspace(Start, Stop: Double;
  N: Integer): TTensor;
function TensorRandn(const Shape: array of Integer;
  Seed: Int64): TTensor;
function TensorRandnU(const Shape: array of Integer;
  Seed: Int64): TTensor;

function TensorAdd(A, B: TTensor): TTensor;
function TensorSub(A, B: TTensor): TTensor;
function TensorMul(A, B: TTensor): TTensor;
function TensorDiv(A, B: TTensor): TTensor;
function TensorNeg(A: TTensor): TTensor;
function TensorAddScalar(A: TTensor; V: Double): TTensor;
function TensorSubScalar(A: TTensor; V: Double): TTensor;
function TensorScalarSub(V: Double; A: TTensor): TTensor;
function TensorMulScalar(A: TTensor; V: Double): TTensor;
function TensorDivScalar(A: TTensor; V: Double): TTensor;
function TensorScalarDiv(V: Double; A: TTensor): TTensor;
function TensorPowScalar(A: TTensor; V: Double): TTensor;
function TensorPow(A, B: TTensor): TTensor;
function TensorExp(A: TTensor): TTensor;
function TensorLog(A: TTensor): TTensor;
function TensorSqrt(A: TTensor): TTensor;
function TensorTanh(A: TTensor): TTensor;
function TensorSigmoid(A: TTensor): TTensor;
function TensorRelu(A: TTensor): TTensor;
function TensorClamp(A: TTensor;
  MinV, MaxV: Double): TTensor;
function TensorMatMul(A, B: TTensor): TTensor;
function TensorSumAll(A: TTensor): TTensor;
function TensorSumAxis(A: TTensor; Axis: Integer;
  KeepDim: Boolean = False): TTensor;
function TensorMeanAll(A: TTensor): TTensor;
function TensorMeanAxis(A: TTensor; Axis: Integer;
  KeepDim: Boolean = False): TTensor;
function TensorReshape(A: TTensor;
  const NewShape: array of Integer): TTensor;
function TensorTranspose(A: TTensor;
  D0, D1: Integer): TTensor;
function TensorBackward(Loss: TTensor;
  RetainGraph: Boolean = False): Boolean;
procedure TensorClearTape;
procedure SetGradEnabled(V: Boolean);
function GetGradEnabled: Boolean;
function TensorAbs(A: TTensor): TTensor;
function TensorSoftmax(A: TTensor; Axis: Integer): TTensor;
function TensorLogSoftmax(A: TTensor; Axis: Integer): TTensor;
function LossMSE(Pred, Target: TTensor): TTensor;
function LossL1(Pred, Target: TTensor): TTensor;
function LossCrossEntropy(Logits: TTensor;
  const Labels: array of Integer): TTensor;
procedure TensorSetFlat(T: TTensor; Index: Integer;
  V: Double);

type
  TTensorArray = array of TTensor;

  TModule = class
  private
    FParams: TTensorArray;
    FModules: array of TModule;
    FTraining: Boolean;
  public
    constructor Create;
    destructor Destroy; override;
    procedure AddParam(P: TTensor);
    procedure AddModule(M: TModule);
    function ParamCount: Integer;
    function ParamAt(Index: Integer): TTensor;
    function ModuleCount: Integer;
    function ModuleAt(Index: Integer): TModule;
    function ParametersList: TTensorArray;
    procedure ZeroGrad;
    procedure SetTraining(V: Boolean);
    function IsTraining: Boolean;
    function Forward(X: TTensor): TTensor; virtual; abstract;
  end;

  TLinear = class(TModule)
  private
    FWeight, FBias: TTensor;
    FInF, FOutF: Integer;
    FHasBias: Boolean;
  public
    constructor Create(InFeatures, OutFeatures: Integer;
      Seed: Int64);
    constructor CreateWith(W, B: TTensor);
    function WeightTensor: TTensor;
    function BiasTensor: TTensor;
    function HasBias: Boolean;
    function InFeatures: Integer;
    function OutFeatures: Integer;
    function Forward(X: TTensor): TTensor; override;
  end;

  TReluModule = class(TModule)
  public
    function Forward(X: TTensor): TTensor; override;
  end;

  TSigmoidModule = class(TModule)
  public
    function Forward(X: TTensor): TTensor; override;
  end;

  TTanhModule = class(TModule)
  public
    function Forward(X: TTensor): TTensor; override;
  end;

  TFlattenModule = class(TModule)
  private
    FStartDim: Integer;
  public
    constructor Create(StartDim: Integer = 1);
    function StartDimValue: Integer;
    function Forward(X: TTensor): TTensor; override;
  end;

  TSequential = class(TModule)
  public
    function Forward(X: TTensor): TTensor; override;
  end;

  TOptimizer = class
  private
    FParams: TTensorArray;
  public
    constructor Create(const Params: array of TTensor);
    function ParamCount: Integer;
    function ParamAt(Index: Integer): TTensor;
    procedure ZeroGrad;
    procedure Step; virtual; abstract;
  end;

  TDoubleArrayArray = array of TDoubleArray;

  TSGD = class(TOptimizer)
  private
    FLR, FMomentum, FWeightDecay: Double;
    FVel: TDoubleArrayArray;
    FStateInit: Boolean;
  public
    constructor Create(const Params: array of TTensor;
      LR: Double = 0.001; Momentum: Double = 0;
      WeightDecay: Double = 0);
    procedure Step; override;
    property LearningRate: Double read FLR write FLR;
    property Momentum: Double read FMomentum write FMomentum;
    property WeightDecay: Double
      read FWeightDecay write FWeightDecay;
  end;

  TAdam = class(TOptimizer)
  private
    FLR, FBeta1, FBeta2, FEps, FWeightDecay: Double;
    FM1, FM2: TDoubleArrayArray;
    FStateInit: Boolean;
    FStepCount: Integer;
  public
    constructor Create(const Params: array of TTensor;
      LR: Double = 0.001; Beta1: Double = 0.9;
      Beta2: Double = 0.999; Eps: Double = 1e-8;
      WeightDecay: Double = 0);
    procedure Step; override;
    property LearningRate: Double read FLR write FLR;
    property Beta1: Double read FBeta1 write FBeta1;
    property Beta2: Double read FBeta2 write FBeta2;
    property Eps: Double read FEps write FEps;
    property WeightDecay: Double
      read FWeightDecay write FWeightDecay;
  end;

implementation

uses
  Math;

{ ---- shape helpers ---- }

function ShapeNumel(const Shape: TIntArray): Integer;
var
  I: Integer;
begin
  Result := 1;
  for I := 0 to High(Shape) do
    Result := Result * Shape[I];
end;

function CopyShape(const Shape: TIntArray): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Shape));
  for I := 0 to High(Shape) do
    Result[I] := Shape[I];
end;

function NdShapeOf(Shape: TIntArray): TIntArray;
begin
  if Length(Shape) = 0 then
  begin
    Result := nil;
    SetLength(Result, 1);
    Result[0] := 1;
  end
  else
    Result := CopyShape(Shape);
end;

function BroadcastShape(const A, B: TIntArray): TIntArray;
var
  N, I, DA, DB, RA: Integer;
begin
  N := Length(A);
  if Length(B) > N then
    N := Length(B);
  Result := nil;
  SetLength(Result, N);
  for I := 0 to N - 1 do
  begin
    DA := 1;
    DB := 1;
    if I >= N - Length(A) then
      DA := A[I - (N - Length(A))];
    if I >= N - Length(B) then
      DB := B[I - (N - Length(B))];
    if DA = DB then
      Result[I] := DA
    else if DA = 1 then
      Result[I] := DB
    else if DB = 1 then
      Result[I] := DA
    else
    begin
      RA := I;
      raise ETorchError.Create(Format(
        'The size of tensor a (%d) must match the size of tensor b (%d) at non-singleton dimension %d',
        [DA, DB, RA]));
    end;
  end;
end;

function ResolveShape(const Shape: TIntArray;
  Numel: Integer): TIntArray;
var
  I, Known, NegIdx: Integer;
begin
  Result := CopyShape(Shape);
  Known := 1;
  NegIdx := -1;
  for I := 0 to High(Result) do
  begin
    if Result[I] = -1 then
      NegIdx := I
    else if Result[I] < 0 then
      raise ETorchError.Create('shape must be non-negative');
    if Result[I] > 0 then
      Known := Known * Result[I];
  end;
  if NegIdx >= 0 then
  begin
    if (Numel mod Known) <> 0 then
      raise ETorchError.Create(
        'shape ''[-1]'' is invalid for input of size');
    Result[NegIdx] := Numel div Known;
  end
  else if Known <> Numel then
    raise ETorchError.Create(
      'shape is invalid for input of size');
end;

{ ---- tensor ---- }

constructor TTensor.Create(const Data: TNDArray;
  const Shape: TIntArray; IsFloat: Boolean;
  RequiresGrad: Boolean; IsLeaf: Boolean);
begin
  inherited Create;
  FData := Data;
  FShape := CopyShape(Shape);
  FIsFloat := IsFloat;
  FRequiresGrad := RequiresGrad;
  FIsLeaf := IsLeaf;
  FHasGrad := False;
end;

destructor TTensor.Destroy;
begin
  inherited Destroy;
end;

function TTensor.Numel: Integer;
begin
  Result := ShapeNumel(FShape);
end;

function TTensor.DimCount: Integer;
begin
  Result := Length(FShape);
end;

procedure TTensor.GetShape(out Shape: TIntArray);
begin
  Shape := CopyShape(FShape);
end;

function TTensor.IsFloat64: Boolean;
begin
  Result := FIsFloat;
end;

function TTensor.RequiresGrad: Boolean;
begin
  Result := FRequiresGrad;
end;

function TTensor.IsLeaf: Boolean;
begin
  Result := FIsLeaf;
end;

function TTensor.FlatAt(Index: Integer): Double;
begin
  if FIsFloat then
    Result := FData.Data[Index]
  else
    Result := Double(FData.IntData[Index]);
end;

function TTensor.FlatIntAt(Index: Integer): Int64;
begin
  if FIsFloat then
    Result := Trunc(FData.Data[Index])
  else
    Result := FData.IntData[Index];
end;

function TTensor.HasGrad: Boolean;
begin
  Result := FHasGrad;
end;

function TTensor.GradFlatAt(Index: Integer): Double;
begin
  if FHasGrad then
    Result := FGrad.Data[Index]
  else
    Result := 0;
end;

procedure TTensor.ZeroGrad;
begin
  FHasGrad := False;
  FGrad.Data := nil;
  FGrad.IntData := nil;
  FGrad.BoolData := nil;
end;

function TTensor.Clone: TTensor;
begin
  Result := TTensor.Create(NDArrayCopy(FData), FShape,
    FIsFloat, False, True);
end;

function TTensor.Detach: TTensor;
begin
  Result := TTensor.Create(NDArrayCopy(FData), FShape,
    FIsFloat, False, True);
end;

function MakeTensor(const ND: TNDArray;
  const TorchShape: TIntArray;
  IsFloat: Boolean; RequiresGrad: Boolean): TTensor;
begin
  Result := TTensor.Create(ND, TorchShape, IsFloat,
    RequiresGrad, False);
end;

function FloatResult(const ND: TNDArray;
  const TorchShape: TIntArray;
  RequiresGrad: Boolean): TTensor;
begin
  Result := MakeTensor(ND, TorchShape, True, RequiresGrad);
end;

function ToFloatND(T: TTensor): TNDArray;
begin
  if T.FIsFloat then
    Result := NDArrayCopy(T.FData)
  else
    Result := NDArrayToFloat64(T.FData);
end;

{ ---- tape ---- }

const
  opAdd = 1;
  opSub = 2;
  opMul = 3;
  opDiv = 4;
  opNeg = 5;
  opAddScalar = 6;
  opSubScalar = 7;
  opScalarSub = 8;
  opMulScalar = 9;
  opDivScalar = 10;
  opScalarDiv = 11;
  opPowScalar = 12;
  opPow = 13;
  opExp = 14;
  opLog = 15;
  opSqrt = 16;
  opTanh = 17;
  opSigmoid = 18;
  opRelu = 19;
  opClamp = 20;
  opMatMul = 21;
  opSumAll = 22;
  opSumAxis = 23;
  opMeanAll = 24;
  opMeanAxis = 25;
  opReshape = 26;
  opTranspose = 27;
  opAbs = 28;
  opSoftmax = 29;
  opLogSoftmax = 30;
  opCrossEntropy = 31;

type
  TTapeNode = record
    Op: Integer;
    OutT: TTensor;
    Inputs: array of TTensor;
    InputReq: array of Boolean;
    Saved: array of TTensor;
    AuxD, AuxD2: Double;
    AuxI, AuxJ: Integer;
    AuxShape: TIntArray;
  end;

var
  Tape: array of TTapeNode;
  GradOn: Boolean = True;

procedure SetGradEnabled(V: Boolean);
begin
  GradOn := V;
end;

function GetGradEnabled: Boolean;
begin
  Result := GradOn;
end;

procedure TensorClearTape;
begin
  Tape := nil;
end;

function ShouldRecord(const Inputs: array of TTensor): Boolean;
var
  I: Integer;
begin
  Result := False;
  if not GradOn then
    Exit;
  for I := 0 to High(Inputs) do
    if Inputs[I].FRequiresGrad and Inputs[I].FIsFloat then
      Exit(True);
end;

procedure RecordNode(Op: Integer; OutT: TTensor;
  const Inputs: array of TTensor;
  const Saved: array of TTensor;
  AuxD, AuxD2: Double; AuxI, AuxJ: Integer;
  const AuxShape: TIntArray);
var
  N: TTapeNode;
  I: Integer;
begin
  N.Op := Op;
  N.OutT := OutT;
  N.Inputs := nil;
  SetLength(N.Inputs, Length(Inputs));
  N.InputReq := nil;
  SetLength(N.InputReq, Length(Inputs));
  for I := 0 to High(Inputs) do
  begin
    N.Inputs[I] := Inputs[I];
    N.InputReq[I] := Inputs[I].FRequiresGrad and
      Inputs[I].FIsFloat;
  end;
  N.Saved := nil;
  SetLength(N.Saved, Length(Saved));
  for I := 0 to High(Saved) do
    N.Saved[I] := Saved[I];
  N.AuxD := AuxD;
  N.AuxD2 := AuxD2;
  N.AuxI := AuxI;
  N.AuxJ := AuxJ;
  N.AuxShape := CopyShape(AuxShape);
  SetLength(Tape, Length(Tape) + 1);
  Tape[High(Tape)] := N;
end;

{ ---- flat expansion / reduction helpers ---- }

function StridesOf(const Shape: TIntArray): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Shape));
  for I := High(Shape) downto 0 do
  begin
    if I = High(Shape) then
      Result[I] := 1
    else
      Result[I] := Result[I + 1] * Shape[I + 1];
  end;
end;

procedure DecodeIndex(Flat: Integer; const Shape: TIntArray;
  out Idx: TIntArray);
var
  I, Rem: Integer;
  Strides: TIntArray;
begin
  Strides := StridesOf(Shape);
  Idx := nil;
  SetLength(Idx, Length(Shape));
  Rem := Flat;
  for I := 0 to High(Shape) do
  begin
    Idx[I] := Rem div Strides[I];
    Rem := Rem - Idx[I] * Strides[I];
  end;
end;

function EncodeIndex(const Idx: TIntArray;
  const Shape: TIntArray): Integer;
var
  I: Integer;
  Strides: TIntArray;
begin
  Strides := StridesOf(Shape);
  Result := 0;
  for I := 0 to High(Shape) do
    Result := Result + Idx[I] * Strides[I];
end;

function MapIndexTo(const Idx: TIntArray;
  const FromShape, ToShape: TIntArray): Integer;
{ trailing-aligned index mapping from ToShape coords to FromShape flat }
var
  I, Dim, FromDim, Off: Integer;
  FromIdx: TIntArray;
begin
  FromIdx := nil;
  SetLength(FromIdx, Length(FromShape));
  Off := Length(ToShape) - Length(FromShape);
  for I := 0 to High(FromShape) do
  begin
    Dim := Idx[I + Off];
    FromDim := FromShape[I];
    if FromDim = 1 then
      FromIdx[I] := 0
    else
      FromIdx[I] := Dim;
  end;
  Result := EncodeIndex(FromIdx, FromShape);
end;

function ExpandFlat(const Data: TDoubleArray;
  const FromShape, ToShape: TIntArray): TDoubleArray;
var
  Total, FI: Integer;
  Idx: TIntArray;
begin
  Total := ShapeNumel(ToShape);
  Result := nil;
  SetLength(Result, Total);
  for FI := 0 to Total - 1 do
  begin
    DecodeIndex(FI, ToShape, Idx);
    Result[FI] := Data[MapIndexTo(Idx, FromShape, ToShape)];
  end;
end;

function SumToShapeFlat(const Data: TDoubleArray;
  const FromShape, ToShape: TIntArray): TDoubleArray;
var
  Total, FI, TI, SrcDim: Integer;
  Idx: TIntArray;
  ToIdx: TIntArray;
  I: Integer;
begin
  Result := nil;
  SetLength(Result, ShapeNumel(ToShape));
  for I := 0 to High(Result) do
    Result[I] := 0;
  Total := ShapeNumel(FromShape);
  for FI := 0 to Total - 1 do
  begin
    DecodeIndex(FI, FromShape, Idx);
    ToIdx := nil;
    SetLength(ToIdx, Length(ToShape));
    for I := 0 to High(ToShape) do
    begin
      SrcDim := I - (Length(ToShape) - Length(FromShape));
      if SrcDim < 0 then
        ToIdx[I] := 0
      else if ToShape[I] = 1 then
        ToIdx[I] := 0
      else
        ToIdx[I] := Idx[SrcDim];
    end;
    TI := EncodeIndex(ToIdx, ToShape);
    Result[TI] := Result[TI] + Data[FI];
  end;
end;

function NdFromFlatShape(const Data: TDoubleArray;
  const Shape: TIntArray): TNDArray;
begin
  Result := NDArrayFromFlat(Data, NdShapeOf(Shape));
end;

function FlatOfFloat(T: TTensor): TDoubleArray;
begin
  Result := ToFloatND(T).Data;
end;

function UnbroadcastGrad(const G: TNDArray;
  const GShape, TargetShape: TIntArray): TNDArray;
var
  Reduced: TDoubleArray;
begin
  Reduced := SumToShapeFlat(G.Data, NdShapeOf(GShape),
    NdShapeOf(TargetShape));
  Result := NdFromFlatShape(Reduced, TargetShape);
end;

{ ---- elementwise binary ops ---- }

function BinaryOp(A, B: TTensor; Op: Integer): TTensor;
var
  BothFloat, IsFloatRes: Boolean;
  And_, Bnd: TNDArray;
  OutShape: TIntArray;
  Req: Boolean;
begin
  BothFloat := A.FIsFloat and B.FIsFloat;
  IsFloatRes := A.FIsFloat or B.FIsFloat or (Op = opDiv);
  OutShape := BroadcastShape(A.FShape, B.FShape);
  Req := GradOn and
    ((A.FRequiresGrad and A.FIsFloat) or
     (B.FRequiresGrad and B.FIsFloat));
  try
    if not IsFloatRes then
    begin
      case Op of
        opAdd: And_ := NDArrayAddInt(A.FData, B.FData);
        opSub: And_ := NDArraySubInt(A.FData, B.FData);
        opMul: And_ := NDArrayMulInt(A.FData, B.FData);
      else
        And_ := NDArrayAddInt(A.FData, B.FData);
      end;
      Result := MakeTensor(And_, OutShape, False, False);
      Exit;
    end;
    And_ := ToFloatND(A);
    Bnd := ToFloatND(B);
    case Op of
      opAdd: And_ := NDArrayAdd(And_, Bnd);
      opSub: And_ := NDArraySub(And_, Bnd);
      opMul: And_ := NDArrayMul(And_, Bnd);
      opDiv: And_ := NDArrayDiv(And_, Bnd);
    end;
  except
    on E: ENDArrayError do
      raise ETorchError.Create(E.Message);
  end;
  Result := MakeTensor(And_, OutShape, True, Req);
  if Req and GradOn then
    RecordNode(Op, Result, [A, B], [], 0, 0, 0, 0, []);
  BothFloat := BothFloat;
end;

function TensorAdd(A, B: TTensor): TTensor;
begin
  Result := BinaryOp(A, B, opAdd);
end;

function TensorSub(A, B: TTensor): TTensor;
begin
  Result := BinaryOp(A, B, opSub);
end;

function TensorMul(A, B: TTensor): TTensor;
begin
  Result := BinaryOp(A, B, opMul);
end;

function TensorDiv(A, B: TTensor): TTensor;
begin
  Result := BinaryOp(A, B, opDiv);
end;

function TensorNeg(A: TTensor): TTensor;
var
  Req: Boolean;
begin
  Req := GradOn and A.FRequiresGrad and A.FIsFloat;
  if A.FIsFloat then
    Result := MakeTensor(NDArrayNeg(A.FData), A.FShape, True, Req)
  else
    Result := MakeTensor(NDArrayNegInt(A.FData), A.FShape,
      False, False);
  if Req then
    RecordNode(opNeg, Result, [A], [], 0, 0, 0, 0, []);
end;

function ScalarOp(A: TTensor; Op: Integer;
  V: Double): TTensor;
var
  Req: Boolean;
  ND: TNDArray;
begin
  Req := GradOn and A.FRequiresGrad and A.FIsFloat;
  try
    if A.FIsFloat then
    begin
      case Op of
        opAddScalar: ND := NDArrayAddScalar(A.FData, V);
        opSubScalar: ND := NDArraySubScalar(A.FData, V);
        opScalarSub: ND := NDArraySubScalar(
          NDArrayNeg(A.FData), -V);
        opMulScalar: ND := NDArrayMulScalar(A.FData, V);
        opDivScalar: ND := NDArrayDivScalar(A.FData, V);
        opScalarDiv:
          ND := NDArrayDiv(NDArrayFull(
            NdShapeOf(A.FShape), V), A.FData);
      else
        ND := A.FData;
      end;
      Result := MakeTensor(ND, A.FShape, True, Req);
    end
    else
    begin
      case Op of
        opAddScalar: ND := NDArrayAddScalarInt(A.FData, Trunc(V));
        opSubScalar: ND := NDArraySubScalarInt(A.FData, Trunc(V));
        opMulScalar: ND := NDArrayMulScalarInt(A.FData, Trunc(V));
      else
        ND := NDArrayToFloat64(A.FData);
        ND := NDArrayMulScalar(ND, V);
        Result := MakeTensor(ND, A.FShape, True, False);
        Exit;
      end;
      Result := MakeTensor(ND, A.FShape, False, False);
      Exit;
    end;
  except
    on E: ENDArrayError do
      raise ETorchError.Create(E.Message);
  end;
  if Req then
    RecordNode(Op, Result, [A], [A], V, 0, 0, 0, []);
end;

function TensorAddScalar(A: TTensor; V: Double): TTensor;
begin
  Result := ScalarOp(A, opAddScalar, V);
end;

function TensorSubScalar(A: TTensor; V: Double): TTensor;
begin
  Result := ScalarOp(A, opSubScalar, V);
end;

function TensorScalarSub(V: Double; A: TTensor): TTensor;
begin
  Result := ScalarOp(A, opScalarSub, V);
end;

function TensorMulScalar(A: TTensor; V: Double): TTensor;
begin
  Result := ScalarOp(A, opMulScalar, V);
end;

function TensorDivScalar(A: TTensor; V: Double): TTensor;
begin
  Result := ScalarOp(A, opDivScalar, V);
end;

function TensorScalarDiv(V: Double; A: TTensor): TTensor;
begin
  Result := ScalarOp(A, opScalarDiv, V);
end;

function UnaryFloat(A: TTensor; Op: Integer;
  const SavedA: array of TTensor): TTensor;
var
  Req: Boolean;
  ND: TNDArray;
  I: Integer;
  V, OutV, E1, E2, E3: Double;
begin
  Req := GradOn and A.FRequiresGrad and A.FIsFloat;
  ND := ToFloatND(A);
  for I := 0 to High(ND.Data) do
  begin
    V := ND.Data[I];
    case Op of
      opExp: OutV := Exp(V);
      opLog: OutV := Ln(V);
      opSqrt: OutV := Sqrt(V);
      opTanh:
      begin
        if V >= 0 then
        begin
          E1 := Exp(-2 * V);
          OutV := (1 - E1) / (1 + E1);
        end
        else
        begin
          E2 := Exp(2 * V);
          OutV := (E2 - 1) / (E2 + 1);
        end;
      end;
      opSigmoid:
      begin
        if V >= 0 then
          OutV := 1 / (1 + Exp(-V))
        else
        begin
          E3 := Exp(V);
          OutV := E3 / (1 + E3);
        end;
      end;
      opRelu:
        if V > 0 then
          OutV := V
        else
          OutV := 0;
    else
      OutV := V;
    end;
    ND.Data[I] := OutV;
  end;
  Result := MakeTensor(ND, A.FShape, True, Req);
  if Req then
  begin
    if Length(SavedA) > 0 then
      RecordNode(Op, Result, [A], SavedA, 0, 0, 0, 0, [])
    else
      RecordNode(Op, Result, [A], [Result], 0, 0, 0, 0, []);
  end;
end;

function TensorExp(A: TTensor): TTensor;
begin
  Result := UnaryFloat(A, opExp, []);
end;

function TensorLog(A: TTensor): TTensor;
begin
  Result := UnaryFloat(A, opLog, [A]);
end;

function TensorSqrt(A: TTensor): TTensor;
begin
  Result := UnaryFloat(A, opSqrt, []);
end;

function TensorTanh(A: TTensor): TTensor;
begin
  Result := UnaryFloat(A, opTanh, []);
end;

function TensorSigmoid(A: TTensor): TTensor;
begin
  Result := UnaryFloat(A, opSigmoid, []);
end;

function TensorRelu(A: TTensor): TTensor;
begin
  Result := UnaryFloat(A, opRelu, [A]);
end;

function TensorPowScalar(A: TTensor; V: Double): TTensor;
var
  ND: TNDArray;
  I: Integer;
  Req: Boolean;
begin
  Req := GradOn and A.FRequiresGrad and A.FIsFloat;
  ND := ToFloatND(A);
  for I := 0 to High(ND.Data) do
    ND.Data[I] := Power(ND.Data[I], V);
  Result := MakeTensor(ND, A.FShape, True, Req);
  if Req then
    RecordNode(opPowScalar, Result, [A], [A], V, 0, 0, 0, []);
end;

function TensorPow(A, B: TTensor): TTensor;
var
  OutShape: TIntArray;
  AF, BF, OutF: TDoubleArray;
  I: Integer;
  Req: Boolean;
  ND: TNDArray;
begin
  OutShape := BroadcastShape(A.FShape, B.FShape);
  AF := ExpandFlat(FlatOfFloat(A), NdShapeOf(A.FShape),
    NdShapeOf(OutShape));
  BF := ExpandFlat(FlatOfFloat(B), NdShapeOf(B.FShape),
    NdShapeOf(OutShape));
  OutF := nil;
  SetLength(OutF, Length(AF));
  for I := 0 to High(AF) do
    OutF[I] := Power(AF[I], BF[I]);
  ND := NdFromFlatShape(OutF, OutShape);
  Req := GradOn and
    ((A.FRequiresGrad and A.FIsFloat) or
     (B.FRequiresGrad and B.FIsFloat));
  Result := MakeTensor(ND, OutShape, True, Req);
  if Req then
    RecordNode(opPow, Result, [A, B], [A, B, Result],
      0, 0, 0, 0, []);
end;

function TensorClamp(A: TTensor;
  MinV, MaxV: Double): TTensor;
var
  ND: TNDArray;
  I: Integer;
  Req: Boolean;
begin
  Req := GradOn and A.FRequiresGrad and A.FIsFloat;
  ND := ToFloatND(A);
  for I := 0 to High(ND.Data) do
  begin
    if ND.Data[I] < MinV then
      ND.Data[I] := MinV
    else if ND.Data[I] > MaxV then
      ND.Data[I] := MaxV;
  end;
  Result := MakeTensor(ND, A.FShape, True, Req);
  if Req then
    RecordNode(opClamp, Result, [A], [A], MinV, MaxV, 0, 0, []);
end;

function TensorMatMul(A, B: TTensor): TTensor;
var
  Req: Boolean;
  ND: TNDArray;
begin
  if (Length(A.FShape) <> 2) or (Length(B.FShape) <> 2) then
    raise ETorchError.Create(
      'mat1 and mat2 must be 2-D tensors');
  if A.FShape[1] <> B.FShape[0] then
    raise ETorchError.Create(Format(
      'mat1 and mat2 shapes cannot be multiplied (%dx%d and %dx%d)',
      [A.FShape[0], A.FShape[1], B.FShape[0], B.FShape[1]]));
  Req := GradOn and
    ((A.FRequiresGrad and A.FIsFloat) or
     (B.FRequiresGrad and B.FIsFloat));
  try
    ND := NDArrayMatMul(ToFloatND(A), ToFloatND(B));
  except
    on E: ENDArrayError do
      raise ETorchError.Create(E.Message);
  end;
  Result := MakeTensor(ND, [A.FShape[0], B.FShape[1]],
    True, Req);
  if Req then
    RecordNode(opMatMul, Result, [A, B], [A, B],
      0, 0, 0, 0, []);
end;

function TensorSumAll(A: TTensor): TTensor;
var
  Req: Boolean;
  ND: TNDArray;
  V: Double;
begin
  Req := GradOn and A.FRequiresGrad and A.FIsFloat;
  if A.FIsFloat then
    V := NDArraySumAll(A.FData)
  else
    V := Double(NDArraySumAllInt(A.FData));
  ND := NDArrayFromFlat([V], [1]);
  Result := MakeTensor(ND, [], A.FIsFloat, Req and A.FIsFloat);
  if Req then
    RecordNode(opSumAll, Result, [A], [], 0, 0, 0, 0,
      A.FShape);
end;

function NormAxis(Axis, DimCount: Integer): Integer;
begin
  Result := Axis;
  if Result < 0 then
    Result := Result + DimCount;
  if (Result < 0) or (Result >= DimCount) then
    raise ETorchError.Create(Format(
      'Dimension out of range (expected to be in range of [%d, %d], but got %d)',
      [-DimCount, DimCount - 1, Axis]));
end;

function AxisStrideOf(const Shape: TIntArray;
  Axis: Integer): Integer;
var
  I: Integer;
begin
  Result := 1;
  for I := Axis + 1 to High(Shape) do
    Result := Result * Shape[I];
end;

function TensorSumAxis(A: TTensor; Axis: Integer;
  KeepDim: Boolean = False): TTensor;
var
  Ax, I: Integer;
  ND, OutND: TNDArray;
  OutShape: TIntArray;
  Req: Boolean;
begin
  Ax := NormAxis(Axis, Length(A.FShape));
  OutShape := nil;
  for I := 0 to High(A.FShape) do
    if I <> Ax then
    begin
      SetLength(OutShape, Length(OutShape) + 1);
      OutShape[High(OutShape)] := A.FShape[I];
    end
    else if KeepDim then
    begin
      SetLength(OutShape, Length(OutShape) + 1);
      OutShape[High(OutShape)] := 1;
    end;
  Req := GradOn and A.FRequiresGrad and A.FIsFloat;
  if A.FIsFloat then
    ND := NDArraySumAxis(A.FData, Ax)
  else
    ND := NDArrayToFloat64(NDArraySumAxisInt(A.FData, Ax));
  OutND := NDArrayReshape(ND, NdShapeOf(OutShape));
  Result := MakeTensor(OutND, OutShape, A.FIsFloat, Req);
  if Req then
    RecordNode(opSumAxis, Result, [A], [], 0, 0, Ax, 0,
      A.FShape);
end;

function TensorMeanAll(A: TTensor): TTensor;
var
  Req: Boolean;
  ND: TNDArray;
  V: Double;
begin
  Req := GradOn and A.FRequiresGrad and A.FIsFloat;
  if A.FIsFloat then
    V := NDArrayMeanAll(A.FData)
  else
    V := Double(NDArraySumAllInt(A.FData)) / A.Numel;
  ND := NDArrayFromFlat([V], [1]);
  Result := MakeTensor(ND, [], True, Req);
  if Req then
    RecordNode(opMeanAll, Result, [A], [], 0, 0, 0, 0,
      A.FShape);
end;

function TensorMeanAxis(A: TTensor; Axis: Integer;
  KeepDim: Boolean = False): TTensor;
var
  Ax, I: Integer;
  ND, OutND: TNDArray;
  OutShape: TIntArray;
  Req: Boolean;
begin
  Ax := NormAxis(Axis, Length(A.FShape));
  OutShape := nil;
  for I := 0 to High(A.FShape) do
    if I <> Ax then
    begin
      SetLength(OutShape, Length(OutShape) + 1);
      OutShape[High(OutShape)] := A.FShape[I];
    end
    else if KeepDim then
    begin
      SetLength(OutShape, Length(OutShape) + 1);
      OutShape[High(OutShape)] := 1;
    end;
  Req := GradOn and A.FRequiresGrad and A.FIsFloat;
  ND := NDArrayMeanAxis(ToFloatND(A), Ax);
  OutND := NDArrayReshape(ND, NdShapeOf(OutShape));
  Result := MakeTensor(OutND, OutShape, True, Req);
  if Req then
    RecordNode(opMeanAxis, Result, [A], [], 0, 0, Ax, 0,
      A.FShape);
end;

function TensorReshape(A: TTensor;
  const NewShape: array of Integer): TTensor;
var
  Resolved: TIntArray;
  ND: TNDArray;
  Req: Boolean;
  I: Integer;
begin
  SetLength(Resolved, Length(NewShape));
  for I := 0 to High(NewShape) do
    Resolved[I] := NewShape[I];
  Resolved := ResolveShape(Resolved, A.Numel);
  Req := GradOn and A.FRequiresGrad and A.FIsFloat;
  try
    if A.FIsFloat then
      ND := NDArrayReshape(A.FData, NdShapeOf(Resolved))
    else
      ND := NDArrayReshape(A.FData, NdShapeOf(Resolved));
  except
    on E: ENDArrayError do
      raise ETorchError.Create(E.Message);
  end;
  Result := MakeTensor(ND, Resolved, A.FIsFloat, Req);
  if Req then
    RecordNode(opReshape, Result, [A], [], 0, 0, 0, 0,
      A.FShape);
end;

function PermuteFlat(const Data: TDoubleArray;
  const Shape, Perm: TIntArray): TDoubleArray;
var
  Total, FI, I: Integer;
  Idx, SrcIdx: TIntArray;
  OutShape: TIntArray;
begin
  Result := nil;
  OutShape := nil;
  SetLength(OutShape, Length(Shape));
  for I := 0 to High(Perm) do
    OutShape[I] := Shape[Perm[I]];
  SetLength(Result, ShapeNumel(Shape));
  Total := Length(Result);
  for FI := 0 to Total - 1 do
  begin
    DecodeIndex(FI, OutShape, Idx);
    SrcIdx := nil;
    SetLength(SrcIdx, Length(Shape));
    for I := 0 to High(Perm) do
      SrcIdx[Perm[I]] := Idx[I];
    Result[FI] := Data[EncodeIndex(SrcIdx, Shape)];
  end;
end;

function TensorTranspose(A: TTensor;
  D0, D1: Integer): TTensor;
var
  ND: TNDArray;
  OutShape, Perm: TIntArray;
  I, A0, A1: Integer;
begin
  A0 := NormAxis(D0, Length(A.FShape));
  A1 := NormAxis(D1, Length(A.FShape));
  OutShape := CopyShape(A.FShape);
  OutShape[A0] := A.FShape[A1];
  OutShape[A1] := A.FShape[A0];
  Perm := nil;
  SetLength(Perm, Length(A.FShape));
  for I := 0 to High(Perm) do
    Perm[I] := I;
  Perm[A0] := A1;
  Perm[A1] := A0;
  if Length(A.FShape) = 2 then
  begin
    if A.FIsFloat then
      ND := NDArrayTranspose(A.FData)
    else
      ND := NDArrayTranspose(A.FData);
  end
  else
  begin
    ND := NdFromFlatShape(
      PermuteFlat(FlatOfFloat(A), A.FShape, Perm),
      OutShape);
    if not A.FIsFloat then
    begin
      { int transpose via float roundtrip is exact for our
        small-integer tests; keep dtype by converting back }
      ND := NDArrayToInt64(ND);
    end;
  end;
  Result := MakeTensor(ND, OutShape, A.FIsFloat,
    GradOn and A.FRequiresGrad and A.FIsFloat);
  if GradOn and A.FRequiresGrad and A.FIsFloat then
    RecordNode(opTranspose, Result, [A], [], 0, 0, A0, A1, []);
end;

{ ---- abs / softmax / log-softmax / losses ---- }

procedure TensorSetFlat(T: TTensor; Index: Integer;
  V: Double);
begin
  if T.FIsFloat then
    T.FData.Data[Index] := V
  else
    T.FData.IntData[Index] := Trunc(V);
end;

function TensorAbs(A: TTensor): TTensor;
var
  Req: Boolean;
  ND: TNDArray;
  I: Integer;
  IntArr: array of Int64;
begin
  Req := GradOn and A.FRequiresGrad and A.FIsFloat;
  if A.FIsFloat then
  begin
    ND := NDArrayCopy(A.FData);
    for I := 0 to High(ND.Data) do
      ND.Data[I] := Abs(ND.Data[I]);
    Result := MakeTensor(ND, A.FShape, True, Req);
  end
  else
  begin
    IntArr := Copy(A.FData.IntData);
    for I := 0 to High(IntArr) do
      if IntArr[I] < 0 then
        IntArr[I] := -IntArr[I];
    ND := NDArrayFromFlatInt(IntArr, NdShapeOf(A.FShape));
    Result := MakeTensor(ND, A.FShape, False, False);
    Exit;
  end;
  if Req then
    RecordNode(opAbs, Result, [A], [A], 0, 0, 0, 0, []);
end;

function SoftmaxKernel(A: TTensor; Axis: Integer;
  LogMode: Boolean): TTensor;
var
  Ax, DimK, Stride, OuterCount, O, K, Inner, Base: Integer;
  InF, OutF: TDoubleArray;
  MaxV, SumV, EV: Double;
  Req: Boolean;
  Op: Integer;
begin
  if Length(A.FShape) = 0 then
    raise ETorchError.Create(
      'softmax(): input must be at least 1-D');
  Ax := NormAxis(Axis, Length(A.FShape));
  DimK := A.FShape[Ax];
  Stride := AxisStrideOf(A.FShape, Ax);
  OuterCount := A.Numel div (DimK * Stride);
  InF := FlatOfFloat(A);
  OutF := nil;
  SetLength(OutF, A.Numel);
  for O := 0 to OuterCount - 1 do
    for Inner := 0 to Stride - 1 do
    begin
      Base := O * DimK * Stride + Inner;
      MaxV := InF[Base];
      for K := 1 to DimK - 1 do
        if InF[Base + K * Stride] > MaxV then
          MaxV := InF[Base + K * Stride];
      SumV := 0;
      for K := 0 to DimK - 1 do
      begin
        EV := Exp(InF[Base + K * Stride] - MaxV);
        OutF[Base + K * Stride] := EV;
        SumV := SumV + EV;
      end;
      for K := 0 to DimK - 1 do
        if LogMode then
          OutF[Base + K * Stride] :=
            (InF[Base + K * Stride] - MaxV) - Ln(SumV)
        else
          OutF[Base + K * Stride] :=
            OutF[Base + K * Stride] / SumV;
    end;
  Req := GradOn and A.FRequiresGrad and A.FIsFloat;
  Result := MakeTensor(NdFromFlatShape(OutF, A.FShape),
    A.FShape, True, Req);
  if Req then
  begin
    if LogMode then
      Op := opLogSoftmax
    else
      Op := opSoftmax;
    RecordNode(Op, Result, [A], [], 0, 0, Ax, 0, []);
  end;
end;

function TensorSoftmax(A: TTensor; Axis: Integer): TTensor;
begin
  Result := SoftmaxKernel(A, Axis, False);
end;

function TensorLogSoftmax(A: TTensor;
  Axis: Integer): TTensor;
begin
  Result := SoftmaxKernel(A, Axis, True);
end;

function LossMSE(Pred, Target: TTensor): TTensor;
begin
  Result := TensorMeanAll(
    TensorPowScalar(TensorSub(Pred, Target), 2));
end;

function LossL1(Pred, Target: TTensor): TTensor;
begin
  Result := TensorMeanAll(
    TensorAbs(TensorSub(Pred, Target)));
end;

function LossCrossEntropy(Logits: TTensor;
  const Labels: array of Integer): TTensor;
var
  N, C, R, K, Lab: Integer;
  LF: TDoubleArray;
  MaxV, SumV, Total, EV: Double;
  Req: Boolean;
  LabShape: TIntArray;
begin
  if Length(Logits.FShape) <> 2 then
    raise ETorchError.Create(
      'cross_entropy expects a 2-D logits tensor');
  N := Logits.FShape[0];
  C := Logits.FShape[1];
  if Length(Labels) <> N then
    raise ETorchError.Create(Format(
      'Expected input batch_size (%d) to match target batch_size (%d)',
      [N, Length(Labels)]));
  for R := 0 to N - 1 do
  begin
    Lab := Labels[R];
    if (Lab < 0) or (Lab >= C) then
      raise ETorchError.Create(Format(
        'Target %d is out of bounds.', [Lab]));
  end;
  LF := FlatOfFloat(Logits);
  Total := 0;
  for R := 0 to N - 1 do
  begin
    MaxV := LF[R * C];
    for K := 1 to C - 1 do
      if LF[R * C + K] > MaxV then
        MaxV := LF[R * C + K];
    SumV := 0;
    for K := 0 to C - 1 do
    begin
      EV := Exp(LF[R * C + K] - MaxV);
      SumV := SumV + EV;
    end;
    Total := Total + (MaxV + Ln(SumV) - LF[R * C + Labels[R]]);
  end;
  Req := GradOn and Logits.FRequiresGrad and Logits.FIsFloat;
  Result := MakeTensor(
    NDArrayFromFlat([Total / N], [1]), [], True, Req);
  if Req then
  begin
    LabShape := nil;
    SetLength(LabShape, Length(Labels));
    for R := 0 to High(Labels) do
      LabShape[R] := Labels[R];
    RecordNode(opCrossEntropy, Result, [Logits], [Logits],
      0, 0, 0, 0, LabShape);
  end;
end;

{ ---- factories ---- }

function TensorFloat(const Data: array of Double;
  const Shape: array of Integer): TTensor;
var
  ND: TNDArray;
  Sh: TIntArray;
  I: Integer;
begin
  SetLength(Sh, Length(Shape));
  for I := 0 to High(Shape) do
    Sh[I] := Shape[I];
  if Length(Sh) = 0 then
    ND := NDArrayFromFlat(Data, [1])
  else
    ND := NDArrayFromFlat(Data, Sh);
  Result := MakeTensor(ND, Sh, True, False);
  Result.FIsLeaf := True;
end;

function TensorInt(const Data: array of Int64;
  const Shape: array of Integer): TTensor;
var
  ND: TNDArray;
  Sh: TIntArray;
  I: Integer;
begin
  SetLength(Sh, Length(Shape));
  for I := 0 to High(Shape) do
    Sh[I] := Shape[I];
  if Length(Sh) = 0 then
    ND := NDArrayFromFlatInt(Data, [1])
  else
    ND := NDArrayFromFlatInt(Data, Sh);
  Result := MakeTensor(ND, Sh, False, False);
  Result.FIsLeaf := True;
end;

function TensorScalar(V: Double): TTensor;
var
  ND: TNDArray;
begin
  ND := NDArrayFromFlat([V], [1]);
  Result := MakeTensor(ND, [], True, False);
  Result.FIsLeaf := True;
end;

function TensorParam(const Data: array of Double;
  const Shape: array of Integer): TTensor;
begin
  Result := TensorFloat(Data, Shape);
  Result.FRequiresGrad := True;
end;

function TensorZeros(const Shape: array of Integer): TTensor;
var
  Sh: TIntArray;
  I: Integer;
begin
  SetLength(Sh, Length(Shape));
  for I := 0 to High(Shape) do
    Sh[I] := Shape[I];
  Result := MakeTensor(
    NDArrayZeros(NdShapeOf(Sh)), Sh, True, False);
  Result.FIsLeaf := True;
end;

function TensorOnes(const Shape: array of Integer): TTensor;
var
  Sh: TIntArray;
  I: Integer;
begin
  SetLength(Sh, Length(Shape));
  for I := 0 to High(Shape) do
    Sh[I] := Shape[I];
  Result := MakeTensor(
    NDArrayOnes(NdShapeOf(Sh)), Sh, True, False);
  Result.FIsLeaf := True;
end;

function TensorFull(const Shape: array of Integer;
  V: Double): TTensor;
var
  Sh: TIntArray;
  I: Integer;
begin
  SetLength(Sh, Length(Shape));
  for I := 0 to High(Shape) do
    Sh[I] := Shape[I];
  Result := MakeTensor(
    NDArrayFull(NdShapeOf(Sh), V), Sh, True, False);
  Result.FIsLeaf := True;
end;

function TensorEye(N: Integer): TTensor;
var
  ND: TNDArray;
begin
  ND := NDArrayEye(N);
  Result := MakeTensor(ND, [N, N], True, False);
  Result.FIsLeaf := True;
end;

function TensorArange(Start, Stop, Step: Double): TTensor;
var
  ND: TNDArray;
begin
  ND := NDArrayArange(Start, Stop, Step);
  Result := MakeTensor(ND, ND.Shape, True, False);
  Result.FIsLeaf := True;
end;

function TensorLinspace(Start, Stop: Double;
  N: Integer): TTensor;
var
  ND: TNDArray;
begin
  ND := NDArrayLinspace(Start, Stop, N);
  Result := MakeTensor(ND, ND.Shape, True, False);
  Result.FIsLeaf := True;
end;

function SplitMixNext(var State: UInt64): UInt64;
{$OVERFLOWCHECKS OFF}
begin
  { SplitMix64 relies on defined UInt64 wraparound }
  State := State + UInt64($9E3779B97F4A7C15);
  Result := State;
  Result := (Result xor (Result shr 30)) * UInt64($BF58476D1CE4E5B9);
  Result := (Result xor (Result shr 27)) * UInt64($94D049BB133111EB);
  Result := Result xor (Result shr 31);
end;
{$OVERFLOWCHECKS ON}

function Uniform01(var State: UInt64): Double;
begin
  Result := Double(SplitMixNext(State) shr 11) *
    (1.0 / 9007199254740992.0);
end;

function TensorRandnU(const Shape: array of Integer;
  Seed: Int64): TTensor;
var
  Sh: TIntArray;
  I, Total: Integer;
  State: UInt64;
  Data: TDoubleArray;
begin
  SetLength(Sh, Length(Shape));
  for I := 0 to High(Shape) do
    Sh[I] := Shape[I];
  Total := ShapeNumel(Sh);
  SetLength(Data, Total);
  State := UInt64(Seed) xor UInt64($A0761D6478BD642F);
  for I := 0 to Total - 1 do
    Data[I] := Uniform01(State);
  Result := MakeTensor(
    NDArrayFromFlat(Data, NdShapeOf(Sh)), Sh, True, False);
  Result.FIsLeaf := True;
end;

function TensorRandn(const Shape: array of Integer;
  Seed: Int64): TTensor;
var
  Sh: TIntArray;
  I, Total: Integer;
  State: UInt64;
  Data: TDoubleArray;
  U1, U2, R, Theta, Z0, Z1: Double;
begin
  SetLength(Sh, Length(Shape));
  for I := 0 to High(Shape) do
    Sh[I] := Shape[I];
  Total := ShapeNumel(Sh);
  SetLength(Data, Total);
  State := UInt64(Seed) xor UInt64($E7037ED1A0B428DB);
  I := 0;
  while I < Total do
  begin
    U1 := Uniform01(State);
    if U1 < 1e-300 then
      U1 := 1e-300;
    U2 := Uniform01(State);
    R := Sqrt(-2 * Ln(U1));
    Theta := 2 * 3.141592653589793 * U2;
    Z0 := R * Cos(Theta);
    Z1 := R * Sin(Theta);
    Data[I] := Z0;
    if I + 1 < Total then
      Data[I + 1] := Z1;
    Inc(I, 2);
  end;
  Result := MakeTensor(
    NDArrayFromFlat(Data, NdShapeOf(Sh)), Sh, True, False);
  Result.FIsLeaf := True;
end;

function PermForSwap(N, D0, D1: Integer): TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, N);
  for I := 0 to N - 1 do
    Result[I] := I;
  Result[D0] := D1;
  Result[D1] := D0;
end;

{ ---- backward ---- }

type
  TGradEntry = record
    T: TTensor;
    G: TNDArray;
  end;

  TGradEntryArray = array of TGradEntry;

procedure AccumulateGrad(var Map: TGradEntryArray;
  T: TTensor; const Contrib: TNDArray);
var
  I: Integer;
begin
  for I := 0 to High(Map) do
    if Map[I].T = T then
    begin
      Map[I].G := NDArrayAdd(Map[I].G, Contrib);
      Exit;
    end;
  SetLength(Map, Length(Map) + 1);
  Map[High(Map)].T := T;
  Map[High(Map)].G := Contrib;
end;

function LookupGrad(const Map: TGradEntryArray;
  T: TTensor; out G: TNDArray): Boolean;
var
  I: Integer;
begin
  Result := False;
  G := NDArrayZeros([1]);
  for I := 0 to High(Map) do
    if Map[I].T = T then
    begin
      G := Map[I].G;
      Exit(True);
    end;
end;

function FlatToND(const Data: TDoubleArray;
  const TorchShape: TIntArray): TNDArray;
begin
  Result := NdFromFlatShape(Data, TorchShape);
end;

function ExpandGradTo(const G: TNDArray;
  const GShape, TargetShape: TIntArray): TNDArray;
begin
  Result := NdFromFlatShape(
    ExpandFlat(G.Data, NdShapeOf(GShape),
      NdShapeOf(TargetShape)), TargetShape);
end;

function TensorBackward(Loss: TTensor;
  RetainGraph: Boolean = False): Boolean;
var
  GradMap: TGradEntryArray;
  Seed: TNDArray;
  NI, I, J: Integer;
  Node: TTapeNode;
  G: TNDArray;
  A, B: TTensor;
  Contrib: TNDArray;
  GA, GB: TNDArray;
  AF, BF, GF, OutF: TDoubleArray;
  K: Integer;
  Tmp: TNDArray;
  KS: TIntArray;
  SStride, SDim, SOuter, SO, SK, SI, SBase, SRow: Integer;
  SDot, SMax, SSum: Double;
begin
  Result := False;
  GradMap := nil;
  if not Loss.FRequiresGrad then
    raise ETorchError.Create(
      'element 0 of tensors does not require grad and does not have a grad_fn');
  if Loss.Numel <> 1 then
    raise ETorchError.Create(
      'grad can be implicitly created only for scalar outputs');
  Seed := NDArrayOnes(NdShapeOf(Loss.FShape));
  AccumulateGrad(GradMap, Loss, Seed);
  NI := High(Tape);
  for K := NI downto 0 do
  begin
    Node := Tape[K];
    if not LookupGrad(GradMap, Node.OutT, G) then
      Continue;
    case Node.Op of
      opAdd:
      begin
        A := Node.Inputs[0];
        B := Node.Inputs[1];
        if Node.InputReq[0] then
          AccumulateGrad(GradMap, A,
            UnbroadcastGrad(G, Node.OutT.FShape, A.FShape));
        if Node.InputReq[1] then
          AccumulateGrad(GradMap, B,
            UnbroadcastGrad(G, Node.OutT.FShape, B.FShape));
      end;
      opSub:
      begin
        A := Node.Inputs[0];
        B := Node.Inputs[1];
        if Node.InputReq[0] then
          AccumulateGrad(GradMap, A,
            UnbroadcastGrad(G, Node.OutT.FShape, A.FShape));
        if Node.InputReq[1] then
          AccumulateGrad(GradMap, B,
            UnbroadcastGrad(NDArrayNeg(G),
              Node.OutT.FShape, B.FShape));
      end;
      opMul:
      begin
        A := Node.Inputs[0];
        B := Node.Inputs[1];
        if Node.InputReq[0] then
          AccumulateGrad(GradMap, A,
            UnbroadcastGrad(
              NDArrayMul(G, ToFloatND(B)),
              Node.OutT.FShape, A.FShape));
        if Node.InputReq[1] then
          AccumulateGrad(GradMap, B,
            UnbroadcastGrad(
              NDArrayMul(G, ToFloatND(A)),
              Node.OutT.FShape, B.FShape));
      end;
      opDiv:
      begin
        A := Node.Inputs[0];
        B := Node.Inputs[1];
        if Node.InputReq[0] then
          AccumulateGrad(GradMap, A,
            UnbroadcastGrad(NDArrayDiv(G, ToFloatND(B)),
              Node.OutT.FShape, A.FShape));
        if Node.InputReq[1] then
        begin
          GA := NDArrayDiv(G, NDArrayMul(ToFloatND(B),
            ToFloatND(B)));
          GA := NDArrayNeg(GA);
          GA := NDArrayMul(GA, ToFloatND(A));
          AccumulateGrad(GradMap, B,
            UnbroadcastGrad(GA, Node.OutT.FShape, B.FShape));
        end;
      end;
      opNeg:
        if Node.InputReq[0] then
          AccumulateGrad(GradMap, Node.Inputs[0],
            NDArrayNeg(G));
      opAddScalar, opSubScalar:
        if Node.InputReq[0] then
          AccumulateGrad(GradMap, Node.Inputs[0], G);
      opScalarSub:
        if Node.InputReq[0] then
          AccumulateGrad(GradMap, Node.Inputs[0],
            NDArrayNeg(G));
      opMulScalar:
        if Node.InputReq[0] then
          AccumulateGrad(GradMap, Node.Inputs[0],
            NDArrayMulScalar(G, Node.AuxD));
      opDivScalar:
        if Node.InputReq[0] then
          AccumulateGrad(GradMap, Node.Inputs[0],
            NDArrayDivScalar(G, Node.AuxD));
      opScalarDiv:
        if Node.InputReq[0] then
        begin
          A := Node.Saved[0];
          AF := FlatOfFloat(A);
          GF := G.Data;
          OutF := nil;
          SetLength(OutF, Length(GF));
          for I := 0 to High(GF) do
            OutF[I] := GF[I] * (-Node.AuxD) /
              (AF[I] * AF[I]);
          AccumulateGrad(GradMap, Node.Inputs[0],
            FlatToND(OutF, Node.Inputs[0].FShape));
        end;
      opPowScalar:
        if Node.InputReq[0] then
        begin
          A := Node.Saved[0];
          AF := FlatOfFloat(A);
          GF := G.Data;
          OutF := nil;
          SetLength(OutF, Length(GF));
          for I := 0 to High(GF) do
            OutF[I] := GF[I] * Node.AuxD *
              Power(AF[I], Node.AuxD - 1);
          AccumulateGrad(GradMap, Node.Inputs[0],
            FlatToND(OutF, Node.Inputs[0].FShape));
        end;
      opPow:
      begin
        A := Node.Saved[0];
        B := Node.Saved[1];
        AF := ExpandFlat(FlatOfFloat(A),
          NdShapeOf(A.FShape), NdShapeOf(Node.OutT.FShape));
        BF := ExpandFlat(FlatOfFloat(B),
          NdShapeOf(B.FShape), NdShapeOf(Node.OutT.FShape));
        GF := G.Data;
        OutF := nil;
        SetLength(OutF, Length(GF));
        for I := 0 to High(GF) do
          OutF[I] := GF[I] * BF[I] * Power(AF[I], BF[I] - 1);
        if Node.InputReq[0] then
          AccumulateGrad(GradMap, Node.Inputs[0],
            UnbroadcastGrad(
              NdFromFlatShape(OutF, Node.OutT.FShape),
              Node.OutT.FShape, Node.Inputs[0].FShape));
        for I := 0 to High(GF) do
          OutF[I] := GF[I] * Power(AF[I], BF[I]) * Ln(AF[I]);
        if Node.InputReq[1] then
          AccumulateGrad(GradMap, Node.Inputs[1],
            UnbroadcastGrad(
              NdFromFlatShape(OutF, Node.OutT.FShape),
              Node.OutT.FShape, Node.Inputs[1].FShape));
      end;
      opExp:
        if Node.InputReq[0] then
          AccumulateGrad(GradMap, Node.Inputs[0],
            NDArrayMul(G, Node.OutT.FData));
      opLog:
        if Node.InputReq[0] then
          AccumulateGrad(GradMap, Node.Inputs[0],
            NDArrayDiv(G, Node.Saved[0].FData));
      opSqrt:
        if Node.InputReq[0] then
        begin
          AF := FlatOfFloat(Node.OutT);
          GF := G.Data;
          OutF := nil;
          SetLength(OutF, Length(GF));
          for I := 0 to High(GF) do
            OutF[I] := GF[I] / (2 * AF[I]);
          AccumulateGrad(GradMap, Node.Inputs[0],
            FlatToND(OutF, Node.Inputs[0].FShape));
        end;
      opTanh:
        if Node.InputReq[0] then
        begin
          AF := FlatOfFloat(Node.OutT);
          GF := G.Data;
          OutF := nil;
          SetLength(OutF, Length(GF));
          for I := 0 to High(GF) do
            OutF[I] := GF[I] * (1 - AF[I] * AF[I]);
          AccumulateGrad(GradMap, Node.Inputs[0],
            FlatToND(OutF, Node.Inputs[0].FShape));
        end;
      opSigmoid:
        if Node.InputReq[0] then
        begin
          AF := FlatOfFloat(Node.OutT);
          GF := G.Data;
          OutF := nil;
          SetLength(OutF, Length(GF));
          for I := 0 to High(GF) do
            OutF[I] := GF[I] * AF[I] * (1 - AF[I]);
          AccumulateGrad(GradMap, Node.Inputs[0],
            FlatToND(OutF, Node.Inputs[0].FShape));
        end;
      opRelu:
        if Node.InputReq[0] then
        begin
          AF := FlatOfFloat(Node.Saved[0]);
          GF := G.Data;
          OutF := nil;
          SetLength(OutF, Length(GF));
          for I := 0 to High(GF) do
            if AF[I] > 0 then
              OutF[I] := GF[I]
            else
              OutF[I] := 0;
          AccumulateGrad(GradMap, Node.Inputs[0],
            FlatToND(OutF, Node.Inputs[0].FShape));
        end;
      opClamp:
        if Node.InputReq[0] then
        begin
          AF := FlatOfFloat(Node.Saved[0]);
          GF := G.Data;
          OutF := nil;
          SetLength(OutF, Length(GF));
          for I := 0 to High(GF) do
            if (AF[I] >= Node.AuxD) and
              (AF[I] <= Node.AuxD2) then
              OutF[I] := GF[I]
            else
              OutF[I] := 0;
          AccumulateGrad(GradMap, Node.Inputs[0],
            FlatToND(OutF, Node.Inputs[0].FShape));
        end;
      opMatMul:
      begin
        A := Node.Inputs[0];
        B := Node.Inputs[1];
        if Node.InputReq[0] then
        begin
          Tmp := NDArrayTranspose(ToFloatND(B));
          AccumulateGrad(GradMap, A,
            NDArrayMatMul(G, Tmp));
        end;
        if Node.InputReq[1] then
        begin
          Tmp := NDArrayTranspose(ToFloatND(A));
          AccumulateGrad(GradMap, B,
            NDArrayMatMul(Tmp, G));
        end;
      end;
      opSumAll, opMeanAll:
      begin
        A := Node.Inputs[0];
        AF := nil;
        SetLength(AF, A.Numel);
        for I := 0 to High(AF) do
          AF[I] := G.Data[0];
        if Node.Op = opMeanAll then
          for I := 0 to High(AF) do
            AF[I] := AF[I] / A.Numel;
        AccumulateGrad(GradMap, A,
          FlatToND(AF, A.FShape));
      end;
      opSumAxis, opMeanAxis:
      begin
        A := Node.Inputs[0];
        { reshape G to keepdim shape, expand, optionally scale }
        KS := CopyShape(A.FShape);
        KS[Node.AuxI] := 1;
        GA := NDArrayReshape(G, NdShapeOf(KS));
        Contrib := ExpandGradTo(GA, KS, A.FShape);
        if Node.Op = opMeanAxis then
          Contrib := NDArrayDivScalar(Contrib,
            A.FShape[Node.AuxI]);
        AccumulateGrad(GradMap, A, Contrib);
      end;
      opReshape:
        if Node.InputReq[0] then
          AccumulateGrad(GradMap, Node.Inputs[0],
            NDArrayReshape(G,
              NdShapeOf(Node.Inputs[0].FShape)));
      opTranspose:
        if Node.InputReq[0] then
        begin
          A := Node.Inputs[0];
          Contrib := NdFromFlatShape(
            PermuteFlat(G.Data, Node.OutT.FShape,
              PermForSwap(Length(A.FShape), Node.AuxI,
                Node.AuxJ)),
            A.FShape);
          AccumulateGrad(GradMap, A, Contrib);
        end;
      opAbs:
        if Node.InputReq[0] then
        begin
          AF := FlatOfFloat(Node.Saved[0]);
          GF := G.Data;
          OutF := nil;
          SetLength(OutF, Length(GF));
          for I := 0 to High(GF) do
            if AF[I] > 0 then
              OutF[I] := GF[I]
            else if AF[I] < 0 then
              OutF[I] := -GF[I]
            else
              OutF[I] := 0;
          AccumulateGrad(GradMap, Node.Inputs[0],
            FlatToND(OutF, Node.Inputs[0].FShape));
        end;
      opSoftmax, opLogSoftmax:
        if Node.InputReq[0] then
        begin
          A := Node.Inputs[0];
          SDim := A.FShape[Node.AuxI];
          SStride := AxisStrideOf(A.FShape, Node.AuxI);
          SOuter := A.Numel div (SDim * SStride);
          AF := FlatOfFloat(Node.OutT);
          GF := G.Data;
          OutF := nil;
          SetLength(OutF, Length(GF));
          for SO := 0 to SOuter - 1 do
            for SI := 0 to SStride - 1 do
            begin
              SBase := SO * SDim * SStride + SI;
              SDot := 0;
              for SK := 0 to SDim - 1 do
                if Node.Op = opSoftmax then
                  SDot := SDot + GF[SBase + SK * SStride] *
                    AF[SBase + SK * SStride]
                else
                  SDot := SDot + GF[SBase + SK * SStride];
              for SK := 0 to SDim - 1 do
                if Node.Op = opSoftmax then
                  OutF[SBase + SK * SStride] :=
                    AF[SBase + SK * SStride] *
                    (GF[SBase + SK * SStride] - SDot)
                else
                  OutF[SBase + SK * SStride] :=
                    GF[SBase + SK * SStride] -
                    Exp(AF[SBase + SK * SStride]) * SDot;
            end;
          AccumulateGrad(GradMap, A,
            FlatToND(OutF, A.FShape));
        end;
      opCrossEntropy:
        if Node.InputReq[0] then
        begin
          A := Node.Saved[0];
          SDim := A.FShape[1];
          SOuter := A.FShape[0];
          AF := FlatOfFloat(A);
          GF := G.Data;
          OutF := nil;
          SetLength(OutF, Length(AF));
          for I := 0 to High(OutF) do
            OutF[I] := 0;
          for SRow := 0 to SOuter - 1 do
          begin
            SMax := AF[SRow * SDim];
            for SK := 1 to SDim - 1 do
              if AF[SRow * SDim + SK] > SMax then
                SMax := AF[SRow * SDim + SK];
            SSum := 0;
            for SK := 0 to SDim - 1 do
              SSum := SSum + Exp(AF[SRow * SDim + SK] - SMax);
            for SK := 0 to SDim - 1 do
            begin
              SDot := Exp(AF[SRow * SDim + SK] - SMax) / SSum;
              if SK = Node.AuxShape[SRow] then
                SDot := SDot - 1;
              OutF[SRow * SDim + SK] :=
                SDot * GF[0] / SOuter;
            end;
          end;
          AccumulateGrad(GradMap, Node.Inputs[0],
            FlatToND(OutF, A.FShape));
        end;
    end;
  end;
  { assign accumulated grads }
  for I := 0 to High(GradMap) do
  begin
    if GradMap[I].T.FHasGrad then
      GradMap[I].T.FGrad := NDArrayAdd(
        GradMap[I].T.FGrad, GradMap[I].G)
    else
    begin
      GradMap[I].T.FGrad := GradMap[I].G;
      GradMap[I].T.FHasGrad := True;
    end;
  end;
  if not RetainGraph then
    Tape := nil;
  Result := True;
end;

{ ---- nn modules ---- }

constructor TModule.Create;
begin
  inherited Create;
  FTraining := True;
end;

destructor TModule.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FModules) do
    FModules[I].Free;
  inherited Destroy;
end;

procedure TModule.AddParam(P: TTensor);
begin
  SetLength(FParams, Length(FParams) + 1);
  FParams[High(FParams)] := P;
end;

procedure TModule.AddModule(M: TModule);
begin
  SetLength(FModules, Length(FModules) + 1);
  FModules[High(FModules)] := M;
  M.SetTraining(FTraining);
end;

function TModule.ParamCount: Integer;
begin
  Result := Length(FParams);
end;

function TModule.ParamAt(Index: Integer): TTensor;
begin
  Result := FParams[Index];
end;

function TModule.ModuleCount: Integer;
begin
  Result := Length(FModules);
end;

function TModule.ModuleAt(Index: Integer): TModule;
begin
  Result := FModules[Index];
end;

function TModule.ParametersList: TTensorArray;
var
  I: Integer;
  Sub: TTensorArray;
begin
  Result := nil;
  for I := 0 to High(FParams) do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := FParams[I];
  end;
  for I := 0 to High(FModules) do
  begin
    Sub := FModules[I].ParametersList;
    if Length(Sub) > 0 then
    begin
      SetLength(Result, Length(Result) + Length(Sub));
      Move(Sub[0], Result[Length(Result) - Length(Sub)],
        Length(Sub) * SizeOf(TTensor));
    end;
  end;
end;

procedure TModule.ZeroGrad;
var
  I: Integer;
begin
  for I := 0 to High(FParams) do
    FParams[I].ZeroGrad;
  for I := 0 to High(FModules) do
    FModules[I].ZeroGrad;
end;

procedure TModule.SetTraining(V: Boolean);
var
  I: Integer;
begin
  FTraining := V;
  for I := 0 to High(FModules) do
    FModules[I].SetTraining(V);
end;

function TModule.IsTraining: Boolean;
begin
  Result := FTraining;
end;

constructor TLinear.Create(InFeatures,
  OutFeatures: Integer; Seed: Int64);
var
  R0: TTensor;
  I: Integer;
  Scale: Double;
begin
  inherited Create;
  FInF := InFeatures;
  FOutF := OutFeatures;
  FHasBias := True;
  R0 := TensorRandn([OutFeatures, InFeatures], Seed);
  FWeight := R0.Clone;
  R0.Free;
  FWeight.FRequiresGrad := True;
  Scale := Sqrt(1.0 / InFeatures);
  for I := 0 to High(FWeight.FData.Data) do
    FWeight.FData.Data[I] :=
      FWeight.FData.Data[I] * Scale;
  FBias := TensorZeros([OutFeatures]);
  FBias.FRequiresGrad := True;
  AddParam(FWeight);
  AddParam(FBias);
end;

constructor TLinear.CreateWith(W, B: TTensor);
begin
  inherited Create;
  if Length(W.FShape) <> 2 then
    raise ETorchError.Create(
      'Linear weight must be a 2-D tensor');
  FOutF := W.FShape[0];
  FInF := W.FShape[1];
  FWeight := W;
  FBias := B;
  FHasBias := B <> nil;
  if FHasBias and ((Length(B.FShape) <> 1) or
    (B.FShape[0] <> FOutF)) then
    raise ETorchError.Create(
      'Linear bias must have shape [out_features]');
  AddParam(FWeight);
  if FHasBias then
    AddParam(FBias);
end;

function TLinear.WeightTensor: TTensor;
begin
  Result := FWeight;
end;

function TLinear.BiasTensor: TTensor;
begin
  Result := FBias;
end;

function TLinear.HasBias: Boolean;
begin
  Result := FHasBias;
end;

function TLinear.InFeatures: Integer;
begin
  Result := FInF;
end;

function TLinear.OutFeatures: Integer;
begin
  Result := FOutF;
end;

function TLinear.Forward(X: TTensor): TTensor;
var
  Wt: TTensor;
begin
  if Length(X.FShape) <> 2 then
    raise ETorchError.Create(
      'Linear expects a 2-D input tensor');
  Wt := TensorTranspose(FWeight, 0, 1);
  Result := TensorMatMul(X, Wt);
  { Wt stays alive: the tape references it as the transpose output }
  if FHasBias then
    Result := TensorAdd(Result, FBias);
end;

function TReluModule.Forward(X: TTensor): TTensor;
begin
  Result := TensorRelu(X);
end;

function TSigmoidModule.Forward(X: TTensor): TTensor;
begin
  Result := TensorSigmoid(X);
end;

function TTanhModule.Forward(X: TTensor): TTensor;
begin
  Result := TensorTanh(X);
end;

constructor TFlattenModule.Create(StartDim: Integer);
begin
  inherited Create;
  FStartDim := StartDim;
end;

function TFlattenModule.StartDimValue: Integer;
begin
  Result := FStartDim;
end;

function TFlattenModule.Forward(X: TTensor): TTensor;
var
  Ax, I, Prod: Integer;
  NewShape: TIntArray;
begin
  Ax := NormAxis(FStartDim, Length(X.FShape));
  NewShape := nil;
  for I := 0 to Ax - 1 do
  begin
    SetLength(NewShape, Length(NewShape) + 1);
    NewShape[High(NewShape)] := X.FShape[I];
  end;
  Prod := 1;
  for I := Ax to High(X.FShape) do
    Prod := Prod * X.FShape[I];
  SetLength(NewShape, Length(NewShape) + 1);
  NewShape[High(NewShape)] := Prod;
  Result := TensorReshape(X, NewShape);
end;

function TSequential.Forward(X: TTensor): TTensor;
var
  I: Integer;
  Cur: TTensor;
begin
  Cur := X;
  for I := 0 to High(FModules) do
    Cur := FModules[I].Forward(Cur);
  Result := Cur;
end;

{ ---- optimizers ---- }

constructor TOptimizer.Create(
  const Params: array of TTensor);
var
  I: Integer;
begin
  inherited Create;
  FParams := nil;
  SetLength(FParams, Length(Params));
  for I := 0 to High(Params) do
    FParams[I] := Params[I];
  for I := 0 to High(FParams) do
    if not FParams[I].FIsFloat then
      raise ETorchError.Create(
        'optimizer parameters must be floating point tensors');
end;

function TOptimizer.ParamCount: Integer;
begin
  Result := Length(FParams);
end;

function TOptimizer.ParamAt(Index: Integer): TTensor;
begin
  Result := FParams[Index];
end;

procedure TOptimizer.ZeroGrad;
var
  I: Integer;
begin
  for I := 0 to High(FParams) do
    FParams[I].ZeroGrad;
end;

constructor TSGD.Create(const Params: array of TTensor;
  LR: Double; Momentum: Double; WeightDecay: Double);
begin
  inherited Create(Params);
  FLR := LR;
  FMomentum := Momentum;
  FWeightDecay := WeightDecay;
  FStateInit := False;
end;

procedure TSGD.Step;
var
  P, J: Integer;
  G: Double;
  PT: TTensor;
begin
  if not FStateInit then
  begin
    FVel := nil;
    SetLength(FVel, Length(FParams));
    for P := 0 to High(FParams) do
      SetLength(FVel[P], FParams[P].Numel);
    FStateInit := True;
  end;
  for P := 0 to High(FParams) do
  begin
    PT := FParams[P];
    if not PT.FHasGrad then
      Continue;
    for J := 0 to PT.Numel - 1 do
    begin
      G := PT.FGrad.Data[J] +
        FWeightDecay * PT.FData.Data[J];
      if FMomentum <> 0 then
        FVel[P][J] := FMomentum * FVel[P][J] + G
      else
        FVel[P][J] := G;
      PT.FData.Data[J] :=
        PT.FData.Data[J] - FLR * FVel[P][J];
    end;
  end;
end;

constructor TAdam.Create(const Params: array of TTensor;
  LR: Double; Beta1: Double; Beta2: Double;
  Eps: Double; WeightDecay: Double);
begin
  inherited Create(Params);
  FLR := LR;
  FBeta1 := Beta1;
  FBeta2 := Beta2;
  FEps := Eps;
  FWeightDecay := WeightDecay;
  FStateInit := False;
  FStepCount := 0;
end;

procedure TAdam.Step;
var
  P, J: Integer;
  G, M25, V25, MHat, VHat, BC1, BC2: Double;
  PT: TTensor;
begin
  if not FStateInit then
  begin
    FM1 := nil;
    FM2 := nil;
    SetLength(FM1, Length(FParams));
    SetLength(FM2, Length(FParams));
    for P := 0 to High(FParams) do
    begin
      SetLength(FM1[P], FParams[P].Numel);
      SetLength(FM2[P], FParams[P].Numel);
    end;
    FStateInit := True;
  end;
  FStepCount := FStepCount + 1;
  BC1 := 1 - Power(FBeta1, FStepCount);
  BC2 := 1 - Power(FBeta2, FStepCount);
  for P := 0 to High(FParams) do
  begin
    PT := FParams[P];
    if not PT.FHasGrad then
      Continue;
    for J := 0 to PT.Numel - 1 do
    begin
      G := PT.FGrad.Data[J] +
        FWeightDecay * PT.FData.Data[J];
      FM1[P][J] := FBeta1 * FM1[P][J] + (1 - FBeta1) * G;
      FM2[P][J] := FBeta2 * FM2[P][J] +
        (1 - FBeta2) * G * G;
      M25 := FM1[P][J];
      V25 := FM2[P][J];
      MHat := M25 / BC1;
      VHat := V25 / BC2;
      PT.FData.Data[J] := PT.FData.Data[J] -
        FLR * MHat / (Sqrt(VHat) + FEps);
    end;
  end;
end;

end.
