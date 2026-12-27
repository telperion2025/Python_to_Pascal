#!/usr/bin/env python3.12
"""Generate units/fpc/CMath/cmath_goldens.inc from CPython 3.12.

    python3.12 src/cmath_goldens.py [cmath_testcases.txt] \
        > units/fpc/CMath/cmath_goldens.inc

Every expected value is recorded from the cmath module of the
interpreter running this script (the committed file comes from
CPython 3.12.13, the 3.12 branch tip). Inputs are:
  - the argument of every case in CPython's Lib/test/cmath_testcases.txt
    (path given on the command line; the expected values there are
    not used - the running interpreter's results are recorded);
  - a grid of special and boundary values (signed zeros, infinities,
    NaN, subnormals, values near the overflow thresholds) for every
    function, which walks all 49 cells of each special-value table;
  - seeded random arguments;
  - phase/polar/rect/abs/isclose/log-with-base/division/power cases.
Doubles are written as 16-digit hex bit patterns; spaces in messages
become underscores. Expect is
'R:<re>,<im>' (im empty for real results), 'B:0'/'B:1' for bools,
or 'E:<ExceptionName>:<message>'.
"""

import cmath
import math
import random
import struct
import sys

assert sys.version_info[:2] == (3, 12), sys.version

FUNCS = ['acos', 'acosh', 'asin', 'asinh', 'atan', 'atanh', 'cos', 'cosh',
         'exp', 'log', 'log10', 'sin', 'sinh', 'sqrt', 'tan', 'tanh']
CASES = []
rng = random.Random(20261216)
INF = float('inf')
NAN = float('nan')


def h(x):
    return struct.pack('>d', x).hex()


def run(fn):
    try:
        r = fn()
    except ValueError as e:
        return 'E:ValueError:' + str(e)
    except OverflowError as e:
        return 'E:OverflowError:' + str(e)
    except ZeroDivisionError as e:
        return 'E:ZeroDivisionError:' + str(e)
    if isinstance(r, bool):
        return 'B:%d' % r
    if isinstance(r, complex):
        return 'R:%s,%s' % (h(r.real), h(r.imag))
    if isinstance(r, tuple):
        return 'R:%s,%s' % (h(r[0]), h(r[1]))
    return 'R:%s,' % h(r)


def add(func, args, expect):
    args = list(args) + [0.0] * (4 - len(args))
    CASES.append((func, [h(a) for a in args], expect))


def unary(func, re, im):
    f = getattr(cmath, func)
    add(func, (re, im), run(lambda: f(complex(re, im))))


GRID = [-INF, -1.7976931348623157e308, -2.5, -1.0, -1e-310, -0.0, 0.0,
        5e-324, 0.5, 1.0, 710.0, 3e153, 1e308, INF, NAN]


def main():
    seen = set()
    if len(sys.argv) > 1:
        for line in open(sys.argv[1]):
            line = line.split('--')[0].strip()
            if not line:
                continue
            parts = line.split()
            fn, ar, ai = parts[1], float(parts[2]), float(parts[3])
            key = (fn, h(ar), h(ai))
            if key in seen:
                continue
            seen.add(key)
            if fn in FUNCS:
                unary(fn, ar, ai)
            elif fn == 'polar':
                add('polar', (ar, ai), run(lambda: cmath.polar(complex(ar, ai))))
            elif fn == 'rect':
                add('rect', (ar, ai), run(lambda: cmath.rect(ar, ai)))
    for func in FUNCS:
        for re in GRID:
            for im in GRID:
                key = (func, h(re), h(im))
                if key not in seen:
                    seen.add(key)
                    unary(func, re, im)
        for _ in range(40):
            mag = 10.0 ** rng.uniform(-20, 20)
            re = rng.uniform(-1, 1) * mag
            im = rng.uniform(-1, 1) * 10.0 ** rng.uniform(-20, 20)
            unary(func, re, im)
    for re in GRID:
        for im in GRID:
            z = complex(re, im)
            add('phase', (re, im), run(lambda: cmath.phase(z)))
            add('polar', (re, im), run(lambda: cmath.polar(z)))
            add('rect', (re, im), run(lambda: cmath.rect(re, im)))
            add('abs', (re, im), run(lambda: abs(z)))
            add('isnan', (re, im), run(lambda: cmath.isnan(z)))
            add('isinf', (re, im), run(lambda: cmath.isinf(z)))
            add('isfinite', (re, im), run(lambda: cmath.isfinite(z)))
    small = [-INF, -2.0, -1.0, -0.0, 0.0, 0.5, 1.0, 2.0, 1e308, INF, NAN]
    for _ in range(300):
        a = complex(rng.choice(small + [rng.uniform(-5, 5)]),
                    rng.choice(small + [rng.uniform(-5, 5)]))
        b = complex(rng.choice(small + [rng.uniform(-5, 5)]),
                    rng.choice(small + [rng.uniform(-5, 5)]))
        add('logbase', (a.real, a.imag, b.real, b.imag),
            run(lambda: cmath.log(a, b)))
        add('div', (a.real, a.imag, b.real, b.imag), run(lambda: a / b))
    for a, b in [(1, 1), (0, 2), (2, 0), (2, 1), (1, 0), (0, 0), (-1, 1j),
                 (1j, -1), (0, 1)]:
        a, b = complex(a), complex(b)
        add('logbase', (a.real, a.imag, b.real, b.imag), run(lambda: cmath.log(a, b)))
        add('div', (a.real, a.imag, b.real, b.imag), run(lambda: a / b))
    whole = [-101.0, -100.0, -3.0, -1.0, 2.0, 3.0, 7.0, 100.0, 101.0]
    for i in range(700):
        a = complex(rng.choice(small + [rng.uniform(-5, 5)] * 6),
                    rng.choice(small + [rng.uniform(-5, 5)] * 6))
        b = complex(rng.choice(small + whole + [rng.uniform(-9, 9)] * 6),
                    rng.choice(small + [0.0] * 20 + [rng.uniform(-5, 5)] * 6))
        if b.imag == 1e308:
            continue  # the angle would have no correct digit
        add('pow', (a.real, a.imag, b.real, b.imag), run(lambda: a ** b))
    iso = [(1 + 1j, 1 + 1j, 1e-9, 0.0), (1 + 1j, 1 + 1.0000000001j, 1e-9, 0.0),
           (1 + 1j, 1 + 1.00001j, 1e-9, 0.0), (1 + 1j, 1 + 1.00001j, 1e-4, 0.0),
           (0j, 1e-10j, 1e-9, 0.0), (0j, 1e-10j, 1e-9, 1e-9),
           (complex(INF, 0), complex(INF, 0), 1e-9, 0.0),
           (complex(INF, 0), complex(-INF, 0), 1e-9, 0.0),
           (complex(INF, 0), 1e308 + 0j, 1e-9, 1e300),
           (complex(NAN, 0), complex(NAN, 0), 1e-9, 0.0),
           (1 + 0j, 1 + 0j, -1.0, 0.0), (1 + 0j, 2 + 0j, 1e-9, -1.0),
           (1e308 + 1e308j, -1e308 - 1e308j, 1e-9, 0.0),
           (1 + 0j, 1.1 + 0j, 0.1, 0.0)]
    for a, b, rt, at in iso:
        CASES.append(('isclose', [h(a.real), h(a.imag), h(b.real), h(b.imag),
                                  h(rt), h(at)],
                      run(lambda: cmath.isclose(a, b, rel_tol=rt, abs_tol=at))))
    out = sys.stdout
    out.write('{ cmath_goldens.inc - generated by src/cmath_goldens.py\n'
              '  from CPython %s. Do not edit by hand.\n'
              '  Each entry: func, then up to six argument doubles as\n'
              '  16-digit hex bit patterns, then the outcome; fields are\n'
              '  separated by spaces. }\n\n' % sys.version.split()[0])
    out.write('const\n  CMathCaseCount = %d;\n' % len(CASES))
    out.write('  CMathCases: array[0..%d] of string = (\n' % (len(CASES) - 1))
    rows = []
    for func, args, expect in CASES:
        while args and args[-1] == h(0.0) and len(args) > 2:
            args = args[:-1]
        rows.append("    '%s'" % ' '.join([func] + args + [expect.replace(' ', '_')]).replace("'", "''"))
    out.write(',\n'.join(rows))
    out.write('\n  );\n')


if __name__ == '__main__':
    main()
