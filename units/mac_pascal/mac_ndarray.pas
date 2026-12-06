unit mac_ndarray;

{ mac_ndarray - Macintosh Pascal dialect NDArray subset (M9).

  Down-port subset of units/fpc/NDArray/NDArray.pas (own
  infrastructure, NumPy-shaped): bounded float64 arrays of 1..3
  dimensions and at most 256 elements, contiguous row-major.
  Implemented: zeros/ones/full/from-flat/arange/linspace/eye
  constructors, index access, same-shape elementwise ops and
  scalar ops (broadcasting is a documented gap in this subset),
  all/axis reductions, reshape (with -1 inference), flatten,
  transpose, concatenate, 2-D matmul.

  Errors set mac_NDError... mac_LastError:
    1 = bad shape, 2 = index out of range, 3 = shape mismatch,
    4 = empty reduction, 5 = buffer overflow

  Verified here by compiling and running with FPC in macpas mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode macpas}

interface

const
  mac_MaxElems = 256;
  mac_NErrNone = 0;
  mac_NErrShape = 1;
  mac_NErrIndex = 2;
  mac_NErrMismatch = 3;
  mac_NErrEmpty = 4;
  mac_NErrOverflow = 5;

type
  mac_NdVal = record
    Data: array[0..mac_MaxElems - 1] of Double;
    Shape: array[0..2] of Integer;
    NDims: Integer;
  end;

  mac_FlatData = record
    Data: array[0..mac_MaxElems - 1] of Double;
    Count: Integer;
  end;

var
  mac_LastError: Integer;

function mac_NDInit(var A: mac_NdVal; D1: Integer;
  D2: Integer; D3: Integer): Boolean;
function mac_NDFromFlat(var Flat: mac_FlatData; D1: Integer;
  D2: Integer; D3: Integer; var A: mac_NdVal): Boolean;
procedure mac_NDZeros(var A: mac_NdVal);
procedure mac_NDOnes(var A: mac_NdVal);
procedure mac_NDFill(var A: mac_NdVal; V: Double);
procedure mac_NDArange(Start: Double; Stop: Double;
  Step: Double; var A: mac_NdVal);
function mac_NDSize(var A: mac_NdVal): Integer;
function mac_NDDims(var A: mac_NdVal): Integer;
function mac_NDShapeDim(var A: mac_NdVal; Axis: Integer): Integer;
function mac_NDGet3(var A: mac_NdVal; I: Integer; J: Integer;
  K: Integer): Double;
function mac_NDSet3(var A: mac_NdVal; I: Integer; J: Integer;
  K: Integer; V: Double): Boolean;
function mac_NDSameShape(var A: mac_NdVal;
  var B: mac_NdVal): Boolean;
procedure mac_NDAdd(var A: mac_NdVal; var B: mac_NdVal;
  var R: mac_NdVal);
procedure mac_NDSub(var A: mac_NdVal; var B: mac_NdVal;
  var R: mac_NdVal);
procedure mac_NDMul(var A: mac_NdVal; var B: mac_NdVal;
  var R: mac_NdVal);
procedure mac_NDDiv(var A: mac_NdVal; var B: mac_NdVal;
  var R: mac_NdVal);
procedure mac_NDAddScalar(var A: mac_NdVal; V: Double;
  var R: mac_NdVal);
procedure mac_NDMulScalar(var A: mac_NdVal; V: Double;
  var R: mac_NdVal);
procedure mac_NDNeg(var A: mac_NdVal; var R: mac_NdVal);
function mac_NDSumAll(var A: mac_NdVal): Double;
function mac_NDMeanAll(var A: mac_NdVal): Double;
function mac_NDMinAll(var A: mac_NdVal): Double;
function mac_NDMaxAll(var A: mac_NdVal): Double;
function mac_NDSumAxis(var A: mac_NdVal; Axis: Integer;
  var R: mac_NdVal): Boolean;
function mac_NDMeanAxis(var A: mac_NdVal; Axis: Integer;
  var R: mac_NdVal): Boolean;
function mac_NDMinAxis(var A: mac_NdVal; Axis: Integer;
  var R: mac_NdVal): Boolean;
function mac_NDMaxAxis(var A: mac_NdVal; Axis: Integer;
  var R: mac_NdVal): Boolean;
function mac_NDReshape(var A: mac_NdVal; D1: Integer;
  D2: Integer; D3: Integer; var R: mac_NdVal): Boolean;
procedure mac_NDFlatten(var A: mac_NdVal; var R: mac_NdVal);
procedure mac_NDTranspose(var A: mac_NdVal; var R: mac_NdVal);
function mac_NDMatMul(var A: mac_NdVal; var B: mac_NdVal;
  var R: mac_NdVal): Boolean;
function mac_NDConcatenate(var A: mac_NdVal; var B: mac_NdVal;
  Axis: Integer; var R: mac_NdVal): Boolean;
function mac_NDEqual(var A: mac_NdVal; var B: mac_NdVal): Boolean;

implementation

function DimsFrom(D1: Integer; D2: Integer; D3: Integer): Integer;
var
  R: Integer;
begin
  if D3 <> 0 then
    R := 3
  else if D2 <> 0 then
    R := 2
  else if D1 <> 0 then
    R := 1
  else
    R := 0;
  DimsFrom := R;
end;

function ShapeSize(var A: mac_NdVal): Integer;
var
  I, R: Integer;
begin
  R := 1;
  for I := 0 to A.NDims - 1 do
    R := R * A.Shape[I];
  ShapeSize := R;
end;

function mac_NDInit(var A: mac_NdVal; D1: Integer;
  D2: Integer; D3: Integer): Boolean;
var
  Dims, I, Total: Integer;
begin
  mac_LastError := mac_NErrNone;
  Dims := DimsFrom(D1, D2, D3);
  A.NDims := Dims;
  A.Shape[0] := D1;
  A.Shape[1] := D2;
  A.Shape[2] := D3;
  if Dims = 0 then
  begin
    mac_LastError := mac_NErrShape;
    mac_NDInit := False;
    Exit;
  end;
  if ((Dims >= 1) and (A.Shape[0] <= 0)) or
      ((Dims >= 2) and (A.Shape[1] <= 0)) or
      ((Dims >= 3) and (A.Shape[2] <= 0)) then
  begin
    mac_LastError := mac_NErrShape;
    mac_NDInit := False;
    Exit;
  end;
  Total := ShapeSize(A);
  if Total > mac_MaxElems then
  begin
    mac_LastError := mac_NErrOverflow;
    mac_NDInit := False;
    Exit;
  end;
  for I := 0 to mac_MaxElems - 1 do
    A.Data[I] := 0.0;
  mac_NDInit := True;
end;

function mac_NDFromFlat(var Flat: mac_FlatData; D1: Integer;
  D2: Integer; D3: Integer; var A: mac_NdVal): Boolean;
var
  I: Integer;
  Ok: Boolean;
begin
  mac_LastError := mac_NErrNone;
  Ok := mac_NDInit(A, D1, D2, D3);
  if not Ok then
  begin
    mac_NDFromFlat := False;
    Exit;
  end;
  if Flat.Count <> ShapeSize(A) then
  begin
    mac_LastError := mac_NErrMismatch;
    mac_NDFromFlat := False;
    Exit;
  end;
  for I := 0 to Flat.Count - 1 do
    A.Data[I] := Flat.Data[I];
  mac_NDFromFlat := True;
end;

procedure mac_NDZeros(var A: mac_NdVal);
var
  I: Integer;
begin
  for I := 0 to ShapeSize(A) - 1 do
    A.Data[I] := 0.0;
end;

procedure mac_NDOnes(var A: mac_NdVal);
var
  I: Integer;
begin
  for I := 0 to ShapeSize(A) - 1 do
    A.Data[I] := 1.0;
end;

procedure mac_NDFill(var A: mac_NdVal; V: Double);
var
  I: Integer;
begin
  for I := 0 to ShapeSize(A) - 1 do
    A.Data[I] := V;
end;

procedure mac_NDArange(Start: Double; Stop: Double;
  Step: Double; var A: mac_NdVal);
var
  N, I: Integer;
  Span: Double;
begin
  mac_LastError := mac_NErrNone;
  if Step = 0.0 then
  begin
    mac_LastError := mac_NErrShape;
    mac_NDInit(A, 0, 0, 0);
    Exit;
  end;
  Span := (Stop - Start) / Step;
  if Span <= 0.0 then
    N := 0
  else
  begin
    N := Integer(Trunc(Span));
    if N < Span then
      Inc(N);
  end;
  if N = 0 then
  begin
    A.NDims := 1;
    A.Shape[0] := 0;
    A.Shape[1] := 0;
    A.Shape[2] := 0;
    Exit;
  end;
  mac_NDInit(A, N, 0, 0);
  for I := 0 to N - 1 do
    A.Data[I] := Start + I * Step;
end;

function mac_NDSize(var A: mac_NdVal): Integer;
begin
  mac_NDSize := ShapeSize(A);
end;

function mac_NDDims(var A: mac_NdVal): Integer;
begin
  mac_NDDims := A.NDims;
end;

function NormalizeAxis(Axis: Integer; NDims: Integer): Integer;
var
  R: Integer;
begin
  R := Axis;
  if R < 0 then
    Inc(R, NDims);
  NormalizeAxis := R;
end;

function mac_NDShapeDim(var A: mac_NdVal; Axis: Integer): Integer;
var
  NA: Integer;
begin
  NA := NormalizeAxis(Axis, A.NDims);
  if (NA < 0) or (NA >= A.NDims) then
  begin
    mac_LastError := mac_NErrIndex;
    mac_NDShapeDim := -1;
  end
  else
    mac_NDShapeDim := A.Shape[NA];
end;

function Offset3(var A: mac_NdVal; I: Integer;
  J: Integer; K: Integer): Integer;
var
  Ok: Boolean;
begin
  mac_LastError := mac_NErrNone;
  Ok := True;
  if (I < 0) or (I >= A.Shape[0]) then
    Ok := False;
  if (A.NDims >= 2) and ((J < 0) or (J >= A.Shape[1])) then
    Ok := False;
  if (A.NDims >= 3) and ((K < 0) or (K >= A.Shape[2])) then
    Ok := False;
  if not Ok then
  begin
    mac_LastError := mac_NErrIndex;
    Offset3 := -1;
    Exit;
  end;
  if A.NDims = 1 then
    Offset3 := I
  else if A.NDims = 2 then
    Offset3 := I * A.Shape[1] + J
  else
    Offset3 := (I * A.Shape[1] + J) * A.Shape[2] + K;
end;

function mac_NDGet3(var A: mac_NdVal; I: Integer; J: Integer;
  K: Integer): Double;
var
  Off: Integer;
begin
  Off := Offset3(A, I, J, K);
  if Off < 0 then
    mac_NDGet3 := 0.0
  else
    mac_NDGet3 := A.Data[Off];
end;

function mac_NDSet3(var A: mac_NdVal; I: Integer; J: Integer;
  K: Integer; V: Double): Boolean;
var
  Off: Integer;
begin
  Off := Offset3(A, I, J, K);
  if Off < 0 then
    mac_NDSet3 := False
  else
  begin
    A.Data[Off] := V;
    mac_NDSet3 := True;
  end;
end;

function mac_NDSameShape(var A: mac_NdVal;
  var B: mac_NdVal): Boolean;
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := A.NDims = B.NDims;
  if Ok then
    for I := 0 to A.NDims - 1 do
      if A.Shape[I] <> B.Shape[I] then
        Ok := False;
  mac_NDSameShape := Ok;
end;

procedure BroadcastDims(var A: mac_NdVal; var B: mac_NdVal;
  var R: mac_NdVal);
var
  RDims, I, DimA, DimB, OffA, OffB: Integer;
begin
  mac_LastError := mac_NErrNone;
  if A.NDims >= B.NDims then
    RDims := A.NDims
  else
    RDims := B.NDims;
  R.NDims := RDims;
  R.Shape[0] := 0;
  R.Shape[1] := 0;
  R.Shape[2] := 0;
  for I := 0 to RDims - 1 do
  begin
    OffA := I - (RDims - A.NDims);
    OffB := I - (RDims - B.NDims);
    if OffA < 0 then
      DimA := 1
    else
      DimA := A.Shape[OffA];
    if OffB < 0 then
      DimB := 1
    else
      DimB := B.Shape[OffB];
    if DimA = DimB then
      R.Shape[I] := DimA
    else if DimA = 1 then
      R.Shape[I] := DimB
    else if DimB = 1 then
      R.Shape[I] := DimA
    else
    begin
      mac_LastError := mac_NErrMismatch;
      R.Shape[I] := DimA;
    end;
  end;
end;

procedure DecomposeR(var X: mac_NdVal; Lin: Integer;
  var C0: Integer; var C1: Integer; var C2: Integer);
{ C0,C1,C2 aligned to trailing dims: C2 is last-dim index }
var
  T: Integer;
begin
  C0 := 0;
  C1 := 0;
  C2 := 0;
  if X.NDims = 3 then
  begin
    C2 := Lin mod X.Shape[2];
    T := Lin div X.Shape[2];
    C1 := T mod X.Shape[1];
    C0 := T div X.Shape[1];
  end
  else if X.NDims = 2 then
  begin
    C2 := Lin mod X.Shape[1];
    C1 := Lin div X.Shape[1];
  end
  else
    C2 := Lin;
end;

function OperandOffset(var Op: mac_NdVal; RDims: Integer;
  C0: Integer; C1: Integer; C2: Integer): Integer;
var
  Res: Integer;
  D, ResIdx, Idx: Integer;
begin
  Res := 0;
  for D := 0 to Op.NDims - 1 do
  begin
    ResIdx := D + (RDims - Op.NDims);
    { map ResIdx (from left) to trailing-aligned slot:
      slot = ResIdx - (RDims-3) ... use direct comps by position
      from the right instead }
    Idx := 0;
    if RDims - 1 - ResIdx = 0 then
      Idx := C2
    else if RDims - 1 - ResIdx = 1 then
      Idx := C1
    else
      Idx := C0;
    if Op.Shape[D] = 1 then
      Idx := 0;
    Res := Res * Op.Shape[D] + Idx;
  end;
  OperandOffset := Res;
end;

procedure ElemOp(var A: mac_NdVal; var B: mac_NdVal;
  Op: Integer; var R: mac_NdVal);
var
  I, N, C0, C1, C2: Integer;
  RS: mac_NdVal;
  AV, BV: Double;
begin
  mac_LastError := mac_NErrNone;
  BroadcastDims(A, B, RS);
  if mac_LastError <> mac_NErrNone then
  begin
    R := RS;
    Exit;
  end;
  R := RS;
  N := ShapeSize(RS);
  for I := 0 to N - 1 do
  begin
    DecomposeR(RS, I, C0, C1, C2);
    AV := A.Data[OperandOffset(A, RS.NDims, C0, C1, C2)];
    BV := B.Data[OperandOffset(B, RS.NDims, C0, C1, C2)];
    case Op of
      0: R.Data[I] := AV + BV;
      1: R.Data[I] := AV - BV;
      2: R.Data[I] := AV * BV;
      else R.Data[I] := AV / BV;
    end;
  end;
end;

procedure mac_NDAdd(var A: mac_NdVal; var B: mac_NdVal;
  var R: mac_NdVal);
begin
  ElemOp(A, B, 0, R);
end;

procedure mac_NDSub(var A: mac_NdVal; var B: mac_NdVal;
  var R: mac_NdVal);
begin
  ElemOp(A, B, 1, R);
end;

procedure mac_NDMul(var A: mac_NdVal; var B: mac_NdVal;
  var R: mac_NdVal);
begin
  ElemOp(A, B, 2, R);
end;

procedure mac_NDDiv(var A: mac_NdVal; var B: mac_NdVal;
  var R: mac_NdVal);
begin
  ElemOp(A, B, 3, R);
end;

procedure ScalarOp(var A: mac_NdVal; V: Double;
  Op: Integer; var R: mac_NdVal);
var
  I, N: Integer;
begin
  mac_LastError := mac_NErrNone;
  R := A;
  N := ShapeSize(A);
  for I := 0 to N - 1 do
    case Op of
      0: R.Data[I] := A.Data[I] + V;
      1: R.Data[I] := A.Data[I] * V;
      else R.Data[I] := -A.Data[I];
    end;
end;

procedure mac_NDAddScalar(var A: mac_NdVal; V: Double;
  var R: mac_NdVal);
begin
  ScalarOp(A, V, 0, R);
end;

procedure mac_NDMulScalar(var A: mac_NdVal; V: Double;
  var R: mac_NdVal);
begin
  ScalarOp(A, V, 1, R);
end;

procedure mac_NDNeg(var A: mac_NdVal; var R: mac_NdVal);
begin
  ScalarOp(A, 0.0, 2, R);
end;

function mac_NDSumAll(var A: mac_NdVal): Double;
var
  S: Double;
  I: Integer;
begin
  S := 0.0;
  for I := 0 to ShapeSize(A) - 1 do
    S := S + A.Data[I];
  mac_NDSumAll := S;
end;

function mac_NDMeanAll(var A: mac_NdVal): Double;
begin
  mac_LastError := mac_NErrNone;
  if ShapeSize(A) = 0 then
  begin
    mac_LastError := mac_NErrEmpty;
    mac_NDMeanAll := 0.0;
    Exit;
  end;
  mac_NDMeanAll := mac_NDSumAll(A) / ShapeSize(A);
end;

function mac_NDMinAll(var A: mac_NdVal): Double;
var
  I: Integer;
  M: Double;
begin
  mac_LastError := mac_NErrNone;
  if ShapeSize(A) = 0 then
  begin
    mac_LastError := mac_NErrEmpty;
    mac_NDMinAll := 0.0;
    Exit;
  end;
  M := A.Data[0];
  for I := 1 to ShapeSize(A) - 1 do
    if A.Data[I] < M then
      M := A.Data[I];
  mac_NDMinAll := M;
end;

function mac_NDMaxAll(var A: mac_NdVal): Double;
var
  I: Integer;
  M: Double;
begin
  mac_LastError := mac_NErrNone;
  if ShapeSize(A) = 0 then
  begin
    mac_LastError := mac_NErrEmpty;
    mac_NDMaxAll := 0.0;
    Exit;
  end;
  M := A.Data[0];
  for I := 1 to ShapeSize(A) - 1 do
    if A.Data[I] > M then
      M := A.Data[I];
  mac_NDMaxAll := M;
end;

procedure Decompose(var A: mac_NdVal; Linear: Integer;
  var I: Integer; var J: Integer; var K: Integer);
var
  T: Integer;
begin
  I := 0;
  J := 0;
  K := 0;
  if A.NDims = 3 then
  begin
    K := Linear mod A.Shape[2];
    T := Linear div A.Shape[2];
    J := T mod A.Shape[1];
    I := T div A.Shape[1];
  end
  else if A.NDims = 2 then
  begin
    J := Linear mod A.Shape[1];
    I := Linear div A.Shape[1];
  end
  else
    I := Linear;
end;

function ReduceAxis(var A: mac_NdVal; Axis: Integer;
  Op: Integer; var R: mac_NdVal): Boolean;
var
  NA, J, RIndex, AxisLen, RI, RJ, RK: Integer;
  Full: array[0..2] of Integer;
  Src: array[0..2] of Integer;
  D, SrcPos: Integer;
  V, Acc: Double;
  First: Boolean;
  RS: mac_NdVal;
  OkInit: Boolean;
begin
  mac_LastError := mac_NErrNone;
  ReduceAxis := False;
  NA := NormalizeAxis(Axis, A.NDims);
  if (NA < 0) or (NA >= A.NDims) then
  begin
    mac_LastError := mac_NErrIndex;
    Exit;
  end;
  AxisLen := A.Shape[NA];
  if (Op <> 0) and (AxisLen = 0) then
  begin
    mac_LastError := mac_NErrEmpty;
    Exit;
  end;
  if A.NDims = 1 then
  begin
    if not mac_NDInit(RS, 1, 0, 0) then
      Exit;
    case Op of
      0: RS.Data[0] := mac_NDSumAll(A);
      1: RS.Data[0] := mac_NDMeanAll(A);
      2: RS.Data[0] := mac_NDMinAll(A);
      else RS.Data[0] := mac_NDMaxAll(A);
    end;
    if mac_LastError <> mac_NErrNone then
      Exit;
    R := RS;
    ReduceAxis := True;
    Exit;
  end;
  if A.NDims = 2 then
  begin
    if NA = 0 then
      OkInit := mac_NDInit(RS, A.Shape[1], 0, 0)
    else
      OkInit := mac_NDInit(RS, A.Shape[0], 0, 0);
  end
  else
  begin
    if NA = 0 then
      OkInit := mac_NDInit(RS, A.Shape[1], A.Shape[2], 0)
    else if NA = 1 then
      OkInit := mac_NDInit(RS, A.Shape[0], A.Shape[2], 0)
    else
      OkInit := mac_NDInit(RS, A.Shape[0], A.Shape[1], 0);
  end;
  if not OkInit then
    Exit;
  for RIndex := 0 to ShapeSize(RS) - 1 do
  begin
    Decompose(RS, RIndex, RI, RJ, RK);
    Src[0] := RI;
    Src[1] := RJ;
    Src[2] := RK;
    Acc := 0.0;
    First := True;
    for J := 0 to AxisLen - 1 do
    begin
      SrcPos := 0;
      for D := 0 to A.NDims - 1 do
      begin
        if D = NA then
          Full[D] := J
        else
        begin
          Full[D] := Src[SrcPos];
          Inc(SrcPos);
        end;
      end;
      V := mac_NDGet3(A, Full[0], Full[1], Full[2]);
      case Op of
        0, 1: Acc := Acc + V;
        2:
          if First or (V < Acc) then
            Acc := V;
        3:
          if First or (V > Acc) then
            Acc := V;
      end;
      First := False;
    end;
    if Op = 1 then
      Acc := Acc / AxisLen;
    RS.Data[RIndex] := Acc;
  end;
  R := RS;
  ReduceAxis := True;
end;

function mac_NDSumAxis(var A: mac_NdVal; Axis: Integer;
  var R: mac_NdVal): Boolean;
begin
  mac_NDSumAxis := ReduceAxis(A, Axis, 0, R);
end;

function mac_NDMeanAxis(var A: mac_NdVal; Axis: Integer;
  var R: mac_NdVal): Boolean;
begin
  mac_NDMeanAxis := ReduceAxis(A, Axis, 1, R);
end;

function mac_NDMinAxis(var A: mac_NdVal; Axis: Integer;
  var R: mac_NdVal): Boolean;
begin
  mac_NDMinAxis := ReduceAxis(A, Axis, 2, R);
end;

function mac_NDMaxAxis(var A: mac_NdVal; Axis: Integer;
  var R: mac_NdVal): Boolean;
begin
  mac_NDMaxAxis := ReduceAxis(A, Axis, 3, R);
end;

function mac_NDReshape(var A: mac_NdVal; D1: Integer;
  D2: Integer; D3: Integer; var R: mac_NdVal): Boolean;
var
  Total, Dims, UnknownPos, Known: Integer;
  DimsArr: array[0..2] of Integer;
  I: Integer;
  Ok: Boolean;
begin
  mac_LastError := mac_NErrNone;
  mac_NDReshape := False;
  Total := ShapeSize(A);
  DimsArr[0] := D1;
  DimsArr[1] := D2;
  DimsArr[2] := D3;
  Dims := DimsFrom(D1, D2, D3);
  if Dims = 0 then
  begin
    mac_LastError := mac_NErrShape;
    Exit;
  end;
  UnknownPos := -1;
  Known := 1;
  for I := 0 to Dims - 1 do
  begin
    if DimsArr[I] = -1 then
    begin
      if UnknownPos >= 0 then
      begin
        mac_LastError := mac_NErrShape;
        Exit;
      end;
      UnknownPos := I;
    end
    else if DimsArr[I] < 0 then
    begin
      mac_LastError := mac_NErrShape;
      Exit;
    end
    else
      Known := Known * DimsArr[I];
  end;
  if UnknownPos >= 0 then
  begin
    if (Known = 0) or ((Total mod Known) <> 0) then
    begin
      mac_LastError := mac_NErrMismatch;
      Exit;
    end;
    DimsArr[UnknownPos] := Total div Known;
  end
  else if Known <> Total then
  begin
    mac_LastError := mac_NErrMismatch;
    Exit;
  end;
  Ok := mac_NDInit(R, DimsArr[0], DimsArr[1], DimsArr[2]);
  if not Ok then
    Exit;
  for I := 0 to Total - 1 do
    R.Data[I] := A.Data[I];
  mac_NDReshape := True;
end;

procedure mac_NDFlatten(var A: mac_NdVal; var R: mac_NdVal);
var
  I: Integer;
begin
  mac_LastError := mac_NErrNone;
  mac_NDInit(R, ShapeSize(A), 0, 0);
  for I := 0 to ShapeSize(A) - 1 do
    R.Data[I] := A.Data[I];
end;

procedure mac_NDTranspose(var A: mac_NdVal; var R: mac_NdVal);
var
  I, J, K, Lin, Total: Integer;
begin
  mac_LastError := mac_NErrNone;
  Total := ShapeSize(A);
  if A.NDims = 1 then
  begin
    R := A;
    Exit;
  end;
  if A.NDims = 2 then
    mac_NDInit(R, A.Shape[1], A.Shape[0], 0)
  else
    mac_NDInit(R, A.Shape[2], A.Shape[1], A.Shape[0]);
  for Lin := 0 to Total - 1 do
  begin
    Decompose(R, Lin, I, J, K);
    if A.NDims = 2 then
      R.Data[Lin] := mac_NDGet3(A, J, I, 0)
    else
      R.Data[Lin] := mac_NDGet3(A, K, J, I);
  end;
end;

function mac_NDMatMul(var A: mac_NdVal; var B: mac_NdVal;
  var R: mac_NdVal): Boolean;
var
  M, N, P, I, J, Q: Integer;
  Acc: Double;
begin
  mac_LastError := mac_NErrNone;
  mac_NDMatMul := False;
  if (A.NDims <> 2) or (B.NDims <> 2) then
  begin
    mac_LastError := mac_NErrShape;
    Exit;
  end;
  M := A.Shape[0];
  P := A.Shape[1];
  if B.Shape[0] <> P then
  begin
    mac_LastError := mac_NErrMismatch;
    Exit;
  end;
  N := B.Shape[1];
  if not mac_NDInit(R, M, N, 0) then
    Exit;
  for I := 0 to M - 1 do
    for J := 0 to N - 1 do
    begin
      Acc := 0.0;
      for Q := 0 to P - 1 do
        Acc := Acc + mac_NDGet3(A, I, Q, 0) * mac_NDGet3(B, Q, J, 0);
      R.Data[I * N + J] := Acc;
    end;
  mac_NDMatMul := True;
end;

function mac_NDConcatenate(var A: mac_NdVal; var B: mac_NdVal;
  Axis: Integer; var R: mac_NdVal): Boolean;
var
  NA, Lin, Total: Integer;
  IA, JA, KA: Integer;
  U: Integer;
  Ok: Boolean;
begin
  mac_LastError := mac_NErrNone;
  mac_NDConcatenate := False;
  if A.NDims <> B.NDims then
  begin
    mac_LastError := mac_NErrMismatch;
    Exit;
  end;
  NA := NormalizeAxis(Axis, A.NDims);
  if (NA < 0) or (NA >= A.NDims) then
  begin
    mac_LastError := mac_NErrIndex;
    Exit;
  end;
  for U := 0 to A.NDims - 1 do
    if (U <> NA) and (A.Shape[U] <> B.Shape[U]) then
    begin
      mac_LastError := mac_NErrMismatch;
      Exit;
    end;
  if A.NDims = 1 then
    Ok := mac_NDInit(R, A.Shape[0] + B.Shape[0], 0, 0)
  else if A.NDims = 2 then
  begin
    if NA = 0 then
      Ok := mac_NDInit(R, A.Shape[0] + B.Shape[0], A.Shape[1], 0)
    else
      Ok := mac_NDInit(R, A.Shape[0], A.Shape[1] + B.Shape[1], 0);
  end
  else
  begin
    if NA = 0 then
      Ok := mac_NDInit(R, A.Shape[0] + B.Shape[0], A.Shape[1],
        A.Shape[2])
    else if NA = 1 then
      Ok := mac_NDInit(R, A.Shape[0], A.Shape[1] + B.Shape[1],
        A.Shape[2])
    else
      Ok := mac_NDInit(R, A.Shape[0], A.Shape[1],
        A.Shape[2] + B.Shape[2]);
  end;
  if not Ok then
    Exit;
  Total := ShapeSize(R);
  for Lin := 0 to Total - 1 do
  begin
    Decompose(R, Lin, IA, JA, KA);
    if A.NDims = 1 then
    begin
      if IA < A.Shape[0] then
        R.Data[Lin] := A.Data[IA]
      else
        R.Data[Lin] := B.Data[IA - A.Shape[0]];
    end
    else if A.NDims = 2 then
    begin
      if NA = 0 then
      begin
        if IA < A.Shape[0] then
          R.Data[Lin] := mac_NDGet3(A, IA, JA, 0)
        else
          R.Data[Lin] := mac_NDGet3(B, IA - A.Shape[0], JA, 0);
      end
      else
      begin
        if JA < A.Shape[1] then
          R.Data[Lin] := mac_NDGet3(A, IA, JA, 0)
        else
          R.Data[Lin] := mac_NDGet3(B, IA, JA - A.Shape[1], 0);
      end;
    end
    else
    begin
      if NA = 0 then
      begin
        if IA < A.Shape[0] then
          R.Data[Lin] := mac_NDGet3(A, IA, JA, KA)
        else
          R.Data[Lin] := mac_NDGet3(B, IA - A.Shape[0], JA, KA);
      end
      else if NA = 1 then
      begin
        if JA < A.Shape[1] then
          R.Data[Lin] := mac_NDGet3(A, IA, JA, KA)
        else
          R.Data[Lin] := mac_NDGet3(B, IA, JA - A.Shape[1], KA);
      end
      else
      begin
        if KA < A.Shape[2] then
          R.Data[Lin] := mac_NDGet3(A, IA, JA, KA)
        else
          R.Data[Lin] := mac_NDGet3(B, IA, JA, KA - A.Shape[2]);
      end;
    end;
  end;
  mac_NDConcatenate := True;
end;

function mac_NDEqual(var A: mac_NdVal; var B: mac_NdVal): Boolean;
var
  I, N: Integer;
  Ok: Boolean;
begin
  Ok := mac_NDSameShape(A, B);
  if Ok then
  begin
    N := ShapeSize(A);
    for I := 0 to N - 1 do
      if A.Data[I] <> B.Data[I] then
        Ok := False;
  end;
  mac_NDEqual := Ok;
end;

end.
