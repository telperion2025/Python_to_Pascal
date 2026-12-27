"""Record bytes patterns with the flag LOCALE as goldens for the unit Re.

Run with CPython 3.12 on Linux with three locales of one byte a character:

    localedef -i de_DE -f ISO-8859-1 de_DE.ISO-8859-1
    localedef -i tr_TR -f ISO-8859-9 tr_TR.ISO-8859-9
    localedef -i ru_RU -f KOI8-R ru_RU.KOI8-R
    python3.12 src/re_locale_goldens.py

Writes units/fpc/Re/re_locale_goldens.inc (the checked-in one was made with
3.12.13): for each locale isalnum, tolower and toupper of all bytes, and what
each pattern finds in a subject with every byte.
"""

import ctypes
import locale
import random
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pascal_literals import pas  # noqa: E402

OUT = (Path(__file__).resolve().parents[1] / 'units' / 'fpc' / 'Re' /
       're_locale_goldens.inc')
NAMES = ['C', 'de_DE.ISO-8859-1', 'tr_TR.ISO-8859-9', 'ru_RU.KOI8-R']
RNG = random.Random(20261227)
LIBC = ctypes.CDLL(None)
# letters of the three code pages, and signs that are none
PIECES = [b'i', b'I', b'\xe9', b'\xc9', b'\xdf', b'\xfd', b'\xdd', b'\xc1',
          b'\xe1', b'\xff', b'\xd7', b'_', b'5', b' ', b'k', b'\xa3', b'\xb3']
FIXED = [rb'\w', rb'\W', rb'\w+', rb'\b', rb'\B', rb'\b\w+\b', rb'[\w]',
         rb'[^\w]', rb'[\W\d]', rb'[^\W\d]+', rb'\d', rb'\s', rb'(.)\1',
         rb'(\w)[^\w]*\1', rb'(?=\w)\W', rb'.', rb'[^a-z]+', rb'(?s:.)\b',
         rb'(?i)[a-z]+', rb'(?i:i)\w', rb'(?-i:i)\w', rb'(?a:\w+)',
         rb'(?a:\w)(?L:\w)', rb'\w{2,3}?', rb'(?:\w|-)+', rb'(?<!\w)\w',
         rb'(?<=\w)\W', rb'[\xc0-\xde]', rb'[^\xc0-\xde]+', rb'[\xe0-\xff]+',
         rb'[\s\w]+', rb'(?(?=x)a|b)']


def tables():
    def text(function):
        return bytes(function(i) & 255 for i in range(256))
    return (bytes(48 + (LIBC.isalnum(i) != 0) for i in range(256)),
            text(LIBC.tolower), text(LIBC.toupper))


def rand_pattern():
    kind = RNG.randrange(6)
    a, b = RNG.choice(PIECES), RNG.choice(PIECES)
    if kind == 0:
        return a + RNG.choice([b'', b'+', b'*' + b, b'?' + b])
    if kind == 1:
        return b'[' + RNG.choice([b'', b'^']) + a + b + RNG.choice(
            [b'', rb'\d', rb'\w', rb'\W', rb'\s']) + b']' + RNG.choice(
            [b'', b'+', b'{2}'])
    if kind == 2:
        lo, hi = sorted([a[0], b[0]])
        return b'[%c-%c]+' % (lo, hi)
    if kind == 3:
        return b'(' + a + b'|' + b + rb')\1'
    if kind == 4:
        return b'[^' + a + b']' + b
    return rb'\b' + a + rb'\w*'


def subject():
    parts = [bytes(range(1, 256)), bytes(range(255, 0, -1))]
    for _ in range(60):
        parts.append(b''.join(RNG.choice(PIECES)
                              for _ in range(RNG.randint(1, 5))))
    return b'\xe9\xc9 '.join(parts)


def main():
    text = subject()
    cases = []
    for p in FIXED + [rand_pattern() for _ in range(220)]:
        for flags in (re.L, re.L | re.I):
            try:
                re.compile(p, flags)
            except re.error:
                continue
            cases.append((p, flags))
    lines = ['{ made by src/re_locale_goldens.py; do not edit }', 'const',
             '  LOCALE_SUBJECT = %s;' % pas(text.hex()),
             '  LOCALE_TABLES: array[0..%d, 0..3] of string = ('
             % (len(NAMES) - 1)]
    results = []
    for i, name in enumerate(NAMES):
        locale.setlocale(locale.LC_ALL, name)
        alnum, lower, upper = tables()
        lines.append('    (%s, %s, %s, %s)%s' % (
            pas(name), pas(alnum.decode()), pas(lower.hex()),
            pas(upper.hex()), ',' if i < len(NAMES) - 1 else ');'))
        row = []
        for p, flags in cases:
            found = 0
            count = 0
            for m in re.compile(p, flags).finditer(text):
                count += 1
                for v in m.span() + m.span(min(m.re.groups, 1)):
                    found = (found * 31 + v + 2) % 1000003
            row.append('%d:%d' % (count, found))
        results.append(row)
    lines.append('  LOCALE_CASES: array[0..%d, 0..2] of string = ('
                 % (len(cases) - 1))
    for i, (p, flags) in enumerate(cases):
        lines.append('    (%s, %s, %s)%s' % (
            pas(p.hex()), pas('I' if flags & re.I else ''),
            pas(' '.join(row[i] for row in results)),
            ',' if i < len(cases) - 1 else ');'))
    OUT.write_text('\n'.join(lines) + '\n', encoding='ascii')
    print(len(cases), 'patterns')


if __name__ == '__main__':
    main()
