unit Json;

{ Json - Free Pascal port of Python's json module (parse/dump core).

  Translated from CPython Lib/json/decoder.py (scanner semantics,
  including its error messages/positions) and Lib/json/encoder.py
  (output formatting), 3.12 branch, SHA 40533a4, per the
  Python_to_Pascal doctrine: translate the source as closely as
  possible; documented behaviour fills gaps. See NOTICE.md for
  attribution and the change summary (PSF-2.0; full license text in
  LICENSE-PSF.txt).

  v0.1 scope / adaptations:
    - Values are the TJsonValue record tree (null/bool/number/string/
      array/object). Numbers are Double: Python ints beyond 2^53 lose
      precision (parse_int hooks and arbitrary-precision ints follow
      the BigNum unit); overflow tokens become +/-Inf as in float().
    - NaN/Infinity/-Infinity literals are accepted on parse and
      emitted on dump (AllowNan=True), exactly as CPython defaults.
    - Strings are byte strings expected to hold UTF-8. \uXXXX decodes
      to UTF-8 (surrogate pairs combined; lone surrogates become
      CESU-8 three-byte sequences, preserving the code unit).
      ensure_ascii dump decodes UTF-8 (invalid bytes become U+FFFD).
    - Indent is an Integer space count in JsonDump; string indents
      (e.g. tabs) go through JsonDumpWithIndent.
    - Nesting is capped at 1000 levels (CPython raises RecursionError;
      here EJsonError).
    - Error messages follow CPython's JSONDecodeError text with
      'line L column C (char N)' positions (0-based char index).

  Layers: this unit is entirely portable core. The FPC veneer is deferred.
  Down-port seams:
    - open-array parameters -> pointer+count parameters
    - default parameter values -> explicit overloads
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, PyTypes;

type
  EJsonError = class(EArgumentException)
  public
    Position: Integer; { 0-based char index, as in CPython }
  end;

  TStringArray = PyTypes.TStringArray;

  TJsonKind = (jkNull, jkBool, jkNumber, jkString, jkArray, jkObject);

  TJsonValue = record
    Kind: TJsonKind;
    BoolValue: Boolean;
    NumberValue: Double;
    IntValue: Int64;
    IsInt: Boolean;
    StringValue: string;
    Items: array of TJsonValue;
    Keys: TStringArray;
    Values: array of TJsonValue;
  end;

function JsonNull: TJsonValue;
function JsonBool(B: Boolean): TJsonValue;
function JsonNumber(V: Double): TJsonValue;
function JsonInt(V: Int64): TJsonValue;
function JsonString(const S: string): TJsonValue;
function JsonArray(const Items: array of TJsonValue): TJsonValue;
function JsonObject(const Keys: TStringArray;
  const Values: array of TJsonValue): TJsonValue;

function JsonParse(const Text: string): TJsonValue;
function JsonGet(const V: TJsonValue; const Key: string): TJsonValue;

function JsonDump(const V: TJsonValue; Indent: Integer = -1;
  Compact: Boolean = False; EnsureAscii: Boolean = True;
  SortKeys: Boolean = False; AllowNan: Boolean = True): string;

{ CPython dumps(..., indent=<str>): the unit string repeats once per
  nesting level. An empty unit still emits newlines (as in CPython). }
function JsonDumpWithIndent(const V: TJsonValue;
  const IndentUnit: string; EnsureAscii: Boolean = True;
  SortKeys: Boolean = False; AllowNan: Boolean = True): string;

implementation

uses
  MathX;

{ Locale-invariant float formatting/parsing: JSON/CPython always use
  '.' as the decimal separator, regardless of the system locale. }
function InvariantFloatSettings: TFormatSettings;
begin
  Result := DefaultFormatSettings;
  Result.DecimalSeparator := '.';
  Result.ThousandSeparator := #0;
end;

// ---- Constructors -----------------------------------------------------

function JsonNull: TJsonValue;
begin
  Result.Kind := jkNull;
  Result.BoolValue := False;
  Result.NumberValue := 0.0;
  Result.IntValue := 0;
  Result.IsInt := False;
  Result.StringValue := '';
  Result.Items := nil;
  Result.Keys := nil;
  Result.Values := nil;
end;

function JsonBool(B: Boolean): TJsonValue;
begin
  Result := JsonNull;
  Result.Kind := jkBool;
  Result.BoolValue := B;
end;

function JsonNumber(V: Double): TJsonValue;
begin
  Result := JsonNull;
  Result.Kind := jkNumber;
  Result.NumberValue := V;
end;

function JsonInt(V: Int64): TJsonValue;
begin
  Result := JsonNull;
  Result.Kind := jkNumber;
  Result.IntValue := V;
  Result.IsInt := True;
  Result.NumberValue := Double(V);
end;

function JsonString(const S: string): TJsonValue;
begin
  Result := JsonNull;
  Result.Kind := jkString;
  Result.StringValue := S;
end;

function JsonArray(const Items: array of TJsonValue): TJsonValue;
var
  I: Integer;
begin
  Result := JsonNull;
  Result.Kind := jkArray;
  SetLength(Result.Items, Length(Items));
  for I := 0 to High(Items) do
    Result.Items[I] := Items[I];
end;

function JsonObject(const Keys: TStringArray;
  const Values: array of TJsonValue): TJsonValue;
var
  I: Integer;
begin
  if Length(Keys) <> Length(Values) then
    raise EJsonError.Create('object keys/values length mismatch');
  Result := JsonNull;
  Result.Kind := jkObject;
  SetLength(Result.Keys, Length(Keys));
  SetLength(Result.Values, Length(Values));
  for I := 0 to High(Keys) do
  begin
    Result.Keys[I] := Keys[I];
    Result.Values[I] := Values[I];
  end;
end;

function JsonGet(const V: TJsonValue; const Key: string): TJsonValue;
var
  I: Integer;
begin
  if V.Kind <> jkObject then
    raise EJsonError.Create('JsonGet: value is not an object');
  for I := 0 to High(V.Keys) do
    if V.Keys[I] = Key then
    begin
      Result := V.Values[I];
      Exit;
    end;
  raise EJsonError.Create('key not found: ' + Key);
end;

// ---- Parser -------------------------------------------------------------

type
  TParser = record
    Text: string;
    Pos: Integer; { 1-based index into Text }
  end;

function JsonFail(const P: TParser; const Msg: string;
  AtPos: Integer): EJsonError;
var
  Line, Col, I: Integer;
begin
  Line := 1;
  Col := 1;
  for I := 1 to AtPos - 1 do
  begin
    if P.Text[I] = #10 then
    begin
      Inc(Line);
      Col := 1;
    end
    else
      Inc(Col);
  end;
  Result := EJsonError.Create(Format(
    '%s: line %d column %d (char %d)', [Msg, Line, Col, AtPos - 1]));
  Result.Position := AtPos - 1;
end;

procedure SkipWs(var P: TParser);
begin
  while (P.Pos <= Length(P.Text)) and
      (P.Text[P.Pos] in [' ', #9, #10, #13]) do
    Inc(P.Pos);
end;

procedure AppendUtf8(var S: string; CP: LongWord);
begin
  if CP < $80 then
    S := S + Char(CP)
  else if CP < $800 then
  begin
    S := S + Char($C0 or (CP shr 6));
    S := S + Char($80 or (CP and $3F));
  end
  else if CP < $10000 then
  begin
    S := S + Char($E0 or (CP shr 12));
    S := S + Char($80 or ((CP shr 6) and $3F));
    S := S + Char($80 or (CP and $3F));
  end
  else
  begin
    S := S + Char($F0 or (CP shr 18));
    S := S + Char($80 or ((CP shr 12) and $3F));
    S := S + Char($80 or ((CP shr 6) and $3F));
    S := S + Char($80 or (CP and $3F));
  end;
end;

function ParseValue(var P: TParser; Depth: Integer): TJsonValue; forward;

function HexVal(C: Char): Integer;
begin
  case C of
    '0'..'9': Result := Ord(C) - Ord('0');
    'a'..'f': Result := Ord(C) - Ord('a') + 10;
    'A'..'F': Result := Ord(C) - Ord('A') + 10;
    else
      Result := -1;
  end;
end;

function ParseHex4(var P: TParser; EscPos: Integer): LongWord;
var
  I, H: Integer;
begin
  Result := 0;
  for I := 1 to 4 do
  begin
    if P.Pos > Length(P.Text) then
      raise JsonFail(P, 'Invalid \uXXXX escape', EscPos);
    H := HexVal(P.Text[P.Pos]);
    if H < 0 then
      raise JsonFail(P, 'Invalid \uXXXX escape', EscPos);
    Result := Result * 16 + LongWord(H);
    Inc(P.Pos);
  end;
end;

function ParseStringRaw(var P: TParser): string;
var
  StartPos: Integer;
  C: Char;
  EscPos: Integer;
  CP, CP2: LongWord;
begin
  { P.Pos at opening quote }
  StartPos := P.Pos;
  Inc(P.Pos);
  Result := '';
  while True do
  begin
    if P.Pos > Length(P.Text) then
      raise JsonFail(P, 'Unterminated string starting at', StartPos);
    C := P.Text[P.Pos];
    if C = '"' then
    begin
      Inc(P.Pos);
      Exit;
    end;
    if Ord(C) < $20 then
      raise JsonFail(P, 'Invalid control character at', P.Pos);
    if C = '\' then
    begin
      EscPos := P.Pos;
      Inc(P.Pos);
      if P.Pos > Length(P.Text) then
        raise JsonFail(P, 'Unterminated string starting at', StartPos);
      C := P.Text[P.Pos];
      Inc(P.Pos);
      case C of
        '"': Result := Result + '"';
        '\': Result := Result + '\';
        '/': Result := Result + '/';
        'b': Result := Result + #8;
        'f': Result := Result + #12;
        'n': Result := Result + #10;
        'r': Result := Result + #13;
        't': Result := Result + #9;
        'u':
          begin
            CP := ParseHex4(P, EscPos);
            if (CP >= $D800) and (CP <= $DBFF) and
                (P.Pos + 1 <= Length(P.Text)) and
                (P.Text[P.Pos] = '\') and (P.Text[P.Pos + 1] = 'u') then
            begin
              Inc(P.Pos, 2);
              CP2 := ParseHex4(P, EscPos);
              if (CP2 >= $DC00) and (CP2 <= $DFFF) then
                CP := $10000 + ((CP - $D800) shl 10) + (CP2 - $DC00)
              else
              begin
                AppendUtf8(Result, CP);
                CP := CP2;
              end;
            end;
            AppendUtf8(Result, CP);
          end;
        else
          raise JsonFail(P, 'Invalid \escape', EscPos);
      end;
    end
    else
    begin
      Result := Result + C;
      Inc(P.Pos);
    end;
  end;
end;

function ParseNumberValue(var P: TParser): TJsonValue;
var
  StartPos, SavePos: Integer;
  Neg: Boolean;
  Tok: string;
  ExpNeg: Boolean;
begin
  StartPos := P.Pos;
  Neg := False;
  if (P.Pos <= Length(P.Text)) and (P.Text[P.Pos] = '-') then
  begin
    Neg := True;
    Inc(P.Pos);
  end;
  if P.Pos > Length(P.Text) then
    raise JsonFail(P, 'Expecting value', StartPos);
  if P.Text[P.Pos] = '0' then
    Inc(P.Pos)
  else if (P.Text[P.Pos] >= '1') and (P.Text[P.Pos] <= '9') then
  begin
    while (P.Pos <= Length(P.Text)) and
        (P.Text[P.Pos] >= '0') and (P.Text[P.Pos] <= '9') do
      Inc(P.Pos);
  end
  else
    raise JsonFail(P, 'Expecting value', StartPos);
  if (P.Pos + 1 <= Length(P.Text)) and (P.Text[P.Pos] = '.') and
      (P.Text[P.Pos + 1] >= '0') and (P.Text[P.Pos + 1] <= '9') then
  begin
    Inc(P.Pos);
    while (P.Pos <= Length(P.Text)) and
        (P.Text[P.Pos] >= '0') and (P.Text[P.Pos] <= '9') do
      Inc(P.Pos);
  end;
  if (P.Pos <= Length(P.Text)) and
      ((P.Text[P.Pos] = 'e') or (P.Text[P.Pos] = 'E')) then
  begin
    SavePos := P.Pos;
    Inc(P.Pos);
    if (P.Pos <= Length(P.Text)) and
        ((P.Text[P.Pos] = '+') or (P.Text[P.Pos] = '-')) then
      Inc(P.Pos);
    if (P.Pos <= Length(P.Text)) and
        (P.Text[P.Pos] >= '0') and (P.Text[P.Pos] <= '9') then
    begin
      while (P.Pos <= Length(P.Text)) and
          (P.Text[P.Pos] >= '0') and (P.Text[P.Pos] <= '9') do
        Inc(P.Pos);
    end
    else
      P.Pos := SavePos;
  end;
  Tok := Copy(P.Text, StartPos, P.Pos - StartPos);
  Result := JsonNumber(0.0);
  if (Pos('.', Tok) = 0) and (Pos('e', LowerCase(Tok)) = 0) and
      TryStrToInt64(Tok, Result.IntValue) then
  begin
    Result.IsInt := True;
    Result.NumberValue := Double(Result.IntValue);
    Exit;
  end;
  try
    Result.NumberValue := StrToFloat(Tok, InvariantFloatSettings);
  except
    on E: Exception do
    begin
      { overflow -> +/-Inf, underflow -> signed zero }
      ExpNeg := Pos('e-', LowerCase(Tok)) > 0;
      if ExpNeg then
      begin
        if Neg then
          Result.NumberValue := -0.0
        else
          Result.NumberValue := 0.0;
      end
      else if Neg then
        Result.NumberValue := -MathX.Inf
      else
        Result.NumberValue := MathX.Inf;
    end;
  end;
end;

function MatchLiteral(var P: TParser; const Lit: string;
  Value: TJsonValue): TJsonValue;
var
  StartPos: Integer;
  I: Integer;
begin
  StartPos := P.Pos;
  for I := 1 to Length(Lit) do
  begin
    if (P.Pos > Length(P.Text)) or (P.Text[P.Pos] <> Lit[I]) then
      raise JsonFail(P, 'Expecting value', StartPos);
    Inc(P.Pos);
  end;
  Result := Value;
end;

function ParseArray(var P: TParser; Depth: Integer): TJsonValue;
var
  CommaPos: Integer;
begin
  Result := JsonNull;
  Result.Kind := jkArray;
  Inc(P.Pos); { opening bracket }
  SkipWs(P);
  if (P.Pos <= Length(P.Text)) and (P.Text[P.Pos] = ']') then
  begin
    Inc(P.Pos);
    Exit;
  end;
  while True do
  begin
    SetLength(Result.Items, Length(Result.Items) + 1);
    Result.Items[High(Result.Items)] := ParseValue(P, Depth + 1);
    SkipWs(P);
    if P.Pos > Length(P.Text) then
      raise JsonFail(P, 'Expecting '','' delimiter', P.Pos);
    if P.Text[P.Pos] = ']' then
    begin
      Inc(P.Pos);
      Exit;
    end;
    if P.Text[P.Pos] <> ',' then
      raise JsonFail(P, 'Expecting '','' delimiter', P.Pos);
    CommaPos := P.Pos;
    Inc(P.Pos);
    SkipWs(P);
    if (P.Pos <= Length(P.Text)) and (P.Text[P.Pos] = ']') then
      raise JsonFail(P,
        'Illegal trailing comma before end of array', CommaPos);
  end;
end;

procedure ObjectPut(var Obj: TJsonValue; const Key: string;
  Val: TJsonValue);
var
  I: Integer;
begin
  for I := 0 to High(Obj.Keys) do
    if Obj.Keys[I] = Key then
    begin
      Obj.Values[I] := Val;
      Exit;
    end;
  SetLength(Obj.Keys, Length(Obj.Keys) + 1);
  SetLength(Obj.Values, Length(Obj.Values) + 1);
  Obj.Keys[High(Obj.Keys)] := Key;
  Obj.Values[High(Obj.Values)] := Val;
end;

function ParseObject(var P: TParser; Depth: Integer): TJsonValue;
var
  Key: string;
  CommaPos: Integer;
begin
  Result := JsonNull;
  Result.Kind := jkObject;
  Inc(P.Pos); { opening brace }
  SkipWs(P);
  if (P.Pos <= Length(P.Text)) and (P.Text[P.Pos] = '}') then
  begin
    Inc(P.Pos);
    Exit;
  end;
  while True do
  begin
    SkipWs(P);
    if (P.Pos > Length(P.Text)) or (P.Text[P.Pos] <> '"') then
      raise JsonFail(P,
        'Expecting property name enclosed in double quotes', P.Pos);
    Key := ParseStringRaw(P);
    SkipWs(P);
    if (P.Pos > Length(P.Text)) or (P.Text[P.Pos] <> ':') then
      raise JsonFail(P, 'Expecting '':'' delimiter', P.Pos);
    Inc(P.Pos);
    ObjectPut(Result, Key, ParseValue(P, Depth + 1));
    SkipWs(P);
    if P.Pos > Length(P.Text) then
      raise JsonFail(P, 'Expecting '','' delimiter', P.Pos);
    if P.Text[P.Pos] = '}' then
    begin
      Inc(P.Pos);
      Exit;
    end;
    if P.Text[P.Pos] <> ',' then
      raise JsonFail(P, 'Expecting '','' delimiter', P.Pos);
    CommaPos := P.Pos;
    Inc(P.Pos);
    SkipWs(P);
    if (P.Pos <= Length(P.Text)) and (P.Text[P.Pos] = '}') then
      raise JsonFail(P,
        'Illegal trailing comma before end of object', CommaPos);
  end;
end;

function ParseValue(var P: TParser; Depth: Integer): TJsonValue;
var
  C: Char;
  StartPos: Integer;
begin
  if Depth > 1000 then
    raise JsonFail(P, 'maximum recursion depth exceeded', P.Pos);
  SkipWs(P);
  StartPos := P.Pos;
  if P.Pos > Length(P.Text) then
    raise JsonFail(P, 'Expecting value', StartPos);
  C := P.Text[P.Pos];
  case C of
    '{': Result := ParseObject(P, Depth);
    '[': Result := ParseArray(P, Depth);
    '"': Result := JsonString(ParseStringRaw(P));
    't': Result := MatchLiteral(P, 'true', JsonBool(True));
    'f': Result := MatchLiteral(P, 'false', JsonBool(False));
    'n': Result := MatchLiteral(P, 'null', JsonNull);
    'N': Result := MatchLiteral(P, 'NaN', JsonNumber(MathX.NaN));
    'I': Result := MatchLiteral(P, 'Infinity', JsonNumber(MathX.Inf));
    '-':
      begin
        if Copy(P.Text, P.Pos, 9) = '-Infinity' then
        begin
          Inc(P.Pos, 9);
          Result := JsonNumber(-MathX.Inf);
        end
        else
          Result := ParseNumberValue(P);
      end;
    else
      Result := ParseNumberValue(P);
  end;
end;

function JsonParse(const Text: string): TJsonValue;
var
  P: TParser;
begin
  P.Text := Text;
  P.Pos := 1;
  Result := ParseValue(P, 0);
  SkipWs(P);
  if P.Pos <= Length(Text) then
    raise JsonFail(P, 'Extra data', P.Pos);
end;

// ---- Float formatting (CPython repr) ----------------------------------------

function Hex4(V: LongWord): string;
const
  HexDigits: array[0..15] of Char = '0123456789abcdef';
var
  I: Integer;
begin
  Result := '';
  for I := 3 downto 0 do
    Result := Result + HexDigits[(V shr (I * 4)) and $F];
end;

function BitsOf(V: Double): UInt64;
begin
  Move(V, Result, SizeOf(Result));
end;

function Pad2(N: Integer): string;
begin
  if N < 10 then
    Result := '0' + IntToStr(N)
  else
    Result := IntToStr(N);
end;

function PythonFloatRepr(V: Double): string;
var
  Sign: string;
  A, Parsed: Double;
  Prec: Integer;
  S: string;
  Digits: string;
  DecPt, ExpVal, I, J: Integer;
  Sci: Boolean;
  ResultDigits: string;
begin
  if BitsOf(V) = UInt64($8000000000000000) then
  begin
    Result := '-0.0';
    Exit;
  end;
  if V = 0.0 then
  begin
    Result := '0.0';
    Exit;
  end;
  Sign := '';
  A := V;
  if V < 0 then
  begin
    Sign := '-';
    A := -V;
  end;
  S := '';
  for Prec := 1 to 17 do
  begin
    S := Format('%.' + IntToStr(Prec) + 'g', [A], InvariantFloatSettings);
    try
      Parsed := StrToFloat(S, InvariantFloatSettings);
    except
      Parsed := 0.0;
    end;
    if BitsOf(Parsed) = BitsOf(A) then
      Break;
  end;
  { parse S into digits + decimal point position }
  I := Pos('E', S);
  if I > 0 then
  begin
    ExpVal := StrToInt(Copy(S, I + 1, Length(S)));
    Digits := Copy(S, 1, I - 1);
    Delete(Digits, Pos('.', Digits), 1);
    DecPt := ExpVal + 1;
  end
  else
  begin
    ExpVal := Pos('.', S);
    if ExpVal > 0 then
    begin
      DecPt := ExpVal - 1;
      Digits := Copy(S, 1, ExpVal - 1) + Copy(S, ExpVal + 1, Length(S));
    end
    else
    begin
      DecPt := Length(S);
      Digits := S;
    end;
  end;
  { strip leading zeros (adjust DecPt) and trailing zeros }
  while (Length(Digits) > 1) and (Digits[1] = '0') do
  begin
    Delete(Digits, 1, 1);
    Dec(DecPt);
  end;
  while (Length(Digits) > 1) and (Digits[Length(Digits)] = '0') do
    Delete(Digits, Length(Digits), 1);
  Sci := (DecPt <= -4) or (DecPt >= 17);
  if not Sci then
  begin
    if DecPt >= Length(Digits) then
      Result := Sign + Digits +
        StringOfChar('0', DecPt - Length(Digits)) + '.0'
    else if DecPt > 0 then
      Result := Sign + Copy(Digits, 1, DecPt) + '.' +
        Copy(Digits, DecPt + 1, Length(Digits))
    else
      Result := Sign + '0.' + StringOfChar('0', -DecPt) + Digits;
  end
  else
  begin
    ExpVal := DecPt - 1;
    if Length(Digits) = 1 then
      ResultDigits := Digits
    else
      ResultDigits := Digits[1] + '.' + Copy(Digits, 2, Length(Digits));
    if ExpVal >= 0 then
      Result := Sign + ResultDigits + 'e+' + Pad2(ExpVal)
    else
      Result := Sign + ResultDigits + 'e-' + Pad2(-ExpVal);
  end;
end;

// ---- Dumper -------------------------------------------------------------------

function DecodeUtf8At(const S: string; Pos: Integer;
  out CP: LongWord; out Len: Integer): Boolean;
var
  B0, B1, B2, B3: Byte;
begin
  B0 := Ord(S[Pos]);
  if B0 < $80 then
  begin
    CP := B0;
    Len := 1;
    Result := True;
    Exit;
  end;
  if (B0 >= $C2) and (B0 <= $DF) and (Pos + 1 <= Length(S)) then
  begin
    B1 := Ord(S[Pos + 1]);
    if (B1 and $C0) = $80 then
    begin
      CP := ((B0 and $1F) shl 6) or (B1 and $3F);
      Len := 2;
      Result := True;
      Exit;
    end;
  end;
  if (B0 >= $E0) and (B0 <= $EF) and (Pos + 2 <= Length(S)) then
  begin
    B1 := Ord(S[Pos + 1]);
    B2 := Ord(S[Pos + 2]);
    if ((B1 and $C0) = $80) and ((B2 and $C0) = $80) then
    begin
      CP := ((B0 and $0F) shl 12) or ((B1 and $3F) shl 6) or
        (B2 and $3F);
      Len := 3;
      Result := True;
      Exit;
    end;
  end;
  if (B0 >= $F0) and (B0 <= $F4) and (Pos + 3 <= Length(S)) then
  begin
    B1 := Ord(S[Pos + 1]);
    B2 := Ord(S[Pos + 2]);
    B3 := Ord(S[Pos + 3]);
    if ((B1 and $C0) = $80) and ((B2 and $C0) = $80) and
        ((B3 and $C0) = $80) then
    begin
      CP := ((B0 and $07) shl 18) or ((B1 and $3F) shl 12) or
        ((B2 and $3F) shl 6) or (B3 and $3F);
      Len := 4;
      Result := True;
      Exit;
    end;
  end;
  CP := $FFFD;
  Len := 1;
  Result := False;
end;

{ Parts builder for dump output (avoids quadratic string appends). }
type
  TJsonBuilder = record
    Parts: TStringArray;
    Total: Integer;
  end;

procedure JBAppend(var B: TJsonBuilder; const S: string);
begin
  if S = '' then
    Exit;
  SetLength(B.Parts, Length(B.Parts) + 1);
  B.Parts[High(B.Parts)] := S;
  Inc(B.Total, Length(S));
end;

function JBToString(const B: TJsonBuilder): string;
var
  I, Pos: Integer;
begin
  Result := '';
  SetLength(Result, B.Total);
  Pos := 1;
  for I := 0 to High(B.Parts) do
  begin
    if Length(B.Parts[I]) > 0 then
      Move(B.Parts[I][1], Result[Pos], Length(B.Parts[I]));
    Inc(Pos, Length(B.Parts[I]));
  end;
end;

procedure AppendEscapedString(var OutStr: TJsonBuilder; const S: string;
  EnsureAscii: Boolean);
var
  I, Len: Integer;
  CP: LongWord;
  B0: Byte;
begin
  JBAppend(OutStr, '"');
  I := 1;
  while I <= Length(S) do
  begin
    B0 := Ord(S[I]);
    case B0 of
      Ord('"'): JBAppend(OutStr, '\"');
      Ord('\'): JBAppend(OutStr, '\\');
      8: JBAppend(OutStr, '\b');
      12: JBAppend(OutStr, '\f');
      10: JBAppend(OutStr, '\n');
      13: JBAppend(OutStr, '\r');
      9: JBAppend(OutStr, '\t');
      else
        if B0 < $20 then
          JBAppend(OutStr, '\u' + Hex4(B0))
        else if EnsureAscii and (B0 >= $80) then
        begin
          DecodeUtf8At(S, I, CP, Len);
          if CP <= $FFFF then
            JBAppend(OutStr, '\u' + Hex4(CP))
          else
          begin
            CP := CP - $10000;
            JBAppend(OutStr, '\u' + Hex4($D800 + (CP shr 10)) +
              '\u' + Hex4($DC00 + (CP and $3FF)));
          end;
          Inc(I, Len - 1);
        end
        else
          JBAppend(OutStr, S[I]);
    end;
    Inc(I);
  end;
  JBAppend(OutStr, '"');
end;

procedure AppendJsonValue(var OutStr: TJsonBuilder; const V: TJsonValue;
  Level: Integer; const IndentUnit: string; IndentEnabled: Boolean;
  Compact: Boolean;
  EnsureAscii: Boolean; SortKeys: Boolean; AllowNan: Boolean);

  function IndentStr(N: Integer): string;
  var
    K: Integer;
  begin
    Result := '';
    for K := 1 to N do
      Result := Result + IndentUnit;
  end;

var
  I, J: Integer;
  ItemSep, KeySep: string;
  Order: array of Integer;
  TmpI: Integer;
begin
  case V.Kind of
    jkNull: JBAppend(OutStr, 'null');
    jkBool:
      if V.BoolValue then
        JBAppend(OutStr, 'true')
      else
        JBAppend(OutStr, 'false');
    jkNumber:
      begin
        if V.IsInt then
          JBAppend(OutStr, IntToStr(V.IntValue))
        else if MathX.IsNaN(V.NumberValue) then
        begin
          if not AllowNan then
            raise EJsonError.Create(
              'Out of range float values are not JSON compliant: nan');
          JBAppend(OutStr, 'NaN');
        end
        else if MathX.IsInf(V.NumberValue) then
        begin
          if not AllowNan then
            raise EJsonError.Create(
              'Out of range float values are not JSON compliant: ' +
              BoolToStr(V.NumberValue > 0, 'inf', '-inf'));
          if V.NumberValue > 0 then
            JBAppend(OutStr, 'Infinity')
          else
            JBAppend(OutStr, '-Infinity');
        end
        else
          JBAppend(OutStr, PythonFloatRepr(V.NumberValue));
      end;
    jkString:
      AppendEscapedString(OutStr, V.StringValue, EnsureAscii);
    jkArray:
      begin
        if Length(V.Items) = 0 then
        begin
          JBAppend(OutStr, '[]');
          Exit;
        end;
        if IndentEnabled then
        begin
          JBAppend(OutStr, '[' + #10);
          for I := 0 to High(V.Items) do
          begin
            if I > 0 then
              JBAppend(OutStr, ',' + #10);
            JBAppend(OutStr, IndentStr(Level + 1));
            AppendJsonValue(OutStr, V.Items[I], Level + 1, IndentUnit,
              IndentEnabled, Compact, EnsureAscii, SortKeys, AllowNan);
          end;
          JBAppend(OutStr, #10 + IndentStr(Level) + ']');
        end
        else
        begin
          if Compact then
            ItemSep := ','
          else
            ItemSep := ', ';
          JBAppend(OutStr, '[');
          for I := 0 to High(V.Items) do
          begin
            if I > 0 then
              JBAppend(OutStr, ItemSep);
            AppendJsonValue(OutStr, V.Items[I], Level + 1, IndentUnit,
              IndentEnabled, Compact, EnsureAscii, SortKeys, AllowNan);
          end;
          JBAppend(OutStr, ']');
        end;
      end;
    jkObject:
      begin
        if Length(V.Keys) = 0 then
        begin
          JBAppend(OutStr, '{}');
          Exit;
        end;
        if Compact then
          KeySep := ':'
        else
          KeySep := ': ';
        SetLength(Order, Length(V.Keys));
        for I := 0 to High(V.Keys) do
          Order[I] := I;
        if SortKeys then
          for I := 0 to High(Order) do
            for J := I + 1 to High(Order) do
              if V.Keys[Order[J]] < V.Keys[Order[I]] then
              begin
                TmpI := Order[I];
                Order[I] := Order[J];
                Order[J] := TmpI;
              end;
        if IndentEnabled then
        begin
          JBAppend(OutStr, '{' + #10);
          for I := 0 to High(Order) do
          begin
            if I > 0 then
              JBAppend(OutStr, ',' + #10);
            JBAppend(OutStr, IndentStr(Level + 1));
            AppendEscapedString(OutStr, V.Keys[Order[I]], EnsureAscii);
            JBAppend(OutStr, KeySep);
            AppendJsonValue(OutStr, V.Values[Order[I]], Level + 1,
              IndentUnit, IndentEnabled, Compact, EnsureAscii, SortKeys,
              AllowNan);
          end;
          JBAppend(OutStr, #10 + IndentStr(Level) + '}');
        end
        else
        begin
          if Compact then
            ItemSep := ','
          else
            ItemSep := ', ';
          JBAppend(OutStr, '{');
          for I := 0 to High(Order) do
          begin
            if I > 0 then
              JBAppend(OutStr, ItemSep);
            AppendEscapedString(OutStr, V.Keys[Order[I]], EnsureAscii);
            JBAppend(OutStr, KeySep);
            AppendJsonValue(OutStr, V.Values[Order[I]], Level + 1,
              IndentUnit, IndentEnabled, Compact, EnsureAscii, SortKeys,
              AllowNan);
          end;
          JBAppend(OutStr, '}');
        end;
      end;
  end;
end;

function JsonDump(const V: TJsonValue; Indent: Integer;
  Compact: Boolean; EnsureAscii: Boolean; SortKeys: Boolean;
  AllowNan: Boolean): string;
var
  UnitStr: string;
  B: TJsonBuilder;
begin
  B.Parts := nil;
  B.Total := 0;
  if Indent >= 0 then
    UnitStr := StringOfChar(' ', Indent)
  else
    UnitStr := '';
  AppendJsonValue(B, V, 0, UnitStr, Indent >= 0, Compact,
    EnsureAscii, SortKeys, AllowNan);
  Result := JBToString(B);
end;

function JsonDumpWithIndent(const V: TJsonValue;
  const IndentUnit: string; EnsureAscii: Boolean;
  SortKeys: Boolean; AllowNan: Boolean): string;
var
  B: TJsonBuilder;
begin
  B.Parts := nil;
  B.Total := 0;
  AppendJsonValue(B, V, 0, IndentUnit, True, False,
    EnsureAscii, SortKeys, AllowNan);
  Result := JBToString(B);
end;

end.
