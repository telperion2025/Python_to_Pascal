#!/usr/bin/env python3
"""What icalendar 7.3.3 gives, for units/extras/ICalendar.

Writes units/extras/ICalendar/icalendar_goldens.inc. The sample files come
from the source package of icalendar, whose folder src/icalendar/tests is the
argument; they are under its BSD-2-Clause license.
Run: python3 src/icalendar_goldens.py <folder with the tests of icalendar>
"""
import base64
import random
import re
import sys
import tempfile
import warnings
import zoneinfo
from datetime import date, datetime, timedelta, timezone
from importlib.resources import files
from pathlib import Path

ZONES = ["America/New_York", "America/Chicago", "America/Los_Angeles",
         "America/Montreal", "America/Vancouver",
         "America/Argentina/Buenos_Aires", "Asia/Tokyo", "Asia/Kolkata",
         "Australia/Sydney", "Europe/Amsterdam", "Europe/Berlin",
         "Europe/Dublin", "Europe/London", "Europe/Paris", "Europe/Prague",
         "Europe/Vienna", "UTC"]
rows = []
rnd = random.Random(20261228)
warnings.simplefilter("ignore")


def add(*parts):
    rows.append("\t".join(parts))


# ---- only these zones are there, on every computer ----

folder = tempfile.TemporaryDirectory()
for name in ZONES:
    data = (files("tzdata") / "zoneinfo" / name).read_bytes()
    path = Path(folder.name, name)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    add("file", name, base64.b64encode(data).decode())
for name in [m for m in sys.modules if m.split(".")[0] == "tzdata"]:
    del sys.modules[name]
sys.modules["tzdata"] = None
zoneinfo.reset_tzpath([folder.name])

from dateutil import rrule as rr  # noqa: E402
from icalendar import (  # noqa: E402
    Alarm, Availability, Available, Calendar, Event, FreeBusy, Journal,
    Timezone, Todo, vCalAddress, vDDDTypes, vRecur, vText)
from icalendar.alarms import Alarms  # noqa: E402
from icalendar.error import IncompleteComponent  # noqa: E402
from icalendar.timezone import tzp  # noqa: E402
from pascal_literals import pas  # noqa: E402

OUT = Path(__file__).resolve().parents[1] / \
    "units/extras/ICalendar/icalendar_goldens.inc"
tzp.use_zoneinfo()
Z = zoneinfo.ZoneInfo


# ---- everything that is known about the components of a text ----

def esc(text):
    return text.replace("\\", "\\\\").replace("\n", "\\n") \
        .replace("\r", "\\r").replace("\t", "\\t")


def one(value):
    if value is None:
        return "-"
    if isinstance(value, tuple):
        if value[1] is None:
            return str(value[0])
        return f"{value[0]} - {value[1]}"
    return str(value)


def many(values):
    return "|".join(one(v) for v in values)


def alarm_times(component):
    alarms = Alarms(component)
    alarms.set_local_timezone(timezone.utc)
    return "|".join(f"{t.trigger} {one(t.acknowledged)} {int(t.is_active())}"
                    for t in alarms.times)


def zone_text(component):
    zone = component.to_tz(lookup_tzid=False)
    return ",".join(f"{d.utcoffset()} {d.tzname()}" for d in (
        datetime(year, month, 15, 3, tzinfo=zone)
        for year in (1985, 2003, 2021) for month in (1, 4, 7, 10)))


def triggers(alarm):
    found = alarm.triggers
    return "/".join(many(v) for v in (found.start, found.end, found.absolute))


COMMON = {
    "stamp": lambda c: one(c.DTSTAMP),
    "created": lambda c: one(c.created),
    "uid": lambda c: c.uid,
    "comments": lambda c: many(c.comments),
}
ENTRY = {
    "dtstart": lambda c: one(c.DTSTART),
    "summary": lambda c: c.summary or "",
    "sequence": lambda c: str(c.sequence),
    "categories": lambda c: many(c.categories),
    "exdates": lambda c: many(c.exdates),
}
TIMED = {
    "start": lambda c: one(c.start),
    "end": lambda c: one(c.end),
    "duration": lambda c: str(c.duration),
    "description": lambda c: c.description or "",
    "location": lambda c: c.location or "",
    "times": alarm_times,
}
CALENDAR = {
    "used": lambda c: many(sorted(c.get_used_tzids())),
    "missing": lambda c: many(sorted(c.get_missing_tzids())),
    "name": lambda c: c.calendar_name or "",
    "about": lambda c: c.description or "",
    "color": lambda c: c.color or "",
}


def report(data):
    """None if Python fails with an error that was not meant."""
    tzp.use_zoneinfo()
    tzp.use_default()
    try:
        found = Calendar.from_ical(data, multiple=True)
    except ValueError as e:
        return "raise " + esc(str(e))
    out = []
    for top in found:
        for ordered in (True, False):
            try:
                out.append("ical " + top.to_ical(sorted=ordered).decode())
            except ValueError as e:
                out.append("ical! " + str(e))
        for c in top.walk():
            out.append(" " + c.name)
            asked = dict(COMMON)
            if isinstance(c, (Event, Todo, Journal)):
                asked |= ENTRY
            if isinstance(c, (Event, Todo)):
                asked |= TIMED
            if isinstance(c, Calendar):
                asked |= CALENDAR
            if isinstance(c, Alarm):
                asked["triggers"] = triggers
            if isinstance(c, Timezone):
                asked["zone"] = zone_text
            for key, ask in asked.items():
                try:
                    text = ask(c)
                    if text not in ("", "-", "0"):
                        out.append(f"{key}={text}")
                except (ValueError, IncompleteComponent) as e:
                    out.append(f"{key}! {e}")
            out += [f"error {n or ''}: {m}" for n, m in c.errors]
    return "\\n".join(esc(line) for line in out)


def strange(text, result):
    """Where the port differs on purpose; see the header of ICalendar."""
    return (
        # a component name with escapes is escaped again
        re.search(r"(BEGIN|END|component): ?[^\\]*\\{4}", result)
        # a list where Python has one value gives other messages
        or "datetime in UTC, not [" in result
        or "datetime.datetime" in result
        # the wrong letter in a message
        or "duration! Cannot access" in result
        # a comma in a TZID
        or re.search(rb'TZID=[^:;"]*,', text))


def add_parse(data):
    try:
        result = report(data)
    except (TypeError, AttributeError, KeyError):
        return
    if not strange(data, result):
        add("parse", base64.b64encode(data).decode()
            if b"\r" in data or b"\t" in data or not data.isascii()
            else "=" + esc(data.decode()), result)


tests = Path(sys.argv[1])
samples = [p.read_bytes() for p in sorted(tests.rglob("*.ics"))]
for data in samples:
    if len(data) < 2600:
        add_parse(data)
small = [d for d in samples if len(d) < 1100]
lines = [line for d in small for line in d.split(b"\n")]
PIECES = [b";", b":", b",", b'"', b"=", b"\\", b"\\n", b"TZID=Europe/Paris",
          b"VALUE=DATE", b"T", b"Z", b"-", b"^n", b"0", b"9", b"\xc3\xa9",
          b"\xff", b" ", b"\t", b"\r", b"P1D", b"VALUE=PERIOD", b"%2C", b"+"]
for _ in range(400):
    text = rnd.choice(small).split(b"\n")
    for _ in range(rnd.randint(1, 5)):
        k = rnd.randrange(len(text))
        line = text[k]
        p = rnd.randint(0, len(line))
        what = rnd.randrange(4)
        if what == 0:
            text[k] = line[:p] + rnd.choice(PIECES) + line[p:]
        elif what == 1:
            text[k] = line[:p] + line[p + rnd.randint(1, 4):]
        elif what == 2:
            text[k] = rnd.choice(lines)
        else:
            text.insert(k, rnd.choice(lines))
    add_parse(b"\n".join(text))
for data in (b"", b"BEGIN:VEVENT\nEND:VEVENT\nBEGIN:VTODO\nEND:VTODO"):
    try:
        Event.from_ical(data.decode())
    except ValueError as e:
        add("single", esc(data.decode()), str(e))

# ---- zones that are written ----

for name in ZONES:
    if name != "UTC":
        zone = Timezone.from_tzinfo(Z(name), first_date=date(1995, 1, 1),
                                    last_date=date(2030, 1, 1))
        add("zone", name, esc(zone.to_ical().decode()))
add("zones", "Europe/Dublin", esc(
    Timezone.from_tzid("Europe/Dublin").to_ical().decode()))

# ---- values ----

TEXTS = ["", "a", "a,b;c\\d", "line\nnext", "\\n", "\\\\n", "é" * 50,
         "\U0001f600" * 25, "x" * 74, "x" * 75, "x" * 76, "x" * 150,
         "\r\n", "a\rb", ' "q" ']
for text in TEXTS:
    event = Event()
    event.add("SUMMARY", text)
    add("text", base64.b64encode(text.encode()).decode(),
        esc(event.to_ical().decode()))
for text in ("20270104", "20270104T100000", "20270104T100000Z", "100000",
             "100000Z", "PT1H", "-P2DT3H4M5S", "P1W", "+P1D", "P", "PT",
             "P1W2D", "-PT0S", "20270104T100000/PT1H",
             "20270104T100000Z/20270104T120000Z", "20270104T100000/PT0S",
             "20270104T120000/20270104T100000", "2027010", "20271301",
             "20270104T250000", "x", "", "20270104T1000", "240000",
             "20270104 100000", "P1Y", "PT1.5H", "P1DT", "P999999999D",
             "P9999999999D", "p1d", "00010101T000000", "99991231T235959Z",
             "20270230T000000"):
    for zone in ("", "Europe/Paris", "Eastern Standard Time", "Nowhere/Land"):
        try:
            value = vDDDTypes.from_ical(text, zone or None)
            written = vDDDTypes(value).to_ical()
            if isinstance(written, bytes):
                written = written.decode()
            result = one(value) + "\t" + written
        except ValueError as e:
            result = "! " + str(e)
        add("when", text, zone, result)
for text in ("FREQ=DAILY", "freq=weekly;byday=mo,we;count=3",
             "COUNT=2;FREQ=YEARLY;BYDAY=-1SU,+2MO;BYMONTH=3,5L;WKST=SU",
             "FREQ=DAILY;UNTIL=20270104T100000Z", "FREQ=DAILY;UNTIL=20270104",
             "FREQ=SOMETIMES", "BYDAY=XX", "FREQ=DAILY;", "FREQ", "X-A=b",
             "BYSECOND=1,2;BYMINUTE=3;BYHOUR=4;FREQ=YEARLY;BYWEEKNO=-1",
             "FREQ=DAILY;INTERVAL=x", "SKIP=omit;RSCALE=GREGORIAN;FREQ=DAILY",
             "FREQ=DAILY;COUNT=1;COUNT=2", "BYMONTH=13L", "BYMONTHDAY=-31"):
    try:
        result = vRecur(vRecur.from_ical(text)).to_ical().decode()
    except ValueError as e:
        result = "! " + str(e)
    add("recur", text, result)

# ---- components made by a program; test_ICalendar has the same steps ----

START = datetime(2027, 1, 4, 10, 0, tzinfo=Z("Europe/Paris"))
STAMP = datetime(2026, 12, 28, 9, 30, tzinfo=timezone.utc)


def event(**kwargs):
    e = Event()
    e.uid = "e1"
    e.DTSTAMP = STAMP
    for key, value in kwargs.items():
        setattr(e, key, value)
    return e


def make(name, step):
    try:
        result = step()
        if not isinstance(result, str):
            result = result.to_ical().decode()
    except (ValueError, IncompleteComponent) as e:
        result = "! " + str(e)
    add("make", name, esc(result))


def full_event():
    e = event(DTSTART=START, DTEND=START + timedelta(hours=1))
    e.summary = "Lunch, with; all\nof us"
    e.description = "A\\B"
    e.location = "Café"
    e.url = "https://example.com/?a=1,2;b"
    e.color = "teal"
    e.status = "CONFIRMED"
    e.classification = "PRIVATE"
    e.transparency = "TRANSPARENT"
    e.sequence = 3
    e.priority = 5
    e.categories = ["Food", "a,b"]
    e.comments = ["one", "two"]
    e.contacts = ["Jo"]
    e.exdates = [START + timedelta(days=7), START + timedelta(days=14)]
    e.rdates = [START + timedelta(days=1)]
    e.add("RRULE", vRecur.from_ical("FREQ=WEEKLY;COUNT=5"))
    who = vCalAddress("mailto:jo@example.com")
    who.params["CN"] = 'Jo "J" Doe, Dr'
    who.params["ROLE"] = "CHAIR"
    e.organizer = who
    e.add("ATTENDEE", vCalAddress.new("al@example.com", cn="Al"))
    return e


def edited():
    e = full_event()
    e.summary = None
    del e.categories
    e.organizer = None
    e.comments = None
    e.exdates = None
    e.DTEND = None
    return e


def duration_event(kind, value):
    e = event(DTSTART=START)
    e.DURATION = timedelta(hours=2)
    if kind == "start":
        e.set_start(value)
    elif kind == "end":
        e.set_end(value)
    elif kind == "end duration":
        e.set_end(value, locked="duration")
    elif kind == "start end":
        e.set_start(value, locked="end")
    else:
        e.set_duration(timedelta(hours=5), locked="end")
    return e


def calendar():
    c = Calendar.new(name="Team", organization="Example", language="fr",
                     uid="c1")
    c.description = "All of us"
    c.color = "red"
    c.refresh_interval = timedelta(hours=6)
    c.add_component(event(DTSTART=START, DTEND=START + timedelta(hours=1)))
    t = Todo()
    t.uid = "t1"
    t.DUE = datetime(2027, 1, 5, 9, 0, tzinfo=Z("America/New_York"))
    t.add("PERCENT-COMPLETE", 40)
    c.add_component(t)
    c.add_missing_timezones(date(2026, 1, 1), date(2028, 1, 1))
    c.subcomponents.sort(key=lambda s: (s.name != "VTIMEZONE",
                                        str(s.get("TZID", ""))))
    return c


def alarms(absolute=False):
    e = event(DTSTART=START, DTEND=START + timedelta(hours=1))
    a = Alarm.new_display("Go", timedelta(minutes=-15), uid="a1")
    a.add("DURATION", timedelta(minutes=5))
    a.add("REPEAT", 2)
    e.add_component(a)
    e.add_component(Alarm.new_audio(timedelta(hours=1), uid="a2"))
    e.subcomponents[1].TRIGGER_RELATED = "END"
    e.add_component(Alarm.new_email("S", "D", datetime(
        2026, 12, 1, 8, 0, tzinfo=timezone.utc), ["mailto:x@example.com"],
        uid="a3"))
    # the port writes this parameter by itself
    e.subcomponents[2]["TRIGGER"].params["VALUE"] = "DATE-TIME"
    return e


def alarm_list(change=None):
    found = Alarms(alarms())
    if change:
        change(found)
    return "\n".join(f"{t.trigger} {t.alarm.uid} {int(t.is_active())}"
                     for t in found.times) + f"\n{len(found.active)}"


def day_event(**kwargs):
    return event(DTSTART=date(2027, 1, 4), **kwargs)


def spans(*events):
    return "\n".join(f"{e.start} / {e.end} / {e.duration}" for e in events)


def dates(start, rules, rdates=(), exdates=()):
    found = rr.rruleset()
    found.rdate(start)
    for text, until in rules:
        rule = rr.rrulestr(text, dtstart=start)
        found.rrule(rule.replace(until=until) if until else rule)
    for d in rdates:
        found.rdate(d)
    for d in exdates:
        found.exdate(d)
    return "\n".join(str(d) for d in found[:12])


def hours():
    a = Availability()
    a.uid = "v1"
    a.DTSTAMP = STAMP
    a.DTSTART = START
    a.DTEND = START + timedelta(days=30)
    a.busy_type = "BUSY"
    b = Available()
    b.uid = "v2"
    b.DTSTAMP = STAMP
    b.DTSTART = START
    b.add("DURATION", timedelta(hours=8))
    b.summary = "Office"
    a.add_component(b)
    return a


def journal():
    j = Journal()
    j.uid = "j1"
    j.DTSTART = date(2027, 1, 4)
    j.descriptions = ["one", "two"]
    return j


def free_busy():
    f = FreeBusy()
    f.uid = "f1"
    f.start = START.astimezone(timezone.utc)
    f.end = START.astimezone(timezone.utc) + timedelta(hours=4)
    return f


def raw_values():
    e = event()
    e.add("X-ONE", "a,b;c")
    e.add("X-ONE", vText("a,b;c"))
    e.add("GEO", (48.85, -2.5))
    e.add("RESOURCES", ["a", "b"], encode=1)
    e["RESOURCES"] = [vText("a"), vText("b")]
    e.add("ATTACH", "https://example.com/a.pdf",
          parameters={"FMTTYPE": "application/pdf"})
    # the port writes these two parameters by itself
    e.add("RDATE", [(START, timedelta(hours=1))],
          parameters={"TZID": "Europe/Paris", "VALUE": "PERIOD"})
    e.add("COMMENT", "x", parameters={"LANGUAGE": "de", "X-P": "a:b"})
    return e


make("empty event", Event)
make("full event", full_event)
make("edited event", edited)
make("raw values", raw_values)
make("set start", lambda: duration_event("start", START + timedelta(1)))
make("set end", lambda: duration_event("end", START + timedelta(1)))
make("set end duration",
     lambda: duration_event("end duration", START + timedelta(1)))
make("set start end",
     lambda: duration_event("start end", START - timedelta(1)))
make("set duration end", lambda: duration_event("duration", None))
make("calendar", calendar)
make("alarms", alarms)
make("alarm times", alarm_list)
make("alarm acknowledged",
     lambda: alarm_list(lambda a: a.acknowledge_until(START)))
make("alarm snoozed", lambda: alarm_list(lambda a: (
    a.acknowledge_until(START), a.snooze_until(START + timedelta(hours=9)))))
make("alarm parent", lambda: alarm_list(lambda a: a.set_parent(event())))
make("alarm no start", lambda: alarm_list(lambda a: a.set_start(None)))
make("alarm no end", lambda: alarm_list(lambda a: a.set_end(None)))
make("alarm no zone", lambda: alarm_list(lambda a: (
    a.set_start(datetime(2027, 1, 4, 10)), a.acknowledge_until(START))))
make("display needs text", lambda: Alarm.new_display("", timedelta(1)))
make("email needs people", lambda: Alarm.new_email(
    "S", "D", timedelta(1), []))
make("spans", lambda: spans(
    event(DTSTART=START), day_event(), day_event(DTEND=date(2027, 1, 9)),
    day_event(DURATION=timedelta(days=2)),
    event(DTSTART=START, DURATION=timedelta(hours=-1)),
    event(DTSTART=START, DTEND=datetime(2027, 1, 4, 9, 30,
                                        tzinfo=timezone.utc))))
make("no start", lambda: spans(event()))
make("bad duration", lambda: spans(day_event(DURATION=timedelta(hours=1))))
make("bad end", lambda: spans(day_event(DTEND=START)))
make("negative sequence", lambda: event(sequence=-1))
make("wrong order", lambda: Event.new(start=START, end=START - timedelta(1)))
make("no refresh",
     lambda: Calendar.new(uid="x", refresh_interval=timedelta(0)))
make("availability", hours)
make("journal", journal)
make("journal text", lambda: journal().description)
make("free busy", free_busy)
make("validate", lambda: Calendar.new(uid="x", subcomponents=[]).validate())
make("dates", lambda: dates(START, [("FREQ=WEEKLY;COUNT=6", None)], [
    START + timedelta(days=1)], [START + timedelta(days=7)]))
make("dates over summer time", lambda: dates(
    datetime(2027, 3, 26, 10, tzinfo=Z("Europe/Paris")),
    [("FREQ=DAILY", datetime(2027, 3, 30, 8, 0, tzinfo=timezone.utc))]))
make("dates of days", lambda: dates(
    datetime(2027, 1, 29), [("FREQ=MONTHLY;BYMONTHDAY=-1",
                             datetime(2027, 4, 30))]))

with open(OUT, "w") as f:
    f.write("{ Recorded by src/icalendar_goldens.py from icalendar 7.3.3, with"
            " samples of its\n  tests (BSD-2-Clause); do not edit. }\n")
    f.write("const\n  GOLDENS: array[0..%d] of string = (\n" % (len(rows) - 1))
    f.write(",\n".join("    " + pas(r) for r in rows))
    f.write(");\n")
print(len(rows), "rows")
