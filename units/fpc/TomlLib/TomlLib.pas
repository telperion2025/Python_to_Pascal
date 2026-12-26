unit TomlLib;

{ TomlLib - Free Pascal port of Python's tomllib module (TOML 1.0).

  Translated from CPython v3.12.13 Lib/tomllib/_parser.py and _re.py, in
  the order of the source. The regular expressions of _re.py are small
  matchers written by hand.

  Adaptations:
    - The values form a tree of TTomlValue records instead of Python
      objects. A document is a value of the kind tkTable.
    - Dates and times are of the kind tkDateTime with their text in S (the
      parts of a datetime joined with T, and Z in capitals); TomlAsDateTime,
      TomlAsDate and TomlAsTime give the records of DateTimeX.
    - An integer has its digits in IntText. I has it too if it fits into 64
      bits; if not, BigInt is True and I is the nearest Int64.
    - tomllib.load is TomlLoad of a stream. A text that is not UTF-8 raises
      ETomllibError, where Python's decode() raises UnicodeDecodeError.
    - parse_float is a function or method that returns a TTomlValue.
      TomlFloatText makes strings of the floats, so that no digit is lost.
    - TOMLDecodeError is ETomllibError. A decimal integer of more than 4300
      digits raises EPyValueError, as Python's int() raises ValueError.
    - The column of an error counts characters, as in Python.
    - Arrays and inline tables may be 1000 deep; then ETomllibError is
      raised, where Python has its RecursionError a little earlier. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, Math, PyTypes, DateTimeX;

type
  { TOMLDecodeError }
  ETomllibError = class(EArgumentException);

  TTomlKind = (tkString, tkInt, tkFloat, tkBool, tkDateTime, tkArray, tkTable);

  TTomlValue = record
    Kind: TTomlKind;
    S: string;                       { tkString, tkDateTime }
    I: Int64;                        { tkInt }
    IntText: string;                 { tkInt: all digits }
    BigInt: Boolean;                 { tkInt: too big for I }
    F: Double;
    B: Boolean;
    Items: array of TTomlValue;      { tkArray }
    Keys: TStringArray;              { tkTable }
    Vals: array of TTomlValue;       { tkTable }
  end;

  { parse_float: gets the text of a float as it stands in the document }
  TTomlParseFloat = function(const S: string): TTomlValue;
  TTomlParseFloatMethod = function(const S: string): TTomlValue of object;

{ tomllib.loads: the table of a document }
function TomlLoads(const S: string): TTomlValue; overload;
function TomlLoads(const S: string; ParseFloat: TTomlParseFloat): TTomlValue;
  overload;
function TomlLoads(const S: string; ParseFloat: TTomlParseFloatMethod):
  TTomlValue; overload;
{ tomllib.load: all that is left in the stream }
function TomlLoad(Stream: TStream): TTomlValue; overload;
function TomlLoad(Stream: TStream; ParseFloat: TTomlParseFloat): TTomlValue;
  overload;
{ a parse_float that keeps the text, as parse_float=str }
function TomlFloatText(const S: string): TTomlValue;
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

uses
  BigNum, Json, PyErrors, StringX;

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
  Idx := TomlFindKey(V, Key);
  Result := Idx >= 0;
  if Result then
    Value := V.Vals[Idx]
  else
    { nothing found: an empty value }
    Value := Default(TTomlValue);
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
    if (Length(V.S) = 10) and (V.S[5] = '-') then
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
  { the length tells a date from a date with a time; hh:mm:ss.f is as long
    as a date }
  if (V.Kind <> tkDateTime) or (Length(V.S) <> 10) or (V.S[5] <> '-') then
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
  if V.S[5] = '-' then
    Exit;
  Result := TomlParseTimeText(V.S, T);
end;

{ ---- dict ---- }

type
  { a dict with str keys in the order in which they came }
  TTomlDict = class
  private
    { the first entry with a hash value, and the next one with the same;
      -1 for none }
    FFirst, FNext: array of Integer;
    FCount: Integer;
    class function HashOf(const Key: string): UInt32; static;
    procedure Grow;
  public
    Keys: TStringArray;
    Values: array of TObject;
    destructor Destroy; override;
    function Find(const Key: string): Integer;
    procedure Add(const Key: string; Value: TObject);
    { pop(key, None), without keeping the order }
    procedure Pop(const Key: string);
    property Count: Integer read FCount;
  end;

destructor TTomlDict.Destroy;
var
  I: Integer;
begin
  for I := 0 to FCount - 1 do
    Values[I].Free;
  inherited Destroy;
end;

class function TTomlDict.HashOf(const Key: string): UInt32;
var
  I: Integer;
begin
  Result := 5381;
  { the multiplication may leave the 32 bits }
  for I := 1 to Length(Key) do
    Result := UInt32((UInt64(Result) * 33 + Ord(Key[I])) and $FFFFFFFF);
end;

procedure TTomlDict.Grow;
var
  I, Slot, Size: Integer;
begin
  Size := Math.Max(8, 2 * Length(Keys));
  SetLength(Keys, Size);
  SetLength(Values, Size);
  SetLength(FNext, Size);
  SetLength(FFirst, Size);
  for I := 0 to Size - 1 do
    FFirst[I] := -1;
  { every entry gets a new place }
  for I := 0 to FCount - 1 do
  begin
    Slot := HashOf(Keys[I]) mod UInt32(Size);
    FNext[I] := FFirst[Slot];
    FFirst[Slot] := I;
  end;
end;

function TTomlDict.Find(const Key: string): Integer;
begin
  if FCount = 0 then
    Exit(-1);
  Result := FFirst[HashOf(Key) mod UInt32(Length(FFirst))];
  while (Result >= 0) and (Keys[Result] <> Key) do
    Result := FNext[Result];
end;

procedure TTomlDict.Add(const Key: string; Value: TObject);
var
  Slot: Integer;
begin
  if FCount = Length(Keys) then
    Grow;
  Slot := HashOf(Key) mod UInt32(Length(FFirst));
  Keys[FCount] := Key;
  Values[FCount] := Value;
  FNext[FCount] := FFirst[Slot];
  FFirst[Slot] := FCount;
  Inc(FCount);
end;

procedure TTomlDict.Pop(const Key: string);
var
  I, Last: Integer;

  { the link that leads to an entry, changed to lead to another }
  procedure Relink(From, Target: Integer);
  var
    Slot, K: Integer;
  begin
    Slot := HashOf(Keys[From]) mod UInt32(Length(FFirst));
    if FFirst[Slot] = From then
      FFirst[Slot] := Target
    else
    begin
      K := FFirst[Slot];
      while FNext[K] <> From do
        K := FNext[K];
      FNext[K] := Target;
    end;
  end;

begin
  I := Find(Key);
  if I < 0 then
    Exit;
  Values[I].Free;
  Relink(I, FNext[I]);
  { the last entry takes the free place }
  Last := FCount - 1;
  if I <> Last then
  begin
    Relink(Last, I);
    Keys[I] := Keys[Last];
    Values[I] := Values[Last];
    FNext[I] := FNext[Last];
  end;
  Dec(FCount);
end;

{ ---- Flags ---- }

type
  TTomlFlag = (
    { Marks an immutable namespace (inline array or inline table). }
    tfFrozen,
    { Marks a nest that has been explicitly created and can no longer be
      opened using the "[table]" syntax. }
    tfExplicitNest);

  TFlagNode = class
  public
    Flags, RecursiveFlags: set of TTomlFlag;
    { of TFlagNode }
    Nested: TTomlDict;
    constructor Create;
    destructor Destroy; override;
  end;

  { Flags that map to parsed keys/namespaces. }
  TFlags = class
  private
    FFlags: TTomlDict;
    { the keys whose nests become explicit at the next header }
    FPending: array of TStringArray;
    FPendingCount: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure AddPending(const Key: TStringArray);
    procedure FinalizePending;
    procedure UnsetAll(const Key: TStringArray);
    procedure SetFlag(const Key: TStringArray; Flag: TTomlFlag;
      Recursive: Boolean);
    function IsSet(const Key: TStringArray; Flag: TTomlFlag): Boolean;
  end;

constructor TFlagNode.Create;
begin
  inherited Create;
  Nested := TTomlDict.Create;
end;

destructor TFlagNode.Destroy;
begin
  Nested.Free;
  inherited Destroy;
end;

constructor TFlags.Create;
begin
  inherited Create;
  FFlags := TTomlDict.Create;
end;

destructor TFlags.Destroy;
begin
  FFlags.Free;
  inherited Destroy;
end;

procedure TFlags.AddPending(const Key: TStringArray);
begin
  if FPendingCount = Length(FPending) then
    SetLength(FPending, Math.Max(8, 2 * FPendingCount));
  FPending[FPendingCount] := Key;
  Inc(FPendingCount);
end;

procedure TFlags.FinalizePending;
var
  I: Integer;
begin
  for I := 0 to FPendingCount - 1 do
    SetFlag(FPending[I], tfExplicitNest, False);
  FPendingCount := 0;
end;

procedure TFlags.UnsetAll(const Key: TStringArray);
var
  Cont: TTomlDict;
  I, K: Integer;
begin
  Cont := FFlags;
  for I := 0 to High(Key) - 1 do
  begin
    K := Cont.Find(Key[I]);
    if K < 0 then
      Exit;
    Cont := TFlagNode(Cont.Values[K]).Nested;
  end;
  Cont.Pop(Key[High(Key)]);
end;

procedure TFlags.SetFlag(const Key: TStringArray; Flag: TTomlFlag;
  Recursive: Boolean);
var
  Cont: TTomlDict;
  Node: TFlagNode;
  I, K: Integer;
begin
  Cont := FFlags;
  Node := nil;
  for I := 0 to High(Key) do
  begin
    K := Cont.Find(Key[I]);
    if K >= 0 then
      Node := TFlagNode(Cont.Values[K])
    else
    begin
      Node := TFlagNode.Create;
      Cont.Add(Key[I], Node);
    end;
    Cont := Node.Nested;
  end;
  if Recursive then
    Include(Node.RecursiveFlags, Flag)
  else
    Include(Node.Flags, Flag);
end;

function TFlags.IsSet(const Key: TStringArray; Flag: TTomlFlag): Boolean;
var
  Cont: TTomlDict;
  Node: TFlagNode;
  I, K: Integer;
begin
  { document root has no flags }
  Result := False;
  Cont := FFlags;
  for I := 0 to High(Key) do
  begin
    K := Cont.Find(Key[I]);
    if K < 0 then
      Exit;
    Node := TFlagNode(Cont.Values[K]);
    { a recursive flag holds for all that is below }
    if Flag in Node.RecursiveFlags then
      Exit(True);
    if I = High(Key) then
      Exit(Flag in Node.Flags);
    Cont := Node.Nested;
  end;
end;

{ ---- NestedDict ---- }

type
  { a value while the document is read; the tables and arrays still change }
  TNode = class
  public
    { all but tables and the arrays of tables that headers make }
    Value: TTomlValue;
    { the entries of a table, of TNode }
    Dict: TTomlDict;
    { the tables of [[...]], of TNode }
    List: TFPList;
    constructor CreateTable;
    constructor CreateList;
    constructor CreateValue(const V: TTomlValue);
    destructor Destroy; override;
    { the finished value }
    function Build: TTomlValue;
  end;

  { "There is no nest behind this key" and the like }
  ENestError = class(Exception);

constructor TNode.CreateTable;
begin
  inherited Create;
  Dict := TTomlDict.Create;
end;

constructor TNode.CreateList;
begin
  inherited Create;
  List := TFPList.Create;
end;

constructor TNode.CreateValue(const V: TTomlValue);
begin
  inherited Create;
  Value := V;
end;

destructor TNode.Destroy;
var
  I: Integer;
begin
  Dict.Free;
  if List <> nil then
    for I := 0 to List.Count - 1 do
      TNode(List[I]).Free;
  List.Free;
  inherited Destroy;
end;

function TNode.Build: TTomlValue;
var
  I: Integer;
begin
  if Dict <> nil then
  begin
    Result := Default(TTomlValue);
    Result.Kind := tkTable;
    Result.Keys := Copy(Dict.Keys, 0, Dict.Count);
    SetLength(Result.Vals, Dict.Count);
    for I := 0 to Dict.Count - 1 do
      Result.Vals[I] := TNode(Dict.Values[I]).Build;
  end
  else if List <> nil then
  begin
    Result := Default(TTomlValue);
    Result.Kind := tkArray;
    SetLength(Result.Items, List.Count);
    for I := 0 to List.Count - 1 do
      Result.Items[I] := TNode(List[I]).Build;
  end
  else
    Result := Value;
end;

{ the table behind the first Count parts of the key, made if needed }
function GetOrCreateNest(Root: TNode; const Key: TStringArray;
  Count: Integer; AccessLists: Boolean = True): TNode;
var
  I, K: Integer;
  Next: TNode;
begin
  Result := Root;
  for I := 0 to Count - 1 do
  begin
    K := Result.Dict.Find(Key[I]);
    if K < 0 then
    begin
      Next := TNode.CreateTable;
      Result.Dict.Add(Key[I], Next);
      Result := Next;
      Continue;
    end;
    Result := TNode(Result.Dict.Values[K]);
    { the last table of an array is the open one }
    if AccessLists and (Result.List <> nil) then
      Result := TNode(Result.List.Last);
    if Result.Dict = nil then
      raise ENestError.Create('There is no nest behind this key');
  end;
end;

procedure AppendNestToList(Root: TNode; const Key: TStringArray);
var
  Cont, Node: TNode;
  K: Integer;
begin
  Cont := GetOrCreateNest(Root, Key, High(Key));
  K := Cont.Dict.Find(Key[High(Key)]);
  if K >= 0 then
  begin
    Node := TNode(Cont.Dict.Values[K]);
    if Node.List = nil then
      raise ENestError.Create(
        'An object other than list found behind this key');
  end
  else
  begin
    Node := TNode.CreateList;
    Cont.Dict.Add(Key[High(Key)], Node);
  end;
  Node.List.Add(TNode.CreateTable);
end;

{ ---- parser ---- }

type
  TCharSet = set of Char;

  { the state of loads(); Pos is the pos of the functions of _parser.py,
    but counts bytes from 1 }
  TParser = class
  private
    FSrc: string;
    FPos: Integer;
    { how many arrays and inline tables are open }
    FDepth: Integer;
    FData: TNode;
    FFlags: TFlags;
    FHeader: TStringArray;
    FParseFloat: TTomlParseFloat;
    FParseFloatMethod: TTomlParseFloatMethod;
    function Char0: Char;
    function StartsWith(const Sub: string): Boolean;
    procedure NextChars(Count: Integer);
    function Fail(const Msg: string): ETomllibError;
    procedure SkipChars(const Chars: TCharSet);
    function SkipUntil(const Expect: string; const ErrorOn: TCharSet;
      ErrorOnEof: Boolean): string;
    procedure SkipComment;
    procedure SkipCommentsAndArrayWs;
    procedure Enter;
    procedure CreateDictRule;
    procedure CreateListRule;
    procedure KeyValueRule;
    procedure ParseKeyValuePair(out Key: TStringArray;
      out Value: TTomlValue);
    function ParseKey: TStringArray;
    function ParseKeyPart: string;
    function ParseOneLineBasicStr: string;
    function ParseArray: TTomlValue;
    function ParseInlineTable: TTomlValue;
    function ParseBasicStrEscape(Multiline: Boolean): string;
    function ParseHexChar(HexLen: Integer): string;
    function ParseLiteralStr: string;
    function ParseMultilineStr(Literal: Boolean): string;
    function ParseBasicStr(Multiline: Boolean): string;
    function MatchDateTime(out Value: TTomlValue): Boolean;
    function MatchTime(P: Integer; out Size: Integer): Boolean;
    function MatchNumber(out Value: TTomlValue): Boolean;
    function CallParseFloat(const S: string): TTomlValue;
    function ParseValue: TTomlValue;
  public
    constructor Create(const S: string);
    destructor Destroy; override;
    function Loads: TTomlValue;
  end;

const
  { more than Python's stack takes, and less than that of a program }
  MAX_DEPTH = 1000;
  { sys.get_int_max_str_digits() }
  MAX_INT_DIGITS = 4300;

  ASCII_CTRL = [#0..#31, #127];
  { Neither of these sets include quotation mark or backslash. They are
    currently handled as separate cases in the parser functions. }
  ILLEGAL_BASIC_STR_CHARS = ASCII_CTRL - [#9];
  ILLEGAL_MULTILINE_BASIC_STR_CHARS = ASCII_CTRL - [#9, #10];
  ILLEGAL_COMMENT_CHARS = ILLEGAL_BASIC_STR_CHARS;

  TOML_WS = [' ', #9];
  TOML_WS_AND_NEWLINE = TOML_WS + [#10];
  DIGITS = ['0'..'9'];
  BARE_KEY_CHARS = ['a'..'z', 'A'..'Z', '0'..'9', '-', '_'];
  KEY_INITIAL_CHARS = BARE_KEY_CHARS + ['"', ''''];
  HEXDIGIT_CHARS = ['0'..'9', 'a'..'f', 'A'..'F'];

{ repr() of the tuple that a key is in Python }
function KeyRepr(const Key: TStringArray): string;
var
  I: Integer;
begin
  Result := '(';
  for I := 0 to High(Key) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + StringX.PythonReprStr(Key[I]);
  end;
  { a tuple of one }
  if Length(Key) = 1 then
    Result := Result + ',';
  Result := Result + ')';
end;

function NewValue(Kind: TTomlKind): TTomlValue;
begin
  Result := Default(TTomlValue);
  Result.Kind := Kind;
end;

{ int(): the digits, without a plus and underscores }
function MakeInt(Digits: string; Base: Integer): TTomlValue;
var
  Number: TBigNum;
  Negative: Boolean;
begin
  Digits := StringReplace(Digits, '_', '', [rfReplaceAll]);
  if (Digits <> '') and (Digits[1] = '+') then
    Delete(Digits, 1, 1);
  Negative := Digits[1] = '-';
  { only for decimal digits, as the other bases are quick }
  if (Base = 10) and (Length(Digits) - Ord(Negative) > MAX_INT_DIGITS) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.CreateFmt('Exceeds the limit (%d digits) for ' +
      'integer string conversion: value has %d digits; use ' +
      'sys.set_int_max_str_digits() to increase the limit',
      [MAX_INT_DIGITS, Length(Digits) - Ord(Negative)]);
  Number := BigNum.BigFromStringBase(Digits, Base);
  Result := NewValue(tkInt);
  Result.IntText := BigNum.BigToString(Number);
  Result.BigInt := not BigNum.BigTryToInt64(Number, Result.I);
  if Result.BigInt then
    if Negative then
      Result.I := Low(Int64)
    else
      Result.I := High(Int64);
end;

{ chr() as UTF-8 }
function CodePointText(Code: UInt32): string;
begin
  if Code < $80 then
    Result := Chr(Code)
  else if Code < $800 then
    Result := Chr($C0 or (Code shr 6)) + Chr($80 or (Code and $3F))
  else if Code < $10000 then
    Result := Chr($E0 or (Code shr 12)) + Chr($80 or ((Code shr 6) and $3F)) +
      Chr($80 or (Code and $3F))
  else
    Result := Chr($F0 or (Code shr 18)) +
      Chr($80 or ((Code shr 12) and $3F)) +
      Chr($80 or ((Code shr 6) and $3F)) + Chr($80 or (Code and $3F));
end;

constructor TParser.Create(const S: string);
begin
  inherited Create;
  { The spec allows converting "\r\n" to "\n", even in string literals.
    Let's do so to simplify parsing. }
  FSrc := StringReplace(S, #13#10, #10, [rfReplaceAll]);
  FPos := 1;
  FData := TNode.CreateTable;
  FFlags := TFlags.Create;
end;

destructor TParser.Destroy;
begin
  FData.Free;
  FFlags.Free;
  inherited Destroy;
end;

{ src[pos]; #0 at the end. A #0 of the text is no valid character anywhere,
  and the end is found by FPos where the two must be told apart. }
function TParser.Char0: Char;
begin
  if FPos <= Length(FSrc) then
    Result := FSrc[FPos]
  else
    Result := #0;
end;

{ src.startswith(sub, pos) }
function TParser.StartsWith(const Sub: string): Boolean;
var
  I: Integer;
begin
  if Length(FSrc) - FPos + 1 < Length(Sub) then
    Exit(False);
  for I := 1 to Length(Sub) do
    if FSrc[FPos + I - 1] <> Sub[I] then
      Exit(False);
  Result := True;
end;

{ pos += count, in characters }
procedure TParser.NextChars(Count: Integer);
begin
  while (Count > 0) and (FPos <= Length(FSrc)) do
  begin
    Inc(FPos);
    { the other bytes of a character }
    while (FPos <= Length(FSrc)) and (Ord(FSrc[FPos]) and $C0 = $80) do
      Inc(FPos);
    Dec(Count);
  end;
end;

{ suffixed_err: a TOMLDecodeError with the coordinates in the source }
function TParser.Fail(const Msg: string): ETomllibError;
var
  I, Line, Column: Integer;
begin
  if FPos > Length(FSrc) then
    Exit(ETomllibError.Create(Msg + ' (at end of document)'));
  Line := 1;
  Column := 1;
  for I := 1 to FPos - 1 do
    if FSrc[I] = #10 then
    begin
      Inc(Line);
      Column := 1;
    end
    { the first byte of each character }
    else if Ord(FSrc[I]) and $C0 <> $80 then
      Inc(Column);
  Result := ETomllibError.CreateFmt('%s (at line %d, column %d)',
    [Msg, Line, Column]);
end;

procedure TParser.SkipChars(const Chars: TCharSet);
begin
  while (FPos <= Length(FSrc)) and (FSrc[FPos] in Chars) do
    Inc(FPos);
end;

{ skip_until: the text up to Expect, which stays unread }
function TParser.SkipUntil(const Expect: string; const ErrorOn: TCharSet;
  ErrorOnEof: Boolean): string;
var
  Start, NewPos, I: Integer;
begin
  Start := FPos;
  NewPos := Pos(Expect, FSrc, FPos);
  if NewPos = 0 then
  begin
    NewPos := Length(FSrc) + 1;
    if ErrorOnEof then
    begin
      FPos := NewPos;
      raise Fail('Expected ' + StringX.PythonReprStr(Expect));
    end;
  end;
  for I := Start to NewPos - 1 do
    if FSrc[I] in ErrorOn then
    begin
      FPos := I;
      raise Fail('Found invalid character ' +
        StringX.PythonReprStr(FSrc[I]));
    end;
  FPos := NewPos;
  Result := Copy(FSrc, Start, NewPos - Start);
end;

procedure TParser.SkipComment;
begin
  if Char0 <> '#' then
    Exit;
  Inc(FPos);
  SkipUntil(#10, ILLEGAL_COMMENT_CHARS, False);
end;

procedure TParser.SkipCommentsAndArrayWs;
var
  PosBeforeSkip: Integer;
begin
  repeat
    PosBeforeSkip := FPos;
    SkipChars(TOML_WS_AND_NEWLINE);
    SkipComment;
  until FPos = PosBeforeSkip;
end;

{ one more array or inline table }
procedure TParser.Enter;
begin
  Inc(FDepth);
  if FDepth > MAX_DEPTH then
    raise Fail('Too many nested arrays and inline tables');
end;

function TParser.Loads: TTomlValue;
begin
  { Parse one statement at a time (typically means one line in TOML
    source) }
  repeat
    { 1. Skip line leading whitespace }
    SkipChars(TOML_WS);

    { 2. Parse rules. Skip trailing whitespace when applicable. }
    if FPos > Length(FSrc) then
      Break;
    if Char0 = #10 then
    begin
      Inc(FPos);
      Continue;
    end;
    if Char0 in KEY_INITIAL_CHARS then
    begin
      { key/value pair }
      KeyValueRule;
      SkipChars(TOML_WS);
    end
    else if Char0 = '[' then
    begin
      FFlags.FinalizePending;
      if StartsWith('[[') then
        { append dict to list (and move to its namespace) }
        CreateListRule
      else
        { create dict (and move to its namespace) }
        CreateDictRule;
      SkipChars(TOML_WS);
    end
    else if Char0 <> '#' then
      raise Fail('Invalid statement');

    { 3. Skip comment }
    SkipComment;

    { 4. Expect end of line or end of file }
    if FPos > Length(FSrc) then
      Break;
    if Char0 <> #10 then
      raise Fail('Expected newline or end of document after a statement');
    Inc(FPos);
  until False;
  Result := FData.Build;
end;

procedure TParser.CreateDictRule;
var
  Key: TStringArray;
begin
  { Skip "[" }
  Inc(FPos);
  SkipChars(TOML_WS);
  Key := ParseKey;

  if FFlags.IsSet(Key, tfExplicitNest) or FFlags.IsSet(Key, tfFrozen) then
    raise Fail('Cannot declare ' + KeyRepr(Key) + ' twice');
  FFlags.SetFlag(Key, tfExplicitNest, False);
  try
    GetOrCreateNest(FData, Key, Length(Key));
  except
    on E: ENestError do
      raise Fail('Cannot overwrite a value');
  end;

  if not StartsWith(']') then
    raise Fail('Expected '']'' at the end of a table declaration');
  Inc(FPos);
  FHeader := Key;
end;

procedure TParser.CreateListRule;
var
  Key: TStringArray;
begin
  { Skip "[[" }
  Inc(FPos, 2);
  SkipChars(TOML_WS);
  Key := ParseKey;

  if FFlags.IsSet(Key, tfFrozen) then
    raise Fail('Cannot mutate immutable namespace ' + KeyRepr(Key));
  { Free the namespace now that it points to another empty list item... }
  FFlags.UnsetAll(Key);
  { ...but this key precisely is still prohibited from table declaration }
  FFlags.SetFlag(Key, tfExplicitNest, False);
  try
    AppendNestToList(FData, Key);
  except
    on E: ENestError do
      raise Fail('Cannot overwrite a value');
  end;

  if not StartsWith(']]') then
    raise Fail('Expected '']]'' at the end of an array declaration');
  Inc(FPos, 2);
  FHeader := Key;
end;

procedure TParser.KeyValueRule;
var
  Key, Full, ContKey: TStringArray;
  Value: TTomlValue;
  Nest: TNode;
  I: Integer;
begin
  ParseKeyValuePair(Key, Value);
  { the names of the header, then those of the key }
  Full := Concat(FHeader, Key);

  for I := 1 to High(Key) do
  begin
    ContKey := Copy(Full, 0, Length(FHeader) + I);
    { Check that dotted key syntax does not redefine an existing table }
    if FFlags.IsSet(ContKey, tfExplicitNest) then
      raise Fail('Cannot redefine namespace ' + KeyRepr(ContKey));
    { Containers in the relative path can't be opened with the table
      syntax or dotted key/value syntax in following table sections. }
    FFlags.AddPending(ContKey);
  end;

  ContKey := Copy(Full, 0, High(Full));
  if FFlags.IsSet(ContKey, tfFrozen) then
    raise Fail('Cannot mutate immutable namespace ' + KeyRepr(ContKey));

  Nest := nil;
  try
    Nest := GetOrCreateNest(FData, ContKey, Length(ContKey));
  except
    on E: ENestError do
      raise Fail('Cannot overwrite a value');
  end;
  if Nest.Dict.Find(Key[High(Key)]) >= 0 then
    raise Fail('Cannot overwrite a value');
  { Mark inline table and array namespaces recursively immutable }
  if Value.Kind in [tkTable, tkArray] then
    FFlags.SetFlag(Full, tfFrozen, True);
  Nest.Dict.Add(Key[High(Key)], TNode.CreateValue(Value));
end;

procedure TParser.ParseKeyValuePair(out Key: TStringArray;
  out Value: TTomlValue);
begin
  Key := ParseKey;
  if Char0 <> '=' then
    raise Fail('Expected ''='' after a key in a key/value pair');
  Inc(FPos);
  SkipChars(TOML_WS);
  Value := ParseValue;
end;

function TParser.ParseKey: TStringArray;
begin
  Result := nil;
  repeat
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := ParseKeyPart;
    SkipChars(TOML_WS);
    if Char0 <> '.' then
      Exit;
    Inc(FPos);
    SkipChars(TOML_WS);
  until False;
end;

function TParser.ParseKeyPart: string;
var
  Start: Integer;
begin
  Start := FPos;
  if Char0 in BARE_KEY_CHARS then
  begin
    SkipChars(BARE_KEY_CHARS);
    Exit(Copy(FSrc, Start, FPos - Start));
  end;
  if Char0 = '''' then
    Exit(ParseLiteralStr);
  if Char0 = '"' then
    Exit(ParseOneLineBasicStr);
  raise Fail('Invalid initial character for a key part');
end;

function TParser.ParseOneLineBasicStr: string;
begin
  Inc(FPos);
  Result := ParseBasicStr(False);
end;

function TParser.ParseArray: TTomlValue;
var
  Count: Integer;
begin
  Inc(FPos);
  Enter;
  Result := NewValue(tkArray);
  Count := 0;
  SkipCommentsAndArrayWs;
  while Char0 <> ']' do
  begin
    if Count = Length(Result.Items) then
      SetLength(Result.Items, 2 * Count + 4);
    Result.Items[Count] := ParseValue;
    Inc(Count);
    SkipCommentsAndArrayWs;
    if Char0 = ']' then
      Break;
    if Char0 <> ',' then
      raise Fail('Unclosed array');
    Inc(FPos);
    { the last value may have a comma too }
    SkipCommentsAndArrayWs;
  end;
  SetLength(Result.Items, Count);
  Inc(FPos);
  Dec(FDepth);
end;

function TParser.ParseInlineTable: TTomlValue;
var
  Root, Nest: TNode;
  Flags: TFlags;
  Key: TStringArray;
  Value: TTomlValue;
begin
  Inc(FPos);
  Enter;
  Flags := nil;
  Root := TNode.CreateTable;
  try
    Flags := TFlags.Create;
    SkipChars(TOML_WS);
    if Char0 <> '}' then
      repeat
        ParseKeyValuePair(Key, Value);
        if Flags.IsSet(Key, tfFrozen) then
          raise Fail('Cannot mutate immutable namespace ' + KeyRepr(Key));
        Nest := nil;
        try
          Nest := GetOrCreateNest(Root, Key, High(Key), False);
        except
          on E: ENestError do
            raise Fail('Cannot overwrite a value');
        end;
        if Nest.Dict.Find(Key[High(Key)]) >= 0 then
          raise Fail('Duplicate inline table key ' +
            StringX.PythonReprStr(Key[High(Key)]));
        Nest.Dict.Add(Key[High(Key)], TNode.CreateValue(Value));
        SkipChars(TOML_WS);
        if Char0 = '}' then
          Break;
        if Char0 <> ',' then
          raise Fail('Unclosed inline table');
        if Value.Kind in [tkTable, tkArray] then
          Flags.SetFlag(Key, tfFrozen, True);
        Inc(FPos);
        SkipChars(TOML_WS);
      until False;
    Inc(FPos);
    Result := Root.Build;
  finally
    Flags.Free;
    Root.Free;
  end;
  Dec(FDepth);
end;

function TParser.ParseBasicStrEscape(Multiline: Boolean): string;
var
  Id: Char;
begin
  { the character after the backslash; #0 at the end of the text }
  Id := #0;
  if FPos < Length(FSrc) then
    Id := FSrc[FPos + 1];
  NextChars(2);
  if Multiline and (Id in TOML_WS_AND_NEWLINE) then
  begin
    { Skip whitespace until next non-whitespace character or end of the
      doc. Error if non-whitespace is found before newline. }
    if Id <> #10 then
    begin
      SkipChars(TOML_WS);
      if FPos > Length(FSrc) then
        Exit('');
      if Char0 <> #10 then
        raise Fail('Unescaped ''\'' in a string');
      Inc(FPos);
    end;
    SkipChars(TOML_WS_AND_NEWLINE);
    Exit('');
  end;
  case Id of
    'u': Result := ParseHexChar(4);
    'U': Result := ParseHexChar(8);
    'b': Result := #8;
    't': Result := #9;
    'n': Result := #10;
    'f': Result := #12;
    'r': Result := #13;
    '"', '\': Result := Id;
  else
    raise Fail('Unescaped ''\'' in a string');
  end;
end;

function TParser.ParseHexChar(HexLen: Integer): string;
var
  I: Integer;
  Code: UInt32;
begin
  for I := 0 to HexLen - 1 do
    if (FPos + I > Length(FSrc)) or not (FSrc[FPos + I] in HEXDIGIT_CHARS)
    then
      raise Fail('Invalid hex value');
  Code := UInt32(StrToInt64('$' + Copy(FSrc, FPos, HexLen)));
  Inc(FPos, HexLen);
  { half of a surrogate pair is no character }
  if ((Code >= $D800) and (Code <= $DFFF)) or (Code > $10FFFF) then
    raise Fail('Escaped character is not a Unicode scalar value');
  Result := CodePointText(Code);
end;

function TParser.ParseLiteralStr: string;
begin
  { Skip starting apostrophe }
  Inc(FPos);
  Result := SkipUntil('''', ILLEGAL_BASIC_STR_CHARS, True);
  { Skip ending apostrophe }
  Inc(FPos);
end;

function TParser.ParseMultilineStr(Literal: Boolean): string;
var
  Delim: Char;
  I: Integer;
begin
  Inc(FPos, 3);
  { a line end right after the quotes does not count }
  if Char0 = #10 then
    Inc(FPos);

  if Literal then
  begin
    Delim := '''';
    Result := SkipUntil('''''''', ILLEGAL_MULTILINE_BASIC_STR_CHARS, True);
    Inc(FPos, 3);
  end
  else
  begin
    Delim := '"';
    Result := ParseBasicStr(True);
  end;

  { Add at maximum two extra apostrophes/quotes if the end sequence is 4 or
    5 chars long instead of just 3. }
  for I := 1 to 2 do
    if Char0 = Delim then
    begin
      Result := Result + Delim;
      Inc(FPos);
    end
    else
      Break;
end;

function TParser.ParseBasicStr(Multiline: Boolean): string;
var
  ErrorOn: TCharSet;
  Start: Integer;
begin
  if Multiline then
    ErrorOn := ILLEGAL_MULTILINE_BASIC_STR_CHARS
  else
    ErrorOn := ILLEGAL_BASIC_STR_CHARS;
  Result := '';
  Start := FPos;
  repeat
    if FPos > Length(FSrc) then
      raise Fail('Unterminated string');
    if FSrc[FPos] = '"' then
    begin
      if not Multiline or StartsWith('"""') then
      begin
        Result := Result + Copy(FSrc, Start, FPos - Start);
        if Multiline then
          Inc(FPos, 3)
        else
          Inc(FPos);
        Exit;
      end;
      Inc(FPos);
    end
    else if FSrc[FPos] = '\' then
    begin
      Result := Result + Copy(FSrc, Start, FPos - Start);
      Result := Result + ParseBasicStrEscape(Multiline);
      Start := FPos;
    end
    else if FSrc[FPos] in ErrorOn then
      raise Fail('Illegal character ' + StringX.PythonReprStr(FSrc[FPos]))
    else
      Inc(FPos);
  until False;
end;

{ _TIME_RE_STR: hh:mm:ss and a fraction. Size is its length. }
function TParser.MatchTime(P: Integer; out Size: Integer): Boolean;
var
  I: Integer;

  function Two(At: Integer; const Tens: TCharSet): Boolean;
  begin
    Result := (FSrc[At] in Tens) and (FSrc[At + 1] in DIGITS);
  end;

begin
  Size := 0;
  Result := (P + 7 <= Length(FSrc)) and Two(P, ['0'..'2']) and
    ((FSrc[P] <> '2') or (FSrc[P + 1] <= '3')) and (FSrc[P + 2] = ':') and
    Two(P + 3, ['0'..'5']) and (FSrc[P + 5] = ':') and
    Two(P + 6, ['0'..'5']);
  if not Result then
    Exit;
  Size := 8;
  if (P + 9 <= Length(FSrc)) and (FSrc[P + 8] = '.') and
    (FSrc[P + 9] in DIGITS) then
  begin
    I := P + 9;
    while (I <= Length(FSrc)) and (FSrc[I] in DIGITS) do
      Inc(I);
    Size := I - P;
  end;
end;

{ RE_DATETIME and match_to_datetime }
function TParser.MatchDateTime(out Value: TTomlValue): Boolean;
const
  { year-month-day }
  Shape = '9999-99-99';
var
  I, P, Size, Year, Month, Day: Integer;
  Text: string;
begin
  Value := NewValue(tkDateTime);
  Result := False;
  if FPos + 9 > Length(FSrc) then
    Exit;
  for I := 1 to Length(Shape) do
    if (Shape[I] = '-') <> (FSrc[FPos + I - 1] = '-') then
      Exit
    else if (Shape[I] = '9') and not (FSrc[FPos + I - 1] in DIGITS) then
      Exit;
  Text := Copy(FSrc, FPos, 10);
  Year := StrToInt(Copy(Text, 1, 4));
  Month := StrToInt(Copy(Text, 6, 2));
  Day := StrToInt(Copy(Text, 9, 2));
  { the pattern knows nothing about how long a month is }
  if (Month < 1) or (Month > 12) or (Day < 1) or (Day > 31) then
    Exit;
  Result := True;
  P := FPos + 10;
  if (P <= Length(FSrc)) and (FSrc[P] in ['T', 't', ' ']) and
    MatchTime(P + 1, Size) then
  begin
    Text := Text + 'T' + Copy(FSrc, P + 1, Size);
    Inc(P, Size + 1);
    if P <= Length(FSrc) then
      if FSrc[P] in ['Z', 'z'] then
      begin
        Text := Text + 'Z';
        Inc(P);
      end
      else if (FSrc[P] in ['+', '-']) and (P + 5 <= Length(FSrc)) and
        (FSrc[P + 1] in ['0'..'2']) and (FSrc[P + 2] in DIGITS) and
        ((FSrc[P + 1] <> '2') or (FSrc[P + 2] <= '3')) and
        (FSrc[P + 3] = ':') and (FSrc[P + 4] in ['0'..'5']) and
        (FSrc[P + 5] in DIGITS) then
      begin
        Text := Text + Copy(FSrc, P, 6);
        Inc(P, 6);
      end;
  end;
  { datetime() has no year 0 }
  if (Year < 1) or (Day > SysUtils.MonthDays[IsLeapYear(Year)][Month]) then
    raise Fail('Invalid date or datetime');
  Value.S := Text;
  FPos := P;
end;

{ RE_NUMBER and match_to_number }
function TParser.MatchNumber(out Value: TTomlValue): Boolean;
var
  P, IntEnd: Integer;

  { digits with single underscores between them; False without any }
  function Run(const Digits: TCharSet): Boolean;
  begin
    Result := (P <= Length(FSrc)) and (FSrc[P] in Digits);
    if not Result then
      Exit;
    Inc(P);
    while (P <= Length(FSrc)) and ((FSrc[P] in Digits) or
      ((FSrc[P] = '_') and (P < Length(FSrc)) and (FSrc[P + 1] in Digits)))
    do
      Inc(P);
  end;

  { 0x, 0b and 0o }
  function Prefixed(Prefix: Char; const Digits: TCharSet; Base: Integer;
    out V: TTomlValue): Boolean;
  begin
    P := FPos + 2;
    Result := (P <= Length(FSrc)) and (FSrc[FPos] = '0') and
      (FSrc[FPos + 1] = Prefix) and Run(Digits);
    if not Result then
      Exit;
    V := MakeInt(Copy(FSrc, FPos + 2, P - FPos - 2), Base);
    FPos := P;
  end;

  { goes on over a part of a float if it is there }
  procedure Part(const Marks: TCharSet; Signed: Boolean);
  var
    Start: Integer;
  begin
    Start := P;
    if (P > Length(FSrc)) or not (FSrc[P] in Marks) then
      Exit;
    Inc(P);
    if Signed and (P <= Length(FSrc)) and (FSrc[P] in ['+', '-']) then
      Inc(P);
    if not Run(DIGITS) then
      P := Start;
  end;

begin
  Value := Default(TTomlValue);
  if Prefixed('x', HEXDIGIT_CHARS, 16, Value) or
    Prefixed('b', ['0', '1'], 2, Value) or
    Prefixed('o', ['0'..'7'], 8, Value) then
    Exit(True);
  P := FPos;
  if (P <= Length(FSrc)) and (FSrc[P] in ['+', '-']) then
    Inc(P);
  if (P <= Length(FSrc)) and (FSrc[P] = '0') then
    { nothing may follow a zero }
    Inc(P)
  else if not Run(DIGITS) then
    Exit(False);
  IntEnd := P;
  Part(['.'], False);
  Part(['e', 'E'], True);
  if P = IntEnd then
    Value := MakeInt(Copy(FSrc, FPos, P - FPos), 10)
  else
    Value := CallParseFloat(Copy(FSrc, FPos, P - FPos));
  FPos := P;
  Result := True;
end;

{ parse_float, made safe by make_safe_parse_float }
function TParser.CallParseFloat(const S: string): TTomlValue;
var
  Digits: string;
begin
  if Assigned(FParseFloat) then
    Result := FParseFloat(S)
  else if Assigned(FParseFloatMethod) then
    Result := FParseFloatMethod(S)
  else
  begin
    { float() }
    Result := NewValue(tkFloat);
    if Pos('inf', S) > 0 then
    begin
      if S[1] = '-' then
        Result.F := NegInfinity
      else
        Result.F := Infinity;
    end
    else if Pos('nan', S) > 0 then
      Result.F := NaN
    else
    begin
      Digits := StringReplace(S, '_', '', [rfReplaceAll]);
      if Digits[1] = '+' then
        Delete(Digits, 1, 1);
      Result.F := Json.PythonFloatParse(Digits);
    end;
    Exit;
  end;
  if Result.Kind in [tkTable, tkArray] then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('parse_float must not return dicts or lists');
end;

function TParser.ParseValue: TTomlValue;
var
  Size: Integer;
begin
  case Char0 of
    { Basic strings }
    '"':
      begin
        Result := NewValue(tkString);
        if StartsWith('"""') then
          Result.S := ParseMultilineStr(False)
        else
          Result.S := ParseOneLineBasicStr;
        Exit;
      end;
    { Literal strings }
    '''':
      begin
        Result := NewValue(tkString);
        if StartsWith('''''''') then
          Result.S := ParseMultilineStr(True)
        else
          Result.S := ParseLiteralStr;
        Exit;
      end;
    { Booleans }
    't':
      if StartsWith('true') then
      begin
        Result := NewValue(tkBool);
        Result.B := True;
        Inc(FPos, 4);
        Exit;
      end;
    'f':
      if StartsWith('false') then
      begin
        Result := NewValue(tkBool);
        Inc(FPos, 5);
        Exit;
      end;
    '[': Exit(ParseArray);
    '{': Exit(ParseInlineTable);
  end;

  { Dates and times }
  if MatchDateTime(Result) then
    Exit;
  if MatchTime(FPos, Size) then
  begin
    Result := NewValue(tkDateTime);
    Result.S := Copy(FSrc, FPos, Size);
    Inc(FPos, Size);
    Exit;
  end;

  { Integers and "normal" floats. This will greedily match any type starting
    with a decimal char, so needs to be located after handling of dates and
    times. }
  if MatchNumber(Result) then
    Exit;

  { Special floats }
  Size := 0;
  if StartsWith('inf') or StartsWith('nan') then
    Size := 3
  else if StartsWith('-inf') or StartsWith('+inf') or StartsWith('-nan') or
    StartsWith('+nan') then
    Size := 4;
  if Size = 0 then
    raise Fail('Invalid value');
  Result := CallParseFloat(Copy(FSrc, FPos, Size));
  Inc(FPos, Size);
end;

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

function DoLoads(const S: string; ParseFloat: TTomlParseFloat;
  Method: TTomlParseFloatMethod): TTomlValue;
var
  P: TParser;
begin
  { the text is checked before the parser sees it }
  ValidateUTF8(S);
  P := TParser.Create(S);
  try
    P.FParseFloat := ParseFloat;
    P.FParseFloatMethod := Method;
    Result := P.Loads;
  finally
    P.Free;
  end;
end;

function TomlLoads(const S: string): TTomlValue;
begin
  Result := DoLoads(S, nil, nil);
end;

function TomlLoads(const S: string; ParseFloat: TTomlParseFloat): TTomlValue;
begin
  Result := DoLoads(S, ParseFloat, nil);
end;

function TomlLoads(const S: string; ParseFloat: TTomlParseFloatMethod):
  TTomlValue;
begin
  Result := DoLoads(S, nil, ParseFloat);
end;

function TomlLoad(Stream: TStream; ParseFloat: TTomlParseFloat): TTomlValue;
var
  Text: string;
  Buf: array[0..8191] of Char;
  N, Size: Integer;
begin
  Text := '';
  Size := 0;
  repeat
    N := Stream.Read(Buf, SizeOf(Buf));
    if N <= 0 then
      Break;
    { twice as long, so that a big file is not copied again and again }
    if Size + N > Length(Text) then
      SetLength(Text, 2 * (Size + N));
    Move(Buf[0], Text[Size + 1], N);
    Inc(Size, N);
  until False;
  SetLength(Text, Size);
  Result := DoLoads(Text, ParseFloat, nil);
end;

function TomlLoad(Stream: TStream): TTomlValue;
begin
  Result := TomlLoad(Stream, nil);
end;

function TomlFloatText(const S: string): TTomlValue;
begin
  Result := NewValue(tkString);
  Result.S := S;
end;

end.
