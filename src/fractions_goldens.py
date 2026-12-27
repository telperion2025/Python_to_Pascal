"""Generate CPython 3.12 fractions goldens for units/fpc/Fractions.

Each case is an operation with string operands and the text that CPython
gives, or the class and message of its exception:

    str       Fraction(text)
    fmt       format(Fraction, spec)
    bin       a + b, a - b, a * b, a / b, a // b, a % b, divmod(a, b), the
              six comparisons, Fraction(a, b)
    una       repr, hash, bool, trunc, floor, ceil, round, abs, neg, float,
              is_integer
    rnd       round(a, n)
    pow       a ** n
    pwf       a ** b with a float b, or b a Fraction that is no integer
    flt       the six comparisons with a float, and Fraction(float)
    lim       limit_denominator(n)

Writes units/fpc/Fractions/fractions_goldens.inc.

Run: python3.12 -I src/fractions_goldens.py
"""
import math
import operator
import os
import random
import sys
from fractions import Fraction

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from pascal_literals import pas  # noqa: E402

OUT = os.path.join(HERE, '..', 'units', 'fpc', 'Fractions',
                   'fractions_goldens.inc')
CMP = (operator.lt, operator.le, operator.eq, operator.ne, operator.gt,
       operator.ge)
rng = random.Random(20261226)
cases = []


def text(value):
    if isinstance(value, tuple):
        return ' '.join(text(v) for v in value)
    if isinstance(value, complex):
        return 'ValueError: a negative number to this power is a complex ' \
            'number'
    return str(value)


def case(kind, a, b, func):
    try:
        result = text(func())
    except (ValueError, ArithmeticError) as e:
        result = type(e).__name__ + ': ' + str(e)
    cases.append((kind, a, b, result))


def rand_int(rng):
    bits = rng.choice((1, 3, 6, 10, 31, 64, 200))
    n = rng.getrandbits(bits)
    return -n if rng.random() < 0.4 else n


def rand_frac(rng):
    if rng.random() < 0.15:
        return Fraction(rand_int(rng))
    if rng.random() < 0.2:
        return Fraction(rng.randint(-2000, 2000), rng.choice((2, 4, 8, 20)))
    return Fraction(rand_int(rng), abs(rand_int(rng)) + 1)


STRINGS = ['', ' ', '.', '-', '+', '1.', '.5', '-.5', '+.5', '1.5e', '1e5',
           '1E-5', '1e+05', ' 1/2 ', '1 / 2', '1/ 2', '1 /2', '1/-2', '-1/2',
           '- 1/2', '1/0', '-3/0', '0/5', '1.5/2', '1/2.5', '1/2e3', '1_0',
           '1__0', '_1', '1_', '1_0/2_0', '1_0.5_0e1_0', '1._5', '1_.5',
           '1.5_', '1e_5', '1e5_', '\t1\n', '\x1c1\x1f', '1\x00', 'nan',
           'inf', 'abc', "it's", 'a"b\'c', '1 2', '1/', '/2', '1//2', '0x10',
           '000123', '0.000', '-0', '-0.0', '1e0', '12.5E2', '3.14159',
           '\u00e91', '1e-10', '1/2/3', '+-1', '1.e2', '.e2', '.5e-2 ',
           '123456789012345678901234567890/9876543210']
ALPHABET = '0123456789' * 2 + '..//ee__+- '


def string_cases():
    for s in STRINGS:
        case('str', s, '', lambda: Fraction(s))
    while sum(c[0] == 'str' for c in cases) < 700:
        s = ''.join(rng.choice(ALPHABET) for _ in range(rng.randint(1, 9)))
        good = True
        try:
            if abs(int(s.lower().split('e')[1])) > 400:
                continue
        except (ValueError, IndexError):
            pass
        try:
            Fraction(s)
        except (ValueError, ZeroDivisionError):
            good = False
        if good or rng.random() < 0.25:
            case('str', s, '', lambda: Fraction(s))


SPECS = ['', 'f', '.0f', '.2f', 'e', 'g', '%', 'G', 'E', 'F', '.3', 'd', 's',
         '010.2f', '<010.2f', 'z.1f', '#.0f', '#g', '0,.2f', '020,.2f', '0f',
         '00f', '1f', '.f', '.01f', '*^20.3e', '\u20ac>12.1f', '<<9.1f',
         '=+12.2f', 'ff', '.2f ', ',f', '_f', '020_g', '-f', ' .3g', '+z#030f']


def rand_spec(rng):
    s = ''
    if rng.random() < 0.4:
        s += rng.choice(('', '*', '0', '\u00e9', '<')) + rng.choice('<>=^')
    s += rng.choice(('', '', '+', '-', ' '))
    s += rng.choice(('', '', '', 'z')) + rng.choice(('', '', '#'))
    s += rng.choice(('', '', '0')) + rng.choice(('', '', '7', '15', '26'))
    s += rng.choice(('', '', ',', '_'))
    s += rng.choice(('', '.0', '.1', '.2', '.5', '.12', '.30'))
    return s + rng.choice('eEfFgG%')


def main():
    string_cases()
    for spec in SPECS:
        for t in ('0', '-1/3', '1234567/8', '-0.004', '999999.5'):
            case('fmt', t, spec, lambda: format(Fraction(t), spec))
    for _ in range(900):
        a, spec = rand_frac(rng), rand_spec(rng)
        case('fmt', str(a), spec, lambda: format(a, spec))
    ops = [('+', operator.add), ('-', operator.sub), ('*', operator.mul),
           ('/', operator.truediv), ('//', operator.floordiv),
           ('%', operator.mod), ('divmod', divmod),
           ('ratio', Fraction),
           ('cmp', lambda a, b: tuple(int(f(a, b)) for f in CMP))]
    for name, func in ops:
        for _ in range(70):
            a, b = rand_frac(rng), rand_frac(rng)
            if rng.random() < 0.1:
                b = a
            case(name, str(a), str(b), lambda: func(a, b))
    unary = [('repr', repr), ('hash', hash), ('bool', lambda a: int(bool(a))),
             ('trunc', math.trunc), ('floor', math.floor),
             ('ceil', math.ceil), ('round', round), ('abs', abs),
             ('neg', operator.neg), ('float', float),
             ('isint', lambda a: int(a.is_integer()))]
    special = [Fraction(0), Fraction(1, 2), Fraction(-1, 2), Fraction(3, 2),
               Fraction(-3, 2), Fraction(5, 2), Fraction(-1),
               Fraction(1, 2**61 - 1), Fraction(-1, 2**61 - 1),
               Fraction(2**61 - 1), Fraction(2**61 - 2), Fraction(2**62, 3),
               Fraction(10**400), Fraction(-10**400, 3), Fraction(1, 10**400),
               Fraction(2**1024 - 2**970), Fraction(2**1024 - 2**970 - 1)]
    for name, func in unary:
        for a in special + [rand_frac(rng) for _ in range(35)]:
            case(name, str(a), '', lambda: func(a))
    for _ in range(150):
        a, n = rand_frac(rng), rng.randint(-5, 8)
        case('rnd', str(a), str(n), lambda: round(a, n))
        n = rng.randint(-9, 9)
        case('pow', str(a), str(n), lambda: a ** n)
    for _ in range(120):
        a = Fraction(rng.randint(-50, 400), rng.randint(1, 60))
        x = rng.choice((0.5, -0.5, 2.0, -1.0, 0.0, 3.0, math.inf, -math.inf,
                        math.nan))
        case('pwf', str(a), repr(x), lambda: a ** x)
        b = Fraction(rng.choice((-3, -1, 1, 3, 5)), 2)
        case('pwr', str(a), str(b), lambda: a ** b)
    floats = [0.0, -0.0, 0.5, -0.5, 0.1, 1e300, 5e-324, math.inf, -math.inf,
              math.nan, 1e16, 123.456]
    for _ in range(150):
        x = rng.choice(floats + [rng.uniform(-100, 100)])
        a = rand_frac(rng)
        if math.isfinite(x) and rng.random() < 0.4:
            a = Fraction(x)
        case('flt', str(a), repr(x),
             lambda: tuple(int(f(a, x)) for f in CMP))
        case('from', repr(x), '', lambda: Fraction(x))
    for _ in range(200):
        a = rand_frac(rng)
        n = rng.choice((-1, 0, 1, 2, 7, 10, 100, 1000, 10**6, 10**12, 10**30))
        case('lim', str(a), str(n), lambda: a.limit_denominator(n))

    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/fractions_goldens.py with CPython %s. }\n'
                % sys.version.split()[0])
        f.write('type\n  TGolden = record\n    Kind, A, B, R: string;\n'
                '  end;\n\n')
        f.write('const\n  Goldens: array[0..%d] of TGolden = (\n'
                % (len(cases) - 1))
        for i, c in enumerate(cases):
            f.write('    (Kind: %s;\n      A: %s;\n      B: %s;\n      R: %s)%s\n'
                    % (tuple(pas(x) for x in c)
                       + (',' if i < len(cases) - 1 else '',)))
        f.write('  );\n')
    print(len(cases), 'cases')


main()
