"""Goldens of marshal from CPython 3.12.13.

    /opt/py312/bin/python3.12 src/marshal_goldens.py

units/fpc/Marshal/marshal_goldens.inc: VALUES has values with their bytes in
each version of the format, PROGRAMS the bytes of code objects, which are
those of a .pyc file, and BAD bytes that are no value with the error."""

import marshal
import os

from pascal_literals import pas

UNITS = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                     '..', 'units', 'fpc')
VALUES = [
    None, True, False, ..., StopIteration, 0, 1, -1, -5, -6, 256, 257,
    2**31 - 1, 2**31, -2**31, -2**31 - 1, 2**62, 2**63, -2**63, 2**64,
    10**40, -10**40, 2**15, 2**30, 2**45, 2**75 + 1, 32767 << 60,
    0.0, -0.0, 1.5, -2.25, 0.1, 1e300, 5e-324, 1e1000, -1e1000, 1e16,
    1j, -0.5 + 2j, complex(1e1000, -0.0), 123456.789,
    '', 'a', 'ab', 'hello world', '\u00e9', '\u00e9\u00e8', '\u20ac',
    '\U0001f600', '\ud800', 'a\0b', 'x' * 255, 'x' * 256, '\u0100',
    b'', b'a', b'ab', b'\0\xff\r\n', b'x' * 300,
    (), (1,), (1, 2), (1, (2, (3,))), ('a', 'a', 'bc', 'bc'),
    tuple(range(300)), (1000, 1000, 1.5, 1.5), ((), (), b'', b'', '', ''),
    [], [1, 'two', 3.0], [[], [[]]], [None, ..., True],
    {}, {1: 2}, {'a': [1], 'b': {'c': ()}, 3: None, (1, 2): 'x'},
    set(), {1}, {1, 2, 3}, {'b', 'a'}, {1.5, 'x', None, b'y', 1000},
    frozenset(), frozenset({1}), frozenset({'ab', 'cd', 300, 2.5, (1, 2)}),
    {frozenset({1}), frozenset({2, 3})}, [{'k': {1, 2}}, ({2},)],
]

PROGRAMS = [
    '', 'x = 1', 'def f(): pass', 'x = 1000, 1000\ny = 1000',
    '"a b"; x = "a b"',
    'class A:\n def f(self): return "a b", "c"\n class B: x = "a b"',
    'class A:\n class B: x = "A.B"\nclass C:\n class D: pass\n y = "C.D"',
    'x = "C.D"\nclass C:\n class D: pass', 'def f[T](a: T): pass',
    'class A[T]:\n def f[U](self, a: U): pass', 'x = a in {"a", "b c", 1000}',
    'def f(a, *b, c=1.5, **d):\n def g(): return a, 1.5\n return g',
    'def f():\n "doc string"\n return "doc string"', 'x = b"a", b"", b"ab"',
    'x = 1.5, -0.0, 0.0, 2j\ndef f(): return 1.5, 2j, "x y"',
    'x = ("a b", 1000, (2000, "a b"))\ny = 2000, "a b"\nz = (2000, "a b")',
    'import a.b, c\nfrom a.b import c as d, e\nx = "a.b", "c"',
    'x = "\u00e9", "\u00e9\u00e8", "\u20ac", " ", ""\n\u00e4 = 1',
    'try: a\nexcept b as c: d\nfinally: e', 'f(a=1, b=2); g(a=1, b=2)',
    'x = lambda: (yield)\ny = [lambda: a for a in b]\nz = lambda: 1000',
    'x = 2**70, 2**70\ndef f(): return 2**70', 'x = "%s"' % ('a' * 300),
    'x = "%s"' % ('a ' * 200), 'x = (%s)' % ', '.join(map(str, range(260))),
    'from __future__ import annotations\ndef f(a: b.c) -> "d e": x: int = 1',
    'x = None, True, ..., False', 'x = a in {1, 2}\ny = b in {1, 2}',
    'def f(a, b): pass\ndef g(a, b): pass\nx = ("a", "b")',
    'match a:\n case {"x y": b, **c}: d\n case A(x=1): "x y"',
]

BAD = [
    b'', b'i', b'i\1', b'i\1\0\0', b'\xff', b'?', b'0', b'[', b'[\1\0\0\0',
    b'[\1\0\0\x000', b'(\1\0\0\x000', b')\1', b')\x010', b')',
    b'<\1\0\0\x000', b'>\1\0\0\x000', b'{', b'{N', b'{0', b'{N0', b'{NN',
    b'{NN0', b'{[\0\0\0\0N0', b'<\1\0\0\0[\0\0\0\0', b'r\0\0\0\0',
    b'r\xff\xff\xff\xff', b')\2\xe9\1\0\0\0r\0\0\0\0',
    b')\2\xe9\1\0\0\0r\1\0\0\0', b'(\xff\xff\xff\xff', b'[\xff\xff\xff\xff',
    b'<\xff\xff\xff\xff', b's\xff\xff\xff\xff', b's\5\0\0\0abc',
    b'u\xff\xff\xff\xff', b'u\1\0\0\0\xff', b'u\2\0\0\0\xc3\xa9', b'z',
    b'z\3ab', b'z\2\xe9a', b'a\2\0\0\0ab', b'a\xff\xff\xff\xff', b'A\1\0\0\0b',
    b'Z\1b', b't\1\0\0\0b', b'f', b'f\3', b'f\x031.5', b'f\3abc', b'f\3inf',
    b'f\4-inf', b'f\3nan', b'f\x051e400', b'g\0', b'x\x011\x012',
    b'x\x011', b'y' + bytes(16), b'y', b'l', b'l\0\0\0\0', b'l\1\0\0\0',
    b'l\1\0\0\0\0\0', b'l\1\0\0\0\xff\xff', b'l\1\0\0\0\xff\x7f',
    b'l\1\0\0\0\0\x80', b'l\xff\xff\xff\xff\5\0', b'l\2\0\0\0\0\0\1\0',
    b'l\0\0\0\x80', b'I\1\2\3\4\5\6\7\x08', b'I\1', b'I' + b'\xff' * 8,
    b'c', b'c' + bytes(20), b'c' + bytes(20) + b's\0\0\0\0', b'N' + b'junk',
    b'\xce', b')\2\xcer\0\0\0\0', b')\2\xfa\3a br\0\0\0\0', b'S', b'.', b'\xae',
    b'[\2\0\0\0\xfb\1\0\0\0Nr\0\0\0\0', b'>\2\0\0\0NN', b'<\0\0\0\0',
    b'{\xe9\1\0\0\0Nr\0\0\0\0T0', b'{TNi\1\0\0\0F0',
]


def fresh(value):
    """The value made anew, so that nothing else refers to it."""
    return marshal.loads(marshal.dumps(value, 0))


def shown(value):
    """repr(), with the items of sets in the order of the bytes."""
    kind = type(value)
    if kind in (set, frozenset) and value:
        items = sorted(value, key=lambda i: marshal.dumps(fresh(i)))
        text = '{' + ', '.join(shown(i) for i in items) + '}'
        return text if kind is set else 'frozenset(' + text + ')'
    if kind is tuple:
        return '(' + ', '.join(shown(i) for i in value) + (
            ',)' if len(value) == 1 else ')')
    if kind is list:
        return '[' + ', '.join(shown(i) for i in value) + ']'
    if kind is dict:
        return '{' + ', '.join(shown(k) + ': ' + shown(v)
                               for k, v in value.items()) + '}'
    return repr(value)


def write(name, rows, more):
    with open(os.path.join(UNITS, 'Marshal/marshal_goldens.inc'),
              'a' if more else 'w', encoding='ascii', newline='\n') as f:
        f.write('\n' if more else '{ Generated by src/marshal_goldens.py '
                'from CPython 3.12. Do not edit. }\nconst\n')
        f.write('  %s: array[0..%d, 0..%d] of string = (\n' % (
            name, len(rows) - 1, len(rows[0]) - 1))
        f.write(',\n'.join('  (' + ',\n   '.join(
            pas(x) for x in row) + ')' for row in rows))
        f.write(');\n')


def read(data):
    try:
        return 'ok', shown(marshal.loads(data))
    except (ValueError, EOFError, TypeError) as e:
        return type(e).__name__, str(e)


def main():
    write('VALUES', [
        (shown(v),) + tuple(marshal.dumps(fresh(v), i).hex()
                            for i in range(5)) for v in VALUES], False)
    rows = []
    for text in PROGRAMS:
        code = compile(text, '<' + 'c>', 'exec')
        rows.append((text, marshal.dumps(code).hex()))
    write('PROGRAMS', rows, True)
    write('BAD', [(b.hex(),) + read(b) for b in BAD], True)


if __name__ == '__main__':
    main()
