"""Generate CPython 3.12 goldens for units/fpc/TimeX.

A case is an operation of the time module with its arguments, and its
golden the result, or the exception's name and message. The first table
holds on every platform: gmtime and strftime within the C standard,
asctime, strptime without zone names, and the argument checks. The second
is for Linux: local time in several zones (TZ is set to POSIX zone
strings, so no zone database is needed), the codes of the GNU C library
and years far away.

Writes units/fpc/TimeX/time_goldens.inc.

Run on Linux: LC_ALL=C python3.12 -I src/time_goldens.py
"""
import importlib.util
import os
import random
import struct
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'units', 'fpc', 'TimeX', 'time_goldens.inc')
spec = importlib.util.spec_from_file_location(
    'itertools_goldens', os.path.join(HERE, 'itertools_goldens.py'))
base = importlib.util.module_from_spec(spec)
spec.loader.exec_module(base)

SEP = '\x01'
ZONES = ['UTC0', 'EST5EDT,M3.2.0,M11.1.0', 'AEST-10AEDT,M10.1.0,M4.1.0/3',
         '<+0545>-5:45', 'NST3:30NDT,M3.2.0,M11.1.0', '<-03>3',
         'IST-1GMT0,M10.5.0,M3.5.0/1', 'LONGZONENAME-3', 'XYZ-14']
PORTABLE = 'aAbBdHIjmMpSUwWyY%'
GNU = PORTABLE + 'cCDeFgGhklnPrRstTuVxXzZ+'
PARSE = ['%Y-%m-%d %H:%M:%S', '%a %b %d %H:%M:%S %Y', '%d/%m/%y', '%j %Y',
         '%Y %U %w', '%Y %W %a', '%G-W%V-%u', '%I:%M %p', '%B %d, %Y',
         '%c', '%x', '%X', '%A %d %b', '%H%M%S', '%Y%m%d', '%f',
         '%Y-%m-%dT%H:%M:%S.%f%z', '%z', '%m %d', '%%%d%%', '%S', '']
BAD_PARSE = ['%', '%Q', '%d %d', '%Y %V', '%G %j', '%G-%V', '%V', '%u',
             '%G %U %u', '%Y %V %w', '%k']
FLOATS = [0.0, -0.0, 0.5, -0.5, 1.999999999, 1e9 + 0.25, float('nan'),
          float('inf'), float('-inf'), 1e19, -1e19, 1e300, 2.0**63]


def bits(x):
    return str(struct.unpack('<q', struct.pack('<d', x))[0])


def show(r):
    if isinstance(r, time.struct_time):
        return '%r %r %r' % (r, r.tm_zone, r.tm_gmtoff)
    return r if isinstance(r, str) else repr(r)


def record(cases, op, fn):
    try:
        out = show(fn())
    except Exception as x:
        out = type(x).__name__ + ': ' + str(x)
    cases.append((SEP.join(str(a) for a in op), out))


def fields(rng, lo, hi, wild):
    t = [rng.randint(lo, hi), rng.randint(1, 12), rng.randint(1, 31),
         rng.randint(0, 23), rng.randint(0, 59), rng.randint(0, 61),
         rng.randint(0, 6), rng.randint(1, 366), rng.randint(-1, 1)]
    if wild:
        i = rng.randrange(1, 9)
        t[i] = rng.choice([-2, -1, 0, 7, 12, 13, 24, 31, 32, 60, 62, 366,
                           367, 2147483647, -2147483648])
    return tuple(t)


def formatting(rng, codes):
    out = []
    for _ in range(rng.randint(1, 4)):
        out.append('%' + rng.choice(codes))
        out.append(rng.choice(['', ' ', '-', ':', 'x', '\xe9', '\u20ac ']))
    return ''.join(out)


def parse_case(rng, cases, formats):
    fmt = rng.choice(formats + BAD_PARSE)
    if fmt in BAD_PARSE:
        data = rng.choice(['12', '2020 12', '2020 12 3', '', 'x'])
    else:
        t = time.gmtime(rng.randint(0, 4 * 10**9))
        data = time.strftime(
            fmt.replace('%f', str(rng.randrange(10**6))).replace(
                '%z', rng.choice(['+0100', '-05:30', 'Z', '+01:02:03',
                                  '+0'])), t)
        i = rng.randrange(12)
        if i == 0:
            data += 'z'
        elif i == 1:
            data = data[:-1]
        elif i == 2:
            data = data.upper()
        elif i == 3:
            data = data.replace('0', '3')
        elif i == 4:
            data = data.replace(' ', '   ')
    record(cases, ['strptime', data, fmt], lambda: time.strptime(data, fmt))


def portable(rng):
    cases = []
    os.environ['TZ'] = 'UTC0'
    time.tzset()
    for i in range(500):
        s = rng.randint(0, 32503680000)
        if i < 3:
            s = [0, 1, 32503679999][i]
        record(cases, ['gmtime', s], lambda: time.gmtime(s))
    for x in FLOATS:
        if x >= 0 or x == float('-inf') or x < -1e18 or x != x:
            record(cases, ['gmtimef', bits(x)], lambda: time.gmtime(x))
            if not 0 <= x < 1e18:
                record(cases, ['localtimef', bits(x)],
                       lambda: time.localtime(x))
    for _ in range(100):
        x = rng.uniform(0, 4e9)
        record(cases, ['gmtimef', bits(x)], lambda: time.gmtime(x))
    for x in [-1.0, -1e-9, -1e-12, float('nan'), float('inf'), 1e10, 1e300]:
        record(cases, ['sleep', bits(x)], lambda: time.sleep(x))
    for i in range(500):
        t = fields(rng, -3000, 12000, i % 3 == 0)
        record(cases, ['asctime', *t], lambda: time.asctime(t))
    for i in range(500):
        t = fields(rng, 1970, 2999, i % 4 == 0)
        if t[5] in (60, 61):
            # the C library of Windows has no 61
            t = t[:5] + (59,) + t[6:]
        fmt = formatting(rng, PORTABLE)
        record(cases, ['strftime', fmt, *t], lambda: time.strftime(fmt, t))
    for t in [(-2147483648,) + (1,) * 8]:
        for op in ('asctime', 'mktime'):
            record(cases, [op, *t], lambda: getattr(time, op)(t))
    for _ in range(800):
        parse_case(rng, cases, PARSE)
    return cases


def linux(rng):
    cases = []
    for zone in ZONES:
        def tzset():
            os.environ['TZ'] = zone
            time.tzset()
            return time.timezone, time.altzone, time.daylight, time.tzname
        record(cases, ['tzset', zone], tzset)
        for i in range(60):
            s = rng.randint(-10**10, 10**11)
            record(cases, ['localtime', s], lambda: time.localtime(s))
            record(cases, ['ctime', s], lambda: time.ctime(s))
            record(cases, ['gmtime', s], lambda: time.gmtime(s))
        for s in (1 << 60, -(1 << 60), (1 << 63) - 1):
            record(cases, ['localtime', s], lambda: time.localtime(s))
            record(cases, ['gmtime', s], lambda: time.gmtime(s))
            record(cases, ['ctime', s], lambda: time.ctime(s))
        for x in (-0.5, -1.0, -1.5, 1234567.875):
            record(cases, ['localtimef', bits(x)],
                   lambda: time.localtime(x))
        for i in range(60):
            t = fields(rng, 1900, 2100, i % 4 == 0)
            record(cases, ['mktime', *t], lambda: time.mktime(t))
        t = (1969, 12, 31, 23, 59, 59, 0, 0, 0)
        record(cases, ['mktime', *t], lambda: time.mktime(t))
        t = (2147483647, 12, 31, 23, 59, 59, 0, 0, 0)
        record(cases, ['mktime', *t], lambda: time.mktime(t))
        for i in range(60):
            t = fields(rng, -3000, 12000, i % 8 == 0)
            fmt = formatting(rng, GNU)
            record(cases, ['strftime', fmt, *t],
                   lambda: time.strftime(fmt, t))
            s = rng.randint(-10**10, 10**11)
            record(cases, ['strftimelocal', fmt, s],
                   lambda: time.strftime(fmt, time.localtime(s)))
        for name in {*time.tzname, 'utc', 'GMT', 'XXX'}:
            record(cases, ['strptime', '12 ' + name, '%H %Z'],
                   lambda: time.strptime('12 ' + name, '%H %Z'))
        for _ in range(10):
            parse_case(rng, cases, PARSE)
    return cases


def main():
    rng = random.Random(20261223)
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/time_goldens.py from CPython %s. Do '
                'not edit. }\n' % sys.version.split()[0])
        for title, cases in (('Time', portable(rng)),
                             ('TimeLinux', linux(rng))):
            n = len(cases)
            f.write('\nconst\n  %sGoldenCount = %d;\n' % (title, n))
            for name, idx in (('GoldenOps', 0), ('GoldenExpected', 1)):
                f.write('  %s%s: array[0..%d] of string = (\n'
                        % (title, name, n - 1))
                f.write(',\n'.join('    ' + base.lit(c[idx]) for c in cases)
                        + ');\n')
            print(title, n, sum('Error: ' in c[1] for c in cases), 'errors')


if __name__ == '__main__':
    main()
