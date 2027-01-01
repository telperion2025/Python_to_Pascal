{ Tests of the units ICalendar, ICalAlarms and ICalZones. The expected values
  come from icalendar 7.3.3; src/icalendar_goldens.py records them. }
program test_ICalendar;

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Classes, PyTypes, PyStr, Base64X, Warnings, DateTimeX, DateTimeTz,
  ZoneInfo, ZoneInfoTz, RRule, TestKit, ICalZones, ICalendar, ICalAlarms;

{$I icalendar_goldens.inc}

type
  { a question to a component }
  TAsk = function(C: TCalComponent): string;
  TNamedAsk = record
    Name: string;
    Ask: TAsk;
  end;
  TStep = function: string;

var
  Folder: string;
  { the row that is tested, and its fields }
  Row: string;
  F: TStringArray;

procedure Same(Index: Integer; const Actual: string);
begin
  TestKit.CheckStr(F[Index], Actual, Row);
end;

function Esc(const S: string): string;
begin
  Result := StringReplace(S, '\', '\\', [rfReplaceAll]);
  Result := StringReplace(Result, #10, '\n', [rfReplaceAll]);
  Result := StringReplace(Result, #13, '\r', [rfReplaceAll]);
  Result := StringReplace(Result, #9, '\t', [rfReplaceAll]);
end;

function UnEsc(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  I := 1;
  while I <= Length(S) do
  begin
    if S[I] <> '\' then
      Result := Result + S[I]
    else
    begin
      Inc(I);
      case S[I] of
        'n': Result := Result + #10;
        'r': Result := Result + #13;
        't': Result := Result + #9;
        else Result := Result + S[I];
      end;
    end;
    Inc(I);
  end;
end;

function UnBase64(const S: string): string;
var
  Bytes: TByteArray;
  I: Integer;
begin
  Result := '';
  Bytes := Base64X.B64DecodeStrict(S);
  SetLength(Result, Length(Bytes));
  for I := 0 to High(Bytes) do
    Result[I + 1] := Chr(Bytes[I]);
end;

{ ---- the zones ---- }

procedure DoFile;
var
  Filename, Data: string;
  Stream: TFileStream;
begin
  Data := UnBase64(F[2]);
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
  Dir: string;
begin
  for I := 0 to High(GOLDENS) do
    if PyStr.StartsWith(GOLDENS[I], 'file'#9) then
    begin
      Parts := PyStr.Split(GOLDENS[I], #9);
      DeleteFile(Folder + SetDirSeparators(Parts[1]));
      Dir := ExtractFileDir(Folder + SetDirSeparators(Parts[1]));
      while Length(Dir) >= Length(Folder) do
      begin
        RemoveDir(Dir);
        Dir := ExtractFileDir(Dir);
      end;
    end;
  RemoveDir(Folder);
end;

procedure DoZone;
var
  Zone: TCalTimezone;
begin
  Zone := TCalTimezone.CreateFrom(ZoneInfoTz.Zone(F[1]), '',
    DateTimeX.DateCreate(1995, 1, 1), DateTimeX.DateCreate(2030, 1, 1));
  Same(2, Esc(Zone.ToICal));
  Zone.Free;
end;

procedure DoZones;
var
  Zone: TCalTimezone;
begin
  Zone := TCalTimezone.CreateFrom(F[1]);
  Same(2, Esc(Zone.ToICal));
  Zone.Free;
end;

{ ---- what a file says ---- }

function One(const When: TCalWhen): string;
begin
  Result := '-';
  if When.Kind <> cwNone then
    Result := ICalendar.WhenText(When);
end;

function Many(const Dates: TCalWhenArray): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(Dates) do
  begin
    if I > 0 then
      Result := Result + '|';
    Result := Result + One(Dates[I]);
  end;
end;

function AskStamp(C: TCalComponent): string;
begin
  Result := One(C.DtStamp);
end;

function AskCreated(C: TCalComponent): string;
begin
  Result := One(C.Created);
end;

function AskUid(C: TCalComponent): string;
begin
  Result := C.Uid;
end;

function AskComments(C: TCalComponent): string;
begin
  Result := PyStr.Join('|', C.Comments);
end;

function AskDtStart(C: TCalComponent): string;
begin
  Result := One(TCalEntry(C).DtStart);
end;

function AskSummary(C: TCalComponent): string;
begin
  Result := TCalEntry(C).Summary;
end;

function AskSequence(C: TCalComponent): string;
begin
  Result := IntToStr(TCalEntry(C).Sequence);
end;

function AskCategories(C: TCalComponent): string;
begin
  Result := PyStr.Join('|', TCalEntry(C).Categories);
end;

function AskExDates(C: TCalComponent): string;
begin
  Result := Many(TCalEntry(C).ExDates);
end;

function AskStart(C: TCalComponent): string;
begin
  Result := One(TCalTimedEntry(C).Start);
end;

function AskFinish(C: TCalComponent): string;
begin
  Result := One(TCalTimedEntry(C).Finish);
end;

function AskDuration(C: TCalComponent): string;
begin
  Result := DateTimeX.TimedeltaToString(TCalTimedEntry(C).Duration);
end;

function AskDescription(C: TCalComponent): string;
begin
  Result := TCalTimedEntry(C).Description;
end;

function AskLocation(C: TCalComponent): string;
begin
  Result := TCalTimedEntry(C).Location;
end;

function AskTimes(C: TCalComponent): string;
var
  Alarms: TCalAlarms;
  Time: TCalAlarmTime;
begin
  Result := '';
  Alarms := TCalAlarms.Create(C);
  try
    Alarms.SetLocalTimezone(DateTimeTz.Utc);
    for Time in Alarms.Times do
    begin
      if Result <> '' then
        Result := Result + '|';
      Result := Result + One(Time.Trigger) + ' ' + One(Time.Acknowledged) +
        ' ' + IntToStr(Ord(ICalAlarms.IsActive(Time)));
    end;
  finally
    Alarms.Free;
  end;
end;

function AskUsed(C: TCalComponent): string;
begin
  Result := PyStr.Join('|', TCalendarFile(C).UsedTzIds);
end;

function AskMissing(C: TCalComponent): string;
begin
  Result := PyStr.Join('|', TCalendarFile(C).MissingTzIds);
end;

function AskName(C: TCalComponent): string;
begin
  Result := TCalendarFile(C).CalendarName;
end;

function AskAbout(C: TCalComponent): string;
begin
  Result := TCalendarFile(C).Description;
end;

function AskColor(C: TCalComponent): string;
begin
  Result := TCalendarFile(C).Color;
end;

function AskTriggers(C: TCalComponent): string;
var
  Found: TCalTriggers;
begin
  Found := TCalAlarm(C).Triggers;
  Result := Many(Found.FromStart) + '/' + Many(Found.FromFinish) + '/' +
    Many(Found.Absolute);
end;

function AskZone(C: TCalComponent): string;
const
  Years: array[0..2] of Integer = (1985, 2003, 2021);
var
  Zone: TTzInfo;
  I, J: Integer;
  Moment: TDateTimeTz;
  Offset: TTimedelta;
  Name: string;
begin
  Zone := TCalTimezone(C).ToZone(False);
  Result := '';
  for I := 0 to High(Years) do
    for J := 0 to 3 do
    begin
      Moment := DateTimeTz.Make(Years[I], J * 3 + 1, 15, 3, 0, 0, 0, Zone);
      DateTimeTz.UtcOffset(Moment, Offset);
      if not DateTimeTz.TzName(Moment, Name) then
        Name := 'None';
      if Result <> '' then
        Result := Result + ',';
      Result := Result + DateTimeX.TimedeltaToString(Offset) + ' ' + Name;
    end;
end;

const
  Common: array[0..3] of TNamedAsk = (
    (Name: 'stamp'; Ask: @AskStamp),
    (Name: 'created'; Ask: @AskCreated),
    (Name: 'uid'; Ask: @AskUid),
    (Name: 'comments'; Ask: @AskComments));
  OfEntries: array[0..4] of TNamedAsk = (
    (Name: 'dtstart'; Ask: @AskDtStart),
    (Name: 'summary'; Ask: @AskSummary),
    (Name: 'sequence'; Ask: @AskSequence),
    (Name: 'categories'; Ask: @AskCategories),
    (Name: 'exdates'; Ask: @AskExDates));
  OfTimed: array[0..5] of TNamedAsk = (
    (Name: 'start'; Ask: @AskStart),
    (Name: 'end'; Ask: @AskFinish),
    (Name: 'duration'; Ask: @AskDuration),
    (Name: 'description'; Ask: @AskDescription),
    (Name: 'location'; Ask: @AskLocation),
    (Name: 'times'; Ask: @AskTimes));
  OfCalendars: array[0..4] of TNamedAsk = (
    (Name: 'used'; Ask: @AskUsed),
    (Name: 'missing'; Ask: @AskMissing),
    (Name: 'name'; Ask: @AskName),
    (Name: 'about'; Ask: @AskAbout),
    (Name: 'color'; Ask: @AskColor));
  OfAlarms: array[0..0] of TNamedAsk = (
    (Name: 'triggers'; Ask: @AskTriggers));
  OfZones: array[0..0] of TNamedAsk = (
    (Name: 'zone'; Ask: @AskZone));

function Report(const Data: string): string;
var
  Text: string;

  procedure Line(const S: string);
  begin
    if Text <> '' then
      Text := Text + '\n';
    Text := Text + Esc(S);
  end;

  procedure Ask(C: TCalComponent; const Questions: array of TNamedAsk);
  var
    I: Integer;
    Answer: string;
  begin
    for I := 0 to High(Questions) do
      try
        Answer := Questions[I].Ask(C);
        if (Answer <> '') and (Answer <> '-') and (Answer <> '0') then
          Line(Questions[I].Name + '=' + Answer);
      except
        on E: EArgumentException do
          Line(Questions[I].Name + '! ' + E.Message);
      end;
  end;

var
  Found: TCalComponentArray;
  Top, C, Copied: TCalComponent;
  Sorted: Boolean;
  Error: TCalError;
begin
  ICalZones.ForgetZones;
  try
    Found := ICalendar.ParseAll(Data);
  except
    on E: ECalendarError do
      Exit('raise ' + Esc(E.Message));
  end;
  Text := '';
  for Top in Found do
  begin
    for Sorted := True downto False do
      try
        Line('ical ' + Top.ToICal(Sorted));
      except
        on E: ECalendarError do
          Line('ical! ' + E.Message);
      end;
    for C in Top.Walk do
    begin
      Line(' ' + C.Name);
      Ask(C, Common);
      if C is TCalEntry then
        Ask(C, OfEntries);
      if C is TCalTimedEntry then
        Ask(C, OfTimed);
      if C is TCalendarFile then
        Ask(C, OfCalendars);
      if C is TCalAlarm then
        Ask(C, OfAlarms);
      if C is TCalTimezone then
        Ask(C, OfZones);
      for Error in C.Errors do
        Line('error ' + Error.Name + ': ' + Error.Message);
    end;
    Copied := Top.Clone(True);
    TestKit.Check(Copied.SameAs(Top) and Top.SameAs(Copied), 'clone ' + Row);
    Copied.Free;
  end;
  for Top in Found do
    Top.Free;
  Result := Text;
end;

procedure DoParse;
var
  Data: string;
begin
  if Copy(F[1], 1, 1) = '=' then
    Data := UnEsc(Copy(F[1], 2, Length(F[1])))
  else
    Data := UnBase64(F[1]);
  Same(2, Report(Data));
end;

procedure DoSingle;
var
  Found: TCalComponent;
begin
  try
    Found := ICalendar.Parse(UnEsc(F[1]));
    Found.Free;
    TestKit.Check(False, Row);
  except
    on E: ECalendarError do
      Same(2, E.Message);
  end;
end;

{ ---- values ---- }

procedure DoText;
var
  Event: TCalEvent;
begin
  Event := TCalEvent.Create;
  Event.Add('SUMMARY', UnBase64(F[1]));
  Same(2, Esc(Event.ToICal));
  Event.Free;
end;

procedure DoWhen;
var
  When: TCalWhen;
  Written: string;
begin
  try
    When := ICalendar.WhenFromICal(F[1], F[2]);
    Written := ICalendar.WhenToICal(When);
  except
    on E: EArgumentException do
    begin
      Same(3, '! ' + E.Message);
      Exit;
    end;
  end;
  Same(3, ICalendar.WhenText(When));
  Same(4, Written);
end;

procedure DoRecur;
var
  Rule: TCalRecur;
begin
  Rule := nil;
  try
    Rule := TCalRecur.Create(F[1]);
    Same(2, Rule.ToICal);
  except
    on E: ECalendarError do
      Same(2, '! ' + E.Message);
  end;
  Rule.Free;
end;

{ ---- components made by a program; the same steps as in Python ---- }

function Start: TDateTimeTz;
begin
  Result := DateTimeTz.Make(2027, 1, 4, 10, 0, 0, 0,
    ZoneInfoTz.Zone('Europe/Paris'));
end;

{ Start and some time }
function StartAnd(Days: Integer; Seconds: Integer = 0): TDateTimeTz;
begin
  Result := DateTimeTz.Add(Start, DateTimeX.TimedeltaMake(Days, Seconds));
end;

function NewEvent: TCalEvent;
begin
  Result := TCalEvent.Create;
  Result.Uid := 'e1';
  Result.DtStamp := ICalendar.At(2026, 12, 28, 9, 30, 'UTC');
end;

function DayEvent: TCalEvent;
begin
  Result := NewEvent;
  Result.DtStart := ICalendar.OnDay(2027, 1, 4);
end;

{ the text of C, which is freed }
function Written(C: TCalComponent): string;
begin
  Result := C.ToICal;
  C.Free;
end;

function Nothings: string;
begin
  Result := Written(TCalEvent.Create);
end;

function FullEvent: TCalEvent;
var
  Who: TCalAddress;
begin
  Result := NewEvent;
  Result.Start := Start;
  Result.Finish := StartAnd(0, 3600);
  Result.Summary := 'Lunch, with; all'#10'of us';
  Result.Description := 'A\B';
  Result.Location := 'Caf'#$C3#$A9;
  Result.Url := 'https://example.com/?a=1,2;b';
  Result.Color := 'teal';
  Result.Status := 'CONFIRMED';
  Result.Classification := 'PRIVATE';
  Result.Transparency := 'TRANSPARENT';
  Result.Sequence := 3;
  Result.Priority := 5;
  Result.Categories := TStringArray.Create('Food', 'a,b');
  Result.Comments := TStringArray.Create('one', 'two');
  Result.Contacts := TStringArray.Create('Jo');
  Result.ExDates := TCalWhenArray.Create(StartAnd(7), StartAnd(14));
  Result.RDates := TCalWhenArray.Create(StartAnd(1));
  Result.Add('RRULE', 'FREQ=WEEKLY;COUNT=5');
  Who := TCalAddress.Create('mailto:jo@example.com');
  Who.CommonName := 'Jo "J" Doe, Dr';
  Who.Role := 'CHAIR';
  Result.Organizer := Who;
  Result.AddAttendee('al@example.com', 'Al');
end;

function MakeFull: string;
begin
  Result := Written(FullEvent);
end;

function MakeEdited: string;
var
  Event: TCalEvent;
begin
  Event := FullEvent;
  Event.Summary := '';
  Event.Categories := nil;
  Event.Organizer := nil;
  Event.Comments := nil;
  Event.ExDates := nil;
  Event.DtEnd := ICalendar.Nothing;
  Result := Written(Event);
end;

function MakeRaw: string;
var
  Event: TCalEvent;
  Value: TCalValue;
begin
  Event := NewEvent;
  Event.Add('X-ONE', 'a,b;c');
  Event.Add('X-ONE', TCalText.Create('a,b;c'));
  Event.Add('GEO', TCalGeo.Create(Double(48.85), -2.5));
  Event.Add('RESOURCES', 'a');
  Event.Add('RESOURCES', 'b');
  Event.Add('ATTACH', 'https://example.com/a.pdf').Params['FMTTYPE'] :=
    'application/pdf';
  Event.Add('RDATE', ICalendar.Period(Start,
    DateTimeX.TimedeltaMake(0, 3600)));
  Value := Event.Add('COMMENT', 'x');
  Value.Params['LANGUAGE'] := 'de';
  Value.Params['X-P'] := 'a:b';
  Result := Written(Event);
end;

function TwoHours: TCalEvent;
begin
  Result := NewEvent;
  Result.Start := Start;
  Result.DurationField := DateTimeX.TimedeltaMake(0, 7200);
end;

function MakeSetStart: string;
var
  Event: TCalEvent;
begin
  Event := TwoHours;
  Event.ChangeStart(StartAnd(1));
  Result := Written(Event);
end;

function MakeSetEnd: string;
var
  Event: TCalEvent;
begin
  Event := TwoHours;
  Event.ChangeFinish(StartAnd(1));
  Result := Written(Event);
end;

function MakeSetEndDuration: string;
var
  Event: TCalEvent;
begin
  Event := TwoHours;
  Event.ChangeFinish(StartAnd(1), clDuration);
  Result := Written(Event);
end;

function MakeSetStartEnd: string;
var
  Event: TCalEvent;
begin
  Event := TwoHours;
  Event.ChangeStart(StartAnd(-1), clFinish);
  Result := Written(Event);
end;

function MakeSetDurationEnd: string;
var
  Event: TCalEvent;
begin
  Event := TwoHours;
  Event.ChangeDuration(DateTimeX.TimedeltaMake(0, 5 * 3600), clFinish);
  Result := Written(Event);
end;

function MakeCalendar: string;
var
  Calendar: TCalendarFile;
  Event: TCalEvent;
  Todo: TCalTodo;
begin
  Calendar := TCalendarFile.CreateNew('Team', 'Example', 'fr');
  Calendar.Uid := 'c1';
  Calendar.Description := 'All of us';
  Calendar.Color := 'red';
  Calendar.RefreshInterval := ICalendar.Lasting(0, 6);
  Calendar.Get('REFRESH-INTERVAL').Params.Remove('VALUE');
  Event := NewEvent;
  Event.Start := Start;
  Event.Finish := StartAnd(0, 3600);
  Calendar.AddComponent(Event);
  Todo := TCalTodo.Create;
  Todo.Uid := 't1';
  Todo.Due := ICalendar.At(2027, 1, 5, 9, 0, 'America/New_York');
  Todo.PercentComplete := 40;
  Calendar.AddComponent(Todo);
  Calendar.AddMissingTimezones(DateTimeX.DateCreate(2026, 1, 1),
    DateTimeX.DateCreate(2028, 1, 1));
  TestKit.CheckStr('', PyStr.Join(',', Calendar.MissingTzIds), 'missing');
  Calendar.Validate;
  Result := Written(Calendar);
end;

function EventWithAlarms: TCalEvent;
var
  Alarm: TCalAlarm;
begin
  Result := NewEvent;
  Result.Start := Start;
  Result.Finish := StartAnd(0, 3600);
  Alarm := TCalAlarm.CreateDisplay('Go', ICalendar.Lasting(0, 0, -15));
  Alarm.Uid := 'a1';
  Alarm.Again(DateTimeX.TimedeltaMake(0, 300), 2);
  Result.AddComponent(Alarm);
  Alarm := TCalAlarm.CreateAudio(ICalendar.Lasting(0, 1));
  Alarm.Uid := 'a2';
  Alarm.TriggerRelated := 'END';
  Result.AddComponent(Alarm);
  Alarm := TCalAlarm.CreateEmail('S', 'D',
    ICalendar.At(2026, 12, 1, 8, 0, 'UTC'), ['x@example.com']);
  Alarm.Uid := 'a3';
  Result.AddComponent(Alarm);
end;

function MakeAlarms: string;
begin
  Result := Written(EventWithAlarms);
end;

type
  TChange = (chNone, chAcknowledged, chSnoozed, chParent, chNoStart, chNoEnd,
    chNoZone);

function AlarmList(Change: TChange): string;
var
  Event, Other: TCalEvent;
  Alarms: TCalAlarms;
  Time: TCalAlarmTime;
begin
  Result := '';
  Event := EventWithAlarms;
  Other := NewEvent;
  Alarms := TCalAlarms.Create(Event);
  try
    case Change of
      chAcknowledged: Alarms.Acknowledged := Start;
      chSnoozed:
      begin
        Alarms.Acknowledged := Start;
        Alarms.Snoozed := StartAnd(0, 9 * 3600);
      end;
      chParent: Alarms.Parent := Other;
      chNoStart: Alarms.Start := ICalendar.Nothing;
      chNoEnd: Alarms.Finish := ICalendar.Nothing;
      chNoZone:
      begin
        Alarms.Start := ICalendar.At(2027, 1, 4, 10, 0);
        Alarms.Acknowledged := Start;
      end;
    end;
    for Time in Alarms.Times do
      Result := Result + One(Time.Trigger) + ' ' + Time.Alarm.Uid + ' ' +
        IntToStr(Ord(ICalAlarms.IsActive(Time))) + #10;
    Result := Result + IntToStr(Length(Alarms.Active));
  finally
    Alarms.Free;
    Other.Free;
    Event.Free;
  end;
end;

function MakeTimes: string;
begin
  Result := AlarmList(chNone);
end;

function MakeAcknowledged: string;
begin
  Result := AlarmList(chAcknowledged);
end;

function MakeSnoozed: string;
begin
  Result := AlarmList(chSnoozed);
end;

function MakeParent: string;
begin
  Result := AlarmList(chParent);
end;

function MakeNoStart: string;
begin
  Result := AlarmList(chNoStart);
end;

function MakeNoEnd: string;
begin
  Result := AlarmList(chNoEnd);
end;

function MakeNoZone: string;
begin
  Result := AlarmList(chNoZone);
end;

function MakeNoText: string;
begin
  Result := Written(TCalAlarm.CreateDisplay('', ICalendar.Lasting(1)));
end;

function MakeNoPeople: string;
begin
  Result := Written(TCalAlarm.CreateEmail('S', 'D', ICalendar.Lasting(1),
    []));
end;

{ start, end and duration of Event, which is freed }
function Span(Event: TCalEvent): string;
begin
  try
    Result := AskStart(Event) + ' / ' + AskFinish(Event) + ' / ' +
      AskDuration(Event);
  finally
    Event.Free;
  end;
end;

function MakeSpans: string;
var
  Event: TCalEvent;
begin
  Event := NewEvent;
  Event.Start := Start;
  Result := Span(Event);
  Result := Result + #10 + Span(DayEvent);
  Event := DayEvent;
  Event.DtEnd := ICalendar.OnDay(2027, 1, 9);
  Result := Result + #10 + Span(Event);
  Event := DayEvent;
  Event.Duration := DateTimeX.TimedeltaMake(2);
  Result := Result + #10 + Span(Event);
  Event := NewEvent;
  Event.Start := Start;
  Event.DurationField := ICalendar.Lasting(0, -1);
  Result := Result + #10 + Span(Event);
  Event := NewEvent;
  Event.Start := Start;
  Event.Finish := ICalendar.At(2027, 1, 4, 9, 30, 'UTC');
  Result := Result + #10 + Span(Event);
end;

function MakeWithoutStart: string;
begin
  Result := Span(NewEvent);
end;

function MakeBadDuration: string;
var
  Event: TCalEvent;
begin
  Event := DayEvent;
  Event.DurationField := ICalendar.Lasting(0, 1);
  Result := Span(Event);
end;

function MakeBadEnd: string;
var
  Event: TCalEvent;
begin
  Event := DayEvent;
  Event.Finish := Start;
  Result := Span(Event);
end;

function MakeNegative: string;
var
  Event: TCalEvent;
begin
  Event := NewEvent;
  try
    Event.Sequence := -1;
    Result := Event.ToICal;
  finally
    Event.Free;
  end;
end;

function MakeWrongOrder: string;
var
  Event: TCalEvent;
begin
  Event := NewEvent;
  try
    Event.Start := Start;
    Event.Finish := StartAnd(-1);
    Event.CheckTimes;
    Result := Event.ToICal;
  finally
    Event.Free;
  end;
end;

function MakeNoRefresh: string;
var
  Calendar: TCalendarFile;
begin
  Calendar := TCalendarFile.CreateNew;
  try
    Calendar.RefreshInterval := ICalendar.Lasting(0);
    Result := Calendar.ToICal;
  finally
    Calendar.Free;
  end;
end;

function MakeValidate: string;
var
  Calendar: TCalendarFile;
begin
  Calendar := TCalendarFile.CreateNew;
  try
    Calendar.Validate;
    Result := Calendar.ToICal;
  finally
    Calendar.Free;
  end;
end;

function MakeAvailability: string;
var
  Availability: TCalAvailability;
  Available: TCalAvailable;
  Hours: TTimedelta;
begin
  Availability := TCalAvailability.Create;
  Availability.Uid := 'v1';
  Availability.DtStamp := ICalendar.At(2026, 12, 28, 9, 30, 'UTC');
  Availability.Start := Start;
  Availability.DtEnd := StartAnd(30);
  Availability.BusyType := 'BUSY';
  Available := TCalAvailable.Create;
  Available.Uid := 'v2';
  Available.DtStamp := Availability.DtStamp;
  Available.Start := Start;
  Available.DurationField := ICalendar.Lasting(0, 8);
  Available.Summary := 'Office';
  Availability.AddComponent(Available);
  TestKit.CheckStr('2027-01-04 17:00:00+00:00', One(Available.Finish),
    'end of available');
  TestKit.Check(Availability.GetDuration(Hours) and (Hours.Days = 30),
    'duration of availability');
  TestKit.CheckInt(1, Length(Availability.Available), 'available');
  Result := Written(Availability);
end;

function NewJournal: TCalJournal;
begin
  Result := TCalJournal.Create;
  Result.Uid := 'j1';
  Result.Start := ICalendar.OnDay(2027, 1, 4);
  Result.Descriptions := TStringArray.Create('one', 'two');
end;

function MakeJournal: string;
begin
  Result := Written(NewJournal);
end;

function MakeJournalText: string;
var
  Journal: TCalJournal;
begin
  Journal := NewJournal;
  Result := Journal.Description;
  Journal.Free;
end;

function MakeFreeBusy: string;
var
  Busy: TCalFreeBusy;
begin
  Busy := TCalFreeBusy.Create;
  Busy.Uid := 'f1';
  Busy.Start := DateTimeTz.AsTimezone(Start, DateTimeTz.Utc);
  Busy.Finish := DateTimeTz.AsTimezone(StartAnd(0, 4 * 3600),
    DateTimeTz.Utc);
  Result := Written(Busy);
end;

{ the first twelve dates of Event, which is freed }
function Dates(Event: TCalEvent): string;
var
  Rules: TRRuleSet;
  Moment: TDateTimeTz;
begin
  Result := '';
  Rules := Event.Recurrence;
  for Moment in Rules.Take(12) do
  begin
    if Result <> '' then
      Result := Result + #10;
    Result := Result + DateTimeTz.Text(Moment);
  end;
  Rules.Free;
  Event.Free;
end;

function MakeDates: string;
var
  Event: TCalEvent;
begin
  Event := NewEvent;
  Event.Start := Start;
  Event.Add('RRULE', 'FREQ=WEEKLY;COUNT=6');
  Event.RDates := TCalWhenArray.Create(StartAnd(1));
  Event.ExDates := TCalWhenArray.Create(StartAnd(7));
  Result := Dates(Event);
end;

function MakeSummerTime: string;
var
  Event: TCalEvent;
begin
  Event := NewEvent;
  Event.Start := ICalendar.At(2027, 3, 26, 10, 0, 'Europe/Paris');
  Event.Add('RRULE', 'FREQ=DAILY;UNTIL=20270330T080000Z');
  Result := Dates(Event);
end;

function MakeDays: string;
var
  Event: TCalEvent;
begin
  Event := NewEvent;
  Event.Start := ICalendar.OnDay(2027, 1, 29);
  Event.Add('RRULE', 'FREQ=MONTHLY;BYMONTHDAY=-1;UNTIL=20270430');
  Result := Dates(Event);
end;

type
  TNamedStep = record
    Name: string;
    Step: TStep;
  end;

const
  Steps: array[0..35] of TNamedStep = (
    (Name: 'empty event'; Step: @Nothings),
    (Name: 'full event'; Step: @MakeFull),
    (Name: 'edited event'; Step: @MakeEdited),
    (Name: 'raw values'; Step: @MakeRaw),
    (Name: 'set start'; Step: @MakeSetStart),
    (Name: 'set end'; Step: @MakeSetEnd),
    (Name: 'set end duration'; Step: @MakeSetEndDuration),
    (Name: 'set start end'; Step: @MakeSetStartEnd),
    (Name: 'set duration end'; Step: @MakeSetDurationEnd),
    (Name: 'calendar'; Step: @MakeCalendar),
    (Name: 'alarms'; Step: @MakeAlarms),
    (Name: 'alarm times'; Step: @MakeTimes),
    (Name: 'alarm acknowledged'; Step: @MakeAcknowledged),
    (Name: 'alarm snoozed'; Step: @MakeSnoozed),
    (Name: 'alarm parent'; Step: @MakeParent),
    (Name: 'alarm no start'; Step: @MakeNoStart),
    (Name: 'alarm no end'; Step: @MakeNoEnd),
    (Name: 'alarm no zone'; Step: @MakeNoZone),
    (Name: 'display needs text'; Step: @MakeNoText),
    (Name: 'email needs people'; Step: @MakeNoPeople),
    (Name: 'spans'; Step: @MakeSpans),
    (Name: 'no start'; Step: @MakeWithoutStart),
    (Name: 'bad duration'; Step: @MakeBadDuration),
    (Name: 'bad end'; Step: @MakeBadEnd),
    (Name: 'negative sequence'; Step: @MakeNegative),
    (Name: 'wrong order'; Step: @MakeWrongOrder),
    (Name: 'no refresh'; Step: @MakeNoRefresh),
    (Name: 'availability'; Step: @MakeAvailability),
    (Name: 'journal'; Step: @MakeJournal),
    (Name: 'journal text'; Step: @MakeJournalText),
    (Name: 'free busy'; Step: @MakeFreeBusy),
    (Name: 'validate'; Step: @MakeValidate),
    (Name: 'dates'; Step: @MakeDates),
    (Name: 'dates over summer time'; Step: @MakeSummerTime),
    (Name: 'dates of days'; Step: @MakeDays),
    (Name: ''; Step: nil));

procedure DoMake;
var
  I: Integer;
  Text: string;
begin
  I := 0;
  while (Steps[I].Name <> F[1]) and (Steps[I].Name <> '') do
    Inc(I);
  if Steps[I].Step = nil then
  begin
    TestKit.Check(False, 'no step ' + F[1]);
    Exit;
  end;
  try
    Text := Steps[I].Step();
  except
    on E: ECalendarError do
      Text := '! ' + E.Message;
  end;
  Same(2, Esc(Text));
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
        'file': DoFile;
        'zone': DoZone;
        'zones': DoZones;
        'parse': DoParse;
        'single': DoSingle;
        'text': DoText;
        'when': DoWhen;
        'recur': DoRecur;
        'make': DoMake;
        else TestKit.Check(False, 'unknown row ' + F[0]);
      end;
    except
      on E: Exception do
        TestKit.Check(False, Row + ' raised ' + E.ClassName + ': ' +
          E.Message);
    end;
  end;
end;

{ ---- what Python has no counterpart for ---- }

type
  { a component of a program }
  TRoom = class(TCalComponent)
  protected
    procedure Init; override;
  end;

procedure TRoom.Init;
begin
  Add('X-FLOOR', 3);
end;

procedure TestOther;
var
  Calendar: TCalendarFile;
  Event: TCalEvent;
  Rule: TCalRecur;
  Value: TCalValue;
  Found: TCalComponent;
  Name, Text: string;
  I, Depth: Integer;
  Data: TByteArray;
begin
  { a file }
  Name := Folder + 'team.ics';
  Calendar := TCalendarFile.CreateNew('Team');
  Event := TCalEvent.CreateNew;
  Event.Summary := 'Planning';
  Event.Start := Start;
  Calendar.AddComponent(Event);
  TestKit.CheckInt(36, Length(Event.Uid), 'uid');
  TestKit.CheckInt(1, Length(Calendar.WithUid(Event.Uid)), 'WithUid');
  Calendar.SaveToFile(Name);
  Text := Calendar.ToICal;
  Calendar.Free;
  Calendar := ICalendar.LoadCalendar(Name);
  DeleteFile(Name);
  TestKit.CheckStr(Text, Calendar.ToICal, 'load');
  TestKit.CheckInt(1, Length(Calendar.Events), 'events');
  TestKit.CheckStr('Planning', Calendar.Events[0].Summary, 'summary');
  Event := Calendar.Events[0];
  TestKit.Check(Calendar.Extract(Event), 'extract');
  TestKit.Check(not Calendar.Extract(Event), 'extract again');
  Event.Free;
  TestKit.CheckInt(0, Length(Calendar.Components), 'nothing left');
  Calendar.Free;

  { a day at which a rule ends counts as a whole }
  Event := NewEvent;
  Event.Start := Start;
  Event.Add('RRULE', 'FREQ=DAILY;UNTIL=20270106');
  Event.RDates := TCalWhenArray.Create(ICalendar.OnDay(2027, 1, 9));
  TestKit.CheckStr('2027-01-04 10:00:00+01:00'#10'2027-01-05 10:00:00+01:00' +
    #10'2027-01-06 10:00:00+01:00'#10'2027-01-09 00:00:00+01:00',
    Dates(Event), 'until a day');

  { parts of a rule }
  Rule := TCalRecur.Create('FREQ=DAILY;COUNT=3');
  Rule['COUNT'] := '';
  Rule.UntilWhen := ICalendar.OnDay(2027, 2, 1);
  Rule['BYDAY'] := 'mo,we';
  TestKit.CheckStr('FREQ=DAILY;UNTIL=20270201;BYDAY=MO,WE', Rule.ToICal,
    'rule');
  TestKit.CheckStr('2027-02-01', One(Rule.UntilWhen), 'until');
  Rule.Free;

  { data }
  Event := TCalEvent.Create;
  Data := TByteArray.Create(1, 2, 3);
  Value := Event.AddBinary('ATTACH', Data);
  TestKit.CheckStr('BINARY', Value.Params['VALUE'], 'binary');
  Found := ICalendar.Parse(Event.ToICal);
  TestKit.CheckBytes(Data, TCalBinary(Found.Get('ATTACH')).Bytes, 'bytes');
  TestKit.Check(Found.SameAs(Event), 'same as read');
  Found.Remove('ATTACH');
  TestKit.Check(Found.IsEmpty and not Found.SameAs(Event), 'empty');
  Found.Free;
  Event.Free;

  { a class of the program }
  ICalendar.RegisterComponent('x-room', TRoom);
  Found := ICalendar.Parse('BEGIN:X-ROOM'#10'END:X-ROOM');
  TestKit.Check(Found is TRoom, 'registered');
  TestKit.CheckStr('BEGIN:X-ROOM'#13#10'X-FLOOR:3'#13#10'END:X-ROOM'#13#10,
    Found.ToICal, 'its text');
  Found.Free;
  try
    ICalendar.RegisterComponent('VEVENT', TRoom);
    TestKit.Check(False, 'registered twice');
  except
    on E: ECalendarError do
      TestKit.Check(True, 'registered twice');
  end;

  { a calendar is wanted }
  try
    ICalendar.ParseCalendar('BEGIN:VEVENT'#10'END:VEVENT').Free;
    TestKit.Check(False, 'no calendar');
  except
    on E: EInvalidCalendar do
      TestKit.CheckStr('Found a VEVENT where a VCALENDAR is required',
        E.Message, 'no calendar');
  end;

  { components deep inside each other }
  Text := '';
  Depth := 20000;
  for I := 1 to Depth do
    Text := Text + 'BEGIN:X'#10;
  for I := 1 to Depth do
    Text := Text + 'END:X'#10;
  Found := ICalendar.Parse(Text);
  TestKit.CheckInt(Depth, Length(Found.Walk), 'deep');
  TestKit.CheckInt(Length(Text) + 2 * Depth, Length(Found.ToICal),
    'deep text');
  Found.Free;

  { names of zones }
  TestKit.CheckStr('2027-01-04T10:00:00-05:00', DateTimeTz.IsoFormat(
    DateTimeTz.Make(2027, 1, 4, 10, 0, 0, 0,
    ICalZones.LocateZone('Eastern Standard Time'))), 'a name of Windows');
  TestKit.Check(ICalZones.LocateZone('Nowhere/Land') = nil, 'unknown zone');
  try
    ICalendar.At(2027, 1, 4, 10, 0, 'Nowhere/Land');
    TestKit.Check(False, 'At');
  except
    on E: ECalendarError do
      TestKit.Check(True, 'At');
  end;
end;

begin
  Warnings.SimpleFilter(waIgnore);
  Folder := IncludeTrailingPathDelimiter(GetTempFileName('', 'ic'));
  ForceDirectories(Folder);
  ZoneInfo.ZoneInfoResetTzPath([ExcludeTrailingPathDelimiter(Folder)]);
  try
    TestGoldens;
    TestOther;
  finally
    RemoveFiles;
  end;
  if TestKit.TestFinish <> 0 then
    Halt(1);
end.
