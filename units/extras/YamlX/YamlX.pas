unit YamlX;

{ YamlX - YAML loader/dumper subset in the style of PyYAML
  (original implementation, units/extras).

  Parses block mappings/sequences, flow collections, plain /
  single-quoted / double-quoted scalars, literal and folded
  block scalars, anchors/aliases, merge keys, explicit core
  tags, comments, and multi-document streams. Scalar
  resolution follows PyYAML's YAML 1.1 rules (yes/no/on/off
  booleans, 0-prefixed octals, sexagesimal numbers, .inf/.nan,
  underscore digits) with timestamps resolved as text
  (documented deviation). Dumping emits block style with
  PyYAML-like plain-safety quoting (multiline strings use
  double-quoted escaping instead of PyYAML's single-quoted
  layout; values roundtrip identically). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  EYamlError = class(Exception);

  TYamlKind = (ykNull, ykBool, ykInt, ykFloat, ykText, ykSeq,
    ykMap);

  TYamlValue = record
    Kind: TYamlKind;
    B: Boolean;
    I: Int64;
    F: Double;
    S: string;
    Items: array of TYamlValue; { seq items / map values }
    Keys: array of TYamlValue; { map keys (parallel) }
  end;

  TYamlArray = array of TYamlValue;

function YNull: TYamlValue;
function YBool(V: Boolean): TYamlValue;
function YInt(V: Int64): TYamlValue;
function YFloat(V: Double): TYamlValue;
function YText(const V: string): TYamlValue;
function YSeqEmpty: TYamlValue;
function YMapEmpty: TYamlValue;
procedure YSeqAppend(var V: TYamlValue;
  const Item: TYamlValue);
procedure YMapSet(var V: TYamlValue;
  const Key, Val: TYamlValue);
function YMapGet(const V: TYamlValue;
  const KeyText: string;
  out Val: TYamlValue): Boolean;
function YMapGetInt(const V: TYamlValue;
  const KeyText: string;
  const Default: Int64 = 0): Int64;
function YamlEqual(const A, B: TYamlValue): Boolean;

function ParseYaml(const S: string): TYamlValue;
function ParseYamlAll(const S: string): TYamlArray;
function DumpYaml(const V: TYamlValue): string;
function DumpYamlAll(const Docs: TYamlArray): string;

implementation

uses
  Json;

{ ---- value constructors & accessors ---- }

{ a value of no kind with all fields empty; the others start from it }
function YNull: TYamlValue;
begin
  Result.Kind := ykNull;
  Result.B := False;
  Result.I := 0;
  Result.F := 0;
  Result.S := '';
  { the values of a list or a mapping; the keys of a mapping are at the same
    places }
  Result.Items := nil;
  Result.Keys := nil;
end;

function YBool(V: Boolean): TYamlValue;
begin
  Result := YNull;
  Result.Kind := ykBool;
  Result.B := V;
end;

function YInt(V: Int64): TYamlValue;
begin
  Result := YNull;
  Result.Kind := ykInt;
  Result.I := V;
end;

function YFloat(V: Double): TYamlValue;
begin
  Result := YNull;
  Result.Kind := ykFloat;
  Result.F := V;
end;

function YText(const V: string): TYamlValue;
begin
  Result := YNull;
  Result.Kind := ykText;
  Result.S := V;
end;

function YSeqEmpty: TYamlValue;
begin
  Result := YNull;
  Result.Kind := ykSeq;
end;

function YMapEmpty: TYamlValue;
begin
  Result := YNull;
  Result.Kind := ykMap;
end;

procedure YSeqAppend(var V: TYamlValue;
  const Item: TYamlValue);
begin
  SetLength(V.Items, Length(V.Items) + 1);
  V.Items[High(V.Items)] := Item;
end;

{ equal in kind and content, so 1 and 1.0 differ }
function YamlEqual(const A, B: TYamlValue): Boolean;
var
  I: Integer;
begin
  Result := False;
  if A.Kind <> B.Kind then
    Exit;
  { a NaN is not equal to itself, as in Python }
  case A.Kind of
    ykNull: Result := True;
    ykBool: Result := A.B = B.B;
    ykInt: Result := A.I = B.I;
    ykFloat: Result := A.F = B.F;
    ykText: Result := A.S = B.S;
    ykSeq:
    begin
      if Length(A.Items) <> Length(B.Items) then
        Exit;
      for I := 0 to High(A.Items) do
        if not YamlEqual(A.Items[I], B.Items[I]) then
          Exit;
      Result := True;
    end;
    { mappings are only equal here when their entries come in the same order }
    ykMap:
    begin
      if Length(A.Items) <> Length(B.Items) then
        Exit;
      for I := 0 to High(A.Items) do
        if not YamlEqual(A.Keys[I], B.Keys[I]) or
          not YamlEqual(A.Items[I], B.Items[I]) then
          Exit;
      Result := True;
    end;
  end;
end;

{ set or replace one entry; the order of the entries stays }
procedure YMapSet(var V: TYamlValue;
  const Key, Val: TYamlValue);
var
  I: Integer;
begin
  { anything else becomes an empty mapping first }
  if V.Kind <> ykMap then
    V := YMapEmpty;
  for I := 0 to High(V.Keys) do
    if YamlEqual(V.Keys[I], Key) then
    begin
      V.Items[I] := Val;
      Exit;
    end;
  SetLength(V.Keys, Length(V.Keys) + 1);
  SetLength(V.Items, Length(V.Items) + 1);
  V.Keys[High(V.Keys)] := Key;
  V.Items[High(V.Items)] := Val;
end;

{ find an entry by a text key; False when there is none }
function YMapGet(const V: TYamlValue;
  const KeyText: string;
  out Val: TYamlValue): Boolean;
var
  I: Integer;
begin
  Result := False;
  Val := YNull;
  if V.Kind <> ykMap then
    Exit;
  for I := 0 to High(V.Keys) do
    if (V.Keys[I].Kind = ykText) and
      (V.Keys[I].S = KeyText) then
    begin
      Val := V.Items[I];
      Exit(True);
    end;
end;

{ the default also when the value is no integer }
function YMapGetInt(const V: TYamlValue;
  const KeyText: string;
  const Default: Int64 = 0): Int64;
var
  Val: TYamlValue;
begin
  if YMapGet(V, KeyText, Val) and (Val.Kind = ykInt) then
    Result := Val.I
  else
    Result := Default;
end;

{ a copy that shares no arrays, because dynamic arrays are shared on
  assignment }
function DeepCopy(const V: TYamlValue): TYamlValue;
var
  I: Integer;
begin
  Result := V;
  Result.Items := nil;
  Result.Keys := nil;
  SetLength(Result.Items, Length(V.Items));
  for I := 0 to High(V.Items) do
    Result.Items[I] := DeepCopy(V.Items[I]);
  SetLength(Result.Keys, Length(V.Keys));
  for I := 0 to High(V.Keys) do
    Result.Keys[I] := DeepCopy(V.Keys[I]);
end;

{ ---- scalar resolution (PyYAML 1.1 core subset) ---- }

function IsDigitCh(C: Char): Boolean;
begin
  Result := (C >= '0') and (C <= '9');
end;

{ 1_000 is a number in YAML 1.1 }
function StripUnderscores(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    if S[I] <> '_' then
      Result := Result + S[I];
end;

{ numbers to the base 60, such as 1:30 for 90; PyYAML knows them for times and
  angles }
function TryParseSexagesimal(const S: string;
  out IntVal: Int64; out FloatVal: Double;
  out IsFloat: Boolean): Boolean;
{ groups separated by ':'; trailing groups must be < 60 }
var
  I, StartPos, Groups, GroupVal, J, K: Integer;
  Part: string;
  FracStr: string;
  FracVal, Divisor: Double;
  AllDigits: Boolean;
  FracPart: string;
  DotPos: Integer;
begin
  Result := False;
  IntVal := 0;
  FloatVal := 0;
  IsFloat := False;
  Groups := 0;
  StartPos := 1;
  FracPart := S;
  { only the last group can have a fraction }
  DotPos := Pos('.', S);
  if DotPos > 0 then
  begin
    IsFloat := True;
    FracPart := Copy(S, 1, DotPos - 1);
  end
  else
    FracPart := S;
  I := 1;
  IntVal := 0;
  FloatVal := 0;
  { one step past the end closes the last group }
  while I <= Length(FracPart) + 1 do
  begin
    if (I > Length(FracPart)) or (FracPart[I] = ':') then
    begin
      Part := StripUnderscores(
        Copy(FracPart, StartPos, I - StartPos));
      if Part = '' then
        Exit(False);
      AllDigits := True;
      GroupVal := 0;
      for J := 1 to Length(Part) do
      begin
        if not IsDigitCh(Part[J]) then
          AllDigits := False
        else
          GroupVal := GroupVal * 10 +
            (Ord(Part[J]) - Ord('0'));
      end;
      if not AllDigits then
        Exit(False);
      { only the first group may be 60 or more }
      if (Groups > 0) and (GroupVal >= 60) then
        Exit(False);
      IntVal := IntVal * 60 + GroupVal;
      Inc(Groups);
      StartPos := I + 1;
    end;
    Inc(I);
  end;
  { without a colon it is no such number }
  if Groups < 2 then
    Exit(False);
  FloatVal := IntVal;
  if IsFloat then
  begin
    FracStr := Copy(S, DotPos + 1, Length(S) - DotPos);
    FracVal := 0;
    Divisor := 1;
    { the digits after the dot, one by one }
    for K := 1 to Length(FracStr) do
    begin
      if not IsDigitCh(FracStr[K]) then
        Exit(False);
      Divisor := Divisor * 10;
      FracVal := FracVal +
        (Ord(FracStr[K]) - Ord('0')) / Divisor;
    end;
    FloatVal := FloatVal + FracVal;
  end;
  Result := True;
end;

function LowerAsciiStr2(const S: string): string;
var
  I: Integer;
begin
  Result := S;
  for I := 1 to Length(Result) do
    if (Result[I] >= 'A') and (Result[I] <= 'Z') then
      Result[I] := Chr(Ord(Result[I]) + 32);
end;

function IsAllDigitsStr(const S: string): Boolean;
var
  I: Integer;
begin
  Result := S <> '';
  for I := 1 to Length(S) do
    if not IsDigitCh(S[I]) then
      Exit(False);
end;

function IsAllOctalDigits(const S: string): Boolean;
var
  I: Integer;
begin
  Result := S <> '';
  for I := 1 to Length(S) do
    if (S[I] < '0') or (S[I] > '7') then
      Exit(False);
end;

{ the same test as the regular expression of PyYAML, only less strict; the
  conversion has already accepted the number }
function IsYamlFloatShape(const S: string): Boolean;
{ [-+]?(\.[0-9]+|[0-9]+(\.[0-9]*)?)([eE][-+]?[0-9]+)? with '.' }
var
  I, DotPos: Integer;
  HasDigit: Boolean;
begin
  Result := False;
  DotPos := Pos('.', S);
  { without a dot it is not a float, so 1e3 is text }
  if DotPos = 0 then
    Exit;
  I := 1;
  if (Length(S) >= 1) and ((S[1] = '-') or (S[1] = '+')) then
    I := 2;
  HasDigit := False;
  { only these characters, and at least one digit }
  while (I <= Length(S)) and
    (IsDigitCh(S[I]) or (S[I] = '.') or (S[I] = 'e') or
     (S[I] = 'E') or (S[I] = '-') or (S[I] = '+') or
     (S[I] = '_')) do
  begin
    if IsDigitCh(S[I]) then
      HasDigit := True;
    Inc(I);
  end;
  { the loop must have reached the end }
  Result := HasDigit and (I > Length(S));
end;

{ the bits of infinity: writing 1/0 could raise an error }
function InfValue: Double;
var
  Bits: UInt64;
begin
  Bits := UInt64($7FF0000000000000);
  Move(Bits, Result, SizeOf(Result));
end;

function NegInfValue: Double;
var
  Bits: UInt64;
begin
  Bits := UInt64($FFF0000000000000);
  Move(Bits, Result, SizeOf(Result));
end;

function NaNValue: Double;
var
  Bits: UInt64;
begin
  Bits := UInt64($7FF8000000000000);
  Move(Bits, Result, SizeOf(Result));
end;

{ the type of a value without quotes, by its look }
function ResolvePlain(const S: string): TYamlValue;
var
  Lower: string;
  T: string;
  Neg: Boolean;
  V: UInt64;
  I: Integer;
  SexInt: Int64;
  SexFloat: Double;
  SexIsFloat: Boolean;
  FS: TFormatSettings;
  FVal: Double;
  Rest: string;
  OkHex: Boolean;
  J, J2, J3, D: Integer;
begin
  { nothing or a tilde is null }
  if (S = '') or (S = '~') then
    Exit(YNull);
  Lower := LowerAsciiStr2(S);
  if (Lower = 'null') then
    Exit(YNull);
  { YAML 1.1 takes yes, no, on and off as booleans }
  if (Lower = 'true') or (Lower = 'yes') or (Lower = 'on') then
    Exit(YBool(True));
  if (Lower = 'false') or (Lower = 'no') or (Lower = 'off') then
    Exit(YBool(False));
  if (Lower = '.inf') or (Lower = '+.inf') then
    Exit(YFloat(InfValue));
  if (Lower = '-.inf') then
    Exit(YFloat(NegInfValue));
  if (Lower = '.nan') then
    Exit(YFloat(NaNValue));
  { sexagesimal (contains ':') }
  if Pos(':', S) > 0 then
  begin
    { the sign goes first }
    T := S;
    Neg := False;
    if (Length(T) >= 1) and ((T[1] = '-') or (T[1] = '+')) then
    begin
      Neg := T[1] = '-';
      T := Copy(T, 2, Length(T) - 1);
    end;
    if TryParseSexagesimal(T, SexInt, SexFloat,
      SexIsFloat) then
    begin
      if SexIsFloat then
      begin
        if Neg then
          SexFloat := -SexFloat;
        Exit(YFloat(SexFloat));
      end;
      if Neg then
        SexInt := -SexInt;
      Exit(YInt(SexInt));
    end;
    { timestamps and other colon strings stay text }
    Exit(YText(S));
  end;
  { integers }
  T := StripUnderscores(S);
  Neg := False;
  I := 1;
  if (Length(T) >= 1) and ((T[1] = '-') or (T[1] = '+')) then
  begin
    Neg := T[1] = '-';
    I := 2;
  end;
  if I <= Length(T) then
  { the number without its sign }
  begin
    Rest := Copy(T, I, Length(T) - I + 1);
    { hexadecimal }
    if (Length(Rest) >= 2) and (Rest[1] = '0') and
      ((Rest[2] = 'x') or (Rest[2] = 'X')) then
    begin
      V := 0;
      { 0x alone is text }
      OkHex := Length(Rest) > 2;
      for J := 3 to Length(Rest) do
      begin
        if (Rest[J] >= '0') and (Rest[J] <= '9') then
          D := Ord(Rest[J]) - Ord('0')
        else if (Rest[J] >= 'a') and (Rest[J] <= 'f') then
          D := Ord(Rest[J]) - Ord('a') + 10
        else if (Rest[J] >= 'A') and (Rest[J] <= 'F') then
          D := Ord(Rest[J]) - Ord('A') + 10
        else
          OkHex := False;
        V := V * 16 + UInt64(D);
      end;
      if OkHex then
      begin
        if Neg then
          Exit(YInt(-Int64(V)))
        else
          Exit(YInt(Int64(V)));
      end;
    end
    { a leading zero means octal in YAML 1.1 }
    else if (Length(Rest) > 1) and (Rest[1] = '0') and
      IsAllOctalDigits(Rest) then
    begin
      V := 0;
      for J2 := 1 to Length(Rest) do
        V := V * 8 + UInt64(Ord(Rest[J2]) - Ord('0'));
      { a number over 64 bits wraps around here, where Python has long
        integers }
      if Neg then
        Exit(YInt(-Int64(V)))
      else
        Exit(YInt(Int64(V)));
    end
    { decimal }
    else if IsAllDigitsStr(Rest) then
    begin
      V := 0;
      for J3 := 1 to Length(Rest) do
        V := V * 10 + UInt64(Ord(Rest[J3]) - Ord('0'));
      if Neg then
        Exit(YInt(-Int64(V)))
      else
        Exit(YInt(Int64(V)));
    end;
  end;
  { floats: PyYAML requires a '.' (so '1e3' stays text) }
  if Pos('.', S) > 0 then
  begin
    { the dot counts whatever the settings of the computer say }
    FS := DefaultFormatSettings;
    FS.DecimalSeparator := '.';
    FS.ThousandSeparator := #0;
    { the conversion takes more than YAML allows, so look at the shape as well
      }
    if TryStrToFloat(StripUnderscores(S), FVal, FS) then
    begin
      { guard: must look like a YAML float, not date-ish text }
      if IsYamlFloatShape(S) then
        Exit(YFloat(FVal));
    end;
  end;
  Result := YText(S);
end;

{ ---- parser ---- }

function TrimWS2(const S: string): string;
var
  Lo, Hi: Integer;
begin
  Lo := 1;
  Hi := Length(S);
  while (Lo <= Hi) and
    ((S[Lo] = ' ') or (S[Lo] = #9)) do
    Inc(Lo);
  while (Hi >= Lo) and
    ((S[Hi] = ' ') or (S[Hi] = #9)) do
    Dec(Hi);
  if Hi < Lo then
    Result := ''
  else
    Result := Copy(S, Lo, Hi - Lo + 1);
end;

function TrimLeftWS2(const S: string): string;
var
  Lo: Integer;
begin
  Lo := 1;
  while (Lo <= Length(S)) and
    ((S[Lo] = ' ') or (S[Lo] = #9)) do
    Inc(Lo);
  Result := Copy(S, Lo, Length(S) - Lo + 1);
end;

{ append one code point as UTF-8 }
procedure AppendUtf8(var Dest: string; CP: Integer);
begin
  if CP < $80 then
    Dest := Dest + Chr(CP)
  else if CP < $800 then
    Dest := Dest + Chr($C0 or (CP shr 6)) + Chr($80 or (CP and $3F))
  else if CP < $10000 then
    Dest := Dest + Chr($E0 or (CP shr 12)) +
      Chr($80 or ((CP shr 6) and $3F)) + Chr($80 or (CP and $3F))
  else
    Dest := Dest + Chr($F0 or (CP shr 18)) +
      Chr($80 or ((CP shr 12) and $3F)) +
      Chr($80 or ((CP shr 6) and $3F)) + Chr($80 or (CP and $3F));
end;

type
  TYamlParser = class
  private
    { all lines of the text and the next one to be read }
    Lines: TStringArray;
    Idx: Integer;
    { the anchors (&name) of this document and their values }
    AnchorNames: TStringArray;
    AnchorValues: TYamlArray;
    { text after --- on the same line belongs to the first node }
    DocFirstText: string;
    HasDocFirst: Boolean;
    function IndentOf(const Line: string): Integer;
    function IsBlankLine(const Line: string): Boolean;
    function IsCommentLine(const Line: string): Boolean;
    function IsDocMarker(const Line: string;
      out IsEnd: Boolean): Boolean;
    procedure CheckTabIndent(const Line: string);
    procedure SkipBlankComments;
    function PeekSignificant: Integer;
    function StripInlineComment(const S: string): string;
    function FindMappingColon(const S: string;
      out ColonPos: Integer): Boolean;
    function FoldPlainText(const S: string): string;
    function DecodeSingleQuoted(const Inner: string): string;
    function DecodeDoubleQuoted(const Inner: string): string;
    procedure StoreAnchor(const Name: string;
      const V: TYamlValue);
    function LookupAnchor(const Name: string;
      out V: TYamlValue): Boolean;
    function ParseBlockNode(MinIndent,
      ParentIndent: Integer): TYamlValue;
    function ParseSequence(DashIndent: Integer;
      const FirstText: string; HasFirst: Boolean): TYamlValue;
    function ParseMapping(MapIndent: Integer;
      const FirstText: string; HasFirst: Boolean): TYamlValue;
    function ParseNodeFromFirstLine(const Text: string;
      Col, ParentIndent: Integer): TYamlValue;
    function ParseValueRest(const Rest: string;
      MapIndent, Col: Integer): TYamlValue;
    function ParseBlockScalar(const Header: string;
      ParentIndent: Integer): TYamlValue;
    function ParseFlowText(const Text: string;
      ParentIndent: Integer): TYamlValue;
    function ParseQuotedBlock(const FirstText: string;
      QuoteCh: Char;
      ParentIndent: Integer): TYamlValue;
    function ParseKeyToken(const S: string): TYamlValue;
    function ApplyTag(const TagName: string;
      const V: TYamlValue;
      const RawScalar: string;
      IsScalar: Boolean): TYamlValue;
  public
    constructor Create(const S: string);
    function ParseAllDocs: TYamlArray;
  end;

{ split the text into lines; CR and CR LF count as LF }
constructor TYamlParser.Create(const S: string);
var
  Normalized: string;
  I, StartPos: Integer;
begin
  inherited Create;
  Normalized := '';
  I := 1;
  while I <= Length(S) do
  begin
    if S[I] = #13 then
    begin
      Normalized := Normalized + #10;
      if (I < Length(S)) and (S[I + 1] = #10) then
        Inc(I);
    end
    else
      Normalized := Normalized + S[I];
    Inc(I);
  end;
  Lines := nil;
  StartPos := 1;
  { one step past the end closes the last line }
  for I := 1 to Length(Normalized) + 1 do
  begin
    if (I > Length(Normalized)) or (Normalized[I] = #10) then
    { the last line has text but no line end }
    begin
      if I > StartPos then
      begin
        SetLength(Lines, Length(Lines) + 1);
        Lines[High(Lines)] :=
          Copy(Normalized, StartPos, I - StartPos);
      end
      { an empty line in the middle; nothing is added after the last line end
        }
      else if I <= Length(Normalized) then
      begin
        SetLength(Lines, Length(Lines) + 1);
        Lines[High(Lines)] := '';
      end;
      StartPos := I + 1;
    end;
  end;
  Idx := 0;
  AnchorNames := nil;
  AnchorValues := nil;
  DocFirstText := '';
  HasDocFirst := False;
end;

{ only spaces make the indent }
function TYamlParser.IndentOf(const Line: string): Integer;
begin
  Result := 0;
  while (Result < Length(Line)) and (Line[Result + 1] = ' ') do
    Inc(Result);
end;

function TYamlParser.IsBlankLine(const Line: string): Boolean;
var
  I: Integer;
begin
  Result := True;
  for I := 1 to Length(Line) do
    if not ((Line[I] = ' ') or (Line[I] = #9)) then
      Exit(False);
end;

function TYamlParser.IsCommentLine(const Line: string): Boolean;
var
  I: Integer;
begin
  I := 1;
  while (I <= Length(Line)) and
    ((Line[I] = ' ') or (Line[I] = #9)) do
    Inc(I);
  Result := (I <= Length(Line)) and (Line[I] = '#');
end;

{ --- starts a document and ... ends one; both must stand at the start of the
  line }
function TYamlParser.IsDocMarker(const Line: string;
  out IsEnd: Boolean): Boolean;
var
  T: string;
begin
  IsEnd := False;
  T := Line;
  { trailing spaces ignored for marker detection }
  while (Length(T) > 0) and (T[Length(T)] = ' ') do
    Delete(T, Length(T), 1);
  if T = '---' then
    Exit(True);
  { the marker with text behind it }
  if (Length(T) > 3) and (Copy(T, 1, 4) = '--- ') then
    Exit(True);
  if T = '...' then
  begin
    IsEnd := True;
    Exit(True);
  end;
  if (Length(T) > 3) and (Copy(T, 1, 4) = '... ') then
  begin
    IsEnd := True;
    Exit(True);
  end;
  Result := False;
end;

{ YAML forbids tabs in the indent, because their width is not defined }
procedure TYamlParser.CheckTabIndent(const Line: string);
var
  I: Integer;
begin
  I := 1;
  while (I <= Length(Line)) and
    ((Line[I] = ' ') or (Line[I] = #9)) do
  begin
    if Line[I] = #9 then
      raise EYamlError.Create(
        'found character ''\t'' that cannot start any token');
    Inc(I);
  end;
end;

{ go to the next line that matters }
procedure TYamlParser.SkipBlankComments;
var
  IsEnd: Boolean;
begin
  while Idx <= High(Lines) do
  begin
    if IsDocMarker(Lines[Idx], IsEnd) then
      Exit;
    if IsBlankLine(Lines[Idx]) or
      IsCommentLine(Lines[Idx]) then
    begin
      Inc(Idx);
      Continue;
    end;
    Exit;
  end;
end;

{ the number of the next line that matters, or -1 at the end of the document;
  the position does not change }
function TYamlParser.PeekSignificant: Integer;
var
  Saved: Integer;
  IsEnd: Boolean;
begin
  Saved := Idx;
  SkipBlankComments;
  if Idx > High(Lines) then
    Result := -1
  else if IsDocMarker(Lines[Idx], IsEnd) then
    Result := -1
  else
    Result := Idx;
  Idx := Saved;
end;

{ cut a comment off, but not a # inside quotes or inside a word }
function TYamlParser.StripInlineComment(
  const S: string): string;
var
  I: Integer;
  Q: Char;
begin
  Q := #0;
  for I := 1 to Length(S) do
  begin
    { inside quotes only the same quote matters }
    if Q <> #0 then
    begin
      if S[I] = Q then
        Q := #0;
    end
    else if (S[I] = '"') or (S[I] = '''') then
      Q := S[I]
    { a comment needs white space before the # }
    else if (S[I] = '#') and ((I = 1) or
      (S[I - 1] = ' ') or (S[I - 1] = #9)) then
    begin
      Result := Copy(S, 1, I - 1);
      Exit;
    end;
  end;
  Result := S;
end;

{ find the colon between key and value: outside quotes and brackets, and
  followed by white space or the end, so that http://x is no mapping }
function TYamlParser.FindMappingColon(const S: string;
  out ColonPos: Integer): Boolean;
var
  I, Depth: Integer;
  Q: Char;
begin
  Result := False;
  ColonPos := 0;
  Depth := 0;
  Q := #0;
  for I := 1 to Length(S) do
  begin
    if Q <> #0 then
    begin
      if S[I] = Q then
        Q := #0;
      Continue;
    end;
    case S[I] of
      '"', '''': Q := S[I];
      '[', '{': Inc(Depth);
      ']', '}': Dec(Depth);
      ':':
        if Depth = 0 then
        begin
          if (I = Length(S)) or (S[I + 1] = ' ') or
            (S[I + 1] = #9) then
          begin
            ColonPos := I;
            Exit(True);
          end;
        end;
    end;
  end;
end;

function TYamlParser.FoldPlainText(const S: string): string;
{ Fold line breaks in a multi-line plain/quoted scalar:
  single break -> space, k blank lines -> k newlines. }
var
  Lines2: TStringArray;
  I, StartPos, BlankRun: Integer;
  Cur: string;
begin
  { split at the line ends first }
  Lines2 := nil;
  StartPos := 1;
  for I := 1 to Length(S) + 1 do
  begin
    if (I > Length(S)) or (S[I] = #10) then
    begin
      SetLength(Lines2, Length(Lines2) + 1);
      Lines2[High(Lines2)] :=
        Copy(S, StartPos, I - StartPos);
      StartPos := I + 1;
    end;
  end;
  Result := '';
  BlankRun := 0;
  for I := 0 to High(Lines2) do
  begin
    { the indent of a line and the spaces at its end do not count }
    Cur := TrimWS2(Lines2[I]);
    if Cur = '' then
    begin
      Inc(BlankRun);
      { count the blank lines and write them when text follows }
      Continue;
    end;
    if Result <> '' then
    begin
      if BlankRun = 0 then
        Result := Result + ' '
      else
        Result := Result + StringOfChar(#10, BlankRun);
    end;
    Result := Result + Cur;
    BlankRun := 0;
  end;
end;

{ between single quotes only '' has a meaning: one quote }
function TYamlParser.DecodeSingleQuoted(const Inner: string): string;
var
  Folded: string;
  I: Integer;
begin
  Folded := FoldPlainText(Inner);
  Result := '';
  I := 1;
  while I <= Length(Folded) do
  begin
    { two quotes make one }
    if (Folded[I] = '''') and (I < Length(Folded)) and
      (Folded[I + 1] = '''') then
    begin
      Result := Result + '''';
      Inc(I, 2);
    end
    else
    begin
      Result := Result + Folded[I];
      Inc(I);
    end;
  end;
end;

{ -1 for a character that is no hexadecimal digit }
function HexDigitVal(C: Char): Integer;
begin
  if (C >= '0') and (C <= '9') then
    Result := Ord(C) - Ord('0')
  else if (C >= 'a') and (C <= 'f') then
    Result := Ord(C) - Ord('a') + 10
  else if (C >= 'A') and (C <= 'F') then
    Result := Ord(C) - Ord('A') + 10
  else
    Result := -1;
end;

{ text between double quotes with its backslash escapes }
function TYamlParser.DecodeDoubleQuoted(const Inner: string): string;
var
  I, CP, Digits, J, D: Integer;
  HexStr: string;
  S: string;
begin
  { fold first, protecting backslash-newline continuations }
  S := '';
  I := 1;
  while I <= Length(Inner) do
  begin
    if (Inner[I] = '\') and (I < Length(Inner)) and
      (Inner[I + 1] = #10) then
    begin
      { a backslash at the end of a line joins it to the next without a space;
        the indent of that line goes as well }
      Inc(I, 2);
      while (I <= Length(Inner)) and
        ((Inner[I] = ' ') or (Inner[I] = #9)) do
        Inc(I);
    end
    else
    begin
      S := S + Inner[I];
      Inc(I);
    end;
  end;
  S := FoldPlainText(S);
  Result := '';
  I := 1;
  { now the escapes }
  while I <= Length(S) do
  begin
    if S[I] <> '\' then
    begin
      Result := Result + S[I];
      Inc(I);
      Continue;
    end;
    Inc(I);
    if I > Length(S) then
      Break;
    case S[I] of
      'n': Result := Result + #10;
      't': Result := Result + #9;
      'r': Result := Result + #13;
      'b': Result := Result + #8;
      'f': Result := Result + #12;
      'v': Result := Result + #11;
      'a': Result := Result + #7;
      'e': Result := Result + #27;
      '0': Result := Result + #0;
      '"': Result := Result + '"';
      '\': Result := Result + '\';
      '/': Result := Result + '/';
      ' ': Result := Result + ' ';
      { a space that does not break, the next line sign, and the line and
        paragraph separators }
      '_': AppendUtf8(Result, $A0);
      'N': AppendUtf8(Result, $85);
      'L': AppendUtf8(Result, $2028);
      'P': AppendUtf8(Result, $2029);
      { a code point with 2, 4 or 8 digits }
      'x', 'u', 'U':
      begin
        if S[I] = 'x' then
          Digits := 2
        else if S[I] = 'u' then
          Digits := 4
        else
          Digits := 8;
        HexStr := Copy(S, I + 1, Digits);
        CP := 0;
        for J := 1 to Digits do
        begin
          D := -1;
          { too few digits count as a wrong one }
          if J <= Length(HexStr) then
            D := HexDigitVal(HexStr[J]);
          if D < 0 then
            raise EYamlError.Create(
              'found unknown escape character');
          CP := CP * 16 + D;
        end;
        AppendUtf8(Result, CP);
        Inc(I, Digits);
      end;
    else
      raise EYamlError.Create(
        'found unknown escape character');
    end;
    Inc(I);
  end;
end;

{ a name can be used again: the newer value replaces the older one }
procedure TYamlParser.StoreAnchor(const Name: string;
  const V: TYamlValue);
var
  I: Integer;
begin
  if Name = '' then
    Exit;
  for I := 0 to High(AnchorNames) do
    if AnchorNames[I] = Name then
    begin
      { a copy, so that later changes do not reach the anchor }
      AnchorValues[I] := DeepCopy(V);
      Exit;
    end;
  SetLength(AnchorNames, Length(AnchorNames) + 1);
  SetLength(AnchorValues, Length(AnchorValues) + 1);
  AnchorNames[High(AnchorNames)] := Name;
  AnchorValues[High(AnchorValues)] := DeepCopy(V);
end;

{ False when the name is unknown }
function TYamlParser.LookupAnchor(const Name: string;
  out V: TYamlValue): Boolean;
var
  I: Integer;
begin
  Result := False;
  V := YNull;
  for I := 0 to High(AnchorNames) do
    if AnchorNames[I] = Name then
    begin
      V := DeepCopy(AnchorValues[I]);
      Exit(True);
    end;
end;

{ a tag such as !!str sets the type; RawScalar is the text as written }
function TYamlParser.ApplyTag(const TagName: string;
  const V: TYamlValue; const RawScalar: string;
  IsScalar: Boolean): TYamlValue;
begin
  Result := V;
  if TagName = '' then
    Exit;
  { !!str 12 stays the text 12 }
  if TagName = '!!str' then
  begin
    if not IsScalar then
      raise EYamlError.Create('!!str applied to non-scalar');
    Exit(YText(RawScalar));
  end;
  if TagName = '!!null' then
    Exit(YNull);
  { the other types only look at the text again, so !!int "12" becomes a
    number }
  if TagName = '!!bool' then
  begin
    if V.Kind = ykBool then
      Exit;
    Exit(ResolvePlain(RawScalar));
  end;
  if TagName = '!!int' then
  begin
    if V.Kind = ykInt then
      Exit;
    Exit(ResolvePlain(RawScalar));
  end;
  if TagName = '!!float' then
  begin
    if V.Kind = ykFloat then
      Exit;
    Exit(ResolvePlain(RawScalar));
  end;
  { unknown/other tags (!!seq, !!map, custom): keep value }
end;

{ ---- flow parsing over a joined string ---- }

{ reads lists and mappings in brackets, like JSON; the owner knows the anchors
  }
type
  TFlowParser = class
  private
    S: string;
    P: Integer;
    Owner: TYamlParser;
    procedure SkipWsComments;
    function ParseFlowValue: TYamlValue;
    function ParseFlowPlain(IsKey: Boolean): TYamlValue;
    function ParseFlowQuoted(QuoteCh: Char): TYamlValue;
  public
    constructor Create(const AText: string;
      AOwner: TYamlParser);
    function Parse: TYamlValue;
  end;

constructor TFlowParser.Create(const AText: string;
  AOwner: TYamlParser);
begin
  inherited Create;
  S := AText;
  P := 1;
  Owner := AOwner;
end;

{ inside brackets line ends are only white space }
procedure TFlowParser.SkipWsComments;
begin
  while P <= Length(S) do
  begin
    if (S[P] = ' ') or (S[P] = #9) or (S[P] = #10) or
      (S[P] = #13) then
      Inc(P)
    else if S[P] = '#' then
    begin
      while (P <= Length(S)) and (S[P] <> #10) do
        Inc(P);
    end
    else
      Break;
  end;
end;

{ P is at the quote; it ends after the closing one }
function TFlowParser.ParseFlowQuoted(QuoteCh: Char): TYamlValue;
var
  StartPos, I: Integer;
  Inner: string;
begin
  StartPos := P + 1;
  I := StartPos;
  { single quotes: '' does not end the text }
  if QuoteCh = '''' then
  begin
    while I <= Length(S) do
    begin
      if S[I] = '''' then
      begin
        if (I < Length(S)) and (S[I + 1] = '''') then
        begin
          Inc(I, 2);
          Continue;
        end;
        Break;
      end;
      Inc(I);
    end;
    if I > Length(S) then
      raise EYamlError.Create('unexpected end of flow scalar');
    Inner := Copy(S, StartPos, I - StartPos);
    P := I + 1;
    Exit(YText(Owner.DecodeSingleQuoted(Inner)));
  end;
  { double quotes: a backslash protects the next character }
  while I <= Length(S) do
  begin
    if S[I] = '\' then
    begin
      Inc(I, 2);
      Continue;
    end;
    if S[I] = '"' then
      Break;
    Inc(I);
  end;
  if I > Length(S) then
    raise EYamlError.Create('unexpected end of flow scalar');
  Inner := Copy(S, StartPos, I - StartPos);
  P := I + 1;
  Result := YText(Owner.DecodeDoubleQuoted(Inner));
end;

{ a value without quotes, up to a character that has a meaning in brackets }
function TFlowParser.ParseFlowPlain(IsKey: Boolean): TYamlValue;
var
  StartPos: Integer;
  Raw: string;
begin
  StartPos := P;
  while P <= Length(S) do
  begin
    if (S[P] = ',') or (S[P] = ']') or (S[P] = '}') then
      Break;
    if (S[P] = ':') and IsKey then
      Break;
    { a colon ends it only when a separator follows, so a time or an address
      is fine }
    if (S[P] = ':') and (P < Length(S)) and
      ((S[P + 1] = ' ') or (S[P + 1] = ',') or
       (S[P + 1] = '}') or (S[P + 1] = ']') or
       (S[P + 1] = #10)) then
      Break;
    if (S[P] = '[') or (S[P] = '{') then
      Break;
    Inc(P);
  end;
  { it may go over several lines }
  Raw := TrimWS2(Owner.FoldPlainText(Copy(S, StartPos, P - StartPos)));
  Result := ResolvePlain(Raw);
end;

function TFlowParser.ParseFlowValue: TYamlValue;
var
  AnchorName, TagName, TokEnd, AName: string;
  Anchored: Boolean;
  TmpPos, AEnd: Integer;
  KeyV, ValV: TYamlValue;
begin
  SkipWsComments;
  AnchorName := '';
  TagName := '';
  Anchored := False;
  { anchors and tags before the value, in any order }
  while (P <= Length(S)) and
    ((S[P] = '&') or (S[P] = '!')) do
  begin
    TokEnd := '';
    { the name reaches to white space or a separator }
    TmpPos := P;
    while (TmpPos <= Length(S)) and
      (S[TmpPos] <> ' ') and (S[TmpPos] <> #9) and
      (S[TmpPos] <> #10) and (S[TmpPos] <> ',') and
      (S[TmpPos] <> ']') and (S[TmpPos] <> '}') do
      Inc(TmpPos);
    if S[P] = '&' then
      AnchorName := Copy(S, P + 1, TmpPos - P - 1)
    else
      TagName := Copy(S, P, TmpPos - P);
    P := TmpPos;
    SkipWsComments;
    Anchored := True;
  end;
  { no effect; it only keeps the compiler from noting an unused value }
  Anchored := Anchored;
  { an alias: a copy of the value of that anchor }
  if (P <= Length(S)) and (S[P] = '*') then
  begin
    AEnd := P + 1;
    while (AEnd <= Length(S)) and
      (S[AEnd] <> ' ') and (S[AEnd] <> ',') and
      (S[AEnd] <> ']') and (S[AEnd] <> '}') and
      (S[AEnd] <> #10) do
      Inc(AEnd);
    AName := Copy(S, P + 1, AEnd - P - 1);
    P := AEnd;
    if not Owner.LookupAnchor(AName, Result) then
      raise EYamlError.Create(SysUtils.Format(
        'found undefined alias %s', [AName]));
    Exit;
  end;
  if P > Length(S) then
    raise EYamlError.Create('unexpected end of flow sequence');
  { a list }
  if S[P] = '[' then
  begin
    Inc(P);
    Result := YSeqEmpty;
    SkipWsComments;
    if (P <= Length(S)) and (S[P] = ']') then
    begin
      Inc(P);
      Exit;
    end;
    while True do
    begin
      { the empty brackets () make this a call of the function itself, not its
        result }
      YSeqAppend(Result, ParseFlowValue());
      SkipWsComments;
      if P > Length(S) then
        raise EYamlError.Create(
          'unexpected end of flow sequence');
      if S[P] = ',' then
      begin
        Inc(P);
        SkipWsComments;
        { a comma before the closing bracket is allowed }
        if (P <= Length(S)) and (S[P] = ']') then
        begin
          Inc(P);
          Break;
        end;
        Continue;
      end;
      if S[P] = ']' then
      begin
        Inc(P);
        Break;
      end;
      raise EYamlError.Create(
        'while parsing a flow sequence: expected '','' or '']''');
    end;
    if AnchorName <> '' then
      Owner.StoreAnchor(AnchorName, Result);
    Exit;
  end;
  { a mapping }
  if S[P] = '{' then
  begin
    Inc(P);
    Result := YMapEmpty;
    SkipWsComments;
    if (P <= Length(S)) and (S[P] = '}') then
    begin
      Inc(P);
      Exit;
    end;
    while True do
    begin
      SkipWsComments;
      KeyV := ParseFlowValue();
      SkipWsComments;
      { a key without a colon has the value null }
      if (P <= Length(S)) and (S[P] = ':') then
      begin
        Inc(P);
        SkipWsComments;
        { the same for a colon without a value }
        if (P <= Length(S)) and
          ((S[P] = ',') or (S[P] = '}')) then
          ValV := YNull
        else
          ValV := ParseFlowValue();
      end
      else
        ValV := YNull;
      { a key that comes twice keeps the last value }
      YMapSet(Result, KeyV, ValV);
      SkipWsComments;
      if P > Length(S) then
        raise EYamlError.Create(
          'unexpected end of flow mapping');
      if S[P] = ',' then
      begin
        Inc(P);
        SkipWsComments;
        if (P <= Length(S)) and (S[P] = '}') then
        begin
          Inc(P);
          Break;
        end;
        Continue;
      end;
      if S[P] = '}' then
      begin
        Inc(P);
        Break;
      end;
      raise EYamlError.Create(
        'while parsing a flow mapping: expected '','' or ''}''');
    end;
    if AnchorName <> '' then
      Owner.StoreAnchor(AnchorName, Result);
    Exit;
  end;
  if (S[P] = '"') or (S[P] = '''') then
  begin
    Result := ParseFlowQuoted(S[P]);
    if AnchorName <> '' then
      Owner.StoreAnchor(AnchorName, Result);
    Exit;
  end;
  { a value without quotes }
  Result := ParseFlowPlain(False);
  if AnchorName <> '' then
    Owner.StoreAnchor(AnchorName, Result);
  Result := Owner.ApplyTag(TagName, Result, '', False);
end;

function TFlowParser.Parse: TYamlValue;
begin
  Result := ParseFlowValue();
end;

{ ---- block scalar parsing ---- }

{ text after | (line ends stay) or > (lines are joined) }
function TYamlParser.ParseBlockScalar(const Header: string;
  ParentIndent: Integer): TYamlValue;
var
  Style, Chomping: Char;
  ExplicitIndent, BlockIndent, I, FirstNonBlank: Integer;
  ContentLines: TStringArray;
  LineText: string;
  Folded, Core: string;
  TrailingBlanks, Scan, BRun, LastContent: Integer;
  CoreStripped: string;
  PrevMore: Boolean;
begin
  Style := Header[1];
  { the sign after it: - drops the line ends at the end, + keeps all, without
    one a single line end stays }
  Chomping := #0;
  ExplicitIndent := -1;
  { sign and indent can come in any order }
  for I := 2 to Length(Header) do
  begin
    if Header[I] = '+' then
      Chomping := '+'
    else if Header[I] = '-' then
      Chomping := '-'
    else if (Header[I] >= '1') and (Header[I] <= '9') then
      ExplicitIndent := Ord(Header[I]) - Ord('0');
  end;
  { find the first line with text: its indent is the indent of the block }
  ContentLines := nil;
  FirstNonBlank := -1;
  Scan := Idx;
  while Scan <= High(Lines) do
  begin
    if (not IsBlankLine(Lines[Scan])) and
      (IndentOf(Lines[Scan]) > ParentIndent) then
    begin
      FirstNonBlank := Scan;
      Break;
    end;
    { text further left is outside the block }
    if (not IsBlankLine(Lines[Scan])) then
      Break;
    Inc(Scan);
  end;
  { the indent was written, needed when the text itself starts with spaces }
  if ExplicitIndent > 0 then
  begin
    if ParentIndent < 0 then
      BlockIndent := ExplicitIndent - 1
    else
      BlockIndent := ParentIndent + ExplicitIndent;
  end
  else if FirstNonBlank >= 0 then
    BlockIndent := IndentOf(Lines[FirstNonBlank])
  else
    BlockIndent := ParentIndent + 1;
  { collect the lines without that indent }
  while Idx <= High(Lines) do
  begin
    LineText := Lines[Idx];
    { a blank line has no indent, but it belongs to the block }
    if IsBlankLine(LineText) then
    begin
      SetLength(ContentLines, Length(ContentLines) + 1);
      ContentLines[High(ContentLines)] := '';
      Inc(Idx);
      Continue;
    end;
    { the end of the block }
    if IndentOf(LineText) < BlockIndent then
      Break;
    SetLength(ContentLines, Length(ContentLines) + 1);
    { indent beyond that of the block is part of the text }
    ContentLines[High(ContentLines)] :=
      Copy(LineText, BlockIndent + 1,
        Length(LineText) - BlockIndent);
    Inc(Idx);
  end;
  { trailing blank lines count for keep/clip handling }
  TrailingBlanks := 0;
  I := High(ContentLines);
  while (I >= 0) and (ContentLines[I] = '') do
  begin
    Inc(TrailingBlanks);
    Dec(I);
  end;
  { | keeps the text as it is }
  if Style = '|' then
  begin
    Core := '';
    for I := 0 to High(ContentLines) do
    begin
      if I > 0 then
        Core := Core + #10;
      Core := Core + ContentLines[I];
    end;
    { the end of the last line }
    if Length(ContentLines) > 0 then
      Core := Core + #10;
    { remove trailing blank lines from core for chomping math }
    { without effect: the loop ends at once; the line ends are cut below }
    while (Length(Core) > 0) and
      (Copy(Core, Length(Core) - TrailingBlanks, TrailingBlanks) =
       StringOfChar(#10, TrailingBlanks)) and
      (TrailingBlanks > 0) do
      Break;
  end
  else
  { > folds: a line end becomes a space }
  begin
    Core := '';
    PrevMore := False;
    { the blank lines at the end are added by the rule for the end }
    LastContent := High(ContentLines) - TrailingBlanks;
    I := 0;
    while I <= LastContent do
    begin
      { blank lines inside: each one is a line end }
      if ContentLines[I] = '' then
      begin
        BRun := 0;
        while (I <= LastContent) and
          (ContentLines[I] = '') do
        begin
          Inc(BRun);
          Inc(I);
        end;
        Core := Core + StringOfChar(#10, BRun);
        PrevMore := False;
        Continue;
      end;
      if (Core <> '') and (Core[Length(Core)] <> #10) then
      begin
        { lines with more indent, such as code, keep their line ends }
        if PrevMore or
          ((Length(ContentLines[I]) > 0) and
           (ContentLines[I][1] = ' ')) then
          Core := Core + #10
        else
          Core := Core + ' ';
      end;
      PrevMore := (Length(ContentLines[I]) > 0) and
        (ContentLines[I][1] = ' ');
      Core := Core + ContentLines[I];
      Inc(I);
    end;
    { the line end that chomping keeps or drops }
    if Length(ContentLines) > 0 then
      Core := Core + #10;
  end;
  { apply chomping: count trailing newlines in Core }
  { the text without any line end at the end }
  CoreStripped := Core;
  while (Length(CoreStripped) > 0) and
    (CoreStripped[Length(CoreStripped)] = #10) do
    Delete(CoreStripped, Length(CoreStripped), 1);
  if Length(ContentLines) = 0 then
    Result := YText('')
  else if Chomping = '-' then
    Result := YText(CoreStripped)
  else if Chomping = '+' then
    Result := YText(Core)
  else
  begin
    if CoreStripped = '' then
      Result := YText(#10)
    else
      Result := YText(CoreStripped + #10);
  end;
end;

{ ---- node parsing ---- }

{ a text in quotes that starts in this line and can go over several }
function TYamlParser.ParseQuotedBlock(const FirstText: string;
  QuoteCh: Char; ParentIndent: Integer): TYamlValue;
var
  Inner, RawLine: string;
  I, ClosePos: Integer;
  Done: Boolean;
begin
  { without the opening quote }
  Inner := Copy(FirstText, 2, Length(FirstText) - 1);
  Done := False;
  { I keeps its place when a line is added, so nothing is looked at twice }
  I := 1;
  while not Done do
  begin
    { two single quotes in a row do not end the text }
    if QuoteCh = '''' then
    begin
      while I <= Length(Inner) do
      begin
        if Inner[I] = '''' then
        begin
          if (I < Length(Inner)) and
            (Inner[I + 1] = '''') then
          begin
            Inc(I, 2);
            Continue;
          end;
          Done := True;
          Break;
        end;
        Inc(I);
      end;
    end
    else
    begin
      while I <= Length(Inner) do
      begin
        { the character after a backslash does not end the text }
        if Inner[I] = '\' then
        begin
          Inc(I, 2);
          Continue;
        end;
        if Inner[I] = '"' then
        begin
          Done := True;
          Break;
        end;
        Inc(I);
      end;
    end;
    if Done then
      Break;
    { no lines left and the quote is still open }
    if Idx > High(Lines) then
      raise EYamlError.Create(
        'found unexpected end of stream');
    RawLine := Lines[Idx];
    Inc(Idx);
    Inner := Inner + #10 + RawLine;
  end;
  { up to the closing quote; what comes after it is not looked at }
  Inner := Copy(Inner, 1, I - 1);
  if QuoteCh = '''' then
    Result := YText(DecodeSingleQuoted(Inner))
  else
    Result := YText(DecodeDoubleQuoted(Inner));
end;

{ a list or mapping in brackets can go over several lines: join lines until
  the brackets are balanced }
function TYamlParser.ParseFlowText(const Text: string;
  ParentIndent: Integer): TYamlValue;
var
  Joined: string;
  Depth, I: Integer;
  Q: Char;
  FP: TFlowParser;
begin
  Joined := Text;
  Depth := 0;
  Q := #0;
  { no effect; it only keeps the compiler from noting an unused parameter }
  ParentIndent := ParentIndent;
  I := 1;
  while I <= Length(Joined) do
  begin
    { brackets inside quotes do not count }
    if Q <> #0 then
    begin
      if Joined[I] = Q then
        Q := #0;
    end
    else if (Joined[I] = '"') or (Joined[I] = '''') then
      Q := Joined[I]
    else if (Joined[I] = '[') or (Joined[I] = '{') then
      Inc(Depth)
    else if (Joined[I] = ']') or (Joined[I] = '}') then
      Dec(Depth);
    Inc(I);
  end;
  { not closed yet: take the next line and count again }
  while (Depth > 0) and (Idx <= High(Lines)) do
  begin
    Joined := Joined + #10 + Lines[Idx];
    Inc(Idx);
    Depth := 0;
    Q := #0;
    I := 1;
    while I <= Length(Joined) do
    begin
      if Q <> #0 then
      begin
        if Joined[I] = Q then
          Q := #0;
      end
      else if (Joined[I] = '"') or (Joined[I] = '''') then
        Q := Joined[I]
      else if (Joined[I] = '[') or (Joined[I] = '{') then
        Inc(Depth)
      else if (Joined[I] = ']') or (Joined[I] = '}') then
        Dec(Depth);
      Inc(I);
    end;
  end;
  { the end of the text came first }
  if Depth > 0 then
    raise EYamlError.Create('unexpected end of flow sequence');
  FP := TFlowParser.Create(Joined, Self);
  try
    Result := FP.Parse;
  finally
    FP.Free;
  end;
end;

{ the value after the colon of a key; the key is at column MapIndent }
function TYamlParser.ParseValueRest(const Rest: string;
  MapIndent, Col: Integer): TYamlValue;
var
  T: string;
  SigIdx, Ind: Integer;
  IsEnd: Boolean;
  Content: string;
begin
  { look without the comment whether anything is on this line }
  T := StripInlineComment(Rest);
  T := TrimWS2(T);
  { nothing: the value is on the next lines }
  if T = '' then
  begin
    SigIdx := PeekSignificant;
    if SigIdx < 0 then
      Exit(YNull);
    if IsDocMarker(Lines[SigIdx], IsEnd) then
      Exit(YNull);
    Ind := IndentOf(Lines[SigIdx]);
    { further right: a block of its own }
    if Ind > MapIndent then
      Exit(ParseBlockNode(MapIndent + 1, MapIndent));
    { YAML allows the dashes of a list at the column of the key }
    if (Ind = MapIndent) then
    begin
      { indentless sequence as mapping value }
      Content := Copy(Lines[SigIdx], Ind + 1,
        Length(Lines[SigIdx]) - Ind);
      if (Content = '-') or (Copy(Content, 1, 2) = '- ') then
        Exit(ParseSequence(MapIndent, '', False));
    end;
    { otherwise the key has no value }
    Exit(YNull);
  end;
  Result := ParseNodeFromFirstLine(Rest, Col, MapIndent);
end;

{ a node whose text starts on this line, at column Col }
function TYamlParser.ParseNodeFromFirstLine(const Text: string;
  Col, ParentIndent: Integer): TYamlValue;
var
  R, AnchorName, TagName, Tok: string;
  AnchorPos: Integer;
  IsScalarRaw: string;
  FirstCh: Char;
  SigIdx, ColonPos, PendingBlanks, NextIdx, NextInd, Colon2: Integer;
  SI, Blanks: Integer;
  Segments: TStringArray;
  Folded, NextContent, NextTrim, SegText: string;
  IsEnd2: Boolean;
begin
  R := TrimLeftWS2(Text);
  AnchorName := '';
  TagName := '';
  { anchors and tags in front, in any order }
  while (Length(R) > 0) and
    ((R[1] = '&') or (R[1] = '!')) do
  begin
    { one of them reaches to the next white space }
    AnchorPos := 1;
    while (AnchorPos <= Length(R)) and
      (R[AnchorPos] <> ' ') and (R[AnchorPos] <> #9) do
      Inc(AnchorPos);
    Tok := Copy(R, 1, AnchorPos - 1);
    if R[1] = '&' then
      AnchorName := Copy(Tok, 2, Length(Tok) - 1)
    else
      TagName := Tok;
    R := TrimLeftWS2(Copy(R, AnchorPos,
      Length(R) - AnchorPos + 1));
  end;
  { an alias stands for the value of its anchor }
  if (Length(R) > 0) and (R[1] = '*') then
  begin
    AnchorPos := 2;
    while (AnchorPos <= Length(R)) and
      (R[AnchorPos] <> ' ') and (R[AnchorPos] <> #9) and
      (R[AnchorPos] <> ',') and (R[AnchorPos] <> ']') and
      (R[AnchorPos] <> '}') do
      Inc(AnchorPos);
    Tok := Copy(R, 2, AnchorPos - 2);
    if not LookupAnchor(Tok, Result) then
      raise EYamlError.Create(SysUtils.Format(
        'found undefined alias %s', [Tok]));
    Exit;
  end;
  if TrimWS2(StripInlineComment(R)) = '' then
  begin
    { anchored/tagged block on following lines }
    SigIdx := PeekSignificant;
    { the value must be further right than the parent }
    if (SigIdx >= 0) and
      (IndentOf(Lines[SigIdx]) > ParentIndent) then
      Result := ParseBlockNode(ParentIndent + 1, ParentIndent)
    else
      Result := YNull;
    Result := ApplyTag(TagName, Result, '', False);
    if AnchorName <> '' then
      StoreAnchor(AnchorName, Result);
    Exit;
  end;
  FirstCh := R[1];
  { a block of text; its own lines follow }
  if (FirstCh = '|') or (FirstCh = '>') then
  begin
    Result := ParseBlockScalar(R, ParentIndent);
    Result := ApplyTag(TagName, Result, Result.S, True);
    if AnchorName <> '' then
      StoreAnchor(AnchorName, Result);
    Exit;
  end;
  { a list or mapping in brackets }
  if (FirstCh = '[') or (FirstCh = '{') then
  begin
    Result := ParseFlowText(R, ParentIndent);
    Result := ApplyTag(TagName, Result, '', False);
    if AnchorName <> '' then
      StoreAnchor(AnchorName, Result);
    Exit;
  end;
  { text in quotes stays text, whatever it looks like }
  if (FirstCh = '''') or (FirstCh = '"') then
  begin
    Result := ParseQuotedBlock(R, FirstCh, ParentIndent);
    if AnchorName <> '' then
      StoreAnchor(AnchorName, Result);
    Result := ApplyTag(TagName, Result, Result.S, True);
    Exit;
  end;
  { sequence starting on this line }
  if (R = '-') or (Copy(R, 1, 2) = '- ') then
  begin
    Result := ParseSequence(Col, R, True);
    if AnchorName <> '' then
      StoreAnchor(AnchorName, Result);
    Exit;
  end;
  { mapping starting on this line }
  { the text holds a key and a colon }
  if FindMappingColon(R, ColonPos) then
  begin
    Result := ParseMapping(Col, R, True);
    if AnchorName <> '' then
      StoreAnchor(AnchorName, Result);
    Exit;
  end;
  { plain scalar, possibly multi-line }
  IsScalarRaw := TrimWS2(StripInlineComment(R));
  Segments := nil;
  SetLength(Segments, 1);
  Segments[0] := IsScalarRaw;
  PendingBlanks := 0;
  { further lines that are indented more continue the text }
  while True do
  begin
    { peek through blank/comment lines counting blanks }
    NextIdx := Idx;
    PendingBlanks := 0;
    while NextIdx <= High(Lines) do
    begin
      if IsBlankLine(Lines[NextIdx]) or
        IsCommentLine(Lines[NextIdx]) then
      begin
        if IsBlankLine(Lines[NextIdx]) then
          Inc(PendingBlanks);
        Inc(NextIdx);
        Continue;
      end;
      Break;
    end;
    if NextIdx > High(Lines) then
      Break;
    if IsDocMarker(Lines[NextIdx], IsEnd2) then
      Break;
    NextInd := IndentOf(Lines[NextIdx]);
    { a line at the level of the parent does not belong to it }
    if NextInd <= ParentIndent then
      Break;
    NextContent := Copy(Lines[NextIdx], NextInd + 1,
      Length(Lines[NextIdx]) - NextInd);
    { a key inside a running text is an error, as in PyYAML }
    if FindMappingColon(NextContent, Colon2) then
      raise EYamlError.Create(
        'mapping values are not allowed here');
    NextTrim := TrimWS2(StripInlineComment(NextContent));
    SetLength(Segments, Length(Segments) + 1);
    { the line ends in front stand for the blank lines before this part }
    Segments[High(Segments)] := StringOfChar(#10, PendingBlanks) +
      NextTrim;
    Idx := NextIdx + 1;
  end;
  { join the parts: a space for a line end, or one line end for each blank
    line }
  Folded := Segments[0];
  for SI := 1 to High(Segments) do
  begin
    SegText := Segments[SI];
    { take the blank lines from the front of the part }
    Blanks := 0;
    while (Length(SegText) > 0) and (SegText[1] = #10) do
    begin
      Inc(Blanks);
      Delete(SegText, 1, 1);
    end;
    if Blanks = 0 then
      Folded := Folded + ' ' + SegText
    else
      Folded := Folded + StringOfChar(#10, Blanks) + SegText;
  end;
  { the type is decided on the whole text }
  IsScalarRaw := Folded;
  Result := ResolvePlain(IsScalarRaw);
  if TagName <> '' then
    Result := ApplyTag(TagName, Result, IsScalarRaw, True);
  if AnchorName <> '' then
    StoreAnchor(AnchorName, Result);
end;

{ the items of a list; all dashes are at column DashIndent; with HasFirst the
  first item is the text FirstText, which was already read }
function TYamlParser.ParseSequence(DashIndent: Integer;
  const FirstText: string; HasFirst: Boolean): TYamlValue;
var
  FirstUsed: Boolean;
  SigIdx, Ind, ItemCol, SP, NSig, ColonPos: Integer;
  LineText, Content, ItemText: string;
  Item: TYamlValue;
  IsEnd: Boolean;
  FirstCh2: Char;
begin
  Result := YSeqEmpty;
  FirstUsed := False;
  while True do
  begin
    if HasFirst and not FirstUsed then
    begin
      Content := FirstText;
      FirstUsed := True;
    end
    else
    begin
      SigIdx := PeekSignificant;
      if SigIdx < 0 then
        Break;
      LineText := Lines[SigIdx];
      CheckTabIndent(LineText);
      Ind := IndentOf(LineText);
      { another indent: the list ends }
      if Ind <> DashIndent then
        Break;
      Content := Copy(LineText, DashIndent + 1,
        Length(LineText) - DashIndent);
      { no dash: the list ends, too }
      if not ((Content = '-') or
        (Copy(Content, 1, 2) = '- ')) then
        Break;
      Idx := SigIdx + 1;
    end;
    { item text after '-' }
    { the column where the text of the item starts, because a mapping in it
      goes on there }
    ItemCol := DashIndent + 1;
    if Length(Content) >= 2 then
    begin
      SP := 2;
      while (SP <= Length(Content)) and
        (Content[SP] = ' ') do
        Inc(SP);
      ItemCol := DashIndent + SP - 1;
    end;
    if Length(Content) > 1 then
      ItemText := Copy(Content, 2, Length(Content) - 1)
    else
      ItemText := '';
    ItemText := TrimLeftWS2(ItemText);
    { a dash alone: the item is on the next lines }
    if TrimWS2(StripInlineComment(ItemText)) = '' then
    begin
      NSig := PeekSignificant;
      if (NSig >= 0) and
        (IndentOf(Lines[NSig]) > DashIndent) then
        Item := ParseBlockNode(DashIndent + 1, DashIndent)
      else
        Item := YNull;
    end
    { - - a: a list inside the list on the same line }
    else if (ItemText = '-') or
      (Copy(ItemText, 1, 2) = '- ') then
      Item := ParseSequence(ItemCol, ItemText, True)
    else
    begin
      { a mapping that starts after the dash; brackets and quotes are read as
        one value first }
      FirstCh2 := ItemText[1];
      if (FirstCh2 <> '[') and (FirstCh2 <> '{') and
        (FirstCh2 <> '"') and (FirstCh2 <> '''') and
        FindMappingColon(ItemText, ColonPos) then
        Item := ParseMapping(ItemCol, ItemText, True)
      else
        Item := ParseNodeFromFirstLine(ItemText, ItemCol,
          DashIndent);
    end;
    YSeqAppend(Result, Item);
  end;
end;

{ the entries of a mapping; all keys are at column MapIndent }
function TYamlParser.ParseMapping(MapIndent: Integer;
  const FirstText: string; HasFirst: Boolean): TYamlValue;
var
  EntryKeys, EntryVals: TYamlArray;
  FirstUsed: Boolean;
  SigIdx, Ind, ColonPos, RestCol, K, I, M, R, S2, Ind2: Integer;
  EntryText, KeyTextRaw, Rest, Content, NextContent: string;
  Key, Val, SrcVal: TYamlValue;
  ExplicitKey: Boolean;

  { whether a key was written here itself; those win over merged ones }
  function KeyExistsExplicit(const KK: TYamlValue): Boolean;
  var
    I: Integer;
  begin
    Result := False;
    for I := 0 to High(EntryKeys) do
      { the merge sign is no key }
      if not ((EntryKeys[I].Kind = ykText) and
        (EntryKeys[I].S = '<<')) and
        YamlEqual(EntryKeys[I], KK) then
        Exit(True);
  end;

  { take the entries of another mapping that are not written here }
  procedure AddMerged(const Src: TYamlValue);
  var
    I: Integer;
  begin
    if Src.Kind <> ykMap then
      raise EYamlError.Create(
        'expected a mapping for merging, but found a non-mapping');
    for I := 0 to High(Src.Keys) do
      if not KeyExistsExplicit(Src.Keys[I]) then
        YMapSet(Result, Src.Keys[I], Src.Items[I]);
  end;

begin
  EntryKeys := nil;
  EntryVals := nil;
  FirstUsed := False;
  Result := YMapEmpty;
  while True do
  begin
    ExplicitKey := False;
    KeyTextRaw := '';
    Rest := '';
    { the first entry was already read by the caller }
    if HasFirst and not FirstUsed then
    begin
      EntryText := FirstText;
      FirstUsed := True;
    end
    else
    begin
      SigIdx := PeekSignificant;
      if SigIdx < 0 then
        Break;
      CheckTabIndent(Lines[SigIdx]);
      Ind := IndentOf(Lines[SigIdx]);
      { further left: the mapping ends }
      if Ind < MapIndent then
        Break;
      { further right without a reason is an error }
      if Ind > MapIndent then
        raise EYamlError.Create(
          'mapping values are not allowed here');
      Content := Copy(Lines[SigIdx], MapIndent + 1,
        Length(Lines[SigIdx]) - MapIndent);
      { neither a colon nor the ? of a long key }
      if not FindMappingColon(Content, ColonPos) and
        (Copy(Content, 1, 2) <> '? ') and (Content <> '?') then
        raise EYamlError.Create(
          'could not find expected '':''');
      EntryText := Content;
      Idx := SigIdx + 1;
    end;
    { ? key, with the value on a line of its own that starts with a colon }
    if (EntryText = '?') or (Copy(EntryText, 1, 2) = '? ') then
    begin
      ExplicitKey := True;
      KeyTextRaw := TrimWS2(Copy(EntryText, 3,
        Length(EntryText) - 2));
      Key := ParseKeyToken(KeyTextRaw);
      Rest := '';
      RestCol := MapIndent;
    end
    else
    begin
      if not FindMappingColon(EntryText, ColonPos) then
        raise EYamlError.Create(
          'could not find expected '':''');
      KeyTextRaw := TrimWS2(Copy(EntryText, 1, ColonPos - 1));
      Key := ParseKeyToken(KeyTextRaw);
      Rest := Copy(EntryText, ColonPos + 1,
        Length(EntryText) - ColonPos);
      RestCol := MapIndent + ColonPos;
      { the column where the value starts }
      R := 0;
      while (R < Length(Rest)) and (Rest[R + 1] = ' ') do
        Inc(R);
      RestCol := RestCol + R;
    end;
    if ExplicitKey then
    begin
      { optional ': value' line at same indent }
      { look for the line with the value; without one it is null }
      S2 := PeekSignificant;
      Val := YNull;
      if S2 >= 0 then
      begin
        Ind2 := IndentOf(Lines[S2]);
        if Ind2 = MapIndent then
        begin
          NextContent := Copy(Lines[S2], Ind2 + 1,
            Length(Lines[S2]) - Ind2);
          if (Length(NextContent) >= 1) and
            (NextContent[1] = ':') then
          begin
            Idx := S2 + 1;
            Rest := Copy(NextContent, 2,
              Length(NextContent) - 1);
            Val := ParseValueRest(Rest, MapIndent, MapIndent + 1);
          end;
        end;
      end;
    end
    else
      Val := ParseValueRest(Rest, MapIndent, RestCol);
    SetLength(EntryKeys, Length(EntryKeys) + 1);
    SetLength(EntryVals, Length(EntryVals) + 1);
    EntryKeys[High(EntryKeys)] := Key;
    EntryVals[High(EntryVals)] := Val;
    K := 0;
    { no effect }
    K := K;
  end;
  { build result with merge-key expansion }
  { << takes the entries of other mappings over }
  Result := YMapEmpty;
  for I := 0 to High(EntryKeys) do
  begin
    if (EntryKeys[I].Kind = ykText) and
      (EntryKeys[I].S = '<<') then
    begin
      SrcVal := EntryVals[I];
      if SrcVal.Kind = ykMap then
        AddMerged(SrcVal)
      { several mappings: for a key in more than one of them the last wins
        here }
      else if SrcVal.Kind = ykSeq then
      begin
        for M := 0 to High(SrcVal.Items) do
          AddMerged(SrcVal.Items[M]);
      end
      else
        raise EYamlError.Create(
          'expected a mapping for merging, but found a non-mapping');
    end
    else
      { the entries written here }
      YMapSet(Result, EntryKeys[I], EntryVals[I]);
  end;
end;

{ a key can be in quotes or brackets, otherwise it has a type like any value }
function TYamlParser.ParseKeyToken(const S: string): TYamlValue;
var
  FP: TFlowParser;
begin
  if (Length(S) > 0) and
    ((S[1] = '[') or (S[1] = '{') or (S[1] = '"') or
     (S[1] = '''')) then
  begin
    FP := TFlowParser.Create(S, Self);
    try
      Result := FP.Parse;
    finally
      FP.Free;
    end;
  end
  else
    Result := ResolvePlain(TrimWS2(S));
end;

{ a node that starts on the next line that matters }
function TYamlParser.ParseBlockNode(MinIndent,
  ParentIndent: Integer): TYamlValue;
var
  SigIdx, Ind: Integer;
  LineText, Content: string;
  ColonPos: Integer;
begin
  { text after --- counts as the first line }
  if HasDocFirst then
  begin
    HasDocFirst := False;
    Result := ParseNodeFromFirstLine(DocFirstText, 0, -1);
    Exit;
  end;
  SigIdx := PeekSignificant;
  if SigIdx < 0 then
    Exit(YNull);
  LineText := Lines[SigIdx];
  CheckTabIndent(LineText);
  Ind := IndentOf(LineText);
  { further left than allowed: there is no value here }
  if Ind < MinIndent then
    Exit(YNull);
  Content := Copy(LineText, Ind + 1, Length(LineText) - Ind);
  if (Content = '-') or (Copy(Content, 1, 2) = '- ') then
  begin
    Idx := SigIdx + 1;
    { the dash is part of the text, so the list starts with it }
    Exit(ParseSequence(Ind, Content, True));
  end;
  { a key, or a ? for a long one }
  if FindMappingColon(Content, ColonPos) or
    (Copy(Content, 1, 2) = '? ') or (Content = '?') then
  begin
    Idx := SigIdx + 1;
    Exit(ParseMapping(Ind, Content, True));
  end;
  Idx := SigIdx + 1;
  Result := ParseNodeFromFirstLine(Content, Ind, ParentIndent);
end;

{ all documents of the text, one value for each }
function TYamlParser.ParseAllDocs: TYamlArray;
var
  IsEnd: Boolean;
  LineText, Rest: string;
  AfterDoc: Boolean;
begin
  Result := nil;
  AfterDoc := False;
  while True do
  begin
    SkipBlankComments;
    if Idx > High(Lines) then
      { the end was reached }
      Break;
    LineText := Lines[Idx];
    if IsDocMarker(LineText, IsEnd) then
    begin
      { ... ends a document; another one can follow without --- }
      if IsEnd then
      begin
        Inc(Idx);
        AfterDoc := False;
        Continue;
      end;
      Rest := '';
      { what comes after "--- " }
      if Length(LineText) > 3 then
        Rest := TrimLeftWS2(Copy(LineText, 5,
          Length(LineText) - 4));
      Inc(Idx);
      { anchors only count inside one document }
      AnchorNames := nil;
      AnchorValues := nil;
      if Rest <> '' then
      begin
        DocFirstText := Rest;
        HasDocFirst := True;
      end
      else
        HasDocFirst := False;
      { a document without content is null }
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := ParseBlockNode(0, -1);
      AfterDoc := True;
      Continue;
    end;
    { more text after a complete document needs a --- }
    if AfterDoc then
      raise EYamlError.Create(
        'did not find expected <document start>');
    AnchorNames := nil;
    AnchorValues := nil;
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := ParseBlockNode(0, -1);
    AfterDoc := True;
  end;
  { an empty text is one document with null }
  if Length(Result) = 0 then
  begin
    SetLength(Result, 1);
    Result[0] := YNull;
  end;
end;

{ the first document only }
function ParseYaml(const S: string): TYamlValue;
var
  ParserImpl: TYamlParser;
  Docs: TYamlArray;
begin
  ParserImpl := TYamlParser.Create(S);
  try
    Docs := ParserImpl.ParseAllDocs;
  finally
    ParserImpl.Free;
  end;
  if Length(Docs) = 0 then
    Result := YNull
  else
    Result := Docs[0];
end;

function ParseYamlAll(const S: string): TYamlArray;
var
  ParserImpl: TYamlParser;
begin
  ParserImpl := TYamlParser.Create(S);
  try
    Result := ParserImpl.ParseAllDocs;
  finally
    ParserImpl.Free;
  end;
end;

{ ---- emitter ---- }

{ words that would be read as null or as a boolean }
function IsYamlBoolNullWord(const S: string): Boolean;
var
  L: string;
begin
  L := LowerAsciiStr2(S);
  Result := (L = 'null') or (L = '~') or (L = '') or
    (L = 'true') or (L = 'false') or (L = 'yes') or
    (L = 'no') or (L = 'on') or (L = 'off');
end;

{ whether text must be written in quotes to be read back as the same text }
function NeedsSingleQuote(const S: string): Boolean;
var
  I: Integer;
  First: Char;
begin
  Result := False;
  if S = '' then
    Exit(True);
  { it looks like a number, a boolean or null }
  if ResolvePlain(S).Kind <> ykText then
    Exit(True);
  if (S = '---') or (S = '...') then
    Exit(True);
  First := S[1];
  { these characters start something else }
  if Pos(First, '!&*[]{},#|>@`"%') > 0 then
    Exit(True);
  if (First = '''') then
    Exit(True);
  { -, : and ? only have a meaning before white space }
  if ((First = '-') or (First = ':') or (First = '?')) and
    ((Length(S) = 1) or (S[2] = ' ') or (S[2] = #9)) then
    Exit(True);
  { spaces at the ends would be lost }
  if (First = ' ') or (S[Length(S)] = ' ') then
    Exit(True);
  { it would be read as a key }
  if Pos(': ', S) > 0 then
    Exit(True);
  { it would start a comment }
  if Pos(' #', S) > 0 then
    Exit(True);
  if S[Length(S)] = ':' then
    Exit(True);
  for I := 1 to Length(S) do
    if (Ord(S[I]) < 32) or (Ord(S[I]) = 127) then
      Exit(True);
end;

{ text with control characters can only be written between double quotes }
function DoubleQuoteYaml(const S: string): string;
var
  I, B: Integer;
begin
  Result := '"';
  for I := 1 to Length(S) do
  begin
    B := Ord(S[I]);
    case B of
      34: Result := Result + '\"';
      92: Result := Result + '\\';
      10: Result := Result + '\n';
      9: Result := Result + '\t';
      13: Result := Result + '\r';
      0: Result := Result + '\0';
    else
      if B < 32 then
        Result := Result + Format('\x%.2x', [B])
      else
        Result := Result + S[I];
    end;
  end;
  Result := Result + '"';
end;

{ between single quotes only the quote itself is doubled }
function SingleQuoteYaml(const S: string): string;
var
  I: Integer;
begin
  Result := '''';
  for I := 1 to Length(S) do
  begin
    if S[I] = '''' then
      Result := Result + ''''''
    else
      Result := Result + S[I];
  end;
  Result := Result + '''';
end;

function HasControlOrNewline(const S: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to Length(S) do
    if (Ord(S[I]) < 32) or (Ord(S[I]) = 127) then
      Exit(True);
end;

{ a value on one line }
function ScalarRepr(const V: TYamlValue): string;
begin
  case V.Kind of
    ykNull: Result := 'null';
    ykBool:
      if V.B then
        Result := 'true'
      else
        Result := 'false';
    ykInt: Result := IntToStr(V.I);
    ykFloat:
    begin
      { only a NaN differs from itself }
      if V.F <> V.F then
        Result := '.nan'
      { larger than the largest number: infinity }
      else if V.F > 1.7976931348623157e308 then
        Result := '.inf'
      else if V.F < -1.7976931348623157e308 then
        Result := '-.inf'
      else
        { the shortest digits that give the same number, as Python writes them
          }
        Result := Json.PythonFloatRepr(V.F);
    end;
    ykText:
    begin
      if HasControlOrNewline(V.S) then
        Result := DoubleQuoteYaml(V.S)
      else if NeedsSingleQuote(V.S) then
        Result := SingleQuoteYaml(V.S)
      else
        Result := V.S;
    end;
    { only empty lists and mappings come here }
    ykSeq: Result := '[]';
    ykMap: Result := '{}';
  else
    Result := '';
  end;
end;

{ whether the value fits behind the key or the dash }
function IsScalarOrEmpty(const V: TYamlValue): Boolean;
begin
  Result := not ((V.Kind = ykSeq) and (Length(V.Items) > 0)) and
    not ((V.Kind = ykMap) and (Length(V.Items) > 0));
end;

function PadStr(N: Integer): string;
begin
  Result := StringOfChar(' ', N);
end;

{ lists and mappings over several lines, without a line end at the end }
function EmitBlock(const V: TYamlValue; Indent: Integer): string;

  function EmitMap: string;
  var
    I: Integer;
    KeyStr: string;
    Val: TYamlValue;
  begin
    Result := '';
    for I := 0 to High(V.Items) do
    begin
      { a list or mapping as a key would need the ? form }
      if not IsScalarOrEmpty(V.Keys[I]) then
        raise EYamlError.Create(
          'complex keys are not supported');
      KeyStr := ScalarRepr(V.Keys[I]);
      Val := V.Items[I];
      { the line end goes between entries, not after the last }
      if I > 0 then
        Result := Result + #10;
      if IsScalarOrEmpty(Val) then
        Result := Result + PadStr(Indent) + KeyStr + ': ' +
          ScalarRepr(Val)
      { PyYAML puts the dashes at the column of the key }
      else if Val.Kind = ykSeq then
        Result := Result + PadStr(Indent) + KeyStr + ':' + #10 +
          EmitBlock(Val, Indent)
      else
        Result := Result + PadStr(Indent) + KeyStr + ':' + #10 +
          EmitBlock(Val, Indent + 2);
    end;
  end;

  function EmitSeq: string;
  var
    I: Integer;
    Val: TYamlValue;
    Sub: string;
  begin
    Result := '';
    for I := 0 to High(V.Items) do
    begin
      Val := V.Items[I];
      if I > 0 then
        Result := Result + #10;
      if IsScalarOrEmpty(Val) then
        Result := Result + PadStr(Indent) + '- ' +
          ScalarRepr(Val)
      else
      begin
        { write it with two more columns and put the dash into the first line
          }
        Sub := EmitBlock(Val, Indent + 2);
        Result := Result + PadStr(Indent) + '- ' +
          Copy(Sub, Indent + 3, Length(Sub) - Indent - 2);
      end;
    end;
  end;

begin
  if V.Kind = ykSeq then
  begin
    if Length(V.Items) = 0 then
      Exit(PadStr(Indent) + '[]');
    Result := EmitSeq;
  end
  else if V.Kind = ykMap then
  begin
    if Length(V.Items) = 0 then
      Exit(PadStr(Indent) + '{}');
    Result := EmitMap;
  end
  else
    Result := PadStr(Indent) + ScalarRepr(V);
end;

{ like yaml.dump with default_flow_style=False and sort_keys=False: the
  entries keep their order }
function DumpYaml(const V: TYamlValue): string;
begin
  if V.Kind = ykSeq then
  begin
    if Length(V.Items) = 0 then
      Exit('[]' + #10);
  end;
  if V.Kind = ykMap then
  begin
    if Length(V.Items) = 0 then
      Exit('{}' + #10);
  end;
  Result := EmitBlock(V, 0) + #10;
end;

{ --- stands between the documents, not before the first }
function DumpYamlAll(const Docs: TYamlArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Docs) do
  begin
    if I > 0 then
      Result := Result + '---' + #10;
    Result := Result + DumpYaml(Docs[I]);
  end;
end;


end.
