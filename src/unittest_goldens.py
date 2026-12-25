#!/usr/bin/env python3.12
"""Record what CPython 3.12's unittest and unittest.mock say.

Writes units/fpc/UnitTest/unittest_goldens.inc: assertion calls with their
arguments (pickled) and the message of the failure ('' when the assertion
holds), and the reports of a set of test classes that test_UnitTest.pas
declares as well.

Run: python3.12 src/unittest_goldens.py
"""

import io
import os
import pickle
import random
import re
import sys
import types
import unittest

from pascal_literals import pas

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'UnitTest', 'unittest_goldens.inc')


class Probe(unittest.TestCase):
    def runTest(self):
        pass


def call(method, args, msg=None, long_message=True, max_diff=640):
    case = Probe()
    case.longMessage = long_message
    case.maxDiff = max_diff
    try:
        getattr(case, method)(*args, msg=msg)
    except AssertionError as e:
        return str(e)
    return ''


def cases():
    rng = random.Random(12)
    out = []

    def add(method, *args, msg=None, long_message=True, max_diff=640):
        out.append((method, args, msg, long_message, max_diff,
                    call(method, args, msg, long_message, max_diff)))

    big = list(range(40))
    text = 'The quick brown fox jumps over the lazy dog. ' * 4
    values = [None, True, False, 0, 1, -3, 1.0, 2.5, 'a', 'b', '', 'caf\xe9',
              [], [1], [1, 2, 3], [1, 2, 4], (1, 2), (1, 2, 3), {}, {'a': 1},
              {'a': 2}, {'a': 1, 'b': [1, 2]}, {1}, {1, 2}, b'x', 10 ** 25,
              [[1, 2], [3, 4]], [[1, 2], [3, 5]], 'one\ntwo\nthree\n',
              'one\n2\nthree\n', 'one\ntwo', big, big[:-1], big + [1],
              text, text + 'x', text[:90] + '!' + text[91:],
              'x' + text, {'key%d' % i: i for i in range(12)},
              {'key%d' % i: i * (i != 7) for i in range(12)},
              tuple('abcdefgh' * 6), tuple('abcdefgh' * 5 + 'abcdefgz')]
    for a in values:
        for b in values:
            if type(a) is type(b) or rng.random() < 0.15:
                add('assertEqual', a, b)
                if rng.random() < 0.3:
                    add('assertNotEqual', a, b)
    add('assertEqual', 1, 2, msg='sum')
    add('assertEqual', 1, 2, msg='sum', long_message=False)
    add('assertEqual', 1, 2, long_message=False)
    add('assertEqual', big, big[::-1], max_diff=None)
    add('assertEqual', big, big[::-1], max_diff=40, msg='reversed')
    add('assertEqual', [1, 2], [1, 3], msg='lists', max_diff=5)
    add('assertEqual', text, text.upper(), max_diff=100)
    for a, b in ((1.0, 1.00000001), (1.0, 1.0000001), (0.0, 5e-8),
                 (0.0, 5.0000001e-8), (3.14159, 3.14), (1, 1), (2.5, 3.0),
                 (float('inf'), 1.0), (1e300, 2e300)):
        for places in (7, 0, 2, 1):
            add('assertAlmostEqual', float(a), float(b), places)
            add('assertNotAlmostEqual', float(a), float(b), places)
    for a, b in (([1, 2], (1, 2)), ([1, 2], (1, 3)), ([1], [1, 2, 3]),
                 ([1, 2, 3], [1]), ([], ['a']), (3, [1])):
        add('assertSequenceEqual', a, b)
        add('assertListEqual', a, b)
        add('assertTupleEqual', a, b)
    add('assertDictEqual', 1, {})
    add('assertDictEqual', {}, [2])
    add('assertSetEqual', {1}, [2])
    add('assertSetEqual', [1], {2})
    add('assertSetEqual', {1, 2, 3}, {2, 3, 4})
    for a, b in (([0, 1, 1], [1, 0, 1]), ([0, 0, 1], [0, 1]),
                 ([[1], [2]], [[2], [3]]), ('ab', 'ba')):
        a, b = (list(x) if isinstance(x, str) else x for x in (a, b))
        add('assertCountEqual', a, b)
        add('assertCountEqual', b, a, msg='again')
    for m, c in ((1, [1, 2]), (3, [1, 2]), ('a', 'cab'), ('z', 'cab'),
                 ('k', {'k': 1}), ('q', {'k': 1}), (2, (1, 2)), (5, {1})):
        add('assertIn', m, c)
        add('assertNotIn', m, c, msg='note')
    for a, b in ((1, 2), (2, 1), (1, 1), (1.5, 1), ('a', 'b'), ('b', 'a'),
                 ([1], [1, 2]), ((2,), (1, 5))):
        for m in ('assertLess', 'assertLessEqual', 'assertGreater',
                  'assertGreaterEqual'):
            add(m, a, b)
    for v in (None, 0, 'x', [None]):
        add('assertIsNone', v)
        add('assertIsNotNone', v)
    for t, p in (('hello world', 'wor'), ('hello', '^x+$'),
                 ("it's", '[a-z]'), ('abc123', r'\d+')):
        add('assertRegex', t, p)
        add('assertNotRegex', t, p, msg='pattern')
    return out


# The classes that test_UnitTest.pas declares with the same names.

LOG = []


class TPlain(unittest.TestCase):
    def test_error(self):
        raise ValueError('bad value')

    def test_fail(self):
        self.assertEqual(1, 2)

    def test_pass(self):
        """First line.

        More."""

    @unittest.skip('not now')
    def test_skipped(self):
        raise ValueError

    def test_skip_inside(self):
        self.skipTest('halfway')

    @unittest.expectedFailure
    def test_expected(self):
        self.assertTrue(False)

    @unittest.expectedFailure
    def test_unexpected(self):
        pass

    def test_subtests(self):
        for i in range(4):
            with self.subTest(i=i):
                self.assertEqual(i % 2, 0)
        with self.subTest('named', a='x'):
            with self.subTest(b=2, a='y'):
                raise KeyError('k')


class TFixtures(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        LOG.append('setUpClass')
        cls.addClassCleanup(LOG.append, 'classCleanup')

    @classmethod
    def tearDownClass(cls):
        LOG.append('tearDownClass')

    def setUp(self):
        LOG.append('setUp ' + self._testMethodName)
        self.addCleanup(LOG.append, 'cleanup 1')
        self.addCleanup(LOG.append, 'cleanup 2')

    def tearDown(self):
        LOG.append('tearDown')

    def test_a(self):
        LOG.append('a')

    def test_b(self):
        LOG.append('b')
        self.fail('no')


class TBadSetUp(unittest.TestCase):
    def setUp(self):
        raise RuntimeError('setUp fails')

    def tearDown(self):
        LOG.append('never')

    def test_x(self):
        pass


class TBadClass(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        raise RuntimeError('class fails')

    def test_x(self):
        pass

    def test_y(self):
        pass


@unittest.skip('whole class')
class TSkipClass(unittest.TestCase):
    def test_x(self):
        pass


class TGood(unittest.TestCase):
    def test_1(self):
        pass

    def test_2(self):
        pass


CLASSES = [TPlain, TFixtures, TBadSetUp, TBadClass, TSkipClass, TGood]


def clean(report):
    """Without traceback frames and times."""
    out, skipping = [], False
    for line in report.split('\n'):
        if line.startswith('Traceback (most recent call last):'):
            skipping = True
            continue
        if skipping:
            if line.startswith(' '):
                continue
            skipping = False
        out.append(line)
    return re.sub(r'in \d+\.\d+s', 'in 0.000s', '\n'.join(out))


def report(classes, verbosity, failfast=False):
    module = types.ModuleType('test_UnitTest')
    del LOG[:]
    module.setUpModule = lambda: LOG.append('setUpModule')
    module.tearDownModule = lambda: LOG.append('tearDownModule')
    sys.modules['test_UnitTest'] = module
    suite = unittest.TestSuite()
    for cls in classes:
        cls.__module__ = 'test_UnitTest'
        suite.addTests(unittest.defaultTestLoader.loadTestsFromTestCase(cls))
    stream = io.StringIO()
    result = unittest.TextTestRunner(stream, verbosity=verbosity,
                                     failfast=failfast).run(suite)
    return clean(stream.getvalue()), repr(result), '|'.join(LOG)


def main():
    if sys.version_info[:2] != (3, 12):
        sys.exit('needs CPython 3.12')
    all_cases = cases()
    runs = [(CLASSES, 1, False), (CLASSES, 2, False), (CLASSES, 0, False),
            (CLASSES, 2, True), ([TGood], 1, False), ([TSkipClass], 1, False),
            ([], 1, False), ([TPlain, TGood], 1, True)]
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Written by src/unittest_goldens.py with CPython %s; do '
                'not edit. }\n\ntype\n  TAssertCase = record\n'
                '    Method, Args, Msg: string;\n    HasMsg, LongMessage: '
                'Boolean;\n    MaxDiff: Integer;\n    Expected: string;\n'
                '  end;\n  TReportCase = record\n    Text, Repr, Log: string;\n'
                '  end;\n\nconst\n' % sys.version.split()[0])
        f.write('  cAssertCases: array[0..%d] of TAssertCase = (\n'
                % (len(all_cases) - 1))
        rows = []
        for method, args, msg, long_message, max_diff, expected in all_cases:
            rows.append(
                '  (Method: %s; Args:\n    %s;\n    Msg: %s; HasMsg: %s; '
                'LongMessage: %s; MaxDiff: %d;\n    Expected:\n    %s)'
                % (pas(method), pas(pickle.dumps(args, 4).hex()),
                   pas(msg or ''), msg is not None, long_message,
                   -1 if max_diff is None else max_diff, pas(expected)))
        f.write(',\n'.join(rows) + ');\n\n')
        f.write('  cReports: array[0..%d] of TReportCase = (\n'
                % (len(runs) - 1))
        f.write(',\n'.join('  (Text:\n    %s;\n    Repr: %s;\n    Log:\n    %s)'
                           % tuple(pas(x) for x in report(*r)) for r in runs)
                + ');\n')
    print(len(all_cases), 'assertions,', len(runs), 'reports')


if __name__ == '__main__':
    main()
