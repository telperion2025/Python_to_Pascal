"""Record what a fork does to the module threading, thread-local objects of a
subclass, and the old names of the methods, as goldens for the unit Threading.

Run with CPython 3.12 on Linux (the checked-in .inc was made with 3.12.13):

    python3.12 src/thread_fork_goldens.py

Writes units/fpc/Threading/thread_fork_goldens.inc: the lines that
units/fpc/Threading/test_ThreadFork.pas, the same program in Pascal, prints.
"""

import _thread
import os
import re
import sys
import threading
import warnings
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pascal_literals import pas  # noqa: E402

OUT = (Path(__file__).resolve().parents[1] / 'units' / 'fpc' / 'Threading' /
       'thread_fork_goldens.inc')
LINES = []


def log(text):
    LINES.append(re.sub(r'\d{6,}', 'ID', text))


def in_child(report):
    """Forks; the child's lines come back through a pipe."""
    r, w = os.pipe()
    pid = os.fork()
    if pid == 0:
        os.close(r)
        del LINES[:]
        try:
            report()
        except BaseException as e:
            log('%s: %s' % (type(e).__name__, e))
        os.write(w, '\n'.join(LINES).encode())
        os._exit(7)
    os.close(w)
    data = b''
    while part := os.read(r, 65536):
        data += part
    os.close(r)
    LINES.extend(data.decode().split('\n'))
    log('exit %d' % os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1]))


def state(title):
    me = threading.current_thread()
    log(title)
    log('current %s daemon %s' % (me, me.daemon))
    log('is main %s' % (me is threading.main_thread()))
    log('ident %s' % (me.ident == threading.get_ident()))
    log('count %d: %s' % (threading.active_count(), ', '.join(
        t.name for t in threading.enumerate())))


def new_thread():
    t = threading.Thread(target=lambda: log('in ' + threading.current_thread()
                                            .name), name='child-thread')
    t.start()
    t.join()
    log('done %s' % t)


held = threading.Event()
go_on = threading.Event()
lock = threading.Lock()
condition = threading.Condition()


def holder():
    with lock:
        with condition:
            held.set()
            go_on.wait()


def fork_in_main():
    worker = threading.Thread(target=holder, name='holder')
    unstarted = threading.Thread(name='unstarted')
    worker.start()
    held.wait()

    def report():
        state('main forked')
        log('worker %s alive %s' % (worker, worker.is_alive()))
        worker.join()
        worker.join(0.5)
        log('unstarted %s alive %s' % (unstarted, unstarted.is_alive()))
        log('lock %s' % lock.locked())
        lock._at_fork_reinit()
        condition._at_fork_reinit()
        log('lock %s, taken %s' % (lock.locked(), lock.acquire(False)))
        log('condition taken %s' % condition.acquire(False))
        go_on._at_fork_reinit()
        log('event %s' % go_on.is_set())
        new_thread()

    state('before')
    in_child(report)
    go_on.set()
    worker.join()
    state('after')


def fork_in_thread():
    main = threading.main_thread()

    def report():
        state('thread forked')
        log('old main %s alive %s' % (main, main.is_alive()))
        main.join()
        new_thread()

    t = threading.Thread(target=lambda: in_child(report), name='forker',
                         daemon=True)
    t.start()
    t.join()


def fork_in_dummy():
    done = _thread.allocate_lock()
    done.acquire()

    def run(known):
        if known:
            me = threading.current_thread()
            log('dummy %s daemon %s' % (type(me).__name__, me.daemon))
        in_child(lambda: (state('dummy forked'), log(type(
            threading.current_thread()).__name__), new_thread()))
        done.release()

    for known in (False, True):
        _thread.start_new_thread(run, (known,))
        done.acquire()


class Loc(threading.local):
    fail = False
    calls = 0

    def __init__(self, start):
        type(self).calls += 1
        log('init %d' % self.calls)
        self.x = start
        if self.fail:
            raise ValueError('no start')
        self.y = 2


def locals_with_init():
    loc = Loc(5)
    loc.x += 1

    def use(title):
        log('%s x=%d y=%d' % (title, loc.x, loc.y))
        loc.x = 100
        del loc.y
        try:
            loc.y
        except AttributeError as e:
            log(str(e))

    def fails():
        Loc.fail = True
        for _ in range(2):
            try:
                loc.x
            except ValueError as e:
                log('ValueError ' + str(e))
        Loc.fail = False
        log('has x %s, has z %s' % (hasattr(loc, 'x'), hasattr(loc, 'z')))

    for target in (lambda: use('one'), lambda: use('two'), fails):
        t = threading.Thread(target=target)
        t.start()
        t.join()
    use('main')
    try:
        threading.local().none
    except AttributeError as e:
        log(str(e))


def old_names():
    t = threading.Thread(name='old')
    with warnings.catch_warnings(record=True) as seen:
        warnings.simplefilter('always')
        t.setName('new')
        log(t.getName())
        t.setDaemon(True)
        log(str(t.isDaemon()))
        for w in seen:
            log('%s: %s' % (w.category.__name__, w.message))


def main():
    warnings.simplefilter('ignore')
    fork_in_main()
    fork_in_thread()
    fork_in_dummy()
    locals_with_init()
    old_names()
    text = ['{ made by src/thread_fork_goldens.py; do not edit }', 'const',
            '  FORK_LINES: array[0..%d] of string = (' % (len(LINES) - 1)]
    for i, line in enumerate(LINES):
        text.append('    %s%s' % (pas(line), ',' if i < len(LINES) - 1
                                  else ');'))
    OUT.write_text('\n'.join(text) + '\n', encoding='ascii')


if __name__ == '__main__':
    main()
