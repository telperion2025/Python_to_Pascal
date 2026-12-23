"""Goldens of units/fpc/Numbers from CPython 3.12.

    python3.12 -u src/numbers_goldens.py [-v]

Writes units/fpc/Numbers/numbers_source.inc, the source of Lib/numbers.py
of this CPython, which the Numbers unit gives the object model of
units/fpc/PyObjects to run, and numbers_goldens.inc, steps of netscript,
"verb|argument|...", with the answer of real CPython:

    module|NAME|SRC     import the module NAME of source SRC
    issub|PATH|PATH     repr(issubclass(PATH, PATH))
    isinst|PATH|PATH    repr(isinstance(PATH, PATH))
    abstracts|PATH      sorted(PATH.__abstractmethods__)
    new|PATH            object.__new__(PATH), '' when it can be made
    repr|PATH           repr(PATH)
    doc|PATH            repr(PATH.__doc__)
    mro|PATH            the __qualname__s of PATH.__mro__
    attrs|PATH          the names of PATH.__dict__ but __module__, __doc__,
                        __abstractmethods__ and _abc_impl, sorted
    abstract|PATH|NAME  repr(getattr(PATH.__dict__[NAME],
                        '__isabstractmethod__', False))

A PATH is a module name (or builtins) and attributes, dotted. An error
answers with its class name and str()."""

import builtins
import importlib
import numbers
import os
import sys

import netscript

DIR = '/tmp/numbers_goldens'
TOWER = ['Number', 'Complex', 'Real', 'Rational', 'Integral']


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

    def do_module(self, name, src):
        with open(os.path.join(DIR, name + '.py'), 'w', encoding='utf-8',
                  newline='') as f:
            f.write(src)
        sys.modules.pop(name, None)
        importlib.invalidate_caches()
        importlib.import_module(name)
        return ''

    def do_issub(self, a, b):
        return repr(issubclass(resolve(a), resolve(b)))

    def do_isinst(self, a, b):
        return repr(isinstance(resolve(a), resolve(b)))

    def do_abstracts(self, path):
        return repr(sorted(resolve(path).__abstractmethods__))

    def do_new(self, path):
        cls = resolve(path)
        cls.__new__(cls)
        return ''

    def do_repr(self, path):
        return repr(resolve(path))

    def do_doc(self, path):
        return repr(resolve(path).__doc__)

    def do_mro(self, path):
        return ' '.join(c.__qualname__ for c in resolve(path).__mro__)

    def do_attrs(self, path):
        return ' '.join(sorted(
            n for n in resolve(path).__dict__
            if n not in ('__module__', '__doc__', '__abstractmethods__',
                         '_abc_impl')))

    def do_abstract(self, path, name):
        return repr(getattr(resolve(path).__dict__[name],
                            '__isabstractmethod__', False))


M = '''import numbers
from numbers import Integral, Real


class MyReal(Real):
    pass


class Done(Real):
    def __float__(self): pass
    def __trunc__(self): pass
    def __floor__(self): pass
    def __ceil__(self): pass
    def __round__(self, ndigits=None): pass
    def __floordiv__(self, other): pass
    def __rfloordiv__(self, other): pass
    def __mod__(self, other): pass
    def __rmod__(self, other): pass
    def __lt__(self, other): pass
    def __le__(self, other): pass
    def __add__(self, other): pass
    def __radd__(self, other): pass
    def __neg__(self): pass
    def __pos__(self): pass
    def __mul__(self, other): pass
    def __rmul__(self, other): pass
    def __truediv__(self, other): pass
    def __rtruediv__(self, other): pass
    def __pow__(self, exponent): pass
    def __rpow__(self, base): pass
    def __abs__(self): pass
    def __eq__(self, other): pass
    __hash__ = None


class Plain:
    pass


class MyInt:
    pass


Integral.register(MyInt)


@numbers.Complex.register
class MyComplex:
    pass


class SubMyInt(MyInt):
    pass


class Both(Plain, numbers.Rational):
    pass


x = 1
f = 2.5
b = True
s = 'x'
n = None
l = [1]
'''

VALUES = ['m.x', 'm.f', 'm.b', 'm.s', 'm.n', 'm.l']
CLASSES = ['builtins.int', 'builtins.bool', 'builtins.float',
           'builtins.complex', 'builtins.str', 'builtins.object',
           'm.MyReal', 'm.Done', 'm.Plain', 'm.MyInt', 'm.SubMyInt',
           'm.MyComplex', 'm.Both'] + ['numbers.' + t for t in TOWER]


def build():
    out = []

    def title(t):
        out.append('= ' + t)

    def step(*parts):
        out.append('|'.join(parts))

    title('the numeric tower')
    for t in TOWER:
        p = 'numbers.' + t
        step('repr', p)
        step('doc', p)
        step('mro', p)
        step('attrs', p)
        step('abstracts', p)
        step('new', p)
        for name in sorted(n for n in vars(numbers).get(t).__dict__
                           if not n.startswith('_abc')
                           and n not in ('__module__', '__doc__',
                                         '__abstractmethods__')):
            step('abstract', p, name)
    step('repr', 'numbers.Number.__hash__')
    title('subclasses and registered classes')
    step('module', 'm', esc(M))
    for c in ['m.MyReal', 'm.Done', 'm.Both']:
        step('abstracts', c)
        step('new', c)
    step('mro', 'm.Both')
    for c in CLASSES:
        for t in TOWER:
            step('issub', c, 'numbers.' + t)
    title('values')
    for v in VALUES:
        for t in TOWER:
            step('isinst', v, 'numbers.' + t)
    return '\n'.join(out) + '\n'


def write_source():
    with open(numbers.__file__, encoding='utf-8') as f:
        src = f.read()
    path = os.path.join(netscript.UNITS, 'Numbers', 'numbers_source.inc')
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write('{ Lib/numbers.py of CPython %s, written by '
                'src/numbers_goldens.py }\n\n' % sys.version.split()[0])
        f.write('const\n  NUMBERS_SOURCE =\n    %s;\n'
                % netscript.quote(src))


if __name__ == '__main__':
    write_source()
    netscript.generate('Numbers', Runner(), build())
