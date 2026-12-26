unit TomlLib;

{ TomlLib - Free Pascal port of Python's tomllib module (TOML 1.0 subset).

  Translated from CPython Lib/tomllib/_parser.py + _re.py (3.12 branch,
  SHA 40533a4). FPC adaptations (documented in NOTICE):
    - Values form a TTomlValue tree (tkString/tkInt/tkFloat/tkBool/
      tkDateTime/tkArray/tkTable) instead of Python objects.
    - Datetimes/dates/times are stored as tkDateTime with canonical
      text (date as-is; time as-is; datetime joined with 'T', offset
      preserved with 'Z' upper-cased) instead of datetime objects.
    - Integers are Int64 (out-of-range is an error here; CPython is
      arbitrary precision).
    - Errors raise ETomllibError with CPython-style messages and
      line/column suffixes where feasible; exact positions for every
      error path are approximated.

  Implemented: key/value pairs, dotted/quoted keys, [table] and
  [[array-of-tables]] headers with duplicate-definition checks,
  basic/literal single-line and multiline strings with escapes,
  integers (dec/hex/oct/bin, underscore rules), floats (fraction/
  exponent/inf/nan, underscores), booleans, dates/times/datetimes
  (validated), arrays (nested, comments, trailing commas), inline
  tables. See NOTICE.md for remaining gaps. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Math, PyTypes, DateTimeX;

type
  ETomllibError = class(EArgumentException);

  TTomlKind = (tkString, tkInt, tkFloat, tkBool, tkDateTime, tkArray, tkTable);

  TTomlValue = record
    Kind: TTomlKind;
    S: string;
    I: Int64;
    F: Double;
    B: Boolean;
    Items: array of TTomlValue;      { tkArray }
    Keys: TStringArray;              { tkTable }
    Vals: array of TTomlValue;       { tkTable }
    Explicit: Boolean;               { header-defined table }
    Frozen: Boolean;                 { inline/dotted-closed table }
    ExplicitNest: Boolean;           { header/AoT-declared or finalized dotted nest }
    DottedPending: Boolean;          { dotted nest in current section, not yet finalized }
  end;

function TomlLoads(const S: string): TTomlValue;
function TomlIsTable(const V: TTomlValue): Boolean;
function TomlFindKey(const V: TTomlValue; const Key: string): Integer;
function TomlGet(const V: TTomlValue; const Key: string;
  out Value: TTomlValue): Boolean;
function TomlKindName(Kind: TTomlKind): string;

{ Typed accessors for tkDateTime values (canonical text in S):
  TomlAsDateTime accepts date-only (midnight, naive) and datetime
  values; TomlAsDate only date-only; TomlAsTime only time-only.
  Fractional seconds beyond microseconds are truncated, as in
  CPython datetime parsing. }
function TomlAsDateTime(const V: TTomlValue; out DT: TDateTimeRec): Boolean;
function TomlAsDate(const V: TTomlValue; out D: TDateRec): Boolean;
function TomlAsTime(const V: TTomlValue; out T: TTimeRec): Boolean;

implementation

type
  TParser = class
  private
    FSrc: string;
    FPos: Integer;  { 1-based }
    { the document so far }
    FRoot: TTomlValue;
    { the path of the last header; keys are added below it }
    FHeader: TStringArray;
    { the characters }
    function AtEnd: Boolean;
    function Ch: Char;
    function ChAt(Offset: Integer): Char;
    function StartsWith(const Sub: string): Boolean;
    function Err(const Msg: string): ETomllibError;
    procedure SkipWs;
    procedure SkipWsNewlines;
    procedure SkipComment;
    { white space, line ends and comments, as allowed in arrays }
    procedure SkipArrayWs;
    { the parts of a document }
    function ParseKey: TStringArray;
    function ParseKeyPart: string;
    function ParseBasicEscaped(InMultiline: Boolean): string;
    function ParseOneLineBasic: string;
    function ParseLiteral: string;
    function ParseMultiline(Literal: Boolean): string;
    function ParseValue: TTomlValue;
    function ParseArray: TTomlValue;
    function ParseInlineTable: TTomlValue;
    function TryParseDateTime(out Value: TTomlValue): Boolean;
    function TryParseLocalTime(out Value: TTomlValue): Boolean;
    function TryParseNumber(out Value: TTomlValue): Boolean;
    function IsLeap(Year: Integer): Boolean;
    function DaysInMonth(Year, Month: Integer): Integer;
    { the rules for tables }
    procedure InsertKeyVal(TableIdxPath: TStringArray;
      const KeyPath: TStringArray; const Value: TTomlValue);
    procedure ApplyHeader(const Path: TStringArray; IsArray: Boolean);
    procedure EnsureHeader(var Tbl: TTomlValue; const Path: TStringArray;
      Depth: Integer; IsArray: Boolean);
    procedure KeyValueRule;
  public
    constructor Create(const S: string); reintroduce;
    function Execute: TTomlValue;
  end;

function TomlIsTable(const V: TTomlValue): Boolean;
begin
  Result := V.Kind = tkTable;
end;

function TomlKindName(Kind: TTomlKind): string;
begin
  case Kind of
    tkString: Result := 'string';
    tkInt: Result := 'int';
    tkFloat: Result := 'float';
    tkBool: Result := 'bool';
    tkDateTime: Result := 'datetime';
    tkArray: Result := 'array';
  else
    Result := 'table';
  end;
end;

function TomlFindKey(const V: TTomlValue; const Key: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  { only a table has keys }
  if V.Kind <> tkTable then
    Exit;
  { the keys are in the order of the document }
  for I := 0 to High(V.Keys) do
    if V.Keys[I] = Key then
    begin
      Result := I;
      Exit;
    end;
end;

function TomlGet(const V: TTomlValue; const Key: string;
  out Value: TTomlValue): Boolean;
var
  Idx: Integer;
begin
  { nothing found: an empty value }
  Idx := TomlFindKey(V, Key);
  if Idx < 0 then
  begin
    Value.Kind := tkString;
    Value.S := '';
    Value.I := 0;
    Value.F := 0;
    Value.B := False;
    Value.Items := nil;
    Value.Keys := nil;
    Value.Vals := nil;
    Value.Explicit := False;
    Value.Frozen := False;
    Result := False;
  end
  else
  begin
    Value := V.Vals[Idx];
    Result := True;
  end;
end;

{ a local time; more than 6 digits of the fraction are cut }
function TomlParseTimeText(const S: string; out T: TTimeRec): Boolean;
var
  DotPos, FracLen, Micro, I: Integer;
  FracPart: string;
begin
  Result := False;
  { hh:mm:ss is the least }
  if Length(S) < 8 then
    Exit;
  if (S[3] <> ':') or (S[6] <> ':') then
    Exit;
  try
    DotPos := Pos('.', S);
    FracPart := '';
    if DotPos > 0 then
      FracPart := Copy(S, DotPos + 1, Length(S));
    Micro := 0;
    FracLen := Length(FracPart);
    if FracLen > 6 then
      FracLen := 6;
    for I := 1 to FracLen do
      Micro := Micro * 10 + Ord(FracPart[I]) - Ord('0');
    { fewer than 6 digits: fill up to microseconds }
    for I := FracLen + 1 to 6 do
      Micro := Micro * 10;
    T := TimeCreate(
      StrToInt(Copy(S, 1, 2)),
      StrToInt(Copy(S, 4, 2)),
      StrToInt(Copy(S, 7, 2)), Micro);
    Result := True;
  { a digit that is wrong or a time that does not exist }
  except
    Result := False;
  end;
end;

function TomlAsDateTime(const V: TTomlValue; out DT: TDateTimeRec): Boolean;
var
  D: TDateRec;
begin
  Result := False;
  if V.Kind <> tkDateTime then
    Exit;
  { the text has been checked, but the years may still be out of range }
  try
    { a date alone means midnight }
    if Length(V.S) = 10 then
    begin
      D := DateFromIsoFormat(V.S);
      DT := DateTimeCreate(D.Year, D.Month, D.Day, 0, 0, 0, 0);
      Result := True;
    end
    { a time alone has no date }
    else if Pos('T', V.S) > 0 then
    begin
      DT := DateTimeFromIsoFormat(V.S);
      Result := True;
    end;
  except
    Result := False;
  end;
end;

function TomlAsDate(const V: TTomlValue; out D: TDateRec): Boolean;
begin
  Result := False;
  { the length tells a date from the other forms }
  if (V.Kind <> tkDateTime) or (Length(V.S) <> 10) then
    Exit;
  try
    D := DateFromIsoFormat(V.S);
    Result := True;
  except
    Result := False;
  end;
end;

function TomlAsTime(const V: TTomlValue; out T: TTimeRec): Boolean;
begin
  Result := False;
  if V.Kind <> tkDateTime then
    Exit;
  { with a T it is a date with a time }
  if Pos('T', V.S) > 0 then
    Exit;
  if Length(V.S) = 10 then
    Exit;
  Result := TomlParseTimeText(V.S, T);
end;

{ a value with all fields set, as a record has no default }
function NewTable: TTomlValue;
begin
  Result.Kind := tkTable;
  Result.S := '';
  Result.I := 0;
  Result.F := 0;
  Result.B := False;
  Result.Items := nil;
  Result.Keys := nil;
  Result.Vals := nil;
  Result.Explicit := False;
  Result.Frozen := False;
  Result.ExplicitNest := False;
  Result.DottedPending := False;
end;

function NewString(const S: string): TTomlValue;
begin
  Result := NewTable;
  Result.Kind := tkString;
  Result.S := S;
end;

{ ---- parser ---- }

constructor TParser.Create(const S: string);
begin
  inherited Create;
  { as Python does; the columns of errors count after this }
  FSrc := StringReplace(S, #13#10, #10, [rfReplaceAll]);
  FPos := 1;
  FRoot := NewTable;
  FHeader := nil;
end;

function TParser.AtEnd: Boolean;
begin
  Result := FPos > Length(FSrc);
end;

{ #0 at the end, so callers need not check }
function TParser.Ch: Char;
begin
  if AtEnd then
    Result := #0
  else
    Result := FSrc[FPos];
end;

{ looks ahead without moving }
function TParser.ChAt(Offset: Integer): Char;
begin
  if (FPos + Offset >= 1) and (FPos + Offset <= Length(FSrc)) then
    Result := FSrc[FPos + Offset]
  else
    Result := #0;
end;

function TParser.StartsWith(const Sub: string): Boolean;
begin
  Result := Copy(FSrc, FPos, Length(Sub)) = Sub;
end;

{ the error with its place; the caller raises it }
function TParser.Err(const Msg: string): ETomllibError;
var
  Line, Col, I: Integer;
begin
  if AtEnd then
  begin
    Result := ETomllibError.Create(Msg + ' (at end of document)');
    Exit;
  end;
  { counted only now, as errors are rare }
  Line := 1;
  Col := 1;
  for I := 1 to FPos - 1 do
  begin
    if FSrc[I] = #10 then
    begin
      Inc(Line);
      Col := 1;
    end
    else
      Inc(Col);
  end;
  { CPython column counts from last newline; our Col already 1-based-ish }
  Result := ETomllibError.CreateFmt('%s (at line %d, column %d)', [Msg, Line, Col]);
end;

procedure TParser.SkipWs;
begin
  while not AtEnd and (Ch in [' ', #9]) do
    Inc(FPos);
end;

procedure TParser.SkipComment;
begin
  if Ch <> '#' then
    Exit;
  while not AtEnd and (Ch <> #10) do
  begin
    { control characters are not allowed, except the tab }
    if ((Ord(Ch) < $20) and (Ch <> #9)) or (Ord(Ch) = $7F) then
      raise Err('Found invalid character in comment');
    Inc(FPos);
  end;
end;

procedure TParser.SkipArrayWs;
begin
  while not AtEnd do
  begin
    if Ch in [' ', #9, #10] then
      Inc(FPos)
    else if Ch = '#' then
      SkipComment
    else
      Break;
  end;
end;

procedure TParser.SkipWsNewlines;
begin
  SkipArrayWs;
end;

function IsBareKeyChar(C: Char): Boolean;
begin
  { the letters allowed in a key without quotes }
  Result := (C in ['A'..'Z', 'a'..'z', '0'..'9', '_', '-']);
end;

{ ---- table navigation helpers (operate on records by index paths) ---- }

{ the records are copied, so changes must be written back }
procedure TableSet(var_tbl: TTomlValue; Idx: Integer; const Value: TTomlValue);
begin
  var_tbl.Vals[Idx] := Value;
end;

function TableAdd(var var_tbl: TTomlValue; const Key: string;
  const Value: TTomlValue): Integer;
begin
  SetLength(var_tbl.Keys, Length(var_tbl.Keys) + 1);
  SetLength(var_tbl.Vals, Length(var_tbl.Vals) + 1);
  Result := High(var_tbl.Keys);
  var_tbl.Keys[Result] := Key;
  var_tbl.Vals[Result] := Value;
end;

{ Navigate/create subtables along Path in Root. Returns index-path encoded
  as the table found (by reference problem: Pascal records in arrays are
  copied on access, so we navigate by re-finding each hop at insert time
  instead of holding pointers). }
{ the path as a dotted text }
function NavigatePathText(const Path: TStringArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Path) do
  begin
    if I > 0 then
      Result := Result + '.';
    Result := Result + Path[I];
  end;
end;

{ ---- key parsing ---- }

{ one part: bare, or a string in one of two forms }
function TParser.ParseKeyPart: string;
var
  Start: Integer;
begin
  SkipWs;
  if AtEnd then
    raise Err('Invalid initial character for a key part');
  if Ch = '"' then
  begin
    Result := ParseOneLineBasic;
    Exit;
  end;
  if Ch = '''' then
  begin
    Result := ParseLiteral;
    Exit;
  end;
  if not IsBareKeyChar(Ch) then
    raise Err('Invalid initial character for a key part');
  Start := FPos;
  while not AtEnd and IsBareKeyChar(Ch) do
    Inc(FPos);
  Result := Copy(FSrc, Start, FPos - Start);
end;

{ the parts between the points }
function TParser.ParseKey: TStringArray;
begin
  Result := nil;
  while True do
  begin
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := ParseKeyPart;
    SkipWs;
    if Ch <> '.' then
      Break;
    Inc(FPos);
  end;
end;

{ ---- strings ---- }

{ -1 for a character that is no hexadecimal digit }
function HexVal(C: Char): Integer;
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

{ no check here; the caller has done it }
function CpToUtf8(CP: Integer): string;
begin
  if CP < $80 then
    Result := Chr(CP)
  else if CP < $800 then
    Result := Chr($C0 or (CP shr 6)) + Chr($80 or (CP and $3F))
  else if CP < $10000 then
    Result := Chr($E0 or (CP shr 12)) +
      Chr($80 or ((CP shr 6) and $3F)) + Chr($80 or (CP and $3F))
  else
    Result := Chr($F0 or (CP shr 18)) +
      Chr($80 or ((CP shr 12) and $3F)) +
      Chr($80 or ((CP shr 6) and $3F)) + Chr($80 or (CP and $3F));
end;

function TParser.ParseBasicEscaped(InMultiline: Boolean): string;
var
  E: Char;
  UCP: UInt64;
  Digits, I, HV: Integer;
begin
  { FPos at char after backslash; multiline line-ending handled by caller }
  Result := '';
  if AtEnd then
    raise Err('Unterminated string');
  E := Ch;
  case E of
    'b': begin Result := #8; Inc(FPos); end;
    't': begin Result := #9; Inc(FPos); end;
    'n': begin Result := #10; Inc(FPos); end;
    'f': begin Result := #12; Inc(FPos); end;
    'r': begin Result := #13; Inc(FPos); end;
    '"': begin Result := '"'; Inc(FPos); end;
    '\': begin Result := '\'; Inc(FPos); end;
    { 4 or 8 hexadecimal digits }
    'u', 'U':
      begin
        Inc(FPos);
        UCP := 0;
        if E = 'u' then
          Digits := 4
        else
          Digits := 8;
        for I := 1 to Digits do
        begin
          if AtEnd then
            raise Err('Unterminated string');
          HV := HexVal(Ch);
          if HV < 0 then
            raise Err('Invalid escape sequence');
          UCP := UCP * 16 + UInt64(HV);
          Inc(FPos);
        end;
        { halves of surrogate pairs are no characters }
        if (UCP > $10FFFF) or ((UCP >= $D800) and (UCP <= $DFFF)) then
          raise Err('Escaped character is not a Unicode scalar value');
        Result := CpToUtf8(Integer(UCP));
      end;
  else
    raise Err('Invalid escape sequence');
  end;
  if InMultiline then
    ;  { multiline line-ending backslash handled in ParseMultiline }
end;

function TParser.ParseOneLineBasic: string;
begin
  { FPos at opening '"' }
  Inc(FPos);
  { the string without its quotes }
  Result := '';
  while True do
  begin
    if AtEnd then
      raise Err('Unterminated string');
    if Ch = #10 then
      raise Err('Unterminated string');
    if Ch = '"' then
    begin
      Inc(FPos);
      Break;
    end;
    { an escape }
    if Ch = '\' then
    begin
      Inc(FPos);
      Result := Result + ParseBasicEscaped(False);
      Continue;
    end;
    { control characters must be written as escapes }
    if ((Ord(Ch) < $20) and (Ch <> #9)) or (Ord(Ch) = $7F) then
      raise Err('Illegal character in string');
    Result := Result + Ch;
    Inc(FPos);
  end;
end;

{ nothing is an escape here }
function TParser.ParseLiteral: string;
begin
  Inc(FPos);  { opening ' }
  Result := '';
  while True do
  begin
    if AtEnd then
      raise Err('Unterminated string');
    if Ch = #10 then
      raise Err('Unterminated string');
    if Ch = '''' then
    begin
      Inc(FPos);
      Break;
    end;
    if ((Ord(Ch) < $20) and (Ch <> #9)) or (Ord(Ch) = $7F) then
      raise Err('Illegal character in string');
    Result := Result + Ch;
    Inc(FPos);
  end;
end;

function TParser.ParseMultiline(Literal: Boolean): string;
var
  Quote: Char;
  RunLen: Integer;
  SavePos: Integer;
begin
  if Literal then
    Quote := ''''
  else
    Quote := '"';
  Inc(FPos, 3);  { opening triple }
  { a line end right after the quotes is left out }
  if Ch = #10 then
    Inc(FPos);
  Result := '';
  while True do
  begin
    if AtEnd then
      raise Err('Unterminated string');
    if Ch = Quote then
    begin
      { lookahead: count the quote run without consuming past the
        closing triple plus at most two content quotes (CPython
        parse_multiline_str); further quotes are left for the
        upstream statement-end check to reject }
      RunLen := 0;
      SavePos := FPos;
      while (SavePos <= Length(FSrc)) and (FSrc[SavePos] = Quote) do
      begin
        Inc(RunLen);
        Inc(SavePos);
      end;
      if RunLen >= 3 then
      begin
        { one or two quotes may stand before the closing three }
        if RunLen > 3 then
        begin
          if RunLen = 4 then
            Result := Result + Quote
          else
            Result := Result + Quote + Quote;
        end;
        Inc(FPos, RunLen);
        { more than five: the rest is an error later }
        if RunLen > 5 then
          Dec(FPos, RunLen - 5);
        Break;
      end
      else
      begin
        Result := Result + StringOfChar(Quote, RunLen);
        Inc(FPos, RunLen);
        Continue;
      end;
    end;
    if (not Literal) and (Ch = '\') then
    begin
      { it joins the lines, without the white space that follows }
      { line-ending backslash? }
      SavePos := FPos + 1;
      while (SavePos <= Length(FSrc)) and (FSrc[SavePos] in [' ', #9]) do
        Inc(SavePos);
      if (SavePos <= Length(FSrc)) and (FSrc[SavePos] = #10) then
      begin
        FPos := SavePos + 1;
        { skip all whitespace incl newlines }
        while (not AtEnd) and (Ch in [' ', #9, #10]) do
          Inc(FPos);
        Continue;
      end;
      Inc(FPos);
      Result := Result + ParseBasicEscaped(True);
      Continue;
    end;
    { line ends and tabs are allowed as they are }
    if ((Ord(Ch) < $20) and (Ch <> #9) and (Ch <> #10)) or
      (Ord(Ch) = $7F) then
      raise Err('Illegal character in string');
    Result := Result + Ch;
    Inc(FPos);
  end;
end;

{ ---- numbers/datetimes ---- }

function IsDigitCh(C: Char): Boolean;
begin
  Result := (C >= '0') and (C <= '9');
end;

{ the rule of the Gregorian calendar }
function TParser.IsLeap(Year: Integer): Boolean;
begin
  Result := ((Year mod 4 = 0) and (Year mod 100 <> 0)) or (Year mod 400 = 0);
end;

function TParser.DaysInMonth(Year, Month: Integer): Integer;
const
  Days: array[1..12] of Integer = (31,28,31,30,31,30,31,31,30,31,30,31);
begin
  if Month = 2 then
  begin
    if IsLeap(Year) then
      Result := 29
    else
      Result := 28;
  end
  else
    Result := Days[Month];
end;

function Digits2(const S: string; P1: Integer): Integer;
begin
  { P1 1-based position of first digit; caller guarantees digits }
  Result := (Ord(S[P1]) - Ord('0')) * 10 + (Ord(S[P1 + 1]) - Ord('0'));
end;

{ are the characters from A to B all digits }
function AllDigits(const S: string; A, B: Integer): Boolean;
var
  I: Integer;
begin
  Result := True;
  for I := A to B do
    if not IsDigitCh(S[I]) then
      Exit(False);
end;

{ False without an error if the text is no date }
function TParser.TryParseDateTime(out Value: TTomlValue): Boolean;
var
  P0: Integer;
  Year, Month, Day, Hour, Min, Sec: Integer;
  Frac: string;
  OffSign: Char;
  OffH, OffM: Integer;
  HasTime, HasOffset: Boolean;
  DatePart, TimePart, OffPart: string;
  S0: Integer;
begin
  Result := False;
  P0 := FPos;
  { need at least YYYY-MM-DD }
  if Length(FSrc) - FPos + 1 < 10 then
    Exit;
  { the first four must be the year }
  if not AllDigits(FSrc, FPos, FPos + 3) then
    Exit;
  if FSrc[FPos + 4] <> '-' then
    Exit;
  if not AllDigits(FSrc, FPos + 5, FPos + 6) then
    Exit;
  if FSrc[FPos + 7] <> '-' then
    Exit;
  if not AllDigits(FSrc, FPos + 8, FPos + 9) then
    Exit;
  Year := StrToInt(Copy(FSrc, FPos, 4));
  Month := Digits2(FSrc, FPos + 5);
  Day := Digits2(FSrc, FPos + 8);
  { no such date; it may still be something else }
  if (Month < 1) or (Month > 12) or (Day < 1) or (Day > 31) then
    Exit;
  Inc(FPos, 10);
  DatePart := Format('%.4d-%.2d-%.2d', [Year, Month, Day]);
  HasTime := False;
  HasOffset := False;
  Frac := '';
  OffSign := #0;
  OffH := 0;
  OffM := 0;
  { a T, or a blank as RFC 3339 allows it }
  if (not AtEnd) and (Ch in ['T', 't', ' ']) then
  begin
    { lookahead for time: HH:MM:SS }
    if (Length(FSrc) - FPos >= 8) and
       AllDigits(FSrc, FPos + 1, FPos + 2) and (FSrc[FPos + 3] = ':') and
       AllDigits(FSrc, FPos + 4, FPos + 5) and (FSrc[FPos + 6] = ':') and
       AllDigits(FSrc, FPos + 7, FPos + 8) then
    begin
      Hour := Digits2(FSrc, FPos + 1);
      Min := Digits2(FSrc, FPos + 4);
      Sec := Digits2(FSrc, FPos + 7);
      if (Hour > 23) or (Min > 59) or (Sec > 59) then
        Exit;  { leave pos at date end; caller treats as date + junk }
      Inc(FPos, 9);
      HasTime := True;
      if (not AtEnd) and (Ch = '.') then
      begin
        S0 := FPos;
        Inc(FPos);
        while (not AtEnd) and IsDigitCh(Ch) do
          Inc(FPos);
        { a point needs digits after it }
        if FPos = S0 + 1 then
        begin
          FPos := P0;
          Exit;
        end;
        Frac := Copy(FSrc, S0, FPos - S0);
      end;
      { the offset is optional }
      if (not AtEnd) and ((Ch = 'Z') or (Ch = 'z')) then
      begin
        HasOffset := True;
        OffSign := 'Z';
        Inc(FPos);
      end
      else if (not AtEnd) and ((Ch = '+') or (Ch = '-')) and
              (Length(FSrc) - FPos >= 5) and
              AllDigits(FSrc, FPos + 1, FPos + 2) and
              (FSrc[FPos + 3] = ':') and AllDigits(FSrc, FPos + 4, FPos + 5) then
      begin
        OffSign := Ch;
        OffH := Digits2(FSrc, FPos + 1);
        OffM := Digits2(FSrc, FPos + 4);
        if (OffH > 23) or (OffM > 59) then
        begin
          FPos := P0;
          Exit;
        end;
        HasOffset := True;
        Inc(FPos, 6);
      end;
    end;
  end;
  { validate real calendar date }
  if (Day > DaysInMonth(Year, Month)) then
    raise Err('Invalid date or datetime');
  { kept as text, always in the same form }
  Value := NewTable;
  Value.Kind := tkDateTime;
  if HasTime then
  begin
    TimePart := Format('%.2d:%.2d:%.2d', [Hour, Min, Sec]) + Frac;
    if HasOffset then
    begin
      if OffSign = 'Z' then
        OffPart := 'Z'
      else
        OffPart := OffSign + Format('%.2d:%.2d', [OffH, OffM]);
    end
    else
      OffPart := '';
    Value.S := DatePart + 'T' + TimePart + OffPart;
  end
  else
    Value.S := DatePart;
  Result := True;
end;

{ False without an error if the text is no time }
function TParser.TryParseLocalTime(out Value: TTomlValue): Boolean;
var
  Hour, Min, Sec: Integer;
  Frac: string;
  TokStart: Integer;
begin
  Result := False;
  TokStart := FPos;
  if Length(FSrc) - FPos + 1 < 8 then
    Exit;
  if not (AllDigits(FSrc, FPos, FPos + 1) and (FSrc[FPos + 2] = ':') and
          AllDigits(FSrc, FPos + 3, FPos + 4) and (FSrc[FPos + 5] = ':') and
          AllDigits(FSrc, FPos + 6, FPos + 7)) then
    Exit;
  Hour := Digits2(FSrc, FPos);
  Min := Digits2(FSrc, FPos + 3);
  Sec := Digits2(FSrc, FPos + 6);
  if (Hour > 23) or (Min > 59) or (Sec > 59) then
  begin
    FPos := TokStart;
    Exit;
  end;
  Inc(FPos, 8);
  Frac := '';
  if (not AtEnd) and (Ch = '.') then
  begin
    Inc(FPos);
    if AtEnd or not IsDigitCh(Ch) then
    begin
      FPos := TokStart;
      Exit;
    end;
    Frac := '.';
    while not AtEnd and IsDigitCh(Ch) do
    begin
      Frac := Frac + Ch;
      Inc(FPos);
    end;
  end;
  Value := NewTable;
  Value.Kind := tkDateTime;
  Value.S := Format('%.2d:%.2d:%.2d', [Hour, Min, Sec]) + Frac;
  Result := True;
end;

{ the pattern of Python allows an underscore between digits only }
function UnderscoreDigitsOk(const Tok: string; B0: Integer): Boolean;
{ validate underscore placement in numeric token starting at B0 (0-based in Tok slice terms):
  each '_' must be between digits. Tok is the raw token text. }
var
  I: Integer;
begin
  Result := True;
  for I := 2 to Length(Tok) - 1 do
    if Tok[I] = '_' then
    begin
      if not (IsDigitCh(Tok[I - 1]) and IsDigitCh(Tok[I + 1])) then
        Exit(False);
    end;
  { also no leading/trailing underscore handled by caller patterns }
  if (Length(Tok) > 0) and ((Tok[1] = '_') or (Tok[Length(Tok)] = '_')) then
    Result := False;
end;

function StripUnderscores(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    if S[I] <> '_' then
      Result := Result + S[I];
end;

function TParser.TryParseNumber(out Value: TTomlValue): Boolean;
label IntDone;
var
  Start: Integer;
  Tok: string;
  I: Integer;
  IntPartEnd: Integer;
  HasDotOrExp: Boolean;
  Clean: string;
  Code: Integer;
  D: Double;
  V: Int64;
  ErrFlag: Boolean;
  U: UInt64;
  Neg: Boolean;
  Base: Integer;
  Hv: Integer;
begin
  Result := False;
  Start := FPos;
  { scan candidate token characters }
  { all characters that can be in a number; checked below }
  while not AtEnd and (Ch in ['0'..'9', 'a'..'f', 'A'..'F', 'x', 'o',
        '+', '-', '.', '_']) do
    Inc(FPos);
  Tok := Copy(FSrc, Start, FPos - Start);
  if Tok = '' then
  begin
    FPos := Start;
    Exit;
  end;
  { validate via RE_NUMBER-equivalent manual parse; on failure rewind }
  { hex/bin/oct }
  { a number with a base: no sign is allowed }
  if (Length(Tok) >= 3) and (Tok[1] = '0') and (Tok[2] in ['x', 'b', 'o']) then
  begin
    if Tok[2] = 'x' then Base := 16
    else if Tok[2] = 'b' then Base := 2
    else Base := 8;
    U := 0;
    Neg := False;
    for I := 3 to Length(Tok) do
    begin
      if Tok[I] = '_' then
      begin
        { an underscore must have a digit on each side }
        if (I = 3) or (I = Length(Tok)) or (Tok[I - 1] = '_') or
          (Tok[I + 1] = '_') then
        begin
          FPos := Start;
          Exit;
        end;
        Continue;
      end;
      Hv := HexVal(Tok[I]);
      if (Hv < 0) or (Hv >= Base) then
      begin
        FPos := Start;
        Exit;
      end;
      { before it overflows }
      if U > (High(UInt64) - UInt64(Hv)) div UInt64(Base) then
        raise Err('Integer out of range');
      U := U * UInt64(Base) + UInt64(Hv);
    end;
    { only signed values with 64 bits }
    if U > UInt64(High(Int64)) then
      raise Err('Integer out of range');
    Value := NewTable;
    Value.Kind := tkInt;
    Value.I := Int64(U);
    Inc(FPos, 0);  { already advanced }
    Result := True;
    Exit;
  end;
  { decimal int/float manual validation mirroring RE_NUMBER }
  I := 1;
  Neg := False;
  if (I <= Length(Tok)) and (Tok[I] in ['+', '-']) then
  begin
    Neg := Tok[I] = '-';
    Inc(I);
  end;
  { the integer part }
  IntPartEnd := I;
  if (I <= Length(Tok)) and (Tok[I] = '0') then
  begin
    Inc(I);
    { '0' alone as int part; next digit would be invalid (leading zero) }
    if (I <= Length(Tok)) and IsDigitCh(Tok[I]) then
    begin
      { RE_NUMBER matches just '0'; caller delimiter check will error
        on trailing digit exactly like CPython ('01' case). Rewind to
        after '0' to mirror. }
      FPos := Start + (I - 1);
      Tok := Copy(Tok, 1, I - 1);
      { fall through to parse Tok as int below }
      HasDotOrExp := False;
      goto IntDone;
    end;
  end
  else
  begin
    if (I > Length(Tok)) or not IsDigitCh(Tok[I]) then
    begin
      FPos := Start;
      Exit;
    end;
    while (I <= Length(Tok)) and (IsDigitCh(Tok[I]) or (Tok[I] = '_')) do
      Inc(I);
  end;
  IntPartEnd := I;
  HasDotOrExp := False;
  { the fraction }
  if (I <= Length(Tok)) and (Tok[I] = '.') then
  begin
    HasDotOrExp := True;
    Inc(I);
    if (I > Length(Tok)) or not IsDigitCh(Tok[I]) then
    begin
      { RE matches without fraction; rewind to before dot }
      FPos := Start + (IntPartEnd - 1);
      Tok := Copy(Tok, 1, IntPartEnd - 1);
      goto IntDone;
    end;
    while (I <= Length(Tok)) and (IsDigitCh(Tok[I]) or (Tok[I] = '_')) do
      Inc(I);
  end;
  { the exponent }
  if (I <= Length(Tok)) and (Tok[I] in ['e', 'E']) then
  begin
    HasDotOrExp := True;
    Inc(I);
    if (I <= Length(Tok)) and (Tok[I] in ['+', '-']) then
      Inc(I);
    if (I > Length(Tok)) or not IsDigitCh(Tok[I]) then
    begin
      { exponent incomplete: RE matches up to before e/E }
      FPos := Start + (I - 2);
      if (Tok[I - 1] in ['+', '-']) then
        { the sign before the digits goes back too }
        Dec(FPos);
      Tok := Copy(Tok, 1, FPos - Start);
      goto IntDone;
    end;
    while (I <= Length(Tok)) and (IsDigitCh(Tok[I]) or (Tok[I] = '_')) do
      Inc(I);
  end;
  if I <= Length(Tok) then
  begin
    { trailing junk within scanned token: RE matches prefix; rewind }
    FPos := Start + (I - 1);
    Tok := Copy(Tok, 1, I - 1);
  end;
IntDone:
  { the jumps from above meet here }
  if not UnderscoreDigitsOk(Tok, 0) then
  begin
    { CPython RE would match shorter valid prefix; approximate by
      rewinding to before first bad underscore }
    FPos := Start;
    Exit;
  end;
  Clean := StripUnderscores(Tok);
  { a float }
  if HasDotOrExp then
  begin
    Val(Clean, D, Code);
    if Code <> 0 then
    begin
      FPos := Start;
      Exit;
    end;
    Value := NewTable;
    Value.Kind := tkFloat;
    Value.F := D;
    Result := True;
    Exit;
  end;
  { integer (magnitude in UInt64 so -2^63 itself is representable) }
  ErrFlag := False;
  U := 0;
  for I := 1 to Length(Clean) do
  begin
    if Clean[I] = '+' then
      Continue;
    if Clean[I] = '-' then
      Continue;
    { range-check against the signed limit for this sign }
    if Neg then
    begin
      if U > (UInt64(9223372036854775808) -
        UInt64(Ord(Clean[I]) - Ord('0'))) div UInt64(10) then
      begin
        ErrFlag := True;
        Break;
      end;
    end
    else
    begin
      if U > (UInt64(High(Int64)) -
        UInt64(Ord(Clean[I]) - Ord('0'))) div UInt64(10) then
      begin
        ErrFlag := True;
        Break;
      end;
    end;
    U := U * UInt64(10) + UInt64(Ord(Clean[I]) - Ord('0'));
  end;
  if ErrFlag then
    { Python has no limit here; this unit has Int64 }
    raise Err('Integer out of range');
  if Neg then
  begin
    { its magnitude does not fit into a positive Int64 }
    if U = UInt64(9223372036854775808) then
      V := Low(Int64)
    else
      V := -Int64(U);
  end
  else
    V := Int64(U);
  Value := NewTable;
  Value.Kind := tkInt;
  Value.I := V;
  Result := True;
end;

{ ---- values ---- }

{ the first character decides, as in Python }
function TParser.ParseValue: TTomlValue;
var
  V: TTomlValue;
begin
  if AtEnd then
    raise Err('Invalid value');
  if Ch = '"' then
  begin
    if StartsWith('"""') then
      Result := NewString(ParseMultiline(False))
    else
      Result := NewString(ParseOneLineBasic);
    Exit;
  end;
  if Ch = '''' then
  begin
    if StartsWith('''' + '''' + '''') then
      Result := NewString(ParseMultiline(True))
    else
      Result := NewString(ParseLiteral);
    Exit;
  end;
  if StartsWith('true') then
  begin
    Inc(FPos, 4);
    Result := NewTable;
    Result.Kind := tkBool;
    Result.B := True;
    Exit;
  end;
  if StartsWith('false') then
  begin
    Inc(FPos, 5);
    Result := NewTable;
    Result.Kind := tkBool;
    Result.B := False;
    Exit;
  end;
  if Ch = '[' then
  begin
    Result := ParseArray;
    Exit;
  end;
  if Ch = '{' then
  begin
    Result := ParseInlineTable;
    Exit;
  end;
  { dates and times start with digits too, so they come first }
  if TryParseDateTime(V) then
  begin
    Result := V;
    Exit;
  end;
  if TryParseLocalTime(V) then
  begin
    Result := V;
    Exit;
  end;
  if TryParseNumber(V) then
  begin
    Result := V;
    Exit;
  end;
  { the special floats, after the numbers }
  if StartsWith('inf') then
  begin
    Inc(FPos, 3);
    Result := NewTable;
    Result.Kind := tkFloat;
    Result.F := Infinity;
    Exit;
  end;
  if StartsWith('nan') then
  begin
    Inc(FPos, 3);
    Result := NewTable;
    Result.Kind := tkFloat;
    Result.F := NaN;
    Exit;
  end;
  if StartsWith('-inf') or StartsWith('+inf') then
  begin
    V := NewTable;
    V.Kind := tkFloat;
    if Ch = '-' then
      V.F := NegInfinity
    else
      V.F := Infinity;
    Inc(FPos, 4);
    Result := V;
    Exit;
  end;
  if StartsWith('-nan') or StartsWith('+nan') then
  begin
    Inc(FPos, 4);
    Result := NewTable;
    Result.Kind := tkFloat;
    Result.F := NaN;
    Exit;
  end;
  raise Err('Invalid value');
end;

{ values may be of different types }
function TParser.ParseArray: TTomlValue;
begin
  Result := NewTable;
  Result.Kind := tkArray;
  Inc(FPos);  { '[' }
  SkipArrayWs;
  if (not AtEnd) and (Ch = ']') then
  begin
    Inc(FPos);
    Exit;
  end;
  while True do
  begin
    SetLength(Result.Items, Length(Result.Items) + 1);
    Result.Items[High(Result.Items)] := ParseValue;
    SkipArrayWs;
    if AtEnd then
      raise Err('Unterminated array');
    if Ch = ']' then
    begin
      Inc(FPos);
      Break;
    end;
    if Ch <> ',' then
      raise Err('Expected ] or , in array');
    Inc(FPos);
    { a comma may stand before the closing bracket }
    SkipArrayWs;
    if (not AtEnd) and (Ch = ']') then
    begin
      Inc(FPos);
      Break;
    end;
  end;
end;

function KeyRepr(const Path: TStringArray): string; forward;

{ Python walks through references; here the changed copies go back }
procedure InsertIntoTable(var Tbl: TTomlValue; const KeyPath: TStringArray;
  const Value: TTomlValue; Parser: TParser;
  HeaderLen: Integer; AbsPos: Integer);
var
  I, Idx: Integer;
  Child, Elem: TTomlValue;
  Rest: TStringArray;
begin
  { the last part is the key itself }
  if Length(KeyPath) = 1 then
  begin
    { a key may be given only once }
    if TomlFindKey(Tbl, KeyPath[0]) >= 0 then
      raise Parser.Err('Cannot overwrite a value');
    TableAdd(Tbl, KeyPath[0], Value);
    Exit;
  end;
  Idx := TomlFindKey(Tbl, KeyPath[0]);
  { a dotted key makes the tables on its way }
  if Idx < 0 then
  begin
    Child := NewTable;
    Child.Frozen := Tbl.Frozen;
    Child.Explicit := False;
    { closed for headers when the next header comes }
    Child.DottedPending := True;
    Idx := TableAdd(Tbl, KeyPath[0], Child);
  end
  else
    Child := Tbl.Vals[Idx];
  { the rest of the path goes to the child }
  SetLength(Rest, Length(KeyPath) - 1);
  for I := 1 to High(KeyPath) do
    Rest[I - 1] := KeyPath[I];
  { of an array of tables the last one is meant }
  if Child.Kind = tkArray then
  begin
    { a dotted key may not go into a table that a header has made }
    if (AbsPos >= HeaderLen) and Child.ExplicitNest then
      raise Parser.Err('Cannot redefine namespace ' + KeyRepr(KeyPath));
    if Length(Child.Items) = 0 then
      raise Parser.Err('Cannot overwrite a value');
    Elem := Child.Items[High(Child.Items)];
    if Elem.Kind <> tkTable then
      raise Parser.Err('Cannot overwrite a value');
    if Elem.Frozen then
      raise Parser.Err('Cannot mutate immutable namespace');
    InsertIntoTable(Elem, Rest, Value, Parser, HeaderLen, AbsPos + 1);
    { write the copies back }
    Child.Items[High(Child.Items)] := Elem;
    Tbl.Vals[Idx] := Child;
    Exit;
  end;
  if Child.Kind <> tkTable then
    raise Parser.Err('Cannot overwrite a value');
  if Child.Frozen then
    raise Parser.Err('Cannot mutate immutable namespace');
  if (AbsPos >= HeaderLen) and Child.ExplicitNest then
    raise Parser.Err('Cannot redefine namespace ' + KeyRepr(KeyPath));
  InsertIntoTable(Child, Rest, Value, Parser, HeaderLen, AbsPos + 1);
  Tbl.Vals[Idx] := Child;
end;

{ makes a value and all below it unchangeable }
procedure FreezeDeep(var V: TTomlValue);
var
  I: Integer;
begin
  V.Frozen := True;
  if V.Kind = tkTable then
    for I := 0 to High(V.Vals) do
      FreezeDeep(V.Vals[I]);
  if V.Kind = tkArray then
    for I := 0 to High(V.Items) do
      FreezeDeep(V.Items[I]);
end;

function TParser.ParseInlineTable: TTomlValue;
var
  KeyPath: TStringArray;
  Val: TTomlValue;
begin
  Result := NewTable;
  { Frozen only after construction completes (see FreezeDeep call):
    dotted siblings within this same inline table (a.b=1, a.c=2)
    must remain mutable while parsing, but the finished inline
    table is immutable to later dotted/header mutation. }
  Result.Frozen := False;
  Inc(FPos);  { open brace }
  SkipWs;
  if (not AtEnd) and (Ch = '}') then
  begin
    Inc(FPos);
    FreezeDeep(Result);
    Exit;
  end;
  while True do
  begin
    { key = value, separated by commas }
    KeyPath := ParseKey;
    SkipWs;
    if AtEnd or (Ch <> '=') then
      raise Err('Expected an equals in inline table');
    Inc(FPos);
    SkipWs;
    Val := ParseValue;
    InsertIntoTable(Result, KeyPath, Val, Self, 0, 0);
    SkipWs;
    if AtEnd then
      raise Err('Unterminated inline table');
    if Ch = '}' then
    begin
      Inc(FPos);
      Break;
    end;
    if Ch <> ',' then
      raise Err('Expected , or } in inline table');
    Inc(FPos);
    SkipWs;
    { other than in an array, no comma before the end }
    if (not AtEnd) and (Ch = '}') then
      raise Err('Invalid initial character for a key part');
  end;
  FreezeDeep(Result);
end;

{ ---- document-level rules ---- }

function FindInTable(var Tbl: TTomlValue; const Key: string): Integer;
begin
  Result := TomlFindKey(Tbl, Key);
end;

procedure TParser.InsertKeyVal(TableIdxPath: TStringArray;
  const KeyPath: TStringArray; const Value: TTomlValue);
{ Insert into root following FHeader + KeyPath dotted parts. }
var
  Full: TStringArray;
  I: Integer;
begin
  { the path of the header, then that of the key }
  SetLength(Full, Length(TableIdxPath) + Length(KeyPath));
  for I := 0 to High(TableIdxPath) do
    Full[I] := TableIdxPath[I];
  for I := 0 to High(KeyPath) do
    Full[Length(TableIdxPath) + I] := KeyPath[I];
  InsertIntoTable(FRoot, Full, Value, Self, Length(TableIdxPath), 0);
end;

{ a path in the form of a Python tuple }
function KeyRepr(const Path: TStringArray): string;
var
  I: Integer;
begin
  Result := '(';
  for I := 0 to High(Path) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + '''' + Path[I] + '''';
  end;
  if Length(Path) = 1 then
    Result := Result + ',';
  Result := Result + ')';
end;

{ goes along the path, one level for each call }
procedure TParser.EnsureHeader(var Tbl: TTomlValue;
  const Path: TStringArray; Depth: Integer; IsArray: Boolean);
var
  Idx: Integer;
  Child, Elem: TTomlValue;
begin
  Idx := TomlFindKey(Tbl, Path[Depth]);
  { the last part: the table that the header names }
  if Depth = High(Path) then
  begin
    { [[name]]: adds a table to the array }
    if IsArray then
    begin
      if Idx < 0 then
      begin
        Child := NewTable;
        Child.Kind := tkArray;
        Child.ExplicitNest := True;
        Idx := TableAdd(Tbl, Path[Depth], Child);
      end
      else
        Child := Tbl.Vals[Idx];
      if Child.Kind <> tkArray then
        raise Err('Cannot overwrite a value');
      { an array that was written as a value cannot grow }
      if not Child.ExplicitNest then
        raise Err('Cannot mutate immutable namespace ' + KeyRepr(Path));
      SetLength(Child.Items, Length(Child.Items) + 1);
      Child.Items[High(Child.Items)] := NewTable;
      Child.Items[High(Child.Items)].Explicit := True;
      Tbl.Vals[Idx] := Child;
    end
    { [name]: each table may have one header }
    else
    begin
      if Idx < 0 then
      begin
        Child := NewTable;
        Child.Explicit := True;
        Child.ExplicitNest := True;
        TableAdd(Tbl, Path[Depth], Child);
      end
      else
      begin
        Child := Tbl.Vals[Idx];
        if Child.Kind <> tkTable then
          raise Err('Cannot overwrite a value');
        { it was there already, by a header or as an inline table }
        if Child.Explicit or Child.Frozen then
          raise Err('Cannot declare ' + KeyRepr(Path) + ' twice');
        { made by a deeper header before; now it has its own }
        Child.Explicit := True;
        Child.ExplicitNest := True;
        Tbl.Vals[Idx] := Child;
      end;
    end;
    Exit;
  end;
  { the tables on the way are made without a header }
  if Idx < 0 then
  begin
    Child := NewTable;
    Idx := TableAdd(Tbl, Path[Depth], Child);
  end
  else
    Child := Tbl.Vals[Idx];
  if Child.Kind = tkArray then
  begin
    if Length(Child.Items) = 0 then
      raise Err('Cannot overwrite a value');
    Elem := Child.Items[High(Child.Items)];
    if Elem.Kind <> tkTable then
      raise Err('Cannot overwrite a value');
    if Elem.Frozen then
      raise Err('Cannot mutate immutable namespace');
    EnsureHeader(Elem, Path, Depth + 1, IsArray);
    { write the copies back }
    Child.Items[High(Child.Items)] := Elem;
    Tbl.Vals[Idx] := Child;
    Exit;
  end;
  if Child.Kind <> tkTable then
    raise Err('Cannot overwrite a value');
  if Child.Frozen then
    raise Err('Cannot mutate immutable namespace');
  EnsureHeader(Child, Path, Depth + 1, IsArray);
  Tbl.Vals[Idx] := Child;
end;

{ the tables that dotted keys have made can get no header any more }
procedure FinalizePending(var V: TTomlValue);
var
  I: Integer;
begin
  if V.DottedPending then
  begin
    V.DottedPending := False;
    V.ExplicitNest := True;
    V.Explicit := True;
  end;
  if V.Kind = tkTable then
    for I := 0 to High(V.Vals) do
      FinalizePending(V.Vals[I]);
  if V.Kind = tkArray then
    for I := 0 to High(V.Items) do
      FinalizePending(V.Items[I]);
end;

procedure TParser.ApplyHeader(const Path: TStringArray; IsArray: Boolean);
begin
  if Length(Path) = 0 then
    raise Err('Invalid header');
  { they are finished when another header comes }
  FinalizePending(FRoot);
  EnsureHeader(FRoot, Path, 0, IsArray);
  FHeader := Path;
end;

{ key = value }
procedure TParser.KeyValueRule;
var
  KeyPath: TStringArray;
  Val: TTomlValue;
begin
  KeyPath := ParseKey;
  SkipWs;
  if AtEnd or (Ch <> '=') then
    raise Err('Expected an equals in key/value pair');
  Inc(FPos);
  SkipWs;
  Val := ParseValue;
  InsertKeyVal(FHeader, KeyPath, Val);
end;

function TParser.Execute: TTomlValue;
var
  C: Char;
  Path: TStringArray;
  IsArr: Boolean;
begin
  { one statement for each line }
  FHeader := nil;
  while True do
  begin
    SkipWs;
    if AtEnd then
      Break;
    C := Ch;
    if C = #10 then
    begin
      Inc(FPos);
      Continue;
    end;
    if IsBareKeyChar(C) or (C = '"') or (C = '''') then
    begin
      KeyValueRule;
      SkipWs;
    end
    else if C = '[' then
    begin
      { one bracket or two }
      IsArr := ChAt(1) = '[';
      if IsArr then
        Inc(FPos, 2)
      else
        Inc(FPos);
      Path := ParseKey;
      SkipWs;
      if IsArr then
      begin
        { the brackets must close in the same way }
        if Ch <> ']' then
          raise Err('Invalid header');
        Inc(FPos);
        if Ch <> ']' then
          raise Err('Invalid header');
        Inc(FPos);
      end
      else
      begin
        if Ch <> ']' then
          raise Err('Invalid header');
        Inc(FPos);
      end;
      ApplyHeader(Path, IsArr);
      SkipWs;
    end
    else if C <> '#' then
      raise Err('Invalid statement');
    { a comment may follow each statement }
    SkipComment;
    if AtEnd then
      Break;
    if Ch <> #10 then
      raise Err('Expected newline or end of document after a statement');
    Inc(FPos);
  end;
  Result := FRoot;
end;

const
  { not used now }
  TOML_WS = [' ', #9];

{ Python gets a str, so here the bytes must be checked }
procedure ValidateUTF8(const S: string);
var
  I, B, CP, Extra, J: Integer;
  Ok: Boolean;
begin
  I := 1;
  while I <= Length(S) do
  begin
    B := Byte(Ord(S[I]));
    if B < $80 then
    begin
      Inc(I);
      Continue;
    end;
    { the lead byte tells the length }
    if (B and $E0) = $C0 then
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
      raise ETomllibError.Create('Invalid UTF-8 encoding');
    Ok := I + Extra <= Length(S);
    if Ok then
      for J := 1 to Extra do
      begin
        { each further byte must have the marker 10 }
        if (Byte(Ord(S[I + J])) and $C0) <> $80 then
        begin
          Ok := False;
          Break;
        end;
        CP := (CP shl 6) or (Byte(Ord(S[I + J])) and $3F);
      end;
    if not Ok then
      raise ETomllibError.Create('Invalid UTF-8 encoding');
    { too long a form, too high, or half of a surrogate pair }
    if ((Extra = 1) and (CP < $80)) or ((Extra = 2) and (CP < $800)) or
      ((Extra = 3) and (CP < $10000)) or (CP > $10FFFF) or
      ((CP >= $D800) and (CP <= $DFFF)) then
      raise ETomllibError.Create('Invalid UTF-8 encoding');
    Inc(I, Extra + 1);
  end;
end;

function TomlLoads(const S: string): TTomlValue;
var
  P: TParser;
begin
  { the text is checked before the parser sees it }
  ValidateUTF8(S);
  P := TParser.Create(S);
  try
    Result := P.Execute;
  finally
    P.Free;
  end;
end;

end.
