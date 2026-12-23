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
import os
import random
import sys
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


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)

    def do_tokens(self, src=''):
        return run(lines_of(src))

    def do_lines(self, *parts):
        return run(list(parts))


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
    return '\n'.join(out) + '\n'


if __name__ == '__main__':
    netscript.generate('Tokenize', Runner(), build())
