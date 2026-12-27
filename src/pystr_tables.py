"""Writes units/fpc/PyStr/pystr_tables.inc: what the methods of str know
about each character, read out of a running CPython 3.12.

    python3.12 src/pystr_tables.py

The kinds of the characters are runs: the first character shifted left by
KIND_BITS, plus the number of its set of flags. The case mappings are runs
of first, last, step and distance; the few characters that become more
than one have a list of their own."""

import os
import sys

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
                   'units', 'fpc', 'PyStr', 'pystr_tables.inc')
COUNT = 0x110000
KIND_BITS = 5
SMALL_SIGMA = '\u03c3'
FINAL_SIGMA = '\u03c2'

FLAGS = [
    lambda c: c.isalpha(),
    lambda c: c.isdecimal(),
    lambda c: c.isdigit(),
    lambda c: c.isnumeric(),
    lambda c: c.islower(),
    lambda c: c.isupper(),
    # title case only
    lambda c: c.istitle() and not c.isupper(),
    # cased: title() writes a letter after it small
    lambda c: (c + 'a').title()[-1] == 'a',
    # ignored in the search for the end of a word, for the final sigma
    lambda c: ends_word('A' + c) and not ends_word(c),
    lambda c: c.isprintable(),
    lambda c: c.isspace(),
]


def ends_word(before):
    """is a sigma after this text the last letter of a word?"""
    return (before + '\u03a3').lower()[-1] == FINAL_SIGMA


def flags_of(cp):
    return sum(1 << i for i, f in enumerate(FLAGS) if f(chr(cp)))


def lines_of(items):
    line = '   '
    for i, item in enumerate(items):
        text = ' ' + item + (',' if i < len(items) - 1 else ');')
        if len(line) + len(text) > 78:
            yield line
            line = '   '
        line += text
    yield line


def array(name, items):
    yield '  %s: array[0..%d] of LongInt = (' % (name, len(items) - 1)
    yield from lines_of([str(i) for i in items])


def mapping(method):
    """the runs and the long mappings of a method"""
    runs, long = [], []
    for cp in range(COUNT):
        new = getattr(chr(cp), method)()
        if new == chr(cp):
            continue
        if len(new) > 1:
            assert len(new) <= 3
            long += [cp] + ([ord(c) for c in new] + [0, 0])[:3]
            continue
        diff = ord(new) - cp
        if runs and runs[-1][3] == diff:
            run = runs[-1]
            gap = cp - run[1]
            if run[0] == run[1] and gap <= 2:
                run[2] = gap
                run[1] = cp
                continue
            if run[0] != run[1] and gap == run[2]:
                run[1] = cp
                continue
        runs.append([cp, cp, 1, diff])
    return [x for run in runs for x in run], long


def main():
    assert sys.version_info[:2] == (3, 12)
    kinds, starts, last = [], [], None
    for cp in range(COUNT):
        flags = flags_of(cp)
        if flags != last:
            if flags not in kinds:
                kinds.append(flags)
            starts.append(cp << KIND_BITS | kinds.index(flags))
            last = flags
    assert len(kinds) <= 1 << KIND_BITS
    out = ['{ Written by src/pystr_tables.py from CPython %s; do not edit. }'
           % sys.version.split()[0], '', 'const',
           '  KIND_BITS = %d;' % KIND_BITS]
    out += array('KIND_FLAGS', kinds)
    out += array('KIND_STARTS', starts)
    for method in 'lower', 'upper', 'title', 'casefold':
        runs, long = mapping(method)
        out += array(method.upper() + '_RUNS', runs)
        out += array(method.upper() + '_LONG', long)
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('\n'.join(out) + '\n')
    print(len(starts), 'runs of', len(kinds), 'kinds')


if __name__ == '__main__':
    main()
