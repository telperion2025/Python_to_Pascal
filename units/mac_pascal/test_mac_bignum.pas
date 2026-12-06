program test_mac_bignum;

{ Console test runner for the mac_bignum unit (Macintosh Pascal dialect).
  Goldens mirror Python int arithmetic (see FPC BigNum tests).
  Build: fpc test_mac_bignum.pas
  Exits 0 on success, 1 on failure. }

{$mode macpas}

uses mac_bignum;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  A, B, R, Q: mac_BigVal;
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

procedure CheckStr(var X: mac_BigVal; Expected: string; Msg: TMsg);
var
  Got: string;
begin
  Got := mac_BigToString(X);
  Check(Got = Expected, Msg);
  if Got <> Expected then
    WriteLn('  expected [', Expected, '] got [', Got, ']');
end;

begin
  PassCount := 0;
  FailCount := 0;

  mac_BigFromLongInt(0, A);
  Check(mac_BigIsZero(A), 'zero is zero');
  CheckStr(A, '0', 'zero tostring golden');
  mac_BigFromLongInt(-42, A);
  CheckStr(A, '-42', 'fromlongint negative golden');
  mac_BigFromLongInt(123456789, A);
  CheckStr(A, '123456789', 'roundtrip golden');

  A := mac_BigFromString('18446744073709551616'); { 2^64 }
  Check(mac_LastError = mac_ErrNone, 'parse 2^64 no error');
  CheckStr(A, '18446744073709551616', 'parse 2^64 golden');
  A := mac_BigFromString('-99999999999999999999999999');
  CheckStr(A, '-99999999999999999999999999', 'parse negative big golden');
  A := mac_BigFromString('12x3');
  Check(mac_LastError = mac_ErrParse, 'parse invalid error code');
  Check(mac_BigIsZero(A), 'parse invalid gives zero');
  A := mac_BigFromString('');
  Check(mac_LastError = mac_ErrParse, 'parse empty error code');

  { Add with carry across limbs: (2^64 - 1) + 1 }
  A := mac_BigFromString('18446744073709551615');
  B := mac_BigFromString('1');
  mac_BigAdd(A, B, R);
  CheckStr(R, '18446744073709551616', 'add carry golden');

  { Sub borrow across limbs }
  mac_BigSub(R, B, A);
  CheckStr(A, '18446744073709551615', 'sub borrow golden');

  { Negative arithmetic }
  A := mac_BigFromString('-5');
  B := mac_BigFromString('3');
  mac_BigAdd(A, B, R);
  CheckStr(R, '-2', 'add negative golden');
  mac_BigSub(A, B, R);
  CheckStr(R, '-8', 'sub negative golden');
  mac_BigSub(B, A, R);
  CheckStr(R, '8', 'sub from negative golden');

  { Compare }
  A := mac_BigFromString('-10');
  B := mac_BigFromString('2');
  Check(mac_BigCompare(A, B) = -1, 'compare neg<pos golden');
  Check(mac_BigCompare(B, A) = 1, 'compare pos>neg golden');
  Check(mac_BigCompare(A, A) = 0, 'compare equal golden');
  B := mac_BigFromString('-20');
  Check(mac_BigCompare(A, B) = 1, 'compare -10>-20 golden');

  { Mul }
  A := mac_BigFromString('123456789');
  B := mac_BigFromString('987654321');
  mac_BigMul(A, B, R);
  CheckStr(R, '121932631112635269', 'mul golden');
  B := mac_BigFromString('-987654321');
  mac_BigMul(A, B, R);
  CheckStr(R, '-121932631112635269', 'mul negative golden');
  B := mac_BigFromString('0');
  mac_BigMul(A, B, R);
  Check(mac_BigIsZero(R), 'mul by zero golden');

  { MulSmall factorial 20 }
  mac_BigFromLongInt(1, A);
  for I := 2 to 20 do
    mac_BigMulSmall(A, LongWord(I));
  CheckStr(A, '2432902008176640000', 'factorial 20 golden');

  { DivModSmall }
  A := mac_BigFromString('121932631112635269');
  Rem := mac_BigDivModSmall(A, 1000000000, Q);
  CheckStr(Q, '121932631', 'divmod quotient golden');
  Check(Rem = 112635269, 'divmod remainder golden');
  Rem := mac_BigDivModSmall(A, 0, Q);
  Check(mac_LastError = mac_ErrDivZero, 'divmod zero error code');

  { Big divmod (truncating) }
  A := mac_BigFromString('18446744073709551616');
  B := mac_BigFromString('3');
  Check(mac_BigDivMod(A, B, Q, R), 'big divmod succeeds');
  CheckStr(Q, '6148914691236517205', 'big divmod quotient golden');
  CheckStr(R, '1', 'big divmod remainder golden');
  A := mac_BigFromString('121932631112635269');
  B := mac_BigFromString('123456789');
  Check(mac_BigDivMod(A, B, Q, R), 'big divmod exact succeeds');
  CheckStr(Q, '987654321', 'big divmod exact quotient golden');
  Check(mac_BigIsZero(R), 'big divmod exact remainder zero golden');
  A := mac_BigFromString('1000000000000000000000000000000');
  B := mac_BigFromString('7');
  mac_BigDivMod(A, B, Q, R);
  CheckStr(Q, '142857142857142857142857142857', 'big divmod 10^30 golden');
  CheckStr(R, '1', 'big divmod 10^30 remainder golden');
  A := mac_BigFromString('-7');
  B := mac_BigFromString('2');
  mac_BigDivMod(A, B, Q, R);
  CheckStr(Q, '-3', 'big divmod trunc quotient golden');
  CheckStr(R, '-1', 'big divmod trunc remainder golden');
  B := mac_BigFromString('0');
  Check(not mac_BigDivMod(A, B, Q, R), 'big divmod by zero fails');
  Check(mac_LastError = mac_ErrDivZero, 'big divmod zero error code');

  { NegAbs }
  A := mac_BigFromString('-77');
  mac_BigAbs(A);
  CheckStr(A, '77', 'abs golden');
  mac_BigNeg(A);
  CheckStr(A, '-77', 'neg golden');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
