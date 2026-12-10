unit lisa_fractions;

{ lisa_fractions - Lisa Pascal (Clascal-era) dialect rational subset (M9).

  Down-port subset of units/fpc/Fractions/Fractions.pas (itself a
  port of CPython Lib/fractions.py) over lisa_bignum: normalized
  rationals (denominator positive, gcd 1), constructors from
  LongInt pairs and BigVal pairs, add/sub/mul/div, comparison,
  integer test, and limit_denominator (continued-fraction
  algorithm ported from fractions.py; computed on the absolute
  value with the sign reapplied). Decimal-string and float
  constructors are documented gaps in this subset.

  Errors set lisa_FLastError:
    0 = no error
    1 = zero denominator
    2 = max_denominator must be positive

  NOT compiled: no Lisa/Clascal toolchain is available in the
  verification environment. Translated from mac_fractions (verified
  under FPC macpas mode) with lisa_ prefixes; a temporary FPC
  objfpc syntax/logic check passed, but Clascal-specific
  differences are unverified. See NOTICE.md. }


interface

uses lisa_bignum;

const
  lisa_FErrNone = 0;
  lisa_FErrZeroDen = 1;
  lisa_FErrBadLimit = 2;

type
  lisa_Fraction = record
    Num: lisa_BigVal;
    Den: lisa_BigVal;
  end;

var
  lisa_FLastError: Integer;

procedure lisa_FracZero(var F: lisa_Fraction);
function lisa_FracFromLongInts(N: LongInt; D: LongInt;
  var F: lisa_Fraction): Boolean;
function lisa_FracFromBigVals(var N: lisa_BigVal; var D: lisa_BigVal;
  var F: lisa_Fraction): Boolean;
function lisa_FracToString(var F: lisa_Fraction): string;
function lisa_FracAdd(var A: lisa_Fraction; var B: lisa_Fraction;
  var R: lisa_Fraction): Boolean;
function lisa_FracSub(var A: lisa_Fraction; var B: lisa_Fraction;
  var R: lisa_Fraction): Boolean;
function lisa_FracMul(var A: lisa_Fraction; var B: lisa_Fraction;
  var R: lisa_Fraction): Boolean;
function lisa_FracDiv(var A: lisa_Fraction; var B: lisa_Fraction;
  var R: lisa_Fraction): Boolean;
function lisa_FracCompare(var A: lisa_Fraction;
  var B: lisa_Fraction): Integer;
function lisa_FracIsInteger(var F: lisa_Fraction): Boolean;
function lisa_FracLimitDenominator(var F: lisa_Fraction;
  MaxDen: LongInt; var R: lisa_Fraction): Boolean;

implementation

function BigIsOne(var A: lisa_BigVal): Boolean;
begin
  BigIsOne := (A.Sign = 1) and (A.Len = 1) and (A.Limbs[0] = 1);
end;

procedure BigCopyAbs(var A: lisa_BigVal; var R: lisa_BigVal);
begin
  R := A;
  if R.Sign < 0 then
    R.Sign := 1;
end;

function BigGcd(var A: lisa_BigVal; var B: lisa_BigVal): lisa_BigVal;
var
  X, Y, Q, R: lisa_BigVal;
  Ok: Boolean;
begin
  BigCopyAbs(A, X);
  BigCopyAbs(B, Y);
  while Y.Sign <> 0 do
  begin
    Ok := lisa_BigDivMod(X, Y, Q, R);
    X := Y;
    Y := R;
  end;
  BigGcd := X;
end;

function MakeNormalized(var N: lisa_BigVal; var D: lisa_BigVal;
  var F: lisa_Fraction): Boolean;
var
  NN, DD, G, Q, R: lisa_BigVal;
  Ok: Boolean;
begin
  lisa_FLastError := lisa_FErrNone;
  if D.Sign = 0 then
  begin
    lisa_FLastError := lisa_FErrZeroDen;
    MakeNormalized := False;
    Exit;
  end;
  if N.Sign = 0 then
  begin
    lisa_FracZero(F);
    MakeNormalized := True;
    Exit;
  end;
  NN := N;
  DD := D;
  if DD.Sign < 0 then
  begin
    lisa_BigNeg(NN);
    lisa_BigNeg(DD);
  end;
  G := BigGcd(NN, DD);
  if not BigIsOne(G) then
  begin
    Ok := lisa_BigDivMod(NN, G, Q, R);
    NN := Q;
    Ok := lisa_BigDivMod(DD, G, Q, R);
    DD := Q;
  end;
  F.Num := NN;
  F.Den := DD;
  MakeNormalized := True;
end;

procedure lisa_FracZero(var F: lisa_Fraction);
begin
  lisa_BigInit(F.Num);
  lisa_BigFromLongInt(1, F.Den);
  lisa_FLastError := lisa_FErrNone;
end;

function lisa_FracFromLongInts(N: LongInt; D: LongInt;
  var F: lisa_Fraction): Boolean;
var
  NB, DB: lisa_BigVal;
begin
  lisa_BigFromLongInt(N, NB);
  lisa_BigFromLongInt(D, DB);
  lisa_FracFromLongInts := MakeNormalized(NB, DB, F);
end;

function lisa_FracFromBigVals(var N: lisa_BigVal; var D: lisa_BigVal;
  var F: lisa_Fraction): Boolean;
begin
  lisa_FracFromBigVals := MakeNormalized(N, D, F);
end;

function lisa_FracToString(var F: lisa_Fraction): string;
var
  S: string;
begin
  if BigIsOne(F.Den) then
    S := lisa_BigToString(F.Num)
  else
    S := lisa_BigToString(F.Num) + '/' + lisa_BigToString(F.Den);
  lisa_FracToString := S;
end;

function lisa_FracAdd(var A: lisa_Fraction; var B: lisa_Fraction;
  var R: lisa_Fraction): Boolean;
var
  T1, T2, T3, DD: lisa_BigVal;
begin
  lisa_BigMul(A.Num, B.Den, T1);
  lisa_BigMul(B.Num, A.Den, T2);
  lisa_BigAdd(T1, T2, T3);
  lisa_BigMul(A.Den, B.Den, DD);
  lisa_FracAdd := MakeNormalized(T3, DD, R);
end;

function lisa_FracSub(var A: lisa_Fraction; var B: lisa_Fraction;
  var R: lisa_Fraction): Boolean;
var
  T1, T2, T3, DD: lisa_BigVal;
begin
  lisa_BigMul(A.Num, B.Den, T1);
  lisa_BigMul(B.Num, A.Den, T2);
  lisa_BigSub(T1, T2, T3);
  lisa_BigMul(A.Den, B.Den, DD);
  lisa_FracSub := MakeNormalized(T3, DD, R);
end;

function lisa_FracMul(var A: lisa_Fraction; var B: lisa_Fraction;
  var R: lisa_Fraction): Boolean;
var
  NN, DD: lisa_BigVal;
begin
  lisa_BigMul(A.Num, B.Num, NN);
  lisa_BigMul(A.Den, B.Den, DD);
  lisa_FracMul := MakeNormalized(NN, DD, R);
end;

function lisa_FracDiv(var A: lisa_Fraction; var B: lisa_Fraction;
  var R: lisa_Fraction): Boolean;
var
  NN, DD: lisa_BigVal;
begin
  if B.Num.Sign = 0 then
  begin
    lisa_FLastError := lisa_FErrZeroDen;
    lisa_FracDiv := False;
    Exit;
  end;
  lisa_BigMul(A.Num, B.Den, NN);
  lisa_BigMul(A.Den, B.Num, DD);
  lisa_FracDiv := MakeNormalized(NN, DD, R);
end;

function lisa_FracCompare(var A: lisa_Fraction;
  var B: lisa_Fraction): Integer;
var
  L, R: lisa_BigVal;
begin
  lisa_BigMul(A.Num, B.Den, L);
  lisa_BigMul(B.Num, A.Den, R);
  lisa_FracCompare := lisa_BigCompare(L, R);
end;

function lisa_FracIsInteger(var F: lisa_Fraction): Boolean;
begin
  lisa_FracIsInteger := BigIsOne(F.Den);
end;

procedure FloorDivModPos(var A: lisa_BigVal; var B: lisa_BigVal;
  var Q: lisa_BigVal; var R: lisa_BigVal);
{ B > 0; floor division via truncating lisa_BigDivMod adjustment }
var
  One, Tmp: lisa_BigVal;
  Ok: Boolean;
begin
  Ok := lisa_BigDivMod(A, B, Q, R);
  if R.Sign < 0 then
  begin
    lisa_BigFromLongInt(1, One);
    lisa_BigSub(Q, One, Tmp);
    Q := Tmp;
    lisa_BigAdd(R, B, Tmp);
    R := Tmp;
  end;
end;

function lisa_FracLimitDenominator(var F: lisa_Fraction;
  MaxDen: LongInt; var R: lisa_Fraction): Boolean;
var
  MD, P0, Q0, P1, Q1, NNum, DDen, A, Q2, Rem, T1, T2, T3, LeftSide: lisa_BigVal;
  BoundNum, BoundDen: lisa_BigVal;
  Iter: Integer;
  Ok: Boolean;
begin
  lisa_FLastError := lisa_FErrNone;
  if MaxDen < 1 then
  begin
    lisa_FLastError := lisa_FErrBadLimit;
    lisa_FracLimitDenominator := False;
    Exit;
  end;
  lisa_BigFromLongInt(MaxDen, MD);
  if lisa_BigCompare(F.Den, MD) <= 0 then
  begin
    R := F;
    lisa_FracLimitDenominator := True;
    Exit;
  end;
  { Transliteration of CPython fractions.py limit_denominator :
    p0,q0,p1,q1 = 0,1,1,0; iterate a = n div d (floor) until the
    next denominator would exceed the limit. }
  lisa_BigInit(P0);
  lisa_BigFromLongInt(1, Q0);
  lisa_BigFromLongInt(1, P1);
  lisa_BigInit(Q1);
  NNum := F.Num;
  DDen := F.Den;
  Iter := 0;
  while Iter < 10000 do
  begin
    Inc(Iter);
    if DDen.Sign = 0 then
      Break;
    FloorDivModPos(NNum, DDen, A, Rem);
    lisa_BigMul(A, Q1, T1);
    lisa_BigAdd(Q0, T1, Q2);
    if lisa_BigCompare(Q2, MD) > 0 then
      Break;
    lisa_BigMul(A, P1, T1);
    lisa_BigAdd(P0, T1, T2);
    P0 := P1;
    Q0 := Q1;
    P1 := T2;
    Q1 := Q2;
    lisa_BigMul(A, DDen, T1);
    lisa_BigSub(NNum, T1, T2);
    NNum := DDen;
    DDen := T2;
  end;
  { k = (MD - q0) div q1 }
  lisa_BigSub(MD, Q0, T1);
  FloorDivModPos(T1, Q1, A, Rem);
  { compare 2*d*(q0+k*q1) <= Den }
  lisa_BigMul(A, Q1, T1);
  lisa_BigAdd(Q0, T1, T2);
  lisa_BigMul(DDen, T2, LeftSide);
  lisa_BigMulSmall(LeftSide, 2);
  if lisa_BigCompare(LeftSide, F.Den) <= 0 then
  begin
    BoundNum := P1;
    BoundDen := Q1;
  end
  else
  begin
    lisa_BigMul(A, P1, T1);
    lisa_BigAdd(P0, T1, BoundNum);
    lisa_BigMul(A, Q1, T1);
    lisa_BigAdd(Q0, T1, BoundDen);
  end;
  Ok := MakeNormalized(BoundNum, BoundDen, R);
  lisa_FracLimitDenominator := Ok;
end;

end.
