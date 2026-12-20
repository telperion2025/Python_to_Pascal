"""Record CPython mmap behaviour for the Mmap unit.

Run with CPython 3.12 on Linux (the checked-in .inc was made with
3.12.13 on x86_64):

    python3.12 src/mmap_goldens.py

Writes units/fpc/Mmap/mmap_goldens.inc. Each case is a script of ops
run in /tmp/mmgold (the working directory during the case). Ops create
files, open descriptors on them, map them (or anonymous memory) with
mmap.mmap and call the mapping's methods. Ops are joined by #2, an
op's fields by #1, and the expected value is the #2-joined list of op
results ('ok', a value, or 'ERR <exception name> <message>').

The generator runs each op as it picks the next one, so it can keep
away from what would crash CPython itself: it never shrinks a file
under a second mapping (a read past the end of a file raises SIGBUS),
never resizes to 0 and never maps with PROT_EXEC or without
PROT_READ.

The first op of a case, 'reset', carries 'P' when every op in the
case behaves the same on Windows, by the Windows branch of
mmapmodule.c: file mappings without flags/prot, offsets 0 or 65536
(the allocation granularity there), anonymous mappings with length
> 0 and write access, flush only from offset 0, and no resize, madvise, size() of anonymous
memory, bad descriptors or reads of a file that has a live mapping.
The Windows test runs only those cases; the rest are 'U' (POSIX).
Bytes print as hex, or as 'L<length>:<md5>' when longer than 64.
"""

import hashlib
import mmap
import os
import random
import shutil
import sys

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'Mmap', 'mmap_goldens.inc')

ROOT = '/tmp/mmgold'
NONE = '\x06'

MADVS = ['MADV_NORMAL', 'MADV_RANDOM', 'MADV_SEQUENTIAL',
         'MADV_WILLNEED', 'MADV_DONTNEED', 'MADV_DONTFORK',
         'MADV_DOFORK', 'MADV_DONTDUMP', 'MADV_DODUMP']


def unhx(s):
    if s.startswith('R'):
        n, _, seed = s[1:].partition(':')
        seed = bytes.fromhex(seed)
        n = int(n)
        return (seed * (n // len(seed) + 1))[:n]
    return bytes.fromhex(s)


def fmt_bytes(b):
    b = bytes(b)
    if len(b) > 64:
        return 'L%d:%s' % (len(b), hashlib.md5(b).hexdigest())
    return 'b:' + b.hex()


def fmt(v):
    if v is None:
        return 'None'
    if isinstance(v, bool):
        return str(v)
    if isinstance(v, int):
        return str(v)
    if isinstance(v, (bytes, bytearray)):
        return fmt_bytes(v)
    if isinstance(v, list) and len(v) > 64:
        return 'N%d:%s' % (len(v), hashlib.md5(b''.join(v)).hexdigest())
    if isinstance(v, list):
        return '[' + ','.join(fmt(x) for x in v) + ']'
    return str(v)


def opt(v):
    return NONE if v is None else str(v)


class Session:
    def __init__(self, rng):
        self.rng = rng
        self.files = {}      # name -> True
        self.fds = {}        # slot -> (fd, name, mode)
        self.maps = {}       # slot -> dict(m, file, anon, access)
        self.views = {}      # slot -> memoryview
        self.ops = []
        self.res = []
        self.portable = True
        self.nmaps = 0
        self.nfds = 0
        self.nviews = 0

    # -- running -----------------------------------------------------
    def run(self, op, portable=True):
        if not portable:
            self.portable = False
        self.ops.append(op)
        try:
            r = self.do(op)
        except Exception as e:  # noqa: BLE001
            r = 'ERR %s %s' % (type(e).__name__, e)
        self.res.append(r)
        return r

    def do(self, op):
        k = op[0]
        if k == 'reset':
            return 'ok'
        if k == 'mkfile':
            with open(op[1], 'wb') as f:
                f.write(unhx(op[2]))
            self.files[op[1]] = True
            return 'ok'
        if k == 'open':
            flags = os.O_RDONLY if op[3] == 'r' else os.O_RDWR
            fd = os.open(op[2], flags)
            self.fds[op[1]] = (fd, op[2], op[3])
            return 'ok'
        if k == 'closefd':
            fd = self.fds.pop(op[1])[0]
            os.close(fd)
            return 'ok'
        if k == 'filedata':
            with open(op[1], 'rb') as f:
                return fmt_bytes(f.read())
        if k == 'filesize':
            return str(os.path.getsize(op[1]))
        if k == 'new':
            spec = op[2]
            if spec == '-1':
                fd, fname = -1, None
            elif spec == 'bad':
                fd, fname = 999, None
            else:
                fd, fname = self.fds[spec][0], self.fds[spec][1]
            kw = {}
            for name, v in zip(('flags', 'prot', 'access', 'offset'),
                               op[4:8]):
                if v != NONE:
                    kw[name] = int(v)
            m = mmap.mmap(fd, int(op[3]), **kw)
            self.maps[op[1]] = dict(m=m, file=fname, anon=(fd == -1))
            return 'ok'
        if k == 'release':
            self.views.pop(op[1]).release()
            return 'ok'
        m = self.maps[op[1]]['m']
        a = op[2:]
        if k == 'read':
            return fmt(m.read() if a[0] == NONE else m.read(int(a[0])))
        if k == 'read_byte':
            return fmt(m.read_byte())
        if k == 'readline':
            return fmt(m.readline())
        if k == 'write':
            return fmt(m.write(unhx(a[0])))
        if k == 'write_byte':
            return fmt(m.write_byte(int(a[0])))
        if k == 'seek':
            return fmt(m.seek(int(a[0])) if a[1] == NONE
                       else m.seek(int(a[0]), int(a[1])))
        if k == 'tell':
            return fmt(m.tell())
        if k == 'size':
            return fmt(m.size())
        if k in ('find', 'rfind'):
            f = getattr(m, k)
            args = [unhx(a[0])] + [int(x) for x in a[1:] if x != NONE]
            return fmt(f(*args))
        if k == 'flush':
            args = [int(x) for x in a if x != NONE]
            return fmt(m.flush(*args))
        if k == 'move':
            return fmt(m.move(int(a[0]), int(a[1]), int(a[2])))
        if k == 'resize':
            return fmt(m.resize(int(a[0])))
        if k == 'madvise':
            args = [getattr(mmap, a[0]) if a[0].startswith('MADV')
                    else int(a[0])] + [int(x) for x in a[1:] if x != NONE]
            return fmt(m.madvise(*args))
        if k == 'close':
            return fmt(m.close())
        if k == 'closed':
            return fmt(m.closed)
        if k == 'len':
            return fmt(len(m))
        if k == 'repr':
            return repr(m)
        if k == 'getitem':
            return fmt(m[int(a[0])])
        if k == 'getslice':
            s = slice(*[None if x == NONE else int(x) for x in a[:3]])
            return fmt(m[s])
        if k == 'setitem':
            m[int(a[0])] = int(a[1])
            return 'ok'
        if k == 'setslice':
            s = slice(*[None if x == NONE else int(x) for x in a[:3]])
            m[s] = unhx(a[3])
            return 'ok'
        if k == 'delitem':
            del m[int(a[0])]
            return 'ok'
        if k == 'delslice':
            del m[int(a[0]):int(a[1])]
            return 'ok'
        if k == 'iter':
            return fmt(list(m))
        if k == 'enter':
            m.__enter__()
            return 'ok'
        if k == 'exit':
            m.__exit__(None, None, None)
            return 'ok'
        if k == 'export':
            self.views[a[0]] = memoryview(m)
            return 'ok'
        if k == 'data':
            return fmt(m[:])
        raise KeyError(k)

    def finish(self):
        for v in self.views.values():
            v.release()
        for d in self.maps.values():
            d['m'].close()
        for fd, _, _ in self.fds.values():
            os.close(fd)

    # -- helpers for picking ops ---------------------------------------
    def live_maps(self):
        return [s for s, d in self.maps.items() if not d['m'].closed]

    def maps_on(self, name):
        return [s for s, d in self.maps.items()
                if d['file'] == name and not d['m'].closed]

    def mlen(self, slot):
        m = self.maps[slot]['m']
        return 0 if m.closed else len(m)


def rand_content(rng, n):
    if n == 0:
        return ''
    if rng.random() < 0.4:
        seed = bytes(rng.choice(b'abcxyz\n\x00\xff') for _ in
                     range(rng.randint(1, 8)))
    else:
        seed = bytes(rng.randrange(256) for _ in range(rng.randint(1, 8)))
    return 'R%d:%s' % (n, seed.hex())


def rand_size(rng):
    r = rng.random()
    if r < 0.1:
        return 0
    if r < 0.75:
        return rng.randint(1, 120)
    if r < 0.9:
        return rng.randint(121, 5000)
    return rng.randint(65537, 70000)


def make_file(s, name):
    n = rand_size(s.rng)
    s.run(('mkfile', name, rand_content(s.rng, n)))
    return n


def open_fd(s, name, mode):
    slot = 'f%d' % s.nfds
    s.nfds += 1
    s.run(('open', slot, name, mode))
    return slot


def new_map(s, fslot, size, mode, raw=False):
    """Pick constructor arguments; return the map slot."""
    rng = s.rng
    slot = 'm%d' % s.nmaps
    s.nmaps += 1
    portable = True
    anon = fslot == '-1'
    bad = fslot == 'bad'
    # length
    r = rng.random()
    if anon or bad:
        length = rng.choice([1, 7, 64, 100, 4096, 5000]) \
            if r < 0.9 else rng.choice([0, -1])
    elif r < 0.35:
        length = 0
    elif r < 0.85:
        length = rng.randint(1, max(1, size))
    elif r < 0.95:
        length = size + rng.randint(1, 50)
    else:
        length = -rng.randint(1, 5)
    # offset
    r = rng.random()
    if r < 0.6:
        offset = None
    elif r < 0.75:
        offset = 0
    elif r < 0.88:
        offset = 65536
    elif r < 0.95:
        offset = rng.choice([1, 100, 4095])
    else:
        offset = -rng.choice([1, 4096])
    if anon and offset not in (None, 0):
        offset = None
    if offset == 65536 and length > 0 and not anon:
        length = min(length, max(1, size - 65536))
    flags = prot = None
    access = None
    if raw:
        flags = rng.choice([mmap.MAP_SHARED, mmap.MAP_PRIVATE,
                            mmap.MAP_SHARED | mmap.MAP_POPULATE,
                            mmap.MAP_PRIVATE | mmap.MAP_STACK,
                            mmap.MAP_SHARED | mmap.MAP_DENYWRITE, 0,
                            None])
        prot = rng.choice([mmap.PROT_READ,
                           mmap.PROT_READ | mmap.PROT_WRITE, None])
        if rng.random() < 0.15:
            access = rng.choice([1, 2, 3])
        if flags == 0 and prot is None:
            prot = mmap.PROT_READ
        portable = False
    else:
        r = rng.random()
        if r < 0.25:
            access = None
        elif r < 0.95:
            access = rng.choice([0, 1, 2, 3])
        else:
            access = rng.choice([4, -1])
    # portability by the Windows branch of new_mmap_object
    if bad:
        portable = False
    if offset not in (None, 0, 65536):
        portable = False
    if access not in (None, 0, 1, 2, 3):
        if length < 0 or (offset or 0) < 0:
            portable = False
    if anon:
        if length <= 0 or access not in (None, 0, 2):
            portable = False
    elif not bad:
        if length > 0 and (offset or 0) >= 0 and \
                (offset or 0) + length > size:
            portable = False
        if mode == 'r' and access not in (1,):
            portable = False
        if mode == 'r' and access == 3:
            portable = False
    s.run(('new', slot, fslot, str(length), opt(flags), opt(prot),
           opt(access), opt(offset)), portable)
    return slot


def pick_bytes(s, slot, maxn=12):
    rng = s.rng
    m = s.maps[slot]['m']
    n = s.mlen(slot)
    if n and rng.random() < 0.6:
        a = rng.randrange(n)
        b = min(n, a + rng.randint(0, maxn))
        try:
            return m[a:b].hex()
        except ValueError:
            pass
    k = rng.randint(0, maxn)
    return bytes(rng.choice(b'abc\n\x00xyz\xff')
                 for _ in range(k)).hex()


def idx(s, slot, spread=3):
    n = s.mlen(slot)
    return s.rng.randint(-n - spread, n + spread)


def rand_op(s, slot, fam):
    """One op on map slot; returns (op, portable)."""
    rng = s.rng
    d = s.maps[slot]
    n = s.mlen(slot)
    anon = d['anon']
    ops = ['read', 'read_byte', 'readline', 'write', 'write_byte', 'seek',
           'tell', 'find', 'rfind', 'flush', 'move', 'len', 'repr',
           'size', 'data']
    if fam == 'slice':
        ops = ['getitem', 'getslice', 'setitem', 'setslice', 'iter',
               'getitem', 'getslice', 'setslice', 'data', 'delitem',
               'delslice', 'len']
    if fam == 'life':
        ops += ['close', 'closed', 'export', 'release', 'enter', 'exit',
                'resize', 'madvise', 'resize', 'madvise', 'flush']
    k = rng.choice(ops)
    p = True
    if k == 'read':
        r = rng.random()
        a = NONE if r < 0.2 else str(rng.randint(-2, n + 3))
        return ('read', slot, a), p
    if k in ('read_byte', 'readline', 'tell', 'len', 'repr', 'data',
             'iter', 'closed', 'enter'):
        return (k, slot), p
    if k == 'write':
        if rng.random() < 0.3:
            data = pick_bytes(s, slot)
        else:
            data = bytes(rng.randrange(256) for _ in
                         range(rng.randint(0, 10))).hex()
        return ('write', slot, data), p
    if k == 'write_byte':
        v = rng.choice([rng.randrange(256), rng.randrange(256), -1, 256,
                        10, 0])
        return ('write_byte', slot, str(v)), p
    if k == 'seek':
        how = rng.choice([NONE, '0', '1', '2', '2', '3', '-1'])
        if how in (NONE, '0'):
            dist = rng.randint(-2, n + 2)
        elif how == '2':
            dist = rng.randint(-n - 2, 2)
        else:
            dist = rng.randint(-n - 2, n + 2)
        return ('seek', slot, str(dist), how), p
    if k in ('find', 'rfind'):
        sub = pick_bytes(s, slot, 6)
        r = rng.random()
        if r < 0.4:
            args = []
        elif r < 0.7:
            args = [str(idx(s, slot))]
        else:
            args = [str(idx(s, slot)), str(idx(s, slot))]
        args += [NONE] * (2 - len(args))
        return (k, slot, sub) + tuple(args), p
    if k == 'flush':
        r = rng.random()
        if r < 0.4:
            args = [NONE, NONE]
        elif r < 0.6:
            args = [str(rng.randint(-1, n + 1)), NONE]
        else:
            args = [str(rng.randint(-1, n + 1)), str(rng.randint(-1, n + 1))]
        # msync wants a page-aligned address; FlushViewOfFile does not
        if anon or args[0] not in (NONE, '0'):
            p = False
        return ('flush', slot) + tuple(args), p
    if k == 'move':
        return ('move', slot, str(rng.randint(-1, n)),
                str(rng.randint(-1, n)), str(rng.randint(-1, n + 1))), p
    if k == 'size':
        return ('size', slot), not anon
    if k == 'close':
        return ('close', slot), p
    if k == 'exit':
        return ('exit', slot), p
    if k == 'export':
        v = 'v%d' % s.nviews
        s.nviews += 1
        return ('export', slot, v), p
    if k == 'release':
        if not s.views:
            return ('tell', slot), p
        return ('release', rng.choice(sorted(s.views))), p
    if k == 'resize':
        # never under a second mapping of the same file, never to 0
        if not anon and len(s.maps_on(d['file'])) > 1:
            return ('tell', slot), p
        if rng.random() < 0.05:
            ns = -1
        else:
            ns = rng.choice([1, max(1, n // 2), n + 1, n + 100,
                             rng.randint(1, 6000)])
        return ('resize', slot, str(ns)), False
    if k == 'madvise':
        opt_ = rng.choice(MADVS + ['999'])
        r = rng.random()
        if r < 0.3:
            args = [NONE, NONE]
        elif r < 0.6:
            args = [rng.choice(['0', '0', '1', str(n), str(n - 1), '-1',
                                '4096']), NONE]
        else:
            args = [rng.choice(['0', '0', '4096', '1', '-1']),
                    str(rng.choice([0, 1, n, n + 5000, -1,
                                    2 ** 63 - 1]))]
        return ('madvise', slot, opt_) + tuple(args), False
    if k == 'getitem':
        return ('getitem', slot, str(idx(s, slot))), p
    if k == 'getslice':
        return ('getslice', slot) + slice_args(s, slot), p
    if k == 'setitem':
        v = rng.choice([rng.randrange(256), -1, 256, 255, 0])
        return ('setitem', slot, str(idx(s, slot)), str(v)), p
    if k == 'setslice':
        a = slice_args(s, slot)
        sl = slice(*[None if x == NONE else int(x) for x in a])
        want = len(range(*sl.indices(n))) if a[2] != '0' else 0
        if rng.random() < 0.15:
            want = max(0, want + rng.choice([-1, 1]))
        data = bytes(rng.randrange(256) for _ in range(want)).hex()
        return ('setslice', slot) + a + (data,), p
    if k == 'delitem':
        return ('delitem', slot, str(idx(s, slot))), p
    if k == 'delslice':
        return ('delslice', slot, str(idx(s, slot)), str(idx(s, slot))), p
    raise AssertionError(k)


def slice_args(s, slot):
    rng = s.rng
    n = s.mlen(slot)

    def one():
        if rng.random() < 0.25:
            return NONE
        return str(rng.randint(-n - 3, n + 3))
    step = rng.choice([NONE, NONE, '1', '2', '3', '-1', '-2', '0', '5',
                       str(-n - 1)])
    return (one(), one(), step)


def make_case(rng, fam):
    s = Session(rng)
    s.run(('reset', 'P'))
    nfiles = 1 if fam != 'ctor' else rng.randint(1, 2)
    sizes = {}
    for i in range(nfiles):
        name = 'file%d' % i
        sizes[name] = make_file(s, name)
    nmaps = 1 if fam in ('rw', 'slice') else rng.randint(1, 3)
    if fam == 'ctor':
        nmaps = rng.randint(1, 3)
    for _ in range(nmaps):
        r = rng.random()
        if r < 0.2:
            fslot, size, mode = '-1', 0, 'rw'
        elif r < 0.23 and fam == 'ctor':
            fslot, size, mode = 'bad', 0, 'rw'
        else:
            name = rng.choice(sorted(sizes))
            mode = 'r' if rng.random() < 0.2 else 'rw'
            fslot = open_fd(s, name, mode)
            size = os.path.getsize(name)
        raw = fam == 'ctor' and rng.random() < 0.35 or \
            fam == 'life' and rng.random() < 0.15
        slot = new_map(s, fslot, size, mode, raw)
        if slot in s.maps and fslot not in ('-1', 'bad') and \
                rng.random() < 0.4:
            s.run(('closefd', fslot))
    if fam == 'ctor':
        for slot in list(s.maps):
            for k in rng.sample(['repr', 'size', 'len', 'data', 'read',
                                 'closed', 'tell'], 3):
                op = (k, slot) if k != 'read' else ('read', slot, NONE)
                s.run(op, k != 'size' or not s.maps[slot]['anon'])
    else:
        nops = {'rw': rng.randint(4, 14), 'slice': rng.randint(4, 12),
                'life': rng.randint(4, 14)}[fam]
        for _ in range(nops):
            live = sorted(s.maps)
            if not live:
                break
            slot = rng.choice(live)
            op, p = rand_op(s, slot, fam)
            s.run(op, p)
    # look at the files at the end (portable once the maps are closed)
    if rng.random() < 0.7:
        names = sorted({d['file'] for d in s.maps.values() if d['file']})
        for slot in sorted(s.maps):
            if s.views:
                break
            s.run(('close', slot))
        for name in names:
            s.run(('filedata', name), not s.maps_on(name))
            if rng.random() < 0.3:
                s.run(('filesize', name), not s.maps_on(name))
    s.finish()
    ops, res = s.ops, s.res
    ops[0] = ('reset', 'P' if s.portable else 'U')
    # ops on a slot whose creation failed do nothing: drop them
    keep = [i for i, r in enumerate(res)
            if not r.startswith('ERR KeyError')]
    return [ops[i] for i in keep], [res[i] for i in keep]


def main():
    rng = random.Random(20261223)
    shutil.rmtree(ROOT, ignore_errors=True)
    os.makedirs(ROOT)
    os.chdir(ROOT)
    fams = [('ctor', 300), ('rw', 450), ('slice', 250), ('life', 300)]
    cases = []
    for fam, n in fams:
        for _ in range(n):
            for name in os.listdir(ROOT):
                os.remove(os.path.join(ROOT, name))
            cases.append(make_case(rng, fam))
    os.chdir('/')
    shutil.rmtree(ROOT, ignore_errors=True)
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/mmap_goldens.py from CPython %s '
                'mmap. Do not edit.\n'
                '  Ops joined by #2, fields by #1; results likewise. }\n\n'
                % sys.version.split()[0])
        f.write('const\n  MmGoldenCount = %d;\n' % len(cases))
        f.write('  MmGoldenOps: array[0..%d] of string = (\n' %
                (len(cases) - 1))
        f.write(',\n'.join('    ' + lit('\x02'.join(
            '\x01'.join(op) for op in c[0])) for c in cases) + ');\n')
        f.write('  MmGoldenExpected: array[0..%d] of string = (\n' %
                (len(cases) - 1))
        f.write(',\n'.join('    ' + lit('\x02'.join(c[1]))
                           for c in cases) + ');\n')
    nerr = sum(r.startswith('ERR') for c in cases for r in c[1])
    nport = sum(c[0][0][1] == 'P' for c in cases)
    print(len(cases), 'cases', nerr, 'error results', nport, 'portable')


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
