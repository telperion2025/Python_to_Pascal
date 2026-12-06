program test_tp_fractions;

{ Console test runner for the tp_fractions unit (Turbo Pascal).
  Goldens mirror CPython fractions.Fraction (see FPC Fractions
  tests). Build: fpc tp_bignum.pas, then tp_fractions.pas, then test.
  Exits 0 on success, 1 on failure. }

{$mode tp}

uses tp_bignum, tp_fractions;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  A, B, R: tp_Fraction;
  NB, DB: tp_BigVal;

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

procedure CheckFrac(var X: tp_Fraction; Expected: string; Msg: TMsg);
var
  Got: string;
begin
  Got := tp_FracToString(X);
  Check(Got = Expected, Msg);
  if Got <> Expected then
    WriteLn('  expected [', Expected, '] got [', Got, ']');
end;

begin
  PassCount := 0;
  FailCount := 0;

  Check(tp_FracFromLongInts(6, 8, A), 'from ints ok');
  CheckFrac(A, '3/4', 'normalize 6/8 golden');
  Check(tp_FracFromLongInts(1, -2, A), 'negative den ok');
  CheckFrac(A, '-1/2', 'sign moves to numerator golden');
  Check(tp_FracFromLongInts(0, 5, A), 'zero ok');
  CheckFrac(A, '0', 'zero normalized golden');
  Check(not tp_FracFromLongInts(1, 0, A), 'zero denominator fails');
  Check(tp_FLastError = tp_FErrZeroDen, 'zero denominator error code');

  tp_FracFromLongInts(1, 3, A);
  tp_FracFromLongInts(1, 6, B);
  Check(tp_FracAdd(A, B, R), 'add ok');
  CheckFrac(R, '1/2', '1/3 + 1/6 golden');
  Check(tp_FracSub(A, B, R), 'sub ok');
  CheckFrac(R, '1/6', '1/3 - 1/6 golden');
  Check(tp_FracMul(A, B, R), 'mul ok');
  CheckFrac(R, '1/18', '1/3 * 1/6 golden');
  Check(tp_FracDiv(A, B, R), 'div ok');
  CheckFrac(R, '2', '1/3 / 1/6 golden');
  Check(tp_FracIsInteger(R), 'is integer golden');
  tp_FracFromLongInts(1, 3, A);
  tp_FracFromLongInts(1, 2, B);
  Check(tp_FracCompare(A, B) = -1, 'compare 1/3 < 1/2 golden');
  Check(tp_FracCompare(B, A) = 1, 'compare 1/2 > 1/3 golden');
  Check(tp_FracCompare(A, A) = 0, 'compare equal golden');
  Check(not tp_FracIsInteger(A), 'not integer golden');

  { BigVal constructor with values beyond LongInt }
  NB := tp_BigFromString('12345678901234567890');
  DB := tp_BigFromString('24691357802469135780');
  Check(tp_FracFromBigVals(NB, DB, R), 'big constructor ok');
  CheckFrac(R, '1/2', 'big normalize golden');

  { Division by zero fraction }
  tp_FracFromLongInts(0, 1, B);
  tp_FracFromLongInts(1, 2, A);
  Check(not tp_FracDiv(A, B, R), 'div by zero fraction fails');
  Check(tp_FLastError = tp_FErrZeroDen, 'div by zero error code');

  { limit_denominator goldens }
  tp_FracFromLongInts(355, 113, A);
  Check(tp_FracLimitDenominator(A, 10, R), 'limit 10 ok');
  CheckFrac(R, '22/7', 'limit_denominator 10 golden');
  Check(tp_FracLimitDenominator(A, 100, R), 'limit 100 ok');
  CheckFrac(R, '311/99', 'limit_denominator 100 golden');
  tp_FracFromLongInts(1, 3, A);
  Check(tp_FracLimitDenominator(A, 2, R), 'limit 2 ok');
  CheckFrac(R, '1/2', 'limit_denominator small golden');
  tp_FracFromLongInts(-355, 113, A);
  Check(tp_FracLimitDenominator(A, 10, R), 'limit negative ok');
  CheckFrac(R, '-22/7', 'limit_denominator negative golden');
  Check(not tp_FracLimitDenominator(A, 0, R), 'limit 0 fails');
  Check(tp_FLastError = tp_FErrBadLimit, 'limit bad error code');
  tp_FracFromLongInts(22, 7, A);
  Check(tp_FracLimitDenominator(A, 10, R), 'limit exact ok');
  CheckFrac(R, '22/7', 'limit_denominator exact golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
