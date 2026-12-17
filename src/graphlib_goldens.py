#!/usr/bin/env python3.12
"""Generate units/fpc/GraphLib/graphlib_goldens.inc from CPython 3.12.

    python3.12 -I src/graphlib_goldens.py > units/fpc/GraphLib/graphlib_goldens.inc

Every expected value is recorded from the graphlib module of the
interpreter running this script (the committed file comes from
CPython 3.12.13). The output is deterministic (fixed random seed).

A case is 'kind|script' or 'r|S'. kind is 's' (str nodes) or 'i'
(int nodes). A node is written as 'x' + the hex of its UTF-8 bytes
(str) or in decimal (int); a node list is nodes joined with ','.
The script runs on one TopologicalSorter(); its ops are joined with
';':
    A<node>=<list>   add(node, *list)
    P                prepare()
    G                get_ready()
    I                is_active()
    D<list>          done(*list)
    S                list(static_order())
'r|S' is repr(S) for the str S.

The expected value is one token per op joined with ' ': '_' for
None, 'T'/'F' for booleans, '[' + reprs joined with ',' + ']' for
node tuples/lists, 'E:ValueError:<message>' or
'E:CycleError:<args[0]>:[<reprs of args[1]>]' when the op raises.
"""

import graphlib
import random
import sys

random.seed(20261217)

WEIRD = ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'h', "it's", 'say "hi"',
         'both \'"', 'back\\slash', 'tab\there', 'new\nline', '\x00',
         '\x7f', '\x85', '\xa0', 'é', '中文', '\u200b', '\u2028',
         '\U0001F600', '\U000E0001', '\ufeff', ' ', '', 'Ω', '\U0010FFFF',
         '\u0378', 'node-1', 'node-2', 'x' * 30]


def enc(kind, n):
    return ('x' + n.encode('utf-8').hex()) if kind == 's' else str(n)


def enclist(kind, ns):
    return ','.join(enc(kind, n) for n in ns)


def out_nodes(ns):
    return '[' + ','.join(repr(n) for n in ns) + ']'


def run(kind, ops):
    ts = graphlib.TopologicalSorter()
    toks = []
    for op in ops:
        c = op[0]
        try:
            if c == 'A':
                ts.add(op[1], *op[2]); r = '_'
            elif c == 'P':
                ts.prepare(); r = '_'
            elif c == 'G':
                r = out_nodes(ts.get_ready())
            elif c == 'I':
                r = 'T' if ts.is_active() else 'F'
            elif c == 'D':
                ts.done(*op[1]); r = '_'
            elif c == 'S':
                r = out_nodes(list(ts.static_order()))
        except graphlib.CycleError as e:
            r = 'E:CycleError:%s:%s' % (e.args[0], out_nodes(e.args[1]))
        except ValueError as e:
            r = 'E:ValueError:%s' % e
        toks.append(r)
    return ' '.join(toks)


def encode_ops(kind, ops):
    parts = []
    for op in ops:
        c = op[0]
        if c == 'A':
            parts.append('A%s=%s' % (enc(kind, op[1]), enclist(kind, op[2])))
        elif c == 'D':
            parts.append('D' + enclist(kind, op[1]))
        else:
            parts.append(c)
    return ';'.join(parts)


def pool(kind):
    if kind == 's':
        k = random.choice([3, 5, 8, 12, len(WEIRD)])
        return random.sample(WEIRD, k)
    k = random.choice([3, 5, 8, 12, 30])
    base = random.choice([0, -5, 10 ** 12, -(10 ** 15)])
    return [base + i for i in range(k)]


def rgraph(nodes, acyclic):
    """Random add() calls; acyclic graphs only take earlier preds."""
    ops = []
    order = nodes[:]
    random.shuffle(order)
    for _ in range(random.randint(0, len(nodes) + 4)):
        i = random.randrange(len(order))
        if acyclic:
            cand = order[:i]
        else:
            cand = order
        preds = [random.choice(cand) for _ in range(random.randint(0, 3))] \
            if cand else []
        ops.append(('A', order[i], preds))
    return ops


def rdrive(kind, nodes, ops):
    """Random get_ready/done/is_active play, mirroring a real ts."""
    ts = graphlib.TopologicalSorter()
    for op in ops:
        ts.add(op[1], *op[2])
    out = []
    passed = []
    ops = list(ops)
    if random.random() < 0.1:
        ops.append(random.choice([('G',), ('I',), ('D', nodes[:1])]))
    ops.append(('P',))
    try:
        ts.prepare()
    except graphlib.CycleError:
        pass
    for _ in range(random.randint(1, 3 * len(nodes) + 3)):
        r = random.random()
        if r < 0.35:
            got = ts.get_ready()
            passed.extend(got)
            ops.append(('G',))
        elif r < 0.75:
            if passed and random.random() < 0.85:
                k = random.randint(1, len(passed))
                random.shuffle(passed)
                ds, passed = passed[:k], passed[k:]
            else:
                ds = [random.choice(nodes + ([nodes[0]] if kind == 's' else [10 ** 18]))]
                if kind == 's' and random.random() < 0.3:
                    ds = ['never-added']
            ops.append(('D', ds))
            try:
                ts.done(*ds)
            except ValueError:
                pass
        elif r < 0.9:
            ops.append(('I',))
        elif r < 0.95:
            ops.append(('A', nodes[0], []))
        else:
            ops.append(random.choice([('P',), ('S',)]))
    return ops


CASES = []


def add_case(kind, ops):
    CASES.append(('%s|%s' % (kind, encode_ops(kind, ops)), run(kind, ops)))


for i in range(1200):
    kind = 's' if i % 2 == 0 else 'i'
    nodes = pool(kind)
    acyclic = random.random() < 0.6
    g = rgraph(nodes, acyclic)
    if i % 4 < 2:
        ops = g + [('S',)]
        if random.random() < 0.1:
            ops.append(random.choice([('S',), ('G',), ('I',)]))
        add_case(kind, ops)
    else:
        add_case(kind, rdrive(kind, nodes, g))

# a big chain and a big random DAG (hash table growth)
big = ['n%d' % i for i in range(3000)]
add_case('s', [('A', big[i], [big[i - 1]] if i else []) for i in range(3000)]
         + [('S',)])
ints = list(range(2000))
dag = [('A', n, random.sample(ints[:n], min(n, 3))) for n in reversed(ints)]
add_case('i', dag + [('S',)])

# repr of str
for i in range(1500):
    cps = []
    for _ in range(random.randint(0, 4)):
        r = random.random()
        if r < 0.3:
            c = random.randint(0, 0x7f)
        elif r < 0.5:
            c = random.randint(0x80, 0x7ff)
        elif r < 0.8:
            c = random.randint(0x800, 0xffff)
        else:
            c = random.randint(0x10000, 0x10ffff)
        if 0xd800 <= c <= 0xdfff:
            c = 0x2028
        cps.append(chr(c))
    if i % 5 == 0:
        cps.append(random.choice(["'", '"', '\\']))
    s = ''.join(cps)
    CASES.append(('r|x' + s.encode('utf-8').hex(), repr(s)))


def lit(s, indent='    '):
    # non-ASCII is written as #nnn byte constants of its UTF-8 form
    pieces = []
    cur = ''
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
w('{ graphlib_goldens.inc - generated by src/graphlib_goldens.py\n'
  '  from CPython %d.%d.%d. Do not edit by hand.\n'
  '  GraphlibCases[i] is a script (see the generator) and\n'
  '  GraphlibExpected[i] its CPython result (UTF-8). }\n\n'
  % sys.version_info[:3])
w('const\n  GraphlibCaseCount = %d;\n' % n)
w('  GraphlibCases: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(c) for c, _ in CASES))
w('\n  );\n')
w('  GraphlibExpected: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(e) for _, e in CASES))
w('\n  );\n')
