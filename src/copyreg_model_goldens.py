"""Goldens of the object-model half of units/fpc/CopyReg from CPython 3.12.

    python3.12 -u src/copyreg_model_goldens.py [-v]

Writes units/fpc/CopyReg/copyreg_source.inc, Lib/copyreg.py of this
CPython without the statements the object model of units/fpc/PyObjects
cannot run (the two pickle() registrations, which the CopyReg unit makes
itself, _HEAPTYPE and _new_type), and copyreg_model_goldens.inc, steps of
netscript, "verb|argument|...", with the answer of real CPython:

    module|NAME|SRC       import the module NAME of source SRC
    slotnames|PATH        repr(copyreg._slotnames(PATH)), then
                          repr(PATH.__dict__.get('__slotnames__'))
    new|VAR|PATH          VAR = copyreg.__newobj__(PATH); answers
                          repr(type(VAR))
    newex|VAR|PATH        VAR = copyreg.__newobj_ex__(PATH, (), {})
    recon|VAR|PATH|BASE   VAR = copyreg._reconstructor(PATH, BASE, None)
    set|VAR|NAME|LIT      setattr(VAR, NAME, ast.literal_eval(LIT))
    reduce|VAR|PROTO      repr(copyreg._reduce_ex(VAR, PROTO))
    reducev|LIT|PROTO     repr(copyreg._reduce_ex(literal, PROTO))
    getstate|VAR          repr(VAR.__getstate__())
    dispatch|PATH         repr(copyreg.dispatch_table.get(PATH))
    pickle|PATH|FUNC      copyreg.pickle(PATH, FUNC)
    constructor|PATH      copyreg.constructor(PATH)
    newa|VAR|PATH|LIT     VAR = copyreg.__newobj__(PATH, *literal)
    newexa|VAR|PATH|LIT|K VAR = copyreg.__newobj_ex__(PATH, literal, {K: 1})
                          (K empty: {})
    nargs|FUNC|N          copyreg.FUNC(*[None] * N)

A PATH is a module name (or builtins) and attributes, dotted. Addresses
in reprs are written 0x?. An error answers with its class name and
str()."""

import ast
import builtins
import copyreg
import importlib
import os
import re
import sys

import netscript

DIR = '/tmp/copyreg_goldens'
ADDR = re.compile(r' at 0x[0-9a-f]+')
SKIP = ('pickle(complex, pickle_complex, complex)',
        'pickle(type(int | str), pickle_union)',
        '_HEAPTYPE = 1<<9', '_new_type = type(int.__new__)')


def model_source():
    with open(copyreg.__file__, encoding='utf-8') as f:
        src = f.read()
    lines = src.splitlines(keepends=True)
    out = []
    for node in ast.parse(src).body:
        seg = ''.join(lines[node.lineno - 1:node.end_lineno])
        if isinstance(node, (ast.FunctionDef, ast.ClassDef)) and \
                node.decorator_list:
            raise SystemExit('a decorator in copyreg.py')
        if seg.strip() in SKIP:
            continue
        out.append(seg)
    return '\n\n'.join(out)


def clean(s):
    return ADDR.sub(' at 0x?', s)


def esc(s):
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
        self.vars = {}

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

    def do_slotnames(self, path):
        cls = resolve(path)
        r = repr(copyreg._slotnames(cls))
        return r + '\n' + repr(cls.__dict__.get('__slotnames__'))

    def do_new(self, var, path):
        self.vars[var] = copyreg.__newobj__(resolve(path))
        return clean(repr(type(self.vars[var])))

    def do_newex(self, var, path):
        self.vars[var] = copyreg.__newobj_ex__(resolve(path), (), {})
        return clean(repr(type(self.vars[var])))

    def do_recon(self, var, path, base):
        self.vars[var] = copyreg._reconstructor(resolve(path), resolve(base),
                                                None)
        return clean(repr(type(self.vars[var])))

    def do_set(self, var, name, lit):
        setattr(self.vars[var], name, ast.literal_eval(lit))
        return ''

    def do_reduce(self, var, proto):
        return clean(repr(copyreg._reduce_ex(self.vars[var], int(proto))))

    def do_reducev(self, lit, proto):
        return clean(repr(copyreg._reduce_ex(ast.literal_eval(lit),
                                             int(proto))))

    def do_getstate(self, var):
        return clean(repr(self.vars[var].__getstate__()))

    def do_dispatch(self, path):
        return clean(repr(copyreg.dispatch_table.get(resolve(path))))

    def do_pickle(self, path, func):
        copyreg.pickle(resolve(path), resolve(func))
        return ''

    def do_newa(self, var, path, lit):
        self.vars[var] = copyreg.__newobj__(resolve(path),
                                            *ast.literal_eval(lit))
        return clean(repr(type(self.vars[var])))

    def do_newexa(self, var, path, lit, k):
        self.vars[var] = copyreg.__newobj_ex__(
            resolve(path), ast.literal_eval(lit), {k: 1} if k else {})
        return clean(repr(type(self.vars[var])))

    def do_nargs(self, func, n):
        getattr(copyreg, func)(*[None] * int(n))
        return ''

    def do_constructor(self, path):
        copyreg.constructor(resolve(path))
        return ''


M = '''import abc


class Plain:
    pass


class One:
    __slots__ = 'a'


class Two:
    __slots__ = ('a', 'b', '__dict__', '__weakref__')


class Sub(Two):
    __slots__ = ['c']


class Mangled:
    __slots__ = ('__x', '__y__', '_z')


class _Under:
    __slots__ = ('__p',)


class ___:
    __slots__ = ('__q',)


class Empty:
    __slots__ = ()


class EmptySub(Empty):
    pass


class FromPlain(Plain):
    pass


class Abstract(abc.ABC):
    @abc.abstractmethod
    def f(self):
        pass


class Concrete(Abstract):
    def f(self):
        pass


class Init:
    def __init__(self, *args, **kwargs):
        pass


def reducer(obj):
    return Plain, ()


x = 1
s = 'text'
'''


def build():
    out = []

    def title(t):
        out.append('= ' + t)

    def step(*parts):
        out.append('|'.join(parts))

    title('_slotnames')
    step('module', 'm', esc(M))
    for c in ['Plain', 'One', 'Two', 'Sub', 'Mangled', '_Under', '___',
              'Empty', 'EmptySub', 'FromPlain', 'Concrete']:
        step('slotnames', 'm.' + c)
    step('slotnames', 'm.Sub')
    step('slotnames', 'builtins.int')
    step('slotnames', 'builtins.object')
    title('__newobj__, __newobj_ex__ and _reconstructor')
    for i, c in enumerate(['Plain', 'One', 'Concrete', 'Abstract',
                           'FromPlain']):
        step('new', 'n%d' % i, 'm.' + c)
        step('newex', 'e%d' % i, 'm.' + c)
        step('recon', 'r%d' % i, 'm.' + c, 'builtins.object')
    step('new', 'bad', 'm.x')
    step('newex', 'bad', 'm.x')
    step('new', 'bad', 'm.s')
    step('recon', 'bad', 'm.x', 'builtins.object')
    step('recon', 'bad', 'builtins.int', 'builtins.object')
    step('recon', 'bad', 'builtins.object', 'builtins.object')
    for c in ['Plain', 'Init', 'Concrete']:
        step('newa', 'a', 'm.' + c, '(1,)')
        step('newa', 'a', 'm.' + c, '()')
        step('newexa', 'a', 'm.' + c, '()', 'k')
        step('newexa', 'a', 'm.' + c, '(1, 2)', '')
        step('newexa', 'a', 'm.' + c, '()', '')
    title('_reduce_ex and object.__getstate__')
    step('new', 'p', 'm.Plain')
    for proto in '01':
        step('reduce', 'p', proto)
    step('getstate', 'p')
    step('set', 'p', 'a', '1')
    step('set', 'p', 'b', "['x', (2, 3.5)]")
    step('set', 'p', 'c', "{'k': None}")
    for proto in '01':
        step('reduce', 'p', proto)
    step('getstate', 'p')
    step('new', 'q', 'm.FromPlain')
    step('set', 'q', 'z', "'zed'")
    step('reduce', 'q', '0')
    step('new', 's', 'm.Two')
    step('set', 's', 'a', '1')
    step('reduce', 's', '0')
    step('new', 'o', 'm.One')
    step('reduce', 'o', '1')
    step('getstate', 'o')
    step('set', 'o', 'a', '5')
    step('getstate', 'o')
    step('new', 'em', 'm.Empty')
    step('reduce', 'em', '0')
    step('getstate', 'em')
    step('new', 'es', 'm.EmptySub')
    step('reduce', 'es', '0')
    step('set', 'es', 'w', '7')
    step('reduce', 'es', '1')
    step('new', 'c', 'm.Concrete')
    step('set', 'c', 'v', '1')
    step('reduce', 'c', '1')
    step('reduce', 'p', '2')
    for lit in ['1', "'s'", '[1]', 'None', '(1, 2)', '2.5']:
        step('reducev', lit, '0')
    title('dispatch_table, pickle and constructor')
    for p in ['builtins.complex', 'builtins.int', 'm.Plain']:
        step('dispatch', p)
    step('pickle', 'm.Plain', 'm.reducer')
    step('dispatch', 'm.Plain')
    step('pickle', 'm.One', 'm.x')
    step('dispatch', 'm.One')
    for p in ['m.reducer', 'm.Plain', 'm.x', 'builtins.len']:
        step('constructor', p)
    title('arguments')
    for f, ns in [('pickle', (0, 1, 2, 4)), ('constructor', (0, 2)),
                  ('_reconstructor', (0, 2, 4)), ('_reduce_ex', (0, 1, 3)),
                  ('__newobj__', (0,)), ('__newobj_ex__', (0, 1, 4)),
                  ('_slotnames', (0, 2))]:
        for n in ns:
            step('nargs', f, str(n))
    return '\n'.join(out) + '\n'


def write_source():
    path = os.path.join(netscript.UNITS, 'CopyReg', 'copyreg_source.inc')
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write('{ Lib/copyreg.py of CPython %s but the statements the object '
                'model cannot run,\n  written by '
                'src/copyreg_model_goldens.py }\n\n' % sys.version.split()[0])
        f.write('const\n  COPYREG_SOURCE =\n    %s;\n'
                % netscript.quote(model_source()))


def generate():
    """netscript.generate, into copyreg_model_goldens.inc"""
    import contextlib
    import io
    text = build()
    real = os.path.join(netscript.UNITS, 'CopyReg', 'copyreg_goldens.inc')
    keep = open(real, encoding='utf-8').read()
    try:
        netscript.generate('CopyReg', Runner(), text)
        made = open(real, encoding='utf-8').read()
    finally:
        with open(real, 'w', encoding='utf-8', newline='\n') as f:
            f.write(keep)
    with open(os.path.join(netscript.UNITS, 'CopyReg',
                           'copyreg_model_goldens.inc'), 'w',
              encoding='utf-8', newline='\n') as f:
        f.write(made)


if __name__ == '__main__':
    write_source()
    generate()
