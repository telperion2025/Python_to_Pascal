"""Generate CPython 3.12 goldens for the Threading unit.

Writes units/fpc/Threading/threading_goldens.inc. Run with the CPython
3.12.13 interpreter:

    python3.12 -I src/threading_goldens.py

Each case is a scripted session (see Session.op). Random sessions are
built while they run: every operation is chosen from the live state of
the objects, so the main thread never blocks without a timeout, and
recorded with its result. They cover Lock, RLock, Condition,
Semaphore, BoundedSemaphore, Event, Barrier and local in the main
thread, with their argument checks and errors, and threads (names,
daemon flags, start/join/is_alive errors, targets that raise into
excepthook, a recording or failing excepthook, Timer) that run a body
of operations and are joined before the main thread goes on. Fixed
sessions add handshake-synchronized scenarios between threads (lock
handover, Condition notify, Semaphore and Barrier with several
parties, timeouts against a holder). Results: one line per operation,
each thread's own log, the excepthook records and stderr. Thread idents
are written <id:KEY>, object addresses 0xADDR, and tracebacks are
reduced to the exception line.
"""

import io
import json
import random
import re
import sys
import threading
import time

sys.dont_write_bytecode = True
assert sys.version_info[:2] == (3, 12), sys.version

import os  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..",
                   "units", "fpc", "Threading", "threading_goldens.inc")
rnd = random.Random(20261222)

FLOATS = {'nan': float('nan'), 'inf': float('inf')}

EXC = {'ValueError': ValueError, 'RuntimeError': RuntimeError,
       'SystemExit': SystemExit, 'ZeroDivisionError': ZeroDivisionError}


def err(e):
    return 'E:%s:%s' % (type(e).__name__, e)


def norm_tb(text):
    out = []
    for ln in text.split('\n'):
        if ln.startswith('Traceback (most recent call last):'):
            continue
        if ln.startswith('  '):
            continue
        out.append(ln)
    return '\n'.join(out)


class Session:
    def __init__(self, live):
        self.live = live          # choose ops from the live state
        self.ops = []
        self.out = []
        self.objs = {}
        self.kinds = {}
        self.threads = []         # keys in creation order
        self.tlogs = {}
        self.hooklog = []
        self.idents = {}          # ident -> key of running threads

    # ---- normalisation

    def norm(self, s, me=None):
        s = re.sub(r'0x[0-9a-f]+', '0xADDR', s)
        if me is not None and me.ident is not None:
            s = re.sub(r'(?<![0-9])%d(?![0-9])' % me.ident, '<id:self>', s)
        idmap = {threading.main_thread().ident: 'main'}
        for k in self.threads:
            t = self.objs[k]
            if t.ident is not None and t.is_alive():
                idmap[t.ident] = k
        for ident, k in idmap.items():
            s = re.sub(r'(?<![0-9])%d(?![0-9])' % ident, '<id:%s>' % k, s)
        return s

    # ---- operations

    def run(self, op, log):
        try:
            r = self.do(op, log)
        except BaseException as e:
            if isinstance(e, SystemExit):
                raise
            r = err(e)
        if r is not None:
            log.append(r)

    def to(self, v):
        return None if v is None else v

    def do(self, op, log):
        k = op[0]
        O = self.objs
        if k == 'new':
            kind, name = op[1], op[2]
            a = op[3:]
            if kind == 'lock':
                o = threading.Lock()
            elif kind == 'rlock':
                o = threading.RLock()
            elif kind == 'cond':
                o = threading.Condition(O[a[0]] if a[0] else None)
            elif kind == 'sem':
                o = threading.Semaphore(a[0])
            elif kind == 'bsem':
                o = threading.BoundedSemaphore(a[0])
            elif kind == 'event':
                o = threading.Event()
            elif kind == 'barrier':
                act = None
                if a[1] == 'log':
                    def act():
                        log.append('action')
                elif a[1] == 'fail':
                    def act():
                        raise ValueError('action failed')
                o = threading.Barrier(a[0], act, a[2])
            elif kind == 'local':
                o = threading.local()
            O[name] = o
            self.kinds[name] = kind
            return None
        if k == 'call':
            name, meth = op[1], op[2]
            a = op[3:]
            o = O[name]
            if meth == 'repr':
                return 'R:' + self.norm(repr(o))
            if meth == 'wait_for':
                ev = O[a[0]]
                return 'V:%r' % o.wait_for(ev.is_set, a[1])
            if meth == 'get':
                return 'V:%r' % getattr(o, a[0])
            if meth == 'set_attr':
                setattr(o, a[0], a[1])
                return None
            if meth == 'del':
                delattr(o, a[0])
                return None
            if meth == 'has':
                return 'V:%r' % hasattr(o, a[0])
            if meth in ('parties', 'n_waiting', 'broken'):
                return 'V:%r' % getattr(o, meth)
            a = [FLOATS.get(x, x) if isinstance(x, str) else x for x in a]
            r = getattr(o, meth)(*a)
            return None if r is None else 'V:%r' % (r,)
        if k == 'thread':
            key, body, opts = op[1], op[2], op[3]
            self.make_thread(key, body, opts)
            return None
        if k == 'timer':
            key, interval, body = op[1], op[2], op[3]
            self.tlogs[key] = []
            tl = self.tlogs[key]
            t = threading.Timer(interval, lambda: self.body(body, tl))
            O[key] = t
            self.kinds[key] = 'thread'
            self.threads.append(key)
            return None
        if k == 'start':
            O[op[1]].start()
            return None
        if k == 'join':
            O[op[1]].join(op[2])
            return None
        if k == 'alive':
            return 'V:%r' % O[op[1]].is_alive()
        if k == 'tinfo':
            t = O[op[1]]
            return 'T:%s:%r:%r:%r:%s' % (t.name, t.daemon, t.ident is None,
                                         t.native_id is None,
                                         self.norm(repr(t), t))
        if k == 'setname':
            O[op[1]].name = op[2]
            return None
        if k == 'setdaemon':
            O[op[1]].daemon = op[2]
            return None
        if k == 'cancel':
            O[op[1]].cancel()
            return None
        if k == 'current':
            return 'V:' + threading.current_thread().name
        if k == 'count':
            return 'V:%d' % threading.active_count()
        if k == 'enum':
            return 'V:' + ','.join(sorted(t.name for t in
                                          threading.enumerate()))
        if k == 'main':
            t = threading.main_thread()
            return 'V:%s:%s' % (t.name, self.norm(repr(t), t))
        if k == 'ident':
            c = threading.current_thread()
            return 'V:%r:%r' % (threading.get_ident() == c.ident,
                                threading.get_native_id() == c.native_id)
        if k == 'stack':
            if op[1] is None:
                return 'V:%d' % threading.stack_size()
            return 'V:%d' % threading.stack_size(op[1])
        if k == 'hook':
            self.set_hook(op[1])
            return None
        if k == 'raise':
            raise EXC[op[1]](*([op[2]] if op[2] is not None else []))
        if k == 'sig':
            O[op[1]].set()
            return None
        if k == 'waitev':
            O[op[1]].wait()
            return None
        if k == 'waitn':
            # until the barrier holds n waiters (orders the arrivals)
            while O[op[1]].n_waiting < op[2]:
                time.sleep(0.001)
            return None
        if k == 'joinmain':
            threading.main_thread().join()
            return None
        if k == 'joincur':
            threading.current_thread().join()
            return None
        raise AssertionError(op)

    def set_hook(self, kind):
        if kind == 'default':
            threading.excepthook = threading.__excepthook__
        elif kind == 'none':
            threading.excepthook = None
        elif kind == 'record':
            def hook(args):
                self.hooklog.append('H:%s:%s:%s' % (
                    args.exc_type.__name__, args.exc_value,
                    args.thread.name if args.thread else None))
            threading.excepthook = hook
        elif kind == 'raise':
            def hook(args):
                raise ValueError('hook failed')
            threading.excepthook = hook

    def body(self, body, tl):
        for op in body:
            self.run(op, tl)

    def make_thread(self, key, body, opts):
        self.tlogs[key] = []
        tl = self.tlogs[key]

        def target():
            for op in body:
                if op[0] == 'raise':
                    self.do(op, tl)
                else:
                    self.run(op, tl)
        tname = opts.get('target')
        if tname:
            target.__name__ = tname
        kw = {}
        if opts.get('name') is not None:
            kw['name'] = opts['name']
        if opts.get('daemon') is not None:
            kw['daemon'] = opts['daemon']
        if tname:
            t = threading.Thread(target=target, **kw)
        else:
            t = _Named(target, **kw)
        self.objs[key] = t
        self.kinds[key] = 'thread'
        self.threads.append(key)

    def main(self, op):
        self.ops.append(op)
        self.run(op, self.out)

    def result(self, stderr):
        lines = list(self.out)
        for k in self.threads:
            lines.append('T:%s:%s' % (k, '|'.join(self.tlogs[k])))
        lines += self.hooklog
        lines.append('stderr=%r' % norm_tb(stderr))
        return '\n'.join(lines)


class _NoName:
    """A callable without __name__ (no name suffix)."""

    def __init__(self, fn):
        self.fn = fn

    def __call__(self):
        self.fn()


def _Named(target, **kw):
    return threading.Thread(target=_NoName(target), **kw)


# ------------------------------------------------------------ playing

def play(build, live=True):
    s = Session(live)
    saved_hook = threading.excepthook
    stderr = io.StringIO()
    sys.stderr = stderr
    try:
        build(s)
        for k in s.threads:
            t = s.objs[k]
            if t.is_alive():
                t.join()
    finally:
        sys.stderr = sys.__stderr__
        threading.excepthook = saved_hook
        threading.stack_size(0)
    return s.ops, s.result(stderr.getvalue())


def replay(ops):
    def build(s):
        for op in ops:
            s.main(op)
    return play(build)


# ------------------------------------------------------------ random

TIMEOUTS = [0, 0.001, 0.002]


def rand_timeout_arg():
    return rnd.choice([-1, 0, 0.001, -2, -0.5, 'nan', 9223372036.0, 1e10,
                       'inf'])


def rand_primitive_ops(s, names, n):
    for _ in range(n):
        name = rnd.choice(names)
        o = s.objs[name]
        kind = s.kinds[name]
        if kind == 'lock':
            r = rnd.random()
            if r < 0.4:
                if o.locked():
                    s.main(['call', name, 'acquire', True,
                            rnd.choice(TIMEOUTS)])
                else:
                    s.main(['call', name, 'acquire'])
            elif r < 0.5:
                s.main(['call', name, 'acquire', False])
            elif r < 0.6:
                t = rand_timeout_arg()
                if t in (-1, 9223372036.0) and o.locked():
                    t = 0.001
                s.main(['call', name, 'acquire', rnd.choice([True, False]), t])
            elif r < 0.85:
                s.main(['call', name, 'release'])
            elif r < 0.93:
                s.main(['call', name, 'locked'])
            else:
                s.main(['call', name, 'repr'])
        elif kind == 'rlock':
            r = rnd.random()
            if r < 0.4:
                s.main(['call', name, 'acquire'])
            elif r < 0.5:
                t = rand_timeout_arg()
                s.main(['call', name, 'acquire', rnd.choice([True, False]), t])
            elif r < 0.8:
                s.main(['call', name, 'release'])
            elif r < 0.9:
                s.main(['call', name, rnd.choice(['_is_owned',
                                                  '_recursion_count'])])
            else:
                s.main(['call', name, 'repr'])
        elif kind == 'cond':
            r = rnd.random()
            lk = o._lock
            if r < 0.3:
                if isinstance(lk, type(threading.Lock())) and lk.locked():
                    s.main(['call', name, 'acquire', False])
                else:
                    s.main(['call', name, 'acquire'])
            elif r < 0.5:
                s.main(['call', name, 'release'])
            elif r < 0.65:
                s.main(['call', name, 'wait', rnd.choice([0, 0.001, -1])])
            elif r < 0.75:
                ev = [n for n in names if s.kinds[n] == 'event']
                if ev:
                    s.main(['call', name, 'wait_for', rnd.choice(ev),
                            rnd.choice([0, 0.002])])
            elif r < 0.85:
                s.main(['call', name, 'notify', rnd.choice([1, 2, 0, -1])])
            elif r < 0.9:
                s.main(['call', name, 'notify_all'])
            else:
                s.main(['call', name, 'repr'])
        elif kind in ('sem', 'bsem'):
            r = rnd.random()
            if r < 0.4:
                if o._value == 0:
                    if rnd.random() < 0.5:
                        s.main(['call', name, 'acquire', False])
                    else:
                        s.main(['call', name, 'acquire', True,
                                rnd.choice(TIMEOUTS)])
                else:
                    s.main(['call', name, 'acquire'])
            elif r < 0.5:
                s.main(['call', name, 'acquire', False, 0.5])
            elif r < 0.85:
                s.main(['call', name, 'release', rnd.choice([1, 1, 2, 0])])
            else:
                s.main(['call', name, 'repr'])
        elif kind == 'event':
            r = rnd.random()
            if r < 0.3:
                s.main(['call', name, 'set'])
            elif r < 0.5:
                s.main(['call', name, 'clear'])
            elif r < 0.65:
                s.main(['call', name, 'is_set'])
            elif r < 0.85:
                if o.is_set():
                    s.main(['call', name, 'wait'])
                else:
                    s.main(['call', name, 'wait', rnd.choice(TIMEOUTS)])
            else:
                s.main(['call', name, 'repr'])
        elif kind == 'barrier':
            r = rnd.random()
            if r < 0.35:
                if o.parties == 1 and not o.broken:
                    s.main(['call', name, 'wait'])
                else:
                    s.main(['call', name, 'wait', rnd.choice([0, 0.001])])
            elif r < 0.5:
                s.main(['call', name, 'reset'])
            elif r < 0.6:
                s.main(['call', name, 'abort'])
            elif r < 0.85:
                s.main(['call', name, rnd.choice(['parties', 'n_waiting',
                                                  'broken'])])
            else:
                s.main(['call', name, 'repr'])
        elif kind == 'local':
            attr = rnd.choice(['x', 'y'])
            r = rnd.random()
            if r < 0.35:
                s.main(['call', name, 'set_attr', attr,
                        rnd.choice([1, 'v', [1, 2], None, 2.5])])
            elif r < 0.65:
                s.main(['call', name, 'get', attr])
            elif r < 0.8:
                s.main(['call', name, 'del', attr])
            else:
                s.main(['call', name, 'has', attr])


def rand_objects(s, idx):
    names = []
    for i in range(rnd.randint(1, 4)):
        kind = rnd.choice(['lock', 'rlock', 'cond', 'sem', 'bsem', 'event',
                           'barrier', 'local'])
        name = '%s%d' % (kind, i)
        if kind == 'cond':
            locks = [n for n in names if s.kinds[n] in ('lock', 'rlock')]
            s.main(['new', 'cond', name, rnd.choice(locks + [None])])
        elif kind in ('sem', 'bsem'):
            s.main(['new', kind, name, rnd.choice([0, 1, 2, 3, -1])])
        elif kind == 'barrier':
            s.main(['new', 'barrier', name, rnd.choice([1, 1, 2, 3, 0]),
                    rnd.choice([None, 'log', 'fail']),
                    rnd.choice([None, None, 0.001])])
        else:
            s.main(['new', kind, name])
        if name in s.objs:
            names.append(name)
    if not any(s.kinds[n] == 'event' for n in names):
        s.main(['new', 'event', 'ev'])
        names.append('ev')
    return names


def rand_body(s, prefix):
    """Operations a thread runs on objects of its own and on the shared
    local objects."""
    body = []
    kind = rnd.choice(['lock', 'rlock', 'sem', 'event', 'none'])
    if kind != 'none':
        nm = prefix + kind
        args = [1] if kind == 'sem' else []
        body.append(['new', kind, nm] + args)
        if kind in ('lock', 'rlock', 'sem'):
            body.append(['call', nm, 'acquire'])
            if rnd.random() < 0.5:
                body.append(['call', nm, 'repr'])
            body.append(['call', nm, 'release'])
            if rnd.random() < 0.5:
                body.append(['call', nm, 'release'])
        else:
            body.append(['call', nm, 'set'])
            body.append(['call', nm, 'wait'])
    locs = [n for n in s.objs if s.kinds.get(n) == 'local']
    for n in locs:
        if rnd.random() < 0.7:
            body.append(['call', n, 'has', 'x'])
            body.append(['call', n, 'set_attr', 'x', 'thread'])
            body.append(['call', n, 'get', 'x'])
    for _ in range(rnd.randint(0, 2)):
        body.append(rnd.choice([['current'], ['ident'], ['count'],
                                ['joincur']]))
    if rnd.random() < 0.4:
        body.append(['raise', rnd.choice(list(EXC)),
                     rnd.choice(['boom', '', None])])
    return body


def rand_thread_ops(s, n):
    for i in range(n):
        key = 't%d' % i
        opts = {}
        if rnd.random() < 0.3:
            opts['name'] = rnd.choice(['worker', 'w-%d' % i, 'Thread-x'])
        if rnd.random() < 0.3:
            opts['daemon'] = rnd.choice([True, False])
        if rnd.random() < 0.7:
            opts['target'] = rnd.choice(['work', 'job'])
        s.main(['thread', key, rand_body(s, key + '_'), opts])
        if key not in s.objs:
            continue
        if rnd.random() < 0.3:
            s.main(['tinfo', key])
        if rnd.random() < 0.15:
            s.main(['join', key, None])
        if rnd.random() < 0.15:
            s.main(['alive', key])
        if rnd.random() < 0.2:
            s.main(['setname', key, 'renamed%d' % i])
        if rnd.random() < 0.2:
            s.main(['setdaemon', key, rnd.choice([True, False])])
        s.main(['start', key])
        s.main(['join', key, rnd.choice([None, 5.0])])
        if rnd.random() < 0.3:
            s.main(['start', key])
        if rnd.random() < 0.3:
            s.main(['setdaemon', key, True])
        s.main(['alive', key])
        if rnd.random() < 0.5:
            s.main(['tinfo', key])


def rand_session():
    def build(s):
        if rnd.random() < 0.3:
            s.main(['hook', rnd.choice(['record', 'raise', 'none',
                                        'default'])])
        names = rand_objects(s, 0)
        rand_primitive_ops(s, names, rnd.randint(4, 14))
        if rnd.random() < 0.5:
            rand_thread_ops(s, rnd.randint(1, 3))
            if rnd.random() < 0.4:
                rand_primitive_ops(s, names, rnd.randint(1, 5))
        if rnd.random() < 0.2:
            s.main(rnd.choice([['count'], ['enum'], ['main'], ['current'],
                               ['ident'], ['joinmain'], ['joincur']]))
        if rnd.random() < 0.1:
            s.main(['stack', rnd.choice([None, 0, 100, 32767, 32768, -5,
                                         65536])])
    return play(build)


# ------------------------------------------------------------ fixed

FIXED = [
    # lock handover: a thread holds a lock until told to release it
    [['new', 'lock', 'L'], ['new', 'event', 'ready'], ['new', 'event', 'go'],
     ['thread', 'h', [['call', 'L', 'acquire'], ['sig', 'ready'],
                      ['waitev', 'go'], ['call', 'L', 'release'],
                      ['call', 'L', 'release']], {'target': 'holder'}],
     ['start', 'h'], ['waitev', 'ready'], ['call', 'L', 'locked'],
     ['call', 'L', 'acquire', False], ['call', 'L', 'acquire', True, 0.01],
     ['call', 'L', 'repr'], ['alive', 'h'], ['join', 'h', 0.01],
     ['alive', 'h'], ['count'], ['enum'], ['sig', 'go'], ['join', 'h', None],
     ['alive', 'h'], ['call', 'L', 'acquire'], ['call', 'L', 'release'],
     ['tinfo', 'h']],
    # a Lock may be released by another thread; an RLock may not
    [['new', 'lock', 'L'], ['new', 'rlock', 'R'], ['call', 'L', 'acquire'],
     ['call', 'R', 'acquire'], ['call', 'R', 'acquire'],
     ['thread', 'x', [['call', 'L', 'release'], ['call', 'R', 'release'],
                      ['call', 'R', '_is_owned'],
                      ['call', 'R', 'acquire', False],
                      ['call', 'R', 'acquire', True, 0.005]], {}],
     ['start', 'x'], ['join', 'x', None], ['call', 'L', 'locked'],
     ['call', 'R', 'repr'], ['call', 'R', 'release'], ['call', 'R', 'repr'],
     ['call', 'R', 'release'], ['call', 'R', 'repr'],
     ['call', 'R', 'release']],
    # Condition: one waiter, notified
    [['new', 'cond', 'C', None], ['new', 'event', 'ready'],
     ['thread', 'w', [['call', 'C', 'acquire'], ['sig', 'ready'],
                      ['call', 'C', 'wait'], ['call', 'C', 'repr'],
                      ['call', 'C', 'release']], {'target': 'waiter'}],
     ['start', 'w'], ['waitev', 'ready'], ['call', 'C', 'acquire'],
     ['call', 'C', 'repr'], ['call', 'C', 'notify'], ['call', 'C', 'repr'],
     ['call', 'C', 'release'], ['join', 'w', None]],
    # Condition over a Lock, notify_all to two waiters, wait timeout
    [['new', 'lock', 'L'], ['new', 'cond', 'C', 'L'],
     ['new', 'sem', 'arrived', 0],
     ['thread', 'a', [['call', 'C', 'acquire'], ['call', 'arrived', 'release'],
                      ['call', 'C', 'wait', 5.0], ['call', 'C', 'release']],
      {'name': 'A'}],
     ['thread', 'b', [['call', 'C', 'acquire'], ['call', 'arrived', 'release'],
                      ['call', 'C', 'wait', 5.0], ['call', 'C', 'release']],
      {'name': 'B'}],
     ['start', 'a'], ['start', 'b'], ['call', 'arrived', 'acquire'],
     ['call', 'arrived', 'acquire'], ['call', 'C', 'acquire'],
     ['call', 'C', 'repr'], ['call', 'C', 'notify_all'],
     ['call', 'C', 'repr'], ['call', 'C', 'release'], ['join', 'a', None],
     ['join', 'b', None], ['call', 'C', 'acquire'],
     ['call', 'C', 'wait', 0.01], ['call', 'C', 'release']],
    # wait_for with a predicate made true by another thread
    [['new', 'cond', 'C', None], ['new', 'event', 'flag'],
     ['new', 'event', 'ready'],
     ['thread', 'w', [['call', 'C', 'acquire'], ['sig', 'ready'],
                      ['call', 'C', 'wait_for', 'flag', None],
                      ['call', 'C', 'release']], {}],
     ['start', 'w'], ['waitev', 'ready'], ['call', 'C', 'acquire'],
     ['call', 'C', 'notify'], ['call', 'C', 'release'],
     ['call', 'C', 'acquire'], ['sig', 'flag'], ['call', 'C', 'notify'],
     ['call', 'C', 'release'], ['join', 'w', None],
     ['call', 'C', 'acquire'], ['call', 'C', 'wait_for', 'flag', 0.01],
     ['call', 'C', 'release']],
    # Semaphore handing permits to a blocked thread
    [['new', 'bsem', 'S', 1], ['call', 'S', 'acquire'],
     ['new', 'event', 'ready'],
     ['thread', 'w', [['sig', 'ready'], ['call', 'S', 'acquire'],
                      ['call', 'S', 'repr'], ['call', 'S', 'release']], {}],
     ['start', 'w'], ['waitev', 'ready'], ['call', 'S', 'acquire', True, 0.01],
     ['call', 'S', 'release'], ['join', 'w', None], ['call', 'S', 'repr'],
     ['call', 'S', 'release']],
    # Barrier of three parties with an action; then broken by a timeout
    [['new', 'barrier', 'B', 3, None, None], ['new', 'sem', 'out', 0],
     ['thread', 'p1', [['call', 'B', 'wait'], ['call', 'out', 'release']], {}],
     ['thread', 'p2', [['call', 'B', 'wait'], ['call', 'out', 'release']], {}],
     ['start', 'p1'], ['waitn', 'B', 1], ['start', 'p2'], ['waitn', 'B', 2],
     ['call', 'B', 'wait'],
     ['call', 'out', 'acquire'], ['call', 'out', 'acquire'],
     ['join', 'p1', None], ['join', 'p2', None], ['call', 'B', 'repr'],
     ['call', 'B', 'n_waiting'], ['new', 'event', 'ready'],
     ['thread', 'p3', [['sig', 'ready'], ['call', 'B', 'wait'],
                       ['call', 'B', 'broken']], {}],
     ['start', 'p3'], ['waitev', 'ready'], ['call', 'B', 'wait', 0.05],
     ['join', 'p3', None], ['call', 'B', 'repr'], ['call', 'B', 'reset'],
     ['call', 'B', 'repr']],
    # Barrier: abort wakes a waiter
    [['new', 'barrier', 'B', 2, None, None], ['new', 'event', 'ready'],
     ['thread', 'w', [['sig', 'ready'], ['call', 'B', 'wait'],
                      ['call', 'B', 'broken']], {}],
     ['start', 'w'], ['waitev', 'ready'], ['call', 'B', 'abort'],
     ['join', 'w', None], ['call', 'B', 'wait'], ['call', 'B', 'reset'],
     ['call', 'B', 'broken']],
    # Event set by another thread
    [['new', 'event', 'E'], ['new', 'event', 'go'],
     ['thread', 's', [['waitev', 'go'], ['call', 'E', 'set']], {}],
     ['start', 's'], ['call', 'E', 'wait', 0.01], ['sig', 'go'],
     ['call', 'E', 'wait', 5.0], ['join', 's', None], ['call', 'E', 'repr']],
    # Timer runs; a cancelled Timer does not
    [['timer', 'tm', 0.01, [['current']]], ['start', 'tm'],
     ['join', 'tm', None], ['tinfo', 'tm'],
     ['timer', 'tc', 10, [['current']]], ['start', 'tc'], ['cancel', 'tc'],
     ['join', 'tc', None], ['alive', 'tc']],
    # thread errors
    [['thread', 't', [['current']], {'target': 'work'}],
     ['join', 't', None], ['alive', 't'], ['tinfo', 't'], ['start', 't'],
     ['start', 't'], ['join', 't', None], ['setdaemon', 't', True],
     ['setname', 't', 'new name'], ['tinfo', 't'], ['joinmain'],
     ['joincur'], ['main'], ['current'], ['ident'],
     ['stack', None], ['stack', 100], ['stack', -1], ['stack', 32768],
     ['stack', 0]],
    # daemon inheritance from a daemon thread
    [['thread', 'd', [['thread', 'inner', [['current']], {}],
                      ['tinfo', 'inner'], ['start', 'inner'],
                      ['join', 'inner', None]],
      {'daemon': True, 'target': 'outer'}],
     ['start', 'd'], ['join', 'd', None]],
    # excepthook variants
    [['hook', 'record'],
     ['thread', 'a', [['raise', 'ValueError', 'bad']], {'name': 'A'}],
     ['start', 'a'], ['join', 'a', None], ['hook', 'raise'],
     ['thread', 'b', [['raise', 'RuntimeError', None]], {'name': 'B'}],
     ['start', 'b'], ['join', 'b', None], ['hook', 'default'],
     ['thread', 'c', [['raise', 'SystemExit', None]], {'name': 'C'}],
     ['start', 'c'], ['join', 'c', None],
     ['thread', 'd', [['raise', 'ZeroDivisionError', 'division by zero']],
      {'name': 'D'}],
     ['hook', 'none'], ['start', 'd'], ['join', 'd', None],
     ['hook', 'default']],
    # local: per-thread values
    [['new', 'local', 'loc'], ['call', 'loc', 'set_attr', 'x', 1],
     ['thread', 't', [['call', 'loc', 'has', 'x'],
                      ['call', 'loc', 'get', 'x'],
                      ['call', 'loc', 'set_attr', 'x', 2],
                      ['call', 'loc', 'get', 'x'],
                      ['call', 'loc', 'del', 'x'],
                      ['call', 'loc', 'del', 'x']], {}],
     ['start', 't'], ['join', 't', None], ['call', 'loc', 'get', 'x'],
     ['call', 'loc', 'del', 'y']],
]


def lit(s):
    """A Pascal string expression for s (ASCII; '#n' for the rest)."""
    parts = []
    cur = ''
    for ch in s:
        o = ord(ch)
        if 32 <= o < 127 and ch != "'":
            cur += ch
            if len(cur) >= 200:
                parts.append("'" + cur + "'")
                cur = ''
        else:
            if cur:
                parts.append("'" + cur + "'")
                cur = ''
            if ch == "'":
                parts.append("''''")
            else:
                for b in ch.encode('utf-8'):
                    parts.append('#%d' % b)
    if cur:
        parts.append("'" + cur + "'")
    if not parts:
        return "''"
    out = []
    line = ''
    for p in parts:
        if line and len(line) + len(p) > 200:
            out.append(line)
            line = ''
        line += ('+' if line else '') + p
    out.append(line)
    return '+\n      '.join(out)


def main():
    entries = []
    for ops in FIXED:
        ops2, res = replay(ops)
        entries.append((ops2, res))
    for _ in range(600):
        entries.append(rand_session())
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/threading_goldens.py from CPython %s '
                'Lib/threading.py. Do not edit. }\n' % sys.version.split()[0])
        f.write('const\n  ThGoldenCount = %d;\n' % len(entries))
        f.write('  ThGoldens: array[0..%d] of string = (\n'
                % (len(entries) - 1))
        f.write(',\n'.join('    ' + lit(json.dumps({'ops': ops},
                                                   ensure_ascii=False)
                                        + '\x01' + res)
                           for ops, res in entries))
        f.write('\n  );\n')
    print('wrote', len(entries), 'cases', file=sys.__stderr__)


if __name__ == '__main__':
    main()
