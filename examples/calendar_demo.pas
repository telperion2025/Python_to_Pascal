program calendar_demo;

{ ICalendar demo: read a calendar file (.ics) as Google Calendar and Outlook
  write it, list what happens in January, and make a new event with an
  alarm. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyStr, DateTimeX, DateTimeTz, RRule, ICalendar, ICalAlarms;

const
  { a real file has its lines like this, too; long ones are folded }
  Lines: array[0..32] of string = (
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Example//Calendar//EN',
    { the times below are in this zone }
    'BEGIN:VTIMEZONE',
    'TZID:Club time',
    'BEGIN:STANDARD',
    'DTSTART:19961027T030000',
    'RRULE:FREQ=YEARLY;BYMONTH=10;BYDAY=-1SU',
    'TZNAME:CET',
    'TZOFFSETFROM:+0200',
    'TZOFFSETTO:+0100',
    'END:STANDARD',
    'BEGIN:DAYLIGHT',
    'DTSTART:19810329T020000',
    'RRULE:FREQ=YEARLY;BYMONTH=3;BYDAY=-1SU',
    'TZNAME:CEST',
    'TZOFFSETFROM:+0100',
    'TZOFFSETTO:+0200',
    'END:DAYLIGHT',
    'END:VTIMEZONE',
    'BEGIN:VEVENT',
    'UID:training@example.com',
    'SUMMARY:Training\, both teams',
    'DTSTART;TZID=Club time:20270105T183000',
    'DURATION:PT1H30M',
    'RRULE:FREQ=WEEKLY;UNTIL=20270202T173000Z',
    'EXDATE;TZID=Club time:20270119T183000',
    'END:VEVENT',
    'BEGIN:VEVENT',
    'UID:match@example.com',
    'SUMMARY:First match',
    'DTSTART;VALUE=DATE:20270117',
    'END:VEVENT');

var
  Calendar: TCalendarFile;
  Event: TCalEvent;
  Alarm: TCalAlarm;
  Alarms: TCalAlarms;
  Time: TCalAlarmTime;
  Rules: TRRuleSet;
  Moment: TDateTimeTz;

begin
  Calendar := ICalendar.ParseCalendar(PyStr.Join(#13#10, Lines) +
    #13#10'END:VCALENDAR'#13#10);
  try
    WriteLn('--- events ---');
    for Event in Calendar.Events do
    begin
      { times are known with their zone, or as whole days }
      WriteLn(Event.Summary, ': ', ICalendar.WhenText(Event.Start), ' to ',
        ICalendar.WhenText(Event.Finish));
      { all dates on which it takes place }
      Rules := Event.Recurrence;
      for Moment in Rules do
        WriteLn('  ', DateTimeTz.Text(Moment));
      Rules.Free;
    end;

    { CreateNew would make up a UID and take the time of now; here both are
      fixed, so that this program always writes the same }
    Event := TCalEvent.Create;
    Event.Uid := 'party@example.com';
    Event.DtStamp := ICalendar.At(2027, 1, 2, 12, 0, 'UTC');
    Event.Summary := 'Party; bring friends';
    Event.Start := ICalendar.At(2027, 1, 30, 19, 0, 'UTC');
    Event.Duration := DateTimeX.TimedeltaMake(0, 4 * 3600);
    Event.AddAttendee('ada@example.com', 'Ada');
    { an hour before, and once again after half an hour }
    Alarm := TCalAlarm.CreateDisplay('Get ready', ICalendar.Lasting(0, -1));
    Alarm.Again(DateTimeX.TimedeltaMake(0, 1800), 1);
    Event.AddComponent(Alarm);
    { from now on, the calendar owns the event }
    Calendar.AddComponent(Event);

    WriteLn('--- alarms ---');
    Alarms := TCalAlarms.Create(Event);
    for Time in Alarms.Active do
      WriteLn(ICalendar.WhenText(Time.Trigger), '  ',
        Time.Alarm.Description);
    Alarms.Free;

    WriteLn('--- the new event in the file ---');
    { Calendar.SaveToFile('club.ics') would write all of it }
    Write(StringReplace(Event.ToICal, #13#10, #10, [rfReplaceAll]));
  finally
    Calendar.Free;
  end;
end.
