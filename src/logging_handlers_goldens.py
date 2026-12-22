"""Generate CPython 3.12 goldens for the LoggingHandlers unit.

Writes units/fpc/LoggingHandlers/logging_handlers_goldens.inc. Run with
the CPython 3.12.13 interpreter on Linux (the zone files are read from
the host tzdata and embedded):

    TZ=UTC python3.12 -I src/logging_handlers_goldens.py

Groups:
  cr   TimedRotatingFileHandler construction and computeRollover over
       random times, rollover kinds, intervals, atTime, utc and zones
       (the zone's TZif bytes are embedded so the Pascal test reads the
       same rules); invalid 'when' values give the ValueError.
  scn  Scripted sessions in a fresh directory: RotatingFileHandler,
       TimedRotatingFileHandler (namer/rotator, getFilesToDelete,
       atTime, utc), WatchedFileHandler (files moved or removed under
       it), BufferingHandler, MemoryHandler, QueueHandler and
       QueueListener, compared by the directory listing with file
       contents, StringIO handler output and normalised stderr.
       Sessions that move or remove files are marked POSIX-only.

time.time() is a settable clock; Logger.findCaller is the fixed call
site of src/logging_goldens.py.
"""

import datetime
import json
import logging
import logging.handlers
import os
import queue
import random
import shutil
import sys
import tempfile
import time
import io

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import logging_goldens as lgg  # noqa: E402

assert sys.version_info[:2] == (3, 12), sys.version

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..",
                   "units", "fpc", "LoggingHandlers",
                   "logging_handlers_goldens.inc")
rnd = random.Random(20261223)

ZONES = ['UTC', 'America/New_York', 'Europe/London', 'Australia/Lord_Howe',
         'Asia/Kolkata', 'America/Sao_Paulo', 'Pacific/Chatham',
         'Europe/Moscow']

err = lgg.err


def set_zone(z):
    os.environ['TZ'] = z
    time.tzset()


# ------------------------------------------------------------------ cr

WHENS = ['S', 'M', 'H', 'D', 'MIDNIGHT', 'midnight', 'h', 's', 'm', 'd',
         'W0', 'W1', 'W2', 'W3', 'W4', 'W5', 'W6', 'w6']
BAD_WHENS = ['X', 'W7', 'W', 'W01', 'Wx', '', 'hour', 'W-', 'S1', 'MID']

# DST transitions and other awkward instants (UTC seconds)
SPECIAL = [1699999999, 1710054000, 1710053999, 1730613600, 1711846800,
           1729990800, 1712415600, 1728144000, 0, 86399, 951782400,
           2147483647, 2208988800, 1234567890, 1680357600, 1696082400]


def rand_time():
    r = rnd.random()
    if r < 0.3:
        return rnd.choice(SPECIAL) + rnd.randint(-7200, 7200)
    if r < 0.4:
        return rnd.choice(SPECIAL)
    return rnd.randint(0, 2300000000)


def gen_cr(tmp):
    out = []
    for i in range(1600):
        zone = rnd.choice(ZONES)
        if rnd.random() < 0.04:
            when = rnd.choice(BAD_WHENS)
        else:
            when = rnd.choice(WHENS)
        interval = rnd.choice([1, 1, 1, 2, 3, 7])
        utc = rnd.random() < 0.3
        at = None
        if rnd.random() < 0.4:
            at = [rnd.randint(0, 23), rnd.choice([0, 0, 30, rnd.randint(0, 59)]),
                  rnd.choice([0, 0, rnd.randint(0, 59)])]
        now = rand_time()
        times = [rand_time() for _ in range(3)]
        case = {'zone': zone, 'when': when, 'interval': interval, 'utc': utc,
                'at': at, 'now': now, 'times': times}
        set_zone(zone)
        saved = time.time
        time.time = lambda: float(now)
        try:
            h = logging.handlers.TimedRotatingFileHandler(
                os.path.join(tmp, 'cr.log'), when=when, interval=interval,
                delay=True, utc=utc,
                atTime=None if at is None else datetime.time(*at))
            res = [h.rolloverAt, h.interval, h.suffix]
            res += [h.computeRollover(t) for t in times]
            h.close()
            r = 'R:' + ' '.join(str(x) for x in res)
        except Exception as e:
            r = err(e)
        finally:
            time.time = saved
            set_zone('UTC')
        out.append((case, r))
    return out


# ----------------------------------------------------------------- scn

class State:
    pass


def fake_time(st):
    return lambda: st.now


def rec_summary(r):
    if r is None:
        return 'None'
    return repr((r.name, r.levelno, r.msg, r.args, r.exc_info, r.exc_text,
                 r.stack_info, getattr(r, 'message', '<unset>')))


class Namers:
    @staticmethod
    def gz(name):
        return name + '.gz'

    @staticmethod
    def pre(name):
        d, b = os.path.split(name)
        return os.path.join(d, 'old_' + b)


def rot_mark(src, dst):
    with open(src, 'r', encoding='utf-8', newline='') as f:
        data = f.read()
    with open(dst, 'w', encoding='utf-8', newline='') as f:
        f.write('#' + data)
    os.remove(src)


def listing(d):
    items = []
    for name in sorted(os.listdir(d)):
        p = os.path.join(d, name)
        if os.path.isdir(p):
            items.append(name + '/')
        else:
            with open(p, 'rb') as f:
                items.append('%s=%r' % (name, f.read().decode('utf-8')))
    return 'LS:' + ';'.join(items)


def exc_of(e):
    if e is None:
        return None
    cls = {'ValueError': ValueError, 'RuntimeError': RuntimeError}[e[0]]
    return (cls, cls(e[1]), None)


def run_op(st, op, out):
    k = op[0]
    d = st.dir

    def P(name):
        return os.path.join(d, name)

    if k == 'tz':
        set_zone(op[1])
    elif k == 'time':
        st.now = float(op[1])
    elif k == 'sh':
        buf = io.StringIO()
        h = logging.StreamHandler(buf)
        st.bufs[op[1]] = buf
        st.order.append(op[1])
        st.handlers[op[1]] = h
    elif k == 'rot':
        _, hn, fn, mode, mx, bc, delay = op
        st.handlers[hn] = logging.handlers.RotatingFileHandler(
            P(fn), mode=mode, maxBytes=mx, backupCount=bc, delay=delay)
    elif k == 'timed':
        _, hn, fn, when, iv, bc, delay, utc, at = op
        st.handlers[hn] = logging.handlers.TimedRotatingFileHandler(
            P(fn), when=when, interval=iv, backupCount=bc, delay=delay,
            utc=utc, atTime=None if at is None else datetime.time(*at))
    elif k == 'watch':
        _, hn, fn, mode, delay = op
        st.handlers[hn] = logging.handlers.WatchedFileHandler(
            P(fn), mode=mode, delay=delay)
    elif k == 'buf':
        st.handlers[op[1]] = logging.handlers.BufferingHandler(op[2])
    elif k == 'mem':
        _, hn, cap, fl, tg, foc = op
        st.handlers[hn] = logging.handlers.MemoryHandler(
            cap, flushLevel=fl, target=None if tg is None else st.handlers[tg],
            flushOnClose=foc)
    elif k == 'q':
        _, qn, kind, mx = op
        st.queues[qn] = queue.Queue(mx) if kind == 'queue' else queue.SimpleQueue()
    elif k == 'qh':
        st.handlers[op[1]] = logging.handlers.QueueHandler(st.queues[op[2]])
    elif k == 'ql':
        _, ln, qn, hs, respect = op
        st.listeners[ln] = logging.handlers.QueueListener(
            st.queues[qn], *[st.handlers[h] for h in hs],
            respect_handler_level=respect)
    elif k == 'qlstart':
        st.listeners[op[1]].start()
        st.running.append(op[1])
    elif k == 'qlstop':
        st.listeners[op[1]].stop()
        st.running.remove(op[1])
    elif k == 'qget':
        try:
            out.append('G:' + rec_summary(st.queues[op[1]].get(False)))
        except queue.Empty:
            out.append('G:Empty')
    elif k == 'fmt':
        st.handlers[op[1]].setFormatter(logging.Formatter(op[2]))
    elif k == 'hlvl':
        st.handlers[op[1]].setLevel(op[2])
    elif k == 'add':
        logging.getLogger(op[1]).addHandler(st.handlers[op[2]])
    elif k == 'llvl':
        logging.getLogger(op[1]).setLevel(op[2])
    elif k == 'log':
        _, ln, lvl, msg, args, exc = op
        logging.getLogger(ln).log(lvl, msg, *args, exc_info=exc_of(exc))
    elif k == 'namer':
        st.handlers[op[1]].namer = getattr(Namers, op[2])
    elif k == 'rotator':
        st.handlers[op[1]].rotator = rot_mark
    elif k == 'write':
        with open(P(op[1]), 'w', encoding='utf-8', newline='') as f:
            f.write(op[2])
        os.utime(P(op[1]), (int(st.now), int(st.now)))
    elif k == 'mtime':
        os.utime(P(op[1]), (op[2], op[2]))
    elif k == 'mv':
        if os.path.exists(P(op[1])):
            os.rename(P(op[1]), P(op[2]))
        else:
            out.append('NOFILE')
    elif k == 'rm':
        if os.path.exists(P(op[1])):
            os.remove(P(op[1]))
        else:
            out.append('NOFILE')
    elif k == 'mkdir':
        os.mkdir(P(op[1]))
    elif k == 'ls':
        out.append(listing(d))
    elif k == 'close':
        st.handlers[op[1]].close()
    elif k == 'flush':
        st.handlers[op[1]].flush()
    elif k == 'target':
        st.handlers[op[1]].setTarget(
            None if op[2] is None else st.handlers[op[2]])
    elif k == 'roll':
        st.handlers[op[1]].doRollover()
    elif k == 'should':
        r = logging.LogRecord('x', op[2], '/src/app.py', 7, op[3], (), None)
        out.append('S:%s' % st.handlers[op[1]].shouldRollover(r))
    elif k == 'compute':
        out.append('C:%d' % st.handlers[op[1]].computeRollover(op[2]))
    elif k == 'files':
        out.append('F:' + ','.join(os.path.basename(x) for x in
                                   st.handlers[op[1]].getFilesToDelete()))
    elif k == 'attr':
        h = st.handlers[op[1]]
        if isinstance(h, logging.handlers.TimedRotatingFileHandler):
            out.append('A:%s %d %s %d %d' % (h.when, h.interval, h.suffix,
                                             h.rolloverAt, h.backupCount))
        elif isinstance(h, logging.handlers.RotatingFileHandler):
            out.append('A:%s %d %d' % (h.mode, h.maxBytes, h.backupCount))
        elif isinstance(h, logging.handlers.MemoryHandler):
            out.append('A:%d %d %d %s' % (len(h.buffer), h.capacity,
                                          h.flushLevel, h.target is None))
        elif isinstance(h, logging.handlers.BufferingHandler):
            out.append('A:%d %d' % (len(h.buffer), h.capacity))
        elif isinstance(h, logging.handlers.WatchedFileHandler):
            out.append('A:%s %s' % (h.dev == -1, h.stream is None))
    else:
        raise AssertionError(op)


def run_scenario(ops):
    st = State()
    lgg.reset_logging(st)
    st.dir = tempfile.mkdtemp(prefix='lhg')
    st.now = 1700000000.0
    st.hlist = []
    st.queues = {}
    st.listeners = {}
    st.running = []
    out = []
    saved_time = time.time
    saved_fc = logging.Logger.findCaller
    time.time = fake_time(st)
    logging.Logger.findCaller = lgg.fake_find_caller
    try:
        for op in ops:
            try:
                run_op(st, op, out)
            except Exception as e:
                out.append(err(e))
            # handlers are closed at the end in reverse creation order
            for hn in st.handlers:
                if hn not in st.hlist:
                    st.hlist.append(hn)
        for ln in list(st.running):
            st.listeners[ln].stop()
        for hn in reversed(st.hlist):
            try:
                st.handlers[hn].close()
            except Exception as e:
                out.append('close ' + err(e))
        for hid in st.order:
            out.append('%s=%r' % (hid, st.bufs[hid].getvalue()))
        out.append(listing(st.dir))
        out.append('stderr=%r' % lgg.norm_stderr(st.stderr.getvalue()))
    finally:
        time.time = saved_time
        logging.Logger.findCaller = saved_fc
        sys.stderr = sys.__stderr__
        set_zone('UTC')
        shutil.rmtree(st.dir)
    # the session directory differs per run: show it as <D>
    return '\n'.join(out).replace(st.dir, '<D>')


MSGS = ['m', 'hello', 'caf\u00e9 %s', '\u65e5\u672c\u8a9e', 'x' * 30,
        'line %d', 'two\nlines', '%s and %s', 'n=%d', 'pct %%']


def rand_log(lname='a'):
    msg = rnd.choice(MSGS)
    nargs = msg.count('%s') + msg.count('%d')
    args = [rnd.choice([1, 22, 333, 'z']) if '%d' not in msg else
            rnd.choice([1, 22, 333]) for _ in range(nargs)]
    if rnd.random() < 0.05:
        args = args + [9]            # not all arguments converted
    lvl = rnd.choice([10, 20, 30, 40, 50, 25])
    exc = None
    if rnd.random() < 0.1:
        exc = [rnd.choice(['ValueError', 'RuntimeError']), 'boom']
    return ['log', lname, lvl, msg, args, exc]


FMTS = ['%(message)s', '%(levelname)s:%(name)s:%(message)s',
        '%(asctime)s %(message)s', '[%(levelno)d] %(msg)s']


def gen_rot_scn():
    ops = [['llvl', 'a', 10]]
    mode = rnd.choice(['a', 'a', 'w'])
    mx = rnd.choice([0, 20, 40, 60, 100, 200])
    bc = rnd.choice([0, 1, 2, 3, 5])
    delay = rnd.random() < 0.3
    if rnd.random() < 0.3:
        ops.append(['write', 'app.log', rnd.choice(['', 'seed\n', 'x' * 50])])
    if rnd.random() < 0.2:
        ops.append(['write', 'app.log.1', 'old1\n'])
    ops.append(['rot', 'r', 'app.log', mode, mx, bc, delay])
    if rnd.random() < 0.5:
        ops.append(['fmt', 'r', rnd.choice(FMTS)])
    ops.append(['add', 'a', 'r'])
    if rnd.random() < 0.2:
        ops.append(['namer', 'r', rnd.choice(['gz', 'pre'])])
    if rnd.random() < 0.15:
        ops.append(['rotator', 'r'])
    for _ in range(rnd.randint(3, 14)):
        r = rnd.random()
        if r < 0.75:
            ops.append(rand_log())
        elif r < 0.82:
            ops.append(['should', 'r', 20, rnd.choice(MSGS)])
        elif r < 0.88:
            ops.append(['roll', 'r'])
        elif r < 0.94:
            ops.append(['ls'])
        else:
            ops.append(['attr', 'r'])
    return ops


def gen_timed_scn():
    zone = rnd.choice(ZONES)
    ops = [['tz', zone], ['llvl', 'a', 10]]
    when = rnd.choice(['S', 'M', 'H', 'D', 'MIDNIGHT', 'W0', 'W3', 'W6'])
    iv = rnd.choice([1, 1, 2, 5])
    step = {'S': 1, 'M': 60, 'H': 3600, 'D': 86400, 'MIDNIGHT': 86400,
            'W0': 86400 * 7, 'W3': 86400 * 7, 'W6': 86400 * 7}[when] * iv
    bc = rnd.choice([0, 1, 2, 3])
    utc = rnd.random() < 0.3
    at = None
    if when in ('MIDNIGHT', 'W0', 'W3', 'W6') and rnd.random() < 0.5:
        at = [rnd.randint(0, 23), rnd.choice([0, 15, 30]), 0]
    now = rnd.choice(SPECIAL[:8]) + rnd.randint(-3 * step, 3 * step)
    ops.append(['time', now])
    delay = rnd.random() < 0.3
    # without delay the handler opens (creates) the file before it
    # stats it, so the rollover time would follow the real clock: give
    # the file a known mtime first (opening it does not change that)
    if not delay or rnd.random() < 0.3:
        ops.append(['write', 'app.log', 'seed\n'])
        ops.append(['mtime', 'app.log', now - rnd.randint(0, 2 * step)])
    for _ in range(rnd.randint(0, 3)):
        # pre-existing rotated files, some matching the suffix pattern
        t = now - rnd.randint(1, 10) * step
        st = time.gmtime(t)
        suffix = {'S': '%Y-%m-%d_%H-%M-%S', 'M': '%Y-%m-%d_%H-%M',
                  'H': '%Y-%m-%d_%H'}.get(when, '%Y-%m-%d')
        name = 'app.log.' + time.strftime(suffix, st)
        if rnd.random() < 0.2:
            name = rnd.choice(['app.log.junk', 'app.log.2024-01-01x',
                               'other.log.2024-01-01', 'app.log.1'])
        ops.append(['write', name, 'old\n'])
    ops.append(['timed', 't', 'app.log', when, iv, bc, delay, utc, at])
    ops.append(['attr', 't'])
    if rnd.random() < 0.5:
        ops.append(['fmt', 't', rnd.choice(FMTS)])
    ops.append(['add', 'a', 't'])
    if rnd.random() < 0.2:
        ops.append(['namer', 't', rnd.choice(['gz', 'pre'])])
    if rnd.random() < 0.1:
        ops.append(['rotator', 't'])
    for _ in range(rnd.randint(3, 12)):
        r = rnd.random()
        if r < 0.35:
            now += rnd.choice([0, 1, step // 3, step, step + 1, 2 * step,
                               rnd.randint(0, 3 * step)])
            ops.append(['time', now])
        elif r < 0.75:
            ops.append(rand_log())
        elif r < 0.8:
            ops.append(['files', 't'])
        elif r < 0.85:
            ops.append(['compute', 't', now + rnd.randint(-step, step)])
        elif r < 0.9:
            ops.append(['should', 't', 20, 'q'])
        elif r < 0.95:
            ops.append(['ls'])
        else:
            ops.append(['attr', 't'])
    return ops


def gen_watch_scn():
    ops = [['llvl', 'a', 10]]
    mode = rnd.choice(['a', 'a', 'w'])
    delay = rnd.random() < 0.3
    ops.append(['watch', 'w', 'app.log', mode, delay])
    ops.append(['attr', 'w'])
    ops.append(['add', 'a', 'w'])
    for _ in range(rnd.randint(3, 12)):
        r = rnd.random()
        if r < 0.55:
            ops.append(rand_log())
        elif r < 0.68:
            ops.append(['mv', 'app.log', 'app.log.%d' % rnd.randint(1, 3)])
        elif r < 0.78:
            ops.append(['rm', 'app.log'])
        elif r < 0.85:
            ops.append(['write', 'app.log', 'replaced\n'])
        elif r < 0.93:
            ops.append(['ls'])
        else:
            ops.append(['attr', 'w'])
    return ops


def gen_mem_scn():
    ops = [['llvl', 'a', 10], ['sh', 's']]
    if rnd.random() < 0.5:
        ops.append(['fmt', 's', rnd.choice(FMTS)])
    if rnd.random() < 0.25:
        ops.append(['buf', 'm', rnd.choice([0, 1, 2, 3, 5])])
    else:
        ops.append(['mem', 'm', rnd.choice([0, 1, 2, 3, 5]),
                    rnd.choice([30, 40, 50, 20]),
                    rnd.choice(['s', 's', None]), rnd.random() < 0.7])
    if rnd.random() < 0.3:
        ops.append(['hlvl', 'm', rnd.choice([0, 20, 30])])
    ops.append(['add', 'a', 'm'])
    for _ in range(rnd.randint(3, 12)):
        r = rnd.random()
        if r < 0.7:
            ops.append(rand_log())
        elif r < 0.78:
            ops.append(['flush', 'm'])
        elif r < 0.84:
            if any(o[0] == 'mem' for o in ops):
                ops.append(['target', 'm', rnd.choice(['s', None])])
        elif r < 0.9:
            ops.append(['attr', 'm'])
        elif r < 0.95:
            ops.append(['close', 'm'])
        else:
            ops.append(['close', 's'])
    return ops


def gen_queue_scn():
    ops = [['llvl', 'a', 10], ['sh', 's'], ['sh', 's2']]
    kind = rnd.choice(['queue', 'simple'])
    listen = rnd.random() < 0.6
    # a bounded queue only without a listener (stop() would race it)
    ops.append(['q', 'q', kind, rnd.choice([0, 0, 2, 3])
                if kind == 'queue' and not listen else 0])
    ops.append(['qh', 'h', 'q'])
    if rnd.random() < 0.5:
        ops.append(['fmt', 'h', rnd.choice(FMTS)])
    if rnd.random() < 0.5:
        ops.append(['fmt', 's', rnd.choice(FMTS)])
    ops.append(['hlvl', 's2', rnd.choice([0, 30, 40])])
    ops.append(['add', 'a', 'h'])
    if listen:
        ops.append(['ql', 'L', 'q', rnd.choice([['s'], ['s', 's2'], ['s2']]),
                    rnd.random() < 0.5])
        if rnd.random() < 0.7:
            ops.append(['qlstart', 'L'])
    for _ in range(rnd.randint(3, 10)):
        r = rnd.random()
        if r < 0.75:
            ops.append(rand_log())
        elif not listen and r < 0.95:
            ops.append(['qget', 'q'])
    if listen and ['qlstart', 'L'] in ops and rnd.random() < 0.6:
        ops.append(['qlstop', 'L'])
        ops.append(['qget', 'q'])
    elif not listen:
        ops.append(['qget', 'q'])
    return ops


FIXED = [
    # rotating basics: size limit, backups, rename chain
    [['llvl', 'a', 10], ['rot', 'r', 'app.log', 'a', 30, 2, False],
     ['add', 'a', 'r'], ['log', 'a', 20, 'first line', [], None],
     ['log', 'a', 20, 'second line', [], None], ['ls'],
     ['log', 'a', 20, 'third line here', [], None],
     ['log', 'a', 20, 'fourth', [], None], ['ls'], ['attr', 'r']],
    # non-ASCII: tell() counts bytes, len(msg) counts characters
    [['llvl', 'a', 10], ['rot', 'r', 'app.log', 'a', 12, 1, False],
     ['add', 'a', 'r'], ['log', 'a', 20, '\u65e5\u672c', [], None],
     ['log', 'a', 20, '\u65e5', [], None], ['ls'],
     ['log', 'a', 20, 'ab', [], None], ['ls']],
    # mode 'w' with maxBytes forced to 'a'; delay; shouldRollover opens
    [['write', 'app.log', 'keep\n'],
     ['rot', 'r', 'app.log', 'w', 50, 1, True], ['attr', 'r'], ['ls'],
     ['should', 'r', 20, 'x'], ['ls'], ['should', 'r', 20, 'x' * 60]],
    # timed: weekly with atTime and errors
    [['tz', 'America/New_York'], ['time', 1710054000],
     ['write', 'app.log', ''], ['mtime', 'app.log', 1709999999],
     ['timed', 't', 'app.log', 'W6', 1, 2, False, False, [2, 30, 0]],
     ['attr', 't'], ['compute', 't', 1710054000],
     ['timed', 'bad', 'b.log', 'W9', 1, 0, False, False, None],
     ['timed', 'bad2', 'c.log', 'Q', 1, 0, True, False, None], ['ls']],
    # memory handler flushing on level and on close
    [['llvl', 'a', 10], ['sh', 's'], ['mem', 'm', 3, 40, 's', True],
     ['add', 'a', 'm'], ['log', 'a', 20, 'one', [], None],
     ['log', 'a', 20, 'two', [], None], ['attr', 'm'],
     ['log', 'a', 40, 'err %s', ['x'], None], ['attr', 'm'],
     ['log', 'a', 10, 'tail', [], None], ['close', 'm'],
     ['log', 'a', 10, 'after close', [], None], ['attr', 'm']],
    # queue handler prepare: message merged, args/exc cleared
    [['llvl', 'a', 10], ['q', 'q', 'queue', 0], ['qh', 'h', 'q'],
     ['fmt', 'h', '%(levelname)s %(message)s'], ['add', 'a', 'h'],
     ['log', 'a', 40, 'bad %s', ['v'], ['ValueError', 'boom']],
     ['qget', 'q'], ['qget', 'q']],
    # full queue
    [['llvl', 'a', 10], ['q', 'q', 'queue', 1], ['qh', 'h', 'q'],
     ['add', 'a', 'h'], ['log', 'a', 20, 'one', [], None],
     ['log', 'a', 20, 'two', [], None], ['qget', 'q'], ['qget', 'q']],
    # listener respecting handler levels
    [['llvl', 'a', 10], ['sh', 's'], ['sh', 's2'], ['hlvl', 's2', 40],
     ['fmt', 's', '%(levelname)s|%(message)s'], ['q', 'q', 'queue', 0],
     ['qh', 'h', 'q'], ['add', 'a', 'h'], ['ql', 'L', 'q', ['s', 's2'], True],
     ['qlstart', 'L'], ['log', 'a', 20, 'info', [], None],
     ['log', 'a', 40, 'error', [], None], ['qlstop', 'L']],
]


def gen_scn():
    out = []
    scns = [(s, False) for s in FIXED]
    makers = [gen_rot_scn] * 4 + [gen_timed_scn] * 4 + [gen_watch_scn] * 2 + \
        [gen_mem_scn] * 2 + [gen_queue_scn] * 2
    for _ in range(900):
        scns.append((rnd.choice(makers)(), True))
    for ops, _ in scns:
        posix = any(op[0] in ('mv', 'rm') for op in ops)
        out.append(({'ops': ops, 'posix': posix}, run_scenario(ops)))
    return out


def zone_bytes(z):
    with open(os.path.join('/usr/share/zoneinfo', z), 'rb') as f:
        return f.read().hex()


def main():
    tmp = tempfile.mkdtemp(prefix='lhgcr')
    try:
        groups = [('cr', gen_cr(tmp)), ('scn', gen_scn())]
    finally:
        shutil.rmtree(tmp)
    entries = []
    for g, cases in groups:
        for case, res in cases:
            entries.append(g + '\x01' +
                           json.dumps(case, ensure_ascii=False) + '\x01' + res)
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/logging_handlers_goldens.py from CPython '
                '%s Lib/logging/handlers.py. Do not edit. }\n'
                % sys.version.split()[0])
        f.write('const\n  LhZoneCount = %d;\n' % len(ZONES))
        f.write('  LhZoneNames: array[0..%d] of string = (\n' % (len(ZONES) - 1))
        f.write(',\n'.join('    ' + lgg.lit(z) for z in ZONES))
        f.write('\n  );\n')
        f.write('  LhZoneData: array[0..%d] of string = (\n' % (len(ZONES) - 1))
        f.write(',\n'.join('    ' + lgg.lit(zone_bytes(z)) for z in ZONES))
        f.write('\n  );\n')
        f.write('  LhGoldenCount = %d;\n' % len(entries))
        f.write('  LhGoldens: array[0..%d] of string = (\n'
                % (len(entries) - 1))
        f.write(',\n'.join('    ' + lgg.lit(e) for e in entries))
        f.write('\n  );\n')
    print('wrote', len(entries), 'cases', file=sys.__stderr__)


if __name__ == '__main__':
    main()
