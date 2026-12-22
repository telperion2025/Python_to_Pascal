"""Record logging goldens from CPython 3.12's Lib/logging/__init__.py.

Run with CPython 3.12 (python3.12 -I src/logging_goldens.py). Writes
units/fpc/Logging/logging_goldens.inc.

Four groups of cases, each a JSON case text and the expected output:

- pct: the str % operator as LogRecord.getMessage and PercentStyle use
  it (Objects/unicodeobject.c PyUnicode_Format), over random formats
  (flags, width and precision with '*', mapping keys, length modifiers,
  bad conversions, incomplete specs) and random argument tuples,
  single arguments and mappings.
- fmt: Formatter(fmt, datefmt, style, validate, defaults).format() over
  a LogRecord with fixed attributes (time.gmtime converter), including
  exc_info, stack_info, extra attributes and formatting errors.
- val: Formatter construction (style validation) results and errors.
- scn: scenarios in a small operation language run against a fresh
  logging state: loggers, handlers writing to buffers, formatters,
  filters, levels, propagation, disable, placeholders and children,
  LoggerAdapter, basicConfig, the module functions, lastResort,
  handleError, makeLogRecord, names and reprs. time.time() returns a
  fixed sequence and Logger.findCaller a fixed call site
  ('/src/app.py', 7, 'main'), which the Pascal test installs through
  LogTimeHook and LogFindCallerHook.

Results are "R:<text>" or "E:<ExceptionClass>:<str(exc)>". handleError
output is normalised: the Python traceback block keeps only its final
exception line (chained context is dropped) and the Call stack block becomes CPython's no-frame
fallback line, which is what the Pascal unit prints.
"""

import copy
import io
import json
import logging
import os
import random
import sys
import time
import warnings

assert sys.version_info[:2] == (3, 12), sys.version

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..",
                   "units", "fpc", "Logging", "logging_goldens.inc")
rnd = random.Random(20261222)


def err(e):
    return 'E:%s:%s' % (type(e).__name__, e)


# ---------------------------------------------------------------- values

STRS = ['', 'a', 'abc', 'hello world', "it's", 'say "hi"', 'both \'"',
        'tab\there', 'line\nbreak', 'caf\u00e9', '\u65e5\u672c', 'x' * 12,
        '%s', '-12', '3.5', 'back\\slash', '\x01ctl', 'Z']
FLOATS = [0.0, -0.0, 1.0, -1.5, 2.5, 0.125, 3.14159, 1e-7, 1.5e300,
          123456.789, -0.0001, 1e16, 2.675, 0.5, 9.995, 1e22, 255.0,
          float('nan'), float('inf'), float('-inf')]
INTS = [0, 1, -1, 7, 42, -42, 255, 1000, 123456789, -987654321,
        2 ** 31, -2 ** 40, 2 ** 62, 65, 0x10FFFF, 0x110000, 9]


def rand_scalar(depth=0):
    r = rnd.random()
    if r < 0.3:
        return rnd.choice(INTS)
    if r < 0.5:
        return rnd.choice(FLOATS)
    if r < 0.8:
        return rnd.choice(STRS)
    if r < 0.87:
        return rnd.choice([True, False])
    if r < 0.93:
        return None
    if depth > 0:
        return rnd.choice(INTS)
    if r < 0.965:
        return [rand_scalar(1) for _ in range(rnd.randint(0, 3))]
    keys = rnd.sample(['a', 'b', 'k', 'name'], rnd.randint(0, 2))
    return {k: rand_scalar(1) for k in keys}


def enc_args(mode, v):
    return {'t': mode, 'v': v}


def dec_args(a):
    if a['t'] == 'tuple':
        return tuple(a['v'])
    return a['v']


# ---------------------------------------------------------------- pct

CONVS = list('sdiraouxXeEfFgGc') + ['s', 'd', 'r', 'f', 'x']


def rand_spec(keys):
    s = '%'
    if keys is not None and rnd.random() < 0.85:
        s += '(' + rnd.choice(keys + ['missing']) + ')'
    for _ in range(rnd.choice([0, 0, 1, 1, 2, 3])):
        s += rnd.choice('-+ #0')
    r = rnd.random()
    if r < 0.15:
        s += '*'
    elif r < 0.5:
        s += str(rnd.choice([1, 2, 3, 5, 8, 12, 0]))
    r = rnd.random()
    if r < 0.1:
        s += '.*'
    elif r < 0.15:
        s += '.'
    elif r < 0.45:
        s += '.' + str(rnd.choice([0, 1, 2, 3, 5, 10]))
    if rnd.random() < 0.05:
        s += rnd.choice('hlL')
    r = rnd.random()
    if r < 0.03:
        s += rnd.choice(['z', 'y', 'k', '\u00e9', '!'])
    elif r < 0.05:
        s += '%'
    elif r < 0.06:
        return s  # incomplete at end (only meaningful as the last spec)
    else:
        s += rnd.choice(CONVS)
    return s


def gen_pct():
    cases = []
    while len(cases) < 3500:
        r = rnd.random()
        if r < 0.5:
            mode = 'tuple'
            n = rnd.choice([0, 1, 1, 2, 2, 3, 4])
            vals = [rand_scalar() for _ in range(n)]
            keys = None
            arg = vals
        elif r < 0.7:
            mode = 'single'
            arg = rand_scalar()
            while isinstance(arg, list):
                arg = rand_scalar()
            keys = list(arg.keys()) if isinstance(arg, dict) else None
        else:
            mode = 'single'
            keys = rnd.sample(['a', 'b', 'name', 'x(y)', 'n2'],
                              rnd.randint(1, 3))
            arg = {k: rand_scalar(1) for k in keys}
        nspecs = rnd.choice([0, 1, 1, 2, 2, 3])
        parts = []
        for i in range(nspecs):
            if rnd.random() < 0.6:
                parts.append(rnd.choice(['', 'x=', ' ', 'caf\u00e9 ',
                                         '[', '] ', '%%', 'ab']))
            parts.append(rand_spec(keys))
        if rnd.random() < 0.3:
            parts.append(rnd.choice(['', '!', ' end', '\u00e9']))
        fmt = ''.join(parts)
        if rnd.random() < 0.02:
            fmt += rnd.choice(['%', '%(a', '%(a)', '%5', '%-', '%.'])
        try:
            res = 'R:' + (fmt % dec_args(enc_args(mode, arg)))
        except Exception as e:
            res = err(e)
        if len(res) > 300:
            continue  # a huge '*' width
        cases.append(({'f': fmt, 'a': enc_args(mode, arg)}, res))
    return cases


# ---------------------------------------------------------------- records

FIELDS = ['name', 'levelno', 'levelname', 'pathname', 'filename', 'module',
          'lineno', 'funcName', 'created', 'msecs', 'relativeCreated',
          'thread', 'threadName', 'process', 'processName', 'message',
          'asctime', 'msg', 'args', 'exc_text', 'stack_info', 'taskName']
DATEFMTS = [None, None, '%Y-%m-%d', '%H:%M:%S', '%d/%m/%y %I:%M %p',
            '%a %b %j %Z %z', '%Y%m%dT%H%M%S', '%%Y literal %Y',
            '%B %A week %U %W']
PATHS = ['/x/y/mod.py', 'mod.py', '/a/b/.hidden', '/a/b/archive.tar.gz',
         'C:/win/path.py', '', 'noext', '/a/b.c/d']


def rand_record():
    d = {}
    d['name'] = rnd.choice(['root', 'app', 'app.db', 'a.b.c', 'x', ''])
    d['level'] = rnd.choice([0, 5, 10, 20, 25, 30, 40, 50, 60])
    d['pathname'] = rnd.choice(PATHS)
    d['lineno'] = rnd.choice([0, 1, 42, 9999])
    r = rnd.random()
    if r < 0.6:
        mode = 'tuple'
        args = [rand_scalar(1) for _ in range(rnd.randint(0, 2))]
        msg = ' '.join(rnd.choice(['val', '%s', '%r', '%d', '%5.2f', 'x'])
                       for _ in range(len(args)))
        if not args:
            msg = rnd.choice(['plain message', '100% done', 'caf\u00e9',
                              'multi\nline', ''])
    else:
        mode = 'tuple'
        args = [{'user': rnd.choice(STRS), 'n': rnd.choice(INTS)}]
        msg = rnd.choice(['%(user)s has %(n)d', 'user=%(user)r',
                          '%(n)x items', 'no fields'])
    d['msg'] = msg
    d['args'] = enc_args(mode, args)
    r = rnd.random()
    if r < 0.15:
        d['exc'] = [rnd.choice(['ValueError', 'KeyError', 'RuntimeError']),
                    rnd.choice(['bad value', '', "'k'", 'two\nlines'])]
    elif r < 0.2:
        d['exc'] = 'none3'
    else:
        d['exc'] = None
    d['func'] = rnd.choice([None, 'main', 'handler'])
    d['sinfo'] = rnd.choice([None, None, None,
                             'Stack (most recent call last):\n  File "x.py"'])
    d['created'] = rnd.choice([1700000000.123, 0.0, 86399.999,
                               1234567890.5, 951782400.25, 1709251199.75])
    d['relative'] = rnd.choice([4567.89, 0.0, 12.5])
    if rnd.random() < 0.3:
        d['extra'] = {k: rand_scalar(1) for k in
                      rnd.sample(['user', 'ip', 'n', 'req_id'],
                                 rnd.randint(1, 2))}
    return d


EXC_CLASSES = {'ValueError': ValueError, 'KeyError': KeyError,
               'RuntimeError': RuntimeError}


def build_record(d):
    exc = d['exc']
    if exc is None:
        ei = None
    elif exc == 'none3':
        ei = (None, None, None)
    else:
        cls = EXC_CLASSES[exc[0]]
        e = cls.__new__(cls)
        e.args = (exc[1],) if exc[0] != 'KeyError' else (exc[1],)
        ei = (cls, e, None)
    rec = logging.LogRecord(d['name'], d['level'], d['pathname'],
                            d['lineno'], d['msg'], dec_args(d['args']), ei,
                            d['func'], d['sinfo'])
    rec.created = d['created']
    rec.msecs = int((rec.created - int(rec.created)) * 1000) + 0.0
    rec.relativeCreated = d['relative']
    rec.thread = 1234
    rec.threadName = 'MainThread'
    rec.process = 4321
    rec.processName = 'MainProcess'
    for k, v in d.get('extra', {}).items():
        setattr(rec, k, v)
    return rec


def rand_percent_fmt():
    n = rnd.randint(1, 4)
    parts = []
    for _ in range(n):
        f = rnd.choice(FIELDS + ['user', 'nope'])
        spec = rnd.choice(['s', 's', 'r', 'd', '5s', '-8s', '.3s', '08.3f',
                           'x', '+d', 'f', 'g', '10.2e', 'a', '%'])
        parts.append(rnd.choice(['', ' ', ':', '[', ' - ']) +
                     '%(' + f + ')' + spec)
    if rnd.random() < 0.1:
        parts.append(rnd.choice([' %%', ' 100%', ' %s']))
    return ''.join(parts)


def rand_brace_fmt():
    n = rnd.randint(1, 4)
    parts = []
    for _ in range(n):
        f = rnd.choice(FIELDS + ['user', 'nope'])
        spec = rnd.choice(['', '', '!r', '!s', ':>8', ':<6', ':^9', ':*^9',
                           ':.3', ':08.3f', ':x', ':+d', ':,', ':_', ':e',
                           '!a', ':.2%', ':>{width}', '!z', ':q'])
        parts.append(rnd.choice(['', ' ', ':', '[', ' - ']) +
                     '{' + f + spec + '}')
    if rnd.random() < 0.15:
        parts.append(rnd.choice([' {{lit}}', ' }', ' {', ' {0}',
                                 ' {a[0]}', ' {a.b}', ' {}']))
    return ''.join(parts)


def rand_dollar_fmt():
    n = rnd.randint(1, 4)
    parts = []
    for _ in range(n):
        f = rnd.choice(FIELDS + ['user', 'nope'])
        parts.append(rnd.choice(['', ' ', ':', '[', ' - ']) +
                     rnd.choice(['$' + f, '${' + f + '}']))
    if rnd.random() < 0.15:
        parts.append(rnd.choice([' $$', ' $', ' $1', ' ${bad']))
    return ''.join(parts)


def make_formatter(fd):
    f = logging.Formatter(fd['fmt'], fd['datefmt'], fd['style'],
                          fd['validate'], defaults=fd['defaults'])
    f.converter = time.gmtime
    return f


def gen_fmt():
    cases = []
    for _ in range(2500):
        style = rnd.choice(['%', '%', '{', '$'])
        if rnd.random() < 0.08:
            fmt = None
        elif style == '%':
            fmt = rand_percent_fmt()
        elif style == '{':
            fmt = rand_brace_fmt()
        else:
            fmt = rand_dollar_fmt()
        defaults = None
        if rnd.random() < 0.2:
            defaults = {k: rand_scalar(1) for k in
                        rnd.sample(['user', 'width', 'nope', 'name'],
                                   rnd.randint(0, 2))}
        if defaults is not None and 'width' in defaults:
            defaults['width'] = rnd.choice([3, 12])
        fd = {'fmt': fmt, 'datefmt': rnd.choice(DATEFMTS), 'style': style,
              'validate': rnd.random() < 0.7, 'defaults': defaults}
        rd = rand_record()
        twice = rnd.random() < 0.3
        try:
            f = make_formatter(fd)
            rec = build_record(rd)
            res = 'R:' + f.format(rec)
            if twice:
                # a second format sees the cached exc_text/message
                res += '\x02' + f.format(rec)
        except Exception as e:
            res = err(e)
        cases.append(({'f': fd, 'r': rd, 'twice': twice}, res))
    return cases


# ---------------------------------------------------------------- val

def gen_val():
    cases = []
    pool = ['%(message)s', '%(message)', '%(msg)5.2f', '%(a)*d', '%s',
            '%%', '%(name)s %(levelname)-8s', '', None, '%(x)Z', '%(x)%',
            '{message}', '{message!r:>10}', '{0}', '{}', '{a[0]}', '{a.b}',
            '{a.b[c]}', '{a!x}', '{a:zz}', '{a', 'a}', '{{x}}', '{a!r',
            '{a!}', '{a!rx}', '{a:{b}}', '{a:{b}', '{ a }', '{a-b}',
            '{message:>{width}}', '{a:.{p}f}', '{caf\u00e9}', '{1a}',
            '${message}', '$message', '$$', '$', '${message', '$1',
            '${a}${b}', 'text only', '$a$', '${}', '$ a', '{a:%}',
            '{a:,d}', '{a:_x}', '{a:=+08.3f}', '{a:<}', '{a:xx<5}',
            '{a!s:^10.3}', '{a[}', '{a]}', '{a[b]c}', '{x}{y!a}']
    for fmt in pool:
        for style in ['%', '{', '$', 'x']:
            try:
                f = logging.Formatter(fmt, None, style, True)
                res = 'R:' + f._fmt
            except Exception as e:
                res = err(e)
            cases.append(({'f': fmt, 's': style}, res))
    return cases


# ---------------------------------------------------------------- scenarios

class State:
    pass


T0 = 1700000000.0


def reset_logging(st):
    logging._acquireLock()
    try:
        logging._levelToName.clear()
        logging._levelToName.update({50: 'CRITICAL', 40: 'ERROR',
                                     30: 'WARNING', 20: 'INFO', 10: 'DEBUG',
                                     0: 'NOTSET'})
        logging._nameToLevel.clear()
        logging._nameToLevel.update({'CRITICAL': 50, 'FATAL': 50,
                                     'ERROR': 40, 'WARN': 30, 'WARNING': 30,
                                     'INFO': 20, 'DEBUG': 10, 'NOTSET': 0})
        root = logging.RootLogger(logging.WARNING)
        logging.root = root
        logging.Logger.root = root
        logging.Logger.manager = logging.Manager(root)
        logging._handlers.clear()
        logging.lastResort = logging._defaultLastResort
        logging.raiseExceptions = True
        logging._loggerClass = logging.Logger
        logging.setLogRecordFactory(logging.LogRecord)
    finally:
        logging._releaseLock()
    st.tick = 0
    st.bufs = {}
    st.order = []
    st.handlers = {}
    st.filters = {}
    st.adapters = {}
    st.stderr = io.StringIO()
    sys.stderr = st.stderr


def fake_time(st):
    def t():
        v = T0 + 0.125 * st.tick
        st.tick += 1
        return v
    return t


def fake_find_caller(self, stack_info=False, stacklevel=1):
    sinfo = None
    if stack_info:
        sinfo = 'Stack (most recent call last):\n  File "/src/app.py", line 7, in main'
    return ('/src/app.py', 7 + stacklevel - 1, 'main', sinfo)


def norm_stderr(text):
    out = []
    lines = text.split('\n')
    i = 0
    while i < len(lines):
        ln = lines[i]
        if ln == '--- Logging error ---':
            out.append(ln)
            j = i + 1
            block = []
            while j < len(lines) and lines[j] != 'Call stack:':
                block.append(lines[j])
                j += 1
            # the exception line(s): after the frame lines of the last
            # traceback, which drops any chained context before it
            k = 0
            for t, bl in enumerate(block):
                if bl.startswith('Traceback (most recent call last):'):
                    k = t
            if block and block[k].startswith('Traceback'):
                k += 1
                while k < len(block) and block[k].startswith('  '):
                    k += 1
            out.extend(block[k:])
            out.append('Call stack:')
            j += 1
            while j < len(lines) and not lines[j].startswith('Message: '):
                j += 1
            out.append('Logged from file app.py, line 7')
            i = j
            continue
        out.append(ln)
        i += 1
    return '\n'.join(out)


def lg(name):
    return logging.getLogger(name if name else None)


def target(st, t):
    if t.startswith('H:'):
        return st.handlers[t[2:]]
    return lg(t[2:])


def run_scenario(ops):
    st = State()
    out = []
    reset_logging(st)
    saved_time = time.time
    saved_fc = logging.Logger.findCaller
    time.time = fake_time(st)
    logging.Logger.findCaller = fake_find_caller
    try:
        for op in ops:
            try:
                run_op(st, op, out)
            except Exception as e:
                out.append(err(e))
        for hid in st.order:
            out.append('%s=%r' % (hid, st.bufs[hid].getvalue()))
        out.append('stderr=%r' % norm_stderr(st.stderr.getvalue()))
    finally:
        time.time = saved_time
        logging.Logger.findCaller = saved_fc
        sys.stderr = sys.__stderr__
        for h in list(st.handlers.values()):
            try:
                h.close()
            except Exception:
                pass
    return '\n'.join(out)


def deny_filter(param):
    return lambda r: param not in r.getMessage()


def tag_filter(param):
    def f(r):
        r.tag = param
        return True
    return f


def repl_filter(param):
    def f(r):
        r = copy.copy(r)
        r.msg = param + r.msg
        return r
    return f


def kw_of(st, kw):
    k = {}
    if 'exc' in kw:
        e = kw['exc']
        if e == 'true':
            k['exc_info'] = True
        else:
            cls = EXC_CLASSES[e[0]]
            x = cls(e[1])
            k['exc_info'] = x
    if 'extra' in kw:
        k['extra'] = kw['extra']
    if 'stack' in kw:
        k['stack_info'] = kw['stack']
    if 'stacklevel' in kw:
        k['stacklevel'] = kw['stacklevel']
    return k


def call_log(st, obj, method, level, msg, args, kw):
    k = kw_of(st, kw)
    if kw.get('cur'):
        try:
            raise ValueError('boom')
        except ValueError as e:
            e.__traceback__ = None
            if method == 'log':
                obj.log(level, msg, *args, **k)
            else:
                getattr(obj, method)(msg, *args, **k)
        return
    if method == 'log':
        obj.log(level, msg, *args, **k)
    else:
        getattr(obj, method)(msg, *args, **k)


def run_op(st, op, out):
    o = op[0]
    if o == 'sh':
        buf = io.StringIO()
        h = logging.StreamHandler(buf)
        h.setLevel(op[2])
        st.bufs[op[1]] = buf
        st.order.append(op[1])
        st.handlers[op[1]] = h
    elif o == 'nh':
        st.handlers[op[1]] = logging.NullHandler()
    elif o == 'fmt':
        f = logging.Formatter(op[2], op[3], op[4])
        f.converter = time.gmtime
        st.handlers[op[1]].setFormatter(f)
    elif o == 'term':
        st.handlers[op[1]].terminator = op[2]
    elif o == 'add':
        lg(op[1]).addHandler(st.handlers[op[2]])
    elif o == 'rm':
        lg(op[1]).removeHandler(st.handlers[op[2]])
    elif o == 'lvl':
        lg(op[1]).setLevel(op[2])
    elif o == 'hlvl':
        st.handlers[op[1]].setLevel(op[2])
    elif o == 'prop':
        lg(op[1]).propagate = op[2]
    elif o == 'dis':
        lg(op[1]).disabled = op[2]
    elif o == 'log':
        call_log(st, lg(op[1]), op[2], op[3], op[4], op[5], op[6])
    elif o == 'mod':
        fn = getattr(logging, op[1])
        if op[1] == 'log':
            fn(op[2], op[3], *op[4])
        else:
            fn(op[3], *op[4])
    elif o == 'q':
        q = op[1]
        if q == 'en':
            out.append(repr(lg(op[2]).isEnabledFor(op[3])))
        elif q == 'eff':
            out.append(repr(lg(op[2]).getEffectiveLevel()))
        elif q == 'has':
            out.append(repr(lg(op[2]).hasHandlers()))
        elif q == 'repr':
            out.append(repr(lg(op[2])))
        elif q == 'hrepr':
            out.append(repr(st.handlers[op[2]]))
        elif q == 'kids':
            out.append(repr(sorted(c.name for c in lg(op[2]).getChildren())))
        elif q == 'parent':
            p = lg(op[2]).parent
            out.append(repr(p.name if p else None))
        elif q == 'lname':
            out.append(repr(logging.getLevelName(op[2])))
        elif q == 'names':
            out.append(repr(sorted(logging.getHandlerNames())))
        elif q == 'byname':
            h = logging.getHandlerByName(op[2])
            hid = None
            for k, v in st.handlers.items():
                if v is h:
                    hid = k
            out.append(repr(hid))
        elif q == 'mapping':
            out.append(repr(sorted(logging.getLevelNamesMapping().items())))
        elif q == 'child':
            out.append(repr(lg(op[2]).getChild(op[3]).name))
        elif q == 'dict':
            d = logging.Logger.manager.loggerDict
            out.append(repr([(k, type(v).__name__) for k, v in d.items()]))
    elif o == 'filt':
        kind, param = op[3], op[4]
        if kind == 'name':
            f = logging.Filter(param)
        elif kind == 'deny':
            f = deny_filter(param)
        elif kind == 'tag':
            f = tag_filter(param)
        else:
            f = repl_filter(param)
        st.filters[op[1]] = f
        target(st, op[2]).addFilter(f)
    elif o == 'unfilt':
        target(st, op[2]).removeFilter(st.filters[op[1]])
    elif o == 'disable':
        logging.disable(op[1])
    elif o == 'addlvl':
        logging.addLevelName(op[1], op[2])
    elif o == 'basic':
        cfg = dict(op[1])
        if 'stream' in cfg:
            buf = io.StringIO()
            st.bufs[cfg['stream']] = buf
            st.order.append(cfg['stream'])
            cfg['stream'] = buf
        if 'handlers' in cfg:
            cfg['handlers'] = [st.handlers[h] for h in cfg['handlers']]
        logging.basicConfig(**cfg)
    elif o == 'adapter':
        st.adapters[op[1]] = logging.LoggerAdapter(lg(op[2]), op[3])
    elif o == 'alog':
        call_log(st, st.adapters[op[1]], op[2], op[3], op[4], op[5], op[6])
    elif o == 'arepr':
        out.append(repr(st.adapters[op[1]]))
    elif o == 'noresort':
        logging.lastResort = None
    elif o == 'raise':
        logging.raiseExceptions = op[1]
    elif o == 'hname':
        st.handlers[op[1]].name = op[2]
    elif o == 'close':
        st.handlers[op[1]].close()
    elif o == 'mkrec':
        r = logging.makeLogRecord(op[1])
        out.append(repr(r))
        out.append(r.getMessage())
    elif o == 'chk':
        out.append(repr(logging._checkLevel(op[1])))
    elif o == 'shutdown':
        logging.shutdown(logging._handlerList[:])
    else:
        raise AssertionError(op)


NAMES = ['', 'a', 'a.b', 'a.b.c', 'a.bc', 'x', 'x.y.z', 'root']
LEVELS = [0, 10, 20, 30, 40, 50, 15, 'INFO', 'DEBUG', 'ERROR']
METHODS = ['debug', 'info', 'warning', 'error', 'critical', 'exception',
           'log', 'fatal', 'warn']
MSGS = [('hello', []), ('value %d', [5]), ('%s and %r', ['a', 'b']),
        ('pct %(k)s', [{'k': 'v'}]), ('bad %d', ['x']), ('two %s', []),
        ('%s', [1, 2]), ('caf\u00e9 %s', ['\u65e5']), ('float %.2f', [2.675]),
        ('%(missing)s', [{'k': 1}]), ('none %s', [None])]
FORMATS = [('%(levelname)s:%(name)s:%(message)s', None, '%'),
           ('{levelname}|{name}|{message}', None, '{'),
           ('${levelname} ${message}', None, '$'),
           ('%(asctime)s %(message)s', None, '%'),
           ('%(asctime)s %(message)s', '%H:%M:%S', '%'),
           ('%(name)s %(lineno)d %(funcName)s %(filename)s %(module)s: %(message)s', None, '%'),
           ('%(message)s tag=%(tag)s', None, '%'),
           ('{message} {user}', None, '{'),
           ('%(msecs)03d %(created)f %(message)s', None, '%'),
           ('%(threadName)s %(processName)s %(message)s', None, '%')]


def rand_kw():
    kw = {}
    r = rnd.random()
    if r < 0.1:
        kw['exc'] = [rnd.choice(['ValueError', 'RuntimeError']), 'oops']
    elif r < 0.15:
        kw['exc'] = 'true'
    elif r < 0.2:
        kw['cur'] = True
    if rnd.random() < 0.15:
        kw['extra'] = rnd.choice([{'user': 'bob'}, {'tag': 'T'},
                                  {'message': 'x'}, {'name': 'n'},
                                  {'user': 'al', 'ip': '1.2.3.4'}])
    if rnd.random() < 0.05:
        kw['stack'] = True
    return kw


def rand_scenario():
    ops = []
    nh = rnd.randint(1, 3)
    for i in range(nh):
        hid = 'h%d' % (i + 1)
        ops.append(['sh', hid, rnd.choice([0, 0, 10, 20, 30])])
        f = rnd.choice(FORMATS)
        ops.append(['fmt', hid, f[0], f[1], f[2]])
        ops.append(['add', rnd.choice(NAMES), hid])
    nfilt = 0
    for _ in range(rnd.randint(3, 14)):
        r = rnd.random()
        if r < 0.45:
            m, a = rnd.choice(MSGS)
            meth = rnd.choice(METHODS)
            ops.append(['log', rnd.choice(NAMES), meth,
                        rnd.choice([10, 20, 30, 40, 50, 5, 35]), m, a,
                        rand_kw()])
        elif r < 0.55:
            ops.append(['lvl', rnd.choice(NAMES), rnd.choice(LEVELS)])
        elif r < 0.6:
            ops.append(['hlvl', 'h%d' % rnd.randint(1, nh),
                        rnd.choice(LEVELS)])
        elif r < 0.65:
            ops.append(['prop', rnd.choice(NAMES), rnd.random() < 0.5])
        elif r < 0.68:
            ops.append(['dis', rnd.choice(NAMES), rnd.random() < 0.5])
        elif r < 0.73:
            nfilt += 1
            t = rnd.choice(['L:' + rnd.choice(NAMES),
                            'H:h%d' % rnd.randint(1, nh)])
            kind = rnd.choice(['name', 'deny', 'tag', 'repl'])
            param = {'name': rnd.choice(['a', 'a.b', 'x', '', 'ab']),
                     'deny': rnd.choice(['5', 'hello', 'a']),
                     'tag': 'T%d' % nfilt,
                     'repl': '>> '}[kind]
            ops.append(['filt', 'f%d' % nfilt, t, kind, param])
        elif r < 0.75 and nfilt:
            f = rnd.randint(1, nfilt)
            for op in ops:
                if op[0] == 'filt' and op[1] == 'f%d' % f:
                    ops.append(['unfilt', op[1], op[2]])
                    break
        elif r < 0.78:
            ops.append(['disable', rnd.choice([0, 10, 20, 30, 50])])
        elif r < 0.85:
            q = rnd.choice(['en', 'eff', 'has', 'repr', 'kids', 'parent',
                            'child', 'dict'])
            if q == 'en':
                ops.append(['q', q, rnd.choice(NAMES),
                            rnd.choice([10, 20, 30, 40])])
            elif q == 'child':
                ops.append(['q', q, rnd.choice(NAMES), rnd.choice(['b', 'z.w'])])
            elif q == 'dict':
                ops.append(['q', q])
            else:
                ops.append(['q', q, rnd.choice(NAMES)])
        elif r < 0.88:
            ops.append(['adapter', 'ad', rnd.choice(NAMES),
                        rnd.choice([None, {'user': 'adp'}, {'tag': 'A'}])])
            m, a = rnd.choice(MSGS)
            ops.append(['alog', 'ad', rnd.choice(['info', 'warning',
                                                  'error', 'exception',
                                                  'log']),
                        rnd.choice([20, 40]), m, a, rand_kw()])
        elif r < 0.9:
            ops.append(['q', 'hrepr', 'h%d' % rnd.randint(1, nh)])
        elif r < 0.93:
            m, a = rnd.choice(MSGS)
            ops.append(['mod', rnd.choice(['warning', 'error', 'info',
                                           'critical', 'log']),
                        rnd.choice([20, 40]), m, a])
        else:
            ops.append(['rm', rnd.choice(NAMES), 'h%d' % rnd.randint(1, nh)])
    return ops


FIXED_SCENARIOS = [
    # lastResort and the no-handler warning
    [['log', 'a', 'warning', 0, 'to stderr %s', [1], {}],
     ['log', 'a', 'info', 0, 'dropped', [], {}],
     ['noresort'], ['log', 'a', 'error', 0, 'nowhere', [], {}],
     ['log', 'b', 'error', 0, 'nowhere again', [], {}]],
    # handleError output
    [['sh', 'h1', 0], ['add', 'a', 'h1'],
     ['log', 'a', 'error', 0, 'bad %d', ['x'], {}],
     ['log', 'a', 'error', 0, '%s %s', [1], {}],
     ['log', 'a', 'error', 0, 'map %(k)s', [{'j': 1}], {}],
     ['log', 'a', 'error', 0, 'ok %s', [{'k': 1}], {}],
     ['raise', False], ['log', 'a', 'error', 0, 'silent %d', ['x'], {}]],
    # placeholders and parent fixup
    [['q', 'parent', 'a.b.c'], ['q', 'dict'], ['q', 'parent', 'a'],
     ['q', 'parent', 'a.b.c'], ['q', 'parent', 'a.b'], ['q', 'dict'],
     ['q', 'kids', 'a'], ['q', 'kids', ''], ['q', 'kids', 'a.b'],
     ['q', 'parent', 'a.bc'], ['q', 'parent', 'a.b.c.d'],
     ['q', 'child', '', 'q'], ['q', 'child', 'a', 'b.c'],
     ['q', 'repr', ''], ['q', 'repr', 'a.b'], ['q', 'repr', 'root']],
    # levels
    [['q', 'lname', 10], ['q', 'lname', 'INFO'], ['q', 'lname', 'WARN'],
     ['q', 'lname', 33], ['q', 'lname', 'NOPE'], ['addlvl', 33, 'NOTICE'],
     ['q', 'lname', 33], ['q', 'lname', 'NOTICE'], ['addlvl', 20, 'INF'],
     ['q', 'lname', 20], ['q', 'lname', 'INFO'], ['q', 'mapping'],
     ['chk', 15], ['chk', 'ERROR'], ['chk', 'error'], ['chk', 'NOTICE'],
     ['lvl', 'a', 'BOGUS'], ['lvl', 'a', 'NOTICE'], ['q', 'eff', 'a'],
     ['q', 'repr', 'a'], ['q', 'eff', 'a.b']],
    # handler names and reprs
    [['sh', 'h1', 0], ['sh', 'h2', 25], ['nh', 'h3'], ['hname', 'h1', 'one'],
     ['hname', 'h2', 'two'], ['q', 'names'], ['q', 'byname', 'one'],
     ['q', 'byname', 'zzz'], ['hname', 'h1', 'uno'], ['q', 'names'],
     ['q', 'hrepr', 'h1'], ['q', 'hrepr', 'h2'], ['q', 'hrepr', 'h3'],
     ['close', 'h2'], ['q', 'names'], ['hname', 'h3', 'null'],
     ['q', 'names'], ['q', 'byname', 'null']],
    # basicConfig variants
    [['basic', {'stream': 'b1', 'level': 'INFO',
                'format': '%(levelname)s %(message)s'}],
     ['mod', 'info', 0, 'basic %s', ['ok']],
     ['basic', {'stream': 'b2'}], ['mod', 'warning', 0, 'second', []],
     ['basic', {'stream': 'b3', 'force': True, 'style': '{',
                'format': '{name}:{message}'}],
     ['mod', 'error', 0, 'forced', []], ['q', 'eff', '']],
    [['basic', {'style': 'x'}], ['basic', {'stream': 'b1',
                                            'filename': 'f.log'}],
     ['sh', 'h1', 0], ['basic', {'handlers': ['h1'], 'stream': 'b2'}],
     ['basic', {'format': '%(message)', 'stream': 'b3'}],
     ['basic', {'handlers': ['h1'], 'level': 10}],
     ['mod', 'debug', 0, 'via h1', []]],
    [['mod', 'warning', 0, 'auto basicConfig %s', ['x']],
     ['mod', 'info', 0, 'below', []], ['mod', 'log', 45, 'lvl %d', [45]],
     ['q', 'has', '']],
    # extra and adapters
    [['sh', 'h1', 0], ['fmt', 'h1', '%(message)s|%(user)s', None, '%'],
     ['add', 'a', 'h1'],
     ['log', 'a', 'info', 0, 'x', [], {'extra': {'user': 'u1'}}],
     ['log', 'a', 'warning', 0, 'x', [], {'extra': {'message': 'm'}}],
     ['log', 'a', 'warning', 0, 'x', [], {'extra': {'asctime': 'm'}}],
     ['log', 'a', 'warning', 0, 'x', [], {'extra': {'lineno': 3}}],
     ['log', 'a', 'warning', 0, 'no user', [], {}],
     ['adapter', 'ad', 'a', {'user': 'adp'}],
     ['alog', 'ad', 'warning', 0, 'adapted %s', [1], {'extra': {'user': 'lost'}}],
     ['arepr', 'ad'], ['adapter', 'an', 'a', None],
     ['alog', 'an', 'error', 0, 'none extra', [], {}]],
    # exceptions and stack info
    [['sh', 'h1', 0], ['add', '', 'h1'],
     ['log', 'a', 'exception', 0, 'outside', [], {}],
     ['log', 'a', 'exception', 0, 'inside', [], {'cur': True}],
     ['log', 'a', 'error', 0, 'given', [], {'exc': ['RuntimeError', 'rt']}],
     ['log', 'a', 'error', 0, 'empty', [], {'exc': ['ValueError', '']}],
     ['log', 'a', 'error', 0, 'stack', [], {'stack': True}],
     ['log', 'a', 'error', 0, 'both', [], {'stack': True, 'cur': True}],
     ['log', 'a', 'warning', 0, 'level2', [], {'stacklevel': 2}]],
    # filters
    [['sh', 'h1', 0], ['sh', 'h2', 0], ['add', 'a', 'h1'], ['add', 'a', 'h2'],
     ['filt', 'f1', 'H:h1', 'repl', '>> '],
     ['filt', 'f2', 'L:a', 'tag', 'T'],
     ['fmt', 'h2', '%(message)s %(tag)s', None, '%'],
     ['log', 'a', 'info', 20, 'hi', [], {}],
     ['log', 'a', 'warning', 20, 'hi %s', ['there'], {}],
     ['filt', 'f3', 'H:h2', 'deny', 'there'],
     ['log', 'a', 'warning', 20, 'hi %s', ['there'], {}],
     ['log', 'a', 'warning', 20, 'hi %s', ['you'], {}],
     ['unfilt', 'f1', 'H:h1'], ['log', 'a', 'error', 20, 'plain', [], {}],
     ['filt', 'f4', 'L:a', 'name', 'a.b'],
     ['log', 'a', 'error', 20, 'blocked', [], {}],
     ['log', 'a.b', 'error', 20, 'passes', [], {}]],
    # makeLogRecord
    [['mkrec', {'msg': 'm %(a)s', 'args': {'a': 'x'}, 'levelno': 20,
                'name': 'n'}],
     ['mkrec', {'msg': 'only', 'name': 'o', 'levelno': 0}],
     ['mkrec', {'name': 'q', 'levelno': 5, 'lineno': 5,
                'pathname': '/p/q.py', 'extra_attr': 1}]],
    # disable and cache
    [['sh', 'h1', 0], ['add', '', 'h1'], ['lvl', '', 10],
     ['q', 'en', 'a', 10], ['disable', 20], ['q', 'en', 'a', 10],
     ['q', 'en', 'a', 20], ['q', 'en', 'a', 30],
     ['log', 'a', 'info', 0, 'off', [], {}],
     ['log', 'a', 'warning', 0, 'on', [], {}], ['disable', 0],
     ['log', 'a', 'info', 0, 'back', [], {}], ['disable', 'CRITICAL'],
     ['log', 'a', 'critical', 0, 'gone', [], {}],
     ['dis', 'a', True], ['disable', 0], ['q', 'en', 'a', 50],
     ['log', 'a', 'critical', 0, 'disabled logger', [], {}]],
    # terminator and shutdown
    [['sh', 'h1', 0], ['term', 'h1', ' | '], ['add', 'a', 'h1'],
     ['log', 'a', 'warning', 0, 'one', [], {}],
     ['log', 'a', 'warning', 0, 'two', [], {}], ['shutdown'],
     ['log', 'a', 'warning', 0, 'after shutdown', [], {}]],
]


def gen_scn():
    cases = []
    for ops in FIXED_SCENARIOS:
        cases.append(({'ops': ops}, run_scenario(ops)))
    for _ in range(700):
        ops = rand_scenario()
        cases.append(({'ops': ops}, run_scenario(ops)))
    return cases


# ---------------------------------------------------------------- output

def lit(s):
    out = []
    chunk = ''
    for ch in s:
        o = ord(ch)
        if 32 <= o < 127 and ch != "'":
            chunk += ch
            if len(chunk) > 200:
                out.append("'" + chunk + "'")
                chunk = ''
        else:
            if chunk:
                out.append("'" + chunk + "'")
                chunk = ''
            if ch == "'":
                out.append("''''")
            elif o < 128:
                out.append('#%d' % o)
            else:
                for b in ch.encode('utf-8'):
                    out.append('#%d' % b)
    if chunk:
        out.append("'" + chunk + "'")
    if not out:
        return "''"
    rows = []
    cur = []
    width = 0
    for part in out:
        if cur and width + len(part) > 100:
            rows.append('+'.join(cur))
            cur = []
            width = 0
        cur.append(part)
        width += len(part) + 1
    rows.append('+'.join(cur))
    return '+\n      '.join(rows)


def main():
    # Logger.warn's DeprecationWarning is not part of the port
    warnings.simplefilter('ignore', DeprecationWarning)
    groups = [('pct', gen_pct()), ('fmt', gen_fmt()), ('val', gen_val()),
              ('scn', gen_scn())]
    entries = []
    for g, cases in groups:
        for case, res in cases:
            entries.append(g + '\x01' +
                           json.dumps(case, ensure_ascii=False) + '\x01' + res)
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/logging_goldens.py from CPython %s '
                'Lib/logging/__init__.py. Do not edit. }\n'
                % sys.version.split()[0])
        f.write('const\n  LogGoldenCount = %d;\n' % len(entries))
        f.write('  LogGoldens: array[0..%d] of string = (\n'
                % (len(entries) - 1))
        f.write(',\n'.join('    ' + lit(e) for e in entries))
        f.write('\n  );\n')
    print('wrote', len(entries), 'cases', file=sys.__stderr__)


if __name__ == '__main__':
    main()
