"""Record CPython shutil behaviour for the Shutil unit.

Run with CPython 3.12 (the checked-in .inc was made with 3.12.13):

    python3.12 src/shutil_goldens.py

Writes units/fpc/Shutil/shutil_goldens.inc. Each case is a script of ops
run in /tmp/shgold (the working directory during the case): ops build a
tree of files, directories, symlinks, hard links and FIFOs with fixed
modes and times, call a shutil function, and dump trees with 'walk'.
Ops are joined by #2, an op's fields by #1, and the expected value is
the #2-joined list of op results ('ok', a value, or
'ERR <exception name> <message>').

Host independence: the bz2 module is blocked (sys.modules['bz2'] = None)
for these cases, as on a host without libbz2; shutil_bz2_goldens.inc has
the results that differ with it and further bztar cases; times newer than 2017 print as 'now'; the
items of a shutil.Error list, rmtree's onexc calls and zip listings are
sorted (their order is the directory read order); owners are printed
only where the case sets them; file modes always give the owner the
access the case needs, so the results are the same for root and other
users. umask is 022 and TZ is UTC. All cases are POSIX-only.
"""

import bz2
import io
import os
import random
import shutil
import stat
import sys
import tarfile
import time
import warnings
import zipfile

sys.modules['bz2'] = None
import importlib  # noqa: E402
importlib.reload(shutil)

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'Shutil', 'shutil_goldens.inc')

OUT_BZ2 = OUT.replace('shutil_goldens', 'shutil_bz2_goldens')

ROOT = '/tmp/shgold'
NONE = '\x06'


def hx(b):
    return b.hex()


def unhx(s):
    if s.startswith('R'):
        n, _, seed = s[1:].partition(':')
        seed = bytes.fromhex(seed)
        n = int(n)
        return (seed * (n // len(seed) + 1))[:n]
    return bytes.fromhex(s)


def pack(b):
    if len(b) > 32:
        for p in range(1, 33):
            if (b[:p] * (len(b) // p + 1))[:len(b)] == b:
                return 'R%d:%s' % (len(b), b[:p].hex())
    return b.hex()


def blob(b):
    import hashlib
    if len(b) <= 32:
        return hx(b)
    return '%d:%s' % (len(b), hashlib.md5(b).hexdigest())


def err(e):
    name = type(e).__name__
    if isinstance(e, shutil.Error) and e.args and \
            isinstance(e.args[0], list):
        msg = '\x03'.join(sorted(repr(x) for x in e.args[0]))
    else:
        msg = str(e)
    return 'ERR %s %s' % (name, msg)


def tm(t):
    t = int(t)
    return str(t) if t < 1500000000 else 'now'


def walk(top):
    """Every path under top, sorted by bytes."""
    if not os.path.lexists(top):
        return 'missing'
    st = os.lstat(top)
    if not stat.S_ISDIR(st.st_mode):
        return 'notdir'
    paths = []
    for root, dirs, files in os.walk(top):
        for n in dirs + files:
            paths.append(os.path.join(root, n))
    paths.sort(key=os.fsencode)
    out = []
    for p in paths:
        st = os.lstat(p)
        rel = os.path.relpath(p, top)
        m = st.st_mode
        if stat.S_ISLNK(m):
            out.append('l %s -> %s %s' % (rel, os.readlink(p),
                                         tm(st.st_mtime)))
        elif stat.S_ISDIR(m):
            out.append('d %s %o %s' % (rel, m & 0o7777, tm(st.st_mtime)))
        elif stat.S_ISREG(m):
            with open(p, 'rb') as fh:
                data = fh.read()
            out.append('f %s %o %d %s %s' % (rel, m & 0o7777, st.st_nlink,
                                             blob(data), tm(st.st_mtime)))
        elif stat.S_ISFIFO(m):
            out.append('p %s %o %s' % (rel, m & 0o7777, tm(st.st_mtime)))
        else:
            out.append('? %s' % rel)
    return '\x03'.join(out)


def arclist(path, owners):
    # an archive written inside the tree it archives holds a partial copy
    # of itself whose size depends on write buffering: left out
    me = os.path.basename(path)
    if path.endswith('.zip'):
        with zipfile.ZipFile(path) as z:
            out = []
            for i in z.infolist():
                if i.filename.endswith(me):
                    continue
                dt = 'now' if i.date_time[0] >= 2017 else \
                    '-'.join(map(str, i.date_time))
                out.append('%s %s %d %o %d %08x' % (
                    i.filename, dt,
                    i.compress_type, i.external_attr >> 16, i.file_size,
                    i.CRC))
            return '\x03'.join(sorted(out))
    with tarfile.open(path) as t:
        out = []
        for m in t.getmembers():
            if m.name.endswith(me):
                continue
            s = '%s %s %o %d %s %s' % (m.name, m.type.decode('latin-1'),
                                       m.mode, m.size, tm(m.mtime),
                                       m.linkname)
            # only the fields make_archive set (else the current owner)
            if 'u' in owners:
                s += ' %d %s' % (m.uid, m.uname)
            if 'g' in owners:
                s += ' %d %s' % (m.gid, m.gname)
            out.append(s)
        return '\x03'.join(out)


def fake_archiver(base_name, base_dir, **kw):
    extras = ','.join('%s=%s' % (k, kw[k]) for k in sorted(kw)
                      if k not in ('dry_run', 'logger', 'owner', 'group',
                                   'root_dir'))
    return '%s|%s|%s|%s|%s|%s|%s|%s' % (
        base_name, base_dir, os.path.relpath(os.getcwd(), ROOT),
        kw.get('dry_run'), kw.get('owner'), kw.get('group'),
        kw.get('root_dir', NONE), extras)


def fake_unpacker(filename, extract_dir, **kw):
    extras = ','.join('%s=%s' % (k, kw[k]) for k in sorted(kw))
    raise shutil.ReadError('fake|%s|%s|%s' % (
        filename, os.path.relpath(extract_dir, ROOT), extras))


def custom_copy(src, dst):
    return shutil.copyfile(src, dst)


ARCH_EXT = {'zip': '.zip', 'tar': '.tar', 'gztar': '.tar.gz',
            'xztar': '.tar.xz', 'bztar': '.tar.bz2'}

COPYFN = {'copy': shutil.copy, 'copy2': shutil.copy2,
          'copyfile': custom_copy}


def parse_args(s):
    if s == '':
        return []
    out = []
    for kv in s.split('\x04'):
        k, _, v = kv.partition('=')
        out.append((k, None if v == NONE else v))
    return out


def owner(s):
    if s == NONE:
        return None
    if s.startswith('i:'):
        return int(s[2:])
    return s[2:]


class Session:
    def __init__(self):
        self.calls = []

    def onexc(self, func, path, exc):
        self.calls.append('%s|%s|%s' % (func.__name__, path, err(exc)))

    def run(self, op):
        try:
            return self.do(op)
        except Exception as e:  # noqa: BLE001 - golden records all
            return err(e)

    def do(self, op):
        k = op[0]
        a = op[1:]
        if k == 'reset':
            os.chdir('/')
            for d, _, _ in os.walk(ROOT):
                os.chmod(d, 0o700)
            shutil.rmtree(ROOT, ignore_errors=True)
            os.mkdir(ROOT)
            os.chdir(ROOT)
            return 'ok'
        if k == 'mkfile':
            with open(a[0], 'wb') as fh:
                fh.write(unhx(a[1]))
            os.chmod(a[0], int(a[2], 8))
            os.utime(a[0], (int(a[3]), int(a[3])))
            return 'ok'
        if k == 'mkdir':
            os.mkdir(a[0])
            os.chmod(a[0], int(a[1], 8))
            return 'ok'
        if k == 'mklink':
            os.symlink(a[1], a[0])
            return 'ok'
        if k == 'mkhard':
            os.link(a[1], a[0])
            return 'ok'
        if k == 'mkfifo':
            os.mkfifo(a[0])
            os.chmod(a[0], int(a[1], 8))
            return 'ok'
        if k == 'settime':
            os.utime(a[0], (int(a[1]), int(a[1])), follow_symlinks=False)
            return 'ok'
        if k == 'walk':
            return walk(a[0])
        if k == 'copyfileobj':
            src = io.BytesIO(unhx(a[0]))
            dst = io.BytesIO()
            shutil.copyfileobj(src, dst, int(a[1]))
            return blob(dst.getvalue())
        if k == 'copyfile':
            return shutil.copyfile(a[0], a[1], follow_symlinks=a[2] == '1')
        if k == 'copymode':
            shutil.copymode(a[0], a[1], follow_symlinks=a[2] == '1')
            return 'ok'
        if k == 'copystat':
            shutil.copystat(a[0], a[1], follow_symlinks=a[2] == '1')
            return 'ok'
        if k == 'copy':
            return shutil.copy(a[0], a[1], follow_symlinks=a[2] == '1')
        if k == 'copy2':
            return shutil.copy2(a[0], a[1], follow_symlinks=a[2] == '1')
        if k == 'copytree':
            ign = None if a[3] == NONE else \
                shutil.ignore_patterns(*a[3].split('\x03'))
            return shutil.copytree(a[0], a[1], symlinks=a[2] == '1',
                                   ignore=ign, copy_function=COPYFN[a[4]],
                                   ignore_dangling_symlinks=a[5] == '1',
                                   dirs_exist_ok=a[6] == '1')
        if k == 'rmtree':
            self.calls = []
            if a[2] == 'record':
                shutil.rmtree(a[0], ignore_errors=a[1] == '1',
                              onexc=self.onexc)
            else:
                shutil.rmtree(a[0], ignore_errors=a[1] == '1')
            return '\x03'.join(['ok'] + sorted(self.calls))
        if k == 'move':
            r = shutil.move(a[0], a[1], copy_function=COPYFN[a[2]])
            return 'None' if r is None else r
        if k == 'mkarch':
            try:
                r = shutil.make_archive(
                    a[0], a[1], root_dir=None if a[2] == NONE else a[2],
                    base_dir=None if a[3] == NONE else a[3],
                    dry_run=a[4] == '1', owner=None if a[5] == NONE else a[5],
                    group=None if a[6] == NONE else a[6])
            except Exception:
                # A failed make_archive leaves a partial archive whose
                # members depend on the host's directory order; drop it
                # so later ops do not depend on that order.
                ext = ARCH_EXT.get(a[1])
                if ext and os.path.isfile(a[0] + ext):
                    os.unlink(a[0] + ext)
                raise
            if os.path.isabs(r):
                r = '<abs>' + os.path.relpath(r, ROOT)
            return r
        if k == 'arclist':
            return arclist(a[0], a[1])
        if k == 'unpack':
            kw = {}
            if a[3] != NONE:
                kw['filter'] = a[3]
            shutil.unpack_archive(a[0], None if a[1] == NONE else a[1],
                                  None if a[2] == NONE else a[2], **kw)
            return 'ok'
        if k == 'formats':
            return repr(shutil.get_archive_formats())
        if k == 'uformats':
            return repr(shutil.get_unpack_formats())
        if k == 'regarch':
            shutil.register_archive_format(a[0], fake_archiver,
                                           parse_args(a[1]), a[2])
            return 'ok'
        if k == 'unregarch':
            shutil.unregister_archive_format(a[0])
            return 'ok'
        if k == 'regunpack':
            shutil.register_unpack_format(a[0], a[1].split('\x03'),
                                          fake_unpacker, parse_args(a[2]),
                                          a[3])
            return 'ok'
        if k == 'unregunpack':
            shutil.unregister_unpack_format(a[0])
            return 'ok'
        if k == 'chown':
            shutil.chown(a[0], owner(a[1]), owner(a[2]))
            return 'ok'
        if k == 'termsize':
            for var, v in (('COLUMNS', a[0]), ('LINES', a[1])):
                if v == NONE:
                    os.environ.pop(var, None)
                else:
                    os.environ[var] = v
            try:
                s = shutil.get_terminal_size((int(a[2]), int(a[3])))
            finally:
                os.environ.pop('COLUMNS', None)
                os.environ.pop('LINES', None)
            return '%dx%d' % (s.columns, s.lines)
        if k == 'which':
            r = shutil.which(a[0], int(a[1]),
                             None if a[2] == NONE else a[2])
            return 'None' if r is None else r
        if k == 'diskusage':
            u = shutil.disk_usage(a[0])
            return 'ok' if u.total >= u.used >= 0 and u.free >= 0 else 'bad'
        raise RuntimeError('unknown op ' + k)


# ---------------------------------------------------------------------

def rbytes(rng, n):
    seed = bytes(rng.getrandbits(8) for _ in range(min(n, 11)))
    return (seed * (n // max(1, len(seed)) + 1))[:n]


# every mode gives the owner rwx: copymode/copystat may put a file's mode
# on a directory, which a non-root owner must still be able to enter
FILE_MODES = ['755', '700', '744', '750', '711', '4755', '2755', '775']
DIR_MODES = ['755', '700', '775', '750']


def rtime(rng):
    return str(rng.randint(10 ** 6, 10 ** 9))


def build_tree(rng, top, depth=0, ops=None, paths=None):
    """Random tree under top (which must not exist yet)."""
    ops.append(('mkdir', top, rng.choice(DIR_MODES)))
    paths['dirs'].append(top)
    n = rng.randint(0, 5 if depth == 0 else 3)
    names = rng.sample(['a.txt', 'b.bin', 'c', 'sub', 'd2', 'x.log',
                        'keep.py', '.hid', 'caf\u00e9', 'sp ace'], n)
    for nm in names:
        p = top + '/' + nm
        r = rng.random()
        if r < 0.5:
            data = rbytes(rng, rng.choice([0, 3, 100, 1000, 70000]))
            ops.append(('mkfile', p, pack(data), rng.choice(FILE_MODES),
                        rtime(rng)))
            paths['files'].append(p)
        elif r < 0.7 and depth < 2:
            build_tree(rng, p, depth + 1, ops, paths)
        elif r < 0.85:
            tgt = rng.choice(['a.txt', 'sub', 'nope', '../a.txt',
                              '/tmp/shgold/src/a.txt', 'c', '.'])
            ops.append(('mklink', p, tgt))
            ops.append(('settime', p, rtime(rng)))
            paths['links'].append(p)
        elif r < 0.93 and paths['files']:
            ops.append(('mkhard', p, rng.choice(paths['files'])))
            paths['files'].append(p)
        else:
            ops.append(('mkfifo', p, rng.choice(['744', '700'])))
            paths['fifos'].append(p)
    return ops


def finish_tree(rng, ops, paths):
    for d in reversed(paths['dirs']):
        ops.append(('settime', d, rtime(rng)))


def new_tree(rng, top='src'):
    ops = [('reset',)]
    paths = {'dirs': [], 'files': [], 'links': [], 'fifos': []}
    build_tree(rng, top, 0, ops, paths)
    finish_tree(rng, ops, paths)
    return ops, paths


def any_path(rng, paths, extra=()):
    pool = paths['files'] + paths['dirs'] + paths['links'] + \
        paths['fifos'] + list(extra)
    return rng.choice(pool) if pool else 'src'


def dst_path(rng, paths):
    return rng.choice(['dst', 'dst/', 'src', 'out/new', 'dst.txt',
                       any_path(rng, paths), 'missing/x', 'src/newfile',
                       '/tmp/shgold/dst'])


def case_copyfile(rng):
    ops, paths = new_tree(rng)
    if rng.random() < 0.5:
        ops.append(('mkdir', 'dst', '755'))
    for _ in range(rng.randint(1, 4)):
        fn = rng.choice(['copyfile', 'copy', 'copy2', 'copymode',
                         'copystat'])
        src = any_path(rng, paths, ['missing.txt', 'dst'])
        ops.append((fn, src, dst_path(rng, paths),
                    rng.choice(['1', '1', '0'])))
    ops.append(('walk', 'src'))
    ops.append(('walk', 'dst'))
    ops.append(('walk', 'out'))
    return ops


def case_copytree(rng):
    ops, paths = new_tree(rng)
    r = rng.random()
    if r < 0.3:
        ops.append(('mkdir', 'dst', '755'))
        if rng.random() < 0.5:
            ops.append(('mkfile', 'dst/a.txt', pack(b'old'), '644', '5000'))
    ign = NONE
    if rng.random() < 0.4:
        ign = '\x03'.join(rng.sample(['*.log', '*.py', 'sub', 'c*', '.*',
                                      '[ab]*', '?'], rng.randint(1, 3)))
    src = rng.choice(['src', 'src', 'src', 'src/sub', 'missing',
                      any_path(rng, paths)])
    dst = rng.choice(['dst', 'dst', 'dst/inner', 'src/deep2', 'dst/'])
    ops.append(('copytree', src, dst, rng.choice(['0', '1']), ign,
                rng.choice(['copy2', 'copy2', 'copy', 'copyfile']),
                rng.choice(['0', '0', '1']), rng.choice(['0', '1'])))
    ops.append(('walk', 'dst'))
    ops.append(('walk', 'src'))
    return ops


def case_rmtree(rng):
    ops, paths = new_tree(rng)
    target = rng.choice(['src', 'src', 'src/sub', 'missing',
                         any_path(rng, paths)])
    ops.append(('rmtree', target, rng.choice(['0', '0', '1']),
                rng.choice(['none', 'record'])))
    ops.append(('walk', 'src'))
    return ops


def case_move(rng):
    ops, paths = new_tree(rng)
    if rng.random() < 0.5:
        ops.append(('mkdir', 'dst', '755'))
        if rng.random() < 0.4:
            ops.append(('mkdir', 'dst/sub', '755'))
            ops.append(('mkfile', 'dst/sub/z', pack(b'z'), '644', '7000'))
    src = rng.choice(['src', 'src/sub', any_path(rng, paths),
                      any_path(rng, paths), 'missing', 'src/'])
    dst = rng.choice(['dst', 'dst/', 'dst/new', 'moved', 'src/sub',
                      any_path(rng, paths), 'src/sub/inner'])
    ops.append(('move', src, dst, rng.choice(['copy2', 'copy', 'copyfile'])))
    ops.append(('walk', 'src'))
    ops.append(('walk', 'dst'))
    ops.append(('walk', 'moved'))
    return ops


def case_archive(rng):
    ops, paths = new_tree(rng)
    fmt = rng.choice(['tar', 'gztar', 'xztar', 'zip', 'zip', 'bztar',
                      'nope'])
    root_dir = rng.choice([NONE, NONE, 'src', '/tmp/shgold', 'missing',
                           'src/a.txt'])
    base_dir = rng.choice([NONE, 'src', 'sub', '.', 'src/sub', 'missing'])
    base = rng.choice(['out/arc', 'arc', '/tmp/shgold/out/abs',
                       'out/deep/x'])
    dry = '1' if rng.random() < 0.1 else '0'
    owners = rng.random() < 0.3
    own = rng.choice(['root', 'nosuchuser']) if owners else NONE
    grp = rng.choice(['root', 'nosuchgroup', NONE]) if owners else NONE
    ops.append(('mkarch', base, fmt, root_dir, base_dir, dry, own, grp))
    ext = {'tar': '.tar', 'gztar': '.tar.gz', 'xztar': '.tar.xz',
           'zip': '.zip'}.get(fmt, '.tar')
    arc = base + ext
    ops.append(('arclist', arc, ('u' if own == 'root' else '') +
                ('g' if grp == 'root' else '')))
    if rng.random() < 0.7:
        ops.append(('unpack', arc, rng.choice(['unp', NONE, 'unp/deep']),
                    rng.choice([NONE, NONE, 'tar', 'zip', 'gztar', 'xztar',
                                'bogus']),
                    rng.choice([NONE, NONE, 'data', 'tar',
                                'fully_trusted'])))
        ops.append(('walk', 'unp'))
    return ops


def case_unpack(rng):
    ops = [('reset',)]
    r = rng.random()
    if r < 0.5:
        ops.append(('mkfile', 'f.zip', pack(rbytes(rng, 100)), '644',
                    '1000'))
        name = rng.choice(['f.zip', 'f.tar', 'f.tgz', 'f.rar', 'f'])
        if name != 'f.zip':
            ops.append(('mkfile', name, pack(rng.choice([
                b'', b'junk' * 10, b'PK\x05\x06' + b'\0' * 18])), '644',
                '1000'))
    else:
        name = rng.choice(['nope.zip', 'nope.tar.gz', 'nope.txz',
                           'nope.bin'])
    ops.append(('unpack', name, rng.choice(['unp', NONE]),
                rng.choice([NONE, NONE, 'zip', 'tar', 'xztar', 'x']),
                rng.choice([NONE, 'data'])))
    return ops


def case_registry(rng):
    ops = [('reset',), ('mkdir', 'src', '755')]
    for _ in range(rng.randint(1, 6)):
        r = rng.random()
        if r < 0.15:
            ops.append(('formats',))
        elif r < 0.25:
            ops.append(('uformats',))
        elif r < 0.45:
            ops.append(('regarch', rng.choice(['fake', 'tar', 'z2']),
                        rng.choice(['', 'level=9', 'a=1\x04b=' + NONE]),
                        rng.choice(['', 'Fake fmt'])))
        elif r < 0.55:
            ops.append(('unregarch', rng.choice(['fake', 'tar', 'nope'])))
        elif r < 0.7:
            ops.append(('regunpack', rng.choice(['fake', 'zip', 'u2']),
                        rng.choice(['.fk', '.zip', '.fk\x03.fake',
                                    '.tgz']),
                        rng.choice(['', 'k=v']),
                        rng.choice(['', 'Fake unpack'])))
        elif r < 0.8:
            ops.append(('unregunpack', rng.choice(['fake', 'zip', 'nope'])))
        elif r < 0.9:
            ops.append(('mkarch', rng.choice(['b', 'out/b']),
                        rng.choice(['fake', 'z2', 'tar']),
                        rng.choice([NONE, 'src']), rng.choice([NONE, 'x']),
                        rng.choice(['0', '1']),
                        rng.choice([NONE, 'me']), NONE))
        else:
            ops.append(('unpack', rng.choice(['a.fk', 'a.fake', 'a.zip']),
                        rng.choice(['unp', NONE]),
                        rng.choice([NONE, 'fake', 'u2']),
                        rng.choice([NONE, 'data'])))
    ops.append(('formats',))
    ops.append(('uformats',))
    return ops


def case_misc(rng):
    ops = [('reset',), ('mkdir', 'bin', '755'), ('mkdir', 'bin2', '755')]
    for nm, mode in [('bin/tool', '755'), ('bin/data', '644'),
                     ('bin2/tool', '700'), ('bin2/other', '744')]:
        ops.append(('mkfile', nm, pack(b'#!/bin/sh\n'), mode, '1000'))
    ops.append(('mkdir', 'bin/dirtool', '755'))
    for _ in range(rng.randint(1, 5)):
        r = rng.random()
        if r < 0.45:
            ops.append(('which', rng.choice(['tool', 'data', 'other',
                                             'dirtool', 'nope', 'bin/tool',
                                             './bin/data', 'bin2/',
                                             '/tmp/shgold/bin/tool']),
                        str(rng.choice([1, 0, 4, 2, 5, 3])),
                        rng.choice(['bin', 'bin2:bin', 'bin:bin2',
                                    '/tmp/shgold/bin', '', ':', 'bin::bin',
                                    'missing:bin2'])))
        elif r < 0.6:
            u = rng.choice([NONE, 'i:-1', 's:root', 's:nosuchuser'])
            g = rng.choice([NONE, 'i:-1', 's:root', 's:nosuchgroup'])
            # only root may give a file to root: those go to a missing path
            path = 'missing' if 's:root' in (u, g) else \
                rng.choice(['bin/tool', 'missing'])
            ops.append(('chown', path, u, g))
        elif r < 0.8:
            ops.append(('termsize', rng.choice([NONE, '100', '0', '-5',
                                                ' 42 ', 'x', '1_0']),
                        rng.choice([NONE, '50', '0', 'abc', '+7']),
                        str(rng.choice([80, 120, 0])),
                        str(rng.choice([24, 0, 40]))))
        elif r < 0.9:
            ops.append(('diskusage', rng.choice(['bin', 'missing', '.'])))
        else:
            ops.append(('copyfileobj', pack(rbytes(rng, rng.choice(
                [0, 5, 1000, 100000]))), str(rng.choice([0, 1, 7, 4096]))))
    return ops


def case_bztar(rng):
    """Archives in the bztar format"""
    while True:
        ops = case_archive(rng)
        out = []
        for op in ops:
            if op[0] == 'mkarch':
                fmt = op[2]
                op = op[:2] + ('bztar',) + op[3:]
            elif op[0] == 'arclist':
                old = op[1]
                new = old[:len(old) - len(ARCH_EXT.get(fmt, '.tar'))] + \
                    '.tar.bz2'
                op = (op[0], new) + op[2:]
            elif op[0] == 'unpack':
                op = (op[0], new, op[2], NONE if op[3] == NONE else 'bztar',
                      op[4])
            out.append(op)
        if fmt not in ('nope', 'bztar'):
            return out


def run_case(ops):
    importlib.reload(shutil)
    COPYFN['copy'] = shutil.copy
    COPYFN['copy2'] = shutil.copy2
    s = Session()
    return [s.run(op) for op in ops]


def main():
    warnings.simplefilter('ignore')
    os.umask(0o022)
    os.environ['TZ'] = 'UTC'
    time.tzset()
    os.environ.pop('COLUMNS', None)
    os.environ.pop('LINES', None)
    rng = random.Random(20261221)
    gens = [(case_copyfile, 250), (case_copytree, 220), (case_rmtree, 160),
            (case_move, 200), (case_archive, 220), (case_unpack, 60),
            (case_registry, 90), (case_misc, 100)]
    cases = []
    for gen, n in gens:
        for _ in range(n):
            ops = gen(rng)
            cases.append((ops, run_case(ops)))
    sys.modules['bz2'] = bz2
    changed = []
    for i, (ops, res) in enumerate(cases):
        now = run_case(ops)
        if now != res:
            changed.append((i, now))
    rng = random.Random(20261225)
    extra = []
    for _ in range(80):
        ops = case_bztar(rng)
        extra.append((ops, run_case(ops)))
    os.chdir('/')
    shutil.rmtree(ROOT, ignore_errors=True)
    write(OUT, 'Sh', cases)
    write(OUT_BZ2, 'ShBz2', extra)
    with open(OUT_BZ2, 'a', encoding='ascii', newline='\n') as f:
        f.write('\n  { The cases of ShGoldenOps with other results where '
                'bz2 is there }\n')
        f.write('  ShBz2ChangedCount = %d;\n' % len(changed))
        f.write('  ShBz2ChangedCase: array[0..%d] of Integer = (\n' %
                (len(changed) - 1))
        f.write(',\n'.join('    ' + ', '.join(
            str(c[0]) for c in changed[i:i + 10])
            for i in range(0, len(changed), 10)) + ');\n')
        f.write('  ShBz2ChangedExpected: array[0..%d] of string = (\n' %
                (len(changed) - 1))
        f.write(',\n'.join('    ' + lit('\x02'.join(c[1]))
                           for c in changed) + ');\n')
    nerr = sum(r.startswith('ERR') for c in cases for r in c[1])
    print(len(cases), 'cases', nerr, 'error results;', len(changed),
          'differ with bz2,', len(extra), 'more')


def write(out, prefix, cases):
    with open(out, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/shutil_goldens.py from CPython %s '
                'shutil. Do not edit.\n'
                '  Ops joined by #2, fields by #1; results likewise. }\n\n'
                % sys.version.split()[0])
        f.write('const\n  %sGoldenCount = %d;\n' % (prefix, len(cases)))
        f.write('  %sGoldenOps: array[0..%d] of string = (\n' %
                (prefix, len(cases) - 1))
        f.write(',\n'.join('    ' + lit('\x02'.join(
            '\x01'.join(op) for op in c[0])) for c in cases) + ');\n')
        f.write('  %sGoldenExpected: array[0..%d] of string = (\n' %
                (prefix, len(cases) - 1))
        f.write(',\n'.join('    ' + lit('\x02'.join(c[1]))
                           for c in cases) + ');\n')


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
