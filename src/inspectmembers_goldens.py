"""Goldens of units/fpc/Inspect/test_InspectMembers from CPython 3.12.13.

    /opt/py312/bin/python3.12 -u src/inspectmembers_goldens.py [-v]

Writes units/fpc/Inspect/inspectmembers_goldens.inc: steps like those of
inspect_goldens.py, about the members of objects and the names that
functions load.

    module|NAME|SRC        write SRC to <tmp>/NAME.py and import it as NAME
    dir|PATH               dir()
    members|PATH|PRED      getmembers, with the predicate inspect.PRED;
    smembers|PATH|PRED     getmembers_static
    classify|PATH          classify_class_attrs
    static|PATH|NAME|DEF   getattr_static, with a default when DEF is given
    closure|PATH           getclosurevars, the names of each part sorted
    getargs|PATH           getargs of the code of the function
    argvalues|PATH|DICT|F  formatargvalues with the arguments of the
                           function and the values DICT; F is 1 for
                           formatting functions of one's own
    base|PATH              __base__
    typeparams|PATH        __type_params__, sig and get_annotations, as they
                           are and with eval_str

What the model of objects does not have is left out: __builtins__,
__cached__, __loader__ and __spec__ of a module, and __closure__ and
__builtins__ of a function (its __globals__ are too long); the
docstrings of built-in classes are None. Mappings and
sets are written with sorted names."""

import builtins
import inspect
import types

import inspect_goldens
import netscript
from inspect_goldens import clean, esc, resolve

NOT_MODELLED = ('__builtins__', '__cached__', '__loader__', '__spec__',
                '__closure__', '__globals__')

# the docstrings that are None in the model
BUILTIN_DOCS = {id(v.__doc__) for v in vars(builtins).values()
                if isinstance(v, type)}
for t in (types.FunctionType, types.ModuleType, types.MethodType,
          types.CodeType, types.GenericAlias):
    BUILTIN_DOCS.add(id(t.__doc__))


def show(v):
    if isinstance(v, types.MappingProxyType):
        return 'mappingproxy(%s)' % ' '.join(sorted(v))
    if isinstance(v, types.ModuleType):
        return 'module %s' % v.__name__
    if isinstance(v, frozenset):
        return 'frozenset(%s)' % ' '.join(sorted(v))
    if isinstance(v, str) and (id(v) in BUILTIN_DOCS or
                               v in inspect_docs()):
        return 'None'
    if isinstance(v, types.FunctionType) and v.__module__ in ('typing',
                                                              'abc'):
        return 'function %s' % v.__name__
    return clean(repr(v))


def inspect_docs():
    return {v.__doc__ for v in vars(builtins).values()
            if isinstance(v, type) and v.__doc__ and len(v.__doc__) > 20}


def names(d):
    return ' '.join('%s=%s' % (k, show(d[k])) for k in sorted(d))


def is_data(v):
    return not inspect.isroutine(v)


class Runner(inspect_goldens.Runner):
    def do_base(self, path):
        return repr(resolve(path).__base__)

    def do_dir(self, path):
        return ' '.join(n for n in dir(resolve(path))
                        if n not in NOT_MODELLED)

    def members(self, func, path, pred):
        pred = {'': None, 'isdata': is_data}.get(pred) or (
            getattr(inspect, pred) if pred else None)
        return '; '.join('%s=%s' % (k, show(v))
                         for k, v in func(resolve(path), pred)
                         if k not in NOT_MODELLED)

    def do_members(self, path, pred=''):
        return self.members(inspect.getmembers, path, pred)

    def do_smembers(self, path, pred=''):
        return self.members(inspect.getmembers_static, path, pred)

    def do_classify(self, path):
        return '; '.join('%s: %s of %s, %s' % (
            a.name, a.kind, a.defining_class.__name__, show(a.object))
            for a in inspect.classify_class_attrs(resolve(path)))

    def do_static(self, path, name, *default):
        if default:
            return show(inspect.getattr_static(resolve(path), name,
                                               default[0]))
        return show(inspect.getattr_static(resolve(path), name))

    def do_closure(self, path):
        c = inspect.getclosurevars(resolve(path))
        return clean('nonlocals: %s; globals: %s; builtins: %s; unbound: %s'
                     % (names(c.nonlocals), names(c.globals),
                        names(c.builtins), ' '.join(sorted(c.unbound))))

    def do_getargs(self, path):
        return repr(inspect.getargs(resolve(path)))

    def do_argvalues(self, path, values, own=''):
        a = inspect.getargs(resolve(path))
        kw = {}
        if own:
            kw = dict(formatarg=lambda s: '<%s>' % s,
                      formatvarargs=lambda s: '<*%s>' % s,
                      formatvarkw=lambda s: '<**%s>' % s,
                      formatvalue=lambda v: ':' + repr(v))
        return inspect.formatargvalues(a.args, a.varargs, a.varkw,
                                       eval(values), **kw)

    def do_typeparams(self, path):
        o = resolve(path)
        out = [repr(o.__type_params__), str(inspect.signature(o)),
               repr(inspect.get_annotations(o)),
               repr(inspect.get_annotations(o, eval_str=True))]
        return clean('; '.join(out))


MM1 = '''"""Members."""
import abc
import functools
from typing import Generic, TypeVar

LIMIT = 3
word: str = 'w'

def deco(func):
    count = LIMIT
    def wrapper(*args):
        global LIMIT
        LIMIT += 1
        return func(*args, count=count, limit=LIMIT)
    return wrapper

def simple(func):
    def wrapper(*args):
        return func(*args)
    return wrapper

class Meta(type):
    level = 7
    def describe(cls):
        return cls.__name__
    @property
    def size(cls):
        return 1

class A:
    """Doc of A."""
    x = 1
    names = ('a', 'b')
    def m(self, y):
        return self.x + y
    @classmethod
    def c(cls): pass
    @staticmethod
    def s(): pass
    @property
    def p(self): return 1
    class In: pass

class B(A):
    x = 2
    note: int
    def m(self, y):
        return super().m(y)
    def __eq__(self, other):
        return self.x == other.x

class M(A, metaclass=Meta):
    z = None

class S:
    __slots__ = ('a', '_b', '__c')
    k = 1
    def f(self): return self.a

class SD(S):
    __slots__ = ('__dict__',)

class SW(S):
    __slots__ = 'w', '__weakref__'

class SN(S):
    pass

class I(int):
    def double(self): return self * 2

class T(tuple):
    __slots__ = ()

class E(OSError):
    code = 5

class D(dict): pass

class St(str): pass

class F(set): pass

class Ab(abc.ABC):
    @abc.abstractmethod
    def run(self): pass

class AbI(Ab):
    def run(self): return 1

class Mro1(A, D): pass

class Shadow:
    __dict__ = {}
    q = 1

def func(a, b=1, *args, c, **kw):
    return len(a), LIMIT, missing, a.attr, kw.items()

func.mark = 5
part = functools.partial(func, 1)

class Names:
    __secret = 1
    other = 2
    def own(self):
        return self.__secret, __hidden, Names, other, __class__
    def sup(self):
        return super().own, super(Names, self).own(), super
    def gen(self, xs):
        return (x.y for x in xs if x is LIMIT), [z.w for z in xs if LIMIT]
    def inner(self):
        def g():
            return self, __class__, deep
        return lambda: LIMIT, g
    def dead(self):
        if 0: never
        while True:
            if once: return A
        after

@deco
def decorated(a): pass

@simple
def decorated2(a): pass

def loads():
    try:
        x = OSError
    except (ValueError, KeyError) as e:
        raise RuntimeError(__name__, __file__) from e
    assert x, word
    [i for i in range(3)]
    print(f'{LIMIT!r:>{word}}', sep=sys.linesep)

lam = lambda q: q + LIMIT + sum(word)
'''

MM2 = '''from typing import Callable, Generic, Protocol, TypeVar

U = TypeVar('U')
T = 'the T of the module'

def first[T](items: list[T]) -> T:
    return items[0]

def many[T: int, *Ts, **P](f: Callable[P, T], *args: *Ts, z: T = 3
                           ) -> tuple[*Ts]:
    return T, Ts, U

def text[T](x: 'T', y: 'list[T]') -> 'U': pass

class Box[T]:
    """A box."""
    item: T
    note: 'T'
    def put(self, x: T, y: 'T') -> 'Box[T]':
        return Box[T], T
    def conv[V](self, f: Callable[[T], V]) -> V:
        return T, V, f
    class Inner:
        def m(self, x: T) -> T: pass
    @classmethod
    def make[T](cls, x: T): return T

class Pair[K, V: (int, str)](Box[K]):
    k: K
    v: V

class Own[T]:
    T = int
    a: 'T'
    b: T

class Var[*Ts]: pass

class Spec[**P]: pass

class Pro[T](Protocol):
    def run(self) -> T: ...

class Plain: pass
'''

MM3 = '''from __future__ import annotations, division
from typing import ClassVar, get_type_hints

LIMIT: int = 3

def f(a: int, b: Later | None = None, *c: 'str', d: dict[str, list[int]]
      ) -> tuple[int, ...]:
    x: Unknown = 3
    def g(y: Unknown2): pass
    return LIMIT

class Later:
    x: int
    y: ClassVar[Later]
    def m(self, o: Later) -> Unknown3: ...
'''

# which base gives a class its __dict__ and __weakref__
MM4 = '''import abc
from typing import Generic

class Plain: a = 1
class WithDoc(Plain):
    """The docstring."""
    __doc__ = 'assigned later'
class PlainDict(Plain, dict): pass
class Slot: __slots__ = {'s5': 'its doc'}
class SlotSub(Plain, Slot): pass
class Empty: __slots__ = ()
class EmptyPlain(Empty, Plain): __slots__ = ()
class IntA(int): pass
class IntB(int): pass
class IntC(IntA, IntB): __slots__ = ()
class Error(Exception): pass
class KeyOs(KeyError, OSError): pass
class Group(ExceptionGroup, abc.ABC): a = 1
class GroupPlain(ExceptionGroup, Plain): pass
class Gen[T]: b: int
class GenSub(Gen[int], Slot, metaclass=abc.ABCMeta): pass
'''

# class statements that fail
BAD = ['class C(int, str): pass', 'class C(bool): pass',
       'class C(dict, OSError): pass',
       "class A: __slots__ = 'a'\nclass B: __slots__ = 'b'\n"
       'class C(A, B): pass',
       "class C(int): __slots__ = 'a'", "class C(type): __slots__ = ('a',)",
       "class C(tuple): __slots__ = '__dict__'",
       "class A: pass\nclass C(A): __slots__ = '__dict__'",
       "class A: pass\nclass C(A): __slots__ = ('x', '__weakref__')",
       "class C: __slots__ = (1,)", "class C: __slots__ = ('a b',)",
       "class C: __slots__ = 'a'; a = 1"]


def build():
    out = []

    def title(t):
        out.append('= ' + t)

    def step(*parts):
        out.append('|'.join(parts))

    title('modules')
    for name, src in (('mm1', MM1), ('mm2', MM2), ('mm3', MM3),
                      ('mm4', MM4)):
        step('module', name, esc(src))

    classes = ['A', 'B', 'M', 'S', 'SD', 'SW', 'SN', 'I', 'T', 'E', 'D',
               'St', 'F', 'Ab', 'AbI', 'Mro1', 'Names']
    title('class statements that fail')
    for i, src in enumerate(BAD):
        step('module', 'bad%d' % i, esc(src + '\n'))

    title('the best base')
    for c in ['Plain', 'WithDoc', 'PlainDict', 'Slot', 'SlotSub', 'Empty',
              'EmptyPlain', 'IntA', 'IntC', 'Error', 'KeyOs', 'Group',
              'GroupPlain', 'Gen',
              'GenSub']:
        step('base', 'mm4.' + c)
        step('members', 'mm4.' + c)
        step('classify', 'mm4.' + c)
        step('dir', 'mm4.' + c)
    for c in ['object', 'bool', 'KeyError', 'ExceptionGroup']:
        step('base', 'builtins.' + c)

    title('classes in C of other modules')
    step('module', 'mm5', 'import collections, contextlib, re, typing\\n')
    for c in ['collections.deque', 'collections.defaultdict',
              'collections.OrderedDict', 're.Pattern', 're.Match',
              'contextlib.AbstractContextManager', 'typing.SupportsAbs',
              'collections.ChainMap']:
        step('base', 'mm5.' + c)
        step('dir', 'mm5.' + c)
        step('classify', 'mm5.' + c)

    title('dir')
    for p in ['mm1', 'mm1.func', 'mm1.part', 'mm1.A().m', 'mm1.func.__code__',
              'mm1.A.c', 'mm1.LIMIT', 'mm1.A().x', 'mm1.A.names',
              'builtins.len', 'builtins.dict.get', 'builtins.str',
              'builtins.object', 'builtins.type', 'builtins.OSError',
              'builtins.ExceptionGroup', 'builtins.object()',
              'mm1.Shadow', 'mm1.A.p']:
        step('dir', p)
    for c in classes:
        step('dir', 'mm1.' + c)
        if c not in ('Ab', 'I', 'T', 'E', 'D', 'St', 'F', 'Mro1'):
            step('dir', 'mm1.%s()' % c)
    for c in ['Box', 'Pair', 'Plain', 'Var']:
        step('dir', 'mm2.' + c)

    title('getmembers')
    for c in classes:
        step('members', 'mm1.' + c)
    for p, pred in [('mm1', 'isfunction'), ('mm1', 'isclass'), ('mm1', ''),
                    ('mm1.A', 'isfunction'), ('mm1.A', 'ismethod'),
                    ('mm1.A', 'isdatadescriptor'), ('mm1.A', 'isroutine'),
                    ('mm1.S', 'ismemberdescriptor'), ('mm1.B()', 'ismethod'),
                    ('mm1.SN()', ''), ('mm1.S()', 'isdata'),
                    ('mm1.func', 'isdata'), ('mm1.A()', 'isbuiltin'),
                    ('mm1.D', 'ismethoddescriptor'), ('mm1.A().m', 'isdata'),
                    ('builtins.OSError', ''), ('builtins.object', ''),
                    ('builtins.ExceptionGroup', ''),
                    ('builtins.property', '')]:
        step('members', p, pred)
    title('getmembers_static')
    for c in classes:
        step('smembers', 'mm1.' + c, 'isdata')
    for p, pred in [('mm1.A()', ''), ('mm1.S()', ''), ('mm1.SN()', ''),
                    ('mm1.func', ''), ('mm1.B', ''), ('mm1.D', ''),
                    ('builtins.str', ''), ('mm1', '')]:
        step('smembers', p, pred)

    title('classify_class_attrs')
    for c in classes:
        step('classify', 'mm1.' + c)
    for p in ['mm2.Box', 'mm2.Pair', 'builtins.object', 'builtins.str',
              'builtins.OSError', 'builtins.dict', 'mm1.Shadow']:
        step('classify', p)

    title('getattr_static')
    for p, n in [('mm1.A', 'x'), ('mm1.A()', 'x'), ('mm1.A()', 'p'),
                 ('mm1.A()', 'm'), ('mm1.A', 'c'), ('mm1.A()', 's'),
                 ('mm1.A()', '__dict__'), ('mm1.A', '__dict__'),
                 ('mm1.A', '__name__'), ('mm1.A', '__mro__'),
                 ('mm1.A()', '__name__'), ('mm1.A()', '__class__'),
                 ('mm1.A()', 'nope'), ('mm1.A', 'nope'), ('mm1', 'LIMIT'),
                 ('mm1', 'nope'), ('mm1.func', '__name__'),
                 ('mm1.func', 'mark'), ('mm1.func', '__code__'),
                 ('mm1.S()', 'a'), ('mm1.S()', '_S__c'), ('mm1.S()', '__c'),
                 ('mm1.S()', '__dict__'), ('mm1.SD()', '__dict__'),
                 ('mm1.SW', '__weakref__'), ('mm1.SN', '__weakref__'),
                 ('mm1.M', 'level'), ('mm1.M', 'size'), ('mm1.M', 'describe'),
                 ('mm1.M()', 'level'), ('mm1.Shadow()', 'q'),
                 ('mm1.Shadow()', '__dict__'), ('mm1.A.names', 'count'),
                 ('mm1.LIMIT', 'real'), ('mm1.A().m', '__func__'),
                 ('mm1.A().m', '__name__'), ('builtins.str', 'maketrans'),
                 ('builtins.dict', 'fromkeys'), ('builtins.len', '__self__'),
                 ('builtins', 'len'), ('mm1.Ab', '__abstractmethods__')]:
        step('static', p, n)
        if n == 'nope':
            step('static', p, n, 'default')

    title('getclosurevars')
    for p in ['mm1.deco', 'mm1.func', 'mm1.decorated', 'mm1.decorated2',
              'mm1.loads', 'mm1.lam', 'mm1.A.m', 'mm1.A().m', 'mm1.B.m',
              'mm1.B.__eq__', 'mm1.Names.own', 'mm1.Names.sup',
              'mm1.Names.gen', 'mm1.Names.inner', 'mm1.Names.dead',
              'mm1.A.c', 'mm1.A.s', 'mm1.A', 'builtins.len', 'mm1.part',
              'mm2.first', 'mm2.many', 'mm2.Box.put', 'mm2.Box.conv',
              'mm2.Box.make', 'mm2.Box.Inner.m', 'mm3.f', 'mm3.Later.m']:
        step('closure', p)

    title('getargs and formatargvalues')
    for p in ['mm1.func', 'mm1.lam', 'mm1.B.m', 'mm1.decorated']:
        step('getargs', p + '.__code__')
    step('getargs', 'mm1.func')
    step('getargs', 'mm1')
    vals = "{'a': 1, 'b': 'x', 'c': None, 'args': (1, 2), 'kw': {'k': 3}}"
    step('argvalues', 'mm1.func.__code__', vals)
    step('argvalues', 'mm1.func.__code__', vals, '1')
    step('argvalues', 'mm1.lam.__code__', "{'q': [1]}")
    step('argvalues', 'mm1.lam.__code__', '{}')
    step('argvalues', 'mm1.loads.__code__', '{}')

    title('type parameters')
    for p in ['mm2.first', 'mm2.many', 'mm2.text', 'mm2.Box',
              'mm2.Box.put', 'mm2.Box.conv', 'mm2.Box.Inner.m',
              'mm2.Box.Inner', 'mm2.Pair', 'mm2.Own', 'mm2.Var', 'mm2.Spec',
              'mm2.Pro', 'mm2.Plain', 'mm1.func', 'mm3.f']:
        step('typeparams', p)
    title('annotations that stay texts')
    for p in ['mm3', 'mm3.f', 'mm3.Later', 'mm3.Later.m']:
        step('ann', p, '0')
        step('ann', p, '1')
    for p in ['mm3.f', 'mm3.Later.m']:
        step('sig', p)
        step('sigx', p, 'fe')
    step('members', 'mm3', 'isdata')
    return '\n'.join(out) + '\n'


if __name__ == '__main__':
    netscript.generate('InspectMembers', Runner(), build(), 'Inspect')
