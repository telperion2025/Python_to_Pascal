unit StringX;

{ StringX - Free Pascal port of Python's string module (subset).

  Translated from CPython Lib/string.py (3.12 branch,
  SHA 40533a4): the character-class constants, capwords(), the
  Template class for $-substitutions, and the Formatter class
  (PEP 3101 replacement-field machinery). Template scanning
  transliterates the CPython pattern semantics (escaped $$,
  named, braced, and invalid placeholders, in that order) with
  the _invalid line/col formula reproduced codepoint-exactly.
  Formatter transliterates string.py's Formatter over
  TJsonValue arguments: parse(), vformat()/format() with
  auto-numbering and nested format specs, get_field() with
  attribute/index access, convert_field() (!s/!r/!a), and
  format_field() implementing the format-spec mini-language
  for int/float/str/bool values with exact binary->decimal
  rounding (round-half-even via BigNum). PercentFormat is the
  % operator of str, translated from PyUnicode_Format of
  Objects/unicodeobject.c (CPython 3.12.13).

  Documented gaps/adaptations:
    - Formatter values are TJsonValue trees: ints have any
      size, attribute access supports dict keys and int/float
      real/imag/numerator/denominator only (methods such as str.upper
      are not values), and strings are byte strings with
      UTF-8 decoding for repr/ascii purposes (lone surrogates
      from %c format as CESU-8, invalid UTF-8 bytes escape
      byte-wise). Widths above 16777216 raise OverflowError
      text instead of allocating (CPython would attempt the
      allocation).
    - A Template has the attribute delimiter as a property. A subclass
      with idpattern, braceidpattern, flags or a pattern of its own is
      TPatternTemplate in the unit StringTemplate, which uses the unit
      Re.
    - Mappings are parallel TStringArray.of names/values instead of
      dicts; Substitute's mapping-then-kwargs form searches the
      kwargs arrays first (ChainMap order). Values are already
      strings (CPython applies str() to values).
    - static_order-style laziness does not arise here; an empty
      Delimiter raises EStringTemplateError (documented
      precondition, where CPython's compiled pattern degenerates).
    - Whitespace/Printable are module variables assigned once at
      initialization (typed string constants cannot be built by
      concatenation in FPC); treat them as constants. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Json, BigNum;

const
  AsciiLowercase: string = 'abcdefghijklmnopqrstuvwxyz';
  AsciiUppercase: string = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  AsciiLetters: string = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ';
  Digits: string = '0123456789';
  HexDigits: string = '0123456789abcdefABCDEF';
  OctDigits: string = '01234567';
  Punctuation: string = '!"#$%&''()*+,-./:;<=>?@[\]^_`{|}~';

var
  { CPython module constants (assigned at initialization; do not mutate). }
  Whitespace: string;
  Printable: string;

const
  { JSON arrays carrying this StringValue are Python tuples }
  PyTupleTag = #0'tuple';
  { a JSON object whose first key is this one stands for a value that JSON
    has no kind for; the unit Ast uses the same key for its literals }
  PyValueTag = '_lit';

type
  EStringTemplateError = class(EArgumentException);

  EStringTemplateKeyError = class(EStringTemplateError)
  public
    KeyName: string;
  end;

  TTemplate = class
  protected
    type
      { with a pattern of its own there are two more. mkEmpty: the name is
        empty; mkUnknown: none of the groups matched }
      TMatchKind = (mkEscaped, mkNamed, mkBraced, mkInvalid, mkEmpty,
        mkUnknown);
    var
      { where the group "invalid" of the last match is, from 1; 0: it has
        none }
      FInvalidAt: Integer;
    { finds the next placeholder at or after Cursor, which begins with 1,
      and moves Cursor past it. MatchStart and MatchEnd are its first and
      last byte. }
    function NextMatch(var Cursor: Integer; out Kind: TMatchKind;
      out Name: string; out MatchStart, MatchEnd: Integer): Boolean; virtual;
    procedure ValidateDelimiter; virtual;
  private
    FTemplate: string;
    FDelimiter: string;
    function ByteAt(Pos: Integer): Byte;
    function StartsWithAt(Pos: Integer; const Sub: string): Boolean;
    function IsIdStartAt(Pos: Integer): Boolean;
    function IsIdCharAt(Pos: Integer): Boolean;
    function SubstituteCore(Safe: Boolean;
      const MapNames, MapValues, KwNames, KwValues: TStringArray): string;
  public
    constructor Create(const ATemplate: string);
    property TemplateText: string read FTemplate;
    property Delimiter: string read FDelimiter write FDelimiter;
    function Substitute(const Names, Values: TStringArray): string;
    function Substitute(const MapNames, MapValues, KwNames,
      KwValues: TStringArray): string;
    function SafeSubstitute(const Names, Values: TStringArray): string;
    function SafeSubstitute(const MapNames, MapValues, KwNames,
      KwValues: TStringArray): string;
    function IsValid: Boolean;
    function GetIdentifiers: TStringArray;
  end;

function Capwords(const S: string): string;
function Capwords(const S: string; const Sep: string): string;

{ ---- Formatter (PEP 3101) ---- }

type
  EStringFormatterError = class(EArgumentException);
  EFormatterValueError = class(EStringFormatterError);
  EFormatterKeyError = class(EStringFormatterError)
  public
    KeyName: string;
  end;
  EFormatterIndexError = class(EStringFormatterError);
  EFormatterAttributeError = class(EStringFormatterError);
  EFormatterTypeError = class(EStringFormatterError);
  EFormatterOverflowError = class(EStringFormatterError);

  TFormatParseItem = record
    LiteralText: string;
    HasField: Boolean;
    FieldName: string;
    FormatSpec: string;
    Conversion: string; { '', 's', 'r', 'a' }
  end;

  TFormatParseArray = array of TFormatParseItem;
  TJsonValueArray = array of TJsonValue;

  TStringFormatter = class
  public
    function Parse(const FormatString: string): TFormatParseArray;
    function Format(const FormatString: string;
      const Args: array of TJsonValue): string; overload;
    function Format(const FormatString: string;
      const Args: array of TJsonValue;
      const KwNames: TStringArray;
      const KwValues: array of TJsonValue): string; overload;
    function VFormat(const FormatString: string;
      const Args: array of TJsonValue;
      const KwNames: TStringArray;
      const KwValues: array of TJsonValue): string;
    function GetField(const FieldName: string;
      const Args: array of TJsonValue;
      const KwNames: TStringArray;
      const KwValues: array of TJsonValue;
      out Obj: TJsonValue; out ArgUsed: string): Boolean;
    function ConvertField(const Value: TJsonValue;
      const Conversion: string): TJsonValue;
    function FormatField(const Value: TJsonValue;
      const FormatSpec: string): string;
  end;

{ Python str()/repr()/ascii() over TJsonValue (used by the
  Formatter conversions; also handy standalone). }
function PythonStrOf(const V: TJsonValue): string;
{ FPC addition: tuples as tagged JSON arrays (see PyTupleTag) }
function PyTuple(const Items: array of TJsonValue): TJsonValue;
function IsPyTuple(const V: TJsonValue): Boolean;
{ FPC addition: complex numbers as objects with the keys _lit, re and im,
  as AstLiteralEval of the unit Ast gives them }
function PyComplex(Re, Im: Double): TJsonValue;
function IsPyComplex(const V: TJsonValue): Boolean;
{ the two parts; V must be a PyComplex }
procedure PyComplexParts(const V: TJsonValue; out Re, Im: Double);
{ repr() of the complex number }
function PythonComplexRepr(Re, Im: Double): string;
function PythonReprOf(const V: TJsonValue): string;
function PythonAsciiOf(const V: TJsonValue): string;
function PythonReprStr(const S: string): string;
function PythonAsciiStr(const S: string): string;
{ repr() of the bytes in S }
function PythonReprBytes(const S: RawByteString): string;
{ split() of bytes, or with Unicode of a str, at white space }
function PythonSplit(const S: string; Unicode: Boolean = False):
  TStringArray;
{ int(S) of ASCII digits, as of bytes; False for ValueError. A number that
  Int64 cannot hold raises an OverflowError. }
function PythonInt(const S: string; out V: Int64): Boolean;
{ int(S) of a str, with the digits and the white space of every script }
function PythonIntOfStr(const S: string; out V: Int64): Boolean;
{ the same for a number of any size. More than 4300 digits are an
  EPyValueError. }
function PythonBigOfStr(const S: string; out V: TBigNum): Boolean;
{ S with ASCII digits in place of the digits of other scripts, and spaces in
  place of white space; any other character beyond ASCII is a question mark
  (_PyUnicode_TransformDecimalAndSpaceToASCII) }
function PythonAsciiDecimal(const S: string): string;
{ str.isidentifier(), with the letters and digits of every script }
function PythonIsIdentifier(const S: string): Boolean;
{ shared helpers: decode one UTF-8 code point at Pos (False when the
  bytes there are not valid UTF-8; Len is then 1), and CPython's
  str.isprintable test for one code point }
function FmtUtf8Decode(const S: string; Pos: Integer;
  out Cp: Integer; out Len: Integer): Boolean;
function FmtIsPrintableCp(Cp: Integer): Boolean;

{ Fmt % Args: Args is a PyTuple of several values, or one value; an object
  serves %(name)s. The errors are the EFormatter ones. }
function PercentFormat(const Fmt: string; const Args: TJsonValue): string;

implementation

uses
  Math, FormatX, PyErrors, PyStr;

{ a simple repr() for the keys in messages; it always uses single quotes }
function ReprStr(const S: string): string;
var
  I, B: Integer;
begin
  Result := '''';
  for I := 1 to Length(S) do
  begin
    B := Byte(Ord(S[I]));
    case B of
      39: Result := Result + '\''';
      92: Result := Result + '\\';
      10: Result := Result + '\n';
      13: Result := Result + '\r';
      9: Result := Result + '\t';
    else
      { control bytes; bytes above 127 are kept as they are }
      if (B < 32) or (B = 127) then
        Result := Result + Format('\x%.2x', [B])
      else
        Result := Result + S[I];
    end;
  end;
  Result := Result + '''';
end;

{ ---- capwords ---- }

{ without a separator: split at runs of white space, join with one space }
function Capwords(const S: string): string;
var
  Words: TStringArray;
  I: Integer;
begin
  Words := PyStr.Split(S);
  for I := 0 to High(Words) do
    Words[I] := PyStr.Capitalize(Words[I]);
  Result := PyStr.Join(' ', Words);
end;

{ with a separator: split at each one, so empty pieces are kept }
function Capwords(const S: string; const Sep: string): string;
var
  Words: TStringArray;
  I: Integer;
begin
  if Sep = '' then
    raise EStringTemplateError.Create('empty separator');
  Words := PyStr.Split(S, Sep);
  for I := 0 to High(Words) do
    Words[I] := PyStr.Capitalize(Words[I]);
  Result := PyStr.Join(Sep, Words);
end;

{ ---- Template ---- }

const
  UNKNOWN_GROUP = 'Unrecognized named group in pattern';

constructor TTemplate.Create(const ATemplate: string);
begin
  inherited Create;
  FTemplate := ATemplate;
  FDelimiter := '$';
end;

{ the caller can change the delimiter, so it is checked at each use }
procedure TTemplate.ValidateDelimiter;
begin
  if FDelimiter = '' then
    raise EStringTemplateError.Create('delimiter must not be empty');
end;

{ 0 past either end, so the scanning loops need no bounds test }
function TTemplate.ByteAt(Pos: Integer): Byte;
begin
  if (Pos >= 1) and (Pos <= Length(FTemplate)) then
    Result := Byte(Ord(FTemplate[Pos]))
  else
    Result := 0;
end;

function TTemplate.StartsWithAt(Pos: Integer; const Sub: string): Boolean;
begin
  if Pos < 1 then
    Exit(False);
  Result := Copy(FTemplate, Pos, Length(Sub)) = Sub;
end;

{ the pattern [_a-z] of Python, which ignores the case }
function TTemplate.IsIdStartAt(Pos: Integer): Boolean;
var
  B: Byte;
begin
  B := ByteAt(Pos);
  Result := (B = Ord('_')) or ((B >= Ord('a')) and (B <= Ord('z'))) or
    ((B >= Ord('A')) and (B <= Ord('Z')));
end;

function TTemplate.IsIdCharAt(Pos: Integer): Boolean;
var
  B: Byte;
begin
  B := ByteAt(Pos);
  Result := IsIdStartAt(Pos) or ((B >= Ord('0')) and (B <= Ord('9')));
end;

function TTemplate.NextMatch(var Cursor: Integer; out Kind: TMatchKind;
  out Name: string; out MatchStart, MatchEnd: Integer): Boolean;
var
  DelimLen, AfterDelim, EndPos: Integer;
begin
  Result := False;
  Kind := mkInvalid;
  Name := '';
  MatchStart := 0;
  MatchEnd := 0;
  FInvalidAt := 0;
  DelimLen := Length(FDelimiter);
  while Cursor <= Length(FTemplate) do
  begin
    if StartsWithAt(Cursor, FDelimiter) then
    begin
      MatchStart := Cursor;
      AfterDelim := Cursor + DelimLen;
      { escaped: two delimiters }
      if StartsWithAt(AfterDelim, FDelimiter) then
      begin
        Kind := mkEscaped;
        MatchEnd := AfterDelim + DelimLen - 1;
        Cursor := MatchEnd + 1;
        Result := True;
        Exit;
      end;
      { named: delimiter + identifier }
      if IsIdStartAt(AfterDelim) then
      begin
        EndPos := AfterDelim;
        while IsIdCharAt(EndPos) do
          Inc(EndPos);
        Kind := mkNamed;
        Name := Copy(FTemplate, AfterDelim, EndPos - AfterDelim);
        MatchEnd := EndPos - 1;
        Cursor := EndPos;
        Result := True;
        Exit;
      end;
      { braced: delimiter, brace, identifier, brace }
      if (ByteAt(AfterDelim) = Ord('{')) and IsIdStartAt(AfterDelim + 1) then
      begin
        EndPos := AfterDelim + 1;
        while IsIdCharAt(EndPos) do
          Inc(EndPos);
        if ByteAt(EndPos) = Ord('}') then
        begin
          Kind := mkBraced;
          Name := Copy(FTemplate, AfterDelim + 1, EndPos - (AfterDelim + 1));
          MatchEnd := EndPos;
          Cursor := EndPos + 1;
          Result := True;
          Exit;
        end;
      end;
      { bare: neither a name, a brace nor a second delimiter follows }
      { invalid: bare delimiter }
      Kind := mkInvalid;
      MatchEnd := AfterDelim - 1;
      FInvalidAt := AfterDelim;
      Cursor := AfterDelim;
      Result := True;
      Exit;
    end;
    Inc(Cursor);
  end;
end;

{ invalid bytes count as one character each }
function DecodeCPsUpTo(const S: string; ByteCount: Integer): TIntArray;
{ Decode the first ByteCount bytes as UTF-8 codepoints (invalid bytes
  become their byte value). Used only for _invalid line/col math. }
var
  I, B, CP, Extra, J, N: Integer;
  Valid: Boolean;
begin
  Result := nil;
  SetLength(Result, ByteCount);
  N := 0;
  I := 1;
  while I <= ByteCount do
  begin
    { the lead byte tells how many bytes follow }
    B := Byte(Ord(S[I]));
    if B < $80 then
    begin
      CP := B;
      Extra := 0;
    end
    else if (B and $E0) = $C0 then
    begin
      CP := B and $1F;
      Extra := 1;
    end
    else if (B and $F0) = $E0 then
    begin
      CP := B and $0F;
      Extra := 2;
    end
    else if (B and $F8) = $F0 then
    begin
      CP := B and $07;
      Extra := 3;
    end
    else
    begin
      CP := B;
      Extra := 0;
    end;
    Valid := True;
    { the bytes that follow must all be there and look like 10xxxxxx }
    if Extra > 0 then
    begin
      if I + Extra > ByteCount then
        Valid := False
      else
        for J := 1 to Extra do
        begin
          if (Byte(Ord(S[I + J])) and $C0) <> $80 then
          begin
            Valid := False;
            Break;
          end;
          CP := (CP shl 6) or (Byte(Ord(S[I + J])) and $3F);
        end;
      { refuse overlong forms, values above the limit, and surrogates }
      if Valid then
      begin
        if (Extra = 1) and (CP < $80) then Valid := False
        else if (Extra = 2) and (CP < $800) then Valid := False
        else if (Extra = 3) and (CP < $10000) then Valid := False
        else if CP > $10FFFF then Valid := False
        else if (CP >= $D800) and (CP <= $DFFF) then Valid := False;
      end;
    end;
    { a valid sequence is one character; else only this byte is taken }
    if Valid then
    begin
      Result[N] := CP;
      Inc(N);
      Inc(I, Extra + 1);
    end
    else
    begin
      Result[N] := B;
      Inc(N);
      Inc(I);
    end;
  end;
  SetLength(Result, N);
end;

{ the line ends that str.splitlines knows }
function IsLineBoundaryStart(const CPs: TIntArray; I: Integer): Boolean;
var
  CP: Integer;
begin
  CP := CPs[I];
  Result := (CP = 10) or (CP = 13) or (CP = 11) or (CP = 12) or
    (CP = 28) or (CP = 29) or (CP = 30) or (CP = 133) or
    (CP = 8232) or (CP = 8233);
end;

procedure InvalidLineCol(const S: string; InvalidBytePos: Integer;
  out LineNo, ColNo: Integer);
{ Transliteration of _invalid's line/col formula over the prefix
  before InvalidBytePos (1-based byte index just past the delimiter). }
var
  CPs: TIntArray;
  LineLens: TIntArray;
  I, Cur, Total, SumPrev: Integer;
begin
  { only the text before the bad placeholder counts }
  CPs := DecodeCPsUpTo(S, InvalidBytePos - 1);
  LineLens := nil;
  Cur := 0;
  I := 0;
  { collect the length of each line, its line end included }
  while I < Length(CPs) do
  begin
    Inc(Cur);
    if IsLineBoundaryStart(CPs, I) then
    begin
      { CR LF is one line end }
      if (CPs[I] = 13) and (I + 1 < Length(CPs)) and (CPs[I + 1] = 10) then
      begin
        Inc(Cur);
        Inc(I);
      end;
      SetLength(LineLens, Length(LineLens) + 1);
      LineLens[High(LineLens)] := Cur;
      Cur := 0;
    end;
    Inc(I);
  end;
  { the last line, which has no line end }
  if Cur > 0 then
  begin
    SetLength(LineLens, Length(LineLens) + 1);
    LineLens[High(LineLens)] := Cur;
  end;
  { the placeholder is at the very start }
  if Length(LineLens) = 0 then
  begin
    LineNo := 1;
    ColNo := 1;
    Exit;
  end;
  { the column is the length of the last line, as the formula of Python has it
    }
  Total := Length(CPs);
  SumPrev := 0;
  for I := 0 to Length(LineLens) - 2 do
    SumPrev := SumPrev + LineLens[I];
  LineNo := Length(LineLens);
  ColNo := Total - SumPrev;
end;

{ a linear search; the first entry of that name wins }
function LookupPair(const Names, Values: TStringArray;
  const Key: string; out Value: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  Value := '';
  for I := 0 to High(Names) do
    if Names[I] = Key then
    begin
      Value := Values[I];
      Result := True;
      Exit;
    end;
end;

{ the common part of substitute and safe_substitute }
function TTemplate.SubstituteCore(Safe: Boolean;
  const MapNames, MapValues, KwNames, KwValues: TStringArray): string;
var
  Cursor, SegStart, MatchStart, MatchEnd: Integer;
  Kind: TMatchKind;
  Name, Value: string;
  Found: Boolean;
  LineNo, ColNo: Integer;
  KeyErr: EStringTemplateKeyError;
begin
  ValidateDelimiter;
  if (Length(MapNames) <> Length(MapValues)) or
    (Length(KwNames) <> Length(KwValues)) then
    raise EStringTemplateError.Create(
      'mapping names/values length mismatch');
  Result := '';
  Cursor := 1;
  SegStart := 1;
  { copy the text between the placeholders, and replace each one }
  while NextMatch(Cursor, Kind, Name, MatchStart, MatchEnd) do
  begin
    Result := Result + Copy(FTemplate, SegStart, MatchStart - SegStart);
    case Kind of
      mkEscaped:
        Result := Result + FDelimiter;
      mkNamed, mkBraced:
        begin
          { the keyword arguments win over the mapping }
          Found := LookupPair(KwNames, KwValues, Name, Value) or
            LookupPair(MapNames, MapValues, Name, Value);
          if Found then
            Result := Result + Value
          else if Safe then
            { safe: the placeholder stays in the text as it was written }
            Result := Result +
              Copy(FTemplate, MatchStart, MatchEnd - MatchStart + 1)
          else
          begin
            { KeyError shows the repr of the name; KeyName holds the plain
              name }
            KeyErr := EStringTemplateKeyError.Create(ReprStr(Name));
            KeyErr.KeyName := Name;
            raise KeyErr;
          end;
        end;
      mkEmpty, mkUnknown:
        raise EStringTemplateError.Create(UNKNOWN_GROUP);
    else { mkInvalid }
      if Safe then
        Result := Result +
          Copy(FTemplate, MatchStart, MatchEnd - MatchStart + 1)
      else
      begin
        InvalidLineCol(FTemplate, FInvalidAt, LineNo, ColNo);
        raise EStringTemplateError.Create(Format(
          'Invalid placeholder in string: line %d, col %d',
          [LineNo, ColNo]));
      end;
    end;
    SegStart := MatchEnd + 1;
  end;
  { the text after the last placeholder }
  Result := Result + Copy(FTemplate, SegStart, Length(FTemplate) - SegStart + 1);
end;

function TTemplate.Substitute(const Names, Values: TStringArray): string;
begin
  Result := SubstituteCore(False, Names, Values, nil, nil);
end;

function TTemplate.Substitute(const MapNames, MapValues, KwNames,
  KwValues: TStringArray): string;
begin
  Result := SubstituteCore(False, MapNames, MapValues, KwNames, KwValues);
end;

function TTemplate.SafeSubstitute(const Names, Values: TStringArray): string;
begin
  Result := SubstituteCore(True, Names, Values, nil, nil);
end;

function TTemplate.SafeSubstitute(const MapNames, MapValues, KwNames,
  KwValues: TStringArray): string;
begin
  Result := SubstituteCore(True, MapNames, MapValues, KwNames, KwValues);
end;

function TTemplate.IsValid: Boolean;
var
  Cursor, MatchStart, MatchEnd: Integer;
  Kind: TMatchKind;
  Name: string;
begin
  ValidateDelimiter;
  Result := True;
  Cursor := 1;
  while NextMatch(Cursor, Kind, Name, MatchStart, MatchEnd) do
    { one bad delimiter is enough }
    if FInvalidAt > 0 then
      Exit(False)
    else if Kind = mkUnknown then
      raise EStringTemplateError.Create(UNKNOWN_GROUP);
end;

function TTemplate.GetIdentifiers: TStringArray;
var
  Cursor, MatchStart, MatchEnd, I: Integer;
  Kind: TMatchKind;
  Name: string;
  Seen: Boolean;
begin
  ValidateDelimiter;
  Result := nil;
  Cursor := 1;
  while NextMatch(Cursor, Kind, Name, MatchStart, MatchEnd) do
  begin
    if Kind in [mkEmpty, mkUnknown] then
      raise EStringTemplateError.Create(UNKNOWN_GROUP);
    { escaped and invalid ones have no name }
    if (Kind = mkNamed) or (Kind = mkBraced) then
    begin
      Seen := False;
      { each name once, in the order of its first use }
      for I := 0 to High(Result) do
        if Result[I] = Name then
          Seen := True;
      if not Seen then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Name;
      end;
    end;
  end;
end;

{ ---- Formatter helpers ---- }

function FmtIsDigit(C: Char): Boolean;
begin
  Result := (C >= '0') and (C <= '9');
end;

function FmtAllDigits(const S: string): Boolean;
var
  I: Integer;
begin
  Result := Length(S) > 0;
  if not Result then
    Exit;
  for I := 1 to Length(S) do
    if not FmtIsDigit(S[I]) then
      Exit(False);
end;

{ two hexadecimal digits, in lower case }
function FmtHex2(V: Integer): string;
const
  HexD: string = '0123456789abcdef';
begin
  Result := HexD[(V shr 4) and 15 + 1] + HexD[(V and 15) + 1];
end;

function FmtHex4(V: Integer): string;
begin
  Result := FmtHex2((V shr 8) and $FF) + FmtHex2(V and $FF);
end;

function FmtHex8(V: Integer): string;
begin
  Result := FmtHex4((V shr 16) and $FFFF) + FmtHex4(V and $FFFF);
end;

{ Decode one UTF-8 sequence at Pos (1-based). Returns False
  (Cp = byte value, Len = 1) for invalid bytes. }
function FmtUtf8Decode(const S: string; Pos: Integer;
  out Cp: Integer; out Len: Integer): Boolean;
var
  B0, B1, B2, B3: Integer;
begin
  Cp := Byte(S[Pos]);
  Len := 1;
  Result := True;
  if Cp < $80 then
    { one byte: ASCII }
    Exit;
  { two bytes; $C0 and $C1 would be overlong, so they are not valid }
  if (Cp >= $C2) and (Cp <= $DF) then
  begin
    if Pos + 1 > Length(S) then
      Exit(False);
    B1 := Byte(S[Pos + 1]);
    if (B1 and $C0) <> $80 then
      Exit(False);
    Cp := ((Cp and $1F) shl 6) or (B1 and $3F);
    Len := 2;
    Exit;
  end;
  { three bytes: also check for overlong forms and surrogates }
  if (Cp >= $E0) and (Cp <= $EF) then
  begin
    if Pos + 2 > Length(S) then
      Exit(False);
    B1 := Byte(S[Pos + 1]);
    B2 := Byte(S[Pos + 2]);
    if ((B1 and $C0) <> $80) or ((B2 and $C0) <> $80) then
      Exit(False);
    B0 := Cp;
    Cp := ((B0 and $0F) shl 12) or ((B1 and $3F) shl 6) or
      (B2 and $3F);
    if (Cp < $800) or ((Cp >= $D800) and (Cp <= $DFFF)) then
      Exit(False);
    Len := 3;
    Exit;
  end;
  { four bytes, up to U+10FFFF }
  if (Cp >= $F0) and (Cp <= $F4) then
  begin
    if Pos + 3 > Length(S) then
      Exit(False);
    B1 := Byte(S[Pos + 1]);
    B2 := Byte(S[Pos + 2]);
    B3 := Byte(S[Pos + 3]);
    if ((B1 and $C0) <> $80) or ((B2 and $C0) <> $80) or
      ((B3 and $C0) <> $80) then
      Exit(False);
    B0 := Cp;
    Cp := ((B0 and $07) shl 18) or ((B1 and $3F) shl 12) or
      ((B2 and $3F) shl 6) or (B3 and $3F);
    if (Cp < $10000) or (Cp > $10FFFF) then
      Exit(False);
    Len := 4;
    Exit;
  end;
  { a byte that cannot start a sequence }
  Result := False;
  Cp := Byte(S[Pos]);
  Len := 1;
end;

{ len() of Python: the number of code points, not of bytes }
function FmtCpCount(const S: string): Integer;
var
  I, Cp, L: Integer;
begin
  Result := 0;
  I := 1;
  while I <= Length(S) do
  begin
    FmtUtf8Decode(S, I, Cp, L);
    Inc(Result);
    Inc(I, L);
  end;
end;

function FmtCpAt(const S: string; Index: Integer): string;
{ codepoint at 0-based index, as its source bytes ('' if OOB) }
var
  I, Cp, L, K: Integer;
begin
  Result := '';
  I := 1;
  K := 0;
  while I <= Length(S) do
  begin
    FmtUtf8Decode(S, I, Cp, L);
    if K = Index then
      Exit(Copy(S, I, L));
    Inc(K);
    Inc(I, L);
  end;
end;

{$I nonprintable.inc}

function FmtIsPrintableCp(Cp: Integer): Boolean;
{ CPython Py_UNICODE_ISPRINTABLE (str.isprintable), from the
  generated range table: binary search for a range holding Cp }
var
  Lo, Hi, Mid: Integer;
begin
  { the quick way for ASCII }
  if (Cp >= 32) and (Cp < 127) then
    Exit(True);
  Lo := 0;
  Hi := NonPrintableCount - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if Cp < NonPrintableRanges[Mid, 0] then
      Hi := Mid - 1
    else if Cp > NonPrintableRanges[Mid, 1] then
      Lo := Mid + 1
    else
      Exit(False);
  end;
  Result := True;
end;

{ the shortest escape that can hold the code point }
function FmtEscapeCp(Cp: Integer): string;
begin
  if Cp <= $FF then
    Result := '\x' + FmtHex2(Cp)
  else if Cp <= $FFFF then
    Result := '\u' + FmtHex4(Cp)
  else
    Result := '\U' + FmtHex8(Cp);
end;

{ AsciiMode is for ascii(), which escapes all that is not ASCII }
function PythonReprStrCore(const S: string;
  AsciiMode: Boolean): string;
var
  I, Cp, L: Integer;
  Quote: Char;
  Valid: Boolean;
begin
  { double quotes only when the text has a single quote and no double one }
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Quote := '"'
  else
    Quote := '''';
  Result := Quote;
  I := 1;
  while I <= Length(S) do
  begin
    Valid := FmtUtf8Decode(S, I, Cp, L);
    if Valid and (L = 1) then
    begin
      case Cp of
        92: Result := Result + '\\';
        10: Result := Result + '\n';
        13: Result := Result + '\r';
        9: Result := Result + '\t';
        { 39 is the single quote, 34 the double quote }
        39:
          begin
            if Quote = Chr(39) then
              Result := Result + '\' + Chr(39)
            else
              Result := Result + Chr(39);
          end;
        34:
          begin
            if Quote = '"' then
              Result := Result + '\' + '\"'
            else
              Result := Result + '"';
          end;
      else
        { the other control characters get a \x escape }
        if (Cp >= 32) and (Cp < 127) then
          Result := Result + Chr(Cp)
        else
          Result := Result + '\x' + FmtHex2(Cp);
      end;
    end
    { a character of more than one byte }
    else if Valid then
    begin
      if AsciiMode or (not FmtIsPrintableCp(Cp)) then
        Result := Result + FmtEscapeCp(Cp)
      else
        Result := Result + Copy(S, I, L);
    end
    else if (Byte(S[I]) = $ED) and (I + 2 <= Length(S)) and
      (Byte(S[I + 1]) >= $A0) and (Byte(S[I + 1]) <= $BF) and
      ((Byte(S[I + 2]) and $C0) = $80) then
    begin
      { a lone surrogate (kept as its 3-byte encoding): repr shows
        it as \udXXX, as CPython does }
      Cp := $D000 or ((Byte(S[I + 1]) and $3F) shl 6) or
        (Byte(S[I + 2]) and $3F);
      L := 3;
      Result := Result + FmtEscapeCp(Cp);
    end
    { a byte that is no valid UTF-8 }
    else
      Result := Result + '\x' + FmtHex2(Byte(S[I]));
    Inc(I, L);
  end;
  Result := Result + Quote;
end;

function PythonReprStr(const S: string): string;
begin
  Result := PythonReprStrCore(S, False);
end;

function PythonAsciiStr(const S: string): string;
begin
  Result := PythonReprStrCore(S, True);
end;

{ FPC addition: a JSON array whose StringValue is PyTupleTag stands for
  a Python tuple (repr with parentheses, a trailing comma for one item,
  type name 'tuple'). }
function PyTuple(const Items: array of TJsonValue): TJsonValue;
begin
  Result := JsonArray(Items);
  Result.StringValue := PyTupleTag;
end;

function IsPyTuple(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkArray) and (V.StringValue = PyTupleTag);
end;

function PyComplex(Re, Im: Double): TJsonValue;
var
  R, I: TJsonValue; { see docs/STYLE.md, AArch64 temporaries }
begin
  R := Json.JsonNumber(Re);
  I := Json.JsonNumber(Im);
  Result := Json.JsonObject([PyValueTag, 're', 'im'],
    [Json.JsonString('complex'), R, I]);
end;

function IsPyComplex(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkObject) and (Length(V.Keys) = 3) and
    (V.Keys[0] = PyValueTag) and (V.Values[0].StringValue = 'complex');
end;

procedure PyComplexParts(const V: TJsonValue; out Re, Im: Double);
begin
  Re := V.Values[1].NumberValue;
  Im := V.Values[2].NumberValue;
end;

{ one part: the repr of a float without its '.0' }
function ComplexPart(F: Double; WithSign: Boolean): string;
begin
  Result := Json.PythonFloatRepr(F);
  if (Length(Result) > 2) and
    (Copy(Result, Length(Result) - 1, 2) = '.0') then
    SetLength(Result, Length(Result) - 2);
  if WithSign and (Result[1] <> '-') then
    Result := '+' + Result;
end;

{ complex_repr in Objects/complexobject.c }
function PythonComplexRepr(Re, Im: Double): string;
begin
  { a real part of 0 is left out, one of -0.0 is not }
  if (Re = 0) and (PInt64(@Re)^ >= 0) then
    Result := ComplexPart(Im, False) + 'j'
  else
    Result := '(' + ComplexPart(Re, False) + ComplexPart(Im, True) + 'j)';
end;

function SeqOpen(const V: TJsonValue): string;
begin
  if IsPyTuple(V) then
    Result := '('
  else
    Result := '[';
end;

function SeqClose(const V: TJsonValue): string;
begin
  if not IsPyTuple(V) then
    Result := ']'
  { one item needs the comma, or it would not be a tuple }
  else if Length(V.Items) = 1 then
    Result := ',)'
  else
    Result := ')';
end;

{ str() of a value; the items inside a container always use repr() }
function PythonStrOf(const V: TJsonValue): string;
var
  I: Integer;
  Re, Im: Double;
begin
  case V.Kind of
    jkNull: Result := 'None';
    jkBool:
      if V.BoolValue then
        Result := 'True'
      else
        Result := 'False';
    jkNumber:
      if V.IsInt then
        Result := IntToStr(V.IntValue)
      { an integer that Int64 cannot hold }
      else if V.IntText <> '' then
        Result := V.IntText
      else
        Result := PythonFloatRepr(V.NumberValue);
    jkString: Result := V.StringValue;
    jkArray:
      begin
        Result := SeqOpen(V);
        for I := 0 to High(V.Items) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + PythonReprOf(V.Items[I]);
        end;
        Result := Result + SeqClose(V);
      end;
    jkObject:
      begin
        if IsPyComplex(V) then
        begin
          PyComplexParts(V, Re, Im);
          Exit(PythonComplexRepr(Re, Im));
        end;
        Result := '{';
        for I := 0 to High(V.Keys) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + PythonReprStr(V.Keys[I]) + ': ' +
            PythonReprOf(V.Values[I]);
        end;
        Result := Result + '}';
      end;
  end;
end;

{ repr() differs from str() only for strings, alone or inside containers }
function PythonReprOf(const V: TJsonValue): string;
var
  I: Integer;
begin
  case V.Kind of
    jkString: Result := PythonReprStr(V.StringValue);
    jkArray:
      begin
        Result := SeqOpen(V);
        for I := 0 to High(V.Items) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + PythonReprOf(V.Items[I]);
        end;
        Result := Result + SeqClose(V);
      end;
    jkObject:
      begin
        if IsPyComplex(V) then
          Exit(PythonStrOf(V));
        Result := '{';
        for I := 0 to High(V.Keys) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + PythonReprStr(V.Keys[I]) + ': ' +
            PythonReprOf(V.Values[I]);
        end;
        Result := Result + '}';
      end;
  else
    Result := PythonStrOf(V);
  end;
end;

{ as PythonReprOf, with all that is not ASCII escaped }
function PythonAsciiOf(const V: TJsonValue): string;
var
  I: Integer;
begin
  case V.Kind of
    jkString: Result := PythonAsciiStr(V.StringValue);
    jkArray:
      begin
        Result := SeqOpen(V);
        for I := 0 to High(V.Items) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + PythonAsciiOf(V.Items[I]);
        end;
        Result := Result + SeqClose(V);
      end;
    jkObject:
      begin
        if IsPyComplex(V) then
          Exit(PythonStrOf(V));
        Result := '{';
        for I := 0 to High(V.Keys) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + PythonAsciiStr(V.Keys[I]) + ': ' +
            PythonAsciiOf(V.Values[I]);
        end;
        Result := Result + '}';
      end;
  else
    Result := PythonStrOf(V);
  end;
end;

{ ---- TStringFormatter.Parse (formatter_parser) ---- }

function TStringFormatter.Parse(
  const FormatString: string): TFormatParseArray;
var
  { the pieces found so far, and the plain text since the last one }
  Items: TFormatParseArray;
  Lit: string;
  I, N, Depth: Integer;
  C: Char;
  FieldName, Spec, Conv: string;

  { adds one piece: text, with or without a field after it }
  procedure AddItem(const LitText: string; HasF: Boolean;
    const FN, FS, CV: string);
  begin
    SetLength(Items, Length(Items) + 1);
    Items[High(Items)].LiteralText := LitText;
    Items[High(Items)].HasField := HasF;
    Items[High(Items)].FieldName := FN;
    Items[High(Items)].FormatSpec := FS;
    Items[High(Items)].Conversion := CV;
  end;

begin
  Items := nil;
  Lit := '';
  I := 1;
  N := Length(FormatString);
  while I <= N do
  begin
    C := FormatString[I];
    if C = '{' then
    begin
      { a doubled brace is a plain one; the text up to it is a piece of its
        own }
      if (I < N) and (FormatString[I + 1] = '{') then
      begin
        Lit := Lit + '{';
        Inc(I, 2);
        if Lit <> '' then
          AddItem(Lit, False, '', '', '');
        Lit := '';
        Continue;
      end;
      Inc(I);
      if I > N then
        raise EFormatterValueError.Create(
          'Single ''{'' encountered in format string');
      FieldName := '';
      { the field name goes up to the conversion, the format spec or the end }
      while I <= N do
      begin
        C := FormatString[I];
        if (C = '!') or (C = ':') or (C = '}') then
          Break;
        if C = '{' then
          raise EFormatterValueError.Create(
            'unexpected ''{'' in field name');
        { inside brackets the characters ! and : are part of the key }
        if C = '[' then
        begin
          { up to the bracket that closes it, or to the end }
          while (I <= N) and (FormatString[I] <> ']') do
          begin
            FieldName := FieldName + FormatString[I];
            Inc(I);
          end;
          Continue;
        end;
        FieldName := FieldName + C;
        Inc(I);
      end;
      if I > N then
        raise EFormatterValueError.Create(
          'expected ''}'' before end of string');
      Conv := '';
      Spec := '';
      { the conversion is a single character, then : or the end must follow }
      if FormatString[I] = '!' then
      begin
        Inc(I);
        if I > N then
          raise EFormatterValueError.Create(
            'end of string while looking for conversion specifier');
        Conv := FormatString[I];
        Inc(I);
        if I > N then
          raise EFormatterValueError.Create(
            'unmatched ''{'' in format spec');
        if (FormatString[I] <> ':') and
          (FormatString[I] <> '}') then
          raise EFormatterValueError.Create(
            'expected '':'' after conversion specifier');
      end;
      { the format spec may hold fields itself, so count the braces }
      if FormatString[I] = ':' then
      begin
        Inc(I);
        Depth := 0;
        while I <= N do
        begin
          C := FormatString[I];
          if C = '{' then
            Inc(Depth)
          else if C = '}' then
          begin
            { the brace that closes this field }
            if Depth = 0 then
              Break;
            Dec(Depth);
          end;
          Spec := Spec + C;
          Inc(I);
        end;
        if I > N then
          raise EFormatterValueError.Create(
            'unmatched ''{'' in format spec');
      end;
      Inc(I); { consume close brace }
      AddItem(Lit, True, FieldName, Spec, Conv);
      Lit := '';
    end
    else if C = '}' then
    begin
      { a doubled closing brace is a plain one too }
      if (I < N) and (FormatString[I + 1] = '}') then
      begin
        Lit := Lit + '}';
        Inc(I, 2);
        if Lit <> '' then
          AddItem(Lit, False, '', '', '');
        Lit := '';
      end
      else
        raise EFormatterValueError.Create(
          'Single ''}'' encountered in format string');
    end
    else
    begin
      Lit := Lit + C;
      Inc(I);
    end;
  end;
  { text after the last field }
  if Lit <> '' then
    AddItem(Lit, False, '', '', '');
  Result := Items;
end;

{ ---- field access ---- }

{ the type name that Python would show in an error message }
function FmtTypeName(const V: TJsonValue): string;
begin
  case V.Kind of
    jkNull: Result := 'NoneType';
    jkBool: Result := 'bool';
    jkNumber:
      if V.IsInt or (V.IntText <> '') then
        Result := 'int'
      else
        Result := 'float';
    jkString: Result := 'str';
    jkArray:
      if IsPyTuple(V) then
        Result := 'tuple'
      else
        Result := 'list';
    jkObject:
      if IsPyComplex(V) then
        Result := 'complex'
      else
        Result := 'dict';
  else
    Result := 'object';
  end;
end;

function FmtKeyIndex(const S: string;
  out IsInt: Boolean; out IntVal: Int64): Boolean;
var
  I: Integer;
begin
  { returns True if usable as int index (all digits) }
  IntVal := 0;
  IsInt := FmtAllDigits(S);
  Result := IsInt;
  if not IsInt then
    Exit;
  { parse with saturation beyond Int64 }
  IntVal := 0;
  { more digits than an Int64 holds: any index that large is out of range }
  for I := 1 to Length(S) do
  begin
    if IntVal > 100000000000000000 then
      IntVal := 9223372036854775807
    else
      IntVal := IntVal * 10 + (Ord(S[I]) - Ord('0'));
  end;
end;

{ only numbers have attributes that a format string can use here }
function FmtGetAttr(const Obj: TJsonValue;
  const Name: string): TJsonValue;
var
  Found: Boolean;
  I: Integer;
begin
  case Obj.Kind of
    jkObject:
      raise EFormatterAttributeError.Create(SysUtils.Format(
        '''dict'' object has no attribute ''%s''', [Name]));
    jkNumber:
      if Obj.IsInt or (Obj.IntText <> '') then
      begin
        { an int has four of them, and is its own real part and numerator }
        if Name = 'real' then
          Result := Obj
        else if Name = 'imag' then
          Result := JsonInt(0)
        else if Name = 'numerator' then
          Result := Obj
        else if Name = 'denominator' then
          Result := JsonInt(1)
        else
          raise EFormatterAttributeError.Create(Format(
            '''int'' object has no attribute ''%s''', [Name]));
      end
      else
      begin
        { a float has only real and imag }
        if Name = 'real' then
          Result := JsonNumber(Obj.NumberValue)
        else if Name = 'imag' then
          Result := JsonNumber(0.0)
        else
          raise EFormatterAttributeError.Create(Format(
            '''float'' object has no attribute ''%s''', [Name]));
      end;
    { a bool answers like the int 0 or 1 }
    jkBool:
      if Name = 'real' then
      begin
        if Obj.BoolValue then
          Result := JsonInt(1)
        else
          Result := JsonInt(0);
      end
      else if Name = 'imag' then
        Result := JsonInt(0)
      else if Name = 'numerator' then
      begin
        if Obj.BoolValue then
          Result := JsonInt(1)
        else
          Result := JsonInt(0);
      end
      else if Name = 'denominator' then
        Result := JsonInt(1)
      else
        raise EFormatterAttributeError.Create(Format(
          '''bool'' object has no attribute ''%s''', [Name]));
  else
    raise EFormatterAttributeError.Create(Format(
      '''%s'' object has no attribute ''%s''',
      [FmtTypeName(Obj), Name]));
  end;
end;

{ obj[key], where a key of digits only is an integer }
function FmtGetItem(const Obj: TJsonValue;
  IsIntKey: Boolean; IntKey: Int64; const StrKey: string): TJsonValue;
var
  I: Integer;
  Found: Boolean;
begin
  case Obj.Kind of
    jkArray:
      begin
        if not IsIntKey then
          raise EFormatterTypeError.Create(
            FmtTypeName(Obj) + ' indices must be integers or slices, not str');
        if (IntKey < 0) or (IntKey >= Length(Obj.Items)) then
          raise EFormatterIndexError.Create(
            FmtTypeName(Obj) + ' index out of range');
        Result := Obj.Items[Integer(IntKey)];
      end;
    jkObject:
      begin
        { the keys of a JSON object are strings, so an integer never matches }
        if IsIntKey then
          raise EFormatterKeyError.Create(IntToStr(IntKey));
        Found := False;
        Result := JsonNull;
        { no early exit: the last of equal keys wins, as in a dict }
        for I := 0 to High(Obj.Keys) do
          if Obj.Keys[I] = StrKey then
          begin
            Result := Obj.Values[I];
            Found := True;
          end;
        if not Found then
          raise EFormatterKeyError.Create(PythonReprStr(StrKey));
      end;
    jkString:
      begin
        if not IsIntKey then
          raise EFormatterTypeError.Create(
            'string indices must be integers, not ''str''');
        if (IntKey < 0) or
          { a string is indexed by characters, not by bytes }
          (IntKey >= FmtCpCount(Obj.StringValue)) then
          raise EFormatterIndexError.Create(
            'string index out of range');
        Result := JsonString(FmtCpAt(Obj.StringValue,
          Integer(IntKey)));
      end;
  else
    raise EFormatterTypeError.Create(Format(
      '''%s'' object is not subscriptable',
      [FmtTypeName(Obj)]));
  end;
end;

function TStringFormatter.GetField(const FieldName: string;
  const Args: array of TJsonValue;
  const KwNames: TStringArray;
  const KwValues: array of TJsonValue;
  out Obj: TJsonValue; out ArgUsed: string): Boolean;
var
  I, J: Integer;
  First, Comp: string;
  IsIntKey: Boolean;
  IntKey: Int64;
  Found: Boolean;
begin
  { the errors are exceptions, so the result is always True }
  Result := True;
  { the first part names an argument, by number or by keyword }
  { split first component }
  I := 1;
  while (I <= Length(FieldName)) and
    (FieldName[I] <> '.') and (FieldName[I] <> '[') do
    Inc(I);
  First := Copy(FieldName, 1, I - 1);
  ArgUsed := First;
  FmtKeyIndex(First, IsIntKey, IntKey);
  if IsIntKey then
  begin
    if (IntKey < 0) or (IntKey >= Length(Args)) then
      raise EFormatterIndexError.Create(
        'tuple index out of range');
    Obj := Args[Integer(IntKey)];
  end
  else
  begin
    Found := False;
    Obj := JsonNull;
    for J := 0 to High(KwNames) do
      if KwNames[J] = First then
      begin
        Obj := KwValues[J];
        Found := True;
      end;
    if not Found then
    begin
      raise EFormatterKeyError.Create(PythonReprStr(First));
    end;
  end;
  { rest components }
  while I <= Length(FieldName) do
  begin
    { .name asks for an attribute }
    if FieldName[I] = '.' then
    begin
      Inc(I);
      J := I;
      while (J <= Length(FieldName)) and
        (FieldName[J] <> '.') and (FieldName[J] <> '[') do
        Inc(J);
      Comp := Copy(FieldName, I, J - I);
      if Comp = '' then
        raise EFormatterValueError.Create(
          'Empty attribute in format string');
      Obj := FmtGetAttr(Obj, Comp);
      I := J;
    end
    else if FieldName[I] = '[' then
    begin
      { [key] asks for an item; the key ends at the next closing bracket }
      Inc(I);
      J := I;
      while (J <= Length(FieldName)) and
        (FieldName[J] <> ']') do
        Inc(J);
      if J > Length(FieldName) then
        raise EFormatterValueError.Create(
          'Missing '']'' in format string');
      Comp := Copy(FieldName, I, J - I);
      if Comp = '' then
        raise EFormatterValueError.Create(
          'Empty attribute in format string');
      FmtKeyIndex(Comp, IsIntKey, IntKey);
      Obj := FmtGetItem(Obj, IsIntKey, IntKey, Comp);
      I := J + 1;
    end
    else
      raise EFormatterValueError.Create('Only ''.'' or ''['' may follow ' +
        ''']'' in format field specifier');
  end;
end;

{ !s, !r and !a turn the value into a string first }
function TStringFormatter.ConvertField(const Value: TJsonValue;
  const Conversion: string): TJsonValue;
begin
  if Conversion = '' then
    Result := Value
  else if Conversion = 's' then
    Result := JsonString(PythonStrOf(Value))
  else if Conversion = 'r' then
    Result := JsonString(PythonReprOf(Value))
  else if Conversion = 'a' then
    Result := JsonString(PythonAsciiOf(Value))
  else
    raise EFormatterValueError.Create(
      'Unknown conversion specifier ' + Conversion);
end;

{ ---- format-spec parsing ---- }

{ one parsed spec:
  [[fill]align][sign][#][0][width][grouping][.precision][type] }
type
  TFormatSpecRec = record
    Fill: string;
    HasFill: Boolean;
    Align: Char;
    HasAlign: Boolean;
    Sign: Char;
    { z: no minus sign for a number that is shown as zero }
    NoNegZero: Boolean;
    Alt: Boolean;
    Zero: Boolean;
    Width: Integer;
    HasWidth: Boolean;
    Grouping: Char;
    HasPrecision: Boolean;
    Precision: Integer;
    TypeChar: Char;
    HasType: Boolean;
    Raw: string;
  end;

{ a limit of ours, so that a width cannot use up the memory }
const
  FmtMaxWidth = 16777216;

function FmtInvalidSpec(const Spec, TypeName: string): string;
begin
  Result := 'Invalid format specifier ' +
    '''' + Spec + ''' for object of type ''' + TypeName + '''';
end;

function FmtIsAlign(C: Char): Boolean;
begin
  Result := (C = '<') or (C = '>') or (C = '=') or (C = '^');
end;

{ a type character in a message }
function FmtTypeText(C: Char): string;
begin
  if (C > ' ') and (C <= #126) then
    Result := C
  else
    Result := '\x' + LowerCase(IntToHex(Ord(C), 1));
end;

procedure FmtUnknownCode(C: Char; const TypeName: string);
begin
  raise EFormatterValueError.CreateFmt(
    'Unknown format code ''%s'' for object of type ''%s''',
    [FmtTypeText(C), TypeName]);
end;

{ parse_internal_render_format_spec: reads the parts in their fixed order,
  each of them optional }
function ParseFormatSpec(const Spec, TypeName: string): TFormatSpecRec;
var
  P, L, Cp, CLen: Integer;

  { the digits at P as a number; False if there are none. Python would run
    out of memory with a number that is cut here. }
  function ReadNumber(out Value: Integer): Boolean;
  var
    V: Int64;
  begin
    V := 0;
    Result := False;
    while (P <= L) and FmtIsDigit(Spec[P]) do
    begin
      Result := True;
      if V > (High(Int64) - (Ord(Spec[P]) - Ord('0'))) div 10 then
        raise EFormatterValueError.Create(
          'Too many decimal digits in format string');
      V := V * 10 + (Ord(Spec[P]) - Ord('0'));
      Inc(P);
    end;
    if V > High(Integer) then
      V := High(Integer);
    Value := Integer(V);
  end;

  procedure CommaAndUnderscore;
  begin
    raise EFormatterValueError.Create(
      'Cannot specify both '','' and ''_''.');
  end;

var
  Shown: Char;
begin
  { start with no part given; #0 means that a character is absent }
  Result.Fill := '';
  Result.HasFill := False;
  Result.Align := #0;
  Result.HasAlign := False;
  Result.Sign := #0;
  Result.NoNegZero := False;
  Result.Alt := False;
  Result.Zero := False;
  Result.Width := 0;
  Result.HasWidth := False;
  Result.Grouping := #0;
  Result.HasPrecision := False;
  Result.Precision := 0;
  Result.TypeChar := #0;
  Result.HasType := False;
  Result.Raw := Spec;
  L := Length(Spec);
  P := 1;
  { [[fill]align] }
  if L >= 2 then
  { a fill is any one character, but only when an align sign follows it }
  begin
    FmtUtf8Decode(Spec, 1, Cp, CLen);
    if (P + CLen <= L) and FmtIsAlign(Spec[P + CLen]) then
    begin
      Result.Fill := Copy(Spec, 1, CLen);
      Result.HasFill := True;
      Result.Align := Spec[P + CLen];
      Result.HasAlign := True;
      P := P + CLen + 1;
    end;
  end;
  { an align sign without a fill }
  if (not Result.HasAlign) and (P <= L) and
    FmtIsAlign(Spec[P]) then
  begin
    Result.Align := Spec[P];
    Result.HasAlign := True;
    Inc(P);
  end;
  if (P <= L) and (Spec[P] in ['+', '-', ' ']) then
  begin
    Result.Sign := Spec[P];
    Inc(P);
  end;
  if (P <= L) and (Spec[P] = 'z') then
  begin
    Result.NoNegZero := True;
    Inc(P);
  end;
  if (P <= L) and (Spec[P] = '#') then
  begin
    Result.Alt := True;
    Inc(P);
  end;
  { with a fill this 0 is a digit of the width }
  if (P <= L) and (Spec[P] = '0') and not Result.HasFill then
  begin
    Result.Zero := True;
    Inc(P);
  end;
  Result.HasWidth := ReadNumber(Result.Width);
  if Result.Width > FmtMaxWidth then
    raise EFormatterOverflowError.Create('string width too large');
  { the two grouping signs exclude each other }
  if (P <= L) and (Spec[P] = ',') then
  begin
    Result.Grouping := ',';
    Inc(P);
  end;
  if (P <= L) and (Spec[P] = '_') then
  begin
    if Result.Grouping <> #0 then
      CommaAndUnderscore;
    Result.Grouping := '_';
    Inc(P);
  end;
  if (P <= L) and (Spec[P] = ',') and (Result.Grouping = '_') then
    CommaAndUnderscore;
  if (P <= L) and (Spec[P] = '.') then
  begin
    Inc(P);
    Result.HasPrecision := ReadNumber(Result.Precision);
    if not Result.HasPrecision then
      raise EFormatterValueError.Create(
        'Format specifier missing precision');
  end;
  { one character at most may be left }
  if P <= L then
  begin
    FmtUtf8Decode(Spec, P, Cp, CLen);
    if P + CLen - 1 <> L then
      raise EFormatterValueError.Create(FmtInvalidSpec(Spec, TypeName));
    { no type is beyond ASCII }
    if Cp > 127 then
    begin
      if Result.Grouping <> #0 then
        raise EFormatterValueError.CreateFmt(
          'Cannot specify ''%s'' with ''\x%s''.', [Result.Grouping,
          LowerCase(IntToHex(Cp, 1))]);
      raise EFormatterValueError.CreateFmt(
        'Unknown format code ''\x%s'' for object of type ''%s''',
        [LowerCase(IntToHex(Cp, 1)), TypeName]);
    end;
    Result.TypeChar := Chr(Cp);
    Result.HasType := True;
  end;
  { the types that can have separators; Shown is the type of a str }
  Shown := Result.TypeChar;
  if (Shown = #0) and (TypeName = 'str') then
    Shown := 's';
  if (Result.Grouping <> #0) and
    not (Shown in [#0, 'd', 'e', 'f', 'g', 'E', 'G', '%', 'F']) and
    not ((Result.Grouping = '_') and (Shown in ['b', 'o', 'x', 'X'])) then
    raise EFormatterValueError.CreateFmt('Cannot specify ''%s'' with ' +
      '''%s''.', [Result.Grouping, FmtTypeText(Shown)]);
end;

{ the fill and the alignment after the defaults for numbers and texts }
procedure EffectiveFillAlign(const SP: TFormatSpecRec;
  Numeric: Boolean; out Fill: string; out Align: Char);
begin
  Fill := SP.Fill;
  if not SP.HasFill then
    Fill := ' ';
  Align := SP.Align;
  { the 0 flag fills with zeros, unless a fill was given }
  if SP.Zero and (not SP.HasFill) then
    Fill := '0';
  if not SP.HasAlign then
  begin
    if SP.Zero then
    begin
      { = puts the zeros between the sign and the digits }
      if Numeric then
        Align := '='
      else
        Align := '<';
    end
    else if Numeric then
      Align := '>'
    else
      Align := '<';
  end;
end;

function RepeatFill(const Fill: string; Count: Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Count do
    Result := Result + Fill;
end;

{ pads the parts to the width, which counts characters }
function FmtPad(const SignS, Prefix, Body, Suffix: string;
  const SP: TFormatSpecRec; Numeric: Boolean): string;
var
  Fill: string;
  Align: Char;
  Total, Pad, Left: Integer;
  Core: string;
begin
  Core := SignS + Prefix + Body + Suffix;
  if not SP.HasWidth then
    Exit(Core);
  { the width of the whole, sign and prefix included }
  Total := FmtCpCount(Core);
  Pad := SP.Width - Total;
  if Pad <= 0 then
    Exit(Core);
  EffectiveFillAlign(SP, Numeric, Fill, Align);
  case Align of
    '<': Result := Core + RepeatFill(Fill, Pad);
    '^':
      { centered: an odd blank goes to the right }
      begin
        Left := Pad div 2;
        Result := RepeatFill(Fill, Left) + Core +
          RepeatFill(Fill, Pad - Left);
      end;
    { the padding stands after the sign and the prefix }
    '=':
      Result := SignS + Prefix + RepeatFill(Fill, Pad) +
        Body + Suffix;
  else
    Result := RepeatFill(Fill, Pad) + Core;
  end;
end;

{ puts the separator between groups, counted from the right }
function GroupDigits(const Digits: string; Grouping: Char;
  GroupSize: Integer): string;
var
  I, N, First: Integer;
begin
  if (Grouping = #0) or (GroupSize <= 0) then
    Exit(Digits);
  N := Length(Digits);
  if N <= GroupSize then
    Exit(Digits);
  { the first group is the one that may be shorter }
  First := N mod GroupSize;
  if First = 0 then
    First := GroupSize;
  Result := Copy(Digits, 1, First);
  I := First + 1;
  while I <= N do
  begin
    Result := Result + Grouping + Copy(Digits, I, GroupSize);
    Inc(I, GroupSize);
  end;
end;

{ joins sign, prefix, whole part and rest, with grouping and padding }
function AssembleNumeric(const SignS, Prefix, IntRaw, Rest: string;
  const SP: TFormatSpecRec; GroupSize: Integer): string;
var
  Fill: string;
  Align: Char;
  Grouped, Zeros: string;
  Z, Total, J: Integer;
begin
  Grouped := GroupDigits(IntRaw, SP.Grouping, GroupSize);
  EffectiveFillAlign(SP, True, Fill, Align);
  { padding zeros are grouped as well, so add them before the separators }
  if (SP.Grouping <> #0) and SP.HasWidth and
    (Align = '=') and (Fill = '0') then
  begin
    Z := 0;
    repeat
      Zeros := '';
      for J := 1 to Z do
        Zeros := Zeros + '0';
      Grouped := GroupDigits(Zeros + IntRaw,
        SP.Grouping, GroupSize);
      Total := FmtCpCount(SignS + Prefix + Grouped + Rest);
      { a separator can make the result one longer than the width, as in
        Python }
      if Total >= SP.Width then
        Break;
      Inc(Z);
    until False;
    Exit(SignS + Prefix + Grouped + Rest);
  end;
  Result := FmtPad(SignS, Prefix, Grouped + Rest, '', SP, True);
end;

{ the sign to show: always for negative numbers, else as the spec asks }
function SignFor(const SP: TFormatSpecRec; Neg: Boolean): string;
begin
  if Neg then
    Result := '-'
  else if SP.Sign = '+' then
    Result := '+'
  else if SP.Sign = ' ' then
    Result := ' '
  else
    Result := '';
end;

{ the same for a float with these digits, for the z flag }
function FloatSignFor(const SP: TFormatSpecRec; Neg: Boolean;
  const IntRaw, Rest: string): string;
var
  I: Integer;
  Digits: string;
begin
  if Neg and SP.NoNegZero then
  begin
    Neg := False;
    Digits := IntRaw + Rest;
    for I := 1 to Length(Digits) do
    begin
      { the digits of an exponent do not count }
      if Digits[I] in ['e', 'E'] then
        Break;
      if Digits[I] in ['1'..'9'] then
        Neg := True;
    end;
  end;
  Result := SignFor(SP, Neg);
end;

{ ---- exact decimal core ---- }

{ a number as an exact decimal, so that rounding is always right }
type
  TExactDec = record
    Neg: Boolean;
    IsZero: Boolean;
    Num: TBigNum; { positive }
    Q: Integer; { value = Num * 10^Q }
  end;

function ExactFromDouble(V: Double): TExactDec;
var
  Bits: UInt64;
  ExpField: Integer;
  Mant: UInt64;
  E2: Integer;
begin
  { take the double apart: 1 sign, 11 exponent and 52 mantissa bits }
  Move(V, Bits, SizeOf(Bits));
  Result.Neg := (Bits shr 63) <> 0;
  ExpField := Integer((Bits shr 52) and $7FF);
  { exponent 0: a subnormal number or zero, without the hidden bit }
  if ExpField = 0 then
  begin
    Mant := Bits and UInt64($FFFFFFFFFFFFF);
    E2 := -1074;
  end
  else
  begin
    Mant := (Bits and UInt64($FFFFFFFFFFFFF)) or
      (UInt64(1) shl 52);
    E2 := ExpField - 1075;
  end;
  { zero keeps its sign, so -0.0 can be shown }
  Result.IsZero := Mant = 0;
  if Result.IsZero then
  begin
    Result.Num := BigZero;
    Result.Q := 0;
    Exit;
  end;
  { a whole number: shift it }
  if E2 >= 0 then
  begin
    Result.Num := BigShl(BigFromUInt64(Mant), UInt32(E2));
    Result.Q := 0;
  end
  else
  { m / 2^k is m * 5^k / 10^k, so a fraction becomes a decimal too }
  begin
    Result.Num := BigMul(BigFromUInt64(Mant),
      BigPow(BigFromInt64(5), UInt64(-E2)));
    Result.Q := E2;
  end;
end;

function ExactFromInt64(V: Int64): TExactDec;
var
  Mag: UInt64;
begin
  Result.Neg := V < 0;
  if V < 0 then
    { the detour over V + 1 is for the lowest Int64, whose negation overflows
      }
    Mag := UInt64(-(V + 1)) + 1
  else
    Mag := UInt64(V);
  Result.IsZero := Mag = 0;
  Result.Num := BigFromUInt64(Mag);
  Result.Q := 0;
end;

function BigIsOdd(const A: TBigNum): Boolean;
var
  Q2, R2: TBigNum;
begin
  BigFloorDivMod(A, BigFromInt64(2), Q2, R2);
  Result := not BigIsZero(R2);
end;

{ num / den, where a half goes to the even neighbour }
function BigRoundDivHalfEven(const Num, Den: TBigNum): TBigNum;
var
  Qr, Rr: TBigNum;
  Cmp: Integer;
begin
  BigFloorDivMod(Num, Den, Qr, Rr);
  if BigIsZero(Rr) then
    Exit(Qr);
  { compare twice the remainder with the divisor }
  Cmp := BigCompare(BigShl(Rr, 1), Den);
  if Cmp > 0 then
    Qr := BigAdd(Qr, BigFromInt64(1))
  else if (Cmp = 0) and BigIsOdd(Qr) then
    Qr := BigAdd(Qr, BigFromInt64(1));
  Result := Qr;
end;

{ the exponent of the first digit in scientific notation }
function ExactExp10(const E: TExactDec): Integer;
begin
  if E.IsZero then
    Result := 0
  else
    Result := Length(BigToString(E.Num)) - 1 + E.Q;
end;

function ExactRoundScaled(const E: TExactDec;
  ScaleExp: Integer): string;
{ decimal digits of round_half_even(|value| * 10^ScaleExp) }
var
  T: Integer;
  R: TBigNum;
begin
  if E.IsZero then
    Exit('0');
  { the power of ten to multiply with, or to divide by when negative }
  T := E.Q + ScaleExp;
  if T >= 0 then
    R := BigMul(E.Num, BigPow(BigFromInt64(10), UInt64(T)))
  else
    R := BigRoundDivHalfEven(E.Num, BigPow(BigFromInt64(10), UInt64(-T)));
  Result := BigToString(R);
end;

{ ---- float presentation renderers (body = intpart + rest) ---- }

{ splits the scaled digits at the decimal point }
procedure SplitFixedFromScaled(const Scaled: string; Prec: Integer;
  out IntRaw, FracRaw: string);
var
  Need: Integer;
  S: string;
begin
  S := Scaled;
  { at least one digit must stand before the point }
  Need := Prec + 1;
  while Length(S) < Need do
    S := '0' + S;
  if Prec = 0 then
  begin
    IntRaw := S;
    FracRaw := '';
  end
  else
  begin
    IntRaw := Copy(S, 1, Length(S) - Prec);
    FracRaw := Copy(S, Length(S) - Prec + 1, Prec);
  end;
end;

{ e+05: a sign always, and two digits at least }
function ExpSuffix(Exp10: Integer; Upper: Boolean): string;
var
  Dig: string;
begin
  if Upper then
    Result := 'E'
  else
    Result := 'e';
  if Exp10 < 0 then
  begin
    Result := Result + '-';
    Dig := IntToStr(-Exp10);
  end
  else
  begin
    Result := Result + '+';
    Dig := IntToStr(Exp10);
  end;
  while Length(Dig) < 2 do
    Dig := '0' + Dig;
  Result := Result + Dig;
end;

function StripTrailingZeros(const S: string): string;
var
  L: Integer;
begin
  L := Length(S);
  while (L > 0) and (S[L] = '0') do
    Dec(L);
  Result := Copy(S, 1, L);
end;

{ ---- presentation renderers ---- }

{ %f: a fixed number of digits after the point }
procedure RenderFixedBody(const E: TExactDec; Prec: Integer;
  Alt: Boolean; out IntRaw, Rest: string);
var
  Scaled, FracRaw: string;
begin
  Scaled := ExactRoundScaled(E, Prec);
  SplitFixedFromScaled(Scaled, Prec, IntRaw, FracRaw);
  Rest := '';
  if Prec > 0 then
    Rest := '.' + FracRaw
  { the # flag keeps the point though no digit follows }
  else if Alt then
    Rest := '.';
end;

{ %e: one digit before the point, then Prec digits and the exponent }
procedure RenderExpBody(const E: TExactDec; Prec: Integer;
  Alt, Upper: Boolean; out IntRaw, Rest: string);
var
  Scaled: string;
  Exp10: Integer;
begin
  if E.IsZero then
  begin
    Scaled := '0' + RepeatFill('0', Prec);
    Exp10 := 0;
  end
  else
  begin
    Exp10 := ExactExp10(E);
    Scaled := ExactRoundScaled(E, Prec - Exp10);
    { rounding went up to the next power of ten: 9.99 became 10.0 }
    if Length(Scaled) > Prec + 1 then
    begin
      Scaled := Copy(Scaled, 1, Prec + 1);
      Inc(Exp10);
    end;
    while Length(Scaled) < Prec + 1 do
      Scaled := '0' + Scaled;
  end;
  IntRaw := Scaled[1];
  Rest := '';
  if Prec > 0 then
    Rest := '.' + Copy(Scaled, 2, Prec)
  else if Alt then
    Rest := '.';
  Rest := Rest + ExpSuffix(Exp10, Upper);
end;

{ %g: Prec significant digits, in fixed or exponent notation }
procedure RenderGBody(const E: TExactDec; Prec: Integer;
  { EmptyStyle is the case of a precision without a type }
  Alt, Upper, EmptyStyle: Boolean; out IntRaw, Rest: string);
var
  Scaled, FracDigits, F: string;
  Exp10, X: Integer;
begin
  if E.IsZero then
  begin
    IntRaw := '0';
    if Alt then
      Rest := '.' + RepeatFill('0', Prec - 1)
    else if EmptyStyle then
      Rest := '.0'   { Py_DTSF_ADD_DOT_0 }
    else
      Rest := '';
    { one digit without a type is always in exponent notation }
    if EmptyStyle and (Prec <= 1) then
    begin
      Rest := ExpSuffix(0, Upper);
      if Alt then
        Rest := '.' + Rest;
    end;
    Exit;
  end;
  Exp10 := ExactExp10(E);
  Scaled := ExactRoundScaled(E, Prec - 1 - Exp10);
  { rounding made one digit more: move the exponent }
  if Length(Scaled) > Prec then
  begin
    Scaled := Copy(Scaled, 1, Prec);
    Inc(Exp10);
  end;
  while Length(Scaled) < Prec do
    Scaled := Scaled + '0';
  X := Exp10;
  { fixed notation for exponents from -4 up to the precision }
  if (X >= -4) and (X < Prec) and
    ((not EmptyStyle) or (X < Prec - 1)) then
  begin
    { all digits are before the point }
    if X + 1 >= Prec then
    begin
      IntRaw := Scaled + RepeatFill('0', X + 1 - Prec);
      if Alt then
        Rest := '.' + RepeatFill('0', Prec - (X + 1))
      else
        Rest := '';
    end
    { the point is within the digits }
    else if X >= 0 then
    begin
      IntRaw := Copy(Scaled, 1, X + 1);
      FracDigits := Copy(Scaled, X + 2, Prec - X - 1);
      { the # flag keeps the trailing zeros }
      if Alt then
        Rest := '.' + FracDigits
      else
      begin
        F := StripTrailingZeros(FracDigits);
        if F <> '' then
          Rest := '.' + F
        else if EmptyStyle then
          Rest := '.0'   { Py_DTSF_ADD_DOT_0 }
        else
          Rest := '';
      end;
    end
    { smaller than 1: zeros follow the point }
    else
    begin
      IntRaw := '0';
      FracDigits := RepeatFill('0', -X - 1) + Scaled;
      if Alt then
        Rest := '.' + FracDigits
      else
      begin
        F := StripTrailingZeros(FracDigits);
        if F = '' then
          Rest := ''
        else
          Rest := '.' + F;
      end;
    end;
  end
  { exponent notation }
  else
  begin
    IntRaw := Scaled[1];
    FracDigits := Copy(Scaled, 2, Prec - 1);
    if Alt then
      Rest := '.' + FracDigits
    else
    begin
      F := StripTrailingZeros(FracDigits);
      if F = '' then
        Rest := ''
      else
        Rest := '.' + F;
    end;
    Rest := Rest + ExpSuffix(X, Upper);
  end;
end;

{ the types e, f and g for a finite number, and % as f with a suffix }
function FormatExactPresentation(const E: TExactDec; Typ: Char;
  const SP: TFormatSpecRec; const Suffix: string): string;
var
  IntRaw, Rest: string;
  Prec, Sig: Integer;
  Upper: Boolean;
begin
  Upper := (Typ = 'E') or (Typ = 'F') or (Typ = 'G');
  case Typ of
    { without a precision Python uses 6 digits }
    'e', 'E':
      begin
        if SP.HasPrecision then
          Prec := SP.Precision
        else
          Prec := 6;
        RenderExpBody(E, Prec, SP.Alt, Upper, IntRaw, Rest);
      end;
    'g', 'G':
      begin
        if SP.HasPrecision then
          Sig := SP.Precision
        else
          Sig := 6;
        { precision 0 means 1 for %g }
        if Sig = 0 then
          Sig := 1;
        RenderGBody(E, Sig, SP.Alt, Upper, False, IntRaw, Rest);
      end;
  else { 'f', 'F', '%' }
    begin
      if SP.HasPrecision then
        Prec := SP.Precision
      else
        Prec := 6;
      RenderFixedBody(E, Prec, SP.Alt, IntRaw, Rest);
    end;
  end;
  Rest := Rest + Suffix;
  Result := AssembleNumeric(FloatSignFor(SP, E.Neg, IntRaw, Rest), '', IntRaw,
    Rest, SP, 3);
end;

{ True for infinity and NaN, seen in the bits: all exponent bits set }
function FloatClassify(V: Double;
  out IsInf, IsNaN, NegSign: Boolean): Boolean;
var
  Bits: UInt64;
  ExpField: Integer;
begin
  Move(V, Bits, SizeOf(Bits));
  NegSign := (Bits shr 63) <> 0;
  ExpField := Integer((Bits shr 52) and $7FF);
  IsInf := ExpField = $7FF;
  { a NaN has mantissa bits, infinity has none }
  IsNaN := IsInf and
    ((Bits and UInt64($FFFFFFFFFFFFF)) <> 0);
  IsInf := IsInf and (not IsNaN);
  Result := IsInf or IsNaN;
end;

function FormatFloatValue(V: Double;
  const SP: TFormatSpecRec): string;
const
  { the largest number that is still finite after * 100 }
  LargestShare: Double = 1.7976931348623157e306;
var
  Typ: Char;
  Plain: TFormatSpecRec;
  IsInf, IsNaN, NegSign: Boolean;
  Body, Suffix, IntRaw, Rest, ReprS: string;
  E, E100: TExactDec;
  Sig: Integer;
  I: Integer;
begin
  Typ := SP.TypeChar;
  if (Typ <> #0) and (Pos(Typ, 'eEfFgGn%') = 0) then
    FmtUnknownCode(Typ, 'float');
  if SP.Precision = High(Integer) then
    raise EFormatterValueError.Create('precision too big');
  if SP.Precision > FmtMaxWidth then
    raise EFormatterOverflowError.Create('string width too large');
  Suffix := '';
  if Typ = '%' then
    Suffix := '%';
  { zeros before infinity and NaN are not grouped, as they have no digits }
  Plain := SP;
  Plain.Grouping := #0;
  { they have none to round either }
  if FloatClassify(V, IsInf, IsNaN, NegSign) then
  begin
    if IsNaN then
    begin
      Body := 'nan';
      { the sign of a NaN is not shown }
      NegSign := False;
    end
    else
      Body := 'inf';
    if (Typ = 'E') or (Typ = 'F') or (Typ = 'G') then
      Body := UpperCase(Body);
    Exit(AssembleNumeric(SignFor(SP, NegSign), '', Body,
      Suffix, Plain, 3));
  end;
  { a percentage: the value times 100, which may overflow to infinity }
  if Typ = '%' then
  begin
    { asked before, as the product itself may be an error }
    if Abs(V) > LargestShare then
      Exit(AssembleNumeric(SignFor(SP, NegSign), '', 'inf', '%', Plain, 3));
    E100 := ExactFromDouble(V * 100.0);
    Exit(FormatExactPresentation(E100, 'f', SP, '%'));
  end;
  E := ExactFromDouble(V);
  if Typ = #0 then
  begin
    { a precision without a type: like %g, but always seen to be a float }
    if SP.HasPrecision then
    begin
      Sig := SP.Precision;
      if Sig = 0 then
        Sig := 1;
      RenderGBody(E, Sig, SP.Alt, False, True, IntRaw, Rest);
      Exit(AssembleNumeric(FloatSignFor(SP, E.Neg, IntRaw, Rest), '', IntRaw,
        Rest, SP, 3));
    end;
    { neither type nor precision: the digits of repr() }
    ReprS := PythonFloatRepr(Abs(V));
    IntRaw := '';
    Rest := '';
    I := 1;
    { split at the point or the exponent, so that only the whole part is
      grouped }
    while (I <= Length(ReprS)) and (ReprS[I] <> '.') and
      (ReprS[I] <> 'e') and (ReprS[I] <> 'E') do
      Inc(I);
    IntRaw := Copy(ReprS, 1, I - 1);
    Rest := Copy(ReprS, I, Length(ReprS) - I + 1);
    { the # flag wants a point before an exponent too }
    if SP.Alt and (Pos('.', ReprS) = 0) then
      Rest := '.' + Rest;
    Exit(AssembleNumeric(FloatSignFor(SP, E.Neg, IntRaw, Rest), '', IntRaw,
      Rest, SP, 3));
  end;
  { n is %g with the separators of the locale, which are not used here }
  if Typ = 'n' then
  begin
    if SP.HasPrecision then
      Sig := SP.Precision
    else
      Sig := 6;
    if Sig = 0 then
      Sig := 1;
    RenderGBody(E, Sig, SP.Alt, False, False, IntRaw, Rest);
    Exit(AssembleNumeric(FloatSignFor(SP, E.Neg, IntRaw, Rest), '', IntRaw,
      Rest, SP, 3));
  end;
  Result := FormatExactPresentation(E, Typ, SP, '');
end;

{ the UTF-8 bytes of one code point }
function Utf8EncodeCp(Cp: Integer): string;
begin
  if Cp < $80 then
    Result := Chr(Cp)
  else if Cp < $800 then
    Result := Chr($C0 or (Cp shr 6)) +
      Chr($80 or (Cp and $3F))
  else if Cp < $10000 then
    Result := Chr($E0 or (Cp shr 12)) +
      Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F))
  else
    Result := Chr($F0 or (Cp shr 18)) +
      Chr($80 or ((Cp shr 12) and $3F)) +
      Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F));
end;

{ TypeName is int or bool, for the messages }
function FormatIntValue(const V: TBigNum;
  const TypeName: string; const SP: TFormatSpecRec): string;
var
  Typ, Eff: Char;
  E: TExactDec;
  D: Double;
  Code: Int64;
  IsInf, IsNaN, NegSign: Boolean;
  Digits, Prefix: string;
  Base, GroupSize: Integer;
  Upper: Boolean;
begin
  Typ := SP.TypeChar;
  { without a type an integer is shown in decimal }
  Eff := Typ;
  if Eff = #0 then
    Eff := 'd';
  if (Typ <> #0) and (Pos(Typ, 'bcdeEfFgGnoxX%') = 0) then
    FmtUnknownCode(Typ, TypeName);
  if SP.HasPrecision and (Pos(Eff, 'eEfFgG%') = 0) then
    raise EFormatterValueError.Create(
      'Precision not allowed in integer format specifier');
  if SP.NoNegZero and (Pos(Eff, 'eEfFgG%') = 0) then
    raise EFormatterValueError.Create('Negative zero coercion (z) not ' +
      'allowed in integer format specifier');
  { the float types take the integer as a double }
  if Pos(Eff, 'eEfFgG%') > 0 then
  begin
    D := BigNum.BigToDouble(V);
    if FloatClassify(D, IsInf, IsNaN, NegSign) then
      raise EFormatterOverflowError.Create(
        'int too large to convert to float');
    { a percentage may be too large yet, and is inf then }
    if Eff = '%' then
      Exit(FormatFloatValue(D, SP));
    E := ExactFromDouble(D);
    Exit(FormatExactPresentation(E, Eff, SP, ''));
  end;
  { c: the character with this code }
  if Eff = 'c' then
  begin
    if SP.Sign <> #0 then
      raise EFormatterValueError.Create(
        'Sign not allowed with integer format specifier ''c''');
    if SP.Alt then
      raise EFormatterValueError.Create(
        'Alternate form (#) not allowed with integer format ' +
        'specifier ''c''');
    if not BigNum.BigTryToInt64(V, Code) then
      raise EFormatterOverflowError.Create(
        'Python int too large to convert to C long');
    if (Code < 0) or (Code > $10FFFF) then
      raise EFormatterOverflowError.Create(
        '%c arg not in range(0x110000)');
    Exit(FmtPad('', '', Utf8EncodeCp(Integer(Code)), '', SP, True));
  end;
  { integral presentations }
  Prefix := '';
  Upper := False;
  case Eff of
    'b': Base := 2;
    'o': Base := 8;
    'x': Base := 16;
    'X': begin Base := 16; Upper := True; end;
  else
    Base := 10;
  end;
  { the # flag shows the base }
  if SP.Alt then
  begin
    if Eff = 'b' then
      Prefix := '0b'
    else if Eff = 'o' then
      Prefix := '0o'
    else if Eff = 'x' then
      Prefix := '0x'
    else if Eff = 'X' then
      Prefix := '0X';
  end;
  { the size without the sign }
  Digits := BigNum.BigToStringBase(BigNum.BigAbs(V), Base);
  if Upper then
    Digits := UpperCase(Digits);
  { the underscore groups decimal digits by 3, others by 4 }
  if SP.Grouping = '_' then
  begin
    if Base = 10 then
      GroupSize := 3
    else
      GroupSize := 4;
  end
  else
    GroupSize := 3;
  Result := AssembleNumeric(SignFor(SP, V.Negative), Prefix,
    Digits, '', SP, GroupSize);
end;

function FormatStringValue(const S: string;
  const SP: TFormatSpecRec): string;
var
  Body: string;
  Keep, I, Cp, L: Integer;
begin
  if (SP.TypeChar <> #0) and (SP.TypeChar <> 's') then
    FmtUnknownCode(SP.TypeChar, 'str');
  { none of the options for numbers may be used with a string }
  if (SP.Sign = '+') or (SP.Sign = '-') then
    raise EFormatterValueError.Create(
      'Sign not allowed in string format specifier');
  if SP.Sign = ' ' then
    raise EFormatterValueError.Create(
      'Space not allowed in string format specifier');
  if SP.NoNegZero then
    raise EFormatterValueError.Create('Negative zero coercion (z) not ' +
      'allowed in string format specifier');
  if SP.Alt then
    raise EFormatterValueError.Create(
      'Alternate form (#) not allowed in string format specifier');
  if SP.HasAlign and (SP.Align = '=') then
    raise EFormatterValueError.Create(
      '''='' alignment not allowed in string format specifier');
  Body := S;
  { the precision cuts the text to so many characters }
  if SP.HasPrecision then
  begin
    Keep := SP.Precision;
    I := 1;
    while (I <= Length(S)) and (Keep > 0) do
    begin
      FmtUtf8Decode(S, I, Cp, L);
      Inc(I, L);
      Dec(Keep);
    end;
    if I <= Length(S) then
      Body := Copy(S, 1, I - 1);
  end;
  Result := FmtPad('', '', Body, '', SP, False);
end;

{ format(value, spec), by the kind of the value }
function TStringFormatter.FormatField(const Value: TJsonValue;
  const FormatSpec: string): string;
var
  SP: TFormatSpecRec;
begin
  { a bool shows its name only without a spec; with one it is a number }
  if (Value.Kind = jkBool) and (FormatSpec = '') then
  begin
    if Value.BoolValue then
      Exit('True')
    else
      Exit('False');
  end;
  case Value.Kind of
    { None, list and dict accept only an empty spec }
    jkNull, jkArray, jkObject:
      begin
        if FormatSpec = '' then
          Exit(PythonStrOf(Value));
        raise EFormatterTypeError.Create(SysUtils.Format(
          'unsupported format string passed to %s.__format__',
          [FmtTypeName(Value)]));
      end;
    jkString:
      begin
        SP := ParseFormatSpec(FormatSpec, 'str');
        Exit(FormatStringValue(Value.StringValue, SP));
      end;
    jkBool:
      begin
        SP := ParseFormatSpec(FormatSpec, 'bool');
        if Value.BoolValue then
          Exit(FormatIntValue(BigNum.BigFromInt64(1), 'bool',
            SP))
        else
          Exit(FormatIntValue(BigNum.BigZero, 'bool', SP));
      end;
    jkNumber:
      begin
        if Value.IsInt then
        begin
          SP := ParseFormatSpec(FormatSpec, 'int');
          Exit(FormatIntValue(BigNum.BigFromInt64(Value.IntValue),
            'int', SP));
        end
        { an integer that Int64 cannot hold }
        else if Value.IntText <> '' then
        begin
          SP := ParseFormatSpec(FormatSpec, 'int');
          Exit(FormatIntValue(BigNum.BigFromString(Value.IntText),
            'int', SP));
        end
        else
        begin
          SP := ParseFormatSpec(FormatSpec, 'float');
          Exit(FormatFloatValue(Value.NumberValue, SP));
        end;
      end;
  else
    Result := '';
  end;
end;

{ ---- vformat ---- }

{ AutoIdx counts the automatic fields; AutoOff is set by a numbered one }
function TStringFormatter.VFormat(const FormatString: string;
  const Args: array of TJsonValue;
  const KwNames: TStringArray;
  const KwValues: array of TJsonValue): string;

  { a format spec can hold fields too, so this calls itself with it }
  function VFormatInternal(const S: string; Depth: Integer;
    var AutoIdx: Integer; var AutoOff: Boolean): string;
  var
    Items: TFormatParseArray;
    I: Integer;
    FN, Spec: string;
    Obj: TJsonValue;
    ArgUsed: string;
  begin
    { only two levels are allowed: the text and its format specs }
    if Depth < 0 then
      raise EFormatterValueError.Create(
        'Max string recursion exceeded');
    Items := Parse(S);
    Result := '';
    for I := 0 to High(Items) do
    begin
      Result := Result + Items[I].LiteralText;
      if Items[I].HasField then
      begin
        FN := Items[I].FieldName;
        { an empty name takes the next number; both ways may not be mixed }
        if FN = '' then
        begin
          if AutoOff then
            raise EFormatterValueError.Create(
              'cannot switch from manual field ' +
              'specification to automatic field numbering');
          FN := IntToStr(AutoIdx);
          Inc(AutoIdx);
        end
        else if FmtAllDigits(FN) then
        begin
          if (not AutoOff) and (AutoIdx <> 0) then
            raise EFormatterValueError.Create(
              'cannot switch from manual field ' +
              'specification to automatic field numbering');
          AutoOff := True;
        end;
        { get the value, convert it, work out the spec, then format }
        GetField(FN, Args, KwNames, KwValues, Obj, ArgUsed);
        Obj := ConvertField(Obj, Items[I].Conversion);
        Spec := VFormatInternal(Items[I].FormatSpec,
          Depth - 1, AutoIdx, AutoOff);
        Result := Result + FormatField(Obj, Spec);
      end;
    end;
  end;

var
  AutoIdx: Integer;
  AutoOff: Boolean;
begin
  AutoIdx := 0;
  AutoOff := False;
  Result := VFormatInternal(FormatString, 2, AutoIdx, AutoOff);
end;

function TStringFormatter.Format(const FormatString: string;
  const Args: array of TJsonValue): string;
var
  EmptyNames: TStringArray;
  EmptyVals: array of TJsonValue;
begin
  EmptyNames := nil;
  EmptyVals := nil;
  Result := VFormat(FormatString, Args, EmptyNames, EmptyVals);
end;

function TStringFormatter.Format(const FormatString: string;
  const Args: array of TJsonValue;
  const KwNames: TStringArray;
  const KwValues: array of TJsonValue): string;
begin
  Result := VFormat(FormatString, Args, KwNames, KwValues);
end;

function PythonReprBytes(const S: RawByteString): string;
var
  I: Integer;
  Q: AnsiChar;
begin
  { the quote is chosen as for a string }
  Q := '''';
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Q := '"';
  Result := 'b' + Q;
  for I := 1 to System.Length(S) do
    case S[I] of
      #9: Result := Result + '\t';
      #10: Result := Result + '\n';
      #13: Result := Result + '\r';
      '\': Result := Result + '\\';
      { all printable ASCII but the backslash }
      ' '..'[', ']'..'~':
        if S[I] = Q then
          Result := Result + '\' + Q
        else
          Result := Result + S[I];
    else
      Result := Result + '\x' + LowerCase(HexStr(Ord(S[I]), 2));
    end;
  Result := Result + Q;
end;

{ the length of the white space at S[I], 0 for none }
function SpaceAt(const S: string; I: Integer; Unicode: Boolean): Integer;
var
  Left: Integer;
begin
  { ASCII white space first; the codes 28 to 31 count for str, not for bytes }
  Result := 0;
  case S[I] of
    #9..#13, ' ':
      Exit(1);
    #28..#31:
      if Unicode then
        Exit(1);
  end;
  Left := System.Length(S) - I;
  { what follows is white space of more than one byte }
  if not Unicode or (S[I] < #$80) or (Left < 1) then
    Exit;
  { U+0085 and the no-break space }
  if S[I] = #$C2 then
  begin
    if S[I + 1] in [#$85, #$A0] then
      Result := 2;
  end
  else if Left >= 2 then
    case S[I] of
      { U+1680 }
      #$E1:
        if (S[I + 1] = #$9A) and (S[I + 2] = #$80) then
          Result := 3;
      { U+2000 to U+200A, U+2028, U+2029, U+202F and U+205F }
      #$E2:
        if ((S[I + 1] = #$80) and
          (S[I + 2] in [#$80..#$8A, #$A8, #$A9, #$AF])) or
          ((S[I + 1] = #$81) and (S[I + 2] = #$9F)) then
          Result := 3;
      { U+3000 }
      #$E3:
        if (S[I + 1] = #$80) and (S[I + 2] = #$80) then
          Result := 3;
    end;
end;

{ str.split() or bytes.split() without a separator }
function PythonSplit(const S: string; Unicode: Boolean): TStringArray;
var
  I, Start, W: Integer;

  { adds the word that ends before I, if there is one }
  procedure Take;
  begin
    if I > Start then
    begin
      SetLength(Result, System.Length(Result) + 1);
      Result[High(Result)] := System.Copy(S, Start, I - Start);
    end;
  end;

begin
  Result := nil;
  I := 1;
  Start := 1;
  while I <= System.Length(S) do
  begin
    W := SpaceAt(S, I, Unicode);
    if W > 0 then
    begin
      Take;
      Start := I + W;
      I := Start;
    end
    else
      Inc(I);
  end;
  Take;
end;

{ False when int() would raise ValueError }
function PythonInt(const S: string; out V: Int64): Boolean;
var
  I, Last, D: Integer;
  Neg: Boolean;
begin
  Result := False;
  V := 0;
  I := 1;
  Last := System.Length(S);
  { white space around the number is allowed }
  while (I <= Last) and (SpaceAt(S, I, False) > 0) do
    Inc(I);
  while (Last >= I) and (SpaceAt(S, Last, False) > 0) do
    Dec(Last);
  if I > Last then
    Exit;
  { one sign at most }
  Neg := S[I] = '-';
  if S[I] in ['+', '-'] then
    Inc(I);
  if (I > Last) or not (S[Last] in ['0'..'9']) then
    Exit;
  { one underscore may stand between two digits }
  for D := I to Last do
    if not ((S[D] in ['0'..'9']) or
      ((S[D] = '_') and (D > I) and (S[D - 1] <> '_'))) then
      Exit;
  for D := I to Last do
    if S[D] <> '_' then
    begin
      { V stays negative, whose range is the larger }
      if (V < Low(Int64) div 10) or ((V = Low(Int64) div 10) and
        (Ord(S[D]) - 48 > -(Low(Int64) mod 10))) then
        raise EPyOverflowError.Create('int too large for Int64');
      V := V * 10 - (Ord(S[D]) - 48);
    end;
  if not Neg then
  begin
    if V = Low(Int64) then
      raise EPyOverflowError.Create('int too large for Int64');
    V := -V;
  end;
  Result := True;
end;

{ the digit zero of every script beside ASCII, in order; the other nine
  follow each (Unicode 15.0) }
const
  DECIMAL_ZEROS: array[0..66] of LongInt = (
    $660, $6F0, $7C0, $966, $9E6, $A66, $AE6, $B66, $BE6, $C66, $CE6, $D66,
    $DE6, $E50, $ED0, $F20, $1040, $1090, $17E0, $1810, $1946, $19D0, $1A80,
    $1A90, $1B50, $1BB0, $1C40, $1C50, $A620, $A8D0, $A900, $A9D0, $A9F0,
    $AA50, $ABF0, $FF10, $104A0, $10D30, $11066, $110F0, $11136, $111D0,
    $112F0, $11450, $114D0, $11650, $116C0, $11730, $118E0, $11950, $11C50,
    $11D50, $11DA0, $11F50, $16A60, $16AC0, $16B50, $1D7CE, $1D7D8, $1D7E2,
    $1D7EC, $1D7F6, $1E140, $1E2F0, $1E4F0, $1E950, $1FBF0);

function PythonAsciiDecimal(const S: string): string;
var
  I, W, Cp, Low, High, Middle: Integer;
begin
  Result := '';
  I := 1;
  while I <= System.Length(S) do
  begin
    if S[I] < #128 then
    begin
      Result := Result + S[I];
      Inc(I);
      Continue;
    end;
    W := SpaceAt(S, I, True);
    if W > 0 then
    begin
      Result := Result + ' ';
      Inc(I, W);
      Continue;
    end;
    if not FmtUtf8Decode(S, I, Cp, W) then
      Cp := 0;
    Inc(I, W);
    { the last zero that is not above Cp }
    Low := 0;
    High := System.High(DECIMAL_ZEROS);
    while Low < High do
    begin
      Middle := (Low + High + 1) div 2;
      if DECIMAL_ZEROS[Middle] <= Cp then
        Low := Middle
      else
        High := Middle - 1;
    end;
    Cp := Cp - DECIMAL_ZEROS[Low];
    if (Cp >= 0) and (Cp <= 9) then
      Result := Result + Chr(Ord('0') + Cp)
    else
      Result := Result + '?';
  end;
end;

function PythonIntOfStr(const S: string; out V: Int64): Boolean;
begin
  Result := PythonInt(PythonAsciiDecimal(S), V);
end;

function PythonBigOfStr(const S: string; out V: TBigNum): Boolean;
const
  MAX_STR_DIGITS = 4300;
var
  T: string;
  I, Last, Count: Integer;
begin
  V := BigNum.BigFromInt64(0);
  T := PythonAsciiDecimal(S);
  I := 1;
  Last := System.Length(T);
  while (I <= Last) and (SpaceAt(T, I, False) > 0) do
    Inc(I);
  while (Last >= I) and (SpaceAt(T, Last, False) > 0) do
    Dec(Last);
  T := System.Copy(T, I, Last - I + 1);
  Count := 0;
  for I := 1 to System.Length(T) do
    if T[I] in ['0'..'9'] then
      Inc(Count)
    else if not (T[I] = '_') and not ((I = 1) and (T[1] in ['+', '-'])) then
      { also a space inside, and a second sign }
      Exit(False);
  try
    if Count > MAX_STR_DIGITS then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create(Format('Exceeds the limit (%d digits) for ' +
        'integer string conversion: value has %d digits; use ' +
        'sys.set_int_max_str_digits() to increase the limit',
        [MAX_STR_DIGITS, Count]));
    V := BigNum.BigFromString(T);
    Result := True;
  except
    { underscores in the wrong place, or no digit }
    on EBigNumError do
      Result := False;
  end;
end;

{ ---- the str % operator (PyUnicode_Format) ---- }

const
  F_LJUST = 1;
  F_SIGN = 2;
  F_BLANK = 4;
  F_ALT = 8;
  F_ZERO = 16;

type
  TFmtCtx = record
    Fmt: string;
    Pos: Integer;        { 0-based position of the next char }
    Cnt: Integer;        { fmtcnt }
    Args: TJsonValue;
    ArgLen: Integer;
    ArgIdx: Integer;
    HasDict: Boolean;
    Dict: TJsonValue;
    Output: string;
  end;

  TFmtArg = record
    Ch: Char;
    Flags: Integer;
    Width: Int64;
    Prec: Integer;
    Sign: Boolean;
  end;

{ an error under the name of the Python class }
procedure PercentError(const PyType, Msg: string);
begin
  case PyType of
    'TypeError': raise EFormatterTypeError.Create(Msg);
    'OverflowError': raise EFormatterOverflowError.Create(Msg);
  else
    raise EFormatterValueError.Create(Msg);
  end;
end;

{ the first N code points of S }
function FmtCpCopy(const S: string; N: Integer): string;
var
  I, Cp, Len: Integer;
begin
  I := 1;
  while (I <= Length(S)) and (N > 0) do
  begin
    FmtUtf8Decode(S, I, Cp, Len);
    Inc(I, Len);
    Dec(N);
  end;
  Result := Copy(S, 1, I - 1);
end;

{ PyUnicode_READ at fmtpos: past the end it reads the terminating
  NUL, as CPython does after a trailing '%' }
function FmtRead(const Ctx: TFmtCtx): Char;
begin
  if Ctx.Pos < Length(Ctx.Fmt) then
    Result := Ctx.Fmt[Ctx.Pos + 1]
  else
    Result := #0;
end;

function GetNextArg(var Ctx: TFmtCtx): TJsonValue;
var
  ArgIdx: Integer;
begin
  ArgIdx := Ctx.ArgIdx;
  if ArgIdx < Ctx.ArgLen then
  begin
    Inc(Ctx.ArgIdx);
    { -1 stands for one single value that is no tuple }
    if Ctx.ArgLen < 0 then
      Exit(Ctx.Args)
    else
      Exit(Ctx.Args.Items[ArgIdx]);
  end;
  PercentError('TypeError', 'not enough arguments for format string');
end;

function IsPyInt(const V: TJsonValue): Boolean;
begin
  Result := ((V.Kind = jkNumber) and V.IsInt) or (V.Kind = jkBool);
end;

function PyIntValue(const V: TJsonValue): Int64;
begin
  if V.Kind = jkBool then
    Result := Ord(V.BoolValue)
  else
    Result := V.IntValue;
end;

function MapLookup(const D: TJsonValue; const Key: string;
  out V: TJsonValue): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(D.Keys) do
    if D.Keys[I] = Key then
    begin
      V := D.Values[I];
      Exit(True);
    end;
  Result := False;
end;

procedure RaiseKey(const Key: string);
var
  E: EFormatterKeyError;
begin
  E := EFormatterKeyError.Create(PythonReprStr(Key));
  E.KeyName := Key;
  raise E;
end;

procedure FmtArgParse(var Ctx: TFmtCtx; var Arg: TFmtArg);
var
  KeyStart, KeyLen, PCount: Integer;
  Key: string;
  V: TJsonValue;
begin
  if Arg.Ch = '(' then
  begin
    { the name may have parentheses inside }
    PCount := 1;
    if not Ctx.HasDict then
      PercentError('TypeError', 'format requires a mapping');
    { step over the opening one }
    Inc(Ctx.Pos);
    Dec(Ctx.Cnt);
    KeyStart := Ctx.Pos;
    while PCount > 0 do
    begin
      Dec(Ctx.Cnt);
      if Ctx.Cnt < 0 then
        Break;
      Arg.Ch := FmtRead(Ctx);
      if Arg.Ch = ')' then
        Dec(PCount)
      else if Arg.Ch = '(' then
        Inc(PCount);
      Inc(Ctx.Pos);
    end;
    KeyLen := Ctx.Pos - KeyStart - 1;
    if (Ctx.Cnt < 0) or (PCount > 0) then
      PercentError('ValueError', 'incomplete format key');
    { the name without the last parenthesis }
    Key := Copy(Ctx.Fmt, KeyStart + 1, KeyLen);
    { a list or a bytes object counts as a mapping up to here }
    if Ctx.Dict.Kind <> jkObject then
      PercentError('TypeError', FmtTypeName(Ctx.Dict) +
        ' indices must be integers or slices, not str');
    if not MapLookup(Ctx.Dict, Key, V) then
      RaiseKey(Key);
    { from here on the only value is the one with this name }
    Ctx.Args := V;
    Ctx.ArgLen := -1;
    Ctx.ArgIdx := -2;
  end;
  { all flags, in any order }
  while True do
  begin
    Dec(Ctx.Cnt);
    if Ctx.Cnt < 0 then
      Break;
    Arg.Ch := FmtRead(Ctx);
    Inc(Ctx.Pos);
    case Arg.Ch of
      '-': begin Arg.Flags := Arg.Flags or F_LJUST; Continue; end;
      '+': begin Arg.Flags := Arg.Flags or F_SIGN; Continue; end;
      ' ': begin Arg.Flags := Arg.Flags or F_BLANK; Continue; end;
      '#': begin Arg.Flags := Arg.Flags or F_ALT; Continue; end;
      '0': begin Arg.Flags := Arg.Flags or F_ZERO; Continue; end;
    end;
    Break;
  end;
  if Arg.Ch = '*' then
  begin
    V := GetNextArg(Ctx);
    if not IsPyInt(V) then
      PercentError('TypeError', '* wants int');
    Arg.Width := PyIntValue(V);
    { a negative width means: put the text to the left }
    if Arg.Width < 0 then
    begin
      Arg.Flags := Arg.Flags or F_LJUST;
      Arg.Width := -Arg.Width;
    end;
    Dec(Ctx.Cnt);
    if Ctx.Cnt >= 0 then
    begin
      Arg.Ch := FmtRead(Ctx);
      Inc(Ctx.Pos);
    end;
  end
  else if Arg.Ch in ['0'..'9'] then
  begin
    Arg.Width := Ord(Arg.Ch) - Ord('0');
    while True do
    begin
      Dec(Ctx.Cnt);
      if Ctx.Cnt < 0 then
        Break;
      Arg.Ch := FmtRead(Ctx);
      Inc(Ctx.Pos);
      if not (Arg.Ch in ['0'..'9']) then
        Break;
      { stop before the number gets too big }
      if Arg.Width > (High(Int64) - (Ord(Arg.Ch) - Ord('0'))) div 10 then
        PercentError('ValueError', 'width too big');
      Arg.Width := Arg.Width * 10 + (Ord(Arg.Ch) - Ord('0'));
    end;
  end;
  if Arg.Ch = '.' then
  begin
    Arg.Prec := 0;
    Dec(Ctx.Cnt);
    if Ctx.Cnt >= 0 then
    begin
      Arg.Ch := FmtRead(Ctx);
      Inc(Ctx.Pos);
    end;
    if Arg.Ch = '*' then
    begin
      V := GetNextArg(Ctx);
      if not IsPyInt(V) then
        PercentError('TypeError', '* wants int');
      if (PyIntValue(V) > High(LongInt)) or (PyIntValue(V) < Low(LongInt)) then
        PercentError('OverflowError', 'Python int too large to convert to C int');
      Arg.Prec := Integer(PyIntValue(V));
      { a negative precision counts as 0 }
      if Arg.Prec < 0 then
        Arg.Prec := 0;
      Dec(Ctx.Cnt);
      if Ctx.Cnt >= 0 then
      begin
        Arg.Ch := FmtRead(Ctx);
        Inc(Ctx.Pos);
      end;
    end
    else if Arg.Ch in ['0'..'9'] then
    begin
      Arg.Prec := Ord(Arg.Ch) - Ord('0');
      while True do
      begin
        Dec(Ctx.Cnt);
        if Ctx.Cnt < 0 then
          Break;
        Arg.Ch := FmtRead(Ctx);
        Inc(Ctx.Pos);
        if not (Arg.Ch in ['0'..'9']) then
          Break;
        if Arg.Prec > (High(LongInt) - (Ord(Arg.Ch) - Ord('0'))) div 10 then
          PercentError('ValueError', 'precision too big');
        Arg.Prec := Arg.Prec * 10 + (Ord(Arg.Ch) - Ord('0'));
      end;
    end;
  end;
  { C has these letters for the size; Python reads and ignores them }
  if Ctx.Cnt >= 0 then
    if Arg.Ch in ['h', 'l', 'L'] then
    begin
      Dec(Ctx.Cnt);
      if Ctx.Cnt >= 0 then
      begin
        Arg.Ch := FmtRead(Ctx);
        Inc(Ctx.Pos);
      end;
    end;
  if Ctx.Cnt < 0 then
    PercentError('ValueError', 'incomplete format');
end;

{ int(x) of a float, exactly, as decimal text }
function FloatToIntText(F: Double): string;
begin
  if IsNan(F) then
    PercentError('ValueError', 'cannot convert float NaN to integer');
  if IsInfinite(F) then
    PercentError('OverflowError', 'cannot convert float infinity to integer');
  F := Int(F);
  { small enough for an Int64 }
  if Abs(F) < 9.0e18 then
    Result := IntToStr(Trunc(F))
  else
    Result := BigNum.BigToString(BigNum.BigFromDoubleExact(F));
end;

{ PyNumber_ToBase on decimal text: base 8/16 with 0o/0x prefix }
function DecTextToBase(const DecS: string; Base: Integer): string;
var
  Neg: Boolean;
  Digits: string;
  B, Q, R: TBigNum;
  D: Int64;
  Body: string;
begin
  Neg := (DecS <> '') and (DecS[1] = '-');
  if Neg then
    Digits := Copy(DecS, 2, Length(DecS))
  else
    Digits := DecS;
  B := BigNum.BigFromString(Digits);
  Body := '';
  if Digits = '0' then
    Body := '0'
  else
    while not BigNum.BigIsZero(B) do
    { the lowest digit comes first, so build the text from the right }
    begin
      BigNum.BigFloorDivMod(B, BigNum.BigFromInt64(Base), Q, R);
      BigNum.BigTryToInt64(R, D);
      Body := '0123456789abcdef'[D + 1] + Body;
      B := Q;
    end;
  if Base = 8 then
    Body := '0o' + Body
  else
    Body := '0x' + Body;
  if Neg then
    Result := '-' + Body
  else
    Result := Body;
end;

{ _PyUnicode_FormatLong over the decimal text of the value }
function FormatLongText(const DecS: string; Alt: Boolean; Prec: Integer;
  TypeCh: Char): string;
var
  Buf: string;
  Sign: Boolean;
  NumNonDigits, NumDigits, I: Integer;
begin
  case TypeCh of
    'o': begin Buf := DecTextToBase(DecS, 8); NumNonDigits := 2; end;
    'x', 'X': begin Buf := DecTextToBase(DecS, 16); NumNonDigits := 2; end;
  else
    Buf := DecS;
    NumNonDigits := 0;
  end;
  Sign := Buf[1] = '-';
  if Sign then
    Inc(NumNonDigits);
  { digits without the sign and without the 0x }
  NumDigits := Length(Buf) - NumNonDigits;
  { without the # flag the 0x is taken away again }
  if (not Alt) and (TypeCh in ['o', 'x', 'X']) then
  begin
    Dec(NumNonDigits, 2);
    { keep the sign in front }
    if Sign then
      Buf := '-' + Copy(Buf, 4, Length(Buf))
    else
      Buf := Copy(Buf, 3, Length(Buf));
  end;
  { the precision asks for more digits, so fill up with zeros }
  if Prec > NumDigits then
    Buf := Copy(Buf, 1, NumNonDigits) + StringOfChar('0', Prec - NumDigits) +
      Copy(Buf, NumNonDigits + 1, Length(Buf));
  { also the x of the prefix gets big }
  if TypeCh = 'X' then
    for I := 1 to Length(Buf) do
      if Buf[I] in ['a'..'x'] then
        Buf[I] := Chr(Ord(Buf[I]) - 32);
  Result := Buf;
end;

{ mainformatlong: True when the value was written directly }
function MainFormatLong(const V: TJsonValue; var Arg: TFmtArg;
  out Str: string; var Output: string): Boolean;
var
  DecS: string;
  TypeCh: Char;

  procedure WrongType;
  begin
    if TypeCh in ['o', 'x', 'X'] then
      PercentError('TypeError', SysUtils.Format('%%%s format: an integer is required, not %s',
        [TypeCh, FmtTypeName(V)]))
    else
      PercentError('TypeError', SysUtils.Format('%%%s format: a real number is required, not %s',
        [TypeCh, FmtTypeName(V)]));
  end;

begin
  Result := False;
  TypeCh := Arg.Ch;
  if not ((V.Kind = jkNumber) or (V.Kind = jkBool)) then
    WrongType;
  { an integer that Int64 cannot hold }
  if (V.Kind = jkNumber) and (V.IntText <> '') then
    DecS := V.IntText
  else if (V.Kind = jkNumber) and not V.IsInt then
  begin
    { these three take whole numbers only }
    if TypeCh in ['o', 'x', 'X'] then
      WrongType;
    DecS := FloatToIntText(V.NumberValue);
  end
  else
    DecS := IntToStr(PyIntValue(V));
  { no width and no flags, so write it at once }
  if (V.Kind = jkNumber) and V.IsInt and (Arg.Width = -1) and (Arg.Prec = -1)
    and ((Arg.Flags and (F_SIGN or F_BLANK)) = 0) and (TypeCh <> 'X') then
  begin
    { fast path: _PyLong_FormatWriter }
    case TypeCh of
      'o':
        if (Arg.Flags and F_ALT) <> 0 then Output := Output + DecTextToBase(DecS, 8)
        else Output := Output + FormatLongText(DecS, False, -1, 'o');
      'x':
        if (Arg.Flags and F_ALT) <> 0 then Output := Output + DecTextToBase(DecS, 16)
        else Output := Output + FormatLongText(DecS, False, -1, 'x');
    else
      Output := Output + DecS;
    end;
    Exit(True);
  end;
  Str := FormatLongText(DecS, (Arg.Flags and F_ALT) <> 0, Arg.Prec, TypeCh);
end;

function PyFloatOf(const V: TJsonValue): Double;
begin
  case V.Kind of
    jkNumber:
      if V.IsInt then Result := V.IntValue else Result := V.NumberValue;
    jkBool: Result := Ord(V.BoolValue);
  else
    PercentError('TypeError', 'must be real number, not ' + FmtTypeName(V));
    Result := 0;
  end;
end;

{ PyOS_double_to_string(x, ch, prec, flags) }
function DoubleToString(X: Double; Ch: Char; Prec: Integer;
  Alt: Boolean): string;
var
  Upper: Boolean;
begin
  Upper := Ch in ['E', 'F', 'G'];
  if IsNan(X) then
  begin
    if Upper then Result := 'NAN' else Result := 'nan';
    Exit;
  end;
  if IsInfinite(X) then
  begin
    if Upper then Result := 'INF' else Result := 'inf';
    if X < 0 then
      Result := '-' + Result;
    Exit;
  end;
  case Ch of
    'f', 'F': Result := FormatX.FormatFloatFixed(X, Prec, Alt);
    'e', 'E': Result := FormatX.FormatFloatExp(X, Prec, Upper, Alt);
  else
    { a precision of 0 counts as 1 here }
    if Prec = 0 then
      Prec := 1;
    Result := FormatX.FormatFloatGeneral(X, Prec, Upper, Alt);
  end;
end;

function FormatChar(const V: TJsonValue): string;
var
  X: Int64;
begin
  if V.Kind = jkString then
  begin
    { the text must be one character long, not one byte }
    if FmtCpCount(V.StringValue) = 1 then
      Exit(V.StringValue);
    PercentError('TypeError', '%c requires int or char');
  end;
  if not IsPyInt(V) then
    PercentError('TypeError', '%c requires int or char');
  X := PyIntValue(V);
  if (X < 0) or (X > $10FFFF) then
    PercentError('OverflowError', '%c arg not in range(0x110000)');
  Result := Utf8EncodeCp(LongInt(X));
end;

{ unicode_format_arg_format: True when written directly }
function FmtArgFormat(var Ctx: TFmtCtx; var Arg: TFmtArg;
  out Str: string): Boolean;
var
  V: TJsonValue;
  Prec, Code, Len: Integer;
  Shown: Char;
begin
  Result := False;
  Str := '';
  V := GetNextArg(Ctx);
  case Arg.Ch of
    's', 'r', 'a':
      begin
        { a whole number reads the same in all three forms }
        if (V.Kind = jkNumber) and V.IsInt and (Arg.Width = -1) and
          (Arg.Prec = -1) then
        begin
          Ctx.Output := Ctx.Output + IntToStr(V.IntValue);
          Exit(True);
        end;
        if Arg.Ch = 's' then
          Str := PythonStrOf(V)
        else if Arg.Ch = 'r' then
          Str := PythonReprOf(V)
        else
          Str := PythonAsciiOf(V);
      end;
    'i', 'd', 'u', 'o', 'x', 'X':
      begin
        if MainFormatLong(V, Arg, Str, Ctx.Output) then
          Exit(True);
        Arg.Sign := True;
      end;
    'e', 'E', 'f', 'F', 'g', 'G':
      begin
        Prec := Arg.Prec;
        { the default of C and Python }
        if Prec < 0 then
          Prec := 6;
        if (Arg.Width = -1) and (Arg.Prec = -1) and
          ((Arg.Flags and (F_SIGN or F_BLANK)) = 0) then
        begin
          Ctx.Output := Ctx.Output + DoubleToString(PyFloatOf(V), Arg.Ch,
            Prec, (Arg.Flags and F_ALT) <> 0);
          Exit(True);
        end;
        Arg.Sign := True;
        Str := DoubleToString(PyFloatOf(V), Arg.Ch, Prec,
          (Arg.Flags and F_ALT) <> 0);
      end;
    'c':
      begin
        Str := FormatChar(V);
        if (Arg.Width = -1) and (Arg.Prec = -1) then
        begin
          Ctx.Output := Ctx.Output + Str;
          Exit(True);
        end;
      end;
  else
    FmtUtf8Decode(Ctx.Fmt, Ctx.Pos, Code, Len);
    { show only what can be printed }
    if (Ord(Arg.Ch) >= 31) and (Ord(Arg.Ch) <= 126) then
      Shown := Arg.Ch
    else
      Shown := '?';
    PercentError('ValueError', Format(
      'unsupported format character ''%s'' (0x%s) at index %d',
      [Shown, LowerCase(IntToHex(Code, 1)),
      FmtCpCount(Copy(Ctx.Fmt, 1, Ctx.Pos - 1))]));
  end;
end;

procedure FmtArgOutput(var Ctx: TFmtCtx; var Arg: TFmtArg;
  const Str: string);
var
  Len, PIndex: Integer;
  SignChar: string;
  Fill: Char;
  Body: string;
begin
  Fill := ' ';
  { zeros are only used for numbers }
  if Arg.Sign and ((Arg.Flags and F_ZERO) <> 0) then
    Fill := '0';
  Len := FmtCpCount(Str);
  { nothing to fill and nothing to cut }
  if ((Arg.Width = -1) or (Arg.Width <= Len)) and
    ((Arg.Prec = -1) or (Arg.Prec >= Len)) and
    ((Arg.Flags and (F_SIGN or F_BLANK)) = 0) then
  begin
    Ctx.Output := Ctx.Output + Str;
    Exit;
  end;
  Body := Str;
  if Arg.Ch in ['s', 'r', 'a'] then
    { for texts the precision is the greatest length }
    if (Arg.Prec >= 0) and (Len > Arg.Prec) then
    begin
      Body := FmtCpCopy(Str, Arg.Prec);
      Len := Arg.Prec;
    end;
  PIndex := 1;
  SignChar := '';
  if Arg.Sign then
  begin
    { the number has a sign: take it out and write it on its own }
    if (Body <> '') and (Body[1] in ['-', '+']) then
    begin
      SignChar := Body[1];
      Dec(Len);
      PIndex := 2;
    end
    else if (Arg.Flags and F_SIGN) <> 0 then
      SignChar := '+'
    else if (Arg.Flags and F_BLANK) <> 0 then
      SignChar := ' '
    else
      Arg.Sign := False;
  end;
  { the text is never cut by the width }
  if Arg.Width < Len then
    Arg.Width := Len;
  if Arg.Sign then
  begin
    { zeros come between the sign and the digits }
    if Fill <> ' ' then
      Ctx.Output := Ctx.Output + SignChar;
    if Arg.Width > Len then
      Dec(Arg.Width);
  end;
  if ((Arg.Flags and F_ALT) <> 0) and (Arg.Ch in ['x', 'X', 'o']) then
  begin
    { the same for the 0x: it stands before the zeros }
    if Fill <> ' ' then
    begin
      Ctx.Output := Ctx.Output + '0' + Arg.Ch;
      Inc(PIndex, 2);
    end;
    Dec(Arg.Width, 2);
    if Arg.Width < 0 then
      Arg.Width := 0;
    Dec(Len, 2);
  end;
  { fill on the left side }
  if (Arg.Width > Len) and ((Arg.Flags and F_LJUST) = 0) then
  begin
    Ctx.Output := Ctx.Output + StringOfChar(Fill, Arg.Width - Len);
    Arg.Width := Len;
  end;
  { spaces come before the sign and the 0x }
  if Fill = ' ' then
  begin
    if Arg.Sign then
      Ctx.Output := Ctx.Output + SignChar;
    if ((Arg.Flags and F_ALT) <> 0) and (Arg.Ch in ['x', 'X', 'o']) then
    begin
      Ctx.Output := Ctx.Output + '0' + Arg.Ch;
      Inc(PIndex, 2);
    end;
  end;
  if Len > 0 then
    Ctx.Output := Ctx.Output + FmtCpCopy(Copy(Body, PIndex, Length(Body)), Len);
  { with the - flag the spaces come behind }
  if Arg.Width > Len then
    Ctx.Output := Ctx.Output + StringOfChar(' ', Arg.Width - Len);
end;

procedure FmtArg(var Ctx: TFmtCtx);
var
  Arg: TFmtArg;
  Str: string;
begin
  Arg.Ch := FmtRead(Ctx);
  { two percent signs stand for one }
  if Arg.Ch = '%' then
  begin
    Inc(Ctx.Pos);
    Dec(Ctx.Cnt);
    Ctx.Output := Ctx.Output + '%';
    Exit;
  end;
  { the values that mean: not given }
  Arg.Flags := 0;
  Arg.Width := -1;
  Arg.Prec := -1;
  Arg.Sign := False;
  FmtArgParse(Ctx, Arg);
  if not FmtArgFormat(Ctx, Arg, Str) then
    FmtArgOutput(Ctx, Arg, Str);
  { a single value was given, but the format has not used it }
  if Ctx.HasDict and (Ctx.ArgIdx < Ctx.ArgLen) then
    PercentError('TypeError', 'not all arguments converted during string formatting');
end;

function PercentFormat(const Fmt: string; const Args: TJsonValue): string;
var
  Ctx: TFmtCtx;
  NonFmtPos: Integer;
begin
  Ctx.Fmt := Fmt;
  Ctx.Pos := 0;
  Ctx.Cnt := Length(Fmt);
  Ctx.Output := '';
  Ctx.Args := Args;
  { a tuple gives one value after the other }
  if IsPyTuple(Args) then
  begin
    Ctx.ArgLen := Length(Args.Items);
    Ctx.ArgIdx := 0;
  end
  else
  { anything else is one single value }
  begin
    Ctx.ArgLen := -1;
    Ctx.ArgIdx := -2;
  end;
  { a list has a mapping's subscript too }
  Ctx.HasDict := ((Args.Kind = jkObject) and not IsPyComplex(Args)) or
    ((Args.Kind = jkArray) and not IsPyTuple(Args));
  if Ctx.HasDict then
    Ctx.Dict := Args;
  while True do
  begin
    Dec(Ctx.Cnt);
    if Ctx.Cnt < 0 then
      Break;
    if FmtRead(Ctx) <> '%' then
    { copy the plain text up to the next format }
    begin
      NonFmtPos := Ctx.Pos;
      while (Ctx.Pos < Length(Fmt)) and (FmtRead(Ctx) <> '%') do
        Inc(Ctx.Pos);
      Ctx.Output := Ctx.Output + Copy(Fmt, NonFmtPos + 1, Ctx.Pos - NonFmtPos);
      Ctx.Cnt := Length(Fmt) - Ctx.Pos;
    end
    else
    begin
      Inc(Ctx.Pos);
      FmtArg(Ctx);
    end;
  end;
  { too many values }
  if (Ctx.ArgIdx < Ctx.ArgLen) and not Ctx.HasDict then
    PercentError('TypeError', 'not all arguments converted during string formatting');
  Result := Ctx.Output;
end;

{ these two are built here because they hold control characters }
{$I identifier_tables.inc}

{ is Cp within one of the ranges? }
function InRanges(const Pairs: array of LongWord; Cp: LongWord): Boolean;
var
  Lo, Hi, Mid: Integer;
begin
  Lo := 0;
  Hi := System.Length(Pairs) div 2 - 1;
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    if Cp < Pairs[2 * Mid] then
      Hi := Mid - 1
    else if Cp > Pairs[2 * Mid + 1] then
      Lo := Mid + 1
    else
      Exit(True);
  end;
  Result := False;
end;

function PythonIsIdentifier(const S: string): Boolean;
var
  I, Cp, Len: Integer;
begin
  Result := False;
  I := 1;
  while I <= System.Length(S) do
  begin
    if S[I] in ['a'..'z', 'A'..'Z', '_'] then
      Len := 1
    else
    begin
      if not FmtUtf8Decode(S, I, Cp, Len) then
        Exit(False);
      { a digit or an accent, but not in front }
      if not InRanges(IDENT_START, LongWord(Cp)) and
        ((I = 1) or not InRanges(IDENT_FOLLOW, LongWord(Cp))) then
        Exit(False);
    end;
    Inc(I, Len);
    Result := True;
  end;
end;

initialization
  Whitespace := ' ' + #9 + #10 + #13 + #11 + #12;
  Printable := Digits + AsciiLetters + Punctuation + Whitespace;

end.
