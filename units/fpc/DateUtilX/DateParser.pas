unit DateParser;

{ DateParser - Free Pascal port of dateutil.parser: dates and times as
  people write them, and ISO 8601.

  Translated from python-dateutil 4.0.0 (dateutil/parser/_parser.py and
  isoparser.py), Apache License 2.0 or 3-clause BSD license; see
  LICENSE-dateutil.txt and NOTICE.md.

    DT := DateParser.Parse('Thu Sep 25 10:36:28 2003');
    DT := DateParser.Parse('25/9/2003 at 10pm');
    DT := DateParser.IsoParse('2003-W39-4T10:36Z');

  What the text does not say comes from the default: today at midnight, or
  the one in the options. The options are a record: get one from Options,
  change its fields, and pass it to Parse.

  Another language, or other words, are a TParserInfo with other tables, or
  a class derived from it.

  Adaptations:
    - The keyword arguments are the record TParserOptions. DayFirst and
      YearFirst are poDefault there to take what the TParserInfo says.
    - tzinfos is an array of TTzAlias, or the function TzInfoFunc. A
      TTzAlias has a zone, a distance from UTC in seconds or a text for
      tzstr; TzAlias makes one from any of these.
    - fuzzy_with_tokens is ParseFuzzy.
    - A name of a zone that nobody knows gives the warning
      EUnknownTimezoneWarning through the unit Warnings, and a datetime
      without a zone, as in Python.
    - The names of the local zone are those of the unit TimeX, as they are
      those of the module time in Python.
    - A number beyond 10^18 counts as 10^18; that is out of range for any
      field, so that only the text of an error can show it.
  Down-port seams:
    - default parameter values -> explicit overloads
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, Warnings, DateTimeX, DateTimeTz, DateUtilX;

type
  { any text that is no date; ValueError in Python }
  EParserError = class(EDateUtilError);
  EUnknownTimezoneWarning = class(ERuntimeWarning);

  { what a name of a zone stands for }
  TTzAliasKind = (taNone, taZone, taOffset, taText);
  TTzAlias = record
    Name: string;
    Kind: TTzAliasKind;
    Zone: TTzInfo;
    Offset: Integer;
    Text: string;
  end;
  TTzAliasArray = array of TTzAlias;

  { Name is '' and Offset cNone where the text has none }
  TTzInfoFunc = function(const Name: string; Offset: Integer): TTzAlias;

  TParserOrder = (poDefault, poFalse, poTrue);

  TParserOptions = record
    { where the fields that the text lacks come from }
    HasDefault: Boolean;
    Default: TDateTimeTz;
    { gives a datetime without a zone }
    IgnoreTz: Boolean;
    TzInfos: TTzAliasArray;
    TzInfoFunc: TTzInfoFunc;
    { 01/05/09 begins with the day, or with the year }
    DayFirst, YearFirst: TParserOrder;
    { passes over words that are no part of a date }
    Fuzzy: Boolean;
  end;

  { the fields found in a text; cNone for what is missing }
  TParserResult = record
    Year, Month, Day, Weekday: Int64;
    Hour, Minute, Second, Microsecond: Int64;
    HasTzName: Boolean;
    TzName: string;
    TzOffset: Integer;
    AmPm: Integer;
    CenturySpecified: Boolean;
  end;

  TWordTable = array of TStringArray;

  { the words that the parser knows. The words of one meaning are one array;
    letters of either case do. }
  TParserInfo = class
  public
    { words with no meaning }
    JumpWords: TStringArray;
    WeekdayWords, MonthWords, HmsWords, AmPmWords: TWordTable;
    UtcZoneNames: TStringArray;
    { the "of" of "Jan of 01" }
    PertainWords: TStringArray;
    { the class attribute TZOFFSET }
    TzOffsets: TTzAliasArray;
    DayFirst, YearFirst: Boolean;
    { the year that two-digit years are near to }
    CurrentYear: Integer;
    constructor Create(ADayFirst: Boolean = False;
      AYearFirst: Boolean = False);
    function Jump(const Name: string): Boolean; virtual;
    { these three count from 0, and give cNone for other words }
    function Weekday(const Name: string): Integer; virtual;
    function Hms(const Name: string): Integer; virtual;
    function AmPm(const Name: string): Integer; virtual;
    { from 1 }
    function Month(const Name: string): Integer; virtual;
    function Pertain(const Name: string): Boolean; virtual;
    function UtcZone(const Name: string): Boolean; virtual;
    function TzOffset(const Name: string): Integer; virtual;
    { a two-digit year becomes one within 50 years of CurrentYear }
    function ConvertYear(Year: Int64;
      CenturySpecified: Boolean = False): Int64; virtual;
    function Validate(var Res: TParserResult): Boolean; virtual;
  end;

  { isoparser }
  TIsoParser = class
  private
    FSep: string;
  public
    { Sep is the only character between date and time that is taken; '' for
      any }
    constructor Create(const Sep: string = '');
    function IsoParse(const S: string): TDateTimeTz;
    function ParseIsoDate(const S: string): TDateRec;
    function ParseIsoTime(const S: string): TTimeTz;
    function ParseTzStr(const S: string; ZeroAsUtc: Boolean = True): TTzInfo;
  end;

{ the options that Python has without any argument }
function Options: TParserOptions;
{ Options with this default }
function OptionsFrom(const Default: TDateTimeTz): TParserOptions;

function TzAlias(const Name: string; Zone: TTzInfo): TTzAlias; overload;
function TzAlias(const Name: string; Offset: Integer): TTzAlias; overload;
function TzAlias(const Name, Text: string): TTzAlias; overload;

function Parse(const S: string): TDateTimeTz; overload;
function Parse(const S: string; const Opts: TParserOptions;
  Info: TParserInfo = nil): TDateTimeTz; overload;
{ finds the date in a sentence; Skipped has the parts that were passed
  over }
function ParseFuzzy(const S: string; out Skipped: TStringArray): TDateTimeTz;
  overload;
function ParseFuzzy(const S: string; out Skipped: TStringArray;
  const Opts: TParserOptions; Info: TParserInfo = nil): TDateTimeTz;
  overload;

{ isoparse }
function IsoParse(const S: string): TDateTimeTz;

{ _timelex.split: S in words, numbers and single characters }
function SplitTokens(const S: string): TStringArray;

implementation

uses
  PyErrors, PyStr, StringX, UnicodeDataX, TimeX, DateUtilTz;

const
  cHuge = Int64(1000000000000000000);

type
  { ValueError or IndexError inside the parser: the text is no date }
  EGiveUp = class(Exception);

procedure GiveUp;
begin
  raise EGiveUp.Create('');
end;

{ ---- the options ---- }

function Options: TParserOptions;
begin
  Result.HasDefault := False;
  Result.Default := DateTimeTz.Make(1, 1, 1);
  Result.IgnoreTz := False;
  Result.TzInfos := nil;
  Result.TzInfoFunc := nil;
  Result.DayFirst := poDefault;
  Result.YearFirst := poDefault;
  Result.Fuzzy := False;
end;

function OptionsFrom(const Default: TDateTimeTz): TParserOptions;
begin
  Result := Options;
  Result.HasDefault := True;
  Result.Default := Default;
end;

function MakeAlias(const Name: string; Kind: TTzAliasKind): TTzAlias;
begin
  Result.Name := Name;
  Result.Kind := Kind;
  Result.Zone := nil;
  Result.Offset := 0;
  Result.Text := '';
end;

function TzAlias(const Name: string; Zone: TTzInfo): TTzAlias;
begin
  if Zone = nil then
    Exit(MakeAlias(Name, taNone));
  Result := MakeAlias(Name, taZone);
  Result.Zone := Zone;
end;

function TzAlias(const Name: string; Offset: Integer): TTzAlias;
begin
  Result := MakeAlias(Name, taOffset);
  Result.Offset := Offset;
end;

function TzAlias(const Name, Text: string): TTzAlias;
begin
  Result := MakeAlias(Name, taText);
  Result.Text := Text;
end;

{ ---- _timelex ---- }

type
  TLetterKind = (lkWord, lkNumber, lkSpace, lkOther);

function KindOf(const C: string): TLetterKind;
begin
  if Length(C) = 1 then
    case C[1] of
      'a'..'z', 'A'..'Z': Exit(lkWord);
      '0'..'9': Exit(lkNumber);
      #9..#13, #28..#32: Exit(lkSpace);
      else Exit(lkOther);
    end;
  if PyStr.IsAlpha(C) then
    Result := lkWord
  else if PyStr.IsDigit(C) then
    Result := lkNumber
  else if PyStr.IsSpace(C) then
    Result := lkSpace
  else
    Result := lkOther;
end;

procedure Append(var List: TStringArray; const S: string);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)] := S;
end;

{ a token with dots goes into its parts: re.split('([.,])', Token) }
procedure AppendParts(var List: TStringArray; const Token: string);
var
  I, Start: Integer;
begin
  Start := 1;
  for I := 1 to Length(Token) do
    if Token[I] in ['.', ','] then
    begin
      if I > Start then
        Append(List, Copy(Token, Start, I - Start));
      Append(List, Token[I]);
      Start := I + 1;
    end;
  if Start <= Length(Token) then
    Append(List, Copy(Token, Start, Length(Token)));
end;

function SplitTokens(const S: string): TStringArray;
type
  TState = (stNone, stWord, stNumber, stWordDot, stNumberDot);
var
  Chars: TStringArray;
  P, Count, Dots: Integer;
  State: TState;
  Token, C, Last: string;
  SeenLetters: Boolean;
  Kind: TLetterKind;
begin
  Result := nil;
  Chars := PyStr.Chars(StringReplace(S, #0, '', [rfReplaceAll]));
  P := 0;
  while P < Length(Chars) do
  begin
    { First character of the token - determines if we're starting to parse a
      word, a number or something else. }
    Token := Chars[P];
    Kind := KindOf(Token);
    Inc(P);
    case Kind of
      lkWord: State := stWord;
      lkNumber: State := stNumber;
      else
      begin
        if Kind = lkSpace then
          Token := ' ';
        Append(Result, Token);
        Continue;
      end;
    end;
    SeenLetters := False;
    Last := Token;
    Count := 1;
    Dots := 0;
    while P < Length(Chars) do
    begin
      C := Chars[P];
      Kind := KindOf(C);
      { a letter that does not fit begins the next token }
      case State of
        stWord:
        begin
          SeenLetters := True;
          if C = '.' then
            State := stWordDot
          else if Kind <> lkWord then
            Break;
        end;
        stNumber:
          if (C = '.') or ((C = ',') and (Count >= 2)) then
            State := stNumberDot
          else if Kind <> lkNumber then
            Break;
        { If we've seen some letters and a dot separator, continue parsing,
          and the tokens will be broken up later. }
        stWordDot:
        begin
          SeenLetters := True;
          if (Kind = lkNumber) and (Last = '.') then
            State := stNumberDot
          else if (C <> '.') and (Kind <> lkWord) then
            Break;
        end;
        else
          if (Kind = lkWord) and (Last = '.') then
            State := stWordDot
          else if (C <> '.') and (Kind <> lkNumber) then
            Break;
      end;
      Token := Token + C;
      Last := C;
      Inc(Count);
      if C = '.' then
        Inc(Dots);
      Inc(P);
    end;
    if (State in [stWordDot, stNumberDot]) and (SeenLetters or (Dots > 1) or
      (Last = '.') or (Last = ',')) then
      AppendParts(Result, Token)
    else
    begin
      if (State = stNumberDot) and (Dots = 0) then
        Token := StringReplace(Token, ',', '.', [rfReplaceAll]);
      Append(Result, Token);
    end;
  end;
end;

{ ---- parserinfo ---- }

function WordRow(const Words: array of string): TStringArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Words));
  for I := 0 to High(Words) do
    Result[I] := Words[I];
end;

constructor TParserInfo.Create(ADayFirst: Boolean; AYearFirst: Boolean);
begin
  inherited Create;
  { m from a.m/p.m, t from ISO T separator }
  JumpWords := WordRow([' ', '.', ',', ';', '-', '/', '''', 'at', 'on',
    'and', 'ad', 'm', 't', 'of', 'st', 'nd', 'rd', 'th']);
  WeekdayWords := TWordTable.Create(WordRow(['Mon', 'Monday']),
    WordRow(['Tue', 'Tuesday']), WordRow(['Wed', 'Wednesday']),
    WordRow(['Thu', 'Thursday']), WordRow(['Fri', 'Friday']),
    WordRow(['Sat', 'Saturday']), WordRow(['Sun', 'Sunday']));
  MonthWords := TWordTable.Create(WordRow(['Jan', 'January']),
    WordRow(['Feb', 'February']), WordRow(['Mar', 'March']),
    WordRow(['Apr', 'April']), WordRow(['May']), WordRow(['Jun', 'June']),
    WordRow(['Jul', 'July']), WordRow(['Aug', 'August']),
    WordRow(['Sep', 'Sept', 'September']), WordRow(['Oct', 'October']),
    WordRow(['Nov', 'November']), WordRow(['Dec', 'December']));
  HmsWords := TWordTable.Create(WordRow(['h', 'hour', 'hours']),
    WordRow(['m', 'minute', 'minutes']),
    WordRow(['s', 'second', 'seconds']));
  AmPmWords := TWordTable.Create(WordRow(['am', 'a']),
    WordRow(['pm', 'p']));
  UtcZoneNames := WordRow(['UTC', 'GMT', 'Z', 'z']);
  PertainWords := WordRow(['of']);
  DayFirst := ADayFirst;
  YearFirst := AYearFirst;
  CurrentYear := TimeX.LocalTime.TmYear;
end;

function InWords(const Words: TStringArray; const Name: string): Boolean;
var
  I: Integer;
  Low: string;
begin
  Low := PyStr.Lower(Name);
  for I := 0 to High(Words) do
    if PyStr.Lower(Words[I]) = Low then
      Exit(True);
  Result := False;
end;

function RowOf(const Table: TWordTable; const Name: string): Integer;
begin
  { if a word is there twice, the last one counts, as in a dict }
  for Result := High(Table) downto 0 do
    if InWords(Table[Result], Name) then
      Exit;
  Result := cNone;
end;

function TParserInfo.Jump(const Name: string): Boolean;
begin
  Result := InWords(JumpWords, Name);
end;

function TParserInfo.Weekday(const Name: string): Integer;
begin
  Result := RowOf(WeekdayWords, Name);
end;

function TParserInfo.Hms(const Name: string): Integer;
begin
  Result := RowOf(HmsWords, Name);
end;

function TParserInfo.AmPm(const Name: string): Integer;
begin
  Result := RowOf(AmPmWords, Name);
end;

function TParserInfo.Month(const Name: string): Integer;
begin
  Result := RowOf(MonthWords, Name);
  if Result <> cNone then
    Inc(Result);
end;

function TParserInfo.Pertain(const Name: string): Boolean;
begin
  Result := InWords(PertainWords, Name);
end;

function TParserInfo.UtcZone(const Name: string): Boolean;
begin
  Result := InWords(UtcZoneNames, Name);
end;

function TParserInfo.TzOffset(const Name: string): Integer;
var
  I: Integer;
begin
  { the names are kept in small letters, so only such a name is found }
  if (Name = PyStr.Lower(Name)) and UtcZone(Name) then
    Exit(0);
  for I := 0 to High(TzOffsets) do
    if TzOffsets[I].Name = Name then
      Exit(TzOffsets[I].Offset);
  Result := cNone;
end;

function TParserInfo.ConvertYear(Year: Int64;
  CenturySpecified: Boolean): Int64;
begin
  Result := Year;
  if (Year < 100) and not CenturySpecified then
  begin
    { assume current century to start }
    Result := Year + CurrentYear div 100 * 100;
    if Result >= CurrentYear + 50 then       { if too far in future }
      Result := Result - 100
    else if Result < CurrentYear - 50 then   { if too far in past }
      Result := Result + 100;
  end;
end;

function TParserInfo.Validate(var Res: TParserResult): Boolean;
begin
  if Res.Year <> cNone then
    Res.Year := ConvertYear(Res.Year, Res.CenturySpecified);
  if ((Res.TzOffset = 0) and (Res.TzName = '')) or (Res.TzName = 'Z') or
    (Res.TzName = 'z') then
  begin
    Res.HasTzName := True;
    Res.TzName := 'UTC';
    Res.TzOffset := 0;
  end
  else if (Res.TzOffset <> 0) and (Res.TzName <> '') and
    UtcZone(Res.TzName) then
    Res.TzOffset := 0;
  Result := True;
end;

{ ---- numbers in tokens ---- }

{ a token of digits of any script, and dots, in the digits of ASCII }
function AsciiDigits(const S: string): string;
var
  I, D: Integer;
  Letters: TStringArray;
begin
  if PyStr.IsAscii(S) then
    Exit(S);
  Letters := PyStr.Chars(S);
  Result := '';
  for I := 0 to High(Letters) do
  begin
    if Letters[I] = '.' then
      D := -2
    else
      D := UnicodeDataX.Decimal(Letters[I], -1);
    if D = -1 then
      Exit(S);
    if D = -2 then
      Result := Result + '.'
    else
      Result := Result + IntToStr(D);
  end;
end;

function AllDigits(const S: string): Boolean;
var
  C: AnsiChar;
begin
  for C in S do
    if not (C in ['0'..'9']) then
      Exit(False);
  Result := S <> '';
end;

{ int(S) }
function ToInt(const S: string): Int64;
var
  C: AnsiChar;
begin
  if not AllDigits(S) then
    GiveUp;
  Result := 0;
  for C in S do
  begin
    Result := Result * 10 + Ord(C) - 48;
    if Result > cHuge then
      Exit(cHuge);
  end;
end;

type
  { a number of the text: digits, and maybe a dot and more digits }
  TDecimal = record
    Whole: Int64;
    { the digits after the dot }
    Fraction: string;
  end;

{ True for what float() takes; the names of infinity are numbers as well,
  which _to_decimal refuses later }
function IsNumber(const S: string): Boolean;
var
  Dot: Integer;
  Low: string;
begin
  if S[1] in ['0'..'9'] then
  begin
    Dot := Pos('.', S);
    if Dot = 0 then
      Exit(AllDigits(S));
    Exit(AllDigits(Copy(S, 1, Dot - 1)) and
      (AllDigits(Copy(S, Dot + 1, Length(S))) or (Dot = Length(S))));
  end;
  Low := LowerCase(S);
  Result := (Low = 'inf') or (Low = 'infinity') or (Low = 'nan');
end;

{ _to_decimal }
function ToDecimal(const S: string): TDecimal;
var
  Dot: Integer;
begin
  if not (S[1] in ['0'..'9']) or not IsNumber(S) then
    GiveUp;
  Dot := Pos('.', S);
  if Dot = 0 then
    Dot := Length(S) + 1;
  Result.Whole := ToInt(Copy(S, 1, Dot - 1));
  Result.Fraction := Copy(S, Dot + 1, Length(S));
end;

{ int(60 * (value % 1)); False if there is no remainder }
function Sixtieths(const Value: TDecimal; out Part: Integer): Boolean;
var
  I: Integer;
  Scale, F: Int64;
begin
  Result := False;
  Scale := 1;
  F := 0;
  for I := 1 to Length(Value.Fraction) do
  begin
    if Value.Fraction[I] <> '0' then
      Result := True;
    { more digits do not change the result }
    if I <= 16 then
    begin
      F := F * 10 + Ord(Value.Fraction[I]) - 48;
      Scale := Scale * 10;
    end;
  end;
  Part := F * 60 div Scale;
end;

{ ---- _ymd ---- }

type
  TYmd = record
    Items: array[0..7] of Int64;
    Count: Integer;
    CenturySpecified: Boolean;
    { which item is known to be which; -1 for none }
    D, M, Y: Integer;
  end;

  { parser._parse and what belongs to it }
  TTextParser = class
  private
    FInfo: TParserInfo;
    FFuzzy: Boolean;
    FTokens: TStringArray;
    { the tokens as they are in the text }
    FRaw: TStringArray;
    FSkipped: TIntArray;
    FYmd: TYmd;
    FRes: TParserResult;
    function Token(I: Integer): string;
    function TokenIs(I: Integer; const S: string): Boolean;
    function LengthOf(I: Integer): Integer;
    procedure AddYmd(Value: Int64; Kind: AnsiChar);
    procedure AddYmdText(const S: string; Kind: AnsiChar = ' ');
    function CouldBeDay(Value: Int64; Exact: Boolean): Boolean;
    procedure ResolveYmd(YearFirst, DayFirst: Boolean);
    function CouldBeTzName(I: Integer; HasOffset: Boolean): Boolean;
    function AmPmValid: Boolean;
    function AdjustAmPm(Hour: Int64; AmPm: Integer): Int64;
    procedure SetMinSec(const Value: TDecimal);
    procedure SetSeconds(const S: string);
    function FindHms(I: Integer): Integer;
    function ParseNumeric(I: Integer): Integer;
    procedure ParseMonth(var I: Integer; Month: Integer);
    procedure ParseOffset(var I: Integer);
    procedure ParseTokens;
  public
    constructor Create(Info: TParserInfo; Fuzzy: Boolean);
    function Parse(const S: string; YearFirst, DayFirst: Boolean): Boolean;
    function SkippedParts: TStringArray;
    property Res: TParserResult read FRes;
  end;

function EmptyResult: TParserResult;
begin
  Result.Year := cNone;
  Result.Month := cNone;
  Result.Day := cNone;
  Result.Weekday := cNone;
  Result.Hour := cNone;
  Result.Minute := cNone;
  Result.Second := cNone;
  Result.Microsecond := cNone;
  Result.HasTzName := False;
  Result.TzName := '';
  Result.TzOffset := cNone;
  Result.AmPm := cNone;
  Result.CenturySpecified := False;
end;

constructor TTextParser.Create(Info: TParserInfo; Fuzzy: Boolean);
begin
  inherited Create;
  FInfo := Info;
  FFuzzy := Fuzzy;
end;

function TTextParser.Token(I: Integer): string;
begin
  if I >= Length(FTokens) then
    GiveUp;
  Result := FTokens[I];
end;

function TTextParser.TokenIs(I: Integer; const S: string): Boolean;
begin
  Result := (I < Length(FTokens)) and (FTokens[I] = S);
end;

{ in letters }
function TTextParser.LengthOf(I: Integer): Integer;
begin
  Result := PyStr.Len(Token(I));
end;

{ Kind is Y, M, D or a space }
procedure TTextParser.AddYmd(Value: Int64; Kind: AnsiChar);
var
  Last: Integer;

  procedure SetIndex(var Index: Integer);
  begin
    { 'Month is already set' and so on }
    if Index >= 0 then
      GiveUp;
    Index := Last;
  end;

begin
  Last := FYmd.Count;
  { more than three are an error later on; this one is no more than that }
  if Last > High(FYmd.Items) then
    GiveUp;
  FYmd.Items[Last] := Value;
  Inc(FYmd.Count);
  case Kind of
    'M': SetIndex(FYmd.M);
    'D': SetIndex(FYmd.D);
    'Y': SetIndex(FYmd.Y);
  end;
end;

procedure TTextParser.AddYmdText(const S: string; Kind: AnsiChar);
begin
  if AllDigits(S) and (Length(S) > 2) then
  begin
    FYmd.CenturySpecified := True;
    Kind := 'Y';
  end;
  AddYmd(ToInt(S), Kind);
end;

{ Exact is False if the number has something behind the dot }
function TTextParser.CouldBeDay(Value: Int64; Exact: Boolean): Boolean;
var
  Limit: Integer;
  Month, Year: Int64;
begin
  if FYmd.D >= 0 then
    Exit(False);
  Limit := 31;
  if FYmd.M >= 0 then
  begin
    Month := FYmd.Items[FYmd.M];
    if (Month < 1) or (Month > 12) then
      GiveUp;
    { Be permissive, assume leap year }
    Year := 2000;
    if FYmd.Y >= 0 then
      Year := FYmd.Items[FYmd.Y];
    Limit := DateTimeX.DaysInMonth(Year mod 400 + 400, Month);
  end;
  Result := (Value >= 1) and ((Value < Limit) or ((Value = Limit) and Exact));
end;

procedure TTextParser.ResolveYmd(YearFirst, DayFirst: Boolean);
var
  N, Known, I, Other: Integer;
  A, B, C: Int64;

  procedure SetAll(Year, Month, Day: Int64);
  begin
    FRes.Year := Year;
    FRes.Month := Month;
    FRes.Day := Day;
  end;

begin
  N := FYmd.Count;
  Known := Ord(FYmd.Y >= 0) + Ord(FYmd.M >= 0) + Ord(FYmd.D >= 0);
  if (N = 3) and (Known = 2) then
  begin
    { we can back out the remaining stridx value }
    I := 3;
    if FYmd.Y >= 0 then
      Dec(I, FYmd.Y);
    if FYmd.M >= 0 then
      Dec(I, FYmd.M);
    if FYmd.D >= 0 then
      Dec(I, FYmd.D);
    if FYmd.Y < 0 then
      FYmd.Y := I
    else if FYmd.M < 0 then
      FYmd.M := I
    else
      FYmd.D := I;
    Known := 3;
  end;
  if (N = Known) and (N > 0) then
  begin
    if FYmd.Y >= 0 then
      FRes.Year := FYmd.Items[FYmd.Y];
    if FYmd.M >= 0 then
      FRes.Month := FYmd.Items[FYmd.M];
    if FYmd.D >= 0 then
      FRes.Day := FYmd.Items[FYmd.D];
    Exit;
  end;
  { More than three YMD values }
  if N > 3 then
    GiveUp;
  if N = 0 then
    Exit;
  A := FYmd.Items[0];
  B := FYmd.Items[1];
  C := FYmd.Items[2];
  if (N = 1) or ((N = 2) and (FYmd.M >= 0)) then
  begin
    { One member, or two members with a month string }
    Other := 0;
    if FYmd.M >= 0 then
    begin
      FRes.Month := FYmd.Items[FYmd.M];
      Other := (FYmd.M + N - 1) mod N;
    end;
    if (N > 1) or (FYmd.M < 0) then
      if FYmd.Items[Other] > 31 then
        FRes.Year := FYmd.Items[Other]
      else
        FRes.Day := FYmd.Items[Other];
  end
  else if N = 2 then
  begin
    { Two members with numbers }
    if A > 31 then                         { 99-01 }
      SetAll(A, B, cNone)
    else if B > 31 then                    { 01-99 }
      SetAll(B, A, cNone)
    else if DayFirst and (B <= 12) then    { 13-01 }
      SetAll(cNone, B, A)
    else                                   { 01-13 }
      SetAll(cNone, A, B);
  end
  else if FYmd.M = 0 then
  begin
    if B > 31 then                         { Apr-2003-25 }
      SetAll(B, A, C)
    else
      SetAll(C, A, B);
  end
  else if FYmd.M = 1 then
  begin
    if (A > 31) or (YearFirst and (C <= 31)) then   { 99-Jan-01 }
      SetAll(A, B, C)
    else
      { 01-Jan-01: Give precedence to day-first, since two-digit years is
        usually hand-written. }
      SetAll(C, B, A);
  end
  else if FYmd.M = 2 then
  begin
    if B > 31 then                         { 01-99-Jan }
      SetAll(B, C, A)
    else                                   { 99-01-Jan }
      SetAll(A, C, B);
  end
  else if (A > 31) or (FYmd.Y = 0) or
    (YearFirst and (B <= 12) and (C <= 31)) then
  begin
    { 99-01-01 }
    if DayFirst and (C <= 12) then
      SetAll(A, C, B)
    else
      SetAll(A, B, C);
  end
  else if (A > 12) or (DayFirst and (B <= 12)) then   { 13-01-01 }
    SetAll(C, B, A)
  else                                                { 01-13-01 }
    SetAll(C, A, B);
end;

function TTextParser.CouldBeTzName(I: Integer; HasOffset: Boolean): Boolean;
var
  S: string;
  C: AnsiChar;
  K: Integer;
begin
  if (FRes.Hour = cNone) or FRes.HasTzName or HasOffset or
    (LengthOf(I) > 5) then
    Exit(False);
  S := Token(I);
  for K := 0 to High(FInfo.UtcZoneNames) do
    if FInfo.UtcZoneNames[K] = S then
      Exit(True);
  for C in S do
    if not (C in ['A'..'Z']) then
      Exit(False);
  Result := True;
end;

{ For fuzzy parsing, 'a' or 'am' (both valid English words) may erroneously
  trigger the AM/PM flag. Deal with that here. }
function TTextParser.AmPmValid: Boolean;
begin
  Result := (FRes.Hour <> cNone) and (FRes.Hour >= 0) and (FRes.Hour <= 12);
  { No hour specified with AM or PM flag, or an invalid one for a 12-hour
    clock }
  if not Result and not FFuzzy then
    GiveUp;
  { If there's already an AM/PM flag, this one isn't one. }
  if FFuzzy and (FRes.AmPm <> cNone) then
    Result := False;
end;

function TTextParser.AdjustAmPm(Hour: Int64; AmPm: Integer): Int64;
begin
  Result := Hour;
  if (Hour < 12) and (AmPm = 1) then
    Result := Hour + 12
  else if (Hour = 12) and (AmPm = 0) then
    Result := 0;
end;

{ _parse_min_sec }
procedure TTextParser.SetMinSec(const Value: TDecimal);
var
  Part: Integer;
begin
  FRes.Minute := Value.Whole;
  if Sixtieths(Value, Part) then
    FRes.Second := Part
  else
    FRes.Second := cNone;
end;

{ _parsems: a I[.F] seconds value }
procedure TTextParser.SetSeconds(const S: string);
var
  Dot: Integer;
begin
  Dot := Pos('.', S);
  if Dot = 0 then
  begin
    FRes.Second := ToInt(S);
    FRes.Microsecond := 0;
  end
  else
  begin
    FRes.Second := ToInt(Copy(S, 1, Dot - 1));
    FRes.Microsecond := ToInt(Copy(Copy(S, Dot + 1, Length(S)) + '000000',
      1, 6));
  end;
end;

{ the token with the "h", "m" or "s" that belongs to the number I, or -1 }
function TTextParser.FindHms(I: Integer): Integer;
var
  N: Integer;
begin
  N := Length(FTokens);
  { There is an "h", "m", or "s" label following this token. We take assign
    the upcoming label to the current token. e.g. the "12" in 12h" }
  if (I + 1 < N) and (FInfo.Hms(FTokens[I + 1]) <> cNone) then
    Result := I + 1
  { There is a space and then an "h", "m", or "s" label. }
  else if (I + 2 < N) and (FTokens[I + 1] = ' ') and
    (FInfo.Hms(FTokens[I + 2]) <> cNone) then
    Result := I + 2
  { There is a "h", "m", or "s" preceding this token. Since neither of the
    previous cases was hit, there is no label following this token, so we use
    the previous label. e.g. the "04" in "12h04" }
  else if (I > 0) and (FInfo.Hms(FTokens[I - 1]) <> cNone) then
    Result := I - 1
  { If we are looking at the final token, we allow for a backward-looking
    check to skip over a space. }
  else if (I > 1) and (I = N - 1) and (FTokens[I - 1] = ' ') and
    (FInfo.Hms(FTokens[I - 2]) <> cNone) then
    Result := I - 2
  else
    Result := -1;
end;

{ _parse_numeric_token; gives the last token that it has used }
function TTextParser.ParseNumeric(I: Integer): Integer;
var
  S, Sep: string;
  Value: TDecimal;
  N, Size, HmsAt, Hms, Month, Part: Integer;
begin
  S := Token(I);
  Value := ToDecimal(S);
  Size := Length(S);
  N := Length(FTokens);
  Result := I;
  if (FYmd.Count = 3) and (Size in [2, 4]) and (FRes.Hour = cNone) and
    ((I + 1 >= N) or ((FTokens[I + 1] <> ':') and
    (FInfo.Hms(FTokens[I + 1]) = cNone))) then
  begin
    { 19990101T23[59] }
    FRes.Hour := ToInt(Copy(S, 1, 2));
    if Size = 4 then
      FRes.Minute := ToInt(Copy(S, 3, 2));
    Exit;
  end;
  if (Size = 6) or ((Size > 6) and (Pos('.', S) = 7)) then
  begin
    { YYMMDD or HHMMSS[.ss] }
    if (FYmd.Count = 0) and (Pos('.', S) = 0) then
    begin
      AddYmdText(Copy(S, 1, 2));
      AddYmdText(Copy(S, 3, 2));
      AddYmdText(Copy(S, 5, 2));
    end
    else
    begin
      { 19990101T235959[.59] }
      FRes.Hour := ToInt(Copy(S, 1, 2));
      FRes.Minute := ToInt(Copy(S, 3, 2));
      SetSeconds(Copy(S, 5, Size));
    end;
    Exit;
  end;
  if Size in [8, 12, 14] then
  begin
    { YYYYMMDD }
    AddYmdText(Copy(S, 1, 4), 'Y');
    AddYmdText(Copy(S, 5, 2));
    AddYmdText(Copy(S, 7, 2));
    if Size > 8 then
    begin
      FRes.Hour := ToInt(Copy(S, 9, 2));
      FRes.Minute := ToInt(Copy(S, 11, 2));
      if Size > 12 then
        FRes.Second := ToInt(Copy(S, 13, 2));
    end;
    Exit;
  end;
  HmsAt := FindHms(I);
  if HmsAt >= 0 then
  begin
    { HH[ ]h or MM[ ]m or SS[.ss][ ]s }
    Hms := FInfo.Hms(FTokens[HmsAt]);
    if HmsAt > I then
      Result := HmsAt
    else
      { Looking backwards, increment one. }
      Inc(Hms);
    case Hms of
      0:
      begin
        FRes.Hour := Value.Whole;
        if Sixtieths(Value, Part) then
          FRes.Minute := Part;
      end;
      1: SetMinSec(Value);
      2: SetSeconds(S);
    end;
    Exit;
  end;
  if (I + 2 < N) and (FTokens[I + 1] = ':') then
  begin
    { HH:MM[:SS[.ss]] }
    FRes.Hour := Value.Whole;
    SetMinSec(ToDecimal(FTokens[I + 2]));
    if (I + 4 < N) and (FTokens[I + 3] = ':') then
    begin
      SetSeconds(FTokens[I + 4]);
      Inc(Result, 2);
    end;
    Inc(Result, 2);
    Exit;
  end;
  if TokenIs(I + 1, '-') or TokenIs(I + 1, '/') or TokenIs(I + 1, '.') then
  begin
    Sep := FTokens[I + 1];
    AddYmdText(S);
    if (I + 2 < N) and not FInfo.Jump(FTokens[I + 2]) then
    begin
      if AllDigits(FTokens[I + 2]) then
        { 01-01[-01] }
        AddYmdText(FTokens[I + 2])
      else
      begin
        { 01-Jan[-01] }
        Month := FInfo.Month(FTokens[I + 2]);
        if Month = cNone then
          GiveUp;
        AddYmd(Month, 'M');
      end;
      if TokenIs(I + 3, Sep) then
      begin
        { We have three members }
        Month := FInfo.Month(Token(I + 4));
        if Month <> cNone then
          AddYmd(Month, 'M')
        else
          AddYmdText(FTokens[I + 4]);
        Inc(Result, 2);
      end;
      Inc(Result);
    end;
    Inc(Result);
    Exit;
  end;
  if (I + 1 >= N) or FInfo.Jump(FTokens[I + 1]) then
  begin
    if (I + 2 < N) and (FInfo.AmPm(FTokens[I + 2]) <> cNone) then
    begin
      { 12 am }
      FRes.Hour := AdjustAmPm(Value.Whole, FInfo.AmPm(FTokens[I + 2]));
      Inc(Result);
    end
    else
    begin
      { Year, month or day }
      if (Value.Whole > 100) or
        ((Value.Whole = 100) and Sixtieths(Value, Part)) then
      begin
        FYmd.CenturySpecified := True;
        AddYmd(Value.Whole, 'Y');
      end
      else
        AddYmd(Value.Whole, ' ');
    end;
    Inc(Result);
    Exit;
  end;
  if (FInfo.AmPm(FTokens[I + 1]) <> cNone) and (Value.Whole < 24) then
  begin
    { 12am }
    FRes.Hour := AdjustAmPm(Value.Whole, FInfo.AmPm(FTokens[I + 1]));
    Inc(Result);
    Exit;
  end;
  if CouldBeDay(Value.Whole, not Sixtieths(Value, Part)) then
    AddYmd(Value.Whole, ' ')
  else if not FFuzzy then
    GiveUp;
end;

procedure TTextParser.ParseMonth(var I: Integer; Month: Integer);
var
  Sep: string;
begin
  AddYmd(Month, 'M');
  if I + 1 >= Length(FTokens) then
    Exit;
  Sep := FTokens[I + 1];
  if (Sep = '-') or (Sep = '/') then
  begin
    { Jan-01[-99] }
    AddYmdText(Token(I + 2));
    if TokenIs(I + 3, Sep) then
    begin
      { Jan-01-99 }
      AddYmdText(Token(I + 4));
      Inc(I, 2);
    end;
    Inc(I, 2);
  end
  else if (I + 4 < Length(FTokens)) and (Sep = ' ') and
    TokenIs(I + 3, ' ') and FInfo.Pertain(FTokens[I + 2]) then
  begin
    { Jan of 01. In this case, 01 is clearly year }
    if AllDigits(FTokens[I + 4]) then
      { Convert it here to become unambiguous }
      AddYmdText(IntToStr(FInfo.ConvertYear(ToInt(FTokens[I + 4]))), 'Y');
    Inc(I, 4);
  end;
end;

{ a numbered timezone: -0300, -03:00, -[0]3, and maybe its name }
procedure TTextParser.ParseOffset(var I: Integer);
var
  Sign, Size: Integer;
  Hours, Minutes: Int64;
begin
  Sign := -1;
  if FTokens[I] = '+' then
    Sign := 1;
  Size := LengthOf(I + 1);
  Minutes := 0;
  Hours := 0;
  if Size = 4 then
  begin
    Hours := ToInt(Copy(FTokens[I + 1], 1, 2));
    Minutes := ToInt(Copy(FTokens[I + 1], 3, 2));
  end
  else if TokenIs(I + 2, ':') then
  begin
    Hours := ToInt(FTokens[I + 1]);
    Minutes := ToInt(Token(I + 3));
    Inc(I, 2);
  end
  else if Size <= 2 then
    Hours := ToInt(FTokens[I + 1])
  else
    GiveUp;
  { beyond any zone; the check of the zone gives the error }
  if Hours > 100000 then
    Hours := 100000;
  if Minutes > 100000 then
    Minutes := 100000;
  FRes.TzOffset := Sign * (Hours * 3600 + Minutes * 60);
  { Look for a timezone name between parenthesis: -0300 (BRST) }
  if (I + 5 < Length(FTokens)) and FInfo.Jump(FTokens[I + 2]) and
    (FTokens[I + 3] = '(') and (FTokens[I + 5] = ')') and
    (LengthOf(I + 4) >= 3) and CouldBeTzName(I + 4, False) then
  begin
    FRes.HasTzName := True;
    FRes.TzName := FTokens[I + 4];
    Inc(I, 4);
  end;
  Inc(I);
end;

procedure TTextParser.ParseTokens;
var
  I, Value: Integer;
begin
  I := 0;
  while I < Length(FTokens) do
  begin
    if IsNumber(FTokens[I]) then
      I := ParseNumeric(I)
    else if FInfo.Weekday(FTokens[I]) <> cNone then
      FRes.Weekday := FInfo.Weekday(FTokens[I])
    else if FInfo.Month(FTokens[I]) <> cNone then
      ParseMonth(I, FInfo.Month(FTokens[I]))
    else if FInfo.AmPm(FTokens[I]) <> cNone then
    begin
      Value := FInfo.AmPm(FTokens[I]);
      if AmPmValid then
      begin
        FRes.Hour := AdjustAmPm(FRes.Hour, Value);
        FRes.AmPm := Value;
      end
      else if FFuzzy then
        Insert(I, FSkipped, Length(FSkipped));
    end
    else if CouldBeTzName(I, FRes.TzOffset <> cNone) then
    begin
      FRes.HasTzName := True;
      FRes.TzName := FTokens[I];
      FRes.TzOffset := FInfo.TzOffset(FRes.TzName);
      { Check for something like GMT+3, or BRST+3. Notice that it doesn't
        mean "I am 3 hours after GMT", but "my time +3 is GMT". If found, we
        reverse the logic so that timezone parsing code will get it
        right. }
      if TokenIs(I + 1, '+') or TokenIs(I + 1, '-') then
      begin
        if FTokens[I + 1] = '+' then
          FTokens[I + 1] := '-'
        else
          FTokens[I + 1] := '+';
        FRaw[I + 1] := FTokens[I + 1];
        FRes.TzOffset := cNone;
        if FInfo.UtcZone(FRes.TzName) then
        begin
          { With something like GMT+3, the timezone is *not* GMT. }
          FRes.HasTzName := False;
          FRes.TzName := '';
        end;
      end;
    end
    else if (FRes.Hour <> cNone) and ((FTokens[I] = '+') or
      (FTokens[I] = '-')) then
      ParseOffset(I)
    else if FInfo.Jump(FTokens[I]) or FFuzzy then
      Insert(I, FSkipped, Length(FSkipped))
    else
      GiveUp;
    Inc(I);
  end;
end;

function TTextParser.Parse(const S: string; YearFirst,
  DayFirst: Boolean): Boolean;
var
  I: Integer;
begin
  FRaw := SplitTokens(S);
  FTokens := Copy(FRaw);
  for I := 0 to High(FTokens) do
    FTokens[I] := AsciiDigits(FTokens[I]);
  FSkipped := nil;
  FillChar(FYmd, SizeOf(FYmd), 0);
  FYmd.D := -1;
  FYmd.M := -1;
  FYmd.Y := -1;
  FRes := EmptyResult;
  try
    ParseTokens;
    { Process year/month/day }
    ResolveYmd(YearFirst, DayFirst);
  except
    on EGiveUp do
      Exit(False);
  end;
  FRes.CenturySpecified := FYmd.CenturySpecified;
  Result := FInfo.Validate(FRes);
end;

{ _recombine_skipped: tokens side by side become one text }
function TTextParser.SkippedParts: TStringArray;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(FSkipped) do
    if (I > 0) and (FSkipped[I] - 1 = FSkipped[I - 1]) then
      Result[High(Result)] := Result[High(Result)] + FRaw[FSkipped[I]]
    else
      Append(Result, FRaw[FSkipped[I]]);
end;

{ ---- parser.parse ---- }

{ a value for a field of a date, which Python takes as a C int }
procedure Take(var Field: Integer; Value: Int64);
begin
  if Value = cNone then
    Exit;
  if Value > High(Integer) then
    { DOWNPORT: raise -> error code }
    raise EPyOverflowError.Create(
      'Python int too large to convert to C int');
  Field := Value;
end;

{ _build_naive }
function BuildNaive(const Res: TParserResult;
  const Default: TDateTimeTz): TDateTimeTz;
var
  Year, Month: Int64;
  Limit: Integer;
  Day: TWeekday;
begin
  Result := Default;
  if Res.Day = cNone then
  begin
    { If the default day exceeds the last day of the month, fall back to the
      end of the month. }
    Year := Res.Year;
    if Year = cNone then
      Year := Default.Date.Year;
    Month := Res.Month;
    if Month = cNone then
      Month := Default.Date.Month;
    if (Month < 1) or (Month > 12) then
      { DOWNPORT: raise -> error code }
      raise EDateUtilError.CreateFmt('bad month number %d; must be 1-12',
        [Month]);
    Limit := DateTimeX.DaysInMonth(Year mod 400 + 400, Month);
    if Result.Date.Day > Limit then
      Result.Date.Day := Limit;
  end;
  Take(Result.Date.Year, Res.Year);
  Take(Result.Date.Month, Res.Month);
  Take(Result.Date.Day, Res.Day);
  Take(Result.Time.Hour, Res.Hour);
  Take(Result.Time.Minute, Res.Minute);
  Take(Result.Time.Second, Res.Second);
  Take(Result.Time.Microsecond, Res.Microsecond);
  DateTimeTz.Check(Result);
  if (Res.Weekday <> cNone) and ((Res.Day = cNone) or (Res.Day = 0)) then
  begin
    Day.Day := Res.Weekday;
    Day.N := 0;
    Result := DateUtilX.Add(Result, DateUtilX.OnWeekday(Day));
  end;
end;

{ tzname() = Name }
function HasTzName(const DT: TDateTimeTz; const Name: string): Boolean;
var
  Found: string;
begin
  Result := DateTimeTz.TzName(DT, Found) and (Found = Name);
end;

{ _assign_tzname: the second of two equal times, if that has the name }
function AssignTzName(const DT: TDateTimeTz;
  const Name: string): TDateTimeTz;
begin
  Result := DT;
  if HasTzName(DT, Name) then
    Exit;
  Result.Fold := 1;
  if not HasTzName(Result, Name) then
    Result.Fold := DT.Fold;
end;

function IsLocalName(const Name: string): Boolean;
var
  Names: TStringArray;
begin
  Names := TimeX.TzName;
  Result := (Name = Names[0]) or (Name = Names[1]);
end;

function ZoneOfAlias(const Alias: TTzAlias; const Name: string): TTzInfo;
begin
  case Alias.Kind of
    taZone: Result := Alias.Zone;
    taOffset: Result := DateUtilTz.TzOffset(Name, Alias.Offset);
    taText: Result := DateUtilTz.TzStr(Alias.Text);
    else Result := nil;
  end;
end;

{ _build_tzaware }
function BuildTzAware(const Naive: TDateTimeTz; const Res: TParserResult;
  const Opts: TParserOptions; Info: TParserInfo): TDateTimeTz;
var
  I: Integer;
  Utc: Boolean;
begin
  Result := Naive;
  if Opts.TzInfoFunc <> nil then
  begin
    Result.Tz := ZoneOfAlias(Opts.TzInfoFunc(Res.TzName, Res.TzOffset),
      Res.TzName);
    Exit(AssignTzName(Result, Res.TzName));
  end;
  if Res.HasTzName then
    { the last one counts, as in a dict }
    for I := High(Opts.TzInfos) downto 0 do
      if Opts.TzInfos[I].Name = Res.TzName then
      begin
        Result.Tz := ZoneOfAlias(Opts.TzInfos[I], Res.TzName);
        Exit(AssignTzName(Result, Res.TzName));
      end;
  if (Res.TzName <> '') and IsLocalName(Res.TzName) then
  begin
    Result.Tz := DateUtilTz.TzLocal;
    { Handle ambiguous local datetime }
    Result := AssignTzName(Result, Res.TzName);
    { This is mostly relevant for winter GMT zones parsed in the UK }
    if not HasTzName(Result, Res.TzName) then
    begin
      Utc := False;
      for I := 0 to High(Info.UtcZoneNames) do
        Utc := Utc or (Info.UtcZoneNames[I] = Res.TzName);
      if Utc then
        Result.Tz := DateUtilTz.TzUtc;
    end;
  end
  else if Res.TzOffset = 0 then
    Result.Tz := DateUtilTz.TzUtc
  else if Res.TzOffset <> cNone then
  begin
    if Res.HasTzName then
      Result.Tz := DateUtilTz.TzOffset(Res.TzName, Res.TzOffset)
    else
      Result.Tz := DateUtilTz.TzOffset(Res.TzOffset);
  end
  else if Res.TzName <> '' then
    { tz-like string was parsed but we don't know what to do with it }
    Warnings.Warn('tzname ' + Res.TzName + ' identified but not ' +
      'understood.  Pass `tzinfos` argument in order to correctly return a ' +
      'timezone-aware datetime.  In a future version, this will raise an ' +
      'exception.', EUnknownTimezoneWarning);
end;

{ True if the text had nothing of a date }
function IsEmpty(const Res: TParserResult): Boolean;
begin
  Result := (Res.Year = cNone) and (Res.Month = cNone) and
    (Res.Day = cNone) and (Res.Weekday = cNone) and (Res.Hour = cNone) and
    (Res.Minute = cNone) and (Res.Second = cNone) and
    (Res.Microsecond = cNone) and not Res.HasTzName and
    (Res.TzOffset = cNone) and (Res.AmPm = cNone);
end;

function Ordered(Order: TParserOrder; Default: Boolean): Boolean;
begin
  if Order = poDefault then
    Result := Default
  else
    Result := Order = poTrue;
end;

function DoParse(const S: string; const Opts: TParserOptions;
  Info: TParserInfo; Fuzzy: Boolean;
  out Skipped: TStringArray): TDateTimeTz;
var
  Parser: TTextParser;
  Own: TParserInfo;
  Default: TDateTimeTz;
begin
  Skipped := nil;
  Default := Opts.Default;
  if not Opts.HasDefault then
  begin
    Default := DateTimeTz.Now;
    Default.Time := DateTimeX.TimeMin;
    Default.Fold := 0;
  end;
  Own := nil;
  Parser := nil;
  try
    if Info = nil then
    begin
      Own := TParserInfo.Create;
      Info := Own;
    end;
    Parser := TTextParser.Create(Info, Fuzzy);
    if not Parser.Parse(S, Ordered(Opts.YearFirst, Info.YearFirst),
      Ordered(Opts.DayFirst, Info.DayFirst)) then
      { DOWNPORT: raise -> error code }
      raise EParserError.Create('Unknown string format: ' + S);
    if IsEmpty(Parser.Res) then
      { DOWNPORT: raise -> error code }
      raise EParserError.Create('String does not contain a date: ' + S);
    try
      Result := BuildNaive(Parser.Res, Default);
    except
      on E: EDateTimeError do
        { DOWNPORT: raise -> error code }
        raise EParserError.Create(E.Message + ': ' + S);
    end;
    if not Opts.IgnoreTz then
      Result := BuildTzAware(Result, Parser.Res, Opts, Info);
    Skipped := Parser.SkippedParts;
  finally
    Parser.Free;
    Own.Free;
  end;
end;

function Parse(const S: string): TDateTimeTz;
begin
  Result := Parse(S, Options);
end;

function Parse(const S: string; const Opts: TParserOptions;
  Info: TParserInfo): TDateTimeTz;
var
  Skipped: TStringArray;
begin
  Result := DoParse(S, Opts, Info, Opts.Fuzzy, Skipped);
end;

function ParseFuzzy(const S: string; out Skipped: TStringArray): TDateTimeTz;
begin
  Result := DoParse(S, Options, nil, True, Skipped);
end;

function ParseFuzzy(const S: string; out Skipped: TStringArray;
  const Opts: TParserOptions; Info: TParserInfo): TDateTimeTz;
begin
  Result := DoParse(S, Opts, Info, True, Skipped);
end;

{ ---- isoparser ---- }

procedure IsoError(const Msg: string);
begin
  { DOWNPORT: raise -> error code }
  raise EDateUtilError.Create(Msg);
end;

procedure CheckAscii(const S: string);
begin
  if not PyStr.IsAscii(S) then
    IsoError('ISO-8601 strings should contain only ASCII characters');
end;

{ N digits from Pos on, which counts from 0 }
function IsoDigits(const S: string; Pos, N: Integer): Integer;
var
  Part: string;
begin
  Part := Copy(S, Pos + 1, N);
  if (Length(Part) <> N) or not AllDigits(Part) then
    IsoError(Format('Expected %d digits, got %s', [N,
      StringX.PythonReprStr(Part)]));
  Result := StrToInt(Part);
end;

{ True if the character at Pos, which counts from 0, is C }
function IsAt(const S: string; Pos: Integer; C: AnsiChar): Boolean;
begin
  Result := (Pos < Length(S)) and (S[Pos + 1] = C);
end;

constructor TIsoParser.Create(const Sep: string);
begin
  inherited Create;
  if (Sep <> '') and ((Length(Sep) <> 1) or (Ord(Sep[1]) >= 128) or
    (Sep[1] in ['0'..'9'])) then
    IsoError('Separator must be a single, non-numeric ASCII character');
  FSep := Sep;
end;

function CommonIsoDate(const S: string; out D: TDateRec): Integer;
var
  HasSep: Boolean;
begin
  D.Month := 1;
  D.Day := 1;
  if Length(S) < 4 then
    IsoError('ISO string too short');
  { Year }
  D.Year := IsoDigits(S, 0, 4);
  Result := 4;
  if Result >= Length(S) then
    Exit;
  HasSep := IsAt(S, 4, '-');
  if HasSep then
    Inc(Result);
  { Month }
  if Length(S) - Result < 2 then
    IsoError('Invalid common month');
  D.Month := IsoDigits(S, Result, 2);
  Inc(Result, 2);
  if Result >= Length(S) then
  begin
    if HasSep then
      Exit;
    IsoError('Invalid ISO format');
  end;
  if HasSep then
  begin
    if not IsAt(S, Result, '-') then
      IsoError('Invalid separator in ISO string');
    Inc(Result);
  end;
  { Day }
  if Length(S) - Result < 2 then
    IsoError('Invalid common day');
  D.Day := IsoDigits(S, Result, 2);
  Inc(Result, 2);
end;

{ the inverse of isocalendar }
function WeekDate(Year, Week, Day: Integer): TDateRec;
var
  First: TDateRec;
begin
  if (Week < 1) or (Week > 53) then
    IsoError(Format('Invalid week: %d', [Week]));
  if (Day < 1) or (Day > 7) then
    IsoError(Format('Invalid weekday: %d', [Day]));
  { Week 1 always has January 4th in it }
  First := DateTimeX.DateCreate(Year, 1, 4);
  Result := DateTimeX.DateAddDays(First, (Week - 1) * 7 + Day - 1 -
    DateTimeX.DateWeekday(First));
end;

function UncommonIsoDate(const S: string; out D: TDateRec): Integer;
var
  Year, Week, Day: Integer;
  HasSep: Boolean;
begin
  if Length(S) < 4 then
    IsoError('ISO string too short');
  { All ISO formats start with the year }
  Year := IsoDigits(S, 0, 4);
  HasSep := IsAt(S, 4, '-');
  Result := 4 + Ord(HasSep);
  if IsAt(S, Result, 'W') then
  begin
    { YYYY-?Www-?D? }
    Week := IsoDigits(S, Result + 1, 2);
    Inc(Result, 3);
    Day := 1;
    if Length(S) > Result then
    begin
      if IsAt(S, Result, '-') <> HasSep then
        IsoError('Inconsistent use of dash separator');
      Inc(Result, Ord(HasSep));
      Day := IsoDigits(S, Result, 1);
      Inc(Result);
    end;
    D := WeekDate(Year, Week, Day);
  end
  else
  begin
    { YYYYDDD or YYYY-DDD }
    if Length(S) - Result < 3 then
      IsoError('Invalid ordinal day');
    Day := IsoDigits(S, Result, 3);
    Inc(Result, 3);
    if (Day < 1) or (Day > 365 + Ord(DateTimeX.IsLeapYear(Year))) then
      IsoError(Format('Invalid ordinal day %d for year %d', [Day, Year]));
    D := DateTimeX.DateAddDays(DateTimeX.DateCreate(Year, 1, 1), Day - 1);
  end;
end;

{ gives the position after the date }
function IsoDate(const S: string; out D: TDateRec): Integer;
begin
  try
    Result := CommonIsoDate(S, D);
  except
    on EDateTimeError do
      Result := UncommonIsoDate(S, D);
  end;
end;

function IsoZone(const S: string; ZeroAsUtc: Boolean): TTzInfo;
var
  Sign, Hours, Minutes, Pos: Integer;
begin
  if (S = 'Z') or (S = 'z') then
    Exit(DateUtilTz.TzUtc);
  if not (Length(S) in [3, 5, 6]) then
    IsoError('Time zone offset must be 1, 3, 5 or 6 characters');
  Sign := 1;
  if S[1] = '-' then
    Sign := -1
  else if S[1] <> '+' then
    IsoError('Time zone offset requires sign');
  Hours := IsoDigits(S, 1, 2);
  Minutes := 0;
  if Length(S) > 3 then
  begin
    Pos := 3 + Ord(S[4] = ':');
    if Length(S) <> Pos + 2 then
      IsoError('Invalid minutes in time zone offset');
    Minutes := IsoDigits(S, Pos, 2);
  end;
  if ZeroAsUtc and (Hours = 0) and (Minutes = 0) then
    Exit(DateUtilTz.TzUtc);
  if Minutes > 59 then
    IsoError('Invalid minutes in time zone offset');
  if Hours > 23 then
    IsoError('Invalid hours in time zone offset');
  Result := DateUtilTz.TzOffset(Sign * (Hours * 60 + Minutes) * 60);
end;

{ the hour may be 24 }
function IsoTime(const S: string): TTimeTz;
var
  Parts: array[0..3] of Integer;
  Pos, Comp, N: Integer;
  HasSep: Boolean;
  Digits: string;
begin
  FillChar(Parts, SizeOf(Parts), 0);
  Result.Tz := nil;
  Result.Fold := 0;
  Pos := 0;
  Comp := -1;
  if Length(S) < 2 then
    IsoError('ISO time too short');
  HasSep := False;
  while (Pos < Length(S)) and (Comp < 5) do
  begin
    Inc(Comp);
    if S[Pos + 1] in ['-', '+', 'Z', 'z'] then
    begin
      { Detect time zone boundary }
      Result.Tz := IsoZone(Copy(S, Pos + 1, Length(S)), True);
      Pos := Length(S);
      Break;
    end;
    if (Comp = 1) and IsAt(S, Pos, ':') then
    begin
      HasSep := True;
      Inc(Pos);
    end
    else if (Comp = 2) and HasSep then
    begin
      if not IsAt(S, Pos, ':') then
        IsoError('Inconsistent use of colon separator');
      Inc(Pos);
    end;
    if Comp < 3 then
    begin
      { Hour, minute, second }
      Parts[Comp] := IsoDigits(S, Pos, 2);
      Inc(Pos, 2);
    end
    else if (Comp = 3) and (IsAt(S, Pos, '.') or IsAt(S, Pos, ',')) then
    begin
      { Fraction of a second }
      N := 0;
      while (Pos + 1 + N < Length(S)) and (S[Pos + 2 + N] in
        ['0'..'9']) do
        Inc(N);
      if N = 0 then
        Continue;
      { Truncate to microseconds }
      Digits := Copy(Copy(S, Pos + 2, N) + '000000', 1, 6);
      Parts[3] := StrToInt(Digits);
      Inc(Pos, N + 1);
    end;
  end;
  if Pos < Length(S) then
    IsoError('Unused components in ISO string');
  { Standard supports 00:00 and 24:00 as representations of midnight }
  if (Parts[0] = 24) and ((Parts[1] <> 0) or (Parts[2] <> 0) or
    (Parts[3] <> 0)) then
    IsoError('Hour may only be 24 at 24:00:00.000');
  Result.Time.Hour := Parts[0];
  Result.Time.Minute := Parts[1];
  Result.Time.Second := Parts[2];
  Result.Time.Microsecond := Parts[3];
end;

function TIsoParser.IsoParse(const S: string): TDateTimeTz;
var
  Pos: Integer;
  Time: TTimeTz;
  NextDay: Boolean;
begin
  CheckAscii(S);
  Result := DateTimeTz.Make(1, 1, 1);
  Pos := IsoDate(S, Result.Date);
  NextDay := False;
  if Length(S) > Pos then
  begin
    if (FSep <> '') and not IsAt(S, Pos, FSep[1]) then
      IsoError('String contains unknown ISO components');
    Time := IsoTime(Copy(S, Pos + 2, Length(S)));
    NextDay := Time.Time.Hour = 24;
    if NextDay then
      Time.Time.Hour := 0;
    Result.Time := Time.Time;
    Result.Tz := Time.Tz;
  end;
  DateTimeTz.Check(Result);
  if NextDay then
    Result := DateTimeTz.Add(Result, DateTimeX.TimedeltaMake(1, 0, 0));
end;

function TIsoParser.ParseIsoDate(const S: string): TDateRec;
begin
  CheckAscii(S);
  if IsoDate(S, Result) < Length(S) then
    IsoError('String contains unknown ISO components: ' +
      StringX.PythonReprStr(S));
  { raises for a day that does not exist }
  Result := DateTimeX.DateCreate(Result.Year, Result.Month, Result.Day);
end;

function TIsoParser.ParseIsoTime(const S: string): TTimeTz;
begin
  CheckAscii(S);
  Result := IsoTime(S);
  if Result.Time.Hour = 24 then
    Result.Time.Hour := 0;
  DateTimeTz.Check(Result);
end;

function TIsoParser.ParseTzStr(const S: string;
  ZeroAsUtc: Boolean): TTzInfo;
begin
  CheckAscii(S);
  Result := IsoZone(S, ZeroAsUtc);
end;

function IsoParse(const S: string): TDateTimeTz;
var
  Parser: TIsoParser;
begin
  Parser := TIsoParser.Create;
  try
    Result := Parser.IsoParse(S);
  finally
    Parser.Free;
  end;
end;

end.
