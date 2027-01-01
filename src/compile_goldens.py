"""Goldens of the compiler's checks from CPython 3.12.13.

    /opt/py312/bin/python3.12 src/compile_goldens.py

units/fpc/Code/compile_goldens.inc: compile() of small programs, some
written by hand and the others put together at random (always the same
ones), once with the filter "always" for SyntaxWarning and once with
"error".  An answer is 'ok' or the message and the four numbers of the
SyntaxError, then the warnings as [line message].

units/fpc/Ast/astopt_goldens.inc: the constant that the compiler's
optimiser makes of an expression, '-' when it leaves the expression."""

import dis
import os
import random
import re
import warnings

from pascal_literals import pas

R = random.Random(20261227)
UNITS = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                     '..', 'units', 'fpc')

# the string and number tokens that give the parser's warnings, and the
# errors around f-strings
PARSER = [
    r'f"\{6}"', r'f"\{{6}}\d"', r'f"\d{1}\q{2:\w}"', r'rf"\{6:\d}\d"',
    'f"""\n\\d\n{1}\n\\e"""', r'"\d" "\e"', 'b"\\777"', '"\\d\\777"',
    '1or 2', '1if"\\d"else 2', r'f"{1:\{2}}"', "f'\\d' '\\e'",
    "x('\\d',1or 2", "'\\d' 1or", 'f"a\\d{x:{y}\\q}\\p"', '"""a\n\n\\d"""',
    'f"{1or 2}"', '0x1for x in y', '1_0if 1else 2',
    '1.5if 1e5else 2jor 3', '0b1or 0o7and 1', 'f"{x:{{2}}}"',
    "x = 5\ny = '\\d'\nz = = 1or 2\n'\\e'", '"\\d"\n  "x"',
    'f"{x=:\\d}"', 'if 1:\n x="\\d"\n1or', '"\\d\\\n"\n',
    'class A:\n  """\\d\n\n"""\n', 'f"\\d{a!x}"', "print '\\d'",
    "f'\\d{", 'if 1: a 5', "a b'c' 'd'", "x = 'c' b'd'", 'f"{a\\b}"',
    'a \\b', "f'a}'", "f'{a!r:}}'", "f'{'", "f'{a b}'", "f'{a:{b}'",
    "x (y b'c' 'd')", "x y z b'c' 'd'", "x '\\x'", "x b'\u00e9'",
    "f'{a!r b}'", "f'{a:{b c}}'", "f'{print a}'", "x f'{a}'",
    "x f'''{a}\n'''",
    "f'{}'", "f'{!r}'", "f'{lambda x: 1}'", "f'{*a}'", "f'{a:{b:{c}}}'",
]

# what the compiler says about names, blocks and types
COMPILER = [
    'def f(*a: *T): pass', 'def f(*a: *T, b: *T = 1): pass',
    'class A(*b, **c): pass', 'class A[T](*b, c=1, **d): pass',
    'class A(G[*b]): x: G[*b]; x[*b] = 1',
    "match a:\n case f'z' if a: pass", "match a:\n case {f'z': 1}: pass",
    'match a:\n case {1: a, 1.0: b}: pass',
    'match a:\n case {-0.0: a, 0: b}: pass',
    'def f():\n x = 1\n def g():\n  global x\n  def h():\n'
    '   nonlocal x',
    'def f():\n x = 1\n def g():\n  def h():\n   nonlocal x',
    'nonlocal a\ndef f():\n global a',
    'def f[T]():\n nonlocal T', 'class C[T]:\n def f(self): nonlocal T',
    'type T[A] = lambda: (yield)', 'type T = (a := 1)',
    'type T = [b := 1 for a in x]', 'type T[A: (b := 1)] = 1',
    'type T[A: [b := 1 for a in x]] = 1', 'def f[T](a: (b := 1)): pass',
    'def f[T](a: [b := 1 for c in d]): pass',
    'def f[__classdict__](): pass', 'type T[*__classdict__] = 1',
    'class C[T]((yield)): pass', 'def f[T]() -> (await a): pass',
    'def f():\n type T = (yield 1)', 'def f(a: (yield)): pass',
    'from __future__ import annotations\ndef f(a: (yield)): pass',
    'from __future__ import annotations\na: (b := 1) = 2',
    'from __future__ import annotations\ndef f() -> (await a): pass',
    'from __future__ import annotations\na: [(b := 1) for c in d]',
    'from __future__ import annotations\ndef f():\n a: b = 1\n'
    ' def g(c: a): nonlocal a',
    'class C:\n type T = lambda: 1', 'class C:\n type T = [a for a in b]',
    'class C:\n def f[T: (a for a in b)](): pass',
    'class C:\n def f[T](a: {b: 1 for b in c}): pass',
    'class C:\n class D[T](lambda: 1): pass',
    'class C[T]:\n type T[U] = [a for a in b]',
    'class C:\n def f[T](a=lambda: 1): pass',
    '[a for a in [[b := 1 for c in d] for e in f]]',
    '[a for a in (lambda: (b := 1))]', '[a := 1 for a in b]',
    'class C: [a := 1 for b in c]', '[[a := 1 for b in c] for a in d]',
    'try: pass\nexcept a as b: pass\nelse: nonlocal b',
    'async def f():\n def g[T: [a async for a in b]](): pass',
    'async def f():\n type T = [a async for a in b]',
    'async def f():\n def g[T](a: [a async for a in b]): pass',
    'async def f():\n return [[a async for a in b] for c in d]',
    'def f():\n try: return\n finally: 1 is 1',
    'def f():\n try: return a\n finally:\n  try: return\n'
    '  finally: 1()',
    'while a:\n try: break\n finally: 1[1, 2]',
    'while a:\n try:\n  continue\n finally:\n  for b in c: break\n'
    '  "" is a',
    'def f():\n try: pass\n except* a:\n  with b: return 1',
    'def f():\n try: pass\n except* a:\n  try: return\n  finally: 1 is a',
    'def f():\n try: pass\n except* a: return 1',
    'def f():\n for a in b:\n  with c: break',
    'while 1 is a: pass', 'while 1 is a: 1()\nelse: 1[a, b]',
    'for a in 1 is b: 1()', 'assert (a, "b")', 'assert (a,)', 'assert ()',
    'assert ("a", "b"), c', '"a"()', '"a" "b"\n("c")', 'f"a"()',
    '(1, 2)()', '[1]()', '{1}()', '{1: 2}()', '(lambda: 1)()',
    '(a for a in b)()', 'None()', '...()', 'True()', '(1).a()',
    '"a"[b, c]', '"a"["b"]', '"a"[1.5]', '"a"[None]', '"a"[1:2]',
    '"a"[True]', '(1, 2)["a"]', '[1, 2][a, b]', '[1, 2]["a"]',
    '[1, 2][{1}]', '[1, 2][lambda: 1]', '[1, 2][f"a"]', '{1: 2}[a, b]',
    '{1}[a]', '1[a]', 'None[a]', '1.5[a]', '2j[a]', 'f"a"[b, c]',
    '(a for a in b)[1]', '(lambda: 1)[1]', '"a"[b, c] = 1',
    'del "a"[b, c]', '"a"[b, c] += 1', '(1)[a]: b', 'a is ()',
    'a is (b,)', 'a is ...', 'a is None is 1', 'a is not "b" is c',
    'a is 1 < 2', 'a is -1', 'a is not 1 + 1', 'a is b"c"', 'a is 1j',
    'a is f"b"', 'a is [1]', 'a in {1, 2} is 3', 'not a is 1',
    'not a is not 1', 'a = 1 is 1 is 1', 'def f(a=1 is 1): 1 is 1',
    '@f(1 is 1)\nclass C(1 is 1): 1 is 1', 'lambda a=1(): 1()',
    'a: 1() = 2()', '(a): 1() = 2()', 'a.b: 1() = 2()', 'a[1()]: 2()',
    'def f():\n (a): 1()', 'def f():\n a.b: 1()',
    'from __future__ import annotations\na: 1() = 2()',
    'from __future__ import annotations\ndef f(a: 1() = 2()) -> 3():'
    ' pass',
    'if 0: 1 is 1', 'if __debug__: 1 is 1', '"%s" % (1 is 1,)',
    '"%s|%5.2r" % (1 is 1, 1())', '[1 is a for a in 1()]',
    '(1 is a for a in 1())', '{1 is a: 1() for a in 1[1]}',
    'f"{1 is a!r:>{1()}}"', 'with 1 is a as b, 1() as c: pass',
    'del __debug__', '__debug__ = 1', 'def f(__debug__): pass',
    'match a:\n case __debug__: pass', 'for __debug__ in a: 1 is 1',
]


# Rules for the random programs: <X> stands for a part made by the rule X,
# <e> for an expression one level smaller.  "K" are constants, "N" names,
# "C" constant expressions, "P" patterns, "M" keys of mapping patterns.
RULES = {
    'K': ['0', '1', '-1', '2', '3', '7', '1.5', '-0.0', '0.5', '1e308',
          '2j', '1j', 'True', 'False', 'None', '...', '"ab"', '""',
          "'\u00e9\u4e2d'", 'b"xy"', 'b""', '10**20', '64', '127', '128',
          '300', '()', '(1,)', '(1,2)', '("a",(2,3))', '(1.5,None)',
          '(0,1,2,3,4,5,6,7)', '"%s"', '"x%5sy%%"', '2**60', '1_000'],
    'N': ['a', 'b', 'x', 'f'],
    'O': ['+', '-', '*', '*', '*', '/', '//', '%', '**', '<<', '>>', '|',
          '&', '^', '@'],
    'C': ['(<c> <O> <c>)'] * 6 + ['(-<c>)', '(~<c>)', '(not <c>)',
          '(<c>,<c>)', '(<c>)[<c>]', '(<c>,)', '__debug__'],
    'E': ['<e> is <e>', '(<e> is not <e>)', '(<e> < <e> is <e>)',
          '(<e> is <e> not in <e>)', '(<e>)(<e>)', '(<e>)[<e>]',
          '(<e>)[<e>:<e>]', '[<e>, <e>]', '{<e>, <e>}', '{<e>: <e>}',
          '(<e>, <e>)', '(<e>,)', '[<e> for x in <e> if <e>]',
          '(<e> for x in <e> for b in <e>)', '{<e>: <e> for x in <e>}',
          '{x for x in <e>}', '(lambda a=<e>: <e>)', '(not <e> is <e>)',
          '(not (<e>))', '(<e> in [<e>, <e>])', '(<e> in {<K>, <K>})',
          '(<e> if <e> else <e>)', "('%s|%5.2r' % (<e>, <e>))",
          "f'{<N>!r:>{1}}'", "f'{a is 1!r:>{1(2)}}'",
          '(<e> and <e> or <e>)', 'f(<e>, *<N>, k=<e>)', '(<e>).foo(<e>)',
          '(<e>)[1,<e>]', '(<e> <O> <e>)', '__debug__'],
    'W': ['(<N> := <e>)', '(yield)', '(yield <e>)', '(await <e>)',
          '(yield from <e>)', '[<e> async for <N> in <e>]'],
    'P': ['1', '-1', '1+2j', '"a"', 'b"x"', 'None', 'a', '_', 'x.y', '2',
          'f"z"', '1.0', 'True', '[<p>, <p>]', '{<M>: <p>, <M>: <p>}',
          '<p> | <p>', 'f(<p>, k=<p>)', '(<p> as b)'],
    'M': ['1', '1.0', '"a"', '-1', '-1.0', '0', '-0.0', 'x.y', '1+0j',
          'True', 'b"a"'],
    'S': ['a = <E>', '<E>', 'assert <E>', 'assert (<E>, "m")',
          'a: <E> = <E>', '(a): <E>', 'a[<E>]: <E>', 'a[<E>] += <E>',
          'del a[<E>]', 'raise <E>', 'type T[A: <E>] = <E>', 'x.y: <E>',
          'a.b = <E>', '([1])[<E>] = 1', '"a" "%s" % (<E>,)',
          'return <E>', 'return', 'break', 'continue'],
    'D': ['global <N>', 'nonlocal <N>', 'nonlocal T'],
    'B': ['while <E>:\n<L>', 'while <E>:\n<L>else:\n<B>',
          'for a in <E>:\n<L>', 'try:\n<B>finally:\n<B>',
          'try:\n<B>except <E> as b:\n<B>finally:\n<B>',
          'try:\n<B>except <E>:\n<B>else:\n<B>',
          'try:\n<B>except* <E>:\n<B>', 'if <E>:\n<B>else:\n<B>',
          'with <E> as x, <E>:\n<B>', '@f(<E>)\ndef f(b=<E>):\n<F>',
          'def f(a: <E>, b=<E>) -> <E>:\n<F>',
          'async def f(a: <E>) -> <E>:\n<F>',
          'async def f[T: <E>, *a, **b](a: <E>) -> <E>:\n<F>',
          'class C(<E>, m=<E>):\n<K>', 'class C[T: <E>](<E>):\n<K>',
          'match <E>:\n case <P>:\n <B>', 'match <E>:\n case <P> if <E>:\n'
          ' <B> case <P>:\n <B>'],
}


def expand(rule, depth, inside):
    """A text of the rule; inside: 'f' in a function, 'l' in a loop."""
    if rule in 'cep':
        rule = rule.upper()
        depth -= 1
    if rule == 'C' and (depth <= 0 or R.random() < 0.3):
        rule = 'K'
    elif rule == 'E' and (depth <= 0 or R.random() < 0.1):
        rule = 'N' if R.random() < 0.4 else 'K'
    elif rule == 'E' and R.random() < (0.05 if 'f' in inside else 0.005):
        rule = 'W'
    choices = RULES[rule]
    if rule == 'P' and depth <= 0:
        choices = choices[:13]
    text = R.choice(choices)
    return re.sub('<(.)>', lambda m: expand(m[1], depth, inside), text)


def block(depth, inside):
    return ''.join(statement(depth, inside)
                   for _ in range(R.choice([1, 1, 2])))


def statement(depth, inside):
    if depth <= 0 or R.random() < 0.3:
        while True:
            text = expand('D' if R.random() < 0.03 else 'S',
                          R.randrange(3), inside)
            word = text.split()[0]
            # a few of these stay in the wrong place
            if (R.random() < 0.03
                    or (word != 'return' or 'f' in inside)
                    and (word not in ('break', 'continue')
                         or 'l' in inside)):
                return text + '\n'
    text = R.choice(RULES['B'])
    out = []
    for line in text.split('\n'):
        kind = re.match(' ?<([BLFK])>', line)
        if kind:
            where = {'B': inside, 'L': inside + 'l', 'F': 'f', 'K': ''}
            pad = '  ' if line[0] == ' ' else ' '
            body = block(depth - 1, where[kind[1]])
            out += [pad + x for x in body.splitlines()]
            line = line[kind.end():]
        if line:
            out.append(re.sub('<(.)>', lambda m: expand(
                m[1], R.randrange(3), inside), line))
    return '\n'.join(out) + '\n'


def program():
    while True:
        text = block(3, '')
        if R.random() < 0.1:
            text = 'from __future__ import annotations\n' + text
        if len(text) < 400:
            return text


def compiled(text, action):
    with warnings.catch_warnings(record=True) as log:
        warnings.simplefilter('ignore')
        warnings.simplefilter(action, SyntaxWarning)
        try:
            compile(text, '<c>', 'exec')
            answer = 'ok'
        except SyntaxError as e:
            answer = '%s %s %s %s %s' % (e.msg, e.lineno, e.offset,
                                         e.end_lineno, e.end_offset)
        except (ValueError, OverflowError) as e:
            answer = '%s: %s' % (type(e).__name__, e)
    return answer + ''.join(' [%d %s]' % (w.lineno, w.message)
                            for w in log)


def folded(text):
    code = compile('x = ' + text, '<c>', 'exec')
    ops = [i for i in dis.get_instructions(code)
           if i.opname not in ('RESUME', 'NOP')]
    if ops[0].opname == 'LOAD_CONST' and ops[1].opname == 'STORE_NAME':
        return repr(ops[0].argval)
    return '-'


def write(path, name, width, rows):
    with open(os.path.join(UNITS, path), 'w', encoding='ascii',
              newline='\n') as f:
        f.write('{ Generated by src/compile_goldens.py from CPython 3.12. '
                'Do not edit. }\nconst\n')
        f.write('  %s: array[0..%d, 0..%d] of string = (\n' % (
            name, len(rows) - 1, width - 1))
        f.write(',\n'.join('  (' + ',\n   '.join(
            pas(x) for x in row) + ')' for row in rows))
        f.write(');\n')


def main():
    rows = []
    for text in PARSER + COMPILER + [program() for _ in range(900)]:
        always = compiled(text, 'always')
        error = compiled(text, 'error')
        # '=' for the same answer
        rows.append((text, always, '=' if error == always else error))
    write('Code/compile_goldens.inc', 'COMPILES', 3, rows)
    warnings.simplefilter('ignore')
    rows = []
    for _ in range(1500):
        text = expand('C', 3, '')
        rows.append((text, folded(text)))
    write('Ast/astopt_goldens.inc', 'FOLDS', 2, rows)


if __name__ == '__main__':
    main()
