"""Goldens of units/fpc/Ast from CPython 3.12.16.

    /opt/py312/bin/python3.12 -u src/ast_goldens.py [-v]

The steps are those of netscript, "verb|argument|...", with the answer of
real CPython. Source text in an argument has the escapes of netscript
(\\n, \\t, \\r, \\\\, \\p for |, \\xNN). A node is named by a path from the
tree, fields and list indexes joined with dots ('body.0.value'); '' is the
tree itself.

    parse|MODE|OPTS|SRC     ast.dump(ast.parse(SRC, mode=MODE)); OPTS has
                            a (include_attributes), n (annotate_fields
                            False) and iN or it (indent N or a tab)
    parsefv|VERSION|SRC     ast.dump(ast.parse(SRC, feature_version=V));
                            V is an int or maj,min
    parsetc|SRC             ast.dump(ast.parse(SRC, type_comments=True))
    parsetcfv|VERSION|SRC   ast.dump(ast.parse(SRC, type_comments=True,
                            feature_version=V))
    parsetcm|SRC            ast.dump(ast.parse(SRC, mode='func_type',
                            type_comments=True))
    unparse|MODE|SRC        ast.unparse of the tree
    unparsetc|SRC           ast.unparse of the tree parsed with
                            type_comments=True (get_type_comment)
    unparsetcm|SRC          the same in mode='func_type'
    leval|SRC               repr(ast.literal_eval(SRC)), the items of a set
                            sorted by their repr
    levalnode|SRC|PATH      literal_eval of a node of the tree
    doc|SRC|PATH|CLEAN      repr(ast.get_docstring(node, clean))
    cleandoc|TEXT           repr(inspect.cleandoc(TEXT))
    seg|SRC|PATH|PADDED     repr(ast.get_source_segment(SRC, node, padded))
    walk|SRC                the class names that ast.walk yields
    children|SRC|PATH       the class names of iter_child_nodes(node)
    fields|SRC|PATH         iter_fields(node): name=value, a node as its
                            class name, a list as [..]
    getattr|SRC|PATH|NAME   repr of getattr(node, NAME) (a node by name)
    fixloc|SRC|PATHS        the nodes at the paths (comma separated) lose
                            their positions (all of them for '*'), then
                            fix_missing_locations; the dump with attributes
    incr|SRC|N              increment_lineno(tree, N); dump with attributes
    copyloc|SRC|PATH|ENDNONE  copy_location(Name('x', Load()), node), the
                            node's end positions set to None first when
                            ENDNONE is 1; dump with attributes
    new|TYPE|ARG...         ast.TYPE(*ARGS) with str arguments; dump
    visit|SRC|KIND          a NodeVisitor's record of the nodes it saw
    transform|SRC|KIND      a NodeTransformer's result: unparse, then dump

An error answers with its class name and message; a SyntaxError adds
@lineno:offset. The address in the repr of a node is dropped."""

import ast
import inspect
import os
import re
import textwrap
import warnings

import netscript

LIB = os.path.dirname(os.__file__)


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


def at(tree, path):
    node = tree
    if path:
        for part in path.split('.'):
            node = node[int(part)] if part.isdigit() else getattr(node, part)
    return node


def canon(v):
    """repr with the items of each set sorted by their repr"""
    if isinstance(v, (set, frozenset)):
        if not v:
            return 'set()'
        return '{' + ', '.join(sorted(canon(x) for x in v)) + '}'
    if isinstance(v, list):
        return '[' + ', '.join(canon(x) for x in v) + ']'
    if isinstance(v, tuple):
        if len(v) == 1:
            return '(' + canon(v[0]) + ',)'
        return '(' + ', '.join(canon(x) for x in v) + ')'
    if isinstance(v, dict):
        return '{' + ', '.join(canon(k) + ': ' + canon(x)
                               for k, x in v.items()) + '}'
    return repr(v)


def fmt(v):
    if isinstance(v, ast.AST):
        return type(v).__name__
    if isinstance(v, list):
        return '[' + ', '.join(fmt(x) for x in v) + ']'
    return repr(v)


def dump_opts(opts):
    kw = {}
    for o in opts.split(',') if opts else []:
        if o == 'a':
            kw['include_attributes'] = True
        elif o == 'n':
            kw['annotate_fields'] = False
        elif o == 'it':
            kw['indent'] = '\t'
        elif o.startswith('i'):
            kw['indent'] = int(o[1:])
    return kw


class Visitor(ast.NodeVisitor):
    def __init__(self, kind):
        self.kind = kind
        self.seen = []

    def visit_Name(self, node):
        self.seen.append('Name:' + node.id)
        if self.kind == 'deep':
            self.generic_visit(node)

    def visit_FunctionDef(self, node):
        self.seen.append('def:' + node.name)
        if self.kind != 'shallow':
            self.generic_visit(node)


class LegacyVisitor(ast.NodeVisitor):
    def __init__(self):
        self.seen = []

    def visit_Num(self, node):
        self.seen.append('Num:' + repr(node.value))

    def visit_Str(self, node):
        self.seen.append('Str:' + repr(node.value))

    def visit_NameConstant(self, node):
        self.seen.append('NameConstant:' + repr(node.value))

    def visit_Bytes(self, node):
        self.seen.append('Bytes:' + repr(node.value))

    def visit_Ellipsis(self, node):
        self.seen.append('Ellipsis')


class AllVisitor(ast.NodeVisitor):
    def __init__(self):
        self.seen = []

    def generic_visit(self, node):
        self.seen.append(type(node).__name__)
        super().generic_visit(node)


class Upper(ast.NodeTransformer):
    def visit_Name(self, node):
        node.id = node.id.upper()
        return node


class DropExpr(ast.NodeTransformer):
    def visit_Expr(self, node):
        return None


class SplitAssign(ast.NodeTransformer):
    def visit_Assign(self, node):
        return [node, ast.Expr(value=ast.Name(id='after', ctx=ast.Load()))]


class AddOne(ast.NodeTransformer):
    def visit_Constant(self, node):
        if type(node.value) is int:
            return ast.Constant(value=node.value + 1)
        return node


class DropReturnValue(ast.NodeTransformer):
    def visit_Return(self, node):
        self.generic_visit(node)
        return node

    def visit_Call(self, node):
        return None


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)

    def error(self, e):
        text = '%s: %s' % (type(e).__name__, e)
        if isinstance(e, SyntaxError):
            text = 'SyntaxError: %s @%s:%s' % (e.msg, e.lineno, e.offset)
        return re.sub(r' at 0x[0-9a-f]+', '', text)

    def do_parse(self, mode, opts, src):
        return ast.dump(ast.parse(src, mode=mode), **dump_opts(opts))

    def do_parsefv(self, version, src):
        if ',' in version:
            maj, min_ = version.split(',')
            fv = (int(maj), int(min_))
        else:
            fv = int(version)
        return ast.dump(ast.parse(src, feature_version=fv))

    def do_parsetc(self, src):
        return ast.dump(ast.parse(src, type_comments=True))

    def do_parsetcm(self, src):
        return ast.dump(ast.parse(src, mode='func_type', type_comments=True))

    def do_parsetcfv(self, version, src):
        if ',' in version:
            maj, min_ = version.split(',')
            fv = (int(maj), int(min_))
        else:
            fv = int(version)
        return ast.dump(ast.parse(src, type_comments=True,
                                 feature_version=fv))

    def do_unparse(self, mode, src):
        return ast.unparse(ast.parse(src, mode=mode))

    def do_unparsetc(self, src):
        return ast.unparse(ast.parse(src, type_comments=True))

    def do_unparsetcm(self, src):
        return ast.unparse(ast.parse(src, mode='func_type',
                                     type_comments=True))

    def do_leval(self, src=''):
        return canon(ast.literal_eval(src))

    def do_levalnode(self, src, path):
        return canon(ast.literal_eval(at(ast.parse(src), path)))

    def do_doc(self, src, path, clean):
        return repr(ast.get_docstring(at(ast.parse(src), path),
                                      clean == '1'))

    def do_cleandoc(self, text=''):
        return repr(inspect.cleandoc(text))

    def do_seg(self, src, path, padded):
        return repr(ast.get_source_segment(src, at(ast.parse(src), path),
                                           padded=padded == '1'))

    def do_walk(self, src):
        return ' '.join(type(n).__name__ for n in ast.walk(ast.parse(src)))

    def do_children(self, src, path):
        return ' '.join(type(n).__name__
                        for n in ast.iter_child_nodes(at(ast.parse(src), path)))

    def do_fields(self, src, path):
        return ', '.join('%s=%s' % (k, fmt(v)) for k, v in
                         ast.iter_fields(at(ast.parse(src), path)))

    def do_getattr(self, src, path, name):
        return fmt(getattr(at(ast.parse(src), path), name))

    def do_fixloc(self, src, paths):
        tree = ast.parse(src)
        if paths == '*':
            nodes = list(ast.walk(tree))
        else:
            nodes = [at(tree, p) for p in paths.split(',')]
        for n in nodes:
            for a in ('lineno', 'col_offset', 'end_lineno', 'end_col_offset'):
                if a in n._attributes and hasattr(n, a):
                    delattr(n, a)
        return ast.dump(ast.fix_missing_locations(tree),
                        include_attributes=True)

    def do_incr(self, src, n):
        return ast.dump(ast.increment_lineno(ast.parse(src), int(n)),
                        include_attributes=True)

    def do_copyloc(self, src, path, endnone):
        old = at(ast.parse(src), path)
        if endnone == '1':
            old.end_lineno = None
            old.end_col_offset = None
        new = ast.Name(id='x', ctx=ast.Load())
        return ast.dump(ast.copy_location(new, old), include_attributes=True)

    def do_new(self, typ, *args):
        return ast.dump(getattr(ast, typ)(*args))

    def do_visit(self, src, kind):
        tree = ast.parse(src)
        if kind == 'legacy':
            v = LegacyVisitor()
        elif kind == 'all':
            v = AllVisitor()
        else:
            v = Visitor(kind)
        v.visit(tree)
        return ' '.join(v.seen)

    def do_transform(self, src, kind):
        t = {'upper': Upper, 'dropexpr': DropExpr, 'split': SplitAssign,
             'addone': AddOne, 'dropcall': DropReturnValue}[kind]()
        tree = t.visit(ast.parse(src))
        return ast.unparse(tree) + '\n' + ast.dump(tree)


# ---- the corpus

SNIPPETS = r'''
x = 1
x = y = z
a, b = b, a
a, *b = c
[a, b] = c
(a, b), c = d
x: int = 5
x: int
(x): int = 1
a.b: str
a[0]: int = 1
x += 1
x -= y
x *= 2; x /= 3; x //= 4; x %= 5; x **= 6
x <<= 1; x >>= 1; x &= 1; x |= 1; x ^= 1; x @= m
del a, b[0], c.d
del (a, b)
pass
assert x
assert x, 'message'
import os
import os.path as p, sys
from . import a
from .. import b as c
from ...pkg.mod import (x, y as z)
from __future__ import annotations
from m import *
global a, b
nonlocal x
return
return 1, 2
raise
raise E
raise E from None
yield
x = yield y
x = yield from g
await f()
if a:\n    pass
if a:\n    pass\nelse:\n    pass
if a:\n    x\nelif b:\n    y\nelif c:\n    z\nelse:\n    w
while x:\n    break
while x:\n    continue\nelse:\n    pass
for x in y:\n    pass
for x, y in z:\n    pass\nelse:\n    pass
for (a, b) in c: pass
for x in *a, *b: pass
async def f():\n    async for x in y:\n        pass\n    async with a as b:\n        pass
with a: pass
with a as b, c as d: pass
with (a as b, c as d): pass
with (a, b): pass
with (yield): pass
try:\n    pass\nexcept:\n    pass
try:\n    pass\nexcept E as e:\n    pass\nelse:\n    pass\nfinally:\n    pass
try:\n    pass\nexcept (A, B):\n    pass
try:\n    pass\nfinally:\n    pass
try:\n    pass\nexcept* E:\n    pass\nexcept* (F, G) as g:\n    pass
def f(): pass
def f(a, b=1, *args, c, d=2, **kw): pass
def f(a, /, b, *, c): pass
def f(*args: *Ts): pass
def f(a, *args: *tuple[int, ...], b: int = 1) -> x: pass
async def f(*args: (*a, b), **k: c): pass
def f(a=1, /, b=2): pass
def f(*, a): pass
def f(a: int, *b: str, c: float = 1.0, **d: bool) -> None: pass
def f[T](x: T) -> T: pass
def f[T: int, *Ts, **P](): pass
@dec\ndef f(): pass
@a.b(c)\n@d\nclass C: pass
class C(A, B, metaclass=M, **kw):\n    x = 1
class C[T](Base[T]): pass
class C():\n    """doc"""\n    def m(self):\n        """method doc"""\n        return self
type X = int
type L[T] = list[T]
lambda: 0
lambda x, y=1, *a, k, **kw: x
lambda *, a: a
f(a, b, *c, d=1, **e)
f(x for x in y)
f(*a, *b, **c, **d)
f(a)(b)(c)
a.b.c.d
a[1]
a[1:2]
a[::2]
a[1:2, 3]
a[:, None]
a[...]
a[*b]
a[b, *c]
a[1,]
x[a:b:c]
-x
+x
~x
not x
not not x
a + b - c
a * b / c // d % e @ f
a ** b ** c
(a ** b) ** c
-a ** b
(-a) ** b
a << b >> c
a & b | c ^ d
a and b or c
a or (b and c)
(a or b) and c
a and b and c
a < b <= c > d >= e == f != g
a is b is not c
a in b not in c
not a in b
x if y else z
(x if y else z) if w else v
x if (y if z else w) else v
[x for x in y]
[x for x in y if x if z]
[x for x in y for y in z]
{x for x in y}
{k: v for k, v in d.items()}
(x for x in y)
[x async for x in y]
[(yield) for x in y]
[]
[1, 2, 3]
[*a, *b]
()
(1,)
(1, 2)
{}
{1: 2, **d, 3: 4}
{1, 2}
{*a, *b}
...
None
True
False
0
42
0x1F
0o777
0b1010
1_000_000
12345678901234567890123456789
0xFFFFFFFFFFFFFFFFFFFF
1.5
1e10
1.5e-10
1e400
0.1
1j
2.5j
1e400j
1.0
.5
5.
1_0.0_1
'abc'
"abc"
'a\'b'
"a\"b"
'a"b'
"a'b"
TQa\nbTQ
"""triple"""
'\u00e9\U0001F600'
'\N{BULLET}'
'\N{LATIN SMALL LETTER E WITH ACUTE}'
'\101\7\0'
'\z'
r'\n\d'
R'raw'
u'unicode'
b'bytes'
b'\x00\xff'
br'\x00'
rb'\d'
b'a' b'b'
'a' 'b' 'c'
u'a' 'b'
'a' u'b'
'café'
'日本'
'\ud800'
f'plain'
f'{x}'
f'{x!r}'
f'{x!s:>10}'
f'{x!a}'
f'{x:{w}.{p}f}'
f'{x=}'
f'{x = }'
f'{x=!r:^20}'
f'{{literal}}'
f'a{b}c{d}e'
f'{x}' 'y' f'{z}'
'a' f'b' 'c'
f'{"nested"}'
f'{'same'}'
f'{f'{x}'}'
f'{x:%H:%M}'
f'{3.14:.2f}'
f'{a["k"]}'
f'{ x }'
f'{x}{y}'
f"""multi\n{x}\nline"""
f'{x:\n}' if False else 0
f'\x41{x}\N{BULLET}'
rf'\d{x}'
f'{lambda: 1}' if 0 else f'{(lambda: 1)}'
f'{x,}'
f'{*a,}'
f'{yield}' if 0 else 1
(x := 5)
[y := f(x), y**2]
f(a := 1)
if (n := len(a)) > 10: pass
while chunk := read(): pass
x = (y := 1)
print(*args, sep='')
a if b else c, d
x = *a, *b
match x:\n    case 1:\n        pass
match x:\n    case 1 | 2 | 3:\n        pass\n    case _:\n        pass
match p:\n    case (0, 0):\n        pass\n    case [x, *rest]:\n        pass\n    case [*_]:\n        pass
match p:\n    case {"a": 1, **rest}:\n        pass\n    case {}:\n        pass
match p:\n    case Point(x=0, y=0):\n        pass\n    case Point(1, 2, z=3):\n        pass
match p:\n    case str() as s if s:\n        pass\n    case (1 | 2) as n:\n        pass
match p:\n    case None:\n        pass\n    case True:\n        pass\n    case -1:\n        pass\n    case 1+2j:\n        pass\n    case a.b.c:\n        pass
match a, b:\n    case x, y:\n        pass
match = 1
case = 2
type = 3
_ = match.case
x = 1 if True else 2
del x[a:b]
def f():\n    """Docstring."""\n    x = 1\n\n\n    return x
class A:\n    pass\n\nclass B:\n    pass
if x:  # comment\n    pass  # more
x = [\n    1,\n    2,\n]
x = (1 +\n     2)
x = 1 + \\n    2
x = 1 + \\\n    2
def f(\n    a,\n    b,\n):\n    pass
\ttab = 1 if 0 else 2
x = 'α' + "β"
αβγ = 1
x = a.αβ
@property\ndef x(self): return self._x
async def f(): await x; return [i async for i in a]
async def f():\n    async with a as b, c:\n        pass
global x; x = 1
a = b, = c
x = 1;
'''


# sources whose backslashes are all escapes of the string literals
ESCAPES = [
    "'\\n\\t\\r\\x00\\x7f'", "'\\a\\b\\f\\v\\0'", "b'\\n\\x80'",
    "'''a\\\nb'''", "f'\\n{x}\\t'", "'\\\nx'",
    # comments, quotes and newlines in the fields of f-strings
    "f'{a # it\\'s {\n}'", "f'{a # b\n = }'", "f'{a = # b\n!r:>{5 # c\n}}'",
    "f'''{ # a\n b # {c}\n}'''", "f'{d[\"#\"]=}'", 'f"{x:\'}"', "f'{x:\"}'",
    "f'{x:\\'}'", 'f"{x:{y=}}"', "f'{x = !s:>{y=}}'", "f'{x=:a{y=}b}'",
    "f\"\"\"{'''it's }'''}\"\"\"", 'f"{f"{x!r:{"a}"}}"}"', "f'{x:a\n}'",
    "f'{x:{5\n}}'",
    # names with letters outside ASCII are normalized
    '\uff57\uff49 = \u00b5.\uff41 + f(\uff4b=1)',
    'class \ufb01:\n    def \uff46(self, \uff41, *\uff42, \uff43=1, '
    '**\uff44): global \uff47',
    'import \uff4f.p as \uff51\nfrom \uff41.b import \uff43 as d',
    'try: pass\nexcept E as \uff45: nonlocal \uff45',
    'match x:\n    case \uff4e: pass\n    case {1: 2, **\uff52}: pass\n'
    '    case C(\uff41=1, b=[*\uff53]): pass',
    'def f[\uff34, *\uff35, **\uff36](): pass\ntype \uff37[\uff34] = 1',
    '\U0001d522lse = 1',
]


# sources that are refused, written as string literals
REFUSED = [
    'a\u20ac = 1', 'x = b\u20acc + 1', '\u20ac', '\u00b2', 'a\u00b2',
    '1\u00b2', 'x\u200b = 1', 'x = \u00a01', '\U0001f600',
    'if 1:\n  \u03b1\u2019 = 1', '\u0300a', 'x = \x01', 'a\x02b', '\x7f',
    "f'{\u20ac}'", "f'{a\u20ac}'", "f'{a # b}'", "f'{a # b'",
    "f'{ # b\n}'", "f'{a # b\n c}'", "f'{x:{y}\n}'", "f'{x:{y}\n'",
    "f'{x:\n'", "f'''{a # b'''", "f'{a!r # b\n c}'", "f'{#}'",
]


ERRORS = r'''
0o8
0o18
0b2
0b12
0o
0o1_
0xg
0x1__2
1_a
1.5_
1e
1e+
1e_1
1_e1
0_
00_1
0_8
1jx
0b1e
0o7f
x = 1abc
1.__class__
1e5_
09
1if 1 else 2
1else 2
00
1 + \x
x \ y
\
x = 1 \
[)
{)
(1, 2]
f(a, b]
(\n]
x = 1\n\x0c  y = 2
if a:\n  b\n    c
if a:\n\t  b
if a:\n\tb\n        c
if a:\n        b\n\tc
if a:\n\x0c  b
if a:\n  b\n \x0cc
\t\x0cx
x = 1\x0cy
class C:\nx
if a:\nx
if a: pass\nelif b:\nx
if a: pass\nelse:\nx
while a:\nx
for a in b:\nx
with a:\nx
try:\nx
try: pass\nexcept E:\nx
try: pass\nexcept* E:\nx
try: pass\nfinally:\nx
match a:\ncase
match a:\n case 1:\nx
async def f():\nx
@d\ndef f(\n):\nx
a, b: int
[a]: int
(a, b): int
f(): int
1: int
a + b: int
a, b += 1
f() += 1
1 += 2
del f()
del a, 1
del *a
del (a, *b)
for f() in x: pass
with a as f(): pass
x = [i for i in y] = 1
[i for i in y] = 1
a < b = 1
not a = 1
-a = 1
a if b else c = 1
lambda: 1 = 1
"s" = 1
f"{x}" = 1
None = 1
x = None = 1
True = 1
... = 1
{} = 1
{1} = 1
a.b = 1, 2 = 3
(a := 1) = 2
await x = 1
a, b.c, d[0], f() = 1
(yield x) = 1
x = yield from y = 1
[*a, 1] = 2
x = a, 1 = 2
1 = 2
f() = 1
x = f() = 1
(1) = 2
x += 1 = 2
a, 1 = 2
yield = 1
x = (yield) = 1
f(x=1)=2
x = 1 += 2
[1] = 2
del 1
for 1 in x: pass
with a as 1: pass
f'{x:a\nb}'
f'{x:\n'
f'{x:a\n}'
f'{x:\n\n}'
f'{x!r:\n}'
f'{*a}'
f'{a, *b}'
f'{yield x}'
print "x"
print x
exec "x"
[print "x"]
[a b]
[a, b c]
{a b}
{a: b c}
(a b)
f(a, b c)
x[a b]
[a "s"]
["s" a]
[a not b]
[a lambda: 1]
[match x]
[a if b else c d]
x = a b
a if b
x = {1: 2, 3}
f(**a, *b)
f(a=1, b)
f(**a, b)
f(a=1, *b, c)
f(x for x in y, 1)
f(a, b for b in c)
f(x for x in y,)
f(True=1)
f(a.b=1)
f(**a=1)
f(a=b for b in c)
f(a=)
class C(a=1, b): pass
class C(x for x in y): pass
def f(/): pass
def f(/, a): pass
def f(a, /, b, /): pass
def f(*, a, /): pass
def f(a=): pass
def f(*a=1): pass
def f(*a, *b): pass
def f(a: *b): pass
def f(**k: *b): pass
def f(*, a: *b): pass
def f(*a: *b = 1): pass
def f(*a: *): pass
def f(*a: b, *c: *d): pass
def f(*a: *b, *c): pass
def f(*a: b, *c: d): pass
def f(*a: b, *): pass
def f() -> : pass
def f() -> (a b): pass
def f() -> 1 1: pass
def f() -> a
def f() -> *a: pass
def f(**a=1): pass
def f(**a, b): pass
def f((a, b)): pass
def f(a=1, b): pass
def f(*): pass
def f(*, **k): pass
lambda x=1, y: 0
lambda *: 0
lambda *, **k: 0
lambda a=: 0
lambda (a): 0
if x\n  pass
def f()\n  pass
class C\n pass
def f(a) b:
try x:
if x: pass\nelse x:
for a in b:
if a:\n  for a in b:
try:\n  x = 1\ny = 2
try:\n  x = 1
if a:\n  try:\n    x\n  y
try:\n pass\nexcept A, B:\n pass
try:\n pass\nexcept A:\n pass\nexcept* B:\n pass
try:\n pass\nexcept*:\n pass
def if(): pass
class class: pass
import if
from x import if
from functools .import reduce
a.if
f(if=1)
match x:\n case if: pass
match x:\n case C(if=1): pass
f(a b
from x import (a, b
x = (1, 2\ny = 3
x = 1 = 2\ny = (
x = 1 = 2\ny = "abc
1 = 2\n0o8
a b\nif x:\n\tb\n        c
x = 1\n  y = 2\nz = "
def f(:
{1: *a}
{1:}
{1: 2, 3: *a}
{1: 2, 3:}
{1: 2, abc}
{**a, b}
x = 'unterminated
x = """never ends
s = f'{x'
s = f'{x
s = f'}'
s = f'{}'
s = f'{x!q}'
s = f'{x!}'
f'{x(}'
f'{x[1'
'\x4'
x=1;y="ab\u12"
'\U00110000'
b'\x4'
'\N{nope}'
'\N{bullet'
'\N'
b'é'
'a' b'b'
b'a' 'b'
0x
0o
0b
0o8
012
1__0
1_
x = (
x = [1, 2
x = )
x = ]
x = }
(]
  x = 1
if x:\npass
if x:\n    a\n  b
def f():\nreturn
x = 1 +
def f(:
class
import
from x import
@
lambda
x = yield = 1
a b
1 2
x = 1 = 2
f(**)
for x in : pass
(*a) = b
(*a)
x = (*a)
(**a)
(**a b)
[*a for x in y]
{*a for x in y}
(*a for x in y)
f(*a for x in y)
{**a for x in y}
{**a for x in y, }
[*a for]
(True := 1)
(a.b := 1)
(a[0] := 1)
(1 if x else 2 := 3)
(lambda: x := 1)
(x := y := 1)
f(in
(in)
1: print x
1: x y
(a and b):\n if x:\n  y
a+b: c = 1
'''


LEVAL = r'''
1
-1
+1
--1
0x10
1.5
-1.5
1e400
-1e400
1j
-1j
1+2j
1-2j
-1-2j
-1+0j
0-0j
-0.0-0j
1.5+2.5j
12345678901234567890+1j
-12345678901234567890
-9223372036854775808
9223372036854775808
'str'
b'bytes'
u'u'
'a' 'b'
True
False
None
...
()
(1,)
(1, 2, (3, 4))
[]
[1, [2, [3]]]
{}
{1: 2}
{'a': 1, 'b': [2, 3]}
{1: 'a', 1.0: 'b', True: 'c'}
{1, 2, 3}
{1, 1.0, True}
{True, 1}
{0.0, -0.0, 0}
{(1, 2), (1, 2)}
{'b', 'a', 'c'}
set()
{1: 'a', 2: 'b'}
{1+0j: 'x', 1: 'y'}
{2**3: 1}
{[]: 1}
{{}}
{1, [2]}
{(1, [2])}
{1: 2, **d}
set(1)
set(a=1)
x
f()
[x]
1 + 1
1 + 1j + 1j
1j + 1
'a' + 'b'
-'a'
-True
True + 1j
not 1
1 if 1 else 2
 \t 1
  (1)
(1,
1 2
'\x4'
-(1)
-(1+2j)
(1+2j)
[1, 2,]
{'k': (1, {2})}
1_000
0b11
-0x10
1e1j
12345678901234567890123456789012345678901234567890+0.5j
1e309+1j
'''


LEVAL_NODES = [
    ('x = 1', 'body.0.value'),
    ('x = (1, [2])', 'body.0.value'),
    ('x = y', 'body.0.value'),
    ('x = y', 'body.0'),
    ('x = 1', ''),
    ('f(a=1)', 'body.0.value'),
    ('x = {**a}', 'body.0.value'),
    ('x = -y', 'body.0.value'),
    ('\n\nx = [1, f()]', 'body.0.value'),
]


DOCS = [
    ('"""Module doc."""', '', '1'),
    ('"""  Module doc.\n\n    indented\n  more\n"""', '', '1'),
    ('"""  Module doc.\n\n    indented\n  more\n"""', '', '0'),
    ('x = 1', '', '1'),
    ('', '', '1'),
    ('b"bytes"', '', '1'),
    ('f"x{y}"', '', '1'),
    ('1', '', '1'),
    ('def f():\n    """Doc\n\n    body\n    """\n    pass', 'body.0', '1'),
    ('def f():\n    pass', 'body.0', '1'),
    ('async def f():\n    "doc"', 'body.0', '1'),
    ('class C:\n    "\tTab\n\tdoc"', 'body.0', '1'),
    ('class C:\n    "\tTab\n\tdoc"', 'body.0', '0'),
    ('x = 1', 'body.0', '1'),
    ('x = 1', 'body.0.value', '1'),
    ('def f():\n    "first"\n    "second"', 'body.0', '1'),
    ('u"""unicode doc"""', '', '1'),
    ('"""\n\n\n"""', '', '1'),
    ('"""line\x0bvt\x0cff"""', '', '1'),
]

CLEANDOCS = [
    '', 'x', '  x', 'first\n  second\n    third', '\n\n  a\n  b\n\n',
    '\tfirst\n\tsecond', 'a\n\tb\n        c', '   \n   ', 'a\n\n\n',
    'x\n  \u3000y\n  z', 'tab\there', 'a\r\n  b', '  lead\n  b\n c',
    'é\n  é\n   é',
]

SEGS = [
    ('x = 1', 'body.0', '0'),
    ('x = 1', 'body.0.value', '0'),
    ('x = (1 +\n     2)', 'body.0.value', '0'),
    ('x = (1 +\n     2)', 'body.0.value', '1'),
    ('if a:\n    b = [\n        1,\n    ]', 'body.0.body.0', '0'),
    ('if a:\n    b = [\n        1,\n    ]', 'body.0.body.0', '1'),
    ('if a:\n\tb = (1,\n\t2)', 'body.0.body.0.value', '1'),
    ('x = "é" + y', 'body.0.value.right', '0'),
    ('x = "é" + y', 'body.0.value', '0'),
    ('x = 1\r\ny = 2', 'body.1', '0'),
    ('x = 1\ry = 2', 'body.1', '0'),
    ('x = 1\x0cy', 'body.0', '0'),
    ('def f(a, b): pass', 'body.0.args', '0'),
    ('def f(a, b): pass', 'body.0.args.args.1', '0'),
    ('[x for x in y]', 'body.0.value.generators.0', '0'),
    ('f(x)', '', '0'),
    ('é = (1,\n 2)', 'body.0.value', '1'),
]

WALKS = [
    'x = 1', 'f(a, b=c)', 'def f(x):\n    return x + 1',
    'class C:\n    def m(self): pass', '[x for x in y if z]',
    'if a:\n    b\nelse:\n    c', 'x = {1: 2, **y}',
]

CHILDREN = [
    ('x = 1', ''), ('x = 1', 'body.0'), ('f(a, *b, c=d)', 'body.0.value'),
    ('def f(a=1, *, b): pass', 'body.0.args'), ('x', 'body.0.value'),
    ('a < b < c', 'body.0.value'), ('{1: 2, **d}', 'body.0.value'),
]

FIELDS = [
    ('x = 1', 'body.0'), ('x = 1', 'body.0.value'),
    ('x = b"b"', 'body.0.value'), ('x = 1j', 'body.0.value'),
    ('x = ...', 'body.0.value'), ('x: int', 'body.0'),
    ('def f(): pass', 'body.0'), ('from . import a', 'body.0'),
    ('x = u"u"', 'body.0.value'), ('f(x)', 'body.0.value.args.0.ctx'),
    ('x = 10**30', 'body.0.value.right'),
]

GETATTRS = [
    ('x = 1', 'body.0', 'lineno'), ('x = 1', 'body.0', 'type_comment'),
    ('x = 1', 'body.0.value', 'kind'), ('x = 1', 'body.0', 'nope'),
    ('x = 1', 'body.0.targets.0', 'id'),
    ('[x for x in y]', 'body.0.value.generators.0', 'lineno'),
    ('x = 1', 'body.0', 'end_col_offset'), ('x = 1', '', 'body'),
    ('def f(): pass', 'body.0', 'returns'),
]

FIXLOCS = [
    ('x = 1', 'body.0.value'), ('x = 1', 'body.0'),
    ('x = 1\ny = f(a)', 'body.1.value,body.1.value.args.0'),
    ('if a:\n    b = 2', 'body.0.body.0,body.0.body.0.value'),
    ('def f(a): pass', 'body.0.args.args.0'), ('x = 1\ny = 2', '*'),
    ('x = [1, 2]', 'body.0.value.elts.1'),
]

INCRS = [('x = 1', '1'), ('if a:\n    b', '3'), ('x = 1', '0'),
         ('def f(a): pass', '-1'), ('[x for x in y]', '2')]

COPYLOCS = [('x = 1', 'body.0.value', '0'), ('x = 1', 'body.0', '0'),
            ('x = 1', 'body.0', '1'), ('x = 1', 'body.0.value', '1'),
            ('[x for x in y]', 'body.0.value.generators.0', '0')]

NEWS = [
    ('Name', 'x'), ('Name',), ('Name', 'a', 'b', 'c'), ('Constant', '1'),
    ('Pass',), ('Pass', 'x'), ('alias', 'os'), ('alias', 'a', 'b'),
    ('Load',), ('keyword', 'k'), ('arg', 'a', 'b', 'c', 'd'),
]

VISITS = [
    ('x = y + f(z)', 'plain'), ('x = y + f(z)', 'deep'),
    ('def f(a):\n    def g(): b\n    return c', 'plain'),
    ('def f(a):\n    def g(): b\n    return c', 'shallow'),
    ('x = 1, "s", b"b", None, True, ..., 2.5, 3j', 'legacy'),
    ('x = [1, (2, y)]', 'all'), ('if a:\n    b = c', 'all'),
]

TRANSFORMS = [
    ('x = y + z', 'upper'), ('def f(a):\n    return a', 'upper'),
    ('a\nx = 1\nb', 'dropexpr'), ('if c:\n    d\n    e = 1', 'dropexpr'),
    ('x = 1\ny = 2', 'split'), ('if a:\n    x = 1', 'split'),
    ('x = 1 + 2.5 + f(3)', 'addone'), ('return f(x)', 'dropcall'),
    ('x = f(a, g(b))', 'dropcall'),
]

MODES = [
    ('single', 'x = 1'), ('single', 'x = 1; y = 2'), ('single', 'x = 1\ny = 2'),
    ('single', 'if x:\n  pass\n'), ('single', ''), ('single', '\n'),
    ('single', '1 + 1'), ('single', 'for x in y: pass'),
    ('single', 'for x in y: pass\n'), ('single', '@d\ndef f(): pass'),
    ('single', 'if x:\n  pass\ny = 1\n'), ('single', '# c\n'),
    ('func_type', '(int, str) -> bool'), ('func_type', '() -> None'),
    ('func_type', '(*int) -> x'), ('func_type', '(a, *b, **c) -> d'),
    ('func_type', '(**a) -> b'), ('func_type', '(*a, **b) -> c'),
    ('func_type', 'x'), ('func_type', '(a,) -> b'),
    ('func_type', '(a, *b, c) -> d'),
    ('eval', '1, 2'), ('eval', '(yield)'), ('eval', 'yield'),
    ('eval', 'x := 1'), ('eval', '*a, b'), ('eval', 'a,'), ('eval', 'x\n\n'),
    ('eval', 'lambda: 1'), ('eval', 'x = 1'), ('bad', 'x'),
]


# f-strings with a literal newline in the format spec of a single-quoted
# f-string: CPython ends the format spec text at the newline and lets a
# nested field or the closing brace follow (tokenizer.c tok_get_fstring_mode),
# with the debug text of a field behind it and the Constants the parser
# folds together. A case the port still answers differently stays in the
# list and is reported with the test run.
FSTRING_NL = [
    "f'{x:\n'",
    "f'{x:\n'abc",
    "f'{x:\n  '",
    "f'{x:\n\t'",
    "f'{x:\n#c\n'",
    "f'{x:\n#c\n'abc",
    "f'{x:\n'abc\ndef}",
    "f'{x:\n'\n}",
    "f'{x:\n''",
    "f'{x:\n'abc'",
    "f'{x:\n'abc'}",
    "f'{x:\n'a\\'b'",
    "f\"{x:\n'",
    "f\"{x:\n'abc",
    "f\"{x:\n'abc\ndef",
    "f'{x:\n\"",
    "f'{x:\n\"abc",
    "f\"{x:\n'abc'",
    "f'{x:\n\"abc\"",
    "f'{x:\n'''",
    "f'{x:\n'''abc",
    "f'{x:\n'''abc\ndef",
    "f'{x:\n''''''",
    "f'{x:\n'''x'''",
    "f'{x:\n\"\"\"",
    "f'{x:\n\"\"\"x\"\"\"",
    "f\"{x:\n'''\"",
    "f\"{x:\n'''x'''\"",
    "f'{x:\nr'abc'",
    "f'{x:\nrf'abc'",
    "f'{x:\nRB'abc'",
    "f'{x:\nxy'abc'",
    "f'{x:\nxyz'abc'",
    "f'{x:\nfr'abc",
    "f'{x:\nb'abc'",
    "f'{x:\nu'abc'",
    "f'{x:\nabc}",
    "f'{x:\nabc",
    "f'{x:\nfor}",
    "f'{x:\nabcdef}",
    "f'{x:\n  abc}",
    "f'{x:\n\n\nabc}",
    "f'{x:\n5}",
    "f'{x:\n1.5}",
    "f'{x:\n0x1F}",
    "f'{x:\n1e5}",
    "f'{x:\n1_0}",
    "f'{x:\n5",
    "f'{x:\n+}",
    "f'{x:\n**}",
    "f'{x:\n:=}",
    "f'{x:\n...}",
    "f'{x:\n->}",
    "f'{x:\n@}",
    "f'{x:\n:}",
    "f'{x:\n!}",
    "f'{x:\n,}",
    "f'{x:\n;}",
    "f'{x:\n(}",
    "f'{x:\n[}",
    "f'{x:\n)}",
    "f'{x:\n",
    "f'{x:\n  ",
    "f'{x:\n#c",
    "f'{x:\n#c\n",
    "f'{x:\n\n",
    "f'{x:\n{y}",
    "f'{x:\n{y}}",
    "f'{x:\n{y}}\n",
    "f'{x:{y}\n",
    "f'{x:\n{y}\n",
    "f'{x:\n{y}}'",
    "f'{x:a\n{y}}'",
    "f'{x:\n{y} {z}}'",
    "f'{x:\n{y}\n}'",
    "f'{x:\n{{}}}'",
    "f'{x:\n{y}z}'",
    "f'{x:\n{y}\n{z}}'",
    "f'{x:\n\\}",
    "f'{x:\n\\\n}",
    "f'{x:a{y}\n}",
    "f'{x:a{y}\n'",
    "f'{x:a{y}\ny}",
    "f'{x:ab\n'",
    "f'{x:ab\n''",
    "f'{x:ab\ncd}",
    "f'{x:a\n\n}'",
    "f'{x:\n}\n'",
    "f'{x:\n}}'",
    "f'{x:\n}}}",
    "f'{x:\n=}'",
    "f'{x:\n# }'\n}",
    "f'{x:\n# '\n}",
    "f'{x:\n# {\n}",
    "f'{x:\n{y:\n}}'",
    "f'{x:\n{y:\n}}",
    "f'{x:\n{y:z\n}}'",
    "f'{x:\n}'",
    "f'{x:\n \t }'",
    "f'{x:\n1ab}",
    "f'{x:\n1x}",
    "f'{x:\n0x}",
    "f'{x:\n1.2.3}",
    "f'{x:\n12a}",
    "f'{x:\n1e}",
    "f'{x:\n0b2}",
    "f'{x:\n1__2}",
    "f'{x:\n0x1g}",
    "f'{x:\n1j2}",
    "f'{x:\n0o17}",
    "f'{x:\n1_000}",
    "f'{x:\n0x1f}",
    "f'{x:\n2j}",
    "f'{x:\n1if}",
    "f'{x:\n1else}",
    "f'{x:\n1and}",
    "f'{x:\n1or}",
    "f'{x:\n1not}",
    "f'{x:\n1ifx}",
    "f'{x:\n12}",
    "f'{x:\n1.}",
    "f'{x:\n{y=}}'",
    "f'{x:\n  {y=}}'",
    "f'{x:y\n{z=}}'",
    "f'{x:!r\n{y=}}'",
    "f'''{x:\n{y=}}'''",
    "f'{x:\n  # c\n  {y=}}'",
    "f'{x:\n{y=}{z=}}'",
    "f'{x=:\n{y=}}'",
    "f'{x:{y=}}'",
    "f'{x:\n{y=} }'",
    "f'{x:pre{y=}post}'",
    "f'{x:a{y=}b{z=}c}'",
    "f'{x=}' ",
    "f'{x:y{z=}}'",
    "f'{x=}y{z=}'",
    "f'{x=}{y=}'",
    "f'a{x=}b'",
    "f'a{x=}{y=}b'",
    "f'{x:\n{y}{z=}}'",
    "f'{x=!r}'",
    "f'{x=:s}'",
    "f'{x=:{y=}}'",
    "f'{x:\n{y=!r}}'",
    "f'{x:y\n  {z=}}'",
    "f'{x:\n{y= } }'",
    "f'{x:\n{y =}}'",
    "f'{a:{b:{c=}}}'",
    "f'{x:{y:\n{z=}}}'",
    "f'{x:\n{y=}\n{z=}}'",
    "f'{ {1:2}=}'",
    "f'{x:{y=}:s}'",
    "f'{x=!r:s}'",
    "f'{x:\n{y=}!r}'",
    "f'''{x:\n{y=}\n{z=}'''",
    "f'{x:t\n{y=}'",
    "f'{x:\n# c\n{y=}'",
    "f'''{x:{y=}{z=}'''",
    "f'{x:\n{y=}'",
    "f'''{x:\n{y=}'''",
    "f'''{x:\n{y=}\n}'''",
    "f'''{x'''",
    "f'''{x:'''",
    "f'''{x:{y}'''",
    "f'''{x:\n{y}'''",
    "f'''{x:{y}\n}'''",
    "f'''{x:\n}'''",
    "f'{x:\n}'",
    "f'''{x:\n{y}\n{z}'''",
    "f'{x:\n  }'",
    "f'{x:\nabc}'",
    "f'{x:\n{y}abc}'",
    "f'{x:{a}\n{y}}'",
    "f'{x:\n!r}'",
    "f'''{x:\n{y}}'''",
    "f'{x:abc\n}'",
    "f'{x:{w}\n{y}}'",
    "f'{x:\n{y!r}}'",
    "f'{x:\n{y:{z}}}'",
    "f'{x:\n# c\n{y=}}'",
    "f'{x:a{y}\n}'",
    "f\"{x:\n{y}}\"",
    "f'{x!s:\n{y}}'",
    "f'{x:0\n{y}}'",
    "x = 1\nf'{x:\n{y}}'\ny = 2",
    "f'{x:\n{y}}' + f'{z:\n{w}}'",
    "f'{x:\n}'\nz = f'{w:\n{v}}'",
    "def f():\n    return f'{x:\n{y}}'\ng = 1",
]

# (feature_version, source) pairs: a refused and an accepted
# version for every CHECK_VERSION of Grammar/python.gram and
# Parser/pegen.c (the underscores of numeric literals, async
# and await as names below 3.7), and features the grammar does
# not gate (parenthesized context managers, starred
# expressions, subscripted decorators).
FEATURE_VERSION = [
    ("5", "x: int = 1"),
    ("6", "x: int = 1"),
    ("5", "x: int"),
    ("6", "x: int"),
    ("4", "a @= b"),
    ("5", "a @= b"),
    ("4", "async def f(): pass"),
    ("5", "async def f(): pass"),
    ("7", "def f(a, /, b): pass"),
    ("8", "def f(a, /, b): pass"),
    ("7", "def f(a, /): pass"),
    ("8", "def f(a, /): pass"),
    ("7", "f = lambda a, /: a"),
    ("8", "f = lambda a, /: a"),
    ("7", "lambda a, /, b: a"),
    ("8", "lambda a, /, b: a"),
    ("4", "async def f():\n    async for x in y: pass"),
    ("5", "async def f():\n    async for x in y: pass"),
    ("4", "async def f():\n    async with x: pass"),
    ("5", "async def f():\n    async with x: pass"),
    ("4", "async def f():\n    async with x:  # type: int\n        pass"),
    ("5", "async def f():\n    async with x:  # type: int\n        pass"),
    ("10", "try: pass\nexcept* E: pass"),
    ("11", "try: pass\nexcept* E: pass"),
    ("9", "match x:\n    case 1: pass"),
    ("10", "match x:\n    case 1: pass"),
    ("11", "type X = int"),
    ("12", "type X = int"),
    ("11", "def f[T](): pass"),
    ("12", "def f[T](): pass"),
    ("11", "class C[T]: pass"),
    ("12", "class C[T]: pass"),
    ("7", "(x := 1)"),
    ("8", "(x := 1)"),
    ("4", "a @ b"),
    ("5", "a @ b"),
    ("4", "async def f():\n    await x"),
    ("5", "async def f():\n    await x"),
    ("5", "async def f():\n    return [x async for x in y]"),
    ("6", "async def f():\n    return [x async for x in y]"),
    ("9", "match x"),
    ("10", "match x"),
    ("5", "x = 1_000"),
    ("6", "x = 1_000"),
    ("5", "x = 1_0.5"),
    ("6", "x = 1_0.5"),
    ("6", "async = 1"),
    ("7", "async = 1"),
    ("6", "await = 1"),
    ("7", "await = 1"),
    ("6", "async def f(): pass"),
    ("7", "with (a as b, c as d): pass"),
    ("8", "with (a as b, c as d): pass"),
    ("7", "def f(): return 1, *a"),
    ("7", "for x in *a, b: pass"),
    ("8", "@a[0].b\ndef f(): pass"),
    ("7", "@a[0].b\ndef f(): pass"),
    ("6", "x = 0x1_0"),
    ("5", "x = 0x1_0"),
    ("6", "x = 1e1_0"),
    ("5", "x = 1e1_0"),
    ("7", "def f(a, *, b): pass"),
    ("6", "def f(a, *, b): pass"),
    ("3,7", "(x := 1)"),
    ("3,8", "(x := 1)"),
    # the second alternative of the annotated assignment, whose message
    # carries an s ("Variable annotations syntax is"): parenthesized,
    # subscript and attribute targets
    ("5", "(x): int = 1"),
    ("6", "(x): int = 1"),
    ("5", "(x): int"),
    ("6", "(x): int"),
    ("5", "x[0]: int = 1"),
    ("6", "x[0]: int = 1"),
    ("5", "a.b: str"),
    ("6", "a.b: str"),
    # async with with parenthesized items, and async for and async with
    # at the top level, where the async hacks make 'async' a name below
    # 3.7 and the parser takes the keyword from 3.7 on
    ("4", "async def f():\n    async with (x): pass"),
    ("5", "async def f():\n    async with (x): pass"),
    ("4", "async for x in y: pass"),
    ("5", "async for x in y: pass"),
    ("7", "async for x in y: pass"),
    ("4", "async with x: pass"),
    ("5", "async with x: pass"),
    ("7", "async with x: pass"),
    # except* with a tuple of exceptions, match with an or pattern
    ("10", "try: pass\nexcept* (E, F): pass"),
    ("11", "try: pass\nexcept* (E, F): pass"),
    ("9", "match x:\n    case 1 | 2: pass"),
    ("10", "match x:\n    case 1 | 2: pass"),
    # type statements and type parameter lists with parameters
    ("11", "type X[T] = int"),
    ("12", "type X[T] = int"),
    ("11", "def f[*Ts](): pass"),
    ("12", "def f[*Ts](): pass"),
    # assignment expressions unparenthesized and in an if, as a tuple
    ("7", "x := 1"),
    ("8", "x := 1"),
    ("7", "if (x := 1): pass"),
    ("8", "if (x := 1): pass"),
    ("3,7", "x := 1"),
    ("3,8", "x := 1"),
    ("3,7", "if (x := 1): pass"),
    ("3,8", "if (x := 1): pass"),
    # await in an assignment
    ("4", "async def f():\n    x = await y"),
    ("5", "async def f():\n    x = await y"),
    # positional-only parameters with a default, def and lambda
    ("7", "def f(a, /, b=1): pass"),
    ("8", "def f(a, /, b=1): pass"),
    ("7", "lambda a, /, b=1: a"),
    ("8", "lambda a, /, b=1: a"),
    # async comprehensions in the other displays and nested
    ("5", "async def f():\n    return {x async for x in y}"),
    ("6", "async def f():\n    return {x async for x in y}"),
    ("5", "async def f():\n    return {x: y async for x in y}"),
    ("6", "async def f():\n    return {x: y async for x in y}"),
    ("5", "async def f():\n    return (x async for x in y)"),
    ("6", "async def f():\n    return (x async for x in y)"),
    ("5", "async def f():\n    return [x for x in y async for z in x]"),
    ("6", "async def f():\n    return [x for x in y async for z in x]"),
    # underscores in the other number forms (Parser/pegen.c)
    ("5", "x = 0b1_0"),
    ("6", "x = 0b1_0"),
    ("5", "x = 0o1_0"),
    ("6", "x = 0o1_0"),
    ("5", "x = 1_0j"),
    ("6", "x = 1_0j"),
    ("5", "x = 1_.5"),
    ("6", "x = 1_.5"),
    # async and await as names below 3.7 and as keywords from 3.7 on
    ("6", "x = async"),
    ("7", "x = async"),
    ("6", "x = await"),
    ("7", "x = await"),
    ("6", "def async(): pass"),
    ("7", "def async(): pass"),
    ("6", "def await(): pass"),
    ("7", "def await(): pass"),
    ("6", "def f():\n    async = 1"),
    ("7", "def f():\n    async = 1"),
    ("6", "class async: pass"),
    ("7", "class async: pass"),
    ("6", "import async"),
    ("7", "import async"),
    ("7", "async def f(): pass"),
    # parenthesized context managers, which the 3.12 grammar does not
    # gate, at every version around the async hacks
    ("6", "with (a as b, c as d): pass"),
    ("9", "with (a as b, c as d): pass"),
    ("6", "with (a): pass"),
    ("7", "with (a): pass"),
    ("8", "with (a): pass"),
    ("9", "with (a): pass"),
    # starred expressions, which the grammar does not gate either
    ("7", "x = *a,"),
    ("8", "x = *a,"),
    ("8", "def f(): return 1, *a"),
    ("8", "for x in *a, b: pass"),
]

# sources with '# type:' comments, parsed with
# type_comments=True: a comment at each place of the grammar
# (assignment, for, async for, with, async with, function,
# parameters with and without a comma, func_type_comment)
# and the errors of the grammar (two type comments on def,
# bare * with a type comment, a comment where none is allowed).
TYPE_COMMENTS = [
    "x = 1  # type: int",
    "x = 1  # type: ignore",
    "x = 1  # type: int\ny = 2  # type: str",
    "def f(a):  # type: (int) -> str\n    pass",
    "def f():\n    # type: () -> int\n    return 1",
    "for x in y:  # type: int\n    pass",
    "with a:  # type: int\n    pass",
    "x = 1  # type:int",
    "x = 1  #  type:  int",
    "def f(a,  # type: int\n      b): pass",
    "def f(a  # type: int\n): pass",
    "def f(a, b=1,  # type: str\n      c): pass",
    "def f(*args,  # type: x\n      **kw): pass",
    "def f(a, *, b  # type: int\n): pass",
    "async def f():\n    async for x in y:  # type: int\n        pass",
    "async def f():\n    async with x:  # type: int\n        pass",
    "x = 1; y = 2  # type: int",
    "if a:\n    x = 1  # type: int",
    "s = \"# type: int\"",
    "x = 1 # type: ignore[abc]",
    "# type: ignore\nx = 1",
    "x = 1  # type: ignore\n",
    "x = 1  # type:",
    "x = 1  # type: int   ",
    "x = 1  # type: ignored",
    "x = 1  # type: ignore_foo",
    "def f():  # type: (int) -> str\n    # type: (str) -> int\n    pass",
    "def f(*a,  # type: int\n      b): pass",
    "def f(a, /,  # type: int\n      b): pass",
    "with (a as b, c as d):  # type: int\n    pass",
    "x: int = 1  # type: int",
    "x += 1  # type: int",
    "def f() -> int:  # type: (int) -> str\n    pass",
    "for x in y:  # type: int\n    pass\nelse:\n    pass",
    "x = 1  #type:int",
    "x = 1  #ttype:tint",
    "def f(a, b):  # type: (int, str) -> bool\n    pass",
    "def f():\n    # type: ignore\n    pass",
    "x = [1,\n  2]  # type: list",
    "def f(a, # type: int\n      b=1, # type: str\n      *c # type: x\n      )"
    ": pass",
    "return 1  # type: int",
    "def f():\n    return 1  # type: int",
    "while x:  # type: int\n    pass",
    "try:  # type: int\n    pass\nexcept E: pass",
    "class C:  # type: int\n    pass",
    "import os  # type: int",
    "x = 1  # type: int # type: str",
    "def f():  # type:\n    pass",
    "@dec\ndef f():  # type: () -> int\n    pass",
    "def f():\n    for i in y:  # type: int\n        pass",
    "def f(a, # type: int\n      b=1, # type: str\n      *c # type: x\n      )"
    ":\n    # type: (...) -> None\n    pass",
    "x = 1; y = 2 # type: int",
    "x = [1,\n  2] # type: list",
    "x + 1 # type: int",
    "# type: int\nx = 1",
    "x = 1 # type: ignored",
    # more places of the grammar and more forms of the comment
    "x = y = 1  # type: int",
    "x = (1 +\n 2)  # type: int",
    "with a as b:  # type: int\n    pass",
    "def f():  # type: () -> int\n    pass",
    "def f():\n    # type: () -> int\n    pass",
    "async def f():  # type: () -> int\n    pass",
    "def f() -> int:  # type: () -> int\n    pass",
    "def f():\n    # type: () -> int\n    # type: () -> str\n    pass",
    "def f(*,  # type: int\n      b): pass",
    "def f(*  # type: int\n): pass",
    "x + 1  # type: int",
    "del x  # type: int",
    "pass  # type: int",
    "x = 1\n# type: int\ny = 2",
    "x = 1  # type: ignore[abc]",
    "x = 1  # type: ignore2",
    "# type: ignore",
    "x = 1  # type: ignore ",
    "x = 1  #type: int",
    "x = 1  # type: ",
    "x = 1  # ttype: int",
    "x = 1  #type : int",
    "x = 1  # Type: int",
    "x = [1,  # type: int\n 2]",
    "x = f(1,  # type: int\n 2)",
]

# the same without type_comments: the comments are ignored
TYPE_COMMENTS_OFF = [
    "x = 1  # type: int",
]

# func_type mode with type_comments: a '# type:' comment is a
# token the func_type rule does not take
FUNCTYPE_TC = [
    "(int, str) -> bool",
    "(int, # type: str\n str) -> bool",
    "(int) -> bool  # type: int",
    "# type: int\n(int) -> bool",
    "(int, str) -> bool # type: ignore\n",
    "() -> None",
    "(int, *str, **bool) -> None",
    "int -> str",
    "(int,) -> bool",
    "(...) -> bool",
    "(int, str) ->",
    "(int, str)",
    "((int, str)) -> bool",
    "(int,  # type: str\n str) -> bool",
    "(int  # type: str\n) -> bool",
]

# func_type mode without type_comments
FUNCTYPE_PLAIN = [
    "(int, # type: str\n str) -> bool",
    "(int,  # type: str\n str) -> bool",
    "(int) -> bool  # type: int",
]

# type_comments together with feature_version: the comment places of
# the grammar under an older grammar
TYPECOMMENTS_FV = [
    ("5", "x = 1  # type: int"),
    ("7", "def f(a, /, b):  # type: (int) -> int\n    pass"),
    ("4", "async def f():  # type: () -> int\n    pass"),
]


def stdlib_statements(limit_per_type=3, max_len=400, total=260):
    """real statements from the standard library, chosen to cover each
    node class a few times"""
    seen = {}
    out = []
    for name in sorted(os.listdir(LIB)):
        if not name.endswith('.py'):
            continue
        try:
            src = open(os.path.join(LIB, name), encoding='utf-8').read()
            tree = ast.parse(src)
        except (SyntaxError, UnicodeDecodeError):
            continue
        for node in ast.walk(tree):
            if not isinstance(node, ast.stmt):
                continue
            seg = ast.get_source_segment(src, node, padded=True)
            if not seg or len(seg) > max_len:
                continue
            seg = textwrap.dedent(seg)
            try:
                sub = ast.parse(seg)
            except SyntaxError:
                continue
            kinds = {type(n).__name__ for n in ast.walk(sub)}
            new = [k for k in kinds if seen.get(k, 0) < limit_per_type]
            if not new:
                continue
            for k in kinds:
                seen[k] = seen.get(k, 0) + 1
            out.append(seg)
            if len(out) >= total:
                return out
    return out


def src_of(line):
    """a corpus line: \\n in it is a newline"""
    return line.replace('\\n', '\n').replace('TQ', "'''")


def build():
    out = []

    def title(t):
        out.append('= ' + t)

    def step(*parts):
        out.append('|'.join(parts))

    snippets = [src_of(s) for s in SNIPPETS.strip('\n').split('\n')]
    title('parse: grammar snippets with positions')
    for s in snippets:
        step('parse', 'exec', 'a', esc(s))
    title('unparse: grammar snippets')
    for s in snippets:
        step('unparse', 'exec', esc(s))
    stdlib = stdlib_statements()
    title('parse: statements of the standard library')
    for s in stdlib:
        step('parse', 'exec', 'a', esc(s))
    title('unparse: statements of the standard library')
    for s in stdlib:
        step('unparse', 'exec', esc(s))
    title('dump options')
    for s in ['x = 1 + 2', 'def f(a):\n    return a', '[]',
              'x = f(a, b=c)', '"""doc"""\nclass C: pass']:
        for o in ['', 'n', 'a', 'a,n', 'i2', 'i0', 'it', 'a,i4', 'n,i1']:
            step('parse', 'exec', o, esc(s))
    title('modes')
    for m, s in MODES:
        step('parse', m, 'a', esc(s))
        step('unparse', m, esc(s))
    title('string escapes')
    for s in ESCAPES:
        step('parse', 'exec', 'a', esc(s))
        step('unparse', 'exec', esc(s))
    title('syntax and tokenizer errors')
    for s in ERRORS.strip('\n').split('\n'):
        s = src_of(s).replace('\\t', '\t').replace('\\x0c', '\x0c')
        step('parse', 'exec', '', esc(s))
    for s in REFUSED:
        step('parse', 'exec', '', esc(s))
    title('literal_eval')
    for s in LEVAL.strip('\n').split('\n'):
        step('leval', esc(src_of(s)))
    for s, p in LEVAL_NODES:
        step('levalnode', esc(s), p)
    title('get_docstring and cleandoc')
    for s, p, c in DOCS:
        step('doc', esc(s), p, c)
    for t in CLEANDOCS:
        step('cleandoc', esc(t))
    title('get_source_segment')
    for s, p, pad in SEGS:
        step('seg', esc(s), p, pad)
    title('walk, iter_child_nodes, iter_fields, attributes')
    for s in WALKS:
        step('walk', esc(s))
    for s, p in CHILDREN:
        step('children', esc(s), p)
    for s, p in FIELDS:
        step('fields', esc(s), p)
    for s, p, n in GETATTRS:
        step('getattr', esc(s), p, n)
    title('locations')
    for s, p in FIXLOCS:
        step('fixloc', esc(s), p)
    for s, n in INCRS:
        step('incr', esc(s), n)
    for s, p, e in COPYLOCS:
        step('copyloc', esc(s), p, e)
    title('constructors')
    for args in NEWS:
        step('new', *args)
    title('NodeVisitor and NodeTransformer')
    for s, k in VISITS:
        step('visit', esc(s), k)
    for s, k in TRANSFORMS:
        step('transform', esc(s), k)
    title('f-string format spec with a newline before a nested field')
    for s in FSTRING_NL:
        step('parse', 'exec', 'a', esc(s))
        step('unparse', 'exec', esc(s))
    title('feature_version')
    for v, s in FEATURE_VERSION:
        step('parsefv', v, esc(s))
    title('type_comments')
    for s in TYPE_COMMENTS:
        step('parsetc', esc(s))
        step('unparsetc', esc(s))
    for s in TYPE_COMMENTS_OFF:
        step('parse', 'exec', 'a', esc(s))
    for v, s in TYPECOMMENTS_FV:
        step('parsetcfv', v, esc(s))
        step('unparsetc', esc(s))
    title('func_type mode with and without type_comments')
    for s in FUNCTYPE_TC:
        step('parsetcm', esc(s))
        step('unparsetcm', esc(s))
    for s in FUNCTYPE_PLAIN:
        step('parse', 'func_type', 'a', esc(s))
    return '\n'.join(out) + '\n'


if __name__ == '__main__':
    warnings.simplefilter('ignore')
    netscript.generate('Ast', Runner(), build())
