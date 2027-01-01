"""Write units/fpc/Pickle/pickle_names.inc: the names that Python 2 and 3
have for the same module, class or function, from Lib/_compat_pickle.py.

Run: python3.12 -I src/pickle_names.py
"""
import _compat_pickle as c
import os
import sys

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'Pickle', 'pickle_names.inc')


def table(name, rows, width):
    out = ['  %s: array[0..%d, 0..%d] of string = (' % (
        name, len(rows) - 1, width - 1)]
    for i, r in enumerate(rows):
        out.append('    (%s)%s' % (', '.join("'%s'" % x for x in r),
                                   ',' if i < len(rows) - 1 else ');'))
    return out


def main():
    lines = ['{ Written by src/pickle_names.py from Lib/_compat_pickle.py of '
             'CPython %s.' % sys.version.split()[0],
             '  Do not edit. }', '', 'const']
    lines += table('ModulesTo3', sorted(c.IMPORT_MAPPING.items()), 2)
    lines += table('NamesTo3', sorted(
        k + v for k, v in c.NAME_MAPPING.items()), 4)
    lines += table('ModulesTo2', sorted(c.REVERSE_IMPORT_MAPPING.items()), 2)
    lines += table('NamesTo2', sorted(
        k + v for k, v in c.REVERSE_NAME_MAPPING.items()), 4)
    with open(OUT, 'w', newline='\n') as f:
        f.write('\n'.join(lines) + '\n')


main()
