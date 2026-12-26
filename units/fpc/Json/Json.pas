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
    - Float dumping uses an exact shortest-round-trip formatter
      (CPython repr style) computed with BigNum exact arithmetic;
      see the notes at PythonFloatRepr.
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
{$MINFPCONSTPREC 64}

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

{ CPython float repr (shortest round-trip), shared with PPrint. }
function PythonFloatRepr(V: Double): string;

{ Exact decimal -> Double conversion (round-half-even),
  shared with the Ast unit for float literals. }
function PythonFloatParse(const S: string): Double;

implementation

uses
  MathX, BigNum;

// ---- Constructors -----------------------------------------------------

function JsonNull: TJsonValue;
begin
  { set all fields, as none of them has a start value }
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
  { both forms, so that a reader can use either }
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
  { the first key that fits; there is only one of each }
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
  { count the lines up to the place of the error }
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
    { Python counts characters from 0 }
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
  { one byte for ASCII, up to four for others }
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
      { the text ends too early }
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
  EscPos, SecondPos: Integer;
  CP, CP2: LongWord;
begin
  { the loop ends at the closing quote }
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
    { a tab or a line end must be written with a backslash }
    if Ord(C) < $20 then
      raise JsonFail(P, 'Invalid control character at', P.Pos);
    if C = '\' then
    begin
      EscPos := P.Pos;
      Inc(P.Pos);
      if P.Pos > Length(P.Text) then
        raise JsonFail(P, 'Unterminated string starting at', StartPos);
      { the letter after the backslash }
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
            { the first half of a pair: a letter beyond 16 bits }
            if (CP >= $D800) and (CP <= $DBFF) and
                (P.Pos + 1 <= Length(P.Text)) and
                (P.Text[P.Pos] = '\') and (P.Text[P.Pos + 1] = 'u') then
            begin
              SecondPos := P.Pos;
              Inc(P.Pos, 2);
              CP2 := ParseHex4(P, EscPos);
              { both halves together make one letter }
              if (CP2 >= $DC00) and (CP2 <= $DFFF) then
                CP := $10000 + ((CP - $D800) shl 10) + (CP2 - $DC00)
              else
                { no pair: this half stays alone, and the next one is read
                  again, since it may start a pair itself }
                P.Pos := SecondPos;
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

{ Exact decimal -> Double conversion (correctly rounded,
  round-half-even), replacing StrToFloat whose Extended
  intermediate can double-round. Token grammar is the JSON
  number scanner's; overflow becomes +/-Inf and underflow
  signed zero, matching float(). }
function CmpValToPow2(const Num, Den: TBigNum;
  K: Integer): Integer;
begin
  if K >= 0 then
    { bring the power of two to the side where it is a whole number }
    Result := BigCompare(Num, BigShl(Den, UInt32(K)))
  else
    Result := BigCompare(BigShl(Num, UInt32(-K)), Den);
end;

function ParseExactDecimalFloat(const Tok: string): Double;
var
  I, FracDigits, ExpPart, E10, NumDigits, E2, QuantumExp: Integer;
  Neg, IsZero: Boolean;
  IntDigits, FracStr, DigitsStr: string;
  D, Num, Den, Nscaled, Dd, Q, R, RR: TBigNum;
  CmpRes: Integer;
  Mant, Bits, SignBit, ExpBits, FracBits: UInt64;
begin
  I := 1;
  Neg := False;
  { the parts of the number: sign, digits, fraction, exponent }
  if (I <= Length(Tok)) and (Tok[I] = '-') then
  begin
    Neg := True;
    Inc(I);
  end;
  IntDigits := '';
  while (I <= Length(Tok)) and (Tok[I] >= '0') and
    (Tok[I] <= '9') do
  begin
    IntDigits := IntDigits + Tok[I];
    Inc(I);
  end;
  FracStr := '';
  if (I <= Length(Tok)) and (Tok[I] = '.') then
  begin
    Inc(I);
    while (I <= Length(Tok)) and (Tok[I] >= '0') and
      (Tok[I] <= '9') do
    begin
      FracStr := FracStr + Tok[I];
      Inc(I);
    end;
  end;
  ExpPart := 0;
  if (I <= Length(Tok)) and
    ((Tok[I] = 'e') or (Tok[I] = 'E')) then
  begin
    Inc(I);
    { this variable holds the sign of the exponent for now }
    FracDigits := 1;
    if (I <= Length(Tok)) and (Tok[I] = '-') then
    begin
      FracDigits := -1;
      Inc(I);
    end
    else if (I <= Length(Tok)) and (Tok[I] = '+') then
      Inc(I);
    while (I <= Length(Tok)) and (Tok[I] >= '0') and
      (Tok[I] <= '9') do
    begin
      { stop here, as this is far too big in any case }
      if ExpPart < 1000000 then
        ExpPart := ExpPart * 10 + (Ord(Tok[I]) - Ord('0'));
      Inc(I);
    end;
    ExpPart := ExpPart * FracDigits;
  end;
  FracDigits := Length(FracStr);
  { the number is now DigitsStr times a power of ten }
  DigitsStr := IntDigits + FracStr;
  IsZero := True;
  for I := 1 to Length(DigitsStr) do
    if DigitsStr[I] <> '0' then
      IsZero := False;
  SignBit := 0;
  if Neg then
    SignBit := UInt64(1) shl 63;
  if IsZero then
  begin
    { zero keeps its sign }
    Bits := SignBit;
    Move(Bits, Result, SizeOf(Result));
    Exit;
  end;
  NumDigits := Length(DigitsStr);
  while (NumDigits > 1) and (DigitsStr[1] = '0') do
  begin
    Delete(DigitsStr, 1, 1);
    Dec(NumDigits);
  end;
  E10 := ExpPart - FracDigits;
  { too big: infinity, with all bits of the exponent set }
  if E10 > 320 then
  begin
    Bits := SignBit or (UInt64($7FF) shl 52);
    Move(Bits, Result, SizeOf(Result));
    Exit;
  end;
  if E10 < 0 then
  begin
    { too small: zero }
    if -E10 > NumDigits + 330 then
    begin
      Bits := SignBit;
      Move(Bits, Result, SizeOf(Result));
      Exit;
    end;
  end;
  { the number as a fraction of two whole numbers }
  D := BigFromString(DigitsStr);
  if E10 >= 0 then
  begin
    Num := BigMul(D, BigPow(BigFromInt64(10), UInt64(E10)));
    Den := BigFromInt64(1);
  end
  else
  begin
    Num := D;
    Den := BigPow(BigFromInt64(10), UInt64(-E10));
  end;
  { a first guess for the power of two, then the exact one }
  E2 := BigBitLength(Num) - BigBitLength(Den);
  while CmpValToPow2(Num, Den, E2) < 0 do
    Dec(E2);
  while CmpValToPow2(Num, Den, E2 + 1) >= 0 do
    Inc(E2);
  { the size of the last bit, for normal and for tiny numbers }
  if E2 >= -1022 then
    QuantumExp := E2 - 52
  else
    QuantumExp := -1074;
  if QuantumExp >= 0 then
  begin
    Nscaled := Num;
    Dd := BigShl(Den, UInt32(QuantumExp));
  end
  else
  begin
    Nscaled := BigShl(Num, UInt32(-QuantumExp));
    Dd := Den;
  end;
  { the 53 bits, and what is left of the number }
  BigFloorDivMod(Nscaled, Dd, Q, R);
  { compare the rest with one half }
  RR := BigAdd(R, R);
  CmpRes := BigCompare(RR, Dd);
  { more than a half goes up; a half goes to the even number }
  if (CmpRes > 0) or ((CmpRes = 0) and (Length(Q.Limbs) > 0) and
    ((Q.Limbs[0] and 1) <> 0)) then
    Q := BigAdd(Q, BigFromInt64(1));
  Mant := UInt64(BigToInt64(Q));
  if E2 >= -1022 then
  begin
    { rounding has made one bit too many }
    if Mant = (UInt64(1) shl 53) then
    begin
      Mant := UInt64(1) shl 52;
      Inc(E2);
    end;
    { now it is too big after all }
    if E2 > 1023 then
      Bits := SignBit or (UInt64($7FF) shl 52)
    else
    begin
      { the exponent is stored with 1023 added }
      ExpBits := UInt64(UInt32(E2 + 1023)) shl 52;
      { the first bit is always one, so it is not stored }
      FracBits := Mant - (UInt64(1) shl 52);
      Bits := SignBit or ExpBits or FracBits;
    end;
  end
  else
    { a tiny number has the exponent 0 }
    Bits := SignBit or Mant;
  Move(Bits, Result, SizeOf(Result));
end;

function ParseNumberValue(var P: TParser): TJsonValue;
var
  StartPos, SavePos: Integer;
  Neg: Boolean;
  Tok: string;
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
  { nothing may follow a zero before the point }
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
  { the point only counts with a digit after it }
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
    { without a digit the "e" does not belong to the number }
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
  { a whole number that fits stays exact }
  if (Pos('.', Tok) = 0) and (Pos('e', LowerCase(Tok)) = 0) and
      TryStrToInt64(Tok, Result.IntValue) then
  begin
    Result.IsInt := True;
    Result.NumberValue := Double(Result.IntValue);
    Exit;
  end;
  Result.NumberValue := ParseExactDecimalFloat(Tok);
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
    { letter by letter, so the error can name the start }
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
  { an empty array }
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
    { the array has no end }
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
    { Python has a message of its own for this mistake }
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
  { the last value for a key wins, as in Python }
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
  { an empty object }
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
    { Python has a message of its own for this mistake }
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
  { a stop before the stack runs over }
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
    { these two are no JSON, but Python takes them }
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
  { only white space may follow }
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
  { the highest four bits first }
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


{ ---- exact shortest float repr ----
  Replaces the old Format('%.Ng') precision search, whose
  FPC formatting/parsing through Extended is not correctly
  rounded (overflow near DBL_MAX, occasional wrong digits
  and silent value changes). This computes, with exact
  big-integer arithmetic, the shortest decimal that
  round-trips to the same double under round-to-nearest-
  even parsing - the same result as CPython's dtoa
  (David Gay, mode 0) used by repr():
    exact value = M * 2^E as a big rational;
    for p = 1..17 digits: correctly rounded (half-even)
    p-digit decimal via exact scaling/division; accept the
    first candidate lying strictly between the midpoints
    to the neighbouring doubles (ties allowed iff the
    mantissa is even). Formatting (fixed vs exponential)
    then follows CPython repr rules. }

var
  Pow10Cache: array of TBigNum = nil;

function Pow10(N: Integer): TBigNum;
var
  { a power is made only once and kept for later calls }
  Ten: TBigNum;
begin
  if Pow10Cache = nil then
  begin
    SetLength(Pow10Cache, 1);
    Pow10Cache[0] := BigFromInt64(1);
  end;
  Ten := BigFromInt64(10);
  { fill the table up to this place }
  while Length(Pow10Cache) <= N do
  begin
    SetLength(Pow10Cache, Length(Pow10Cache) + 1);
    Pow10Cache[High(Pow10Cache)] :=
      BigMul(Pow10Cache[High(Pow10Cache) - 1], Ten);
  end;
  Result := Pow10Cache[N];
end;

function CmpXToPow10(const Num, Den: TBigNum;
  K: Integer): Integer;
begin
  if K >= 0 then
    Result := BigCompare(Num, BigMul(Den, Pow10(K)))
  else
    Result := BigCompare(BigMul(Num, Pow10(-K)), Den);
end;

procedure MidpointRational(M1: UInt64; E1: Integer;
  M2: UInt64; E2: Integer; out Num, Den: TBigNum);
var
  Emin: Integer;
  A, B, S: TBigNum;
begin
  { bring both numbers to the same power of two }
  Emin := E1;
  if E2 < Emin then
    Emin := E2;
  A := BigShl(BigFromUInt64(M1), UInt32(E1 - Emin));
  B := BigShl(BigFromUInt64(M2), UInt32(E2 - Emin));
  S := BigAdd(A, B);
  { half of the sum: one power of two less }
  Dec(Emin);
  if Emin >= 0 then
  begin
    Num := BigShl(S, UInt32(Emin));
    Den := BigFromInt64(1);
  end
  else
  begin
    Num := S;
    Den := BigShl(BigFromInt64(1), UInt32(-Emin));
  end;
end;

{ The same as ShortestDigits for numbers from about 1E-10 to 1E+16, with
  64-bit arithmetic: the loop of Ryu (Ulf Adams, 2018) over the number and
  the borders of its interval, times a power of ten. False when the number
  is outside of that range. }
{$PUSH}{$Q-}{$R-}
function FastShortestDigits(Bits: UInt64;
  out Digits: string; out DecExp: Integer): Boolean;
var
  M, Pow5, Low, Mid, High, LowRest, MidRest, HighRest: UInt64;
  Exp2, K, I, Shift, Removed, Last, Digit: Integer;
  Accept, LowZeros, MidZeros: Boolean;

  { (Factor * Pow5) shr Shift, and whether bits get lost }
  procedure Scale(Factor: UInt64; out Value, Rest: UInt64);
  var
    A0, A1, B0, B1, P00, P01, P10, P11, Middle, Lo, Hi: UInt64;
  begin
    { a product of 128 bits, made of four products of 64 bits }
    A0 := Factor and $FFFFFFFF;
    A1 := Factor shr 32;
    B0 := Pow5 and $FFFFFFFF;
    B1 := Pow5 shr 32;
    P00 := A0 * B0;
    P01 := A0 * B1;
    P10 := A1 * B0;
    P11 := A1 * B1;
    { the part in the middle can have a carry }
    Middle := (P00 shr 32) + (P01 and $FFFFFFFF) + (P10 and $FFFFFFFF);
    Lo := (P00 and $FFFFFFFF) or (Middle shl 32);
    Hi := P11 + (P01 shr 32) + (P10 shr 32) + (Middle shr 32);
    { all bits that fall out count as the rest }
    if Shift >= 64 then
    begin
      Value := Hi shr (Shift - 64);
      Rest := Lo or (Hi - (Value shl (Shift - 64)));
    end
    else
    begin
      Value := (Lo shr Shift) or (Hi shl (64 - Shift));
      Rest := Lo and ((UInt64(1) shl Shift) - 1);
    end;
  end;

begin
  Digits := '';
  DecExp := 0;
  { the number is M times 2 to this power }
  Exp2 := Integer((Bits shr 52) and $7FF) - 1075;
  { outside of this range 64 bits are not enough }
  if (Exp2 < -88) or (Exp2 > 3) then
    Exit(False);
  M := (Bits and ((UInt64(1) shl 52) - 1)) or (UInt64(1) shl 52);
  { 18 or 19 digits before the point, one more than the longest result }
  K := 17 - Trunc((Exp2 + 52) * 0.30102999566398 + 100) + 100;
  { how many bits the product has too much }
  Shift := 2 - Exp2 - K;
  if (K < 0) or (K > 27) or (Shift < 1) or (Shift > 126) then
    Exit(False);
  Pow5 := 1;
  for I := 1 to K do
    Pow5 := Pow5 * 5;
  { an even number also owns the borders of its interval }
  Accept := not Odd(M);
  { four times as big, so that the borders are whole numbers }
  Scale(4 * M, Mid, MidRest);
  Scale(4 * M + 2, High, HighRest);
  if Bits and ((UInt64(1) shl 52) - 1) = 0 then
    { the number below is only half as far away }
    Scale(4 * M - 1, Low, LowRest)
  else
    Scale(4 * M - 2, Low, LowRest);
  LowZeros := Accept and (LowRest = 0);
  MidZeros := MidRest = 0;
  { the upper border itself does not belong to it }
  if not Accept and (HighRest = 0) then
    Dec(High);
  Removed := 0;
  Last := 0;
  { take digits away while both borders still differ }
  while High div 10 > Low div 10 do
  begin
    { remember if only zeros have been taken away }
    LowZeros := LowZeros and (Low mod 10 = 0);
    MidZeros := MidZeros and (Last = 0);
    Last := Mid mod 10;
    Mid := Mid div 10;
    High := High div 10;
    Low := Low div 10;
    Inc(Removed);
  end;
  { the lower border is allowed, so more zeros can go }
  if LowZeros then
    while Low mod 10 = 0 do
    begin
      MidZeros := MidZeros and (Last = 0);
      Last := Mid mod 10;
      Mid := Mid div 10;
      Low := Low div 10;
      Inc(Removed);
    end;
  { exactly a half: stay on the even digit }
  if MidZeros and (Last = 5) and not Odd(Mid) then
    Last := 4;
  { below the border, or rounded up }
  if ((Mid = Low) and not LowZeros) or (Last >= 5) then
    Inc(Mid);
  SetLength(Digits, 20);
  I := 20;
  { the digits from the last to the first }
  repeat
    Digit := Mid mod 10;
    Mid := Mid div 10;
    Digits[I] := Chr(Ord('0') + Digit);
    Dec(I);
  until Mid = 0;
  Delete(Digits, 1, I);
  { the power of ten of the first digit }
  DecExp := Length(Digits) - 1 + Removed - K;
  Result := True;
end;
{$POP}

procedure ShortestDigits(Bits: UInt64;
  out Digits: string; out DecExp: Integer);
var
  E, F: UInt64;
  M: UInt64;
  Exp2, P, S, TotalExp2, BitLenM, CmpRes, CmpLow, CmpHigh: Integer;
  CurDecExp: Integer;
  Num, Den, Nscaled, Dd, Q, R, RR: TBigNum;
  Cnum, Cden, LowN, LowD, HighN, HighD: TBigNum;
  PrevM, NextM: UInt64;
  PrevE: Integer;
  EvenMant: Boolean;
  CQ: TBigNum;
  CS, CandIdx: Integer;
  FirstIsQ: Boolean;
begin
  { most numbers can take the short way }
  if FastShortestDigits(Bits, Digits, DecExp) then
    Exit;
  { the exponent and the fraction of the number }
  E := (Bits shr 52) and $7FF;
  F := Bits and ((UInt64(1) shl 52) - 1);
  { a tiny number has no hidden first bit }
  if E = 0 then
  begin
    M := F;
    Exp2 := -1074;
  end
  else
  begin
    M := F or (UInt64(1) shl 52);
    Exp2 := Integer(E) - 1075;
  end;
  { the number as a fraction of two whole numbers }
  if Exp2 >= 0 then
  begin
    Num := BigShl(BigFromUInt64(M), UInt32(Exp2));
    Den := BigFromInt64(1);
  end
  else
  begin
    Num := BigFromUInt64(M);
    Den := BigShl(BigFromInt64(1), UInt32(-Exp2));
  end;
  { the number below this one }
  if (E = 0) and (M = 1) then
  begin
    PrevM := 0;
    PrevE := Exp2;
  end
  { at a power of two the one below is half as far away }
  else if (F = 0) and (E >= 1) then
  begin
    PrevM := (M shl 1) - 1;
    PrevE := Exp2 - 1;
  end
  else
  begin
    PrevM := M - 1;
    PrevE := Exp2;
  end;
  NextM := M + 1;
  { between the borders all texts lead back to this number }
  MidpointRational(PrevM, PrevE, M, Exp2, LowN, LowD);
  MidpointRational(M, Exp2, NextM, Exp2, HighN, HighD);
  EvenMant := (M and 1) = 0;
  BitLenM := BigBitLength(BigFromUInt64(M));
  TotalExp2 := (BitLenM - 1) + Exp2;
  { a guess from the logarithm, then the exact power of ten }
  DecExp := Integer((Int64(TotalExp2) * 30103) div 100000);
  while CmpXToPow10(Num, Den, DecExp) < 0 do
    Dec(DecExp);
  while CmpXToPow10(Num, Den, DecExp + 1) >= 0 do
    Inc(DecExp);
  Digits := '';
  { try with one digit, then with two and so on }
  for P := 1 to 17 do
  begin
    { the last digit stands for this power of ten }
    S := DecExp - P + 1;
    if S >= 0 then
    begin
      Nscaled := Num;
      Dd := BigMul(Den, Pow10(S));
    end
    else
    begin
      Nscaled := BigMul(Num, Pow10(-S));
      Dd := Den;
    end;
    { the first P digits, and the rest }
    BigFloorDivMod(Nscaled, Dd, Q, R);
    RR := BigAdd(R, R);
    CmpRes := BigCompare(RR, Dd);
    { Try both neighbouring P-digit candidates, closest
      first (ties: even last digit first). Near binade
      boundaries (powers of two) the round-trip interval
      is asymmetric, so the closest candidate can fall
      outside it while its neighbour is inside - CPython's
      dtoa picks the in-interval one. }
    for CandIdx := 0 to 1 do
    begin
      if CmpRes < 0 then
        FirstIsQ := CandIdx = 0
      else if CmpRes > 0 then
        FirstIsQ := CandIdx = 1
      else if (Length(Q.Limbs) > 0) and
        ((Q.Limbs[0] and 1) = 0) then
        FirstIsQ := CandIdx = 0
      else
        FirstIsQ := CandIdx = 1;
      if FirstIsQ then
        CQ := Q
      else
        CQ := BigAdd(Q, BigFromInt64(1));
      CS := S;
      CurDecExp := DecExp;
      { 99 can become 100, which is one digit again }
      if BigEqual(CQ, Pow10(P)) then
      begin
        CQ := Pow10(P - 1);
        Inc(CurDecExp);
        Inc(CS);
      end;
      { the candidate as a fraction too }
      if CS >= 0 then
      begin
        Cnum := BigMul(CQ, Pow10(CS));
        Cden := BigFromInt64(1);
      end
      else
      begin
        Cnum := CQ;
        Cden := Pow10(-CS);
      end;
      { is it between the two borders }
      CmpLow := BigCompare(BigMul(Cnum, LowD),
        BigMul(LowN, Cden));
      CmpHigh := BigCompare(BigMul(Cnum, HighD),
        BigMul(HighN, Cden));
      if ((CmpLow > 0) or ((CmpLow = 0) and EvenMant)) and
        ((CmpHigh < 0) or ((CmpHigh = 0) and EvenMant)) then
      begin
        Digits := BigToString(CQ);
        DecExp := CurDecExp;
        Exit;
      end;
    end;
  end;
end;

function PythonFloatParse(const S: string): Double;
begin
  Result := ParseExactDecimalFloat(S);
end;

function PythonFloatRepr(V: Double): string;
var
  Sign: string;
  Bits: UInt64;
  Digits: string;
  DecPt, ExpVal, DecExpV: Integer;
  Sci: Boolean;
  ResultDigits: string;
begin
  Bits := BitsOf(V);
  { all bits of the exponent set: infinity or no number }
  if ((Bits shr 52) and $7FF) = $7FF then
  begin
    if (Bits and ((UInt64(1) shl 52) - 1)) <> 0 then
    begin
      Result := 'nan';
      Exit;
    end;
    if (Bits shr 63) <> 0 then
      Result := '-inf'
    else
      Result := 'inf';
    Exit;
  end;
  { zero with a sign, which = does not see }
  if Bits = UInt64($8000000000000000) then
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
  if (Bits shr 63) <> 0 then
    Sign := '-';
  ShortestDigits(Bits and UInt64($7FFFFFFFFFFFFFFF),
    Digits, DecExpV);
  { the place of the point, counted from the first digit }
  DecPt := DecExpV + 1;
  { strip leading zeros (adjust DecPt) and trailing zeros }
  while (Length(Digits) > 1) and (Digits[1] = '0') do
  begin
    Delete(Digits, 1, 1);
    Dec(DecPt);
  end;
  while (Length(Digits) > 1) and (Digits[Length(Digits)] = '0') do
    Delete(Digits, Length(Digits), 1);
  { very small and very big numbers are written with an "e" }
  Sci := (DecPt <= -4) or (DecPt >= 17);
  if not Sci then
  begin
    { a whole number: fill up with zeros }
    if DecPt >= Length(Digits) then
      Result := Sign + Digits +
        StringOfChar('0', DecPt - Length(Digits)) + '.0'
    { the point is inside the digits }
    else if DecPt > 0 then
      Result := Sign + Copy(Digits, 1, DecPt) + '.' +
        Copy(Digits, DecPt + 1, Length(Digits))
    { the point is in front of all digits }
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
  { C0 and C1 are never valid, so begin at C2 }
  if (B0 >= $C2) and (B0 <= $DF) and (Pos + 1 <= Length(S)) then
  begin
    B1 := Ord(S[Pos + 1]);
    { the second byte must begin with the bits 10 }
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
  { no UTF-8: take a single byte and show the usual sign }
  CP := $FFFD;
  Len := 1;
  Result := False;
end;

{ Dump output accumulates in the shared PyTypes doubling buffer. }
procedure AppendEscapedString(var OutStr: PyTypes.TStringBuilder;
  const S: string; EnsureAscii: Boolean);
var
  I, Len, RunStart: Integer;
  CP: LongWord;
  B0: Byte;
begin
  SBAppend(OutStr, '"');
  I := 1;
  RunStart := 1;
  while I <= Length(S) do
  begin
    B0 := Ord(S[I]);
    { letters that cannot stay as they are }
    if (B0 = Ord('"')) or (B0 = Ord('\')) or (B0 < $20) or
       (EnsureAscii and (B0 >= $7F)) then
    begin
      { copy all good letters before it at once }
      if I > RunStart then
        SBAppend(OutStr, Copy(S, RunStart, I - RunStart));
      case B0 of
        Ord('"'): SBAppend(OutStr, '\"');
        Ord('\'): SBAppend(OutStr, '\\');
        8: SBAppend(OutStr, '\b');
        12: SBAppend(OutStr, '\f');
        10: SBAppend(OutStr, '\n');
        13: SBAppend(OutStr, '\r');
        9: SBAppend(OutStr, '\t');
      else
        { control characters, and DEL when only ASCII is wanted }
        if (B0 < $20) or (B0 = $7F) then
          SBAppend(OutStr, '\u' + Hex4(B0))
        else
        begin
          DecodeUtf8At(S, I, CP, Len);
          { letters beyond 16 bits need two halves }
          if CP <= $FFFF then
            SBAppend(OutStr, '\u' + Hex4(CP))
          else
          begin
            CP := CP - $10000;
            SBAppend(OutStr, '\u' + Hex4($D800 + (CP shr 10)) +
              '\u' + Hex4($DC00 + (CP and $3FF)));
          end;
          { the other bytes of this letter are done }
          Inc(I, Len - 1);
        end;
      end;
      Inc(I);
      RunStart := I;
    end
    else
      Inc(I);
  end;
  { what is left at the end }
  if Length(S) >= RunStart then
    SBAppend(OutStr, Copy(S, RunStart, Length(S) - RunStart + 1));
  SBAppend(OutStr, '"');
end;

procedure AppendJsonValue(var OutStr: PyTypes.TStringBuilder; const V: TJsonValue;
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
  { one text for each kind of value }
  case V.Kind of
    jkNull: SBAppend(OutStr, 'null');
    jkBool:
      if V.BoolValue then
        SBAppend(OutStr, 'true')
      else
        SBAppend(OutStr, 'false');
    jkNumber:
      begin
        { whole numbers first, as they need no point }
        if V.IsInt then
          SBAppend(OutStr, IntToStr(V.IntValue))
        else if MathX.IsNaN(V.NumberValue) then
        begin
          if not AllowNan then
            raise EJsonError.Create(
              'Out of range float values are not JSON compliant: nan');
          SBAppend(OutStr, 'NaN');
        end
        else if MathX.IsInf(V.NumberValue) then
        begin
          if not AllowNan then
            raise EJsonError.Create(
              'Out of range float values are not JSON compliant: ' +
              BoolToStr(V.NumberValue > 0, 'inf', '-inf'));
          if V.NumberValue > 0 then
            SBAppend(OutStr, 'Infinity')
          else
            SBAppend(OutStr, '-Infinity');
        end
        else
          SBAppend(OutStr, PythonFloatRepr(V.NumberValue));
      end;
    jkString:
      AppendEscapedString(OutStr, V.StringValue, EnsureAscii);
    jkArray:
      begin
        { no line ends inside of an empty array }
        if Length(V.Items) = 0 then
        begin
          SBAppend(OutStr, '[]');
          Exit;
        end;
        if IndentEnabled then
        begin
          { each item stands in a line of its own }
          SBAppend(OutStr, '[' + #10);
          for I := 0 to High(V.Items) do
          begin
            if I > 0 then
              SBAppend(OutStr, ',' + #10);
            SBAppend(OutStr, IndentStr(Level + 1));
            { one level deeper }
            AppendJsonValue(OutStr, V.Items[I], Level + 1, IndentUnit,
              IndentEnabled, Compact, EnsureAscii, SortKeys, AllowNan);
          end;
          SBAppend(OutStr, #10 + IndentStr(Level) + ']');
        end
        else
        begin
          if Compact then
            ItemSep := ','
          else
            ItemSep := ', ';
          SBAppend(OutStr, '[');
          for I := 0 to High(V.Items) do
          begin
            if I > 0 then
              SBAppend(OutStr, ItemSep);
            AppendJsonValue(OutStr, V.Items[I], Level + 1, IndentUnit,
              IndentEnabled, Compact, EnsureAscii, SortKeys, AllowNan);
          end;
          SBAppend(OutStr, ']');
        end;
      end;
    jkObject:
      begin
        if Length(V.Keys) = 0 then
        begin
          SBAppend(OutStr, '{}');
          Exit;
        end;
        { the space after the colon falls away }
        if Compact then
          KeySep := ':'
        else
          KeySep := ': ';
        { sort the numbers, not the values themselves }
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
          SBAppend(OutStr, '{' + #10);
          for I := 0 to High(Order) do
          begin
            if I > 0 then
              SBAppend(OutStr, ',' + #10);
            SBAppend(OutStr, IndentStr(Level + 1));
            AppendEscapedString(OutStr, V.Keys[Order[I]], EnsureAscii);
            SBAppend(OutStr, KeySep);
            AppendJsonValue(OutStr, V.Values[Order[I]], Level + 1,
              IndentUnit, IndentEnabled, Compact, EnsureAscii, SortKeys,
              AllowNan);
          end;
          SBAppend(OutStr, #10 + IndentStr(Level) + '}');
        end
        else
        begin
          if Compact then
            ItemSep := ','
          else
            ItemSep := ', ';
          SBAppend(OutStr, '{');
          for I := 0 to High(Order) do
          begin
            if I > 0 then
              SBAppend(OutStr, ItemSep);
            AppendEscapedString(OutStr, V.Keys[Order[I]], EnsureAscii);
            SBAppend(OutStr, KeySep);
            AppendJsonValue(OutStr, V.Values[Order[I]], Level + 1,
              IndentUnit, IndentEnabled, Compact, EnsureAscii, SortKeys,
              AllowNan);
          end;
          SBAppend(OutStr, '}');
        end;
      end;
  end;
end;

function JsonDump(const V: TJsonValue; Indent: Integer;
  Compact: Boolean; EnsureAscii: Boolean; SortKeys: Boolean;
  AllowNan: Boolean): string;
var
  UnitStr: string;
  B: PyTypes.TStringBuilder;
begin
  PyTypes.SBInit(B);
  { -1 means one line, 0 means lines without an indent }
  if Indent >= 0 then
    UnitStr := StringOfChar(' ', Indent)
  else
    UnitStr := '';
  AppendJsonValue(B, V, 0, UnitStr, Indent >= 0, Compact,
    EnsureAscii, SortKeys, AllowNan);
  Result := PyTypes.SBToString(B);
end;

function JsonDumpWithIndent(const V: TJsonValue;
  const IndentUnit: string; EnsureAscii: Boolean;
  SortKeys: Boolean; AllowNan: Boolean): string;
var
  B: PyTypes.TStringBuilder;
begin
  PyTypes.SBInit(B);
  AppendJsonValue(B, V, 0, IndentUnit, True, False,
    EnsureAscii, SortKeys, AllowNan);
  Result := PyTypes.SBToString(B);
end;

end.
