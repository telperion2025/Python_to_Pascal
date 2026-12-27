"""Writes units/fpc/StringX/string_template_goldens.inc: subclasses of
string.Template with attributes of their own, and string.capwords, in real
CPython 3.12.

    python3.12 src/string_template_goldens.py

A case is number of the class, method, template and result, with #1
between them. The class is a line of CLASSES: delimiter, idpattern,
braceidpattern, flags and pattern ('' is None, and for the pattern "not
set"). The mapping is always NAMES."""

import os
import random
import re
import string

from pascal_literals import pas

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                   'units', 'fpc', 'StringX', 'string_template_goldens.inc')
CASES = 1500
WORDS = 300
DEFAULT = r'(?a:[_a-z][_a-z0-9]*)'
I = int(re.IGNORECASE)
CLASSES = [
    ('$', DEFAULT, '', I, ''),
    ('%', DEFAULT, '', I, ''),
    ('&&', DEFAULT, '', I, ''),
    ('$', '[a-z]+', '', I, ''),
    ('$', '[a-z]+', '', 0, ''),
    ('$', r'[_a-z][._a-z0-9]*', '', I, ''),
    ('$', DEFAULT, r'(?a:[_a-z][._a-z0-9 -]*)', I, ''),
    ('$', r'\d+', r'\w+', 0, ''),
    ('$', '[a-z]*', '', I, ''),
    ('# ', DEFAULT, '', I, ''),
    ('.*', DEFAULT, '', I, ''),
    ('\u20ac', r'\w+', '', I, ''),
    ('', '[A-Z]', '', 0, ''),
    ('@', DEFAULT, '', I, r"""
        (?P<escaped>@{2})             |
        @(?P<named>[_a-z][._a-z0-9]*) |
        @{(?P<braced>[_a-z][._a-z0-9]*)} |
        (?P<invalid>@)"""),
    ('$', DEFAULT, '', I,
     r'(?P<escaped>\$\$)|<(?P<named>\w+)>|<<(?P<braced>\w+)>>'
     r'|(?P<invalid><)|(\$x)'),
]
NAMES = {'who': 'tim', 'what': 'ham', 'a': 'A1', 'WHO': 'big', '1': 'one',
         '12': 'dozen', 'a.b': 'dots', 'a-b c': 'odd', '': 'empty',
         '\xe4\xf6': 'umlaut', 'x_1': '$who', 'A': 'capital', 'i': 'eye'}
PIECES = list(NAMES) + ['nobody', ' ', '\n', '\r\n', '{', '}', '.', '-', '<',
                        '>', '>>', '<<', '\u0131', '\u4e00', '$x', '\x85',
                        '\u2028']

rnd = random.Random(20261228)


def make_class(delimiter, idpattern, braceidpattern, flags, pattern):
    attributes = {'delimiter': delimiter, 'idpattern': idpattern,
                  'braceidpattern': braceidpattern or None, 'flags': flags}
    if pattern:
        attributes['pattern'] = pattern
    return type('T', (string.Template,), attributes)


def text_for(delimiter):
    out = ''
    for _ in range(rnd.randrange(1, 6)):
        r = rnd.random()
        name = rnd.choice(list(NAMES) + ['nobody'])
        if r < .3:
            out += delimiter + name
        elif r < .5:
            out += delimiter + '{' + name + '}'
        elif r < .6:
            out += delimiter * rnd.randrange(1, 4)
        elif r < .68:
            out += '<' + name + '>'
        else:
            out += rnd.choice(PIECES)
    return out


def run(cls, method, text):
    t = cls(text)
    try:
        if method == 'is_valid':
            return str(t.is_valid())
        if method == 'get_identifiers':
            return '\2'.join(['ids'] + t.get_identifiers())
        return getattr(t, method)(NAMES)
    except KeyError as e:
        return '!KeyError ' + e.args[0]
    except ValueError as e:
        return '!ValueError ' + e.args[0]


def main():
    classes = [make_class(*c) for c in CLASSES]
    out = ['{ Written by src/string_template_goldens.py from CPython 3.12; '
           'do not edit. }', '', 'const']

    def array(name, items):
        out.append('  %s: array[0..%d] of string = (' % (name,
                                                         len(items) - 1))
        out.append(',\n'.join('    ' + pas(i) for i in items) + ');')

    array('CLASSES', ['\1'.join(map(str, c)) for c in CLASSES])
    array('NAMES', ['\1'.join(item) for item in NAMES.items()])
    cases = []
    for _ in range(CASES):
        n = rnd.randrange(len(CLASSES))
        method = rnd.choice(['substitute', 'safe_substitute', 'substitute',
                             'is_valid', 'get_identifiers'])
        text = text_for(CLASSES[n][0])
        cases.append('\1'.join([str(n), method, text,
                                run(classes[n], method, text)]))
    array('CASES', cases)
    words = []
    for _ in range(WORDS):
        text = ''.join(rnd.choice('abAB\xe4\xc4\xdf \t\u2009\xa0\u01c6\u0130'
                                  '\u03a3\u03c3x-\ufb01')
                       for _ in range(rnd.randrange(12)))
        sep = rnd.choice([None, None, ' ', '-', 'x', '\u2009'])
        words.append('\1'.join([text, sep or '', string.capwords(text, sep)]))
    array('WORDS', words)
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('\n'.join(out) + '\n')


if __name__ == '__main__':
    main()
