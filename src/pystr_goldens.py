"""Writes units/fpc/PyStr/pystr_goldens.inc: the methods of str in real
CPython 3.12, on short texts of many scripts.

    python3.12 src/pystr_goldens.py

A case is the name of the method, its arguments and the result, with #1
between them. A list is its length and its items, each after #2. DIGESTS
has a checksum for each method that takes no argument, over its results
for all characters."""

import os
import random

from pascal_literals import pas

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                   'units', 'fpc', 'PyStr', 'pystr_goldens.inc')
CASES = 6000
CHARS = ('aAbBzZ09_ -+.\t\n\r\x0b\x0c\x1c\x1e\x1f\x85\xa0\xad\xb2\xb5\xdf\xc4'
         '\xe4\xe9\u0130\u0131\u0149\u0345\u0301\u01c4\u01c5\u01c6\u03a3\u03c3'
         '\u03c2\u0391\u03b1\u0390\u0416\u0436\u0587\u05d0\u0661\u0967\u10d0'
         '\u1c90\u13a0\uab70\u1e9e\u1fb3\u1fbc\u1ff7\u2009\u2028\u2029\u2075'
         '\u2160\u2170\u24b6\u24d0\u3007\u4e00\uff11\ufb01\ufb03\U00010400'
         '\U00010428\U0001d7d8\U0001f600\'"$\u200d')
PLAIN = ['lower', 'upper', 'title', 'capitalize', 'swapcase', 'casefold',
         'isalpha', 'isalnum', 'isascii', 'isdecimal', 'isdigit', 'isnumeric',
         'islower', 'isupper', 'istitle', 'isprintable', 'isspace']
SEARCH = ['count', 'find', 'rfind', 'index', 'rindex', 'startswith',
          'endswith']
STRIP = ['strip', 'lstrip', 'rstrip']
WIDTH = ['center', 'ljust', 'rjust']
SPLIT = ['split', 'rsplit']
PAIR = ['removeprefix', 'removesuffix', 'partition', 'rpartition']

rnd = random.Random(20261227)


def text(most, chars=CHARS):
    return ''.join(rnd.choice(chars) for _ in range(rnd.randrange(most + 1)))


def few():
    """few characters, so that they come again"""
    return ''.join(rnd.sample(CHARS, 3))


def show(value):
    if isinstance(value, str):
        return value
    if isinstance(value, (list, tuple)):
        return ''.join([str(len(value))] + ['\2' + v for v in value])
    return str(value)


def make_case():
    kind = rnd.randrange(12)
    if kind < 3:
        return rnd.choice(PLAIN), [text(8)]
    chars = few()
    s = text(12, chars)
    if kind < 5:
        args = [s, text(2, chars)]
        if rnd.random() < .5:
            args.append(rnd.randrange(-14, 15))
            if rnd.random() < .6:
                args.append(rnd.randrange(-14, 15))
        return rnd.choice(SEARCH), args
    if kind == 5:
        if rnd.random() < .5:
            return rnd.choice(STRIP), [' \u2009' + text(4) + '\x85\t']
        return rnd.choice(STRIP), [s, text(2, chars)]
    if kind == 6:
        args = [s, rnd.randrange(-1, 20)]
        if rnd.random() < .6:
            args.append(rnd.choice(CHARS) if rnd.random() < .9 else text(2))
        return rnd.choice(WIDTH), args
    if kind == 7:
        if rnd.random() < .5:
            return 'zfill', [rnd.choice(['', '+', '-', '\u0661']) + text(4),
                             rnd.randrange(-1, 12)]
        return 'expandtabs', [text(10, 'a\t\n\r\u4e00\u0301'),
                              rnd.randrange(-1, 9)]
    if kind == 8:
        args = [s, text(2, chars), text(2)]
        if rnd.random() < .5:
            args.append(rnd.randrange(-1, 4))
        return 'replace', args
    if kind == 9:
        if rnd.random() < .5:
            return rnd.choice(SPLIT), [text(12, 'a \u2009\x1f\u4e00'),
                                       rnd.randrange(-1, 4)]
        return rnd.choice(SPLIT), [s, text(2, chars), rnd.randrange(-1, 4)]
    if kind == 10:
        if rnd.random() < .5:
            return 'splitlines', [text(12, 'a\n\r\x0b\x0c\x1c\x1d\x1e\x1f\x85'
                                       '\u2028\u2029'), rnd.random() < .5]
        return rnd.choice(PAIR), [s, text(2, chars)]
    choice = rnd.randrange(4)
    if choice == 0:
        x = text(4)
        y = text(4) if rnd.random() < .1 else \
            ''.join(rnd.choice(CHARS) for _ in x)
        return 'translate', [text(8, x or 'a'), x, y, text(1, x or 'a')]
    if choice == 1:
        return 'join', [text(2)] + [text(3) for _ in range(rnd.randrange(4))]
    if choice == 2:
        return 'item', [s, rnd.randrange(-13, 14)]
    return 'slice', [s, rnd.randrange(-14, 15), rnd.randrange(-14, 15)]


def run(name, args):
    s, rest = args[0], args[1:]
    try:
        if name == 'translate':
            return show(s.translate(str.maketrans(*rest)))
        if name == 'join':
            return show(s.join(rest))
        if name == 'item':
            return show(s[rest[0]])
        if name == 'slice':
            return show(s[rest[0]:rest[1]])
        if name in SPLIT and len(rest) == 1:
            return show(getattr(s, name)(None, rest[0]))
        return show(getattr(s, name)(*rest))
    except (ValueError, TypeError, IndexError) as e:
        return '!%s: %s' % (type(e).__name__, e)


def digest(name):
    """FNV-1a, 32 bits"""
    h = 0x811c9dc5
    for cp in range(0x110000):
        for b in show(getattr(chr(cp), name)()).encode('utf-8',
                                                       'surrogatepass'):
            h = (h ^ b) * 0x01000193 & 0xffffffff
    return h


def main():
    out = ['{ Written by src/pystr_goldens.py from CPython 3.12; do not '
           'edit. }', '', 'const',
           '  DIGESTS: array[0..%d] of record Name: string; Sum: LongWord; '
           'end = (' % (len(PLAIN) - 1)]
    out.append(',\n'.join("    (Name: '%s'; Sum: %d)" % (n, digest(n))
                          for n in PLAIN) + ');')
    out.append('  CASES: array[0..%d] of string = (' % (CASES - 1))
    items = []
    for _ in range(CASES):
        name, args = make_case()
        items.append('    ' + pas('\1'.join([name] + [str(a) for a in args] +
                                            [run(name, args)])))
    out.append(',\n'.join(items) + ');')
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('\n'.join(out) + '\n')


if __name__ == '__main__':
    main()
