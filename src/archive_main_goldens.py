"""Goldens of "python -m tarfile" and "python -m zipfile" for
units/fpc/TarFileX and units/fpc/ZipFileX, from CPython 3.12.13.

    python3.12 -I src/archive_main_goldens.py

Writes TarFileX/archive_main_goldens.inc. Every command runs in a fresh
directory with the files of FILES (in hexadecimal; a name that ends with a
slash is a directory). A case is JSON, ["tar" or "zip", arguments]; the
answer is [exit status, standard output, standard error, files], where files
are those that the command made, as text: "name/", "name=contents", or for
an archive "name[its members in that form]"; contents of more than 60 bytes
are "<their number>", and the directory of the run is <base>. An exception that ends the
program has the status 1 and "class: message" on standard error; the
address of a TarInfo is 0x0."""
import contextlib
import io
import json
import os
import random
import re
import shutil
import sys
import tarfile
import tempfile
import warnings
import zipfile

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(
    __file__))), 'units', 'fpc', 'TarFileX', 'archive_main_goldens.inc')

TEXTS = {'a.txt': b'hello\n', 'd/': b'', 'd/b.txt': b'b' * 100 + b'\n',
         'd/e/': b'', 'd/c.bin': b'x\x00y', 'd/Z': b'', 'it\'s.txt': b'q'}


def make_tar(mode, evil=False):
    f = io.BytesIO()
    with tarfile.open(fileobj=f, mode=mode) as t:
        for name, data, typ in (
                ('m', b'', tarfile.DIRTYPE), ('m/one.txt', b'one\n', tarfile.REGTYPE),
                ('../up.txt' if evil else 'm/\u00e9.txt', b'two', tarfile.REGTYPE)):
            i = tarfile.TarInfo(name)
            i.size, i.type, i.mtime = len(data), typ, 1700000000
            i.mode = 0o755 if typ == tarfile.DIRTYPE else 0o640
            i.uname, i.gname = 'ann', ''
            t.addfile(i, io.BytesIO(data))
    return f.getvalue()


def make_zip(bad=False):
    f = io.BytesIO()
    with zipfile.ZipFile(f, 'w') as z:
        for name, data in (('m/', b''), ('m/one.txt', b'first'), ('two.txt', b'two' * 40)):
            i = zipfile.ZipInfo(name, (2023, 11, 14, 22, 13, 20))
            i.external_attr = 0o644 << 16
            z.writestr(i, data, zipfile.ZIP_DEFLATED if 'two' in name else zipfile.ZIP_STORED)
    data = f.getvalue()
    return data.replace(b'first', b'fXrst') if bad else data


def make_cp(name):
    f = io.BytesIO()
    with zipfile.ZipFile(f, 'w') as z:
        z.writestr(zipfile.ZipInfo('XX.txt', (2023, 11, 14, 22, 13, 20)), b'n')
    return f.getvalue().replace(b'XX', name)


FILES = dict(TEXTS)
FILES.update({'good.tar': make_tar('w'), 'good.tar.gz': make_tar('w:gz'),
              'evil.tar': make_tar('w', True), 'cut.tar': make_tar('w')[:700],
              'good.zip': make_zip(), 'bad.zip': make_zip(True),
              'cp.zip': make_cp(b'\x93\x8c')})


def text(data):
    if data[:2] == b'\x1f\x8b':
        return '<gzip>'  # it has the time in it
    if len(data) > 60:
        return '<%d>' % len(data)
    return data.decode('latin-1')


def show(path):
    """the form of a file that a command made"""
    if os.path.isdir(path):
        return path + '/'
    if tarfile.is_tarfile(path):
        with tarfile.open(path) as t:
            return path + '[' + ','.join(
                i.name + '/' if i.isdir() else
                i.name + '=' + text(t.extractfile(i).read())
                for i in t) + ']'
    if zipfile.is_zipfile(path):
        with zipfile.ZipFile(path) as z:
            return path + '[' + ','.join(
                n if n.endswith('/') else n + '=' + text(z.read(n))
                for n in z.namelist()) + ']'
    with open(path, 'rb') as f:
        return path + '=' + text(f.read())


def walk(top=''):
    for name in sorted(os.listdir(top or '.')):
        path = top + name
        if os.path.isdir(path):
            yield path + '/'
            yield from walk(path + '/')
        else:
            yield path


def run(kind, args):
    base = os.path.realpath(tempfile.mkdtemp())
    os.mkdir(os.path.join(base, 'w'))
    os.chdir(os.path.join(base, 'w'))
    for name, data in FILES.items():
        if name.endswith('/'):
            os.mkdir(name)
        else:
            with open(name, 'wb') as f:
                f.write(data)
    out, err, code = io.StringIO(), io.StringIO(), 0
    sys.argv = [kind + 'file.py'] + args
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
        try:
            (tarfile if kind == 'tar' else zipfile).main()
        except SystemExit as e:
            code = e.code or 0
        except Exception as e:
            code = 1
            err.write('%s: %s\n' % (type(e).__name__, e))
    made = [show(p.rstrip('/')) for p in walk() if p not in FILES]
    os.chdir(base)
    made += ['../' + show(p.rstrip('/')) for p in walk() if not p.startswith('w/')]
    os.chdir('/')
    shutil.rmtree(base)
    return [code, out.getvalue(),
            re.sub(r' at 0x[0-9a-f]+>', ' at 0x0>', err.getvalue()).replace(
                os.path.realpath(base), '<base>'), made]


def lit(s):
    return "'" + s.replace("'", "''") + "'"


def main():
    os.environ['COLUMNS'] = '80'
    warnings.simplefilter('ignore')  # ZipFileX gives no warnings
    os.environ['TZ'] = 'UTC'
    rng = random.Random(20261226)
    sources = ['a.txt', 'd', 'd/', './d', 'd/b.txt', "it's.txt", '.', 'd/e',
               'none', 'd/../a.txt']
    commands = []
    for kind in ('tar', 'zip'):
        commands += [[kind, a] for a in (
            [], ['-h'], ['-x'], ['-l'], ['-l', 'a.txt', '-t', 'a.txt'],
            ['-e'], ['-c'], ['a.txt'])]
        archives = ['good.' + kind, 'good.tar.gz', 'a.txt', 'none', 'evil.tar',
                    'cut.tar', 'bad.zip', 'cp.zip', 'good.zip', 'good.tar',
                    'd', 'd/Z']
        extra = ([[], ['-v'], ['--verbose']] if kind == 'tar' else
                 [[], ['--metadata-encoding', 'cp1252'],
                  ['--metadata-encoding=utf-8']])
        for a in archives:
            for x in extra:
                commands += [[kind, x + ['-l', a]], [kind, ['--test', a] + x],
                             [kind, x + ['-e', a, 'out']],
                             [kind, ['--extract=' + a] + x],
                             [kind, x + ['-e', a, 'x', 'y']]]
            if kind == 'tar':
                for flt in ('data', 'tar', 'fully_trusted', 'nope'):
                    commands += [[kind, ['--filter', flt, '-e', a, 'out']],
                                 [kind, ['--filter', flt, '-l', a]]]
        for _ in range(110):
            name = 'new' + rng.choice(
                ['.tar', '.tgz', '.tar.gz', '.txz', '.tb2', '.zip', ''])
            files = [rng.choice(sources) for _ in range(rng.randrange(0, 4))]
            if '.' in files:
                name = '../' + name
            commands.append([kind, rng.choice(extra) + ['-c', name] + files])
    seen, cases = set(), []
    for kind, args in commands:
        key = json.dumps([kind, args])
        if key not in seen:
            seen.add(key)
            cases.append((key, json.dumps(run(kind, args))))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/archive_main_goldens.py from CPython %s. '
                'Do not edit. }\n\nconst\n  ArchiveCount = %d;\n'
                % (sys.version.split()[0], len(cases)))
        f.write('  { name, contents in hexadecimal }\n'
                '  ArchiveFiles: array[0..%d, 0..1] of string = (\n%s);\n' % (
                    len(FILES) - 1, ',\n'.join(
                        '    (%s,\n     %s)' % (lit(n), '+\n      '.join(
                            lit(d.hex()[i:i + 240]) for i in range(
                                0, max(1, len(d.hex())), 240)))
                        for n, d in FILES.items())))
        for i, part in enumerate(('Cases', 'Expected')):
            f.write('  Archive%s: array[0..%d] of string = (\n%s);\n' % (
                part, len(cases) - 1,
                ',\n'.join('    ' + lit(c[i]) for c in cases)))


if __name__ == '__main__':
    main()
