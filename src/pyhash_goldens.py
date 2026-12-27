#!/usr/bin/env python3.12
"""Record CPython 3.12's hash() of ints, bytes, strings and tuples.

Writes units/fpc/PyHash/pyhash_goldens.inc: lines "kind|seed|value|hash".
Each seed runs in a Python of its own, as PYTHONHASHSEED is read at the
start only.

Run: python3.12 src/pyhash_goldens.py
"""

import os
import random
import subprocess
import sys

from pascal_literals import pas

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'PyHash', 'pyhash_goldens.inc')
SEEDS = (0, 1, 42, 4294967295)
LETTERS = 'aZ 09\x00\x7f\xe9\xff\u0100\u4e2d\uffff\U0001f600\U0010ffff'


def ints(rng):
    yield from (0, 1, -1, -2, 2, 2 ** 61 - 1, 2 ** 61 - 2, 2 ** 61,
                -2 ** 61, 1 - 2 ** 61, 2 - 2 ** 61, 2 ** 63 - 1, -2 ** 63,
                2 ** 63, 2 ** 64, -2 ** 122, 10 ** 40, -10 ** 40)
    for _ in range(60):
        yield rng.randint(-1, 1) * rng.getrandbits(rng.randint(1, 200))


def child(seed):
    rng = random.Random(seed)
    if seed == 0:
        for n in ints(rng):
            print('int', seed, n, hash(n), sep='|')
        for size in range(40):
            t = tuple(rng.choice([0, 1, -1, 7, -10 ** 9, 2 ** 60])
                      for _ in range(size % 10))
            print('tuple', seed, ','.join(map(str, t)), hash(t), sep='|')
    for size in range(40):
        data = rng.randbytes(size)
        print('bytes', seed, data.hex(), hash(data), sep='|')
    for size in range(60):
        n = size % 20
        # so that all three widths are there
        text = ''.join(rng.choices(LETTERS[:(8, 11, 13)[size % 3]], k=n))
        print('str', seed, text.encode('utf-8').hex(), hash(text), sep='|')


def main():
    if sys.version_info[:2] != (3, 12):
        sys.exit('needs CPython 3.12')
    if len(sys.argv) > 1:
        child(int(sys.argv[1]))
        return
    lines = []
    for seed in SEEDS:
        lines += subprocess.run(
            [sys.executable, '-B', __file__, str(seed)], check=True,
            capture_output=True, text=True,
            env=dict(os.environ, PYTHONHASHSEED=str(seed))
        ).stdout.splitlines()
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Written by src/pyhash_goldens.py with CPython %s; do '
                'not edit. }\n\nconst\n' % sys.version.split()[0])
        f.write('  cHashCases: array[0..%d] of string = (\n'
                % (len(lines) - 1))
        f.write(',\n'.join('    ' + pas(line) for line in lines) + ');\n')
    print(len(lines), 'cases')


if __name__ == '__main__':
    main()
