program test_MathX;

{ Console test runner for the MathX unit.
  Known-answer golden values were generated from real CPython 3.12
  (Modules/mathmodule.c) on 2026-12-06. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, MathX;

var
  PassCount, FailCount: Integer;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure CheckNear(Expected, Actual: Double; const What: string);
begin
  Check(Abs(Expected - Actual) <= 1e-12 + Abs(Expected) * 1e-12, What +
    Format(' (expected %.17g, got %.17g)', [Expected, Actual]));
end;

procedure CheckInt64(Expected, Actual: Int64; const What: string);
begin
  Check(Expected = Actual, What +
    Format(' (expected %d, got %d)', [Expected, Actual]));
end;

{ values from Python 3.12 for faults that were found while commenting }
procedure TestLaterFixes;

  { a constant has more digits than a Double until it is passed on }
  function Same(A, B: Double): Boolean;
  begin
    Result := A = B;
  end;

begin
  Check(Same(MathX.Fmod(1e17, 3), 1.0), 'fmod 1e17');
  Check(Same(MathX.Fmod(1e300, 7), 1.0), 'fmod 1e300');
  Check(Same(MathX.Fmod(-1e17, 3), -1.0), 'fmod negative');
  Check(Same(MathX.Fmod(7 * 5e-324, 3 * 5e-324), 5e-324), 'fmod tiny');
  Check(Same(MathX.Remainder(1e17, 3), 1.0), 'remainder 1e17');
  Check(Same(MathX.Remainder(1e300, 7), 1.0), 'remainder 1e300');
  Check(Same(MathX.Remainder(1e300, 0.1),
    0.00011215964963492975), 'remainder 1e300 by 0.1');
  Check(Same(MathX.Remainder(5, 2), 1.0), 'remainder tie down');
  Check(Same(MathX.Remainder(7, 2), -1.0), 'remainder tie up');
  Check(Same(MathX.Pow(1.1, 37), 34.00394858615784), 'pow 1.1 37');
  Check(Same(MathX.Pow(1.0001, 12345), 3.4364476540328197), 'pow 1.0001');
  Check(Same(MathX.Pow(3, -5), 0.00411522633744856), 'pow negative');
  Check(Same(MathX.Pow(2, -1074), 5e-324), 'pow smallest');
  Check(Same(MathX.Pow(-MathX.Inf, 3), -MathX.Inf), 'pow -inf odd');
  Check(Same(MathX.Pow(0.5, -MathX.Inf), MathX.Inf), 'pow to -inf');
  Check(MathX.Copysign(1, MathX.Pow(-MathX.Inf, -3)) < 0,
    'pow -inf gives -0');
end;

var
  F, I: Double;
  Ex: Integer;
  M: Double;

begin
  PassCount := 0;
  FailCount := 0;

  // Constants (bit-identical to CPython's doubles)
  CheckNear(3.141592653589793, Pi, 'pi constant');
  CheckNear(2.718281828459045, E, 'e constant');
  CheckNear(6.283185307179586, Tau, 'tau constant');
  Check(IsInf(Inf()), 'inf is infinite');
  Check(IsNaN(NaN()), 'nan is nan');
  Check(IsFinite(1.5) and not IsFinite(Inf()) and not IsFinite(NaN()),
    'isfinite basics');

  // Trigonometric / hyperbolic goldens
  CheckNear(0.8414709848078965, Sin(1), 'sin golden');
  CheckNear(0.5403023058681398, Cos(1), 'cos golden');
  CheckNear(1.557407724654902, Tan(1), 'tan golden');
  CheckNear(0.30469265401539747, Asin(0.3), 'asin golden');
  CheckNear(1.266103672779499, Acos(0.3), 'acos golden');
  CheckNear(1.1071487177940906, Atan(2), 'atan golden');
  CheckNear(0.4636476090008061, Atan2(1, 2), 'atan2 golden');
  CheckNear(1.1752011936438014, Sinh(1), 'sinh golden');
  CheckNear(1.5430806348152437, Cosh(1), 'cosh golden');
  CheckNear(0.46211715726000974, Tanh(0.5), 'tanh golden');
  CheckNear(1.4436354751788103, Asinh(2), 'asinh golden');
  CheckNear(0.9624236501192069, Acosh(1.5), 'acosh golden');
  CheckNear(0.30951960420311175, Atanh(0.3), 'atanh golden');

  // Exponential / logarithmic goldens
  CheckNear(2.718281828459045, Exp(1), 'exp golden');
  CheckNear(1024.0, Exp2(10), 'exp2 golden');
  CheckNear(1.4142135623730951, Exp2(0.5), 'exp2 half golden');
  CheckNear(1.00000000005e-10, Expm1(1e-10), 'expm1 tiny golden');
  CheckNear(6.38905609893065, Expm1(2), 'expm1 golden');
  CheckNear(1.0, Log(E), 'log golden');
  CheckNear(3.0, Log2(8), 'log2 golden');
  CheckNear(2.0, Log10(100), 'log10 golden');
  CheckNear(9.999999999500001e-11, Log1p(1e-10), 'log1p tiny golden');
  CheckNear(0.4054651081081644, Log1p(0.5), 'log1p golden');

  // Power / hypot / remainder goldens
  CheckNear(1024.0, Pow(2, 10), 'pow golden');
  CheckNear(3.0, Pow(9, 0.5), 'pow sqrt golden');
  CheckNear(1.0, Pow(0, 0), 'pow(0,0) golden');
  CheckNear(5.0, Hypot(3, 4), 'hypot golden');
  CheckNear(1.4142135623730951e308, Hypot(1e308, 1e308), 'hypot big golden');
  Check(IsInf(Hypot(Inf(), NaN())), 'hypot inf/nan = inf golden');
  CheckNear(2.5, Fabs(-2.5), 'fabs golden');
  Check(Copysign(3, -1) = -3, 'copysign negative golden');
  Check(Copysign(-3, 1) = 3, 'copysign positive golden');
  CheckNear(-1.0, Fmod(-5, 2), 'fmod golden');
  CheckNear(1.0, Remainder(5, 2), 'remainder ties-to-even golden');
  CheckNear(-0.5, Remainder(7.5, 2), 'remainder golden');
  CheckNear(-1.0, Remainder(-5, 2), 'remainder negative golden');
  CheckNear(0.5, Remainder(6.5, 2), 'remainder 6.5/2 golden');
  CheckNear(180.0, Degrees(Pi), 'degrees golden');
  CheckNear(3.141592653589793, Radians(180), 'radians golden');

  // Special functions goldens
  CheckNear(0.5204998778130465, Erf(0.5), 'erf golden');
  CheckNear(0.8427007929497148, Erf(1), 'erf(1) golden');
  CheckNear(-0.9953222650189527, Erf(-2), 'erf(-2) golden');
  CheckNear(0.4795001221869535, Erfc(0.5), 'erfc golden');
  CheckNear(0.0046777349810472645, Erfc(2), 'erfc(2) golden');
  CheckNear(1.8427007929497148, Erfc(-1), 'erfc(-1) golden');
  CheckNear(24.0, Gamma(5), 'gamma(5) golden');
  CheckNear(1.7724538509055159, Gamma(0.5), 'gamma(0.5) golden');
  CheckNear(-3.544907701811032, Gamma(-0.5), 'gamma(-0.5) golden');
  CheckNear(0.886226925452758, Gamma(1.5), 'gamma(1.5) golden');
  CheckNear(2.3632718012073544, Gamma(-1.5), 'gamma(-1.5) golden');
  CheckNear(3.178053830347945, Lgamma(5), 'lgamma(5) golden');
  CheckNear(0.5723649429247004, Lgamma(0.5), 'lgamma(0.5) golden');
  CheckNear(1.265512123484645, Lgamma(-0.5), 'lgamma(-0.5) golden');
  CheckNear(-0.12078223763524543, Lgamma(1.5), 'lgamma(1.5) golden');
  CheckNear(3.0, Cbrt(27), 'cbrt golden');
  CheckNear(-2.0, Cbrt(-8), 'cbrt negative golden');
  CheckNear(1.2599210498948732, Cbrt(2), 'cbrt(2) golden');

  // Integer-valued goldens
  CheckInt64(2, Ceil(1.5), 'ceil golden');
  CheckInt64(-2, Floor(-1.5), 'floor golden');
  CheckInt64(-1, Trunc(-1.5), 'trunc golden');
  CheckInt64(-1, Ceil(-1.5), 'ceil negative golden');
  { beyond 32 bits (CPython 3.12.13, 2026-12-20) }
  CheckInt64(10000000000000000, Floor(1e16), 'floor(1e16) golden');
  CheckInt64(10000000000000000, Ceil(1e16), 'ceil(1e16) golden');
  CheckInt64(-3000000001, Floor(-3000000000.5), 'floor(-3e9-0.5) golden');
  CheckInt64(-3000000000, Ceil(-3000000000.5), 'ceil(-3e9-0.5) golden');
  CheckInt64(4294967296, Floor(4294967296.7), 'floor(2^32+0.7) golden');
  CheckInt64(2147483649, Ceil(2147483648.2), 'ceil(2^31+0.2) golden');
  CheckInt64(-9200000000000000000, Floor(-9.2e18), 'floor(-9.2e18) golden');
  CheckInt64(9200000000000000000, Ceil(9.2e18), 'ceil(9.2e18) golden');
  CheckInt64(1, Factorial(0), 'factorial(0) golden');
  CheckInt64(120, Factorial(5), 'factorial(5) golden');
  CheckInt64(2432902008176640000, Factorial(20), 'factorial(20) golden');
  CheckInt64(120, Comb(10, 3), 'comb golden');
  CheckInt64(0, Comb(5, 7), 'comb k>n golden');
  CheckInt64(155117520, Comb(30, 15), 'comb(30,15) golden');
  CheckInt64(720, Perm(10, 3), 'perm golden');
  CheckInt64(0, Perm(5, 7), 'perm k>n golden');
  CheckInt64(6, Gcd(12, 18), 'gcd golden');
  CheckInt64(6, Gcd(-12, 18), 'gcd negative golden');
  CheckInt64(0, Gcd(0, 0), 'gcd(0,0) golden');
  CheckInt64(6, GcdAll([12, 18, 30]), 'gcdall golden');
  CheckInt64(0, GcdAll([]), 'gcdall empty golden');
  CheckInt64(12, Lcm(4, 6), 'lcm golden');
  CheckInt64(0, Lcm(0, 5), 'lcm zero golden');
  CheckInt64(12, LcmAll([2, 3, 4]), 'lcmall golden');
  CheckInt64(1, LcmAll([]), 'lcmall empty golden');
  CheckInt64(4, Isqrt(17), 'isqrt golden');
  CheckInt64(0, Isqrt(0), 'isqrt(0) golden');
  CheckInt64(1000000000, Isqrt(1000000000000000000), 'isqrt(1e18) golden');
  CheckInt64(999999999, Isqrt(999999999999999999), 'isqrt big golden');

  // frexp / ldexp / modf / nextafter / ulp goldens
  Frexp(12.0, M, Ex);
  Check((M = 0.75) and (Ex = 4), 'frexp(12) golden');
  Frexp(0.125, M, Ex);
  Check((M = 0.5) and (Ex = -2), 'frexp(0.125) golden');
  Frexp(-3.0, M, Ex);
  Check((M = -0.75) and (Ex = 2), 'frexp(-3) golden');
  CheckNear(12.0, Ldexp(0.75, 4), 'ldexp golden');
  CheckNear(5e-324, Ldexp(1.0, -1074), 'ldexp min subnormal golden');
  Modf(-1.5, F, I);
  Check((F = -0.5) and (I = -1.0), 'modf golden');
  Modf(1.5, F, I);
  Check((F = 0.5) and (I = 1.0), 'modf positive golden');
  CheckNear(1.0000000000000002, Nextafter(1.0, 2.0), 'nextafter up golden');
  CheckNear(0.9999999999999999, Nextafter(1.0, 0.0), 'nextafter down golden');
  CheckNear(-5e-324, Nextafter(0.0, -1.0), 'nextafter from zero golden');
  Check(Nextafter(Ulp(0.0), 0.0) = 0.0, 'nextafter min subnormal to zero');
  CheckNear(5e-324, Ulp(0.0), 'ulp(0) golden');
  CheckNear(2.220446049250313e-16, Ulp(1.0), 'ulp(1) golden');
  CheckNear(8.881784197001252e-16, Ulp(4.0), 'ulp(4) golden');
  CheckNear(1.3877787807814457e-17, Ulp(0.1), 'ulp(0.1) golden');

  // isclose goldens
  Check(IsClose(1.0, 1.0), 'isclose equal');
  Check(IsClose(1.0, 1.0 + 1e-10), 'isclose default tol');
  Check(not IsClose(1.0, 1.01), 'isclose far');
  Check(IsClose(Inf(), Inf()), 'isclose inf equal');
  Check(not IsClose(Inf(), 1.0), 'isclose inf vs finite');
  Check(not IsClose(NaN(), NaN()), 'isclose nan');
  Check(IsClose(0.0, 1e-15, 0.0, 1e-12), 'isclose abs_tol');

  // fsum / sumprod / prod / dist goldens
  CheckNear(1.0, Fsum([0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1, 0.1]),
    'fsum tenths golden');
  CheckNear(1.0, Fsum([1e16, 1.0, -1e16]), 'fsum cancellation golden');
  CheckNear(0.0, Fsum([]), 'fsum empty golden');
  Check(IsInf(Fsum([Inf(), 1.0])), 'fsum inf golden');
  Check(IsNaN(Fsum([NaN(), 1.0])), 'fsum nan golden');
  CheckNear(32.0, SumProd([1, 2, 3], [4, 5, 6]), 'sumprod golden');
  CheckNear(1.0, SumProd([1e8, 1.0, 1e8], [1e8, 1.0, -1e8]),
    'sumprod cancellation golden');
  CheckNear(0.11000000000000001, SumProd([0.1, 0.2], [0.3, 0.4]),
    'sumprod decimals golden');
  CheckNear(24.0, Prod([2, 3, 4]), 'prod golden');
  CheckNear(1.0, Prod([]), 'prod empty golden');
  CheckNear(5.0, Dist([0, 0], [3, 4]), 'dist golden');
  CheckNear(3.0, Dist([1.0], [4.0]), 'dist 1d golden');
  CheckNear(0.0, Dist([], []), 'dist empty golden');
  Check(IsNaN(Log(NaN())), 'log(nan) propagates');
  Check(IsNaN(Sqrt(NaN())), 'sqrt(nan) propagates');
  CheckNear(1.0, Pow(NaN(), 0), 'pow(nan,0)=1 golden');
  Check(IsNaN(Fmod(NaN(), 1)), 'fmod(nan,1) propagates');

  // === Domain / range errors ===

  try
    Sqrt(-1);
    Check(False, 'sqrt(-1) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'sqrt(-1) raises');
  end;
  try
    Log(0);
    Check(False, 'log(0) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'log(0) raises');
  end;
  try
    Log1p(-1);
    Check(False, 'log1p(-1) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'log1p(-1) raises');
  end;
  try
    Asin(2);
    Check(False, 'asin(2) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'asin(2) raises');
  end;
  try
    Acosh(0.5);
    Check(False, 'acosh(0.5) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'acosh(0.5) raises');
  end;
  try
    Atanh(1);
    Check(False, 'atanh(1) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'atanh(1) raises');
  end;
  try
    Gamma(0);
    Check(False, 'gamma(0) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'gamma(0) raises');
  end;
  try
    Gamma(-2);
    Check(False, 'gamma(-2) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'gamma(-2) raises');
  end;
  { negative integers beyond 32 bits are poles too (CPython 3.12.13:
    gamma/lgamma(-3e9) and (-2^32) raise ValueError: math domain error) }
  try
    Gamma(-3e9);
    Check(False, 'gamma(-3e9) raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'math domain error', 'gamma(-3e9) raises');
  end;
  try
    LGamma(-4294967296.0);
    Check(False, 'lgamma(-2^32) raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'math domain error', 'lgamma(-2^32) raises');
  end;
  CheckNear(-62465634398.439644, LGamma(-3000000000.5),
    'lgamma(-3e9-0.5) golden');
  try
    Lgamma(0);
    Check(False, 'lgamma(0) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'lgamma(0) raises');
  end;
  try
    Gamma(172);
    Check(False, 'gamma(172) raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'math range error', 'gamma(172) range raises');
  end;
  try
    Exp(1000);
    Check(False, 'exp overflow raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'math range error', 'exp overflow raises');
  end;
  try
    Sinh(1000);
    Check(False, 'sinh overflow raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'math range error', 'sinh overflow raises');
  end;
  try
    Pow(0, -1);
    Check(False, 'pow(0,-1) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'pow(0,-1) raises');
  end;
  try
    Pow(-1, 0.5);
    Check(False, 'pow(-1,0.5) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'pow(-1,0.5) raises');
  end;
  try
    Fmod(1, 0);
    Check(False, 'fmod y=0 raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'fmod y=0 raises');
  end;
  try
    Remainder(1, 0);
    Check(False, 'remainder y=0 raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'remainder y=0 raises');
  end;
  try
    Ceil(Inf());
    Check(False, 'ceil(inf) raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'cannot convert float infinity to integer',
        'ceil(inf) raises');
  end;
  try
    Ceil(NaN());
    Check(False, 'ceil(nan) raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'cannot convert float NaN to integer',
        'ceil(nan) raises');
  end;
  try
    Ldexp(1.0, 10000);
    Check(False, 'ldexp overflow raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'ldexp overflow raises');
  end;

  try
    Sin(Inf());
    Check(False, 'sin(inf) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'sin(inf) raises');
  end;
  try
    Cos(Inf());
    Check(False, 'cos(inf) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'cos(inf) raises');
  end;
  try
    Tan(Inf());
    Check(False, 'tan(inf) raises (no exception)');
  except
    on E: EMathError do
      Check(True, 'tan(inf) raises');
  end;
  Check(IsInf(Log1p(Inf())), 'log1p(inf) golden');
  CheckNear(1.0, Erf(1.0e200), 'erf huge golden');
  CheckNear(0.0, Erfc(1.0e200), 'erfc huge golden');

  // === Integer-function errors (CPython 3.12 messages) ===

  try
    Factorial(-1);
    Check(False, 'factorial(-1) raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message =
        'factorial() not defined for negative values',
        'factorial(-1) raises');
  end;
  try
    Factorial(21);
    Check(False, 'factorial(21) overflow raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'math range error', 'factorial(21) overflow raises');
  end;
  try
    Comb(-1, 2);
    Check(False, 'comb n<0 raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'n must be a non-negative integer',
        'comb n<0 raises');
  end;
  try
    Comb(5, -1);
    Check(False, 'comb k<0 raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'k must be a non-negative integer',
        'comb k<0 raises');
  end;
  try
    Perm(-1, 0);
    Check(False, 'perm n<0 raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'n must be a non-negative integer',
        'perm n<0 raises');
  end;
  try
    Isqrt(-1);
    Check(False, 'isqrt(-1) raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'isqrt() argument must be nonnegative',
        'isqrt(-1) raises');
  end;
  try
    IsClose(1, 1, -1.0);
    Check(False, 'isclose negative tol raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'tolerances must be non-negative',
        'isclose negative tol raises');
  end;
  try
    Dist([1, 2], [1]);
    Check(False, 'dist mismatch raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message =
        'both points must have the same number of dimensions',
        'dist mismatch raises');
  end;
  try
    SumProd([1, 2], [1]);
    Check(False, 'sumprod mismatch raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'Inputs are not the same length',
        'sumprod mismatch raises');
  end;
  try
    Fsum([Inf(), -Inf()]);
    Check(False, 'fsum inf + -inf raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = '-inf + inf in fsum', 'fsum inf mix raises');
  end;
  try
    Fsum([1e308, 1e308]);
    Check(False, 'fsum intermediate overflow raises (no exception)');
  except
    on E: EMathError do
      Check(E.Message = 'intermediate overflow in fsum',
        'fsum intermediate overflow raises');
  end;

  TestLaterFixes;

  { hypot and dist to the last digit, on every platform }
  Check(MathX.Hypot(0.5, 3.409135037380275) = Double(3.4456061445112685),
    'hypot last digit golden');
  Check(MathX.Hypot(1.0, 7.389975281125157) = Double(7.457327581355189),
    'hypot last digit golden 2');
  Check(MathX.Dist([0.5, 0.0], [0.0, 8.316662355154357]) =
    Double(8.331678866209476), 'dist last digit golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
