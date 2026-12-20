"""Generate CPython 3.12 enum goldens for units/fpc/Enum.

Each case defines an Enum / IntEnum / StrEnum / Flag / IntFlag with the
functional API from a random member list (explicit values, aliases,
auto()), then runs random lookups: by name, by value (valid, alias,
invalid, flag composites and out-of-range values), str()/repr(),
member listing, flag | and iteration and `in`. Records results or the
exception class and message. Writes units/fpc/Enum/enum_goldens.inc.

Run: python3.12 -I src/enum_goldens.py
"""
import enum
import os
import random
import sys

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


def main():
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
