#!/usr/bin/env python3.12
"""Generate units/fpc/RandomX/random_goldens.inc from CPython 3.12.

    python3.12 -I src/random_goldens.py > units/fpc/RandomX/random_goldens.inc

Every expected value is recorded from the random module of the
interpreter running this script; the committed file comes from
CPython 3.12.13. Deterministic (fixed random seed for the case
generator; each case seeds its own random.Random).

A case is SEED`OPS. SEED is one of
    i:<int>        Random(<int>)
    s:<json str>   seed(str), version 2;  S:<json str> version 1
    b:<hex>        seed(bytes), version 2; B:<hex> version 1
    f:<float>      seed(float)
    o:<int>        SystemRandom(), and
    n:<int>        seed(None), with os.urandom replaced by a known
                   sequence of bytes (class Urandom) that starts at <int>
OPS is a JSON list of calls, each [name, args...]:
    random, getrandbits k, randbytes n, randrange a [b [step]],
    randint a b, choice seq, shuffle seq, sample seq k,
    sample_counts seq counts k, choices seq k, choices_w seq weights k,
    choices_cw seq cum_weights k, uniform, triangular, normalvariate,
    gauss, lognormvariate, expovariate, vonmisesvariate,
    gammavariate, betavariate, binomialvariate, paretovariate,
    weibullvariate (their usual arguments).
The expected value is a JSON list with one entry per call: the
result (getrandbits as a decimal string, randbytes as hex, shuffle
as the shuffled list), or 'E:<Exception>:<str(exc)>' as a JSON
string when the call raised.
"""

import json
import random
import sys

gen = random.Random(20261217)
CASES = []


def dump(v):
    return json.dumps(v, separators=(',', ':'))


def err(e):
    return 'E:%s:%s' % (type(e).__name__, e)


SEQS = [[], ['a'], [1, 2, 3], ['x', 'y', 'z', 'w', 'v'], list(range(10)),
        list(range(40)), ['p', 1, None, True, 2.5, 'q', [1], {'k': 0}],
        list(range(200))]


def rseq():
    return gen.choice(SEQS)


def rfloat(lo, hi):
    return round(gen.uniform(lo, hi), 3)


def rop():
    r = gen.random()
    names = ['random', 'getrandbits', 'randbytes', 'randrange', 'randint',
             'choice', 'shuffle', 'sample', 'sample_counts', 'choices',
             'choices_w', 'choices_cw', 'uniform', 'triangular',
             'normalvariate', 'gauss', 'lognormvariate', 'expovariate',
             'vonmisesvariate', 'gammavariate', 'betavariate',
             'binomialvariate', 'paretovariate', 'weibullvariate']
    name = gen.choice(names)
    if name == 'random':
        return [name]
    if name == 'getrandbits':
        return [name, gen.choice([0, 1, 5, 31, 32, 33, 53, 63, 64, 65, 96,
                                  100, 128, 129, 300, -1])]
    if name == 'randbytes':
        return [name, gen.choice([0, 1, 3, 4, 5, 8, 17, 33, -1])]
    if name == 'randrange':
        k = gen.choice([1, 2, 2, 3, 3])
        pool = [0, 1, -1, 5, 10, -10, 7, 100, -3, 1 << 40, -(1 << 40),
                (1 << 62), 3, 2]
        return [name] + [gen.choice(pool) for _ in range(k)]
    if name == 'randint':
        a = gen.choice([0, 1, -5, 10, 1 << 50, -(1 << 50)])
        return [name, a, a + gen.choice([0, 1, 2, 9, 1000, -1, 1 << 40])]
    if name in ('choice', 'shuffle'):
        return [name, rseq()]
    if name == 'sample':
        s = rseq()
        return [name, s, gen.choice([0, 1, 2, 5, 6, 10, 21, 30, len(s),
                                     len(s) + 1, -1])]
    if name == 'sample_counts':
        s = rseq()[:8]
        counts = [gen.choice([0, 1, 2, 3, 10]) for _ in s]
        if gen.random() < 0.1:
            counts = counts[:-1] + [] if counts else [1]
        return [name, s, counts, gen.choice([0, 1, 3, 5, sum(counts),
                                             sum(counts) + 1])]
    if name == 'choices':
        return [name, rseq(), gen.choice([0, 1, 3, 10])]
    if name in ('choices_w', 'choices_cw'):
        s = rseq()[:10]
        if gen.random() < 0.5:
            w = [gen.choice([0, 1, 2, 5, 0.5, 3.25]) for _ in s]
        else:
            w = [rfloat(0, 10) for _ in s]
        if name == 'choices_cw':
            acc, cw = 0, []
            for x in w:
                acc += x
                cw.append(acc)
            w = cw
        if gen.random() < 0.08 and w:
            w = w[:-1]
        if gen.random() < 0.05:
            w = [0] * len(w)
        return [name, s, w, gen.choice([0, 1, 4, 12])]
    if name == 'uniform':
        return [name, rfloat(-10, 10), rfloat(-10, 10)]
    if name == 'triangular':
        if gen.random() < 0.4:
            return [name, rfloat(-5, 5), rfloat(-5, 5)]
        lo, hi = sorted([rfloat(-5, 5), rfloat(-5, 5)])
        return [name, lo, hi, gen.choice([lo, hi, rfloat(lo, hi)])]
    if name in ('normalvariate', 'gauss', 'lognormvariate'):
        return [name, rfloat(-3, 3), rfloat(0, 3)]
    if name == 'expovariate':
        return [name, gen.choice([1.0, 0.5, 2.0, 10.0, -1.5, 0.0, 0.01])]
    if name == 'vonmisesvariate':
        return [name, rfloat(0, 6.28), gen.choice([0.0, 1e-7, 0.5, 1.0, 4.0, 50.0])]
    if name == 'gammavariate':
        return [name, gen.choice([0.01, 0.1, 0.5, 0.9, 1.0, 1.5, 2.0, 20.0,
                                  0.0, -1.0]),
                gen.choice([1.0, 2.0, 0.5, 0.0])]
    if name == 'betavariate':
        return [name, gen.choice([0.5, 1.0, 2.0, 3.0]),
                gen.choice([0.5, 1.0, 2.0, 3.0])]
    if name == 'binomialvariate':
        return [name, gen.choice([0, 1, 5, 15, 100, 1000, -1]),
                gen.choice([0.0, 1.0, 0.5, 0.6, 0.75, 0.1, 0.01, 0.99, 1.5])]
    if name == 'paretovariate':
        return [name, gen.choice([0.5, 1.0, 2.0, 3.5])]
    return [name, gen.choice([0.5, 1.0, 2.0]), gen.choice([0.5, 1.0, 3.0])]


def call(r, op):
    name, args = op[0], op[1:]
    if name == 'getrandbits':
        return str(r.getrandbits(*args))
    if name == 'randbytes':
        return r.randbytes(*args).hex()
    if name == 'shuffle':
        x = list(args[0])
        r.shuffle(x)
        return x
    if name == 'sample_counts':
        return r.sample(args[0], counts=args[1], k=args[2])
    if name == 'choices':
        return r.choices(args[0], k=args[1])
    if name == 'choices_w':
        return r.choices(args[0], weights=args[1], k=args[2])
    if name == 'choices_cw':
        return r.choices(args[0], cum_weights=args[1], k=args[2])
    if name == 'sample':
        return r.sample(args[0], args[1])
    return getattr(r, name)(*args)


def rseed():
    k = gen.random()
    if k < 0.45:
        v = gen.choice([0, 1, 42, -42, 2 ** 32, 2 ** 63 - 1, -(2 ** 63),
                        gen.getrandbits(gen.choice([8, 31, 32, 33, 62]))])
        return 'i:%d' % v, v, 2
    if k < 0.65:
        s = gen.choice(['', 'a', 'hello', 'é中', 'spam and eggs', '\x00z',
                        'x' * 70])
        if gen.random() < 0.3:
            return 'S:' + dump(s), s, 1
        return 's:' + dump(s), s, 2
    if k < 0.85:
        b = bytes(gen.getrandbits(8) for _ in range(gen.choice([0, 1, 4, 9, 64])))
        if gen.random() < 0.3:
            return 'B:' + b.hex(), b, 1
        return 'b:' + b.hex(), b, 2
    f = gen.choice([0.0, -0.0, 1.0, 0.5, -2.5, 3.141592653589793, 1e300,
                    -1e-300, 2.0 ** 61, 2.0 ** 62, 123456.789,
                    float('inf'), float('-inf')])
    return 'f:' + repr(f), f, 2


for _ in range(2000):
    tag, seed, version = rseed()
    r = random.Random()
    r.seed(seed, version=version)
    ops = [rop() for _ in range(gen.randint(1, 8))]
    outs = []
    for op in ops:
        try:
            outs.append(call(r, op))
        except (ValueError, IndexError, TypeError, ZeroDivisionError) as e:
            outs.append(err(e))
    CASES.append((tag + '`' + dump(ops), dump(outs)))


class Urandom:
    """os.urandom with known bytes"""

    def __init__(self, x):
        self.x = x

    def __call__(self, n):
        if n < 0:
            raise ValueError('negative argument not allowed')
        out = bytearray()
        for _ in range(n):
            self.x = (self.x * 6364136223846793005 + 1442695040888963407) \
                & (2 ** 64 - 1)
            out.append(self.x >> 56)
        return bytes(out)


gen = random.Random(20261225)
for i in range(700):
    start = gen.getrandbits(40)
    random._urandom = Urandom(start)
    if i % 10:
        tag = 'o:%d' % start
        r = random.SystemRandom()
        r.seed(5)
    else:
        # the C code calls the system for seed(None); its key is 624 words
        tag = 'n:%d' % start
        r = random.Random()
        r.seed(0)
        key = random._urandom(624 * 4)
        words = [int.from_bytes(key[j:j + 4], 'little')
                 for j in range(0, len(key), 4)]
        words[-1] = words[-1] or 1
        r.seed(sum(w << (32 * j) for j, w in enumerate(words)))
    ops = [rop() for _ in range(gen.randint(1, 8))]
    outs = []
    for op in ops:
        try:
            outs.append(call(r, op))
        except (ValueError, IndexError, TypeError, ZeroDivisionError) as e:
            outs.append(err(e))
    CASES.append((tag + '`' + dump(ops), dump(outs)))


def lit(s, indent='    '):
    pieces, cur = [], ''
    for ch in s:
        if 32 <= ord(ch) < 127:
            cur += ch.replace("'", "''")
        else:
            if cur:
                pieces.append("'%s'" % cur)
                cur = ''
            pieces.append(''.join('#%d' % b for b in ch.encode('utf-8')))
        if len(cur) >= 200:
            pieces.append("'%s'" % cur)
            cur = ''
    if cur or not pieces:
        pieces.append("'%s'" % cur)
    lines, line = [], ''
    for p in pieces:
        if len(line) + len(p) > 200 and line:
            lines.append(line)
            line = ''
        line += p
    lines.append(line)
    return (" +\n" + indent).join(lines)


n = len(CASES)
w = sys.stdout.write
w('{ random_goldens.inc - generated by src/random_goldens.py\n'
  '  from CPython %d.%d.%d. Do not edit by hand.\n'
  '  RandomCases[i] is a seed and calls (see the generator) and\n'
  '  RandomExpected[i] their CPython results. }\n\n' % sys.version_info[:3])
w('const\n  RandomCaseCount = %d;\n' % n)
w('  RandomCases: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(c) for c, _ in CASES))
w('\n  );\n')
w('  RandomExpected: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(e) for _, e in CASES))
w('\n  );\n')
