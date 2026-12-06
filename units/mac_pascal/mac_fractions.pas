unit mac_fractions;

{ mac_fractions - Macintosh Pascal dialect rational subset (M9).

  Down-port subset of units/fpc/Fractions/Fractions.pas (itself a
  port of CPython Lib/fractions.py) over mac_bignum: normalized
  rationals (denominator positive, gcd 1), constructors from
  LongInt pairs and BigVal pairs, add/sub/mul/div, comparison,
  integer test, and limit_denominator (continued-fraction
  algorithm ported from fractions.py; computed on the absolute
  value with the sign reapplied). Decimal-string and float
  constructors are documented gaps in this subset.

  Errors set mac_FLastError:
    0 = no error
    1 = zero denominator
    2 = max_denominator must be positive

  Verified here by compiling and running with FPC in macpas mode
  (FPC 3.2.2). See NOTICE.md. }

{$mode macpas}

interface

uses mac_bignum;

const
  mac_FErrNone = 0;
  mac_FErrZeroDen = 1;
  mac_FErrBadLimit = 2;

type
  mac_Fraction = record
    Num: mac_BigVal;
    Den: mac_BigVal;
  end;

var
  mac_FLastError: Integer;

procedure mac_FracZero(var F: mac_Fraction);
function mac_FracFromLongInts(N: LongInt; D: LongInt;
  var F: mac_Fraction): Boolean;
function mac_FracFromBigVals(var N: mac_BigVal; var D: mac_BigVal;
  var F: mac_Fraction): Boolean;
function mac_FracToString(var F: mac_Fraction): string;
function mac_FracAdd(var A: mac_Fraction; var B: mac_Fraction;
  var R: mac_Fraction): Boolean;
function mac_FracSub(var A: mac_Fraction; var B: mac_Fraction;
  var R: mac_Fraction): Boolean;
function mac_FracMul(var A: mac_Fraction; var B: mac_Fraction;
  var R: mac_Fraction): Boolean;
function mac_FracDiv(var A: mac_Fraction; var B: mac_Fraction;
  var R: mac_Fraction): Boolean;
function mac_FracCompare(var A: mac_Fraction;
  var B: mac_Fraction): Integer;
function mac_FracIsInteger(var F: mac_Fraction): Boolean;
function mac_FracLimitDenominator(var F: mac_Fraction;
  MaxDen: LongInt; var R: mac_Fraction): Boolean;

implementation

function BigIsOne(var A: mac_BigVal): Boolean;
begin
  BigIsOne := (A.Sign = 1) and (A.Len = 1) and (A.Limbs[0] = 1);
end;

procedure BigCopyAbs(var A: mac_BigVal; var R: mac_BigVal);
begin
  R := A;
  if R.Sign < 0 then
    R.Sign := 1;
end;

function BigGcd(var A: mac_BigVal; var B: mac_BigVal): mac_BigVal;
var
  X, Y, Q, R: mac_BigVal;
  Ok: Boolean;
begin
  BigCopyAbs(A, X);
  BigCopyAbs(B, Y);
  while Y.Sign <> 0 do
  begin
    Ok := mac_BigDivMod(X, Y, Q, R);
    X := Y;
    Y := R;
  end;
  BigGcd := X;
end;

function MakeNormalized(var N: mac_BigVal; var D: mac_BigVal;
  var F: mac_Fraction): Boolean;
var
  NN, DD, G, Q, R: mac_BigVal;
  Ok: Boolean;
begin
  mac_FLastError := mac_FErrNone;
  if D.Sign = 0 then
  begin
    mac_FLastError := mac_FErrZeroDen;
    MakeNormalized := False;
    Exit;
  end;
  if N.Sign = 0 then
  begin
    mac_FracZero(F);
    MakeNormalized := True;
    Exit;
  end;
  NN := N;
  DD := D;
  if DD.Sign < 0 then
  begin
    mac_BigNeg(NN);
    mac_BigNeg(DD);
  end;
  G := BigGcd(NN, DD);
  if not BigIsOne(G) then
  begin
    Ok := mac_BigDivMod(NN, G, Q, R);
    NN := Q;
    Ok := mac_BigDivMod(DD, G, Q, R);
    DD := Q;
  end;
  F.Num := NN;
  F.Den := DD;
  MakeNormalized := True;
end;

procedure mac_FracZero(var F: mac_Fraction);
begin
  mac_BigInit(F.Num);
  mac_BigFromLongInt(1, F.Den);
  mac_FLastError := mac_FErrNone;
end;

function mac_FracFromLongInts(N: LongInt; D: LongInt;
  var F: mac_Fraction): Boolean;
var
  NB, DB: mac_BigVal;
begin
  mac_BigFromLongInt(N, NB);
  mac_BigFromLongInt(D, DB);
  mac_FracFromLongInts := MakeNormalized(NB, DB, F);
end;

function mac_FracFromBigVals(var N: mac_BigVal; var D: mac_BigVal;
  var F: mac_Fraction): Boolean;
begin
  mac_FracFromBigVals := MakeNormalized(N, D, F);
end;

function mac_FracToString(var F: mac_Fraction): string;
var
  S: string;
begin
  if BigIsOne(F.Den) then
    S := mac_BigToString(F.Num)
  else
    S := mac_BigToString(F.Num) + '/' + mac_BigToString(F.Den);
  mac_FracToString := S;
end;

function mac_FracAdd(var A: mac_Fraction; var B: mac_Fraction;
  var R: mac_Fraction): Boolean;
var
  T1, T2, T3, DD: mac_BigVal;
begin
  mac_BigMul(A.Num, B.Den, T1);
  mac_BigMul(B.Num, A.Den, T2);
  mac_BigAdd(T1, T2, T3);
  mac_BigMul(A.Den, B.Den, DD);
  mac_FracAdd := MakeNormalized(T3, DD, R);
end;

function mac_FracSub(var A: mac_Fraction; var B: mac_Fraction;
  var R: mac_Fraction): Boolean;
var
  T1, T2, T3, DD: mac_BigVal;
begin
  mac_BigMul(A.Num, B.Den, T1);
  mac_BigMul(B.Num, A.Den, T2);
  mac_BigSub(T1, T2, T3);
  mac_BigMul(A.Den, B.Den, DD);
  mac_FracSub := MakeNormalized(T3, DD, R);
end;

function mac_FracMul(var A: mac_Fraction; var B: mac_Fraction;
  var R: mac_Fraction): Boolean;
var
  NN, DD: mac_BigVal;
begin
  mac_BigMul(A.Num, B.Num, NN);
  mac_BigMul(A.Den, B.Den, DD);
  mac_FracMul := MakeNormalized(NN, DD, R);
end;

function mac_FracDiv(var A: mac_Fraction; var B: mac_Fraction;
  var R: mac_Fraction): Boolean;
var
  NN, DD: mac_BigVal;
begin
  if B.Num.Sign = 0 then
  begin
    mac_FLastError := mac_FErrZeroDen;
    mac_FracDiv := False;
    Exit;
  end;
  mac_BigMul(A.Num, B.Den, NN);
  mac_BigMul(A.Den, B.Num, DD);
  mac_FracDiv := MakeNormalized(NN, DD, R);
end;

function mac_FracCompare(var A: mac_Fraction;
  var B: mac_Fraction): Integer;
var
  L, R: mac_BigVal;
begin
  mac_BigMul(A.Num, B.Den, L);
  mac_BigMul(B.Num, A.Den, R);
  mac_FracCompare := mac_BigCompare(L, R);
end;

function mac_FracIsInteger(var F: mac_Fraction): Boolean;
begin
  mac_FracIsInteger := BigIsOne(F.Den);
end;

procedure FloorDivModPos(var A: mac_BigVal; var B: mac_BigVal;
  var Q: mac_BigVal; var R: mac_BigVal);
{ B > 0; floor division via truncating mac_BigDivMod adjustment }
var
  One, Tmp: mac_BigVal;
  Ok: Boolean;
begin
  Ok := mac_BigDivMod(A, B, Q, R);
  if R.Sign < 0 then
  begin
    mac_BigFromLongInt(1, One);
    mac_BigSub(Q, One, Tmp);
    Q := Tmp;
    mac_BigAdd(R, B, Tmp);
    R := Tmp;
  end;
end;

function mac_FracLimitDenominator(var F: mac_Fraction;
  MaxDen: LongInt; var R: mac_Fraction): Boolean;
var
  MD, P0, Q0, P1, Q1, NNum, DDen, A, Q2, Rem, T1, T2, T3, LeftSide: mac_BigVal;
  BoundNum, BoundDen: mac_BigVal;
  Iter: Integer;
  Ok: Boolean;
begin
  mac_FLastError := mac_FErrNone;
  if MaxDen < 1 then
  begin
    mac_FLastError := mac_FErrBadLimit;
    mac_FracLimitDenominator := False;
    Exit;
  end;
  mac_BigFromLongInt(MaxDen, MD);
  if mac_BigCompare(F.Den, MD) <= 0 then
  begin
    R := F;
    mac_FracLimitDenominator := True;
    Exit;
  end;
  { Transliteration of CPython fractions.py limit_denominator :
    p0,q0,p1,q1 = 0,1,1,0; iterate a = n//d (floor) until the
    next denominator would exceed the limit. }
  mac_BigInit(P0);
  mac_BigFromLongInt(1, Q0);
  mac_BigFromLongInt(1, P1);
  mac_BigInit(Q1);
  NNum := F.Num;
  DDen := F.Den;
  Iter := 0;
  while Iter < 10000 do
  begin
    Inc(Iter);
    if DDen.Sign = 0 then
      Break;
    FloorDivModPos(NNum, DDen, A, Rem);
    mac_BigMul(A, Q1, T1);
    mac_BigAdd(Q0, T1, Q2);
    if mac_BigCompare(Q2, MD) > 0 then
      Break;
    mac_BigMul(A, P1, T1);
    mac_BigAdd(P0, T1, T2);
    P0 := P1;
    Q0 := Q1;
    P1 := T2;
    Q1 := Q2;
    mac_BigMul(A, DDen, T1);
    mac_BigSub(NNum, T1, T2);
    NNum := DDen;
    DDen := T2;
  end;
  { k = (MD - q0) // q1 }
  mac_BigSub(MD, Q0, T1);
  FloorDivModPos(T1, Q1, A, Rem);
  { compare 2*d*(q0+k*q1) <= Den }
  mac_BigMul(A, Q1, T1);
  mac_BigAdd(Q0, T1, T2);
  mac_BigMul(DDen, T2, LeftSide);
  mac_BigMulSmall(LeftSide, 2);
  if mac_BigCompare(LeftSide, F.Den) <= 0 then
  begin
    BoundNum := P1;
    BoundDen := Q1;
  end
  else
  begin
    mac_BigMul(A, P1, T1);
    mac_BigAdd(P0, T1, BoundNum);
    mac_BigMul(A, Q1, T1);
    mac_BigAdd(Q0, T1, BoundDen);
  end;
  Ok := MakeNormalized(BoundNum, BoundDen, R);
  mac_FracLimitDenominator := Ok;
end;

end.
