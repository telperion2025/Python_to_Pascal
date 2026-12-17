#!/usr/bin/env python3.12
"""Generate units/fpc/TextWrap/textwrap_goldens.inc from CPython 3.12.

    python3.12 -I src/textwrap_goldens.py \
        > units/fpc/TextWrap/textwrap_goldens.inc

Every expected value is recorded from the textwrap module of the
interpreter running this script (the committed file comes from
CPython 3.12.13, the 3.12 branch tip).

A case is 'op|config|text' or 'op|text|...'. A string field is 'x' +
the hex of its UTF-8 bytes. A config is twelve ','-separated fields:
width, initial_indent, subsequent_indent, expand_tabs,
replace_whitespace, fix_sentence_endings, break_long_words,
drop_whitespace, break_on_hyphens, tabsize, max_lines ('-' for None),
placeholder (booleans 0/1). The expected value is the result as
json.dumps(..., separators=(',', ':')) or 'E:<ExceptionName>:<message>'.

Ops:
    wrap C T      TextWrapper(**C).wrap(T)
    fill C T      TextWrapper(**C).fill(T)
    chunks C T    TextWrapper(**C)._split_chunks(T)
    shorten C T   shorten(T, **C without max_lines)
    dedent T      dedent(T)
    indent T P    indent(T, P)
"""

import json
import random
import sys
import textwrap

assert sys.version_info[:2] == (3, 12), sys.version

KEYS = ['width', 'initial_indent', 'subsequent_indent', 'expand_tabs',
        'replace_whitespace', 'fix_sentence_endings', 'break_long_words',
        'drop_whitespace', 'break_on_hyphens', 'tabsize', 'max_lines',
        'placeholder']
STRS = {'initial_indent', 'subsequent_indent', 'placeholder'}


def x(s):
    return 'x' + s.encode('utf-8').hex()


def unx(f):
    return bytes.fromhex(f[1:]).decode('utf-8')


def enc_cfg(c):
    out = []
    for k in KEYS:
        v = c[k]
        if k in STRS:
            out.append(x(v))
        elif v is None:
            out.append('-')
        else:
            out.append(str(int(v)))
    return ','.join(out)


def dec_cfg(f):
    c = {}
    for k, v in zip(KEYS, f.split(',')):
        if k in STRS:
            c[k] = unx(v)
        elif v == '-':
            c[k] = None
        elif k in ('width', 'tabsize', 'max_lines'):
            c[k] = int(v)
        else:
            c[k] = bool(int(v))
    return c


def run(case):
    f = case.split('|')
    op = f[0]
    try:
        if op in ('wrap', 'fill', 'chunks', 'shorten'):
            c = dec_cfg(f[1])
            t = unx(f[2])
            if op == 'shorten':
                width = c.pop('width')
                c.pop('max_lines')
                r = textwrap.shorten(t, width, **c)
            else:
                w = textwrap.TextWrapper(**c)
                r = {'wrap': w.wrap, 'fill': w.fill,
                     'chunks': w._split_chunks}[op](t)
        elif op == 'dedent':
            r = textwrap.dedent(unx(f[1]))
        elif op == 'indent':
            r = textwrap.indent(unx(f[1]), unx(f[2]))
        else:
            raise AssertionError(op)
    except ValueError as e:
        return 'E:%s:%s' % (type(e).__name__, e)
    return json.dumps(r, separators=(',', ':'))


CASES = []


def add(*parts):
    CASES.append('|'.join(str(p) for p in parts))


def cfg(**kw):
    c = dict(width=70, initial_indent='', subsequent_indent='',
             expand_tabs=True, replace_whitespace=True,
             fix_sentence_endings=False, break_long_words=True,
             drop_whitespace=True, break_on_hyphens=True, tabsize=8,
             max_lines=None, placeholder=' [...]')
    c.update(kw)
    return enc_cfg(c)


rng = random.Random(20261216)

PIECES = [
    'the', 'quick', 'brown', 'fox', 'jumped', 'over', 'lazy', 'dog',
    'Hello', 'there.', 'end!', 'ok?', '"quoted."', "it's", 'e.g.', 'Mr.',
    'well-known', 'state-of-the-art', 'a-b', 'x-1', '1-2', 'ab-cd-ef',
    'a--b', 'word--', '--option', 'foo---bar', 'how--now', '-', '--', '---',
    'caf\u00e9', 'na\u00efve', 'stra\u00dfe', '\u00fcber-cool', 'r\u00e9sum\u00e9',
    '\u0663\u0664', 'x\u00b2-y\u00b2', '\u4e2d\u6587', '\u65e5\u672c-\u8a9e',
    'e\u0301t\u0301', '\u0430\u0431-\u0432\u0433', '\U0001d400\U0001d401',
    'under_score', 'a_-b', '&amp;', 'one,two', 'a.b-c',
    'supercalifragilisticexpialidocious', 'antidisestablishmentarianism',
    'aaaaaaaaaa-bbbbbbbbbb-cccccccccc', '----------',
]
SEPS = [' ', ' ', ' ', '  ', '\t', '\n', ' \n ', '\r', '\x0b', '\x0c',
        '\u00a0', '\u3000', '\u2003', '\x85', '\u2028', ' \t ']


def rtext():
    n = rng.randint(0, 14)
    out = []
    for i in range(n):
        if i:
            out.append(rng.choice(SEPS))
        out.append(rng.choice(PIECES))
    s = ''.join(out)
    if rng.random() < 0.2:
        s = rng.choice(SEPS) + s
    if rng.random() < 0.2:
        s = s + rng.choice(SEPS)
    return s


def rcfg(maxlines=True):
    # CPython 3.12 does not always terminate when an indent is at least
    # as wide as width (the line width goes to zero or below), so the
    # random configurations keep both indents narrower than width.
    while True:
        width = rng.choice([1, 2, 3, 5, 7, 10, 12, 15, 20, 30, 40, 70])
        ii = rng.choice(['', '', '  ', '* ', '\u2022 ', '>>>>'])
        si = rng.choice(['', '', '    ', '  ', '| '])
        if max(len(ii), len(si)) < width:
            break
    return cfg(
        width=width,
        initial_indent=ii,
        subsequent_indent=si,
        expand_tabs=rng.random() < 0.8,
        replace_whitespace=rng.random() < 0.8,
        fix_sentence_endings=rng.random() < 0.3,
        break_long_words=rng.random() < 0.8,
        drop_whitespace=rng.random() < 0.8,
        break_on_hyphens=rng.random() < 0.8,
        tabsize=rng.choice([8, 8, 4, 1, 0, -1]),
        max_lines=(rng.choice([None, None, None, 1, 2, 3, 0])
                   if maxlines else None),
        placeholder=rng.choice([' [...]', ' [...]', '...', ' \u2026', '',
                                '  [more]  ']))


# documentation and hand-picked cases
for t in ['Hello there, how are you this fine day?  I\'m glad to hear it!',
          'This is a sentence. This is another one! Wait? "Yes." ok',
          'Look, goof-ball -- use the -b option!',
          'this-is-a-useful-feature-for-reformatting-posts-from-tim-peters\'ly',
          'Python 1.0.0 was released on 1994-01-26.  Python 1.0.1 was\n'
          'released on 1994-02-15.',
          'and then--bam!--he was gone', 'ab--cd', 'ab--', '--ab', 'a -- b',
          'x' * 30, '-' * 30, 'aa-' * 10, '\tindented\ttext\there',
          'Hello world!', '', ' ', '\n\n', 'caf\u00e9 au lait na\u00efvement',
          '\u0663\u0664-\u0665\u0666 x\u00b2-y\u00b2 \u0430\u0431-\u0432\u0433']:
    for w in (5, 10, 12, 20, 40):
        add('chunks', cfg(width=w), x(t))
        add('wrap', cfg(width=w), x(t))
        add('wrap', cfg(width=w, break_on_hyphens=False), x(t))
        add('fill', cfg(width=w, fix_sentence_endings=True), x(t))
    add('shorten', cfg(width=12), x(t))
    add('shorten', cfg(width=40, placeholder='...'), x(t))
for w in (0, -3):
    add('wrap', cfg(width=w), x('abc'))
add('wrap', cfg(width=5, max_lines=1, placeholder=' [......]'), x('a b c d'))
add('wrap', cfg(width=10, max_lines=2, subsequent_indent='12345678',
                placeholder=' [...]'), x('a b c d'))
add('shorten', cfg(width=3), x('hello world'))

for _ in range(1500):
    t = rtext()
    c = rcfg()
    add(rng.choice(['wrap', 'wrap', 'fill', 'chunks']), c, x(t))
for _ in range(300):
    add('shorten', rcfg(False), x(rtext()))

# dedent / indent
DD = [' ', '  ', '\t', ' \t', '\t ', '    ']
for t in ['', 'Hello there.\n  This is indented.', '  a\n  b\n',
          '  a\n\n  b\n', '  a\n \n  b', '\ta\n  b', '  a\n\tb',
          '  \t a\n  \t b', ' a\r\n b\r\n', '   \n  x', 'x\n  y',
          '  def foo():\n      while 1:\n          return foo\n',
          '\u00a0 a\n\u00a0 b', '  a\x0c\n  b']:
    add('dedent', x(t))
for _ in range(200):
    lines = []
    for _ in range(rng.randint(0, 6)):
        lines.append(rng.choice(DD + ['']) * rng.randint(0, 2) +
                     rng.choice(['x', 'yy z', '', '#', ' ', '\t', '\r',
                                 '\u00e9']))
    add('dedent', x(rng.choice(['\n', '\r\n']).join(lines) +
                    rng.choice(['', '\n'])))
for t in ['', 'a\nb\n', 'a\n\nb', '  \nx', 'a\r\nb\rc\x0bd\x0ce\x1cf\x1dg'
          '\x1eh\x85i\u2028j\u2029k', '\u00a0\n\u3000\nz', 'end']:
    for p in ('  ', '> ', '\u2022'):
        add('indent', x(t), x(p))
for _ in range(100):
    parts = [rng.choice(['a', ' ', '', '\t', 'b c', '\u00a0', '\u3000'])
             + rng.choice(['\n', '\r\n', '\r', '\x0b', '\x85', '\u2028', ''])
             for _ in range(rng.randint(0, 6))]
    add('indent', x(''.join(parts)), x(rng.choice(['  ', '+', ''])))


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
w('{ textwrap_goldens.inc - generated by src/textwrap_goldens.py\n'
  '  from CPython %d.%d.%d. Do not edit by hand.\n'
  '  TextWrapCases[i] is an operation (see the generator) and\n'
  '  TextWrapExpected[i] its CPython result as compact JSON or\n'
  '  E:<Exception>:<message>. }\n\n' % sys.version_info[:3])
w('const\n  TextWrapCaseCount = %d;\n' % n)
w('  TextWrapCases: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(c) for c, _ in results))
w('\n  );\n')
w('  TextWrapExpected: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(e) for _, e in results))
w('\n  );\n')
