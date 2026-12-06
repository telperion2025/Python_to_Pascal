program test_lisa_mathx;

{ Console test runner for the lisa_mathx unit (Lisa Pascal dialect).
  Goldens were generated from real CPython math on 2026-12-06.
  NOT built in the verification environment (no Lisa
  toolchain); kept for the target. Exits 0 on success,
  1 on failure. }


uses lisa_mathx;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  B: lisa_DBuffer;
  E: LongInt;
  IV, FR: Double;

procedure Check(Cond: Boolean; Msg: TMsg);
begin
  if Cond then
    PassCount := PassCount + 1
  else
  begin
    FailCount := FailCount + 1;
    WriteLn('FAIL: ', Msg);
  end;
end;

procedure CheckNear(Expected, Actual: Double; Msg: TMsg);
var
  Diff, Scale: Double;
begin
  Diff := lisa_Fabs(Expected - Actual);
  Scale := lisa_Fabs(Expected);
  if lisa_Fabs(Actual) > Scale then
    Scale := lisa_Fabs(Actual);
  Check(Diff <= Scale * 1.0E-12 + 1.0E-15, Msg);
  if Diff > Scale * 1.0E-12 + 1.0E-15 then
    WriteLn('  expected ', Expected, ' got ', Actual);
end;

begin
  PassCount := 0;
  FailCount := 0;

  CheckNear(3.5, lisa_Fabs(-3.5), 'fabs golden');
  CheckNear(-3.0, lisa_Floor(-2.5), 'floor golden');
  CheckNear(-2.0, lisa_Ceil(-2.5), 'ceil golden');
  CheckNear(-2.0, lisa_Trunc(-2.7), 'trunc golden');
  CheckNear(2.0, lisa_Floor(2.5), 'floor pos golden');
  CheckNear(3.0, lisa_Ceil(2.5), 'ceil pos golden');
  CheckNear(-3.0, lisa_Copysign(3.0, -1.0), 'copysign golden');
  Check(lisa_IsClose(1.0, 1.0 + 1.0E-10, 1.0E-9, 0.0), 'isclose golden');
  Check(not lisa_IsClose(1.0, 1.1, 1.0E-9, 0.0), 'isclose false golden');
  CheckNear(90.0, lisa_Degrees(Pi / 2.0), 'degrees golden');
  CheckNear(Pi, lisa_Radians(180.0), 'radians golden');

  Check(lisa_IsInf(lisa_PosInf), 'isinf pos golden');
  Check(lisa_IsInf(lisa_NegInf), 'isinf neg golden');
  Check(lisa_IsNan(lisa_NaN), 'isnan golden');
  Check(lisa_IsFinite(1.5), 'isfinite golden');
  Check(not lisa_IsFinite(lisa_PosInf), 'not finite inf golden');
  CheckNear(2.220446049250313E-16, lisa_Ulp(1.0), 'ulp 1 golden');
  Check(lisa_Ulp(0.0) > 0.0, 'ulp 0 positive golden');
  Check(lisa_Ulp(0.0) = lisa_Nextafter(0.0, 1.0), 'ulp 0 is nextafter golden');
  CheckNear(1.0000000000000002, lisa_Nextafter(1.0, 2.0),
    'nextafter golden');
  CheckNear(0.9999999999999999, lisa_Nextafter(1.0, 0.0),
    'nextafter down golden');

  CheckNear(1.4142135623730951, lisa_Sqrt(2.0), 'sqrt golden');
  CheckNear(0.0, lisa_Sqrt(-1.0), 'sqrt domain returns 0');
  Check(lisa_LastError = lisa_MErrDomain, 'sqrt domain error code');
  CheckNear(2.718281828459045, lisa_Exp(1.0), 'exp golden');
  CheckNear(1024.0, lisa_Exp2(10.0), 'exp2 golden');
  CheckNear(1.000000005E-8, lisa_Expm1(1.0E-8), 'expm1 small golden');
  CheckNear(1.0, lisa_Log(2.718281828459045), 'log golden');
  CheckNear(10.0, lisa_Log2(1024.0), 'log2 golden');
  CheckNear(3.0, lisa_Log10(1000.0), 'log10 golden');
  CheckNear(9.99999995E-9, lisa_Log1p(1.0E-8), 'log1p small golden');
  CheckNear(1024.0, lisa_Pow(2.0, 10.0), 'pow golden');
  CheckNear(0.125, lisa_Pow(2.0, -3.0), 'pow negative golden');
  CheckNear(1.4142135623730951, lisa_Pow(2.0, 0.5), 'pow frac golden');

  CheckNear(0.8414709848078965, lisa_Sin(1.0), 'sin golden');
  CheckNear(0.5403023058681398, lisa_Cos(1.0), 'cos golden');
  CheckNear(0.5463024898437905, lisa_Tan(0.5), 'tan golden');
  CheckNear(0.5235987755982988, lisa_Asin(0.5), 'asin golden');
  CheckNear(Pi / 3.0, lisa_Acos(0.5), 'acos golden');
  CheckNear(0.7853981633974483, lisa_Atan(1.0), 'atan golden');
  CheckNear(0.7853981633974483, lisa_Atan2(1.0, 1.0), 'atan2 golden');
  CheckNear(2.356194490192345, lisa_Atan2(1.0, -1.0), 'atan2 q2 golden');
  CheckNear(1.1752011936438014, lisa_Sinh(1.0), 'sinh golden');
  CheckNear(1.5430806348152437, lisa_Cosh(1.0), 'cosh golden');
  CheckNear(0.7615941559557649, lisa_Tanh(1.0), 'tanh golden');
  CheckNear(1.4436354751788103, lisa_Asinh(2.0), 'asinh golden');
  CheckNear(1.3169578969248166, lisa_Acosh(2.0), 'acosh golden');
  CheckNear(0.5493061443340549, lisa_Atanh(0.5), 'atanh golden');
  CheckNear(5.0, lisa_Hypot(3.0, 4.0), 'hypot golden');
  CheckNear(-1.0, lisa_Fmod(-10.0, 3.0), 'fmod golden');
  CheckNear(1.0, lisa_Remainder(10.0, 3.0), 'remainder golden');
  CheckNear(0.5, lisa_Remainder(2.5, 1.0), 'remainder half even golden');
  CheckNear(-0.5, lisa_Remainder(3.5, 1.0),
    'remainder half even up golden');

  CheckNear(0.5, lisa_Frexp(8.0, E), 'frexp mantissa golden');
  Check(E = 4, 'frexp exponent golden');
  CheckNear(0.75, lisa_Modf(2.75, IV), 'modf frac golden');
  CheckNear(2.0, IV, 'modf int golden');
  CheckNear(8.0, lisa_Ldexp(0.5, 4), 'ldexp golden');
  CheckNear(2432902008176640000.0, lisa_Factorial(20), 'factorial golden');
  CheckNear(120.0, lisa_Comb(10, 3), 'comb golden');
  CheckNear(720.0, lisa_Perm(10, 3), 'perm golden');
  Check(lisa_Gcd(48, 36) = 12, 'gcd golden');
  Check(lisa_Gcd(-48, 36) = 12, 'gcd negative golden');
  CheckNear(12.0, lisa_Lcm(4, 6), 'lcm golden');

  B.Count := 10;
  for E := 0 to 9 do
    B.Data[E] := 0.1;
  CheckNear(1.0, lisa_FsumBuf(B), 'fsum golden');
  CheckNear(1.0, lisa_SumBuf(B), 'sum golden');
  B.Count := 3;
  B.Data[0] := 2.0;
  B.Data[1] := 3.0;
  B.Data[2] := 4.0;
  CheckNear(24.0, lisa_ProdBuf(B), 'prod golden');
  CheckNear(1.0, lisa_ProdBuf(B) / 24.0, 'prod sanity');

  { Domain errors }
  CheckNear(0.0, lisa_Asin(2.0), 'asin domain returns 0');
  Check(lisa_LastError = lisa_MErrDomain, 'asin domain error code');
  CheckNear(0.0, lisa_Log(-1.0), 'log domain returns 0');
  Check(lisa_LastError = lisa_MErrDomain, 'log domain error code');

  { erf / gamma goldens }
  CheckNear(0.8427007929497148, lisa_Erf(1.0), 'erf(1) golden');
  CheckNear(-0.8427007929497148, lisa_Erf(-1.0), 'erf(-1) golden');
  CheckNear(0.5204998778130465, lisa_Erf(0.5), 'erf(0.5) golden');
  CheckNear(0.9953222650189527, lisa_Erf(2.0), 'erf(2) golden');
  CheckNear(0.0, lisa_Erf(0.0), 'erf(0) golden');
  CheckNear(0.15729920705028516, lisa_Erfc(1.0), 'erfc(1) golden');
  CheckNear(1.8427007929497148, lisa_Erfc(-1.0), 'erfc(-1) golden');
  CheckNear(0.0046777349810472645, lisa_Erfc(2.0), 'erfc(2) golden');
  CheckNear(24.0, lisa_Gamma(5.0), 'gamma(5) golden');
  CheckNear(1.7724538509055159, lisa_Gamma(0.5), 'gamma(0.5) golden');
  CheckNear(0.886226925452758, lisa_Gamma(1.5), 'gamma(1.5) golden');
  CheckNear(-3.544907701811032, lisa_Gamma(-0.5), 'gamma(-0.5) golden');
  CheckNear(2.3632718012073544, lisa_Gamma(-1.5), 'gamma(-1.5) golden');
  CheckNear(362880.0, lisa_Gamma(10.0), 'gamma(10) golden');
  CheckNear(3.178053830347945, lisa_Lgamma(5.0), 'lgamma(5) golden');
  CheckNear(0.5723649429247004, lisa_Lgamma(0.5), 'lgamma(0.5) golden');
  CheckNear(1.265512123484645, lisa_Lgamma(-0.5), 'lgamma(-0.5) golden');
  CheckNear(12.801827480081467, lisa_Lgamma(10.0), 'lgamma(10) golden');
  CheckNear(0.0, lisa_Gamma(0.0), 'gamma(0) returns 0');
  Check(lisa_LastError = lisa_MErrDomain, 'gamma pole error code');
  CheckNear(0.0, lisa_Lgamma(0.0), 'lgamma(0) returns 0');
  Check(lisa_LastError = lisa_MErrDomain, 'lgamma pole error code');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
