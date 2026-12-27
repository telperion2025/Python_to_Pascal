program test_DateUtilX;

{ Console test runner for the units of DateUtilX. Relative dates, Easter,
  texts, time zones and rules are compared with python-dateutil 4.0.0
  (src/dateutil_goldens.py). The files of the IANA database come with the
  goldens, so the zones of the computer do not matter.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  {$IFDEF UNIX}cthreads,{$ENDIF}
  SysUtils, Classes, PyTypes, PyStr, Warnings, TestKit, TimeX, ZoneInfo,
  DateTimeX, DateTimeTz, DateUtilX, DateUtilTz, DateParser, RRule, ICalTz;

{$I dateutil_goldens.inc}

var
  F: TStringArray;
  Row: string;
  Info: TParserInfo;
  Folder: string;
  ICalZone: TTzInfo;

{ the fields of a row, '' for those that it lacks }
function Field(I: Integer): string;
begin
  Result := '';
  if I <= High(F) then
    Result := F[I];
end;

procedure Same(Expected: Integer; const Actual: string);
begin
  TestKit.CheckStr(Field(Expected), Actual, Row);
end;

{ errors that are no ValueError in Python have another text here }
procedure SameError(Expected: Integer; E: Exception);
begin
  if Field(Expected) = 'error' then
    TestKit.Check(True, Row)
  else
    Same(Expected, 'error: ' + E.Message);
end;

function Bit(Value: Boolean): string;
begin
  Result := IntToStr(Ord(Value));
end;

function Num(const S: string): Double;
var
  Code: Integer;
begin
  Val(S, Result, Code);
  TestKit.Check(Code = 0, 'number ' + S);
end;

function IntOr(const S: string): Integer;
begin
  if S = '-' then
    Result := cNone
  else
    Result := StrToInt(S);
end;

function Moment(const S: string): TDateTimeTz;
begin
  Result := DateTimeTz.FromIsoFormat(S);
end;

{ the time, the fold and what the zone says }
function Show(const DT: TDateTimeTz): string;
var
  Name: string;
  Saving: TTimedelta;
begin
  Result := DateTimeTz.IsoFormat(DT) + ' ' + IntToStr(DT.Fold);
  if DT.Tz = nil then
    Exit;
  if not DT.Tz.TzName(@DT, Name) then
    Name := 'None';
  Result := Result + ' ' + Name + ' ';
  if DT.Tz.Dst(@DT, Saving) then
    Result := Result + IntToStr(Int64(Saving.Days) * 86400 + Saving.Seconds)
  else
    Result := Result + 'None';
end;

function DateText(const D: TDateRec): string;
begin
  Result := DateTimeX.DateIsoFormat(D);
end;

{ ---- relativedelta, easter ---- }

procedure DoDelta;
var
  Rel, Abst, Day: TStringArray;
  D: TRelativeDelta;
  Base: TDateTimeTz;
  Weekday: TWeekday;

  procedure Sum(I: Integer; Minus: Boolean);
  var
    DT: TDateTimeTz;
  begin
    try
      if Minus then
        DT := DateUtilX.Subtract(Base, D)
      else
        DT := DateUtilX.Add(Base, D);
      Same(I, DateTimeTz.IsoFormat(DT));
    except
      on E: EDateTimeError do
        SameError(I, E);
    end;
  end;

begin
  Rel := PyStr.Split(F[1]);
  Abst := PyStr.Split(F[2]);
  Day := PyStr.Split(F[3]);
  Weekday := cNoWeekday;
  if Day <> nil then
  begin
    Weekday.Day := StrToInt(Day[0]);
    Weekday.N := StrToInt(Day[1]);
  end;
  Base := Moment(F[4]);
  D := DateUtilX.Relative(StrToInt(Rel[0]), StrToInt(Rel[1]), Num(Rel[2]),
    Num(Rel[3]), Num(Rel[4]), Num(Rel[5]), Num(Rel[6]), Num(Rel[7]),
    StrToInt(Rel[8]));
  D.Year := IntOr(Abst[0]);
  D.Month := IntOr(Abst[1]);
  D.Day := IntOr(Abst[2]);
  D.Weekday := Weekday;
  D.Hour := IntOr(Abst[3]);
  D.Minute := IntOr(Abst[4]);
  D.Second := IntOr(Abst[5]);
  D.Microsecond := IntOr(Abst[6]);
  Same(5, DateUtilX.Repr(D));
  Sum(6, False);
  Sum(7, True);
  Same(8, DateUtilX.Repr(-D));
  Same(9, DateUtilX.Repr(DateUtilX.AbsDelta(D)));
  Same(10, DateUtilX.Repr(D * 3));
  Same(11, DateUtilX.Repr(D / 2));
  try
    Same(12, DateUtilX.Repr(DateUtilX.Normalized(D)));
  except
    on E: EDateTimeError do
      SameError(12, E);
  end;
  Same(13, Bit(DateUtilX.IsTrue(D)));
  Same(14, IntToStr(DateUtilX.Weeks(D)));
  Same(15, Bit(DateUtilX.HasTime(D)));
end;

procedure DoYearDay;
begin
  try
    Same(2, DateUtilX.Repr(DateUtilX.YearDay(StrToInt(F[1]))));
    Same(3, DateUtilX.Repr(DateUtilX.NlYearDay(StrToInt(F[1]))));
  except
    on E: EDateTimeError do
      SameError(2, E);
  end;
end;

procedure DoEaster;
begin
  try
    Same(3, DateText(DateUtilX.Easter(StrToInt(F[1]), StrToInt(F[2]))));
  except
    on E: EDateTimeError do
      SameError(3, E);
  end;
end;

{ ---- the parser ---- }

procedure DoParse;
var
  Opts: TParserOptions;
  Words, Names: TStringArray;
  DT: TDateTimeTz;
  Got, O: string;
  I: Integer;
begin
  { the names of the zone of this computer give tzlocal() }
  Names := TimeX.TzName;
  for I := 0 to 1 do
    if (Names[I] <> 'UTC') and (Pos(Names[I], F[1]) > 0) then
      Exit;
  O := F[2];
  Opts := DateParser.OptionsFrom(DateTimeTz.Make(2003, 9, 25));
  if Pos('d', O) > 0 then
    Opts.DayFirst := poTrue;
  if Pos('y', O) > 0 then
    Opts.YearFirst := poTrue;
  Opts.IgnoreTz := Pos('i', O) > 0;
  if Pos('t', O) > 0 then
  begin
    SetLength(Opts.TzInfos, 4);
    Opts.TzInfos[0] := DateParser.TzAlias('BRST', -10800);
    Opts.TzInfos[1] := DateParser.TzAlias('PDT',
      DateUtilTz.TzOffset('PDT', -25200));
    Opts.TzInfos[2] := DateParser.TzAlias('EST', 'EST5');
    Opts.TzInfos[3] := DateParser.TzAlias('GMT', nil);
  end;
  try
    if Pos('w', O) > 0 then
    begin
      DT := DateParser.ParseFuzzy(F[1], Words, Opts, Info);
      Got := Show(DT);
      for I := 0 to High(Words) do
        Got := Got + '|' + Words[I];
    end
    else
      Got := Show(DateParser.Parse(F[1], Opts, Info));
    Same(3, Got);
  except
    { a number may be too large for a zone as well }
    on E: Exception do
      SameError(3, E);
  end;
end;

procedure DoIso;
var
  Parser: TIsoParser;
begin
  Parser := TIsoParser.Create;
  try
    try
      Same(2, Show(Parser.IsoParse(F[1])));
    except
      on E: EDateTimeError do
        SameError(2, E);
    end;
    try
      Same(3, DateText(Parser.ParseIsoDate(F[1])));
    except
      on E: EDateTimeError do
        SameError(3, E);
    end;
    try
      Same(4, DateTimeTz.IsoFormat(Parser.ParseIsoTime(F[1])));
    except
      on E: EDateTimeError do
        SameError(4, E);
    end;
  finally
    Parser.Free;
  end;
end;

procedure DoIsoSep;
var
  Parser: TIsoParser;
begin
  Parser := TIsoParser.Create(F[1]);
  try
    Same(3, Show(Parser.IsoParse(F[2])));
  except
    on E: EDateTimeError do
      SameError(3, E);
  end;
  Parser.Free;
end;

procedure DoIsoTz;
var
  Parser: TIsoParser;
begin
  Parser := TIsoParser.Create;
  try
    Same(2, Parser.ParseTzStr(F[1]).Repr);
  except
    on E: EDateTimeError do
      SameError(2, E);
  end;
  Parser.Free;
end;

{ ---- time zones ---- }

procedure DoFile;
var
  Filename, Data: string;
  I: Integer;
  Stream: TFileStream;
begin
  Data := '';
  for I := 0 to Length(F[2]) div 2 - 1 do
    Data := Data + Chr(StrToInt('$' + Copy(F[2], 2 * I + 1, 2)));
  Filename := Folder + SetDirSeparators(F[1]);
  ForceDirectories(ExtractFileDir(Filename));
  Stream := TFileStream.Create(Filename, fmCreate);
  Stream.WriteBuffer(Data[1], Length(Data));
  Stream.Free;
end;

procedure RemoveFiles;
var
  I: Integer;
  Parts: TStringArray;
begin
  for I := 0 to High(GOLDENS) do
    if PyStr.StartsWith(GOLDENS[I], 'file'#9) then
    begin
      Parts := PyStr.Split(GOLDENS[I], #9);
      DeleteFile(Folder + SetDirSeparators(Parts[1]));
      RemoveDir(ExtractFileDir(Folder + SetDirSeparators(Parts[1])));
    end;
  RemoveDir(Folder);
end;

function ZoneOf(const Spec: string): TTzInfo;
var
  P: Integer;
  Kind, Rest: string;
begin
  P := Pos('|', Spec);
  Kind := Copy(Spec, 1, P - 1);
  Rest := Copy(Spec, P + 1, Length(Spec));
  case Kind of
    'str': Result := DateUtilTz.TzStr(Rest);
    'posix': Result := DateUtilTz.TzStr(Rest, True);
    'off':
    begin
      P := Pos(',', Rest);
      if P = 1 then
        Result := DateUtilTz.TzOffset(StrToInt(Copy(Rest, 2, 9)))
      else
        Result := DateUtilTz.TzOffset(Copy(Rest, 1, P - 1),
          StrToInt(Copy(Rest, P + 1, 9)));
    end;
    'get': Result := DateUtilTz.GetTz(Rest);
    else Result := DateUtilTz.TzUtc;
  end;
end;

procedure DoZone;
var
  Zone: TTzInfo;
  Got: string;
begin
  try
    Zone := ZoneOf(F[1]);
    Got := 'None';
    if Zone <> nil then
      Got := StringReplace(Zone.Repr, StringReplace(Folder, '\', '\\',
        [rfReplaceAll]), '@/', []);
    Same(2, StringReplace(Got, '\\', '/', [rfReplaceAll]));
  except
    on E: EDateTimeError do
      SameError(2, E);
  end;
end;

procedure DoLocal;
var
  DT: TDateTimeTz;
begin
  DT := Moment(F[2]);
  DT.Tz := ZoneOf(F[1]);
  DT := DateUtilTz.Enfold(DT, StrToInt(F[3]));
  Same(4, Show(DT));
  Same(5, DateTimeTz.IsoFormat(DateTimeTz.AsTimezone(DT,
    DateUtilTz.TzUtc)));
  Same(6, Bit(DateUtilTz.DatetimeAmbiguous(DT)));
  Same(7, Bit(DateUtilTz.DatetimeExists(DT)));
  Same(8, Show(DateUtilTz.ResolveImaginary(DT)));
end;

{ DT in UTC as the clock of Zone shows it }
function InZone(DT: TDateTimeTz; Zone: TTzInfo): string;
begin
  DT.Tz := DateUtilTz.TzUtc;
  Result := Show(DateTimeTz.AsTimezone(DT, Zone));
end;

procedure DoSame;
const
  SAME_ZONES: array[0..9] of string = ('utc|', 'off|x,0', 'off|,3600',
    'off|a,3600', 'str|EST5EDT', 'str|EST5EDT,M4.1.0,M10.5.0',
    'str|EST5EDT,M3.2.0,M11.1.0', 'get|Europe/London', 'get|UTC',
    'get|Asia/Kolkata');
var
  I: Integer;
  Got: string;
begin
  Got := '';
  for I := 0 to High(SAME_ZONES) do
    Got := Got + Bit(DateUtilTz.SameZone(ZoneOf(F[1]),
      ZoneOf(SAME_ZONES[I])));
  Same(2, Got);
end;

{ ---- rrule ---- }

function Compact(const Dates: TDateTimeTzArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Dates) do
  begin
    if I > 0 then
      Result := Result + ' ';
    Result := Result + DateTimeTz.StrFTime(Dates[I], '%Y%m%dT%H%M%S');
  end;
end;

function Numbers(const S: string): TIntArray;
var
  Parts: TStringArray;
  I: Integer;
begin
  Parts := PyStr.Split(S, ',');
  Result := nil;
  SetLength(Result, Length(Parts));
  for I := 0 to High(Parts) do
    Result[I] := StrToInt(Parts[I]);
end;

procedure DoRule;
var
  Opts: TRRuleOptions;
  Parts, Pair: TStringArray;
  Values: TIntArray;
  I: Integer;
  Rule: TRRule;
begin
  Opts := RRule.Options(StrToInt(F[1]), Moment(F[2]));
  Opts.WkSt := 0;
  if F[4] <> '-' then
  begin
    Opts.HasUntil := True;
    Opts.UntilDate := Moment(F[4]);
  end;
  if F[3] <> '' then
  begin
    Opts.DtStart.Tz := ZoneOf(F[3]);
    Opts.UntilDate.Tz := DateUtilTz.TzUtc;
  end;
  Parts := PyStr.Split(F[5]);
  for I := 0 to High(Parts) do
  begin
    Pair := PyStr.Split(Parts[I], '=');
    Values := Numbers(Pair[1]);
    case Pair[0] of
      'interval': Opts.Interval := Values[0];
      'count': Opts.Count := Values[0];
      'wkst': Opts.WkSt := Values[0];
      'bysetpos': Opts.BySetPos := Values;
      'bymonth': Opts.ByMonth := Values;
      'bymonthday': Opts.ByMonthDay := Values;
      'byyearday': Opts.ByYearDay := Values;
      'byeaster': Opts.ByEaster := Values;
      'byweekno': Opts.ByWeekNo := Values;
      'byhour': Opts.ByHour := Values;
      'byminute': Opts.ByMinute := Values;
      'bysecond': Opts.BySecond := Values;
      else TestKit.Check(False, 'option ' + Pair[0]);
    end;
  end;
  Parts := PyStr.Split(F[6]);
  SetLength(Opts.ByWeekday, Length(Parts));
  for I := 0 to High(Parts) do
  begin
    Values := Numbers(Parts[I]);
    Opts.ByWeekday[I].Day := Values[0];
    Opts.ByWeekday[I].N := Values[1];
  end;
  Rule := nil;
  try
    try
      Rule := TRRule.Create(Opts);
      Same(7, StringReplace(Rule.Text, #10, '|', [rfReplaceAll]));
      Same(8, Compact(Rule.Take(8)));
    except
      on E: EDateTimeError do
        SameError(8, E);
    end;
  finally
    Rule.Free;
  end;
end;

procedure DoQuery;
var
  Opts: TRRuleOptions;
  Rule: TRRule;
  DT, Last, Found: TDateTimeTz;
  Got: string;
  UseCache: Boolean;

  procedure Put(const S: string);
  begin
    if Got <> '' then
      Got := Got + '|';
    Got := Got + S;
  end;

  procedure PutDate(Ok: Boolean);
  begin
    if Ok then
      Put(DateTimeTz.Text(Found))
    else
      Put('None');
  end;

  procedure PutItem(I: Integer);
  begin
    try
      Put(DateTimeTz.Text(Rule.Item(I)));
    except
      on E: EDateUtilError do
        Put('error');
    end;
  end;

begin
  Opts := RRule.Options(StrToInt(F[1]), DateTimeTz.Make(1997, 9, 2, 9));
  Opts.Count := StrToInt(F[2]);
  { with and without a cache }
  for UseCache := False to True do
  begin
    Opts.Cache := UseCache;
    Rule := TRRule.Create(Opts);
    DT := Moment(F[3]);
    Last := DateTimeTz.Add(DT, DateTimeX.TimedeltaMake(2, 0, 0));
    Got := '';
    PutDate(Rule.Before(DT, Found));
    PutDate(Rule.Before(DT, Found, True));
    PutDate(Rule.After(DT, Found));
    PutDate(Rule.After(DT, Found, True));
    Put(Compact(Rule.XAfter(DT, 2)));
    Put(Compact(Rule.XAfter(DT, cNone, True)));
    Put(Compact(Rule.Between(DT, Last)));
    Put(Compact(Rule.Between(DT, Last, True)));
    Put(Bit(Rule.Contains(DT)));
    Put(IntToStr(Rule.Count));
    PutItem(-2);
    PutItem(2);
    Same(4, Got);
    Rule.Free;
  end;
end;

procedure DoRuleStr;
var
  Opts: TRRuleStrOptions;
  Rule: TRecurrence;
  Dates: TDateTimeTzArray;
  Got: string;
  I: Integer;
begin
  Opts := RRule.StrOptions;
  Opts.ForceSet := Pos('s', F[2]) > 0;
  Opts.Unfold := Pos('u', F[2]) > 0;
  Opts.Compatible := Pos('c', F[2]) > 0;
  Opts.IgnoreTz := Pos('i', F[2]) > 0;
  Opts.Cache := Pos('a', F[2]) > 0;
  Opts.HasDtStart := Pos('d', F[2]) > 0;
  Opts.DtStart := DateTimeTz.Make(1997, 9, 2, 9);
  try
    Rule := RRule.RRuleStr(StringReplace(F[1], '|', #10, [rfReplaceAll]),
      Opts);
    Got := 'rrule';
    if Rule is TRRuleSet then
      Got := 'rruleset';
    Dates := Rule.Take(8);
    for I := 0 to High(Dates) do
      Got := Got + '|' + DateTimeTz.IsoFormat(Dates[I]);
    Rule.Free;
    Same(3, Got);
  except
    on E: EDateTimeError do
      SameError(3, E);
  end;
end;

{ ---- tzical ---- }

procedure DoICal;
var
  Calendar: TTzICal;
  Zone: TTzInfo;
  Got: string;
begin
  try
    Calendar := TTzICal.CreateText(StringReplace(F[1], '|', #10,
      [rfReplaceAll]));
    try
      if F[2] = '' then
        Zone := Calendar.Get
      else
        Zone := Calendar.Get(F[2]);
      Got := PyStr.Join(',', Calendar.Keys) + '|';
      if Zone = nil then
        Same(3, Got + 'None')
      else
      begin
        ICalZone := Zone;
        Same(3, Got + Zone.Repr);
      end;
    finally
      Calendar.Free;
    end;
  except
    on E: EDateTimeError do
      SameError(3, E);
  end;
end;

procedure DoICalDate;
var
  DT: TDateTimeTz;
begin
  DT := Moment(F[1]);
  Same(4, InZone(DT, ICalZone));
  DT.Tz := ICalZone;
  DT.Fold := StrToInt(F[2]);
  Same(3, Show(DT));
end;

procedure TestGoldens;
var
  I: Integer;
begin
  for I := 0 to High(GOLDENS) do
  begin
    Row := GOLDENS[I];
    F := PyStr.Split(Row, #9);
    Row := Copy(Row, 1, 160);
    try
      case F[0] of
        'delta': DoDelta;
        'between': Same(3, DateUtilX.Repr(DateUtilX.Between(Moment(F[1]),
          Moment(F[2]))));
        'yearday': DoYearDay;
        'easter': DoEaster;
        'parse': DoParse;
        'split': Same(2, PyStr.Join('|', DateParser.SplitTokens(F[1])));
        'iso': DoIso;
        'isotz': DoIsoTz;
        'isosep': DoIsoSep;
        'file': DoFile;
        'zone': DoZone;
        'fromutc': Same(3, InZone(Moment(F[2]), ZoneOf(F[1])));
        'local': DoLocal;
        'same': DoSame;
        'rule': DoRule;
        'query': DoQuery;
        'rulestr': DoRuleStr;
        'ical': DoICal;
        'icaldate': DoICalDate;
        else TestKit.Check(False, 'kind of row: ' + F[0]);
      end;
    except
      on E: Exception do
        TestKit.Check(False, Row + ': ' + E.ClassName + ' ' + E.Message);
    end;
  end;
end;

{ ---- what has no goldens ---- }

function BerlinOnly(const Name: string): TTzInfo;
begin
  Result := nil;
  if Name = 'Berlin' then
    Result := DateUtilTz.TzOffset('B', 3600);
end;

procedure TestOther;
var
  DT, Found: TDateTimeTz;
  Opts: TRRuleOptions;
  StrOpts: TRRuleStrOptions;
  Rule: TRecurrence;
  RuleSet: TRRuleSet;
  D: TDateTimeTz;
  N: Integer;
  Failed: Boolean;
begin
  { operators }
  DT := DateTimeTz.Make(2024, 1, 31);
  TestKit.CheckStr('2024-02-29T00:00:00', DateTimeTz.IsoFormat(
    DateUtilX.Add(DT, DateUtilX.Relative(0, 1))), 'one month later');
  TestKit.Check(DateUtilX.Relative(1) + DateUtilX.Relative(0, 2) =
    DateUtilX.Relative(1, 2), 'sum of deltas');
  TestKit.Check(DateUtilX.Relative(1) - DateUtilX.Relative(0, 2) =
    DateUtilX.Relative(1, -2), 'difference of deltas');
  TestKit.Check(not (DateUtilX.OnWeekday(MO) = DateUtilX.OnWeekday(TU)),
    'other days');
  TestKit.CheckStr('2024-02-02', DateText(DateUtilX.AddToDate(
    DateTimeX.DateCreate(2024, 1, 31), DateUtilX.OnWeekday(FR))),
    'next Friday');
  { utils }
  D := DateUtilX.Today;
  TestKit.CheckInt(0, D.Time.Hour + D.Time.Minute + D.Time.Second, 'today');
  TestKit.Check(DateUtilX.DefaultTzInfo(DT, DateUtilTz.TzUtc).Tz =
    DateUtilTz.TzUtc, 'default zone');
  TestKit.Check(DateUtilX.WithinDelta(DT, DateTimeTz.Make(2024, 2, 1),
    DateTimeX.TimedeltaMake(1, 0, 0)), 'within a day');
  TestKit.Check(not DateUtilX.WithinDelta(DT, DateTimeTz.Make(2024, 2, 2),
    DateTimeX.TimedeltaMake(1, 0, 0)), 'not within a day');
  { the zone of this computer }
  DT.Tz := DateUtilTz.TzLocal;
  Found := DateTimeTz.AsTimezone(DateTimeTz.AsTimezone(DT,
    DateUtilTz.TzUtc), DateUtilTz.TzLocal);
  TestKit.CheckStr(DateTimeTz.IsoFormat(DT), DateTimeTz.IsoFormat(Found),
    'local time and back');
  TestKit.Check(DateUtilTz.TzStr('EST5EDT') = DateUtilTz.TzStr('EST5EDT'),
    'the same zone twice');
  Failed := False;
  try
    DateUtilTz.GetTz('../x');
  except
    on EDateUtilError do
      Failed := True;
  end;
  TestKit.Check(Failed, 'a name outside of the search path');
  { loops, sets }
  Opts := RRule.Options(DAILY, DateTimeTz.Make(2024, 1, 1));
  Rule := TRRule.Create(Opts);
  N := 0;
  for D in Rule do
  begin
    Inc(N);
    if N = 40 then
      Break;
  end;
  TestKit.CheckStr('2024-02-09T00:00:00', DateTimeTz.IsoFormat(D),
    'for in an endless rule');
  Rule.Free;
  RuleSet := TRRuleSet.Create(True);
  Opts.Count := 5;
  RuleSet.RRule(RRule.Replace(Opts));
  TestKit.CheckInt64(5, RuleSet.Count, 'set of a rule');
  RuleSet.RDate(DateTimeTz.Make(2023, 5, 5));
  RuleSet.ExDate(DateTimeTz.Make(2024, 1, 2));
  Opts.Interval := 3;
  RuleSet.ExRule(RRule.Replace(Opts));
  TestKit.CheckStr('20230505T000000 20240103T000000 20240105T000000',
    Compact(RuleSet.ToArray), 'set without dates');
  RuleSet.Free;
  Failed := False;
  Opts.Interval := 0;
  try
    TRRule.Create(Opts);
  except
    on EDateUtilError do
      Failed := True;
  end;
  TestKit.Check(Failed, 'interval 0');
  StrOpts := RRule.StrOptions;
  StrOpts.TzIds := @BerlinOnly;
  Rule := RRule.RRuleStr('DTSTART;TZID=Berlin:20240101T000000'#10 +
    'RRULE:FREQ=DAILY;COUNT=1', StrOpts);
  TestKit.CheckStr('2024-01-01T00:00:00+01:00', DateTimeTz.IsoFormat(
    Rule.Item(0)), 'zones of the program');
  Rule.Free;
end;

begin
  Warnings.SimpleFilter(waIgnore);
  Folder := IncludeTrailingPathDelimiter(GetTempFileName('', 'du'));
  ForceDirectories(Folder);
  ZoneInfo.ZoneInfoResetTzPath([ExcludeTrailingPathDelimiter(Folder)]);
  Info := TParserInfo.Create;
  Info.CurrentYear := 2026;
  try
    TestGoldens;
    TestOther;
  finally
    Info.Free;
    RemoveFiles;
  end;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
