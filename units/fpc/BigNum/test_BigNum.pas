program test_BigNum;

{ Console test runner for the BigNum unit.
  Golden values were generated from real CPython 3.12 arbitrary-precision
  ints on 2026-12-06. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, MathX, BigNum;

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

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual, What +
    Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

{ values from Python 3.12 for faults that were found while commenting }
procedure TestLaterFixes;

  { a constant has more digits than a Double until it is passed on }
  function Same(A, B: Double): Boolean;
  begin
    Result := A = B;
  end;

begin
  Check(Same(BigNum.BigToDouble(BigNum.BigFromString('9007199254740993')),
    9007199254740992.0), 'to double: half goes down to even');
  Check(Same(BigNum.BigToDouble(BigNum.BigFromString('9007199254740995')),
    9007199254740996.0), 'to double: half goes up to even');
  Check(Same(BigNum.BigToDouble(BigNum.BigFromString('36028797018963971')),
    36028797018963968.0), 'to double: below half');
  Check(Same(BigNum.BigToDouble(BigNum.BigFromString(
    '-340282366920938500967723587130139836417')),
    -340282366920938501000000000000000000000.0),
    'to double: a bit far below decides');
  Check(Same(BigNum.BigScaleToDouble(BigNum.BigFromInt64(3), -1075),
    2 * 5e-324), 'scale: the smallest numbers');
  Check(Same(BigNum.BigScaleToDouble(BigNum.BigFromInt64(1), -1075),
    0.0), 'scale: half of the smallest number');
end;

var
  A, B, Q, R, T: TBigNum;
  I: Integer;
  V64: Int64;
  S: string;

begin
  PassCount := 0;
  FailCount := 0;

  // Construction / conversion roundtrips
  CheckStr('0', BigToString(BigFromInt64(0)), 'zero golden');
  CheckStr('-1', BigToString(BigFromInt64(-1)), 'minus one golden');
  CheckStr('9223372036854775807',
    BigToString(BigFromInt64(9223372036854775807)), 'int64 max golden');
  CheckStr('-9223372036854775808',
    BigToString(BigFromInt64(-9223372036854775808)), 'int64 min golden');
  CheckStr('123456789012345678901234567890',
    BigToString(BigFromString('123456789012345678901234567890')),
    'big decimal roundtrip golden');
  CheckStr('-9223372036854775808',
    BigToString(BigFromString('-9223372036854775808')), 'min via string golden');
  CheckStr('1000000', BigToString(BigFromString('1_000_000')),
    'underscore literal golden');
  CheckStr('-42', BigToString(BigFromString('  -42 ')),
    'whitespace literal golden');
  CheckStr('0', BigToString(BigFromString('-0')), 'negative zero normalised golden');

  // Arithmetic goldens
  CheckStr('-2', BigToString(BigAdd(BigFromInt64(-5), BigFromInt64(3))),
    'add mixed signs golden');
  CheckStr('-4', BigToString(BigSub(BigFromInt64(5), BigFromInt64(9))),
    'sub golden');
  CheckStr('12193263111415942687501905210',
    BigToString(BigMul(BigFromInt64(123456789),
      BigFromString('98765432101234567890'))), 'mul golden');
  CheckStr('1606938044258990275541962092341162602522202993782792835301376',
    BigToString(BigPow(BigFromInt64(2), 200)), '2^200 golden');
  CheckStr('174251498233690814305510551794710260107945042018748343',
    BigToString(BigPow(BigFromInt64(7), 63)), '7^63 golden');

  // factorial(50) and fib(100) by loop
  A := BigFromInt64(1);
  for I := 2 to 50 do
    A := BigMul(A, BigFromInt64(I));
  CheckStr(
    '30414093201713378043612608166064768844377641568960512000000000000',
    BigToString(A), 'factorial(50) golden');
  A := BigFromInt64(0);
  B := BigFromInt64(1);
  for I := 1 to 100 do
  begin
    T := BigAdd(A, B);
    A := B;
    B := T;
  end;
  CheckStr('354224848179261915075', BigToString(A), 'fib(100) golden');

  // GCD golden
  CheckStr('90',
    BigToString(BigGCD(BigFromString('123456789012345678901234567890'),
      BigFromString('98765432109876543210'))), 'gcd golden');
  CheckStr('6', BigToString(BigGCD(BigFromInt64(-12), BigFromInt64(18))),
    'gcd negative golden');

  // Floor division/modulo (Python semantics)
  A := BigNeg(BigAdd(BigPow(BigFromInt64(10), 40), BigFromInt64(12345)));
  B := BigFromInt64(999983);
  BigFloorDivMod(A, B, Q, R);
  CheckStr('-10000170002890049130835224198811380', BigToString(Q),
    'floor div negative quotient golden');
  CheckStr('194195', BigToString(R), 'floor mod positive remainder golden');
  A := BigAdd(BigPow(BigFromInt64(10), 40), BigFromInt64(12345));
  B := BigFromInt64(-999983);
  BigFloorDivMod(A, B, Q, R);
  CheckStr('-10000170002890049130835224198811380', BigToString(Q),
    'floor div by negative quotient golden');
  CheckStr('-194195', BigToString(R), 'floor mod negative remainder golden');
  BigFloorDivMod(BigFromInt64(-7), BigFromInt64(2), Q, R);
  Check((BigToInt64(Q) = -4) and (BigToInt64(R) = 1),
    'divmod(-7,2) floor golden');
  BigFloorDivMod(BigFromInt64(7), BigFromInt64(-2), Q, R);
  Check((BigToInt64(Q) = -4) and (BigToInt64(R) = -1),
    'divmod(7,-2) floor golden');

  // Shifts / bit length / compare
  CheckStr('1606938044258990275541962092341162602522202993782792835301376',
    BigToString(BigShl(BigFromInt64(1), 200)), 'shl golden');
  A := BigNeg(BigAdd(BigPow(BigFromInt64(2), 100), BigFromInt64(1)));
  CheckStr('-34359738369', BigToString(BigShr(A, 65)),
    'shr negative floor golden');
  Check(BigBitLength(BigPow(BigFromInt64(2), 200)) = 201,
    'bit_length 2^200 golden');
  Check(BigBitLength(BigPow(BigFromInt64(10), 50)) = 167,
    'bit_length 10^50 golden');
  Check(BigCompare(BigFromInt64(-5), BigFromInt64(3)) = -1,
    'compare sign golden');
  Check(BigCompare(BigPow(BigFromInt64(2), 100),
    BigPow(BigFromInt64(2), 99)) = 1, 'compare magnitude golden');
  Check(BigEqual(BigFromString('12345678901234567890'),
    BigFromString('12345678901234567890')), 'equal golden');
  Check(BigSign(BigFromInt64(-7)) = -1, 'sign golden');
  Check(BigSign(BigZero) = 0, 'sign zero golden');

  // Hex base roundtrip
  A := BigFromStringBase('1000000000000000000000000000000ff', 16);
  CheckStr('1000000000000000000000000000000ff',
    BigToStringBase(A, 16), 'hex roundtrip golden');
  CheckStr('340282366920938463463374607431768211711',
    BigToString(A), 'hex to decimal golden');

  // Double conversions
  Check(BigToInt64(BigFromDoubleExact(1.5)) = 1, 'fromdouble 1.5 truncates golden');
  Check(BigToInt64(BigFromDoubleExact(-1.5)) = -1, 'fromdouble -1.5 golden');
  Check(BigIsZero(BigFromDoubleExact(0.1)), 'fromdouble 0.1 truncates to zero golden');
  Check(Abs(BigToDouble(BigFromString('12345678901234567890')) -
    1.2345678901234568e19) / 1.2345678901234568e19 < 1e-12,
    'todouble golden');

  // Int64 extraction boundaries
  Check(BigTryToInt64(BigFromString('9223372036854775807'), V64) and
    (V64 = 9223372036854775807), 'toint64 max golden');
  Check(BigTryToInt64(BigFromString('-9223372036874755808'), V64) = False,
    'toint64 overflow detected (typo guard)');
  Check(not BigTryToInt64(BigFromString('9223372036854775808'), V64),
    'toint64 overflow golden');

  // === Errors ===

  try
    BigFromString('12a3');
    Check(False, 'bad literal raises (no exception)');
  except
    on E: EBigNumError do
      Check(True, 'bad literal raises');
  end;
  try
    BigFromString('');
    Check(False, 'empty literal raises (no exception)');
  except
    on E: EBigNumError do
      Check(True, 'empty literal raises');
  end;
  try
    BigFromString('_1');
    Check(False, 'leading underscore raises (no exception)');
  except
    on E: EBigNumError do
      Check(True, 'leading underscore raises');
  end;
  try
    BigFloorDivMod(BigFromInt64(1), BigZero, Q, R);
    Check(False, 'div by zero raises (no exception)');
  except
    on E: EBigNumError do
      Check(E.Message = 'division by zero', 'div by zero raises');
  end;
  try
    BigToInt64(BigFromString('9223372036854775808'));
    Check(False, 'toint64 overflow raises (no exception)');
  except
    on E: EBigNumError do
      Check(E.Message = 'integer overflow', 'toint64 overflow raises');
  end;
  try
    BigFromDoubleExact(MathX.Inf());
    Check(False, 'fromdouble inf raises (no exception)');
  except
    on E: EBigNumError do
      Check(True, 'fromdouble inf raises');
  end;
  S := '';
  S := S;

  TestLaterFixes;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
