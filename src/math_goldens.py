"""Record what CPython's math module gives.

    python3.12 src/math_goldens.py

Writes units/fpc/MathX/math_goldens.inc: one line per call, with the name of
the function, its arguments and its result, separated by '|'. A float is 'f'
and its bits in hex, a whole number is 'i' and its digits, True and False are
'b1' and 'b0', and an error is '!', its class and its message. Several
arguments or results are separated by a blank, and the two lists of dist and
sumprod by '/'.
"""

import math
import os
import random
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pascal_literals import pas  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'MathX', 'math_goldens.inc')
RANDOM = random.Random(20261227)
INF = math.inf
NAN = math.nan
TINY = 5e-324
SMALL = sys.float_info.min
BIG = sys.float_info.max

SPECIAL = [0.0, -0.0, INF, -INF, NAN, 1.0, -1.0, 0.5, -0.5, 2.0, -2.0, 1.5,
           -1.5, 3.0, -3.0, 10.0, 100.0, 1000.0, TINY, -TINY, SMALL, -SMALL,
           BIG, -BIG, 1e-20, -1e-20, 1e-8, 1e22, -1e22, 1e300, math.pi,
           math.pi / 2, math.pi / 4, 2 * math.pi, 4 * math.pi, -math.pi,
           math.e, 709.782712893384, 709.7827128933841, 710.4758600739439,
           710.475860073944, -745.13, -745.2, 1023.9999, 1024.0, -1074.0,
           -1074.9, -1075.0, -1075.1, 1 - 2 ** -53, 1 + 2 ** -52,
           -1 + 2 ** -53, 0.84375, 0.25, 1.25, 1 / 0.35, 6.0, 28.0, 26.5,
           27.2, 23.0, 24.0, 171.0, 171.6243769563027, 171.624376956303,
           172.0, 200.0, 200.5, -200.5, -201.5, -170.5, -180.25, 5e-309,
           6e-309, -5e-309, 2 ** 53 + 0.0, -2.0 ** 63, 2.0 ** 63, 0.7071,
           9007199254740991.0, 4503599627370497.5, -3e9]
KINDS = {
    'any': lambda: RANDOM.choice([-1, 1]) * math.ldexp(
        RANDOM.random() + 0.5, RANDOM.randint(-1060, 1020)),
    'mid': lambda: RANDOM.uniform(-40, 40),
    'big': lambda: RANDOM.uniform(-1e6, 1e6),
    'one': lambda: RANDOM.uniform(-1, 1),
    'exp': lambda: RANDOM.uniform(-745, 709),
    'plus': lambda: math.ldexp(
        RANDOM.random() + 0.5, RANDOM.randint(-1060, 1020)),
    'near': lambda: 1 + RANDOM.uniform(-1, 1) * 10 ** RANDOM.randint(-12, -1),
    'tiny': lambda: RANDOM.uniform(-1, 1) * 10 ** RANDOM.randint(-30, -1),
    'gamma': lambda: RANDOM.uniform(-170, 171),
    'few': lambda: RANDOM.uniform(1, 40),
}
ONE_ARGUMENT = {
    'sin': 'any mid big tiny', 'cos': 'any mid big tiny',
    'tan': 'any mid big tiny', 'asin': 'one tiny', 'acos': 'one tiny',
    'atan': 'any mid tiny', 'sinh': 'mid exp tiny', 'cosh': 'mid exp tiny',
    'tanh': 'mid one tiny', 'asinh': 'any mid tiny',
    'acosh': 'plus few near', 'atanh': 'one tiny', 'exp': 'mid exp tiny',
    'exp2': 'mid exp tiny', 'expm1': 'mid exp tiny one',
    'log': 'plus few near', 'log2': 'plus few near',
    'log10': 'plus few near', 'log1p': 'plus one tiny few',
    'erf': 'mid one tiny few', 'erfc': 'mid one tiny few',
    'gamma': 'gamma mid one tiny few', 'lgamma': 'any gamma mid one tiny few',
    'cbrt': 'any mid tiny', 'sqrt': 'plus few', 'degrees': 'any big',
    'radians': 'any big', 'fabs': 'any', 'ulp': 'any mid',
    'isnan': 'any', 'isinf': 'any', 'isfinite': 'any', 'frexp': 'any mid',
    'modf': 'any big', 'ceil': 'mid big plus', 'floor': 'mid big plus',
    'trunc': 'mid big any',
}


def show(value):
    if value is True or value is False:
        return 'b%d' % value
    if isinstance(value, float):
        if math.isnan(value):
            return 'nan'
        return 'f' + struct.pack('>d', value).hex()
    if isinstance(value, int):
        return 'i%d' % value
    if isinstance(value, (tuple, list)):
        return ' '.join(map(show, value))
    raise TypeError(value)


def record(name, *args, **keywords):
    """One line; keyword arguments come after the others."""
    try:
        result = show(getattr(math, name)(*args, **keywords))
    except (ArithmeticError, ValueError) as error:
        result = '!%s:%s' % (type(error).__name__, error)
    texts = [show(arg) for arg in args + tuple(keywords.values())]
    if any(isinstance(arg, list) for arg in args):
        text = '/'.join(texts)
    else:
        text = ' '.join(texts)
    return '|'.join([name, text, result])


def number():
    return KINDS[RANDOM.choice(['any', 'mid', 'mid', 'big', 'tiny'])]()


def whole(digits=60):
    return RANDOM.choice([-1, 1]) * RANDOM.randrange(
        10 ** RANDOM.randint(0, digits))


def floats():
    for name, kinds in ONE_ARGUMENT.items():
        for value in SPECIAL:
            yield record(name, value)
        for kind in kinds.split():
            for _ in range(25):
                yield record(name, KINDS[kind]())
    corner = [0.0, -0.0, 1.0, -1.0, 2.5, -3.0, 0.5, INF, -INF, NAN, TINY,
              -BIG]
    for name in ('atan2', 'pow', 'copysign', 'fmod', 'remainder',
                 'nextafter', 'hypot', 'log'):
        for x in corner:
            for y in corner:
                yield record(name, x, y)
        for _ in range(60):
            yield record(name, number(), number())
    for _ in range(100):
        yield record('pow', RANDOM.uniform(0, 20), RANDOM.uniform(-50, 50))
        x = KINDS['plus']()
        yield record('pow', x, RANDOM.uniform(-700, 700) /
                     max(1, abs(math.log(x))))
        yield record('log', x, RANDOM.uniform(0, 20))
    for x in corner + [1e-300, 1.5 * 2.0 ** -530, 3e-320]:
        for exponent in (0, 1, -1, 3, 1000, -1000, 1024, -1074, -1075, 2100,
                         -2100, -513, 2 ** 40, -2 ** 40, 2 ** 63 - 1,
                         -2 ** 63):
            yield record('ldexp', x, exponent)
    for _ in range(80):
        yield record('ldexp', KINDS['any'](), RANDOM.randint(-1100, 1100))
    for x, y in [(1.0, 2.0), (1.0, 0.0), (0.0, -1.0), (TINY, -TINY),
                 (-0.0, 0.0), (0.0, -0.0), (-BIG, BIG), (BIG, INF),
                 (3 * TINY, -5 * TINY), (NAN, 1.0), (1.0, NAN), (1.0, 1.0)]:
        for steps in (0, 1, 2, 3, 4, 8, 9, 10 ** 6, 2 ** 62, 2 ** 63 - 1,
                      2 ** 63, 2 ** 64 - 2 ** 53, 2 ** 64 - 1, 2 ** 64,
                      10 ** 30, -1, -10 ** 30):
            yield record('nextafter', x, y, steps=steps)
    for a in corner + [1.0 + 1e-10, 1.0 + 1e-8, 2.5000001]:
        for b in (1.0, 2.5, 0.0, INF, NAN):
            for rel, absolute in ((1e-9, 0.0), (0.0, 1e-9), (1e-7, 0.5),
                                  (-1.0, 0.0), (0.0, -1.0), (NAN, 1.0),
                                  (INF, 0.0)):
                yield record('isclose', a, b, rel_tol=rel, abs_tol=absolute)


def vectors():
    lists = [[], [0.0], [-0.0], [3.0], [INF], [NAN], [INF, NAN], [NAN, -INF],
             [INF, -INF], [3.0, 4.0], [1e308, 1e308], [1e308, 1e308, -1e308],
             [TINY, TINY], [3e-320, 4e-320, 1e-319], [1e-310, 1e-300],
             [0.1] * 10,
             [1e16, 1.0, -1e16], [BIG, BIG], [2.0 ** 53, -0.5, -2.0 ** -54],
             [1e200, 1e200, 1e200], [-2.0, 0.0, 5.0], [1.0, NAN]]
    for size in (2, 3, 5, 17, 40):
        for kind in ('mid', 'any', 'tiny', 'big'):
            for _ in range(4):
                lists.append([KINDS[kind]() for _ in range(size)])
    for values in lists:
        text = show(values)
        for name in ('hypot', 'fsum', 'prod'):
            try:
                result = show(getattr(math, name)(
                    *values) if name == 'hypot' else
                    float(getattr(math, name)(values)))
            except (ArithmeticError, ValueError) as error:
                result = '!%s:%s' % (type(error).__name__, error)
            yield '|'.join([name + 's' * (name == 'hypot'), text, result])
        other = [number() for _ in values]
        yield record('dist', values, other)
        yield record('dist', values, values[1:] + values[:1])
        for q in (other, values[::-1], [-x for x in values]):
            try:
                result = show(float(math.sumprod(values, q)))
            except (ArithmeticError, ValueError) as error:
                result = '!%s:%s' % (type(error).__name__, error)
            yield '|'.join(['sumprod', show(values) + '/' + show(q), result])
    yield record('dist', [1.0, 2.0], [1.0])
    yield record('sumprod', [1.0, 2.0], [1.0])
    for p, q in [([1e160, 1e-10], [1e-160, 1e10]),
                 ([1e300, -1e300], [1e5, 1e-5]),
                 ([1.1e-160, 1.0], [1.3e-160, 1e-320]),
                 ([1.7e308, 0.1, -1.7e308], [1.0, 0.1, 1.0]),
                 ([2.0 ** 1000 * 1.1, -2.0 ** 1000], [1.3, 1.43])]:
        yield record('sumprod', p, q)


def wholes():
    for n in list(range(26)) + [33, 64, 100, 127, 128, 129, 255, 500, 1000,
                                -1, -10 ** 30, 2 ** 63]:
        yield record('factorial', n)
    counts = [0, 1, 2, 3, 5, 20, 21, 30, 61, 62, 66, 67, 68, 100, 200]
    for name in ('comb', 'perm'):
        for n in counts + [-1, 10 ** 6, 2 ** 31, 2 ** 63 - 1, 2 ** 63,
                           10 ** 30]:
            for k in counts[:9] + [-1]:
                yield record(name, n, k)
        yield record(name, 10 ** 30, 10 ** 30) if name == 'comb' else \
            record(name, 5, 10 ** 30)
        yield record(name, 10 ** 30, 10 ** 30 - 4) if name == 'comb' else \
            record(name, 10 ** 30, 2 ** 63)
        yield record(name, 10 ** 40, 10 ** 30)
        yield record(name, 5, 10 ** 30)
        yield record(name, -10 ** 30, 1)
        yield record(name, 1, -10 ** 30)
        yield record(name, 1000, 500)
        yield record(name, 5000, 40)
    for n in (0, 5, 20, 21, 50, -1):
        yield record('perm', n)
    for name in ('gcd', 'lcm'):
        for args in [(), (0,), (-6,), (0, 0), (0, 5), (4, 6), (-12, 18),
                     (2, 3, 4), (-2 ** 63,), (-2 ** 63, 0), (2 ** 62, 3),
                     (-2 ** 63, -2 ** 63), (10 ** 40, 10 ** 30 * 7)]:
            yield record(name, *args)
        for _ in range(40):
            factor = RANDOM.randrange(1, 10 ** RANDOM.randint(1, 20))
            yield record(name, *(whole(30) * factor
                                 for _ in range(RANDOM.randint(1, 4))))
    for n in [0, 1, 2, 3, 4, 15, 16, 17, 2 ** 63 - 1, 2 ** 64 - 1, 2 ** 64,
              10 ** 40, 10 ** 40 - 1, -1, -10 ** 30]:
        yield record('isqrt', n)
    for _ in range(40):
        yield record('isqrt', abs(whole(120)))
    for name in ('log', 'log2', 'log10'):
        for n in [1, 2, 8, 10, 1000, 10 ** 22, 10 ** 400, 2 ** 1024,
                  2 ** 1024 - 1, 2 ** 1024 - 2 ** 970, 2 ** 1024 - 2 ** 969,
                  2 ** 5000, 2 ** 5000 - 1, 0, -1, -10 ** 400]:
            yield record(name, n)
        for _ in range(10):
            yield record(name, abs(whole(900)) + 1)
    for n in (0, 1, 10, 10 ** 400):
        for base in (0, 1, 2, 10 ** 350):
            yield record('log', n, base)
    for _ in range(25):
        p = [whole(30) for _ in range(RANDOM.randint(0, 6))]
        yield 'bigprod|%s|%s' % (show(p), show(math.prod(p)))
        yield 'bigprod3|%s|%s' % (show(p), show(math.prod(p, start=-3)))
        q = [whole(30) for _ in p]
        yield 'bigsumprod|%s/%s|%s' % (show(p), show(q),
                                       show(math.sumprod(p, q)))


def main():
    lines = [*floats(), *vectors(), *wholes()]
    with open(OUT, 'w', encoding='ascii', newline='\n') as out:
        out.write('{ Recorded from CPython %s by src/math_goldens.py. }\n'
                  % sys.version.split()[0])
        out.write('const\n  Goldens: array[0..%d] of string = (\n'
                  % (len(lines) - 1))
        for number_, line in enumerate(lines):
            out.write('    %s%s\n' % (pas(line),
                                      ',' if number_ < len(lines) - 1
                                      else ');'))


if __name__ == '__main__':
    sys.set_int_max_str_digits(0)
    main()
