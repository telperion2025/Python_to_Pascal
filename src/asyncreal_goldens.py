"""Generate units/fpc/Asyncio/asyncreal_goldens.inc from CPython 3.12.

    LIB=<Lib of the 3.12 branch> python3.12 src/asyncreal_goldens.py

Each function below that ends in _scene uses asyncio with threads, signals,
the clock or loops made by hand, and logs what happens. The procedure with
the same name in test_Asyncio.pas (asyncreal_program.inc) does the same. A
scene of POSIX does not run on Windows."""

import concurrent.futures
import contextvars
import gc
import logging
import os
import re
import signal
import socket
import sys
import threading
import time
import warnings

import netscript

sys.modules['_asyncio'] = None
asyncio = netscript.module('asyncio')

LOG = []
POSIX = 'signals', 'interrupt', 'interrupted_twice', 'interrupt_caught'


def log(*args):
    LOG.append(' '.join(str(a) for a in args))


def attempt(name, fn):
    try:
        log(name, repr(fn()))
    except BaseException as e:
        log(name, '!%r' % e)


async def wait(name, what):
    try:
        log(name, repr(await what))
    except BaseException as e:
        log(name, '!%r' % e)


def handler(loop, context):
    log('handler', clean(context['message']), '|',
        repr(context.get('exception')))


class Handler(logging.Handler):
    def emit(self, record):
        log(record.levelname, clean(record.getMessage()))


def clean(text):
    text = re.sub(r' at [^ >]*:\d+', '', text)
    text = re.sub(r' created\b', '', text)
    text = re.sub(r'\w+_scene\.<locals>\.(run\.<locals>\.)?', '', text)
    text = re.sub(r'when=[0-9.]*', 'when=T', text)
    return re.sub(r'took \d\.\d*', 'took T', text)


# ---- threads

def to_thread_scene():
    var = contextvars.ContextVar('var')
    main = threading.get_ident()

    def work(a, b):
        log('work', a + b, var.get(), threading.get_ident() == main)
        var.set('changed')
        return a * b

    def fail():
        raise ValueError('failed')

    async def run():
        var.set('mine')
        await wait('call', asyncio.to_thread(work, 3, 4))
        log('var', var.get())
        await wait('fail', asyncio.to_thread(fail))

    asyncio.run(run())


def executor_scene():
    go = threading.Event()

    def block():
        go.wait()
        return 'released'

    def quick():
        return 'quick'

    async def run():
        loop = asyncio.get_running_loop()
        pool = concurrent.futures.ThreadPoolExecutor(1)
        a = loop.run_in_executor(pool, block)
        b = loop.run_in_executor(pool, quick)
        c = loop.run_in_executor(pool, quick)
        await asyncio.sleep(0.05)
        log('cancel', b.cancel(), b.cancelled(), b.cancel())
        await wait('b', b)
        log('done', a.done(), c.done())
        go.set()
        await wait('a', a)
        await wait('c', c)
        log('cancel', c.cancel())
        pool.shutdown()
        try:
            loop.run_in_executor(pool, quick)
        except RuntimeError as e:
            log('after', repr(e))
        await wait('default', loop.run_in_executor(None, quick))
        await loop.shutdown_default_executor()
        try:
            loop.run_in_executor(None, quick)
        except RuntimeError as e:
            log('after', repr(e))
        await wait('own', asyncio.gather(a, c))

    asyncio.run(run())


def default_executor_scene():
    def quick():
        return threading.current_thread().name

    def slow():
        time.sleep(0.4)

    async def run():
        loop = asyncio.get_running_loop()
        loop.set_default_executor(concurrent.futures.ThreadPoolExecutor(
            1, thread_name_prefix='mine'))
        await wait('name', loop.run_in_executor(None, quick))
        loop.run_in_executor(None, slow)
        await asyncio.sleep(0.02)
        with warnings.catch_warnings(record=True) as caught:
            warnings.simplefilter('always')
            await loop.shutdown_default_executor(0.05)
        for w in caught:
            log(w.category.__name__, w.message)

    asyncio.run(run())


def threadsafe_scene():
    async def run():
        loop = asyncio.get_running_loop()
        done = asyncio.Event()

        def ready():
            log('ready')
            done.set()

        def thread():
            time.sleep(0.05)
            loop.call_soon_threadsafe(ready)

        t = threading.Thread(target=thread)
        t.start()
        await wait('event', asyncio.wait_for(done.wait(), 5))
        t.join()

    asyncio.run(run())


def run_threadsafe_scene():
    async def value():
        await asyncio.sleep(0.01)
        return 'value'

    async def fail():
        await asyncio.sleep(0)
        raise ValueError('failed')

    async def forever():
        try:
            await asyncio.sleep(100)
        except asyncio.CancelledError:
            ended.append('forever cancelled')
            raise

    def thread(loop):
        attempt('value', lambda: asyncio.run_coroutine_threadsafe(
            value(), loop).result())
        attempt('fail', lambda: asyncio.run_coroutine_threadsafe(
            fail(), loop).result())
        f = asyncio.run_coroutine_threadsafe(forever(), loop)
        attempt('timeout', lambda: f.result(0.05))
        log('done', f.done())
        log('cancel', f.cancel(), f.done())
        time.sleep(0.1)
        attempt('cancelled', f.result)

    async def run():
        loop = asyncio.get_running_loop()
        t = threading.Thread(target=thread, args=(loop,))
        t.start()
        while t.is_alive():
            await asyncio.sleep(0.01)
        t.join()
        await asyncio.sleep(0)

    ended = []
    asyncio.run(run())
    log(*ended)


# ---- files

def readers_scene():
    a, b = socket.socketpair()
    a.setblocking(False)
    b.setblocking(False)

    async def run():
        loop = asyncio.get_running_loop()

        def read():
            log('read', a.recv(100))

        def other():
            log('other', a.recv(100))

        def write():
            log('write')
            loop.remove_writer(a)

        log('remove', loop.remove_reader(a), loop.remove_writer(a))
        loop.add_reader(a, read)
        b.send(b'one')
        await asyncio.sleep(0.03)
        loop.add_writer(a, write)
        await asyncio.sleep(0.03)
        loop.add_reader(a, other)
        b.send(b'two')
        await asyncio.sleep(0.03)
        loop.add_writer(a, write)
        log('remove', loop.remove_reader(a), loop.remove_reader(a))
        b.send(b'three')
        await asyncio.sleep(0.03)
        loop.add_reader(a, read)
        b.close()
        await asyncio.sleep(0)
        await asyncio.sleep(0)
        log('remove', loop.remove_reader(a), loop.remove_writer(a))
        return loop

    loop = asyncio.run(run())
    log('closed', loop.remove_reader(a), loop.remove_writer(a))
    attempt('add', lambda: loop.add_reader(a, print))
    attempt('add', lambda: loop.add_writer(a, print))
    a.close()


# ---- signals

def signals_scene():
    async def run():
        loop = asyncio.get_running_loop()

        def usr1():
            log('usr1')

        def usr2():
            log('usr2')

        def fail():
            raise ValueError('in handler')

        loop.set_exception_handler(handler)
        loop.add_signal_handler(signal.SIGUSR1, usr1)
        loop.add_signal_handler(signal.SIGUSR2, usr2)
        os.kill(os.getpid(), signal.SIGUSR1)
        await asyncio.sleep(0.03)
        os.kill(os.getpid(), signal.SIGUSR2)
        await asyncio.sleep(0.03)
        loop.add_signal_handler(signal.SIGUSR1, fail)
        os.kill(os.getpid(), signal.SIGUSR1)
        await asyncio.sleep(0.03)
        log('remove', loop.remove_signal_handler(signal.SIGUSR1),
            loop.remove_signal_handler(signal.SIGUSR1))
        log('default', signal.getsignal(signal.SIGUSR1) == signal.SIG_DFL,
            signal.getsignal(signal.SIGUSR2) == signal.SIG_DFL)
        attempt('kill', lambda: loop.add_signal_handler(signal.SIGKILL,
                                                        usr1))
        attempt('range', lambda: loop.add_signal_handler(1000, usr1))
        attempt('remove', lambda: loop.remove_signal_handler(0))

        def thread():
            attempt('thread', lambda: loop.add_signal_handler(
                signal.SIGHUP, usr1))

        t = threading.Thread(target=thread)
        t.start()
        t.join()

    asyncio.run(run())
    log('default', signal.getsignal(signal.SIGUSR2) == signal.SIG_DFL)


def interrupt_scene():
    async def run():
        try:
            asyncio.get_running_loop().call_later(
                0.02, os.kill, os.getpid(), signal.SIGINT)
            await asyncio.sleep(10)
        except asyncio.CancelledError as e:
            log('cancelled', repr(e))
            raise

    attempt('run', lambda: asyncio.run(run()))


def interrupt_caught_scene():
    async def run():
        try:
            asyncio.get_running_loop().call_later(
                0.02, os.kill, os.getpid(), signal.SIGINT)
            await asyncio.sleep(10)
        except asyncio.CancelledError:
            log('caught')
        return 'result'

    attempt('run', lambda: asyncio.run(run()))


def interrupted_twice_scene():
    async def run():
        try:
            os.kill(os.getpid(), signal.SIGINT)
            log('once')
            await asyncio.sleep(10)
        except asyncio.CancelledError:
            log('cancelled')
            os.kill(os.getpid(), signal.SIGINT)
            log('not here')

    attempt('run', lambda: asyncio.run(run()))


# ---- debug mode and exceptions

def debug_scene():
    async def run():
        loop = asyncio.get_running_loop()
        loop.slow_callback_duration = 0.2
        log('debug', loop.get_debug())

        def slow():
            time.sleep(0.3)

        def soon():
            log('soon')

        loop.call_soon(slow)
        await asyncio.sleep(0.01)
        h = loop.call_later(10, soon)
        log(clean(repr(h)))
        h.cancel()
        log(clean(repr(h)), h.cancelled())
        h = loop.call_soon(soon)
        h.cancel()
        log(clean(repr(h)))

        def thread():
            attempt('soon', lambda: loop.call_soon(soon))
            attempt('later', lambda: loop.call_later(1, soon))
            loop.call_soon_threadsafe(soon)

        t = threading.Thread(target=thread)
        t.start()
        t.join()
        await asyncio.sleep(0)

    asyncio.run(run(), debug=True)
    log('off')

    async def off():
        log('debug', asyncio.get_running_loop().get_debug())

    asyncio.run(off())


def handlers_scene():
    async def run():
        loop = asyncio.get_running_loop()

        def broken(loop, context):
            raise KeyError('broken')

        def fail():
            raise ValueError('failed')

        log('none', loop.get_exception_handler() is None)
        loop.call_soon(fail)
        await asyncio.sleep(0)
        loop.set_exception_handler(handler)
        loop.call_soon(fail)
        await asyncio.sleep(0)
        loop.call_exception_handler({'message': 'by hand'})
        loop.call_exception_handler({'message': 'with exception',
                                     'exception': OSError(2, 'no')})
        loop.set_exception_handler(broken)
        loop.call_soon(fail)
        await asyncio.sleep(0)
        loop.set_exception_handler(None)
        loop.call_exception_handler({'message': 'default'})

    asyncio.run(run())


def never_retrieved_scene():
    async def fail():
        raise ValueError('failed')

    async def run():
        loop = asyncio.get_running_loop()
        loop.set_exception_handler(handler)
        t = asyncio.create_task(fail())
        await asyncio.sleep(0)
        await asyncio.sleep(0)
        del t
        gc.collect()
        f = loop.create_future()
        f.set_exception(OSError('lost'))
        del f
        gc.collect()

    asyncio.run(run())


def leftovers_scene():
    async def patient(name):
        try:
            await asyncio.sleep(100)
        except asyncio.CancelledError:
            names.append(name)
            raise

    async def rude():
        try:
            await asyncio.sleep(100)
        finally:
            raise ValueError('rude')

    tasks = []
    names = []

    async def run():
        asyncio.get_running_loop().set_exception_handler(handler)
        for name in 'abc':
            tasks.append(asyncio.create_task(patient(name)))
            await asyncio.sleep(0)
        tasks.append(asyncio.create_task(rude()))
        await asyncio.sleep(0)
        return 'end'

    attempt('run', lambda: asyncio.run(run()))
    log(sorted(names), [t.cancelled() for t in tasks])


# ---- loops

def loops_scene():
    async def value():
        return 5

    async def fail():
        raise ValueError('failed')

    loop = asyncio.new_event_loop()
    loop.set_exception_handler(handler)
    log(loop.is_running(), loop.is_closed())
    attempt('value', lambda: loop.run_until_complete(value()))
    attempt('fail', lambda: loop.run_until_complete(fail()))

    def nested():
        log('running', loop.is_running())
        attempt('forever', loop.run_forever)
        attempt('close', loop.close)
        other = asyncio.new_event_loop()
        attempt('other', other.run_forever)
        other.close()
        loop.stop()
        loop.call_soon(after)

    def after():
        log('after')

    loop.call_soon(nested)
    loop.run_forever()
    log('stopped', loop.is_running())
    loop.stop()
    loop.run_forever()
    f = loop.create_future()
    loop.call_soon(loop.stop)
    attempt('future', lambda: loop.run_until_complete(f))
    f.cancel()
    attempt('future', lambda: loop.run_until_complete(f))
    other = asyncio.new_event_loop()
    g = other.create_future()
    other.close()
    attempt('no loop', asyncio.get_running_loop)
    loop.close()
    loop.close()
    log(loop.is_running(), loop.is_closed())
    attempt('soon', lambda: loop.call_soon(after))
    attempt('later', lambda: loop.call_later(1, after))
    attempt('forever', loop.run_forever)
    attempt('future', lambda: loop.run_until_complete(g))
    attempt('threadsafe', lambda: loop.call_soon_threadsafe(after))
    attempt('executor', lambda: loop.run_in_executor(None, after))


def clock_scene():
    async def run():
        loop = asyncio.get_running_loop()
        t = loop.time()
        log(abs(t - time.monotonic()) < 1)
        order = []

        def one():
            order.append(1)

        def two():
            order.append(2)

        def three():
            order.append(3)

        loop.call_at(t + 0.06, three)
        loop.call_later(0.04, two)
        loop.call_at(t + 0.02, one)
        await asyncio.sleep(0.1)
        log(order, 0.09 < loop.time() - t < 2)
        t = loop.time()
        await wait('timeout', asyncio.wait_for(asyncio.sleep(5), 0.03))
        log(0.029 < loop.time() - t < 2)

    asyncio.run(run())


def runner_scene():
    var = contextvars.ContextVar('var', default='default')

    async def put(v):
        old = var.get()
        var.set(v)
        return old

    async def get():
        return var.get()

    async def fail():
        raise ValueError('failed')

    r = asyncio.Runner()
    attempt('one', lambda: r.run(put('one')))
    attempt('two', lambda: r.run(put('two')))
    attempt('own', lambda: r.run(get(), context=contextvars.copy_context()))
    attempt('fail', lambda: r.run(fail()))
    attempt('get', lambda: r.run(get()))
    loop = r.get_loop()
    log(loop.is_closed(), loop is r.get_loop())
    log('outside', var.get())

    async def inside():
        def again():
            c = get()
            try:
                return r.run(c)
            finally:
                c.close()

        def new():
            c = get()
            try:
                return asyncio.run(c)
            finally:
                c.close()

        attempt('again', again)
        attempt('new', new)

    r.run(inside())
    r.close()
    r.close()
    log(loop.is_closed())
    attempt('closed', r.get_loop)
    r = asyncio.Runner()
    r.close()
    log('unused', r.get_loop().is_closed())
    r.close()


def main():
    logger = logging.getLogger('asyncio')
    logger.addHandler(Handler(logging.WARNING))
    logger.propagate = False
    warnings.simplefilter('ignore')
    steps = []
    for name, scene in list(globals().items()):
        if not name.endswith('_scene'):
            continue
        name = name[:-6]
        logs = set()
        for _ in range(3):
            LOG.clear()
            scene()
            gc.collect()
            logs.add('\n'.join(LOG))
        if '-v' in sys.argv or len(logs) > 1:
            print('=', name, '(unstable)' * (len(logs) > 1))
            print('\n--\n'.join(logs), flush=True)
        steps.append((name + ' posix' * (name in POSIX), logs.pop()))
    path = os.path.join(netscript.UNITS, 'Asyncio', 'asyncreal_goldens.inc')
    quote = netscript.quote
    with open(path, 'w', newline='\n') as f:
        f.write('{ Generated by src/asyncreal_goldens.py from CPython 3.12. '
                'Do not edit. }\nconst\n')
        f.write('  SCENES: array[0..%d] of TKitStep = (\n' %
                (len(steps) - 1))
        f.write(',\n'.join('  (C: %s;\n    R: %s)' % (quote(c), quote(r))
                           for c, r in steps) + ');\n')
    print(len(steps), 'scenes')


if __name__ == '__main__':
    main()
