"""Generate units/fpc/ImportlibResources/importlibresources_goldens.inc from
real CPython 3.12.

    python3.12 src/resources_goldens.py

The verbs are those of importlib_goldens.py and zipimport_goldens.py, and
these for importlib.resources (VAR names a value, SRC one made before):

    files|VAR|ANCHOR          resources.files(ANCHOR)
    tjoin|VAR|SRC|PART...     SRC.joinpath(PART, ...)
    tdiv|VAR|SRC|PART         SRC / PART
    tshow|SRC                 the kind and the name of a Traversable
    tdir|SRC                  its iterdir(), sorted
    tisdir|SRC, tisfile|SRC, tname|SRC, tstr|SRC, trepr|SRC
    tbytes|SRC                read_bytes()
    ttext|SRC|ENCODING        read_text()
    topen|SRC|MODE            open(MODE).read()
    tasfile|SRC               what as_file() gives, and after it
    reader|VAR|MODULE         _common.get_resource_reader(MODULE)
    rcontents|VAR, ris|VAR|NAME, rpath|VAR|NAME, ropen|VAR|NAME,
    rfiles|VAR|READER         the methods of a reader
    multi|VAR|PATH...         readers.MultiplexedPath(PATH, ...)
    nsreader|VAR|MODULE|BAD   readers.NamespaceReader(MODULE.__path__), or
                              of a list when BAD is given
    dictmod|NAME|RES=DATA...  a module whose loader has a reader of the
                              old kind (abc.ResourceReader) over the texts
    lcontents|PKG, lis|PKG|NAME, lreadbin|PKG|NAME, lopenbin|PKG|NAME,
    lread|PKG|NAME|ENCODING|ERRORS, lopentext|PKG|NAME|ENCODING|ERRORS,
    lpath|PKG|NAME            the functions of _legacy
    norm|PATH                 _legacy.normalize_path
    reset                     the state in which a script begins
"""

import builtins
import importlib
import importlib.abc
import importlib.util
import io
import os
import shutil
import sys

import importlib_goldens as base
import netscript
import zipimport_goldens as zbase

import importlib.resources as resources
from importlib.resources import _common, _adapters, _legacy, readers
from importlib.resources import abc as rabc
import pathlib
import zipfile


def rr(x):
    """repr() with < for the backslash, which looks like the path separator
    of Windows"""
    return repr(x).replace('\\', '<')


def kind(t):
    if isinstance(t, pathlib.Path):
        return 'Path'
    if isinstance(t, zipfile.Path):
        return 'ZipPath'
    return type(t).__name__


def show(t):
    return '%s %r' % (kind(t), t.name)


def files_of(p):
    """the files below P, with their contents"""
    out = []
    for top, dirs, names in os.walk(p):
        for n in names:
            path = os.path.join(top, n)
            with open(path, 'rb') as f:
                out.append('%s=%s' % (os.path.relpath(path, p).replace(
                    os.sep, '/'), rr(f.read())))
    return ' '.join(sorted(out))


class DictReader(rabc.ResourceReader):
    def __init__(self, data):
        self.data = data

    def open_resource(self, resource):
        if resource not in self.data:
            raise FileNotFoundError(resource)
        return io.BytesIO(self.data[resource])

    def resource_path(self, resource):
        raise FileNotFoundError(resource)

    def is_resource(self, path):
        return path in self.data

    def contents(self):
        return iter(self.data)


class DictLoader(importlib.abc.Loader):
    def __init__(self, data):
        self.data = data

    def create_module(self, spec):
        return None

    def exec_module(self, module):
        pass

    def get_resource_reader(self, name):
        return DictReader(self.data)


class Runner(zbase.Runner):
    def run(self, line):
        return super().run(line).replace(os.sep, '/') if os.sep != '/' \
            else super().run(line)

    def tv(self, name):
        return self.vars[name]

    def do_files(self, var, anchor):
        self.vars[var] = t = resources.files(anchor)
        return show(t)

    def do_tjoin(self, var, src, *parts):
        self.vars[var] = t = self.tv(src).joinpath(*parts)
        return show(t)

    def do_tdiv(self, var, src, part):
        self.vars[var] = t = self.tv(src) / part
        return show(t)

    def do_tshow(self, src):
        return show(self.tv(src))

    def do_tdir(self, src):
        return ', '.join(sorted(map(show, self.tv(src).iterdir())))

    def do_tisdir(self, src):
        return repr(self.tv(src).is_dir())

    def do_tisfile(self, src):
        return repr(self.tv(src).is_file())

    def do_tname(self, src):
        return repr(self.tv(src).name)

    def do_tstr(self, src):
        return str(self.tv(src))

    def do_trepr(self, src):
        return repr(self.tv(src))

    def do_tbytes(self, src):
        return rr(self.tv(src).read_bytes())

    def do_ttext(self, src, encoding=None):
        return rr(self.tv(src).read_text(encoding or None))

    def do_topen(self, src, mode='r'):
        with self.tv(src).open(mode) as f:
            return rr(f.read())

    def do_tasfile(self, src):
        t = self.tv(src)
        with resources.as_file(t) as p:
            own = str(p).startswith(base.TEMP)
            if p.is_dir():
                what = 'dir ' + files_of(p)
            else:
                what = 'file ' + rr(p.read_bytes())
            res = '%s %s ends=%s %s' % (
                kind(p), 'own' if own else 'temp',
                int(p.name.endswith(t.name)), what)
        return res + ' after=%d' % os.path.exists(p)

    def do_reader(self, var, module):
        self.vars[var] = r = _common.get_resource_reader(sys.modules[module])
        return 'None' if r is None else type(r).__name__

    def do_rcontents(self, var):
        return ', '.join(sorted(self.tv(var).contents()))

    def do_ris(self, var, name):
        return repr(self.tv(var).is_resource(name))

    def do_rpath(self, var, name):
        return self.tv(var).resource_path(name)

    def do_ropen(self, var, name):
        with self.tv(var).open_resource(name) as f:
            return rr(f.read())

    def do_rfiles(self, var, reader):
        self.vars[var] = t = self.tv(reader).files()
        return show(t)

    def do_multi(self, var, *paths):
        self.vars[var] = t = readers.MultiplexedPath(*paths)
        return show(t)

    def do_nsreader(self, var, module, bad=''):
        path = sys.modules[module].__path__
        self.vars[var] = r = readers.NamespaceReader(
            list(path) if bad else path)
        return type(r).__name__

    def do_dictmod(self, name, *items):
        data = {}
        for item in items:
            k, _, v = item.partition('=')
            data[k] = v.encode()
        spec = importlib.util.spec_from_loader(name, DictLoader(data))
        sys.modules[name] = importlib.util.module_from_spec(spec)
        return ''

    def do_lcontents(self, pkg):
        return ', '.join(sorted(resources.contents(pkg)))

    def do_lis(self, pkg, name):
        return repr(resources.is_resource(pkg, name))

    def do_lreadbin(self, pkg, name):
        return rr(resources.read_binary(pkg, name))

    def do_lopenbin(self, pkg, name):
        with resources.open_binary(pkg, name) as f:
            return rr(f.read())

    def do_lread(self, pkg, name, encoding='utf-8', errors='strict'):
        return rr(resources.read_text(pkg, name, encoding, errors))

    def do_lopentext(self, pkg, name, encoding='utf-8', errors='strict'):
        with resources.open_text(pkg, name, encoding, errors) as f:
            return rr(f.read())

    def do_lpath(self, pkg, name):
        with resources.path(pkg, name) as p:
            own = str(p).startswith(base.TEMP)
            res = '%s %s %s' % (kind(p), 'own' if own else 'temp',
                                rr(p.read_bytes()))
        return res + ' after=%d' % os.path.exists(p)

    def do_reset(self):
        self.close()
        return ''

    def do_norm(self, path):
        return _legacy.normalize_path(path)


SCRIPT = r'''
= Packages in a directory
reset
file|p/__init__.py|
file|p/data.txt|line one\r\nline two\rthree\n
file|p/bin.dat|\x00\x01\xff
file|p/sub/x.txt|x
file|p/sub/deep/y.txt|y
file|p/latin.txt|caf\xe9
file|top/a.py|X = 1
path|<T>|<T>/top
files|t|p
tshow|t
tisdir|t
tisfile|t
tname|t
tstr|t
tdir|t
tjoin|d|t|data.txt
tisfile|d
tisdir|d
tbytes|d
ttext|d
topen|d|r
topen|d|rb
tjoin|b|t|bin.dat
tbytes|b
tjoin|l|t|latin.txt
ttext|l|latin-1
ttext|l
tdiv|s|t|sub
tdir|s
tjoin|y|t|sub/deep/y.txt
tstr|y
ttext|y
tjoin|y2|t|sub|deep|y.txt
tstr|y2
tjoin|m|t|missing.txt
tisfile|m
tisdir|m
tbytes|m
tjoin|same|t
tstr|same
files|ta|a
tstr|ta
files|none|nothing
reader|r|p
rcontents|r
ris|r|data.txt
ris|r|sub
ris|r|missing
rpath|r|data.txt
rpath|r|missing
ropen|r|data.txt
ropen|r|missing
rfiles|rt|r
tstr|rt
reader|ra|a
rpath|ra|a.py
tshow|ta

= Readers and loaders
reset
file|p/__init__.py|
file|p/data.txt|d
path|<T>
import|p
reader|r|p
dictmod|dm|one.txt=1|two.txt=2
reader|dr|dm
rcontents|dr
files|t|dm
tshow|t
tisdir|t
tisfile|t
tdir|t
tjoin|o|t|one.txt
tshow|o
tjoin|x|t
tjoin|x|t|a|b
tjoin|x|o|a|b
tisfile|o
tisdir|o
tbytes|o
ttext|o
topen|o|rb
topen|o|r
topen|o|w
tdir|o
tjoin|oo|o|deeper
tshow|oo
tisfile|oo
tdir|oo
tjoin|ooo|oo|more
tname|ooo
tbytes|ooo
tjoin|n|t|none.txt
tisfile|n
tisdir|n
tbytes|n
files|bt|sys
tshow|bt
tisdir|bt
tisfile|bt
tdir|bt
tjoin|bo|bt|x.txt
tshow|bo
tbytes|bo
topen|bt|rb
reader|br|sys

= Namespace packages
reset
file|d1/ns/one.txt|1
file|d1/ns/both/a.txt|a1
file|d1/ns/file_dir|a file
file|d2/ns/two.txt|2
file|d2/ns/both/b.txt|b2
file|d2/ns/file_dir/c.txt|c
file|d2/ns/one.txt|other 1
path|<T>/d1|<T>/d2
files|t|ns
tshow|t
trepr|t
tstr|t
tisdir|t
tisfile|t
tdir|t
tjoin|both|t|both
tshow|both
trepr|both
tdir|both
tjoin|ba|t|both/b.txt
ttext|ba
tjoin|one|t|one.txt
ttext|one
tjoin|fd|t|file_dir
tshow|fd
tisfile|fd
tjoin|miss|t|nowhere/x.txt
tshow|miss
tstr|miss
tbytes|t
ttext|t
topen|t
reader|r|ns
rpath|r|one.txt
rpath|r|nowhere
ris|r|one.txt
ris|r|both
rcontents|r
nsreader|nr|ns
nsreader|nb|ns|bad
multi|mp|<T>/d1/ns|<T>/d2/ns|<T>/d1/ns
trepr|mp
multi|m0
multi|mf|<T>/d1/ns/one.txt
multi|m1|<T>/d2/ns
trepr|m1
tname|m1

= Archives
reset
zip
add|zp/__init__.py|
add|zp/data.txt|zip data
add|zp/sub/x.txt|x
add|zp/empty/|
add|zm.py|X = 1
add|lib/q/__init__.py|
add|lib/q/r.txt|r
write|z.zip
path|<T>/z.zip|<T>/z.zip/lib
files|t|zp
tshow|t
trepr|t
tstr|t
tisdir|t
tisfile|t
tdir|t
tjoin|d|t|data.txt
trepr|d
tisfile|d
tbytes|d
ttext|d
topen|d|rb
tjoin|s|t|sub
trepr|s
tisdir|s
tdir|s
tjoin|sx|t|sub/x.txt
ttext|sx
tjoin|e|t|empty
trepr|e
tdir|e
tjoin|m|t|missing.txt
trepr|m
tisfile|m
tisdir|m
tbytes|m
tbytes|s
tdir|d
reader|r|zp
rcontents|r
ris|r|data.txt
ris|r|sub
ris|r|missing.txt
ropen|r|data.txt
ropen|r|missing.txt
rpath|r|data.txt
files|q|q
trepr|q
tdir|q
tasfile|q
tjoin|qr|q|r.txt
tasfile|qr

= A module in an archive (Unix)
reset
zip
add|zm.py|X = 1
write|z.zip
path|<T>/z.zip
files|zt|zm
tshow|zt
tstr|zt
tdir|zt
reader|zr|zm

= as_file
reset
file|p/__init__.py|
file|p/data.txt|data
file|p/sub/x.txt|x
file|p/sub/y/z.txt|z
path|<T>
files|t|p
tjoin|d|t|data.txt
tasfile|d
tjoin|s|t|sub
tasfile|s
dictmod|dm|one.txt=1
files|dt|dm
tjoin|o|dt|one.txt
tasfile|o
tjoin|n|dt|none.txt
tasfile|n

= Functions of before files()
reset
file|p/__init__.py|
file|p/data.txt|caf\xc3\xa9\r\nline
file|p/latin.txt|caf\xe9
file|p/sub/x.txt|x
path|<T>
lcontents|p
lis|p|data.txt
lis|p|sub
lis|p|missing
lreadbin|p|data.txt
lopenbin|p|data.txt
lread|p|data.txt
lopentext|p|data.txt
lread|p|latin.txt
lread|p|latin.txt|latin-1
lread|p|latin.txt|utf-8|replace
lread|p|missing
lreadbin|p|sub/x.txt
lpath|p|data.txt
lpath|p|missing
norm|data.txt
norm|sub/x.txt
norm|/x
norm|.
dictmod|dm|one.txt=1
lcontents|dm
lis|dm|one.txt
lreadbin|dm|one.txt
lpath|dm|one.txt
'''

if __name__ == '__main__':
    builtins.__import__ = importlib.__import__
    try:
        netscript.generate('ImportlibResources', Runner(), SCRIPT)
    finally:
        os.chdir('/')
        shutil.rmtree(base.TEMP, ignore_errors=True)
