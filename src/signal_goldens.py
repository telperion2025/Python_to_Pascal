"""Record CPython signal behaviour for the Signal unit.

Run with CPython 3.12 on Linux (the checked-in .inc was made with
3.12.13):

    python3.12 src/signal_goldens.py

Writes units/fpc/Signal/signal_goldens.inc. Each case is a script of
ops run in this process; the expected value of a case is the #2-joined
list of op results: a value or 'ERR <exception name> <message>',
followed by ' |' and the Python handlers that ran during the op
('h1:10 h2:12'), if any.

Handlers: h1 and h2 log their call; h3 logs and raises
RuntimeError('boom'); dih is signal.default_int_handler; DFL and IGN are
SIG_DFL and SIG_IGN. Handlers run when the C code calls
PyErr_CheckSignals: after raise_signal(), pthread_kill() and
pthread_sigmask(). The script is generated against the live process so
that no signal is ever delivered with a fatal default action, and so that
at most one handler can raise per op (a raising handler leaves the
remaining tripped signals for the next bytecode boundary, which would
make the op they are logged under depend on the interpreter).

Timers use whole tenths of seconds of 50 s or more and results print
with one decimal, so the few microseconds an op takes do not show.
Signal info prints 'me' for this process's pid and uid, and for an
si_band that is the pid/uid pair read through the union. The wakeup fd
is the write end of a non-blocking pipe ('nb'), of a blocking pipe
('blk'), or an unused number ('99'); 'readwake' reads the bytes the C
handler wrote. The FPC runtime owns SIGSEGV, SIGBUS, SIGFPE and SIGILL
(it turns them into exceptions), so those are left out of the scripts.
Every case ends by draining pending signals, restoring the handlers and
the mask, and cancelling timers (not recorded).
"""

import os
import random
import signal
import sys
import threading

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'Signal', 'signal_goldens.inc')

SEED = 20261228
N_CASES = 700

SIGS = [1, 2, 10, 12, 14, 15, 17, 23, 28, 34, 35, 40, 64]
ODD = [0, 9, 19, 32, 33, 65, -1]
# default action is not fatal
HARMLESS_DFL = {17, 23, 28}

LOG = []


def h1(signum, frame):
    LOG.append('h1:%d' % signum)


def h2(signum, frame):
    LOG.append('h2:%d' % signum)


def h3(signum, frame):
    LOG.append('h3:%d' % signum)
    raise RuntimeError('boom')


HANDLERS = {'DFL': signal.SIG_DFL, 'IGN': signal.SIG_IGN, 'h1': h1,
            'h2': h2, 'h3': h3, 'dih': signal.default_int_handler,
            'bad': 5}


def hname(h):
    if h is None:
        return 'None'
    if h is signal.SIG_DFL:
        return 'DFL'
    if h is signal.SIG_IGN:
        return 'IGN'
    if h is signal.default_int_handler:
        return 'dih'
    return h.__name__


def raises(h):
    return h is h3 or h is signal.default_int_handler


def safe(n):
    h = signal.getsignal(n)
    if callable(h) or h is signal.SIG_IGN:
        return True
    return n in HARMLESS_DFL


class Session:
    def __init__(self):
        self.me = os.getpid()
        self.uid = os.getuid()
        r, w = os.pipe()
        os.set_blocking(r, False)
        os.set_blocking(w, False)
        self.nb = (r, w)
        self.blk = os.pipe()

    def fdname(self, fd):
        if fd == self.nb[1]:
            return 'nb'
        if fd == self.blk[1]:
            return 'blk'
        return str(fd)

    def fd(self, tok):
        return {'nb': self.nb[1], 'blk': self.blk[1]}.get(tok) or int(tok)

    def info(self, si):
        if si is None:
            return 'None'
        def m(v):
            return 'me' if v == self.me else str(v)
        return '%d %d %d %s %s %d %s' % (
            si.si_signo, si.si_code, si.si_errno, m(si.si_pid),
            'me' if si.si_uid == self.uid else str(si.si_uid),
            si.si_status,
            'me' if si.si_band == self.me | (self.uid << 32)
            else str(si.si_band))

    def run(self, a):
        del LOG[:]
        try:
            r = self.run1(a)
        except BaseException as e:
            msg = str(e)
            if msg.startswith('the fd '):
                n = msg.split()[2]
                msg = msg.replace(' %s ' % n, ' %s ' % self.fdname(int(n)),
                                  1)
            r = 'ERR %s %s' % (type(e).__name__, msg)
        if LOG:
            r += ' |' + ' '.join(LOG)
        return r

    def run1(self, a):
        k = a[0]
        if k == 'reset':
            return 'ok'
        if k == 'sig':
            return hname(signal.signal(int(a[1]), HANDLERS[a[2]]))
        if k == 'get':
            return hname(signal.getsignal(int(a[1])))
        if k == 'raise':
            signal.raise_signal(int(a[1]))
            return 'ok'
        if k == 'pkill':
            signal.pthread_kill(threading.get_ident(), int(a[1]))
            return 'ok'
        if k == 'mask':
            old = signal.pthread_sigmask(int(a[1]), ints(a[2]))
            return lst(old)
        if k == 'pending':
            return lst(signal.sigpending())
        if k == 'wait':
            return str(int(signal.sigwait(ints(a[1]))))
        if k == 'winfo':
            return self.info(signal.sigwaitinfo(ints(a[1])))
        if k == 'twait':
            return self.info(signal.sigtimedwait(ints(a[1]), float(a[2])))
        if k == 'strsig':
            return repr(signal.strsignal(int(a[1])))
        if k == 'valid':
            return lst(signal.valid_signals())
        if k == 'enum':
            return repr(signal.Signals(int(a[1])))
        if k == 'alarm':
            return str(signal.alarm(int(a[1])))
        if k == 'setit':
            d, i = signal.setitimer(int(a[1]), float(a[2]), float(a[3]))
            return '%.1f %.1f' % (d, i)
        if k == 'getit':
            d, i = signal.getitimer(int(a[1]))
            return '%.1f %.1f' % (d, i)
        if k == 'sigint':
            signal.siginterrupt(int(a[1]), a[2] == '1')
            return 'ok'
        if k == 'wake':
            return self.fdname(signal.set_wakeup_fd(self.fd(a[1])))
        if k == 'readwake':
            try:
                b = os.read(self.nb[0], 100)
            except BlockingIOError:
                return 'empty'
            return ' '.join(str(x) for x in b)
        raise SystemExit('unknown op ' + k)

    def cleanup(self):
        signal.setitimer(signal.ITIMER_REAL, 0)
        signal.setitimer(signal.ITIMER_VIRTUAL, 0)
        signal.setitimer(signal.ITIMER_PROF, 0)
        signal.alarm(0)
        signal.set_wakeup_fd(-1)
        while True:
            p = signal.sigpending()
            if not p:
                break
            signal.sigtimedwait(p, 0)
        for n in SIGS:
            signal.signal(n, signal.default_int_handler if n == 2
                          else signal.SIG_DFL)
        signal.pthread_sigmask(signal.SIG_SETMASK, [])
        for fd in self.nb + self.blk:
            os.close(fd)


def ints(s):
    return [int(x) for x in s.split(',') if x]


def lst(s):
    return ' '.join(str(int(x)) for x in sorted(s))


def gen_case(rng):
    s = Session()
    ops, res = [], []

    def do(op):
        ops.append(op)
        res.append(s.run(op))

    do(('reset',))
    for _ in range(rng.randint(1, 4)):
        do(('sig', str(rng.choice(SIGS)),
            rng.choice(['h1', 'h1', 'h2', 'h2', 'h3', 'IGN'])))
    for _ in range(rng.randint(4, 18)):
        r = rng.random()
        n = rng.choice(SIGS)
        if r < 0.2:
            h = rng.choice(['h1', 'h1', 'h2', 'h3', 'DFL', 'IGN', 'dih',
                            'bad'])
            if rng.random() < 0.08:
                n = rng.choice(ODD)
            do(('sig', str(n), h))
        elif r < 0.27:
            if rng.random() < 0.15:
                n = rng.choice(ODD)
            do(('get', str(n)))
        elif r < 0.45:
            kind = 'raise' if rng.random() < 0.7 else 'pkill'
            if rng.random() < 0.07:
                n = rng.choice([0, 65, -1, 32])
                if kind == 'raise' and n == 0:
                    n = 65
                do((kind, str(n)))
                continue
            blocked = n in signal.pthread_sigmask(signal.SIG_BLOCK, [])
            if blocked or safe(n):
                do((kind, str(n)))
        elif r < 0.62:
            how = rng.choice([0, 0, 1, 1, 2])
            k = rng.randint(0, 3)
            sigs = [rng.choice(SIGS) for _ in range(k)]
            if rng.random() < 0.05:
                sigs.append(rng.choice([0, 65]))
            if rng.random() < 0.03:
                how = 7
            cur = signal.pthread_sigmask(signal.SIG_BLOCK, [])
            if how == 0 or how == 7:
                new = set(cur)
                if how == 0:
                    new |= set(x for x in sigs if 1 <= x < 65)
            elif how == 1:
                new = set(cur) - set(sigs)
            else:
                new = set(x for x in sigs if 1 <= x < 65)
            freed = (set(signal.sigpending()) & set(cur)) - new
            if any(not safe(x) for x in freed):
                continue
            if sum(1 for x in freed
                   if signal.getsignal(x) not in (signal.SIG_IGN,
                                                  signal.SIG_DFL)) > 1 \
                    and any(raises(signal.getsignal(x)) for x in freed):
                continue
            do(('mask', str(how), ','.join(str(x) for x in sigs)))
        elif r < 0.67:
            do(('pending',))
        elif r < 0.74:
            pend = set(signal.sigpending())
            sigs = [rng.choice(SIGS) for _ in range(rng.randint(1, 3))]
            if rng.random() < 0.05:
                sigs.append(rng.choice([0, 65]))
            kind = rng.choice(['wait', 'winfo', 'twait', 'twait'])
            ok = bool(pend & set(sigs)) and all(1 <= x < 65 for x in sigs)
            if kind == 'twait':
                do(('twait', ','.join(map(str, sigs)),
                    rng.choice(['0', '0', '0.001', '-1'])))
            elif ok or not all(1 <= x < 65 for x in sigs):
                do((kind, ','.join(map(str, sigs))))
        elif r < 0.78:
            do(('strsig', str(rng.choice(SIGS + ODD + [16, 31, 33, 63]))))
        elif r < 0.8:
            do(('enum', str(rng.choice(SIGS + ODD))))
        elif r < 0.81:
            do(('valid',))
        elif r < 0.85:
            do(('alarm', rng.choice(['0', '100', '50', '0'])))
        elif r < 0.9:
            w = rng.choice(['0', '0', '1', '2', '5', '-1'])
            if rng.random() < 0.6:
                do(('setit', w, rng.choice(['0', '100.5', '50', '75.3']),
                    rng.choice(['0', '0', '2.5', '-1'])))
            else:
                do(('getit', w))
        elif r < 0.92:
            do(('sigint', str(rng.choice(SIGS + [0, 65])),
                rng.choice(['0', '1'])))
        elif r < 0.96:
            do(('wake', rng.choice(['nb', 'nb', '-1', 'blk', '99'])))
        else:
            do(('readwake',))
    s.cleanup()
    return ops, res


def main():
    rng = random.Random(SEED)
    signal.signal(signal.SIGALRM, signal.SIG_DFL)
    cases = [gen_case(rng) for _ in range(N_CASES)]
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/signal_goldens.py from CPython %s '
                'signal. Do not edit.\n'
                '  Ops joined by #2, fields by #1; results likewise. }\n\n'
                % sys.version.split()[0])
        f.write('const\n  SgGoldenCount = %d;\n' % len(cases))
        f.write('  SgGoldenOps: array[0..%d] of string = (\n' %
                (len(cases) - 1))
        f.write(',\n'.join('    ' + lit('\x02'.join(
            '\x01'.join(op) for op in c[0])) for c in cases) + ');\n')
        f.write('  SgGoldenExpected: array[0..%d] of string = (\n' %
                (len(cases) - 1))
        f.write(',\n'.join('    ' + lit('\x02'.join(c[1]))
                           for c in cases) + ');\n')
    nerr = sum('ERR' in r for c in cases for r in c[1])
    nh = sum('|' in r for c in cases for r in c[1])
    print(len(cases), 'cases', nerr, 'error results', nh,
          'results with handler calls')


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
