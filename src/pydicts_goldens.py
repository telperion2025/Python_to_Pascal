"""Generate CPython 3.12 goldens for units/fpc/PyDicts.

Each session makes two collections, d and e, with keys of type str or
int and runs random methods and operators on them, and on iterators of
d. A step is the operation, and its golden the result (or the
exception's name and message), then the repr of d.

Writes units/fpc/PyDicts/pydicts_goldens.inc.

Run: python3.12 -I src/pydicts_goldens.py
"""
import importlib.util
import os
import random
import sys
from collections import (ChainMap, Counter, OrderedDict, UserDict, UserList,
                         defaultdict)

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'units', 'fpc', 'PyDicts',
                   'pydicts_goldens.inc')
spec = importlib.util.spec_from_file_location(
    'itertools_goldens', os.path.join(HERE, 'itertools_goldens.py'))
base = importlib.util.module_from_spec(spec)
spec.loader.exec_module(base)

STRS = ['a', 'b', 'c', "it's", 'q"', 'B', '', 'ab', 'z\n', 'd', 'e', 'f']
SEP = '\x01'

MAKE = {
    'dict': dict,
    'dd': lambda x=(): defaultdict(int, x),
    'dn': lambda x=(): defaultdict(None, x),
    'od': OrderedDict,
    'counter': lambda x=(): Counter(dict(x)),
    'ud': lambda x=(): UserDict(dict(x)),
}


def enc(a):
    return SEP.join(str(x) for x in a)


def none(_):
    """for a call whose result does not matter"""


class Session:
    def __init__(self, rng, steps):
        self.rng = rng
        self.steps = steps
        self.kind = rng.choice('si')
        self.many = rng.choice([4, 8, 12, 40])
        self.d = self.e = self.it = None

    def key(self):
        if self.kind == 's':
            return self.rng.choice(STRS[:self.many])
        return self.rng.randrange(self.many) - 2

    def keys(self, hi=6):
        return [self.key() for _ in range(self.rng.randint(0, hi))]

    def value(self):
        return self.rng.randint(-3, 6)

    def pairs(self, hi=6):
        return [(self.key(), self.value())
                for _ in range(self.rng.randint(0, hi))]

    def step(self, op, fn):
        try:
            r = fn()
            out = '' if r is None else repr(r)
        except StopIteration:
            out = 'StopIteration'
        except Exception as x:
            out = type(x).__name__ + ': ' + str(x)
        self.steps.append((enc(op), out + ' ' + repr(self.d)))

    def flat(self, pairs):
        return [x for p in pairs for x in p]

    def new(self, name, cls):
        p = self.pairs(self.rng.choice([3, 6, 6, 20]))
        if cls == 'counter':
            p = list(dict(p).items())
        obj = MAKE[cls](p)
        if name == 'd':
            self.d, self.it = obj, None
        else:
            self.e = obj
        self.step([name, cls, self.kind] + self.flat(p), lambda: None)

    def set(self, name, value):
        setattr(self, name, value)


def common(s, cls):
    """one step that all dictionaries have; False if there was none"""
    rng, d, e = s.rng, s.d, s.e
    k, v = s.key(), s.value()
    r = rng.randrange(34)
    if r < 6:
        s.step(['set', k, v], lambda: d.__setitem__(k, v))
    elif r < 9:
        s.step(['del', k], lambda: d.__delitem__(k))
    elif r == 9:
        s.step(['get', k], lambda: d[k])
    elif r == 10:
        s.step(['getd', k, v], lambda: d.get(k, v))
    elif r == 11:
        s.step(['tryget', k], lambda: [d.get(k)])
    elif r == 12:
        s.step(['in', k], lambda: k in d)
    elif r == 13:
        s.step(['pop', k], lambda: d.pop(k))
    elif r == 14:
        s.step(['popd', k, v], lambda: d.pop(k, v))
    elif r in (15, 16):
        s.step(['popitem'], lambda: d.popitem())
    elif r == 17:
        s.step(['setdefault', k, v], lambda: d.setdefault(k, v))
    elif r == 18:
        if rng.random() < 0.3:
            s.step(['clear'], lambda: d.clear())
    elif r == 19:
        s.step(['update_e'], lambda: d.update(e))
    elif r == 20:
        p = s.pairs()
        if cls != 'counter':
            s.step(['update'] + s.flat(p), lambda: d.update(p))
    elif r == 21:
        s.step(['eq'], lambda: [d == e, e == d, d == d.copy()])
    elif r == 22:
        s.step(['lists'], lambda: [list(d), list(d.keys()),
                                   list(d.values()), list(d.items()),
                                   len(d), bool(d)])
    elif r == 23:
        s.step(['copy'], lambda: s.set('d', d.copy()))
    elif r == 24:
        s.step(['swap'], lambda: none([s.set('d', e), s.set('e', d),
                                       s.set('it', None)]))
        return 'swap'
    elif r == 25:
        s.step(['iter'], lambda: s.set('it', iter(d)))
    elif r == 26:
        s.step(['iteritems'], lambda: s.set('it', iter(d.items())))
    elif s.it is not None:
        s.step(['next'], lambda: next(s.it))
        s.step(['next'], lambda: next(s.it))
    else:
        return False
    return True


def dict_session(rng, steps):
    s = Session(rng, steps)
    kinds = ['dict', 'dd', 'dn', 'od', 'counter']
    a = rng.choice(kinds)
    b = rng.choice([a, rng.choice(kinds)])
    s.new('d', a)
    s.new('e', b)
    for _ in range(rng.randint(10, 60)):
        got = common(s, a)
        if got == 'swap':
            a, b = b, a
        if got:
            continue
        d, e = s.d, s.e
        r = rng.randrange(8)
        k = s.key()
        last = rng.random() < 0.5
        if r == 0:
            s.step(['or'], lambda: d | e)
        elif r == 1:
            s.step(['ror'], lambda: e | d)
        elif r == 2:
            s.step(['ior'], lambda: none(d.__ior__(e)))
        elif r == 3:
            s.step(['reversed'], lambda: s.set('it', reversed(d)))
        elif r == 4:
            s.step(['reversed_lists'], lambda: [list(reversed(d)),
                                                list(reversed(d.items()))])
        elif a == 'od' and r == 5:
            s.step(['popitem', last], lambda: d.popitem(last=last))
        elif a == 'od':
            s.step(['move', k, last], lambda: d.move_to_end(k, last))
        elif a == 'counter':
            counter_step(s, b)


def counter_step(s, b):
    rng, d, e = s.rng, s.d, s.e
    r = rng.randrange(18 if b == 'counter' else 9)
    if r == 0:
        a = s.keys()
        s.step(['c_update'] + a, lambda: d.update(a))
    elif r == 1:
        a = s.keys()
        s.step(['c_subtract'] + a, lambda: d.subtract(a))
    elif r == 2:
        s.step(['c_subtract_e'], lambda: d.subtract(e))
    elif r == 3:
        s.step(['total'], lambda: d.total())
    elif r == 4:
        s.step(['common'], lambda: d.most_common())
    elif r == 5:
        n = rng.randint(-1, 8)
        s.step(['common', n], lambda: d.most_common(n))
    elif r == 6:
        s.step(['elements'], lambda: list(d.elements()))
    elif r == 7:
        s.step(['pos_neg'], lambda: [+d, -d])
    elif r == 8:
        s.step(['iadd'], lambda: none(d.__iadd__(e)))
    elif r == 9:
        s.step(['isub'], lambda: none(d.__isub__(e)))
    elif r == 10:
        s.step(['iand'], lambda: none(d.__iand__(e)))
    elif r in (11, 12):
        s.step(['binary'], lambda: [d + e, d - e, d | e, d & e])
    elif r in (13, 14, 15):
        s.step(['compare'], lambda: [d == e, d < e, d <= e, d > e, d >= e])
    else:
        # nearly equal counters
        k = s.key()

        def fn():
            s.e = d.copy()
            s.e[k] += 1
        s.step(['near', k], fn)


def userdict_session(rng, steps):
    s = Session(rng, steps)
    b = rng.choice(['ud', 'dict', 'od'])
    s.new('d', 'ud')
    s.new('e', b)
    for _ in range(rng.randint(10, 40)):
        got = common(s, 'ud')
        if got == 'swap':
            # d stays a UserDict
            if b != 'ud':
                s.d, s.e = s.e, s.d
                s.step(['swap'], lambda: None)
        if got:
            continue
        d, e = s.d, s.e
        r = rng.randrange(3)
        if r == 0:
            s.step(['u_or'], lambda: d | e)
        elif r == 1 and b != 'od':
            s.step(['u_ror'], lambda: e | d)
        elif r == 2:
            s.step(['u_ior'], lambda: none(d.__ior__(e)))


def chain_session(rng, steps):
    s = Session(rng, steps)
    s.new('e', rng.choice(['dict', 'od', 'ud', 'counter']))
    s.steps.pop()

    def chain(kinds):
        maps = []
        op = ['chain', s.kind, len(kinds)]
        for cls in kinds:
            p = s.pairs(4)
            if cls == 'counter':
                p = list(dict(p).items())
            maps.append(MAKE[cls](p))
            op += [cls, len(p)] + s.flat(p)
        s.d, s.it = ChainMap(*maps), None
        s.step(op, lambda: None)
    chain([rng.choice(['dict', 'dict', 'dd', 'od', 'ud', 'counter'])
           for _ in range(rng.randint(0, 3))])
    s.new('e', rng.choice(['dict', 'od', 'ud', 'counter']))
    for _ in range(rng.randint(10, 40)):
        d, e = s.d, s.e
        r = rng.randrange(12)
        if r == 0:
            s.step(['child'], lambda: s.set('d', d.new_child()))
        elif r == 1:
            p = dict(s.pairs(3))
            s.step(['child', 1] + s.flat(p.items()),
                   lambda: s.set('d', d.new_child(p)))
        elif r == 2:
            s.step(['parents'], lambda: s.set('d', d.parents))
        elif r == 3:
            s.step(['ch_or'], lambda: d | e)
        elif r == 4 and not isinstance(e, UserDict):
            s.step(['ch_ror'], lambda: e | d)
        elif r == 5:
            s.step(['ch_ior'], lambda: none(d.__ior__(e)))
        elif common(s, 'chain') == 'swap':
            s.d, s.e = s.e, s.d
            s.step(['swap'], lambda: None)


def list_session(rng, steps):
    s = Session(rng, steps)

    def new(name):
        a = s.keys(8)
        s.set(name, UserList(a))
        s.step(['l' + name, s.kind] + a, lambda: None)
    new('d')
    new('e')

    def bound():
        return rng.choice([None, rng.randint(-9, 9), rng.randint(-9, 9)])
    for _ in range(rng.randint(10, 50)):
        d, e = s.d, s.e
        r = rng.randrange(38)
        k, i, a = s.key(), rng.randint(-8, 8), s.keys(4)
        t = [bound(), bound(), rng.choice([None, 1, 1, 2, -1, -2, 3, 0])]
        sl = slice(*t)
        t = ['N' if x is None else x for x in t]
        rev = rng.random() < 0.5
        if r == 0:
            new('d')
        elif r == 1:
            new('e')
        elif r in (2, 3, 4):
            s.step(['append', k], lambda: d.append(k))
        elif r == 5:
            s.step(['extend'] + a, lambda: d.extend(a))
        elif r == 6:
            s.step(['extend_e'], lambda: d.extend(e))
        elif r == 7:
            if len(d) < 40:
                s.step(['extend_self'], lambda: d.extend(d))
        elif r == 8:
            s.step(['insert', i, k], lambda: d.insert(i, k))
        elif r == 9:
            s.step(['pop'], lambda: d.pop())
        elif r == 10:
            s.step(['pop', i], lambda: d.pop(i))
        elif r == 11:
            s.step(['remove', k], lambda: d.remove(k))
        elif r == 12:
            s.step(['reverse'], lambda: d.reverse())
        elif r in (13, 14):
            s.step(['sort', rev], lambda: d.sort(reverse=rev))
        elif r in (15, 16):
            if s.kind == 'i':
                s.step(['sortkey', rev],
                       lambda: d.sort(key=lambda x: abs(x) % 5, reverse=rev))
        elif r == 17:
            s.step(['getitem', i], lambda: d[i])
        elif r == 18:
            s.step(['setitem', i, k], lambda: d.__setitem__(i, k))
        elif r == 19:
            s.step(['delitem', i], lambda: d.__delitem__(i))
        elif r in (20, 21):
            s.step(['getslice'] + t, lambda: d[sl])
        elif r in (22, 23):
            if rng.random() < 0.5:
                try:
                    a = [s.key() for _ in d.data[sl]]
                except ValueError:
                    pass
            s.step(['setslice'] + t + a, lambda: d.__setitem__(sl, a))
        elif r == 24:
            s.step(['delslice'] + t, lambda: d.__delitem__(sl))
        elif r == 25:
            s.step(['lcount', k], lambda: [d.count(k), k in d, len(d)])
        elif r == 26:
            s.step(['index', k], lambda: d.index(k))
        elif r == 27:
            j = rng.randint(-8, 8)
            s.step(['index', k, i, j], lambda: d.index(k, i, j))
        elif r == 28:
            s.step(['add'] + a, lambda: [d + e, d + a, a + d])
        elif r == 29:
            n = rng.randint(-1, 3)
            s.step(['mul', n], lambda: d * n)
        elif r == 30:
            n = rng.randint(-1, 3)
            if len(d) < 40:
                s.step(['imul', n], lambda: none(d.__imul__(n)))
        elif r == 31:
            s.step(['iadd_l'], lambda: none(d.__iadd__(e)))
        elif r == 32:
            s.step(['lcompare'], lambda: [d == e, d < e, d <= e, d > e,
                                          d >= e, d == d.copy()])
        elif r == 33:
            s.step(['lnear', k], lambda: s.set('e', d + [k]))
        elif r == 34:
            s.step(['liter', i > 0], lambda: s.set(
                'it', iter(d) if i > 0 else reversed(d)))
        elif s.it is not None:
            s.step(['next'], lambda: next(s.it))


def main():
    seed = int(sys.argv[1]) if len(sys.argv) > 1 else 20261228
    count = int(sys.argv[2]) if len(sys.argv) > 2 else 6000
    out = sys.argv[3] if len(sys.argv) > 3 else OUT
    rng = random.Random(seed)
    steps = []
    while len(steps) < count:
        rng.choice([dict_session, dict_session, dict_session, chain_session,
                    userdict_session, list_session])(rng, steps)
    if len(sys.argv) > 3:
        with open(out, 'w', encoding='ascii', newline='\n') as f:
            for op, want in steps:
                f.write(op.replace('\n', '\\n') + '\x02'
                        + want.replace('\n', '\\n') + '\n')
        return
    with open(out, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/pydicts_goldens.py from CPython %s. Do '
                'not edit. }\n\n' % sys.version.split()[0])
        n = len(steps)
        f.write('const\n  DictGoldenCount = %d;\n' % n)
        for name, idx in (('DictGoldenOps', 0), ('DictGoldenExpected', 1)):
            f.write('  %s: array[0..%d] of string = (\n' % (name, n - 1))
            f.write(',\n'.join('    ' + base.lit(c[idx]) for c in steps)
                    + ');\n')
    print(n, 'steps', sum('Error: ' in c[1] for c in steps), 'errors')


if __name__ == '__main__':
    main()
