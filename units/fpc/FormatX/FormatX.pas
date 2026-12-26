unit FormatX;

{ FormatX - string building and formatting helpers (own infrastructure).

  A chunked string builder, Python-style padding/join/repeat helpers,
  and a printf-style (%) formatting subset with CPython semantics for
  the supported conversions. This is the string-building layer the
  larger stack sits on (PLAN Field A own infrastructure); it is
  original project work (MIT), with behaviour following CPython's
  documented str.ljust/rjust/center, str.join, and %-formatting.

  v0.1 scope / documented adaptations:
    - Percent formatting supports %s %d %i %f %e %g %x %X %c %% with
      flags '-', '0', '+', ' ', '#' (only as they affect the conversion,
      notably %#x), width, and precision. '*' width, mapping keys
      %(name)s, and %r/%a repr conversions are out of scope (raise).
    - Arguments are typed TFormatArg values (FmtStr/FmtInt/FmtFloat/
      FmtChar) instead of Python's dynamic tuple.
    - %s of a float argument formats like Python str(float) via the
      'g' conversion path (shortest-roundtrip repr is Json's job).
    - Builder float appends use %.15g formatting.
    - Error messages approximate CPython's TypeError/ValueError texts;
      all raise EFormatError.

  Golden values in the test runner come from real CPython 3 output
  (run 2026-12-06).

  Layers: this unit is entirely portable core. Down-port seams:
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  EFormatError = class(EArgumentException);

  { Shared doubling-buffer builder (PyTypes); alias keeps the public name. }
  TStringBuilder = PyTypes.TStringBuilder;

  TFormatArgKind = (faString, faInt, faFloat, faChar);
  TFormatArg = record
    Kind: TFormatArgKind;
    S: string;
    I: Int64;
    F: Double;
    C: Char;
  end;

{ ---- String builder ---- }
function SBCreate: TStringBuilder;
procedure SBAppend(var B: TStringBuilder; const Text: string);
procedure SBAppendChar(var B: TStringBuilder; Ch: Char);
procedure SBAppendInt(var B: TStringBuilder; Value: Int64);
procedure SBAppendFloat(var B: TStringBuilder; Value: Double);
procedure SBAppendLine(var B: TStringBuilder; const Text: string);
procedure SBReset(var B: TStringBuilder);
function SBLength(const B: TStringBuilder): Integer;
function SBToString(const B: TStringBuilder): string;

{ ---- Padding / repeat / join (Python str semantics) ---- }
function FormatRepeat(const S: string; Count: Integer): string;
function FormatPadLeft(const S: string; Width: Integer;
  PadChar: Char): string;   { Python str.rjust }
function FormatPadRight(const S: string; Width: Integer;
  PadChar: Char): string;   { Python str.ljust }
function FormatPadCenter(const S: string; Width: Integer;
  PadChar: Char): string;   { Python str.center }
function FormatJoin(const Parts: array of string;
  const Sep: string): string;

{ ---- Percent formatting ---- }
function FmtStr(const S: string): TFormatArg;
function FmtInt(Value: Int64): TFormatArg;
function FmtFloat(Value: Double): TFormatArg;
function FmtChar(Ch: Char): TFormatArg;
function FormatPercent(const Fmt: string;
  const Args: array of TFormatArg): string;

{ Exact float cores (round-half-even on the exact binary value, as
  in CPython float formatting). Prec < 0 means the Python default
  (6). Shared with Logging, which delegates its float cores here. }
function FormatFloatFixed(F: Double; Prec: Integer;
  Alt: Boolean): string;
function FormatFloatExp(F: Double; Prec: Integer;
  Upper, Alt: Boolean): string;
function FormatFloatGeneral(F: Double; Prec: Integer;
  Upper, Alt: Boolean): string;

implementation

uses
  BigNum, Json;

{ ---- Private helpers ---- }

function IsDigit(Ch: Char): Boolean;
begin
  Result := (Ch >= '0') and (Ch <= '9');
end;

{ ---- String builder ---- }

function SBCreate: TStringBuilder;
begin
  { this unit keeps its own names, but the work is done in PyTypes }
  Result := PyTypes.SBCreate;
end;

procedure SBAppend(var B: TStringBuilder; const Text: string);
begin
  PyTypes.SBAppend(B, Text);
end;

procedure SBAppendChar(var B: TStringBuilder; Ch: Char);
begin
  PyTypes.SBAppendChar(B, Ch);
end;

procedure SBAppendInt(var B: TStringBuilder; Value: Int64);
begin
  PyTypes.SBAppend(B, IntToStr(Value));
end;

procedure SBAppendFloat(var B: TStringBuilder; Value: Double);
begin
  { always with a dot, whatever the country of the user }
  SBAppend(B, Format('%.15g', [Value], PyTypes.InvariantFloatSettings));
end;

procedure SBAppendLine(var B: TStringBuilder; const Text: string);
begin
  SBAppend(B, Text);
  SBAppend(B, #10);
end;

procedure SBReset(var B: TStringBuilder);
begin
  PyTypes.SBReset(B);
end;

function SBLength(const B: TStringBuilder): Integer;
begin
  Result := PyTypes.SBLength(B);
end;

function SBToString(const B: TStringBuilder): string;
begin
  Result := PyTypes.SBToString(B);
end;

{ ---- Padding / repeat / join ---- }

function FormatRepeat(const S: string; Count: Integer): string;
var
  I: Integer;
begin
  Result := '';
  if Count <= 0 then
    Exit;
  for I := 1 to Count do
    Result := Result + S;
end;

function FormatPadLeft(const S: string; Width: Integer;
  PadChar: Char): string;
{ the width counts bytes }
var
  Pad: Integer;
begin
  if Length(S) >= Width then
    Exit(S);
  Pad := Width - Length(S);
  Result := FormatRepeat(PadChar, Pad) + S;
end;

function FormatPadRight(const S: string; Width: Integer;
  PadChar: Char): string;
var
  Pad: Integer;
begin
  if Length(S) >= Width then
    Exit(S);
  Pad := Width - Length(S);
  Result := S + FormatRepeat(PadChar, Pad);
end;

function FormatPadCenter(const S: string; Width: Integer;
  PadChar: Char): string;
var
  Marg, LeftPad: Integer;
begin
  if Length(S) >= Width then
    Exit(S);
  { the blanks that are missing }
  Marg := Width - Length(S);
  { CPython str.center: left = marg//2 + (marg & width & 1) }
  LeftPad := Marg div 2 + (Marg and Width and 1);
  Result := FormatRepeat(PadChar, LeftPad) + S +
    FormatRepeat(PadChar, Marg - LeftPad);
end;

function FormatJoin(const Parts: array of string;
  const Sep: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Parts) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + Parts[I];
  end;
end;

{ ---- Percent formatting ---- }

{ only the field of its kind is used }
function FmtStr(const S: string): TFormatArg;
begin
  Result.Kind := faString;
  Result.S := S;
  Result.I := 0;
  Result.F := 0.0;
  Result.C := #0;
end;

function FmtInt(Value: Int64): TFormatArg;
begin
  Result.Kind := faInt;
  Result.S := '';
  Result.I := Value;
  Result.F := 0.0;
  Result.C := #0;
end;

function FmtFloat(Value: Double): TFormatArg;
begin
  Result.Kind := faFloat;
  Result.S := '';
  Result.I := 0;
  Result.F := Value;
  Result.C := #0;
end;

function FmtChar(Ch: Char): TFormatArg;
begin
  Result.Kind := faChar;
  Result.S := '';
  Result.I := 0;
  Result.F := 0.0;
  Result.C := Ch;
end;

function IsNumericConv(Conv: Char): Boolean;
begin
  Result := Conv in ['d', 'i', 'f', 'e', 'E', 'g', 'G', 'x', 'X'];
end;


function ExpSuffix(Exp: Integer; Upper: Boolean): string;
var
  Digits: string;
begin
  Digits := IntToStr(Abs(Exp));
  { at least two digits }
  if Length(Digits) < 2 then
    Digits := '0' + Digits;
  if Upper then
    Result := 'E'
  else
    Result := 'e';
  if Exp < 0 then
    Result := Result + '-'
  else
    { the sign is always there }
    Result := Result + '+';
  Result := Result + Digits;
end;

procedure ExactDecompose(F: Double; out Neg: Boolean;
  out Mant: UInt64; out Exp2: Integer);
var
  Bits: Int64;
  ExpField: Integer;
begin
  { the bits of the number, not its value }
  Move(F, Bits, SizeOf(Bits));
  Neg := Bits < 0;
  ExpField := Integer((UInt64(Bits) shr 52) and $7FF);
  { a number close to zero, without the hidden bit }
  if ExpField = 0 then
  begin
    Mant := UInt64(Bits and $FFFFFFFFFFFFF);
    Exp2 := -1074;
  end
  else
  begin
    { all others have a first bit that is not stored }
    Mant := UInt64($10000000000000) or UInt64(Bits and $FFFFFFFFFFFFF);
    Exp2 := ExpField - 1023 - 52;
  end;
end;

{ round(|F| * 10^Scale10) with round-half-even on the exact binary
  value (Python float formatting semantics), returned as digits. }
function ExactRoundScaledAbs(F: Double; Scale10: Integer): string;
var
  Neg: Boolean;
  Mant: UInt64;
  E2, E: Integer;
  Num, Den, Q, R, TwoR, Q2, R2: TBigNum;
  Cmp: Integer;
begin
  ExactDecompose(F, Neg, Mant, E2);
  { a fraction of two whole numbers, so nothing is lost }
  Num := BigFromUInt64(Mant);
  Den := BigFromInt64(1);
  { ten is five times two, and the twos are added as shifts below }
  if Scale10 >= 0 then
    Num := BigMul(Num, BigPow(BigFromInt64(5), UInt64(Scale10)))
  else
    Den := BigMul(Den, BigPow(BigFromInt64(5), UInt64(-Scale10)));
  { the twos of the number and of the power of ten together }
  E := E2 + Scale10;
  if E >= 0 then
    Num := BigShl(Num, UInt32(E))
  else
    Den := BigShl(Den, UInt32(-E));
  { the whole part and the rest }
  BigFloorDivMod(Num, Den, Q, R);
  { twice the rest against the divisor tells if it is above one half }
  TwoR := BigAdd(R, R);
  Cmp := BigCompare(TwoR, Den);
  if Cmp > 0 then
    Q := BigAdd(Q, BigFromInt64(1))
  else if Cmp = 0 then
  begin
    { tie: round to even }
    BigFloorDivMod(Q, BigFromInt64(2), Q2, R2);
    if not BigIsZero(R2) then
      Q := BigAdd(Q, BigFromInt64(1));
  end;
  Result := BigToString(Q);
end;

{ -1/0/1 comparing |F| with 10^Exp10, exact }
function ExactComparePow10(F: Double; Exp10: Integer): Integer;
var
  Neg: Boolean;
  Mant: UInt64;
  E2: Integer;
  NumV, DenV, NumP, DenP, Left, Right: TBigNum;
begin
  ExactDecompose(F, Neg, Mant, E2);
  { the number as a fraction }
  NumV := BigFromUInt64(Mant);
  DenV := BigFromInt64(1);
  if E2 >= 0 then
    NumV := BigShl(NumV, UInt32(E2))
  else
    DenV := BigShl(DenV, UInt32(-E2));
  { the power of ten as a fraction, from fives and twos }
  NumP := BigFromInt64(1);
  DenP := BigFromInt64(1);
  if Exp10 >= 0 then
  begin
    NumP := BigMul(NumP, BigPow(BigFromInt64(5), UInt64(Exp10)));
    NumP := BigShl(NumP, UInt32(Exp10));
  end
  else
  begin
    DenP := BigMul(DenP, BigPow(BigFromInt64(5), UInt64(-Exp10)));
    DenP := BigShl(DenP, UInt32(-Exp10));
  end;
  { compare across, which needs no division }
  Left := BigMul(NumV, DenP);
  Right := BigMul(NumP, DenV);
  Result := BigCompare(Left, Right);
end;

function ExactSignBit(F: Double): Boolean;
var
  Bits: Int64;
begin
  { the bit also tells -0 from 0 }
  Move(F, Bits, SizeOf(Bits));
  Result := Bits < 0;
end;

{ Fast path for %f: compute round(|F| * 10^Prec) in Extended
  arithmetic, rounding half-up on the Extended product, but only
  when the fractional part is safely away from the .5 tie boundary
  (tolerance ~20000x the 80-bit Extended multiplication error
  bound); near ties (and large magnitudes) the exact BigNum path
  decides. Returns False to request the exact path.
  Platform gate: on targets where Extended is just Double
  (Apple Silicon, 64-bit Windows, ARM Linux) the Extended product
  has no extra precision and the margin argument collapses, so
  the fast path is disabled there and the exact path always runs. }
function TryFastFixedDigits(F: Double; Prec: Integer;
  out Digits: string; out Neg: Boolean): Boolean;
var
  A, Scaled, Frac, Pow10E: Extended;
  IntPart: Int64;
  Rounded: UInt64;
  I: Integer;
begin
  Result := False;
{$IFNDEF CPUX86}
{$IFNDEF CPUX86_64}
  { Extended == Double on this platform: no fast path }
  Exit;
{$ENDIF}
{$ENDIF}
  if (Prec < 0) or (Prec > 15) then
    Exit;
  Neg := ExactSignBit(F);
  { the sign was taken already }
  A := Abs(F);
  Pow10E := 1.0;
  for I := 1 to Prec do
    Pow10E := Pow10E * 10.0;
  Scaled := Extended(A) * Pow10E;
  { also False for values that are not a number }
  if not (Scaled <= 1.0e16) then
    Exit;
  IntPart := Int64(Trunc(Scaled));
  Frac := Scaled - Extended(IntPart);
  if Abs(Frac - 0.5) <= Scaled * 1.0e-15 + 1.0e-12 then
    Exit;  { near a tie: exact path decides }
  Rounded := UInt64(IntPart);
  if Frac > 0.5 then
    Inc(Rounded);
  Digits := IntToStr(Rounded);
  Result := True;
end;

{ the texts for infinity and NaN, which have no digits }
function NonFiniteText(F: Double; Upper: Boolean; out S: string): Boolean;
var
  Bits: QWord;
begin
  S := '';
  Move(F, Bits, SizeOf(Bits));
  { the exponent is all ones for these }
  Result := ((Bits shr 52) and $7FF) = $7FF;
  if not Result then
    Exit;
  { NaN has bits behind the exponent; its sign is not shown }
  if (Bits and QWord($000FFFFFFFFFFFFF)) <> 0 then
    S := 'nan'
  else if (Bits shr 63) <> 0 then
    S := '-inf'
  else
    S := 'inf';
  if Upper then
    S := UpperCase(S);
end;

function FormatFloatFixed(F: Double; Prec: Integer; Alt: Boolean): string;
var
  Digits, IntPart, FracPart: string;
  Neg: Boolean;
  PadZeros: Integer;
begin
  if NonFiniteText(F, False, Result) then
    Exit;
  { six digits unless the caller says something else }
  if Prec < 0 then
    Prec := 6;
  { the exact way is slow, so try the fast one first }
  if not TryFastFixedDigits(F, Prec, Digits, Neg) then
  begin
    Neg := ExactSignBit(F);
    Digits := ExactRoundScaledAbs(F, Prec);
  end;
  if Prec > 0 then
  begin
    { the last digits stand after the point }
    if Length(Digits) > Prec then
    begin
      IntPart := Copy(Digits, 1, Length(Digits) - Prec);
      FracPart := Copy(Digits, Length(Digits) - Prec + 1, Prec);
    end
    { the number is below 1, so zeros are missing in front }
    else
    begin
      IntPart := '0';
      PadZeros := Prec + 1 - Length(Digits);
      FracPart := StringOfChar('0', PadZeros) + Digits;
      if Length(FracPart) > Prec then
        FracPart := Copy(FracPart, Length(FracPart) - Prec + 1, Prec);
    end;
    Result := IntPart + '.' + FracPart;
  end
  else
  begin
    Result := Digits;
    { the point stays, though nothing follows }
    if Alt then
      Result := Result + '.';
  end;
  if Neg then
    Result := '-' + Result;
end;


{ Normalized significant digits (length Prec, first digit nonzero
  unless F is zero) and decimal exponent for round-half-even. }
procedure ExactSignificantDigits(F: Double; Prec: Integer;
  out Digits: string; out Exp10: Integer; out Neg: Boolean);
var
  A: Double;
begin
  Neg := ExactSignBit(F);
  A := Abs(F);
  { zero has no first digit }
  if A = 0 then
  begin
    Exp10 := 0;
    Digits := StringOfChar('0', Prec);
    Exit;
  end;
  Exp10 := 0;
  { look for the power of ten just below the number }
  while ExactComparePow10(A, Exp10 + 1) >= 0 do
    Inc(Exp10);
  while ExactComparePow10(A, Exp10) < 0 do
    Dec(Exp10);
  Digits := ExactRoundScaledAbs(A, Prec - 1 - Exp10);
  if Length(Digits) > Prec then
  begin
    { rounded up to a power of ten: 10.00.. -> 1.00.. with Exp+1 }
    Inc(Exp10);
    Digits := '1' + StringOfChar('0', Prec - 1);
  end
  else if Length(Digits) < Prec then
    Digits := Digits + StringOfChar('0', Prec - Length(Digits));
end;

function FormatFloatExp(F: Double; Prec: Integer; Upper, Alt: Boolean): string;
var
  Digits: string;
  Exp10: Integer;
  Neg: Boolean;
  MantStr: string;
begin
  if NonFiniteText(F, Upper, Result) then
    Exit;
  { six digits unless the caller says something else }
  if Prec < 0 then
    Prec := 6;
  { one digit more for the one before the point }
  ExactSignificantDigits(F, Prec + 1, Digits, Exp10, Neg);
  if Prec > 0 then
    MantStr := Copy(Digits, 1, 1) + '.' + Copy(Digits, 2, Prec)
  else
  begin
    MantStr := Copy(Digits, 1, 1);
    if Alt then
      MantStr := MantStr + '.';
  end;
  Result := MantStr + ExpSuffix(Exp10, Upper);
  if Neg then
    Result := '-' + Result;
end;

procedure ExactStripZeros(var S: string);
var
  I: Integer;
begin
  I := Length(S);
  while (I > 0) and (S[I] = '0') do
    Dec(I);
  S := Copy(S, 1, I);
end;

function FormatFloatGeneral(F: Double; Prec: Integer; Upper, Alt: Boolean): string;
var
  Digits, IntPart, FracPart, MantStr: string;
  Exp10, IntCount: Integer;
  Neg: Boolean;
begin
  if NonFiniteText(F, Upper, Result) then
    Exit;
  if Prec < 0 then
    Prec := 6;
  { no digit at all makes no sense here, so take one }
  if Prec <= 0 then
    Prec := 1;
  ExactSignificantDigits(F, Prec, Digits, Exp10, Neg);
  { very large and very small numbers }
  if (Exp10 < -4) or (Exp10 >= Prec) then
  begin
    { exponential form }
    MantStr := Copy(Digits, 1, 1);
    FracPart := Copy(Digits, 2, Length(Digits));
    { zeros at the end only with the sign # }
    if not Alt then
      ExactStripZeros(FracPart);
    if (FracPart <> '') or Alt then
      MantStr := MantStr + '.' + FracPart
    else if Alt then
      MantStr := MantStr + '.' + FracPart;
    if Prec = 1 then
    begin
      if Alt then
        MantStr := Copy(Digits, 1, 1) + '.';
    end;
    Result := MantStr + ExpSuffix(Exp10, Upper);
  end
  else
  begin
    { the digits before the point }
    IntCount := Exp10 + 1;
    { the number has no digits after the point }
    if IntCount >= Length(Digits) then
    begin
      IntPart := Digits + StringOfChar('0', IntCount - Length(Digits));
      FracPart := '';
    end
    else if IntCount > 0 then
    begin
      IntPart := Copy(Digits, 1, IntCount);
      FracPart := Copy(Digits, IntCount + 1, Length(Digits));
    end
    else
    { below 1, with zeros after the point }
    begin
      IntPart := '0';
      FracPart := StringOfChar('0', -IntCount) + Digits;
    end;
    if not Alt then
      ExactStripZeros(FracPart)
    else if FracPart = '' then
      FracPart := '';
    Result := IntPart;
    if FracPart <> '' then
      Result := Result + '.' + FracPart
    else if Alt then
      Result := Result + '.';
  end;
  if Neg then
    Result := '-' + Result;
end;

function FormatHexManual(Value: Int64; Upper: Boolean;
  Prec: Integer): string;
var
  Mag: UInt64;
  Digits: string;
  DigitVal: Integer;
begin
  { as in C, zero without any digit }
  if Value = 0 then
  begin
    if Prec = 0 then
      Exit('');
    Digits := '0';
  end
  else
  begin
    { the smallest number has no positive partner, so go the long way }
    if Value < 0 then
      Mag := UInt64(-(Value + 1)) + 1
    else
      Mag := UInt64(Value);
    { from the last digit to the first }
    Digits := '';
    while Mag > 0 do
    begin
      DigitVal := Integer(Mag mod 16);
      if DigitVal < 10 then
        Digits := Chr(Ord('0') + DigitVal) + Digits
      else if Upper then
        Digits := Chr(Ord('A') + DigitVal - 10) + Digits
      else
        Digits := Chr(Ord('a') + DigitVal - 10) + Digits;
      Mag := Mag div 16;
    end;
  end;
  { zeros in front, up to the number of digits }
  if Prec > Length(Digits) then
    while Length(Digits) < Prec do
      Digits := '0' + Digits;
  Result := Digits;
  if Value < 0 then
    Result := '-' + Result;
end;

{ Core conversion without width/alignment. Prec < 0 means unspecified. }
function ConvertCore(Conv: Char; const Arg: TFormatArg;
  Prec: Integer; AltForm: Boolean): string;  { entry point }
var
  Spec: string;
  Idx: Integer;
begin
  { the letter tells how to write the value }
  case Conv of
    's':
      begin
        { a value of any kind becomes a text }
        if Arg.Kind = faFloat then
          Result := PythonFloatRepr(Arg.F)
        else if Arg.Kind = faInt then
          Result := IntToStr(Arg.I)
        else if Arg.Kind = faChar then
          Result := Arg.C
        else
          Result := Arg.S;
        { here it is the longest text allowed }
        if Prec >= 0 then
          Result := Copy(Result, 1, Prec);
      end;
    'c':
      begin
        if Arg.Kind = faChar then
          Result := Arg.C
        { a whole number stands for the character with this code }
        else if Arg.Kind = faInt then
          Result := Chr(Arg.I)
        else
          raise EFormatError.Create(
            '%c requires a character or integer argument');
      end;
    'd', 'i':
      begin
        if (Arg.Kind <> faInt) and (Arg.Kind <> faFloat) then
          raise EFormatError.Create(
            '%d format: an integer is required, not str');
        { zeros in front, up to the number of digits }
        if Prec >= 0 then
          Spec := Format('%%.%dd', [Prec])
        else
          Spec := '%d';
        { the digits after the point are cut off }
        if Arg.Kind = faFloat then
          Result := Format(Spec, [Int64(Trunc(Arg.F))])
        else
          Result := Format(Spec, [Arg.I]);
        if AltForm then
          ; { '#' has no effect on %d }
      end;
    'x', 'X':
      begin
        if (Arg.Kind <> faInt) and (Arg.Kind <> faFloat) then
          raise EFormatError.Create(
            '%x format: an integer is required, not str');
        if Arg.Kind = faFloat then
          Result := FormatHexManual(Int64(Trunc(Arg.F)), Conv = 'X', Prec)
        else
          Result := FormatHexManual(Arg.I, Conv = 'X', Prec);
        if AltForm and (Arg.I <> 0) then
        begin
          { insert 0x/0X after any sign, as Python does (%#x of -1
            is '-0x1'); for zero Python still prints the prefix }
          if (Length(Result) > 0) and (Result[1] = '-') then
            Result := '-0' + Conv + Copy(Result, 2, Length(Result))
          else
            Result := '0' + Conv + Result;
        end
        else if AltForm then
        begin
          if Conv = 'X' then
            Result := '0X' + Result
          else
            Result := '0x' + Result;
        end;
      end;
    'f':
      begin
        if (Arg.Kind <> faFloat) and (Arg.Kind <> faInt) then
          raise EFormatError.Create('must be real number, not str');
        if Arg.Kind = faInt then
          Result := FormatFloatFixed(Double(Arg.I), Prec, AltForm)
        else
          Result := FormatFloatFixed(Arg.F, Prec, AltForm);
      end;
    'e', 'E':
      begin
        if (Arg.Kind <> faFloat) and (Arg.Kind <> faInt) then
          raise EFormatError.Create('must be real number, not str');
        if Arg.Kind = faInt then
          Result := FormatFloatExp(Double(Arg.I), Prec, Conv = 'E', AltForm)
        else
          Result := FormatFloatExp(Arg.F, Prec, Conv = 'E', AltForm);
      end;
    'g', 'G':
      begin
        if (Arg.Kind <> faFloat) and (Arg.Kind <> faInt) then
          raise EFormatError.Create('must be real number, not str');
        if Arg.Kind = faInt then
          Result := FormatFloatGeneral(Double(Arg.I), Prec, Conv = 'G', AltForm)
        else
          Result := FormatFloatGeneral(Arg.F, Prec, Conv = 'G', AltForm);
      end;
    else
      raise EFormatError.CreateFmt(
        'unsupported format character ''%s''', [Conv]);
  end;
end;

function ApplyWidth(const Core: string; Width: Integer;
  LeftAlign, ZeroPad: Boolean; IsNumeric: Boolean): string;
var
  Pad: Integer;
  PrefixLen: Integer;
begin
  if (Width < 0) or (Length(Core) >= Width) then
    Exit(Core);
  Pad := Width - Length(Core);
  { blanks after the value, even with the sign 0 }
  if LeftAlign then
    Result := Core + FormatRepeat(' ', Pad)
  else if ZeroPad and IsNumeric then
  begin
    { zeros go after any sign / 0x prefix }
    PrefixLen := 0;
    if (Length(Core) >= 1) and (Core[1] in ['-', '+', ' ']) then
      Inc(PrefixLen);
    if (Length(Core) >= PrefixLen + 2) and
        (Core[PrefixLen + 1] = '0') and
        ((Core[PrefixLen + 2] = 'x') or (Core[PrefixLen + 2] = 'X')) then
      Inc(PrefixLen, 2);
    Result := Copy(Core, 1, PrefixLen) +
      FormatRepeat('0', Pad) + Copy(Core, PrefixLen + 1, Length(Core));
  end
  else
    Result := FormatRepeat(' ', Pad) + Core;
end;

function FormatPercent(const Fmt: string;
  const Args: array of TFormatArg): string;
var
  B: TStringBuilder;
  I, ArgIndex, Width, Prec: Integer;
  Conv: Char;
  LeftAlign, ZeroPad, SignShow, SignSpace, AltForm: Boolean;
  Core: string;
  Arg: TFormatArg;
begin
  B := SBCreate;
  ArgIndex := 0;
  I := 1;
  while I <= Length(Fmt) do
  begin
    { plain text goes over as it is }
    if Fmt[I] <> '%' then
    begin
      SBAppendChar(B, Fmt[I]);
      Inc(I);
      Continue;
    end;
    Inc(I);
    if I > Length(Fmt) then
      raise EFormatError.Create('incomplete format');
    { two of them stand for one }
    if Fmt[I] = '%' then
    begin
      SBAppendChar(B, '%');
      Inc(I);
      Continue;
    end;
    if Fmt[I] = '(' then
      raise EFormatError.Create(
        'mapping-key percent formats are not supported');
    { the signs before the width, in any order }
    LeftAlign := False;
    ZeroPad := False;
    SignShow := False;
    SignSpace := False;
    AltForm := False;
    while (I <= Length(Fmt)) and (Fmt[I] in ['-', '0', '+', ' ', '#']) do
    begin
      case Fmt[I] of
        '-': LeftAlign := True;
        '0': ZeroPad := True;
        '+': SignShow := True;
        ' ': SignSpace := True;
        '#': AltForm := True;
      end;
      Inc(I);
    end;
    { -1 stands for no width }
    Width := -1;
    if (I <= Length(Fmt)) and IsDigit(Fmt[I]) then
    begin
      Width := 0;
      while (I <= Length(Fmt)) and IsDigit(Fmt[I]) do
      begin
        Width := Width * 10 + (Ord(Fmt[I]) - Ord('0'));
        Inc(I);
      end;
    end;
    { -1 stands for no number of digits }
    Prec := -1;
    if (I <= Length(Fmt)) and (Fmt[I] = '.') then
    begin
      Inc(I);
      { a point without digits means 0 }
      Prec := 0;
      while (I <= Length(Fmt)) and IsDigit(Fmt[I]) do
      begin
        Prec := Prec * 10 + (Ord(Fmt[I]) - Ord('0'));
        Inc(I);
      end;
    end;
    if I > Length(Fmt) then
      raise EFormatError.Create('incomplete format');
    Conv := Fmt[I];
    { the letter was the last sign of this part }
    Inc(I);
    { each part needs a value }
    if ArgIndex >= Length(Args) then
      raise EFormatError.Create('not enough arguments for format string');
    Arg := Args[ArgIndex];
    Inc(ArgIndex);

    Core := ConvertCore(Conv, Arg, Prec, AltForm);

    { sign flags for numeric conversions }
    if IsNumericConv(Conv) and (Length(Core) > 0) and
        (Core[1] <> '-') then
    begin
      if SignShow then
        Core := '+' + Core
      else if SignSpace then
        Core := ' ' + Core;
    end;
    { zero padding is ignored when left-aligned or precision given
      for integer conversions (C semantics, which CPython follows) }
    if LeftAlign then
      ZeroPad := False;
    if (Prec >= 0) and (Conv in ['d', 'i', 'x', 'X']) then
      ZeroPad := False;

    SBAppend(B, ApplyWidth(Core, Width, LeftAlign, ZeroPad,
      IsNumericConv(Conv)));
  end;
  { and each value needs a part }
  if ArgIndex < Length(Args) then
    raise EFormatError.Create(
      'not all arguments converted during string formatting');
  Result := SBToString(B);
end;

end.
