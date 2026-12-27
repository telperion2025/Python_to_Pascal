#!/usr/bin/env python3.12
"""Record argparse.FileType of CPython 3.12 for units/fpc/ArgParse.

Writes units/fpc/ArgParse/argparse_files_goldens.inc: JSON lines
[open arguments, argument keywords, command line, expected]. The expected
value has the error, or the repr() of the value and what each file reads.
The test makes the same files in a directory of its own.

Run: python3.12 src/argparse_files_goldens.py
"""

import argparse
import io
import json
import os
import sys
import tempfile

from pascal_literals import pas

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'units',
                   'fpc', 'ArgParse', 'argparse_files_goldens.inc')
FILES = {'in.txt': b'one\ntwo\n', "it's": b'caf\xc3\xa9\n', 'bad': b'\xff\n'}


def record(opening, keywords, argv):
    mode = opening.get('mode', 'r')
    parser = argparse.ArgumentParser(prog='P', exit_on_error=False)
    parser.add_argument('-f', type=argparse.FileType(**opening), **keywords)
    try:
        value = parser.parse_args(argv).f
    except Exception as e:
        return ['error', type(e).__name__, str(e)]
    files = value if isinstance(value, list) else [value]
    shown = [repr(x) if isinstance(x, io.IOBase) else x for x in files]
    read = []
    for f in files:
        if isinstance(f, io.IOBase) and '<std' not in str(f.name):
            if 'r' in mode:
                try:
                    data = f.read()
                except ValueError as e:
                    data = type(e).__name__
                read.append(data if isinstance(data, str)
                            else data.decode('latin-1'))
            f.close()
    return ['ok', shown, read]


def main():
    if sys.version_info[:2] != (3, 12):
        sys.exit('needs CPython 3.12')
    if 'PYTHONUNBUFFERED' in os.environ:
        # the standard output would be a FileIO
        env = {k: v for k, v in os.environ.items() if k != 'PYTHONUNBUFFERED'}
        os.execve(sys.executable, [sys.executable, __file__], env)
    openings = [{}, {'mode': 'rb'}, {'mode': 'w'}, {'mode': 'wb'},
                {'mode': 'a'}, {'mode': 'x'}, {'mode': 'q'}, {'mode': ''},
                {'mode': 'r+'}, {'mode': 'r', 'bufsize': 0},
                {'mode': 'rb', 'bufsize': 0}, {'mode': 'rb', 'bufsize': 16},
                {'encoding': 'latin-1'}, {'encoding': 'utf-8',
                                          'errors': 'replace'},
                {'mode': 'rb', 'encoding': 'utf-8'}, {'mode': "r'"}]
    lines = [['-f', 'in.txt'], ['-f', "it's"], ['-f', 'bad'], ['-f', 'nope'],
             ['-f', '-'], ['-f', 'd/none'], []]
    lists = [['-f', 'in.txt', "it's", 'in.txt'], ['-f'],
             ['-f', 'in.txt', 'nope']]
    cases = []
    os.chdir(tempfile.mkdtemp())
    for opening in openings:
        jobs = [({}, argv) for argv in lines]
        jobs += [({'nargs': '*'}, argv) for argv in lists]
        jobs += [({'default': 'in.txt'}, []), ({'default': 'nope'}, []),
                 ({'default': 'nope'}, ['-f', 'in.txt']),
                 ({'choices': ['a']}, ['-f', 'in.txt']),
                 ({'action': 'append'}, ['-f', 'in.txt', '-f', 'bad'])]
        for keywords, argv in jobs:
            for name, data in FILES.items():
                with open(name, 'wb') as f:
                    f.write(data)
            if os.path.exists('nope'):
                os.unlink('nope')
            # the locale's spelling of utf-8 does not matter
            result = json.loads(json.dumps(
                record(opening, keywords, argv)).replace('UTF-8', 'utf-8'))
            cases.append([opening, keywords, argv, result])
    reprs = [[list(args), repr(argparse.FileType(*args))] for args in
             [(), ('w',), ('rb', 3), ('r', -1, 'utf-8'), ('w', 0, None, 'x'),
              ("a'", -1, 'q"', 'y')]]
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Written by src/argparse_files_goldens.py with CPython %s; '
                'do not edit. }\n\nconst\n' % sys.version.split()[0])
        for name, data in ('cFileTypeCases', cases), ('cFileTypeReprs', reprs):
            f.write('  %s: array[0..%d] of string = (\n'
                    % (name, len(data) - 1))
            f.write(',\n'.join('    ' + pas(json.dumps(x))
                               for x in data) + ');\n')
    print(len(cases), 'cases')


if __name__ == '__main__':
    main()
