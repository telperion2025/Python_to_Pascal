unit Fractions;

{ Fractions - Free Pascal port of Python's fractions module.

  Translated from CPython Lib/fractions.py (3.12 branch, SHA 40533a4),
  per the Python_to_Pascal doctrine: translate the source as closely as
  possible; documented behaviour fills gaps. Numerators/denominators
  are BigNum values. See NOTICE.md for attribution and the change
  summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  Adaptations:
    - Fraction(value) is one routine for each type of the value: FractionInt,
      FractionBig, FractionFromDouble (also from_float), FractionFromString
      (FractionFromDecimalString is its older name) and FractionRatio for
      two Fractions. Of a Decimal, pass what its AsIntegerRatio gives to
      FractionBig; the other way round, DecimalX compares with Fractions.
    - The operators work on two Fractions. A whole number turns into a
      Fraction by itself (operator :=). Python turns the Fraction into a
      float when the other operand is a float: do so with
      FractionToDouble. The comparisons with a float are exact, as in
      Python, and are the overloads of FractionRichCmp and FractionEqual.
    - A power with an exponent that is no integer is a float in Python:
      FractionPowFloat. Where Python gives a complex number (a negative
      base) it raises EFractionError. It uses MathX.Pow, whose last digit
      can differ from that of the C library.
    - ZeroDivisionError is EFractionZeroDivision, a kind of EFractionError,
      which stands for ValueError.
    - Strings may hold ASCII digits and ASCII white space only. An exponent
      of more than nine digits raises EFractionError; Python would run out
      of memory.
    - The hash is that of a 64-bit Python.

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
  EFractionZeroDivision = class(EFractionError);

  { the operators module's lt, le, eq, ne, gt, ge }
  TFractionOp = (foLt, foLe, foEq, foNe, foGt, foGe);

  { Invariant: Den > 0, gcd(|Num|, Den) = 1, Den = 1 for integers. }
  TFraction = record
    Num: TBigNum;
    Den: TBigNum;
  end;

function FractionInt(N: Int64; D: Int64 = 1): TFraction;
function FractionBig(N, D: TBigNum): TFraction;
function FractionFromDouble(V: Double): TFraction;
{ Fraction(str): '3/4', '-1.25', '1e-3', ' 1_000 ' }
function FractionFromString(const S: string): TFraction;
{ the same }
function FractionFromDecimalString(const S: string): TFraction;
{ Fraction(a, b) for two Fractions }
function FractionRatio(const A, B: TFraction): TFraction;

function FractionNumerator(const F: TFraction): TBigNum;
function FractionDenominator(const F: TFraction): TBigNum;
function FractionIsInteger(const F: TFraction): Boolean;
function FractionToString(const F: TFraction): string;
{ __repr__: Fraction(3, 4) }
function FractionRepr(const F: TFraction): string;
{ __format__: the presentation types e, E, f, F, g, G and % }
function FractionFormat(const F: TFraction; const Spec: string): string;
{ __float__. Raises EFractionError when it is too large }
function FractionToDouble(const F: TFraction): Double;
{ __hash__; equal to the hash of an equal int or float }
function FractionHash(const F: TFraction): Int64;
{ __bool__ }
function FractionIsTrue(const F: TFraction): Boolean;
{ __trunc__ and __int__, __floor__, __ceil__, round(f) }
function FractionTrunc(const F: TFraction): TBigNum;
function FractionFloor(const F: TFraction): TBigNum;
function FractionCeil(const F: TFraction): TBigNum;
function FractionRound(const F: TFraction): TBigNum;
{ round(f, ndigits) }
function FractionRoundDigits(const F: TFraction;
  NDigits: Integer): TFraction;

function FractionAdd(const A, B: TFraction): TFraction;
function FractionSub(const A, B: TFraction): TFraction;
function FractionMul(const A, B: TFraction): TFraction;
function FractionDiv(const A, B: TFraction): TFraction;
{ a // b }
function FractionFloorDiv(const A, B: TFraction): TBigNum;
{ a % b }
function FractionMod(const A, B: TFraction): TFraction;
{ divmod(a, b) }
procedure FractionDivMod(const A, B: TFraction; out Quotient: TBigNum;
  out Remainder: TFraction);
{ a ** n }
function FractionPow(const A: TFraction; Power: Int64): TFraction;
{ a ** b, when b is a float or a Fraction that is no integer }
function FractionPowFloat(const A: TFraction; Power: Double): Double;
  overload;
function FractionPowFloat(const A, Power: TFraction): Double; overload;
function FractionNeg(const A: TFraction): TFraction;
function FractionAbs(const A: TFraction): TFraction;
function FractionCompare(const A, B: TFraction): Integer;
function FractionEqual(const A, B: TFraction): Boolean; overload;
function FractionEqual(const A: TFraction; B: Double): Boolean; overload;
{ _richcmp, also with a float; NaN is unequal to everything }
function FractionRichCmp(const A, B: TFraction; Op: TFractionOp): Boolean;
  overload;
function FractionRichCmp(const A: TFraction; B: Double;
  Op: TFractionOp): Boolean; overload;
function FractionLimitDenominator(const F: TFraction;
  MaxDenominator: Int64 = 1000000): TFraction; overload;
function FractionLimitDenominator(const F: TFraction;
  const MaxDenominator: TBigNum): TFraction; overload;

{ the operators of Python, for expressions; no logic of their own }
operator := (V: Int64): TFraction;
operator + (const A, B: TFraction): TFraction;
operator - (const A, B: TFraction): TFraction;
operator * (const A, B: TFraction): TFraction;
operator / (const A, B: TFraction): TFraction;
operator mod (const A, B: TFraction): TFraction;
operator ** (const A: TFraction; Power: Int64): TFraction;
operator - (const A: TFraction): TFraction;
operator = (const A, B: TFraction): Boolean;
operator < (const A, B: TFraction): Boolean;
operator <= (const A, B: TFraction): Boolean;
operator > (const A, B: TFraction): Boolean;
operator >= (const A, B: TFraction): Boolean;

implementation

uses
  Math, MathX, StringX;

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
    raise EFractionZeroDivision.Create(
      'Fraction(' + BigNum.BigToString(N) + ', 0)');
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

{ _RATIONAL_FORMAT, written out as steps over the characters }
function FractionFromString(const S: string): TFraction;
var
  P: Integer;
  Neg, ExpNeg, HasInt: Boolean;
  NumDigits, DenDigits, DecDigits, ExpDigits: string;
  Top, Bottom, Scale: TBigNum;
  Exponent: Integer;

  procedure BadLiteral;
  begin
    { DOWNPORT: raise -> error code }
    raise EFractionError.Create('Invalid literal for Fraction: ' +
      StringX.PythonReprStr(S));
  end;

  function At(I: Integer): Char;
  begin
    if I <= Length(S) then
      Result := S[I]
    else
      Result := #0;
  end;

  procedure SkipSpaces;
  begin
    while (P <= Length(S)) and
        (S[P] in [#9..#13, #28..#31, ' ']) do
      Inc(P);
  end;

  { \d+(_\d+)*, or nothing }
  function TakeDigits: string;
  begin
    Result := '';
    while At(P) in ['0'..'9'] do
    begin
      Result := Result + S[P];
      Inc(P);
      { an underscore only between two digits }
      if (At(P) = '_') and (At(P + 1) in ['0'..'9']) then
        Inc(P);
    end;
  end;

  { (?:\s*/\s*(?P<denom>...))?, taken only as a whole }
  procedure TakeDenominator;
  var
    Start: Integer;
  begin
    Start := P;
    SkipSpaces;
    if At(P) = '/' then
    begin
      Inc(P);
      SkipSpaces;
      DenDigits := TakeDigits;
    end;
    if DenDigits = '' then
      P := Start;
  end;

  procedure TakeExponent;
  var
    Start: Integer;
  begin
    if not (At(P) in ['E', 'e']) then
      Exit;
    Start := P;
    Inc(P);
    ExpNeg := At(P) = '-';
    if At(P) in ['+', '-'] then
      Inc(P);
    ExpDigits := TakeDigits;
    if ExpDigits = '' then
      P := Start;
  end;

begin
  Neg := False;
  ExpNeg := False;
  DenDigits := '';
  DecDigits := '';
  ExpDigits := '';
  P := 1;
  SkipSpaces;
  if At(P) in ['+', '-'] then
  begin
    Neg := S[P] = '-';
    Inc(P);
  end;
  { (?=\d|\.\d) }
  HasInt := At(P) in ['0'..'9'];
  if not HasInt and
      not ((At(P) = '.') and (At(P + 1) in ['0'..'9'])) then
    BadLiteral;
  NumDigits := TakeDigits;
  if HasInt then
    TakeDenominator;
  if DenDigits = '' then
  begin
    if At(P) = '.' then
    begin
      Inc(P);
      DecDigits := TakeDigits;
    end;
    TakeExponent;
  end;
  SkipSpaces;
  if P <= Length(S) then
    BadLiteral;

  Top := BigNum.BigFromString('0' + NumDigits);
  if DenDigits <> '' then
    Bottom := BigNum.BigFromString(DenDigits)
  else
  begin
    Bottom := BigNum.BigFromInt64(1);
    if DecDigits <> '' then
    begin
      Scale := BigNum.BigPow(BigNum.BigFromInt64(10),
        UInt64(Length(DecDigits)));
      Top := BigNum.BigAdd(BigNum.BigMul(Top, Scale),
        BigNum.BigFromString(DecDigits));
      Bottom := BigNum.BigMul(Bottom, Scale);
    end;
    if ExpDigits <> '' then
    begin
      while (Length(ExpDigits) > 1) and (ExpDigits[1] = '0') do
        Delete(ExpDigits, 1, 1);
      if Length(ExpDigits) > 9 then
        { DOWNPORT: raise -> error code }
        raise EFractionError.Create('exponent too large in Fraction: ' +
          StringX.PythonReprStr(S));
      Exponent := StrToInt(ExpDigits);
      Scale := BigNum.BigPow(BigNum.BigFromInt64(10), UInt64(Exponent));
      if ExpNeg then
        Bottom := BigNum.BigMul(Bottom, Scale)
      else
        Top := BigNum.BigMul(Top, Scale);
    end;
  end;
  if Neg then
    Top := BigNum.BigNeg(Top);
  Result := MakeFraction(Top, Bottom);
end;

function FractionFromDecimalString(const S: string): TFraction;
begin
  Result := FractionFromString(S);
end;

function FractionRatio(const A, B: TFraction): TFraction;
begin
  Result := MakeFraction(BigNum.BigMul(A.Num, B.Den),
    BigNum.BigMul(B.Num, A.Den));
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

function FractionRepr(const F: TFraction): string;
begin
  Result := 'Fraction(' + BigNum.BigToString(F.Num) + ', ' +
    BigNum.BigToString(F.Den) + ')';
end;

// ---- Formatting ------------------------------------------------------------

function Pow10(E: Integer): TBigNum;
begin
  Result := BigNum.BigPow(BigNum.BigFromInt64(10), UInt64(E));
end;

{ _round_to_exponent: N/D to the nearest multiple of 10**Exponent, a tie to
  the even one }
procedure RoundToExponent(N, D: TBigNum; Exponent: Integer;
  NoNegZero: Boolean; out Sign: Boolean; out Significand: TBigNum);
var
  Q, R: TBigNum;
begin
  if Exponent >= 0 then
    D := BigNum.BigMul(D, Pow10(Exponent))
  else
    N := BigNum.BigMul(N, Pow10(-Exponent));

  { The quotient is correct for ties towards positive infinity; in the case
    of a tie, the last bit of q becomes zero. }
  BigNum.BigFloorDivMod(BigNum.BigAdd(N, BigNum.BigShr(D, 1)), D, Q, R);
  if BigNum.BigIsZero(R) and not Odd(D.Limbs[0]) and
      not BigNum.BigIsZero(Q) and Odd(Q.Limbs[0]) then
    { q &= -2 }
    Q := BigNum.BigSub(Q, BigNum.BigFromInt64(1));

  if NoNegZero then
    Sign := BigNum.BigSign(Q) < 0
  else
    Sign := BigNum.BigSign(N) < 0;
  Significand := BigNum.BigAbs(Q);
end;

{ _round_to_figures: the same for a number of significant figures }
procedure RoundToFigures(const N, D: TBigNum; Figures: Integer;
  out Sign: Boolean; out Significand: TBigNum; out Exponent: Integer);
var
  StrN, StrD: string;
  M: Integer;
  Q, R: TBigNum;
begin
  { Special case for n == 0. }
  if BigNum.BigIsZero(N) then
  begin
    Sign := False;
    Significand := BigNum.BigZero;
    Exponent := 1 - Figures;
    Exit;
  end;

  { Find integer m satisfying 10**(m - 1) <= abs(n)/d <= 10**m. }
  StrN := BigNum.BigToString(BigNum.BigAbs(N));
  StrD := BigNum.BigToString(D);
  M := Length(StrN) - Length(StrD) + Ord(StrD <= StrN);

  { Round to a multiple of 10**(m - figures). }
  Exponent := M - Figures;
  RoundToExponent(N, D, Exponent, False, Sign, Significand);

  { Adjust in the case where significand == 10**figures. }
  if Length(BigNum.BigToString(Significand)) = Figures + 1 then
  begin
    BigNum.BigFloorDivMod(Significand, BigNum.BigFromInt64(10), Q, R);
    Significand := Q;
    Inc(Exponent);
  end;
end;

type
  { the groups of _FLOAT_FORMAT_SPECIFICATION_MATCHER }
  TFormatSpec = record
    Fill, PosSign, ThousandsSep: string;
    Align: Char;              { #0 when there is none }
    NoNegZero, Alt, ZeroPad: Boolean;
    MinimumWidth, Precision: Integer;
    Kind: Char;
  end;

{ the length of the UTF-8 character that starts at S[I] }
function CharLen(const S: string; I: Integer): Integer;
begin
  case Ord(S[I]) of
    $C0..$DF: Result := 2;
    $E0..$EF: Result := 3;
    $F0..$F7: Result := 4;
  else
    Result := 1;
  end;
end;

function ParseSpec(const Spec: string; out F: TFormatSpec): Boolean;
var
  P, L: Integer;

  function At(I: Integer): Char;
  begin
    if I <= Length(Spec) then
      Result := Spec[I]
    else
      Result := #0;
  end;

  { 0|[1-9][0-9]*; False when the number is too large }
  function TakeNumber(out V: Integer): Boolean;
  var
    N: Int64;
  begin
    Result := True;
    V := 0;
    if At(P) = '0' then
    begin
      Inc(P);
      Exit;
    end;
    N := 0;
    while At(P) in ['0'..'9'] do
    begin
      if N < MaxInt then
        N := N * 10 + Ord(Spec[P]) - Ord('0');
      Inc(P);
    end;
    Result := N < MaxInt;
    if Result then
      V := Integer(N);
  end;

begin
  Result := False;
  F := Default(TFormatSpec);
  F.Fill := ' ';
  F.Precision := 6;
  P := 1;
  L := CharLen(Spec, 1);
  if At(1 + L) in ['<', '>', '=', '^'] then
  begin
    F.Fill := Copy(Spec, 1, L);
    F.Align := Spec[1 + L];
    P := L + 2;
  end
  else if At(1) in ['<', '>', '=', '^'] then
  begin
    F.Align := Spec[1];
    P := 2;
  end;
  if At(P) in ['-', '+', ' '] then
  begin
    if Spec[P] <> '-' then
      F.PosSign := Spec[P];
    Inc(P);
  end;
  if At(P) = 'z' then
  begin
    F.NoNegZero := True;
    Inc(P);
  end;
  if At(P) = '#' then
  begin
    F.Alt := True;
    Inc(P);
  end;
  { A '0' that's *not* followed by another digit is parsed as a minimum
    width rather than a zeropad flag. }
  if (At(P) = '0') and (At(P + 1) in ['0'..'9']) then
  begin
    F.ZeroPad := True;
    Inc(P);
  end;
  if At(P) in ['0'..'9'] then
    if not TakeNumber(F.MinimumWidth) then
      Exit;
  if At(P) in [',', '_'] then
  begin
    F.ThousandsSep := Spec[P];
    Inc(P);
  end;
  if At(P) = '.' then
  begin
    Inc(P);
    if not (At(P) in ['0'..'9']) then
      Exit;
    if not TakeNumber(F.Precision) then
      Exit;
  end;
  F.Kind := At(P);
  Result := (F.Kind in ['e', 'E', 'f', 'F', 'g', 'G', '%']) and
    (P = Length(Spec));
end;

function FractionFormat(const F: TFraction; const Spec: string): string;
var
  M: TFormatSpec;
  TrimZeros, Negative, Scientific: Boolean;
  Exponent, PointPos, Figures, MinLeading, FirstPos, I, Pad: Integer;
  Significand: TBigNum;
  Suffix, Digits, Sign, Leading, FracPart, Trailing, Body, Grouped: string;

  { zfill }
  function ZeroFill(const S: string; Width: Integer): string;
  begin
    Result := S;
    if Length(S) < Width then
      Result := StringOfChar('0', Width - Length(S)) + S;
  end;

  function Fills(Count: Integer): string;
  var
    K: Integer;
  begin
    Result := '';
    for K := 1 to Count do
      Result := Result + M.Fill;
  end;

begin
  { Backwards compatiblility with existing formatting. }
  if Spec = '' then
  begin
    Result := FractionToString(F);
    Exit;
  end;

  { Validate and parse the format specifier. }
  if not ParseSpec(Spec, M) then
    { DOWNPORT: raise -> error code }
    raise EFractionError.Create('Invalid format specifier ' +
      StringX.PythonReprStr(Spec) + ' for object of type ''Fraction''');
  if (M.Align <> #0) and M.ZeroPad then
    { Avoid the temptation to guess. }
    { DOWNPORT: raise -> error code }
    raise EFractionError.Create('Invalid format specifier ' +
      StringX.PythonReprStr(Spec) + ' for object of type ''Fraction''; ' +
      'can''t use explicit alignment when zero-padding');
  if M.Align = #0 then
    M.Align := '>';
  TrimZeros := (M.Kind in ['g', 'G']) and not M.Alt;

  { Round to get the digits we need, figure out where to place the point,
    and decide whether to use scientific notation. PointPos is the number of
    digits that should follow the point. }
  if M.Kind in ['f', 'F', '%'] then
  begin
    Exponent := -M.Precision;
    if M.Kind = '%' then
      Dec(Exponent, 2);
    RoundToExponent(F.Num, F.Den, Exponent, M.NoNegZero, Negative,
      Significand);
    Scientific := False;
    PointPos := M.Precision;
  end
  else
  begin
    if M.Kind in ['g', 'G'] then
      Figures := Math.Max(M.Precision, 1)
    else
      Figures := M.Precision + 1;
    RoundToFigures(F.Num, F.Den, Figures, Negative, Significand, Exponent);
    Scientific := (M.Kind in ['e', 'E']) or (Exponent > 0) or
      (Exponent + Figures <= -4);
    if Scientific then
      PointPos := Figures - 1
    else
      PointPos := -Exponent;
  end;

  { Get the suffix - the part following the digits, if any. }
  Suffix := '';
  if M.Kind = '%' then
    Suffix := '%'
  else if Scientific then
  begin
    if M.Kind in ['E', 'G'] then
      Suffix := 'E'
    else
      Suffix := 'e';
    I := Exponent + PointPos;
    if I < 0 then
      Suffix := Suffix + '-'
    else
      Suffix := Suffix + '+';
    Suffix := Suffix + ZeroFill(IntToStr(Abs(I)), 2);
  end;

  { padded so that there is at least one digit before the decimal point }
  Digits := ZeroFill(BigNum.BigToString(Significand), PointPos + 1);

  if Negative then
    Sign := '-'
  else
    Sign := M.PosSign;
  Leading := Copy(Digits, 1, Length(Digits) - PointPos);
  FracPart := Copy(Digits, Length(Digits) - PointPos + 1, PointPos);
  if TrimZeros then
    while (FracPart <> '') and (FracPart[Length(FracPart)] = '0') do
      SetLength(FracPart, Length(FracPart) - 1);
  Trailing := FracPart + Suffix;
  if M.Alt or (FracPart <> '') then
    Trailing := '.' + Trailing;

  { Do zero padding if required. }
  if M.ZeroPad then
  begin
    MinLeading := M.MinimumWidth - Length(Sign) - Length(Trailing);
    { When adding thousands separators, they'll be added to the zero-padded
      portion too, so we need to compensate. }
    if (M.ThousandsSep <> '') and (MinLeading > 0) then
      MinLeading := Integer(3 * Int64(MinLeading) div 4) + 1;
    Leading := ZeroFill(Leading, MinLeading);
  end;

  { Insert thousands separators if required. }
  if M.ThousandsSep <> '' then
  begin
    FirstPos := 1 + (Length(Leading) - 1) mod 3;
    Grouped := Copy(Leading, 1, FirstPos);
    I := FirstPos + 1;
    while I <= Length(Leading) do
    begin
      Grouped := Grouped + M.ThousandsSep + Copy(Leading, I, 3);
      Inc(I, 3);
    end;
    Leading := Grouped;
  end;

  { We now have a sign and a body. Pad with fill character if necessary. }
  Body := Leading + Trailing;
  Pad := Math.Max(M.MinimumWidth - Length(Sign) - Length(Body), 0);
  case M.Align of
    '>': Result := Fills(Pad) + Sign + Body;
    '<': Result := Sign + Body + Fills(Pad);
    '^': Result := Fills(Pad div 2) + Sign + Body +
      Fills(Pad - Pad div 2);
  else
    Result := Sign + Fills(Pad) + Body;
  end;
end;

// ---- Conversions -----------------------------------------------------------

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
  if Math.IsInfinite(Result) then
    { DOWNPORT: raise -> error code }
    raise EFractionError.Create(
      'integer division result too large for a float');
  if BigNum.BigSign(F.Num) < 0 then
    Result := -Result;
end;

const
  { _PyHASH_MODULUS and _PyHASH_INF of a 64-bit Python }
  HashModulus = (Int64(1) shl 61) - 1;
  HashInf = 314159;

function ModSmall(const A: TBigNum): Int64;
var
  Q, R: TBigNum;
begin
  BigNum.BigFloorDivMod(A, BigNum.BigFromInt64(HashModulus), Q, R);
  Result := BigNum.BigToInt64(R);
end;

{ pow(A, -1, HashModulus) for 0 < A < HashModulus, a prime number }
function InverseMod(A: Int64): Int64;
var
  R0, R1, T0, T1, Q, Tmp: Int64;
begin
  R0 := HashModulus;
  R1 := A;
  T0 := 0;
  T1 := 1;
  while R1 <> 0 do
  begin
    Q := R0 div R1;
    Tmp := R0 - Q * R1;
    R0 := R1;
    R1 := Tmp;
    Tmp := T0 - Q * T1;
    T0 := T1;
    T1 := Tmp;
  end;
  Result := T0;
  if Result < 0 then
    Inc(Result, HashModulus);
end;

{ _hash_algorithm }
function FractionHash(const F: TFraction): Int64;
var
  DenMod: Int64;
begin
  DenMod := ModSmall(F.Den);
  if DenMod = 0 then
    { there is no modular inverse }
    Result := HashInf
  else
    Result := ModSmall(BigNum.BigMul(
      BigNum.BigFromInt64(ModSmall(BigNum.BigAbs(F.Num))),
      BigNum.BigFromInt64(InverseMod(DenMod))));
  if BigNum.BigSign(F.Num) < 0 then
    Result := -Result;
  if Result = -1 then
    Result := -2;
end;

function FractionIsTrue(const F: TFraction): Boolean;
begin
  Result := not BigNum.BigIsZero(F.Num);
end;

function FractionFloor(const F: TFraction): TBigNum;
var
  R: TBigNum;
begin
  BigNum.BigFloorDivMod(F.Num, F.Den, Result, R);
end;

function FractionCeil(const F: TFraction): TBigNum;
var
  Q, R: TBigNum;
begin
  { The negations cleverly convince floordiv to return the ceiling. }
  BigNum.BigFloorDivMod(BigNum.BigNeg(F.Num), F.Den, Q, R);
  Result := BigNum.BigNeg(Q);
end;

function FractionTrunc(const F: TFraction): TBigNum;
begin
  if BigNum.BigSign(F.Num) < 0 then
    Result := FractionCeil(F)
  else
    Result := FractionFloor(F);
end;

function FractionRound(const F: TFraction): TBigNum;
var
  Q, R: TBigNum;
  C: Integer;
begin
  BigNum.BigFloorDivMod(F.Num, F.Den, Q, R);
  C := BigNum.BigCompare(BigNum.BigShl(R, 1), F.Den);
  { the half case goes to the even number }
  if (C > 0) or ((C = 0) and (not BigNum.BigIsZero(Q)) and
      Odd(Q.Limbs[0])) then
    Q := BigNum.BigAdd(Q, BigNum.BigFromInt64(1));
  Result := Q;
end;

function FractionRoundDigits(const F: TFraction;
  NDigits: Integer): TFraction;
var
  Shift, One: TBigNum;
begin
  Shift := Pow10(Abs(NDigits));
  One := BigNum.BigFromInt64(1);
  if NDigits > 0 then
    Result := MakeFraction(FractionRound(
      MakeFraction(BigNum.BigMul(F.Num, Shift), F.Den)), Shift)
  else
    Result := MakeFraction(BigNum.BigMul(FractionRound(
      MakeFraction(F.Num, BigNum.BigMul(F.Den, Shift))), Shift), One);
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
    raise EFractionZeroDivision.Create(
      'Fraction(' + BigNum.BigToString(B.Den) + ', 0)');
  Result := MakeFraction(BigMul(A.Num, B.Den),
    BigMul(A.Den, B.Num));
end;

procedure CheckDivisor(const B: TFraction; const Message: string);
begin
  if BigNum.BigIsZero(B.Num) then
    { DOWNPORT: raise -> error code }
    raise EFractionZeroDivision.Create(Message);
end;

procedure FractionDivMod(const A, B: TFraction; out Quotient: TBigNum;
  out Remainder: TFraction);
var
  Rest, Den: TBigNum;
begin
  CheckDivisor(B, 'integer division or modulo by zero');
  Den := BigNum.BigMul(A.Den, B.Den);
  BigNum.BigFloorDivMod(BigNum.BigMul(A.Num, B.Den),
    BigNum.BigMul(A.Den, B.Num), Quotient, Rest);
  Remainder := MakeFraction(Rest, Den);
end;

function FractionFloorDiv(const A, B: TFraction): TBigNum;
var
  R: TBigNum;
begin
  CheckDivisor(B, 'integer division or modulo by zero');
  BigNum.BigFloorDivMod(BigNum.BigMul(A.Num, B.Den),
    BigNum.BigMul(A.Den, B.Num), Result, R);
end;

function FractionMod(const A, B: TFraction): TFraction;
var
  Q: TBigNum;
begin
  CheckDivisor(B, 'integer modulo by zero');
  FractionDivMod(A, B, Q, Result);
end;

function FractionPow(const A: TFraction; Power: Int64): TFraction;
var
  E: UInt64;
begin
  if Power >= 0 then
  begin
    { both parts stay without a common factor }
    Result.Num := BigNum.BigPow(A.Num, UInt64(Power));
    Result.Den := BigNum.BigPow(A.Den, UInt64(Power));
    Exit;
  end;
  { the negation is right for the smallest number too }
  E := UInt64(-(Power + 1)) + 1;
  if BigNum.BigIsZero(A.Num) then
    { DOWNPORT: raise -> error code }
    raise EFractionZeroDivision.Create('Fraction(' +
      BigNum.BigToString(BigNum.BigPow(A.Den, E)) + ', 0)');
  Result.Num := BigNum.BigPow(A.Den, E);
  Result.Den := BigNum.BigPow(BigNum.BigAbs(A.Num), E);
  if (BigNum.BigSign(A.Num) < 0) and Odd(E) then
    Result.Num := BigNum.BigNeg(Result.Num);
end;

{ float.__pow__ }
function FractionPowFloat(const A: TFraction; Power: Double): Double;
var
  Base: Double;
begin
  Base := FractionToDouble(A);
  if (Base < 0) and not Math.IsNan(Power) and
      not Math.IsInfinite(Power) and (Frac(Power) <> 0) then
    { DOWNPORT: raise -> error code }
    raise EFractionError.Create(
      'a negative number to this power is a complex number');
  if (Base = 0) and not Math.IsNan(Power) and (Power < 0) then
    { DOWNPORT: raise -> error code }
    raise EFractionZeroDivision.Create(
      '0.0 cannot be raised to a negative power');
  Result := MathX.Pow(Base, Power);
end;

function FractionPowFloat(const A, Power: TFraction): Double;
begin
  Result := FractionPowFloat(A, FractionToDouble(Power));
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

function ApplyOp(Order: Integer; Op: TFractionOp): Boolean;
begin
  case Op of
    foLt: Result := Order < 0;
    foLe: Result := Order <= 0;
    foEq: Result := Order = 0;
    foNe: Result := Order <> 0;
    foGt: Result := Order > 0;
  else
    Result := Order >= 0;
  end;
end;

function FractionRichCmp(const A, B: TFraction; Op: TFractionOp): Boolean;
begin
  Result := ApplyOp(FractionCompare(A, B), Op);
end;

function FractionRichCmp(const A: TFraction; B: Double;
  Op: TFractionOp): Boolean;
begin
  if Math.IsNan(B) then
    Result := Op = foNe
  else if Math.IsInfinite(B) then
    { all finite values compare like zero }
    Result := ApplyOp(-Math.Sign(B), Op)
  else
    Result := FractionRichCmp(A, FractionFromDouble(B), Op);
end;

function FractionEqual(const A: TFraction; B: Double): Boolean;
begin
  Result := FractionRichCmp(A, B, foEq);
end;

function FractionLimitDenominator(const F: TFraction;
  const MaxDenominator: TBigNum): TFraction;
var
  P0, Q0, P1, Q1: TBigNum;
  N, D, ANum, Q2, R: TBigNum;
  K, Tmp: TBigNum;
begin
  if BigNum.BigSign(MaxDenominator) <= 0 then
    raise EFractionError.Create(
      'max_denominator should be at least 1');
  { it is small enough already }
  if BigNum.BigCompare(F.Den, MaxDenominator) <= 0 then
  begin
    Result := F;
    Exit;
  end;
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
    if BigNum.BigCompare(Q2, MaxDenominator) > 0 then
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
  BigNum.BigFloorDivMod(BigNum.BigSub(MaxDenominator, Q0), Q1, K, R);
  { if 2*d*(q0+k*q1) <= self._denominator: return p1/q1
    else return (p0+k*p1)/(q0+k*q1) }
  Tmp := BigAdd(Q0, BigMul(K, Q1));
  if BigCompare(BigMul(BigFromInt64(2), BigMul(D, Tmp)), F.Den) <= 0 then
    Result := MakeFraction(P1, Q1)
  else
    Result := MakeFraction(BigAdd(P0, BigMul(K, P1)), Tmp);
end;

function FractionLimitDenominator(const F: TFraction;
  MaxDenominator: Int64): TFraction;
begin
  Result := FractionLimitDenominator(F,
    BigNum.BigFromInt64(MaxDenominator));
end;

// ---- Operators -------------------------------------------------------------

operator := (V: Int64): TFraction;
begin
  Result.Num := BigNum.BigFromInt64(V);
  Result.Den := BigNum.BigFromInt64(1);
end;

operator + (const A, B: TFraction): TFraction;
begin
  Result := FractionAdd(A, B);
end;

operator - (const A, B: TFraction): TFraction;
begin
  Result := FractionSub(A, B);
end;

operator * (const A, B: TFraction): TFraction;
begin
  Result := FractionMul(A, B);
end;

operator / (const A, B: TFraction): TFraction;
begin
  Result := FractionDiv(A, B);
end;

operator mod (const A, B: TFraction): TFraction;
begin
  Result := FractionMod(A, B);
end;

operator ** (const A: TFraction; Power: Int64): TFraction;
begin
  Result := FractionPow(A, Power);
end;

operator - (const A: TFraction): TFraction;
begin
  Result := FractionNeg(A);
end;

operator = (const A, B: TFraction): Boolean;
begin
  Result := FractionCompare(A, B) = 0;
end;

operator < (const A, B: TFraction): Boolean;
begin
  Result := FractionCompare(A, B) < 0;
end;

operator <= (const A, B: TFraction): Boolean;
begin
  Result := FractionCompare(A, B) <= 0;
end;

operator > (const A, B: TFraction): Boolean;
begin
  Result := FractionCompare(A, B) > 0;
end;

operator >= (const A, B: TFraction): Boolean;
begin
  Result := FractionCompare(A, B) >= 0;
end;

end.
