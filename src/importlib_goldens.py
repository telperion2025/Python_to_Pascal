"""Generate units/fpc/Importlib/importlib_goldens.inc from real CPython 3.12.

    python3.12 src/importlib_goldens.py

netscript.py explains the steps. They work on a tree of files in a temporary
directory, <T>, and on loaders and specs with names.
units/fpc/Importlib/test_Importlib.pas has the same, and an interpreter for
the few statements that the modules here consist of."""

import _frozen_importlib as _bootstrap
import _frozen_importlib_external as _external
import _imp
import builtins
import importlib
import importlib.abc
import importlib.metadata
import importlib.util
import marshal
import os
import re
import shutil
import sys
import tempfile
import tokenize        # decode_source imports it
import types
import warnings

import netscript

TEMP = os.path.realpath(tempfile.mkdtemp())
META = [_bootstrap.BuiltinImporter, _bootstrap.FrozenImporter,
        _external.PathFinder]
# extension modules with the name of one system, and no code of a machine
_external.EXTENSION_SUFFIXES[:] = ['.so']
_imp.extension_suffixes = lambda: ['.so']
_imp.create_dynamic = lambda spec: types.ModuleType(spec.name)
_imp.exec_dynamic = lambda module: setattr(module, 'E', 1)
DETAILS = _external._get_supported_file_loaders()


class ExecLoader(importlib.abc.Loader):
    def exec_module(self, module):
        module.X = 'custom'


class BoomLoader(importlib.abc.Loader):
    def exec_module(self, module):
        raise ValueError('boom')


class NoneLoader(importlib.abc.Loader):
    pass


class SwapLoader(importlib.abc.Loader):
    def exec_module(self, module):
        other = types.ModuleType('swapped')
        other.X = 'other'
        sys.modules[module.__name__] = other


class LossLoader(importlib.abc.Loader):
    def exec_module(self, module):
        del sys.modules[module.__name__]


class BareLoader:
    def exec_module(self, module):
        module.X = 'bare'


class OldLoader:
    def load_module(self, name):
        module = sys.modules.setdefault(name, types.ModuleType(name))
        module.Y = 'old'
        return module


class OldBoomLoader:
    def load_module(self, name):
        sys.modules.setdefault(name, types.ModuleType(name))
        raise ValueError('old boom')


class MemoryLoader(importlib.abc.SourceLoader):
    files = {}

    def get_filename(self, name):
        for path in ('mem/%s.py', 'mem/%s/__init__.py'):
            path %= name.replace('.', '/')
            if path in self.files:
                return path
        raise ImportError('not in memory', name=name)

    def get_data(self, path):
        try:
            return self.files[path].encode()
        except KeyError:
            raise OSError('no data') from None


class SizelessLoader(MemoryLoader):
    def path_mtime(self, path):
        return 1000

    def get_data(self, path):
        if path.endswith('.pyc'):
            return importlib.util.MAGIC_NUMBER + bytes(20)
        return super().get_data(path)


CUSTOM = {c.__name__: c for c in (
    ExecLoader, BoomLoader, NoneLoader, SwapLoader, LossLoader, BareLoader,
    OldLoader, OldBoomLoader, MemoryLoader, SizelessLoader)}
FILE = {'source': _external.SourceFileLoader,
        'sourceless': _external.SourcelessFileLoader,
        'ext': _external.ExtensionFileLoader}


class CustomFinder:
    """gives the module NAME a loader; 'nothing' for a spec without"""
    def __init__(self, name, loader):
        self.name = name
        self.loader = loader

    def find_spec(self, name, path=None, target=None):
        if name != self.name:
            return None
        if self.loader is None:
            return _bootstrap.ModuleSpec(name, None)
        return importlib.util.spec_from_loader(name, self.loader)


class EntryFinder:
    def __init__(self, path):
        self.path = path

    def find_spec(self, name, target=None):
        if self.path == 'mem:bad':
            return _bootstrap.ModuleSpec(name, None)
        loader = MemoryLoader()
        try:
            loader.get_filename(name)
        except ImportError:
            return None
        return importlib.util.spec_from_loader(name, loader)

    def invalidate_caches(self):
        print('invalidate', self.path)

    def __repr__(self):
        return 'EntryFinder(%r)' % self.path


def memory_hook(path):
    if not path.startswith('mem'):
        raise ImportError('not in memory')
    return EntryFinder(path)


def show(v):
    if isinstance(v, bool):
        v = int(v)
    return repr(v)


def attrs(mod):
    out = []
    for name, v in vars(mod).items():
        if name != '__builtins__' and \
                (name[:2] == '__' or
                 not isinstance(v, (type, types.FunctionType))):
            out.append('%s=%s' % (name, show(v)))
    return '\n'.join(out)


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__('')
        self.baseline = [n for n in sys.modules if n not in ('errno', 'gc')]
        self.close()

    def close(self):
        shutil.rmtree(TEMP, ignore_errors=True)
        os.makedirs(os.path.join(TEMP, 'cwd'))
        os.chdir(os.path.join(TEMP, 'cwd'))
        self.vars = {'none': None, 'builtin': _bootstrap.BuiltinImporter,
                     'frozen': _bootstrap.FrozenImporter}
        for name in list(sys.modules):
            if name not in self.baseline:
                del sys.modules[name]
        sys.path[:] = []
        sys.meta_path[:] = META
        sys.path_hooks[:] = [_external.FileFinder.path_hook(*DETAILS)]
        sys.path_importer_cache.clear()
        sys.dont_write_bytecode = True
        sys.pycache_prefix = None
        sys.implementation.cache_tag = 'cpython-312'
        sys._stdlib_dir = None
        sys.flags = types.SimpleNamespace(optimize=0, verbose=0,
                                          ignore_environment=0)
        _imp.check_hash_based_pycs = 'default'
        MemoryLoader.files.clear()

    def run(self, line):
        warnings.simplefilter('always')
        warnings.showwarning = lambda m, c, *a, **k: print(
            'warning %s: %s' % (c.__name__, m))
        res = super().run(line.replace('<T>', TEMP))
        # the message of the last releases of 3.12
        res = re.sub(r'(the load_module.. method .*)Python 3.12;',
                     r'\1Python 3.15;', res)
        return re.sub(r'0x[0-9a-f]+', '0x', res).replace(TEMP, '<T>')

    def error(self, e):
        res = super().error(e)
        if isinstance(e, ImportError):
            res += ' [%s, %s]' % (e.name, e.path or None)
        return res

    # ---- files and the state of sys

    def do_file(self, path, text='', encoding='utf-8'):
        path = os.path.join(TEMP, path)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, 'wb') as f:
            f.write(text.encode(encoding, 'surrogateescape'))
        return ''

    def do_pyc(self, path, text, flags, a='0', b='0', tail=''):
        """flags 0: time and size; 1, 3: the hash of a; others as they are.
        tail: what stands for the code object"""
        path = os.path.join(TEMP, path)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        data = importlib.util.MAGIC_NUMBER + \
            int(flags).to_bytes(4, 'little')
        if flags in '13':
            data += importlib.util.source_hash(a.encode())
        else:
            data += int(a).to_bytes(4, 'little')
            data += int(b).to_bytes(4, 'little')
        data += tail.encode('latin-1') or \
            marshal.dumps(compile(text, path, 'exec'))
        with open(path, 'wb') as f:
            f.write(data)
        return ''

    def do_pycinfo(self, path):
        with open(os.path.join(TEMP, path), 'rb') as f:
            data = f.read(16)
        return data[4:].hex()

    def do_mtime(self, path, secs):
        os.utime(os.path.join(TEMP, path), (int(secs), int(secs)))
        return ''

    def do_rm(self, path):
        path = os.path.join(TEMP, path)
        if os.path.isdir(path):
            shutil.rmtree(path)
        else:
            os.remove(path)
        return ''

    def do_dir(self, path):
        os.makedirs(os.path.join(TEMP, path))
        return ''

    def do_tree(self, path=''):
        out = []
        for top, dirs, files in os.walk(os.path.join(TEMP, path)):
            out += [os.path.relpath(os.path.join(top, f), TEMP)
                    for f in files]
        return '\n'.join(sorted(out))

    def do_memory(self, path, text):
        MemoryLoader.files[path] = text
        return ''

    def do_path(self, *paths):
        sys.path[:] = paths
        return ''

    def do_modules(self):
        return ' '.join(n if m is not None else n + '=None'
                        for n, m in sys.modules.items()
                        if n not in self.baseline)

    def do_setmod(self, name, other='none'):
        sys.modules[name] = self.vars.get(other) or sys.modules.get(other)
        return ''

    def do_delmod(self, name):
        del sys.modules[name]
        return ''

    def do_flag(self, name, value):
        if name == 'dwb':
            sys.dont_write_bytecode = value == '1'
        elif name == 'prefix':
            sys.pycache_prefix = value or None
        elif name == 'tag':
            sys.implementation.cache_tag = value or None
        elif name == 'stdlib':
            sys._stdlib_dir = value or None
        elif name == 'check':
            _imp.check_hash_based_pycs = value
        elif name == 'nofinders':
            sys.meta_path[:] = []
        elif name == 'nohooks':
            sys.path_hooks[:] = []
        elif name == 'memhook':
            sys.path_hooks.insert(0, memory_hook)
        elif name == 'lazyhook':
            sys.path_hooks[:] = [_external.FileFinder.path_hook(
                (importlib.util.LazyLoader.factory(
                    _external.SourceFileLoader), ['.py']))]
        else:
            setattr(sys.flags, name, int(value))
        return ''

    def do_cache(self):
        return '\n'.join('%r: %r' % i
                         for i in sys.path_importer_cache.items())

    def do_invalidate(self):
        importlib.invalidate_caches()
        return ''

    # ---- importlib

    def do_import(self, name='', fromlist='', package='', level='0'):
        glob = None
        if package == '-':
            glob = {}
        elif package:
            glob = vars(sys.modules[package])
        mod = importlib.__import__(name, glob, None,
                                   fromlist.split(',') if fromlist else (),
                                   int(level))
        return mod.__name__

    def do_module(self, name='', package=None):
        return importlib.import_module(name, package).__name__

    def do_modulevar(self, var, name):
        """does not look at the module"""
        self.vars[var] = importlib.import_module(name)
        return ''

    def do_code(self, name, text):
        """runs statements in a module"""
        exec(compile(text, 'code', 'exec'), vars(sys.modules[name]))
        return ''

    def do_newmod(self, name):
        sys.modules[name] = types.ModuleType(name)
        return ''

    def do_reload(self, name):
        return show(importlib.reload(self.vars.get(name) or
                                     sys.modules[name]))

    def do_attrs(self, name):
        return attrs(self.vars.get(name) or sys.modules[name])

    def do_get(self, name, attr):
        return show(getattr(self.vars.get(name) or sys.modules[name], attr))

    def do_set(self, name, attr, value):
        setattr(self.vars.get(name) or sys.modules[name], attr,
                None if value == 'None' else value)
        return ''

    def do_del(self, name, attr):
        delattr(self.vars.get(name) or sys.modules[name], attr)
        return ''

    def do_repr(self, name):
        return repr(self.vars.get(name) or sys.modules[name])

    def do_find(self, name, package=None):
        spec = importlib.util.find_spec(name, package)
        self.vars['spec'] = spec
        return self.do_spec('spec') if spec else 'None'

    def do_spec(self, name):
        s = self.vars[name]
        return '%r\ncached=%r parent=%r has_location=%s' % (
            s, s.cached, s.parent, int(s.has_location))

    def do_specof(self, name):
        self.vars['spec'] = sys.modules[name].__spec__
        return self.do_spec('spec')

    def do_fromfile(self, var, name, location, loader='none', locs='-'):
        args = {}
        if locs != '-':
            args['submodule_search_locations'] = \
                None if locs == 'none' else locs.split()
        self.vars[var] = importlib.util.spec_from_file_location(
            name, location, loader=self.vars[loader], **args)
        return self.do_spec(var) if self.vars[var] else 'None'

    def do_fromfileloader(self, var, name, loader):
        self.vars[var] = importlib.util.spec_from_file_location(
            name, loader=self.vars[loader])
        return self.do_spec(var)

    def do_fromloader(self, var, name, loader, origin=None, ispkg=None):
        args = {}
        if ispkg:
            args['is_package'] = ispkg == '1'
        self.vars[var] = importlib.util.spec_from_loader(
            name, self.vars[loader], origin=origin or None, **args)
        return self.do_spec(var)

    def do_frommod(self, var, spec):
        self.vars[var] = importlib.util.module_from_spec(self.vars[spec])
        return repr(self.vars[var])

    def do_load(self, spec):
        return repr(_bootstrap._load(self.vars[spec]))

    def do_fixup(self, name, path, cpath=''):
        mod = types.ModuleType(name)
        del mod.__spec__, mod.__loader__
        _external._fix_up_module(vars(mod), name, path, cpath or None)
        return attrs(mod)

    def do_eq(self, a, b):
        return str(int(self.vars[a] == self.vars[b]))

    def do_loader(self, var, kind, name='', path=''):
        if kind in FILE:
            self.vars[var] = FILE[kind](name, path)
        elif kind == 'of':
            self.vars[var] = sys.modules[name].__loader__
        elif kind == 'lazy':
            self.vars[var] = importlib.util.LazyLoader(self.vars[name])
        else:
            self.vars[var] = CUSTOM[kind]()
        return repr(self.vars[var])

    def do_call(self, var, method, arg='', arg2=''):
        ldr = self.vars[var]
        if method == 'has':
            return ' '.join(n for n in (
                'create_module', 'exec_module', 'load_module', 'is_package',
                'get_filename', 'get_code', 'get_source', 'get_data')
                if hasattr(ldr, n))
        if method == 'get_code':
            code = ldr.get_code(arg)
            return code and code.co_filename
        if method == 'get_data':
            return ldr.get_data(arg)
        if method == 'set_data':
            ldr.set_data(arg, arg2.encode())
            return ''
        if method == 'size':
            return ldr.path_stats(arg)['size']
        if method == 'exec_module':
            ldr.exec_module(self.vars.get(arg) or sys.modules[arg])
            return ''
        if method == 'load_module':
            return repr(ldr.load_module(arg))
        if method == 'is_package':
            return str(int(ldr.is_package(arg)))
        return getattr(ldr, method)(arg)

    def do_finder(self, name, loader):
        sys.meta_path.insert(0, CustomFinder(name, self.vars[loader]))
        return ''

    def do_resolve(self, name, package=''):
        return importlib.util.resolve_name(name, package)

    def do_cfs(self, path, optimization=None):
        if optimization is None:
            return importlib.util.cache_from_source(path)
        return importlib.util.cache_from_source(
            path, optimization=optimization)

    def do_cfsdebug(self, path, debug):
        return importlib.util.cache_from_source(path, debug == '1')

    def do_sfc(self, path):
        return importlib.util.source_from_cache(path)

    def do_decode(self, text=''):
        return importlib.util.decode_source(
            text.encode('utf-8', 'surrogateescape'))

    def do_hash(self, text=''):
        return importlib.util.source_hash(text.encode()).hex()


SCRIPT = r'''
= Modules and packages
file|a.py|X = 'a'
file|p/__init__.py|X = 'p'
file|p/m.py|X = 'm'
file|p/q/__init__.py|
file|p/q/n.py|from . import o\nfrom .. import m\nfrom ..m import X as Y
file|p/q/o.py|Z = 1
path|<T>
import|a
attrs|a
repr|a
specof|a
import|p.m
attrs|p
attrs|p.m
specof|p
specof|p.m
modules
import|p.q.n
import|p.q.n|n
modules
attrs|p.q.n
attrs|p.q
import|p.q|n,o
import|p.q|nothing
import|p.q|nothing,*
cache
module|p.q.o
module|.o|p.q
module|..m|p.q
module|...|p.q
module|....x|p.q
module|.x
module|
module|p.zip
module|a.b
module|a.b.c
module|zip.b
module|p..m
module|.
end
= The import statement
file|p/__init__.py|from . import a\nfrom .b import *\nL = ['x', 'y']
file|p/a.py|X = 'a'
file|p/b.py|__all__ = ['V']\nV = 1\nW = 2
file|p/c.py|import p.a as A, p.b\nfrom p import a as B\nT = p.b.W
file|p/d.py|from .b import W as w, V\nfrom .a import *
path|<T>
newmod|main
code|main|import p.d, p.c as c
attrs|main
attrs|p
attrs|p.c
attrs|p.d
modules
code|main|from p import *\nprint(L)\nprint(c.T)\ndel L
attrs|main
file|r/__init__.py|__all__ = ['s', 'sub']\ns = 1
file|r/sub.py|
file|t/__init__.py|__all__ = ['s', 'gone']\ns = 1
code|main|from r import *
code|main|from t import *
attrs|main
code|main|import p.a, nope, p.b
code|main|from p import nope
code|main|from p.a import nope
code|main|from p.a import X, nope
code|main|import p.nope
code|main|import p.a.nope
code|main|from p.nope import x
code|main|from .p import a
code|main|from . import a
end
= Import and its levels
file|p/__init__.py
file|p/m.py|X = 1
file|p/s/__init__.py
file|p/s/n.py
path|<T>
import|p.s.n
import|n||p.s|1
import|s.n||p|1
import|s.n|n|p|1
import||n|p.s|1
import|||p.s|1
import|m||p.s.n|2
import||m|p.s.n|2
import|m||p.s.n|3
import|m||p.s.n|-1
import|
import|m||-|1
newmod|x
import|m||x|1
set|x|__package__|p
import|m||x|1
del|x|__package__
del|x|__spec__
import|m||x|1
set|x|__name__|p.x
import|m||x|1
set|x|__path__|None
import|m||x|1
set|x|__name__|p
import|m||x|1
del|x|__name__
import|m||x|1
set|p|__package__|other
import|m||p|1
set|p|__package__|None
import|m||p|1
set|p|__package__|
import|m||p|1
modules
end
= Circular imports
file|a.py|import b\nX = 'a'\nprint(b.Y)
file|b.py|import a\nY = 'b'\nprint(a.X)
file|c.py|from d import Y\nX = 'c'
file|d.py|from c import X\nY = 'd'
file|p/__init__.py|from . import e\nX = 1
file|p/e.py|import p.f as g\nprint(p.f)
file|p/f.py|import p\nprint(p.X)
file|p2/__init__.py|import p2.e
file|p2/e.py|import p2\nprint(p2.e)
file|s/__init__.py|from .g import Z
file|s/g.py|from . import h\nZ = 1
file|s/h.py|from . import g\nfrom .g import Z
file|n/g.py|import n.h
file|n/h.py|import n.g\nprint(n.g)
path|<T>
import|a
modules
import|c
modules
import|p
modules
import|p2
modules
import|s
modules
import|n.g
modules
end
= Failing modules
file|boom.py|X = 1\nraise ValueError('boom')
file|p/__init__.py|import p.boom
file|p/boom.py|raise KeyError('k')
file|q/__init__.py
file|q/boom.py|raise ImportError('own')
file|q/ok.py|try: import q.boom\nexcept ImportError as e: print(e)\nX = 1
file|q/dep.py|import q.missing
file|lost.py|import sys\ndel sys.modules['lost']
file|lost2.py|import sys\nsys.modules['lost2'] = None
path|<T>
import|boom
import|p
import|q.boom
import|q|boom
import|q|dep
import|q.ok
get|q|boom
get|q|ok
get|q.ok|X
import|lost
import|lost2
import|lost2.x
setmod|halted
import|halted
module|halted
find|halted
import|halted.sub
setmod|q.none
import|q.none
import|q|none
modules
end
= Failing sources
file|latin.py|# coding: latin-1\nX = 'é'|latin-1
file|noenc.py|X = 'é'|latin-1
file|unknown.py|# coding: nope\nX = 1
path|<T>
loader|n|source|noenc|<T>/noenc.py
loader|u|source|unknown|<T>/unknown.py
loader|l|source|latin|<T>/latin.py
call|l|get_source|latin
call|n|get_source|noenc
call|u|get_source|unknown
decode|X = 1\r\nY = 2\rZ = 3\n
decode|\xef\xbb\xbfX = 'ü'\r\n
decode|#!x\n# -*- coding: iso-8859-15 -*-\n'\xc2\xa4'
decode|
hash|
hash|a
hash|1234567
hash|12345678
hash|123456789 äöü and a text that is a bit longer
end
= Namespace packages
file|one/ns/a.py|X = 'one'
file|two/ns/b.py|X = 'two'
file|three/ns/c.py|X = 'three'
file|two/ns/sub/d.py|X = 'd'
file|three/ns/sub/e.py|X = 'e'
dir|two/empty
path|<T>/one|<T>/two
import|ns.a
import|ns.b
attrs|ns
repr|ns
specof|ns
import|ns.c
path|<T>/one|<T>/two|<T>/three
import|ns.c
attrs|ns
import|ns.sub.e
import|ns.sub.d
attrs|ns.sub
code|ns|import ns.sub.nope
import|empty
find|empty
find|empty.x
import|nothing
loader|l|of|ns
call|l|has
call|l|is_package|x
call|l|get_source|x
call|l|get_code|x
call|l|get_filename|x
flag|verbose|1
call|l|load_module|ns
flag|verbose|0
file|four/ns/f.py
path|<T>/four
import|ns|f
import|ns.a
get|ns|__path__
path|<T>/one
delmod|ns
import|ns.b
modules
reload|ns
attrs|ns
delmod|ns
get|ns.sub|__path__
import|ns.sub.x
end
= A module before a namespace
file|one/x/m.py
file|two/x.py|X = 'module'
file|two/y/m.py
file|three/y/__init__.py|X = 'package'
file|one/z/__init__.py|X = 'package'
file|one/z.py|X = 'module'
file|one/w/m.py
file|one/w.py|X = 'module'
path|<T>/one|<T>/two|<T>/three
import|x
repr|x
import|y
repr|y
import|z
repr|z
import|w
repr|w
modules
end
= The cache of a directory
file|d/a.py
mtime|d|1000000000
path|<T>/d
import|a
file|d/b.py
mtime|d|1000000000
import|b
find|b
invalidate
find|b
import|b
file|d/c.py
mtime|d|1000000001
import|c
rm|d/c.py
mtime|d|1000000001
delmod|c
import|c
rm|d
import|d
invalidate
import|a
delmod|a
import|a
path|<T>/missing|rel||.
import|z
cache
dir|missing
import|z
cache
file|missing/z.py|X = 1
import|z
invalidate
cache
import|z
file|cwd/rel/r.py|X = 1
import|r
repr|r
file|cwd/h.py|X = 1
invalidate
import|h
repr|h
cache
end
= Files as path entries
file|f.txt|text
file|a.py
path|<T>/f.txt|<T>
import|a
cache
flag|nohooks|1
path|<T>/other
import|b
cache
flag|nofinders|1
import|b
import|a
find|b
end
= Suffixes
file|a.py|X = 'source'
pyc|a.pyc|X = 'bytecode'|0
pyc|b.pyc|X = 'bytecode'|0
file|p/__init__.txt|
pyc|p/__init__.pyc|X = 'package'|0
file|c.so|
file|c.pyd|
file|c.txt
path|<T>
import|a
repr|a
import|b
attrs|b
specof|b
import|p
attrs|p
import|c.txt
attrs|c
repr|c
loader|l|of|c
call|l|is_package|c
file|x/__init__.so|
import|x
attrs|x
loader|l|of|b
call|l|has
call|l|get_source|b
call|l|get_code|b
call|l|get_filename|c
call|l|is_package|b
call|l|get_data|<T>/a.py
call|l|get_data|<T>/no.py
end
= Bytecode files
flag|dwb|0
file|a.py|X = 'first'
mtime|a.py|1000000000
path|<T>
import|a
tree
pycinfo|__pycache__/a.cpython-312.pyc
file|a.py|X = 'other'
mtime|a.py|1000000000
delmod|a
import|a
get|a|X
mtime|a.py|1000000002
reload|a
get|a|X
pycinfo|__pycache__/a.cpython-312.pyc
file|a.py|X = 'longer'
mtime|a.py|1000000002
reload|a
get|a|X
flag|dwb|1
file|b.py|X = 'b'
invalidate
import|b
tree
flag|dwb|0
flag|optimize|1
reload|b
flag|optimize|2
reload|b
tree
flag|tag|
reload|b
get|b|__cached__
del|b|__cached__
reload|b
get|b|__cached__
tree
flag|tag|other
reload|b
get|b|__cached__
flag|prefix|<T>/pfx
reload|b
specof|b
tree
file|p/__init__.py
invalidate
import|p
tree
end
= Bytecode with a hash
flag|dwb|0
file|a.py|X = 'source'
pyc|__pycache__/a.cpython-312.pyc|X = 'checked'|3|X = 'source'
path|<T>
import|a
get|a|X
file|a.py|X = 'changed'
reload|a
get|a|X
pycinfo|__pycache__/a.cpython-312.pyc
pyc|__pycache__/a.cpython-312.pyc|X = 'unchecked'|1|other
reload|a
get|a|X
flag|check|always
reload|a
get|a|X
pycinfo|__pycache__/a.cpython-312.pyc
pyc|__pycache__/a.cpython-312.pyc|X = 'never'|3|other
flag|check|never
reload|a
get|a|X
end
= Bad bytecode
file|a.py|X = 'source'
mtime|a.py|1000000000
path|<T>
flag|verbose|1
pyc|__pycache__/a.cpython-312.pyc|X = 'good'|0|1000000000|12
import|a
get|a|X
pyc|__pycache__/a.cpython-312.pyc|X = 'size'|0|1000000000|13
reload|a
get|a|X
pyc|__pycache__/a.cpython-312.pyc|X = 'time'|0|1000000001|12
reload|a
get|a|X
pyc|__pycache__/a.cpython-312.pyc|X = 'flags'|4|1000000000|12
reload|a
get|a|X
pyc|__pycache__/a.cpython-312.pyc|X = 'flags'|2|1000000000|12
reload|a
get|a|X
file|__pycache__/a.cpython-312.pyc|short
reload|a
file|__pycache__/a.cpython-312.pyc|\xcb\r\r\n1234567
reload|a
file|__pycache__/a.cpython-312.pyc|
reload|a
pyc|__pycache__/a.cpython-312.pyc||0|1000000000|12|N
reload|a
pyc|__pycache__/a.cpython-312.pyc||0|1000000000|12|\x01
reload|a
get|a|X
file|b.pyc|short
pyc|c.pyc|X = 'c'|8
pyc|d.pyc||0|0|0|T
pyc|e.pyc|X = 'e'|0
flag|verbose|0
invalidate
import|b
import|c
import|d
flag|verbose|1
import|e
end
= Built-in and frozen modules
import|errno
repr|errno
specof|errno
get|errno|ENOENT
get|errno|nothing
get|errno|__loader__
call|builtin|has
call|builtin|is_package|errno
call|builtin|get_source|errno
call|builtin|get_code|errno
call|builtin|is_package|os
call|builtin|get_source|os
call|builtin|get_code|os
delmod|errno
call|builtin|load_module|errno
reload|errno
call|builtin|load_module|os_
fromloader|s|os_|builtin
frommod|m|s
fromloader|s|gc|builtin
frommod|m|s
find|gc
import|__hello__
attrs|__hello__
specof|__hello__
import|__phello__.spam
attrs|__phello__
attrs|__phello__.spam
call|frozen|has
call|frozen|is_package|__hello__
call|frozen|is_package|__phello__
call|frozen|is_package|os_
call|frozen|get_source|__hello__
call|frozen|get_source|os_
call|frozen|get_code|__hello__
call|frozen|get_code|os_
delmod|__hello__
call|frozen|load_module|__hello__
attrs|__hello__
import|__phello_alias__.spam
import|__hello_only__
modules
end
= Frozen modules and the library
flag|stdlib|/std
import|__phello__.spam
attrs|__phello__
attrs|__phello__.spam
import|__hello_alias__
attrs|__hello_alias__
import|__phello_alias__
attrs|__phello_alias__
import|__phello_alias__.spam
attrs|__phello_alias__.spam
import|__phello__.__init__
attrs|__phello__.__init__
import|__hello_only__
attrs|__hello_only__
import|__phello__.ham.eggs
attrs|__phello__.ham
delmod|__phello__
call|frozen|load_module|__phello__
attrs|__phello__
call|frozen|load_module|__hello__
attrs|__hello__
call|frozen|load_module|__hello_only__
reload|__hello_alias__
end
= Reload
file|a.py|X = 1\nY = 2
file|p/__init__.py
file|p/m.py|Z = 1
path|<T>
import|a
file|a.py|X = 3
reload|a
attrs|a
import|p.m
reload|p.m
delmod|p
reload|p.m
newmod|x
reload|x
attrs|x
file|x.py|print(__name__)\nN = 1
invalidate
reload|x
attrs|x
reload|sys
fromfile|s|a|<T>/a.py
frommod|v|s
reload|v
del|a|__spec__
reload|a
set|a|__spec__|None
del|a|__name__
reload|a
reload|none
rm|a.py
invalidate
newmod|a
reload|a
end
= The search for a spec
file|a.py
file|p/__init__.py|print('p')
file|p/m.py|print('m')
path|<T>
find|a
modules
find|p.m
modules
find|.m|p
find|..m|p
find|.m
find|a.b
find|q.b
find|p.nothing
find|nothing
import|a
find|a
set|a|__spec__|None
find|a
del|a|__spec__
find|a
resolve|a
resolve|a.b|x
resolve|.a|x
resolve|.a|x.y
resolve|..a|x.y
resolve|.|x.y
resolve|..|x.y
resolve|...|x.y
resolve|..a
end
= The names of bytecode files
cfs|a/b/foo.py
cfs|foo.py
cfs|/foo.py
cfs|foo
cfs|foo.bar.py
cfs|.py
cfs|a/
cfs|a.b/c
cfs|a/foo.py|
cfs|a/foo.py|1
cfs|a/foo.py|x9
cfs|a/foo.py|a-b
cfs|a/foo.py|.
cfsdebug|a/foo.py|1
cfsdebug|a/foo.py|0
flag|optimize|2
cfs|a/foo.py
cfs|a/foo.py|
sfc|a/__pycache__/foo.cpython-312.pyc
sfc|__pycache__/foo.cpython-312.pyc
sfc|a/__pycache__/foo.cpython-312.opt-1.pyc
sfc|a/__pycache__/foo.other.xyz
sfc|a/foo.cpython-312.pyc
sfc|foo.cpython-312.pyc
sfc|a/__pycache__/foo.pyc
sfc|a/__pycache__/foo
sfc|a/__pycache__/a.b.c.d.e
sfc|a/__pycache__/foo.cpython-312.x-1.pyc
sfc|a/__pycache__/foo.cpython-312.opt-.pyc
sfc|a/__pycache__/foo.cpython-312.opt-1%.pyc
flag|prefix|/pfx/x/
cfs|/a/b/foo.py
cfs|/foo.py
cfs|/a/./b/foo.py
sfc|/pfx/y/foo.cpython-312.pyc
sfc|/pfx/y/__pycache__/foo.cpython-312.pyc
flag|tag|
cfs|/a/foo.py
sfc|/a/foo.py
end
= The prefix of bytecode files (Unix)
flag|prefix|/pfx/x/
sfc|/pfx/x/a/foo.cpython-312.pyc
sfc|/pfx/x/foo.cpython-312.pyc
file|a.py|X = 1
loader|l|source|a|<T>/a.py
flag|verbose|1
call|l|set_data|<T>/a.py/x/data.txt|some data
end
= Specs
file|a.py|X = 1
file|p/__init__.py|X = 1
fromfile|s|a|<T>/a.py
fromfile|s|a|a.py
fromfile|s|a|./a.py
fromfile|s|a|<T>/a.pyc
fromfile|s|a|<T>/a.txt
fromfile|s|p|<T>/p/__init__.py
fromfile|s|p.__init__|<T>/p/__init__.py
fromfile|s|p|<T>/p/__init__.py|none|none
fromfile|s|p|<T>/a.py|none|x y
fromfile|s|p|<T>/a.py|none|
loader|l|source|a|<T>/a.py
fromfile|s|b|<T>/a.py|l
fromfile|s|a|<T>/b.xyz|l
fromfileloader|s|a|l
fromfileloader|s|b|l
fromloader|s|a|l
fromloader|s|a|l||1
fromloader|s|a|l||0
fromloader|s|a|l|orig
fromloader|s|a|l|orig|1
fromloader|s|b|l|orig
fromloader|s|a|none
fromloader|s|a|none|orig|1
frommod|m|s
attrs|m
fromloader|s|a.b|none
frommod|m|s
attrs|m
load|s
loader|x|ExecLoader
call|x|has
fromloader|s|a.b|x
frommod|m|s
fromloader|t|a.b|x
eq|s|t
fromloader|t|a.c|x
eq|s|t
loader|y|ExecLoader
fromloader|t|a.b|y
eq|s|t
fromloader|t|a.b|x|o
eq|s|t
fromloader|t|a.b|x||1
eq|s|t
fromfile|s|a|<T>/a.py
fromfile|t|a|<T>/a.py
eq|s|t
fromfile|t|a|<T>/a.py|none|none
eq|s|t
fromfile|s|p|<T>/p/__init__.py
fromfile|t|p|<T>/p/__init__.py
eq|s|t
load|s
load|t
modules
end
= Loaders of files
file|a.py|X = 'text'
path|<T>
loader|l|source|a|<T>/a.py
loader|m|source|a|<T>/a.py
eq|l|m
loader|m|source|b|<T>/a.py
eq|l|m
loader|m|source|a|<T>/b.py
eq|l|m
loader|m|sourceless|a|<T>/a.py
eq|l|m
eq|l|l
eq|l|none
call|l|has
call|l|get_filename|a
call|l|get_filename|b
call|l|is_package|a
call|l|is_package|b
call|l|get_source|a
call|l|get_data|<T>/a.py
call|l|get_data|<T>/b.py
call|l|size|<T>/a.py
call|l|size|<T>/b.py
call|l|get_code|a
call|l|get_code|b
call|l|load_module|b
call|l|load_module|a
call|l|load_module|a
get|a|X
loader|m|source|a|<T>/b.py
call|m|get_source|a
call|m|get_code|a
call|m|load_module|a
flag|verbose|1
call|l|set_data|<T>/new/dir/data.txt|some data
call|l|get_data|<T>/new/dir/data.txt
loader|e|ext|x|<T>/x.so
call|e|has
call|e|is_package|x
call|e|get_filename|x
call|e|get_filename|y
call|e|get_source|x
call|e|get_code|x
end
= Other loaders
loader|x|ExecLoader
finder|m|x
import|m
attrs|m
repr|m
specof|m
call|x|load_module|m
loader|b|BoomLoader
finder|boom|b
import|boom
call|b|load_module|boom
loader|n|NoneLoader
call|n|has
finder|n|n
import|n
call|n|load_module|n
loader|o|SwapLoader
finder|swap|o
import|swap
get|swap|X
call|o|load_module|swap
reload|swap
loader|q|LossLoader
finder|loss|q
import|loss
newmod|loss
reload|loss
loader|r|BareLoader
call|r|has
finder|bare|r
import|bare
loader|o|OldLoader
call|o|has
finder|old|o
import|old
attrs|old
reload|old
loader|o|OldBoomLoader
finder|oldb|o
import|oldb
modules
finder|gap|none
import|gap
end
= Loaders in memory
memory|mem/a.py|X = 'a'
memory|mem/p/__init__.py|from . import m
memory|mem/p/m.py|X = 'm'
flag|memhook|1
path|mem:x
import|a
attrs|a
specof|a
import|p.m
attrs|p
find|p.m
find|b
cache
invalidate
loader|l|MemoryLoader
call|l|has
call|l|get_filename|a
call|l|get_filename|b
call|l|is_package|p
call|l|is_package|a
call|l|get_source|p.m
call|l|get_source|b
call|l|get_code|a
call|l|load_module|a
fromloader|s|b|l
fromloader|s|p|l
loader|z|SizelessLoader
call|z|get_code|a
path|mem:bad
import|c
end
= Lazy modules
file|a.py|print('run')\nX = 1\nY = 2
file|b.py|import sys\nsys.modules['b'] = None
file|c.py|print('run')\nraise ValueError('c')
file|p/__init__.py|print('p')
file|p/m.py|print('m')
path|<T>
flag|lazyhook|1
modulevar|m|a
modules
set|m|Y|5
set|m|Z|6
get|m|X
get|m|Y
attrs|m
specof|a
reload|a
get|a|Y
delmod|a
modulevar|m|a
attrs|a
delmod|a
modulevar|m|a
set|m|Y|5
delmod|a
get|m|Y
get|m|Z
modulevar|m|b
get|m|X
get|m|X
get|m|Y
delmod|b
modulevar|m|c
get|m|X
get|m|X
get|m|__name__
modulevar|m|p.m
modules
get|m|__file__
modulevar|m|a
del|m|X
get|m|X
delmod|a
modulevar|m|a
del|m|nothing
del|m|nothing
delmod|a
modulevar|m|a
repr|m
delmod|a
import|a
code|p|import a\nprint(a.X)
loader|l|OldLoader
loader|z|lazy|l
loader|l|ExecLoader
loader|z|lazy|l
call|z|has
end
= What it says
flag|verbose|1
flag|dwb|0
file|a.py
file|n/x.py
path|<T>
import|a
delmod|a
import|a
import|n.x
import|errno
flag|dwb|1
flag|verbose|0
fixup|m|<T>/m.py
fixup|m|<T>/m.py|<T>/__pycache__/m.pyc
fixup|m|m.pyc|m.pyc
newmod|z
repr|z
set|z|__file__|f
repr|z
del|z|__name__
repr|z
get|z|w
del|z|w
del|z|__file__
repr|z
set|z|__name__|None
get|z|w
end
'''

if __name__ == '__main__':
    builtins.__import__ = importlib.__import__
    try:
        netscript.generate('Importlib', Runner(), SCRIPT)
    finally:
        os.chdir('/')
        shutil.rmtree(TEMP, ignore_errors=True)
