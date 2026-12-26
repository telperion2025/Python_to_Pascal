unit CMath;

{ CMath - Free Pascal port of Python's cmath module.

  Transliterated from CPython 3.12 Modules/cmathmodule.c (3.12
  branch tip, matching CPython 3.12.13), together with the pieces of
  Objects/complexobject.c it relies on (_Py_c_quot, _Py_c_abs, and
  the complex arithmetic the module's callers use) and the
  _Py_log1p zero workaround from Modules/_math.h. All of the
  module's functions and constants are ported, including the 7x7
  special-value tables for infinities and NaNs, the errno protocol
  (EDOM -> ValueError 'math domain error', ERANGE -> OverflowError
  'math range error'), branch cuts with signed zeros, and the
  overflow-avoiding large-argument branches.

  The C code calls the platform libm. This unit carries its own
  libm in fdlibm.inc: exp, log, log1p, expm1, atan, hypot, sin,
  cos and tan (with full argument reduction) are transliterated
  from fdlibm (FreeBSD msun), and atan2, sinh, cosh, tanh and asinh
  follow the fdlibm algorithms on top of them. Results are then
  the same on every platform; FPC's own Sin/Cos return huge
  arguments unreduced. Finite results can differ from CPython on
  glibc in the last bit or so; the tests accept the tolerance
  CPython's own test_cmath uses (rel_err 2e-15, abs_err 5e-323,
  zero signs exact). glibc's atan2 sets errno = ERANGE when its
  result underflows to zero, which makes phase() raise
  OverflowError; that side effect is reproduced in c_atan2.

  Documented FPC adaptations:
    - Complex numbers are TComplex records (Re, Im); functions are
      C-prefixed (cmath.sqrt -> CSqrt, z.conjugate() -> CConj).
      cmath.log(z, base) is the CLog overload with two arguments.
    - Exceptions: ECMathError is the common base (kept from the
      first version of this unit). ECMathValueError is CPython's
      ValueError, ECMathOverflowError its OverflowError, and
      ECMathZeroDivisionError its ZeroDivisionError (CDiv only).
      The TypeError paths for non-numeric arguments are
      unreachable through the Pascal types.
    - Constants: CMathPi, CMathE, CMathTau, CMathInf, CMathNan,
      CMathInfJ and CMathNanJ stand for cmath.pi .. cmath.nanj.
    - Complex arithmetic helpers (ComplexFrom, CAdd, CSub, CMul,
      CDiv, CNeg, CConj, CAbs) mirror Python's complex type: CDiv is
      _Py_c_quot and raises 'complex division by zero', CAbs is
      abs(z) and raises OverflowError 'absolute value too large'.
    - Every public routine masks FPU exceptions while it runs and
      restores the caller's mask, because FPC traps invalid
      operations (NaN comparisons) and overflow by default.
    - NaN results are not distinguished by sign or payload. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Math;

type
  ECMathError = class(EArgumentException);
  ECMathValueError = class(ECMathError);
  ECMathOverflowError = class(ECMathError);
  ECMathZeroDivisionError = class(ECMathError);

  TComplex = record
    Re, Im: Double;
  end;

  TPolar = record
    R, Theta: Double;
  end;

const
  CMathPi: Double = 3.141592653589793238462643383279502884;
  CMathE: Double = 2.718281828459045235360287471352662498;
  CMathTau: Double = 6.283185307179586476925286766559005768;

function CMathInf: Double;
function CMathNan: Double;
function CMathInfJ: TComplex;
function CMathNanJ: TComplex;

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
function CLog(const A: TComplex): TComplex; overload;
function CLog(const A, Base: TComplex): TComplex; overload;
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
  { the error codes of C: a wrong argument and a result out of range }
  EOK = 0;
  EDOM = 1;
  ERANGE = 2;

  M_LN2 = 0.6931471805599453094;
  M_LN10 = 2.302585092994045684;
  DBL_MIN = 2.2250738585072014E-308;
  DBL_MANT_DIG = 53;
  { powers of two that keep the square root of very small numbers exact; the
    scale is odd, as the square root of its double is needed }
  CM_SCALE_UP = 2 * (DBL_MANT_DIG div 2) + 1;
  CM_SCALE_DOWN = -((CM_SCALE_UP + 1) div 2);
  { what is missing from the Double nearest to pi }
  PI_LO = 1.2246467991473531772E-16;
  SIGN_MASK = QWord($8000000000000000);
  PiD: Double = 3.141592653589793238462643383279502884;

  { special_type codes }
  ST_NINF = 0;
  ST_NEG = 1;
  ST_NZERO = 2;
  ST_PZERO = 3;
  ST_POS = 4;
  ST_PINF = 5;
  ST_NAN = 6;

type
  { a table for each function: the row stands for the real part, the column
    for the imaginary part }
  TSpecialTable = array[0..6, 0..6] of TComplex;

var
  { above these limits a square or the exponential function would overflow }
  CM_LARGE_DOUBLE, CM_SQRT_LARGE_DOUBLE, CM_LOG_LARGE_DOUBLE,
  CM_SQRT_DBL_MIN: Double;
  INF, NAN_: Double;
  AcosSpecial, AcoshSpecial, AsinhSpecial, AtanhSpecial, CoshSpecial,
  ExpSpecial, LogSpecial, SinhSpecial, SqrtSpecial, TanhSpecial,
  RectSpecial: TSpecialTable;

{ ---- IEEE helpers (bit level, so they never compare NaNs) ---------- }

function Bits(X: Double): UInt64;
begin
  { the same 64 bits, read as a whole number }
  Move(X, Result, SizeOf(Result));
end;

function FromBits(B: UInt64): Double;
begin
  Move(B, Result, SizeOf(Result));
end;

function SignBit(X: Double): Boolean;
begin
  Result := (Bits(X) shr 63) = 1;
end;

function IsNanD(X: Double): Boolean;
begin
  { all exponent bits are set, and the fraction is not 0 }
  Result := (Bits(X) and $7FFFFFFFFFFFFFFF) > $7FF0000000000000;
end;

function IsInfD(X: Double): Boolean;
begin
  { all exponent bits are set, and the fraction is 0 }
  Result := (Bits(X) and $7FFFFFFFFFFFFFFF) = $7FF0000000000000;
end;

function IsFiniteD(X: Double): Boolean;
begin
  Result := (Bits(X) and $7FF0000000000000) <> $7FF0000000000000;
end;

function Fabs(X: Double): Double;
begin
  Result := FromBits(Bits(X) and $7FFFFFFFFFFFFFFF);
end;

{ Unary minus that always flips the sign bit (C -x). }
function Neg(X: Double): Double;
begin
  Result := FromBits(Bits(X) xor SIGN_MASK);
end;

function Copysign(X, Y: Double): Double;
begin
  Result := FromBits((Bits(X) and $7FFFFFFFFFFFFFFF) or
    (Bits(Y) and SIGN_MASK));
end;

function Cx(Re, Im: Double): TComplex;
begin
  Result.Re := Re;
  Result.Im := Im;
end;

{$I fdlibm.inc}

{ ---- C99 libm entry points over fdlibm ----------------------------- }

function CLibAtan2(Y, X: Double): Double;
var
  M, K: Integer;
  Z: Double;
begin
  { a NaN makes the result a NaN }
  if IsNanD(X) or IsNanD(Y) then
    Exit(X + Y);
  if Bits(X) = Bits(Double(1.0)) then
    Exit(FdAtan(Y));
  { bit 0 is the sign of Y, bit 1 the sign of X; they give the quadrant }
  M := Ord(SignBit(Y)) or (Ord(SignBit(X)) shl 1);
  { on the axis of X: 0 or pi, with the sign of Y }
  if Y = 0.0 then
  begin
    case M of
      0, 1: Exit(Y);
      2: Exit(PiD + PI_LO);
    else
      Exit(-PiD - PI_LO);
    end;
  end;
  { on the axis of Y: half of pi }
  if X = 0.0 then
  begin
    if SignBit(Y) then
      Exit(-PiD / 2 - PI_LO / 2)
    else
      Exit(PiD / 2 + PI_LO / 2);
  end;
  { with infinite values the angle is a multiple of a quarter of pi }
  if IsInfD(X) then
  begin
    if IsInfD(Y) then
      case M of
        0: Exit(PiD / 4 + PI_LO / 4);
        1: Exit(-PiD / 4 - PI_LO / 4);
        2: Exit(3.0 * PiD / 4 + 3.0 * PI_LO / 4);
      else
        Exit(-3.0 * PiD / 4 - 3.0 * PI_LO / 4);
      end
    else
      case M of
        0: Exit(0.0);
        1: Exit(Neg(0.0));
        2: Exit(PiD + PI_LO);
      else
        Exit(-PiD - PI_LO);
      end;
  end;
  if IsInfD(Y) then
  begin
    if SignBit(Y) then
      Exit(-PiD / 2 - PI_LO / 2)
    else
      Exit(PiD / 2 + PI_LO / 2);
  end;
  { the difference of the exponents: is Y / X very large or very small? }
  K := Integer((Bits(Y) shr 52) and $7FF) - Integer((Bits(X) shr 52) and $7FF);
  if K > 60 then
  begin
    { so steep that the angle is half of pi }
    Z := PiD / 2 + 0.5 * PI_LO;
    M := M and 1;
  end
  else if SignBit(X) and (K < -60) then
    { so flat that the quotient could underflow }
    Z := 0.0
  else
    Z := FdAtan(Fabs(Y / X));
  { move the angle into the right quadrant }
  case M of
    0: Result := Z;
    1: Result := Neg(Z);
    2: Result := PiD - (Z - PI_LO);
  else
    Result := (Z - PI_LO) - PiD;
  end;
end;

function CLibHypot(X, Y: Double): Double;
begin
  Result := FdHypot(X, Y);
end;

function CLibExpm1(X: Double): Double;
begin
  Result := FdExpm1(X);
end;

function CLibLog1p(X: Double): Double;
begin
  Result := FdLog1p(X);
end;

{ _Py_log1p: log1p with the zero sign kept. }
function m_log1p(X: Double): Double;
begin
  { the C library may lose the sign of -0.0 }
  if X = 0.0 then
    Result := X
  else
    Result := CLibLog1p(X);
end;

function CLibLog(X: Double): Double;
begin
  Result := FdLog(X);
end;

function CLibExp(X: Double): Double;
begin
  Result := FdExp(X);
end;

function CLibSin(X: Double): Double;
begin
  Result := FdSin(X);
end;

function CLibCos(X: Double): Double;
begin
  Result := FdCos(X);
end;

function CLibTan(X: Double): Double;
begin
  Result := FdTan(X);
end;

function CLibSinh(X: Double): Double;
var
  H, T, W, AX: Double;
begin
  if not IsFiniteD(X) then
    { infinity stays infinity, NaN stays NaN }
    Exit(X + X);
  if SignBit(X) then
    H := -0.5
  else
    H := 0.5;
  AX := Fabs(X);
  { up to 22 the part with the negative exponent still counts }
  if AX < 22.0 then
  begin
    { so small that sinh(x) = x }
    if AX < 3.725290298461914E-9 then
      Exit(X);
    { expm1 stays exact for small arguments }
    T := CLibExpm1(AX);
    if AX < 1.0 then
      Exit(H * (2.0 * T - T * T / (T + 1.0)));
    Exit(H * (T + T / (T + 1.0)));
  end;
  if AX < 709.782712893384 then
    { the negative part is too small to matter }
    Exit(H * CLibExp(AX));
  { exp would overflow, but half of it does not: multiply in two steps }
  if AX <= 710.4758600739439 then
  begin
    W := CLibExp(0.5 * AX);
    T := H * W;
    Exit(T * W);
  end;
  Result := Copysign(INF, X);
end;

function CLibCosh(X: Double): Double;
var
  T, W, AX: Double;
begin
  if IsNanD(X) then
    Exit(X);
  AX := Fabs(X);
  if IsInfD(X) then
    Exit(AX);
  { a formula that stays exact near 0 }
  if AX < 0.5 * M_LN2 then
  begin
    T := CLibExpm1(AX);
    W := 1.0 + T;
    { so small that the result is 1 }
    if AX < 2.7755575615628914E-17 then
      Exit(W);
    Exit(1.0 + (T * T) / (W + W));
  end;
  if AX < 22.0 then
  begin
    T := CLibExp(AX);
    Exit(0.5 * T + 0.5 / T);
  end;
  if AX < 709.782712893384 then
    Exit(0.5 * CLibExp(AX));
  { exp would overflow, but half of it does not }
  if AX <= 710.4758600739439 then
  begin
    W := CLibExp(0.5 * AX);
    T := 0.5 * W;
    Exit(T * W);
  end;
  Result := INF;
end;

function CLibTanh(X: Double): Double;
var
  T, Z, AX: Double;
begin
  if IsNanD(X) then
    Exit(X);
  if IsInfD(X) then
    Exit(Copysign(1.0, X));
  AX := Fabs(X);
  if AX < 22.0 then
  begin
    { so small that tanh(x) = x }
    if AX < 2.7755575615628914E-17 then
      Exit(X);
    if AX >= 1.0 then
    begin
      T := CLibExpm1(2.0 * AX);
      Z := 1.0 - 2.0 / (T + 2.0);
    end
    else
    begin
      { a formula without loss of digits for small arguments }
      T := CLibExpm1(-2.0 * AX);
      Z := Neg(T) / (T + 2.0);
    end;
  end
  else
    { from 22 on the result is 1 in double precision }
    Z := 1.0;
  Result := Copysign(Z, X);
end;

function CLibAsinh(X: Double): Double;
var
  AX, T, W: Double;
begin
  if not IsFiniteD(X) then
    Exit(X + X);
  AX := Fabs(X);
  { so small that asinh(x) = x }
  if AX < 3.725290298461914E-9 then
    Exit(X);
  { 2 to the power of 28: the 1 under the root does not matter any more }
  if AX > 268435456.0 then
    W := CLibLog(AX) + M_LN2
  else if AX > 2.0 then
    W := CLibLog(2.0 * AX + 1.0 / (System.Sqrt(X * X + 1.0) + AX))
  else
  begin
    T := X * X;
    { a formula that stays exact near 0 }
    W := CLibLog1p(AX + T / (1.0 + System.Sqrt(1.0 + T)));
  end;
  Result := Copysign(W, X);
end;

{ ---- complexobject.c helpers -------------------------------------- }

{ _Py_c_quot }
function c_quot(const A, B: TComplex; var Err: Integer): TComplex;
var
  AbsBReal, AbsBImag, Ratio, Denom: Double;
begin
  { divide by the larger part first, so that nothing overflows on the way (the
    method of Smith) }
  if SignBit(B.Re) then
    AbsBReal := Neg(B.Re)
  else
    AbsBReal := B.Re;
  if SignBit(B.Im) then
    AbsBImag := Neg(B.Im)
  else
    AbsBImag := B.Im;
  if (not IsNanD(AbsBReal)) and (not IsNanD(AbsBImag)) and
    (AbsBReal >= AbsBImag) then
  begin
    { both parts are 0 }
    if AbsBReal = 0.0 then
    begin
      Err := EDOM;
      Result := Cx(0.0, 0.0);
    end
    else
    begin
      Ratio := B.Im / B.Re;
      Denom := B.Re + B.Im * Ratio;
      Result.Re := (A.Re + A.Im * Ratio) / Denom;
      Result.Im := (A.Im - A.Re * Ratio) / Denom;
    end;
  end
  else if (not IsNanD(AbsBReal)) and (not IsNanD(AbsBImag)) and
    (AbsBImag >= AbsBReal) then
  begin
    Ratio := B.Re / B.Im;
    Denom := B.Re * Ratio + B.Im;
    Result.Re := (A.Re * Ratio + A.Im) / Denom;
    Result.Im := (A.Im * Ratio - A.Re) / Denom;
  end
  else
    { the divisor contains a NaN }
    Result := Cx(NAN_, NAN_);
end;

{ _Py_c_abs }
function c_abs(const Z: TComplex; var Err: Integer): Double;
begin
  if (not IsFiniteD(Z.Re)) or (not IsFiniteD(Z.Im)) then
  begin
    { an infinite part wins, even over a NaN }
    if IsInfD(Z.Re) then
    begin
      Err := EOK;
      Exit(Fabs(Z.Re));
    end;
    if IsInfD(Z.Im) then
    begin
      Err := EOK;
      Exit(Fabs(Z.Im));
    end;
    Exit(NAN_);
  end;
  Result := CLibHypot(Z.Re, Z.Im);
  if not IsFiniteD(Result) then
    Err := ERANGE
  else
    Err := EOK;
end;

function c_neg(const Z: TComplex): TComplex;
begin
  Result := Cx(Neg(Z.Re), Neg(Z.Im));
end;

{ ---- special values ----------------------------------------------- }

function special_type(D: Double): Integer;
begin
  if IsFiniteD(D) then
  begin
    { a normal number }
    if D <> 0.0 then
    begin
      if not SignBit(D) then
        Exit(ST_POS)
      else
        Exit(ST_NEG);
    end
    else
    begin
      if not SignBit(D) then
        Exit(ST_PZERO)
      else
        Exit(ST_NZERO);
    end;
  end;
  if IsNanD(D) then
    Exit(ST_NAN);
  if not SignBit(D) then
    Result := ST_PINF
  else
    Result := ST_NINF;
end;

function SpecialValue(const Z: TComplex; const Table: TSpecialTable;
  var Err: Integer; out R: TComplex): Boolean;
begin
  { only values with infinity or NaN are looked up }
  Result := (not IsFiniteD(Z.Re)) or (not IsFiniteD(Z.Im));
  if Result then
  begin
    Err := EOK;
    R := Table[special_type(Z.Re), special_type(Z.Im)];
  end;
end;

{ ---- the c_* / cmath_*_impl functions ------------------------------ }

function cmath_sqrt_impl(const Z: TComplex; var Err: Integer): TComplex; forward;
function cmath_asinh_impl(const Z: TComplex; var Err: Integer): TComplex; forward;
function cmath_atanh_impl(const Z: TComplex; var Err: Integer): TComplex; forward;
function cmath_cosh_impl(const Z: TComplex; var Err: Integer): TComplex; forward;
function cmath_sinh_impl(const Z: TComplex; var Err: Integer): TComplex; forward;
function cmath_tanh_impl(const Z: TComplex; var Err: Integer): TComplex; forward;

function cmath_acos_impl(const Z: TComplex; var Err: Integer): TComplex;
var
  S1, S2, R: TComplex;
begin
  if SpecialValue(Z, AcosSpecial, Err, R) then
    Exit(R);
  { too large for the square: halve the parts and add the logarithm of the
    factor }
  if (Fabs(Z.Re) > CM_LARGE_DOUBLE) or (Fabs(Z.Im) > CM_LARGE_DOUBLE) then
  begin
    R.Re := CLibAtan2(Fabs(Z.Im), Z.Re);
    if Z.Re < 0.0 then
      R.Im := Neg(Copysign(CLibLog(CLibHypot(Z.Re / 2.0, Z.Im / 2.0)) +
        M_LN2 * 2.0, Z.Im))
    else
      R.Im := Copysign(CLibLog(CLibHypot(Z.Re / 2.0, Z.Im / 2.0)) +
        M_LN2 * 2.0, Neg(Z.Im));
  end
  else
  begin
    { the formula of Kahan with the roots of 1 - z and 1 + z, which keeps the
      signs at the branch cuts }
    S1.Re := 1.0 - Z.Re;
    S1.Im := Neg(Z.Im);
    S1 := cmath_sqrt_impl(S1, Err);
    S2.Re := 1.0 + Z.Re;
    S2.Im := Z.Im;
    S2 := cmath_sqrt_impl(S2, Err);
    R.Re := 2.0 * CLibAtan2(S1.Re, S2.Re);
    R.Im := CLibAsinh(S2.Re * S1.Im - S2.Im * S1.Re);
  end;
  { the roots may have set it, but there is no error }
  Err := EOK;
  Result := R;
end;

function cmath_acosh_impl(const Z: TComplex; var Err: Integer): TComplex;
var
  S1, S2, R: TComplex;
begin
  if SpecialValue(Z, AcoshSpecial, Err, R) then
    Exit(R);
  if (Fabs(Z.Re) > CM_LARGE_DOUBLE) or (Fabs(Z.Im) > CM_LARGE_DOUBLE) then
  begin
    { too large for the square: halve the parts and add the logarithm of the
      factor }
    R.Re := CLibLog(CLibHypot(Z.Re / 2.0, Z.Im / 2.0)) + M_LN2 * 2.0;
    R.Im := CLibAtan2(Z.Im, Z.Re);
  end
  else
  begin
    { the roots of z - 1 and z + 1 }
    S1.Re := Z.Re - 1.0;
    S1.Im := Z.Im;
    S1 := cmath_sqrt_impl(S1, Err);
    S2.Re := Z.Re + 1.0;
    S2.Im := Z.Im;
    S2 := cmath_sqrt_impl(S2, Err);
    R.Re := CLibAsinh(S1.Re * S2.Re + S1.Im * S2.Im);
    R.Im := 2.0 * CLibAtan2(S1.Im, S2.Re);
  end;
  Err := EOK;
  Result := R;
end;

function cmath_asin_impl(const Z: TComplex; var Err: Integer): TComplex;
var
  S: TComplex;
begin
  { asin(z) = -i asinh(iz) }
  S.Re := Neg(Z.Im);
  S.Im := Z.Re;
  S := cmath_asinh_impl(S, Err);
  Result.Re := S.Im;
  Result.Im := Neg(S.Re);
end;

function cmath_asinh_impl(const Z: TComplex; var Err: Integer): TComplex;
var
  S1, S2, R: TComplex;
begin
  if SpecialValue(Z, AsinhSpecial, Err, R) then
    Exit(R);
  if (Fabs(Z.Re) > CM_LARGE_DOUBLE) or (Fabs(Z.Im) > CM_LARGE_DOUBLE) then
  begin
    { the sign goes through copysign so that -0.0 comes out right }
    if Z.Im >= 0.0 then
      R.Re := Copysign(CLibLog(CLibHypot(Z.Re / 2.0, Z.Im / 2.0)) +
        M_LN2 * 2.0, Z.Re)
    else
      R.Re := Neg(Copysign(CLibLog(CLibHypot(Z.Re / 2.0, Z.Im / 2.0)) +
        M_LN2 * 2.0, Neg(Z.Re)));
    R.Im := CLibAtan2(Z.Im, Fabs(Z.Re));
  end
  else
  begin
    { the roots of 1 - iz and 1 + iz }
    S1.Re := 1.0 + Z.Im;
    S1.Im := Neg(Z.Re);
    S1 := cmath_sqrt_impl(S1, Err);
    S2.Re := 1.0 - Z.Im;
    S2.Im := Z.Re;
    S2 := cmath_sqrt_impl(S2, Err);
    R.Re := CLibAsinh(S1.Re * S2.Im - S2.Re * S1.Im);
    R.Im := CLibAtan2(Z.Im, S1.Re * S2.Re - S1.Im * S2.Im);
  end;
  Err := EOK;
  Result := R;
end;

function cmath_atan_impl(const Z: TComplex; var Err: Integer): TComplex;
var
  S: TComplex;
begin
  { atan(z) = -i atanh(iz) }
  S.Re := Neg(Z.Im);
  S.Im := Z.Re;
  S := cmath_atanh_impl(S, Err);
  Result.Re := S.Im;
  Result.Im := Neg(S.Re);
end;

{ c_atan2: atan2 with C99 special values, for phase/polar. The
  final atan2 call goes through the C library, and glibc's atan2
  wrapper sets errno = ERANGE when the result underflows to zero
  (y nonzero, x finite); CPython's phase() then raises OverflowError
  'math range error'. That errno side effect is reproduced here. }
function c_atan2(const Z: TComplex; var Err: Integer): Double;
begin
  if IsNanD(Z.Re) or IsNanD(Z.Im) then
    Exit(NAN_);
  if IsInfD(Z.Im) then
  begin
    if IsInfD(Z.Re) then
    begin
      { both infinite: the diagonal of a quadrant }
      if not SignBit(Z.Re) then
        Exit(Copysign(0.25 * PiD, Z.Im))
      else
        Exit(Copysign(0.75 * PiD, Z.Im));
    end;
    Exit(Copysign(0.5 * PiD, Z.Im));
  end;
  { on the axis of the real part: 0 or pi }
  if IsInfD(Z.Re) or (Z.Im = 0.0) then
  begin
    if not SignBit(Z.Re) then
      Exit(Copysign(0.0, Z.Im))
    else
      Exit(Copysign(PiD, Z.Im));
  end;
  Result := CLibAtan2(Z.Im, Z.Re);
  if (Result = 0.0) and (Z.Im <> 0.0) and IsFiniteD(Z.Re) then
    Err := ERANGE;
end;

function cmath_atanh_impl(const Z: TComplex; var Err: Integer): TComplex;
var
  R: TComplex;
  AY, H: Double;
begin
  if SpecialValue(Z, AtanhSpecial, Err, R) then
    Exit(R);
  { Reduce to case where z.real >= 0., using atanh(z) = -atanh(-z). }
  if Z.Re < 0.0 then
    Exit(c_neg(cmath_atanh_impl(c_neg(Z), Err)));
  AY := Fabs(Z.Im);
  { far out the real part gets close to 0 and the imaginary part to half of pi
    }
  if (Z.Re > CM_SQRT_LARGE_DOUBLE) or (AY > CM_SQRT_LARGE_DOUBLE) then
  begin
    H := CLibHypot(Z.Re / 2.0, Z.Im / 2.0);
    R.Re := Z.Re / 4.0 / H / H;
    R.Im := Neg(Copysign(PiD / 2.0, Neg(Z.Im)));
    Err := EOK;
  end
  { very near to the pole at 1 }
  else if (Z.Re = 1.0) and (AY < CM_SQRT_DBL_MIN) then
  begin
    { at the pole itself }
    if AY = 0.0 then
    begin
      R.Re := INF;
      R.Im := Z.Im;
      Err := EDOM;
    end
    else
    begin
      R.Re := Neg(CLibLog(System.Sqrt(AY) / System.Sqrt(CLibHypot(AY, 2.0))));
      R.Im := Copysign(CLibAtan2(2.0, Neg(AY)) / 2, Z.Im);
      Err := EOK;
    end;
  end
  else
  begin
    { the general formula }
    R.Re := m_log1p(4.0 * Z.Re / ((1 - Z.Re) * (1 - Z.Re) + AY * AY)) / 4.0;
    R.Im := Neg(CLibAtan2(-2.0 * Z.Im, (1 - Z.Re) * (1 + Z.Re) - AY * AY) / 2.0);
    Err := EOK;
  end;
  Result := R;
end;

function cmath_cos_impl(const Z: TComplex; var Err: Integer): TComplex;
var
  R: TComplex;
begin
  { cos(z) = cosh(iz) }
  R.Re := Neg(Z.Im);
  R.Im := Z.Re;
  Result := cmath_cosh_impl(R, Err);
end;

function cmath_cosh_impl(const Z: TComplex; var Err: Integer): TComplex;
var
  R: TComplex;
  XMinusOne: Double;
begin
  if (not IsFiniteD(Z.Re)) or (not IsFiniteD(Z.Im)) then
  begin
    { infinite real part: cosine and sine of the imaginary part only give the
      signs }
    if IsInfD(Z.Re) and IsFiniteD(Z.Im) and (Z.Im <> 0.0) then
    begin
      if Z.Re > 0 then
      begin
        R.Re := Copysign(INF, CLibCos(Z.Im));
        R.Im := Copysign(INF, CLibSin(Z.Im));
      end
      else
      begin
        R.Re := Copysign(INF, CLibCos(Z.Im));
        R.Im := Neg(Copysign(INF, CLibSin(Z.Im)));
      end;
    end
    else
      R := CoshSpecial[special_type(Z.Re), special_type(Z.Im)];
    { an angle that is infinite has no cosine }
    if IsInfD(Z.Im) and not IsNanD(Z.Re) then
      Err := EDOM
    else
      Err := EOK;
    Exit(R);
  end;
  { cosh would overflow although the product may still fit: take a factor e
    out }
  if Fabs(Z.Re) > CM_LOG_LARGE_DOUBLE then
  begin
    XMinusOne := Z.Re - Copysign(1.0, Z.Re);
    R.Re := CLibCos(Z.Im) * CLibCosh(XMinusOne) * CMathE;
    R.Im := CLibSin(Z.Im) * CLibSinh(XMinusOne) * CMathE;
  end
  else
  begin
    R.Re := CLibCos(Z.Im) * CLibCosh(Z.Re);
    R.Im := CLibSin(Z.Im) * CLibSinh(Z.Re);
  end;
  { now it is really too large }
  if IsInfD(R.Re) or IsInfD(R.Im) then
    Err := ERANGE
  else
    Err := EOK;
  Result := R;
end;

function cmath_exp_impl(const Z: TComplex; var Err: Integer): TComplex;
var
  R: TComplex;
  L: Double;
begin
  if (not IsFiniteD(Z.Re)) or (not IsFiniteD(Z.Im)) then
  begin
    if IsInfD(Z.Re) and IsFiniteD(Z.Im) and (Z.Im <> 0.0) then
    begin
      { exp of infinity is infinity, exp of -infinity is 0 }
      if Z.Re > 0 then
      begin
        R.Re := Copysign(INF, CLibCos(Z.Im));
        R.Im := Copysign(INF, CLibSin(Z.Im));
      end
      else
      begin
        R.Re := Copysign(0.0, CLibCos(Z.Im));
        R.Im := Copysign(0.0, CLibSin(Z.Im));
      end;
    end
    else
      R := ExpSpecial[special_type(Z.Re), special_type(Z.Im)];
    { an infinite angle only matters when the result is not 0 }
    if IsInfD(Z.Im) and (IsFiniteD(Z.Re) or
      (IsInfD(Z.Re) and (Z.Re > 0))) then
      Err := EDOM
    else
      Err := EOK;
    Exit(R);
  end;
  { take a factor e out, so that only results that are too large overflow }
  if Z.Re > CM_LOG_LARGE_DOUBLE then
  begin
    L := CLibExp(Z.Re - 1.0);
    R.Re := L * CLibCos(Z.Im) * CMathE;
    R.Im := L * CLibSin(Z.Im) * CMathE;
  end
  else
  begin
    L := CLibExp(Z.Re);
    R.Re := L * CLibCos(Z.Im);
    R.Im := L * CLibSin(Z.Im);
  end;
  if IsInfD(R.Re) or IsInfD(R.Im) then
    Err := ERANGE
  else
    Err := EOK;
  Result := R;
end;

function c_log(const Z: TComplex; var Err: Integer): TComplex;
var
  R: TComplex;
  AX, AY, AM, AN, H: Double;
begin
  if SpecialValue(Z, LogSpecial, Err, R) then
    Exit(R);
  AX := Fabs(Z.Re);
  AY := Fabs(Z.Im);
  { halve the parts, so that hypot does not overflow }
  if (AX > CM_LARGE_DOUBLE) or (AY > CM_LARGE_DOUBLE) then
    R.Re := CLibLog(CLibHypot(AX / 2.0, AY / 2.0)) + M_LN2
  else if (AX < DBL_MIN) and (AY < DBL_MIN) then
  begin
    if (AX > 0.0) or (AY > 0.0) then
      { catch cases where hypot(ax, ay) is subnormal }
      { scale up, so that no digits are lost }
      R.Re := CLibLog(CLibHypot(Ldexp(AX, DBL_MANT_DIG),
        Ldexp(AY, DBL_MANT_DIG))) - DBL_MANT_DIG * M_LN2
    else
    begin
      { log(+/-0. +/- 0i) }
      R.Re := Neg(INF);
      R.Im := CLibAtan2(Z.Im, Z.Re);
      Err := EDOM;
      Exit(R);
    end;
  end
  else
  begin
    H := CLibHypot(AX, AY);
    { near 1 the logarithm loses digits; use log1p with (h - 1)(h + 1) }
    if (0.71 <= H) and (H <= 1.73) then
    begin
      { AM is the larger part, AN the smaller }
      if AX > AY then
      begin
        AM := AX;
        AN := AY;
      end
      else
      begin
        AM := AY;
        AN := AX;
      end;
      R.Re := m_log1p((AM - 1) * (AM + 1) + AN * AN) / 2.0;
    end
    else
      R.Re := CLibLog(H);
  end;
  R.Im := CLibAtan2(Z.Im, Z.Re);
  Err := EOK;
  Result := R;
end;

function cmath_log10_impl(const Z: TComplex; var Err: Integer): TComplex;
begin
  Result := c_log(Z, Err);
  { the logarithm to the base 10 }
  Result.Re := Result.Re / M_LN10;
  Result.Im := Result.Im / M_LN10;
end;

function cmath_sin_impl(const Z: TComplex; var Err: Integer): TComplex;
var
  S: TComplex;
begin
  { sin(z) = -i sin(iz) }
  S.Re := Neg(Z.Im);
  S.Im := Z.Re;
  S := cmath_sinh_impl(S, Err);
  Result.Re := S.Im;
  Result.Im := Neg(S.Re);
end;

function cmath_sinh_impl(const Z: TComplex; var Err: Integer): TComplex;
var
  R: TComplex;
  XMinusOne: Double;
begin
  if (not IsFiniteD(Z.Re)) or (not IsFiniteD(Z.Im)) then
  begin
    if IsInfD(Z.Re) and IsFiniteD(Z.Im) and (Z.Im <> 0.0) then
    begin
      if Z.Re > 0 then
      begin
        R.Re := Copysign(INF, CLibCos(Z.Im));
        R.Im := Copysign(INF, CLibSin(Z.Im));
      end
      else
      begin
        R.Re := Neg(Copysign(INF, CLibCos(Z.Im)));
        R.Im := Copysign(INF, CLibSin(Z.Im));
      end;
    end
    else
      R := SinhSpecial[special_type(Z.Re), special_type(Z.Im)];
    if IsInfD(Z.Im) and not IsNanD(Z.Re) then
      Err := EDOM
    else
      Err := EOK;
    Exit(R);
  end;
  { take a factor e out, as in cosh }
  if Fabs(Z.Re) > CM_LOG_LARGE_DOUBLE then
  begin
    XMinusOne := Z.Re - Copysign(1.0, Z.Re);
    R.Re := CLibCos(Z.Im) * CLibSinh(XMinusOne) * CMathE;
    R.Im := CLibSin(Z.Im) * CLibCosh(XMinusOne) * CMathE;
  end
  else
  begin
    R.Re := CLibCos(Z.Im) * CLibSinh(Z.Re);
    R.Im := CLibSin(Z.Im) * CLibCosh(Z.Re);
  end;
  if IsInfD(R.Re) or IsInfD(R.Im) then
    Err := ERANGE
  else
    Err := EOK;
  Result := R;
end;

function cmath_sqrt_impl(const Z: TComplex; var Err: Integer): TComplex;
var
  R: TComplex;
  S, D, AX, AY: Double;
begin
  if SpecialValue(Z, SqrtSpecial, Err, R) then
    Exit(R);
  { keep the sign of the imaginary part }
  if (Z.Re = 0.0) and (Z.Im = 0.0) then
  begin
    R.Re := 0.0;
    R.Im := Z.Im;
    Exit(R);
  end;
  AX := Fabs(Z.Re);
  AY := Fabs(Z.Im);
  if (AX < DBL_MIN) and (AY < DBL_MIN) then
  begin
    { here we catch cases where hypot(ax, ay) is subnormal }
    { scale by an even power of two; its root is taken out again below }
    AX := Ldexp(AX, CM_SCALE_UP);
    S := Ldexp(System.Sqrt(AX + CLibHypot(AX, Ldexp(AY, CM_SCALE_UP))),
      CM_SCALE_DOWN);
  end
  else
  begin
    { divide by 8, so that the sum cannot overflow }
    AX := AX / 8.0;
    S := 2.0 * System.Sqrt(AX + CLibHypot(AX, AY / 8.0));
  end;
  { the other part follows from 2 * S * D = AY }
  D := AY / (2.0 * S);
  { the real part of the root is never negative }
  if Z.Re >= 0.0 then
  begin
    R.Re := S;
    R.Im := Copysign(D, Z.Im);
  end
  else
  begin
    R.Re := D;
    R.Im := Copysign(S, Z.Im);
  end;
  Err := EOK;
  Result := R;
end;

function cmath_tan_impl(const Z: TComplex; var Err: Integer): TComplex;
var
  S: TComplex;
begin
  { tan(z) = -i tanh(iz) }
  S.Re := Neg(Z.Im);
  S.Im := Z.Re;
  S := cmath_tanh_impl(S, Err);
  Result.Re := S.Im;
  Result.Im := Neg(S.Re);
end;

function cmath_tanh_impl(const Z: TComplex; var Err: Integer): TComplex;
var
  R: TComplex;
  TX, TY, CX, TXTY, Denom: Double;
begin
  if (not IsFiniteD(Z.Re)) or (not IsFiniteD(Z.Im)) then
  begin
    if IsInfD(Z.Re) and IsFiniteD(Z.Im) and (Z.Im <> 0.0) then
    begin
      { far out the real part is 1 or -1, and the imaginary part a zero with
        the right sign }
      if Z.Re > 0 then
      begin
        R.Re := 1.0;
        R.Im := Copysign(0.0, 2.0 * CLibSin(Z.Im) * CLibCos(Z.Im));
      end
      else
      begin
        R.Re := -1.0;
        R.Im := Copysign(0.0, 2.0 * CLibSin(Z.Im) * CLibCos(Z.Im));
      end;
    end
    else
      R := TanhSpecial[special_type(Z.Re), special_type(Z.Im)];
    if IsInfD(Z.Im) and IsFiniteD(Z.Re) then
      Err := EDOM
    else
      Err := EOK;
    Exit(R);
  end;
  { danger of overflow in 2.*z.imag ! }
  if Fabs(Z.Re) > CM_LOG_LARGE_DOUBLE then
  begin
    { exp(-2x) is the small rest of the formula here }
    R.Re := Copysign(1.0, Z.Re);
    R.Im := 4.0 * CLibSin(Z.Im) * CLibCos(Z.Im) * CLibExp(-2.0 * Fabs(Z.Re));
  end
  else
  begin
    { the formula with tanh and tan }
    TX := CLibTanh(Z.Re);
    TY := CLibTan(Z.Im);
    CX := 1.0 / CLibCosh(Z.Re);
    TXTY := TX * TY;
    Denom := 1.0 + TXTY * TXTY;
    R.Re := TX * (1.0 + TY * TY) / Denom;
    { multiply by CX twice, because its square could underflow }
    R.Im := ((TY / Denom) * CX) * CX;
  end;
  Err := EOK;
  Result := R;
end;

function cmath_rect_impl(R, Phi: Double; var Err: Integer): TComplex;
var
  Z: TComplex;
begin
  Err := EOK;
  if (not IsFiniteD(R)) or (not IsFiniteD(Phi)) then
  begin
    { cosine and sine of the angle only give the signs }
    if IsInfD(R) and (IsFiniteD(Phi) and (Phi <> 0.0)) then
    begin
      if R > 0 then
      begin
        Z.Re := Copysign(INF, CLibCos(Phi));
        Z.Im := Copysign(INF, CLibSin(Phi));
      end
      else
      begin
        Z.Re := Neg(Copysign(INF, CLibCos(Phi)));
        Z.Im := Neg(Copysign(INF, CLibSin(Phi)));
      end;
    end
    else
      Z := RectSpecial[special_type(R), special_type(Phi)];
    { an infinite angle has no direction }
    if (R <> 0.0) and (not IsNanD(R)) and IsInfD(Phi) then
      Err := EDOM
    else
      Err := EOK;
  end
  { the sine and cosine are not needed; keep the sign of the zero }
  else if Phi = 0.0 then
  begin
    Z.Re := R;
    Z.Im := R * Phi;
    Err := EOK;
  end
  else
  begin
    Z.Re := R * CLibCos(Phi);
    Z.Im := R * CLibSin(Phi);
    Err := EOK;
  end;
  Result := Z;
end;

{ ---- error glue ---------------------------------------------------- }

{ Py_complex_protected return converter / math_error() }
procedure MathError(Err: Integer);
begin
  if Err = EDOM then
    raise ECMathValueError.Create('math domain error')
  else if Err = ERANGE then
    raise ECMathOverflowError.Create('math range error');
end;

type
  TImpl = function(const Z: TComplex; var Err: Integer): TComplex;

function Protected(Impl: TImpl; const Z: TComplex): TComplex;
var
  OldMask: TFPUExceptionMask;
  Err: Integer;
begin
  OldMask := GetExceptionMask;
  try
    { as in C: no Pascal exceptions while infinity and NaN are worked out }
    SetExceptionMask(OldMask + [exInvalidOp, exDenormalized, exZeroDivide,
      exOverflow, exUnderflow, exPrecision]);
    Err := EOK;
    Result := Impl(Z, Err);
  finally
    { forget the flags, or the next operation would raise them }
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
  { only now the error becomes an exception }
  MathError(Err);
end;

procedure EnterFP(out OldMask: TFPUExceptionMask);
begin
  OldMask := GetExceptionMask;
  SetExceptionMask(OldMask + [exInvalidOp, exDenormalized, exZeroDivide,
    exOverflow, exUnderflow, exPrecision]);
end;

procedure LeaveFP(const OldMask: TFPUExceptionMask);
begin
  ClearExceptions(False);
  SetExceptionMask(OldMask);
end;

{ ---- public API ---------------------------------------------------- }

function CMathInf: Double;
begin
  Result := INF;
end;

function CMathNan: Double;
begin
  Result := Fabs(NAN_);
end;

function CMathInfJ: TComplex;
begin
  Result := Cx(0.0, INF);
end;

function CMathNanJ: TComplex;
begin
  Result := Cx(0.0, Fabs(NAN_));
end;

function ComplexFrom(Re, Im: Double): TComplex;
begin
  Result.Re := Re;
  Result.Im := Im;
end;

function CAdd(const A, B: TComplex): TComplex;
var
  M: TFPUExceptionMask;
begin
  EnterFP(M);
  try
    Result.Re := A.Re + B.Re;
    Result.Im := A.Im + B.Im;
  finally
    LeaveFP(M);
  end;
end;

function CSub(const A, B: TComplex): TComplex;
var
  M: TFPUExceptionMask;
begin
  EnterFP(M);
  try
    Result.Re := A.Re - B.Re;
    Result.Im := A.Im - B.Im;
  finally
    LeaveFP(M);
  end;
end;

{ _Py_c_prod }
function CMul(const A, B: TComplex): TComplex;
var
  M: TFPUExceptionMask;
begin
  EnterFP(M);
  try
    Result.Re := A.Re * B.Re - A.Im * B.Im;
    Result.Im := A.Re * B.Im + A.Im * B.Re;
  finally
    LeaveFP(M);
  end;
end;

{ complex_div: _Py_c_quot, EDOM -> ZeroDivisionError }
function CDiv(const A, B: TComplex): TComplex;
var
  M: TFPUExceptionMask;
  Err: Integer;
begin
  Err := EOK;
  EnterFP(M);
  try
    Result := c_quot(A, B, Err);
  finally
    LeaveFP(M);
  end;
  if Err = EDOM then
    raise ECMathZeroDivisionError.Create('complex division by zero');
end;

function CNeg(const A: TComplex): TComplex;
begin
  Result := c_neg(A);
end;

function CConj(const A: TComplex): TComplex;
begin
  Result.Re := A.Re;
  Result.Im := Neg(A.Im);
end;

{ complex_abs: _Py_c_abs, ERANGE -> OverflowError }
function CAbs(const A: TComplex): Double;
var
  M: TFPUExceptionMask;
  Err: Integer;
begin
  Err := EOK;
  EnterFP(M);
  try
    Result := c_abs(A, Err);
  finally
    LeaveFP(M);
  end;
  if Err = ERANGE then
    raise ECMathOverflowError.Create('absolute value too large');
end;

function CPhase(const A: TComplex): Double;
var
  M: TFPUExceptionMask;
  Err: Integer;
begin
  Err := EOK;
  EnterFP(M);
  try
    Result := c_atan2(A, Err);
  finally
    LeaveFP(M);
  end;
  MathError(Err);
end;

function CPolar(const A: TComplex): TPolar;
var
  M: TFPUExceptionMask;
  Err: Integer;
begin
  Err := EOK;
  EnterFP(M);
  try
    Result.Theta := c_atan2(A, Err);
    Result.R := c_abs(A, Err);
  finally
    LeaveFP(M);
  end;
  MathError(Err);
end;

function CRect(R, Theta: Double): TComplex;
var
  M: TFPUExceptionMask;
  Err: Integer;
begin
  Err := EOK;
  EnterFP(M);
  try
    Result := cmath_rect_impl(R, Theta, Err);
  finally
    LeaveFP(M);
  end;
  MathError(Err);
end;

function CSqrt(const A: TComplex): TComplex;
begin
  Result := Protected(@cmath_sqrt_impl, A);
end;

function CExp(const A: TComplex): TComplex;
begin
  Result := Protected(@cmath_exp_impl, A);
end;

function CLog(const A: TComplex): TComplex;
begin
  Result := Protected(@c_log, A);
end;

{ cmath_log_impl with a base: errno is whatever the last step set. }
function CLog(const A, Base: TComplex): TComplex;
var
  M: TFPUExceptionMask;
  Err: Integer;
  X, Y: TComplex;
begin
  Err := EOK;
  EnterFP(M);
  { log of A divided by log of the base }
  try
    X := c_log(A, Err);
    Y := c_log(Base, Err);
    X := c_quot(X, Y, Err);
  finally
    LeaveFP(M);
  end;
  MathError(Err);
  Result := X;
end;

function CLog10(const A: TComplex): TComplex;
begin
  Result := Protected(@cmath_log10_impl, A);
end;

function CSin(const A: TComplex): TComplex;
begin
  Result := Protected(@cmath_sin_impl, A);
end;

function CCos(const A: TComplex): TComplex;
begin
  Result := Protected(@cmath_cos_impl, A);
end;

function CTan(const A: TComplex): TComplex;
begin
  Result := Protected(@cmath_tan_impl, A);
end;

function CSinh(const A: TComplex): TComplex;
begin
  Result := Protected(@cmath_sinh_impl, A);
end;

function CCosh(const A: TComplex): TComplex;
begin
  Result := Protected(@cmath_cosh_impl, A);
end;

function CTanh(const A: TComplex): TComplex;
begin
  Result := Protected(@cmath_tanh_impl, A);
end;

function CAsin(const A: TComplex): TComplex;
begin
  Result := Protected(@cmath_asin_impl, A);
end;

function CAcos(const A: TComplex): TComplex;
begin
  Result := Protected(@cmath_acos_impl, A);
end;

function CAtan(const A: TComplex): TComplex;
begin
  Result := Protected(@cmath_atan_impl, A);
end;

function CAsinh(const A: TComplex): TComplex;
begin
  Result := Protected(@cmath_asinh_impl, A);
end;

function CAcosh(const A: TComplex): TComplex;
begin
  Result := Protected(@cmath_acosh_impl, A);
end;

function CAtanh(const A: TComplex): TComplex;
begin
  Result := Protected(@cmath_atanh_impl, A);
end;

function CIsClose(const A, B: TComplex; RelTol: Double;
  AbsTol: Double): Boolean;
var
  M: TFPUExceptionMask;
  Diff: Double;
  Err: Integer;
begin
  Err := EOK;
  Result := False;
  EnterFP(M);
  try
    { sanity check on the inputs }
    if (RelTol < 0.0) or (AbsTol < 0.0) then
      Err := EDOM
    else if (A.Re = B.Re) and (A.Im = B.Im) then
      Result := True
    else if IsInfD(A.Re) or IsInfD(A.Im) or IsInfD(B.Re) or IsInfD(B.Im) then
      Result := False
    else
    { the distance of both numbers in the plane }
    begin
      Diff := c_abs(Cx(A.Re - B.Re, A.Im - B.Im), Err);
      { a distance that is too large is no error, only not close }
      Err := EOK;
      { the tolerance is relative to one of the numbers, or absolute }
      Result := ((Diff <= RelTol * c_abs(B, Err)) or
        (Diff <= RelTol * c_abs(A, Err))) or (Diff <= AbsTol);
      Err := EOK;
    end;
  finally
    LeaveFP(M);
  end;
  if Err = EDOM then
    raise ECMathValueError.Create('tolerances must be non-negative');
end;

function CIsNan(const A: TComplex): Boolean;
begin
  Result := IsNanD(A.Re) or IsNanD(A.Im);
end;

function CIsInf(const A: TComplex): Boolean;
begin
  Result := IsInfD(A.Re) or IsInfD(A.Im);
end;

function CIsFinite(const A: TComplex): Boolean;
begin
  Result := IsFiniteD(A.Re) and IsFiniteD(A.Im);
end;

{ ---- special value tables (cmath_exec) ----------------------------- }

function TokenValue(const T: string): Double;
var
  S: string;
  Negative: Boolean;
begin
  S := T;
  { a minus sign in front of the token }
  Negative := (Length(S) > 0) and (S[1] = '-');
  if Negative then
    Delete(S, 1, 1);
  if S = 'P' then
    Result := PiD
  else if S = 'P14' then
    Result := 0.25 * PiD
  else if S = 'P12' then
    Result := 0.5 * PiD
  else if S = 'P34' then
    Result := 0.75 * PiD
  else if S = 'INF' then
    Result := INF
  else if S = 'N' then
    Result := NAN_
  else if S = 'U' then
    { a value that should never be used; easy to see when it is }
    Result := -9.5426319407711027e33
  else if S = '0.' then
    Result := 0.0
  else if S = '1.' then
    Result := 1.0
  else
    raise Exception.Create('bad special-value token ' + T);
  if Negative then
    { also -0.0 and -N need the sign bit }
    Result := Neg(Result);
end;

{ Body is the C table text: C(REAL,IMAG) entries, 49 of them. }
procedure InitSpecialValues(var Table: TSpecialTable; const Body: string);
var
  I, K, P, Q: Integer;
  Inner: string;
  Parts: TStringArray;
begin
  K := 0;
  I := 1;
  { look for the letter C and a bracket; everything between is only layout }
  while I <= Length(Body) do
  begin
    if (Body[I] = 'C') and (I < Length(Body)) and (Body[I + 1] = '(') then
    begin
      P := I + 2;
      Q := P;
      while Body[Q] <> ')' do
        Inc(Q);
      Inner := Copy(Body, P, Q - P);
      Parts := Inner.Split([',']);
      { the entries come row by row }
      Table[K div 7, K mod 7] := Cx(TokenValue(Trim(Parts[0])),
        TokenValue(Trim(Parts[1])));
      Inc(K);
      I := Q + 1;
    end
    else
      Inc(I);
  end;
  if K <> 49 then
    raise Exception.Create('special-value table has wrong size');
end;

procedure InitTables;
begin
  InitSpecialValues(AcosSpecial,
    'C(P34,INF) C(P,INF)  C(P,INF)  C(P,-INF)  C(P,-INF)  C(P34,-INF) C(N,INF)' +
    'C(P12,INF) C(U,U)    C(U,U)    C(U,U)     C(U,U)     C(P12,-INF) C(N,N)' +
    'C(P12,INF) C(U,U)    C(P12,0.) C(P12,-0.) C(U,U)     C(P12,-INF) C(P12,N)' +
    'C(P12,INF) C(U,U)    C(P12,0.) C(P12,-0.) C(U,U)     C(P12,-INF) C(P12,N)' +
    'C(P12,INF) C(U,U)    C(U,U)    C(U,U)     C(U,U)     C(P12,-INF) C(N,N)' +
    'C(P14,INF) C(0.,INF) C(0.,INF) C(0.,-INF) C(0.,-INF) C(P14,-INF) C(N,INF)' +
    'C(N,INF)   C(N,N)    C(N,N)    C(N,N)     C(N,N)     C(N,-INF)   C(N,N)');
  InitSpecialValues(AcoshSpecial,
    'C(INF,-P34) C(INF,-P)  C(INF,-P)  C(INF,P)  C(INF,P)  C(INF,P34) C(INF,N)' +
    'C(INF,-P12) C(U,U)     C(U,U)     C(U,U)    C(U,U)    C(INF,P12) C(N,N)' +
    'C(INF,-P12) C(U,U)     C(0.,-P12) C(0.,P12) C(U,U)    C(INF,P12) C(N,N)' +
    'C(INF,-P12) C(U,U)     C(0.,-P12) C(0.,P12) C(U,U)    C(INF,P12) C(N,N)' +
    'C(INF,-P12) C(U,U)     C(U,U)     C(U,U)    C(U,U)    C(INF,P12) C(N,N)' +
    'C(INF,-P14) C(INF,-0.) C(INF,-0.) C(INF,0.) C(INF,0.) C(INF,P14) C(INF,N)' +
    'C(INF,N)    C(N,N)     C(N,N)     C(N,N)    C(N,N)    C(INF,N)   C(N,N)');
  InitSpecialValues(AsinhSpecial,
    'C(-INF,-P14) C(-INF,-0.) C(-INF,-0.) C(-INF,0.) C(-INF,0.) C(-INF,P14) C(-INF,N)' +
    'C(-INF,-P12) C(U,U)      C(U,U)      C(U,U)     C(U,U)     C(-INF,P12) C(N,N)' +
    'C(-INF,-P12) C(U,U)      C(-0.,-0.)  C(-0.,0.)  C(U,U)     C(-INF,P12) C(N,N)' +
    'C(INF,-P12)  C(U,U)      C(0.,-0.)   C(0.,0.)   C(U,U)     C(INF,P12)  C(N,N)' +
    'C(INF,-P12)  C(U,U)      C(U,U)      C(U,U)     C(U,U)     C(INF,P12)  C(N,N)' +
    'C(INF,-P14)  C(INF,-0.)  C(INF,-0.)  C(INF,0.)  C(INF,0.)  C(INF,P14)  C(INF,N)' +
    'C(INF,N)     C(N,N)      C(N,-0.)    C(N,0.)    C(N,N)     C(INF,N)    C(N,N)');
  InitSpecialValues(AtanhSpecial,
    'C(-0.,-P12) C(-0.,-P12) C(-0.,-P12) C(-0.,P12) C(-0.,P12) C(-0.,P12) C(-0.,N)' +
    'C(-0.,-P12) C(U,U)      C(U,U)      C(U,U)     C(U,U)     C(-0.,P12) C(N,N)' +
    'C(-0.,-P12) C(U,U)      C(-0.,-0.)  C(-0.,0.)  C(U,U)     C(-0.,P12) C(-0.,N)' +
    'C(0.,-P12)  C(U,U)      C(0.,-0.)   C(0.,0.)   C(U,U)     C(0.,P12)  C(0.,N)' +
    'C(0.,-P12)  C(U,U)      C(U,U)      C(U,U)     C(U,U)     C(0.,P12)  C(N,N)' +
    'C(0.,-P12)  C(0.,-P12)  C(0.,-P12)  C(0.,P12)  C(0.,P12)  C(0.,P12)  C(0.,N)' +
    'C(0.,-P12)  C(N,N)      C(N,N)      C(N,N)     C(N,N)     C(0.,P12)  C(N,N)');
  InitSpecialValues(CoshSpecial,
    'C(INF,N) C(U,U) C(INF,0.)  C(INF,-0.) C(U,U) C(INF,N) C(INF,N)' +
    'C(N,N)   C(U,U) C(U,U)     C(U,U)     C(U,U) C(N,N)   C(N,N)' +
    'C(N,0.)  C(U,U) C(1.,0.)   C(1.,-0.)  C(U,U) C(N,0.)  C(N,0.)' +
    'C(N,0.)  C(U,U) C(1.,-0.)  C(1.,0.)   C(U,U) C(N,0.)  C(N,0.)' +
    'C(N,N)   C(U,U) C(U,U)     C(U,U)     C(U,U) C(N,N)   C(N,N)' +
    'C(INF,N) C(U,U) C(INF,-0.) C(INF,0.)  C(U,U) C(INF,N) C(INF,N)' +
    'C(N,N)   C(N,N) C(N,0.)    C(N,0.)    C(N,N) C(N,N)   C(N,N)');
  InitSpecialValues(ExpSpecial,
    'C(0.,0.) C(U,U) C(0.,-0.)  C(0.,0.)  C(U,U) C(0.,0.) C(0.,0.)' +
    'C(N,N)   C(U,U) C(U,U)     C(U,U)    C(U,U) C(N,N)   C(N,N)' +
    'C(N,N)   C(U,U) C(1.,-0.)  C(1.,0.)  C(U,U) C(N,N)   C(N,N)' +
    'C(N,N)   C(U,U) C(1.,-0.)  C(1.,0.)  C(U,U) C(N,N)   C(N,N)' +
    'C(N,N)   C(U,U) C(U,U)     C(U,U)    C(U,U) C(N,N)   C(N,N)' +
    'C(INF,N) C(U,U) C(INF,-0.) C(INF,0.) C(U,U) C(INF,N) C(INF,N)' +
    'C(N,N)   C(N,N) C(N,-0.)   C(N,0.)   C(N,N) C(N,N)   C(N,N)');
  InitSpecialValues(LogSpecial,
    'C(INF,-P34) C(INF,-P)  C(INF,-P)   C(INF,P)   C(INF,P)  C(INF,P34)  C(INF,N)' +
    'C(INF,-P12) C(U,U)     C(U,U)      C(U,U)     C(U,U)    C(INF,P12)  C(N,N)' +
    'C(INF,-P12) C(U,U)     C(-INF,-P)  C(-INF,P)  C(U,U)    C(INF,P12)  C(N,N)' +
    'C(INF,-P12) C(U,U)     C(-INF,-0.) C(-INF,0.) C(U,U)    C(INF,P12)  C(N,N)' +
    'C(INF,-P12) C(U,U)     C(U,U)      C(U,U)     C(U,U)    C(INF,P12)  C(N,N)' +
    'C(INF,-P14) C(INF,-0.) C(INF,-0.)  C(INF,0.)  C(INF,0.) C(INF,P14)  C(INF,N)' +
    'C(INF,N)    C(N,N)     C(N,N)      C(N,N)     C(N,N)    C(INF,N)    C(N,N)');
  InitSpecialValues(SinhSpecial,
    'C(INF,N) C(U,U) C(-INF,-0.) C(-INF,0.) C(U,U) C(INF,N) C(INF,N)' +
    'C(N,N)   C(U,U) C(U,U)      C(U,U)     C(U,U) C(N,N)   C(N,N)' +
    'C(0.,N)  C(U,U) C(-0.,-0.)  C(-0.,0.)  C(U,U) C(0.,N)  C(0.,N)' +
    'C(0.,N)  C(U,U) C(0.,-0.)   C(0.,0.)   C(U,U) C(0.,N)  C(0.,N)' +
    'C(N,N)   C(U,U) C(U,U)      C(U,U)     C(U,U) C(N,N)   C(N,N)' +
    'C(INF,N) C(U,U) C(INF,-0.)  C(INF,0.)  C(U,U) C(INF,N) C(INF,N)' +
    'C(N,N)   C(N,N) C(N,-0.)    C(N,0.)    C(N,N) C(N,N)   C(N,N)');
  InitSpecialValues(SqrtSpecial,
    'C(INF,-INF) C(0.,-INF) C(0.,-INF) C(0.,INF) C(0.,INF) C(INF,INF) C(N,INF)' +
    'C(INF,-INF) C(U,U)     C(U,U)     C(U,U)    C(U,U)    C(INF,INF) C(N,N)' +
    'C(INF,-INF) C(U,U)     C(0.,-0.)  C(0.,0.)  C(U,U)    C(INF,INF) C(N,N)' +
    'C(INF,-INF) C(U,U)     C(0.,-0.)  C(0.,0.)  C(U,U)    C(INF,INF) C(N,N)' +
    'C(INF,-INF) C(U,U)     C(U,U)     C(U,U)    C(U,U)    C(INF,INF) C(N,N)' +
    'C(INF,-INF) C(INF,-0.) C(INF,-0.) C(INF,0.) C(INF,0.) C(INF,INF) C(INF,N)' +
    'C(INF,-INF) C(N,N)     C(N,N)     C(N,N)    C(N,N)    C(INF,INF) C(N,N)');
  InitSpecialValues(TanhSpecial,
    'C(-1.,0.) C(U,U) C(-1.,-0.) C(-1.,0.) C(U,U) C(-1.,0.) C(-1.,0.)' +
    'C(N,N)    C(U,U) C(U,U)     C(U,U)    C(U,U) C(N,N)    C(N,N)' +
    'C(N,N)    C(U,U) C(-0.,-0.) C(-0.,0.) C(U,U) C(N,N)    C(N,N)' +
    'C(N,N)    C(U,U) C(0.,-0.)  C(0.,0.)  C(U,U) C(N,N)    C(N,N)' +
    'C(N,N)    C(U,U) C(U,U)     C(U,U)    C(U,U) C(N,N)    C(N,N)' +
    'C(1.,0.)  C(U,U) C(1.,-0.)  C(1.,0.)  C(U,U) C(1.,0.)  C(1.,0.)' +
    'C(N,N)    C(N,N) C(N,-0.)   C(N,0.)   C(N,N) C(N,N)    C(N,N)');
  InitSpecialValues(RectSpecial,
    'C(INF,N) C(U,U) C(-INF,0.) C(-INF,-0.) C(U,U) C(INF,N) C(INF,N)' +
    'C(N,N)   C(U,U) C(U,U)     C(U,U)      C(U,U) C(N,N)   C(N,N)' +
    'C(0.,0.) C(U,U) C(-0.,0.)  C(-0.,-0.)  C(U,U) C(0.,0.) C(0.,0.)' +
    'C(0.,0.) C(U,U) C(0.,-0.)  C(0.,0.)    C(U,U) C(0.,0.) C(0.,0.)' +
    'C(N,N)   C(U,U) C(U,U)     C(U,U)      C(U,U) C(N,N)   C(N,N)' +
    'C(INF,N) C(U,U) C(INF,-0.) C(INF,0.)   C(U,U) C(INF,N) C(INF,N)' +
    'C(N,N)   C(N,N) C(N,0.)    C(N,0.)     C(N,N) C(N,N)   C(N,N)');
end;

initialization
  { made from their bits, because the constants would raise floating point
    errors }
  INF := FromBits($7FF0000000000000);
  NAN_ := FromBits($7FF8000000000000);
  CM_LARGE_DOUBLE := MaxDouble / 4.0;
  CM_SQRT_LARGE_DOUBLE := System.Sqrt(CM_LARGE_DOUBLE);
  CM_LOG_LARGE_DOUBLE := FdLog(CM_LARGE_DOUBLE);
  CM_SQRT_DBL_MIN := System.Sqrt(DBL_MIN);
  InitTables;
end.
