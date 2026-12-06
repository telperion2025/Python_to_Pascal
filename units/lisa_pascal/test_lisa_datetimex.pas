program test_lisa_datetimex;

{ Console test runner for the lisa_datetimex unit (Lisa Pascal).
  Goldens mirror CPython datetime (see FPC DateTimeX tests).
  NOT built in the verification environment (no Lisa
  toolchain); kept for the target. Exits 0 on success,
  1 on failure. }


uses lisa_datetimex;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  D, D2: lisa_DateRec;
  T: lisa_TimeRec;
  DT, DT2: lisa_DateTimeRec;
  TD: lisa_Timedelta;

procedure Check(Cond: Boolean; Msg: TMsg);
begin
  if Cond then
    PassCount := PassCount + 1
  else
  begin
    FailCount := FailCount + 1;
    WriteLn('FAIL: ', Msg);
  end;
end;

begin
  PassCount := 0;
  FailCount := 0;

  Check(lisa_DateCreate(1, 1, 1, D), 'create min ok');
  Check(lisa_DateOrdinal(D) = 1, 'ordinal min golden');
  Check(lisa_DateWeekday(D) = 0, 'weekday epoch Monday golden');
  Check(lisa_DateCreate(2000, 1, 1, D), 'create 2000 ok');
  Check(lisa_DateOrdinal(D) = 730120, 'ordinal 2000 golden');
  Check(lisa_DateWeekday(D) = 5, 'weekday 2000 Saturday golden');
  Check(lisa_DateFromOrdinal(730120, D2), 'fromordinal ok');
  Check((D2.Year = 2000) and (D2.Month = 1) and (D2.Day = 1),
    'fromordinal golden');
  Check(lisa_DateCreate(9999, 12, 31, D), 'create max ok');
  Check(lisa_DateOrdinal(D) = 3652059, 'ordinal max golden');
  Check(not lisa_DateCreate(2023, 2, 29, D), 'bad leap day fails');
  Check(lisa_LastError = lisa_DTErrRange, 'bad date error code');
  Check(not lisa_DateCreate(2023, 13, 1, D), 'bad month fails');

  Check(lisa_DateCreate(2023, 1, 1, D), 'create 2023 ok');
  Check(lisa_DateIsoweekday(D) = 7, 'isoweekday Sunday golden');
  Check(lisa_DateCreate(2023, 2, 3, D), 'create feb3 ok');
  Check(lisa_DateDayOfYear(D) = 34, 'yday golden');
  Check(lisa_DateIsoFormat(D) = '2023-02-03', 'isoformat golden');
  Check(lisa_DateCreate(42, 1, 2, D), 'create year42 ok');
  Check(lisa_DateIsoFormat(D) = '0042-01-02', 'isoformat pad golden');

  Check(lisa_DateCreate(2023, 2, 28, D), 'create feb28 ok');
  Check(lisa_DateAddDays(D, 1, D2), 'add days ok');
  Check((D2.Month = 3) and (D2.Day = 1), 'add days rollover golden');
  Check(lisa_DateCreate(2024, 2, 28, D), 'create leap feb28 ok');
  lisa_DateAddDays(D, 1, D2);
  Check((D2.Month = 2) and (D2.Day = 29), 'add days leap golden');
  Check(lisa_DateCreate(2023, 3, 1, D), 'create mar1 ok');
  Check(lisa_DateCreate(2023, 2, 28, D2), 'create feb28b ok');
  Check(lisa_DateDiffDays(D, D2) = 1, 'diff days golden');

  { Timedelta normalization }
  Check(lisa_TimedeltaMake(0, -1, 0, TD), 'timedelta neg ok');
  Check((TD.Days = -1) and (TD.Seconds = 86399) and
    (TD.Microseconds = 0), 'timedelta normalize negative golden');
  Check(lisa_TimedeltaMake(0, 0, 1500000, TD), 'timedelta micros ok');
  Check((TD.Seconds = 1) and (TD.Microseconds = 500000),
    'timedelta normalize micros golden');
  Check(lisa_TimedeltaMake(1, 3600, 0, TD), 'timedelta ok');
  Check(lisa_TimedeltaTotalSeconds(TD) = 90000.0,
    'total_seconds golden');
  Check(lisa_TimedeltaMake(0, 90, 0, TD), 'timedelta 90s ok');
  Check(lisa_TimedeltaMulFloat(TD, 0.5, TD), 'timedelta mul float ok');
  Check(TD.Seconds = 45, 'timedelta mul float golden');

  { Datetime arithmetic }
  Check(lisa_DateCreate(2023, 12, 31, D), 'create dec31 ok');
  Check(lisa_TimeCreate(23, 0, 0, 0, T), 'create time ok');
  Check(lisa_DateTimeCreate(D, T, DT), 'datetime create ok');
  Check(lisa_TimedeltaMake(0, 7200, 0, TD), 'td 2h ok');
  Check(lisa_DateTimeAdd(DT, TD, DT2), 'datetime add ok');
  Check(lisa_DateTimeIsoFormat(DT2) = '2024-01-01T01:00:00',
    'datetime add golden');

  { ISO parse/format }
  Check(lisa_DateTimeFromIsoFormat('2023-01-02 03:04:05', DT),
    'fromisoformat space ok');
  Check(lisa_DateTimeIsoFormat(DT) = '2023-01-02T03:04:05',
    'fromisoformat golden');
  Check(lisa_DateTimeFromIsoFormat('2023-01-02T03:04:05Z', DT),
    'fromisoformat Z ok');
  Check(lisa_DateTimeIsoFormat(DT) = '2023-01-02T03:04:05+00:00',
    'fromisoformat Z golden');
  Check(lisa_DateFromIsoFormat('20230203', D), 'date basic iso ok');
  Check((D.Year = 2023) and (D.Month = 2) and (D.Day = 3),
    'date basic iso golden');
  Check(not lisa_DateTimeFromIsoFormat('hello', DT), 'bad iso fails');
  Check(lisa_TimeCreate(3, 4, 5, 123456, T), 'time create ok');
  Check(lisa_TimeIsoFormat(T) = '03:04:05.123456',
    'time isoformat golden');

  { strftime }
  Check(lisa_DateCreate(2023, 2, 3, D), 'create for fmt ok');
  Check(lisa_TimeCreate(4, 5, 6, 0, T), 'time for fmt ok');
  Check(lisa_DateTimeCreate(D, T, DT), 'dt for fmt ok');
  Check(lisa_DateTimeFormat(DT, '%Y-%m-%d %H:%M:%S %A %B %j %p %I') =
    '2023-02-03 04:05:06 Friday February 034 AM 04',
    'strftime golden');
  Check(lisa_DateTimeFormat(DT, '%U %W %V %G %u %w %C') =
    '05 05 05 2023 5 5 20', 'strftime week codes golden');

  { strptime }
  Check(lisa_DateTimeParse('2023-02-03 04:05:06', '%Y-%m-%d %H:%M:%S', DT),
    'strptime ok');
  Check(lisa_DateTimeIsoFormat(DT) = '2023-02-03T04:05:06',
    'strptime golden');
  Check(lisa_DateTimeParse('2023 01 3', '%Y %U %w', DT), 'strptime U ok');
  Check(lisa_DateTimeIsoFormat(DT) = '2023-01-04T00:00:00',
    'strptime U golden');
  Check(lisa_DateTimeParse('2020 01 1', '%G %V %u', DT), 'strptime ISO ok');
  Check(lisa_DateTimeIsoFormat(DT) = '2019-12-30T00:00:00',
    'strptime ISO golden');
  Check(lisa_DateTimeParse('11:30 PM', '%I:%M %p', DT), 'strptime PM ok');
  Check(DT.Time.Hour = 23, 'strptime PM golden');
  Check(not lisa_DateTimeParse('2023/02/03', '%Y-%m-%d', DT),
    'strptime mismatch fails');
  Check(lisa_LastError = lisa_DTErrMismatch, 'strptime error code');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
