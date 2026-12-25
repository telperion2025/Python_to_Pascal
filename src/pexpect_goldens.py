#!/usr/bin/env python3
"""Expected values for the tests of PExpect, from pexpect 4.9.0.

    pip install pexpect==4.9.0
    python3 src/pexpect_goldens.py > units/fpc/PExpect/pexpect_goldens.inc

SPLITS: a command line and its parts, all in hex, parted by '|'.
TALKS: a program that says the given pieces one after the other, what is
expected of it and what pexpect found. The fields are
  pieces  window  { kind ; patterns ; index ; before ; after }
with kind e (expect), x (expect_exact) or r (readline: before is the line).
"""
import random

import pexpect
from pexpect.spawnbase import SpawnBase


def h(s):
    return s.encode('utf-8').hex()


class Script(SpawnBase):
    def __init__(self, pieces, window):
        super().__init__(timeout=0.0, searchwindowsize=window or None,
                         encoding='utf-8')
        self.pieces = list(pieces)

    def read_nonblocking(self, size=1, timeout=None):
        if not self.pieces:
            raise pexpect.EOF('end')
        piece = self.pieces.pop(0)
        if piece == '':
            raise pexpect.TIMEOUT('late')
        return piece


def talk(pieces, window, steps):
    s = Script(pieces, window)
    # each call may read until something is found, without a clock
    s.timeout = None
    out = [','.join(h(p) or '-' for p in pieces), str(window)]
    for kind, patterns in steps:
        if kind == 'r':
            out.append('r;;0;%s;' % h(s.readline()))
            continue
        real = [{'EOF': pexpect.EOF, 'TIMEOUT': pexpect.TIMEOUT}.get(p, p)
                for p in patterns]
        f = s.expect if kind == 'e' else s.expect_exact
        try:
            i = f(real, timeout=None)
        except pexpect.EOF:
            i = -1
        except pexpect.TIMEOUT:
            i = -2
        after = s.after if isinstance(s.after, str) else ''
        out.append('%s;%s;%d;%s;%s' % (
            kind, ','.join(h(p) for p in patterns), i, h(s.before),
            h(after)))
    return '|'.join(out)


SPLITS = ["ls -l", "a 'b c' \"d e\" f\\ g h'i j'k", "a 'b", "a  b ",
          'a "" b', "''", " a", "x\\", "\t a\tb\n", "é 'ü ö'", "",
          "a\\'b \"it's\" '\"'", "ssh -o 'Host Key=no' u@h \"ls | wc\""]

login = ['Trying 192.0.2.1...\r\nUser Acc', 'ess Verification\r\n\r\nUser',
         'name: ', 'admin\r\nPassword: ', '\r\nr1', '#',
         'show version\r\nVersion 15.6\r\nr1#', 'exit\r\n', 'bye']
TALKS = [
    talk(login, 0, [('e', ['[Uu]sername: ']), ('e', ['[Pp]assword: ']),
                    ('e', ['r1#']), ('e', ['r\\d#']), ('e', ['EOF'])]),
    talk(login, 0, [('x', ['Username: ']), ('x', ['Login invalid',
                                                  'Password: ']),
                    ('x', ['r1#']), ('x', ['r1#', 'Version']),
                    ('x', ['nothing'])]),
    talk(login, 6, [('e', ['Password: ', 'EOF'])]),
    talk(login, 6, [('x', ['word: ']), ('x', ['r1#']), ('x', ['r1#'])]),
    talk(['ab', '', 'cd', 'ef'], 0,
         [('e', ['c', 'TIMEOUT']), ('e', ['c', 'TIMEOUT']),
          ('e', ['f', 'EOF']), ('e', ['x', 'EOF'])]),
    talk(['ab', '', 'cd', ''], 0,
         [('x', ['zz']), ('e', ['b.']), ('e', ['e']), ('x', ['EOF', 'd'])]),
    talk(['foobar'], 0, [('e', ['foo', 'foobar'])]),
    talk(['foobar'], 0, [('e', ['foobar', 'foo']), ('e', ['x'])]),
    talk(['foobar'], 0, [('e', ['bar', 'o+', 'oba'])]),
    talk(['foobar'], 0, [('x', ['bar', 'oba', 'ob'])]),
    talk(['a\r\nb\r', '\nlast'], 0, [('r', []), ('r', []), ('r', [])]),
    talk(['a\nb.c', '\r\n'], 0, [('e', ['a.b']), ('e', ['.*']),
                                 ('e', ['.+$'])]),
    talk(['grün', 'e Äpf', 'el'], 0, [('e', ['ü.']), ('x', ['Äpfel']),
                                      ('e', ['EOF', 'TIMEOUT'])]),
    talk(['x' * 3000 + 'needle', 'y' * 5000, 'needle!'], 0,
         [('x', ['needle']), ('x', ['needle'])]),
    talk(['x' * 9000 + 'nee', 'dle', 'y' * 9000, 'end'], 20,
         [('x', ['needle']), ('e', ['e.d'])]),
    talk(['x' * 9000, 'nee', 'dle', 'y' * 9000, 'end'], 0,
         [('x', ['needle', 'eedl']), ('x', ['nope', 'TIMEOUT', 'EOF'])]),
]
rnd = random.Random(20)
for _ in range(120):
    text = ''.join(rnd.choice('aabbc.\n') for _ in range(rnd.randint(0, 30)))
    pieces = []
    while text:
        n = rnd.randint(1, 6)
        pieces.append(text[:n])
        text = text[n:]
        if rnd.random() < 0.15:
            pieces.append('')
    steps = []
    for _ in range(rnd.randint(1, 5)):
        kind = rnd.choice('ex')
        pool = (['a+b', 'b.', 'c$', '[^a]a', 'a(b|c)', 'bb?c', '\\.'] if
                kind == 'e' else ['ab', 'ba', 'c.', 'abc', '.', 'bb', 'c\n'])
        patterns = rnd.sample(pool, rnd.randint(1, 3))
        for word in ('EOF', 'TIMEOUT'):
            if rnd.random() < 0.5:
                patterns.insert(rnd.randint(0, len(patterns)), word)
        steps.append((kind, patterns))
    TALKS.append(talk(pieces, 0, steps))


def emit(name, rows):
    print('  %s: array[0..%d] of string = (' % (name, len(rows) - 1))
    for i, row in enumerate(rows):
        parts = [row[j:j + 66] for j in range(0, len(row), 66)] or ['']
        end = ');' if i == len(rows) - 1 else ','
        print(' +\n'.join("    '%s'" % p for p in parts) + end)


print('{ made by src/pexpect_goldens.py from pexpect %s }' %
      pexpect.__version__)
print('const')
emit('SPLITS', [h(s) + '|' + ','.join(h(p) or '-' for p in
                                      pexpect.split_command_line(s))
                for s in SPLITS])
emit('TALKS', TALKS)
