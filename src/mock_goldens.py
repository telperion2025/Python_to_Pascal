"""Records what unittest.mock of CPython 3.12 answers in a fixed scenario.

test_UnitTest.pas plays the same scenario on the Pascal Mock unit and
compares line by line.

Usage: python3.12 src/mock_goldens.py
"""

import re
import sys
from pathlib import Path
from unittest.mock import ANY, DEFAULT, Mock, call, mock_open, seal, sentinel

from pascal_literals import pas

OUT = (Path(__file__).resolve().parent.parent / 'units' / 'fpc' /
       'UnitTest' / 'mock_goldens.inc')
LINES = []


def note(value):
    text = value if isinstance(value, str) else repr(value)
    LINES.append(re.sub(r"id='\d+'", "id='0'", text))


def fails(function, *args, **kwargs):
    try:
        note(function(*args, **kwargs))
    except (Exception, AssertionError) as e:
        note(f'{type(e).__name__}: {e}')


def basics():
    m = Mock()
    note(m)
    fails(m.assert_called)
    fails(m.assert_called_once)
    fails(m.assert_not_called)
    fails(m.assert_called_with, 1, 'a', key=None)
    fails(m.assert_called_once_with, 1)
    fails(m.assert_any_call, 1)
    fails(m.assert_has_calls, [call(1)])
    note(m())
    note(m.foo)
    note(m.foo.bar)
    note(m.foo().bar)
    note(m().x()())
    m.return_value = 3
    note(m(1, 'it\'s', [1, 2.5], key={'a': (1,)}))
    note(m.call_args)
    note(m.call_count)
    note(m.call_args_list)
    note(m.mock_calls)
    note(m.method_calls)
    fails(m.assert_called_once)
    fails(m.assert_not_called)
    fails(m.assert_called_with, 1)
    fails(m.assert_called_with, 1, ANY, [1, ANY], key=ANY)
    fails(m.assert_called_once_with, 1)
    fails(m.assert_any_call)
    fails(m.assert_any_call, 2, b=1)
    m.reset_mock()
    note(m.mock_calls)
    note(m.foo.mock_calls)
    note(m())


def named():
    m = Mock(name='gateway')
    note(m)
    note(m.send)
    note(m())
    m.send('a', 1)
    m.send('b', retry=True)
    m.log.info('x').done()
    note(m.mock_calls)
    note(m.method_calls)
    note(m.log.mock_calls)
    note(m.log.info.mock_calls)
    fails(m.send.assert_called_once)
    fails(m.send.assert_called_once_with, 'b')
    fails(m.send.assert_called_with, 'b')
    fails(m.assert_has_calls, [call.send('a', 1), call.send('b', retry=True)])
    fails(m.assert_has_calls, [call.send('b', retry=True), call.send('a', 1)])
    fails(m.assert_has_calls, [call.send('b', retry=True), call.send('a', 1)],
          any_order=True)
    fails(m.assert_has_calls, [call.send('c'), call.send('a', 1)],
          any_order=True)
    fails(m.assert_has_calls, [call.send('c'), call.send('d')],
          any_order=True)
    fails(m.send.assert_has_calls, [call('a', 1)])
    fails(m.send.assert_has_calls, [call('a', ANY), call(ANY, retry=ANY)])
    note(m.mock_calls == [call(), call.send('a', 1),
                          call.send('b', retry=True), call.log.info('x'),
                          call.log.info().done()])


def effects():
    m = Mock()
    m.side_effect = [1, ValueError('wrong'), DEFAULT, None]
    m.return_value = 'default'
    fails(m)
    fails(m)
    fails(m)
    fails(m)
    fails(m)
    m.side_effect = KeyError('k')
    fails(m)
    m.side_effect = lambda *args, **kw: args[0] * 2 + kw.get('b', 0)
    fails(m, 4)
    fails(m, 4, b=1)
    m.side_effect = lambda *args: DEFAULT
    fails(m, 4)
    m.side_effect = None
    fails(m, 5)
    note(m.call_count)
    note(m.call_args_list)


def attributes():
    m = Mock(spec=['read', 'size'])
    fails(lambda: m.read)
    fails(lambda: m.write)
    m.write = 3
    note(m.write)
    note(hasattr(m, 'other'))
    m = Mock(spec_set=['read'])
    fails(lambda: setattr(m, 'write', 3))
    m = Mock()
    fails(lambda: m.assert_foo)
    fails(lambda: m.called_once)
    fails(lambda: m.has_calls)
    del m.gone
    fails(lambda: m.gone)
    m.configure_mock(**{'a.b.return_value': 7, 'c': 'text',
                        'a.side_effect': [5], 'd.return_value.e': 9})
    note(m.a.b())
    note(m.c)
    note(m.a())
    note(m.d().e)
    note(m.mock_calls)
    seal(m)
    fails(lambda: m.new)
    fails(lambda: m.a.new)
    fails(lambda: m.a.b.return_value)
    fails(lambda: setattr(m, 'new', 1))
    note(m.a.b())


def attached():
    m, child = Mock(), Mock(name='own')
    note(child)
    child(0)
    m.attach_mock(child, 'step')
    note(child)
    child(1)
    m.other(2)
    note(m.mock_calls)
    note(m.method_calls)
    m, other = Mock(), Mock()
    m.return_value = other
    note(other)
    m().run(1)
    note(m.mock_calls)
    m.reset_mock(return_value=True)
    note(m.mock_calls)
    note(m.return_value is other)


def values():
    note(sentinel.thing)
    note(sentinel.thing == sentinel.thing)
    note(sentinel.thing == sentinel.other)
    note(DEFAULT)
    note(ANY)
    note(call(1, a=2) == call(1, a=2))
    note(call(1, a=2) == call(1))
    note(call.x(1) == call.y(1))
    note(call(1, 'x', k=None))
    note(call.a.b(3))
    m = Mock()
    for i in range(12):
        m.step(i, name='step number %d' % i)
    note(m.mock_calls)
    fails(m.step.assert_called_once)


def files():
    m = mock_open(read_data='one\ntwo\nthree')
    f = m('data.txt')
    note(f.read(5))
    note(f.read())
    f = m('data.txt')
    note(f.readline())
    note(f.readlines())
    note(f.readline())
    f = m('out.txt', 'w')
    note(f.write('hello'))
    f.close()
    fails(m.assert_called_with, 'out.txt', 'r')
    note(f.mock_calls[-2:])


def main():
    assert sys.version_info[:2] == (3, 12)
    for scenario in (basics, named, effects, attributes, attached, values,
                     files):
        scenario()
    with open(OUT, 'w') as f:
        f.write('{ Recorded by src/mock_goldens.py; do not edit. }\n\n'
                f'const\n  cMockLines: array[0..{len(LINES) - 1}] of string '
                '= (\n')
        f.write(',\n'.join('    ' + pas(line) for line in LINES))
        f.write(');\n')
    print(len(LINES), 'lines')


if __name__ == '__main__':
    main()
