"""Generate units/fpc/Asyncio/asyncio_goldens.inc from CPython 3.12.

    LIB=<Lib of the 3.12 branch> python3.12 src/asyncio_goldens.py

A step is a program for asyncio, written as JSON, and what it logged in
CPython. The class Program below runs the programs here, and test_Asyncio.pas
runs them there. A program has procedures, which are lists of statements, and
starts with the one called main, unless it has one called top, which runs
outside of a loop. See the methods do_... for the statements.

The clock of the loop is virtual: when there is nothing to do it jumps to the
next timer, and without one the loop fails with "deadlock". Each line of the
log starts with the time. At its end are the messages that come when objects
are freed, in alphabetical order.

The programs are the ones in PROGRAMS, and random ones.

The texts of tasks and callbacks are those of the Python code of asyncio (not
of its C accelerator) without file names and line numbers. Where asyncio uses
a set, its order is that of insertion here."""

import contextvars
import gc
import inspect
import io
import json
import logging
import os
import random
import re
import sys
import warnings
import weakref

import netscript

sys.modules['_asyncio'] = None
asyncio = netscript.module('asyncio')
from asyncio import base_futures, coroutines, format_helpers, tasks, \
    taskgroups, staggered  # noqa: E402

RANDOM_PROGRAMS = 420
RANDOM_GENERATORS = 250


class OrderedSet(dict):
    def __init__(self, items=()):
        super().__init__((i, None) for i in items)

    def add(self, item):
        self[item] = None

    def discard(self, item):
        self.pop(item, None)

    def remove(self, item):
        del self[item]


class WeakList:
    """for _scheduled_tasks; the tasks in the order they were made"""
    def __init__(self):
        self.items = []

    def add(self, task):
        if all(r() is not task for r in self.items):
            self.items.append(tasks.weakref.ref(task))
            self.items.sort(key=lambda r: r()._number if r() else 0)

    def discard(self, task):
        self.items = [r for r in self.items if r() not in (task, None)]

    def __iter__(self):
        return iter([r() for r in self.items if r()])


def all_tasks(loop=None):
    loop = loop or asyncio.get_running_loop()
    found = OrderedSet(tasks._scheduled_tasks)
    found.update(OrderedSet(tasks._eager_tasks))
    return OrderedSet(t for t in sorted(found, key=lambda t: t._number)
                      if t.get_loop() is loop and not t.done())


class WeakGenerators:
    """for _asyncgens of a loop; in the order of their first use"""
    def __init__(self):
        self.items = []

    def add(self, gen):
        self.items.append(weakref.ref(gen))

    def discard(self, gen):
        self.items = [r for r in self.items if r() not in (gen, None)]

    def __len__(self):
        return len(list(iter(self)))

    def __iter__(self):
        return iter([r() for r in self.items if r()])

    def clear(self):
        self.items = []


def format_coroutine(coro):
    if not hasattr(coro, 'cr_frame'):
        # a step of an asynchronous generator
        return '<%s without __name__>()' % type(coro).__name__
    name = coro.__qualname__ + '()'
    return name + (' running' if coro.cr_frame else ' done')


def prepare():
    for mod in tasks, taskgroups, staggered:
        mod.set = OrderedSet
    source = inspect.getsource(tasks.as_completed)
    ordered = re.sub(r'todo = \{(.*)\}', r'todo = set(\1)', source)
    assert ordered != source
    exec(ordered, tasks.__dict__)
    asyncio.as_completed = tasks.as_completed
    tasks._scheduled_tasks = WeakList()
    tasks.all_tasks = asyncio.all_tasks = all_tasks
    coroutines._format_coroutine = format_coroutine
    format_helpers._get_function_source = lambda func: None
    init = tasks.Task.__init__
    tasks.Task._count = 0

    def numbered(self, *args, **kw):
        tasks.Task._count += 1
        self._number = tasks.Task._count
        init(self, *args, **kw)
    tasks.Task.__init__ = numbered


class Loop(asyncio.SelectorEventLoop):
    def __init__(self):
        super().__init__()
        self.now = 0.0
        self._asyncgens = WeakGenerators()
        self._clock_resolution = 1e-9
        select = self._selector.select

        self.rounds = 0

        def virtual(timeout):
            self.rounds += 1
            if self.rounds > 3000:
                Handler.program.failed = True
                raise SystemExit('endless')
            events = select(0)
            if not events:
                if timeout is None:
                    raise RuntimeError('deadlock')
                self.now += timeout
            return events
        self._selector.select = virtual

    def time(self):
        return self.now


class Handler(logging.Handler):
    program = None

    def emit(self, record):
        text = record.levelname + ' ' + record.getMessage()
        if record.exc_info and record.exc_info[1] is not None:
            e = record.exc_info[1]
            text += ' | %s: %s' % (type(e).__name__, e)
        if 'never retrieved' in text or 'destroyed but' in text:
            self.program.late.append(clean(text))
        else:
            self.program.log(text)


def clean(text):
    """without addresses, and without places in the code: a program in
    another language has others"""
    text = re.sub(r' created at [^ >]+:\d+', ' created at X', text)
    text = re.sub(r'Using selector: \w+', 'Using selector: X', text)
    text = re.sub(r'(?:\n  File "[^\n]*(?:\n    [^\n]*)*)+', '\n  ...',
                  text)
    return re.sub(r' at 0x[0-9a-f]+', ' at 0x', text)


def drive(coro):
    """runs code that does not wait"""
    try:
        coro.send(None)
    except StopIteration as e:
        return e.value
    raise AssertionError('waits outside of a task')


class Missing(Exception):
    """a statement for an object that does not exist does nothing"""


class Mark:
    """Python frees a generator that was closed before, or whose loop is
    closed, without its finally blocks. Pascal runs them, so such a program
    can't be compared."""
    def __init__(self, program):
        self.program = program
        self.done = False

    def __del__(self):
        if not self.done:
            self.program.failed = True


class Program:
    def __init__(self, source):
        self.procs = source
        self.env = {}
        self.vars = {}
        self.lines = []
        self.late = []
        self.context = {}
        self.failed = False

    def start(self):
        Handler.program = self
        tasks._task_name_counter = tasks.itertools.count(1).__next__
        gc.disable()
        logging.getLogger('asyncio').setLevel(logging.NOTSET)
        top = self.procs.get('top', [['run', 'main']])
        contextvars.copy_context().run(lambda: drive(self.block(top)))
        loop = self.env.get('loop')
        self.env.clear()
        self.context.clear()
        gc.collect()
        if loop and not loop.is_closed():
            loop.close()
        gc.collect()
        asyncio.set_event_loop(None)
        return '\n'.join(self.lines + ['late ' + t for t in
                                       sorted(self.late)])

    def log(self, text):
        loop = asyncio._get_running_loop()
        time = repr(loop.time()) if loop else '-'
        self.lines.append(time + ' ' + clean(text))
        if len(self.lines) > 150:
            self.failed = True

    def value(self, a):
        """a literal, or {"v": NAME}, or {"tuple": [...]}"""
        if isinstance(a, dict):
            if 'v' in a:
                if a['v'] not in self.env:
                    raise Missing
                return self.env[a['v']]
            return tuple(a['tuple'])
        return a

    def get(self, name):
        return self.value({'v': name})

    def coro(self, proc):
        c = self.proc(proc)
        c.__qualname__ = c.__name__ = proc
        return c

    async def proc(self, name):
        r = await self.block(self.procs[name])
        return r[1] if r else None

    async def block(self, statements):
        """None, or what a return or reraise gives"""
        for s in statements:
            try:
                r = await getattr(self, 'do_' + s[0])(*s[1:])
            except Missing:
                continue
            if r is not None:
                return r

    def callback(self, name, statements):
        def f(*args):
            drive(self.block(statements))
        f.__qualname__ = name
        return f

    @staticmethod
    def error(name, msg=None):
        cls = {'ValueError': ValueError, 'RuntimeError': RuntimeError,
               'KeyboardInterrupt': KeyboardInterrupt,
               'TimeoutError': TimeoutError, 'KeyError': KeyError,
               'GeneratorExit': GeneratorExit,
               'StopAsyncIteration': StopAsyncIteration,
               'CancelledError': asyncio.CancelledError}[name]
        return cls() if msg is None else cls(msg)

    def result(self, out, v):
        if out:
            self.env[out] = v
        else:
            self.log(repr(v))

    # ---- statements

    async def do_log(self, text):
        self.log(text)

    async def do_show(self, name):
        self.log(name + ' = ' + repr(self.get(name)))

    async def do_str(self, name):
        self.log(name + ' = ' + str(self.get(name)))

    async def do_set(self, name, v):
        self.vars[name] = v

    async def do_sleep(self, delay, v=None):
        r = await asyncio.sleep(delay, v)
        if v is not None:
            self.log(repr(r))

    async def do_new(self, name, cls, *args):
        if cls == 'Future':
            self.env[name] = asyncio.get_event_loop().create_future()
        elif cls == 'Condition' and args:
            self.env[name] = asyncio.Condition(self.get(args[0]))
        else:
            self.env[name] = getattr(asyncio, cls)(*args)

    async def do_spawn(self, name, proc, title=None):
        self.env[name] = asyncio.create_task(self.coro(proc), name=title)

    async def do_coro(self, name, proc):
        self.env[name] = self.coro(proc)

    async def do_call(self, proc, out=None):
        self.result(out, await self.coro(proc))

    async def do_await(self, name, out=None):
        self.result(out, await self.get(name))

    async def do_m(self, name, method, args=(), out=None):
        """calls a method, and waits if it gives a coroutine"""
        args = [self.value(a) for a in args]
        if method == 'set_exception':
            args = [self.error(*args)]
        elif method == 'reschedule' and args[0] is not None:
            args = [float(args[0])]
        v = getattr(self.get(name), method)
        if callable(v):
            v = v(*args)
        if coroutines.iscoroutine(v):
            v = await v
        if out:
            self.env[out] = v
        else:
            self.log('%s.%s -> %r' % (name, method, v))

    async def do_cwait(self, cond, var, v):
        r = await self.get(cond).wait_for(lambda: self.vars.get(var) == v)
        self.log('%s has %s: %r' % (cond, var, r))

    async def do_gather(self, name, names, exceptions=False):
        self.env[name] = asyncio.gather(*map(self.get, names),
                                        return_exceptions=exceptions)

    async def do_wait(self, names, timeout, when='ALL_COMPLETED'):
        fs = [self.get(n) for n in names]
        done, pending = await asyncio.wait(fs, timeout=timeout,
                                           return_when=when)
        self.log('done %s, pending %s' % tuple(
            ' '.join(n for n, f in zip(names, fs) if f in s) or '-'
            for s in (done, pending)))

    async def do_wait_for(self, name, timeout, out=None):
        self.result(out, await asyncio.wait_for(self.get(name), timeout))

    async def do_shield(self, name, what):
        self.env[name] = asyncio.shield(self.get(what))

    async def do_completed(self, names, timeout=None):
        for c in asyncio.as_completed(list(map(self.get, names)),
                                      timeout=timeout):
            try:
                self.log('next %r' % (await c,))
            except Exception as e:
                self.log('next %r' % e)

    async def do_timeout(self, name, delay, body):
        async with asyncio.timeout(delay) as self.env[name]:
            return await self.block(body)

    async def do_timeout_at(self, name, when, body):
        async with asyncio.timeout_at(when) as self.env[name]:
            return await self.block(body)

    async def do_group(self, name, body):
        async with asyncio.TaskGroup() as self.env[name]:
            return await self.block(body)

    async def do_gspawn(self, group, name, proc, title=None):
        c = self.coro(proc)
        try:
            self.env[name] = self.get(group).create_task(c, name=title)
        except BaseException:
            c.close()
            raise

    async def do_try(self, body, handlers, final=()):
        """[class, statements] in handlers; * stands for BaseException"""
        try:
            try:
                r = await self.block(body)
            except BaseException as e:
                names = [c.__name__ for c in type(e).__mro__] + ['*']
                for cls, statements in handlers:
                    if cls in names:
                        self.log('except ' + repr(e))
                        r = await self.block(statements)
                        if r == 'reraise':
                            raise
                        break
                else:
                    raise
        finally:
            await self.block(final)
        return r

    async def do_reraise(self):
        return 'reraise'

    async def do_raise(self, *exc):
        raise self.error(*exc)

    async def do_return(self, v=None):
        return ('return', self.value(v))

    async def do_with(self, name, body):
        async with self.get(name) as v:
            if v is not None:
                self.log('enter %r' % v)
            return await self.block(body)

    async def do_loop(self, count, body):
        for i in range(count):
            r = await self.block(body)
            if r is not None:
                return r

    async def do_soon(self, name, title, body):
        loop = asyncio.get_running_loop()
        self.env[name] = loop.call_soon(self.callback(title, body))

    async def do_later(self, name, delay, title, body):
        loop = asyncio.get_running_loop()
        self.env[name] = loop.call_later(delay, self.callback(title, body))

    async def do_at(self, name, when, title, body):
        loop = asyncio.get_running_loop()
        self.env[name] = loop.call_at(when, self.callback(title, body))

    async def do_on_done(self, name, title, body):
        f = self.env[title] = self.callback(title, body)
        self.get(name).add_done_callback(f)

    async def do_off_done(self, name, title):
        self.log(repr(self.get(name).remove_done_callback(self.get(title))))

    async def do_race(self, procs, delay):
        def fn(p):
            return lambda: self.coro(p)
        self.log(repr(await staggered.staggered_race(map(fn, procs), delay)))

    async def do_current(self):
        t = asyncio.current_task()
        self.log('in ' + (t.get_name() if t else 'None'))

    async def do_tasks(self):
        self.log('tasks ' + ' '.join(t.get_name() for t in
                                     asyncio.all_tasks()))

    async def do_ctxset(self, name, v):
        var = self.context.setdefault(name, contextvars.ContextVar(name))
        var.set(v)

    async def do_ctxget(self, name):
        var = self.context.setdefault(name, contextvars.ContextVar(name))
        self.log('%s is %r' % (name, var.get(None)))

    async def do_eager(self, on):
        asyncio.get_running_loop().set_task_factory(
            asyncio.eager_task_factory if on else None)

    # ---- debug mode

    async def do_debug(self, on):
        """also shows the messages for developers"""
        logging.getLogger('asyncio').setLevel(
            logging.DEBUG if on else logging.NOTSET)
        loop = self.env.get('loop') or asyncio._get_running_loop()
        if loop:
            loop.set_debug(on)

    async def do_tick(self, seconds):
        """a slow callback"""
        asyncio.get_running_loop().now += seconds

    async def do_stack(self, name, limit=None):
        f = io.StringIO()
        self.get(name).print_stack(limit=limit, file=f)
        self.log(f.getvalue())

    # ---- asynchronous generators

    def gen_source(self, statements, indent, lines):
        """the Python code of a generator: a yield can't be in a procedure
        that the generator calls"""
        pad = '    ' * indent
        for s in statements or [['pass']]:
            if s[0] == 'pass':
                lines.append(pad + 'pass')
            elif s[0] == 'yield':
                lines += [pad + 'r = yield self.value(%r)' % (s[1],),
                          pad + 'if r is not None:',
                          pad + "    self.log('got %r' % (r,))"]
            elif s[0] == 'return':
                lines.append(pad + 'return')
            elif s[0] == 'reraise':
                lines.append(pad + 'raise')
            elif s[0] == 'loop':
                lines.append(pad + 'for i%d in range(%d):' % (indent, s[1]))
                self.gen_source(s[2], indent + 1, lines)
            elif s[0] == 'timeout':
                lines.append(pad + 'async with asyncio.timeout(%r) as '
                             'self.env[%r]:' % (s[2], s[1]))
                self.gen_source(s[3], indent + 1, lines)
            elif s[0] == 'try':
                lines += [pad + 'try:', pad + '    try:']
                self.gen_source(s[1], indent + 2, lines)
                e = 'e%d' % indent
                lines += [pad + '    except BaseException as %s:' % e,
                          pad + '        n = self.names_of(%s)' % e]
                word = 'if'
                for cls, body in s[2]:
                    lines += [pad + '        %s %r in n:' % (word, cls),
                              pad + "            self.log('except ' + "
                              'repr(%s))' % e]
                    self.gen_source(body, indent + 3, lines)
                    word = 'elif'
                lines += [pad + '        else:', pad + '            raise'] \
                    if s[2] else [pad + '        raise']
                lines.append(pad + 'finally:')
                self.gen_source(s[3] if len(s) > 3 else [], indent + 1,
                                lines)
            else:
                lines += [pad + 'try:', pad + '    await self.do_%s(*%r)' %
                          (s[0], s[1:]), pad + 'except Missing:',
                          pad + '    pass']

    @staticmethod
    def names_of(e):
        return [c.__name__ for c in type(e).__mro__] + ['*']

    async def do_agen(self, name, proc):
        lines = ['async def generator(self):', '    if 0: yield',
                 '    mark = Mark(self)', '    try:']
        self.gen_source(self.procs[proc], 2, lines)
        lines += ['    finally:', '        mark.done = True']
        space = {'asyncio': asyncio, 'Missing': Missing, 'Mark': Mark}
        exec('\n'.join(lines), space)
        g = space['generator'](self)
        g.__name__ = g.__qualname__ = proc
        self.env[name] = g

    async def step(self, name, awaitable):
        try:
            self.log('%s gave %r' % (name, await awaitable))
        except StopAsyncIteration:
            self.log(name + ' ended')
        finally:
            # a traceback would keep the generator alive
            del awaitable

    async def do_anext(self, name):
        await self.step(name, self.get(name).__anext__())

    async def do_asend(self, name, v):
        await self.step(name, self.get(name).asend(v))

    async def do_athrow(self, name, *exc):
        await self.step(name, self.get(name).athrow(self.error(*exc)))

    async def do_aclose(self, name):
        try:
            await self.get(name).aclose()
            self.log(name + ' closed')
        except StopAsyncIteration:
            self.log(name + ' was closed')

    async def do_afor(self, name, body):
        async for v in self.get(name):
            self.log('%s has %r' % (name, v))
            r = await self.block(body)
            if r is not None:
                return r

    async def do_gtask(self, name, gen, method, *args):
        """a task for one step"""
        if method == 'athrow':
            args = [self.error(*args)]
        self.env[name] = asyncio.ensure_future(
            getattr(self.get(gen), method)(*args))

    async def do_grepr(self, name):
        g = self.get(name)
        self.log('%r %s' % (g, g.ag_running))

    async def do_drop(self, name):
        self.env.pop(name, None)

    async def do_gens_off(self):
        await asyncio.get_running_loop().shutdown_asyncgens()

    # ---- outside of a loop

    async def do_run(self, proc):
        r = 'run'
        try:
            r = repr(asyncio.run(self.coro(proc), loop_factory=Loop))
        except BaseException as e:
            r = repr(e)
        self.log('run: ' + r)

    async def do_make(self):
        self.env['loop'] = Loop()
        asyncio.set_event_loop(self.env['loop'])

    async def do_until(self, name):
        """run_until_complete() with an object or a procedure"""
        what = self.env.get(name) or self.coro(name)
        try:
            r = repr(self.get('loop').run_until_complete(what))
        except BaseException as e:
            r = repr(e)
        self.log('until: ' + r)

    async def do_forever(self):
        r = 'stopped'
        try:
            self.get('loop').run_forever()
        except BaseException as e:
            r = repr(e)
        self.log('forever: ' + r)

    async def do_lspawn(self, name, proc, title=None):
        self.env[name] = self.get('loop').create_task(self.coro(proc),
                                                      name=title)

    async def do_lsoon(self, name, title, body):
        self.env[name] = self.get('loop').call_soon(
            self.callback(title, body))

    async def do_stop(self):
        asyncio.get_running_loop().stop()


# ---- programs written by hand: title, and procedures

PROGRAMS = [
    ('sleep and results', {
        'main': [['log', 'a'], ['sleep', 1], ['log', 'b'], ['sleep', 0],
                 ['sleep', -1, 'x'], ['sleep', 0.25, 5], ['return', 7]]}),
    ('exceptions leave run', {
        'main': [['sleep', 1], ['raise', 'ValueError', 'bad']]}),
    ('exception without a text', {'main': [['raise', 'RuntimeError']]}),
    ('cancelled main', {'main': [['raise', 'CancelledError']]}),
    ('cancelled main with a text', {
        'main': [['raise', 'CancelledError', 'why']]}),
    ('deadlock', {'main': [['new', 'f', 'Future'], [
        'try', [['await', 'f']], [], [['log', 'final']]]]}),
    ('KeyboardInterrupt in a task', {
        'main': [['spawn', 't', 'p'], ['try', [['sleep', 5]], [],
                                       [['log', 'end of main']]]],
        'p': [['sleep', 1], ['raise', 'KeyboardInterrupt']]}),
    ('KeyboardInterrupt in main', {
        'main': [['raise', 'KeyboardInterrupt']]}),
    ('call and await', {
        'main': [['call', 'p'], ['coro', 'c', 'p'], ['await', 'c'],
                 ['try', [['await', 'c']], [['RuntimeError', []]]]],
        'p': [['current'], ['sleep', 0.5], ['return', {'tuple': [1, 'a']}]]}),
    ('tasks', {
        'main': [['spawn', 'a', 'p', 'first'], ['spawn', 'b', 'q'],
                 ['show', 'a'], ['tasks'], ['log', 'main'], ['sleep', 0],
                 ['show', 'a'], ['await', 'a'], ['show', 'a'],
                 ['await', 'b'], ['show', 'b'], ['tasks'],
                 ['m', 'a', 'get_name'], ['m', 'a', 'set_name', ['new']],
                 ['show', 'a'], ['m', 'a', 'done'], ['m', 'a', 'result'],
                 ['m', 'a', 'exception'], ['m', 'a', 'cancelled'],
                 ['m', 'a', 'cancel'], ['m', 'a', 'cancelling']],
        'p': [['current'], ['sleep', 1], ['return', 'r']],
        'q': [['current'], ['sleep', 2], ['return', [1, 2.5, None, True]]]}),
    ('result of a task that is not done', {
        'main': [['spawn', 'a', 'p'],
                 ['try', [['m', 'a', 'result']], [['InvalidStateError', []]]],
                 ['try', [['m', 'a', 'exception']],
                  [['InvalidStateError', []]]],
                 ['try', [['m', 'a', 'set_result', [1]]],
                  [['RuntimeError', []]]],
                 ['try', [['m', 'a', 'set_exception', ['ValueError']]],
                  [['RuntimeError', []]]]],
        'p': [['sleep', 1]]}),
    ('exception of a task', {
        'main': [['spawn', 'a', 'p'], ['try', [['await', 'a']],
                                       [['ValueError', []]]],
                 ['show', 'a'], ['m', 'a', 'exception'],
                 ['try', [['m', 'a', 'result']], [['ValueError', []]]]],
        'p': [['sleep', 1], ['raise', 'ValueError', 'x']]}),
    ('exception never retrieved', {
        'main': [['spawn', 'a', 'p', 'A'], ['spawn', 'b', 'q', 'B'],
                 ['new', 'f', 'Future'],
                 ['m', 'f', 'set_exception', ['RuntimeError', 'f']],
                 ['sleep', 1], ['show', 'f']],
        'p': [['raise', 'ValueError', 'x']], 'q': [['raise', 'KeyError',
                                                   'k']]}),
    ('cancel before the start', {
        'main': [['spawn', 'a', 'p'], ['m', 'a', 'cancel'], ['show', 'a'],
                 ['try', [['await', 'a']], [['CancelledError', []]]],
                 ['show', 'a'], ['m', 'a', 'cancelled'],
                 ['try', [['m', 'a', 'exception']],
                  [['CancelledError', []]]]],
        'p': [['log', 'never']]}),
    ('cancel with texts', {
        'main': [['spawn', 'a', 'p'], ['sleep', 1],
                 ['m', 'a', 'cancel', ['first']],
                 ['m', 'a', 'cancel', ['second']], ['m', 'a', 'cancelling'],
                 ['show', 'a'],
                 ['try', [['await', 'a']], [['CancelledError', []]]],
                 ['try', [['await', 'a']], [['CancelledError', []]]],
                 ['m', 'a', 'cancelling'], ['m', 'a', 'uncancel'],
                 ['m', 'a', 'uncancel'], ['m', 'a', 'uncancel']],
        'p': [['try', [['sleep', 5]], [['CancelledError', [
            ['log', 'clean up'], ['sleep', 1], ['reraise']]]]]]}),
    ('a task that refuses to be cancelled', {
        'main': [['spawn', 'a', 'p'], ['sleep', 1], ['m', 'a', 'cancel'],
                 ['await', 'a'], ['show', 'a'], ['m', 'a', 'cancelling']],
        'p': [['try', [['sleep', 5]], [['CancelledError', []]]],
              ['sleep', 1], ['return', 'done anyway']]}),
    ('cancelled in its last step', {
        'main': [['spawn', 'a', 'p'], ['sleep', 1], ['show', 'a'],
                 ['m', 'a', 'cancelled']],
        'p': [['m', 'a', 'cancel', ['late']], ['return', 1]]}),
    ('cancelled in its last step, with an error', {
        'main': [['spawn', 'a', 'p'], ['sleep', 1], ['show', 'a'],
                 ['m', 'a', 'exception']],
        'p': [['m', 'a', 'cancel'], ['raise', 'ValueError', 'v']]}),
    ('await a cancelled task', {
        'main': [['spawn', 'a', 'p'], ['spawn', 'b', 'q'], ['sleep', 1],
                 ['m', 'a', 'cancel', ['m']], ['sleep', 1], ['show', 'a'],
                 ['show', 'b']],
        'p': [['sleep', 9]], 'q': [['await', 'a']]}),
    ('cancel goes to what is awaited', {
        'main': [['spawn', 'a', 'p'], ['spawn', 'b', 'q'], ['sleep', 1],
                 ['show', 'b'], ['m', 'b', 'cancel'], ['sleep', 1],
                 ['show', 'a'], ['show', 'b']],
        'p': [['sleep', 9]], 'q': [['await', 'a']]}),
    ('a task that awaits itself', {
        'main': [['spawn', 'a', 'p'], ['sleep', 1], ['show', 'a'],
                 ['m', 'a', 'exception']],
        'p': [['await', 'a']]}),
    ('tasks that are left over', {
        'main': [['spawn', 'a', 'p'], ['spawn', 'b', 'q'],
                 ['spawn', 'c', 'r'], ['sleep', 1], ['return', 'main']],
        'p': [['try', [['sleep', 9]], [], [['log', 'final p']]]],
        'q': [['try', [['sleep', 9]], [['CancelledError', [
            ['raise', 'ValueError', 'in shutdown']]]]]],
        'r': [['try', [['sleep', 9]], [['CancelledError', [
            ['sleep', 3], ['log', 'late'], ['return', 5]]]]]]}),
    ('futures', {
        'main': [['new', 'f', 'Future'], ['show', 'f'],
                 ['on_done', 'f', 'cb1', [['log', 'cb1']]],
                 ['show', 'f'],
                 ['on_done', 'f', 'cb2', [['log', 'cb2'], ['current']]],
                 ['show', 'f'],
                 ['on_done', 'f', 'cb3', [['log', 'cb3']]], ['show', 'f'],
                 ['off_done', 'f', 'cb1'], ['off_done', 'f', 'cb1'],
                 ['show', 'f'],
                 ['m', 'f', 'set_result', ['v']], ['show', 'f'],
                 ['on_done', 'f', 'cb4', [['log', 'cb4']]],
                 ['log', 'x'], ['sleep', 0], ['log', 'y'],
                 ['try', [['m', 'f', 'set_result', [1]]],
                  [['InvalidStateError', []]]],
                 ['try', [['m', 'f', 'set_exception', ['ValueError']]],
                  [['InvalidStateError', []]]],
                 ['m', 'f', 'cancel'], ['await', 'f']]}),
    ('cancelled futures', {
        'main': [['new', 'f', 'Future'], ['on_done', 'f', 'cb', [
            ['log', 'cb'], ['show', 'f']]],
            ['m', 'f', 'cancel', ['msg']], ['m', 'f', 'cancel'],
            ['m', 'f', 'cancelled'], ['m', 'f', 'done'],
            ['try', [['m', 'f', 'set_result', [1]]],
             [['InvalidStateError', []]]],
            ['try', [['m', 'f', 'result']], [['CancelledError', []]]],
            ['try', [['await', 'f']], [['CancelledError', []]]]]}),
    ('long reprs', {
        'main': [['new', 'f', 'Future'], ['new', 'g', 'Future'],
                 ['new', 'h', 'Future'], ['new', 'i', 'Future'],
                 ['m', 'f', 'set_result', ['a' * 50]], ['show', 'f'],
                 ['m', 'g', 'set_result', [list(range(20))]], ['show', 'g'],
                 ['m', 'h', 'set_result', [{'tuple': [1, 'x' * 60]}]],
                 ['show', 'h'],
                 ['m', 'i', 'set_exception', ['ValueError', 'y' * 80]],
                 ['show', 'i'], ['m', 'i', 'exception']]}),
    ('handles', {
        'main': [['soon', 'a', 'fa', [['log', 'a']]],
                 ['soon', 'b', 'fb', [['log', 'b']]], ['show', 'a'],
                 ['m', 'a', 'cancel'], ['m', 'a', 'cancelled'],
                 ['show', 'a'],
                 ['later', 'c', 1, 'fc', [['log', 'c']]],
                 ['later', 'd', 0.5, 'fd', [['log', 'd']]],
                 ['at', 'e', 0.5, 'fe', [['log', 'e']]],
                 ['later', 'g', 0.5, 'fg', [['log', 'g']]],
                 ['at', 'h', -3, 'fh', [['log', 'h']]], ['show', 'c'],
                 ['m', 'c', 'when'], ['m', 'g', 'cancel'], ['show', 'g'],
                 ['m', 'g', 'when'],
                 ['sleep', 0], ['log', 'now'], ['sleep', 0.5],
                 ['log', 'half'], ['sleep', 2]]}),
    ('errors in callbacks', {
        'main': [['soon', 'a', 'fa', [['raise', 'ValueError', 'cb']]],
                 ['later', 'b', 1, 'fb', [['raise', 'RuntimeError']]],
                 ['new', 'f', 'Future'],
                 ['on_done', 'f', 'fc', [['raise', 'KeyError', 1]]],
                 ['m', 'f', 'set_result', [3]], ['sleep', 2]]}),
    ('KeyboardInterrupt in a callback', {
        'main': [['soon', 'a', 'fa', [['raise', 'KeyboardInterrupt']]],
                 ['try', [['sleep', 2]], [], [['log', 'final']]]]}),
    ('many timers that are cancelled', {
        'main': [['loop', 105, [['later', 'x', 5, 'f', [['log', 'f']]],
                                ['later', 'y', 3, 'g', []],
                                ['m', 'x', 'cancel', [], 'z']]],
                 ['later', 'x', 4, 'f', [['log', 'f']]], ['sleep', 6]]}),
    ('gather', {
        'main': [['coro', 'a', 'p'], ['spawn', 'b', 'q'],
                 ['new', 'f', 'Future'], ['m', 'f', 'set_result', [0]],
                 ['gather', 'g', ['a', 'b', 'f', 'a', 'b']], ['show', 'g'],
                 ['tasks'], ['show', 'b'], ['await', 'g'], ['show', 'g'],
                 ['gather', 'e', []], ['show', 'e'], ['await', 'e']],
        'p': [['sleep', 2], ['return', 'p']],
        'q': [['sleep', 1], ['return', 'q']]}),
    ('gather with an error', {
        'main': [['coro', 'a', 'p'], ['coro', 'b', 'q'],
                 ['coro', 'c', 'r'], ['gather', 'g', ['a', 'b', 'c']],
                 ['try', [['await', 'g']], [['ValueError', []]]],
                 ['show', 'g'], ['tasks'], ['sleep', 5]],
        'p': [['sleep', 2], ['log', 'p goes on']],
        'q': [['sleep', 1], ['raise', 'ValueError', 'q']],
        'r': [['sleep', 3], ['raise', 'ValueError', 'nobody sees it']]}),
    ('gather returns exceptions', {
        'main': [['spawn', 'a', 'p'], ['coro', 'b', 'q'],
                 ['spawn', 'c', 'r'], ['spawn', 'd', 'r'],
                 ['gather', 'g', ['a', 'b', 'c', 'd'], True],
                 ['sleep', 0], ['m', 'c', 'cancel'],
                 ['m', 'd', 'cancel', ['text']], ['await', 'g'],
                 ['show', 'g']],
        'p': [['sleep', 2], ['return', 1]],
        'q': [['sleep', 1], ['raise', 'ValueError', 'q']],
        'r': [['sleep', 3]]}),
    ('gather with exceptions already there', {
        'main': [['new', 'f', 'Future'], ['new', 'h', 'Future'],
                 ['m', 'f', 'set_exception', ['ValueError', 'f']],
                 ['m', 'h', 'cancel', ['h']],
                 ['gather', 'g', ['f', 'h'], True], ['show', 'g'],
                 ['gather', 'i', ['h', 'f']], ['show', 'i'],
                 ['try', [['await', 'i']], [['*', []]]]]}),
    ('gather and a cancelled child', {
        'main': [['spawn', 'a', 'p'], ['spawn', 'b', 'p'],
                 ['gather', 'g', ['a', 'b']], ['sleep', 1],
                 ['m', 'a', 'cancel', ['child']],
                 ['try', [['await', 'g']], [['CancelledError', []]]],
                 ['show', 'g'], ['m', 'g', 'cancelled'], ['await', 'b']],
        'p': [['sleep', 3]]}),
    ('gather is cancelled', {
        'main': [['spawn', 'a', 'p'], ['coro', 'b', 'q'],
                 ['gather', 'g', ['a', 'b']], ['sleep', 1],
                 ['m', 'g', 'cancel', ['all']], ['show', 'g'],
                 ['try', [['await', 'g']], [['CancelledError', []]]],
                 ['show', 'g'], ['m', 'g', 'cancel']],
        'p': [['sleep', 3]], 'q': [['sleep', 1]]}),
    ('gather with exceptions is cancelled', {
        'main': [['coro', 'a', 'p'], ['coro', 'b', 'q'],
                 ['gather', 'g', ['a', 'b'], True], ['sleep', 1],
                 ['m', 'g', 'cancel'],
                 ['try', [['await', 'g']], [['CancelledError', []]]],
                 ['show', 'g']],
        'p': [['sleep', 3]],
        'q': [['try', [['sleep', 3]], [['CancelledError', []]]],
              ['return', 2]]}),
    ('gather, and the task around it is cancelled', {
        'main': [['spawn', 't', 'w'], ['sleep', 1], ['m', 't', 'cancel'],
                 ['sleep', 1], ['show', 't']],
        'w': [['coro', 'a', 'p'], ['coro', 'b', 'p'],
              ['gather', 'g', ['a', 'b']], ['await', 'g']],
        'p': [['try', [['sleep', 3]], [], [['log', 'final']]]]}),
    ('wait', {
        'main': [['spawn', 'a', 'p'], ['spawn', 'b', 'q'],
                 ['spawn', 'c', 'r'],
                 ['wait', ['a', 'b', 'c'], None, 'FIRST_COMPLETED'],
                 ['wait', ['a', 'b', 'c'], None, 'FIRST_EXCEPTION'],
                 ['wait', ['a', 'b', 'c'], 0.25],
                 ['wait', ['a', 'b', 'c', 'a'], None], ['m', 'b',
                                                       'exception'],
                 ['wait', ['a', 'b'], 0], ['wait', ['a'], None],
                 ['try', [['wait', [], None]], [['ValueError', []]]],
                 ['try', [['wait', ['a'], None, 'X']],
                  [['ValueError', []]]]],
        'p': [['sleep', 1]], 'q': [['sleep', 2], ['raise', 'ValueError']],
        'r': [['sleep', 3]]}),
    ('wait and a cancelled task', {
        'main': [['spawn', 'a', 'p'], ['spawn', 'b', 'p'],
                 ['later', 'h', 1, 'f', [['m', 'a', 'cancel']]],
                 ['wait', ['a', 'b'], None, 'FIRST_EXCEPTION'],
                 ['show', 'a']],
        'p': [['sleep', 3]]}),
    ('wait is cancelled', {
        'main': [['spawn', 'a', 'p'], ['spawn', 'w', 'q'], ['sleep', 1],
                 ['show', 'a'], ['show', 'w'], ['m', 'w', 'cancel'],
                 ['sleep', 0], ['sleep', 0], ['show', 'a'], ['show', 'w']],
        'p': [['sleep', 3]], 'q': [['wait', ['a'], 9]]}),
    ('wait_for', {
        'main': [['coro', 'a', 'p'], ['wait_for', 'a', 5],
                 ['coro', 'a', 'p'], ['wait_for', 'a', None],
                 ['coro', 'a', 'p'],
                 ['try', [['wait_for', 'a', 0.5]], [['TimeoutError', []]]],
                 ['spawn', 'a', 'p'],
                 ['try', [['wait_for', 'a', 0]], [['TimeoutError', []]]],
                 ['show', 'a'], ['spawn', 'a', 'p'],
                 ['try', [['wait_for', 'a', 1]], [['TimeoutError', []]]],
                 ['show', 'a'], ['new', 'f', 'Future'],
                 ['m', 'f', 'set_result', [4]], ['wait_for', 'f', 0],
                 ['wait_for', 'f', 1], ['coro', 'a', 'q'],
                 ['try', [['wait_for', 'a', 1]], [['ValueError', []]]]],
        'p': [['try', [['sleep', 1]], [], [['log', 'final']]],
              ['return', 'p']],
        'q': [['raise', 'ValueError', 'q']]}),
    ('wait_for, and the task refuses', {
        'main': [['spawn', 'a', 'p'], ['wait_for', 'a', 1],
                 ['spawn', 'a', 'p'], ['sleep', 1], ['wait_for', 'a', 0]],
        'p': [['try', [['sleep', 5]], [['CancelledError', []]]],
              ['sleep', 1], ['return', 'late']]}),
    ('wait_for is cancelled', {
        'main': [['spawn', 'w', 'q'], ['sleep', 1], ['m', 'w', 'cancel',
                                                     ['w']],
                 ['try', [['await', 'w']], [['CancelledError', []]]]],
        'p': [['try', [['sleep', 5]], [], [['log', 'final']]]],
        'q': [['spawn', 'a', 'p'], ['wait_for', 'a', 3]]}),
    ('shield', {
        'main': [['spawn', 'a', 'p'], ['spawn', 'w', 'q'], ['sleep', 1],
                 ['show', 'a'], ['m', 'w', 'cancel'], ['sleep', 0],
                 ['sleep', 0], ['show', 'a'], ['show', 'w'], ['await', 'a'],
                 ['shield', 's', 'a'], ['show', 's']],
        'p': [['sleep', 3], ['return', 'p']],
        'q': [['shield', 's', 'a'], ['await', 's']]}),
    ('shield passes on what happens inside', {
        'main': [['coro', 'a', 'p'], ['shield', 's', 'a'], ['await', 's'],
                 ['coro', 'a', 'q'], ['shield', 's', 'a'],
                 ['try', [['await', 's']], [['ValueError', []]]],
                 ['spawn', 'a', 'p'], ['shield', 's', 'a'], ['sleep', 0.5],
                 ['m', 'a', 'cancel', ['in']],
                 ['try', [['await', 's']], [['CancelledError', []]]],
                 ['show', 's'], ['coro', 'a', 'q'], ['shield', 's', 'a'],
                 ['m', 's', 'cancel'], ['sleep', 3]],
        'p': [['sleep', 1], ['return', 1]],
        'q': [['sleep', 1], ['raise', 'ValueError', 'q']]}),
    ('as_completed', {
        'main': [['spawn', 'a', 'p'], ['coro', 'b', 'q'], ['coro', 'c', 'r'],
                 ['completed', ['a', 'b', 'c', 'a']], ['completed', []],
                 ['coro', 'a', 'p'], ['coro', 'b', 'q'], ['coro', 'c', 'r'],
                 ['completed', ['a', 'b', 'c'], 1.5], ['tasks']],
        'p': [['sleep', 3], ['return', 'p']],
        'q': [['sleep', 1], ['return', 'q']],
        'r': [['sleep', 2], ['raise', 'ValueError', 'r']]}),
    ('timeout', {
        'main': [['try', [['timeout', 't', 1, [
            ['show', 't'], ['m', 't', 'when'], ['m', 't', 'expired'],
            ['try', [['sleep', 2]], [], [['m', 't', 'expired'],
                                         ['show', 't']]]]]],
            [['TimeoutError', []]]], ['show', 't'], ['m', 't', 'expired'],
            ['timeout', 'u', 1, [['sleep', 0.5]]], ['show', 'u'],
            ['timeout', 'n', None, [['show', 'n'], ['sleep', 3]]],
            ['try', [['timeout', 'z', 0, [['sleep', 0], ['log', 'x']]]],
             [['TimeoutError', []]]],
            ['timeout', 'z', 0, [['log', 'no wait']]],
            ['try', [['timeout', 'z', -1, [['sleep', 1]]]],
             [['TimeoutError', []]]], ['current']]}),
    ('timeout and other exceptions', {
        'main': [['try', [['timeout', 't', 1, [
            ['raise', 'ValueError', 'v']]]], [['ValueError', []]]],
            ['show', 't'],
            ['try', [['timeout', 't', 1, [
                ['try', [['sleep', 3]], [['CancelledError', [
                    ['raise', 'ValueError', 'w']]]]]]]],
             [['ValueError', []]]], ['show', 't'],
            ['timeout', 't', 1, [['try', [['sleep', 3]],
                                  [['CancelledError', []]]], ['sleep', 1],
                                 ['log', 'goes on']]], ['show', 't'],
            ['sleep', 1]]}),
    ('timeout is moved', {
        'main': [['timeout', 't', 1, [
            ['sleep', 0.5], ['m', 't', 'reschedule', [3]], ['show', 't'],
            ['sleep', 1], ['m', 't', 'reschedule', [None]], ['sleep', 5]]],
            ['try', [['m', 't', 'reschedule', [9]]], [['RuntimeError', []]]],
            ['try', [['timeout', 't', 1, [
                ['m', 't', 'reschedule', [1]], ['sleep', 1]]]],
             [['TimeoutError', []]]],
            ['try', [['m', 't', 'reschedule', [9]]], [['RuntimeError', []]]],
            ['timeout_at', 'u', 20.5, [['show', 'u'], ['sleep', 1]]],
            ['show', 'u']]}),
    ('timeouts in timeouts', {
        'main': [['try', [['timeout', 'a', 1, [['timeout', 'b', 2, [
            ['sleep', 5]]]]]], [['TimeoutError', []]]], ['show', 'a'],
            ['show', 'b'],
            ['timeout', 'a', 2, [['try', [['timeout', 'b', 1, [
                ['sleep', 5]]]], [['TimeoutError', []]]], ['sleep', 0.5]]],
            ['show', 'a'], ['show', 'b'],
            ['try', [['timeout', 'a', 1, [['timeout', 'b', 1, [
                ['sleep', 5]]]]]], [['TimeoutError', []]]], ['show', 'a'],
            ['show', 'b']]}),
    ('timeout and cancel at once', {
        'main': [['spawn', 'a', 'p'], ['sleep', 1], ['m', 'a', 'cancel'],
                 ['sleep', 1], ['show', 'a'], ['show', 't']],
        'p': [['timeout', 't', 1, [['sleep', 5]]]]}),
    ('timeout used twice', {
        'main': [['timeout', 't', 1, []],
                 ['try', [['with', 't', []]], [['RuntimeError', []]]]]}),
    ('timeout outside of a task', {
        'main': [['soon', 'h', 'f', [['timeout', 't', 1, []]]],
                 ['sleep', 1]]}),
    ('group', {
        'main': [['group', 'g', [
            ['gspawn', 'g', 'a', 'p', 'A'], ['gspawn', 'g', 'b', 'q'],
            ['show', 'g'], ['sleep', 0.5], ['log', 'body']]],
            ['show', 'g'], ['m', 'a', 'result'], ['m', 'b', 'result'],
            ['try', [['gspawn', 'g', 'c', 'p']], [['RuntimeError', []]]]],
        'p': [['sleep', 1], ['return', 'p']],
        'q': [['sleep', 2], ['show', 'g'], ['return', 'q']]}),
    ('group without tasks', {
        'main': [['group', 'g', [['show', 'g'], ['sleep', 1]]],
                 ['show', 'g'],
                 ['try', [['with', 'g', []]], [['RuntimeError', []]]]]}),
    ('group and a task that fails', {
        'main': [['try', [['group', 'g', [
            ['gspawn', 'g', 'a', 'p'], ['gspawn', 'g', 'b', 'q'],
            ['try', [['sleep', 5]], [], [['show', 'g']]]]]],
            [['ExceptionGroup', []]]], ['show', 'a'], ['current'],
            ['sleep', 1]],
        'p': [['try', [['sleep', 3]], [], [['log', 'final p']]]],
        'q': [['sleep', 1], ['raise', 'ValueError', 'q']]}),
    ('group and tasks that fail while it waits', {
        'main': [['try', [['group', 'g', [
            ['gspawn', 'g', 'a', 'p'], ['gspawn', 'g', 'b', 'q'],
            ['gspawn', 'g', 'c', 'r']]]], [['ExceptionGroup', []]]]],
        'p': [['try', [['sleep', 3]], [['CancelledError', [
            ['raise', 'RuntimeError', 'p']]]]]],
        'q': [['sleep', 1], ['raise', 'ValueError', 'q']],
        'r': [['try', [['sleep', 3]], [['CancelledError', [
            ['sleep', 1], ['show', 'g'],
            ['try', [['gspawn', 'g', 'x', 'p']], [['RuntimeError', []]]]]]]
        ]]}),
    ('group and an error in its body', {
        'main': [['try', [['group', 'g', [
            ['gspawn', 'g', 'a', 'p'], ['sleep', 1],
            ['raise', 'KeyError', 'body']]]], [['ExceptionGroup', []]]]],
        'p': [['try', [['sleep', 3]], [], [['log', 'final p']]]]}),
    ('group is cancelled', {
        'main': [['spawn', 'w', 'q'], ['sleep', 1], ['m', 'w', 'cancel',
                                                     ['c']],
                 ['try', [['await', 'w']], [['CancelledError', []]]]],
        'q': [['group', 'g', [['gspawn', 'g', 'a', 'p'],
                              ['gspawn', 'g', 'b', 'p']]]],
        'p': [['try', [['sleep', 3]], [], [['log', 'final p']]]]}),
    ('group is cancelled and a task fails', {
        'main': [['spawn', 'w', 'q'], ['sleep', 1], ['m', 'w', 'cancel'],
                 ['try', [['await', 'w']], [['*', []]]]],
        'q': [['group', 'g', [['gspawn', 'g', 'a', 'p']]]],
        'p': [['try', [['sleep', 3]], [['CancelledError', [
            ['raise', 'ValueError', 'p']]]]]]}),
    ('group and KeyboardInterrupt', {
        'main': [['group', 'g', [['gspawn', 'g', 'a', 'p'],
                                 ['gspawn', 'g', 'b', 'q']]]],
        'p': [['try', [['sleep', 3]], [], [['log', 'final p']]]],
        'q': [['sleep', 1], ['raise', 'KeyboardInterrupt']]}),
    ('groups in groups', {
        'main': [['try', [['group', 'g', [
            ['gspawn', 'g', 'a', 'p'], ['group', 'h', [
                ['gspawn', 'h', 'b', 'q'], ['gspawn', 'h', 'c', 'p']]]]]],
            [['ExceptionGroup', []]]], ['m', 'a', 'cancelled'],
            ['m', 'c', 'cancelled']],
        'p': [['sleep', 3]],
        'q': [['sleep', 1], ['raise', 'ValueError', 'q']]}),
    ('timeout around a group', {
        'main': [['try', [['timeout', 't', 1, [['group', 'g', [
            ['gspawn', 'g', 'a', 'p'], ['gspawn', 'g', 'b', 'p']]]]]],
            [['TimeoutError', []]]], ['current'], ['m', 'a', 'cancelled']],
        'p': [['try', [['sleep', 3]], [], [['log', 'final p']]]]}),
    ('group that is not entered', {
        'main': [['new', 'g', 'TaskGroup'], ['show', 'g'],
                 ['try', [['gspawn', 'g', 'c', 'main']],
                  [['RuntimeError', []]]]]}),
    ('lock', {
        'main': [['new', 'l', 'Lock'], ['show', 'l'], ['m', 'l', 'acquire'],
                 ['show', 'l'], ['spawn', 'a', 'p', 'A'],
                 ['spawn', 'b', 'p', 'B'], ['spawn', 'c', 'p', 'C'],
                 ['sleep', 1], ['show', 'l'], ['m', 'b', 'cancel'],
                 ['m', 'l', 'release'], ['m', 'l', 'locked'],
                 ['wait', ['a', 'b', 'c'], None], ['show', 'l'],
                 ['try', [['m', 'l', 'release']], [['RuntimeError', []]]]],
        'p': [['with', 'l', [['current'], ['sleep', 1]]], ['current']]}),
    ('lock and a waiter cancelled when it is its turn', {
        'main': [['new', 'l', 'Lock'], ['m', 'l', 'acquire'],
                 ['spawn', 'a', 'p', 'A'], ['spawn', 'b', 'p', 'B'],
                 ['sleep', 0], ['m', 'l', 'release'], ['m', 'a', 'cancel'],
                 ['wait', ['a', 'b'], None], ['m', 'l', 'locked']],
        'p': [['with', 'l', [['current']]]]}),
    ('event', {
        'main': [['new', 'e', 'Event'], ['show', 'e'], ['spawn', 'a', 'p'],
                 ['spawn', 'b', 'p'], ['sleep', 1], ['show', 'e'],
                 ['m', 'e', 'set'], ['m', 'e', 'set'], ['show', 'e'],
                 ['m', 'e', 'is_set'], ['m', 'e', 'wait'], ['sleep', 0],
                 ['show', 'e'], ['m', 'e', 'clear'], ['m', 'e', 'is_set']],
        'p': [['m', 'e', 'wait']]}),
    ('condition', {
        'main': [['new', 'c', 'Condition'], ['show', 'c'],
                 ['spawn', 'a', 'p', 'A'], ['spawn', 'b', 'p', 'B'],
                 ['spawn', 'd', 'p', 'D'], ['sleep', 1], ['show', 'c'],
                 ['with', 'c', [['m', 'c', 'notify'], ['show', 'c']]],
                 ['sleep', 1], ['with', 'c', [['m', 'c', 'notify_all'],
                                              ['m', 'c', 'locked']]],
                 ['sleep', 1], ['show', 'c'],
                 ['try', [['m', 'c', 'notify']], [['RuntimeError', []]]],
                 ['try', [['m', 'c', 'wait']], [['RuntimeError', []]]]],
        'p': [['with', 'c', [['m', 'c', 'wait'], ['current'],
                             ['sleep', 0.25]]]]}),
    ('condition with a predicate', {
        'main': [['new', 'l', 'Lock'], ['new', 'c', 'Condition', 'l'],
                 ['spawn', 'a', 'p'], ['sleep', 1],
                 ['with', 'l', [['set', 'x', 1], ['m', 'c', 'notify_all']]],
                 ['sleep', 1],
                 ['with', 'l', [['set', 'x', 2], ['m', 'c', 'notify_all']]],
                 ['await', 'a']],
        'p': [['with', 'c', [['cwait', 'c', 'x', 2]]]]}),
    ('condition is cancelled while the lock is taken', {
        'main': [['new', 'c', 'Condition'], ['spawn', 'a', 'p', 'A'],
                 ['sleep', 1], ['m', 'c', 'acquire'],
                 ['m', 'a', 'cancel', ['one']], ['sleep', 1],
                 ['m', 'a', 'cancel', ['two']], ['sleep', 1], ['show', 'a'],
                 ['m', 'c', 'release'], ['sleep', 1], ['show', 'a'],
                 ['show', 'c']],
        'p': [['with', 'c', [['m', 'c', 'wait']]]]}),
    ('semaphore', {
        'main': [['new', 's', 'Semaphore', 2], ['show', 's'],
                 ['spawn', 'a', 'p', 'A'], ['spawn', 'b', 'p', 'B'],
                 ['spawn', 'c', 'p', 'C'], ['spawn', 'd', 'p', 'D'],
                 ['sleep', 0.5], ['show', 's'], ['m', 's', 'locked'],
                 ['m', 'c', 'cancel'], ['sleep', 5], ['show', 's'],
                 ['m', 's', 'release'], ['show', 's'],
                 ['try', [['new', 'x', 'Semaphore', -1]],
                  [['ValueError', []]]]],
        'p': [['with', 's', [['current'], ['sleep', 1]]]]}),
    ('semaphore and a waiter cancelled when it is its turn', {
        'main': [['new', 's', 'Semaphore', 0], ['spawn', 'a', 'p', 'A'],
                 ['spawn', 'b', 'p', 'B'], ['sleep', 0],
                 ['m', 's', 'release'], ['m', 'a', 'cancel'], ['show', 's'],
                 ['sleep', 1], ['show', 's'], ['show', 'a'], ['show', 'b']],
        'p': [['m', 's', 'acquire'], ['current']]}),
    ('bounded semaphore', {
        'main': [['new', 's', 'BoundedSemaphore', 1], ['show', 's'],
                 ['with', 's', [['show', 's']]],
                 ['try', [['m', 's', 'release']], [['ValueError', []]]]]}),
    ('barrier', {
        'main': [['new', 'b', 'Barrier', 3], ['show', 'b'],
                 ['spawn', 'x', 'p'], ['spawn', 'y', 'p'], ['sleep', 1],
                 ['show', 'b'], ['m', 'b', 'n_waiting'],
                 ['m', 'b', 'parties'], ['spawn', 'z', 'p'], ['sleep', 1],
                 ['show', 'b'], ['spawn', 'x', 'q'], ['sleep', 1],
                 ['m', 'b', 'reset'], ['sleep', 1], ['show', 'b'],
                 ['spawn', 'x', 'q'], ['sleep', 1], ['m', 'b', 'abort'],
                 ['sleep', 1], ['m', 'b', 'broken'], ['show', 'b'],
                 ['call', 'q'], ['m', 'b', 'reset'], ['show', 'b'],
                 ['try', [['new', 'x', 'Barrier', 0]],
                  [['ValueError', []]]]],
        'p': [['m', 'b', 'wait'], ['with', 'b', []], ['log', 'through']],
        'q': [['try', [['m', 'b', 'wait']], [['BrokenBarrierError', []]]]]}),
    ('queue', {
        'main': [['new', 'q', 'Queue', 2], ['str', 'q'], ['show', 'q'],
                 ['spawn', 'a', 'p'], ['sleep', 1], ['str', 'q'],
                 ['m', 'q', 'full'], ['m', 'q', 'qsize'], ['m', 'q', 'get'],
                 ['m', 'q', 'get'], ['m', 'q', 'get'], ['str', 'q'],
                 ['m', 'q', 'empty'],
                 ['try', [['m', 'q', 'get_nowait']], [['QueueEmpty', []]]],
                 ['spawn', 'j', 'j'], ['sleep', 0], ['str', 'q'],
                 ['loop', 3, [['m', 'q', 'task_done']]], ['sleep', 1],
                 ['try', [['m', 'q', 'task_done']], [['ValueError', []]]],
                 ['m', 'q', 'put_nowait', [None]],
                 ['m', 'q', 'put_nowait', [[1, 'a']]],
                 ['try', [['m', 'q', 'put_nowait', [3]]],
                  [['QueueFull', []]]], ['str', 'q'], ['m', 'q', 'maxsize']],
        'p': [['m', 'q', 'put', ['x']], ['m', 'q', 'put', ['y']],
              ['m', 'q', 'put', ['z']], ['log', 'all in']],
        'j': [['m', 'q', 'join'], ['log', 'joined']]}),
    ('queue and cancelled getters', {
        'main': [['new', 'q', 'Queue'], ['spawn', 'a', 'p', 'A'],
                 ['spawn', 'b', 'p', 'B'], ['sleep', 1], ['str', 'q'],
                 ['m', 'q', 'put_nowait', [1]], ['m', 'a', 'cancel'],
                 ['sleep', 1], ['str', 'q'], ['show', 'a'], ['show', 'b']],
        'p': [['m', 'q', 'get'], ['current']]}),
    ('queue and cancelled putters', {
        'main': [['new', 'q', 'Queue', 1], ['m', 'q', 'put', [0]],
                 ['spawn', 'a', 'p', 'A'], ['spawn', 'b', 'p', 'B'],
                 ['sleep', 1], ['str', 'q'], ['m', 'q', 'get_nowait'],
                 ['m', 'a', 'cancel'], ['sleep', 1], ['str', 'q'],
                 ['show', 'a'], ['show', 'b']],
        'p': [['m', 'q', 'put', [5]], ['current']]}),
    ('priority queue', {
        'main': [['new', 'q', 'PriorityQueue']] +
                [['m', 'q', 'put_nowait', [v], 'x'] for v in
                 (5, 3, 8, 1.5, 9, 2, 7, 3)] + [['str', 'q']] +
                [['loop', 8, [['m', 'q', 'get']]]] +
                [['m', 'q', 'put_nowait', [{'tuple': v}], 'x'] for v in
                 ([2, 'b'], [2, 'a'], [1, 'z'], [3, ''], [1, 'y'])] +
                [['str', 'q'], ['loop', 5, [['m', 'q', 'get']]],
                 ['m', 'q', 'put', ['s']],
                 ['try', [['m', 'q', 'put', [4]]], [['TypeError', []]]],
                 ['str', 'q'], ['m', 'q', 'qsize']]}),
    ('lifo queue', {
        'main': [['new', 'q', 'LifoQueue', 3]] +
                [['m', 'q', 'put', [v]] for v in (1, 2, 3)] +
                [['str', 'q'], ['m', 'q', 'get'], ['m', 'q', 'get'],
                 ['m', 'q', 'put', [4]], ['m', 'q', 'get'],
                 ['m', 'q', 'get']]}),
    ('race', {
        'main': [['race', ['p', 'q', 'r'], None],
                 ['race', ['p', 'q', 'r'], 1],
                 ['race', ['r', 'q'], 0.25], ['race', ['p', 's'], None],
                 ['race', [], None], ['tasks']],
        'p': [['sleep', 0.5], ['raise', 'ValueError', 'p']],
        'q': [['try', [['sleep', 2]], [], [['log', 'final q']]],
              ['return', 'q']],
        'r': [['sleep', 3], ['return', 'r']],
        's': [['raise', 'RuntimeError', 's']]}),
    ('race is cancelled', {
        'main': [['spawn', 'a', 'w'], ['sleep', 1.5], ['m', 'a', 'cancel',
                                                      ['stop']],
                 ['sleep', 1], ['show', 'a']],
        'w': [['race', ['q', 'q'], 1]],
        'q': [['try', [['sleep', 2]], [], [['log', 'final q']]]]}),
    ('contexts', {
        'main': [['ctxset', 'v', 1], ['spawn', 'a', 'p'], ['ctxset', 'v', 2],
                 ['soon', 'h', 'f', [['ctxget', 'v'], ['ctxset', 'v', 9]]],
                 ['new', 'f', 'Future'],
                 ['on_done', 'f', 'cb', [['ctxget', 'v']]],
                 ['ctxset', 'v', 3], ['m', 'f', 'set_result', [0]],
                 ['call', 'q'], ['ctxget', 'v'], ['await', 'a'],
                 ['ctxget', 'v'], ['ctxget', 'w']],
        'p': [['ctxget', 'v'], ['ctxset', 'v', 'p'], ['sleep', 1],
              ['ctxget', 'v']],
        'q': [['ctxset', 'v', 'q'], ['sleep', 0.5]]}),
    ('eager tasks', {
        'main': [['eager', True], ['spawn', 'a', 'p', 'A'], ['show', 'a'],
                 ['spawn', 'b', 'q', 'B'], ['show', 'b'], ['log', 'main'],
                 ['spawn', 'c', 'r'], ['show', 'c'], ['tasks'],
                 ['await', 'b'], ['show', 'b'],
                 ['m', 'c', 'exception'], ['coro', 'x', 'p'],
                 ['coro', 'y', 'q'], ['gather', 'g', ['x', 'y']],
                 ['show', 'g'], ['await', 'g'],
                 ['group', 'h', [['gspawn', 'h', 'a', 'p'],
                                 ['gspawn', 'h', 'b', 'q']]],
                 ['eager', False], ['spawn', 'a', 'p']],
        'p': [['current'], ['tasks'], ['return', 1]],
        'q': [['current'], ['sleep', 1], ['current'], ['return', 2]],
        'r': [['raise', 'ValueError', 'r']]}),
    ('eager KeyboardInterrupt', {
        'main': [['eager', True], ['spawn', 'a', 'p']],
        'p': [['raise', 'KeyboardInterrupt']]}),
    ('coroutines that are never awaited', {
        'main': [['coro', 'a', 'main'], ['coro', 'b', 'main']]}),
    ('loops by hand', {
        'top': [['make'], ['until', 'p'], ['lspawn', 't', 'p', 'T'],
                ['until', 'q'], ['until', 't'], ['until', 't'],
                ['new', 'f', 'Future'],
                ['lsoon', 'h', 'set', [['m', 'f', 'set_result', [4]]]],
                ['until', 'f'], ['lsoon', 'h', 'stop', [['stop']]],
                ['forever'], ['lsoon', 'h', 'stop', [['stop']]],
                ['new', 'f', 'Future'], ['until', 'f'],
                ['lsoon', 'h', 'bad', [['raise', 'ValueError', 'x']]],
                ['lsoon', 'h', 'stop', [['stop'], ['soon', 'i', 'more', [
                    ['log', 'in the next run']]]]], ['forever'],
                ['until', 'q'], ['m', 'f', 'cancel'], ['until', 'f'],
                ['m', 'loop', 'close'], ['until', 'q'],
                ['m', 'loop', 'is_closed'], ['m', 'loop', 'is_running']],
        'p': [['sleep', 1], ['return', 'p']], 'q': [['log', 'q']]}),
    ('runs one after the other', {
        'top': [['run', 'p'], ['run', 'q'], ['run', 'p']],
        'p': [['current'], ['sleep', 1], ['return', 'p']],
        'q': [['raise', 'ValueError', 'q']]}),
    ('locks of two loops', {
        'top': [['new', 'l', 'Lock'], ['new', 'q', 'Queue', 1],
                ['new', 'e', 'Event'], ['run', 'p'], ['run', 'q']],
        'p': [['spawn', 'a', 'w'], ['m', 'l', 'acquire'], ['sleep', 1],
              ['m', 'l', 'release'], ['sleep', 1], ['m', 'l', 'acquire']],
        'w': [['with', 'l', [['log', 'w']]]],
        'q': [['m', 'l', 'acquire']]}),
]

Y = [['yield', 1], ['sleep', 1], ['yield', 2], ['yield', 3]]
GENERATORS = [
    ('async for', {
        'main': [['agen', 'g', 'p'], ['grepr', 'g'],
                 ['afor', 'g', [['log', 'x']]], ['anext', 'g'],
                 ['asend', 'g', 5], ['athrow', 'g', 'ValueError', 'v'],
                 ['aclose', 'g'], ['aclose', 'g'], ['anext', 'g']],
        'p': Y}),
    ('asend', {
        'main': [['agen', 'g', 'p'], ['asend', 'g', None],
                 ['asend', 'g', 'a'], ['asend', 'g', [1, 2]], ['anext', 'g'],
                 ['asend', 'g', 5]],
        'p': Y}),
    ('asend before the start', {
        'main': [['agen', 'g', 'p'],
                 ['try', [['asend', 'g', 1]], [['TypeError', []]]],
                 ['anext', 'g'], ['aclose', 'g']],
        'p': Y}),
    ('athrow', {
        'main': [['agen', 'g', 'p'], ['anext', 'g'],
                 ['athrow', 'g', 'ValueError', 'v'],
                 ['athrow', 'g', 'ValueError', 'w'],
                 ['try', [['athrow', 'g', 'KeyError', 'k']],
                  [['KeyError', []]]], ['anext', 'g'],
                 ['athrow', 'g', 'KeyError', 'k']],
        'p': [['loop', 3, [['try', [['yield', 1]], [['ValueError', [
            ['sleep', 1], ['yield', 2]]]]]]]]}),
    ('athrow before the start', {
        'main': [['agen', 'g', 'p'],
                 ['try', [['athrow', 'g', 'ValueError', 'v']],
                  [['ValueError', []]]], ['anext', 'g'],
                 ['athrow', 'g', 'ValueError', 'v'], ['aclose', 'g']],
        'p': Y}),
    ('athrow that ends the generator', {
        'main': [['agen', 'g', 'p'], ['anext', 'g'],
                 ['athrow', 'g', 'ValueError', 'v'], ['anext', 'g'],
                 ['agen', 'h', 'q'], ['anext', 'h'],
                 ['try', [['athrow', 'h', 'GeneratorExit']],
                  [['GeneratorExit', []]]],
                 ['athrow', 'h', 'ValueError', 'v'], ['anext', 'h']],
        'p': [['try', Y, [['ValueError', [['return']]]]]], 'q': Y}),
    ('aclose', {
        'main': [['agen', 'g', 'p'], ['anext', 'g'], ['aclose', 'g'],
                 ['anext', 'g'], ['athrow', 'g', 'ValueError', 'v'],
                 ['agen', 'g', 'p'], ['aclose', 'g'], ['anext', 'g']],
        'p': [['try', Y, [], [['log', 'final'], ['sleep', 2],
                              ['log', 'late']]]]}),
    ('aclose of one that goes on', {
        'main': [['agen', 'g', 'p'], ['anext', 'g'],
                 ['try', [['aclose', 'g']], [['RuntimeError', []]]],
                 ['grepr', 'g'], ['aclose', 'g'], ['athrow', 'g',
                                                   'ValueError', 'v'],
                 ['anext', 'g'], ['anext', 'g'], ['aclose', 'g']],
        'p': [['try', Y, [['GeneratorExit', [['yield', 'no']]]]],
              ['yield', 'more']]}),
    ('aclose with an error', {
        'main': [['agen', 'g', 'p'], ['anext', 'g'],
                 ['try', [['aclose', 'g']], [['ValueError', []]]],
                 ['aclose', 'g'], ['anext', 'g']],
        'p': [['try', Y, [], [['raise', 'ValueError', 'in finally']]]]}),
    ('errors in a generator', {
        'main': [['agen', 'g', 'p'], ['anext', 'g'],
                 ['try', [['anext', 'g']], [['ValueError', []]]],
                 ['anext', 'g'], ['aclose', 'g'],
                 ['agen', 'g', 'q'], ['anext', 'g'],
                 ['try', [['anext', 'g']], [['RuntimeError', []]]],
                 ['anext', 'g']],
        'p': [['yield', 1], ['raise', 'ValueError', 'x']],
        'q': [['yield', 1], ['raise', 'StopAsyncIteration']]}),
    ('two at once', {
        'main': [['agen', 'g', 'p'], ['gtask', 'a', 'g', '__anext__'],
                 ['gtask', 'b', 'g', '__anext__'],
                 ['gtask', 'c', 'g', 'aclose'],
                 ['gtask', 'd', 'g', 'athrow', 'ValueError', 'v'],
                 ['show', 'a'], ['sleep', 0.5], ['grepr', 'g'],
                 ['show', 'a'], ['show', 'b'], ['show', 'c'], ['show', 'd'],
                 ['await', 'a'], ['gtask', 'e', 'g', 'asend', 7],
                 ['await', 'e'], ['gtask', 'f', 'g', '__anext__'],
                 ['gtask', 'h', 'g', '__anext__'], ['sleep', 2],
                 ['show', 'f'], ['show', 'h']],
        'p': [['sleep', 1], *Y]}),
    ('cancelled while it waits', {
        'main': [['agen', 'g', 'p'], ['gtask', 'a', 'g', '__anext__'],
                 ['sleep', 0.5], ['m', 'a', 'cancel', ['stop']],
                 ['sleep', 0], ['show', 'a'], ['anext', 'g'],
                 ['agen', 'h', 'q'], ['gtask', 'b', 'h', '__anext__'],
                 ['sleep', 0.5], ['m', 'b', 'cancel'],
                 ['try', [['await', 'b']], [['CancelledError', []]]],
                 ['anext', 'h']],
        'p': [['try', [['sleep', 1]], [['CancelledError', [
            ['yield', 'caught']]]]], ['yield', 2]], 'q': [['sleep', 1], *Y]}),
    ('timeouts', {
        'main': [['agen', 'g', 'p'],
                 ['try', [['timeout', 't', 1, [['afor', 'g', []]]]],
                  [['TimeoutError', []]]], ['anext', 'g'],
                 ['agen', 'h', 'q'], ['afor', 'h', []]],
        'p': [['yield', 1], ['sleep', 3], ['yield', 2]],
        'q': [['try', [['timeout', 'u', 1, [['yield', 1], ['sleep', 3]]]],
               [['TimeoutError', [['yield', 'late']]]]]]}),
    ('left in the middle', {
        'main': [['agen', 'g', 'p'], ['anext', 'g'], ['drop', 'g'],
                 ['log', 'dropped'], ['tasks'], ['sleep', 0], ['tasks'],
                 ['sleep', 3], ['agen', 'g', 'p'], ['drop', 'g'],
                 ['agen', 'g', 'p'], ['anext', 'g'], ['aclose', 'g'],
                 ['drop', 'g'], ['sleep', 1], ['agen', 'g', 'q'],
                 ['anext', 'g'], ['drop', 'g'], ['sleep', 1]],
        'p': [['try', Y, [], [['log', 'final'], ['sleep', 1],
                              ['log', 'late']]]],
        'q': [['try', Y, [], [['raise', 'ValueError', 'nobody sees it']]]]}),
    ('left to the end of the run', {
        'main': [['agen', 'g', 'p'], ['agen', 'h', 'q'], ['agen', 'i', 'r'],
                 ['agen', 'j', 'p'], ['agen', 'k', 'p'], ['anext', 'h'],
                 ['anext', 'g'], ['anext', 'i'], ['anext', 'k'],
                 ['aclose', 'k'], ['log', 'end']],
        'p': [['try', Y, [], [['log', 'final'], ['sleep', 1],
                              ['log', 'late']]]],
        'q': [['try', Y, [], [['raise', 'ValueError', 'q']]]],
        'r': [['try', Y, [['GeneratorExit', [['yield', 5]]]]]]}),
    ('after the loop has closed its generators', {
        'main': [['gens_off'], ['agen', 'g', 'p'], ['anext', 'g'],
                 ['gens_off'], ['anext', 'g']], 'p': Y}),
    ('dropped after the run', {
        'top': [['make'], ['agen', 'g', 'p'], ['until', 'q'], ['drop', 'g'],
                ['log', 'dropped'], ['until', 'r'], ['until', 'r']],
        'q': [['anext', 'g']], 'r': [['sleep', 1]],
        'p': [['try', Y, [], [['log', 'final'], ['sleep', 1],
                              ['log', 'late']]]]}),
]

DEBUGGING = [
    ('texts with places', {
        'main': [['debug', True], ['new', 'f', 'Future'], ['show', 'f'],
                 ['spawn', 't', 'p'], ['show', 't'],
                 ['soon', 'h', 'cb', [['log', 'cb']]], ['show', 'h'],
                 ['later', 'i', 5, 'cb', []], ['show', 'i'],
                 ['m', 'i', 'cancel'], ['show', 'i'], ['sleep', 2],
                 ['show', 't'], ['debug', False], ['new', 'g', 'Future'],
                 ['show', 'g'], ['show', 'f']],
        'p': [['sleep', 1]]}),
    ('errors with places', {
        'main': [['debug', True], ['new', 'f', 'Future'],
                 ['m', 'f', 'set_exception', ['ValueError', 'f']],
                 ['spawn', 't', 'p'],
                 ['soon', 'h', 'cb', [['raise', 'KeyError', 'k']]],
                 ['sleep', 1], ['coro', 'c', 'p'], ['drop', 'c']],
        'p': [['raise', 'ValueError', 'p']]}),
    ('slow callbacks', {
        'main': [['debug', True], ['spawn', 't', 'p', 'slow'],
                 ['soon', 'h', 'cb', [['tick', 2]]], ['sleep', 1],
                 ['spawn', 'u', 'q', 'fast'], ['spawn', 'v', 'r', 'ends'],
                 ['await', 'v'], ['debug', False], ['tick', 1],
                 ['sleep', 1]],
        'p': [['tick', 0.5], ['sleep', 0], ['tick', 0.25]],
        'q': [['tick', 0.05]], 'r': [['tick', 0.1]]}),
    ('loops in debug mode', {
        'top': [['debug', True], ['make'], ['debug', True], ['until', 'p'],
                ['lsoon', 'h', 'stop', [['stop']]], ['show', 'h'],
                ['forever'], ['coro', 'c', 'p'], ['drop', 'c'],
                ['until', 'q'], ['lspawn', 't', 'p'],
                ['m', 'loop', 'close']],
        'p': [['sleep', 1]], 'q': [['coro', 'c', 'p'], ['drop', 'c']]}),
    ('stacks', {
        'main': [['spawn', 'a', 'p'], ['stack', 'a'], ['sleep', 1],
                 ['stack', 'a'], ['stack', 'a', 0], ['stack', 'a', 1],
                 ['spawn', 'b', 'q'], ['sleep', 1], ['stack', 'b'],
                 ['stack', 'b', 0], ['stack', 'b', 1], ['sleep', 3],
                 ['stack', 'a'], ['spawn', 'c', 'r'], ['await', 'c'],
                 ['spawn', 'd', 'p'], ['sleep', 1], ['m', 'd', 'cancel'],
                 ['sleep', 0], ['stack', 'd']],
        'p': [['sleep', 4]], 'q': [['raise', 'ValueError', 'bad']],
        'r': [['stack', 'c'], ['stack', 'c', 1]]}),
]


# ---- random programs

DELAYS = [0, 0.1, 0.2, 0.25, 0.5, 0.5, 1, 1, 1.5, 2]


class Maker:
    """The procedures p1, p2... start only later ones, so programs end."""
    def __init__(self, seed):
        self.r = random.Random(seed)
        self.count = self.r.randint(2, 6)
        self.names = 0
        self.objects = {}

    def make(self):
        r = self.r
        start = []
        for name, cls, args in (
                ('l', 'Lock', ()), ('e', 'Event', ()), ('c', 'Condition', ()),
                ('s', 'Semaphore', (r.randint(0, 2),)),
                ('b', 'Barrier', (r.randint(1, 3),)),
                ('q', r.choice(['Queue', 'PriorityQueue', 'LifoQueue']),
                 (r.randint(0, 2),)), ('f', 'Future', ()),
                ('k', 'Future', ())):
            if r.random() < 0.5:
                self.objects[name] = cls
                start.append(['new', name, cls, *args])
        if r.random() < 0.15:
            start.append(['eager', True])
        self.left = {i: r.randint(2, 6) for i in range(self.count + 1)}
        self.tasks = []
        procs = {}
        self.at = 0
        for i in range(r.randint(2, 4)):
            start.append(self.a_spawn(0))
        body = []
        for i in range(r.randint(4, 9)):
            s = self.statement(0, False)
            if s and r.random() < 0.7:
                s = ['try', [s], [[r.choice(['Exception', '*']), []]]]
            if s:
                body.append(s)
        procs['main'] = start + body
        for self.at in range(1, self.count + 1):
            procs['p%d' % self.at] = self.block(0, 5)
        return procs

    def block(self, depth, most, handler=False):
        body = [self.statement(depth, handler) for i in
                range(self.r.randint(1, most))]
        return [s for s in body if s]

    def later(self):
        """a procedure this one may start"""
        if self.at >= self.count:
            return None
        return 'p%d' % self.r.randint(self.at + 1, self.count)

    def task(self):
        return self.r.choice(self.tasks) if self.tasks else 't1'

    def name(self, kind='t'):
        self.names += 1
        name = kind + str(self.names)
        if kind == 't':
            self.tasks.append(name)
        return name

    def statement(self, depth, handler):
        r = self.r
        kinds = ['sleep'] * 5 + ['spawn'] * 6 + ['await'] * 3 + [
            'cancel', 'cancel', 'cancel', 'log', 'show', 'show', 'raise',
            'method', 'method', 'method', 'method', 'method', 'method',
            'method', 'method', 'gather', 'gather', 'wait', 'wait',
            'wait_for', 'wait_for', 'shield', 'completed', 'later', 'done',
            'call', 'call', 'return', 'uncancel', 'race']
        if depth < 3:
            kinds += ['try'] * 7 + ['timeout'] * 4 + ['group'] * 4 + [
                'with', 'with', 'loop']
        if handler:
            kinds += ['reraise'] * 8
        s = getattr(self, 'a_' + r.choice(kinds))(depth)
        if s and s[0] in ('await', 'm', 'call', 'with') and r.random() < 0.5:
            # it may wait for ever
            s = ['timeout', self.name('o'), r.choice(DELAYS[1:]), [s]]
            if r.random() < 0.6:
                s = ['try', [s], [['TimeoutError', []]]]
        return s

    def a_sleep(self, depth):
        return ['sleep', self.r.choice(DELAYS)]

    def a_log(self, depth):
        return ['log', 'line %d' % self.r.randint(1, 99)]

    def a_show(self, depth):
        return ['show', self.r.choice([self.task(), self.task(), *self.objects
                                       ])]

    def a_spawn(self, depth):
        proc = self.later()
        return proc and ['spawn', self.name(), proc]

    def a_call(self, depth):
        proc = self.later()
        return proc and ['call', proc]

    def a_await(self, depth):
        return ['await', self.task()]

    def a_cancel(self, depth):
        args = ['m%d' % self.r.randint(1, 9)] if self.r.random() < 0.3 else []
        return ['m', self.task(), 'cancel', args]

    def a_uncancel(self, depth):
        return ['m', self.task(), self.r.choice(['uncancel', 'cancelling',
                                                 'done'])]

    def a_raise(self, depth):
        return ['raise', self.r.choice(['ValueError', 'ValueError',
                                        'RuntimeError', 'CancelledError']),
                'e%d' % self.r.randint(1, 9)]

    def a_reraise(self, depth):
        return ['reraise']

    def a_return(self, depth):
        return ['return', self.r.randint(1, 99)]

    def a_method(self, depth):
        r = self.r
        if not self.objects:
            return None
        name = r.choice(list(self.objects))
        cls = self.objects[name]
        if cls == 'Future':
            return r.choice([
                ['await', name], ['await', name],
                ['m', name, 'set_result', [r.randint(1, 9)]],
                ['m', name, 'set_exception', ['ValueError', name]],
                ['m', name, 'cancel']])
        methods = {
            'Lock': ['acquire', 'release', 'release'],
            'Semaphore': ['acquire', 'acquire', 'release', 'release'],
            'Event': ['wait', 'wait', 'set', 'set', 'clear'],
            'Condition': ['wait', 'notify', 'notify_all'],
            'Barrier': ['wait', 'wait', 'wait', 'wait', 'reset', 'abort'],
        }.get(cls, ['get', 'get', 'put', 'put', 'put_nowait', 'get_nowait',
                    'task_done', 'join'])
        method = r.choice(methods)
        args = [r.randint(1, 9)] if method.startswith('put') else []
        s = ['m', name, method, args]
        if cls == 'Condition' and r.random() < 0.95:
            s = ['with', name, [s]]
        return s

    def some(self):
        return [self.task() for i in range(self.r.randint(1, 3))]

    def a_gather(self, depth):
        name = self.name()
        self.tasks.remove(name)
        s = ['gather', name, self.some(), self.r.random() < 0.4]
        self.tasks.append(name)
        return s

    def a_wait(self, depth):
        return ['wait', self.some(), self.r.choice([None, *DELAYS]),
                self.r.choice(['FIRST_COMPLETED', 'FIRST_EXCEPTION',
                               'ALL_COMPLETED'])]

    def a_wait_for(self, depth):
        return ['wait_for', self.task(), self.r.choice([None, *DELAYS])]

    def a_shield(self, depth):
        what = self.task()
        return ['shield', self.name(), what]

    def a_completed(self, depth):
        return ['completed', self.some(), self.r.choice([None, *DELAYS])]

    def a_race(self, depth):
        if self.at + 1 >= self.count:
            return None
        return ['race', [self.later() for i in range(self.r.randint(1, 3))],
                self.r.choice([None, 0.1, 0.5, 1])]

    def callback(self):
        r = self.r
        return [r.choice([
            ['log', 'callback'], ['m', self.task(), 'cancel'],
            ['raise', 'ValueError', 'callback'], ['current'],
            ['log', 'callback %d' % r.randint(1, 9)]])]

    def a_later(self, depth):
        body = self.callback()
        name = self.name('h')
        return ['later', name, self.r.choice(DELAYS), 'f' + name, body]

    def a_done(self, depth):
        body = self.callback()
        return ['on_done', self.task(), 'f' + self.name('d'), body]

    def a_try(self, depth):
        r = self.r
        handlers = []
        for cls in 'ValueError', 'CancelledError', 'TimeoutError', \
                'ExceptionGroup', 'Exception', '*':
            if r.random() < 0.4:
                handlers.append([cls, self.block(depth + 1, 2, True)
                                 if r.random() < 0.7 else []])
        final = self.block(depth + 1, 2) if r.random() < 0.4 else []
        final = [s for s in final if s[0] in ('log', 'show', 'sleep', 'm')]
        return ['try', self.block(depth + 1, 4), handlers, final]

    def a_timeout(self, depth):
        name = self.name('o')
        body = self.block(depth + 1, 4)
        if self.r.random() < 0.3:
            body.insert(self.r.randint(0, len(body)), [
                'm', name, 'reschedule', [self.r.choice([None, 1, 2, 3])]])
        return ['timeout', name, self.r.choice([None, *DELAYS]), body]

    def a_group(self, depth):
        name = self.name('g')
        body = self.block(depth + 1, 3)
        for i in range(self.r.randint(1, 3)):
            proc = self.later()
            if proc:
                body.insert(self.r.randint(0, len(body)), [
                    'gspawn', name, self.name(), proc])
        return ['group', name, body]

    def a_with(self, depth):
        names = [n for n in self.objects if n in 'lsbc']
        if not names:
            return None
        return ['with', self.r.choice(names), self.block(depth + 1, 2)]

    def a_loop(self, depth):
        return ['loop', self.r.randint(2, 3), self.block(depth + 1, 2)]


class GeneratorMaker(Maker):
    """g1... are generators, that the procedures use"""
    def make(self):
        self.generators = self.r.randint(1, 3)
        procs = super().make()
        self.count += 1
        main = [['agen', 'n%d' % i, 'g%d' % i]
                for i in range(1, self.generators + 1)]
        procs['main'] = main + procs['main']
        for i in range(1, self.generators + 1):
            procs['g%d' % i] = self.body(0)
        return procs

    def body(self, depth):
        r = self.r
        out = []
        for i in range(r.randint(2, 4)):
            kind = r.choice(['yield'] * 6 + ['sleep'] * 3 + [
                'log', 'raise', 'return'] + ['try', 'try', 'try', 'loop',
                                             'timeout'] * (depth < 2))
            if kind == 'yield':
                out.append(['yield', r.randint(1, 99)])
            elif kind == 'sleep':
                out.append(['sleep', r.choice(DELAYS)])
            elif kind == 'log':
                out.append(self.a_log(depth))
            elif kind == 'raise':
                out.append(['raise', r.choice(['ValueError', 'RuntimeError',
                                               'CancelledError']), 'gen'])
                if depth:
                    break
                out.pop()
            elif kind == 'return' and depth:
                out.append(['return'])
                break
            elif kind == 'loop':
                out.append(['loop', 2, self.body(depth + 1)])
            elif kind == 'timeout':
                out.append(['timeout', self.name('o'), r.choice(DELAYS[1:]),
                            self.body(depth + 1)])
            elif kind == 'try':
                handlers = [[cls, self.body(depth + 1)
                             if r.random() < 0.6 else []] for cls in (
                    'ValueError', 'CancelledError', 'GeneratorExit',
                    'Exception') if r.random() < 0.35]
                out.append(['try', self.body(depth + 1), handlers,
                            [['log', 'final'], ['sleep', r.choice(DELAYS)]]
                            if r.random() < 0.5 else []])
        return out

    def statement(self, depth, handler):
        r = self.r
        if r.random() > 0.5:
            return super().statement(depth, handler)
        g = 'n%d' % r.randint(1, self.generators)
        kind = r.choice(['anext'] * 5 + ['asend', 'athrow', 'aclose', 'afor',
                                         'afor', 'gtask', 'gtask', 'drop',
                                         'again'])
        if kind == 'asend':
            s = [kind, g, r.choice([None, 1, 'x'])]
        elif kind == 'athrow':
            s = [kind, g, r.choice(['ValueError', 'CancelledError',
                                    'GeneratorExit']), 'thrown']
        elif kind == 'afor':
            s = [kind, g, self.block(3, 1)]
        elif kind == 'gtask':
            method = r.choice(['__anext__'] * 3 + ['aclose'])
            return [kind, self.name(), g, method]
        elif kind == 'again':
            return ['agen', g, 'g' + g[1:]]
        else:
            s = [kind, g]
        if r.random() < 0.5 and kind != 'drop':
            return ['try', [s], [[r.choice(['Exception', '*']), []]]]
        return s


def run(source):
    program = Program(json.loads(json.dumps(source)))
    hooked = warnings.showwarning
    warnings.simplefilter('always')
    warnings.showwarning = lambda message, category, *a, **kw: \
        program.late.append(clean('%s %s' % (category.__name__, message)))
    hook = sys.unraisablehook
    sys.unraisablehook = lambda u: program.late.append('unraisable')
    try:
        log = program.start()
        return None if program.failed else log
    finally:
        warnings.showwarning = hooked
        sys.unraisablehook = hook


def main():
    prepare()
    logger = logging.getLogger('asyncio')
    logger.addHandler(Handler())
    logger.propagate = False
    steps = [('', 'programs')]
    seen = set()
    for title, source in PROGRAMS:
        log = run(source)
        if '-v' in sys.argv:
            print('=', title, '\n' + log)
        source = {'title': title, **source}
        steps.append((json.dumps(source, separators=(',', ':')), log))
    add_random(steps, seen, 'random programs', Maker, RANDOM_PROGRAMS)
    for title, source in GENERATORS + DEBUGGING:
        source = {'title': title, **source}
        log = run(source)
        assert log, title
        steps.append((json.dumps(source, separators=(',', ':')), log))
    add_random(steps, seen, 'random programs with generators',
               GeneratorMaker, RANDOM_GENERATORS)
    path = os.path.join(netscript.UNITS, 'Asyncio', 'asyncio_goldens.inc')
    quote = netscript.quote
    with open(path, 'w', newline='\n') as f:
        f.write('{ Generated by src/asyncio_goldens.py from CPython 3.12. '
                'Do not edit. }\nconst\n')
        f.write('  STEPS: array[0..%d] of TKitStep = (\n' % (len(steps) - 1))
        f.write(',\n'.join('  (C: %s;\n    R: %s)' % (quote(c), quote(r))
                           for c, r in steps) + ');\n')
    print(len(steps), 'steps')


def add_random(steps, seen, title, maker, wanted):
    steps.append(('', title))
    seed = count = 0
    while count < wanted:
        seed += 1
        source = maker(seed).make()
        text = json.dumps(source, separators=(',', ':'))
        log = run(source)
        # objects in cycles are freed at an unknown time, and short programs
        # tell nothing
        if '-v' in sys.argv:
            print(seed, len(log or ''), flush=True)
        if not log or 'destroyed but' in log or 'unraisable' in log or \
                log.count('\n') < 8 or log in seen:
            continue
        seen.add(log)
        count += 1
        steps.append((text, log))


if __name__ == '__main__':
    main()
