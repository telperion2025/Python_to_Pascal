#!/usr/bin/env python3
"""Golden values for the DateTimeLocal unit and for strftime's flags.

Records what CPython 3.12.13's datetime does with local time (naive
timestamp(), fromtimestamp() with its fold, astimezone(), %s) in several
time zones, given as POSIX TZ strings so that no zone database is needed,
and what strftime gives for glibc's flags, widths and modifiers.
Writes units/fpc/DateTimeLocal/datetimelocal_goldens.inc and
units/fpc/DateTimeX/strftime_goldens.inc.
"""
import os
import random
import struct
import sys
import time
from datetime import date, datetime, timedelta, timezone

HERE = os.path.dirname(os.path.abspath(__file__))
UNITS = os.path.join(HERE, '..', 'units', 'fpc')

ZONES = [
    'UTC0',
    'EST5EDT,M3.2.0,M11.1.0',
    'GMT0BST,M3.5.0/1,M10.5.0',
    'CET-1CEST,M3.5.0,M10.5.0/3',
    'AEST-10AEDT,M10.1.0,M4.1.0/3',
    'LHST-10:30LHDT-11,M10.1.0,M4.1.0',
    '<+0545>-5:45',
    '<-0930>9:30',
]
# local times near the changes of those rules, and others
SPOTS = [(3, 10), (11, 3), (3, 31), (10, 27), (4, 7), (10, 6), (7, 4), (1, 1)]


def lit(s):
    out, inq = [], False
    for ch in s.encode('utf-8'):
        if 32 <= ch < 127:
            if not inq:
                out.append("'")
                inq = True
            out.append("''" if ch == 39 else chr(ch))
        else:
            if inq:
                out.append("'")
                inq = False
            out.append('#%d' % ch)
    if inq:
        out.append("'")
    return ''.join(out) or "''"


def run(f):
    try:
        return f()
    except (ValueError, OverflowError, OSError) as e:
        return 'E:' + type(e).__name__


def fields(d):
    return '%d,%d,%d,%d,%d,%d,%d' % (d.year, d.month, d.day, d.hour,
                                     d.minute, d.second, d.microsecond)


def rand_local(rng):
    if rng.random() < 0.75:
        month, day = rng.choice(SPOTS)
        base = datetime(rng.choice([2024, 2024, 1999, 2037]), month, day)
        return base + timedelta(minutes=rng.randrange(-120, 300),
                                microseconds=rng.randrange(1000000))
    return datetime(rng.randrange(1971, 2100), rng.randrange(1, 13),
                    rng.randrange(1, 29), rng.randrange(24),
                    rng.randrange(60), rng.randrange(60))


def local_case(rng):
    d = rand_local(rng)
    fold = rng.randrange(2)
    k = rng.random()
    if k < 0.25:
        return ['ts', fields(d), str(fold)], \
            run(lambda: repr(d.replace(fold=fold).timestamp()))
    if k < 0.55:
        ts = d.replace(fold=fold).timestamp()

        def f():
            r = datetime.fromtimestamp(ts)
            return '%s fold=%d' % (r.isoformat(), r.fold)
        return ['fromts', struct.pack(">d", ts).hex()], run(f)
    if k < 0.7:
        def f():
            r = d.replace(fold=fold).astimezone()
            return '%s %s' % (r.isoformat(), r.tzname())
        return ['aslocal', fields(d), str(fold)], run(f)
    if k < 0.8:
        off = rng.randrange(-840, 841) * 60

        def f():
            r = d.replace(tzinfo=timezone(timedelta(seconds=off)))
            r = r.astimezone()
            return '%s %s' % (r.isoformat(), r.tzname())
        return ['awarelocal', fields(d) + ',%d' % off], run(f)
    if k < 0.9:
        off = rng.randrange(-840, 841) * 60
        return ['astz', fields(d), str(fold), str(off)], \
            run(lambda: d.replace(fold=fold).astimezone(
                timezone(timedelta(seconds=off))).isoformat())
    if k < 0.95:
        fmt = rng.choice(['%s', '%20s', '%_20s', '%-s', '<%020s>', '%Es'])
        return ['fmt', fields(d), fmt], run(lambda: d.strftime(fmt))
    ts = d.timestamp()
    return ['date', struct.pack(">d", ts).hex()], \
        run(lambda: date.fromtimestamp(ts).isoformat())


def strftime_case(rng):
    d = datetime(rng.choice([1, 45, 999, 1899, 1970, 2005, 2024, 9999]),
                 rng.randrange(1, 13), rng.randrange(1, 29),
                 rng.randrange(24), rng.randrange(60), rng.randrange(60),
                 rng.randrange(1000000))
    if rng.random() < 0.3:
        d = d.replace(tzinfo=timezone(timedelta(
            minutes=rng.randrange(-800, 800))))
    fmt = ''
    for _ in range(rng.choice([1, 1, 1, 2, 3])):
        fmt += rng.choice(['', '', 'x', ' ', '\u00e9'])
        fmt += '%'
        for _ in range(rng.choice([0, 1, 1, 1, 2])):
            fmt += rng.choice('_-0+^#')
        if rng.random() < 0.5:
            fmt += str(rng.choice([1, 2, 3, 4, 5, 8, 12, 30, 1100, 99999]
                                  if rng.random() < 0.2
                                  else [1, 2, 3, 4, 5, 8, 12]))
        if rng.random() < 0.15:
            fmt += rng.choice('EO')
        fmt += rng.choice('aAbBcCdDeFgGhHIjklmMnpPrRStTuUVwWxXyYzZf%:'
                          'aAbBcCdDeFgGhHIjklmMnpPrRStTuUVwWxXyYQqLi')
    if rng.random() < 0.03:
        fmt += rng.choice(['%', '%-', '%5', '%E', '%:', '%:z'])
    return fmt, d


def write(path, name, head, cases):
    with open(path, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/datetimelocal_goldens.py from CPython %s '
                '(Linux/glibc).\n  Do not edit. %s }\n\n'
                % (sys.version.split()[0], head))
        f.write('const\n  %sCount = %d;\n' % (name, len(cases)))
        for part, i in (('Ops', 0), ('Expected', 1)):
            f.write('  %s%s: array[0..%d] of string = (\n'
                    % (name, part, len(cases) - 1))
            f.write(',\n'.join('    ' + lit(c[i]) for c in cases) + ');\n')


def main():
    rng = random.Random(20261225)
    cases = []
    for zone in ZONES:
        os.environ['TZ'] = zone
        time.tzset()
        seen = set()
        while len(seen) < 150:
            op, res = local_case(rng)
            key = '\x01'.join([op[0], zone] + op[1:])
            if key not in seen:
                seen.add(key)
                cases.append((key, res))
    write(os.path.join(UNITS, 'DateTimeLocal', 'datetimelocal_goldens.inc'),
          'DtLocal', 'Ops: name, TZ and\n  arguments, #1 between them.',
          cases)
    os.environ['TZ'] = 'UTC0'
    time.tzset()
    cases, seen = [], set()
    while len(cases) < 2500:
        fmt, d = strftime_case(rng)
        off = ''
        if d.tzinfo:
            off = ',%d' % d.utcoffset().total_seconds()
        key = fields(d) + off + '\x01' + fmt
        if key in seen:
            continue
        seen.add(key)
        res = d.strftime(fmt)
        if len(res.encode()) > 200:
            res = 'LEN %d' % len(res.encode())
        cases.append((key, res))
    write(os.path.join(UNITS, 'DateTimeX', 'strftime_goldens.inc'),
          'StrftimeFlag', 'Ops: a datetime,\n  #1, the format.', cases)


if __name__ == '__main__':
    main()
