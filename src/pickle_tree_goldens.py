"""Generate CPython 3.12 pickle goldens for units/fpc/Pickle.

Each case builds a random value tree (None, bools, ints from small to
beyond 64 bits, floats, str and bytes drawn from fixed pools, fresh
bytearrays, lists, tuples, dicts, naive and fixed-offset datetimes,
timedeltas), plus lists, dicts and sets of ints around the 1000-item
batch boundaries, and records pickle.dumps(value, protocol) for a random
protocol 0-5 as hex. The tree is passed to Pascal in prefix form:
tokens joined by #1. Pool strings and bytes are single objects, so
repeats are memo hits in CPython as they are in the Pascal by-value
memo; containers are always fresh objects. Writes
units/fpc/Pickle/pickle_tree_goldens.inc.

Run: python3.12 -I src/pickle_tree_goldens.py
"""
import datetime as dt
import os
import pickle
import random
import struct
import sys

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'Pickle', 'pickle_tree_goldens.inc')

STRS = ['', 'a', 'key', 'hello world', 'caf\u00e9', '\u4e2d\u6587',
        'x' * 300, 'line\nbreak', '\U0001f600', 'back\\slash', '\x00nul',
        'quote\'s', 'surr\u00ff\u0100']
BYTES = [b'', b'\x00', b'abc', bytes(range(256)), b'\xff' * 3, b'q' * 300]
INTS = [0, 1, -1, 255, 256, -256, 65535, 65536, 2 ** 31 - 1, 2 ** 31,
        -2 ** 31, -2 ** 31 - 1, 2 ** 63 - 1, -2 ** 63, 2 ** 63, 2 ** 64,
        -2 ** 64 - 5, 10 ** 30, -(10 ** 40), 123456789, 7, 42]
FLOATS = [0.0, -0.0, 1.5, 0.1, -2.5e300, 1e-310, 3.141592653589793,
          float('inf'), float('-inf')]


def hx(x):
    return '%016x' % struct.unpack('<Q', struct.pack('<d', x))[0]


def gen(rng, depth, toks):
    r = rng.random()
    if depth >= 3 or r < 0.55:
        k = rng.randrange(10)
        if k == 0:
            v = rng.choice([None, True, False])
            toks.append({None: 'N', True: 'T', False: 'F'}[v])
            return v
        if k in (1, 2):
            v = rng.choice(INTS)
            toks.append('i%d' % v)
            return v
        if k == 3:
            v = rng.choice(FLOATS)
            toks.append('f' + hx(v))
            return v
        if k in (4, 5):
            v = rng.choice(STRS)
            toks.append('s' + v.encode('utf-8', 'surrogatepass').hex())
            return v
        if k == 6:
            v = rng.choice(BYTES)
            toks.append('b' + v.hex())
            return v
        if k == 7:
            v = bytearray(rng.choice(BYTES))
            toks.append('a' + v.hex())
            return v
        if k == 8:
            y, mo, d = rng.randint(1, 9999), rng.randint(1, 12), rng.randint(1, 28)
            h, mi, s = rng.randint(0, 23), rng.randint(0, 59), rng.randint(0, 59)
            us = rng.choice([0, 1, 999999, 123456])
            if rng.random() < 0.5:
                toks.append('d%d,%d,%d,%d,%d,%d,%d' % (y, mo, d, h, mi, s, us))
                return dt.datetime(y, mo, d, h, mi, s, us)
            off = rng.choice([0, 3600, -5400, 19800, 86399 - 60]) * 1000000
            toks.append('z%d,%d,%d,%d,%d,%d,%d,%d' % (y, mo, d, h, mi, s, us, off))
            return dt.datetime(y, mo, d, h, mi, s, us,
                               dt.timezone(dt.timedelta(microseconds=off)))
        # the port holds timedeltas as Int64 microseconds (+-106751 days)
        days = rng.choice([0, 1, -1, 106750, -106750, 365])
        secs, us = rng.randint(0, 86399), rng.choice([0, 5, 999999])
        toks.append('t%d,%d,%d' % (days, secs, us))
        return dt.timedelta(days, secs, us)
    n = rng.choice([0, 0, 1, 2, 3, 5])
    child = depth + 1
    if depth == 0 and rng.random() < 0.03:
        # crosses the 1000-item APPENDS/SETITEMS batch size; leaves only
        n, child = 1001, 3
    kind = rng.choice('LUD')
    toks.append('%s%d' % (kind, n))
    if kind == 'L':
        return [gen(rng, child, toks) for _ in range(n)]
    if kind == 'U':
        return tuple(gen(rng, child, toks) for _ in range(n))
    out = {}
    seen = set()
    keys = []
    while len(keys) < n:
        if n > 20:
            key = len(keys) * 3
        else:
            key = rng.choice(STRS) if rng.random() < 0.7 else rng.choice(INTS)
        if (type(key), key) in seen:
            continue
        seen.add((type(key), key))
        keys.append(key)
    for key in keys:
        if isinstance(key, str):
            toks.append('s' + key.encode('utf-8').hex())
        else:
            toks.append('i%d' % key)
        out[key] = gen(rng, child, toks)
    return out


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
    for _ in range(1500):
        toks = []
        v = gen(rng, 0, toks)
        proto = rng.randint(0, 5)
        cases.append((str(proto), '\x01'.join(toks),
                      pickle.dumps(v, protocol=proto).hex()))
    # batch boundaries of batch_list_exact / batch_dict_exact / save_set
    # (sets of small ints iterate in ascending order in CPython)
    for n in (1, 2, 1000, 1001):
        for proto in (1, 3, 4):
            lst = list(range(n))
            cases.append((str(proto), '\x01'.join(['L%d' % n] + ['i%d' % i for i in lst]),
                          pickle.dumps(lst, protocol=proto).hex()))
            dct = {i: i for i in range(n)}
            cases.append((str(proto), '\x01'.join(['D%d' % n] + ['i%d' % i for i in range(n) for _ in (0, 1)]),
                          pickle.dumps(dct, protocol=proto).hex()))
            st = set(range(n))
            assert list(st) == lst
            cases.append((str(proto), '\x01'.join(['S%d' % n] + ['i%d' % i for i in lst]),
                          pickle.dumps(st, protocol=proto).hex()))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/pickle_tree_goldens.py from CPython %s '
                'pickle. Do not edit.\n  Tree: prefix tokens joined by '
                '#1. Expected: pickle.dumps(value, protocol) as hex. }\n\n'
                % sys.version.split()[0])
        n = len(cases)
        f.write('const\n  PkGoldenCount = %d;\n' % n)
        for name, idx in (('PkGoldenProto', 0), ('PkGoldenTree', 1),
                          ('PkGoldenExpected', 2)):
            f.write('  %s: array[0..%d] of string = (\n' % (name, n - 1))
            f.write(',\n'.join('    ' + lit(c[idx]) for c in cases) + ');\n')
    print(n, 'cases', os.path.getsize(OUT), 'bytes')


if __name__ == '__main__':
    main()
