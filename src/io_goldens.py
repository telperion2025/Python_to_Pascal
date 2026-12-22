"""Generate CPython 3.12 io goldens for units/fpc/PyIO.

Random operation scripts run over every class of the io module and each
result is recorded: BytesIO, StringIO, the Buffered classes over a raw
stream that logs its calls and answers from a script (short reads, None,
errors, EINTR, invalid lengths), BufferedRWPair, TextIOWrapper with many
encodings, newline modes and chunk sizes (tell and seek cookies
included), IncrementalNewlineDecoder, FileIO and open() on real files.

One line is 'op args|result'; a line starting with '!' creates the
object the following lines work on ('!P' ones are for POSIX only). Text
is percent-encoded. A result may be followed by ' ~' and the raw calls
that the operation made.

Run: python3.12 -I src/io_goldens.py
"""
import gc
import io
import os
import random
import shutil
import sys
import tempfile

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'PyIO', 'io_goldens.inc')
KEEP = frozenset(b'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ'
                 b'0123456789._-+:/=,()<>[]')
NEWLINES = {'N': None, 'E': '', 'L': '\n', 'R': '\r', 'C': '\r\n', 'X': 'x'}

lines = []
log = []


def esc(v):
    if isinstance(v, str):
        v = v.encode('utf-8', 'surrogatepass')
    return ''.join(chr(c) if c in KEEP else '%%%02X' % c for c in bytes(v))


def show(v):
    if v is None or isinstance(v, (bool, int)):
        return str(v)
    if isinstance(v, str):
        return 's:' + esc(v)
    if isinstance(v, (bytes, bytearray)):
        return 'b:' + esc(v)
    if isinstance(v, (list, tuple)):
        return '{' + ';'.join(show(x) for x in v) + '}'
    raise TypeError(type(v))


def error(e):
    r = '!%s:%s' % (type(e).__name__, esc(str(e)))
    if isinstance(e, BlockingIOError):
        r += '@%d' % e.characters_written
    return r


class Raw(io.RawIOBase):
    """The scripted raw stream."""

    def __init__(self, flags, data, pos, rs, ws):
        self.flags = flags
        self.data = bytearray(data)
        self.pos = pos
        self.rs = list(rs)
        self.ws = list(ws)

    def readable(self):
        return 'r' in self.flags

    def writable(self):
        return 'w' in self.flags

    def seekable(self):
        return 's' in self.flags

    def _step(self, script, n):
        k = script.pop(0) if script else 'f'
        if k == 'n':
            return None
        if k == 'e':
            raise OSError(5, 'boom')
        if k == 'i':
            raise InterruptedError(4, 'eintr')
        if k == 'b':
            return -1
        if k == 'f':
            return n
        return min(n, int(k))

    def readinto(self, b):
        log.append('r%d' % len(b))
        n = self._step(self.rs, len(b))
        if n is None:
            return None
        if n < 0:
            if len(b) == 8192:
                return 0    # RawIOBase.read would return stray memory
            return len(b) + 5
        chunk = self.data[self.pos:self.pos + n]
        b[:len(chunk)] = chunk
        self.pos += len(chunk)
        return len(chunk)

    def write(self, b):
        b = bytes(b)
        log.append('w' + esc(b))
        n = self._step(self.ws, len(b))
        if n is None:
            return None
        if n < 0:
            return len(b) + 5
        b = b[:n]
        if self.pos > len(self.data):
            self.data.extend(bytes(self.pos - len(self.data)))
        self.data[self.pos:self.pos + len(b)] = b
        self.pos += len(b)
        return len(b)

    def seek(self, off, whence=0):
        log.append('s%d,%d' % (off, whence))
        if 's' not in self.flags:
            raise io.UnsupportedOperation('seek')
        base = (0, self.pos, len(self.data))[whence]
        if off + base < 0:
            raise OSError(22, 'Invalid argument')
        self.pos = off + base
        return self.pos

    def truncate(self, size=None):
        log.append('t%s' % size)
        if size is None:
            size = self.pos
        if size < len(self.data):
            del self.data[size:]
        else:
            self.data.extend(bytes(size - len(self.data)))
        return size

    def flush(self):
        log.append('f')
        super().flush()

    def close(self):
        if not self.closed:
            log.append('c')
        super().close()


def raw_spec(rng, flags, data, noisy=True):
    def script(kinds, n):
        return [rng.choice(kinds) for _ in range(rng.randint(0, n))]
    rk = ['f', 'f', '1', '2', '3', '5', '7']
    wk = list(rk)
    if noisy:
        rk += ['n', 'e', 'i', 'b', '0'] if rng.random() < .5 else ['n', 'i']
        wk += ['n', 'e', 'i', 'b'] if rng.random() < .3 else ['n', 'n', 'i']
    pos = rng.choice([0, 0, 0, 3])
    rs, ws = script(rk, 25), script(wk, 25)
    text = 'm:%s:%s:%d:%s:%s' % (flags, esc(data), pos,
                                 ''.join(k for k in rs), ''.join(ws))
    return text, Raw(flags, data, pos, rs, ws)


class Session:
    def __init__(self, header, make):
        self.header = header
        self.cookies = []
        self.ops = 0
        self.obj = None
        self.base = None
        self.emit(header, make, creating=True)

    def emit(self, op, func, creating=False):
        del log[:]
        ok = True
        try:
            v = func()
            if creating:
                self.obj = v
                v = 'ok'
            else:
                v = show(v)
        except Exception as e:
            v = error(e)
            ok = False
            e.__traceback__ = None
        if log:
            v += ' ~' + ' '.join(log)
        lines.append(op + '|' + v)
        self.ops += 1
        return ok


def flags3(f):
    out = []
    for name in ('readable', 'writable', 'seekable'):
        try:
            out.append(str(getattr(f, name)()))
        except Exception as e:
            out.append(error(e))
    return out


def readinto(f, name, n):
    b = bytearray(b'.' * n)
    k = getattr(f, name)(b)
    return [k, bytes(b)]


BYTE_PIECES = [b'a', b'bc', b'def', b'\n', b'\n', b'\r\n', b'\x00\xff',
               b'0123456789', b'line one\n', b'xyz' * 9]


def rand_bytes(rng, n=6):
    return b''.join(rng.choice(BYTE_PIECES) for _ in range(rng.randint(0, n)))


def size(rng, big=20):
    return rng.choice([0, 1, 2, 3, 5, 8, rng.randint(0, big), 40])


def common_op(s, rng, seekmax=40):
    f = s.obj
    k = rng.randrange(9)
    if k < 3 and isinstance(f, io.TextIOWrapper):
        return   # text_op has seek and tell with cookies
    if k == 0:
        o, w = rng.randint(-10, seekmax), rng.choice([0, 0, 0, 1, 1, 2, 2, 7])
        if w == 0 and rng.random() < .9:
            o = abs(o)
        s.emit('sk %d %d' % (o, w), lambda: f.seek(o, w))
    elif k in (1, 2):
        s.emit('tl', f.tell)
    elif k == 3:
        if rng.random() < .5:
            s.emit('tr', f.truncate)
        else:
            n = rng.randint(-1, 30)
            s.emit('tr %d' % n, lambda: f.truncate(n))
    elif k == 4:
        s.emit('fl', f.flush)
    elif k == 5:
        s.emit('fg', lambda: flags3(f))
    elif k == 6 and rng.random() < .3:
        s.emit('cl', f.close)
    elif k == 7:
        s.emit('cd', lambda: f.closed)
    elif k == 8 and rng.random() < .5:
        s.emit('tty', f.isatty)


def read_op(s, rng, peek=True):
    f = s.obj
    k = rng.choice(['r', 'r', 'r', 'ra', 'r1', 'r1a', 'ri', 'ri1', 'rl', 'rl',
                    'rla', 'nx', 'rls', 'pk'])
    n = size(rng)
    if k == 'r':
        s.emit('r %d' % n, lambda: f.read(n))
    elif k == 'ra':
        s.emit('r -1', lambda: f.read())
    elif k == 'r1':
        s.emit('r1 %d' % n, lambda: f.read1(n))
    elif k == 'r1a':
        s.emit('r1 -1', lambda: f.read1())
    elif k in ('ri', 'ri1'):
        name = 'readinto' + k[2:]
        s.emit('%s %d' % (k, n), lambda: readinto(f, name, n))
    elif k == 'rl':
        s.emit('rl %d' % n, lambda: f.readline(n))
    elif k == 'rla':
        s.emit('rl -1', lambda: f.readline())
    elif k == 'nx':
        s.emit('nx', lambda: next(f, None))
    elif k == 'rls':
        h = rng.choice([-1, 0, 4, 12])
        s.emit('rls %d' % h, lambda: f.readlines(h))
    elif peek:
        s.emit('pk', lambda: f.peek(1))


def write_op(s, rng):
    f = s.obj
    if rng.random() < .85:
        b = rand_bytes(rng, 4)
        s.emit('w ' + esc(b), lambda: f.write(b))
    else:
        bs = [rand_bytes(rng, 2) for _ in range(rng.randint(0, 3))]
        s.emit('wl %d ' % len(bs) + ';'.join(esc(b) for b in bs),
               lambda: f.writelines(bs))


def finish(s):
    """Drop the object, which closes it."""
    def drop():
        s.obj = None
        gc.collect()
    s.emit('del', drop)


def gen_bytesio(rng):
    for _ in range(70):
        init = rand_bytes(rng)
        s = Session('!bio ' + esc(init), lambda: io.BytesIO(init))
        for _ in range(rng.randint(5, 30)):
            r = rng.random()
            if r < .45:
                read_op(s, rng, peek=False)
            elif r < .7:
                write_op(s, rng)
            elif r < .95:
                common_op(s, rng)
            else:
                s.emit('gv', s.obj.getvalue)
        s.emit('gv', s.obj.getvalue)
        if rng.random() < .3:
            s.emit('nm', lambda: s.obj.name)
            s.emit('det', lambda: s.obj.detach())
        finish(s)


BUFFERED = {'R': io.BufferedReader, 'W': io.BufferedWriter,
            'D': io.BufferedRandom}


def gen_buffered(rng):
    for i in range(330):
        kind = 'RWD'[i % 3]
        bufsize = rng.choice([1, 2, 4, 8, 8, 10, 16, 64])
        if rng.random() < .04:
            bufsize = rng.choice([0, -1])
        flags = {'R': 'rs', 'W': 'ws', 'D': 'rws'}[kind]
        if rng.random() < .15:
            flags = rng.choice(['r', 'w', 'rw', 's', 'rs', 'ws'])
        data = rand_bytes(rng, 14)
        if rng.random() < .15:
            spec, raw = 'b:' + esc(data), io.BytesIO(data)
        else:
            spec, raw = raw_spec(rng, flags, data, rng.random() < .7)
        s = Session('!buf %s %d %s' % (kind, bufsize, spec),
                    lambda: BUFFERED[kind](raw, bufsize))
        if s.obj is None:
            continue
        for _ in range(rng.randint(5, 25)):
            r = rng.random()
            if kind == 'D':
                r = r * 1.35 if r < .74 else r
            if (kind == 'R' and r < .75) or (kind == 'D' and r < .5) or (
                    r < .03):
                read_op(s, rng)
            elif (kind == 'W' and r < .7) or (kind == 'D' and r < .8) or (
                    .75 < r < .77):
                if kind == 'R' and rng.random() < .7:
                    continue
                write_op(s, rng)
            else:
                common_op(s, rng)
        if rng.random() < .15:
            s.emit('rp', lambda: repr(s.obj))
            s.emit('nm', lambda: s.obj.name)
            s.emit('md', lambda: s.obj.mode)
        if rng.random() < .15:
            def detach():
                s.obj.detach()
            if s.emit('det', detach):
                s.emit('rp', lambda: repr(s.obj))
            s.emit('r 1', lambda: s.obj.read(1))
            s.emit('fl', lambda: s.obj.flush())
            s.emit('cd', lambda: s.obj.closed)
        finish(s)
        if isinstance(raw, Raw):
            s.emit('raw', lambda: [bytes(raw.data), raw.pos, raw.closed])


def gen_pair(rng):
    for _ in range(40):
        bufsize = rng.choice([1, 4, 8, 16])
        f1 = 'r' if rng.random() < .95 else 'w'
        f2 = 'w' if rng.random() < .95 else 'r'
        t1, r1 = raw_spec(rng, f1, rand_bytes(rng, 12), rng.random() < .5)
        t2, r2 = raw_spec(rng, f2, b'', rng.random() < .5)
        s = Session('!pair %d %s %s' % (bufsize, t1, t2),
                    lambda: io.BufferedRWPair(r1, r2, bufsize))
        if s.obj is None:
            continue
        for _ in range(rng.randint(5, 20)):
            r = rng.random()
            if r < .5:
                read_op(s, rng)
            elif r < .8:
                write_op(s, rng)
            else:
                common_op(s, rng)
        s.emit('cl', s.obj.close)
        s.emit('cd', lambda: s.obj.closed)
        finish(s)


TEXT = ['a', 'bc', 'word ', '\n', '\n', '\r\n', '\r', '\u00e9', '\u20ac',
        '\u4e2d\u6587', '\u3042', '\U0001f600', '0123456789', 'line\n']


def rand_text(rng, n=6, pieces=TEXT):
    return ''.join(rng.choice(pieces) for _ in range(rng.randint(0, n)))


def text_op(s, rng, wrapper):
    f = s.obj
    r = rng.random()
    if r < .4:
        k = rng.choice(['r', 'r', 'ra', 'rl', 'rl', 'rla', 'rla', 'nx',
                        'rls'])
        n = size(rng)
        if k == 'r':
            s.emit('r %d' % n, lambda: f.read(n))
        elif k == 'ra':
            s.emit('r -1', lambda: f.read())
        elif k == 'rl':
            s.emit('rl %d' % n, lambda: f.readline(n))
        elif k == 'rla':
            s.emit('rl -1', lambda: f.readline())
        elif k == 'nx':
            s.emit('nx', lambda: next(f, None))
        else:
            h = rng.choice([-1, 0, 4, 12])
            s.emit('rls %d' % h, lambda: f.readlines(h))
    elif r < .6:
        if rng.random() < .9:
            t = rand_text(rng, 4)
            s.emit('w ' + esc(t), lambda: f.write(t))
        else:
            ts = [rand_text(rng, 2) for _ in range(rng.randint(0, 3))]
            s.emit('wl %d ' % len(ts) + ';'.join(esc(t) for t in ts),
                   lambda: f.writelines(ts))
    elif r < .72 and wrapper:
        def tell():
            c = f.tell()
            s.cookies.append(c)
            return str(c)
        s.emit('tl', tell)
    elif r < .82 and wrapper:
        if s.cookies:
            i = rng.randrange(len(s.cookies))

            def seek():
                c = f.seek(s.cookies[i])
                return str(c)
            s.emit('sks %d' % i, seek)
    elif r < .87:
        s.emit('ns', lambda: f.newlines)
    elif r < .9 and wrapper:
        w = rng.choice([1, 2, 2, 5])
        o = rng.choice([0, 0, 0, 0, 1])
        s.emit('sk %d %d' % (o, w), lambda: str(f.seek(o, w)))
    elif r < .92 and wrapper:
        o = rng.choice([0, 0, 0, -1, 4])
        s.emit('sk %d 0' % o, lambda: str(f.seek(o, 0)))
    elif r < .94 and wrapper:
        reconfigure_op(s, rng)
    elif not wrapper or r > .96:
        common_op(s, rng, 25)


def reconfigure_op(s, rng):
    enc = rng.choice(['-', '-', 'utf-8', 'latin-1', 'utf-16', 'nope'])
    err = rng.choice(['-', '-', 'replace', 'ignore'])
    nl = rng.choice(['-', '-'] + list(NEWLINES))
    lb = rng.choice('-01')
    wt = rng.choice('-01')
    kw = {}
    if enc != '-':
        kw['encoding'] = enc
    if err != '-':
        kw['errors'] = err
    if nl != '-':
        kw['newline'] = NEWLINES[nl]
    if lb != '-':
        kw['line_buffering'] = lb == '1'
    if wt != '-':
        kw['write_through'] = wt == '1'
    s.emit('rc %s %s %s %s %s' % (enc, err, nl, lb, wt),
           lambda: s.obj.reconfigure(**kw))
    s.emit('enc', lambda: [s.obj.encoding, s.obj.errors])


def gen_stringio(rng):
    for _ in range(100):
        nl = rng.choice('NELRCNELRCX')
        init = rand_text(rng)
        s = Session('!sio %s %s' % (nl, esc(init)),
                    lambda: io.StringIO(init, NEWLINES[nl]))
        if s.obj is None:
            continue
        s.emit('gv', s.obj.getvalue)
        for _ in range(rng.randint(5, 25)):
            text_op(s, rng, False)
        s.emit('gv', s.obj.getvalue)
        s.emit('enc', lambda: [s.obj.encoding, s.obj.errors])
        finish(s)


# iso2022_jp is left out: CPython 3.12.3 crashes after a seek to a plain
# position, which sets a decoder state of 0
ENCODINGS = ['utf-8'] * 8 + [
    'latin-1', 'ascii', 'utf-16', 'utf-16', 'utf-16-le', 'utf-16-be',
    'utf-32', 'utf-32-le', 'utf-8-sig', 'utf-8-sig', 'cp1252', 'utf-7',
    'shift_jis', 'gb2312', 'euc_kr', 'big5', 'euc_jp', 'gbk']


def gen_text(rng):
    for i in range(520):
        enc = rng.choice(ENCODINGS)
        if rng.random() < .02:
            enc = rng.choice(['nope', 'hex', 'rot13', 'zlib', 'base64'])
        err = rng.choice(['strict', 'strict', 'strict', 'replace', 'ignore',
                          'surrogateescape', 'backslashreplace', '-'])
        nl = rng.choice('NNNEELRC')
        if rng.random() < .02:
            nl = 'X'
        text = rand_text(rng, 14)
        try:
            data = text.encode(enc, 'ignore')
        except Exception:
            data = b'data\n'
        if rng.random() < .12:
            k = rng.randint(0, len(data))
            data = data[:k] + rng.choice([b'\xff', b'\x80', b'\xe4\xb8',
                                          b'\xd8\x00\x41']) + data[k:]
        lb, wt = rng.random() < .15, rng.random() < .15
        inner = rng.choice('bbbbRWDDD')
        raw = None
        if inner == 'b':
            spec = 'b:' + esc(data)

            def base():
                return io.BytesIO(data)
        else:
            flags = {'R': 'r', 'W': 'w', 'D': 'rw'}[inner]
            if inner == 'D' or rng.random() < .7:
                flags += 's'
            bufsize = rng.choice([4, 8, 16, 64])
            t, raw = raw_spec(rng, flags, data, False)
            raw.pos = 0
            t = ':'.join(t.split(':')[:3] + ['0'] + t.split(':')[4:])
            spec = '%s:%d:%s' % (inner, bufsize, t)

            def base():
                return BUFFERED[inner](raw, bufsize)
        posix = 'P' if nl == 'N' and inner != 'R' else ''
        s = None
        buf = base()

        def make():
            return io.TextIOWrapper(buf, enc, None if err == '-' else err,
                                    NEWLINES[nl], lb, wt)
        s = Session('!%stxt %s %s %s %d%d %s' % (
            posix, enc, err, nl, lb, wt, spec), make)
        if s.obj is None:
            del log[:]
            buf = None
            continue
        if rng.random() < .8:
            cs = rng.choice([1, 2, 3, 5, 8, 16, 0])

            def chunk():
                s.obj._CHUNK_SIZE = cs
            s.emit('cs %d' % cs, chunk)
        for _ in range(rng.randint(5, 30)):
            text_op(s, rng, True)
        if inner == 'b':
            s.emit('fl', s.obj.flush)
            s.emit('bv', buf.getvalue)
        if rng.random() < .1:
            if inner != 'b':
                s.emit('rp', lambda: repr(s.obj))

            def detach():
                s.obj.detach()
            s.emit('det', detach)
            s.emit('rl -1', lambda: s.obj.readline())
            s.emit('rp', lambda: repr(s.obj))
            s.emit('cd', lambda: s.obj.closed)
            s.emit('fl', lambda: s.obj.flush())
        buf = None
        finish(s)
        if raw is not None:
            s.emit('raw', lambda: [bytes(raw.data), raw.pos, raw.closed])


def gen_newline_decoder(rng):
    import codecs
    for _ in range(60):
        enc = rng.choice(['-', '-', 'utf-8', 'utf-16'])
        tr = rng.random() < .6

        def make():
            d = None
            if enc != '-':
                d = codecs.getincrementaldecoder(enc)()
            return io.IncrementalNewlineDecoder(d, tr)
        s = Session('!nl %s %d' % (enc, tr), make)
        d = s.obj
        states = []
        for _ in range(rng.randint(4, 14)):
            k = rng.random()
            t = rand_text(rng, 3, ['a', '\r', '\n', '\r\n', '\u00e9'])
            fin = rng.random() < .2
            if k < .7:
                if enc == '-':
                    s.emit('dt %s %d' % (esc(t), fin),
                           lambda: d.decode(t, fin))
                else:
                    b = t.encode('utf-16-le' if enc == 'utf-16' else enc)
                    if rng.random() < .3:
                        b = b[:-1]
                    s.emit('db %s %d' % (esc(b), fin),
                           lambda: d.decode(b, fin))
            elif k < .8:
                s.emit('ns', lambda: d.newlines)
            elif k < .88:
                def get():
                    states.append(d.getstate())
                    return states[-1]
                s.emit('gs', get)
            elif k < .94 and states:
                i = rng.randrange(len(states))
                s.emit('ss %d' % i, lambda: d.setstate(states[i]))
            elif k > .96:
                s.emit('rst', d.reset)
        s.emit('ns', lambda: d.newlines)
        d = None
        finish(s)


def put(name, data):
    with io.open(name, 'wb') as f:
        f.write(data)
    lines.append('put %s %s|ok' % (name, esc(data)))


def cat(name):
    def get():
        with io.open(name, 'rb') as f:
            return f.read()
    Session.emit(CAT, 'cat ' + name, get)


CAT = Session.__new__(Session)
CAT.ops = 0


def gen_fileio(rng):
    modes = ['r', 'w', 'a', 'x', 'r+', 'w+', 'a+', 'x+', 'rb', 'rb+', '+r',
             'b', '', '+', 'rw', 'r++', 'q', 'rt', 'U']
    for i in range(110):
        name = 'f1'
        put(name, rand_bytes(rng, 8))
        mode = modes[i % len(modes)] if i < 40 else rng.choice(modes[:11])
        if mode[:1] == 'x':
            name = rng.choice(['f1', 'nx%d' % i])
        elif rng.random() < .08:
            name = rng.choice(['missing', 'no/dir'])
        cfd = '1' if rng.random() < .95 else '0'
        s = Session('!fio %s %s %s' % (name, esc(mode) or '-', cfd),
                    lambda: io.FileIO(name, mode, cfd == '1'))
        if s.obj is not None:
            f = s.obj
            for _ in range(rng.randint(4, 20)):
                r = rng.random()
                if r < .4:
                    n = size(rng)
                    k = rng.randrange(5)
                    if k == 0:
                        s.emit('r -1', f.read)
                    elif k == 1:
                        s.emit('ri %d' % n,
                               lambda: readinto(f, 'readinto', n))
                    elif k == 2:
                        s.emit('rl -1', f.readline)
                    elif k == 3:
                        s.emit('rall', f.readall)
                    else:
                        s.emit('r %d' % n, lambda: f.read(n))
                elif r < .7:
                    write_op(s, rng)
                else:
                    common_op(s, rng)
            s.emit('rp', lambda: repr(f))
            s.emit('nm', lambda: f.name)
            s.emit('md', lambda: f.mode)
            f = None
            finish(s)
        if s.obj is None and os.path.exists(name):
            cat(name)


def gen_open(rng):
    os.mkdir('adir')
    lines.append('mkdir adir|ok')
    put('f2', b'one\ntwo\r\nthree\r\xc3\xa9nd')
    chars = 'rwaxb+t'
    modes = [a for a in chars] + [a + b for a in chars for b in chars]
    modes += ['', 'rb+', 'r+b', '+br', 'rtb', 'wt+', 'U', 'rU', 'r b', 'at+',
              'bad mode', 'rwb']
    for m in modes:
        name = 'f2'
        if 'x' in m:
            name = 'x' + str(len(lines))
        for bs in ((-1,) if len(m) != 2 else (-1, 0)):
            session = Session('!Popen %s %s %d - - N' % (
                name, esc(m) or '-', bs), lambda: io.open(
                    name, m, bs, encoding=None))
            if session.obj is not None:
                session.emit('cls', lambda: type(session.obj).__name__)
                session.emit('rp', lambda: repr(session.obj).replace(
                    "'UTF-8'", 'E'))
                finish(session)
    cases = [
        ('f2', 'rb', -1, 'utf-8', '-', 'N'), ('f2', 'rb', -1, '-', 'x', 'N'),
        ('f2', 'rb', -1, '-', '-', 'E'), ('f2', 'r', 0, '-', '-', 'N'),
        ('f2', 'r', -1, 'nope', '-', 'N'), ('f2', 'r', -1, 'utf-8', '-', 'X'),
        ('gone', 'r', -1, '-', '-', 'N'), ('gone/x', 'w', -1, '-', '-', 'N'),
        ('f2', 'x', -1, '-', '-', 'N'), ('f2', 'r', 1, 'utf-8', '-', 'N')]
    for name, m, bs, enc, err, nl in cases:
        s = Session('!open %s %s %d %s %s %s' % (name, m, bs, enc, err, nl),
                    lambda: io.open(
                        name, m, bs, None if enc == '-' else enc,
                        None if err == '-' else err, NEWLINES[nl]))
        if s.obj is not None:
            finish(s)
    Session('!Popen adir rb -1 - - N', lambda: io.open('adir', 'rb'))
    Session('!Popen adir r -1 - - N', lambda: io.open('adir', 'r'))
    for i in range(110):
        text = i % 2 == 0
        m = rng.choice(['r', 'w', 'a', 'r+', 'w+', 'a+'])
        bs = rng.choice([-1, -1, 1, 4, 16])
        if text:
            enc = rng.choice(['utf-8', 'utf-8', 'utf-16', 'latin-1'])
            nl = rng.choice('NELRC')
            put('f3', rand_text(rng, 10).encode(enc, 'ignore'))
            posix = 'P' if nl == 'N' and m != 'r' else ''
            s = Session('!%sopen f3 %s %d %s replace %s' % (
                posix, esc(m), bs, enc, nl),
                lambda: io.open('f3', m, bs, enc, 'replace', NEWLINES[nl]))
            for _ in range(rng.randint(4, 20)):
                text_op(s, rng, True)
        else:
            posix = ''
            m += 'b'
            if bs == 1:
                bs = 5
            put('f3', rand_bytes(rng, 10))
            s = Session('!open f3 %s %d - - N' % (esc(m), bs),
                        lambda: io.open('f3', m, bs))
            for _ in range(rng.randint(4, 20)):
                r = rng.random()
                if r < .5:
                    read_op(s, rng, 'r' in m or '+' in m)
                elif r < .75:
                    write_op(s, rng)
                else:
                    common_op(s, rng)
        s.emit('rp', lambda: repr(s.obj))
        s.emit('nm', lambda: s.obj.name)
        s.emit('md', lambda: s.obj.mode)
        finish(s)
        if not posix:
            cat('f3')


def lit(s):
    parts = ["'%s'" % s[i:i + 240].replace("'", "''")
             for i in range(0, len(s), 240)]
    return ' +\n    '.join(parts)


def main():
    import warnings
    warnings.simplefilter('ignore')
    if sys.version_info[:2] != (3, 12):
        sys.exit('CPython 3.12 is needed')
    cwd = os.getcwd()
    out = os.path.abspath(OUT)
    tmp = tempfile.mkdtemp()
    os.chdir(tmp)
    try:
        for seed, gen in enumerate((
                gen_bytesio, gen_stringio, gen_buffered, gen_pair, gen_text,
                gen_newline_decoder, gen_fileio, gen_open)):
            gen(random.Random(20261222 + seed))
    finally:
        os.chdir(cwd)
        shutil.rmtree(tmp)
    with open(out, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/io_goldens.py from CPython %s; do not '
                'edit. }\n' % sys.version.split()[0])
        f.write('const\n  IO_GOLDENS: array[0..%d] of string = (\n' % (
            len(lines) - 1))
        f.write(',\n'.join('    ' + lit(x) for x in lines))
        f.write(');\n')
    print(len(lines), 'lines')


if __name__ == '__main__':
    main()
