unit Calendar;

{ Calendar - Free Pascal port of Python's calendar module.

  Transliterated from CPython 3.12 Lib/calendar.py (3.12 branch tip,
  matching CPython 3.12.13): IllegalMonthError/IllegalWeekdayError,
  the Month and Day constants, mdays, the day/month name tables,
  isleap, leapdays, weekday, monthrange, the Calendar data class
  (iterweekdays, itermonthdates, itermonthdays .. itermonthdays4,
  monthdates/days2/dayscalendar, yeardates/days2/dayscalendar),
  TextCalendar (formatday .. formatyear, prweek/prmonth/pryear),
  HTMLCalendar (formatday .. formatyearpage, with the CSS class
  attributes), the module-level interface over a shared TextCalendar
  (setfirstweekday, firstweekday, monthcalendar, prweek, week,
  weekheader, prmonth, month, calendar, prcal), format/formatstring,
  EPOCH and timegm.

  Weekdays are computed with a days-from-civil algorithm that matches
  datetime.date's proleptic Gregorian calendar, including weekday()'s
  year clamp outside 1..9999. Where calendar.py calls datetime.date,
  datetime's errors are reproduced: 'month must be in 1..12',
  'day is out of range for month', 'year %d is out of range'.

  Documented FPC adaptations (see NOTICE.md):
    - Generators are materialised into arrays; datetime.date values
      are ISO strings 'YYYY-MM-DD' (itermonthdates,
      monthdatescalendar, yeardatescalendar). Like datetime.date,
      they raise for dates outside years 1..9999.
    - Years are Integer (32-bit); timegm returns Int64.
    - day_name[i], day_abbr[i], month_name[i], month_abbr[i] are the
      functions DayName/DayAbbr/MonthName/MonthAbbr, with Python list
      indexing (negative indexes count from the end; out of range
      raises ECalendarIndexError 'list index out of range'). Names
      are the English C-locale names: the module reads them through
      strftime, so CPython follows the process LC_TIME locale.
    - LocaleTextCalendar, LocaleHTMLCalendar, different_locale and
      main(), the command line, are in the CalendarLocale unit, for
      they need the C library. The deprecated module attributes
      January and February are the constants JANUARY and FEBRUARY,
      as Pascal does not tell them apart.
    - IllegalMonthError derives from both ValueError and IndexError
      in CPython; ECalendarIllegalMonthError derives from
      ECalendarError (ValueError) only.
    - formatyearpage returns the encoded page as a RawByteString.
      Encodings: utf-8 (the default: sys.getdefaultencoding()),
      ascii and latin-1 under their common spellings, with
      xmlcharrefreplace; any other name raises ECalendarLookupError
      'unknown encoding: <name>'. The css argument None is HasCss
      False.
    - Module-level format(cols, ...) is PrintColumns (Format is the
      SysUtils function); calendar.month and calendar.calendar are
      FormatMonth and FormatYear (a function named Calendar would
      shadow this unit); week and weekheader keep their names.
    - FPC additions (no logic of their own): MonthCalendar,
      FormatMonth and FormatYear overloads with an explicit
      FirstWeekday argument, kept from the first version of this
      unit; they run on a fresh calendar instead of the module's
      shared one.
    - pr* functions write to standard output, as print() does.

  See NOTICE.md. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  { error = ValueError }
  ECalendarError = class(EArgumentException);
  ECalendarIllegalMonthError = class(ECalendarError)
  public
    Month: Integer;
    constructor Create(AMonth: Integer);
  end;
  ECalendarIllegalWeekdayError = class(ECalendarError)
  public
    Weekday: Integer;
    constructor Create(AWeekday: Integer);
  end;
  { IndexError (list indexing of the name tables) }
  ECalendarIndexError = class(EArgumentException);
  { LookupError (unknown encoding in formatyearpage) }
  ECalendarLookupError = class(EArgumentException);

  TMonthRange = record
    FirstWeekday: Integer;  { 0=Monday..6=Sunday }
    NumDays: Integer;
  end;

  TMonthDay2 = record
    Day: Integer;
    Weekday: Integer;
  end;

  TMonthDate3 = record
    Year, Month, Day: Integer;
  end;

  TMonthDate4 = record
    Year, Month, Day, Weekday: Integer;
  end;

  TMonthDay2Array = array of TMonthDay2;
  TMonthDate3Array = array of TMonthDate3;
  TMonthDate4Array = array of TMonthDate4;
  TIntMatrix = array of TIntArray;
  TDay2Matrix = array of array of TMonthDay2;
  TDateMatrix = array of TStringArray;
  { yeardays2calendar: rows of months }
  TMonthRow = array of TDay2Matrix;
  TYearRows = array of TMonthRow;
  { yeardayscalendar / yeardatescalendar }
  TYearDayRows = array of array of TIntMatrix;
  TYearDateRows = array of array of TDateMatrix;

const
  { class Month(IntEnum) }
  JANUARY = 1;
  FEBRUARY = 2;
  MARCH = 3;
  APRIL = 4;
  MAY = 5;
  JUNE = 6;
  JULY = 7;
  AUGUST = 8;
  SEPTEMBER = 9;
  OCTOBER = 10;
  NOVEMBER = 11;
  DECEMBER = 12;
  { class Day(IntEnum) }
  MONDAY = 0;
  TUESDAY = 1;
  WEDNESDAY = 2;
  THURSDAY = 3;
  FRIDAY = 4;
  SATURDAY = 5;
  SUNDAY = 6;

  { Number of days per month (except for February in leap years) }
  MDays: array[0..12] of Integer =
    (0, 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31);

  EPOCH = 1970;

function DayName(I: Integer): string;
function DayAbbr(I: Integer): string;
function MonthName(I: Integer): string;
function MonthAbbr(I: Integer): string;

function IsLeap(Year: Integer): Boolean;
function LeapDays(Y1, Y2: Integer): Integer;
function CalendarWeekday(Year, Month, Day: Integer): Integer;
function MonthRange(Year, Month: Integer): TMonthRange;

type
  TCalendar = class
  private
    FFirstWeekday: Integer;
    function GetFirstWeekday: Integer;
  public
    constructor Create(AFirstWeekday: Integer = 0); reintroduce;
    procedure SetFirstWeekday(Value: Integer);
    property FirstWeekday: Integer read GetFirstWeekday write SetFirstWeekday;
    function IterWeekdays: TIntArray;
    function IterMonthDates(Year, Month: Integer): TStringArray;
    function IterMonthDays(Year, Month: Integer): TIntArray;
    function IterMonthDays2(Year, Month: Integer): TMonthDay2Array;
    function IterMonthDays3(Year, Month: Integer): TMonthDate3Array;
    function IterMonthDays4(Year, Month: Integer): TMonthDate4Array;
    function MonthDatesCalendar(Year, Month: Integer): TDateMatrix;
    function MonthDays2Calendar(Year, Month: Integer): TDay2Matrix;
    function MonthDaysCalendar(Year, Month: Integer): TIntMatrix;
    function YearDatesCalendar(Year: Integer; Width: Integer = 3): TYearDateRows;
    function YearDays2Calendar(Year: Integer; Width: Integer = 3): TYearRows;
    function YearDaysCalendar(Year: Integer; Width: Integer = 3): TYearDayRows;
  end;

  TTextCalendar = class(TCalendar)
  public
    procedure PrWeek(const TheWeek: array of TMonthDay2; Width: Integer);
    function FormatDay(Day, Weekday, Width: Integer): string; virtual;
    function FormatWeek(const TheWeek: array of TMonthDay2;
      Width: Integer): string; virtual;
    function FormatWeekday(Day, Width: Integer): string; virtual;
    function FormatWeekHeader(Width: Integer): string; virtual;
    function FormatMonthName(TheYear, TheMonth, Width: Integer;
      WithYear: Boolean = True): string; virtual;
    procedure PrMonth(TheYear, TheMonth: Integer; W: Integer = 0;
      L: Integer = 0);
    function FormatMonth(TheYear, TheMonth: Integer; W: Integer = 0;
      L: Integer = 0): string; virtual;
    function FormatYear(TheYear: Integer; W: Integer = 2; L: Integer = 1;
      C: Integer = 6; M: Integer = 3): string; virtual;
    procedure PrYear(TheYear: Integer; W: Integer = 0; L: Integer = 0;
      C: Integer = 6; M: Integer = 3);
  end;

  THTMLCalendar = class(TCalendar)
  public
    { CSS classes for the day <td>s }
    CssClasses: array[0..6] of string;
    { CSS classes for the day <th>s }
    CssClassesWeekdayHead: array[0..6] of string;
    { CSS class for the days before and after current month }
    CssClassNoday: string;
    { CSS class for the month's head }
    CssClassMonthHead: string;
    { CSS class for the month }
    CssClassMonth: string;
    { CSS class for the year's table head }
    CssClassYearHead: string;
    { CSS class for the whole year table }
    CssClassYear: string;
    constructor Create(AFirstWeekday: Integer = 0);
    function FormatDay(Day, Weekday: Integer): string; virtual;
    function FormatWeek(const TheWeek: array of TMonthDay2): string; virtual;
    function FormatWeekday(Day: Integer): string; virtual;
    function FormatWeekHeader: string; virtual;
    function FormatMonthName(TheYear, TheMonth: Integer;
      WithYear: Boolean = True): string; virtual;
    function FormatMonth(TheYear, TheMonth: Integer;
      WithYear: Boolean = True): string; virtual;
    function FormatYear(TheYear: Integer; Width: Integer = 3): string; virtual;
    function FormatYearPage(TheYear: Integer; Width: Integer = 3;
      const Css: string = 'calendar.css'; HasCss: Boolean = True;
      const Encoding: string = ''): RawByteString;
  end;

{ Support for old module level interface (a shared TextCalendar) }
function FirstWeekday: Integer;
procedure SetFirstWeekday(AFirstWeekday: Integer);
function MonthCalendar(Year, Month: Integer): TIntMatrix; overload;
procedure PrWeek(const TheWeek: array of TMonthDay2; Width: Integer);
function Week(const TheWeek: array of TMonthDay2; Width: Integer): string;
function WeekHeader(Width: Integer): string;
procedure PrMonth(TheYear, TheMonth: Integer; W: Integer = 0; L: Integer = 0);
function FormatMonth(TheYear, TheMonth: Integer; W: Integer = 0;
  L: Integer = 0): string; overload;
function FormatYear(TheYear: Integer; W: Integer = 2; L: Integer = 1;
  C: Integer = 6; M: Integer = 3): string; overload;
procedure PrCal(TheYear: Integer; W: Integer = 0; L: Integer = 0;
  C: Integer = 6; M: Integer = 3);

{ Prints multi-column formatting for year calendars (format()) }
procedure PrintColumns(const Cols: array of string; ColWidth: Integer = 20;
  Spacing: Integer = 6);
{ Returns a string formatted from n strings, centered within n columns. }
function FormatString(const Cols: array of string; ColWidth: Integer = 20;
  Spacing: Integer = 6): string;

{ Unrelated but handy function to calculate Unix timestamp from GMT. }
function TimeGm(Year, Month, Day, Hour, Minute, Second: Integer): Int64;

{ FPC additions: explicit first weekday on a fresh calendar. }
function MonthCalendar(Year, Month, AFirstWeekday: Integer): TIntMatrix; overload;
function FormatMonth(Year, Month, W, L, AFirstWeekday: Integer): string; overload;
function FormatYear(Year, W, L, C, M, AFirstWeekday: Integer): string; overload;

implementation

const
  DayNamesLong: array[0..6] of string =
    ('Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday',
     'Sunday');
  DayNamesShort: array[0..6] of string =
    ('Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun');
  MonthNamesLong: array[0..12] of string =
    ('', 'January', 'February', 'March', 'April', 'May', 'June', 'July',
     'August', 'September', 'October', 'November', 'December');
  MonthNamesShort: array[0..12] of string =
    ('', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct',
     'Nov', 'Dec');

{ ---- helpers --------------------------------------------------------- }

function FloorDiv(A, B: Integer): Integer;
begin
  Result := A div B;
  { div cuts towards zero, Python rounds down }
  if ((A mod B) <> 0) and ((A < 0) <> (B < 0)) then
    Dec(Result);
end;

function FloorMod(A, B: Integer): Integer;
begin
  Result := A - FloorDiv(A, B) * B;
end;

function MinInt(A, B: Integer): Integer;
begin
  if A < B then
    Result := A
  else
    Result := B;
end;

function MaxInt2(A, B: Integer): Integer;
begin
  if A > B then
    Result := A
  else
    Result := B;
end;

{ str.center }
function CenterStr(const S: string; Width: Integer): string;
var
  Marg, Left: Integer;
begin
  if Length(S) >= Width then
    Exit(S);
  Marg := Width - Length(S);
  { an odd space goes to the left only when the width is odd too, as in Python
    }
  Left := Marg div 2 + (Marg and Width and 1);
  Result := StringOfChar(' ', Left) + S + StringOfChar(' ', Marg - Left);
end;

{ str.rstrip() for the ASCII text this module produces }
function RStripStr(const S: string): string;
var
  E: Integer;
begin
  E := Length(S);
  while (E > 0) and (S[E] in [' ', #9, #10, #11, #12, #13]) do
    Dec(E);
  Result := Copy(S, 1, E);
end;

{ s[:n] }
function SliceTo(const S: string; N: Integer): string;
begin
  { a negative length counts from the end }
  if N < 0 then
    N := MaxInt2(0, Length(S) + N);
  Result := Copy(S, 1, N);
end;

{ '\n' * n }
function Newlines(N: Integer): string;
begin
  if N > 0 then
    Result := StringOfChar(#10, N)
  else
    Result := '';
end;

{ Python list indexing of a table of Count entries. }
function ListIndex(I, Count: Integer): Integer;
begin
  { -1 is the last entry }
  if I < 0 then
    Result := I + Count
  else
    Result := I;
  if (Result < 0) or (Result >= Count) then
    raise ECalendarIndexError.Create('list index out of range');
end;

{ ---- exceptions ------------------------------------------------------ }

constructor ECalendarIllegalMonthError.Create(AMonth: Integer);
begin
  inherited CreateFmt('bad month number %d; must be 1-12', [AMonth]);
  Month := AMonth;
end;

constructor ECalendarIllegalWeekdayError.Create(AWeekday: Integer);
begin
  inherited CreateFmt(
    'bad weekday number %d; must be 0 (Monday) to 6 (Sunday)', [AWeekday]);
  Weekday := AWeekday;
end;

{ ---- names ----------------------------------------------------------- }

function DayName(I: Integer): string;
begin
  Result := DayNamesLong[ListIndex(I, 7)];
end;

function DayAbbr(I: Integer): string;
begin
  Result := DayNamesShort[ListIndex(I, 7)];
end;

function MonthName(I: Integer): string;
begin
  Result := MonthNamesLong[ListIndex(I, 13)];
end;

function MonthAbbr(I: Integer): string;
begin
  Result := MonthNamesShort[ListIndex(I, 13)];
end;

{ ---- datetime.date stand-ins ----------------------------------------- }

function DaysFromCivil(Y, M, D: Integer): Int64;
var
  Era, Yoe, Doy, Doe, Mp: Int64;
  YY: Int64;
begin
  { let the year begin in March, so that the leap day is its last day }
  YY := Y;
  if M <= 2 then
    Dec(YY);
  { a period of 400 years always has the same number of days }
  if YY >= 0 then
    Era := YY div 400
  else
    Era := (YY - 399) div 400;
  Yoe := YY - Era * 400;
  { the month counted from March }
  if M > 2 then
    Mp := M - 3
  else
    Mp := M + 9;
  { the days before the month: 153 days in every five months }
  Doy := (153 * Mp + 2) div 5 + D - 1;
  { the day in the period, with the leap days }
  Doe := Yoe * 365 + Yoe div 4 - Yoe div 100 + Doy;
  { the period has 146,097 days; 719,468 days lie before 1970-01-01 }
  Result := Era * 146097 + Doe - 719468;
end;

function MonthLen(Year, Month: Integer): Integer;
begin
  Result := MDays[Month];
  if (Month = FEBRUARY) and IsLeap(Year) then
    Inc(Result);
end;

{ The argument checks of datetime.date(year, month, day). }
procedure CheckDate(Year, Month, Day: Integer);
begin
  if (Year < 1) or (Year > 9999) then
    raise ECalendarError.CreateFmt('year %d is out of range', [Year]);
  if (Month < 1) or (Month > 12) then
    raise ECalendarError.Create('month must be in 1..12');
  if (Day < 1) or (Day > MonthLen(Year, Month)) then
    raise ECalendarError.Create('day is out of range for month');
end;

{ ---- module functions ------------------------------------------------ }

function IsLeap(Year: Integer): Boolean;
begin
  Result := (Year mod 4 = 0) and ((Year mod 100 <> 0) or (Year mod 400 = 0));
end;

function LeapDays(Y1, Y2: Integer): Integer;
begin
  { both years do not count themselves }
  Dec(Y1);
  Dec(Y2);
  { the years that can be divided by 4, without those by 100, and with those
    by 400 }
  Result := (FloorDiv(Y2, 4) - FloorDiv(Y1, 4)) -
    (FloorDiv(Y2, 100) - FloorDiv(Y1, 100)) +
    (FloorDiv(Y2, 400) - FloorDiv(Y1, 400));
end;

function CalendarWeekday(Year, Month, Day: Integer): Integer;
begin
  { the calendar repeats after 400 years, so take a year that is allowed }
  if not ((1 <= Year) and (Year <= 9999)) then
    Year := 2000 + FloorMod(Year, 400);
  CheckDate(Year, Month, Day);
  { 1970-01-01 was a Thursday (3) }
  Result := Integer(((DaysFromCivil(Year, Month, Day) mod 7) + 7 + 3) mod 7);
end;

procedure ValidateMonth(Month: Integer);
begin
  if not ((1 <= Month) and (Month <= 12)) then
    raise ECalendarIllegalMonthError.Create(Month);
end;

function MonthRange(Year, Month: Integer): TMonthRange;
begin
  ValidateMonth(Month);
  Result.FirstWeekday := CalendarWeekday(Year, Month, 1);
  Result.NumDays := MonthLen(Year, Month);
end;

procedure PrevMonth(Year, Month: Integer; out Y, M: Integer);
begin
  if Month = 1 then
  begin
    Y := Year - 1;
    M := 12;
  end
  else
  begin
    Y := Year;
    M := Month - 1;
  end;
end;

procedure NextMonth(Year, Month: Integer; out Y, M: Integer);
begin
  if Month = 12 then
  begin
    Y := Year + 1;
    M := 1;
  end
  else
  begin
    Y := Year;
    M := Month + 1;
  end;
end;

{ ---- TCalendar ------------------------------------------------------- }

constructor TCalendar.Create(AFirstWeekday: Integer);
begin
  inherited Create;
  FFirstWeekday := AFirstWeekday;  { 0 = Monday, 6 = Sunday }
end;

function TCalendar.GetFirstWeekday: Integer;
begin
  Result := FloorMod(FFirstWeekday, 7);
end;

procedure TCalendar.SetFirstWeekday(Value: Integer);
begin
  FFirstWeekday := Value;
end;

function TCalendar.IterWeekdays: TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, 7);
  for I := FirstWeekday to FirstWeekday + 6 do
    Result[I - FirstWeekday] := I mod 7;
end;

function IsoDate(Y, M, D: Integer): string;
begin
  CheckDate(Y, M, D);
  Result := Format('%.4d-%.2d-%.2d', [Y, M, D]);
end;

function TCalendar.IterMonthDates(Year, Month: Integer): TStringArray;
var
  Days: TMonthDate3Array;
  I: Integer;
begin
  { the days of the neighbour months in the first and last week are real dates
    here }
  Days := IterMonthDays3(Year, Month);
  Result := nil;
  SetLength(Result, Length(Days));
  for I := 0 to High(Days) do
    Result[I] := IsoDate(Days[I].Year, Days[I].Month, Days[I].Day);
end;

function TCalendar.IterMonthDays(Year, Month: Integer): TIntArray;
var
  MR: TMonthRange;
  DaysBefore, DaysAfter, I: Integer;
begin
  MR := MonthRange(Year, Month);
  { the fields before the first and after the last day fill whole weeks }
  DaysBefore := FloorMod(MR.FirstWeekday - FirstWeekday, 7);
  DaysAfter := FloorMod(FirstWeekday - MR.FirstWeekday - MR.NumDays, 7);
  Result := nil;
  SetLength(Result, DaysBefore + MR.NumDays + DaysAfter);
  for I := 0 to High(Result) do
    if (I >= DaysBefore) and (I < DaysBefore + MR.NumDays) then
      Result[I] := I - DaysBefore + 1
    else
      { 0 stands for a day of another month }
      Result[I] := 0;
end;

function TCalendar.IterMonthDays2(Year, Month: Integer): TMonthDay2Array;
var
  Days: TIntArray;
  I: Integer;
begin
  Days := IterMonthDays(Year, Month);
  Result := nil;
  SetLength(Result, Length(Days));
  for I := 0 to High(Days) do
  begin
    Result[I].Day := Days[I];
    Result[I].Weekday := (FirstWeekday + I) mod 7;
  end;
end;

function TCalendar.IterMonthDays3(Year, Month: Integer): TMonthDate3Array;
var
  MR: TMonthRange;
  DaysBefore, DaysAfter, Y, M, D, EndDay, N: Integer;
  Days: TMonthDate3Array;

  procedure Yield(AY, AM, AD: Integer);
  begin
    Days[N].Year := AY;
    Days[N].Month := AM;
    Days[N].Day := AD;
    Inc(N);
  end;

begin
  MR := MonthRange(Year, Month);
  DaysBefore := FloorMod(MR.FirstWeekday - FirstWeekday, 7);
  DaysAfter := FloorMod(FirstWeekday - MR.FirstWeekday - MR.NumDays, 7);
  Days := nil;
  SetLength(Days, DaysBefore + MR.NumDays + DaysAfter);
  { the last days of the month before }
  N := 0;
  PrevMonth(Year, Month, Y, M);
  EndDay := MonthLen(Y, M) + 1;
  for D := EndDay - DaysBefore to EndDay - 1 do
    Yield(Y, M, D);
  for D := 1 to MR.NumDays do
    Yield(Year, Month, D);
  { the first days of the month after }
  NextMonth(Year, Month, Y, M);
  for D := 1 to DaysAfter do
    Yield(Y, M, D);
  Result := Days;
end;

function TCalendar.IterMonthDays4(Year, Month: Integer): TMonthDate4Array;
var
  Days: TMonthDate3Array;
  I: Integer;
begin
  Days := IterMonthDays3(Year, Month);
  Result := nil;
  SetLength(Result, Length(Days));
  for I := 0 to High(Days) do
  begin
    Result[I].Year := Days[I].Year;
    Result[I].Month := Days[I].Month;
    Result[I].Day := Days[I].Day;
    Result[I].Weekday := (FirstWeekday + I) mod 7;
  end;
end;

function TCalendar.MonthDatesCalendar(Year, Month: Integer): TDateMatrix;
var
  Dates: TStringArray;
  I: Integer;
begin
  Dates := IterMonthDates(Year, Month);
  Result := nil;
  SetLength(Result, Length(Dates) div 7);
  { a week for each row }
  for I := 0 to High(Result) do
    Result[I] := Copy(Dates, 7 * I, 7);
end;

function TCalendar.MonthDays2Calendar(Year, Month: Integer): TDay2Matrix;
var
  Days: TMonthDay2Array;
  I: Integer;
begin
  Days := IterMonthDays2(Year, Month);
  Result := nil;
  SetLength(Result, Length(Days) div 7);
  for I := 0 to High(Result) do
    Result[I] := Copy(Days, 7 * I, 7);
end;

function TCalendar.MonthDaysCalendar(Year, Month: Integer): TIntMatrix;
var
  Days: TIntArray;
  I: Integer;
begin
  Days := IterMonthDays(Year, Month);
  Result := nil;
  SetLength(Result, Length(Days) div 7);
  for I := 0 to High(Result) do
    Result[I] := Copy(Days, 7 * I, 7);
end;

{ [months[i:i+width] for i in range(0, len(months), width)] over the
  twelve months: the row count and the months of row R. }
function YearRowCount(Width: Integer): Integer;
begin
  if Width = 0 then
    raise ECalendarError.Create('range() arg 3 must not be zero');
  if Width < 0 then
    Result := 0
  else
    { round up: the last row may be shorter }
    Result := (12 + Width - 1) div Width;
end;

function TCalendar.YearDatesCalendar(Year, Width: Integer): TYearDateRows;
var
  Months: array[1..12] of TDateMatrix;
  M, R: Integer;
begin
  { all twelve months first, then put into rows }
  for M := JANUARY to DECEMBER do
    Months[M] := MonthDatesCalendar(Year, M);
  Result := nil;
  SetLength(Result, YearRowCount(Width));
  for R := 0 to High(Result) do
  begin
    SetLength(Result[R], MinInt(Width, 12 - R * Width));
    for M := 0 to High(Result[R]) do
      Result[R][M] := Months[R * Width + M + 1];
  end;
end;

function TCalendar.YearDays2Calendar(Year, Width: Integer): TYearRows;
var
  Months: array[1..12] of TDay2Matrix;
  M, R: Integer;
begin
  for M := JANUARY to DECEMBER do
    Months[M] := MonthDays2Calendar(Year, M);
  Result := nil;
  SetLength(Result, YearRowCount(Width));
  for R := 0 to High(Result) do
  begin
    SetLength(Result[R], MinInt(Width, 12 - R * Width));
    for M := 0 to High(Result[R]) do
      Result[R][M] := Months[R * Width + M + 1];
  end;
end;

function TCalendar.YearDaysCalendar(Year, Width: Integer): TYearDayRows;
var
  Months: array[1..12] of TIntMatrix;
  M, R: Integer;
begin
  for M := JANUARY to DECEMBER do
    Months[M] := MonthDaysCalendar(Year, M);
  Result := nil;
  SetLength(Result, YearRowCount(Width));
  for R := 0 to High(Result) do
  begin
    SetLength(Result[R], MinInt(Width, 12 - R * Width));
    for M := 0 to High(Result[R]) do
      Result[R][M] := Months[R * Width + M + 1];
  end;
end;

{ ---- TTextCalendar --------------------------------------------------- }

procedure TTextCalendar.PrWeek(const TheWeek: array of TMonthDay2;
  Width: Integer);
begin
  Write(FormatWeek(TheWeek, Width));
end;

function TTextCalendar.FormatDay(Day, Weekday, Width: Integer): string;
var
  S: string;
begin
  { a day of another month stays empty }
  if Day = 0 then
    S := ''
  else
    S := Format('%2d', [Day]);  { right-align single-digit days }
  Result := CenterStr(S, Width);
end;

function TTextCalendar.FormatWeek(const TheWeek: array of TMonthDay2;
  Width: Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(TheWeek) do
  begin
    if I > 0 then
      Result := Result + ' ';
    Result := Result + FormatDay(TheWeek[I].Day, TheWeek[I].Weekday, Width);
  end;
end;

function TTextCalendar.FormatWeekday(Day, Width: Integer): string;
var
  Name: string;
begin
  { the long name only fits from 9 characters on }
  if Width >= 9 then
    Name := DayName(Day)
  else
    Name := DayAbbr(Day);
  Result := CenterStr(SliceTo(Name, Width), Width);
end;

function TTextCalendar.FormatWeekHeader(Width: Integer): string;
var
  Days: TIntArray;
  I: Integer;
begin
  Days := IterWeekdays;
  Result := '';
  for I := 0 to High(Days) do
  begin
    if I > 0 then
      Result := Result + ' ';
    Result := Result + FormatWeekday(Days[I], Width);
  end;
end;

function TTextCalendar.FormatMonthName(TheYear, TheMonth, Width: Integer;
  WithYear: Boolean): string;
var
  S: string;
begin
  ValidateMonth(TheMonth);
  S := MonthName(TheMonth);
  if WithYear then
    S := Format('%s %d', [S, TheYear]);
  Result := CenterStr(S, Width);
end;

procedure TTextCalendar.PrMonth(TheYear, TheMonth, W, L: Integer);
begin
  Write(FormatMonth(TheYear, TheMonth, W, L));
end;

function TTextCalendar.FormatMonth(TheYear, TheMonth, W, L: Integer): string;
var
  Weeks: TDay2Matrix;
  I: Integer;
begin
  { the smallest width and line distance that can be read }
  W := MaxInt2(2, W);
  L := MaxInt2(1, L);
  { seven columns with a space between them }
  Result := FormatMonthName(TheYear, TheMonth, 7 * (W + 1) - 1);
  Result := RStripStr(Result);
  Result := Result + Newlines(L);
  Result := Result + RStripStr(FormatWeekHeader(W));
  Result := Result + Newlines(L);
  Weeks := MonthDays2Calendar(TheYear, TheMonth);
  for I := 0 to High(Weeks) do
  begin
    Result := Result + RStripStr(FormatWeek(Weeks[I], W));
    Result := Result + Newlines(L);
  end;
end;

function TTextCalendar.FormatYear(TheYear, W, L, C, M: Integer): string;
var
  ColWidth, I, J, K, Height, First, Last: Integer;
  Header: string;
  Rows: TYearRows;
  Cols: TStringArray;
  Row: TMonthRow;
begin
  { the smallest values that can be read }
  W := MaxInt2(2, W);
  L := MaxInt2(1, L);
  C := MaxInt2(2, C);
  ColWidth := (W + 1) * 7 - 1;
  Result := RStripStr(CenterStr(IntToStr(TheYear),
    ColWidth * M + C * (M - 1)));
  Result := Result + Newlines(L);
  Header := FormatWeekHeader(W);
  Rows := YearDays2Calendar(TheYear, M);
  for I := 0 to High(Rows) do
  begin
    Row := Rows[I];
    { numbers of the first and last month }
    { months in this row }
    First := M * I + 1;
    Last := MinInt(M * (I + 1) + 1, 13) - 1;
    Result := Result + Newlines(L);
    Cols := nil;
    for K := First to Last do
      { the year is in the headline, so the name is enough }
      Cols := Concat(Cols, [FormatMonthName(TheYear, K, ColWidth, False)]);
    Result := Result + RStripStr(FormatString(Cols, ColWidth, C));
    Result := Result + Newlines(L);
    { the days of the week over each month }
    Cols := nil;
    for K := First to Last do
      Cols := Concat(Cols, [Header]);
    Result := Result + RStripStr(FormatString(Cols, ColWidth, C));
    Result := Result + Newlines(L);
    { max number of weeks for this row }
    Height := 0;
    for K := 0 to High(Row) do
      Height := MaxInt2(Height, Length(Row[K]));
    for J := 0 to Height - 1 do
    begin
      Cols := nil;
      for K := 0 to High(Row) do
        { this month has fewer weeks: an empty column }
        if J >= Length(Row[K]) then
          Cols := Concat(Cols, [''])
        else
          Cols := Concat(Cols, [FormatWeek(Row[K][J], W)]);
      Result := Result + RStripStr(FormatString(Cols, ColWidth, C));
      Result := Result + Newlines(L);
    end;
  end;
end;

procedure TTextCalendar.PrYear(TheYear, W, L, C, M: Integer);
begin
  Write(FormatYear(TheYear, W, L, C, M));
end;

{ ---- THTMLCalendar --------------------------------------------------- }

constructor THTMLCalendar.Create(AFirstWeekday: Integer);
const
  Classes: array[0..6] of string =
    ('mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun');
var
  I: Integer;
begin
  inherited Create(AFirstWeekday);
  { the days of the week are also the names of the CSS classes }
  for I := 0 to 6 do
  begin
    CssClasses[I] := Classes[I];
    CssClassesWeekdayHead[I] := Classes[I];
  end;
  CssClassNoday := 'noday';
  CssClassMonthHead := 'month';
  CssClassMonth := 'month';
  CssClassYearHead := 'year';
  CssClassYear := 'year';
end;

function THTMLCalendar.FormatDay(Day, Weekday: Integer): string;
begin
  if Day = 0 then
    { day outside month }
    Result := Format('<td class="%s">&nbsp;</td>', [CssClassNoday])
  else
    Result := Format('<td class="%s">%d</td>',
      [CssClasses[ListIndex(Weekday, 7)], Day]);
end;

function THTMLCalendar.FormatWeek(const TheWeek: array of TMonthDay2): string;
var
  I: Integer;
  S: string;
begin
  S := '';
  for I := 0 to High(TheWeek) do
    S := S + FormatDay(TheWeek[I].Day, TheWeek[I].Weekday);
  Result := Format('<tr>%s</tr>', [S]);
end;

function THTMLCalendar.FormatWeekday(Day: Integer): string;
begin
  Result := Format('<th class="%s">%s</th>',
    [CssClassesWeekdayHead[ListIndex(Day, 7)], DayAbbr(Day)]);
end;

function THTMLCalendar.FormatWeekHeader: string;
var
  Days: TIntArray;
  I: Integer;
  S: string;
begin
  Days := IterWeekdays;
  S := '';
  for I := 0 to High(Days) do
    S := S + FormatWeekday(Days[I]);
  Result := Format('<tr>%s</tr>', [S]);
end;

function THTMLCalendar.FormatMonthName(TheYear, TheMonth: Integer;
  WithYear: Boolean): string;
var
  S: string;
begin
  ValidateMonth(TheMonth);
  if WithYear then
    S := Format('%s %d', [MonthName(TheMonth), TheYear])
  else
    S := MonthName(TheMonth);
  Result := Format('<tr><th colspan="7" class="%s">%s</th></tr>',
    [CssClassMonthHead, S]);
end;

function THTMLCalendar.FormatMonth(TheYear, TheMonth: Integer;
  WithYear: Boolean): string;
var
  Weeks: TDay2Matrix;
  I: Integer;
begin
  Result := Format(
    '<table border="0" cellpadding="0" cellspacing="0" class="%s">',
    [CssClassMonth]);
  Result := Result + #10;
  Result := Result + FormatMonthName(TheYear, TheMonth, WithYear);
  Result := Result + #10;
  Result := Result + FormatWeekHeader;
  Result := Result + #10;
  Weeks := MonthDays2Calendar(TheYear, TheMonth);
  for I := 0 to High(Weeks) do
  begin
    Result := Result + FormatWeek(Weeks[I]);
    Result := Result + #10;
  end;
  Result := Result + '</table>';
  Result := Result + #10;
end;

function THTMLCalendar.FormatYear(TheYear, Width: Integer): string;
var
  I, M: Integer;
begin
  { at least one month in a row }
  Width := MaxInt2(Width, 1);
  Result := Format(
    '<table border="0" cellpadding="0" cellspacing="0" class="%s">',
    [CssClassYear]);
  Result := Result + #10;
  Result := Result + Format('<tr><th colspan="%d" class="%s">%d</th></tr>',
    [Width, CssClassYearHead, TheYear]);
  I := JANUARY;
  while I < JANUARY + 12 do
  begin
    { months in this row }
    Result := Result + '<tr>';
    { the last row may be shorter }
    for M := I to MinInt(I + Width, 13) - 1 do
    begin
      Result := Result + '<td>';
      Result := Result + FormatMonth(TheYear, M, False);
      Result := Result + '</td>';
    end;
    Result := Result + '</tr>';
    Inc(I, Width);
  end;
  Result := Result + '</table>';
end;

{ str.encode(encoding, "xmlcharrefreplace") for the encodings this
  port knows; S is UTF-8. }
function EncodePage(const S, Encoding: string): RawByteString;
var
  Norm: string;
  Limit, I, N, CP, K: Integer;
  B: Byte;
begin
  Norm := LowerCase(StringReplace(Encoding, '_', '-', [rfReplaceAll]));
  { the largest character that the encoding knows }
  if (Norm = 'utf-8') or (Norm = 'utf8') or (Norm = 'u8') then
    Limit := $10FFFF
  else if (Norm = 'ascii') or (Norm = 'us-ascii') or (Norm = '646') then
    Limit := $7F
  else if (Norm = 'latin-1') or (Norm = 'latin1') or (Norm = 'latin') or
    (Norm = 'iso-8859-1') or (Norm = 'iso8859-1') or (Norm = '8859') or
    (Norm = 'l1') then
    Limit := $FF
  else
    raise ECalendarLookupError.Create('unknown encoding: ' + Encoding);
  if Limit = $10FFFF then
    { UTF-8 text needs no change }
    Exit(RawByteString(S));
  Result := '';
  I := 1;
  { read one UTF-8 character at a time }
  while I <= Length(S) do
  begin
    B := Ord(S[I]);
    if B < $80 then
    begin
      N := 1;
      CP := B;
    end
    else
    begin
      { the first byte tells how many follow and holds the first bits }
      if (B and $E0) = $C0 then
      begin
        N := 2;
        CP := B and $1F;
      end
      else if (B and $F0) = $E0 then
      begin
        N := 3;
        CP := B and $0F;
      end
      else
      begin
        N := 4;
        CP := B and $07;
      end;
      { six more bits from each of the others }
      for K := I + 1 to MinInt(I + N - 1, Length(S)) do
        CP := (CP shl 6) or (Ord(S[K]) and $3F);
    end;
    if CP <= Limit then
      Result := Result + Chr(CP)
    else
      { a number in place of a character that the encoding does not know }
      Result := Result + '&#' + IntToStr(CP) + ';';
    Inc(I, N);
  end;
end;

function THTMLCalendar.FormatYearPage(TheYear, Width: Integer;
  const Css: string; HasCss: Boolean; const Encoding: string): RawByteString;
var
  Enc, V: string;
begin
  Enc := Encoding;
  if Enc = '' then
    Enc := 'utf-8';  { sys.getdefaultencoding() }
  V := Format('<?xml version="1.0" encoding="%s"?>'#10, [Enc]);
  V := V + '<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Strict//EN" ' +
    '"http://www.w3.org/TR/xhtml1/DTD/xhtml1-strict.dtd">'#10;
  V := V + '<html>'#10;
  V := V + '<head>'#10;
  V := V + Format(
    '<meta http-equiv="Content-Type" content="text/html; charset=%s" />'#10,
    [Enc]);
  if HasCss then
    V := V + Format('<link rel="stylesheet" type="text/css" href="%s" />'#10,
      [Css]);
  V := V + Format('<title>Calendar for %d</title>'#10, [TheYear]);
  V := V + '</head>'#10;
  V := V + '<body>'#10;
  V := V + FormatYear(TheYear, Width);
  V := V + '</body>'#10;
  V := V + '</html>'#10;
  Result := EncodePage(V, Enc);
end;

{ ---- module level interface ----------------------------------------- }

var
  { the calendar behind the plain functions; its first weekday can be set }
  C: TTextCalendar;

function FirstWeekday: Integer;
begin
  Result := C.FirstWeekday;
end;

procedure SetFirstWeekday(AFirstWeekday: Integer);
begin
  if not ((MONDAY <= AFirstWeekday) and (AFirstWeekday <= SUNDAY)) then
    raise ECalendarIllegalWeekdayError.Create(AFirstWeekday);
  C.FirstWeekday := AFirstWeekday;
end;

function MonthCalendar(Year, Month: Integer): TIntMatrix;
begin
  Result := C.MonthDaysCalendar(Year, Month);
end;

procedure PrWeek(const TheWeek: array of TMonthDay2; Width: Integer);
begin
  C.PrWeek(TheWeek, Width);
end;

function Week(const TheWeek: array of TMonthDay2; Width: Integer): string;
begin
  Result := C.FormatWeek(TheWeek, Width);
end;

function WeekHeader(Width: Integer): string;
begin
  Result := C.FormatWeekHeader(Width);
end;

procedure PrMonth(TheYear, TheMonth, W, L: Integer);
begin
  C.PrMonth(TheYear, TheMonth, W, L);
end;

function FormatMonth(TheYear, TheMonth, W, L: Integer): string;
begin
  Result := C.FormatMonth(TheYear, TheMonth, W, L);
end;

function FormatYear(TheYear, W, L, C, M: Integer): string;
begin
  { the parameter C hides the variable C, so the unit name is needed }
  Result := Calendar.C.FormatYear(TheYear, W, L, C, M);
end;

procedure PrCal(TheYear, W, L, C, M: Integer);
begin
  Calendar.C.PrYear(TheYear, W, L, C, M);
end;

procedure PrintColumns(const Cols: array of string; ColWidth, Spacing: Integer);
begin
  WriteLn(FormatString(Cols, ColWidth, Spacing));
end;

function FormatString(const Cols: array of string;
  ColWidth, Spacing: Integer): string;
var
  Sep: string;
  I: Integer;
begin
  if Spacing > 0 then
    Sep := StringOfChar(' ', Spacing)
  else
    Sep := '';
  Result := '';
  for I := 0 to High(Cols) do
  begin
    if I > 0 then
      Result := Result + Sep;
    Result := Result + CenterStr(Cols[I], ColWidth);
  end;
end;

function TimeGm(Year, Month, Day, Hour, Minute, Second: Integer): Int64;
var
  Days, Hours, Minutes: Int64;
begin
  CheckDate(Year, Month, 1);
  { date(year, month, 1).toordinal() - _EPOCH_ORD + day - 1 }
  { the day may lie outside the month, as in Python }
  Days := DaysFromCivil(Year, Month, 1) + Day - 1;
  Hours := Days * 24 + Hour;
  Minutes := Hours * 60 + Minute;
  Result := Minutes * 60 + Second;
end;

{ ---- FPC additions --------------------------------------------------- }

function MonthCalendar(Year, Month, AFirstWeekday: Integer): TIntMatrix;
var
  Cal: TCalendar;
begin
  Cal := TCalendar.Create(AFirstWeekday);
  try
    Result := Cal.MonthDaysCalendar(Year, Month);
  finally
    Cal.Free;
  end;
end;

function FormatMonth(Year, Month, W, L, AFirstWeekday: Integer): string;
var
  Cal: TTextCalendar;
begin
  Cal := TTextCalendar.Create(AFirstWeekday);
  try
    Result := Cal.FormatMonth(Year, Month, W, L);
  finally
    Cal.Free;
  end;
end;

function FormatYear(Year, W, L, C, M, AFirstWeekday: Integer): string;
var
  Cal: TTextCalendar;
begin
  Cal := TTextCalendar.Create(AFirstWeekday);
  try
    Result := Cal.FormatYear(Year, W, L, C, M);
  finally
    Cal.Free;
  end;
end;

initialization
  C := TTextCalendar.Create;

finalization
  C.Free;

end.
