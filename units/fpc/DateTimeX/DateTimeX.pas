unit DateTimeX;

{ DateTimeX - Free Pascal port of Python's datetime module (core subset).

  Translated from CPython 3.12.13 Modules/_datetimemodule.c (the C
  implementation that `import datetime` uses) and Lib/_strptime.py, with
  Lib/_pydatetime.py as the readable reference. See NOTICE.md for
  attribution and the change summary (PSF-2.0; full license text in
  LICENSE-PSF.txt).

  Scope / adaptations:
    - Naive and fixed-offset timezones only (timezone(timedelta) without
      a name); tzinfo subclasses, names, fold and times with a zone are
      in the unit DateTimeTz, and DST rules live in ZoneInfo. A
      fixed offset is OffsetSeconds plus OffsetMicroseconds (same sign),
      so offsets such as +05:30:15.5 round-trip as in CPython.
    - timedelta arithmetic follows the C module exactly: totals go
      through Python-int (TBigNum) microseconds, float scaling uses
      as_integer_ratio and round-half-even division, total_seconds() is
      a correctly rounded division, and out-of-range results raise the
      C messages ("days=...; must have magnitude <= 999999999", "Python
      int too large to convert to C int").
    - fromisoformat translates parse_isoformat_date/_time and the
      separator search: basic and extended dates, ISO week dates
      (YYYY-Www[-D], YYYYWww[D]), any one-character separator, HH[MM[SS]]
      with or without colons, '.' or ',' fractions (extra digits
      truncated), Z and +-HH[:MM[:SS[.ffffff]]] offsets.
    - strftime handles %z, %:z, %Z and %f as CPython does and renders the
      remaining codes as glibc's strftime does in the C locale (CPython
      passes them to the platform): unpadded %Y/%G/%C, space-padded
      %e/%k/%l, %c/%x/%X/%D/%F/%T/%R/%r, %n/%t; unknown codes are copied
      through. glibc's flags, widths and modifiers are there too (%-d,
      %_H, %05Y, %^a, %#p, %Ey), on every platform. %s is the local time's
      count of seconds: it needs the DateTimeLocal unit, and is copied
      through without it.
    - strptime is _strptime.py over the Re unit: the same per-directive
      regexes (C locale names, %c/%x/%X), IGNORECASE matching and the
      same resolution rules. %Z matches the names time.tzname gives on a
      UTC host ('utc', 'gmt'); host time-zone names are not consulted.
      StrptimeParse gives every field and takes the names of the zones;
      the TimeX unit (time.strptime) uses it.
    - Also ported: isocalendar/fromisocalendar, ctime, combine,
      time.fromisoformat, timestamp() of aware values, fromtimestamp
      with a fixed offset, utcfromtimestamp (no DeprecationWarning),
      now()/now(tz)/utcnow()/date.today(). What needs the host's rules
      for local time (timestamp() of a naive datetime, fromtimestamp()
      without tz, astimezone(), fold) is in the DateTimeLocal unit, which
      calls the C library; here a naive timestamp() raises. The clock
      behind now() is DateTimeClockHook; the default reads SysUtils.Now
      and GetLocalTimeOffset, so it has millisecond resolution and uses
      the current local offset (DateTimeLocal sets one with microseconds).
      replace() is a record copy with the field
      changed (re-check with DateTimeCreate if needed).
    - Errors map to EDateTimeError with CPython 3.12 messages; the
      Python exception class (ValueError, OverflowError, TypeError,
      ZeroDivisionError) is not distinguished.
  Layers: this unit is entirely portable core. The FPC veneer is deferred.
  Down-port seams:
    - default parameter values -> explicit overloads
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils;

type
  EDateTimeError = class(EArgumentException);

  TDateRec = record
    Year: Integer;
    Month: Integer;
    Day: Integer;
  end;

  TTimeRec = record
    Hour: Integer;
    Minute: Integer;
    Second: Integer;
    Microsecond: Integer;
  end;

  { A fixed offset is OffsetSeconds * 10^6 + OffsetMicroseconds
    microseconds; both parts carry the offset's sign. }
  TDateTimeRec = record
    Date: TDateRec;
    Time: TTimeRec;
    HasTz: Boolean;
    OffsetSeconds: Integer;
    OffsetMicroseconds: Integer;
  end;

  { Normalised invariant: 0 <= Seconds < 86400, 0 <= Micros < 1000000,
    Days in [-999999999, 999999999] (sign carried by Days). }
  TTimedelta = record
    Days: Int64;
    Seconds: Int64;
    Microseconds: Int64;
  end;

const
  { datetime.MINYEAR and MAXYEAR }
  MinYear = 1;
  MaxYear = 9999;

  { date.min, max and resolution, and those of the other classes }
  DateMin: TDateRec = (Year: MinYear; Month: 1; Day: 1);
  DateMax: TDateRec = (Year: MaxYear; Month: 12; Day: 31);
  DateResolution: TTimedelta = (Days: 1; Seconds: 0; Microseconds: 0);
  TimeMin: TTimeRec = (Hour: 0; Minute: 0; Second: 0; Microsecond: 0);
  TimeMax: TTimeRec = (Hour: 23; Minute: 59; Second: 59;
    Microsecond: 999999);
  TimeResolution: TTimedelta = (Days: 0; Seconds: 0; Microseconds: 1);
  DateTimeMin: TDateTimeRec = (
    Date: (Year: MinYear; Month: 1; Day: 1);
    Time: (Hour: 0; Minute: 0; Second: 0; Microsecond: 0);
    HasTz: False; OffsetSeconds: 0; OffsetMicroseconds: 0);
  DateTimeMax: TDateTimeRec = (
    Date: (Year: MaxYear; Month: 12; Day: 31);
    Time: (Hour: 23; Minute: 59; Second: 59; Microsecond: 999999);
    HasTz: False; OffsetSeconds: 0; OffsetMicroseconds: 0);
  DateTimeResolution: TTimedelta = (Days: 0; Seconds: 0; Microseconds: 1);
  TimedeltaMin: TTimedelta = (Days: -999999999; Seconds: 0;
    Microseconds: 0);
  TimedeltaMax: TTimedelta = (Days: 999999999; Seconds: 86399;
    Microseconds: 999999);
  TimedeltaResolution: TTimedelta = (Days: 0; Seconds: 0;
    Microseconds: 1);

{ ---- date ---- }
function DateCreate(Year, Month, Day: Integer): TDateRec;
function IsLeapYear(Year: Integer): Boolean;
function DaysInMonth(Year, Month: Integer): Integer;
function DateOrdinal(const D: TDateRec): Integer;
function DateFromOrdinal(N: Integer): TDateRec;
function DateWeekday(const D: TDateRec): Integer; { Monday=0 }
function DateIsoweekday(const D: TDateRec): Integer; { Monday=1 }
function DateDayOfYear(const D: TDateRec): Integer;
function DateAddDays(const D: TDateRec; N: Int64): TDateRec;
function DateDiffDays(const A, B: TDateRec): Int64;
function DateIsoFormat(const D: TDateRec): string;
function DateFromIsoFormat(const S: string): TDateRec;

{ ---- time ---- }
function TimeCreate(Hour, Minute, Second: Integer;
  Microsecond: Integer = 0): TTimeRec;
function TimeIsoFormat(const T: TTimeRec): string;
function TimeToMicroseconds(const T: TTimeRec): Int64;
{ time.fromisoformat; the overload also returns the fixed offset (in
  microseconds) when the string carries one. }
function TimeFromIsoFormat(const S: string): TTimeRec;
function TimeFromIsoFormat(const S: string; out HasTz: Boolean;
  out OffsetMicroseconds: Int64): TTimeRec;

{ ---- datetime ---- }
function DateTimeCreate(Year, Month, Day, Hour, Minute,
  Second: Integer; Microsecond: Integer = 0): TDateTimeRec;
function DateTimeWithOffset(Year, Month, Day, Hour, Minute, Second,
  Microsecond, OffsetSeconds: Integer): TDateTimeRec;
function DateTimeIsoFormat(const DT: TDateTimeRec): string;
function DateTimeFromIsoFormat(const S: string): TDateTimeRec;
function DateTimeAddTimedelta(const DT: TDateTimeRec;
  const TD: TTimedelta): TDateTimeRec;
function DateTimeSubTimedelta(const DT: TDateTimeRec;
  const TD: TTimedelta): TDateTimeRec;
function DateTimeDiff(const A, B: TDateTimeRec): TTimedelta;
function DateTimeToUtc(const DT: TDateTimeRec): TDateTimeRec;
function DateTimeFormat(const DT: TDateTimeRec;
  const Fmt: string): string;
function DateTimeParse(const Input, Fmt: string): TDateTimeRec;
function DateFormat(const D: TDateRec; const Fmt: string): string;

type
  { what _strptime._strptime returns: the fields of a struct_time, and the
    fractions }
  TStrptimeResult = record
    Year, Month, Day, Hour, Minute, Second: Integer;
    Weekday, Julian: Integer;
    Tz: Integer;                { tm_isdst: -1 when not known }
    HasZone: Boolean;           { False: tm_zone is None }
    Zone: string;
    HasGmtoff: Boolean;         { False: tm_gmtoff is None }
    Gmtoff: Integer;
    Fraction, GmtoffFraction: Integer;
  end;

{ _strptime._strptime(Input, Fmt), for the time and datetime modules. The
  names that %Z matches, besides utc and gmt, are StdZone and, when
  Daylight is set, DstZone (time.tzname and time.daylight). }
function StrptimeParse(const Input, Fmt: string; const StdZone: string = '';
  const DstZone: string = ''; Daylight: Boolean = False): TStrptimeResult;

{ ---- more date/datetime API ---- }
procedure DateIsoCalendar(const D: TDateRec;
  out IsoYear, IsoWeek, IsoWeekday: Integer);
function DateFromIsoCalendar(Year, Week, Day: Integer): TDateRec;
function DateCtime(const D: TDateRec): string;
function DateTimeCtime(const DT: TDateTimeRec): string;
function DateTimeCombine(const D: TDateRec;
  const T: TTimeRec): TDateTimeRec;
function DateTimeCombineWithOffset(const D: TDateRec; const T: TTimeRec;
  OffsetSeconds: Integer): TDateTimeRec;
{ timestamp() of an aware datetime; a naive one raises (see
  DateTimeLocal.LocalTimestamp). }
function DateTimeTimestamp(const DT: TDateTimeRec): Double;
{ fromtimestamp(ts, timezone(timedelta(seconds=OffsetSeconds))) }
function DateTimeFromTimestamp(Timestamp: Double;
  OffsetSeconds: Integer): TDateTimeRec;
{ utcfromtimestamp(ts): naive UTC }
function DateTimeUtcFromTimestamp(Timestamp: Double): TDateTimeRec;
{ Clock-backed: now(), now(timezone(offset)), utcnow(), date.today().
  The default clock is SysUtils.Now (millisecond resolution); see
  DateTimeClockHook. }
function DateTimeNow: TDateTimeRec;
function DateTimeNowWithOffset(OffsetSeconds: Integer): TDateTimeRec;
function DateTimeUtcNow: TDateTimeRec;
function DateToday: TDateRec;

type
  { Returns the current UTC time in microseconds since 1970-01-01 and
    the local time's offset from UTC in seconds. }
  TDateTimeClock = procedure(out UtcMicroseconds: Int64;
    out LocalOffsetSeconds: Integer);

var
  DateTimeClockHook: TDateTimeClock = nil;

type
  { time.mktime of the fields of a datetime, as local time }
  TDateTimeLocalSeconds = function(const DT: TDateTimeRec): Int64;

var
  { What strftime's %s shows. The DateTimeLocal unit sets it; while it is
    nil, %s is copied through. }
  DateTimeLocalSecondsHook: TDateTimeLocalSeconds = nil;

{ ---- timedelta ---- }
function TimedeltaMake(Days: Int64 = 0; Seconds: Int64 = 0;
  Microseconds: Int64 = 0): TTimedelta;
function TimedeltaAdd(const A, B: TTimedelta): TTimedelta;
function TimedeltaSub(const A, B: TTimedelta): TTimedelta;
function TimedeltaNeg(const A: TTimedelta): TTimedelta;
function TimedeltaAbs(const A: TTimedelta): TTimedelta;
function TimedeltaMulInt(const A: TTimedelta; N: Int64): TTimedelta;
function TimedeltaMulFloat(const A: TTimedelta; F: Double): TTimedelta;
function TimedeltaDivFloat(const A: TTimedelta; F: Double): TTimedelta;
{ timedelta(days=..., hours=...) with floats, in the order of Python }
function TimedeltaMakeFloat(Days, Seconds, Microseconds: Double;
  Milliseconds: Double = 0; Minutes: Double = 0; Hours: Double = 0;
  Weeks: Double = 0): TTimedelta;
{ td / int, td // int, td // td, td % td and td / td. A quotient beyond
  Int64 raises; Python has integers of any size. }
function TimedeltaDivInt(const A: TTimedelta; N: Int64): TTimedelta;
function TimedeltaFloorDivInt(const A: TTimedelta; N: Int64): TTimedelta;
function TimedeltaFloorDiv(const A, B: TTimedelta): Int64;
function TimedeltaMod(const A, B: TTimedelta): TTimedelta;
function TimedeltaDivide(const A, B: TTimedelta): Double;
function TimedeltaTotalSeconds(const A: TTimedelta): Double;
function TimedeltaCompare(const A, B: TTimedelta): Integer;
function TimedeltaToString(const A: TTimedelta): string;
function TimedeltaRepr(const A: TTimedelta): string;

{ ---- timezone ---- }
{ an offset as isoformat() and strftime's %z write it: +01:00 }
function FormatUtcOffset(const Offset: TTimedelta;
  const Sep: string): string;
{ raises the error of timezone() if Offset is not within a day }
procedure CheckUtcOffset(const Offset: TTimedelta);
function TimezoneOffsetSeconds(OffsetSeconds: Integer): Integer;
function UtcOffset: Integer;

implementation

uses
  Math, BigNum, Re;

// ---- Calendar helpers ---------------------------------------------------------

const
  { the number of 31 December 9999, counted from 1 January of year 1 }
  MaxOrdinal = 3652059;
  MaxDeltaDays = 999999999;
  DI4Y = 1461;    { days in 4 years }
  DI100Y = 36524; { days in 100 years }
  DI400Y = 146097; { days in 400 years }
  DaysBeforeMonthC: array[0..11] of Integer =
    (0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334);
  MonthNamesLong: array[1..12] of string = (
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December');
  MonthNamesShort: array[1..12] of string = (
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec');
  WeekdayNamesLong: array[0..6] of string = (
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday',
    'Saturday', 'Sunday');
  WeekdayNamesShort: array[0..6] of string = (
    'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun');

function IsLeapYear(Year: Integer): Boolean;
begin
  { every fourth year, but of the full hundreds only every fourth }
  Result := (Year mod 4 = 0) and
    ((Year mod 100 <> 0) or (Year mod 400 = 0));
end;

function DaysInMonth(Year, Month: Integer): Integer;
begin
  case Month of
    1, 3, 5, 7, 8, 10, 12: Result := 31;
    4, 6, 9, 11: Result := 30;
    2:
      if IsLeapYear(Year) then
        Result := 29
      else
        Result := 28;
    else
      Result := 0;
  end;
end;

function DaysBeforeYear(Year: Integer): Integer;
var
  Y: Integer;
begin
  { only the full years before this one count }
  Y := Year - 1;
  Result := Y * 365 + Y div 4 - Y div 100 + Y div 400;
end;

function DaysBeforeMonth(Year, Month: Integer): Integer;
begin
  Result := DaysBeforeMonthC[Month - 1];
  { 29 February lies before all later months }
  if (Month > 2) and IsLeapYear(Year) then
    Inc(Result);
end;

{ ymd_to_ord }
function YmdToOrd(Year, Month, Day: Integer): Integer;
begin
  Result := DaysBeforeYear(Year) + DaysBeforeMonth(Year, Month) + Day;
end;

{ ord_to_ymd: ordinal >= 1 }
procedure OrdToYmd(Ordinal: Integer; out Year, Month, Day: Integer);
var
  N, N1, N4, N100, N400, Preceding: Integer;
  LeapYear: Boolean;
begin
  { count from 0 }
  Dec(Ordinal);
  { split into spans that all have the same number of days }
  N400 := Ordinal div DI400Y;
  N := Ordinal mod DI400Y;
  Year := N400 * 400 + 1;
  { how many full spans of 100, 4 and 1 years are in the rest }
  N100 := N div DI100Y;
  N := N mod DI100Y;
  N4 := N div DI4Y;
  N := N mod DI4Y;
  N1 := N div 365;
  N := N mod 365;
  Year := Year + N100 * 100 + N4 * 4 + N1;
  { the last day of a span of 4 or 400 years, which has one day more }
  if (N1 = 4) or (N100 = 4) then
  begin
    Year := Year - 1;
    Month := 12;
    Day := 31;
    Exit;
  end;
  { the last of four years, but not in most of the full hundreds }
  LeapYear := (N1 = 3) and ((N4 <> 24) or (N100 = 3));
  { a quick guess, which is right or one too high }
  Month := (N + 50) shr 5;
  { days in front of this month }
  Preceding := DaysBeforeMonthC[Month - 1] + Ord((Month > 2) and LeapYear);
  if Preceding > N then
  begin
    { estimate is too large }
    Dec(Month);
    Preceding := Preceding - DaysInMonth(Year, Month);
  end;
  N := N - Preceding;
  Day := N + 1;
end;

{ check_date_args }
procedure CheckDateYMD(Year, Month, Day: Integer);
begin
  if (Year < MinYear) or (Year > MaxYear) then
    raise EDateTimeError.CreateFmt('year %d is out of range', [Year]);
  if (Month < 1) or (Month > 12) then
    raise EDateTimeError.Create('month must be in 1..12');
  if (Day < 1) or (Day > DaysInMonth(Year, Month)) then
    raise EDateTimeError.Create('day is out of range for month');
end;

function DateCreate(Year, Month, Day: Integer): TDateRec;
begin
  CheckDateYMD(Year, Month, Day);
  Result.Year := Year;
  Result.Month := Month;
  Result.Day := Day;
end;

function DateOrdinal(const D: TDateRec): Integer;
begin
  Result := YmdToOrd(D.Year, D.Month, D.Day);
end;

{ date.fromordinal }
function DateFromOrdinal(N: Integer): TDateRec;
var
  Y, M, D: Integer;
begin
  if N < 1 then
    raise EDateTimeError.Create('ordinal must be >= 1');
  OrdToYmd(N, Y, M, D);
  Result := DateCreate(Y, M, D);
end;

function DateWeekday(const D: TDateRec): Integer;
begin
  { day 1 was a Monday }
  Result := (DateOrdinal(D) + 6) mod 7;
end;

function DateIsoweekday(const D: TDateRec): Integer;
begin
  Result := DateWeekday(D) + 1;
end;

function DateDayOfYear(const D: TDateRec): Integer;
begin
  Result := DaysBeforeMonth(D.Year, D.Month) + D.Day;
end;

procedure RaiseDateOverflow;
begin
  raise EDateTimeError.Create('date value out of range');
end;

{ normalize_y_m_d: Month is in 1..12; Day may be out of range. }
procedure NormalizeYMD(var Year, Month: Integer; var Day: Int64);
var
  Dim: Integer;
  Ordinal: Int64;
  Y, M, D: Integer;
begin
  { the two usual cases are done by hand, all others by the day number }
  Dim := DaysInMonth(Year, Month);
  if (Day < 1) or (Day > Dim) then
  begin
    { the day before the first of the month }
    if Day = 0 then
    begin
      Dec(Month);
      if Month > 0 then
        Day := DaysInMonth(Year, Month)
      else
      begin
        Dec(Year);
        Month := 12;
        Day := 31;
      end;
    end
    { the day after the last of the month }
    else if Day = Dim + 1 then
    begin
      Inc(Month);
      Day := 1;
      if Month > 12 then
      begin
        Month := 1;
        Inc(Year);
      end;
    end
    else
    begin
      { anything further away: count the days }
      Ordinal := Int64(YmdToOrd(Year, Month, 1)) + Day - 1;
      if (Ordinal < 1) or (Ordinal > MaxOrdinal) then
        RaiseDateOverflow;
      OrdToYmd(Integer(Ordinal), Y, M, D);
      Year := Y;
      Month := M;
      Day := D;
      Exit;
    end;
  end;
  if (Year < MinYear) or (Year > MaxYear) then
    RaiseDateOverflow;
end;

{ date + timedelta(days=N) (add_date_timedelta) }
function DateAddDays(const D: TDateRec; N: Int64): TDateRec;
var
  Y, M: Integer;
  Day: Int64;
begin
  Y := D.Year;
  M := D.Month;
  { so far away that it can only be an error, and Int64 is safe }
  if (N > 2 * Int64(MaxOrdinal)) or (N < -2 * Int64(MaxOrdinal)) then
    RaiseDateOverflow;
  Day := D.Day + N;
  NormalizeYMD(Y, M, Day);
  Result := DateCreate(Y, M, Integer(Day));
end;

function DateDiffDays(const A, B: TDateRec): Int64;
begin
  Result := Int64(DateOrdinal(A)) - DateOrdinal(B);
end;

function PadNum(V: Int64; Width: Integer): string;
begin
  Result := IntToStr(V);
  while Length(Result) < Width do
    Result := '0' + Result;
end;

function SpacePad(V: Int64; Width: Integer): string;
begin
  Result := IntToStr(V);
  while Length(Result) < Width do
    Result := ' ' + Result;
end;

function DateIsoFormat(const D: TDateRec): string;
begin
  Result := PadNum(D.Year, 4) + '-' + PadNum(D.Month, 2) + '-' +
    PadNum(D.Day, 2);
end;

{ repr() of a str held as UTF-8: quote choice and escapes as in
  unicode_repr for ASCII; non-ASCII bytes are copied (assumed
  printable). }
function PyStrRepr(const S: string): string;
var
  I: Integer;
  Q: Char;
  C: Char;
begin
  Q := '''';
  { double quotes only if there is a single one inside, as Python does }
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Q := '"';
  Result := Q;
  for I := 1 to Length(S) do
  begin
    C := S[I];
    if (C = Q) or (C = '\') then
      Result := Result + '\' + C
    { the short forms, then a number for the other control characters }
    else if C = #9 then
      Result := Result + '\t'
    else if C = #10 then
      Result := Result + '\n'
    else if C = #13 then
      Result := Result + '\r'
    else if (Ord(C) < 32) or (Ord(C) = 127) then
      Result := Result + '\x' + LowerCase(IntToHex(Ord(C), 2))
    else
      Result := Result + C;
  end;
  Result := Result + Q;
end;

// ---- Time -----------------------------------------------------------------------

{ check_time_args }
procedure CheckTimeHMS(Hour, Minute, Second, Microsecond: Integer);
begin
  if (Hour < 0) or (Hour > 23) then
    raise EDateTimeError.Create('hour must be in 0..23');
  if (Minute < 0) or (Minute > 59) then
    raise EDateTimeError.Create('minute must be in 0..59');
  if (Second < 0) or (Second > 59) then
    raise EDateTimeError.Create('second must be in 0..59');
  if (Microsecond < 0) or (Microsecond > 999999) then
    raise EDateTimeError.Create('microsecond must be in 0..999999');
end;

function TimeCreate(Hour, Minute, Second: Integer;
  Microsecond: Integer): TTimeRec;
begin
  CheckTimeHMS(Hour, Minute, Second, Microsecond);
  Result.Hour := Hour;
  Result.Minute := Minute;
  Result.Second := Second;
  Result.Microsecond := Microsecond;
end;

function TimeIsoFormat(const T: TTimeRec): string;
begin
  Result := PadNum(T.Hour, 2) + ':' + PadNum(T.Minute, 2) + ':' +
    PadNum(T.Second, 2);
  { the part behind the point only when there is one }
  if T.Microsecond <> 0 then
    Result := Result + '.' + PadNum(T.Microsecond, 6);
end;

function TimeToMicroseconds(const T: TTimeRec): Int64;
begin
  Result := ((Int64(T.Hour) * 60 + T.Minute) * 60 + T.Second) *
    1000000 + T.Microsecond;
end;

// ---- Timedelta ---------------------------------------------------------------------

function FloorDivInt64(A, B: Int64): Int64;
begin
  { div cuts towards 0, Python rounds down }
  Result := A div B;
  if ((A mod B) <> 0) and ((A < 0) xor (B < 0)) then
    Dec(Result);
end;

{ normalize_pair: hi += floor(lo / factor); lo := lo mod factor }
procedure NormalizePair(var Hi, Lo: Int64; Factor: Int64);
var
  Carry: Int64;
begin
  { only when it does not fit already }
  if (Lo < 0) or (Lo >= Factor) then
  begin
    Carry := FloorDivInt64(Lo, Factor);
    Lo := Lo - Carry * Factor;
    Hi := Hi + Carry;
  end;
end;

{ new_delta(days, seconds, us, normalize=1) }
function NewDelta(Days, Seconds, Microseconds: Int64): TTimedelta;
begin
  { first the microseconds, then the seconds, so days gets all that is left }
  NormalizePair(Seconds, Microseconds, 1000000);
  NormalizePair(Days, Seconds, 86400);
  if (Days < -MaxDeltaDays) or (Days > MaxDeltaDays) then
    raise EDateTimeError.CreateFmt(
      'days=%d; must have magnitude <= %d', [Days, MaxDeltaDays]);
  Result.Days := Days;
  Result.Seconds := Seconds;
  Result.Microseconds := Microseconds;
end;

{ delta_to_microseconds }
function DeltaToMicroseconds(const A: TTimedelta): TBigNum;
begin
  { as one large integer, so nothing is lost }
  Result := BigAdd(BigMul(BigAdd(BigMul(BigFromInt64(A.Days),
    BigFromInt64(86400)), BigFromInt64(A.Seconds)),
    BigFromInt64(1000000)), BigFromInt64(A.Microseconds));
end;

{ microseconds_to_delta_ex: the days part goes through _PyLong_AsInt. }
function MicrosecondsToDelta(const Us: TBigNum): TTimedelta;
var
  Q, R, Q2, R2: TBigNum;
  D: Int64;
begin
  { seconds and the rest }
  BigFloorDivMod(Us, BigFromInt64(1000000), Q, R);
  { days and the rest }
  BigFloorDivMod(Q, BigFromInt64(86400), Q2, R2);
  { the limit of a C int, checked before the limit of a timedelta }
  if (not BigTryToInt64(Q2, D)) or (D < Low(LongInt)) or
      (D > High(LongInt)) then
    raise EDateTimeError.Create('Python int too large to convert to C int');
  Result := NewDelta(D, BigToInt64(R2), BigToInt64(R));
end;

{ timedelta(days, seconds, microseconds) with int arguments (delta_new
  sums them as Python ints, then microseconds_to_delta_ex). }
function TimedeltaMake(Days: Int64; Seconds: Int64;
  Microseconds: Int64): TTimedelta;
begin
  { the sum can be too large for Int64, so it is a big integer }
  Result := MicrosecondsToDelta(BigAdd(BigAdd(
    BigMul(BigFromInt64(Days), BigFromInt64(86400000000)),
    BigMul(BigFromInt64(Seconds), BigFromInt64(1000000))),
    BigFromInt64(Microseconds)));
end;

function TimedeltaAdd(const A, B: TTimedelta): TTimedelta;
begin
  { NewDelta brings the parts back into their ranges }
  Result := NewDelta(A.Days + B.Days, A.Seconds + B.Seconds,
    A.Microseconds + B.Microseconds);
end;

function TimedeltaSub(const A, B: TTimedelta): TTimedelta;
begin
  Result := NewDelta(A.Days - B.Days, A.Seconds - B.Seconds,
    A.Microseconds - B.Microseconds);
end;

function TimedeltaNeg(const A: TTimedelta): TTimedelta;
begin
  Result := NewDelta(-A.Days, -A.Seconds, -A.Microseconds);
end;

function TimedeltaAbs(const A: TTimedelta): TTimedelta;
begin
  { the sign is in the days, the other parts are never negative }
  if A.Days < 0 then
    Result := TimedeltaNeg(A)
  else
    Result := NewDelta(A.Days, A.Seconds, A.Microseconds);
end;

function TimedeltaCompare(const A, B: TTimedelta): Integer;
var
  Diff: Int64;
begin
  Diff := A.Days - B.Days;
  { the largest part that differs decides }
  if Diff = 0 then
  begin
    Diff := A.Seconds - B.Seconds;
    if Diff = 0 then
      Diff := A.Microseconds - B.Microseconds;
  end;
  Result := Sign(Diff);
end;

function TimedeltaMulInt(const A: TTimedelta; N: Int64): TTimedelta;
begin
  Result := MicrosecondsToDelta(BigMul(BigFromInt64(N),
    DeltaToMicroseconds(A)));
end;

{ float.as_integer_ratio() }
procedure FloatAsIntegerRatio(F: Double; out Num, Den: TBigNum);
var
  Bits: QWord;
  Mant: QWord;
  Expo: Integer;
  Neg: Boolean;
begin
  if IsNan(F) then
    raise EDateTimeError.Create('cannot convert NaN to integer ratio');
  if IsInfinite(F) then
    raise EDateTimeError.Create(
      'cannot convert Infinity to integer ratio');
  { take the parts of the double: sign, exponent, fraction }
  Move(F, Bits, SizeOf(Bits));
  Neg := (Bits shr 63) <> 0;
  Expo := Integer((Bits shr 52) and $7FF);
  Mant := Bits and QWord($000FFFFFFFFFFFFF);
  { a very small number, without the hidden bit }
  if Expo = 0 then
    Expo := -1074
  else
  begin
    Mant := Mant or (QWord(1) shl 52);
    Expo := Expo - 1075;
  end;
  if Mant = 0 then
  begin
    Num := BigZero;
    Den := BigFromInt64(1);
    Exit;
  end;
  { make the fraction as short as it can be }
  while ((Mant and 1) = 0) and (Expo < 0) do
  begin
    Mant := Mant shr 1;
    Inc(Expo);
  end;
  if Expo >= 0 then
  { the power of 2 goes to the top or to the bottom }
  begin
    Num := BigShl(BigFromUInt64(Mant), UInt32(Expo));
    Den := BigFromInt64(1);
  end
  else
  begin
    Num := BigFromUInt64(Mant);
    Den := BigShl(BigFromInt64(1), UInt32(-Expo));
  end;
  if Neg then
    Num := BigNeg(Num);
end;

{ divide_nearest: round-half-even of M / N (_PyLong_DivmodNear) }
function DivideNearest(const M, N: TBigNum): TBigNum;
var
  Q, R, Q2, R2: TBigNum;
  Cmp: Integer;
begin
  { as 1 divided by 0 in Python }
  if BigIsZero(N) then
    raise EDateTimeError.Create('integer division or modulo by zero');
  BigFloorDivMod(M, N, Q, R);
  { twice the rest against N: less, more or just half }
  Cmp := BigCompare(BigAbs(BigShl(R, 1)), BigAbs(N));
  if Cmp = 0 then
  begin
    { just half: round up only if the result is odd }
    BigFloorDivMod(Q, BigFromInt64(2), Q2, R2);
    if not BigIsZero(R2) then
      Cmp := 1;
  end;
  if Cmp > 0 then
    Q := BigAdd(Q, BigFromInt64(1));
  Result := Q;
end;

{ multiply_truedivide_timedelta_float; Op 0 multiplies, 1 divides. }
function MulDivFloat(const A: TTimedelta; F: Double;
  Op: Integer): TTimedelta;
var
  Num, Den, Us: TBigNum;
begin
  Us := DeltaToMicroseconds(A);
  FloatAsIntegerRatio(F, Num, Den);
  if Op = 0 then
    Result := MicrosecondsToDelta(DivideNearest(BigMul(Us, Num), Den))
  { dividing is the same with the fraction turned over }
  else
    Result := MicrosecondsToDelta(DivideNearest(BigMul(Us, Den), Num));
end;

function TimedeltaMulFloat(const A: TTimedelta; F: Double): TTimedelta;
begin
  Result := MulDivFloat(A, F, 0);
end;

function TimedeltaDivFloat(const A: TTimedelta; F: Double): TTimedelta;
begin
  Result := MulDivFloat(A, F, 1);
end;

{ long_true_divide: N / D, correctly rounded }
function TrueDivide(const N, D: TBigNum): Double;
var
  Q, R, Mant, Rest, Half, Q2, R2: TBigNum;
  SmallN, SmallD: Int64;
  L, Shift, Drop, Cmp: Integer;
begin
  if BigIsZero(D) then
    { DOWNPORT: raise -> error code }
    raise EDateTimeError.Create('division by zero');
  if BigTryToInt64(N, SmallN) and (Abs(SmallN) < (Int64(1) shl 53)) and
      BigTryToInt64(D, SmallD) and (Abs(SmallD) < (Int64(1) shl 53)) then
  begin
    { Both operands are exact doubles, so IEEE division rounds once. }
    Result := Double(SmallN) / Double(SmallD);
    Exit;
  end;
  { nothing to divide }
  if BigIsZero(N) then
    Exit(0);
  { too large for a double: do the division with big integers. With these
    additional bits there is enough to round. }
  Shift := 64 + BigBitLength(D);
  BigFloorDivMod(BigShl(BigAbs(N), UInt32(Shift)), BigAbs(D), Q, R);
  L := BigBitLength(Q);
  { a double holds 53 bits }
  Drop := L - 53;
  Mant := BigShr(Q, UInt32(Drop));
  { what is cut off, and half of the last bit }
  Rest := BigSub(Q, BigShl(Mant, UInt32(Drop)));
  Half := BigShl(BigFromInt64(1), UInt32(Drop - 1));
  Cmp := BigCompare(Rest, Half);
  { a bit more than half }
  if (Cmp = 0) and not BigIsZero(R) then
    Cmp := 1;
  if Cmp = 0 then
  begin
    { just half: round to the even one }
    BigFloorDivMod(Mant, BigFromInt64(2), Q2, R2);
    if not BigIsZero(R2) then
      Cmp := 1;
  end;
  if Cmp > 0 then
    Mant := BigAdd(Mant, BigFromInt64(1));
  { put the additional bits and the cut ones back into the exponent }
  Result := LdExp(Double(BigToInt64(Mant)), Drop - Shift);
  if (BigSign(N) < 0) <> (BigSign(D) < 0) then
    Result := -Result;
end;

{ total_seconds(): microseconds / 10**6 }
function TimedeltaTotalSeconds(const A: TTimedelta): Double;
begin
  Result := TrueDivide(DeltaToMicroseconds(A), BigFromInt64(1000000));
end;

function TimedeltaDivide(const A, B: TTimedelta): Double;
begin
  Result := TrueDivide(DeltaToMicroseconds(A), DeltaToMicroseconds(B));
end;

{ the integer in F, which has no fraction }
function BigOfWhole(F: Double): TBigNum;
var
  Den: TBigNum;
begin
  if IsNan(F) then
    { DOWNPORT: raise -> error code }
    raise EDateTimeError.Create('cannot convert float NaN to integer');
  if IsInfinite(F) then
    { DOWNPORT: raise -> error code }
    raise EDateTimeError.Create('cannot convert float infinity to integer');
  FloatAsIntegerRatio(F, Result, Den);
end;

{ delta_new }
function TimedeltaMakeFloat(Days, Seconds, Microseconds, Milliseconds,
  Minutes, Hours, Weeks: Double): TTimedelta;
var
  Sum: TBigNum;
  { the parts of a microsecond }
  LeftOver: Double;

  { adds Num units of Factor microseconds }
  procedure Accum(Num: Double; Factor: Int64);
  var
    Whole, Part: Double;
  begin
    { this raises for NaN and infinity, which have no parts }
    if IsNan(Num) or IsInfinite(Num) then
      BigOfWhole(Num);
    Whole := Int(Num);
    Part := Num - Whole;
    Sum := BigAdd(Sum, BigMul(BigOfWhole(Whole), BigFromInt64(Factor)));
    if Part = 0 then
      Exit;
    Part := Double(Factor) * Part;
    Whole := Int(Part);
    LeftOver := LeftOver + (Part - Whole);
    Sum := BigAdd(Sum, BigOfWhole(Whole));
  end;

var
  WholeUs, IsOdd: Double;
  Q, R: TBigNum;
begin
  Sum := BigZero;
  LeftOver := 0;
  Accum(Microseconds, 1);
  Accum(Milliseconds, 1000);
  Accum(Seconds, 1000000);
  Accum(Minutes, 60000000);
  Accum(Hours, Int64(3600) * 1000000);
  Accum(Days, Int64(86400) * 1000000);
  Accum(Weeks, Int64(604800) * 1000000);
  if LeftOver <> 0 then
  begin
    { half away from zero, as round() of C }
    WholeUs := Int(LeftOver);
    if Abs(LeftOver - WholeUs) >= 0.5 then
      if LeftOver > 0 then
        WholeUs := WholeUs + 1
      else
        WholeUs := WholeUs - 1;
    if Abs(WholeUs - LeftOver) = 0.5 then
    begin
      { just half: the sum has to become even }
      BigFloorDivMod(Sum, BigFromInt64(2), Q, R);
      IsOdd := 0;
      if not BigIsZero(R) then
        IsOdd := 1;
      WholeUs := (LeftOver + IsOdd) * 0.5;
      if WholeUs >= 0 then
        WholeUs := Int(WholeUs + 0.5)
      else
        WholeUs := Int(WholeUs - 0.5);
      WholeUs := 2 * WholeUs - IsOdd;
    end;
    Sum := BigAdd(Sum, BigOfWhole(WholeUs));
  end;
  Result := MicrosecondsToDelta(Sum);
end;

function TimedeltaDivInt(const A: TTimedelta; N: Int64): TTimedelta;
begin
  Result := MicrosecondsToDelta(DivideNearest(DeltaToMicroseconds(A),
    BigFromInt64(N)));
end;

{ the microseconds of A divided by D }
procedure FloorDivMod(const A: TTimedelta; const D: TBigNum;
  out Q, R: TBigNum);
begin
  if BigIsZero(D) then
    { DOWNPORT: raise -> error code }
    raise EDateTimeError.Create('integer division or modulo by zero');
  BigFloorDivMod(DeltaToMicroseconds(A), D, Q, R);
end;

function TimedeltaFloorDivInt(const A: TTimedelta; N: Int64): TTimedelta;
var
  Q, R: TBigNum;
begin
  FloorDivMod(A, BigFromInt64(N), Q, R);
  Result := MicrosecondsToDelta(Q);
end;

function TimedeltaFloorDiv(const A, B: TTimedelta): Int64;
var
  Q, R: TBigNum;
begin
  FloorDivMod(A, DeltaToMicroseconds(B), Q, R);
  if not BigTryToInt64(Q, Result) then
    { DOWNPORT: raise -> error code }
    raise EDateTimeError.Create('the quotient is too large for Int64');
end;

function TimedeltaMod(const A, B: TTimedelta): TTimedelta;
var
  Q, R: TBigNum;
begin
  FloorDivMod(A, DeltaToMicroseconds(B), Q, R);
  Result := MicrosecondsToDelta(R);
end;

function TimedeltaToString(const A: TTimedelta): string;
var
  Us, Seconds, Minutes, Hours: Int64;
begin
  Us := A.Microseconds;
  Seconds := A.Seconds;
  Minutes := Seconds div 60;
  Seconds := Seconds mod 60;
  Hours := Minutes div 60;
  Minutes := Minutes mod 60;
  Result := '';
  if A.Days <> 0 then
  begin
    { one day, but two days }
    Result := IntToStr(A.Days) + ' day';
    if (A.Days <> 1) and (A.Days <> -1) then
      Result := Result + 's';
    Result := Result + ', ';
  end;
  Result := Result + IntToStr(Hours) + ':' + PadNum(Minutes, 2) + ':' +
    PadNum(Seconds, 2);
  if Us <> 0 then
    Result := Result + '.' + PadNum(Us, 6);
end;

{ delta_repr }
function TimedeltaRepr(const A: TTimedelta): string;
var
  Args, Sep: string;
begin
  Args := '';
  Sep := '';
  if A.Days <> 0 then
  { only the parts that are not 0 }
  begin
    Args := 'days=' + IntToStr(A.Days);
    Sep := ', ';
  end;
  if A.Seconds <> 0 then
  begin
    Args := Args + Sep + 'seconds=' + IntToStr(A.Seconds);
    Sep := ', ';
  end;
  if A.Microseconds <> 0 then
    Args := Args + Sep + 'microseconds=' + IntToStr(A.Microseconds);
  { all parts are 0 }
  if Args = '' then
    Args := '0';
  Result := 'datetime.timedelta(' + Args + ')';
end;

// ---- Timezone -------------------------------------------------------------------

{ new_timezone's range check on an offset of TotalUs microseconds:
  strictly between -24h and +24h. }
procedure CheckTimezoneOffset(TotalUs: Int64);
begin
  if (TotalUs <= -86400000000) or (TotalUs >= 86400000000) then
    raise EDateTimeError.Create('offset must be a timedelta strictly ' +
      'between -timedelta(hours=24) and timedelta(hours=24), not ' +
      { the error shows it in the form of Python }
      TimedeltaRepr(NewDelta(0, 0, TotalUs)) + '.');
end;

function TimezoneOffsetSeconds(OffsetSeconds: Integer): Integer;
begin
  CheckTimezoneOffset(Int64(OffsetSeconds) * 1000000);
  Result := OffsetSeconds;
end;

function UtcOffset: Integer;
begin
  Result := 0;
end;

function OffsetUs(const DT: TDateTimeRec): Int64;
begin
  Result := Int64(DT.OffsetSeconds) * 1000000 + DT.OffsetMicroseconds;
end;

procedure SetOffsetUs(var DT: TDateTimeRec; TotalUs: Int64);
begin
  DT.OffsetSeconds := Integer(TotalUs div 1000000);
  DT.OffsetMicroseconds := Integer(TotalUs mod 1000000);
end;

{ format_utcoffset for an offset of TotalUs microseconds }
function FormatOffset(TotalUs: Int64; const Sep: string): string;
var
  SignCh: Char;
  Us, Seconds, Minutes, Hours: Int64;
begin
  if TotalUs < 0 then
  begin
    SignCh := '-';
    TotalUs := -TotalUs;
  end
  else
    { 0 counts as positive }
    SignCh := '+';
  Us := TotalUs mod 1000000;
  Seconds := TotalUs div 1000000;
  Minutes := Seconds div 60;
  Seconds := Seconds mod 60;
  Hours := Minutes div 60;
  Minutes := Minutes mod 60;
  Result := SignCh + PadNum(Hours, 2) + Sep + PadNum(Minutes, 2);
  { seconds and microseconds only if there are any }
  if Us <> 0 then
    Result := Result + Sep + PadNum(Seconds, 2) + '.' + PadNum(Us, 6)
  else if Seconds <> 0 then
    Result := Result + Sep + PadNum(Seconds, 2);
end;

function DeltaUs(const A: TTimedelta): Int64;
begin
  Result := (A.Days * 86400 + A.Seconds) * 1000000 + A.Microseconds;
end;

function FormatUtcOffset(const Offset: TTimedelta;
  const Sep: string): string;
begin
  Result := FormatOffset(DeltaUs(Offset), Sep);
end;

procedure CheckUtcOffset(const Offset: TTimedelta);
begin
  { many days would not fit into Int64 }
  if Abs(Offset.Days) > 2 then
    { DOWNPORT: raise -> error code }
    raise EDateTimeError.Create('offset must be a timedelta strictly ' +
      'between -timedelta(hours=24) and timedelta(hours=24), not ' +
      TimedeltaRepr(Offset) + '.');
  CheckTimezoneOffset(DeltaUs(Offset));
end;

{ timezone_str for a nameless fixed offset }
function TimezoneName(TotalUs: Int64): string;
begin
  if TotalUs = 0 then
    Result := 'UTC'
  else
    Result := 'UTC' + FormatOffset(TotalUs, ':');
end;

// ---- Datetime construction -----------------------------------------------------

function DateTimeCreate(Year, Month, Day, Hour, Minute,
  Second: Integer; Microsecond: Integer): TDateTimeRec;
begin
  Result.Date := DateCreate(Year, Month, Day);
  Result.Time := TimeCreate(Hour, Minute, Second, Microsecond);
  Result.HasTz := False;
  Result.OffsetSeconds := 0;
  Result.OffsetMicroseconds := 0;
end;

function DateTimeWithOffset(Year, Month, Day, Hour, Minute, Second,
  Microsecond, OffsetSeconds: Integer): TDateTimeRec;
begin
  { only to check it }
  TimezoneOffsetSeconds(OffsetSeconds);
  Result := DateTimeCreate(Year, Month, Day, Hour, Minute, Second,
    Microsecond);
  Result.HasTz := True;
  Result.OffsetSeconds := OffsetSeconds;
end;

{ datetime_isoformat }
function DateTimeIsoFormat(const DT: TDateTimeRec): string;
begin
  Result := DateIsoFormat(DT.Date) + 'T' + TimeIsoFormat(DT.Time);
  if DT.HasTz then
    Result := Result + FormatOffset(OffsetUs(DT), ':');
end;

// ---- Datetime arithmetic ----------------------------------------------------------

{ normalize_datetime then new_datetime (add_datetime_timedelta) }
function MakeNormalizedDateTime(Year, Month: Integer; Day, Hour, Minute,
  Second, Microsecond: Int64; const Template: TDateTimeRec): TDateTimeRec;
var
  Y, M: Integer;
begin
  { each part gives what is too much to the next one }
  NormalizePair(Second, Microsecond, 1000000);
  NormalizePair(Minute, Second, 60);
  NormalizePair(Hour, Minute, 60);
  NormalizePair(Day, Hour, 24);
  Y := Year;
  M := Month;
  { the days can go into other months and years }
  NormalizeYMD(Y, M, Day);
  Result.Date := DateCreate(Y, M, Integer(Day));
  Result.Time := TimeCreate(Integer(Hour), Integer(Minute),
    Integer(Second), Integer(Microsecond));
  { the zone stays as it was }
  Result.HasTz := Template.HasTz;
  Result.OffsetSeconds := Template.OffsetSeconds;
  Result.OffsetMicroseconds := Template.OffsetMicroseconds;
end;

function AddDateTimeTimedelta(const DT: TDateTimeRec;
  const TD: TTimedelta; Factor: Integer): TDateTimeRec;
begin
  Result := MakeNormalizedDateTime(DT.Date.Year, DT.Date.Month,
    DT.Date.Day + TD.Days * Factor, DT.Time.Hour, DT.Time.Minute,
    DT.Time.Second + TD.Seconds * Factor,
    DT.Time.Microsecond + TD.Microseconds * Factor, DT);
end;

function DateTimeAddTimedelta(const DT: TDateTimeRec;
  const TD: TTimedelta): TDateTimeRec;
begin
  Result := AddDateTimeTimedelta(DT, TD, 1);
end;

function DateTimeSubTimedelta(const DT: TDateTimeRec;
  const TD: TTimedelta): TDateTimeRec;
begin
  { -1 takes it away }
  Result := AddDateTimeTimedelta(DT, TD, -1);
end;

{ datetime_subtract (datetime - datetime) }
function DateTimeDiff(const A, B: TDateTimeRec): TTimedelta;
var
  DeltaD, DeltaS, DeltaUs: Int64;
  HasOffDiff: Boolean;
  OffDiff: TTimedelta;
begin
  if A.HasTz <> B.HasTz then
    raise EDateTimeError.Create(
      'can''t subtract offset-naive and offset-aware datetimes');
  { with the same offset the clock times are enough }
  HasOffDiff := A.HasTz and (OffsetUs(A) <> OffsetUs(B));
  if HasOffDiff then
    OffDiff := TimedeltaSub(NewDelta(0, 0, OffsetUs(A)),
      NewDelta(0, 0, OffsetUs(B)))
  else
    OffDiff := NewDelta(0, 0, 0);
  { first the difference of the clock times }
  DeltaD := Int64(DateOrdinal(A.Date)) - DateOrdinal(B.Date);
  DeltaS := Int64(A.Time.Hour - B.Time.Hour) * 3600 +
    Int64(A.Time.Minute - B.Time.Minute) * 60 +
    (A.Time.Second - B.Time.Second);
  DeltaUs := A.Time.Microsecond - B.Time.Microsecond;
  Result := NewDelta(DeltaD, DeltaS, DeltaUs);
  { then take the offsets out }
  if HasOffDiff then
    Result := TimedeltaSub(Result, OffDiff);
end;

{ (dt - dt.utcoffset()).replace(tzinfo=timezone.utc); naive values are
  returned unchanged. }
function DateTimeToUtc(const DT: TDateTimeRec): TDateTimeRec;
begin
  if not DT.HasTz then
  begin
    Result := DT;
    Exit;
  end;
  Result := DateTimeSubTimedelta(DT, NewDelta(0, 0, OffsetUs(DT)));
  Result.HasTz := True;
  Result.OffsetSeconds := 0;
  Result.OffsetMicroseconds := 0;
end;


// ---- ISO parsing (parse_isoformat_date / _time) ----------------------------------

{ The C parsers walk NUL-terminated buffers; At() reads byte P
  (0-based) and yields #0 past the end, as the terminator would. }
function At(const S: string; P: Integer): Char; inline;
begin
  if (P >= 0) and (P < Length(S)) then
    Result := S[P + 1]
  else
    Result := #0;
end;

function IsDigitCh(C: Char): Boolean; inline;
begin
  Result := (C >= '0') and (C <= '9');
end;

{ parse_digits: False where the C returns NULL. }
function ParseDigits(const S: string; var P: Integer; var V: Integer;
  NumDigits: Integer): Boolean;
var
  I: Integer;
  C: Char;
begin
  Result := False;
  for I := 0 to NumDigits - 1 do
  begin
    C := At(S, P);
    Inc(P);
    { the C code moves on also when it is no digit }
    if not IsDigitCh(C) then
      Exit;
    V := V * 10 + (Ord(C) - Ord('0'));
  end;
  Result := True;
end;

{ iso_week1_monday }
function IsoWeek1Monday(Year: Integer): Integer;
var
  FirstDay, FirstWeekday: Integer;
begin
  FirstDay := YmdToOrd(Year, 1, 1);
  { 0 is Monday }
  FirstWeekday := (FirstDay + 6) mod 7;
  Result := FirstDay - FirstWeekday;
  { week 1 is the one with the first Thursday }
  if FirstWeekday > 3 then
    Result := Result + 7;
end;

{ iso_to_ymd: 0 on success, -2 bad week, -3 bad day, -4 bad year }
function IsoToYmd(IsoYear, IsoWeek, IsoDay: Integer;
  out Year, Month, Day: Integer): Integer;
var
  OutOfRange: Boolean;
  FirstWeekday: Integer;
begin
  Year := 0;
  Month := 0;
  Day := 0;
  if (IsoYear < MinYear) or (IsoYear > MaxYear) then
    Exit(-4);
  { week 53 needs a closer look }
  if (IsoWeek <= 0) or (IsoWeek >= 53) then
  begin
    OutOfRange := True;
    if IsoWeek = 53 then
    begin
      FirstWeekday := (YmdToOrd(IsoYear, 1, 1) + 6) mod 7;
      { a year has 53 weeks if it starts on Thursday, or on Wednesday in a
        leap year }
      if (FirstWeekday = 3) or ((FirstWeekday = 2) and
          IsLeapYear(IsoYear)) then
        OutOfRange := False;
    end;
    if OutOfRange then
      Exit(-2);
  end;
  if (IsoDay <= 0) or (IsoDay >= 8) then
    Exit(-3);
  { count the days from the first Monday }
  OrdToYmd(IsoWeek1Monday(IsoYear) + (IsoWeek - 1) * 7 + IsoDay - 1,
    Year, Month, Day);
  Result := 0;
end;

{ parse_isoformat_date: S is read from byte 0; Len bounds only the
  week-day lookahead, as in the C. }
function ParseIsoformatDate(const S: string; Len: Integer;
  out Year, Month, Day: Integer): Integer;
var
  P, IsoWeek, IsoDay, Rv: Integer;
  UsesSeparator: Boolean;
  C: Char;
begin
  Year := 0;
  Month := 0;
  Day := 0;
  P := 0;
  if not ParseDigits(S, P, Year, 4) then
    Exit(-1);
  { with or without the lines between the parts, but not mixed }
  UsesSeparator := At(S, P) = '-';
  if UsesSeparator then
    Inc(P);
  { the form with a week, like 2024-W05-3 }
  if At(S, P) = 'W' then
  begin
    Inc(P);
    IsoWeek := 0;
    IsoDay := 0;
    if not ParseDigits(S, P, IsoWeek, 2) then
      Exit(-3);
    { the day can be missing, then it is Monday }
    if P < Len then
    begin
      if UsesSeparator then
      begin
        C := At(S, P);
        Inc(P);
        if C <> '-' then
          Exit(-2);
      end;
      if not ParseDigits(S, P, IsoDay, 1) then
        Exit(-4);
    end
    else
      IsoDay := 1;
    Rv := IsoToYmd(Year, IsoWeek, IsoDay, Year, Month, Day);
    if Rv <> 0 then
      { -5 and below, so the caller can tell these errors }
      Exit(-3 + Rv);
    Exit(0);
  end;
  if not ParseDigits(S, P, Month, 2) then
    Exit(-1);
  if UsesSeparator then
  begin
    C := At(S, P);
    Inc(P);
    if C <> '-' then
      Exit(-2);
  end;
  if not ParseDigits(S, P, Day, 2) then
    Exit(-1);
  Result := 0;
end;

{ parse_hh_mm_ss_ff over T[P0, PEnd) }
function ParseHHMMSSFF(const T: string; P0, PEnd: Integer;
  out Hour, Minute, Second, Microsecond: Integer): Integer;
const
  Correction: array[1..5] of Integer = (100000, 10000, 1000, 100, 10);
var
  P, I, LenRemains, ToParse: Integer;
  HasSeparator: Boolean;
  C: Char;
  Vals: array[0..2] of Integer;
begin
  Hour := 0;
  Minute := 0;
  Second := 0;
  Microsecond := 0;
  Vals[0] := 0;
  Vals[1] := 0;
  Vals[2] := 0;
  P := P0;
  HasSeparator := True;
  Result := 0;
  for I := 0 to 2 do
  begin
    if not ParseDigits(T, P, Vals[I], 2) then
    begin
      Hour := Vals[0];
      Minute := Vals[1];
      Second := Vals[2];
      Exit(-3);
    end;
    C := At(T, P);
    Inc(P);
    { the first one decides: with colons or without }
    if I = 0 then
      HasSeparator := C = ':';
    { the text ends here; anything left over is an error }
    if P >= PEnd then
    begin
      Hour := Vals[0];
      Minute := Vals[1];
      Second := Vals[2];
      Exit(Ord(C <> #0));
    end
    else if HasSeparator and (C = ':') then
      Continue
    { the part behind the point comes next }
    else if (C = '.') or (C = ',') then
      Break
    else if not HasSeparator then
      { it was a digit already, so go back to it }
      Dec(P)
    else
    begin
      Hour := Vals[0];
      Minute := Vals[1];
      Second := Vals[2];
      Exit(-4);
    end;
  end;
  Hour := Vals[0];
  Minute := Vals[1];
  Second := Vals[2];
  LenRemains := PEnd - P;
  ToParse := LenRemains;
  { only six digits count }
  if LenRemains >= 6 then
    ToParse := 6;
  if not ParseDigits(T, P, Microsecond, ToParse) then
    Exit(-3);
  { fewer digits: fill up with zeros }
  if (ToParse >= 1) and (ToParse < 6) then
    Microsecond := Microsecond * Correction[ToParse];
  { more digits are allowed, but cut off }
  while IsDigitCh(At(T, P)) do
    Inc(P);
  Result := Ord(At(T, P) <> #0);
end;

{ parse_isoformat_time over the whole of T: 0 no offset, 1 offset,
  negative on error. }
function ParseIsoformatTime(const T: string; out Hour, Minute, Second,
  Microsecond, TzOffset, TzMicrosecond: Integer): Integer;
var
  PEnd, TzPos, Rv, TzSign, TzHour, TzMinute, TzSecond: Integer;
begin
  TzOffset := 0;
  TzMicrosecond := 0;
  PEnd := Length(T);
  TzPos := 0;
  { look for the start of the zone }
  repeat
    if At(T, TzPos) in ['Z', '+', '-'] then
      Break;
    Inc(TzPos);
  until TzPos >= PEnd;
  Rv := ParseHHMMSSFF(T, 0, TzPos, Hour, Minute, Second, Microsecond);
  if Rv < 0 then
    Exit(Rv)
  else if TzPos = PEnd then
  begin
    { something was left behind the time }
    if Rv = 1 then
      Exit(-5)
    else
      Exit(0);
  end;
  if At(T, TzPos) = 'Z' then
  begin
    TzOffset := 0;
    TzMicrosecond := 0;
    { nothing may follow the Z }
    if At(T, TzPos + 1) <> #0 then
      Exit(-5)
    else
      Exit(1);
  end;
  if At(T, TzPos) = '-' then
    TzSign := -1
  else
    TzSign := 1;
  Inc(TzPos);
  Rv := ParseHHMMSSFF(T, TzPos, PEnd, TzHour, TzMinute, TzSecond,
    TzMicrosecond);
  { all parts have the sign of the hour }
  TzOffset := TzSign * (TzHour * 3600 + TzMinute * 60 + TzSecond);
  TzMicrosecond := TzMicrosecond * TzSign;
  if Rv <> 0 then
    Result := -5
  else
    Result := 1;
end;

procedure RaiseInvalidIso(const S: string);
begin
  raise EDateTimeError.Create('Invalid isoformat string: ' +
    PyStrRepr(S));
end;

{ date_fromisoformat }
function DateFromIsoFormat(const S: string): TDateRec;
var
  Len, Rv, Y, M, D: Integer;
begin
  Len := Length(S);
  Y := 0;
  M := 0;
  D := 0;
  { the only lengths that a date can have }
  if (Len = 7) or (Len = 8) or (Len = 10) then
    Rv := ParseIsoformatDate(S, Len, Y, M, D)
  else
    Rv := -1;
  if Rv < 0 then
    RaiseInvalidIso(S);
  Result := DateCreate(Y, M, D);
end;

{ _find_isoformat_datetime_separator }
function FindIsoformatDatetimeSeparator(const S: string;
  Len: Integer): Integer;
var
  Idx: Integer;
begin
  { the form 2024W05, with nothing behind it }
  if Len = 7 then
    Exit(7);
  { with lines: the place depends on the form with weeks }
  if At(S, 4) = '-' then
  begin
    if At(S, 5) = 'W' then
    begin
      if Len < 8 then
        Exit(-1);
      { the day of the week, or a time after a line }
      if (Len > 8) and (At(S, 8) = '-') then
      begin
        if Len = 9 then
          Exit(-1);
        { the line was the separator, as the digits go on }
        if (Len > 10) and IsDigitCh(At(S, 10)) then
          Exit(8);
        Exit(10);
      end
      else
        Exit(8);
    end
    else
      Exit(10);
  end
  { without lines }
  else
  begin
    if At(S, 4) = 'W' then
    begin
      { count the digits after the W }
      Idx := 7;
      while Idx < Len do
      begin
        if not IsDigitCh(At(S, Idx)) then
          Break;
        Inc(Idx);
      end;
      { only a date }
      if Idx < 9 then
        Exit(Idx);
      { the number of digits tells if there is a day of the week }
      if Idx mod 2 = 0 then
        Exit(7)
      else
        Exit(8);
    end
    else
      Exit(8);
  end;
end;

{ Code points in a UTF-8 string (PyUnicode_GetLength). }
function Utf8Length(const S: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to Length(S) do
    { all but the following bytes of a character }
    if (Ord(S[I]) and $C0) <> $80 then
      Inc(Result);
end;

{ datetime_fromisoformat }
function DateTimeFromIsoFormat(const S: string): TDateTimeRec;
var
  Len, SepLoc, P, Rv: Integer;
  Year, Month, Day, Hour, Minute, Second, Microsecond: Integer;
  TzOffset, TzUsec: Integer;
  TotalUs: Int64;
begin
  if Utf8Length(S) < 7 then
    RaiseInvalidIso(S);
  Len := Length(S);
  SepLoc := FindIsoformatDatetimeSeparator(S, Len);
  Hour := 0;
  Minute := 0;
  Second := 0;
  Microsecond := 0;
  TzOffset := 0;
  TzUsec := 0;
  if SepLoc < 0 then
    Rv := ParseIsoformatDate(S, MaxInt, Year, Month, Day)
  else
    Rv := ParseIsoformatDate(S, SepLoc, Year, Month, Day);
  if (Rv = 0) and (Len > SepLoc) then
  begin
    P := SepLoc;
    { the separator can be any character, so skip all its bytes }
    if (Ord(At(S, P)) and $80) = 0 then
      Inc(P)
    else
      case Ord(At(S, P)) and $F0 of
        $E0: Inc(P, 3);
        $F0: Inc(P, 4);
        else
          Inc(P, 2);
      end;
    Rv := ParseIsoformatTime(Copy(S, P + 1, MaxInt), Hour, Minute,
      Second, Microsecond, TzOffset, TzUsec);
  end;
  if Rv < 0 then
    RaiseInvalidIso(S);
  { tzinfo_from_isoformat_results, then new_datetime }
  { 1 means that there was a zone }
  Result.HasTz := Rv = 1;
  Result.OffsetSeconds := 0;
  Result.OffsetMicroseconds := 0;
  { an offset of 0 is plain UTC }
  if Result.HasTz and (TzOffset <> 0) then
  begin
    TotalUs := Int64(TzOffset) * 1000000 + TzUsec;
    CheckTimezoneOffset(TotalUs);
    SetOffsetUs(Result, TotalUs);
  end;
  Result.Date := DateCreate(Year, Month, Day);
  Result.Time := TimeCreate(Hour, Minute, Second, Microsecond);
end;

// ---- More date/datetime API ---------------------------------------------------------

{ date.isocalendar() }
procedure DateIsoCalendar(const D: TDateRec;
  out IsoYear, IsoWeek, IsoWeekday: Integer);
var
  Week1Monday, Today, Week, Day: Integer;
begin
  IsoYear := D.Year;
  Week1Monday := IsoWeek1Monday(IsoYear);
  Today := YmdToOrd(D.Year, D.Month, D.Day);
  { weeks since the first Monday, counted from 0 }
  Week := FloorDivInt64(Today - Week1Monday, 7);
  Day := Today - Week1Monday - Week * 7;
  { the first days can belong to the last year }
  if Week < 0 then
  begin
    Dec(IsoYear);
    Week1Monday := IsoWeek1Monday(IsoYear);
    Week := FloorDivInt64(Today - Week1Monday, 7);
    Day := Today - Week1Monday - Week * 7;
  end
  { and the last days to the next one }
  else if (Week >= 52) and (Today >= IsoWeek1Monday(IsoYear + 1)) then
  begin
    Inc(IsoYear);
    Week := 0;
  end;
  IsoWeek := Week + 1;
  IsoWeekday := Day + 1;
end;

{ date.fromisocalendar }
function DateFromIsoCalendar(Year, Week, Day: Integer): TDateRec;
var
  Y, M, D: Integer;
begin
  case IsoToYmd(Year, Week, Day, Y, M, D) of
    -4: raise EDateTimeError.CreateFmt('Year is out of range: %d', [Year]);
    -2: raise EDateTimeError.CreateFmt('Invalid week: %d', [Week]);
    -3: raise EDateTimeError.CreateFmt(
          'Invalid day: %d (range is [1, 7])', [Day]);
  end;
  Result := DateCreate(Y, M, D);
end;

{ format_ctime }
function FormatCtime(const D: TDateRec; Hours, Minutes,
  Seconds: Integer): string;
begin
  Result := WeekdayNamesShort[DateWeekday(D)] + ' ' +
    MonthNamesShort[D.Month] + ' ' + SpacePad(D.Day, 2) + ' ' +
    PadNum(Hours, 2) + ':' + PadNum(Minutes, 2) + ':' +
    PadNum(Seconds, 2) + ' ' + PadNum(D.Year, 4);
end;

function DateCtime(const D: TDateRec): string;
begin
  Result := FormatCtime(D, 0, 0, 0);
end;

function DateTimeCtime(const DT: TDateTimeRec): string;
begin
  Result := FormatCtime(DT.Date, DT.Time.Hour, DT.Time.Minute,
    DT.Time.Second);
end;

function DateTimeCombine(const D: TDateRec;
  const T: TTimeRec): TDateTimeRec;
begin
  Result := DateTimeCreate(D.Year, D.Month, D.Day, T.Hour, T.Minute,
    T.Second, T.Microsecond);
end;

function DateTimeCombineWithOffset(const D: TDateRec; const T: TTimeRec;
  OffsetSeconds: Integer): TDateTimeRec;
begin
  Result := DateTimeWithOffset(D.Year, D.Month, D.Day, T.Hour, T.Minute,
    T.Second, T.Microsecond, OffsetSeconds);
end;

function UtcEpoch: TDateTimeRec;
begin
  Result := DateTimeWithOffset(1970, 1, 1, 0, 0, 0, 0, 0);
end;

{ datetime_timestamp, aware branch: (self - epoch).total_seconds() }
function DateTimeTimestamp(const DT: TDateTimeRec): Double;
begin
  { only the zone tells which moment it is }
  if not DT.HasTz then
    raise EDateTimeError.Create('timestamp() of a naive datetime needs ' +
      'the local time zone: use DateTimeLocal.LocalTimestamp');
  Result := TimedeltaTotalSeconds(DateTimeDiff(DT, UtcEpoch));
end;

{ C round(): half away from zero }
function CRound(X: Double): Double;
var
  T: Double;
begin
  { cut, then look at what is missing }
  T := Int(X);
  if X - T >= 0.5 then
    T := T + 1.0
  else if X - T <= -0.5 then
    T := T - 1.0;
  Result := T;
end;

{ pytime_round_half_even }
function RoundHalfEvenDouble(X: Double): Double;
begin
  Result := CRound(X);
  { just in the middle: take the even one }
  if Abs(X - Result) = 0.5 then
    Result := 2.0 * CRound(X / 2.0);
end;

{ _PyTime_ObjectToTimeval for a float, _PyTime_ROUND_HALF_EVEN }
procedure TimestampToTimeval(Timestamp: Double; out Sec: Int64;
  out Usec: Integer);
var
  IntPart, FloatPart: Double;
begin
  Sec := 0;
  Usec := 0;
  if IsNan(Timestamp) then
    raise EDateTimeError.Create('Invalid value NaN (not a number)');
  if IsInfinite(Timestamp) then
    raise EDateTimeError.Create(
      'timestamp out of range for platform time_t');
  { whole seconds and the rest, which keeps the sign }
  IntPart := Int(Timestamp);
  FloatPart := Timestamp - IntPart;
  FloatPart := RoundHalfEvenDouble(FloatPart * 1e6);
  { rounding can reach a full second }
  if FloatPart >= 1e6 then
  begin
    FloatPart := FloatPart - 1e6;
    IntPart := IntPart + 1.0;
  end
  { before 1970 the rest must still be positive }
  else if FloatPart < 0 then
  begin
    FloatPart := FloatPart + 1e6;
    IntPart := IntPart - 1.0;
  end;
  { the range of Int64 }
  if not ((-9223372036854775808.0 <= IntPart) and
      (IntPart < 9223372036854775808.0)) then
    raise EDateTimeError.Create(
      'timestamp out of range for platform time_t');
  Sec := Trunc(IntPart);
  Usec := Trunc(FloatPart);
end;

{ gmtime_r: proleptic Gregorian civil date for any day count. The year
  must fit tm_year (an int), as glibc requires. }
procedure GmTime(Timet: Int64; out Year: Int64; out Month, Day, Hour,
  Minute, Second: Integer);
var
  Days, Secs, Era, Doe, Yoe, Doy, Mp: Int64;
begin
  { whole days since 1970, also right before it }
  Days := FloorDivInt64(Timet, 86400);
  Secs := Timet - Days * 86400;
  Hour := Integer(Secs div 3600);
  Minute := Integer((Secs mod 3600) div 60);
  Second := Integer(Secs mod 60);
  { days_from_civil inverse (H. Hinnant), epoch 1970-01-01 }
  { count from 1 March of year 0, so 29 February is the last day of a year }
  Days := Days + 719468;
  Era := FloorDivInt64(Days, 146097);
  { the day in a span of 400 years }
  Doe := Days - Era * 146097;
  { the year in this span }
  Yoe := (Doe - Doe div 1460 + Doe div 36524 - Doe div 146096) div 365;
  Year := Yoe + Era * 400;
  { the day of the year, from 1 March }
  Doy := Doe - (365 * Yoe + Yoe div 4 - Yoe div 100);
  { the month, from March }
  Mp := (5 * Doy + 2) div 153;
  Day := Integer(Doy - (153 * Mp + 2) div 5 + 1);
  if Mp < 10 then
    Month := Integer(Mp + 3)
  else
    Month := Integer(Mp - 9);
  { January and February belong to the next year }
  if Month <= 2 then
    Inc(Year);
  if (Year - 1900 < Low(LongInt)) or (Year - 1900 > High(LongInt)) then
    raise EDateTimeError.Create(
      '[Errno 75] Value too large for defined data type');
end;

{ datetime_from_timet_and_us with gmtime }
function DateTimeFromTimetUs(Timet: Int64; Us: Integer): TDateTimeRec;
var
  Year: Int64;
  Month, Day, Hour, Minute, Second: Integer;
begin
  GmTime(Timet, Year, Month, Day, Hour, Minute, Second);
  if (Year < MinYear) or (Year > MaxYear) then
    raise EDateTimeError.CreateFmt('year %d is out of range', [Year]);
  Result := DateTimeCreate(Integer(Year), Month, Day, Hour, Minute,
    { a leap second would be 60, which is not allowed }
    Min(59, Second), Us);
end;

function DateTimeUtcFromTimestamp(Timestamp: Double): TDateTimeRec;
var
  Sec: Int64;
  Us: Integer;
begin
  TimestampToTimeval(Timestamp, Sec, Us);
  Result := DateTimeFromTimetUs(Sec, Us);
end;

{ timezone.fromutc on a UTC wall time }
function FromUtcWithOffset(const Utc: TDateTimeRec;
  OffsetUsTotal: Int64): TDateTimeRec;
var
  Tagged: TDateTimeRec;
begin
  { first give it the zone, then move the clock }
  Tagged := Utc;
  Tagged.HasTz := True;
  SetOffsetUs(Tagged, OffsetUsTotal);
  Result := DateTimeAddTimedelta(Tagged, NewDelta(0, 0, OffsetUsTotal));
end;

function DateTimeFromTimestamp(Timestamp: Double;
  OffsetSeconds: Integer): TDateTimeRec;
begin
  TimezoneOffsetSeconds(OffsetSeconds);
  Result := FromUtcWithOffset(DateTimeUtcFromTimestamp(Timestamp),
    Int64(OffsetSeconds) * 1000000);
end;

{ Default clock: SysUtils.Now is local time with millisecond
  resolution; GetLocalTimeOffset is UTC minus local, in minutes. }
procedure DefaultClock(out UtcMicroseconds: Int64;
  out LocalOffsetSeconds: Integer);
var
  LocalNow: TDateTime;
  LocalUs: Int64;
begin
  LocalNow := Now;
  { the sign is the other way round, and in minutes }
  LocalOffsetSeconds := -GetLocalTimeOffset * 60;
  { 25569 is the number of days from 1899 to 1970 }
  LocalUs := Round((LocalNow - 25569.0) * 86400000.0) * 1000;
  UtcMicroseconds := LocalUs - Int64(LocalOffsetSeconds) * 1000000;
end;

procedure ReadClock(out UtcUs: Int64; out LocalOffset: Integer);
begin
  { a test or another unit can give a clock of its own }
  if Assigned(DateTimeClockHook) then
    DateTimeClockHook(UtcUs, LocalOffset)
  else
    DefaultClock(UtcUs, LocalOffset);
end;

function UtcFromMicros(UtcUs: Int64): TDateTimeRec;
var
  Sec: Int64;
begin
  { also right before 1970 }
  Sec := FloorDivInt64(UtcUs, 1000000);
  Result := DateTimeFromTimetUs(Sec, Integer(UtcUs - Sec * 1000000));
end;

function DateTimeUtcNow: TDateTimeRec;
var
  UtcUs: Int64;
  LocalOffset: Integer;
begin
  ReadClock(UtcUs, LocalOffset);
  Result := UtcFromMicros(UtcUs);
end;

function DateTimeNowWithOffset(OffsetSeconds: Integer): TDateTimeRec;
var
  UtcUs: Int64;
  LocalOffset: Integer;
begin
  TimezoneOffsetSeconds(OffsetSeconds);
  ReadClock(UtcUs, LocalOffset);
  { the same moment, seen in another zone }
  Result := FromUtcWithOffset(UtcFromMicros(UtcUs),
    Int64(OffsetSeconds) * 1000000);
end;

function DateTimeNow: TDateTimeRec;
var
  UtcUs: Int64;
  LocalOffset: Integer;
begin
  ReadClock(UtcUs, LocalOffset);
  Result := UtcFromMicros(UtcUs + Int64(LocalOffset) * 1000000);
end;

function DateToday: TDateRec;
begin
  Result := DateTimeNow.Date;
end;


{ time_fromisoformat }
function TimeFromIsoFormat(const S: string; out HasTz: Boolean;
  out OffsetMicroseconds: Int64): TTimeRec;
var
  P: string;
  Rv, Hour, Minute, Second, Microsecond, TzOffset, TzUsec: Integer;
begin
  P := S;
  { a T in front is allowed }
  if At(P, 0) = 'T' then
    Delete(P, 1, 1);
  Rv := ParseIsoformatTime(P, Hour, Minute, Second, Microsecond, TzOffset,
    TzUsec);
  if Rv < 0 then
    RaiseInvalidIso(S);
  HasTz := Rv = 1;
  OffsetMicroseconds := 0;
  if HasTz and (TzOffset <> 0) then
  begin
    OffsetMicroseconds := Int64(TzOffset) * 1000000 + TzUsec;
    CheckTimezoneOffset(OffsetMicroseconds);
  end;
  Result := TimeCreate(Hour, Minute, Second, Microsecond);
end;

function TimeFromIsoFormat(const S: string): TTimeRec;
var
  HasTz: Boolean;
  Off: Int64;
begin
  Result := TimeFromIsoFormat(S, HasTz, Off);
end;

// ---- strftime ------------------------------------------------------------------------

{ glibc %U: Sunday-based week of the year }
function WeekNumberU(const D: TDateRec): Integer;
var
  Yday, WdaySun0: Integer;
begin
  Yday := DateDayOfYear(D) - 1;
  { 0 is Sunday here }
  WdaySun0 := (DateWeekday(D) + 1) mod 7;
  Result := (Yday + 7 - WdaySun0) div 7;
end;

{ glibc %W: Monday-based week of the year }
function WeekNumberW(const D: TDateRec): Integer;
var
  Yday: Integer;
begin
  Yday := DateDayOfYear(D) - 1;
  Result := (Yday + 7 - DateWeekday(D)) div 7;
end;

procedure IsoCalendarInfo(const D: TDateRec;
  out IsoYear, IsoWeek: Integer);
var
  Ordinal, Week1Monday: Integer;
begin
  IsoYear := D.Year;
  Ordinal := DateOrdinal(D);
  Week1Monday := IsoWeek1Monday(IsoYear);
  { it belongs to the last year }
  if Ordinal < Week1Monday then
  begin
    Dec(IsoYear);
    Week1Monday := IsoWeek1Monday(IsoYear);
  end
  { it belongs to the next year }
  else if (IsoYear < MaxYear) and
      (Ordinal >= IsoWeek1Monday(IsoYear + 1)) then
  begin
    Inc(IsoYear);
    Week1Monday := IsoWeek1Monday(IsoYear);
  end;
  IsoWeek := (Ordinal - Week1Monday) div 7 + 1;
end;

{ __strftime_internal of glibc (time/strftime_l.c) in the C locale: a
  directive is '%', any flags of '_', '-', '0', '^' and '#', a width,
  a modifier E or O, and the letter. A directive that is not known is
  copied as it stands. }
function GlibcStrftime(const DT: TDateTimeRec; const Fmt: string): string;
var
  I, Start, Width, WD, H12, IsoY, IsoWk, Limit: Integer;
  Code, Pad, Modifier: Char;
  ToLow, ToUp, ChangeCase: Boolean;
  D: TDateRec;
  Seconds: Int64;

  { the macros add and cpy: the text at the right of the width }
  procedure Cpy(const Text: string);
  var
    Fill: Char;
  begin
    { the width that the program asked for }
    if Width > Length(Text) then
    begin
      Fill := ' ';
      if Pad = '0' then
        Fill := '0';
      Result := Result + StringOfChar(Fill, Width - Length(Text));
    end;
    if ToLow then
      Result := Result + LowerCase(Text)
    else if ToUp then
      Result := Result + UpperCase(Text)
    else
      Result := Result + Text;
  end;

  procedure BadFormat;
  begin
    Cpy(Copy(Fmt, Start, I - Start));
  end;

  { do_number, with the digits the directive has at least; Bad is the
    modifier it does not take }
  procedure Number(Digits: Integer; Value: Int64; const Bad: string = 'E');
  var
    Text: string;
    Padding: Integer;
  begin
    if (Modifier <> #0) and (Pos(Modifier, Bad) > 0) then
    begin
      BadFormat;
      Exit;
    end;
    { the larger of both wins }
    if Width > Digits then
      Digits := Width;
    Text := IntToStr(Value);
    Padding := Digits - Length(Text);
    { a line as the flag means: do not fill up }
    if (Pad <> '-') and (Padding > 0) then
    begin
      if Pad = '_' then
        Text := StringOfChar(' ', Padding) + Text
      { the sign comes in front of the zeros }
      else if Value < 0 then
        Text := '-' + StringOfChar('0', Padding) + Copy(Text, 2, MaxInt)
      else
        Text := StringOfChar('0', Padding) + Text;
    end;
    Cpy(Text);
  end;

  { do_number_spacepad }
  procedure NumberSpacePad(Digits: Integer; Value: Int64);
  begin
    { blanks, if no other flag was given }
    if (Pad <> '0') and (Pad <> '-') then
      Pad := '_';
    Number(Digits, Value);
  end;

  procedure Name(const Text, Bad: string);
  begin
    { the flag # makes names large }
    if ChangeCase then
      ToUp := True;
    if (Modifier <> #0) and (Pos(Modifier, Bad) > 0) then
      BadFormat
    else
      Cpy(Text);
  end;

  procedure SubFormat(const F, Bad: string);
  begin
    if (Modifier <> #0) and (Pos(Modifier, Bad) > 0) then
      BadFormat
    else
      Cpy(GlibcStrftime(DT, F));
  end;

  procedure AmPm;
  begin
    { but these small }
    if ChangeCase then
    begin
      ToUp := False;
      ToLow := True;
    end;
    if DT.Time.Hour < 12 then
      Cpy('AM')
    else
      Cpy('PM');
  end;

{ this is where the work of GlibcStrftime starts }
begin
  Result := '';
  D := DT.Date;
  WD := DateWeekday(D);
  IsoCalendarInfo(D, IsoY, IsoWk);
  { 0 and 12 are both shown as 12 }
  H12 := DT.Time.Hour mod 12;
  if H12 = 0 then
    H12 := 12;
  { the largest buffer that time.strftime tries; a text that does not fit
    comes back as '' }
  Limit := 1024;
  while Limit < 256 * Int64(Length(Fmt)) do
    Limit := Limit * 2;
  I := 1;
  while I <= Length(Fmt) do
  begin
    { a normal character }
    if Fmt[I] <> '%' then
    begin
      Result := Result + Fmt[I];
      Inc(I);
      Continue;
    end;
    { for the case that the directive is not known }
    Start := I;
    Inc(I);
    Pad := #0;
    Modifier := #0;
    ToLow := False;
    ToUp := False;
    ChangeCase := False;
    { any number of flags, of which the last one counts }
    while At(Fmt, I - 1) in ['_', '-', '0', '^', '#'] do
    begin
      case Fmt[I] of
        '^': ToUp := True;
        '#': ChangeCase := True;
        else
          Pad := Fmt[I];
      end;
      Inc(I);
    end;
    Width := -1;
    { then the width }
    if IsDigitCh(At(Fmt, I - 1)) then
    begin
      Width := 0;
      while IsDigitCh(At(Fmt, I - 1)) do
      begin
        { too large, so it stays at the largest number }
        if Width > (MaxInt - 9) div 10 then
          Width := MaxInt
        else
          Width := Width * 10 + Ord(Fmt[I]) - Ord('0');
        Inc(I);
      end;
      if Width >= Limit then
        Exit('');
    end;
    { then E or O, which change nothing here }
    if At(Fmt, I - 1) in ['E', 'O'] then
    begin
      Modifier := Fmt[I];
      Inc(I);
    end;
    if I > Length(Fmt) then
    begin
      { % at the end of the format }
      BadFormat;
      Break;
    end;
    Code := Fmt[I];
    Inc(I);
    case Code of
      { with a modifier it is not known, and copied from the last % on }
      '%': Cpy('%');
      'a': Name(WeekdayNamesShort[WD], 'EO');
      'A': Name(WeekdayNamesLong[WD], 'EO');
      'b', 'h': Name(MonthNamesShort[D.Month], 'E');
      'B': Name(MonthNamesLong[D.Month], 'E');
      'c': SubFormat('%a %b %e %H:%M:%S %Y', 'O');
      'C': Number(1, D.Year div 100, '');
      'd': Number(2, D.Day);
      'D': SubFormat('%m/%d/%y', 'EO');
      'e': NumberSpacePad(2, D.Day);
      'F': SubFormat('%Y-%m-%d', 'EO');
      'g': Number(2, IsoY mod 100);
      'G': Number(1, IsoY);
      'H': Number(2, DT.Time.Hour);
      'I': Number(2, H12);
      'j': Number(3, DateDayOfYear(D));
      'k': NumberSpacePad(2, DT.Time.Hour);
      'l': NumberSpacePad(2, H12);
      'm': Number(2, D.Month);
      'M': Number(2, DT.Time.Minute);
      'n': Cpy(#10);
      'p': AmPm;
      'P':
        begin
          ToLow := True;
          AmPm;
        end;
      'r': SubFormat('%I:%M:%S %p', '');
      'R': SubFormat('%H:%M', '');
      's':
        { the unit DateTimeLocal knows the zone of the system }
        if Assigned(DateTimeLocalSecondsHook) then
        begin
          Seconds := DateTimeLocalSecondsHook(DT);
          { do_number_sign_and_padding, whose digits are 1 here }
          Cpy(IntToStr(Seconds));
        end
        else
          BadFormat;
      'S': Number(2, DT.Time.Second);
      't': Cpy(#9);
      'T': SubFormat('%H:%M:%S', '');
      'u': Number(1, WD + 1, '');
      'U': Number(2, WeekNumberU(D));
      'V': Number(2, IsoWk);
      'w': Number(1, (WD + 1) mod 7);
      'W': Number(2, WeekNumberW(D));
      'x': SubFormat('%m/%d/%y', 'O');
      'X': SubFormat('%H:%M:%S', 'O');
      'y': Number(2, D.Year mod 100, '');
      'Y': Number(1, D.Year, 'O');
      { a plain %z or %Z is not left here; with a flag, struct_time has
        no zone to show }
      'z': ;
      'Z':
        if Pad <> '-' then
          Cpy('');
      else
        BadFormat;
    end;
  end;
  { it would not fit into the buffer of Python }
  if Length(Result) >= Limit then
    Result := '';
end;

{ time.strftime: ASCII is formatted, the rest is copied up to a % }
function TimeStrftime(const DT: TDateTimeRec; const Fmt: string): string;
var
  I, Start: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(Fmt) do
  begin
    Start := I;
    { one part of only ASCII }
    while (I <= Length(Fmt)) and (Fmt[I] in [#1..#127]) do
      Inc(I);
    if I > Start then
      Result := Result + GlibcStrftime(DT, Copy(Fmt, Start, I - Start));
    Start := I;
    { then all up to the next % }
    while (I <= Length(Fmt)) and (Fmt[I] <> '%') do
      Inc(I);
    Result := Result + Copy(Fmt, Start, I - Start);
  end;
end;

{ wrap_strftime: %z, %:z, %Z and %f are replaced in the format, and the
  rest is for time.strftime }
function FormatWithCodes(const DT: TDateTimeRec;
  const Fmt: string): string;
var
  I: Integer;
  NewFmt: string;
begin
  NewFmt := '';
  I := 1;
  while I <= Length(Fmt) do
  begin
    { a % at the end stays as it is }
    if (Fmt[I] <> '%') or (I = Length(Fmt)) then
    begin
      NewFmt := NewFmt + Fmt[I];
      Inc(I);
      Continue;
    end;
    Inc(I, 2);
    case Fmt[I - 1] of
      'z':
        { nothing for a time without a zone }
        if DT.HasTz then
          NewFmt := NewFmt + FormatOffset(OffsetUs(DT), '');
      'Z':
        if DT.HasTz then
          NewFmt := NewFmt + TimezoneName(OffsetUs(DT));
      'f': NewFmt := NewFmt + PadNum(DT.Time.Microsecond, 6);
      else
        { three characters long }
        if (Fmt[I - 1] = ':') and (At(Fmt, I - 1) = 'z') then
        begin
          Inc(I);
          if DT.HasTz then
            NewFmt := NewFmt + FormatOffset(OffsetUs(DT), ':');
        end
        else
          { all others are for strftime itself }
          NewFmt := NewFmt + '%' + Fmt[I - 1];
    end;
  end;
  Result := TimeStrftime(DT, NewFmt);
end;

function DateTimeFormat(const DT: TDateTimeRec;
  const Fmt: string): string;
begin
  Result := FormatWithCodes(DT, Fmt);
end;

function DateFormat(const D: TDateRec; const Fmt: string): string;
var
  DT: TDateTimeRec;
begin
  DT.Date := D;
  DT.Time := TimeCreate(0, 0, 0, 0);
  DT.HasTz := False;
  DT.OffsetSeconds := 0;
  DT.OffsetMicroseconds := 0;
  Result := FormatWithCodes(DT, Fmt);
end;

// ---- strptime (Lib/_strptime.py over the Re unit) -------------------------------

const
  { TimeRE for the C locale, as _strptime builds it (names already in
    __seqToRE's longest-first order). }
  ReD = '(?P<d>3[0-1]|[1-2]\d|0[1-9]|[1-9]| [1-9])';
  ReH = '(?P<H>2[0-3]|[0-1]\d|\d)';
  ReM = '(?P<M>[0-5]\d|\d)';
  ReS = '(?P<S>6[0-1]|[0-5]\d|\d)';
  ReMonth = '(?P<m>1[0-2]|0[1-9]|[1-9])';
  ReY2 = '(?P<y>\d\d)';
  ReY4 = '(?P<Y>\d\d\d\d)';
  ReAbbrDay = '(?P<a>mon|tue|wed|thu|fri|sat|sun)';
  ReAbbrMonth = '(?P<b>jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)';

{ TimeRE[Key]; False where the dict lookup raises KeyError. Names
  receives the pattern's group names in order. }
function TimeReLookup(const Key, ZonePattern: string; out Pattern: string;
  out Names: string): Boolean;
begin
  Result := True;
  Names := Key;
  if Key = 'd' then Pattern := ReD
  else if Key = 'f' then Pattern := '(?P<f>[0-9]{1,6})'
  else if Key = 'H' then Pattern := ReH
  else if Key = 'I' then Pattern := '(?P<I>1[0-2]|0[1-9]|[1-9]| [1-9])'
  else if Key = 'G' then Pattern := '(?P<G>\d\d\d\d)'
  else if Key = 'j' then
    Pattern := '(?P<j>36[0-6]|3[0-5]\d|[1-2]\d\d|0[1-9]\d|00[1-9]|' +
      '[1-9]\d|0[1-9]|[1-9])'
  else if Key = 'm' then Pattern := ReMonth
  else if Key = 'M' then Pattern := ReM
  else if Key = 'S' then Pattern := ReS
  else if Key = 'U' then Pattern := '(?P<U>5[0-3]|[0-4]\d|\d)'
  else if Key = 'W' then Pattern := '(?P<W>5[0-3]|[0-4]\d|\d)'
  else if Key = 'w' then Pattern := '(?P<w>[0-6])'
  else if Key = 'u' then Pattern := '(?P<u>[1-7])'
  else if Key = 'V' then Pattern := '(?P<V>5[0-3]|0[1-9]|[1-4]\d|\d)'
  else if Key = 'y' then Pattern := ReY2
  else if Key = 'Y' then Pattern := ReY4
  else if Key = 'z' then
    Pattern := '(?P<z>[+-]\d\d:?[0-5]\d(:?[0-5]\d(\.\d{1,6})?)?|(?-i:Z))'
  else if Key = 'A' then
    Pattern := '(?P<A>wednesday|thursday|saturday|tuesday|monday|' +
      'friday|sunday)'
  else if Key = 'a' then Pattern := ReAbbrDay
  else if Key = 'B' then
    Pattern := '(?P<B>september|february|november|december|january|' +
      'october|august|march|april|june|july|may)'
  else if Key = 'b' then Pattern := ReAbbrMonth
  else if Key = 'p' then Pattern := '(?P<p>am|pm)'
  else if Key = 'Z' then Pattern := '(?P<Z>' + ZonePattern + ')'
  { a plain % }
  else if Key = '%' then
  begin
    Pattern := '%';
    Names := '';
  end
  { the forms with an O take one or two digits }
  else if (Length(Key) = 2) and (Key[1] = 'O') and
      (Pos(Key[2], 'dmyHIMS') > 0) then
  begin
    Pattern := '(?P<' + Key[2] + '>\d\d|\d| \d)';
    Names := Key[2];
  end
  else if Key = 'Ow' then
  begin
    Pattern := '(?P<w>\d)';
    Names := 'w';
  end
  { these three stand for several others }
  else if Key = 'X' then
  begin
    Pattern := ReH + ':' + ReM + ':' + ReS;
    Names := 'HMS';
  end
  else if Key = 'x' then
  begin
    Pattern := ReMonth + '/' + ReD + '/' + ReY2;
    Names := 'mdy';
  end
  else if Key = 'c' then
  begin
    Pattern := ReAbbrDay + '\s+' + ReAbbrMonth + '\s+' + ReD + '\s+' +
      ReH + ':' + ReM + ':' + ReS + '\s+' + ReY4;
    Names := 'abdHMSY';
  end
  { the caller raises the error }
  else
  begin
    Pattern := '';
    Names := '';
    Result := False;
  end;
end;

function IsPyWhitespace(C: Char): Boolean; inline;
begin
  Result := C in [#9, #10, #11, #12, #13, ' ', #28, #29, #30, #31];
end;

{ TimeRE.pattern: escape regex syntax, collapse whitespace runs to \s+,
  widen ' for br_FR, then substitute %(O?.) directives. }
function TimeRePattern(const Format, ZonePattern: string;
  out Names: string): string;
var
  Esc, Key, Pat, GroupNames: string;
  I, J: Integer;
  C: Char;
begin
  Esc := '';
  I := 1;
  while I <= Length(Format) do
  begin
    C := Format[I];
    { these have a meaning in a pattern }
    if Pos(C, '\.^$*+?(){}[]|') > 0 then
      Esc := Esc + '\' + C
    else if IsPyWhitespace(C) then
    begin
      { any blanks match any others }
      while (I + 1 <= Length(Format)) and IsPyWhitespace(Format[I + 1]) do
        Inc(I);
      Esc := Esc + '\s+';
    end
    { a second kind of apostrophe is good too }
    else if C = '''' then
      Esc := Esc + '[''' + #$CA#$BC + ']'
    else
      Esc := Esc + C;
    Inc(I);
  end;
  Result := '';
  Names := '';
  I := 1;
  while I <= Length(Esc) do
  begin
    { a normal character }
    if (Esc[I] <> '%') or (I = Length(Esc)) or (Esc[I + 1] = #10) then
    begin
      Result := Result + Esc[I];
      Inc(I);
      Continue;
    end;
    { %(O?.): take 'O' when another non-newline character follows }
    J := I + 1;
    if (Esc[J] = 'O') and (J + 1 <= Length(Esc)) and
        (Esc[J + 1] <> #10) then
      Key := Copy(Esc, J, 2)
    else
      Key := Esc[J];
    if not TimeReLookup(Key, ZonePattern, Pat, GroupNames) then
    begin
      { the pattern has a backslash there, which the user did not write }
      if Key = '\' then
        Key := '%';
      raise EDateTimeError.CreateFmt(
        '''%s'' is a bad directive in format ''%s''', [Key, Format]);
    end;
    Result := Result + Pat;
    { so the caller knows which groups there are }
    Names := Names + GroupNames;
    I := J + Length(Key);
    if Key = '%' then
      I := J + 1;
  end;
end;

{ _calc_julian_from_U_or_W }
function CalcJulianFromUOrW(Year, WeekOfYear, DayOfWeek: Integer;
  WeekStartsMon: Boolean): Integer;
var
  FirstWeekday, Week0Length: Integer;
begin
  FirstWeekday := DateWeekday(DateCreate(Year, 1, 1));
  { weeks that start on Sunday need other numbers }
  if not WeekStartsMon then
  begin
    FirstWeekday := (FirstWeekday + 1) mod 7;
    DayOfWeek := (DayOfWeek + 1) mod 7;
  end;
  { the days before the first full week }
  Week0Length := (7 - FirstWeekday) mod 7;
  if WeekOfYear = 0 then
    Result := 1 + DayOfWeek - FirstWeekday
  else
    Result := 1 + Week0Length + 7 * (WeekOfYear - 1) + DayOfWeek;
end;

function IndexOfName(const Value: string;
  const Names: array of string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(Names) do
    if LowerCase(Names[I]) = LowerCase(Value) then
      Exit(I);
  Result := -1;
end;

{ __seqToRE of the names of the time zones: no_saving is utc, gmt and
  StdZone, has_saving is DstZone; longest first }
function ZoneNamesPattern(const StdZone, DstZone: string;
  Daylight: Boolean): string;
var
  Zones: array of string;
  I: Integer;

  procedure AddZone(const Name: string);
  var
    N, At: Integer;
  begin
    { each name only once }
    for N := 0 to High(Zones) do
      if Zones[N] = Name then
        Exit;
    { longer ones first, else a short one could win too early }
    At := 0;
    while (At < Length(Zones)) and
      (Length(Zones[At]) >= Length(Name)) do
      Inc(At);
    SetLength(Zones, Length(Zones) + 1);
    for N := High(Zones) downto At + 1 do
      Zones[N] := Zones[N - 1];
    Zones[At] := Name;
  end;

begin
  Zones := nil;
  AddZone('gmt');
  AddZone('utc');
  { the names of the system, in small letters }
  if StdZone <> '' then
    AddZone(LowerCase(StdZone));
  if Daylight and (DstZone <> '') then
    AddZone(LowerCase(DstZone));
  Result := '';
  for I := 0 to High(Zones) do
  begin
    if I > 0 then
      Result := Result + '|';
    { a name can have characters with a meaning }
    Result := Result + ReEscape(Zones[I]);
  end;
end;

function StrptimeParse(const Input, Fmt: string; const StdZone: string;
  const DstZone: string; Daylight: Boolean): TStrptimeResult;
var
  Pattern, Names, Key, Value, Z, Ampm, Rem: string;
  Regex: TRePattern;
  Found: TReMatch;
  I, EndPos: Integer;
  HasYear, HasIsoYear, HasIsoWeek, HasWeekOfYear, HasWeekday: Boolean;
  HasJulian, HasGmtoff, LeapYearFix, WeekStartsMon: Boolean;
  Year, IsoYear, Month, Day, Hour, Minute, Second, Fraction: Integer;
  IsoWeek, WeekOfYear, Weekday, Julian, Gmtoff, GmtoffFraction: Integer;
  Hours, Minutes, Seconds: Integer;
  TmpDate: TDateRec;
begin
  Result := Default(TStrptimeResult);
  { -1 means that it is not known }
  Result.Tz := -1;
  Pattern := TimeRePattern(Fmt, ZoneNamesPattern(StdZone, DstZone,
    Daylight), Names);
  Regex := ReCompile(Pattern, RE_IGNORECASE);
  { from the start of the text }
  Found := Regex.Match(Input);
  if Found = nil then
    raise EDateTimeError.Create('time data ' + PyStrRepr(Input) +
      ' does not match format ' + PyStrRepr(Fmt));
  try
    { all of it must be used }
    EndPos := Found.ByteEnd;
    if EndPos <> Length(Input) then
      raise EDateTimeError.Create('unconverted data remains: ' +
        Copy(Input, EndPos + 1, MaxInt));
    HasYear := False;
    HasIsoYear := False;
    HasIsoWeek := False;
    HasWeekOfYear := False;
    HasWeekday := False;
    HasJulian := False;
    HasGmtoff := False;
    WeekStartsMon := False;
    { what is missing counts as 1 January, 0 o'clock }
    Year := 0;
    IsoYear := 0;
    Month := 1;
    Day := 1;
    Hour := 0;
    Minute := 0;
    Second := 0;
    Fraction := 0;
    IsoWeek := 0;
    WeekOfYear := 0;
    Weekday := 0;
    Julian := 0;
    Gmtoff := 0;
    GmtoffFraction := 0;
    { in the order of the format }
    for I := 1 to Length(Names) do
    begin
      Key := Names[I];
      Value := Found.Group(Key);
      case Key[1] of
        'y':
          begin
            Year := StrToInt(Value);
            { up to 68 in this century, above in the last one }
            if Year <= 68 then
              Year := Year + 2000
            else
              Year := Year + 1900;
            HasYear := True;
          end;
        'Y':
          begin
            Year := StrToInt(Value);
            HasYear := True;
          end;
        'G':
          begin
            IsoYear := StrToInt(Value);
            HasIsoYear := True;
          end;
        { a blank can stand in front of one digit }
        'm': Month := StrToInt(Trim(Value));
        'B': Month := IndexOfName(Value, MonthNamesLong) + 1;
        'b': Month := IndexOfName(Value, MonthNamesShort) + 1;
        'd': Day := StrToInt(Trim(Value));
        'H': Hour := StrToInt(Trim(Value));
        'I':
          begin
            Hour := StrToInt(Trim(Value));
            Ampm := '';
            if Pos('p', Names) > 0 then
              Ampm := LowerCase(Found.Group('p'));
            { 12 am is 0 o'clock }
            if (Ampm = '') or (Ampm = 'am') then
            begin
              if Hour = 12 then
                Hour := 0;
            end
            else if Ampm = 'pm' then
            begin
              { 12 pm stays 12 }
              if Hour <> 12 then
                Hour := Hour + 12;
            end;
          end;
        'M': Minute := StrToInt(Trim(Value));
        'S': Second := StrToInt(Trim(Value));
        'f':
          begin
            { fewer digits: fill up with zeros }
            while Length(Value) < 6 do
              Value := Value + '0';
            Fraction := StrToInt(Value);
          end;
        'A':
          begin
            Weekday := IndexOfName(Value, WeekdayNamesLong);
            HasWeekday := True;
          end;
        'a':
          begin
            Weekday := IndexOfName(Value, WeekdayNamesShort);
            HasWeekday := True;
          end;
        'w':
          begin
            Weekday := StrToInt(Value);
            { 0 is Sunday here, but 6 for us }
            if Weekday = 0 then
              Weekday := 6
            else
              Dec(Weekday);
            HasWeekday := True;
          end;
        'u':
          begin
            { 1 is Monday here, but 0 for us }
            Weekday := StrToInt(Value) - 1;
            HasWeekday := True;
          end;
        'j':
          begin
            Julian := StrToInt(Value);
            HasJulian := True;
          end;
        'U', 'W':
          begin
            WeekOfYear := StrToInt(Value);
            { Key tells on which day the weeks start }
            WeekStartsMon := Key = 'W';
            HasWeekOfYear := True;
          end;
        'V':
          begin
            IsoWeek := StrToInt(Value);
            HasIsoWeek := True;
          end;
        'z':
          begin
            Z := Value;
            HasGmtoff := True;
            if Z = 'Z' then
              Gmtoff := 0
            else
            begin
              { the first colon decides: all or none }
              if Z[4] = ':' then
              begin
                Z := Copy(Z, 1, 3) + Copy(Z, 5, MaxInt);
                if Length(Z) > 5 then
                begin
                  if Z[6] <> ':' then
                    raise EDateTimeError.Create(
                      'Inconsistent use of : in ' + Value);
                  Z := Copy(Z, 1, 5) + Copy(Z, 7, MaxInt);
                end;
              end;
              { now without colons: sign, hours, minutes, seconds }
              Hours := StrToInt(Copy(Z, 2, 2));
              Minutes := StrToInt(Copy(Z, 4, 2));
              Seconds := 0;
              if Copy(Z, 6, 2) <> '' then
                Seconds := StrToInt(Copy(Z, 6, 2));
              Gmtoff := Hours * 3600 + Minutes * 60 + Seconds;
              Rem := Copy(Z, 9, MaxInt);
              { the part behind the point, filled up to six digits }
              while Length(Rem) < 6 do
                Rem := Rem + '0';
              GmtoffFraction := StrToInt(Rem);
              { all parts have the sign of the hour }
              if Z[1] = '-' then
              begin
                Gmtoff := -Gmtoff;
                GmtoffFraction := -GmtoffFraction;
              end;
            end;
          end;
        'Z':
          begin
            Result.HasZone := True;
            Result.Zone := Value;
            Value := LowerCase(Value);
            { a daylight zone of the same name as the standard one tells
              nothing }
            if (Value = 'utc') or (Value = 'gmt') then
              { no daylight time }
              Result.Tz := 0
            else if Daylight and SameText(StdZone, DstZone) then
              Result.Tz := -1
            else if Value = LowerCase(StdZone) then
              Result.Tz := 0
            else
              Result.Tz := 1;
          end;
      end;
    end;
  finally
    Found.Free;
  end;

  { some of them only make sense together }
  if HasIsoYear then
  begin
    if HasJulian then
      raise EDateTimeError.Create(
        'Day of the year directive ''%j'' is not compatible with ' +
        'ISO year directive ''%G''. Use ''%Y'' instead.')
    else if (not HasIsoWeek) or (not HasWeekday) then
      raise EDateTimeError.Create(
        'ISO year directive ''%G'' must be used with the ISO week ' +
        'directive ''%V'' and a weekday directive ' +
        '(''%A'', ''%a'', ''%w'', or ''%u'').');
  end
  else if HasIsoWeek then
  begin
    if (not HasYear) or (not HasWeekday) then
      raise EDateTimeError.Create(
        'ISO week directive ''%V'' must be used with the ISO year ' +
        'directive ''%G'' and a weekday directive ' +
        '(''%A'', ''%a'', ''%w'', or ''%u'').')
    else
      raise EDateTimeError.Create(
        'ISO week directive ''%V'' is incompatible with the year ' +
        'directive ''%Y''. Use the ISO year ''%G'' instead.');
  end;

  LeapYearFix := False;
  { without a year take 1900, but that has no 29 February }
  if not HasYear then
  begin
    if (Month = 2) and (Day = 29) then
    begin
      Year := 1904;
      LeapYearFix := True;
    end
    else
      Year := 1900;
  end;

  { from the week and the day to a date }
  if (not HasJulian) and HasWeekday then
  begin
    if HasWeekOfYear then
    begin
      Julian := CalcJulianFromUOrW(Year, WeekOfYear, Weekday,
        WeekStartsMon);
      HasJulian := True;
    end
    else if HasIsoYear and HasIsoWeek then
    begin
      { this gives the date at once }
      TmpDate := DateFromIsoCalendar(IsoYear, IsoWeek, Weekday + 1);
      Year := TmpDate.Year;
      Month := TmpDate.Month;
      Day := TmpDate.Day;
    end;
    { week 0 can begin in the last year }
    if HasJulian and (Julian <= 0) then
    begin
      Dec(Year);
      if IsLeapYear(Year) then
        Julian := Julian + 366
      else
        Julian := Julian + 365;
    end;
  end;

  { the day of the year from the date }
  if not HasJulian then
  begin
    Julian := DateOrdinal(DateCreate(Year, Month, Day));
    Julian := Julian - DateOrdinal(DateCreate(Year, 1, 1)) + 1;
  end
  { or the date from the day of the year }
  else
  begin
    TmpDate := DateFromOrdinal((Julian - 1) +
      DateOrdinal(DateCreate(Year, 1, 1)));
    Year := TmpDate.Year;
    Month := TmpDate.Month;
    Day := TmpDate.Day;
  end;
  { always filled in }
  if not HasWeekday then
    Weekday := DateWeekday(DateCreate(Year, Month, Day));
  { give the year back that Python shows }
  if LeapYearFix then
    Year := 1900;

  Result.Year := Year;
  Result.Month := Month;
  Result.Day := Day;
  Result.Hour := Hour;
  Result.Minute := Minute;
  Result.Second := Second;
  Result.Weekday := Weekday;
  Result.Julian := Julian;
  Result.HasGmtoff := HasGmtoff;
  Result.Gmtoff := Gmtoff;
  Result.Fraction := Fraction;
  Result.GmtoffFraction := GmtoffFraction;
end;

{ _strptime_datetime }
function DateTimeParse(const Input, Fmt: string): TDateTimeRec;
var
  P: TStrptimeResult;
  TotalUs: Int64;
begin
  P := StrptimeParse(Input, Fmt);
  Result.HasTz := P.HasGmtoff;
  Result.OffsetSeconds := 0;
  Result.OffsetMicroseconds := 0;
  { with a zone in the text }
  if P.HasGmtoff then
  begin
    TotalUs := Int64(P.Gmtoff) * 1000000 + P.GmtoffFraction;
    CheckTimezoneOffset(TotalUs);
    SetOffsetUs(Result, TotalUs);
  end;
  Result.Date := DateCreate(P.Year, P.Month, P.Day);
  Result.Time := TimeCreate(P.Hour, P.Minute, P.Second, P.Fraction);
end;

end.
