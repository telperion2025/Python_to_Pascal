"""Generate CPython 3.12 goldens for TIterTools of units/fpc/IterUtils.

Every function of itertools runs over iterators of strings that log each
next() they get, so the goldens hold when an iterator reads its input,
not only what it yields. A case is an operation and a number of next()
calls (or, for tee and groupby, a script of them); its trace is made of

    a<x   iterator a was asked and gave x      a<!  it was at its end
    >x    the itertools object yielded x       >!   StopIteration
    ERR   the message of the exception its making raised

Writes units/fpc/IterUtils/iterators_goldens.inc.

Run: python3.12 -I src/iterators_goldens.py
"""
import importlib.util
import itertools as it
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'units', 'fpc', 'IterUtils',
                   'iterators_goldens.inc')
spec = importlib.util.spec_from_file_location(
    'itertools_goldens', os.path.join(HERE, 'itertools_goldens.py'))
base = importlib.util.module_from_spec(spec)
spec.loader.exec_module(base)

POOL = ['a', 'b', 'c', 'aa', 'ab', 'ba', 'bb', '', 'abc', 'b', 'a']
PREDS = {'long': lambda s: len(s) > 1, 'hasa': lambda s: 'a' in s}
KEYS = {'len': len, 'first': lambda s: s[:1]}
SEP = '\x01'
NONE = 'N'


class Source:
    def __init__(self, name, items, log):
        self.name, self.items, self.log = name, iter(items), log

    def __iter__(self):
        return self

    def __next__(self):
        try:
            v = next(self.items)
        except StopIteration:
            self.log.append(self.name + '<!')
            raise
        self.log.append(self.name + '<' + show(v))
        return v


def show(v):
    if isinstance(v, tuple):
        return '(' + ','.join(show(x) for x in v) + ')'
    if isinstance(v, bool):
        return '1' if v else '0'
    if isinstance(v, Source):
        return v.name
    return str(v)


def pull(iterator, log):
    try:
        log.append('>' + show(next(iterator)))
        return True
    except StopIteration:
        log.append('>!')
        return False


def strs(rng, lo=0, hi=6):
    return [rng.choice(POOL) for _ in range(rng.randint(lo, hi))]


def index(rng, lo, hi):
    return None if rng.random() < 0.25 else rng.randint(lo, hi)


def num(n):
    return NONE if n is None else str(n)


def gen_case(rng, log):
    """the operation's fields and a function that runs it"""
    a = strs(rng)
    src = Source('a', a, log)
    enc = ','.join(a)
    calls = rng.randint(0, 14)

    def run(make):
        def go():
            obj = make()
            for _ in range(calls):
                pull(obj, log)
        return go

    def many(lo, hi, size):
        ls = [strs(rng, 0, size) for _ in range(rng.randint(lo, hi))]
        return (';'.join(str(len(l)) + ':' + ','.join(l) for l in ls),
                [Source(chr(97 + i), l, log) for i, l in enumerate(ls)])

    r = rng.randrange(20)
    c = str(calls)
    # an empty list and [''] both read as ''; the length tells them apart
    enc = str(len(a)) + ':' + enc
    if r == 0:
        return ['cycle', c, enc], run(lambda: it.cycle(src))
    if r == 1:
        x, n = rng.choice(POOL), index(rng, -1, 5)
        return (['repeat', c, x, num(n)],
                run(lambda: it.repeat(x) if n is None else it.repeat(x, n)))
    if r == 2:
        return (['accumulate', c, enc],
                run(lambda: it.accumulate(src, lambda x, y: x + '+' + y)))
    if r == 3:
        x = rng.choice(POOL)
        return (['accumulate_initial', c, enc, x],
                run(lambda: it.accumulate(src, lambda x, y: x + '+' + y,
                                          initial=x)))
    if r in (4, 5):
        e, ls = many(0, 4, 3)
        if r == 4:
            return ['chain', c, e], run(lambda: it.chain(*ls))
        return (['chain_from', c, e],
                run(lambda: it.chain.from_iterable(Source('S', ls, log))))
    if r in (6, 7, 8):
        k = rng.randint(-1, 4)
        name = ['combinations', 'combinations_wr', 'permutations'][r - 6]
        fn = [it.combinations, it.combinations_with_replacement,
              it.permutations][r - 6]
        if r == 8 and rng.random() < 0.3:
            k = None
        a[4:] = []
        enc = str(len(a)) + ':' + ','.join(a)
        src.items = iter(a)
        return [name, c, enc, num(k)], run(lambda: fn(src, k))
    if r == 9:
        e, ls = many(0, 3, 3)
        k = rng.choice([1, 1, 1, 2, 0, -1])
        return (['product', c, e, str(k)],
                run(lambda: it.product(*ls, repeat=k)))
    if r == 10:
        sel = [rng.random() < 0.6 for _ in range(rng.randint(0, 7))]
        return (['compress', c, enc, ''.join(map(show, sel))],
                run(lambda: it.compress(src, Source('s', sel, log))))
    if r in (11, 12, 13):
        p = rng.choice(list(PREDS))
        name = ['dropwhile', 'takewhile', 'filterfalse'][r - 11]
        return ([name, c, enc, p],
                run(lambda: getattr(it, name)(PREDS[p], src)))
    if r == 14:
        if rng.random() < 0.3:
            stop = index(rng, -2, 7)
            return (['islice', c, enc, num(stop)],
                    run(lambda: it.islice(src, stop)))
        x = index(rng, -1, 4), index(rng, -2, 8), index(rng, -1, 3)
        return (['islice3', c, enc] + [num(v) for v in x],
                run(lambda: it.islice(src, *x)))
    if r == 15:
        return ['pairwise', c, enc], run(lambda: it.pairwise(src))
    if r == 16:
        n = rng.randint(-1, 4)
        return ['batched', c, enc, str(n)], run(lambda: it.batched(src, n))
    if r == 17:
        e, ls = many(0, 4, 4)
        x = rng.choice(['-', 'zz'])
        return (['zip_longest', c, e, x],
                run(lambda: it.zip_longest(*ls, fillvalue=x)))
    if r == 18:
        n = rng.randint(-1, 3)
        script = ''.join(str(rng.randrange(n)) for _ in range(calls * 2)) \
            if n > 0 else ''

        def tee():
            ts = it.tee(src, n)
            for ch in script:
                pull(ts[int(ch)], log)
        return ['tee', script, enc, str(n)], tee
    key = rng.choice(list(KEYS))
    script = ''.join(rng.choice('gggiiiiip') for _ in range(calls * 2))

    def groupby():
        gb = it.groupby(src, KEYS[key])
        group = prev = None
        for ch in script:
            if ch == 'g':
                try:
                    k, g = next(gb)
                    log.append('>' + str(k) + ':')
                    prev, group = group, g
                except StopIteration:
                    log.append('>!')
            else:
                g = group if ch == 'i' else prev
                if g is not None:
                    pull(g, log)
    return ['groupby_' + key, script, enc], groupby


def main():
    rng = random.Random(20261223)
    cases = []
    for _ in range(3000):
        log = []
        op, run = gen_case(rng, log)
        try:
            run()
        except (ValueError, TypeError) as e:
            log.append('ERR ' + str(e))
        cases.append((SEP.join(op), ' '.join(log)))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/iterators_goldens.py from CPython %s '
                'itertools. Do not edit.\n  The format of the operations '
                'and traces is described there. }\n\n'
                % sys.version.split()[0])
        n = len(cases)
        f.write('const\n  IterGoldenCount = %d;\n' % n)
        for name, idx in (('IterGoldenOps', 0), ('IterGoldenExpected', 1)):
            f.write('  %s: array[0..%d] of string = (\n' % (name, n - 1))
            f.write(',\n'.join('    ' + base.lit(c[idx]) for c in cases)
                    + ');\n')
    print(n, 'cases', sum('ERR ' in c[1] for c in cases), 'errors')


if __name__ == '__main__':
    main()
