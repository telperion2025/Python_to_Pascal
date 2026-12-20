"""Record CPython pathlib behaviour for the PathLib unit.

Run with CPython 3.12 (the checked-in .inc was made with 3.12.13):

    python3.12 src/pathlib_goldens.py

Writes units/fpc/PathLib/pathlib_goldens.inc. Each case is a script of
ops; the expected value of a case is the #2-joined list of op results:
'ok', a value (repr), or 'ERR <exception name> <message>'.

Pure cases ('P', every host) build PurePosixPath / PureWindowsPath
objects from scripted strings and query them: str, repr, parts, drive,
root, anchor, name, suffix(es), stem, parent(s), is_absolute,
is_reserved, as_posix, as_uri, joinpath, with_name/stem/suffix,
relative_to (walk_up), is_relative_to, match (case_sensitive),
comparisons and hash equality.

Concrete cases ('U', POSIX hosts) run in /tmp/plgold, the working
directory during the case: ops build a tree of files, directories,
symlinks, hard links and FIFOs, call Path methods and print the results
with the case root as '<root>'. Directory listings (iterdir, glob,
rglob, walk) are sorted, since their order is the directory read order;
walk sorts dirnames in place when top_down (which steers the walk the
same way on every host) and sorts its whole output otherwise. File
modes always leave the owner the access the case needs, so results are
the same for root and other users; owner()/group() print 'me' when
they name the running user. umask is 022.
"""

import grp
import os
import pathlib
import pwd
import random
import shutil
import stat
import sys

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'PathLib', 'pathlib_goldens.inc')

ROOT = '/tmp/plgold'
NONE = '\x06'

PURE = {'posix': pathlib.PurePosixPath, 'nt': pathlib.PureWindowsPath}


def rel(s):
    if isinstance(s, str):
        return s.replace(ROOT, '<root>')
    return s


def err(e):
    return 'ERR %s %s' % (type(e).__name__, rel(str(e)))


# ---------------------------------------------------------------- pure

POSIX_ATOMS = ['', '.', '..', 'a', 'b', 'b.txt', 'c.tar.gz', '.hidden',
               'x.', '..x', 'A', 'dir/', '/', '//', '///', '/a', '//a',
               'a//b', 'a/./b', 'a/../b', '*', '[ab]', '?', 'f?', 'b*',
               ' ', 'é', 'a\\b', 'C:', 'c:/x', '~', '~/x', 'a b',
               'with%20', '.a.b.', '...']
NT_ATOMS = POSIX_ATOMS + [
    'C:', 'c:', 'C:\\', 'C:/', 'c:x', 'C:\\Windows', 'D:\\a\\b.txt',
    '\\\\server\\share', '\\\\server\\share\\', '//server/share/x',
    '\\\\?\\C:\\x', '\\\\?\\UNC\\srv\\shr\\y', '\\\\.\\pipe\\p',
    '\\\\server', '\\', '\\a', 'CON', 'con.txt', 'nul', 'COM1', 'lpt9.log',
    'aux:x', 'NUL ', 'conin$', 'COM\xb9', 'x\\CON', 'A\\B', 'a\\b\\..\\c',
    '\\\\?\\', 'C:a\\b', 'Ab', 'aB']


def atom(rng, flav):
    return rng.choice(NT_ATOMS if flav == 'nt' else POSIX_ATOMS)


def pstr(rng, flav):
    n = rng.choice([1, 1, 1, 2, 3])
    parts = [atom(rng, flav) for _ in range(n)]
    sep = '/' if flav == 'posix' or rng.random() < 0.5 else '\\'
    return sep.join(parts)


def pargs(rng, flav):
    return [pstr(rng, flav) for _ in range(rng.choice([1, 1, 1, 2, 3, 0]))]


def tup(t):
    return repr(tuple(t))


class PureSession:
    def __init__(self):
        self.p = None
        self.flav = 'posix'

    def run(self, op):
        try:
            return self.do(op)
        except Exception as e:  # noqa: BLE001
            return err(e)

    def mk(self, args):
        return PURE[self.flav](*args)

    def do(self, op):
        k, a = op[0], list(op[1:])
        if k == 'reset':
            return 'ok'
        if k == 'new':
            self.flav = a[0]
            self.p = self.mk(a[1:])
            return repr(self.p)
        p = self.p
        if k == 'str':
            return repr(str(p))
        if k == 'parts':
            return tup(p.parts)
        if k in ('drive', 'root', 'anchor', 'name', 'suffix', 'stem'):
            return repr(getattr(p, k))
        if k == 'suffixes':
            return repr(p.suffixes)
        if k == 'parent':
            return repr(p.parent)
        if k == 'parents':
            return repr([str(x) for x in p.parents])
        if k == 'parents_idx':
            return repr(p.parents[int(a[0])])
        if k == 'is_absolute':
            return repr(p.is_absolute())
        if k == 'is_reserved':
            return repr(p.is_reserved())
        if k == 'as_posix':
            return repr(p.as_posix())
        if k == 'as_uri':
            return repr(p.as_uri())
        if k == 'joinpath':
            return repr(p.joinpath(*a))
        if k == 'rjoin':
            return repr(a[0] / p)
        if k == 'with_name':
            return repr(p.with_name(a[0]))
        if k == 'with_stem':
            return repr(p.with_stem(a[0]))
        if k == 'with_suffix':
            return repr(p.with_suffix(a[0]))
        if k == 'relative_to':
            return repr(p.relative_to(a[0], walk_up=a[1] == '1'))
        if k == 'is_relative_to':
            return repr(p.is_relative_to(a[0]))
        if k == 'match':
            cs = None if a[1] == NONE else a[1] == '1'
            return repr(p.match(a[0], case_sensitive=cs))
        if k == 'cmp':
            q = self.mk(a)
            return repr((p == q, p < q, p <= q, p > q, p >= q,
                         hash(p) == hash(q)))
        if k == 'cmp_other':
            other = 'nt' if self.flav == 'posix' else 'posix'
            q = PURE[other](*a)
            return repr(p == q)
        raise KeyError(k)


PATTERNS = ['*', '*.txt', 'b*', '*/b', 'a/*', '**', '**/*.gz', '/a/*',
            '[ab]', 'A', 'B.TXT', '?', '*.*', 'c:/*', 'C:\\*', '\\\\*\\*',
            '*\\*', '', 'a', '.', '*a*', 'x.', '[!a]*', '..']


def case_pure(rng):
    flav = 'nt' if rng.random() < 0.5 else 'posix'
    ops = [('new', flav) + tuple(pargs(rng, flav))]
    queries = ['str', 'parts', 'drive', 'root', 'anchor', 'name', 'suffix',
               'stem', 'suffixes', 'parent', 'parents', 'parents_idx',
               'is_absolute', 'is_reserved', 'as_posix', 'as_uri',
               'joinpath', 'rjoin', 'with_name', 'with_stem', 'with_suffix',
               'relative_to', 'relative_to', 'is_relative_to', 'match',
               'match', 'cmp', 'cmp_other', 'new']
    for _ in range(rng.randint(4, 12)):
        q = rng.choice(queries)
        if q == 'new':
            flav = 'nt' if rng.random() < 0.5 else 'posix'
            ops.append(('new', flav) + tuple(pargs(rng, flav)))
        elif q == 'parents_idx':
            ops.append((q, str(rng.randint(-4, 4))))
        elif q in ('joinpath',):
            ops.append((q,) + tuple(pargs(rng, flav)))
        elif q == 'rjoin':
            ops.append((q, pstr(rng, flav)))
        elif q in ('with_name', 'with_stem'):
            ops.append((q, rng.choice(['n', 'n.py', '', '.', 'a/b', 'a\\b',
                                       '..', 'x.', '.z', 'C:'])))
        elif q == 'with_suffix':
            ops.append((q, rng.choice(['.py', '', '.', 'py', '.a.b', './',
                                       '.a\\b', '..', '.\u00e9'])))
        elif q in ('relative_to', 'is_relative_to'):
            other = pstr(rng, flav)
            if rng.random() < 0.4 and ops:
                # often a real ancestor of a related path
                other = rng.choice(['', '/', 'a', '/a', 'C:\\', 'c:',
                                    '\\\\server\\share', 'a/b', '..'])
            if q == 'relative_to':
                ops.append((q, other, rng.choice('01')))
            else:
                ops.append((q, other))
        elif q == 'match':
            ops.append((q, rng.choice(PATTERNS), rng.choice([NONE, '1', '0'])))
        elif q == 'cmp':
            ops.append((q,) + tuple(pargs(rng, flav)))
        elif q == 'cmp_other':
            ops.append((q, pstr(rng, flav)))
        else:
            ops.append((q,))
    return ops


def case_pure_related(rng):
    """Paths with a shared prefix, so relative_to/is_relative_to/match
    succeed often."""
    flav = 'nt' if rng.random() < 0.5 else 'posix'
    if flav == 'nt':
        anchors = ['', 'C:\\', 'c:', 'C:', '\\\\srv\\shr\\', '\\', 'D:/']
    else:
        anchors = ['', '/', '//']
    names = ['a', 'b', 'c.txt', '..', 'D', 'd', 'e.tar.gz', '*', 'x y']
    anc = rng.choice(anchors)
    tail = [rng.choice(names) for _ in range(rng.randint(0, 4))]
    sep = '\\' if flav == 'nt' and rng.random() < 0.5 else '/'
    base = anc + sep.join(tail)
    ops = [('new', flav, base)]
    for _ in range(rng.randint(3, 8)):
        k = rng.random()
        cut = tail[:rng.randint(0, len(tail))]
        if rng.random() < 0.3:
            cut = cut + [rng.choice(names)]
        oanc = anc if rng.random() < 0.8 else rng.choice(anchors)
        other = oanc + sep.join(cut)
        if k < 0.45:
            ops.append(('relative_to', other, rng.choice('01')))
        elif k < 0.6:
            ops.append(('is_relative_to', other))
        elif k < 0.85:
            pat = [rng.choice(['*', '?', 'a', 'B', '*.txt', '**', 'c.*'] +
                              names) for _ in range(rng.randint(1, 3))]
            pa = rng.choice(['', '', anc])
            ops.append(('match', pa + sep.join(pat),
                        rng.choice([NONE, '1', '0'])))
        else:
            ops.append(('cmp', other))
    return ops


# ------------------------------------------------------------ concrete

def me_name(uid):
    try:
        n = pwd.getpwuid(uid).pw_name
    except KeyError:
        return '?'
    return 'me' if uid == os.getuid() else n


def gname(gid):
    try:
        n = grp.getgrgid(gid).gr_name
    except KeyError:
        return '?'
    return 'me' if gid == os.getgid() else n


class FsSession:
    def run(self, op):
        try:
            return self.do(op)
        except Exception as e:  # noqa: BLE001
            return err(e)

    def P(self, s):
        return pathlib.Path(s)

    def do(self, op):
        k = op[0]
        a = [x.replace('<root>', ROOT) for x in op[1:]]
        if k == 'reset':
            return 'ok'
        # building the tree (os level)
        if k == 'mkfile':
            with open(a[0], 'wb') as f:
                f.write(a[1].encode('latin-1'))
            os.chmod(a[0], int(a[2], 8))
            return 'ok'
        if k == 'mkdirs':
            os.makedirs(a[0], exist_ok=True)
            return 'ok'
        if k == 'symlink':
            os.symlink(a[0], a[1])
            return 'ok'
        if k == 'mkfifo':
            os.mkfifo(a[0])
            return 'ok'
        if k == 'setenv':
            if a[1] == NONE:
                os.environ.pop(a[0], None)
            else:
                os.environ[a[0]] = a[1].replace('<root>', ROOT)
            return 'ok'
        if k == 'listing':
            out = []
            for dp, dns, fns in os.walk('.'):
                dns.sort()
                for n in sorted(dns + fns):
                    full = os.path.join(dp, n)[2:]
                    st = os.lstat(full)
                    kind = ('l' if os.path.islink(full) else
                            'd' if os.path.isdir(full) else
                            'p' if not os.path.isfile(full) else 'f')
                    if kind == 'l':
                        out.append('%s l %s' % (full, os.readlink(full)))
                    elif kind == 'f':
                        out.append('%s f %o %d' % (full, st.st_mode & 0o7777,
                                                   st.st_size))
                    else:
                        out.append('%s %s %o' % (full, kind,
                                                 st.st_mode & 0o7777))
            return repr(out)
        p = self.P(a[0]) if a else None
        if k in ('exists', 'is_dir', 'is_file', 'is_symlink', 'is_mount',
                 'is_junction', 'is_fifo', 'is_socket', 'is_block_device',
                 'is_char_device'):
            if k == 'exists' and len(a) > 1:
                return repr(p.exists(follow_symlinks=a[1] == '1'))
            return repr(getattr(p, k)())
        if k in ('stat', 'lstat'):
            if k == 'stat' and len(a) > 1:
                st = p.stat(follow_symlinks=a[1] == '1')
            else:
                st = getattr(p, k)()
            # directory sizes and link counts depend on the file system
            if stat.S_ISDIR(st.st_mode):
                return repr((oct(st.st_mode), -1, -1))
            return repr((oct(st.st_mode), st.st_size, st.st_nlink))
        if k == 'samefile':
            return repr(p.samefile(a[1]))
        if k == 'read_text':
            return repr(p.read_text())
        if k == 'read_bytes':
            return repr(p.read_bytes())
        if k == 'write_text':
            return repr(p.write_text(a[1]))
        if k == 'write_bytes':
            return repr(p.write_bytes(a[1].encode('latin-1')))
        if k == 'iterdir':
            return rel(repr(sorted(p.iterdir())))
        if k == 'glob':
            cs = None if a[2] == NONE else a[2] == '1'
            return rel(repr(sorted(p.glob(a[1], case_sensitive=cs))))
        if k == 'rglob':
            cs = None if a[2] == NONE else a[2] == '1'
            return rel(repr(sorted(p.rglob(a[1], case_sensitive=cs))))
        if k == 'walk':
            top_down = a[1] == '1'
            follow = a[2] == '1'
            out = []
            for dp, dns, fns in p.walk(top_down=top_down,
                                       follow_symlinks=follow):
                if top_down:
                    dns.sort()
                out.append((str(dp), sorted(dns), sorted(fns)))
            if not top_down:
                out.sort()
            return rel(repr(out))
        if k == 'absolute':
            return rel(repr(p.absolute()))
        if k == 'cwd':
            return rel(repr(pathlib.Path.cwd()))
        if k == 'home':
            return rel(repr(pathlib.Path.home()))
        if k == 'resolve':
            return rel(repr(p.resolve(strict=a[1] == '1')))
        if k == 'readlink':
            return rel(repr(p.readlink()))
        if k == 'owner':
            p.owner()
            return repr(me_name(p.stat().st_uid))
        if k == 'group':
            p.group()
            return repr(gname(p.stat().st_gid))
        if k == 'touch':
            p.touch(exist_ok=a[1] == '1')
            return 'ok'
        if k == 'mkdir':
            p.mkdir(parents=a[1] == '1', exist_ok=a[2] == '1')
            return 'ok'
        if k == 'chmod':
            p.chmod(int(a[1], 8), follow_symlinks=a[2] == '1')
            return 'ok'
        if k == 'lchmod':
            p.lchmod(int(a[1], 8))
            return 'ok'
        if k == 'unlink':
            p.unlink(missing_ok=a[1] == '1')
            return 'ok'
        if k == 'rmdir':
            p.rmdir()
            return 'ok'
        if k == 'rename':
            return rel(repr(p.rename(a[1])))
        if k == 'replace':
            return rel(repr(p.replace(a[1])))
        if k == 'symlink_to':
            p.symlink_to(a[1], target_is_directory=a[2] == '1')
            return 'ok'
        if k == 'hardlink_to':
            p.hardlink_to(a[1])
            return 'ok'
        if k == 'expanduser':
            return rel(repr(p.expanduser()))
        if k == 'open_read':
            with p.open('rb') as f:
                return repr(f.read())
        raise KeyError(k)


FILES = ['f', 'g.txt', 'd/h.txt', 'd/e/i.py', 'D/J.TXT', 'd/.hid', 'k.tar.gz']
DIRS = ['d', 'd/e', 'D', 'd/e/z', 'empty']
NAMES = ['f', 'g.txt', 'd', 'd/h.txt', 'd/e', 'd/e/i.py', 'D', 'D/J.TXT',
         'missing', 'd/missing', 'f/x', 'l1', 'l2', 'l3', 'ld', 'empty',
         'fifo', '.', '', 'd/../g.txt', '<root>/f', '<root>/d', 'k.tar.gz',
         'loop', 'd/e/z']
GLOBS = ['*', '*.txt', '**', '**/*', '**/*.py', 'd/*', 'd/**', '*/*.txt',
         '*/', '**/', '[dD]', 'D/*.txt', 'd/../*', '.*', '*.TXT', '',
         '/abs', 'd/**/i.py', '**/e/**', 'a**b', 'l*', '**/**/z']


def name(rng):
    return rng.choice(NAMES)


def case_fs(rng):
    ops = [('reset', 'U')]
    for d in rng.sample(DIRS, rng.randint(1, len(DIRS))):
        ops.append(('mkdirs', d))
    have_dirs = {o[1] for o in ops if o[0] == 'mkdirs'}
    for f in FILES:
        par = os.path.dirname(f)
        if par and not any(h == par or h.startswith(par + '/')
                           for h in have_dirs):
            continue
        if rng.random() < 0.7:
            ops.append(('mkfile', f, rng.choice(['', 'abc', 'h\u00e9\n',
                                                 'line1\nline2\n']),
                        rng.choice(['644', '600', '755'])))
    if rng.random() < 0.7:
        ops.append(('symlink', rng.choice(['f', 'g.txt', 'nowhere', 'd']),
                    'l1'))
    if rng.random() < 0.4:
        ops.append(('symlink', 'l1', 'l2'))
    if rng.random() < 0.3:
        ops.append(('symlink', 'loop', 'loop'))
    if rng.random() < 0.4:
        ops.append(('symlink', rng.choice(['d', '<root>/d', 'empty']).replace(
            '<root>', ROOT), 'ld'))
    if rng.random() < 0.2:
        ops.append(('mkfifo', 'fifo'))
    calls = ['exists', 'exists', 'is_dir', 'is_file', 'is_symlink',
             'is_mount', 'is_junction', 'is_fifo', 'is_socket',
             'is_block_device', 'is_char_device', 'stat', 'lstat',
             'samefile', 'read_text', 'read_bytes', 'write_text',
             'write_bytes', 'iterdir', 'glob', 'glob', 'glob', 'rglob',
             'walk', 'absolute', 'cwd', 'home', 'resolve', 'resolve',
             'readlink', 'owner', 'group', 'touch', 'mkdir', 'mkdir',
             'chmod', 'lchmod', 'unlink', 'rmdir', 'rename', 'replace',
             'symlink_to', 'hardlink_to', 'expanduser', 'listing',
             'open_read']
    for _ in range(rng.randint(3, 10)):
        c = rng.choice(calls)
        n = name(rng)
        if c == 'exists' and rng.random() < 0.4:
            ops.append((c, n, rng.choice('01')))
        elif c == 'stat' and rng.random() < 0.3:
            ops.append((c, n, rng.choice('01')))
        elif c == 'samefile':
            ops.append((c, n, name(rng)))
        elif c in ('write_text', 'write_bytes'):
            # a FIFO would block the open
            n = n if n != 'fifo' else 'f'
            ops.append((c, n, rng.choice(['', 'new', 'x\u00e9y\n'])))
        elif c in ('read_text', 'read_bytes', 'open_read'):
            ops.append((c, n if n != 'fifo' else 'g.txt'))
        elif c in ('glob', 'rglob'):
            ops.append((c, rng.choice(['.', 'd', '', 'missing', 'f', 'D',
                                       'ld']),
                        rng.choice(GLOBS), rng.choice([NONE, NONE, '1', '0'])))
        elif c == 'walk':
            ops.append((c, rng.choice(['.', 'd', 'missing', 'ld', 'f']),
                        rng.choice('01'), rng.choice('01')))
        elif c == 'cwd' or c == 'listing':
            ops.append((c,))
        elif c == 'home':
            ops.append(('setenv', 'HOME', rng.choice(['<root>/d', '/hm',
                                                       '/hm/'])))
            ops.append((c,))
        elif c == 'expanduser':
            ops.append(('setenv', 'HOME', rng.choice(['<root>/d', '/hm/',
                                                       ''])))
            ops.append((c, rng.choice(['~', '~/x', '~/', 'a/~', '~nouser_x/y',
                                       '/~'])))
        elif c == 'resolve':
            ops.append((c, n, rng.choice('01')))
        elif c == 'touch':
            ops.append((c, n, rng.choice('01')))
        elif c == 'mkdir':
            ops.append((c, rng.choice(NAMES + ['n1', 'n1/n2/n3', 'd/new']),
                        rng.choice('01'), rng.choice('01')))
        elif c == 'chmod':
            ops.append((c, n, rng.choice(['755', '700', '744', '711']),
                        rng.choice(['1', '1', '0'])))
        elif c == 'lchmod':
            ops.append((c, n, '755'))
        elif c == 'unlink':
            ops.append((c, n, rng.choice('01')))
        elif c in ('rename', 'replace'):
            ops.append((c, n, rng.choice(NAMES + ['new', 'd/new'])))
        elif c == 'symlink_to':
            ops.append((c, rng.choice(['s1', 'f', 'd/s2', 'missing/s']),
                        rng.choice(['f', 'd', 'nowhere', '<root>/g.txt']).replace(
                            '<root>', ROOT), rng.choice('01')))
        elif c == 'hardlink_to':
            ops.append((c, rng.choice(['h1', 'f', 'd/h2']), name(rng)))
        else:
            ops.append((c, n))
    ops.append(('listing',))
    return ops


def main():
    rng = random.Random(20261226)
    os.umask(0o022)
    cases = []
    for _ in range(700):
        ops = [('reset', 'P')] + case_pure(rng)
        s = PureSession()
        cases.append((ops, [s.run(op) for op in ops]))
    for _ in range(300):
        ops = [('reset', 'P')] + case_pure_related(rng)
        s = PureSession()
        cases.append((ops, [s.run(op) for op in ops]))
    here = os.getcwd()
    old_env = dict(os.environ)
    try:
        for _ in range(500):
            shutil.rmtree(ROOT, ignore_errors=True)
            os.makedirs(ROOT)
            os.chdir(ROOT)
            ops = case_fs(rng)
            s = FsSession()
            res = [s.run(op) for op in ops]
            cases.append((ops, res))
            os.chdir(here)
            os.environ.clear()
            os.environ.update(old_env)
    finally:
        os.chdir(here)
    shutil.rmtree(ROOT, ignore_errors=True)
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/pathlib_goldens.py from CPython %s '
                'pathlib. Do not edit.\n'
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
    b = s.encode('utf-8', 'surrogateescape')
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
