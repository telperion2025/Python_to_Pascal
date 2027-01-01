"""What sympy 1.14.0 answers, for the units of SymbolicX.

Writes units/extras/SymbolicX/symbolicx_goldens.inc: TEXT_GOLDENS, where
the Pascal units must write the same text, and VALUE_GOLDENS, where the
result must have the same value but may be written in another form
(simplify, solve, integrals between limits).

Usage: python3 src/symbolicx_goldens.py   (needs sympy 1.14.0)
"""

import random
import signal
from pathlib import Path

import sympy
from sympy import (S, apart, cancel, collect, count_ops, diff, expand,
                   expand_log, expand_trig, factor, integrate,
                   logcombine, powsimp, radsimp, simplify, solve, sqrtdenest,
                   symbols, sympify, together, trigsimp)

from pascal_literals import pas

OUT = (Path(__file__).resolve().parent.parent / 'units' / 'extras' /
       'SymbolicX' / 'symbolicx_goldens.inc')

x, y, z = symbols('x y z')
rnd = random.Random(20261228)

EXACT = {
    'parse': lambda e: e,
    'diff': lambda e: diff(e, x),
    'diff2': lambda e: diff(diff(e, x), x),
    'ops': lambda e: count_ops(e),
    'expand': expand,
    'factor': factor,
    'cancel': cancel,
    'together': together,
    'apart': lambda e: apart(e, x),
    'collect': lambda e: collect(expand(e), x),
    'expandlog': lambda e: expand_log(e, force=True),
    'expandtrig': expand_trig,
}

# written by hand: the examples of a school book, and what is special
CORE = '''
x + x
x*x
x - x
2*x*3
x/x
x**2*x**3
(x**2)**3
(x**2)**(1/2)
(x**y)**2
(2*x)**2
sqrt(8)
sqrt(12)*sqrt(3)
sqrt(x)*sqrt(x)
sqrt(-4)
(-8)**(1/3)
2**(1/2)*2**(1/3)
6**(1/2)/3
4**(3/2)
(2/3)**(-2)
0**0
0**x
1**x
x**0
x**1
1/0
I**2
I**7
(1 + I)**2
exp(0)
exp(1)
exp(log(x))
exp(2*log(x))
exp(I*pi)
exp(I*pi/3)
log(1)
log(E)
log(exp(3))
log(-1)
log(I)
log(8)/log(2)
sin(0)
sin(pi/6)
sin(pi/12)
sin(7*pi/5)
cos(pi/8)
cos(5*pi/4)
tan(pi/3)
tan(3*pi/8)
cot(pi/4)
sec(pi/3)
csc(pi/6)
sin(-x)
cos(-x)
sin(x + pi)
cos(x + pi/2)
sin(pi - x)
tan(x + pi)
asin(1/2)
acos(-1/2)
atan(1)
atan(sqrt(3))
sin(asin(x))
cos(asin(x))
tan(acos(x))
sinh(0)
cosh(-x)
sinh(I*x)
cosh(I*x)
tanh(0)
asinh(0)
acosh(1)
atanh(0)
sinh(asinh(x))
Abs(-3)
Abs(-x)
Abs(x*y)
Abs(3 + 4*I)
sign(-2)
sign(x)
erf(0)
erf(-x)
oo + 1
oo - oo
2*oo
-oo*3
1/oo
oo*0
x + oo
2^3
-x**2
-(x + y)
(x + y)/2
2*(x + y)
x*(y + z)
(x + 1)*(x + 1)
1/(x + 1) + 1/(x - 1)
x*y*z/(z*y)
x**2 + 2*x + 1
1 + x + x**2 + x**3
y**2*x + x**2*y
b*a + a*b
sin(x)**2 + cos(x)**2
exp(x)*exp(2*x)
2**x*2**y
x**y*x**z
sqrt(2)*x/2
x/sqrt(2)
(x**2 + 1)**(1/2)
1/sqrt(x)
x**(-3/2)
pi*x**2/4
-3*x/(4*y)
(-1)**x
(-x)**2
(-x)**3
(x - y)*(y - x)
123456789012345678901234567890*x
2**100
3**(-50)
(1/3)**x
sin(sin(sin(x)))
log(x**2)
alpha + beta1 + x_2
'''.split('\n')

DIFFS = '''
x**5
sin(x)
cos(3*x + 1)
tan(x)
cot(x)
sec(x)
csc(x)
exp(-x**2)
log(x**2 + 1)
x**x
2**x
x**n
sqrt(1 - x**2)
asin(x)
acos(x)
atan(x/2)
sinh(x)*cosh(x)
tanh(x)
coth(x)
asinh(x)
acosh(x)
atanh(x)
erf(x)
x*log(x) - x
sin(x)/x
(x**2 + 1)/(x**2 - 1)
exp(x)*sin(x)*x
f*x
7
'''.split('\n')

POLYS = [
    ('factor', '''x**2 - 1
x**4 - 1
x**4 + 4
x**2 + 1
x**3 + 3*x**2 + 3*x + 1
x**5 - 1
x**8 - 1
x**12 - 1
x**15 + 1
2*x + 4
x**2/2 - 2
x**2 - y**2
x**3 + y**3
x**3 - y**3
x**2 + 2*x*y + y**2 - z**2
a*x + a*y + b*x + b*y
x**2*y + x*y**2
12*x**3 - 27*x
x**4 + x**2 + 1
x**6 - 9*x**4 + 27*x**2 - 27
exp(2*x) - 1
sin(x)**2 - 1
(x**2 - 1)/(x**2 - 4)
x**2 - 2
x**4 - 10*x**2 + 1
6*x**4 - 5*x**3 - 38*x**2 - 5*x + 6
x**10 + x**5 + 1
(x**2 + 3*x + 1)**2*(x - 7)
x**2 + 5*x*y + 6*y**2 + x + 2*y
1/x + 1/x**2
x'''),
    ('expand', '''(x + 1)**2
(x + 1)**10
(x + y)*(x - y)
(x + y + z)**3
x*(x + 1)/2
(x + 1)**2/(x - 1)
exp(x + y)
exp(2*(x + 1))
(x*y)**2
sin((x + 1)**2)
(sqrt(x) + 1)**2
(1 + sqrt(2))**5
(1 + I)**8
(a + b)*(c + d)*(e1 + f)
2**(x + 1)
x**(y + 2)
(2*x)**y
(x + 1/x)**3'''),
    ('cancel', '''(x**2 - 1)/(x - 1)
(x**2 + 2*x + 1)/(x**2 + x)
(x**3 - y**3)/(x - y)
1/x + 1/y
(sin(x)**2 - 1)/(sin(x) + 1)
(x*y + x)/(x*z)
(2*x + 2)/4
((x + 1)**2 - 1)/x
1/(1 + 1/x)
(exp(2*x) - 1)/(exp(x) - 1)
(x - sqrt(2))*(x + sqrt(2))'''),
    ('together', '''1/x + 1/y
1/x + 1/(x + 1)
1/(x*y) + 1/y**2
x/2 + 1/3
1/(1 + 1/x) + 1/(1 + 1/y)
a/b + c/d
x + 1/x
2*x + 4'''),
    ('apart', '''1/(x**2 - 1)
1/(x*(x + 1)*(x + 2))
x**3/(x**2 + 3*x + 2)
1/(x**4 - 1)
(x**2 + 1)/(x - 1)**3
1/(x**3 + 1)
y/(x*(x + y))
x**2 + 1
1/(x**2 + 1)**2'''),
    ('collect', '''x*y + x - 3 + 2*x**2 - z*x**2 + x**3
a*x**2 + b*x**2 + a*x - b*x + c
(x + y)*(x + z)'''),
    ('expandlog', '''log(x*y)
log(x**2)
log(x/y)
log(2*x**3*y)
log(6)
log((x + 1)*(x - 1))'''),
    ('expandtrig', '''sin(x + y)
cos(x + y)
sin(2*x)
cos(3*x)
tan(x + y)
sin(x - y)
sinh(x + y)
cosh(2*x)'''),
]

SIMPLIFY = '''
sin(x)**2 + cos(x)**2
(x**2 - 1)/(x - 1)
(x**3 + x**2 - x - 1)/(x**2 + 2*x + 1)
sin(x)*cos(x)
1/x + 1/y
tan(x)*cos(x)
tan(x)**2 + 1
1 - sin(x)**2
cos(x)**2 - sin(x)**2
sin(x)**4 - 2*cos(x)**2*sin(x)**2 + cos(x)**4
cosh(x)**2 - sinh(x)**2
exp(x) + exp(-x)
sinh(x) + cosh(x)
(exp(x) - exp(-x))/(exp(x) + exp(-x))
exp(x)*exp(y)
sqrt(8) + sqrt(2)
1/(1 + sqrt(2))
x*(y + z)/(y + z)
log(6) - log(2)
(x + y)**2 - x**2 - 2*x*y
(x - y)/(y - x)
x/(x + 1) + 1/(x + 1)
sin(x)*cos(y) + cos(x)*sin(y)
sin(x)/(1 + cos(x)) + (1 + cos(x))/sin(x)
(1 - cos(x)**2)/sin(x)
exp(log(x) + y)
a*x**2 + b*x**2
(2*x + 2)/4
1/(sqrt(3) - sqrt(2))
cot(x)*sin(x)
1/(x - 1) - 1/(x + 1)
sin(2*x)/(2*sin(x))
x*exp(-x) + exp(-x)
(a + b)*c - a*c - b*c
1/(1/x + 1/y)
2**x*3**x
x*sin(x)**2 + x*cos(x)**2 + y
sqrt(1 - sin(x)**2)
exp(sin(x)**2 + cos(x)**2)
sin(3*x) - 3*sin(x) + 4*sin(x)**3
'''.split('\n')

SOLVE = '''
x**2 - 2
x**2 + 1
a*x + b
a*x**2 + b*x + c
x**2 - 5*x + 6
x**3 - 1
x**3 + x + 1
x**3 - 3*x + 1
x**3 - 6*x**2 + 11*x - 6
x**4 - 1
x**4 - 5*x**2 + 6
x**4 + x**3 + x**2 + x + 1
x**4 - 10*x**2 + 1
x**4 + 4*x + 1
x**4 + x + 1
x**5 - 1
x**6 - 7*x**3 - 8
x**8 - 1
x**6 + x**5 + x**4 + x**3 + x**2 + x + 1
(x + 1)**5 - 2
1/x - 2
1/x
(x**2 - 1)/(x - 1)
x/(x - 1) - 1/(x - 1)
sqrt(x) - 2
sqrt(x) + 2
sqrt(x + 1) - x + 1
sqrt(x) + sqrt(x + 1) - 3
x - sqrt(x) - 6
(x - 1)**(1/3) - 2
exp(x) - 2
exp(2*x) - 3*exp(x) + 2
exp(x) + exp(-x) - 4
exp(x)
2**x - 3
2**x - 5*3**x
4**x - 2**x - 2
log(x) - 1
log(x) + log(x - 1) - 1
log(x)**2 - 1
log(x) - log(2*x + 1) - 3
sin(x)
sin(x) - 1/2
2*cos(x) - 1
tan(x) - 1
sin(x) - cos(x)
sin(x) + cos(x) - 1
2*sin(x) + 3*cos(x)
sin(x)**2 - 1/4
asin(x) - 1
x**2 - y
x**2 + y*x - 1
y*x + x + 1
x*exp(x)
(x - 1)*(x - 2)**2
exp(x) - a
a/x + b/(x + 1)
x*y - z
x**2 - 4*x + 5
x**3 + 2*x**2 + x*y
3*x**3 - 2*x**2 + 5*x - 7
x**4 + 2*x**3 - x - 7
'''.split('\n')

DEFINITE = '''
x**2;0;1
exp(-x**2);-oo;oo
exp(-x);0;oo
sin(x);0;pi
1/(1 + x**2);-oo;oo
1/x;1;2
1/x**2;1;oo
log(x);0;1
x*exp(-2*x);0;oo
1/(2 + cos(x));0;2*pi
1/sqrt(1 - x**2);-1;1
1/sqrt(x);0;1
sqrt(1 - x**2);0;1
x**2;0;a
1/(x*(x + 1));1;oo
exp(-x)*sin(x);0;oo
x**2*exp(-x**2);0;oo
1/(x**4 + 1);0;oo
sin(x)**2;0;pi/2
x*log(x);0;1
1/(x**2 + x + 1);-oo;oo
cos(x);a;b
log(x)/x**2;1;oo
x**3;2;0
tan(x);0;pi/4
atan(x);0;1
log(x)**2;0;1
exp(-x)*x**5;0;oo
1/(x**2 - 1);2;oo
sin(x)*cos(x);0;pi/2
1/(5 + 4*cos(x));0;2*pi
'''.split('\n')

SYSTEMS = '''
x + y - 3;x - y - 1|x;y
x + y - 3;2*x + 2*y - 6|x;y
x + y - 3;x + y - 4|x;y
a*x + b*y - 1;x - y|x;y
x + y + z - 6;x - y + z - 2;2*x + y - z - 1|x;y;z
x + y + z - 1;x + 2*y + 3*z - 2|x;y;z
x**2 + y**2 - 5;x*y - 2|x;y
x**2 + y**2 - 1;x - y|x;y
x**2 + y**2 - 1;(x - 1)**2 + y**2 - 1|x;y
x*y - 1;x - y|x;y
x**2 - y**2;x + y - 2|x;y
x*y*z - 6;x + y + z - 6;x*y + y*z + x*z - 11|x;y;z
exp(x) - y;y - 2|x;y
'''.split('\n')

FUNCS = ['sin', 'cos', 'tan', 'exp', 'log', 'sqrt', 'atan', 'sinh', 'cosh',
         'asin', 'cot', 'sec', 'tanh', 'acos', 'asinh']


def random_expr(depth):
    """An expression of every kind, as text."""
    r = rnd.random()
    if depth == 0 or r < .12:
        return rnd.choice(['x', 'x', 'y', 'z', '2', '3', '-1', '1/2', '5/3',
                           'pi', 'I', 'E', 'x', '-4', '12'])
    if r < .4:
        return '(%s %s %s)' % (random_expr(depth - 1), rnd.choice('+-'),
                               random_expr(depth - 1))
    if r < .75:
        return '(%s)%s(%s)' % (random_expr(depth - 1), rnd.choice('***/'),
                               random_expr(depth - 1))
    if r < .88:
        return '(%s)**%s' % (random_expr(depth - 1), rnd.choice(
            ['2', '3', '(-1)', '(-2)', '(1/2)', '(3/2)', '(1/3)', '(-1/2)',
             'x', 'y', '(2*x)', '(-x)']))
    return '%s(%s)' % (rnd.choice(FUNCS), random_expr(depth - 1))


def random_term():
    names = rnd.choice(['x', 'x', 'xy', 'xyz'])
    top = rnd.choice([1, 1, 2, 3])
    return '(%s)' % ' + '.join(
        '(%d)*%s' % (rnd.choice([1, 1, 1, -1, 2, 3, -2, 5, -7]), '*'.join(
            '%s**%d' % (v, rnd.randint(0, top)) for v in names))
        for _ in range(rnd.randint(1, 3)))


def random_poly():
    return '*'.join(random_term() + rnd.choice(['', '', '**2'])
                    for _ in range(rnd.randint(1, 3)))


def random_fraction():
    text = '%s/(%s)' % (random_poly(), '*'.join(
        random_term() for _ in range(rnd.randint(1, 2))))
    if rnd.random() < .4:
        text += ' + %s/%s' % (random_term(), random_term())
    return text


class Slow(Exception):
    pass


def stop(*_):
    raise Slow


def answer(function, *args):
    """str() of the result; None when sympy has none or takes too long."""
    signal.alarm(10)
    try:
        return str(function(*args))
    except Slow:
        return None
    except (NotImplementedError, sympy.PolynomialError, ZeroDivisionError,
            TypeError, ValueError):
        return None
    finally:
        signal.alarm(0)


def solutions(text):
    """The solutions, separated by ;"""
    return ';'.join(map(str, solve(sympify(text), x)))


def system(text):
    equations, names = text.split('|')
    names = [sympify(n) for n in names.split(';')]
    found = solve([sympify(e) for e in equations.split(';')], names,
                  dict=True)
    return '|'.join(';'.join(str(row.get(n, n)) for n in names)
                    for row in found)


def definite(text):
    f, a, b = [sympify(part) for part in text.split(';')]
    return integrate(f, (x, a, b))


def lines(texts):
    if isinstance(texts, str):
        texts = texts.split('\n')
    return [t.strip() for t in texts if t.strip()]


def text_cases():
    cases = [('parse', t) for t in lines(CORE)]
    cases += [('ops', t) for t in lines(CORE)[:60]]
    cases += [('diff', t) for t in lines(DIFFS)]
    cases += [('diff2', t) for t in lines(DIFFS)]
    for op, texts in POLYS:
        cases += [(op, t) for t in lines(texts)]
    for _ in range(700):
        cases.append((rnd.choice(['parse', 'diff']),
                      random_expr(rnd.choice([1, 2, 2, 3]))))
    for _ in range(300):
        cases.append((rnd.choice(['expand', 'factor', 'cancel', 'collect']),
                      random_poly()))
    for _ in range(250):
        cases.append((rnd.choice(['factor', 'cancel', 'together']),
                      random_fraction()))
    result = []
    for op, text in dict.fromkeys(cases):
        expr = answer(sympify, text)
        if expr is None or 'Accum' in expr:
            continue
        found = answer(lambda: EXACT[op](sympify(text)))
        # nan and sums with limits are no use as a comparison, and a
        # division by 0 only when nothing else is done with it
        if found is None or 'AccumBounds' in found or (
                op != 'parse' and ('nan' in found or 'zoo' in found)):
            continue
        result.append((op, text, found))
    return result


def value_cases():
    result = []

    def put(op, text, found):
        if found is None or any(w in found for w in (
                'Piecewise', 'LambertW', 'CRootOf', 'Integral', 'floor')):
            print('left out:', op, text, found)
            return
        result.append((op, text, found))

    for text in lines(SIMPLIFY):
        put('simplify', text, answer(lambda: simplify(sympify(text))))
    for op, function, texts in (
            ('trigsimp', trigsimp, ['2*sin(x)**2 + 3*cos(x)**2',
                                    'sin(x)**2*cos(x)**2', 'cos(x)/sin(x)',
                                    '2*sinh(x)*cosh(x)',
                                    'cosh(x)**2 + sinh(x)**2',
                                    'sin(x)*sin(y) + cos(x)*cos(y)']),
            ('powsimp', powsimp, ['x**y*x**z*y**z', 'exp(x)*exp(y)*x',
                                  '2**x*4', 'x**2*x**y']),
            ('logcombine', logcombine, ['a*log(2) + log(3)',
                                        '2*log(3) - log(5)',
                                        'log(x) + log(2)']),
            ('radsimp', radsimp, ['1/(1 + sqrt(2))', '1/(sqrt(5) - sqrt(3))',
                                  '1/(x + sqrt(2))',
                                  '(2 + sqrt(2))/(3 + sqrt(2))',
                                  '1/(1 + sqrt(2) + sqrt(3))',
                                  '1/(x + sqrt(y))', '1/(1 + I)']),
            ('sqrtdenest', sqrtdenest, ['sqrt(3 + 2*sqrt(2))',
                                        'sqrt(5 - 2*sqrt(6))',
                                        'sqrt(3 + sqrt(2))'])):
        for text in texts:
            put(op, text, answer(lambda: function(sympify(text))))
    for text in lines(SOLVE):
        put('solve', text, answer(solutions, text))
    for text in lines(SYSTEMS):
        put('system', text, answer(system, text))
    for text in lines(DEFINITE):
        put('definite', text, answer(definite, text))
    for _ in range(250):
        text = random_expr(rnd.choice([2, 3]))
        found = answer(lambda: sympify(text).subs(
            {x: S(3)/7, y: S(5)/4, z: S(11)/8}).n(20, chop=True))
        # only real values below the range of Double
        if found is None or 'I' in found or 'nan' in found or 'zoo' in \
                found or 'oo' in found or abs(float(found)) > 1e12:
            continue
        result.append(('number', text, repr(float(found))))
    return result


def write(out, name, cases):
    out.write('  %s: array[0..%d] of TSymbolicGolden = (\n' % (
        name, len(cases) - 1))
    out.write(',\n'.join(
        '    (Op: %s;\n     Text: %s;\n     Found: %s)' % tuple(
            map(pas, case)) for case in cases))
    out.write(');\n')


def main():
    assert sympy.__version__ == '1.14.0'
    signal.signal(signal.SIGALRM, stop)
    texts, values = text_cases(), value_cases()
    with open(OUT, 'w', encoding='ascii', newline='\n') as out:
        out.write('{ What sympy 1.14.0 answers. Written by '
                  'src/symbolicx_goldens.py. }\n\n')
        out.write('type\n  TSymbolicGolden = record\n'
                  '    Op, Text, Found: string;\n  end;\n\nconst\n')
        write(out, 'TEXT_GOLDENS', texts)
        out.write('\n')
        write(out, 'VALUE_GOLDENS', values)
    print(len(texts), 'texts,', len(values), 'values')


if __name__ == '__main__':
    main()
