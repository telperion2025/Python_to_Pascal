"""Goldens of units/fpc/TypesX from CPython 3.12.

    python3.12 -u src/typesx_goldens.py [-v]

Writes units/fpc/TypesX/types_source.inc (the docstring, the functions
and the classes of Lib/types.py), units/fpc/PyObjects/pyobjects_kinds.inc
(the built-in classes that are no names of the builtins, with their
attributes) and units/fpc/TypesX/typesx_goldens.inc, steps of netscript,
"verb|argument|...", with the answer of real CPython:

    module|NAME|SRC       import the module NAME of source SRC
    eval|EXPR             repr(eval(EXPR, vars(m)))
    set|NAME|EXPR         vars(m)[NAME] = eval(EXPR)
    attr|EXPR|NAME        repr(getattr(eval(EXPR), NAME))
    eq|EXPR|EXPR          repr(eval(EXPR) == eval(EXPR))
    is|EXPR|EXPR          repr(eval(EXPR) is eval(EXPR))
    type|EXPR             repr(type(eval(EXPR)))
    isinst|EXPR|EXPR      repr(isinstance(eval(EXPR), eval(EXPR)))
    issub|EXPR|EXPR       repr(issubclass(eval(EXPR), eval(EXPR)))
    vars|EXPR             the sorted names of vars(eval(EXPR))
    newclass|VAR|NAME|BASES|KWDS|NS
                          vars(m)[VAR] = types.new_class(NAME, BASES, KWDS,
                          lambda ns: ns.update(NS)), and its repr
    item|EXPR|KEY         repr(eval(EXPR)[KEY])

The expressions are evaluated in the module of the last module step.
The functions of MODEL that call `native` are written in Pascal by the
test. Addresses in reprs are written 0x?. An error answers with its class
name and str()."""

import ast
import builtins
import importlib
import os
import re
import sys
import types

import netscript

DIR = '/tmp/types_goldens'
ADDR = re.compile(r' at 0x[0-9a-f]+')


def clean(s):
    return ADDR.sub(' at 0x?', s)


def esc(s):
    return (s.replace('\\', '\\\\').replace('\n', '\\n')
            .replace('|', '\\p'))


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)
        os.makedirs(DIR, exist_ok=True)
        sys.path.insert(0, DIR)
        self.ns = None

    def error(self, e):
        return clean('%s: %s' % (type(e).__name__, e))

    def ev(self, expr):
        return eval(expr, self.ns)

    def do_module(self, name, src):
        with open(os.path.join(DIR, name + '.py'), 'w', encoding='utf-8',
                  newline='') as f:
            f.write(src)
        sys.modules.pop(name, None)
        importlib.invalidate_caches()
        self.ns = vars(importlib.import_module(name))
        return ''

    def do_eval(self, expr):
        return clean(repr(self.ev(expr)))

    def do_set(self, name, expr):
        self.ns[name] = self.ev(expr)
        return ''

    def do_attr(self, expr, name):
        return clean(repr(getattr(self.ev(expr), name)))

    def do_eq(self, a, b):
        return repr(self.ev(a) == self.ev(b))

    def do_is(self, a, b):
        return repr(self.ev(a) is self.ev(b))

    def do_type(self, expr):
        return clean(repr(type(self.ev(expr))))

    def do_isinst(self, a, b):
        return repr(isinstance(self.ev(a), self.ev(b)))

    def do_issub(self, a, b):
        return repr(issubclass(self.ev(a), self.ev(b)))

    def do_vars(self, expr):
        return ' '.join(sorted(n for n in vars(self.ev(expr))
                               if n not in ('__doc__', '__module__')))

    def do_newclass(self, var, name, bases, kwds, ns):
        ns = self.ev(ns)
        c = types.new_class(self.ev(name), self.ev(bases), self.ev(kwds),
                            lambda d: d.update(ns))
        self.ns[var] = c
        return clean(repr(c))

    def do_item(self, expr, key):
        return clean(repr(self.ev(expr)[key]))


MODEL = '''"""a module of the goldens of types"""
import types
from abc import ABCMeta, abstractmethod
from typing import Generic, List, NamedTuple, Protocol, TypedDict, TypeVar

T = TypeVar('T')


def native(name, args, kwds):
    return (name, args, tuple(sorted(kwds.items())))


def nget(self):
    """nget's doc"""
    return native('nget', (self,), {})


def nget2(self):
    return native('nget2', (self,), {})


@abstractmethod
def nabs(self):
    return native('nabs', (self,), {})


def nset(self, value):
    raise ValueError('nset %r' % (value,))


def ndel(self):
    raise ValueError('ndel')


class E1:
    def __mro_entries__(self, bases):
        return (A, B)


class E0:
    def __mro_entries__(self, bases):
        return ()


class EBad:
    def __mro_entries__(self, bases):
        return 1


class A:
    """A's doc"""
    x = 1


class B:
    pass


class AB(A, B):
    pass


class Meta(type):
    pass


class Meta2(type):
    pass


class SubMeta(Meta):
    pass


class PrepMeta(type):
    @classmethod
    def __prepare__(cls, name, bases, **kwds):
        return {'prepared': (cls.__name__, name, bases,
                             tuple(sorted(kwds.items())))}

    def __new__(cls, name, bases, ns, **kwds):
        return type.__new__(cls, name, bases, ns)

    def __init__(cls, name, bases, ns, **kwds):
        pass


class PrepBad(type):
    @classmethod
    def __prepare__(cls, name, bases, **kwds):
        return 1


class WM(metaclass=Meta):
    pass


class WM2(metaclass=Meta2):
    pass


class WSM(metaclass=SubMeta):
    pass


class Abc(metaclass=ABCMeta):
    @abstractmethod
    def f(self):
        pass


class Init:
    @classmethod
    def __init_subclass__(cls, **kwds):
        cls.seen = tuple(sorted(kwds.items()))


class Box(Generic[T]):
    pass


class IntBox(Box[int], A):
    pass


class LS(list[str]):
    pass


class NT(NamedTuple):
    x: int


class TD(TypedDict):
    x: int


class NS(types.SimpleNamespace):
    pass


class DCA(types.DynamicClassAttribute):
    pass


class Dyn:
    @types.DynamicClassAttribute
    def value(self):
        """value's doc"""
        return 1

    @DCA
    def name(self):
        return 2

    get = types.DynamicClassAttribute(nget)
    absget = types.DynamicClassAttribute(nabs)
    none = types.DynamicClassAttribute()


class Call:
    def __call__(self):
        pass


def f(a, b=2, /, c=3, *args, d, e=5, **kw):
    """f's doc"""


def gen():
    yield 1


@types.coroutine
def tgen():
    yield 1


@types.coroutine
def plain(x):
    """plain's doc"""
    return x


async def co():
    pass


async def agen():
    yield 1


lam = lambda x: x
a = A()
e1 = E1()
e0 = E0()
ebad = EBad()
dyn = Dyn()
call = Call()
ns1 = types.SimpleNamespace(a=1, b='x')
nsub = NS(z=(1, 2))
'''

# the classes of type(...) that are no names of the builtins
KINDS = ['NoneType', 'FunctionType', 'CodeType', 'MethodType',
         'BuiltinFunctionType', 'WrapperDescriptorType', 'MethodWrapperType',
         'MethodDescriptorType', 'ClassMethodDescriptorType',
         'GetSetDescriptorType', 'MemberDescriptorType', 'ModuleType',
         'MappingProxyType', 'CellType', 'GeneratorType', 'CoroutineType',
         'AsyncGeneratorType', 'TracebackType', 'FrameType', 'EllipsisType',
         'NotImplementedType', 'GenericAlias', 'UnionType',
         'SimpleNamespace']


def build():
    out = []

    def title(t):
        out.append('= ' + t)

    def step(*parts):
        out.append('|'.join(esc(p) if i else p for i, p in enumerate(parts)))

    title('the names')
    step('module', 'm', MODEL)
    step('eval', 'types.__all__')
    step('eval', 'types.__doc__')
    for n in types.__all__:
        step('eval', 'types.' + n)
        for a in ['__name__', '__qualname__', '__module__']:
            step('attr', 'types.' + n, a)
        if isinstance(getattr(types, n), type):
            step('attr', 'types.' + n, '__mro__')
            step('type', 'types.' + n)
            if getattr(types, n) is not types.DynamicClassAttribute:
                step('vars', 'types.' + n)
                step('attr', 'types.' + n, '__text_signature__')
    for n in ['new_class', 'resolve_bases', 'prepare_class',
              'get_original_bases', 'coroutine', '_calculate_meta',
              'DynamicClassAttribute']:
        step('attr', 'types.' + n, '__doc__')

    title('the types of objects')
    objs = ['f', 'lam', 'gen', 'co', 'f.__code__', 'a', 'A', 'WM', 'call',
            'AB.__init__', 'a.__init__', 'len', 'str.upper', '"a".upper',
            'dict.fromkeys', 'dict.__dict__["fromkeys"]', 'object.__init__',
            'types', 'A.__dict__', 'None', '...', 'Ellipsis',
            'NotImplemented', 'list[int]', 'int | str', 'ns1',
            'type.__call__', 'type.mro', 'f.__call__', 'f.__init__',
            'types.MethodType(f, 1)', '1', '"s"', '[1]', '(1,)', '{"a": 1}',
            'a.__str__', 'str.join', 'types.FunctionType.__code__',
            'types.FunctionType.__globals__', 'types.CodeType.replace',
            'types.CodeType.co_flags', 'types.MappingProxyType.get',
            'types.ModuleType.__init__', 'f.__code__.replace',
            'types.GeneratorType.send', 'types.CoroutineType.throw',
            'types.AsyncGeneratorType.asend', 'types.CellType.cell_contents',
            'types.FrameType.f_back', 'types.TracebackType.tb_next',
            'types.GenericAlias.__origin__', 'types.UnionType.__args__']
    objs = [o for o in objs if '__dict__["' not in o]
    for e in objs:
        step('type', e)
        step('attr', e, '__class__')
        # the path of Lib and the attributes the model leaves out
        if e not in ('types', 'A.__dict__'):
            step('eval', e)
    for e, t in [('f', 'types.FunctionType'), ('lam', 'types.LambdaType'),
                 ('f', 'types.MethodType'), ('gen', 'types.GeneratorType'),
                 ('co', 'types.CoroutineType'), ('f.__code__',
                                                 'types.CodeType'),
                 ('len', 'types.BuiltinFunctionType'),
                 ('"a".upper', 'types.BuiltinMethodType'),
                 ('types', 'types.ModuleType'),
                 ('None', 'types.NoneType'), ('...', 'types.EllipsisType'),
                 ('NotImplemented', 'types.NotImplementedType'),
                 ('list[int]', 'types.GenericAlias'),
                 ('int | str', 'types.UnionType'),
                 ('List[int]', 'types.GenericAlias'),
                 ('a', 'types.FunctionType'),
                 ('A.__dict__', 'types.MappingProxyType'),
                 ('str.upper', 'types.MethodDescriptorType'),
                 ('object.__init__', 'types.WrapperDescriptorType'),
                 ('a.__init__', 'types.MethodWrapperType'),
                 ('nsub', 'types.SimpleNamespace'), ('ns1', 'NS'),
                 ('types.CodeType.co_flags', 'types.MemberDescriptorType'),
                 ('types.FunctionType.__code__',
                  'types.GetSetDescriptorType'),
                 ('f', '(int, types.FunctionType)')]:
        step('isinst', e, t)
    for a, b in [('types.FunctionType', 'object'),
                 ('types.NoneType', 'types.NoneType'),
                 ('NS', 'types.SimpleNamespace'),
                 ('types.UnionType', 'types.GenericAlias')]:
        step('issub', a, b)
    for a, b in [('types.FunctionType', 'types.LambdaType'),
                 ('types.BuiltinFunctionType', 'types.BuiltinMethodType'),
                 ('types.FunctionType', 'types.MethodType'),
                 ('types.NoneType', 'None.__class__')]:
        step('is', a, b)

    title('the constructors: errors')
    for n in types.__all__:
        t = getattr(types, n)
        if not isinstance(t, type) or n == 'DynamicClassAttribute':
            continue
        for a in ['', '1', '1, 2', 'x=1', '1, 2, 3', '1, 2, 3, 4',
                  '1, 2, 3, 4, 5, 6, 7']:
            step('eval', 'types.%s(%s)' % (n, a))

    title('FunctionType')
    G = '{"__name__": "gm"}'
    for a in ['f.__code__, ' + G, 'f.__code__, {}', 'f.__code__, 1',
              'f.__code__, %s, "g"' % G, 'f.__code__, %s, 1' % G,
              'f.__code__, %s, None, (1, 2)' % G,
              'f.__code__, %s, None, [1]' % G,
              'f.__code__, %s, None, None, 1' % G,
              'f.__code__, %s, None, None, ()' % G,
              'f.__code__, %s, argdefs=(9,)' % G,
              'code=f.__code__, globals=%s, name="n"' % G,
              'f.__code__, %s, name="n", zz=1' % G,
              'f.__code__, name="n"',
              'f.__code__, %s, "a", None, None, 1' % G,
              'f.__code__, %s, "a", None, None, 1, 2' % G]:
        step('eval', 'types.FunctionType(%s)' % a)
    step('set', 'g', 'types.FunctionType(f.__code__, %s, "g", (7, 8))' % G)
    for a in ['__name__', '__qualname__', '__module__', '__defaults__',
              '__kwdefaults__', '__doc__', '__code__', '__annotations__']:
        step('attr', 'g', a)
    step('attr', 'types.FunctionType(f.__code__, {})', '__module__')
    step('is', 'g.__code__', 'f.__code__')

    title('CodeType')
    for a in ['co_name', 'co_qualname', 'co_argcount']:
        step('attr', 'plain.__code__', a)
    for e in ['f', 'gen', 'co', 'agen', 'tgen', 'lam', 'A']:
        for a in ['co_name', 'co_qualname', 'co_argcount', 'co_filename',
                  'co_posonlyargcount', 'co_kwonlyargcount',
                  'co_firstlineno']:
            step('attr', e + '.__code__', a)
    for e in ['f', 'gen', 'co', 'agen', 'tgen', 'lam']:
        step('attr', e + '.__code__', 'co_flags')
    for a in ['', 'co_name="n"', 'co_flags=3', 'co_firstlineno=99',
              'co_filename="x.py"', 'co_qualname="q.n"', 'co_name=1',
              'co_flags="a"', 'co_zz=1', '1', 'co_firstlineno=-1',
              'co_argcount=-1', 'co_filename=1', 'co_qualname=1']:
        step('eval', 'f.__code__.replace(%s)' % a)
    step('attr', 'f.__code__.replace(co_flags=3)', 'co_flags')
    step('attr', 'f.__code__.replace(co_qualname="q.n")', 'co_qualname')
    step('is', 'f.__code__.replace()', 'f.__code__')
    step('eq', 'f.__code__.replace()', 'f.__code__')
    step('eq', 'f.__code__.replace(co_name="z")', 'f.__code__')

    title('MethodType')
    for a in ['f, 1', 'f, None', '1, 2', 'len, [1]', 'a, 1', 'call, 1',
              'A, "x"', 'str.upper, "x"', 'f, 1, 2', 'f', 'lam, a',
              'types.MethodType(f, 1), 2']:
        step('eval', 'types.MethodType(%s)' % a)
    for a in ['__self__', '__func__', '__name__', '__doc__', '__module__']:
        step('attr', 'types.MethodType(f, 1)', a)
    for a, b in [('types.MethodType(f, a)', 'types.MethodType(f, a)'),
                 ('types.MethodType(f, a)', 'types.MethodType(lam, a)'),
                 ('types.MethodType(f, a)', 'types.MethodType(f, A())'),
                 ('types.MethodType(f, 1)', 'f')]:
        step('eq', a, b)
    step('eval', 'types.MethodType(nget, 5)()')

    title('ModuleType')
    for a in ['"x"', '"x", "doc"', '"x", None', 'name="y", doc=3',
              '"x", "a", "b"', '"x", zz=1', 'doc=1', '"a.b"', '"it\'s"']:
        step('eval', 'types.ModuleType(%s)' % a)
    for a in ['__name__', '__doc__', '__loader__', '__package__', '__spec__',
              '__file__', 'zz', '__dict__']:
        step('attr', 'types.ModuleType("x", "d")', a)
    step('attr', 'types.ModuleType("x")', '__doc__')

    title('SimpleNamespace')
    for a in ['', 'a=1', 'b=1, a="x"', 'a=1, b=types.SimpleNamespace(c=2)',
              '1', '{"a": 1}', 'x=f, y=A']:
        step('eval', 'types.SimpleNamespace(%s)' % a)
    for e in ['nsub', 'NS()', 'ns1.a', 'ns1.b', 'ns1.c', 'nsub.z',
              'ns1.__dict__', 'NS', 'ns1.__repr__()',
              'types.SimpleNamespace.__repr__(ns1)',
              'types.SimpleNamespace.__repr__', 'ns1.__eq__(1)',
              'ns1.__eq__(ns1)', 'ns1.__eq__', 'ns1.__reduce__()',
              'nsub.__reduce__()', 'NS(1)']:
        step('eval', e)
    for a, b in [('ns1', 'ns1'),
                 ('ns1', 'types.SimpleNamespace(b="x", a=1)'),
                 ('ns1', 'types.SimpleNamespace(a=1)'),
                 ('ns1', 'types.SimpleNamespace(a=2, b="x")'),
                 ('ns1', 'NS(a=1, b="x")'), ('NS(a=1, b="x")', 'ns1'),
                 ('ns1', '{"a": 1, "b": "x"}'), ('ns1', '1'),
                 ('types.SimpleNamespace()', 'NS()'),
                 ('types.SimpleNamespace(a=1)',
                  'types.SimpleNamespace(a=True)'),
                 ('types.SimpleNamespace(a=types.SimpleNamespace(b=1))',
                  'types.SimpleNamespace(a=types.SimpleNamespace(b=1))')]:
        step('eq', a, b)

    title('MappingProxyType')
    for a in ['{}', '{"a": 1}', '{"a": A}', '[1]', '(1,)', '"abc"', 'None',
              'types.MappingProxyType({"a": 1})', 'A', 'a', 'mapping={"a": 1}',
              '{"a": 1}, 2', 'zz=1']:
        step('eval', 'types.MappingProxyType(%s)' % a)
    P = 'types.MappingProxyType({"a": 1, "b": A})'
    for m in ['copy()', 'get("a")', 'get("z")', 'get("z", 5)', 'get("b", 5)',
              'get()', 'copy(1)',
              '__len__()', '__contains__("a")', '__contains__("z")',
              '__getitem__("a")', '__getitem__("z")']:
        step('eval', P + '.' + m)
    step('item', P, 'a')
    step('item', P, 'z')
    step('item', 'A.__dict__', 'x')
    step('item', 'types.FunctionType.__dict__', '__code__')
    step('eval', 'A.__dict__.get("x")')
    step('eval', 'A.__dict__.get("nope")')
    for a, b in [(P, P), (P, '{"a": 1, "b": A}'),
                 (P, 'types.MappingProxyType({"a": 1})'),
                 ('{"a": 1}', 'types.MappingProxyType({"a": 1})')]:
        step('eq', a, b)

    title('CellType')
    for a in ['', '1', '"a"', 'f']:
        step('eval', 'types.CellType(%s)' % a)
        step('attr', 'types.CellType(%s)' % a, 'cell_contents')
        step('type', 'types.CellType(%s)' % a)
    for a, b in [('types.CellType(1)', 'types.CellType(1)'),
                 ('types.CellType(1)', 'types.CellType(2)'),
                 ('types.CellType()', 'types.CellType()'),
                 ('types.CellType()', 'types.CellType(1)')]:
        step('eq', a, b)

    title('GenericAlias')
    for a in ['list, int', 'list, (int, str)', 'A, T', 'list, ()',
              'list, (int,)', 'dict, (str, T)', '1, 2', 'list, "x"',
              'types.SimpleNamespace, int', 'f, int', 'list, [int, str]',
              'origin=list, args=int', 'list']:
        step('eval', 'types.GenericAlias(%s)' % a)
    for e in ['types.GenericAlias(list, int)', 'types.GenericAlias(A, T)',
              'dict[str, T]', 'list[int]']:
        for a in ['__origin__', '__args__', '__parameters__', 'append', 'x',
                  '__module__', '__name__', '__doc__', '__mro_entries__',
                  '__class__', '__unpacked__']:
            if a != '__doc__' or 'A' in e.split('(')[-1]:
                step('attr', e, a)
    for a, b in [('types.GenericAlias(list, int)', 'list[int]'),
                 ('types.GenericAlias(list, int)', 'list[str]'),
                 ('types.GenericAlias(list, (int,))', 'list[int]'),
                 ('int | str', 'str | int'), ('int | str', 'int | bytes')]:
        step('eq', a, b)
    for e in ['types.GenericAlias(A, T)[int]', 'int | None', 'A | None',
              'types.GenericAlias(A, int) | str']:
        step('eval', e)

    title('resolve_bases')
    for e in ['()', '(A,)', '(A, B)', '(e1,)', '(e0,)', '(A, e0, B)',
              '(e1, B)', '(ebad,)', '(1, 2)', '[A, B]', '[A, e1]', '1',
              '(List[int],)', '(list[int],)', '(Generic[T], A)', '(f,)',
              '(NamedTuple,)', '(TypedDict,)', '(Box[int], e1)',
              '(int | str,)', '(a,)', '(e0, e0)', '(None,)', '"ab"', '{}']:
        step('eval', 'types.resolve_bases(%s)' % e)
    for e in ['()', '(A,)', '(1, 2)', '(e0,)', '[A]']:
        out.append('set|tmp|' + esc(e))
        step('is', 'types.resolve_bases(tmp)', 'tmp')
    step('eval', 'types.resolve_bases()')
    step('eval', 'types.resolve_bases((), 1)')
    step('eval', 'types.resolve_bases(bases=(e1,))')

    title('prepare_class')
    for a in ['', '"C"', '"C", (A,)', '"C", (WM,)', '"C", (WM, WSM)',
              '"C", (WSM, WM)', '"C", (WM, WM2)', '"C", (), None',
              '"C", (), {"metaclass": Meta}', '"C", (A,), {"metaclass": Meta}',
              '"C", (WSM,), {"metaclass": Meta}',
              '"C", (WM,), {"metaclass": SubMeta}',
              '"C", (WM,), {"metaclass": Meta2}', '"C", (), {"a": 1}',
              '"C", (A,), {"metaclass": PrepMeta, "z": 1, "a": 2}',
              '"C", (), {"metaclass": f}', '"C", (), 1', '"C", (), []',
              '"C", (Abc,)', '"C", (1,)', '"C", 1', '1',
              'name="C", bases=(WM,), kwds={"q": A}', '"C", (), {}, 1',
              '"C", [WM]', '"C", (), kwds={"metaclass": 5}']:
        step('eval', 'types.prepare_class(%s)' % a)
    step('set', 'kw', '{"metaclass": Meta, "b": 1}')
    step('eval', 'types.prepare_class("C", (), kw)')
    step('eval', 'kw')
    for a in ['type, ()', 'Meta, (WSM,)', 'SubMeta, (WM,)',
              'Meta, (WM2,)', 'Meta, (A, WM, WSM)', 'Meta2, (WM, WM2)',
              'type, (WM, A)']:
        step('eval', 'types._calculate_meta(%s)' % a)

    title('new_class')
    for a in ['', '"C"', '"C", (A,)', '"C", (A, B)', '"C", (e1,)',
              '"C", (e0,)', '"C", (WM,)', '1', '"C", 1',
              '"C", [A]', '"C", (A, A)', '"C", (A, AB)', '"C", (bool,)',
              '"C", (types.FunctionType,)', '"C", (types.NoneType,)',
              '"C", (types.GenericAlias,)', '"C", (types.UnionType,)',
              '"C", (types.ModuleType,)', '"C", (types.SimpleNamespace,)',
              '"C", (types.MethodType,)', '"C", (types.CodeType,)',
              '"C", (types.EllipsisType,)', '"C", (types.CellType,)',
              '"C", (types.MappingProxyType,)', '"C", (range,)',
              '"C", (slice,)', '"C", (memoryview,)', '"C", (int,)',
              '"C", (types.GeneratorType,)', '"C", (property,)',
              '"C", (), {"a": 1}', '"C", (A,), {"a": 1, "b": 2}',
              '"C", (Init,), {"a": 1}', '"C", (WM, WM2)',
              '"C", (), {"metaclass": Meta, "z": 1}',
              '"C", (), {"metaclass": PrepMeta, "z": 1}',
              '"C", (), {"metaclass": PrepBad}',
              '"C", (), {"metaclass": Meta}', '"C", (), {"metaclass": 5}',
              '"C", (List[int],)', '"C", (Box[int],)', '"a b"', '""',
              'name="C", bases=(A,), kwds=None, exec_body=None',
              '"C", (), None, 5', '"C", (), None, None, 1', '"C", zz=1',
              '"C", (a,)', '"C", (None,)']:
        step('eval', 'types.new_class(%s)' % a)
    ATTRS = ['__name__', '__qualname__', '__module__', '__bases__',
             '__mro__', '__doc__']
    for var, name, bases, kwds, ns, attrs in [
            ('C1', '"C1"', '(A,)', 'None', '{"y": 2, "x": 5}', ['x', 'y']),
            ('C2', '"C2"', '()', '{}', '{"__doc__": "the doc"}', []),
            ('C3', '"C3"', '(e1,)', 'None', '{}', ['__orig_bases__', 'x']),
            ('C4', '"C4"', '(e0,)', 'None', '{}', ['__orig_bases__']),
            ('C5', '"C5"', '(Box[int], A)', 'None', '{}',
             ['__orig_bases__', '__parameters__']),
            ('C6', '"C6"', '(Generic[T],)', 'None', '{}',
             ['__orig_bases__', '__parameters__']),
            ('C7', '"C7"', '(list[int],)', 'None', '{}',
             ['__orig_bases__']),
            ('C8', '"C8"', '(WM,)', 'None', '{"f": f}', ['f']),
            ('C9', '"C9"', '(A,)', '{"metaclass": SubMeta}', '{}', []),
            ('C10', '"C10"', '()',
             '{"metaclass": PrepMeta, "b": 1, "a": A}', '{"k": 1}',
             ['prepared', 'k']),
            ('C11', '"C11"', '(Init,)', '{"b": 1, "a": 2}', '{}', ['seen']),
            ('C12', '"C12"', '(Init,)', 'None', '{}', ['seen']),
            ('C13', '"C13"', '(Abc,)', 'None', '{}', ['f']),
            ('C14', '"C14"', '()', 'None',
             '{"__qualname__": "X.C14", "__module__": "mm"}', []),
            ('C15', '"C15"', '()', 'None', '{"__qualname__": 1}', []),
            ('C16', '"C16"', '(A, e0, B)', 'None', '{}',
             ['__orig_bases__']),
            ('C17', '"C17"', '()', 'None', '{"__eq__": f}', ['__hash__']),
            ('C18', '"C18"', '()', 'None', '{"__slots__": ()}',
             ['__slots__'])]:
        step('newclass', var, name, bases, kwds, ns)
        if var == 'C15':
            continue
        for a in ATTRS + attrs:
            step('attr', var, a)
        step('type', var)
        # the instances of a list subclass have no value in the model
        if var != 'C7':
            step('eval', var + '()')
        step('eval', 'types.get_original_bases(%s)' % var)
        step('is', var + '.__class__', 'type')

    title('get_original_bases')
    for e in ['A', 'AB', 'int', 'object', 'IntBox', 'LS', 'NT', 'TD', 'Box',
              '1', 'a', 'f', 'types', 'None', '"x"', 'e1', 'list[int]',
              'type', 'WM', 'ns1', 'int | str']:
        step('eval', 'types.get_original_bases(%s)' % e)
    step('eval', 'types.get_original_bases()')
    step('eval', 'types.get_original_bases(cls=A)')

    title('DynamicClassAttribute')
    for e in ['Dyn.value', 'Dyn.name', 'Dyn.get', 'Dyn.absget', 'Dyn.none',
              'dyn.get', 'dyn.none', 'dyn.absget', 'Dyn.zz',
              'types.DynamicClassAttribute()',
              'types.DynamicClassAttribute(1, 2, 3, 4, 5)',
              'types.DynamicClassAttribute(zz=1)', 'DCA(nget)']:
        step('eval', e)
    for var, e in [('d1', 'types.DynamicClassAttribute(nget)'),
                   ('d2', 'types.DynamicClassAttribute(nget, nset, ndel)'),
                   ('d3', 'types.DynamicClassAttribute(nget, doc="D")'),
                   ('d4', 'types.DynamicClassAttribute(fset=nset)'),
                   ('d5', 'types.DynamicClassAttribute(nabs)'),
                   ('d6', 'd1.setter(nset)'), ('d7', 'd6.deleter(ndel)'),
                   ('d8', 'd2.getter(nget2)'), ('d9', 'd3.getter(nget)'),
                   ('d10', 'd4.getter(nget)'),
                   ('d11', 'DCA(nget).setter(nset)'),
                   ('d12', 'types.DynamicClassAttribute(nget2, doc="")')]:
        step('set', var, e)
        step('type', var)
        for a in ['fget', 'fset', 'fdel', '__doc__', 'overwrite_doc',
                  '__isabstractmethod__']:
            step('attr', var, a)
        step('eval', var + '.__get__(a)')
        step('eval', var + '.__get__(a, A)')
        step('is', var + '.__get__(None, A)', var)
        step('eval', var + '.__set__(a, 3)')
        step('eval', var + '.__delete__(a)')
    step('eval', 'd1.__get__()')
    step('eval', 'd1.setter()')

    title('coroutine')
    for e in ['f', 'gen', 'co', 'agen', 'lam', 'len', 'A', 'call', '1',
              'None', 'a', 'str.upper', 'types.MethodType(f, 1)']:
        step('eval', 'types.coroutine(%s)' % e)
    for e in ['gen', 'co', 'tgen']:
        step('is', 'types.coroutine(%s)' % e, e)
    for e in ['f', 'agen', 'lam', 'len', 'A']:
        for a in ['__name__', '__qualname__', '__doc__', '__module__',
                  '__wrapped__']:
            if a != '__doc__' or e != 'len':
                step('attr', 'types.coroutine(%s)' % e, a)
    for a in ['__name__', '__doc__', '__wrapped__', '__qualname__']:
        step('attr', 'plain', a)
    step('eval', 'types.coroutine()')
    step('eval', 'types._GeneratorWrapper')
    step('eval', 'types._GeneratorWrapper(ns1).__iter__()')
    step('attr', 'types._GeneratorWrapper(f)', '__name__')
    step('attr', 'types._GeneratorWrapper(ns1)', '__name__')
    return '\n'.join(out) + '\n'


def types_source():
    """the docstring, the defs and the classes of Lib/types.py"""
    with open(types.__file__, encoding='utf-8') as f:
        src = f.read()
    lines = src.splitlines(keepends=True)
    tree = ast.parse(src)
    out = [ast.get_source_segment(src, tree.body[0])]
    for node in tree.body:
        if (isinstance(node, (ast.FunctionDef, ast.ClassDef)) and
                node.name not in ('_f', '_g', '_C', '_ag', '_c',
                                  '_cell_factory')):
            if node.decorator_list:
                raise SystemExit('a decorator on ' + node.name)
            out.append(''.join(lines[node.lineno - 1:node.end_lineno]))
    out.append('__all__ = %r\n' % types.__all__)
    return '\n\n'.join(out)


def no_base_types():
    """the names of the built-in classes that cannot be subclassed"""
    classes = [getattr(types, n) for n in KINDS]
    classes += [v for n, v in sorted(vars(builtins).items())
                if isinstance(v, type) and n == v.__name__]
    return [c.__name__ for c in classes if not c.__flags__ & (1 << 10)]


def write_source():
    path = os.path.join(netscript.UNITS, 'TypesX', 'types_source.inc')
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write('{ The docstring, the functions and the classes of '
                'Lib/types.py of CPython %s,\n  and its __all__, written by '
                'src/typesx_goldens.py }\n\n' % sys.version.split()[0])
        f.write('const\n  TYPES_SOURCE =\n    %s;\n'
                % netscript.quote(types_source()))
        names = no_base_types()
        f.write('  { the built-in classes without Py_TPFLAGS_BASETYPE }\n'
                '  NO_BASE_TYPES: array[0..%d] of string = (\n    %s);\n'
                % (len(names) - 1, ',\n    '.join("'%s'" % n for n in names)))


def kind_rows():
    """(path, kind, text signature, module of a class)"""
    rows = []
    for n in KINDS:
        cls = getattr(types, n)
        name = cls.__name__
        if cls.__bases__ != (object,):
            raise SystemExit('the bases of ' + name)
        rows.append((name, 'class', cls.__text_signature__ or '',
                     cls.__module__))
        for attr, v in vars(cls).items():
            kind = type(v).__name__
            if v is None:
                rows.append((name + '.' + attr, 'NoneType', '', ''))
            elif kind in ('method_descriptor', 'classmethod_descriptor',
                          'wrapper_descriptor', 'getset_descriptor',
                          'builtin_function_or_method', 'member_descriptor'):
                ts = getattr(v, '__text_signature__', None) or ''
                rows.append((name + '.' + attr, kind, ts, ''))
            elif attr not in ('__doc__', '__module__'):
                raise SystemExit('%s.%s is a %s' % (name, attr, kind))
    return rows


def write_kinds():
    rows = kind_rows()
    path = os.path.join(netscript.UNITS, 'PyObjects', 'pyobjects_kinds.inc')
    with open(path, 'w', newline='\n') as f:
        f.write('{ Generated by src/typesx_goldens.py from CPython 3.12: the '
                'built-in classes that are\n  no names of the builtins, with '
                'their attributes. Do not edit. }\nconst\n')
        f.write('  KIND_ROWS: array[0..%d] of TBuiltinRow = (\n'
                % (len(rows) - 1))
        f.write(',\n'.join('    (Path: %s; Kind: %s; TextSig: %s; Bases: %s)'
                           % tuple(netscript.quote(x) for x in r)
                           for r in rows))
        f.write(');\n')


if __name__ == '__main__':
    write_source()
    write_kinds()
    netscript.generate('TypesX', Runner(), build())
