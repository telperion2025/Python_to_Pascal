"""Generate CPython 3.12 goldens for TPyDeque of units/fpc/CollectionsX.

Each session makes two deques, d and e, of strings or of ints and runs
random methods and operators on them, and on iterators of d. A step is
the operation, and its golden the result (or the exception's name and
message), then the repr of d.

Writes units/fpc/CollectionsX/deque_goldens.inc.

Run: python3.12 -I src/deque_goldens.py
"""
import importlib.util
import os
import random
import sys
from collections import deque

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'units', 'fpc', 'CollectionsX',
                   'deque_goldens.inc')
spec = importlib.util.spec_from_file_location(
    'itertools_goldens', os.path.join(HERE, 'itertools_goldens.py'))
base = importlib.util.module_from_spec(spec)
spec.loader.exec_module(base)

STRS = ['a', 'b', 'c', "it's", 'q"', 'B', '', 'ab', 'a', 'z\n']
INTS = [0, 1, 2, 3, -1, 10, 2, 1, 1 << 40, -(1 << 63)]
SEP = '\x01'


def item(rng, kind):
    return rng.choice(STRS if kind == 's' else INTS)


def items(rng, kind, hi=5):
    return [item(rng, kind) for _ in range(rng.randint(0, hi))]


def enc(a):
    return SEP.join(str(x) for x in a)


def session(rng, steps):
    kind = rng.choice('si')
    d = e = it = None

    def new(name):
        a = items(rng, kind)
        m = rng.choice([None, None, None, 0, 1, 3, 5, 8, -1])
        return ([name + kind, 'N' if m is None else str(m)] + a,
                lambda: deque(a) if m is None else deque(a, m))

    def step(op, fn):
        try:
            r = fn()
            out = '' if r is None else repr(r)
        except StopIteration:
            out = 'StopIteration'
        except Exception as x:
            out = type(x).__name__ + ': ' + str(x)
        steps.append((enc(op), out + ' ' + repr(d)))

    # d and e exist from the start
    for name in 'de':
        a = items(rng, kind)
        obj = deque(a)
        if name == 'd':
            d = obj
        else:
            e = obj
        step([name + kind, 'N'] + a, lambda: None)
    for _ in range(rng.randint(5, 40)):
        r = rng.randrange(31)
        x = item(rng, kind)
        i = rng.randint(-7, 7)
        a = items(rng, kind)
        if r == 0:
            op, make = new('d')

            def fn():
                nonlocal d, it
                obj = make()
                d, it = obj, None
            step(op, fn)
        elif r == 1:
            op, make = new('e')

            def fn():
                nonlocal e
                e = make()
            step(op, fn)
        elif r in (2, 3):
            step(['append', x], lambda: d.append(x))
        elif r in (4, 5):
            step(['appendleft', x], lambda: d.appendleft(x))
        elif r == 6:
            step(['pop'], lambda: d.pop())
        elif r == 7:
            step(['popleft'], lambda: d.popleft())
        elif r == 8:
            step(['extend'] + a, lambda: d.extend(a))
        elif r == 9:
            step(['extendleft'] + a, lambda: d.extendleft(a))
        elif r == 10:
            step(['extend_e'], lambda: d.extend(e))
        elif r == 11:
            step(['extend_self'], lambda: d.extend(d))
        elif r in (12, 13):
            step(['rotate', i], lambda: d.rotate(i))
        elif r == 14:
            step(['reverse'], lambda: d.reverse())
        elif r == 15:
            step(['insert', i, x], lambda: d.insert(i, x))
        elif r == 16:
            step(['remove', x], lambda: d.remove(x))
        elif r == 17:
            step(['index', x], lambda: d.index(x))
        elif r == 18:
            j = rng.randint(-7, 7)
            step(['index3', x, i, j], lambda: d.index(x, i, j))
        elif r == 19:
            step(['count', x], lambda: d.count(x))
        elif r == 20:
            step(['in', x], lambda: x in d)
        elif r == 21:
            step(['get', i], lambda: d[i])
        elif r == 22:
            step(['set', i, x], lambda: d.__setitem__(i, x))
        elif r == 23:
            step(['del', i], lambda: d.__delitem__(i))
        elif r == 24:
            n = rng.randint(-1, 3)
            step(['mul', n], lambda: d * n)
        elif r == 25:
            n = rng.randint(-1, 3)

            def fn():
                nonlocal d
                if len(d) < 60:
                    d *= n
            step(['imul', n], fn)
        elif r == 26:
            step(['add'], lambda: d + e)
        elif r == 27:
            step(['compare'], lambda: [d == e, d != e, d < e, d <= e,
                                       d > e, d >= e])
        elif r == 28:
            def fn():
                nonlocal it
                it = iter(d) if i > 0 else reversed(d)
            step(['iter' if i > 0 else 'reversed'], fn)
        elif it is not None:
            step(['next'], lambda: next(it))
        else:
            step(['copy'] if i else ['clear'],
                 lambda: d.copy() if i else d.clear())


def main():
    rng = random.Random(20261223)
    steps = []
    while len(steps) < 4000:
        session(rng, steps)
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/deque_goldens.py from CPython %s. Do '
                'not edit. }\n\n' % sys.version.split()[0])
        n = len(steps)
        f.write('const\n  DequeGoldenCount = %d;\n' % n)
        for name, idx in (('DequeGoldenOps', 0), ('DequeGoldenExpected', 1)):
            f.write('  %s: array[0..%d] of string = (\n' % (name, n - 1))
            f.write(',\n'.join('    ' + base.lit(c[idx]) for c in steps)
                    + ');\n')
    print(n, 'steps', sum('Error: ' in c[1] for c in steps), 'errors')


if __name__ == '__main__':
    main()
