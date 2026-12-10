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

interface

uses
  SysUtils;

type
  EFormatError = class(EArgumentException);

  TStringBuilder = record
    Parts: array of string;
    TotalLength: Integer;
  end;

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

implementation

{ ---- Private helpers ---- }

function IsDigit(Ch: Char): Boolean;
begin
  Result := (Ch >= '0') and (Ch <= '9');
end;

{ ---- String builder ---- }

function SBCreate: TStringBuilder;
begin
  Result.Parts := nil;
  Result.TotalLength := 0;
end;

procedure SBAppend(var B: TStringBuilder; const Text: string);
begin
  if Text = '' then
    Exit;
  SetLength(B.Parts, Length(B.Parts) + 1);
  B.Parts[High(B.Parts)] := Text;
  Inc(B.TotalLength, Length(Text));
end;

procedure SBAppendChar(var B: TStringBuilder; Ch: Char);
begin
  SBAppend(B, Ch);
end;

procedure SBAppendInt(var B: TStringBuilder; Value: Int64);
begin
  SBAppend(B, IntToStr(Value));
end;

{ Locale-invariant float formatting: CPython %g/%f/%e always use '.'
  as the decimal separator, regardless of the system locale. }
function InvariantFloatSettings: TFormatSettings;
begin
  Result := DefaultFormatSettings;
  Result.DecimalSeparator := '.';
  Result.ThousandSeparator := #0;
end;

procedure SBAppendFloat(var B: TStringBuilder; Value: Double);
begin
  SBAppend(B, Format('%.15g', [Value], InvariantFloatSettings));
end;

procedure SBAppendLine(var B: TStringBuilder; const Text: string);
begin
  SBAppend(B, Text);
  SBAppend(B, #10);
end;

procedure SBReset(var B: TStringBuilder);
begin
  B.Parts := nil;
  B.TotalLength := 0;
end;

function SBLength(const B: TStringBuilder): Integer;
begin
  Result := B.TotalLength;
end;

function SBToString(const B: TStringBuilder): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(B.Parts) do
    Result := Result + B.Parts[I];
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


function Pow10Int(N: Integer): Int64;
var
  I: Integer;
begin
  Result := 1;
  for I := 1 to N do
    Result := Result * 10;
end;

function ExpSuffix(Exp: Integer; Upper: Boolean): string;
var
  Digits: string;
begin
  Digits := IntToStr(Abs(Exp));
  if Length(Digits) < 2 then
    Digits := '0' + Digits;
  if Upper then
    Result := 'E'
  else
    Result := 'e';
  if Exp < 0 then
    Result := Result + '-'
  else
    Result := Result + '+';
  Result := Result + Digits;
end;

{ Python/C %e conversion (manual; FPC Format %e precision semantics
  differ). Prec is digits after the decimal point. }
function FormatScientific(V: Double; Prec: Integer;
  Upper: Boolean): string;
var
  Exp, Guard, I: Integer;
  M: Double;
  Factor, R, IntPart, FracPart: Int64;
  FracStr: string;
begin
  if Prec < 0 then
    Prec := 6;
  if Prec > 15 then
    raise EFormatError.Create('format precision too large (max 15)');
  if V = 0.0 then
  begin
    Result := '0';
    if Prec > 0 then
    begin
      Result := Result + '.';
      for I := 1 to Prec do
        Result := Result + '0';
    end;
    Result := Result + ExpSuffix(0, Upper);
    Exit;
  end;
  M := Abs(V);
  Exp := 0;
  Guard := 0;
  while M >= 10.0 do
  begin
    M := M / 10.0;
    Inc(Exp);
    Inc(Guard);
    if Guard > 400 then
      Break;
  end;
  Guard := 0;
  while M < 1.0 do
  begin
    M := M * 10.0;
    Dec(Exp);
    Inc(Guard);
    if Guard > 400 then
      Break;
  end;
  Factor := Pow10Int(Prec);
  R := Round(M * Factor);
  if R >= Pow10Int(Prec + 1) then
  begin
    R := R div 10;
    Inc(Exp);
  end;
  IntPart := R div Factor;
  FracPart := R mod Factor;
  Result := '';
  if V < 0 then
    Result := '-';
  Result := Result + IntToStr(IntPart);
  if Prec > 0 then
  begin
    FracStr := IntToStr(FracPart);
    while Length(FracStr) < Prec do
      FracStr := '0' + FracStr;
    Result := Result + '.' + FracStr;
  end;
  Result := Result + ExpSuffix(Exp, Upper);
end;

function StripMantissaZeros(const S: string): string;
var
  EPos, DotPos: Integer;
  Mant, ExpPart: string;
begin
  Mant := S;
  ExpPart := '';
  if Length(S) >= 2 then
  begin
    { locate exponent marker by scan from the right }
    EPos := Length(S);
    while (EPos >= 1) and not (S[EPos] in ['e', 'E']) do
      Dec(EPos);
    if EPos >= 1 then
    begin
      Mant := Copy(S, 1, EPos - 1);
      ExpPart := Copy(S, EPos, Length(S));
    end;
  end;
  DotPos := Pos('.', Mant);
  if DotPos > 0 then
  begin
    while (Length(Mant) > 0) and (Mant[Length(Mant)] = '0') do
      Mant := Copy(Mant, 1, Length(Mant) - 1);
    if (Length(Mant) > 0) and (Mant[Length(Mant)] = '.') then
      Mant := Copy(Mant, 1, Length(Mant) - 1);
  end;
  Result := Mant + ExpPart;
end;

function FormatGeneral(V: Double; PrecIn: Integer;
  Upper, AltForm: Boolean): string;
var
  P, X, I: Integer;
  Sci: string;
  FixedPrec: Integer;
begin
  P := PrecIn;
  if P < 0 then
    P := 6;
  if P = 0 then
    P := 1;
  if V = 0.0 then
  begin
    if AltForm then
    begin
      Result := '0.';
      for I := 1 to P - 1 do
        Result := Result + '0';
    end
    else
      Result := '0';
    Exit;
  end;
  Sci := FormatScientific(V, P - 1, Upper);
  { parse exponent X from Sci }
  X := 0;
  I := Length(Sci);
  while (I >= 1) and not (Sci[I] in ['e', 'E']) do
    Dec(I);
  { Sci[I] is the marker; number follows with sign }
  if I >= 1 then
    X := StrToInt(Copy(Sci, I + 1, Length(Sci)));
  if (P > X) and (X >= -4) then
  begin
    FixedPrec := P - 1 - X;
    Result := Format('%' + '.' + IntToStr(FixedPrec) + 'f', [V],
      InvariantFloatSettings);
  end
  else
    Result := Sci;
  if not AltForm then
    Result := StripMantissaZeros(Result)
  else if Pos('.', Result) = 0 then
  begin
    { ensure a decimal point for %#g; insert before exponent }
    I := Length(Result);
    while (I >= 1) and not (Result[I] in ['e', 'E']) do
      Dec(I);
    if I >= 1 then
      Result := Copy(Result, 1, I - 1) + '.' +
        Copy(Result, I, Length(Result))
    else
      Result := Result + '.';
  end;
end;

function FormatHexManual(Value: Int64; Upper: Boolean;
  Prec: Integer): string;
var
  Mag: UInt64;
  Digits: string;
  DigitVal: Integer;
begin
  if Value = 0 then
  begin
    if Prec = 0 then
      Exit('');
    Digits := '0';
  end
  else
  begin
    if Value < 0 then
      Mag := UInt64(-(Value + 1)) + 1
    else
      Mag := UInt64(Value);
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
  case Conv of
    's':
      begin
        if Arg.Kind = faFloat then
          Result := Format('%g', [Arg.F], InvariantFloatSettings)
        else if Arg.Kind = faInt then
          Result := IntToStr(Arg.I)
        else if Arg.Kind = faChar then
          Result := Arg.C
        else
          Result := Arg.S;
        if Prec >= 0 then
          Result := Copy(Result, 1, Prec);
      end;
    'c':
      begin
        if Arg.Kind = faChar then
          Result := Arg.C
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
        if Prec >= 0 then
          Spec := Format('%%.%dd', [Prec])
        else
          Spec := '%d';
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
        if Prec >= 0 then
          Spec := Format('%%.%df', [Prec])
        else
          Spec := '%.6f';
        if Arg.Kind = faInt then
          Result := Format(Spec, [Double(Arg.I)], InvariantFloatSettings)
        else
          Result := Format(Spec, [Arg.F], InvariantFloatSettings);
        if AltForm and (Prec = 0) and (Pos('.', Result) = 0) then
          Result := Result + '.';
      end;
    'e', 'E':
      begin
        if (Arg.Kind <> faFloat) and (Arg.Kind <> faInt) then
          raise EFormatError.Create('must be real number, not str');
        if Arg.Kind = faInt then
          Result := FormatScientific(Double(Arg.I), Prec, Conv = 'E')
        else
          Result := FormatScientific(Arg.F, Prec, Conv = 'E');
        if AltForm and (Prec = 0) then
        begin
          { insert decimal point before exponent marker }
          Idx := Length(Result);
          while (Idx >= 1) and not (Result[Idx] in ['e', 'E']) do
            Dec(Idx);
          if Idx >= 1 then
            Result := Copy(Result, 1, Idx - 1) + '.' +
              Copy(Result, Idx, Length(Result));
        end;
      end;
    'g', 'G':
      begin
        if (Arg.Kind <> faFloat) and (Arg.Kind <> faInt) then
          raise EFormatError.Create('must be real number, not str');
        if Arg.Kind = faInt then
          Result := FormatGeneral(Double(Arg.I), Prec, Conv = 'G', AltForm)
        else
          Result := FormatGeneral(Arg.F, Prec, Conv = 'G', AltForm);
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
    if Fmt[I] <> '%' then
    begin
      SBAppendChar(B, Fmt[I]);
      Inc(I);
      Continue;
    end;
    Inc(I);
    if I > Length(Fmt) then
      raise EFormatError.Create('incomplete format');
    if Fmt[I] = '%' then
    begin
      SBAppendChar(B, '%');
      Inc(I);
      Continue;
    end;
    if Fmt[I] = '(' then
      raise EFormatError.Create(
        'mapping-key percent formats are not supported');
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
    Prec := -1;
    if (I <= Length(Fmt)) and (Fmt[I] = '.') then
    begin
      Inc(I);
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
    Inc(I);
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
  if ArgIndex < Length(Args) then
    raise EFormatError.Create(
      'not all arguments converted during string formatting');
  Result := SBToString(B);
end;

end.
