"""Generate CPython 3.12 filecmp goldens for units/fpc/FileCmp.

Each case builds a random left/right directory pair (files with contents
from a fixed table and whole-second mtimes, nested dirs, file-vs-dir clashes,
default-ignored names), then records dircmp(...).report_full_closure()
output (with random ignore/hide lists) and cmp(shallow=True/False) for
every name present on both sides. Paths are written relative to the
case root ('@' in the expected text). Writes
units/fpc/FileCmp/filecmp_goldens.inc.

Run: python3.12 -I src/filecmp_goldens.py
"""
import contextlib
import filecmp
import io
import os
import random
import shutil
import sys
import tempfile

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'FileCmp', 'filecmp_goldens.inc')

NAMES = ['a', 'b', 'c.txt', 'd', 'sub', 'x', 'RCS', 'tags', '.hid', 'Z']
CONTENTS = ['', 'x', 'y', 'xx', 'hello', 'hellp', 'hello\n' * 3000,
            'hello\n' * 2999 + 'hellp\n']
MTIMES = [1000000000, 1000000001, 1700000000]
IGNORES = [None, [], ['a'], ['sub', 'x'], ['RCS']]
HIDES = [None, [], ['b'], ['.hid', 'd']]


def rand_tree(rng, depth):
    """Return {name: content-tuple or dict}."""
    t = {}
    for n in rng.sample(NAMES, rng.randint(0, 6)):
        if depth < 2 and rng.random() < 0.3:
            t[n] = rand_tree(rng, depth + 1)
        else:
            t[n] = (rng.randrange(len(CONTENTS)), rng.choice(MTIMES))
    return t


def mutate(rng, t, depth):
    out = {}
    for n, v in t.items():
        r = rng.random()
        if r < 0.15:
            continue
        if isinstance(v, dict):
            if r < 0.22:
                out[n] = (rng.randrange(len(CONTENTS)), rng.choice(MTIMES))
            else:
                out[n] = mutate(rng, v, depth + 1)
        else:
            if r < 0.22 and depth < 2:
                out[n] = rand_tree(rng, depth + 1)
            elif r < 0.45:
                out[n] = (rng.randrange(len(CONTENTS)), v[1])
            elif r < 0.55:
                out[n] = (v[0], rng.choice(MTIMES))
            else:
                out[n] = v
    for n in rng.sample(NAMES, rng.randint(0, 2)):
        if n not in out:
            out[n] = (rng.randrange(len(CONTENTS)), rng.choice(MTIMES))
    return out


def flatten(t, prefix, acc):
    for n in sorted(t):
        v = t[n]
        p = prefix + n
        if isinstance(v, dict):
            acc.append(p + '/')
            flatten(v, p + '/', acc)
        else:
            acc.append('%s\t%d\t%d' % (p, v[1], v[0]))
    return acc


def build(root, entries):
    dirs = []
    for e in entries:
        if e.endswith('/'):
            os.makedirs(os.path.join(root, e), exist_ok=True)
            dirs.append(e)
        else:
            p, mt, c = e.split('\t', 2)
            fp = os.path.join(root, p)
            os.makedirs(os.path.dirname(fp), exist_ok=True)
            with open(fp, 'w', newline='') as f:
                f.write(CONTENTS[int(c)])
            os.utime(fp, (int(mt), int(mt)))


def lit(s):
    b = s.encode('utf-8')
    if not b:
        return "''"
    parts = []
    for i in range(0, len(b), 200):
        chunk = b[i:i + 200]
        out, inq = [], False
        for ch in chunk:
            if 32 <= ch < 127:
                if not inq:
                    out.append("'")
                    inq = True
                out.append("''" if ch == 39 else chr(ch))
            else:
                if inq:
                    out.append("'")
                    inq = False
                out.append('#%d' % ch)
        if inq:
            out.append("'")
        parts.append(''.join(out))
    return ' +\n    '.join(parts)


def main():
    rng = random.Random(20261219)
    cases = []
    for _ in range(600):
        lt = rand_tree(rng, 0)
        rt = mutate(rng, lt, 0)
        ign = rng.choice(IGNORES)
        hide = rng.choice(HIDES)
        spec = (['L' + e for e in flatten(lt, '', [])] +
                ['R' + e for e in flatten(rt, '', [])])
        root = tempfile.mkdtemp(prefix='fcgold')
        try:
            os.mkdir(os.path.join(root, 'l'))
            os.mkdir(os.path.join(root, 'r'))
            build(os.path.join(root, 'l'), [e[1:] for e in spec if e[0] == 'L'])
            build(os.path.join(root, 'r'), [e[1:] for e in spec if e[0] == 'R'])
            filecmp.clear_cache()
            d = filecmp.dircmp(os.path.join(root, 'l'),
                               os.path.join(root, 'r'), ign, hide)
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                d.report_full_closure()
            out = [buf.getvalue().replace(root, '@')]
            for n in sorted(set(lt) & set(rt)):
                a = os.path.join(root, 'l', n)
                b = os.path.join(root, 'r', n)
                if os.path.isfile(a) and os.path.isfile(b):
                    out.append('cmp %s %d %d' % (
                        n, filecmp.cmp(a, b), filecmp.cmp(a, b, False)))
        finally:
            shutil.rmtree(root)
        opts = '|'.join(['-' if ign is None else ','.join(ign),
                         '-' if hide is None else ','.join(hide)])
        cases.append((opts, '\n'.join(spec), '\n'.join(out)))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/filecmp_goldens.py from CPython %s '
                'filecmp. Do not edit.\n  Opts: ignore|hide (- = None, '
                'else comma list). Spec lines: L/R + path/ (dir) or\n'
                '  L/R + path #9 mtime #9 FcContents index. }\n\n'
                % sys.version.split()[0])
        n = len(cases)
        f.write('const\n  FcContentCount = %d;\n' % len(CONTENTS))
        f.write('  FcContents: array[0..%d] of string = (\n'
                % (len(CONTENTS) - 1))
        f.write(',\n'.join('    ' + lit(c) for c in CONTENTS) + ');\n')
        f.write('  FcGoldenCount = %d;\n' % n)
        for name, idx in (('FcGoldenOpts', 0), ('FcGoldenSpecs', 1),
                          ('FcGoldenExpected', 2)):
            f.write('  %s: array[0..%d] of string = (\n' % (name, n - 1))
            f.write(',\n'.join('    ' + lit(c[idx]) for c in cases) + ');\n')
    print(n, 'cases')


if __name__ == '__main__':
    main()
