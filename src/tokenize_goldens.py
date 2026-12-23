"""Goldens of units/fpc/Tokenize from CPython 3.12.13.

    /opt/py312/bin/python3.12 -u src/tokenize_goldens.py [-v]

The steps are those of netscript, "verb|argument|...", with the answer of
real CPython. Source text in an argument has the escapes of netscript
(\\n, \\t, \\r, \\\\, \\p for |, \\xNN).

    tokens|SRC     tokenize.generate_tokens over the lines of SRC (split
                   after each \\n): one line a token, TYPE|string|row,col|
                   row,col|line, then the error if one ends the tokens
    lines|L1|L2..  the same over the lines L1, L2, ... as readline gives
                   them, which need not end with a newline

In the answer a control character, '\\' and '|' are written \\xNN. An
error answers TokenError|msg|lineno,offset, or IndentationError (or
TabError)|msg|lineno,offset|text.

The sources are snippets of every kind of token and tokenizer error, and
fragments of the standard library, some broken at random (a fixed seed)."""

import glob
import json
import os
import random
import sys
import token
import tokenize

import netscript


def esc(s):
    """a source text as a netscript argument"""
    out = []
    for ch in s:
        if ch == '\\':
            out.append('\\\\')
        elif ch == '\n':
            out.append('\\n')
        elif ch == '\t':
            out.append('\\t')
        elif ch == '\r':
            out.append('\\r')
        elif ch == '|':
            out.append('\\p')
        elif ord(ch) < 32 or ord(ch) == 127:
            out.append('\\x%02x' % ord(ch))
        else:
            out.append(ch)
    return ''.join(out)


def aesc(s):
    """a field of the answer"""
    return ''.join('\\x%02X' % ord(c) if c < ' ' or c in '\\|' else c
                   for c in s)


def lines_of(src):
    parts, st = [], 0
    for i, c in enumerate(src):
        if c == '\n':
            parts.append(src[st:i + 1])
            st = i + 1
    if st < len(src):
        parts.append(src[st:])
    return parts


def run(parts):
    out = []
    try:
        for t in tokenize.generate_tokens(iter(parts).__next__):
            out.append('%s|%s|%d,%d|%d,%d|%s' % (
                tokenize.tok_name[t.type], aesc(t.string), t.start[0],
                t.start[1], t.end[0], t.end[1], aesc(t.line)))
    except tokenize.TokenError as e:
        out.append('TokenError|%s|%d,%d' % (aesc(e.args[0]), e.args[1][0],
                                            e.args[1][1]))
    except IndentationError as e:
        out.append('%s|%s|%d,%d|%s' % (type(e).__name__, aesc(e.msg),
                                       e.lineno, e.offset, aesc(e.text)))
    return '\n'.join(out)


def besc(b):
    """bytes as a netscript argument"""
    return ''.join(chr(c) if 32 <= c < 127 and c not in b'\\|' else
                   '\\x%02x' % c for c in b)


def blines_of(b):
    parts, st = [], 0
    for i, c in enumerate(b):
        if c == 10:
            parts.append(b[st:i + 1])
            st = i + 1
    if st < len(b):
        parts.append(b[st:])
    return parts


def from_json(spec):
    """tokens from [type, string, [row, col], [row, col], line] or
    [type, string]"""
    out = []
    for t in json.loads(spec):
        if len(t) == 2:
            out.append(tuple(t))
        else:
            out.append(tokenize.TokenInfo(t[0], t[1], tuple(t[2]),
                                          tuple(t[3]), t[4]))
    return out


def brun(filename, lines):
    out = []
    it = iter(lines)

    class Owner:
        name = filename

        def readline(self):
            return next(it)
    readline = Owner().readline if filename else it.__next__
    try:
        for t in tokenize.tokenize(readline):
            out.append('%s|%s|%d,%d|%d,%d|%s' % (
                tokenize.tok_name[t.type], aesc(t.string), t.start[0],
                t.start[1], t.end[0], t.end[1], aesc(t.line)))
    except tokenize.TokenError as e:
        out.append('TokenError|%s|%d,%d' % (aesc(e.args[0]), e.args[1][0],
                                            e.args[1][1]))
    except IndentationError as e:
        out.append('%s|%s|%d,%d|%s' % (type(e).__name__, aesc(e.msg),
                                       e.lineno, e.offset, aesc(e.text)))
    except SyntaxError as e:
        out.append('%s|%s' % (type(e).__name__, aesc(e.msg)))
    return '\n'.join(out)


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)

    def error(self, e):
        return '%s: %s' % (type(e).__name__, e)

    def do_tokens(self, src=''):
        return run(lines_of(src))

    def do_lines(self, *parts):
        return run(list(parts))

    def do_untok(self, src=''):
        toks = list(tokenize.generate_tokens(iter(lines_of(src)).__next__))
        full = tokenize.untokenize(toks)
        compat = tokenize.untokenize((t.type, t.string) for t in toks)
        return repr(full) + '\n' + repr(compat)

    def do_untokb(self, src=''):
        b = src.encode('utf-8', 'surrogateescape')
        toks = list(tokenize.tokenize(iter(blines_of(b)).__next__))
        full = tokenize.untokenize(toks)
        compat = tokenize.untokenize((t.type, t.string) for t in toks)
        return repr(full) + '\n' + repr(compat)

    def do_untokx(self, spec):
        return repr(tokenize.untokenize(from_json(spec)))

    def do_detect(self, filename='', *parts):
        it = iter([p.encode('utf-8', 'surrogateescape') for p in parts])

        class Owner:
            name = filename

            def readline(self):
                return next(it)
        readline = Owner().readline if filename else (lambda: next(it))
        enc, consumed = tokenize.detect_encoding(readline)
        return '%s %r' % (enc, consumed)

    def do_tokb(self, filename='', *parts):
        return brun(filename, [p.encode('utf-8', 'surrogateescape') for p in parts])

    def do_exact(self, src=''):
        toks = tokenize.generate_tokens(iter(lines_of(src)).__next__)
        return ' '.join(tokenize.tok_name[t.exact_type] for t in toks)

    def do_repr(self, src=''):
        toks = tokenize.generate_tokens(iter(lines_of(src)).__next__)
        return '\n'.join(repr(t) for t in toks)

    def do_tokname(self, n):
        n = int(n)
        return '%s %s %s %s' % (tokenize.tok_name[n], token.ISTERMINAL(n),
                                token.ISNONTERMINAL(n), token.ISEOF(n))


SNIPPETS = [
    '', '\n', 'x', 'x\n', 'x = 1', 'x = 1\n', '  x\n', '# c', '# c\n',
    'x  # c\n', '\n\n\nx\n', 'x\n   ', 'x\n\n', '\\\n', 'x \\\n  y\n',
    'def f(a):  # c\n    x = 1\n\n    # d\n    return (a +\n      1)\n',
    'if 1:\n    x\n# c\ny\n', 'if 1:\n  x\n\n', 'if 1:\n  if 2:\n    x\ny\n',
    'if 1:\n  if 2:\n    x\n  y\nz\n', 'if 1:\n\tx\n\ty\n',
    'if 1:\n        x\n\ty\n', 'if 1:\n\tx\n        y\n',
    'if 1:\n  x\n y\n', 'if 1:\n    x\n  # c\n    y\n', 'x\r\ny\r\n',
    'x = (\r\n1)\r\n', '# c\r\n', 'é = 1 # ü\n', 's = "ü" + "é"\n',
    '€ = "€€"; x = 1\n', '"""ü\né""" + x\n', 'αβγ.δ(ε)\n',
    '1 1.5 .5 1e3 1E+3 1e-3 1j 1.5J 0x1F 0o17 0b101 1_000 0_0 00 012\n',
    '1abc 0x1g 1if 1else\n', '1__0\n', '0x\n', '0o\n', '0b\n', '0o8\n',
    '0b2\n', '0o18\n', '0b12\n', '1e\n', '1e+\n', '1.e5 1..e\n', '0_\n',
    '1_\n', '1.5_\n', '0xf_\n', '...\n', '. . ..\n', 'a.b.c\n',
    '+ - * / // % ** @ << >> & | ^ ~ < > <= >= == != <>\n',
    '+= -= *= /= //= %= **= @= <<= >>= &= |= ^= := -> = ! :\n',
    '( ) [ ] { } , ; . $ ? `\n', 'x = \x01\n', 'x = \x7f\n', 'a\x00b\n',
    ')\n', '(]\n', 'x = (1,\n2)\n', 'x = (1,\n', '(\n', '((\n))\n',
    'x = [\n  1,  # c\n\n  2]\n', '{\n}\n',
    "'a' \"b\" '''c''' \"\"\"d\"\"\"\n", "b'x' r'\\d' u'u' br'x' Rb'x'\n",
    "rB'x' bR'x' F'x' rf'x' fR'x' Rf'{x}'\n", "'a\\'b' \"a\\\"b\"\n",
    "'a\\\nb'\n", '"""a\nb\nc""" x\n', "''\n", '""""""\n', "'''\n'''\n",
    '"abc\n', '"abc', "'''abc\n", "'''abc", '"""abc\ndef\n', 'x = "\n',
    'x = "a\\', 'f"abc"\n', 'f"a{b}c"\n', 'f"{a!r:>10}"\n', 'f"{a=}"\n',
    'f"{a = !s:{w}.{p}}"\n', 'f"{{x}}"\n', 'f"a{{"\n', 'f"}}b"\n',
    'f"{x:{{}}"\n', 'f"{f\'{x}\'}"\n', "f'''a\n{b\n}\nc'''\n",
    'f"{x\n}"\n', 'f"\\{x}"\n', 'rf"\\{x}"\n', 'f"\\N{BULLET} {x}"\n',
    'f"{x:\\n}"\n', 'f"{"\n', 'f"}"\n', 'f"{x"\n', 'f"abc\n', "f'''abc\n",
    'f"{x:{y:{z}}}"\n', 'f"{x:{y:{z:{w}}}}"\n', 'f"{a:=5}"\n',
    'f"{x # c\n}"\n', 'f"{x!r}"\n', 'f"" f"{1}" rf""\n', 'f"{lambda x: 1}"\n',
    'f"{x:%H:%M}"\n', 'f"{ {1: 2}[1] }"\n', 'f"{(lambda: 1)()}"\n',
    'f"{x}" "y" f"{z}"\n', 'u"x" f"{u}"\n', 'async def f():\n  await x\n',
    'async = 1\nawait = 2\n', 'def f():\n  return\n\n\n  # c\n',
    'class C:\n  def f(self): pass\n  x = 1\n', '@d\ndef f(): pass\n',
    'x = lambda: 1\n', '\x0cx = 1\n', 'if 1:\n \x0c x\n', '  \\\n  x\n',
    'if 1:\n  \\\n x\n', 'x = 1 \\ y\n', 'x \\', 'x = 1\n\\\n', 'x \\\ny\n',
    '\\', '\\x', 'x = 1;\n', 'x\n\x0c\ny\n', '\t\n', ' \t x\n',
    ''.join(' ' * i + 'if 1:\n' for i in range(99)) + ' ' * 99 + 'x\n',
    ''.join(' ' * i + 'if 1:\n' for i in range(100)) + ' ' * 100 + 'x\n',
    '(' * 199 + ')' * 199 + '\n', '(' * 201 + '\n',
    'match x:\n  case 1:\n    pass\n', 'type X = int\n', 'print(*a, **k)\n',
    'x: int = 5\n', 'a[1:2, ::3]\n', '# -*- coding: latin-1 -*-\nx\n',
    '#!/usr/bin/env python\n# c\n', 'x = """\n\n"""\n',
]

LINES = [
    ['def f():\n', '    return 1\n', ')\n'], ['def f():\n', '    return (1\n'],
    ['def f():\n', '    x=1\n', '  y=2\n'], ['def f():\n', '    s="""\n'],
    ['x = 1'], ['x = 1', 'y = 2\n'], ['a\nb\n', 'c\n'], ['(', ')'],
    ['  lambda x: (x,\n', '   2))\n', 'z\n'], ['"""a', 'b"""\n'],
    ['x\r\n', 'y'], ['', 'x\n'],
]

JUNK = ['(', ')', '[', ']', '{', '}', '"', "'", '"""', "'''", '\\', '\\\n',
        '\t', '  ', '\n', '#', 'f"', 'f"{', '}', '0x', '1_', '0b2', '0o9',
        '1e', '\r\n', '$', '\x01', 'é', ':', '!', '=', 'f"{a:', "f'''"]


def fragments(seed, n):
    rnd = random.Random(seed)
    lib = os.path.dirname(os.__file__)
    files = sorted(glob.glob(os.path.join(lib, '*.py')))
    srcs = [open(f, encoding='utf-8').read() for f in files]
    out = []
    while len(out) < n:
        s = rnd.choice(srcs)
        L = s.split('\n')
        i = rnd.randrange(len(L))
        frag = '\n'.join(L[i:i + rnd.randint(1, 12)])
        if rnd.random() < 0.7:
            frag += '\n'
        for _ in range(rnd.randint(0, 3)):
            p = rnd.randint(0, len(frag))
            m = rnd.random()
            if m < 0.5:
                frag = frag[:p] + rnd.choice(JUNK) + frag[p:]
            elif m < 0.8:
                frag = frag[:p] + frag[p + rnd.randint(1, 5):]
            else:
                frag = frag[:p]
        try:
            list(tokenize.generate_tokens(iter(lines_of(frag)).__next__))
        except (tokenize.TokenError, IndentationError):
            pass
        except Exception:
            continue  # CPython's own failures (SystemError)
        out.append(frag)
    return out


def tokenizes(s):
    try:
        list(tokenize.generate_tokens(iter(lines_of(s)).__next__))
        return True
    except Exception:
        return False


def btokenizes(b):
    try:
        list(tokenize.tokenize(iter(blines_of(b)).__next__))
        return True
    except Exception:
        return False


# sources for untokenize beyond the snippets: continuations, indents,
# f-string braces, consecutive strings
UNTOK = [
    'x = 1 \\\n  + 2\n', 'x = 1 \\\r\n  + 2\r\n', 'x = (1 \\\n\\\n 2)\n',
    'if 1:\n    x = 1\n    if 2:\n        y\n    z\n', 'if 1:\n\tx\n\ty\n',
    'f"{{x}}"\n', 'f"a{{b}}c{d}e"\n', 'f"\\N{BULLET}{x}"\n',
    'f"\\\\N{x}"\n', "f'''{{\n}}{x}'''\n", 'f"{x:{{y}}}"\n',
    'f"{{" f"}}"\n', '"a" "b" f"c" f"d" "e"\n', 'f"{ {1:2} }"\n',
    'x = 1  # c\n# d\n\n', 'def f(a,\n      b):\n    pass\n',
    'é = "ü"  \\\n  + "€"\n', 'x = \\\n\\\n  1\n',
    'class C:\n  def f(self):\n    return 1\n\n  x = 2\n',
    'x\n\x0c\ny\n', 'a = [\n  1,\n  2,\n]\n', 'f"{x}" "{y}"\n',
    'rf"\\{x}{{"\n', 'f"{x!r}{y=}"\n', 'x = 1 \t\\\n  2\n',
    'x = "\xa0" \\\n 1\n', 'f"{{\n"\n', "f'''a{{\nb}}{c}\nd'''\n",
]

# token sequences made by hand: [type, string] for compat mode, or
# [type, string, [row, col], [row, col], line]
UNTOKX = [
    [[1, 'x'], [54, '='], [2, '1'], [4, '\n']],
    [[1, 'if'], [2, '1'], [55, ':'], [4, '\n'], [5, '    '], [1, 'x'],
     [4, '\n'], [6, ''], [1, 'y'], [4, '\n'], [0, '']],
    [[3, "'a'"], [3, "'b'"], [61, "f'"], [63, "'"], [3, "'c'"]],
    [[61, "f'"], [55, '{'], [55, '{'], [1, 'x'], [55, '}'], [55, '}'],
     [63, "'"]],
    [[61, "f'"], [62, 'a{b}c'], [63, "'"]],
    [[4, '\n'], [5, '  '], [1, 'x'], [4, '\n']],
    [[67, 'utf-8'], [1, 'x'], [4, '\n']],
    [[67, 'latin-1'], [3, "'\xe9'"], [4, '\n']],
    [[67, 'ascii'], [3, "'\xe9'"], [4, '\n']],
    [[6, '']], [[1, 'x'], [6, '']],
    [[1, 'x', [1, 0], [1, 1], 'x y\n'], [1, 'y', [1, 2], [1, 3], 'x y\n']],
    [[1, 'x', [1, 5], [1, 6], ''], [1, 'y', [1, 2], [1, 3], '']],
    [[1, 'x', [2, 0], [2, 1], ''], [1, 'y', [1, 0], [1, 1], '']],
    [[1, 'x', [1, 0], [1, 1], 'x \\\n'], [1, 'y', [3, 4], [3, 5], '']],
    [[1, 'x', [1, 0], [1, 1], 'x\t\\\r\n'], [1, 'y', [2, 0], [2, 1], '']],
    [[6, '', [1, 0], [1, 0], '']],
    [[67, 'utf-8', [0, 0], [0, 0], ''], [1, 'x', [1, 0], [1, 1], 'x\n'],
     [0, '', [2, 0], [2, 0], '']],
    [[62, '{x', [1, 2], [1, 4], '']],
    [[62, '\\N{x}', [1, 2], [1, 8], '']],
    [[62, 'a{\nb}}', [1, 2], [2, 3], '']],
    [[5, ' ', [1, 0], [1, 1], ''], [1, 'x', [1, 1], [1, 2], 'x\n'],
     [4, '\n', [1, 2], [1, 3], ''], [1, 'y', [2, 0], [2, 1], '']],
    [[5, '  ', [1, 0], [1, 2], ''], [4, '\n', [1, 2], [1, 3], ''],
     [1, 'y', [2, 4], [2, 5], '']],
    [[5, '  ', [1, 0], [1, 2], ''], [4, '\n', [1, 2], [1, 3], ''],
     [1, 'y', [2, 1], [2, 2], '']],
    [],
]

BYTES_SRC = [
    b'', b'x = 1\n', b'\xef\xbb\xbfx = 1\n', b'# coding: latin-1\nx = "\xe9"\n',
    b'#!/usr/bin/python\n# -*- coding: iso-8859-15 -*-\ns = "\xa4"\n',
    b'# vim: set fileencoding=cp1252 :\nx = "\x80"\n',
    b'\n# coding=utf-8\nx = 1\n', b'x = 1\n# coding: latin-1\n',
    b'\n\n# coding: latin-1\n', b'# coding: ascii\nx = "\xe9"\n',
    b'x = "\xc3\xa9"\n', b'x = "\xff"\n', b'# c\nx = "\xff"\n',
    b'\xef\xbb\xbf# coding: utf-8\nx\n', b'\xef\xbb\xbf# coding: latin-1\n',
    b'# coding: nope\n', b'# coding: UTF_8\n\xc3\xa9 = 1\n',
    b'# coding: Latin_1-foo\n', b'#coding:utf-8-variant\n',
    b'  \t# coding: latin1\n', b'x # coding: latin-1\n',
    b'\x0c# coding: latin-1\n', b'if 1:\n  x = (1,\n', b'"""abc\n',
    b'\xef\xbb\xbf', b'\r\n# coding: latin-1\r\n',
    b'# \xff\n# coding: latin-1\n', b'# coding: latin-1\n\xff\xfe = 1\n',
    b'x = 1', b'def f():\n\tpass\n        x\n',
]

DETECT = [
    ('', []), ('', [b'']), ('', [b'x = 1\n']), ('', [b'\xef\xbb\xbf']),
    ('', [b'\xef\xbb\xbfx\n']), ('', [b'# coding: latin-1\n', b'x\n']),
    ('', [b'\n', b'# coding: latin-1\n']), ('', [b'#\n', b'#\n']),
    ('', [b'\n', b'']), ('', [b'\xff\n']), ('m.py', [b'\xff\n']),
    ('m.py', [b'# coding: nope\n']),
    ('m.py', [b'\xef\xbb\xbf# coding: latin-1\n']),
    ('', [b'\xef\xbb\xbf# coding: utf-8\n']),
    ('', [b'\xef\xbb\xbf\n', b'# coding: latin-1\n']),
    ('', [b'# coding: utf8\n']), ('', [b'# coding: utf-8-mac\n']),
    ('', [b'# coding: ISO_8859_1\n']), ('', [b'# coding: iso-latin-1-x\n']),
    ('', [b'# coding: cp1252\n']), ('', [b'# coding: koi8-r\n']),
    ('', [b'# codingx latin-1\n']), ('', [b'# coding:latin-1\n']),
    ('', [b'# coding=  \tlatin-1\n']), ('', [b'# coding: \n']),
    ('', [b'#!python\n', b'# coding: latin-1\n', b'x\n']),
    ('', [b'x\n', b'# coding: latin-1\n']), ('', [b'\r\n', b'\xff\n']),
    ('', [b'\n', b'\xff\n']), ('', [b'\t\x0c\n', b'# -*- coding: euc-jp -*-\n']),
]

EXACT = [
    'x = (1 + 2) ** 3 // 4\n', 'a.b[c] -> d := e != f @= g\n',
    '... ! ~ ^= <<= >>= **= //= %= &= |=\n', 'f"{x!r:>{w}}"\n',
    'é = "ü"\n', 'if 1:\n\tx\n', 'x = """a\nb"""\n', "x = '\\'\"'\n",
]


def build():
    out = []

    def title(t):
        out.append('= ' + t)

    def step(*parts):
        out.append('|'.join(parts))

    title('tokens: every kind of token and tokenizer error')
    for s in SNIPPETS:
        step('tokens', esc(s))
    title('tokens: lines that readline gives')
    for parts in LINES:
        step('lines', *[esc(p) for p in parts])
    title('tokens: standard-library fragments, some broken')
    for s in fragments(12, 500):
        step('tokens', esc(s))
    title('untokenize: full and compat mode')
    for s in [s for s in SNIPPETS if tokenizes(s)] + UNTOK:
        step('untok', esc(s))
    for s in [f for f in fragments(13, 600) if tokenizes(f)][:250]:
        step('untok', esc(s))
    title('untokenize: tokens that tokenize() gave from bytes')
    for b in BYTES_SRC:
        if btokenizes(b):
            step('untokb', besc(b))
    title('untokenize: tokens made by hand')
    for spec in UNTOKX:
        step('untokx', esc(json.dumps(spec)))
    title('detect_encoding')
    for fn, lines in DETECT:
        step('detect', fn, *[besc(x) for x in lines])
    title('tokenize over bytes')
    for b in BYTES_SRC:
        step('tokb', '', *[besc(x) for x in blines_of(b)])
    for fn, lines in DETECT:
        step('tokb', fn, *[besc(x) for x in lines])
    title('exact_type and repr of TokenInfo')
    for s in EXACT:
        step('exact', esc(s))
        step('repr', esc(s))
    title('token')
    for n in range(68):
        step('tokname', str(n))
    return '\n'.join(out) + '\n'


if __name__ == '__main__':
    netscript.generate('Tokenize', Runner(), build())
