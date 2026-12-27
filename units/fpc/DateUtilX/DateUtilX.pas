unit DateUtilX;

{ DateUtilX - Free Pascal port of python-dateutil: relativedelta, easter and
  utils.

  Translated from python-dateutil 4.0.0 (dateutil/relativedelta.py,
  easter.py, utils.py and _common.py), which may be used under the Apache
  License 2.0 or the 3-clause BSD license; see LICENSE-dateutil.txt and
  NOTICE.md. The rest of the package is in the units beside this one:

    DateUtilTz   dateutil.tz: UTC, fixed offsets, the zone of the host, the
                 IANA database, zones from a TZ text
    DateParser   dateutil.parser: dates as people write them, and ISO 8601
    RRule        dateutil.rrule: dates that repeat, as in calendars
    ICalTz       dateutil.tz.tzical: zones out of iCalendar files

  Dates with a time are the TDateTimeTz of the unit DateTimeTz.

  A TRelativeDelta is a distance in years, months, days and so on, and may
  also set fields to a value:

    // a month later, on its last Friday
    D := DateUtilX.Relative(0, 1) + DateUtilX.Absolute(cNone, cNone, 31,
      DateUtilX.Nth(FR, -1));
    Next := DateUtilX.Add(DT, D);

  Adaptations:
    - relativedelta's keyword arguments are three functions, Relative (the
      plural names), Absolute (the singular ones) and YearDay/NlYearDay,
      whose results are added. relativedelta(dt1, dt2) is Between.
    - None for a field is cNone, and for a weekday cNoWeekday.
    - A date and a datetime are different types here. AddToDate raises
      where Python would turn a date into a datetime, which is when the
      delta has hours or smaller units.
    - Absolute values with a fraction, which are deprecated, cannot be
      given. Relative days to microseconds are of type Double, as they may
      have a fraction.
    - Not here: hash() of a relativedelta.
  Down-port seams:
    - operators and default parameter values -> plain functions
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, DateTimeX, DateTimeTz;

const
  { None, for a field that is not set }
  cNone = Low(Integer);

type
  { ValueError in Python }
  EDateUtilError = class(EDateTimeError);

  { a day of the week, 0 for Monday; N counts such days: 1 for the first,
    -1 for the last, 0 for None }
  TWeekday = record
    Day: Integer;
    N: Integer;
  end;
  TWeekdayArray = array of TWeekday;

  TRelativeDelta = record
    Years, Months: Int64;
    Days: Double;
    LeapDays: Integer;
    Hours, Minutes, Seconds, Microseconds: Double;
    { the fields that are set to a value }
    Year, Month, Day: Integer;
    Weekday: TWeekday;
    Hour, Minute, Second, Microsecond: Integer;
  end;

const
  MO: TWeekday = (Day: 0; N: 0);
  TU: TWeekday = (Day: 1; N: 0);
  WE: TWeekday = (Day: 2; N: 0);
  TH: TWeekday = (Day: 3; N: 0);
  FR: TWeekday = (Day: 4; N: 0);
  SA: TWeekday = (Day: 5; N: 0);
  SU: TWeekday = (Day: 6; N: 0);
  cNoWeekday: TWeekday = (Day: cNone; N: 0);

  { the methods of Easter }
  EASTER_JULIAN = 1;
  EASTER_ORTHODOX = 2;
  EASTER_WESTERN = 3;

{ ---- weekday ---- }

{ FR(-1) is Nth(FR, -1) }
function Nth(const Day: TWeekday; N: Integer): TWeekday;
{ MO, or MO(+2) }
function WeekdayRepr(const Day: TWeekday): string;

{ ---- relativedelta ---- }

function Relative(Years: Int64 = 0; Months: Int64 = 0; Days: Double = 0;
  Hours: Double = 0; Minutes: Double = 0; Seconds: Double = 0;
  Microseconds: Double = 0; Weeks: Double = 0;
  LeapDays: Integer = 0): TRelativeDelta;
function Absolute(Year: Integer = cNone; Month: Integer = cNone;
  Day: Integer = cNone): TRelativeDelta; overload;
function Absolute(Year, Month, Day: Integer; const Weekday: TWeekday;
  Hour: Integer = cNone; Minute: Integer = cNone; Second: Integer = cNone;
  Microsecond: Integer = cNone): TRelativeDelta; overload;
{ relativedelta(weekday=...): the next such day, or this one }
function OnWeekday(const Weekday: TWeekday): TRelativeDelta;
{ relativedelta(yearday=N): the day of the year; NlYearDay counts as if no
  year was a leap year }
function YearDay(N: Integer): TRelativeDelta;
function NlYearDay(N: Integer): TRelativeDelta;
{ relativedelta(A, B): what has to be added to B to get A }
function Between(const A, B: TDateTimeTz): TRelativeDelta; overload;
function Between(const A, B: TDateRec): TRelativeDelta; overload;

{ carries over what is more than a full minute, hour, day or year. The
  functions here do it; it is needed after a change of the fields. }
procedure Fix(var D: TRelativeDelta);
{ only whole numbers in the relative fields }
function Normalized(const D: TRelativeDelta): TRelativeDelta;
{ the full weeks in the days }
function Weeks(const D: TRelativeDelta): Int64;
function HasTime(const D: TRelativeDelta): Boolean;
{ bool(): False if it changes nothing }
function IsTrue(const D: TRelativeDelta): Boolean;
function AbsDelta(const D: TRelativeDelta): TRelativeDelta;
function Repr(const D: TRelativeDelta): string;

{ dt + delta and dt - delta }
function Add(const DT: TDateTimeTz; const D: TRelativeDelta): TDateTimeTz;
function Subtract(const DT: TDateTimeTz;
  const D: TRelativeDelta): TDateTimeTz;
function AddToDate(const Date: TDateRec; const D: TRelativeDelta): TDateRec;

operator + (const A, B: TRelativeDelta): TRelativeDelta;
operator + (const A: TRelativeDelta; const B: TTimedelta): TRelativeDelta;
operator - (const A, B: TRelativeDelta): TRelativeDelta;
operator - (const A: TRelativeDelta): TRelativeDelta;
operator * (const A: TRelativeDelta; Factor: Double): TRelativeDelta;
operator / (const A: TRelativeDelta; Divisor: Double): TRelativeDelta;
operator = (const A, B: TRelativeDelta): Boolean;

{ ---- easter ---- }

{ the Sunday of Easter }
function Easter(Year: Integer; Method: Integer = EASTER_WESTERN): TDateRec;

{ ---- utils ---- }

{ midnight of today }
function Today(Tz: TTzInfo = nil): TDateTimeTz;
{ DT with the zone Tz, if it has none }
function DefaultTzInfo(const DT: TDateTimeTz; Tz: TTzInfo): TDateTimeTz;
{ True if A and B are not more than Delta apart }
function WithinDelta(const A, B: TDateTimeTz;
  const Delta: TTimedelta): Boolean;

implementation

uses
  Math, FormatX;

const
  WeekdayNames: array[0..6] of string = ('MO', 'TU', 'WE', 'TH', 'FR', 'SA',
    'SU');

{ ---- weekday ---- }

function Nth(const Day: TWeekday; N: Integer): TWeekday;
begin
  Result.Day := Day.Day;
  Result.N := N;
end;

function WeekdayRepr(const Day: TWeekday): string;
begin
  Result := WeekdayNames[Day.Day];
  if Day.N > 0 then
    Result := Result + '(+' + IntToStr(Day.N) + ')'
  else if Day.N < 0 then
    Result := Result + '(' + IntToStr(Day.N) + ')';
end;

{ ---- relativedelta ---- }

function EmptyDelta: TRelativeDelta;
begin
  Result.Years := 0;
  Result.Months := 0;
  Result.Days := 0;
  Result.LeapDays := 0;
  Result.Hours := 0;
  Result.Minutes := 0;
  Result.Seconds := 0;
  Result.Microseconds := 0;
  Result.Year := cNone;
  Result.Month := cNone;
  Result.Day := cNone;
  Result.Weekday := cNoWeekday;
  Result.Hour := cNone;
  Result.Minute := cNone;
  Result.Second := cNone;
  Result.Microsecond := cNone;
end;

function Relative(Years: Int64; Months: Int64; Days: Double; Hours: Double;
  Minutes: Double; Seconds: Double; Microseconds: Double; Weeks: Double;
  LeapDays: Integer): TRelativeDelta;
begin
  Result := EmptyDelta;
  Result.Years := Years;
  Result.Months := Months;
  Result.Days := Days + Weeks * 7;
  Result.LeapDays := LeapDays;
  Result.Hours := Hours;
  Result.Minutes := Minutes;
  Result.Seconds := Seconds;
  Result.Microseconds := Microseconds;
  Fix(Result);
end;

function Absolute(Year: Integer; Month: Integer;
  Day: Integer): TRelativeDelta;
begin
  Result := Absolute(Year, Month, Day, cNoWeekday);
end;

function Absolute(Year, Month, Day: Integer; const Weekday: TWeekday;
  Hour: Integer; Minute: Integer; Second: Integer;
  Microsecond: Integer): TRelativeDelta;
begin
  Result := EmptyDelta;
  Result.Year := Year;
  Result.Month := Month;
  Result.Day := Day;
  Result.Weekday := Weekday;
  Result.Hour := Hour;
  Result.Minute := Minute;
  Result.Second := Second;
  Result.Microsecond := Microsecond;
end;

function OnWeekday(const Weekday: TWeekday): TRelativeDelta;
begin
  Result := EmptyDelta;
  Result.Weekday := Weekday;
end;

{ month and day of the day N of a year without 29 February }
procedure SetYearDay(var D: TRelativeDelta; N: Integer);
const
  YearDays: array[1..12] of Integer = (31, 59, 90, 120, 151, 181, 212, 243,
    273, 304, 334, 366);
var
  M: Integer;
begin
  { 0 is as good as None }
  if N = 0 then
    Exit;
  for M := 1 to 12 do
    if N <= YearDays[M] then
    begin
      D.Month := M;
      if M = 1 then
        D.Day := N
      else
        D.Day := N - YearDays[M - 1];
      Exit;
    end;
  { DOWNPORT: raise -> error code }
  raise EDateUtilError.CreateFmt('invalid year day (%d)', [N]);
end;

function YearDay(N: Integer): TRelativeDelta;
begin
  Result := EmptyDelta;
  { Days after February are converted as common-year days, and leapdays=-1
    moves them back over Feb 29 in leap years. Day 366 becomes December 32,
    which is clamped to December 31, so it must not be moved back. }
  if (N > 59) and (N < 366) then
    Result.LeapDays := -1;
  SetYearDay(Result, N);
end;

function NlYearDay(N: Integer): TRelativeDelta;
begin
  Result := EmptyDelta;
  SetYearDay(Result, N);
end;

{ divmod() of a value whose sign is taken off, and put back afterwards }
procedure Carry(var Low, High: Double; Base: Double);
var
  A, Rest: Double;
  S: Integer;
begin
  if Abs(Low) <= Base - 1 then
    Exit;
  S := 1;
  if Low < 0 then
    S := -1;
  A := Abs(Low);
  { exact, as fmod is }
  Rest := Math.FMod(A, Base);
  Low := Rest * S;
  High := High + Round((A - Rest) / Base) * S;
end;

procedure Fix(var D: TRelativeDelta);
begin
  Carry(D.Microseconds, D.Seconds, 1000000);
  Carry(D.Seconds, D.Minutes, 60);
  Carry(D.Minutes, D.Hours, 60);
  Carry(D.Hours, D.Days, 24);
  if Abs(D.Months) > 11 then
  begin
    D.Years := D.Years + D.Months div 12;
    D.Months := D.Months mod 12;
  end;
end;

{ round(X, Digits) }
function RoundTo(X: Double; Digits: Integer): Double;
var
  Code: Integer;
begin
  Val(FormatX.FormatPercent('%.' + IntToStr(Digits) + 'f',
    [FormatX.FmtFloat(X)]), Result, Code);
  if Code <> 0 then
    Result := X;
end;

function Normalized(const D: TRelativeDelta): TRelativeDelta;
var
  F: Double;
begin
  Result := D;
  { Cascade remainders down (rounding each to roughly nearest
    microsecond) }
  Result.Days := Int(D.Days);
  F := RoundTo(D.Hours + 24 * (D.Days - Result.Days), 11);
  Result.Hours := Int(F);
  F := RoundTo(D.Minutes + 60 * (F - Result.Hours), 10);
  Result.Minutes := Int(F);
  F := RoundTo(D.Seconds + 60 * (F - Result.Minutes), 8);
  Result.Seconds := Int(F);
  Result.Microseconds := Round(D.Microseconds + 1e6 * (F - Result.Seconds));
  { carries overflow back up }
  Fix(Result);
end;

function Weeks(const D: TRelativeDelta): Int64;
begin
  Result := Trunc(D.Days / 7.0);
end;

function HasTime(const D: TRelativeDelta): Boolean;
begin
  Result := (D.Hours <> 0) or (D.Minutes <> 0) or (D.Seconds <> 0) or
    (D.Microseconds <> 0) or (D.Hour <> cNone) or (D.Minute <> cNone) or
    (D.Second <> cNone) or (D.Microsecond <> cNone);
end;

function IsTrue(const D: TRelativeDelta): Boolean;
begin
  Result := (D.Years <> 0) or (D.Months <> 0) or (D.Days <> 0) or
    (D.LeapDays <> 0) or (D.Year <> cNone) or (D.Month <> cNone) or
    (D.Day <> cNone) or (D.Weekday.Day <> cNone) or HasTime(D);
end;

function AbsDelta(const D: TRelativeDelta): TRelativeDelta;
begin
  Result := D;
  Result.Years := Abs(D.Years);
  Result.Months := Abs(D.Months);
  Result.Days := Abs(D.Days);
  Result.Hours := Abs(D.Hours);
  Result.Minutes := Abs(D.Minutes);
  Result.Seconds := Abs(D.Seconds);
  Result.Microseconds := Abs(D.Microseconds);
end;

function Repr(const D: TRelativeDelta): string;
var
  Text: string;

  procedure Put(const Item: string);
  begin
    if Text <> '' then
      Text := Text + ', ';
    Text := Text + Item;
  end;

  procedure PutRelative(const Name: string; Value: Double);
  begin
    if Value <> 0 then
      Put(Name + '=' + FormatX.FormatPercent('%+g',
        [FormatX.FmtFloat(Value)]));
  end;

  procedure PutAbsolute(const Name: string; Value: Integer);
  begin
    if Value <> cNone then
      Put(Name + '=' + IntToStr(Value));
  end;

begin
  Text := '';
  PutRelative('years', D.Years);
  PutRelative('months', D.Months);
  PutRelative('days', D.Days);
  PutRelative('leapdays', D.LeapDays);
  PutRelative('hours', D.Hours);
  PutRelative('minutes', D.Minutes);
  PutRelative('seconds', D.Seconds);
  PutRelative('microseconds', D.Microseconds);
  PutAbsolute('year', D.Year);
  PutAbsolute('month', D.Month);
  PutAbsolute('day', D.Day);
  if D.Weekday.Day <> cNone then
    Put('weekday=' + WeekdayRepr(D.Weekday));
  PutAbsolute('hour', D.Hour);
  PutAbsolute('minute', D.Minute);
  PutAbsolute('second', D.Second);
  PutAbsolute('microsecond', D.Microsecond);
  Result := 'relativedelta(' + Text + ')';
end;

function DaysDelta(Days: Int64): TTimedelta;
begin
  Result := DateTimeX.TimedeltaMake(Days, 0, 0);
end;

function Add(const DT: TDateTimeTz; const D: TRelativeDelta): TDateTimeTz;
var
  Year, Limit: Int64;
  Month, Day, Weekday, N, Jump: Integer;
  Days: Double;
begin
  { None and 0 both leave the field as it is }
  if (D.Year <> cNone) and (D.Year <> 0) then
    Year := D.Year
  else
    Year := DT.Date.Year;
  Year := Year + D.Years;
  Month := DT.Date.Month;
  if (D.Month <> cNone) and (D.Month <> 0) then
    Month := D.Month;
  if D.Months <> 0 then
  begin
    Month := Month + D.Months;
    if Month > 12 then
    begin
      Inc(Year);
      Dec(Month, 12);
    end
    else if Month < 1 then
    begin
      Dec(Year);
      Inc(Month, 12);
    end;
  end;
  if (Month < 1) or (Month > 12) then
    { DOWNPORT: raise -> error code }
    raise EDateUtilError.CreateFmt('bad month number %d; must be 1-12',
      [Month]);
  if (Year < MinYear) or (Year > MaxYear) then
    { DOWNPORT: raise -> error code }
    raise EDateTimeError.CreateFmt('year %d is out of range', [Year]);
  Day := DT.Date.Day;
  if (D.Day <> cNone) and (D.Day <> 0) then
    Day := D.Day;
  Limit := DateTimeX.DaysInMonth(Year, Month);
  if Day > Limit then
    Day := Limit;
  Result := DT;
  Result.Date.Year := Year;
  Result.Date.Month := Month;
  Result.Date.Day := Day;
  if D.Hour <> cNone then
    Result.Time.Hour := D.Hour;
  if D.Minute <> cNone then
    Result.Time.Minute := D.Minute;
  if D.Second <> cNone then
    Result.Time.Second := D.Second;
  if D.Microsecond <> cNone then
    Result.Time.Microsecond := D.Microsecond;
  DateTimeTz.Check(Result);
  Days := D.Days;
  if (D.LeapDays <> 0) and (Month > 2) and DateTimeX.IsLeapYear(Year) then
    Days := Days + D.LeapDays;
  Result := DateTimeTz.Add(Result, DateTimeX.TimedeltaMakeFloat(Days,
    D.Seconds, D.Microseconds, 0, D.Minutes, D.Hours));
  if D.Weekday.Day <> cNone then
  begin
    N := D.Weekday.N;
    if N = 0 then
      N := 1;
    Weekday := DateTimeX.DateWeekday(Result.Date);
    Jump := (Abs(N) - 1) * 7;
    if N > 0 then
      Jump := Jump + (7 - Weekday + D.Weekday.Day) mod 7
    else
      Jump := -(Jump + (Weekday - D.Weekday.Day + 7) mod 7);
    Result := DateTimeTz.Add(Result, DaysDelta(Jump));
  end;
end;

function Subtract(const DT: TDateTimeTz;
  const D: TRelativeDelta): TDateTimeTz;
begin
  Result := Add(DT, -D);
end;

function AddToDate(const Date: TDateRec; const D: TRelativeDelta): TDateRec;
begin
  if HasTime(D) then
    { DOWNPORT: raise -> error code }
    raise EDateUtilError.Create(
      'a relativedelta with a time needs a datetime, not a date');
  Result := Add(DateTimeTz.Make(Date.Year, Date.Month, Date.Day), D).Date;
end;

procedure SetMonths(var D: TRelativeDelta; Months: Int64);
begin
  D.Years := Months div 12;
  D.Months := Months mod 12;
end;

function Between(const A, B: TDateTimeTz): TRelativeDelta;
var
  Months: Int64;
  Moved: TDateTimeTz;
  Delta: TTimedelta;
  Step: Integer;
begin
  Result := EmptyDelta;
  { Get year / month delta between the two }
  Months := (A.Date.Year - B.Date.Year) * 12 + (A.Date.Month - B.Date.Month);
  SetMonths(Result, Months);
  { Remove the year/month delta so the timedelta is just well-defined time
    units (seconds, days and microseconds) }
  Moved := Add(B, Result);
  { If we've overshot our target, make an adjustment }
  if DateTimeTz.Compare(A, B) < 0 then
    Step := 1
  else
    Step := -1;
  while DateTimeTz.Compare(A, Moved) * Step > 0 do
  begin
    Months := Months + Step;
    SetMonths(Result, Months);
    Moved := Add(B, Result);
  end;
  { Get the timedelta between the "months-adjusted" date and A }
  Delta := DateTimeTz.Diff(A, Moved);
  Result.Seconds := Delta.Seconds + Delta.Days * 86400;
  Result.Microseconds := Delta.Microseconds;
  Fix(Result);
end;

function Between(const A, B: TDateRec): TRelativeDelta;
begin
  Result := Between(DateTimeTz.Make(A.Year, A.Month, A.Day),
    DateTimeTz.Make(B.Year, B.Month, B.Day));
end;

{ First, or Second if First is None }
function Either(First, Second: Integer): Integer;
begin
  if First <> cNone then
    Result := First
  else
    Result := Second;
end;

{ Main with the absolute fields that it lacks taken from Other }
procedure FillAbsolute(var Main: TRelativeDelta;
  const First, Second: TRelativeDelta);
begin
  Main.LeapDays := First.LeapDays;
  if Main.LeapDays = 0 then
    Main.LeapDays := Second.LeapDays;
  Main.Year := Either(First.Year, Second.Year);
  Main.Month := Either(First.Month, Second.Month);
  Main.Day := Either(First.Day, Second.Day);
  Main.Weekday := First.Weekday;
  if Main.Weekday.Day = cNone then
    Main.Weekday := Second.Weekday;
  Main.Hour := Either(First.Hour, Second.Hour);
  Main.Minute := Either(First.Minute, Second.Minute);
  Main.Second := Either(First.Second, Second.Second);
  Main.Microsecond := Either(First.Microsecond, Second.Microsecond);
end;

operator + (const A, B: TRelativeDelta): TRelativeDelta;
begin
  Result.Years := A.Years + B.Years;
  Result.Months := A.Months + B.Months;
  Result.Days := A.Days + B.Days;
  Result.Hours := A.Hours + B.Hours;
  Result.Minutes := A.Minutes + B.Minutes;
  Result.Seconds := A.Seconds + B.Seconds;
  Result.Microseconds := A.Microseconds + B.Microseconds;
  { the second one wins }
  FillAbsolute(Result, B, A);
  Fix(Result);
end;

operator + (const A: TRelativeDelta; const B: TTimedelta): TRelativeDelta;
begin
  Result := A;
  Result.Days := A.Days + B.Days;
  Result.Seconds := A.Seconds + B.Seconds;
  Result.Microseconds := A.Microseconds + B.Microseconds;
  Fix(Result);
end;

operator - (const A, B: TRelativeDelta): TRelativeDelta;
begin
  Result.Years := A.Years - B.Years;
  Result.Months := A.Months - B.Months;
  Result.Days := A.Days - B.Days;
  Result.Hours := A.Hours - B.Hours;
  Result.Minutes := A.Minutes - B.Minutes;
  Result.Seconds := A.Seconds - B.Seconds;
  Result.Microseconds := A.Microseconds - B.Microseconds;
  { here the first one wins }
  FillAbsolute(Result, A, B);
  Fix(Result);
end;

operator - (const A: TRelativeDelta): TRelativeDelta;
begin
  Result := A;
  Result.Years := -A.Years;
  Result.Months := -A.Months;
  Result.Days := -A.Days;
  Result.Hours := -A.Hours;
  Result.Minutes := -A.Minutes;
  Result.Seconds := -A.Seconds;
  Result.Microseconds := -A.Microseconds;
end;

operator * (const A: TRelativeDelta; Factor: Double): TRelativeDelta;
begin
  Result := A;
  Result.Years := Trunc(A.Years * Factor);
  Result.Months := Trunc(A.Months * Factor);
  Result.Days := Int(A.Days * Factor);
  Result.Hours := Int(A.Hours * Factor);
  Result.Minutes := Int(A.Minutes * Factor);
  Result.Seconds := Int(A.Seconds * Factor);
  Result.Microseconds := Int(A.Microseconds * Factor);
  Fix(Result);
end;

operator / (const A: TRelativeDelta; Divisor: Double): TRelativeDelta;
var
  Reciprocal: Double;
begin
  if Divisor = 0 then
    { DOWNPORT: raise -> error code }
    raise EDateUtilError.Create('float division by zero');
  { Python multiplies by the reciprocal as well }
  Reciprocal := 1 / Divisor;
  Result := A * Reciprocal;
end;

operator = (const A, B: TRelativeDelta): Boolean;
var
  NA, NB: Integer;
begin
  { MO and MO(+1) are the same }
  NA := A.Weekday.N;
  if NA = 0 then
    NA := 1;
  NB := B.Weekday.N;
  if NB = 0 then
    NB := 1;
  Result := (A.Weekday.Day = B.Weekday.Day) and
    ((A.Weekday.Day = cNone) or (NA = NB)) and
    (A.Years = B.Years) and (A.Months = B.Months) and
    (A.Days = B.Days) and (A.Hours = B.Hours) and
    (A.Minutes = B.Minutes) and (A.Seconds = B.Seconds) and
    (A.Microseconds = B.Microseconds) and (A.LeapDays = B.LeapDays) and
    (A.Year = B.Year) and (A.Month = B.Month) and (A.Day = B.Day) and
    (A.Hour = B.Hour) and (A.Minute = B.Minute) and
    (A.Second = B.Second) and (A.Microsecond = B.Microsecond);
end;

{ ---- easter ---- }

function Easter(Year: Integer; Method: Integer): TDateRec;
var
  G, C, H, I, J, P, E: Integer;
begin
  if (Method < 1) or (Method > 3) then
    { DOWNPORT: raise -> error code }
    raise EDateUtilError.Create('invalid method');
  { g - Golden year - 1
    c - Century
    h - (23 - Epact) mod 30
    i - Number of days from March 21 to Paschal Full Moon
    j - Weekday for PFM (0=Sunday, etc)
    p - Number of days from March 21 to Sunday on or before PFM
        (-6 to 28 methods 1 & 3, to 56 for method 2)
    e - Extra days to add for method 2 (converting Julian date to Gregorian
        date) }
  G := Year mod 19;
  E := 0;
  if Method < 3 then
  begin
    { Old method }
    I := (19 * G + 15) mod 30;
    J := (Year + Year div 4 + I) mod 7;
    if Method = 2 then
    begin
      { Extra dates to convert Julian to Gregorian date }
      E := 10;
      if Year > 1600 then
        E := E + Year div 100 - 16 - (Year div 100 - 16) div 4;
    end;
  end
  else
  begin
    { New method }
    C := Year div 100;
    H := (C - C div 4 - (8 * C + 13) div 25 + 19 * G + 15) mod 30;
    I := H - (H div 28) * (1 - (H div 28) * (29 div (H + 1)) *
      ((21 - G) div 11));
    { the sum is below 0 in no year that a date can have }
    J := (Year + Year div 4 + I + 2 - C + C div 4) mod 7;
  end;
  { p can be from -6 to 56 corresponding to dates 22 March to 23 May (later
    dates apply to method 2, although 23 May never actually occurs) }
  P := I - J + E;
  Result := DateTimeX.DateCreate(Year, 3 + (P + 26) div 30,
    1 + (P + 27 + (P + 6) div 40) mod 31);
end;

{ ---- utils ---- }

function Today(Tz: TTzInfo): TDateTimeTz;
begin
  Result := DateTimeTz.Now(Tz);
  Result.Time := DateTimeX.TimeMin;
  Result.Fold := 0;
end;

function DefaultTzInfo(const DT: TDateTimeTz; Tz: TTzInfo): TDateTimeTz;
begin
  Result := DT;
  if Result.Tz = nil then
    Result.Tz := Tz;
end;

function WithinDelta(const A, B: TDateTimeTz;
  const Delta: TTimedelta): Boolean;
var
  Limit, Distance: TTimedelta;
begin
  Limit := DateTimeX.TimedeltaAbs(Delta);
  Distance := DateTimeX.TimedeltaAbs(DateTimeTz.Diff(A, B));
  Result := DateTimeX.TimedeltaCompare(Distance, Limit) <= 0;
end;

end.
