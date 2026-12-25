"""Records what limits 5.8.0 and pybreaker 1.4.1 answer to scripts of calls.

Writes units/fpc/Resilience/resilience_goldens.inc. The clock is faked, so
that the scripts take no time and always go the same way.

Usage: python3.12 src/resilience_goldens.py   (needs limits, pybreaker)
"""

import random
import time
from datetime import datetime, timedelta, timezone
from pathlib import Path
from unittest import mock

import pybreaker
from limits import parse, parse_many
from limits.storage import MemoryStorage
from limits.strategies import STRATEGIES

from pascal_literals import pas

OUT = (Path(__file__).resolve().parent.parent / 'units' / 'fpc' /
       'Resilience' / 'resilience_goldens.inc')
NOW = [1_000_000.0]


def notation():
    rows = []
    for text in ('10 per hour', '10/hour', '100 per day;10/minute', '5/2 minutes',
                 ' 1 PER 3 Months ', '1 per second, 2/year | 3 per 4 days',
                 '10', '', 'per hour', '10 hours', '10 per week', '1/second;',
                 '1perhour', '0/minute', '5 / 1second'):
        try:
            rows.append((text, '; '.join(map(repr, parse_many(text)))))
        except ValueError as e:
            rows.append((text, f'ValueError: {e}'))
    return rows


def limits():
    """(strategy, limit, script, answers); a step of the script is the
    seconds that go by and the cost of the hit."""
    rnd = random.Random(7)
    rows = []
    for name in ('fixed-window', 'moving-window', 'sliding-window-counter'):
        for text in ('2/minute', '10 per 3 seconds', '5/2 minutes', '1/second'):
            item = parse(text)
            storage = MemoryStorage()
            # The storage forgets old hits in a thread; here at once.
            storage._MemoryStorage__schedule_expiry = lambda: None
            limiter = STRATEGIES[name](storage)
            NOW[0] = 1_000_000.0
            script, answers = [], []
            for _ in range(60):
                step = round(rnd.choice([0, 0.25, 0.5, 1, 1.5]) *
                             item.get_expiry() / item.amount * 4) / 4
                cost = rnd.choice([1, 1, 1, 2])
                script.append(f'{step:g}/{cost}')
                NOW[0] += step
                storage._MemoryStorage__expire_events()
                could = limiter.test(item, 'k', cost=cost)
                hit = limiter.hit(item, 'k', cost=cost)
                stats = limiter.get_window_stats(item, 'k')
                answers.append(f'{could:d}{hit:d} {stats.remaining} '
                               f'{stats.reset_time - NOW[0]:.4f}')
            rows.append((name, text, ' '.join(script), '|'.join(answers)))
    return rows


class Clock(datetime):
    @classmethod
    def now(cls, tz=None):
        return datetime.fromtimestamp(NOW[0], timezone.utc)


class Listener(pybreaker.CircuitBreakerListener):
    def __init__(self):
        self.log = []

    def before_call(self, cb, func, *args, **kwargs):
        self.log.append('call')

    def failure(self, cb, exc):
        self.log.append('failure ' + type(exc).__name__)

    def success(self, cb):
        self.log.append('success')

    def state_change(self, cb, old_state, new_state):
        self.log.append(f'{old_state.name}>{new_state.name}')


def raising(error):
    def function():
        raise error
    return function


def breakers():
    """(fail_max, timeout, threshold, throw_new, script, answers). Steps: s
    succeeds, f fails, x raises an excluded error, a number lets seconds go
    by, o, h and c open, half-open and close the circuit."""
    rows = []
    for args in ((2, 5, 1, True), (3, 10, 2, True), (2, 5, 1, False)):
        for script in ('s f s f f s 4 s 2 s f f', 'f x f f f 6 f 6 x s',
                       'f f 5 f 5 s f f', 'o s 11 s s f f f 20 s f s',
                       'h f c f f f c s h s s', 'x x x x f s f'):
            NOW[0] = 1_000_000.0
            listener = Listener()
            breaker = pybreaker.CircuitBreaker(
                args[0], args[1], args[2], exclude=[KeyError],
                listeners=[listener], throw_new_error_on_trip=args[3])
            answers = []
            for step in script.split():
                listener.log.clear()
                error = ''
                try:
                    if step == 's':
                        breaker.call(lambda: 1)
                    elif step == 'f':
                        breaker.call(raising(ValueError('bad')))
                    elif step == 'x':
                        breaker.call(raising(KeyError('k')))
                    elif step == 'o':
                        breaker.open()
                    elif step == 'h':
                        breaker.half_open()
                    elif step == 'c':
                        breaker.close()
                    else:
                        NOW[0] += float(step)
                except Exception as e:
                    error = f'{type(e).__name__}: {e}'
                answers.append(f'{breaker.current_state} '
                               f'{breaker.fail_counter} '
                               f'{breaker.success_counter} {error} '
                               f'[{", ".join(listener.log)}]')
            rows.append((*args, script, '|'.join(answers)))
    return rows


def table(f, name, fields, rows):
    f.write(f'\ntype\n  T{name} = record\n    {fields};\n  end;\n'
            f'\nconst\n  c{name}s: array[0..{len(rows) - 1}] of T{name} = (\n')
    names = [n.strip() for part in fields.split(';')
             for n in part.split(':')[0].split(',')]
    lines = []
    for row in rows:
        lines.append('    (' + ';\n    '.join(
            f'{n}: {pas(v) if isinstance(v, str) else v}'
            for n, v in zip(names, row)) + ')')
    f.write(',\n'.join(lines) + ');\n')


def main():
    with mock.patch('time.time', lambda: NOW[0]), \
            mock.patch('pybreaker.datetime', Clock), \
            open(OUT, 'w') as f:
        f.write('{ Recorded by src/resilience_goldens.py; do not edit. }\n')
        table(f, 'NotationCase', 'Text, Expected: string', notation())
        table(f, 'LimitCase', 'Strategy, Limit, Script, Expected: string',
              limits())
        table(f, 'BreakerCase', 'FailMax, Timeout, Threshold: Integer; '
              'ThrowNew: Boolean; Script, Expected: string', breakers())


if __name__ == '__main__':
    main()
