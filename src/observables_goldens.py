"""Records what reactivex 6.1 streams emit, and when, on a virtual clock.

Writes units/fpc/Observables/observables_goldens.inc. The streams have the
same names in test_Observables.pas.

Usage: python3.12 src/observables_goldens.py   (needs reactivex)
"""

from datetime import datetime, timezone
from pathlib import Path

import reactivex as rx
from reactivex import operators as ops
from reactivex.disposable import CompositeDisposable
from reactivex.scheduler import HistoricalScheduler

from pascal_literals import pas

OUT = (Path(__file__).resolve().parent.parent / 'units' / 'fpc' /
       'Observables' / 'observables_goldens.inc')
EPOCH = datetime(1970, 1, 1, tzinfo=timezone.utc)


def line(times, values, end, error=''):
    def subscribe(observer, scheduler):
        parts = CompositeDisposable()
        for t, v in zip(times, values):
            parts.add(scheduler.schedule_relative(
                t, lambda *_, v=v: observer.on_next(v)))
        if error:
            parts.add(scheduler.schedule_relative(
                end, lambda *_: observer.on_error(Exception(error))))
        else:
            parts.add(scheduler.schedule_relative(
                end, lambda *_: observer.on_completed()))
        return parts
    return rx.create(subscribe)


def bad(v):
    if v == 3:
        raise ValueError('three')
    return v * 10


def add(a, b):
    return a + b


def odd(v):
    return v % 2 == 1


def small(v):
    return v < 3


def countdown(v):
    return rx.interval(1).pipe(ops.take(3), ops.map(lambda i: v * 10 + i))


def of(*v):
    return rx.from_iterable(v)


A = line((1, 2, 3, 6), (1, 2, 3, 4), 7)
B = line((0.5, 2, 2.5, 9), (10, 20, 30, 40), 10)
F = line((1, 2), (1, 2), 3, 'broken')
WORDS = of('ann', 'bob', 'ann', 'eve', 'bob', 'ann')
P = {
    'array': of(1, 2, 3), 'range': rx.range(3), 'range2': rx.range(5, 0, -2),
    'just': rx.just('x'), 'empty': rx.empty(), 'throw': rx.throw('oh'),
    'timer': rx.timer(2.5), 'interval': rx.interval(2).pipe(ops.take(3)),
    'line': A, 'failing': F,
    'map': A.pipe(ops.map(lambda v: v * 10)),
    'map error': A.pipe(ops.map(bad)),
    'filter': A.pipe(ops.filter(odd)),
    'scan': A.pipe(ops.scan(add)), 'scan seed': A.pipe(ops.scan(add, 100)),
    'pairwise': A.pipe(ops.pairwise()),
    'buffer 3': rx.range(7).pipe(ops.buffer_with_count(3)),
    'buffer 3 1': of(1, 2, 3, 4).pipe(ops.buffer_with_count(3, 1)),
    'buffer 2 3': rx.range(8).pipe(ops.buffer_with_count(2, 3)),
    'buffer time': A.pipe(ops.buffer_with_time(2.25)),
    'take 2': A.pipe(ops.take(2)), 'take 0': A.pipe(ops.take(0)),
    'take last': A.pipe(ops.take_last(2)),
    'take while': A.pipe(ops.take_while(small)),
    'take while inclusive': A.pipe(ops.take_while(small, inclusive=True)),
    'take until': A.pipe(ops.take_until(rx.timer(2.5))),
    'skip 2': A.pipe(ops.skip(2)),
    'skip while': of(1, 3, 1).pipe(ops.skip_while(small)),
    'distinct': of(1, 2, 1, 3, 2).pipe(ops.distinct()),
    'distinct key': rx.range(6).pipe(ops.distinct(lambda v: v % 3)),
    'until changed': of(1, 1, 2, 2, 1).pipe(ops.distinct_until_changed()),
    'first': A.pipe(ops.first()), 'first odd': of(2, 3).pipe(ops.first(odd)),
    'first none': rx.empty().pipe(ops.first()),
    'first default': rx.empty().pipe(ops.first_or_default(None, 9)),
    'last': A.pipe(ops.last()), 'last odd': A.pipe(ops.last(odd)),
    'last none': rx.empty().pipe(ops.last()),
    'default': rx.empty().pipe(ops.default_if_empty(5)),
    'reduce': A.pipe(ops.reduce(add)),
    'reduce seed': rx.empty().pipe(ops.reduce(add, 7)),
    'reduce none': rx.empty().pipe(ops.reduce(add)),
    'count': A.pipe(ops.count()), 'count odd': A.pipe(ops.count(odd)),
    'count none': rx.empty().pipe(ops.count()),
    'sum': A.pipe(ops.sum()), 'sum none': rx.empty().pipe(ops.sum()),
    'sum floats': of(1, 2.5).pipe(ops.sum()),
    'average': A.pipe(ops.average()),
    'average none': rx.empty().pipe(ops.average()),
    'min': of(3, 1, 2).pipe(ops.min()), 'max': of(3, 1, 4).pipe(ops.max()),
    'min none': rx.empty().pipe(ops.min()),
    'to list': A.pipe(ops.to_list()),
    'to list none': rx.empty().pipe(ops.to_list()),
    'all': A.pipe(ops.all(small)), 'all odd': of(1, 3).pipe(ops.all(odd)),
    'some': A.pipe(ops.some(odd)), 'some none': rx.empty().pipe(ops.some()),
    'contains': A.pipe(ops.contains(2)),
    'contains not': A.pipe(ops.contains(8)),
    'flat map': A.pipe(ops.flat_map(countdown)),
    'flat map range': rx.range(3).pipe(
        ops.flat_map(lambda v: rx.range(v, v + 2))),
    'concat map': A.pipe(ops.concat_map(countdown)),
    'switch map': A.pipe(ops.map(countdown), ops.switch_latest()),
    'group count': WORDS.pipe(
        ops.group_by(lambda w: w),
        ops.flat_map(lambda g: g.pipe(
            ops.count(), ops.map(lambda n: (g.key, n))))),
    'group list': rx.range(7).pipe(
        ops.group_by(lambda v: v % 3, lambda v: v * 10),
        ops.flat_map(lambda g: g.pipe(ops.to_list()))),
    'group through': A.pipe(
        ops.group_by(odd),
        ops.flat_map(lambda g: g.pipe(ops.scan(add)))),
    'group error': F.pipe(
        ops.group_by(odd), ops.flat_map(lambda g: g.pipe(ops.count()))),
    'merge': rx.merge(A, B), 'merge arrays': rx.merge(of(1, 2), of(3, 4)),
    'merge ranges': rx.merge(rx.range(3), rx.range(10, 13)),
    'merge error': rx.merge(A, F), 'concat': rx.concat(A, B),
    'concat error': rx.concat(F, A), 'zip': rx.zip(A, B),
    'zip short': rx.zip(of(1, 2, 3), of(4, 5)),
    'latest': rx.combine_latest(A, B),
    'latest empty': rx.combine_latest(A, rx.empty()),
    'with latest': A.pipe(ops.with_latest_from(B)),
    'start with': A.pipe(ops.start_with(8, 9)),
    'delay': A.pipe(ops.delay(1.5)), 'delay error': F.pipe(ops.delay(1.5)),
    'debounce': A.pipe(ops.debounce(1.5)),
    'debounce short': A.pipe(ops.debounce(0.5)),
    'throttle': A.pipe(ops.throttle_first(2)),
    'sample': A.pipe(ops.sample(2.25)),
    'timeout': A.pipe(ops.timeout(2)),
    'timeout other': A.pipe(ops.timeout(2, of(77))),
    'catch': F.pipe(ops.catch(of(7))),
    'catch handler': F.pipe(ops.catch(lambda e, _: rx.just(str(e)))),
    'retry': F.pipe(ops.retry(2)),
    'retry take': F.pipe(ops.retry(), ops.take(5)),
    'repeat': A.pipe(ops.repeat(2)),
    'repeat take': of(1, 2).pipe(ops.repeat(), ops.take(5)),
}


def record(stream):
    scheduler = HistoricalScheduler(EPOCH)
    out = []

    def say(what):
        now = (scheduler.now - EPOCH).total_seconds()
        out.append('%g %s' % (now, what))

    stream.subscribe(lambda v: say(repr(v)),
                     lambda e: say('error ' + str(e)),
                     lambda: say('end'), scheduler=scheduler)
    scheduler.start()
    return '\n'.join(out)


def main():
    rows = [(name, record(stream)) for name, stream in P.items()]
    OUT.write_text(
        '{ Written by src/observables_goldens.py with reactivex %s. }\n'
        'const\n  RX_GOLDENS: array[0..%d] of record\n    Name, Want: string;\n'
        '  end = (\n%s\n  );\n' % (rx.__version__, len(rows) - 1, ',\n'.join(
            "    (Name: '%s'; Want:\n    %s)" % (n, pas(w))
            for n, w in rows)))


if __name__ == '__main__':
    main()
