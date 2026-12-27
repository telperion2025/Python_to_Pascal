"""Goldens of units/fpc/Code from CPython 3.12.13.

    /opt/py312/bin/python3.12 -u src/code_goldens.py [-v]

The steps are those of netscript, "verb|argument|...", with the answer of
real CPython. Source text in an argument has the escapes of netscript
(\\n, \\t, \\r, \\\\, \\p for |, \\xNN).

    compile|MODE|FLAGS|SRC   compile(SRC, '<i>', MODE, FLAGS, True): 'code'
                             and the __future__ bits of co_flags
    command|SYMBOL|SRC       codeop.compile_command(SRC, '<i>', SYMBOL):
                             None, or 'code' and the bits
    compiler|SYMBOL|SRC...   one codeop.CommandCompiler for each SRC in
                             turn; the answers, then the flags it keeps
    runsource|SYMBOL|SRC     InteractiveInterpreter().runsource(SRC,
                             '<input>', SYMBOL): what it wrote, then the
                             result
    console|BANNER|EXIT|IN   InteractiveConsole().interact(BANNER, EXIT)
                             with IN as sys.stdin; 'None' is None
    interact|IN              code.interact('', readfunc, None, ''): the
                             read function writes the prompt and gives
                             the next line of IN; a line '^C' raises
                             KeyboardInterrupt, the end EOFError
    last|IN                  what is in sys.last_type, last_value, last_exc
                             and last_traceback after a console
    hook|IN                  console with a sys.excepthook that writes
                             'hook: TYPE: VALUE'

Everything written to sys.stdout and sys.stderr is in the answer, in the
order it was written. The code that the consoles run is real Python; the
test runs the same few kinds of statement itself: assignments of
literals, names, literals, print() of literals and names, raise of an
exception class with a string, 1/0 and if with a literal test.

An error answers with its class name and str(); a SyntaxError adds
@lineno:offset:end_lineno:end_offset, with 0 for None."""

import ast
import code
import codeop
import io
import sys
import traceback
import warnings

import netscript

FUTURE_MASK = 0x1fe0000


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


def none_of(s):
    return None if s == 'None' else s


def n0(v):
    return 0 if v is None else v


def code_text(c):
    if c is None:
        return 'None'
    if isinstance(c, ast.AST):
        return 'ast'
    return 'code %d' % (c.co_flags & FUTURE_MASK)


class Lines:
    """the read function of interact"""

    def __init__(self, text):
        self.lines = text.split('\n') if text else []

    def __call__(self, prompt=''):
        sys.stdout.write(prompt)
        if not self.lines:
            raise EOFError
        line = self.lines.pop(0)
        if line == '^C':
            raise KeyboardInterrupt
        return line


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)

    def error(self, e):
        text = '%s: %s' % (type(e).__name__, e)
        if isinstance(e, SyntaxError):
            text += ' @%d:%d:%d:%d' % (n0(e.lineno), n0(e.offset),
                                       n0(e.end_lineno), n0(e.end_offset))
        return text

    def do_compile(self, mode, flags, src):
        return code_text(compile(src, '<i>', mode, int(flags), True))

    def do_command(self, symbol, src):
        return code_text(codeop.compile_command(src, '<i>', symbol))

    def do_compiler(self, symbol, *srcs):
        cc = codeop.CommandCompiler()
        res = []
        for s in srcs:
            try:
                res.append(code_text(cc(s, '<i>', symbol)))
            except (SyntaxError, ValueError, OverflowError) as e:
                res.append(self.error(e))
        return '; '.join(res) + ' flags=%d' % cc.compiler.flags

    def do_runsource(self, symbol, src):
        return repr(code.InteractiveInterpreter().runsource(src, '<input>',
                                                            symbol))

    def console(self, text, run):
        stdin = sys.stdin
        sys.stdin = io.StringIO(text)
        try:
            run()
        except SystemExit as e:
            return 'SystemExit: %s' % e
        finally:
            sys.stdin = stdin
        return ''

    def do_console(self, banner, exitmsg, text):
        return self.console(text, lambda: code.InteractiveConsole().interact(
            none_of(banner), none_of(exitmsg)))

    def do_interact(self, text):
        code.interact('', Lines(text), None, '')
        return ''

    def do_last(self, text):
        for name in ('type', 'value', 'exc', 'traceback'):
            if hasattr(sys, 'last_' + name):
                delattr(sys, 'last_' + name)
        self.console(text,
                     lambda: code.InteractiveConsole().interact('', ''))
        if not hasattr(sys, 'last_exc'):
            return 'none'
        e = sys.last_exc
        assert e is sys.last_value and type(e) is sys.last_type
        assert e.__traceback__ is sys.last_traceback
        frames = traceback.extract_tb(sys.last_traceback)
        return ' '.join(['', '%s: %s' % (type(e).__name__, e)] +
                        ['%s:%d' % (f.filename, f.lineno) for f in frames])

    def do_hook(self, text):
        def hook(typ, value, tb):
            sys.stderr.write('hook: %s: %s\n' % (typ.__name__, value))
        old = sys.excepthook
        sys.excepthook = hook
        try:
            return self.console(text,
                                lambda: code.InteractiveConsole().interact(
                                    '', ''))
        finally:
            sys.excepthook = old


def nested(n, *kinds):
    """a function with n blocks, one in the other"""
    out = ['async def f():']
    for i in range(n):
        pad = ' ' * (i + 1)
        out += [pad + line for line in kinds[i % len(kinds)].split('~')]
    out.append(' ' * (n + 1) + 'pass')
    return out


def close_try(lines):
    """the part that each open try still needs"""
    for i in range(len(lines) - 1, -1, -1):
        s = lines[i]
        if s.strip() == 'try:':
            pad = s[:len(s) - 4]
            lines += [pad + 'finally:', pad + ' pass']
    return lines


def deep():
    """sources at the limit of the nested blocks, and beyond it"""
    kinds = [('while x:',), ('for x in y:',), ('async for x in y:',),
             ('with x as y:',), ('with x, y as z:',), ('async with x, y, z:',),
             ('try:',), ('try:~  pass~except A as b:',),
             ('try:~  pass~except* A as b:',), ('try:~  pass~except:',),
             ('try:~  pass~finally:',),
             ('try:~  pass~except A:~  pass~else:',),
             ('try:~  pass~except A:~  pass~finally:',),
             ('while x:~  pass~else:',), ('if x:',),
             ('while x:', 'try:', 'with x:'),
             ('for x in y:', 'try:~  pass~except A:', 'with x, y:')]
    out = []
    for k in kinds:
        # the finally body is compiled twice at each level
        for n in (5, 6, 7, 9, 10, 11, 18, 19, 20, 21, 22):
            if any(x.endswith('finally:') for x in k) and n > 11:
                continue
            out.append('\n'.join(close_try(nested(n, *k))))
    head = '\n'.join(nested(18, 'while x:')[:-1])
    pad = '\n' + ' ' * 19
    for tail in ('[a async for a in b]',
                 '[a async for a in b async for c in a]',
                 '[a async for a in b for c in a async for d in c]',
                 '(a async for a in b async for c in a)',
                 '[[d async for d in a] async for a in b]',
                 'try:' + pad + '  pass' + pad + 'finally:' + pad +
                 '  while y: pass',
                 'try:' + pad + '  while x: pass' + pad + 'finally:' + pad +
                 '  pass',
                 'try:' + pad + '  pass' + pad + 'except A:' + pad + '  pass',
                 'try:' + pad + '  pass' + pad + 'except* A:' + pad + '  pass',
                 'lambda: [x for x in y]', 'def g():' + pad +
                 '  while y: pass', 'class C:' + pad + '  while y: pass'):
        out.append(head + pad + tail)
        out.append(head.replace('async def', 'def') + pad +
                   'while z:' + pad + ' ' + tail.replace(pad, pad + ' '))
    return out


# the compile-time errors of the compiler: future.c, symtable.c and
# compile.c
CERR = [
    "return 1", "return", "yield 1", "x = yield", "await x", "yield from x",
    "break", "continue",
    "if x:\n    break", "while 1:\n    def f():\n        break",
    "for x in y:\n    pass\nelse:\n    continue",
    "class A:\n    return 1", "class A:\n    yield",
    "def f():\n    class A:\n        return",
    "async def f():\n    yield from x",
    "async def f():\n    yield 1\n    return 2", "def f():\n    await x",
    "def f():\n    async with x: pass", "def f():\n    async for x in y: pass",
    "async with x: pass", "async for x in y: pass",
    "def f():\n    [x async for x in y]", "[x async for x in y]",
    "def f():\n    [await x for x in y]",
    "lambda: (yield)", "lambda: await x", "def f(): return lambda: (await x)",
    "def f(a, a): pass", "def f(a, *a): pass", "def f(a, b, *, a): pass",
    "def f(a, **a): pass", "lambda a, a: 0", "def f(a, /, a): pass",
    "nonlocal x", "def f():\n    nonlocal x",
    "def f():\n    x = 1\n    def g():\n        global x\n        nonlocal x",
    "def f(a):\n    global a", "def f(a):\n    nonlocal a",
    "def f():\n    x = 1\n    global x", "def f():\n    print(x)\n    global x",
    "x = 1\nglobal x", "print(x)\nglobal x",
    "def f():\n    x: int\n    global x",
    "def f():\n    global x\n    x: int = 1",
    "def f():\n    nonlocal x\n    x: int", "class A:\n    nonlocal x",
    "def f():\n    x = 1\n    class A:\n        nonlocal x\n        x = 2",
    "def f():\n    from x import *", "class A:\n    from x import *",
    "[(yield) for x in y]", "def f():\n    [(yield) for x in y]",
    "def f():\n    {(yield) for x in y}",
    "def f():\n    {x: (yield) for x in y}", "def f():\n    ((yield) for x in y)",
    "[i := 0 for i in range(5)]",
    "[j for i in range(5) if (j := i) for j in range(5)]",
    "[x for x in (y := [1, 2])]", "class A:\n    [(y := x) for x in z]",
    "def f():\n    [x for x in [(yield)]]",
    "from __future__ import braces", "from __future__ import nonexistent",
    "x = 1\nfrom __future__ import division",
    "'''doc'''\nfrom __future__ import annotations\n"
    "from __future__ import division",
    "from __future__ import division, braces",
    "def f():\n    from __future__ import annotations",
    "from __future__ import annotations; from __future__ import division",
    "import os\nfrom __future__ import annotations", "from .__future__ import x",
    "try:\n    pass\nexcept:\n    pass\nexcept ValueError:\n    pass",
    "try:\n    pass\nexcept:\n    pass\nexcept:\n    pass",
    "*a = 1", "a, *b, *c = d", "*a", "print(*a)", "x = *a", "[*a] = b",
    "del *a", "*a, = b", "(*a) = b",
    "__debug__ = 1", "del __debug__", "def f(__debug__): pass",
    "f(__debug__=1)", "x.__debug__ = 1", "class __debug__: pass",
    "import __debug__", "def __debug__(): pass",
    "for __debug__ in x: pass", "with x as __debug__: pass",
    "__debug__ += 1", "lambda __debug__: 0", "import a as __debug__",
    "from a import __debug__",
    "f(a=1, a=2)", "f(a=1, b=2, a=3)", "class A(x=1, x=2): pass",
    "match x:\n    case a:\n        pass\n    case b:\n        pass",
    "match x:\n    case _:\n        pass\n    case 1:\n        pass",
    "match x:\n    case [a, a]:\n        pass",
    "match x:\n    case a | b:\n        pass",
    "match x:\n    case C(a=1, a=2):\n        pass",
    "match x:\n    case {1: a, 1: b}:\n        pass",
    "match x:\n    case a if a:\n        pass\n    case b:\n        pass",
    "match x:\n    case (a as b) | b:\n        pass",
    "match x:\n    case {'a': 1, 'a': 2}:\n        pass",
    "match x:\n    case {f.x: 1}:\n        pass",
    "match x:\n    case {-0: 1, 0: 2}:\n        pass",
    "match x:\n    case {1j: 1, 1j: 2}:\n        pass",
    "match x:\n    case {True: 1, 1: 2}:\n        pass",
    "match x:\n    case [*a, *b]:\n        pass",
    "match x:\n    case [a, *a]:\n        pass",
    "match x:\n    case {**a, 'k': a}:\n        pass",
    "match x:\n    case a | (b as a):\n        pass",
    "match x:\n    case 1 | a:\n        pass",
    "match x:\n    case (a):\n        pass\n    case 2:\n        pass",
    "match x:\n    case _:\n        pass",
    "match x:\n    case 1:\n        pass\n    case _:\n        pass",
    "def f():\n    x = 1\n    def g():\n        nonlocal x\n        global x",
    "def f():\n    global x\n    nonlocal x",
    "def f():\n    for x in y:\n        pass\n    else:\n        break",
    "while 1:\n    try:\n        pass\n    finally:\n        break",
    "def f():\n    return\n    yield from x\nasync def g():\n    yield from y",
    "async def f():\n    def g():\n        await x",
    "async def f():\n    lambda: await x",
    "async def f():\n    [await x for x in y]",
    "async def f():\n    [x async for x in y]",
    "def f():\n    (x async for x in y)",
    "def f():\n    [x for x in y async for z in w]",
    "def f[T](x: T): pass", "def f[T, T](): pass", "class A[T, T]: pass",
    "type X[T, T] = int",
    "def f(*, a, a): pass", "def f(x, y=1, *args, x): pass",
    "x: int = yield", "def f(x: (yield)): pass", "def f() -> (yield): pass",
    "for x in y:\n    class A:\n        break",
    "x = 1\nif x:\n    return 5",
    "with x as y:\n    continue",
    "try:\n    pass\nexcept* ValueError:\n    break",
    "while 1:\n    try:\n        pass\n    except* ValueError:\n        break",
    "def f():\n    a = 1\n    del a\n    nonlocal a",
    "def f():\n    import x\n    global x",
    "def f():\n    def x(): pass\n    global x",
    "def f():\n    class x: pass\n    global x",
    "def f():\n    for x in y: pass\n    global x",
    "def f():\n    x += 1\n    global x",
    "def f():\n    (x := 1)\n    global x",
    "def f():\n    with a as x: pass\n    global x",
    "def f():\n    try:\n        pass\n    except E as x:\n        pass\n"
    "    global x",
    "def f():\n    global x\n    global x",
    "def f():\n    del x\n    global x",
    "def f():\n    x\n    nonlocal x",
    "class A:\n    def f(self):\n        nonlocal __class__",
    "def f():\n    def g():\n        nonlocal x\n    x = 1",
    "x = 1\ndef f():\n    nonlocal x",
    "def f():\n    [x for x in y]\n    nonlocal x",
    "async def f():\n    async with a:\n        return 1\n    yield",
]

# sources whose completeness compile_command decides
COMMANDS = [
    "", "\n", "\n\n", "# c", "# c\n", "  # c\n  \n", "x=1\n\n", "@d\n", "@d",
    "class A:\n  @d\n", "x=1\ny", "if x: pass", "if x: pass\n",
    "if x:\n pass", "x=1\n  y", "\\\n", "x;", "x;\n",
    "if x:\n  pass\n  y\n", "if x:\n pass\n", "if x:\n pass\n\n",
    "x = (", "x +", "x +\n", "'abc", "'''abc", "x = 1\\", "def f():",
    "for x in y:\n  a\nb", "x = 1\ny = 2", "if 1:\n  x\n else:", "a b",
    "(a b", "1 if 2", "lambda:", "try:\n x\n", "class A(", "x = [1,\n2",
    'f"""abc', 'f"abc', 'f"{x', 'f"{x"', 'f"""{x', '"""a\\', 'x = """',
    "f'{'''a", "f'{x!", "'a\\", "x = 1", "1", "if x:\n  if y:\n    pass",
    "def f():\n  return 1\n\n", "x = 1  # c", "while 1:\n  pass\nelse:",
    "if a:\n b\nelif c:\n d", "return 1", "break", "def f():\n  return 1\n",
    "def f():\n  return 1", "x = yield", "a, *b, *c = d\n",
    "from __future__ import annotations", "from __future__ import braces",
    "x = 1\nfrom __future__ import division", "1 +\\\n", "(1,\n2", "[\n",
    "{", "if x:\n  y\n z\n", "  x", "  x\n", "\tif 1:\n", "a\x00b",
    "def f(a, a): pass", "match x:\n case 1:\n  pass\n", "match x:",
    "if x:\n  pass\nelse:\n  pass\n", "async def f():\n  await x\n\n",
    "print('\u00e9')", "x = '\u00e9", "@d\ndef f(): pass\n\n", "pass\n  ",
    "for x in y:\n", "with a as b:\n  c\n\n", "try:\n  1\nexcept:\n  2\n",
    "try:\n  1\nexcept:\n  2\n\n", "x = (1 +\n", "lambda x: (", "1 = 2",
    "f(**)", "x =", "import", "from x import (a,\n", "del", "x.", "x[",
    "if True:\n    x = 1\n    y = 2\n\n", "class C:\n    def m(self):\n",
    "class C:\n    def m(self):\n        pass\n", "1\n2", "1\n2\n",
    "x = 1\n\n\n", "#\n#\nx\n", "if x:\n  pass\n# c\n", "if x:\n# c\n  y\n",
]

# successive inputs to one CommandCompiler
COMPILERS = [
    ('single', ['from __future__ import annotations', 'def f(x: y): pass']),
    ('single', ['from __future__ import barry_as_FLUFL', '1 <> 2']),
    ('exec', ['from __future__ import generator_stop, division', 'x = 1']),
    ('single', ['x = 1', 'if x:', 'if x:\n  y\n', 'from __future__ import braces']),
    ('eval', ['1 +', '1 + 2', '']),
]

RUNSOURCES = [
    ('single', 'x = 1'), ('single', 'if x:'), ('single', 'a b'),
    ('single', '1 +\n'), ('single', 'return 1'),
    ('single', 'if 1:\n  pass\n x'), ('single', "'abc"),
    ('single', 'def f(a, a): pass'), ('exec', 'x = (1,\n2'),
    ('bad', 'x'), ('single', 'a\x00b'), ('eval', '1 2'),
    ('single', '\tif 1:\n\t  x\n        y\n'), ('single', 'f(**)'),
    ('single', "x = '\u00e9\u00e9' +"), ('single', "x = '\u00e9\u00e9' 1"),
]

CONSOLES = [
    ('', '', 'x = 1\nx\n'),
    ('', '', "print('hi')\n'a' 'b'\n"),
    ('', '', 'if True:\n  x = 2\n\nx\n'),
    ('', '', 'if True:\n  print(1)\n  print(2)\n\nprint(3)\n'),
    ('', '', 'a b\n1 +\n2\n'),
    ('', '', "raise ValueError('bad value')\nx = 3\nx\n"),
    ('', '', '1/0\n'),
    ('', '', 'if True:\n  x = 1\n  1/0\n\n'),
    ('', '', 'raise KeyError\n'),
    ('', '', "raise SystemExit('bye')\nprint('not reached')\n"),
    ('hello', 'bye', 'x = None\nx\n'),
    ('hello', 'None', ''),
    ('', 'None', '(\n1,\n2)\n'),
    ('', '', 'def f(a, a): pass\nreturn\n'),
    ('', '', '__name__\n__doc__\n'),
    ('', '', "'''a\nb'''\n"),
    ('', '', 'x = [1, 2]\nx\nprint(x)\n'),
    ('', '', 'if False:\n  1/0\n'),
    ('', '', 'x = 1\nif x:\n'),
]

INTERACTS = [
    'x = 1\nx',
    'if True:\n^C\nx = 5\nx',
    "print('a')\n^C\n^C",
    'a b',
]

HOOKS = [
    "raise ValueError('v')\nx = 1\nx\n",
    'a b\n',
    '1/0\n',
]


def build():
    out = []

    def title(t):
        out.append('= ' + t)

    def step(*parts):
        out.append('|'.join(parts))

    title('compile: the compiler\'s errors')
    for s in CERR:
        step('compile', 'exec', '0', esc(s))
    for s in CERR:
        step('compile', 'single', '16896', esc(s + '\n'))
    title('compile: nested blocks')
    for s in deep():
        step('compile', 'exec', '0', esc(s))
    title('compile: modes and flags')
    for s in COMMANDS[:60]:
        for m in ('exec', 'single', 'eval'):
            for f in ('0', '16896'):
                step('compile', m, f, esc(s))
    for m, f, s in [('bad', '0', 'x'), ('func_type', '0', '() -> int'),
                    ('func_type', '1024', '() -> int'),
                    ('bad', '1024', 'x'), ('exec', '65536', 'x'),
                    ('exec', '1024', 'return 1'),
                    ('exec', '16777216', 'x: y = 1'),
                    ('exec', '4194304', '1 != 2'),
                    ('exec', '0', 'from __future__ import annotations'),
                    ('exec', '0', 'from __future__ import nested_scopes, '
                     'generators, division, absolute_import, '
                     'with_statement, print_function, unicode_literals, '
                     'generator_stop'),
                    ('exec', '0', '"""doc"""\nfrom __future__ import '
                     'barry_as_FLUFL'),
                    ('exec', '0', 'a\x00b')]:
        step('compile', m, f, esc(s))
    title('compile_command')
    for s in COMMANDS:
        for m in ('single', 'exec', 'eval'):
            step('command', m, esc(s))
    for s in CERR:
        step('command', 'single', esc(s))
    step('command', 'bad', 'x')
    title('CommandCompiler')
    for m, srcs in COMPILERS:
        step('compiler', m, *[esc(s) for s in srcs])
    title('InteractiveInterpreter.runsource')
    for m, s in RUNSOURCES:
        step('runsource', m, esc(s))
    title('InteractiveConsole.interact')
    for b, e, s in CONSOLES:
        step('console', b, e, esc(s))
    title('interact with a read function')
    for s in INTERACTS:
        step('interact', esc(s))
    title('sys.excepthook')
    for s in HOOKS:
        step('hook', esc(s))
    title('sys.last_exc after a console')
    for s in HOOKS + ['x = 1\n', '1/0\na b\n', "raise TypeError('t')\n\n",
                      'a b\n1/0\n', 'return\n']:
        step('last', esc(s))
    return '\n'.join(out) + '\n'


if __name__ == '__main__':
    warnings.simplefilter('ignore')
    netscript.generate('Code', Runner(), build())
