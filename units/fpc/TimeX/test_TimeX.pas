program test_TimeX;

{ test_TimeX - tests for the TimeX port of Python's time module.

  The goldens are recorded from CPython 3.12 by src/time_goldens.py. The
  clocks are tested by what Python documents of them. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
{$IFDEF UNIX}
  cthreads, BaseUnix,
{$ENDIF}
  Classes, SysUtils, Math, PyTypes, PyErrors, Json, TimeX;

{$I time_goldens.inc}

var
  PassCount: Integer = 0;
  FailCount: Integer = 0;

procedure Check(Ok: Boolean; const Name: string);
begin
  if Ok then
    Inc(PassCount)
  else
  begin
    Inc(FailCount);
    WriteLn('FAIL: ', Name);
  end;
end;

procedure CheckStr(const Expected, Got, Name: string);
begin
  Check(Expected = Got, Name + ': expected ' + Expected + ', got ' + Got);
end;

function ErrorText(E: Exception): string;
begin
  Result := E.ClassName + ': ' + E.Message;
  if Copy(Result, 1, 3) = 'EPy' then
    Delete(Result, 1, 3)
  else if E.ClassName = 'EReError' then
    Result := 'error: ' + E.Message;
end;

function SplitFields(const S: string): TStringArray;
var
  I, Start, N: Integer;
begin
  Result := nil;
  Start := 1;
  N := 0;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = #1) then
    begin
      SetLength(Result, N + 1);
      Result[N] := Copy(S, Start, I - Start);
      Inc(N);
      Start := I + 1;
    end;
end;

{$IFDEF UNIX}
function c_setenv(Name, Value: PAnsiChar; Overwrite: LongInt): LongInt;
  cdecl; external 'c' name 'setenv';

procedure SetZone(const Zone: string);
begin
  c_setenv('TZ', PAnsiChar(Zone), 1);
  TzSet;
end;
{$ENDIF}

{ ---- goldens ---- }

function Show(const T: TStructTime): string;
begin
  Result := T.Repr;
  if T.HasZone then
    Result := Result + ' ''' + T.TmZone + ''''
  else
    Result := Result + ' None';
  if T.HasGmtoff then
    Result := Result + ' ' + IntToStr(T.TmGmtoff)
  else
    Result := Result + ' None';
end;

function FieldsFrom(const F: TStringArray; First: Integer): TStructTime;
var
  A: array[0..8] of Integer;
  I: Integer;
begin
  for I := 0 to 8 do
    A[I] := StrToInt(F[First + I]);
  Result := StructTime(A);
end;

function DoubleOf(const S: string): Double;
var
  Bits: Int64;
begin
  Bits := StrToInt64(S);
  Move(Bits, Result, SizeOf(Result));
end;

function RunCase(const Op: string): string;
var
  F: TStringArray;
begin
  F := SplitFields(Op);
  case F[0] of
    'gmtime': Result := Show(GmTime(StrToInt64(F[1])));
    'gmtimef': Result := Show(GmTime(DoubleOf(F[1])));
    'localtime': Result := Show(LocalTime(StrToInt64(F[1])));
    'localtimef': Result := Show(LocalTime(DoubleOf(F[1])));
    'ctime': Result := CTime(StrToInt64(F[1]));
    'asctime': Result := AscTime(FieldsFrom(F, 1));
    'mktime': Result := PythonFloatRepr(MkTime(FieldsFrom(F, 1)));
    'strftime': Result := StrFTime(F[1], FieldsFrom(F, 2));
    'strftimelocal':
      Result := StrFTime(F[1], LocalTime(StrToInt64(F[2])));
    'strptime': Result := Show(StrPTime(F[1], F[2]));
    'sleep':
      begin
        PySleep(DoubleOf(F[1]));
        Result := 'None';
      end;
{$IFDEF UNIX}
    'tzset':
      begin
        SetZone(F[1]);
        Result := Format('(%d, %d, %d, (''%s'', ''%s''))', [TimeZone,
          AltZone, Daylight, TzName[0], TzName[1]]);
      end;
{$ENDIF}
  else
    Result := 'no such operation';
  end;
end;

procedure TestGolden(const Op, Recorded: string);
var
  Got, Expected: string;
begin
  Expected := Recorded;
{$IFDEF WINDOWS}
  { struct tm has no tm_zone there, and time_gmtime names the zone UTC; the
    goldens have the GMT of glibc }
  if Pos('gmtime', Op) = 1 then
    Expected := StringReplace(Expected, ') ''GMT'' 0', ') ''UTC'' 0', []);
{$ENDIF}
  try
    Got := RunCase(Op);
  except
    on E: Exception do
      Got := ErrorText(E);
  end;
  CheckStr(Expected, Got, 'golden ' + StringReplace(Op, #1, ' ',
    [rfReplaceAll]));
end;

procedure TestGoldens;
var
  I: Integer;
begin
{$IFDEF UNIX}
  SetZone('UTC0');
{$ENDIF}
  for I := 0 to TimeGoldenCount - 1 do
    TestGolden(TimeGoldenOps[I], TimeGoldenExpected[I]);
{$IFDEF LINUX}
  for I := 0 to TimeLinuxGoldenCount - 1 do
    TestGolden(TimeLinuxGoldenOps[I], TimeLinuxGoldenExpected[I]);
  SetZone('UTC0');
{$ENDIF}
end;

{ ---- struct_time ---- }

procedure TestStructTime;
var
  T, U: TStructTime;
  Msg: string;
begin
  T := StructTime([2020, 2, 29, 12, 30, 45, 5, 60, 0]);
  CheckStr('time.struct_time(tm_year=2020, tm_mon=2, tm_mday=29, ' +
    'tm_hour=12, tm_min=30, tm_sec=45, tm_wday=5, tm_yday=60, tm_isdst=0)',
    T.Repr, 'repr');
  Check((T[0] = 2020) and (T[8] = 0) and (T[-9] = 2020) and (T[-2] = 60),
    'indexing');
  Check(not T.HasZone and not T.HasGmtoff, 'tm_zone and tm_gmtoff None');
  U := T;
  U.HasZone := True;
  U.TmZone := 'X';
  Check(T.Compare(U) = 0, 'tm_zone is not compared');
  U.TmSec := 46;
  Check((T.Compare(U) < 0) and (U.Compare(T) > 0), 'order');
  U := StructTime([2020, 2, 29, 12, 30, 45, 5, 60, 0, 0, 3600]);
  Check(U.HasGmtoff and (U.TmGmtoff = 3600), 'an 11-sequence');

  Msg := '';
  try
    if T[9] = 0 then
      Msg := 'no error';
  except
    on E: Exception do
      Msg := ErrorText(E);
  end;
  CheckStr('IndexError: tuple index out of range', Msg, 'index 9');
  Msg := '';
  try
    StructTime([1, 2, 3]);
  except
    on E: Exception do
      Msg := ErrorText(E);
  end;
  CheckStr('TypeError: time.struct_time() takes an at least 9-sequence ' +
    '(3-sequence given)', Msg, 'a 3-sequence');
  Msg := '';
  try
    StructTime([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]);
  except
    on E: Exception do
      Msg := ErrorText(E);
  end;
  CheckStr('TypeError: time.struct_time() takes an at most 11-sequence ' +
    '(12-sequence given)', Msg, 'a 12-sequence');
end;

{ ---- clocks ---- }

procedure TestClockInfo(const Name: string; IsMonotonic,
  IsAdjustable: Boolean);
var
  Info: TClockInfo;
begin
  Info := GetClockInfo(Name);
  Check(Info.Monotonic = IsMonotonic, Name + ' monotonic');
  Check(Info.Adjustable = IsAdjustable, Name + ' adjustable');
  Check(Info.ImplementationName <> '', Name + ' implementation');
  Check((Info.Resolution > 0) and (Info.Resolution <= 1.0),
    Name + ' resolution');
end;

procedure TestClocks;
var
  A, B: Int64;
  X, Y: Double;
  I: Integer;
  Info: TClockInfo;
  Msg: string;
begin
  TestClockInfo('time', False, True);
  TestClockInfo('monotonic', True, False);
  TestClockInfo('perf_counter', True, False);
  TestClockInfo('process_time', True, False);
  TestClockInfo('thread_time', True, False);
  Msg := '';
  try
    GetClockInfo('clock');
  except
    on E: Exception do
      Msg := ErrorText(E);
  end;
  CheckStr('ValueError: unknown clock', Msg, 'unknown clock');
{$IFDEF LINUX}
  Info := GetClockInfo('time');
  Info.Resolution := 1e-9;
  CheckStr('namespace(implementation=''clock_gettime(CLOCK_REALTIME)'', ' +
    'monotonic=False, adjustable=True, resolution=1e-09)', Info.Repr,
    'get_clock_info repr');
{$ELSE}
  Info := GetClockInfo('time');
  Check(Pos('namespace(implementation=''', Info.Repr) = 1,
    'get_clock_info repr');
{$ENDIF}

  X := PyTime;
  A := PyTimeNs;
  Check(Abs(A / 1e9 - X) < 5, 'time and time_ns');
  Check(X > 1.7e9, 'time counts from 1970');
  B := MonotonicNs;
  for I := 1 to 1000 do
  begin
    A := MonotonicNs;
    if A < B then
      Break;
    B := A;
  end;
  Check(A >= B, 'monotonic does not go back');
  Check(Abs(Monotonic - MonotonicNs / 1e9) < 5, 'monotonic and _ns');
  Check(Abs(PerfCounter - PerfCounterNs / 1e9) < 5, 'perf_counter and _ns');

  { work shows on the CPU clocks, sleep does not }
  A := ProcessTimeNs;
  B := ThreadTimeNs;
  Y := 0;
  X := PerfCounter;
  while PerfCounter - X < 0.1 do
    Y := Y + Sqrt(Abs(Y) + 1);
  Check((ProcessTimeNs > A) and (ThreadTimeNs > B), 'CPU clocks count work');
  A := ProcessTimeNs;
  PySleep(0.2);
  Check(ProcessTimeNs - A < 150000000, 'process_time stops in a sleep');
  Check(Abs(ProcessTime - ProcessTimeNs / 1e9) < 1, 'process_time and _ns');
  Check(Abs(ThreadTime - ThreadTimeNs / 1e9) < 1, 'thread_time and _ns');
  Check(ThreadTime <= ProcessTime + 0.1, 'thread_time within process_time');
end;

procedure TestSleep;
var
  Start: Int64;
begin
  Start := PerfCounterNs;
  PySleep(0.05);
  Check(PerfCounterNs - Start >= 45000000, 'sleep takes its time');
  Start := PerfCounterNs;
  PySleep(0);
  PySleep(1e-9);
  PySleep(-0.0);
  Check(PerfCounterNs - Start < 1000000000, 'sleep 0');
end;

{ ---- the current time ---- }

procedure TestNow;
var
  A, B: Int64;
  T, U: TStructTime;
begin
  A := PyTimeNs div 1000000000;
  T := GmTime;
  B := PyTimeNs div 1000000000;
  U := GmTime(A);
  Check(U.Compare(T) <= 0, 'gmtime() is not early');
  U := GmTime(B);
  Check(U.Compare(T) >= 0, 'gmtime() is not late');
  A := PyTimeNs div 1000000000;
  T := LocalTime;
  Check((MkTime(T) >= A) and (MkTime(T) <= A + 5), 'localtime() and mktime');
  Check(Length(CTime) = 24, 'ctime()');
  Check(Length(AscTime) = 24, 'asctime()');
  Check(StrFTime('%Y') = IntToStr(LocalTime.TmYear), 'strftime(format)');
  T := LocalTime(A);
  CheckStr(CTime(A), AscTime(T), 'ctime is asctime(localtime)');
  CheckStr(CTime(A), CTime(A + 0.5), 'ctime of a float');
  T.TmIsdst := -1;
  U := StrPTime(CTime(A));
  Check(U.Compare(T) = 0, 'strptime of ctime');
  Check(Length(TzName) = 2, 'tzname');
  { an exact local time comes back }
  Check(MkTime(LocalTime(Int64(1000000000))) = 1e9, 'mktime(localtime)');
end;

procedure TestStrFTime;
var
  T: TStructTime;
  Long: string;
begin
  T := StructTime([2020, 2, 29, 12, 30, 45, 5, 60, 0]);
  CheckStr('', StrFTime('', T), 'empty format');
  CheckStr('a'#0'b 2020', StrFTime('a'#0'b %Y', T), 'NUL in the format');
  Long := StringOfChar('x', 5000);
  CheckStr(Long + '2020', StrFTime(Long + '%Y', T), 'a long format');
end;

{$IFDEF WINDOWS}
procedure TestWindows;
var
  Msg: string;

  procedure Try1(const Fmt: string; Year: Integer);
  begin
    Msg := '';
    try
      Msg := StrFTime(Fmt, StructTime([Year, 1, 1, 0, 0, 0, 0, 1, 0]));
    except
      on E: Exception do
        Msg := ErrorText(E);
    end;
  end;

begin
  Try1('%y', 1899);
  CheckStr('ValueError: format %y requires year >= 1900 on Windows', Msg,
    '%y before 1900');
  Try1('%Y', 0);
  CheckStr('ValueError: strftime() requires year in [1; 9999]', Msg,
    'year 0');
  Try1('%Y', 10000);
  CheckStr('ValueError: strftime() requires year in [1; 9999]', Msg,
    'year 10000');
  Try1('%Q', 2000);
  CheckStr('ValueError: Invalid format string', Msg, 'a bad directive');
  Try1('%#d', 2000);
  CheckStr('1', Msg, '%#d');
end;
{$ENDIF}

{$IFDEF UNIX}
{ ---- clocks by number, signals ---- }

var
  SignalCount: Integer = 0;

procedure OnAlarm(Sig: cint); cdecl;
begin
  if Sig = SIGUSR1 then
    Inc(SignalCount);
end;

procedure StopSleep;
begin
  raise EPyRuntimeError.Create('stopped');
end;

type
  TKiller = class(TThread)
  protected
    procedure Execute; override;
  public
    Target: TThreadID;
  end;

function c_pthread_kill(Thread: TThreadID; Sig: cint): cint; cdecl;
  external 'c' name 'pthread_kill';

procedure TKiller.Execute;
begin
  PySleep(0.1);
  c_pthread_kill(Target, SIGUSR1);
end;

procedure TestSignals;
var
  Act, Old: SigActionRec;
  Killer: TKiller;
  Start, Taken: Int64;
  Msg: string;
begin
  Act := Default(SigActionRec);
  Old := Default(SigActionRec);
  Act.sa_handler := SigActionHandler(@OnAlarm);
  fpSigAction(SIGUSR1, @Act, @Old);
  try
    Killer := TKiller.Create(True);
    Killer.Target := GetCurrentThreadId;
    Start := MonotonicNs;
    Killer.Start;
    PySleep(0.4);
    Taken := MonotonicNs - Start;
    Killer.WaitFor;
    Killer.Free;
    Check((SignalCount = 1) and (Taken >= 390000000),
      'a sleep goes on after a signal');

    TimeCheckSignals := @StopSleep;
    Killer := TKiller.Create(True);
    Killer.Target := GetCurrentThreadId;
    Start := MonotonicNs;
    Killer.Start;
    Msg := '';
    try
      PySleep(20);
    except
      on E: Exception do
        Msg := ErrorText(E);
    end;
    Taken := MonotonicNs - Start;
    TimeCheckSignals := nil;
    Killer.WaitFor;
    Killer.Free;
    CheckStr('RuntimeError: stopped', Msg, 'the handler ends the sleep');
    Check(Taken < Int64(10000000000), 'the sleep ended early');
  finally
    fpSigAction(SIGUSR1, @Old, nil);
  end;
end;

procedure TestClockIds;
var
  Msg: string;
begin
  Check(Abs(ClockGetTime(CLOCK_REALTIME) - PyTime) < 5,
    'clock_gettime(CLOCK_REALTIME)');
  Check(Abs(ClockGetTimeNs(CLOCK_REALTIME) - PyTimeNs) < Int64(5000000000),
    'clock_gettime_ns(CLOCK_REALTIME)');
  Check((ClockGetRes(CLOCK_MONOTONIC) > 0) and
    (ClockGetRes(CLOCK_MONOTONIC) <= 1), 'clock_getres');
  Msg := '';
  try
    ClockGetTime(1234567);
  except
    on E: Exception do
      Msg := ErrorText(E);
  end;
  CheckStr('OSError: [Errno 22] Invalid argument', Msg,
    'clock_gettime of no clock');
  Msg := '';
  try
    { this clock cannot be set, whoever asks }
    ClockSetTime(CLOCK_MONOTONIC, 1.5);
  except
    on E: Exception do
      Msg := ErrorText(E);
  end;
  CheckStr('OSError: [Errno 22] Invalid argument', Msg,
    'clock_settime(CLOCK_MONOTONIC)');
  Msg := '';
  try
    ClockSetTime(CLOCK_REALTIME, NaN);
  except
    on E: Exception do
      Msg := ErrorText(E);
  end;
  CheckStr('ValueError: Invalid value NaN (not a number)', Msg,
    'clock_settime of NaN');
{$IFDEF LINUX}
  Check(Abs(ClockGetTime(PthreadGetCpuClockId(GetCurrentThreadId)) -
    ThreadTime) < 0.5, 'pthread_getcpuclockid');
{$ENDIF}
end;
{$ENDIF}

begin
  { before the goldens set TZ: the zone of this machine }
  TestNow;
  TestStructTime;
  TestGoldens;
  TestStrFTime;
  TestClocks;
  TestSleep;
{$IFDEF WINDOWS}
  TestWindows;
{$ENDIF}
{$IFDEF UNIX}
  TestClockIds;
  TestSignals;
{$ENDIF}
  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
