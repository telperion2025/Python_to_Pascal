"""Goldens of units/fpc/Dataclasses from CPython 3.12.

    python3.12 -u src/dataclasses_goldens.py [-v]

Writes units/fpc/Dataclasses/dataclasses_source.inc, the definitions of
Lib/dataclasses.py of this CPython that the object model of
units/fpc/PyObjects runs as the module dataclasses (the imports of
modules it does not model, the statements that call into them, the
_recursive_repr decorator line of Field.__repr__ and
Field.__class_getitem__ are left out), and dataclasses_goldens.inc,
steps of netscript, "verb|argument|...", with the answer of real CPython:

    module|NAME|SRC     import the module NAME of source SRC
    fields|PATH         repr(dataclasses.fields(PATH))
    sig|PATH            str(inspect.signature(PATH))
    attrs|PATH          the names of PATH.__dict__, sorted, but __module__,
                        __doc__ (see doc), __dict__, __weakref__ and the
                        member descriptors of __slots__
    doc|PATH            repr(PATH.__doc__)
    qual|PATH           PATH.__qualname__
    repr|PATH           repr(PATH)
    isdc|PATH           repr(dataclasses.is_dataclass(PATH))
    abstracts|PATH      sorted(PATH.__abstractmethods__)
    mro|PATH            the __qualname__s of PATH.__mro__
    new|PATH            object.__new__(PATH), '' when it can be made

A PATH is a module name (or builtins) and attributes, dotted. Addresses
in reprs are written 0x?. An error answers with its class name and
str()."""

import ast
import builtins
import dataclasses
import importlib
import inspect
import os
import re
import sys
import types

import netscript

DIR = '/tmp/dataclasses_goldens'
ADDR = re.compile(r' at 0x[0-9a-f]+')

KEEP = ['__all__', 'FrozenInstanceError', '_HAS_DEFAULT_FACTORY_CLASS',
        '_HAS_DEFAULT_FACTORY', '_MISSING_TYPE', 'MISSING', '_KW_ONLY_TYPE',
        'KW_ONLY', '_FIELD_BASE', '_FIELDS', '_PARAMS', '_POST_INIT_NAME',
        '_recursive_repr', 'InitVar', 'Field', '_DataclassParams', 'field',
        'fields', '_dataclass_getstate', '_dataclass_setstate', 'dataclass',
        '_is_dataclass_instance', 'is_dataclass', 'asdict', 'astuple',
        'make_dataclass', 'replace']
MODELLED = ('sys', 'functools', 'abc')


def model_source():
    """the definitions of dataclasses.py the model runs, as they are
    there"""
    with open(dataclasses.__file__, encoding='utf-8') as f:
        src = f.read()
    lines = src.splitlines(keepends=True)
    out = []
    for node in ast.parse(src).body:
        name = None
        if isinstance(node, ast.Import):
            if all(a.name in MODELLED for a in node.names):
                out.append(''.join(lines[node.lineno - 1:node.end_lineno]))
            continue
        if isinstance(node, (ast.ClassDef, ast.FunctionDef)):
            name = node.name
        elif (isinstance(node, ast.Assign)
              and isinstance(node.targets[0], ast.Name)):
            name = node.targets[0].id
        if name not in KEEP:
            continue
        start = min([node.lineno] + [d.lineno for d in
                                     getattr(node, 'decorator_list', [])])
        seg = lines[start - 1:node.end_lineno]
        if name == 'Field':
            seg = [ln for ln in seg
                   if '__class_getitem__ = classmethod(GenericAlias)' not in ln
                   and ln.strip() != '@_recursive_repr']
        out.append(''.join(seg))
    return '\n\n'.join(out)


def clean(s):
    return ADDR.sub(' at 0x?', s)


def esc(s):
    """a source text as a netscript argument"""
    return (s.replace('\\', '\\\\').replace('\n', '\\n')
            .replace('|', '\\p'))


def resolve(path):
    parts = path.split('.')
    obj = builtins if parts[0] == 'builtins' else sys.modules[parts[0]]
    for p in parts[1:]:
        obj = getattr(obj, p)
    return obj


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)
        os.makedirs(DIR, exist_ok=True)
        sys.path.insert(0, DIR)

    def error(self, e):
        return clean('%s: %s' % (type(e).__name__, e))

    def do_module(self, name, src):
        with open(os.path.join(DIR, name + '.py'), 'w', encoding='utf-8',
                  newline='') as f:
            f.write(src)
        sys.modules.pop(name, None)
        importlib.invalidate_caches()
        importlib.import_module(name)
        return ''

    def do_fields(self, path):
        return clean(repr(dataclasses.fields(resolve(path))))

    def do_sig(self, path):
        return clean(str(inspect.signature(resolve(path))))

    def do_attrs(self, path):
        return ' '.join(sorted(
            n for n, v in vars(resolve(path)).items()
            if n not in ('__module__', '__doc__', '__dict__', '__weakref__')
            and not isinstance(v, types.MemberDescriptorType)))

    def do_doc(self, path):
        return repr(resolve(path).__doc__)

    def do_qual(self, path):
        return resolve(path).__qualname__

    def do_repr(self, path):
        return clean(repr(resolve(path)))

    def do_isdc(self, path):
        return repr(dataclasses.is_dataclass(resolve(path)))

    def do_abstracts(self, path):
        return repr(sorted(resolve(path).__abstractmethods__))

    def do_mro(self, path):
        return ' '.join(c.__qualname__ for c in resolve(path).__mro__)

    def do_new(self, path):
        cls = resolve(path)
        cls.__new__(cls)
        return ''


M1 = '''from dataclasses import dataclass, field, InitVar, KW_ONLY, fields
import dataclasses
from typing import ClassVar, List
import typing


@dataclass
class Point:
    x: int
    y: int = 0


@dataclass
class Doc:
    """A documented class."""
    a: str


@dataclass(order=True, frozen=True)
class Frozen:
    name: str
    rank: int = field(default=1, compare=False)
    tags: list = field(default_factory=list, repr=False)


@dataclass(eq=False)
class NoEq:
    a: int


@dataclass(unsafe_hash=True)
class Hashed:
    a: int
    b: int = field(hash=False)
    c: int = field(compare=False)


@dataclass
class WithHash:
    a: int

    def __hash__(self):
        return 1


@dataclass(frozen=True)
class FrozenHash:
    a: int
    b: str = 'x'


@dataclass(eq=True, frozen=False)
class Kinds:
    cv: ClassVar[int] = 3
    cv2: typing.ClassVar = 4
    iv: InitVar[int] = 5
    lst: List[int] = field(default_factory=list)
    m: dict = field(default_factory=dict, metadata={'unit': 'm'})
    hidden: int = field(default=7, init=False)

    def __post_init__(self, iv):
        pass


@dataclass
class KwOnly:
    a: int
    _: KW_ONLY
    b: int = 1
    c: int = field(default=2, kw_only=False)


@dataclass(kw_only=True)
class AllKw:
    a: int
    b: int = 2


@dataclass
class Base:
    x: int = 1
    y: str = 'y'


@dataclass
class Child(Base):
    z: float = 1.5
    x: int = 10


@dataclass
class SelfField:
    self: int


@dataclass(match_args=False, repr=False, init=False)
class Bare:
    a: int


@dataclass(slots=True)
class Slotted:
    a: int
    b: int = 2


@dataclass(slots=True, frozen=True, weakref_slot=True)
class SlottedFrozen:
    a: int


class NotDc:
    pass


@dataclass
class Strings:
    a: 'int'
    b: 'ClassVar[int]' = 1
    c: 'dataclasses.InitVar[str]' = 'c'
    d: 'typing.ClassVar[int]' = 2


@dataclass
class Empty:
    pass


P = dataclasses.make_dataclass('P', ['x', ('y', int), ('z', int,
                               field(default=0))], namespace={'k': 1},
                               frozen=True)
Q = dataclasses.make_dataclass('Q', [('a', int, field(default=5))],
                               bases=(Base,))
'''

ERRORS = [
    '@dataclass\nclass E:\n    a: int = 1\n    b: int\n',
    '@dataclass\nclass E:\n    a: list = []\n',
    '@dataclass\nclass E:\n    a: dict = {}\n',
    '@dataclass(order=True, eq=False)\nclass E:\n    a: int\n',
    '@dataclass(order=True)\nclass E:\n    a: int\n'
    '    def __lt__(self, o):\n        pass\n',
    '@dataclass(frozen=True)\nclass E:\n    a: int\n'
    '    def __setattr__(self, n, v):\n        pass\n',
    '@dataclass(unsafe_hash=True)\nclass E:\n    a: int\n'
    '    def __hash__(self):\n        return 1\n',
    '@dataclass\nclass E:\n    a = field(default=1)\n',
    '@dataclass\nclass E:\n    _: KW_ONLY\n    __: KW_ONLY\n',
    '@dataclass\nclass E:\n    a: ClassVar[int] = field(default_factory=list)\n',
    '@dataclass\nclass E:\n    a: ClassVar[int] = field(default=1, '
    'kw_only=True)\n',
    '@dataclass\nclass E:\n    a: int = field(default=1, default_factory=int)\n',
    '@dataclass(weakref_slot=True)\nclass E:\n    a: int\n',
    '@dataclass(slots=True)\nclass E:\n    __slots__ = ()\n    a: int\n',
    '@dataclass\nclass F:\n    a: int\n@dataclass(frozen=True)\nclass E(F):\n'
    '    b: int\n',
    '@dataclass(frozen=True)\nclass F:\n    a: int\n@dataclass\nclass E(F):\n'
    '    b: int\n',
    '@dataclass(bogus=1)\nclass E:\n    a: int\n',
    'E = dataclasses.make_dataclass("E", ["a", "a"])\n',
    'E = dataclasses.make_dataclass("E", ["class"])\n',
    'E = dataclasses.make_dataclass("E", ["1a"])\n',
    'E = dataclasses.make_dataclass("E", [("a", int, 1, 2)])\n',
    'E = field(1)\n',
    'E = dataclasses.fields(int)\n',
]
ERROR_HEAD = ('import dataclasses\nfrom dataclasses import dataclass, field, '
              'KW_ONLY\nfrom typing import ClassVar\n\n')

CLASSES = ['Point', 'Doc', 'Frozen', 'NoEq', 'Hashed', 'WithHash',
           'FrozenHash', 'Kinds', 'KwOnly', 'AllKw', 'Base', 'Child',
           'SelfField', 'Bare', 'Slotted', 'SlottedFrozen', 'Strings',
           'Empty', 'P', 'Q']
METHODS = ['__init__', '__repr__', '__eq__', '__lt__', '__le__', '__gt__',
           '__ge__', '__hash__', '__setattr__', '__delattr__']


def build():
    out = []

    def title(t):
        out.append('= ' + t)

    def step(*parts):
        out.append('|'.join(parts))

    title('dataclasses and what @dataclass adds')
    step('module', 'm1', esc(M1))
    ns = {}
    exec(compile(M1, 'm1', 'exec'), ns)
    for c in CLASSES:
        p = 'm1.' + c
        step('fields', p)
        step('sig', p)
        step('attrs', p)
        step('doc', p)
        step('qual', p)
        step('isdc', p)
        step('repr', p + '.__dataclass_params__')
        step('repr', p + '.__match_args__')
        step('repr', p + '.__hash__')
        step('mro', p)
        cls = ns[c]
        for m in METHODS:
            if m in vars(cls) and callable(vars(cls)[m]):
                step('sig', p + '.' + m)
                step('qual', p + '.' + m)
                step('repr', p + '.' + m + '.__module__')
        if '__repr__' in vars(cls):
            step('qual', p + '.__repr__.__wrapped__')
    for p in ['m1.Kinds.cv', 'm1.Kinds.iv', 'm1.Kinds.hidden',
              'm1.Point.y', 'm1.Frozen.rank', 'm1.P.k', 'm1.P.z',
              'm1.Slotted.__slots__', 'm1.SlottedFrozen.__slots__',
              'm1.SlottedFrozen.__getstate__', 'm1.Kinds.__annotations__',
              'm1.Kinds.__dataclass_fields__', 'm1.Point.__init__.__code__',
              'dataclasses.MISSING', 'dataclasses.KW_ONLY',
              'dataclasses._FIELD', 'dataclasses._HAS_DEFAULT_FACTORY',
              'dataclasses.InitVar', 'dataclasses.Field',
              'dataclasses.FrozenInstanceError']:
        step('repr', p)
    for p in ['m1.NotDc', 'm1.x', 'builtins.int']:
        step('isdc', p)
    title('abstract methods')
    step('module', 'm2', esc(
        'import abc\nfrom dataclasses import dataclass\n\n\n'
        'class A(abc.ABC):\n    @abc.abstractmethod\n    def f(self):\n'
        '        pass\n\n    @abc.abstractmethod\n    def __repr__(self):\n'
        '        pass\n\n\n@dataclass\nclass B(A):\n    x: int\n'))
    step('abstracts', 'm2.A')
    step('abstracts', 'm2.B')
    step('new', 'm2.B')
    title('errors')
    for i, e in enumerate(ERRORS):
        step('module', 'e%d' % i, esc(ERROR_HEAD + e))
    return '\n'.join(out) + '\n'


def write_source():
    path = os.path.join(netscript.UNITS, 'Dataclasses',
                        'dataclasses_source.inc')
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write('{ The definitions of Lib/dataclasses.py of CPython %s that '
                'the object model\n  runs, written by '
                'src/dataclasses_goldens.py }\n\n' % sys.version.split()[0])
        f.write('const\n  DATACLASSES_SOURCE =\n    %s;\n'
                % netscript.quote(model_source()))


if __name__ == '__main__':
    write_source()
    netscript.generate('Dataclasses', Runner(), build())
