#!/usr/bin/env python3.12
"""Record what CPython 3.12's IsolatedAsyncioTestCase and AsyncMock say, and
what unittest reports with a buffer (-b).

Writes units/fpc/UnitTest/async_goldens.inc for test_UnitTestAsync.pas,
which declares the same test classes and plays the same scenario on a mock.

Run: python3.12 src/unittest_async_goldens.py
"""

import asyncio
import contextvars
import io
import os
import re
import sys
import types
import unittest
from contextlib import redirect_stderr, redirect_stdout
from unittest.mock import DEFAULT, AsyncMock, call

from pascal_literals import pas
from unittest_goldens import clean

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'UnitTest', 'async_goldens.inc')
LOG = []
VAR = contextvars.ContextVar('var', default='none')


class Manager:
    def __init__(self, name, fails=False):
        self.name, self.fails = name, fails

    def __enter__(self):
        LOG.append('enter ' + self.name)
        if self.fails:
            raise ValueError('enter fails')

    def __exit__(self, *exc):
        LOG.append('exit ' + self.name)


class AsyncManager(Manager):
    async def __aenter__(self):
        await asyncio.sleep(0)
        return self.__enter__()

    async def __aexit__(self, *exc):
        await asyncio.sleep(0)
        self.__exit__()


class TAsyncOrder(unittest.IsolatedAsyncioTestCase):
    def setUp(self):
        LOG.append('setUp ' + VAR.get())
        VAR.set('setUp')
        self.addCleanup(LOG.append, 'cleanup')

    async def asyncSetUp(self):
        await asyncio.sleep(0)
        LOG.append('asyncSetUp ' + VAR.get())
        VAR.set('asyncSetUp')
        self.addAsyncCleanup(self.later)

    async def later(self):
        await asyncio.sleep(0)
        LOG.append('asyncCleanup ' + VAR.get())

    async def asyncTearDown(self):
        await asyncio.sleep(0)
        LOG.append('asyncTearDown ' + VAR.get())

    def tearDown(self):
        LOG.append('tearDown ' + VAR.get())

    async def test_a(self):
        await asyncio.sleep(0)
        LOG.append('a ' + VAR.get())
        VAR.set('a')

    async def test_context(self):
        self.enterContext(Manager('plain'))
        await self.enterAsyncContext(AsyncManager('async'))
        LOG.append('body')

    async def test_error(self):
        await asyncio.sleep(0)
        raise ValueError('late')

    async def test_fail(self):
        await asyncio.sleep(0)
        self.assertEqual(1, 2)

    async def test_skip(self):
        await asyncio.sleep(0)
        self.skipTest('no network')

    async def test_subtests(self):
        for i in range(3):
            with self.subTest(i=i):
                await asyncio.sleep(0)
                self.assertNotEqual(i, 1)

    @unittest.expectedFailure
    async def test_wrong(self):
        await self.enterAsyncContext(AsyncManager('bad', True))


class TAsyncBadSetUp(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        raise RuntimeError('asyncSetUp fails')

    async def test_x(self):
        LOG.append('never')


class TAsyncBadCleanup(unittest.IsolatedAsyncioTestCase):
    async def bad(self):
        await asyncio.sleep(0)
        raise RuntimeError('cleanup fails')

    async def test_x(self):
        self.addAsyncCleanup(self.bad)
        self.addCleanup(LOG.append, 'first')


class TContexts(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.enterClassContext(Manager('class'))

    def test_a(self):
        self.enterContext(Manager('one'))
        self.enterContext(Manager('two'))
        LOG.append('body')

    def test_b(self):
        self.enterContext(Manager('one'))
        self.enterContext(Manager('bad', True))


class TEquality(unittest.TestCase):
    def test_equal(self):
        self.addTypeEqualityFunc(int, self.near)
        self.assertEqual(5, 6)
        self.assertEqual(5.5, 5.5)
        self.assertEqual(5, 8)

    def near(self, first, second, msg=None):
        if abs(first - second) > 1:
            self.fail('%s is far from %s' % (first, second))


class TOutput(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        print('in setUpClass')

    @classmethod
    def tearDownClass(cls):
        print('in tearDownClass')
        raise RuntimeError('tearDownClass fails')

    def test_error(self):
        print('some output')
        print('some errors', file=sys.stderr)
        raise ValueError('bad value')

    @unittest.expectedFailure
    def test_expected(self):
        print('expected')
        self.fail('as said')

    def test_pass(self):
        print('nobody sees this')

    def test_subtests(self):
        for i in range(2):
            with self.subTest(i=i):
                print('part', i, end='')
                self.fail('no')

    def test_z_open(self):
        print('no line end', end='')
        self.fail('no')


class TBadOutput(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        print('before the error')
        raise RuntimeError('class fails')

    def test_x(self):
        pass


def report(classes, verbosity, buffer):
    module = types.ModuleType('test_UnitTestAsync')
    del LOG[:]
    module.setUpModule = lambda: print('in setUpModule')
    module.tearDownModule = lambda: print('in tearDownModule')
    sys.modules['test_UnitTestAsync'] = module
    if not buffer:
        del module.setUpModule, module.tearDownModule
    suite = unittest.TestSuite()
    for cls in classes:
        cls.__module__ = 'test_UnitTestAsync'
        suite.addTests(unittest.defaultTestLoader.loadTestsFromTestCase(cls))
    stream, out, err = io.StringIO(), io.StringIO(), io.StringIO()
    with redirect_stdout(out), redirect_stderr(err):
        unittest.TextTestRunner(stream, verbosity=verbosity,
                                buffer=buffer).run(suite)
    return (clean(stream.getvalue()), '|'.join(LOG), out.getvalue(),
            err.getvalue())


LINES = []


def note(value):
    text = value if isinstance(value, str) else repr(value)
    LINES.append(re.sub(r"id='\d+'", "id='0'", text))


def fails(function, *args, **kwargs):
    try:
        note(function(*args, **kwargs))
    except (Exception, AssertionError) as e:
        note(f'{type(e).__name__}: {e}')


async def answer(m, *args, **kwargs):
    try:
        note(await m(*args, **kwargs))
    except Exception as e:
        note(f'{type(e).__name__}: {e}')


def asserts(m):
    fails(m.assert_awaited)
    fails(m.assert_awaited_once)
    fails(m.assert_not_awaited)
    fails(m.assert_awaited_with, 1, k=2)
    fails(m.assert_awaited_once_with, 1, k=2)
    fails(m.assert_any_await, 1, k=2)
    fails(m.assert_has_awaits, [call(1, k=2)])
    fails(m.assert_has_awaits, [call(1, k=2)], any_order=True)
    fails(m.assert_has_awaits, [call(1, k=2), call(7), call('x')],
          any_order=True)
    note(m.await_count)
    note(m.await_args_list)
    note(m.call_count)
    note(m.mock_calls)


async def mocks():
    m = AsyncMock()
    note(m)
    note(m.foo)
    asserts(m)
    m.return_value = 3
    await answer(m, 1, k=2)
    asserts(m)
    note(m.await_args)
    await answer(m, 'x')
    asserts(m)
    waiting = m(5)
    note(m.call_count)
    note(m.await_count)
    note(await waiting)
    note(m.await_count)
    task = asyncio.create_task(m(6))
    note(await task)
    note(m.await_args)
    m.reset_mock()
    asserts(m)
    m = AsyncMock(name='gate')
    note(m)
    note(m.send)
    note(await m.send('a'))
    note(m.mock_calls)
    asserts(m.send)
    m.send.side_effect = [1, ValueError('bad'), DEFAULT]
    m.send.return_value = 'default'
    for i in range(4):
        await answer(m.send, i)
    note(m.send.await_count)
    m.send.side_effect = KeyError('k')
    await answer(m.send)
    m.send.side_effect = lambda *args: list(args)
    await answer(m.send, 1, 2)
    note(m.method_calls)
    m.reset_mock()
    note(m.send.await_count)
    m = AsyncMock(spec=['load'])
    fails(lambda: m.other)


def main():
    if sys.version_info[:2] != (3, 12):
        sys.exit('needs CPython 3.12')
    runs = [([TAsyncOrder, TAsyncBadSetUp, TAsyncBadCleanup], 2, False),
            ([TContexts, TEquality], 2, False),
            ([TOutput, TBadOutput, TContexts], 1, True),
            ([TAsyncOrder], 1, True)]
    reports = [report(*r) for r in runs]
    asyncio.run(mocks())
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Written by src/unittest_async_goldens.py with CPython %s; '
                'do not edit. }\n\ntype\n  TReportCase = record\n'
                '    Text, Log, StdOut, StdErr: string;\n  end;\n\nconst\n'
                % sys.version.split()[0])
        f.write('  cReports: array[0..%d] of TReportCase = (\n'
                % (len(runs) - 1))
        f.write(',\n'.join('  (Text:\n    %s;\n    Log:\n    %s;\n    StdOut:'
                           '\n    %s;\n    StdErr:\n    %s)'
                           % tuple(pas(x) for x in r) for r in reports)
                + ');\n\n')
        f.write('  cMockLines: array[0..%d] of string = (\n'
                % (len(LINES) - 1))
        f.write(',\n'.join('    ' + pas(line) for line in LINES) + ');\n')
    print(len(runs), 'reports,', len(LINES), 'lines')


if __name__ == '__main__':
    main()
