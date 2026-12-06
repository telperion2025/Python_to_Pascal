unit tp_fractions;

{ tp_fractions - Turbo Pascal dialect rational subset (M9).

  Down-port subset of units/fpc/Fractions/Fractions.pas (itself a
  port of CPython Lib/fractions.py) over tp_bignum: normalized
  rationals (denominator positive, gcd 1), constructors from
  LongInt pairs and BigVal pairs, add/sub/mul/div, comparison,
  integer test, and limit_denominator (continued-fraction
  algorithm ported from fractions.py; computed on the absolute
  value with the sign reapplied). Decimal-string and float
  constructors are documented gaps in this subset.

  Errors set tp_FLastError:
    0 = no error
    1 = zero denominator
    2 = max_denominator must be positive

  Verified here by compiling and running with FPC in tp mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode tp}

interface

uses tp_bignum;

const
  tp_FErrNone = 0;
  tp_FErrZeroDen = 1;
  tp_FErrBadLimit = 2;

type
  tp_Fraction = record
    Num: tp_BigVal;
    Den: tp_BigVal;
  end;

var
  tp_FLastError: Integer;

procedure tp_FracZero(var F: tp_Fraction);
function tp_FracFromLongInts(N: LongInt; D: LongInt;
  var F: tp_Fraction): Boolean;
function tp_FracFromBigVals(var N: tp_BigVal; var D: tp_BigVal;
  var F: tp_Fraction): Boolean;
function tp_FracToString(var F: tp_Fraction): string;
function tp_FracAdd(var A: tp_Fraction; var B: tp_Fraction;
  var R: tp_Fraction): Boolean;
function tp_FracSub(var A: tp_Fraction; var B: tp_Fraction;
  var R: tp_Fraction): Boolean;
function tp_FracMul(var A: tp_Fraction; var B: tp_Fraction;
  var R: tp_Fraction): Boolean;
function tp_FracDiv(var A: tp_Fraction; var B: tp_Fraction;
  var R: tp_Fraction): Boolean;
function tp_FracCompare(var A: tp_Fraction;
  var B: tp_Fraction): Integer;
function tp_FracIsInteger(var F: tp_Fraction): Boolean;
function tp_FracLimitDenominator(var F: tp_Fraction;
  MaxDen: LongInt; var R: tp_Fraction): Boolean;

implementation

function BigIsOne(var A: tp_BigVal): Boolean;
begin
  BigIsOne := (A.Sign = 1) and (A.Len = 1) and (A.Limbs[0] = 1);
end;

procedure BigCopyAbs(var A: tp_BigVal; var R: tp_BigVal);
begin
  R := A;
  if R.Sign < 0 then
    R.Sign := 1;
end;

function BigGcd(var A: tp_BigVal; var B: tp_BigVal): tp_BigVal;
var
  X, Y, Q, R: tp_BigVal;
  Ok: Boolean;
begin
  BigCopyAbs(A, X);
  BigCopyAbs(B, Y);
  while Y.Sign <> 0 do
  begin
    Ok := tp_BigDivMod(X, Y, Q, R);
    X := Y;
    Y := R;
  end;
  BigGcd := X;
end;

function MakeNormalized(var N: tp_BigVal; var D: tp_BigVal;
  var F: tp_Fraction): Boolean;
var
  NN, DD, G, Q, R: tp_BigVal;
  Ok: Boolean;
begin
  tp_FLastError := tp_FErrNone;
  if D.Sign = 0 then
  begin
    tp_FLastError := tp_FErrZeroDen;
    MakeNormalized := False;
    Exit;
  end;
  if N.Sign = 0 then
  begin
    tp_FracZero(F);
    MakeNormalized := True;
    Exit;
  end;
  NN := N;
  DD := D;
  if DD.Sign < 0 then
  begin
    tp_BigNeg(NN);
    tp_BigNeg(DD);
  end;
  G := BigGcd(NN, DD);
  if not BigIsOne(G) then
  begin
    Ok := tp_BigDivMod(NN, G, Q, R);
    NN := Q;
    Ok := tp_BigDivMod(DD, G, Q, R);
    DD := Q;
  end;
  F.Num := NN;
  F.Den := DD;
  MakeNormalized := True;
end;

procedure tp_FracZero(var F: tp_Fraction);
begin
  tp_BigInit(F.Num);
  tp_BigFromLongInt(1, F.Den);
  tp_FLastError := tp_FErrNone;
end;

function tp_FracFromLongInts(N: LongInt; D: LongInt;
  var F: tp_Fraction): Boolean;
var
  NB, DB: tp_BigVal;
begin
  tp_BigFromLongInt(N, NB);
  tp_BigFromLongInt(D, DB);
  tp_FracFromLongInts := MakeNormalized(NB, DB, F);
end;

function tp_FracFromBigVals(var N: tp_BigVal; var D: tp_BigVal;
  var F: tp_Fraction): Boolean;
begin
  tp_FracFromBigVals := MakeNormalized(N, D, F);
end;

function tp_FracToString(var F: tp_Fraction): string;
var
  S: string;
begin
  if BigIsOne(F.Den) then
    S := tp_BigToString(F.Num)
  else
    S := tp_BigToString(F.Num) + '/' + tp_BigToString(F.Den);
  tp_FracToString := S;
end;

function tp_FracAdd(var A: tp_Fraction; var B: tp_Fraction;
  var R: tp_Fraction): Boolean;
var
  T1, T2, T3, DD: tp_BigVal;
begin
  tp_BigMul(A.Num, B.Den, T1);
  tp_BigMul(B.Num, A.Den, T2);
  tp_BigAdd(T1, T2, T3);
  tp_BigMul(A.Den, B.Den, DD);
  tp_FracAdd := MakeNormalized(T3, DD, R);
end;

function tp_FracSub(var A: tp_Fraction; var B: tp_Fraction;
  var R: tp_Fraction): Boolean;
var
  T1, T2, T3, DD: tp_BigVal;
begin
  tp_BigMul(A.Num, B.Den, T1);
  tp_BigMul(B.Num, A.Den, T2);
  tp_BigSub(T1, T2, T3);
  tp_BigMul(A.Den, B.Den, DD);
  tp_FracSub := MakeNormalized(T3, DD, R);
end;

function tp_FracMul(var A: tp_Fraction; var B: tp_Fraction;
  var R: tp_Fraction): Boolean;
var
  NN, DD: tp_BigVal;
begin
  tp_BigMul(A.Num, B.Num, NN);
  tp_BigMul(A.Den, B.Den, DD);
  tp_FracMul := MakeNormalized(NN, DD, R);
end;

function tp_FracDiv(var A: tp_Fraction; var B: tp_Fraction;
  var R: tp_Fraction): Boolean;
var
  NN, DD: tp_BigVal;
begin
  if B.Num.Sign = 0 then
  begin
    tp_FLastError := tp_FErrZeroDen;
    tp_FracDiv := False;
    Exit;
  end;
  tp_BigMul(A.Num, B.Den, NN);
  tp_BigMul(A.Den, B.Num, DD);
  tp_FracDiv := MakeNormalized(NN, DD, R);
end;

function tp_FracCompare(var A: tp_Fraction;
  var B: tp_Fraction): Integer;
var
  L, R: tp_BigVal;
begin
  tp_BigMul(A.Num, B.Den, L);
  tp_BigMul(B.Num, A.Den, R);
  tp_FracCompare := tp_BigCompare(L, R);
end;

function tp_FracIsInteger(var F: tp_Fraction): Boolean;
begin
  tp_FracIsInteger := BigIsOne(F.Den);
end;

procedure FloorDivModPos(var A: tp_BigVal; var B: tp_BigVal;
  var Q: tp_BigVal; var R: tp_BigVal);
{ B > 0; floor division via truncating tp_BigDivMod adjustment }
var
  One, Tmp: tp_BigVal;
  Ok: Boolean;
begin
  Ok := tp_BigDivMod(A, B, Q, R);
  if R.Sign < 0 then
  begin
    tp_BigFromLongInt(1, One);
    tp_BigSub(Q, One, Tmp);
    Q := Tmp;
    tp_BigAdd(R, B, Tmp);
    R := Tmp;
  end;
end;

function tp_FracLimitDenominator(var F: tp_Fraction;
  MaxDen: LongInt; var R: tp_Fraction): Boolean;
var
  MD, P0, Q0, P1, Q1, NNum, DDen, A, Q2, Rem, T1, T2, T3, LeftSide: tp_BigVal;
  BoundNum, BoundDen: tp_BigVal;
  Iter: Integer;
  Ok: Boolean;
begin
  tp_FLastError := tp_FErrNone;
  if MaxDen < 1 then
  begin
    tp_FLastError := tp_FErrBadLimit;
    tp_FracLimitDenominator := False;
    Exit;
  end;
  tp_BigFromLongInt(MaxDen, MD);
  if tp_BigCompare(F.Den, MD) <= 0 then
  begin
    R := F;
    tp_FracLimitDenominator := True;
    Exit;
  end;
  { Transliteration of CPython fractions.py limit_denominator :
    p0,q0,p1,q1 = 0,1,1,0; iterate a = n//d (floor) until the
    next denominator would exceed the limit. }
  tp_BigInit(P0);
  tp_BigFromLongInt(1, Q0);
  tp_BigFromLongInt(1, P1);
  tp_BigInit(Q1);
  NNum := F.Num;
  DDen := F.Den;
  Iter := 0;
  while Iter < 10000 do
  begin
    Inc(Iter);
    if DDen.Sign = 0 then
      Break;
    FloorDivModPos(NNum, DDen, A, Rem);
    tp_BigMul(A, Q1, T1);
    tp_BigAdd(Q0, T1, Q2);
    if tp_BigCompare(Q2, MD) > 0 then
      Break;
    tp_BigMul(A, P1, T1);
    tp_BigAdd(P0, T1, T2);
    P0 := P1;
    Q0 := Q1;
    P1 := T2;
    Q1 := Q2;
    tp_BigMul(A, DDen, T1);
    tp_BigSub(NNum, T1, T2);
    NNum := DDen;
    DDen := T2;
  end;
  { k = (MD - q0) // q1 }
  tp_BigSub(MD, Q0, T1);
  FloorDivModPos(T1, Q1, A, Rem);
  { compare 2*d*(q0+k*q1) <= Den }
  tp_BigMul(A, Q1, T1);
  tp_BigAdd(Q0, T1, T2);
  tp_BigMul(DDen, T2, LeftSide);
  tp_BigMulSmall(LeftSide, 2);
  if tp_BigCompare(LeftSide, F.Den) <= 0 then
  begin
    BoundNum := P1;
    BoundDen := Q1;
  end
  else
  begin
    tp_BigMul(A, P1, T1);
    tp_BigAdd(P0, T1, BoundNum);
    tp_BigMul(A, Q1, T1);
    tp_BigAdd(Q0, T1, BoundDen);
  end;
  Ok := MakeNormalized(BoundNum, BoundDen, R);
  tp_FracLimitDenominator := Ok;
end;

end.
