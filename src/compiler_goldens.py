"""Goldens of the compiler, the symbol tables and the opcodes.

    /opt/py312/bin/python3.12 src/compiler_goldens.py

units/fpc/PyCompiler/compiler_goldens.inc: programs, some written by hand
and the others functions and classes of the standard library that were chosen
so that every pair of instructions that follow each other comes in, with all
that the code objects hold.
units/fpc/PyCompiler/codes_goldens.inc: co_lines(), co_positions() and the
repr() of constants, and pairs of programs with whether their codes are equal.
units/fpc/PyCompiler/symtables_goldens.inc: the symbol tables of programs.
units/fpc/Opcode/opcode_goldens.inc: each opcode with its properties and its
stack effects."""

import ast
import opcode
import os
import struct
import symtable
import textwrap
import types
import warnings

from pascal_literals import pas

UNITS = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                     '..', 'units', 'fpc')
LIB = os.path.dirname(os.__file__)
SOURCE_SIZE = 110000        # bytes of source from the standard library

TOP_LEVEL_AWAIT = ast.PyCF_ALLOW_TOP_LEVEL_AWAIT

# (source, mode, flags, optimize)
CASES = [(s, 'exec', 0, 0) for s in [
    '', 'pass', '"doc"', 'x = 1', '1', '...', 'a; b', 'x: int', 'x: int = 1',
    '(x): int = 1', 'x.y: int = 1', 'x[0]: int', 'def f():\n x: int = 1',
    # functions and their arguments
    'def f(a, /, b=1, *c, d, e=2, **g) -> h: return a',
    'def f(a: 1, *b: 2, c: 3 = 4, **d: 5): pass', 'def f(*a: *T): pass',
    '@a\n@b.c(1)\ndef f(): "doc"; return 1', 'def f():\n "doc"',
    'def f():\n if x: return 1\n else: return', 'lambda: 0',
    'lambda a, *b, c=1, **d: (a, b, c, d)', 'x = lambda: (yield)',
    'def f():\n a = 1\n def g():\n  nonlocal a; a = 2\n  return lambda: a\n'
    ' return g', 'def f(a):\n def g(): return a\n del a\n return g',
    'def f():\n global x; x = 1; del x', 'def f(a):\n  del a\n  return a',
    'def f(a):\n if a: b = 1\n return b', 'async def f(): await x',
    'async def f():\n async with a as b, c: return 1',
    'async def f():\n async for a in b:\n  if a: break\n  continue\n'
    ' else: d',
    'async def f(): return [a async for a in b if await c]',
    'async def f(): return {a: 1 async for a in b async for c in d}',
    'async def f(): yield 1', 'async def f(): return (a async for a in b)',
    'async def f(): return [await x for x in y]',
    'def f(): x = yield; y = yield 1; yield from z; return 1',
    'def f(self): return super().g(1, a=2), super().h, super(A, self).i',
    # type parameters
    'def f[T: int, *U, **P](a: T = 1, *, b: U = 2) -> P: return T',
    'class A[T](B, metaclass=C): x: T; y = T\n  ',
    'class A[T: (int, str)]:\n def f[U](self, a: T) -> U: return T, U',
    'type X = int', 'type X[T, *U, **P] = dict[T, U]',
    'class A:\n type X = y\n y = 1\n def f(self, a: X): pass',
    '@d\nclass A[T](*b, x=1, **k): pass',
    # classes
    'class A: pass', 'class A(B, *C, d=1, **E):\n "doc"\n x = 1',
    'class A:\n def f(self): return __class__, self.__x\n __y = 1',
    'class A:\n def f(self): return super().f()\n @property\n'
    ' def g(self): return [super().g for a in b]',
    'def f(x):\n class A:\n  x = x\n  def g(self): return x\n return A',
    'class A:\n x = [a for a in b]\n y = [x for a in b if x]',
    # names and targets
    'a = b = c', 'a, b = c', 'a, b = b, a', 'a, b, c = c, b, a',
    'a, *b, c = d', '[a, [b, *c]] = d', '*a, = b', 'a.b, c[d] = e',
    'a[1:2] = b', 'a[1:2:3] = b', 'x = a[1:2], a[1:2:3], a[:], a[b, c:d]',
    'del a, b.c, d[e], d[1:2], (f, [g])', 'a += 1', 'a.b -= 1', 'a[b] *= 1',
    'a[1:2] @= b', 'a[1:2:3] //= b', '(x := 1)', 'print(y := x, y)',
    'a **= 1; a <<= 1; a >>= 1; a &= 1; a |= 1; a ^= 1; a %= 1; a /= 1',
    'x = a+b-c*d/e//f%g@h**i<<j>>k&l|m^n', 'x = -a, +b, ~c, not d',
    # boolean operators and comparisons
    'x = a and b or c and not d', 'x = a < b < c', 'x = a if b else c',
    'x = a is b, a is not b, a in b, a not in b, a == b, a != b',
    'if a and (b or c): d', 'if not a or b < c < d: e\nelse: f',
    'if a is None: b\nelif a is not None: c', 'if a if b else c: d',
    'while a < b <= c: d', 'x = a in {1, 2, 3}, a in [1, 2], a in (1, b)',
    'x = not (a in b), not (a is b)', 'assert a', 'assert a, b',
    'if 1: a\nelse: b', 'if 0: a\nelse: b', 'while 1: a', 'while 0: a',
    'x = 1 and a, 0 or b, 0 and c, 1 or d', 'if __debug__: a',
    # displays
    'x = [], (), {}, [a], (a,), {a}, {a: b}', 'x = [1, 2, 3], {1, 2, 3}',
    'x = [*a, b], (*a, *b), {*a, 1}, {**a, 1: 2, **b}',
    'x = {1: a, 2: b, 3: c}, {1: 2, a: 3}, [1, 2], (1, 2, a)',
    'x = [%s]' % ', '.join('a%d' % i for i in range(35)),
    'x = {%s}' % ', '.join('a%d' % i for i in range(35)),
    'x = {%s}' % ', '.join('a%d: %d' % (i, i) for i in range(20)),
    'x = {%s}' % ', '.join('%d: a%d' % (i, i) for i in range(20)),
    # calls
    'f()', 'f(a, b)', 'f(a, b=c)', 'f(*a)', 'f(*a, **b)', 'f(a, *b, c=d)',
    'f(**a, b=1, **c)', 'a.f(b)', 'a.f(b, c=d)', 'a.b.f(*c)', 'f(*(a, b))',
    'f(%s)' % ', '.join('a%d' % i for i in range(35)),
    'f(%s)' % ', '.join('a%d=%d' % (i, i) for i in range(20)),
    'a.f(%s)' % ', '.join('a%d=%d' % (i, i) for i in range(20)),
    'f(a for a in b)', 'a.b(c)\\\n.d(e)', 'a\\\n.b\\\n.c(1)',
    # comprehensions
    'x = [a for a in b]', 'x = {a for a in b if c if d}',
    'x = {a: b for a, b in c for d in a}', 'x = (a for a in b)',
    'x = [[a for a in b] for b in c]', 'x = [lambda: a for a in b]',
    'x = [a for a in [b]]',
    'def f(a): return [a for a in a], a',
    'def f(): return [lambda: a for a in b], [y := a for a in b], y',
    'x = [(a, b) for a in c for b in [a + 1]]',
    'def f(x): return [x for x in x if x] + [lambda: x for y in x]',
    # strings
    'x = f"{a}b{c!r:>{d}}{e=}"', 'x = f""', 'x = f"{a}"', 'x = f"a" "b"',
    'x = "%s-%r-%a%%" % (a, b, c)', 'x = "%5s" % (a,)', 'x = "%d" % (a,)',
    'x = "%s" % a', 'x = f"{a!s}{b!a:c}"', 'x = b"a" b"b"',
    'x = f"%s"' % ''.join('{a%d}' % i for i in range(35)),
    'x = f"{a # it\'s\n}"', '\uff57 = \u00b5 + "\u00e9\U0001f600"',
    # constants
    'x = 1, 1.0, True, 0.0, -0.0, 1j, -1j, b"a", "a", None, ...',
    'x = 10**30, -1, 255, 256, 2**64, -2**63, 0xffffffffffffffffffff',
    'x = 1e1000 - 1e1000; y = 1e1000 - 1e1000; z = -1e1000j',
    'x = a in {1, 1.0, True, 2, (1,), (1.0,)}', 'x = (1, (2, (3, "a")))',
    'x = (1 + 2) * 3, "a" * 3, (1, 2)[0], "abc"[1], not 1, ~5, 7 // 2',
    'x = 1 if 1 else 2', 'x = (1, 2) + (3,), "a" + "b"', 'x = 1 / 0',
    # loops
    'for a in b: c', 'for a in b: c\nelse: d', 'for a, b in c: d',
    'for a in b:\n if c: continue\n if d: break\n e\nelse: f',
    'def f():\n for a in b:\n  return a', 'for a in [1, 2]: b',
    'def f():\n for a in b:\n  for c in d:\n   if e: return 1\n   break',
    'while a:\n b\n if c: break\n if d: continue\nelse: e',
    'for a in b:\n try: c\n finally: continue', 'for a in (): b',
    # try
    'try: a\nexcept: b', 'try: a\nexcept B: c\nexcept D as e: f\nelse: g',
    'try: a\nfinally: b', 'try: a\nexcept B: c\nfinally: d',
    'def f():\n try: return a\n finally: b',
    'def f():\n try: return a\n finally: return b',
    'def f():\n for a in b:\n  try:\n   if c: break\n   continue\n'
    '  except D as e: return e\n  finally: g',
    'try: a\nexcept* B as c: d\nexcept* E: raise',
    'def f():\n try:\n  try: a\n  except B as c: raise D from c\n'
    ' except (E, F): pass\n else: g\n finally: h',
    'raise', 'raise A', 'raise A from b',
    # with
    'with a: b', 'with a as b: c', 'with a as (b, c), d as e.f: g',
    'def f():\n with a as b: return b', 'with (a, b): c',
    'def f():\n for a in b:\n  with c:\n   if d: break\n   return 1',
    'def f():\n with a:\n  try: return 1\n  finally: b',
    # imports
    'import a', 'import a.b', 'import a.b as c', 'import a, b.c, d.e.f as g',
    'from a import b, c as d', 'from . import a', 'from ..a.b import *',
    'from __future__ import annotations\ndef f(a: b[1:2]) -> "c": x: d.e',
    'from __future__ import annotations\nx: a if b else (c, *d)',
    'from __future__ import division', 'def f():\n import a.b.c as d\n d',
    # match
    'match a:\n case 1: b\n case "x" | None | -1.5: c\n case _: d',
    'match a:\n case b.c: d\n case x if x > 1: e',
    'match a:\n case []: b\n case [1, x]: c\n case [x, *y, z]: d\n'
    ' case (x, *_): e',
    'match a:\n case {}: b\n case {1: x, "k": [y]}: c\n case {**r}: d\n'
    ' case {b.c: 1, **r}: e',
    'match a:\n case B(): c\n case B(1, x=y, z=2): d\n case str(x): e',
    'match a:\n case [1, x] | [x, 2] | {"k": x}: b\n case (1 | 2) as y: c',
    'match a:\n case [[x, y], [z, w]] | [[w, z], [y, x]]: b',
    'match a, b:\n case 1+2j, False: c\n case *_, d: e',
    'def f(a):\n match a:\n  case [b, c]: return b\n  case _: return 1',
    # places in the source
    'a = (\n  b +\n  c\n)', 'f(\n  a,\n  b=c,\n)', '\n\n\nx = 1\n\n\ny = 2',
    'x = """a\nb\nc"""; y = 1', 'x = [\n a,\n b,\n [d\n  for b in c]]',
    'x = a.b.c(d)[e](f,\n  g)', 'if a:\n\n b\n\n\nelse:\n\n c',
    'x =%s a' % (' ' * 200), 'x = 1\n' + '\n' * 300 + 'y = a + b',
    'for a in b:\n%s' % '\n'.join(' c%d(a)' % i for i in range(90)),
    '\n'.join('a%d = b%d' % (i, i) for i in range(260)),
    'if a:\n%s\nelse: c' % '\n'.join(' b(%d)' % (i + 1000)
                                     for i in range(140)),
    '__annotations__', 'def f(): return __name__, print, None, True',
]] + [(s, 'eval', 0, 0) for s in [
    '1', 'a', 'a + b', 'lambda a: a', '[a for a in b]', 'a()',
]] + [(s, 'single', 0, 0) for s in [
    '1', 'a; b', 'x = 1', 'def f(): 1\n', 'if a: b\n', 'for a in b: a, a\n',
]] + [(s, m, TOP_LEVEL_AWAIT, 0) for s, m in [
    ('await a', 'exec'), ('x = 1', 'exec'), ('await a', 'eval'),
    ('async with a: b', 'exec'), ('async for a in b: c', 'exec'),
    ('x = [a async for a in b]', 'exec'), ('await a', 'single'),
]] + [(s, 'exec', f, 0) for s, f in [
    ('def f(a: b): x: c', 0x1000000), ('a <> b', 0x400000),
]] + [(s, 'exec', 0, o) for o in (1, 2) for s in [
    '"doc"\nassert a, b\nclass A:\n "doc"\n def f(self): "doc"; "x"',
    'if __debug__: a\nelse: b', 'def f():\n "doc"\n assert a\n return 1',
    'x = __debug__', 'def f(): "doc"',
]]

# programs whose code objects are compared
PAIRS = [
    ('x = 1', 'x = 1'), ('x = 1', 'x = 2'), ('x = 1', 'x = 1.0'),
    ('x = 0.0', 'x = -0.0'), ('x = 1', 'y = 1'), ('x = 1', '\nx = 1'),
    ('x = 1', 'x  = 1'), ('def f(): a', 'def f(): a'), ('x = "a"', 'x = b"a"'),
    ('def f(): a', 'def g(): a'), ('def f(a): 1', 'def f(b): 1'),
    ('def f(a): 1', 'def f(*a): 1'), ('def f(a, b): 1', 'def f(a, /, b): 1'),
    ('try: a\nexcept: b', 'try: a\nexcept: b'), ('x = True', 'x = 1'),
    ('x = a in {1, 2}', 'x = a in {2, 1}'), ('x = (1, 2)', 'x = (2, 1)'),
]


def sized(items):
    return ''.join(i + ' ' for i in items)


def double(x):
    return struct.pack('>d', x).hex()


def const(c):
    if c is None:
        return 'None'
    if c is ...:
        return '...'
    kind = type(c)
    if kind is bool:
        return str(c)
    if kind is int:
        return 'i%d' % c
    if kind is float:
        # the sign and the digits of NaN differ from processor to processor
        return 'nan' if c != c else 'f' + double(c)
    if kind is complex:
        return 'j' + double(c.real) + double(c.imag)
    if kind is str:
        return 's' + c.encode('utf-8', 'surrogatepass').hex()
    if kind is bytes:
        return 'b' + c.hex()
    if kind is types.CodeType:
        return 'code:' + c.co_qualname
    items = [const(i) for i in c]
    if kind is frozenset:
        return 'F(' + ''.join(i + ',' for i in sorted(items)) + ')'
    return '(' + ''.join(i + ',' for i in items) + ')'


def dump(c, out):
    out.append('= %s %s %d %d %d %d %d %d %d' % (
        c.co_name, c.co_qualname, c.co_flags, c.co_argcount,
        c.co_posonlyargcount, c.co_kwonlyargcount, c.co_nlocals,
        c.co_stacksize, c.co_firstlineno))
    out.append('code ' + c.co_code.hex())
    out.append('line ' + c.co_linetable.hex())
    for name, value in [
            ('exc', c.co_exceptiontable.hex()), ('names', sized(c.co_names)),
            ('var', sized(c.co_varnames)), ('cell', sized(c.co_cellvars)),
            ('free', sized(c.co_freevars)),
            ('const', sized(const(i) for i in c.co_consts))]:
        if value:
            out.append(name + ' ' + value)
    for i in c.co_consts:
        if isinstance(i, types.CodeType):
            dump(i, out)


def codes(c):
    yield c
    for i in c.co_consts:
        if isinstance(i, types.CodeType):
            yield from codes(i)


def pairs(code):
    """What a program covers: each instruction with the one before it."""
    found = set()
    for c in codes(code):
        ops = [op for op in c.co_code[::2] if op]
        found |= set(zip([0] + ops, ops))
    return found


def library():
    """Functions and classes of the standard library."""
    for folder in ['', 'asyncio', 'collections', 'concurrent/futures',
                   'email', 'importlib', 'json', 'logging', 're', 'tomllib',
                   'unittest', 'xml/etree', 'zipfile']:
        place = os.path.join(LIB, folder)
        for name in sorted(os.listdir(place)):
            if not name.endswith('.py'):
                continue
            with open(os.path.join(place, name), 'rb') as f:
                data = f.read()
            try:
                text = data.decode('utf-8')
            except UnicodeDecodeError:
                continue
            for node in ast.walk(ast.parse(data)):
                if not isinstance(node, (ast.FunctionDef, ast.ClassDef,
                                         ast.AsyncFunctionDef)):
                    continue
                part = ast.get_source_segment(text, node, padded=True)
                if part and len(part) < 1500:
                    yield textwrap.dedent(part)


def chosen(seen):
    """The ones that bring in pairs of instructions that were not there."""
    texts, size = [], 0
    for text in library():
        try:
            found = pairs(compile(text, '<c>', 'exec', 0, True, 0))
        except SyntaxError:
            continue
        new = found - seen
        # a long text has to bring more
        if len(new) * 250 < len(text):
            continue
        seen |= found
        texts.append(text)
        size += len(text)
        if size > SOURCE_SIZE:
            break
    return texts


def table(t, out, depth=0):
    """The flags of a symbol in hexadecimal digits."""
    out.append('%s%s %d %d %d (%s)%s' % (
        '.' * depth, t.name, t.type, t.nested, t.lineno,
        ' '.join(t.varnames),
        ''.join(' %s=%X' % item for item in t.symbols.items())))
    for child in t.children:
        table(child, out, depth + 1)


def effects(op):
    """The stack effects of an opcode; x where there is an error."""
    found = []
    for arg in (None, 0, 1, 2, 3, 4, 5, 8, 15, 258, 1027):
        row = []
        for jump in (None, False, True):
            try:
                row.append(str(opcode.stack_effect(op, arg, jump=jump)))
            except ValueError:
                row.append('x')
        found.append(row[0] if row[0] == row[1] == row[2] else '/'.join(row))
    return ' '.join(found)


def places(items):
    return ' '.join(':'.join('-' if i is None else str(i) for i in item)
                    for item in items)


def write(path, name, rows, more=''):
    width = len(rows[0])
    with open(os.path.join(UNITS, path), 'a' if more else 'w',
              encoding='ascii', newline='\n') as f:
        f.write(more or '{ Generated by src/compiler_goldens.py from CPython 3.12. '
                'Do not edit. }\nconst\n')
        f.write('  %s: array[0..%d, 0..%d] of string = (\n' % (
            name, len(rows) - 1, width - 1))
        f.write(',\n'.join('  (' + ',\n   '.join(
            pas(x) for x in row) + ')' for row in rows))
        f.write(');\n')


# sources as bytes, with encodings and with bytes that do not fit them
SOURCES = [
    b'# coding: foo\nx=1',
    b'\n# -*- coding: foo-bar -*-\nx=1',
    b'x=1\n# coding: foo',
    b'\xff',
    b'x = "\xff"',
    b'# \xff',
    b'x = 1\n# \xff\n',
    b'a\xff = 1',
    b"b'\xff'",
    b'# coding: latin-1\nx = "\xe9"',
    b'\xef\xbb\xbfx=1',
    b'\xef\xbb\xbf# coding: latin-1\nx=1',
    b'\xef\xbb\xbf# coding: utf-8\nx=1',
    b'# coding: ascii\nx="\xe9"',
    b'# coding: utf-16\nx=1',
    b'# coding: rot13\nx=1',
    b'# coding: cp1252\nx="\x81"',
    b'# coding: utf-8-sig\nx=1',
    b'# coding: UTF_8\nx="\xff"',
    b'x=1\x00',
    b'# coding: base64\n',
    b'x = 1 \xff',
    b"f'\xff'",
    b'"""\n\xff"""',
    b'\r\nx=1\ry=2',
    b'# coding: utf8\nx="\xff"',
    b'# coding: iso-8859-15\nx="\xa4"',
    b"x='a\xe9b' + c\ny = 1",
    b'\xed\xa0\x80=1',
    b"'\xed\xa0\x80'",
    b'#!/x\n#coding=latin-1\nx="\xe9',
    b'   # coding: latin-1\nx="\xe9"',
    b'# coding: hex',
    b"x = '\\x41\xff'",
    b'(\xff',
    b'a b\n\xff = 1',
    b'x = (1\n\xff)',
    b'  \xff = 1',
    b')\xff',
    b'x = 1)\n\xff',
    b"'a' '\xff'",
    b'def f():\n    return "\xff"',
    b'# \xff\na b',
    b'',
    b'\xef\xbb\xbf']


def source_case(source):
    def text(s):
        return (s or '').encode('utf-8', 'surrogatepass').hex()

    try:
        code = compile(source, '<c>', 'exec')
    except SyntaxError as e:
        return ' '.join(map(str, (
            type(e).__name__, text(e.msg), e.lineno or 0, e.offset or 0,
            text(e.text), e.end_lineno or 0, e.end_offset or 0)))
    except UnicodeDecodeError as e:
        return 'UnicodeDecodeError ' + text(str(e))
    return 'ok ' + repr(code.co_consts)


def main():
    warnings.simplefilter('ignore')
    cases = list(CASES)
    seen = set()
    for text, mode, flags, optimize in cases:
        seen |= pairs(compile(text, '<c>', mode, flags, True, optimize))
    texts = chosen(seen)
    cases += [(text, 'exec', 0, 0) for text in texts]
    rows = []
    for text, mode, flags, optimize in cases:
        out = []
        dump(compile(text, '<c>', mode, flags, True, optimize), out)
        rows.append((text, '%s %d %d' % (mode, flags, optimize),
                     '\n'.join(out)))
    write('PyCompiler/compiler_goldens.inc', 'CODES', rows)
    rows = []
    for text, mode, flags, optimize in cases[:len(CASES)]:
        code = compile(text, '<c>', mode, flags, True, optimize)
        constants = [i for i in code.co_consts
                     if not isinstance(i, types.CodeType)
                     and 'frozenset' not in repr(i)]
        if len(text) < 300:
            rows.append((text, '%s %d %d' % (mode, flags, optimize),
                         places(code.co_lines()),
                         places(code.co_positions()),
                         ' '.join(repr(i) for i in constants)))
    write('PyCompiler/codes_goldens.inc', 'PLACES', rows)
    write('PyCompiler/codes_goldens.inc', 'SOURCES',
          [(source.hex(), source_case(source)) for source in SOURCES], '\n')
    write('PyCompiler/codes_goldens.inc', 'PAIRS',
          [(a, b, str(compile(a, '<c>', 'exec') == compile(b, '<c>', 'exec')))
           for a, b in PAIRS], '\n')
    rows = []
    for text, mode, flags, optimize in cases:
        if flags == 0 and optimize == 0 and mode == 'exec':
            out = []
            table(symtable.symtable(text, '<c>', mode)._table, out)
            rows.append((text, '\n'.join(out)))
    write('PyCompiler/symtables_goldens.inc', 'TABLES', rows)
    rows = []
    lists = [opcode.hasarg, opcode.hasconst, opcode.hasname, opcode.hasjrel,
             opcode.hasjabs, opcode.haslocal, opcode.hascompare,
             opcode.hasfree, opcode.hasexc]
    for op in range(0, 270):
        name = opcode.opname[op] if op < len(opcode.opname) else ''
        rows.append((
            name, ''.join('01'[op in i] for i in lists), effects(op),
            ' '.join(opcode._specializations.get(name, [])),
            ' '.join('%s:%d' % item for item in
                     opcode._cache_format.get(name, {}).items())))
    write('Opcode/opcode_goldens.inc', 'OPCODES', rows)


if __name__ == '__main__':
    main()
