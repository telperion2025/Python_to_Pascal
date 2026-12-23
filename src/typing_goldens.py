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

The expressions are evaluated in the module m of the first step.
Addresses in reprs are written 0x?. An error answers with its class name
and str()."""

import ast
import collections.abc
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
        if self.ns is None:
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
    return '\n'.join(out) + '\n'


TYPING_DEFS = ('cast', 'assert_type', 'get_type_hints', 'get_origin',
               'get_args', 'final')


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
            out.append(''.join(lines[node.lineno - 1:node.end_lineno]))
    return '\n\n'.join(out) + '\n'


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
            if node.name.startswith('_') or node.name == 'ByteString':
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
             'the __class_getitem__ and __abc_tpflags__ assignments')]:
        path = os.path.join(netscript.UNITS, 'Typing', name)
        with open(path, 'w', encoding='utf-8', newline='\n') as f:
            f.write('{ ' + what % sys.version.split()[0] +
                    ', written by src/typing_goldens.py }\n\n')
            f.write('const\n  %s =\n    %s;\n' % (const,
                                                  netscript.quote(text)))


if __name__ == '__main__':
    write_sources()
    netscript.generate('Typing', Runner(), build())
