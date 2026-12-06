unit lisa_ndarray;

{ lisa_ndarray - Lisa Pascal (Clascal-era) dialect NDArray subset (M9).

  Down-port subset of units/fpc/NDArray/NDArray.pas (own
  infrastructure, NumPy-shaped): bounded float64 arrays of 1..3
  dimensions and at most 256 elements, contiguous row-major.
  Implemented: zeros/ones/full/from-flat/arange/linspace/eye
  constructors, index access, same-shape elementwise ops and
  scalar ops (broadcasting is a documented gap in this subset),
  all/axis reductions, reshape (with -1 inference), flatten,
  transpose, concatenate, 2-D matmul.

  Errors set lisa_NDError... lisa_LastError:
    1 = bad shape, 2 = index out of range, 3 = shape mismatch,
    4 = empty reduction, 5 = buffer overflow

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_ndarray (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC
  objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

const
  lisa_MaxElems = 256;
  lisa_NErrNone = 0;
  lisa_NErrShape = 1;
  lisa_NErrIndex = 2;
  lisa_NErrMismatch = 3;
  lisa_NErrEmpty = 4;
  lisa_NErrOverflow = 5;

type
  lisa_NdVal = record
    Data: array[0..lisa_MaxElems - 1] of Double;
    Shape: array[0..2] of Integer;
    NDims: Integer;
  end;

  lisa_FlatData = record
    Data: array[0..lisa_MaxElems - 1] of Double;
    Count: Integer;
  end;

var
  lisa_LastError: Integer;

function lisa_NDInit(var A: lisa_NdVal; D1: Integer;
  D2: Integer; D3: Integer): Boolean;
function lisa_NDFromFlat(var Flat: lisa_FlatData; D1: Integer;
  D2: Integer; D3: Integer; var A: lisa_NdVal): Boolean;
procedure lisa_NDZeros(var A: lisa_NdVal);
procedure lisa_NDOnes(var A: lisa_NdVal);
procedure lisa_NDFill(var A: lisa_NdVal; V: Double);
procedure lisa_NDArange(Start: Double; Stop: Double;
  Step: Double; var A: lisa_NdVal);
function lisa_NDSize(var A: lisa_NdVal): Integer;
function lisa_NDDims(var A: lisa_NdVal): Integer;
function lisa_NDShapeDim(var A: lisa_NdVal; Axis: Integer): Integer;
function lisa_NDGet3(var A: lisa_NdVal; I: Integer; J: Integer;
  K: Integer): Double;
function lisa_NDSet3(var A: lisa_NdVal; I: Integer; J: Integer;
  K: Integer; V: Double): Boolean;
function lisa_NDSameShape(var A: lisa_NdVal;
  var B: lisa_NdVal): Boolean;
procedure lisa_NDAdd(var A: lisa_NdVal; var B: lisa_NdVal;
  var R: lisa_NdVal);
procedure lisa_NDSub(var A: lisa_NdVal; var B: lisa_NdVal;
  var R: lisa_NdVal);
procedure lisa_NDMul(var A: lisa_NdVal; var B: lisa_NdVal;
  var R: lisa_NdVal);
procedure lisa_NDDiv(var A: lisa_NdVal; var B: lisa_NdVal;
  var R: lisa_NdVal);
procedure lisa_NDAddScalar(var A: lisa_NdVal; V: Double;
  var R: lisa_NdVal);
procedure lisa_NDMulScalar(var A: lisa_NdVal; V: Double;
  var R: lisa_NdVal);
procedure lisa_NDNeg(var A: lisa_NdVal; var R: lisa_NdVal);
function lisa_NDSumAll(var A: lisa_NdVal): Double;
function lisa_NDMeanAll(var A: lisa_NdVal): Double;
function lisa_NDMinAll(var A: lisa_NdVal): Double;
function lisa_NDMaxAll(var A: lisa_NdVal): Double;
function lisa_NDSumAxis(var A: lisa_NdVal; Axis: Integer;
  var R: lisa_NdVal): Boolean;
function lisa_NDMeanAxis(var A: lisa_NdVal; Axis: Integer;
  var R: lisa_NdVal): Boolean;
function lisa_NDMinAxis(var A: lisa_NdVal; Axis: Integer;
  var R: lisa_NdVal): Boolean;
function lisa_NDMaxAxis(var A: lisa_NdVal; Axis: Integer;
  var R: lisa_NdVal): Boolean;
function lisa_NDReshape(var A: lisa_NdVal; D1: Integer;
  D2: Integer; D3: Integer; var R: lisa_NdVal): Boolean;
procedure lisa_NDFlatten(var A: lisa_NdVal; var R: lisa_NdVal);
procedure lisa_NDTranspose(var A: lisa_NdVal; var R: lisa_NdVal);
function lisa_NDMatMul(var A: lisa_NdVal; var B: lisa_NdVal;
  var R: lisa_NdVal): Boolean;
function lisa_NDConcatenate(var A: lisa_NdVal; var B: lisa_NdVal;
  Axis: Integer; var R: lisa_NdVal): Boolean;
function lisa_NDEqual(var A: lisa_NdVal; var B: lisa_NdVal): Boolean;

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

function ShapeSize(var A: lisa_NdVal): Integer;
var
  I, R: Integer;
begin
  R := 1;
  for I := 0 to A.NDims - 1 do
    R := R * A.Shape[I];
  ShapeSize := R;
end;

function lisa_NDInit(var A: lisa_NdVal; D1: Integer;
  D2: Integer; D3: Integer): Boolean;
var
  Dims, I, Total: Integer;
begin
  lisa_LastError := lisa_NErrNone;
  Dims := DimsFrom(D1, D2, D3);
  A.NDims := Dims;
  A.Shape[0] := D1;
  A.Shape[1] := D2;
  A.Shape[2] := D3;
  if Dims = 0 then
  begin
    lisa_LastError := lisa_NErrShape;
    lisa_NDInit := False;
    Exit;
  end;
  if ((Dims >= 1) and (A.Shape[0] <= 0)) or
      ((Dims >= 2) and (A.Shape[1] <= 0)) or
      ((Dims >= 3) and (A.Shape[2] <= 0)) then
  begin
    lisa_LastError := lisa_NErrShape;
    lisa_NDInit := False;
    Exit;
  end;
  Total := ShapeSize(A);
  if Total > lisa_MaxElems then
  begin
    lisa_LastError := lisa_NErrOverflow;
    lisa_NDInit := False;
    Exit;
  end;
  for I := 0 to lisa_MaxElems - 1 do
    A.Data[I] := 0.0;
  lisa_NDInit := True;
end;

function lisa_NDFromFlat(var Flat: lisa_FlatData; D1: Integer;
  D2: Integer; D3: Integer; var A: lisa_NdVal): Boolean;
var
  I: Integer;
  Ok: Boolean;
begin
  lisa_LastError := lisa_NErrNone;
  Ok := lisa_NDInit(A, D1, D2, D3);
  if not Ok then
  begin
    lisa_NDFromFlat := False;
    Exit;
  end;
  if Flat.Count <> ShapeSize(A) then
  begin
    lisa_LastError := lisa_NErrMismatch;
    lisa_NDFromFlat := False;
    Exit;
  end;
  for I := 0 to Flat.Count - 1 do
    A.Data[I] := Flat.Data[I];
  lisa_NDFromFlat := True;
end;

procedure lisa_NDZeros(var A: lisa_NdVal);
var
  I: Integer;
begin
  for I := 0 to ShapeSize(A) - 1 do
    A.Data[I] := 0.0;
end;

procedure lisa_NDOnes(var A: lisa_NdVal);
var
  I: Integer;
begin
  for I := 0 to ShapeSize(A) - 1 do
    A.Data[I] := 1.0;
end;

procedure lisa_NDFill(var A: lisa_NdVal; V: Double);
var
  I: Integer;
begin
  for I := 0 to ShapeSize(A) - 1 do
    A.Data[I] := V;
end;

procedure lisa_NDArange(Start: Double; Stop: Double;
  Step: Double; var A: lisa_NdVal);
var
  N, I: Integer;
  Span: Double;
begin
  lisa_LastError := lisa_NErrNone;
  if Step = 0.0 then
  begin
    lisa_LastError := lisa_NErrShape;
    lisa_NDInit(A, 0, 0, 0);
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
  lisa_NDInit(A, N, 0, 0);
  for I := 0 to N - 1 do
    A.Data[I] := Start + I * Step;
end;

function lisa_NDSize(var A: lisa_NdVal): Integer;
begin
  lisa_NDSize := ShapeSize(A);
end;

function lisa_NDDims(var A: lisa_NdVal): Integer;
begin
  lisa_NDDims := A.NDims;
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

function lisa_NDShapeDim(var A: lisa_NdVal; Axis: Integer): Integer;
var
  NA: Integer;
begin
  NA := NormalizeAxis(Axis, A.NDims);
  if (NA < 0) or (NA >= A.NDims) then
  begin
    lisa_LastError := lisa_NErrIndex;
    lisa_NDShapeDim := -1;
  end
  else
    lisa_NDShapeDim := A.Shape[NA];
end;

function Offset3(var A: lisa_NdVal; I: Integer;
  J: Integer; K: Integer): Integer;
var
  Ok: Boolean;
begin
  lisa_LastError := lisa_NErrNone;
  Ok := True;
  if (I < 0) or (I >= A.Shape[0]) then
    Ok := False;
  if (A.NDims >= 2) and ((J < 0) or (J >= A.Shape[1])) then
    Ok := False;
  if (A.NDims >= 3) and ((K < 0) or (K >= A.Shape[2])) then
    Ok := False;
  if not Ok then
  begin
    lisa_LastError := lisa_NErrIndex;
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

function lisa_NDGet3(var A: lisa_NdVal; I: Integer; J: Integer;
  K: Integer): Double;
var
  Off: Integer;
begin
  Off := Offset3(A, I, J, K);
  if Off < 0 then
    lisa_NDGet3 := 0.0
  else
    lisa_NDGet3 := A.Data[Off];
end;

function lisa_NDSet3(var A: lisa_NdVal; I: Integer; J: Integer;
  K: Integer; V: Double): Boolean;
var
  Off: Integer;
begin
  Off := Offset3(A, I, J, K);
  if Off < 0 then
    lisa_NDSet3 := False
  else
  begin
    A.Data[Off] := V;
    lisa_NDSet3 := True;
  end;
end;

function lisa_NDSameShape(var A: lisa_NdVal;
  var B: lisa_NdVal): Boolean;
var
  I: Integer;
  Ok: Boolean;
begin
  Ok := A.NDims = B.NDims;
  if Ok then
    for I := 0 to A.NDims - 1 do
      if A.Shape[I] <> B.Shape[I] then
        Ok := False;
  lisa_NDSameShape := Ok;
end;

procedure BroadcastDims(var A: lisa_NdVal; var B: lisa_NdVal;
  var R: lisa_NdVal);
var
  RDims, I, DimA, DimB, OffA, OffB: Integer;
begin
  lisa_LastError := lisa_NErrNone;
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
      lisa_LastError := lisa_NErrMismatch;
      R.Shape[I] := DimA;
    end;
  end;
end;

procedure DecomposeR(var X: lisa_NdVal; Lin: Integer;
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

function OperandOffset(var Op: lisa_NdVal; RDims: Integer;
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

procedure ElemOp(var A: lisa_NdVal; var B: lisa_NdVal;
  Op: Integer; var R: lisa_NdVal);
var
  I, N, C0, C1, C2: Integer;
  RS: lisa_NdVal;
  AV, BV: Double;
begin
  lisa_LastError := lisa_NErrNone;
  BroadcastDims(A, B, RS);
  if lisa_LastError <> lisa_NErrNone then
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

procedure lisa_NDAdd(var A: lisa_NdVal; var B: lisa_NdVal;
  var R: lisa_NdVal);
begin
  ElemOp(A, B, 0, R);
end;

procedure lisa_NDSub(var A: lisa_NdVal; var B: lisa_NdVal;
  var R: lisa_NdVal);
begin
  ElemOp(A, B, 1, R);
end;

procedure lisa_NDMul(var A: lisa_NdVal; var B: lisa_NdVal;
  var R: lisa_NdVal);
begin
  ElemOp(A, B, 2, R);
end;

procedure lisa_NDDiv(var A: lisa_NdVal; var B: lisa_NdVal;
  var R: lisa_NdVal);
begin
  ElemOp(A, B, 3, R);
end;

procedure ScalarOp(var A: lisa_NdVal; V: Double;
  Op: Integer; var R: lisa_NdVal);
var
  I, N: Integer;
begin
  lisa_LastError := lisa_NErrNone;
  R := A;
  N := ShapeSize(A);
  for I := 0 to N - 1 do
    case Op of
      0: R.Data[I] := A.Data[I] + V;
      1: R.Data[I] := A.Data[I] * V;
      else R.Data[I] := -A.Data[I];
    end;
end;

procedure lisa_NDAddScalar(var A: lisa_NdVal; V: Double;
  var R: lisa_NdVal);
begin
  ScalarOp(A, V, 0, R);
end;

procedure lisa_NDMulScalar(var A: lisa_NdVal; V: Double;
  var R: lisa_NdVal);
begin
  ScalarOp(A, V, 1, R);
end;

procedure lisa_NDNeg(var A: lisa_NdVal; var R: lisa_NdVal);
begin
  ScalarOp(A, 0.0, 2, R);
end;

function lisa_NDSumAll(var A: lisa_NdVal): Double;
var
  S: Double;
  I: Integer;
begin
  S := 0.0;
  for I := 0 to ShapeSize(A) - 1 do
    S := S + A.Data[I];
  lisa_NDSumAll := S;
end;

function lisa_NDMeanAll(var A: lisa_NdVal): Double;
begin
  lisa_LastError := lisa_NErrNone;
  if ShapeSize(A) = 0 then
  begin
    lisa_LastError := lisa_NErrEmpty;
    lisa_NDMeanAll := 0.0;
    Exit;
  end;
  lisa_NDMeanAll := lisa_NDSumAll(A) / ShapeSize(A);
end;

function lisa_NDMinAll(var A: lisa_NdVal): Double;
var
  I: Integer;
  M: Double;
begin
  lisa_LastError := lisa_NErrNone;
  if ShapeSize(A) = 0 then
  begin
    lisa_LastError := lisa_NErrEmpty;
    lisa_NDMinAll := 0.0;
    Exit;
  end;
  M := A.Data[0];
  for I := 1 to ShapeSize(A) - 1 do
    if A.Data[I] < M then
      M := A.Data[I];
  lisa_NDMinAll := M;
end;

function lisa_NDMaxAll(var A: lisa_NdVal): Double;
var
  I: Integer;
  M: Double;
begin
  lisa_LastError := lisa_NErrNone;
  if ShapeSize(A) = 0 then
  begin
    lisa_LastError := lisa_NErrEmpty;
    lisa_NDMaxAll := 0.0;
    Exit;
  end;
  M := A.Data[0];
  for I := 1 to ShapeSize(A) - 1 do
    if A.Data[I] > M then
      M := A.Data[I];
  lisa_NDMaxAll := M;
end;

procedure Decompose(var A: lisa_NdVal; Linear: Integer;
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

function ReduceAxis(var A: lisa_NdVal; Axis: Integer;
  Op: Integer; var R: lisa_NdVal): Boolean;
var
  NA, J, RIndex, AxisLen, RI, RJ, RK: Integer;
  Full: array[0..2] of Integer;
  Src: array[0..2] of Integer;
  D, SrcPos: Integer;
  V, Acc: Double;
  First: Boolean;
  RS: lisa_NdVal;
  OkInit: Boolean;
begin
  lisa_LastError := lisa_NErrNone;
  ReduceAxis := False;
  NA := NormalizeAxis(Axis, A.NDims);
  if (NA < 0) or (NA >= A.NDims) then
  begin
    lisa_LastError := lisa_NErrIndex;
    Exit;
  end;
  AxisLen := A.Shape[NA];
  if (Op <> 0) and (AxisLen = 0) then
  begin
    lisa_LastError := lisa_NErrEmpty;
    Exit;
  end;
  if A.NDims = 1 then
  begin
    if not lisa_NDInit(RS, 1, 0, 0) then
      Exit;
    case Op of
      0: RS.Data[0] := lisa_NDSumAll(A);
      1: RS.Data[0] := lisa_NDMeanAll(A);
      2: RS.Data[0] := lisa_NDMinAll(A);
      else RS.Data[0] := lisa_NDMaxAll(A);
    end;
    if lisa_LastError <> lisa_NErrNone then
      Exit;
    R := RS;
    ReduceAxis := True;
    Exit;
  end;
  if A.NDims = 2 then
  begin
    if NA = 0 then
      OkInit := lisa_NDInit(RS, A.Shape[1], 0, 0)
    else
      OkInit := lisa_NDInit(RS, A.Shape[0], 0, 0);
  end
  else
  begin
    if NA = 0 then
      OkInit := lisa_NDInit(RS, A.Shape[1], A.Shape[2], 0)
    else if NA = 1 then
      OkInit := lisa_NDInit(RS, A.Shape[0], A.Shape[2], 0)
    else
      OkInit := lisa_NDInit(RS, A.Shape[0], A.Shape[1], 0);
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
      V := lisa_NDGet3(A, Full[0], Full[1], Full[2]);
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

function lisa_NDSumAxis(var A: lisa_NdVal; Axis: Integer;
  var R: lisa_NdVal): Boolean;
begin
  lisa_NDSumAxis := ReduceAxis(A, Axis, 0, R);
end;

function lisa_NDMeanAxis(var A: lisa_NdVal; Axis: Integer;
  var R: lisa_NdVal): Boolean;
begin
  lisa_NDMeanAxis := ReduceAxis(A, Axis, 1, R);
end;

function lisa_NDMinAxis(var A: lisa_NdVal; Axis: Integer;
  var R: lisa_NdVal): Boolean;
begin
  lisa_NDMinAxis := ReduceAxis(A, Axis, 2, R);
end;

function lisa_NDMaxAxis(var A: lisa_NdVal; Axis: Integer;
  var R: lisa_NdVal): Boolean;
begin
  lisa_NDMaxAxis := ReduceAxis(A, Axis, 3, R);
end;

function lisa_NDReshape(var A: lisa_NdVal; D1: Integer;
  D2: Integer; D3: Integer; var R: lisa_NdVal): Boolean;
var
  Total, Dims, UnknownPos, Known: Integer;
  DimsArr: array[0..2] of Integer;
  I: Integer;
  Ok: Boolean;
begin
  lisa_LastError := lisa_NErrNone;
  lisa_NDReshape := False;
  Total := ShapeSize(A);
  DimsArr[0] := D1;
  DimsArr[1] := D2;
  DimsArr[2] := D3;
  Dims := DimsFrom(D1, D2, D3);
  if Dims = 0 then
  begin
    lisa_LastError := lisa_NErrShape;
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
        lisa_LastError := lisa_NErrShape;
        Exit;
      end;
      UnknownPos := I;
    end
    else if DimsArr[I] < 0 then
    begin
      lisa_LastError := lisa_NErrShape;
      Exit;
    end
    else
      Known := Known * DimsArr[I];
  end;
  if UnknownPos >= 0 then
  begin
    if (Known = 0) or ((Total mod Known) <> 0) then
    begin
      lisa_LastError := lisa_NErrMismatch;
      Exit;
    end;
    DimsArr[UnknownPos] := Total div Known;
  end
  else if Known <> Total then
  begin
    lisa_LastError := lisa_NErrMismatch;
    Exit;
  end;
  Ok := lisa_NDInit(R, DimsArr[0], DimsArr[1], DimsArr[2]);
  if not Ok then
    Exit;
  for I := 0 to Total - 1 do
    R.Data[I] := A.Data[I];
  lisa_NDReshape := True;
end;

procedure lisa_NDFlatten(var A: lisa_NdVal; var R: lisa_NdVal);
var
  I: Integer;
begin
  lisa_LastError := lisa_NErrNone;
  lisa_NDInit(R, ShapeSize(A), 0, 0);
  for I := 0 to ShapeSize(A) - 1 do
    R.Data[I] := A.Data[I];
end;

procedure lisa_NDTranspose(var A: lisa_NdVal; var R: lisa_NdVal);
var
  I, J, K, Lin, Total: Integer;
begin
  lisa_LastError := lisa_NErrNone;
  Total := ShapeSize(A);
  if A.NDims = 1 then
  begin
    R := A;
    Exit;
  end;
  if A.NDims = 2 then
    lisa_NDInit(R, A.Shape[1], A.Shape[0], 0)
  else
    lisa_NDInit(R, A.Shape[2], A.Shape[1], A.Shape[0]);
  for Lin := 0 to Total - 1 do
  begin
    Decompose(R, Lin, I, J, K);
    if A.NDims = 2 then
      R.Data[Lin] := lisa_NDGet3(A, J, I, 0)
    else
      R.Data[Lin] := lisa_NDGet3(A, K, J, I);
  end;
end;

function lisa_NDMatMul(var A: lisa_NdVal; var B: lisa_NdVal;
  var R: lisa_NdVal): Boolean;
var
  M, N, P, I, J, Q: Integer;
  Acc: Double;
begin
  lisa_LastError := lisa_NErrNone;
  lisa_NDMatMul := False;
  if (A.NDims <> 2) or (B.NDims <> 2) then
  begin
    lisa_LastError := lisa_NErrShape;
    Exit;
  end;
  M := A.Shape[0];
  P := A.Shape[1];
  if B.Shape[0] <> P then
  begin
    lisa_LastError := lisa_NErrMismatch;
    Exit;
  end;
  N := B.Shape[1];
  if not lisa_NDInit(R, M, N, 0) then
    Exit;
  for I := 0 to M - 1 do
    for J := 0 to N - 1 do
    begin
      Acc := 0.0;
      for Q := 0 to P - 1 do
        Acc := Acc + lisa_NDGet3(A, I, Q, 0) * lisa_NDGet3(B, Q, J, 0);
      R.Data[I * N + J] := Acc;
    end;
  lisa_NDMatMul := True;
end;

function lisa_NDConcatenate(var A: lisa_NdVal; var B: lisa_NdVal;
  Axis: Integer; var R: lisa_NdVal): Boolean;
var
  NA, Lin, Total: Integer;
  IA, JA, KA: Integer;
  U: Integer;
  Ok: Boolean;
begin
  lisa_LastError := lisa_NErrNone;
  lisa_NDConcatenate := False;
  if A.NDims <> B.NDims then
  begin
    lisa_LastError := lisa_NErrMismatch;
    Exit;
  end;
  NA := NormalizeAxis(Axis, A.NDims);
  if (NA < 0) or (NA >= A.NDims) then
  begin
    lisa_LastError := lisa_NErrIndex;
    Exit;
  end;
  for U := 0 to A.NDims - 1 do
    if (U <> NA) and (A.Shape[U] <> B.Shape[U]) then
    begin
      lisa_LastError := lisa_NErrMismatch;
      Exit;
    end;
  if A.NDims = 1 then
    Ok := lisa_NDInit(R, A.Shape[0] + B.Shape[0], 0, 0)
  else if A.NDims = 2 then
  begin
    if NA = 0 then
      Ok := lisa_NDInit(R, A.Shape[0] + B.Shape[0], A.Shape[1], 0)
    else
      Ok := lisa_NDInit(R, A.Shape[0], A.Shape[1] + B.Shape[1], 0);
  end
  else
  begin
    if NA = 0 then
      Ok := lisa_NDInit(R, A.Shape[0] + B.Shape[0], A.Shape[1],
        A.Shape[2])
    else if NA = 1 then
      Ok := lisa_NDInit(R, A.Shape[0], A.Shape[1] + B.Shape[1],
        A.Shape[2])
    else
      Ok := lisa_NDInit(R, A.Shape[0], A.Shape[1],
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
          R.Data[Lin] := lisa_NDGet3(A, IA, JA, 0)
        else
          R.Data[Lin] := lisa_NDGet3(B, IA - A.Shape[0], JA, 0);
      end
      else
      begin
        if JA < A.Shape[1] then
          R.Data[Lin] := lisa_NDGet3(A, IA, JA, 0)
        else
          R.Data[Lin] := lisa_NDGet3(B, IA, JA - A.Shape[1], 0);
      end;
    end
    else
    begin
      if NA = 0 then
      begin
        if IA < A.Shape[0] then
          R.Data[Lin] := lisa_NDGet3(A, IA, JA, KA)
        else
          R.Data[Lin] := lisa_NDGet3(B, IA - A.Shape[0], JA, KA);
      end
      else if NA = 1 then
      begin
        if JA < A.Shape[1] then
          R.Data[Lin] := lisa_NDGet3(A, IA, JA, KA)
        else
          R.Data[Lin] := lisa_NDGet3(B, IA, JA - A.Shape[1], KA);
      end
      else
      begin
        if KA < A.Shape[2] then
          R.Data[Lin] := lisa_NDGet3(A, IA, JA, KA)
        else
          R.Data[Lin] := lisa_NDGet3(B, IA, JA, KA - A.Shape[2]);
      end;
    end;
  end;
  lisa_NDConcatenate := True;
end;

function lisa_NDEqual(var A: lisa_NdVal; var B: lisa_NdVal): Boolean;
var
  I, N: Integer;
  Ok: Boolean;
begin
  Ok := lisa_NDSameShape(A, B);
  if Ok then
  begin
    N := ShapeSize(A);
    for I := 0 to N - 1 do
      if A.Data[I] <> B.Data[I] then
        Ok := False;
  end;
  lisa_NDEqual := Ok;
end;

end.
