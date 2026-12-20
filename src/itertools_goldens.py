"""Generate CPython 3.12 itertools goldens for units/fpc/IterUtils.

Random float lists (drawn from a pool with -0.0, fractions and a large
value so that float accumulation order shows) are run through every
function IterUtils ports, with the infinite iterators cut by islice.
Floats are passed to Pascal as IEEE-754 bit patterns (16 hex digits)
and results are compared as Python reprs. Errors are recorded as
'ERR <message>'. Writes units/fpc/IterUtils/itertools_goldens.inc.

Run: python3.12 -I src/itertools_goldens.py
"""
import itertools as it
import math
import operator
import os
import random
import struct
import sys

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'IterUtils', 'itertools_goldens.inc')

POOL = [0.0, -0.0, 1.0, 2.0, -1.0, 0.5, 0.1, 0.2, 3.0, 1e16, -2.5, 7.0,
        0.3, 2.0, 1.0]
PREDS = {'pos': lambda x: x > 0, 'lt2': lambda x: x < 2,
         'int': lambda x: x == int(x)}
FUNCS = {'add': operator.add, 'mul': operator.mul, 'sub': operator.sub,
         'max': max, 'min': min}
KEYS = {'floor': lambda x: float(math.floor(x)), 'abs': abs,
        'half': lambda x: x // 2}


def hx(x):
    return '%016x' % struct.unpack('<Q', struct.pack('<d', x))[0]


def enc_list(a):
    return ','.join(hx(x) for x in a)


def show(a):
    return ','.join(repr(float(x)) for x in a)


def show2(rows):
    return '|'.join(show(r) for r in rows)


def rlist(rng, lo=0, hi=6):
    return [rng.choice(POOL) for _ in range(rng.randint(lo, hi))]


def gen_case(rng):
    r = rng.randrange(22)
    a = rlist(rng)
    if r == 0:
        s, st, n = rng.choice(POOL), rng.choice(POOL), rng.randint(0, 12)
        return (['count', hx(s), hx(st), str(n)],
                lambda: show(it.islice(it.count(s, st), n)))
    if r == 1:
        n = rng.randint(0, 12)
        return (['cycle', enc_list(a), str(n)],
                lambda: show(it.islice(it.cycle(a), n)))
    if r == 2:
        x, n = rng.choice(POOL), rng.randint(-1, 5)
        return (['repeat', hx(x), str(n)], lambda: show(it.repeat(x, n)))
    if r == 3:
        return (['acc', enc_list(a)], lambda: show(it.accumulate(a)))
    if r == 4:
        x = rng.choice(POOL)
        return (['acci', enc_list(a), hx(x)],
                lambda: show(it.accumulate(a, initial=x)))
    if r == 5:
        f = rng.choice(list(FUNCS))
        if rng.random() < 0.5:
            return (['accf', enc_list(a), f],
                    lambda: show(it.accumulate(a, FUNCS[f])))
        x = rng.choice(POOL)
        return (['accfi', enc_list(a), f, hx(x)],
                lambda: show(it.accumulate(a, FUNCS[f], initial=x)))
    if r == 6:
        ls = [rlist(rng, 0, 3) for _ in range(rng.randint(0, 4))]
        return (['chain', ';'.join(enc_list(l) for l in ls)],
                lambda: show(it.chain(*ls)))
    if r in (7, 8, 9):
        k = rng.randint(-1, 5)
        name = ['comb', 'cwr', 'perm'][r - 7]
        fn = [it.combinations, it.combinations_with_replacement,
              it.permutations][r - 7]
        return ([name, enc_list(a[:5]), str(k)],
                lambda: show2(fn(a[:5], k)))
    if r == 10:
        return (['permall', enc_list(a[:5])],
                lambda: show2(it.permutations(a[:5])))
    if r == 11:
        ls = [rlist(rng, 0, 3) for _ in range(rng.randint(0, 3))]
        return (['product', ';'.join(enc_list(l) for l in ls)],
                lambda: show2(it.product(*ls)))
    if r == 12:
        sel = rlist(rng)
        return (['compress', enc_list(a), enc_list(sel)],
                lambda: show(it.compress(a, sel)))
    if r in (13, 14, 15):
        p = rng.choice(list(PREDS))
        name = ['dropwhile', 'takewhile', 'filterfalse'][r - 13]
        fn = [it.dropwhile, it.takewhile, it.filterfalse][r - 13]
        return ([name, enc_list(a), p], lambda: show(fn(PREDS[p], a)))
    if r == 16:
        k = rng.choice(['none'] + list(KEYS))
        key = None if k == 'none' else KEYS[k]
        return (['groupby', enc_list(a), k],
                lambda: '|'.join(repr(float(gk)) + ':' + show(g)
                                 for gk, g in it.groupby(a, key)))
    if r == 17:
        if rng.random() < 0.4:
            stop = rng.randint(-1, 8)
            return (['islice', enc_list(a), str(stop)],
                    lambda: show(it.islice(a, stop)))
        start, stop, step = (rng.randint(-1, 4), rng.randint(-1, 8),
                             rng.randint(-1, 3))
        return (['isliceR', enc_list(a), str(start), str(stop), str(step)],
                lambda: show(it.islice(a, start, stop, step)))
    if r == 18:
        f = rng.choice(list(FUNCS))
        pairs = [rlist(rng, 2, 2) for _ in range(rng.randint(0, 4))]
        return (['starmap', ';'.join(enc_list(p) for p in pairs), f],
                lambda: show(it.starmap(FUNCS[f], pairs)))
    if r == 19:
        n = rng.randint(-1, 3)
        return (['tee', enc_list(a), str(n)],
                lambda: show2(list(t) for t in it.tee(a, n)))
    if r == 20:
        ls = [rlist(rng, 0, 4) for _ in range(rng.randint(0, 3))]
        x = rng.choice(POOL)
        return (['ziplong', ';'.join(enc_list(l) for l in ls), hx(x)],
                lambda: show2(it.zip_longest(*ls, fillvalue=x)))
    if rng.random() < 0.3:
        return (['pairwise', enc_list(a)],
                lambda: show2(it.pairwise(a)))
    n = rng.randint(-1, 4)
    return (['batched', enc_list(a), str(n)],
            lambda: show2(it.batched(a, n)))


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


def main():
    rng = random.Random(20261220)
    cases = []
    for _ in range(3000):
        op, thunk = gen_case(rng)
        try:
            res = thunk()
        except (ValueError, TypeError) as e:
            res = 'ERR ' + str(e)
        cases.append(('\x01'.join(op), res))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/itertools_goldens.py from CPython %s '
                'itertools. Do not edit.\n  Ops: name #1 args; lists are '
                'comma-joined IEEE-754 hex, several lists joined by ;.\n'
                '  Expected: float reprs joined by , rows by |. }\n\n'
                % sys.version.split()[0])
        n = len(cases)
        f.write('const\n  ItGoldenCount = %d;\n' % n)
        for name, idx in (('ItGoldenOps', 0), ('ItGoldenExpected', 1)):
            f.write('  %s: array[0..%d] of string = (\n' % (name, n - 1))
            f.write(',\n'.join('    ' + lit(c[idx]) for c in cases) + ');\n')
    print(n, 'cases', sum(c[1].startswith('ERR') for c in cases), 'errors')


if __name__ == '__main__':
    main()
