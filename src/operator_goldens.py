#!/usr/bin/env python3.12
"""Generate units/fpc/PyOperator/operator_goldens.inc from CPython 3.12.

    python3.12 -I src/operator_goldens.py > units/fpc/PyOperator/operator_goldens.inc

Every expected value is recorded from the operator module of the
interpreter running this script; the committed file comes from
CPython 3.12.13. Deterministic (fixed random seed).

Values are JSON (json.dumps, ASCII): null, booleans, ints, floats
(always written with a '.' or exponent), strings, lists, and dicts
with str keys. A case is fields joined with '`':
    u`op`V                 unary op: not_, pos, invert, inv
    b`op`A`B               binary op: and_, or_, xor, lshift, rshift,
                           matmul, concat, and floordiv/mod on floats
    i`op`A`B               in-place op (iadd ... iconcat) on A
    d`A`K                  delitem(A, K); K is i<int>, s<json str> or
                           l<start>,<stop>,<step> (N for None)
    m`name`ARGS`KW`OBJ     methodcaller(name, *ARGS, **KW)(OBJ); ARGS
                           a JSON list, KW a JSON object
    f`FMT`K`ARGS           mod(FMT, ARGS) of a str; K is T when ARGS is a
                           tuple and V for one value
    x`KIND`op`...          tuples, complex numbers and the messages for a
                           wrong number of arguments; KIND is u, b, i, d,
                           g (itemgetter) or m, with fields as above, but
                           {"_t":[...]} is a tuple and {"_lit":"complex",
                           "re":x,"im":y} a complex number, and results
                           are written with repr()
The expected value is the result as compact JSON (tuples and dict
views as lists); for i, d and m it is followed by '`' and the operand
afterwards (in-place ops and methods may mutate it). An exception
gives 'E:<Exception>:<str(exc)>'.
"""

import json
import operator
import random
import sys
import warnings

warnings.simplefilter('ignore', DeprecationWarning)

random.seed(20261217)

INTS = [0, 1, -1, 2, 5, -7, 63, 2 ** 40, -(2 ** 33), 3]
FLOATS = [1.5, -0.0, 2.0, 0.25, -3.75]
STRS = ['', 'ab', 'a b', 'é中', ' x  y ', 'abcab', 'a,b,,c', '\u3000z\x85',
        'k', 'kv', 'abc']
LISTS = [[], [1, 2], ['a', 'b'], [['a', 1], ['b', 2]], ['ab', 'cd'],
         [1, 'a', None], [[1, 2, 3]], [2, 1, 2]]
DICTS = [{}, {'a': 1}, {'a': 1, 'b': 2}, {'b': 3, 'c': [1]}, {'k': 'v'}]
POOL = (INTS + [True, False, None] + FLOATS + STRS + LISTS + DICTS)


def dump(v):
    return json.dumps(v, separators=(',', ':'))


def fits(v):
    """Results the value model can hold exactly."""
    if isinstance(v, (bool, int)) or v is None:
        return True
    if isinstance(v, float):
        return v == v and abs(v) != float('inf')
    if isinstance(v, (list, tuple)):
        return all(fits(x) for x in v)
    if isinstance(v, dict):
        return all(isinstance(k, str) and fits(x) for k, x in v.items())
    return isinstance(v, str)


def norm(v):
    if isinstance(v, tuple):
        return [norm(x) for x in v]
    if isinstance(v, list):
        return [norm(x) for x in v]
    if isinstance(v, dict):
        return {k: norm(x) for k, x in v.items()}
    if type(v).__name__ in ('dict_keys', 'dict_values', 'dict_items'):
        return [norm(x) for x in v]
    return v


def err(e):
    return 'E:%s:%s' % (type(e).__name__, e)


import copy

CASES = []


def add(case, exp):
    CASES.append((case, exp))


def rv():
    return copy.deepcopy(random.choice(POOL))


# unary
for name in ['not_', 'pos', 'invert', 'inv']:
    for v in POOL:
        try:
            r = getattr(operator, name)(copy.deepcopy(v))
            exp = dump(norm(r))
        except Exception as e:
            exp = err(e)
        add('u`%s`%s' % (name, dump(v)), exp)

# binary
for name in ['and_', 'or_', 'xor', 'lshift', 'rshift', 'matmul', 'concat']:
    for _ in range(170):
        a, b = rv(), rv()
        if name == 'lshift' and isinstance(b, int) and b > 200:
            continue
        try:
            r = getattr(operator, name)(a, b)
            if not fits(r):
                continue
            exp = dump(norm(r))
        except Exception as e:
            exp = err(e)
        add('b`%s`%s`%s' % (name, dump(a), dump(b)), exp)

# float floor division and modulo (Objects/floatobject.c _float_div_mod)
for _ in range(600):
    def rf():
        r = random.random()
        if r < 0.3:
            return random.choice([0.1, 1.0, -1.0, 0.25, 3.0, 1e16, -1e-300,
                                  0.0, -0.0, 7, -8589934592, 2 ** 40])
        return random.uniform(-1e6, 1e6) * 10 ** random.randint(-8, 8)
    a, b = rf(), rf()
    name = random.choice(['floordiv', 'mod'])
    try:
        r = getattr(operator, name)(a, b)
        if not fits(r):
            continue
        exp = dump(r)
    except Exception as e:
        exp = err(e)
    add('b`%s`%s`%s' % (name, dump(a), dump(b)), exp)

# in-place
INPLACE = ['iadd', 'isub', 'imul', 'itruediv', 'ifloordiv', 'imod', 'ipow',
           'iand', 'ior', 'ixor', 'ilshift', 'irshift', 'imatmul', 'iconcat']
for name in INPLACE:
    n = 0
    while n < 110:
        a, b = rv(), rv()
        if name in ('imod',) and isinstance(a, str):
            continue  # has cases of its own below
        if name in ('imul', 'ilshift', 'ipow') and isinstance(b, int) and \
                abs(b) > 100:
            continue
        if name in ('imul',) and isinstance(a, int) and abs(a) > 100 and \
                isinstance(b, (str, list)):
            continue
        if name == 'ipow' and isinstance(a, int) and abs(a) > 100:
            continue
        if name == 'ior' and isinstance(a, dict) and not isinstance(b, dict):
            # pairs with non-str keys are not representable
            try:
                keys = [list(x)[0] for x in b] if isinstance(b, (list, str)) \
                    else []
                if any(not isinstance(k, str) for k in keys):
                    continue
            except Exception:
                pass
        a0 = dump(a)
        try:
            r = getattr(operator, name)(a, b)
            if not fits(r):
                continue
            exp = dump(norm(r)) + '`' + dump(norm(a))
        except Exception as e:
            exp = err(e)
        add('i`%s`%s`%s' % (name, a0, dump(b)), exp)
        n += 1

# delitem
def enc_key(k):
    if isinstance(k, slice):
        f = lambda x: 'N' if x is None else str(x)
        return 'l%s,%s,%s' % (f(k.start), f(k.stop), f(k.step))
    if isinstance(k, str):
        return 's' + dump(k)
    return 'i%d' % k


KEYS = [0, 1, -1, 5, -9, 'a', 'b', 'zz', slice(None, None, None),
        slice(1, None, None), slice(None, None, 2), slice(None, None, -1),
        slice(-2, None, None), slice(3, 0, -1), slice(0, 10, 3)]
for _ in range(300):
    a = random.choice(LISTS + DICTS + STRS[:3] + [1, None, 1.5, True])
    a = copy.deepcopy(a)
    k = random.choice(KEYS)
    a0 = dump(a)
    try:
        operator.delitem(a, k)
        exp = 'null`' + dump(a)
    except Exception as e:
        exp = err(e)
    add('d`%s`%s' % (a0, enc_key(k)), exp)

# methodcaller
ARGPOOL = INTS[:7] + [None, True, 1.5, 'a', 'b', 'ab', '', ',', ' ', 'z',
                      'é', [1], ['a', 'b'], ['x'], ['ab', 'c'], {'q': 1}]
SPECS = {
    'list': [('append', 1, 1), ('extend', 1, 1), ('insert', 2, 2),
             ('pop', 0, 1), ('remove', 1, 1), ('index', 1, 3),
             ('count', 1, 1), ('clear', 0, 0), ('copy', 0, 0),
             ('reverse', 0, 0)],
    'dict': [('get', 1, 2), ('keys', 0, 0), ('values', 0, 0),
             ('items', 0, 0), ('pop', 1, 2), ('popitem', 0, 0),
             ('setdefault', 1, 2), ('copy', 0, 0), ('clear', 0, 0),
             ('update', 0, 1)],
    'str': [('find', 1, 3), ('rfind', 1, 3), ('index', 1, 3),
            ('rindex', 1, 3), ('count', 1, 3), ('startswith', 1, 3),
            ('endswith', 1, 3), ('replace', 2, 3), ('join', 1, 1),
            ('split', 0, 2), ('rsplit', 0, 2), ('strip', 0, 1),
            ('lstrip', 0, 1), ('rstrip', 0, 1), ('partition', 1, 1),
            ('rpartition', 1, 1), ('removeprefix', 1, 1),
            ('removesuffix', 1, 1)],
}
OBJS = {'list': LISTS, 'dict': DICTS,
        'str': STRS + ['a b c', '  lead', 'trail  ', 'a,,b', 'aaa', 'xyzxyz']}


def rarg(name, pos, kind):
    r = random.random()
    if kind == 'str' and name in ('find', 'rfind', 'index', 'rindex',
                                  'count', 'startswith', 'endswith') and pos > 0:
        return random.choice([None, 0, 1, 2, -1, -3, 5, 10, 'a'])
    if kind == 'str' and r < 0.7:
        return random.choice(['a', 'b', 'ab', '', ',', ' ', 'z', 'x', 'é',
                              'c', 'aa', 'yz'] if pos < 2 or name != 'replace'
                             else [0, 1, 2, -1])
    if kind == 'list' and name in ('insert', 'pop', 'index') and \
            (pos == 0) == (name != 'index') and r < 0.8:
        return random.choice([0, 1, -1, 2, 5, -5])
    return copy.deepcopy(random.choice(ARGPOOL))


for i in range(2400):
    kind = random.choice(['list', 'dict', 'str', 'str'])
    name, lo, hi = random.choice(SPECS[kind])
    nargs = random.randint(lo, hi)
    if random.random() < 0.03:
        nargs = hi + 1  # arity errors are not compared; skip below
    args = [rarg(name, p, kind) for p in range(nargs)]
    kw = {}
    if kind == 'str' and name in ('split', 'rsplit') and random.random() < 0.3:
        args = args[:1]
        kw = {'maxsplit': random.choice([0, 1, 2, -1])}
    if kind == 'dict' and name == 'update' and random.random() < 0.3:
        kw = {'z': random.choice(INTS[:4]), 'a': 'new'}
    obj = copy.deepcopy(random.choice(OBJS[kind]))
    if kind == 'dict' and name in ('setdefault',) and args and \
            not isinstance(args[0], (str, list, dict)):
        continue  # non-str keys are not representable
    if kind == 'dict' and name == 'update' and args:
        b = args[0]
        if not isinstance(b, (dict, int, float, bool, type(None))):
            try:
                if any(not isinstance(list(x)[0], str) for x in b):
                    continue
            except Exception:
                pass
    o0 = dump(obj)
    try:
        r = operator.methodcaller(name, *args, **kw)(obj)
        if not fits(norm(r)):
            continue
        exp = dump(norm(r)) + '`' + dump(obj)
    except TypeError as e:
        if nargs > hi or 'argument' in str(e) and 'takes' in str(e) or \
                'expected at' in str(e):
            continue
        exp = err(e)
    except Exception as e:
        exp = err(e)
    add('m`%s`%s`%s`%s' % (name, dump(args), dump(kw), o0), exp)

# AttributeError for unknown methods
for v in [1, 'a', None, True, 1.5, [1], {}]:
    try:
        operator.methodcaller('frobnicate')(v)
    except AttributeError as e:
        add('m`frobnicate`[]`{}`%s' % dump(v), err(e))

# str % args (PyUnicode_Format)
FARGS = [0, 1, -1, 42, -255, 65, 0x20AC, 2 ** 40, -(2 ** 63), True, False,
         None, 1.5, -0.0, 0.1, -2.5, 1e16, 1e300, 123456.789, 1e-7, 1e22,
         'a', 'text', '', 'é', '中文字', "it's", 'a\nb', [], [1, 'a'],
         [1.0, None], {}, {'a': 1}, {'k': 'v', 'n': -7, 'x': 2.5}]
FIXED = [('%', [1]), ('%', []), ('100%', []), ('100%%', []), ('%%%s', ['a']),
         ('%d%%', [5]), ('%s', []), ('%s %s', [1]), ('%s', [1, 2]),
         ('x', [1]), ('x', []), ('%(a)s', [1]), ('%5', [1]), ('%.', [1]),
         ('%.5', [1]), ('%l', [1]), ('%ld %hi %Lu', [1, 2, 3]),
         ('%lld', [1]), ('%*d', [5, 42]), ('%-*d|', [5, 42]),
         ('%*d|', [-5, 42]), ('%.*f', [2, 1.239]), ('%.*f', [-2, 1.7]),
         ('%*.*f', [9, 3, 2.5]), ('%*d', ['a', 1]), ('%.*d', [1.5, 1]),
         ('%*d', [1]), ('%99999999999999999999d', [1]),
         ('%.99999999999d', [1]), ('%y', [1]), ('é%y', [1]), ('é%中', [1]),
         ('%\x01', [1]), ('%c', ['ab']), ('%c', [-1]), ('%c', [0x110000]),
         ('%c%c', [0x1F600, 'é']), ('%5c|%-5c|', ['é', 66]), ('%c', [1.5]),
         ('%c', [None]), ('%c', [2 ** 40]), ('%c', [True]),
         ('%#o %#x %#X', [8, 255, 255]), ('%#010x|%-#10X|', [255, -255]),
         ('%#.5x', [-10]), ('%+.3d', [7]), ('% 05d', [42]), ('%05s', ['a']),
         ('%-05d|', [3]), ('%#g %#.0f %#.0e', [1.0, 2.0, 3.0]),
         ('%.0f %.0f %.0f', [0.5, 1.5, 2.5]), ('%.30f', [0.1]),
         ('%.3s|%.3r|%.3a', ['中文字x', 'abc', 'é']), ('%F %G', [1.5, 1e-9])]
KEYED = ['%(a)s', '%(a)d and %(a)05.1f', '%(b)s', '%(k)s %(n)+d', '%(a',
         '%()s', '%(k)s %s', '%s', 'x', '%', '%(n)#x|%(x)8.3e|%(k)-4r|',
         '%(a(b))s', '%(a)*d', '%(k)', '%(k)y', '%% %(a)%', '%d']


def percent(fmt, kind, args):
    try:
        r = operator.mod(fmt, tuple(args) if kind == 'T' else args)
        exp = dump(r)
    except Exception as e:
        exp = err(e)
    add('f`%s`%s`%s' % (dump(fmt), kind, dump(args)), exp)


for fmt, args in FIXED:
    percent(fmt, 'T', args)
for fmt in KEYED + ['%s', '%r', '%s %s', 'x', '%d', '%5s']:
    for a in ({'a': 1}, {'k': 'v', 'n': -7, 'x': 2.5}, {}, [1, 2], [], 'str',
              '', 7, None, 2.5):
        percent(fmt, 'V', a)
for _ in range(1500):
    fmt, args = '', []
    for _ in range(random.choice([1, 1, 2, 3])):
        fmt += random.choice(['', '', 'x', ' ', 'é=', '%%'])
        spec = '%' + ''.join(random.sample('-+ #0', random.choice(
            [0, 0, 0, 1, 1, 2, 3])))
        spec += random.choice(['', '', '', '1', '6', '12', '*'])
        spec += random.choice(['', '', '', '.', '.0', '.1', '.4', '.12', '.*'])
        args += [random.choice([0, 3, 8, -6])] * spec.count('*')
        conv = random.choice('sradiuoxXeEfFgGc')
        # mostly a value that the letter takes
        pool = FARGS
        if random.random() < 0.8:
            if conv in 'diuoxX':
                pool = FARGS[:11]
            elif conv in 'eEfFgG':
                pool = FARGS[:21]
        fmt += spec + conv
        args.append(random.choice(pool))
    if random.random() < 0.05:
        args = args[:-1]
    percent(fmt, 'T', args)


# whole numbers of any size, and their meeting with floats
rng = random.Random(20261227)
sys.set_int_max_str_digits(0)
BIG = [10 ** 30, -10 ** 30, 2 ** 63, 2 ** 63 - 1, -2 ** 63, -2 ** 63 - 1,
       2 ** 64, 2 ** 53 + 1, 10 ** 400, -10 ** 400, 2 ** 1024 - 2 ** 970,
       2 ** 1024 - 2 ** 970 - 1, 3 ** 80, -7 ** 50, 0, 1, -1, 2, 3, -5, 64,
       True, False, 10 ** 16 + 1]
REAL = [0.0, -0.0, 1.0, -1.0, 0.5, 2.0, 2.0 ** 63, -2.0 ** 63, 1e30, -1e30,
        1e308, 5e-324, 1e-300, float('inf'), float('-inf'), float('nan'), 3.7,
        2.0 ** 1023]


def number():
    r = rng.random()
    if r < 0.45:
        return rng.choice(BIG)
    if r < 0.65:
        return rng.choice(REAL)
    v = rng.getrandbits(rng.choice([5, 40, 63, 64, 65, 130, 300]))
    return -v if rng.random() < 0.5 else v


def record(kind, name, *args):
    if name == 'pow' and isinstance(args[0], int) and \
            isinstance(args[1], int) and args[1] > 60 and abs(args[0]) > 1:
        return
    f = operator.attrgetter(name[1:]) if name[0] == '.' else \
        getattr(operator, name)
    case = '`'.join([kind, name] + [dump(a) for a in args])
    try:
        r = f(*args)
        if isinstance(r, complex):
            return
        exp = dump(r)
    except MemoryError:
        return
    except Exception as e:
        exp = err(e)
    if len(exp) > 1500:
        return
    add(case, exp)


for v in BIG:
    for name in ('not_', 'truth', 'pos', 'neg', 'abs', 'invert', 'index',
                 '.real', '.imag', '.numerator', '.denominator'):
        record('u', name, v)
for name in ('add', 'sub', 'mul', 'truediv', 'floordiv', 'mod', 'pow', 'and_',
             'or_', 'xor', 'lshift', 'rshift', 'eq', 'ne', 'lt', 'le', 'gt',
             'ge'):
    for _ in range(40 if name in ('eq', 'ne', 'lt', 'le', 'gt', 'ge')
                   else 170):
        a, b = number(), number()
        if name in ('lshift', 'rshift', 'pow') and rng.random() < 0.6:
            b = rng.choice([0, 1, 2, 5, 13, 31, 32, 63, 64, 65, 100, 127])
        record('b', name, a, b)
for a, b in (('ab', 10 ** 30), ([], -10 ** 30), (2 ** 64, 'x'), (2 ** 70, [])):
    record('b', 'mul', a, b)
    record('b', 'eq', a, b)
    record('b', 'lt', a, b)
record('b', 'contains', [1, 2 ** 70], 2 ** 70)
record('b', 'contains', [1, 2.0 ** 70], 2 ** 70)
record('b', 'contains', {'a': 1}, 2 ** 70)
for name, args, obj in (
        ('find', ['c', 10 ** 30], 'abc'), ('find', ['c', -10 ** 30], 'abc'),
        ('count', ['c', 0, 10 ** 30], 'abc'), ('split', [',', 10 ** 30], 'a'),
        ('replace', ['a', 'b', 10 ** 30], 'a'), ('insert', [2 ** 63, 1], [1]),
        ('insert', [-2 ** 70, 1], [1]), ('pop', [2 ** 63], [1]),
        ('index', [1, 2 ** 64], [1]), ('index', [1, -2 ** 64], [1]),
        ('index', [2 ** 64], [1, 2 ** 64]), ('count', [2 ** 64], [2 ** 64]),
        ('remove', [2 ** 64], [2 ** 64, 1])):
    o0 = dump(obj)
    try:
        r = operator.methodcaller(name, *args)(obj)
        exp = dump(r) + '`' + dump(obj)
    except Exception as e:
        exp = err(e)
    add('m`%s`%s`{}`%s' % (name, dump(args), o0), exp)


# tuples, complex numbers and wrong numbers of arguments
xrng = random.Random(20261228)
CPLX = [0j, complex(-0.0, -0.0), 1j, 1 + 0j, 2 - 3j, -0.5 + 0.25j, 3 + 4j,
        complex(0.0, float('inf')), complex(float('nan'), 1.0), 1e200 + 1e200j,
        complex(1, -0.0), 2 ** 53 + 0j]
TUPS = [(), (1,), (1, 2), ('a', 'b'), ('a', ('b', 2)), (1, [2]), (2, 1, 2),
        (1j, None), (1.5, 'x', (3,))]
XPOOL = (CPLX * 2 + TUPS * 3 + [[], [1, 2], [1, (2, 'a')], [('a', 1)],
         {}, {'a': 1}, {'k': (1, 2j)}, None, True, 0, 1, -2, 3, 10 ** 400,
         0.5, -1.5, 'a', '', 'ab'])


def enc(v):
    if isinstance(v, tuple):
        return {'_t': [enc(x) for x in v]}
    if isinstance(v, list):
        return [enc(x) for x in v]
    if isinstance(v, dict):
        return {k: enc(x) for k, x in v.items()}
    if isinstance(v, complex):
        return {'_lit': 'complex', 're': v.real, 'im': v.imag}
    return v


def show(v):
    if type(v).__name__ in ('dict_keys', 'dict_values', 'dict_items'):
        v = list(v)
    return repr(v)


def xv():
    return copy.deepcopy(xrng.choice(XPOOL))


def xadd(kind, name, args, call, after=None):
    case = '`'.join(['x', kind, name] + [
        a if isinstance(a, bytes) else dump(enc(a)) for a in args])
    try:
        r = show(call())
        if after is not None:
            r += '`' + show(after)
    except MemoryError:
        return
    except Exception as e:
        r = err(e)
    if len(r) < 900:
        add(case, r)


for name in ('not_', 'truth', 'pos', 'neg', 'abs', 'invert', 'index', '.real',
             '.imag', '.foo', 'length_hint'):
    for v in CPLX + TUPS:
        f = operator.attrgetter(name[1:]) if name[0] == '.' else \
            getattr(operator, name)
        xadd('u', name, [v], lambda: f(v))
for name in ('add', 'sub', 'mul', 'truediv', 'floordiv', 'mod', 'pow', 'and_',
             'or_', 'lshift', 'matmul', 'eq', 'ne', 'lt', 'ge', 'contains',
             'concat', 'countOf', 'indexOf'):
    for _ in range(90 if name in ('add', 'mul', 'pow', 'eq', 'lt') else 45):
        a, b = xv(), xv()
        if name == 'pow':
            a, b = (xrng.choice(CPLX + [2, -8, 0, 0.5, -2.0, -1.5, True]),
                    xrng.choice(CPLX + [2, -1, 0, 3, 0.5, -0.5, 1.5, 7, 100]))
            if repr(a) == '(1e+200+1e+200j)':
                continue
            try:
                # the last digit of other powers depends on the C library
                if isinstance(a ** b, complex) and b != int(b.real):
                    continue
            except Exception:
                pass
        if name == 'mul' and (a == 10 ** 400) != (b == 10 ** 400) and \
                not isinstance(a, complex) and not isinstance(b, complex):
            continue
        xadd('b', name, [a, b], lambda: getattr(operator, name)(a, b))
for name in ('iadd', 'isub', 'imul', 'ipow', 'ior', 'iconcat', 'itruediv'):
    for _ in range(40):
        a, b = xv(), xv()
        if name in ('imul', 'ipow') and 10 ** 400 in [
                x for x in (a, b) if isinstance(x, int)]:
            continue
        if name == 'ior' and isinstance(b, (list, tuple)) and \
                isinstance(a, dict) and b not in ([], (), [('a', 1)]):
            continue
        e = [copy.deepcopy(a), copy.deepcopy(b)]
        if name == 'ipow':
            continue
        xadd('i', name, e, lambda: getattr(operator, name)(a, b), a)
for v in TUPS + CPLX[:2] + [[1, (2,)], 'abc']:
    for k in KEYS[:6] + KEYS[8:]:
        xadd('g', enc_key(k), [v], lambda: operator.itemgetter(k)(v))
        w = copy.deepcopy(v)
        if isinstance(v, (tuple, complex)):
            xadd('d', enc_key(k), [v], lambda: operator.delitem(w, k))
for fmt, v in (('%s|%r', (1j, -0.0 - 1j)), ('%d', 1j), ('%f', (1j,)),
               ('%s', 2 + 1j), ('%s', ((1,),)), ('x', 1j), ('%s', (1, 2))):
    xadd('b', 'mod', [fmt, v], lambda: operator.mod(fmt, v))


def xm(name, args, kw, obj):
    o0 = copy.deepcopy(obj)
    a0 = copy.deepcopy(args)
    xadd('m', name, [a0, kw, o0],
         lambda: operator.methodcaller(name, *args, **kw)(obj), obj)


XOBJ = {'list': [[], [3, 1, 2], ['b', 'a', 'C'], [1, 'a'], [(2, 'b'), (1, 'z'),
                 (2, 'a')], [1.5, 1, True, 0], [1j, 2]],
        'dict': [{}, {'a': 1}, {'a': 1, 'b': (2, 3)}],
        'tuple': TUPS,
        'str': ['', 'ab', 'a\tbc\td', '-42', '+7', 'one\r\ntwo\nthree\n',
                'hELLO wORLD', '\u00e9t\u00e9', '\u00df', '\u0660\u00b2',
                '{} {a}', '{0[1]}|{0}', '{0.real}{a!r:>5}', 'x\x85y', 'abcab',
                '{', '{:d}', '12', ' '],
        'int': [0, 1, -5, 255, 10 ** 40, -2 ** 64], 'bool': [True, False],
        'float': [0.0, -1.5, 0.1, 1e300, 5e-324, 3.0, float('inf'),
                  float('nan')],
        'complex': CPLX}
METHODS = {
    'list': 'append extend insert pop remove index count clear copy reverse '
            'sort'.split(),
    'dict': 'get keys values items pop popitem setdefault copy clear update '
            'fromkeys'.split(),
    'tuple': ['index', 'count'],
    'str': 'find rfind index rindex count startswith endswith replace join '
           'split rsplit strip lstrip rstrip partition rpartition '
           'removeprefix removesuffix capitalize casefold lower swapcase '
           'title upper isalnum isalpha isascii isdecimal isdigit '
           'isidentifier islower isnumeric isprintable isspace istitle '
           'isupper center ljust rjust zfill expandtabs splitlines format '
           'format_map'.split(),
    'int': 'bit_length bit_count conjugate as_integer_ratio is_integer'
           .split(),
    'float': 'conjugate as_integer_ratio is_integer'.split(),
    'complex': ['conjugate']}
METHODS['bool'] = METHODS['int']
XARGS = [0, 1, 2, 7, -1, None, 'a', 'b', 'ab', '', ('a',), ('b', 'x'),
         ('a', 1), (), [1], 1j, 1.5, True, 2 ** 70, {'a': (1, 2)}]
NAMES = {'split': ['sep', 'maxsplit'], 'rsplit': ['sep', 'maxsplit'],
         'expandtabs': ['tabsize'], 'splitlines': ['keepends'],
         'sort': ['reverse', 'reverse', 'key'], 'format': ['a', 'b'],
         'update': ['a', 'b']}


def safe(kind, name, args):
    # what the value model cannot hold, or CPython would run out of memory
    if name in ('center', 'ljust', 'rjust', 'zfill', 'expandtabs'):
        return 2 ** 70 not in args[:1] or name == 'expandtabs'
    if name in ('setdefault', 'fromkeys', 'update'):
        for a in args[:1]:
            its = a if isinstance(a, (tuple, list)) else [a]
            if name == 'setdefault' and isinstance(a, tuple):
                return False
            if name != 'setdefault' and not isinstance(a, (tuple, list)):
                continue
            if any(not isinstance(x, str) for x in its):
                return False
    return True


for kind, names in METHODS.items():
    for name in names:
        tries = 34 if kind in ('str', 'list', 'tuple') else 22
        if name.startswith('is') or name in ('capitalize', 'casefold', 'lower',
                                             'swapcase', 'title', 'upper'):
            for o in XOBJ[kind]:
                xm(name, [], {}, copy.deepcopy(o))
            tries = 3
        for _ in range(tries):
            n = xrng.choice([0, 1, 1, 1, 2, 2, 3, 4])
            args = [copy.deepcopy(xrng.choice(XARGS)) for _ in range(n)]
            kw = {}
            if xrng.random() < 0.15 or name in NAMES and xrng.random() < 0.5:
                args = args[:xrng.choice([0, 0, 1])]
                kw = {xrng.choice(NAMES.get(name, ['x']) + ['x']):
                      xrng.choice(XARGS[:6] + [True, 'a'])}
            if safe(kind, name, args):
                xm(name, args, kw, copy.deepcopy(xrng.choice(XOBJ[kind])))


def lit(s, indent='    '):
    """Pascal literal; non-ASCII (only in error messages) as #nnn
    UTF-8 byte constants."""
    pieces, cur = [], ''
    for ch in s:
        if 32 <= ord(ch) < 127:
            cur += ch.replace("'", "''")
        else:
            if cur:
                pieces.append("'%s'" % cur)
                cur = ''
            pieces.append(''.join('#%d' % b for b in ch.encode('utf-8')))
        if len(cur) >= 200:
            pieces.append("'%s'" % cur)
            cur = ''
    if cur or not pieces:
        pieces.append("'%s'" % cur)
    lines, line = [], ''
    for p in pieces:
        if len(line) + len(p) > 200 and line:
            lines.append(line)
            line = ''
        line += p
    lines.append(line)
    return (" +\n" + indent).join(lines)


n = len(CASES)
w = sys.stdout.write
w('{ operator_goldens.inc - generated by src/operator_goldens.py\n'
  '  from CPython %d.%d.%d. Do not edit by hand.\n'
  '  OperatorCases[i] is an operation (see the generator) and\n'
  '  OperatorExpected[i] its CPython result (UTF-8). }\n\n' % sys.version_info[:3])
w('const\n  OperatorCaseCount = %d;\n' % n)
w('  OperatorCases: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(c) for c, _ in CASES))
w('\n  );\n')
w('  OperatorExpected: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(e) for _, e in CASES))
w('\n  );\n')
