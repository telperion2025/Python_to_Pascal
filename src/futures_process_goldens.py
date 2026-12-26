"""Generate units/fpc/Futures/process_goldens.inc from CPython 3.12.

    python3.12 -I src/futures_process_goldens.py

A case is a list of operations on ProcessPoolExecutors, as JSON, and the
lines that they gave in CPython. test_FuturesProcess.pas performs the same
operations. The first member of a case is the start method. See Session for
the operations and the functions at the top for the calls; {"t": [..]} is a
tuple.

Where the order matters, a call holds a process long enough for the others
to be waiting: of the calls after it, as many as max_workers + 1 are in the
queue of the processes and cannot be cancelled any more.
"""

import concurrent.futures as cf
import json
import multiprocessing as mp
import os
import random
import sys
import time

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'Futures', 'process_goldens.inc')
rnd = random.Random(20261226)
started = None


# ---- what runs in the processes ----

def sq(x):
    return x * x


def div(a, b):
    return a // b


def echo(*args, **kwargs):
    return [args, kwargs]


def fail(name, text):
    raise {'ValueError': ValueError, 'KeyError': KeyError,
           'TypeError': TypeError, 'RuntimeError': RuntimeError,
           'SystemExit': SystemExit}[name](text)


def slow(x):
    time.sleep(1)
    return x


def die():
    os._exit(3)


def pid():
    return os.getpid()


def getinit():
    return started


def init(*args):
    global started
    started = args


def badinit(*args):
    raise ValueError('no start')


FUNCTIONS = dict(sq=sq, div=div, echo=echo, fail=fail, slow=slow, die=die,
                 pid=pid, getinit=getinit, init=init, badinit=badinit)


def value(v):
    if isinstance(v, dict):
        if list(v) == ['t']:
            return tuple(value(x) for x in v['t'])
        return {k: value(x) for k, x in v.items()}
    if isinstance(v, list):
        return [value(x) for x in v]
    return v


class Session:
    def __init__(self, method):
        self.context = mp.get_context(method)
        self.pools = {}
        self.futures = {}
        self.log = []

    def pool(self, name, workers, initializer=None, args=(), tasks=None):
        self.pools[name] = cf.ProcessPoolExecutor(
            workers, self.context, initializer and FUNCTIONS[initializer],
            value(args), max_tasks_per_child=tasks)

    def submit(self, name, pool, fn, args, kwargs={}):
        self.futures[name] = self.pools[pool].submit(
            FUNCTIONS[fn], *value(args), **value(kwargs))

    def result(self, name, timeout=None):
        return repr(self.futures[name].result(timeout))

    def exception(self, name):
        e = self.futures[name].exception()
        return e and '%s:%s' % (type(e).__name__, e)

    def state(self, name):
        f = self.futures[name]
        return '%s %s %s' % (f.cancelled(), f.running(), f.done())

    def cancel(self, name):
        return str(self.futures[name].cancel())

    def wait(self, *names):
        done, left = cf.wait([self.futures[n] for n in names])
        return '%d %d' % (len(done), len(left))

    def sleep(self, seconds):
        time.sleep(seconds)

    def map(self, pool, fn, lists, chunksize=1):
        out = []
        it = self.pools[pool].map(FUNCTIONS[fn], *value(lists),
                                  chunksize=chunksize)
        try:
            for x in it:
                out.append(repr(x))
        except Exception as e:
            out.append('%s:%s' % (type(e).__name__, e))
        return ', '.join(out)

    def pids(self, pool, count):
        """the processes of calls one after the other, by their numbers"""
        seen = []
        out = []
        for _ in range(count):
            p = self.pools[pool].submit(pid).result()
            if p not in seen:
                seen.append(p)
            out.append(str(seen.index(p)))
        return ' '.join(out)

    def shutdown(self, pool, wait=True, cancel=False):
        self.pools[pool].shutdown(wait, cancel_futures=cancel)

    def run(self, ops):
        for op in ops:
            try:
                text = getattr(self, op[0])(*op[1:])
            except BaseException as e:
                text = 'E:%s:%s' % (type(e).__name__, e)
            if text is not None:
                self.log.append(text)
        for p in self.pools.values():
            p.shutdown()
        return '\n'.join(self.log)


BROKEN = [['wait', 'a'], ['exception', 'a'],
          ['submit', 'c', 'p', 'sq', [1]], ['map', 'p', 'sq', [[1]]],
          ['shutdown', 'p'], ['submit', 'c', 'p', 'sq', [1]]]

# a pool whose only process has begun with the call a
BUSY = [['pool', 'p', 1], ['submit', 'z', 'p', 'sq', [1]], ['result', 'z'],
        ['submit', 'a', 'p', 'slow', ['a']], ['sleep', 0.2]]

FIXED = [
    [['pool', 'p', 2], ['submit', 'a', 'p', 'sq', [7]], ['result', 'a'],
     ['state', 'a'], ['exception', 'a'], ['cancel', 'a']],
    [['pool', 'p', 1],
     ['submit', 'a', 'p', 'echo',
      [None, True, 1.5, 'é\n', [1, [2]], {'t': [1, {'t': []}]},
       2 ** 70, -2 ** 63, {'k': {'t': [1]}, 'e': {}}],
      {'x': 1, 'y': [2]}],
     ['result', 'a']],
    [['pool', 'p', 1], ['submit', 'a', 'p', 'div', [1, 0]], ['result', 'a'],
     ['submit', 'b', 'p', 'fail', ['KeyError', 'k']], ['exception', 'b'],
     ['submit', 'c', 'p', 'fail', ['SystemExit', 'bye']],
     ['exception', 'c'], ['submit', 'd', 'p', 'sq', [3]], ['result', 'd']],
    [['pool', 'p', 0]], [['pool', 'p', -3]],
    [['pool', 'p', 1, None, [], 0]], [['pool', 'p', 1, None, [], 1]],
    [['pool', 'p', 3], ['shutdown', 'p'],
     ['submit', 'a', 'p', 'sq', [1]], ['map', 'p', 'sq', [[1, 2]]],
     ['shutdown', 'p']],
    [['pool', 'p', 2, 'init', [1, 'x']],
     ['submit', 'a', 'p', 'getinit', []], ['result', 'a']],
    [['pool', 'p', 1, 'badinit', []], ['submit', 'a', 'p', 'sq', [1]],
     ['exception', 'a']] + BROKEN,
    [['pool', 'p', 1], ['submit', 'a', 'p', 'slow', [1]],
     ['submit', 'b', 'p', 'die', []], ['result', 'a'],
     ['wait', 'b'], ['exception', 'b'], ['shutdown', 'p', False]],
    [['pool', 'p', 2], ['submit', 'a', 'p', 'slow', [1]],
     ['submit', 'b', 'p', 'die', []], ['wait', 'a', 'b'],
     ['exception', 'b']] + BROKEN,
    # a, b and c are with the processes, d and e are not
    BUSY + [['submit', n, 'p', 'slow', [n]] for n in 'bcde'] +
    [['sleep', 0.2], ['state', 'a'], ['state', 'c'], ['state', 'd'],
     ['cancel', 'a'], ['cancel', 'c'], ['cancel', 'd'], ['state', 'd'],
     ['result', 'd'], ['exception', 'd'], ['wait', *'abcde'],
     ['result', 'e']],
    BUSY + [['submit', n, 'p', 'slow', [n]] for n in 'bcdef'] +
    [['sleep', 0.2], ['shutdown', 'p', True, True]] +
    [['state', n] for n in 'abcdef'],
    [['pool', 'p', 1], ['submit', 'a', 'p', 'slow', [1]],
     ['submit', 'b', 'p', 'sq', [4]], ['shutdown', 'p', False],
     ['submit', 'c', 'p', 'sq', [4]], ['result', 'b'], ['result', 'a']],
    [['pool', 'p', 1], ['submit', 'a', 'p', 'slow', [1]],
     ['result', 'a', 0.1], ['result', 'a']],
    [['pool', 'p', 2], ['map', 'p', 'sq', [[1, 2, 3, 4, 5, 6, 7]], 3],
     ['map', 'p', 'sq', [[]]], ['map', 'p', 'sq', [[1]], 0],
     ['map', 'p', 'div', [[8, 9, 10, 11], [2, 3, 0, 1, 5]], 1],
     ['map', 'p', 'div', [[8, 9, 10, 11], [2, 3, 0, 1, 5]], 2],
     ['map', 'p', 'echo', [[1, 2], ['a', 'b'], [[], {'t': [3]}]], 5]],
    [['pool', 'p', 1], ['pids', 'p', 3]],
    [['pool', 'p', 1], ['pool', 'q', 2], ['submit', 'a', 'p', 'sq', [2]],
     ['submit', 'b', 'q', 'sq', [3]], ['result', 'b'], ['result', 'a']],
]

SPAWN = [
    [['pool', 'p', 1, 'init', [5], 2], ['pids', 'p', 5],
     ['submit', 'a', 'p', 'getinit', []], ['result', 'a']],
    [['pool', 'p', 1, None, [], 1], ['pids', 'p', 3],
     ['map', 'p', 'sq', [[1, 2, 3]], 2]],
]


def random_case():
    ops = [['pool', 'p', rnd.randint(1, 3)]]
    if rnd.random() < 0.3:
        ops[0] += ['init', [rnd.randint(0, 9)]]
    names = []
    for i in range(rnd.randint(2, 9)):
        roll = rnd.random()
        if roll < 0.6:
            n = 'f%d' % i
            names.append(n)
            fn, args = rnd.choice([
                ('sq', [rnd.randint(-9, 10 ** 9)]),
                ('div', [rnd.randint(-9, 99), rnd.randint(-1, 3)]),
                ('echo', [rnd.choice(['x', None, [1.25], {'t': [False]}])]),
                ('fail', [rnd.choice(['ValueError', 'TypeError', 'KeyError',
                                      'RuntimeError']), rnd.choice(
                                          ['', 'a b', "it's"])])])
            ops.append(['submit', n, 'p', fn, args])
        elif roll < 0.8 and names:
            ops.append([rnd.choice(['result', 'exception']),
                        rnd.choice(names)])
        else:
            count = rnd.randint(0, 9)
            ops.append(['map', 'p', 'div', [
                [rnd.randint(0, 50) for _ in range(count)],
                [rnd.randint(0 if rnd.random() < 0.1 else 1, 5)
                 for _ in range(rnd.randint(0, 9))]], rnd.randint(1, 4)])
    if names:
        ops.append(['wait', *names])
        ops += [[rnd.choice(['result', 'exception']), n] for n in names]
    return ops


def lit(s):
    out = []
    for i in range(0, len(b := s.encode('utf-8')), 60):
        text, quoted = '', False
        for c in b[i:i + 60]:
            plain = 32 <= c < 127
            if plain != quoted:
                text += "'"
                quoted = plain
            text += (chr(c) if c != 39 else "''") if plain else '#%d' % c
        out.append(text + "'" * quoted)
    return ' +\n      '.join(out) or "''"


def main():
    cases = [(m, c) for m in ('fork', 'spawn') for c in FIXED]
    cases += [('spawn', c) for c in SPAWN]
    cases += [(rnd.choice(['fork', 'fork', 'spawn']), random_case())
              for _ in range(80)]
    lines = []
    for method, ops in cases:
        log = Session(method).run(ops)
        lines.append('    (C: %s;\n      R: %s)' % (
            lit(json.dumps([method, *ops])), lit(log)))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/futures_process_goldens.py from CPython '
                '%s. Do not edit. }\n\nconst\n  CASES: array[0..%d] of record'
                '\n    C, R: string;\n  end = (\n%s\n  );\n' % (
                    sys.version.split()[0], len(cases) - 1,
                    ',\n'.join(lines)))
    print(len(cases), 'cases')


if __name__ == '__main__':
    main()
