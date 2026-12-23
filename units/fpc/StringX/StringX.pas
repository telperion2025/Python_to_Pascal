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
  rounding (round-half-even via BigNum).

  Documented gaps/adaptations:
    - Formatter values are TJsonValue trees: ints are Int64
      (CPython arbitrary precision unsupported), attribute
      access supports dict keys and int/float real/imag/
      numerator/denominator only (methods such as str.upper
      are not values), and strings are byte strings with
      UTF-8 decoding for repr/ascii purposes (lone surrogates
      from %c format as CESU-8, invalid UTF-8 bytes escape
      byte-wise). Widths above 16777216 raise OverflowError
      text instead of allocating (CPython would attempt the
      allocation).
    - CPython Template subclasses customize delimiter/idpattern/
      braceidpattern/flags as class attributes with a compiled
      regex; here Delimiter is an instance property (any string)
      and identifier syntax is fixed to the CPython default
      idpattern (?a:[_a-z][_a-z0-9]* with IGNORECASE, i.e. ASCII
      letters, underscore, digits). Custom regex idpatterns are
      not supported.
    - Mappings are parallel TStringArray.of names/values instead of
      dicts; Substitute's mapping-then-kwargs form searches the
      kwargs arrays first (ChainMap order). Values are already
      strings (CPython applies str() to values).
    - static_order-style laziness does not arise here; an empty
      Delimiter raises EStringTemplateError (documented
      precondition, where CPython's compiled pattern degenerates).
    - capwords whitespace splitting/capitalization is ASCII-based
      (CPython str.split()/capitalize() are Unicode-aware).
    - Whitespace/Printable are module variables assigned once at
      initialization (typed string constants cannot be built by
      concatenation in FPC); treat them as constants. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Json;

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

type
  EStringTemplateError = class(EArgumentException);

  EStringTemplateKeyError = class(EStringTemplateError)
  public
    KeyName: string;
  end;

  TTemplate = class
  private
    FTemplate: string;
    FDelimiter: string;
    type
      TMatchKind = (mkEscaped, mkNamed, mkBraced, mkInvalid);
    function ByteAt(Pos: Integer): Byte;
    function StartsWithAt(Pos: Integer; const Sub: string): Boolean;
    function IsIdStartAt(Pos: Integer): Boolean;
    function IsIdCharAt(Pos: Integer): Boolean;
    function NextMatch(var Cursor: Integer; out Kind: TMatchKind;
      out Name: string; out MatchStart, MatchEnd: Integer): Boolean;
    procedure ValidateDelimiter;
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
function PythonReprOf(const V: TJsonValue): string;
function PythonAsciiOf(const V: TJsonValue): string;
function PythonReprStr(const S: string): string;
function PythonAsciiStr(const S: string): string;
{ repr() of the bytes in S }
function PythonReprBytes(const S: RawByteString): string;
{ split() of bytes, or with Unicode of a str, at white space }
function PythonSplit(const S: string; Unicode: Boolean = False):
  TStringArray;
{ int(S) of ASCII digits; False for ValueError. A number that Int64
  cannot hold raises an OverflowError. }
function PythonInt(const S: string; out V: Int64): Boolean;
{ shared helpers: decode one UTF-8 code point at Pos (False when the
  bytes there are not valid UTF-8; Len is then 1), and CPython's
  str.isprintable test for one code point }
function FmtUtf8Decode(const S: string; Pos: Integer;
  out Cp: Integer; out Len: Integer): Boolean;
function FmtIsPrintableCp(Cp: Integer): Boolean;

implementation

uses
  BigNum, PyErrors;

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
      if (B < 32) or (B = 127) then
        Result := Result + Format('\x%.2x', [B])
      else
        Result := Result + S[I];
    end;
  end;
  Result := Result + '''';
end;

{ ---- capwords ---- }

function CapitalizeWord(const W: string): string;
var
  I, B: Integer;
begin
  Result := W;
  for I := 1 to Length(Result) do
  begin
    B := Byte(Ord(Result[I]));
    if I = 1 then
    begin
      if (B >= Ord('a')) and (B <= Ord('z')) then
        Result[I] := Chr(B - 32);
    end
    else if (B >= Ord('A')) and (B <= Ord('Z')) then
      Result[I] := Chr(B + 32);
  end;
end;

function IsAsciiSpaceByte(B: Byte): Boolean;
begin
  Result := (B = 32) or (B = 9) or (B = 10) or (B = 13) or (B = 11) or (B = 12);
end;

function Capwords(const S: string): string;
var
  Words: TStringArray;
  I, J: Integer;
begin
  Words := nil;
  I := 1;
  while I <= Length(S) do
  begin
    while (I <= Length(S)) and IsAsciiSpaceByte(Byte(Ord(S[I]))) do
      Inc(I);
    if I > Length(S) then
      Break;
    J := I;
    while (J <= Length(S)) and not IsAsciiSpaceByte(Byte(Ord(S[J]))) do
      Inc(J);
    SetLength(Words, Length(Words) + 1);
    Words[High(Words)] := Copy(S, I, J - I);
    I := J;
  end;
  Result := '';
  for I := 0 to High(Words) do
  begin
    if I > 0 then
      Result := Result + ' ';
    Result := Result + CapitalizeWord(Words[I]);
  end;
end;

function Capwords(const S: string; const Sep: string): string;
var
  Pieces: TStringArray;
  I, Start: Integer;
begin
  if Sep = '' then
    raise EStringTemplateError.Create('empty separator');
  Pieces := nil;
  Start := 1;
  I := 1;
  while I <= Length(S) - Length(Sep) + 1 do
  begin
    if Copy(S, I, Length(Sep)) = Sep then
    begin
      SetLength(Pieces, Length(Pieces) + 1);
      Pieces[High(Pieces)] := Copy(S, Start, I - Start);
      I := I + Length(Sep);
      Start := I;
    end
    else
      Inc(I);
  end;
  SetLength(Pieces, Length(Pieces) + 1);
  Pieces[High(Pieces)] := Copy(S, Start, Length(S) - Start + 1);
  Result := '';
  for I := 0 to High(Pieces) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + CapitalizeWord(Pieces[I]);
  end;
end;

{ ---- Template ---- }

constructor TTemplate.Create(const ATemplate: string);
begin
  inherited Create;
  FTemplate := ATemplate;
  FDelimiter := '$';
end;

procedure TTemplate.ValidateDelimiter;
begin
  if FDelimiter = '' then
    raise EStringTemplateError.Create('delimiter must not be empty');
end;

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
      { invalid: bare delimiter }
      Kind := mkInvalid;
      MatchEnd := AfterDelim - 1;
      Cursor := AfterDelim;
      Result := True;
      Exit;
    end;
    Inc(Cursor);
  end;
end;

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
      if Valid then
      begin
        if (Extra = 1) and (CP < $80) then Valid := False
        else if (Extra = 2) and (CP < $800) then Valid := False
        else if (Extra = 3) and (CP < $10000) then Valid := False
        else if CP > $10FFFF then Valid := False
        else if (CP >= $D800) and (CP <= $DFFF) then Valid := False;
      end;
    end;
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
  CPs := DecodeCPsUpTo(S, InvalidBytePos - 1);
  LineLens := nil;
  Cur := 0;
  I := 0;
  while I < Length(CPs) do
  begin
    Inc(Cur);
    if IsLineBoundaryStart(CPs, I) then
    begin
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
  if Cur > 0 then
  begin
    SetLength(LineLens, Length(LineLens) + 1);
    LineLens[High(LineLens)] := Cur;
  end;
  if Length(LineLens) = 0 then
  begin
    LineNo := 1;
    ColNo := 1;
    Exit;
  end;
  Total := Length(CPs);
  SumPrev := 0;
  for I := 0 to Length(LineLens) - 2 do
    SumPrev := SumPrev + LineLens[I];
  LineNo := Length(LineLens);
  ColNo := Total - SumPrev;
end;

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
  while NextMatch(Cursor, Kind, Name, MatchStart, MatchEnd) do
  begin
    Result := Result + Copy(FTemplate, SegStart, MatchStart - SegStart);
    case Kind of
      mkEscaped:
        Result := Result + FDelimiter;
      mkNamed, mkBraced:
        begin
          Found := LookupPair(KwNames, KwValues, Name, Value) or
            LookupPair(MapNames, MapValues, Name, Value);
          if Found then
            Result := Result + Value
          else if Safe then
            Result := Result +
              Copy(FTemplate, MatchStart, MatchEnd - MatchStart + 1)
          else
          begin
            KeyErr := EStringTemplateKeyError.Create(ReprStr(Name));
            KeyErr.KeyName := Name;
            raise KeyErr;
          end;
        end;
    else { mkInvalid }
      if Safe then
        Result := Result +
          Copy(FTemplate, MatchStart, MatchEnd - MatchStart + 1)
      else
      begin
        InvalidLineCol(FTemplate, MatchEnd + 1, LineNo, ColNo);
        raise EStringTemplateError.Create(Format(
          'Invalid placeholder in string: line %d, col %d',
          [LineNo, ColNo]));
      end;
    end;
    SegStart := MatchEnd + 1;
  end;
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
    if Kind = mkInvalid then
      Exit(False);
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
    if (Kind = mkNamed) or (Kind = mkBraced) then
    begin
      Seen := False;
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
    Exit;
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
  Result := False;
  Cp := Byte(S[Pos]);
  Len := 1;
end;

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

function FmtEscapeCp(Cp: Integer): string;
begin
  if Cp <= $FF then
    Result := '\x' + FmtHex2(Cp)
  else if Cp <= $FFFF then
    Result := '\u' + FmtHex4(Cp)
  else
    Result := '\U' + FmtHex8(Cp);
end;

function PythonReprStrCore(const S: string;
  AsciiMode: Boolean): string;
var
  I, Cp, L: Integer;
  Quote: Char;
  Valid: Boolean;
begin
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
        if (Cp >= 32) and (Cp < 127) then
          Result := Result + Chr(Cp)
        else
          Result := Result + '\x' + FmtHex2(Cp);
      end;
    end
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
  else if Length(V.Items) = 1 then
    Result := ',)'
  else
    Result := ')';
end;

function PythonStrOf(const V: TJsonValue): string;
var
  I: Integer;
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
  Items: TFormatParseArray;
  Lit: string;
  I, N, Depth, BDepth: Integer;
  C: Char;
  FieldName, Spec, Conv: string;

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
      while I <= N do
      begin
        C := FormatString[I];
        if (C = '!') or (C = ':') or (C = '}') then
          Break;
        if C = '{' then
          raise EFormatterValueError.Create(
            'unexpected ''{'' in field name');
        if C = '[' then
        begin
          BDepth := 0;
          repeat
            FieldName := FieldName + FormatString[I];
            if FormatString[I] = '[' then
              Inc(BDepth)
            else if FormatString[I] = ']' then
              Dec(BDepth);
            Inc(I);
          until (I > N) or (BDepth = 0);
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
  if Lit <> '' then
    AddItem(Lit, False, '', '', '');
  Result := Items;
end;

{ ---- field access ---- }

function FmtTypeName(const V: TJsonValue): string;
begin
  case V.Kind of
    jkNull: Result := 'NoneType';
    jkBool: Result := 'bool';
    jkNumber:
      if V.IsInt then
        Result := 'int'
      else
        Result := 'float';
    jkString: Result := 'str';
    jkArray:
      if IsPyTuple(V) then
        Result := 'tuple'
      else
        Result := 'list';
    jkObject: Result := 'dict';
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
  for I := 1 to Length(S) do
  begin
    if IntVal > 100000000000000000 then
      IntVal := 9223372036854775807
    else
      IntVal := IntVal * 10 + (Ord(S[I]) - Ord('0'));
  end;
end;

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
      if Obj.IsInt then
      begin
        if Name = 'real' then
          Result := JsonInt(Obj.IntValue)
        else if Name = 'imag' then
          Result := JsonInt(0)
        else if Name = 'numerator' then
          Result := JsonInt(Obj.IntValue)
        else if Name = 'denominator' then
          Result := JsonInt(1)
        else
          raise EFormatterAttributeError.Create(Format(
            '''int'' object has no attribute ''%s''', [Name]));
      end
      else
      begin
        if Name = 'real' then
          Result := JsonNumber(Obj.NumberValue)
        else if Name = 'imag' then
          Result := JsonNumber(0.0)
        else
          raise EFormatterAttributeError.Create(Format(
            '''float'' object has no attribute ''%s''', [Name]));
      end;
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
        if IsIntKey then
          raise EFormatterKeyError.Create(IntToStr(IntKey));
        Found := False;
        Result := JsonNull;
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
  Result := True;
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
      Inc(I);
      J := I;
      while (J <= Length(FieldName)) and
        (FieldName[J] <> ']') do
        Inc(J);
      Comp := Copy(FieldName, I, J - I);
      if Comp = '' then
        raise EFormatterValueError.Create(
          'Empty attribute in format string');
      FmtKeyIndex(Comp, IsIntKey, IntKey);
      Obj := FmtGetItem(Obj, IsIntKey, IntKey, Comp);
      I := J;
      if (I <= Length(FieldName)) and (FieldName[I] = ']') then
        Inc(I);
    end
    else
      Inc(I);
  end;
end;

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

type
  TFormatSpecRec = record
    Fill: string;
    HasFill: Boolean;
    Align: Char;
    HasAlign: Boolean;
    Sign: Char;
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

const
  FmtMaxWidth = 16777216;

function FmtInvalidSpec(const Spec, TypeName: string): string;
begin
  Result := 'Invalid format specifier ' +
    PythonReprStr(Spec) + ' for object of type ' +
    PythonReprStr(TypeName);
end;

function FmtIsAlign(C: Char): Boolean;
begin
  Result := (C = '<') or (C = '>') or (C = '=') or (C = '^');
end;

function ParseFormatSpec(const Spec, TypeName: string): TFormatSpecRec;
var
  P, L, Cp, CLen: Integer;
  V: Int64;
  SawDigit: Boolean;

  procedure Fail;
  begin
    raise EFormatterValueError.Create(
      FmtInvalidSpec(Spec, TypeName));
  end;

begin
  Result.Fill := '';
  Result.HasFill := False;
  Result.Align := #0;
  Result.HasAlign := False;
  Result.Sign := #0;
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
  begin
    FmtUtf8Decode(Spec, 1, Cp, CLen);
    if (P + CLen <= L) and FmtIsAlign(Spec[P + CLen]) and
      (Spec[1] <> '{') and (Spec[1] <> '}') then
    begin
      Result.Fill := Copy(Spec, 1, CLen);
      Result.HasFill := True;
      Result.Align := Spec[P + CLen];
      Result.HasAlign := True;
      P := P + CLen + 1;
    end;
  end;
  if (not Result.HasAlign) and (P <= L) and
    FmtIsAlign(Spec[P]) then
  begin
    Result.Align := Spec[P];
    Result.HasAlign := True;
    Inc(P);
  end;
  { sign }
  if P <= L then
  begin
    if (Spec[P] = '+') or (Spec[P] = '-') or
      (Spec[P] = ' ') then
    begin
      Result.Sign := Spec[P];
      Inc(P);
    end;
  end;
  { alternate }
  if (P <= L) and (Spec[P] = '#') then
  begin
    Result.Alt := True;
    Inc(P);
  end;
  { zero flag }
  if (P <= L) and (Spec[P] = '0') then
  begin
    Result.Zero := True;
    Inc(P);
  end;
  { width }
  if P <= L then
  begin
    V := 0;
    SawDigit := False;
    while (P <= L) and FmtIsDigit(Spec[P]) do
    begin
      SawDigit := True;
      V := V * 10 + (Ord(Spec[P]) - Ord('0'));
      if V > FmtMaxWidth then
        raise EFormatterOverflowError.Create(
          'string width too large');
      Inc(P);
    end;
    if SawDigit then
    begin
      Result.Width := Integer(V);
      Result.HasWidth := True;
    end;
  end;
  { grouping }
  if P <= L then
  begin
    if (Spec[P] = ',') or (Spec[P] = '_') then
    begin
      Result.Grouping := Spec[P];
      Inc(P);
      if (P <= L) and ((Spec[P] = ',') or (Spec[P] = '_')) and
        (Spec[P] <> Result.Grouping) then
        raise EFormatterValueError.Create(
          'Cannot specify both ' + Chr(39) + ',' + Chr(39) +
          ' and ' + Chr(39) + '_' + Chr(39) + '.');
    end;
  end;
  { precision }
  if P <= L then
  begin
    if Spec[P] = '.' then
    begin
      Result.HasPrecision := True;
      Inc(P);
      V := 0;
      while (P <= L) and FmtIsDigit(Spec[P]) do
      begin
        V := V * 10 + (Ord(Spec[P]) - Ord('0'));
        if V > FmtMaxWidth then
          raise EFormatterOverflowError.Create(
            'string width too large');
        Inc(P);
      end;
      Result.Precision := Integer(V);
    end;
  end;
  { type }
  if P <= L then
  begin
    FmtUtf8Decode(Spec, P, Cp, CLen);
    if P + CLen - 1 <> L then
      Fail;
    if Cp > 127 then
      Fail;
    Result.TypeChar := Chr(Cp);
    Result.HasType := True;
  end;
end;

procedure EffectiveFillAlign(const SP: TFormatSpecRec;
  Numeric: Boolean; out Fill: string; out Align: Char);
begin
  Fill := SP.Fill;
  if not SP.HasFill then
    Fill := ' ';
  Align := SP.Align;
  if SP.Zero and (not SP.HasFill) then
    Fill := '0';
  if not SP.HasAlign then
  begin
    if SP.Zero then
    begin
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
  Total := FmtCpCount(Core);
  Pad := SP.Width - Total;
  if Pad <= 0 then
    Exit(Core);
  EffectiveFillAlign(SP, Numeric, Fill, Align);
  case Align of
    '<': Result := Core + RepeatFill(Fill, Pad);
    '^':
      begin
        Left := Pad div 2;
        Result := RepeatFill(Fill, Left) + Core +
          RepeatFill(Fill, Pad - Left);
      end;
    '=':
      Result := SignS + Prefix + RepeatFill(Fill, Pad) +
        Body + Suffix;
  else
    Result := RepeatFill(Fill, Pad) + Core;
  end;
end;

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
      if Total >= SP.Width then
        Break;
      Inc(Z);
    until False;
    Exit(SignS + Prefix + Grouped + Rest);
  end;
  Result := FmtPad(SignS, Prefix, Grouped + Rest, '', SP, True);
end;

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

{ ---- exact decimal core ---- }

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
  Move(V, Bits, SizeOf(Bits));
  Result.Neg := (Bits shr 63) <> 0;
  ExpField := Integer((Bits shr 52) and $7FF);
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
  Result.IsZero := Mant = 0;
  if Result.IsZero then
  begin
    Result.Num := BigZero;
    Result.Q := 0;
    Exit;
  end;
  if E2 >= 0 then
  begin
    Result.Num := BigShl(BigFromUInt64(Mant), UInt32(E2));
    Result.Q := 0;
  end
  else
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

function BigRoundDivHalfEven(const Num, Den: TBigNum): TBigNum;
var
  Qr, Rr: TBigNum;
  Cmp: Integer;
begin
  BigFloorDivMod(Num, Den, Qr, Rr);
  if BigIsZero(Rr) then
    Exit(Qr);
  Cmp := BigCompare(BigShl(Rr, 1), Den);
  if Cmp > 0 then
    Qr := BigAdd(Qr, BigFromInt64(1))
  else if (Cmp = 0) and BigIsOdd(Qr) then
    Qr := BigAdd(Qr, BigFromInt64(1));
  Result := Qr;
end;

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
  T := E.Q + ScaleExp;
  if T >= 0 then
    R := BigMul(E.Num, BigPow(BigFromInt64(10), UInt64(T)))
  else
    R := BigRoundDivHalfEven(E.Num, BigPow(BigFromInt64(10), UInt64(-T)));
  Result := BigToString(R);
end;

{ ---- float presentation renderers (body = intpart + rest) ---- }

procedure SplitFixedFromScaled(const Scaled: string; Prec: Integer;
  out IntRaw, FracRaw: string);
var
  Need: Integer;
  S: string;
begin
  S := Scaled;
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
  else if Alt then
    Rest := '.';
end;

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

procedure RenderGBody(const E: TExactDec; Prec: Integer;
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
    Exit;
  end;
  Exp10 := ExactExp10(E);
  Scaled := ExactRoundScaled(E, Prec - 1 - Exp10);
  if Length(Scaled) > Prec then
  begin
    Scaled := Copy(Scaled, 1, Prec);
    Inc(Exp10);
  end;
  while Length(Scaled) < Prec do
    Scaled := Scaled + '0';
  X := Exp10;
  if (X >= -4) and (X < Prec) and
    ((not EmptyStyle) or (X < Prec - 1)) then
  begin
    if X + 1 >= Prec then
    begin
      IntRaw := Scaled + RepeatFill('0', X + 1 - Prec);
      if Alt then
        Rest := '.' + RepeatFill('0', Prec - (X + 1))
      else
        Rest := '';
    end
    else if X >= 0 then
    begin
      IntRaw := Copy(Scaled, 1, X + 1);
      FracDigits := Copy(Scaled, X + 2, Prec - X - 1);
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

function FormatExactPresentation(const E: TExactDec; Typ: Char;
  const SP: TFormatSpecRec; const Suffix: string): string;
var
  IntRaw, Rest: string;
  Prec, Sig: Integer;
  Upper: Boolean;
begin
  Upper := (Typ = 'E') or (Typ = 'F') or (Typ = 'G');
  case Typ of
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
  Result := AssembleNumeric(SignFor(SP, E.Neg), '', IntRaw,
    Rest, SP, 3);
end;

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
  IsNaN := IsInf and
    ((Bits and UInt64($FFFFFFFFFFFFF)) <> 0);
  IsInf := IsInf and (not IsNaN);
  Result := IsInf or IsNaN;
end;

function FormatFloatValue(V: Double;
  const SP: TFormatSpecRec): string;
var
  Typ: Char;
  IsInf, IsNaN, NegSign: Boolean;
  Body, Suffix, IntRaw, Rest, ReprS: string;
  E, E100: TExactDec;
  Sig: Integer;
  I: Integer;
begin
  Typ := SP.TypeChar;
  if (Typ = 's') and (SP.Grouping = ',') then
    raise EFormatterValueError.Create(
      'Cannot specify '','' with ''s''.');
  if (Typ = 's') and (SP.Grouping = '_') then
    raise EFormatterValueError.Create(
      'Cannot specify ''_'' with ''s''.');
  if (Typ <> #0) and (Pos(Typ, 'eEfFgGn%') = 0) then
    raise EFormatterValueError.Create(Format(
      'Unknown format code ''%s'' for object of type ''float''',
      [Typ]));
  Suffix := '';
  if Typ = '%' then
    Suffix := '%';
  if FloatClassify(V, IsInf, IsNaN, NegSign) then
  begin
    if IsNaN then
    begin
      Body := 'nan';
      NegSign := False;
    end
    else
      Body := 'inf';
    if (Typ = 'E') or (Typ = 'F') or (Typ = 'G') then
      Body := UpperCase(Body);
    Exit(AssembleNumeric(SignFor(SP, NegSign), '', Body,
      Suffix, SP, 3));
  end;
  if Typ = '%' then
  begin
    if FloatClassify(V * 100.0, IsInf, IsNaN, NegSign) then
    begin
      if IsNaN then
        Body := 'nan'
      else
        Body := 'inf';
      Exit(AssembleNumeric(SignFor(SP, NegSign), '', Body,
        '%', SP, 3));
    end;
    E100 := ExactFromDouble(V * 100.0);
    Exit(FormatExactPresentation(E100, 'f', SP, '%'));
  end;
  E := ExactFromDouble(V);
  if Typ = #0 then
  begin
    if SP.HasPrecision then
    begin
      Sig := SP.Precision;
      if Sig = 0 then
        Sig := 1;
      RenderGBody(E, Sig, SP.Alt, False, True, IntRaw, Rest);
      Exit(AssembleNumeric(SignFor(SP, E.Neg), '', IntRaw,
        Rest, SP, 3));
    end;
    ReprS := PythonFloatRepr(Abs(V));
    IntRaw := '';
    Rest := '';
    I := 1;
    while (I <= Length(ReprS)) and (ReprS[I] <> '.') and
      (ReprS[I] <> 'e') and (ReprS[I] <> 'E') do
      Inc(I);
    IntRaw := Copy(ReprS, 1, I - 1);
    Rest := Copy(ReprS, I, Length(ReprS) - I + 1);
    if SP.Alt and (Pos('.', ReprS) = 0) and
      (Pos('e', ReprS) = 0) and (Pos('E', ReprS) = 0) then
      Rest := Rest + '.0';
    Exit(AssembleNumeric(SignFor(SP, E.Neg), '', IntRaw,
      Rest, SP, 3));
  end;
  if Typ = 'n' then
  begin
    if SP.HasPrecision then
      Sig := SP.Precision
    else
      Sig := 6;
    if Sig = 0 then
      Sig := 1;
    RenderGBody(E, Sig, SP.Alt, False, False, IntRaw, Rest);
    Exit(AssembleNumeric(SignFor(SP, E.Neg), '', IntRaw,
      Rest, SP, 3));
  end;
  Result := FormatExactPresentation(E, Typ, SP, '');
end;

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

function FormatIntValue(V: Int64;
  const TypeName: string; const SP: TFormatSpecRec): string;
var
  Typ, Eff: Char;
  E: TExactDec;
  Mag: UInt64;
  Digits, Prefix: string;
  Base, GroupSize: Integer;
  Upper: Boolean;
begin
  Typ := SP.TypeChar;
  Eff := Typ;
  if Eff = #0 then
    Eff := 'd';
  if (Eff = 's') and (SP.Grouping = ',') then
    raise EFormatterValueError.Create(
      'Cannot specify '','' with ''s''.');
  if (Eff = 's') and (SP.Grouping = '_') then
    raise EFormatterValueError.Create(
      'Cannot specify ''_'' with ''s''.');
  if (Typ <> #0) and (Pos(Typ, 'bcdeEfFgGnoxX%') = 0) then
    raise EFormatterValueError.Create(SysUtils.Format(
      'Unknown format code ''%s'' for object of type ''%s''',
      [Typ, TypeName]));
  if (SP.Grouping = ',') and (Pos(Eff, 'boxXc') > 0) then
    raise EFormatterValueError.Create(SysUtils.Format(
      'Cannot specify '','' with ''%s''.', [Eff]));
  if (SP.Grouping = '_') and (Eff = 'c') then
    raise EFormatterValueError.Create(
      'Cannot specify ''_'' with ''c''.');
  if SP.HasPrecision and (Pos(Eff, 'eEfFgG%') = 0) then
    raise EFormatterValueError.Create(
      'Precision not allowed in integer format specifier');
  if Pos(Eff, 'eEfFgG') > 0 then
  begin
    E := ExactFromDouble(Double(V));
    Exit(FormatExactPresentation(E, Eff, SP, ''));
  end;
  if Eff = '%' then
  begin
    E := ExactFromDouble(Double(V) * 100.0);
    Exit(FormatExactPresentation(E, 'f', SP, '%'));
  end;
  if Eff = 'c' then
  begin
    if SP.Sign <> #0 then
      raise EFormatterValueError.Create(
        'Sign not allowed with integer format specifier ''c''');
    if SP.Alt then
      raise EFormatterValueError.Create(
        'Alternate form (#) not allowed with integer format ' +
        'specifier ''c''');
    if (V < 0) or (V > $10FFFF) then
      raise EFormatterOverflowError.Create(
        '%c arg not in range(0x110000)');
    Exit(FmtPad('', '', Utf8EncodeCp(Integer(V)), '', SP, True));
  end;
  { integral presentations }
  if V < 0 then
    Mag := UInt64(-(V + 1)) + 1
  else
    Mag := UInt64(V);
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
  if Base = 10 then
    Digits := BigToString(BigFromUInt64(Mag))
  else
    Digits := BigToStringBase(BigFromUInt64(Mag), Base);
  if Upper then
    Digits := UpperCase(Digits);
  if SP.Grouping = '_' then
  begin
    if Base = 10 then
      GroupSize := 3
    else
      GroupSize := 4;
  end
  else
    GroupSize := 3;
  Result := AssembleNumeric(SignFor(SP, V < 0), Prefix,
    Digits, '', SP, GroupSize);
end;

function FormatStringValue(const S: string;
  const SP: TFormatSpecRec): string;
var
  Body: string;
  Keep, I, Cp, L: Integer;
begin
  if (SP.TypeChar <> #0) and (SP.TypeChar <> 's') then
    raise EFormatterValueError.Create(SysUtils.Format(
      'Unknown format code ''%s'' for object of type ''str''',
      [SP.TypeChar]));
  if (SP.Sign = '+') or (SP.Sign = '-') then
    raise EFormatterValueError.Create(
      'Sign not allowed in string format specifier');
  if SP.Sign = ' ' then
    raise EFormatterValueError.Create(
      'Space not allowed in string format specifier');
  if SP.Grouping = ',' then
    raise EFormatterValueError.Create(
      'Cannot specify '','' with ''s''.');
  if SP.Grouping = '_' then
    raise EFormatterValueError.Create(
      'Cannot specify ''_'' with ''s''.');
  if SP.HasAlign and (SP.Align = '=') then
    raise EFormatterValueError.Create(
      '''='' alignment not allowed in string format specifier');
  if SP.Alt then
    raise EFormatterValueError.Create(
      'Alternate form (#) not allowed in string format specifier');
  if (SP.TypeChar <> #0) and (SP.TypeChar <> 's') then
    raise EFormatterValueError.Create(Format(
      'Unknown format code ''%s'' for object of type ''str''',
      [SP.TypeChar]));
  Body := S;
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

function TStringFormatter.FormatField(const Value: TJsonValue;
  const FormatSpec: string): string;
var
  SP: TFormatSpecRec;
begin
  if (Value.Kind = jkBool) and (FormatSpec = '') then
  begin
    if Value.BoolValue then
      Exit('True')
    else
      Exit('False');
  end;
  case Value.Kind of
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
          Exit(FormatIntValue(1, 'bool', SP))
        else
          Exit(FormatIntValue(0, 'bool', SP));
      end;
    jkNumber:
      begin
        if Value.IsInt then
        begin
          SP := ParseFormatSpec(FormatSpec, 'int');
          Exit(FormatIntValue(Value.IntValue, 'int', SP));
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

function TStringFormatter.VFormat(const FormatString: string;
  const Args: array of TJsonValue;
  const KwNames: TStringArray;
  const KwValues: array of TJsonValue): string;

  function VFormatInternal(const S: string; Depth: Integer;
    var AutoIdx: Integer; var AutoOff: Boolean): string;
  var
    Items: TFormatParseArray;
    I: Integer;
    FN, Spec: string;
    Obj: TJsonValue;
    ArgUsed: string;
  begin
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
  Result := 0;
  case S[I] of
    #9..#13, ' ':
      Exit(1);
    #28..#31:
      if Unicode then
        Exit(1);
  end;
  Left := System.Length(S) - I;
  if not Unicode or (S[I] < #$80) or (Left < 1) then
    Exit;
  if S[I] = #$C2 then
  begin
    if S[I + 1] in [#$85, #$A0] then
      Result := 2;
  end
  else if Left >= 2 then
    case S[I] of
      #$E1:
        if (S[I + 1] = #$9A) and (S[I + 2] = #$80) then
          Result := 3;
      #$E2:
        if ((S[I + 1] = #$80) and
          (S[I + 2] in [#$80..#$8A, #$A8, #$A9, #$AF])) or
          ((S[I + 1] = #$81) and (S[I + 2] = #$9F)) then
          Result := 3;
      #$E3:
        if (S[I + 1] = #$80) and (S[I + 2] = #$80) then
          Result := 3;
    end;
end;

function PythonSplit(const S: string; Unicode: Boolean): TStringArray;
var
  I, Start, W: Integer;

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

function PythonInt(const S: string; out V: Int64): Boolean;
var
  I, Last, D: Integer;
  Neg: Boolean;
begin
  Result := False;
  V := 0;
  I := 1;
  Last := System.Length(S);
  while (I <= Last) and (SpaceAt(S, I, False) > 0) do
    Inc(I);
  while (Last >= I) and (SpaceAt(S, Last, False) > 0) do
    Dec(Last);
  if I > Last then
    Exit;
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

initialization
  Whitespace := ' ' + #9 + #10 + #13 + #11 + #12;
  Printable := Digits + AsciiLetters + Punctuation + Whitespace;

end.
