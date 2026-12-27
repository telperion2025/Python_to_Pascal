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

{ &, |, ^ and ~ of random numbers, from Python 3.12: two numbers and the
  four results }
procedure TestBits;
const
  Rows: array[0..23, 0..5] of string = (
    ('-18446744073709551616', '18446744073709551615',
    '0', '-1',
    '-1', '18446744073709551615'),
    ('-4294967296', '-4294967296',
    '-4294967296', '-4294967296',
    '0', '4294967295'),
    ('0', '-1',
    '0', '-1',
    '-1', '-1'),
    ('-3272444790', '1326986382',
    '202388618', '-2147847026',
    '-2350235644', '3272444789'),
    ('-567970168', '6',
    '0', '-567970162',
    '-567970162', '567970167'),
    ('3746962816', '17736138445988525242',
    '1346507904', '17736138448388980154',
    '17736138447042472250', '-3746962817'),
    ('774616464410227861405389966', '2020730571',
    '1614890122', '774616464410227861811230415',
    '774616464410227860196340293', '-774616464410227861405389967'),
    ('397900185494973936', '-183283024353983993984',
    '1583349424547200', '-182886707517913567248',
    '-182888290867338114448', '-397900185494973937'),
    ('-10', '-19',
    '-28', '-1',
    '27', '9'),
    ('-9', '-12846677991095410117',
    '-12846677991095410125', '-1',
    '12846677991095410124', '8'),
    ('-2066817247', '-122408569',
    '-2138828543', '-50397273',
    '2088431270', '2066817246'),
    ('-30', '-932465682626264437480',
    '-932465682626264437504', '-6',
    '932465682626264437498', '29'),
    ('-5911444444', '215970020332892737271',
    '215970020332887475236', '-5906182409',
    '-215970020338793657645', '5911444443'),
    ('24', '415282252460231059480',
    '24', '415282252460231059480',
    '415282252460231059456', '-25'),
    ('-10879213987286309460', '-7987010093916925929',
    '-18374615557344985084', '-491608523858250305',
    '17883007033486734779', '10879213987286309459'),
    ('1463469466', '-730057528',
    '1412957320', '-679545382',
    '-2092502702', '-1463469467'),
    ('-849184561342793938399010412', '-14734772482429890300',
    '-849184570566236898726985468', '-5511329522101915244',
    '849184565054907376625070224', '849184561342793938399010411'),
    ('3097251414', '-68624264329718005411',
    '2424569940', '-68624264329045323937',
    '-68624264331469893877', '-3097251415'),
    ('502465049690185780031748223', '1590337249',
    '142612577', '502465049690185781479472895',
    '502465049690185781336860318', '-502465049690185780031748224'),
    ('-6252033990', '-119630366',
    '-6302433246', '-69231110',
    '6233202136', '6252033989'),
    ('15466290475439041243', '2107326736',
    '1435041808', '15466290476111326171',
    '15466290474676284363', '-15466290475439041244'),
    ('3114195261103809730', '-1084126514396852591',
    '2320558894738834560', '-290490148031877421',
    '-2611049042770711981', '-3114195261103809731'),
    ('-606459738', '820661683360786754300',
    '820661683360182708388', '-2413826',
    '-820661683360185122214', '606459737'),
    ('-5368419700510765377', '-131829773985988498423',
    '-137162041468123575287', '-36152218375688513',
    '137125889249747886774', '5368419700510765376'));
var
  I: Integer;
  X, Y: TBigNum;
begin
  for I := 0 to High(Rows) do
  begin
    X := BigNum.BigFromString(Rows[I, 0]);
    Y := BigNum.BigFromString(Rows[I, 1]);
    CheckStr(Rows[I, 2], BigNum.BigToString(BigNum.BigAnd(X, Y)),
      Rows[I, 0] + ' & ' + Rows[I, 1]);
    CheckStr(Rows[I, 3], BigNum.BigToString(BigNum.BigOr(X, Y)),
      Rows[I, 0] + ' | ' + Rows[I, 1]);
    CheckStr(Rows[I, 4], BigNum.BigToString(BigNum.BigXor(X, Y)),
      Rows[I, 0] + ' ^ ' + Rows[I, 1]);
    CheckStr(Rows[I, 5], BigNum.BigToString(BigNum.BigNot(X)),
      '~' + Rows[I, 0]);
  end;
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
  TestBits;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
