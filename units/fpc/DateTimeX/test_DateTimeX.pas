program test_DateTimeX;

{ Console test runner for the DateTimeX unit.
  Golden values were generated from real CPython 3.12 (datetime) on
  2026-12-06; datetime_goldens.inc holds 4000 more recorded from
  CPython 3.12.13 by src/datetime_goldens.py (2026-12-20).
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, DateTimeX, Json;

{$I datetime_goldens.inc}
{$I strftime_goldens.inc}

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

{ ---- CPython goldens (src/datetime_goldens.py) ---- }

function DtField(const S: string; Index: Integer; Sep: Char): string;
var
  I, N, Start: Integer;
begin
  N := 0;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      if N = Index then
        Exit(Copy(S, Start, I - Start));
      Inc(N);
      Start := I + 1;
    end;
  Result := '';
end;

function DtFieldCount(const S: string; Sep: Char): Integer;
var
  I: Integer;
begin
  Result := 1;
  for I := 1 to Length(S) do
    if S[I] = Sep then
      Inc(Result);
end;

function DtInt(const S: string; Index: Integer): Int64;
begin
  Result := StrToInt64(DtField(S, Index, ','));
end;

function DtParseDT(const S: string): TDateTimeRec;
begin
  if DtFieldCount(S, ',') = 8 then
    Result := DateTimeWithOffset(DtInt(S, 0), DtInt(S, 1), DtInt(S, 2),
      DtInt(S, 3), DtInt(S, 4), DtInt(S, 5), DtInt(S, 6), DtInt(S, 7))
  else
    Result := DateTimeCreate(DtInt(S, 0), DtInt(S, 1), DtInt(S, 2),
      DtInt(S, 3), DtInt(S, 4), DtInt(S, 5), DtInt(S, 6));
end;

function DtParseDate(const S: string): TDateRec;
begin
  Result := DateCreate(DtInt(S, 0), DtInt(S, 1), DtInt(S, 2));
end;

function DtParseTD(const S: string): TTimedelta;
begin
  Result := TimedeltaMake(DtInt(S, 0), DtInt(S, 1), DtInt(S, 2));
end;

function DtHexFloat(const S: string): Double;
var
  Bits: QWord;
begin
  Bits := QWord(StrToInt64('$' + S));
  Move(Bits, Result, SizeOf(Result));
end;

function DtRun(const Op: string): string;
var
  Name, A1, A2: string;
  D: TDateRec;
  DT: TDateTimeRec;
  Parts: string;
  IY, IW, ID: Integer;
  TT: TTimeRec;
  TzFlag: Boolean;
  TzUs: Int64;
begin
  Name := DtField(Op, 0, #1);
  A1 := DtField(Op, 1, #1);
  A2 := DtField(Op, 2, #1);
  if Name = 'date' then
    Result := DateIsoFormat(DateCreate(StrToInt(A1), StrToInt(A2),
      StrToInt(DtField(Op, 3, #1))))
  else if Name = 'dt' then
    Result := DateTimeIsoFormat(DateTimeCreate(StrToInt(A1),
      StrToInt(A2), StrToInt(DtField(Op, 3, #1)),
      StrToInt(DtField(Op, 4, #1)), StrToInt(DtField(Op, 5, #1)),
      StrToInt(DtField(Op, 6, #1)), StrToInt(DtField(Op, 7, #1))))
  else if Name = 'cal' then
  begin
    D := DateCreate(StrToInt(A1), StrToInt(A2),
      StrToInt(DtField(Op, 3, #1)));
    Parts := DateFormat(D, '%G %V %u');
    Result := Format('%d,%d,%d,%d,%d-%d-%d', [DateOrdinal(D),
      DateWeekday(D), DateIsoweekday(D), DateDayOfYear(D),
      StrToInt(DtField(Parts, 0, ' ')), StrToInt(DtField(Parts, 1, ' ')),
      StrToInt(DtField(Parts, 2, ' '))]);
  end
  else if Name = 'ford' then
    Result := DateIsoFormat(DateFromOrdinal(StrToInt(A1)))
  else if Name = 'addd' then
    Result := DateIsoFormat(DateAddDays(DateCreate(StrToInt(A1),
      StrToInt(A2), StrToInt(DtField(Op, 3, #1))),
      StrToInt64(DtField(Op, 4, #1))))
  else if Name = 'ddiff' then
    Result := IntToStr(DateDiffDays(DtParseDate(A1), DtParseDate(A2)))
  else if Name = 'diso' then
    Result := DateIsoFormat(DateFromIsoFormat(A1))
  else if Name = 'dtiso' then
    Result := DateTimeIsoFormat(DateTimeFromIsoFormat(A1))
  else if Name = 'dtadd' then
    Result := DateTimeIsoFormat(DateTimeAddTimedelta(DtParseDT(A1),
      DtParseTD(A2)))
  else if Name = 'dtsub' then
    Result := DateTimeIsoFormat(DateTimeSubTimedelta(DtParseDT(A1),
      DtParseTD(A2)))
  else if Name = 'dtdiff' then
    Result := TimedeltaToString(DateTimeDiff(DtParseDT(A1),
      DtParseDT(A2)))
  else if Name = 'utc' then
    Result := DateTimeIsoFormat(DateTimeToUtc(DtParseDT(A1)))
  else if Name = 'off' then
    Result := DateTimeIsoFormat(DateTimeWithOffset(2000, 1, 1, 0, 0, 0,
      0, StrToInt(A1)))
  else if Name = 'td' then
    Result := TimedeltaToString(DtParseTD(A1))
  else if Name = 'tdmul' then
    Result := TimedeltaToString(TimedeltaMulInt(DtParseTD(A1),
      StrToInt64(A2)))
  else if Name = 'tdmulf' then
    Result := TimedeltaToString(TimedeltaMulFloat(DtParseTD(A1),
      DtHexFloat(A2)))
  else if Name = 'tddivf' then
    Result := TimedeltaToString(TimedeltaDivFloat(DtParseTD(A1),
      DtHexFloat(A2)))
  else if Name = 'tdtot' then
    Result := PythonFloatRepr(TimedeltaTotalSeconds(DtParseTD(A1)))
  else if Name = 'tdadd' then
    Result := TimedeltaToString(TimedeltaAdd(DtParseTD(A1),
      DtParseTD(A2)))
  else if Name = 'tdsub' then
    Result := TimedeltaToString(TimedeltaSub(DtParseTD(A1),
      DtParseTD(A2)))
  else if Name = 'tdneg' then
    Result := TimedeltaToString(TimedeltaNeg(DtParseTD(A1)))
  else if Name = 'tdabs' then
    Result := TimedeltaToString(TimedeltaAbs(DtParseTD(A1)))
  else if Name = 'tdcmp' then
    Result := IntToStr(TimedeltaCompare(DtParseTD(A1), DtParseTD(A2)))
  else if Name = 'ftime' then
    Result := DateTimeFormat(DtParseDT(A1), A2)
  else if Name = 'fdate' then
    Result := DateFormat(DtParseDate(A1), A2)
  else if Name = 'ptime' then
    Result := DateTimeIsoFormat(DateTimeParse(A1, A2))
  else if Name = 'fromisocal' then
    Result := DateIsoFormat(DateFromIsoCalendar(StrToInt(A1),
      StrToInt(A2), StrToInt(DtField(Op, 3, #1))))
  else if Name = 'isocal' then
  begin
    DateIsoCalendar(DtParseDate(A1), IY, IW, ID);
    Result := Format('%d,%d,%d', [IY, IW, ID]);
  end
  else if Name = 'ctime' then
    Result := DateTimeCtime(DtParseDT(A1))
  else if Name = 'combine' then
  begin
    DT := DtParseDT(A1);
    if DT.HasTz then
      Result := DateTimeIsoFormat(DateTimeCombineWithOffset(DT.Date,
        DT.Time, DT.OffsetSeconds))
    else
      Result := DateTimeIsoFormat(DateTimeCombine(DT.Date, DT.Time));
  end
  else if Name = 'ts' then
    Result := PythonFloatRepr(DateTimeTimestamp(DtParseDT(A1)))
  else if Name = 'fromts' then
    Result := DateTimeIsoFormat(DateTimeFromTimestamp(DtHexFloat(A1),
      StrToInt(A2)))
  else if Name = 'tiso' then
  begin
    TT := TimeFromIsoFormat(A1, TzFlag, TzUs);
    Result := TimeIsoFormat(TT);
    if TzFlag then
    begin
      DT := DateTimeCreate(2000, 1, 1, 0, 0, 0);
      DT.HasTz := True;
      DT.OffsetSeconds := Integer(TzUs div 1000000);
      DT.OffsetMicroseconds := Integer(TzUs mod 1000000);
      Parts := DateTimeIsoFormat(DT);
      Result := Result + Copy(Parts, Length('2000-01-01T00:00:00') + 1,
        MaxInt);
    end;
  end
  else if Name = 'utcfromts' then
    Result := DateTimeIsoFormat(DateTimeUtcFromTimestamp(DtHexFloat(A1)))
  else
    Result := 'unknown op ' + Name;
end;

procedure TestGoldens;
var
  N: Integer;
  Got: string;
begin
  for N := 0 to DtGoldenCount - 1 do
  begin
    try
      Got := DtRun(DtGoldenOps[N]);
    except
      on E: EDateTimeError do
        Got := 'ERR ' + E.Message;
      on E: Exception do
        Got := 'EXC ' + E.ClassName + ': ' + E.Message;
    end;
    if Got <> DtGoldenExpected[N] then
      Check(False, Format('golden %d %s (expected [%s], got [%s])',
        [N, StringReplace(DtGoldenOps[N], #1, ' ', [rfReplaceAll]),
         DtGoldenExpected[N], Got]))
    else
      Check(True, '');
  end;
end;

{ ---- clock-backed API with a fixed clock (values from CPython) ---- }

var
  FakeUtcUs: Int64;

procedure FakeClock(out UtcMicroseconds: Int64;
  out LocalOffsetSeconds: Integer);
begin
  UtcMicroseconds := FakeUtcUs;
  LocalOffsetSeconds := 7200;
end;

procedure TestClock;
var
  RealNow: TDateTimeRec;
begin
  DateTimeClockHook := @FakeClock;
  FakeUtcUs := 1766223000123456;
  CheckStr('2025-12-20T09:30:00.123456', DateTimeIsoFormat(DateTimeUtcNow),
    'utcnow fake clock');
  CheckStr('2025-12-20T11:30:00.123456', DateTimeIsoFormat(DateTimeNow),
    'now fake clock');
  CheckStr('2025-12-20T05:00:00.123456-04:30',
    DateTimeIsoFormat(DateTimeNowWithOffset(-16200)),
    'now(tz) fake clock');
  CheckStr('2025-12-20', DateIsoFormat(DateToday), 'today fake clock');
  FakeUtcUs := -1;
  CheckStr('1969-12-31T23:59:59.999999',
    DateTimeIsoFormat(DateTimeUtcNow), 'utcnow before epoch');
  DateTimeClockHook := nil;
  RealNow := DateTimeUtcNow;
  Check((RealNow.Date.Year >= 2025) and (RealNow.Date.Year <= 9999),
    'utcnow real clock plausible');
  try
    DateTimeTimestamp(DateTimeCreate(2000, 1, 1, 0, 0, 0));
    Check(False, 'naive timestamp raises (no exception)');
  except
    on E: EDateTimeError do
      Check(True, '');
  end;
end;

function S(const DT: TDateTimeRec): string;
begin
  Result := DateTimeIsoFormat(DT);
end;

var
  D: TDateRec;
  DT: TDateTimeRec;
  TD: TTimedelta;

{ glibc's flags, widths and modifiers (src/datetimelocal_goldens.py) }
procedure TestStrftimeFlags;
var
  I: Integer;
  Got: string;
begin
  for I := 0 to StrftimeFlagCount - 1 do
  begin
    Got := DateTimeFormat(DtParseDT(DtField(StrftimeFlagOps[I], 0, #1)),
      DtField(StrftimeFlagOps[I], 1, #1));
    if Length(Got) > 200 then
      Got := 'LEN ' + IntToStr(Length(Got));
    CheckStr(StrftimeFlagExpected[I], Got, 'strftime ' +
      StringReplace(StrftimeFlagOps[I], #1, ' ', []));
  end;
end;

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
  Check(DateFormat(DateCreate(42, 1, 2), '%Y') = '42',
    'strftime year pad golden');
  DT := DateTimeParse('2023-02-03 04:05:06', '%Y-%m-%d %H:%M:%S');
  Check(S(DT) = '2023-02-03T04:05:06', 'strptime basic golden');
  DT := DateTimeParse('04:05:06.25', '%H:%M:%S.%f');
  Check(DT.Time.Microsecond = 250000, 'strptime fractional golden');
  DT := DateTimeParse('11:30 PM', '%I:%M %p');
  Check(DT.Time.Hour = 23, 'strptime PM golden');
  DT := DateTimeParse('2023-034', '%Y-%j');
  Check(S(DT) = '2023-02-03T00:00:00', 'strptime yday golden');

  // Week-code parse goldens (CPython _strptime behaviour)
  Check(S(DateTimeParse('2023 00 0', '%Y %U %w')) =
    '2023-01-01T00:00:00', 'strptime %U week0 sunday golden');
  Check(S(DateTimeParse('2023 01 3', '%Y %U %w')) =
    '2023-01-04T00:00:00', 'strptime %U week1 wednesday golden');
  Check(S(DateTimeParse('2023 52 6', '%Y %U %w')) =
    '2023-12-30T00:00:00', 'strptime %U week52 saturday golden');
  Check(S(DateTimeParse('2022 00 0', '%Y %U %w')) =
    '2021-12-26T00:00:00', 'strptime %U week0 previous year golden');
  Check(S(DateTimeParse('2022 01 6', '%Y %U %w')) =
    '2022-01-08T00:00:00', 'strptime %U week1 saturday golden');
  Check(S(DateTimeParse('2023 00 1', '%Y %W %w')) =
    '2022-12-26T00:00:00', 'strptime %W week0 previous year golden');
  Check(S(DateTimeParse('2023 01 1', '%Y %W %w')) =
    '2023-01-02T00:00:00', 'strptime %W week1 monday golden');
  Check(S(DateTimeParse('2023 01 0', '%Y %W %w')) =
    '2023-01-08T00:00:00', 'strptime %W week1 sunday golden');
  Check(S(DateTimeParse('2020 01 1', '%G %V %u')) =
    '2019-12-30T00:00:00', 'strptime ISO 2020-W01 golden');
  Check(S(DateTimeParse('2022 52 7', '%G %V %u')) =
    '2023-01-01T00:00:00', 'strptime ISO spill golden');
  Check(S(DateTimeParse('Thursday 2023 01', '%A %G %V')) =
    '2023-01-05T00:00:00', 'strptime ISO weekday name golden');
  Check(S(DateTimeParse('2023 01', '%Y %U')) =
    '2023-01-01T00:00:00', 'strptime week w/o weekday defaults golden');
  Check(DateFormat(DateCreate(2023, 1, 1), '%U %W %V %G %u %w %C') =
    '01 00 52 2022 7 0 20', 'strftime week codes golden');
  Check(DateFormat(DateCreate(2019, 12, 30), '%U %W %V %G %u %w %C') =
    '52 52 01 2020 1 1 20', 'strftime ISO week1 golden');
  Check(DateFormat(DateCreate(2020, 12, 31), '%U %W %V %G %u %w %C') =
    '52 52 53 2020 4 4 20', 'strftime ISO week53 golden');

  // === Errors ===

  try
    DateCreate(2023, 13, 1);
    Check(False, 'bad month raises (no exception)');
  except
    on E: EDateTimeError do
      Check(E.Message = 'month must be in 1..12',
        'bad month raises');
  end;
  try
    DateCreate(2023, 2, 29);
    Check(False, 'bad day raises (no exception)');
  except
    on E: EDateTimeError do
      Check(E.Message = 'day is out of range for month',
        'bad day raises');
  end;
  try
    DateCreate(0, 1, 1);
    Check(False, 'bad year raises (no exception)');
  except
    on E: EDateTimeError do
      Check(E.Message = 'year 0 is out of range',
        'bad year raises');
  end;
  try
    TimeCreate(24, 0, 0, 0);
    Check(False, 'bad hour raises (no exception)');
  except
    on E: EDateTimeError do
      Check(E.Message = 'hour must be in 0..23',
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
      Check(E.Message = 'month must be in 1..12',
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
    DateTimeParse('20', '%C');
    Check(False, 'percent C bad directive raises (no exception)');
  except
    on E: EDateTimeError do
      Check(E.Message =
        '''C'' is a bad directive in format ''%C''',
        'percent C bad directive raises');
  end;
  try
    DateTimeParse('2023 01', '%G %V');
    Check(False, 'ISO missing weekday raises (no exception)');
  except
    on E: EDateTimeError do
      Check(E.Message =
        'ISO year directive ''%G'' must be used with the ISO week ' +
        'directive ''%V'' and a weekday directive ' +
        '(''%A'', ''%a'', ''%w'', or ''%u'').',
        'ISO missing weekday raises');
  end;
  try
    DateTimeParse('2021 53 1', '%G %V %u');
    Check(False, 'ISO invalid week raises (no exception)');
  except
    on E: EDateTimeError do
      Check(E.Message = 'Invalid week: 53', 'ISO invalid week raises');
  end;
  try
    DateTimeParse('2023 01 1', '%Y %V %u');
    Check(False, 'ISO with %Y raises (no exception)');
  except
    on E: EDateTimeError do
      Check(E.Message =
        'ISO week directive ''%V'' is incompatible with the year ' +
        'directive ''%Y''. Use the ISO year ''%G'' instead.',
        'ISO with %Y raises');
  end;
  try
    DateAddDays(DateCreate(9999, 12, 31), 1);
    Check(False, 'date overflow raises (no exception)');
  except
    on E: EDateTimeError do
      Check(E.Message = 'date value out of range',
        'date overflow raises');
  end;

  { repr() of the constants in CPython }
  Check((DateTimeX.MinYear = 1) and (DateTimeX.MaxYear = 9999), 'MINYEAR');
  Check(DateTimeX.DateIsoFormat(DateTimeX.DateMin) = '0001-01-01',
    'date.min');
  Check(DateTimeX.DateIsoFormat(DateTimeX.DateMax) = '9999-12-31',
    'date.max');
  Check(DateTimeX.TimeIsoFormat(DateTimeX.TimeMin) = '00:00:00',
    'time.min');
  Check(DateTimeX.TimeIsoFormat(DateTimeX.TimeMax) = '23:59:59.999999',
    'time.max');
  Check(DateTimeX.DateTimeIsoFormat(DateTimeX.DateTimeMin) =
    '0001-01-01T00:00:00', 'datetime.min');
  Check(DateTimeX.DateTimeIsoFormat(DateTimeX.DateTimeMax) =
    '9999-12-31T23:59:59.999999', 'datetime.max');
  Check(DateTimeX.TimedeltaRepr(DateTimeX.TimedeltaMin) =
    'datetime.timedelta(days=-999999999)', 'timedelta.min');
  Check(DateTimeX.TimedeltaRepr(DateTimeX.TimedeltaMax) =
    'datetime.timedelta(days=999999999, seconds=86399, ' +
    'microseconds=999999)', 'timedelta.max');
  Check(DateTimeX.TimedeltaRepr(DateTimeX.DateResolution) =
    'datetime.timedelta(days=1)', 'date.resolution');
  Check((DateTimeX.TimedeltaRepr(DateTimeX.TimeResolution) =
    'datetime.timedelta(microseconds=1)') and
    (DateTimeX.TimedeltaRepr(DateTimeX.DateTimeResolution) =
    'datetime.timedelta(microseconds=1)') and
    (DateTimeX.TimedeltaRepr(DateTimeX.TimedeltaResolution) =
    'datetime.timedelta(microseconds=1)'), 'other resolutions');

  TestGoldens;
  TestStrftimeFlags;
  TestClock;

  WriteLn(PassCount, ' passed, ', FailCount, ' failed.');
  if FailCount > 0 then
    Halt(1);
end.
