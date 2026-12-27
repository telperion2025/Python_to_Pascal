#!/usr/bin/env python3.12
"""Record what CPython 3.12's datetime does with tzinfo objects.

Writes units/fpc/DateTimeTz/datetimetz_goldens.inc: lines with an operation,
its arguments and the result, with a bar between them. "!" and the text of
an exception stand for an error. test_DateTimeTz.pas has the same zones.

Run: python3.12 src/datetimetz_goldens.py
"""

import io
import os
import pickle
import random
import sys
import time
import zoneinfo
from datetime import datetime, date, timedelta, timezone, tzinfo
from datetime import time as clock

from pascal_literals import pas
from zoneinfo_goldens import tzif_footer_only

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'DateTimeTz', 'datetimetz_goldens.inc')
FOOTERS = {
    'London': 'GMT0BST,M3.5.0/1,M10.5.0',
    'NewYork': 'EST5EDT,M3.2.0,M11.1.0',
    'Lord': '<+1030>-10:30<+11>-11,M10.1.0,M4.1.0',
    'Same': 'SGT-8',
}
HOUR = timedelta(hours=1)
ZERO = timedelta(0)


class Named(tzinfo):
    def __repr__(self):
        return '<%s>' % self.key

    def tzname(self, dt):
        return self.key


class Fixed(Named):
    """an offset and a daylight saving time in minutes"""

    def __init__(self, offset, dst, key):
        self.offset, self.saving = offset, dst
        self.key = key

    def utcoffset(self, dt):
        return timedelta(minutes=self.offset)

    def dst(self, dt):
        return timedelta(minutes=self.saving)


def first_sunday(dt):
    days = 6 - dt.weekday()
    return dt + timedelta(days) if days else dt


class US(Named):
    """the zones of the United States, as Python's documentation has them"""

    def __init__(self, hours, key):
        self.std, self.key = timedelta(hours=hours), key

    def tzname(self, dt):
        return self.key + ('D' if self.dst(dt) else 'S')

    def utcoffset(self, dt):
        return self.std + self.dst(dt)

    def dst(self, dt):
        if dt is None or dt.tzinfo is None:
            return ZERO
        start = first_sunday(datetime(dt.year, 3, 8, 2))
        end = first_sunday(datetime(dt.year, 11, 1, 2))
        dt = dt.replace(tzinfo=None)
        if start + HOUR <= dt < end - HOUR:
            return HOUR
        if end - HOUR <= dt < end:
            return ZERO if dt.fold else HOUR
        if start <= dt < start + HOUR:
            return HOUR if dt.fold else ZERO
        return ZERO

    def fromutc(self, dt):
        start = first_sunday(datetime(dt.year, 3, 8, 2)).replace(tzinfo=self)
        end = first_sunday(datetime(dt.year, 11, 1, 2)).replace(tzinfo=self)
        std_time = dt + self.std
        dst_time = std_time + HOUR
        if end <= dst_time < end + HOUR:
            return std_time.replace(fold=1)
        if std_time < start or dst_time >= end:
            return std_time
        return dst_time


class Rule(US):
    """the same rules with the fromutc() of the base class"""
    fromutc = tzinfo.fromutc


class NoAnswer(Named):
    key = 'none'

    def utcoffset(self, dt):
        return None

    dst = utcoffset
    tzname = utcoffset


class DstNone(Fixed):
    def dst(self, dt):
        return None


class Flip(Named):
    """the offset depends on the fold"""
    key = 'flip'

    def utcoffset(self, dt):
        return HOUR * (1 + (dt.fold if dt else 0))

    def dst(self, dt):
        return ZERO


class DstLater(Fixed):
    """dst() has no answer after noon"""

    def dst(self, dt):
        return None if dt is None or dt.hour >= 12 else HOUR


class Bare(tzinfo):
    def __repr__(self):
        return '<bare>'


def footer_zone(name):
    return zoneinfo.ZoneInfo.from_file(
        io.BytesIO(tzif_footer_only(FOOTERS[name])), key=name)


ZONES = {
    '-': None, 'utc': timezone.utc, 'none': NoAnswer(), 'bare': Bare(),
    'East': US(-5, 'E'), 'Pacific': US(-8, 'P'), 'Rule': Rule(-5, 'R'),
    'flip': Flip(), 'plus': Fixed(90, 0, 'plus'),
    'summer': Fixed(120, 60, '100%z'), 'other': Fixed(-300, 0, 'E\xe9'),
    'day': Fixed(1440, 0, 'day'), 'minus': Fixed(-1440, 0, 'minus'),
    'most': Fixed(1439, 0, 'most'), 'dstnone': DstNone(60, 0, 'dstnone'),
    'later': DstLater(60, 0, 'later'),
    'badst': Fixed(60, 1440, 'badst'),
    **{name: footer_zone(name) for name in FOOTERS},
}


def zone(text):
    """tz:MICROSECONDS or tz:MICROSECONDS:NAME are timezone objects"""
    if text not in ZONES:
        kind, us, *name = text.split(':', 2)
        ZONES[text] = timezone(timedelta(microseconds=int(us)), *name)
    return ZONES[text]


def dt(text):
    *n, z = text.split(',')
    n = [int(x) for x in n]
    return datetime(*n[:7], tzinfo=zone(z), fold=n[7])


def tm(text):
    *n, z = text.split(',')
    n = [int(x) for x in n]
    return clock(*n[:4], tzinfo=zone(z), fold=n[4])


def td(text):
    return timedelta(*map(int, text.split(',')))


def dumps(x, protocol):
    """the pickle in hex, after a look at the way back"""
    data = pickle.dumps(x, int(protocol))
    assert type(pickle.loads(data)) is type(x)
    return data.hex()


def show(x):
    if isinstance(x, datetime):
        return '%s fold=%d' % (x.isoformat(), x.fold)
    if isinstance(x, timedelta):
        return '%d,%d,%d' % (x.days, x.seconds, x.microseconds)
    return str(x)


def attempt(*functions):
    """the results of some functions, each with its error"""
    out = []
    for f in functions:
        try:
            out.append(show(f()))
        except Exception as e:
            out.append('!' + str(e))
    return '~'.join(out)


def info(x):
    return attempt(x.isoformat, lambda: repr(x), x.utcoffset, x.dst,
                   x.tzname, lambda: x.strftime('%H %z %:z %Z %%Z %f'))


def order(a, b):
    return a == b, (a > b) - (a < b)


def compare(a, b):
    return attempt(lambda: a == b, lambda: order(a, b)[1])


def names(tz):
    return attempt(lambda: repr(tz), lambda: str(tz))


OPS = {
    'info': lambda x: info(dt(x)),
    'tinfo': lambda x: info(tm(x)),
    'iso': lambda x, sep, spec: dt(x).isoformat(sep, spec),
    'tiso': lambda x, spec: tm(x).isoformat(spec),
    'fmt': lambda x, fmt: dt(x).strftime(fmt),
    'tfmt': lambda x, fmt: tm(x).strftime(fmt),
    'str': lambda x: str(dt(x)),
    'as': lambda x, z: dt(x).astimezone(zone(z)),
    'cmp': lambda a, b: compare(dt(a), dt(b)),
    'tcmp': lambda a, b: compare(tm(a), tm(b)),
    'diff': lambda a, b: dt(a) - dt(b),
    'add': lambda a, d: dt(a) + td(d),
    'sub': lambda a, d: dt(a) - td(d),
    'tuple': lambda x: ','.join(map(str, dt(x).timetuple())),
    'utctuple': lambda x: ','.join(map(str, dt(x).utctimetuple())),
    'ts': lambda x: repr(dt(x).timestamp()),
    'fromts': lambda t, z: datetime.fromtimestamp(float(t), zone(z)),
    'fromiso': lambda s: repr(datetime.fromisoformat(s)),
    'tfromiso': lambda s: repr(clock.fromisoformat(s)),
    'strp': lambda s, f: repr(datetime.strptime(s, f)),
    'combine': lambda x, t: datetime.combine(dt(x).date(), tm(t)),
    'names': lambda z: names(zone(z)),
    'same': lambda a, b: zone(a) == zone(b),
    'pickle': lambda x, p: dumps(dt(x), p),
    'tpickle': lambda x, p: dumps(tm(x), p),
    'zpickle': lambda z, p: dumps(zone(z), p),
    'datepickle': lambda x, p: dumps(dt(x).date(), p),
    'dpickle': lambda x, p: dumps(td(x), p),
    'hash': lambda x: hash(dt(x)),
    'thash': lambda x: hash(tm(x)),
    'zhash': lambda z: hash(zone(z)),
    'datehash': lambda x: hash(dt(x).date()),
    'dhash': lambda x: hash(td(x)),
    'dmake': lambda *a: timedelta(*map(float, a)),
    'ddiv': lambda a, n: td(a) / int(n),
    'dfloor': lambda a, n: td(a) // int(n),
    'dquot': lambda a, b: td(a) // td(b),
    'dmod': lambda a, b: td(a) % td(b),
    'dtrue': lambda a, b: repr(td(a) / td(b)),
}

NAMED = ['utc', 'none', 'bare', 'East', 'Pacific', 'Rule', 'flip', 'plus',
         'summer', 'other', 'day', 'minus', 'most', 'dstnone', 'later',
         'badst', *FOOTERS, 'tz:0', 'tz:3600000000', 'tz:3600000000:CET',
         'tz:0:Z', "tz:-12345000006:it's", 'tz:-86399999999',
         'tz:86399999999', 'tz:0:', 'tz:20700000000']
SANE = ['utc', 'East', 'Pacific', 'Rule', 'flip', 'plus', 'summer', 'other',
        'most', *FOOTERS, 'tz:3600000000:CET', 'tz:-12345000006:it\'s']
# days near the changes of the clocks, and others
DAYS = [(2024, 3, 10), (2024, 11, 3), (2024, 3, 31), (2024, 10, 27),
        (2024, 4, 7), (2024, 10, 6), (2024, 7, 4), (2025, 1, 1),
        (2024, 2, 29)]


def moments(rng, zones, n):
    for _ in range(n):
        y, m, d = rng.choice(DAYS)
        yield ','.join(map(str, (
            y, m, d, rng.choice([0, 1, 1, 2, 2, 3, 6, 7, 12, 23]),
            rng.choice([0, 30, 59]), rng.choice([0, 0, 5]),
            rng.choice([0, 0, 0, 123456, 7000]), rng.randrange(2),
            rng.choice(zones))))


def times(rng, n):
    for _ in range(n):
        yield ','.join(map(str, (
            rng.randrange(24), rng.choice([0, 30]), rng.choice([0, 59]),
            rng.choice([0, 0, 5000]), rng.randrange(2),
            rng.choice(NAMED + ['-']))))


def deltas(rng, n):
    for _ in range(n):
        yield '%d,%d,%d' % (
            rng.choice([0, 0, 1, -1, 400, -999999999, 999999999, 12345]),
            rng.randrange(-90000, 90000), rng.choice([0, 1, -5, 999999]))


def cases():
    rng = random.Random(163)
    every = NAMED + ['-']
    for z in every:
        yield 'names', z
        yield 'names', z
        for day in ((2024, 7, 4, 1, 30, 0, 0, 0), (2024, 11, 3, 1, 30, 5, 6,
                                                   1)):
            yield 'info', ','.join(map(str, day)) + ',' + z
        yield 'tinfo', '1,2,0,0,0,' + z
    for bad in ('tz:86400000000', 'tz:-86400000000', 'tz:86400000000000:x'):
        yield 'names', bad
    for a in ('utc', 'tz:0', 'tz:0:Z', 'tz:3600000000', 'plus', 'none'):
        for b in ('utc', 'tz:0:Z', 'tz:3600000000:CET', 'plus'):
            yield 'same', a, b
    for x in moments(rng, every, 60):
        yield 'info', x
    for x in moments(rng, SANE + ['-'], 60):
        yield 'iso', x, rng.choice([' ', 'T', '\u20ac']), rng.choice(
            ['auto', 'hours', 'minutes', 'seconds', 'milliseconds',
             'microseconds', 'days'])
        yield 'fmt', x, rng.choice(
            ['%Y-%m-%d %H:%M:%S.%f %Z%z', '%%z %:z %', '%a %-d %b %Z', '%:',
             '%:x %Z', '%c', '\u20ac%Z%%'])
        yield 'str', x
        yield 'tuple', x
        yield 'utctuple', x
        if not x.endswith('-'):
            yield 'ts', x
    for x in moments(rng, [z for z in NAMED], 500):
        yield 'as', x, rng.choice(SANE if rng.random() < .8 else NAMED)
    groups = [('East', 'Rule', 'NewYork', 'tz:-18000000000'),
              ('London', 'utc', 'tz:0:Z'), every]
    for _ in range(500):
        group = rng.choice(groups)
        a, b = moments(rng, group, 2)
        if rng.random() < .6:
            # the same clock, or the same moment
            b = a.rpartition(',')[0] + ',' + b.rpartition(',')[2]
            if rng.random() < .5:
                try:
                    c = dt(a).astimezone(zone(b.rpartition(',')[2]))
                    b = c.strftime('%Y,%m,%d,%H,%M,%S,%f,') + '%d,%s' % (
                        c.fold, b.rpartition(',')[2])
                except Exception:
                    pass
        yield 'cmp', a, b
        yield 'diff', a, b
    for x, d in zip(moments(rng, SANE, 60), deltas(rng, 60)):
        yield 'add', x, d
        yield 'sub', x, d
    for text in ('0', '1.5', '1710054000.123456', '1730611800', '-1e9',
                 '1730615400.25', '1711846800', '2e11', '3e11', 'nan'):
        for z in SANE:
            yield 'fromts', text, z
    for s in ('2024-01-02', '2024-01-02T03:04:05Z', '2024-01-02 03:04+00:00',
              '2024-01-02T03:04:05.5+01:30', '20240102T030405-00:00:01',
              '2024-01-02T03:04:05-12:34:56.789012', '2024-01-02T03+24:00',
              '2024-01-02T03:04:05+', 'x'):
        yield 'fromiso', s
        if 'T' in s:
            yield 'tfromiso', s.partition('T')[2]
    for s, f in (('2024 +0000', '%Y %z'), ('2024 UTC', '%Y %Z'),
                 ('2024 UTC +0100', '%Y %Z %z'), ('2024 GMT Z', '%Y %Z %z'),
                 ('2024 -01:02:03.4', '%Y %z'), ('2024 +2400', '%Y %z'),
                 ('2024', '%Y'), ('24', '%Y')):
        yield 'strp', s, f
    for t in times(rng, 60):
        yield 'tinfo', t
        yield 'tiso', t, rng.choice(['auto', 'hours', 'milliseconds', 'x'])
        yield 'tfmt', t, rng.choice(['%c %Z', '%H%z', '%:z %j', '%p%f'])
        yield 'combine', '2024,7,4,0,0,0,0,0,-', t
    for a, b in zip(times(rng, 200), times(rng, 200)):
        if rng.random() < .5:
            b = a.rpartition(',')[0] + ',' + b.rpartition(',')[2]
        yield 'tcmp', a, b
    for x in ('2024,2,30,0,0,0,0,0,utc', '2024,1,1,24,0,0,0,0,-',
              '2024,1,1,0,0,0,0,2,utc', '1,1,1,0,0,0,0,0,plus',
              '9999,12,31,23,59,59,999999,0,East'):
        yield 'info', x
        yield 'as', x, 'utc'
        yield 'ts', x if not x.endswith('-') else x[:-1] + 'utc'
        yield 'utctuple', x
    numbers = ['0', '1', '-1', '0.5', '1.5', '-2.5', '0.1', '1e-7', '1e3',
               '123456.789', '-0.3', '2.5', '1e10', 'inf', 'nan']
    for _ in range(200):
        yield ('dmake', *(rng.choice(numbers) if rng.random() < .4 else '0'
                          for _ in range(7)))
    for a, b in zip(deltas(rng, 150), deltas(rng, 150)):
        yield 'ddiv', a, rng.choice([1, 2, 3, -7, 1000, 10 ** 12, 0])
        yield 'dfloor', a, rng.choice([1, 2, 3, -7, 1000, 0])
        yield 'dmod', a, b
        yield 'dtrue', a, b
        if b != '0,0,0':
            yield 'dquot', a, b
    yield 'dquot', '1,2,3', '0,0,0'
    yield 'dtrue', '1,2,3', '0,0,0'
    yield from (('zhash', z) for z in NAMED if z[:2] in ('ut', 'tz'))
    for x in moments(rng, every, 200):
        yield 'hash', x
        yield 'datehash', x
    yield 'hash', '1,1,1,0,0,0,0,0,-'
    yield 'hash', '9999,12,31,23,59,59,999999,0,tz:-86399999999'
    for x in times(rng, 100):
        yield 'thash', x
    for x in deltas(rng, 100):
        yield 'dhash', x
    # zones that can be pickled; the zones of files give an error
    known = [z for z in NAMED if z[:2] in ('ut', 'tz')]
    yield from (('zpickle', z, p) for z in known + list(FOOTERS)
                for p in range(6))
    for n, x in enumerate(moments(rng, known + ['-', 'London'], 60)):
        yield 'pickle', x, n % 6
        yield 'datepickle', x, n % 6
    for n, x in enumerate(times(rng, 200)):
        if x.rpartition(',')[2] in known + ['-', 'Same']:
            yield 'tpickle', x, n % 6
    for n, x in enumerate(deltas(rng, 40)):
        yield 'dpickle', x, n % 6
    # from here on with the zone of the host
    for host in ('CET-1CEST,M3.5.0,M10.5.0/3', 'EST5EDT,M3.2.0,M11.1.0'):
        yield 'settz', host
        for x in moments(rng, ['-', '-', 'none', 'utc', 'London'], 120):
            yield 'as', x, rng.choice(['-', '-', 'utc', 'East'])
        for x in moments(rng, ['-'], 40):
            yield 'ts', x
        for text in ('0', '1730611800', '1730615400.25', '1711846800',
                     '1729990800', '1729994400'):
            yield 'fromts', text, '-'
        for s in ('2024 CET', '2024 EDT', '2024 EST -0500'):
            yield 'strp', s, '%Y %Z' + (' %z' if '-' in s else '')


def main():
    if sys.version_info[:2] != (3, 12):
        sys.exit('needs CPython 3.12')
    if os.environ.get('PYTHONHASHSEED') != '0':
        # Python reads this at its start only
        os.environ['PYTHONHASHSEED'] = '0'
        os.execv(sys.executable, [sys.executable, '-B', __file__])
    os.environ['TZ'] = 'UTC0'
    time.tzset()
    lines, seen = [], set()
    for op, *args in cases():
        args = list(map(str, args))
        if op == 'settz':
            os.environ['TZ'] = args[0]
            time.tzset()
            seen.clear()
            result = ''
        elif (op, *args) in seen:
            continue
        else:
            seen.add((op, *args))
            result = attempt(lambda: OPS[op](*args))
        lines.append('|'.join([op, *args, result]))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Written by src/datetimetz_goldens.py with CPython %s; do '
                'not edit. }\n\nconst\n' % sys.version.split()[0])
        f.write('  { the zones that ZoneInfo reads from the data of a file '
                '}\n  cZoneNames: array[0..%d] of string = (%s);\n'
                % (len(FOOTERS) - 1, ', '.join(map(pas, FOOTERS))))
        f.write('  cZoneData: array[0..%d] of string = (\n%s);\n'
                % (len(FOOTERS) - 1, ',\n'.join(
                    '    ' + pas(tzif_footer_only(x).hex())
                    for x in FOOTERS.values())))
        f.write('  cTzCases: array[0..%d] of string = (\n'
                % (len(lines) - 1))
        f.write(',\n'.join('    ' + pas(line) for line in lines) + ');\n')
    print(len(lines), 'cases')


if __name__ == '__main__':
    main()
