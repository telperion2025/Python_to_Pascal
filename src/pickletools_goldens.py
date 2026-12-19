#!/usr/bin/env python3.12
"""Generate units/fpc/PickleTools/pickletools_goldens.inc from CPython 3.12.

    python3.12 -I src/pickletools_goldens.py > units/fpc/PickleTools/pickletools_goldens.inc

Every expected value is recorded from the pickletools module of the
interpreter running this script; the committed file comes from
CPython 3.12.13. Deterministic (fixed random seed).

A case is fields joined with '`'; HEX is the pickle as hex.
    g`HEX                 genops: JSON list of [name, repr(arg), pos]
    d`ANNOTATE`INDENT`HEX dis(..., indentlevel=INDENT, annotate=ANNOTATE)
                          output text
    o`HEX                 optimize() as hex
When the call raises, 'E:<Exception>:<str(exc)>' follows: for g and d
after a newline, appended to what was produced before the error (the
items genops yielded, the lines dis printed).
"""

import collections
import datetime
import decimal
import fractions
import io
import json
import pickle
import pickletools
import random
import sys

random.seed(20261219)

CASES = []


def err(e):
    return 'E:%s:%s' % (type(e).__name__, e)


def do_genops(data):
    out = []
    try:
        for op, arg, pos in pickletools.genops(data):
            out.append([op.name, repr(arg), pos])
        return json.dumps(out, ensure_ascii=False)
    except Exception as e:
        return json.dumps(out, ensure_ascii=False) + '\n' + err(e)


def do_dis(data, annotate, indent):
    buf = io.StringIO()
    try:
        pickletools.dis(data, out=buf, annotate=annotate, indentlevel=indent)
        return buf.getvalue()
    except Exception as e:
        return buf.getvalue() + '\n' + err(e)


def do_opt(data):
    try:
        return pickletools.optimize(data).hex()
    except Exception as e:
        return err(e)


def add_all(data, full=True):
    h = data.hex()
    CASES.append(('g`' + h, do_genops(data)))
    a = random.choice([0, 0, 1, 20, 40, 60])
    ind = random.choice([4, 4, 0, 2])
    CASES.append(('d`%d`%d`%s' % (a, ind, h), do_dis(data, a, ind)))
    if full:
        CASES.append(('o`' + h, do_opt(data)))


class Point:
    def __init__(self, x, y):
        self.x, self.y = x, y


class Slotted:
    __slots__ = ('a', 'b')

    def __init__(self):
        self.a = 1
        self.b = [2]


Point.__module__ = 'geo'
Point.__qualname__ = 'Point'
sys.modules['geo'] = sys.modules[__name__]
Slotted.__module__ = 'geo'
Slotted.__qualname__ = 'Slotted'


def objects():
    shared = [1, 2]
    rec = []
    rec.append(rec)
    d = {}
    d['self'] = d
    return [
        None, True, False, 0, 1, -1, 255, 256, 65535, 65536, 2 ** 31 - 1,
        2 ** 31, -2 ** 31, 2 ** 63, 2 ** 100, -2 ** 100, 2 ** 2100,
        1.5, -0.0, 1e300, float('inf'), float('nan'), 0.1,
        '', 'abc', 'é\u2028Σ\U0001F600', 'a\nb\\c', "q'\"", 'x' * 300,
        '\x00\x7f\x80', b'', b'abc', b'\x00\xff' * 200, bytearray(b'xy'),
        (), (1,), (1, 2), (1, 2, 3), (1, 2, 3, 4), [], [1, 'a', None],
        {}, {'a': 1, 'b': [2]}, set(), {1, 2, 3}, frozenset({1}),
        complex(1, 2), [shared, shared], rec, d, [[[[[]]]]],
        list(range(1200)), {i: str(i) for i in range(30)},
        collections.OrderedDict(a=1), datetime.date(2026, 12, 19),
        decimal.Decimal('1.5'), fractions.Fraction(1, 3), range(5),
        slice(1, 2), Point(1, 2), Slotted(), [Point(0, 0)] * 2,
        (('a',), ('a',)), {'k': (1, 2), 'j': b'x' * 70000},
        'u' * 70000, [1.0, 2.5] * 40,
    ]


for obj in objects():
    for proto in range(6):
        try:
            data = pickle.dumps(obj, proto)
        except Exception:
            continue
        add_all(data)
        add_all(pickletools.optimize(data), full=False)

# hand-made streams
HAND = [
    b'.', b'', b'N', b'(.', b'(t.', b'0.', b'(0.', b')0.', b'I1\n.',
    b'I01\n.', b'I00\n.', b'Ixyz\n.', b'I1', b'L5L\n.', b'L5\n.',
    b'F1.5\n.', b'Fnan\n.', b'Fx\n.', b'S\'a\'\n.', b'S"a\\x4b\\n"\n.',
    b"S'unterminated\n.", b"Sabc\n.", b"S'a\\xZZ'\n.", b"S'a\\q'\n.",
    b'Vabc\\u0041\\U0001F600\n.', b'V\xe9\n.', b'X\x02\x00\x00\x00\xc3\xa9.',
    b'X\x02\x00\x00\x00\xff\xfe.', b'X\x05\x00\x00\x00ab.',
    b'p0\n.', b'Np0\np0\n.', b'Ng0\n.', b'Np0\ng0\n0.', b'N(p0\n.',
    b'(p0\n.', b'\x94.', b'N\x94\x94.', b'N\x94h\x00.', b'Nh\x05.',
    b'(N(Nt.', b'(Na.', b']N\x85a.', b'N\x86.', b'NN\x86..',
    b'\x80\x02N.', b'\x80\x09N.', b'\x95\x02\x00\x00\x00\x00\x00\x00\x00N..',
    b'cos\nsystem\n.', b'cbuiltins\nlen\n.', b'c\n.', b'cfoo bar\nx\n.',
    b'\x8c\x01a\x8c\x01b\x93.', b'J\xff\xff\xff\xff.', b'K\xff.',
    b'M\xff\xff.', b'\x8a\x02\xff\x7f.', b'\x8a\x01\x80.',
    b'\x8b\x01\x00\x00\x00\x80.', b'\x8b\xff\xff\xff\xff.', b'G@\x00.',
    b'G\x7f\xf0\x00\x00\x00\x00\x00\x00.', b'\x96\x01\x00\x00\x00\x00\x00\x00\x00x.',
    b'\x97.', b'\x98.', b'B\x01\x00\x00\x00x.', b'C\x02ab.',
    b'T\x01\x00\x00\x00x.', b'U\x01x.', b'\xff.', b'Q.', b'NQ.',
    b'P1\n.', b'Pabc\n.', b'NP\n.', b'N(P1\n.', b'(\x88\x89t.',
    b'(I1\n(I2\nll.', b'(I1\nI2\nd.', b'}(\x8c\x01aK\x01u.',
    b'(K\x01K\x02\x8f.', b'\x8f.', b'N\x91.',
]
for h in HAND:
    add_all(h)

# mutations of real pickles
POOL = [pickle.dumps(o, p) for o in objects()[:60] for p in (0, 2, 4, 5)
        if len(pickle.dumps(o, p)) < 4000]
for _ in range(600):
    data = bytearray(random.choice(POOL))
    r = random.random()
    if r < 0.35 and len(data) > 1:
        data = data[:random.randrange(len(data))]
    elif r < 0.7:
        data[random.randrange(len(data))] = random.randrange(256)
    elif r < 0.85:
        data.insert(random.randrange(len(data) + 1), random.choice(b'(0.p\x94hg2tN]a}e'))
    else:
        i = random.randrange(len(data))
        del data[i:i + random.randint(1, 4)]
    add_all(bytes(data), full=random.random() < 0.5)


def lit(s, indent='    '):
    pieces, cur = [], ''
    for ch in s:
        if 32 <= ord(ch) < 127:
            cur += ch.replace("'", "''")
        else:
            if cur:
                pieces.append("'%s'" % cur)
                cur = ''
            pieces.append(''.join('#%d' % b for b in ch.encode('utf-8', 'surrogatepass')))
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


# keep the include a reasonable size: drop cases whose text is huge
CASES = [(c, e) for c, e in CASES if len(c) + len(e) < 8000]
n = len(CASES)
w = sys.stdout.write
w('{ pickletools_goldens.inc - generated by src/pickletools_goldens.py\n'
  '  from CPython %d.%d.%d. Do not edit by hand.\n'
  '  PtCases[i] is an operation (see the generator) and\n'
  '  PtExpected[i] its CPython result. }\n\n' % sys.version_info[:3])
w('const\n  PtCaseCount = %d;\n' % n)
w('  PtCases: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(c) for c, _ in CASES))
w('\n  );\n')
w('  PtExpected: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(e) for _, e in CASES))
w('\n  );\n')
