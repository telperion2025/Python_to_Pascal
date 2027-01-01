"""Writes units/fpc/PyCompile/py_compile_goldens.inc and
units/fpc/ZipFileX/pyzipfile_goldens.inc: py_compile and zipfile.PyZipFile
of real CPython 3.12.

    python3.12 src/py_compile_goldens.py

Paths are below a temporary directory, which is the current one. Of a
.pyc file there are the header and the MD5 of the code object."""

import contextlib
import hashlib
import io
import os
import py_compile
import random
import shutil
import sys
import tempfile
import zipfile

from pascal_literals import pas

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SOURCES = {
    'good': '"Doc."\ndef f(x=1):\n  "Inner."\n  assert x\n  return x + 1\n',
    'latin': '# coding: latin-1\nx = "\xe9"\n',
    'bytes': 'x = "\xe9"\n',
    'coding': '# coding: nothing\n',
    'syntax': 'x = (\n',
    'indent': 'if x:\ny = 1\n',
    'null': 'a = 1\0\n',
}
MTIME = 1700000000

rnd = random.Random(19121227)


def write(path, text, mtime=MTIME):
    os.makedirs(os.path.dirname(path) or '.', exist_ok=True)
    with open(path, 'w', newline='',
              encoding='latin-1') as f:
        f.write(text)
    os.utime(path, (mtime, mtime))


@contextlib.contextmanager
def scratch():
    home = os.getcwd()
    temp = os.path.realpath(tempfile.mkdtemp())
    os.chdir(temp)
    try:
        yield
    finally:
        os.chdir(home)
        shutil.rmtree(temp)


def compile_case(kind, cfile, dfile, doraise, optimize, mode, quiet, epoch):
    with scratch():
        write('m.py', SOURCES[kind])
        if cfile == 'link':
            os.symlink('m.py', 'link')
        if cfile == 'dir':
            os.mkdir('dir')
        os.environ.pop('SOURCE_DATE_EPOCH', None)
        if epoch:
            os.environ['SOURCE_DATE_EPOCH'] = '1'
        err, got, error, header = io.StringIO(), '', '', ''
        with contextlib.redirect_stderr(err):
            try:
                got = py_compile.compile(
                    'm.py', cfile or None, dfile or None, doraise, optimize,
                    None if mode == 0 else
                    py_compile.PycInvalidationMode(mode), quiet)
            except Exception as e:
                error = '%s: %s' % (type(e).__name__, e)
        if got:
            with open(got, 'rb') as f:
                header = f.read(16).hex()
                header += ' ' + hashlib.md5(f.read()).hexdigest()
            header += ' %o' % (os.stat(got).st_mode & 0o777)
        return [str(got), err.getvalue(), error, header]


def compile_cases():
    cases = []
    for _ in range(250):
        case = (rnd.choice(['good', 'good', 'good', 'latin', *SOURCES]),
                rnd.choice(['', '', 'x.pyc', 'a/b/x.pyc', 'link', 'dir']),
                rnd.choice(['', '', 'shown.py']), rnd.random() < .5,
                rnd.randrange(-1, 3), rnd.randrange(4), rnd.randrange(3),
                rnd.random() < .3)
        if case not in cases:
            cases.append(case)
    out = []
    for case in cases:
        out.append([str(int(x)) if isinstance(x, bool) else str(x)
                    for x in case] + compile_case(*case))
    return out


# ---- PyZipFile ----

def make_tree():
    """Names of files; what follows a colon is put there beside the source:
    l for a .pyc file, 0 to 2 for one in __pycache__; an x means older than
    the source"""
    files = {}
    dirs = ['pkg', 'pkg/sub', 'pkg/plain', 'dir', 'dir/pkg2', 'pkg/sub/deep']
    for d in rnd.sample(dirs, rnd.randrange(2, 6)):
        if d not in ('dir', 'pkg/plain') and rnd.random() < .9:
            files[d + '/__init__.py'] = ''
        for name in rnd.sample(['a', 'b', 'skipme', 'zeta', 'bad'],
                               rnd.randrange(0, 4)):
            files['%s/%s.py' % (d, name)] = ''
        if rnd.random() < .3:
            files[d + '/data.txt'] = ''
    for name in files:
        if name.endswith('.py') and rnd.random() < .5:
            files[name] = ''.join(
                k + rnd.choice(['', '', 'x'])
                for k in rnd.sample('l012', rnd.randrange(1, 4)))
    return ' '.join('%s:%s' % item for item in sorted(files.items()))


def lay(tree):
    for item in tree.split(' '):
        path, extra = item.split(':')
        write(path, SOURCES['syntax' if path.endswith('bad.py') else 'good'])
        i = 0
        while i < len(extra):
            older = extra[i + 1:i + 2] == 'x'
            if extra[i] == 'l':
                target = path + 'c'
            else:
                target = '%s/__pycache__/%s.cpython-312%s.pyc' % (
                    os.path.dirname(path), os.path.basename(path)[:-3],
                    '' if extra[i] == '0' else '.opt-' + extra[i])
            write(target, 'cached ' + extra[i], MTIME - 100 * older)
            i += 1 + older


def zip_case(tree, target, base, optimize, debug, filtered):
    out = io.StringIO()
    error = ''
    with scratch():
        lay(tree)
        with contextlib.redirect_stdout(out):
            with zipfile.PyZipFile('t.zip', 'w', optimize=optimize) as z:
                z.debug = debug
                try:
                    z.writepy(target, base, (lambda p: 'skip' not in p)
                              if filtered else None)
                except Exception as e:
                    error = '%s: %s' % (type(e).__name__, e)
        entries = []
        with zipfile.ZipFile('t.zip') as z:
            for name in z.namelist():
                data = z.read(name)
                if not data.startswith(b'cached'):
                    data = b'source' if name.endswith('.py') else b'compiled'
                entries.append('%s=%s' % (name, data.decode()))
    return [' '.join(entries), out.getvalue(), error]


def zip_cases():
    out = []
    for _ in range(250):
        tree = make_tree()
        names = [item.split(':')[0] for item in tree.split(' ')]
        target = rnd.choice(names + [os.path.dirname(n) for n in names] * 3)
        case = (tree, target, rnd.choice(['', '', 'top', 'x/y']),
                rnd.choice([-1, -1, -1, 0, 1, 2, 5]), rnd.randrange(2),
                rnd.randrange(2))
        out.append([str(x) for x in case] + zip_case(*case))
    return out


def save(path, name, cases):
    width = len(cases[0])
    lines = ['{ Written by src/py_compile_goldens.py from CPython 3.12; do '
             'not edit. }', '', 'const',
             '  %s: array[0..%d, 0..%d] of string = (' % (
                 name, len(cases) - 1, width - 1)]
    lines.append(',\n'.join('    (%s)' % ',\n    '.join(map(pas, case))
                            for case in cases) + ');')
    with open(os.path.join(ROOT, 'units', 'fpc', *path.split('/')), 'w',
              encoding='ascii', newline='\n') as f:
        f.write('\n'.join(lines) + '\n')


if __name__ == '__main__':
    os.umask(0o022)
    sys.dont_write_bytecode = True
    save('PyCompile/py_compile_goldens.inc', 'COMPILE_CASES',
         compile_cases())
    save('ZipFileX/pyzipfile_goldens.inc', 'PYZIP_CASES', zip_cases())
