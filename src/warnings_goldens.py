"""Generate CPython 3.12 warnings goldens for units/fpc/Warnings.

Random scripts over filterwarnings / simplefilter / resetwarnings,
warn_explicit (with one shared module registry, or registry=None),
and catch_warnings(record=True/False) enter/exit, starting from the
default filter list of `python -I`. Each warn records what CPython did:
printed text (stderr), a recorded entry, nothing, or the raised
category. Exercises the registry version reset on filter mutation, the
once-registry, 'module' alt keys, duplicate-filter removal and
case-sensitive module patterns. Writes
units/fpc/Warnings/warnings_goldens.inc.

Run: python3.12 -I src/warnings_goldens.py
"""
import io
import os
import random
import sys
import warnings

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'units', 'fpc', 'Warnings', 'warnings_goldens.inc')

CATS = {'UserWarning': UserWarning, 'DeprecationWarning': DeprecationWarning,
        'RuntimeWarning': RuntimeWarning, 'FutureWarning': FutureWarning,
        'Warning': Warning,
        'PendingDeprecationWarning': PendingDeprecationWarning,
        'ImportWarning': ImportWarning}
ACTIONS = ['default', 'ignore', 'always', 'module', 'once', 'error']
TEXTS = ['spam', 'Spam eggs', 'eggs', 'spammy', 'x']
MSGPATS = ['', 'spam', 'SPAM', 'sp.m', 'eggs', 'x$']
MODS = ['mod', 'mod_a', '__main__', 'Mod', 'other']
MODPATS = ['', 'mod', 'MOD', 'mod_', '__main__', 'o.*', 'D$', 'a$', 'pkg/c$']
FILES = ['a.py', 'b.txt', 'pkg/c.py', '', 'D.PY']
LINENOS = [0, 1, 2, 7]


def gen_script(rng):
    ops = []
    depth = 0
    for _ in range(rng.randint(3, 25)):
        r = rng.random()
        if r < 0.15:
            ops.append(['F', rng.choice(ACTIONS), rng.choice(MSGPATS),
                        rng.choice(list(CATS)), rng.choice(MODPATS),
                        str(rng.choice(LINENOS)), rng.choice('01')])
        elif r < 0.25:
            ops.append(['S', rng.choice(ACTIONS), rng.choice(list(CATS)),
                        str(rng.choice(LINENOS)), rng.choice('01')])
        elif r < 0.28:
            ops.append(['R'])
        elif r < 0.33 and depth < 2:
            ops.append(['C', rng.choice('01')])
            depth += 1
        elif r < 0.38 and depth > 0:
            ops.append(['E'])
            depth -= 1
        else:
            mod = rng.choice(MODS + ['\x00'])
            ops.append([rng.choice('WWX'), rng.choice(TEXTS),
                        rng.choice(list(CATS)), rng.choice(FILES),
                        str(rng.choice(LINENOS)), mod])
    while depth > 0:
        ops.append(['E'])
        depth -= 1
    return ops


def run(ops, orig):
    warnings.filters[:] = orig
    warnings._filters_mutated()
    warnings.onceregistry.clear()
    reg = {}
    stack = []
    out = []
    saved_err = sys.stderr
    try:
        for op in ops:
            k = op[0]
            if k == 'F':
                warnings.filterwarnings(op[1], op[2], CATS[op[3]], op[4],
                                        int(op[5]), op[6] == '1')
                out.append('')
            elif k == 'S':
                warnings.simplefilter(op[1], CATS[op[2]], int(op[3]),
                                      op[4] == '1')
                out.append('')
            elif k == 'R':
                warnings.resetwarnings()
                out.append('')
            elif k == 'C':
                cm = warnings.catch_warnings(record=op[1] == '1')
                log = cm.__enter__()
                stack.append((cm, log))
                out.append('')
            elif k == 'E':
                cm, log = stack.pop()
                cm.__exit__(None, None, None)
                if log is None:
                    out.append('')
                else:
                    out.append('|'.join('%s: %s (%s:%d)' % (
                        m.category.__name__, m.message, m.filename, m.lineno)
                        for m in log))
            else:
                buf = io.StringIO()
                sys.stderr = buf
                try:
                    # '\x00': module omitted (derived from the filename);
                    # an explicit module=None makes _warnings.c return
                    # early, which the Pascal API cannot express
                    kw = {} if op[5] == '\x00' else {'module': op[5]}
                    warnings.warn_explicit(op[1], CATS[op[2]], op[3],
                                           int(op[4]),
                                           registry=reg if k == 'W' else None,
                                           **kw)
                    out.append(buf.getvalue())
                except Warning as e:
                    out.append('raise %s: %s' % (type(e).__name__, e))
                finally:
                    sys.stderr = saved_err
    finally:
        sys.stderr = saved_err
        while stack:
            stack.pop()[0].__exit__(None, None, None)
    return out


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
    rng = random.Random(20261220)
    orig = warnings.filters[:]
    assert [f[0] for f in orig] == ['default', 'ignore', 'ignore', 'ignore',
                                    'ignore'], orig
    cases = []
    for _ in range(1500):
        ops = gen_script(rng)
        res = run(ops, orig)
        cases.append(('\x02'.join('\x01'.join(o) for o in ops),
                      '\x02'.join(res)))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/warnings_goldens.py from CPython %s '
                'warnings. Do not edit.\n  Ops (#2-separated, fields #1): '
                'F action msg cat mod lineno append | S action cat\n'
                '  lineno append | R | C record | E | W/X text cat file '
                'lineno module(#0 = omitted);\n  W uses the shared registry, '
                'X registry=None. Expected: one entry per op. }\n\n'
                % sys.version.split()[0])
        n = len(cases)
        f.write('const\n  WnGoldenCount = %d;\n' % n)
        for name, idx in (('WnGoldenOps', 0), ('WnGoldenExpected', 1)):
            f.write('  %s: array[0..%d] of string = (\n' % (name, n - 1))
            f.write(',\n'.join('    ' + lit(c[idx]) for c in cases) + ');\n')
    print(n, 'cases')


if __name__ == '__main__':
    main()
