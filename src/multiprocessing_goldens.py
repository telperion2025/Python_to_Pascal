"""Generate units/fpc/Multiprocessing/multiprocessing_goldens.inc from
CPython 3.12.13.

    python3.12 src/multiprocessing_goldens.py

A step is a program written as JSON, and what its processes logged in CPython
with the start methods fork, spawn and forkserver. The class Program below runs the
programs here, and test_Multiprocessing.pas runs them there; each in a new
process with a time limit.

A program has sections, which are lists of statements. The process of the
program performs main, and other sections are the targets of processes. The
statement ["q.put", 1] calls a method of the variable q, or gives an
attribute, and ["Queue", 3] calls one of the functions f_... below. The result
goes to the log of the process. More forms: "x=..." assigns the result, which
is not logged then; "q.name!" sets an attribute, "l[]", "l[]!", "l[:]",
"l[:]!", "l[]~" and "l[:]~" get, set and delete items; "!..." lets an
exception pass, which otherwise is logged like a result. ["until", "x.y", 1]
waits until x.y is 1.

Values are those of JSON, {"t": [..]} is a tuple, {"b": ".."} bytes, {"d":
[[key, value], ..]} a dict, {"i": ".."} an int of more than 64 bits and
{"v": "x"} a variable.

The answer has the logs of all processes, sorted by their names, then the
messages in stderr without the lines of the tracebacks, and the exit code.
Of the text of a RemoteError only the last line is there.
Process ids and addresses are written as N."""

import builtins
import ctypes
import json
import os
import random
import re
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import time

import netscript

import multiprocessing as mp
import multiprocessing.connection
import multiprocessing.managers
import multiprocessing.pool
import multiprocessing.shared_memory
import multiprocessing.sharedctypes
from multiprocessing import reduction, resource_sharer
from multiprocessing.reduction import ForkingPickler

RANDOM_PROGRAMS = 110
METHODS = ('fork', 'spawn', 'forkserver')
current = None              # the program of this process


# ---- functions for pools and callbacks ----

def sq(x):
    return x * x


def div(a, b):
    if b == 0:
        raise ZeroDivisionError('integer division or modulo by zero')
    return a // b


def fail(x):
    raise ValueError(x)


def slow(t, x=None):
    time.sleep(t)
    return x


def pid(x):
    return os.getpid()


def daemon(x):
    return mp.current_process().daemon


def add(*a):
    return sum(a)


started = 0


def init(x):
    global started
    started = x


def badinit(x):
    raise RuntimeError(x)


def getinit(x):
    return started


def quit_(x):
    os._exit(x)


def nested(x):
    try:
        mp.Process(target=slow, args=(0,)).start()
    except AssertionError as e:
        return str(e)


def sendto(conn, x):
    conn.send(x)


def kw(*args, **kwds):
    return args, sorted(kwds.items())


def action():
    current.log('action')


FUNCTIONS = {f.__name__: f for f in (
    sq, div, fail, slow, pid, daemon, add, init, badinit, getinit, nested,
    kw, sendto)}
FUNCTIONS['quit'] = quit_


class Counter:
    """a type for managers"""
    def __init__(self, start=0):
        self.n = start

    def step(self, by=1):
        self.n += by
        return self.n

    def fail(self, text):
        raise RuntimeError(text)

    def hidden(self):
        return 'hidden'

    def __repr__(self):
        return 'Counter(%d)' % self.n


THE_COUNTER = Counter(100)


def the_counter():
    return THE_COUNTER


class Point(ctypes.Structure):
    _fields_ = [('x', ctypes.c_double), ('y', ctypes.c_double)]


class Mixed(ctypes.Structure):
    _fields_ = [('a', ctypes.c_char), ('b', ctypes.c_int),
                ('c', ctypes.c_byte), ('d', ctypes.c_longlong),
                ('e', ctypes.c_ushort * 3), ('f', ctypes.c_char * 5),
                ('g', ctypes.c_float)]


class Nested(ctypes.Structure):
    _fields_ = [('n', ctypes.c_short), ('p', Point), ('q', Point * 2),
                ('z', ctypes.c_ubyte)]


class Either(ctypes.Union):
    _fields_ = [('i', ctypes.c_uint), ('b', ctypes.c_ubyte * 4),
                ('h', ctypes.c_short)]


TYPES = {c.__name__: c for c in (Point, Mixed, Nested, Either)}


def plain(x):
    """arrays as lists and structures as tuples"""
    if isinstance(x, ctypes.Array):
        return [plain(i) for i in x]
    if isinstance(x, (ctypes.Structure, ctypes.Union)):
        return tuple(plain(getattr(x, n)) for n, _ in x._fields_)
    return x


class SyncManager(mp.managers.SyncManager):
    pass


SyncManager.register('Counter', Counter, exposed=('step', 'fail'))
SyncManager.register('TheCounter', the_counter, exposed=('step', 'fail'))


# ---- the programs ----

def section(source, name, names, *values):
    global current
    current = Program(source)
    current.vars = dict(zip(names, values))
    current.run(name)


def kwsection(source, name, /, **vars):
    section(source, name, list(vars), *vars.values())


class Text(str):
    def __repr__(self):
        return str(self)


class Program:
    def __init__(self, source):
        self.source = source
        self.steps = json.loads(source)
        self.vars = {}

    def log(self, text):
        name = mp.current_process().name
        with open(os.path.join(os.environ['MP_LOG'], name), 'a') as f:
            f.write(text + '\n')

    def value(self, x):
        if isinstance(x, list):
            return [self.value(i) for i in x]
        if isinstance(x, dict):
            (kind, x), = x.items()
            if kind == 't':
                return tuple(self.value(i) for i in x)
            if kind == 'b':
                return x.encode('latin-1')
            if kind == 'd':
                return {self.value(k): self.value(v) for k, v in x}
            if kind == 'i':
                return int(x)
            return self.vars[x]
        return x

    def run(self, name):
        for step in self.steps[name]:
            self.step(step)

    def step(self, step):
        op, *args = step
        if op == 'repeat':
            for i in range(args[0]):
                for s in args[1]:
                    self.step(s)
            return
        if op == 'until':
            while self.call(args[0], []) != args[1]:
                time.sleep(0.01)
            return
        free = op[0] == '!'
        op = op[free:]
        target = None
        if '=' in op:
            target, op = op.split('=')
        try:
            r = self.call(op, args)
            if target:
                names = target.split(',')
                self.vars.update(zip(names, r if len(names) > 1 else [r]))
            else:
                self.log('%s: %r' % (op, r))
        except Exception as e:
            if free:
                raise
            if isinstance(e, mp.managers.RemoteError):
                # the last line of the traceback
                e = Text('RemoteError ' + [
                    s for s in str(e).split('\n') if s.strip('-')][-1])
            self.log('%s: %r' % (op, e))

    def call(self, op, args):
        if '.' not in op and '[' not in op:
            return getattr(self, 'f_' + op)(*args)
        if '[' in op:
            name, how = op.split('[')
            obj = self.vars[name]
            args = [self.value(a) for a in args]
            if how[0] == ':':
                args[:3] = [slice(*args[:3])]
            if how[-1] == '!':
                obj[args[0]] = args[1]
            elif how[-1] == '~':
                del obj[args[0]]
            else:
                return obj[args[0]]
            return None
        name, method = op.split('.')
        obj = self.vars[name]
        if isinstance(obj, (multiprocessing.pool.Pool,
                            mp.managers.PoolProxy)) and method not in (
                'close', 'terminate', 'join'):
            func = FUNCTIONS[args[0]]
            args = [self.value(a) for a in args[1:]]
            return getattr(obj, method)(func, *args)
        args = [self.value(a) for a in args]
        if method[-1] == '!':
            setattr(obj, method[:-1], *args)
            return None
        r = getattr(obj, method)
        if callable(r) and not isinstance(r, mp.managers.BaseProxy):
            r = r(*args)
        return r

    # functions
    def f_Process(self, name, names=(), title=None, daemon=None):
        return ctx.Process(target=section, args=(
            self.source, name, names, *(self.vars[n] for n in names)),
            name=title, daemon=daemon)

    def f_KwProcess(self, name, kwds):
        return ctx.Process(target=kwsection, args=(self.source, name),
                           kwargs=self.value(kwds))

    def f_argv(self):
        """the start method is an argument of the program"""
        return sys.argv[1]

    def f_SocketPair(self):
        return socket.socketpair()

    def f_send_handle(self, conn, name, process):
        reduction.send_handle(self.vars[conn], self.vars[name].fileno(),
                              self.vars[process].pid)

    def f_recv_handle(self, conn):
        return mp.connection.Connection(
            reduction.recv_handle(self.vars[conn]))

    def f_stopsharer(self):
        resource_sharer.stop()

    def f_kill(self):
        os.kill(os.getpid(), signal.SIGKILL)

    def f_ManagerPool(self, name, n, initializer=None, initargs=(),
                      maxtasks=None):
        return self.vars[name].Pool(n, FUNCTIONS.get(initializer),
                                    self.value(initargs), maxtasks)

    def f_SharedMemoryManager(self, start=True):
        m = mp.managers.SharedMemoryManager(ctx=ctx)
        if start:
            m.start()
        return m

    def f_segments(self, name):
        m = self.vars[name]
        with m._Client(m._address, authkey=m._authkey) as conn:
            return len(mp.managers.dispatch(conn, None, 'list_segments'))

    def f_release(self, name, segment):
        m = self.vars[name]
        with m._Client(m._address, authkey=m._authkey) as conn:
            mp.managers.dispatch(conn, None, 'release_segment',
                                 (self.value(segment),))

    def f_Struct(self, kind, name, values):
        return getattr(ctx, kind)(TYPES[name], *self.value(values))

    def f_StructArray(self, kind, name, values):
        return getattr(ctx, kind)(TYPES[name], self.value(values))

    def f_sizeof(self, name):
        return ctypes.sizeof(TYPES[name]), ctypes.alignment(TYPES[name])

    def part(self, name, path):
        obj = self.vars[name]
        for p in path:
            obj = getattr(obj, p) if type(p) is str else obj[p]
        return obj

    def f_field(self, name, *path):
        return plain(self.part(name, path))

    def f_setfield(self, x, name, *path):
        setattr(self.part(name, path[:-1]), path[-1], self.value(x))

    def f_structs(self, name):
        return [plain(x) for x in self.vars[name]]

    def f_structcopy(self, name):
        return mp.sharedctypes.copy(self.vars[name])

    def f_Pipe(self, duplex=True):
        return ctx.Pipe(duplex)

    def f_Condition(self, lock=None):
        return ctx.Condition(lock and self.vars[lock])

    def f_Barrier(self, n, timeout=None, act=False):
        return ctx.Barrier(n, action if act else None, timeout)

    def f_Pool(self, n, initializer=None, initargs=(), maxtasks=None):
        return ctx.Pool(n, FUNCTIONS.get(initializer), initargs, maxtasks)

    def f_ThreadPool(self, n, initializer=None, initargs=()):
        return mp.pool.ThreadPool(n, FUNCTIONS.get(initializer), initargs)

    def f_Manager(self, address=None, key=None, initializer=None,
                  serializer='pickle'):
        m = SyncManager(address=address and self.value(address),
                        authkey=key and key.encode(), serializer=serializer,
                        ctx=ctx)
        if initializer is not False:
            m.start(FUNCTIONS.get(initializer), (5,) if initializer else ())
        return m

    def f_Listener(self, address=None, key=None):
        return mp.connection.Listener(address and self.value(address),
                                      authkey=key and key.encode())

    def f_Client(self, address, key=None):
        return mp.connection.Client(self.value(address),
                                    authkey=key and key.encode())

    def f_SharedMemory(self, name, create, size):
        return mp.shared_memory.SharedMemory(self.value(name), create, size)

    def f_ShareableList(self, seq, name=None):
        return mp.shared_memory.ShareableList(self.value(seq),
                                              name=self.value(name))

    def f_bytes(self, name, offset, count):
        return bytes(self.vars[name].buf[offset:offset + count])

    def f_write(self, name, offset, data):
        data = self.value(data)
        self.vars[name].buf[offset:offset + len(data)] = data

    def f_current(self):
        p = mp.current_process()
        return p.name, p.daemon

    def f_parent(self):
        p = mp.parent_process()
        return p and (p.name, p.is_alive())

    def f_children(self):
        return sorted(p.name for p in mp.active_children())

    def f_wait(self, names, timeout=None):
        objs = [self.vars[n] for n in names]
        objs = [getattr(o, 'sentinel', o) for o in objs]
        ready = mp.connection.wait(objs, timeout)
        return [n for n, o in zip(names, objs) if o in ready]

    def f_waitfor(self, cond, name, limit, timeout=None):
        v = self.vars[name]
        return self.vars[cond].wait_for(lambda: v.value >= limit, timeout)

    def f_sleep(self, t):
        time.sleep(t)

    def f_raise(self, name, *args):
        raise (getattr(builtins, name, None) or getattr(mp, name))(*args)

    def f_exit(self, *args):
        sys.exit(*args)

    def f_log(self, *args):
        return [self.value(a) for a in args]

    def f_repr(self, name):
        return Text(repr(self.vars[name]))

    def f_str(self, name):
        return str(self.vars[name])

    def f_len(self, name):
        return len(self.vars[name])

    def f_in(self, x, name):
        return self.value(x) in self.vars[name]

    def f_list(self, name):
        return list(self.vars[name])

    def f_all(self, name):
        """the results of an imap up to the first exception"""
        r = []
        try:
            for x in self.vars[name]:
                r.append(x)
        except Exception as e:
            r.append(repr(e))
        return r

    def f_free(self, *names):
        for n in names:
            del self.vars[n]

    def f_dumps(self, x):
        return bytes(ForkingPickler.dumps(self.value(x)))

    def f_loads(self, x):
        return ForkingPickler.loads(self.value(x))

    def f_method(self):
        return mp.get_start_method()

    def f_add(self, name, x):
        """name.value += x under its lock"""
        with self.vars[name].get_lock():
            self.vars[name].value += self.value(x)

    def f_sum(self, a, b):
        self.vars[b].value = self.vars[a] + 1

    def f_distinct(self, name):
        return len(set(self.vars[name]))

    def f_sorted(self, name):
        return sorted(self.vars[name])

    def f_callback(self, name, func, args, chunk=None):
        p = self.vars[name]
        args = self.value(args)
        kw = {'callback': lambda v: self.log('callback %r' % (v,)),
              'error_callback': lambda e: self.log('error %r' % (e,))}
        if chunk is None:
            r = p.apply_async(FUNCTIONS[func], args, **kw)
        else:
            r = p.map_async(FUNCTIONS[func], args, chunk, **kw)
        r.wait()
        time.sleep(0.05)
        return r.successful()


def f(name):
    return lambda self, *args: getattr(ctx, name)(
        *(self.value(a) for a in args))


for _name in ('Queue JoinableQueue SimpleQueue Lock RLock Semaphore '
              'BoundedSemaphore Event Value Array RawValue RawArray').split():
    setattr(Program, 'f_' + _name, f(_name))
ctx = mp                   # the default context, with the method of main


def start(method, path):
    global current
    with open(path) as file:
        source = file.read()
    mp.set_start_method(method)
    current = Program(source)
    try:
        current.run('main')
    finally:
        if not current.steps.get('keep'):
            for name in reversed(list(current.vars)):
                del current.vars[name]


LIB = os.path.dirname(os.path.dirname(mp.__file__))


def run(source, method):
    """starts this file again as a program"""
    logs = tempfile.mkdtemp()
    path = os.path.join(logs, '.program')
    with open(path, 'w') as file:
        file.write(source)
    env = dict(os.environ, MP_LOG=logs, PYTHONWARNINGS='ignore,default::UserWarning',
               PYTHONPATH=os.path.dirname(os.path.abspath(__file__)))
    p = subprocess.Popen([sys.executable, __file__, method, path],
                         env=env, stderr=subprocess.PIPE, text=True,
                         start_new_session=True)
    try:
        err = p.communicate(timeout=30)[1]
    except subprocess.TimeoutExpired:
        os.killpg(p.pid, signal.SIGKILL)
        err = 'TIMEOUT\n' + p.communicate()[1]
    out = []
    for name in sorted(os.listdir(logs))[1:]:
        with open(os.path.join(logs, name)) as file:
            out.append('== %s\n%s' % (name, file.read()))
    shutil.rmtree(logs)
    # noise of the interpreter's end
    err = re.sub(r'Exception ignored in: .*\n(Traceback.*\n)?(  .*\n)*'
                 r'(\w.*\n)?', '', err)
    err = re.sub(r'(?m)^.*(?=resource_tracker\.py:\d+: )', '', err)
    err = [i for i in err.split('\n') if i and not i.startswith('  ')]
    if err:
        out.append('== stderr\n' + '\n'.join(err) + '\n')
    return re.sub(r'(pid=|parent=|0x)[0-9a-f]+', r'\1N',
                  ''.join(out)) + 'exit %d' % p.returncode


PROGRAMS = []
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),
                       'multiprocessing_programs.py')).read())


def encode(x):
    """the program x with large numbers as text"""
    if isinstance(x, dict):
        return {k: encode(i) for k, i in x.items()}
    if isinstance(x, list):
        return [encode(i) for i in x]
    if type(x) is int and not -2**63 <= x < 2**63:
        return {'i': str(x)}
    return x


def main():
    from concurrent.futures import ThreadPoolExecutor
    show = '-v' in sys.argv
    only = [a for a in sys.argv[1:] if a != '-v']
    sources = [json.dumps(encode(p), separators=(',', ':')) for p in PROGRAMS]
    sources += [json.dumps(encode(p), separators=(',', ':'))
                for p in random_programs(RANDOM_PROGRAMS)]
    if only:
        sources = [s for s in sources if any(o in s for o in only)]
    with ThreadPoolExecutor(8) as pool:
        jobs = [[pool.submit(run, s, m) for m in METHODS for _ in 'ab']
                for s in sources]
        steps = []
        for s, job in zip(sources, jobs):
            got = [j.result() for j in job]
            a, c, e = got[::2]
            unstable = [(x, y) for x, y in zip(got[::2], got[1::2]) if x != y]
            if show or unstable or 'TIMEOUT' in a + c + e:
                print('=' * 20, s, a, sep='\n')
                if c != a:
                    print('--- spawn', c, sep='\n')
                if e != c:
                    print('--- forkserver', e, sep='\n')
            for x, y in unstable:
                print('*** UNSTABLE', x, '--- and', y, sep='\n')
            steps.append((s, a, '' if a == c else c, '' if c == e else e))
    if only:
        return
    path = os.path.join(netscript.UNITS, 'Multiprocessing',
                        'multiprocessing_goldens.inc')
    quote = netscript.quote
    with open(path, 'w', newline='\n') as file:
        file.write('{ Generated by src/multiprocessing_goldens.py from '
                   'CPython 3.12.13. Do not edit. }\nconst\n')
        file.write('  { S is what spawn gives, and K what forkserver gives; '
                   'empty if it is\n    the same as the one before }\n')
        file.write('  STEPS: array[0..%d] of record\n    C, F, S, K: string;\n'
                   '  end = (\n' % (len(steps) - 1))
        file.write(',\n'.join(
            '  (C: %s;\n    F: %s;\n    S: %s;\n    K: %s)' % tuple(
                quote(i) for i in s) for s in steps) + ');\n')
    print(len(steps), 'programs')


if __name__ == '__main__':
    if len(sys.argv) == 3 and sys.argv[1] in METHODS:
        start(*sys.argv[1:])
    else:
        main()
