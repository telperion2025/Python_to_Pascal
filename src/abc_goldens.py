"""Goldens of units/fpc/Abc from CPython 3.12.

    python3.12 -u src/abc_goldens.py [-v]

The steps are those of netscript, "verb|argument|...", with the answer of
real CPython; the Pascal side runs the modules in the object model of
units/fpc/PyObjects.

    module|NAME|SRC     import the module NAME of source SRC
    issub|PATH|INFO     repr(issubclass(PATH, INFO))
    isinst|PATH|INFO    repr(isinstance(PATH, INFO))
    register|ABC|PATH   ABC.register(PATH), answering the __qualname__ of
                        what it gives
    mark                notes abc.get_cache_token()
    token               how many times it has changed since the mark
    new|PATH            object.__new__(PATH), '' when it can be made
    abstracts|PATH      sorted(PATH.__abstractmethods__)
    update|PATH         abc.update_abstractmethods(PATH), answering the
                        __qualname__ of what it gives
    regclear|PATH, cacheclear|PATH   PATH._abc_registry_clear() and
                        PATH._abc_caches_clear()
    hook|PATH           nothing here; the Pascal side gives PATH a
                        __subclasshook__ in Pascal that does what the one
                        in Python of the module does

A PATH is a module name (or builtins) and attributes, dotted, or None;
INFO is one PATH or several joined with ',', a tuple. An error answers
with its class name and str()."""

import abc
import builtins
import importlib
import os
import sys

import netscript

DIR = '/tmp/abc_goldens'


def esc(s):
    """a source text as a netscript argument"""
    return (s.replace('\\', '\\\\').replace('\n', '\\n')
            .replace('|', '\\p'))


def resolve(path):
    if path == 'None':
        return None
    parts = path.split('.')
    obj = builtins if parts[0] == 'builtins' else sys.modules[parts[0]]
    for p in parts[1:]:
        obj = getattr(obj, p)
    return obj


def info(spec):
    if ',' in spec:
        return tuple(resolve(p) for p in spec.split(','))
    return resolve(spec)


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)
        os.makedirs(DIR, exist_ok=True)
        sys.path.insert(0, DIR)
        self.mark = abc.get_cache_token()

    def do_module(self, name, src):
        with open(os.path.join(DIR, name + '.py'), 'w', encoding='utf-8',
                  newline='') as f:
            f.write(src)
        sys.modules.pop(name, None)
        importlib.invalidate_caches()
        importlib.import_module(name)
        return ''

    def do_issub(self, path, spec):
        return repr(issubclass(resolve(path), info(spec)))

    def do_isinst(self, path, spec):
        return repr(isinstance(resolve(path), info(spec)))

    def do_register(self, cls, path):
        return resolve(cls).register(resolve(path)).__qualname__

    def do_mark(self):
        self.mark = abc.get_cache_token()
        return ''

    def do_token(self):
        return str(abc.get_cache_token() - self.mark)

    def do_new(self, path):
        cls = resolve(path)
        cls.__new__(cls)
        return ''

    def do_abstracts(self, path):
        return repr(sorted(resolve(path).__abstractmethods__))

    def do_update(self, path):
        return abc.update_abstractmethods(resolve(path)).__qualname__

    def do_regclear(self, path):
        resolve(path)._abc_registry_clear()
        return ''

    def do_cacheclear(self, path):
        resolve(path)._abc_caches_clear()
        return ''

    def do_hook(self, path):
        return ''


M1 = '''from abc import ABC, ABCMeta, abstractmethod


class Base(ABC):
    @abstractmethod
    def area(self):
        """the area"""

    @abstractmethod
    def name(self):
        pass

    def describe(self):
        return 1


class Half(Base):
    def area(self):
        return 0


class Full(Half):
    def name(self):
        return 'full'


class Plain:
    pass


class SubPlain(Plain):
    pass


class Other(metaclass=ABCMeta):
    pass


class Deep(Other):
    pass


class Virtual:
    pass


Base.register(Virtual)


@Other.register
class Decorated:
    pass


class Meta2(ABCMeta):
    pass


class WithMeta2(metaclass=Meta2):
    @abstractmethod
    def go(self):
        pass


class Kinds(ABC):
    @classmethod
    @abstractmethod
    def cm(cls):
        pass

    @staticmethod
    @abstractmethod
    def sm():
        pass

    @property
    @abstractmethod
    def prop(self):
        pass


class Old(ABC):
    @abc_abstractclassmethod
    def cm(cls):
        pass

    @abc_abstractstaticmethod
    def sm():
        pass

    @abc_abstractproperty
    def prop(self):
        pass


class OldDone(Old):
    cm = None
    sm = 1
    prop = 2


class KindsDone(Kinds):
    @classmethod
    def cm(cls):
        pass

    @staticmethod
    def sm():
        pass

    @property
    def prop(self):
        pass


class NoAbstract(ABC):
    def f(self):
        pass


class Mixed(Plain, Base):
    pass


x = 1
s = 'str'
none = None
'''.replace('abc_abstract', 'abstract').replace(
    'from abc import ABC, ABCMeta, abstractmethod',
    'from abc import (ABC, ABCMeta, abstractmethod, abstractclassmethod,\n'
    '                 abstractstaticmethod, abstractproperty)')

M2 = '''import abc


class A(abc.ABC):
    pass


class B(abc.ABC):
    pass


class C(abc.ABC):
    pass


class X:
    pass


class Y(X):
    pass


A.register(B)
B.register(C)
C.register(X)
A.register(A)


class Num(abc.ABC):
    pass


Num.register(int)
Num.register(float)
abc.update_abstractmethods(X)
'''

M3 = '''from abc import ABC


class Duck(ABC):
    @classmethod
    def __subclasshook__(cls, C):
        if any('quack' in B.__dict__ for B in C.__mro__):
            return True
        return NotImplemented


class Mallard:
    def quack(self):
        pass


class Decoy(Mallard):
    pass


class Stone:
    pass


class Robot(Duck):
    pass
'''


def build():
    out = []

    def title(t):
        out.append('= ' + t)

    def step(*parts):
        out.append('|'.join(parts))

    title('ABCs, abstract methods and object()')
    step('module', 'm1', esc(M1))
    for p in ['Base', 'Half', 'Full', 'Plain', 'Other', 'WithMeta2', 'Kinds',
              'KindsDone', 'Old', 'OldDone', 'NoAbstract', 'Mixed',
              'Virtual', 'Decorated', 'Deep']:
        step('abstracts', 'm1.' + p)
        step('new', 'm1.' + p)
    title('issubclass and isinstance')
    paths = ['m1.Base', 'm1.Half', 'm1.Full', 'm1.Plain', 'm1.SubPlain',
             'm1.Other', 'm1.Deep', 'm1.Virtual', 'm1.Decorated', 'm1.Mixed',
             'm1.WithMeta2', 'builtins.object', 'builtins.int',
             'builtins.str']
    for a in paths:
        for b in ['m1.Base', 'm1.Half', 'm1.Other', 'm1.Plain',
                  'builtins.object']:
            step('issub', a, b)
    step('issub', 'm1.Virtual', 'm1.Plain,m1.Base')
    step('issub', 'm1.SubPlain', 'm1.Other,m1.Base')
    step('issub', 'm1.SubPlain', 'm1.Other,m1.Plain')
    for a in ['m1.x', 'm1.s', 'None']:
        step('isinst', a, 'm1.Base')
        step('isinst', a, 'builtins.object')
        step('isinst', a, 'builtins.int')
        step('isinst', a, 'builtins.int,builtins.str')
    title('errors')
    step('register', 'm1.Base', 'm1.x')
    step('register', 'm1.Base', 'None')
    step('issub', 'm1.x', 'm1.Base')
    step('issub', 'None', 'm1.Base')
    step('issub', 'm1.x', 'm1.Plain')
    step('issub', 'm1.Plain', 'm1.x')
    step('isinst', 'm1.x', 'm1.x')
    step('register', 'm1.Virtual', 'm1.Base')
    step('register', 'm1.Base', 'm1.Full')
    step('register', 'm1.Half', 'm1.Base')
    title('register, the cache token and the caches')
    step('mark')
    step('register', 'm1.Base', 'm1.Plain')
    step('token')
    step('issub', 'm1.SubPlain', 'm1.Base')
    step('issub', 'm1.SubPlain', 'm1.Half')
    step('register', 'm1.Base', 'm1.SubPlain')
    step('token')
    step('register', 'm1.Base', 'm1.Base')
    step('token')
    step('regclear', 'm1.Base')
    step('issub', 'm1.SubPlain', 'm1.Base')
    step('cacheclear', 'm1.Base')
    step('issub', 'm1.SubPlain', 'm1.Base')
    step('issub', 'm1.Virtual', 'm1.Base')
    step('token')
    step('mark')
    step('module', 'm2', esc(M2))
    step('token')
    for a in ['m2.A', 'm2.B', 'm2.C', 'm2.X', 'm2.Y', 'builtins.int',
              'builtins.bool', 'builtins.float', 'builtins.str']:
        for b in ['m2.A', 'm2.B', 'm2.C', 'm2.Num']:
            step('issub', a, b)
    step('isinst', 'm1.x', 'm2.Num')
    step('isinst', 'm1.s', 'm2.Num')
    step('register', 'm2.X', 'm2.A')
    step('register', 'm2.Y', 'm2.A')
    step('register', 'm2.C', 'm2.A')
    step('token')
    step('update', 'm2.X')
    step('update', 'm2.A')
    step('abstracts', 'm2.A')
    step('update', 'm1.Half')
    step('abstracts', 'm1.Half')
    title('__subclasshook__')
    step('module', 'm3', esc(M3))
    step('hook', 'm3.Duck')
    for a in ['m3.Mallard', 'm3.Decoy', 'm3.Stone', 'm3.Robot',
              'builtins.int']:
        step('issub', a, 'm3.Duck')
    step('register', 'm3.Duck', 'm3.Stone')
    step('issub', 'm3.Stone', 'm3.Duck')
    return '\n'.join(out) + '\n'


if __name__ == '__main__':
    netscript.generate('Abc', Runner(), build())
