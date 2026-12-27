"""Records what the mocks of CPython 3.12 with a specification answer.

Each line of the output is a step: what to do with which mock, and the
answer of unittest.mock. test_MockSpec.pas does the same with the Pascal
units Mock, MockSpec and UnitTestAsync.

Usage: python3.12 src/mockspec_goldens.py [sessions [file [seed]]]
"""

import json
import random
import re
import sys
import types
from pathlib import Path
from unittest import mock

from pascal_literals import pas

OUT = (Path(__file__).resolve().parent.parent / 'units' / 'fpc' /
       'UnitTest' / 'mockspec_goldens.inc')

SOURCE = '''
"""A shop."""

LIMIT = 3
NAMES = ['a', 'b']

def total(prices, tax=0, *, rounded=False):
    """Adds."""
    pass

def pack(first, /, second, *rest, box, **labels):
    pass

def nothing():
    pass

def late(a, b=1, /, c=2):
    pass

async def fetch(url, retries=3):
    pass

class Base:
    kind = 'base'
    def ship(self, to, by='post'):
        pass

class Order(Base):
    """An order."""
    count = 0
    lines = []
    def __init__(self, customer, number=None):
        self.customer = customer
    def add(self, item, amount=1, *, gift=False):
        pass
    def close(self):
        pass
    @staticmethod
    def parse(text):
        pass
    @classmethod
    def load(cls, path, mode='r'):
        pass
    @property
    def price(self):
        return 1
    async def send(self, address):
        pass
    def __len__(self):
        return 1
    class Line:
        width = 80
        def __init__(self, text):
            pass
        def show(self, times):
            pass

class Rule:
    def __call__(self, value, strict=False):
        pass
    def name(self):
        pass

class Plain:
    pass
'''

SPECS = ['Order', 'Rule', 'Plain', 'Base', 'total', 'pack', 'nothing',
         'late', 'fetch', 'Order.Line', 'LIMIT', 'NAMES', '', 'Order.add',
         'Order.load', 'Order.parse', 'Order.price', 'None', 'len']
KINDS = {'Mock': mock.Mock, 'NonCallableMock': mock.NonCallableMock,
         'MagicMock': mock.MagicMock,
         'NonCallableMagicMock': mock.NonCallableMagicMock,
         'PropertyMock': mock.PropertyMock, 'AsyncMock': mock.AsyncMock}
STEPS = []


def decode(value):
    if value == '<ANY>':
        return mock.ANY
    if value == '<DEFAULT>':
        return mock.DEFAULT
    return value


class PlainValue(Exception):
    """The path goes through something that is no mock."""


def follow(target, path):
    """The mock at 'a.().b'."""
    for part in path.split('.') if path else ():
        if not is_mock(mock._extract_mock(target)):
            raise PlainValue
        target = mock._extract_mock(target)
        target = (target.return_value if part == '()'
                  else getattr(target, part))
    return mock._extract_mock(target)


def spec_of(module, name):
    if name == 'None':
        return None
    if name == 'len':
        return len
    for part in name.split('.') if name else ():
        module = getattr(module, part)
    return module


def is_mock(value):
    return isinstance(value, mock.NonCallableMock)


def make(module, words):
    """autospec SPEC FLAGS NAME, or KIND SPEC FLAGS NAME."""
    kind, name, flags, given = words
    more = {'name': given} if given else {}
    if kind == 'autospec':
        return mock.create_autospec(spec_of(module, name),
                                    spec_set='s' in flags,
                                    instance='i' in flags, **more)
    if name == '-':
        return KINDS[kind](**more)
    key = 'spec_set' if 's' in flags else 'spec'
    return KINDS[kind](**{key: spec_of(module, name)}, **more)


def step(target, op, path, args, kwargs):
    args = [decode(a) for a in args]
    kwargs = {k: decode(v) for k, v in kwargs.items()}
    m = follow(target, path)
    if op == 'call':
        # the function that create_autospec makes checks the arguments
        answer = (m if path else target)(*args, **kwargs)
        if path.endswith('__iter__'):
            answer = list(answer)
        if hasattr(answer, 'close') and not is_mock(answer):
            # a coroutine: run it to its end
            try:
                answer.send(None)
            except StopIteration as e:
                answer = e.value
        return answer
    if op == 'repr':
        return m
    if op == 'has':
        return hasattr(m, args[0])
    if op in ('mock_calls', 'method_calls', 'call_args_list', 'call_count',
              'called'):
        return getattr(m, op)
    if op == 'return':
        m.return_value = args[0]
        return None
    if op == 'effect':
        m.side_effect = args[0]
        return None
    if op == 'set':
        setattr(m, args[0], args[1])
        return None
    if op == 'get':
        return getattr(m, args[0])
    if op == 'del':
        delattr(m, args[0])
        return None
    if op == 'seal':
        return mock.seal(m)
    if op == 'reset':
        if not path and not is_mock(target):
            # the reset_mock of a function takes no arguments
            return target.reset_mock()
        return m.reset_mock(**kwargs)
    if op in ('assert_has_calls', 'assert_has_awaits'):
        calls = []
        for name, a, k in args[0]:
            calls.append(mock._Call((name, tuple(decode(x) for x in a),
                                     {x: decode(y) for x, y in k.items()})))
        return getattr(m, op)(calls, any_order=kwargs['any_order'])
    return getattr(m, op)(*args, **kwargs)


def shown(text):
    text = re.sub(r"id='\d+'", "id='0'", text)
    return re.sub(r'MagicMock/([^/]*)/\d+', r'MagicMock/\1/0', text)


class Recorder:
    def __init__(self):
        self.module = types.ModuleType('shop')
        self.module.__file__ = 'shop.py'
        exec(SOURCE, self.module.__dict__)
        self.target = None

    def new(self, *words):
        try:
            self.target = make(self.module, words)
            answer = 'ok'
        except Exception as e:
            self.target = None
            answer = f'{type(e).__name__}: {e}'
        STEPS.append(('new', ' '.join(w or '-' for w in words), '', '',
                      answer))
        return self.target is not None

    def do(self, op, path='', /, *args, **kwargs):
        try:
            if not is_mock(follow(self.target, path)):
                # a plain value has no counterpart to ask in Pascal
                return
        except PlainValue:
            return
        except AttributeError:
            pass
        try:
            answer = shown(repr(step(self.target, op, path, args,
                                     kwargs)))
        except (Exception, AssertionError) as e:
            answer = shown(f'{type(e).__name__}: {e}')
            if ("'TypeError' has no len()" in answer or
                    "'_SentinelObject' object" in answer):
                # assert_any_call stumbles over an earlier call that does
                # not fit, and assert_has_calls over a deleted attribute;
                # Pascal says that the call was not found
                return
        STEPS.append((op, path, json.dumps(args), json.dumps(kwargs),
                      answer))


PATHS = {
    'Order': ['', '()', 'add', '().add', 'parse', '().parse', 'load',
              '().load', 'price', '().price', 'send', '().send', 'Line',
              'Line.()', 'Line.().show', 'Line.show', 'count', 'lines',
              '().ship', 'ship', 'kind', 'kind.upper', 'close', 'missing',
              '().customer', '().Line', '().Line.().show'],
    'Rule': ['', '()', '().()', 'name', '().name'],
    'Plain': ['', '()', 'x'],
    'Base': ['', '()', 'ship', '().ship', 'kind'],
    'Order.Line': ['', '()', 'show', '().show', 'width'],
    '': ['', 'total', 'pack', 'Order', 'Order.().add', 'fetch', 'LIMIT',
         'Rule.().()', 'nothing', 'late', 'NAMES', 'NAMES.append'],
    'NAMES': ['', '()', 'append', '().append'],
    'LIMIT': ['', 'bit_length', '()'],
}


def arguments(rng):
    args = [rng.choice([1, 2, 'x', None, '<ANY>'])
            for _ in range(rng.choice([0, 1, 1, 2, 2, 3]))]
    names = ['tax', 'rounded', 'prices', 'item', 'amount', 'gift', 'second',
             'box', 'first', 'c', 'a', 'text', 'to', 'by', 'path', 'mode',
             'address', 'times', 'customer', 'number', 'value', 'strict']
    kwargs = {rng.choice(names): rng.choice([1, 'x', '<ANY>'])
              for _ in range(rng.choice([0, 0, 1, 1, 2]))}
    return args, kwargs


def random_session(rec, rng):
    kind = rng.choice(['autospec'] * 5 + ['Mock', 'MagicMock',
                                          'NonCallableMock', 'AsyncMock',
                                          'NonCallableMagicMock'])
    spec = rng.choice(SPECS)
    flags = rng.choice(['n', 'n', 's', 'i', 'is'])
    if kind != 'autospec':
        flags = rng.choice(['n', 's'])
        if spec == 'fetch' and kind.startswith('Non'):
            # half an AsyncMock, which cannot be called
            kind = 'Mock'
        if spec in ('None', 'NAMES'):
            spec = 'Order'
    if not rec.new(kind, spec, flags, rng.choice(['', '', 'shop'])):
        return
    paths = PATHS.get(spec, ['', '()'])
    used = []
    for _ in range(rng.randrange(6, 16)):
        path = rng.choice(paths)
        op = rng.choice(['call'] * 6 + [
            'repr', 'mock_calls', 'method_calls', 'call_args_list', 'again',
            'again', 'assert_called_with', 'assert_called_once_with',
            'assert_any_call', 'assert_has_calls', 'assert_called_once',
            'assert_not_called', 'has', 'set', 'get', 'reset', 'return',
            'del', 'seal'])
        args, kwargs = arguments(rng)
        if (kind == 'AsyncMock' or spec == 'fetch') and rng.random() < .3:
            op = rng.choice(['assert_awaited_with', 'assert_any_await',
                             'assert_awaited_once_with', 'assert_awaited',
                             'assert_has_awaits'])
        if op == 'call':
            used.append((path, args, kwargs))
            rec.do('call', path, *args, **kwargs)
        elif op == 'again':
            if used:
                path, args, kwargs = rng.choice(used)
                rec.do(rng.choice(['assert_called_with', 'assert_any_call',
                                   'assert_called_once_with']),
                       path, *args, **kwargs)
        elif 'await' in op:
            calls = [['', a, k] for p, a, k in used if not p]
            if op == 'assert_has_awaits':
                calls = rng.sample(calls, min(len(calls), 2))
                rec.do(op, '', calls, any_order=rng.random() < .5)
            elif op == 'assert_awaited':
                rec.do(op)
            else:
                if calls and rng.random() < .7:
                    _, args, kwargs = rng.choice(calls)
                rec.do(op, '', *args, **kwargs)
        elif op.startswith('assert_called_') or op in ('assert_any_call',
                                                       'assert_not_called'):
            if op in ('assert_called_once', 'assert_not_called'):
                args, kwargs = [], {}
            rec.do(op, path, *args, **kwargs)
        elif op == 'assert_has_calls':
            calls = []
            for path, args, kwargs in rng.sample(used, min(len(used), 2)):
                calls.append([path.replace('.()', '()').lstrip('.'), args,
                              kwargs])
            rec.do(op, '', calls, any_order=rng.random() < .5)
        elif op in ('has', 'get', 'del'):
            rec.do(op, rng.choice(['', '()']), rng.choice(
                ['add', 'missing', 'count', 'x', 'name', 'assert_x']))
        elif op == 'set':
            rec.do(op, rng.choice(['', '()']), rng.choice(
                ['add', 'missing', 'count', 'x']), rng.choice([1, 'v']))
        elif op == 'return':
            rec.do(op, path, rng.choice([1, 'v', None]))
        elif op == 'reset':
            rec.do(op, '', side_effect=False, return_value=is_mock(
                rec.target) and rng.random() < .3)
        else:
            rec.do(op, path)


def fixed(rec):
    """Magic methods, wraps and the like."""
    for kind in ('MagicMock', 'NonCallableMagicMock'):
        rec.new(kind, '-', '', '')
        for name in ('len bool int index float complex contains exit iter lt '
                     'gt le ge str fspath enter add getitem divmod call '
                     'get reversed unknown').split():
            args = [1] if name in ('contains', 'lt', 'gt', 'le', 'ge', 'add',
                                   'getitem', 'divmod') else []
            if name == 'exit':
                args = [None, None, None]
            if name == 'call':
                continue
            rec.do('has', '', f'__{name}__')
            rec.do('call', f'__{name}__', *args)
        rec.do('mock_calls')
        rec.do('method_calls')
        rec.do('return', '__len__', 5)
        rec.do('call', '__len__')
        rec.do('reset', '', return_value=True, side_effect=True)
        rec.do('call', '__len__')
        rec.do('call', 'a.b', 1)
        rec.do('repr', 'a.b')
        rec.do('repr', '__enter__.()')
        rec.do('seal')
        rec.do('repr', '__exit__')
        rec.do('repr', 'c')
    rec.new('MagicMock', 'Order', 'n', '')
    for name in ('len', 'int', 'str', 'eq', 'add'):
        rec.do('has', '', f'__{name}__')
        if name != 'eq':
            rec.do('call', f'__{name}__')
    rec.new('Mock', 'Order', 'n', '')
    rec.do('repr', '__len__')
    for kind in KINDS:
        rec.new(kind, '-', '', '')
        rec.do('repr')
        rec.do('call', '', 1)
        rec.do('repr', 'x')
        rec.do('repr', 'x.y')
        rec.do('repr', '()')
        rec.do('mock_calls')


def main():
    assert sys.version_info[:2] == (3, 12)
    rec = Recorder()
    fixed(rec)
    rng = random.Random(int(sys.argv[3]) if len(sys.argv) > 3 else 24)
    for _ in range(int(sys.argv[1]) if len(sys.argv) > 1 else 400):
        random_session(rec, rng)
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else OUT
    with open(out, 'w') as f:
        f.write('{ Recorded by src/mockspec_goldens.py; do not edit. }\n\n'
                'const\n  cShopSource =\n')
        f.write(' +\n'.join('    ' + pas(line + '\n')
                            for line in SOURCE.splitlines()) + ';\n')
        f.write('  { what to do, the path or the words of new, arguments, '
                'keyword\n    arguments, and the answer }\n'
                f'  cSpecSteps: array[0..{len(STEPS) - 1}, 0..4] of string '
                '= (\n')
        f.write(',\n'.join('    (' + ',\n      '.join(pas(x) for x in s) +
                           ')' for s in STEPS))
        f.write(');\n')
    print(len(STEPS), 'steps')


if __name__ == '__main__':
    main()
