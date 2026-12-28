"""Goldens of the object-model half of units/fpc/Typing from CPython 3.12.

    python3.12 -u src/typing_goldens.py [-v]

Writes units/fpc/Typing/typing_goldens.inc, steps of netscript,
"verb|argument|...", with the answer of real CPython:

    module|NAME|SRC       import the module NAME of source SRC
    eval|EXPR             repr(eval(EXPR, vars(m)))
    origin|EXPR           repr(typing.get_origin(eval(EXPR)))
    args|EXPR             repr(typing.get_args(eval(EXPR)))
    eq|EXPR|EXPR          repr(eval(EXPR) == eval(EXPR))
    attr|EXPR|NAME        repr(getattr(eval(EXPR), NAME))
    hints|EXPR            repr(typing.get_type_hints(eval(EXPR))), sorted
                          by key
    hintsx|EXPR           the same with include_extras=True
    sorted|EXPR           repr(sorted(eval(EXPR))), for a set
    type|EXPR             repr(type(eval(EXPR)))
    isinst|EXPR|EXPR      repr(isinstance(eval(EXPR), eval(EXPR)))
    issub|EXPR|EXPR       repr(issubclass(eval(EXPR), eval(EXPR)))

The expressions are evaluated in the module of the last module step
that imported.
Addresses in reprs are written 0x?. An error answers with its class name
and str()."""

import ast
import builtins
import collections
import collections.abc
import contextlib
import importlib
import os
import re
import sys
import typing

import netscript

DIR = '/tmp/typing_goldens'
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
        mod = importlib.import_module(name)
        self.ns = vars(mod)
        return ''

    def do_eval(self, expr):
        return clean(repr(self.ev(expr)))

    def do_origin(self, expr):
        return clean(repr(typing.get_origin(self.ev(expr))))

    def do_args(self, expr):
        return clean(repr(typing.get_args(self.ev(expr))))

    def do_eq(self, a, b):
        return repr(self.ev(a) == self.ev(b))

    def do_attr(self, expr, name):
        return clean(repr(getattr(self.ev(expr), name)))

    def do_hints(self, expr):
        h = typing.get_type_hints(self.ev(expr))
        return clean(repr(dict(sorted(h.items()))))

    def do_sorted(self, expr):
        return clean(repr(sorted(self.ev(expr))))

    def do_type(self, expr):
        return clean(repr(type(self.ev(expr))))

    def do_isinst(self, a, b):
        return repr(isinstance(self.ev(a), self.ev(b)))

    def do_issub(self, a, b):
        return repr(issubclass(self.ev(a), self.ev(b)))

    def do_hintsx(self, expr):
        h = typing.get_type_hints(self.ev(expr), include_extras=True)
        return clean(repr(dict(sorted(h.items()))))


M = '''import typing
from typing import (Any, Annotated, Callable, ClassVar, Dict, Final,
                    FrozenSet, Generic, List, Literal, Optional, Set, Tuple,
                    Type, TypeVar, Union)

T = TypeVar('T')
KT = TypeVar('KT')
VT = TypeVar('VT')
N = TypeVar('N', int, float)
B = TypeVar('B', bound=int)
Co = TypeVar('Co', covariant=True)
Contra = TypeVar('Contra', contravariant=True)


class Plain:
    pass


class Box(Generic[T]):
    pass


class Pair(Generic[KT, VT]):
    pass


class IntBox(Box[int]):
    pass


class Sub(Box[T]):
    pass


class Ann:
    a: int
    b: 'str'
    c: ClassVar[int] = 0
    d: Annotated[int, 'meta']
    e: Optional['Plain'] = None


class Ann2(Ann):
    f: List[int]


def f(x: int, y: 'Plain' = None, *args: str, z: Final[int] = 1,
      **kw: Dict[str, int]) -> 'Optional[int]':
    pass


def g():
    pass


class Proto(typing.Protocol):
    def meth(self):
        pass


class GProto(typing.Protocol[T]):
    pass


class FromList(List[int]):
    pass


class Mixed(Box[T], Pair[KT, VT]):
    pass


@typing.final
class Fin:
    pass


x: int = 1
y: 'List[str]'
UserId = typing.NewType('UserId', int)
'''

M2 = '''import typing
from typing import (Annotated, Callable, ClassVar, Concatenate, Generic,
                    NamedTuple, NotRequired, Optional, ParamSpec, Protocol,
                    Required, TypedDict, TypeVar, overload,
                    runtime_checkable)

T = TypeVar('T')
P = ParamSpec('P')
PB = ParamSpec('PB', bound=int)


class TD(TypedDict):
    a: int
    b: 'str'


class TD2(TD, total=False):
    c: float


class TD3(TypedDict, total=False):
    x: Required[int]
    y: NotRequired[str]
    z: int


class TD4(TD3):
    z: Required[int]
    w: Annotated[NotRequired[int], 'm']


class GTD(TypedDict, Generic[T]):
    v: T


TDF = TypedDict('TDF', {'k': int, 'v': 'str'})
TDF2 = TypedDict('TDF2', {'k': int}, total=False)


class NT(NamedTuple):
    """An NT."""
    x: int
    y: str = 'a'

    def method(self):
        pass


class NT0(NamedTuple):
    pass


NTF = NamedTuple('NTF', [('a', int), ('b', 'float')])
NTK = NamedTuple('NTK', p=int)


@runtime_checkable
class RP(Protocol):
    def m(self):
        pass


@runtime_checkable
class RP2(Protocol):
    a: int

    def m(self):
        pass


class P0(Protocol):
    def m(self):
        pass


@runtime_checkable
class SubRP(RP, Protocol):
    def n(self):
        pass


class Q:
    def m(self):
        pass


class QN(Q):
    def n(self):
        pass


class QA:
    a = 1

    def m(self):
        pass


class QNone:
    m = None


class R:
    pass


class Impl(RP):
    pass


@overload
def ov(x: int) -> int:
    ...


@overload
def ov(x: str) -> str:
    ...


def ov(x):
    pass


def nov(x):
    pass


class GP(Generic[P]):
    pass


class GTP(Generic[T, P]):
    pass


class OvC:
    @overload
    def m(self, x: int) -> int:
        ...

    @overload
    def m(self, x: str) -> str:
        ...

    def m(self, x):
        pass


CP = Callable[P, int]
CC = Callable[Concatenate[int, P], int]
'''

M3 = '''import typing
from typing import (Callable, Dict, Generic, List, Optional, ParamSpec, Tuple,
                    TypeVar, TypeVarTuple, Union, Unpack, no_type_check,
                    override)

T = TypeVar('T')
T1 = TypeVar('T1')
P = ParamSpec('P')
Ts = TypeVarTuple('Ts')
Us = TypeVarTuple('Us')


class A(Generic[*Ts]):
    pass


class AU(Generic[Unpack[Ts]]):
    pass


class B(Generic[T, *Ts]):
    pass


class C(Generic[*Ts, T]):
    pass


class D(Generic[T, *Ts, T1]):
    pass


class E(Tuple[*Ts], A[*Ts]):
    pass


class PT(Generic[P, *Ts]):
    pass


class F(A[int, *Ts]):
    pass


class Base:
    @override
    def m(self):
        pass

    def n(self, x: int):
        pass


@override
class Marked:
    pass


@no_type_check
class NTC:
    a: int

    def f(self, x: int):
        pass

    @staticmethod
    def s(x: int):
        pass

    @classmethod
    def c(cls, x: int):
        pass

    class Inner:
        b: int

        def g(self, y: str):
            pass


class NTCSub(NTC, Base):
    d: int


@no_type_check
def ntf(x: int):
    pass


def va(*args: *Ts):
    pass


def vb(*args: *tuple[int, ...]):
    pass


def vc(*args: '*Ts', x: '*tuple[int, str]' = None):
    pass


def vd(*args: Unpack[Tuple[int, 'T']], **kw: Unpack['Marked']):
    pass


def ve(x: list[*tuple['T', int]], y: tuple[*Ts]):
    pass


TT = tuple[*Ts]
TT1 = tuple[T, *Ts]
TT2 = Tuple[*Ts, T]
CT = Callable[[*Ts], T]
UT = Union[T, A[*Ts]]
'''

FORMS = [
    'List[int]', 'list[int]', 'Dict[str, int]', 'dict[str, int]',
    'Set[int]', 'FrozenSet[str]', 'Type[int]', 'type[int]',
    'Tuple[int, str]', 'Tuple[int, ...]', 'Tuple[()]', 'tuple[int, ...]',
    'Optional[int]', 'Union[int, str]', 'Union[int, None]',
    'Union[None, int]', 'Union[int, str, int]', 'Union[int, Union[str, int]]',
    'Union[int]', 'Optional[Union[int, str]]', 'int | str', 'int | None',
    'Literal[1, "a"]', 'Literal[True]', 'ClassVar[int]', 'Final[int]',
    'Annotated[int, "m"]', 'Annotated[List[int], 1, 2]',
    'Annotated[Annotated[int, 1], 2]',
    'Callable[[int, str], bool]', 'Callable[..., int]', 'Callable[[], None]',
    'List', 'Dict', 'Tuple', 'Callable', 'Union', 'Optional', 'Any',
    'ClassVar', 'Literal', 'Generic', 'T', 'int', 'None', 'Plain',
    'List[T]', 'Dict[KT, VT]', 'Box[int]', 'Box[T]', 'Pair[int, str]',
    'Pair[int, T]', 'Box', 'Sub[str]', 'List[List[int]]',
    'Dict[str, Optional[int]]', 'Callable[[T], List[T]]',
]

ERRORS = [
    'Optional[int, str]', 'Union[()]', 'ClassVar[int, str]', 'Box[int, str]',
    'Pair[int]', 'List[int, str]', 'Final[1]', 'Annotated[int]',
    'Callable[int, str]', 'Generic[int]', 'Union[1]', 'Literal',
    'Tuple[int, ..., str]', 'TypeVar("X", int)',
    'TypeVar("X", covariant=True, contravariant=True)',
    'TypeVar("X", int, str, bound=int)', 'TypeVar("X", bound=1)',
    'TypeVar(1)', 'Union[ClassVar[int], str]', 'Optional[ClassVar]',
    'List[ClassVar[int]]', 'List[Final[int]]', 'ClassVar[Final[int]]',
    'typing.Hashable[int]', 'IntBox[int]', 'Box[int][str]', 'List[int][str]',
    'Generic[T][int]', 'Generic[T, T]', 'Generic[()]', 'Callable[int]',
    'Callable[[int], str, bool]', 'Tuple[int][str]', 'Union[int, "Plain"]',
    'Optional["Plain"]', 'List["Plain"]', 'Dict[str, "List[int]"]',
    'Literal[Literal[1, 2], 3, 1]', 'Literal["a", Literal["a"]]',
    'Optional[None]', 'Union[None]', 'Union[int, Optional[str]]',
    'Union[List[int], List[int]]', 'Union[T, int][str]',
    'Optional[T][int]', 'Callable[..., T][int]', 'Callable[[T, KT], VT]',
    'Callable[[T, KT], VT][int, str, bool]', 'Callable[[T], T][int, str]',
    'list[T][int]', 'dict[str, list[int]]', 'list[int][str]', 'int[str]',
    'tuple[()]', 'type[Box[int]]', 'Annotated[T, 1][int]',
    'Annotated[Union[int, str], "x"]', 'Annotated[ClassVar[int], 1]',
    'typing.Any[int]', 'typing.NoReturn[int]', 'Mixed[int, str, bool]',
    'Mixed[int, str]', 'GProto[int]', 'Proto[int]', 'typing.Protocol[T]',
    'int | "str"', 'T | int', 'int | T', 'List[int] | None',
    'Optional[int] | str', 'list[int] | dict[str, int]', 'int | int',
    'typing.TYPE_CHECKING', 'typing.cast(int, "x")',
    'typing.assert_type(3, int)', 'Fin.__final__', 'UserId',
    'UserId(5)', 'UserId.__supertype__', 'typing.AnyStr', 'typing.T_co',
    'typing.CT_co.__bound__', 'typing.Sized', 'typing.Mapping[str, int]',
    'typing.Iterable[int]', 'typing.Generator[int, None, None]',
    'typing.AbstractSet[int]', 'typing.Sequence',
]


def build():
    out = []

    def title(t):
        out.append('= ' + t)

    def step(*parts):
        out.append('|'.join(esc(p) if i else p for i, p in enumerate(parts)))

    title('forms')
    step('module', 'm', M)
    for e in FORMS:
        step('eval', e)
        step('origin', e)
        step('args', e)
    title('equality')
    for a, b in [('Union[int, str]', 'Union[str, int]'),
                 ('Union[int, str]', 'Union[int, str, int]'),
                 ('Optional[int]', 'Union[int, None]'),
                 ('List[int]', 'List[int]'), ('List[int]', 'list[int]'),
                 ('List[int]', 'List[str]'), ('Literal[1, 2]', 'Literal[2, 1]'),
                 ('Literal[1]', 'Literal[True]'),
                 ('Annotated[int, 1]', 'Annotated[int, 1]'),
                 ('Annotated[int, 1]', 'int'), ('Box[int]', 'Box[int]'),
                 ('Callable[[int], str]', 'Callable[[int], str]'),
                 ('int | str', 'Union[int, str]'), ('T', 'T'),
                 ('Tuple[int]', 'tuple[int]')]:
        step('eq', a, b)
    title('TypeVar and Generic')
    for v in ['T', 'N', 'B', 'Co', 'Contra']:
        step('eval', v)
        for a in ['__name__', '__bound__', '__constraints__',
                  '__covariant__', '__contravariant__']:
            step('attr', v, a)
    for c in ['Box', 'Pair', 'IntBox', 'Sub', 'Plain']:
        step('attr', c, '__parameters__')
        step('attr', c, '__orig_bases__')
        step('attr', c, '__mro__')
    for c in ['Proto', 'GProto', 'FromList', 'Mixed', 'Fin']:
        step('attr', c, '__parameters__')
        step('attr', c, '__mro__')
        step('attr', c, '__orig_bases__')
    for e in ['typing.Protocol', 'GProto[int]', 'Mixed[int, str, bool]']:
        step('origin', e)
        step('args', e)
    for e in ['Box[int]', 'Pair[int, T]', 'Sub[str]', 'Dict[KT, VT]',
              'List[T]', 'Callable[[T], List[T]]']:
        step('attr', e, '__parameters__')
        step('attr', e, '__origin__')
        step('attr', e, '__args__')
    for e in ['Dict[str, T][int]', 'Pair[int, T][str]', 'List[T][int]',
              'Callable[[T], List[T]][int]']:
        step('eval', e)
    title('errors')
    for e in ERRORS:
        step('eval', e)
    title('get_type_hints')
    for e in ['Ann', 'Ann2', 'f', 'g', 'Plain', 'Proto', '1', 'Box[int]',
              'Box.__init__', 'len', 'Proto.meth', 'Fin().__init__', 'T']:
        step('hints', e)
        step('hintsx', e)
    for e in ['UserId', 'Annotated[int, 1]', 'Union[int, "Plain"]', 'T',
              'typing.Sized', 'typing.Callable', 'Callable[..., int]',
              'typing.Protocol', 'Proto']:
        step('origin', e)
        step('args', e)
    title('TypedDict')
    step('module', 'm2', M2)
    for c in ['TD', 'TD2', 'TD3', 'TD4', 'GTD', 'TDF', 'TDF2']:
        step('sorted', c + '.__required_keys__')
        step('sorted', c + '.__optional_keys__')
        step('type', c + '.__required_keys__')
        step('attr', c, '__annotations__')
        step('attr', c, '__total__')
        step('attr', c, '__mro__')
        step('attr', c, '__orig_bases__')
        step('type', c)
        step('eval', 'typing.is_typeddict(%s)' % c)
        step('hints', c)
        step('hintsx', c)
    for e in ['GTD.__parameters__', 'GTD[int]', 'TDF.__module__',
              'TD(a=1, b="x")', 'TD()', 'TDF(k=2)', 'typing.is_typeddict(dict)',
              'typing.is_typeddict(TD(a=1))', 'typing.TypedDict',
              'Required[int]', 'NotRequired[int]', 'Required[int, str]',
              'NotRequired[ClassVar[int]]', 'typing.Required',
              'Required[Optional[int]]', 'TypedDict("E", {})',
              'TypedDict("E", {}).__required_keys__',
              'TypedDict("E", {"a": int}, b=str)',
              'TypedDict("E", {"a": 1})']:
        step('eval', e)
    for e in ['Required[int]', 'NotRequired[Annotated[int, 1]]']:
        step('origin', e)
        step('args', e)
    for a, b in [('{}', 'TD'), ('TD(a=1, b="x")', 'dict'), ('TD', 'type')]:
        step('isinst', a, b)
    for a, b in [('dict', 'TD'), ('TD', 'dict'), ('TD2', 'TD')]:
        step('issub', a, b)
    step('module', 'bad_td',
         'from typing import TypedDict\n\n\n'
         'class B(TypedDict, int):\n    pass\n')
    title('NamedTuple')
    for c in ['NT', 'NT0', 'NTF', 'NTK']:
        for a in ['_fields', '_field_defaults', '__annotations__', '__doc__',
                  '__mro__', '__orig_bases__', '__match_args__',
                  '__module__', '__qualname__']:
            step('attr', c, a)
        step('type', c)
        step('hints', c)
    for e in ['NT(1)', 'NT(1, "b")', 'NT(x=2)', 'NT(y="c", x=3)', 'NT(1).x',
              'NT(1).y', 'NT0()', 'NTF(1, 2)', 'NTK(p=5)', 'NT.method',
              'NT.__new__', 'NT()', 'NT(1, 2, 3)', 'NT(1, x=2)', 'NT(z=1)',
              'NT0(1)', 'NTF(1)', 'typing.NamedTuple("E", [("a", int)], b=int)',
              'typing.NamedTuple("E", [("a", ClassVar[int])])',
              'typing.NamedTuple("E")._fields',
              'typing.NamedTuple("E", [("a", int), ("b", str)])(1, b="x")',
              'typing.NamedTuple', 'NT(1)._asdict()', 'NT(1)._replace(y="z")',
              'NT(1)._replace(w=1)', 'NT._make([4, "q"])', 'NT._make([4])',
              'NT0._make([])', 'typing.NamedTuple("E", [("_a", int)])',
              'typing.NamedTuple("E", [("a", int), ("a", str)])',
              'typing.NamedTuple("E", [("def", int)])',
              'typing.NamedTuple("E", [("1a", int)])',
              'typing.NamedTuple("1E", [])']:
        step('eval', e)
    for a, b in [('NT(1)', 'tuple'), ('NT(1)', 'NT'), ('NT', 'type')]:
        step('isinst', a, b)
    step('issub', 'NT', 'tuple')
    step('module', 'bad_nt1',
         'from typing import NamedTuple\n\n\n'
         'class B(NamedTuple):\n    x: int = 1\n    y: str\n')
    step('module', 'bad_nt2',
         'from typing import NamedTuple\n\n\n'
         'class B(NamedTuple):\n    x: int\n    y: int = 2\n'
         '    z: int = 3\n    w: int\n')
    step('module', 'bad_nt3',
         'from typing import NamedTuple\n\n\n'
         'class B(NamedTuple):\n    x: int\n    _fields = 1\n')
    step('module', 'bad_nt4',
         'from typing import NamedTuple\n\n\n'
         'class R:\n    pass\n\n\n'
         'class B(NamedTuple, R):\n    pass\n')
    title('runtime_checkable protocols')
    for c in ['RP', 'RP2', 'SubRP', 'P0']:
        step('sorted', c + '.__protocol_attrs__')
        step('type', c + '.__protocol_attrs__')
        step('attr', c, '_is_protocol')
        step('attr', c, '_is_runtime_protocol')
        step('attr', c, '__mro__')
        step('type', c)
    for c in ['RP', 'RP2', 'SubRP']:
        step('sorted', c + '.__non_callable_proto_members__')
    for c in ['Impl', 'typing.Protocol']:
        step('attr', c, '_is_protocol')
        step('attr', c, '__mro__')
        step('type', c)
    for a, b in [('Q()', 'RP'), ('R()', 'RP'), ('QN()', 'RP'),
                 ('QN()', 'SubRP'), ('Q()', 'SubRP'), ('QA()', 'RP2'),
                 ('Q()', 'RP2'), ('QNone()', 'RP'), ('Impl()', 'RP'),
                 ('1', 'RP'), ('Q()', 'P0'), ('Q()', 'typing.Protocol'),
                 ('Impl()', 'Impl'), ('Q()', 'Impl'), ('R()', '(int, RP)'),
                 ('Q()', '(int, RP)')]:
        step('isinst', a, b)
    for a, b in [('Q', 'RP'), ('R', 'RP'), ('QN', 'SubRP'), ('Q', 'SubRP'),
                 ('Impl', 'RP'), ('QNone', 'RP'), ('Q', 'RP2'), ('QA', 'RP2'),
                 ('Q', 'P0'), ('1', 'RP'), ('Q', 'Impl'), ('Impl', 'Impl'),
                 ('SubRP', 'RP'), ('Q', 'typing.Protocol'),
                 ('RP', 'typing.Protocol')]:
        step('issub', a, b)
    for e in ['typing.runtime_checkable(R)', 'typing.runtime_checkable(Impl)',
              'typing.runtime_checkable(P0)',
              'P0._is_runtime_protocol']:
        step('eval', e)
    step('sorted', 'P0.__non_callable_proto_members__')
    step('isinst', 'Q()', 'P0')
    step('module', 'bad_p',
         'from typing import Protocol\n\n\n'
         'class R:\n    pass\n\n\n'
         'class B(Protocol, R):\n    pass\n')
    title('overload')
    for e in ['ov', 'typing.get_overloads(ov)',
              'typing.get_overloads(nov)', 'typing.get_overloads(OvC.m)',
              'OvC.m', 'typing.overload(len)', 'typing.overload(nov)',
              'typing.get_overloads(nov)', 'typing.get_overloads(len)',
              'typing._overload_dummy', 'typing._overload_dummy(1)',
              'typing.clear_overloads()', 'typing.get_overloads(ov)',
              'typing.get_overloads(OvC.m)']:
        step('eval', e)
    title('ParamSpec and Concatenate')
    for v in ['P', 'PB']:
        step('eval', v)
        step('type', v)
        for a in ['__name__', '__bound__', '__covariant__',
                  '__contravariant__', '__module__']:
            step('attr', v, a)
    for e in ['P.args', 'P.kwargs', 'P.args.__origin__',
              'P.kwargs.__origin__', 'ParamSpec(1)',
              'ParamSpec("X", covariant=True)',
              'ParamSpec("X", contravariant=True)',
              'ParamSpec("X", bound=int).__bound__',
              'ParamSpec("X", bound=1)', 'ParamSpec()',
              'ParamSpec("X", int)', 'ParamSpec("X", foo=1)',
              'ParamSpec("X", covariant=True, contravariant=True)',
              'ParamSpec("X", infer_variance=True, covariant=True)',
              'ParamSpec("X", bound=None).__bound__',
              'ParamSpec("X", infer_variance=True)',
              'CP', 'CC', 'Concatenate[int, P]', 'Concatenate[int, str, P]',
              'Concatenate[int, ...]', 'Concatenate[int]', 'Concatenate[()]',
              'Concatenate[P, int]', 'Concatenate[1, P]',
              'Concatenate[ClassVar[int], P]', 'Concatenate[P]',
              'typing.Concatenate', 'Callable[[P], int]',
              'Callable[P, T]', 'Callable[Concatenate[T, P], T]',
              'Callable[P]', 'Generic[P]', 'Generic[T, P]', 'Generic[P, P]',
              'GP[int]', 'GP[[int, str]]', 'GP[int, str]', 'GP[...]',
              'GP[1]', 'GP[P]', 'GP[Concatenate[int, P]]', 'GP[[]]',
              'GP[()]', 'GTP[int, [str]]', 'GTP[int, str, bool]',
              'GTP[int, ...]', 'GTP[int]', 'GTP[int, P]',
              'CP[[int, str]]', 'CP[int]', 'CP[...]', 'CP[int, str]',
              'CP[[]]', 'CP[PB]', 'CC[[str]]', 'CC[...]', 'CC[str, bytes]',
              'Callable[P, T][[int], str]', 'Callable[P, T][int, str]',
              'Callable[Concatenate[T, P], T][int, [str]]',
              'CP[Concatenate[str, P]]']:
        step('eval', e)
    for e in ['CP', 'CC', 'Concatenate[int, P]', 'GP[int]', 'GTP[int, [str]]',
              'Callable[[P], int]', 'Concatenate[int, ...]', 'P.args', 'P']:
        step('origin', e)
        step('args', e)
        step('attr', e, '__parameters__')
    for c in ['GP', 'GTP']:
        step('attr', c, '__parameters__')
        step('attr', c, '__orig_bases__')
    for a, b in [('P', 'P'), ('P.args', 'P.args'), ('P.args', 'P.kwargs'),
                 ('CP', 'Callable[P, int]'), ('GP[int]', 'GP[[int]]'),
                 ('Concatenate[int, P]', 'Concatenate[int, P]')]:
        step('eq', a, b)
    step('isinst', 'P', 'ParamSpec')
    step('isinst', 'P.args', 'typing.ParamSpecArgs')
    step('isinst', 'P.kwargs', 'typing.ParamSpecKwargs')
    title('TypeVarTuple and Unpack')
    step('module', 'm3', M3)
    for e in ['Ts', 'typing.Unpack', 'Unpack[Ts]', '(*Ts,)', 'Unpack[int]',
              'Unpack[int, str]', 'Unpack[tuple[int, str]]',
              'Unpack[Tuple[int, ...]]', 'Unpack["Ts"]', 'Unpack[Unpack]',
              'TypeVarTuple()', 'TypeVarTuple(1)', 'TypeVarTuple("A", 1)',
              'TypeVarTuple("A", bound=1)', 'TypeVarTuple(name="A")',
              'Unpack[Ts] | int', 'int | Unpack[Ts]', 'Unpack[int] | None',
              'Ts | int', 'int | Ts', 'Union[Ts, int]', 'Optional[Ts]',
              '(*tuple[int, str],)', '[*tuple[int, str], int]',
              '(*list[int],)',
              'tuple[*tuple[int, str]]', 'list[*tuple[int, str]]',
              'Tuple[*tuple[int, str]]', 'Tuple[*Tuple[int, str]]',
              '(*List,)', '(*Tuple,)', '(*Callable,)', '(*Optional[int],)',
              '(*Callable[[int], int],)', '(*typing.Union,)', '(*T,)',
              '(*typing.Literal[1],)', '(*List[int],)', '(*Unpack[Ts],)',
              '(*(1, 2), int)', '[*[int, str], *()]', '(*5, int)',
              'Generic[Ts]', 'Generic[*Ts]', 'Generic[*Ts, *Ts]',
              'Generic[*Ts, *Us]', 'Generic[T, *Ts, T]',
              'Generic[*tuple[int]]', 'typing.Protocol[*Ts]',
              'A', 'A[()]', 'A[int]', 'A[int, str]', 'A[*tuple[int, str]]',
              'A[*tuple[int, ...]]', 'A[Unpack[Tuple[int, str]]]',
              'A[*Us]', 'A[int, *Us]', 'A[*Us, int]', 'A[*Us][int, str]',
              'A[int, *Us][()]', 'A[int, *Us][str]', 'A[int][str]',
              'A[[int]]', 'A[None]', 'A["Marked"]', 'A[1]', 'A[...]',
              'A[T]', 'A[T][int]', 'A[T, *Ts][int]', 'A[T, *Ts][int, str, T]',
              'A[T, *Ts][()]', 'A[*Ts, T, *Ts][int, str]', 'AU[int, str]',
              'B[()]', 'B[int]', 'B[int, str]', 'B[int, str, bytes]',
              'B[*tuple[int, ...]]', 'B[*tuple[int, str]]',
              'B[int, *tuple[str, ...]]', 'B[*Us]', 'B[T, *Us][int]',
              'C[()]', 'C[int]', 'C[int, str, bytes]', 'C[*tuple[int, ...]]',
              'C[int, *tuple[str, ...]]', 'C[*tuple[str, ...], int]',
              'D[int]', 'D[int, str]', 'D[int, str, bytes]',
              'D[*tuple[int, ...]]', 'D[int, *tuple[str, ...]]',
              'D[*tuple[str, ...], int]', 'D[int, *tuple[str, ...], bytes]',
              'D[int, str, *tuple[bytes, ...], int, str]',
              'D[*tuple[int, ...], *tuple[str, ...]]',
              'D[int, *Ts, str]', 'E[int, str]', 'F[str]', 'F[()]',
              'PT[[int], str, bytes]', 'PT[[int]]', 'PT[int, str]',
              'PT[..., *tuple[int, ...]]',
              'TT', 'TT[()]', 'TT[int]', 'TT[int, str]', 'TT[None]',
              'TT["x"]', 'TT[*tuple[int, str]]', 'TT[*tuple[int, ...]]',
              'TT[*Us]', 'TT[int, *Us]', 'TT[Unpack[tuple[int, str]]]',
              'TT1', 'TT1[()]', 'TT1[int]', 'TT1[int, str, bytes]',
              'TT1[*tuple[int, ...]]', 'TT1[*Us]',
              'TT1[int, *tuple[str, ...]]', 'TT1[None, None]',
              'TT2', 'TT2[()]', 'TT2[int]', 'TT2[int, str, bytes]',
              'TT2[*tuple[int, ...]]', 'TT2[*tuple[int, str]]',
              'TT2[None, None]', 'CT', 'CT[int]', 'CT[()]',
              'CT[int, str, bytes]', 'CT[*tuple[int, ...]]',
              'CT[*tuple[int, ...], str]', 'UT', 'UT[int]',
              'UT[int, str, bytes]', 'List[Ts]', 'List[Ts][int]',
              'list[Ts][int]', 'Tuple[*Ts, *Us]', 'Tuple[*Ts, *Us][int]',
              'tuple[*Ts, *Us][int]', 'List[T][*tuple[int]]',
              'List[T][*tuple[int, ...]]', 'list[T][*tuple[int, ...]]',
              'List[T][*Ts]', 'list[T][*tuple[int, str]]',
              'Dict[T, T1][*tuple[int, str]]', 'Unpack[list[int]][int]',
              'Unpack[tuple[T, int]][str]', 'A[*tuple[T, int]][str]',
              'tuple[*tuple[T, int]][str]', 'A[Unpack[Tuple[T, ...]]][str]',
              'A[Unpack[int]]', 'TT2[Unpack[list[int]]]',
              'TT[Unpack[int]]', 'TT[*list[int]]',
              'tuple[A[*Ts], T][int, str, bytes]',
              'Tuple[A[*Ts], T][int, str, bytes]',
              'tuple[A[*Ts], *Ts][int, str]',
              'Callable[P, A[*Ts]][[int, str], bytes, int]',
              'A[int, str].__args__',
              'Unpack[Ts].__args__', 'Ts.__name__', 'Ts.__module__',
              'tuple[int].__unpacked__', 'A.__parameters__',
              'B.__parameters__', 'D.__parameters__', 'E.__parameters__',
              'E.__orig_bases__', 'F.__orig_bases__', 'PT.__parameters__',
              'Base.m.__override__', 'Base.n.__override__',
              'Marked.__override__', 'override(1)', 'override(int)',
              'override(len)', 'override()',
              'typing.assert_never(1)', 'typing.assert_never("x" "é")',
              'typing.assert_never("%s")' % ('é' * 98),
              'typing.assert_never("%s")' % ('é' * 99),
              'typing.assert_never()', 'typing.assert_never(1, 2)',
              'typing.reveal_type()', 'typing.no_type_check()',
              'typing.no_type_check(1)', 'typing.no_type_check(int)',
              'NTC.__no_type_check__', 'NTC.f.__no_type_check__',
              'NTC.s.__no_type_check__', 'NTC.c.__no_type_check__',
              'NTC.Inner.__no_type_check__',
              'NTC.Inner.g.__no_type_check__', 'NTCSub.__no_type_check__',
              'Base.n.__no_type_check__', 'ntf.__no_type_check__',
              'ntf.__annotations__', 'va.__annotations__',
              'vb.__annotations__', 'vc.__annotations__',
              'vd.__annotations__', 've.__annotations__']:
        step('eval', e)
    for e in ['Unpack[Ts]', 'Unpack[tuple[int, str]]', 'TT', 'TT1', 'CT',
              'A[int, str]', 'A[*tuple[int, ...]]', 'A[()]', 'D[int, *Ts, str]',
              'UT', 'Ts', 'typing.Unpack']:
        step('origin', e)
        step('args', e)
    for e in ['TT', 'TT1', 'TT2', 'CT', 'UT', 'Unpack[Ts]',
              'A[T, *Us, int]', 'tuple[*tuple[T, *Ts]]']:
        step('attr', e, '__parameters__')
    for a, b in [('Unpack[Ts]', 'Unpack[Ts]'), ('Unpack[Ts]', 'Unpack[Us]'),
                 ('tuple[*tuple[int, ...]]', 'tuple[tuple[int, ...]]'),
                 ('tuple[*tuple[int, ...]]', 'tuple[*tuple[int, ...]]'),
                 ('A[int]', 'A[*tuple[int]]'), ('Ts', 'Ts'), ('Ts', 'Us')]:
        step('eq', a, b)
    step('isinst', 'Ts', 'TypeVarTuple')
    step('type', 'Ts')
    for e in ['va', 'vb', 'vc', 'vd', 've', 'NTC', 'NTC.f', 'NTC.s', 'NTC.c',
              'NTC.Inner', 'NTC.Inner.g', 'NTCSub', 'Base.n', 'ntf',
              'Marked']:
        step('hints', e)
    step('module', 'aliases', ALIASES)
    for e in ALIAS_EVALS.splitlines():
        step('eval', e)
    for e in ['A', 'L', 'L[int]']:
        step('origin', e)
        step('args', e)
    for a, b in [('A', 'A'), ('A', 'L'), ('L[int]', 'L[int]'),
                 ('L[int]', 'L[str]'), ('A', 'A.__value__')]:
        step('eq', a, b)
    for e in ['A', 'L[int]', 'L.__type_params__[0]']:
        step('type', e)
    step('isinst', 'A', 'TypeAliasType')
    step('isinst', 'L[int]', 'TypeAliasType')
    step('isinst', '1', 'A')
    step('issub', 'int', 'A')
    step('hints', 'K')
    step('hints', 'uses')
    title('type parameters of functions and classes')
    step('module', 'generics', GENERICS)
    for e in GENERIC_EVALS.splitlines():
        step('eval', e)
    for e in ['Box', 'Box.put', 'Box.conv', 'Pair', 'Own', 'Own.m', 'first',
              'many', 'text', 'Sub', 'Outer.In', 'Outer.In.m', 'Rec', 'Data',
              'Nt', 'Td', 'wrapped']:
        step('hints', e)
        step('attr', e, '__type_params__')
    for i, src in enumerate(BAD_GENERICS):
        step('module', 'bad_gen%d' % i,
             'from typing import Generic, Protocol, TypeVar\n\n'
             'S = TypeVar("S")\n\n\n' + src)
    title('wrong uses of TypeVarTuple')
    step('module', 'bad_ts1',
         'from typing import Generic, List, TypeVar, TypeVarTuple, Unpack'
         '\n\nT = TypeVar("T")\n'
         'Ts = TypeVarTuple("Ts")\n\n\n'
         'class B(Generic[T], List[Unpack[Ts]]):\n    pass\n')
    step('module', 'bad_ts2',
         'from typing import Unpack, TypeVarTuple\n\n'
         'Ts = TypeVarTuple("Ts")\n\n\n'
         'class B(Unpack[Ts]):\n    pass\n')
    title('the names of typing.__all__')
    names_steps(step)
    return '\n'.join(out) + '\n'


# type parameters of functions and classes (PEP 695)
GENERICS = '''import functools
import typing
from typing import (Annotated, Callable, Generic, List, NamedTuple, Optional,
                    Protocol, TypedDict, TypeVar, Union, get_overloads,
                    overload, runtime_checkable)

S = TypeVar('S')
T = str
Other = int


def first[T](items: list[T], default: 'T' = None) -> T:
    pass


def many[T: Later, *Ts, **P, U: (int, str), V: list[T]](
        f: Callable[P, T], *args: *Ts, u: U, v: 'V') -> tuple[*Ts, T]:
    pass


def text[Other](x: 'Other', y: 'list[T]', z: 'Later') -> 'Optional[Other]':
    pass


class Later:
    pass


class Box[T]:
    item: T
    other: 'T'
    named: 'List[Other]'

    def put(self, x: T, y: 'T') -> 'Box[T]':
        pass

    def conv[V](self, f: Callable[[T], V]) -> V:
        pass

    type Alias = dict[T, T]
    type Alias2[W: T] = dict[T, W]


class Pair[K, V: (int, str)](Box[K]):
    k: K
    v: 'V'


class Own[T]:
    T = int
    a: 'T'
    b: T

    def m(self, x: T) -> 'T':
        pass


class Sub[A](Pair[A, int], List[A]):
    pass


class Outer[T]:
    class In[U](Box[U]):
        u: U
        t: T

        def m[W](self, t: T, u: U, w: W): pass


class Rec[T: 'Rec']:
    r: 'Rec[T]'


class Var[*Ts]:
    pass


class Spec[**P]:
    pass


class Mix[T, *Ts, **P](Box[T]):
    pass


@runtime_checkable
class Pro[T](Protocol):
    def run(self) -> T: ...


class Impl(Pro[int]):
    def run(self): pass


class Meth(Pro[int]):
    def __init__(self, x: int): pass


class Data[T]: pass


class Nt[T](NamedTuple):
    x: T
    y: int = 3


class Td[T](TypedDict):
    x: T
    y: 'T'


@functools.wraps(first)
def wrapped(x): pass


class Plain:
    pass
'''

GENERIC_EVALS = '''first.__type_params__
first.__annotations__
many.__type_params__
many.__annotations__
many.__type_params__[0].__bound__
many.__type_params__[0].__constraints__
many.__type_params__[3].__constraints__
many.__type_params__[4].__bound__
many.__type_params__[0].__infer_variance__
many.__type_params__[0].__module__
text.__annotations__
Box.__type_params__
Box.__parameters__
Box.__orig_bases__
Box.__bases__
Box.__mro__
Box.__annotations__
Box[int]
Box[int].__origin__
Box[int, str]
Box[()]
Box[S]
Box[S][int]
Box.Alias
Box.Alias.__value__
Box.Alias2[int]
Box.Alias2.__type_params__
Box.Alias2.__type_params__[0].__bound__
Box.conv.__type_params__
Box.conv.__annotations__
Box.put.__type_params__
Pair.__type_params__
Pair.__parameters__
Pair.__orig_bases__
Pair.__mro__
Pair[int, str]
Pair[int]
Own.__annotations__
Own.T
Own.m.__annotations__
Sub.__parameters__
Sub.__orig_bases__
Sub.__mro__
Sub[int]
Outer.In.__annotations__
Outer.In.__parameters__
Outer.In.__orig_bases__
Outer.In.m.__annotations__
Rec.__type_params__[0].__bound__
Rec[int]
Var.__parameters__
Var.__type_params__
Var.__orig_bases__
Var[int, str]
Var[()]
Spec.__orig_bases__
Spec[int, str]
Spec[[int]]
Mix.__orig_bases__
Mix[int, str, bool, [int]]
Pro.__type_params__
Pro.__parameters__
Pro.__orig_bases__
Pro[int]
Pro._is_protocol
Pro.__init__
Pro()
Impl()
Impl(1)
Impl.__init__
Meth.__init__
Pro.__protocol_attrs__
Nt.__parameters__
Nt.__orig_bases__
Nt.__bases__
Nt[int]
Td.__parameters__
Td.__orig_bases__
Td[int]
Plain.__type_params__
int.__type_params__
Plain.__annotations__
Impl.__type_params__
wrapped.__type_params__
wrapped.__annotations__
first.__annotations__['items'][int]
list[first.__type_params__[0]]
Optional[first.__type_params__[0]]
Union[first.__type_params__[0], int]
first.__type_params__[0] | None
typing.override.__annotations__
typing.override.__type_params__
typing.override.__type_params__[0].__bound__
typing.reveal_type.__annotations__
typing.reveal_type.__type_params__
typing.assert_never.__annotations__
typing.dataclass_transform.__annotations__
typing.dataclass_transform.__kwdefaults__'''

BAD_GENERICS = ['class C[T](Generic[T]):\n    pass\n',
                'class C[T](Generic[S]):\n    pass\n',
                'class C[T](Protocol[T]):\n    pass\n',
                'class C[T](Generic):\n    pass\n',
                'class C[T](Protocol):\n    pass\n',
                'class B(Generic[S]):\n    pass\n\n\n'
                'class C[T](B[S]):\n    pass\n',
                'class B[T]:\n    pass\n\n\nclass O[T]:\n'
                '    class C[U](B[T]):\n        pass\n']

# the statement type X = ..., TypeAliasType and two decorators
ALIASES = '''from typing import (Annotated, Callable, ClassVar, Generic, List,
                    Literal, Optional, TypeAliasType, TypeVar, Union,
                    dataclass_transform, final, no_type_check,
                    no_type_check_decorator)

T = TypeVar('T')
type A = int
type L[T1] = list[T1]
type R = Later | None
type Bad = nope.x
type Bound[T1: Later, *Ts, **P, U: (int, str), V: list[T1]] = list[T1]


class Later:
    pass


class K:
    X = int
    type A = X
    type G[X] = dict[X, Later]
    a: A
    g: G[str]


class Plain:
    pass


@dataclass_transform(order_default=True)
class Marked:
    pass


def fun(x: int):
    pass


def uses(a: A, b: L[int]) -> A:
    pass


M = TypeAliasType('M', dict[str, T], type_params=(T,))
'''

ALIAS_EVALS = '''A
A.__name__
A.__value__
A.__type_params__
A.__parameters__
A.__module__
A.__qualname__
A.nope
A.__doc__
A()
A[int]
A | int
int | A
A | None
None | A
A | A
A | 'x'
A | 1
A | T
T | A
L
L.__value__
L.__type_params__
L.__parameters__
L[int]
L[int, str]
L[()]
L[T]
L[T][int]
L[T].__parameters__
L[int] | None
L[int] | L[int]
L[int].__value__
L[*tuple[int]]
R.__value__
Bad
Bound.__type_params__
Bound.__parameters__
Bound.__type_params__[0].__infer_variance__
Bound.__type_params__[0].__bound__
Bound.__type_params__[0].__constraints__
Bound.__type_params__[0].__module__
Bound.__type_params__[3].__constraints__
Bound.__type_params__[3].__bound__
Bound.__type_params__[4].__bound__
Bound.__type_params__[1].__module__
Bound.__type_params__[2].__infer_variance__
Bound[int, str, [int], str, A]
K.A
K.A.__value__
K.A.__module__
K.G.__value__
M
M.__module__
M.__value__
M[int]
M.__type_params__
list[A]
list[L]
list[L].__parameters__
list[L][int]
List[A]
List[L].__parameters__
List[L][int]
Optional[A]
Union[A, int]
Union[L[int], None]
Annotated[A, 1]
ClassVar[L]
Callable[[L], L]
tuple[L, ...]
Literal[A]
Generic[L]
TypeAliasType
TypeAliasType.__module__
TypeAliasType('N', int)
TypeAliasType('N', int).__type_params__
TypeAliasType('N', int, type_params=())[int]
TypeAliasType()
TypeAliasType('N')
TypeAliasType(name='N')
TypeAliasType(1, int)
TypeAliasType('N', int, type_params=[T])
TypeAliasType('N', int, type_params=1)
TypeAliasType('N', int, type_params=(int,)).__type_params__
TypeAliasType('N', int, type_params=(int,)).__parameters__
TypeAliasType('N', int, (T,))
TypeAliasType('N', 1, 2, 3)
TypeAliasType('N', int, foo=1)
TypeAliasType('N', int, name='M')
TypeAliasType('N', int, value='M')
TypeAliasType(name='N', value=3).__value__
TypeAliasType(name='N', value=3, type_params=(), x=1)
TypeAliasType('N', T, type_params=(T,))[int].__name__
no_type_check_decorator()
no_type_check_decorator(1)
no_type_check_decorator(1, 2)
no_type_check_decorator(no_type_check)
no_type_check_decorator(no_type_check).__wrapped__
no_type_check_decorator(len)
no_type_check_decorator(final)(Plain)
Plain.__no_type_check__
Plain.__final__
no_type_check_decorator(fun)
no_type_check_decorator(fun).__name__
no_type_check_decorator.__doc__
dataclass_transform()
dataclass_transform()(Plain)
Plain.__dataclass_transform__
dataclass_transform()(fun)
fun.__dataclass_transform__
dataclass_transform(1)
dataclass_transform(1, 2)
dataclass_transform()()
dataclass_transform()(1)
dataclass_transform()(int)
dataclass_transform(eq_default=False, frozen_default=1, field_specifiers=(int, fun), zz=3)(Plain)
Plain.__dataclass_transform__
Marked.__dataclass_transform__
dataclass_transform.__doc__'''

NAMES = '''import collections
import collections.abc
import contextlib
import re
import typing
from typing import (AbstractSet, AnyStr, AsyncContextManager, Awaitable,
    BinaryIO, ByteString, Callable, ChainMap, Collection, Container,
    ContextManager, Counter, DefaultDict, Deque, Generator, Hashable, IO,
    Iterable, Iterator, List, Mapping, Match, MutableMapping,
    MutableSequence, MutableSet, OrderedDict, Pattern, Reversible,
    Sequence, Sized, SupportsAbs, SupportsBytes, SupportsComplex,
    SupportsFloat, SupportsIndex, SupportsInt, SupportsRound, Text, TextIO,
    TypeVar)
T = TypeVar('T')

class Dequeish(Deque[int]): pass
class Counts(Counter[str]): pass
class Chain(ChainMap[str, int]): pass
class Ordered(OrderedDict[str, int]): pass
class Default(DefaultDict[str, List[int]]): pass
class Ctx(ContextManager[int]):
    def __exit__(self, *a): pass
class Enters:
    def __enter__(self): pass
    def __exit__(self, *a): pass
class ACtx:
    async def __aenter__(self): pass
    async def __aexit__(self, *a): pass
class HasInt:
    def __int__(self): return 1
class HasAll:
    def __float__(self): pass
    def __complex__(self): pass
    def __bytes__(self): pass
    def __index__(self): pass
    def __abs__(self): pass
    def __round__(self, n=0): pass
class NoIter:
    __iter__ = None
    def __len__(self): return 0
class Seq:
    def __len__(self): return 0
    def __iter__(self): pass
    def __contains__(self, x): pass
    def __reversed__(self): pass
class Gen:
    def __iter__(self): pass
    def __next__(self): pass
    def send(self, v): pass
    def throw(self, *a): pass
    def close(self): pass
class File(IO[str]): pass
class Text2(TextIO): pass

def f(a: Deque[int], b: 'DefaultDict[str, int]', c: IO[str], d: TextIO,
      e: Pattern[str], g: Match[bytes], h: SupportsInt,
      i: 'SupportsAbs[int]', j: Text) -> ContextManager[BinaryIO]: pass
'''

# the names that came with that module
NEW_NAMES = ['ByteString', 'ContextManager', 'AsyncContextManager',
             'ChainMap', 'Counter', 'Deque', 'DefaultDict', 'OrderedDict',
             'Match', 'Pattern', 'Text', 'BinaryIO', 'IO', 'TextIO',
             'SupportsAbs', 'SupportsBytes', 'SupportsComplex',
             'SupportsFloat', 'SupportsIndex', 'SupportsInt',
             'SupportsRound']


CHECKS = ['typing.Any', 'typing.Union', 'typing.Union[int, str]',
          'int | str', 'int | None', 'typing.Optional[str]', 'List[int]',
          'list[int]', 'int | list[int]', 'typing.Union[int, List[int]]',
          'typing.Literal[1]', 'typing.Annotated[int, 1]', 'typing.Literal',
          'typing.Generic[T]', 'typing.Callable[[int], str]', 'typing.Tuple',
          'typing.Callable', 'T', 'typing.Generic', 'ByteString',
          'typing.Type', '(int, List)', '(int, List[int])', '1']
ABC_ALIASES = ['collections.abc.Sequence[int]', 'collections.abc.Set[T]',
               'collections.abc.Mapping[str, T]', 'collections.abc.Sized[int]',
               'collections.abc.Hashable[int]', 'collections.abc.Iterator[()]',
               'collections.abc.Awaitable[int]',
               'collections.abc.Callable[[int, T], str]',
               'collections.abc.Callable[..., T]',
               'collections.abc.Callable[[], T]',
               'collections.abc.Callable[int, str]',
               'collections.abc.Callable[int]',
               'collections.abc.Callable[[int], str, 1]',
               'collections.abc.Callable[[int, T], T][bytes]',
               'collections.abc.Mapping[str, T][List[int]]',
               'collections.abc.KeysView[int]',
               'contextlib.AbstractContextManager[int]',
               'type[int]', 'enumerate[int]', 'int[int]', 'bool[int]',
               'property[int]', 'BaseExceptionGroup[OSError]',
               'ExceptionGroup[OSError]', 'staticmethod[int, str]']


def names_steps(step):
    step('module', 'names', NAMES)
    step('eval', 'typing.__all__')
    for n in typing.__all__:
        step('eval', 'typing.' + n)
    for n in NEW_NAMES:
        step('origin', n)
        step('args', n)
        for a in ('__name__', '__module__', '__parameters__', '__mro__',
                  '__doc__' if n.startswith('Supports') or
                  n.endswith('IO') else '__origin__',
                  '__abstractmethods__', '__type_params__'):
            if a == '__abstractmethods__' and n.endswith('IO'):
                step('sorted', n + '.' + a)
            else:
                step('attr', n, a)
        for i in ('int', 'str, int', '()', 'T'):
            step('eval', '%s[%s]' % (n, i))
    for e in ['Deque[int]', 'Counter[str]', 'ChainMap[str, int]',
              'DefaultDict[str, int]', 'OrderedDict[str, int]',
              'Pattern[str]', 'Match[bytes]', 'ContextManager[int]',
              'AsyncContextManager[int]', 'IO[str]', 'SupportsAbs[int]',
              'SupportsRound[T]', 'collections.deque[int]',
              'collections.defaultdict[int, str]', 're.Pattern[str]',
              'collections.Counter[str]', 'collections.ChainMap[str, int]',
              'collections.OrderedDict[int, int]', 're.Match[str]']:
        step('eval', e)
        step('origin', e)
        step('args', e)
    for c in ['Dequeish', 'Counts', 'Chain', 'Ordered', 'Default', 'Ctx',
              'File', 'Text2', 'collections.deque', 'collections.Counter',
              'collections.OrderedDict', 'collections.ChainMap',
              'collections.defaultdict', 're.Pattern', 're.Match',
              'contextlib.AbstractContextManager']:
        step('eval', c)
        step('attr', c, '__mro__')
        step('attr', c, '__orig_bases__')
        step('attr', c, '__module__')
        step('attr', c, '__base__')
    abcs = ['Hashable', 'Sized', 'Iterable', 'Iterator', 'Reversible',
            'Container', 'Collection', 'Callable', 'AbstractSet',
            'MutableSet', 'Mapping', 'MutableMapping', 'Sequence',
            'MutableSequence', 'Generator', 'Awaitable', 'ContextManager',
            'AsyncContextManager', 'SupportsInt', 'SupportsFloat',
            'SupportsComplex', 'SupportsBytes', 'SupportsIndex',
            'SupportsAbs', 'SupportsRound', 'Deque', 'Counter', 'ChainMap',
            'collections.abc.Buffer', 'IO']
    for c in ['int', 'str', 'bytes', 'bytearray', 'list', 'tuple', 'dict',
              'set', 'frozenset', 'range', 'float', 'complex', 'bool',
              'object', 'type', 'memoryview', 'collections.deque',
              'collections.Counter', 'collections.ChainMap',
              'collections.OrderedDict', 'Enters', 'ACtx', 'HasInt',
              'HasAll', 'NoIter', 'Seq', 'Gen', 'Ctx', 'File', 'Chain',
              'Dequeish']:
        for a in abcs:
            step('issub', c, a)
    for v in ['1', "'s'", '[1]', '{}', '(1,)', '1.5', 'None', 'f', 'len',
              'int', 'Enters()', 'HasInt()', 'Seq()', 'NoIter()']:
        for a in abcs:
            step('isinst', v, a)
    for v in ['1', "'s'", 'None', '[1]']:
        for a in CHECKS:
            step('isinst', v, a)
    for c in ['int', 'str', 'list', 'type(None)', 'List', 'List[int]',
              'typing.Any', '1']:
        for a in CHECKS + ['int', 'List']:
            step('issub', c, a)
    for e in ABC_ALIASES:
        step('eval', e)
        step('origin', e)
        step('args', e)
        step('attr', e, '__parameters__')
    for n in ['typing.Any', 'typing.Union', 'List', 'List[int]',
              'typing.Union[int, str]', 'collections.abc.Set[int]',
              'typing.Callable[[int], str]', 'typing.Literal[1]',
              'typing.Annotated[int, 1]', 'Deque[int]', 'Text2',
              'typing.Generic[T]']:
        for a in ['__name__', '__qualname__', '__module__', '__origin__',
                  '__args__', '__parameters__', '__zz__', 'zz', 'append',
                  '__abstractmethods__']:
            # the order of a set changes from run to run
            if n != 'collections.abc.Set[int]' or 'abs' not in a:
                step('attr', n, a)
    step('hints', 'f')
    for c in ['IO.read', 'IO.write', 'IO.__enter__', 'BinaryIO.write',
              'TextIO.__enter__', 'SupportsRound.__round__',
              'SupportsAbs.__abs__', 'SupportsInt.__int__']:
        step('hints', c)
    for e in ['File()', 'Ctx()', 'SupportsInt()', 'IO()']:
        step('eval', e)


TYPING_DEFS = ('cast', 'assert_type', 'get_type_hints', 'get_origin',
               'get_args', 'final', 'overload', 'get_overloads',
               'clear_overloads', '_overload_dummy', 'runtime_checkable',
               'is_typeddict', 'NamedTuple', 'TypedDict', 'override',
               'no_type_check', 'no_type_check_decorator', 'assert_never',
               'reveal_type', 'dataclass_transform')

# the defs run before the forms are made: the annotations and type
# parameters of these heads are added afterwards (Annotate)
HEADS = {
    'def assert_never(arg: Never, /) -> Never:':
        'def assert_never(arg, /):',
    'def reveal_type[T](obj: T, /) -> T:': 'def reveal_type(obj, /):',
    'def override[F: _Func](method: F, /) -> F:': 'def override(method, /):',
}


def typing_source():
    """the docstring of Lib/typing.py and the defs the Typing unit writes
    in Pascal"""
    with open(typing.__file__, encoding='utf-8') as f:
        src = f.read()
    lines = src.splitlines(keepends=True)
    tree = ast.parse(src)
    out = [ast.get_source_segment(src, tree.body[0])]
    for node in tree.body:
        if isinstance(node, ast.FunctionDef) and node.name in TYPING_DEFS:
            if node.decorator_list:
                raise SystemExit('a decorator on ' + node.name)
            text = ''.join(lines[node.lineno - 1:node.end_lineno])
            # the head of dataclass_transform has a line for each parameter
            end = 1 if node.name != 'dataclass_transform' else (
                node.body[0].lineno - node.lineno)
            split = text.splitlines(keepends=True)
            head = ''.join(split[:end]).rstrip('\n')
            rest = ''.join(split[end:])
            if end > 1:
                head = ('def dataclass_transform(*, eq_default=True, '
                        'order_default=False,\n'
                        '                        kw_only_default=False, '
                        'frozen_default=False,\n'
                        '                        field_specifiers=(), '
                        '**kwargs):')
            out.append(HEADS.get(head, head) + '\n' + rest)
    return '\n\n'.join(out) + '\n\nText = str\n\n' + segment(
        src, lambda n: isinstance(n, ast.Assign) and
        ast.unparse(n.targets[0]) == '__all__')


def segment(src, pred):
    """the statements of src that pred takes, with their decorators,
    without the __class_getitem__ assignments the model cannot run"""
    lines = src.splitlines(keepends=True)
    out = []
    for node in ast.parse(src).body:
        if pred(node):
            first = min([node.lineno] + [d.lineno for d in getattr(
                node, 'decorator_list', [])])
            seg = [l for l in lines[first - 1:node.end_lineno]
                   if '__class_getitem__ = classmethod(' not in l]
            out.append(''.join(seg))
    return '\n\n'.join(out)


def classes(src, names):
    return segment(src, lambda n: isinstance(n, ast.ClassDef) and
                   n.name in names)


def read(module):
    with open(module.__file__, encoding='utf-8') as f:
        return f.read()


def typing_classes():
    """the classes of Lib/typing.py that are run after the Typing unit
    made the forms they use"""
    return ('from abc import abstractmethod\n\n' + classes(read(typing), [
        'SupportsInt', 'SupportsFloat', 'SupportsComplex', 'SupportsBytes',
        'SupportsIndex', 'SupportsAbs', 'SupportsRound', 'IO', 'BinaryIO',
        'TextIO']))


def collections_source():
    """the classes of Lib/collections/__init__.py that typing.py has
    aliases of and that are Python code, without the decorator of
    ChainMap.__repr__, which the model cannot run"""
    return ('from collections.abc import MutableMapping, MutableSequence'
            '\n\n' + classes(read(collections), ['Counter', 'ChainMap'])
            .replace('_collections_abc.', '')
            .replace('    @_recursive_repr()\n', ''))


def contextlib_source():
    return 'import abc\n\n' + classes(read(contextlib), [
        'AbstractContextManager', 'AbstractAsyncContextManager'])


def abc_registrations():
    """the calls X.register(Y) of Lib/_collections_abc.py for the Y that
    are names of the builtins"""
    import _collections_abc
    return segment(read(_collections_abc), lambda n: isinstance(
        n, ast.Expr) and isinstance(n.value, ast.Call) and
        n.value.func.attr == 'register' and
        hasattr(builtins, n.value.args[0].id)).replace('\n\n', '\n')


def c_class_rows():
    """the classes in C that typing.py has aliases of: (path, kind, text
    signature, module or value)"""
    rows = []
    for cls in (collections.deque, collections.defaultdict,
                collections.OrderedDict, re.Pattern, re.Match):
        name = cls.__name__
        rows.append((name, 'class', cls.__text_signature__ or '',
                     cls.__module__, cls.__bases__[0].__name__))
        for attr, v in vars(cls).items():
            kind = type(v).__name__
            ts = v if kind == 'str' else getattr(
                v, '__text_signature__', None) or ''
            rows.append((name + '.' + attr, kind, ts, '', ''))
    return rows


def write_c_classes():
    rows = c_class_rows()
    path = os.path.join(netscript.UNITS, 'Typing', 'typing_c_classes.inc')
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write('{ The classes in C of CPython %s that typing.py has '
                'aliases of, with their\n  attributes, written by '
                'src/typing_goldens.py }\n\n' % sys.version.split()[0])
        f.write('type\n  TCClassRow = record\n    Path, Kind, TextSig, '
                'Module, Base: string;\n  end;\n\nconst\n'
                '  C_CLASS_ROWS: array[0..%d] of TCClassRow = (\n' % (
                    len(rows) - 1))
        f.write(',\n'.join(
            "    (Path: '%s'; Kind: '%s';\n      TextSig: %s; "
            "Module: '%s'; Base: '%s')" % (
                r[:2] + (netscript.quote(r[2]) if r[2] else "''",) + r[3:])
            for r in rows))
        f.write(');\n')


def abc_source():
    """the classes of Lib/_collections_abc.py, without the
    __class_getitem__ and __abc_tpflags__ assignments the model cannot
    run"""
    import _collections_abc
    with open(_collections_abc.__file__, encoding='utf-8') as f:
        src = f.read()
    lines = src.splitlines(keepends=True)
    tree = ast.parse(src)
    out = ['from abc import ABCMeta, abstractmethod\n']
    for node in tree.body:
        if isinstance(node, ast.ClassDef):
            if node.decorator_list:
                raise SystemExit('a decorator on ' + node.name)
            if node.name == '_CallableGenericAlias':
                continue
            seg = [l for l in lines[node.lineno - 1:node.end_lineno]
                   if '__class_getitem__ = classmethod(' not in l and
                   '__abc_tpflags__ = ' not in l]
            out.append(''.join(seg))
    return '\n\n'.join(out)


def write_sources():
    for name, const, text, what in [
            ('typing_source.inc', 'TYPING_SOURCE', typing_source(),
             'The docstring of Lib/typing.py of CPython %s and the defs of '
             'the functions the Typing unit writes in Pascal'),
            ('collections_abc_source.inc', 'COLLECTIONS_ABC_SOURCE',
             abc_source(),
             'The classes of Lib/_collections_abc.py of CPython %s, without '
             'the __class_getitem__ and __abc_tpflags__ assignments'),
            ('collections_abc_register.inc', 'COLLECTIONS_ABC_REGISTER',
             abc_registrations(),
             'The registrations of built-in classes in '
             'Lib/_collections_abc.py of CPython %s'),
            ('typing_classes_source.inc', 'TYPING_CLASSES_SOURCE',
             typing_classes(),
             'The classes of Lib/typing.py of CPython %s that need its '
             'forms'),
            ('collections_source.inc', 'COLLECTIONS_SOURCE',
             collections_source(),
             'Two classes of Lib/collections/__init__.py of CPython %s'),
            ('contextlib_source.inc', 'CONTEXTLIB_SOURCE',
             contextlib_source(),
             'Two classes of Lib/contextlib.py of CPython %s')]:
        path = os.path.join(netscript.UNITS, 'Typing', name)
        with open(path, 'w', encoding='utf-8', newline='\n') as f:
            f.write('{ ' + what % sys.version.split()[0] +
                    ', written by src/typing_goldens.py }\n\n')
            f.write('const\n  %s =\n    %s;\n' % (const,
                                                  netscript.quote(text)))


if __name__ == '__main__':
    write_sources()
    write_c_classes()
    netscript.generate('Typing', Runner(), build())
