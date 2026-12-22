"""Generate CPython 3.12 goldens for the Futures unit.

Writes units/fpc/Futures/futures_goldens.inc. Run with the CPython
3.12.13 interpreter:

    python3.12 -I src/futures_goldens.py

Each case is a scripted session of operations on concurrent.futures
objects (see Session.op): ThreadPoolExecutors (max_workers, prefixes,
initializers that work or fail), submitted tasks that return, echo
their arguments, raise, or wait on a gate Event that the session opens
later, bare Futures driven through set_running_or_notify_cancel /
set_result / set_exception, done callbacks that record or raise,
result() and exception() with timeouts, cancel, wait() with each
return_when, as_completed iterators stepped one item at a time, map,
and shutdown with wait and cancel_futures.

Random sessions are built while they run: an operation is chosen from
the live state so that the main thread never blocks for ever, and after
every operation the session waits until each executor is quiet (every
thread is running a gated task or idle, or has exited), so the states
it records do not depend on thread scheduling. Each gate holds exactly
one task, so one completion at a time follows an open.

Results: one line per operation, then the done-callback log and the
"concurrent.futures" log records. Addresses are written 0xADDR and
id() values <id>. Futures that as_completed yields from the set that
was already done are written "init" (their order is the set's).
"""

import json
import os
import random
import re
import sys
import threading
import time
import logging
import concurrent.futures as cf

sys.dont_write_bytecode = True
assert sys.version_info[:2] == (3, 12), sys.version

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..",
                   "units", "fpc", "Futures", "futures_goldens.inc")
rnd = random.Random(20261222)

EXC = {'ValueError': ValueError, 'RuntimeError': RuntimeError,
       'ZeroDivisionError': ZeroDivisionError, 'TypeError': TypeError,
       'SystemExit': SystemExit}

LOCK = threading.Lock()
RECORDS = []


class Recorder(logging.Handler):
    def emit(self, record):
        ei = record.exc_info
        exc = ''
        if ei and ei[0] is not None:
            exc = ':%s:%s' % (ei[0].__name__, ei[1])
        with LOCK:
            RECORDS.append('L:%s:%s%s' % (record.levelname,
                                          norm(record.getMessage()), exc))


LOGGER = logging.getLogger('concurrent.futures')
LOGGER.addHandler(Recorder())
LOGGER.propagate = False


def norm(s):
    s = re.sub(r'0x[0-9a-f]+', '0xADDR', s)
    s = re.sub(r'(?<![0-9])[0-9]{6,}(?![0-9])', '<id>', s)
    return s


def err(e):
    return 'E:%s:%s' % (type(e).__name__, norm(str(e)))


def desc(f):
    return '%s:%s:%s' % (f.cancelled(), f.running(), f.done())


class Session:
    def __init__(self, live):
        self.live = live
        self.ops = []
        self.out = []
        self.objs = {}
        self.kinds = {}
        self.owner = {}        # future key -> pool key (None for bare)
        self.gated = {}        # future key -> gate key
        self.cblog = []
        self.initcount = {}    # pool key -> initializer calls
        self.ac_state = {}     # iterator key -> dict
        self.order = []        # keys in creation order
        self.nsd = {}          # pool key -> shutdown() calls

    # ---- helpers

    def key_of(self, f):
        for k in self.order:
            if self.objs.get(k) is f:
                return k
        return '?'

    def futs_of(self, pk):
        return [self.objs[k] for k in self.order
                if self.kinds.get(k) == 'future' and self.owner.get(k) == pk]

    def stable(self, pk):
        ex = self.objs[pk]
        fs = self.futs_of(pk)
        busy = 0
        for k in self.order:
            if self.kinds.get(k) == 'future' and self.owner.get(k) == pk \
                    and self.objs[k]._state == 'RUNNING':
                # only a task held at a closed gate stays running
                g = self.gated.get(k)
                if g is None or self.objs[g].is_set():
                    return False
                busy += 1
        # work items still queued: shutdown() leaves None items there
        real = ex._work_queue.qsize() - self.nsd.get(pk, 0)
        alive = sum(1 for t in ex._threads if t.is_alive())
        if ex._broken:
            return alive == 0 and real == 0
        if ex._shutdown:
            return alive == busy and (real == 0 or alive > 0)
        if real == 0:
            return ex._idle_semaphore._value == alive - busy
        return busy == alive == ex._max_workers

    def quiesce(self):
        for k in self.order:
            if self.kinds.get(k) == 'pool':
                deadline = time.monotonic() + 10
                while not self.stable(k):
                    if time.monotonic() > deadline:
                        ex = self.objs[k]
                        fs = self.futs_of(k)
                        raise SystemExit('pool %s never settled: %s %s %s %s %s' % (
                            k, [f._state for f in fs],
                            [t.is_alive() for t in ex._threads],
                            ex._idle_semaphore._value, ex._shutdown,
                            ex._broken) + repr(self.ops))
                    time.sleep(0.001)

    def blocked(self, fk):
        """True when the future will not finish until a gate opens."""
        f = self.objs[fk]
        if f.done():
            return False
        pk = self.owner.get(fk)
        if pk is None:
            return True
        ex = self.objs[pk]
        if ex._broken:
            return False
        return True   # quiet and not done: running gated or queued

    # ---- tasks and callbacks

    def make_task(self, spec):
        kind = spec[0]

        def task(*args, **kwargs):
            if kind == 'ret':
                return spec[1]
            if kind == 'echo':
                return {'args': list(args), 'kw': kwargs}
            if kind == 'raise':
                raise EXC[spec[1]](spec[2])
            if kind == 'gate':
                self.objs[spec[1]].wait()
                return spec[2]
            if kind == 'dbl':
                x = args[0]
                if x < 0:
                    raise ValueError('negative %d' % x)
                return x * 2
            raise AssertionError(kind)
        return task

    def make_cb(self, kind, key):
        def cb(f):
            line = 'cb:%s:%s' % (key, f._state)
            if kind == 'raise':
                with LOCK:
                    self.cblog.append(line + ':raise')
                raise ValueError('cbboom')
            if kind == 'result':
                try:
                    line += ':V:' + repr(f.result(0))
                except BaseException as e:
                    line += ':' + err(e)
            with LOCK:
                self.cblog.append(line)
        return cb

    def make_init(self, kind, pk):
        def init(*args):
            with LOCK:
                self.initcount[pk] = self.initcount.get(pk, 0) + 1
            if kind == 'fail':
                raise ValueError('initboom')
        return init

    # ---- operations

    def op(self, o):
        self.ops.append(o)
        try:
            r = self.do(o)
        except BaseException as e:
            if isinstance(e, SystemExit) and str(e).startswith('pool'):
                raise
            r = err(e)
        self.quiesce()
        if r is not None:
            self.out.append(r)

    def do(self, o):
        k = o[0]
        if k == 'pool':
            key, mw, prefix, init = o[1:]
            if mw is not None and mw <= 0:
                cf.ThreadPoolExecutor(mw, prefix)
            kw = {}
            if init is not None:
                kw['initializer'] = self.make_init(init, key)
                kw['initargs'] = (1, 2)
            self.order.append(key)
            ex = cf.ThreadPoolExecutor(mw, prefix, **kw)
            self.objs[key] = ex
            self.kinds[key] = 'pool'
            if mw is None:
                return 'P:%s' % (ex._max_workers ==
                                 min(32, (os.cpu_count() or 1) + 4))
            return 'P:%d' % ex._max_workers
        if k == 'gate':
            self.order.append(o[1])
            self.objs[o[1]] = threading.Event()
            self.kinds[o[1]] = 'gate'
            return None
        if k == 'open':
            # the gate's task, if it is running, finishes before the
            # session goes on (quiet pools cannot see a gate open)
            waiting = [fk for fk, g in self.gated.items()
                       if g == o[1] and self.objs[fk].running()]
            self.objs[o[1]].set()
            for fk in waiting:
                deadline = time.monotonic() + 10
                while not self.objs[fk].done():
                    if time.monotonic() > deadline:
                        raise SystemExit('pool: task %s never ended' % fk)
                    time.sleep(0.001)
            return None
        if k == 'submit':
            fk, pk, spec, args, kwargs = o[1:]
            f = self.objs[pk].submit(self.make_task(spec), *args, **kwargs)
            self.order.append(fk)
            self.objs[fk] = f
            self.kinds[fk] = 'future'
            self.owner[fk] = pk
            if spec[0] == 'gate':
                self.gated[fk] = spec[1]
            self.quiesce()
            return 'S:' + norm(repr(f))
        if k == 'fut':
            self.order.append(o[1])
            self.objs[o[1]] = cf.Future()
            self.kinds[o[1]] = 'future'
            self.owner[o[1]] = None
            return None
        if k == 'result':
            return 'V:' + repr(self.objs[o[1]].result(o[2]))
        if k == 'exception':
            e = self.objs[o[1]].exception(o[2])
            if e is None:
                return 'X:None'
            return 'X:%s:%s' % (type(e).__name__, norm(str(e)))
        if k == 'cancel':
            return 'V:%s' % self.objs[o[1]].cancel()
        if k == 'state':
            return 'ST:' + desc(self.objs[o[1]])
        if k == 'repr':
            return 'R:' + norm(repr(self.objs[o[1]]))
        if k == 'cb':
            self.objs[o[1]].add_done_callback(self.make_cb(o[2], o[1]))
            return None
        if k == 'set_running':
            return 'V:%s' % self.objs[o[1]].set_running_or_notify_cancel()
        if k == 'set_result':
            self.objs[o[1]].set_result(o[2])
            return None
        if k == 'set_exception':
            self.objs[o[1]].set_exception(EXC[o[2]](o[3]))
            return None
        if k == 'wait':
            fs = [self.objs[x] for x in o[1]]
            r = cf.wait(fs, o[2], o[3])
            return 'W:%s:%s' % (sorted(self.key_of(f) for f in r.done),
                                sorted(self.key_of(f) for f in r.not_done))
        if k == 'ac':
            fs = [self.objs[x] for x in o[1]]
            self.order.append(o[3])
            self.objs[o[3]] = cf.as_completed(fs, o[2])
            self.kinds[o[3]] = 'ac'
            self.ac_state[o[3]] = {'fs': list(dict.fromkeys(o[1])),
                                   'init': None, 'yielded': [],
                                   'timeout': o[2], 'over': False}
            return None
        if k == 'ac_next':
            st = self.ac_state[o[1]]
            if st['init'] is None and not st['over']:
                st['init'] = [x for x in st['fs'] if self.objs[x].done()]
            try:
                f = next(self.objs[o[1]])
            except StopIteration:
                st['over'] = True
                return 'A:stop'
            except BaseException:
                st['over'] = True
                raise
            fk = self.key_of(f)
            first = fk not in st['yielded']
            st['yielded'].append(fk)
            if fk in st['init']:
                return 'A:init:%s' % first
            return 'A:' + fk
        if k == 'ac_close':
            self.objs[o[1]].close()
            self.ac_state[o[1]]['over'] = True
            return None
        if k == 'map':
            # a pool of its own: the burst of submits would leave the
            # session's pools in a state that depends on scheduling
            mw, spec, values, timeout = o[1:]
            ex = cf.ThreadPoolExecutor(mw)
            try:
                it = ex.map(self.make_task(spec), values, timeout=timeout)
                got = []
                try:
                    for v in it:
                        got.append(v)
                except BaseException as e:
                    return 'M:%r:%s' % (got, err(e))
                return 'M:%r' % (got,)
            finally:
                ex.shutdown(True)
        if k == 'shutdown':
            # cancel_futures drains the queue, None items included
            self.nsd[o[1]] = 1 if o[3] else self.nsd.get(o[1], 0) + 1
            self.objs[o[1]].shutdown(o[2], cancel_futures=o[3])
            return None
        if k == 'names':
            ex = self.objs[o[1]]
            return 'N:%s' % sorted(t.name for t in ex._threads)
        if k == 'broken':
            return 'B:%s' % self.objs[o[1]]._broken
        raise AssertionError(o)

    # ---- the end of a session

    def finish(self):
        # open the gates one at a time, then shut every pool down
        for k in self.order:
            if self.kinds.get(k) == 'gate' and not self.objs[k].is_set():
                self.do(['open', k])
                self.quiesce()
        for k in self.order:
            if self.kinds.get(k) == 'ac':
                self.objs[k].close()
        for k in self.order:
            if self.kinds.get(k) == 'pool':
                self.nsd[k] = self.nsd.get(k, 0) + 1
                self.objs[k].shutdown(True)
        lines = list(self.out)
        for k in sorted(self.initcount):
            lines.append('I:%s:%d' % (k, self.initcount[k]))
        lines.extend(self.cblog)
        with LOCK:
            lines.extend(RECORDS)
            RECORDS.clear()
        return '\n'.join(lines)


def replay(ops):
    s = Session(False)
    for o in ops:
        s.op(o)
    return ops, s.finish()


# ---- fixed scenarios

FIXED = [
    # bare Future through its states, with each error
    [['fut', 'f'], ['state', 'f'], ['repr', 'f'], ['set_running', 'f'],
     ['state', 'f'], ['repr', 'f'], ['cancel', 'f'], ['set_running', 'f'],
     ['set_result', 'f', 42], ['repr', 'f'], ['result', 'f', None],
     ['exception', 'f', None], ['set_result', 'f', 1],
     ['set_exception', 'f', 'ValueError', 'late'], ['set_running', 'f'],
     ['cancel', 'f'], ['state', 'f']],
    [['fut', 'f'], ['set_exception', 'f', 'ZeroDivisionError', 'div'],
     ['repr', 'f'], ['result', 'f', 0], ['exception', 'f', 0],
     ['result', 'f', None], ['set_result', 'f', 'x']],
    [['fut', 'f'], ['cb', 'f', 'rec'], ['cb', 'f', 'raise'],
     ['cb', 'f', 'result'], ['cancel', 'f'], ['repr', 'f'],
     ['cancel', 'f'], ['state', 'f'], ['result', 'f', 0],
     ['exception', 'f', 0], ['set_running', 'f'], ['state', 'f'],
     ['set_running', 'f'], ['set_result', 'f', 3], ['cb', 'f', 'rec']],
    [['fut', 'f'], ['result', 'f', 0], ['exception', 'f', 0.01],
     ['result', 'f', 0.01], ['set_running', 'f'], ['cancel', 'f'],
     ['result', 'f', 0], ['set_result', 'f', [1, 'a', None]],
     ['cb', 'f', 'result'], ['repr', 'f']],
    # pools: bad sizes, default size, prefixes, submit after shutdown
    [['pool', 'p', 0, '', None], ['pool', 'p2', -1, '', None],
     ['pool', 'p3', None, '', None], ['pool', 'p4', 2, 'job', None],
     ['submit', 'a', 'p4', ['ret', 1], [], {}], ['result', 'a', None],
     ['names', 'p4'], ['shutdown', 'p4', True, False],
     ['submit', 'b', 'p4', ['ret', 2], [], {}], ['names', 'p3'],
     ['shutdown', 'p3', True, False], ['shutdown', 'p3', True, True]],
    # threads are reused when idle and added while busy
    [['pool', 'p', 3, 'w', None], ['gate', 'g1'], ['gate', 'g2'],
     ['gate', 'g3'], ['gate', 'g4'],
     ['submit', 'a', 'p', ['gate', 'g1', 'A'], [], {}], ['names', 'p'],
     ['submit', 'b', 'p', ['gate', 'g2', 'B'], [], {}], ['names', 'p'],
     ['submit', 'c', 'p', ['gate', 'g3', 'C'], [], {}],
     ['submit', 'd', 'p', ['gate', 'g4', 'D'], [], {}], ['names', 'p'],
     ['state', 'a'], ['state', 'd'], ['cancel', 'a'], ['cancel', 'd'],
     ['state', 'd'], ['open', 'g2'], ['result', 'b', None],
     ['submit', 'e', 'p', ['ret', 'E'], [], {}], ['names', 'p'],
     ['result', 'e', None], ['open', 'g1'], ['open', 'g3'],
     ['result', 'd', 0], ['repr', 'd']],
    # task errors, echo of args and kwargs
    [['pool', 'p', 2, '', None],
     ['submit', 'a', 'p', ['raise', 'ValueError', 'bad'], [], {}],
     ['submit', 'b', 'p', ['echo'], [1, 'two', None], {'k': 3.5}],
     ['submit', 'c', 'p', ['raise', 'SystemExit', 'bye'], [], {}],
     ['result', 'a', None], ['exception', 'a', None], ['repr', 'a'],
     ['result', 'b', None], ['repr', 'b'], ['exception', 'c', None],
     ['result', 'c', None]],
    # wait with each return_when
    [['pool', 'p', 2, '', None], ['gate', 'g1'], ['gate', 'g2'],
     ['submit', 'a', 'p', ['gate', 'g1', 1], [], {}],
     ['submit', 'b', 'p', ['raise', 'ValueError', 'x'], [], {}],
     ['submit', 'c', 'p', ['ret', 3], [], {}],
     ['wait', ['a', 'b', 'c'], 0.02, 'ALL_COMPLETED'],
     ['wait', ['a', 'b', 'c'], None, 'FIRST_COMPLETED'],
     ['wait', ['a', 'b', 'c'], None, 'FIRST_EXCEPTION'],
     ['wait', ['a', 'c'], 0.02, 'FIRST_EXCEPTION'],
     ['wait', ['a'], 0.02, 'FIRST_COMPLETED'],
     ['wait', ['a', 'a', 'c'], 0, 'BOGUS'],
     ['wait', ['b', 'c', 'c'], None, 'BOGUS'],
     ['open', 'g1'], ['wait', ['a', 'b', 'c'], None, 'ALL_COMPLETED'],
     ['wait', [], None, 'FIRST_COMPLETED']],
    # as_completed: initial set, completions in order, timeout
    [['pool', 'p', 2, '', None], ['gate', 'g1'], ['gate', 'g2'],
     ['submit', 'a', 'p', ['ret', 1], [], {}],
     ['submit', 'b', 'p', ['gate', 'g1', 2], [], {}],
     ['submit', 'c', 'p', ['gate', 'g2', 3], [], {}],
     ['ac', ['a', 'b', 'c', 'a'], 0.05, 'it'], ['ac_next', 'it'],
     ['open', 'g2'], ['ac_next', 'it'], ['ac_next', 'it'],
     ['ac_next', 'it'], ['open', 'g1'],
     ['ac', ['a', 'b', 'c'], None, 'it2'], ['ac_next', 'it2'],
     ['ac_next', 'it2'], ['ac_next', 'it2'], ['ac_next', 'it2'],
     ['ac_next', 'it2']],
    [['pool', 'p', 1, '', None], ['gate', 'g1'], ['gate', 'g2'],
     ['submit', 'a', 'p', ['gate', 'g1', 1], [], {}],
     ['submit', 'b', 'p', ['gate', 'g2', 2], [], {}],
     ['ac', ['b', 'a'], None, 'it'], ['open', 'g1'], ['ac_next', 'it'],
     ['open', 'g2'], ['ac_next', 'it'], ['ac_close', 'it'],
     ['ac_next', 'it'], ['ac', [], 0, 'e'], ['ac_next', 'e']],
    # map: results in order, an exception cancels the rest
    [['map', 3, ['dbl'], [1, 2, 3, 4], None],
     ['map', 1, ['dbl'], [], None],
     ['map', 2, ['dbl'], [5, -1, 7], 5.0],
     ['map', 1, ['dbl'], [-2, 1], None],
     ['pool', 'p', 1, '', None], ['names', 'p']],
    # shutdown(cancel_futures) cancels queued work only
    [['pool', 'p', 1, '', None], ['gate', 'g'],
     ['submit', 'a', 'p', ['gate', 'g', 1], [], {}],
     ['submit', 'b', 'p', ['ret', 2], [], {}],
     ['submit', 'c', 'p', ['ret', 3], [], {}], ['cb', 'c', 'rec'],
     ['shutdown', 'p', False, True], ['state', 'a'], ['state', 'b'],
     ['state', 'c'], ['open', 'g'], ['result', 'a', None],
     ['result', 'b', 0], ['submit', 'd', 'p', ['ret', 4], [], {}]],
    # initializers
    [['pool', 'p', 2, '', 'ok'], ['submit', 'a', 'p', ['ret', 1], [], {}],
     ['result', 'a', None], ['pool', 'q', 2, '', 'fail'],
     ['submit', 'b', 'q', ['ret', 2], [], {}], ['broken', 'q'],
     ['result', 'b', None], ['repr', 'b'],
     ['submit', 'c', 'q', ['ret', 3], [], {}]],
    # callbacks run in the worker on completion, at once when done
    [['pool', 'p', 1, '', None], ['gate', 'g'],
     ['submit', 'a', 'p', ['gate', 'g', 'v'], [], {}],
     ['cb', 'a', 'rec'], ['cb', 'a', 'raise'], ['cb', 'a', 'result'],
     ['open', 'g'], ['result', 'a', None], ['cb', 'a', 'raise'],
     ['cb', 'a', 'rec']],
]


# ---- random sessions

VALUES = [0, 1, -3, 2.5, 'x', '', None, True, [1, 2], {'a': 1}]
RAISES = ['ValueError', 'RuntimeError', 'ZeroDivisionError', 'TypeError',
          'SystemExit']


def fin(s, k):
    """Finished as wait() and as_completed() see it (a cancelled future
    counts once its cancel was notified)."""
    return s.objs[k]._state in ('CANCELLED_AND_NOTIFIED', 'FINISHED')


def rand_session():
    s = Session(True)
    npools = 0
    nfut = 0
    ngate = 0
    nit = 0
    steps = rnd.randint(6, 22)
    for _ in range(steps):
        pools = [k for k in s.order if s.kinds.get(k) == 'pool']
        futs = [k for k in s.order if s.kinds.get(k) == 'future']
        its = [k for k in s.order if s.kinds.get(k) == 'ac'
               and not s.ac_state[k]['over']]
        gates = [k for k in s.order if s.kinds.get(k) == 'gate'
                 and not s.objs[k].is_set()]
        choices = ['pool'] if not pools else []
        if pools:
            choices += ['submit'] * 6 + ['names', 'map', 'shutdown']
        choices += ['fut']
        if futs:
            choices += ['result', 'exception', 'cancel', 'state', 'repr',
                        'cb', 'wait', 'ac', 'bare']
        if gates:
            choices += ['open'] * 3
        if its:
            choices += ['ac_next'] * 3 + ['ac_close']
        c = rnd.choice(choices)
        if c == 'pool':
            key = 'p%d' % npools
            npools += 1
            mw = rnd.choice([1, 1, 2, 2, 3, None, 0])
            prefix = rnd.choice(['', '', 'w%d' % npools])
            init = rnd.choice([None, None, None, 'ok', 'fail'])
            s.op(['pool', key, mw, prefix, init])
        elif c == 'submit':
            pk = rnd.choice(pools)
            fk = 'f%d' % nfut
            nfut += 1
            kind = rnd.choice(['ret', 'ret', 'echo', 'raise', 'gate',
                               'gate'])
            args, kwargs = [], {}
            if kind == 'ret':
                spec = ['ret', rnd.choice(VALUES)]
            elif kind == 'echo':
                spec = ['echo']
                args = [rnd.choice(VALUES) for _ in range(rnd.randint(0, 2))]
                if rnd.random() < 0.5:
                    kwargs = {'k': rnd.choice(VALUES)}
            elif kind == 'raise':
                spec = ['raise', rnd.choice(RAISES), 'm%d' % nfut]
            else:
                g = 'g%d' % ngate
                ngate += 1
                s.op(['gate', g])
                spec = ['gate', g, rnd.choice(VALUES)]
            s.op(['submit', fk, pk, spec, args, kwargs])
        elif c == 'fut':
            s.op(['fut', 'f%d' % nfut])
            nfut += 1
        elif c == 'open':
            s.op(['open', rnd.choice(gates)])
        elif c == 'names':
            s.op(['names', rnd.choice(pools)])
        elif c == 'map':
            vals = [rnd.choice([1, 2, 3, -1, 0])
                    for _ in range(rnd.randint(0, 4))]
            s.op(['map', rnd.choice([1, 2, 3]), ['dbl'], vals,
                  rnd.choice([None, 5.0])])
        elif c == 'shutdown':
            pk = rnd.choice(pools)
            busy = any(not f.done() for f in s.futs_of(pk))
            wait = (not busy) and rnd.random() < 0.6
            s.op(['shutdown', pk, wait, rnd.random() < 0.4])
        elif c in ('result', 'exception'):
            fk = rnd.choice(futs)
            t = rnd.choice([0, 0.01]) if s.blocked(fk) else \
                rnd.choice([None, 0, 1.0])
            s.op([c, fk, t])
        elif c == 'cancel':
            s.op(['cancel', rnd.choice(futs)])
        elif c == 'state':
            s.op(['state', rnd.choice(futs)])
        elif c == 'repr':
            s.op(['repr', rnd.choice(futs)])
        elif c == 'cb':
            s.op(['cb', rnd.choice(futs),
                  rnd.choice(['rec', 'rec', 'raise', 'result'])])
        elif c == 'bare':
            bare = [k for k in futs if s.owner[k] is None]
            if not bare:
                continue
            fk = rnd.choice(bare)
            m = rnd.choice(['set_running', 'set_result', 'set_exception'])
            if m == 'set_result':
                s.op(['set_result', fk, rnd.choice(VALUES)])
            elif m == 'set_exception':
                s.op(['set_exception', fk, rnd.choice(RAISES[:4]), 'bx'])
            else:
                s.op(['set_running', fk])
        elif c == 'wait':
            fs = [rnd.choice(futs) for _ in range(rnd.randint(1, 3))]
            rw = rnd.choice(['ALL_COMPLETED', 'FIRST_COMPLETED',
                             'FIRST_EXCEPTION'])
            # None only when it returns at once
            dset = [k for k in dict.fromkeys(fs) if fin(s, k)]
            immediate = (len(dset) == len(set(fs)) or
                         (rw == 'FIRST_COMPLETED' and dset) or
                         (rw == 'FIRST_EXCEPTION' and any(
                             not s.objs[k].cancelled() and
                             s.objs[k].exception() is not None
                             for k in dset)))
            t = None if immediate and rnd.random() < 0.7 else \
                rnd.choice([0, 0.01])
            s.op(['wait', fs, t, rw])
        elif c == 'ac':
            fs = [rnd.choice(futs) for _ in range(rnd.randint(0, 3))]
            allready = all(fin(s, k) for k in fs)
            t = None if allready and rnd.random() < 0.6 else \
                rnd.choice([0, 0.01])
            s.op(['ac', fs, t, 'it%d' % nit])
            nit += 1
        elif c == 'ac_next':
            ik = rnd.choice(its)
            st = s.ac_state[ik]
            if st['timeout'] is None:
                left = [k for k in st['fs'] if k not in st['yielded']]
                if left and not any(fin(s, k) for k in left):
                    continue
            s.op(['ac_next', ik])
        elif c == 'ac_close':
            s.op(['ac_close', rnd.choice(its)])
    return s.ops, s.finish()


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
        entries.append(replay(ops))
    for _ in range(500):
        entries.append(rand_session())
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/futures_goldens.py from CPython %s '
                'Lib/concurrent/futures. Do not edit. }\n'
                % sys.version.split()[0])
        f.write('const\n  FuGoldenCount = %d;\n' % len(entries))
        f.write('  FuGoldens: array[0..%d] of string = (\n'
                % (len(entries) - 1))
        f.write(',\n'.join('    ' + lit(json.dumps({'ops': ops},
                                                   ensure_ascii=False)
                                        + '\x01' + res)
                           for ops, res in entries))
        f.write('\n  );\n')
    print('wrote', len(entries), 'cases', file=sys.__stderr__)


if __name__ == '__main__':
    main()
