unit Calendar;

{ Calendar - Free Pascal port of Python's calendar module (core subset).

  Translated from CPython Lib/calendar.py (3.12 branch, SHA 40533a4):
  isleap/leapdays/weekday/monthrange, Calendar data methods
  (itermonthdays variants, monthdays calendars, monthdatescalendar),
  and TextCalendar formatting (formatmonth/formatyear/formatweek*).
  Weekday computed with a days-from-civil algorithm matching
  CPython's datetime.date proleptic Gregorian calendar (including its
  year clamp outside 1..9999 in weekday()).

  FPC adaptations (documented in NOTICE):
    - Iterators materialise into arrays; dates are ISO strings
      ('YYYY-MM-DD') instead of datetime.date objects.
    - Module-level firstweekday state becomes an explicit parameter
      (default Monday=0) on the module-level convenience functions.
    - HTMLCalendar and locale variants are not ported.
    - timegm takes separate fields instead of a tuple.

  See NOTICE.md. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes;

type
  ECalendarError = class(EArgumentException);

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
  TMonthRow = array of TDay2Matrix;
  TYearRows = array of TMonthRow;
  TDateMatrix = array of TStringArray;

function IsLeap(Year: Integer): Boolean;
function LeapDays(Y1, Y2: Integer): Integer;
function CalendarWeekday(Year, Month, Day: Integer): Integer;
function MonthRange(Year, Month: Integer): TMonthRange;
function DayName(Dow: Integer): string;
function DayAbbr(Dow: Integer): string;
function MonthName(Month: Integer): string;
function MonthAbbr(Month: Integer): string;
function TimeGm(Year, Month, Day, Hour, Minute, Second: Integer): Int64;

type
  TCalendar = class
  private
    FFirstWeekday: Integer;
    procedure SetFirstWeekday(Value: Integer);
  public
    constructor Create(FirstWeekday: Integer = 0); reintroduce;
    property FirstWeekday: Integer read FFirstWeekday write SetFirstWeekday;
    function IterWeekdays: TIntArray;
    function IterMonthDays(Year, Month: Integer): TIntArray;
    function IterMonthDays2(Year, Month: Integer): TMonthDay2Array;
    function IterMonthDays3(Year, Month: Integer): TMonthDate3Array;
    function IterMonthDays4(Year, Month: Integer): TMonthDate4Array;
    function IterMonthDates(Year, Month: Integer): TStringArray;
    function MonthDaysCalendar(Year, Month: Integer): TIntMatrix;
    function MonthDays2Calendar(Year, Month: Integer): TDay2Matrix;
    function MonthDatesCalendar(Year, Month: Integer): TDateMatrix;
  end;

  TTextCalendar = class(TCalendar)
  public
    function FormatDay(Day, Weekday, Width: Integer): string;
    function FormatWeek(const TheWeek: array of TMonthDay2; Width: Integer): string;
    function FormatWeekday(Day, Width: Integer): string;
    function FormatWeekHeader(Width: Integer): string;
    function FormatMonthName(Year, Month, Width: Integer;
      WithYear: Boolean = True): string;
    function FormatMonth(Year: Integer; Month: Integer; W: Integer = 0; L: Integer = 0): string;
    function FormatYear(Year: Integer; W: Integer = 2; L: Integer = 1;
      C: Integer = 6; M: Integer = 3): string;
  end;

function MonthCalendar(Year, Month: Integer;
  FirstWeekday: Integer = 0): TIntMatrix;
function FormatMonth(Year: Integer; Month: Integer; W: Integer = 0; L: Integer = 0;
  FirstWeekday: Integer = 0): string;
function FormatYear(Year: Integer; W: Integer = 2; L: Integer = 1;
  C: Integer = 6; M: Integer = 3; FirstWeekday: Integer = 0): string;

implementation

function MinInt(A, B: Integer): Integer;
begin
  if A < B then
    Result := A
  else
    Result := B;
end;

const
  MDays: array[1..12] of Integer = (31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31);
  DayNamesLong: array[0..6] of string =
    ('Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday');
  DayNamesShort: array[0..6] of string =
    ('Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun');
  MonthNamesLong: array[0..12] of string =
    ('', 'January', 'February', 'March', 'April', 'May', 'June', 'July',
     'August', 'September', 'October', 'November', 'December');
  MonthNamesShort: array[0..12] of string =
    ('', 'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct',
     'Nov', 'Dec');

function FloorDiv(A, B: Integer): Integer;
begin
  Result := A div B;
  if ((A mod B) <> 0) and ((A < 0) <> (B < 0)) then
    Dec(Result);
end;

function FloorMod(A, B: Integer): Integer;
begin
  Result := A - FloorDiv(A, B) * B;
end;

function IsLeap(Year: Integer): Boolean;
begin
  Result := (Year mod 4 = 0) and ((Year mod 100 <> 0) or (Year mod 400 = 0));
end;

function LeapDays(Y1, Y2: Integer): Integer;
begin
  Dec(Y1);
  Dec(Y2);
  Result := ((Y2 div 4) - (Y1 div 4)) - ((Y2 div 100) - (Y1 div 100)) +
    ((Y2 div 400) - (Y1 div 400));
end;

procedure ValidateMonth(Month: Integer);
begin
  if (Month < 1) or (Month > 12) then
    raise ECalendarError.CreateFmt('bad month number %d; must be 1-12', [Month]);
end;

function DaysInMonth(Year, Month: Integer): Integer;
begin
  Result := MDays[Month];
  if (Month = 2) and IsLeap(Year) then
    Inc(Result);
end;

function DaysFromCivil(Y, M, D: Integer): Integer;
var
  Era, Yoe, Doy, Doe, Mp: Integer;
begin
  if M <= 2 then
    Dec(Y);
  Era := FloorDiv(Y, 400);
  Yoe := Y - Era * 400;
  if M > 2 then
    Mp := M - 3
  else
    Mp := M + 9;
  Doy := (153 * Mp + 2) div 5 + D - 1;
  Doe := Yoe * 365 + Yoe div 4 - Yoe div 100 + Doy;
  Result := Era * 146097 + Doe - 719468;
end;

function CalendarWeekday(Year, Month, Day: Integer): Integer;
var
  Y: Integer;
begin
  ValidateMonth(Month);
  if (Day < 1) or (Day > DaysInMonth(Year, Month)) then
    raise ECalendarError.Create('day is out of range for month');
  Y := Year;
  if (Y < 1) or (Y > 9999) then
    Y := 2000 + FloorMod(Y, 400);
  Result := FloorMod(DaysFromCivil(Y, Month, Day) + 3, 7);
end;

function MonthRange(Year, Month: Integer): TMonthRange;
begin
  ValidateMonth(Month);
  Result.FirstWeekday := CalendarWeekday(Year, Month, 1);
  Result.NumDays := DaysInMonth(Year, Month);
end;

function DayName(Dow: Integer): string;
begin
  if (Dow < 0) or (Dow > 6) then
    raise ECalendarError.CreateFmt(
      'bad weekday number %d; must be 0 (Monday) to 6 (Sunday)', [Dow]);
  Result := DayNamesLong[Dow];
end;

function DayAbbr(Dow: Integer): string;
begin
  if (Dow < 0) or (Dow > 6) then
    raise ECalendarError.CreateFmt(
      'bad weekday number %d; must be 0 (Monday) to 6 (Sunday)', [Dow]);
  Result := DayNamesShort[Dow];
end;

function MonthName(Month: Integer): string;
begin
  ValidateMonth(Month);
  Result := MonthNamesLong[Month];
end;

function MonthAbbr(Month: Integer): string;
begin
  ValidateMonth(Month);
  Result := MonthNamesShort[Month];
end;

function TimeGm(Year, Month, Day, Hour, Minute, Second: Integer): Int64;
var
  Days: Int64;
begin
  ValidateMonth(Month);
  Days := DaysFromCivil(Year, Month, Day);
  Result := ((Days * 24 + Hour) * 60 + Minute) * 60 + Second;
end;

{ ---- TCalendar ---- }

constructor TCalendar.Create(FirstWeekday: Integer);
begin
  inherited Create;
  FFirstWeekday := FloorMod(FirstWeekday, 7);
end;

procedure TCalendar.SetFirstWeekday(Value: Integer);
begin
  FFirstWeekday := FloorMod(Value, 7);
end;

function TCalendar.IterWeekdays: TIntArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, 7);
  for I := 0 to 6 do
    Result[I] := FloorMod(FFirstWeekday + I, 7);
end;

function TCalendar.IterMonthDays(Year, Month: Integer): TIntArray;
var
  MR: TMonthRange;
  DaysBefore, DaysAfter, I: Integer;
begin
  MR := MonthRange(Year, Month);
  DaysBefore := FloorMod(MR.FirstWeekday - FFirstWeekday, 7);
  DaysAfter := FloorMod(FFirstWeekday - MR.FirstWeekday - MR.NumDays, 7);
  Result := nil;
  SetLength(Result, DaysBefore + MR.NumDays + DaysAfter);
  I := 0;
  while I < DaysBefore do
  begin
    Result[I] := 0;
    Inc(I);
  end;
  while I < DaysBefore + MR.NumDays do
  begin
    Result[I] := I - DaysBefore + 1;
    Inc(I);
  end;
  while I < Length(Result) do
  begin
    Result[I] := 0;
    Inc(I);
  end;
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
    Result[I].Weekday := FloorMod(FFirstWeekday + I, 7);
  end;
end;

procedure PrevMonth(Year: Integer; Month: Integer; var Y: Integer; var M: Integer);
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

procedure NextMonth(Year: Integer; Month: Integer; var Y: Integer; var M: Integer);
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

function TCalendar.IterMonthDays3(Year, Month: Integer): TMonthDate3Array;
var
  MR: TMonthRange;
  DaysBefore, DaysAfter, D, Y, M, Idx: Integer;
begin
  MR := MonthRange(Year, Month);
  DaysBefore := FloorMod(MR.FirstWeekday - FFirstWeekday, 7);
  DaysAfter := FloorMod(FFirstWeekday - MR.FirstWeekday - MR.NumDays, 7);
  Result := nil;
  SetLength(Result, DaysBefore + MR.NumDays + DaysAfter);
  Idx := 0;
  PrevMonth(Year, Month, Y, M);
  for D := DaysInMonth(Y, M) - DaysBefore + 1 to DaysInMonth(Y, M) do
  begin
    Result[Idx].Year := Y;
    Result[Idx].Month := M;
    Result[Idx].Day := D;
    Inc(Idx);
  end;
  for D := 1 to MR.NumDays do
  begin
    Result[Idx].Year := Year;
    Result[Idx].Month := Month;
    Result[Idx].Day := D;
    Inc(Idx);
  end;
  NextMonth(Year, Month, Y, M);
  for D := 1 to DaysAfter do
  begin
    Result[Idx].Year := Y;
    Result[Idx].Month := M;
    Result[Idx].Day := D;
    Inc(Idx);
  end;
end;

function TCalendar.IterMonthDays4(Year, Month: Integer): TMonthDate4Array;
var
  Triples: array of TMonthDate3;
  I: Integer;
begin
  Triples := IterMonthDays3(Year, Month);
  Result := nil;
  SetLength(Result, Length(Triples));
  for I := 0 to High(Triples) do
  begin
    Result[I].Year := Triples[I].Year;
    Result[I].Month := Triples[I].Month;
    Result[I].Day := Triples[I].Day;
    Result[I].Weekday := FloorMod(FFirstWeekday + I, 7);
  end;
end;

function IsoDate(Y, M, D: Integer): string;
begin
  Result := Format('%.4d-%.2d-%.2d', [Y, M, D]);
end;

function TCalendar.IterMonthDates(Year, Month: Integer): TStringArray;
var
  Triples: array of TMonthDate3;
  I: Integer;
begin
  Triples := IterMonthDays3(Year, Month);
  Result := nil;
  SetLength(Result, Length(Triples));
  for I := 0 to High(Triples) do
    Result[I] := IsoDate(Triples[I].Year, Triples[I].Month, Triples[I].Day);
end;

function WeeksOf(const FlatLen: Integer; const Flat: TIntArray): TIntMatrix;
var
  W, I, K: Integer;
begin
  Result := nil;
  I := 0;
  while I < FlatLen do
  begin
    SetLength(Result, Length(Result) + 1);
    W := High(Result);
    SetLength(Result[W], 7);
    for K := 0 to 6 do
      Result[W][K] := Flat[I + K];
    Inc(I, 7);
  end;
end;

function TCalendar.MonthDaysCalendar(Year, Month: Integer): TIntMatrix;
var
  Days: TIntArray;
begin
  Days := IterMonthDays(Year, Month);
  Result := WeeksOf(Length(Days), Days);
end;

function TCalendar.MonthDays2Calendar(Year, Month: Integer): TDay2Matrix;
var
  Days: array of TMonthDay2;
  I, W, K: Integer;
begin
  Days := IterMonthDays2(Year, Month);
  Result := nil;
  I := 0;
  while I < Length(Days) do
  begin
    SetLength(Result, Length(Result) + 1);
    W := High(Result);
    SetLength(Result[W], 7);
    for K := 0 to 6 do
      Result[W][K] := Days[I + K];
    Inc(I, 7);
  end;
end;

function TCalendar.MonthDatesCalendar(Year, Month: Integer): TDateMatrix;
var
  Dates: TStringArray;
  I, W, K: Integer;
begin
  Dates := IterMonthDates(Year, Month);
  Result := nil;
  I := 0;
  while I < Length(Dates) do
  begin
    SetLength(Result, Length(Result) + 1);
    W := High(Result);
    SetLength(Result[W], 7);
    for K := 0 to 6 do
      Result[W][K] := Dates[I + K];
    Inc(I, 7);
  end;
end;

{ ---- text formatting ---- }

function CenterStr(const S: string; Width: Integer): string;
var
  Marg, Left: Integer;
begin
  if Length(S) >= Width then
  begin
    Result := S;
    Exit;
  end;
  Marg := Width - Length(S);
  Left := Marg div 2 + (Marg and Width and 1);
  Result := StringOfChar(' ', Left) + S + StringOfChar(' ', Marg - Left);
end;

function RStripStr(const S: string): string;
var
  E: Integer;
begin
  Result := S;
  E := Length(Result);
  while (E > 0) and (Result[E] = ' ') do
    Dec(E);
  Result := Copy(Result, 1, E);
end;

function TTextCalendar.FormatDay(Day, Weekday, Width: Integer): string;
var
  S: string;
begin
  if Day = 0 then
    S := ''
  else
    S := Format('%2d', [Day]);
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
  if Width >= 9 then
    Name := DayName(Day)
  else
    Name := DayAbbr(Day);
  if Length(Name) > Width then
    Name := Copy(Name, 1, Width);
  Result := CenterStr(Name, Width);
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

function TTextCalendar.FormatMonthName(Year, Month, Width: Integer;
  WithYear: Boolean): string;
var
  S: string;
begin
  ValidateMonth(Month);
  S := MonthName(Month);
  if WithYear then
    S := S + ' ' + IntToStr(Year);
  Result := CenterStr(S, Width);
end;

function TTextCalendar.FormatMonth(Year, Month, W, L: Integer): string;
var
  Weeks: TDay2Matrix;
  I: Integer;
begin
  if W < 2 then
    W := 2;
  if L < 1 then
    L := 1;
  Result := RStripStr(FormatMonthName(Year, Month, 7 * (W + 1) - 1, True));
  Result := Result + StringOfChar(#10, L);
  Result := Result + RStripStr(FormatWeekHeader(W));
  Result := Result + StringOfChar(#10, L);
  Weeks := MonthDays2Calendar(Year, Month);
  for I := 0 to High(Weeks) do
  begin
    Result := Result + RStripStr(FormatWeek(Weeks[I], W));
    Result := Result + StringOfChar(#10, L);
  end;
end;

function FormatStringCols(const Cols: array of string;
  ColWidth, Spacing: Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Cols) do
  begin
    if I > 0 then
      Result := Result + StringOfChar(' ', Spacing);
    Result := Result + CenterStr(Cols[I], ColWidth);
  end;
end;

function TTextCalendar.FormatYear(Year, W, L, C, M: Integer): string;
var
  ColWidth, I, J, Height: Integer;
  Header: string;
  Names, Headers: TStringArray;
  RowMonths: TYearRows;
  R: Integer;
  WeekStrs: TStringArray;
begin
  if W < 2 then
    W := 2;
  if L < 1 then
    L := 1;
  if C < 2 then
    C := 2;
  ColWidth := (W + 1) * 7 - 1;
  Result := RStripStr(CenterStr(IntToStr(Year), ColWidth * M + C * (M - 1)));
  Result := Result + StringOfChar(#10, L);
  Header := FormatWeekHeader(W);

  { yeardays2calendar rows }
  RowMonths := nil;
  for R := 0 to (12 + M - 1) div M - 1 do
  begin
    SetLength(RowMonths, Length(RowMonths) + 1);
    for I := R * M + 1 to MinInt(12, (R + 1) * M) do
    begin
      SetLength(RowMonths[R], Length(RowMonths[R]) + 1);
      RowMonths[R][High(RowMonths[R])] := MonthDays2Calendar(Year, I);
    end;
  end;

  for R := 0 to High(RowMonths) do
  begin
    Result := Result + StringOfChar(#10, L);
    Names := nil;
    Headers := nil;
    for I := 0 to High(RowMonths[R]) do
    begin
      SetLength(Names, Length(Names) + 1);
      Names[High(Names)] := FormatMonthName(Year, R * M + I + 1, ColWidth, False);
      SetLength(Headers, Length(Headers) + 1);
      Headers[High(Headers)] := Header;
    end;
    Result := Result + RStripStr(FormatStringCols(Names, ColWidth, C));
    Result := Result + StringOfChar(#10, L);
    Result := Result + RStripStr(FormatStringCols(Headers, ColWidth, C));
    Result := Result + StringOfChar(#10, L);
    Height := 0;
    for I := 0 to High(RowMonths[R]) do
      if Length(RowMonths[R][I]) > Height then
        Height := Length(RowMonths[R][I]);
    for J := 0 to Height - 1 do
    begin
      WeekStrs := nil;
      for I := 0 to High(RowMonths[R]) do
      begin
        SetLength(WeekStrs, Length(WeekStrs) + 1);
        if J >= Length(RowMonths[R][I]) then
          WeekStrs[High(WeekStrs)] := ''
        else
          WeekStrs[High(WeekStrs)] := FormatWeek(RowMonths[R][I][J], W);
      end;
      Result := Result + RStripStr(FormatStringCols(WeekStrs, ColWidth, C));
      Result := Result + StringOfChar(#10, L);
    end;
  end;
end;

function MonthCalendar(Year, Month, FirstWeekday: Integer): TIntMatrix;
var
  Cal: TCalendar;
begin
  Cal := TCalendar.Create(FirstWeekday);
  try
    Result := Cal.MonthDaysCalendar(Year, Month);
  finally
    Cal.Free;
  end;
end;

function FormatMonth(Year, Month, W, L, FirstWeekday: Integer): string;
var
  Cal: TTextCalendar;
begin
  Cal := TTextCalendar.Create(FirstWeekday);
  try
    Result := Cal.FormatMonth(Year, Month, W, L);
  finally
    Cal.Free;
  end;
end;

function FormatYear(Year, W, L, C, M, FirstWeekday: Integer): string;
var
  Cal: TTextCalendar;
begin
  Cal := TTextCalendar.Create(FirstWeekday);
  try
    Result := Cal.FormatYear(Year, W, L, C, M);
  finally
    Cal.Free;
  end;
end;

end.
