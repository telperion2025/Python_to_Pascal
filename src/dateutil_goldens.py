#!/usr/bin/env python3
"""What python-dateutil 4.0.0 gives, for units/fpc/DateUtilX.

Writes units/fpc/DateUtilX/dateutil_goldens.inc. Needs the package tzdata.
Run: TZ=UTC python3 src/dateutil_goldens.py
"""
import contextlib
import io
import os
import random
import tempfile
import warnings
from datetime import date, datetime, timedelta
from importlib.resources import files
from itertools import islice
from pathlib import Path

from dateutil import parser, relativedelta as rd, rrule as rr, tz
from dateutil.easter import easter
from dateutil.parser import _parser, isoparser

from pascal_literals import pas

OUT = Path(__file__).resolve().parents[1] / \
    "units/fpc/DateUtilX/dateutil_goldens.inc"
ZONES = ["America/New_York", "Europe/London", "Europe/Dublin",
         "Australia/Lord_Howe", "Africa/Casablanca", "Pacific/Apia",
         "Asia/Kolkata", "UTC"]
rows = []
rnd = random.Random(20261227)
warnings.simplefilter("ignore")

# strings of the tests of dateutil 4.0.0 (test_parser.py, test_isoparser.py)
TEXTS = [
    'Thu Sep 25 10:36:28 2003', 'Thu Sep 25 2003', '2003-09-25T10:49:41',
    '2003-09-25T10:49', '2003-09-25T10', '2003-09-25', '20030925T104941',
    '20030925T1049', '20030925T10', '20030925', '2003-09-25 10:49:41,502',
    '199709020908', '19970902090807', '09-25-2003', '25-09-2003',
    '10-09-2003', '10-09-03', '2003.09.25', '09.25.2003', '25.09.2003',
    '10.09.2003', '10.09.03', '2003/09/25', '09/25/2003', '25/09/2003',
    '10/09/2003', '10/09/03', '2003 09 25', '09 25 2003', '25 09 2003',
    '10 09 2003', '10 09 03', '25 09 03', '03 25 Sep', '25 03 Sep',
    '  July   4 ,  1976   12:01:02   am  ', "Wed, July 10, '96",
    '1996.July.10 AD 12:08 PM', 'July 4, 1976', '7 4 1976', '4 jul 1976',
    '4 Jul 1976', '7-4-76', '19760704', '0:01:02 on July 4, 1976',
    'July 4, 1976 12:01:02 am', 'Mon Jan  2 04:24:27 1995', '04.04.95 00:22',
    'Jan 1 1999 11:23:34.578', '950404 122212', '3rd of May 2001',
    '5th of March 2001', '1st of May 2003', '0099-01-01T00:00:00', '99 ad',
    '0031-01-01T00:00:00', '31 ad', '20080227T21:26:01.123456789',
    '13NOV2017', '0003-03-04', 'December.0031.30', '2016-12-21 04.2h',
    'Thu Sep 25 10:36:28', 'Thu Sep 10:36:28', 'Thu 10:36:28', 'Sep 10:36:28',
    '10:36:28', '10:36', 'Sep 2003', '2003', '10h36m28.5s', '10h36m28s',
    '10h36m', '10h', '10 h 36', '10 h 36.5', '36 m 5', '36 m 5 s', '36 m 05',
    '36 m 05 s', '10h am', '10h pm', '10am', '10pm', '10:00 am', '10:00 pm',
    '10:00am', '10:00pm', '10:00a.m', '10:00p.m', '10:00a.m.', '10:00p.m.',
    '31-Dec-00', '0:01:02', '12h 01m02s am', '12:08 PM', '01h02m03', '01h02',
    '01h02s', '01m02', '01m02h', '2004 10 Apr 11h30m', '2014-05-01 08:00:00',
    '2017-02-03 12:40 BRST', '2014 January 19 09:00 UTC',
    '\x00\x00August 29, 1924',
    'Today is 25 of September of 2003, exactly at 10:49:41 with timezone -03:00.',
    'I have a meeting on March 1, 1974.',
    'On June 8th, 2020, I am going to be the first man on Mars',
    'Meet me at the AM/PM on Sunset at 3:00 AM on December 3rd, 2003',
    'Meet me at 3:00AM on December 3rd, 2003 at the AM/PM on Sunset',
    'Jan 29, 1945 14:45 AM I going to see you there?', '090107', '2015 09 25',
    '2015-15-May', '2017-07-17 06:15:', '02:17NOV2017',
    '201A-01-01T23:58:39.239769+03:00', 'AD2001', '2020-13-97T44:61:83',
    '2014-15-25', '2014-02-28 22:64', '2014-02-28 25:16 PM',
    '2014-02-28 22:14:64', '1237 PM BRST Mon Oct 30 2017', '1991041310:19:24',
    '0031 Nov 03', 'A.D.2001', 'Frid Dec 30, 2016', '1,700',
    '2:15 PM on January 2nd 1973 A.D.',
    "2011 MARTIN CHILDREN'S IRREVOCABLE TRUST u/a/d NOVEMBER 7, 2012",
    "2012 MARTIN CHILDREN'S IRREVOCABLE TRUST u/a/d NOVEMBER 7, 2012",
    'Berylson Amy Smith 1998 Grantor Retained Annuity Trust u/d/t November 2, 1998 f/b/o Jennifer L Berylson',
    'SMITH R &  WEISS D 94 CHILD TR FBO M W SMITH UDT 12/1/1994', '201712',
    '2011-11-06T01:30 EST', '1: test', 'Thu Sep 25 10:36:28 BRST 2003',
    '1996.07.10 AD at 15:08:56 PDT',
    'Tuesday, April 12, 1952 AD 3:30:42pm PST',
    'November 5, 1994, 8:15:30 am EST', '1994-11-05T08:15:30-05:00',
    '1994-11-05T08:15:30Z', '1976-07-04T00:01:02Z', '1986-07-05T08:15:30z',
    'Tue Apr 4 00:22:12 PDT 1995', '20030925T104941-0300',
    'Thu, 25 Sep 2003 10:49:41 -0300', '2003-09-25T10:49:41.5-03:00',
    '2003-09-25T10:49:41-03:00', '20030925T104941.5-0300', '2014 January 19',
    'UTC+0', '10 \u0421\u0435\u043d\u0442\u044f\u0431\u0440\u044c 2015 10:20',
    '04/04/32/423', '04/04/04 +32423', '04/04/0d4', '00:11:25.01',
    '00:12:10.01', '01/Foo/2007', 'Sa 21. Jan 2017', ' 6AD May 19',
    ' 06AD May 19', ' 006AD May 19', ' 0006AD May 19', '5.6h', '5.6m', '5.6s',
    '2019-01-01', 'Sep 25 2003', '2003-Sep-25', '25-Sep-2003', 'Sep-25-2003',
    '2003.Sep.25', '25.Sep.2003', 'Sep.25.2003', '2003/Sep/25', '25/Sep/2003',
    'Sep/25/2003', '2003 Sep 25', '25 Sep 2003',
    '2003 10:36:28 BRST 25 Sep Thu', '2003-09-25T10:49:41+03:00',
    '20030925T104941+0300', 'Jan 20, 2015 PM', '13:44 AM',
    'January 25, 1921 23:13 PM', 'Sep 03', 'Sep of 03', '0:00 PM, PST',
    '5:50 A.M. on June 13, 1990', 'April 2009', 'Feb 2007', 'Feb 2008',
    '0000 Jun 20', 'Feb 30, 2007', '0-100',
    "2012 MARTIN CHILDREN'S IRREVOCABLE TRUST u/a/d ",
    'EST+5EDT,M3.2.0/2,M11.1.0/2', '2011-08-01T12:30 EST',
    'GMT0BST,M3.5.0,M10.5.0', '2004-05-01T12:00 GMT',
    "String contains unknown ISO components: '2014-0423'", '{:+03d}:{:02d}',
    '{:+03d}{:02d}', '2018-07-03T14:07:00.123456000001',
    '2018-07-03T14:07:00.123456999999', '2014-04-11T00', '2014-04-10T24',
    '2014-04-11T00:00', '2014-04-10T24:00', '2014-04-11T00:00:00',
    '2014-04-10T24:00:00', '2014-04-11T00:00:00.000',
    '2014-04-10T24:00:00.000', '2014-04-11T00:00:00.000000',
    '2014-04-10T24:00:00.000000', '14:33:09', '2014-01-01', '20140101',
    '{:04d}-W{:02d}', '{:04d}W{:02d}', '{:04d}-W{:02d}-{:d}',
    '{:04d}W{:02d}{:d}', '{:04d}-{:03d}', '{:04d}{:03d}', '01:25:00', '9',
    '-00:00', '+00:00', '+00', '-00', '+0000', '-0000', '24:00', '2400',
    '24:00:00', '240000', '24:00:00.000', '24:00:00,000', '24:00:00.000000',
    '24:00:00,000000', '201', '2012-0425', '201204-25', '20120425T0120:00',
    '20120425T01:2000', '14:3015', '20120425T012500-334', '2001-1',
    '2012-04-9', '201204', '20120411T03:30+', '20120411T03:30+1234567',
    '20120411T03:30-25:40', '2012-1a', '20120411T03:30+00:60',
    '20120411T03:30+00:61', '20120411T033030.123456012:00', '2012-W00',
    '2012-W55', '2012-W01-0', '2012-W01-8', '2013-000', '2013-366', '2013366',
    '2014-03-12\u042212:30:14', '2014-04-21T24:00:01', '2014_W01-1',
    '2014W01-1', '2014-W011', '20200728121240', '2012-04-25', '00:00',
    '05:00', '_00:00', '+25:00', '00:0000', '+01:0', '+01000', '+ 1:00',
    '+-1:00', '+01:-5', '243', '2014-0423', '201404-23',
    '2014\u65e503\u670814', '2013-02-29', '2014/12/03', '2014-04-19T',
    '201202', '2014-W1', '2_14-04-21', '+014-04-21', '2014- 4-21',
    '2014-04-2 ', '2014- 10', '2014-W1 -1', '3', '14\u664230\u520615\u79d2',
    '14_30_15', '1430:15', '25', '25:15', '14:60', '14:59:61',
    '14:30:15.34468305:00', '14:30:15+', '14:30:15+1234567', '14:59:59+25:00',
    '14:59:59+12:62', '14:59:30_344583', '24:01', '24:00:01', '24:00:00.001',
    '24:00:00.000001', '14:3', '14:30:1', '1 :30', '12:+5', '12:30: 5',
    '{:+03d}', 'Precision must be 1-6',
]

def add(*fields):
    fields = [str(f) for f in fields]
    assert not any("\t" in f for f in fields), fields
    rows.append("\t".join(fields))


def error(e):
    """The message of a ValueError; other errors have other texts here."""
    if isinstance(e, (ValueError, IndexError)):
        return "error: " + str(e)
    return "error"


def item(rule, i):
    try:
        return str(rule[i])
    except IndexError:
        return "error"


def result(func):
    try:
        return func()
    except Exception as e:
        return error(e)


def seconds(delta):
    return "None" if delta is None else str(int(delta.total_seconds()))


def show(dt):
    """The time, the fold and what the zone says."""
    text = dt.isoformat() + " " + str(dt.fold)
    if dt.tzinfo is not None:
        text += " %s %s" % (dt.tzname(), seconds(dt.dst()))
    return text


def rand_date(first=1980, last=2040):
    return datetime(rnd.randint(first, last), rnd.randint(1, 12),
                    rnd.randint(1, 28), rnd.randint(0, 23),
                    rnd.randint(0, 59), rnd.randint(0, 59))


# ---- relativedelta, easter ----

RELATIVE = ["years", "months", "days", "hours", "minutes", "seconds",
            "microseconds", "weeks", "leapdays"]
ABSOLUTE = ["year", "month", "day", "hour", "minute", "second",
            "microsecond"]


def add_delta(relative, absolute, weekday, base):
    kwargs = dict(zip(RELATIVE, relative))
    kwargs.update({k: v for k, v in zip(ABSOLUTE, absolute)
                   if v is not None})
    if weekday:
        kwargs["weekday"] = rd.weekday(*weekday)
    head = ["delta", " ".join(map(str, relative)),
            " ".join("-" if v is None else str(v) for v in absolute),
            "%d %d" % (weekday[0], weekday[1] or 0) if weekday else "",
            base.isoformat()]
    d = rd.relativedelta(**kwargs)
    add(*head, d, result(lambda: (base + d).isoformat()),
        result(lambda: (base - d).isoformat()), -d, abs(d),
        result(lambda: d * 3), result(lambda: d / 2),
        result(lambda: d.normalized()), int(bool(d)), d.weeks, d._has_time)


NO = [None] * 7
for rel in ([0] * 9, [1] * 9, [-1] * 9, [0, 13] + [0] * 7, [0, -13] + [0] * 7,
            [0, 0, 0, 25, 61, 61, 1000001, 0, 0],
            [0, 0, 0, -25, -61, -61, -1000001, 0, 0],
            [0, 0, 1.5, 1.5, 0, 0, 0, 0, 0], [0, 0, 0.1, 0.1, 0.1, 0.1, 0,
                                              0, 0],
            [0, 0, 0, 0, 0, 0, 0, 1.5, 0], [0, 0, -0.5, 2.25, 0, 0, 0, 0, 1],
            [9000] + [0] * 8, [-3000] + [0] * 8):
    add_delta(rel, NO, None, datetime(2004, 2, 29, 12, 30))
for month in (-37, -12, -1, 1, 11, 12, 24, 100):
    add_delta([0, month] + [0] * 7, NO, None, datetime(2003, 1, 31))
for day in range(7):
    for n in (None, 1, -1, 3, -2):
        add_delta([0] * 9, NO, (day, n), datetime(2003, 9, 17))
for i in range(60):
    def some(low, high):
        return rnd.choice([0, 0, rnd.randint(low, high)])

    def maybe(low, high):
        return rnd.choice([None, None, None, rnd.randint(low, high)])
    add_delta([some(-5, 5), some(-30, 30), some(-99, 99), some(-99, 99),
               some(-999, 999), some(-9999, 9999), some(-9 ** 9, 9 ** 9),
               some(-9, 9), some(-1, 1)],
              [maybe(1990, 2030), maybe(1, 12), maybe(1, 31), maybe(0, 23),
               maybe(0, 59), maybe(0, 59), maybe(0, 999999)],
              rnd.choice([None, None, (rnd.randint(0, 6), None),
                          (rnd.randint(0, 6), rnd.choice([-3, -1, 1, 2]))]),
              rand_date())
pairs = [(rand_date(), rand_date()) for i in range(40)]
pairs += [(datetime(2003, 3, 31), datetime(2003, 2, 28)),
          (datetime(2003, 2, 28), datetime(2003, 3, 31)),
          (datetime(2004, 2, 29), datetime(2003, 2, 28)),
          (datetime(2000, 3, 1, 0, 0, 0, 5), datetime(2000, 2, 29, 23, 59)),
          (datetime(2000, 1, 1), datetime(2000, 1, 1))]
for a, b in pairs:
    add("between", a.isoformat(), b.isoformat(), rd.relativedelta(a, b))
for n in (1, 31, 59, 60, 61, 100, 365, 366, 367, 0):
    add("yearday", n, result(lambda: rd.relativedelta(yearday=n)),
        result(lambda: rd.relativedelta(nlyearday=n)))
for year in (326, 1583, 1700, 1900, 1954, 1990, 2000, 2004, 2024, 2025, 2049,
             2100, 4099):
    for method in (1, 2, 3):
        add("easter", year, method, result(lambda: easter(year, method)))
add("easter", 2000, 4, result(lambda: easter(2000, 4)))

# ---- the parser ----

DEFAULT = datetime(2003, 9, 25)
info = parser.parserinfo()
info._year, info._century = 2026, 2000
PARSER = parser.parser(info)
TZINFOS = {"BRST": -10800, "PDT": tz.tzoffset("PDT", -25200), "EST": "EST5",
           "GMT": None}


def do_parse(text, options):
    kwargs = {}
    if "d" in options:
        kwargs["dayfirst"] = True
    if "y" in options:
        kwargs["yearfirst"] = True
    if "i" in options:
        kwargs["ignoretz"] = True
    if "f" in options:
        kwargs["fuzzy"] = True
    if "t" in options:
        kwargs["tzinfos"] = TZINFOS
    if "w" in options:
        kwargs["fuzzy_with_tokens"] = True
        dt, words = PARSER.parse(text, default=DEFAULT, **kwargs)
        return "|".join([show(dt)] + list(words))
    return show(PARSER.parse(text, default=DEFAULT, **kwargs))


def clean(text):
    return "\t" not in text and "\n" not in text


MONTHS = ["Jan", "february", "MAR", "Sept", "Dec", "May"]
DAYS = ["Mon", "tuesday", "Sat"]
REST = ["10:36", "10:36:28", "10:36:28.123456", "3pm", "12 am", "12:30 p.m.",
        "10h36m", "T1049", "-0300", "+05:30", "UTC", "GMT+3", "BRST", "Z",
        "EST", "of", ",", "and", "at", "on", "AD", "'99", "1st", "32", "0",
        "99999", "(PDT)", "UTC-2", "h", "m", "2003", "03", "13", "7",
        "20040506", "2004-5-6", "5/6/2004", "31/12/05", "1.2.3", "foo"]
texts = [t for t in TEXTS if clean(t)]
for t in texts:
    add("parse", t, "", result(lambda: do_parse(t, "")))
for t in texts:
    plain = result(lambda: do_parse(t, ""))
    for options in ("d", "y", "dy", "t", "i", "w"):
        out = result(lambda: do_parse(t, options))
        if out != plain:
            add("parse", t, options, out)
for i in range(500):
    words = rnd.choices(MONTHS + DAYS + REST * 2, k=rnd.randint(1, 5))
    t = rnd.choice([" ", " ", "", "-"]).join(words)
    options = rnd.choice(["", "", "d", "y", "w", "t", "wt"])
    add("parse", t, options, result(lambda: do_parse(t, options)))
for t in ("", "  ", "a\0b", "10:36.5.3", "Sep.4.2003", "1.2,3.4", "ab.cd.e",
          "\u0661\u0662", "a1b2", "12.am", "..", "1..2"):
    add("split", t, "|".join(_parser._timelex.split(t)))
for t in texts:
    out = result(lambda: show(isoparser().isoparse(t)))
    if t[:1].isdigit() or t[:1] in "+-_":
        add("iso", t, out,
            result(lambda: isoparser().parse_isodate(t)),
            result(lambda: isoparser().parse_isotime(t)))
        add("isotz", t, result(lambda: repr(isoparser().parse_tzstr(t))))
for y, w in ((2004, 53), (2005, 1), (2005, 52), (2009, 1), (2009, 53),
             (2020, 53), (1, 1), (9999, 52)):
    for d in ("", "1", "7"):
        t = "%04dW%02d%s" % (y, w, d)
        add("iso", t, result(lambda: show(isoparser().isoparse(t))),
            result(lambda: isoparser().parse_isodate(t)),
            result(lambda: isoparser().parse_isotime(t)))
for sep, t in (("T", "2014-01-01T14:33"), ("T", "2014-01-01 14:33"),
               (" ", "2014-01-01 14:33"), (" ", "2014-01-01T14:33")):
    add("isosep", sep, t, result(lambda: show(isoparser(sep).isoparse(t))))

# ---- time zones ----

folder = tempfile.mkdtemp()
for name in ZONES:
    data = (files("tzdata") / "zoneinfo" / name).read_bytes()
    path = Path(folder, name)
    path.parent.mkdir(exist_ok=True)
    path.write_bytes(data)
    add("file", name, data.hex())
tz.reset_tzpath([folder])

STRINGS = ["EST5EDT", "EST5EDT,M3.2.0,M11.1.0", "EST+5EDT,M3.2.0/2,M11.1.0/3",
           "AEST-10AEDT,M10.1.0,M4.1.0/3", "UTC+3", "UTC-3", "GMT+3BST",
           "GMT0BST,M3.5.0,M10.5.0", "EST5EDT4,95/02:00:00,298/02:00:00",
           "EST5EDT,J60/4,J300", "EST5EDT4,M4.1.0/02:00:00,M10-5-0/02:00",
           "EST5EDT4 , M4.1.0/02:00:00 , M10-5-0/02:00",
           "EST5EDT,4,1,0,7200,10,-1,0,7200,3600",
           "EST5EDT,4,0,0,0,10,31,0,0", "<+03>-3", "IST-5:30", "CET-1CEST",
           "NZST-12NZDT,M9.5.0,M4.1.0/3", "InvalidString;439999", "5",
           "EST5EDT,M13.1.0,M11.1.0", "ABC", "", "EST5EDT,M3.2.0"]


def zone(spec):
    kind, _, rest = spec.partition("|")
    if kind == "str":
        return tz.tzstr(rest)
    if kind == "posix":
        return tz.tzstr(rest, posix_offset=True)
    if kind == "off":
        return tz.tzoffset(None if rest[0] == "," else rest.split(",")[0],
                           int(rest.split(",")[1]))
    if kind == "get":
        return tz.gettz(rest)
    return tz.tzutc()


def where(repr_):
    return repr_.replace(folder, "@")


good = ["utc|", "off|BRST,-10800", "off|,5400", "off|x,0"]
for text in STRINGS:
    for kind in ("str", "posix"):
        spec = kind + "|" + text
        out = result(lambda: repr(zone(spec)))
        # the text without an offset is a TypeError
        add("zone", spec, out)
        if "M13" not in text and not out.startswith("error") and \
                (kind == "str" or "GMT" in text):
            good.append(spec)
for name in ZONES + ["AEST-10AEDT", "Nowhere", "America/New York", "UTC+3",
                     "x9y9z9", ":Europe/London", "a\0"]:
    spec = "get|" + name
    out = result(lambda: where(repr(zone(spec))))
    if "\0" not in name:
        add("zone", spec, out)
    if out != "None" and name not in ("UTC+3", "AEST-10AEDT"):
        good.append(spec)
for spec in good:
    z = zone(spec)
    special = [datetime(2024, m, d, h, 30) for m, d in
               ((3, 10), (11, 3), (3, 31), (10, 27), (4, 7), (10, 6))
               for h in (0, 1, 2, 3)]
    utc = [datetime(2024, m, d, h, 0) for m, d, h in
           ((3, 10, 6), (3, 10, 7), (11, 3, 5), (11, 3, 6), (3, 31, 0),
            (3, 31, 1), (10, 27, 0), (10, 27, 1), (4, 6, 14), (4, 6, 15),
            (4, 6, 16), (10, 5, 15), (10, 5, 16))]
    # near the new year see the header of DateUtilTz
    if spec.startswith("get|") and "UTC" not in spec:
        utc += [rand_date(1890, 2060) for i in range(25)]
        special += [rand_date(1890, 2060) for i in range(25)]
    else:
        utc += [rand_date() for i in range(6)]
        special += [rand_date() for i in range(6)]
    for dt in utc:
        add("fromutc", spec, dt.isoformat(), result(
            lambda: show(dt.replace(tzinfo=tz.tzutc()).astimezone(z))))
    for dt in special:
        for fold in (0, 1):
            local = tz.enfold(dt.replace(tzinfo=z), fold)
            add("local", spec, dt.isoformat(), fold, show(local),
                local.astimezone(tz.tzutc()).isoformat(),
                int(tz.datetime_ambiguous(local)),
                int(tz.datetime_exists(local)),
                show(tz.resolve_imaginary(local)))
SAME = ["utc|", "off|x,0", "off|,3600", "off|a,3600", "str|EST5EDT",
        "str|EST5EDT,M4.1.0,M10.5.0", "str|EST5EDT,M3.2.0,M11.1.0",
        "get|Europe/London", "get|UTC", "get|Asia/Kolkata"]
for a in SAME:
    add("same", a, "".join(str(int(zone(a) == zone(b))) for b in SAME))

# ---- rrule ----

BY = ["bysetpos", "bymonth", "bymonthday", "byyearday", "byeaster",
      "byweekno", "byhour", "byminute", "bysecond"]


class TooLong(BaseException):
    """A search that takes many steps; such a rule is left out."""


def counted(method, steps=[0]):
    def call(self, *args):
        steps[0] += 1
        if steps[0] > 20000:
            steps[0] = 0
            raise TooLong()
        return method(self, *args)
    call.steps = steps
    return call


for name in ("ydayset", "mdayset", "wdayset", "ddayset"):
    setattr(rr._iterinfo, name, counted(getattr(rr._iterinfo, name)))


def dates(rule, n=8):
    # so that a mistake shows after a long gap as well
    rr._iterinfo.ydayset.steps[0] = 0
    out = [d.strftime("%Y%m%dT%H%M%S") if d.year > 999 else d.isoformat()
           for d in islice(rule, n)]
    return " ".join(out)


def add_rule(freq, start, zone_spec="", until=None, days=None, **kwargs):
    text = [str(freq), start.isoformat(), zone_spec]
    text += ["-" if until is None else until.isoformat()]
    text += [" ".join("%s=%s" % (k, ",".join(map(str, v))
                                 if isinstance(v, list) else v)
                      for k, v in kwargs.items())]
    text += [" ".join("%d,%d" % (d, n or 0) for d, n in days or [])]
    if days:
        kwargs["byweekday"] = [rd.weekday(d, n) for d, n in days]
    if zone_spec:
        start = start.replace(tzinfo=zone(zone_spec))
        if until:
            until = until.replace(tzinfo=tz.tzutc())
    kwargs = dict(wkst=0) | kwargs

    def make():
        return rr.rrule(freq, dtstart=start, until=until, **kwargs)
    with contextlib.suppress(TooLong):
        found = result(lambda: dates(make()))
        add("rule", *text,
            result(lambda: str(make()).replace("\n", "|")), found)


START = datetime(1997, 9, 2, 9, 0)
for freq in range(7):
    add_rule(freq, START)
    add_rule(freq, START, interval=3)
    add_rule(freq, START, interval=100, count=5)
    add_rule(freq, START, count=0)
    add_rule(freq, START, until=datetime(1997, 9, 5, 9, 0))
    for wkst in (0, 6, 3):
        add_rule(freq, START, days=[(1, None), (6, None)], interval=2,
                 wkst=wkst)
        add_rule(freq, START, byweekno=[1, 20, -1, 53], wkst=wkst)
    add_rule(freq, START, days=[(1, 1), (3, -1)])
    add_rule(freq, START, days=[(1, 3), (3, -3)], bymonth=[1, 3])
    add_rule(freq, START, bymonthday=[1, 3, -1])
    add_rule(freq, START, byyearday=[1, 100, 200, 366, -366, -1])
    add_rule(freq, START, byeaster=[0, 1, -1])
    add_rule(freq, START, byhour=[6, 18], byminute=[15, 6])
    add_rule(freq, START, byhour=[6, 18], bysecond=[6, 18])
    add_rule(freq, START, bymonthday=[15], byhour=[6, 18],
             bysetpos=[3, -3])
    add_rule(freq, START, byhour=[24])
    add_rule(freq, START, bysetpos=[0])
    add_rule(freq, START, "get|America/New_York",
             until=datetime(1997, 12, 24))
add_rule(3, datetime(2024, 3, 9, 2, 30), "get|America/New_York")
add_rule(4, datetime(2024, 11, 3, 0, 30), "get|America/New_York")
add_rule(0, datetime(9995, 1, 1))
add_rule(1, datetime(9999, 10, 31))
add_rule(3, datetime(9999, 12, 29))
add_rule(4, START, interval=12, byhour=[3, 5])
add_rule(5, START, interval=120, byhour=[10, 12])
add_rule(5, START, interval=120, byhour=[9, 12])
add_rule(6, START, interval=7200, byhour=[10, 12])
add_rule(0, START, byeaster=[300])
add_rule(0, START, byeaster=[-120])
add_rule(0, START, bymonth=[2], bymonthday=[29, 30], count=4)
for i in range(450):
    freq = rnd.randint(0, 6)
    kwargs = {}
    if rnd.random() < 0.6:
        kwargs["interval"] = rnd.randint(1, 15)
    if rnd.random() < 0.3:
        kwargs["count"] = rnd.randint(1, 9)
    kwargs["wkst"] = rnd.randint(0, 6)
    ranges = dict(bymonth=(1, 12), bymonthday=(-31, 31), byyearday=(-366, 366),
                  byeaster=(-40, 60), byweekno=(-53, 53), byhour=(0, 23),
                  byminute=(0, 59), bysecond=(0, 59))
    for name in rnd.sample(sorted(ranges), rnd.choice([0, 1, 1, 2, 2, 3])):
        low, high = ranges[name]
        values = [rnd.randint(low, high) for j in range(rnd.randint(1, 6))]
        kwargs[name] = [v for v in values if v or low == 0] or [1]
    days = None
    if rnd.random() < 0.3:
        days = [(rnd.randint(0, 6), rnd.choice([None, None, 1, 2, -1, 5]))
                for j in range(rnd.randint(1, 3))]
    if rnd.random() < 0.2:
        kwargs["bysetpos"] = [rnd.choice([1, 2, -1, -2, 7])
                              for j in range(rnd.randint(1, 2))]
    until = rand_date(1999, 2030) if rnd.random() < 0.2 else None
    start = rand_date(1980, 2030)
    add_rule(freq, start, until=until, days=days, **kwargs)

for freq, kwargs in ((3, dict(count=7)), (0, dict(count=3)),
                     (3, dict(count=0))):
    rule = rr.rrule(freq, dtstart=START, **kwargs)
    for dt in (START, datetime(1997, 9, 5, 9), datetime(1997, 9, 5, 10),
               datetime(1990, 1, 1), datetime(2010, 1, 1)):
        last = dt + timedelta(days=2)
        out = [str(rule.before(dt)), str(rule.before(dt, inc=True)),
               str(rule.after(dt)), str(rule.after(dt, inc=True)),
               dates(rule.xafter(dt, count=2)),
               dates(rule.xafter(dt, inc=True)),
               dates(rule.between(dt, last)),
               dates(rule.between(dt, last, inc=True)),
               str(int(dt in rule)), str(rule.count()),
               item(rule, -2), item(rule, 2)]
        add("query", freq, kwargs["count"], dt.isoformat(), "|".join(out))

DT = "DTSTART:19970902T090000\n"
NY = "DTSTART;TZID=America/New_York:19970902T090000\n"
RULES = [
    (DT + "RRULE:FREQ=YEARLY;COUNT=3\n", ""),
    ("DTSTART:20240122T124500\nRRULE;X-EVOLUTION-ENDDATE=20240205T124500:"
     "FREQ=WEEKLY;COUNT=3;BYDAY=MO\n", ""),
    (NY + "RRULE:FREQ=YEARLY;COUNT=3\n", ""),
    ("DTSTART;TZID=America/New_York:19970902T090000Z\n"
     "RRULE:FREQ=YEARLY;COUNT=3\n", ""),
    (DT + "RRULE:FREQ=YEARLY;COUNT=3\n", "s"),
    (DT + "RRULE:FREQ=YEARLY;COUNT=2;BYDAY=TU\n"
     "RRULE:FREQ=YEARLY;COUNT=1;BYDAY=TH\n", ""),
    ("dtstart:19970902T090000\nrrule:freq=yearly;count=3\n", ""),
    (" DTSTART:19970902T090000  RRULE:FREQ=YEARLY;COUNT=3 ", ""),
    (" DTSTART:19970902T090000 \n \n RRULE:FREQ=YEARLY;COUNT=3 \n", ""),
    ("RRULE:FREQ=YEARLY;COUNT=3\n", "d"), ("FREQ=YEARLY;COUNT=3\n", "d"),
    ("FREQ=YEA\n RLY;COUNT=3\n", "du"), ("FREQ=YEA\n RLY;COUNT=3\n", "d"),
    (DT + "RRULE:FREQ=YEARLY;COUNT=1;BYDAY=TU\nRDATE:19970904T090000\n"
     "RDATE:19970909T090000\n", ""),
    (DT + "RRULE:FREQ=YEARLY;COUNT=6;BYDAY=TU,TH\n"
     "EXRULE:FREQ=YEARLY;COUNT=3;BYDAY=TH\n", ""),
    (DT + "RRULE:FREQ=YEARLY;COUNT=6;BYDAY=TU,TH\nEXDATE:19970904T090000\n"
     "EXDATE:19970911T090000,19970918T090000\n", ""),
    (NY + "RRULE:FREQ=YEARLY;COUNT=6;BYDAY=TU,TH\n"
     "EXDATE;TZID=America/New_York:19970904T090000\n", ""),
    (DT + "RRULE:FREQ=YEARLY;COUNT=4;BYDAY=TU,TH\n"
     "EXDATE;VALUE=DATE-TIME:19970902T090000\nEXDATE:19970909T090000\n", ""),
    ("DTSTART;VALUE=DATE:19970902\nRRULE:FREQ=YEARLY;COUNT=4;BYDAY=TU,TH\n"
     "EXDATE;VALUE=DATE:19970902\n", ""),
    ("DTSTART;VALUE=DATE;VALUE=DATE:19970902\nRRULE:FREQ=YEARLY;COUNT=4", ""),
    (DT + "RDATE:19970902T090000\nRDATE:19970904T090000\n"
     "RDATE:19970909T090000\nEXDATE:19970904T090000\n", ""),
    (DT + "RDATE:19970902T090000\nRDATE:19970904T090000\n"
     "EXRULE:FREQ=YEARLY;COUNT=3;BYDAY=TH\n", ""),
    (DT + "RRULE:FREQ=YEARLY;COUNT=3;INTERVAL=3;BYMONTH=3;BYWEEKDAY=TH;"
     "BYMONTHDAY=3;BYHOUR=3;BYMINUTE=3;BYSECOND=3\n", ""),
    (DT + "RRULE:FREQ=YEARLY;COUNT=3;BYDAY=1TU,-1TH\n", ""),
    (DT + "RRULE:FREQ=YEARLY;COUNT=3;BYDAY=TU(+1),TH(-1)\n", ""),
    (DT + "RRULE:FREQ=YEARLY;UNTIL=19990101T000000;BYDAY=1TU,-1TH\n", ""),
    ("DTSTART:19970101T000000,19970202T000000\nRRULE:FREQ=YEARLY", ""),
    (DT + "RRULE:FREQ=YEARLY;UNTIL=TheCowsComeHome;BYDAY=1TU\n", ""),
    (NY + "RRULE:FREQ=YEARLY;UNTIL=19990101T000000;BYDAY=1TU,-1TH\n", ""),
    (NY + "RRULE:FREQ=YEARLY;UNTIL=19990101T000000Z\n", ""),
    (DT + "FREQ=WEEKLY;BYDAY=;WKST=SU", ""),
    (DT + "FREQ=WEEKLY;BYDAY=-1OK;WKST=SU", ""),
    (DT + "FREQ=WEEKLY;BYDAY=0MO", ""), (DT + "FREQ=WEEKLY;BYDAY=MO()", ""),
    (DT + "FREQ=MONTHLY;BYDAY=MO(2);COUNT=3", ""),
    (DT + "FREQ=WEEKLY;COUNT=x", ""), (DT + "FREQ=SOMETIMES", ""),
    (DT + "FREQ=WEEKLY;FOO=1", ""), (DT + "FREQ=WEEKLY;COUNT", ""),
    (DT + "FREQ=WEEKLY;COUNT=1=2", ""), ("", ""), ("  \n", ""),
    ("COUNT=3", "d"), (DT, ""), (DT, "c"), (DT + "FOO:1", ""),
    (DT + "RRULE;X=1:FREQ=YEARLY", ""), (DT + "RDATE;X=1:19970902", ""),
    (DT + "EXRULE;X=1:FREQ=YEARLY", ""), (DT + "EXDATE;X=1:19970902", ""),
    ("XRULE:FREQ=YEARLY", "d"), ("RRULE:FREQ=YEARLY:3", "d"),
    (DT + "RRULE:FREQ=YEARLY;COUNT=3;BYMONTH=3\n", "c"),
    ("DTSTART:19970902T090000Z\nRRULE:FREQ=YEARLY;COUNT=2", "i"),
    (DT + "RRULE:FREQ=DAILY;COUNT=5\nEXRULE:FREQ=DAILY;INTERVAL=2\n", "a"),
]


def rule_text(text, options):
    kwargs = {}
    for letter, name in (("s", "forceset"), ("u", "unfold"), ("c",
                         "compatible"), ("i", "ignoretz"), ("a", "cache")):
        if letter in options:
            kwargs[name] = True
    if "d" in options:
        kwargs["dtstart"] = START
    rule = rr.rrulestr(text, **kwargs)
    return "|".join([type(rule).__name__] +
                    [d.isoformat() for d in islice(rule, 8)])


for text, options in RULES:
    add("rulestr", text.replace("\n", "|"), options,
        result(lambda: rule_text(text, options)))

# ---- tzical ----

PART = ("BEGIN:%s\nDTSTART:%s\nRRULE:FREQ=YEARLY;BYDAY=%s;BYMONTH=%s\n"
        "TZOFFSETFROM:%s\nTZOFFSETTO:%s\nTZNAME:%s\nEND:%s\n")


def vtimezone(name, *parts):
    return ("BEGIN:VTIMEZONE\nTZID:" + name + "\nLAST-MODIFIED:19870101T"
            "000000Z\n" + "".join(PART % (p + (p[0],)) for p in parts) +
            "END:VTIMEZONE\n")


EASTERN = vtimezone(
    "US-Eastern",
    ("STANDARD", "19671029T020000", "-1SU", "10", "-0400", "-0500", "EST"),
    ("DAYLIGHT", "19870405T020000", "1SU", "4", "-0500", "-0400", "EDT"))
SYDNEY = vtimezone(
    "Sydney",
    ("STANDARD", "19980301T030000", "+1SU", "04", "+1100", "+1000", "AEST"),
    ("DAYLIGHT", "19971029T020000", "+1SU", "10", "+1000", "+1100", "AEDT"))
FIXED = ("BEGIN:VTIMEZONE\nTZID:Fixed\nBEGIN:STANDARD\n"
         "DTSTART:19700101T000000\nTZOFFSETFROM:+0000\nTZOFFSETTO:+053015\n"
         "END:STANDARD\nEND:VTIMEZONE\n")
FOLDED = EASTERN.replace("BYDAY=1SU", "BYD\n AY=1SU")


def do_ical(text, name):
    cal = tz.tzical(io.StringIO(text))
    z = cal.get(name) if name else cal.get()
    return ",".join(cal.keys()) + "|" + repr(z), z


def add_ical(text, name=None):
    add("ical", text.replace("\n", "|"), name or "",
        result(lambda: do_ical(text, name)[0]))


for text, moments in (
        (EASTERN, [datetime(2002, 4, 7, 2), datetime(2002, 10, 27, 1, 30),
                   datetime(2002, 10, 27, 0, 30), datetime(1960, 1, 1),
                   datetime(1980, 7, 1), datetime(2002, 4, 7, 1, 59)]),
        (SYDNEY, [datetime(2012, 4, 1, 2, 30), datetime(2012, 10, 7, 2, 30),
                  datetime(2012, 1, 1), datetime(2012, 7, 1)]),
        (FIXED, [datetime(2000, 1, 1), datetime(1960, 1, 1)])):
    add_ical(text)
    z = do_ical(text, None)[1]
    for dt in moments:
        for fold in (0, 1):
            local = tz.enfold(dt.replace(tzinfo=z), fold)
            add("icaldate", dt.isoformat(), fold, show(local),
                show(dt.replace(tzinfo=tz.tzutc()).astimezone(z)))
add_ical(FOLDED)
add_ical(EASTERN + SYDNEY)
add_ical(EASTERN + SYDNEY, "Sydney")
add_ical(EASTERN + SYDNEY, "Nowhere")
add_ical("")
add_ical("BEGIN:VCALENDAR\nVERSION:2.0\n")
add_ical("BEGIN:VCALENDAR\nVERSION\n")
for old, new in (("TZID:US-Eastern\n", ""), ("TZNAME:EST", "TZNAME;A=1:EST"),
                 ("BEGIN:STANDARD", "BEGIN:SOMETHING"),
                 ("END:STANDARD\n", ""), ("END:STANDARD", "END:DAYLIGHT"),
                 ("DTSTART:19671029T020000\n", ""),
                 ("DTSTART:19671029T020000", "DTSTART;X=1:19671029T020000"),
                 ("TZOFFSETFROM:-0400\n", ""), ("TZOFFSETTO:-0500\n", ""),
                 ("TZOFFSETFROM:-0400", "TZOFFSETFROM:-400"),
                 ("TZOFFSETFROM:-0400", "TZOFFSETFROM:"),
                 ("TZOFFSETFROM:-0400", "TZOFFSETFROM:-04:0"),
                 ("TZOFFSETFROM:-0400", "TZOFFSETFROM;X=1:-0400"),
                 ("TZOFFSETTO:-0500", "TZOFFSETTO;X=1:-0500"),
                 ("TZID:US", "TZID;X=1:US"), ("LAST-MODIFIED", "FOO"),
                 ("TZNAME:EST", "FOO:EST"), ("TZNAME:EST", "COMMENT:EST"),
                 ("BYMONTH=10", "BYMONTH=x")):
    add_ical(EASTERN.replace(old, new, 1))
add_ical("BEGIN:VTIMEZONE\nTZID:x\nEND:VTIMEZONE\n")

with contextlib.suppress(FileNotFoundError):
    for name in ZONES:
        os.remove(Path(folder, name))
with open(OUT, "w") as f:
    f.write("{ Recorded by src/dateutil_goldens.py from python-dateutil"
            " 4.0.0; do not edit. }\n")
    f.write("const\n  GOLDENS: array[0..%d] of string = (\n" % (len(rows) - 1))
    f.write(",\n".join("    " + pas(r) for r in rows))
    f.write(");\n")
print(len(rows), "rows")
