"""Bring the character tables of units/fpc/Re/ReTables.pas up to date.

Replaces the arrays of digits, letters, white space, and small and capital
letters by those of the Python that runs this script, which must be CPython
3.12 (Unicode 15.0). The mappings are the ones that Modules/_sre uses: the
first character of c.lower() and of c.upper(). The names and the extra pairs
of _casefix.py stay as they are.

Run: python3.12 -I src/re_tables.py
"""
import _sre
import os
import re
import sys
import unicodedata

PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                    'units', 'fpc', 'Re', 'ReTables.pas')
ALL = [chr(c) for c in range(sys.maxunicode + 1)]


def ranges(pattern):
    """first and last of each run of the characters that pattern matches"""
    res = []
    match = re.compile(pattern).fullmatch
    for c, ch in enumerate(ALL):
        if match(ch):
            if res and res[-1] == c - 1:
                res[-1] = c
            else:
                res += [c, c]
    return res


def mapping(change):
    res = []
    for c, ch in enumerate(ALL):
        new = ord(change(ch)[0])
        if new != c:
            res += [c, new]
    return res


def replace(text, name, values):
    lines, line = [], '   '
    for i, v in enumerate(values):
        item = ' %d%s' % (v, ',' if i < len(values) - 1 else '')
        if len(line) + len(item) > 78:
            lines.append(line)
            line = '   '
        line += item
    lines.append(line)
    new = '  %s: array[0..%d] of Integer = (\n%s\n  );' % (
        name, len(values) - 1, '\n'.join(lines))
    text, n = re.subn(r'  %s: array\[[^=]*= \([^)]*\);' % name, new, text)
    assert n == 1, name
    return text


def main():
    assert unicodedata.unidata_version == '15.0.0'
    lower, upper = mapping(str.lower), mapping(str.upper)
    # they are the mappings of _sre
    small, big = dict(zip(*[iter(lower)] * 2)), dict(zip(*[iter(upper)] * 2))
    for c in range(sys.maxunicode + 1):
        assert _sre.unicode_tolower(c) == small.get(c, c)
        assert _sre.unicode_iscased(c) == (c in small or c in big)
    with open(PATH, encoding='utf-8') as f:
        old = text = f.read()
    for name, values in (('RE_DIGIT_RANGES', ranges(r'\d')),
                         ('RE_WORD_RANGES', ranges(r'\w')),
                         ('RE_SPACE_RANGES', ranges(r'\s')),
                         ('RE_LOWER_MAP', lower), ('RE_UPPER_MAP', upper)):
        numbers = re.search(name + r': array\[[^=]*= \(([^)]*)\)', text)
        before = [int(x) for x in numbers.group(1).split(',')]
        print(name, len(before), len(values),
              'same' if before == values else 'changed')
        if before != values:
            text = replace(text, name, values)
    # and the small letters with all that become them, by the small letter
    back = [x for low, c in sorted(zip(lower[1::2], lower[::2]))
            for x in (low, c)]
    if 'RE_LOWER_BACK' not in text:
        text = text.replace('  RE_CASEFIX_KEYS', '''  { (small letter, a character that it stands for), sorted }
  RE_LOWER_BACK: array[0..0] of Integer = (0);

  RE_CASEFIX_KEYS''', 1)
    text = replace(text, 'RE_LOWER_BACK', back)
    if text != old:
        with open(PATH, 'w', encoding='utf-8', newline='\n') as f:
            f.write(text)


if __name__ == '__main__':
    main()
