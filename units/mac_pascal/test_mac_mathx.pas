program test_mac_mathx;

{ Console test runner for the mac_mathx unit (Macintosh Pascal dialect).
  Goldens were generated from real CPython math on 2026-12-06.
  Build: fpc test_mac_mathx.pas
  Exits 0 on success, 1 on failure. }

{$mode macpas}

uses mac_mathx;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  B: mac_DBuffer;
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
  Diff := mac_Fabs(Expected - Actual);
  Scale := mac_Fabs(Expected);
  if mac_Fabs(Actual) > Scale then
    Scale := mac_Fabs(Actual);
  Check(Diff <= Scale * 1.0E-12 + 1.0E-15, Msg);
  if Diff > Scale * 1.0E-12 + 1.0E-15 then
    WriteLn('  expected ', Expected, ' got ', Actual);
end;

begin
  PassCount := 0;
  FailCount := 0;

  CheckNear(3.5, mac_Fabs(-3.5), 'fabs golden');
  CheckNear(-3.0, mac_Floor(-2.5), 'floor golden');
  CheckNear(-2.0, mac_Ceil(-2.5), 'ceil golden');
  CheckNear(-2.0, mac_Trunc(-2.7), 'trunc golden');
  CheckNear(2.0, mac_Floor(2.5), 'floor pos golden');
  CheckNear(3.0, mac_Ceil(2.5), 'ceil pos golden');
  CheckNear(-3.0, mac_Copysign(3.0, -1.0), 'copysign golden');
  Check(mac_IsClose(1.0, 1.0 + 1.0E-10, 1.0E-9, 0.0), 'isclose golden');
  Check(not mac_IsClose(1.0, 1.1, 1.0E-9, 0.0), 'isclose false golden');
  CheckNear(90.0, mac_Degrees(Pi / 2.0), 'degrees golden');
  CheckNear(Pi, mac_Radians(180.0), 'radians golden');

  Check(mac_IsInf(mac_PosInf), 'isinf pos golden');
  Check(mac_IsInf(mac_NegInf), 'isinf neg golden');
  Check(mac_IsNan(mac_NaN), 'isnan golden');
  Check(mac_IsFinite(1.5), 'isfinite golden');
  Check(not mac_IsFinite(mac_PosInf), 'not finite inf golden');
  CheckNear(2.220446049250313E-16, mac_Ulp(1.0), 'ulp 1 golden');
  Check(mac_Ulp(0.0) > 0.0, 'ulp 0 positive golden');
  Check(mac_Ulp(0.0) = mac_Nextafter(0.0, 1.0), 'ulp 0 is nextafter golden');
  CheckNear(1.0000000000000002, mac_Nextafter(1.0, 2.0),
    'nextafter golden');
  CheckNear(0.9999999999999999, mac_Nextafter(1.0, 0.0),
    'nextafter down golden');

  CheckNear(1.4142135623730951, mac_Sqrt(2.0), 'sqrt golden');
  CheckNear(0.0, mac_Sqrt(-1.0), 'sqrt domain returns 0');
  Check(mac_LastError = mac_MErrDomain, 'sqrt domain error code');
  CheckNear(2.718281828459045, mac_Exp(1.0), 'exp golden');
  CheckNear(1024.0, mac_Exp2(10.0), 'exp2 golden');
  CheckNear(1.000000005E-8, mac_Expm1(1.0E-8), 'expm1 small golden');
  CheckNear(1.0, mac_Log(2.718281828459045), 'log golden');
  CheckNear(10.0, mac_Log2(1024.0), 'log2 golden');
  CheckNear(3.0, mac_Log10(1000.0), 'log10 golden');
  CheckNear(9.99999995E-9, mac_Log1p(1.0E-8), 'log1p small golden');
  CheckNear(1024.0, mac_Pow(2.0, 10.0), 'pow golden');
  CheckNear(0.125, mac_Pow(2.0, -3.0), 'pow negative golden');
  CheckNear(1.4142135623730951, mac_Pow(2.0, 0.5), 'pow frac golden');

  CheckNear(0.8414709848078965, mac_Sin(1.0), 'sin golden');
  CheckNear(0.5403023058681398, mac_Cos(1.0), 'cos golden');
  CheckNear(0.5463024898437905, mac_Tan(0.5), 'tan golden');
  CheckNear(0.5235987755982988, mac_Asin(0.5), 'asin golden');
  CheckNear(Pi / 3.0, mac_Acos(0.5), 'acos golden');
  CheckNear(0.7853981633974483, mac_Atan(1.0), 'atan golden');
  CheckNear(0.7853981633974483, mac_Atan2(1.0, 1.0), 'atan2 golden');
  CheckNear(2.356194490192345, mac_Atan2(1.0, -1.0), 'atan2 q2 golden');
  CheckNear(1.1752011936438014, mac_Sinh(1.0), 'sinh golden');
  CheckNear(1.5430806348152437, mac_Cosh(1.0), 'cosh golden');
  CheckNear(0.7615941559557649, mac_Tanh(1.0), 'tanh golden');
  CheckNear(1.4436354751788103, mac_Asinh(2.0), 'asinh golden');
  CheckNear(1.3169578969248166, mac_Acosh(2.0), 'acosh golden');
  CheckNear(0.5493061443340549, mac_Atanh(0.5), 'atanh golden');
  CheckNear(5.0, mac_Hypot(3.0, 4.0), 'hypot golden');
  CheckNear(-1.0, mac_Fmod(-10.0, 3.0), 'fmod golden');
  CheckNear(1.0, mac_Remainder(10.0, 3.0), 'remainder golden');
  CheckNear(0.5, mac_Remainder(2.5, 1.0), 'remainder half even golden');
  CheckNear(-0.5, mac_Remainder(3.5, 1.0),
    'remainder half even up golden');

  CheckNear(0.5, mac_Frexp(8.0, E), 'frexp mantissa golden');
  Check(E = 4, 'frexp exponent golden');
  CheckNear(0.75, mac_Modf(2.75, IV), 'modf frac golden');
  CheckNear(2.0, IV, 'modf int golden');
  CheckNear(8.0, mac_Ldexp(0.5, 4), 'ldexp golden');
  CheckNear(2432902008176640000.0, mac_Factorial(20), 'factorial golden');
  CheckNear(120.0, mac_Comb(10, 3), 'comb golden');
  CheckNear(720.0, mac_Perm(10, 3), 'perm golden');
  Check(mac_Gcd(48, 36) = 12, 'gcd golden');
  Check(mac_Gcd(-48, 36) = 12, 'gcd negative golden');
  CheckNear(12.0, mac_Lcm(4, 6), 'lcm golden');

  B.Count := 10;
  for E := 0 to 9 do
    B.Data[E] := 0.1;
  CheckNear(1.0, mac_FsumBuf(B), 'fsum golden');
  CheckNear(1.0, mac_SumBuf(B), 'sum golden');
  B.Count := 3;
  B.Data[0] := 2.0;
  B.Data[1] := 3.0;
  B.Data[2] := 4.0;
  CheckNear(24.0, mac_ProdBuf(B), 'prod golden');
  CheckNear(1.0, mac_ProdBuf(B) / 24.0, 'prod sanity');

  { Domain errors }
  CheckNear(0.0, mac_Asin(2.0), 'asin domain returns 0');
  Check(mac_LastError = mac_MErrDomain, 'asin domain error code');
  CheckNear(0.0, mac_Log(-1.0), 'log domain returns 0');
  Check(mac_LastError = mac_MErrDomain, 'log domain error code');

  { erf / gamma goldens }
  CheckNear(0.8427007929497148, mac_Erf(1.0), 'erf(1) golden');
  CheckNear(-0.8427007929497148, mac_Erf(-1.0), 'erf(-1) golden');
  CheckNear(0.5204998778130465, mac_Erf(0.5), 'erf(0.5) golden');
  CheckNear(0.9953222650189527, mac_Erf(2.0), 'erf(2) golden');
  CheckNear(0.0, mac_Erf(0.0), 'erf(0) golden');
  CheckNear(0.15729920705028516, mac_Erfc(1.0), 'erfc(1) golden');
  CheckNear(1.8427007929497148, mac_Erfc(-1.0), 'erfc(-1) golden');
  CheckNear(0.0046777349810472645, mac_Erfc(2.0), 'erfc(2) golden');
  CheckNear(24.0, mac_Gamma(5.0), 'gamma(5) golden');
  CheckNear(1.7724538509055159, mac_Gamma(0.5), 'gamma(0.5) golden');
  CheckNear(0.886226925452758, mac_Gamma(1.5), 'gamma(1.5) golden');
  CheckNear(-3.544907701811032, mac_Gamma(-0.5), 'gamma(-0.5) golden');
  CheckNear(2.3632718012073544, mac_Gamma(-1.5), 'gamma(-1.5) golden');
  CheckNear(362880.0, mac_Gamma(10.0), 'gamma(10) golden');
  CheckNear(3.178053830347945, mac_Lgamma(5.0), 'lgamma(5) golden');
  CheckNear(0.5723649429247004, mac_Lgamma(0.5), 'lgamma(0.5) golden');
  CheckNear(1.265512123484645, mac_Lgamma(-0.5), 'lgamma(-0.5) golden');
  CheckNear(12.801827480081467, mac_Lgamma(10.0), 'lgamma(10) golden');
  CheckNear(0.0, mac_Gamma(0.0), 'gamma(0) returns 0');
  Check(mac_LastError = mac_MErrDomain, 'gamma pole error code');
  CheckNear(0.0, mac_Lgamma(0.0), 'lgamma(0) returns 0');
  Check(mac_LastError = mac_MErrDomain, 'lgamma pole error code');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
