"""Record CPython datetime behaviour as goldens for the DateTimeX port.

Run with CPython 3.12 (the checked-in .inc was made with 3.12.13 on
Linux, so strftime's libc codes follow glibc):

    python3.12 src/datetime_goldens.py

Writes units/fpc/DateTimeX/datetime_goldens.inc. Each case is an op
name and its arguments joined by #1, and the expected text: the
result, or 'ERR ' + the exception message. Floats travel as the hex of
their IEEE-754 bits. A datetime travels as y,m,d,H,M,S,us[,offset]
(offset in seconds; absent means naive); a timedelta as d,s,us.
"""

import os
import random
import struct
import sys
import time as time_module
import warnings
from datetime import date, datetime, time, timedelta, timezone
from pathlib import Path

OUT = (Path(__file__).resolve().parents[1] / 'units' / 'fpc' /
       'DateTimeX' / 'datetime_goldens.inc')

ERRORS = (ValueError, OverflowError, TypeError, ZeroDivisionError,
          OSError)


def fhex(x):
    return '%016x' % struct.unpack('<Q', struct.pack('<d', x))[0]


def dt_args(dt):
    s = '%d,%d,%d,%d,%d,%d,%d' % (dt.year, dt.month, dt.day, dt.hour,
                                  dt.minute, dt.second, dt.microsecond)
    if dt.tzinfo is not None:
        s += ',%d' % (dt.utcoffset() // timedelta(seconds=1))
    return s


def td_args(td):
    return '%d,%d,%d' % (td.days, td.seconds, td.microseconds)


def pick_year(rng):
    r = rng.random()
    if r < 0.15:
        return rng.choice([1, 2, 99, 100, 999, 1000, 9998, 9999])
    if r < 0.25:
        return rng.choice([1600, 1700, 1800, 1900, 2000, 2100, 2400])
    return rng.randint(1, 9999)


def rand_date(rng):
    y = pick_year(rng)
    m = rng.randint(1, 12)
    dim = (date(y, m % 12 + 1, 1) - timedelta(days=1)).day if m < 12 \
        else 31
    d = rng.choice([1, dim, rng.randint(1, dim)])
    return date(y, m, d)


def rand_offset(rng):
    r = rng.random()
    if r < 0.2:
        return 0
    if r < 0.6:
        return rng.choice([-1, 1]) * rng.randint(0, 14) * 3600 + \
            rng.choice([0, 1800, 2700])
    if r < 0.8:
        return rng.choice([-86399, 86399, 1, -1, 59, -59])
    return rng.randint(-86399, 86399)


def rand_dt(rng, aware=None):
    d = rand_date(rng)
    us = rng.choice([0, 0, 999999, rng.randint(0, 999999),
                     rng.randint(0, 999) * 1000])
    dt = datetime(d.year, d.month, d.day, rng.randint(0, 23),
                  rng.randint(0, 59), rng.randint(0, 59), us)
    if aware is None:
        aware = rng.random() < 0.5
    if aware:
        dt = dt.replace(tzinfo=timezone(timedelta(seconds=rand_offset(rng))))
    return dt


def rand_td_parts(rng):
    def big():
        return rng.choice([
            rng.randint(-10, 10), rng.randint(-10**6, 10**6),
            rng.randint(-10**9, 10**9), rng.randint(-10**12, 10**12),
            rng.choice([999999999, -999999999, 1000000000, -1000000000]),
        ])
    r = rng.random()
    if r < 0.3:
        return (rng.randint(-1000, 1000), rng.randint(-100000, 100000),
                rng.randint(-10**7, 10**7))
    if r < 0.5:
        return (rng.choice([999999999, -999999999]),
                rng.choice([0, 86399, -1, 1]),
                rng.choice([0, 999999, -1, 1]))
    return (big(), big(), big())


def rand_td(rng):
    while True:
        try:
            return timedelta(*rand_td_parts(rng))
        except OverflowError:
            pass


def rand_float(rng):
    return rng.choice([
        rng.uniform(-10, 10), rng.uniform(-1e6, 1e6),
        rng.choice([0.5, -0.5, 1.5, 2.5, 1e-7, 1e-12, 3.0, 1e9, 1e15,
                    1e300, -1e-300, 0.1, 7.0, 1 / 3]),
        rng.randint(-50, 50) / 4,
    ])


# ---- fromisoformat strings ----

def iso_date_text(rng, d):
    r = rng.random()
    if r < 0.6:
        return d.isoformat()
    if r < 0.75:
        return d.strftime('%Y%m%d') if d.year >= 1000 else \
            '%04d%02d%02d' % (d.year, d.month, d.day)
    y, w, wd = d.isocalendar()
    if r < 0.85:
        return '%04d-W%02d-%d' % (y, w, wd)
    if r < 0.92:
        return '%04d-W%02d' % (y, w)
    return '%04dW%02d%d' % (y, w, wd)


def iso_time_text(rng):
    h, mi, s = rng.randint(0, 24), rng.randint(0, 59), rng.randint(0, 59)
    r = rng.random()
    if r < 0.15:
        t = '%02d' % h
    elif r < 0.3:
        t = '%02d:%02d' % (h, mi)
    elif r < 0.4:
        t = '%02d%02d' % (h, mi)
    elif r < 0.5:
        t = '%02d%02d%02d' % (h, mi, s)
    else:
        t = '%02d:%02d:%02d' % (h, mi, s)
        if rng.random() < 0.6:
            n = rng.choice([1, 2, 3, 4, 5, 6, 6, 7, 9])
            t += rng.choice('.,') + ''.join(
                rng.choice('0123456789') for _ in range(n))
    if rng.random() < 0.5:
        r = rng.random()
        if r < 0.2:
            t += rng.choice('Zz')
        else:
            sign = rng.choice('+-')
            oh, om, os_ = rng.randint(0, 24), rng.randint(0, 59), \
                rng.randint(0, 59)
            form = rng.choice(['%02d', '%02d:%02d', '%02d%02d',
                               '%02d:%02d:%02d', '%02d%02d%02d',
                               '%02d:%02d:%02d.%06d'])
            args = (oh, om, os_, rng.randint(0, 999999))[:form.count('%')]
            t += sign + form % args
    return t


def mutate(rng, s):
    if not s:
        return s
    i = rng.randrange(len(s))
    op = rng.random()
    if op < 0.3:
        return s[:i] + s[i + 1:]
    if op < 0.6:
        return s[:i] + rng.choice('0123456789-:T .WZ+x') + s[i:]
    return s[:i] + rng.choice('0123456789-:T .WZ+x') + s[i + 1:]


def iso_string(rng, with_time):
    s = iso_date_text(rng, rand_date(rng))
    if with_time and rng.random() < 0.8:
        s += rng.choice('T T t') + iso_time_text(rng)
    if rng.random() < 0.25:
        s = mutate(rng, s)
    return s


# ---- strftime / strptime ----

FMT_CODES = list('aAbBdHIjmMpSUwWyYfzZ%VGueCDTRnthcxXrFgPkl')


def rand_fmt(rng):
    parts = []
    for _ in range(rng.randint(1, 6)):
        r = rng.random()
        if r < 0.8:
            parts.append('%' + rng.choice(FMT_CODES))
        elif r < 0.85:
            parts.append('%:z')
        elif r < 0.9:
            parts.append('%' + rng.choice('QkqvJ'))
        else:
            parts.append(rng.choice([' ', '-', '/', ':', 'T', 'x', '  ',
                                     '<>', '.']))
    return ''.join(parts)


PARSE_CODES = list('aAbBdHIjmMpSUwWyYfzZ%')


def rand_parse_case(rng):
    dt = rand_dt(rng, aware=rng.random() < 0.3)
    codes = rng.sample(PARSE_CODES, rng.randint(1, 6))
    if rng.random() < 0.15:
        codes += rng.choice([['G', 'V', 'u'], ['G', 'V'], ['V', 'a'],
                             ['G', 'V', 'A'], ['Y', 'V', 'w'], ['G', 'j'],
                             ['U', 'w'], ['W', 'a'], ['C']])
    codes = list(dict.fromkeys(codes))
    seps = [rng.choice(['', ' ', '-', ':', '/', '  ']) for _ in codes]
    fmt = ''.join('%' + c + s for c, s in zip(codes, seps)).strip() \
        or '%Y'
    try:
        text = dt.strftime(fmt.replace('%C', '%y'))
    except ValueError:
        text = ''
    r = rng.random()
    if r < 0.2:
        text = mutate(rng, text)
    elif r < 0.25:
        text = text.upper() if rng.random() < 0.5 else text.lower()
    elif r < 0.3:
        text = ' ' + text + rng.choice(['', ' ', 'x'])
    return text, fmt


# ---- cases ----

def run(thunk):
    try:
        return thunk()
    except ERRORS as e:
        return 'ERR ' + str(e)


def gen_case(rng):
    k = rng.random()
    if k < 0.06:
        y = rng.choice([pick_year(rng), rng.randint(-3, 3),
                        rng.randint(9998, 10001)])
        m = rng.choice([rng.randint(1, 12), rng.randint(-1, 14)])
        d = rng.choice([rng.randint(1, 31), rng.randint(-1, 32), 28, 29,
                        30, 31])
        return ['date', str(y), str(m), str(d)], \
            run(lambda: date(y, m, d).isoformat())
    if k < 0.10:
        y, mo = pick_year(rng), rng.randint(-1, 13)
        h = rng.choice([rng.randint(0, 23), rng.randint(-1, 25)])
        mi = rng.choice([rng.randint(0, 59), rng.randint(-1, 61)])
        s = rng.choice([rng.randint(0, 59), rng.randint(-1, 61)])
        us = rng.choice([rng.randint(0, 999999), -1, 1000000])
        args = [y, mo, rng.randint(1, 28), h, mi, s, us]
        return ['dt'] + [str(a) for a in args], \
            run(lambda: datetime(*args).isoformat())
    if k < 0.14:
        d = rand_date(rng)
        y, w, wd = d.isocalendar()
        return ['cal', str(d.year), str(d.month), str(d.day)], \
            '%d,%d,%d,%d,%d-%d-%d' % (d.toordinal(), d.weekday(),
                                      d.isoweekday(),
                                      d.timetuple().tm_yday, y, w, wd)
    if k < 0.17:
        n = rng.choice([rng.randint(1, 3652059), rng.randint(-2, 2),
                        rng.randint(3652058, 3652062), 2**31 - 1,
                        -2**31])
        return ['ford', str(n)], run(lambda: date.fromordinal(n).isoformat())
    if k < 0.21:
        d = rand_date(rng)
        n = rng.choice([rng.randint(-1000, 1000),
                        rng.randint(-3652059, 3652059)])
        return ['addd', str(d.year), str(d.month), str(d.day), str(n)], \
            run(lambda: (d + timedelta(days=n)).isoformat())
    if k < 0.23:
        a, b = rand_date(rng), rand_date(rng)
        return ['ddiff', '%d,%d,%d' % (a.year, a.month, a.day),
                '%d,%d,%d' % (b.year, b.month, b.day)], \
            str((a - b).days)
    if k < 0.29:
        s = iso_string(rng, False)
        return ['diso', s], run(lambda: date.fromisoformat(s).isoformat())
    if k < 0.40:
        s = iso_string(rng, True)
        return ['dtiso', s], \
            run(lambda: datetime.fromisoformat(s).isoformat())
    if k < 0.48:
        dt, td = rand_dt(rng), rand_td(rng)
        if rng.random() < 0.5:
            td = timedelta(days=rng.randint(-400, 400),
                           seconds=rng.randint(-10**6, 10**6),
                           microseconds=rng.randint(-10**7, 10**7))
        sub = rng.random() < 0.4
        return ['dtsub' if sub else 'dtadd', dt_args(dt), td_args(td)], \
            run(lambda: (dt - td if sub else dt + td).isoformat())
    if k < 0.53:
        a = rand_dt(rng)
        r = rng.random()
        if r < 0.3:
            b = a + timedelta(microseconds=rng.randint(-10**11, 10**11))
        else:
            b = rand_dt(rng, aware=(a.tzinfo is not None)
                        if r < 0.9 else None)
        return ['dtdiff', dt_args(a), dt_args(b)], run(lambda: str(a - b))
    if k < 0.56:
        dt = rand_dt(rng, aware=True)
        return ['utc', dt_args(dt)], \
            run(lambda: (dt - dt.utcoffset()).replace(
                tzinfo=timezone.utc).isoformat())
    if k < 0.58:
        off = rng.choice([rand_offset(rng), 86400, -86400,
                          rng.randint(-200000, 200000)])
        return ['off', str(off)], \
            run(lambda: datetime(2000, 1, 1, tzinfo=timezone(
                timedelta(seconds=off))).isoformat())
    if k < 0.66:
        parts = rand_td_parts(rng)
        return ['td', '%d,%d,%d' % parts], \
            run(lambda: str(timedelta(*parts)))
    if k < 0.76:
        a = rand_td(rng)
        r = rng.random()
        if r < 0.2:
            n = rng.choice([rng.randint(-5, 5), rng.randint(-10**6, 10**6),
                            rng.randint(-10**12, 10**12)])
            return ['tdmul', td_args(a), str(n)], run(lambda: str(a * n))
        f = rand_float(rng)
        if r < 0.45:
            return ['tdmulf', td_args(a), fhex(f)], run(lambda: str(a * f))
        if r < 0.65:
            if rng.random() < 0.1:
                f = 0.0
            return ['tddivf', td_args(a), fhex(f)], run(lambda: str(a / f))
        if r < 0.8:
            return ['tdtot', td_args(a)], repr(a.total_seconds())
        b = rand_td(rng)
        op = rng.choice(['tdadd', 'tdsub', 'tdneg', 'tdabs', 'tdcmp'])
        fn = {'tdadd': lambda: str(a + b), 'tdsub': lambda: str(a - b),
              'tdneg': lambda: str(-a), 'tdabs': lambda: str(abs(a)),
              'tdcmp': lambda: str((a > b) - (a < b))}[op]
        return [op, td_args(a), td_args(b)], run(fn)
    if k < 0.86:
        dt = rand_dt(rng)
        fmt = rand_fmt(rng)
        return ['ftime', dt_args(dt), fmt], run(lambda: dt.strftime(fmt))
    if k < 0.88:
        d = rand_date(rng)
        fmt = rand_fmt(rng)
        return ['fdate', '%d,%d,%d' % (d.year, d.month, d.day), fmt], \
            run(lambda: d.strftime(fmt))
    text, fmt = rand_parse_case(rng)
    return ['ptime', text, fmt], \
        run(lambda: datetime.strptime(text, fmt).isoformat())


# ---- API cases (appended after the first 4000; own RNG stream) ----

def rand_ts(rng):
    r = rng.random()
    if r < 0.3:
        return rng.uniform(-62135596800.0, 253402300799.0)
    if r < 0.5:
        return float(rng.randint(-62135596800, 253402300799)) + \
            rng.choice([0.0, 0.5, 0.25, 1e-6, 5e-7, 1.5e-6, 2.5e-6,
                        0.9999995, -0.5, 0.0000005])
    if r < 0.6:
        return rng.choice([0.0, -0.0, 1e-7, -1e-7, 0.4999995, -1.0,
                           -62135596800.0, -62135596801.0,
                           253402300799.0, 253402300800.0,
                           253402300799.9999995, -62135596800.0000005])
    if r < 0.7:
        return rng.uniform(-1e12, 1e12)
    if r < 0.8:
        return rng.choice([9.3e18, -9.3e18, 1e19, float('inf'),
                           float('-inf'), float('nan'), 9.2e18 * 0.5,
                           1e15, -1e15])
    return rng.uniform(-2e9, 2e9)


def gen_api_case(rng):
    k = rng.random()
    if k < 0.15:
        y = rng.choice([pick_year(rng), 0, 10000, -1])
        w = rng.choice([rng.randint(1, 52), 53, 0, 54, -1])
        d = rng.choice([rng.randint(1, 7), 0, 8])
        return ['fromisocal', str(y), str(w), str(d)], \
            run(lambda: date.fromisocalendar(y, w, d).isoformat())
    if k < 0.25:
        d = rand_date(rng)
        return ['isocal', '%d,%d,%d' % (d.year, d.month, d.day)], \
            '%d,%d,%d' % tuple(d.isocalendar())
    if k < 0.35:
        dt = rand_dt(rng)
        return ['ctime', dt_args(dt)], dt.ctime()
    if k < 0.45:
        dt = rand_dt(rng)
        return ['combine', dt_args(dt)], \
            datetime.combine(dt.date(), dt.timetz()).isoformat()
    if k < 0.55:
        dt = rand_dt(rng, aware=True)
        return ['ts', dt_args(dt)], repr(dt.timestamp())
    if k < 0.7:
        s = iso_time_text(rng)
        if rng.random() < 0.3:
            s = 'T' + s
        if rng.random() < 0.25:
            s = mutate(rng, s)
        return ['tiso', s], run(lambda: time.fromisoformat(s).isoformat())
    ts = rand_ts(rng)
    if k < 0.85:
        off = rand_offset(rng)
        return ['fromts', fhex(ts), str(off)], \
            run(lambda: datetime.fromtimestamp(
                ts, timezone(timedelta(seconds=off))).isoformat())
    with warnings.catch_warnings():
        warnings.simplefilter('ignore', DeprecationWarning)
        return ['utcfromts', fhex(ts)], \
            run(lambda: datetime.utcfromtimestamp(ts).isoformat())


def lit(s):
    b = s.encode('utf-8')
    if not b:
        return "''"
    parts = []
    for i in range(0, len(b), 200):
        chunk = b[i:i + 200]
        out, inq = [], False
        for ch in chunk:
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
        parts.append(''.join(out))
    return ' +\n    '.join(parts)


def main():
    # strptime's %Z names come from time.tzname; pin them.
    os.environ['TZ'] = 'UTC'
    time_module.tzset()
    rng = random.Random(20261220)
    cases = []
    seen = set()
    while len(cases) < 4000:
        op, res = gen_case(rng)
        key = '\x01'.join(op)
        if key in seen:
            continue
        seen.add(key)
        cases.append((key, res))
    rng = random.Random(202612202)
    while len(cases) < 5000:
        op, res = gen_api_case(rng)
        key = '\x01'.join(op)
        if key in seen:
            continue
        seen.add(key)
        cases.append((key, res))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/datetime_goldens.py from CPython %s '
                'datetime (Linux/glibc strftime). Do not edit.\n'
                '  Ops: name #1 args; datetimes y,m,d,H,M,S,us[,offset];'
                ' timedeltas d,s,us; floats as IEEE-754 hex.\n'
                '  Expected: result text or ERR message. }\n\n'
                % sys.version.split()[0])
        n = len(cases)
        f.write('const\n  DtGoldenCount = %d;\n' % n)
        for name, idx in (('DtGoldenOps', 0), ('DtGoldenExpected', 1)):
            f.write('  %s: array[0..%d] of string = (\n' % (name, n - 1))
            f.write(',\n'.join('    ' + lit(c[idx]) for c in cases) + ');\n')
    print(n, 'cases', sum(c[1].startswith('ERR') for c in cases), 'errors')


if __name__ == '__main__':
    main()
