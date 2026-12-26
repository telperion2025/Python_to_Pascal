unit DateTimeLocal;

{ DateTimeLocal - Free Pascal port of the local-time part of Python's
  datetime module.

  Translated from CPython 3.12.13 Modules/_datetimemodule.c: local(),
  local_to_seconds(), datetime_from_timet_and_us() with localtime,
  local_timezone_from_timestamp(), local_timezone_from_local(),
  datetime.astimezone(), datetime.timestamp() of a naive datetime,
  date.fromtimestamp() and datetime.now(). See NOTICE.md for attribution
  and the change summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  DateTimeX holds the part of datetime that is only arithmetic. What this
  unit adds needs the rules of the host's time zone, which come from the C
  library through the TimeX unit, as in CPython. A program that uses this
  unit gets with it:
    - a clock with microseconds behind DateTimeX's now(), utcnow() and
      today() (it is set only where no DateTimeClockHook is there yet);
    - strftime's %s.

  Adaptations:
    - fold is a parameter, or an out parameter, beside the datetime:
      TDateTimeRec has no field for it.
    - A time zone is an offset in seconds and, for the local zone, a name.
      isoformat() and the arithmetic of DateTimeX use the offset;
      DateTimeX's %Z shows the name of a fixed offset ('UTC+01:00'), so use
      the ZoneName of AsLocalTimezone where Python would show 'CET'.
    - Errors of the C library are the exceptions of PyErrors that TimeX
      raises; a year out of range is an EDateTimeError.
  Down-port seams:
    - default parameter values -> explicit overloads
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, DateTimeX;

{ dt.timestamp() of a naive datetime, taken as local time; an aware one is
  given to DateTimeX.DateTimeTimestamp. }
function LocalTimestamp(const DT: TDateTimeRec; Fold: Integer = 0): Double;

{ datetime.fromtimestamp(Timestamp): naive local time }
function FromLocalTimestamp(Timestamp: Double): TDateTimeRec; overload;
function FromLocalTimestamp(Timestamp: Double;
  out Fold: Integer): TDateTimeRec; overload;
{ date.fromtimestamp(Timestamp) }
function DateFromLocalTimestamp(Timestamp: Double): TDateRec;

{ The offset and the name of the host's time zone at the local time DT:
  what dt.astimezone().tzinfo is }
procedure LocalTimezoneOf(const DT: TDateTimeRec; Fold: Integer;
  out OffsetSeconds: Integer; out ZoneName: string);

{ dt.astimezone(timezone(timedelta(seconds=OffsetSeconds))); a naive DT is
  local time }
function AsTimezone(const DT: TDateTimeRec; OffsetSeconds: Integer;
  Fold: Integer = 0): TDateTimeRec;
{ dt.astimezone(): the same moment in the host's time zone }
function AsLocalTimezone(const DT: TDateTimeRec;
  Fold: Integer = 0): TDateTimeRec; overload;
function AsLocalTimezone(const DT: TDateTimeRec; Fold: Integer;
  out ZoneName: string): TDateTimeRec; overload;

implementation

uses
  TimeX;

const
  { date(1970,1,1).toordinal() * 24 * 60 * 60 }
  EPOCH = Int64(719163) * 24 * 60 * 60;
  { As of version 2015f max fold in IANA database is 23 hours at
    1969-09-30 13:00:00 in Kwajalein. }
  MAX_FOLD_SECONDS = 24 * 3600;

function UtcToSeconds(Year, Month, Day, Hour, Minute,
  Second: Integer): Int64;
var
  D: TDateRec;
begin
  { ymd_to_ord() doesn't support year <= 0 }
  if (Year < 1) or (Year > 9999) then
    { DOWNPORT: raise -> error code }
    raise EDateTimeError.CreateFmt('year %d is out of range', [Year]);
  D.Year := Year;
  D.Month := Month;
  D.Day := Day;
  { the date as days, then down to seconds }
  Result := ((Int64(DateTimeX.DateOrdinal(D)) * 24 + Hour) * 60 + Minute) *
    60 + Second;
end;

function Local(U: Int64): Int64;
var
  T: TStructTime;
begin
  { a time read as if it was UTC, turned into the clock on the wall }
  T := TimeX.LocalTime(U - EPOCH);
  Result := UtcToSeconds(T.TmYear, T.TmMon, T.TmMday, T.TmHour, T.TmMin,
    T.TmSec);
end;

function LocalToSeconds(const DT: TDateTimeRec; Fold: Integer): Int64;
var
  T, A, B, U1, U2, T1, T2: Int64;
begin
  T := UtcToSeconds(DT.Date.Year, DT.Date.Month, DT.Date.Day, DT.Time.Hour,
    DT.Time.Minute, DT.Time.Second);
  { Our goal is to solve t = local(u) for u. }
  { the offset at a time close to the wanted one }
  A := Local(T) - T;
  U1 := T - A;
  T1 := Local(U1);
  if T1 = T then
  begin
    { We found one solution, but it may not be the one we need. Look for an
      earlier solution (if `fold` is 0), or a later one (if `fold` is 1). }
    if Fold <> 0 then
      U2 := U1 + MAX_FOLD_SECONDS
    else
      U2 := U1 - MAX_FOLD_SECONDS;
    { the offset on the other side of a possible change }
    B := Local(U2) - U2;
    { no change of the clocks near here, so this is the only answer }
    if A = B then
      Exit(U1);
  end
  else
    B := T1 - U1;
  { try the other offset as well }
  U2 := T - B;
  T2 := Local(U2);
  { the wall clock agrees, so this is the one }
  if T2 = T then
    Exit(U2);
  if T1 = T then
    Exit(U1);
  { We have found both offsets a and b, but neither t - a nor t - b is a
    solution. This means t is in the gap. }
  { the time was skipped, so take one side of the gap as fold says }
  if (Fold <> 0) = (U1 < U2) then
    Result := U1
  else
    Result := U2;
end;

function LocalTimestamp(const DT: TDateTimeRec; Fold: Integer): Double;
begin
  if DT.HasTz then
    { with an offset of its own the local time does not matter }
    Exit(DateTimeX.DateTimeTimestamp(DT));
  Result := (LocalToSeconds(DT, Fold) - EPOCH) + DT.Time.Microsecond / 1e6;
end;

{ datetime_from_timet_and_us, with f = _PyTime_localtime }
function FromTimetAndUs(Timet: Int64; Us: Integer;
  out Fold: Integer): TDateTimeRec;
var
  T: TStructTime;
  Second: Integer;
  ResultSeconds, ProbeSeconds, Transition: Int64;
begin
  Fold := 0;
  T := TimeX.LocalTime(Timet);
  { The platform localtime may insert leap seconds. We don't care about
    them. }
  Second := T.TmSec;
  if Second > 59 then
    Second := 59;
{$IFDEF WINDOWS}
  { localtime_s does not take negative timestamps, and there was no fold
    in the first day }
  if Timet - MAX_FOLD_SECONDS > 0 then
{$ENDIF}
  begin
    ResultSeconds := UtcToSeconds(T.TmYear, T.TmMon, T.TmMday, T.TmHour,
      T.TmMin, Second);
    { Probe max_fold_seconds to detect a fold. }
    { the wall clock one day before }
    ProbeSeconds := Local(EPOCH + Timet - MAX_FOLD_SECONDS);
    { below 0 the clock was set back within that day }
    Transition := ResultSeconds - ProbeSeconds - MAX_FOLD_SECONDS;
    if Transition < 0 then
    begin
      ProbeSeconds := Local(EPOCH + Timet + Transition);
      { the same wall clock came before, so this is the second time }
      if ProbeSeconds = ResultSeconds then
        Fold := 1;
    end;
  end;
  Result := DateTimeX.DateTimeCreate(T.TmYear, T.TmMon, T.TmMday, T.TmHour,
    T.TmMin, Second, Us);
end;

function SecondsOf(const DT: TDateTimeRec): Int64;
begin
  Result := UtcToSeconds(DT.Date.Year, DT.Date.Month, DT.Date.Day,
    DT.Time.Hour, DT.Time.Minute, DT.Time.Second) - EPOCH;
end;

function FromLocalTimestamp(Timestamp: Double;
  out Fold: Integer): TDateTimeRec;
var
  Utc: TDateTimeRec;
begin
  { the rounding to seconds and microseconds is utcfromtimestamp's }
  Utc := DateTimeX.DateTimeUtcFromTimestamp(Timestamp);
  Result := FromTimetAndUs(SecondsOf(Utc), Utc.Time.Microsecond, Fold);
end;

function FromLocalTimestamp(Timestamp: Double): TDateTimeRec;
var
  Fold: Integer;
begin
  Result := FromLocalTimestamp(Timestamp, Fold);
end;

{ date_fromtimestamp: _PyTime_ObjectToTime_t with ROUND_FLOOR }
function DateFromLocalTimestamp(Timestamp: Double): TDateRec;
var
  T: TStructTime;
begin
  T := TimeX.LocalTime(Timestamp);
  Result := DateTimeX.DateCreate(T.TmYear, T.TmMon, T.TmMday);
end;

{ local_timezone_from_timestamp }
procedure ZoneAt(Timet: Int64; out OffsetSeconds: Integer;
  out ZoneName: string);
var
  T: TStructTime;
begin
  T := TimeX.LocalTime(Timet);
  OffsetSeconds := Integer(T.TmGmtoff);
  ZoneName := T.TmZone;
end;

{ local_timezone_from_local }
procedure LocalTimezoneOf(const DT: TDateTimeRec; Fold: Integer;
  out OffsetSeconds: Integer; out ZoneName: string);
var
  Seconds, Seconds2: Int64;
begin
  Seconds := LocalToSeconds(DT, Fold);
  { the same with the other fold }
  Seconds2 := LocalToSeconds(DT, Ord(Fold = 0));
  { Detect gap }
  if (Seconds2 <> Seconds) and ((Seconds2 > Seconds) = (Fold <> 0)) then
    Seconds := Seconds2;
  ZoneAt(Seconds - EPOCH, OffsetSeconds, ZoneName);
end;

{ self - offset, as UTC }
function ToUtc(const DT: TDateTimeRec; Fold: Integer): TDateTimeRec;
var
  Aware: TDateTimeRec;
  ZoneName: string;
begin
  Aware := DT;
  if not DT.HasTz then
  begin
    { a time without a zone counts as local time }
    LocalTimezoneOf(DT, Fold, Aware.OffsetSeconds, ZoneName);
    Aware.OffsetMicroseconds := 0;
    Aware.HasTz := True;
  end;
  Result := DateTimeX.DateTimeToUtc(Aware);
end;

{ timezone.fromutc }
function FromUtc(const Utc: TDateTimeRec;
  OffsetSeconds: Integer): TDateTimeRec;
begin
  Result := DateTimeX.DateTimeAddTimedelta(Utc,
    DateTimeX.TimedeltaMake(0, OffsetSeconds, 0));
  Result.HasTz := True;
  Result.OffsetSeconds := OffsetSeconds;
  Result.OffsetMicroseconds := 0;
end;

function AsTimezone(const DT: TDateTimeRec; OffsetSeconds: Integer;
  Fold: Integer): TDateTimeRec;
begin
  { checks the range }
  DateTimeX.TimezoneOffsetSeconds(OffsetSeconds);
  Result := FromUtc(ToUtc(DT, Fold), OffsetSeconds);
end;

function AsLocalTimezone(const DT: TDateTimeRec; Fold: Integer;
  out ZoneName: string): TDateTimeRec;
var
  Utc: TDateTimeRec;
  OffsetSeconds: Integer;
begin
  Utc := ToUtc(DT, Fold);
  { local_timezone }
  ZoneAt(SecondsOf(Utc), OffsetSeconds, ZoneName);
  Result := FromUtc(Utc, OffsetSeconds);
end;

function AsLocalTimezone(const DT: TDateTimeRec;
  Fold: Integer): TDateTimeRec;
var
  ZoneName: string;
begin
  Result := AsLocalTimezone(DT, Fold, ZoneName);
end;

{ ---- what DateTimeX takes from here ---- }

{ time.time() and the offset of the local time at that moment }
procedure Clock(out UtcMicroseconds: Int64; out LocalOffsetSeconds: Integer);
var
  ZoneName: string;
begin
  { from nanoseconds to microseconds }
  UtcMicroseconds := TimeX.PyTimeNs div 1000;
  ZoneAt(UtcMicroseconds div 1000000, LocalOffsetSeconds, ZoneName);
end;

{ %s: mktime() of the timetuple, whose tm_isdst is -1 }
function SecondsForStrftime(const DT: TDateTimeRec): Int64;
var
  T: TStructTime;
begin
  T := TimeX.StructTime([DT.Date.Year, DT.Date.Month, DT.Date.Day,
    DT.Time.Hour, DT.Time.Minute, DT.Time.Second,
    DateTimeX.DateWeekday(DT.Date), DateTimeX.DateDayOfYear(DT.Date), -1]);
  Result := Trunc(TimeX.MkTime(T));
end;

initialization
  { another unit may have set a clock of its own }
  if not Assigned(DateTimeX.DateTimeClockHook) then
    DateTimeX.DateTimeClockHook := @Clock;
  DateTimeX.DateTimeLocalSecondsHook := @SecondsForStrftime;

end.
