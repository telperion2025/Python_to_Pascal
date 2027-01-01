"""Generate units/fpc/ImportlibMetadata/importlibmetadata_goldens.inc from
real CPython 3.12.

    python3.12 src/metadata_goldens.py

The verbs are those of importlib_goldens.py and zipimport_goldens.py, and
these for importlib.metadata (VAR names a value made before; lists that
depend on the order of a directory are sorted):

    reset                     the state in which a script begins
    dist|VAR|NAME             distribution(NAME)
    at|VAR|PATH               Distribution.at(PATH)
    dists|NAME|PATH...        the distributions(name=, path=) found, sorted
    dname|VAR, dversion|VAR, dnorm|VAR (_normalized_name)
    dmeta|VAR                 the items of its metadata
    dget|VAR|KEY, dgetall|VAR|KEY, dhas|VAR|KEY, dlen|VAR, djson|VAR
    deps|VAR                  its entry points
    dfiles|VAR                its files: path, hash, size
    dfiletext|VAR|I, dfilebin|VAR|I, dfileloc|VAR|I
    dreq|VAR                  requires
    dtext|VAR|FILE            read_text(FILE)
    dloc|VAR|PATH             locate_file(PATH)
    version|NAME, requires|NAME, files|NAME, metadata|NAME
    eps|KEY=VALUE...          entry_points(**params), sorted
    pkgs                      packages_distributions(), sorted
    ep|VAR|NAME|VALUE|GROUP   an EntryPoint
    epshow|VAR                module, attr, extras and repr
    epmatch|VAR|KEY=VALUE...  matches(**params); extras are split at ,
    epitem|VAR|I              ep[I]
    epset|VAR                 ep.name = 'x'
    epcmp|A|B                 A < B, A == B, B < A
    epload|VAR                load()
    epstext|VAR|TEXT          EntryPoints._from_text_for(TEXT, None)
    epsget|VAR|NAME, epsselect|VAR|KEY=VALUE..., epsnames|VAR,
    epsgroups|VAR
    sectioned|TEXT, pairs|TEXT    Sectioned.read and section_pairs
    norm|NAME, legacy|NAME, stem|STEM, reqtext|TEXT, fhash|SPEC
    invalid                   importlib.invalidate_caches()
"""

import builtins
import importlib
import importlib.metadata as md
import os
import shutil

import importlib_goldens as base
import netscript
import zipimport_goldens as zbase


def rr(x):
    """repr() with < for the backslash, which looks like the path separator
    of Windows"""
    return repr(x).replace('\\', '<')


def params(items):
    res = {}
    for item in items:
        k, _, v = item.partition('=')
        res[k] = v.split(',') if k == 'extras' else v
    return res


def show_ep(ep):
    return '%r dist=%s' % (ep, ep.dist.name if ep.dist else None)


class Runner(zbase.Runner):
    def do_reset(self):
        self.close()
        importlib.invalidate_caches()
        return ''

    def do_invalid(self):
        importlib.invalidate_caches()
        return ''

    def keep(self, var, d):
        self.vars[var] = d
        return type(d).__name__

    def do_dist(self, var, name):
        return self.keep(var, md.distribution(name))

    def do_at(self, var, path):
        return self.keep(var, md.Distribution.at(path))

    def do_dists(self, name='', *path):
        kw = {}
        if name:
            kw['name'] = name
        if path:
            kw['path'] = list(path)
        return ', '.join(sorted('%s %s' % (d.name, d.version)
                                for d in md.distributions(**kw)))

    def do_dname(self, var):
        return rr(self.vars[var].name)

    def do_dversion(self, var):
        return rr(self.vars[var].version)

    def do_dnorm(self, var):
        return rr(self.vars[var]._normalized_name)

    def do_dmeta(self, var):
        m = self.vars[var].metadata
        return '\n'.join('%s=%s' % (k, rr(m[k])) for k in m)

    def do_dget(self, var, key):
        return rr(self.vars[var].metadata[key])

    def do_dgetall(self, var, key):
        return rr(self.vars[var].metadata.get_all(key))

    def do_dhas(self, var, key):
        return rr(key in self.vars[var].metadata)

    def do_dlen(self, var):
        return rr(len(self.vars[var].metadata))

    def do_djson(self, var):
        return rr(self.vars[var].metadata.json)

    def do_deps(self, var):
        return '\n'.join(map(show_ep, self.vars[var].entry_points))

    def do_dfiles(self, var):
        files = self.vars[var].files
        if files is None:
            return 'None'
        return '\n'.join('%s %r %r' % (f.as_posix(), f.hash, f.size)
                         for f in files)

    def do_dfiletext(self, var, i):
        return rr(self.vars[var].files[int(i)].read_text())

    def do_dfilebin(self, var, i):
        return rr(self.vars[var].files[int(i)].read_binary())

    def do_dfileloc(self, var, i):
        return str(self.vars[var].files[int(i)].locate())

    def do_dreq(self, var):
        return rr(self.vars[var].requires)

    def do_dtext(self, var, name):
        return rr(self.vars[var].read_text(name))

    def do_dloc(self, var, path):
        return str(self.vars[var].locate_file(path))

    def do_version(self, name):
        return rr(md.version(name))

    def do_requires(self, name):
        return rr(md.requires(name))

    def do_files(self, name):
        files = md.files(name)
        return 'None' if files is None else ', '.join(
            f.as_posix() for f in files)

    def do_metadata(self, name):
        m = md.metadata(name)
        return '%s %s' % (m['Name'], m['Version'])

    def do_eps(self, *items):
        return '\n'.join(sorted(map(show_ep, md.entry_points(
            **params(items)))))

    def do_pkgs(self):
        return '\n'.join('%s=%s' % (k, sorted(v)) for k, v in sorted(
            md.packages_distributions().items()))

    def do_ep(self, var, name, value, group):
        self.vars[var] = md.EntryPoint(name, value, group)
        return ''

    def do_epshow(self, var):
        ep = self.vars[var]
        return '%r %r %r %r' % (ep.module, ep.attr, ep.extras, ep)

    def do_epmatch(self, var, *items):
        return rr(self.vars[var].matches(**params(items)))

    def do_epitem(self, var, i):
        return rr(self.vars[var][int(i)])

    def do_epset(self, var):
        self.vars[var].name = 'x'
        return ''

    def do_epcmp(self, a, b):
        a, b = self.vars[a], self.vars[b]
        return '%r %r %r' % (a < b, a == b, b < a)

    def do_epload(self, var):
        res = self.vars[var].load()
        return res.__name__ if hasattr(res, '__name__') else rr(res)

    def do_epstext(self, var, text):
        self.vars[var] = eps = md.EntryPoints._from_text_for(text, None)
        return '\n'.join(map(repr, eps))

    def do_epsget(self, var, name):
        return repr(self.vars[var][name])

    def do_epsselect(self, var, *items):
        return '\n'.join(map(repr, self.vars[var].select(**params(items))))

    def do_epsnames(self, var):
        return rr(sorted(self.vars[var].names))

    def do_epsgroups(self, var):
        return rr(sorted(self.vars[var].groups))

    def do_sectioned(self, text):
        return '\n'.join(map(repr, md.Sectioned.read(text)))

    def do_pairs(self, text):
        return '\n'.join(map(repr, md.Sectioned.section_pairs(text)))

    def do_norm(self, name):
        return md.Prepared.normalize(name)

    def do_legacy(self, name):
        return md.Prepared.legacy_normalize(name)

    def do_stem(self, stem):
        return rr(md.PathDistribution._name_from_stem(stem))

    def do_reqtext(self, text=''):
        return rr(list(md.Distribution._deps_from_requires_text(text)))

    def do_fhash(self, spec):
        return repr(md.FileHash(spec))


FOO_METADATA = (
    'Metadata-Version: 2.1\\nName: Foo.Bar\\nVersion: 1.0\\n'
    'Summary: A foo\\nClassifier: Topic :: A\\nClassifier: Topic :: B\\n'
    'Requires-Dist: bar>=1\\nRequires-Dist: baz; extra == "x"\\n'
    'Keywords: one two  three\\nLicense: line one\\n        line two\\n'
    '        line three\\n\\nThe long\\ndescription.\\n')

SCRIPT = r'''
= Distributions in a directory
reset
file|site/Foo.Bar-1.0.dist-info/METADATA|''' + FOO_METADATA + r'''
file|site/Foo.Bar-1.0.dist-info/RECORD|foo/__init__.py,sha256=abc,10\nfoo/data.txt,,\n"foo/odd,name.txt",,\nmissing.py,,\nFoo.Bar-1.0.dist-info/METADATA,,
file|site/Foo.Bar-1.0.dist-info/entry_points.txt|[console_scripts]\nfoo = foo.cli:main [extra1, extra2]\n# a comment\n\n[foo.plugins]\np = foo\nq=foo.cli : main\n
file|site/foo/__init__.py|X = 1
file|site/foo/data.txt|data\r\nmore
file|site/foo/odd,name.txt|odd
file|site/foo/cli.py|main = 2
file|site/bar_baz-2.0.egg-info/PKG-INFO|Metadata-Version: 1.1\nName: bar-baz\nVersion: 2.0\n
file|site/bar_baz-2.0.egg-info/requires.txt|plain\nother>=2\n\n[x]\nreq1\n\n[:python_version < "3"]\nreq2\n\n[y:sys_platform=="win32"]\nreq3 @ http://x\n
file|site/bar_baz-2.0.egg-info/SOURCES.txt|setup.py\nbarbaz/__init__.py\n
file|site/bar_baz-2.0.egg-info/top_level.txt|barbaz\nother_top\n
file|site/barbaz/__init__.py|
file|site/empty-0.dist-info/METADATA|Name: empty\n
file|site/notadist/x.txt|x
path|<T>/site
dist|d|Foo.Bar
dname|d
dversion|d
dnorm|d
dmeta|d
dget|d|summary
dget|d|NAME
dget|d|Missing
dgetall|d|Classifier
dgetall|d|Missing
dhas|d|Version
dhas|d|version
dhas|d|Missing
dlen|d
djson|d
deps|d
dfiles|d
dfiletext|d|1
dfilebin|d|1
dfileloc|d|0
dreq|d
dtext|d|METADATA
dtext|d|nothing.txt
dtext|d|
dloc|d|foo/x.py
dist|d2|foo-bar
dname|d2
dist|d3|FOO_BAR
dversion|d3
dist|b|bar-baz
dname|b
dnorm|b
dreq|b
dfiles|b
dist|b2|BAR_BAZ
dversion|b2
dist|e|empty
dversion|e
dget|e|Version
dreq|e
dfiles|e
deps|e
dist|none|nothing
dist|none|
version|foo.bar
version|nothing
requires|Foo.Bar
files|Foo.Bar
files|bar-baz
metadata|bar-baz
dists
dists|bar_baz
dists|nothing
eps
eps|group=foo.plugins
eps|name=foo
eps|group=nothing
pkgs

= More places
reset
file|one/dup-1.0.dist-info/METADATA|Name: dup\nVersion: 1.0\n
file|two/dup-2.0.dist-info/METADATA|Name: dup\nVersion: 2.0\n
file|two/dup-2.0.dist-info/entry_points.txt|[g]\nx = dup\n
file|one/dup-1.0.dist-info/entry_points.txt|[g]\ny = dup\n
file|two/old.egg-info|Metadata-Version: 1.0\nName: old\nVersion: 0.1\n
file|two/eg-1.0.egg/EGG-INFO/PKG-INFO|Metadata-Version: 1.0\nName: eg\nVersion: 1.0\n
file|two/eg-1.0.egg/EGG-INFO/top_level.txt|eg\n
path|<T>/one|<T>/two|<T>/two/eg-1.0.egg
version|dup
dists
dists|dup
dists||<T>/two
eps
eps|group=g
dist|o|old
dname|o
dversion|o
dfiles|o
dtext|o|
dist|g|eg
dversion|g
dnorm|g
at|a|<T>/two/dup-2.0.dist-info
dname|a
dversion|a
dnorm|a
at|a2|<T>/nowhere
dtext|a2|METADATA
at|a3|<T>/two/dup-2.0.dist-info/METADATA
dtext|a3|x
pkgs

= Archives
reset
zip
add|zd-3.0.dist-info/METADATA|Name: zd\nVersion: 3.0\n
add|zd-3.0.dist-info/RECORD|zd/__init__.py,,\nzd/gone.py,,\n
add|zd-3.0.dist-info/entry_points.txt|[g]\nz = zd:Z\n
add|zd/__init__.py|Z = 3
write|z.zip
path|<T>/z.zip
dist|z|zd
dname|z
dversion|z
dnorm|z
dfiles|z
dtext|z|RECORD
dtext|z|nothing
deps|z
eps|group=g
pkgs

= Installed files of an egg
reset
file|site/inst-1.0.egg-info/PKG-INFO|Name: inst\nVersion: 1.0\n
file|site/inst-1.0.egg-info/installed-files.txt|../inst/__init__.py\n../inst/sub/m.py\nPKG-INFO\n../../outside.txt\n
file|site/inst/__init__.py|
file|site/inst/sub/m.py|
file|outside.txt|o
path|<T>/site
dist|i|inst
dfiles|i
files|inst

= Entry points
reset
file|epmod.py|X = 1
file|eppkg/__init__.py|
file|eppkg/sub.py|Y = 2
path|<T>
ep|a|name|epmod:X [one, two]|grp
epshow|a
ep|b|name|eppkg.sub : Y|grp
epshow|b
ep|c|n|epmod|g
epshow|c
ep|d|n|bad value|g
epload|a
epload|b
epload|c
ep|e|n|epmod:Nothing|g
epload|e
ep|f|n|nomod:X|g
epload|f
epmatch|a|group=grp
epmatch|a|group=grp|name=other
epmatch|a
epmatch|a|extras=one,two
epmatch|a|module=epmod
epmatch|a|attr=X
epmatch|a|value=epmod:X [one, two]
epitem|a|0
epitem|a|2
epset|a
ep|a2|name|epmod:X [one, two]|grp
epcmp|a|a2
epcmp|a|b
epcmp|c|a
epstext|s|[g1]\na = m:f\nb=m\n\n[g2]\na = n [x]\n
epsget|s|a
epsget|s|b
epsget|s|zzz
epsselect|s|group=g1
epsselect|s|name=a
epsselect|s|name=a|group=g2
epsnames|s
epsgroups|s
epstext|empty|
epsnames|empty

= Helpers
sectioned|[sec1]\n# comments ignored\na = 1\nb = 2\n\n[sec2]\na = 2\nloose\n
sectioned|before\n[s]\n  x  \n
pairs|[sec1]\n# comments ignored\na = 1\nb = 2\n\n[sec2]\na = 2\nloose = no = yes\n
pairs|top = 1\n[s]\nx = y\n
norm|Foo.Bar__baz-Q
norm|a..b--c__d
legacy|Foo.Bar-baz
stem|foo-3.0.egg-info
stem|CherryPy-3.0.dist-info
stem|face.egg-info
stem|foo.bar
stem|a-b-c.dist-info
reqtext|plain\n[x]\nreq1\n[:python_version < "3"]\nreq2\n[y:sys_platform=="win32"]\nreq3 @ http://x
reqtext|
fhash|sha256=abc
fhash|md5
fhash|a=b=c
norm|\xc3\x89t\xc3\x89-\xce\xa3\xce\xa3
legacy|\xc3\x89.\xd0\x96-\xc4\xb0
stem|\xc3\x89-3.0.egg-info

= Names with other letters
reset
file|greek/\xce\x91\xce\xa3-1.0.dist-info/METADATA|Name: \xce\x91\xce\xa3\nVersion: 1.0\nKeywords: \xc3\x89t\xc3\xa9,b\n\xc3\x89x: 1\n
file|greek/\xce\x91\xce\xa3-1.0.dist-info/entry_points.txt|[\xc3\x89]\n\xc3\xa9 = \xce\x94:\xce\xb4 [\xc3\xa9x]\n
path|<T>/greek
dist|d|\xce\xb1\xcf\x82
dist|d|\xce\xb1\xcf\x83
dist|d|\xce\x91\xce\xa3
dname|d
dnorm|d
djson|d
dget|d|\xc3\xa9X
deps|d
eps|group=\xc3\x89
'''

if __name__ == '__main__':
    builtins.__import__ = importlib.__import__
    try:
        netscript.generate('ImportlibMetadata', Runner(), SCRIPT)
    finally:
        os.chdir('/')
        shutil.rmtree(base.TEMP, ignore_errors=True)
