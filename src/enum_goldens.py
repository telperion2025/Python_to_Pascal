"""Generate CPython 3.12 enum goldens for units/fpc/Enum.

Each case defines an Enum / IntEnum / StrEnum / Flag / IntFlag with the
functional API from a random member list (explicit values, aliases,
auto()), then runs random lookups: by name, by value (valid, alias,
invalid, flag composites and out-of-range values), str()/repr(),
member listing, flag | and iteration and `in`. Records results or the
exception class and message. Writes units/fpc/Enum/enum_goldens.inc.

A second set, enum_steps.inc, goes through the rest of the module: the
data types int, str and float, the four boundaries of flags, big and
negative numbers, every operator, format(), verify(), unique(), _order_,
global_enum() and values that auto() cannot compare. Each case is a JSON
text that the test program reads.

Run: python3.12 src/enum_goldens.py
"""
import enum
import json
import os
import random
import sys
import warnings

from pascal_literals import pas

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'Enum', 'enum_goldens.inc')

KINDS = {'Enum': enum.Enum, 'IntEnum': enum.IntEnum, 'StrEnum': enum.StrEnum,
         'Flag': enum.Flag, 'IntFlag': enum.IntFlag}
NAMES = ['RED', 'GREEN', 'BLUE', 'A', 'B', 'C', 'X_Y', 'Zed']


def gen_def(rng, kind):
    # A plain Enum case is either all-str (no auto) or int/auto: auto()
    # after mixed int/str values depends on how list.sort() leaves a
    # partially sorted list when a comparison fails, which is not ported.
    strmode = kind == 'Enum' and rng.random() < 0.4
    defs = []
    for n in rng.sample(NAMES, rng.randint(1, 6)):
        r = rng.random()
        if strmode:
            defs.append((n, 's', rng.choice(['red', 'x', 'Blue', 'red'])))
        elif r < 0.3:
            defs.append((n, 'auto', None))
        elif kind == 'StrEnum':
            defs.append((n, 's', rng.choice(['red', 'x', 'Blue', 'a b', 'red'])))
        elif kind in ('Flag', 'IntFlag'):
            defs.append((n, 'i', rng.choice([1, 2, 4, 8, 3, 6, 0, 1, 16])))
        else:
            defs.append((n, 'i', rng.choice([1, 2, 3, 1, 5, 0, -1, 10])))
    return defs


def build(kind, defs):
    items = []
    for n, t, v in defs:
        items.append((n, enum.auto() if t == 'auto' else v))
    return KINDS[kind]('E', items)


def show(E, m):
    return '%s|%s|%s' % (str(m.name), str(m), repr(m))


def lit(s):
    b = s.encode('utf-8')
    if not b:
        return "''"
    parts = []
    for i in range(0, len(b), 200):
        chunk = b[i:i + 200]
        out, inq = [], False
        for ch in chunk:
            if 32 <= ch < 127:
                if not inq:
                    out.append("'")
                    inq = True
                out.append("''" if ch == 39 else chr(ch))
            else:
                if inq:
                    out.append("'")
                    inq = False
                out.append('#%d' % ch)
        if inq:
            out.append("'")
        parts.append(''.join(out))
    return ' +\n    '.join(parts)


def run_ops(rng, kind, E, defs):
    ops, res = [], []
    names = [d[0] for d in defs] + ['nope']
    flag = kind in ('Flag', 'IntFlag')
    for _ in range(rng.randint(3, 12)):
        r = rng.random()
        try:
            if r < 0.25:
                n = rng.choice(names)
                ops.append('N\x01' + n)
                res.append(show(E, E[n]))
            elif r < 0.55:
                if kind == 'StrEnum' or (kind == 'Enum' and rng.random() < 0.4):
                    v = rng.choice(['red', 'x', 'Blue', 'nope', 'a b'])
                    ops.append('Vs\x01' + v)
                else:
                    v = rng.choice([0, 1, 2, 3, 4, 5, 7, 8, 12, 31, 64, -1, 10])
                    ops.append('Vi\x01' + str(v))
                res.append(show(E, E(v)))
            elif r < 0.65:
                ops.append('L')
                res.append(','.join(str(m.name) for m in E) + ';' +
                           ','.join(E.__members__))
            elif flag and r < 0.85:
                a, b = rng.choice(names[:-1]), rng.choice(names[:-1])
                ops.append('O\x01%s\x01%s' % (a, b))
                c = E[a] | E[b]
                res.append(show(E, c) + ';' + ','.join(str(getattr(m, 'name', m)) for m in c) +
                           ';' + str(E[a] in c) + ';' + str(c in E[a]))
            elif flag:
                v = rng.choice([0, 1, 3, 5, 6, 7, 15])
                ops.append('P\x01' + str(v))
                m = E(v)
                res.append(show(E, m) + ';' + ','.join(str(getattr(x, 'name', x)) for x in m))
            else:
                ops.append('L')
                res.append(','.join(str(m.name) for m in E) + ';' +
                           ','.join(E.__members__))
        except (ValueError, KeyError, TypeError) as e:
            res.append('%s: %s' % (type(e).__name__, e))
        except AttributeError:
            # CPython 3.12 enum crashes internally on some flags whose
            # members are all multi-bit; such cases are left out.
            return ops, None
    return ops, res


STEPS = os.path.join(os.path.dirname(OUT), 'enum_steps.inc')
DATA_TYPES = {'': None, 'int': int, 'str': str, 'float': float}
BIG = 2 ** 70


def step_value(rng, kind, dtype, bad):
    if bad and rng.random() < 0.3:
        return rng.choice([None, 'x', [1], 'inf', float('inf'), 2.5])
    if kind == 'StrEnum':
        return rng.choice(['a', 'b', 'Ä b', "it's", ''])
    if kind in ('Flag', 'IntFlag'):
        r = rng.random()
        if r < 0.08:
            return rng.choice([-1, -4, 0, True, BIG, BIG | 3])
        if r < 0.12 and dtype == 'int':
            return rng.choice(['4', ' 0_8 ', 2.7])
        return rng.choice([1, 2, 4, 8, 16, 32, 3, 6, 12, 7, 64])
    if kind == 'IntEnum' or dtype == 'int':
        return rng.choice([1, 2, 3, 5, 9, -2, 0, True, '7', ' -1_0 ', 2.9,
                           -2.9, 1e20, BIG, -BIG, '+3'])
    if dtype == 'float':
        return rng.choice([1, 2.5, -0.0, '1.5', ' 1_0.2_5e-1 ', '.5', '7.',
                           '1e400', '-Infinity', True, BIG, 10 ** 400, '1__0',
                           'e5', '_1', '1e', '.'])
    if dtype == 'str':
        return rng.choice([1, 2.5, None, [1, 'a'], {'k': None}, 'q', True])
    return rng.choice([1, 2, 3, 1.0, 2.5, True, False, 'a', 'b', None, [1], [2],
                       [1, 'x'], [], {'a': 1}, {}, BIG, 2 ** 53 + 1,
                       float(2 ** 53), -7])


def step_defs(rng, kind, dtype):
    names = ['A', 'B', 'C', 'D', 'RED', 'Zed', 'x_1', 'Ünï']
    rng.shuffle(names)
    bad = rng.random() < 0.08
    if not bad and rng.random() < 0.06:
        # one of these at most, as only the first error is seen
        names.insert(rng.randint(0, 2), rng.choice(
            ['__dunder__', '_sunder_', '_E__private', '_one', 'mro', '',
             '___', '__x', 'x__', '__a___']))
    defs = []
    for n in names[:rng.randint(1, 7)]:
        # Python finds all automatic values before it converts the others,
        # so a bad value would show another error first
        if rng.random() < 0.3 and not (
                bad and (dtype or kind in ('IntEnum', 'IntFlag'))):
            defs.append([n])
        else:
            defs.append([n, step_value(rng, kind, dtype, bad)])
    if not bad and not dtype and defs[0][0] not in ('', 'mro') and \
            rng.random() < 0.03:
        defs.append([defs[0][0], 1])
    return defs


def step_operand(rng, names, flag):
    if flag and rng.random() < 0.3:
        return rng.choice([0, 1, 3, 5, 7, -1, -2, 15, 9, BIG])
    return rng.choice(names)


def step_ops(rng, kind, names, defs):
    flag = kind in ('Flag', 'IntFlag')
    plain = [d[1] for d in defs if len(d) > 1]
    alike = len(set(map(type, plain))) < 2 and (
        not plain or type(plain[0]) in (int, str))
    ops = [['list']]
    for _ in range(rng.randint(4, 12)):
        r = rng.random()
        op = lambda: step_operand(rng, names, flag)
        if r < 0.2:
            ops.append([rng.choice(['V', 'V', 'in']), rng.choice(
                plain + [0, 1, 3, 4, 5, 6, 9, 17, -1, -2, -5, -130, 1.0, 2.0, 2.5,
                         'a', 'x', None, [1], True, BIG, BIG + 5, -BIG])])
        elif r < 0.5:
            ops.append([rng.choice('|&^'), op(), op()])
        elif r < 0.6:
            ops.append([rng.choice('|&^') + 'v', op(),
                        rng.choice([0, 1, 2, 5, 40, -3, BIG, 'x', 2.0, None, True])])
        elif r < 0.7:
            ops.append([rng.choice(['~', '~~']), op()])
        elif r < 0.8:
            ops.append([rng.choice(['len', 'bool', 'it']), op()])
        elif r < 0.85:
            ops.append(['on', op(), op()])
        elif r < 0.9:
            ops.append(['fmt', op(), rng.choice(
                ['', '>12', '05', 'x', '*^9', 's', 'd', '.2', 'q', '+', ',', '.1f'])])
        elif r < 0.95:
            if alike:
                ops.append(['verify', rng.sample(
                    ['CONTINUOUS', 'NAMED_FLAGS', 'UNIQUE'], rng.randint(1, 3))])
            ops.append(['unique'])
        elif r < 0.97:
            ops.append(['order', rng.choice([' ', ', ']).join(
                names if rng.random() < 0.7 else rng.sample(names, len(names)))])
        else:
            ops.append(['global', rng.choice(['mod', 'pack.sub.mod']),
                        rng.random() < 0.5])
    return ops


def step_member(E, x):
    return E[x] if isinstance(x, str) else E(x)


def step_show(E, m):
    if isinstance(m, E):
        return show(E, m)
    return 'plain ' + repr(m)


def run_step(E, op):
    k, a = op[0], op[1:]
    if k == 'list':
        return ';'.join(show(E, m) for m in E.__members__.values()) + '/' + \
            ','.join(m.name for m in E) + '/' + str(len(E))
    if k == 'V':
        return step_show(E, E(a[0]))
    if k == 'in':
        # CPython 3.12 warns of nothing here, and takes any value
        return str(a[0] in E)
    if k[0] in '|&^':
        x = step_member(E, a[0])
        y = a[1] if len(k) == 2 else step_member(E, a[1])
        return step_show(E, x | y if k[0] == '|' else x & y if k[0] == '&' else x ^ y)
    if k in ('~', '~~'):
        m = ~step_member(E, a[0])
        return step_show(E, m if k == '~' else ~m)
    if k == 'unique':
        return repr(enum.unique(E))
    if k == 'verify':
        return repr(enum.verify(*[enum.EnumCheck[c] for c in a[0]])(E))
    if k == 'order':
        # only the check that EnumType.__new__ makes with _order_
        body = type(E).__prepare__('E', E.__bases__)
        body['_order_'] = a[0]
        for n, m in E.__members__.items():
            body[n] = m.value
        type(E)('E', E.__bases__, body)
        return 'fine'
    if k == 'global':
        E.__module__ = a[0]
        sys.modules.setdefault(a[0], type(sys)(a[0]))
        enum.global_enum(E, a[1])
        return 'fine'
    m = step_member(E, a[0])
    if k == 'len':
        return str(len(m))
    if k == 'bool':
        return str(bool(m))
    if k == 'it':
        return ','.join('None' if x is None else str(x.name) for x in iter(m))
    if k == 'on':
        return str(m in step_member(E, a[1]))
    if k == 'fmt':
        return format(m, a[1])
    raise RuntimeError(k)


def step_wanted(E, kind, dtype, op):
    """Leave out what a member does as a str, and steps with operands that
    are no members, but plain ints or errors, and _order_ of flags whose
    values are no numbers."""
    k = op[0]
    if (kind == 'StrEnum' or dtype == 'str') and k in ('it', 'on', 'len'):
        return False
    if k == 'verify' and len({type(m.value) for m in E}) > 1:
        # the order of a set decides which two values are compared first
        return False
    if k == 'order' and 'Flag' in kind and not all(
            isinstance(m.value, int) for m in E.__members__.values()):
        return False
    if k[0] in '|&^~' or k in ('on', 'it', 'len', 'bool', 'fmt'):
        for x in op[1:3 if len(k) == 1 or k == 'on' else 2]:
            try:
                m = step_member(E, x)
                if k == '~~':
                    m = ~m
            except Exception:
                continue
            if not isinstance(m, E):
                return False
    if k == 'verify' and 'Flag' not in kind and any(
            isinstance(m.value, int) and abs(m.value) > 5000 for m in E):
        # Python counts through all numbers between the members
        return False
    return True


def steps():
    rng = random.Random(20261227)
    cases, errors = [], 0
    while len(cases) < 1500:
        kind = rng.choice(['Enum', 'IntEnum', 'StrEnum', 'Flag', 'Flag', 'IntFlag',
                           'IntFlag'])
        dtype = ''
        if kind == 'Enum':
            dtype = rng.choice(['', '', 'int', 'str', 'float'])
        elif kind == 'Flag':
            dtype = rng.choice(['', 'int'])
        bound = rng.choice(['', '', 'STRICT', 'CONFORM', 'EJECT', 'KEEP']) \
            if kind in ('Flag', 'IntFlag') else ''
        defs = step_defs(rng, kind, dtype)
        start = None
        if rng.random() < 0.08:
            defs, start = rng.choice(['A B C', 'A,B , C', ' x\ty\nz ', 'Q']), \
                rng.choice([1, 5, 0, -3])
        head = [kind, dtype, bound, defs, start]
        kw = {'type': DATA_TYPES[dtype]}
        if bound:
            kw['boundary'] = enum.FlagBoundary[bound]
        try:
            if start is None:
                items = [(d[0], d[1] if len(d) > 1 else enum.auto()) for d in defs]
                E = KINDS[kind]('E', items, **kw)
            else:
                E = KINDS[kind]('E', defs, start=start, **kw)
        except Exception as e:
            # an attribute of a Python class, not a member
            if 'has no attribute' in str(e) or errors > 150:
                continue
            errors += 1
            cases.append(head + [[], ['%s: %s' % (type(e).__name__, e)]])
            continue
        if not E.__members__:
            continue
        names = list(E.__members__)
        done, res = [], []
        for op in step_ops(rng, kind, names, defs if start is None else []):
            if not step_wanted(E, kind, dtype, op):
                continue
            try:
                r = run_step(E, op)
            except Exception as e:
                r = '%s: %s' % (type(e).__name__, e)
            done.append(op)
            res.append(r)
        cases.append(head + [done, res])
    with open(STEPS, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/enum_goldens.py from CPython %s enum. '
                'Do not edit.\n  Each text is a JSON list: kind, data type, '
                'boundary, members,\n  start, steps, results. }\n\n'
                % sys.version.split()[0])
        f.write('const\n  EnSteps: array[0..%d] of string = (\n' % (len(cases) - 1))
        f.write(',\n'.join('    ' + pas(json.dumps(c, separators=(',', ':')))
                           for c in cases) + ');\n')
    print(len(cases), 'step cases,', errors, 'definition errors,',
          sum(len(c[5]) for c in cases), 'steps')


def main():
    warnings.simplefilter('ignore')
    rng = random.Random(20261220)
    cases = []
    while len(cases) < 1500:
        kind = rng.choice(list(KINDS))
        defs = gen_def(rng, kind)
        try:
            E = build(kind, defs)
        except (ValueError, TypeError) as e:
            cases.append((kind, defs, [], ['DEF %s: %s' % (type(e).__name__, e)]))
            continue
        ops, res = run_ops(rng, kind, E, defs)
        if res is None:
            continue
        cases.append((kind, defs, ops, res))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/enum_goldens.py from CPython %s enum. '
                'Do not edit.\n  Defs: name #1 kind(i/s/auto) #1 value, '
                'joined by #2. Ops/results joined by #2. }\n\n'
                % sys.version.split()[0])
        n = len(cases)
        f.write('const\n  EnGoldenCount = %d;\n' % n)
        rows = [(k, '\x02'.join('%s\x01%s\x01%s' % (a, t, '' if v is None else v)
                                for a, t, v in d),
                 '\x02'.join(o), '\x02'.join(r)) for k, d, o, r in cases]
        for name, idx in (('EnGoldenKinds', 0), ('EnGoldenDefs', 1),
                          ('EnGoldenOps', 2), ('EnGoldenExpected', 3)):
            f.write('  %s: array[0..%d] of string = (\n' % (name, n - 1))
            f.write(',\n'.join('    ' + lit(c[idx]) for c in rows) + ');\n')
    print(n, 'cases', sum(1 for c in cases if c[3] and c[3][0].startswith('DEF')), 'def errors')


if __name__ == '__main__':
    main()
    steps()
