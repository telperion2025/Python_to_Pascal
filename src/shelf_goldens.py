"""Record what CPython's shelve does with databases that are not files.

    python3.12 src/shelf_goldens.py

Writes units/fpc/Dbm/shelf_goldens.inc: scripts over a Shelf of a dict and
over a BsdDbShelf of the sorted database Cursor, and what each call gives.
Keys travel as hex, values are integers and are shown as pickles.
"""

import bisect
import os
import pickle
import random
import shelve
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pascal_literals import pas  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'Dbm', 'shelf_goldens.inc')
KEYS = ['a', 'b', 'key', '', 'caf\xe9', '\u20ac', 'k\n', 'zz']


class Cursor(dict):
    """What a database of bsddb does, over a sorted dict."""

    place = 0

    def keys(self):
        return sorted(dict.keys(self))

    def at(self, place):
        keys = self.keys()
        if not 0 <= place < len(keys):
            raise KeyError(b'end')
        self.place = place
        return keys[place], self[keys[place]]

    def set_location(self, key):
        return self.at(bisect.bisect_left(self.keys(), key))

    def first(self):
        return self.at(0)

    def last(self):
        return self.at(len(self) - 1)

    def __next__(self):
        return self.at(self.place + 1)

    def previous(self):
        return self.at(self.place - 1)


def show(value):
    return pickle.dumps(value, 2).hex()


def show_item(item):
    return item[0].encode().hex() + '=' + show(item[1])


def run(ops):
    out = []
    shelf = store = None
    for op in ops:
        name, args = op[0], op[1:]
        res = 'ok'
        try:
            if name in ('mem', 'bsd'):
                store = {} if name == 'mem' else Cursor()
                cls = shelve.Shelf if name == 'mem' else shelve.BsdDbShelf
                shelf = cls(store, args[0], args[1] == 1, args[2])
            elif name == 'set':
                shelf[args[0]] = args[1]
            elif name == 'get':
                res = show(shelf[args[0]])
            elif name == 'getor':
                res = show(shelf.get(*args))
            elif name == 'del':
                del shelf[args[0]]
            elif name == 'has':
                res = str(args[0] in shelf)
            elif name in ('pop', 'popor'):
                res = show(shelf.pop(*args))
            elif name == 'popitem':
                res = show_item(shelf.popitem())
            elif name == 'clear':
                shelf.clear()
            elif name == 'default':
                res = show(shelf.setdefault(*args))
            elif name == 'update':
                shelf.update([args[:2], args[2:]])
            elif name == 'items':
                res = ''.join(show_item(i) + ',' for i in shelf.items())
            elif name == 'keys':
                res = ''.join(k.encode().hex() + ',' for k in shelf.keys())
            elif name == 'len':
                res = str(len(shelf))
            elif name == 'sync':
                shelf.sync()
            elif name == 'close':
                shelf.close()
                store = {}
            elif name == 'raw':
                res = ''.join(k.hex() + '=' + store[k].hex() + ','
                              for k in store.keys())
            elif name == 'location':
                res = show_item(shelf.set_location(args[0].encode()))
            else:
                res = show_item(getattr(shelf, name)())
        except Exception as e:
            res = 'ERR %s: %s' % (type(e).__name__, e)
        out.append(res + ';')
    shelf.cache = {}  # else the end of a closed shelf complains
    return ''.join(out)


def script(rng):
    kind = rng.choice(['mem', 'bsd'])
    ops = [[kind, rng.randint(0, 5), rng.randint(0, 1),
            rng.choice(['utf-8', 'utf-8', 'latin-1', 'utf-16-le'])]]
    names = ['set'] * 5 + ['get', 'getor', 'del', 'has', 'pop', 'popor',
                           'popitem', 'default', 'update', 'items', 'keys',
                           'len', 'sync', 'raw', 'raw']
    if kind == 'bsd':
        names += ['location', 'first', 'last', 'next', 'previous'] * 2
    for _ in range(rng.randint(5, 25)):
        r = rng.random()
        name = ('clear' if r < 0.02 else 'close' if r < 0.05 else
                rng.choice(names))
        op = [name]
        if name in ('set', 'get', 'getor', 'del', 'has', 'pop', 'popor',
                    'default', 'update', 'location'):
            op.append(rng.choice(KEYS))
        if name in ('set', 'getor', 'popor', 'default', 'update'):
            op.append(rng.choice([rng.randint(-5, 5), 70000, 1 << 40]))
        if name == 'update':
            op += [rng.choice(KEYS), rng.randint(0, 300)]
        ops.append(op)
    return ops


def main():
    rng = random.Random(20261227)
    cases = []
    for _ in range(400):
        ops = script(rng)
        text = ';'.join(
            ' '.join([op[0]] + [a if op[0] in ('mem', 'bsd') and
                                isinstance(a, str) else a.encode().hex()
                                if isinstance(a, str) else str(a)
                                for a in op[1:]]) for op in ops)
        cases.append((text, run(ops)))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/shelf_goldens.py from CPython %s shelve.\n'
                '  Do not edit. }\n\n' % sys.version.split()[0])
        f.write('const\n  SHELF_GOLDENS: array[0..%d, 0..1] of string = (\n'
                % (len(cases) - 1))
        f.write(',\n'.join('    (%s,\n     %s)' % (pas(a), pas(b))
                           for a, b in cases) + ');\n')
    print(len(cases), 'cases')


if __name__ == '__main__':
    main()
