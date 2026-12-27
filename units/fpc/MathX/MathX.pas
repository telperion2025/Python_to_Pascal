unit MathX;

{ MathX - Free Pascal port of Python's math module.

  Translated from CPython Modules/mathmodule.c (3.12 branch, SHA 40533a4),
  per the Python_to_Pascal doctrine: translate the source as closely as
  possible; documented behaviour fills gaps. Where the FPC Math unit
  provides the same libm function it is used (qualified Math.X, since
  this unit's own routines shadow those names); functions FPC lacks
  (erf/erfc, gamma/lgamma, log1p, expm1, exp2, cbrt, modf, remainder,
  copysign, isfinite) are implemented here from the standard algorithms
  CPython's C library counterparts use. See NOTICE.md for attribution
  and the change summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  v0.1 scope / adaptations:
    - Float functions take/return Double; int-valued functions
      (factorial, comb, perm, gcd, lcm, isqrt, ceil/floor/trunc) return
      Int64. Python big integers are not available until the BigNum
      unit exists: results exceeding Int64 raise EMathError
      ('math range error') instead of wrapping.
    - Variadic Python argument lists become fixed-arity Pascal
      routines: hypot is 2-argument (Python hypot(*coords) - use Dist
      for n-dimensional), gcd/lcm are 2-argument plus GcdAll/LcmAll
      over arrays.
    - Error mapping: CPython ValueError (domain) and OverflowError
      (range) both become EMathError, with CPython 3.12's message
      strings where the source defines them ('math domain error',
      'math range error', and the function-specific texts). Domain
      checks are done up front; residual FPC floating-point exceptions
      (EOverflow/EInvalidOp) and infinite results from finite inputs
      are mapped to the same errors. This unit does not alter the
      process/thread FP exception mask: libm calls that can signal
      are masked only for the duration of each public call (FP-
      arithmetic routines are wrappers that save the caller's FP
      mask, mask InvalidOp/ZeroDivide/Overflow, call the
      implementation, clear any pending FP flags, and restore the
      mask; pure integer/bit helpers are unwrapped since they cannot
      signal), so hardware traps (enabled by default
      on Linux/Windows) become EMathError inside MathX only, on any
      thread, without affecting caller code.
    - fsum ports mathmodule.c's Shewchuk implementation including
      special-value handling (intermediate overflow raises, as in
      CPython). sumprod ports CPython's Dekker triple-length
      accumulation (the UNRELIABLE_FMA dl_mul variant); the Dekker
      split overflows for |factors| above ~2^971, where the error term
      degrades - a CPython-FMA build has no such limit.
    - remainder implements the IEEE 754 remainder (nearest quotient,
      ties to even) as m_remainder does; fmod and remainder are exact,
      as in C (Math.FMod rounds the quotient).
    - pow with a whole exponent multiplies with double-double
      arithmetic; other exponents use Math.Power.

  Layers: this unit is entirely portable core. The FPC veneer is deferred.
  Down-port seams:
    - open-array parameters -> pointer+count parameters
    - default parameter values -> explicit overloads
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EMathError = class(EArgumentException);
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
function Log(X: Double): Double;
function Log2(X: Double): Double;
function Log10(X: Double): Double;
function Log1p(X: Double): Double;

function Pow(X, Y: Double): Double;
function Hypot(X, Y: Double): Double;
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

function Factorial(N: Integer): Int64;
function Comb(N, K: Integer): Int64;
function Perm(N, K: Integer): Int64;
function Gcd(A, B: Int64): Int64;
function GcdAll(const Values: array of Int64): Int64;
function Lcm(A, B: Int64): Int64;
function LcmAll(const Values: array of Int64): Int64;
function Isqrt(N: Int64): Int64;

procedure Frexp(X: Double; out Mantissa: Double; out Exponent: Integer);
function Ldexp(X: Double; I: Integer): Double;
procedure Modf(X: Double; out FracPart: Double; out IntPart: Double);
function Nextafter(X, Y: Double): Double;
function Ulp(X: Double): Double;

function IsClose(A, B: Double; RelTol: Double = 1e-09;
  AbsTol: Double = 0.0): Boolean;

function Fsum(const Data: array of Double): Double;
function SumProd(const X, Y: array of Double): Double;
function Prod(const Data: array of Double; Start: Double = 1.0): Double;
function Dist(const P, Q: array of Double): Double;

implementation

uses
  Math;

{ Implementations (renamed Impl; public wrappers at end of unit mask FP traps per call). }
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
function HypotImpl(X, Y: Double): Double forward;
function FmodImpl(X, Y: Double): Double forward;
function RemainderImpl(X, Y: Double): Double forward;
function DegreesImpl(X: Double): Double forward;
function RadiansImpl(X: Double): Double forward;
function ErfImpl(X: Double): Double forward;
function ErfcImpl(X: Double): Double forward;
function GammaImpl(X: Double): Double forward;
function LgammaImpl(X: Double): Double forward;
function CbrtImpl(X: Double): Double forward;
procedure FrexpImpl(X: Double; out Mantissa: Double; out Exponent: Integer) forward;
function LdexpImpl(X: Double; I: Integer): Double forward;
procedure ModfImpl(X: Double; out FracPart: Double; out IntPart: Double) forward;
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

procedure DomainError;
begin
  raise EMathError.Create('math domain error');
end;

procedure RangeError;
begin
  raise EMathError.Create('math range error');
end;

{ Overflow mapping for a computed result: infinite from finite inputs. }
function CheckRange(const Value, X: Double): Double;
begin
  if Math.IsInfinite(Value) and (not Math.IsInfinite(X)) and
      (not Math.IsNaN(X)) then
    RangeError;
  Result := Value;
end;

// Lanczos coefficients (g = 7, n = 9), as widely published.
const
  LanczosP: array[0..8] of Double = (
    0.99999999999980993, 676.5203681218851, -1259.1392167224028,
    771.32342877765313, -176.61502916214059, 12.507343278686905,
    -0.13857109526572012, 9.9843695780195716e-6, 1.5056327351493116e-7);

{ ln Gamma(z) for z > 0, via the Lanczos approximation with reflection
  for z < 0.5. }
function LnGammaPos(Z: Double): Double;
var
  X, A, T: Double;
  I: Integer;
begin
  { the series only works to the right of this }
  if Z < 0.5 then
  begin
    Result := Ln(Pi) - Ln(System.Abs(System.Sin(Pi * Z))) -
      LnGammaPos(1.0 - Z);
    Exit;
  end;
  X := Z - 1.0;
  A := LanczosP[0];
  { the sum of the series }
  for I := 1 to 8 do
    A := A + LanczosP[I] / (X + I);
  T := X + 7.5;
  Result := (X + 0.5) * System.Ln(T) - T + 0.5 * System.Ln(2.0 * Pi) +
    System.Ln(A);
end;

{ Regularised lower/upper incomplete gamma P(a, z) / Q(a, z) by series
  / continued fraction (Numerical Recipes gser/gcf), for erf/erfc. }
function GammaPSeries(A, Z: Double): Double;
var
  Api, Sum, Del: Double;
  I: Integer;
begin
  { nothing lies below zero }
  if Z = 0.0 then
  begin
    Result := 0.0;
    Exit;
  end;
  { the first term of the sum }
  Api := A;
  Sum := 1.0 / A;
  Del := Sum;
  for I := 1 to 1000 do
  begin
    { each term comes from the one before }
    Api := Api + 1.0;
    Del := Del * Z / Api;
    Sum := Sum + Del;
    { the terms no longer change the sum }
    if System.Abs(Del) < System.Abs(Sum) * 1e-15 then
      Break;
  end;
  Result := Sum * System.Exp(-Z + A * System.Ln(Z) - LnGammaPos(A));
end;

function GammaQContinuedFraction(A, Z: Double): Double;
var
  Tiny, B, C, D, H, An, Del: Double;
  I: Integer;
begin
  { stands for zero, as zero cannot be divided by }
  Tiny := 1e-300;
  B := Z + 1.0 - A;
  C := 1.0 / Tiny;
  D := 1.0 / B;
  H := D;
  { the fraction from the top down, one step each round }
  for I := 1 to 1000 do
  begin
    An := -I * (I - A);
    B := B + 2.0;
    D := An * D + B;
    if System.Abs(D) < Tiny then
      D := Tiny;
    C := B + An / C;
    if System.Abs(C) < Tiny then
      C := Tiny;
    D := 1.0 / D;
    Del := D * C;
    H := H * Del;
    { the last step changed nothing }
    if System.Abs(Del - 1.0) < 1e-15 then
      Break;
  end;
  Result := System.Exp(-Z + A * System.Ln(Z) - LnGammaPos(A)) * H;
end;

function GammaP(A, Z: Double): Double;
begin
  { each of the two ways is fast on its own side }
  if Z < A + 1.0 then
    Result := GammaPSeries(A, Z)
  else
    Result := 1.0 - GammaQContinuedFraction(A, Z);
end;

function GammaQ(A, Z: Double): Double;
begin
  if Z < A + 1.0 then
    Result := 1.0 - GammaPSeries(A, Z)
  else
    Result := GammaQContinuedFraction(A, Z);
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

function DlMul(X, Y: Double): TDoubleLength;
var
  XX, YY: TDoubleLength;
  P, Q, Z: Double;
begin
  XX := DlSplit(X);
  YY := DlSplit(Y);
  P := XX.Hi * YY.Hi;
  { products of halves fit without rounding }
  Q := XX.Hi * YY.Lo + XX.Lo * YY.Hi;
  Z := P + Q;
  Result.Hi := Z;
  Result.Lo := P - Z + Q + XX.Lo * YY.Lo;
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

function SinImpl(X: Double): Double;
begin
  { Python calls this a domain error }
  if Math.IsInfinite(X) then
    DomainError;
  try
    Result := System.Sin(X);
  except
    on EInvalidOp do
      DomainError;
  end;
end;

function CosImpl(X: Double): Double;
begin
  if Math.IsInfinite(X) then
    DomainError;
  try
    Result := System.Cos(X);
  except
    on EInvalidOp do
      DomainError;
  end;
end;

function TanImpl(X: Double): Double;
begin
  if Math.IsInfinite(X) then
    DomainError;
  try
    Result := Math.Tan(X);
  except
    on EInvalidOp do
      DomainError;
  end;
end;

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

function Atan2Impl(Y, X: Double): Double;
begin
  Result := Math.ArcTan2(Y, X);
end;

function SinhImpl(X: Double): Double;
begin
  { asinh(DBL_MAX) ~ 710.476; pre-check because Extended->Double
    conversion saturates to a finite value instead of signalling. }
  if IsFinite(X) and (System.Abs(X) > 710.4758600739439) then
    { far too big for a Double }
    RangeError;
  try
    Result := CheckRange(Math.Sinh(X), X);
  except
    on EOverflow do
      RangeError;
    on EInvalidOp do
      DomainError;
  end;
end;

function CoshImpl(X: Double): Double;
begin
  if IsFinite(X) and (System.Abs(X) > 710.4758600739439) then
    RangeError;
  try
    Result := CheckRange(Math.Cosh(X), X);
  except
    on EOverflow do
      RangeError;
    on EInvalidOp do
      DomainError;
  end;
end;

function TanhImpl(X: Double): Double;
begin
  Result := Math.Tanh(X);
end;

function AsinhImpl(X: Double): Double;
begin
  Result := Math.ArcSinh(X);
end;

function AcoshImpl(X: Double): Double;
begin
  if (not Math.IsNaN(X)) and (X < 1.0) then
    { below 1 there is no real result }
    DomainError;
  try
    Result := Math.ArcCosh(X);
  except
    on EInvalidOp do
      DomainError;
  end;
end;

function AtanhImpl(X: Double): Double;
begin
  if (not Math.IsNaN(X)) and ((X <= -1.0) or (X >= 1.0)) then
    { at -1 and 1 the result would be infinite }
    DomainError;
  try
    Result := Math.ArcTanh(X);
  except
    on EInvalidOp do
      DomainError;
  end;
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

function Exp2Impl(X: Double): Double;
var
  A: Double;
begin
  A := X * System.Ln(2.0);
  { the same limit as for e }
  if IsFinite(X) and (A > 709.782712893384) then
    RangeError;
  try
    Result := CheckRange(System.Exp(A), X);
  except
    on EOverflow do
      RangeError;
    on EInvalidOp do
      DomainError;
  end;
end;

function Expm1Impl(X: Double): Double;
var
  U: Double;
begin
  if Math.IsNaN(X) then
  begin
    Result := X;
    Exit;
  end;
  if System.Abs(X) < 1.0 then
  { near 0 the plain way would lose most digits }
  begin
    U := System.Exp(X);
    { too small to see beside the 1 }
    if U = 1.0 then
      Result := X
    else
      { this quotient takes the rounding errors out again }
      Result := (U - 1.0) * X / System.Ln(U);
  end
  else
  begin
    if IsFinite(X) and (X > 709.782712893384) then
      RangeError;
    try
      Result := CheckRange(System.Exp(X) - 1.0, X);
    except
      on EOverflow do
        RangeError;
      on EInvalidOp do
        DomainError;
    end;
  end;
end;

function LogImpl(X: Double): Double;
begin
  { zero is an error here, not minus infinity }
  if (not Math.IsNaN(X)) and (X <= 0) then
    DomainError;
  Result := System.Ln(X);
end;

function Log2Impl(X: Double): Double;
begin
  if (not Math.IsNaN(X)) and (X <= 0) then
    DomainError;
  Result := Math.Log2(X);
end;

function Log10Impl(X: Double): Double;
begin
  if (not Math.IsNaN(X)) and (X <= 0) then
    DomainError;
  Result := Math.Log10(X);
end;

function Log1pImpl(X: Double): Double;
var
  Y: Double;
begin
  if (not Math.IsNaN(X)) and (X <= -1.0) then
    DomainError;
  if Math.IsInfinite(X) then
  { the way below would divide infinity by infinity }
  begin
    Result := X;
    Exit;
  end;
  Y := 1.0 + X;
  { too small to see beside the 1 }
  if Y = 1.0 then
    Result := X
  else
    { this quotient takes the rounding errors out again }
    Result := System.Ln(Y) * X / (Y - 1.0);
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
  if (System.Frac(Y) = 0.0) and Math.IsInfinite(X) then
  begin
    if Y > 0.0 then
      Result := PosInf
    else
      Result := 0.0;
    { an odd power keeps the sign }
    if (X < 0.0) and (System.Frac(Y * 0.5) <> 0.0) then
      Result := -Result;
    Exit;
  end;
  try
    Result := Math.Power(X, Y);
  except
    on EOverflow do
      RangeError;
    on EInvalidOp do
      DomainError;
  end;
  { an infinite result of normal numbers }
  if Math.IsInfinite(Result) and IsFinite(X) and IsFinite(Y) then
    RangeError;
end;

{ vector_norm of mathmodule.c: the root of the sum of the squares. Vec holds
  absolute values and Largest is the largest of them. The squares and their
  sum are kept in two parts, and a last step corrects the root. }
function VectorNorm(var Vec: array of Double; Largest: Double): Double;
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
  if (Largest = 0.0) or (Length(Vec) <= 1) then
    Exit(Largest);
  Math.Frexp(Largest, Mant, MaxE);
  if MaxE < -1023 then
  begin
    { the scale would overflow: make normal numbers of subnormal ones }
    for I := 0 to High(Vec) do
      Vec[I] := Vec[I] / SmallestNormal;
    Exit(SmallestNormal * VectorNorm(Vec, Largest / SmallestNormal));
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

function HypotImpl(X, Y: Double): Double;
var
  Vec: array[0..1] of Double;
begin
  { infinity wins even against NaN }
  if Math.IsInfinite(X) or Math.IsInfinite(Y) then
  begin
    Result := PosInf;
    Exit;
  end;
  if Math.IsNaN(X) or Math.IsNaN(Y) then
  begin
    Result := MakeNaN;
    Exit;
  end;
  Vec[0] := System.Abs(X);
  Vec[1] := System.Abs(Y);
  Result := VectorNorm(Vec, Math.Max(Vec[0], Vec[1]));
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

function DegreesImpl(X: Double): Double;
begin
  Result := Math.RadToDeg(X);
end;

function RadiansImpl(X: Double): Double;
begin
  Result := Math.DegToRad(X);
end;

// ---- Special functions -------------------------------------------------

function ErfImpl(X: Double): Double;
begin
  if Math.IsNaN(X) then
  begin
    Result := X;
    Exit;
  end;
  if Math.IsInfinite(X) then
  begin
    { the curve reaches these values at both ends }
    if X > 0 then
      Result := 1.0
    else
      Result := -1.0;
    Exit;
  end;
  if X = 0.0 then
  begin
    Result := X;
    Exit;
  end;
  { the square below would be too big }
  if System.Abs(X) > 1.0e154 then
  begin
    if X > 0 then
      Result := 1.0
    else
      Result := -1.0;
    Exit;
  end;
  { the function is odd, so the sign comes at the end }
  Result := GammaP(0.5, X * X);
  if X < 0 then
    Result := -Result;
end;

function ErfcImpl(X: Double): Double;
begin
  if Math.IsNaN(X) then
  begin
    Result := X;
    Exit;
  end;
  if Math.IsInfinite(X) then
  begin
    if X > 0 then
      Result := 0.0
    else
      Result := 2.0;
    Exit;
  end;
  { the square below would be too big }
  if System.Abs(X) > 1.0e154 then
  begin
    if X > 0 then
      Result := 0.0
    else
      Result := 2.0;
    Exit;
  end;
  { this way keeps the digits of a very small result }
  if X >= 0 then
    Result := GammaQ(0.5, X * X)
  else
    Result := 2.0 - GammaQ(0.5, X * X);
end;

procedure CheckGammaDomain(X: Double);
begin
  if not IsFinite(X) then
    Exit;
  { the curve has poles at 0 and at all negative whole numbers }
  if X <= 0.0 then
  begin
    { doubles at/below -2^63 are integer-valued by construction }
    if (X <= -9223372036854775808.0) or (X = Math.Floor64(X)) then
      DomainError;
  end;
end;

function GammaImpl(X: Double): Double;
begin
  if Math.IsNaN(X) then
  begin
    Result := X;
    Exit;
  end;
  if Math.IsInfinite(X) then
  begin
    if X > 0 then
      Result := PosInf
    else
      Result := MakeNaN;
    Exit;
  end;
  CheckGammaDomain(X);
  if X < 0.0 then
  begin
    try
      { the mirror rule leads to the positive side }
      Result := Pi / (System.Sin(Pi * X) * Gamma(1.0 - X));
    except
      on EOverflow do
        RangeError;
      on EInvalidOp do
        DomainError;
    end;
    Exit;
  end;
  { ln(DBL_MAX); exponentiating beyond this is a range error, and the
    Extended intermediate would hide it if exponentiated first. }
  if LnGammaPos(X) > 709.782712893384 then
    RangeError;
  try
    Result := System.Exp(LnGammaPos(X));
  except
    on EOverflow do
      RangeError;
    on EInvalidOp do
      DomainError;
  end;
  if Math.IsInfinite(Result) then
    RangeError;
end;

function LgammaImpl(X: Double): Double;
begin
  try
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
  CheckGammaDomain(X);
  { the mirror rule leads to the positive side }
  if X < 0.0 then
    Result := System.Ln(Pi) - System.Ln(System.Abs(System.Sin(Pi * X))) -
      LnGammaPos(1.0 - X)
  else
    Result := LnGammaPos(X);
  except
    on EOverflow do
      RangeError;
    on EInvalidOp do
      DomainError;
  end;
end;

function CbrtImpl(X: Double): Double;
var
  A, Y: Double;
  I: Integer;
begin
  if Math.IsNaN(X) or Math.IsInfinite(X) then
  begin
    Result := X;
    Exit;
  end;
  { this keeps the sign of -0.0 }
  if X = 0.0 then
  begin
    Result := X;
    Exit;
  end;
  A := System.Abs(X);
  { a first value, then two steps of Newton }
  Y := System.Exp(System.Ln(A) / 3.0);
  for I := 1 to 2 do
    Y := (2.0 * Y + A / (Y * Y)) / 3.0;
  { a cube root also exists for negative numbers }
  if X < 0 then
    Result := -Y
  else
    Result := Y;
end;

// ---- Integer-valued functions -------------------------------------------

function Ceil(X: Double): Int64;
begin
  if Math.IsNaN(X) then
    raise EMathError.Create('cannot convert float NaN to integer');
  if Math.IsInfinite(X) then
    raise EMathError.Create('cannot convert float infinity to integer');
  { the result must fit into an Int64 }
  if (X >= 9223372036854775808.0) or (X < -9223372036854775808.0) then
    RangeError;
  Result := Math.Ceil64(X);
end;

function Floor(X: Double): Int64;
begin
  if Math.IsNaN(X) then
    raise EMathError.Create('cannot convert float NaN to integer');
  if Math.IsInfinite(X) then
    raise EMathError.Create('cannot convert float infinity to integer');
  if (X >= 9223372036854775808.0) or (X < -9223372036854775808.0) then
    RangeError;
  Result := Math.Floor64(X);
end;

function Trunc(X: Double): Int64;
begin
  if Math.IsNaN(X) then
    raise EMathError.Create('cannot convert float NaN to integer');
  if Math.IsInfinite(X) then
    raise EMathError.Create('cannot convert float infinity to integer');
  if (X >= 9223372036854775808.0) or (X <= -9223372036854775808.0) then
    RangeError;
  Result := System.Trunc(X);
end;

const
  MaxInt64AsExtended: Extended = 9223372036854775807;

function Factorial(N: Integer): Int64;
var
  Acc: Extended;
  I: Integer;
begin
  if N < 0 then
    raise EMathError.Create('factorial() not defined for negative values');
  Acc := 1.0;
  for I := 2 to N do
  begin
    { test before the step }
    if Acc > MaxInt64AsExtended / I then
      RangeError;
    Acc := Acc * I;
  end;
  Result := System.Trunc(Acc);
end;

function Comb(N, K: Integer): Int64;
var
  Acc: Extended;
  I, KK: Integer;
begin
  if N < 0 then
    raise EMathError.Create('n must be a non-negative integer');
  if K < 0 then
    raise EMathError.Create('k must be a non-negative integer');
  if K > N then
  begin
    Result := 0;
    Exit;
  end;
  KK := K;
  { choosing few is the same as leaving few out }
  if KK > N - KK then
    KK := N - KK;
  Acc := 1.0;
  for I := 1 to KK do
  begin
    { each division has no rest }
    Acc := Acc * (N - KK + I) / I;
    if Acc > MaxInt64AsExtended then
      RangeError;
  end;
  Result := System.Trunc(Acc);
end;

function Perm(N, K: Integer): Int64;
var
  Acc: Extended;
  I: Integer;
begin
  if N < 0 then
    raise EMathError.Create('n must be a non-negative integer');
  if K < 0 then
    raise EMathError.Create('k must be a non-negative integer');
  if K > N then
  begin
    Result := 0;
    Exit;
  end;
  Acc := 1.0;
  for I := 0 to K - 1 do
  begin
    { test before the step }
    if Acc > MaxInt64AsExtended / (N - I) then
      RangeError;
    Acc := Acc * (N - I);
  end;
  Result := System.Trunc(Acc);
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
    raise EMathError.Create('isqrt() argument must be nonnegative');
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
var
  M: Extended;
  E: LongInt;
begin
  if not IsFinite(X) then
  begin
    Mantissa := X;
    Exponent := 0;
    Exit;
  end;
  { the routine of the library works with a longer number }
  Math.Frexp(Extended(X), M, E);
  Mantissa := Double(M);
  Exponent := Integer(E);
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

function LdexpImpl(X: Double; I: Integer): Double;
var
  Remaining: Integer;
begin
  if Math.IsNaN(X) or Math.IsInfinite(X) or (X = 0.0) then
  begin
    Result := X;
    Exit;
  end;
  { Scale in chunks of at most 512 bits in Double arithmetic: the FPC
    Math.Ldexp works in Extended, whose result saturates (finite)
    instead of becoming infinite when converted back to Double.
    Multiplication overflow raises EOverflow, mapped to RangeError. }
  Result := X;
  Remaining := I;
  try
    while Remaining > 512 do
    begin
      Result := Result * PowerOfTwo(512);
      Remaining := Remaining - 512;
    end;
    while Remaining < -512 do
    begin
      Result := Result * PowerOfTwo(-512);
      Remaining := Remaining + 512;
    end;
    if Remaining <> 0 then
      Result := Result * PowerOfTwo(Remaining);
  except
    on EOverflow do
      RangeError;
    on EInvalidOp do
      RangeError;
  end;
  { also when no error was raised }
  if Math.IsInfinite(Result) then
    RangeError;
end;

procedure ModfImpl(X: Double; out FracPart: Double; out IntPart: Double);
begin
  IntPart := System.Int(X);
  FracPart := System.Frac(X);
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
begin
  { also a test against a mistake in the call }
  if (RelTol < 0.0) or (AbsTol < 0.0) then
    raise EMathError.Create('tolerances must be non-negative');
  if Math.IsNaN(A) or Math.IsNaN(B) then
  begin
    { CPython: the final <= comparison is false for NaN. This guard must
      precede every other comparison: FPC traps EInvalidOp on ordered
      comparisons involving NaN. }
    Result := False;
    Exit;
  end;
  { also for two equal infinities }
  if A = B then
  begin
    Result := True;
    Exit;
  end;
  if Math.IsInfinite(A) or Math.IsInfinite(B) then
  begin
    Result := False;
    Exit;
  end;
  Diff := System.Abs(B - A);
  { the bigger number sets the scale }
  Result := Diff <= Math.Max(RelTol * Math.Max(System.Abs(A),
    System.Abs(B)), AbsTol);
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
        raise EMathError.Create('intermediate overflow in fsum');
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
    raise EMathError.Create('-inf + inf in fsum');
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
      raise EMathError.Create('intermediate overflow in fsum');
  end;
end;

function SumProdImpl(const X, Y: array of Double): Double;
var
  Total: TTripleLength;
  HasPosInf, HasNegInf, SawNaN: Boolean;
  XI, YI: Double;
  I: Integer;
begin
  if Length(X) <> Length(Y) then
    raise EMathError.Create('Inputs are not the same length');
  Total.Hi := 0.0;
  Total.Lo := 0.0;
  Total.Tiny := 0.0;
  HasPosInf := False;
  HasNegInf := False;
  SawNaN := False;
  for I := 0 to High(X) do
  begin
    XI := X[I];
    YI := Y[I];
    if Math.IsNaN(XI) or Math.IsNaN(YI) then
      SawNaN := True
    else if Math.IsInfinite(XI) or Math.IsInfinite(YI) then
    begin
      { zero times infinity }
      if (XI = 0.0) or (YI = 0.0) then
        SawNaN := True
      else if SignBit(XI) xor SignBit(YI) then
        HasNegInf := True
      else
        HasPosInf := True;
    end
    else
    begin
      try
        Total := TlFma(XI, YI, Total);
      except
        { the product itself is too big }
        on EOverflow do
        begin
          if SignBit(XI) xor SignBit(YI) then
            HasNegInf := True
          else
            HasPosInf := True;
        end;
        on EInvalidOp do
          SawNaN := True;
      end;
    end;
  end;
  { both infinities together make no number }
  if SawNaN or (HasPosInf and HasNegInf) then
    Result := MakeNaN
  else if HasPosInf then
    Result := PosInf
  else if HasNegInf then
    Result := -PosInf
  else
  begin
    try
      Result := TlToD(Total);
    except
      on EOverflow do
      begin
        if Total.Hi < 0 then
          Result := -PosInf
        else
          Result := PosInf;
      end;
    end;
  end;
end;

function ProdImpl(const Data: array of Double; Start: Double): Double;
var
  I: Integer;
begin
  Result := Start;
  for I := 0 to High(Data) do
  begin
    try
      Result := Result * Data[I];
    except
      on EOverflow do
      begin
        { the sign of a product that is too big }
        if SignBit(Result) xor SignBit(Data[I]) then
          Result := -PosInf
        else
          Result := PosInf;
      end;
      on EInvalidOp do
        Result := MakeNaN;
    end;
  end;
end;

function DistImpl(const P, Q: array of Double): Double;
var
  Diffs: TDoubleArray = nil;
  MaxD: Double;
  I: Integer;
  FoundNaN: Boolean;
begin
  if Length(P) <> Length(Q) then
    raise EMathError.Create(
      'both points must have the same number of dimensions');
  SetLength(Diffs, Length(P));
  MaxD := 0.0;
  FoundNaN := False;
  for I := 0 to High(P) do
  begin
    try
      Diffs[I] := System.Abs(P[I] - Q[I]);
    except
      on EOverflow do
        Diffs[I] := PosInf;
      on EInvalidOp do
        Diffs[I] := MakeNaN;
    end;
    { remember it, but go on }
    FoundNaN := FoundNaN or Math.IsNaN(Diffs[I]);
    if (not Math.IsNaN(Diffs[I])) and (Diffs[I] > MaxD) then
      MaxD := Diffs[I];
  end;
  if FoundNaN then
  begin
    Result := MakeNaN;
    Exit;
  end;
  if Math.IsInfinite(MaxD) then
  begin
    Result := PosInf;
    Exit;
  end;
  Result := VectorNorm(Diffs, MaxD);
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

function Hypot(X, Y: Double): Double;
var
  OldMask: TFPUExceptionMask;
begin
  OldMask := GetExceptionMask;
  try
    SetExceptionMask(OldMask + [exInvalidOp, exZeroDivide, exOverflow]);
    Result := HypotImpl(X, Y);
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

function Ldexp(X: Double; I: Integer): Double;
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

end.
