program test_mac_datetimex;

{ Console test runner for the mac_datetimex unit (Macintosh Pascal).
  Goldens mirror CPython datetime (see FPC DateTimeX tests).
  Build: fpc test_mac_datetimex.pas
  Exits 0 on success, 1 on failure. }

{$mode macpas}

uses mac_datetimex;

type
  TMsg = string[63];

var
  PassCount, FailCount: Integer;
  D, D2: mac_DateRec;
  T: mac_TimeRec;
  DT, DT2: mac_DateTimeRec;
  TD: mac_Timedelta;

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

  Check(mac_DateCreate(1, 1, 1, D), 'create min ok');
  Check(mac_DateOrdinal(D) = 1, 'ordinal min golden');
  Check(mac_DateWeekday(D) = 0, 'weekday epoch Monday golden');
  Check(mac_DateCreate(2000, 1, 1, D), 'create 2000 ok');
  Check(mac_DateOrdinal(D) = 730120, 'ordinal 2000 golden');
  Check(mac_DateWeekday(D) = 5, 'weekday 2000 Saturday golden');
  Check(mac_DateFromOrdinal(730120, D2), 'fromordinal ok');
  Check((D2.Year = 2000) and (D2.Month = 1) and (D2.Day = 1),
    'fromordinal golden');
  Check(mac_DateCreate(9999, 12, 31, D), 'create max ok');
  Check(mac_DateOrdinal(D) = 3652059, 'ordinal max golden');
  Check(not mac_DateCreate(2023, 2, 29, D), 'bad leap day fails');
  Check(mac_LastError = mac_DTErrRange, 'bad date error code');
  Check(not mac_DateCreate(2023, 13, 1, D), 'bad month fails');

  Check(mac_DateCreate(2023, 1, 1, D), 'create 2023 ok');
  Check(mac_DateIsoweekday(D) = 7, 'isoweekday Sunday golden');
  Check(mac_DateCreate(2023, 2, 3, D), 'create feb3 ok');
  Check(mac_DateDayOfYear(D) = 34, 'yday golden');
  Check(mac_DateIsoFormat(D) = '2023-02-03', 'isoformat golden');
  Check(mac_DateCreate(42, 1, 2, D), 'create year42 ok');
  Check(mac_DateIsoFormat(D) = '0042-01-02', 'isoformat pad golden');

  Check(mac_DateCreate(2023, 2, 28, D), 'create feb28 ok');
  Check(mac_DateAddDays(D, 1, D2), 'add days ok');
  Check((D2.Month = 3) and (D2.Day = 1), 'add days rollover golden');
  Check(mac_DateCreate(2024, 2, 28, D), 'create leap feb28 ok');
  mac_DateAddDays(D, 1, D2);
  Check((D2.Month = 2) and (D2.Day = 29), 'add days leap golden');
  Check(mac_DateCreate(2023, 3, 1, D), 'create mar1 ok');
  Check(mac_DateCreate(2023, 2, 28, D2), 'create feb28b ok');
  Check(mac_DateDiffDays(D, D2) = 1, 'diff days golden');

  { Timedelta normalization }
  Check(mac_TimedeltaMake(0, -1, 0, TD), 'timedelta neg ok');
  Check((TD.Days = -1) and (TD.Seconds = 86399) and
    (TD.Microseconds = 0), 'timedelta normalize negative golden');
  Check(mac_TimedeltaMake(0, 0, 1500000, TD), 'timedelta micros ok');
  Check((TD.Seconds = 1) and (TD.Microseconds = 500000),
    'timedelta normalize micros golden');
  Check(mac_TimedeltaMake(1, 3600, 0, TD), 'timedelta ok');
  Check(mac_TimedeltaTotalSeconds(TD) = 90000.0,
    'total_seconds golden');
  Check(mac_TimedeltaMake(0, 90, 0, TD), 'timedelta 90s ok');
  Check(mac_TimedeltaMulFloat(TD, 0.5, TD), 'timedelta mul float ok');
  Check(TD.Seconds = 45, 'timedelta mul float golden');

  { Datetime arithmetic }
  Check(mac_DateCreate(2023, 12, 31, D), 'create dec31 ok');
  Check(mac_TimeCreate(23, 0, 0, 0, T), 'create time ok');
  Check(mac_DateTimeCreate(D, T, DT), 'datetime create ok');
  Check(mac_TimedeltaMake(0, 7200, 0, TD), 'td 2h ok');
  Check(mac_DateTimeAdd(DT, TD, DT2), 'datetime add ok');
  Check(mac_DateTimeIsoFormat(DT2) = '2024-01-01T01:00:00',
    'datetime add golden');

  { ISO parse/format }
  Check(mac_DateTimeFromIsoFormat('2023-01-02 03:04:05', DT),
    'fromisoformat space ok');
  Check(mac_DateTimeIsoFormat(DT) = '2023-01-02T03:04:05',
    'fromisoformat golden');
  Check(mac_DateTimeFromIsoFormat('2023-01-02T03:04:05Z', DT),
    'fromisoformat Z ok');
  Check(mac_DateTimeIsoFormat(DT) = '2023-01-02T03:04:05+00:00',
    'fromisoformat Z golden');
  Check(mac_DateFromIsoFormat('20230203', D), 'date basic iso ok');
  Check((D.Year = 2023) and (D.Month = 2) and (D.Day = 3),
    'date basic iso golden');
  Check(not mac_DateTimeFromIsoFormat('hello', DT), 'bad iso fails');
  Check(mac_TimeCreate(3, 4, 5, 123456, T), 'time create ok');
  Check(mac_TimeIsoFormat(T) = '03:04:05.123456',
    'time isoformat golden');

  { strftime }
  Check(mac_DateCreate(2023, 2, 3, D), 'create for fmt ok');
  Check(mac_TimeCreate(4, 5, 6, 0, T), 'time for fmt ok');
  Check(mac_DateTimeCreate(D, T, DT), 'dt for fmt ok');
  Check(mac_DateTimeFormat(DT, '%Y-%m-%d %H:%M:%S %A %B %j %p %I') =
    '2023-02-03 04:05:06 Friday February 034 AM 04',
    'strftime golden');
  Check(mac_DateTimeFormat(DT, '%U %W %V %G %u %w %C') =
    '05 05 05 2023 5 5 20', 'strftime week codes golden');

  { strptime }
  Check(mac_DateTimeParse('2023-02-03 04:05:06', '%Y-%m-%d %H:%M:%S', DT),
    'strptime ok');
  Check(mac_DateTimeIsoFormat(DT) = '2023-02-03T04:05:06',
    'strptime golden');
  Check(mac_DateTimeParse('2023 01 3', '%Y %U %w', DT), 'strptime U ok');
  Check(mac_DateTimeIsoFormat(DT) = '2023-01-04T00:00:00',
    'strptime U golden');
  Check(mac_DateTimeParse('2020 01 1', '%G %V %u', DT), 'strptime ISO ok');
  Check(mac_DateTimeIsoFormat(DT) = '2019-12-30T00:00:00',
    'strptime ISO golden');
  Check(mac_DateTimeParse('11:30 PM', '%I:%M %p', DT), 'strptime PM ok');
  Check(DT.Time.Hour = 23, 'strptime PM golden');
  Check(not mac_DateTimeParse('2023/02/03', '%Y-%m-%d', DT),
    'strptime mismatch fails');
  Check(mac_LastError = mac_DTErrMismatch, 'strptime error code');

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
