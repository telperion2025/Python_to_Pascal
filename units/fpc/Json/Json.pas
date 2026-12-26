unit Json;

{ Json - Free Pascal port of Python's json module.

  Translated from CPython Lib/json/decoder.py (scanner semantics,
  including its error messages/positions) and Lib/json/encoder.py
  (output formatting), 3.12 branch, SHA 40533a4, per the
  Python_to_Pascal doctrine: translate the source as closely as
  possible; documented behaviour fills gaps. See NOTICE.md for
  attribution and the change summary (PSF-2.0; full license text in
  LICENSE-PSF.txt).

  Adaptations:
    - Values are the TJsonValue record tree (null/bool/number/string/
      array/object). An int of up to 64 bits is in IntValue; a larger one
      has IsInt False, its digits in IntText and the nearest Double in
      NumberValue, and is written with all its digits. Overflow tokens
      become +/-Inf as in float().
    - Python's JSONDecoder is TJsonDecoder. Its hooks (object_hook,
      object_pairs_hook, parse_float, parse_int, parse_constant) are
      method variables that return a TJsonValue. The object that
      ObjectPairsHook gets has a key twice if the text has it twice.
    - RawDecode counts in bytes, as Copy() needs it; the errors count in
      characters, as Python does.
    - JSONEncoder is TJsonEncoder. The keys of an object are always
      strings here, so skipkeys has no use; JsonKey turns a number, a
      Boolean or null into the key that Python writes for it. A
      TJsonValue holds nothing that JSON has not and never itself, so
      default() and check_circular have no use either.
    - JsonLoadBytes is loads() of bytes: UTF-8, UTF-16 and UTF-32 as
      detect_encoding finds them. json.tool is the unit JsonTool.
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
  SysUtils, Classes, PyTypes;

type
  { JSONDecodeError, and the other errors of the module }
  EJsonError = class(EArgumentException)
  public
    { these are set by the parser: the message without the place, the text
      that was read, and the place as a character index from 0, as a line
      and as a column }
    Msg: string;
    Doc: string;
    Position: Integer;
    LineNo: Integer;
    ColNo: Integer;
  end;

  TStringArray = PyTypes.TStringArray;

  TJsonKind = (jkNull, jkBool, jkNumber, jkString, jkArray, jkObject);

  TJsonValue = record
    Kind: TJsonKind;
    BoolValue: Boolean;
    NumberValue: Double;
    IntValue: Int64;
    IsInt: Boolean;
    { the digits of an int that is too big for IntValue, else '' }
    IntText: string;
    StringValue: string;
    Items: array of TJsonValue;
    Keys: TStringArray;
    Values: array of TJsonValue;
  end;

function JsonNull: TJsonValue;
function JsonBool(B: Boolean): TJsonValue;
function JsonNumber(V: Double): TJsonValue;
function JsonInt(V: Int64): TJsonValue;
{ an int of any size, from its decimal digits }
function JsonBigInt(const Digits: string): TJsonValue;
function JsonString(const S: string): TJsonValue;
function JsonArray(const Items: array of TJsonValue): TJsonValue;
function JsonObject(const Keys: TStringArray;
  const Values: array of TJsonValue): TJsonValue;

function JsonParse(const Text: string): TJsonValue;
function JsonGet(const V: TJsonValue; const Key: string): TJsonValue;

{ json.detect_encoding: the name of the encoding of a JSON text }
function JsonDetectEncoding(const B: RawByteString): string;
{ json.loads of bytes }
function JsonLoadBytes(const B: RawByteString): TJsonValue;
{ json.load: the rest of a stream }
function JsonLoad(Stream: TStream): TJsonValue;
{ json.dump with the usual options }
procedure JsonDumpToStream(const V: TJsonValue; Stream: TStream);

type
  { gets an object that was read, and gives what stands in its place }
  TJsonObjectHook = function(const Obj: TJsonValue): TJsonValue of object;
  { gets the text of a number or of NaN, Infinity and -Infinity }
  TJsonTextHook = function(const Text: string): TJsonValue of object;

  { JSONDecoder; a hook that is nil is not called }
  TJsonDecoder = class
  private
    FStrict: Boolean;
    FObjectHook, FObjectPairsHook: TJsonObjectHook;
    FParseFloat, FParseInt, FParseConstant: TJsonTextHook;
  public
    constructor Create;
    { the value of a whole text }
    function Decode(const S: string): TJsonValue; virtual;
    { the value that begins at byte Idx, counted from 0, and the byte
      after it; white space before it is an error }
    function RawDecode(const S: string; Idx: Integer;
      out EndIdx: Integer): TJsonValue; virtual;
    { False allows control characters inside of strings }
    property Strict: Boolean read FStrict write FStrict;
    property ObjectHook: TJsonObjectHook read FObjectHook
      write FObjectHook;
    { goes before ObjectHook if both are there }
    property ObjectPairsHook: TJsonObjectHook read FObjectPairsHook
      write FObjectPairsHook;
    property ParseFloat: TJsonTextHook read FParseFloat write FParseFloat;
    property ParseInt: TJsonTextHook read FParseInt write FParseInt;
    property ParseConstant: TJsonTextHook read FParseConstant
      write FParseConstant;
  end;

  { JSONEncoder }
  TJsonEncoder = class
  private
    FEnsureAscii, FAllowNan, FSortKeys, FHasIndent: Boolean;
    FIndentUnit, FItemSeparator, FKeySeparator: string;
    FOwnSeparators: Boolean;
  public
    constructor Create;
    { indent=N and indent='text'; NoIndent is indent=None. The separator of
      the items loses its space with an indent, unless SetSeparators is
      called }
    procedure SetIndent(Count: Integer); overload;
    procedure SetIndent(const IndentUnit: string); overload;
    procedure NoIndent;
    procedure SetSeparators(const ItemSep, KeySep: string);
    { the text of a value }
    function Encode(const V: TJsonValue): string; virtual;
    { the same text in the pieces that Python's iterencode yields }
    function IterEncode(const V: TJsonValue): TStringArray; virtual;
    property EnsureAscii: Boolean read FEnsureAscii write FEnsureAscii;
    property AllowNan: Boolean read FAllowNan write FAllowNan;
    property SortKeys: Boolean read FSortKeys write FSortKeys;
    property HasIndent: Boolean read FHasIndent;
    property IndentUnit: string read FIndentUnit;
    property ItemSeparator: string read FItemSeparator;
    property KeySeparator: string read FKeySeparator;
  end;

{ the key that Python writes for a dict key that is a number, a bool or
  None }
function JsonKey(const V: TJsonValue): string;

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
  StrUtils, MathX, BigNum;

// ---- Constructors -----------------------------------------------------

function JsonNull: TJsonValue;
begin
  { set all fields, as none of them has a start value }
  Result.Kind := jkNull;
  Result.BoolValue := False;
  Result.NumberValue := 0.0;
  Result.IntValue := 0;
  Result.IsInt := False;
  Result.IntText := '';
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

function JsonBigInt(const Digits: string): TJsonValue;
var
  N: Int64;
begin
  if TryStrToInt64(Digits, N) then
    Exit(JsonInt(N));
  Result := JsonNull;
  Result.Kind := jkNumber;
  { without zeros at the front and without a plus sign }
  Result.IntText := BigNum.BigToString(BigNum.BigFromString(Digits));
  Result.NumberValue := PythonFloatParse(Result.IntText);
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
    Dec: TJsonDecoder; { the options; nil for the usual ones }
  end;

const
  { more digits than this are refused (sys.get_int_max_str_digits) }
  MAX_INT_DIGITS = 4300;

{ an error at the byte AtPos, which counts from 1 }
function JsonFail(const P: TParser; const Msg: string;
  AtPos: Integer): EJsonError;
var
  Line, Col, Chars, I: Integer;
begin
  Line := 1;
  Col := 1;
  { Python counts characters from 0 }
  Chars := 0;
  { count the lines up to the place of the error }
  for I := 1 to AtPos - 1 do
  begin
    { a byte within a character of UTF-8 does not count }
    if (Ord(P.Text[I]) and $C0) = $80 then
      Continue;
    Inc(Chars);
    if P.Text[I] = #10 then
    begin
      Inc(Line);
      Col := 1;
    end
    else
      Inc(Col);
  end;
  Result := EJsonError.Create(Format(
    '%s: line %d column %d (char %d)', [Msg, Line, Col, Chars]));
  Result.Msg := Msg;
  Result.Doc := P.Text;
  Result.Position := Chars;
  Result.LineNo := Line;
  Result.ColNo := Col;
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
    if (Ord(C) < $20) and ((P.Dec = nil) or P.Dec.Strict) then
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
            CP := ParseHex4(P, EscPos + 1);
            { the first half of a pair: a letter beyond 16 bits }
            if (CP >= $D800) and (CP <= $DBFF) and
                (P.Pos + 1 <= Length(P.Text)) and
                (P.Text[P.Pos] = '\') and (P.Text[P.Pos + 1] = 'u') then
            begin
              SecondPos := P.Pos;
              Inc(P.Pos, 2);
              CP2 := ParseHex4(P, SecondPos + 1);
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
    { in two steps, as FPC takes the constant for a signed number }
    Bits := UInt64($7FF) shl 52;
    Bits := Bits or SignBit;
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
    begin
      Bits := UInt64($7FF) shl 52;
      Bits := Bits or SignBit;
    end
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
  StartPos, SavePos, Digits: Integer;
  Neg, IsWhole: Boolean;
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
  Tok := System.Copy(P.Text, StartPos, P.Pos - StartPos);
  IsWhole := (System.Pos('.', Tok) = 0) and
    (System.Pos('e', LowerCase(Tok)) = 0);
  { the caller may want another value }
  if P.Dec <> nil then
  begin
    if IsWhole and Assigned(P.Dec.ParseInt) then
      Exit(P.Dec.ParseInt(Tok));
    if not IsWhole and Assigned(P.Dec.ParseFloat) then
      Exit(P.Dec.ParseFloat(Tok));
  end;
  Result := JsonNumber(0.0);
  { a whole number that fits stays exact }
  if IsWhole and TryStrToInt64(Tok, Result.IntValue) then
  begin
    Result.IsInt := True;
    Result.NumberValue := Double(Result.IntValue);
    Exit;
  end;
  if IsWhole then
  begin
    Digits := Length(Tok) - Ord(Neg);
    if Digits > MAX_INT_DIGITS then
      { DOWNPORT: raise -> error code }
      raise EJsonError.CreateFmt('Exceeds the limit (%d digits) for ' +
        'integer string conversion: value has %d digits; use ' +
        'sys.set_int_max_str_digits() to increase the limit',
        [MAX_INT_DIGITS, Digits]);
    Result.IntValue := 0;
    Result.IntText := Tok;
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

{ NaN, Infinity and -Infinity }
function ParseConstant(var P: TParser; const Lit: string;
  Value: Double): TJsonValue;
begin
  Result := MatchLiteral(P, Lit, JsonNumber(Value));
  if (P.Dec <> nil) and Assigned(P.Dec.ParseConstant) then
    Result := P.Dec.ParseConstant(Lit);
end;

function ParseArray(var P: TParser; Depth: Integer): TJsonValue;
var
  Count: Integer;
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
  Count := 0;
  while True do
  begin
    { more room than needed, so that a long array does not move often }
    if Count = Length(Result.Items) then
      SetLength(Result.Items, 4 + Count * 2);
    Result.Items[Count] := ParseValue(P, Depth + 1);
    Inc(Count);
    SkipWs(P);
    { the array has no end }
    if P.Pos > Length(P.Text) then
      raise JsonFail(P, 'Expecting '','' delimiter', P.Pos);
    if P.Text[P.Pos] = ']' then
    begin
      Inc(P.Pos);
      SetLength(Result.Items, Count);
      Exit;
    end;
    if P.Text[P.Pos] <> ',' then
      raise JsonFail(P, 'Expecting '','' delimiter', P.Pos);
    Inc(P.Pos);
    SkipWs(P);
  end;
end;

{$PUSH}{$OVERFLOWCHECKS OFF}{$RANGECHECKS OFF}
{ FNV-1a over the bytes of a key }
function KeyHash(const Key: string): LongWord;
var
  I: Integer;
begin
  Result := 2166136261;
  for I := 1 to Length(Key) do
    Result := (Result xor Ord(Key[I])) * 16777619;
end;
{$POP}

{ dict(pairs): a key keeps its first place and gets its last value }
procedure DropDuplicates(var Obj: TJsonValue);
var
  Table: array of Integer;
  I, Count, Size, Slot: Integer;
begin
  if Length(Obj.Keys) < 2 then
    Exit;
  { a power of two, with at least half of the places free }
  Size := 4;
  while Size < Length(Obj.Keys) * 2 do
    Size := Size * 2;
  Table := nil;
  { 0 is a free place, else the number of the key plus 1 }
  SetLength(Table, Size);
  Count := 0;
  for I := 0 to High(Obj.Keys) do
  begin
    Slot := Integer(KeyHash(Obj.Keys[I]) and LongWord(Size - 1));
    while (Table[Slot] <> 0) and
        (Obj.Keys[Table[Slot] - 1] <> Obj.Keys[I]) do
      Slot := (Slot + 1) and (Size - 1);
    if Table[Slot] <> 0 then
    begin
      Obj.Values[Table[Slot] - 1] := Obj.Values[I];
      Continue;
    end;
    { a new key; the ones before it may have become fewer }
    if Count <> I then
    begin
      Obj.Keys[Count] := Obj.Keys[I];
      Obj.Values[Count] := Obj.Values[I];
    end;
    Inc(Count);
    Table[Slot] := Count;
  end;
  SetLength(Obj.Keys, Count);
  SetLength(Obj.Values, Count);
end;

{ what the caller wants in place of an object }
function FinishObject(const P: TParser; var Obj: TJsonValue): TJsonValue;
begin
  if (P.Dec <> nil) and Assigned(P.Dec.ObjectPairsHook) then
    Exit(P.Dec.ObjectPairsHook(Obj));
  DropDuplicates(Obj);
  if (P.Dec <> nil) and Assigned(P.Dec.ObjectHook) then
    Exit(P.Dec.ObjectHook(Obj));
  Result := Obj;
end;

function ParseObject(var P: TParser; Depth: Integer): TJsonValue;
var
  Obj: TJsonValue;
  Count: Integer;
begin
  Obj := JsonNull;
  Obj.Kind := jkObject;
  Inc(P.Pos); { opening brace }
  SkipWs(P);
  { an empty object }
  if (P.Pos <= Length(P.Text)) and (P.Text[P.Pos] = '}') then
  begin
    Inc(P.Pos);
    Exit(FinishObject(P, Obj));
  end;
  Count := 0;
  while True do
  begin
    if (P.Pos > Length(P.Text)) or (P.Text[P.Pos] <> '"') then
      raise JsonFail(P,
        'Expecting property name enclosed in double quotes', P.Pos);
    if Count = Length(Obj.Keys) then
    begin
      SetLength(Obj.Keys, 4 + Count * 2);
      SetLength(Obj.Values, 4 + Count * 2);
    end;
    Obj.Keys[Count] := ParseStringRaw(P);
    SkipWs(P);
    if (P.Pos > Length(P.Text)) or (P.Text[P.Pos] <> ':') then
      raise JsonFail(P, 'Expecting '':'' delimiter', P.Pos);
    Inc(P.Pos);
    SkipWs(P);
    Obj.Values[Count] := ParseValue(P, Depth + 1);
    Inc(Count);
    SkipWs(P);
    if P.Pos > Length(P.Text) then
      raise JsonFail(P, 'Expecting '','' delimiter', P.Pos);
    if P.Text[P.Pos] = '}' then
      Break;
    if P.Text[P.Pos] <> ',' then
      raise JsonFail(P, 'Expecting '','' delimiter', P.Pos);
    Inc(P.Pos);
    SkipWs(P);
  end;
  Inc(P.Pos);
  SetLength(Obj.Keys, Count);
  SetLength(Obj.Values, Count);
  Result := FinishObject(P, Obj);
end;

function ParseValue(var P: TParser; Depth: Integer): TJsonValue;
var
  C: Char;
  StartPos: Integer;
begin
  { a stop before the stack runs over }
  if Depth > 1000 then
    raise JsonFail(P, 'maximum recursion depth exceeded', P.Pos);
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
    'N': Result := ParseConstant(P, 'NaN', MathX.NaN);
    'I': Result := ParseConstant(P, 'Infinity', MathX.Inf);
    '-':
      begin
        if System.Copy(P.Text, P.Pos, 9) = '-Infinity' then
          Result := ParseConstant(P, '-Infinity', -MathX.Inf)
        else
          Result := ParseNumberValue(P);
      end;
    else
      Result := ParseNumberValue(P);
  end;
end;

{ decode(), with the options of Dec }
function DecodeWith(Dec: TJsonDecoder; const Text: string): TJsonValue;
var
  P: TParser;
begin
  P.Text := Text;
  P.Pos := 1;
  P.Dec := Dec;
  SkipWs(P);
  Result := ParseValue(P, 0);
  SkipWs(P);
  { only white space may follow }
  if P.Pos <= Length(Text) then
    raise JsonFail(P, 'Extra data', P.Pos);
end;

function JsonParse(const Text: string): TJsonValue;
var
  P: TParser;
begin
  if System.Copy(Text, 1, 3) = #$EF#$BB#$BF then
  begin
    P.Text := Text;
    P.Pos := 1;
    P.Dec := nil;
    raise JsonFail(P,
      'Unexpected UTF-8 BOM (decode using utf-8-sig)', 1);
  end;
  Result := DecodeWith(nil, Text);
end;

constructor TJsonDecoder.Create;
begin
  inherited Create;
  FStrict := True;
end;

function TJsonDecoder.Decode(const S: string): TJsonValue;
begin
  Result := DecodeWith(Self, S);
end;

function TJsonDecoder.RawDecode(const S: string; Idx: Integer;
  out EndIdx: Integer): TJsonValue;
var
  P: TParser;
begin
  EndIdx := Idx;
  { DOWNPORT: raise -> error code }
  if Idx < 0 then
    raise EJsonError.Create('idx cannot be negative');
  P.Text := S;
  { beyond the end there is no value; the error names the place asked for }
  if Idx > Length(S) then
  begin
    P.Text := S + StringOfChar(' ', Idx - Length(S));
    P.Pos := Idx + 1;
    raise JsonFail(P, 'Expecting value', P.Pos);
  end;
  P.Pos := Idx + 1;
  P.Dec := Self;
  Result := ParseValue(P, 0);
  EndIdx := P.Pos - 1;
end;

// ---- Bytes ------------------------------------------------------------------

function JsonDetectEncoding(const B: RawByteString): string;

  function Has(const Bom: RawByteString): Boolean;
  begin
    Result := System.Copy(B, 1, Length(Bom)) = Bom;
  end;

begin
  if Has(#0#0#$FE#$FF) or Has(#$FF#$FE#0#0) then
    Exit('utf-32');
  if Has(#$FE#$FF) or Has(#$FF#$FE) then
    Exit('utf-16');
  if Has(#$EF#$BB#$BF) then
    Exit('utf-8-sig');
  { JSON begins with ASCII, so the zero bytes tell the encoding }
  if Length(B) >= 4 then
  begin
    if B[1] = #0 then
    begin
      if B[2] <> #0 then
        Exit('utf-16-be');
      Exit('utf-32-be');
    end;
    if B[2] = #0 then
    begin
      if (B[3] <> #0) or (B[4] <> #0) then
        Exit('utf-16-le');
      Exit('utf-32-le');
    end;
  end
  else if Length(B) = 2 then
  begin
    if B[1] = #0 then
      Exit('utf-16-be');
    if B[2] = #0 then
      Exit('utf-16-le');
  end;
  Result := 'utf-8';
end;

{ UnicodeDecodeError; the places count from 0 and Stop is not included }
function DecodeFail(const B: RawByteString; const Enc, Reason: string;
  Start, Stop: Integer): EJsonError;
begin
  if Stop = Start + 1 then
    Result := EJsonError.CreateFmt(
      '''%s'' codec can''t decode byte 0x%s in position %d: %s',
      [Enc, LowerCase(IntToHex(Ord(B[Start + 1]), 2)), Start, Reason])
  else
    Result := EJsonError.CreateFmt(
      '''%s'' codec can''t decode bytes in position %d-%d: %s',
      [Enc, Start, Stop - 1, Reason]);
end;

{ bytes.decode('utf-8', 'surrogatepass'): the same bytes, if they are
  UTF-8 }
procedure CheckUtf8(const B: RawByteString);
var
  I, Need, K: Integer;
  B0, Low, High: Byte;
begin
  I := 1;
  while I <= Length(B) do
  begin
    B0 := Ord(B[I]);
    { the second byte has narrower bounds after some first bytes }
    Low := $80;
    High := $BF;
    case B0 of
      $00..$7F: Need := 0;
      $C2..$DF: Need := 1;
      $E0..$EF: Need := 2;
      $F0..$F4: Need := 3;
    else
      raise DecodeFail(B, 'utf-8', 'invalid start byte', I - 1, I);
    end;
    case B0 of
      $E0: Low := $A0;
      { a surrogate passes, if all of it is there }
      $ED:
        if (I + 2 > Length(B)) or (Ord(B[I + 1]) < $A0) or
            ((Ord(B[I + 2]) and $C0) <> $80) then
          High := $9F;
      $F0: Low := $90;
      $F4: High := $8F;
    end;
    for K := 1 to Need do
    begin
      if I + K > Length(B) then
        raise DecodeFail(B, 'utf-8', 'unexpected end of data', I - 1,
          Length(B));
      if (Ord(B[I + K]) < Low) or (Ord(B[I + K]) > High) then
        raise DecodeFail(B, 'utf-8', 'invalid continuation byte', I - 1,
          I - 1 + K);
      Low := $80;
      High := $BF;
    end;
    Inc(I, Need + 1);
  end;
end;

{ the number in the bytes from I on, which count from 1 }
function UnitAt(const B: RawByteString; I, Size: Integer;
  Big: Boolean): LongWord;
var
  K: Integer;
begin
  Result := 0;
  for K := 0 to Size - 1 do
    if Big then
      Result := (Result shl 8) or Ord(B[I + K])
    else
      Result := Result or (LongWord(Ord(B[I + K])) shl (8 * K));
end;

{ UTF-16 (Size 2) and UTF-32 (Size 4) from byte Start on, as UTF-8;
  surrogates pass }
function DecodeWide(const B: RawByteString; Start, Size: Integer;
  Big: Boolean): string;
var
  I: Integer;
  CP, CP2: LongWord;
  Enc: string;
  Buf: PyTypes.TStringBuilder;
  Letter: string;
begin
  Enc := 'utf-' + IntToStr(Size * 8);
  if Big then
    Enc := Enc + '-be'
  else
    Enc := Enc + '-le';
  PyTypes.SBInit(Buf);
  I := Start;
  while I <= Length(B) do
  begin
    if I + Size - 1 > Length(B) then
      raise DecodeFail(B, Enc, 'truncated data', I - 1, Length(B));
    CP := UnitAt(B, I, Size, Big);
    Inc(I, Size);
    { two halves of a pair make one letter }
    if (Size = 2) and (CP >= $D800) and (CP <= $DBFF) and
        (I + 1 <= Length(B)) then
    begin
      CP2 := UnitAt(B, I, 2, Big);
      if (CP2 >= $DC00) and (CP2 <= $DFFF) then
      begin
        CP := $10000 + ((CP - $D800) shl 10) + (CP2 - $DC00);
        Inc(I, 2);
      end;
    end;
    if CP > $10FFFF then
      raise DecodeFail(B, Enc, 'code point not in range(0x110000)',
        I - 1 - Size, I - 1);
    Letter := '';
    AppendUtf8(Letter, CP);
    PyTypes.SBAppend(Buf, Letter);
  end;
  Result := PyTypes.SBToString(Buf);
end;

{ bytes.decode(detect_encoding(b), 'surrogatepass') }
function DecodeJsonBytes(const B: RawByteString): string;
var
  Enc: string;
begin
  Enc := JsonDetectEncoding(B);
  { a byte order mark is left out }
  case Enc of
    'utf-8-sig':
      begin
        CheckUtf8(System.Copy(B, 4, MaxInt));
        Result := System.Copy(B, 4, MaxInt);
      end;
    'utf-16': Result := DecodeWide(B, 3, 2, B[1] = #$FE);
    'utf-16-be': Result := DecodeWide(B, 1, 2, True);
    'utf-16-le': Result := DecodeWide(B, 1, 2, False);
    'utf-32': Result := DecodeWide(B, 5, 4, B[1] = #0);
    'utf-32-be': Result := DecodeWide(B, 1, 4, True);
    'utf-32-le': Result := DecodeWide(B, 1, 4, False);
  else
    CheckUtf8(B);
    Result := B;
  end;
end;

function JsonLoadBytes(const B: RawByteString): TJsonValue;
begin
  Result := DecodeWith(nil, DecodeJsonBytes(B));
end;

function JsonLoad(Stream: TStream): TJsonValue;
var
  B: RawByteString;
  Got, Count: LongInt;
begin
  B := '';
  Count := 0;
  { the stream may not know its size, so read until nothing comes }
  repeat
    SetLength(B, Count * 2 + 4096);
    Got := Stream.Read(B[Count + 1], Length(B) - Count);
    Inc(Count, Got);
  until Got <= 0;
  SetLength(B, Count);
  Result := JsonLoadBytes(B);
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

type
  { what is written, and how }
  TWriter = record
    Text: PyTypes.TStringBuilder;
    { the pieces of iterencode, if they are wanted }
    WantChunks: Boolean;
    Chunks: TStringArray;
    ChunkCount: Integer;
    EnsureAscii, SortKeys, AllowNan, HasIndent: Boolean;
    IndentUnit, ItemSep, KeySep: string;
  end;

{ here Python yields what it has }
procedure EndChunk(var W: TWriter);
begin
  if not W.WantChunks then
    Exit;
  if W.ChunkCount = Length(W.Chunks) then
    SetLength(W.Chunks, 16 + 2 * W.ChunkCount);
  W.Chunks[W.ChunkCount] := PyTypes.SBToString(W.Text);
  Inc(W.ChunkCount);
  PyTypes.SBReset(W.Text);
end;

function FloatText(V: Double; AllowNan: Boolean): string;
begin
  if MathX.IsNaN(V) then
  begin
    if not AllowNan then
      raise EJsonError.Create(
        'Out of range float values are not JSON compliant: nan');
    Exit('NaN');
  end;
  if MathX.IsInf(V) then
  begin
    if not AllowNan then
      raise EJsonError.Create(
        'Out of range float values are not JSON compliant: ' +
        BoolToStr(V > 0, 'inf', '-inf'));
    if V > 0 then
      Exit('Infinity');
    Exit('-Infinity');
  end;
  Result := PythonFloatRepr(V);
end;

function NumberText(const V: TJsonValue; AllowNan: Boolean): string;
begin
  { whole numbers first, as they need no point }
  if V.IsInt then
    Result := IntToStr(V.IntValue)
  else if V.IntText <> '' then
    Result := V.IntText
  else
    Result := FloatText(V.NumberValue, AllowNan);
end;

procedure WriteValue(var W: TWriter; const V: TJsonValue; Level: Integer);
  forward;

procedure WriteArray(var W: TWriter; const V: TJsonValue; Level: Integer);
var
  I: Integer;
  Before, NewLine: string;
begin
  { no line ends inside of an empty array }
  if Length(V.Items) = 0 then
  begin
    PyTypes.SBAppend(W.Text, '[]');
    EndChunk(W);
    Exit;
  end;
  NewLine := '';
  { each item stands in a line of its own, one level deeper }
  if W.HasIndent then
    NewLine := #10 + StrUtils.DupeString(W.IndentUnit, Level + 1);
  Before := '[' + NewLine;
  for I := 0 to High(V.Items) do
  begin
    PyTypes.SBAppend(W.Text, Before);
    Before := W.ItemSep + NewLine;
    if V.Items[I].Kind in [jkArray, jkObject] then
      EndChunk(W);
    WriteValue(W, V.Items[I], Level + 1);
  end;
  if W.HasIndent then
  begin
    PyTypes.SBAppend(W.Text, #10 +
      StrUtils.DupeString(W.IndentUnit, Level));
    EndChunk(W);
  end;
  PyTypes.SBAppend(W.Text, ']');
  EndChunk(W);
end;

{ the order of the keys: sorts the numbers from First to Last, not the
  values themselves (merge sort) }
procedure SortOrder(const Keys: TStringArray; var Order, Help: TIntArray;
  First, Last: Integer);
var
  Mid, A, B, K: Integer;
begin
  if First >= Last then
    Exit;
  Mid := (First + Last) div 2;
  SortOrder(Keys, Order, Help, First, Mid);
  SortOrder(Keys, Order, Help, Mid + 1, Last);
  for K := First to Last do
    Help[K] := Order[K];
  A := First;
  B := Mid + 1;
  for K := First to Last do
    if (B > Last) or
        ((A <= Mid) and (Keys[Help[A]] <= Keys[Help[B]])) then
    begin
      Order[K] := Help[A];
      Inc(A);
    end
    else
    begin
      Order[K] := Help[B];
      Inc(B);
    end;
end;

procedure WriteObject(var W: TWriter; const V: TJsonValue; Level: Integer);
var
  I: Integer;
  Order, Help: TIntArray;
  NewLine: string;
begin
  if Length(V.Keys) = 0 then
  begin
    PyTypes.SBAppend(W.Text, '{}');
    EndChunk(W);
    Exit;
  end;
  Order := nil;
  SetLength(Order, Length(V.Keys));
  for I := 0 to High(Order) do
    Order[I] := I;
  if W.SortKeys then
  begin
    Help := nil;
    SetLength(Help, Length(Order));
    SortOrder(V.Keys, Order, Help, 0, High(Order));
  end;
  PyTypes.SBAppend(W.Text, '{');
  EndChunk(W);
  NewLine := '';
  if W.HasIndent then
  begin
    NewLine := #10 + StrUtils.DupeString(W.IndentUnit, Level + 1);
    PyTypes.SBAppend(W.Text, NewLine);
    EndChunk(W);
  end;
  for I := 0 to High(Order) do
  begin
    if I > 0 then
    begin
      PyTypes.SBAppend(W.Text, W.ItemSep + NewLine);
      EndChunk(W);
    end;
    AppendEscapedString(W.Text, V.Keys[Order[I]], W.EnsureAscii);
    EndChunk(W);
    PyTypes.SBAppend(W.Text, W.KeySep);
    EndChunk(W);
    WriteValue(W, V.Values[Order[I]], Level + 1);
  end;
  if W.HasIndent then
  begin
    PyTypes.SBAppend(W.Text, #10 +
      StrUtils.DupeString(W.IndentUnit, Level));
    EndChunk(W);
  end;
  PyTypes.SBAppend(W.Text, '}');
  EndChunk(W);
end;

procedure WriteValue(var W: TWriter; const V: TJsonValue; Level: Integer);
begin
  { one text for each kind of value }
  case V.Kind of
    jkNull: PyTypes.SBAppend(W.Text, 'null');
    jkBool: PyTypes.SBAppend(W.Text,
      BoolToStr(V.BoolValue, 'true', 'false'));
    jkNumber: PyTypes.SBAppend(W.Text, NumberText(V, W.AllowNan));
    jkString: AppendEscapedString(W.Text, V.StringValue, W.EnsureAscii);
    jkArray:
      begin
        WriteArray(W, V, Level);
        Exit;
      end;
    jkObject:
      begin
        WriteObject(W, V, Level);
        Exit;
      end;
  end;
  EndChunk(W);
end;

procedure InitWriter(out W: TWriter);
begin
  PyTypes.SBInit(W.Text);
  W.WantChunks := False;
  W.Chunks := nil;
  W.ChunkCount := 0;
  W.EnsureAscii := True;
  W.SortKeys := False;
  W.AllowNan := True;
  W.HasIndent := False;
  W.IndentUnit := '';
  W.ItemSep := ', ';
  W.KeySep := ': ';
end;

function JsonDump(const V: TJsonValue; Indent: Integer;
  Compact: Boolean; EnsureAscii: Boolean; SortKeys: Boolean;
  AllowNan: Boolean): string;
var
  W: TWriter;
begin
  InitWriter(W);
  W.EnsureAscii := EnsureAscii;
  W.SortKeys := SortKeys;
  W.AllowNan := AllowNan;
  { -1 means one line, 0 means lines without an indent }
  W.HasIndent := Indent >= 0;
  if W.HasIndent then
    W.IndentUnit := StringOfChar(' ', Indent);
  if W.HasIndent or Compact then
    W.ItemSep := ',';
  if Compact then
    W.KeySep := ':';
  WriteValue(W, V, 0);
  Result := PyTypes.SBToString(W.Text);
end;

function JsonDumpWithIndent(const V: TJsonValue;
  const IndentUnit: string; EnsureAscii: Boolean;
  SortKeys: Boolean; AllowNan: Boolean): string;
var
  W: TWriter;
begin
  InitWriter(W);
  W.EnsureAscii := EnsureAscii;
  W.SortKeys := SortKeys;
  W.AllowNan := AllowNan;
  W.HasIndent := True;
  W.IndentUnit := IndentUnit;
  W.ItemSep := ',';
  WriteValue(W, V, 0);
  Result := PyTypes.SBToString(W.Text);
end;

procedure JsonDumpToStream(const V: TJsonValue; Stream: TStream);
var
  S: string;
begin
  S := JsonDump(V);
  { never empty }
  Stream.WriteBuffer(S[1], Length(S));
end;

function JsonKey(const V: TJsonValue): string;
begin
  { DOWNPORT: raise -> error code }
  case V.Kind of
    jkString: Result := V.StringValue;
    jkNumber: Result := NumberText(V, True);
    jkBool: Result := BoolToStr(V.BoolValue, 'true', 'false');
    jkNull: Result := 'null';
    jkArray: raise EJsonError.Create('keys must be str, int, float, ' +
      'bool or None, not list');
  else
    raise EJsonError.Create('keys must be str, int, float, bool or ' +
      'None, not dict');
  end;
end;

constructor TJsonEncoder.Create;
begin
  inherited Create;
  FEnsureAscii := True;
  FAllowNan := True;
  FItemSeparator := ', ';
  FKeySeparator := ': ';
end;

procedure TJsonEncoder.SetIndent(Count: Integer);
begin
  { ' ' * Count, which is empty for a negative number }
  if Count < 0 then
    Count := 0;
  SetIndent(StringOfChar(' ', Count));
end;

procedure TJsonEncoder.SetIndent(const IndentUnit: string);
begin
  FHasIndent := True;
  FIndentUnit := IndentUnit;
  if not FOwnSeparators then
    FItemSeparator := ',';
end;

procedure TJsonEncoder.NoIndent;
begin
  FHasIndent := False;
  FIndentUnit := '';
  if not FOwnSeparators then
    FItemSeparator := ', ';
end;

procedure TJsonEncoder.SetSeparators(const ItemSep, KeySep: string);
begin
  FOwnSeparators := True;
  FItemSeparator := ItemSep;
  FKeySeparator := KeySep;
end;

{ write V with the options of an encoder }
procedure EncodeWith(E: TJsonEncoder; const V: TJsonValue;
  WantChunks: Boolean; out W: TWriter);
begin
  InitWriter(W);
  W.WantChunks := WantChunks;
  W.EnsureAscii := E.EnsureAscii;
  W.SortKeys := E.SortKeys;
  W.AllowNan := E.AllowNan;
  W.HasIndent := E.HasIndent;
  W.IndentUnit := E.IndentUnit;
  W.ItemSep := E.ItemSeparator;
  W.KeySep := E.KeySeparator;
  WriteValue(W, V, 0);
end;

function TJsonEncoder.Encode(const V: TJsonValue): string;
var
  W: TWriter;
begin
  EncodeWith(Self, V, False, W);
  Result := PyTypes.SBToString(W.Text);
end;

function TJsonEncoder.IterEncode(const V: TJsonValue): TStringArray;
var
  W: TWriter;
begin
  EncodeWith(Self, V, True, W);
  SetLength(W.Chunks, W.ChunkCount);
  Result := W.Chunks;
end;

end.
