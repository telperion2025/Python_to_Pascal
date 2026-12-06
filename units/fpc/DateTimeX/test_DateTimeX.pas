program test_DateTimeX;

{ Console test runner for the DateTimeX unit.
  Golden values were generated from real CPython 3.12 (datetime) on
  2026-12-06. Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}

uses
  SysUtils, DateTimeX;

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

procedure CheckStr(const Expected, Actual: string;
  const What: string);
begin
  Check(Expected = Actual, What +
    Format(' (expected [%s], got [%s])', [Expected, Actual]));
end;

function S(const DT: TDateTimeRec): string;
begin
  Result := DateTimeIsoFormat(DT);
end;

var
  D: TDateRec;
  DT: TDateTimeRec;
  TD: TTimedelta;

begin
  PassCount := 0;
  FailCount := 0;

  // Ordinals / weekday goldens
  Check(DateOrdinal(DateCreate(1, 1, 1)) = 1, 'ordinal min golden');
  Check(DateOrdinal(DateCreate(2000, 1, 1)) = 730120, 'ordinal 2000 golden');
  Check(DateOrdinal(DateCreate(9999, 12, 31)) = 3652059, 'ordinal max golden');
  D := DateFromOrdinal(730120);
  Check((D.Year = 2000) and (D.Month = 1) and (D.Day = 1),
    'fromordinal golden');
  Check(DateWeekday(DateCreate(1, 1, 1)) = 0, 'weekday epoch Monday golden');
  Check(DateWeekday(DateCreate(2000, 1, 1)) = 5, 'weekday 2000-01-01 Saturday golden');
  Check(DateIsoweekday(DateCreate(2023, 1, 1)) = 7, 'isoweekday Sunday golden');
  Check(DateDayOfYear(DateCreate(2023, 2, 3)) = 34, 'yday golden');
  Check(DateIsoFormat(DateCreate(42, 1, 2)) = '0042-01-02',
    'date isoformat zero-pad golden');
  Check(DateDiffDays(DateCreate(2023, 3, 1), DateCreate(2023, 2, 28)) = 1,
    'date diff golden');
  D := DateAddDays(DateCreate(2023, 2, 28), 1);
  Check((D.Month = 3) and (D.Day = 1), 'add days month rollover golden');
  D := DateAddDays(DateCreate(2024, 2, 28), 1);
  Check((D.Month = 2) and (D.Day = 29), 'add days leap golden');

  // Timedelta goldens
  TD := TimedeltaMake(0, -1, 0);
  Check((TD.Days = -1) and (TD.Seconds = 86399) and
    (TD.Microseconds = 0), 'timedelta normalize negative golden');
  TD := TimedeltaMake(0, 0, 1500000);
  Check((TD.Seconds = 1) and (TD.Microseconds = 500000),
    'timedelta normalize micros golden');
  Check(TimedeltaTotalSeconds(TimedeltaMake(1, 3600, 0)) = 90000.0,
    'total_seconds golden');
  Check(TimedeltaToString(TimedeltaMake(1, 3600, 0)) = '1 day, 1:00:00',
    'timedelta str golden');
  Check(TimedeltaToString(TimedeltaMake(0, 90, 0)) = '0:01:30',
    'timedelta str 90s golden');
  Check(Format('%s', [TimedeltaToString(TimedeltaMulInt(
    TimedeltaMake(1, 0, 0), 3))]) = '3 days, 0:00:00',
    'timedelta mul int golden');
  TD := TimedeltaMulFloat(TimedeltaMake(0, 90, 0), 0.5);
  Check((TD.Seconds = 45) and (TD.Microseconds = 0),
    'timedelta mul float golden');
  TD := TimedeltaDivFloat(TimedeltaMake(0, 90, 0), 2.0);
  Check(TD.Seconds = 45, 'timedelta div float golden');
  Check(TimedeltaCompare(TimedeltaMake(0, -1, 0),
    TimedeltaMake(0, 0, 0)) = -1, 'timedelta compare golden');

  // Datetime arithmetic / tz goldens
  DT := DateTimeAddTimedelta(DateTimeCreate(2023, 12, 31, 23, 0, 0),
    TimedeltaMake(0, 7200, 0));
  Check(S(DT) = '2024-01-01T01:00:00', 'datetime add golden');
  TD := DateTimeDiff(DateTimeCreate(2023, 1, 2, 0, 0, 0),
    DateTimeCreate(2023, 1, 1, 0, 0, 0));
  Check((TD.Days = 1) and (TD.Seconds = 0), 'datetime diff golden');
  DT := DateTimeToUtc(DateTimeWithOffset(2023, 1, 2, 3, 0, 0, 0, 7200));
  Check(S(DT) = '2023-01-02T01:00:00+00:00', 'astimezone utc golden');

  // ISO format/parse goldens
  Check(S(DateTimeCreate(2023, 1, 2, 3, 4, 5, 123456)) =
    '2023-01-02T03:04:05.123456', 'datetime isoformat golden');
  Check(S(DateTimeWithOffset(2023, 1, 2, 3, 4, 5, 0, 0)) =
    '2023-01-02T03:04:05+00:00', 'datetime isoformat utc golden');
  Check(S(DateTimeFromIsoFormat('2023-01-02 03:04:05')) =
    '2023-01-02T03:04:05', 'fromisoformat space separator golden');
  Check(S(DateTimeFromIsoFormat('2023-01-02T03:04:05Z')) =
    '2023-01-02T03:04:05+00:00', 'fromisoformat Z golden');
  D := DateFromIsoFormat('20230203');
  Check((D.Year = 2023) and (D.Month = 2) and (D.Day = 3),
    'date fromisoformat basic golden');
  Check(TimeIsoFormat(TimeCreate(3, 4, 5, 123456)) = '03:04:05.123456',
    'time isoformat golden');
  Check(TimeIsoFormat(TimeCreate(3, 4, 0, 0)) = '03:04:00',
    'time isoformat zero seconds golden');

  // strftime / strptime goldens
  CheckStr('2023-02-03 04:05:06 Friday February 034 AM 04',
    DateTimeFormat(DateTimeCreate(2023, 2, 3, 4, 5, 6), 
      '%Y-%m-%d %H:%M:%S %A %B %j %p %I'),
    'strftime golden') ;
  Check(DateFormat(DateCreate(42, 1, 2), '%Y') = '0042',
    'strftime year pad golden');
  DT := DateTimeParse('2023-02-03 04:05:06', '%Y-%m-%d %H:%M:%S');
  Check(S(DT) = '2023-02-03T04:05:06', 'strptime basic golden');
  DT := DateTimeParse('04:05:06.25', '%H:%M:%S.%f');
  Check(DT.Time.Microsecond = 250000, 'strptime fractional golden');
  DT := DateTimeParse('11:30 PM', '%I:%M %p');
  Check(DT.Time.Hour = 23, 'strptime PM golden');
  DT := DateTimeParse('2023-034', '%Y-%j');
  Check(S(DT) = '2023-02-03T00:00:00', 'strptime yday golden');

  // === Errors ===

  try
    DateCreate(2023, 13, 1);
    Check(False, 'bad month raises (no exception)');
  except
    on E: EDateTimeError do
      Check(E.Message = 'month must be in 1..12, not 13',
        'bad month raises');
  end;
  try
    DateCreate(2023, 2, 29);
    Check(False, 'bad day raises (no exception)');
  except
    on E: EDateTimeError do
      Check(E.Message =
        'day 29 must be in range 1..28 for month 2 in year 2023',
        'bad day raises');
  end;
  try
    DateCreate(0, 1, 1);
    Check(False, 'bad year raises (no exception)');
  except
    on E: EDateTimeError do
      Check(E.Message = 'year must be in 1..9999, not 0',
        'bad year raises');
  end;
  try
    TimeCreate(24, 0, 0, 0);
    Check(False, 'bad hour raises (no exception)');
  except
    on E: EDateTimeError do
      Check(E.Message = 'hour must be in 0..23, not 24',
        'bad hour raises');
  end;
  try
    TimedeltaMake(1000000000, 0, 0);
    Check(False, 'timedelta overflow raises (no exception)');
  except
    on E: EDateTimeError do
      Check(E.Message =
        'days=1000000000; must have magnitude <= 999999999',
        'timedelta overflow raises');
  end;
  try
    DateFromIsoFormat('2023-13-01');
    Check(False, 'iso bad month raises (no exception)');
  except
    on E: EDateTimeError do
      Check(E.Message = 'month must be in 1..12, not 13',
        'iso bad month raises');
  end;
  try
    DateTimeFromIsoFormat('hello');
    Check(False, 'iso bad raises (no exception)');
  except
    on E: EDateTimeError do
      Check(E.Message = 'Invalid isoformat string: ''hello''',
        'iso bad raises');
  end;
  try
    DateTimeParse('2023/02/03', '%Y-%m-%d');
    Check(False, 'strptime mismatch raises (no exception)');
  except
    on E: EDateTimeError do
      Check(E.Message =
        'time data ''2023/02/03'' does not match format ''%Y-%m-%d''',
        'strptime mismatch raises');
  end;
  try
    TimezoneOffsetSeconds(90000);
    Check(False, 'timezone offset raises (no exception)');
  except
    on E: EDateTimeError do
      Check(True, 'timezone offset raises');
  end;
  try
    DateAddDays(DateCreate(9999, 12, 31), 1);
    Check(False, 'date overflow raises (no exception)');
  except
    on E: EDateTimeError do
      Check(E.Message = 'result out of range', 'date overflow raises');
  end;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
