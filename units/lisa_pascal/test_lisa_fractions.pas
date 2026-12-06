program test_lisa_fractions;

{ Console test runner for the lisa_fractions unit (Lisa Pascal).
  Goldens mirror CPython fractions.Fraction (see FPC Fractions
  tests). NOT built in the verification environment (no Lisa
  toolchain); kept for the target. Exits 0 on success,
  1 on failure. }


uses lisa_bignum, lisa_fractions;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  A, B, R: lisa_Fraction;
  NB, DB: lisa_BigVal;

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

procedure CheckFrac(var X: lisa_Fraction; Expected: string; Msg: TMsg);
var
  Got: string;
begin
  Got := lisa_FracToString(X);
  Check(Got = Expected, Msg);
  if Got <> Expected then
    WriteLn('  expected [', Expected, '] got [', Got, ']');
end;

begin
  PassCount := 0;
  FailCount := 0;

  Check(lisa_FracFromLongInts(6, 8, A), 'from ints ok');
  CheckFrac(A, '3/4', 'normalize 6/8 golden');
  Check(lisa_FracFromLongInts(1, -2, A), 'negative den ok');
  CheckFrac(A, '-1/2', 'sign moves to numerator golden');
  Check(lisa_FracFromLongInts(0, 5, A), 'zero ok');
  CheckFrac(A, '0', 'zero normalized golden');
  Check(not lisa_FracFromLongInts(1, 0, A), 'zero denominator fails');
  Check(lisa_FLastError = lisa_FErrZeroDen, 'zero denominator error code');

  lisa_FracFromLongInts(1, 3, A);
  lisa_FracFromLongInts(1, 6, B);
  Check(lisa_FracAdd(A, B, R), 'add ok');
  CheckFrac(R, '1/2', '1/3 + 1/6 golden');
  Check(lisa_FracSub(A, B, R), 'sub ok');
  CheckFrac(R, '1/6', '1/3 - 1/6 golden');
  Check(lisa_FracMul(A, B, R), 'mul ok');
  CheckFrac(R, '1/18', '1/3 * 1/6 golden');
  Check(lisa_FracDiv(A, B, R), 'div ok');
  CheckFrac(R, '2', '1/3 / 1/6 golden');
  Check(lisa_FracIsInteger(R), 'is integer golden');
  lisa_FracFromLongInts(1, 3, A);
  lisa_FracFromLongInts(1, 2, B);
  Check(lisa_FracCompare(A, B) = -1, 'compare 1/3 < 1/2 golden');
  Check(lisa_FracCompare(B, A) = 1, 'compare 1/2 > 1/3 golden');
  Check(lisa_FracCompare(A, A) = 0, 'compare equal golden');
  Check(not lisa_FracIsInteger(A), 'not integer golden');

  { BigVal constructor with values beyond LongInt }
  NB := lisa_BigFromString('12345678901234567890');
  DB := lisa_BigFromString('24691357802469135780');
  Check(lisa_FracFromBigVals(NB, DB, R), 'big constructor ok');
  CheckFrac(R, '1/2', 'big normalize golden');

  { Division by zero fraction }
  lisa_FracFromLongInts(0, 1, B);
  lisa_FracFromLongInts(1, 2, A);
  Check(not lisa_FracDiv(A, B, R), 'div by zero fraction fails');
  Check(lisa_FLastError = lisa_FErrZeroDen, 'div by zero error code');

  { limit_denominator goldens }
  lisa_FracFromLongInts(355, 113, A);
  Check(lisa_FracLimitDenominator(A, 10, R), 'limit 10 ok');
  CheckFrac(R, '22/7', 'limit_denominator 10 golden');
  Check(lisa_FracLimitDenominator(A, 100, R), 'limit 100 ok');
  CheckFrac(R, '311/99', 'limit_denominator 100 golden');
  lisa_FracFromLongInts(1, 3, A);
  Check(lisa_FracLimitDenominator(A, 2, R), 'limit 2 ok');
  CheckFrac(R, '1/2', 'limit_denominator small golden');
  lisa_FracFromLongInts(-355, 113, A);
  Check(lisa_FracLimitDenominator(A, 10, R), 'limit negative ok');
  CheckFrac(R, '-22/7', 'limit_denominator negative golden');
  Check(not lisa_FracLimitDenominator(A, 0, R), 'limit 0 fails');
  Check(lisa_FLastError = lisa_FErrBadLimit, 'limit bad error code');
  lisa_FracFromLongInts(22, 7, A);
  Check(lisa_FracLimitDenominator(A, 10, R), 'limit exact ok');
  CheckFrac(R, '22/7', 'limit_denominator exact golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
