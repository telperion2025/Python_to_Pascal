#!/usr/bin/env python3.12
"""Generate units/fpc/FunctUtils/functools_goldens.inc from CPython 3.12.

    python3.12 -I src/functools_goldens.py > units/fpc/FunctUtils/functools_goldens.inc

Every expected value is recorded from the functools module of the
interpreter running this script; the committed file comes from
CPython 3.12.13. Deterministic (fixed random seed).

Values are JSON (json.dumps, ASCII): null, booleans, ints, floats,
strings, lists, and dicts with str keys. A case is fields joined
with '`':
    r`op`ITEMS[`INIT]      reduce(operator.<op>, ITEMS[, INIT]); op is
                           add, sub, mul, concat or or_
    p`A1`K1`A2`K2`A3`K3    p = partial(echo, *A1, **K1); if A2 is not
                           '-', p = partial(p, *A2, **K2); then
                           [p.args, p.keywords, p(*A3, **K3)]
    l`MAX`TYPED`SCRIPT     c = lru_cache(maxsize=MAX, typed=TYPED)(echo)
                           run over SCRIPT, a JSON list of ["c", ARGS,
                           KW] (call), ["x"] (cache_clear) and ["i"]
                           (cache_info); expected [outputs, calls]
                           where calls lists the [args, kw] that
                           reached echo
    k`cmp`ITEMS            sorted(ITEMS, key=cmp_to_key(<cmp>))
    t`MASK`op`A`B          total_ordering on a class defining the
                           comparisons in MASK (bit 0 lt, 1 le, 2 gt,
                           3 ge); C.__<op>__(C(A), C(B)) -> T, F or N
                           (NotImplemented)
    s`TYPES`ARGS           singledispatch(default) with one impl
                           registered per type name in TYPES, called
                           with *ARGS
    w`WRAPPER`WRAPPED`ASSIGNED`UPDATED
                           update_wrapper on attribute dicts; ASSIGNED
                           and UPDATED null for the defaults; expected
                           the wrapper's attributes afterwards
echo(*args, **kw) returns [list(args), kw]. An exception gives
'E:<Exception>:<str(exc)>' (for the l outputs, that text as a JSON
string); for w a missing attribute on the wrapper gives just
'E:AttributeError', its message being the attribute model's.
"""

import functools
import json
import operator
import random
import sys

random.seed(20261217)

CASES = []


def dump(v):
    return json.dumps(v, separators=(',', ':'))


def err(e):
    return 'E:%s:%s' % (type(e).__name__, e)


def add(fields, exp):
    CASES.append(('`'.join(fields), exp))


def fits(v):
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
    if isinstance(v, (list, tuple)):
        return [norm(x) for x in v]
    if isinstance(v, dict):
        return {k: norm(x) for k, x in v.items()}
    return v


# ---- reduce ----

SMALL = [0, 1, -1, 2, 3, -4, 5, 7, -9]
FLTS = [0.5, -0.0, 1.25, 2.0, -3.5]
STRS = ['', 'a', 'bc', 'é']
LSTS = [[], [1], ['a', 2], [None]]
DCTS = [{}, {'a': 1}, {'b': 2, 'a': 3}]
RPOOL = {
    'num': SMALL + FLTS + [True, False],
    'str': STRS,
    'list': LSTS,
    'dict': DCTS,
    'mix': SMALL[:4] + STRS[:2] + LSTS[:2] + [None, 1.5, {}],
}
ROPS = ['add', 'sub', 'mul', 'concat', 'or_']


def ritems(kind, n):
    return [random.choice(RPOOL[kind]) for _ in range(n)]


for _ in range(900):
    op = random.choice(ROPS)
    kind = random.choice(list(RPOOL))
    items = ritems(kind, random.choice([0, 1, 1, 2, 3, 4, 6]))
    f = getattr(operator, op)
    if random.random() < 0.4:
        init = random.choice(RPOOL[random.choice(list(RPOOL))])
        try:
            exp = dump(norm(functools.reduce(f, items, init)))
        except (TypeError, ValueError) as e:
            exp = err(e)
        if exp.startswith('E:') or fits(json.loads(exp)):
            add(['r', op, dump(items), dump(init)], exp)
    else:
        try:
            exp = dump(norm(functools.reduce(f, items)))
        except (TypeError, ValueError) as e:
            exp = err(e)
        if exp.startswith('E:') or fits(json.loads(exp)):
            add(['r', op, dump(items)], exp)


# ---- partial ----

def echo(*args, **kw):
    return [list(args), kw]


APOOL = [0, 1, -2, 1.5, True, None, 'a', 'xy', [1], {'k': 1}]
KNAMES = ['a', 'b', 'c', 'key']


def rargs(n=3):
    return [random.choice(APOOL) for _ in range(random.randint(0, n))]


def rkw(n=3):
    kw = {}
    for _ in range(random.randint(0, n)):
        kw[random.choice(KNAMES)] = random.choice(APOOL)
    return kw


for _ in range(700):
    a1, k1 = rargs(), rkw()
    p = functools.partial(echo, *a1, **k1)
    if random.random() < 0.5:
        a2, k2 = rargs(), rkw()
        p = functools.partial(p, *a2, **k2)
        f2 = [dump(a2), dump(k2)]
    else:
        f2 = ['-', '-']
    a3, k3 = rargs(), rkw()
    res = [list(p.args), p.keywords, p(*a3, **k3)]
    add(['p', dump(a1), dump(k1)] + f2 + [dump(a3), dump(k3)], dump(norm(res)))


# ---- lru_cache ----

LPOOL = [0, 1, 2, -1, 3, 1.0, 2.0, 0.0, -0.0, 0.5, True, False, 'a', 'b',
         '', None, 1.5, [1], {}, [], 7]
HASHABLE = [v for v in LPOOL if not isinstance(v, (list, dict))]


def rlarg(unhashable):
    if unhashable and random.random() < 0.05:
        return random.choice([[1], {}, []])
    return random.choice(HASHABLE)


def run_script(maxsize, typed, script):
    calls = []

    def callee(*args, **kw):
        calls.append([list(args), kw])
        return [list(args), kw]

    c = functools.lru_cache(maxsize=maxsize, typed=typed)(callee)
    outs = []
    for step in script:
        if step[0] == 'c':
            try:
                outs.append(c(*step[1], **step[2]))
            except TypeError as e:
                outs.append(err(e))
        elif step[0] == 'x':
            c.cache_clear()
            outs.append(None)
        else:
            outs.append(list(c.cache_info()))
    return [outs, calls]


MAXES = [None, 0, -1, -5, 1, 2, 3, 4, 128]
for _ in range(600):
    maxsize = random.choice(MAXES)
    typed = random.random() < 0.3
    script = []
    for _ in range(random.randint(1, 14)):
        r = random.random()
        if r < 0.08:
            script.append(['x'])
        elif r < 0.2:
            script.append(['i'])
        else:
            nargs = random.choice([0, 1, 1, 1, 1, 2, 2, 3])
            args = [rlarg(True) for _ in range(nargs)]
            kw = {}
            if random.random() < 0.25:
                for _ in range(random.randint(1, 2)):
                    kw[random.choice(['a', 'b'])] = rlarg(True)
            script.append(['c', args, kw])
    script.append(['i'])
    add(['l', dump(maxsize), dump(typed), dump(script)],
        dump(norm(run_script(maxsize, typed, script))))


# ---- cmp_to_key ----

def sign(x):
    return (x > 0) - (x < 0)


CMPS = {
    'num': lambda a, b: sign(a - b),
    'rev': lambda a, b: sign(b - a),
    'mod3': lambda a, b: a % 3 - b % 3,
    'len': lambda a, b: len(a) - len(b),
    'first': lambda a, b: sign(a[0] - b[0]),
    'always0': lambda a, b: 0,
}
KPOOL = {
    'num': SMALL + FLTS + [True, False, 4, 4.0],
    'rev': SMALL + FLTS + [True, 6],
    'mod3': list(range(-10, 11)),
    'len': STRS + ['abc', 'xy', 'z', 'éé', 'qrs'],
    'first': [[1], [2, 'a'], [0.5], [1, 'b'], [-3], [2], [1.0, None]],
    'always0': SMALL + STRS,
}
for _ in range(500):
    name = random.choice(list(CMPS))
    items = [random.choice(KPOOL[name])
             for _ in range(random.choice([0, 1, 2, 3, 5, 8, 13, 20]))]
    add(['k', name, dump(items)],
        dump(sorted(items, key=functools.cmp_to_key(CMPS[name]))))


# ---- total_ordering ----

def okey(v):
    """The (deliberately coarse) order the defined comparisons use;
    equality stays value equality, so derived results show the
    formulas."""
    return v % 3 if isinstance(v, int) else len(v)


def mkop(pyop):
    def f(self, other):
        if isinstance(self.v, str) != isinstance(other.v, str):
            return NotImplemented
        return pyop(okey(self.v), okey(other.v))
    return f


OPNAMES = ['lt', 'le', 'gt', 'ge']


def make_class(mask):
    ns = {'__init__': lambda self, v: setattr(self, 'v', v),
          '__eq__': lambda self, other: self.v == other.v,
          '__hash__': None}
    for i, name in enumerate(OPNAMES):
        if mask >> i & 1:
            ns['__%s__' % name] = mkop(getattr(operator, name))
    return functools.total_ordering(type('C', (), ns))


TVALS = [0, 1, 2, 3, 4, 5, -1, -2, 'a', 'bb', '', 'cc', 'ddd']
for mask in range(16):
    if mask == 0:
        try:
            make_class(0)
        except ValueError as e:
            for op in OPNAMES:
                add(['t', '0', op, '1', '2'], err(e))
        continue
    cls = make_class(mask)
    for a in TVALS:
        for b in TVALS:
            if random.random() < 0.3:
                continue
            for op in OPNAMES:
                r = getattr(cls, '__%s__' % op)(cls(a), cls(b))
                exp = 'N' if r is NotImplemented else ('T' if r else 'F')
                add(['t', str(mask), op, dump(a), dump(b)], exp)


# ---- singledispatch ----

TYPES = {'object': object, 'NoneType': type(None), 'bool': bool,
         'int': int, 'float': float, 'str': str, 'list': list,
         'dict': dict}


def make_impl(tag):
    def impl(*args, **kw):
        return [tag, type(args[0]).__name__, len(args)]
    return impl


def default_impl(*args, **kw):
    return ['default', type(args[0]).__name__, len(args)]


default_impl.__name__ = 'fun'
SARGS = [None, True, False, 0, 7, 1.5, -0.0, '', 's', [], [1], {}, {'a': 1}]
for _ in range(500):
    types = random.sample(list(TYPES), random.randint(0, 5))
    sd = functools.singledispatch(default_impl)
    for t in types:
        sd.register(TYPES[t], make_impl(t))
    if random.random() < 0.04:
        args = []
    else:
        args = [random.choice(SARGS) for _ in range(random.randint(1, 3))]
    try:
        exp = dump(sd(*args))
    except TypeError as e:
        exp = err(e)
    add(['s', dump(types), dump(args)], exp)


# ---- update_wrapper ----

class Obj:
    """An object whose attributes are exactly the modelled dict."""

    def __init__(self, d):
        object.__setattr__(self, '_d', d)

    def __getattribute__(self, name):
        d = object.__getattribute__(self, '_d')
        if name in d:
            return d[name]
        raise AttributeError(name)

    def __setattr__(self, name, value):
        object.__getattribute__(self, '_d')[name] = value


def plain(v):
    if isinstance(v, Obj):
        return plain(object.__getattribute__(v, '_d'))
    if isinstance(v, dict):
        return {k: plain(x) for k, x in v.items()}
    if isinstance(v, list):
        return [plain(x) for x in v]
    return v


ATTRS = list(functools.WRAPPER_ASSIGNMENTS) + ['extra', 'x']
AVALS = ['mod', 'f', 'C.f', None, 'doc', 1, {}, {'a': 1}, [], [1, 2]]


def rattrs(with_dict):
    d = {}
    for name in random.sample(ATTRS, random.randint(0, len(ATTRS))):
        d[name] = random.choice(AVALS)
    if with_dict:
        r = random.random()
        if r < 0.9:
            d['__dict__'] = {k: random.choice(AVALS)
                             for k in random.sample(['p', 'q', 'r', 's'],
                                                    random.randint(0, 3))}
        else:
            d['__dict__'] = random.choice([1, None, True, 2.5])
    return d


for _ in range(500):
    wrapper = rattrs(random.random() < 0.93)
    wrapped = rattrs(random.random() < 0.8)
    if random.random() < 0.75:
        assigned = updated = None
    else:
        assigned = random.sample(ATTRS + ['__dict__'], random.randint(0, 4))
        updated = random.sample(['__dict__', 'extra', 'x'],
                                random.randint(0, 2))
    for d in (wrapper, wrapped):
        for name in (updated if updated is not None else ['__dict__']):
            if name in d and isinstance(d[name], (list, str)):
                d[name] = {}
    fields = ['w', dump(wrapper), dump(wrapped), dump(assigned),
              dump(updated)]
    w = Obj(json.loads(dump(wrapper)))
    wd = Obj(json.loads(dump(wrapped)))
    try:
        if assigned is None:
            functools.update_wrapper(w, wd)
        else:
            functools.update_wrapper(w, wd, assigned, updated)
        exp = dump(plain(w))
    except AttributeError as e:
        if e.args and e.args[0] in ('__dict__', 'extra', 'x') and \
                not str(e).startswith("'"):
            exp = 'E:AttributeError'
        else:
            exp = err(e)
    except TypeError as e:
        exp = err(e)
    add(fields, exp)


def lit(s, indent='    '):
    """Pascal literal; non-ASCII as #nnn UTF-8 byte constants."""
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
w('{ functools_goldens.inc - generated by src/functools_goldens.py\n'
  '  from CPython %d.%d.%d. Do not edit by hand.\n'
  '  FunctoolsCases[i] is an operation (see the generator) and\n'
  '  FunctoolsExpected[i] its CPython result. }\n\n' % sys.version_info[:3])
w('const\n  FunctoolsCaseCount = %d;\n' % n)
w('  FunctoolsCases: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(c) for c, _ in CASES))
w('\n  );\n')
w('  FunctoolsExpected: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(e) for _, e in CASES))
w('\n  );\n')
