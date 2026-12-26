"""Goldens of zipfile.Path for units/fpc/ZipPath, from CPython 3.12.13.

    python3.12 -I src/zippath_goldens.py

Writes units/fpc/ZipPath/zippath_goldens.inc. A case is JSON: "names", the
members with their text; "file", the name of the archive or null; "mode" of
the ZipFile ("w" keeps the one that wrote the members); "at" of the first
path; "ops", each of which works on the current path:

    ["join", [parts]]  ["parent"]  ["child", n]    a new current path; n
                                                   counts in iterdir()
    ["info"]           repr, str, name, stem, suffix, suffixes, filename,
                       is_dir, is_file, exists, is_symlink
    ["iter"] ["match", p] ["glob", p] ["rglob", p] ["rel", at, [parts]]
    ["text", encoding, errors, newline] ["bytes"] ["open", mode, encoding]
    ["write", mode, text]

The answer is the list of theirs; an exception is "class: message"."""
import io
import json
import os
import random
import sys
import warnings
import zipfile

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(
    __file__))), 'units', 'fpc', 'ZipPath', 'zippath_goldens.inc')


def lit(s):
    return "'" + s.replace("'", "''") + "'"


def attempt(f):
    try:
        return f()
    except Exception as e:
        try:
            return '%s: %s' % (type(e).__name__, e)
        except TypeError as e2:
            return 'TypeError: %s' % e2


def info(p):
    return [attempt(f) for f in (
        lambda: repr(p), lambda: str(p), lambda: p.name, lambda: p.stem,
        lambda: p.suffix, lambda: p.suffixes, lambda: str(p.filename),
        p.is_dir, p.is_file, p.exists, p.is_symlink)]


def write(p, mode, text):
    with p.open(mode, **({} if 'b' in mode else {
            'encoding': 'utf-8', 'newline': '\n'})) as f:
        f.write(text.encode() if 'b' in mode else text)
    return p.read_text(encoding='utf-8')


def opened(p, mode, enc):
    with p.open(mode, **({'encoding': enc} if enc else {})) as f:
        a = f.readline()
        return [a if isinstance(a, str) else a.decode('latin-1'),
                f.readable(), f.writable(), f.seekable()]


def run(case):
    data = io.BytesIO()
    z = zipfile.ZipFile(data, 'w')
    for name, text in case['names']:
        z.writestr(name, text)
    if case['mode'] == 'r':
        z.close()
        z = zipfile.ZipFile(data)
    z.filename = case['file']
    p = zipfile.Path(z, case['at'])
    out = []
    for op, *a in case['ops']:
        def step():
            nonlocal p
            if op == 'join':
                p = p.joinpath(*a[0])
                return p.at
            if op == 'parent':
                if not p.at:
                    return str(p.parent)
                p = p.parent
                return p.at
            if op == 'child':
                subs = list(p.iterdir())
                if subs:
                    p = subs[a[0] % len(subs)]
                return p.at
            return {
                'info': lambda: info(p),
                'iter': lambda: [q.at for q in p.iterdir()],
                'match': lambda: p.match(*a),
                'glob': lambda: [q.at for q in p.glob(*a)],
                'rglob': lambda: [q.at for q in p.rglob(*a)],
                'rel': lambda: p.relative_to(zipfile.Path(z, a[0]), *a[1]),
                'text': lambda: p.read_text(*a),
                'bytes': lambda: p.read_bytes().decode('latin-1'),
                'open': lambda: opened(p, *a),
                'write': lambda: write(p, *a),
            }[op]()
        out.append(attempt(step))
    return out


def main():
    warnings.simplefilter('ignore')
    rng = random.Random(20261226)
    words = ['a', 'b', 'c.txt', 'd.tar.gz', '.hid', '\u00e9.txt', 'x y', 'a.b',
             'A', 'it\'s', 'e[1].py', 'z*']
    globs = ['*', '**', '*.txt', '**/*', 'a/*', '?', '*.*', 'a', '[ab]', '[!a]*',
             '**/*.txt', 'e[[]1].py', 'c.t?t', '[a', '', '*/', 'a/', '/a', '.*',
             '\u00e9*', 'b/**/c.txt', 'z\\*']
    texts = ['', 'hello', 'two\nlines\n', 'caf\u00e9\r\nx\ry', 'x' * 300 + '\n' + 'y' * 50]

    def path(n):
        return '/'.join(rng.choice(words) for _ in range(rng.randint(1, n)))

    cases, seen = [], set()
    while len(cases) < 1200:
        names = []
        for _ in range(rng.randrange(0, 7)):
            n = path(4)
            if rng.random() < 0.2:
                n += '/'
            if rng.random() < 0.05:
                n = rng.choice(['/', '//', './', '../']) + n
            names.append([n, '' if n.endswith('/') else rng.choice(texts)])
        mode = rng.choice(['r', 'r', 'r', 'w'])

        def at():
            if names and rng.random() < 0.7:
                parts = rng.choice(names)[0].split('/')
                return '/'.join(parts[:rng.randint(1, len(parts))])
            return rng.choice(['', '', path(3), path(2) + '/'])
        ops = []
        for _ in range(rng.randint(3, 8)):
            ops.append(rng.choice([
                ['join', [at() for _ in range(rng.randrange(0, 3))]],
                ['join', [at()]], ['parent'], ['child', rng.randrange(9)],
                ['child', rng.randrange(9)], ['info'], ['info'], ['iter'],
                ['match', rng.choice(globs)], ['glob', rng.choice(globs)],
                ['rglob', rng.choice(globs)], ['rel', at(), [path(1)] * rng.randrange(2)],
                ['text', 'utf-8', rng.choice([None, 'replace']), rng.choice([None, '', '\n'])],
                ['text', rng.choice(['ascii', 'latin-1', 'utf-8', 'nope'])], ['bytes'],
                ['open', rng.choice(['r', 'rb', 'rb', 'a', 'r']), rng.choice(['', 'utf-8'])],
                ['write', rng.choice(['w', 'wb']), rng.choice(texts)]]))
        ops.append(['info'])
        case = {'names': names, 'file': rng.choice(
                    ['mem/abcde.zip', 'x.tar.zip', '/top/z', None]),
                'mode': mode, 'at': rng.choice(['', '', '', at()]), 'ops': ops}
        # a text without an encoding has the locale's
        for op in ops:
            if op[0] == 'open' and op[1] != 'rb' and not op[2]:
                op[2] = 'utf-8'
        key = json.dumps(case)
        if key not in seen:
            seen.add(key)
            # relative_to can depend on the current directory
            answers = set()
            for where in ('/', '/usr', '/usr/lib'):
                os.chdir(where)
                answers.add(json.dumps(run(case)))
            if len(answers) == 1:
                cases.append((key, answers.pop()))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/zippath_goldens.py from CPython %s. '
                'Do not edit. }\n\nconst\n  PathCount = %d;\n'
                % (sys.version.split()[0], len(cases)))
        for i, part in enumerate(('Cases', 'Expected')):
            f.write('  Path%s: array[0..%d] of string = (\n%s);\n' % (
                part, len(cases) - 1,
                ',\n'.join('    ' + lit(c[i]) for c in cases)))


if __name__ == '__main__':
    main()
