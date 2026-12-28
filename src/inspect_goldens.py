"""Goldens of units/fpc/Inspect from CPython 3.12.13.

    /opt/py312/bin/python3.12 -u src/inspect_goldens.py [-v]

Writes units/fpc/Inspect/inspect_goldens.inc (the steps) and
units/fpc/PyObjects/pyobjects_builtins.inc (the built-in functions, classes
and methods the model knows, with their __text_signature__).

The steps are those of netscript, "verb|argument|...", with the answer of
real CPython. Source text in an argument has the escapes of netscript.

    module|NAME|SRC        write SRC to <tmp>/NAME.py and import it as NAME
    sig|PATH               str(inspect.signature(PATH))
    sigx|PATH|FLAGS        signature with follow_wrapped (f), eval_str (e)
    params|PATH            repr() of each Parameter, kind and the return
                           annotation, as formatannotation gives them
    spec|PATH              repr(inspect.getfullargspec(PATH))
    bind|PATH|ARGS|KW|P    Signature.bind (P '1': bind_partial) with the
                           list ARGS and dict KW: repr, args, kwargs, and the
                           repr after apply_defaults
    callargs|PATH|ARGS|KW  inspect.getcallargs
    preds|PATH             the inspect.is* predicates that are true
    source|PATH            getsource; lines|PATH getsourcelines with the
                           count; comments|PATH getcomments; doc|PATH getdoc;
                           file|PATH getfile; srcfile|PATH getsourcefile;
                           getmodule|PATH its __name__
    unwrap|PATH            the __qualname__ of inspect.unwrap
    mro|PATH               getmro as names
    tree|PATHS|UNIQUE      getclasstree of the comma-separated classes
    ann|PATH|EVAL          get_annotations, eval_str when EVAL is 1
    textsig|OBJ|TEXT       inspect._signature_fromstr(Signature, OBJ, TEXT)
                           with OBJ one of builtins.len (bound to a module),
                           builtins.dict.get (unbound), builtins.list().append
                           (bound to an object)
    param|NAME|KIND|DEF|ANN  repr(Parameter(NAME, KIND, ...)); DEF and ANN
                           are Python literals, '' for empty
    signew|SPEC...         str(Signature([...])) of Parameters NAME:KIND[:DEF]
    cleandoc|TEXT, indentsize|LINE, modname|PATH, getblock|LINE|LINE...

A PATH is a module name (or builtins) and attributes, dotted; a part
ending in '()' is object.__new__ of that class. Addresses in reprs are
written 0x?. An error answers with its class name and str()."""

import builtins
import importlib
import inspect
import os
import re
import sys
import types

import netscript

DIR = '/tmp/inspect_goldens'  # in the reprs of the goldens
ADDR = re.compile(r' at 0x[0-9a-f]+')

KINDS = ['POSITIONAL_ONLY', 'POSITIONAL_OR_KEYWORD', 'VAR_POSITIONAL',
         'KEYWORD_ONLY', 'VAR_KEYWORD']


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


def clean(s):
    return ADDR.sub(' at 0x?', s)


def resolve(path):
    parts = path.split('.')
    obj = sys.modules[parts[0]]
    for p in parts[1:]:
        inst = p.endswith('()')
        if inst:
            p = p[:-2]
        obj = getattr(obj, p)
        if inst:
            obj = obj.__new__(obj)
    return obj


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)
        os.makedirs(DIR, exist_ok=True)
        sys.path.insert(0, DIR)

    def error(self, e):
        return clean('%s: %s' % (type(e).__name__, e))

    def do_module(self, name, src):
        path = os.path.join(DIR, name + '.py')
        with open(path, 'w', encoding='utf-8', newline='') as f:
            f.write(src)
        sys.modules.pop(name, None)
        importlib.invalidate_caches()
        importlib.import_module(name)
        return ''

    def do_sig(self, path):
        return clean(str(inspect.signature(resolve(path))))

    def do_sigx(self, path, flags):
        return clean(str(inspect.signature(
            resolve(path), follow_wrapped='f' in flags,
            eval_str='e' in flags)))

    def do_params(self, path):
        sig = inspect.signature(resolve(path))
        out = ['%r %s' % (p, p.kind.name) for p in sig.parameters.values()]
        if sig.return_annotation is not sig.empty:
            out.append('-> ' + inspect.formatannotation(
                sig.return_annotation))
        out.append(repr(sig))
        return clean('; '.join(out))

    def do_spec(self, path):
        return clean(repr(inspect.getfullargspec(resolve(path))))

    def do_bind(self, path, args, kw, partial='0'):
        sig = inspect.signature(resolve(path))
        a, k = eval(args), eval(kw)
        ba = (sig.bind_partial if partial == '1' else sig.bind)(*a, **k)
        out = [repr(ba), repr(ba.args), repr(ba.kwargs)]
        ba.apply_defaults()
        out.append(repr(ba))
        return clean('; '.join(out))

    def do_callargs(self, path, args, kw):
        return clean(repr(inspect.getcallargs(resolve(path), *eval(args),
                                              **eval(kw))))

    def do_preds(self, path):
        obj = resolve(path)
        names = ['ismodule', 'isclass', 'ismethod', 'ismethoddescriptor',
                 'isdatadescriptor', 'isfunction', 'isgeneratorfunction',
                 'iscoroutinefunction', 'isasyncgenfunction', 'isbuiltin',
                 'isroutine', 'isabstract', 'iscode', 'isgetsetdescriptor',
                 'ismemberdescriptor', 'ismethodwrapper']
        return ' '.join(n for n in names if getattr(inspect, n)(obj))

    def do_source(self, path):
        return inspect.getsource(resolve(path))

    def do_lines(self, path):
        lines, lnum = inspect.getsourcelines(resolve(path))
        return '%d %d' % (lnum, len(lines))

    def do_comments(self, path):
        return repr(inspect.getcomments(resolve(path)))

    def do_doc(self, path):
        return repr(inspect.getdoc(resolve(path)))

    def do_file(self, path):
        return inspect.getfile(resolve(path)).replace(DIR, '<dir>')

    def do_srcfile(self, path):
        f = inspect.getsourcefile(resolve(path))
        return repr(f if f is None else f.replace(DIR, '<dir>'))

    def do_getmodule(self, path):
        m = inspect.getmodule(resolve(path))
        return repr(m if m is None else m.__name__)

    def do_unwrap(self, path):
        return inspect.unwrap(resolve(path)).__qualname__

    def do_mro(self, path):
        return ' '.join(c.__qualname__ for c in inspect.getmro(resolve(path)))

    def do_tree(self, paths, unique):
        return clean(repr(inspect.getclasstree(
            [resolve(p) for p in paths.split(',')], unique == '1')))

    def do_ann(self, path, ev):
        return clean(repr(inspect.get_annotations(resolve(path),
                                                  eval_str=ev == '1')))

    def do_textsig(self, path, text):
        return clean(str(inspect._signature_fromstr(
            inspect.Signature, resolve(path), text)))

    def do_param(self, name, kind, default, ann):
        kw = {}
        if default:
            kw['default'] = eval(default)
        if ann:
            kw['annotation'] = eval(ann)
        k = int(kind) if kind.lstrip('-').isdigit() else \
            getattr(inspect.Parameter, kind, kind)
        p = inspect.Parameter(name, k, **kw)
        return '%r %s' % (p, p.kind.name)

    def do_signew(self, *specs):
        ps = []
        for s in specs:
            name, kind, *rest = s.split(':', 2)
            kw = {'default': eval(rest[0])} if rest else {}
            ps.append(inspect.Parameter(name, getattr(inspect.Parameter,
                                                      kind), **kw))
        return str(inspect.Signature(ps))

    def do_cleandoc(self, text=''):
        return repr(inspect.cleandoc(text))

    def do_indentsize(self, line=''):
        return str(inspect.indentsize(line))

    def do_modname(self, path):
        return repr(inspect.getmodulename(path))

    def do_getblock(self, *lines):
        return repr(inspect.getblock(list(lines)))


# ---- the modules of the steps ----

M1 = '''"""Module m1.

    More about it."""
# comment for f
#   second line
def f(a, b=2, *args, c, d=4, **kw):
    """Doc of f.

        Indented more.
    """
    return a

def g(x, y, /, z=None, *, w: int = 5) -> str:
    pass

def h(): return 1

async def co(a):
    await a

async def ag():
    yield 1

def gen():
    yield 1

def nested():
    def inner():
        yield 2
    return 3

lam = lambda x, y=1: x

#
# block comment
#
class C:
    """Class C."""
    attr = 1

    def __init__(self, p, q='q'):
        self.p = p

    def method(self, r):
        "method doc"

    @classmethod
    def cm(cls, s): pass

    @staticmethod
    def sm(t, u=()): pass

    @property
    def prop(self):
        return 1

    class Inner:
        def deep(self, *a): pass

class D(C):
    def method(self, r):
        pass

class E:
    pass

class F(D, E):
    """F."""

def kwonly(*, a, b=1): pass

def defaults(a=None, b=True, c=1.5, d='s', e=b'b', f=(1, 2), g=[1], h={'k': 1}, i=-1, j=..., k=1j): pass

def varonly(*args, **kwargs): pass

def ann(a: int, b: str = 'x', *c: float, d: 'C', **e: C) -> list: pass

def fwd(a: 'int', b: 'C') -> 'str': pass
'''

M2 = '''import functools
from functools import wraps, partial
import abc
from typing import List, Optional, Dict, Any, Union, Callable, Tuple

def deco(func):
    @functools.wraps(func)
    def wrapper(*args, **kwargs):
        return func(*args, **kwargs)
    return wrapper

def plain_deco(func):
    def wrapper(*args, **kwargs):
        return func(*args, **kwargs)
    return wrapper

@deco
def wrapped(a, b=1):
    """Wrapped doc."""

@deco
@deco
def twice(x, *, y):
    pass

@plain_deco
def hidden(q):
    pass

def base(a, b, c=3, *, d, e=5, **kw):
    pass

p1 = partial(base, 1)
p2 = partial(base, 1, 2, d=4)
p3 = functools.partial(base, b=2)
p4 = partial(base, e=9)
p5 = partial(p1, 2)

def posonly(a, b, /, c):
    pass

pp = partial(posonly, 1)
ppk = partial(posonly, c=3)

class Meta(type):
    def __call__(cls, q, r=1):
        pass

class WithMeta(metaclass=Meta):
    def __init__(self, x):
        pass

class New:
    def __new__(cls, a, b=2):
        pass

class NewInit:
    def __new__(cls, *args):
        pass
    def __init__(self, a):
        pass

class InitOnly:
    def __init__(self, a, *, b):
        pass

class Sub(InitOnly):
    pass

class Empty:
    pass

class FromDict(dict):
    pass

class Base(abc.ABC):
    @abc.abstractmethod
    def run(self, x):
        pass

class Impl(Base):
    def run(self, x):
        return x

class Callme:
    def __call__(self, a, b):
        pass

def typed(a: List[int], b: Optional[str] = None, c: Dict[str, Any] = {},
          d: Union[int, str] = 1, e: Callable[[int], str] = None,
          f: list[int] = (), g: int | None = None, h: Tuple[int, ...] = ()
          ) -> Dict[str, List[int]]:
    pass

def stringy(a: 'List[int]', b: 'Optional[New]') -> 'New':
    pass
'''

M3 = '''#!/usr/bin/env python
# -*- coding: utf-8 -*-
# Module comment one.
# Module comment two.

import os

def first():
    # inside
    x = (1,
         2)
    return x
    # trailing comment

    # after blank


def second(a,
           b):
    s = """
not code
"""
    return s

if True:
    def conditional():
        pass

class Outer:
    # comment before method
    def m(self):
        pass

    class Mid:
        class Leaf:
            pass

def after(): pass  # same line
square = lambda v: v * v
pair = (lambda a: a,
        lambda b: b)
'''


def builtins_table():
    """the built-in objects of the model: (path, kind, text signature,
    bases or self kind)"""
    rows = []
    classes = ['object', 'type', 'int', 'bool', 'float', 'complex', 'str',
               'bytes', 'bytearray', 'list', 'tuple', 'dict', 'set',
               'frozenset', 'range', 'slice', 'property', 'staticmethod',
               'classmethod', 'BaseException', 'Exception', 'ValueError',
               'TypeError', 'AttributeError', 'memoryview', 'enumerate', 'zip', 'map',
               'filter', 'reversed', 'super']
    # the other exceptions, in the order of their definition
    aliases = []
    for name, obj in vars(builtins).items():
        if isinstance(obj, type) and name not in classes:
            if obj.__name__ == name:
                classes.append(name)
            elif name != '__loader__':
                aliases.append((name, 'alias', '', obj.__name__))
    for name in sorted(dir(builtins)):
        obj = getattr(builtins, name)
        if isinstance(obj, types.BuiltinFunctionType):
            rows.append((name, 'function', obj.__text_signature__ or '', ''))
    for name in classes:
        cls = getattr(builtins, name)
        rows.append((name, 'class', cls.__text_signature__ or '',
                     ' '.join(b.__name__ for b in cls.__bases__)))
        for attr, v in vars(cls).items():
            kind = type(v).__name__
            if kind in ('method_descriptor', 'classmethod_descriptor',
                        'wrapper_descriptor', 'builtin_function_or_method',
                        'getset_descriptor', 'member_descriptor'):
                ts = getattr(v, '__text_signature__', None) or ''
                rows.append((name + '.' + attr, kind, ts, ''))
            elif v is None:
                rows.append((name + '.' + attr, 'NoneType', '', ''))
            elif attr == '__module__':
                # ExceptionGroup is made like a class of Python code
                rows.append((name + '.' + attr, 'str', v, ''))
            elif kind == 'staticmethod' and isinstance(
                    v.__func__, types.BuiltinFunctionType):
                ts = v.__func__.__text_signature__ or ''
                rows.append((name + '.' + attr, kind, ts, ''))
    return rows + aliases


def write_builtins():
    rows = builtins_table()
    path = os.path.join(netscript.UNITS, 'PyObjects',
                        'pyobjects_builtins.inc')
    with open(path, 'w', newline='\n') as f:
        f.write('{ Generated by src/inspect_goldens.py from CPython 3.12: the '
                'built-in objects of the model\n  with their '
                '__text_signature__. Do not edit. }\nconst\n')
        f.write('  BUILTIN_ROWS: array[0..%d] of TBuiltinRow = (\n'
                % (len(rows) - 1))
        f.write(',\n'.join('    (Path: %s; Kind: %s; TextSig: %s; Bases: %s)'
                           % tuple(netscript.quote(x) for x in r)
                           for r in rows))
        f.write(');\n')
    print(len(rows), 'built-in rows')


def build():
    out = []

    def title(t):
        out.append('= ' + t)

    def step(*parts):
        out.append('|'.join(parts))

    title('modules')
    step('module', 'm1', esc(M1))
    step('module', 'm2', esc(M2))
    step('module', 'm3', esc(M3))

    title('signature of functions, methods and classes')
    for p in ['m1.f', 'm1.g', 'm1.h', 'm1.co', 'm1.ag', 'm1.gen', 'm1.lam',
              'm1.C', 'm1.C.__init__', 'm1.C.method', 'm1.C().method',
              'm1.C.cm', 'm1.C().cm', 'm1.C.sm', 'm1.C().sm', 'm1.C.prop',
              'm1.C.Inner.deep', 'm1.C.Inner().deep', 'm1.D', 'm1.E', 'm1.F',
              'm1.kwonly', 'm1.defaults', 'm1.varonly', 'm1.ann', 'm1.fwd',
              'm1.C()', 'm1', 'm1.C.attr',
              'm2.wrapped', 'm2.twice', 'm2.hidden', 'm2.deco', 'm2.base',
              'm2.p1', 'm2.p2', 'm2.p3', 'm2.p4', 'm2.p5', 'm2.pp', 'm2.ppk',
              'm2.Meta', 'm2.WithMeta', 'm2.New', 'm2.NewInit', 'm2.InitOnly',
              'm2.Sub', 'm2.Empty', 'm2.FromDict', 'm2.Base', 'm2.Impl',
              'm2.Base.run', 'm2.Callme', 'm2.Callme()', 'm2.typed',
              'm2.stringy', 'm2.Impl().run',
              'm3.first', 'm3.second', 'm3.conditional', 'm3.Outer.m',
              'm3.square', 'm3.after',
              'builtins.len', 'builtins.print', 'builtins.max',
              'builtins.object', 'builtins.int', 'builtins.str',
              'builtins.dict', 'builtins.type', 'builtins.range',
              'builtins.dict.get', 'builtins.dict.fromkeys',
              'builtins.list.append', 'builtins.list().append',
              'builtins.str.join', 'builtins.str.maketrans',
              'builtins.object.__init__', 'builtins.int.__add__',
              'builtins.sorted', 'builtins.divmod', 'builtins.getattr',
              'builtins.iter', 'builtins.property', 'builtins.Exception',
              'builtins.ValueError', 'builtins.bytes.hex', 'builtins.zip']:
        step('sig', p)
        step('params', p)
    for p, fl in [('m2.wrapped', ''), ('m2.wrapped', 'f'),
                  ('m2.twice', ''), ('m1.fwd', 'fe'), ('m2.stringy', 'fe'),
                  ('m2.typed', 'fe')]:
        step('sigx', p, fl)

    title('getfullargspec')
    for p in ['m1.f', 'm1.g', 'm1.h', 'm1.C', 'm1.C.method',
              'm1.C().method', 'm1.C().cm', 'm1.ann', 'm1.defaults',
              'm1.kwonly', 'm1.varonly', 'm1.lam', 'm2.wrapped', 'm2.p2',
              'm2.typed', 'm2.Empty', 'm2.New', 'builtins.len',
              'builtins.dict.get', 'builtins.int', 'm1.C.attr',
              'builtins.list().append']:
        step('spec', p)

    title('Signature.bind and getcallargs')
    binds = [
        ('m1.f', '[1]', "{'c': 3}"), ('m1.f', '[1, 2, 3, 4]', "{'c': 5, 'x': 6}"),
        ('m1.f', '[1]', '{}'), ('m1.f', '[]', "{'c': 1}"),
        ('m1.f', '[1]', "{'a': 2, 'c': 3}"), ('m1.g', '[1, 2]', '{}'),
        ('m1.g', '[1, 2, 3]', "{'w': 4}"), ('m1.g', '[1]', '{}'),
        ('m1.g', '[1, 2, 3, 4]', '{}'), ('m1.g', '[]', "{'x': 1, 'y': 2}"),
        ('m1.g', '[1, 2]', "{'q': 1}"), ('m1.h', '[1]', '{}'),
        ('m1.h', '[]', "{'a': 1}"), ('m1.kwonly', '[]', "{'a': 1}"),
        ('m1.kwonly', '[1]', '{}'), ('m1.kwonly', '[]', '{}'),
        ('m1.varonly', '[1, 2]', "{'k': 3}"), ('m1.varonly', '[]', '{}'),
        ('m1.C().method', '[1]', '{}'), ('m1.C', "['p']", '{}'),
        ('m1.defaults', '[]', '{}'), ('m1.defaults', '[0]', "{'k': 2}"),
        ('m2.posonly', '[1, 2]', "{'c': 3}"),
        ('m2.posonly', '[1]', "{'b': 2, 'c': 3}"),
        ('m2.base', '[1, 2]', "{'d': 4, 'z': 0}"),
        ('m2.p2', '[]', '{}'), ('m2.p1', '[2]', "{'d': 1}"),
        ('builtins.len', '[[1]]', '{}'), ('builtins.len', '[]', "{'obj': 1}"),
        ('builtins.dict.get', "[{}, 'k']", '{}'),
    ]
    for p, a, k in binds:
        step('bind', p, a, k, '0')
        step('bind', p, a, k, '1')
    for p, a, k in [
            ('m1.f', '[1]', "{'c': 3}"), ('m1.f', '[1, 2, 3]', "{'c': 3, 'z': 1}"),
            ('m1.f', '[]', '{}'), ('m1.f', '[1]', '{}'),
            ('m1.g', '[1, 2]', '{}'), ('m1.g', '[1]', '{}'),
            ('m1.g', '[1, 2, 3, 4]', '{}'), ('m1.g', '[1, 2, 3, 4, 5]', "{'w': 1}"),
            ('m1.h', '[1]', '{}'), ('m1.h', '[1, 2]', '{}'),
            ('m1.kwonly', '[]', '{}'), ('m1.kwonly', '[]', "{'a': 1}"),
            ('m1.kwonly', '[1]', "{'a': 1}"), ('m1.varonly', '[1]', "{'q': 2}"),
            ('m1.defaults', '[]', '{}'), ('m1.f', '[1]', "{'a': 1, 'c': 1}"),
            ('m1.f', '[1]', "{'zz': 1, 'c': 1}"), ('m2.base', '[]', '{}'),
            ('m2.base', '[1]', '{}'), ('m2.base', '[1, 2, 3, 4]', "{'d': 1}"),
            ('m2.base', '[1, 2, 3, 4, 5]', "{'d': 1, 'e': 2}"),
            ('m2.posonly', '[1, 2, 3]', '{}'), ('m2.posonly', '[1]', '{}'),
            ('m1.lam', '[1]', '{}'), ('m1.lam', '[]', '{}')]:
        step('callargs', p, a, k)

    title('predicates')
    for p in ['m1', 'm1.f', 'm1.co', 'm1.ag', 'm1.gen', 'm1.nested', 'm1.lam',
              'm1.C', 'm1.C()', 'm1.C.method', 'm1.C().method', 'm1.C.cm',
              'm1.C.sm', 'm1.C.__dict__', 'm1.C.attr', 'm2.Base', 'm2.Impl',
              'm2.wrapped', 'm2.p1', 'm2.Meta', 'm2.Callme()',
              'builtins.len', 'builtins.dict.get', 'builtins.list().append',
              'builtins.object.__init__', 'builtins.int', 'builtins.property',
              'builtins.dict.fromkeys', 'builtins.str.maketrans',
              'builtins.int.real', 'builtins.slice.start',
              'builtins.object().__init__', 'm1.f.__code__']:
        step('preds', p)

    title('source')
    srcs = ['m1', 'm1.f', 'm1.g', 'm1.h', 'm1.co', 'm1.ag', 'm1.nested',
            'm1.lam', 'm1.C', 'm1.C.__init__', 'm1.C.method', 'm1.C().method',
            'm1.C.cm', 'm1.C.sm', 'm1.C.Inner', 'm1.C.Inner.deep', 'm1.D',
            'm1.D.method', 'm1.E', 'm1.F', 'm1.defaults', 'm2.wrapped',
            'm2.twice', 'm2.hidden', 'm2.deco', 'm2.Meta', 'm2.Base.run',
            'm2.typed', 'm3', 'm3.first', 'm3.second', 'm3.conditional',
            'm3.Outer', 'm3.Outer.m', 'm3.Outer.Mid', 'm3.Outer.Mid.Leaf',
            'm3.after', 'm3.square', 'm1.f.__code__',
            'builtins.len', 'builtins.int', 'm2.p1', 'm1.C()', 'm1.C.attr',
            'm1.C.prop']
    for p in srcs:
        step('source', p)
        step('lines', p)
        step('comments', p)
    for p in ['m1', 'm1.f', 'm1.g', 'm1.C', 'm1.C.method', 'm1.D.method',
              'm1.D', 'm1.F', 'm1.E', 'm1.C().method', 'm1.C.Inner',
              'm2.wrapped', 'm2.Impl.run', 'm2.Base.run', 'm3', 'm1.lam',
              'm1.C.prop', 'm1.C.cm', 'm1.C.sm', 'm1.C()', 'm2.p1']:
        step('doc', p)
    for p in ['m1', 'm1.f', 'm1.C', 'm1.C.method', 'm1.C().method',
              'm1.f.__code__', 'builtins', 'builtins.len', 'builtins.int',
              'm1.C()', 'm2.p1']:
        step('file', p)
        step('srcfile', p)
    for p in ['m1', 'm1.f', 'm1.C', 'm1.C().method', 'm2.wrapped',
              'builtins.len', 'builtins.int', 'm2.p1', 'm1.C()']:
        step('getmodule', p)
    for p in ['m2.wrapped', 'm2.twice', 'm2.hidden', 'm1.f']:
        step('unwrap', p)

    title('classes')
    for p in ['m1.C', 'm1.D', 'm1.F', 'm1.E', 'm1.C.Inner', 'm2.FromDict',
              'm2.Impl', 'm2.Meta', 'builtins.bool', 'builtins.object']:
        step('mro', p)
    for ps, u in [('m1.C,m1.D,m1.E,m1.F', '0'), ('m1.C,m1.D,m1.E,m1.F', '1'),
                  ('m1.F', '0'), ('m1.D,m1.C', '0'), ('m2.Impl,m2.Base', '1')]:
        step('tree', ps, u)
    for p, e in [('m1.ann', '0'), ('m1.fwd', '0'), ('m1.fwd', '1'),
                 ('m2.stringy', '1'), ('m2.typed', '0'), ('m1.f', '0'),
                 ('m1.C', '0'), ('m1', '0'), ('m2.wrapped', '0')]:
        step('ann', p, e)

    title('text signatures')
    for t in ['($module, obj, /)', '($self, key, default=None, /)',
              '($self, object, /)', '(a, b=1, *args, c, d=2, **kw)',
              '($type, iterable, value=None, /)', '(x, y=sys.maxsize)',
              '(a=1+2, b=3-1, c=1|2)', '(a=-1, b=None, c=True, d="s")',
              '(a, /, b, *, c)', '($cls, /)', '(a: int)', '(a=x)',
              '(a=[1])', '(a', '', '()', '($self)', '(*, a=b"b")',
              '(a=1.5, b=2j)']:
        for o in ['builtins.len', 'builtins.dict.get', 'builtins.list().append']:
            step('textsig', o, esc(t))

    title('Parameter and Signature')
    for args in [('a', 'POSITIONAL_ONLY', '', ''),
                 ('a', 'POSITIONAL_OR_KEYWORD', '1', ''),
                 ('a', 'VAR_POSITIONAL', '', ''),
                 ('a', 'VAR_POSITIONAL', '1', ''),
                 ('a', 'VAR_KEYWORD', 'None', ''),
                 ('a', 'KEYWORD_ONLY', "'x'", 'int'),
                 ('a', 'KEYWORD_ONLY', '', "'str'"),
                 ('a', 'VAR_KEYWORD', '', 'dict'),
                 ('.0', 'POSITIONAL_OR_KEYWORD', '', ''),
                 ('.1', 'KEYWORD_ONLY', '', ''),
                 ('.x', 'POSITIONAL_OR_KEYWORD', '', ''),
                 ('def', 'POSITIONAL_OR_KEYWORD', '', ''),
                 ('def', 'POSITIONAL_ONLY', '', ''),
                 ('1a', 'POSITIONAL_ONLY', '', ''),
                 ('', 'POSITIONAL_ONLY', '', ''),
                 ('a', '5', '', ''), ('a', '-1', '', ''), ('a', '2', '', ''),
                 ('a', 'BAD', '', ''), ('é', 'POSITIONAL_ONLY', '', ''),
                 ('a', 'POSITIONAL_ONLY', '[1, 2]', 'list[int]'),
                 ('a', 'POSITIONAL_ONLY', '', 'None')]:
        step('param', *args)
    for specs in [['a:POSITIONAL_ONLY', 'b:POSITIONAL_OR_KEYWORD'],
                  ['a:POSITIONAL_OR_KEYWORD', 'b:POSITIONAL_ONLY'],
                  ['a:KEYWORD_ONLY', 'b:VAR_POSITIONAL'],
                  ['a:VAR_KEYWORD', 'b:KEYWORD_ONLY'],
                  ['a:POSITIONAL_OR_KEYWORD:1', 'b:POSITIONAL_OR_KEYWORD'],
                  ['a:POSITIONAL_ONLY:1', 'b:POSITIONAL_OR_KEYWORD'],
                  ['a:POSITIONAL_OR_KEYWORD:1', 'b:KEYWORD_ONLY'],
                  ['a:POSITIONAL_OR_KEYWORD', 'a:KEYWORD_ONLY'],
                  ['a:KEYWORD_ONLY', 'b:KEYWORD_ONLY:2'],
                  ['a:POSITIONAL_ONLY'], [],
                  ['a:VAR_POSITIONAL', 'b:VAR_KEYWORD'],
                  ['a:POSITIONAL_ONLY', 'b:KEYWORD_ONLY']]:
        step('signew', *specs)

    title('cleandoc, indentsize, getmodulename, getblock')
    for t in ['', 'one', '  one  ', 'one\n  two\n    three',
              '\n\n  a\n  b\n\n', 'first\n\tsecond\n        third',
              '   lead\n      x\n\n      y\n   ', 'a\n \n  b',
              'x\n\n\n', '\n', '  \n  ', 'a\n  b\n c']:
        step('cleandoc', esc(t))
    for t in ['', 'x', '  x', '\tx', ' \t x', '    ', '\t\t', '  # c']:
        step('indentsize', esc(t))
    for t in ['a.py', '/x/y/mod.py', 'pkg/m.pyc', 'm.so', 'm.abi3.so',
              'm.cpython-312-x86_64-linux-gnu.so', 'm.txt', 'm', '.py',
              'm.pyw', 'dir.py/', 'a.b.py']:
        step('modname', t)
    blocks = [
        ['def f():\n', '    return 1\n', 'x = 2\n'],
        ['def f():\n', '    return 1\n', ')\n'],
        ['def f():\n', '    return (1\n'],
        ['def f():\n', '    x=1\n', '  y=2\n'],
        ['def f():\n', '    s="""\n'],
        ['def f(): pass\n', 'x\n'],
        ['    lambda: 1)\n'],
        ['  lambda x: (x,\n', '   2))\n', 'z\n'],
        ['@d\n', 'def f():\n', '    pass\n', 'y\n'],
        ['@d(1,\n', '   2)\n', 'class C:\n', '  a = 1\n', '\n', 'b\n'],
        ['class C:\n', '    def m(self):\n', '        pass\n', '    # c\n',
         '\n', '    x = 1\n', 'y = 2\n'],
        ['def f():\n', '    pass\n', '    # same\n', '  # less\n',
         '# none\n', 'z\n'],
        ['x = 1\n'], ['if 1:\n', '    pass\n'],
        ['def f():\n', '\tpass\n', '        x\n'],
        ['async def f():\n', '    await x\n', 'y\n'],
        ['def f(a,\n', '      b):\n', '    pass\n', 'g\n'],
        ['def f(): return 1  # c\n', '# after\n'],
    ]
    for b in blocks:
        step('getblock', *[esc(l) for l in b])
    return '\n'.join(out) + '\n'


if __name__ == '__main__':
    write_builtins()
    netscript.generate('Inspect', Runner(), build())
