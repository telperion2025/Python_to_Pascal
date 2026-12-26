"""Record CPython zipfile behaviour for the ZipFileX unit.

Run with CPython 3.12 (the checked-in .inc was made with 3.12.13):

    python3.12 src/zipfile_goldens.py

Writes units/fpc/ZipFileX/zipfile_goldens.inc and, with the cases that
need libbz2, zipfile_bz2_goldens.inc. Each case is a script
of ops run against an in-memory archive (io.BytesIO in CPython, a
TMemoryStream in Pascal). Ops are joined by #2, an op's fields by #1,
and the expected value is the #2-joined list of op results ('ok', a
value, or 'ERR <exception name> <message>').

Archives come from CPython itself (writestr/open('w')/mkdir with
explicit ZipInfo dates, every method, levels, force_zip64, append
mode, more than 65535 entries) and from a raw builder in this script
for what CPython cannot write: traditional PKWARE encryption, data
descriptors, cp437 / metadata_encoding names, Unicode path extra
fields, prepended data, damaged headers and extra fields. Written
archives are compared by length and MD5, so the Pascal writer must be
byte-identical.
"""

import bz2
import hashlib
import io
import os
import random
import shutil
import struct
import sys
import tempfile
import warnings
import zipfile
import zlib
import lzma

USE_BZ2 = False      # raw_archive packs with bzip2 in place of deflate

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'ZipFileX', 'zipfile_goldens.inc')

OUT_BZ2 = OUT.replace('zipfile_goldens', 'zipfile_bz2_goldens')

NONE = 'N'


def hx(b):
    return b.hex()


def unhx(s):
    return bytes.fromhex(s)


def err(e):
    name = type(e).__name__
    if isinstance(e, KeyError):
        msg = e.args[0]
    elif isinstance(e, EOFError):
        msg = ''
    else:
        msg = str(e)
    return 'ERR %s %s' % (name, msg)


def blob(b):
    if len(b) <= 64:
        return hx(b)
    return '%d:%s' % (len(b), hashlib.md5(b).hexdigest())


def info_fields(z):
    return ' '.join(str(v) for v in (
        z.filename, z.orig_filename, '-'.join(map(str, z.date_time)),
        z.compress_type, hx(z.comment), hx(z.extra), z.create_system,
        z.create_version, z.extract_version, z.reserved, z.flag_bits,
        z.volume, z.internal_attr, z.external_attr, z.header_offset,
        z.CRC, z.compress_size, z.file_size)) + ' ' + repr(z)


class TellOnly:
    """an output that knows where it is but cannot go back"""

    def __init__(self, data):
        self.sink = io.BytesIO(data)

    def write(self, data):
        return self.sink.write(data)

    def tell(self):
        return self.sink.tell()

    def seek(self, offset, whence=0):
        raise io.UnsupportedOperation('seek')

    def flush(self):
        pass

    def getvalue(self):
        return self.sink.getvalue()


class Blind(TellOnly):
    """a pipe"""

    def tell(self):
        raise io.UnsupportedOperation('tell')


STREAMS = {'': io.BytesIO, 'tellonly': TellOnly, 'blind': Blind}
WARNED = []


def note_warning(message, category, *_):
    WARNED.append('%s: %s' % (category.__name__, message))


class Session:
    def __init__(self):
        WARNED.clear()
        self.kind = ''
        self.buf = b''
        self.stream = None
        self.zf = None
        self.ef = None
        self.wf = None
        self.tmp = None

    def run(self, op):
        try:
            return self.do(op)
        except Exception as e:  # noqa: BLE001 - golden records all
            return err(e)

    def do(self, op):
        k = op[0]
        a = op[1:]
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
        if k == 'prepend':
            self.buf = unhx(a[0]) + self.buf
            return 'ok'
        if k == 'stream':
            self.kind = a[0]
            return 'ok'
        if k == 'warned':
            res = '\x03'.join(WARNED)
            WARNED.clear()
            return res
        if k == 'isz':
            return str(zipfile.is_zipfile(io.BytesIO(self.buf)))
        if k == 'zf':
            mode, comp, level, allow, menc = a
            self.stream = STREAMS[self.kind](self.buf)
            self.zf = None
            self.zf = zipfile.ZipFile(
                self.stream, mode, compression=int(comp),
                allowZip64=allow == '1',
                compresslevel=None if level == NONE else int(level),
                metadata_encoding=None if menc == NONE else menc)
            return 'ok'
        zf = self.zf
        if zf is None:
            return 'nozf'
        if k.startswith('ef') and self.ef is None:
            return 'noef'
        if k.startswith('wf') and self.wf is None:
            return 'nowf'
        if k == 'close':
            zf.close()
            self.buf = self.stream.getvalue()
            return blob(self.buf)
        if k == 'names':
            return '\x03'.join(zf.namelist())
        if k == 'infos':
            return '\x03'.join(info_fields(z) for z in zf.infolist())
        if k == 'getinfo':
            return info_fields(zf.getinfo(a[0]))
        if k == 'comment':
            zf.comment = unhx(a[0])
            return 'ok'
        if k == 'getcomment':
            return hx(zf.comment)
        if k == 'testzip':
            r = zf.testzip()
            return 'None' if r is None else r
        if k == 'setpwd':
            zf.setpassword(unhx(a[0]))
            return 'ok'
        if k == 'read':
            return blob(zf.read(a[0], pwd=unhx(a[1]) or None))
        if k == 'readi':
            return blob(zf.read(zf.infolist()[int(a[0])],
                                pwd=unhx(a[1]) or None))
        if k == 'open':
            self.ef = None
            self.ef = zf.open(a[0], pwd=unhx(a[1]) or None)
            return 'ok'
        if k == 'openi':
            self.ef = None
            self.ef = zf.open(zf.infolist()[int(a[0])],
                              pwd=unhx(a[1]) or None)
            return 'ok'
        if k == 'efread':
            return blob(self.ef.read(int(a[0])))
        if k == 'efread1':
            return blob(self.ef.read1(int(a[0])))
        if k == 'efline':
            return blob(self.ef.readline(int(a[0])))
        if k == 'efpeek':
            return blob(self.ef.peek(int(a[0])))
        if k == 'efseek':
            return str(self.ef.seek(int(a[0]), int(a[1])))
        if k == 'eftell':
            return str(self.ef.tell())
        if k == 'efclose':
            self.ef.close()
            return 'ok'
        if k == 'openw':
            self.wf = None
            self.wf = zf.open(a[0], 'w', force_zip64=a[1] == '1')
            return 'ok'
        if k == 'openwi':
            zi = make_info(a[:9])
            self.wf = None
            self.wf = zf.open(zi, 'w', force_zip64=a[9] == '1')
            return 'ok'
        if k == 'wfwrite':
            return str(self.wf.write(unhx(a[0])))
        if k == 'wfclose':
            self.wf.close()
            return 'ok'
        if k == 'writestri':
            zi = make_info(a[:9])
            zi.comment = unhx(a[9])
            zi.extra = unhx(a[10])
            ct = None if a[12] == NONE else int(a[12])
            cl = None if a[13] == NONE else int(a[13])
            zf.writestr(zi, unhx(a[11]), compress_type=ct,
                        compresslevel=cl)
            return 'ok'
        if k == 'mkdir':
            zf.mkdir(a[0], int(a[1]))
            return 'ok'
        if k == 'mkdiri':
            zi = make_info(a[:9])
            zf.mkdir(zi)
            return 'ok'
        if k == 'bulk':
            for i in range(int(a[0])):
                zi = zipfile.ZipInfo('f%05d' % i, (2000, 1, 1, 0, 0, 0))
                zf.writestr(zi, b'')
            return 'ok'
        if k == 'extractall':
            d = tempfile.mkdtemp()
            try:
                zf.extractall(d, pwd=unhx(a[0]) or None)
                return walk(d)
            finally:
                shutil.rmtree(d)
        raise AssertionError(k)


def make_info(f):
    zi = zipfile.ZipInfo(f[0], tuple(int(x) for x in f[1:7]))
    zi.compress_type = int(f[7])
    if f[8] != NONE:
        zi._compresslevel = int(f[8])
    return zi


def walk(root):
    out = []
    for dp, dns, fns in os.walk(root):
        for d in dns:
            out.append('D ' + os.path.relpath(os.path.join(dp, d), root))
        for fn in fns:
            p = os.path.join(dp, fn)
            with open(p, 'rb') as f:
                out.append('F ' + os.path.relpath(p, root) + ' ' +
                           blob(f.read()))
    return '\x03'.join(sorted(out))


# ---- raw archive builder (what CPython cannot write) ----

def zip_encrypt(data, pwd, check_byte, rng):
    crctable = [zipfile._gen_crc(i) for i in range(256)]
    k = [305419896, 591751049, 878082192]

    def crc32b(ch, crc):
        return (crc >> 8) ^ crctable[(crc ^ ch) & 0xFF]

    def upd(c):
        k[0] = crc32b(c, k[0])
        k[1] = (k[1] + (k[0] & 0xFF)) & 0xFFFFFFFF
        k[1] = (k[1] * 134775813 + 1) & 0xFFFFFFFF
        k[2] = crc32b(k[1] >> 24, k[2])
    for p in pwd:
        upd(p)
    header = bytes(rng.randrange(256) for _ in range(11)) + \
        bytes([check_byte])
    out = bytearray()
    for c in header + data:
        t = k[2] | 2
        out.append(c ^ (((t * (t ^ 1)) >> 8) & 0xFF))
        upd(c)
    return bytes(out)


def raw_archive(entries, comment=b'', rng=None):
    """entries: dicts with name (bytes), data, method, flags, dt,
    pwd, local_extra, central_extra, comment, dd, version,
    create_system, external_attr."""
    out = bytearray()
    central = bytearray()
    for e in entries:
        data = e['data']
        method = e.get('method', 0)
        if method == 8 and USE_BZ2:
            method = 12
            comp = bz2.compress(data)
        elif method == 8:
            c = zlib.compressobj(6, zlib.DEFLATED, -15)
            comp = c.compress(data) + c.flush()
        else:
            comp = data
        crc = zlib.crc32(data)
        flags = e.get('flags', 0)
        dt = e.get('dt', (2010, 5, 6, 7, 8, 10))
        dosdate = (dt[0] - 1980) << 9 | dt[1] << 5 | dt[2]
        dostime = dt[3] << 11 | dt[4] << 5 | (dt[5] // 2)
        dd = e.get('dd', False)
        if dd:
            flags |= 0x08
        if e.get('pwd') is not None:
            flags |= 0x01
            check = (dostime >> 8) & 0xFF if dd else (crc >> 24) & 0xFF
            comp = zip_encrypt(comp, e['pwd'], check, rng)
        name = e['name']
        lname = e.get('local_name', name)
        lextra = e.get('local_extra', b'')
        cextra = e.get('central_extra', b'')
        version = e.get('version', 20)
        off = len(out)
        lflags = e.get('local_flags', flags)
        if dd:
            lcrc = lcs = lus = 0
        else:
            lcrc, lcs, lus = crc, len(comp), len(data)
        out += struct.pack('<4s2B4HL2L2H', b'PK\x03\x04', version, 0,
                           lflags, method, dostime, dosdate, lcrc, lcs,
                           lus, len(lname), len(lextra))
        out += lname + lextra + comp
        if dd:
            out += struct.pack('<4L', 0x08074b50, crc, len(comp),
                               len(data))
        ccomment = e.get('comment', b'')
        central += struct.pack(
            '<4s4B4HL2L5H2L', b'PK\x01\x02', 20,
            e.get('create_system', 3), version, 0, flags, method,
            dostime, dosdate, crc, len(comp), len(data), len(name),
            len(cextra), len(ccomment), 0, 0,
            e.get('external_attr', 0o644 << 16), off)
        central += name + cextra + ccomment
    cd_off = len(out)
    out += central
    out += struct.pack('<4s4H2LH', b'PK\x05\x06', 0, 0, len(entries),
                       len(entries), len(central), cd_off, len(comment))
    out += comment
    return bytes(out)


# ---- case generators ----

NAMES = ['a.txt', 'dir/b.bin', 'dir/sub/c', 'caf\u00e9.txt', 'x y.dat',
         '\u65e5\u672c/\u8a9e.txt', 'z', 'deep/er/est/file.py',
         'UPPER.TXT', 'dot.name.ext']


def rand_data(rng):
    kind = rng.randrange(6)
    n = rng.choice([0, 1, 5, 31, 100, 100, 300, 300, 1000, 1000, 1000,
                    5000])
    if kind == 0:
        return b''
    if kind == 1:
        return bytes(rng.randrange(256) for _ in range(n))
    if kind == 2:
        return (b'line %d\n' * 700 % tuple(range(700)))[:n]
    if kind == 3:
        return b'A' * n
    if kind == 4:
        return b'\n'.join(rng.choice([b'alpha', b'beta', b'', b'gamma delta'])
                          for _ in range(n // 6 + 1))
    return bytes((i * 7) & 0xFF for i in range(n))


def rand_dt(rng):
    return [rng.randrange(1980, 2108), rng.randrange(1, 13),
            rng.randrange(1, 29), rng.randrange(24), rng.randrange(60),
            rng.randrange(60)]


def rand_method(rng):
    return rng.choice([0, 0, 8, 8, 8, 14])


def rand_level(rng, method):
    if method == 8 and rng.random() < 0.5:
        return str(rng.randrange(0, 10))
    return NONE


def info_args(rng, name, method):
    return [name] + [str(x) for x in rand_dt(rng)] + \
        [str(method), rand_level(rng, method)]


def ops_read_back(rng, names, pwd=''):
    ops = [('zf', 'r', '0', NONE, '1', NONE), ('names',), ('infos',),
           ('getcomment',), ('testzip',)]
    for n in names[:4]:
        ops.append(('read', n, pwd))
    if names and rng.random() < 0.7:
        n = rng.choice(names)
        ops.append(('open', n, pwd))
        for _ in range(rng.randrange(1, 7)):
            c = rng.randrange(6)
            if c == 0:
                ops.append(('efread', str(rng.choice([-1, 0, 1, 7, 100,
                                                      4096, 5000]))))
            elif c == 1:
                ops.append(('efread1', str(rng.choice([-1, 1, 10, 9000]))))
            elif c == 2:
                ops.append(('efline', str(rng.choice([-1, 0, 3, 50]))))
            elif c == 3:
                ops.append(('efpeek', str(rng.choice([1, 10, 600]))))
            elif c == 4:
                ops.append(('efseek', str(rng.choice([0, 5, -3, 100, 70000,
                                                      -100000])),
                            str(rng.choice([0, 1, 2, 3]))))
            else:
                ops.append(('eftell',))
        if rng.random() < 0.5:
            ops.append(('efclose',))
            ops.append(('efread', '1'))
    ops.append(('getinfo', rng.choice(names + ['missing'])))
    return ops


def case_write(rng):
    comp = rand_method(rng)
    level = rand_level(rng, comp)
    ops = [('zf', rng.choice('wwwx'), str(comp), level, '1', NONE)]
    names = []
    for _ in range(rng.randrange(0, 6)):
        c = rng.randrange(5)
        name = rng.choice(NAMES)
        if c <= 1:
            m = rand_method(rng)
            args = info_args(rng, name, m)
            ct = rng.choice([NONE, NONE, '0', '8'])
            cl = rng.choice([NONE, NONE, '1', '9'])
            ops.append(('writestri',) + tuple(args) + (
                hx(rng.choice([b'', b'note', b'\xff\x00'])),
                hx(rng.choice([b'', b'\xca\xfe\x00\x00',
                               b'\x01\x00\x00\x00'])),
                hx(rand_data(rng)), ct, cl))
        elif c == 2:
            ops.append(('openw', name, rng.choice('001')))
            for _ in range(rng.randrange(0, 4)):
                ops.append(('wfwrite', hx(rand_data(rng))))
            ops.append(('wfclose',))
        elif c == 3:
            m = rand_method(rng)
            ops.append(('openwi',) + tuple(info_args(rng, name, m)) +
                       (rng.choice('001'),))
            ops.append(('wfwrite', hx(rand_data(rng))))
            ops.append(('wfclose',))
        else:
            if rng.random() < 0.5:
                ops.append(('mkdir', name.split('/')[0] + '_d',
                            str(rng.choice([511, 493, 448]))))
            else:
                ops.append(('mkdiri',) + tuple(info_args(
                    rng, name.split('/')[0] + '_d/', rand_method(rng))))
        names.append(name)
    if rng.random() < 0.4:
        ops.append(('comment', hx(rng.choice([b'', b'archive comment',
                                              b'\x00\x01PK']))))
    ops.append(('close',))
    ops += ops_read_back(rng, list(dict.fromkeys(names)))
    if rng.random() < 0.4:
        # append mode round
        ops.append(('zf', 'a', str(rand_method(rng)), NONE, '1', NONE))
        m = rand_method(rng)
        ops.append(('writestri',) + tuple(info_args(rng, 'appended', m)) +
                   ('', '', hx(rand_data(rng)), NONE, NONE))
        ops.append(('close',))
        ops.append(('zf', 'r', '0', NONE, '1', NONE))
        ops.append(('infos',))
        ops.append(('read', 'appended', ''))
    return ops


def case_errors(rng):
    ops = [('zf', 'w', '0', NONE, rng.choice('01'), NONE)]
    c = rng.randrange(10)
    if c == 0:
        ops = [('zf', rng.choice(['q', 'rw', '']), '0', NONE, '1', NONE)]
    elif c == 1:
        # bzip2 (12) is a documented gap: ZipFileX acts as a CPython
        # build without the bz2 module
        ops = [('zf', 'w', str(rng.choice([1, 6, 99])), NONE, '1', NONE)]
    elif c == 2:
        ops.append(('openw', 'a', '1'))
    elif c == 3:
        ops += [('openw', 'a', '0'), ('openw', 'b', '0'),
                ('wfwrite', '6869'), ('read', 'a', ''), ('close',),
                ('wfclose',)]
    elif c == 4:
        ops += [('close',), ('openw', 'a', '0')]
        ops.append(('writestri',) + tuple(info_args(rng, 'n', 0)) +
                   ('', '', '', NONE, NONE))
    elif c == 5:
        ops = [('zf', 'w', '0', NONE, '1', 'utf-8')]
    elif c == 6:
        ops.append(('mkdiri',) + tuple(info_args(rng, 'notadir', 0)))
    elif c == 7:
        ops += [('openwi', 'old', '1979', '1', '1', '0', '0', '0', '0',
                 NONE, '0')]
    elif c == 8:
        ops += [('writestri',) + tuple(info_args(rng, 'p', 0)) +
                ('', '', '00', '1', NONE)]
    else:
        ops += [('close',), ('zf', 'r', '0', NONE, '1', NONE),
                ('openw', 'a', '0'), ('read', 'nope', ''),
                ('getinfo', "it's")]
    return ops


def case_crafted(rng):
    pwd = rng.choice([b'secret', b'p', b'\xff\x00x'])
    entries = []
    names = []
    for i in range(rng.randrange(1, 5)):
        name = rng.choice(NAMES)
        e = {'name': name.encode('utf-8'), 'data': rand_data(rng),
             'method': rng.choice([0, 8])}
        if any(ord(ch) > 127 for ch in name):
            e['flags'] = 0x800
        if rng.random() < 0.5:
            e['pwd'] = pwd
        if rng.random() < 0.4:
            e['dd'] = True
        e['dt'] = tuple(rand_dt(rng)[:5]) + (rng.randrange(30) * 2,)
        e['dt'] = (min(e['dt'][0], 2107),) + e['dt'][1:]
        entries.append(e)
        names.append(name)
    buf = raw_archive(entries, rng.choice([b'', b'c']), rng)
    ops = [('load', hx(buf)), ('isz',)]
    c = rng.randrange(4)
    if c == 0:
        ops += ops_read_back(rng, names, '')
    elif c == 1:
        ops += ops_read_back(rng, names, hx(pwd))
    elif c == 2:
        ops += [('zf', 'r', '0', NONE, '1', NONE), ('setpwd', hx(pwd))]
        for n in names:
            ops.append(('read', n, ''))
        ops.append(('read', names[0], hx(b'wrong')))
        ops.append(('testzip',))
    else:
        ops += [('zf', 'r', '0', NONE, '1', NONE)]
        for i in range(len(names)):
            ops.append(('readi', str(i), rng.choice(['', hx(pwd)])))
    return ops


def case_names(rng):
    raw = rng.choice([b'caf\x82.txt', b'\x8e\x9a\xe1', b'plain',
                      b'\x93\xfa\x96\x7b', b'\xff\xfe', b'a\x00hidden',
                      b'back\\slash'])
    flags = rng.choice([0, 0x800])
    e = {'name': raw, 'data': b'payload', 'flags': flags}
    if rng.random() < 0.4:
        up = rng.choice(['unicode\u00e9', '', 'x/y'])
        ver = rng.choice([1, 1, 2])
        crc = zlib.crc32(raw) if rng.random() < 0.8 else 1
        body = struct.pack('<BL', ver, crc) + up.encode('utf-8')
        if rng.random() < 0.2:
            body = body[:3]
        if rng.random() < 0.1:
            body = struct.pack('<BL', ver, crc) + b'\xff'
        e['central_extra'] = struct.pack('<HH', 0x7075, len(body)) + body
    buf = raw_archive([e])
    menc = rng.choice([NONE, NONE, 'cp437', 'shift_jis', 'latin-1',
                       'utf-8'])
    return [('load', hx(buf)), ('zf', 'r', '0', NONE, '1', menc),
            ('names',), ('infos',), ('readi', '0', ''), ('testzip',)]


def case_corrupt(rng):
    entries = [{'name': b'one.txt', 'data': b'hello world' * 3,
                'method': rng.choice([0, 8])},
               {'name': b'two.bin', 'data': bytes(range(40)),
                'method': rng.choice([0, 8])}]
    buf = raw_archive(entries, b'', rng)
    cd = buf.index(b'PK\x01\x02')
    second_local = buf.index(b'PK\x03\x04', 4)
    ops = [('load', hx(buf))]
    c = rng.randrange(16)
    if c == 0:
        ops.append(('poke', str(cd + 6), hx(bytes([64]))))
    elif c == 1:
        ops.append(('poke', str(cd + 10), hx(bytes([rng.choice([1, 6, 9,
                                                               97, 50])]))))
        ops.append(('poke', '8', hx(bytes([buf[cd + 10]]))))
    elif c == 2:
        ops.append(('poke', str(cd + 8), '2000'))
    elif c == 3:
        ops.append(('poke', str(cd + 8), '4000'))
    elif c == 4:
        ops.append(('poke', '30', '58'))
    elif c == 5:
        ops.append(('poke', '0', '504b0000'))
    elif c == 6:
        ops.append(('poke', str(cd), '504b0000'))
    elif c == 7:
        ops.append(('cut', str(rng.randrange(0, len(buf)))))
    elif c == 8:
        ops.append(('poke', str(second_local + 18), '00010000'))
        ops.append(('poke', str(cd + 20), '00010000'))
    elif c == 9:
        ops.append(('prepend', hx(b'#!/bin/sh\nexit 0\n' *
                                  rng.randrange(1, 4))))
    elif c == 10:
        ops.append(('poke', str(cd + 42), '00000000'))
        n2 = buf.index(b'PK\x01\x02', cd + 4)
        ops.append(('poke', str(n2 + 42), '00000000'))
    elif c == 11:
        e = dict(entries[0])
        e['central_extra'] = rng.choice([
            b'\x01\x00\x10\x00' + b'\x00' * 4, b'\x99\x99\x20\x00ab',
            b'\x01\x00\x04\x00\x05\x00\x00\x00'])
        e['local_extra'] = b'\x00\x00\x00\x00'
        buf = raw_archive([e])
        ops = [('load', hx(buf))]
        if rng.random() < 0.5:
            ops.append(('poke', str(buf.index(b'PK\x01\x02') + 24),
                        'ffffffff'))
    elif c == 12:
        ops.append(('poke', str(second_local + 14), '00000000'))
    elif c == 13:
        # trailing junk after the comment-less end record
        ops.append(('load', hx(buf + b'junk')))
    elif c == 14:
        ops.append(('poke', '26', '0900'))
    else:
        e = dict(entries[0])
        e['local_name'] = b'ONE.txt'
        ops = [('load', hx(raw_archive([e])))]
    ops += [('isz',), ('zf', 'r', '0', NONE, '1', NONE), ('names',),
            ('testzip',), ('read', 'one.txt', ''), ('read', 'two.bin', ''),
            ('readi', '0', '')]
    return ops


def case_zip64(rng):
    ops = [('zf', 'w', str(rng.choice([0, 8])), NONE, '1', NONE)]
    c = rng.randrange(3)
    if c == 0:
        ops.append(('bulk', str(rng.choice([65534, 65535, 65536, 65540]))))
        ops.append(('close',))
        ops += [('zf', 'r', '0', NONE, '1', NONE), ('getinfo', 'f00007'),
                ('getinfo', 'f65535'), ('read', 'f00000', '')]
    elif c == 1:
        ops = [('zf', 'w', '0', NONE, '0', NONE), ('bulk', '65535'),
               ('openw', 'one', '0')]
    else:
        for i in range(rng.randrange(1, 4)):
            ops.append(('openw', 'big%d' % i, '1'))
            ops.append(('wfwrite', hx(rand_data(rng))))
            ops.append(('wfclose',))
        ops.append(('close',))
        ops += ops_read_back(rng, ['big0', 'big1'])
    return ops


def case_extract(rng):
    names = rng.sample(['a.txt', '../evil.txt', '/abs/path.txt',
                        'dir/./x.txt', 'dir/../y.txt', 'dir/', 'c:/drive',
                        'a//b//c', '..', 'sub/dir/', 'tail.'], 4)
    ops = [('zf', 'w', '8', NONE, '1', NONE)]
    for n in names:
        if n.endswith('/'):
            ops.append(('mkdir', n, '493'))
        else:
            ops.append(('writestri',) + tuple(info_args(rng, n, 8)) +
                       ('', '', hx(n.encode() * 3), NONE, NONE))
    ops += [('close',), ('zf', 'r', '0', NONE, '1', NONE),
            ('extractall', '')]
    return ops


def case_stream(rng):
    """write to what cannot seek, and read the archive back"""
    ops = case_write(rng)
    end = ops.index(('close',))
    return ([('stream', rng.choice(['tellonly', 'blind', 'blind']))] +
            ops[:end + 1] + [('stream', '')] + ops[end + 1:] +
            [('warned',)])


def twice(data):
    """the archive DATA of one entry with that entry listed twice"""
    at = data.index(b'PK\x01\x02')
    end = data.index(b'PK\x05\x06')
    entry = data[at:end]
    return (data[:at] + entry * 2 + b'PK\x05\x06' +
            struct.pack('<4H2LH', 0, 0, 2, 2, len(entry) * 2, at, 0))


def warning_cases():
    new = ('zf', 'w', '0', NONE, '1', NONE)
    old = ('zf', 'r', '0', NONE, '1', NONE)

    def entry(name, extra=b'', data=b'data'):
        zi = zipfile.ZipInfo(name, (2001, 2, 3, 4, 5, 6))
        zi.extra = extra
        out = io.BytesIO()
        with zipfile.ZipFile(out, 'w') as zf:
            zf.writestr(zi, data)
        return out.getvalue()

    def unicode_path(name, text):
        body = struct.pack('<BL', 1, zlib.crc32(name.encode())) + text
        return struct.pack('<HH', 0x7075, len(body)) + body

    yield [new, ('openw', 'a', '0'), ('wfwrite', '61'), ('wfclose',),
           ('warned',), ('openw', 'a', '0'), ('wfwrite', '62'),
           ('wfclose',), ('warned',), ('openw', "it's \xe9", '0'),
           ('wfclose',), ('openw', "it's \xe9", '0'), ('wfclose',),
           ('mkdir', 'd', '493'), ('mkdir', 'd', '493'), ('warned',),
           ('close',), old, ('names',), ('read', 'a', ''), ('warned',)]
    yield [new, ('comment', hx(b'x' * 65535)), ('warned',),
           ('comment', hx(b'y' * 65536)), ('warned',), ('getcomment',),
           ('comment', hx(b'z' * 70000)), ('warned',), ('close',)]
    yield [('load', hx(entry('a', unicode_path('a', b'')))), old,
           ('warned',), ('names',)]
    yield [('load', hx(entry('a', unicode_path('a', 'b\xe9'.encode())))),
           old, ('warned',), ('names',)]
    yield [('load', hx(entry('a', unicode_path('b', b'')))), old,
           ('warned',), ('names',)]
    yield [('load', hx(twice(entry('a')))), old, ('names',), ('warned',),
           ('readi', '0', ''), ('warned',), ('readi', '1', ''),
           ('warned',), ('testzip',), ('warned',)]
    yield [new, ('openw', 'a', '0'), ('openw', 'a', '0'), ('warned',),
           ('wfclose',), ('close',), ('openw', 'a', '0'), ('warned',)]
    for kind in 'tellonly', 'blind':
        yield [('load', hx(entry('a'))), ('stream', kind), old]


def host_dependent(ops):
    # ZipInfo.create_system is 0 on Windows and 3 elsewhere, so written
    # archives differ by host; extraction follows os.path; a backslash
    # in a name is a separator that _sanitize_filename rewrites on
    # Windows.
    return any(op[0] in ('close', 'extractall') for op in ops) or \
        any(b'back\\slash' in bytes.fromhex(op[1])
            for op in ops if op[0] == 'load')


def to_bz2(op):
    """The op with bzip2 (12) in place of deflate and lzma"""
    op = list(op)
    at = {'zf': 2, 'openwi': 8, 'writestri': 8, 'mkdiri': 8}.get(op[0])
    fields = [at] if at else []
    if op[0] == 'writestri':
        fields.append(13)
    for i in fields:
        if op[i] in ('8', '14'):
            op[i] = '12'
    return tuple(op)


def bz2_cases():
    """Archives with bzip2 members, for hosts with libbz2"""
    global USE_BZ2
    USE_BZ2 = True
    rng = random.Random(20261225)
    cases = []
    for gen, n in [(case_write, 150), (case_crafted, 60),
                   (case_corrupt, 60), (case_bz2_damage, 60)]:
        for _ in range(n):
            ops = [to_bz2(op) for op in gen(rng)]
            s = Session()
            cases.append((ops, [s.run(op) for op in ops],
                          host_dependent(ops)))
    USE_BZ2 = False
    return cases


def case_bz2_damage(rng):
    """One bzip2 member, cut or overwritten somewhere in its data"""
    data = rand_data(rng) + b'x' * rng.choice([1, 50, 20000])
    buf = raw_archive([{'name': b'one', 'data': data, 'method': 8}], b'', rng)
    size = len(bz2.compress(data))
    ops = [('load', hx(buf)),
           ('poke', str(33 + rng.randrange(size)),
            hx(bytes(rng.randrange(256) for _ in range(rng.randint(1, 4))))),
           ('zf', 'r', '0', NONE, '1', NONE), ('testzip',),
           ('read', 'one', ''), ('open', 'one', '')]
    for _ in range(3):
        ops.append(('efread', str(rng.choice([1, 100, 5000]))))
    return ops


def main():
    warnings.simplefilter('always')
    warnings.showwarning = note_warning
    rng = random.Random(20261220)
    gens = [(case_write, 350), (case_errors, 150), (case_crafted, 200),
            (case_names, 150), (case_corrupt, 250), (case_zip64, 14),
            (case_extract, 60), (case_stream, 80)]
    cases = []
    for gen, n in gens:
        for _ in range(n):
            ops = gen(rng)
            s = Session()
            res = [s.run(op) for op in ops]
            cases.append((ops, res, host_dependent(ops)))
    for ops in warning_cases():
        s = Session()
        cases.append((ops, [s.run(op) for op in ops], host_dependent(ops)))
    write(OUT, 'Zf', cases)
    write(OUT_BZ2, 'ZfBz2', bz2_cases())


def write(out, prefix, cases):
    with open(out, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/zipfile_goldens.py from CPython %s '
                'zipfile. Do not edit.\n'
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
        f.write('  { True: the result depends on the POSIX host (written\n'
                '    create_system, extraction paths, backslash names) }\n')
        f.write('  %sGoldenPosixOnly: array[0..%d] of Boolean = (\n' %
                (prefix, len(cases) - 1))
        f.write(',\n'.join('    ' + ', '.join(
            str(c[2]) for c in cases[i:i + 10])
            for i in range(0, len(cases), 10)) + ');\n')
    nerr = sum(r.startswith('ERR') for c in cases for r in c[1])
    print(len(cases), 'cases', nerr, 'error results')


def lit(s):
    b = s.encode('utf-8')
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
