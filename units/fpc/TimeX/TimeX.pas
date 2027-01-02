unit TimeX;

{ TimeX - Free Pascal port of Python's time module.

  Translated from CPython Modules/timemodule.c, with the clocks of
  Python/pytime.c and _strptime_time of Lib/_strptime.py (v3.12.13), per
  the Python_to_Pascal doctrine. See NOTICE.md for attribution and the
  change summary (PSF-2.0; full license text in LICENSE-PSF.txt).

  The unit is TimeX because Free Pascal has a unit Time in one of its
  packages. Names that SysUtils and its kin already have are changed:

    time.time, time_ns       PyTime, PyTimeNs     (SysUtils.Time)
    time.sleep               PySleep              (SysUtils.Sleep takes
                                                   milliseconds)

  The others are the Python names in Pascal case: Monotonic, PerfCounter,
  GmTime, LocalTime, StrFTime and so on, with the Ns variants, and the
  attributes TimeZone, AltZone, Daylight and TzName as functions.

  Adaptations:
    - struct_time is the record TStructTime: the nine fields, tm_zone and
      tm_gmtoff (HasZone and HasGmtoff False for None), StructTime() to
      make one of numbers, Items[] for its indexing and slicing, Compare
      and Repr. A tuple argument is a TStructTime.
    - An argument that may be left out in Python has an overload without
      it. Seconds are Int64 or Double.
    - Errors are the exceptions of PyErrors.
    - As CPython does, local time, mktime and strftime come from the C
      library: time zones, %-codes beyond the C standard and the range of
      years are the platform's. The program's locale is C unless it calls
      setlocale; strptime knows the names of the C locale only.
    - clock_gettime and its kin, pthread_getcpuclockid and tzset exist
      where CPython has them, on Unix (pthread_getcpuclockid not on
      macOS).
    - PySleep starts again after a signal; TimeCheckSignals, when set, is
      called then, as PyErr_CheckSignals is, and an exception it raises
      ends the sleep. On Windows Ctrl-C does not end a sleep.
    - On macOS the monotonic clock and the perf_counter are read by
      mach_absolute_time with the mach_timebase_info conversion, as
      pytime.c does; the products with 1e-9 and 1e9 use typed double
      constants, so that they round as the C doubles do. }

{$mode objfpc}{$H+}
{$modeswitch advancedrecords}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyTypes, PyErrors;

type
  { time.struct_time }
  TStructTime = record
  private
    function GetItem(Index: Integer): Integer;
  public
    TmYear, TmMon, TmMday, TmHour, TmMin, TmSec: Integer;
    TmWday: Integer;            { Monday is 0 }
    TmYday: Integer;            { January 1 is 1 }
    TmIsdst: Integer;           { 1, 0, or -1 for not known }
    HasZone: Boolean;           { False: tm_zone is None }
    TmZone: string;
    HasGmtoff: Boolean;         { False: tm_gmtoff is None }
    TmGmtoff: Int64;
    { t[Index]: the nine fields; a negative Index counts from the end }
    property Items[Index: Integer]: Integer read GetItem; default;
    { tuple comparison of the nine fields: below 0, 0 or above 0 }
    function Compare(const Other: TStructTime): Integer;
    function Repr: string;
  end;

  { what get_clock_info returns }
  TClockInfo = record
    ImplementationName: string;
    Monotonic: Boolean;
    Adjustable: Boolean;
    Resolution: Double;
    function Repr: string;
  end;

  PClockInfo = ^TClockInfo;

  TTimeProc = procedure;

var
  { called when a signal interrupts PySleep; may raise }
  TimeCheckSignals: TTimeProc = nil;

{ struct_time((Fields...)) of 9 numbers, or 10 or 11: tm_zone cannot be
  given this way, so Fields[9] must be 0 and is not used }
function StructTime(const Fields: array of Integer): TStructTime;

{ ---- clocks ---- }

function PyTime: Double;
function PyTimeNs: Int64;
function Monotonic: Double;
function MonotonicNs: Int64;
function PerfCounter: Double;
function PerfCounterNs: Int64;
function ProcessTime: Double;
function ProcessTimeNs: Int64;
function ThreadTime: Double;
function ThreadTimeNs: Int64;
function GetClockInfo(const Name: string): TClockInfo;

{$IFDEF UNIX}
const
{$IFDEF DARWIN}
  CLOCK_REALTIME = 0;
  CLOCK_MONOTONIC = 6;
  CLOCK_MONOTONIC_RAW = 4;
  CLOCK_UPTIME_RAW = 8;
  CLOCK_PROCESS_CPUTIME_ID = 12;
  CLOCK_THREAD_CPUTIME_ID = 16;
{$ELSE}
  CLOCK_REALTIME = 0;
  CLOCK_MONOTONIC = 1;
  CLOCK_PROCESS_CPUTIME_ID = 2;
  CLOCK_THREAD_CPUTIME_ID = 3;
  CLOCK_MONOTONIC_RAW = 4;
  CLOCK_BOOTTIME = 7;
  CLOCK_TAI = 11;
{$ENDIF}

function ClockGetTime(ClkId: Integer): Double;
function ClockGetTimeNs(ClkId: Integer): Int64;
procedure ClockSetTime(ClkId: Integer; Time: Double);
procedure ClockSetTimeNs(ClkId: Integer; Time: Int64);
function ClockGetRes(ClkId: Integer): Double;
{$IFNDEF DARWIN}
function PthreadGetCpuClockId(ThreadId: PtrUInt): Integer;
{$ENDIF}
{ reads the time zone from the environment variable TZ again }
procedure TzSet;
{$ENDIF}

procedure PySleep(Seconds: Double);

{ ---- calendar time ---- }

function GmTime: TStructTime; overload;
function GmTime(Seconds: Int64): TStructTime; overload;
function GmTime(Seconds: Double): TStructTime; overload;
function LocalTime: TStructTime; overload;
function LocalTime(Seconds: Int64): TStructTime; overload;
function LocalTime(Seconds: Double): TStructTime; overload;
function MkTime(const T: TStructTime): Double;
function AscTime: string; overload;
function AscTime(const T: TStructTime): string; overload;
function CTime: string; overload;
function CTime(Seconds: Int64): string; overload;
function CTime(Seconds: Double): string; overload;
function StrFTime(const Format: string): string; overload;
function StrFTime(const Format: string; const T: TStructTime): string;
  overload;
function StrPTime(const Data: string;
  const Format: string = '%a %b %d %H:%M:%S %Y'): TStructTime;

{ the attributes timezone, altzone, daylight and tzname }
function TimeZone: Integer;
function AltZone: Integer;
function Daylight: Integer;
{ TzName[0] and TzName[1] }
function TzName: TStringArray;

implementation

uses
{$IFDEF WINDOWS}
  Windows,
{$ENDIF}
{$IFDEF UNIX}
  BaseUnix,
{$ENDIF}
  Math, Json, StringX, DateTimeX;

const
  SEC_TO_NS = Int64(1000000000);
  { 1e9 and 1e-9 as the C doubles they are: typed, so that FPC keeps
    them at double precision. An untyped constant is held at a higher
    precision and a product with it rounds one ulp below the C result. }
  OneE9D: Double = 1e9;
  OneEM9D: Double = 1e-9;

{ the C library works out calendar times and time zones }
{ ---- the C library ---- }

type
  { the fields must lie as in the C record of each system }
  { struct tm }
  TTm = record
    Sec, Min, Hour, MDay, Mon, Year, WDay, YDay, IsDst: LongInt;
{$IFNDEF WINDOWS}
    GmtOff: Int64;
    Zone: PAnsiChar;
{$ENDIF}
  end;

{$IFDEF WINDOWS}
{ the functions with 64-bit seconds of the Universal C Runtime }
type
  TInvalidParameterHandler = procedure(Expression, FunctionName,
    FileName: PWideChar; Line: Cardinal; Reserved: PtrUInt); cdecl;

function c_localtime(out T: TTm; constref Seconds: Int64): LongInt; cdecl;
  external 'ucrtbase.dll' name '_localtime64_s';
function c_gmtime(out T: TTm; constref Seconds: Int64): LongInt; cdecl;
  external 'ucrtbase.dll' name '_gmtime64_s';
function c_mktime(var T: TTm): Int64; cdecl;
  external 'ucrtbase.dll' name '_mktime64';
function c_timegm(var T: TTm): Int64; cdecl;
  external 'ucrtbase.dll' name '_mkgmtime64';
function c_strftime(Buf: PAnsiChar; Size: SizeUInt; Format: PAnsiChar;
  constref T: TTm): SizeUInt; cdecl; external 'ucrtbase.dll' name 'strftime';
procedure c_tzset; cdecl; external 'ucrtbase.dll' name '_tzset';
function c_get_timezone(out Seconds: LongInt): LongInt; cdecl;
  external 'ucrtbase.dll' name '_get_timezone';
function c_get_daylight(out Hours: LongInt): LongInt; cdecl;
  external 'ucrtbase.dll' name '_get_daylight';
function c_errno: PLongInt; cdecl; external 'ucrtbase.dll' name '_errno';
function c_set_handler(Handler: TInvalidParameterHandler):
  TInvalidParameterHandler; cdecl; external 'ucrtbase.dll'
  name '_set_thread_local_invalid_parameter_handler';

{ what the RTL's Windows unit lacks or declares otherwise }
function k_GetTickCount64: QWord; stdcall;
  external 'kernel32.dll' name 'GetTickCount64';
function k_GetSystemTimeAdjustment(out Adjustment, Increment: DWORD;
  out Disabled: LongBool): LongBool; stdcall;
  external 'kernel32.dll' name 'GetSystemTimeAdjustment';
procedure k_GetSystemTimeAsFileTime(out T: Int64); stdcall;
  external 'kernel32.dll' name 'GetSystemTimeAsFileTime';
function k_GetProcessTimes(Process: THandle; out Creation, Ending, Kernel,
  User: Int64): LongBool; stdcall;
  external 'kernel32.dll' name 'GetProcessTimes';
function k_GetThreadTimes(Thread: THandle; out Creation, Ending, Kernel,
  User: Int64): LongBool; stdcall;
  external 'kernel32.dll' name 'GetThreadTimes';
function k_CreateWaitableTimerEx(Attributes: Pointer; Name: PWideChar;
  Flags, Access: DWORD): THandle; stdcall;
  external 'kernel32.dll' name 'CreateWaitableTimerExW';
function k_SetWaitableTimer(Timer: THandle; constref DueTime: Int64;
  Period: LongInt; Completion, Arg: Pointer; Resume: LongBool): LongBool;
  stdcall; external 'kernel32.dll' name 'SetWaitableTimer';
function k_QueryPerformanceCounter(out Count: Int64): LongBool; stdcall;
  external 'kernel32.dll' name 'QueryPerformanceCounter';
function k_QueryPerformanceFrequency(out Freq: Int64): LongBool; stdcall;
  external 'kernel32.dll' name 'QueryPerformanceFrequency';

{ the C runtime ends the program at an invalid argument unless a handler
  returns (_Py_BEGIN_SUPPRESS_IPH) }
procedure SilentHandler(Expression, FunctionName, FileName: PWideChar;
  Line: Cardinal; Reserved: PtrUInt); cdecl;
begin
  { nothing: the function returns its error }
  if (Expression = nil) and (FunctionName = nil) and (FileName = nil) and
    (Line = 0) and (Reserved = 0) then
    Exit;
end;
{$ELSE}
{ fits systems with a 64-bit time_t and long }
type
  TTimeSpec = record
    Sec, NSec: Int64;
  end;

function c_localtime_r(constref Seconds: Int64; out T: TTm): Pointer; cdecl;
  external 'c' name 'localtime_r';
function c_gmtime_r(constref Seconds: Int64; out T: TTm): Pointer; cdecl;
  external 'c' name 'gmtime_r';
function c_mktime(var T: TTm): Int64; cdecl; external 'c' name 'mktime';
function c_strftime(Buf: PAnsiChar; Size: SizeUInt; Format: PAnsiChar;
  constref T: TTm): SizeUInt; cdecl; external 'c' name 'strftime';
procedure c_tzset; cdecl; external 'c' name 'tzset';
function c_clock_gettime(ClkId: LongInt; out T: TTimeSpec): LongInt; cdecl;
  external 'c' name 'clock_gettime';
function c_clock_settime(ClkId: LongInt; constref T: TTimeSpec): LongInt;
  cdecl; external 'c' name 'clock_settime';
function c_clock_getres(ClkId: LongInt; out T: TTimeSpec): LongInt; cdecl;
  external 'c' name 'clock_getres';
{ macOS has no clock_nanosleep and names errno otherwise }
{$IFDEF DARWIN}
function c_nanosleep(constref T: TTimeSpec; Remaining: Pointer): LongInt;
  cdecl; external 'c' name 'nanosleep';
function c_errno: PLongInt; cdecl; external 'c' name '__error';
{$ELSE}
function c_clock_nanosleep(ClkId, Flags: LongInt; constref T: TTimeSpec;
  Remaining: Pointer): LongInt; cdecl; external 'c' name 'clock_nanosleep';
function c_pthread_getcpuclockid(Thread: PtrUInt; out ClkId: LongInt):
  LongInt; cdecl; external 'c' name 'pthread_getcpuclockid';
function c_errno: PLongInt; cdecl; external 'c' name '__errno_location';
{$ENDIF}
{$ENDIF}

{ ---- struct_time ---- }

{ 9 fields at least; the zone name cannot be given here }
function StructTime(const Fields: array of Integer): TStructTime;
begin
  if Length(Fields) < 9 then
    { DOWNPORT: raise -> error code }
    raise EPyTypeError.CreateFmt('time.struct_time() takes an at least ' +
      '9-sequence (%d-sequence given)', [Length(Fields)]);
  if Length(Fields) > 11 then
    { DOWNPORT: raise -> error code }
    raise EPyTypeError.CreateFmt('time.struct_time() takes an at most ' +
      '11-sequence (%d-sequence given)', [Length(Fields)]);
  Result := Default(TStructTime);
  Result.TmYear := Fields[0];
  Result.TmMon := Fields[1];
  Result.TmMday := Fields[2];
  Result.TmHour := Fields[3];
  Result.TmMin := Fields[4];
  Result.TmSec := Fields[5];
  Result.TmWday := Fields[6];
  Result.TmYday := Fields[7];
  Result.TmIsdst := Fields[8];
  { field 9 is the zone, field 10 the offset }
  if Length(Fields) > 10 then
  begin
    Result.HasGmtoff := True;
    Result.TmGmtoff := Fields[10];
  end;
end;

function TStructTime.GetItem(Index: Integer): Integer;
begin
  { negative numbers count from the end, as in Python }
  if Index < 0 then
    Inc(Index, 9);
  case Index of
    0: Result := TmYear;
    1: Result := TmMon;
    2: Result := TmMday;
    3: Result := TmHour;
    4: Result := TmMin;
    5: Result := TmSec;
    6: Result := TmWday;
    7: Result := TmYday;
    8: Result := TmIsdst;
  else
    { DOWNPORT: raise -> error code }
    raise EPyIndexError.Create('tuple index out of range');
  end;
end;

{ only the first 9 fields take part }
function TStructTime.Compare(const Other: TStructTime): Integer;
var
  I: Integer;
begin
  for I := 0 to 8 do
  begin
    if GetItem(I) < Other.GetItem(I) then
      Exit(-1);
    if GetItem(I) > Other.GetItem(I) then
      Exit(1);
  end;
  Result := 0;
end;

function TStructTime.Repr: string;
begin
  Result := Format('time.struct_time(tm_year=%d, tm_mon=%d, tm_mday=%d, ' +
    'tm_hour=%d, tm_min=%d, tm_sec=%d, tm_wday=%d, tm_yday=%d, ' +
    'tm_isdst=%d)', [TmYear, TmMon, TmMday, TmHour, TmMin, TmSec, TmWday,
    TmYday, TmIsdst]);
end;

{ tmtotuple }
{ C counts years from 1900, months from 0 and weekdays from Sunday }
function TmToTuple(const T: TTm; const Zone: string;
  GmtOff: Int64): TStructTime;
begin
  Result.TmYear := T.Year + 1900;
  Result.TmMon := T.Mon + 1;
  Result.TmMday := T.MDay;
  Result.TmHour := T.Hour;
  Result.TmMin := T.Min;
  Result.TmSec := T.Sec;
  Result.TmWday := (T.WDay + 6) mod 7;
  Result.TmYday := T.YDay + 1;
  Result.TmIsdst := T.IsDst;
  Result.HasZone := True;
  Result.TmZone := Zone;
  Result.HasGmtoff := True;
  Result.TmGmtoff := GmtOff;
end;

{ N - 1 in C: the lowest int becomes the highest }
function LessOne(N: Integer): Integer;
begin
  if N = Low(Integer) then
    Result := High(Integer)
  else
    Result := N - 1;
end;

{ the way back, with the checks for overflow }
{ gettmarg; the caller's T.TmZone must outlive Tm }
procedure GetTmArg(const T: TStructTime; out Tm: TTm);
begin
  Tm := Default(TTm);
  { the subtraction below must not overflow }
  if T.TmYear < Low(LongInt) + 1900 then
    { DOWNPORT: raise -> error code }
    raise EPyOverflowError.Create('year out of range');
  Tm.Year := T.TmYear - 1900;
  Tm.Mon := LessOne(T.TmMon);
  Tm.MDay := T.TmMday;
  Tm.Hour := T.TmHour;
  Tm.Min := T.TmMin;
  Tm.Sec := T.TmSec;
  if T.TmWday = High(Integer) then
    Tm.WDay := Low(Integer) mod 7  { as the addition of C turns out }
  else
    Tm.WDay := (T.TmWday + 1) mod 7;
  Tm.YDay := LessOne(T.TmYday);
  Tm.IsDst := T.TmIsdst;
{$IFNDEF WINDOWS}
  { only a pointer to the text is stored }
  if T.HasZone then
    Tm.Zone := PAnsiChar(T.TmZone);
  if T.HasGmtoff then
    Tm.GmtOff := T.TmGmtoff;
{$ENDIF}
end;

procedure RangeError(const What: string);
begin
  { DOWNPORT: raise -> error code }
  raise EPyValueError.Create(What + ' out of range');
end;

{ month 0 and day 0 are taken as 1, as Python does }
{ checktm }
procedure CheckTm(var T: TTm);
begin
  if T.Mon = -1 then
    T.Mon := 0
  else if (T.Mon < 0) or (T.Mon > 11) then
    RangeError('month');
  if T.MDay = 0 then
    T.MDay := 1
  else if (T.MDay < 0) or (T.MDay > 31) then
    RangeError('day of month');
  if (T.Hour < 0) or (T.Hour > 23) then
    RangeError('hour');
  if (T.Min < 0) or (T.Min > 59) then
    RangeError('minute');
  if (T.Sec < 0) or (T.Sec > 61) then
    RangeError('seconds');
  if T.WDay < 0 then
    RangeError('day of week');
  if T.YDay = -1 then
    T.YDay := 0
  else if (T.YDay < 0) or (T.YDay > 365) then
    RangeError('day of year');
end;

{ all times are kept as whole nanoseconds in an Int64 }
{ ---- _PyTime ---- }

{ _PyTime_AsSecondsDouble }
function NsToSeconds(T: Int64): Double;
begin
  { dividing whole seconds first keeps large values exact }
  if T mod SEC_TO_NS = 0 then
    Result := T div SEC_TO_NS
  else
    { _PyTime_AsSecondsDouble: (double)ns, then divide by the double
      1e9 }
    Result := Double(T) / OneE9D;
end;

procedure CheckNaN(D: Double);
begin
  if IsNan(D) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('Invalid value NaN (not a number)');
end;

{ the upper limit itself is 2^63 and does not fit }
function InInt64Range(D: Double): Boolean;
begin
  Result := (D >= -9223372036854775808.0) and (D < 9223372036854775808.0);
end;

{ _PyTime_FromSecondsObject with _PyTime_ROUND_FLOOR, or away from zero
  (_PyTime_ROUND_TIMEOUT) }
{ rounds down, or for timeouts so that no wait gets too short }
function SecondsToNs(D: Double; Timeout: Boolean): Int64;
var
  R: Double;
begin
  CheckNaN(D);
  { far beyond the range, so the product below cannot overflow }
  if IsInfinite(D) or (Abs(D) > 1e10) then
    { DOWNPORT: raise -> error code }
    raise EPyOverflowError.Create(
      'timestamp out of range for platform time_t');
  D := D * OneE9D;
  if not InInt64Range(D) then
    { DOWNPORT: raise -> error code }
    raise EPyOverflowError.Create(
      'timestamp out of range for platform time_t');
  { Trunc goes towards zero; put it right for the other direction }
  Result := Trunc(D);
  R := Result;
  if Timeout then
  begin
    if R < D then
      Inc(Result)
    else if R > D then
      Dec(Result);
  end
  else if R > D then
    Dec(Result);
end;

{ whole seconds, rounded down }
{ _PyTime_ObjectToTime_t with _PyTime_ROUND_FLOOR }
function DoubleToTimeT(D: Double): Int64;
begin
  CheckNaN(D);
  if IsInfinite(D) or not InInt64Range(D) then
    { DOWNPORT: raise -> error code }
    raise EPyOverflowError.Create(
      'timestamp out of range for platform time_t');
  Result := Trunc(D);
  if Result > D then
    Dec(Result);
end;

{ some functions fail without saying why }
procedure RaiseErrno(Errno: Integer);
begin
  if Errno = 0 then
    Errno := PY_EINVAL;
  { DOWNPORT: raise -> error code }
  raise PyOSError(Errno);
end;

{ each reader gives the time and, if asked, describes the clock }
{ ---- clocks ---- }

type
  TClockReader = function(Info: PClockInfo): Int64;

procedure SetInfo(Info: PClockInfo; const Name: string; IsMonotonic,
  IsAdjustable: Boolean; Resolution: Double);
begin
  Info^.ImplementationName := Name;
  Info^.Monotonic := IsMonotonic;
  Info^.Adjustable := IsAdjustable;
  Info^.Resolution := Resolution;
end;

{$IFDEF WINDOWS}
procedure CheckWin(Ok: Boolean);
begin
  if not Ok then
    { DOWNPORT: raise -> error code }
    raise PyWindowsError(GetLastError);
end;

{ how often Windows moves the system time forward }
function TimeIncrement: Double;
var
  Adjustment, Increment: DWORD;
  Disabled: LongBool;
begin
  CheckWin(k_GetSystemTimeAdjustment(Adjustment, Increment, Disabled));
  { the unit is 100 ns }
  Result := Increment * 1e-7;
end;

function ReadSystemClock(Info: PClockInfo): Int64;
var
  T: Int64;
begin
  k_GetSystemTimeAsFileTime(T);
  { 100 ns since 1601 }
  Result := (T - 116444736000000000) * 100;
  if Info <> nil then
    SetInfo(Info, 'GetSystemTimeAsFileTime()', False, True, TimeIncrement);
end;

function ReadMonotonic(Info: PClockInfo): Int64;
begin
  { the counter is in milliseconds }
  Result := Int64(k_GetTickCount64) * 1000000;
  if Info <> nil then
    SetInfo(Info, 'GetTickCount64()', True, False, TimeIncrement);
end;

function ReadPerfCounter(Info: PClockInfo): Int64;
var
  Ticks, Freq: Int64;
begin
  CheckWin(k_QueryPerformanceFrequency(Freq));
  k_QueryPerformanceCounter(Ticks);
  { in two steps, as the product would overflow }
  { _PyTime_MulDiv }
  Result := (Ticks div Freq) * SEC_TO_NS +
    (Ticks mod Freq) * SEC_TO_NS div Freq;
  if Info <> nil then
    SetInfo(Info, 'QueryPerformanceCounter()', True, False, 1.0 / Freq);
end;

function ReadProcessTime(Info: PClockInfo): Int64;
var
  Creation, Ending, Kernel, User: Int64;
begin
  CheckWin(k_GetProcessTimes(GetCurrentProcess, Creation, Ending, Kernel,
    User));
  { time in the kernel and in the program itself }
  Result := (Kernel + User) * 100;
  if Info <> nil then
    SetInfo(Info, 'GetProcessTimes()', True, False, 1e-7);
end;

function ReadThreadTime(Info: PClockInfo): Int64;
var
  Creation, Ending, Kernel, User: Int64;
begin
  CheckWin(k_GetThreadTimes(GetCurrentThread, Creation, Ending, Kernel,
    User));
  Result := (Kernel + User) * 100;
  if Info <> nil then
    SetInfo(Info, 'GetThreadTimes()', True, False, 1e-7);
end;
{$ELSE}
{ the limits leave room for the nanoseconds }
function TimeSpecToNs(constref T: TTimeSpec): Int64;
begin
  if (T.Sec > High(Int64) div SEC_TO_NS - 1) or
    (T.Sec < Low(Int64) div SEC_TO_NS + 1) then
    { DOWNPORT: raise -> error code }
    raise EPyOverflowError.Create(
      'timestamp too large to convert to C _PyTime_t');
  Result := T.Sec * SEC_TO_NS + T.NSec;
end;

{ the nanoseconds must be between 0 and 999,999,999 }
function NsToTimeSpec(Ns: Int64): TTimeSpec;
begin
  Result.Sec := Ns div SEC_TO_NS;
  Result.NSec := Ns mod SEC_TO_NS;
  if Result.NSec < 0 then
  begin
    Inc(Result.NSec, SEC_TO_NS);
    Dec(Result.Sec);
  end;
end;

{ one function for all clocks of clock_gettime }
function ReadClock(ClkId: Integer; const Name: string; IsMonotonic,
  IsAdjustable: Boolean; Info: PClockInfo): Int64;
var
  T: TTimeSpec;
begin
  if c_clock_gettime(ClkId, T) <> 0 then
    RaiseErrno(c_errno()^);
  Result := TimeSpecToNs(T);
  if Info <> nil then
  begin
    SetInfo(Info, 'clock_gettime(' + Name + ')', IsMonotonic, IsAdjustable,
      OneEM9D);
    Info^.Resolution := ClockGetRes(ClkId);
  end;
end;

function ReadSystemClock(Info: PClockInfo): Int64;
begin
  Result := ReadClock(CLOCK_REALTIME, 'CLOCK_REALTIME', False, True, Info);
end;

{$IFDEF DARWIN}
{ mach_absolute_time and mach_timebase_info of mach/mach_time.h }
type
  TMachTimebase = record
    Numer, Denom: LongWord;
  end;
  PMachTimebase = ^TMachTimebase;

function c_mach_absolute_time: UInt64; cdecl;
  external 'c' name 'mach_absolute_time';
function c_mach_timebase_info(Info: PMachTimebase): LongInt; cdecl;
  external 'c' name 'mach_timebase_info';

var
  { the timebase of mach_absolute_time, read once, as pytime.c does }
  MachNumer, MachDenom: Int64;
{$ENDIF}

function ReadMonotonic(Info: PClockInfo): Int64;
{$IFDEF DARWIN}
var
  TB: TMachTimebase;
  Ticks, IntPart: Int64;
{$ENDIF}
begin
{ on macOS CPython reads the clock of mach_absolute_time, not
  clock_gettime }
{$IFDEF DARWIN}
  if MachDenom = 0 then
  begin
    { py_mach_timebase_info: it cannot fail; check its sanity checks }
    c_mach_timebase_info(@TB);
    if (TB.Numer < 1) or (TB.Denom < 1) then
      { DOWNPORT: raise -> error code }
      raise EPyRuntimeError.Create('invalid mach_timebase_info');
    MachNumer := TB.Numer;
    MachDenom := TB.Denom;
  end;
  if Info <> nil then
    SetInfo(Info, 'mach_absolute_time()', True, False,
      Double(MachNumer) / Double(MachDenom) * OneEM9D);
  Ticks := Int64(c_mach_absolute_time);
  { _PyTime_MulDiv(ticks, numer, denom), in two parts }
  IntPart := Ticks div MachDenom;
  Result := IntPart * MachNumer +
    ((Ticks mod MachDenom) * MachNumer) div MachDenom;
{$ELSE}
  Result := ReadClock(CLOCK_MONOTONIC, 'CLOCK_MONOTONIC', True, False,
    Info);
{$ENDIF}
end;

function ReadPerfCounter(Info: PClockInfo): Int64;
begin
  Result := ReadMonotonic(Info);
end;

function ReadProcessTime(Info: PClockInfo): Int64;
begin
  Result := ReadClock(CLOCK_PROCESS_CPUTIME_ID, 'CLOCK_PROCESS_CPUTIME_ID',
    True, False, Info);
end;

function ReadThreadTime(Info: PClockInfo): Int64;
begin
  Result := ReadClock(CLOCK_THREAD_CPUTIME_ID, 'CLOCK_THREAD_CPUTIME_ID',
    True, False, Info);
end;

function ClockGetTime(ClkId: Integer): Double;
var
  T: TTimeSpec;
begin
  if c_clock_gettime(ClkId, T) <> 0 then
    RaiseErrno(c_errno()^);
  { time_clock_gettime: PyFloat_FromDouble(tv_sec + tv_nsec * 1e-9) }
  Result := Double(T.Sec) + Double(T.NSec) * OneEM9D;
end;

function ClockGetTimeNs(ClkId: Integer): Int64;
begin
  Result := ReadClock(ClkId, '', False, False, nil);
end;

{ needs special rights }
procedure ClockSetTime(ClkId: Integer; Time: Double);
begin
  ClockSetTimeNs(ClkId, SecondsToNs(Time, False));
end;

procedure ClockSetTimeNs(ClkId: Integer; Time: Int64);
begin
  if c_clock_settime(ClkId, NsToTimeSpec(Time)) <> 0 then
    RaiseErrno(c_errno()^);
end;

function ClockGetRes(ClkId: Integer): Double;
var
  T: TTimeSpec;
begin
  if c_clock_getres(ClkId, T) <> 0 then
    RaiseErrno(c_errno()^);
  { time_clock_getres: PyFloat_FromDouble(tv_sec + tv_nsec * 1e-9) }
  Result := Double(T.Sec) + Double(T.NSec) * OneEM9D;
end;

{$IFNDEF DARWIN}
function PthreadGetCpuClockId(ThreadId: PtrUInt): Integer;
var
  Err: Integer;
begin
  Err := c_pthread_getcpuclockid(ThreadId, Result);
  if Err <> 0 then
    RaiseErrno(Err);
end;
{$ENDIF}
{$ENDIF}

{ each clock in seconds and in nanoseconds }
function PyTime: Double;
begin
  Result := NsToSeconds(ReadSystemClock(nil));
end;

function PyTimeNs: Int64;
begin
  Result := ReadSystemClock(nil);
end;

function Monotonic: Double;
begin
  Result := NsToSeconds(ReadMonotonic(nil));
end;

function MonotonicNs: Int64;
begin
  Result := ReadMonotonic(nil);
end;

function PerfCounter: Double;
begin
  Result := NsToSeconds(ReadPerfCounter(nil));
end;

function PerfCounterNs: Int64;
begin
  Result := ReadPerfCounter(nil);
end;

function ProcessTime: Double;
begin
  Result := NsToSeconds(ReadProcessTime(nil));
end;

function ProcessTimeNs: Int64;
begin
  Result := ReadProcessTime(nil);
end;

function ThreadTime: Double;
begin
  Result := NsToSeconds(ReadThreadTime(nil));
end;

function ThreadTimeNs: Int64;
begin
  Result := ReadThreadTime(nil);
end;

{ the names are those of time.get_clock_info }
function GetClockInfo(const Name: string): TClockInfo;
var
  Reader: TClockReader;
begin
  case Name of
    'time': Reader := @ReadSystemClock;
    'monotonic': Reader := @ReadMonotonic;
    'perf_counter': Reader := @ReadPerfCounter;
    'process_time': Reader := @ReadProcessTime;
    'thread_time': Reader := @ReadThreadTime;
  else
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('unknown clock');
  end;
  { the reader fills in the description; its time is not needed }
  Result := Default(TClockInfo);
  Reader(@Result);
end;

function TClockInfo.Repr: string;
const
  Bools: array[Boolean] of string = ('False', 'True');
begin
  Result := 'namespace(implementation=' + PythonReprStr(ImplementationName) +
    ', monotonic=' + Bools[Monotonic] + ', adjustable=' +
    Bools[Adjustable] + ', resolution=' + PythonFloatRepr(Resolution) + ')';
end;

{ waits as exactly as the system can }
{ ---- sleep ---- }

{$IFDEF WINDOWS}
{ constants that the Windows unit lacks }
const
  CREATE_WAITABLE_TIMER_HIGH_RESOLUTION = 2;
  TIMER_ALL_ACCESS = $1F0003;

procedure DoSleep(Timeout: Int64);
var
  Due: Int64;
  Timer: THandle;
begin
  { _PyTime_As100Nanoseconds, rounded up }
  Due := Timeout div 100;
  if Timeout mod 100 <> 0 then
    Inc(Due);
  { 0 only gives up the rest of the time slice }
  if Due = 0 then
  begin
    Windows.Sleep(0);
    Exit;
  end;
  Timer := k_CreateWaitableTimerEx(nil, nil,
    CREATE_WAITABLE_TIMER_HIGH_RESOLUTION, TIMER_ALL_ACCESS);
  if Timer = 0 then
    { Windows before 10 version 1803 }
    Timer := k_CreateWaitableTimerEx(nil, nil, 0, TIMER_ALL_ACCESS);
  CheckWin(Timer <> 0);
  try
    { a negative time is counted from now }
    CheckWin(k_SetWaitableTimer(Timer, -Due, 0, nil, nil, False));
    CheckWin(WaitForSingleObject(Timer, INFINITE) <> WAIT_FAILED);
  finally
    CloseHandle(Timer);
  end;
end;
{$ELSE}
procedure DoSleep(Timeout: Int64);
var
  Deadline, Now: Int64;
  Err: Integer;
begin
  { a fixed end, so that signals do not make the wait longer }
  Now := MonotonicNs;
  if Timeout > High(Int64) - Now then
    Deadline := High(Int64)
  else
    Deadline := Now + Timeout;
  repeat
{$IFDEF DARWIN}
    Err := 0;
    if c_nanosleep(NsToTimeSpec(Timeout), nil) <> 0 then
      Err := c_errno()^;
{$ELSE}
    Err := c_clock_nanosleep(CLOCK_MONOTONIC, 1 { TIMER_ABSTIME },
      NsToTimeSpec(Deadline), nil);
{$ENDIF}
    if Err = 0 then
      Break;
    { a signal came: let the program handle it, then go on waiting }
    if Err <> PY_EINTR then
      RaiseErrno(Err);
    if Assigned(TimeCheckSignals) then
      TimeCheckSignals();
{$IFDEF DARWIN}
    Timeout := Deadline - MonotonicNs;
    if Timeout < 0 then
      Break;
{$ENDIF}
  until False;
end;
{$ENDIF}

procedure PySleep(Seconds: Double);
var
  Timeout: Int64;
begin
  { rounded up, so the wait is never too short }
  Timeout := SecondsToNs(Seconds, True);
  if Timeout < 0 then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('sleep length must be non-negative');
  DoSleep(Timeout);
end;

{ ---- calendar time ---- }

{ time(NULL) }
function CurrentSeconds: Int64;
begin
  Result := ReadSystemClock(nil) div SEC_TO_NS;
end;

{ UTC }
procedure ToGmTime(Seconds: Int64; out T: TTm);
var
  Err: Integer;
{$IFDEF WINDOWS}
  Old: TInvalidParameterHandler;
{$ENDIF}
begin
  T := Default(TTm);
{$IFDEF WINDOWS}
  Old := c_set_handler(@SilentHandler);
  Err := c_gmtime(T, Seconds);
  c_set_handler(Old);
  if Err <> 0 then
    RaiseErrno(Err);
{$ELSE}
  { clear the old error, as the function may not set one }
  c_errno()^ := 0;
  if c_gmtime_r(Seconds, T) = nil then
  begin
    Err := c_errno()^;
    RaiseErrno(Err);
  end;
{$ENDIF}
end;

{ the same with the time zone of the system }
procedure ToLocalTime(Seconds: Int64; out T: TTm);
var
  Err: Integer;
{$IFDEF WINDOWS}
  Old: TInvalidParameterHandler;
{$ENDIF}
begin
  T := Default(TTm);
{$IFDEF WINDOWS}
  Old := c_set_handler(@SilentHandler);
  Err := c_localtime(T, Seconds);
  c_set_handler(Old);
  if Err <> 0 then
    RaiseErrno(Err);
{$ELSE}
  c_errno()^ := 0;
  if c_localtime_r(Seconds, T) = nil then
  begin
    Err := c_errno()^;
    RaiseErrno(Err);
  end;
{$ENDIF}
end;

{ the offset and the name come from the C library where it has them }
function GmTime(Seconds: Int64): TStructTime;
var
  T: TTm;
begin
  ToGmTime(Seconds, T);
{$IFDEF WINDOWS}
  Result := TmToTuple(T, 'UTC', 0);
{$ELSE}
  Result := TmToTuple(T, T.Zone, T.GmtOff);
{$ENDIF}
end;

function GmTime(Seconds: Double): TStructTime;
begin
  Result := GmTime(DoubleToTimeT(Seconds));
end;

function GmTime: TStructTime;
begin
  Result := GmTime(CurrentSeconds);
end;

function LocalTime(Seconds: Int64): TStructTime;
var
  T: TTm;
{$IFDEF WINDOWS}
  Local: TTm;
  Zone: array[0..99] of AnsiChar;
{$ENDIF}
begin
  ToLocalTime(Seconds, T);
{$IFDEF WINDOWS}
  { timegm below may change T }
  Local := T;
  Zone[0] := #0;
  c_strftime(@Zone[0], SizeOf(Zone), '%Z', T);
  Result := TmToTuple(Local, AnsiToUtf8(PAnsiChar(@Zone[0])),
    { the local time taken as UTC gives the offset }
    c_timegm(T) - Seconds);
{$ELSE}
  Result := TmToTuple(T, T.Zone, T.GmtOff);
{$ENDIF}
end;

function LocalTime(Seconds: Double): TStructTime;
begin
  Result := LocalTime(DoubleToTimeT(Seconds));
end;

function LocalTime: TStructTime;
begin
  Result := LocalTime(CurrentSeconds);
end;

{ the reverse of LocalTime }
function MkTime(const T: TStructTime): Double;
var
  Tm: TTm;
  Seconds: Int64;
{$IFDEF WINDOWS}
  Old: TInvalidParameterHandler;
{$ENDIF}
begin
  GetTmArg(T, Tm);
  Tm.WDay := -1;  { sentinel; the value given is not used }
{$IFDEF WINDOWS}
  Old := c_set_handler(@SilentHandler);
  Seconds := c_mktime(Tm);
  c_set_handler(Old);
{$ELSE}
  Seconds := c_mktime(Tm);
{$ENDIF}
  { -1 may be a time; then tm_wday has been set }
  if (Seconds = -1) and (Tm.WDay = -1) then
    { DOWNPORT: raise -> error code }
    raise EPyOverflowError.Create('mktime argument out of range');
  Result := Seconds;
end;

{ always in English, and the day padded with blanks }
function FormatAscTime(const T: TTm): string;
const
  WDayName: array[0..6] of string = ('Sun', 'Mon', 'Tue', 'Wed', 'Thu',
    'Fri', 'Sat');
  MonName: array[0..11] of string = ('Jan', 'Feb', 'Mar', 'Apr', 'May',
    'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec');
begin
  Result := Format('%s %s%3d %.2d:%.2d:%.2d %d', [WDayName[T.WDay],
    MonName[T.Mon], T.MDay, T.Hour, T.Min, T.Sec, Int64(1900) + T.Year]);
end;

function AscTime(const T: TStructTime): string;
var
  Tm: TTm;
begin
  GetTmArg(T, Tm);
  CheckTm(Tm);
  Result := FormatAscTime(Tm);
end;

function AscTime: string;
begin
  Result := CTime(CurrentSeconds);
end;

function CTime(Seconds: Int64): string;
var
  Tm: TTm;
begin
  ToLocalTime(Seconds, Tm);
  Result := FormatAscTime(Tm);
end;

function CTime(Seconds: Double): string;
begin
  Result := CTime(DoubleToTimeT(Seconds));
end;

function CTime: string;
begin
  Result := CTime(CurrentSeconds);
end;

{ one call of the C function, with a buffer that is large enough }
{ time_strftime1: Fmt has no NUL and is not empty }
function StrFTime1(const Fmt: string; const T: TTm): string;
var
  Buf: string;
  Size, Len: SizeUInt;
{$IFDEF WINDOWS}
  I: Integer;
  Old: TInvalidParameterHandler;
{$ENDIF}
begin
{$IFDEF WINDOWS}
  { check that the format string contains only valid directives }
  { look at each % directive }
  I := Pos('%', Fmt);
  while I > 0 do
  begin
    { # is a flag of Windows }
    if (I < Length(Fmt)) and (Fmt[I + 1] = '#') then
      Inc(I);
    if I >= Length(Fmt) then
      Break;
    if (Fmt[I + 1] = 'y') and (T.Year < 0) then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create(
        'format %y requires year >= 1900 on Windows');
    I := Pos('%', Fmt, I + 2);
  end;
{$ENDIF}
  { 0 means the buffer is too small, or that there is no text }
  Size := 1024;
  repeat
    Buf := '';
    SetLength(Buf, Size);
{$IFDEF WINDOWS}
    Old := c_set_handler(@SilentHandler);
    c_errno()^ := 0;
    Len := c_strftime(@Buf[1], Size, PAnsiChar(Fmt), T);
    c_set_handler(Old);
    if (Len = 0) and (c_errno()^ = PY_EINVAL) then
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create('Invalid format string');
{$ELSE}
    Len := c_strftime(@Buf[1], Size, PAnsiChar(Fmt), T);
{$ENDIF}
    { an empty result may be right, such as that of %Z without a zone }
    if (Len > 0) or (Size >= 256 * SizeUInt(Length(Fmt))) then
      Break;
    Size := Size * 2;
  until False;
  SetLength(Buf, Len);
{$IFDEF WINDOWS}
  { the C library uses the code page of the system }
  Result := AnsiToUtf8(Buf);
{$ELSE}
  Result := Buf;
{$ENDIF}
end;

{ T is a copy, as the DST flag is limited here }
function FormatTm(const Fmt: string; T: TTm): string;
var
  I, Start: Integer;
begin
{$IFDEF WINDOWS}
  if (T.Year + 1900 < 1) or (9999 < T.Year + 1900) then
    { DOWNPORT: raise -> error code }
    raise EPyValueError.Create('strftime() requires year in [1; 9999]');
{$ENDIF}
  if T.IsDst < -1 then
    T.IsDst := -1
  else if T.IsDst > 1 then
    T.IsDst := 1;
  Result := '';
  I := 1;
  while I <= Length(Fmt) do
  begin
    { ASCII goes to the C library, the rest is copied up to a % }
    Start := I;
    while (I <= Length(Fmt)) and (Fmt[I] in [#1..#127]) do
      Inc(I);
    if I > Start then
      Result := Result + StrFTime1(Copy(Fmt, Start, I - Start), T);
    Start := I;
    while (I <= Length(Fmt)) and (Fmt[I] <> '%') do
      Inc(I);
    Result := Result + Copy(Fmt, Start, I - Start);
  end;
end;

function StrFTime(const Format: string; const T: TStructTime): string;
var
  Tm: TTm;
begin
  GetTmArg(T, Tm);
  CheckTm(Tm);
  Result := FormatTm(Format, Tm);
end;

function StrFTime(const Format: string): string;
var
  Tm: TTm;
begin
  ToLocalTime(CurrentSeconds, Tm);
  Result := FormatTm(Format, Tm);
end;

{ worked out once at the start, and again by TzSet }
{ ---- time zone ---- }

var
  GTimeZone, GAltZone, GDaylight: Integer;
  GTzName: array[0..1] of string;

{ the C library has the offsets, Windows the names }
{$IFDEF WINDOWS}
{ init_timezone, where the C library has tzname }
procedure InitTimeZone;
var
  Info: TTimeZoneInformation;
begin
  c_tzset;
  c_get_timezone(GTimeZone);
  c_get_daylight(GDaylight);
  GAltZone := GTimeZone - 3600;
  FillChar(Info, SizeOf(Info), 0);
  GetTimeZoneInformation(Info);
  GTzName[0] := UTF8Encode(UnicodeString(PWideChar(@Info.StandardName[0])));
  GTzName[1] := UTF8Encode(UnicodeString(PWideChar(@Info.DaylightName[0])));
end;
{$ELSE}
{ init_timezone, where struct tm has tm_zone }
procedure InitTimeZone;
const
  { a year of 365.25 days, so that T is near the first of January }
  YEAR = Int64((365 * 24 + 6) * 3600);
  MAX_TIMEZONE = 48 * 3600;
var
  T, JanZone, JulyZone: Int64;
  P: TTm;
  JanName, JulyName: string;
begin
  T := (CurrentSeconds div YEAR) * YEAR;
  { the offsets half a year apart show whether there is DST }
  ToLocalTime(T, P);
  { a copy, as the C library may use its text again }
  JanName := Copy(string(P.Zone), 1, 9);
  JanZone := -P.GmtOff;
  ToLocalTime(T + YEAR div 2, P);
  JulyName := Copy(string(P.Zone), 1, 9);
  JulyZone := -P.GmtOff;
  if (JanZone < -MAX_TIMEZONE) or (JanZone > MAX_TIMEZONE) or
    (JulyZone < -MAX_TIMEZONE) or (JulyZone > MAX_TIMEZONE) then
    { DOWNPORT: raise -> error code }
    raise EPyRuntimeError.Create('invalid GMT offset');
  GDaylight := Ord(JanZone <> JulyZone);
  if JanZone < JulyZone then
  begin
    { DST is reversed in the southern hemisphere }
    GTimeZone := JulyZone;
    GAltZone := JanZone;
    GTzName[0] := JulyName;
    GTzName[1] := JanName;
  end
  else
  begin
    GTimeZone := JanZone;
    GAltZone := JulyZone;
    GTzName[0] := JanName;
    GTzName[1] := JulyName;
  end;
end;

procedure TzSet;
begin
  c_tzset;
  InitTimeZone;
end;
{$ENDIF}

{ seconds west of UTC, without and with DST }
function TimeZone: Integer;
begin
  Result := GTimeZone;
end;

function AltZone: Integer;
begin
  Result := GAltZone;
end;

{ 1 if there is DST at some time of the year }
function Daylight: Integer;
begin
  Result := GDaylight;
end;

{ the names without and with DST }
function TzName: TStringArray;
begin
  Result := nil;
  SetLength(Result, 2);
  Result[0] := GTzName[0];
  Result[1] := GTzName[1];
end;

{ the parser is in DateTimeX }
{ _strptime._strptime_time }
function StrPTime(const Data, Format: string): TStructTime;
var
  P: TStrptimeResult;
begin
  try
    P := StrptimeParse(Data, Format, GTzName[0], GTzName[1],
      GDaylight <> 0);
  except
    { the error becomes the one that time.strptime raises }
    on E: EDateTimeError do
      { DOWNPORT: raise -> error code }
      raise EPyValueError.Create(E.Message);
  end;
  Result := StructTime([P.Year, P.Month, P.Day, P.Hour, P.Minute, P.Second,
    P.Weekday, P.Julian, P.Tz]);
  Result.HasZone := P.HasZone;
  Result.TmZone := P.Zone;
  Result.HasGmtoff := P.HasGmtoff;
  Result.TmGmtoff := P.Gmtoff;
end;

initialization
{$IFNDEF WINDOWS}
  { time_exec: init_timezone calls localtime, which reads TZ }
  c_tzset;
{$ENDIF}
  InitTimeZone;
end.
