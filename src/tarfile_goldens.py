"""Record CPython tarfile behaviour for the TarFileX unit.

Run with CPython 3.12 (the checked-in .inc was made with 3.12.13):

    python3.12 src/tarfile_goldens.py

Writes units/fpc/TarFileX/tarfile_goldens.inc. Each case is a script of
ops run against an in-memory archive (io.BytesIO in CPython, a
TMemoryStream in Pascal). Ops are joined by #2, an op's fields by #1,
and the expected value is the #2-joined list of op results ('ok', a
value, or 'ERR <exception name> <message>').

The bz2 module is blocked (sys.modules['bz2'] = None) for these cases:
CPython then raises CompressionError('bz2 module is not available'), as
the port does on a host without libbz2. tarfile_bz2_goldens.inc is for
hosts with it: the results of the cases that come out differently with
the module, and further cases that use bzip2.

Archives are written by CPython itself through the ops (USTAR, GNU, PAX,
gzip, xz and the stream modes, every TarInfo field), so the Pascal
writer must produce the same bytes (compared by length and MD5, with the
gzip MTIME field zeroed). A raw header builder in this script makes what
tarfile does not write: base-256 and malformed number fields, bad and
signed checksums, old GNU sparse headers, pax sparse 0.0/0.1/1.0, broken
pax records, hdrcharset=BINARY, Solaris and unknown types. Archives are
also truncated and overwritten at random offsets.

Cases that touch the file system (extraction filters, extract,
extractall, add) or the local time zone (list) are POSIX-only; they run
under /tmp/tfgold with umask 022 and TZ=UTC.
"""

import contextlib
import hashlib
import io
import os
import random
import shutil
import stat
import struct
import sys
import time
import warnings

import bz2  # noqa: E402
import tarfile  # noqa: E402

sys.modules['bz2'] = None    # tarfile imports it when it needs it

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'TarFileX', 'tarfile_goldens.inc')

OUT_BZ2 = OUT.replace('tarfile_goldens', 'tarfile_bz2_goldens')

ROOT = '/tmp/tfgold'
DEST = ROOT + '/dest'
SRC = ROOT + '/src'

NONE = '\x06'


def hx(b):
    return b.hex()


def unhx(s):
    """Inverse of pack()."""
    if s.startswith('R'):
        n, _, seed = s[1:].partition(':')
        seed = bytes.fromhex(seed)
        n = int(n)
        return (seed * (n // len(seed) + 1))[:n]
    out = b''
    for tok in s.split('.'):
        if tok.startswith('z'):
            out += b'\0' * int(tok[1:])
        else:
            out += bytes.fromhex(tok)
    return out


def pack(b):
    """Compact op encoding for bytes: 'R<len>:<seed hex>' for a repeated
    seed of up to 64 bytes, else hex chunks and 'z<n>' zero runs joined
    by '.'."""
    if len(b) > 64:
        for p in range(1, 65):
            if (b[:p] * (len(b) // p + 1))[:len(b)] == b:
                return 'R%d:%s' % (len(b), b[:p].hex())
    toks = []
    i = 0
    n = len(b)
    while i < n:
        j = i
        while j < n and b[j] == 0:
            j += 1
        if j - i >= 8:
            toks.append('z%d' % (j - i))
            i = j
            continue
        j = i
        while j < n:
            if b[j] == 0 and b[j:j + 8] == b'\0' * 8 and j + 8 <= n:
                break
            j += 1
        toks.append(b[i:j].hex())
        i = j
    return '.'.join(toks)


def err(e):
    name = type(e).__name__
    if isinstance(e, KeyError):
        msg = str(e.args[0]) if e.args else ''
    elif isinstance(e, EOFError) and not e.args:
        msg = ''
    else:
        msg = str(e)
    return 'ERR %s %s' % (name, msg)


def blob(b):
    if len(b) <= 64:
        return hx(b)
    return '%d:%s' % (len(b), hashlib.md5(b).hexdigest())


def num(v):
    if v is None:
        return NONE
    if isinstance(v, float):
        return repr(v)
    return str(v)


def sval(v):
    return NONE if v is None else v


def fields(ti):
    if ti is None:
        return 'None'
    flags = ''.join('1' if f() else '0' for f in (
        ti.isreg, ti.isdir, ti.issym, ti.islnk, ti.ischr, ti.isblk,
        ti.isfifo, ti.isdev, ti.issparse))
    if ti.sparse is None:
        sp = NONE
    else:
        sp = ';'.join('%d,%d' % tuple(x) for x in ti.sparse)
    pax = '\x04'.join('%s=%s' % kv for kv in ti.pax_headers.items())
    return '\x05'.join([
        ti.name, num(ti.mode), num(ti.uid), num(ti.gid), num(ti.size),
        num(ti.mtime), str(ti.chksum), hx(ti.type), ti.linkname,
        sval(ti.uname), sval(ti.gname), str(ti.devmajor),
        str(ti.devminor), str(ti.offset), str(ti.offset_data), sp, pax,
        flags])


def norm_gz(b):
    # GzipFile and _Stream write time.time() into MTIME (bytes 4..8)
    if b[:3] == b'\x1f\x8b\x08' and len(b) >= 8:
        b = b[:4] + b'\0\0\0\0' + b[8:]
    return b


def parse_num(s):
    if s == NONE:
        return None
    if any(c in s for c in '.en') and not s.startswith('-0x'):
        return float(s)
    return int(s)


def make_info(f):
    """TarInfo from the 12 spec fields."""
    ti = tarfile.TarInfo(f[0])
    ti.mode = parse_num(f[1])
    ti.uid = parse_num(f[2])
    ti.gid = parse_num(f[3])
    ti.size = int(f[4])
    ti.mtime = parse_num(f[5])
    ti.type = unhx(f[6])
    ti.linkname = f[7]
    ti.uname = sval(f[8]) if f[8] != NONE else None
    ti.gname = sval(f[9]) if f[9] != NONE else None
    ti.devmajor = int(f[10])
    ti.devminor = int(f[11])
    ti.pax_headers = parse_pax(f[12])
    return ti


def parse_pax(s):
    d = {}
    if s:
        for kv in s.split('\x04'):
            k, _, v = kv.partition('=')
            d[k] = v
    return d


def normalize_owner(ti):
    ti.uid = 0
    ti.gid = 0
    ti.uname = 'u'
    ti.gname = 'g'
    return ti


def walk(dest):
    out = []
    paths = []
    for root, dirs, files in os.walk(dest):
        for n in dirs + files:
            paths.append(os.path.join(root, n))
    paths.sort(key=lambda p: os.fsencode(p))
    for p in paths:
        st = os.lstat(p)
        rel = os.path.relpath(p, dest)
        m = st.st_mode
        if stat.S_ISLNK(m):
            out.append('l %s -> %s' % (rel, os.readlink(p)))
        elif stat.S_ISDIR(m):
            mt = int(st.st_mtime)
            out.append('d %s %o %s' % (rel, m & 0o7777,
                                       mt if mt < 1500000000 else 'now'))
        elif stat.S_ISREG(m):
            with open(p, 'rb') as fh:
                data = fh.read()
            mt = int(st.st_mtime)
            out.append('f %s %o %d %s %s' % (rel, m & 0o7777, st.st_nlink,
                                             blob(data),
                                             mt if mt < 1500000000 else
                                             'now'))
        elif stat.S_ISFIFO(m):
            out.append('p %s %o' % (rel, m & 0o7777))
        else:
            out.append('? %s' % rel)
    return '\x03'.join(out)


class Session:
    def __init__(self):
        self.buf = b''
        self.stream = None
        self.tf = None
        self.ef = None
        self.dbg = None

    def run(self, op):
        self.dbg = io.StringIO()
        try:
            with contextlib.redirect_stderr(self.dbg):
                r = self.do(op)
        except Exception as e:  # noqa: BLE001 - golden records all
            r = err(e)
        d = self.dbg.getvalue()
        if d:
            r += '\x07' + d
        return r

    def do(self, op):
        k = op[0]
        a = op[1:]
        if k == 'clear':
            self.buf = b''
            return 'ok'
        if k == 'load':
            self.buf = unhx(a[0])
            return 'ok'
        if k == 'poke':
            off = int(a[0])
            data = unhx(a[1])
            b = bytearray(self.buf)
            if off < 0:
                off += len(b)
            b[off:off + len(data)] = data
            self.buf = bytes(b)
            return 'ok'
        if k == 'cut':
            self.buf = self.buf[:int(a[0])]
            return 'ok'
        if k == 'app':
            self.buf += unhx(a[0])
            return 'ok'
        if k == 'istar':
            return str(tarfile.is_tarfile(io.BytesIO(self.buf)))
        if k == 'frombuf':
            return fields(tarfile.TarInfo.frombuf(unhx(a[0]), a[1], a[2]))
        if k == 'tobuf':
            ti = make_info(a[:13])
            return blob(ti.tobuf(int(a[13]), a[14], a[15]))
        if k == 'filter':
            ti = make_info(a[1:14])
            f = {'data': tarfile.data_filter, 'tar': tarfile.tar_filter,
                 'fully_trusted': tarfile.fully_trusted_filter}[a[0]]
            return fields(f(ti, DEST))
        if k == 'open0':
            self.tf = None
            self.tf = tarfile.open(mode=a[0])
            return 'ok'
        if k == 'open':
            mode, fmt, enc, errs, igz, pax, level, preset, elev, bufsize, \
                dbg = a
            kw = {}
            if fmt != NONE:
                kw['format'] = int(fmt)
            if enc != NONE:
                kw['encoding'] = enc
            kw['errors'] = errs
            if igz != NONE:
                kw['ignore_zeros'] = igz == '1'
            if pax != NONE:
                kw['pax_headers'] = parse_pax(pax)
            if level != NONE:
                kw['compresslevel'] = int(level)
            if preset != NONE:
                kw['preset'] = int(preset)
            if elev != NONE:
                kw['errorlevel'] = int(elev)
            if dbg != NONE:
                kw['debug'] = int(dbg)
            if bufsize != NONE:
                kw['bufsize'] = int(bufsize)
            self.stream = io.BytesIO(self.buf)
            self.tf = None
            self.ef = None
            self.tf = tarfile.open(fileobj=self.stream, mode=mode, **kw)
            return 'ok'
        if k == 'rmdest':
            shutil.rmtree(ROOT, ignore_errors=True)
            os.makedirs(DEST)
            os.makedirs(SRC)
            return 'ok'
        if k == 'walk':
            return walk(DEST)
        if k == 'mkfile':
            p = os.path.join(SRC, a[0])
            with open(p, 'wb') as fh:
                fh.write(unhx(a[1]))
            os.chmod(p, int(a[2], 8))
            os.utime(p, (int(a[3]), int(a[3])))
            return 'ok'
        if k == 'mkdir':
            p = os.path.join(SRC, a[0])
            os.mkdir(p)
            os.chmod(p, int(a[1], 8))
            return 'ok'
        if k == 'mklink':
            os.symlink(a[1], os.path.join(SRC, a[0]))
            return 'ok'
        if k == 'mkhard':
            os.link(os.path.join(SRC, a[1]), os.path.join(SRC, a[0]))
            return 'ok'
        if k == 'mkfifo':
            p = os.path.join(SRC, a[0])
            os.mkfifo(p)
            os.chmod(p, int(a[1], 8))
            os.utime(p, (int(a[2]), int(a[2])))
            return 'ok'
        if k == 'settime':
            p = os.path.join(SRC, a[0])
            os.utime(p, (int(a[1]), int(a[1])), follow_symlinks=False)
            return 'ok'
        tf = self.tf
        if tf is None:
            return 'notf'
        if k == 'close':
            tf.close()
            self.buf = norm_gz(self.stream.getvalue())
            return blob(self.buf)
        if k == 'abandon':
            tf.__exit__(ValueError, ValueError(), None)
            self.buf = norm_gz(self.stream.getvalue())
            return blob(self.buf)
        if k == 'names':
            return '\x03'.join(tf.getnames())
        if k == 'members':
            return '\x03'.join(fields(m) for m in tf.getmembers())
        if k == 'getmember':
            return fields(tf.getmember(a[0]))
        if k == 'next':
            return fields(tf.next())
        if k == 'iter':
            return '\x03'.join(m.name for m in tf)
        if k == 'list':
            raw = io.BytesIO()
            w = io.TextIOWrapper(raw, encoding='utf-8', newline='\n')
            try:
                with contextlib.redirect_stdout(w):
                    tf.list(verbose=a[0] == '1')
            finally:
                w.flush()
                out = raw.getvalue().decode('utf-8')
                w.detach()
            return out
        if k == 'xf':
            self.ef = None
            self.ef = tf.extractfile(a[0])
            return 'None' if self.ef is None else 'ok'
        if k == 'xfi':
            self.ef = None
            self.ef = tf.extractfile(tf.getmembers()[int(a[0])])
            return 'None' if self.ef is None else 'ok'
        if k.startswith('ef') and self.ef is None:
            return 'noef'
        if k == 'efread':
            return blob(self.ef.read(int(a[0])))
        if k == 'efall':
            return blob(self.ef.read())
        if k == 'efline':
            return blob(self.ef.readline(int(a[0])))
        if k == 'efseek':
            return str(self.ef.seek(int(a[0]), int(a[1])))
        if k == 'eftell':
            return str(self.ef.tell())
        if k == 'add':
            ti = make_info(a[:13])
            data = unhx(a[13])
            tf.addfile(ti, io.BytesIO(data) if a[14] == '1' else None)
            return 'ok'
        if k == 'addpath':
            arc = None if a[1] == NONE else a[1]
            tf.add(os.path.join(SRC, a[0]), arc, recursive=a[2] == '1',
                   filter=normalize_owner)
            return 'ok'
        if k == 'xall':
            filt = None if a[0] == NONE else a[0]
            tf.extractall(DEST, numeric_owner=a[1] == '1', filter=filt)
            return 'ok'
        if k == 'x1':
            filt = None if a[1] == NONE else a[1]
            tf.extract(a[0], DEST, set_attrs=a[2] == '1', filter=filt)
            return 'ok'
        raise RuntimeError('unknown op ' + k)


# ---------------------------------------------------------------------
# random building blocks

ASCII_NAMES = ['a.txt', 'b', 'dir/file.bin', 'x/y/z.dat', 'README',
               'with space.txt', 'dots...', '.hidden', 'UPPER.TXT',
               'n', 'tab\tname', 'q"uote', "it's"]
UNI_NAMES = ['caf\u00e9.txt', '\u65e5\u672c/\u8a9e.txt',
             'emoji\U0001F600.bin', '\u00fc\u00f1\u00ee', 'Gr\u00fc\u00dfe/x']
SURR_NAMES = ['bad\udcff.bin', '\udce9t\udce9', 'dir\udc80/f']


def rbytes(rng, n):
    """n pseudo-random bytes: a short random seed repeated."""
    seed = bytes(rng.getrandbits(8) for _ in range(min(n, 13)))
    return (seed * (n // max(1, len(seed)) + 1))[:n]


def long_name(rng, n):
    parts = []
    total = 0
    while total < n:
        seg = 'd' * rng.randint(1, 60)
        parts.append(seg)
        total += len(seg) + 1
    s = '/'.join(parts)
    return s[:n].rstrip('/') or 'x'


def rname(rng, allow_surr=False, allow_uni=True):
    r = rng.random()
    if r < 0.45:
        return rng.choice(ASCII_NAMES)
    if r < 0.6 and allow_uni:
        return rng.choice(UNI_NAMES)
    if r < 0.65 and allow_surr:
        return rng.choice(SURR_NAMES)
    if r < 0.8:
        return long_name(rng, rng.choice([99, 100, 101, 120, 150, 200,
                                          254, 255, 256, 300, 400]))
    if r < 0.88:
        # exactly at the prefix/name split boundary
        return 'p' * rng.choice([154, 155, 156]) + '/' + \
            'n' * rng.choice([99, 100, 101])
    if r < 0.94:
        return 'deep/' * rng.randint(1, 30) + 'leaf'
    return rng.choice(['dir/', 'a/b/', '/abs/path', './rel', 'x//y'])


def rnum(rng, kind):
    r = rng.random()
    if kind == 'id':
        if r < 0.6:
            return str(rng.choice([0, 1, 1000, 65534]))
        if r < 0.7:
            return str(rng.choice([2097151, 2097152, 8 ** 7]))
        if r < 0.8:
            return str(rng.choice([2 ** 31, 2 ** 40, 2 ** 55]))
        if r < 0.9:
            return str(rng.choice([-1, -2 ** 20]))
        return NONE
    if kind == 'mode':
        if r < 0.7:
            return str(rng.choice([0o644, 0o755, 0o600, 0o777, 0o400]))
        if r < 0.85:
            return str(rng.randint(0, 0o7777))
        if r < 0.95:
            return str(rng.choice([0o100644, 0o40755, 2 ** 20 + 5]))
        return NONE
    if kind == 'mtime':
        if r < 0.5:
            return str(rng.randint(0, 2 ** 31))
        if r < 0.65:
            return repr(rng.randint(0, 2 ** 31) + rng.choice([0.5, 0.25,
                                                               0.125]))
        if r < 0.75:
            return str(rng.choice([8 ** 11 - 1, 8 ** 11, 2 ** 40]))
        if r < 0.85:
            return str(rng.choice([-1, -1000]))
        if r < 0.9:
            return repr(rng.choice([1.0, 0.0, 1e10, -0.5, 2.5]))
        if r < 0.95:
            return str(rng.randint(0, 10 ** 6))
        return NONE
    if kind == 'dev':
        if r < 0.8:
            return str(rng.randint(0, 300))
        return str(rng.choice([2097151, 2097152, 2 ** 30]))
    raise ValueError(kind)


TYPES = [b'0'] * 10 + [b'5'] * 3 + [b'2'] * 2 + [b'1'] * 2 + \
    [b'3', b'4', b'6', b'7', b'\0', b'Z']


def rspec(rng, allow_surr=False, data_len=None):
    """Spec fields for a TarInfo plus its data."""
    t = rng.choice(TYPES)
    name = rname(rng, allow_surr)
    if data_len is None:
        r = rng.random()
        if r < 0.3:
            data_len = 0
        elif r < 0.7:
            data_len = rng.randint(1, 600)
        elif r < 0.9:
            data_len = rng.choice([511, 512, 513, 1024, 10240, 10241])
        else:
            data_len = rng.randint(600, 20000)
    data = rbytes(rng, (min(data_len, 64)))
    data = (data * (data_len // max(1, len(data)) + 1))[:data_len]
    has_data = t in (b'0', b'7', b'\0', b'Z') or rng.random() < 0.05
    size = data_len if has_data else (0 if rng.random() < 0.9 else 7)
    if not has_data:
        data = b''
    link = ''
    if t in (b'1', b'2'):
        link = rng.choice(['a.txt', 'dir/file.bin', '../up', '/abs/t',
                           long_name(rng, rng.choice([100, 101, 200])),
                           'caf\u00e9', 'x'])
    uname = rng.choice(['', 'root', 'user', 'u' * 32, 'u' * 33,
                        '\u00f1ame', NONE] + ([''] * 4))
    gname = rng.choice(['', 'wheel', 'g' * 40, 'gr\u00fc', NONE] + [''] * 4)
    pax = ''
    if rng.random() < 0.15:
        items = rng.sample([('comment', 'hello'), ('path', 'pax/name'),
                            ('mtime', '1234.5'), ('uid', '77'),
                            ('linkpath', 'pax-link'), ('uname', 'paxu'),
                            ('atime', '1.25'), ('custom.key', 'v\u00e9')],
                           rng.randint(1, 3))
        pax = '\x04'.join('%s=%s' % kv for kv in items)
    spec = (name, rnum(rng, 'mode'), rnum(rng, 'id'), rnum(rng, 'id'),
            str(size), rnum(rng, 'mtime'), hx(t), link, uname, gname,
            rnum(rng, 'dev'), rnum(rng, 'dev'), pax)
    return spec, data, has_data


def sane_spec(rng, name=None, t=b'0', data=b'', link='', mode=0o644,
              mtime=1000000, uid=0, gid=0, uname='', gname='', pax=''):
    return (name if name is not None else rname(rng, allow_uni=True),
            str(mode), str(uid), str(gid), str(len(data)), str(mtime),
            hx(t), link, uname, gname, '0', '0', pax), data


def open_op(mode, fmt=NONE, enc=NONE, errs='surrogateescape', igz=NONE,
            pax=NONE, level=NONE, preset=NONE, elev=NONE, bufsize=NONE,
            dbg=NONE):
    return ('open', mode, fmt, enc, errs, igz, pax, level, preset, elev,
            bufsize, dbg)


def read_ops(rng, nmembers=8):
    ops = []
    r = rng.random()
    if r < 0.3:
        ops.append(('members',))
    elif r < 0.5:
        ops.append(('names',))
        ops.append(('members',))
    elif r < 0.7:
        for _ in range(rng.randint(1, 4)):
            ops.append(('next',))
        ops.append(('names',))
    else:
        ops.append(('iter',))
        ops.append(('members',))
    for _ in range(rng.randint(0, 4)):
        idx = rng.randint(0, max(0, nmembers - 1))
        if rng.random() < 0.08:
            idx = nmembers + 3
        ops.append(('xfi', str(idx)))
        for _ in range(rng.randint(1, 4)):
            q = rng.random()
            if q < 0.4:
                ops.append(('efread', str(rng.choice([0, 1, 10, 100, 511,
                                                      512, 5000]))))
            elif q < 0.6:
                ops.append(('efall',))
            elif q < 0.75:
                ops.append(('efseek', str(rng.randint(-20, 3000)),
                            str(rng.choice([0, 0, 1, 2]))))
            elif q < 0.85:
                ops.append(('eftell',))
            else:
                ops.append(('efline', str(rng.choice([-1, 5, 100]))))
    return ops


# ---------------------------------------------------------------------
# case families

def case_write(rng):
    fmt = rng.choice(['0', '1', '2', '2', NONE])
    wmode = rng.choice(['w', 'w', 'w:', 'x', 'w:gz', 'w:gz', 'w:xz',
                        'w|', 'w|gz', 'w|xz', 'x:gz', 'x:xz', 'w:bz2'])
    enc = rng.choice([NONE, NONE, NONE, 'latin-1', 'ascii', 'utf-8'])
    errs = rng.choice(['surrogateescape'] * 3 + ['strict', 'replace'])
    pax = NONE
    if rng.random() < 0.15:
        pax = rng.choice(['comment=global', 'a=1\x04b=\u00e9',
                          'path=gpath', 'mtime=99.5\x04uid=12'])
    level = NONE
    preset = NONE
    if 'gz' in wmode and rng.random() < 0.6:
        level = str(rng.randint(0, 9))
    if wmode.endswith('xz') and ':' in wmode and rng.random() < 0.5:
        preset = str(rng.randint(0, 6))
    bufsize = NONE
    if '|' in wmode and rng.random() < 0.5:
        bufsize = str(rng.choice([512, 1000, 20480]))
    ops = [('clear',), open_op(wmode, fmt, enc, errs, NONE, pax, level,
                               preset, NONE, bufsize)]
    n = rng.randint(1, 7)
    for _ in range(n):
        spec, data, has = rspec(rng, allow_surr=errs == 'surrogateescape')
        ops.append(('add',) + spec + (pack(data), '1' if has else '0'))
    ops.append(('close',))
    rmode = rng.choice(['r', 'r', 'r:*', 'r|*'])
    if rng.random() < 0.3:
        rmode = {'w': 'r:', 'w:': 'r:', 'x': 'r:', 'w:gz': 'r:gz',
                 'x:gz': 'r:gz', 'w:xz': 'r:xz', 'x:xz': 'r:xz',
                 'w|': 'r|', 'w|gz': 'r|gz', 'w|xz': 'r|xz',
                 'w:bz2': 'r'}[wmode]
    rerrs = errs if rng.random() < 0.8 else rng.choice(['strict',
                                                         'surrogateescape'])
    ops.append(open_op(rmode, NONE, enc, rerrs,
                       rng.choice([NONE, NONE, '1'])))
    ops += read_ops(rng, n)
    if rng.random() < 0.3:
        ops.append(('list', '0'))
    ops.append(('close',))
    return ops


# raw header builder ---------------------------------------------------

def oct_field(v, n):
    return b'%0*o\0' % (n - 1, v)


def b256(v, n):
    if v >= 0:
        out = bytearray([0o200])
    else:
        out = bytearray([0o377])
        v = 256 ** n + v
    for _ in range(n - 1):
        out.insert(1, v & 0xff)
        v >>= 8
    return bytes(out)


def raw_header(name=b'a.txt', mode=None, uid=None, gid=None, size=0,
               mtime=None, chk='auto', typ=b'0', link=b'',
               magic=b'ustar\x0000', uname=b'', gname=b'', devmaj=None,
               devmin=None, prefix=b'', tail=None):
    def fld(v, n, default):
        if v is None:
            v = default
        if isinstance(v, int):
            return oct_field(v, n)
        return (v + b'\0' * n)[:n]
    parts = [
        (name + b'\0' * 100)[:100],
        fld(mode, 8, 0o644), fld(uid, 8, 0), fld(gid, 8, 0),
        fld(size, 12, 0), fld(mtime, 12, 1000000),
        b'        ', (typ + b'\0')[:1], (link + b'\0' * 100)[:100],
        (magic + b'\0' * 8)[:8], (uname + b'\0' * 32)[:32],
        (gname + b'\0' * 32)[:32],
        fld(devmaj, 8, 0), fld(devmin, 8, 0)]
    if tail is not None:
        parts.append((tail + b'\0' * 167)[:167])
    else:
        parts.append((prefix + b'\0' * 155)[:155] + b'\0' * 12)
    buf = b''.join(parts)
    assert len(buf) == 512, len(buf)
    if chk == 'auto':
        c = 256 + sum(buf[:148]) + sum(buf[156:])
        cf = b'%06o\0 ' % c
    elif chk == 'signed':
        c = 256 + sum(struct.unpack('148b', buf[:148])) + \
            sum(struct.unpack('356b', buf[156:]))
        cf = b'%06o\0 ' % (c & 0o777777) if c >= 0 else b'-%05o\0 ' % -c
    elif chk == 'bad':
        c = 256 + sum(buf[:148]) + sum(buf[156:]) + 1
        cf = b'%06o\0 ' % c
    elif chk == 'spaces':
        c = 256 + sum(buf[:148]) + sum(buf[156:])
        cf = b'  %o \0' % c
        cf = (cf + b' ' * 8)[:8]
    else:
        cf = (chk + b'\0' * 8)[:8]
    return buf[:148] + cf + buf[156:]


def data_blocks(data):
    r = len(data) % 512
    return data + (b'\0' * (512 - r) if r else b'')


def pax_records(items, bogus=None):
    out = b''
    for k, v in items:
        rec_body = b' ' + k + b'=' + v + b'\n'
        n = len(rec_body)
        p = 0
        while True:
            m = n + len(str(p))
            if m == p:
                break
            p = m
        out += str(p).encode() + rec_body
    if bogus is not None:
        out += bogus
    return out


def pax_member(items, typ=b'x', bogus=None):
    payload = pax_records(items, bogus)
    return raw_header(b'././@PaxHeader', size=len(payload), typ=typ) + \
        data_blocks(payload)


def eoa(n=2):
    return b'\0' * (512 * n)


def crafted_archive(rng):
    """A raw archive (bytes) mixing odd headers."""
    out = b''
    for _ in range(rng.randint(1, 5)):
        r = rng.random()
        data = rbytes(rng, (rng.choice(
            [0, 1, 5, 100, 512, 700])))
        if r < 0.1:
            # base-256 numbers
            out += raw_header(b'b256', uid=b256(rng.choice([5, 2 ** 30,
                                                           -3]), 8),
                              size=b256(len(data), 12),
                              mtime=b256(rng.choice([-1, 2 ** 40, 7]), 12),
                              devmaj=b256(9, 8)) + data_blocks(data)
        elif r < 0.18:
            # odd octal text: spaces, leading blanks, garbage, 0o prefix
            f = rng.choice([b' 644 ', b'0o17', b'1_0', b'+7', b'-7',
                            b'8', b'abc', b'\xff', b'', b'   ', b'7 7'])
            which = rng.choice(['mode', 'uid', 'mtime', 'size', 'dev'])
            kw = {which if which != 'dev' else 'devmaj': f}
            if which == 'size':
                kw['size'] = f
            out += raw_header(b'odd', **kw)
            if which != 'size':
                out += data_blocks(b'')
        elif r < 0.25:
            out += raw_header(b'chk', size=len(data),
                              chk=rng.choice(['signed', 'bad', 'spaces',
                                              b'garbage', b'0'])) + \
                data_blocks(data)
        elif r < 0.33:
            # prefix field and V7 directories
            out += raw_header(rng.choice([b'name', b'dir/', b'd2//']),
                              prefix=rng.choice([b'', b'pre/fix', b'p']),
                              typ=rng.choice([b'0', b'\0', b'5', b'L']),
                              size=0)
        elif r < 0.42:
            # GNU longname / longlink
            ln = rng.choice([b'L' * 150 + b'\0', b'dir/' * 40,
                             b'short', b'caf\xc3\xa9', b'bad\xff'])
            t = rng.choice([b'L', b'K'])
            out += raw_header(b'././@LongLink', size=len(ln), typ=t,
                              magic=b'ustar  \0') + data_blocks(ln)
            out += raw_header(b'trunc', size=len(data),
                              typ=rng.choice([b'0', b'2', b'5']),
                              link=b'target') + data_blocks(data)
        elif r < 0.5:
            # old GNU sparse
            nst = rng.randint(0, 4)
            structs = b''
            real = b''
            pos = 0
            for _ in range(nst):
                off = pos + rng.randint(0, 2000)
                ln = rng.randint(1, 600)
                structs += oct_field(off, 12) + oct_field(ln, 12)
                pos = off + ln
                real += rbytes(rng, (ln))
            structs = (structs + b'\0' * 96)[:96]
            ext = rng.random() < 0.3
            origsize = pos + rng.randint(0, 100)
            tail = b'\0' * (386 - 345) + structs + (b'\1' if ext else b'\0') \
                + oct_field(origsize, 12)
            out += raw_header(b'sparse.bin', size=len(real), typ=b'S',
                              magic=b'ustar  \0', tail=tail)
            if ext:
                ex = b''
                for i in range(21):
                    if i < 2:
                        ex += oct_field(origsize + 10 * i, 12) + \
                            oct_field(0, 12)
                    else:
                        ex += b'\0' * 24
                ex = (ex + b'\0' * 512)[:512]
                out += ex
            out += data_blocks(real)
        elif r < 0.62:
            # pax extended headers
            items = rng.sample([
                (b'path', rng.choice([b'pax/long/' + b'q' * 120,
                                      b'caf\xc3\xa9', b'bad\xff', b'd/'])),
                (b'size', rng.choice([str(len(data)).encode(), b'x',
                                      b'1_0', b' 5'])),
                (b'mtime', rng.choice([b'1234.5', b'nan', b'inf', b'x',
                                       b'1e3', b'-2.5', b'7'])),
                (b'uid', rng.choice([b'42', b'4.2', b'', b'-1'])),
                (b'gid', rng.choice([b'9', b'zz'])),
                (b'uname', rng.choice([b'\xc3\xb1', b'\xff\xfe', b'u'])),
                (b'linkpath', b'lp'),
                (b'hdrcharset', rng.choice([b'BINARY', b'ISO-IR 10646 2000 '
                                            b'UTF-8'])),
                (b'comment', b'c' * rng.randint(0, 200)),
                (b'GNU.sparse.name', b'gs'),
                (b'atime', b'1.5')], rng.randint(1, 5))
            bogus = None
            if rng.random() < 0.25:
                bogus = rng.choice([b'3 x=\n', b'10 short\n', b'5 =x\n',
                                    b'99999 k=v\n', b'abc', b'6 k=v',
                                    b'0 \n', b'12345678901234567890123 x',
                                    b'7 k=v\nX'])
            out += pax_member(items, rng.choice([b'x', b'x', b'g', b'X']),
                              bogus)
            out += raw_header(b'paxed', size=len(data)) + data_blocks(data)
        elif r < 0.7:
            # pax sparse formats
            kind = rng.choice(['00', '01', '10'])
            real = rbytes(rng, (300))
            if kind == '00':
                items = [(b'GNU.sparse.size', b'1000'),
                         (b'GNU.sparse.numblocks', b'2'),
                         (b'GNU.sparse.offset', b'0'),
                         (b'GNU.sparse.numbytes', b'100'),
                         (b'GNU.sparse.offset', rng.choice([b'500', b'x'])),
                         (b'GNU.sparse.numbytes', b'200')]
                out += pax_member(items)
                out += raw_header(b'GNUSparseFile.0/s', size=300) + \
                    data_blocks(real)
            elif kind == '01':
                items = [(b'GNU.sparse.size', b'1000'),
                         (b'GNU.sparse.map',
                          rng.choice([b'0,100,500,200', b'0,100,500',
                                      b'x,1', b''])),
                         (b'GNU.sparse.name', b'sparse01')]
                out += pax_member(items)
                out += raw_header(b'GNUSparseFile.0/s', size=300) + \
                    data_blocks(real)
            else:
                items = [(b'GNU.sparse.major', b'1'),
                         (b'GNU.sparse.minor', b'0'),
                         (b'GNU.sparse.name', b'sparse10'),
                         (b'GNU.sparse.realsize', b'1000')]
                mp = rng.choice([b'2\n0\n100\n500\n200\n', b'1\n0\n',
                                 b'x\n', b'nonl', b'1\n0\n300\n'])
                mp = data_blocks(mp)
                out += pax_member(items)
                out += raw_header(b'GNUSparseFile.0/s',
                                  size=len(mp) + 300) + mp + \
                    data_blocks(real)
        elif r < 0.78:
            out += raw_header(b'unknown', typ=rng.choice([b'Z', b'V', b'M',
                                                          b'D', b'8']),
                              size=len(data)) + data_blocks(data)
        elif r < 0.86:
            out += raw_header(rng.choice([b'caf\xc3\xa9', b'\xff\xfe',
                                          b'n\xe9']),
                              uname=rng.choice([b'\xe9', b'u']),
                              link=b'l\xff', size=len(data)) + \
                data_blocks(data)
        elif r < 0.93:
            # devices and links
            out += raw_header(b'dev', typ=rng.choice([b'3', b'4', b'6']),
                              devmaj=rng.randint(0, 255),
                              devmin=rng.randint(0, 255))
            out += raw_header(b'hl', typ=b'1', link=b'a.txt')
        else:
            out += b'\0' * 512 * rng.randint(1, 3)
    if rng.random() < 0.8:
        out += eoa(rng.choice([1, 2, 2]))
    if rng.random() < 0.3:
        out += raw_header(b'after_eoa', size=3) + data_blocks(b'xyz')
    return out


def case_crafted(rng):
    raw = crafted_archive(rng)
    enc = rng.choice([NONE, NONE, 'latin-1', 'ascii'])
    errs = rng.choice(['surrogateescape', 'surrogateescape', 'strict',
                       'replace'])
    comp = rng.choice(['', '', '', 'gz', 'xz'])
    ops = [('load', pack(raw))]
    if comp:
        ops = [('clear',), open_op('w:' + comp), ('close',)]
        # compress the raw archive through the writer side of the port
        ops = [('load', pack(raw))]
    mode = rng.choice(['r', 'r:', 'r:*', 'r|', 'r|*', 'r', 'r'])
    ops.append(open_op(mode, NONE, enc, errs, rng.choice([NONE, '1', '0']),
                       dbg=rng.choice([NONE, NONE, '2'])))
    ops += read_ops(rng, 5)
    if rng.random() < 0.3:
        ops.append(('list', '0'))
    if rng.random() < 0.2:
        ops.append(('getmember', rng.choice(['a.txt', 'paxed', 'hl',
                                             'sparse.bin', 'nope'])))
    ops.append(('istar',))
    return ops


def case_corrupt(rng):
    comp = rng.choice(['', '', 'gz', 'xz', '|gz', '|xz', '|'])
    wmode = 'w' + (comp if comp.startswith('|') else
                   (':' + comp if comp else ''))
    ops = [('clear',), open_op(wmode, rng.choice(['0', '1', '2']))]
    n = rng.randint(1, 5)
    for _ in range(n):
        spec, data = sane_spec(rng, data=rbytes(rng, (rng.choice([0, 3, 512,
                                                                 900,
                                                                 3000]))))
        ops.append(('add',) + spec + (pack(data), '1'))
    ops.append(('close',))
    for _ in range(rng.randint(1, 3)):
        r = rng.random()
        if r < 0.4:
            ops.append(('cut', str(rng.randint(0, 6000))))
        elif r < 0.8:
            ops.append(('poke', str(rng.randint(0, 3000)),
                        pack(rbytes(rng, (rng.randint(1, 8))))))
        else:
            ops.append(('app', pack(rng.choice([b'\0' * 512, b'junk',
                                              b'\x1f\x8b\x08\0']))))
    mode = rng.choice(['r', 'r:*', 'r|*', 'r:' + comp.strip('|'),
                       'r|' + comp.strip('|')])
    ops.append(open_op(mode, NONE, NONE, 'surrogateescape',
                       rng.choice([NONE, '1'])))
    ops += read_ops(rng, n)
    ops.append(('istar',))
    return ops


def case_errors(rng):
    r = rng.random()
    ops = []
    if r < 0.15:
        mode = rng.choice(['q', 'rw', 'a:gz', 'r:zz', 'w|zz', 'x|', 'a|',
                           'r|bz2', 'w:bz2', 'w|bz2', 'r:bz2', 'a:',
                           'a:xz', 'r::', ':', '|', 'r:*|', 'ra'])
        ops = [('clear',), open_op(mode)]
        if rng.random() < 0.5:
            ops.append(('close',))
    elif r < 0.22:
        ops = [('open0', rng.choice(['r', 'w', 'r:gz', 'r|']))]
    elif r < 0.32:
        # kwargs a sub-opener does not take
        mode = rng.choice(['r', 'r:', 'w', 'w:gz', 'w:xz', 'r:xz', 'w|',
                           'w|gz', 'r:gz'])
        raw = eoa()
        ops = [('load', pack(raw)),
               open_op(mode, level=rng.choice([NONE, '5']),
                       preset=rng.choice([NONE, '3']))]
        ops.append(('close',))
    elif r < 0.5:
        # tobuf errors and formats
        spec, data, _ = rspec(rng, allow_surr=True)
        ops = [('tobuf',) + spec + (rng.choice(['0', '1', '2', '3']),
                                    rng.choice(['utf-8', 'ascii',
                                                'latin-1']),
                                    rng.choice(['surrogateescape',
                                                'strict', 'replace']))]
    elif r < 0.6:
        # frombuf on raw blocks
        raw = crafted_archive(rng)[:512]
        if rng.random() < 0.3:
            raw = raw[:rng.randint(0, 600)]
        ops = [('frombuf', pack(raw), rng.choice(['utf-8', 'ascii']),
                rng.choice(['surrogateescape', 'strict']))]
    elif r < 0.75:
        # mode checks and closed archives
        spec, data = sane_spec(rng, name='a.txt', data=b'abc')
        ops = [('clear',), open_op('w'), ('add',) + spec + (pack(data), '1')]
        q = rng.random()
        if q < 0.3:
            ops += [('xf', 'a.txt'), ('next',), ('members',), ('close',),
                    ('names',), ('close',)]
        else:
            ops += [('close',), ('add',) + spec + (pack(data), '1'),
                    ('members',), ('iter',)]
        ops += [open_op('r'), ('getmember', rng.choice(['a.txt', 'a.txt/',
                                                        'missing', ''])),
                ('add',) + spec + (pack(data), '1'), ('close',),
                ('next',), ('xf', 'a.txt')]
    elif r < 0.88:
        # links through extractfile, also in stream mode
        a_spec, a_data = sane_spec(rng, name='dir/a.txt', data=b'target!')
        l1, _ = sane_spec(rng, name='dir/sym', t=b'2', link='a.txt')
        l2, _ = sane_spec(rng, name='hard', t=b'1', link='dir/a.txt')
        l3, _ = sane_spec(rng, name='dangling', t=b'2', link='nope')
        l4, _ = sane_spec(rng, name='dir/up', t=b'2', link='../dir/a.txt')
        d1, _ = sane_spec(rng, name='dir', t=b'5', mode=0o755)
        members = [a_spec, l1, l2, l3, l4, d1]
        rng.shuffle(members)
        ops = [('clear',), open_op(rng.choice(['w', 'w:gz']))]
        for m in members:
            ops.append(('add',) + m + (pack(a_data) if m is a_spec else '',
                                       '1' if m is a_spec else '0'))
        ops.append(('close',))
        ops.append(open_op(rng.choice(['r', 'r|*', 'r:*'])))
        for nm in rng.sample(['dir/sym', 'hard', 'dangling', 'dir/up',
                              'dir', 'dir/a.txt'], 3):
            ops += [('xf', nm), ('efall',)]
        ops.append(('names',))
    else:
        # append mode
        spec, data = sane_spec(rng, name='first', data=b'1' * 700)
        spec2, data2 = sane_spec(rng, name='second', data=b'2' * 10)
        ops = [('clear',)]
        q = rng.random()
        if q < 0.6:
            ops += [open_op('w', rng.choice(['0', '1', '2'])),
                    ('add',) + spec + (pack(data), '1'), ('close',)]
        elif q < 0.8:
            ops += [('load', pack(raw_header(b'x', chk='bad') + eoa()))]
        ops += [open_op('a', rng.choice(['0', '1', '2']),
                        pax=rng.choice([NONE, 'g=1'])),
                ('members',), ('add',) + spec2 + (pack(data2), '1'),
                ('close',), open_op('r'), ('members',),
                ('xf', 'second'), ('efall',)]
    return ops


def case_filter(rng):
    names = ['ok.txt', '/abs.txt', '//dbl', '../up', 'a/../../b',
             'a/./b', 'dir/', 'x/../y', '/', '..', 'a\\b', 'deep/' * 5 + 'f']
    links = ['target', '/etc/passwd', '../out', 'a/../../out', 'sub/t',
             'x/../t', '', '.', '..', 'dir/../..']
    t = rng.choice([b'0', b'0', b'5', b'2', b'1', b'3', b'4', b'6', b'7',
                    b'Z'])
    mode = rng.choice([0o644, 0o755, 0o4755, 0o777, 0o600, 0o2775, 0o1777,
                       0o100, 0o000, 0o7777])
    spec, _ = sane_spec(rng, name=rng.choice(names), t=t,
                        link=rng.choice(links) if t in (b'1', b'2') else '',
                        mode=mode, uid=rng.choice([0, 1000]),
                        uname=rng.choice(['', 'root']))
    if rng.random() < 0.1:
        spec = spec[:1] + (NONE,) + spec[2:]
    ops = [('rmdest',)]
    for _ in range(rng.randint(1, 2)):
        ops.append(('filter', rng.choice(['data', 'data', 'tar',
                                          'fully_trusted'])) + spec)
    return ops


def case_extract(rng):
    members = []
    names = ['a.txt', 'dir/b.txt', 'dir/sub/c.bin', 'top', 'dir']
    n = rng.randint(2, 7)
    for i in range(n):
        r = rng.random()
        if r < 0.5:
            nm = rng.choice(names + ['f%d' % i, 'dir/f%d' % i])
            data = rbytes(rng, (rng.choice([0, 10, 600])))
            members.append(sane_spec(rng, name=nm, data=data,
                                     mode=rng.choice([0o644, 0o755, 0o600,
                                                      0o4755, 0o640]),
                                     mtime=rng.randint(1000, 10 ** 8)))
        elif r < 0.65:
            members.append(sane_spec(rng, name=rng.choice(['dir', 'dir/sub',
                                                          'emptyd',
                                                          'dir/']),
                                     t=b'5', mode=rng.choice([0o755, 0o700,
                                                             0o775]),
                                     mtime=rng.randint(1000, 10 ** 8)))
        elif r < 0.78:
            members.append(sane_spec(rng, name=rng.choice(['sym', 'dir/sl',
                                                          'abs_sym',
                                                          'out_sym']),
                                     t=b'2', link=rng.choice(
                                         ['a.txt', 'b.txt', '/tmp/x',
                                          '../../etc', 'dir', 'nope']),
                                     mtime=rng.randint(1000, 10 ** 8)))
        elif r < 0.88:
            members.append(sane_spec(rng, name=rng.choice(['hl', 'dir/hl']),
                                     t=b'1', link=rng.choice(
                                         ['a.txt', 'dir/b.txt', 'missing',
                                          '../out']),
                                     mtime=rng.randint(1000, 10 ** 8)))
        elif r < 0.94:
            members.append(sane_spec(rng, name='fifo', t=b'6',
                                     mtime=rng.randint(1000, 10 ** 8)))
        else:
            # an absolute name inside ROOT: fully_trusted extraction
            # must not need write access outside it
            members.append(sane_spec(rng, name=rng.choice([ROOT + '/abs',
                                                          '../esc',
                                                          'ok/../../esc2']),
                                     data=b'zz'))
    ops = [('rmdest',), ('clear',), open_op('w', rng.choice(['1', '2']))]
    for spec, data in members:
        ops.append(('add',) + spec + (pack(data), '1' if data else '0'))
    ops.append(('close',))
    filt = rng.choice(['data', 'data', 'tar', 'fully_trusted'])
    ops.append(open_op(rng.choice(['r', 'r|']), errs='surrogateescape',
                       elev=rng.choice([NONE, '0', '2']),
                       dbg=rng.choice([NONE, '1', '2'])))
    if rng.random() < 0.7:
        ops.append(('xall', filt, '0'))
    else:
        for spec, _ in members[:3]:
            ops.append(('x1', spec[0], filt, rng.choice(['1', '0'])))
    ops.append(('walk',))
    return ops


def case_add(rng):
    ops = [('rmdest',)]
    files = []
    ops.append(('mkdir', 'tree', '755'))
    ops.append(('mkdir', 'tree/sub', rng.choice(['755', '700'])))
    for i in range(rng.randint(1, 4)):
        nm = rng.choice(['tree/f%d.txt' % i, 'tree/sub/g%d' % i])
        if nm in files:
            continue
        files.append(nm)
        ops.append(('mkfile', nm, pack(rbytes(rng, (rng.choice([0, 7, 513,
                                                             2000])))),
                    rng.choice(['644', '600', '755']),
                    str(rng.randint(1000, 10 ** 8))))
    if files and rng.random() < 0.6:
        ops.append(('mkhard', 'tree/hard', files[0]))
    if rng.random() < 0.6:
        ops.append(('mklink', 'tree/link', rng.choice(['f0.txt', '/abs',
                                                       'sub', 'nope'])))
        # a symlink's own mtime would otherwise be the time of the run
        ops.append(('settime', 'tree/link', '5000'))
    if rng.random() < 0.4:
        ops.append(('mkfifo', 'tree/fifo', '644', '5000'))
    ops.append(('settime', 'tree/sub', str(rng.randint(1000, 10 ** 8))))
    ops.append(('settime', 'tree', str(rng.randint(1000, 10 ** 8))))
    ops.append(('clear',))
    ops.append(open_op(rng.choice(['w', 'w:gz', 'w|']),
                       rng.choice(['0', '1', '2'])))
    ops.append(('addpath', rng.choice(['tree', 'tree/sub', 'tree/link',
                                       'tree/missing']),
                rng.choice([NONE, 'arc', 'arc/x', '/lead']),
                rng.choice(['1', '1', '0'])))
    ops.append(('close',))
    ops.append(open_op('r'))
    ops.append(('members',))
    return ops


def case_list(rng):
    ops = []
    spec_list = []
    for _ in range(rng.randint(1, 5)):
        spec, data, has = rspec(rng)
        spec_list.append(('add',) + spec + (pack(data), '1' if has else '0'))
    ops = [('clear',), open_op('w', '2')] + spec_list + [('close',),
                                                       open_op('r'),
                                                       ('list', '1'),
                                                       ('list', '0')]
    return ops


def host_dependent(ops):
    for op in ops:
        if op[0] in ('rmdest', 'filter', 'xall', 'x1', 'walk', 'addpath'):
            return True
        if op[0] == 'list' and op[1] == '1':
            return True
    return False


def run_case(ops):
    s = Session()
    return [s.run(op) for op in ops]


def to_bz2(op):
    """The op with bz2 in place of gz and xz"""
    if op[0] != 'open':
        return op
    mode = op[1]
    for c in (':gz', '|gz', ':xz', '|xz'):
        mode = mode.replace(c, c[0] + 'bz2')
    return op[:1] + (mode,) + op[2:]


def bz2_cases():
    rng = random.Random(20261225)
    cases = []
    for gen, n in [(case_write, 300), (case_corrupt, 300),
                   (case_errors, 60), (case_add, 10)]:
        done = 0
        while done < n:
            ops = [to_bz2(op) for op in gen(rng)]
            if any('bz2' in op[1] for op in ops if op[0] == 'open'):
                cases.append((ops, run_case(ops), host_dependent(ops)))
                done += 1
    return cases


def main():
    warnings.simplefilter('ignore')
    os.umask(0o022)
    os.environ['TZ'] = 'UTC'
    time.tzset()
    rng = random.Random(20261220)
    gens = [(case_write, 420), (case_crafted, 330), (case_corrupt, 220),
            (case_errors, 200), (case_filter, 150), (case_extract, 110),
            (case_add, 50), (case_list, 30)]
    cases = []
    for gen, n in gens:
        for _ in range(n):
            ops = gen(rng)
            cases.append((ops, run_case(ops), host_dependent(ops)))
    write(OUT, 'Tf', cases)
    sys.modules['bz2'] = bz2
    changed = []
    for i, (ops, res, _) in enumerate(cases):
        now = run_case(ops)
        if now != res:
            changed.append((i, now))
    extra = bz2_cases()
    write(OUT_BZ2, 'TfBz2', extra)
    write_changed(OUT_BZ2, changed)
    shutil.rmtree(ROOT, ignore_errors=True)
    print(len(changed), 'cases differ with bz2,', len(extra), 'more')
    nerr = sum(r.startswith('ERR') for c in cases for r in c[1])
    print(len(cases), 'cases', nerr, 'error results')


def write_changed(out, changed):
    with open(out, 'a', encoding='ascii', newline='\n') as f:
        f.write('\n  { The cases of TfGoldenOps with other results where '
                'bz2 is there }\n')
        f.write('  TfBz2ChangedCount = %d;\n' % len(changed))
        f.write('  TfBz2ChangedCase: array[0..%d] of Integer = (\n' %
                (len(changed) - 1))
        f.write(',\n'.join('    ' + ', '.join(
            str(c[0]) for c in changed[i:i + 10])
            for i in range(0, len(changed), 10)) + ');\n')
        f.write('  TfBz2ChangedExpected: array[0..%d] of string = (\n' %
                (len(changed) - 1))
        f.write(',\n'.join('    ' + lit('\x02'.join(c[1]))
                           for c in changed) + ');\n')


def write(out, prefix, cases):
    with open(out, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/tarfile_goldens.py from CPython %s '
                'tarfile. Do not edit.\n'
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
        f.write('  { True: the case uses the file system under /tmp/tfgold\n'
                '    or the local time zone (POSIX hosts only) }\n')
        f.write('  %sGoldenPosixOnly: array[0..%d] of Boolean = (\n' %
                (prefix, len(cases) - 1))
        f.write(',\n'.join('    ' + ', '.join(
            str(c[2]) for c in cases[i:i + 10])
            for i in range(0, len(cases), 10)) + ');\n')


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
