#!/usr/bin/env python3.12
"""Generate units/fpc/Calendar/calendar_goldens.inc from CPython 3.12.

    python3.12 -I src/calendar_goldens.py \
        > units/fpc/Calendar/calendar_goldens.inc

Every expected value is recorded from the calendar module of the
interpreter running this script (the committed file comes from
CPython 3.12.13, the 3.12 branch tip), in the C locale.

A case is 'op|arg|arg...': integer arguments in decimal, string
arguments as 'x' + the hex of their UTF-8 bytes, '-' for None. The
expected value is the result as compact JSON (json.dumps with
separators=(',', ':'), ASCII only): dates become ISO strings and
tuples lists; bytes become 'b:' + the JSON string of their Latin-1
decoding; an exception is 'E:<ExceptionName>:<message>'.

Ops (fw is the firstweekday given to the constructor):
    isleap y | leapdays y1 y2 | weekday y m d | monthrange y m
    timegm y m d hh mm ss
    name T i                  T in day_name, day_abbr, month_name,
                              month_abbr: T[i]
    cal fw METHOD args...     Calendar(fw).METHOD(*args)
    text fw METHOD args...    TextCalendar(fw).METHOD(*args); for
                              formatweek the args are y m i width and
                              the week is monthdays2calendar(y, m)[i]
    html fw METHOD args...    HTMLCalendar(fw).METHOD(*args)
    htmlcss fw METHOD args... the same with every CSS class attribute
                              changed (see CUSTOM_CSS)
    mod fw OP args...         setfirstweekday(fw), then the module
                              function OP (firstweekday, monthcalendar,
                              week (args as for formatweek), weekheader,
                              month, calendar); setfirstweekday(0) after
    formatstring cols cw sp   cols is a '-' or ','-separated list of
                              string fields
"""

import calendar
import json
import locale
import random
import sys

assert sys.version_info[:2] == (3, 12), sys.version
locale.setlocale(locale.LC_ALL, 'C')

CUSTOM_CSS = dict(
    cssclasses=['d0', 'd1', 'd2', 'd3', 'd4', 'd5', 'd6'],
    cssclasses_weekday_head=['h0', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6'],
    cssclass_noday='empty', cssclass_month_head='mh', cssclass_month='mo',
    cssclass_year_head='yh', cssclass_year='yr')


def x(s):
    return '-' if s is None else 'x' + s.encode('utf-8').hex()


def unx(f):
    return None if f == '-' else bytes.fromhex(f[1:]).decode('utf-8')


def norm(v):
    if isinstance(v, bool) or v is None:
        return v
    if isinstance(v, int):
        return int(v)
    if isinstance(v, str):
        return v
    if hasattr(v, 'isoformat'):
        return v.isoformat()
    if isinstance(v, (list, tuple)):
        return [norm(e) for e in v]
    if hasattr(v, '__iter__'):
        return [norm(e) for e in v]
    raise TypeError(type(v))


def arg(f):
    if f == '-' or f.startswith('x'):
        return unx(f)
    return int(f)


def call(op, args):
    if op == 'isleap':
        return calendar.isleap(*args)
    if op == 'leapdays':
        return calendar.leapdays(*args)
    if op == 'weekday':
        return calendar.weekday(*args)
    if op == 'monthrange':
        return calendar.monthrange(*args)
    if op == 'timegm':
        return calendar.timegm(tuple(args))
    if op == 'name':
        return getattr(calendar, args[0])[args[1]]
    if op in ('cal', 'text', 'html', 'htmlcss'):
        fw, meth, rest = args[0], args[1], args[2:]
        cls = {'cal': calendar.Calendar, 'text': calendar.TextCalendar,
               'html': calendar.HTMLCalendar,
               'htmlcss': calendar.HTMLCalendar}[op]
        obj = cls(fw)
        if op == 'htmlcss':
            for k, v in CUSTOM_CSS.items():
                setattr(obj, k, v)
        if meth == 'firstweekday':
            return obj.firstweekday
        if meth == 'formatweek' and op == 'text':
            y, m, i, w = rest
            return obj.formatweek(obj.monthdays2calendar(y, m)[i], w)
        if meth == 'formatweek':
            y, m, i = rest
            return obj.formatweek(obj.monthdays2calendar(y, m)[i])
        if meth in ('formatmonthname', 'formatmonth') and op != 'text':
            return getattr(obj, meth)(rest[0], rest[1],
                                      withyear=bool(rest[2]))
        if meth == 'formatmonthname' and op == 'text':
            return obj.formatmonthname(rest[0], rest[1], rest[2],
                                       withyear=bool(rest[3]))
        if meth == 'formatyearpage':
            return obj.formatyearpage(rest[0], rest[1], css=rest[2],
                                      encoding=rest[3])
        r = getattr(obj, meth)(*rest)
        return list(r) if meth.startswith('iter') else r
    if op == 'mod':
        fw, fn, rest = args[0], args[1], args[2:]
        try:
            calendar.setfirstweekday(fw)
            if fn == 'firstweekday':
                return calendar.firstweekday()
            if fn == 'week':
                y, m, i, w = rest
                return calendar.week(calendar.c.monthdays2calendar(y, m)[i], w)
            return getattr(calendar, fn)(*rest)
        finally:
            calendar.setfirstweekday(0)
    if op == 'formatstring':
        cols = [] if args[0] == '' else args[0]
        return calendar.formatstring(cols, args[1], args[2])
    raise AssertionError(op)


def run(case):
    f = case.split('|')
    op = f[0]
    if op == 'formatstring':
        cols = [] if f[1] == '-' else [unx(c) for c in f[1].split(',')]
        args = [cols, int(f[2]), int(f[3])]
        args[0] = cols if cols else ''
    elif op in ('cal', 'text', 'html', 'htmlcss', 'mod'):
        args = [int(f[1]), f[2]] + [arg(a) for a in f[3:]]
    elif op == 'name':
        args = [f[1], int(f[2])]
    else:
        args = [arg(a) for a in f[1:]]
    try:
        r = call(op, args)
    except (ValueError, IndexError, LookupError) as e:
        return 'E:%s:%s' % (type(e).__name__, e)
    if isinstance(r, bytes):
        return 'b:' + json.dumps(r.decode('latin-1'))
    s = json.dumps(norm(r), separators=(',', ':'))
    assert s.isascii()
    return s


CASES = []


def add(*parts):
    CASES.append('|'.join(str(p) for p in parts))


rng = random.Random(20261216)
SPECIAL_YEARS = [1, 2, 4, 100, 400, 1582, 1600, 1752, 1899, 1900, 1970,
                 1999, 2000, 2001, 2023, 2024, 2100, 9998, 9999, 0, -1, -4,
                 -100, -400, -401, 10000, 10400, 123456]
MONTHS = list(range(1, 13))
BAD_MONTHS = [0, 13, -1, 100]


def ryear():
    r = rng.random()
    if r < 0.4:
        return rng.choice(SPECIAL_YEARS)
    if r < 0.9:
        return rng.randint(1, 9999)
    return rng.randint(-5000, 20000)


# module functions
for y in SPECIAL_YEARS + [rng.randint(-10000, 30000) for _ in range(40)]:
    add('isleap', y)
for _ in range(80):
    add('leapdays', ryear(), ryear())
for y in SPECIAL_YEARS:
    add('leapdays', y, 2000)
    add('leapdays', -y, y)
for _ in range(300):
    y = ryear()
    m = rng.choice(MONTHS)
    d = rng.randint(1, 31)
    add('weekday', y, m, d)
for y in SPECIAL_YEARS:
    for m in (1, 2, 12):
        add('weekday', y, m, 1)
for d in (0, -1, 32, 29, 30):
    add('weekday', 2023, 2, d)
    add('weekday', 2024, 2, d)
for m in BAD_MONTHS:
    add('weekday', 2024, m, 1)
    add('monthrange', 2024, m)
for y in SPECIAL_YEARS:
    for m in MONTHS:
        add('monthrange', y, m)
for args in [(1970, 1, 1, 0, 0, 0), (2024, 2, 29, 12, 0, 0),
             (1, 1, 1, 0, 0, 0), (9999, 12, 31, 23, 59, 59),
             (2024, 1, 0, 0, 0, 0), (2024, 1, 40, 0, 0, 0),
             (2024, 1, 1, -1, -1, -1), (2024, 1, 1, 25, 61, 61),
             (0, 1, 1, 0, 0, 0), (10000, 1, 1, 0, 0, 0),
             (2024, 0, 1, 0, 0, 0), (2024, 13, 1, 0, 0, 0),
             (1969, 12, 31, 23, 59, 59), (1900, 3, 1, 0, 0, 0)]:
    add('timegm', *args)
for _ in range(60):
    add('timegm', rng.randint(1, 9999), rng.choice(MONTHS),
        rng.randint(-5, 40), rng.randint(-30, 30), rng.randint(-100, 100),
        rng.randint(-100, 100))
for t, n in (('day_name', 7), ('day_abbr', 7), ('month_name', 13),
             ('month_abbr', 13)):
    for i in range(-n - 1, n + 1):
        add('name', t, i)

FWS = [0, 1, 2, 3, 4, 5, 6, 7, -1, 13, -8]

# Calendar data methods
for meth in ('itermonthdates', 'itermonthdays', 'itermonthdays2',
             'itermonthdays3', 'itermonthdays4', 'monthdatescalendar',
             'monthdays2calendar', 'monthdayscalendar'):
    for _ in range(70):
        add('cal', rng.choice(FWS), meth, ryear(), rng.choice(MONTHS))
    for y, m in ((1, 1), (9999, 12), (1, 2), (9999, 11), (0, 12),
                 (10000, 1), (2024, 0), (2024, 13), (2024, 2), (2015, 2)):
        for fw in (0, 6):
            add('cal', fw, meth, y, m)
for fw in FWS:
    add('cal', fw, 'iterweekdays')
    add('cal', fw, 'firstweekday')
for meth in ('yeardatescalendar', 'yeardays2calendar', 'yeardayscalendar'):
    for w in (3, 1, 2, 4, 5, 6, 7, 12, 13, 0, -1):
        add('cal', rng.choice(FWS), meth, rng.choice([2024, 2023, 1900, 4]),
            w)
    add('cal', 0, meth, 1, 3)
    add('cal', 0, meth, 9999, 3)

# TextCalendar
for _ in range(60):
    add('text', rng.choice(FWS), 'formatday', rng.randint(0, 31),
        rng.randint(0, 6), rng.randint(-2, 6))
for d in range(-8, 8):
    for w in (-2, 0, 1, 2, 3, 4, 8, 9, 10, 12):
        add('text', 0, 'formatweekday', d, w)
for fw in FWS:
    for w in (-1, 0, 1, 2, 3, 9, 10):
        add('text', fw, 'formatweekheader', w)
for m in MONTHS + BAD_MONTHS:
    add('text', 0, 'formatmonthname', 2024, m, rng.randint(0, 30),
        rng.randint(0, 1))
add('text', 0, 'formatmonthname', -45, 3, 20, 1)
for _ in range(40):
    add('text', rng.choice(FWS), 'formatweek', ryear(), rng.choice(MONTHS),
        rng.randint(0, 3), rng.randint(-1, 5))
for _ in range(120):
    add('text', rng.choice(FWS), 'formatmonth', ryear(), rng.choice(MONTHS),
        rng.randint(-1, 5), rng.randint(-1, 3))
for m in BAD_MONTHS:
    add('text', 0, 'formatmonth', 2024, m, 0, 0)
for args in [(2024, 2, 1, 6, 3), (2024, 0, 0, 0, 0), (2023, 3, 2, 4, 4),
             (1, 2, 1, 6, 3), (9999, 2, 1, 6, 3), (2024, 2, 1, 6, 1),
             (2024, 2, 1, 6, 2), (2024, 2, 1, 6, 5), (2024, 2, 1, 6, 6),
             (2024, 2, 1, 6, 12), (2024, 2, 1, 6, 13), (2024, 2, 1, 6, 0),
             (2024, 2, 1, 6, -1), (2024, 4, 3, 1, 3), (-12, 2, 1, 6, 3),
             (2024, 1, 1, 10, 4)]:
    add('text', rng.choice(FWS), 'formatyear', *args)

# HTMLCalendar
for op in ('html', 'htmlcss'):
    for d in range(0, 32, 5):
        for wd in (0, 3, 6, -1, 7):
            add(op, 0, 'formatday', d, wd)
    for d in range(-8, 8):
        add(op, 0, 'formatweekday', d)
    for fw in FWS:
        add(op, fw, 'formatweekheader')
    for m in MONTHS + BAD_MONTHS:
        add(op, 0, 'formatmonthname', rng.choice([2024, 1, -5, 12345]), m,
            rng.randint(0, 1))
    for _ in range(30):
        add(op, rng.choice(FWS), 'formatweek', ryear(), rng.choice(MONTHS),
            rng.randint(0, 3))
    for _ in range(40):
        add(op, rng.choice(FWS), 'formatmonth', ryear(), rng.choice(MONTHS),
            rng.randint(0, 1))
    for w in rng.sample((3, 1, 4, 5, 12, 13, 0, -2), 4):
        add(op, rng.choice(FWS), 'formatyear', rng.choice([2024, 1999, 1]), w)
for css, enc in ((x('calendar.css'), '-'), ('-', '-'),
                 (x('caf\u00e9.css'), x('ascii')),
                 (x('\u20ac.css'), x('latin-1')),
                 (x('a.css'), x('UTF8')), (x('a.css'), x('nonesuch'))):
    add('html', 0, 'formatyearpage', 2024, 3, css, enc)
add('html', 6, 'formatyearpage', 1999, 4, x('c.css'), '-')

# module-level interface
for fw in FWS:
    add('mod', fw, 'firstweekday')
    add('mod', fw, 'weekheader', rng.randint(1, 10))
    add('mod', fw, 'monthcalendar', ryear(), rng.choice(MONTHS))
    add('mod', fw, 'week', ryear(), rng.choice(MONTHS), 1, 3)
    add('mod', fw, 'month', ryear(), rng.choice(MONTHS), 0, 0)
for fw in (0, 3, 6):
    add('mod', fw, 'calendar', 2024, 2, 1, 6, 3)
for _ in range(30):
    cols = [x(''.join(rng.choice('ab c') for _ in range(rng.randint(0, 8))))
            for _ in range(rng.randint(0, 4))]
    add('formatstring', ','.join(cols) or '-', rng.randint(-2, 12),
        rng.randint(-1, 7))


# ---- emit -------------------------------------------------------------

def lit(s, indent='    '):
    assert all(32 <= ord(c) < 127 for c in s), s
    s = s.replace("'", "''")
    if not s:
        return "''"
    chunks = [s[i:i + 200] for i in range(0, len(s), 200)]
    return (" +\n" + indent).join("'%s'" % c for c in chunks)


results = [(c, run(c)) for c in CASES]
n = len(results)
w = sys.stdout.write
w('{ calendar_goldens.inc - generated by src/calendar_goldens.py\n'
  '  from CPython %d.%d.%d. Do not edit by hand.\n'
  '  CalendarCases[i] is an operation (see the generator) and\n'
  '  CalendarExpected[i] its CPython result as compact JSON or\n'
  '  E:<Exception>:<message>. }\n\n' % sys.version_info[:3])
w('const\n  CalendarCaseCount = %d;\n' % n)
w('  CalendarCases: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(c) for c, _ in results))
w('\n  );\n')
w('  CalendarExpected: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(e) for _, e in results))
w('\n  );\n')
