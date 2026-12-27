unit BigNum;

{ BigNum - arbitrary-precision signed integers (own infrastructure).

  Sign-magnitude representation: little-endian UInt32 limbs, normalised
  (no trailing zero limbs; zero is the empty magnitude with positive
  sign). Semantics mirror Python ints: floor division/modulo, infinite
  precision, decimal string conversion. Prerequisite for Fractions and
  Decimal. See NOTICE.md.

  Layers: this unit is entirely portable core. Down-port seams:
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils;

type
  EBigNumError = class(EArgumentException);

  TBigNum = record
    Negative: Boolean;
    Limbs: array of UInt32; { little-endian, normalised }
  end;

function BigZero: TBigNum;
function BigFromInt64(V: Int64): TBigNum;
function BigFromUInt64(V: UInt64): TBigNum;
function BigFromString(const S: string): TBigNum;
function BigFromStringBase(const S: string; Base: Integer): TBigNum;
function BigToString(const A: TBigNum): string;
function BigToStringBase(const A: TBigNum; Base: Integer): string;
function BigFromDoubleExact(V: Double): TBigNum;
function BigToDouble(const A: TBigNum): Double;
{ A * 2**E, rounded once to the nearest number (half to even). Infinity when
  it is too large }
function BigScaleToDouble(const A: TBigNum; E: Integer): Double;

function BigIsZero(const A: TBigNum): Boolean;
function BigSign(const A: TBigNum): Integer;
function BigBitLength(const A: TBigNum): Integer;
function BigCompare(const A, B: TBigNum): Integer;
function BigEqual(const A, B: TBigNum): Boolean;

function BigNeg(const A: TBigNum): TBigNum;
function BigAbs(const A: TBigNum): TBigNum;
function BigAdd(const A, B: TBigNum): TBigNum;
function BigSub(const A, B: TBigNum): TBigNum;
function BigMul(const A, B: TBigNum): TBigNum;
procedure BigFloorDivMod(const A, B: TBigNum;
  out Q, R: TBigNum);
function BigGCD(const A, B: TBigNum): TBigNum;
function BigShl(const A: TBigNum; Bits: UInt32): TBigNum;
function BigShr(const A: TBigNum; Bits: UInt32): TBigNum;
function BigPow(const A: TBigNum; E: UInt64): TBigNum;
{ math.isqrt: the largest number whose square is not above A }
function BigISqrt(const A: TBigNum): TBigNum;

{ &, |, ^ and ~ of Python: a negative number is in two's complement, with
  no end of ones at its top }
function BigAnd(const A, B: TBigNum): TBigNum;
function BigOr(const A, B: TBigNum): TBigNum;
function BigXor(const A, B: TBigNum): TBigNum;
function BigNot(const A: TBigNum): TBigNum;

function BigTryToInt64(const A: TBigNum; out V: Int64): Boolean;
function BigToInt64(const A: TBigNum): Int64;

implementation

// ---- Magnitude helpers (limb arrays, little-endian) ---------------------

{ the digits to the base 2 to the power of 32, the lowest first }
type
  TMag = array of UInt32;

{ without zeros at the top, so that equal numbers look the same }
procedure Normalize(var M: TMag);
var
  N: Integer;
begin
  N := Length(M);
  while (N > 0) and (M[N - 1] = 0) do
    Dec(N);
  SetLength(M, N);
end;

function MagIsZero(const M: TMag): Boolean;
begin
  Result := Length(M) = 0;
end;

function MagCompare(const A, B: TMag): Integer;
var
  I: Integer;
begin
  { more digits mean a larger number, because there are no zeros at the top }
  if Length(A) <> Length(B) then
  begin
    if Length(A) > Length(B) then
      Result := 1
    else
      Result := -1;
    Exit;
  end;
  Result := 0;
  { the first difference from the top decides }
  for I := Length(A) - 1 downto 0 do
    if A[I] <> B[I] then
    begin
      if A[I] > B[I] then
        Result := 1
      else
        Result := -1;
      Exit;
    end;
end;

{ add as on paper, with a carry }
function MagAdd(const A, B: TMag): TMag;
var
  I, MaxLen: Integer;
  Carry, Sum: UInt64;
begin
  Result := nil;
  MaxLen := Length(A);
  if Length(B) > MaxLen then
    MaxLen := Length(B);
  { one more place for the last carry }
  SetLength(Result, MaxLen + 1);
  Carry := 0;
  for I := 0 to MaxLen - 1 do
  begin
    Sum := Carry;
    if I < Length(A) then
      Sum := Sum + A[I];
    if I < Length(B) then
      Sum := Sum + B[I];
    Result[I] := UInt32(Sum);
    Carry := Sum shr 32;
  end;
  Result[MaxLen] := UInt32(Carry);
  Normalize(Result);
end;

{ Requires MagCompare(A, B) >= 0. }
function MagSub(const A, B: TMag): TMag;
var
  I: Integer;
  Borrow, Diff: Int64;
begin
  Result := nil;
  SetLength(Result, Length(A));
  Borrow := 0;
  for I := 0 to Length(A) - 1 do
  begin
    Diff := Int64(A[I]) - Borrow;
    if I < Length(B) then
      Diff := Diff - B[I];
    if Diff < 0 then
    { borrow one from the next digit }
    begin
      Diff := Diff + (Int64(1) shl 32);
      Borrow := 1;
    end
    else
      Borrow := 0;
    Result[I] := UInt32(Diff);
  end;
  Normalize(Result);
end;

{ multiply every digit with every other; this is fast enough for the sizes
  here }
function MagMul(const A, B: TMag): TMag;
var
  I, J: Integer;
  T: UInt64;
begin
  Result := nil;
  if MagIsZero(A) or MagIsZero(B) then
    Exit;
  SetLength(Result, Length(A) + Length(B));
  for I := 0 to Length(A) - 1 do
  begin
    T := 0;
    for J := 0 to Length(B) - 1 do
    begin
      { cannot overflow: the largest product and two more digits just fit into
        64 bits }
      T := T + UInt64(A[I]) * UInt64(B[J]) + Result[I + J];
      Result[I + J] := UInt32(T);
      T := T shr 32;
    end;
    Result[I + Length(B)] := UInt32(T);
  end;
  Normalize(Result);
end;

{ Multiply magnitude by a small (<= 2^32-1) factor. }
function MagMulSmall(const A: TMag; M: UInt32): TMag;
var
  I: Integer;
  T, Carry: UInt64;
begin
  Result := nil;
  SetLength(Result, Length(A) + 1);
  Carry := 0;
  for I := 0 to High(A) do
  begin
    T := UInt64(A[I]) * UInt64(M) + Carry;
    Result[I] := UInt32(T);
    Carry := T shr 32;
  end;
  Result[Length(A)] := UInt32(Carry);
  Normalize(Result);
end;

{ add a small number and carry it on }
function MagAddSmall(const A: TMag; V: UInt32): TMag;
var
  I: Integer;
  T, Carry: UInt64;
begin
  Result := nil;
  SetLength(Result, Length(A) + 1);
  Carry := V;
  for I := 0 to High(A) do
  begin
    T := UInt64(A[I]) + Carry;
    Result[I] := UInt32(T);
    Carry := T shr 32;
  end;
  Result[Length(A)] := UInt32(Carry);
  Normalize(Result);
end;

{ Divide magnitude by small factor; returns quotient, Rem = remainder. }
function MagDivSmall(const A: TMag; D: UInt32;
  out Rem: UInt32): TMag;
var
  I: Integer;
  Cur: UInt64;
begin
  Result := nil;
  SetLength(Result, Length(A));
  Cur := 0;
  { from the top down, with the rest of each step in front of the next digit }
  for I := Length(A) - 1 downto 0 do
  begin
    Cur := (Cur shl 32) or A[I];
    Result[I] := UInt32(Cur div D);
    Cur := Cur mod D;
  end;
  Rem := UInt32(Cur);
  Normalize(Result);
end;

{ the number of bits without the zeros in front }
function MagBitLength(const M: TMag): Integer;
var
  Top: UInt32;
begin
  if Length(M) = 0 then
  begin
    Result := 0;
    Exit;
  end;
  Result := (Length(M) - 1) * 32;
  Top := M[High(M)];
  { count the bits of the top digit }
  while Top <> 0 do
  begin
    Inc(Result);
    Top := Top shr 1;
  end;
end;

function MagTestBit(const M: TMag; Bit: Integer): Boolean;
begin
  Result := (M[Bit div 32] and (UInt32(1) shl (Bit mod 32))) <> 0;
end;

{ one bit to the left: the top bit of each digit goes into the next }
procedure MagShl1(var M: TMag);
var
  I: Integer;
  Carry, NewCarry: UInt32;
begin
  Carry := 0;
  for I := 0 to High(M) do
  begin
    NewCarry := M[I] shr 31;
    M[I] := (M[I] shl 1) or Carry;
    Carry := NewCarry;
  end;
  if Carry <> 0 then
  begin
    SetLength(M, Length(M) + 1);
    M[High(M)] := Carry;
  end;
end;

{ long division bit by bit: quotient and rest of the amounts }
procedure MagDivMod(const A, B: TMag; out Q, R: TMag);
var
  Bit, I: Integer;
  Bi: Integer;
begin
  Q := nil;
  R := nil;
  { the divisor is larger: the quotient is 0 and the dividend is the rest }
  if MagCompare(A, B) < 0 then
  begin
    SetLength(Q, 0);
    SetLength(R, Length(A));
    for I := 0 to High(A) do
      R[I] := A[I];
    Exit;
  end;
  SetLength(Q, Length(A));
  for I := 0 to High(Q) do
    Q[I] := 0;
  R := nil;
  for Bit := MagBitLength(A) - 1 downto 0 do
  begin
    { bring the next bit of the dividend down into the rest }
    MagShl1(R);
    if MagTestBit(A, Bit) then
    begin
      if Length(R) = 0 then
        SetLength(R, 1);
      R[0] := R[0] or 1;
    end;
    { the divisor fits into the rest: take it off and set this bit of the
      quotient }
    if MagCompare(R, B) >= 0 then
    begin
      R := MagSub(R, B);
      Bi := Bit div 32;
      while Length(Q) <= Bi do
        SetLength(Q, Length(Q) + 1);
      Q[Bi] := Q[Bi] or (UInt32(1) shl (Bit mod 32));
    end;
  end;
  Normalize(Q);
  Normalize(R);
end;

{ whole digits first, then the bits that are left }
function MagShlBits(const A: TMag; Bits: UInt32): TMag;
var
  LimbShift, BitShift, I: Integer;
  Carry, NewCarry: UInt32;
begin
  Result := nil;
  if Length(A) = 0 then
    Exit;
  LimbShift := Integer(Bits div 32);
  BitShift := Integer(Bits mod 32);
  SetLength(Result, LimbShift + Length(A) + 1);
  if BitShift = 0 then
  begin
    { a shift by 32 bits is not defined, so this case is apart }
    for I := 0 to High(A) do
      Result[LimbShift + I] := A[I];
  end
  else
  begin
    Carry := 0;
    for I := 0 to High(A) do
    begin
      NewCarry := A[I] shr (32 - BitShift);
      Result[LimbShift + I] := (A[I] shl BitShift) or Carry;
      Carry := NewCarry;
    end;
    Result[LimbShift + Length(A)] := Carry;
  end;
  Normalize(Result);
end;

{ RemainderNonZero tells whether bits were lost }
function MagShrBits(const A: TMag; Bits: UInt32;
  out RemainderNonZero: Boolean): TMag;
var
  LimbShift, BitShift, I, Base: Integer;
begin
  LimbShift := Integer(Bits div 32);
  BitShift := Integer(Bits mod 32);
  RemainderNonZero := False;
  { the whole digits that fall away }
  for I := 0 to LimbShift - 1 do
    if (I <= High(A)) and (A[I] <> 0) then
      RemainderNonZero := True;
  if LimbShift <= High(A) then
  begin
    if (BitShift > 0) and
        { the bits of the next digit that fall away }
        ((A[LimbShift] and ((UInt32(1) shl BitShift) - 1)) <> 0) then
      RemainderNonZero := True;
  end;
  { nothing is left }
  if LimbShift >= Length(A) then
  begin
    Result := nil;
    Exit;
  end;
  SetLength(Result, Length(A) - LimbShift);
  for I := LimbShift to High(A) do
  begin
    Base := I - LimbShift;
    Result[Base] := A[I] shr BitShift;
    if (BitShift > 0) and (I + 1 <= High(A)) then
      { the lower bits of the next digit move into the top of this one }
      Result[Base] := Result[Base] or (A[I + 1] shl (32 - BitShift));
  end;
  Normalize(Result);
end;

function MagFromUInt64(V: UInt64): TMag;
begin
  Result := nil;
  if V = 0 then
    Exit;
  SetLength(Result, 2);
  Result[0] := UInt32(V);
  Result[1] := UInt32(V shr 32);
  Normalize(Result);
end;

function MagToUInt64Checked(const M: TMag; out V: UInt64): Boolean;
begin
  { more than two digits do not fit }
  if Length(M) > 2 then
  begin
    Result := False;
    Exit;
  end;
  V := 0;
  if Length(M) > 1 then
    V := UInt64(M[1]) shl 32;
  if Length(M) > 0 then
    V := V or M[0];
  Result := True;
end;

// ---- Construction -----------------------------------------------------------

{ zero has no sign }
procedure NormalizeSign(var A: TBigNum);
begin
  Normalize(A.Limbs);
  if Length(A.Limbs) = 0 then
    A.Negative := False;
end;

function BigZero: TBigNum;
begin
  Result.Negative := False;
  Result.Limbs := nil;
end;

function BigFromUInt64(V: UInt64): TBigNum;
begin
  Result.Negative := False;
  Result.Limbs := MagFromUInt64(V);
end;

function BigFromInt64(V: Int64): TBigNum;
var
  Mag: UInt64;
begin
  Result.Negative := V < 0;
  if V >= 0 then
    Mag := UInt64(V)
  else
    { the amount of the smallest Int64 does not fit into Int64, so go by one
      less }
    Mag := UInt64(-(V + 1)) + 1;
  Result.Limbs := MagFromUInt64(Mag);
  NormalizeSign(Result);
end;

{ digits up to the base 36, in both cases }
function DigitValue(C: Char): Integer;
begin
  if (C >= '0') and (C <= '9') then
    Result := Ord(C) - Ord('0')
  else if (C >= 'a') and (C <= 'z') then
    Result := Ord(C) - Ord('a') + 10
  else if (C >= 'A') and (C <= 'Z') then
    Result := Ord(C) - Ord('A') + 10
  else
    Result := -1;
end;

{ like int(text, base), with underscores between the digits }
function BigFromStringBase(const S: string; Base: Integer): TBigNum;
var
  I, L, D: Integer;
  Neg, LastWasUnderscore, AnyDigit: Boolean;
  Mag: TMag = nil;
begin
  if (Base < 2) or (Base > 36) then
    raise EBigNumError.Create('base must be between 2 and 36');
  L := Length(S);
  I := 1;
  while (I <= L) and (S[I] = ' ') do
    Inc(I);
  Neg := False;
  if (I <= L) and ((S[I] = '-') or (S[I] = '+')) then
  begin
    Neg := S[I] = '-';
    Inc(I);
  end;
  AnyDigit := False;
  { as if one came before: the first character may not be an underscore }
  LastWasUnderscore := True;
  while I <= L do
  begin
    if S[I] = ' ' then
      Break;
    if S[I] = '_' then
    begin
      if LastWasUnderscore then
        { only one underscore at a time }
        raise EBigNumError.Create('invalid literal for BigNum: ' + S);
      LastWasUnderscore := True;
      Inc(I);
      Continue;
    end;
    D := DigitValue(S[I]);
    if (D < 0) or (D >= Base) then
      raise EBigNumError.Create('invalid literal for BigNum: ' + S);
    { the number so far times the base, plus the new digit }
    Mag := MagMulSmall(Mag, UInt32(Base));
    if D <> 0 then
      Mag := MagAddSmall(Mag, UInt32(D));
    AnyDigit := True;
    LastWasUnderscore := False;
    Inc(I);
  end;
  { nor may the last character be one }
  if LastWasUnderscore and AnyDigit then
    raise EBigNumError.Create('invalid literal for BigNum: ' + S);
  while (I <= L) and (S[I] = ' ') do
    Inc(I);
  { something follows after the spaces, or there was no digit }
  if (I <= L) or (not AnyDigit) then
    raise EBigNumError.Create('invalid literal for BigNum: ' + S);
  Result.Negative := Neg;
  Result.Limbs := Mag;
  NormalizeSign(Result);
end;

function BigFromString(const S: string): TBigNum;
begin
  Result := BigFromStringBase(S, 10);
end;

{ cut the number into pieces that fit into 32 bits and write these }
function BigToStringBase(const A: TBigNum; Base: Integer): string;
var
  Mag: TMag;
  Chunks: array of UInt32 = nil;
  Rem: UInt32;
  I, J, ChunkBase, Width: UInt32;
  DigitChars: array[0..35] of Char;
  ChunkStr: string;
  Tmp: UInt32;
begin
  if (Base < 2) or (Base > 36) then
    raise EBigNumError.Create('base must be between 2 and 36');
  if Length(A.Limbs) = 0 then
  begin
    Result := '0';
    Exit;
  end;
  SetLength(Mag, Length(A.Limbs));
  for I := 0 to High(A.Limbs) do
    Mag[I] := A.Limbs[I];
  { largest power of Base fitting in UInt32 }
  ChunkBase := UInt32(Base);
  while ChunkBase <= ($FFFFFFFF div UInt32(Base)) do
    ChunkBase := ChunkBase * UInt32(Base);
  { the number of digits in one piece }
  Width := 0;
  Tmp := ChunkBase;
  while Tmp > 0 do
  begin
    Inc(Width);
    Tmp := Tmp div UInt32(Base);
  end;
  Dec(Width);
  while Length(Mag) > 0 do
  begin
    { each division gives one piece, the lowest first }
    Mag := MagDivSmall(Mag, ChunkBase, Rem);
    SetLength(Chunks, Length(Chunks) + 1);
    Chunks[High(Chunks)] := Rem;
  end;
  for I := 0 to 35 do
    if I < 10 then
      DigitChars[I] := Char(Ord('0') + I)
    else
      DigitChars[I] := Char(Ord('a') + I - 10);
  Result := '';
  if A.Negative then
    Result := '-';
  for I := High(Chunks) downto 0 do
  begin
    Rem := Chunks[I];
    ChunkStr := '';
    { the highest piece without zeros in front }
    if I = High(Chunks) then
    begin
      if Rem = 0 then
        ChunkStr := '0'
      else
        while Rem > 0 do
        begin
          ChunkStr := DigitChars[Rem mod UInt32(Base)] + ChunkStr;
          Rem := Rem div UInt32(Base);
        end;
    end
    else
    begin
      { all others with their zeros }
      for J := 1 to Integer(Width) do
      begin
        ChunkStr := DigitChars[Rem mod UInt32(Base)] + ChunkStr;
        Rem := Rem div UInt32(Base);
      end;
    end;
    Result := Result + ChunkStr;
  end;
end;

function BigToString(const A: TBigNum): string;
begin
  Result := BigToStringBase(A, 10);
end;

{ the whole part of a floating point number, exactly }
function BigFromDoubleExact(V: Double): TBigNum;
var
  Bits: UInt64;
  ExpField: Integer;
  Mant: UInt64;
  Shift: Integer;
  RemNZ: Boolean;
begin
  Move(V, Bits, SizeOf(Bits));
  { infinity and NaN have no value }
  if ((Bits shr 52) and $7FF) = $7FF then
    raise EBigNumError.Create(
      'cannot convert non-finite float to integer');
  ExpField := Integer((Bits shr 52) and $7FF);
  if ExpField = 0 then
  begin
    { subnormal or zero: |value| < 1, integer value is 0 }
    Result := BigZero;
    Exit;
  end;
  { the 52 bits of the fraction and the 1 in front that is not stored }
  Mant := Bits and UInt64($FFFFFFFFFFFFF);
  Mant := Mant or (UInt64(1) shl 52);
  { the exponent for the fraction read as a whole number }
  Shift := ExpField - 1023 - 52;
  Result.Negative := (Bits shr 63) <> 0;
  Result.Limbs := MagFromUInt64(Mant);
  if Shift >= 0 then
    Result.Limbs := MagShlBits(Result.Limbs, UInt32(Shift))
  else
  begin
    RemNZ := Shift <> 0;
    { cut off towards zero, as int() does }
    Result.Limbs := MagShrBits(Result.Limbs, UInt32(-Shift), RemNZ);
  end;
  NormalizeSign(Result);
end;

function BigScaleToDouble(const A: TBigNum; E: Integer): Double;
var
  Len, Top, Drop: Int64;
  Bits, Mant: UInt64;
  RestNZ: Boolean;
begin
  Len := MagBitLength(A.Limbs);
  Bits := 0;
  { the exponent of the number: it lies between 2**(Top - 1) and 2**Top }
  Top := Len + E;
  if Len = 0 then
    Mant := 0
  else if Top > 1024 then
    Bits := UInt64($7FF0000000000000)
  else if Top < -1074 then
    { less than half of the smallest number }
    Mant := 0
  else
  begin
    { the lowest bit that a Double of this size has is worth
      2**(Top - 53), but never less than 2**-1074 }
    if Top - 53 > -1074 then
      Drop := Top - 53 - E
    else
      Drop := -1074 - E;
    if Drop <= 0 then
      { all bits have a place }
      MagToUInt64Checked(MagShlBits(A.Limbs, UInt32(-Drop)), Mant)
    else
    begin
      { one bit more than needed tells to which side to round }
      MagToUInt64Checked(MagShrBits(A.Limbs, UInt32(Drop - 1), RestNZ),
        Mant);
      { more than half goes up, exactly half goes to the even side }
      if ((Mant and 1) <> 0) and (RestNZ or ((Mant and 2) <> 0)) then
        Mant := (Mant shr 1) + 1
      else
        Mant := Mant shr 1;
    end;
    { adding the fraction to the exponent lets the 1 in front, and also a carry
      from rounding, count in the exponent }
    if Top - 53 > -1074 then
      Bits := (UInt64(Top + 1021) shl 52) + Mant
    else
      Bits := Mant;
  end;
  if A.Negative then
    Bits := Bits or (UInt64(1) shl 63);
  Move(Bits, Result, SizeOf(Result));
end;

{ the nearest number }
function BigToDouble(const A: TBigNum): Double;
begin
  Result := BigScaleToDouble(A, 0);
end;

// ---- Predicates ---------------------------------------------------------------

function BigIsZero(const A: TBigNum): Boolean;
begin
  Result := Length(A.Limbs) = 0;
end;

function BigSign(const A: TBigNum): Integer;
begin
  if Length(A.Limbs) = 0 then
    Result := 0
  else if A.Negative then
    Result := -1
  else
    Result := 1;
end;

function BigBitLength(const A: TBigNum): Integer;
begin
  Result := MagBitLength(A.Limbs);
end;

function BigCompare(const A, B: TBigNum): Integer;
var
  SA, SB: Integer;
  C: Integer;
begin
  SA := BigSign(A);
  SB := BigSign(B);
  { the signs differ or one is zero }
  if SA <> SB then
  begin
    if SA < SB then
      Result := -1
    else
      Result := 1;
    Exit;
  end;
  if SA = 0 then
  begin
    Result := 0;
    Exit;
  end;
  C := MagCompare(A.Limbs, B.Limbs);
  { of two negative numbers the one with the larger amount is smaller }
  if SA < 0 then
    C := -C;
  Result := C;
end;

function BigEqual(const A, B: TBigNum): Boolean;
begin
  Result := BigCompare(A, B) = 0;
end;

// ---- Arithmetic ----------------------------------------------------------------

function BigNeg(const A: TBigNum): TBigNum;
begin
  Result := A;
  if Length(Result.Limbs) > 0 then
    Result.Negative := not Result.Negative;
end;

function BigAbs(const A: TBigNum): TBigNum;
begin
  Result := A;
  Result.Negative := False;
end;

{ equal signs add, different ones subtract }
function BigAdd(const A, B: TBigNum): TBigNum;
var
  C: Integer;
begin
  Result.Negative := False;
  Result.Limbs := nil;
  if A.Negative = B.Negative then
  begin
    Result.Limbs := MagAdd(A.Limbs, B.Limbs);
    Result.Negative := A.Negative;
  end
  else
  begin
    C := MagCompare(A.Limbs, B.Limbs);
    { the same amount: the result is 0 }
    if C = 0 then
      Exit;
    { the larger amount gives the sign }
    if C > 0 then
    begin
      Result.Limbs := MagSub(A.Limbs, B.Limbs);
      Result.Negative := A.Negative;
    end
    else
    begin
      Result.Limbs := MagSub(B.Limbs, A.Limbs);
      Result.Negative := B.Negative;
    end;
  end;
  NormalizeSign(Result);
end;

function BigSub(const A, B: TBigNum): TBigNum;
begin
  Result := BigAdd(A, BigNeg(B));
end;

function BigMul(const A, B: TBigNum): TBigNum;
begin
  Result.Negative := A.Negative xor B.Negative;
  Result.Limbs := MagMul(A.Limbs, B.Limbs);
  NormalizeSign(Result);
end;

{ as // and % of Python: the rest has the sign of the divisor }
procedure BigFloorDivMod(const A, B: TBigNum;
  out Q, R: TBigNum);
var
  QM, RM: TMag;
  NegQ, NegR: Boolean;
begin
  if Length(B.Limbs) = 0 then
    raise EBigNumError.Create('division by zero');
  MagDivMod(A.Limbs, B.Limbs, QM, RM);
  NegQ := A.Negative xor B.Negative;
  NegR := A.Negative;
  { adjust truncated division to floor division }
  if (Length(RM) > 0) and NegQ then
  begin
    QM := MagAddSmall(QM, 1);
    RM := MagSub(B.Limbs, RM);
    NegR := B.Negative;
  end;
  Q.Negative := NegQ;
  Q.Limbs := QM;
  NormalizeSign(Q);
  R.Negative := NegR;
  R.Limbs := RM;
  NormalizeSign(R);
end;

{ the algorithm of Euclid: replace the pair by the smaller one and the rest
  until the rest is 0 }
function BigGCD(const A, B: TBigNum): TBigNum;
var
  X, Y, Q, R: TBigNum;
  Tmp: TBigNum;
begin
  X := BigAbs(A);
  Y := BigAbs(B);
  while not BigIsZero(Y) do
  begin
    BigFloorDivMod(X, Y, Q, R);
    Tmp := Y;
    Y := R;
    X := Tmp;
  end;
  Result := X;
end;

function BigShl(const A: TBigNum; Bits: UInt32): TBigNum;
begin
  Result.Negative := A.Negative;
  Result.Limbs := MagShlBits(A.Limbs, Bits);
  NormalizeSign(Result);
end;

{ round down, also for negative numbers, as >> of Python }
function BigShr(const A: TBigNum; Bits: UInt32): TBigNum;
var
  RemNZ: Boolean;
begin
  Result.Negative := A.Negative;
  Result.Limbs := MagShrBits(A.Limbs, Bits, RemNZ);
  if (Length(Result.Limbs) = 0) and A.Negative and RemNZ then
  begin
    { floor(-epsilon) = -1 }
    Result.Limbs := MagFromUInt64(1);
    Result.Negative := True;
    Exit;
  end;
  { the cut went towards zero, one step further down is right }
  if A.Negative and RemNZ then
    Result.Limbs := MagAddSmall(Result.Limbs, 1);
  NormalizeSign(Result);
end;

{ square and multiply: one step for each bit of the exponent }
function BigPow(const A: TBigNum; E: UInt64): TBigNum;
var
  Result0: TBigNum;
  Base: TBigNum;
  EE: UInt64;
begin
  Result0 := BigFromInt64(1);
  Base := A;
  EE := E;
  while EE > 0 do
  begin
    if (EE and 1) <> 0 then
      Result0 := BigMul(Result0, Base);
    EE := EE shr 1;
    { the last square is not needed }
    if EE > 0 then
      Base := BigMul(Base, Base);
  end;
  Result := Result0;
end;

function BigISqrt(const A: TBigNum): TBigNum;
var
  Next, Q, R: TBigNum;
begin
  if BigSign(A) < 0 then
    raise EBigNumError.Create('isqrt() argument must be nonnegative');
  if BigIsZero(A) then
    Exit(BigZero);
  { Newton's method from above: the values fall until the root is reached }
  Result := BigShl(BigFromInt64(1), UInt32((BigBitLength(A) + 1) div 2));
  while True do
  begin
    BigFloorDivMod(A, Result, Q, R);
    Next := BigShr(BigAdd(Result, Q), 1);
    if BigCompare(Next, Result) >= 0 then
      Exit;
    Result := Next;
  end;
end;

{ the number in N limbs of two's complement }
function ToComplement(const A: TBigNum; N: Integer): TMag;
var
  I: Integer;
  Carry: UInt64;
begin
  Result := nil;
  SetLength(Result, N);
  for I := 0 to High(A.Limbs) do
    Result[I] := A.Limbs[I];
  if not A.Negative then
    Exit;
  { turn all bits round and add 1 }
  Carry := 1;
  for I := 0 to N - 1 do
  begin
    Carry := Carry + (Result[I] xor $FFFFFFFF);
    Result[I] := UInt32(Carry and $FFFFFFFF);
    Carry := Carry shr 32;
  end;
end;

{ Op is one of the signs that Python uses }
function BigBitOp(const A, B: TBigNum; Op: Char): TBigNum;
var
  X, Y: TMag;
  I, N: Integer;
  Carry: UInt64;
begin
  { one limb more than the longer number, for the sign }
  N := Length(A.Limbs);
  if Length(B.Limbs) > N then
    N := Length(B.Limbs);
  Inc(N);
  X := ToComplement(A, N);
  Y := ToComplement(B, N);
  for I := 0 to N - 1 do
    case Op of
      '&': X[I] := X[I] and Y[I];
      '|': X[I] := X[I] or Y[I];
    else
      X[I] := X[I] xor Y[I];
    end;
  Result.Negative := (X[N - 1] and $80000000) <> 0;
  if Result.Negative then
  begin
    { back to the amount, by the same steps }
    Carry := 1;
    for I := 0 to N - 1 do
    begin
      Carry := Carry + (X[I] xor $FFFFFFFF);
      X[I] := UInt32(Carry and $FFFFFFFF);
      Carry := Carry shr 32;
    end;
  end;
  Normalize(X);
  Result.Limbs := X;
end;

function BigAnd(const A, B: TBigNum): TBigNum;
begin
  Result := BigBitOp(A, B, '&');
end;

function BigOr(const A, B: TBigNum): TBigNum;
begin
  Result := BigBitOp(A, B, '|');
end;

function BigXor(const A, B: TBigNum): TBigNum;
begin
  Result := BigBitOp(A, B, '^');
end;

function BigNot(const A: TBigNum): TBigNum;
begin
  { ~x is -x - 1 }
  Result := BigSub(BigNeg(A), BigFromInt64(1));
end;

function BigTryToInt64(const A: TBigNum; out V: Int64): Boolean;
var
  U: UInt64;
begin
  if not MagToUInt64Checked(A.Limbs, U) then
  begin
    Result := False;
    Exit;
  end;
  if A.Negative then
  begin
    { the smallest Int64 has one more than the largest }
    if U > UInt64($8000000000000000) then
    begin
      Result := False;
      Exit;
    end;
    { its amount cannot be negated, the bits are already right }
    if U = UInt64($8000000000000000) then
      V := Int64(U)
    else
      V := -Int64(U);
  end
  else
  begin
    if U > UInt64($7FFFFFFFFFFFFFFF) then
    begin
      Result := False;
      Exit;
    end;
    V := Int64(U);
  end;
  Result := True;
end;

function BigToInt64(const A: TBigNum): Int64;
begin
  if not BigTryToInt64(A, Result) then
    raise EBigNumError.Create('integer overflow');
end;

end.
