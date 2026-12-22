"""Record CPython select/selectors behaviour for the Selectors unit.

Run with CPython 3.12 on Linux (the checked-in .inc was made with
3.12.13):

    python3.12 src/selectors_goldens.py

Writes units/fpc/Selectors/selectors_goldens.inc. Each case is a script
of ops; the expected value of a case is the #2-joined list of op
results: 'ok', a value, or 'ERR <exception name> <message>'.

File descriptors are named in the scripts: 'pipe' makes pN.r/pN.w
(both non-blocking), 'regfile' opens a scratch regular file fN. A
name stands for the descriptor it was given; plain numbers ('-1',
'9999', '5000') are used as they are. Results print names, and the
numbers in KeyError messages are replaced by the latest name given to
that descriptor number, so they do not depend on which numbers the host
hands out. Both processes allocate descriptors in the same order, so the
lowest-free-number rule keeps the two numberings isomorphic.

Cases tagged 'B' use only SelectSelector bookkeeping (no system call
sees a descriptor), so they run on every host; cases tagged 'U' use
pipes, select(), poll and epoll and run on Linux. Ready lists from
selector.select() and epoll.poll() are sorted by name (their order is
the kernel's or a set's); select.select() and poll.poll() keep their
order. Timeouts are 0 or 0.0005 s so nothing blocks.
"""

import errno
import os
import random
import re
import select
import selectors
import sys

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'Selectors', 'selectors_goldens.inc')
SCRATCH = '/tmp/selgold'

SEED = 20261227
N_BOOK = 250
N_UNIX = 650


class Session:
    def __init__(self):
        self.fds = {}        # name -> fd
        self.latest = {}     # fd -> latest name
        self.npipe = 0
        self.nfile = 0
        self.sel = None
        self.poll = None
        self.ep = None
        self.datas = {'-': None, '1': 1, '2': 2, '3': 3}

    def fd(self, tok):
        if tok in self.fds:
            return self.fds[tok]
        return int(tok)

    def name(self, fd):
        return self.latest.get(fd, str(fd))

    def keyrepr(self, key):
        d = '-' if key.data is None else str(key.data)
        return '%s %d %s' % (key.fileobj, key.events, d)

    def fileobj(self, tok):
        # selectors see the name as the fileobj only through repr in
        # messages; the selector gets the int.
        return self.fd(tok)

    def keyout(self, key):
        d = '-' if key.data is None else str(key.data)
        return '%s %d %s' % (self.name(key.fd), key.events, d)

    def err(self, e):
        name = type(e).__name__
        msg = str(e)
        if isinstance(e, KeyError):
            msg = re.sub(r'-?\d+', lambda m: self.name(int(m.group()))
                         if int(m.group()) >= 0 else m.group(), msg)
        return 'ERR %s %s' % (name, msg)

    def run(self, op):
        try:
            return self.run1(op)
        except Exception as e:
            return self.err(e)

    def run1(self, a):
        k = a[0]
        if k == 'reset':
            return 'ok'
        if k == 'pipe':
            r, w = os.pipe()
            os.set_blocking(r, False)
            os.set_blocking(w, False)
            n = 'p%d' % self.npipe
            self.npipe += 1
            self.fds[n + '.r'] = r
            self.fds[n + '.w'] = w
            self.latest[r] = n + '.r'
            self.latest[w] = n + '.w'
            return 'ok'
        if k == 'regfile':
            n = 'f%d' % self.nfile
            self.nfile += 1
            fd = os.open(os.path.join(SCRATCH, n),
                         os.O_RDWR | os.O_CREAT | os.O_TRUNC, 0o600)
            self.fds[n] = fd
            self.latest[fd] = n
            return 'ok'
        if k == 'write':
            return str(os.write(self.fd(a[1]), b'x' * int(a[2])))
        if k == 'read':
            return str(len(os.read(self.fd(a[1]), int(a[2]))))
        if k == 'fill':
            fd = self.fd(a[1])
            total = 0
            while True:
                try:
                    total += os.write(fd, b'y' * 4096)
                except BlockingIOError:
                    break
            return str(total)
        if k == 'drain':
            fd = self.fd(a[1])
            total = 0
            while True:
                try:
                    b = os.read(fd, 65536)
                except BlockingIOError:
                    break
                if not b:
                    break
                total += len(b)
            return str(total)
        if k == 'close':
            os.close(self.fd(a[1]))
            return 'ok'
        # selectors
        if k == 'sel':
            if self.sel is not None:
                self.sel.close()
            self.sel = {'select': selectors.SelectSelector,
                        'poll': selectors.PollSelector,
                        'epoll': selectors.EpollSelector,
                        'default': selectors.DefaultSelector}[a[1]]()
            return type(self.sel).__name__
        if k == 'reg':
            key = self.sel.register(self.fileobj(a[1]), int(a[2]),
                                    self.datas[a[3]])
            return self.keyout(key)
        if k == 'unreg':
            return self.keyout(self.sel.unregister(self.fileobj(a[1])))
        if k == 'mod':
            key = self.sel.modify(self.fileobj(a[1]), int(a[2]),
                                  self.datas[a[3]])
            return self.keyout(key)
        if k == 'getkey':
            return self.keyout(self.sel.get_key(self.fileobj(a[1])))
        if k == 'mapget':
            m = self.sel.get_map()
            if m is None:
                return 'None'
            return self.keyout(m[self.fileobj(a[1])])
        if k == 'map':
            m = self.sel.get_map()
            if m is None:
                return 'None'
            return '%d [%s]' % (len(m), ' '.join(
                sorted(self.name(fd) for fd in m)))
        if k == 'inmap':
            m = self.sel.get_map()
            if m is None:
                return 'None'
            return str(self.fileobj(a[1]) in m)
        if k == 'sselect':
            t = float(a[1])
            res = self.sel.select(t)
            return '[%s]' % ' '.join(sorted(
                '%s:%d' % (self.name(key.fd), ev) for key, ev in res))
        if k == 'sclose':
            self.sel.close()
            return 'ok'
        # select module
        if k == 'select':
            lists = [[self.fd(t) for t in a[i].split(',') if t]
                     for i in (1, 2, 3)]
            t = None if a[4] == 'None' else float(a[4])
            r, w, x = select.select(lists[0], lists[1], lists[2], t)
            return '%s|%s|%s' % tuple(','.join(self.name(f) for f in l)
                                      for l in (r, w, x))
        if k == 'pnew':
            self.poll = select.poll()
            return 'ok'
        if k == 'preg':
            if len(a) > 2:
                self.poll.register(self.fd(a[1]), int(a[2]))
            else:
                self.poll.register(self.fd(a[1]))
            return 'ok'
        if k == 'pmod':
            self.poll.modify(self.fd(a[1]), int(a[2]))
            return 'ok'
        if k == 'punreg':
            self.poll.unregister(self.fd(a[1]))
            return 'ok'
        if k == 'ppoll':
            t = None if a[1] == 'None' else float(a[1])
            res = self.poll.poll(t)
            return '[%s]' % ' '.join('%s:%d' % (self.name(f), ev)
                                     for f, ev in res)
        if k == 'enew':
            if len(a) > 1:
                try:
                    self.ep = select.epoll(int(a[1]), int(a[2]))
                except Exception:
                    # keep the session going on a default epoll
                    self.ep = select.epoll()
                    raise
            else:
                self.ep = select.epoll()
            return 'ok'
        if k == 'ereg':
            if len(a) > 2:
                self.ep.register(self.fd(a[1]), int(a[2]))
            else:
                self.ep.register(self.fd(a[1]))
            return 'ok'
        if k == 'emod':
            self.ep.modify(self.fd(a[1]), int(a[2]))
            return 'ok'
        if k == 'eunreg':
            self.ep.unregister(self.fd(a[1]))
            return 'ok'
        if k == 'epoll':
            res = self.ep.poll(float(a[1]), int(a[2]))
            return '[%s]' % ' '.join(sorted(
                '%s:%d' % (self.name(f), ev) for f, ev in res))
        if k == 'eclose':
            self.ep.close()
            return 'ok'
        if k == 'eclosed':
            return str(self.ep.closed)
        raise SystemExit('unknown op ' + k)

    def cleanup(self):
        for o in (self.sel, self.ep):
            if o is not None:
                try:
                    o.close()
                except Exception:
                    pass
        for fd in set(self.fds.values()):
            try:
                os.close(fd)
            except OSError:
                pass


EVENTS = ['1', '2', '3'] * 4 + ['0', '4', '7', '-1', '8']
DATAS = ['-', '-', '1', '2', '3']
CONSTS = ['-1', '9999', '-5']


def pick_fd(rng, live, dead, consts=True):
    pool = list(live) * 4 + list(dead)
    if consts:
        pool += CONSTS
    return rng.choice(pool)


def case_book(rng):
    # SelectSelector bookkeeping over plain numbers: no system call.
    ops = [('reset', 'B'), ('sel', 'select')]
    nums = ['3', '4', '5', '6', '7', '10', '-1', '-3']
    for _ in range(rng.randint(3, 14)):
        r = rng.random()
        x = rng.choice(nums)
        if r < 0.35:
            ops.append(('reg', x, rng.choice(EVENTS), rng.choice(DATAS)))
        elif r < 0.5:
            ops.append(('unreg', x))
        elif r < 0.7:
            ops.append(('mod', x, rng.choice(EVENTS), rng.choice(DATAS)))
        elif r < 0.8:
            ops.append(('getkey', x))
        elif r < 0.85:
            ops.append(('mapget', x))
        elif r < 0.9:
            ops.append(('inmap', x))
        elif r < 0.97:
            ops.append(('map',))
        else:
            ops.append(('sclose',))
    ops.append(('map',))
    return ops


def case_unix(rng):
    ops = [('reset', 'U')]
    live, dead = [], []
    mode = rng.choice(['sel', 'sel', 'sel', 'select', 'poll', 'epoll'])
    npipes = rng.randint(1, 3)
    for i in range(npipes):
        ops.append(('pipe',))
        live += ['p%d.r' % i, 'p%d.w' % i]
    np = npipes
    nf = 0
    if rng.random() < 0.25:
        ops.append(('regfile',))
        live.append('f0')
        nf = 1
    if mode == 'sel':
        ops.append(('sel', rng.choice(['select', 'poll', 'epoll',
                                       'default'])))
    elif mode == 'poll':
        ops.append(('pnew',))
    elif mode == 'epoll':
        if rng.random() < 0.3:
            ops.append(('enew', rng.choice(['-1', '0', '1', '5', '-2']),
                        rng.choice(['0', '0', '524288', '1'])))
        else:
            ops.append(('enew',))
    for _ in range(rng.randint(4, 16)):
        r = rng.random()
        if r < 0.22:
            # fd traffic
            c = rng.random()
            pipes_live = [x for x in live if x.startswith('p')]
            if not pipes_live:
                continue
            x = rng.choice(pipes_live)
            if c < 0.35:
                w = x[:-1] + 'w'
                if w in live:
                    ops.append(('write', w, rng.choice(['1', '10', '100'])))
            elif c < 0.5:
                w = x[:-1] + 'w'
                if w in live:
                    ops.append(('fill', w))
            elif c < 0.7:
                rr = x[:-1] + 'r'
                if rr in live:
                    ops.append((rng.choice(['read', 'drain']), rr,
                                rng.choice(['1', '10', '5000'])))
            elif c < 0.9:
                ops.append(('close', x))
                live.remove(x)
                dead.append(x)
            else:
                ops.append(('pipe',))
                live += ['p%d.r' % np, 'p%d.w' % np]
                np += 1
            continue
        x = pick_fd(rng, live, dead)
        if mode == 'sel':
            if r < 0.4:
                ops.append(('reg', x, rng.choice(EVENTS),
                            rng.choice(DATAS)))
            elif r < 0.5:
                ops.append(('unreg', x))
            elif r < 0.6:
                ops.append(('mod', x, rng.choice(EVENTS),
                            rng.choice(DATAS)))
            elif r < 0.65:
                ops.append(('getkey', x))
            elif r < 0.68:
                ops.append(('map',))
            elif r < 0.97:
                ops.append(('sselect', rng.choice(['0', '0', '0.0005',
                                                   '-1'])))
            else:
                ops.append(('sclose',))
        elif mode == 'select':
            def lst():
                k = rng.randint(0, 3)
                return ','.join(pick_fd(rng, live, dead,
                                        rng.random() < 0.15)
                                for _ in range(k))
            t = rng.choice(['0'] * 6 + ['0.0005', '-1'])
            ops.append(('select', lst(), lst(), lst(), t))
        elif mode == 'poll':
            masks = ['1', '4', '5', '2', '3', '0', '7', '-1', '65536', '32']
            if r < 0.4:
                if rng.random() < 0.2:
                    ops.append(('preg', x))
                else:
                    ops.append(('preg', x, rng.choice(masks)))
            elif r < 0.55:
                ops.append(('pmod', x, rng.choice(masks)))
            elif r < 0.65:
                ops.append(('punreg', x))
            else:
                ops.append(('ppoll', rng.choice(['0', '0', '0.5', '0',
                                                 '1'])))
        else:
            masks = ['1', '4', '5', '3', '0', '2147483648', '1073741828',
                     '-1', '8', '16']
            if r < 0.4:
                if rng.random() < 0.2:
                    ops.append(('ereg', x))
                else:
                    ops.append(('ereg', x, rng.choice(masks)))
            elif r < 0.55:
                ops.append(('emod', x, rng.choice(masks)))
            elif r < 0.65:
                ops.append(('eunreg', x))
            elif r < 0.95:
                ops.append(('epoll', rng.choice(['0', '0', '0.0005', '0']),
                            rng.choice(['-1', '-1', '1', '2', '0', '-3'])))
            elif r < 0.98:
                ops.append(('eclosed',))
            else:
                ops.append(('eclose',))
    if mode == 'sel':
        ops.append(('map',))
    return ops


def main():
    rng = random.Random(SEED)
    import shutil
    shutil.rmtree(SCRATCH, ignore_errors=True)
    os.makedirs(SCRATCH)
    cases = []
    for _ in range(N_BOOK):
        ops = case_book(rng)
        s = Session()
        res = [s.run(op) for op in ops]
        s.cleanup()
        cases.append((ops, res))
    for _ in range(N_UNIX):
        ops = case_unix(rng)
        s = Session()
        res = [s.run(op) for op in ops]
        s.cleanup()
        cases.append((ops, res))
    shutil.rmtree(SCRATCH, ignore_errors=True)
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/selectors_goldens.py from CPython %s '
                'select/selectors. Do not edit.\n'
                '  Ops joined by #2, fields by #1; results likewise. }\n\n'
                % sys.version.split()[0])
        f.write('const\n  SlGoldenCount = %d;\n' % len(cases))
        f.write('  SlGoldenOps: array[0..%d] of string = (\n' %
                (len(cases) - 1))
        f.write(',\n'.join('    ' + lit('\x02'.join(
            '\x01'.join(op) for op in c[0])) for c in cases) + ');\n')
        f.write('  SlGoldenExpected: array[0..%d] of string = (\n' %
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
