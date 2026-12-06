program test_lisa_decimal;

{ Console test runner for the lisa_decimal unit (Lisa Pascal).
  Goldens mirror CPython decimal behaviour (see FPC DecimalX
  tests). NOT built in the verification environment (no Lisa
  toolchain); kept for the target. Exits 0 on success,
  1 on failure. }


uses lisa_bignum, lisa_decimal;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  A, B, R: lisa_DecVal;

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

function DVal(S: string): lisa_DecVal;
var
  D: lisa_DecVal;
  Ok: Boolean;
begin
  Ok := lisa_DecValFromString(S, D);
  DVal := D;
end;

procedure CheckDec(var X: lisa_DecVal; Expected: string; Msg: TMsg);
var
  Got: string;
begin
  Got := lisa_DecValToString(X);
  Check(Got = Expected, Msg);
  if Got <> Expected then
    WriteLn('  expected [', Expected, '] got [', Got, ']');
end;

begin
  PassCount := 0;
  FailCount := 0;

  lisa_DecValSetPrecision(28);

  A := DVal('1.00');
  B := DVal('2.00');
  Check(lisa_DecValAdd(A, B, R), 'add ok');
  CheckDec(R, '3.00', 'add trailing zeros golden');
  Check(lisa_DecValMul(A, B, R), 'mul ok');
  CheckDec(R, '2.0000', 'mul trailing zeros golden');
  Check(lisa_DecValSub(B, A, R), 'sub ok');
  CheckDec(R, '1.00', 'sub golden');

  A := DVal('1');
  B := DVal('3');
  Check(lisa_DecValDiv(A, B, R), 'div ok');
  CheckDec(R, '0.3333333333333333333333333333', 'div 1/3 golden');
  A := DVal('1');
  B := DVal('8');
  lisa_DecValDiv(A, B, R);
  CheckDec(R, '0.125', 'div 1/8 golden');
  A := DVal('10');
  B := DVal('2');
  lisa_DecValDiv(A, B, R);
  CheckDec(R, '5', 'div 10/2 golden');
  A := DVal('1.5');
  B := DVal('1.5');
  lisa_DecValMul(A, B, R);
  CheckDec(R, '2.25', 'mul 1.5 golden');

  { Precision rounding on add }
  A := DVal('123456789012345678901234567890');
  B := DVal('1');
  lisa_DecValAdd(A, B, R);
  CheckDec(R, '1.234567890123456789012345679E+29',
    'add precision golden');
  A := DVal('9999999999999999999999999999');
  lisa_DecValAdd(A, B, R);
  CheckDec(R, '1.000000000000000000000000000E+28',
    'add overflow precision golden');

  { Quantize and rounding modes }
  A := DVal('2.5');
  Check(lisa_DecValQuantize(A, 0, lisa_RoundHalfEven, R), 'quantize ok');
  CheckDec(R, '2', 'quantize half even down golden');
  A := DVal('3.5');
  lisa_DecValQuantize(A, 0, lisa_RoundHalfEven, R);
  CheckDec(R, '4', 'quantize half even up golden');
  A := DVal('-2.5');
  lisa_DecValQuantize(A, 0, lisa_RoundHalfEven, R);
  CheckDec(R, '-2', 'quantize negative half even golden');
  A := DVal('123.456');
  lisa_DecValQuantize(A, -2, lisa_RoundHalfEven, R);
  CheckDec(R, '123.46', 'quantize cents golden');
  A := DVal('1.2345');
  lisa_DecValQuantize(A, -3, lisa_RoundHalfUp, R);
  CheckDec(R, '1.235', 'quantize half up golden');
  lisa_DecValQuantize(A, -3, lisa_RoundHalfEven, R);
  CheckDec(R, '1.234', 'quantize half even golden');
  lisa_DecValQuantize(A, -3, lisa_RoundDown, R);
  CheckDec(R, '1.234', 'quantize down golden');
  A := DVal('-1.231');
  lisa_DecValQuantize(A, -2, lisa_RoundFloor, R);
  CheckDec(R, '-1.24', 'quantize floor golden');
  lisa_DecValQuantize(A, -2, lisa_RoundCeiling, R);
  CheckDec(R, '-1.23', 'quantize ceiling golden');

  { Formatting }
  A := DVal('1E+30');
  CheckDec(A, '1E+30', 'format sci golden');
  A := DVal('0.0000001');
  CheckDec(A, '1E-7', 'format small sci golden');
  A := DVal('0.000001');
  CheckDec(A, '0.000001', 'format small fixed golden');
  A := DVal('-0.5');
  CheckDec(A, '-0.5', 'format negative golden');
  A := DVal('1.23E-4');
  CheckDec(A, '0.000123', 'format exp input golden');

  { Compare }
  A := DVal('1.5');
  B := DVal('1.45');
  Check(lisa_DecValCompare(A, B) = 1, 'compare greater golden');
  Check(lisa_DecValCompare(B, A) = -1, 'compare less golden');
  Check(lisa_DecValCompare(A, A) = 0, 'compare equal golden');
  B := DVal('-1.5');
  Check(lisa_DecValCompare(A, B) = 1, 'compare signs golden');

  { Errors }
  Check(not lisa_DecValFromString('12x3', R), 'parse invalid fails');
  Check(lisa_LastError = lisa_DErrParse, 'parse error code');
  A := DVal('1');
  B := DVal('0');
  Check(not lisa_DecValDiv(A, B, R), 'div by zero fails');
  Check(lisa_LastError = lisa_DErrDivZero, 'div zero error code');
  lisa_DecValSetPrecision(0);
  Check(lisa_LastError = lisa_DErrPrecision, 'bad precision error code');
  lisa_DecValSetPrecision(28);

  { Precision setter affects division }
  lisa_DecValSetPrecision(10);
  A := DVal('1');
  B := DVal('3');
  lisa_DecValDiv(A, B, R);
  CheckDec(R, '0.3333333333', 'prec10 div golden');
  lisa_DecValSetPrecision(28);

  { Sqrt goldens }
  A := DVal('2');
  Check(lisa_DecValSqrt(A, R), 'sqrt ok');
  CheckDec(R, '1.414213562373095048801688724', 'sqrt 2 golden');
  A := DVal('4');
  lisa_DecValSqrt(A, R);
  CheckDec(R, '2', 'sqrt 4 golden');
  A := DVal('1.44');
  lisa_DecValSqrt(A, R);
  CheckDec(R, '1.2', 'sqrt 1.44 golden');
  A := DVal('0.01');
  lisa_DecValSqrt(A, R);
  CheckDec(R, '0.1', 'sqrt 0.01 golden');
  A := DVal('15241578750190521');
  lisa_DecValSqrt(A, R);
  CheckDec(R, '123456789', 'sqrt big perfect square golden');
  A := DVal('0');
  lisa_DecValSqrt(A, R);
  CheckDec(R, '0', 'sqrt zero golden');
  A := DVal('-1');
  Check(not lisa_DecValSqrt(A, R), 'sqrt negative fails');
  Check(lisa_LastError = lisa_DErrDomain, 'sqrt domain error code');
  lisa_DecValSetPrecision(10);
  A := DVal('2');
  lisa_DecValSqrt(A, R);
  CheckDec(R, '1.414213562', 'sqrt prec10 golden');
  lisa_DecValSetPrecision(28);

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
