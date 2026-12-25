unit MarketCalendar;

{ MarketCalendar - the trading days of the New York Stock Exchange: which
  days the market is open, when it closes early, and the days on which a
  strategy that trades weekly or monthly does so.

  What "Python for Algorithmic Trading Cookbook" takes from the package
  exchange_calendars (calendar XNYS). Own code after the published holiday
  rules of the exchange; the days agree with exchange_calendars 4.13.4 from
  1971 to 2030.

  A day is a TDateTime at midnight; a time of day in an argument is cut
  off. Early closings are in the time of New York. The rules are those in
  force today, so a later year can turn out differently.

  Differences from exchange_calendars:
    - Only the New York Stock Exchange, and only from 1971 on. An earlier
      day raises EMarketCalendarError.
    - Sessions are found by rule, so there is no last day of the calendar.

  Goldens: src/portfolio_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils;

type
  EMarketCalendarError = class(EArgumentException);
  TDayArray = array of TDateTime;
  TDayFlags = array of Boolean;

{ xnys.is_session: the market is open on this day }
function IsSession(Day: TDateTime): Boolean;
{ The closing time in New York as part of a day: 16:00, 13:00 on short days
  (14:00 before 1993). Raises when the market is closed. }
function SessionClose(Day: TDateTime): TDateTime;
{ xnys.sessions_in_range, both ends included }
function SessionsInRange(First, Last: TDateTime): TDayArray;
{ xnys.date_to_session: the day itself, or the next or the last session }
function SessionOnOrAfter(Day: TDateTime): TDateTime;
function SessionOnOrBefore(Day: TDateTime): TDateTime;
{ xnys.session_offset: Count sessions later, or earlier when below 0. Day
  must be a session. }
function SessionOffset(Day: TDateTime; Count: Integer): TDateTime;

{ ---- Schedules ---- }
{ date_rules.week_start and month_start of Zipline, for any list of days in
  order: True on the first day of each calendar week or month in the list,
  the week starting on Monday. The first day of the list counts too. }
function WeekStarts(const Days: TDayArray): TDayFlags;
function MonthStarts(const Days: TDayArray): TDayFlags;
{ date_rules.week_end and month_end: the last day of each week or month.
  The last day of the list counts too. }
function WeekEnds(const Days: TDayArray): TDayFlags;
function MonthEnds(const Days: TDayArray): TDayFlags;

implementation

const
  cFirstYear = 1971;
  { Closed for other reasons than a holiday }
  cClosedDays: array[0..14] of Integer = (19721228, 19730125, 19770714,
    19850927, 19940427, 20010911, 20010912, 20010913, 20010914, 20040611,
    20070102, 20121029, 20121030, 20181205, 20250109);
  cShortDays: array[0..2] of Integer = (19971226, 19991231, 20031226);

type
  TDayParts = record
    Year, Month, Day: Word;
    WeekDay: Integer;            { Monday = 1 }
  end;

function PartsOf(Day: TDateTime): TDayParts;  { entry point }
begin
  if Day < EncodeDate(cFirstYear, 1, 1) then
    raise EMarketCalendarError.CreateFmt('the calendar starts with the ' +
      'year %d', [cFirstYear]);
  DecodeDate(Day, Result.Year, Result.Month, Result.Day);
  Result.WeekDay := DayOfWeek(Day) - 1;
  if Result.WeekDay = 0 then
    Result.WeekDay := 7;
end;

function IsListed(const P: TDayParts; const Days: array of Integer): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 0 to High(Days) do
    Result := Result or
      (Days[I] = P.Year * 10000 + P.Month * 100 + P.Day);
end;

{ The Friday before Easter Sunday (Gregorian computus) }
function GoodFriday(Year: Integer): TDateTime;
var
  Golden, Century, Skipped, Moon, Weekday, Total: Integer;
begin
  Golden := Year mod 19;
  Century := Year div 100;
  Skipped := Century - Century div 4;
  Moon := (Skipped - (8 * Century + 13) div 25 + 19 * Golden + 15) mod 30;
  Moon := Moon - (Moon div 28) * (1 - (Moon div 28) * (29 div (Moon + 1)) *
    ((21 - Golden) div 11));
  Weekday := (Year + Year div 4 + Moon + 2 - Skipped) mod 7;
  Total := Moon - Weekday;       { days from March 28 to Easter Sunday }
  Result := EncodeDate(Year, 3, 28) + Total - 2;
end;

{ Day is the Month/Date of the holiday, or the weekday beside it when that
  falls on a weekend }
function IsObserved(const P: TDayParts; Month, Date: Integer): Boolean;
var
  Holiday: TDateTime;
begin
  Holiday := EncodeDate(P.Year, Month, Date);
  case DayOfWeek(Holiday) of
    1: Holiday := Holiday + 1.0;
    7: Holiday := Holiday - 1.0;
  end;
  Result := Holiday = EncodeDate(P.Year, P.Month, P.Day);
end;

{ The Nth weekday of its month }
function IsNth(const P: TDayParts; Month, WeekDay, Nth: Integer): Boolean;
begin
  Result := (P.Month = Month) and (P.WeekDay = WeekDay) and
    ((P.Day - 1) div 7 + 1 = Nth);
end;

function IsHoliday(const P: TDayParts): Boolean;
begin
  Result :=
    { New Year; not moved to the year before when it is a Saturday }
    ((P.Month = 1) and ((P.Day = 1) or ((P.Day = 2) and (P.WeekDay = 1)))) or
    { Martin Luther King, Washington }
    ((P.Year >= 1998) and IsNth(P, 1, 1, 3)) or IsNth(P, 2, 1, 3) or
    (EncodeDate(P.Year, P.Month, P.Day) = GoodFriday(P.Year)) or
    { Memorial Day: the last Monday in May }
    ((P.Month = 5) and (P.WeekDay = 1) and (P.Day >= 25)) or
    ((P.Year >= 2022) and IsObserved(P, 6, 19)) or IsObserved(P, 7, 4) or
    { Labor Day, Thanksgiving }
    IsNth(P, 9, 1, 1) or IsNth(P, 11, 4, 4) or IsObserved(P, 12, 25) or
    { the presidential elections until 1980 }
    ((P.Year <= 1980) and (P.Year mod 4 = 0) and (P.Month = 11) and
      (P.WeekDay = 2) and (P.Day >= 2) and (P.Day <= 8));
end;

function IsSession(Day: TDateTime): Boolean;  { entry point }
var
  P: TDayParts;
begin
  P := PartsOf(Day);
  Result := (P.WeekDay <= 5) and not IsHoliday(P) and
    not IsListed(P, cClosedDays);
end;

function SessionClose(Day: TDateTime): TDateTime;  { entry point }
var
  P: TDayParts;
  Short: Boolean;
begin
  if not IsSession(Day) then
    raise EMarketCalendarError.Create('the market is closed on ' +
      FormatDateTime('yyyy-mm-dd', Day));
  P := PartsOf(Day);
  Short := IsListed(P, cShortDays) or
    { Christmas Eve, the day after Thanksgiving, around July 4 }
    ((P.Month = 12) and (P.Day = 24)) or
    ((P.Year >= 1992) and (P.Month = 11) and (P.WeekDay = 5) and
      (P.Day >= 23) and (P.Day <= 29)) or
    ((P.Year >= 1995) and (P.Month = 7) and (P.Day = 3) and
      ((P.WeekDay in [1, 2, 4]) or ((P.Year >= 2013) and
      (P.WeekDay = 3)))) or
    ((P.Year >= 1995) and (P.Year <= 2012) and (P.Month = 7) and
      (P.Day = 5) and (P.WeekDay = 5));
  if not Short then
    Result := EncodeTime(16, 0, 0, 0)
  else if P.Year < 1993 then
    Result := EncodeTime(14, 0, 0, 0)
  else
    Result := EncodeTime(13, 0, 0, 0);
end;

function SessionsInRange(First, Last: TDateTime): TDayArray;  { entry point }
var
  Count: Integer;
  Day: TDateTime;
begin
  Result := nil;
  Count := 0;
  Day := Int(First);
  while Day <= Last do
  begin
    if IsSession(Day) then
    begin
      if Count = Length(Result) then
        SetLength(Result, 2 * Count + 64);
      Result[Count] := Day;
      Inc(Count);
    end;
    Day := Day + 1.0;
  end;
  SetLength(Result, Count);
end;

function SessionOnOrAfter(Day: TDateTime): TDateTime;  { entry point }
begin
  Result := Int(Day);
  while not IsSession(Result) do
    Result := Result + 1.0;
end;

function SessionOnOrBefore(Day: TDateTime): TDateTime;  { entry point }
begin
  Result := Int(Day);
  while not IsSession(Result) do
    Result := Result - 1.0;
end;

function SessionOffset(Day: TDateTime; Count: Integer): TDateTime;
  { entry point }
var
  I: Integer;
begin
  if not IsSession(Day) then
    raise EMarketCalendarError.Create('the market is closed on ' +
      FormatDateTime('yyyy-mm-dd', Day));
  Result := Int(Day);
  for I := 1 to Abs(Count) do
    if Count > 0 then
      Result := SessionOnOrAfter(Result + 1.0)
    else
      Result := SessionOnOrBefore(Result - 1.0);
end;

{ ---- Schedules ---- }

{ A number that is the same for all days of a week or a month }
function PeriodOf(Day: TDateTime; Monthly: Boolean): Integer;
var
  Year, Month, DayOfMonth: Word;
begin
  if Monthly then
  begin
    DecodeDate(Day, Year, Month, DayOfMonth);
    Result := Year * 12 + Month;
  end
  else
    { day 2 of a TDateTime, 1900-01-01, is a Monday }
    Result := (Trunc(Day) - 2 + 7 * 100000) div 7;
end;

function Edges(const Days: TDayArray; Monthly, AtEnd: Boolean):
  TDayFlags;  { entry point }
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(Days));
  for I := 1 to High(Days) do
    if Days[I] <= Days[I - 1] then
      raise EMarketCalendarError.CreateFmt('the days are not in order at ' +
        'number %d', [I]);
  for I := 0 to High(Days) do
    if AtEnd then
      Result[I] := (I = High(Days)) or
        (PeriodOf(Days[I], Monthly) <> PeriodOf(Days[I + 1], Monthly))
    else
      Result[I] := (I = 0) or
        (PeriodOf(Days[I], Monthly) <> PeriodOf(Days[I - 1], Monthly));
end;

function WeekStarts(const Days: TDayArray): TDayFlags;
begin
  Result := Edges(Days, False, False);
end;

function MonthStarts(const Days: TDayArray): TDayFlags;
begin
  Result := Edges(Days, True, False);
end;

function WeekEnds(const Days: TDayArray): TDayFlags;
begin
  Result := Edges(Days, False, True);
end;

function MonthEnds(const Days: TDayArray): TDayFlags;
begin
  Result := Edges(Days, True, True);
end;

end.
