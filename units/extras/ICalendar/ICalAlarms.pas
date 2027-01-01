unit ICalAlarms;

{ ICalAlarms - when the alarms of an event or a to-do go off, and which of
  them the user has not seen yet. A part of ICalendar, which see.

  Translated from icalendar 7.3.3 (icalendar/alarms.py), BSD-2-Clause license;
  see LICENSE-icalendar.txt and NOTICE.md.

    Alarms := TCalAlarms.Create(Event);
    try
      for Time in Alarms.Active do
        WriteLn(ICalendar.WhenText(Time.Trigger), '  ', Time.Alarm.Summary);
    finally
      Alarms.Free;
    end;

  Events may have times without a zone, or no time at all. To know whether
  such an alarm is active, the zone of the user is needed: SetLocalTimezone.

  Adaptations:
    - AlarmTime is the record TCalAlarmTime; is_active() is the function
      IsActive. The components in it still belong to the calendar.
    - With a local time zone, an alarm on a whole day goes off at its
      midnight. Python raises a TypeError there.
    - set_parent(), set_start() and so on are properties to be written.
  Down-port seams:
    - exceptions -> error codes (raise sites are marked) }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  DateTimeX, DateTimeTz, ICalendar;

type
  { IncompleteAlarmInformation }
  EIncompleteAlarm = class(ECalendarError);
  ELocalTimezoneMissing = class(EIncompleteAlarm);
  EComponentStartMissing = class(EIncompleteAlarm);
  EComponentEndMissing = class(EIncompleteAlarm);

  { one time at which an alarm goes off }
  TCalAlarmTime = record
    Alarm: TCalAlarm;
    { the event or to-do, or nil }
    Parent: TCalComponent;
    { when the alarm goes off; later if the user has put it off }
    Trigger: TCalWhen;
    { up to here the user has seen the alarms, Nothing if not known }
    Acknowledged: TCalWhen;
    { until then the user has put it off }
    Snoozed: TCalWhen;
  end;
  TCalAlarmTimeArray = array of TCalAlarmTime;

  TCalAlarms = class
  private
    FAbsolute, FFromStart, FFromFinish: TCalAlarmArray;
    FStart, FFinish, FAcknowledged, FSnoozed: TCalWhen;
    FParent: TCalComponent;
    FLocalZone: TTzInfo;
    procedure SetParent(Value: TCalComponent);
    procedure SetAcknowledged(const When: TCalWhen);
    procedure SetSnoozed(const When: TCalWhen);
    procedure Collect(const Alarms: TCalAlarmArray; const Base: TCalWhen;
      var Found: TCalAlarmTimeArray);
  public
    { with the alarms of Component, unless it is nil }
    constructor Create(Component: TCalComponent = nil);
    { An event or a to-do sets the start, the end and what the user has seen;
      of all other components only the alarms are taken. }
    procedure AddComponent(Component: TCalComponent);
    { an alarm without a trigger is left out }
    procedure AddAlarm(Alarm: TCalAlarm);
    { for times without a zone; nil for none }
    procedure SetLocalTimezone(Zone: TTzInfo); overload;
    procedure SetLocalTimezone(const TzId: string); overload;
    { all times: those from the end, from the start, and the fixed ones }
    function Times: TCalAlarmTimeArray;
    { those that the user has not seen }
    function Active: TCalAlarmTimeArray;

    { can be set only once }
    property Parent: TCalComponent read FParent write SetParent;
    property Start: TCalWhen read FStart write FStart;
    property Finish: TCalWhen read FFinish write FFinish;
    { acknowledge_until }
    property Acknowledged: TCalWhen read FAcknowledged write SetAcknowledged;
    { snooze_until }
    property Snoozed: TCalWhen read FSnoozed write SetSnoozed;
  end;

{ AlarmTime.is_active: True if the user has not seen the alarm yet; raises
  ELocalTimezoneMissing if the time has no zone }
function IsActive(const Time: TCalAlarmTime): Boolean;

implementation

uses
  ICalZones;

{ the later of two; Nothing is before all }
function Latest(const A, B: TCalWhen): TCalWhen;
begin
  Result := A;
  if A.Kind = cwNone then
    Result := B
  else if (B.Kind <> cwNone) and (DateTimeTz.Compare(B.DT, A.DT) > 0) then
    Result := B;
end;

function InUtc(const When: TCalWhen): TCalWhen;
begin
  Result := When;
  if When.Kind <> cwNone then
    Result := ICalZones.ToUtc(ICalendar.AsDateTime(When));
end;

{ Alarms._add: hours after a date give a datetime }
function AddTo(const When: TCalWhen; const Pause: TTimedelta): TCalWhen;
begin
  Result := When;
  if (When.Kind = cwDate) and (Pause.Seconds <> 0) then
    Result.Kind := cwDateTime;
  Result := ICalendar.Later(Result, Pause);
end;

function IsActive(const Time: TCalAlarmTime): Boolean;
begin
  if Time.Acknowledged.Kind = cwNone then
    { if nothing is acknowledged, this alarm counts }
    Exit(True);
  if (Time.Snoozed.Kind <> cwNone) and
    (DateTimeTz.Compare(Time.Snoozed.DT, Time.Acknowledged.DT) > 0) then
    Exit(True);
  if (Time.Trigger.Kind <> cwDateTime) or (Time.Trigger.DT.Tz = nil) then
    { DOWNPORT: raise -> error code }
    raise ELocalTimezoneMissing.Create('A local timezone is required to ' +
      'check if the alarm is still active. Use Alarms.set_local_timezone().');
  Result := DateTimeTz.Compare(Time.Trigger.DT, Time.Acknowledged.DT) > 0;
end;

constructor TCalAlarms.Create(Component: TCalComponent);
begin
  inherited Create;
  if Component <> nil then
    AddComponent(Component);
end;

procedure TCalAlarms.AddComponent(Component: TCalComponent);
var
  Item: TCalComponent;
begin
  if Component is TCalTimedEntry then
  begin
    Parent := Component;
    Start := TCalTimedEntry(Component).Start;
    Finish := TCalTimedEntry(Component).Finish;
    if Component.IsThunderbird then
    begin
      Acknowledged := Component.UtcField('X-MOZ-LASTACK');
      Snoozed := Component.UtcField('X-MOZ-SNOOZE-TIME');
    end
    else
      Acknowledged := Component.DtStamp;
  end;
  for Item in Component.Walk('VALARM') do
    if Item is TCalAlarm then
      AddAlarm(TCalAlarm(Item));
end;

procedure TCalAlarms.SetParent(Value: TCalComponent);
begin
  if (FParent <> nil) and (FParent <> Value) then
    { DOWNPORT: raise -> error code }
    raise ECalendarError.Create('You can only set one parent for this alarm ' +
      'calculation.');
  FParent := Value;
end;

procedure TCalAlarms.AddAlarm(Alarm: TCalAlarm);
begin
  case Alarm.Trigger.Kind of
    cwNone: ;
    cwDuration:
      if Alarm.TriggerRelated = 'START' then
        Insert(Alarm, FFromStart, Length(FFromStart))
      else
        Insert(Alarm, FFromFinish, Length(FFromFinish));
    else Insert(Alarm, FAbsolute, Length(FAbsolute));
  end;
end;

procedure TCalAlarms.SetAcknowledged(const When: TCalWhen);
begin
  FAcknowledged := InUtc(When);
end;

procedure TCalAlarms.SetSnoozed(const When: TCalWhen);
begin
  FSnoozed := InUtc(When);
end;

procedure TCalAlarms.SetLocalTimezone(Zone: TTzInfo);
begin
  FLocalZone := Zone;
end;

procedure TCalAlarms.SetLocalTimezone(const TzId: string);
begin
  FLocalZone := ICalZones.LocateZone(TzId);
end;

procedure TCalAlarms.Collect(const Alarms: TCalAlarmArray;
  const Base: TCalWhen; var Found: TCalAlarmTimeArray);
var
  Alarm: TCalAlarm;
  First, Pause: TCalWhen;
  Time: TCalAlarmTime;
  I, Repetitions: Integer;
begin
  for Alarm in Alarms do
  begin
    First := Alarm.Trigger;
    if First.Kind = cwDuration then
      First := AddTo(Base, First.Duration);
    Pause := Alarm.DurationField;
    Repetitions := 0;
    if Pause.Kind <> cwNone then
      Repetitions := Alarm.Repetitions;
    if (Pause.Duration.Days = 0) and (Pause.Duration.Seconds = 0) and
      (Pause.Duration.Microseconds = 0) then
      Repetitions := 0;
    Time.Alarm := Alarm;
    Time.Parent := FParent;
    Time.Acknowledged := Latest(FAcknowledged, Alarm.Acknowledged);
    Time.Snoozed := FSnoozed;
    for I := 0 to Repetitions do
    begin
      Time.Trigger := First;
      if I > 0 then
        Time.Trigger := AddTo(First,
          DateTimeX.TimedeltaMulInt(Pause.Duration, I));
      if (Time.Trigger.DT.Tz = nil) and (FLocalZone <> nil) then
      begin
        Time.Trigger.Kind := cwDateTime;
        Time.Trigger.DT.Tz := FLocalZone;
      end;
      Time.Trigger := Latest(Time.Trigger, FSnoozed);
      Insert(Time, Found, Length(Found));
    end;
  end;
end;

function TCalAlarms.Times: TCalAlarmTimeArray;
begin
  Result := nil;
  if (FFinish.Kind = cwNone) and (FFromFinish <> nil) then
    { DOWNPORT: raise -> error code }
    raise EComponentEndMissing.Create('Use Alarms.set_end because at least ' +
      'one alarm is relative to the end of a component.');
  if (FStart.Kind = cwNone) and (FFromStart <> nil) then
    { DOWNPORT: raise -> error code }
    raise EComponentStartMissing.Create('Use Alarms.set_start because at ' +
      'least one alarm is relative to the start of a component.');
  Collect(FFromFinish, FFinish, Result);
  Collect(FFromStart, FStart, Result);
  Collect(FAbsolute, ICalendar.Nothing, Result);
end;

function TCalAlarms.Active: TCalAlarmTimeArray;
var
  Time: TCalAlarmTime;
begin
  Result := nil;
  for Time in Times do
    if IsActive(Time) then
      Insert(Time, Result, Length(Result));
end;

end.
