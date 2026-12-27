"""Record decimal goldens from CPython 3.12's Lib/_pydecimal.py.

Run with CPython 3.12 (python3.12 -I src/decimal_goldens.py). Writes
units/fpc/DecimalX/decimal_goldens.inc.

Each case runs one operation in a fresh Context with random precision,
rounding, exponent limits, capitals, clamp and traps. The operands are
exact Decimal(str) values. The expected value is the result (str() under
the case context, or bool/int/str/tuple forms) followed by the flags the
context collected; a raised exception is recorded as
"E:<class>:<message>". Context methods, the Decimal operators (run with
the case context set as the thread context), formatting, construction,
conversions and context attribute errors are all covered.

The module under test is _pydecimal, which DecimalX translates, and the
goldens are its results. Every case is also run through the C decimal
module (libmpdec) and differences in result, flags or exception class are
reported on stderr (exception messages always differ). The known
differences are: with a trapped signal _pydecimal raises at the first
trapped condition, so later flags of the same operation are not set,
while libmpdec sets every flag first; and _pydecimal's power() under
ROUND_FLOOR/ROUND_DOWN can return 1 - ulp where libmpdec returns 1.
"""

import _pydecimal as P
import decimal as C
import fractions
import os
import random
import sys

assert sys.version_info[:2] == (3, 12), sys.version
assert C.__name__ == 'decimal' and hasattr(C, '__libmpdec_version__')

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..",
                   "units", "fpc", "DecimalX", "decimal_goldens.inc")
N_CASES = 9000
rnd = random.Random(20261222)

ROUNDINGS = ['ROUND_DOWN', 'ROUND_HALF_UP', 'ROUND_HALF_EVEN',
             'ROUND_CEILING', 'ROUND_FLOOR', 'ROUND_UP', 'ROUND_HALF_DOWN',
             'ROUND_05UP']
SIGNALS = ['Clamped', 'DivisionByZero', 'Inexact', 'Overflow', 'Rounded',
           'Underflow', 'InvalidOperation', 'Subnormal', 'FloatOperation']

UNARY = ['abs', 'copy_abs', 'copy_negate', 'exp', 'is_canonical',
         'is_finite', 'is_infinite', 'is_nan', 'is_normal', 'is_qnan',
         'is_signed', 'is_snan', 'is_subnormal', 'is_zero', 'ln', 'log10',
         'logb', 'logical_invert', 'minus', 'next_minus', 'next_plus',
         'normalize', 'number_class', 'plus', 'sqrt', 'to_eng_string',
         'to_sci_string', 'to_integral_exact', 'to_integral_value']
BINARY = ['add', 'compare', 'compare_signal', 'compare_total',
          'compare_total_mag', 'copy_sign', 'divide', 'divide_int',
          'divmod', 'logical_and', 'logical_or', 'logical_xor', 'max',
          'max_mag', 'min', 'min_mag', 'multiply', 'next_toward', 'power',
          'quantize', 'remainder', 'remainder_near', 'rotate',
          'same_quantum', 'scaleb', 'shift', 'subtract']
TERNARY = ['fma', 'power3']
OPERATORS = ['op+', 'op-', 'op*', 'op/', 'op//', 'op%', 'neg', 'pos',
             'eq', 'ne', 'lt', 'le', 'gt', 'ge', 'abs()']
CONVERSIONS = ['str', 'repr', 'eng', 'hash', 'as_tuple',
               'as_integer_ratio', 'int', 'float', 'round', 'floor', 'ceil',
               'adjusted', 'bool']

TRANSCENDENTAL = {'exp', 'ln', 'log10', 'power', 'power3', 'sqrt'}


def rand_digits(n):
    s = str(rnd.randint(1, 9)) + ''.join(
        str(rnd.randint(0, 9)) for _ in range(n - 1))
    if rnd.random() < 0.25:
        # trailing zeros and 5s exercise rounding ties
        k = rnd.randint(0, n - 1)
        s = s[:n - k] + rnd.choice(['0', '5', '50', '9']) * k
        s = s[:n]
    return s


def rand_dec(prec, emax, kind='any'):
    r = rnd.random()
    if kind == 'logical':
        if r < 0.8:
            return ''.join(rnd.choice('01') for _ in range(rnd.randint(
                1, prec + 3))).lstrip('0') or '0'
    if kind == 'smallint':
        if r < 0.85:
            return str(rnd.randint(-prec - 3, prec + 3))
    if r < 0.08:
        return rnd.choice(['NaN', '-NaN', 'sNaN', 'NaN123', 'sNaN45',
                           '-sNaN7', 'Inf', '-Inf', 'Infinity', 'NaN0',
                           'NaN' + '9' * (prec + 2), 'sNaN' + '1' * prec])
    if r < 0.15:
        return rnd.choice(['0', '-0', '0E+5', '-0.000', '0E-30', '0E+12',
                           '-0E-3'])
    if r < 0.27:
        return str(rnd.randint(-25, 25))
    sign = rnd.choice(['', '', '-'])
    nd = rnd.choice([1, 1, 2, 3, prec, prec + 1, prec + 2,
                     rnd.randint(1, prec + 12)])
    nd = max(1, nd)
    digits = rand_digits(nd)
    q = rnd.random()
    if q < 0.55:
        exp = rnd.randint(-nd - 4, 4)
    elif q < 0.8:
        exp = rnd.randint(-30, 30)
    else:
        # near the exponent limits
        exp = rnd.choice([emax - nd + 1, emax - nd + 2, emax - nd,
                          -emax - nd, -emax - nd - prec, -emax - prec + 1,
                          -emax - nd + 1, emax, -emax])
    return '%s%sE%d' % (sign, digits, exp)


def rand_context():
    prec = rnd.choice([1, 2, 3, 4, 5, 6, 7, 9, 9, 12, 16, 20, 28, 28, 34,
                       40])
    rounding = rnd.choice(ROUNDINGS)
    if rnd.random() < 0.6:
        emin, emax = -999999, 999999
    else:
        emax = rnd.randint(prec, 60)
        emin = rnd.choice([-emax, -emax + 1, rnd.randint(-60, 0)])
    capitals = rnd.choice([0, 1, 1])
    clamp = 1 if rnd.random() < 0.2 else 0
    t = rnd.random()
    if t < 0.55:
        traps = []
    elif t < 0.8:
        traps = ['DivisionByZero', 'Overflow', 'InvalidOperation']
    else:
        traps = [s for s in SIGNALS if rnd.random() < 0.35]
    return [prec, rounding, emin, emax, capitals, clamp, traps]


def make_ctx(mod, c):
    prec, rounding, emin, emax, capitals, clamp, traps = c
    return mod.Context(prec=prec, rounding=getattr(mod, rounding),
                       Emin=emin, Emax=emax, capitals=capitals, clamp=clamp,
                       traps=[getattr(mod, t) for t in traps], flags=[])


def rand_spec():
    parts = []
    if rnd.random() < 0.3:
        parts.append(rnd.choice(['', '*', '0', 'x', '\u00e9']) +
                     rnd.choice('<>=^'))
    if rnd.random() < 0.3:
        parts.append(rnd.choice('+- '))
    if rnd.random() < 0.1:
        parts.append('z')
    if rnd.random() < 0.15:
        parts.append('#')
    if rnd.random() < 0.15:
        parts.append('0')
    if rnd.random() < 0.4:
        parts.append(str(rnd.randint(1, 30)))
    if rnd.random() < 0.25:
        parts.append(',')
    if rnd.random() < 0.6:
        parts.append('.' + str(rnd.choice([0, 0, 1, 2, 3, 5, 8, 12])))
    if rnd.random() < 0.8:
        parts.append(rnd.choice('eEfFgGn%'))
    s = ''.join(parts)
    if rnd.random() < 0.04:
        s = rnd.choice(['00', '.05', 'q', '<<<', ',n', '10,.2n', '.', '5.f',
                        '0<5', '*<08', '=+010.3f'])
    return s


def rand_literal():
    r = rnd.random()
    if r < 0.5:
        return rand_dec(12, 50)
    pieces = ['1', '23', '.', '.5', '5.', 'e', 'E', '+', '-', '_', ' ',
              '\t', 'nan', 'NaN', 'sNaN', 'inf', 'Infinity', 'x', '0', '9',
              'e+7', 'E-3', '__', '1_000', '\n', 'Inf', 's', 'INFINITY',
              'snan12', '0.000', '00012']
    return ''.join(rnd.choice(pieces) for _ in range(rnd.randint(1, 5)))


# digits and white space of other scripts, and what only looks like them
SCRIPTS = ['\u0661\u0662.\u0663', '\u2003 5', '\u20035e\u0664\xa0',
           'nan\u0967', 'sNaN\uff11\u0662', '\uff11\uff12\uff25\uff0b\uff13',
           '\uff11\uff12E+\uff13', '\xb2', '1\u20092', '\x1f5\x85',
           '1_\u0662', '\xe91', '\uff15_', '\u200b5', '-\uff10',
           '\U0001d7d8\U0001d7e1.\U0001d7f6', '\u0e50\u0e51', '\u30005',
           '\u20285\u2029', '\u2460', '\u4e94', '\u06f1\u06f2\u06f3e-\u06f9',
           '\u20ac5', 'x\u2028', '\xad5', "'\xe9'", '\u0967\u0966' * 20]


def rand_float():
    r = rnd.random()
    if r < 0.15:
        return rnd.choice(['0.0', '-0.0', 'inf', '-inf', 'nan', '1.0',
                           '0.1', '-2.5', '1e+300', '5e-324', '1e-07',
                           '123456789.0'])
    return repr(rnd.uniform(-1000, 1000) * 10 ** rnd.randint(-8, 8))


def gen_case(n):
    c = rand_context()
    prec, emax = c[0], c[3]
    r = rnd.random()
    if r < 0.25:
        op = rnd.choice(UNARY)
        if op in TRANSCENDENTAL and prec > 34:
            c[0] = prec = 28
        args = [rand_dec(prec, emax)]
        if op == 'logical_invert':
            args = [rand_dec(prec, emax, 'logical')]
        if op in ('ln', 'log10') and rnd.random() < 0.6:
            args = [rand_dec(prec, emax).lstrip('-')]
    elif r < 0.62:
        op = rnd.choice(BINARY)
        if op in TRANSCENDENTAL and prec > 34:
            c[0] = prec = 28
        a = rand_dec(prec, emax)
        b = rand_dec(prec, emax)
        if op.startswith('logical'):
            a = rand_dec(prec, emax, 'logical')
            b = rand_dec(prec, emax, 'logical')
        elif op in ('rotate', 'shift', 'scaleb'):
            b = rand_dec(prec, emax, 'smallint')
        elif op == 'power':
            if rnd.random() < 0.5:
                b = rnd.choice(['2', '3', '-1', '-2', '0.5', '1.5', '-0.5',
                                '10', '0.25', '7', '-3', '2.000', '1E+1',
                                '0.1', '1E-50', '33'])
            if rnd.random() < 0.3:
                a = rnd.choice(['4', '0.25', '1.21', '8', '16', '0.008',
                                '1000', '1E+10', '-8', '-2', '2', '1.000',
                                '100', '5', '25', '0.04', '9E-4'])
        elif op == 'quantize' and rnd.random() < 0.6:
            b = '1E%d' % rnd.randint(-10, 5)
        args = [a, b]
    elif r < 0.67:
        op = rnd.choice(TERNARY)
        if prec > 34:
            c[0] = prec = 28
        if op == 'power3':
            args = [str(rnd.randint(-50, 50)), str(rnd.randint(-3, 30)),
                    str(rnd.choice([1, 2, 7, 10, 97, 1000, -13, 0]))]
            if rnd.random() < 0.25:
                args = [rand_dec(prec, emax), rand_dec(prec, emax),
                        rand_dec(prec, emax)]
        else:
            args = [rand_dec(prec, emax) for _ in range(3)]
    elif r < 0.80:
        op = rnd.choice(OPERATORS)
        args = [rand_dec(prec, emax), rand_dec(prec, emax)]
        if op in ('neg', 'pos', 'abs()'):
            args = args[:1]
    elif r < 0.86:
        op = rnd.choice(CONVERSIONS)
        args = [rand_dec(prec, emax)]
        if op in ('int', 'as_integer_ratio', 'round', 'floor', 'ceil',
                  'hash'):
            # keep the integers printable
            args = [rand_dec(prec, 40)]
            if 'E' in args[0]:
                d, e = args[0].split('E')
                args = ['%sE%d' % (d, max(-40, min(30, int(e))))]
    elif r < 0.91:
        op = 'format'
        a = rand_dec(prec, 40)
        if 'E' in a:
            # 'f' formatting writes every digit of the exponent
            d, e = a.split('E')
            a = '%sE%d' % (d, max(-60, min(60, int(e))))
        args = [a, rand_spec()]
    elif r < 0.94:
        op = rnd.choice(['decimal', 'create_decimal'])
        args = [rand_literal()]
    elif r < 0.955:
        op = rnd.choice(['eqf', 'ltf', 'gef', 'create_decimal_from_float',
                         'create_decimal_float', 'from_float'])
        args = [rand_dec(prec, emax), rand_float()]
        if op in ('create_decimal_from_float', 'create_decimal_float',
                  'from_float'):
            args = [rand_float()]
    elif r < 0.965:
        op = rnd.choice(['eqfr', 'ltfr', 'gefr'])
        args = [rand_dec(prec, emax),
                '%d/%d' % (rnd.randint(-99, 99), rnd.randint(1, 40))]
    elif r < 0.975:
        op = rnd.choice(['quantize_r', 'to_integral_value_r',
                         'to_integral_exact_r'])
        args = [rand_dec(prec, emax), rnd.choice(ROUNDINGS)]
        if op == 'quantize_r':
            args.insert(1, '1E%d' % rnd.randint(-6, 3))
    elif r < 0.985:
        op = 'roundn'
        args = [rand_dec(prec, emax), str(rnd.randint(-4, 6))]
    elif r < 0.99:
        op = 'tuple'
        sign = rnd.choice([0, 1, 1, 0, 2])
        digits = [rnd.randint(0, 9) for _ in range(rnd.randint(0, 6))]
        if rnd.random() < 0.1:
            digits.append(10)
        exp = rnd.choice(['F', 'n', 'N', 'x', str(rnd.randint(-10, 10))])
        args = [str(sign), ','.join(map(str, digits)), exp]
    else:
        op = 'setattr'
        attr = rnd.choice(['prec', 'Emin', 'Emax', 'capitals', 'clamp',
                           'rounding'])
        if attr == 'rounding':
            val = rnd.choice(ROUNDINGS + ['ROUND_SIDEWAYS', 'round_up'])
        else:
            val = str(rnd.choice([-5, -1, 0, 1, 2, 7, 999999]))
        args = [attr, val]
    return op, c, args


def tostr(mod, ctx, v):
    if isinstance(v, mod.Decimal):
        return ctx.to_sci_string(v)
    if isinstance(v, tuple) and len(v) == 2 and isinstance(v[0], mod.Decimal):
        return tostr(mod, ctx, v[0]) + '|' + tostr(mod, ctx, v[1])
    if isinstance(v, tuple) and len(v) == 2:
        return '%d/%d' % v
    if isinstance(v, float):
        return repr(v)
    if isinstance(v, mod.DecimalTuple):
        return '%d|%s|%s' % (v.sign, ','.join(map(str, v.digits)),
                             v.exponent)
    return str(v)


def run(mod, op, c, args):
    ctx = make_ctx(mod, c)
    D = mod.Decimal
    saved = mod.getcontext()
    try:
        mod.setcontext(ctx)
        try:
            if op in UNARY:
                v = getattr(ctx, op)(D(args[0]))
            elif op == 'power3':
                v = ctx.power(D(args[0]), D(args[1]), D(args[2]))
            elif op in BINARY:
                v = getattr(ctx, op)(D(args[0]), D(args[1]))
            elif op == 'fma':
                v = ctx.fma(D(args[0]), D(args[1]), D(args[2]))
            elif op in OPERATORS:
                a = D(args[0])
                if op == 'neg':
                    v = -a
                elif op == 'pos':
                    v = +a
                elif op == 'abs()':
                    v = abs(a)
                else:
                    b = D(args[1])
                    v = {'op+': lambda: a + b, 'op-': lambda: a - b,
                         'op*': lambda: a * b, 'op/': lambda: a / b,
                         'op//': lambda: a // b, 'op%': lambda: a % b,
                         'eq': lambda: a == b, 'ne': lambda: a != b,
                         'lt': lambda: a < b, 'le': lambda: a <= b,
                         'gt': lambda: a > b, 'ge': lambda: a >= b}[op]()
            elif op in CONVERSIONS:
                a = D(args[0])
                if op == 'str':
                    v = str(a)
                elif op == 'repr':
                    v = repr(a)
                elif op == 'eng':
                    v = a.to_eng_string()
                elif op == 'hash':
                    if a.is_qnan():
                        v = 'qnan'
                    else:
                        v = hash(a)
                elif op == 'as_tuple':
                    v = a.as_tuple()
                elif op == 'as_integer_ratio':
                    v = a.as_integer_ratio()
                elif op == 'int':
                    v = int(a)
                elif op == 'float':
                    v = float(a)
                elif op == 'round':
                    v = round(a)
                elif op == 'floor':
                    import math
                    v = math.floor(a)
                elif op == 'ceil':
                    import math
                    v = math.ceil(a)
                elif op == 'adjusted':
                    v = a.adjusted()
                elif op == 'bool':
                    v = bool(a)
            elif op == 'format':
                v = format(D(args[0]), args[1])
            elif op == 'decimal':
                v = D(args[0])
            elif op == 'create_decimal':
                v = ctx.create_decimal(args[0])
            elif op in ('eqf', 'ltf', 'gef'):
                a = D(args[0])
                f = float(args[1])
                v = {'eqf': lambda: a == f, 'ltf': lambda: a < f,
                     'gef': lambda: a >= f}[op]()
            elif op == 'create_decimal_from_float':
                v = ctx.create_decimal_from_float(float(args[0]))
            elif op == 'create_decimal_float':
                v = ctx.create_decimal(float(args[0]))
            elif op == 'from_float':
                v = D.from_float(float(args[0]))
            elif op in ('eqfr', 'ltfr', 'gefr'):
                a = D(args[0])
                n, d = args[1].split('/')
                f = fractions.Fraction(int(n), int(d))
                v = {'eqfr': lambda: a == f, 'ltfr': lambda: a < f,
                     'gefr': lambda: a >= f}[op]()
            elif op == 'quantize_r':
                v = D(args[0]).quantize(D(args[1]),
                                        rounding=getattr(mod, args[2]))
            elif op == 'to_integral_value_r':
                v = D(args[0]).to_integral_value(
                    rounding=getattr(mod, args[1]))
            elif op == 'to_integral_exact_r':
                v = D(args[0]).to_integral_exact(
                    rounding=getattr(mod, args[1]))
            elif op == 'roundn':
                v = round(D(args[0]), int(args[1]))
            elif op == 'tuple':
                digits = [int(x) for x in args[1].split(',') if x != '']
                exp = args[2]
                if exp not in ('F', 'n', 'N', 'x'):
                    exp = int(exp)
                v = D((int(args[0]), tuple(digits), exp))
            elif op == 'setattr':
                val = args[1]
                if args[0] == 'rounding':
                    if hasattr(mod, val) and val.startswith('ROUND_'):
                        val = getattr(mod, val)
                else:
                    val = int(val)
                setattr(ctx, args[0], val)
                v = repr(ctx)
            else:
                raise AssertionError(op)
            res = 'R:' + tostr(mod, ctx, v)
        except Exception as e:
            res = 'E:%s:%s' % (type(e).__name__, e)
        flags = ','.join(s for s in SIGNALS if ctx.flags[getattr(mod, s)])
        return res, flags
    finally:
        mod.setcontext(saved)


def main():
    cases = []
    mismatches = 0
    scripts = [(op, text) for text in SCRIPTS
               for op in ('decimal', 'create_decimal')]
    while len(cases) < N_CASES + len(scripts):
        if len(cases) < N_CASES:
            op, c, args = gen_case(len(cases))
        else:
            op, text = scripts[len(cases) - N_CASES]
            c, args = rand_context(), [text]
        res, flags = run(P, op, c, args)
        cres, cflags = run(C, op, c, args)
        same = (res == cres or (res.startswith('E:') and cres.startswith('E:')
                and res.split(':')[1] == cres.split(':')[1]))
        if op in ('setattr', 'repr'):
            same = True           # Context/Decimal reprs are module-specific
        if op == 'tuple' and res.startswith('E:'):
            same = True           # libmpdec words tuple errors differently
        if not (same and flags == cflags):
            mismatches += 1
            print('C/Py difference:', op, c, args, res, flags, cres, cflags,
                  file=sys.stderr)
        cases.append((op, c, args, res, flags))
    print('C/Py differences (recorded from _pydecimal):', mismatches,
          file=sys.stderr)

    def lit(s):
        out = []
        chunk = ''
        for ch in s:
            o = ord(ch)
            if 32 <= o < 127 and ch != "'":
                chunk += ch
            else:
                if chunk:
                    out.append("'" + chunk + "'")
                    chunk = ''
                if ch == "'":
                    out.append("''''")
                elif o < 128:
                    out.append('#%d' % o)
                else:
                    for b in ch.encode('utf-8'):
                        out.append('#%d' % b)
        if chunk:
            out.append("'" + chunk + "'")
        if not out:
            return "''"
        return '+'.join(out)

    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/decimal_goldens.py from CPython %s '
                'Lib/_pydecimal.py. Do not edit. }\n' %
                sys.version.split()[0])
        f.write('const\n  DecGoldenCount = %d;\n' % len(cases))
        f.write('  DecGoldens: array[0..%d] of string = (\n' %
                (len(cases) - 1))
        rows = []
        for op, c, args, res, flags in cases:
            fields = [op, str(c[0]), c[1], str(c[2]), str(c[3]), str(c[4]),
                      str(c[5]), ','.join(c[6])] + args + [res, flags]
            rows.append('    ' + lit('\x01'.join(fields)))
        f.write(',\n'.join(rows))
        f.write(');\n')
    print('cases:', len(cases))


main()
