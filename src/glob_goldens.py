"""Generate CPython 3.12 glob goldens for units/fpc/Glob.

Builds a fixed directory tree in a temp dir, runs glob.glob() with
root_dir over generated patterns (recursive / include_hidden
combinations), absolute patterns without root_dir, plus
glob.escape() cases, and writes
units/fpc/Glob/glob_goldens.inc. Results are recorded sorted (CPython
yields scandir order), duplicates kept, joined with #10.

Run: python3.12 -I src/glob_goldens.py
"""
import glob
import os
import random
import shutil
import sys
import tempfile

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'Glob', 'glob_goldens.inc')

# Entries ending in '/' are directories; others are empty files.
TREE = [
    'a.txt', 'b.py', 'c.TXT', 'ab', 'abc.txt', '.hidden', '.hdir/',
    '.hdir/x.txt', '.hdir/.y', 'sub/', 'sub/c.txt', 'sub/d.py',
    'sub/.e.txt', 'sub/deep/', 'sub/deep/d.txt', 'sub/deep/f',
    'sub/deep/deeper/', 'sub/deep/deeper/z.txt', 'empty/', 'x[1].txt',
    'x1.txt', 'q?.dat', 'star*', 'dir.d/', 'dir.d/a.txt', 'dir.d/sub/',
    'dir.d/sub/a.txt', 'aa/', 'aa/aa/', 'aa/aa/aa.txt', 'aa/b.txt',
    '-dash', '!bang', 'sub2/', 'sub2/.hid/', 'sub2/.hid/in.txt',
    'sub2/vis.txt', 'café.txt', 'ünï/', 'ünï/ö.txt',
]

LITERALS = ['a.txt', 'b.py', 'sub', 'sub/', 'sub/c.txt', 'sub/deep',
            'sub/deep/', 'missing', 'missing/', 'sub/missing', '.hidden',
            '.hdir', '.hdir/x.txt', 'empty/', 'a.txt/', 'x[1].txt',
            'café.txt', 'ünï/ö.txt', 'sub//c.txt', 'sub/./c.txt',
            'sub/../a.txt', '.', './', '..', '']
COMPONENTS = ['*', '?', '**', '*.txt', '*.py', '*.TXT', '?.txt', 'a*',
              '[ab]*', '[!a]*', '[a-c]?', 'sub', 'sub*', 'deep', 'deep*',
              'd*', '.*', '.h*', '*.d', 'aa', 'a?', '*[1]*', 'x[[]1].txt',
              'q[?].dat', 'star[*]', '[*]*', '*e*', '[]]', '[!]', 'ü*',
              '*ö*', '.hid', 'vis.txt', 'deeper', 'z.txt', '*.*', '**.txt',
              'a**', '[', 'x[1', '[a-', '-*', '!*', 'f', 'empty', '']


def build(root):
    for e in TREE:
        p = os.path.join(root, e)
        if e.endswith('/'):
            os.makedirs(p, exist_ok=True)
        else:
            os.makedirs(os.path.dirname(p), exist_ok=True)
            open(p, 'w').close()


def gen_patterns(rng, n):
    pats = []
    for lit in LITERALS:
        pats.append(lit)
    for c in COMPONENTS:
        pats.append(c)
        pats.append(c + '/')
    while len(pats) < n:
        k = rng.choice([1, 2, 2, 3, 3, 4])
        comps = [rng.choice(COMPONENTS[:-1]) for _ in range(k)]
        p = '/'.join(comps)
        if rng.random() < 0.15:
            p += '/'
        if rng.random() < 0.05:
            p = p.replace('/', '//', 1)
        pats.append(p)
    return pats


def lit(s):
    """Pascal string expression (200-char chunks, #nnn for non-ASCII)."""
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
    root = tempfile.mkdtemp(prefix='globgold')
    try:
        build(root)
        fd = os.open(root, os.O_RDONLY)
        for pat in gen_patterns(rng, 1500):
            for rec in (False, True):
                for hid in (False, True):
                    res = sorted(glob.glob(pat, root_dir=root,
                                           recursive=rec,
                                           include_hidden=hid))
                    # the test runs these with dir_fd, too
                    assert res == sorted(glob.glob(
                        pat, dir_fd=fd, recursive=rec, include_hidden=hid))
                    flags = ('R' if rec else 'r') + ('H' if hid else 'h')
                    cases.append((flags + '\t' + pat, '\n'.join(res)))
        # Absolute patterns, no root_dir: '@' stands for the tree root.
        for pat in gen_patterns(rng, 1500)[::5]:
            for rec in (False, True):
                res = sorted(glob.glob(os.path.join(root, pat),
                                       recursive=rec))
                res = ['@' + r[len(root):] for r in res]
                assert all(r.startswith('@/') or r == '@' for r in res)
                flags = 'A' + ('R' if rec else 'r')
                cases.append((flags + '\t' + pat, '\n'.join(res)))
    finally:
        os.close(fd)
        shutil.rmtree(root)
    esc = ['', 'abc', '*', '?', '[', ']', '[*?]', 'a*b?c[d]e', '/x/*.txt',
           '**/[!a]?', 'café*', 'a\\*', '[[[', 'x]]*']
    for _ in range(200):
        esc.append(''.join(rng.choice('ab*?[]/\\.- é') for _ in
                           range(rng.randint(0, 12))))
    for e in esc:
        cases.append(('E\t' + e, glob.escape(e)))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/glob_goldens.py from CPython %s glob.\n'
                '  Do not edit. Case: flags #9 pattern; flags R/r recursive,\n'
                '  H/h include_hidden, E = escape(), A = absolute pattern\n'
                '  "<root>/pattern" with no root_dir (@ = root). Expected:\n'
                '  sorted results joined with #10. }\n\n'
                % sys.version.split()[0])
        f.write('const\n  GlobTreeCount = %d;\n' % len(TREE))
        f.write('  GlobTree: array[0..%d] of string = (\n' % (len(TREE) - 1))
        f.write(',\n'.join('    ' + lit(e) for e in TREE) + ');\n\n')
        f.write('  GlobCaseCount = %d;\n' % len(cases))
        f.write('  GlobCases: array[0..%d] of string = (\n' % (len(cases) - 1))
        f.write(',\n'.join('    ' + lit(c) for c, _ in cases) + ');\n\n')
        f.write('  GlobExpected: array[0..%d] of string = (\n'
                % (len(cases) - 1))
        f.write(',\n'.join('    ' + lit(x) for _, x in cases)
                + ');\n')
    print(len(cases), 'cases')


if __name__ == '__main__':
    main()
