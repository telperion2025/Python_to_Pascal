#!/usr/bin/env python3.12
"""Generate units/fpc/Heap/heapq_goldens.inc from CPython 3.12.

    python3.12 -I src/heapq_goldens.py > units/fpc/Heap/heapq_goldens.inc

Every expected value is recorded from the heapq module (and its C
accelerator _heapq) of the interpreter running this script; the
committed file comes from CPython 3.12.13. The output is
deterministic (fixed random seed).

A case is 'op|field|field...'. A float is the 16 hex digits of its
IEEE-754 big-endian bits; a string is 'x' + the hex of its UTF-8
bytes; a list is its items joined with ',' ('-' when empty); merge
inputs are lists joined with '/' ('' for no inputs at all).

Ops on floats (Double core API):
    H init script      heap script on list(init); script items joined
                       with ',': h heapify, u<f> heappush, o heappop,
                       p<f> heappushpop, r<f> heapreplace,
                       H _heapify_max, O _heappop_max, R<f> _heapreplace_max
    S n key data       nsmallest(n, data, key=K)
    L n key data       nlargest(n, data, key=K)
    M rev key inputs   list(merge(*inputs, key=K, reverse=rev))
Ops on str (generic veneer, comparator in place of key):
    h, s, l, m         as above; key is N (None) or len.
Float keys: N (None), abs, neg (-x), sq (x*x), zero (0.0).

The expected value is the outputs separated by ' ': floats as repr(),
strings as json.dumps (ASCII). A heap script outputs each op's return
value ('_' for ops returning None, 'E:<Exception>:<message>' when it
raises) and then 'heap=' followed by the final list.
"""

import heapq
import json
import random
import struct
import sys

random.seed(20261217)

FKEYS = {'N': None, 'abs': abs, 'neg': lambda x: -x,
         'sq': lambda x: x * x, 'zero': lambda x: 0.0}
SKEYS = {'N': None, 'len': len}


def fx(v):
    return struct.pack('>d', v).hex()


def sx(s):
    return 'x' + s.encode('utf-8').hex()


def flist(vs):
    return ','.join(fx(v) for v in vs) if vs else '-'


def slist(vs):
    return ','.join(sx(v) for v in vs) if vs else '-'


def out(v):
    if isinstance(v, float):
        return repr(v)
    return json.dumps(v)


def run_script(init, script, kind):
    heap = list(init)
    toks = []
    for op in script:
        c, arg = op[0], op[1]
        try:
            if c == 'h':
                heapq.heapify(heap); r = None
            elif c == 'u':
                heapq.heappush(heap, arg); r = None
            elif c == 'o':
                r = heapq.heappop(heap)
            elif c == 'p':
                r = heapq.heappushpop(heap, arg)
            elif c == 'r':
                r = heapq.heapreplace(heap, arg)
            elif c == 'H':
                heapq._heapify_max(heap); r = None
            elif c == 'O':
                r = heapq._heappop_max(heap)
            elif c == 'R':
                r = heapq._heapreplace_max(heap, arg)
            toks.append('_' if r is None else out(r))
        except Exception as e:
            toks.append('E:%s:%s' % (type(e).__name__, e))
    toks.append('heap=' + ','.join(out(v) for v in heap))
    return ' '.join(toks)


def enc_script(script, enc):
    return ','.join(c + (enc(a) if a is not None else '') for c, a in script)


FPOOL = [0.0, -0.0, 1.0, -1.0, 2.5, -2.5, 3.0, 1e-300, -1e300, 0.1, 7.0,
         float('inf'), float('-inf'), 42.0, -7.25, 1e16, 5e-324]


def rfloat(nan=False):
    r = random.random()
    if nan and r < 0.05:
        return float('nan')
    if r < 0.45:
        return random.choice(FPOOL)
    if r < 0.75:
        return float(random.randint(-6, 6))
    return round(random.uniform(-100, 100), random.randint(0, 3))


SALPHA = ['a', 'b', 'c', 'ab', 'é', 'z', '中', '\U0001F600', 'A', ' ', 'aa',
          'ba', 'é中', 'zz', 'cab', '']


def rstr():
    return ''.join(random.choice(SALPHA) for _ in range(random.randint(0, 3)))


CASES = []
EXPECT = []


def add(case, exp):
    CASES.append(case)
    EXPECT.append(exp)


def rscript(gen, n, maxheap):
    ops = []
    for _ in range(n):
        if maxheap:
            c = random.choice('HOORuu')
        else:
            c = random.choice('huuuooppr')
        ops.append((c, gen() if c in 'upRr' else None))
    return ops


# ---- heap scripts ----
for kind, gen, lst, enc, tag in (('f', lambda: rfloat(True), flist, fx, 'H'),
                                  ('s', rstr, slist, sx, 'h')):
    for i in range(700):
        size = random.choice([0, 0, 1, 2, 3, 5, 8, 13, 20, 40])
        init = [gen() for _ in range(size)]
        maxheap = (i % 3 == 2)
        script = rscript(gen, random.randint(0, 25), maxheap)
        if maxheap:
            script = [('H', None)] + script
        elif i % 2 == 0:
            script = [('h', None)] + script
        add('%s|%s|%s' % (tag, lst(init), enc_script(script, enc)),
            run_script(init, script, kind))

# big heapify (C uses cache_friendly_heapify above 2500 items)
for size in (2501, 2777):
    init = [float(random.randint(-500, 500)) for _ in range(size)]
    for first in ('h', 'H'):
        script = [(first, None)] + [('o' if first == 'h' else 'O', None)] * 5
        add('H|%s|%s' % (flist(init), enc_script(script, fx)),
            run_script(init, script, 'f'))

# ---- nsmallest / nlargest ----
for i in range(900):
    size = random.choice([0, 1, 2, 3, 5, 8, 13, 30])
    if i % 2:
        data = [rfloat() for _ in range(size)]
        key = random.choice(list(FKEYS))
        n = random.randint(-2, size + 2)
        op = random.choice('SL')
        fn = heapq.nsmallest if op == 'S' else heapq.nlargest
        res = fn(n, data, key=FKEYS[key])
        add('%s|%d|%s|%s' % (op, n, key, flist(data)),
            ' '.join(out(v) for v in res))
    else:
        data = [rstr() for _ in range(size)]
        key = random.choice(list(SKEYS))
        n = random.randint(-2, size + 2)
        op = random.choice('sl')
        fn = heapq.nsmallest if op == 's' else heapq.nlargest
        res = fn(n, data, key=SKEYS[key])
        add('%s|%d|%s|%s' % (op, n, key, slist(data)),
            ' '.join(out(v) for v in res))

# ---- merge ----
for i in range(700):
    k = random.choice([0, 1, 1, 2, 3, 4, 6])
    rev = random.random() < 0.5
    if i % 2:
        key = random.choice(list(FKEYS))
        kf = FKEYS[key]
        ins = [sorted((rfloat() for _ in range(random.choice([0, 1, 2, 4, 7]))),
                      key=kf, reverse=rev) for _ in range(k)]
        res = list(heapq.merge(*ins, key=kf, reverse=rev))
        add('M|%d|%s|%s' % (rev, key, '/'.join(flist(x) for x in ins)),
            ' '.join(out(v) for v in res))
    else:
        key = random.choice(list(SKEYS))
        kf = SKEYS[key]
        ins = [sorted((rstr() for _ in range(random.choice([0, 1, 2, 4, 7]))),
                      key=kf, reverse=rev) for _ in range(k)]
        res = list(heapq.merge(*ins, key=kf, reverse=rev))
        add('m|%d|%s|%s' % (rev, key, '/'.join(slist(x) for x in ins)),
            ' '.join(out(v) for v in res))


# ---- emit ----

def lit(s, indent='    '):
    assert all(32 <= ord(c) < 127 for c in s), s
    s = s.replace("'", "''")
    if not s:
        return "''"
    chunks = [s[i:i + 200] for i in range(0, len(s), 200)]
    return (" +\n" + indent).join("'%s'" % c for c in chunks)


n = len(CASES)
w = sys.stdout.write
w('{ heapq_goldens.inc - generated by src/heapq_goldens.py\n'
  '  from CPython %d.%d.%d. Do not edit by hand.\n'
  '  HeapqCases[i] is an operation (see the generator) and\n'
  '  HeapqExpected[i] its CPython result. }\n\n' % sys.version_info[:3])
w('const\n  HeapqCaseCount = %d;\n' % n)
w('  HeapqCases: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(c) for c in CASES))
w('\n  );\n')
w('  HeapqExpected: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(e) for e in EXPECT))
w('\n  );\n')
