"""Goldens of the object-model half of units/fpc/Copy from CPython 3.12.

    python3.12 -u src/copy_goldens.py [-v]

Writes units/fpc/Copy/copy_source.inc, the definitions of Lib/copy.py of
this CPython (its docstring, class Error, error = Error, __all__ and the
defs: the dispatch tables, which the Copy unit makes, are left out), and
copy_goldens.inc, steps of netscript, "verb|argument|...", with the
answer of real CPython:

    module|NAME|SRC       import the module NAME of source SRC
    new|VAR|PATH          VAR = PATH(), PATH a class
    set|VAR|NAME|LIT      setattr(VAR, NAME, ast.literal_eval(LIT))
    setp|VAR|NAME|PATH    setattr(VAR, NAME, PATH)
    copy|VAR|PATH         VAR = copy.copy(PATH); answers repr(VAR), then
                          repr(VAR is PATH)
    deep|VAR|PATH         the same with copy.deepcopy
    tuple|VAR|PATH|...    VAR = tuple of the PATHs
    get|PATH              repr(PATH)
    same|PATH|PATH        repr(PATH is PATH)
    reduce|PATH|PROTO     repr(PATH.__reduce_ex__(PROTO))
    nargs|FUNC|N          copy.FUNC(*[None] * N)

A PATH is a name of VAR, or a module name (or builtins), and attributes,
dotted; a segment of digits is an index. Addresses in reprs are written
0x?. An error answers with its class name and str()."""

import ast
import builtins
import copy
import importlib
import os
import re
import sys

import netscript

DIR = '/tmp/copy_goldens'
ADDR = re.compile(r' at 0x[0-9a-f]+')


def model_source():
    with open(copy.__file__, encoding='utf-8') as f:
        src = f.read()
    lines = src.splitlines(keepends=True)
    out = []
    tree = ast.parse(src)
    for node in tree.body:
        seg = ''.join(lines[node.lineno - 1:node.end_lineno])
        if isinstance(node, (ast.FunctionDef, ast.ClassDef)):
            if node.decorator_list:
                raise SystemExit('a decorator in copy.py')
            out.append(seg)
        elif isinstance(node, ast.Expr) and node is tree.body[0]:
            out.append(seg)
        elif seg.strip() in ('error = Error   # backward compatibility',) \
                or seg.startswith('__all__'):
            out.append(seg)
    return '\n\n'.join(out)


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
        self.vars = {}

    def error(self, e):
        return clean('%s: %s' % (type(e).__name__, e))

    def resolve(self, path):
        parts = path.split('.')
        if parts[0] in self.vars:
            obj = self.vars[parts[0]]
        elif parts[0] == 'builtins':
            obj = builtins
        else:
            obj = sys.modules[parts[0]]
        for p in parts[1:]:
            obj = obj[int(p)] if p.isdigit() else getattr(obj, p)
        return obj

    def do_module(self, name, src):
        with open(os.path.join(DIR, name + '.py'), 'w', encoding='utf-8',
                  newline='') as f:
            f.write(src)
        sys.modules.pop(name, None)
        importlib.invalidate_caches()
        importlib.import_module(name)
        return ''

    def do_new(self, var, path):
        self.vars[var] = self.resolve(path)()
        return ''

    def do_set(self, var, name, lit):
        setattr(self.vars[var], name, ast.literal_eval(lit))
        return ''

    def do_setp(self, var, name, path):
        setattr(self.vars[var], name, self.resolve(path))
        return ''

    def do_tuple(self, var, *paths):
        self.vars[var] = tuple(self.resolve(p) for p in paths)
        return ''

    def do_lit(self, var, lit):
        self.vars[var] = ast.literal_eval(lit)
        return ''

    def do_copy(self, var, path):
        x = self.resolve(path)
        self.vars[var] = copy.copy(x)
        return clean(repr(self.vars[var])) + '\n' + repr(self.vars[var] is x)

    def do_deep(self, var, path):
        x = self.resolve(path)
        self.vars[var] = copy.deepcopy(x)
        return clean(repr(self.vars[var])) + '\n' + repr(self.vars[var] is x)

    def do_get(self, path):
        return clean(repr(self.resolve(path)))

    def do_same(self, a, b):
        return repr(self.resolve(a) is self.resolve(b))

    def do_reduce(self, path, proto):
        return clean(repr(self.resolve(path).__reduce_ex__(int(proto))))

    def do_nargs(self, func, n):
        getattr(copy, func)(*[None] * int(n))
        return ''


M = '''import functools


class A:
    pass


class B(A):
    pass


class S:
    __slots__ = ('a', 'b')


class SD:
    __slots__ = ('a', '__dict__')


class Sub(S):
    __slots__ = ('__c',)


class K:
    def f(self):
        pass

    @property
    def p(self):
        return 1


def func(x):
    return x


part = functools.partial(func, 1)
'''


# classes with hooks; the test gives them the same methods in Pascal
H = '''class Copies:
    def __copy__(self):
        return self.tag

    def __deepcopy__(self, memo):
        return self.tag


class State:
    def __getstate__(self):
        return ('state', self.x)

    def __setstate__(self, state):
        self.got = state


class Args:
    args = names = ()

    def __new__(cls, *args, **kwargs):
        self = object.__new__(cls)
        if args:
            self.args = args
        if kwargs:
            self.names = tuple(kwargs)
        return self

    def __getnewargs__(self):
        return self.new


class ArgsEx(Args):
    def __getnewargs_ex__(self):
        return self.newex


class Reduces:
    items = ()

    def __reduce_ex__(self, protocol):
        return self.rv

    def append(self, item):
        self.items += (item,)

    def __setitem__(self, key, value):
        self.items += ((key, value),)


class Reduces0:
    def __reduce__(self):
        return self.rv


class NoItems:
    pass
'''


def build_hooks(title, step):
    step('module', 'hk', esc(H))
    title('__copy__ and __deepcopy__')
    step('new', 'hc', 'hk.Copies')
    step('set', 'hc', 'tag', '[1, [2]]')
    step('copy', 'c', 'hc')
    step('deep', 'd', 'hc')
    step('new', 'ho', 'm.A')
    step('setp', 'hc', 'tag', 'ho')
    step('copy', 'c', 'hc')
    step('same', 'c', 'ho')
    step('tuple', 't', 'hc', 'hc')
    step('deep', 'd', 't')
    step('same', 'd.0', 'ho')
    title('__getstate__ and __setstate__')
    step('new', 'hs', 'hk.State')
    step('set', 'hs', 'x', '[1]')
    for verb in ('copy', 'deep'):
        step(verb, 'c', 'hs')
        step('get', 'c.got')
        step('get', 'c.x')
    step('reduce', 'hs', '4')
    step('reduce', 'hs', '1')
    title('__getnewargs__ and __getnewargs_ex__')
    step('new', 'ha', 'hk.Args')
    for lit in ("(1, [2], 'x')", '()', '[1]', 'None', "'ab'"):
        step('set', 'ha', 'new', lit)
        step('reduce', 'ha', '2')
        for verb in ('copy', 'deep'):
            step('lit', 'c', '0')
            step(verb, 'c', 'ha')
            step('get', 'c.args')
            step('get', 'c.names')
    step('new', 'hx', 'hk.ArgsEx')
    step('set', 'hx', 'new', '(7,)')
    for lit in ("((1, 2), {'k': 3, 'l': [4]})", '((1,), {})', '((), {})',
                '[1]', '((1,),)', "([1], {'k': 1})", '((1,), None)',
                '((), {}, 1)', "((1,), 'k')"):
        step('set', 'hx', 'newex', lit)
        step('reduce', 'hx', '4')
        for verb in ('copy', 'deep'):
            step('lit', 'c', '0')
            step(verb, 'c', 'hx')
            step('get', 'c.args')
            step('get', 'c.names')
    title('reductions')
    for cls in ('Reduces', 'Reduces0'):
        step('new', 'hr', 'hk.' + cls)
        for lit in ("'name'", '()', '[]', '5', 'None', '(1,)', '(1, (), 2, '
                    '3, 4, 5)'):
            step('set', 'hr', 'rv', lit)
            step('copy', 'c', 'hr')
            step('deep', 'd', 'hr')
        step('lit', 'none', 'None')
        step('lit', 'empty', '()')
        for args, state, items, pairs in [
                ('()', 'None', 'None', 'None'),
                ('[]', "{'a': [1]}", '[1, [2, 3]]', 'None'),
                ('()', "(None, {'b': 2})", 'None',
                 "[('k', [1]), (2, (3, [4]))]"),
                ('()', "({'c': 1}, {'b': 2})", "(1, 'x')", '()'),
                ('()', 'None', 'None', '[(1,)]'),
                ('()', 'None', 'None', '[(1, 2, 3)]'),
                ('()', 'None', '5', 'None'),
                ('()', 'None', 'None', '[1]'),
                ('(1,)', 'None', 'None', 'None')]:
            step('lit', 'args', args)
            step('lit', 'state', state)
            step('lit', 'items', items)
            step('lit', 'pairs', pairs)
            for target in ('hk.Reduces', 'hk.NoItems'):
                step('tuple', 'rv', target, 'args', 'state', 'items',
                     'pairs')
                step('setp', 'hr', 'rv', 'rv')
                for verb in ('copy', 'deep'):
                    step('lit', 'c', '0')
                    step(verb, 'c', 'hr')
                    step('get', 'c.items')
                    step('get', 'c.a')
                    step('get', 'c.b')
        # an object of the model as an item, once shared and once copied
        step('tuple', 'two', 'ho', 'ho')
        step('tuple', 'rv', 'hk.Reduces', 'empty', 'none', 'two')
        step('setp', 'hr', 'rv', 'rv')
        step('copy', 'c', 'hr')
        step('same', 'c.items.0', 'ho')
        step('deep', 'd', 'hr')
        step('same', 'd.items.0', 'ho')
        step('same', 'd.items.0', 'd.items.1')


def build():
    out = []

    def title(t):
        out.append('= ' + t)

    def step(*parts):
        out.append('|'.join(parts))

    title('atomic values and classes')
    step('module', 'm', esc(M))
    for i, lit in enumerate(['1', '2.5', "'s'", 'None', 'True', "b'b'",
                             '(1, 2)', '()', "(1, ('x', None))", '...']):
        step('lit', 'v%d' % i, lit)
        step('copy', 'c', 'v%d' % i)
        step('deep', 'd', 'v%d' % i)
    for p in ['m.A', 'm.func', 'builtins.len', 'builtins.int', 'm.K.p',
              'builtins.type']:
        step('copy', 'c', p)
        step('deep', 'd', p)
    title('lists, dicts and tuples of values')
    for i, lit in enumerate(['[1, 2]', '[]', "{'a': [1], 'b': 2}", '{}',
                             '([1], 2)', '[(1, 2), [3]]', "{1: 'x'}"]):
        step('lit', 'w%d' % i, lit)
        step('copy', 'c', 'w%d' % i)
        step('deep', 'd', 'w%d' % i)
    title('instances')
    step('new', 'a', 'm.A')
    step('copy', 'c', 'a')
    step('deep', 'd', 'a')
    step('reduce', 'a', '4')
    step('reduce', 'a', '2')
    step('reduce', 'a', '1')
    step('set', 'a', 'x', '1')
    step('set', 'a', 'y', "[1, {'k': (2, 3)}]")
    step('copy', 'c', 'a')
    step('get', 'c.x')
    step('get', 'c.y')
    step('same', 'c.y', 'a.y')
    step('deep', 'd', 'a')
    step('get', 'd.y')
    step('reduce', 'a', '4')
    step('reduce', 'a', '3')
    step('reduce', 'a', '0')
    step('new', 'b', 'm.B')
    step('setp', 'b', 'other', 'a')
    step('setp', 'b', 'cls', 'm.A')
    step('copy', 'c', 'b')
    step('same', 'c.other', 'a')
    step('same', 'c.cls', 'm.A')
    step('deep', 'd', 'b')
    step('same', 'd.other', 'a')
    step('get', 'd.other.x')
    step('get', 'd.other.y')
    step('same', 'd.cls', 'm.A')
    title('cycles and shared objects')
    step('new', 'r', 'm.A')
    step('setp', 'r', 'me', 'r')
    step('deep', 'd', 'r')
    step('same', 'd.me', 'd')
    step('same', 'd.me', 'r')
    step('copy', 'c', 'r')
    step('same', 'c.me', 'r')
    step('new', 'e', 'm.A')
    step('tuple', 't', 'e', 'e', 'a')
    step('copy', 'c', 't')
    step('deep', 'd', 't')
    step('same', 'd.0', 'd.1')
    step('same', 'd.0', 'e')
    step('same', 'd.2', 'a')
    step('tuple', 't2', 'm.A', 'm.func')
    step('deep', 'd', 't2')
    step('new', 'h', 'm.A')
    step('setp', 'h', 'pair', 't')
    step('deep', 'd', 'h')
    step('same', 'd.pair.0', 'd.pair.1')
    step('same', 'd.pair', 't')
    title('slots')
    step('new', 's', 'm.S')
    step('copy', 'c', 's')
    step('reduce', 's', '4')
    step('set', 's', 'a', '1')
    step('reduce', 's', '4')
    step('copy', 'c', 's')
    step('get', 'c.a')
    step('get', 'c.b')
    step('set', 's', 'b', '[2]')
    step('deep', 'd', 's')
    step('get', 'd.a')
    step('get', 'd.b')
    step('reduce', 's', '1')
    step('new', 'sd', 'm.SD')
    step('set', 'sd', 'a', '1')
    step('set', 'sd', 'z', '2')
    step('reduce', 'sd', '4')
    step('copy', 'c', 'sd')
    step('get', 'c.a')
    step('get', 'c.z')
    step('new', 'su', 'm.Sub')
    step('set', 'su', '_Sub__c', '3')
    step('set', 'su', 'a', '4')
    step('reduce', 'su', '2')
    step('deep', 'd', 'su')
    step('get', 'd._Sub__c')
    step('get', 'd.a')
    title('methods and other objects')
    step('new', 'k', 'm.K')
    step('setp', 'k', 'bound', 'k.f')
    step('copy', 'c', 'k.f')
    step('deep', 'd', 'k.f')
    step('same', 'd.__self__', 'k')
    step('same', 'c.__self__', 'k')
    step('deep', 'd', 'k')
    step('same', 'd.bound.__self__', 'd')
    step('copy', 'c', 'm')
    step('deep', 'd', 'm')
    build_hooks(title, step)
    title('arguments')
    for f, ns in [('copy', (0, 2)), ('deepcopy', (0, 4)),
                  ('_reconstruct', (0, 1, 3))]:
        for n in ns:
            step('nargs', f, str(n))
    return '\n'.join(out) + '\n'


def write_source():
    path = os.path.join(netscript.UNITS, 'Copy', 'copy_source.inc')
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write('{ The definitions of Lib/copy.py of CPython %s, written by '
                'src/copy_goldens.py }\n\n' % sys.version.split()[0])
        f.write('const\n  COPY_SOURCE =\n    %s;\n'
                % netscript.quote(model_source()))


if __name__ == '__main__':
    write_source()
    netscript.generate('Copy', Runner(), build())
