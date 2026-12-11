unit DateTimeX;

{ DateTimeX - Free Pascal port of Python's datetime module (core subset).

  Translated from CPython Lib/datetime.py semantics (3.12 branch, SHA
  40533a4): proleptic Gregorian date/time/timedelta arithmetic,
  ISO formats, and a strftime/strptime subset. See NOTICE.md for
  attribution and the change summary (PSF-2.0; full license text in
  LICENSE-PSF.txt).

  v0.1 scope / adaptations:
    - Naive and fixed-offset timezones only (TTimezone = offset in
      seconds); tzinfo subclasses/DST rules are out of scope.
    - strptime/strftime week codes %U/%W (Sunday/Monday week numbers)
      and ISO %V/%G/%u are supported, mirroring CPython _strptime
      resolution (including year-boundary week-0 quirks and the
      'must be used with' errors); %C formats but is a bad directive
      on parse, as in CPython. %Z consumption is lenient.
    - fromisoformat accepts the common ISO forms (basic YYYYMMDD,
      extended YYYY-MM-DD, 'T'/space separator, fractional seconds,
      Z and ±HH:MM[:SS] offsets); week/ordinal date forms raise
      'Invalid isoformat string' as in CPython 3.12.
    - Errors map to EDateTimeError with CPython 3.12 messages.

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

  TDateTimeRec = record
    Date: TDateRec;
    Time: TTimeRec;
    HasTz: Boolean;
    OffsetSeconds: Integer;
  end;

  { Normalised invariant: 0 <= Seconds < 86400, 0 <= Micros < 1000000,
    Days in [-999999999, 999999999] (sign carried by Days). }
  TTimedelta = record
    Days: Int64;
    Seconds: Int64;
    Microseconds: Int64;
  end;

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
function TimedeltaTotalSeconds(const A: TTimedelta): Double;
function TimedeltaCompare(const A, B: TTimedelta): Integer;
function TimedeltaToString(const A: TTimedelta): string;

{ ---- timezone ---- }
function TimezoneOffsetSeconds(OffsetSeconds: Integer): Integer;
function UtcOffset: Integer;

implementation

// ---- Calendar helpers ---------------------------------------------------------

const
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
  Y := Year - 1;
  Result := Y * 365 + Y div 4 - Y div 100 + Y div 400;
end;

procedure CheckDateYMD(Year, Month, Day: Integer);
var
  Dim: Integer;
begin
  if (Year < 1) or (Year > 9999) then
    raise EDateTimeError.Create(Format(
      'year must be in 1..9999, not %d', [Year]));
  if (Month < 1) or (Month > 12) then
    raise EDateTimeError.Create(Format(
      'month must be in 1..12, not %d', [Month]));
  Dim := DaysInMonth(Year, Month);
  if (Day < 1) or (Day > Dim) then
    raise EDateTimeError.Create(Format(
      'day %d must be in range 1..%d for month %d in year %d',
      [Day, Dim, Month, Year]));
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
  Result := DaysBeforeYear(D.Year) +
    DaysBeforeMonthC[D.Month - 1] +
    Ord(IsLeapYear(D.Year) and (D.Month > 2)) + D.Day;
end;

function DateFromOrdinal(N: Integer): TDateRec;
var
  Y, Rem: Integer;
begin
  if (N < 1) or (N > 3652059) then
    raise EDateTimeError.Create('ordinal must be in 1..3652059');
  Y := ((N - 1) div 146097) * 400 + 1;
  while DaysBeforeYear(Y + 1) < N do
    Inc(Y);
  while DaysBeforeYear(Y) >= N do
    Dec(Y);
  Rem := N - DaysBeforeYear(Y);
  Result.Year := Y;
  Result.Month := 1;
  Result.Day := Rem;
  while Result.Day > DaysInMonth(Y, Result.Month) do
  begin
    Dec(Result.Day, DaysInMonth(Y, Result.Month));
    Inc(Result.Month);
  end;
end;

function DateWeekday(const D: TDateRec): Integer;
begin
  Result := (DateOrdinal(D) - 1) mod 7;
end;

function DateIsoweekday(const D: TDateRec): Integer;
begin
  Result := DateWeekday(D) + 1;
end;

function DateDayOfYear(const D: TDateRec): Integer;
begin
  Result := DateOrdinal(D) - DaysBeforeYear(D.Year);
end;

function DateAddDays(const D: TDateRec; N: Int64): TDateRec;
var
  Ordinal: Int64;
begin
  Ordinal := Int64(DateOrdinal(D)) + N;
  if (Ordinal < 1) or (Ordinal > 3652059) then
    raise EDateTimeError.Create('result out of range');
  Result := DateFromOrdinal(Integer(Ordinal));
end;

function DateDiffDays(const A, B: TDateRec): Int64;
begin
  Result := Int64(DateOrdinal(A)) - DateOrdinal(B);
end;

function PadNum(V, Width: Integer): string;
begin
  Result := IntToStr(V);
  while Length(Result) < Width do
    Result := '0' + Result;
end;

function DateIsoFormat(const D: TDateRec): string;
begin
  Result := PadNum(D.Year, 4) + '-' + PadNum(D.Month, 2) + '-' +
    PadNum(D.Day, 2);
end;

// ---- Time -----------------------------------------------------------------------

procedure CheckTimeHMS(Hour, Minute, Second, Microsecond: Integer);
begin
  if (Hour < 0) or (Hour > 23) then
    raise EDateTimeError.Create(Format(
      'hour must be in 0..23, not %d', [Hour]));
  if (Minute < 0) or (Minute > 59) then
    raise EDateTimeError.Create(Format(
      'minute must be in 0..59, not %d', [Minute]));
  if (Second < 0) or (Second > 59) then
    raise EDateTimeError.Create(Format(
      'second must be in 0..59, not %d', [Second]));
  if (Microsecond < 0) or (Microsecond > 999999) then
    raise EDateTimeError.Create(Format(
      'microsecond must be in 0..999999, not %d', [Microsecond]));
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
  Result := A div B;
  if ((A mod B) <> 0) and ((A < 0) xor (B < 0)) then
    Dec(Result);
end;

function NormalizeTimedelta(Days, Seconds, Microseconds: Int64):
  TTimedelta;
var
  Carry: Int64;
begin
  Carry := FloorDivInt64(Microseconds, 1000000);
  Microseconds := Microseconds - Carry * 1000000;
  Seconds := Seconds + Carry;
  Carry := FloorDivInt64(Seconds, 86400);
  Seconds := Seconds - Carry * 86400;
  Days := Days + Carry;
  if (Days < -999999999) or (Days > 999999999) then
    raise EDateTimeError.Create(Format(
      'days=%d; must have magnitude <= 999999999', [Days]));
  Result.Days := Days;
  Result.Seconds := Seconds;
  Result.Microseconds := Microseconds;
end;

function TimedeltaMake(Days: Int64; Seconds: Int64;
  Microseconds: Int64): TTimedelta;
begin
  Result := NormalizeTimedelta(Days, Seconds, Microseconds);
end;

function TimedeltaAdd(const A, B: TTimedelta): TTimedelta;
begin
  Result := NormalizeTimedelta(A.Days + B.Days,
    A.Seconds + B.Seconds, A.Microseconds + B.Microseconds);
end;

function TimedeltaNeg(const A: TTimedelta): TTimedelta;
begin
  Result := NormalizeTimedelta(-A.Days, -A.Seconds, -A.Microseconds);
end;

function TimedeltaSub(const A, B: TTimedelta): TTimedelta;
begin
  Result := TimedeltaAdd(A, TimedeltaNeg(B));
end;

function TimedeltaAbs(const A: TTimedelta): TTimedelta;
begin
  if TimedeltaCompare(A, TimedeltaMake(0, 0, 0)) < 0 then
    Result := TimedeltaNeg(A)
  else
    Result := A;
end;

function TimedeltaCompare(const A, B: TTimedelta): Integer;
begin
  if A.Days <> B.Days then
  begin
    if A.Days < B.Days then
      Result := -1
    else
      Result := 1;
    Exit;
  end;
  if A.Seconds <> B.Seconds then
  begin
    if A.Seconds < B.Seconds then
      Result := -1
    else
      Result := 1;
    Exit;
  end;
  if A.Microseconds = B.Microseconds then
    Result := 0
  else if A.Microseconds < B.Microseconds then
    Result := -1
  else
    Result := 1;
end;

function TimedeltaTotalMicroseconds(const A: TTimedelta): Extended;
var
  Total: Extended;
begin
  Total := A.Days;
  Total := Total * 86400000000.0;
  Total := Total + A.Seconds * 1000000.0;
  Total := Total + A.Microseconds;
  Result := Total;
end;

function RoundHalfEvenExtended(X: Extended): Extended;
var
  T, Frac: Extended;
  Ti: Int64;
begin
  if X >= 0 then
  begin
    T := Trunc(X);
    Frac := X - T;
    if Frac > 0.5 then
      T := T + 1
    else if Frac = 0.5 then
    begin
      Ti := Trunc(T);
      if (Ti mod 2) <> 0 then
        T := T + 1;
    end;
    Result := T;
  end
  else
    Result := -RoundHalfEvenExtended(-X);
end;

function TimedeltaFromTotalMicroseconds(TotalUs: Extended): TTimedelta;
var
  DaysE, RemUs: Extended;
  Days, Secs, Micros: Int64;
begin
  if (TotalUs > 86400000000.0 * 1000000000.0) or
      (TotalUs < -86400000000.0 * 1000000000.0) then
    raise EDateTimeError.Create('timedelta overflow');
  DaysE := Trunc(TotalUs / 86400000000.0);
  RemUs := TotalUs - DaysE * 86400000000.0;
  if RemUs < 0 then
  begin
    DaysE := DaysE - 1;
    RemUs := RemUs + 86400000000.0;
  end;
  Days := Trunc(DaysE);
  Secs := Trunc(RemUs / 1000000.0);
  Micros := Trunc(RemUs - Secs * 1000000.0);
  Result := NormalizeTimedelta(Days, Secs, Micros);
end;

function TimedeltaMulInt(const A: TTimedelta; N: Int64): TTimedelta;
begin
  Result := TimedeltaFromTotalMicroseconds(
    TimedeltaTotalMicroseconds(A) * N);
end;

function TimedeltaMulFloat(const A: TTimedelta; F: Double): TTimedelta;
begin
  Result := TimedeltaFromTotalMicroseconds(
    RoundHalfEvenExtended(TimedeltaTotalMicroseconds(A) * F));
end;

function TimedeltaDivFloat(const A: TTimedelta; F: Double): TTimedelta;
begin
  if F = 0.0 then
    raise EDateTimeError.Create('division by zero');
  Result := TimedeltaFromTotalMicroseconds(
    RoundHalfEvenExtended(TimedeltaTotalMicroseconds(A) / F));
end;

function TimedeltaTotalSeconds(const A: TTimedelta): Double;
begin
  Result := Double(TimedeltaTotalMicroseconds(A) / 1000000.0);
end;

function TimedeltaToString(const A: TTimedelta): string;
var
  H, M, S: Int64;
  RemSec: Int64;
begin
  Result := '';
  if A.Days <> 0 then
  begin
    Result := Result + IntToStr(A.Days) + ' day';
    if (A.Days <> 1) and (A.Days <> -1) then
      Result := Result + 's';
    Result := Result + ', ';
  end;
  RemSec := A.Seconds;
  H := RemSec div 3600;
  RemSec := RemSec - H * 3600;
  M := RemSec div 60;
  S := RemSec - M * 60;
  Result := Result + PadNum(Integer(H), 1) + ':' + PadNum(Integer(M), 2) +
    ':' + PadNum(Integer(S), 2);
  if A.Microseconds <> 0 then
    Result := Result + '.' + PadNum(Integer(A.Microseconds), 6);
end;

// ---- Timezone -------------------------------------------------------------------

function TimezoneOffsetSeconds(OffsetSeconds: Integer): Integer;
begin
  if (OffsetSeconds <= -86400) or (OffsetSeconds >= 86400) then
    raise EDateTimeError.Create(
      'offset must be a timedelta strictly between -timedelta(hours=24) and timedelta(hours=24)');
  Result := OffsetSeconds;
end;

function UtcOffset: Integer;
begin
  Result := 0;
end;

function FormatOffset(OffsetSeconds: Integer; WithColon: Boolean;
  AlwaysShowSeconds: Boolean): string;
var
  Sign: Char;
  A, H, M, S: Integer;
begin
  if OffsetSeconds < 0 then
  begin
    Sign := '-';
    A := -OffsetSeconds;
  end
  else
  begin
    Sign := '+';
    A := OffsetSeconds;
  end;
  H := A div 3600;
  M := (A - H * 3600) div 60;
  S := A - H * 3600 - M * 60;
  if WithColon then
    Result := Sign + PadNum(H, 2) + ':' + PadNum(M, 2)
  else
    Result := Sign + PadNum(H, 2) + PadNum(M, 2);
  if AlwaysShowSeconds or (S <> 0) then
  begin
    if WithColon then
      Result := Result + ':' + PadNum(S, 2)
    else
      Result := Result + PadNum(S, 2);
  end;
end;

// ---- Datetime construction -----------------------------------------------------

function DateTimeCreate(Year, Month, Day, Hour, Minute,
  Second: Integer; Microsecond: Integer): TDateTimeRec;
begin
  Result.Date := DateCreate(Year, Month, Day);
  Result.Time := TimeCreate(Hour, Minute, Second, Microsecond);
  Result.HasTz := False;
  Result.OffsetSeconds := 0;
end;

function DateTimeWithOffset(Year, Month, Day, Hour, Minute, Second,
  Microsecond, OffsetSeconds: Integer): TDateTimeRec;
begin
  Result := DateTimeCreate(Year, Month, Day, Hour, Minute, Second,
    Microsecond);
  Result.HasTz := True;
  Result.OffsetSeconds := TimezoneOffsetSeconds(OffsetSeconds);
end;

function DateTimeIsoFormat(const DT: TDateTimeRec): string;
begin
  Result := DateIsoFormat(DT.Date) + 'T' + TimeIsoFormat(DT.Time);
  if DT.HasTz then
    Result := Result + FormatOffset(DT.OffsetSeconds, True, False);
end;

// ---- Datetime arithmetic ----------------------------------------------------------

procedure SplitDayMicroseconds(TotalUs: Int64;
  out DayCarry: Int64; out TimeUs: Int64);
begin
  DayCarry := FloorDivInt64(TotalUs, 86400000000);
  TimeUs := TotalUs - DayCarry * 86400000000;
end;

function DateTimeAddTimedelta(const DT: TDateTimeRec;
  const TD: TTimedelta): TDateTimeRec;
var
  TotalUs, DayCarry, TimeUs: Int64;
begin
  TotalUs := TimeToMicroseconds(DT.Time) + TD.Microseconds +
    TD.Seconds * 1000000;
  SplitDayMicroseconds(TotalUs, DayCarry, TimeUs);
  Result.Date := DateAddDays(DT.Date, TD.Days + DayCarry);
  Result.Time.Hour := Integer(TimeUs div 3600000000);
  TimeUs := TimeUs - Int64(Result.Time.Hour) * 3600000000;
  Result.Time.Minute := Integer(TimeUs div 60000000);
  TimeUs := TimeUs - Int64(Result.Time.Minute) * 60000000;
  Result.Time.Second := Integer(TimeUs div 1000000);
  Result.Time.Microsecond := Integer(TimeUs -
    Int64(Result.Time.Second) * 1000000);
  Result.HasTz := DT.HasTz;
  Result.OffsetSeconds := DT.OffsetSeconds;
end;

function DateTimeSubTimedelta(const DT: TDateTimeRec;
  const TD: TTimedelta): TDateTimeRec;
begin
  Result := DateTimeAddTimedelta(DT, TimedeltaNeg(TD));
end;

function DateTimeDiff(const A, B: TDateTimeRec): TTimedelta;
var
  DayDiff: Int64;
  UsDiff: Int64;
begin
  DayDiff := DateDiffDays(A.Date, B.Date);
  UsDiff := TimeToMicroseconds(A.Time) -
    TimeToMicroseconds(B.Time);
  Result := NormalizeTimedelta(DayDiff, 0, UsDiff);
end;

function DateTimeToUtc(const DT: TDateTimeRec): TDateTimeRec;
begin
  if not DT.HasTz then
  begin
    Result := DT;
    Exit;
  end;
  Result := DateTimeAddTimedelta(DT,
    TimedeltaMake(0, -DT.OffsetSeconds, 0));
  Result.HasTz := True;
  Result.OffsetSeconds := 0;
end;

// ---- ISO parsing ---------------------------------------------------------------------

function CountDigitsAt(const S: string; Pos: Integer;
  MaxCount: Integer): Integer;
begin
  Result := 0;
  while (Pos + Result <= Length(S)) and (Result < MaxCount) and
      (S[Pos + Result] >= '0') and (S[Pos + Result] <= '9') do
    Inc(Result);
end;

function ParseNDigits(const S: string; Pos: Integer;
  Count: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to Count - 1 do
    Result := Result * 10 + (Ord(S[Pos + I]) - Ord('0'));
end;

procedure BadIso(const S: string);
begin
  raise EDateTimeError.Create(
    Format('Invalid isoformat string: ''%s''', [S]));
end;

{ Parses [offset] at Pos (1-based), updates Pos. Returns offset seconds
  and HasTz. Forms: Z, ±HH:MM[:SS[.ffffff truncated]], ±HHMM[SS],
  ±HH. Fractional offset seconds are truncated as in CPython. }
procedure ParseIsoOffset(const S: string; var Pos: Integer;
  out OffsetSeconds: Integer; out HasTz: Boolean);
var
  Sign, H, M, Sec, L: Integer;
  C: Char;
begin
  HasTz := False;
  OffsetSeconds := 0;
  L := Length(S);
  if Pos > L then
    Exit;
  C := S[Pos];
  if (C = 'Z') or (C = 'z') then
  begin
    HasTz := True;
    Inc(Pos);
    Exit;
  end;
  if (C <> '+') and (C <> '-') then
    Exit;
  Sign := 1;
  if C = '-' then
    Sign := -1;
  Inc(Pos);
  if CountDigitsAt(S, Pos, 2) < 2 then
    BadIso(S);
  H := ParseNDigits(S, Pos, 2);
  Inc(Pos, 2);
  M := 0;
  Sec := 0;
  if (Pos <= L) and (S[Pos] = ':') then
  begin
    Inc(Pos);
    if CountDigitsAt(S, Pos, 2) < 2 then
      BadIso(S);
    M := ParseNDigits(S, Pos, 2);
    Inc(Pos, 2);
    if (Pos <= L) and (S[Pos] = ':') then
    begin
      Inc(Pos);
      if CountDigitsAt(S, Pos, 2) < 2 then
        BadIso(S);
      Sec := ParseNDigits(S, Pos, 2);
      Inc(Pos, 2);
      if (Pos <= L) and (S[Pos] = '.') then
      begin
        Inc(Pos);
        while (Pos <= L) and (S[Pos] >= '0') and (S[Pos] <= '9') do
          Inc(Pos);
      end;
    end;
  end
  else if CountDigitsAt(S, Pos, 2) = 2 then
  begin
    M := ParseNDigits(S, Pos, 2);
    Inc(Pos, 2);
    if CountDigitsAt(S, Pos, 2) = 2 then
    begin
      Sec := ParseNDigits(S, Pos, 2);
      Inc(Pos, 2);
    end;
  end;
  OffsetSeconds := Sign * (H * 3600 + M * 60 + Sec);
  if (H > 23) or (M > 59) or (Sec > 59) then
    BadIso(S);
  HasTz := True;
end;

procedure ParseIsoDatePart(const S: string; var Pos: Integer;
  out Y, M, D: Integer);
var
  L: Integer;
begin
  L := Length(S);
  if CountDigitsAt(S, Pos, 4) < 4 then
    BadIso(S);
  Y := ParseNDigits(S, Pos, 4);
  Inc(Pos, 4);
  if (Pos <= L) and (S[Pos] = '-') then
  begin
    Inc(Pos);
    if CountDigitsAt(S, Pos, 2) < 2 then
      BadIso(S);
    M := ParseNDigits(S, Pos, 2);
    Inc(Pos, 2);
    if (Pos > L) or (S[Pos] <> '-') then
      BadIso(S);
    Inc(Pos);
    if CountDigitsAt(S, Pos, 2) < 2 then
      BadIso(S);
    D := ParseNDigits(S, Pos, 2);
    Inc(Pos, 2);
  end
  else
  begin
    if CountDigitsAt(S, Pos, 4) < 4 then
      BadIso(S);
    M := ParseNDigits(S, Pos, 2);
    D := ParseNDigits(S, Pos + 2, 2);
    Inc(Pos, 4);
  end;
end;

function DateFromIsoFormat(const S: string): TDateRec;
var
  Pos, Y, M, D: Integer;
begin
  Pos := 1;
  ParseIsoDatePart(S, Pos, Y, M, D);
  if Pos <= Length(S) then
    BadIso(S);
  Result := DateCreate(Y, M, D);
end;

function DateTimeFromIsoFormat(const S: string): TDateTimeRec;
var
  Pos, Y, M, D, HH, MM, SS, US: Integer;
  HasTz: Boolean;
  Offset: Integer;
  Sep: Char;
  FracDigits: Integer;
begin
  Pos := 1;
  ParseIsoDatePart(S, Pos, Y, M, D);
  Result.Date := DateCreate(Y, M, D);
  Result.HasTz := False;
  Result.OffsetSeconds := 0;
  Result.Time := TimeCreate(0, 0, 0, 0);
  if Pos > Length(S) then
    Exit;
  Sep := S[Pos];
  if (Sep = 'T') or (Sep = 't') or (Sep = ' ') then
    Inc(Pos)
  else
    BadIso(S);
  if CountDigitsAt(S, Pos, 2) < 2 then
    BadIso(S);
  HH := ParseNDigits(S, Pos, 2);
  Inc(Pos, 2);
  MM := 0;
  SS := 0;
  US := 0;
  if (Pos <= Length(S)) and (S[Pos] = ':') then
  begin
    Inc(Pos);
    if CountDigitsAt(S, Pos, 2) < 2 then
      BadIso(S);
    MM := ParseNDigits(S, Pos, 2);
    Inc(Pos, 2);
    if (Pos <= Length(S)) and (S[Pos] = ':') then
    begin
      Inc(Pos);
      if CountDigitsAt(S, Pos, 2) < 2 then
        BadIso(S);
      SS := ParseNDigits(S, Pos, 2);
      Inc(Pos, 2);
    end;
  end;
  if (Pos <= Length(S)) and (S[Pos] = '.') then
  begin
    Inc(Pos);
    FracDigits := CountDigitsAt(S, Pos, 6);
    if FracDigits = 0 then
      BadIso(S);
    US := ParseNDigits(S, Pos, FracDigits);
    Inc(Pos, FracDigits);
    while FracDigits < 6 do
    begin
      US := US * 10;
      Inc(FracDigits);
    end;
    while (Pos <= Length(S)) and (S[Pos] >= '0') and
        (S[Pos] <= '9') do
      Inc(Pos);
  end;
  ParseIsoOffset(S, Pos, Offset, HasTz);
  if Pos <= Length(S) then
    BadIso(S);
  Result.Time := TimeCreate(HH, MM, SS, US);
  Result.HasTz := HasTz;
  Result.OffsetSeconds := Offset;
end;

// ---- strftime ------------------------------------------------------------------------

function WeekNumberU(const D: TDateRec): Integer;
var
  Jan1: TDateRec;
  Jan1WdaySun0: Integer;
  FirstSundayOffset: Integer;
  Yday0: Integer;
begin
  Jan1 := DateCreate(D.Year, 1, 1);
  Jan1WdaySun0 := (DateWeekday(Jan1) + 1) mod 7;
  FirstSundayOffset := (7 - Jan1WdaySun0) mod 7;
  Yday0 := DateDayOfYear(D) - 1;
  if Yday0 < FirstSundayOffset then
    Result := 0
  else
    Result := 1 + (Yday0 - FirstSundayOffset) div 7;
end;

function WeekNumberW(const D: TDateRec): Integer;
var
  Jan1: TDateRec;
  FirstMondayOffset: Integer;
  Yday0: Integer;
begin
  Jan1 := DateCreate(D.Year, 1, 1);
  FirstMondayOffset := (7 - DateWeekday(Jan1)) mod 7;
  Yday0 := DateDayOfYear(D) - 1;
  if Yday0 < FirstMondayOffset then
    Result := 0
  else
    Result := 1 + (Yday0 - FirstMondayOffset) div 7;
end;

procedure IsoCalendarInfo(const D: TDateRec;
  out IsoYear, IsoWeek: Integer);
var
  OrdinalD, ThursdayOrd, Jan4Ord, Week1MondayOrd: Integer;
  Jan4: TDateRec;
begin
  OrdinalD := DateOrdinal(D);
  ThursdayOrd := OrdinalD - DateWeekday(D) + 3;
  IsoYear := DateFromOrdinal(ThursdayOrd).Year;
  Jan4 := DateCreate(IsoYear, 1, 4);
  Jan4Ord := DateOrdinal(Jan4);
  Week1MondayOrd := Jan4Ord - DateWeekday(Jan4);
  IsoWeek := (OrdinalD - Week1MondayOrd) div 7 + 1;
end;

function TzNameFor(const DT: TDateTimeRec): string;
begin
  if not DT.HasTz then
  begin
    Result := '';
    Exit;
  end;
  if DT.OffsetSeconds = 0 then
    Result := 'UTC'
  else
    Result := 'UTC' + FormatOffset(DT.OffsetSeconds, True, False);
end;

function FormatWithCodes(const DT: TDateTimeRec;
  const Fmt: string): string;
var
  I, WD, H12, IsoY, IsoWk: Integer;
  Code: Char;
begin
  Result := '';
  I := 1;
  WD := DateWeekday(DT.Date);
  IsoCalendarInfo(DT.Date, IsoY, IsoWk);
  while I <= Length(Fmt) do
  begin
    if Fmt[I] <> '%' then
    begin
      Result := Result + Fmt[I];
      Inc(I);
      Continue;
    end;
    Inc(I);
    if I > Length(Fmt) then
    begin
      Result := Result + '%';
      Break;
    end;
    Code := Fmt[I];
    Inc(I);
    case Code of
      '%': Result := Result + '%';
      'Y': Result := Result + PadNum(DT.Date.Year, 4);
      'y': Result := Result + PadNum(DT.Date.Year mod 100, 2);
      'm': Result := Result + PadNum(DT.Date.Month, 2);
      'd': Result := Result + PadNum(DT.Date.Day, 2);
      'e': Result := Result + PadNum(DT.Date.Day, 2);
      'H': Result := Result + PadNum(DT.Time.Hour, 2);
      'I':
        begin
          H12 := DT.Time.Hour mod 12;
          if H12 = 0 then
            H12 := 12;
          Result := Result + PadNum(H12, 2);
        end;
      'M': Result := Result + PadNum(DT.Time.Minute, 2);
      'S': Result := Result + PadNum(DT.Time.Second, 2);
      'f': Result := Result + PadNum(DT.Time.Microsecond, 6);
      'j': Result := Result + PadNum(DateDayOfYear(DT.Date), 3);
      'p':
        if DT.Time.Hour < 12 then
          Result := Result + 'AM'
        else
          Result := Result + 'PM';
      'A': Result := Result + WeekdayNamesLong[WD];
      'a': Result := Result + WeekdayNamesShort[WD];
      'B': Result := Result + MonthNamesLong[DT.Date.Month];
      'b', 'h': Result := Result + MonthNamesShort[DT.Date.Month];
      'w': Result := Result + IntToStr((WD + 1) mod 7);
      'U': Result := Result + PadNum(WeekNumberU(DT.Date), 2);
      'W': Result := Result + PadNum(WeekNumberW(DT.Date), 2);
      'V': Result := Result + PadNum(IsoWk, 2);
      'G': Result := Result + PadNum(IsoY, 4);
      'u': Result := Result + IntToStr(DateIsoweekday(DT.Date));
      'C': Result := Result + PadNum(DT.Date.Year div 100, 2);
      'z':
        if DT.HasTz then
          Result := Result + FormatOffset(DT.OffsetSeconds, False, False);
      'Z': Result := Result + TzNameFor(DT);
      else
        Result := Result + '%' + Code;
    end;
  end;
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
  Result := FormatWithCodes(DT, Fmt);
end;

// ---- strptime --------------------------------------------------------------------------

function MatchNameAt(const S: string; Pos: Integer;
  const Names: array of string; out Index: Integer;
  out MatchedLen: Integer): Boolean;
var
  I, L: Integer;
  Part: string;
begin
  Result := False;
  Index := -1;
  MatchedLen := 0;
  for I := 0 to High(Names) do
  begin
    L := Length(Names[I]);
    if Pos + L - 1 <= Length(S) then
    begin
      Part := Copy(S, Pos, L);
      if UpperCase(Part) = UpperCase(Names[I]) then
      begin
        Index := I;
        MatchedLen := L;
        Result := True;
        Exit;
      end;
    end;
  end;
end;

function DateTimeParse(const Input, Fmt: string): TDateTimeRec;
var
  Pos, FPos: Integer;
  Year, Month, Day, Hour, Minute, Second, Micro: Integer;
  YDay, PmFlag, Hour12: Integer;
  WeekdayMon, WeekOfYear, IsoYear, IsoWeek: Integer;
  WeekStartsMon, HasWeek, HasYearDir: Boolean;
  CalcFirstWd, CalcDOW, CalcJulian, TmpOrd, TmpWeeks: Integer;
  TmpDate: TDateRec;
  HasTz: Boolean;
  Offset: Integer;
  Code: Char;
  N, Idx, MLen: Integer;

  procedure Mismatch;
  begin
    raise EDateTimeError.Create(Format(
      'time data ''%s'' does not match format ''%s''', [Input, Fmt]));
  end;

  function ReadDigits(MaxCount: Integer; MinCount: Integer): Integer;
  var
    Cnt: Integer;
  begin
    Cnt := CountDigitsAt(Input, Pos, MaxCount);
    if Cnt < MinCount then
      Mismatch;
    Result := ParseNDigits(Input, Pos, Cnt);
    Inc(Pos, Cnt);
  end;

begin
  Year := 1900;
  Month := 1;
  Day := 1;
  Hour := 0;
  Minute := 0;
  Second := 0;
  Micro := 0;
  YDay := 0;
  PmFlag := -1;
  Hour12 := -1;
  WeekdayMon := -1;
  WeekOfYear := -1;
  IsoYear := -1;
  IsoWeek := -1;
  WeekStartsMon := False;
  HasWeek := False;
  HasYearDir := False;
  Pos := 1;
  FPos := 1;
  HasTz := False;
  Offset := 0;
  while FPos <= Length(Fmt) do
  begin
    if Fmt[FPos] <> '%' then
    begin
      if Fmt[FPos] = ' ' then
      begin
        while (Pos <= Length(Input)) and (Input[Pos] = ' ') do
          Inc(Pos);
        Inc(FPos);
        Continue;
      end;
      if (Pos > Length(Input)) or (Input[Pos] <> Fmt[FPos]) then
        Mismatch;
      Inc(Pos);
      Inc(FPos);
      Continue;
    end;
    Inc(FPos);
    if FPos > Length(Fmt) then
      Mismatch;
    Code := Fmt[FPos];
    Inc(FPos);
    case Code of
      '%':
        begin
          if (Pos > Length(Input)) or (Input[Pos] <> '%') then
            Mismatch;
          Inc(Pos);
        end;
      'Y':
        begin
          Year := ReadDigits(4, 1);
          HasYearDir := True;
        end;
      'y':
        begin
          N := ReadDigits(2, 2);
          if N >= 69 then
            Year := 1900 + N
          else
            Year := 2000 + N;
          HasYearDir := True;
        end;
      'm': Month := ReadDigits(2, 1);
      'd', 'e':
        begin
          while (Pos <= Length(Input)) and (Input[Pos] = ' ') do
            Inc(Pos);
          Day := ReadDigits(2, 1);
        end;
      'H': Hour := ReadDigits(2, 1);
      'I': Hour12 := ReadDigits(2, 1);
      'M': Minute := ReadDigits(2, 1);
      'S': Second := ReadDigits(2, 1);
      'f':
        begin
          N := CountDigitsAt(Input, Pos, 6);
          if N = 0 then
            Mismatch;
          Micro := ParseNDigits(Input, Pos, N);
          Inc(Pos, N);
          while N < 6 do
          begin
            Micro := Micro * 10;
            Inc(N);
          end;
        end;
      'j': YDay := ReadDigits(3, 1);
      'p':
        begin
          if (Pos + 1 <= Length(Input)) and
              (UpperCase(Copy(Input, Pos, 2)) = 'AM') then
          begin
            PmFlag := 0;
            Inc(Pos, 2);
          end
          else if (Pos + 1 <= Length(Input)) and
              (UpperCase(Copy(Input, Pos, 2)) = 'PM') then
          begin
            PmFlag := 1;
            Inc(Pos, 2);
          end
          else
            Mismatch;
        end;
      'A', 'a':
        begin
          if MatchNameAt(Input, Pos, WeekdayNamesLong, Idx, MLen) or
              MatchNameAt(Input, Pos, WeekdayNamesShort, Idx, MLen) then
          begin
            WeekdayMon := Idx;
            Inc(Pos, MLen);
          end
          else
            Mismatch;
        end;
      'B', 'b', 'h':
        begin
          if MatchNameAt(Input, Pos, MonthNamesLong, Idx, MLen) then
          begin
            Month := Idx + 1;
            Inc(Pos, MLen);
          end
          else if MatchNameAt(Input, Pos, MonthNamesShort, Idx, MLen) then
          begin
            Month := Idx + 1;
            Inc(Pos, MLen);
          end
          else
            Mismatch;
        end;
      'w':
        begin
          N := ReadDigits(1, 1);
          if N > 6 then
            Mismatch;
          if N = 0 then
            WeekdayMon := 6
          else
            WeekdayMon := N - 1;
        end;
      'u':
        begin
          N := ReadDigits(1, 1);
          if (N < 1) or (N > 7) then
            Mismatch;
          WeekdayMon := N - 1;
        end;
      'U':
        begin
          N := ReadDigits(2, 1);
          if N > 53 then
            Mismatch;
          WeekOfYear := N;
          HasWeek := True;
          WeekStartsMon := False;
        end;
      'W':
        begin
          N := ReadDigits(2, 1);
          if N > 53 then
            Mismatch;
          WeekOfYear := N;
          HasWeek := True;
          WeekStartsMon := True;
        end;
      'V': IsoWeek := ReadDigits(2, 1);
      'G': IsoYear := ReadDigits(4, 1);
      'z':
        begin
          if (Pos <= Length(Input)) and
              ((Input[Pos] = 'Z') or (Input[Pos] = 'z')) then
          begin
            HasTz := True;
            Offset := 0;
            Inc(Pos);
          end
          else
          begin
            ParseIsoOffset(Input, Pos, Offset, HasTz);
            if not HasTz then
              Mismatch;
          end;
        end;
      'Z':
        begin
          while (Pos <= Length(Input)) and
              (((Input[Pos] >= 'A') and (Input[Pos] <= 'Z')) or
              ((Input[Pos] >= 'a') and (Input[Pos] <= 'z'))) do
            Inc(Pos);
        end;
      'C':
        raise EDateTimeError.Create(Format(
          '''%s'' is a bad directive in format ''%s''', [Code, Fmt]));
      else
        Mismatch;
    end;
  end;
  if Pos <= Length(Input) then
    raise EDateTimeError.Create(Format(
      'unconverted data remains: %s',
      [Copy(Input, Pos, Length(Input))]));
  if Hour12 >= 0 then
  begin
    Hour := Hour12 mod 12;
    if PmFlag = 1 then
      Hour := Hour + 12;
  end;
  if YDay > 0 then
  begin
    Result.Date := DateFromOrdinal(
      DaysBeforeYear(Year) + YDay);
    Month := Result.Date.Month;
    Day := Result.Date.Day;
  end;
  { ISO week resolution (mirrors _strptime.py): %G requires %V and a
    weekday directive; %j is incompatible with %G. }
  if IsoYear >= 0 then
  begin
    if YDay > 0 then
      raise EDateTimeError.Create(
        'Day of the year directive ''%j'' is not compatible with ' +
        'ISO year directive ''%G''. Use ''%Y'' instead.');
    if (IsoWeek < 0) or (WeekdayMon < 0) then
      raise EDateTimeError.Create(
        'ISO year directive ''%G'' must be used with the ISO week ' +
        'directive ''%V'' and a weekday directive ' +
        '(''%A'', ''%a'', ''%w'', or ''%u'').');
    { weeks in ISO year: 53 iff Jan 1 is Thursday, or Wednesday in a
      leap year (Mon=0 weekday numbering) }
    TmpOrd := DateWeekday(DateCreate(IsoYear, 1, 1));
    TmpWeeks := 52;
    if (TmpOrd = 3) or ((TmpOrd = 2) and IsLeapYear(IsoYear)) then
      TmpWeeks := 53;
    if (IsoWeek < 1) or (IsoWeek > TmpWeeks) then
      raise EDateTimeError.CreateFmt('Invalid week: %d', [IsoWeek]);
    TmpDate := DateCreate(IsoYear, 1, 4);
    TmpOrd := DateOrdinal(TmpDate) - DateWeekday(TmpDate);
    TmpDate := DateFromOrdinal(
      TmpOrd + (IsoWeek - 1) * 7 + WeekdayMon);
    Year := TmpDate.Year;
    Month := TmpDate.Month;
    Day := TmpDate.Day;
  end
  else if IsoWeek >= 0 then
  begin
    if (not HasYearDir) or (WeekdayMon < 0) then
      raise EDateTimeError.Create(
        'ISO week directive ''%V'' must be used with the ISO year ' +
        'directive ''%G'' and a weekday directive ' +
        '(''%A'', ''%a'', ''%w'', or ''%u'').');
    raise EDateTimeError.Create(
      'ISO week directive ''%V'' is incompatible with the year ' +
      'directive ''%Y''. Use the ISO year ''%G'' instead.');
  end;
  { %U/%W resolution (mirrors _calc_julian_from_U_or_W); %j wins over
    week numbers, and a week number without a weekday is ignored. }
  if (IsoYear < 0) and (YDay = 0) and HasWeek and
      (WeekdayMon >= 0) then
  begin
    CalcFirstWd := DateWeekday(DateCreate(Year, 1, 1));
    CalcDOW := WeekdayMon;
    if not WeekStartsMon then
    begin
      CalcFirstWd := (CalcFirstWd + 1) mod 7;
      CalcDOW := (CalcDOW + 1) mod 7;
    end;
    if WeekOfYear = 0 then
      CalcJulian := 1 + CalcDOW - CalcFirstWd
    else
      CalcJulian := 1 + ((7 - CalcFirstWd) mod 7) +
        7 * (WeekOfYear - 1) + CalcDOW;
    if CalcJulian <= 0 then
    begin
      Dec(Year);
      if IsLeapYear(Year) then
        CalcJulian := CalcJulian + 366
      else
        CalcJulian := CalcJulian + 365;
    end;
    TmpDate := DateFromOrdinal(DaysBeforeYear(Year) + CalcJulian);
    Year := TmpDate.Year;
    Month := TmpDate.Month;
    Day := TmpDate.Day;
  end;
  Result.Date := DateCreate(Year, Month, Day);
  Result.Time := TimeCreate(Hour, Minute, Second, Micro);
  Result.HasTz := HasTz;
  Result.OffsetSeconds := Offset;
end;

end.
