program test_tp_mathx;

{ Console test runner for the tp_mathx unit (Turbo Pascal dialect).
  Goldens were generated from real CPython math on 2026-12-06.
  Build: fpc test_tp_mathx.pas
  Exits 0 on success, 1 on failure. }

{$mode tp}

uses tp_mathx;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  B: tp_DBuffer;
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
  Diff := tp_Fabs(Expected - Actual);
  Scale := tp_Fabs(Expected);
  if tp_Fabs(Actual) > Scale then
    Scale := tp_Fabs(Actual);
  Check(Diff <= Scale * 1.0E-12 + 1.0E-15, Msg);
  if Diff > Scale * 1.0E-12 + 1.0E-15 then
    WriteLn('  expected ', Expected, ' got ', Actual);
end;

begin
  PassCount := 0;
  FailCount := 0;

  CheckNear(3.5, tp_Fabs(-3.5), 'fabs golden');
  CheckNear(-3.0, tp_Floor(-2.5), 'floor golden');
  CheckNear(-2.0, tp_Ceil(-2.5), 'ceil golden');
  CheckNear(-2.0, tp_Trunc(-2.7), 'trunc golden');
  CheckNear(2.0, tp_Floor(2.5), 'floor pos golden');
  CheckNear(3.0, tp_Ceil(2.5), 'ceil pos golden');
  CheckNear(-3.0, tp_Copysign(3.0, -1.0), 'copysign golden');
  Check(tp_IsClose(1.0, 1.0 + 1.0E-10, 1.0E-9, 0.0), 'isclose golden');
  Check(not tp_IsClose(1.0, 1.1, 1.0E-9, 0.0), 'isclose false golden');
  CheckNear(90.0, tp_Degrees(Pi / 2.0), 'degrees golden');
  CheckNear(Pi, tp_Radians(180.0), 'radians golden');

  Check(tp_IsInf(tp_PosInf), 'isinf pos golden');
  Check(tp_IsInf(tp_NegInf), 'isinf neg golden');
  Check(tp_IsNan(tp_NaN), 'isnan golden');
  Check(tp_IsFinite(1.5), 'isfinite golden');
  Check(not tp_IsFinite(tp_PosInf), 'not finite inf golden');
  CheckNear(2.220446049250313E-16, tp_Ulp(1.0), 'ulp 1 golden');
  Check(tp_Ulp(0.0) > 0.0, 'ulp 0 positive golden');
  Check(tp_Ulp(0.0) = tp_Nextafter(0.0, 1.0), 'ulp 0 is nextafter golden');
  CheckNear(1.0000000000000002, tp_Nextafter(1.0, 2.0),
    'nextafter golden');
  CheckNear(0.9999999999999999, tp_Nextafter(1.0, 0.0),
    'nextafter down golden');

  CheckNear(1.4142135623730951, tp_Sqrt(2.0), 'sqrt golden');
  CheckNear(0.0, tp_Sqrt(-1.0), 'sqrt domain returns 0');
  Check(tp_LastError = tp_MErrDomain, 'sqrt domain error code');
  CheckNear(2.718281828459045, tp_Exp(1.0), 'exp golden');
  CheckNear(1024.0, tp_Exp2(10.0), 'exp2 golden');
  CheckNear(1.000000005E-8, tp_Expm1(1.0E-8), 'expm1 small golden');
  CheckNear(1.0, tp_Log(2.718281828459045), 'log golden');
  CheckNear(10.0, tp_Log2(1024.0), 'log2 golden');
  CheckNear(3.0, tp_Log10(1000.0), 'log10 golden');
  CheckNear(9.99999995E-9, tp_Log1p(1.0E-8), 'log1p small golden');
  CheckNear(1024.0, tp_Pow(2.0, 10.0), 'pow golden');
  CheckNear(0.125, tp_Pow(2.0, -3.0), 'pow negative golden');
  CheckNear(1.4142135623730951, tp_Pow(2.0, 0.5), 'pow frac golden');

  CheckNear(0.8414709848078965, tp_Sin(1.0), 'sin golden');
  CheckNear(0.5403023058681398, tp_Cos(1.0), 'cos golden');
  CheckNear(0.5463024898437905, tp_Tan(0.5), 'tan golden');
  CheckNear(0.5235987755982988, tp_Asin(0.5), 'asin golden');
  CheckNear(Pi / 3.0, tp_Acos(0.5), 'acos golden');
  CheckNear(0.7853981633974483, tp_Atan(1.0), 'atan golden');
  CheckNear(0.7853981633974483, tp_Atan2(1.0, 1.0), 'atan2 golden');
  CheckNear(2.356194490192345, tp_Atan2(1.0, -1.0), 'atan2 q2 golden');
  CheckNear(1.1752011936438014, tp_Sinh(1.0), 'sinh golden');
  CheckNear(1.5430806348152437, tp_Cosh(1.0), 'cosh golden');
  CheckNear(0.7615941559557649, tp_Tanh(1.0), 'tanh golden');
  CheckNear(1.4436354751788103, tp_Asinh(2.0), 'asinh golden');
  CheckNear(1.3169578969248166, tp_Acosh(2.0), 'acosh golden');
  CheckNear(0.5493061443340549, tp_Atanh(0.5), 'atanh golden');
  CheckNear(5.0, tp_Hypot(3.0, 4.0), 'hypot golden');
  CheckNear(-1.0, tp_Fmod(-10.0, 3.0), 'fmod golden');
  CheckNear(1.0, tp_Remainder(10.0, 3.0), 'remainder golden');
  CheckNear(0.5, tp_Remainder(2.5, 1.0), 'remainder half even golden');
  CheckNear(-0.5, tp_Remainder(3.5, 1.0),
    'remainder half even up golden');

  CheckNear(0.5, tp_Frexp(8.0, E), 'frexp mantissa golden');
  Check(E = 4, 'frexp exponent golden');
  CheckNear(0.75, tp_Modf(2.75, IV), 'modf frac golden');
  CheckNear(2.0, IV, 'modf int golden');
  CheckNear(8.0, tp_Ldexp(0.5, 4), 'ldexp golden');
  CheckNear(2432902008176640000.0, tp_Factorial(20), 'factorial golden');
  CheckNear(120.0, tp_Comb(10, 3), 'comb golden');
  CheckNear(720.0, tp_Perm(10, 3), 'perm golden');
  Check(tp_Gcd(48, 36) = 12, 'gcd golden');
  Check(tp_Gcd(-48, 36) = 12, 'gcd negative golden');
  CheckNear(12.0, tp_Lcm(4, 6), 'lcm golden');

  B.Count := 10;
  for E := 0 to 9 do
    B.Data[E] := 0.1;
  CheckNear(1.0, tp_FsumBuf(B), 'fsum golden');
  CheckNear(1.0, tp_SumBuf(B), 'sum golden');
  B.Count := 3;
  B.Data[0] := 2.0;
  B.Data[1] := 3.0;
  B.Data[2] := 4.0;
  CheckNear(24.0, tp_ProdBuf(B), 'prod golden');
  CheckNear(1.0, tp_ProdBuf(B) / 24.0, 'prod sanity');

  { Domain errors }
  CheckNear(0.0, tp_Asin(2.0), 'asin domain returns 0');
  Check(tp_LastError = tp_MErrDomain, 'asin domain error code');
  CheckNear(0.0, tp_Log(-1.0), 'log domain returns 0');
  Check(tp_LastError = tp_MErrDomain, 'log domain error code');

  { erf / gamma goldens }
  CheckNear(0.8427007929497148, tp_Erf(1.0), 'erf(1) golden');
  CheckNear(-0.8427007929497148, tp_Erf(-1.0), 'erf(-1) golden');
  CheckNear(0.5204998778130465, tp_Erf(0.5), 'erf(0.5) golden');
  CheckNear(0.9953222650189527, tp_Erf(2.0), 'erf(2) golden');
  CheckNear(0.0, tp_Erf(0.0), 'erf(0) golden');
  CheckNear(0.15729920705028516, tp_Erfc(1.0), 'erfc(1) golden');
  CheckNear(1.8427007929497148, tp_Erfc(-1.0), 'erfc(-1) golden');
  CheckNear(0.0046777349810472645, tp_Erfc(2.0), 'erfc(2) golden');
  CheckNear(24.0, tp_Gamma(5.0), 'gamma(5) golden');
  CheckNear(1.7724538509055159, tp_Gamma(0.5), 'gamma(0.5) golden');
  CheckNear(0.886226925452758, tp_Gamma(1.5), 'gamma(1.5) golden');
  CheckNear(-3.544907701811032, tp_Gamma(-0.5), 'gamma(-0.5) golden');
  CheckNear(2.3632718012073544, tp_Gamma(-1.5), 'gamma(-1.5) golden');
  CheckNear(362880.0, tp_Gamma(10.0), 'gamma(10) golden');
  CheckNear(3.178053830347945, tp_Lgamma(5.0), 'lgamma(5) golden');
  CheckNear(0.5723649429247004, tp_Lgamma(0.5), 'lgamma(0.5) golden');
  CheckNear(1.265512123484645, tp_Lgamma(-0.5), 'lgamma(-0.5) golden');
  CheckNear(12.801827480081467, tp_Lgamma(10.0), 'lgamma(10) golden');
  CheckNear(0.0, tp_Gamma(0.0), 'gamma(0) returns 0');
  Check(tp_LastError = tp_MErrDomain, 'gamma pole error code');
  CheckNear(0.0, tp_Lgamma(0.0), 'lgamma(0) returns 0');
  Check(tp_LastError = tp_MErrDomain, 'lgamma pole error code');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
