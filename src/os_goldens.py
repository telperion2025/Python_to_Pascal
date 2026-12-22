"""Record CPython os behaviour for the Os unit.

Run with CPython 3.12 (the checked-in files were made with 3.12):

    python3.12 src/os_goldens.py            # writes the .inc for this OS
    python3.12 src/os_goldens.py --stdout   # prints it instead

On POSIX it writes units/fpc/Os/os_goldens_posix.inc, on Windows
units/fpc/Os/os_goldens_nt.inc. The sessions are the same on both (one
seed); only the results differ. The Windows file was recorded on a
GitHub Windows runner.

Each case is a script of ops run in a fresh directory (ROOT, the working
directory during the case), with relative paths, so that error messages
name the same files everywhere. Ops are joined by #2, an op's fields by
#1, and the expected value is the #2-joined list of op results ('ok', a
value, or 'ERR <exception name>: <str(exception)>').

Host independence: listings are sorted (their order is the directory
read order) and walk results are sorted, with the order of the walk
checked separately; directory sizes and link counts are not printed (they
depend on the file system); file modes always leave the owner the access
the case needs, and read-only files are never written, so the results are
the same for root and other users; times are printed only right after
they are set; umask is 022 at the start of each case; the environment
variables used all start with PYOSG.
"""

import os
import random
import stat
import struct
import sys
import tempfile

NT = os.name == 'nt'
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', 'units', 'fpc', 'Os',
                   'os_goldens_nt.inc' if NT else 'os_goldens_posix.inc')
ROOT = os.path.join(tempfile.gettempdir(), 'osgold')
BIN = getattr(os, 'O_BINARY', 0)
FLAGS = {'r': os.O_RDONLY, 'w': os.O_WRONLY, '+': os.O_RDWR,
         'c': os.O_CREAT, 't': os.O_TRUNC, 'x': os.O_EXCL,
         'a': os.O_APPEND}


def flags_of(s):
    f = BIN
    for ch in s:
        f |= FLAGS[ch]
    return f


def err(e):
    return 'ERR %s: %s' % (type(e).__name__, e)


def b(x):
    return '1' if x else '0'


def rmtree(p):
    """remove a tree made by a case (the test runner does the same)"""
    try:
        st = os.lstat(p)
    except OSError:
        return
    if stat.S_ISDIR(st.st_mode) and not (
            NT and st.st_file_attributes & 0x400):
        os.chmod(p, 0o700)
        for name in os.listdir(p):
            rmtree(os.path.join(p, name))
        os.rmdir(p)
    else:
        if not stat.S_ISLNK(st.st_mode):
            os.chmod(p, 0o600)
        os.remove(p)


def call(f):
    try:
        return f()
    except Exception as e:  # noqa: BLE001
        return 'E:' + type(e).__name__


def d2bits(x):
    return str(struct.unpack('<q', struct.pack('<d', x))[0])


def bits2d(s):
    return struct.unpack('<d', struct.pack('<q', int(s)))[0]


class Session:
    def __init__(self):
        self.fds = {}

    def close_all(self):
        for fd in self.fds.values():
            try:
                os.close(fd)
            except OSError:
                pass
        self.fds = {}

    def run(self, op):
        try:
            r = self.do(op)
        except Exception as e:  # noqa: BLE001
            return err(e)
        return 'ok' if r is None else r

    def do(self, op):
        k, a = op[0], op[1:]
        if k == 'w':
            fd = os.open(a[0], flags_of('wct'), 0o666)
            try:
                return str(os.write(fd, a[1].encode()))
            finally:
                os.close(fd)
        if k == 'cat':
            fd = os.open(a[0], flags_of('r'))
            try:
                return os.read(fd, 1000).decode()
            finally:
                os.close(fd)
        if k == 'mkdir':
            if len(a) > 1:
                os.mkdir(a[0], int(a[1], 8))
            else:
                os.mkdir(a[0])
            return None
        if k == 'makedirs':
            os.makedirs(a[0], exist_ok=a[1] == '1')
            return None
        if k == 'rmdir':
            return os.rmdir(a[0])
        if k == 'removedirs':
            return os.removedirs(a[0])
        if k == 'remove':
            return os.remove(a[0])
        if k == 'unlink':
            return os.unlink(a[0])
        if k == 'rename':
            return os.rename(a[0], a[1])
        if k == 'replace':
            return os.replace(a[0], a[1])
        if k == 'renames':
            return os.renames(a[0], a[1])
        if k == 'link':
            return os.link(a[0], a[1])
        if k == 'symlink':
            return os.symlink(a[0], a[1], target_is_directory=a[2] == '1')
        if k == 'readlink':
            return os.readlink(a[0])
        if k == 'ls':
            return ','.join(sorted(os.listdir(a[0])))
        if k == 'sd':
            out = []
            for e in sorted(os.scandir(a[0]), key=lambda e: e.name):
                ls = call(lambda: e.stat(follow_symlinks=False))
                if isinstance(ls, str):
                    lsv = ls
                else:
                    lsv = '%o' % stat.S_IFMT(ls.st_mode)
                fs = call(lambda: e.stat())
                if isinstance(fs, str):
                    fsv = fs
                else:
                    fsv = '%o' % stat.S_IFMT(fs.st_mode)
                out.append('%s|%s|%s|%s|%s|%s|%s|%s|%s|%s' % (
                    e.name, e.path,
                    call(lambda: b(e.is_dir())),
                    call(lambda: b(e.is_file())),
                    call(lambda: b(e.is_symlink())),
                    call(lambda: b(e.is_dir(follow_symlinks=False))),
                    call(lambda: b(e.is_file(follow_symlinks=False))),
                    lsv, fsv, repr(e)))
            return ';'.join(out)
        if k == 'st':
            st = os.stat(a[0], follow_symlinks=a[1] == '1')
            s = 'mode=%o' % st.st_mode
            if not stat.S_ISDIR(st.st_mode):
                s += ' size=%d nlink=%d' % (st.st_size, st.st_nlink)
            return s
        if k == 'chmod':
            return os.chmod(a[0], int(a[1], 8))
        if k == 'trunc':
            return os.truncate(a[0], int(a[1]))
        if k == 'utime':
            return os.utime(a[0], ns=(int(a[1]), int(a[2])))
        if k == 'utimef':
            return os.utime(a[0], (bits2d(a[1]), bits2d(a[2])))
        if k == 'times':
            st = os.stat(a[0])
            return 'a=%d m=%d mi=%d' % (st.st_atime_ns, st.st_mtime_ns,
                                        st[8])
        if k == 'access':
            return b(os.access(a[0], int(a[1])))
        if k == 'walk':
            return self.walk(a)
        if k == 'exists':
            return b(os.path.lexists(a[0]))
        # environment
        if k == 'env_set':
            os.environ[a[0]] = a[1]
            return None
        if k == 'env_get':
            return os.environ[a[0]]
        if k == 'env_del':
            del os.environ[a[0]]
            return None
        if k == 'env_has':
            return b(a[0] in os.environ)
        if k == 'env_default':
            return os.environ.setdefault(a[0], a[1])
        if k == 'getenv':
            v = os.getenv(a[0])
            return 'None' if v is None else v
        if k == 'putenv':
            return os.putenv(a[0], a[1])
        if k == 'unsetenv':
            return os.unsetenv(a[0])
        if k == 'env_keys':
            return ','.join(x for x in os.environ if x.startswith('PYOSG'))
        if k == 'xpath':
            env = {} if a[0] == '\x00' else {'PATH': a[0]}
            return '|'.join(os.get_exec_path(env))
        # file descriptors
        if k == 'open':
            self.fds[a[0]] = os.open(a[1], flags_of(a[2]), 0o666)
            return None
        if k == 'wr':
            return str(os.write(self.fds[a[0]], a[1].encode()))
        if k == 'rd':
            return os.read(self.fds[a[0]], int(a[1])).decode()
        if k == 'seek':
            return str(os.lseek(self.fds[a[0]], int(a[1]), int(a[2])))
        if k == 'close':
            return os.close(self.fds[a[0]])
        if k == 'fsize':
            return str(os.fstat(self.fds[a[0]]).st_size)
        if k == 'fmode':
            return '%o' % stat.S_IFMT(os.fstat(self.fds[a[0]]).st_mode)
        if k == 'ftrunc':
            return os.ftruncate(self.fds[a[0]], int(a[1]))
        if k == 'inh':
            return b(os.get_inheritable(self.fds[a[0]]))
        if k == 'setinh':
            return os.set_inheritable(self.fds[a[0]], a[1] == '1')
        if k == 'dup':
            self.fds[a[0]] = os.dup(self.fds[a[1]])
            return b(os.get_inheritable(self.fds[a[0]]))
        if k == 'dup2':
            r = os.dup2(self.fds[a[0]], self.fds[a[1]],
                        inheritable=a[2] == '1')
            return b(r == self.fds[a[1]]) + b(
                os.get_inheritable(self.fds[a[1]]))
        if k == 'pipe':
            self.fds[a[0]], self.fds[a[1]] = os.pipe()
            return b(os.get_inheritable(self.fds[a[0]])) + b(
                os.get_inheritable(self.fds[a[1]]))
        if k == 'isatty':
            return b(os.isatty(self.fds[a[0]]))
        if k == 'fsync':
            return os.fsync(self.fds[a[0]])
        if k == 'blk':
            return b(os.get_blocking(self.fds[a[0]]))
        if k == 'setblk':
            return os.set_blocking(self.fds[a[0]], a[1] == '1')
        if k == 'umask':
            return '%o' % os.umask(int(a[0], 8))
        # values that do not depend on the files
        if k == 'const':
            return '|'.join([os.name, os.sep, str(os.altsep), os.curdir,
                             os.pardir, os.extsep, os.pathsep,
                             repr(os.linesep), os.defpath, os.devnull])
        if k == 'strerror':
            return os.strerror(int(a[0]))
        if k == 'wsx':
            return str(os.waitstatus_to_exitcode(int(a[0])))
        if k == 'system':
            return str(os.system(a[0]))
        if k == 'urandom':
            return str(len(os.urandom(int(a[0]))))
        if k == 'cpu':
            return b((os.cpu_count() or 0) > 0)
        if k == 'getcwd':
            return b(os.getcwd() == ROOT)
        if k == 'chdir':
            os.chdir(a[0])
            return None
        if k == 'cdroot':
            os.chdir(ROOT)
            return None
        raise RuntimeError('unknown op ' + k)

    def walk(self, a):
        top, topdown, prune = a[0], a[1] == '1', a[2] == '1'
        errs = []
        got = []
        for dp, dn, fn in os.walk(top, topdown=topdown,
                                  onerror=lambda e: errs.append(err(e))):
            got.append('%s:%s:%s' % (dp, ','.join(sorted(dn)),
                                     ','.join(sorted(fn))))
            if prune:
                dn[:] = [d for d in dn if not d.startswith('x')]
        # the order: a parent before its children going top down, after
        # them going bottom up
        paths = [g.rsplit(':', 2)[0] for g in got]
        ok = True
        for i, p in enumerate(paths):
            parent = os.path.dirname(p)
            if parent in paths:
                j = paths.index(parent)
                if (j > i) if topdown else (j < i):
                    ok = False
        return ';'.join(sorted(got) + sorted(errs)) + ';ord=' + b(ok)


# ---- the cases ----

FILES = ['a', 'b', 'c.txt', 'run.bat', 'sp ace', 'caf\u00e9']
DIRS = ['d', 'e', 'x1']
TEXTS = ['', 'x', 'hello', 'line1\nline2\n', 'abc' * 20]


def rname(rng):
    r = rng.random()
    leaf = rng.choice(FILES + DIRS)
    if r < 0.5:
        return leaf
    if r < 0.85:
        return rng.choice(DIRS[:2]) + '/' + leaf
    return rng.choice(DIRS) + '/' + rng.choice(DIRS) + '/' + leaf


def rdir(rng):
    n = rng.randint(1, 3)
    return '/'.join(rng.choice(DIRS) for _ in range(n))


def build(rng, ops, ro):
    """a starting tree"""
    for d in rng.sample(DIRS, rng.randint(1, 3)):
        ops.append(('mkdir', d))
        for _ in range(rng.randint(0, 3)):
            sub = d + '/' + rng.choice(DIRS + FILES)
            if rng.random() < 0.4:
                ops.append(('mkdir', sub))
            else:
                ops.append(('w', sub, rng.choice(TEXTS)))
    for f in rng.sample(FILES, rng.randint(1, 3)):
        ops.append(('w', f, rng.choice(TEXTS)))


def case_fs(rng):
    ops = []
    ro = set()
    build(rng, ops, ro)
    for _ in range(rng.randint(3, 14)):
        r = rng.random()
        p = rname(rng)
        if r < 0.08:
            if p not in ro:
                ops.append(('w', p, rng.choice(TEXTS)))
        elif r < 0.13:
            ops.append(('cat', p))
        elif r < 0.18:
            ops.append(('mkdir', p))
        elif r < 0.23:
            ops.append(('makedirs', rdir(rng) + rng.choice(['', '/', '/.']),
                        rng.choice('01')))
        elif r < 0.27:
            ops.append(('rmdir', p))
        elif r < 0.30:
            ops.append(('removedirs', p))
        elif r < 0.35:
            ops.append((rng.choice(['remove', 'unlink']), p))
        elif r < 0.42:
            ops.append((rng.choice(['rename', 'replace', 'renames']), p,
                        rname(rng)))
        elif r < 0.45:
            ops.append(('link', p, rname(rng)))
        elif r < 0.50:
            ops.append(('symlink', rng.choice(FILES + DIRS + ['nope']),
                        rng.choice(FILES + DIRS + ['ln', 'ln2']),
                        rng.choice('01')))
        elif r < 0.53:
            ops.append(('readlink', rng.choice(FILES + DIRS + ['ln'])))
        elif r < 0.59:
            ops.append(('ls', rng.choice(['.', 'd', 'e', 'd/e', 'a', 'nope',
                                          'd/'])))
        elif r < 0.65:
            ops.append(('sd', rng.choice(['.', 'd', 'e', 'd/e', 'a',
                                          'nope', 'd/'])))
        elif r < 0.73:
            ops.append(('st', p, rng.choice('01')))
        elif r < 0.77:
            # the owner keeps every access (p may be a directory)
            m = rng.choice(['700', '755', '711', '777', '750', '744'])
            ops.append(('chmod', p, m))
            ops.append(('st', p, '1'))
        elif r < 0.80:
            if p not in ro:
                ops.append(('trunc', p, str(rng.choice([0, 1, 3, 100, -1]))))
                ops.append(('st', p, '1'))
        elif r < 0.85:
            if rng.random() < 0.5:
                ops.append(('utime', p,
                            str(rng.randint(-10 ** 18, 4 * 10 ** 18)),
                            str(rng.randint(0, 4 * 10 ** 18))))
            else:
                ops.append(('utimef', p,
                            d2bits(rng.uniform(-1e9, 4e9)),
                            d2bits(rng.choice([rng.uniform(0, 4e9),
                                               float(rng.randint(0, 10 ** 9)),
                                               rng.randint(0, 10 ** 9) + 0.5]))))
            ops.append(('times', p))
        elif r < 0.88:
            ops.append(('access', p, rng.choice(['0', '4'])))
        elif r < 0.95:
            ops.append(('walk', rng.choice(['.', 'd', 'e', 'nope', 'a']),
                        rng.choice('01'), rng.choice('01')))
        else:
            ops.append(('exists', p))
    ops.append(('walk', '.', '1', '0'))
    return ops


def case_fd(rng):
    ops = []
    for f in rng.sample(FILES[:4], 2):
        ops.append(('w', f, rng.choice(TEXTS)))
    ops.append(('mkdir', 'd'))
    slots = []
    for _ in range(rng.randint(3, 14)):
        r = rng.random()
        if r < 0.2 or not slots:
            s = 'f%d' % len(slots)
            fl = rng.choice(['r', 'w', '+', 'wc', '+c', 'wct', 'wcx', 'wa',
                             '+a', 'rc', 'r'])
            ops.append(('open', s, rng.choice(FILES[:4] + ['d', 'nope']),
                        fl))
            slots.append(s)
            continue
        s = rng.choice(slots)
        if r < 0.32:
            ops.append(('wr', s, rng.choice(TEXTS)))
        elif r < 0.44:
            ops.append(('rd', s, str(rng.choice([0, 1, 5, 100, -1]))))
        elif r < 0.54:
            ops.append(('seek', s, str(rng.choice([0, 2, -1, -3, 100])),
                        str(rng.choice([0, 1, 2]))))
        elif r < 0.60:
            ops.append(('fsize', s))
        elif r < 0.64:
            ops.append(('fmode', s))
        elif r < 0.68:
            ops.append(('ftrunc', s, str(rng.choice([0, 2, 50]))))
        elif r < 0.74:
            ops.append(('inh', s))
        elif r < 0.78:
            ops.append(('setinh', s, rng.choice('01')))
            ops.append(('inh', s))
        elif r < 0.83:
            n = 'f%d' % len(slots)
            slots.append(n)
            ops.append(('dup', n, s))
        elif r < 0.86:
            t = rng.choice(slots)
            if t != s:
                ops.append(('dup2', s, t, rng.choice('01')))
        elif r < 0.91:
            # the pipe ends stay out of the random choices, so that no
            # read waits on an empty pipe
            pr, pw = 'p%d' % len(slots), 'q%d' % len(slots)
            ops.append(('pipe', pr, pw))
            ops.append(('wr', pw, rng.choice(TEXTS[1:])))
            ops.append(('rd', pr, str(rng.choice([1, 5, 100]))))
        elif r < 0.94:
            ops.append(('isatty', s))
        elif r < 0.97:
            ops.append(('fsync', s))
        else:
            ops.append(('cat', rng.choice(FILES[:4])))
    for f in FILES[:4]:
        ops.append(('cat', f))
    return ops


ENVK = ['PYOSG_A', 'PYOSG_b', 'pyosg_c', 'PYOSG_A_1']
ENVBAD = ['', 'PYOSG=X', '=PYOSG', 'PYOSG_N\x00']
ENVV = ['', 'v', 'a b', 'x=y', 'caf\u00e9', 'n\x00ul']


def case_env(rng):
    ops = []
    for _ in range(rng.randint(3, 12)):
        r = rng.random()
        k = rng.choice(ENVK) if rng.random() < 0.85 else rng.choice(ENVBAD)
        v = rng.choice(ENVV) if rng.random() < 0.9 else 'n\x00ul'
        if v == 'n\x00ul' and rng.random() < 0.7:
            v = 'v2'
        if r < 0.25:
            ops.append(('env_set', k, v))
        elif r < 0.4:
            ops.append(('env_get', k))
        elif r < 0.5:
            ops.append(('env_del', k))
        elif r < 0.58:
            ops.append(('env_has', k))
        elif r < 0.65:
            ops.append(('env_default', k, v))
        elif r < 0.73:
            ops.append(('getenv', k))
        elif r < 0.8:
            ops.append(('putenv', k, v))
        elif r < 0.85:
            ops.append(('unsetenv', k))
        elif r < 0.92:
            ops.append(('env_keys',))
        else:
            ops.append(('xpath', rng.choice(['\x00', '', 'a:b::', 'a;b;;',
                                             '/bin', 'x:']))
                       )
    ops.append(('env_keys',))
    return ops


FIXED = [
    [('const',), ('getcwd',), ('cpu',), ('urandom', '0'), ('urandom', '17'),
     ('urandom', '-1')],
    [('strerror', str(n)) for n in (0, 1, 2, 13, 17, 22)],
    [('wsx', s) for s in ('0', '256', '768', '9', '15', '65280')],
    [('system', 'exit 3'), ('system', 'exit 0')],
    # makedirs and removedirs
    [('makedirs', 'p/q/r', '0'), ('makedirs', 'p/q/r', '0'),
     ('makedirs', 'p/q/r', '1'), ('makedirs', 'p/q/r/', '1'),
     ('makedirs', 'p/s/.', '0'), ('w', 'p/f', 'x'),
     ('makedirs', 'p/f', '1'), ('makedirs', 'p/f/g', '1'),
     ('removedirs', 'p/q/r'), ('walk', '.', '1', '0'),
     ('removedirs', 'p/s'), ('walk', '.', '1', '0'),
     ('remove', 'p/f'), ('removedirs', 'p'), ('ls', '.')],
    [('makedirs', '', '0'), ('makedirs', '.', '1'), ('makedirs', '.', '0'),
     ('mkdir', ''), ('rmdir', ''), ('remove', ''), ('ls', ''), ('sd', ''),
     ('st', '', '1'), ('rename', '', 'z'), ('readlink', ''),
     ('access', '', '0'), ('chmod', '', '644'), ('trunc', '', '0')],
    # renames
    [('makedirs', 'o/p', '0'), ('w', 'o/p/f', 'data'),
     ('renames', 'o/p/f', 'n/m/g'), ('walk', '.', '1', '0'),
     ('renames', 'n/m/g', 'h'), ('walk', '.', '1', '0'),
     ('renames', 'nope', 'q/r')],
    # walk order and pruning
    [('makedirs', 't/x1/y', '0'), ('makedirs', 't/b/c', '0'),
     ('w', 't/x1/f', ''), ('w', 't/b/c/g', ''), ('w', 't/h', ''),
     ('walk', 't', '1', '0'), ('walk', 't', '0', '0'),
     ('walk', 't', '1', '1'), ('walk', 't/', '1', '0'),
     ('walk', 'nope', '1', '0'), ('walk', 't/h', '1', '0')],
    # symlinks
    [('mkdir', 'd'), ('w', 'd/f', 'abc'), ('w', 'g', 'xyz'),
     ('symlink', 'd', 'ld', '1'), ('symlink', 'g', 'lg', '0'),
     ('symlink', 'nope', 'lb', '0'), ('readlink', 'ld'),
     ('readlink', 'lg'), ('readlink', 'g'), ('st', 'lg', '0'),
     ('st', 'lg', '1'), ('st', 'lb', '1'), ('st', 'lb', '0'),
     ('sd', '.'), ('walk', '.', '1', '0'), ('walk', '.', '0', '0'),
     ('cat', 'lg'), ('remove', 'lg'), ('remove', 'ld'), ('ls', '.'),
     ('symlink', 'g', 'g', '0')],
    # fds
    [('w', 'a', 'hello world'), ('open', 'f', 'a', '+'),
     ('rd', 'f', '5'), ('seek', 'f', '0', '1'), ('seek', 'f', '-2', '2'),
     ('rd', 'f', '10'), ('rd', 'f', '10'), ('rd', 'f', '0'),
     ('rd', 'f', '-1'), ('seek', 'f', '-100', '0'), ('seek', 'f', '0', '7'),
     ('fsize', 'f'), ('ftrunc', 'f', '3'), ('fsize', 'f'),
     ('inh', 'f'), ('dup', 'g', 'f'), ('setinh', 'g', '1'), ('inh', 'g'),
     ('dup2', 'f', 'g', '1'), ('dup2', 'f', 'g', '0'),
     ('close', 'g'), ('close', 'g'), ('rd', 'g', '1'), ('wr', 'g', 'x'),
     ('fsize', 'g'), ('inh', 'g'), ('isatty', 'g'), ('fsync', 'f'),
     ('close', 'f'), ('cat', 'a')],
    [('pipe', 'r', 'w'), ('wr', 'w', 'ping'), ('rd', 'r', '2'),
     ('rd', 'r', '9'), ('fmode', 'r'), ('isatty', 'r'), ('seek', 'r', '0',
                                                         '0'),
     ('close', 'w'), ('rd', 'r', '5')],
    [('w', 'a', 'x'), ('open', 'f', 'a', 'wcx'), ('open', 'f', 'nope', 'r'),
     ('open', 'f', 'd/nope', 'wc'), ('open', 'f', 'a', 'r'),
     ('wr', 'f', 'z'), ('close', 'f'), ('open', 'f', 'a', 'wa'),
     ('wr', 'f', 'yz'), ('rd', 'f', '1'), ('close', 'f'), ('cat', 'a')],
    # umask
    [('umask', '077'), ('w', 'a', ''), ('mkdir', 'd'), ('umask', '022'),
     ('w', 'b', ''), ('st', 'a', '1'), ('st', 'd', '1'), ('st', 'b', '1'),
     ('mkdir', 'e', '750'), ('st', 'e', '1'), ('mkdir', 'e2', '7777'),
     ('st', 'e2', '1')],
    # chdir
    [('mkdir', 'd'), ('chdir', 'd'), ('w', 'f', 'in d'), ('getcwd',),
     ('chdir', 'nope'), ('cdroot',), ('cat', 'd/f'), ('chdir', 'd/f')],
    # stat of a path through a file, odd names
    [('w', 'a', 'x'), ('st', 'a/b', '1'), ('ls', 'a'), ('sd', 'a'),
     ('mkdir', 'a/b'), ('rmdir', 'a'), ('remove', '.'), ('rmdir', '.'),
     ('w', 'run.bat', ''), ('st', 'run.bat', '1'), ('w', 'RUN.EXE', ''),
     ('st', 'RUN.EXE', '1'), ('mkdir', 'dir.exe'), ('st', 'dir.exe', '1')],
    # read-only files
    [('w', 'a', 'x'), ('chmod', 'a', '444'), ('st', 'a', '1'),
     ('access', 'a', '0'), ('chmod', 'a', '644'), ('st', 'a', '1'),
     ('chmod', 'a', '400'), ('rename', 'a', 'b'), ('st', 'b', '1'),
     ('remove', 'b'), ('ls', '.'), ('chmod', 'nope', '644')],
    # environ
    [('env_set', 'PYOSG_K', 'v'), ('env_get', 'PYOSG_K'),
     ('env_get', 'pyosg_k'), ('env_has', 'pyosg_k'),
     ('getenv', 'PYOSG_K'), ('env_del', 'pyosg_k'), ('env_del', 'PYOSG_K'),
     ('env_get', ''), ('env_set', '', 'v'), ('env_set', 'A=B', 'v'),
     ('env_set', '=AB', 'v'), ('env_set', 'PYOSG_Z', 'a\x00b'),
     ('env_set', 'PYOSG_\x00', 'a'), ('putenv', '', 'x'),
     ('putenv', 'A=B', 'x'), ('putenv', 'A\x00', 'x'),
     ('putenv', 'A=\x00', 'x'), ('unsetenv', ''), ('unsetenv', 'A=B'),
     ('unsetenv', 'A\x00'), ('unsetenv', 'PYOSG_NEVER'),
     ('putenv', 'PYOSG_P', 'q'), ('getenv', 'PYOSG_P'), ('env_keys',),
     ('xpath', '\x00'), ('xpath', ''), ('xpath', 'a:b::'),
     ('xpath', 'a;b;;')],
]


def main():
    rng = random.Random(20261222)
    cases = [list(c) for c in FIXED]
    for gen, n in [(case_fs, 380), (case_fd, 150), (case_env, 120)]:
        for _ in range(n):
            cases.append(gen(rng))
    results = []
    old = os.getcwd()
    for ops in cases:
        os.umask(0o022)
        os.chdir(tempfile.gettempdir())
        rmtree(ROOT)
        os.mkdir(ROOT)
        os.chdir(ROOT)
        for k in list(os.environ):
            if k.upper().startswith('PYOSG'):
                del os.environ[k]
        s = Session()
        res = [s.run(op) for op in ops]
        s.close_all()
        results.append(res)
    os.chdir(old)
    rmtree(ROOT)
    os.umask(0o022)
    text = ['{ Generated by src/os_goldens.py from CPython %s os on %s. '
            'Do not edit.\n'
            '  Ops joined by #2, fields by #1; results likewise. }\n\n'
            % (sys.version.split()[0], sys.platform)]
    text.append('const\n  OsGoldenCount = %d;\n' % len(cases))
    text.append('  OsGoldenOps: array[0..%d] of string = (\n' %
                (len(cases) - 1))
    text.append(',\n'.join('    ' + lit('\x02'.join(
        '\x01'.join(op) for op in c)) for c in cases) + ');\n')
    text.append('  OsGoldenExpected: array[0..%d] of string = (\n' %
                (len(cases) - 1))
    text.append(',\n'.join('    ' + lit('\x02'.join(r))
                           for r in results) + ');\n')
    body = ''.join(text)
    if '--stdout' in sys.argv:
        sys.stdout.write('-----BEGIN OS GOLDENS-----\n')
        sys.stdout.write(body)
        sys.stdout.write('-----END OS GOLDENS-----\n')
    else:
        with open(OUT, 'w', encoding='ascii', newline='\n') as f:
            f.write(body)
    nerr = sum(r.startswith('ERR') for c in results for r in c)
    print(len(cases), 'cases', nerr, 'error results', file=sys.stderr)


def lit(s):
    b_ = s.encode('utf-8', 'surrogatepass')
    if not b_:
        return "''"
    parts = []
    for i in range(0, len(b_), 200):
        chunk = b_[i:i + 200]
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
