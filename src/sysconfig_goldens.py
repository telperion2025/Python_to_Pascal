"""Record CPython sysconfig behaviour for the Sysconfig unit.

Run with CPython 3.12 (the checked-in .inc was made with 3.12.13):

    python3.12 src/sysconfig_goldens.py

Writes units/fpc/Sysconfig/sysconfig_goldens.inc. sysconfig reads the
interpreter (sys.prefix and friends, sys.version, sys.platlibdir,
sys.abiflags, sys.winver, sys._home, sys._vpath,
sys.implementation._multiarch), os.name and os.path, os.environ,
os.uname, os.getcwd, _imp.extension_suffixes and the
_sysconfigdata_* module, much of it at import time. Each case scripts
all of those (os.path is posixpath or ntpath to match os.name),
reloads sysconfig, and calls its functions; the Pascal unit's host
variables and ReloadSysconfig do the same. Makefile and pyconfig.h
fixtures are files under /tmp/scgold.

Ops are joined by #2, an op's fields by #1, and the expected value is
the #2-joined list of results: 'ok', the repr() of the value, or
'ERR <exception name> <message>'. Paths under the case root print as
'<root>/...'. The first op, 'reset', carries 'P' when the case runs
the same on every host, 'U' when it needs a POSIX file system (a
source-build tree under the case root).
"""

import _imp
import importlib
import ntpath
import os
import posixpath
import random
import signal
import shutil
import sys
import types

import sysconfig

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'Sysconfig', 'sysconfig_goldens.inc')

ROOT = '/tmp/scgold'
NONE = '\x06'
MISSING = object()

SYS_ATTRS = ['prefix', 'base_prefix', 'exec_prefix', 'base_exec_prefix',
             'executable', 'platlibdir', 'abiflags', 'winver', '_home',
             '_vpath', 'version', 'version_info', 'implementation',
             'platform']
REAL_SYS = {a: getattr(sys, a, MISSING) for a in SYS_ATTRS}
REAL_OS = dict(name=os.name, path=os.path, environ=os.environ,
               uname=os.uname, getcwd=os.getcwd)
REAL_EXT = _imp.extension_suffixes


class _NoHostSysconfigdata:
    """Keep the host's own _sysconfigdata_* modules out of reach: the
    cases see only the build-vars modules they script."""

    @staticmethod
    def find_spec(name, path=None, target=None):
        if name.startswith('_sysconfigdata_'):
            raise ModuleNotFoundError('No module named %r' % name, name=name)
        return None


sys.meta_path.insert(0, _NoHostSysconfigdata)


def rel(s):
    if isinstance(s, str):
        return s.replace(ROOT, '<root>')
    return s


def restore():
    for a, v in REAL_SYS.items():
        if v is MISSING:
            if hasattr(sys, a):
                delattr(sys, a)
        else:
            setattr(sys, a, v)
    os.name = REAL_OS['name']
    os.path = REAL_OS['path']
    sys.modules['os.path'] = REAL_OS['path']
    os.environ = REAL_OS['environ']
    os.uname = REAL_OS['uname']
    os.getcwd = REAL_OS['getcwd']
    _imp.extension_suffixes = REAL_EXT
    for k in list(sys.modules):
        if k.startswith('_sysconfigdata_'):
            del sys.modules[k]
    importlib.reload(sysconfig)


def parse_val(s):
    """'i:<n>' int, 's:<text>' str, NONE None"""
    if s == NONE:
        return None
    if s.startswith('i:'):
        return int(s[2:])
    return s[2:]


class Session:
    def __init__(self):
        self.environ = {}

    def run(self, op):
        try:
            r = self.do(op)
        except Exception as e:  # noqa: BLE001
            r = 'ERR %s %s' % (type(e).__name__, rel(str(e)))
        return r

    def do(self, op):
        k, a = op[0], op[1:]
        if k == 'reset':
            return 'ok'
        if k == 'mkfile':
            p = os.path.join(ROOT, a[0])
            os.makedirs(os.path.dirname(p), exist_ok=True)
            with open(p, 'w', encoding='utf-8', newline='') as f:
                f.write(a[1])
            return 'ok'
        if k == 'set':
            return self.set(a)
        if k == 'reload':
            importlib.reload(sysconfig)
            return 'ok'
        return rel(repr(self.call(k, a)))

    def set(self, a):
        key, v = a[0], a[1:]
        if key == 'osname':
            os.name = v[0]
            os.path = ntpath if v[0] == 'nt' else posixpath
            sys.modules['os.path'] = os.path
        elif key == 'sys':
            name = v[0]
            if v[1] == NONE:
                if hasattr(sys, name):
                    delattr(sys, name)
            else:
                val = v[1].replace('<root>', ROOT)
                setattr(sys, name, val)
        elif key == 'version':
            sys.version = v[0]
            sys.version_info = (int(v[1]), int(v[2]), 0, 'final', 0)
        elif key == 'multiarch':
            # keep the real fields (the import system needs cache_tag)
            impl = types.SimpleNamespace(**vars(REAL_SYS['implementation']))
            if v[0] == NONE:
                impl.__dict__.pop('_multiarch', None)
            else:
                impl._multiarch = v[0]
            sys.implementation = impl
        elif key == 'env':
            if v[1] == NONE:
                self.environ.pop(v[0], None)
            else:
                self.environ[v[0]] = v[1].replace('<root>', ROOT)
            os.environ = dict(self.environ)
        elif key == 'uname':
            if v[0] == NONE:
                if hasattr(os, 'uname'):
                    del os.uname
            else:
                t = tuple(v)
                os.uname = lambda: os.uname_result(t)
        elif key == 'cwd':
            c = v[0]
            os.getcwd = lambda: c
        elif key == 'extsuffixes':
            sfx = [x for x in v if x]
            _imp.extension_suffixes = lambda: list(sfx)
        elif key == 'buildvars':
            name = v[0]
            if v[1] == NONE:
                sys.modules.pop(name, None)
            else:
                mod = types.ModuleType(name)
                d = {}
                for i in range(1, len(v), 2):
                    d[v[i]] = parse_val(v[i + 1])
                mod.build_time_vars = d
                sys.modules[name] = mod
        else:
            raise KeyError(key)
        return 'ok'

    def call(self, k, a):
        S = sysconfig

        def dictarg(items):
            if items and items[0] == NONE:
                return None
            d = {}
            for i in range(0, len(items) - 1, 2):
                d[items[i]] = parse_val(items[i + 1])
            return d
        if k == 'scheme_names':
            return S.get_scheme_names()
        if k == 'path_names':
            return S.get_path_names()
        if k == 'default_scheme':
            return S.get_default_scheme()
        if k == 'preferred_scheme':
            return S.get_preferred_scheme(a[0])
        if k == 'paths':
            # scheme (NONE: the default bound at import), expand, vars...
            kw = {}
            if a[0] != NONE:
                kw['scheme'] = a[0]
            kw['expand'] = a[1] == '1'
            vars_ = dictarg(list(a[2:]))
            if vars_ is not None:
                kw['vars'] = vars_
            res = S.get_paths(**kw)
            return dict(res)
        if k == 'path':
            kw = {}
            if a[1] != NONE:
                kw['scheme'] = a[1]
            vars_ = dictarg(list(a[2:]))
            if vars_ is not None:
                kw['vars'] = vars_
            return S.get_path(a[0], **kw)
        if k == 'config_vars':
            return S.get_config_vars(*a)
        if k == 'config_var':
            return S.get_config_var(a[0])
        if k == 'platform':
            return S.get_platform()
        if k == 'python_version':
            return S.get_python_version()
        if k == 'makefile_filename':
            return S.get_makefile_filename()
        if k == 'config_h_filename':
            return S.get_config_h_filename()
        if k == 'is_python_build':
            return S.is_python_build()
        if k == 'sysconfigdata_name':
            return S._get_sysconfigdata_name()
        if k == 'userbase':
            return S._getuserbase()
        if k == 'parse_makefile':
            vars_ = dictarg(list(a[2:]))
            return S._parse_makefile(os.path.join(ROOT, a[0]), vars_,
                                     keep_unresolved=a[1] == '1')
        if k == 'parse_config_h':
            vars_ = dictarg(list(a[1:]))
            with open(os.path.join(ROOT, a[0]), encoding='utf-8',
                      newline='') as f:
                return S.parse_config_h(f, vars_)
        if k == 'expand_makefile_vars':
            return S.expand_makefile_vars(a[0], dictarg(list(a[1:])) or {})
        if k == 'subst_vars':
            return S._subst_vars(a[0], dictarg(list(a[1:])) or {})
        raise KeyError(k)


# -- picking ops --------------------------------------------------------

MK_LINES = [
    'CC=gcc', 'CFLAGS= -O2 -Wall ', 'OPT=-DNDEBUG $(CFLAGS)',
    'LDFLAGS=-L/usr/lib', 'PY_CFLAGS=$(BASECFLAGS) $(OPT) $(CFLAGS)',
    'BASECFLAGS=-fno-strict', 'PY_LDFLAGS=$(LDFLAGS) -lm',
    'PY_CPPFLAGS=-I. $(CPPFLAGS)', 'CPPFLAGS=-I/usr/include',
    'VERSION=3.12', 'SIZEOF=8', 'NUM=  42 ', 'NEG=-7', 'HEX=0x10',
    'UNDER=1_000', 'MACOSX_DEPLOYMENT_TARGET=10', 'prefix=/usr/local',
    'exec_prefix=${prefix}', 'LIBDIR=$(exec_prefix)/lib',
    'BINDIR=${exec_prefix}/bin', 'DOLLAR=cost $$5', 'TWO=$$$$',
    'BOGUS=$/opt/python', 'USEENV=$(MYENV)/x', 'UNDEF=$(NOPE)-y',
    'SELF=$(SELF) loop', 'A=$(B)', 'B=$(C)', 'C=c', 'MIXED=${A} and $(C)',
    '# comment = 1', '', '   ', 'not a var', '1BAD=2', 'x=lower',
    'TAB\t=\ttabbed', 'LONGER_NAME_9=$(CC) $(VERSION)', 'EMPTY=',
    'NUMREF=$(SIZEOF)', 'PY_FOO=$(CFLAGS)', 'SPACES = a  b ',
    'CONT=a \\', 'Q="quoted $(CC)"']
CH_LINES = [
    '#define HAVE_FOO 1\n', '#define SIZEOF_INT 4\n',
    '#define VERSION_STR "3.12"\n', '/* #undef HAVE_BAR */\n',
    '#define MACOSX_DEPLOYMENT_TARGET 10\n', '#define WITH_SPACE a b\n',
    '#define lower 1\n', '#  define INDENTED 1\n', '#define NOVALUE\n',
    '#define NEG -3\n', '#define HEX 0x1f\n', '/* comment */\n',
    '#define LAST 5', '/* #undef lower */\n', '#define HAVE_FOO 2\n',
    '#define TRAIL 7 \n', '\n']


def mval(rng):
    return rng.choice(['s:x', 's:/opt/v', 'i:3', 'i:-1', 's:', 's:$(CC)'])


def case_parse(rng):
    ops = []
    env = rng.sample(['MYENV', 'NOPE', 'CFLAGS', 'HOME'], rng.randint(0, 2))
    for e in env:
        ops.append(('set', 'env', e, rng.choice(['/env', 'from-env', ''])))
    r = rng.random()
    if r < 0.5:
        lines = [rng.choice(MK_LINES) for _ in range(rng.randint(0, 12))]
        ops.append(('mkfile', 'Makefile', '\n'.join(lines) +
                    rng.choice(['', '\n'])))
        for _ in range(rng.randint(1, 2)):
            pre = []
            if rng.random() < 0.3:
                pre = ['OLD', mval(rng), 'CC', 's:pre']
            ops.append(('parse_makefile', 'Makefile',
                        rng.choice(['1', '1', '0'])) + (tuple(pre) or (NONE,)))
    elif r < 0.75:
        lines = [rng.choice(CH_LINES) for _ in range(rng.randint(0, 10))]
        ops.append(('mkfile', 'pyconfig.h', ''.join(lines)))
        pre = ['HAVE_FOO', 's:old'] if rng.random() < 0.3 else [NONE]
        ops.append(('parse_config_h', 'pyconfig.h') + tuple(pre))
    else:
        for _ in range(rng.randint(1, 4)):
            if rng.random() < 0.5:
                s = rng.choice(['$(CC) -o x', '${prefix}/lib', 'plain',
                                '$(A)$(B)', '${A}-$(C)', '$(MISSING)',
                                '$(CC', '$$(CC)', '$(lower_ok)', ''])
                vars_ = ['CC', 's:gcc', 'prefix', 's:/usr', 'A', 's:$(C)',
                         'C', 's:c', 'B', 's:b', 'lower_ok', 's:yes']
                ops.append(('expand_makefile_vars', s) + tuple(
                    vars_[:2 * rng.randint(0, 6)]))
            else:
                s = rng.choice(['{base}/lib', '{a}{b}', 'x', '{home}',
                                '{base}-{nope}', '{n}', '{{lit}}',
                                '{HOME}/y', '{MYENV}', '{a!r}', '{n:03}'])
                vars_ = ['base', 's:/b', 'a', 's:A', 'b', 's:B', 'n', 'i:7']
                ops.append(('subst_vars', s) + tuple(
                    vars_[:2 * rng.randint(0, 4)]))
    return ops


# none of these exist on a test host (realpath reads the file system)
POSIX_PREFIXES = ['/opt/py', '/opt/py/venv', '/srv/x/../py', '/opt/usr',
                  '/pyroot']
NT_PREFIXES = ['C:\\Py312', 'C:\\Py312\\venv', 'D:/py/x/..', 'C:\\Base']
VERSIONS = [('3.12.13 (main, Jul 18 2026, 17:02:19) [GCC 13.2.0]', 3, 12),
            ('3.12.0 (tags/v3.12.0:0fb18b0, Oct  2 2023, 13:03:39) '
             '[MSC v.1935 64 bit (AMD64)]', 3, 12),
            ('3.12.1 (main) [MSC v.1937 64 bit (ARM64)]', 3, 12),
            ('3.11.4 (main) [MSC v.1934 32 bit (Intel)]', 3, 11),
            ('3.12.2 (main) [MSC v.1937 32 bit (ARM)]', 3, 12),
            ('3.9.18 (main) [Clang 15.0.0 ]', 3, 9)]
UNAMES = [('Linux', 'h', '6.1.0', '#1 SMP', 'x86_64'),
          ('Linux', 'h', '6.1.0', '#1', 'aarch64'),
          ('SunOS', 'h', '5.11', 'v', 'i86pc'),
          ('SunOS', 'h', '4.1.3', 'v', 'sun4c'),
          ('CYGWIN_NT-10.0', 'h', '3.4.9(0.341/5/3)', 'x', 'x86_64'),
          ('CYGWIN_NT-10.0', 'h', 'abc', 'x', 'x86_64'),
          ('FreeBSD', 'h', '14.0-RELEASE', 'x', 'amd64'),
          ('Linux', 'h', 'x', 'y', 'Power Macintosh'),
          ('Linux/GNU', 'h', 'x', 'y', 'arm/v7'),
          ('OpenBSD', 'h', '7.4', 'x', 'amd64'), ('', '', '', '', '')]


def build_vars(rng, osname):
    pairs = []
    for k, vals in [('prefix', ['s:/usr', 's:/opt/build']),
                    ('exec_prefix', ['s:/usr']),
                    ('srcdir', ['s:.', 's:..', 's:/src/cpython']),
                    ('LIBDIR', ['s:/usr/lib']), ('CC', ['s:gcc -pthread']),
                    ('SIZEOF_VOID_P', ['i:8', 'i:4']),
                    ('EXT_SUFFIX', ['s:.cpython-312-x86_64-linux-gnu.so']),
                    ('MACOSX_DEPLOYMENT_TARGET', ['s:10.9']),
                    ('base', ['s:/build/base']),
                    ('userbase', ['s:/build/ub']),
                    ('platlibdir', ['s:lib64']),
                    ('LDSHARED', ['s:gcc -shared'])]:
        if rng.random() < 0.5:
            pairs += [k, rng.choice(vals)]
    return pairs


MORE_LINES = [
    'CC=\u00a0gcc\u3000', 'AB\u2003=\u2003wide\u2009', 'NUM=\u0664\u0662',
    'NUM2=\u00a07\x85', 'NB=\u20285', 'E=\u00e9 ', 'SUP=\u00b2']
MORE_FORMATS = [
    '{n:x}', '{n:#o}', '{n:b}', '{n:c}', '{n:e}', '{n:.2f}', '{n:%}',
    '{n:g}', '{n:n}', '{n:08,}', '{n:010_x}', '{n:+z}', '{n:{b}}',
    '{a:{n}}', '{a:>{n}}|', '{a:{b:{n}}}', '{a[0]}', '{a[9]}', '{a[x]}',
    '{n[0]}', '{n.real}', '{n.imag:>4}', '{a.nope}', '{n.nope}', '{a.}',
    '{a[]}', '{a[0}', '{a[0]x}', '{a!x}', '{u!a}', '{u!r:>9}', '{u:*^9}',
    '{n:s}', '{a:d}', '{a:=9}', '{a:+}', '{none}', '{none:>9}', '{n!s:>5}',
    '{a[0].nope}', '{n:,_}', '{n:.3}', '{n:q}', '{n:12q}', '{0}', '{}',
    '{a[!]}', '{a[:]}']


def case_more(rng):
    ops = []
    lines = [rng.choice(MORE_LINES + MK_LINES) for _ in range(6)]
    ops.append(('mkfile', 'Makefile', '\n'.join(lines)))
    ops.append(('parse_makefile', 'Makefile', '1', NONE))
    for s in rng.sample(MORE_FORMATS, 6):
        ops.append(('subst_vars', s, 'a', 's:A', 'b', 's:3', 'n',
                    rng.choice(['i:7', 'i:-1234567', 'i:0', 'i:65',
                                'i:%d' % 10 ** 25]),
                    'u', 's:\u00e9\u4e2d', 'none', NONE))
    return ops


def case_env(rng, posix_build=False):
    ops = []
    nt = (not posix_build) and rng.random() < 0.35
    osname = 'nt' if nt else 'posix'
    ops.append(('set', 'osname', osname))
    prefixes = NT_PREFIXES if nt else POSIX_PREFIXES
    prefix = rng.choice(prefixes)
    base = prefix if rng.random() < 0.6 else rng.choice(prefixes)
    for name, val in [('prefix', prefix), ('base_prefix', base),
                      ('exec_prefix', prefix if rng.random() < 0.8 else
                       rng.choice(prefixes)),
                      ('base_exec_prefix', base)]:
        ops.append(('set', 'sys', name, val))
    if nt:
        exe = rng.choice([prefix + '\\python.exe',
                          base + '\\PCbuild\\amd64\\python.exe', '',
                          'C:\\Other\\py.exe'])
    elif posix_build:
        exe = '<root>/build/python'
    else:
        exe = rng.choice([prefix.rstrip('/') + '/pybin/python3', '',
                          '/opt/other/bin/python'])
    ops.append(('set', 'sys', 'executable', exe))
    ops.append(('set', 'cwd', 'C:\\cwd' if nt else '/opt/cwd'))
    ops.append(('set', 'sys', 'platlibdir',
                rng.choice(['DLLs'] if nt else ['lib', 'lib64'])))
    if nt:
        ops.append(('set', 'sys', 'abiflags', NONE))
        ops.append(('set', 'sys', 'winver',
                    rng.choice(['3.12', '3.12-32', NONE])))
        ops.append(('set', 'sys', '_vpath', rng.choice(['..\\..', ''])))
        ops.append(('set', 'extsuffixes') + rng.choice(
            [('.cp312-win_amd64.pyd', '.pyd'), ('',)]))
    else:
        ops.append(('set', 'sys', 'abiflags', rng.choice(['', 'd'])))
        ops.append(('set', 'sys', 'winver', NONE))
        ops.append(('set', 'sys', '_vpath', NONE))
    ops.append(('set', 'sys', '_home', rng.choice(
        [NONE, NONE, NONE, 'C:\\Home' if nt else '/opt/home'])))
    v = rng.choice(VERSIONS)
    ops.append(('set', 'version', v[0], str(v[1]), str(v[2])))
    ma = rng.choice([NONE, 'x86_64-linux-gnu', '']) if not nt else NONE
    ops.append(('set', 'multiarch', ma))
    plat = 'win32' if nt else rng.choice(['linux', 'linux', 'emscripten',
                                          'freebsd14', 'sunos5', 'cygwin'])
    ops.append(('set', 'sys', 'platform', plat))
    if nt or rng.random() < 0.1:
        ops.append(('set', 'uname', NONE))
    else:
        ops.append(('set', 'uname') + rng.choice(UNAMES))
    # environment
    if nt:
        for name, vals in [('APPDATA', ['C:\\Users\\u\\AppData\\Roaming']),
                           ('USERPROFILE', ['C:\\Users\\u']),
                           ('HOMEDRIVE', ['C:']), ('HOMEPATH', ['\\Users\\h'])]:
            if rng.random() < 0.5:
                ops.append(('set', 'env', name, rng.choice(vals)))
    else:
        ops.append(('set', 'env', 'HOME', rng.choice(['/home/u', '/', ''])))
    for name, vals in [('PYTHONUSERBASE', ['/opt/ub', '~/ub', 'C:\\ub']),
                       ('_PYTHON_HOST_PLATFORM', ['linux-armv7l']),
                       ('_PYTHON_PROJECT_BASE', ['/opt/pb', 'C:\\pb']),
                       ('_PYTHON_SYSCONFIGDATA_NAME', ['_sysconfigdata_x'])]:
        if rng.random() < 0.12:
            ops.append(('set', 'env', name, rng.choice(vals)))
    # the build-time vars module
    abif = [o for o in ops if o[:3] == ('set', 'sys', 'abiflags')][-1][3]
    names = ['_sysconfigdata_x']
    if abif != NONE:
        names.append('_sysconfigdata_%s_%s_%s' % (
            abif, plat, '' if ma in (NONE, '') else ma))
    if not nt and rng.random() < 0.9:
        ops.append(('set', 'buildvars', rng.choice(names)) +
                   tuple(build_vars(rng, osname)))
    if posix_build:
        for fn in rng.sample(['Setup', 'Setup.local'], rng.randint(1, 2)):
            ops.append(('mkfile', 'build/Modules/' + fn, '# setup\n'))
    ops.append(('reload',))
    calls = ['scheme_names', 'path_names', 'default_scheme',
             'preferred_scheme', 'paths', 'paths', 'paths', 'path', 'path',
             'config_vars', 'config_vars', 'config_var', 'platform',
             'platform', 'python_version', 'makefile_filename',
             'config_h_filename', 'is_python_build', 'sysconfigdata_name',
             'userbase', 'set_prefix']
    schemes = ['posix_prefix', 'posix_home', 'nt', 'posix_venv', 'nt_venv',
               'venv', 'nt_user', 'posix_user', 'osx_framework_user',
               'bogus']
    for _ in range(rng.randint(3, 9)):
        c = rng.choice(calls)
        if c == 'preferred_scheme':
            ops.append((c, rng.choice(['prefix', 'home', 'user', 'other'])))
        elif c == 'paths':
            sch = rng.choice([NONE, NONE] + schemes)
            vars_ = (NONE,)
            if rng.random() < 0.3:
                vars_ = tuple(rng.choice([
                    ['base', 's:/v/base'], ['userbase', 's:/v/ub'],
                    ['platlibdir', 's:lib32', 'abiflags', 's:m'],
                    ['installed_base', 'i:5']]))
            ops.append(('paths', sch, rng.choice('110')) + vars_)
        elif c == 'path':
            ops.append(('path', rng.choice(['stdlib', 'purelib', 'scripts',
                                            'data', 'include', 'headers',
                                            'platinclude', 'nope']),
                        rng.choice([NONE, NONE] + schemes), NONE))
        elif c == 'config_vars':
            if rng.random() < 0.5:
                ops.append(('config_vars',))
            else:
                ops.append(('config_vars',) + tuple(rng.sample(
                    ['prefix', 'srcdir', 'userbase', 'CC', 'nope', 'VERSION',
                     'EXT_SUFFIX', 'py_version_nodot_plat', 'LIBDEST',
                     'BINDIR', 'projectbase'], rng.randint(1, 3))))
        elif c == 'config_var':
            ops.append(('config_var', rng.choice(
                ['prefix', 'srcdir', 'userbase', 'SIZEOF_VOID_P', 'nope',
                 'abiflags', 'platlibdir', 'TZPATH', 'VPATH', 'EXE',
                 'INCLUDEPY'])))
        elif c == 'set_prefix':
            # a later venv activation: sys.prefix changes after init
            ops.append(('set', 'sys', 'prefix', rng.choice(prefixes)))
        else:
            ops.append((c,))
    return ops


class Hang(BaseException):
    pass


def on_alarm(signum, frame):
    raise Hang


def main():
    rng = random.Random(20261225)
    gens = [('parse', 350), ('env', 500), ('build', 50), ('more', 200)]
    cases = []
    hung = 0
    signal.signal(signal.SIGALRM, on_alarm)
    try:
        for fam, n in gens:
            for _ in range(n):
                restore()
                shutil.rmtree(ROOT, ignore_errors=True)
                os.makedirs(ROOT)
                os.environ = {}
                if fam == 'parse':
                    ops = case_parse(rng)
                elif fam == 'more':
                    ops = case_more(rng)
                else:
                    ops = case_env(rng, posix_build=fam == 'build')
                ops = [('reset', 'U' if fam == 'build' else 'P')] + ops
                s = Session()
                # CPython's _parse_makefile and expand_makefile_vars never
                # return on a reference cycle; drop such cases
                signal.alarm(2)
                try:
                    res = [s.run(op) for op in ops]
                except Hang:
                    hung += 1
                    continue
                finally:
                    signal.alarm(0)
                cases.append((ops, res))
    finally:
        restore()
    shutil.rmtree(ROOT, ignore_errors=True)
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/sysconfig_goldens.py from CPython %s '
                'sysconfig. Do not edit.\n'
                '  Ops joined by #2, fields by #1; results likewise. }\n\n'
                % REAL_SYS['version'].split()[0])
        f.write('const\n  ScGoldenCount = %d;\n' % len(cases))
        f.write('  ScGoldenOps: array[0..%d] of string = (\n' %
                (len(cases) - 1))
        f.write(',\n'.join('    ' + lit('\x02'.join(
            '\x01'.join(op) for op in c[0])) for c in cases) + ');\n')
        f.write('  ScGoldenExpected: array[0..%d] of string = (\n' %
                (len(cases) - 1))
        f.write(',\n'.join('    ' + lit('\x02'.join(c[1]))
                           for c in cases) + ');\n')
    nerr = sum(r.startswith('ERR') for c in cases for r in c[1])
    print(len(cases), 'cases', nerr, 'error results', hung, 'hung dropped')


def lit(s):
    b = s.encode('utf-8', 'surrogatepass')
    if not b:
        return "''"
    parts = []
    for i in range(0, len(b), 200):
        chunk = b[i:i + 200]
        out, inq = [], False
        for ch in chunk:
            if 32 <= ch < 127:
                if not inq:
                    out.append("'")
                    inq = True
                out.append("''" if ch == 39 else chr(ch))
            else:
                if inq:
                    out.append("'")
                    inq = False
                out.append('#%d' % ch)
        if inq:
            out.append("'")
        parts.append(''.join(out))
    return ' +\n    '.join(parts)


if __name__ == '__main__':
    main()
