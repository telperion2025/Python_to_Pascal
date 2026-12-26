unit Fractions;

{ Fractions - Free Pascal port of Python's fractions module.

  Translated from CPython Lib/fractions.py (3.12 branch, SHA 40533a4),
  per the Python_to_Pascal doctrine: translate the source as closely as
  possible; documented behaviour fills gaps. Numerators/denominators
  are BigNum values. See NOTICE.md for attribution and the change
  summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  v0.1 scope / adaptations:
    - Hashing is not ported (CPython's Fraction hash must agree with
      int/float hashes; a BigNum-backed hash follows if ever needed).
    - limit_denominator's bound is Int64 (Python ints are unbounded).
    - Mixed arithmetic with ints/floats is exposed as the
      FractionFromDouble / FractionInt constructors below.

  Layers: this unit is entirely portable core. The FPC veneer is deferred.
  Down-port seams:
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, BigNum;

type
  EFractionError = class(EArgumentException);

  { Invariant: Den > 0, gcd(|Num|, Den) = 1, Den = 1 for integers. }
  TFraction = record
    Num: TBigNum;
    Den: TBigNum;
  end;

function FractionInt(N: Int64; D: Int64 = 1): TFraction;
function FractionBig(N, D: TBigNum): TFraction;
function FractionFromDouble(V: Double): TFraction;
function FractionFromDecimalString(const S: string): TFraction;

function FractionNumerator(const F: TFraction): TBigNum;
function FractionDenominator(const F: TFraction): TBigNum;
function FractionIsInteger(const F: TFraction): Boolean;
function FractionToString(const F: TFraction): string;
function FractionToDouble(const F: TFraction): Double;

function FractionAdd(const A, B: TFraction): TFraction;
function FractionSub(const A, B: TFraction): TFraction;
function FractionMul(const A, B: TFraction): TFraction;
function FractionDiv(const A, B: TFraction): TFraction;
function FractionNeg(const A: TFraction): TFraction;
function FractionAbs(const A: TFraction): TFraction;
function FractionCompare(const A, B: TFraction): Integer;
function FractionEqual(const A, B: TFraction): Boolean;
function FractionLimitDenominator(const F: TFraction;
  MaxDenominator: Int64): TFraction;

implementation

// ---- Normalisation -----------------------------------------------------------

procedure NormalizeFraction(var F: TFraction);
var
  G, Q, R: TBigNum;
begin
  { the sign belongs to the top }
  if BigSign(F.Den) < 0 then
  begin
    F.Num := BigNeg(F.Num);
    F.Den := BigNeg(F.Den);
  end;
  { zero has only one form }
  if BigIsZero(F.Num) then
  begin
    F.Den := BigFromInt64(1);
    Exit;
  end;
  { divide both by the largest number that fits into them }
  G := BigGCD(F.Num, F.Den);
  if not BigEqual(G, BigFromInt64(1)) then
  begin
    BigFloorDivMod(F.Num, G, Q, R);
    F.Num := Q;
    BigFloorDivMod(F.Den, G, Q, R);
    F.Den := Q;
  end;
end;

function MakeFraction(N, D: TBigNum): TFraction;
begin
  if BigIsZero(D) then
    raise EFractionError.Create(
      Format('Fraction(%s, 0)', [BigToString(N)]));
  Result.Num := N;
  Result.Den := D;
  NormalizeFraction(Result);
end;

// ---- Constructors --------------------------------------------------------------

function FractionInt(N: Int64; D: Int64): TFraction;
begin
  Result := MakeFraction(BigFromInt64(N), BigFromInt64(D));
end;

function FractionBig(N, D: TBigNum): TFraction;
begin
  Result := MakeFraction(N, D);
end;

function FractionFromDouble(V: Double): TFraction;
var
  Bits: UInt64;
  ExpField: Integer;
  Mant: UInt64;
  Shift: Integer;
  Num, Den: TBigNum;
begin
  { the bits of the number, not its value }
  Move(V, Bits, SizeOf(Bits));
  ExpField := Integer((Bits shr 52) and $7FF);
  { a value that is no number }
  if ExpField = $7FF then
  begin
    if (Bits and UInt64($FFFFFFFFFFFFF)) <> 0 then
      raise EFractionError.Create(
        'cannot convert NaN to integer ratio');
    raise EFractionError.Create(
      'cannot convert Infinity to integer ratio');
  end;
  { a number close to zero, without the hidden bit }
  if ExpField = 0 then
  begin
    Mant := Bits and UInt64($FFFFFFFFFFFFF);
    Shift := -1074;
  end
  else
  begin
    { all others have a first bit that is not stored }
    Mant := (Bits and UInt64($FFFFFFFFFFFFF)) or
      (UInt64(1) shl 52);
    Shift := ExpField - 1023 - 52;
  end;
  Num := BigFromUInt64(Mant);
  { the bit for the sign }
  if (Bits shr 63) <> 0 then
    Num := BigNeg(Num);
  { a power of two on top or below, so nothing is lost }
  if Shift >= 0 then
  begin
    Num := BigShl(Num, UInt32(Shift));
    Den := BigFromInt64(1);
  end
  else
  begin
    Den := BigPow(BigFromInt64(2), UInt64(-Shift));
  end;
  Result := MakeFraction(Num, Den);
end;

function StripUnderscores(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    if S[I] <> '_' then
      Result := Result + S[I];
end;

function FractionFromDecimalString(const S: string): TFraction;
var
  T, Body: string;
  I, L, SlashPos, DotPos, EPos: Integer;
  Neg: Boolean;
  IntPart, FracPart, Digits: string;
  ExpVal, Scale: Int64;
  NumMag, DenMag: TBigNum;

  procedure BadLiteral;
  begin
    raise EFractionError.Create(
      Format('Invalid literal for Fraction: ''%s''', [S]));
  end;

  function ParseSignedInt(const Part: string): TBigNum;
  begin
    try
      Result := BigFromString(Part);
    except
      on EBigNumError do
        BadLiteral;
    end;
  end;

begin
  T := S;
  { trim spaces }
  { only blanks here, not all white space }
  while (Length(T) > 0) and (T[1] = ' ') do
    Delete(T, 1, 1);
  while (Length(T) > 0) and (T[Length(T)] = ' ') do
    Delete(T, Length(T), 1);
  if T = '' then
    BadLiteral;
  { two whole numbers with a slash }
  SlashPos := Pos('/', T);
  if SlashPos > 0 then
  begin
    Result := MakeFraction(
      ParseSignedInt(Copy(T, 1, SlashPos - 1)),
      ParseSignedInt(Copy(T, SlashPos + 1, Length(T))));
    Exit;
  end;
  Body := T;
  Neg := False;
  { the sign goes away, and comes back at the end }
  if (Length(Body) > 0) and
      ((Body[1] = '-') or (Body[1] = '+')) then
  begin
    Neg := Body[1] = '-';
    Delete(Body, 1, 1);
  end;
  { split exponent }
  EPos := 0;
  for I := 1 to Length(Body) do
    if (Body[I] = 'e') or (Body[I] = 'E') then
      { the last one, but there should be only one }
      EPos := I;
  ExpVal := 0;
  if EPos > 0 then
  begin
    try
      ExpVal := StrToInt64(
        Copy(Body, EPos + 1, Length(Body)));
    except
      on Exception do
        BadLiteral;
    end;
    { what stands in front of the exponent }
    Body := Copy(Body, 1, EPos - 1);
  end;
  DotPos := Pos('.', Body);
  if DotPos > 0 then
  begin
    { one of the two parts may be empty }
    IntPart := Copy(Body, 1, DotPos - 1);
    FracPart := Copy(Body, DotPos + 1, Length(Body));
  end
  else
  begin
    IntPart := Body;
    FracPart := '';
  end;
  { an underscore only between two digits }
  if ((Length(IntPart) > 0) and
        ((IntPart[1] = '_') or (IntPart[Length(IntPart)] = '_'))) or
      ((Length(FracPart) > 0) and
        ((FracPart[1] = '_') or (FracPart[Length(FracPart)] = '_'))) or
      (Pos('__', IntPart) > 0) or (Pos('__', FracPart) > 0) then
    BadLiteral;
  Digits := StripUnderscores(IntPart + FracPart);
  if Digits = '' then
    BadLiteral;
  for I := 1 to Length(Digits) do
    if (Digits[I] < '0') or (Digits[I] > '9') then
      BadLiteral;
  { underscore placement in the original digit runs is revalidated
    loosely: BigFromString alone would reject bad forms, but the
    decimal form is rebuilt from Digits here }
  { each digit after the point makes the exponent smaller }
  Scale := ExpVal - Length(FracPart);
  NumMag := BigFromString(Digits);
  { whole numbers are multiplied, all others get a power of ten below }
  if Scale >= 0 then
  begin
    if Scale > 0 then
      NumMag := BigMul(NumMag, BigPow(BigFromInt64(10),
        UInt64(Scale)));
    DenMag := BigFromInt64(1);
  end
  else
  begin
    DenMag := BigPow(BigFromInt64(10), UInt64(-Scale));
  end;
  if Neg then
    NumMag := BigNeg(NumMag);
  Result := MakeFraction(NumMag, DenMag);
end;

// ---- Accessors -------------------------------------------------------------------

function FractionNumerator(const F: TFraction): TBigNum;
begin
  Result := F.Num;
end;

function FractionDenominator(const F: TFraction): TBigNum;
begin
  Result := F.Den;
end;

function FractionIsInteger(const F: TFraction): Boolean;
begin
  Result := BigEqual(F.Den, BigFromInt64(1));
end;

function FractionToString(const F: TFraction): string;
begin
  if BigEqual(F.Den, BigFromInt64(1)) then
    Result := BigToString(F.Num)
  else
    Result := BigToString(F.Num) + '/' + BigToString(F.Den);
end;

function FractionToDouble(const F: TFraction): Double;
var
  N, Q, R: TBigNum;
  D: TBigNum;
  Shift: Integer;
begin
  N := BigNum.BigAbs(F.Num);
  D := F.Den;
  { move the top so far that the quotient has at least 66 bits }
  Shift := 66 + BigNum.BigBitLength(D) - BigNum.BigBitLength(N);
  if Shift >= 0 then
    N := BigNum.BigShl(N, UInt32(Shift))
  else
    D := BigNum.BigShl(D, UInt32(-Shift));
  BigNum.BigFloorDivMod(N, D, Q, R);
  { a rest makes the value a little larger; one more bit at the end says so,
    and then it is rounded only once }
  Q := BigNum.BigShl(Q, 1);
  if not BigNum.BigIsZero(R) then
    Q := BigNum.BigAdd(Q, BigNum.BigFromInt64(1));
  Result := BigNum.BigScaleToDouble(Q, -Shift - 1);
  if BigNum.BigSign(F.Num) < 0 then
    Result := -Result;
end;

// ---- Arithmetic -------------------------------------------------------------------

function FractionAdd(const A, B: TFraction): TFraction;
begin
  { a common bottom, then the shortest form }
  Result := MakeFraction(
    BigAdd(BigMul(A.Num, B.Den), BigMul(B.Num, A.Den)),
    BigMul(A.Den, B.Den));
end;

function FractionSub(const A, B: TFraction): TFraction;
begin
  Result := MakeFraction(
    BigSub(BigMul(A.Num, B.Den), BigMul(B.Num, A.Den)),
    BigMul(A.Den, B.Den));
end;

function FractionMul(const A, B: TFraction): TFraction;
begin
  Result := MakeFraction(BigMul(A.Num, B.Num),
    BigMul(A.Den, B.Den));
end;

function FractionDiv(const A, B: TFraction): TFraction;
begin
  { this would divide by zero }
  if BigIsZero(B.Num) then
    raise EFractionError.Create('Fraction(1, 0)');
  Result := MakeFraction(BigMul(A.Num, B.Den),
    BigMul(A.Den, B.Num));
end;

function FractionNeg(const A: TFraction): TFraction;
begin
  Result := A;
  Result.Num := BigNeg(A.Num);
end;

function FractionAbs(const A: TFraction): TFraction;
begin
  Result := A;
  Result.Num := BigAbs(A.Num);
end;

function FractionCompare(const A, B: TFraction): Integer;
begin
  { the bottoms are positive, so the order stays the same }
  Result := BigCompare(BigMul(A.Num, B.Den), BigMul(B.Num, A.Den));
end;

function FractionEqual(const A, B: TFraction): Boolean;
begin
  Result := FractionCompare(A, B) = 0;
end;

function FractionLimitDenominator(const F: TFraction;
  MaxDenominator: Int64): TFraction;
var
  P0, Q0, P1, Q1: TBigNum;
  N, D, ANum, Q2, R: TBigNum;
  K, Tmp: TBigNum;
  MaxD: TBigNum;
begin
  if MaxDenominator < 1 then
    raise EFractionError.Create(
      'max_denominator should be at least 1');
  { it is small enough already }
  if BigCompare(F.Den, BigFromInt64(MaxDenominator)) <= 0 then
  begin
    Result := F;
    Exit;
  end;
  MaxD := BigFromInt64(MaxDenominator);
  { the last two steps of the continued fraction }
  P0 := BigFromInt64(0);
  Q0 := BigFromInt64(1);
  P1 := BigFromInt64(1);
  Q1 := BigFromInt64(0);
  N := F.Num;
  D := F.Den;
  while True do
  begin
    { the next number of the continued fraction }
    BigFloorDivMod(N, D, ANum, R);
    Q2 := BigAdd(Q0, BigMul(ANum, Q1));
    { the bottom would become too large }
    if BigCompare(Q2, MaxD) > 0 then
      Break;
    { one step on: the new ones take the place of the old ones }
    Tmp := P1;
    P1 := BigAdd(P0, BigMul(ANum, P1));
    P0 := Tmp;
    Tmp := Q1;
    Q1 := Q2;
    Q0 := Tmp;
    Tmp := R;
    N := D;
    D := Tmp;
  end;
  { k = (max_denominator - q0) div q1 (floor; operands non-negative) }
  BigFloorDivMod(BigSub(MaxD, Q0), Q1, K, R);
  { if 2*d*(q0+k*q1) <= self._denominator: return p1/q1
    else return (p0+k*p1)/(q0+k*q1) }
  Tmp := BigAdd(Q0, BigMul(K, Q1));
  if BigCompare(BigMul(BigFromInt64(2), BigMul(D, Tmp)), F.Den) <= 0 then
    Result := MakeFraction(P1, Q1)
  else
    Result := MakeFraction(BigAdd(P0, BigMul(K, P1)), Tmp);
end;

end.
