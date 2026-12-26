"""Generate CPython 3.12 goldens for the LoggingConfig unit.

Writes units/fpc/LoggingConfig/logging_config_goldens.inc. Run with the
CPython 3.12.13 interpreter:

    TZ=UTC python3.12 -I src/logging_config_goldens.py

Each case is a scripted session (see run_op): loggers made before the
configuration, logging.config.dictConfig of random and hand-written
configurations (formatters, filters, handlers of every handlers.py and
logging kind, '()' factories, '.' properties, ext:// and cfg://
references, incremental updates, MemoryHandler targets that are
configured later, QueueHandler with its listener), fileConfig of
random and hand-written ini files, then log calls and dumps of the
logger tree. Results are compared on the session output: dumps, the
captured sys.stdout/sys.stderr, files written and errors as
"E:<class>:<str>" followed by " <- <class>:<str>" for each __cause__.
Paths under the session directory are written "@D@" in the cases and
"<D>" in the results.

The module "cfgtest" (factories and classes the configurations name)
is installed in sys.modules; the Pascal test registers the same names.
"""

import copy
import io
import json
import logging
import logging.config
import logging.handlers
import os
import queue
import random
import shutil
import sys
import tempfile
import time
import types

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import logging_goldens as lgg  # noqa: E402

assert sys.version_info[:2] == (3, 12), sys.version

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..",
                   "units", "fpc", "LoggingConfig",
                   "logging_config_goldens.inc")
rnd = random.Random(20261224)


# ------------------------------------------------------------ cfgtest

cfgtest = types.ModuleType('cfgtest')


def fmt_factory(fmt=None, prefix=''):
    return logging.Formatter(prefix + (fmt or '%(message)s'))


class TagFilter(logging.Filter):
    def __init__(self, tag='T'):
        super().__init__()
        self.tag = tag

    def filter(self, record):
        record.tag = self.tag
        return True


def make_handler(prefix=''):
    h = logging.StreamHandler(sys.stdout)
    h.setFormatter(logging.Formatter(prefix + '%(message)s'))
    return h


class OldHandler(logging.StreamHandler):
    def __init__(self, strm=None):
        super().__init__(strm)


def make_queue():
    return queue.Queue()


cfgtest.fmt_factory = fmt_factory
cfgtest.TagFilter = TagFilter
cfgtest.make_handler = make_handler
cfgtest.OldHandler = OldHandler
cfgtest.make_queue = make_queue
cfgtest.LIMIT = 3
sys.modules['cfgtest'] = cfgtest


# ------------------------------------------------------------ harness

def err_chain(e):
    s = lgg.err(e)
    c = e.__cause__
    while c is not None:
        s += ' <- %s:%s' % (type(c).__name__, c)
        c = c.__cause__
    return s


def subst(v, d):
    if isinstance(v, str):
        return v.replace('@D@', d)
    if isinstance(v, list):
        return [subst(x, d) for x in v]
    if isinstance(v, dict):
        return {k: subst(x, d) for k, x in v.items()}
    return v


def dump():
    root = logging.root
    out = []
    names = ['root'] + sorted(root.manager.loggerDict)
    for name in names:
        lg = root if name == 'root' else root.manager.loggerDict[name]
        if isinstance(lg, logging.PlaceHolder):
            out.append(name + ':ph')
            continue
        out.append('%s:%d:%s:%s:[%s]:%d' % (
            name, lg.level, bool(lg.propagate), bool(lg.disabled),
            ','.join(repr(h) + h_extra(h) for h in lg.handlers),
            len(lg.filters)))
    return 'D:' + ' | '.join(out)


def h_extra(h):
    s = '/' + str(h.name)
    if h.formatter is not None:
        f = h.formatter
        s += '/f=%r' % f._fmt
        if f.datefmt:
            s += ',d=%r' % f.datefmt
    s += '/nf=%d' % len(h.filters)
    if isinstance(h, logging.handlers.MemoryHandler):
        s += '/t=%s,c=%d,l=%d' % (h.target.name if h.target else None,
                                  h.capacity, h.flushLevel)
    if isinstance(h, logging.handlers.QueueHandler):
        L = h.listener
        if L is not None:
            s += '/L=%s,%s' % (','.join(str(x.name) for x in L.handlers),
                               L.respect_handler_level)
    if isinstance(h, logging.StreamHandler):
        s += '/term=%r' % h.terminator
    return s


class State:
    pass


def run_op(st, op, out):
    k = op[0]
    if k == 'pre':
        for name in op[1]:
            lg = logging.getLogger(name)
            if op[2]:
                h = logging.StreamHandler(sys.stdout)
                h.name = 'pre_' + name
                lg.addHandler(h)
                lg.setLevel(op[2])
    elif k == 'dict':
        logging.config.dictConfig(subst(copy.deepcopy(op[1]), st.dir))
        out.append('OK')
    elif k == 'file':
        path = os.path.join(st.dir, 'log.ini')
        with open(path, 'w', encoding='utf-8', newline='') as f:
            f.write(subst(op[1], st.dir))
        kw = {}
        if op[2] is not None:
            kw['disable_existing_loggers'] = op[2]
        if op[3] is not None:
            kw['defaults'] = subst(op[3], st.dir)
        logging.config.fileConfig(path, **kw)
        out.append('OK')
    elif k == 'fileerr':
        name = os.path.join(st.dir, op[1])
        if op[1] == 'empty.ini':
            open(name, 'w').close()
        logging.config.fileConfig(name)
    elif k == 'log':
        _, name, lvl, msg, args = op
        lg = logging.getLogger(None if name == 'root' else name)
        lg.log(lvl, msg, *args)
    elif k == 'dump':
        out.append(dump())
    elif k == 'lstart':
        logging.getHandlerByName(op[1]).listener.start()
    elif k == 'lstop':
        logging.getHandlerByName(op[1]).listener.stop()
    elif k == 'valid':
        out.append('V:%s' % logging.config.valid_ident(op[1]))
    else:
        raise AssertionError(op)


def listing(d):
    items = []
    for name in sorted(os.listdir(d)):
        if name == 'log.ini':
            continue
        with open(os.path.join(d, name), 'rb') as f:
            items.append('%s=%r' % (name, f.read().decode('utf-8')))
    return 'LS:' + ';'.join(items)


def run_session(ops):
    st = State()
    lgg.reset_logging(st)
    st.dir = tempfile.mkdtemp(prefix='lcg')
    stdout = io.StringIO()
    sys.stdout = stdout
    saved_time = time.time
    saved_fc = logging.Logger.findCaller
    time.time = lgg.fake_time(st)
    logging.Logger.findCaller = lgg.fake_find_caller
    out = []
    try:
        for op in ops:
            try:
                run_op(st, op, out)
            except Exception as e:
                out.append(err_chain(e))
        logging.shutdown()
        out.append('stdout=%r' % stdout.getvalue())
        out.append(listing(st.dir))
        out.append('stderr=%r' % lgg.norm_stderr(st.stderr.getvalue()))
    finally:
        time.time = saved_time
        logging.Logger.findCaller = saved_fc
        sys.stdout = sys.__stdout__
        sys.stderr = sys.__stderr__
        logging.config._clearExistingHandlers()
        shutil.rmtree(st.dir)
    return '\n'.join(out).replace(st.dir, '<D>')


# ------------------------------------------------------------ dictConfig

LOGGERS = ['a', 'a.b', 'a.b.c', 'b', 'c.d', 'x']
LEVELS = [10, 20, 30, 40, 50, 'DEBUG', 'INFO', 'WARNING', 'ERROR', 'NOTSET',
          'CRITICAL', 25]
FMTS = ['%(message)s', '%(levelname)s:%(name)s:%(message)s',
        '{levelname}|{message}', '$levelname $message',
        '%(asctime)s %(message)s', '%(message)s [%(tag)s]']


def rand_formatter():
    r = rnd.random()
    if r < 0.15:
        return {'()': 'cfgtest.fmt_factory',
                'format': rnd.choice(['%(message)s', '%(name)s %(message)s']),
                'prefix': rnd.choice(['>', '* '])}
    f = rnd.choice(FMTS)
    style = {'{': '{', '$': '$'}.get(f[0], '%')
    d = {'format': f}
    if style != '%' or rnd.random() < 0.3:
        d['style'] = style
    if rnd.random() < 0.2:
        d['datefmt'] = rnd.choice(['%H:%M', '%Y'])
    if rnd.random() < 0.1:
        d['validate'] = rnd.choice([True, False])
    if rnd.random() < 0.1 and style == '%':
        d['defaults'] = {'tag': 'dflt'}
    if rnd.random() < 0.1:
        d['class'] = 'logging.Formatter'
    return d


def rand_filter():
    if rnd.random() < 0.5:
        return {'()': 'cfgtest.TagFilter', 'tag': rnd.choice(['T1', 'T2'])}
    return {'name': rnd.choice(['', 'a', 'a.b', 'b'])}


def rand_handler(fnames, flnames, hnames, idx):
    kind = rnd.choice(['stream', 'stream', 'stream', 'file', 'null', 'rot',
                       'mem', 'queue', 'custom', 'old'])
    d = {}
    if kind == 'stream':
        d['class'] = 'logging.StreamHandler'
        r = rnd.random()
        if r < 0.6:
            d['stream'] = 'ext://sys.stdout'
        elif r < 0.85:
            d['stream'] = 'ext://sys.stderr'
    elif kind == 'file':
        d['class'] = 'logging.FileHandler'
        d['filename'] = '@D@/f%d.log' % idx
        if rnd.random() < 0.3:
            d['mode'] = 'w'
        if rnd.random() < 0.3:
            d['delay'] = True
    elif kind == 'null':
        d['class'] = 'logging.NullHandler'
    elif kind == 'rot':
        d['class'] = 'logging.handlers.RotatingFileHandler'
        d['filename'] = '@D@/r%d.log' % idx
        d['maxBytes'] = rnd.choice([0, 40, 100])
        d['backupCount'] = rnd.choice([0, 1, 2])
    elif kind == 'mem':
        d['class'] = 'logging.handlers.MemoryHandler'
        d['capacity'] = rnd.choice([1, 2, 5])
        if rnd.random() < 0.6:
            d['flushLevel'] = rnd.choice(['ERROR', 'WARNING', 40, 50])
        if hnames and rnd.random() < 0.8:
            d['target'] = rnd.choice(hnames)
    elif kind == 'queue':
        d['class'] = 'logging.handlers.QueueHandler'
        if hnames and rnd.random() < 0.8:
            d['handlers'] = rnd.sample(hnames, min(len(hnames),
                                                   rnd.randint(1, 2)))
        if rnd.random() < 0.3:
            d['respect_handler_level'] = True
        if rnd.random() < 0.2:
            d['queue'] = rnd.choice(['cfgtest.make_queue',
                                     {'()': 'queue.Queue'}])
    elif kind == 'custom':
        d['()'] = 'cfgtest.make_handler'
        d['prefix'] = rnd.choice(['c>', 'c|'])
    else:
        d['class'] = 'cfgtest.OldHandler'
        d['stream'] = 'ext://sys.stdout'
    if fnames and rnd.random() < 0.6 and kind != 'custom':
        d['formatter'] = rnd.choice(fnames)
    if rnd.random() < 0.4:
        d['level'] = rnd.choice(LEVELS)
    if flnames and rnd.random() < 0.3:
        d['filters'] = rnd.sample(flnames, 1)
    if rnd.random() < 0.1 and kind in ('stream', 'old'):
        d['.'] = {'terminator': rnd.choice(['!\n', '\n\n'])}
    return d


def mutate(cfg):
    """Inject one error the configurator must report."""
    r = rnd.randint(0, 14)
    hs = cfg.get('handlers', {})
    if r == 0:
        del cfg['version']
    elif r == 1:
        cfg['version'] = rnd.choice([2, '1'])
    elif r == 2 and hs:
        h = hs[rnd.choice(list(hs))]
        h['formatter'] = 'nofmt'
    elif r == 3 and hs:
        h = hs[rnd.choice(list(hs))]
        h.pop('()', None)
        h['class'] = rnd.choice(['logging.NoSuchHandler', 'nosuchmod.X',
                                 'sys.nothing', 'cfgtest.Nope',
                                 'logging.handlers.Nope'])
    elif r == 4 and hs:
        h = hs[rnd.choice(list(hs))]
        h['level'] = rnd.choice(['LOUD', 3.5, [1]])
    elif r == 5 and hs:
        h = hs[rnd.choice(list(hs))]
        if 'class' in h:
            h['foo'] = 1
    elif r == 6:
        cfg.setdefault('loggers', {})['a'] = {'handlers': ['nohandler']}
    elif r == 7:
        cfg.setdefault('loggers', {})['b'] = {'filters': ['nofilter']}
    elif r == 8:
        cfg.setdefault('loggers', {})['b'] = {'level': 'NOPE'}
    elif r == 9:
        cfg.setdefault('formatters', {})['bad'] = {'format': '%(message)s',
                                                   'style': '?'}
    elif r == 10:
        cfg.setdefault('formatters', {})['bad'] = {'format': '%(nope)q',
                                                   'validate': True}
    elif r == 11 and hs:
        h = hs[rnd.choice(list(hs))]
        h.pop('()', None)
        h.pop('class', None)
    elif r == 12:
        cfg.setdefault('handlers', {})['zz'] = {
            'class': 'logging.handlers.MemoryHandler', 'capacity': 2,
            'target': 'missing'}
    elif r == 13:
        cfg.setdefault('handlers', {})['zz'] = {
            'class': 'logging.FileHandler'}
    else:
        cfg.setdefault('handlers', {})['zz'] = {
            'class': 'logging.StreamHandler',
            'stream': rnd.choice(['cfg://nothere', 'cfg://handlers[',
                                  'ext://sys.nope', 'cfg://handlers.zz.x'])}


def rand_dict_config():
    cfg = {'version': 1}
    if rnd.random() < 0.5:
        cfg['disable_existing_loggers'] = rnd.choice([True, False])
    fnames = []
    if rnd.random() < 0.8:
        fs = {}
        for i in range(rnd.randint(1, 3)):
            fs['f%d' % i] = rand_formatter()
        cfg['formatters'] = fs
        fnames = list(fs)
    flnames = []
    if rnd.random() < 0.4:
        fl = {}
        for i in range(rnd.randint(1, 2)):
            fl['fl%d' % i] = rand_filter()
        cfg['filters'] = fl
        flnames = list(fl)
    hs = {}
    names = []
    for i in range(rnd.randint(1, 4)):
        n = rnd.choice(['h', 'k', 'm', 'z']) + str(i)
        hs[n] = rand_handler(fnames, flnames, names + [rnd.choice(
            ['h0', 'k0', 'm0', 'z0'])] if rnd.random() < 0.2 else names, i)
        names.append(n)
    cfg['handlers'] = hs
    if rnd.random() < 0.8:
        lgs = {}
        for name in rnd.sample(LOGGERS, rnd.randint(1, 3)):
            d = {}
            if rnd.random() < 0.7:
                d['level'] = rnd.choice(LEVELS)
            if rnd.random() < 0.7:
                d['handlers'] = rnd.sample(names, rnd.randint(1, len(names)))
            if rnd.random() < 0.4:
                d['propagate'] = rnd.choice([True, False])
            if flnames and rnd.random() < 0.3:
                d['filters'] = rnd.sample(flnames, 1)
            lgs[name] = d
        cfg['loggers'] = lgs
    if rnd.random() < 0.8:
        rt = {'level': rnd.choice(LEVELS)}
        if rnd.random() < 0.7:
            rt['handlers'] = rnd.sample(names, rnd.randint(1, len(names)))
        cfg['root'] = rt
    if rnd.random() < 0.25:
        mutate(cfg)
    return cfg


def rand_logs():
    ops = []
    for _ in range(rnd.randint(2, 7)):
        name = rnd.choice(LOGGERS + ['root', 'q'])
        ops.append(['log', name, rnd.choice([10, 20, 30, 40, 50]),
                    rnd.choice(['m %s', 'hello', 'v=%d']),
                    [rnd.choice([1, 2])] if True else []])
    for op in ops:
        if '%' not in op[3]:
            op[4] = []
    return ops


def attached(cfg):
    """Handlers some logger holds. logging keeps the others in weak
    references only, and when the collector frees them depends on the
    interpreter's allocation history; sessions do not name them later."""
    names = set(cfg.get('root', {}).get('handlers', []))
    for lg in cfg.get('loggers', {}).values():
        names.update(lg.get('handlers', []))
    return names


def queue_ops(cfg, start):
    ops = []
    for n, h in cfg.get('handlers', {}).items():
        if (h.get('class') == 'logging.handlers.QueueHandler'
                and n in attached(cfg)):
            ops.append(['lstart' if start else 'lstop', n])
    return ops


def rand_dict_session():
    ops = []
    if rnd.random() < 0.5:
        ops.append(['pre', rnd.sample(LOGGERS + ['a.b.c.d', 'b.x'],
                                      rnd.randint(1, 4)),
                    rnd.choice([0, 0, 10, 40])])
    cfg = rand_dict_config()
    ops.append(['dict', cfg])
    started = rnd.random() < 0.5
    ops.append(['dump'])
    ops += rand_logs()
    if started:
        # the listeners start after the log calls and drain the queues
        # as they stop, so that their output does not race the direct
        # handlers' output
        ops += queue_ops(cfg, True)
        ops += queue_ops(cfg, False)
    if rnd.random() < 0.3:
        inc = {'version': 1, 'incremental': True}
        if rnd.random() < 0.6:
            inc['handlers'] = {rnd.choice(sorted(attached(cfg) &
                                                 set(cfg['handlers']))
                                          + ['nope']):
                               {'level': rnd.choice(LEVELS)}}
        if rnd.random() < 0.6:
            inc['loggers'] = {rnd.choice(LOGGERS): {
                'level': rnd.choice(LEVELS), 'handlers': ['ignored']}}
        if rnd.random() < 0.4:
            inc['root'] = {'level': rnd.choice(LEVELS)}
        ops.append(['dict', inc])
        ops.append(['dump'])
        ops += rand_logs()
    return ops


FIXED_DICT = [
    # cfg:// references, ext:// stream, '.' properties, filters
    [['dict', {
        'version': 1,
        'custom': {'fmt': '%(levelname)s>%(message)s', 'list': ['x', 'y'],
                   'nested': {'stream': 'ext://sys.stdout'}},
        'formatters': {'f': {'format': 'cfg://custom.fmt'}},
        'filters': {'t': {'()': 'cfgtest.TagFilter', 'tag': 'cfg://custom.list[1]'}},
        'handlers': {'h': {'class': 'logging.StreamHandler',
                           'stream': 'cfg://custom.nested.stream',
                           'formatter': 'f', 'filters': ['t'],
                           '.': {'terminator': ';\n'}}},
        'root': {'level': 'DEBUG', 'handlers': ['h']}}],
     ['dump'], ['log', 'root', 20, 'hi %s', [1]], ['log', 'a', 10, 'x', []]],
    # deferred MemoryHandler target, then QueueHandler with listener
    [['dict', {
        'version': 1,
        'handlers': {
            'a_mem': {'class': 'logging.handlers.MemoryHandler',
                      'capacity': 2, 'target': 'z_out'},
            'q': {'class': 'logging.handlers.QueueHandler',
                  'handlers': ['z_out'], 'respect_handler_level': True},
            'z_out': {'class': 'logging.StreamHandler',
                      'stream': 'ext://sys.stdout', 'level': 'INFO'}},
        'loggers': {'m': {'handlers': ['a_mem'], 'level': 10},
                    'qq': {'handlers': ['q'], 'level': 10}}}],
     ['dump'], ['lstart', 'q'], ['log', 'm', 20, 'one', []],
     ['log', 'm', 20, 'two', []], ['log', 'm', 20, 'three', []],
     ['log', 'qq', 10, 'debug dropped', []], ['log', 'qq', 30, 'kept', []],
     ['lstop', 'q']],
    # incremental with unknown handler; existing loggers disabled
    [['pre', ['a', 'a.b', 'other'], 10],
     ['dict', {'version': 1, 'handlers': {'h': {
         'class': 'logging.StreamHandler', 'stream': 'ext://sys.stdout'}},
         'loggers': {'a': {'handlers': ['h']}}}],
     ['dump'], ['log', 'other', 40, 'silenced', []],
     ['log', 'a.b', 40, 'child kept', []],
     ['dict', {'version': 1, 'incremental': True,
               'handlers': {'nope': {'level': 'INFO'}}}],
     ['dict', {'version': 1, 'incremental': True,
               'handlers': {'h': {'level': 'BAD'}}}], ['dump']],
    # old-style handler takes 'strm'; formatter factory without 'format'
    [['dict', {'version': 1,
               'formatters': {'p': {'()': 'cfgtest.fmt_factory',
                                    'format': '%(levelname)s %(message)s',
                                    'prefix': '#'}},
               'handlers': {'o': {'class': 'cfgtest.OldHandler',
                                  'stream': 'ext://sys.stdout',
                                  'formatter': 'p'}},
               'root': {'handlers': ['o'], 'level': 'INFO'}}],
     ['dump'], ['log', 'root', 20, 'old style', []]],
    # valid_ident
    [['valid', 'abc'], ['valid', '_x1'], ['valid', '1x'], ['valid', 'a-b'],
     ['valid', ''], ['valid', 'Ab_9']],
]


# ------------------------------------------------------------ fileConfig

def rand_ini():
    fnames = ['f%d' % i for i in range(rnd.randint(0, 2))]
    hnames = ['h%d' % i for i in range(rnd.randint(1, 3))]
    lnames = rnd.sample(['a', 'b', 'c.d'], rnd.randint(0, 2))
    lines = ['[loggers]', 'keys=root' + ''.join(',' + n.replace('.', '_')
                                               for n in lnames), '',
             '[handlers]', 'keys=' + ', '.join(hnames), '',
             '[formatters]', 'keys=' + ','.join(fnames), '']
    for f in fnames:
        lines.append('[formatter_%s]' % f)
        fmt = rnd.choice(FMTS[:4])
        lines.append('format=' + fmt)
        st = {'{': '{', '$': '$'}.get(fmt[0])
        if st:
            lines.append('style=' + st)
        if rnd.random() < 0.3:
            lines.append('datefmt=%H')
        if rnd.random() < 0.2:
            lines.append('class=logging.Formatter')
        if rnd.random() < 0.1 and not st:
            lines.append("defaults={'tag': 'd'}")
        lines.append('')
    for i, h in enumerate(hnames):
        lines.append('[handler_%s]' % h)
        kind = rnd.choice(['stream', 'stream', 'file', 'mem', 'null', 'rot'])
        if kind == 'stream':
            lines.append('class=' + rnd.choice(['StreamHandler',
                                                'logging.StreamHandler']))
            lines.append('args=' + rnd.choice(['(sys.stdout,)',
                                               '(sys.stderr,)', '()']))
        elif kind == 'file':
            lines.append('class=FileHandler')
            lines.append("args=('%(dir)s/file" + str(i) + ".log', 'a')")
            if rnd.random() < 0.3:
                lines.append("kwargs={'delay': True}")
        elif kind == 'rot':
            lines.append('class=handlers.RotatingFileHandler')
            lines.append("args=('%(dir)s/rot" + str(i) +
                         ".log',)")
            lines.append("kwargs={'maxBytes': 30, 'backupCount': 1}")
        elif kind == 'null':
            lines.append('class=NullHandler')
        else:
            lines.append('class=handlers.MemoryHandler')
            lines.append('args=(' + rnd.choice(['2', '10']) + ', ' +
                         rnd.choice(['ERROR', 'logging.ERROR', '40']) + ')')
            if i > 0 and rnd.random() < 0.8:
                lines.append('target=' + hnames[0])
        if rnd.random() < 0.4:
            lines.append('level=' + rnd.choice(['DEBUG', 'INFO', 'ERROR',
                                                'NOTSET']))
        if fnames and rnd.random() < 0.7:
            lines.append('formatter=' + rnd.choice(fnames))
        lines.append('')
    lines.append('[logger_root]')
    if rnd.random() < 0.8:
        lines.append('level=' + rnd.choice(['DEBUG', 'INFO', 'WARNING']))
    lines.append('handlers=' + ','.join(rnd.sample(hnames, rnd.randint(
        0, len(hnames)))))
    lines.append('')
    for n in lnames:
        lines.append('[logger_%s]' % n.replace('.', '_'))
        lines.append('qualname=' + n)
        if rnd.random() < 0.6:
            lines.append('level=' + rnd.choice(['DEBUG', 'ERROR']))
        lines.append('handlers=' + ','.join(rnd.sample(hnames, rnd.randint(
            0, len(hnames)))))
        if rnd.random() < 0.5:
            lines.append('propagate=' + rnd.choice(['0', '1']))
        lines.append('')
    text = '\n'.join(lines)
    if rnd.random() < 0.15:
        r = rnd.randint(0, 5)
        if r == 0:
            text = text.replace('[logger_root]', '[logger_rooty]')
        elif r == 1:
            text = text.replace('keys=root', 'keys=root,ghost', 1)
        elif r == 2:
            text = text.replace('[handler_h0]\n', '[handler_h0]\nlevel=LOUD\n')
        elif r == 3:
            text = text.replace('[handler_h0]\nclass=',
                                '[handler_h0]\nclass=Nope')
        elif r == 4:
            text += '\nnot a section line\n'
        else:
            text = text.replace('[formatters]', '[formats]')
    return text


def rand_file_session():
    ops = []
    if rnd.random() < 0.4:
        ops.append(['pre', rnd.sample(LOGGERS, rnd.randint(1, 3)),
                    rnd.choice([0, 10])])
    ops.append(['file', rand_ini(), rnd.choice([None, True, False]),
                {'dir': '@D@'}])
    ops.append(['dump'])
    ops += rand_logs()
    return ops


FIXED_FILE = [
    [['fileerr', 'missing.ini']],
    [['fileerr', 'empty.ini']],
    [['file', '[loggers]\nkeys=root\n\n[handlers]\nkeys=\n\n'
      '[formatters]\nkeys=\n\n[logger_root]\nlevel=INFO\nhandlers=\n',
      None, None], ['dump']],
]

# strings of the args with escapes, up to the last code point; with
# delay the handler shows its file name and opens no file
ESCAPES_FILE = [
    [['file', '[loggers]\nkeys=root\n\n[handlers]\nkeys=h\n\n'
      '[formatters]\nkeys=\n\n[logger_root]\nlevel=INFO\nhandlers=h\n\n'
      '[handler_h]\nclass=FileHandler\n'
      'args=("%(dir)s/' + text + '", "a", None, True)\n',
      None, {'dir': '@D@'}], ['dump']]
    for text in (r'\x41\xe9', r'\u20ac\ufffd', r'\U0001f600',
                 r'\U0000e9e9\U00010000\U0010ffff', r"\u00e9\'")
]


def main():
    sessions = list(FIXED_DICT) + list(FIXED_FILE)
    for _ in range(700):
        sessions.append(rand_dict_session())
    for _ in range(200):
        sessions.append(rand_file_session())
    sessions += ESCAPES_FILE
    entries = []
    for ops in sessions:
        entries.append('scn\x01' + json.dumps({'ops': ops}, ensure_ascii=False)
                       + '\x01' + run_session(ops))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/logging_config_goldens.py from CPython '
                '%s Lib/logging/config.py. Do not edit. }\n'
                % sys.version.split()[0])
        f.write('const\n  LcGoldenCount = %d;\n' % len(entries))
        f.write('  LcGoldens: array[0..%d] of string = (\n'
                % (len(entries) - 1))
        f.write(',\n'.join('    ' + lgg.lit(e) for e in entries))
        f.write('\n  );\n')
    print('wrote', len(entries), 'cases', file=sys.__stderr__)


if __name__ == '__main__':
    main()
