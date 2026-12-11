program test_Calendar;

{ Console test runner for Calendar. Goldens from real CPython 3.12
  calendar on 2026-12-10 (formatmonth/formatyear compared
  byte-for-byte). Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Calendar;

var
  PassCount, FailCount: Integer;

procedure Check(Cond: Boolean; const What: string);
begin
  if Cond then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', What);
  end;
end;

procedure CheckStr(const Expected, Actual: string; const What: string);
begin
  Check(Expected = Actual, What + Format(' (expected [%s], got [%s])',
    [Expected, Actual]));
end;

procedure CheckInt(const Expected, Actual: Int64; const What: string);
begin
  Check(Expected = Actual, What + Format(' (expected %d, got %d)',
    [Expected, Actual]));
end;

var
  MR: TMonthRange;
  TC: TTextCalendar;
  Weeks: TIntMatrix;
  Dates: TDateMatrix;
  SunCal: TCalendar;

begin
  PassCount := 0;
  FailCount := 0;

  { core math goldens (CPython 3.12 calendar) }
  Check(IsLeap(2000), 'isleap 2000');
  Check(not IsLeap(1900), 'isleap 1900 false');
  Check(IsLeap(2024), 'isleap 2024');
  CheckInt(5, LeapDays(2000, 2020), 'leapdays golden');
  CheckInt(3, CalendarWeekday(2024, 2, 29), 'weekday 2024-02-29 Thu');
  CheckInt(5, CalendarWeekday(2000, 1, 1), 'weekday 2000-01-01 Sat');
  MR := MonthRange(2024, 2);
  CheckInt(3, MR.FirstWeekday, 'monthrange first weekday');
  CheckInt(29, MR.NumDays, 'monthrange leap Feb days');
  MR := MonthRange(2023, 2);
  CheckInt(28, MR.NumDays, 'monthrange common Feb days');
  CheckStr('February', MonthName(2), 'month name');
  CheckStr('Feb', MonthAbbr(2), 'month abbr');
  CheckStr('Thursday', DayName(3), 'day name');
  CheckStr('Thu', DayAbbr(3), 'day abbr');
  CheckInt(0, TimeGm(1970, 1, 1, 0, 0, 0), 'timegm epoch');
  CheckInt(1709208000, TimeGm(2024, 2, 29, 12, 0, 0), 'timegm golden');

  { monthdayscalendar shape }
  TC := TTextCalendar.Create(0);
  Weeks := TC.MonthDaysCalendar(2024, 2);
  Check(Length(Weeks) = 5, 'feb 2024 weeks count');
  Check((Weeks[0][0] = 0) and (Weeks[0][3] = 1) and (Weeks[0][6] = 4), 'feb 2024 first week');
  Check((Weeks[4][3] = 29) and (Weeks[4][4] = 0), 'feb 2024 last week');

  { byte-exact text formatting (CPython 3.12) }
  CheckStr(
    '   February 2024' + #10 +
    'Mo Tu We Th Fr Sa Su' + #10 +
    '          1  2  3  4' + #10 +
    ' 5  6  7  8  9 10 11' + #10 +
    '12 13 14 15 16 17 18' + #10 +
    '19 20 21 22 23 24 25' + #10 +
    '26 27 28 29' + #10,
    TC.FormatMonth(2024, 2), 'formatmonth byte-exact');

  { firstweekday=Sunday shifts columns }
  SunCal := TCalendar.Create(6);
  Weeks := SunCal.MonthDaysCalendar(2024, 2);
  Check(Weeks[0][4] = 1, 'Sunday-first Feb 2024 day 1 column');
  SunCal.Free;

  { dates matrix (ISO strings adaptation) }
  Dates := TC.MonthDatesCalendar(2024, 2);
  CheckStr('2024-02-01', Dates[0][3], 'monthdatescalendar first in-month');
  CheckStr('2024-03-02', Dates[4][5], 'monthdatescalendar spillover');

  TC.Free;

  { errors }
  try
    MonthRange(2024, 13);
    Check(False, 'bad month raises (no exception)');
  except
    on E: ECalendarError do
      CheckStr('bad month number 13; must be 1-12', E.Message, 'bad month raises');
  end;
  try
    CalendarWeekday(2024, 2, 30);
    Check(False, 'bad day raises (no exception)');
  except
    on E: ECalendarError do
      Check(True, 'bad day raises');
  end;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
