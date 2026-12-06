program test_lisa_bignum;

{ Console test runner for the lisa_bignum unit (Lisa Pascal dialect).
  Goldens mirror Python int arithmetic (see FPC BigNum tests).
  NOT built in the verification environment (no Lisa
  toolchain); kept for the target. Exits 0 on success,
  1 on failure. }


uses lisa_bignum;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  A, B, R, Q: lisa_BigVal;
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

procedure CheckStr(var X: lisa_BigVal; Expected: string; Msg: TMsg);
var
  Got: string;
begin
  Got := lisa_BigToString(X);
  Check(Got = Expected, Msg);
  if Got <> Expected then
    WriteLn('  expected [', Expected, '] got [', Got, ']');
end;

begin
  PassCount := 0;
  FailCount := 0;

  lisa_BigFromLongInt(0, A);
  Check(lisa_BigIsZero(A), 'zero is zero');
  CheckStr(A, '0', 'zero tostring golden');
  lisa_BigFromLongInt(-42, A);
  CheckStr(A, '-42', 'fromlongint negative golden');
  lisa_BigFromLongInt(123456789, A);
  CheckStr(A, '123456789', 'roundtrip golden');

  A := lisa_BigFromString('18446744073709551616'); { 2^64 }
  Check(lisa_LastError = lisa_ErrNone, 'parse 2^64 no error');
  CheckStr(A, '18446744073709551616', 'parse 2^64 golden');
  A := lisa_BigFromString('-99999999999999999999999999');
  CheckStr(A, '-99999999999999999999999999', 'parse negative big golden');
  A := lisa_BigFromString('12x3');
  Check(lisa_LastError = lisa_ErrParse, 'parse invalid error code');
  Check(lisa_BigIsZero(A), 'parse invalid gives zero');
  A := lisa_BigFromString('');
  Check(lisa_LastError = lisa_ErrParse, 'parse empty error code');

  { Add with carry across limbs: (2^64 - 1) + 1 }
  A := lisa_BigFromString('18446744073709551615');
  B := lisa_BigFromString('1');
  lisa_BigAdd(A, B, R);
  CheckStr(R, '18446744073709551616', 'add carry golden');

  { Sub borrow across limbs }
  lisa_BigSub(R, B, A);
  CheckStr(A, '18446744073709551615', 'sub borrow golden');

  { Negative arithmetic }
  A := lisa_BigFromString('-5');
  B := lisa_BigFromString('3');
  lisa_BigAdd(A, B, R);
  CheckStr(R, '-2', 'add negative golden');
  lisa_BigSub(A, B, R);
  CheckStr(R, '-8', 'sub negative golden');
  lisa_BigSub(B, A, R);
  CheckStr(R, '8', 'sub from negative golden');

  { Compare }
  A := lisa_BigFromString('-10');
  B := lisa_BigFromString('2');
  Check(lisa_BigCompare(A, B) = -1, 'compare neg<pos golden');
  Check(lisa_BigCompare(B, A) = 1, 'compare pos>neg golden');
  Check(lisa_BigCompare(A, A) = 0, 'compare equal golden');
  B := lisa_BigFromString('-20');
  Check(lisa_BigCompare(A, B) = 1, 'compare -10>-20 golden');

  { Mul }
  A := lisa_BigFromString('123456789');
  B := lisa_BigFromString('987654321');
  lisa_BigMul(A, B, R);
  CheckStr(R, '121932631112635269', 'mul golden');
  B := lisa_BigFromString('-987654321');
  lisa_BigMul(A, B, R);
  CheckStr(R, '-121932631112635269', 'mul negative golden');
  B := lisa_BigFromString('0');
  lisa_BigMul(A, B, R);
  Check(lisa_BigIsZero(R), 'mul by zero golden');

  { MulSmall factorial 20 }
  lisa_BigFromLongInt(1, A);
  for I := 2 to 20 do
    lisa_BigMulSmall(A, LongWord(I));
  CheckStr(A, '2432902008176640000', 'factorial 20 golden');

  { DivModSmall }
  A := lisa_BigFromString('121932631112635269');
  Rem := lisa_BigDivModSmall(A, 1000000000, Q);
  CheckStr(Q, '121932631', 'divmod quotient golden');
  Check(Rem = 112635269, 'divmod remainder golden');
  Rem := lisa_BigDivModSmall(A, 0, Q);
  Check(lisa_LastError = lisa_ErrDivZero, 'divmod zero error code');

  { Big divmod (truncating) }
  A := lisa_BigFromString('18446744073709551616');
  B := lisa_BigFromString('3');
  Check(lisa_BigDivMod(A, B, Q, R), 'big divmod succeeds');
  CheckStr(Q, '6148914691236517205', 'big divmod quotient golden');
  CheckStr(R, '1', 'big divmod remainder golden');
  A := lisa_BigFromString('121932631112635269');
  B := lisa_BigFromString('123456789');
  Check(lisa_BigDivMod(A, B, Q, R), 'big divmod exact succeeds');
  CheckStr(Q, '987654321', 'big divmod exact quotient golden');
  Check(lisa_BigIsZero(R), 'big divmod exact remainder zero golden');
  A := lisa_BigFromString('1000000000000000000000000000000');
  B := lisa_BigFromString('7');
  lisa_BigDivMod(A, B, Q, R);
  CheckStr(Q, '142857142857142857142857142857', 'big divmod 10^30 golden');
  CheckStr(R, '1', 'big divmod 10^30 remainder golden');
  A := lisa_BigFromString('-7');
  B := lisa_BigFromString('2');
  lisa_BigDivMod(A, B, Q, R);
  CheckStr(Q, '-3', 'big divmod trunc quotient golden');
  CheckStr(R, '-1', 'big divmod trunc remainder golden');
  B := lisa_BigFromString('0');
  Check(not lisa_BigDivMod(A, B, Q, R), 'big divmod by zero fails');
  Check(lisa_LastError = lisa_ErrDivZero, 'big divmod zero error code');

  { NegAbs }
  A := lisa_BigFromString('-77');
  lisa_BigAbs(A);
  CheckStr(A, '77', 'abs golden');
  lisa_BigNeg(A);
  CheckStr(A, '-77', 'neg golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
