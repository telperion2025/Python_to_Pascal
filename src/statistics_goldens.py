"""Generate CPython 3.12 statistics goldens for units/fpc/Statistics and
units/fpc/StatisticsExact.

A case is a function name, an argument, two lists of numbers and the repr of
the result, or the class and message of the exception. The numbers are
written as i:3, f:0.5, q:1/3 or d:0.1 for int, float, Fraction and Decimal.
The cases for the unit Statistics hold only floats.

Writes units/fpc/Statistics/statistics_goldens.inc and
units/fpc/StatisticsExact/statisticsexact_goldens.inc.

Run: python3.12 -I src/statistics_goldens.py
"""
import math
import os
import random
import statistics as st
import sys
from decimal import Decimal
from fractions import Fraction

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from pascal_literals import pas  # noqa: E402

UNITS = os.path.join(HERE, '..', 'units', 'fpc')
rng = random.Random(3)


def show(x):
    if isinstance(x, Decimal):
        return 'd:%s' % x
    if isinstance(x, Fraction):
        return 'q:%s' % x
    return ('f:' if isinstance(x, float) else 'i:') + repr(x)


def outcome(func):
    try:
        r = func()
    except TypeError as e:
        text = str(e)
        # the order of the two types follows the addresses of the classes
        if "don't know how to coerce" in text:
            text = "don't know how to coerce"
        return 'TypeError: ' + text
    except ArithmeticError as e:
        name = 'ArithmeticError'
        if isinstance(e, OverflowError):
            name = 'OverflowError'
        return name
    except (ValueError, AttributeError) as e:
        return 'Error: ' + str(e)
    if isinstance(r, tuple):
        return ' '.join(map(repr, r))
    if isinstance(r, st.NormalDist):
        return '%r %r' % (r.mean, r.stdev)
    return ' '.join(map(repr, r)) if isinstance(r, list) else repr(r)


def rand_float():
    k = rng.random()
    if k < 0.3:
        return float(rng.randint(-20, 20))
    if k < 0.6:
        return round(rng.uniform(-50, 50), 2)
    if k < 0.8:
        return rng.uniform(-1, 1)
    return rng.uniform(-1, 1) * 10.0 ** rng.randint(-12, 12)


def rand_int():
    return rng.randint(-9, 9) if rng.random() < 0.7 else \
        rng.randint(-10**25, 10**25)


def rand_fraction():
    return Fraction(rng.randint(-30, 30), rng.randint(1, 12))


def rand_decimal():
    return Decimal(rng.randint(-9999, 9999)).scaleb(rng.randint(-5, 2))


MAKERS = {'f': rand_float, 'i': rand_int, 'q': rand_fraction,
          'd': rand_decimal}
KINDS = ['i', 'f', 'q', 'd', 'if', 'iq', 'id', 'fq', 'iiifq', 'fd', 'dq']


def numbers(kinds, n, positive=False):
    r = [MAKERS[rng.choice(kinds)]() for _ in range(n)]
    if n > 3 and rng.random() < 0.5:
        # equal values, also of other types
        r[1] = r[0]
        if rng.random() < 0.5 and len(kinds) > 1 and r[2] == int(r[2]):
            r[3] = int(r[2])
    if positive and rng.random() < 0.9:
        r = [abs(x) for x in r]
        if rng.random() < 0.9:
            r = [x or 1 for x in r] if 'i' in kinds else \
                [x or type(x)(1) for x in r]
    return r


ONE = {'mean': st.mean, 'fmean': st.fmean, 'variance': st.variance,
       'pvariance': st.pvariance, 'stdev': st.stdev, 'pstdev': st.pstdev,
       'median': st.median, 'median_low': st.median_low,
       'median_high': st.median_high, 'mode': st.mode,
       'multimode': st.multimode,
       'from_samples': st.NormalDist.from_samples}
CENTRE = {'variance_c': st.variance, 'pvariance_c': st.pvariance,
          'stdev_c': st.stdev, 'pstdev_c': st.pstdev}
TWO = {'covariance': st.covariance, 'correlation': st.correlation,
       'ranked': lambda x, y: st.correlation(x, y, method='ranked'),
       'regression': st.linear_regression,
       'proportional':
           lambda x, y: st.linear_regression(x, y, proportional=True),
       'fmean_w': st.fmean}


def cases(kinds_list, repeat):
    for kinds in kinds_list:
        for _ in range(repeat):
            sizes = (0, 1, 2, 3, 4, 5, 7, 12)
            for name, func in ONE.items():
                x = numbers(kinds, rng.choice(sizes))
                yield name, '', x, [], outcome(lambda: func(x))
            for name, func in CENTRE.items():
                x = numbers(kinds, rng.choice(sizes))
                c = numbers(kinds, 1)
                yield name, '', x, c, outcome(lambda: func(x, c[0]))
            for name, func in TWO.items():
                n = rng.choice(sizes)
                x, y = numbers(kinds, n), numbers(kinds, n)
                if rng.random() < 0.05:
                    y.append(y[0] if y else 1.0 if kinds == 'f' else 1)
                if rng.random() < 0.05:
                    x = x[:1] * n
                yield name, '', x, y, outcome(lambda: func(x, y))
            for _ in range(2):
                x = numbers(kinds, rng.choice(sizes), True)
                yield 'harmonic', '', x, [], outcome(
                    lambda: st.harmonic_mean(x))
                x = numbers(kinds, rng.choice(sizes), True)
                w = numbers(kinds, len(x), True)
                yield 'harmonic_w', '', x, w, outcome(
                    lambda: st.harmonic_mean(x, w))
                x = numbers(kinds, rng.choice(sizes), True)
                yield 'geometric', '', x, [], outcome(
                    lambda: st.geometric_mean(x))
            x = numbers(kinds, rng.choice(sizes))
            n = rng.choice((0, 1, 2, 4, 5, 10))
            for name in ('exclusive', 'inclusive'):
                yield name, str(n), x, [], outcome(
                    lambda: st.quantiles(x, n=n, method=name))
            x = [rng.randint(0, 4) * 2 for _ in range(rng.choice(sizes))]
            if kinds == 'f':
                x = [float(v) for v in x]
            yield 'grouped', '2.0', x, [], outcome(
                lambda: st.median_grouped(x, 2.0))


def special(kinds):
    inf, nan = math.inf, math.nan
    lists = [[1.0, inf], [inf, inf, 2.0], [inf, -inf], [nan, 1.0], [-inf],
             [1e308, 1e308], [1e300, -1e300, 1.0], [5e-324, 5e-324],
             [5e-324, 1e308], [1e16, 1.0, -1e16], [0.1] * 10,
             [0.1, 0.2, 0.3], [1e-320, 3e-320, 1.5], [0.0, -0.0], [0.0, -1.0],
             [1.5, 0.0, 2.0], [-1.0, 0.0], [1e200, 1e-200], [1e154, -1e154]]
    if 'd' in kinds:
        d = Decimal
        lists += [[d('Infinity'), d(1)], [d('NaN'), d(2)], [d(1), 2, inf],
                  [d('1e50'), d('1e-50')], [d(1), d(2)], [2, d(1), d(3)],
                  [10**400, 1], [10**400, 10**400 + 2], [10**400, 0.5],
                  [d('0.1')] * 3, [2, 4], [Fraction(1, 3), inf], [3, inf],
                  [d('Infinity'), d('-Infinity')], [0, d(1)], [1, 0, 2]]
    for x in lists:
        for name in ('mean', 'fmean', 'variance', 'pvariance', 'stdev',
                     'pstdev', 'from_samples'):
            yield name, '', x, [], outcome(lambda: ONE[name](x))
        yield 'harmonic', '', x, [], outcome(lambda: st.harmonic_mean(x))
        if all(v == v for v in x):
            yield 'multimode', '', x, [], outcome(lambda: st.multimode(x))
    for n in (50, 700):
        for scale in (1.0, 1e150):
            x = [rng.gauss(3, 2) * scale for _ in range(n)]
            for name in ('mean', 'fmean', 'variance', 'pvariance', 'stdev',
                         'pstdev', 'from_samples', 'median'):
                yield name, '', x, [], outcome(lambda: ONE[name](x))


def dist_cases():
    for _ in range(120):
        a = [rng.choice((0.0, 1.0, -2.5, rng.uniform(-9, 9))),
             rng.choice((0.0, 1.0, 0.5, rng.uniform(0, 9)))]
        b = [rng.uniform(-9, 9), rng.choice((a[1], rng.uniform(0, 9)))]
        p, q = st.NormalDist(*a), st.NormalDist(*b)
        c = b[0]
        for name, func in (
                ('nd_repr', lambda: [p]), ('nd_hash', lambda: hash(p)),
                ('nd_add', lambda: p + q), ('nd_sub', lambda: p - q),
                ('nd_addc', lambda: p + c), ('nd_rsubc', lambda: c - p),
                ('nd_mul', lambda: p * c), ('nd_div', lambda: p / c),
                ('nd_neg', lambda: -p), ('nd_eq', lambda: int(p == q)),
                ('nd_pdf', lambda: p.pdf(c)), ('nd_cdf', lambda: p.cdf(c)),
                ('nd_z', lambda: p.zscore(c)),
                ('nd_overlap', lambda: p.overlap(q)),
                ('nd_quantiles', lambda: p.quantiles(5))):
            yield name, '', a, b, outcome(func)


def write(path, all_cases):
    # long lists stay in one element: a line for each part of the text
    lines = ['|'.join((name, arg, ' '.join(map(show, x)),
                       ' '.join(map(show, y)), result))
             for name, arg, x, y, result in all_cases]
    with open(os.path.join(UNITS, path), 'w', encoding='ascii',
              newline='\n') as f:
        f.write('{ Written by src/statistics_goldens.py with CPython %s; do '
                'not edit. }\n\nconst\n' % sys.version.split()[0])
        f.write('  Goldens: array[0..%d] of string = (\n' % (len(lines) - 1))
        f.write(',\n'.join('    ' + pas(line) for line in lines) + ');\n')
    print(path, len(lines), 'cases')


def main():
    if sys.version_info[:2] != (3, 12):
        sys.exit('needs CPython 3.12')
    write('Statistics/statistics_goldens.inc',
          list(cases(['f'], 60)) + list(special('f')) + list(dist_cases()))
    write('StatisticsExact/statisticsexact_goldens.inc',
          list(cases(KINDS, 10)) + list(special('fd')))


if __name__ == '__main__':
    main()
