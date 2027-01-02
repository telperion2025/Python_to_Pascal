unit MathX;

{ MathX - Free Pascal port of Python's math module.

  Translated from CPython Modules/mathmodule.c (3.12 branch, SHA 40533a4,
  checked against 3.12.13), per the Python_to_Pascal doctrine: translate the
  source as closely as possible; documented behaviour fills gaps. CPython
  calls the C library for the elementary functions. Here they come from the
  unit Fdlibm, which gives the same digits on every platform, and from FPC's
  Math and System units (qualified Math.X, since this unit's own routines
  shadow those names) where these are at least as exact. See NOTICE.md for
  attribution and the change summary (PSF-2.0; full license text in
  LICENSE-PSF.txt).

  Adaptations:
    - Float functions take and return Double. Functions that give a whole
      number (factorial, comb, perm, gcd, lcm, isqrt, ceil, floor, trunc)
      exist twice: the plain name takes and returns Int64 and raises
      EMathOverflowError ('math range error') where the result does not
      fit, and the name with Big in front gives Python's result of any
      size as a TBigNum. BigProd and BigSumProd are prod and sumprod of
      whole numbers; Log, Log2 and Log10 take a TBigNum, too. In lists of
      whole numbers and floats together, every number becomes a Double
      first.
    - log(x, base) is Log with two arguments. gcd and lcm of any number of
      values are GcdAll and LcmAll, and hypot of any number of values is
      Hypot of an array. frexp and modf give their two results in out
      parameters.
    - Errors: EMathValueError, EMathOverflowError and
      EMathZeroDivisionError are Python's ValueError, OverflowError and
      ZeroDivisionError with CPython 3.12's messages; EMathError is above
      all three. The TypeErrors for other kinds of arguments cannot occur
      with Pascal's types.
    - Results of the elementary functions differ from those of CPython on
      Linux by at most 3 units in the last place (gamma and lgamma, which
      are CPython's own formulas on top of them, by 8; near its zeros
      lgamma by 4e-15). sqrt, hypot, dist, fsum, sumprod, prod, fmod,
      remainder, ldexp, frexp, modf, nextafter, ulp, degrees and radians
      are the same to the last digit.
    - sin and tan keep the sign of zero, as libm gives it: sin(-0.0) is
      -0.0 and tan(-0.0) is -0.0. The RTL and the argument reduction of
      SinImpl lost the sign (found 2027-01-02 through the math cases of
      the PyVm unit); the public wrappers return the argument for a zero
      inside their FP mask, so that the comparison cannot trap on a NaN.
    - This unit does not alter the process/thread FP exception mask for its
      callers: each public routine that computes with floats saves the
      mask, masks InvalidOp/ZeroDivide/Overflow, clears any pending FP
      flags at the end and restores the mask. So hardware traps (enabled
      by default on Linux/Windows) become Python's errors or results
      inside MathX only, on any thread.
    - sumprod ports CPython's triple-length accumulation. The product
      without rounding error, for which C has fma, is made with Dekker's
      splitting on scaled numbers.
    - pow with a whole exponent multiplies with double-double
      arithmetic; other exponents use Math.Power, or that arithmetic
      again where Extended is only a Double.

  Layers: this unit is entirely portable core. The FPC veneer is deferred.
  Down-port seams:
    - open-array parameters -> pointer+count parameters
    - default parameter values -> explicit overloads
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, BigNum;

type
  EMathError = class(EArgumentException);
  { Python's ValueError, OverflowError and ZeroDivisionError }
  EMathValueError = class(EMathError);
  EMathOverflowError = class(EMathError);
  EMathZeroDivisionError = class(EMathError);
  TDoubleArray = PyTypes.TDoubleArray;

const
  Pi: Double = 3.14159265358979323846264338327950288;
  E: Double = 2.7182818284590452353602874713526625;
  Tau: Double = 6.28318530717958647692528676655900576;

{ Python math.inf / math.nan values. }
function Inf: Double;
function NaN: Double;

function IsNaN(X: Double): Boolean;
function IsInf(X: Double): Boolean;
function IsFinite(X: Double): Boolean;

function Sqrt(X: Double): Double;
function Sin(X: Double): Double;
function Cos(X: Double): Double;
function Tan(X: Double): Double;
function Asin(X: Double): Double;
function Acos(X: Double): Double;
function Atan(X: Double): Double;
function Atan2(Y, X: Double): Double;
function Sinh(X: Double): Double;
function Cosh(X: Double): Double;
function Tanh(X: Double): Double;
function Asinh(X: Double): Double;
function Acosh(X: Double): Double;
function Atanh(X: Double): Double;

function Exp(X: Double): Double;
function Exp2(X: Double): Double;
function Expm1(X: Double): Double;
function Log(X: Double): Double; overload;
function Log(X, Base: Double): Double; overload;
function Log2(X: Double): Double; overload;
function Log10(X: Double): Double; overload;
function Log1p(X: Double): Double;

function Pow(X, Y: Double): Double;
function Hypot(X, Y: Double): Double; overload;
function Hypot(const Coordinates: array of Double): Double; overload;
function Fabs(X: Double): Double;
function Copysign(X, Y: Double): Double;
function Fmod(X, Y: Double): Double;
function Remainder(X, Y: Double): Double;

function Degrees(X: Double): Double;
function Radians(X: Double): Double;

function Erf(X: Double): Double;
function Erfc(X: Double): Double;
function Gamma(X: Double): Double;
function Lgamma(X: Double): Double;
function Cbrt(X: Double): Double;

function Ceil(X: Double): Int64;
function Floor(X: Double): Int64;
function Trunc(X: Double): Int64;

function Factorial(N: Int64): Int64;
function Comb(N, K: Int64): Int64;
function Perm(N, K: Int64): Int64; overload;
function Perm(N: Int64): Int64; overload;
function Gcd(A, B: Int64): Int64;
function GcdAll(const Values: array of Int64): Int64;
function Lcm(A, B: Int64): Int64;
function LcmAll(const Values: array of Int64): Int64;
function Isqrt(N: Int64): Int64;

procedure Frexp(X: Double; out Mantissa: Double; out Exponent: Integer);
function Ldexp(X: Double; I: Int64): Double;
procedure Modf(X: Double; out FracPart: Double; out IntPart: Double);
function Nextafter(X, Y: Double): Double; overload;
function Nextafter(X, Y: Double; Steps: Int64): Double; overload;
function Nextafter(X, Y: Double; const Steps: BigNum.TBigNum): Double;
  overload;
function Ulp(X: Double): Double;

function IsClose(A, B: Double; RelTol: Double = 1e-09;
  AbsTol: Double = 0.0): Boolean;

function Fsum(const Data: array of Double): Double;
function SumProd(const X, Y: array of Double): Double;
function Prod(const Data: array of Double; Start: Double = 1.0): Double;
function Dist(const P, Q: array of Double): Double;

{ The same for whole numbers of any size: Python's results in full }
function BigCeil(X: Double): BigNum.TBigNum;
function BigFloor(X: Double): BigNum.TBigNum;
function BigTrunc(X: Double): BigNum.TBigNum;
function BigFactorial(N: Int64): BigNum.TBigNum; overload;
function BigFactorial(const N: BigNum.TBigNum): BigNum.TBigNum; overload;
function BigComb(N, K: Int64): BigNum.TBigNum; overload;
function BigComb(const N, K: BigNum.TBigNum): BigNum.TBigNum; overload;
function BigPerm(N, K: Int64): BigNum.TBigNum; overload;
function BigPerm(N: Int64): BigNum.TBigNum; overload;
function BigPerm(const N, K: BigNum.TBigNum): BigNum.TBigNum; overload;
function BigGcdAll(const Values: array of BigNum.TBigNum): BigNum.TBigNum;
function BigLcmAll(const Values: array of BigNum.TBigNum): BigNum.TBigNum;
function BigIsqrt(const N: BigNum.TBigNum): BigNum.TBigNum;
function BigSumProd(const P, Q: array of BigNum.TBigNum): BigNum.TBigNum;
function BigProd(const Data: array of BigNum.TBigNum): BigNum.TBigNum;
  overload;
function BigProd(const Data: array of BigNum.TBigNum;
  const Start: BigNum.TBigNum): BigNum.TBigNum; overload;
{ also for numbers that are too large for a Double }
function Log(const X: BigNum.TBigNum): Double; overload;
function Log(const X, Base: BigNum.TBigNum): Double; overload;
function Log2(const X: BigNum.TBigNum): Double; overload;
function Log10(const X: BigNum.TBigNum): Double; overload;

implementation

uses
  Math, Fdlibm;

{ Implementations (renamed Impl; public wrappers at the end of the unit mask
  FP traps per call). }
function SqrtImpl(X: Double): Double forward;
function SinImpl(X: Double): Double forward;
function CosImpl(X: Double): Double forward;
function TanImpl(X: Double): Double forward;
function AsinImpl(X: Double): Double forward;
function AcosImpl(X: Double): Double forward;
function AtanImpl(X: Double): Double forward;
function Atan2Impl(Y, X: Double): Double forward;
function SinhImpl(X: Double): Double forward;
function CoshImpl(X: Double): Double forward;
function TanhImpl(X: Double): Double forward;
function AsinhImpl(X: Double): Double forward;
function AcoshImpl(X: Double): Double forward;
function AtanhImpl(X: Double): Double forward;
function ExpImpl(X: Double): Double forward;
function Exp2Impl(X: Double): Double forward;
function Expm1Impl(X: Double): Double forward;
function LogImpl(X: Double): Double forward;
function Log2Impl(X: Double): Double forward;
function Log10Impl(X: Double): Double forward;
function Log1pImpl(X: Double): Double forward;
function PowImpl(X, Y: Double): Double forward;
function HypotImpl(const Coordinates: array of Double): Double forward;
function FmodImpl(X, Y: Double): Double forward;
function RemainderImpl(X, Y: Double): Double forward;
function DegreesImpl(X: Double): Double forward;
function RadiansImpl(X: Double): Double forward;
function ErfImpl(X: Double): Double forward;
function ErfcImpl(X: Double): Double forward;
function GammaImpl(X: Double): Double forward;
function LgammaImpl(X: Double): Double forward;
function CbrtImpl(X: Double): Double forward;
procedure FrexpImpl(X: Double; out Mantissa: Double; out Exponent: Integer);
  forward;
function LdexpImpl(X: Double; I: Int64): Double forward;
procedure ModfImpl(X: Double; out FracPart: Double; out IntPart: Double);
  forward;
function NextafterImpl(X, Y: Double): Double forward;
function UlpImpl(X: Double): Double forward;
function IsCloseImpl(A, B: Double; RelTol: Double ;
  AbsTol: Double ): Boolean forward;
function FsumImpl(const Data: array of Double): Double forward;
function SumProdImpl(const X, Y: array of Double): Double forward;
function ProdImpl(const Data: array of Double; Start: Double ): Double forward;
function DistImpl(const P, Q: array of Double): Double forward;

// ---- Private helpers ------------------------------------------------

function PosInf: Double;
var
  { the bits of infinity }
  Bits: QWord = $7FF0000000000000;
begin
  Move(Bits, Result, SizeOf(Result));
end;

function MakeNaN: Double;
var
  { the bits of a number that is none }
  Bits: QWord = $7FF8000000000000;
begin
  Move(Bits, Result, SizeOf(Result));
end;

function SignBit(X: Double): Boolean;
var
  Bits: QWord;
begin
  { look at the bit, as -0.0 is not less than 0 }
  Move(X, Bits, SizeOf(Bits));
  Result := (Bits and QWord($8000000000000000)) <> 0;
end;

procedure ValueError(const Msg: string);
begin
  { DOWNPORT: raise -> error code }
  raise EMathValueError.Create(Msg);
end;

procedure OverflowError(const Msg: string);
begin
  { DOWNPORT: raise -> error code }
  raise EMathOverflowError.Create(Msg);
end;

procedure DomainError;
begin
  ValueError('math domain error');
end;

procedure RangeError;
begin
  OverflowError('math range error');
end;

{ Overflow mapping for a computed result: infinite from finite inputs. }
function CheckRange(const Value, X: Double): Double;
begin
  if Math.IsInfinite(Value) and (not Math.IsInfinite(X)) and
      (not Math.IsNaN(X)) then
    RangeError;
  Result := Value;
end;

// Dekker error-free transformations (mathmodule.c dl_*/tl_*).
type
  TDoubleLength = record
    Hi, Lo: Double;
  end;
  TTripleLength = record
    Hi, Lo, Tiny: Double;
  end;

function DlSum(A, B: Double): TDoubleLength;
var
  X, Z: Double;
begin
  { the rounded sum, and what the rounding has lost }
  X := A + B;
  Z := X - A;
  Result.Hi := X;
  Result.Lo := (A - (X - Z)) + (B - Z);
end;

function DlSplit(X: Double): TDoubleLength;
var
  T: Double;
begin
  { 2 to the 27 plus 1 cuts the number into two halves }
  T := X * 134217729.0;
  Result.Hi := T - (T - X);
  Result.Lo := X - Result.Hi;
end;

{ X * Y = Hi + Lo: Hi is the rounded product, and Lo what the rounding has
  lost, rounded once, as fma of C gives it (dl_mul) }
function DlMul(X, Y: Double): TDoubleLength;
var
  XX, YY: TDoubleLength;
  MX, MY, P: Double;
  EX, EY: Integer;
begin
  Result.Hi := X * Y;
  Result.Lo := 0.0;
  if (Result.Hi = 0.0) or not IsFinite(Result.Hi) then
    Exit;
  { far from the ends of what a Double holds nothing can go wrong }
  if (System.Abs(Result.Hi) > 1e-250) and (System.Abs(X) < 1e250) and
    (System.Abs(Y) < 1e250) then
  begin
    MX := X;
    MY := Y;
    EX := 0;
    EY := 0;
  end
  else
  begin
    { the product is below the normal numbers, so what is lost is too small
      for any number }
    if System.Abs(Result.Hi) < 2.2250738585072014e-308 then
      Exit;
    FrexpImpl(X, MX, EX);
    FrexpImpl(Y, MY, EY);
  end;
  { after Dekker: products of halves fit without rounding }
  XX := DlSplit(MX);
  YY := DlSplit(MY);
  P := MX * MY;
  Result.Lo := ((XX.Hi * YY.Hi - P) + XX.Hi * YY.Lo + XX.Lo * YY.Hi) +
    XX.Lo * YY.Lo;
  if EX + EY <> 0 then
    Result.Lo := LdexpImpl(Result.Lo, EX + EY);
end;

function TlFma(X, Y: Double; const Total: TTripleLength): TTripleLength;
var
  Pr, Sm, R1, R2: TDoubleLength;
begin
  { the exact product, and the exact sum with it }
  Pr := DlMul(X, Y);
  Sm := DlSum(Total.Hi, Pr.Hi);
  R1 := DlSum(Total.Lo, Pr.Lo);
  R2 := DlSum(R1.Hi, Sm.Lo);
  Result.Hi := Sm.Hi;
  Result.Lo := R2.Hi;
  { all that was lost goes into the third part }
  Result.Tiny := Total.Tiny + R1.Lo + R2.Lo;
end;

function TlToD(const Total: TTripleLength): Double;
var
  Last: TDoubleLength;
begin
  { the small parts first }
  Last := DlSum(Total.Lo, Total.Hi);
  Result := Total.Tiny + Last.Lo + Last.Hi;
end;

function Magnitude(X: Int64): UInt64;
begin
  if X >= 0 then
    Result := UInt64(X)
  else
    { the smallest number has no positive partner }
    Result := UInt64(-(X + 1)) + 1;
end;

function GcdUInt64(A, B: UInt64): UInt64;
var
  T: UInt64;
begin
  while B <> 0 do
  begin
    { the rest takes the place of the bigger number }
    T := A mod B;
    A := B;
    B := T;
  end;
  Result := A;
end;

function Int64FromUInt64Checked(V: UInt64): Int64;
begin
  { it can be 2 to the 63, which does not fit }
  if V > UInt64($7FFFFFFFFFFFFFFF) then
    RangeError;
  Result := Int64(V);
end;

// ---- Constants --------------------------------------------------------

function Inf: Double;
begin
  Result := PosInf;
end;

function NaN: Double;
begin
  Result := MakeNaN;
end;

function IsNaN(X: Double): Boolean;
begin
  Result := Math.IsNaN(X);
end;

function IsInf(X: Double): Boolean;
begin
  Result := Math.IsInfinite(X);
end;

function IsFinite(X: Double): Boolean;
begin
  Result := not Math.IsInfinite(X) and not Math.IsNaN(X);
end;

// ---- Trigonometric ----------------------------------------------------

function SqrtImpl(X: Double): Double;
begin
  { each comparison with NaN raises an error in Pascal }
  if (not Math.IsNaN(X)) and (X < 0) then
    DomainError;
  Result := System.Sqrt(X);
end;

{ sine and cosine need the angle within a quarter turn: X is Y0 + Y1 and
  the result counts the quarter turns }
function Reduce(X: Double; out Y0, Y1: Double): LongInt;
begin
  Result := 0;
  Y0 := X;
  Y1 := 0.0;
  if System.Abs(X) > 0.785398163397448 then
    Result := Fdlibm.FdRemPio2(X, Y0, Y1) and 3;
end;

function SinImpl(X: Double): Double;
{$IFDEF FPC_HAS_TYPE_EXTENDED}
var
  Y0, Y1: Double;
begin
  if Math.IsNaN(X) then
    Exit(X);
  { Python calls this a domain error }
  if Math.IsInfinite(X) then
    DomainError;
  { both parts fit into an Extended together }
  case Reduce(X, Y0, Y1) of
    0: Result := System.Sin(Extended(Y0) + Y1);
    1: Result := System.Cos(Extended(Y0) + Y1);
    2: Result := -System.Sin(Extended(Y0) + Y1);
  else
    Result := -System.Cos(Extended(Y0) + Y1);
  end;
end;
{$ELSE}
begin
  if Math.IsInfinite(X) then
    DomainError;
  Result := Fdlibm.FdSin(X);
end;
{$ENDIF}

function CosImpl(X: Double): Double;
{$IFDEF FPC_HAS_TYPE_EXTENDED}
var
  Y0, Y1: Double;
begin
  if Math.IsNaN(X) then
    Exit(X);
  if Math.IsInfinite(X) then
    DomainError;
  case Reduce(X, Y0, Y1) of
    0: Result := System.Cos(Extended(Y0) + Y1);
    1: Result := -System.Sin(Extended(Y0) + Y1);
    2: Result := -System.Cos(Extended(Y0) + Y1);
  else
    Result := System.Sin(Extended(Y0) + Y1);
  end;
end;
{$ELSE}
begin
  if Math.IsInfinite(X) then
    DomainError;
  Result := Fdlibm.FdCos(X);
end;
{$ENDIF}

function TanImpl(X: Double): Double;
{$IFDEF FPC_HAS_TYPE_EXTENDED}
var
  Y0, Y1: Double;
begin
  if Math.IsNaN(X) then
    Exit(X);
  if Math.IsInfinite(X) then
    DomainError;
  { the tangent repeats after half a turn }
  if Odd(Reduce(X, Y0, Y1)) then
    Result := -1.0 / Extended(Math.Tan(Extended(Y0) + Y1))
  else
    Result := Math.Tan(Extended(Y0) + Y1);
end;
{$ELSE}
begin
  if Math.IsInfinite(X) then
    DomainError;
  Result := Fdlibm.FdTan(X);
end;
{$ENDIF}

function AsinImpl(X: Double): Double;
begin
  if (not Math.IsNaN(X)) and ((X < -1.0) or (X > 1.0)) then
    DomainError;
  try
    Result := Math.ArcSin(X);
  except
    on EInvalidOp do
      DomainError;
  end;
end;

function AcosImpl(X: Double): Double;
begin
  if (not Math.IsNaN(X)) and ((X < -1.0) or (X > 1.0)) then
    DomainError;
  try
    Result := Math.ArcCos(X);
  except
    on EInvalidOp do
      DomainError;
  end;
end;

function AtanImpl(X: Double): Double;
begin
  Result := System.ArcTan(X);
end;

{ m_atan2: the special cases first, as some C libraries get them wrong }
function Atan2Impl(Y, X: Double): Double;
begin
  if Math.IsNaN(X) or Math.IsNaN(Y) then
    Exit(MakeNaN);
  if Math.IsInfinite(Y) then
  begin
    if not Math.IsInfinite(X) then
      Exit(Copysign(0.5 * Pi, Y));
    if SignBit(X) then
      Exit(Copysign(0.75 * Pi, Y));
    Exit(Copysign(0.25 * Pi, Y));
  end;
  if Math.IsInfinite(X) or (Y = 0.0) then
  begin
    if SignBit(X) then
      Exit(Copysign(Pi, Y));
    Exit(Copysign(0.0, Y));
  end;
  {$IFDEF FPC_HAS_TYPE_EXTENDED}
  Result := Math.ArcTan2(Y, X);
  {$ELSE}
  Result := Fdlibm.FdAtan2(Y, X);
  {$ENDIF}
end;

function SinhImpl(X: Double): Double;
begin
  { sinh(DBL_MAX) ~ 710.476 }
  if IsFinite(X) and (System.Abs(X) > 710.4758600739439) then
    { far too big for a Double }
    RangeError;
  Result := Fdlibm.FdSinh(X);
end;

function CoshImpl(X: Double): Double;
begin
  if IsFinite(X) and (System.Abs(X) > 710.4758600739439) then
    RangeError;
  Result := Fdlibm.FdCosh(X);
end;

function TanhImpl(X: Double): Double;
begin
  Result := Fdlibm.FdTanh(X);
end;

function AsinhImpl(X: Double): Double;
begin
  Result := Fdlibm.FdAsinh(X);
end;

{ e_acosh.c }
function AcoshImpl(X: Double): Double;
var
  T: Double;
begin
  if Math.IsNaN(X) then
    Exit(X);
  if X < 1.0 then
    { below 1 there is no real result }
    DomainError;
  if Math.IsInfinite(X) then
    Exit(X);
  if X = 1.0 then
    Exit(0.0);
  { the 1 under the root does not matter any more }
  if X >= 268435456.0 then
    Exit(LogImpl(X) + System.Ln(2.0));
  if X > 2.0 then
    Exit(LogImpl(2.0 * X - 1.0 / (X + System.Sqrt(X * X - 1.0))));
  { near 1 the difference to 1 is what counts }
  T := X - 1.0;
  Result := Fdlibm.FdLog1p(T + System.Sqrt(2.0 * T + T * T));
end;

{ e_atanh.c }
function AtanhImpl(X: Double): Double;
var
  AX, T: Double;
begin
  if Math.IsNaN(X) then
    Exit(X);
  AX := System.Abs(X);
  if AX >= 1.0 then
    { at -1 and 1 the result would be infinite }
    DomainError;
  { so small that atanh(x) = x }
  if AX < 3.725290298461914e-9 then
    Exit(X);
  T := AX + AX;
  if AX < 0.5 then
    T := 0.5 * Fdlibm.FdLog1p(T + T * AX / (1.0 - AX))
  else
    T := 0.5 * Fdlibm.FdLog1p(T / (1.0 - AX));
  Result := Copysign(T, X);
end;

// ---- Exponential / logarithmic ---------------------------------------

function ExpImpl(X: Double): Double;
begin
  { FPC's Extended exp result saturates (not Inf) on assignment to
    Double, so overflow must be pre-checked against ln(DBL_MAX). }
  if IsFinite(X) and (X > 709.782712893384) then
    RangeError;
  try
    Result := CheckRange(System.Exp(X), X);
  except
    on EOverflow do
      RangeError;
    on EInvalidOp do
      DomainError;
  end;
end;

{ 2**X: the whole part of X only changes the exponent }
function Exp2Impl(X: Double): Double;
var
  N: Double;
begin
  if Math.IsNaN(X) then
    Exit(X);
  if X >= 1024.0 then
  begin
    if Math.IsInfinite(X) then
      Exit(X);
    RangeError;
  end;
  if X < -1100.0 then
    Exit(0.0);
  N := System.Int(X);
  { from -0.5 to 0.5 }
  if X - N > 0.5 then
    N := N + 1.0
  else if X - N < -0.5 then
    N := N - 1.0;
  Result := LdexpImpl(System.Exp((X - N) * System.Ln(2.0)),
    System.Trunc(N));
end;

function Expm1Impl(X: Double): Double;
begin
  if IsFinite(X) and (X > 709.782712893384) then
    RangeError;
  Result := Fdlibm.FdExpm1(X);
end;

function LogImpl(X: Double): Double;
begin
  { zero is an error here, not minus infinity }
  if (not Math.IsNaN(X)) and (X <= 0) then
    DomainError;
  if not IsFinite(X) then
    Exit(X);
  Result := System.Ln(X);
end;

function Log2Impl(X: Double): Double;
{$IFNDEF FPC_HAS_TYPE_EXTENDED}
var
  M: Double;
  E: Integer;
{$ENDIF}
begin
  if (not Math.IsNaN(X)) and (X <= 0) then
    DomainError;
  if not IsFinite(X) then
    Exit(X);
  {$IFDEF FPC_HAS_TYPE_EXTENDED}
  Result := Math.Log2(X);
  {$ELSE}
  { the exponent is the whole part, so powers of two are exact }
  FrexpImpl(X, M, E);
  if M < 0.70710678118654757 then
  begin
    M := M * 2.0;
    Dec(E);
  end;
  Result := E + System.Ln(M) / System.Ln(2.0);
  {$ENDIF}
end;

function Log10Impl(X: Double): Double;
begin
  if (not Math.IsNaN(X)) and (X <= 0) then
    DomainError;
  if not IsFinite(X) then
    Exit(X);
  Result := Fdlibm.FdLog10(X);
end;

function Log1pImpl(X: Double): Double;
begin
  if (not Math.IsNaN(X)) and (X <= -1.0) then
    DomainError;
  { the C library may lose the sign of -0.0 }
  if X = 0.0 then
    Result := X
  else
    Result := Fdlibm.FdLog1p(X);
end;

// ---- Power / hypot / fabs / copysign / fmod / remainder ---------------

{ X to a whole power, with about twice the digits of a Double on the way, so
  that the error of many steps does not add up. X and Y are finite and not
  zero, and Y is less than 2**63 }
function WholePower(X, Y: Double): Double;
var
  N: Int64;
  Exp2, BaseExp: Int64;
  RH, RL, BH, BL, Q, P, E: Double;
  Shift: Integer;

  { the part of A in the upper half of its digits }
  function Upper(A: Double): Double;
  var
    T: Double;
  begin
    T := A * 134217729.0;
    Result := T - (T - A);
  end;

  { A * B = P + E, without any error }
  procedure TwoProduct(A, B: Double; out P, E: Double);
  var
    AH, AL, B1, B2: Double;
  begin
    P := A * B;
    AH := Upper(A);
    AL := A - AH;
    B1 := Upper(B);
    B2 := B - B1;
    E := ((AH * B1 - P) + AH * B2 + AL * B1) + AL * B2;
  end;

  { (H + L) := (H + L) * (MH + ML), then H goes back between 0.5 and 1 }
  procedure Multiply(var H, L: Double; var Ex: Int64; MH, ML: Double;
    MEx: Int64);
  var
    P, E: Double;
  begin
    TwoProduct(H, MH, P, E);
    E := E + (H * ML + L * MH);
    H := P + E;
    L := E - (H - P);
    Ex := Ex + MEx;
    if System.Abs(H) < 0.5 then
    begin
      H := H * 2.0;
      L := L * 2.0;
      Dec(Ex);
    end;
  end;

begin
  N := System.Trunc(System.Abs(Y));
  { X = BH * 2**BaseExp }
  FrexpImpl(X, BH, Shift);
  BL := 0.0;
  BaseExp := Shift;
  RH := 1.0;
  RL := 0.0;
  Exp2 := 0;
  while N > 0 do
  begin
    if (N and 1) <> 0 then
      Multiply(RH, RL, Exp2, BH, BL, BaseExp);
    N := N shr 1;
    if N > 0 then
      Multiply(BH, BL, BaseExp, BH, BL, BaseExp);
    { far outside of what a Double holds: more steps change nothing }
    if (N > 0) and (System.Abs(BaseExp) > 1000000000) then
    begin
      Exp2 := Exp2 + BaseExp;
      Break;
    end;
  end;
  if Y < 0.0 then
  begin
    { one over it: a first value, and one step to make it better }
    Q := 1.0 / RH;
    TwoProduct(Q, RH, P, E);
    RH := Q + Q * (((1.0 - P) - E) - Q * RL);
    Exp2 := -Exp2;
  end
  else
    RH := RH + RL;
  if Exp2 > 2000 then
    Exp2 := 2000
  else if Exp2 < -2000 then
    Exp2 := -2000;
  Result := LdexpImpl(RH, Integer(Exp2));
end;

{$IFNDEF FPC_HAS_TYPE_EXTENDED}
{ A + B, both of double length }
function DdAdd(const A, B: TDoubleLength): TDoubleLength;
begin
  Result := DlSum(A.Hi, B.Hi);
  Result := DlSum(Result.Hi, Result.Lo + (A.Lo + B.Lo));
end;

{ A * B, both of double length }
function DdMul(const A, B: TDoubleLength): TDoubleLength;
begin
  Result := DlMul(A.Hi, B.Hi);
  Result := DlSum(Result.Hi, Result.Lo + (A.Hi * B.Lo + A.Lo * B.Hi));
end;

{ e to the power X, of double length, for an X between -1 and 1: the power
  series of X / 256, and eight squares }
function DdExp(const X: TDoubleLength): TDoubleLength;
var
  R: TDoubleLength;
  Q, P, E: TDoubleLength;
  I: Integer;
begin
  R.Hi := X.Hi / 256.0;
  R.Lo := X.Lo / 256.0;
  { 1 + R * (1 + R / 2 * (1 + R / 3 * ...)) }
  Result.Hi := 1.0;
  Result.Lo := 0.0;
  for I := 12 downto 1 do
  begin
    P := DdMul(Result, R);
    { P / I, the quotient made better by what is left }
    Q.Hi := P.Hi / I;
    E := DlMul(Q.Hi, I);
    Q.Lo := (((P.Hi - E.Hi) - E.Lo) + P.Lo) / I;
    P := DlSum(1.0, Q.Hi);
    Result := DlSum(P.Hi, P.Lo + Q.Lo);
  end;
  for I := 1 to 8 do
    Result := DdMul(Result, Result);
end;

{ X to a power Y that is not whole, where no longer number than a Double
  exists. The logarithm of X**Y needs more digits than a Double has, so it
  is calculated with numbers of double length }
function FractionPower(X, Y: Double): Double;
var
  M, K: Double;
  E: Integer;
  Log2, L, T: TDoubleLength;
begin
  Log2.Hi := 0.69314718055994531;
  Log2.Lo := 2.3190468138462996e-17;
  { X = M * 2**E with M near 1 }
  FrexpImpl(X, M, E);
  if M < 0.70710678118654757 then
  begin
    M := M * 2.0;
    Dec(E);
  end;
  { log(M) = L + log(M * exp(-L)), and M * exp(-L) is almost 1 }
  L.Hi := -Fdlibm.FdLog(M);
  L.Lo := 0.0;
  T.Hi := M;
  T.Lo := 0.0;
  T := DdMul(DdExp(L), T);
  L := DlSum(-L.Hi, (T.Hi - 1.0) + T.Lo);
  { log(X) }
  T.Hi := E;
  T.Lo := 0.0;
  L := DdAdd(DdMul(T, Log2), L);
  { far outside of what a Double holds }
  if System.Abs(Y) * System.Abs(L.Hi) > 2000.0 then
  begin
    if (Y > 0.0) = (L.Hi > 0.0) then
      Exit(LdexpImpl(1.0, 5000));
    Exit(0.0);
  end;
  T.Hi := Y;
  T.Lo := 0.0;
  T := DdMul(T, L);
  { e**T = 2**K * e**(T - K * log(2)) }
  K := System.Int(T.Hi / Log2.Hi);
  L.Hi := -K;
  L.Lo := 0.0;
  T := DdExp(DdAdd(T, DdMul(L, Log2)));
  Result := LdexpImpl(T.Hi, System.Trunc(K));
end;
{$ENDIF}

function PowImpl(X, Y: Double): Double;
var
  AX: Double;
begin
  if Math.IsNaN(Y) then
  begin
    { C99: pow(1, NaN) = 1, otherwise NaN }
    if (not Math.IsNaN(X)) and (X = 1.0) then
      Result := 1.0
    else
      Result := MakeNaN;
    Exit;
  end;
  if Math.IsNaN(X) then
  begin
    { even NaN to the power 0 is 1 }
    if Y = 0.0 then
      Result := 1.0
    else
      Result := X;
    Exit;
  end;
  if Y = 0.0 then
  begin
    Result := 1.0;
    Exit;
  end;
  { this is a division by zero }
  if IsFinite(Y) and (X = 0.0) and (Y < 0.0) then
    DomainError;
  { zero stays zero; only an odd whole power keeps the sign }
  if X = 0.0 then
  begin
    if (Y > 0.0) and (System.Frac(Y) = 0.0) and
      (System.Frac(Y * 0.5) <> 0.0) then
      Exit(X);
    if Y > 0.0 then
      Exit(0.0);
  end;
  { a root of a negative number }
  if IsFinite(X) and (X < 0.0) and IsFinite(Y) and
      (System.Frac(Y) <> 0.0) then
    DomainError;
  AX := System.Abs(X);
  if Math.IsInfinite(Y) or (System.Abs(Y) >= 9223372036854775808.0) then
  begin
    { always an even power; only 1 stays what it is }
    if AX = 1.0 then
      Exit(1.0);
    if (AX > 1.0) <> (Y > 0.0) then
      Exit(0.0);
    if IsFinite(X) and IsFinite(Y) then
      RangeError;
    Exit(PosInf);
  end;
  if (System.Frac(Y) = 0.0) and (X <> 0.0) and IsFinite(X) then
    Exit(WholePower(X, Y));
  if Math.IsInfinite(X) then
  begin
    if Y > 0.0 then
      Result := PosInf
    else
      Result := 0.0;
    { an odd power keeps the sign }
    if (X < 0.0) and (System.Frac(Y) = 0.0) and
      (System.Frac(Y * 0.5) <> 0.0) then
      Result := -Result;
    Exit;
  end;
  {$IFDEF FPC_HAS_TYPE_EXTENDED}
  Result := Math.Power(X, Y);
  {$ELSE}
  Result := FractionPower(X, Y);
  {$ENDIF}
  { an infinite result of normal numbers }
  if Math.IsInfinite(Result) and IsFinite(X) and IsFinite(Y) then
    RangeError;
end;

{ vector_norm of mathmodule.c: the root of the sum of the squares. Vec holds
  absolute values and Largest is the largest of them. The squares and their
  sum are kept in two parts, and a last step corrects the root. }
function VectorNorm(var Vec: array of Double; Largest: Double;
  FoundNaN: Boolean): Double;
const
  SmallestNormal = 2.2250738585072014e-308;
var
  X, H, Scale, CSum, Frac1, Frac2: Double;
  Mant: Math.Float;
  Pr: TDoubleLength;
  I, MaxE: Integer;

  { dl_fast_sum(csum, b), with the rest added to Frac2 }
  procedure AddUp(B: Double);
  var
    Sum: Double;
  begin
    Sum := CSum + B;
    Frac2 := Frac2 + ((CSum - Sum) + B);
    CSum := Sum;
  end;

begin
  { infinity wins even against NaN }
  if Math.IsInfinite(Largest) then
    Exit(Largest);
  if FoundNaN then
    Exit(MakeNaN);
  if (Largest = 0.0) or (Length(Vec) <= 1) then
    Exit(Largest);
  Math.Frexp(Largest, Mant, MaxE);
  if MaxE < -1023 then
  begin
    { the scale would overflow: make normal numbers of subnormal ones }
    for I := 0 to High(Vec) do
      Vec[I] := Vec[I] / SmallestNormal;
    Exit(SmallestNormal * VectorNorm(Vec,
      Largest / SmallestNormal, False));
  end;
  Scale := Math.Ldexp(1.0, -MaxE);
  CSum := 1.0;
  Frac1 := 0.0;
  Frac2 := 0.0;
  for I := 0 to High(Vec) do
  begin
    X := Vec[I] * Scale;               { lossless scaling }
    Pr := DlMul(X, X);                 { lossless squaring }
    AddUp(Pr.Hi);                      { lossless addition }
    Frac1 := Frac1 + Pr.Lo;            { lossy addition }
  end;
  H := System.Sqrt(CSum - 1.0 + (Frac1 + Frac2));
  Pr := DlMul(-H, H);
  AddUp(Pr.Hi);
  Frac1 := Frac1 + Pr.Lo;
  X := CSum - 1.0 + (Frac1 + Frac2);
  H := H + X / (2.0 * H);              { differential correction }
  Result := H / Scale;
end;

function HypotImpl(const Coordinates: array of Double): Double;
var
  Vec: TDoubleArray = nil;
  Largest: Double;
  I: Integer;
  FoundNaN: Boolean;
begin
  SetLength(Vec, Length(Coordinates));
  Largest := 0.0;
  FoundNaN := False;
  for I := 0 to High(Coordinates) do
  begin
    Vec[I] := System.Abs(Coordinates[I]);
    if Math.IsNaN(Vec[I]) then
      FoundNaN := True
    else if Vec[I] > Largest then
      Largest := Vec[I];
  end;
  Result := VectorNorm(Vec, Largest, FoundNaN);
end;

function Fabs(X: Double): Double;
begin
  Result := System.Abs(X);
end;

function Copysign(X, Y: Double): Double;
begin
  Result := System.Abs(X);
  if SignBit(Y) then
    Result := -Result;
end;

{ C fmod: the exact remainder of X / Y with the sign of X, by long
  division on the 53-bit significands (Math.FMod computes
  X - Y * Int(X / Y), which rounds). Callers exclude Y = 0, NaN and infinity. }
function ExactFMod(X, Y: Double): Double;
var
  QX, QY, MX, MY: QWord;
  EX, EY, K: Integer;
  AX, AY: Double;
  Neg: Boolean;

  { the significand M and the exponent E, with Q = M * 2^E }
  procedure Split(Q: QWord; out M: QWord; out E: Integer);
  begin
    E := Integer((Q shr 52) and $7FF);
    M := Q and QWord($000FFFFFFFFFFFFF);
    { a subnormal number: shift until the top bit is in its place }
    if E = 0 then
    begin
      E := 1;
      while (M and QWord($0010000000000000)) = 0 do
      begin
        M := M shl 1;
        Dec(E);
      end;
    end
    else
      { the top bit of a normal number is not stored }
      M := M or QWord($0010000000000000);
    { 1023 is the bias, 52 the bits behind the point }
    E := E - 1075;
  end;

begin
  AX := System.Abs(X);
  AY := System.Abs(Y);
  { X is smaller already, so X is the rest }
  if AX < AY then
    Exit(X);
  Neg := SignBit(X);
  Move(AX, QX, SizeOf(QX));
  Move(AY, QY, SizeOf(QY));
  Split(QX, MX, EX);
  Split(QY, MY, EY);
  { bring the exponent of X down to that of Y, keeping only the rest }
  while EX > EY do
  begin
    K := EX - EY;
    { 53 bits and 10 more just fit in 64 }
    if K > 10 then
      K := 10;
    MX := (MX mod MY) shl K;
    Dec(EX, K);
  end;
  MX := MX mod MY;
  { Math.Ldexp loses the smallest numbers where Extended is only a Double }
  Result := LdexpImpl(Double(MX), EY);
  { the rest has the sign of X }
  if Neg then
    Result := -Result;
end;

function FmodImpl(X, Y: Double): Double;
begin
  if Math.IsNaN(X) or Math.IsNaN(Y) then
  begin
    Result := MakeNaN;
    Exit;
  end;
  if (Y = 0.0) or Math.IsInfinite(X) then
    DomainError;
  { all numbers are smaller, so nothing is taken away }
  if Math.IsInfinite(Y) then
  begin
    Result := X;
    Exit;
  end;
  Result := ExactFMod(X, Y);
end;

function RemainderImpl(X, Y: Double): Double;
var
  AbsX, AbsY, M, C: Double;
begin
  if Math.IsNaN(X) or Math.IsNaN(Y) then
  begin
    Result := MakeNaN;
    Exit;
  end;
  if (Y = 0.0) or Math.IsInfinite(X) then
    DomainError;
  if Math.IsInfinite(Y) then
  begin
    Result := X;
    Exit;
  end;
  { m_remainder in mathmodule.c; every step here is exact }
  AbsX := System.Abs(X);
  AbsY := System.Abs(Y);
  M := ExactFMod(AbsX, AbsY);
  { the distance to the next multiple }
  C := AbsY - M;
  { go to the nearer one }
  if M < C then
    Result := M
  else if M > C then
    Result := -C
  else
    { both are equally near: take the even multiple }
    Result := M - 2.0 * ExactFMod(0.5 * (AbsX - M), AbsY);
  if SignBit(X) then
    Result := -Result;
end;

const
  { rounded to a Double, as in C }
  DEG_TO_RAD: Double = 0.017453292519943295;
  RAD_TO_DEG: Double = 57.29577951308232;

function DegreesImpl(X: Double): Double;
begin
  Result := X * RAD_TO_DEG;
end;

function RadiansImpl(X: Double): Double;
begin
  Result := X * DEG_TO_RAD;
end;

// ---- Special functions -------------------------------------------------

function ErfImpl(X: Double): Double;
begin
  Result := Fdlibm.FdErf(X);
end;

function ErfcImpl(X: Double): Double;
begin
  Result := Fdlibm.FdErfc(X);
end;

{ Lanczos' formula for the gamma function as CPython uses it: the parameters
  are those of the Boost library }
const
  LANCZOS_G = 6.024680040776729583740234375;
  LANCZOS_G_MINUS_HALF = 5.524680040776729583740234375;
  LANCZOS_NUM: array[0..12] of Double = (
    23531376880.410759688572007674451636754734846804940,
    42919803642.649098768957899047001988850926355848959,
    35711959237.355668049440185451547166705960488635843,
    17921034426.037209699919755754458931112671403265390,
    6039542586.3520280050642916443072979210699388420708,
    1439720407.3117216736632230727949123939715485786772,
    248874557.86205415651146038641322942321632125127801,
    31426415.585400194380614231628318205362874684987640,
    2876370.6289353724412254090516208496135991145378768,
    186056.26539522349504029498971604569928220784236328,
    8071.6720023658162106380029022722506138218516325024,
    210.82427775157934587250973392071336271166969580291,
    2.5066282746310002701649081771338373386264310793408);
  { the denominator is X * (X + 1) * ... * (X + 11) }
  LANCZOS_DEN: array[0..12] of Double = (
    0.0, 39916800.0, 120543840.0, 150917976.0, 105258076.0, 45995730.0,
    13339535.0, 2637558.0, 357423.0, 32670.0, 1925.0, 66.0, 1.0);
  { the gamma function for 1 to 23 }
  GAMMA_INTEGRAL: array[1..23] of Double = (
    1.0, 1.0, 2.0, 6.0, 24.0, 120.0, 720.0, 5040.0, 40320.0, 362880.0,
    3628800.0, 39916800.0, 479001600.0, 6227020800.0, 87178291200.0,
    1307674368000.0, 20922789888000.0, 355687428096000.0,
    6402373705728000.0, 121645100408832000.0, 2432902008176640000.0,
    51090942171709440000.0, 1124000727777607680000.0);
  LOG_PI = 1.144729885849400174143427351353058711647;

{ sin(pi * X), right also for X near a whole number (m_sinpi) }
function SinPi(X: Double): Double;
var
  Y: Double;
begin
  Y := ExactFMod(System.Abs(X), 2.0);
  { the quarter of a turn that is nearest; Python rounds half away from 0 }
  case System.Trunc(2.0 * Y + 0.5) of
    0: Result := SinImpl(Pi * Y);
    1: Result := CosImpl(Pi * (Y - 0.5));
    { not -sin(pi * (Y - 1)): that would give -0.0 for 1 }
    2: Result := SinImpl(Pi * (1.0 - Y));
    3: Result := -CosImpl(Pi * (Y - 1.5));
  else
    Result := SinImpl(Pi * (Y - 2.0));
  end;
  if SignBit(X) then
    Result := -Result;
end;

{ the sum of Lanczos for X above 0 (lanczos_sum) }
function LanczosSum(X: Double): Double;
var
  Num, Den: Double;
  I: Integer;
begin
  Num := 0.0;
  Den := 0.0;
  { for large X the plain way could overflow: then count in 1 / X }
  if X < 5.0 then
    for I := 12 downto 0 do
    begin
      Num := Num * X + LANCZOS_NUM[I];
      Den := Den * X + LANCZOS_DEN[I];
    end
  else
    for I := 0 to 12 do
    begin
      Num := Num / X + LANCZOS_NUM[I];
      Den := Den / X + LANCZOS_DEN[I];
    end;
  Result := Num / Den;
end;

{ m_tgamma }
function GammaImpl(X: Double): Double;
var
  AbsX, Y, Z, Q, SqrtPow: Double;
begin
  if not IsFinite(X) then
  begin
    { NaN stays NaN, infinity stays infinity }
    if Math.IsNaN(X) or (X > 0.0) then
      Exit(X);
    DomainError;
  end;
  { the curve has poles at 0 and at all negative whole numbers }
  if X = 0.0 then
    DomainError;
  if System.Frac(X) = 0.0 then
  begin
    if X < 0.0 then
      DomainError;
    if X <= High(GAMMA_INTEGRAL) then
      Exit(GAMMA_INTEGRAL[System.Trunc(X)]);
  end;
  AbsX := System.Abs(X);
  { tiny arguments: gamma(x) is about 1 / x }
  if AbsX < 1e-20 then
  begin
    { 1 / X would be infinite }
    if AbsX <= 5.562684646268003e-309 then
      RangeError;
    Exit(1.0 / X);
  end;
  { large arguments: too large for a Double, or 0 with a sign }
  if AbsX > 200.0 then
  begin
    if X > 0.0 then
      RangeError;
    Exit(0.0 / SinPi(X));
  end;
  Y := AbsX + LANCZOS_G_MINUS_HALF;
  { the error of this sum }
  if AbsX > LANCZOS_G_MINUS_HALF then
  begin
    Q := Y - AbsX;
    Z := Q - LANCZOS_G_MINUS_HALF;
  end
  else
  begin
    Q := Y - LANCZOS_G_MINUS_HALF;
    Z := Q - AbsX;
  end;
  Z := Z * LANCZOS_G / Y;
  if X < 0.0 then
  begin
    { the mirror rule leads to the positive side }
    Result := -Pi / SinPi(AbsX) / AbsX * ExpImpl(Y) / LanczosSum(AbsX);
    Result := Result - Z * Result;
    if AbsX < 140.0 then
      Result := Result / PowImpl(Y, AbsX - 0.5)
    else
    begin
      { in two steps, as the whole power would overflow }
      SqrtPow := PowImpl(Y, AbsX / 2.0 - 0.25);
      Result := Result / SqrtPow;
      Result := Result / SqrtPow;
    end;
  end
  else
  begin
    Result := LanczosSum(AbsX) / ExpImpl(Y);
    Result := Result + Z * Result;
    if AbsX < 140.0 then
      Result := Result * PowImpl(Y, AbsX - 0.5)
    else
    begin
      SqrtPow := PowImpl(Y, AbsX / 2.0 - 0.25);
      Result := Result * SqrtPow;
      Result := Result * SqrtPow;
    end;
  end;
  if Math.IsInfinite(Result) then
    RangeError;
end;

{ m_lgamma }
function LgammaImpl(X: Double): Double;
var
  AbsX: Double;
begin
  if not IsFinite(X) then
  begin
    if Math.IsNaN(X) then
      Exit(X);
    Exit(PosInf);
  end;
  if (System.Frac(X) = 0.0) and (X <= 2.0) then
  begin
    { the poles }
    if X <= 0.0 then
      DomainError;
    { lgamma(1) = lgamma(2) = 0 }
    Exit(0.0);
  end;
  AbsX := System.Abs(X);
  if AbsX < 1e-20 then
    Exit(-LogImpl(AbsX));
  { LogImpl rounds each step to a Double, as C does }
  Result := LogImpl(LanczosSum(AbsX)) - LANCZOS_G;
  Result := Result + (AbsX - 0.5) *
    (LogImpl(AbsX + LANCZOS_G - 0.5) - 1.0);
  if X < 0.0 then
    { the mirror rule leads to the positive side }
    Result := LOG_PI - LogImpl(System.Abs(SinPi(AbsX))) -
      LogImpl(AbsX) - Result;
  if Math.IsInfinite(Result) then
    RangeError;
end;

function CbrtImpl(X: Double): Double;
begin
  Result := Fdlibm.FdCbrt(X);
end;

// ---- Integer-valued functions -------------------------------------------

{ the errors of int(x) for a float }
procedure CheckWhole(X: Double);
begin
  if Math.IsNaN(X) then
    ValueError('cannot convert float NaN to integer');
  if Math.IsInfinite(X) then
    OverflowError('cannot convert float infinity to integer');
end;

function Ceil(X: Double): Int64;
begin
  CheckWhole(X);
  { the result must fit into an Int64 }
  if (X >= 9223372036854775808.0) or (X < -9223372036854775808.0) then
    RangeError;
  Result := Math.Ceil64(X);
end;

function Floor(X: Double): Int64;
begin
  CheckWhole(X);
  if (X >= 9223372036854775808.0) or (X < -9223372036854775808.0) then
    RangeError;
  Result := Math.Floor64(X);
end;

function Trunc(X: Double): Int64;
begin
  CheckWhole(X);
  if (X >= 9223372036854775808.0) or (X < -9223372036854775808.0) then
    RangeError;
  { the smallest number would look like an error to the processor }
  if X = -9223372036854775808.0 then
    Exit(Low(Int64));
  Result := System.Trunc(X);
end;

function Factorial(N: Int64): Int64;
var
  I: Integer;
begin
  if N < 0 then
    ValueError('factorial() not defined for negative values');
  { 21! does not fit }
  if N > 20 then
    RangeError;
  Result := 1;
  for I := 2 to Integer(N) do
    Result := Result * I;
end;

{ the checks of comb and perm }
procedure CheckCounts(NIsNegative, KIsNegative: Boolean);
begin
  if NIsNegative then
    ValueError('n must be a non-negative integer');
  if KIsNegative then
    ValueError('k must be a non-negative integer');
end;

{ A * B, or an error where it does not fit }
function MulChecked(A, B: UInt64): UInt64;
begin
  if (B <> 0) and (A > UInt64(High(Int64)) div B) then
    RangeError;
  Result := A * B;
end;

function Comb(N, K: Int64): Int64;
var
  Acc, G, I: UInt64;
begin
  CheckCounts(N < 0, K < 0);
  if K > N then
    Exit(0);
  { choosing few is the same as leaving few out }
  if K > N - K then
    K := N - K;
  Acc := 1;
  I := 1;
  while I <= UInt64(K) do
  begin
    { Acc * (N - K + I) / I without a rest: shorten the fraction first, so
      that only a result that is too large overflows }
    G := GcdUInt64(Acc, I);
    Acc := MulChecked(Acc div G, (UInt64(N - K) + I) div (I div G));
    Inc(I);
  end;
  Result := Int64(Acc);
end;

function Perm(N, K: Int64): Int64;
var
  Acc: UInt64;
  I: Int64;
begin
  CheckCounts(N < 0, K < 0);
  if K > N then
    Exit(0);
  Acc := 1;
  I := 0;
  while I < K do
  begin
    Acc := MulChecked(Acc, UInt64(N - I));
    Inc(I);
  end;
  Result := Int64(Acc);
end;

function Perm(N: Int64): Int64;
begin
  Result := Factorial(N);
end;

function Gcd(A, B: Int64): Int64;
begin
  Result := Int64FromUInt64Checked(GcdUInt64(Magnitude(A), Magnitude(B)));
end;

function GcdAll(const Values: array of Int64): Int64;
var
  G: UInt64;
  I: Integer;
begin
  { 0 is neutral: the first number stays as it is }
  G := 0;
  for I := 0 to High(Values) do
    G := GcdUInt64(G, Magnitude(Values[I]));
  Result := Int64FromUInt64Checked(G);
end;

function LcmValue(A, B: UInt64): UInt64;
var
  G: UInt64;
begin
  if (A = 0) or (B = 0) then
  begin
    Result := 0;
    Exit;
  end;
  G := GcdUInt64(A, B);
  { divide first, so that it fits as long as possible }
  A := A div G;
  if A > High(UInt64) div B then
    RangeError;
  Result := A * B;
end;

function Lcm(A, B: Int64): Int64;
begin
  Result := Int64FromUInt64Checked(
    LcmValue(Magnitude(A), Magnitude(B)));
end;

function LcmAll(const Values: array of Int64): Int64;
var
  L: UInt64;
  I: Integer;
begin
  { 1 is neutral here }
  L := 1;
  for I := 0 to High(Values) do
    L := LcmValue(L, Magnitude(Values[I]));
  Result := Int64FromUInt64Checked(L);
end;

function Isqrt(N: Int64): Int64;
var
  X, Y, UN: UInt64;
begin
  if N < 0 then
    ValueError('isqrt() argument must be nonnegative');
  UN := UInt64(N);
  { Integer Newton iteration: exact on every platform
    (Extended is 80-bit on x86 but only Double on ARM,
    where float correction loops lose precision). }
  if UN < 2 then
    Exit(N);
  X := UN;
  Y := (X + 1) div 2;
  while Y < X do
  begin
    X := Y;
    Y := (X + UN div X) div 2;
  end;
  Result := Int64(X);
end;

// ---- frexp / ldexp / modf / nextafter / ulp ----------------------------

procedure FrexpImpl(X: Double; out Mantissa: Double; out Exponent: Integer);
const
  FRACTION = QWord($000FFFFFFFFFFFFF);
  HIDDEN = QWord($0010000000000000);
var
  Bits: QWord;
  Field: Integer;
begin
  { by the bits, as the routine of the unit Math loses the sign of the
    smallest numbers where Extended is Double }
  Mantissa := X;
  Exponent := 0;
  Move(X, Bits, SizeOf(Bits));
  Field := Integer((Bits shr 52) and $7FF);
  Bits := Bits and FRACTION;
  { infinity and NaN }
  if Field = $7FF then
    Exit;
  if Field = 0 then
  begin
    { a zero of either sign }
    if Bits = 0 then
      Exit;
    { a subnormal number: move its first digit to where others have it }
    Field := 1;
    while Bits and HIDDEN = 0 do
    begin
      Bits := Bits shl 1;
      Dec(Field);
    end;
  end;
  Exponent := Field - 1022;
  { the exponent of a number from 0.5 to below 1 }
  Bits := (Bits and FRACTION) or (QWord(1022) shl 52);
  Move(Bits, Mantissa, SizeOf(Mantissa));
  Mantissa := Copysign(Mantissa, X);
end;

{ Exact power of two for -512 <= E <= 512, built from bits. }
function PowerOfTwo(E: Integer): Double;
var
  Bits: QWord;
begin
  { only the exponent is set, all other bits are 0 }
  Bits := QWord(E + 1023) shl 52;
  Move(Bits, Result, SizeOf(Result));
end;

{ X * 2**I, rounded once }
function LdexpImpl(X: Double; I: Int64): Double;
var
  M: Double;
  E: Integer;
begin
  if (not IsFinite(X)) or (X = 0.0) then
    Exit(X);
  FrexpImpl(X, M, E);
  { more than this changes nothing; I + E must not overflow }
  if I > 10000 then
    I := 10000
  else if I < -10000 then
    I := -10000;
  I := I + E;
  if I > 1024 then
    RangeError;
  { M is at least 0.5, so this is less than half of the smallest number }
  if I < -1074 then
    Exit(Copysign(0.0, X));
  if I = 1024 then
    Exit(M * 2.0 * PowerOfTwo(1023));
  if I >= -1021 then
    Exit(M * PowerOfTwo(Integer(I)));
  { a subnormal result: only the last step rounds }
  Result := M * PowerOfTwo(-1021) * PowerOfTwo(Integer(I) + 1021);
end;

procedure ModfImpl(X: Double; out FracPart: Double; out IntPart: Double);
begin
  { infinity has no part behind the point, NaN is NaN twice }
  IntPart := X;
  FracPart := X;
  if Math.IsNaN(X) then
    Exit;
  if IsFinite(X) then
  begin
    IntPart := Copysign(System.Int(X), X);
    FracPart := X - IntPart;
  end
  else
    FracPart := 0.0;
  { both have the sign of X, also for 0 }
  FracPart := Copysign(FracPart, X);
end;

function NextafterImpl(X, Y: Double): Double;
var
  Bits: QWord;
  IncMag: Boolean;
begin
  if Math.IsNaN(X) then
  begin
    Result := X;
    Exit;
  end;
  if Math.IsNaN(Y) then
  begin
    Result := Y;
    Exit;
  end;
  if X = Y then
  begin
    Result := Y;
    Exit;
  end;
  { the smallest numbers on both sides of zero }
  if X = 0.0 then
  begin
    Bits := 1;
    if SignBit(Y) then
      Bits := Bits or QWord($8000000000000000);
    Move(Bits, Result, SizeOf(Result));
    Exit;
  end;
  { away from zero or toward it }
  IncMag := ((X > 0) and (Y > X)) or ((X < 0) and (Y < X));
  Move(X, Bits, SizeOf(Bits));
  { neighbours differ by one in their bits }
  if IncMag then
    Bits := Bits + 1
  else
    Bits := Bits - 1;
  Move(Bits, Result, SizeOf(Result));
end;

function UlpImpl(X: Double): Double;
var
  Bits: QWord;
  Mantissa: Double;
  Exponent: Integer;
begin
  if Math.IsNaN(X) then
  begin
    Result := X;
    Exit;
  end;
  if Math.IsInfinite(X) then
  begin
    Result := PosInf;
    Exit;
  end;
  if (X = 0.0) or (System.Abs(X) <
      2.2250738585072014e-308) then
  begin
    { zero and subnormals: spacing is the smallest subnormal }
    Bits := 1;
    Move(Bits, Result, SizeOf(Result));
    Exit;
  end;
  { the size of the last of the 53 bits }
  Frexp(System.Abs(X), Mantissa, Exponent);
  Result := Ldexp(1.0, Exponent - 53);
end;

// ---- isclose ------------------------------------------------------------

function IsCloseImpl(A, B: Double; RelTol: Double; AbsTol: Double): Boolean;
var
  Diff: Double;

  { Diff <= Limit, where NaN is a limit that nothing is below }
  function Within(Limit: Double): Boolean;
  begin
    Result := (not Math.IsNaN(Limit)) and (Diff <= System.Abs(Limit));
  end;

begin
  { also a test against a mistake in the call }
  if ((not Math.IsNaN(RelTol)) and (RelTol < 0.0)) or
    ((not Math.IsNaN(AbsTol)) and (AbsTol < 0.0)) then
    ValueError('tolerances must be non-negative');
  { NaN is close to nothing }
  if Math.IsNaN(A) or Math.IsNaN(B) then
    Exit(False);
  { also for two equal infinities }
  if A = B then
    Exit(True);
  if Math.IsInfinite(A) or Math.IsInfinite(B) then
    Exit(False);
  Diff := System.Abs(B - A);
  Result := Within(RelTol * B) or Within(RelTol * A) or Within(AbsTol);
end;

// ---- fsum (mathmodule.c Shewchuk implementation, with specials) -----------

function FsumImpl(const Data: array of Double): Double;
var
  Partials: TDoubleArray = nil;
  HasPosInf, HasNegInf, SawNaN: Boolean;
  X, Y, Hi, Yr, Lo, T: Double;
  LoBits: QWord;
  I, J, K, N, W: Integer;
begin
  try
  { the parts of the sum, which do not overlap }
  SetLength(Partials, 16);
  K := 0;
  { Special values are tracked as flags, not accumulated in floating
    point: InfSum + (-Inf) traps EInvalidOp in FPC arithmetic. }
  HasPosInf := False;
  HasNegInf := False;
  SawNaN := False;
  for I := 0 to High(Data) do
  begin
    X := Data[I];
    if not IsFinite(X) then
    begin
      { CPython folds non-finite values into the special sums and resets
        the partials; skipping the loop is observably identical and
        avoids NaN comparisons (which trap EInvalidOp in FPC). }
      if Math.IsNaN(X) then
        SawNaN := True
      else if X > 0 then
        HasPosInf := True
      else
        HasNegInf := True;
      K := 0;
      Continue;
    end;
    { the new number goes through all parts }
    W := 0;
    N := K;
    for J := 0 to N - 1 do
    begin
      Y := Partials[J];
      { the bigger one first, so the lost rest is exact }
      if System.Abs(X) < System.Abs(Y) then
      begin
        T := X;
        X := Y;
        Y := T;
      end;
      try
        Hi := X + Y;
      except
        on EOverflow do
        begin
          if X < 0 then
            Hi := -PosInf
          else
            Hi := PosInf;
        end;
      end;
      { what the addition has lost }
      Yr := Hi - X;
      Lo := Y - Yr;
      { Lo <> 0.0 would trap if Lo is NaN (possible on the overflow
        path); test the magnitude bits instead. }
      Move(Lo, LoBits, SizeOf(LoBits));
      if (LoBits and QWord($7FFFFFFFFFFFFFFF)) <> 0 then
      begin
        { the rest becomes a part of its own }
        Partials[W] := Lo;
        Inc(W);
      end;
      X := Hi;
    end;
    { fewer parts than before are possible }
    K := W;
    if X <> 0.0 then
    begin
      if not IsFinite(X) then
      begin
        { Reachable only via Hi overflow from finite inputs (non-finite
          inputs take the early branch above). }
        OverflowError('intermediate overflow in fsum');
      end
      else
      begin
        if K >= Length(Partials) then
          SetLength(Partials, Length(Partials) * 2);
        Partials[K] := X;
        Inc(K);
      end;
    end;
  end;
  if HasPosInf and HasNegInf then
    ValueError('-inf + inf in fsum');
  { NaN wins against infinity }
  if SawNaN then
  begin
    Result := MakeNaN;
    Exit;
  end;
  if HasPosInf then
  begin
    Result := PosInf;
    Exit;
  end;
  if HasNegInf then
  begin
    Result := -PosInf;
    Exit;
  end;
  Result := 0.0;
  Lo := 0.0;
  if K > 0 then
  { add from the biggest part down }
  begin
    Dec(K);
    Result := Partials[K];
    while K > 0 do
    begin
      Dec(K);
      X := Result;
      Y := Partials[K];
      try
        Hi := X + Y;
      except
        on EOverflow do
        begin
          if X < 0 then
            Hi := -PosInf
          else
            Hi := PosInf;
        end;
      end;
      Yr := Hi - X;
      Lo := Y - Yr;
      Result := Hi;
      Move(Lo, LoBits, SizeOf(LoBits));
      { the rest is not zero, so the smaller parts matter no more }
      if (LoBits and QWord($7FFFFFFFFFFFFFFF)) <> 0 then
        Break;
    end;
    { it was just half, and a smaller part tells the direction }
    if (K > 0) and (((Lo < 0.0) and (Partials[K - 1] < 0.0)) or
        ((Lo > 0.0) and (Partials[K - 1] > 0.0))) then
    begin
      Y := Lo * 2.0;
      try
        X := Result + Y;
      except
        on EOverflow do
          X := Result;
      end;
      Yr := X - Result;
      { only when the step is exact }
      if Y = Yr then
        Result := X;
    end;
  end;
  except
    on EOverflow do
      OverflowError('intermediate overflow in fsum');
  end;
end;

function SumProdImpl(const X, Y: array of Double): Double;
var
  Total, Next: TTripleLength;
  InTriple: Boolean;
  I: Integer;
begin
  if Length(X) <> Length(Y) then
    ValueError('Inputs are not the same length');
  Total := Default(TTripleLength);
  Result := 0.0;
  InTriple := True;
  for I := 0 to High(X) do
  begin
    if InTriple then
    begin
      Next := TlFma(X[I], Y[I], Total);
      if IsFinite(Next.Hi) then
      begin
        Total := Next;
        Continue;
      end;
      { infinity or NaN: from here on Python adds plain products }
      InTriple := False;
      Result := Result + TlToD(Total);
    end;
    Result := Result + X[I] * Y[I];
  end;
  if InTriple then
    Result := Result + TlToD(Total);
end;

function ProdImpl(const Data: array of Double; Start: Double): Double;
var
  I: Integer;
begin
  Result := Start;
  { too large a product becomes infinite, as in Python }
  for I := 0 to High(Data) do
    Result := Result * Data[I];
end;

function DistImpl(const P, Q: array of Double): Double;
var
  Diffs: TDoubleArray = nil;
  Largest: Double;
  I: Integer;
  FoundNaN: Boolean;
begin
  if Length(P) <> Length(Q) then
    ValueError('both points must have the same number of dimensions');
  SetLength(Diffs, Length(P));
  Largest := 0.0;
  FoundNaN := False;
  for I := 0 to High(P) do
  begin
    Diffs[I] := System.Abs(P[I] - Q[I]);
    { remember it, but go on }
    if Math.IsNaN(Diffs[I]) then
      FoundNaN := True
    else if Diffs[I] > Largest then
      Largest := Diffs[I];
  end;
  Result := VectorNorm(Diffs, Largest, FoundNaN);
end;

{ ---- FP-trap-scoped public wrappers ---- }

function Sqrt(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  { the calls below may raise errors of the processor }
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := SqrtImpl(X);
  finally
    { no old error may show up later }
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Sin(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    { sin(-0.0) is -0.0: the RTL and the sum in SinImpl lose the
      sign of zero, and libm, which C calls, keeps it. Inside the
      mask, so that the comparison cannot trap on a NaN. }
    if X = 0.0 then
      Exit(X);
    Result := SinImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Cos(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := CosImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Tan(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    { tan(-0.0) is -0.0: the RTL loses the sign of zero, and libm,
      which C calls, keeps it. Inside the mask, so that the
      comparison cannot trap on a NaN. }
    if X = 0.0 then
      Exit(X);
    Result := TanImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Asin(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := AsinImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Acos(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := AcosImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Atan(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := AtanImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Atan2(Y, X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := Atan2Impl(Y, X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Sinh(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := SinhImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Cosh(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := CoshImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Tanh(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := TanhImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Asinh(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := AsinhImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Acosh(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := AcoshImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Atanh(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := AtanhImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Exp(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := ExpImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Exp2(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := Exp2Impl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Expm1(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := Expm1Impl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Log(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := LogImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Log2(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := Log2Impl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Log10(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := Log10Impl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Log1p(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := Log1pImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Pow(X, Y: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := PowImpl(X, Y);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Hypot(const Coordinates: array of Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := HypotImpl(Coordinates);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Fmod(X, Y: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := FmodImpl(X, Y);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Remainder(X, Y: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := RemainderImpl(X, Y);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Degrees(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := DegreesImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Radians(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := RadiansImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Erf(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := ErfImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Erfc(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := ErfcImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Gamma(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := GammaImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Lgamma(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := LgammaImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Cbrt(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := CbrtImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

procedure Frexp(X: Double; out Mantissa: Double; out Exponent: Integer);
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    FrexpImpl(X, Mantissa, Exponent);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Ldexp(X: Double; I: Int64): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := LdexpImpl(X, I);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

procedure Modf(X: Double; out FracPart: Double; out IntPart: Double);
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    ModfImpl(X, FracPart, IntPart);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Nextafter(X, Y: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := NextafterImpl(X, Y);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Ulp(X: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := UlpImpl(X);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function IsClose(A, B: Double; RelTol: Double ;
  AbsTol: Double ): Boolean;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := IsCloseImpl(A, B, RelTol, AbsTol);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Fsum(const Data: array of Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := FsumImpl(Data);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function SumProd(const X, Y: array of Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := SumProdImpl(X, Y);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Prod(const Data: array of Double; Start: Double ): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := ProdImpl(Data, Start);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Dist(const P, Q: array of Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := DistImpl(P, Q);
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Hypot(X, Y: Double): Double;
begin
  Result := Hypot([X, Y]);
end;

function Nextafter(X, Y: Double; Steps: Int64): Double;
var
  UX, UY, AX, AY, N: QWord;
const
  SignBitOnly = QWord($8000000000000000);
begin
  if Steps < 0 then
    ValueError('steps must be a non-negative integer');
  if (Steps = 0) or Math.IsNaN(X) then
    Exit(X);
  if Math.IsNaN(Y) then
    Exit(Y);
  N := QWord(Steps);
  Move(X, UX, SizeOf(UX));
  Move(Y, UY, SizeOf(UY));
  if UX = UY then
    Exit(X);
  { read as whole numbers, the bits of neighbours differ by one }
  AX := UX and not SignBitOnly;
  AY := UY and not SignBitOnly;
  if ((UX xor UY) and SignBitOnly) <> 0 then
  begin
    { opposite signs: through zero }
    if AX + AY <= N then
      UX := UY
    else if AX < N then
      UX := (UY and SignBitOnly) or (N - AX)
    else
      UX := UX - N;
  end
  else if AX > AY then
  begin
    if AX - AY >= N then
      UX := UX - N
    else
      UX := UY;
  end
  else if AY - AX >= N then
    UX := UX + N
  else
    UX := UY;
  Move(UX, Result, SizeOf(Result));
end;

function Nextafter(X, Y: Double; const Steps: BigNum.TBigNum): Double;
var
  N: Int64;
begin
  if BigNum.BigTryToInt64(Steps, N) then
    Exit(Nextafter(X, Y, N));
  if Steps.Negative then
    ValueError('steps must be a non-negative integer');
  { in two parts; no two numbers are further apart than twice this }
  if not BigNum.BigTryToInt64(BigNum.BigSub(Steps,
    BigNum.BigFromInt64(High(Int64))), N) then
    N := High(Int64);
  Result := Nextafter(Nextafter(X, Y, High(Int64)), Y, N);
end;

// ---- Whole numbers of any size --------------------------------------------

function BigCeil(X: Double): BigNum.TBigNum;
begin
  CheckWhole(X);
  { from here on every number is whole }
  if System.Abs(X) >= 9007199254740992.0 then
    Exit(BigNum.BigFromDoubleExact(X));
  Result := BigNum.BigFromInt64(Ceil(X));
end;

function BigFloor(X: Double): BigNum.TBigNum;
begin
  CheckWhole(X);
  if System.Abs(X) >= 9007199254740992.0 then
    Exit(BigNum.BigFromDoubleExact(X));
  Result := BigNum.BigFromInt64(Floor(X));
end;

function BigTrunc(X: Double): BigNum.TBigNum;
begin
  CheckWhole(X);
  if System.Abs(X) >= 9007199254740992.0 then
    Exit(BigNum.BigFromDoubleExact(X));
  Result := BigNum.BigFromInt64(Trunc(X));
end;

{ the number of bits without the zeros at the top }
function BitLength(N: UInt64): Integer;
begin
  Result := 0;
  if N <> 0 then
    Result := BsrQWord(N) + 1;
end;

{ the product of Start, Start + 2, ... below Stop, both odd. The halves are
  of about the same size, which is fastest (factorial_partial_product) }
function OddProduct(Start, Stop: UInt64; MaxBits: Integer): BigNum.TBigNum;
var
  Total, J, Midpoint, Operands: UInt64;
begin
  Operands := (Stop - Start) div 2;
  if (Operands <= 64) and (Integer(Operands) * MaxBits <= 64) then
  begin
    { this fits into 64 bits }
    Total := Start;
    J := Start + 2;
    while J < Stop do
    begin
      Total := Total * J;
      J := J + 2;
    end;
    Exit(BigNum.BigFromUInt64(Total));
  end;
  Midpoint := (Start + Operands) or 1;
  Result := BigNum.BigMul(
    OddProduct(Start, Midpoint, BitLength(Midpoint - 2)),
    OddProduct(Midpoint, Stop, MaxBits));
end;

{ N! without its factors of two: the product of the odd numbers up to N, of
  those up to N / 2, up to N / 4 and so on (factorial_odd_part) }
function FactorialOddPart(N: UInt64): BigNum.TBigNum;
var
  I: Integer;
  V, Lower, Upper: UInt64;
  Inner: BigNum.TBigNum;
begin
  Inner := BigNum.BigFromInt64(1);
  Result := Inner;
  Upper := 3;
  for I := BitLength(N) - 2 downto 0 do
  begin
    V := N shr I;
    if V <= 2 then
      Continue;
    Lower := Upper;
    { the least odd number above V }
    Upper := (V + 1) or 1;
    Inner := BigNum.BigMul(Inner,
      OddProduct(Lower, Upper, BitLength(Upper - 2)));
    Result := BigNum.BigMul(Result, Inner);
  end;
end;

function BigFactorial(N: Int64): BigNum.TBigNum;
begin
  if N <= 20 then
    { the message for negative numbers comes from there, too }
    Exit(BigNum.BigFromInt64(Factorial(N)));
  { the factors of two are N less the number of its bits }
  Result := BigNum.BigShl(FactorialOddPart(UInt64(N)),
    UInt32(N - PopCnt(QWord(N))));
end;

function BigFactorial(const N: BigNum.TBigNum): BigNum.TBigNum;
var
  Small: Int64;
begin
  if not BigNum.BigTryToInt64(N, Small) then
  begin
    if not N.Negative then
      OverflowError('factorial() argument should not exceed ' +
        IntToStr(High(Int64)));
    Small := -1;
  end;
  Result := BigFactorial(Small);
end;

{ perm_comb: P(n, k) = P(n, j) * P(n - j, k - j), and
  C(n, k) = C(n, j) * C(n - j, k - j) / C(k, j) }
function PermComb(const N: BigNum.TBigNum; K: Int64;
  IsComb: Boolean): BigNum.TBigNum;
var
  J: Int64;
  Product, Rest: BigNum.TBigNum;
begin
  if K = 0 then
    Exit(BigNum.BigFromInt64(1));
  if K = 1 then
    Exit(N);
  J := K div 2;
  Product := BigNum.BigMul(PermComb(N, J, IsComb), PermComb(
    BigNum.BigSub(N, BigNum.BigFromInt64(J)), K - J, IsComb));
  if not IsComb then
    Exit(Product);
  BigNum.BigFloorDivMod(Product,
    PermComb(BigNum.BigFromInt64(K), J, True), Result, Rest);
end;

function BigComb(const N, K: BigNum.TBigNum): BigNum.TBigNum;
var
  Few: BigNum.TBigNum;
  Count: Int64;
begin
  CheckCounts(N.Negative, K.Negative);
  { choosing few is the same as leaving few out }
  Few := BigNum.BigSub(N, K);
  if Few.Negative then
    Exit(BigNum.BigZero);
  if BigNum.BigCompare(K, Few) <= 0 then
    Few := K;
  if not BigNum.BigTryToInt64(Few, Count) then
    OverflowError('min(n - k, k) must not exceed ' + IntToStr(High(Int64)));
  Result := PermComb(N, Count, True);
end;

function BigComb(N, K: Int64): BigNum.TBigNum;
begin
  Result := BigComb(BigNum.BigFromInt64(N), BigNum.BigFromInt64(K));
end;

function BigPerm(const N, K: BigNum.TBigNum): BigNum.TBigNum;
var
  Count: Int64;
begin
  CheckCounts(N.Negative, K.Negative);
  if BigNum.BigCompare(N, K) < 0 then
    Exit(BigNum.BigZero);
  if not BigNum.BigTryToInt64(K, Count) then
    OverflowError('k must not exceed ' + IntToStr(High(Int64)));
  Result := PermComb(N, Count, False);
end;

function BigPerm(N, K: Int64): BigNum.TBigNum;
begin
  Result := BigPerm(BigNum.BigFromInt64(N), BigNum.BigFromInt64(K));
end;

function BigPerm(N: Int64): BigNum.TBigNum;
begin
  Result := BigFactorial(N);
end;

function BigGcdAll(const Values: array of BigNum.TBigNum): BigNum.TBigNum;
var
  I: Integer;
begin
  { 0 is neutral: the first number stays as it is }
  Result := BigNum.BigZero;
  for I := 0 to High(Values) do
    Result := BigNum.BigGCD(Result, Values[I]);
end;

function BigLcmAll(const Values: array of BigNum.TBigNum): BigNum.TBigNum;
var
  I: Integer;
  Q, Rest: BigNum.TBigNum;
begin
  { 1 is neutral here }
  Result := BigNum.BigFromInt64(1);
  for I := 0 to High(Values) do
  begin
    if BigNum.BigIsZero(Values[I]) then
      Exit(BigNum.BigZero);
    BigNum.BigFloorDivMod(Result, BigNum.BigGCD(Result, Values[I]), Q, Rest);
    Result := BigNum.BigAbs(BigNum.BigMul(Q, Values[I]));
  end;
end;

function BigIsqrt(const N: BigNum.TBigNum): BigNum.TBigNum;
begin
  if N.Negative then
    ValueError('isqrt() argument must be nonnegative');
  Result := BigNum.BigISqrt(N);
end;

function BigSumProd(const P, Q: array of BigNum.TBigNum): BigNum.TBigNum;
var
  I: Integer;
begin
  if Length(P) <> Length(Q) then
    ValueError('Inputs are not the same length');
  Result := BigNum.BigZero;
  for I := 0 to High(P) do
    Result := BigNum.BigAdd(Result, BigNum.BigMul(P[I], Q[I]));
end;

function BigProd(const Data: array of BigNum.TBigNum): BigNum.TBigNum;
begin
  Result := BigProd(Data, BigNum.BigFromInt64(1));
end;

function BigProd(const Data: array of BigNum.TBigNum;
  const Start: BigNum.TBigNum): BigNum.TBigNum;
var
  I: Integer;
begin
  Result := Start;
  for I := 0 to High(Data) do
    Result := BigNum.BigMul(Result, Data[I]);
end;

{ the number as a Double (between 0.5 and 1) times 2**Exponent, where it is
  too large for a Double (_PyLong_Frexp); otherwise Exponent is 0 }
function LogArgument(const X: BigNum.TBigNum; out Exponent: Integer): Double;
begin
  if BigNum.BigSign(X) <= 0 then
    DomainError;
  Exponent := 0;
  Result := BigNum.BigScaleToDouble(X, 0);
  if not Math.IsInfinite(Result) then
    Exit;
  Exponent := BigNum.BigBitLength(X);
  Result := BigNum.BigScaleToDouble(X, -Exponent);
  { rounded up }
  if Result = 1.0 then
  begin
    Result := 0.5;
    Inc(Exponent);
  end;
end;

function Log(const X: BigNum.TBigNum): Double;
var
  Exponent: Integer;
  M: Double;
begin
  M := LogArgument(X, Exponent);
  { the logarithm of a product is a sum }
  Result := Log(M);
  if Exponent <> 0 then
    Result := Result + Log(2.0) * Exponent;
end;

function Log2(const X: BigNum.TBigNum): Double;
var
  Exponent: Integer;
  M: Double;
begin
  M := LogArgument(X, Exponent);
  Result := Log2(M);
  if Exponent <> 0 then
    Result := Result + Exponent;
end;

function Log10(const X: BigNum.TBigNum): Double;
var
  Exponent: Integer;
  M: Double;
begin
  M := LogArgument(X, Exponent);
  Result := Log10(M);
  if Exponent <> 0 then
    Result := Result + Log10(2.0) * Exponent;
end;

{ the logarithm to a base from the two logarithms }
function LogQuotient(Num, Den: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    { infinity by infinity is NaN }
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    if Den = 0.0 then
      { DOWNPORT: raise -> error code }
      raise EMathZeroDivisionError.Create('float division by zero');
    Result := Num / Den;
  finally
    ClearExceptions(False);
    SetExceptionMask(OldMask);
  end;
end;

function Log(X, Base: Double): Double;
var
  Num: Double;
begin
  { X first, so that its error comes first }
  Num := Log(X);
  Result := LogQuotient(Num, Log(Base));
end;

function Log(const X, Base: BigNum.TBigNum): Double;
var
  Num: Double;
begin
  Num := Log(X);
  Result := LogQuotient(Num, Log(Base));
end;

end.
