unit CalendarLocale;

{ CalendarLocale - the parts of Python's calendar module that need the
  locale of the C library: LocaleTextCalendar, LocaleHTMLCalendar,
  different_locale and main(), the command line of "python -m calendar".

  Translated from CPython 3.12.13 Lib/calendar.py; the rest of the module
  is the Calendar unit, which needs no C library.

  Adaptations:
    - A locale is a string for the C library, or a TLocaleName of the
      Locale unit, which goes through its aliasing engine. '' is the user's
      default, as in Python; without a locale the constructors take
      _get_default_locale().
    - The names are UTF-8 whatever the encoding of the locale is. Python
      decodes them by LC_CTYPE, so a locale of another encoding than that
      one gives it surrogates.
    - Only the names of the weekdays and the months follow the locale, and
      only in these classes. In Python day_name and the like follow LC_TIME
      everywhere once a program has set it.
    - THTMLCalendar.FormatYearPage has the encodings of the Calendar unit;
      CalendarOutput writes text in all those of the Codecs unit.
    - different_locale is the context manager TDifferentLocale. LC_TIME is
      a setting of the whole process: do not format in several threads.

  See NOTICE.md. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Calendar, ContextLib, Locale;

type
  { different_locale: LC_TIME is another one between Enter and Exit }
  TDifferentLocale = class(TAbstractContextManager)
  private
    FLocale, FOldLocale: string;
    FEntered: Boolean;
  public
    constructor Create(const ALocale: string);
    function Enter: Pointer; override;
    function Exit(const Exc: TContextExcInfo): Boolean; override;
  end;

  { LocaleTextCalendar }
  TLocaleTextCalendar = class(TTextCalendar)
  private
    FLocale: string;
  public
    constructor Create(AFirstWeekday: Integer = 0); overload;
    constructor Create(AFirstWeekday: Integer; const ALocale: string);
      overload;
    constructor Create(AFirstWeekday: Integer; const ALocale: TLocaleName);
      overload;
    function FormatWeekday(Day, Width: Integer): string; override;
    function FormatMonthName(TheYear, TheMonth, Width: Integer;
      WithYear: Boolean = True): string; override;
    property Locale: string read FLocale;
  end;

  { LocaleHTMLCalendar }
  TLocaleHTMLCalendar = class(THTMLCalendar)
  private
    FLocale: string;
  public
    constructor Create(AFirstWeekday: Integer = 0); overload;
    constructor Create(AFirstWeekday: Integer; const ALocale: string);
      overload;
    constructor Create(AFirstWeekday: Integer; const ALocale: TLocaleName);
      overload;
    function FormatWeekday(Day: Integer): string; override;
    function FormatMonthName(TheYear, TheMonth: Integer;
      WithYear: Boolean = True): string; override;
    property Locale: string read FLocale;
  end;

{ the names of the weekday 0 to 6 and the month 1 to 12 in the current
  LC_TIME: strftime() with %A, %a and %B }
function LocaleDayName(Day: Integer): string;
function LocaleDayAbbr(Day: Integer): string;
function LocaleMonthName(Month: Integer): string;
{ _get_default_locale }
function GetDefaultTimeLocale: string;

{ What main() writes for these arguments, in the encoding they ask for.
  ThisYear is the year when they name none; 0 is that of today. A mistake
  is an EArgumentError of ArgParse, -h its EArgParseHelp. }
function CalendarOutput(const Args: array of string; ThisYear: Integer = 0):
  RawByteString;
{ main(): writes it to standard output, or a mistake to standard error and
  ends the program }
procedure CalendarMain(const Args: array of string);
procedure CalendarMain;

implementation

uses
  PyTypes, Json, ArgParse, Codecs, StringX;

{ ---- names ---- }

{$IFDEF WINDOWS}
type
  { struct tm }
  TTm = record
    Sec, Min, Hour, MDay, Mon, Year, WDay, YDay, IsDst: LongInt;
  end;

function c_wcsftime(Buffer: PWideChar; MaxSize: SizeUInt; Format: PWideChar;
  const Time: TTm): SizeUInt; cdecl; external 'ucrtbase.dll' name 'wcsftime';

function TimeName(const F: UnicodeString; WDay, Mon: Integer): string;
var
  Time: TTm;
  Buffer: array[0..255] of WideChar;
  N: SizeUInt;
begin
  { a day of January 2001, whose first is a Monday }
  FillChar(Time, SizeOf(Time), 0);
  { years count from 1900 }
  Time.Year := 101;
  Time.Mon := Mon;
  Time.MDay := 1;
  Time.WDay := WDay;
  N := c_wcsftime(@Buffer[0], Length(Buffer), PWideChar(F), Time);
  Result := UTF8Encode(Copy(UnicodeString(PWideChar(@Buffer[0])), 1, N));
  { the bytes are UTF-8 as in all strings of the library, and are not to be
    converted to the code page of Windows }
  SetCodePage(RawByteString(Result), DefaultSystemCodePage, False);
end;
{$ENDIF}

{ the index of a list of seven items, as in Python }
function DayIndex(Day: Integer): Integer;
begin
  { DOWNPORT: raise -> error code }
  { a negative index counts from the end }
  if (Day < -7) or (Day > 6) then
    raise ECalendarIndexError.Create('list index out of range');
  Result := (Day + 7) mod 7;
end;

{ C counts the days from Sunday }
function LocaleDayName(Day: Integer): string;
begin
  { Monday is 0 here, but 1 in C }
  Day := (DayIndex(Day) + 1) mod 7;
  {$IFDEF WINDOWS}
  Result := TimeName('%A', Day, 0);
  {$ELSE}
  Result := Locale.NlLangInfo(Locale.DAY_1 + Day);
  {$ENDIF}
end;

function LocaleDayAbbr(Day: Integer): string;
begin
  Day := (DayIndex(Day) + 1) mod 7;
  {$IFDEF WINDOWS}
  Result := TimeName('%a', Day, 0);
  {$ELSE}
  Result := Locale.NlLangInfo(Locale.ABDAY_1 + Day);
  {$ENDIF}
end;

function LocaleMonthName(Month: Integer): string;
begin
  if (Month < 1) or (Month > 12) then
    { DOWNPORT: raise -> error code }
    raise ECalendarIllegalMonthError.Create(Month);
  {$IFDEF WINDOWS}
  Result := TimeName('%B', 1, Month - 1);
  {$ELSE}
  Result := Locale.NlLangInfo(Locale.MON_1 + Month - 1);
  {$ENDIF}
end;

{ ---- different_locale ---- }

constructor TDifferentLocale.Create(const ALocale: string);
begin
  inherited Create;
  FLocale := ALocale;
end;

function TDifferentLocale.Enter: Pointer;
begin
  { only asks for the setting that is there now }
  FOldLocale := Locale.SetLocale(Locale.LC_TIME);
  FEntered := True;
  Locale.SetLocale(Locale.LC_TIME, FLocale);
  Result := nil;
end;

function TDifferentLocale.Exit(const Exc: TContextExcInfo): Boolean;
begin
  Result := False;
  if FEntered then
    { back to the setting from before }
    Locale.SetLocale(Locale.LC_TIME, FOldLocale);
end;

function GetDefaultTimeLocale: string;
var
  Default: TDifferentLocale;
begin
  { what the program has set itself }
  Result := Locale.SetLocale(Locale.LC_TIME);
  if Result <> 'C' then
    Exit;
  { The LC_TIME locale does not seem to be configured: get the user
    preferred locale. }
  Default := TDifferentLocale.Create('');
  { an empty name means the setting of the user }
  try
    Default.Enter;
    try
      Result := Locale.SetLocale(Locale.LC_TIME);
    finally
      Default.Exit(ContextLib.EmptyExcInfo);
    end;
  finally
    Default.Free;
  end;
end;

{ setlocale(LC_TIME, (language, encoding)) goes to the C library as this }
function LocaleText(const Name: TLocaleName): string;
begin
  Result := Locale.Normalize(Locale.BuildLocaleName(Name));
end;

type
  TNameKind = (nkDay, nkDayAbbr, nkMonth);

{ the name in the locale Loc }
function NameIn(const Loc: string; Kind: TNameKind; Index: Integer): string;
var
  Other: TDifferentLocale;
{ switch the locale only for this one name }
begin
  Other := TDifferentLocale.Create(Loc);
  try
    Other.Enter;
    try
      case Kind of
        nkDay: Result := LocaleDayName(Index);
        nkDayAbbr: Result := LocaleDayAbbr(Index);
      else
        Result := LocaleMonthName(Index);
      end;
    finally
      Other.Exit(ContextLib.EmptyExcInfo);
    end;
  finally
    Other.Free;
  end;
end;

{ ---- text ---- }

function CharCount(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    { the later bytes of a UTF-8 character start with the bits 10 and do not
      count }
    if Ord(S[I]) and $C0 <> $80 then
      Inc(Result);
end;

{ S[:Count] }
function FirstChars(const S: string; Count: Integer): string;
var
  I: Integer;
begin
  { a negative length counts from the end }
  if Count < 0 then
    Count := CharCount(S) + Count;
  I := 1;
  while I <= Length(S) do
  begin
    { a new character starts here }
    if Ord(S[I]) and $C0 <> $80 then
    begin
      if Count <= 0 then
        Break;
      Dec(Count);
    end;
    Inc(I);
  end;
  Result := Copy(S, 1, I - 1);
end;

{ S.center(Width) }
function Center(const S: string; Width: Integer): string;
var
  Margin, Left: Integer;
begin
  Margin := Width - CharCount(S);
  if Margin <= 0 then
    Exit(S);
  { an odd space goes to the left only when the width is odd too, as in Python
    }
  Left := Margin div 2 + (Margin and Width and 1);
  Result := StringOfChar(' ', Left) + S + StringOfChar(' ', Margin - Left);
end;

{ ---- TLocaleTextCalendar ---- }

constructor TLocaleTextCalendar.Create(AFirstWeekday: Integer);
begin
  { the locale of the user }
  Create(AFirstWeekday, GetDefaultTimeLocale);
end;

constructor TLocaleTextCalendar.Create(AFirstWeekday: Integer;
  const ALocale: string);
begin
  inherited Create(AFirstWeekday);
  FLocale := ALocale;
end;

constructor TLocaleTextCalendar.Create(AFirstWeekday: Integer;
  const ALocale: TLocaleName);
begin
  Create(AFirstWeekday, LocaleText(ALocale));
end;

function TLocaleTextCalendar.FormatWeekday(Day, Width: Integer): string;
begin
  { the long name only fits from 9 characters on }
  if Width >= 9 then
    Result := NameIn(FLocale, nkDay, Day)
  else
    Result := NameIn(FLocale, nkDayAbbr, Day);
  Result := Center(FirstChars(Result, Width), Width);
end;

function TLocaleTextCalendar.FormatMonthName(TheYear, TheMonth,
  Width: Integer; WithYear: Boolean): string;
begin
  Result := NameIn(FLocale, nkMonth, TheMonth);
  if WithYear then
    Result := Result + ' ' + IntToStr(TheYear);
  Result := Center(Result, Width);
end;

{ ---- TLocaleHTMLCalendar ---- }

constructor TLocaleHTMLCalendar.Create(AFirstWeekday: Integer);
begin
  Create(AFirstWeekday, GetDefaultTimeLocale);
end;

constructor TLocaleHTMLCalendar.Create(AFirstWeekday: Integer;
  const ALocale: string);
begin
  inherited Create(AFirstWeekday);
  FLocale := ALocale;
end;

constructor TLocaleHTMLCalendar.Create(AFirstWeekday: Integer;
  const ALocale: TLocaleName);
begin
  Create(AFirstWeekday, LocaleText(ALocale));
end;

function TLocaleHTMLCalendar.FormatWeekday(Day: Integer): string;
begin
  Result := '<th class="' + CssClassesWeekdayHead[DayIndex(Day)] + '">' +
    NameIn(FLocale, nkDayAbbr, Day) + '</th>';
end;

function TLocaleHTMLCalendar.FormatMonthName(TheYear, TheMonth: Integer;
  WithYear: Boolean): string;
begin
  Result := NameIn(FLocale, nkMonth, TheMonth);
  if WithYear then
    Result := Result + ' ' + IntToStr(TheYear);
  Result := '<tr><th colspan="7" class="' + CssClassMonthHead + '">' +
    Result + '</th></tr>';
end;

{ ---- main ---- }

function AddOption(Group: TActionsContainer; const Short, Long,
  Help: string; ArgType: TArgumentType = atString;
  const Default: string = ''): TArgument;
begin
  { a short and a long name for each option }
  Result := Group.AddArgument([Short, Long]);
  Result.ArgType := ArgType;
  Result.HelpText := Help;
  if Default <> '' then
  begin
    Result.DefaultValue := Default;
    Result.DefaultSet := True;
  end;
end;

function MakeParser: TArgumentParser;
var
  TextGroup, HtmlGroup: TArgumentGroup;
  A: TArgument;
begin
  { the name of the program in the help text }
  Result := TArgumentParser.Create('calendar.py');
  { the groups only sort the options in the help text }
  TextGroup := Result.AddArgumentGroup('text only arguments');
  HtmlGroup := Result.AddArgumentGroup('html only arguments');
  AddOption(TextGroup, '-w', '--width',
    'width of date column (default 2)', atInteger, '2');
  AddOption(TextGroup, '-l', '--lines',
    'number of lines for each week (default 1)', atInteger, '1');
  AddOption(TextGroup, '-s', '--spacing',
    'spacing between months (default 6)', atInteger, '6');
  AddOption(TextGroup, '-m', '--months',
    'months per row (default 3)', atInteger, '3');
  AddOption(HtmlGroup, '-c', '--css', 'CSS to use for page', atString,
    'calendar.css');
  AddOption(Result, '-L', '--locale',
    'locale to use for month and weekday names');
  AddOption(Result, '-e', '--encoding', 'encoding to use for output');
  A := AddOption(Result, '-t', '--type', 'output type (text or html)',
    atString, 'text');
  A.Choices := ['text', 'html'];
  A := Result.AddArgument(['year']);
  { year and month may be left out }
  A.Nargs := anOptional;
  A.ArgType := atInteger;
  A.HelpText := 'year number';
  A := Result.AddArgument(['month']);
  A.Nargs := anOptional;
  A.ArgType := atInteger;
  A.HelpText := 'month number (1-12, text only)';
end;

function HtmlOutput(const Loc: TLocaleName; Year: Integer;
  const Css: string): RawByteString;
var
  Cal: THTMLCalendar;
begin
  { without a locale the English names are used }
  if Loc.Language <> '' then
    Cal := TLocaleHTMLCalendar.Create(0, Loc)
  else
    Cal := THTMLCalendar.Create;
  try
    Result := Cal.FormatYearPage(Year, 3, Css, True, Loc.Encoding);
  finally
    Cal.Free;
  end;
end;

function TextOutput(const Loc: TLocaleName; Year, Month: Integer;
  HasMonth: Boolean; Options: TParsedArguments): RawByteString;
var
  Cal: TTextCalendar;
  Data: TByteArray;
  W, L: Integer;
begin
  if Loc.Language <> '' then
    Cal := TLocaleTextCalendar.Create(0, Loc)
  else
    Cal := TTextCalendar.Create;
  try
    W := Options.GetInteger('width');
    L := Options.GetInteger('lines');
    { the check comes before anything is written }
    if HasMonth and ((Month < 1) or (Month > 12)) then
      { DOWNPORT: raise -> error code }
      raise ECalendarIllegalMonthError.Create(Month);
    if HasMonth then
      Result := Cal.FormatMonth(Year, Month, W, L)
    else
      Result := Cal.FormatYear(Year, W, L, Options.GetInteger('spacing'),
        Options.GetInteger('months'));
  finally
    Cal.Free;
  end;
  { no encoding given: the text stays UTF-8 }
  if Loc.Encoding = '' then
    Exit;
  Data := Codecs.CodecEncodeText(Result, Loc.Encoding);
  SetString(Result, PChar(Data), Length(Data));
end;

function CalendarOutput(const Args: array of string; ThisYear: Integer):
  RawByteString;
var
  Parser: TArgumentParser;
  Options: TParsedArguments;
  Loc: TLocaleName;
  List: TStringArray;
  Year, I: Integer;
  HasMonth: Boolean;
begin
  List := nil;
  SetLength(List, Length(Args));
  for I := 0 to High(Args) do
    List[I] := Args[I];
  Options := nil;
  Parser := MakeParser;
  try
    Options := Parser.ParseArgs(List);
    Loc.Language := Options.GetString('locale');
    Loc.Encoding := Options.GetString('encoding');
    { the text of the locale cannot be written without knowing its encoding }
    if (Loc.Language <> '') and (Loc.Encoding = '') then
      Parser.Error('if --locale is specified --encoding is required');
    HasMonth := Options.GetData('month').Kind <> jkNull;
    if Options.GetData('year').Kind = jkNull then
    begin
      { the year of today, unless the caller gave one }
      Year := ThisYear;
      if Year = 0 then
        Year := CurrentYear;
    end
    else
      Year := Options.GetInteger('year');
    if Options.GetString('type') <> 'html' then
      Result := TextOutput(Loc, Year, Options.GetInteger('month'), HasMonth,
        Options)
    else
    begin
      { the page always shows a whole year }
      if HasMonth then
        Parser.Error('incorrect number of arguments');
      Result := HtmlOutput(Loc, Year, Options.GetString('css'));
    end;
  finally
    Options.Free;
    Parser.Free;
  end;
end;

procedure CalendarMain(const Args: array of string);
var
  Text: RawByteString;
begin
  try
    Text := CalendarOutput(Args);
  except
    { the help text is normal output }
    on E: EArgParseHelp do
      Text := E.Message;
    on E: EArgumentError do
    begin
      { a wrong option: the message goes to the error output, and the exit
        code is 2 }
      Write(ErrOutput, E.StderrText);
      Halt(2);
    end;
  end;
  { write the bytes as they are }
  SetTextCodePage(Output, CP_NONE);
  Write(Text);
end;

procedure CalendarMain;
var
  Args: TStringArray;
  I: Integer;
begin
  Args := nil;
  SetLength(Args, ParamCount);
  for I := 1 to ParamCount do
    { parameter 0 is the program itself }
    Args[I - 1] := ParamStr(I);
  CalendarMain(Args);
end;

end.
