#!/usr/bin/env python3.12
"""Record what CPython 3.12's format() and string.Formatter do.

Writes units/fpc/StringX/string_format_goldens.inc: JSON lines
[value, spec, result] for format(value, spec), and
[format string, args, keywords, result] for Formatter().format. An error is
recorded as "!TypeName: message".

Run: python3.12 src/string_format_goldens.py
"""

import json
import os
import random
import string
import sys

from pascal_literals import pas

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'StringX', 'string_format_goldens.inc')
VALUES = [0, 1, -1, 7, -65, 255, 1234567, -987654321, 10 ** 25, -2 ** 80,
          0.0, -0.0, 1.5, -2.5, 0.1, -0.001, 1234567.891, -1e22, 1.7e-9, 1e300,
          -4e-4, 0.99999, float('inf'), float('-inf'), True, False, '', 'a',
          'hello', '\u00e9\u4e2d', "it's", None, [1], {'a': 1}]
STRINGS = ['{}', '{0}{1}', '{a}', '{a.real}', '{a.x}', '{b[0]}', '{b[9]}',
           '{b[k]}', '{c[k]}', '{c[0]}', '{a[0]}', '{b[0', '{b[0}', '{b[]}',
           '{b[0]x}', '{b[0].}', '{a.}', '{a!r}', '{a!x}', '{a!}', '{a!r',
           '{a!rx}', '{a:', '{a:{0}}', '{a:{0:{1}}}', '{a:>{0}}', '{{}}',
           '{', '}', '{a}}', '{{a}', '{a{b}}', 'x{0}y{a}z', '{}{0}', '{0}{}',
           '{b[!]}', '{b[:]}', '{c[!}]}', '{c[}]:>9}', '{e!a:>12}', '{e!s}',
           '{9}', '{nope}', '{d}', '{d.numerator}', '{d.imag}', '{:{}}',
           '{:{}{}}', '{b[-1]}', '{b[00]}', '{a:}}', '{c[k][0]}', '{b[[]}']


def specs(rng):
    def pick(items, chance):
        return rng.choice(items) if rng.random() < chance else ''
    while True:
        spec = pick(['<', '>', '^', '=', '*<', '0>', '\u4e2d^', '_=', '{<',
                     'z>', '=='], .4)
        spec += pick(['+', '-', ' '], .3) + pick(['z'], .12)
        spec += pick(['#'], .2) + pick(['0'], .25)
        spec += pick(['1', '5', '12', '20'], .5)
        spec += pick([',', '_', ',_', '_,', ',,', '__'], .25)
        spec += pick(['.0', '.1', '.3', '.17', '.', '.25'], .3)
        spec += pick(list('bcdeEfFgGnosxX%'), .8) or pick(
            ['r', 'dd', '\u00e9', '\t', "'", '{', 'q9'], .2)
        yield spec


def attempt(f):
    try:
        return f()
    except Exception as e:
        return '!%s: %s' % (type(e).__name__, e)


def main():
    if sys.version_info[:2] != (3, 12):
        sys.exit('needs CPython 3.12')
    rng = random.Random(3101)
    source = specs(rng)
    cases, texts = [], []
    for value in VALUES:
        for _ in range(130):
            spec = next(source)
            cases.append([value, spec,
                          attempt(lambda: format(value, spec))])
    for value in (5, 1.5, 'x'):
        for spec in ('99999999999999999999', '.99999999999999999999',
                     '9999999999999999999d', '.0', '05', '=05', 'z.1',
                     '.2147483648'):
            cases.append([value, spec,
                          attempt(lambda: format(value, spec))])
    args = [5, 'x']
    names = {'a': 42, 'b': [1, 'two'], 'c': {'k': 'v', '0': 'zero', '!}': 'e',
                                             '}': 'brace'},
             'd': 2 ** 70, 'e': 'caf\u00e9'}
    for text in STRINGS:
        texts.append([text, attempt(
            lambda: string.Formatter().format(text, *args, **names))])
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Written by src/string_format_goldens.py with CPython %s; '
                'do not edit. }\n\nconst\n' % sys.version.split()[0])
        f.write('  cFormatNames = %s;\n' % pas(json.dumps(names)))
        for name, lines in ('cFormatCases', cases), ('cFormatTexts', texts):
            f.write('  %s: array[0..%d] of string = (\n'
                    % (name, len(lines) - 1))
            f.write(',\n'.join('    ' + pas(json.dumps(x))
                               for x in lines) + ');\n')
    print(len(cases), 'values', len(texts), 'texts')


if __name__ == '__main__':
    main()
