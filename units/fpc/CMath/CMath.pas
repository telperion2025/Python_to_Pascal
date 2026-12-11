unit CMath;

{ CMath - Free Pascal port of Python's cmath module (finite core).

  Translated from CPython Modules/cmathmodule.c (3.12 branch,
  SHA 40533a4). Finite-input algorithms transliterated: sqrt (symmetry
  reduction), log (hypot scaling + log1p near 1), exp/sinh/cosh
  overflow-avoidance branches, tanh formula, and the i-rotation
  identities (asin=-i*asinh(iz), atan=-i*atanh(iz), sin=-i*sinh(iz),
  cos=cosh(iz), tan=-i*tanh(iz)) with acos/asinh/atanh computed by
  CPython's sqrt-product formulas so branch cuts and signed zeros
  match on the tested grid.

  Documented gaps (see NOTICE):
    - CPython's 7x7 inf/nan special-value tables are not ported;
      infinite/NaN inputs follow the finite formulas (results may
      place inf/nan differently in exotic combinations).
    - Overflow raises ECMathError 'math range error'; domain errors
      (log(0), atanh(+-1)) raise 'math domain error', as in CPython.

  FPC adaptation: TComplex record (Re, Im) + C-prefixed functions
  (CPython's z.conjugate() is CConj). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Math, MathX;

type
  ECMathError = class(EArgumentException);

  TComplex = record
    Re, Im: Double;
  end;

  TPolar = record
    R, Theta: Double;
  end;

function ComplexFrom(Re, Im: Double): TComplex;
function CAdd(const A, B: TComplex): TComplex;
function CSub(const A, B: TComplex): TComplex;
function CMul(const A, B: TComplex): TComplex;
function CDiv(const A, B: TComplex): TComplex;
function CNeg(const A: TComplex): TComplex;
function CConj(const A: TComplex): TComplex;
function CAbs(const A: TComplex): Double;
function CPhase(const A: TComplex): Double;
function CPolar(const A: TComplex): TPolar;
function CRect(R, Theta: Double): TComplex;
function CSqrt(const A: TComplex): TComplex;
function CExp(const A: TComplex): TComplex;
function CLog(const A: TComplex): TComplex;
function CLog10(const A: TComplex): TComplex;
function CSin(const A: TComplex): TComplex;
function CCos(const A: TComplex): TComplex;
function CTan(const A: TComplex): TComplex;
function CSinh(const A: TComplex): TComplex;
function CCosh(const A: TComplex): TComplex;
function CTanh(const A: TComplex): TComplex;
function CAsin(const A: TComplex): TComplex;
function CAcos(const A: TComplex): TComplex;
function CAtan(const A: TComplex): TComplex;
function CAsinh(const A: TComplex): TComplex;
function CAcosh(const A: TComplex): TComplex;
function CAtanh(const A: TComplex): TComplex;
function CIsClose(const A, B: TComplex; RelTol: Double = 1e-9;
  AbsTol: Double = 0.0): Boolean;
function CIsNan(const A: TComplex): Boolean;
function CIsInf(const A: TComplex): Boolean;
function CIsFinite(const A: TComplex): Boolean;

implementation

const
  CM_LARGE_DOUBLE = 4.49423283715579E307;       { DBL_MAX/4 }
  CM_SQRT_LARGE_DOUBLE = 2.1198858576848021E153; { sqrt(CM_LARGE) }
  CM_LOG_LARGE_DOUBLE = 709.4327648872047;       { log(CM_LARGE) }
  DBL_MIN_NORMAL = 2.2250738585072014E-308;
  CM_SQRT_DBL_MIN = 1.4916681462400413E-154;     { sqrt(DBL_MIN) }
  CM_SCALE_UP = 213;                             { 4*53+1 }
  CM_SCALE_DOWN = -107;                          { -(213+1)/2 }

function ComplexFrom(Re, Im: Double): TComplex;
begin
  Result.Re := Re;
  Result.Im := Im;
end;

function CAdd(const A, B: TComplex): TComplex;
begin
  Result.Re := A.Re + B.Re;
  Result.Im := A.Im + B.Im;
end;

function CSub(const A, B: TComplex): TComplex;
begin
  Result.Re := A.Re - B.Re;
  Result.Im := A.Im - B.Im;
end;

function CMul(const A, B: TComplex): TComplex;
begin
  Result.Re := A.Re * B.Re - A.Im * B.Im;
  Result.Im := A.Re * B.Im + A.Im * B.Re;
end;

function CDiv(const A, B: TComplex): TComplex;
var
  Denom: Double;
begin
  Denom := B.Re * B.Re + B.Im * B.Im;
  Result.Re := (A.Re * B.Re + A.Im * B.Im) / Denom;
  Result.Im := (A.Im * B.Re - A.Re * B.Im) / Denom;
end;

function CNeg(const A: TComplex): TComplex;
begin
  Result.Re := -A.Re;
  Result.Im := -A.Im;
end;

function CConj(const A: TComplex): TComplex;
begin
  Result.Re := A.Re;
  Result.Im := 0.0 - A.Im;
end;

function SignBitD(X: Double): Boolean;
var
  Bits: UInt64;
begin
  Move(X, Bits, SizeOf(Bits));
  Result := (Bits shr 63) = 1;
end;

function CopysignD(Mag, Sign: Double): Double;
begin
  if SignBitD(Sign) then
    Result := -Abs(Mag)
  else
    Result := Abs(Mag);
end;

function CAbs(const A: TComplex): Double;
begin
  Result := Hypot(A.Re, A.Im);
end;

function CPhase(const A: TComplex): Double;
begin
  Result := ArcTan2(A.Im, A.Re);
end;

function CPolar(const A: TComplex): TPolar;
begin
  Result.R := CAbs(A);
  Result.Theta := CPhase(A);
end;

function CRect(R, Theta: Double): TComplex;
begin
  Result.Re := R * Cos(Theta);
  Result.Im := R * Sin(Theta);
end;

function IsFiniteD(X: Double): Boolean;
begin
  Result := not IsNaN(X) and not IsInfinite(X);
end;

procedure CheckRange(const A: TComplex);
begin
  if IsInfinite(A.Re) or IsInfinite(A.Im) then
    raise ECMathError.Create('math range error');
end;

{ cmath_sqrt_impl finite path }
function CSqrt(const A: TComplex): TComplex;
var
  S, D, Ax, Ay: Double;
begin
  if (A.Re = 0.0) and (A.Im = 0.0) then
  begin
    Result.Re := 0.0;
    Result.Im := A.Im;
    Exit;
  end;
  Ax := Abs(A.Re);
  Ay := Abs(A.Im);
  if (Ax < DBL_MIN_NORMAL) and (Ay < DBL_MIN_NORMAL) then
  begin
    Ax := Ldexp(Ax, CM_SCALE_UP);
    S := Ldexp(Sqrt(Ax + Hypot(Ax, Ldexp(Ay, CM_SCALE_UP))), CM_SCALE_DOWN);
  end
  else
  begin
    Ax := Ax / 8.0;
    S := 2.0 * Sqrt(Ax + Hypot(Ax, Ay / 8.0));
  end;
  D := Ay / (2.0 * S);
  if A.Re >= 0.0 then
  begin
    Result.Re := S;
    Result.Im := CopysignD(D, A.Im);
  end
  else
  begin
    Result.Re := D;
    Result.Im := CopysignD(S, A.Im);
  end;
end;

function CLogCore(const A: TComplex): TComplex;
var
  Ax, Ay, Am, An, H: Double;
begin
  Ax := Abs(A.Re);
  Ay := Abs(A.Im);
  if (Ax > CM_LARGE_DOUBLE) or (Ay > CM_LARGE_DOUBLE) then
    Result.Re := Ln(Hypot(Ax / 2.0, Ay / 2.0)) + Ln(2.0)
  else if (Ax < DBL_MIN_NORMAL) and (Ay < DBL_MIN_NORMAL) then
  begin
    if (Ax > 0.0) or (Ay > 0.0) then
    begin
      Result.Re := Ln(Hypot(Ldexp(Ax, 53), Ldexp(Ay, 53))) - 53 * Ln(2.0);
    end
    else
    begin
      raise ECMathError.Create('math domain error');
    end;
  end
  else
  begin
    H := Hypot(Ax, Ay);
    if (H >= 0.71) and (H <= 1.73) then
    begin
      if Ax > Ay then
      begin
        Am := Ax;
        An := Ay;
      end
      else
      begin
        Am := Ay;
        An := Ax;
      end;
      Result.Re := MathX.Log1p((Am - 1.0) * (Am + 1.0) + An * An) / 2.0;
    end
    else
      Result.Re := Ln(H);
  end;
  Result.Im := ArcTan2(A.Im, A.Re);
end;

function CLog(const A: TComplex): TComplex;
begin
  Result := CLogCore(A);
end;

function CLog10(const A: TComplex): TComplex;
var
  R: TComplex;
begin
  R := CLogCore(A);
  Result.Re := R.Re / Ln(10.0);
  Result.Im := R.Im / Ln(10.0);
end;

function CExp(const A: TComplex): TComplex;
var
  L: Double;
begin
  { FPC Math.Exp raises on overflow; CPython returns inf components
    then flags ERANGE -> OverflowError. Guard at ln(DBL_MAX). }
  if IsFiniteD(A.Re) and (A.Re > 709.782712893384) then
    raise ECMathError.Create('math range error');
  if A.Re > CM_LOG_LARGE_DOUBLE then
  begin
    L := Exp(A.Re - 1.0);
    Result.Re := L * Cos(A.Im) * Exp(1.0);
    Result.Im := L * Sin(A.Im) * Exp(1.0);
  end
  else
  begin
    L := Exp(A.Re);
    Result.Re := L * Cos(A.Im);
    Result.Im := L * Sin(A.Im);
  end;
  CheckRange(Result);
end;

function CSinh(const A: TComplex): TComplex;
var
  XM1: Double;
begin
  if IsFiniteD(A.Re) and (Abs(A.Re) > 710.782712893384) then
    raise ECMathError.Create('math range error');
  if Abs(A.Re) > CM_LOG_LARGE_DOUBLE then
  begin
    XM1 := A.Re - CopysignD(1.0, A.Re);
    Result.Re := Cos(A.Im) * Sinh(XM1) * Exp(1.0);
    Result.Im := Sin(A.Im) * Cosh(XM1) * Exp(1.0);
  end
  else
  begin
    Result.Re := Cos(A.Im) * Sinh(A.Re);
    Result.Im := Sin(A.Im) * Cosh(A.Re);
  end;
  CheckRange(Result);
end;

function CCosh(const A: TComplex): TComplex;
var
  XM1: Double;
begin
  if IsFiniteD(A.Re) and (Abs(A.Re) > 710.782712893384) then
    raise ECMathError.Create('math range error');
  if Abs(A.Re) > CM_LOG_LARGE_DOUBLE then
  begin
    XM1 := A.Re - CopysignD(1.0, A.Re);
    Result.Re := Cos(A.Im) * Cosh(XM1) * Exp(1.0);
    Result.Im := Sin(A.Im) * Sinh(XM1) * Exp(1.0);
  end
  else
  begin
    Result.Re := Cos(A.Im) * Cosh(A.Re);
    Result.Im := Sin(A.Im) * Sinh(A.Re);
  end;
  CheckRange(Result);
end;

function CTanh(const A: TComplex): TComplex;
var
  Tx, Ty, Cx, Txty, Denom, Ay: Double;
begin
  if A.Re < 0.0 then
  begin
    Result := CNeg(CTanh(CNeg(A)));
    Exit;
  end;
  Ay := Abs(A.Im);
  if (A.Re > CM_SQRT_LARGE_DOUBLE) or (Ay > CM_SQRT_LARGE_DOUBLE) then
  begin
    Denom := Hypot(A.Re / 2.0, A.Im / 2.0);
    Result.Re := A.Re / 4.0 / Denom / Denom;
    Result.Im := -CopysignD(Pi / 2.0, -A.Im);
  end
  else
  begin
    Tx := Tanh(A.Re);
    Ty := Tan(A.Im);
    Cx := 1.0 / Cosh(A.Re);
    Txty := Tx * Ty;
    Denom := 1.0 + Txty * Txty;
    Result.Re := Tx * (1.0 + Ty * Ty) / Denom;
    Result.Im := ((Ty / Denom) * Cx) * Cx;
  end;
end;

function CSin(const A: TComplex): TComplex;
var
  S: TComplex;
begin
  S.Re := -A.Im;
  S.Im := A.Re;
  S := CSinh(S);
  Result.Re := S.Im;
  Result.Im := -S.Re;
end;

function CCos(const A: TComplex): TComplex;
var
  S: TComplex;
begin
  S.Re := -A.Im;
  S.Im := A.Re;
  Result := CCosh(S);
end;

function CTan(const A: TComplex): TComplex;
var
  S: TComplex;
begin
  S.Re := -A.Im;
  S.Im := A.Re;
  S := CTanh(S);
  Result.Re := S.Im;
  Result.Im := -S.Re;
end;

function RealArcSinh(X: Double): Double;
begin
  if X < 0 then
    Result := -RealArcSinh(-X)
  else if X > 1.0E154 then
    Result := Ln(X) + Ln(2.0)
  else
    Result := Ln(X + Sqrt(X * X + 1.0));
end;

function CAsinh(const A: TComplex): TComplex;
var
  S1, S2: TComplex;
begin
  if (Abs(A.Re) > CM_LARGE_DOUBLE) or (Abs(A.Im) > CM_LARGE_DOUBLE) then
  begin
    if A.Im >= 0.0 then
      Result.Re := CopysignD(Ln(Hypot(A.Re / 2.0, A.Im / 2.0)) + 2.0 * Ln(2.0), A.Re)
    else
      Result.Re := -CopysignD(Ln(Hypot(A.Re / 2.0, A.Im / 2.0)) + 2.0 * Ln(2.0), -A.Re);
    Result.Im := ArcTan2(A.Im, Abs(A.Re));
    Exit;
  end;
  S1.Re := 1.0 + A.Im;
  S1.Im := -A.Re;
  S1 := CSqrt(S1);
  S2.Re := 1.0 - A.Im;
  S2.Im := A.Re;
  S2 := CSqrt(S2);
  Result.Re := RealArcSinh(S1.Re * S2.Im - S2.Re * S1.Im);
  Result.Im := ArcTan2(A.Im, S1.Re * S2.Re - S1.Im * S2.Im);
end;

function CAsin(const A: TComplex): TComplex;
var
  S: TComplex;
begin
  S.Re := -A.Im;
  S.Im := A.Re;
  S := CAsinh(S);
  Result.Re := S.Im;
  Result.Im := -S.Re;
end;

function CAcos(const A: TComplex): TComplex;
var
  S1, S2: TComplex;
begin
  if (Abs(A.Re) > CM_LARGE_DOUBLE) or (Abs(A.Im) > CM_LARGE_DOUBLE) then
  begin
    Result.Re := ArcTan2(Abs(A.Im), A.Re);
    if A.Re < 0.0 then
      Result.Im := -CopysignD(Ln(Hypot(A.Re / 2.0, A.Im / 2.0)) + 2.0 * Ln(2.0), A.Im)
    else
      Result.Im := CopysignD(Ln(Hypot(A.Re / 2.0, A.Im / 2.0)) + 2.0 * Ln(2.0), -A.Im);
    Exit;
  end;
  S1.Re := 1.0 - A.Re;
  S1.Im := -A.Im;
  S1 := CSqrt(S1);
  S2.Re := 1.0 + A.Re;
  S2.Im := A.Im;
  S2 := CSqrt(S2);
  Result.Re := 2.0 * ArcTan2(S1.Re, S2.Re);
  Result.Im := RealArcSinh(S2.Re * S1.Im - S2.Im * S1.Re);
end;

function CAtanh(const A: TComplex): TComplex;
var
  Ay, H: Double;
begin
  if A.Re < 0.0 then
  begin
    Result := CNeg(CAtanh(CNeg(A)));
    Exit;
  end;
  Ay := Abs(A.Im);
  if (A.Re > CM_SQRT_LARGE_DOUBLE) or (Ay > CM_SQRT_LARGE_DOUBLE) then
  begin
    H := Hypot(A.Re / 2.0, A.Im / 2.0);
    Result.Re := A.Re / 4.0 / H / H;
    Result.Im := -CopysignD(Pi / 2.0, -A.Im);
  end
  else if (A.Re = 1.0) and (Ay < CM_SQRT_DBL_MIN) then
  begin
    if Ay = 0.0 then
      raise ECMathError.Create('math domain error');
    Result.Re := -Ln(Sqrt(Ay) / Sqrt(Hypot(Ay, 2.0)));
    Result.Im := CopysignD(ArcTan2(2.0, -Ay) / 2.0, A.Im);
  end
  else
  begin
    Result.Re := MathX.Log1p(4.0 * A.Re /
      ((1.0 - A.Re) * (1.0 - A.Re) + Ay * Ay)) / 4.0;
    Result.Im := -ArcTan2(-2.0 * A.Im,
      (1.0 - A.Re) * (1.0 + A.Re) - Ay * Ay) / 2.0;
  end;
end;

function CAtan(const A: TComplex): TComplex;
var
  S: TComplex;
begin
  S.Re := -A.Im;
  S.Im := A.Re;
  S := CAtanh(S);
  Result.Re := S.Im;
  Result.Im := -S.Re;
end;

function CAcosh(const A: TComplex): TComplex;
var
  S1, S2: TComplex;
begin
  if (Abs(A.Re) > CM_LARGE_DOUBLE) or (Abs(A.Im) > CM_LARGE_DOUBLE) then
  begin
    Result.Re := Ln(Hypot(A.Re / 2.0, A.Im / 2.0)) + 2.0 * Ln(2.0);
    Result.Im := ArcTan2(A.Im, A.Re);
    Exit;
  end;
  S1.Re := A.Re - 1.0;
  S1.Im := A.Im;
  S1 := CSqrt(S1);
  S2.Re := A.Re + 1.0;
  S2.Im := A.Im;
  S2 := CSqrt(S2);
  Result.Re := RealArcSinh(S1.Re * S2.Re + S1.Im * S2.Im);
  Result.Im := 2.0 * ArcTan2(S1.Im, S2.Re);
end;

function CIsClose(const A, B: TComplex; RelTol: Double; AbsTol: Double): Boolean;
var
  Diff, Scale: Double;
begin
  Diff := CAbs(CSub(A, B));
  Scale := RelTol * Max(CAbs(A), CAbs(B));
  if AbsTol > Scale then
    Scale := AbsTol;
  Result := Diff <= Scale;
end;

function CIsNan(const A: TComplex): Boolean;
begin
  Result := IsNaN(A.Re) or IsNaN(A.Im);
end;

function CIsInf(const A: TComplex): Boolean;
begin
  Result := IsInfinite(A.Re) or IsInfinite(A.Im);
end;

function CIsFinite(const A: TComplex): Boolean;
begin
  Result := IsFiniteD(A.Re) and IsFiniteD(A.Im);
end;

end.
