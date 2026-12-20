"""Generate CPython 3.12 array goldens for units/fpc/ArrayX.

Each case makes an array of a random typecode from random initial
values, then runs random operations: append/insert/__setitem__ with
in-range, boundary and out-of-range values, pop, remove, index (with
start/stop), count, __getitem__ (negative indices too), reverse,
byteswap, tobytes and frombytes. After each operation the result (or
'ERR <message>') and the array contents are recorded. Integers stay
within the signed 64-bit range, plus unsigned values up to 2**64-1 for
the unsigned typecodes; floats are passed as IEEE-754 bit patterns.
Writes units/fpc/ArrayX/array_goldens.inc.

Run: python3.12 -I src/array_goldens.py
"""
import os
import random
import struct
import sys
from array import array

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'ArrayX', 'array_goldens.inc')

INTCODES = 'bBhHiIlLqQ'
FPOOL = [0.0, -0.0, 0.1, 1.5, -2.25, 1e300, -1e300, 3.4028235677973366e38,
         1e-45, 7.0, 0.1, 1.5]


def hx(x):
    return '%016x' % struct.unpack('<Q', struct.pack('<d', x))[0]


def ivals(tc):
    n = array(tc).itemsize * 8
    if tc.islower():
        lo, hi = -(1 << (n - 1)), (1 << (n - 1)) - 1
    else:
        lo, hi = 0, (1 << n) - 1
    vals = [0, 1, -1, 2, 7, 100, lo, hi, lo - 1, hi + 1, -2 ** 63,
            2 ** 63 - 1, 3, 3, 1]
    return [v for v in vals if -2 ** 63 <= v <= 2 ** 64 - 1]


def rand_val(rng, tc):
    if tc in 'fd':
        return rng.choice(FPOOL)
    return rng.choice(ivals(tc))


def enc_val(tc, v):
    if tc in 'fd':
        return hx(v)
    return str(v)


def state(a):
    if a.typecode in 'fd':
        return ','.join(repr(x) for x in a)
    return ','.join(str(x) for x in a)


def show(tc, v):
    if v is None:
        return 'None'
    if tc in 'fd' and isinstance(v, float):
        return repr(v)
    return str(v)


def gen_case(rng):
    tc = rng.choice(INTCODES + 'fd')
    a = array(tc)
    init = []
    for _ in range(rng.randint(0, 5)):
        v = rand_val(rng, tc)
        try:
            a.append(v)
            init.append(v)
        except OverflowError:
            pass
    ops, res = [], []
    for _ in range(rng.randint(1, 8)):
        r = rng.randrange(14)
        n = len(a)
        i = rng.randint(-n - 2, n + 2)
        v = rand_val(rng, tc)
        try:
            if r <= 2:
                op = ['a', enc_val(tc, v)]
                out = a.append(v)
            elif r == 3:
                op = ['i', str(i), enc_val(tc, v)]
                out = a.insert(i, v)
            elif r == 4:
                op = ['s', str(i), enc_val(tc, v)]
                out = a.__setitem__(i, v)
            elif r == 5:
                if rng.random() < 0.3:
                    op = ['p']
                    out = a.pop()
                else:
                    op = ['p', str(i)]
                    out = a.pop(i)
            elif r == 6:
                op = ['r', enc_val(tc, v)]
                out = a.remove(v)
            elif r == 7:
                if rng.random() < 0.5:
                    op = ['x', enc_val(tc, v)]
                    out = a.index(v)
                else:
                    st, sp = rng.randint(-n - 2, n + 2), rng.randint(-n - 2, n + 2)
                    op = ['x', enc_val(tc, v), str(st), str(sp)]
                    out = a.index(v, st, sp)
            elif r == 8:
                op = ['c', enc_val(tc, v)]
                out = a.count(v)
            elif r == 9:
                op = ['g', str(i)]
                out = a[i]
            elif r == 10:
                op = ['rev']
                out = a.reverse()
            elif r == 11:
                op = ['bs']
                out = a.byteswap()
            elif r == 12:
                op = ['tb']
                out = a.tobytes().hex()
            else:
                k = rng.randint(0, 3) * a.itemsize + rng.choice([0, 0, 0, 1])
                b = bytes(rng.randrange(256) for _ in range(k))
                op = ['fb', b.hex()]
                out = a.frombytes(b)
            out = show(tc, out)
        except (OverflowError, IndexError, ValueError) as e:
            out = 'ERR ' + str(e)
        ops.append('\x01'.join(op))
        res.append(out + ';' + state(a))
    return tc, ','.join(enc_val(tc, v) for v in init), ops, res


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
    cases = [gen_case(rng) for _ in range(2000)]
    rows = [(tc, init, '\x02'.join(ops), '\x02'.join(res))
            for tc, init, ops, res in cases]
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/array_goldens.py from CPython %s array. '
                'Do not edit.\n  Init: comma-joined values (floats as '
                'IEEE-754 hex). Ops: fields joined by #1, ops by #2.\n'
                '  Expected: result;contents per op, joined by #2. }\n\n'
                % sys.version.split()[0])
        n = len(rows)
        f.write('const\n  ArGoldenCount = %d;\n' % n)
        for name, idx in (('ArGoldenCodes', 0), ('ArGoldenInit', 1),
                          ('ArGoldenOps', 2), ('ArGoldenExpected', 3)):
            f.write('  %s: array[0..%d] of string = (\n' % (name, n - 1))
            f.write(',\n'.join('    ' + lit(c[idx]) for c in rows) + ');\n')
    print(n, 'cases')


if __name__ == '__main__':
    main()
