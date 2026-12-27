"""Record CPython platform behaviour for the Platform unit.

Run with CPython 3.12 (the checked-in .inc was made with 3.12.13):

    python3.12 src/platform_goldens.py

Writes units/fpc/Platform/platform_goldens.inc. Each case is a script
of ops run in /tmp/plgold. Most of platform.py reads the host (os.uname,
sys.version, subprocess output, the registry, files under /etc); the
cases replace every one of those sources with a scripted value, the way
the Pascal unit's hook variables do, so the goldens do not depend on
the host:

  sys.platform / sys.executable / sys.version / sys._git
  os.uname (absent: the AttributeError path CPython takes on Windows)
  os.confstr('CS_GNU_LIBC_VERSION'), os.environ, socket.gethostname
  subprocess.check_output ('ver', 'uname -p', 'file -b ...')
  sys.getwindowsversion and the winreg module (absent off Windows)
  the SystemVersion.plist path of _mac_ver_xml (the constant in the
  function's code object is pointed at a fixture file)
  platform._os_release_candidates

_wmi is absent on Linux, so platform._wmi_query raises OSError('not
supported'); the cases with a 'wmi' op put the _wmi_query of Windows in its
place, compiled from platform.py's own source, over a scripted
_wmi.exec_query. Ops are joined by #2, an op's fields by #1,
and the expected value is the #2-joined list of results: 'ok', the
repr() of the value, or 'ERR <exception name> <message>'. Paths under
the case root print as '<root>/...'. Every case starts from the same
state: sys.platform 'linux', sys.executable '', a fixed sys.version,
sys._git ('CPython', '', ''), no os.uname, node 'host', no confstr
value, no commands, an empty environment, no getwindowsversion or
winreg, and plist and os-release paths that do not exist.

The first op, 'reset', carries 'P' when the case runs the same on
every host; cases that make symlinks are 'U' (POSIX only).
"""

import ast
import os
import plistlib
import random
import shutil
import socket
import subprocess
import sys
import types

import platform

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'Platform', 'platform_goldens.inc')

ROOT = '/tmp/plgold'
NONE = '\x06'

REAL = dict(platform=sys.platform, executable=sys.executable,
            version=sys.version, git=getattr(sys, '_git', None),
            uname=os.uname, confstr=os.confstr, environ=os.environ,
            gethostname=socket.gethostname,
            check_output=subprocess.check_output)
NO_WMI = platform._wmi_query
MAC_CODE = platform._mac_ver_xml.__code__
PLIST = '/System/Library/CoreServices/SystemVersion.plist'


def windows_wmi_query(exec_query):
    """platform.py's _wmi_query for a system that has _wmi"""
    with open(platform.__file__, encoding='utf-8') as f:
        tree = ast.parse(f.read())
    for node in tree.body:
        if (isinstance(node, ast.Try) and
                isinstance(node.body[0], ast.Import) and
                node.body[0].names[0].name == '_wmi'):
            space = {'_wmi': types.SimpleNamespace(exec_query=exec_query)}
            exec(compile(ast.Module(node.orelse, []), 'platform.py',
                         'exec'), space)
            return space['_wmi_query']
    raise ValueError('no _wmi_query')


def unhx(s):
    if s.startswith('R'):
        n, _, seed = s[1:].partition(':')
        seed = bytes.fromhex(seed)
        n = int(n)
        return (seed * (n // len(seed) + 1))[:n]
    return bytes.fromhex(s)


def rel(s):
    if isinstance(s, str):
        return s.replace(ROOT, '<root>')
    return s


def filler(seed, n):
    """n pseudo-random bytes (an LCG the Pascal test repeats)"""
    x = seed
    out = bytearray()
    for _ in range(n):
        x = (x * 1103515245 + 12345) % 2147483648
        out.append((x >> 16) & 255)
    return bytes(out)


def blob(spec):
    """'G<seed>:<n>' filler and hex tokens joined by ',' """
    out = []
    for part in spec.split(','):
        if part.startswith('G'):
            seed, _, n = part[1:].partition(':')
            out.append(filler(int(seed), int(n)))
        else:
            out.append(bytes.fromhex(part))
    return b''.join(out)


class FakeWinVer(tuple):
    pass


FIXED_VERSION = '3.12.13 (main, Jul 18 2026, 17:02:19) [Clang 22.1.3 ]'


class Session:
    def __init__(self):
        # the state every case starts from
        sys.platform = 'linux'
        sys.executable = ''
        sys.version = FIXED_VERSION
        sys._git = ('CPython', '', '')
        consts = tuple(os.path.join(ROOT, 'none', 'SystemVersion.plist')
                       if c == PLIST else c for c in MAC_CODE.co_consts)
        platform._mac_ver_xml.__code__ = MAC_CODE.replace(co_consts=consts)
        platform._os_release_candidates = (
            os.path.join(ROOT, 'etc-os-release'),
            os.path.join(ROOT, 'usr-lib-os-release'))
        self.uname = None
        self.node = 'host'
        self.confstr = None
        self.cmds = {}
        self.calls = []
        self.environ = {}
        self.winver = None
        self.winreg = None
        self.wmi = None
        self.apply()

    # -- the scripted sources -----------------------------------------
    def apply(self):
        s = self
        platform._wmi_query = NO_WMI
        if s.wmi is not None:
            def exec_query(query):
                if query not in s.wmi:
                    raise OSError(22, 'no answer')
                return s.wmi[query].replace('|', '\0')
            platform._wmi_query = windows_wmi_query(exec_query)
        if s.uname is None:
            if hasattr(os, 'uname'):
                del os.uname
        else:
            os.uname = lambda: os.uname_result(tuple(s.uname))

        def confstr(name):
            if s.confstr is None:
                raise ValueError('unrecognized configuration name')
            return s.confstr
        os.confstr = confstr
        os.environ = dict(s.environ)

        def gethostname():
            if s.node is None:
                raise OSError('no host name')
            return s.node
        socket.gethostname = gethostname

        def check_output(cmd, **kw):
            if isinstance(cmd, str):
                key = cmd
            else:
                key = ' '.join(cmd[:2])
            if key not in s.cmds:
                raise FileNotFoundError(2, 'No such file')
            out = s.cmds[key]
            if out is None:
                raise subprocess.CalledProcessError(1, cmd)
            if key == 'file -b':
                out = out.replace('{base}', os.path.basename(cmd[2]))
            if kw.get('text'):
                return out
            return out.encode('latin-1')
        subprocess.check_output = check_output
        if s.winver is None:
            if hasattr(sys, 'getwindowsversion'):
                del sys.getwindowsversion
        else:
            w = s.winver

            def getwindowsversion():
                v = FakeWinVer((w['major'], w['minor'], w['build'], 2, ''))
                v.major, v.minor, v.build = w['major'], w['minor'], w['build']
                v.product_type = w['product_type']
                v.platform_version = w['platform_version']
                v.service_pack_major = w['sp']
                return v
            sys.getwindowsversion = getwindowsversion
        if s.winreg is None:
            sys.modules['winreg'] = None
            sys.modules['_winreg'] = None
        else:
            vals = s.winreg
            mod = types.ModuleType('winreg')
            mod.HKEY_LOCAL_MACHINE = 0x80000002

            class Key:
                def __enter__(self):
                    return self

                def __exit__(self, *a):
                    return False

            def OpenKeyEx(root, sub):
                if '__nokey__' in vals:
                    raise OSError(2, 'The system cannot find the file')
                return Key()

            def QueryValueEx(key, name):
                if name not in vals:
                    raise OSError(2, 'The system cannot find the file')
                return vals[name], 1
            mod.OpenKeyEx = OpenKeyEx
            mod.QueryValueEx = QueryValueEx
            sys.modules['winreg'] = mod

    def clear(self):
        platform._uname_cache = None
        platform._platform_cache.clear()
        platform._sys_version_cache.clear()
        platform._os_release_cache = None

    def run(self, op):
        try:
            r = self.do(op)
        except Exception as e:  # noqa: BLE001
            r = 'ERR %s %s' % (type(e).__name__, rel(str(e)))
        return r

    def do(self, op):
        k, a = op[0], op[1:]
        if k == 'reset':
            self.clear()
            return 'ok'
        if k == 'clear':
            self.clear()
            return 'ok'
        if k == 'mkfile':
            with open(os.path.join(ROOT, a[0]), 'wb') as f:
                f.write(blob(a[1]))
            return 'ok'
        if k == 'symlink':
            os.symlink(a[1], os.path.join(ROOT, a[0]))
            return 'ok'
        if k == 'set':
            return self.set(a)
        return rel(repr(self.call(k, a)))

    def set(self, a):
        key = a[0]
        v = a[1:]
        if key == 'platform':
            sys.platform = v[0]
        elif key == 'executable':
            sys.executable = '' if v[0] == '' else os.path.join(ROOT, v[0])
        elif key == 'version':
            sys.version = v[0]
        elif key == 'git':
            if v[0] == NONE:
                if hasattr(sys, '_git'):
                    del sys._git
            else:
                sys._git = ('CPython', v[0], v[1])
        elif key == 'uname':
            self.uname = None if v[0] == NONE else list(v)
        elif key == 'node':
            self.node = None if v[0] == NONE else v[0]
        elif key == 'confstr':
            self.confstr = None if v[0] == NONE else v[0]
        elif key == 'cmd':
            if v[1] == '\x07':
                self.cmds.pop(v[0], None)
            else:
                self.cmds[v[0]] = None if v[1] == NONE else v[1]
        elif key == 'env':
            if v[1] == NONE:
                self.environ.pop(v[0], None)
            else:
                self.environ[v[0]] = v[1]
        elif key == 'winver':
            if v[0] == NONE:
                self.winver = None
            else:
                n = [int(x) for x in v]
                self.winver = dict(major=n[0], minor=n[1], build=n[2],
                                   product_type=n[3],
                                   platform_version=tuple(n[4:7]),
                                   sp=n[7])
        elif key == 'wmi':
            self.wmi = self.wmi or {}
            if v:
                self.wmi[v[0]] = v[1]
        elif key == 'winreg':
            self.winreg = None if v[0] == NONE else {}
        elif key == 'winregval':
            if v[1] == NONE:
                self.winreg.pop(v[0], None)
            else:
                self.winreg[v[0]] = v[1]
        elif key == 'plist':
            path = os.path.join(ROOT, 'SystemVersion.plist')
            consts = tuple(path if c == PLIST else c
                           for c in MAC_CODE.co_consts)
            platform._mac_ver_xml.__code__ = MAC_CODE.replace(
                co_consts=consts)
            if v[0] == NONE:
                if os.path.exists(path):
                    os.remove(path)
            else:
                d = {'ProductName': 'macOS'}
                if v[0] != '\x07':
                    d['ProductVersion'] = v[0]
                with open(path, 'wb') as f:
                    plistlib.dump(d, f)
        elif key == 'osrel':
            platform._os_release_candidates = tuple(
                os.path.join(ROOT, x) for x in v)
        else:
            raise KeyError(key)
        self.apply()
        return 'ok'

    def call(self, k, a):
        def o(x, d=''):
            return d if x == NONE else x
        P = platform
        if k == 'cv':
            return P._comparable_version(a[0])
        if k == 'libc':
            kw = {}
            if a[0] != NONE:
                kw['executable'] = '' if a[0] == '' else \
                    os.path.join(ROOT, a[0])
            if a[1] != NONE:
                kw['lib'] = a[1]
            if a[2] != NONE:
                kw['version'] = a[2]
            if a[3] != NONE:
                kw['chunksize'] = int(a[3])
            return P.libc_ver(**kw)
        if k == 'norm':
            return P._norm_version(a[0], o(a[1]))
        if k == 'syscmdver':
            if a[3] == NONE:
                return P._syscmd_ver(a[0], a[1], a[2])
            return P._syscmd_ver(a[0], a[1], a[2], tuple(a[3:]))
        if k == 'win32ver':
            return P.win32_ver(*a)
        if k == 'edition':
            return P.win32_edition()
        if k == 'iot':
            return P.win32_is_iot()
        if k == 'macver':
            return P.mac_ver(a[0], tuple(a[1:4]), a[4])
        if k == 'javaver':
            return P.java_ver(a[0], a[1], tuple(a[2:5]), tuple(a[5:8]))
        if k == 'alias':
            return P.system_alias(*a)
        if k == 'plat':
            return P._platform(*a)
        if k == 'follow':
            return rel(P._follow_symlinks(os.path.join(ROOT, a[0])))
        if k == 'syscmdfile':
            return P._syscmd_file(os.path.join(ROOT, a[0]), a[1])
        if k == 'arch':
            exe = sys.executable if a[0] == NONE else \
                ('' if a[0] == '' else os.path.join(ROOT, a[0]))
            return P.architecture(exe, a[1], a[2])
        if k == 'uname':
            return tuple(P.uname())
        if k in ('system', 'node', 'release', 'version', 'machine',
                 'processor', 'python_implementation', 'python_version',
                 'python_version_tuple', 'python_branch', 'python_revision',
                 'python_build', 'python_compiler', 'freedesktop_os_release'):
            return getattr(P, k)()
        if k == 'sysversion':
            return P._sys_version(None if a[0] == NONE else a[0])
        if k == 'platform':
            return P.platform(a[0] == '1', a[1] == '1')
        if k == 'osrelparse':
            return P._parse_os_release(list(a))
        raise KeyError(k)


def restore():
    sys.platform = REAL['platform']
    sys.executable = REAL['executable']
    sys.version = REAL['version']
    if REAL['git'] is not None:
        sys._git = REAL['git']
    os.uname = REAL['uname']
    os.confstr = REAL['confstr']
    os.environ = REAL['environ']
    socket.gethostname = REAL['gethostname']
    subprocess.check_output = REAL['check_output']
    sys.modules.pop('winreg', None)
    sys.modules.pop('_winreg', None)
    platform._mac_ver_xml.__code__ = MAC_CODE
    platform._wmi_query = NO_WMI


# -- picking ops --------------------------------------------------------

VERS = ['1.2.3', '2.28', '1.2rc3-pl4', '10.0.19041', '5.00.2195', 'a.b',
        '', '1..2', '3.x', '1.2a1', '0.9-beta', '1.0_dev', '007.08', ' 3',
        '+4.5', '1_0.2', '4.dev3', 'RC1', '2.3.4.5', '2.17', '2.9', '2.10',
        '1.0b2', '1.0c1', '1.0p1', '6.1.7601', '10.0.22631.4317', '-1.2',
        '1.2.', '.5', 'dev', '3.12.13']
WORDS = ['Linux', 'Darwin', 'SunOS', 'win32', 'win16', 'Windows',
         'Microsoft', 'OpenVMS', 'java1.8', 'FreeBSD', 'unknown', '',
         'Java', 'AIX', 'Solaris']
RELS = ['5.8', '5.10', '4.1.3', '6.2', '10', 'x.y', '', '5', '4', 'NT',
        '0', '6.0', '22.04', '24.1.0', 'unknown', '7', 'Windows', 'Vista',
        '11', '5.15.0-91-generic', 'a5']
MACH = ['x86_64', 'aarch64', 'arm64', 'AMD64', 'i686', '', 'unknown',
        'ppc', 'Power Macintosh', 'sun4u']
SYSVERS = [
    '3.12.13 (main, Jul 18 2026, 17:02:19) [Clang 22.1.3 ]',
    '3.12.0 (main, Oct  2 2023, 12:00:00) [GCC 13.2.0]',
    '3.11.4 (tags/v3.11.4:d2340ef, Jun  7 2023, 05:45:37) '
    '[MSC v.1934 64 bit (AMD64)]',
    '2.7.18 (default, Apr 20 2020, 00:00:00) \n[GCC 9.3.0]',
    '3.10 (default) [GCC]',
    '3.9.1+ (heads/3.9:abc, Jan  1 2021) [GCC 10]',
    '3.8.10 (#1, May 26 2021, 14:05:08) [GCC 9.4.0]',
    '3.12.1 (main, Dec  8 2023, 05:40:51) [GCC 11.4.0]',
    '2.7.13 (5.8.0+dfsg-2, Jun 16 2017, 09:12:34)\n'
    '[PyPy 5.8.0 with GCC 6.3.0 20170516]',
    '3.10.12 (af44d0b8114cb82c40a07bb9ee9c1ca8a1b3688c, Jun 15 2023, '
    '15:42:22)\n[PyPy 7.3.12 with GCC 10.2.1 20210130]',
    'PyPy garbage', 'not a version', '', '3.12.0 [GCC]',
    '3.12.0 (main) [GCC 13',
    '3.12.0 (main, Oct  2 2023) [GCC 13]',
    '3.13.0a1+ (heads/main-dirty:abcdef, Jan 1 2024, 1:2:3) [Clang 15]',
    '2.5 (r25:51908, Sep 19 2006, 09:52:17) [MSC v.1310 32 bit (Intel)]',
    '1.2.3 (#12, 2009) [Free Pascal 3.2.2]',
    '3.2.2 (default) [Free Pascal 3.2.2]',
]
OSREL_LINES = ['NAME="Ubuntu"', "ID=ubuntu", 'PRETTY_NAME="Ubuntu 24.04 LTS"',
               'VERSION_ID="24.04"', "NAME='Fedora Linux'",
               'ID_LIKE="rhel fedora"', '# comment', '', 'BAD LINE',
               'X=unquoted value', 'Y="mismatch\'', 'Z="esc \\"q\\" \\$x \\`y\\\\"',
               'W=\'it\\\'s\'', 'lower_case=1', 'V="a=b"', '=nokey',
               'NAME=Debian\n', 'ID="x"y"', 'HOME_URL="https://x.org/"',
               'Q="\\n"', 'VARIANT=""']
FILE_OUT = ['ELF 64-bit LSB executable, x86-64, {base}',
            'ELF 32-bit LSB shared object, ARM',
            'PE32+ executable (console) x86-64, for MS Windows',
            'PE32 executable for something',
            'COFF executable not stripped', 'MS-DOS executable',
            'Mach-O 64-bit executable arm64', 'ASCII text',
            'a.out executable', '', 'ELF 64-bit LSB pie executable']
VER_OUT = ['Microsoft Windows [Version 10.0.22631.4317]',
           'Microsoft Windows XP [Version 5.1.2600]',
           'Microsoft Windows 2000 [Version 5.00.2195]',
           '\nMicrosoft Windows [Version 6.0.6002]\n',
           'Windows 95. [Version 4.00.950.]', 'garbage',
           'Microsoft Windows [Versión 10.0.19045.3803]']


def hexs(b):
    return b.hex()


def libc_blob(rng):
    toks = [b'__libc_init', b'GLIBC_2.2.5', b'GLIBC_2.17', b'GLIBC_2.34',
            b'GLIBC_2.9', b'GLIBC_2.10', b'libc.so.6', b'libc.so',
            b'libc_r.so.1.2', b'libc_pthread.so.7', b'libc.so.6.1',
            b'GLIBC_', b'libc', b'GLIBC_PRIVATE', b'libc.so.5.4.46',
            b'xlibc.so.2', b'GLIBC_2.3.4.5']
    parts = []
    for _ in range(rng.randint(0, 6)):
        n = rng.choice([0, 3, 20, 200, 1500, 17000])
        if n:
            parts.append('G%d:%d' % (rng.randrange(2 ** 31), n))
        parts.append(rng.choice(toks).hex())
    parts.append('G%d:%d' % (rng.randrange(2 ** 31), rng.randint(1, 50)))
    return ','.join(parts)


def case_pure(rng):
    ops = []
    for _ in range(rng.randint(3, 10)):
        r = rng.random()
        if r < 0.15:
            ops.append(('cv', rng.choice(VERS)))
        elif r < 0.3:
            ops.append(('norm', rng.choice(VERS),
                        rng.choice([NONE, '', '1', '7601', 'x', '05'])))
        elif r < 0.45:
            ops.append(('alias', rng.choice(WORDS), rng.choice(RELS),
                        rng.choice(RELS)))
        elif r < 0.6:
            args = [rng.choice(WORDS + RELS + MACH + [
                ' a b ', 'x/y\\z', 'c:d;e"f(g)h', '--', '-', 'with', ' ',
                'unknown-unknown', 'glibc2.39', 'a--b'])
                for _ in range(rng.randint(0, 6))]
            ops.append(('plat',) + tuple(args))
        elif r < 0.75:
            if rng.random() < 0.3:
                ops.append(('set', 'platform', rng.choice(
                    ['linux', 'java1.8', 'win32', 'darwin'])))
            if rng.random() < 0.3:
                g = rng.choice([None, ('main', 'abc123'), ('', '')])
                ops.append(('set', 'git') + ((NONE,) if g is None else g))
            if rng.random() < 0.5:
                ops.append(('sysversion', rng.choice(SYSVERS)))
            else:
                ops.append(('set', 'version', rng.choice(SYSVERS)))
                ops.append(('clear',))
                ops.append((rng.choice(['python_implementation',
                                        'python_version',
                                        'python_version_tuple',
                                        'python_branch', 'python_revision',
                                        'python_build', 'python_compiler',
                                        'sysversion']),) +
                           ((NONE,) if False else ()))
                if ops[-1][0] == 'sysversion':
                    ops[-1] = ('sysversion', NONE)
        else:
            lines = [rng.choice(OSREL_LINES) for _ in
                     range(rng.randint(0, 6))]
            ops.append(('osrelparse',) + tuple(lines))
    return ops


def case_libc(rng):
    ops = []
    for i in range(rng.randint(1, 3)):
        ops.append(('mkfile', 'exe%d' % i, libc_blob(rng)))
    ops.append(('set', 'executable', 'exe0'))
    for _ in range(rng.randint(1, 5)):
        r = rng.random()
        if r < 0.15:
            ops.append(('set', 'confstr', rng.choice(
                [NONE, 'glibc 2.39', 'glibc', 'musl 1.2 x', '', 'a  b'])))
        if r < 0.25:
            ops.append(('set', 'executable', rng.choice(['exe0', ''])))
        exe = rng.choice(['exe0', 'exe0', 'exe1', '', NONE]) \
            if i else rng.choice(['exe0', '', NONE])
        if exe == 'exe1' and i == 0:
            exe = 'exe0'
        ops.append(('libc', exe, rng.choice([NONE, NONE, 'libc', 'glibc']),
                    rng.choice([NONE, NONE, '2.1', '9', '']),
                    rng.choice([NONE, '16', '100', '1000', '1500', '3'])))
    return ops


def case_env(rng):
    ops = []
    plat = rng.choice(['linux', 'win32', 'darwin', 'java1.8', 'win16',
                       'OpenVMS', 'dos'])
    ops.append(('set', 'platform', plat))
    if rng.random() < 0.6:
        ops.append(('set', 'uname', rng.choice(WORDS[:-1] + ['Linux'] * 3),
                    rng.choice(['host', 'h.example', '', 'unknown']),
                    rng.choice(RELS), rng.choice(
                        ['#1 SMP', '10.0.19045', '', 'Darwin Kernel']),
                    rng.choice(MACH)))
        if rng.random() < 0.15:
            ops[-1] = ('set', 'uname', '', '', '', '', '')
    if rng.random() < 0.2:
        ops.append(('set', 'node', rng.choice([NONE, 'box', ''])))
    for key in ('ver', 'cmd /c ver', 'uname -p', 'file -b'):
        if rng.random() < 0.5:
            if key == 'file -b':
                out = rng.choice(FILE_OUT + [NONE])
            elif key == 'uname -p':
                out = rng.choice(['x86_64\n', 'unknown\n', 'i386', '',
                                  ' arm \n', NONE])
            else:
                out = rng.choice(VER_OUT + [NONE])
            ops.append(('set', 'cmd', key, out))
    for name in ('PROCESSOR_ARCHITECTURE', 'PROCESSOR_ARCHITEW6432',
                 'PROCESSOR_IDENTIFIER'):
        if rng.random() < 0.35:
            ops.append(('set', 'env', name, rng.choice(
                ['AMD64', 'x86', 'ARM64', '', 'Intel64 Family 6, '
                 'GenuineIntel'])))
    if rng.random() < 0.4:
        v = rng.choice([(10, 0, 22631, 1), (10, 0, 20348, 3), (6, 1, 7601, 1),
                        (5, 1, 2600, 1), (6, 3, 9600, 2), (10, 0, 26100, 2),
                        (4, 0, 950, 1), (10, 0, 17763, 3), (10, 1, 0, 1)])
        pv = v[:3] if rng.random() < 0.8 else (v[0], v[1], v[2] + 1)
        ops.append(('set', 'winver') + tuple(str(x) for x in
                                             v + pv + (rng.choice([0, 1, 2]),)))
    if rng.random() < 0.4:
        ops.append(('set', 'winreg', 'on'))
        for name in ('EditionId', 'CurrentType', '__nokey__'):
            if rng.random() < 0.5:
                ops.append(('set', 'winregval', name, rng.choice(
                    ['Professional', 'IoTUAP', 'NanoServer',
                     'Multiprocessor Free', 'ServerStandard', ''])))
    if rng.random() < 0.3:
        ops.append(('set', 'plist', rng.choice([NONE, '14.5', '10.15.7',
                                                '\x07', ''])))
    if rng.random() < 0.3:
        ops.append(('set', 'confstr', rng.choice([NONE, 'glibc 2.39'])))
    ops.append(('mkfile', 'pyexe', libc_blob(rng)))
    ops.append(('set', 'executable', 'pyexe'))
    if rng.random() < 0.3:
        files = []
        for i in range(rng.randint(0, 2)):
            if rng.random() < 0.8:
                lines = [rng.choice(OSREL_LINES) for _ in
                         range(rng.randint(0, 5))]
                ops.append(('mkfile', 'osr%d' % i,
                            hexs('\n'.join(lines).encode()) or 'G1:0'))
            files.append('osr%d' % i)
        ops.append(('set', 'osrel') + tuple(files))
    calls = ['uname', 'system', 'node', 'release', 'version', 'machine',
             'processor', 'platform', 'platform', 'platform', 'win32ver',
             'edition', 'iot', 'macver', 'javaver', 'syscmdver', 'arch',
             'freedesktop_os_release', 'clear', 'syscmdfile']
    for _ in range(rng.randint(2, 7)):
        c = rng.choice(calls)
        if c == 'platform':
            ops.append(('platform', rng.choice('01'), rng.choice('01')))
        elif c == 'win32ver':
            ops.append(('win32ver', rng.choice(['', 'r']),
                        rng.choice(['', '1.2.3', 'x']),
                        rng.choice(['', 'Service Pack 3']),
                        rng.choice(['', 'pt'])))
        elif c == 'macver':
            ops.append(('macver', rng.choice(['', 'r']), '', rng.choice(
                ['', 'd']), '', rng.choice(['', 'm'])))
        elif c == 'javaver':
            ops.append(('javaver', 'r', '', 'a', '', '', 'b', '', ''))
        elif c == 'syscmdver':
            plats = rng.choice([(NONE,), ('linux',), ('win32', 'linux'),
                                ('darwin', 'dos')])
            ops.append(('syscmdver', rng.choice(['', 's']),
                        rng.choice(['', 'r']), rng.choice(['', 'v'])) + plats)
        elif c == 'arch':
            exe = rng.choice([NONE, '', 'pyexe', 'other'])
            ops.append(('arch', exe, rng.choice(['', '16bit']),
                        rng.choice(['', 'L'])))
        elif c == 'syscmdfile':
            ops.append(('syscmdfile', rng.choice(['pyexe', 'x y']),
                        rng.choice(['', 'dflt'])))
        else:
            ops.append((c,))
    return ops


def case_links(rng):
    ops = [('mkfile', 'real', 'G5:1'), ('set', 'executable', 'real')]
    ops.append(('symlink', 'l1', 'real'))
    ops.append(('symlink', 'l2', 'l1'))
    os_ = rng.choice(['sub', ''])
    if os_:
        ops.append(('symlink', 'l3', './l2'))
    ops.append(('set', 'platform', 'linux'))
    ops.append(('set', 'cmd', 'file -b', rng.choice(FILE_OUT)))
    for _ in range(rng.randint(1, 4)):
        t = rng.choice(['real', 'l1', 'l2', 'l3', 'missing'])
        if rng.random() < 0.5:
            ops.append(('follow', t))
        else:
            ops.append(('syscmdfile', t, rng.choice(['', 'd'])))
    return ops


WMI_OS = ('SELECT Version,ProductType,BuildType,ServicePackMajorVersion,'
          'ServicePackMinorVersion FROM Win32_OperatingSystem')
WMI_ARCH = 'SELECT Architecture FROM Win32_Processor'
WMI_CPU = 'SELECT Manufacturer,Caption FROM Win32_Processor'


def case_wmi(rng):
    ops = [('set', 'platform', 'win32')]
    if rng.random() < 0.5:
        ops.append(('set', 'env', 'PROCESSOR_ARCHITECTURE', 'x86'))
    if rng.random() < 0.3:
        ops.append(('set', 'env', 'PROCESSOR_IDENTIFIER', 'Intel64 Family'))
    if rng.random() < 0.5:
        ops.append(('set', 'winver', '6', '1', '7601', '1', '6', '1', '7601',
                    '2'))
    ops.append(('set', 'wmi'))
    if rng.random() < 0.85:
        pairs = [
            ('BuildType', rng.choice(['Multiprocessor Free', '', 'a=b'])),
            ('ProductType', rng.choice(['1', '1', '2', '3', '', 'x'])),
            ('ServicePackMajorVersion', rng.choice(['0', '1', ''])),
            ('ServicePackMinorVersion', rng.choice(['0', '0', '3', ''])),
            ('Version', rng.choice(['10.0.22631', '10.0.26100', '6.3.9600',
                                    '10.0.20348', '5.1.2600', '', '10.x',
                                    '4.0'])),
        ]
        if rng.random() < 0.1:
            del pairs[rng.randrange(5)]
        text = '|'.join('='.join(p) for p in pairs) + rng.choice(['|', ''])
        ops.append(('set', 'wmi', WMI_OS, text))
    if rng.random() < 0.85:
        text = 'Architecture=' + rng.choice(
            ['9', '9', '0', '5', '12', '6', '4', '13', '-1', '-13', '-14',
             'x', ''])
        # a machine with two processors
        if rng.random() < 0.3:
            text += '||Architecture=0'
        ops.append(('set', 'wmi', WMI_ARCH, rng.choice([text] * 9 + ['x'])))
    if rng.random() < 0.85:
        ops.append(('set', 'wmi', WMI_CPU, rng.choice([
            'Caption=Intel64 Family 6 Model 85|Manufacturer=GenuineIntel|',
            'Caption=ARMv8 (64-bit)|Manufacturer=Q=R|', 'Caption=x|',
            'Caption=a||Caption=b|Manufacturer=c|'])))
    for _ in range(rng.randint(2, 5)):
        c = rng.choice(['uname', 'machine', 'processor', 'platform', 'release',
                        'win32ver', 'win32ver', 'version', 'clear'])
        if c == 'platform':
            ops.append(('platform', rng.choice('01'), rng.choice('01')))
        elif c == 'win32ver':
            ops.append(('win32ver', rng.choice(['', 'r']),
                        rng.choice(['', '1.2.3']), rng.choice(['', 'SP9']),
                        rng.choice(['', 'pt'])))
        else:
            ops.append((c,))
    return ops


def main():
    rng = random.Random(20261224)
    gens = [(case_pure, 350), (case_libc, 200), (case_env, 600),
            (case_links, 50), (case_wmi, 300)]
    cases = []
    try:
        for gen, n in gens:
            for _ in range(n):
                shutil.rmtree(ROOT, ignore_errors=True)
                os.makedirs(ROOT)
                ops = gen(rng)
                tag = 'U' if gen is case_links else 'P'
                ops = [('reset', tag)] + ops
                restore()
                s = Session()
                res = [s.run(op) for op in ops]
                restore()
                cases.append((ops, res))
    finally:
        restore()
    shutil.rmtree(ROOT, ignore_errors=True)
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/platform_goldens.py from CPython %s '
                'platform. Do not edit.\n'
                '  Ops joined by #2, fields by #1; results likewise. }\n\n'
                % sys.version.split()[0])
        f.write('const\n  PlGoldenCount = %d;\n' % len(cases))
        f.write('  PlGoldenOps: array[0..%d] of string = (\n' %
                (len(cases) - 1))
        f.write(',\n'.join('    ' + lit('\x02'.join(
            '\x01'.join(op) for op in c[0])) for c in cases) + ');\n')
        f.write('  PlGoldenExpected: array[0..%d] of string = (\n' %
                (len(cases) - 1))
        f.write(',\n'.join('    ' + lit('\x02'.join(c[1]))
                           for c in cases) + ');\n')
    nerr = sum(r.startswith('ERR') for c in cases for r in c[1])
    print(len(cases), 'cases', nerr, 'error results')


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
