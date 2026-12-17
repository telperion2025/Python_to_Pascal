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
    if isinstance(v, bool) or v is None:
        return True
    if isinstance(v, int):
        return -(2 ** 63) <= v < 2 ** 63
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
            continue  # str % formatting is a documented gap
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
