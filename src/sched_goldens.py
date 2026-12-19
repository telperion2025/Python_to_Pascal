#!/usr/bin/env python3.12
"""Generate units/fpc/Sched/sched_goldens.inc from CPython 3.12.

    python3.12 -I src/sched_goldens.py > units/fpc/Sched/sched_goldens.inc

Every expected value is recorded from the sched module of the
interpreter running this script; the committed file comes from
CPython 3.12.13. Deterministic (fixed random seed).

A case is a JSON object describing a scripted run over a fake clock:
    t0    the clock's start value
    f     delay factors: delayfunc(d) logs d and advances the clock by
          d * f[k % len(f)] for its k-th call (a factor below 1 is a
          premature return; every list also holds a factor of at least
          1, since a clock that never reaches the deadline makes run()
          loop forever)
    ops   top-level operations, in order:
            ["enterabs", time, prio, label]   ["enter", delay, prio, label]
            ["cancel", label]   ["run", blocking]   ["empty"]   ["queue"]
            ["advance", dt]
    acts  for each label, what its action does when it runs, after
          logging ["act", label, clock]: a list of the operations
          enter/enterabs/cancel/advance, or ["raise"] (RuntimeError
          'boom-<label>')
The expected value is the JSON log: ["delay", d, clock] for each
delayfunc call, ["act", ...] for actions, and for each top-level op
["enter", label, time, prio, seq], ["cancel", label, null | error],
["run", deadline | null | error], ["empty", bool] or
["queue", [[time, prio, seq, label], ...]]. Errors are
'E:<Exception>:<str(exc)>'. All times are floats.
"""

import json
import random
import sched
import sys

random.seed(20261219)


def run_case(case):
    log = []
    clock = [case['t0']]
    k = [0]
    f = case['f']

    def timefunc():
        return clock[0]

    def delayfunc(d):
        log.append(['delay', d, clock[0]])
        clock[0] += d * f[k[0] % len(f)]
        k[0] += 1

    s = sched.scheduler(timefunc, delayfunc)
    events = {}

    def do(op, top):
        kind = op[0]
        if kind in ('enter', 'enterabs'):
            label = op[3]
            fn = s.enter if kind == 'enter' else s.enterabs
            ev = fn(float(op[1]), op[2], action, (label,))
            events[label] = ev
            if top:
                log.append(['enter', label, ev.time, ev.priority, ev.sequence])
        elif kind == 'cancel':
            ev = events.get(op[1])
            if top:
                try:
                    s.cancel(ev)
                    log.append(['cancel', op[1], None])
                except Exception as e:
                    log.append(['cancel', op[1], 'E:%s:%s' % (type(e).__name__, e)])
            else:
                s.cancel(ev)
        elif kind == 'advance':
            clock[0] += op[1]
        elif kind == 'raise':
            raise RuntimeError('boom-%s' % op[1])
        elif kind == 'run':
            try:
                log.append(['run', s.run(op[1])])
            except Exception as e:
                log.append(['run', 'E:%s:%s' % (type(e).__name__, e)])
        elif kind == 'empty':
            log.append(['empty', s.empty()])
        elif kind == 'queue':
            log.append(['queue', [[e.time, e.priority, e.sequence, e.argument[0]]
                                  for e in s.queue]])

    def action(label):
        log.append(['act', label, clock[0]])
        for op in case['acts'].get(label, []):
            do(op, False)

    for op in case['ops']:
        do(op, True)
    return json.dumps(log, separators=(',', ':'))


def rtime():
    return round(random.uniform(-5, 30), random.choice([0, 1, 2]))


def gen():
    labels = ['e%d' % i for i in range(random.randint(1, 8))]
    ops, acts, entered = [], {}, []
    for lab in labels:
        if random.random() < 0.5:
            ops.append(['enterabs', rtime(), random.randint(-2, 3), lab])
        else:
            ops.append(['enter', rtime(), random.randint(-2, 3), lab])
        entered.append(lab)
        if random.random() < 0.2:
            ops.append(random.choice([['queue'], ['empty'], ['advance', rtime()],
                                      ['run', False]]))
    extra = 0
    for lab in labels:
        sub = []
        for _ in range(random.choice([0, 0, 0, 1, 2])):
            r = random.random()
            if r < 0.35:
                extra += 1
                new = 'x%d' % extra
                sub.append([random.choice(['enter', 'enterabs']), rtime(),
                            random.randint(-2, 3), new])
            elif r < 0.6:
                sub.append(['cancel', random.choice(labels)])
            elif r < 0.8:
                sub.append(['advance', abs(rtime())])
            else:
                sub.append(['raise', lab])
        acts[lab] = sub
    for _ in range(random.randint(0, 3)):
        ops.append(['cancel', random.choice(labels)])
    tail = [['queue'], ['run', random.random() < 0.6], ['empty'], ['queue'],
            ['run', True], ['run', False], ['empty']]
    ops += tail[:random.randint(2, len(tail))]
    if random.random() < 0.3:
        ops.insert(random.randrange(len(ops)), ['run', False])
    return {'t0': random.choice([0.0, 100.0, 1.5, -3.25]),
            'f': random.choice([[1.0], [1.0], [0.5, 1.0], [0.25, 1.0], [2.0],
                                [0.0, 1.0]]),
            'ops': ops, 'acts': acts}


CASES = []
FIXED = [
    {'t0': 100.0, 'f': [1.0], 'ops': [['enter', 5, 1, 'a'], ['enter', 5, 0, 'b'],
     ['enter', 5, 0, 'c'], ['enterabs', 99, 0, 'd'], ['queue'], ['run', True],
     ['empty'], ['run', False]], 'acts': {}},
    {'t0': 0.0, 'f': [0.25, 0.5, 1.0], 'ops': [['enter', 4, 0, 'a'], ['run', True]],
     'acts': {}},
    {'t0': 0.0, 'f': [1.0], 'ops': [['enter', 1, 0, 'a'], ['enter', 2, 0, 'b'],
     ['run', False], ['advance', 1.5], ['run', False], ['advance', 1], ['run', False]],
     'acts': {}},
    {'t0': 0.0, 'f': [1.0], 'ops': [['enter', 1, 0, 'a'], ['enter', 2, 0, 'b'],
     ['enter', 3, 0, 'c'], ['run', True], ['queue'], ['run', True], ['empty']],
     'acts': {'b': [['raise', 'b']]}},
    {'t0': 0.0, 'f': [1.0], 'ops': [['enter', 1, 0, 'a'], ['enter', 2, 0, 'b'],
     ['run', True]], 'acts': {'a': [['cancel', 'b'], ['enter', 0.5, 0, 'n']]}},
    {'t0': 0.0, 'f': [1.0], 'ops': [['enter', 1, 0, 'a'], ['cancel', 'a'], ['cancel', 'a'],
     ['run', True]], 'acts': {}},
    {'t0': 0.0, 'f': [1.0], 'ops': [['enter', 1, 0, 'a'], ['run', True]],
     'acts': {'a': [['cancel', 'a']]}},
    {'t0': 0.0, 'f': [1.0], 'ops': [['empty'], ['queue'], ['run', True], ['run', False]],
     'acts': {}},
]
for c in FIXED:
    CASES.append((json.dumps(c, separators=(',', ':')), run_case(c)))
for _ in range(1000):
    c = gen()
    CASES.append((json.dumps(c, separators=(',', ':')), run_case(c)))


def lit(s, indent='    '):
    pieces, cur = [], ''
    for ch in s:
        cur += ch.replace("'", "''")
        if len(cur) >= 200:
            pieces.append("'%s'" % cur)
            cur = ''
    if cur or not pieces:
        pieces.append("'%s'" % cur)
    return (" +\n" + indent).join(pieces)


n = len(CASES)
w = sys.stdout.write
w('{ sched_goldens.inc - generated by src/sched_goldens.py\n'
  '  from CPython %d.%d.%d. Do not edit by hand.\n'
  '  SchedCases[i] is a scripted run (see the generator) and\n'
  '  SchedExpected[i] its CPython log. }\n\n' % sys.version_info[:3])
w('const\n  SchedCaseCount = %d;\n' % n)
w('  SchedCases: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(c) for c, _ in CASES))
w('\n  );\n')
w('  SchedExpected: array[0..%d] of string = (\n' % (n - 1))
w(',\n'.join('    ' + lit(e) for _, e in CASES))
w('\n  );\n')
