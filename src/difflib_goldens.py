#!/usr/bin/env python3.12
"""Generate units/fpc/DiffLib/difflib_goldens.inc from CPython 3.12.

    python3.12 -I src/difflib_goldens.py \
        > units/fpc/DiffLib/difflib_goldens.inc

Every expected value is recorded from the difflib module of the
interpreter running this script (the committed file comes from
CPython 3.12.13, the 3.12 branch tip).

A case is 'op|field|field...'. A string field is 'x' + the hex of its
UTF-8 bytes; a list field is its string fields joined with ',' ('-'
for an empty list); integers are decimal; a junk field is 'N' (None),
'L' (IS_LINE_JUNK) or 'C' (IS_CHARACTER_JUNK). The expected value is
the result as json.dumps(..., separators=(',', ':')) (ASCII, \\u
escapes) or 'E:<ExceptionName>:<message>'.

Ops:
    ndiff A B LJ CJ                list(ndiff(A, B, LJ, CJ))
    restore D W                    list(restore(D, W))
    unified A B ff tf fd td n lt   list(unified_diff(...))
    context A B ff tf fd td n lt   list(context_diff(...))
    table tab wrap LJ CJ A B fd td ctx n
                                   HtmlDiff(tab, wrap or None, LJ, CJ)
                                   .make_table(A, B, fd, td, ctx, n)
    file  tab wrap LJ CJ A B fd td ctx n charset
                                   .make_file(..., charset=charset)
    table2 A B                     two make_table calls on one instance,
                                   joined with '|' (anchor prefixes)
    sm S1 S2 CJ autojunk           SequenceMatcher(CJ, S1, S2, autojunk)
                                   over str (characters): [ratio,
                                   quick_ratio, real_quick_ratio,
                                   opcodes, matching blocks]
    close W P n cutoff             get_close_matches(W, P, n, cutoff/100)
    linejunk S                     IS_LINE_JUNK(S)
    charjunk S                     IS_CHARACTER_JUNK(S)
HtmlDiff._default_prefix is reset to 0 before every case.
"""

import difflib
import json
import random
import sys

assert sys.version_info[:2] == (3, 12), sys.version

JUNK = {'N': None, 'L': difflib.IS_LINE_JUNK, 'C': difflib.IS_CHARACTER_JUNK}


def x(s):
    return 'x' + s.encode('utf-8').hex()


def unx(f):
    return bytes.fromhex(f[1:]).decode('utf-8')


def xl(lst):
    return ','.join(x(s) for s in lst) or '-'


def unxl(f):
    return [] if f == '-' else [unx(s) for s in f.split(',')]


def run(case):
    f = case.split('|')
    op = f[0]
    difflib.HtmlDiff._default_prefix = 0
    try:
        if op == 'ndiff':
            r = list(difflib.ndiff(unxl(f[1]), unxl(f[2]), JUNK[f[3]],
                                   JUNK[f[4]]))
        elif op == 'restore':
            r = list(difflib.restore(unxl(f[1]), int(f[2])))
        elif op in ('unified', 'context'):
            fn = difflib.unified_diff if op == 'unified' else \
                difflib.context_diff
            r = list(fn(unxl(f[1]), unxl(f[2]), unx(f[3]), unx(f[4]),
                        unx(f[5]), unx(f[6]), int(f[7]), unx(f[8])))
        elif op in ('table', 'file'):
            h = difflib.HtmlDiff(int(f[1]), int(f[2]) or None, JUNK[f[3]],
                                 JUNK[f[4]])
            args = (unxl(f[5]), unxl(f[6]), unx(f[7]), unx(f[8]),
                    bool(int(f[9])), int(f[10]))
            if op == 'table':
                r = h.make_table(*args)
            else:
                r = h.make_file(*args, charset=unx(f[11]))
        elif op == 'table2':
            h = difflib.HtmlDiff()
            a, b = unxl(f[1]), unxl(f[2])
            r = h.make_table(a, b) + '|' + h.make_table(b, a, context=True)
        elif op == 'sm':
            s = difflib.SequenceMatcher(JUNK[f[3]], unx(f[1]), unx(f[2]),
                                        bool(int(f[4])))
            r = [s.ratio(), s.quick_ratio(), s.real_quick_ratio(),
                 s.get_opcodes(), [list(m) for m in s.get_matching_blocks()]]
        elif op == 'close':
            r = difflib.get_close_matches(unx(f[1]), unxl(f[2]), int(f[3]),
                                          int(f[4]) / 100)
        elif op == 'linejunk':
            r = difflib.IS_LINE_JUNK(unx(f[1]))
        elif op == 'charjunk':
            r = difflib.IS_CHARACTER_JUNK(unx(f[1]))
        else:
            raise AssertionError(op)
    except (ValueError, LookupError) as e:
        return 'E:%s:%s' % (type(e).__name__, e)
    return json.dumps(r, separators=(',', ':'))


CASES = []


def add(*parts):
    CASES.append('|'.join(str(p) for p in parts))


rng = random.Random(20261216)
WORDS = ['one', 'two', 'three', 'four', 'tree', 'emu', 'ore', 'abcd',
         'abcf', 'print(x)', 'return y', '# note', '', '  ', '\t', 'x = 1',
         'x = 2', 'café', 'naïve', '€ 5', 'smile \U0001f600',
         'end']
CHARS = 'abcdefghij  \t#()=.,é€'


def rline():
    r = rng.random()
    if r < 0.5:
        s = ' '.join(rng.choice(WORDS) for _ in range(rng.randint(0, 4)))
    else:
        s = ''.join(rng.choice(CHARS) for _ in range(rng.randint(0, 20)))
    return s


def mutate(line):
    c = list(line)
    for _ in range(rng.randint(0, 3)):
        k = rng.random()
        if k < 0.4 and c:
            c[rng.randrange(len(c))] = rng.choice(CHARS)
        elif k < 0.7:
            c.insert(rng.randint(0, len(c)), rng.choice(CHARS))
        elif c:
            del c[rng.randrange(len(c))]
    return ''.join(c)


def rlines(nl):
    n = rng.randint(0, 10)
    ls = [rline() for _ in range(n)]
    return [s + '\n' for s in ls] if nl else ls


def rpair(nl=True):
    a = rlines(nl)
    b = []
    for line in a:
        k = rng.random()
        if k < 0.45:
            b.append(line)
        elif k < 0.75:
            m = mutate(line.rstrip('\n'))
            b.append(m + '\n' if nl and line.endswith('\n') else m)
        elif k < 0.85:
            pass
        else:
            b.append(line)
            extra = rline()
            b.append(extra + '\n' if nl else extra)
    if rng.random() < 0.3:
        rng.shuffle(b)
    return a, b


# documentation examples
doc_a = ['one\n', 'two\n', 'three\n']
doc_b = ['ore\n', 'tree\n', 'emu\n']
for lj in 'NL':
    for cj in 'NC':
        add('ndiff', xl(doc_a), xl(doc_b), lj, cj)
delta = list(difflib.ndiff(doc_a, doc_b))
for w in (1, 2, 0, 3, -1):
    add('restore', xl(delta), w)
t1 = '  1. Beautiful is better than ugly.\n  2. Explicit is better than ' \
     'implicit.\n  3. Simple is better than complex.\n  4. Complex is ' \
     'better than complicated.\n'.splitlines(keepends=True)
t2 = '  1. Beautiful is better than ugly.\n  3.   Simple is better than ' \
     'complex.\n  4. Complicated is better than complex.\n  5. Flat is ' \
     'better than nested.\n'.splitlines(keepends=True)
for lj in 'NL':
    for cj in 'NC':
        add('ndiff', xl(t1), xl(t2), lj, cj)
add('ndiff', '-', '-', 'N', 'C')
add('ndiff', xl(['a\n']), '-', 'N', 'C')
add('ndiff', '-', xl(['a\n']), 'N', 'C')
add('ndiff', xl(['\tabc\n', '  x y\n']), xl(['\tabd\n', '  x  y\n']), 'N', 'C')

for _ in range(500):
    a, b = rpair(rng.random() < 0.8)
    add('ndiff', xl(a), xl(b), rng.choice('NNL'), rng.choice('CCN'))
for _ in range(80):
    a, b = rpair()
    d = list(difflib.ndiff(a, b))
    add('restore', xl(d), rng.choice((1, 2)))

for op in ('unified', 'context'):
    add(op, xl(doc_a), xl(doc_b), x('Original'), x('Current'),
        x('2005-01-26 23:30:50'), x('2010-04-02 10:20:52'), 3, x('\n'))
    add(op, xl(['one', 'two', 'three', 'four']),
        xl(['zero', 'one', 'tree', 'four']), x('Original'), x('Current'),
        x(''), x(''), 3, x(''))
    add(op, '-', '-', x('a'), x('b'), x(''), x(''), 3, x('\n'))
    add(op, xl(['a\n']), xl(['a\n']), x('a'), x('b'), x(''), x(''), 3,
        x('\n'))
    for _ in range(150):
        a, b = rpair()
        add(op, xl(a), xl(b), x(rng.choice(['', 'a.txt', 'café'])),
            x(rng.choice(['', 'b.txt'])), x(rng.choice(['', 'today'])),
            x(rng.choice(['', 'now'])), rng.randint(0, 4),
            x(rng.choice(['\n', '', '\r\n'])))

# HtmlDiff
for ctx in (0, 1):
    add('table', 8, 0, 'N', 'C', xl(t1), xl(t2), x('from'), x('to'), ctx, 5)
    add('table', 8, 0, 'N', 'C', '-', '-', x(''), x(''), ctx, 5)
    add('table', 8, 0, 'N', 'C', xl(['same\n']), xl(['same\n']), x(''),
        x(''), ctx, 5)
for _ in range(120):
    a, b = rpair(rng.random() < 0.5)
    add('table', rng.choice([8, 4, 1, 0]), rng.choice([0, 0, 5, 10, 20]),
        rng.choice('NNL'), rng.choice('CCN'), xl(a), xl(b),
        x(rng.choice(['', 'from <a>'])), x(rng.choice(['', 'to & b'])),
        rng.randint(0, 1), rng.randint(0, 3))
for _ in range(10):
    a, b = rpair()
    add('table', 8, 0, 'N', 'C', xl(a * 3), xl(b * 3), x(''), x(''), 1,
        rng.randint(0, 2))
for charset in ('utf-8', 'ascii', 'latin-1', 'nonesuch'):
    add('file', 8, 0, 'N', 'C', xl(['café €\n', 'b\n']),
        xl(['cafe €\n', 'b\n']), x('A'), x('B'), 0, 5, x(charset))
add('file', 8, 12, 'N', 'C', xl(t1), xl(t2), x(''), x(''), 1, 1,
    x('utf-8'))
for _ in range(5):
    a, b = rpair()
    add('table2', xl(a), xl(b))

# SequenceMatcher over characters, close matches, junk predicates
for _ in range(200):
    s1 = rline()
    s2 = mutate(s1) if rng.random() < 0.7 else rline()
    add('sm', x(s1), x(s2), rng.choice('NC'), rng.randint(0, 1))
long_a = ''.join(rng.choice('abé') for _ in range(260))
long_b = ''.join(rng.choice('abé') for _ in range(250))
add('sm', x(long_a), x(long_b), 'N', 1)
add('sm', x(long_a), x(long_b), 'N', 0)
for word, poss in (('appel', ['ape', 'apple', 'peach', 'puppy']),
                   ('wheel', ['while', 'when', 'wheels']),
                   ('café', ['cafe', 'cafè', 'cafés', 'coffee']),
                   ('', ['', 'a'])):
    for n, c in ((3, 60), (1, 60), (5, 0), (2, 100), (0, 60), (3, 101),
                 (3, -10)):
        add('close', x(word), xl(poss), n, c)
for s in ['', '\n', ' \n', '#', '  #  \n', '# x', 'x', '\t#\t', ' #',
          ' \n', '#\n\n', ' # \x1c', '\x85', 'a\n']:
    add('linejunk', x(s))
for s in ['', ' ', '\t', ' \t', 'a', '\n', ' ']:
    add('charjunk', x(s))


# ---- emit -------------------------------------------------------------

def lit(s, indent='    '):
    assert all(32 <= ord(c) < 127 for c in s), s
    s = s.replace("'", "''")
    if not s:
        return "''"
    chunks = [s[i:i + 200] for i in range(0, len(s), 200)]
    return (" +\n" + indent).join("'%s'" % c for c in chunks)


results = [(c, run(c)) for c in CASES]
n = len(results)
w = sys.stdout.write
w('{ difflib_goldens.inc - generated by src/difflib_goldens.py\n'
  '  from CPython %d.%d.%d. Do not edit by hand.\n'
  '  DiffLibCases[i] is an operation (see the generator) and\n'
  '  DiffLibExpected[i] its CPython result as compact JSON or\n'
  '  E:<Exception>:<message>. }\n\n' % sys.version_info[:3])
w('const\n  DiffLibCaseCount = %d;\n' % n)
w('  DiffLibCases: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(c) for c, _ in results))
w('\n  );\n')
w('  DiffLibExpected: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(e) for _, e in results))
w('\n  );\n')
