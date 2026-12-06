program test_tp_bignum;

{ Console test runner for the tp_bignum unit (Turbo Pascal dialect).
  Goldens mirror Python int arithmetic (see FPC BigNum tests).
  Build: fpc test_tp_bignum.pas
  Exits 0 on success, 1 on failure. }

{$mode tp}

uses tp_bignum;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  A, B, R, Q: tp_BigVal;
  S: string;
  Rem: LongWord;
  I: Integer;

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

procedure CheckStr(var X: tp_BigVal; Expected: string; Msg: TMsg);
var
  Got: string;
begin
  Got := tp_BigToString(X);
  Check(Got = Expected, Msg);
  if Got <> Expected then
    WriteLn('  expected [', Expected, '] got [', Got, ']');
end;

begin
  PassCount := 0;
  FailCount := 0;

  tp_BigFromLongInt(0, A);
  Check(tp_BigIsZero(A), 'zero is zero');
  CheckStr(A, '0', 'zero tostring golden');
  tp_BigFromLongInt(-42, A);
  CheckStr(A, '-42', 'fromlongint negative golden');
  tp_BigFromLongInt(123456789, A);
  CheckStr(A, '123456789', 'roundtrip golden');

  A := tp_BigFromString('18446744073709551616'); { 2^64 }
  Check(tp_LastError = tp_ErrNone, 'parse 2^64 no error');
  CheckStr(A, '18446744073709551616', 'parse 2^64 golden');
  A := tp_BigFromString('-99999999999999999999999999');
  CheckStr(A, '-99999999999999999999999999', 'parse negative big golden');
  A := tp_BigFromString('12x3');
  Check(tp_LastError = tp_ErrParse, 'parse invalid error code');
  Check(tp_BigIsZero(A), 'parse invalid gives zero');
  A := tp_BigFromString('');
  Check(tp_LastError = tp_ErrParse, 'parse empty error code');

  { Add with carry across limbs: (2^64 - 1) + 1 }
  A := tp_BigFromString('18446744073709551615');
  B := tp_BigFromString('1');
  tp_BigAdd(A, B, R);
  CheckStr(R, '18446744073709551616', 'add carry golden');

  { Sub borrow across limbs }
  tp_BigSub(R, B, A);
  CheckStr(A, '18446744073709551615', 'sub borrow golden');

  { Negative arithmetic }
  A := tp_BigFromString('-5');
  B := tp_BigFromString('3');
  tp_BigAdd(A, B, R);
  CheckStr(R, '-2', 'add negative golden');
  tp_BigSub(A, B, R);
  CheckStr(R, '-8', 'sub negative golden');
  tp_BigSub(B, A, R);
  CheckStr(R, '8', 'sub from negative golden');

  { Compare }
  A := tp_BigFromString('-10');
  B := tp_BigFromString('2');
  Check(tp_BigCompare(A, B) = -1, 'compare neg<pos golden');
  Check(tp_BigCompare(B, A) = 1, 'compare pos>neg golden');
  Check(tp_BigCompare(A, A) = 0, 'compare equal golden');
  B := tp_BigFromString('-20');
  Check(tp_BigCompare(A, B) = 1, 'compare -10>-20 golden');

  { Mul }
  A := tp_BigFromString('123456789');
  B := tp_BigFromString('987654321');
  tp_BigMul(A, B, R);
  CheckStr(R, '121932631112635269', 'mul golden');
  B := tp_BigFromString('-987654321');
  tp_BigMul(A, B, R);
  CheckStr(R, '-121932631112635269', 'mul negative golden');
  B := tp_BigFromString('0');
  tp_BigMul(A, B, R);
  Check(tp_BigIsZero(R), 'mul by zero golden');

  { MulSmall factorial 20 }
  tp_BigFromLongInt(1, A);
  for I := 2 to 20 do
    tp_BigMulSmall(A, LongWord(I));
  CheckStr(A, '2432902008176640000', 'factorial 20 golden');

  { DivModSmall }
  A := tp_BigFromString('121932631112635269');
  Rem := tp_BigDivModSmall(A, 1000000000, Q);
  CheckStr(Q, '121932631', 'divmod quotient golden');
  Check(Rem = 112635269, 'divmod remainder golden');
  Rem := tp_BigDivModSmall(A, 0, Q);
  Check(tp_LastError = tp_ErrDivZero, 'divmod zero error code');

  { Big divmod (truncating) }
  A := tp_BigFromString('18446744073709551616');
  B := tp_BigFromString('3');
  Check(tp_BigDivMod(A, B, Q, R), 'big divmod succeeds');
  CheckStr(Q, '6148914691236517205', 'big divmod quotient golden');
  CheckStr(R, '1', 'big divmod remainder golden');
  A := tp_BigFromString('121932631112635269');
  B := tp_BigFromString('123456789');
  Check(tp_BigDivMod(A, B, Q, R), 'big divmod exact succeeds');
  CheckStr(Q, '987654321', 'big divmod exact quotient golden');
  Check(tp_BigIsZero(R), 'big divmod exact remainder zero golden');
  A := tp_BigFromString('1000000000000000000000000000000');
  B := tp_BigFromString('7');
  tp_BigDivMod(A, B, Q, R);
  CheckStr(Q, '142857142857142857142857142857', 'big divmod 10^30 golden');
  CheckStr(R, '1', 'big divmod 10^30 remainder golden');
  A := tp_BigFromString('-7');
  B := tp_BigFromString('2');
  tp_BigDivMod(A, B, Q, R);
  CheckStr(Q, '-3', 'big divmod trunc quotient golden');
  CheckStr(R, '-1', 'big divmod trunc remainder golden');
  B := tp_BigFromString('0');
  Check(not tp_BigDivMod(A, B, Q, R), 'big divmod by zero fails');
  Check(tp_LastError = tp_ErrDivZero, 'big divmod zero error code');

  { NegAbs }
  A := tp_BigFromString('-77');
  tp_BigAbs(A);
  CheckStr(A, '77', 'abs golden');
  tp_BigNeg(A);
  CheckStr(A, '-77', 'neg golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
