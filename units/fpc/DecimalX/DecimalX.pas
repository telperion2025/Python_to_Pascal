unit DecimalX;

{ DecimalX - Free Pascal port of Python's decimal module (core subset).

  Translated from CPython Lib/decimal.py semantics (3.12 branch, SHA
  40533a4), per the Python_to_Pascal doctrine: documented behaviour is
  the authority where libmpdec internals would otherwise dictate.
  Coefficients/exponents are BigNum/Int64; a context record carries
  precision and rounding mode as in decimal.Context. See NOTICE.md
  for attribution and the change summary (PSF-2.0; full license text
  in LICENSE-PSF.txt).

  v0.1 scope / adaptations:
    - Implemented: exact construction from string/int/double,
      add/sub/mul/div/sqrt with context precision + rounding,
      compare, neg/abs, normalize, quantize, to-integral variants,
      decimal string formatting (fixed/scientific thresholds).
    - Not ported (documented gaps): ln/log2/log10/exp/power for
      non-integer exponents (transcendentals need guard-digit
      correctly-rounded implementations), fma, remainder-nearbyint,
      context traps/signals beyond calculation errors, tuple
      conversion, copy_abs etc. trivial wrappers beyond those listed.
    - Non-finite (Inf/NaN) arithmetic raises 'Invalid operation'
      instead of propagating per IEEE 754 (documented simplification).
    - Errors map to EDecimalError with CPython 3.12 messages.

  Layers: this unit is entirely portable core. The FPC veneer is deferred.
  Down-port seams:
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, BigNum, Fractions;

type
  EDecimalError = class(EArgumentException);

  TDecimalRounding = (drHalfEven, drHalfUp, drHalfDown, drDown,
    drUp, drFloor, drCeiling);

  TDecimalContext = record
    Prec: Integer;
    Rounding: TDecimalRounding;
    Emin: Int64;
    Emax: Int64;
  end;

  { value = (Negative ? -1 : 1) * Coeff * 10^Exp, Coeff >= 0 }
  TDecimal = record
    Negative: Boolean;
    Coeff: TBigNum;
    Exp: Int64;
  end;

function DefaultDecimalContext: TDecimalContext;
function DecimalFromString(const S: string): TDecimal;
function DecimalFromInt64(V: Int64): TDecimal;
function DecimalFromDoubleExact(V: Double): TDecimal;
function DecimalFromFraction(const F: TFraction;
  const Ctx: TDecimalContext): TDecimal;
function DecimalToString(const D: TDecimal): string;
function DecimalIsZero(const D: TDecimal): Boolean;
function DecimalSign(const D: TDecimal): Integer;
function DecimalCompare(const A, B: TDecimal): Integer;
function DecimalEqual(const A, B: TDecimal): Boolean;
function DecimalNeg(const A: TDecimal): TDecimal;
function DecimalAbs(const A: TDecimal): TDecimal;

function DecimalAddCtx(const A, B: TDecimal;
  const Ctx: TDecimalContext): TDecimal;
function DecimalAdd(const A, B: TDecimal): TDecimal;
function DecimalSubCtx(const A, B: TDecimal;
  const Ctx: TDecimalContext): TDecimal;
function DecimalSub(const A, B: TDecimal): TDecimal;
function DecimalMulCtx(const A, B: TDecimal;
  const Ctx: TDecimalContext): TDecimal;
function DecimalMul(const A, B: TDecimal): TDecimal;
function DecimalDivCtx(const A, B: TDecimal;
  const Ctx: TDecimalContext): TDecimal;
function DecimalDiv(const A, B: TDecimal): TDecimal;
function DecimalSqrtCtx(const A: TDecimal;
  const Ctx: TDecimalContext): TDecimal;
function DecimalSqrt(const A: TDecimal): TDecimal;

function DecimalNormalizeCtx(const A: TDecimal;
  const Ctx: TDecimalContext): TDecimal;
function DecimalNormalize(const A: TDecimal): TDecimal;
function DecimalQuantize(const A, ExponentRef: TDecimal;
  const Ctx: TDecimalContext): TDecimal;
function DecimalToIntegral(const A: TDecimal;
  Mode: TDecimalRounding): TDecimal;
function DecimalToIntegralCtx(const A: TDecimal;
  const Ctx: TDecimalContext): TDecimal;
function DecimalTrunc(const A: TDecimal): TDecimal;
function DecimalToDouble(const A: TDecimal): Double;

implementation

// ---- Context / digit helpers ------------------------------------------------

function DefaultDecimalContext: TDecimalContext;
begin
  Result.Prec := 28;
  Result.Rounding := drHalfEven;
  Result.Emin := -999999;
  Result.Emax := 999999;
end;

function DecimalDigits(const D: TDecimal): Integer;
begin
  if BigIsZero(D.Coeff) then
    Result := 1
  else
    Result := Length(BigToString(D.Coeff));
end;

function Pow10Big(E: Int64): TBigNum;
begin
  Result := BigPow(BigFromInt64(10), UInt64(E));
end;

{ Round magnitude Coeff (with decimal exponent Exp) to Prec significant
  digits under Mode. Negative carries the sign for Floor/Ceiling. }
procedure RoundToPrec(var Coeff: TBigNum; var Exp: Int64;
  Prec: Integer; Mode: TDecimalRounding; Negative: Boolean);
var
  Digits, Drop: Integer;
  Divisor, Q, R, DoubleR: TBigNum;
  Up: Boolean;
begin
  Digits := Length(BigToString(BigAbs(Coeff)));
  if BigIsZero(Coeff) then
    Digits := 1;
  if Digits <= Prec then
    Exit;
  Drop := Digits - Prec;
  Divisor := Pow10Big(Drop);
  BigFloorDivMod(Coeff, Divisor, Q, R);
  DoubleR := BigAdd(R, R);
  Up := False;
  case Mode of
    drHalfEven:
      Up := (BigCompare(DoubleR, Divisor) > 0) or
        ((BigCompare(DoubleR, Divisor) = 0) and
        (not BigIsZero(BigFromString('0'))) and
        ((Int64(Q.Limbs[0]) and 1) <> 0));
    drHalfUp:
      Up := BigCompare(DoubleR, Divisor) >= 0;
    drHalfDown:
      Up := BigCompare(DoubleR, Divisor) > 0;
    drDown:
      Up := False;
    drUp:
      Up := not BigIsZero(R);
    drFloor:
      Up := Negative and (not BigIsZero(R));
    drCeiling:
      Up := (not Negative) and (not BigIsZero(R));
  end;
  if Up then
    Q := BigAdd(Q, BigFromInt64(1));
  Coeff := Q;
  Exp := Exp + Drop;
  { increment may have gained a digit; normalise by dropping one zero }
  if Length(BigToString(BigAbs(Coeff))) > Prec then
  begin
    BigFloorDivMod(Coeff, BigFromInt64(10), Q, R);
    Coeff := Q;
    Exp := Exp + 1;
  end;
end;

// ---- Construction --------------------------------------------------------------

function MakeDecimal(Negative: Boolean; Coeff: TBigNum;
  Exp: Int64): TDecimal;
begin
  Result.Negative := Negative and (not BigIsZero(Coeff));
  Result.Coeff := BigAbs(Coeff);
  Result.Exp := Exp;
end;

function DecimalFromInt64(V: Int64): TDecimal;
begin
  Result := MakeDecimal(V < 0, BigAbs(BigFromInt64(V)), 0);
end;

function DecimalFromString(const S: string): TDecimal;
var
  T, Body, IntPart, FracPart, Digits: string;
  I, DotPos, EPos: Integer;
  Neg: Boolean;
  ExpVal, Scale: Int64;

  procedure BadLiteral;
  begin
    raise EDecimalError.Create(
      Format('Invalid literal for Decimal: ''%s''', [S]));
  end;

begin
  T := S;
  while (Length(T) > 0) and (T[1] = ' ') do
    Delete(T, 1, 1);
  while (Length(T) > 0) and (T[Length(T)] = ' ') do
    Delete(T, Length(T), 1);
  if T = '' then
    BadLiteral;
  Body := T;
  Neg := False;
  if (Length(Body) > 0) and ((Body[1] = '-') or (Body[1] = '+')) then
  begin
    Neg := Body[1] = '-';
    Delete(Body, 1, 1);
  end;
  if LowerCase(Body) = 'inf' then
  begin
    Result.Negative := Neg;
    Result.Coeff := BigFromString('0');
    Result.Exp := 0;
    { Infinity is represented by a sentinel exponent pair; use Coeff=-1
      marker via Exp = MaxInt64 handled by callers? Instead encode as
      Coeff 0 with Exp = High(Int64) sentinel checked in helpers. }
    Result.Exp := High(Int64);
    Exit;
  end;
  if LowerCase(Body) = 'nan' then
  begin
    Result.Negative := Neg;
    Result.Coeff := BigFromString('0');
    Result.Exp := High(Int64) - 1;
    Exit;
  end;
  EPos := 0;
  for I := 1 to Length(Body) do
    if (Body[I] = 'e') or (Body[I] = 'E') then
      EPos := I;
  ExpVal := 0;
  if EPos > 0 then
  begin
    try
      ExpVal := StrToInt64(Copy(Body, EPos + 1, Length(Body)));
    except
      on Exception do
        BadLiteral;
    end;
    Body := Copy(Body, 1, EPos - 1);
  end;
  DotPos := Pos('.', Body);
  if DotPos > 0 then
  begin
    IntPart := Copy(Body, 1, DotPos - 1);
    FracPart := Copy(Body, DotPos + 1, Length(Body));
  end
  else
  begin
    IntPart := Body;
    FracPart := '';
  end;
  Digits := IntPart + FracPart;
  if Digits = '' then
    BadLiteral;
  for I := 1 to Length(Digits) do
    if (Digits[I] < '0') or (Digits[I] > '9') then
      BadLiteral;
  Scale := ExpVal - Length(FracPart);
  Result := MakeDecimal(Neg, BigFromString(Digits), Scale);
end;

function DecimalFromDoubleExact(V: Double): TDecimal;
var
  F: TFraction;
  Bits: UInt64;
  ExpField: Integer;
  Mant: UInt64;
  Shift: Integer;
  Num, Den, R2, QD: TBigNum;
  K: Integer;
begin
  Move(V, Bits, SizeOf(Bits));
  ExpField := Integer((Bits shr 52) and $7FF);
  if ExpField = $7FF then
  begin
    { map to Decimal Infinity/NaN sentinels }
    Result.Negative := (Bits shr 63) <> 0;
    Result.Coeff := BigFromInt64(0);
    if (Bits and UInt64($FFFFFFFFFFFFF)) <> 0 then
      Result.Exp := High(Int64) - 1
    else
      Result.Exp := High(Int64);
    Exit;
  end;
  F := FractionFromDouble(V);
  Num := BigAbs(F.Num);
  Den := F.Den;
  { Den is a power of two: Den = 2^k. Value = Num * 5^k * 10^-k. }
  K := 0;
  while BigCompare(Den, BigFromInt64(1)) > 0 do
  begin
    BigFloorDivMod(Den, BigFromInt64(2), QD, R2);
    Den := QD;
    Inc(K);
  end;
  if K > 0 then
    Num := BigMul(Num, BigPow(BigFromInt64(5), UInt64(K)));
  Result := MakeDecimal(F.Num.Negative, Num, -K);
end;

function DecimalFromFraction(const F: TFraction;
  const Ctx: TDecimalContext): TDecimal;
var
  A: TDecimal;
  B: TDecimal;
begin
  A.Negative := F.Num.Negative;
  A.Coeff := BigAbs(F.Num);
  A.Exp := 0;
  B.Negative := False;
  B.Coeff := BigAbs(F.Den);
  B.Exp := 0;
  Result := DecimalDivCtx(A, B, Ctx);
end;

// ---- Formatting -------------------------------------------------------------------

function DecimalToString(const D: TDecimal): string;
var
  Digits: string;
  Adj, I: Integer;
  Sign: string;
begin
  if D.Exp = High(Int64) then
  begin
    if D.Negative then
      Result := '-Infinity'
    else
      Result := 'Infinity';
    Exit;
  end;
  if D.Exp = High(Int64) - 1 then
  begin
    if D.Negative then
      Result := '-NaN'
    else
      Result := 'NaN';
    Exit;
  end;
  Sign := '';
  if D.Negative then
    Sign := '-';
  Digits := BigToString(D.Coeff);
  if Length(Digits) = 0 then
    Digits := '0';
  Adj := Integer(D.Exp + Length(Digits) - 1);
  if (D.Exp > 0) or (Adj < -6) then
  begin
    { scientific: d[.ddd]E±adj }
    Result := Sign + Digits[1];
    if Length(Digits) > 1 then
      Result := Result + '.' + Copy(Digits, 2, Length(Digits));
    if Adj >= 0 then
      Result := Result + 'E+' + IntToStr(Adj)
    else
      Result := Result + 'E' + IntToStr(Adj);
    Exit;
  end;
  if D.Exp = 0 then
  begin
    Result := Sign + Digits;
    Exit;
  end;
  { fixed notation: -Exp digits after the point }
  if Length(Digits) > -D.Exp then
  begin
    I := Length(Digits) + Integer(D.Exp);
    Result := Sign + Copy(Digits, 1, I) + '.' +
      Copy(Digits, I + 1, Length(Digits));
  end
  else
    Result := Sign + '0.' + StringOfChar('0',
      Integer(-D.Exp - Length(Digits))) + Digits;
end;

// ---- Predicates / compare ----------------------------------------------------------

function DecimalIsZero(const D: TDecimal): Boolean;
begin
  Result := BigIsZero(D.Coeff);
end;

function DecimalSign(const D: TDecimal): Integer;
begin
  if BigIsZero(D.Coeff) then
    Result := 0
  else if D.Negative then
    Result := -1
  else
    Result := 1;
end;

function IsDecimalInf(const D: TDecimal): Boolean;
begin
  Result := D.Exp = High(Int64);
end;

function IsDecimalNaN(const D: TDecimal): Boolean;
begin
  Result := D.Exp = High(Int64) - 1;
end;

function DecimalCompare(const A, B: TDecimal): Integer;
var
  SA, SB: Integer;
  EA, EB: Int64;
  CA, CB: TBigNum;
  C: Integer;
begin
  if IsDecimalNaN(A) or IsDecimalNaN(B) then
    raise EDecimalError.Create('Invalid operation');
  if IsDecimalInf(A) or IsDecimalInf(B) then
  begin
    if IsDecimalInf(A) and IsDecimalInf(B) then
    begin
      if A.Negative = B.Negative then
        Result := 0
      else if A.Negative then
        Result := -1
      else
        Result := 1;
      Exit;
    end;
    if IsDecimalInf(A) then
    begin
      if A.Negative then
        Result := -1
      else
        Result := 1;
      Exit;
    end;
    if B.Negative then
      Result := 1
    else
      Result := -1;
    Exit;
  end;
  SA := DecimalSign(A);
  SB := DecimalSign(B);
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
  EA := A.Exp;
  EB := B.Exp;
  CA := A.Coeff;
  CB := B.Coeff;
  if EA > EB then
    CA := BigMul(CA, BigPow(BigFromInt64(10), UInt64(EA - EB)))
  else if EB > EA then
    CB := BigMul(CB, BigPow(BigFromInt64(10), UInt64(EB - EA)));
  C := BigCompare(CA, CB);
  if SA < 0 then
    C := -C;
  Result := C;
end;

function DecimalEqual(const A, B: TDecimal): Boolean;
begin
  Result := DecimalCompare(A, B) = 0;
end;

function DecimalNeg(const A: TDecimal): TDecimal;
begin
  Result := A;
  if not BigIsZero(Result.Coeff) then
    Result.Negative := not Result.Negative;
end;

function DecimalAbs(const A: TDecimal): TDecimal;
begin
  Result := A;
  Result.Negative := False;
end;

// ---- Exact alignment helpers -----------------------------------------------------------

procedure AlignExponents(const A, B: TDecimal;
  out CA, CB: TBigNum; out E: Int64);
begin
  if A.Exp < B.Exp then
  begin
    E := A.Exp;
    CA := A.Coeff;
    CB := BigMul(B.Coeff, Pow10Big(B.Exp - A.Exp));
  end
  else
  begin
    E := B.Exp;
    CA := BigMul(A.Coeff, Pow10Big(A.Exp - B.Exp));
    CB := B.Coeff;
  end;
end;

procedure ApplyContext(var D: TDecimal; const Ctx: TDecimalContext);
begin
  RoundToPrec(D.Coeff, D.Exp, Ctx.Prec, Ctx.Rounding, D.Negative);
  if BigIsZero(D.Coeff) then
    D.Negative := False;
end;

// ---- Arithmetic -------------------------------------------------------------------------

function DecimalAddCtx(const A, B: TDecimal;
  const Ctx: TDecimalContext): TDecimal;
var
  CA, CB, Mag: TBigNum;
  E: Int64;
  Neg: Boolean;
  Cmp: Integer;
begin
  if IsDecimalNaN(A) or IsDecimalNaN(B) or
      IsDecimalInf(A) or IsDecimalInf(B) then
    raise EDecimalError.Create('Invalid operation');
  AlignExponents(A, B, CA, CB, E);
  if A.Negative = B.Negative then
  begin
    Mag := BigAdd(CA, CB);
    Neg := A.Negative;
  end
  else
  begin
    Cmp := BigCompare(CA, CB);
    if Cmp = 0 then
    begin
      Result := MakeDecimal(False, BigFromInt64(0), E);
      ApplyContext(Result, Ctx);
      Exit;
    end;
    if Cmp > 0 then
    begin
      Mag := BigSub(CA, CB);
      Neg := A.Negative;
    end
    else
    begin
      Mag := BigSub(CB, CA);
      Neg := B.Negative;
    end;
  end;
  Result := MakeDecimal(Neg, Mag, E);
  ApplyContext(Result, Ctx);
end;

function DecimalAdd(const A, B: TDecimal): TDecimal;
begin
  Result := DecimalAddCtx(A, B, DefaultDecimalContext);
end;

function DecimalSubCtx(const A, B: TDecimal;
  const Ctx: TDecimalContext): TDecimal;
begin
  Result := DecimalAddCtx(A, DecimalNeg(B), Ctx);
end;

function DecimalSub(const A, B: TDecimal): TDecimal;
begin
  Result := DecimalSubCtx(A, B, DefaultDecimalContext);
end;

function DecimalMulCtx(const A, B: TDecimal;
  const Ctx: TDecimalContext): TDecimal;
begin
  if IsDecimalNaN(A) or IsDecimalNaN(B) or
      IsDecimalInf(A) or IsDecimalInf(B) then
    raise EDecimalError.Create('Invalid operation');
  Result := MakeDecimal(A.Negative xor B.Negative,
    BigMul(A.Coeff, B.Coeff), A.Exp + B.Exp);
  ApplyContext(Result, Ctx);
end;

function DecimalMul(const A, B: TDecimal): TDecimal;
begin
  Result := DecimalMulCtx(A, B, DefaultDecimalContext);
end;

procedure StripTrailingZeros(var Coeff: TBigNum; var Exp: Int64);
var
  Q, R: TBigNum;
begin
  if BigIsZero(Coeff) then
    Exit;
  while True do
  begin
    BigFloorDivMod(Coeff, BigFromInt64(10), Q, R);
    if not BigIsZero(R) then
      Break;
    Coeff := Q;
    Inc(Exp);
  end;
end;

function DecimalDivCtx(const A, B: TDecimal;
  const Ctx: TDecimalContext): TDecimal;
var
  Scale, DigitsNow, Iter: Int64;
  Num, Den, Q, R, Kept, DropDigit: TBigNum;
  Exp: Int64;
  Neg: Boolean;
  Up: Boolean;
  Sticky: Boolean;
begin
  if IsDecimalNaN(B) or IsDecimalNaN(A) then
    raise EDecimalError.Create('Invalid operation');
  if IsDecimalInf(B) or IsDecimalInf(A) then
    raise EDecimalError.Create('Invalid operation');
  if BigIsZero(B.Coeff) then
    raise EDecimalError.Create('division by zero');
  if BigIsZero(A.Coeff) then
  begin
    Result.Negative := A.Negative xor B.Negative;
    Result.Coeff := BigFromInt64(0);
    Result.Exp := 0;
    Exit;
  end;
  Neg := A.Negative xor B.Negative;
  Sticky := False;
  { Scale so the truncated quotient has Prec+1 digits, keeping the
    remainder as sticky for exact rounding. }
  Scale := (Int64(Ctx.Prec) + 1) -
    (Length(BigToString(A.Coeff)) - Length(BigToString(B.Coeff)));
  Num := A.Coeff;
  Den := B.Coeff;
  if Scale >= 0 then
    Num := BigMul(Num, Pow10Big(Scale))
  else
    Den := BigMul(Den, Pow10Big(-Scale));
  BigFloorDivMod(Num, Den, Q, R);
  Iter := 0;
  while Length(BigToString(Q)) < Int64(Ctx.Prec) + 1 do
  begin
    Num := BigMul(Num, BigFromInt64(10));
    Inc(Scale);
    BigFloorDivMod(Num, Den, Q, R);
    Inc(Iter);
    if Iter > 4 then
      Break;
  end;
  while Length(BigToString(Q)) > Int64(Ctx.Prec) + 1 do
  begin
    Den := BigMul(Den, BigFromInt64(10));
    Dec(Scale);
    BigFloorDivMod(Num, Den, Q, R);
    Inc(Iter);
    if Iter > 4 then
      Break;
  end;
  Sticky := (Sticky) or (not BigIsZero(R));
  BigFloorDivMod(Q, BigFromInt64(10), Kept, DropDigit);
  Exp := A.Exp - B.Exp - Scale + 1;
  Up := False;
  case Ctx.Rounding of
    drHalfEven:
      Up := (BigCompare(DropDigit, BigFromInt64(5)) > 0) or
        ((BigEqual(DropDigit, BigFromInt64(5))) and
        (Sticky or ((Length(Kept.Limbs) > 0) and
        ((Kept.Limbs[0] and 1) <> 0))));
    drHalfUp:
      Up := BigCompare(DropDigit, BigFromInt64(5)) >= 0;
    drHalfDown:
      Up := BigCompare(DropDigit, BigFromInt64(5)) > 0;
    drDown:
      Up := False;
    drUp:
      Up := (not BigIsZero(DropDigit)) or Sticky;
    drFloor:
      Up := Neg and ((not BigIsZero(DropDigit)) or Sticky);
    drCeiling:
      Up := (not Neg) and ((not BigIsZero(DropDigit)) or Sticky);
  end;
  if Up then
    Kept := BigAdd(Kept, BigFromInt64(1));
  Result := MakeDecimal(Neg, Kept, Exp);
  if BigIsZero(R) and (not Up) then
    StripTrailingZeros(Result.Coeff, Result.Exp);
  if Length(BigToString(Kept)) > Int64(Ctx.Prec) then
  begin
    BigFloorDivMod(Kept, BigFromInt64(10), Kept, DropDigit);
    Result.Coeff := Kept;
    Result.Exp := Result.Exp + 1;
  end;
end;

function DecimalDiv(const A, B: TDecimal): TDecimal;
begin
  Result := DecimalDivCtx(A, B, DefaultDecimalContext);
end;

// ---- Integer square root (for DecimalSqrt) ----------------------------------------------

function BigIsqrt(const A: TBigNum): TBigNum;
var
  X, Y, Q, R: TBigNum;
  Tmp: TBigNum;
begin
  if BigIsZero(A) then
  begin
    Result := BigZero;
    Exit;
  end;
  X := BigShl(BigFromInt64(1), UInt32((BigBitLength(A) + 1) div 2));
  while True do
  begin
    BigFloorDivMod(A, X, Q, R);
    Y := BigShr(BigAdd(X, Q), 1);
    if BigCompare(Y, X) >= 0 then
    begin
      Result := X;
      Exit;
    end;
    X := Y;
  end;
end;

function DecimalSqrtCtx(const A: TDecimal;
  const Ctx: TDecimalContext): TDecimal;
var
  Coeff: TBigNum;
  E: Int64;
  S: Int64;
  N, Root, Rem2: TBigNum;
  DigitsRoot, DigitsCoeff, Shift: Int64;
  Rtmp: TBigNum;
  Kept, Dropped, QD: TBigNum;
  Sticky: Boolean;
  Up: Boolean;
begin
  if IsDecimalNaN(A) then
    raise EDecimalError.Create('Invalid operation');
  if IsDecimalInf(A) then
  begin
    if A.Negative then
      raise EDecimalError.Create('sqrt of negative number');
    Result := A;
    Exit;
  end;
  if A.Negative and (not BigIsZero(A.Coeff)) then
    raise EDecimalError.Create('sqrt of negative number');
  if BigIsZero(A.Coeff) then
  begin
    Result := MakeDecimal(False, BigFromInt64(0), 0);
    Exit;
  end;
  Coeff := A.Coeff;
  E := A.Exp;
  if (E mod 2) <> 0 then
  begin
    Coeff := BigMul(Coeff, BigFromInt64(10));
    E := E + 1;
  end;
  { Choose Shift (total exponent applied to Coeff, even) so that
    N = Coeff * 10^Shift has 2*(Prec+1) digits; S = (Shift-E)/2 tracks
    the result exponent (Result.Exp = 1-S). Negative Shift divides
    (truncation loses only guard digits beyond Prec+1). }
  DigitsCoeff := Length(BigToString(Coeff));
  Shift := 2 * (Int64(Ctx.Prec) + 1) - DigitsCoeff;
  if (Shift mod 2) <> 0 then
    Inc(Shift);
  S := (Shift - E) div 2;
  while True do
  begin
    if Shift >= 0 then
      N := BigMul(Coeff, Pow10Big(Shift))
    else
    begin
      BigFloorDivMod(Coeff, Pow10Big(-Shift), N, Rtmp);
    end;
    Root := BigIsqrt(N);
    DigitsRoot := Length(BigToString(Root));
    if DigitsRoot = Int64(Ctx.Prec) + 1 then
      Break;
    if DigitsRoot < Int64(Ctx.Prec) + 1 then
    begin
      Inc(S);
      Shift := Shift + 2;
    end
    else
    begin
      Dec(S);
      Shift := Shift - 2;
    end;
  end;
  Rem2 := BigSub(N, BigMul(Root, Root));
  Sticky := not BigIsZero(Rem2);
  BigFloorDivMod(Root, BigFromInt64(10), Kept, Dropped);
  Up := False;
  case Ctx.Rounding of
    drHalfEven:
      Up := (BigCompare(Dropped, BigFromInt64(5)) > 0) or
        ((BigEqual(Dropped, BigFromInt64(5)) and
        ((Sticky) or ((Kept.Limbs[0] and 1) <> 0))));
    drHalfUp:
      Up := (BigCompare(Dropped, BigFromInt64(5)) > 0) or
        ((BigEqual(Dropped, BigFromInt64(5))));
    drHalfDown:
      Up := BigCompare(Dropped, BigFromInt64(5)) > 0;
    drDown:
      Up := False;
    drUp:
      Up := (not BigIsZero(Dropped)) or Sticky;
    drFloor:
      Up := False;
    drCeiling:
      Up := (not BigIsZero(Dropped)) or Sticky;
  end;
  if Up then
    Kept := BigAdd(Kept, BigFromInt64(1));
  Result := MakeDecimal(False, Kept, 1 - S);
  if BigIsZero(Rem2) and (not Up) then
    StripTrailingZeros(Result.Coeff, Result.Exp);
  { Kept may have gained a digit making it Prec+1 digits; trim once. }
  if Length(BigToString(Kept)) > Int64(Ctx.Prec) then
  begin
    BigFloorDivMod(Kept, BigFromInt64(10), QD, Dropped);
    Kept := QD;
    Result.Coeff := Kept;
    Result.Exp := Result.Exp + 1;
    if BigIsZero(Rem2) and (not Up) then
      StripTrailingZeros(Result.Coeff, Result.Exp);
  end;
end;

function DecimalSqrt(const A: TDecimal): TDecimal;
begin
  Result := DecimalSqrtCtx(A, DefaultDecimalContext);
end;

// ---- Normalize / quantize / integral -------------------------------------------------------

function DecimalNormalizeCtx(const A: TDecimal;
  const Ctx: TDecimalContext): TDecimal;
var
  Q, R: TBigNum;
begin
  Result := A;
  ApplyContext(Result, Ctx);
  if BigIsZero(Result.Coeff) then
  begin
    Result.Exp := 0;
    Result.Negative := False;
    Exit;
  end;
  while True do
  begin
    BigFloorDivMod(Result.Coeff, BigFromInt64(10), Q, R);
    if not BigIsZero(R) then
      Break;
    Result.Coeff := Q;
    Result.Exp := Result.Exp + 1;
  end;
end;

function DecimalNormalize(const A: TDecimal): TDecimal;
begin
  Result := DecimalNormalizeCtx(A, DefaultDecimalContext);
end;

function RoundToExponent(const A: TDecimal; TargetExp: Int64;
  Mode: TDecimalRounding): TDecimal;
var
  Drop: Int64;
  Divisor, Q, R, DoubleR: TBigNum;
  Up: Boolean;
begin
  if A.Exp >= TargetExp then
  begin
    Result.Negative := A.Negative;
    Result.Coeff := BigMul(A.Coeff, Pow10Big(A.Exp - TargetExp));
    Result.Exp := TargetExp;
    Exit;
  end;
  Drop := TargetExp - A.Exp;
  Divisor := Pow10Big(Drop);
  BigFloorDivMod(A.Coeff, Divisor, Q, R);
  DoubleR := BigAdd(R, R);
  Up := False;
  case Mode of
    drHalfEven:
      Up := (BigCompare(DoubleR, Divisor) > 0) or
        ((BigCompare(DoubleR, Divisor) = 0) and
        ((Q.Limbs[0] and 1) <> 0));
    drHalfUp:
      Up := BigCompare(DoubleR, Divisor) >= 0;
    drHalfDown:
      Up := BigCompare(DoubleR, Divisor) > 0;
    drDown:
      Up := False;
    drUp:
      Up := not BigIsZero(R);
    drFloor:
      Up := A.Negative and (not BigIsZero(R));
    drCeiling:
      Up := (not A.Negative) and (not BigIsZero(R));
  end;
  if Up then
    Q := BigAdd(Q, BigFromInt64(1));
  Result.Negative := A.Negative and (not BigIsZero(Q));
  Result.Coeff := Q;
  Result.Exp := TargetExp;
end;

function DecimalQuantize(const A, ExponentRef: TDecimal;
  const Ctx: TDecimalContext): TDecimal;
begin
  Result := RoundToExponent(A, ExponentRef.Exp, Ctx.Rounding);
  if Length(BigToString(BigAbs(Result.Coeff))) > Int64(Ctx.Prec) then
    raise EDecimalError.Create(
      'quantize result has too many digits for the context precision');
end;

function DecimalToIntegral(const A: TDecimal;
  Mode: TDecimalRounding): TDecimal;
begin
  Result := RoundToExponent(A, 0, Mode);
end;

function DecimalToIntegralCtx(const A: TDecimal;
  const Ctx: TDecimalContext): TDecimal;
begin
  Result := RoundToExponent(A, 0, Ctx.Rounding);
  ApplyContext(Result, Ctx);
end;

function DecimalTrunc(const A: TDecimal): TDecimal;
begin
  Result := RoundToExponent(A, 0, drDown);
end;

function DecimalToDouble(const A: TDecimal): Double;
var
  F: TFraction;
begin
  { exact via Fraction scaling path }
  F.Num := A.Coeff;
  if A.Negative then
    F.Num := BigNeg(F.Num);
  if A.Exp >= 0 then
  begin
    F.Num := BigMul(F.Num, BigPow(BigFromInt64(10), UInt64(A.Exp)));
    F.Den := BigFromInt64(1);
  end
  else
  begin
    F.Den := BigPow(BigFromInt64(10), UInt64(-A.Exp));
  end;
  Result := FractionToDouble(F);
end;

end.
