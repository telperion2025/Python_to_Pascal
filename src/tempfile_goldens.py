"""Record CPython tempfile behaviour for the Tempfile unit.

Run with CPython 3.12 (the checked-in .inc was made with 3.12.13):

    python3.12 src/tempfile_goldens.py

Writes units/fpc/Tempfile/tempfile_goldens.inc. Each case is a script of
ops run in /tmp/tmpgold (the working directory during the case). A case
starts with 'reset', which reloads tempfile, points TMPDIR at
/tmp/tmpgold/tmp and seeds the random name sequence
(tempfile._name_sequence) with random.Random(seed), so the 8-character
names are the same in every run. Ops create temporary files and
directories, call their methods and look at the file system. Ops are
joined by #2, an op's fields by #1, and the expected value is the
#2-joined list of op results ('ok', a value, or
'ERR <exception name> <message>').

Host independence: the cases give the owner back every permission
they take away before they write, so they run the same as root and as
another user; TEMP names /tmp/tmpgold/alt, so a case whose
TMPDIR is unusable never reaches the host's /tmp; paths under the root print as '<root>/...'; file
descriptors print as 'int'; data longer than 64 bytes prints as its
length and md5; a text-mode tell() whose cookie carries decoder state
(cookie >= 2**64) prints as 'cookie'. The
default text encoding is the locale's, which is UTF-8 on the hosts the
goldens were made on. umask is 022. All cases are POSIX-only.
"""

import hashlib
import importlib
import io
import os
import random
import shutil
import stat
import sys
import tempfile
import warnings

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'Tempfile', 'tempfile_goldens.inc')

ROOT = '/tmp/tmpgold'
NONE = '\x06'


def unhx(s):
    if s.startswith('R'):
        n, _, seed = s[1:].partition(':')
        seed = bytes.fromhex(seed)
        n = int(n)
        return (seed * (n // len(seed) + 1))[:n]
    return bytes.fromhex(s)


def rel(s):
    if isinstance(s, str) and s.startswith(ROOT):
        return '<root>' + s[len(ROOT):]
    return s


def show(v):
    """repr of a result; long data as length and md5."""
    if isinstance(v, bytes):
        if len(v) > 64:
            return 'bytes:%d:%s' % (len(v), hashlib.md5(v).hexdigest())
        return repr(v)
    if isinstance(v, str):
        if len(v) > 64:
            return 'str:%d:%s' % (len(v), hashlib.md5(
                v.encode('utf-8', 'surrogatepass')).hexdigest())
        return repr(v)
    if isinstance(v, list):
        return '[' + ', '.join(show(x) for x in v) + ']'
    return repr(v)


def walk(d, out):
    """Every path under d with its mode; a directory the owner may not
    read and search is not entered (root could, other users not)."""
    for n in sorted(os.listdir(d)):
        p = os.path.join(d, n)
        st = os.lstat(p)
        out.append('%s %o' % (rel(p), st.st_mode))
        if stat.S_ISDIR(st.st_mode) and st.st_mode & 0o500 == 0o500:
            walk(p, out)


def chmod_tree(p):
    """Give the owner every directory back (before listing it)."""
    if os.path.isdir(p) and not os.path.islink(p):
        os.chmod(p, 0o700)
        for n in os.listdir(p):
            chmod_tree(os.path.join(p, n))


def err(e):
    return 'ERR %s %s' % (type(e).__name__, rel(str(e)).replace(ROOT,
                                                                 '<root>'))


def data(s):
    """'t:<utf-8 hex>' is text, 'b:<hex>' bytes."""
    if s.startswith('t:'):
        return unhx(s[2:]).decode('utf-8')
    return unhx(s[2:])


def opt(s):
    return None if s == NONE else s


def optdir(s):
    if s == NONE:
        return None
    return s.replace('<root>', ROOT)


class Session:
    def __init__(self):
        self.objs = {}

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
            chmod_tree(ROOT)
            shutil.rmtree(ROOT, ignore_errors=True)
            os.mkdir(ROOT)
            os.mkdir(ROOT + '/tmp')
            os.mkdir(ROOT + '/alt')
            os.chdir(ROOT)
            importlib.reload(tempfile)
            for v in ('TMPDIR', 'TEMP', 'TMP'):
                os.environ.pop(v, None)
            os.environ['TMPDIR'] = ROOT + '/tmp'
            # the fallback when TMPDIR is unusable, so that no case
            # reaches the host's /tmp
            os.environ['TEMP'] = ROOT + '/alt'
            ns = tempfile._RandomNameSequence()
            ns._rng = random.Random(int(a[0]))
            ns._rng_pid = os.getpid()
            tempfile._name_sequence = ns
            return 'ok'
        if k == 'env':
            if a[1] == NONE:
                os.environ.pop(a[0], None)
            else:
                os.environ[a[0]] = a[1].replace('<root>', ROOT)
            return 'ok'
        if k == 'settempdir':
            tempfile.tempdir = optdir(a[0])
            return 'ok'
        if k == 'tempdir':
            return repr(rel(tempfile.tempdir))
        if k == 'mkdir':
            os.mkdir(a[0])
            os.chmod(a[0], int(a[1], 8))
            return 'ok'
        if k == 'mkfile':
            with open(a[0], 'wb') as fh:
                fh.write(unhx(a[1]))
            return 'ok'
        if k == 'exists':
            return str(os.path.lexists(a[0].replace('<root>', ROOT)))
        if k == 'listdir':
            p = a[0].replace('<root>', ROOT)
            if not os.path.isdir(p):
                return 'missing'
            return ' '.join(sorted(os.listdir(p)))
        if k == 'walk':
            out = []
            walk(ROOT, out)
            return '\x03'.join(sorted(out))
        if k == 'readfile':
            with open(a[0].replace('<root>', ROOT), 'rb') as fh:
                return show(fh.read())
        if k == 'gettempdir':
            return repr(rel(tempfile.gettempdir()))
        if k == 'gettempprefix':
            return repr(tempfile.gettempprefix())
        if k == 'mkstemp':
            fd, name = tempfile.mkstemp(opt(a[0]), opt(a[1]), optdir(a[2]),
                                        a[3] == '1')
            os.write(fd, b'abc')
            os.close(fd)
            return '%s %o' % (rel(name), os.stat(name).st_mode)
        if k == 'mkdtemp':
            name = tempfile.mkdtemp(opt(a[0]), opt(a[1]), optdir(a[2]))
            return '%s %o' % (rel(name), os.stat(name).st_mode)
        if k == 'mktemp':
            kw = {}
            if a[0] != NONE:
                kw['suffix'] = a[0]
            if a[1] != NONE:
                kw['prefix'] = a[1]
            return repr(rel(tempfile.mktemp(dir=optdir(a[2]), **kw)))
        if k == 'ntf':
            f = tempfile.NamedTemporaryFile(
                mode=a[1], buffering=int(a[2]), encoding=opt(a[3]),
                newline=opt(a[4]), suffix=opt(a[5]), prefix=opt(a[6]),
                dir=optdir(a[7]), delete=a[8] == '1', errors=opt(a[9]),
                delete_on_close=a[10] == '1')
            self.objs[a[0]] = f
            return repr(rel(f.name))
        if k == 'tf':
            f = tempfile.TemporaryFile(
                mode=a[1], buffering=int(a[2]), encoding=opt(a[3]),
                newline=opt(a[4]), suffix=opt(a[5]), prefix=opt(a[6]),
                dir=optdir(a[7]), errors=opt(a[8]))
            self.objs[a[0]] = f
            return 'ok'
        if k == 'stf':
            f = tempfile.SpooledTemporaryFile(
                max_size=int(a[1]), mode=a[2], buffering=int(a[3]),
                encoding=opt(a[4]), newline=opt(a[5]), suffix=opt(a[6]),
                prefix=opt(a[7]), dir=optdir(a[8]), errors=opt(a[9]))
            self.objs[a[0]] = f
            return 'ok'
        if k == 'td':
            d = tempfile.TemporaryDirectory(
                opt(a[1]), opt(a[2]), optdir(a[3]),
                ignore_cleanup_errors=a[4] == '1', delete=a[5] == '1')
            self.objs[a[0]] = d
            return repr(rel(d.name))
        if k == 'bytes':
            return show(tempfile.gettempdirb().replace(
                ROOT.encode(), b'<root>')) + show(tempfile.gettempprefixb())
        # operations on an object
        o = self.objs[a[0]]
        a = a[1:]
        if k == 'disk':
            # what has reached the file, without a flush
            with open(o.name, 'rb') as fh:
                return show(fh.read())
        if k == 'read1':
            return show(o.read1(int(a[0])))
        if k == 'peek':
            return show(o.peek(int(a[0])))
        if k in ('readinto', 'readinto1'):
            b = bytearray(int(a[0]))
            n = getattr(o, k)(b)
            return '%r %s' % (n, show(bytes(b[:n])))
        if k == 'detach':
            self.kept = o.detach()
            return type(self.kept).__name__
        if k == 'reconfigure':
            kw = {}
            if a[0] != NONE:
                kw['encoding'] = a[0]
            if a[1] != NONE:
                kw['errors'] = a[1]
            if a[2] != NONE:
                kw['newline'] = a[2]
            if a[3] != NONE:
                kw['line_buffering'] = a[3] == '1'
            if a[4] != NONE:
                kw['write_through'] = a[4] == '1'
            return repr(o.reconfigure(**kw))
        if k == 'del':
            del self.objs[op[1]]
            del o
            return 'ok'
        if k == 'write':
            return repr(o.write(data(a[0])))
        if k == 'writelines':
            return repr(o.writelines([data(x) for x in a]))
        if k == 'read':
            return show(o.read(int(a[0])))
        if k == 'readline':
            return show(o.readline(int(a[0])))
        if k == 'readlines':
            return show(o.readlines(int(a[0])))
        if k == 'iter':
            return show(list(o))
        if k == 'seek':
            return repr(o.seek(int(a[0]), int(a[1])))
        if k == 'tell':
            t = o.tell()
            return 'cookie' if t >= 2 ** 64 else repr(t)
        if k == 'truncate':
            if a[0] == NONE:
                return repr(o.truncate())
            return repr(o.truncate(int(a[0])))
        if k == 'flush':
            return repr(o.flush())
        if k == 'close':
            return repr(o.close())
        if k == 'cleanup':
            return repr(o.cleanup())
        if k == 'enter':
            r = o.__enter__()
            if isinstance(r, str):
                return repr(rel(r))
            return 'self' if r is o else 'other'
        if k == 'exit':
            return repr(o.__exit__(None, None, None))
        if k == 'rollover':
            return repr(o.rollover())
        if k == 'fileno':
            r = o.fileno()
            return 'int' if isinstance(r, int) else repr(r)
        if k == 'repr':
            return rel(repr(o)).replace(ROOT, '<root>')
        if k == 'attr':
            v = getattr(o, a[0])
            if callable(v):
                v = v()
            if a[0] == 'name':
                if isinstance(v, int) and not isinstance(v, bool):
                    return 'int'
                return repr(rel(v))
            if a[0] == '_rolled':
                return repr(v)
            return repr(v)
        raise AssertionError(k)


# ---- case generators ----

TEXT_ATOMS = ['a', 'b', 'Zz', ' ', '\n', '\r', '\r\n', '\t', 'caf\xe9',
              '\u20ac', '\U0001f600', 'line', '\n\n', 'xy\r']
NAMES_SUF = [NONE, '', '.txt', '_s', '.d']
NAMES_PRE = [NONE, '', 'pre_', 'x.', 'tmp']
DIRS = [NONE, NONE, NONE, '<root>/tmp', '<root>/d', 'd', 'missing']
B_MODES = ['w+b', 'w+b', 'wb', 'rb+', 'r+b', 'rb', 'ab', 'a+b', 'xb',
           'x+b', 'b+w']
T_MODES = ['w+', 'w+', 'w', 'r+', 'r', 'a+', 'a', 'x+', 'w+t', 'tw+']
BAD_MODES = ['q', 'rw', 'w+bt', '', 'rU', 'r++', 'U']
ENCODINGS = [NONE, NONE, 'utf-8', 'UTF-8', 'utf8', 'latin-1', 'ascii',
             'bogus']
ERRORS = [NONE, NONE, 'strict', 'replace', 'ignore']
NEWLINES = [NONE, NONE, '', '\n', '\r', '\r\n', 'x']


def hexs(b):
    return b.hex()


def rtext(rng, n=None):
    if n is None:
        n = rng.choice([0, 1, 2, 3, 5, 8, 20])
    return ''.join(rng.choice(TEXT_ATOMS) for _ in range(n))


def rbytes(rng, n=None):
    if n is None:
        n = rng.choice([0, 1, 3, 7, 30, 100, 5000, 9000])
    if n > 64:
        seed = bytes(rng.randrange(256) for _ in range(11))
        return 'R%d:%s' % (n, seed.hex())
    return bytes(rng.randrange(256) for _ in range(n)).hex()


def wdata(rng, binary):
    if binary:
        return 'b:' + rbytes(rng)
    t = rtext(rng)
    if rng.random() < 0.08:
        return 't:R%d:71' % rng.choice([70, 9000])
    return 't:' + hexs(t.encode('utf-8'))


def setup(rng):
    ops = [('reset', str(rng.randrange(1 << 30)))]
    ops.append(('mkdir', 'd', '755'))
    return ops


def file_ops(rng, slot, binary, n, spooled=False):
    ops = []
    for _ in range(n):
        r = rng.random()
        if r < 0.25:
            ops.append(('write', slot, wdata(rng, binary)))
        elif r < 0.30:
            ops.append(('writelines', slot) + tuple(
                wdata(rng, binary) for _ in range(rng.choice([0, 1, 3]))))
        elif r < 0.40:
            ops.append(('read', slot, str(rng.choice([-1, -1, 0, 1, 2, 5,
                                                      100]))))
        elif r < 0.46:
            ops.append(('readline', slot, str(rng.choice([-1, -1, 0, 1,
                                                          3]))))
        elif r < 0.49:
            # a text file's readlines(hint) that stops before EOF leaves
            # a stale tell() snapshot in CPython (undefined behaviour in
            # textio.c), so text files get no positive hint
            ops.append(('readlines', slot, str(rng.choice(
                [-1, 0, 1, 4] if binary else [-1, 0]))))
        elif r < 0.51:
            ops.append(('iter', slot))
        elif r < 0.62:
            # whence 3/4 are SEEK_DATA/SEEK_HOLE for a binary file on
            # Linux: not portable, so only text files get them
            w = rng.choice([0, 0, 0, 1, 2] + ([] if binary else [3]))
            if binary:
                off = rng.choice([0, 0, 1, 2, 5, -1, -3, 100])
            else:
                off = 0 if rng.random() < 0.7 else rng.choice([1, 3, -1])
            ops.append(('seek', slot, str(off), str(w)))
        elif r < 0.70:
            ops.append(('tell', slot))
        elif r < 0.75:
            ops.append(('truncate', slot, rng.choice([NONE, '0', '2', '50',
                                                      '-1'])))
        elif r < 0.78:
            ops.append(('flush', slot))
        elif r < 0.80:
            ops.append(('close', slot))
        elif r < 0.83 and spooled:
            ops.append(('rollover', slot))
        else:
            ops.append(('attr', slot, rng.choice(
                ['closed', 'mode', 'name', 'encoding', 'errors', 'newlines',
                 'readable', 'writable', 'seekable', 'isatty'] +
                (['_rolled'] if spooled else []))))
    return ops


def pick_mode(rng):
    r = rng.random()
    if r < 0.5:
        return rng.choice(B_MODES), True
    if r < 0.97:
        return rng.choice(T_MODES), False
    return rng.choice(BAD_MODES), False


def text_kw(rng, binary):
    if binary and rng.random() < 0.95:
        return NONE, NONE, NONE
    enc = rng.choice(ENCODINGS)
    if enc == 'bogus' and rng.random() < 0.6:
        enc = NONE
    nl = rng.choice(NEWLINES)
    if nl == 'x' and rng.random() < 0.6:
        nl = NONE
    return enc, nl, rng.choice(ERRORS)


def buffering(rng, binary):
    if rng.random() < 0.85:
        return '-1'
    return rng.choice(['0', '1', '4096'])


def case_names(rng):
    ops = setup(rng)
    for _ in range(rng.randint(2, 10)):
        r = rng.random()
        if r < 0.25:
            ops.append(('mkstemp', rng.choice(NAMES_SUF),
                        rng.choice(NAMES_PRE), rng.choice(DIRS),
                        rng.choice('01')))
        elif r < 0.45:
            ops.append(('mkdtemp', rng.choice(NAMES_SUF),
                        rng.choice(NAMES_PRE), rng.choice(DIRS)))
        elif r < 0.55:
            ops.append(('mktemp', rng.choice(NAMES_SUF),
                        rng.choice(NAMES_PRE), rng.choice(DIRS)))
        elif r < 0.65:
            ops.append(('gettempdir',))
        elif r < 0.70:
            ops.append(('gettempprefix',))
        elif r < 0.78:
            ops.append(('settempdir', rng.choice([NONE, '<root>/d', 'd',
                                                  '<root>/missing'])))
        elif r < 0.84:
            ops.append(('tempdir',))
        elif r < 0.92:
            ops.append(('env', rng.choice(['TMPDIR', 'TMP']),
                        rng.choice([NONE, '<root>/d', '<root>/missing',
                                    '<root>/d/', '', 'd'])))
            ops.append(('settempdir', NONE))
        else:
            ops.append(('listdir', rng.choice(['<root>/tmp', '<root>/d'])))
    ops.append(('walk',))
    return ops


def case_ntf(rng):
    ops = setup(rng)
    for i in range(rng.choice([1, 1, 2])):
        slot = 'f%d' % i
        mode, binary = pick_mode(rng)
        enc, nl, errs = text_kw(rng, binary)
        d = rng.choice([NONE, NONE, NONE, '<root>/d', 'd', NONE, 'missing'])
        ops.append(('ntf', slot, mode, buffering(rng, binary), enc, nl,
                    rng.choice(NAMES_SUF), rng.choice(NAMES_PRE), d,
                    rng.choice('110'), errs, rng.choice('110')))
        if rng.random() < 0.3:
            ops.append(('enter', slot))
        ops += file_ops(rng, slot, binary, rng.randint(1, 12))
        if rng.random() < 0.5:
            ops.append(('flush', slot))
            ops.append(('listdir', '<root>/tmp'))
            ops.append(('listdir', '<root>/d'))
        end = rng.random()
        if end < 0.3:
            ops.append(('close', slot))
        elif end < 0.55:
            ops.append(('exit', slot))
        elif end < 0.8:
            ops.append(('del', slot))
        ops.append(('attr', slot, 'closed') if end < 0.55 else
                   ('listdir', '<root>/tmp'))
        ops.append(('listdir', '<root>/tmp'))
        ops.append(('listdir', '<root>/d'))
    return ops


def case_tf(rng):
    ops = setup(rng)
    slot = 'f0'
    mode, binary = pick_mode(rng)
    enc, nl, errs = text_kw(rng, binary)
    ops.append(('tf', slot, mode, buffering(rng, binary), enc, nl,
                rng.choice(NAMES_SUF), rng.choice(NAMES_PRE),
                rng.choice([NONE, NONE, '<root>/d', 'missing']), errs))
    ops += file_ops(rng, slot, binary, rng.randint(1, 14))
    ops.append(('listdir', '<root>/tmp'))
    ops.append(('close', slot))
    ops.append(('mkstemp', NONE, NONE, NONE, '0'))
    return ops


def case_stf(rng):
    ops = setup(rng)
    slot = 's0'
    r = rng.random()
    if r < 0.5:
        mode, binary = rng.choice(['w+b', 'w+b', 'wb', 'rb+']), True
    elif r < 0.95:
        mode, binary = rng.choice(['w+', 'w+', 'w', 'r+', 'a+']), False
    else:
        # the BytesIO/TextIOWrapper choice only looks for 'b'
        mode = rng.choice(BAD_MODES)
        binary = 'b' in mode
    enc, nl, errs = text_kw(rng, binary)
    if enc == 'bogus':
        enc = 'utf-8'
    ops.append(('stf', slot, str(rng.choice([0, 0, 1, 5, 20, 100, 10000])),
                mode, '-1', enc, nl, rng.choice(NAMES_SUF),
                rng.choice(NAMES_PRE), rng.choice([NONE, NONE, '<root>/d']),
                errs))
    if rng.random() < 0.2:
        ops.append(('enter', slot))
    ops += file_ops(rng, slot, binary, rng.randint(1, 14), spooled=True)
    if rng.random() < 0.3:
        ops.append(('fileno', slot))
    ops.append(('attr', slot, '_rolled'))
    ops.append(('attr', slot, 'name'))
    if rng.random() < 0.3:
        ops.append(('exit', slot))
        ops.append(('attr', slot, 'closed'))
    ops.append(('listdir', '<root>/tmp'))
    return ops


def case_td(rng):
    ops = setup(rng)
    n = rng.choice([1, 1, 2])
    for i in range(n):
        slot = 't%d' % i
        ops.append(('td', slot, rng.choice(NAMES_SUF), rng.choice(NAMES_PRE),
                    rng.choice([NONE, NONE, '<root>/d', 'd', 'missing']),
                    rng.choice('01'), rng.choice('110')))
        ops.append(('repr', slot))
        if rng.random() < 0.4:
            ops.append(('enter', slot))
        # fill it from the outside
        for _ in range(rng.randint(0, 3)):
            ops.append(('fill', slot, rng.choice(['f', 'sub/', 'sub/g',
                                                  'ro/', 'ro/h', 'lnk']),
                        rng.choice(['700', '500', '000', '755'])))
        end = rng.random()
        if end < 0.4:
            ops.append(('cleanup', slot))
            if rng.random() < 0.3:
                ops.append(('cleanup', slot))
        elif end < 0.7:
            ops.append(('exit', slot))
        else:
            ops.append(('del', slot))
        ops.append(('walk',))
    return ops


ENCODINGS2 = ['utf-8', 'utf-16', 'utf-16-le', 'utf-32', 'utf-8-sig',
              'cp1252', 'koi8-r', 'shift_jis', 'utf-7', 'iso2022_jp',
              'latin-1', 'hex', 'bogus']
ERRORS2 = [NONE, 'strict', 'replace', 'ignore', 'backslashreplace',
           'xmlcharrefreplace', 'surrogateescape', 'surrogatepass', 'nope']


def case_buffered(rng):
    """The buffers, what only a binary or a text file has, and codecs."""
    ops = setup(rng)
    slot = 'f0'
    binary = rng.random() < 0.5
    spooled = rng.random() < 0.3
    mode = (rng.choice(['w+b', 'w+b', 'r+b', 'wb', 'a+b']) if binary
            else rng.choice(['w+', 'w+', 'r+', 'w', 'a+']))
    enc = errs = nl = NONE
    if not binary:
        enc = rng.choice(ENCODINGS2)
        errs = rng.choice(ERRORS2)
        nl = rng.choice([NONE, '', '\n', '\r\n'])
    buf = rng.choice(['-1', '-1', '1', '16', '100']
                     + (['0'] if binary else []))
    if spooled:
        ops.append(('stf', slot, str(rng.choice([0, 5, 100, 9000])), mode,
                    buf, enc, nl, NONE, NONE, NONE, errs))
    else:
        ops.append(('ntf', slot, mode, buf, enc, nl, NONE, NONE, NONE, '1',
                    errs, '1'))
    more = ['read1', 'peek', 'readinto', 'readinto1']
    for _ in range(rng.randint(3, 12)):
        r = rng.random()
        if r < 0.45:
            ops += file_ops(rng, slot, binary, 1, spooled)
        elif r < 0.65 and not spooled:
            ops.append(('disk', slot))
        elif r < 0.9 if binary else r < 0.7:
            k = rng.choice(more[:1] + more[2:] if spooled else more)
            ops.append((k, slot, str(rng.choice([0, 1, 3, 20, 200, 9000]))))
        elif not binary and not spooled:
            ops.append(('reconfigure', slot,
                        rng.choice([NONE, NONE] + ENCODINGS2),
                        rng.choice([NONE, NONE] + ERRORS2),
                        rng.choice([NONE, '', '\n', '\r\n']),
                        rng.choice([NONE, '0', '1']),
                        rng.choice([NONE, '0', '1'])))
    if rng.random() < 0.25:
        ops.append(('detach', slot))
        ops += file_ops(rng, slot, binary, 2, spooled)
    if not spooled:
        ops.append(('disk', slot))
        ops.append(('close', slot))
    ops.append(('bytes',))
    ops.append(('listdir', '<root>/tmp'))
    return ops


class TDSession(Session):
    def do(self, op):
        if op[0] == 'fill':
            d = self.objs[op[1]].name
            what, mode = op[2], int(op[3], 8)
            if what == 'lnk':
                os.symlink('/nonexistent', os.path.join(d, 'lnk'))
                return 'ok'
            p = os.path.join(d, what.rstrip('/'))
            parent = os.path.dirname(p)
            if not os.path.isdir(parent):
                os.mkdir(parent)
            os.chmod(parent, 0o700)
            if os.path.lexists(p) and not os.path.islink(p):
                os.chmod(p, 0o700)
            if what.endswith('/'):
                if not os.path.exists(p):
                    os.mkdir(p)
            else:
                with open(p, 'wb') as fh:
                    fh.write(b'data')
            os.chmod(p, mode)
            if parent != d:
                os.chmod(parent, mode | 0o100 if mode else 0o500)
            return 'ok'
        return super().do(op)


def main():
    warnings.simplefilter('ignore')
    # __del__ of a spooled file that was detached or never made
    sys.unraisablehook = lambda info: None
    os.umask(0o022)
    rng = random.Random(20261222)
    gens = [(case_names, 200), (case_ntf, 350), (case_tf, 150),
            (case_stf, 300), (case_td, 200), (case_buffered, 600)]
    cases = []
    for gen, n in gens:
        for _ in range(n):
            ops = gen(rng)
            s = TDSession()
            res = [s.run(op) for op in ops]
            s.objs.clear()
            # ops on a slot whose creation failed (or that was deleted)
            # do nothing: drop them
            keep = [i for i, r in enumerate(res)
                    if not r.startswith('ERR KeyError')]
            cases.append(([ops[i] for i in keep], [res[i] for i in keep]))
    os.chdir('/')
    chmod_tree(ROOT)
    shutil.rmtree(ROOT, ignore_errors=True)
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/tempfile_goldens.py from CPython %s '
                'tempfile. Do not edit.\n'
                '  Ops joined by #2, fields by #1; results likewise. }\n\n'
                % sys.version.split()[0])
        f.write('const\n  TfGoldenCount = %d;\n' % len(cases))
        f.write('  TfGoldenOps: array[0..%d] of string = (\n' %
                (len(cases) - 1))
        f.write(',\n'.join('    ' + lit('\x02'.join(
            '\x01'.join(op) for op in c[0])) for c in cases) + ');\n')
        f.write('  TfGoldenExpected: array[0..%d] of string = (\n' %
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
