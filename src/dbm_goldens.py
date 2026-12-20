"""Record CPython dbm.dumb / shelve behaviour as goldens for the Dbm port.

Run with CPython 3.12 (the checked-in .inc was made with 3.12.13):

    python3.12 src/dbm_goldens.py

Writes units/fpc/Dbm/dbm_goldens.inc. Each case is a script of ops run
against one database named 'gdb' in a fresh directory (relative paths,
umask 022). Ops are separated by ';' and their fields by ' '; keys and
values travel as hex. The expected text is each op's result joined by
';': 'ok', a value, or 'ERR <type>: <message>'. Values longer than 64
bytes are shown as 'L<size>:<md5>'; a 'snap' op shows the .dir file in
hex and the .dat/.bak files as size:md5 ('NONE' when absent).
"""

import dbm
import dbm.dumb
import hashlib
import os
import pickle
import random
import shelve
import sys
import tempfile
from pathlib import Path

OUT = (Path(__file__).resolve().parents[1] / 'units' / 'fpc' / 'Dbm' /
       'dbm_goldens.inc')

KEYS = [b'a', b'b', b'key', b'', b'k\n', b"q'x", b'\xff\x00', b'\\',
        b'longer-key-%d' % 7, b'"', b'\x7f\x80', b'caf\xc3\xa9']
SKEYS = ['a', 'b', 'key', '', 'caf\xe9', 'k\n', "q'x", 'z' * 20]


def show(b):
    if len(b) <= 64:
        return b.hex()
    return 'L%d:%s' % (len(b), hashlib.md5(b).hexdigest())


def fileinfo(name, full):
    if not os.path.exists(name):
        return 'NONE'
    with open(name, 'rb') as f:
        data = f.read()
    if full:
        return data.hex()
    return '%d:%s' % (len(data), hashlib.md5(data).hexdigest())


def snap():
    return ','.join([fileinfo('gdb.dir', True), fileinfo('gdb.dat', False),
                     fileinfo('gdb.bak', False)])


def rand_value(rng):
    r = rng.random()
    if r < 0.3:
        n = rng.randint(0, 8)
    elif r < 0.6:
        n = rng.randint(9, 100)
    elif r < 0.85:
        n = rng.choice([511, 512, 513, 1023, 1024, 1025, rng.randint(100, 1100)])
    else:
        n = rng.randint(1000, 2100)
    return bytes(rng.choice(b'ab\x00\xffxyz\n') for _ in range(n))


def rand_pyvalue(rng, depth=0):
    r = rng.random()
    if depth > 2 or r < 0.25:
        return rng.choice([None, True, False, 0, 1, -5, 255, 65536, 2 ** 40,
                           -(2 ** 70), 1.5, 'x', '', 'caf\xe9', b'by',
                           'w' * rng.randint(0, 600)])
    if r < 0.5:
        return [rand_pyvalue(rng, depth + 1)
                for _ in range(rng.randint(0, 4))]
    if r < 0.7:
        return {rng.choice(['k', 'v', 'n', 'm']): rand_pyvalue(rng, depth + 1)
                for _ in range(rng.randint(0, 3))}
    if r < 0.85:
        return tuple(rand_pyvalue(rng, depth + 1)
                     for _ in range(rng.randint(0, 3)))
    return rng.randint(-10 ** 6, 10 ** 6)


SHELF_OPS = {'sset', 'sget', 'sdel', 'shas', 'skeys', 'slen', 'ssync',
             'sclose'}


class Runner:
    def __init__(self):
        self.db = None
        self.shelf = None

    def close_all(self):
        for obj in (self.shelf, self.db):
            if obj is not None:
                try:
                    obj.close()
                except Exception:
                    pass
        self.db = self.shelf = None

    def run(self, op):
        f = op.split(' ')
        name = f[0]
        if name == 'open':
            self.close_all()
            self.db = dbm.dumb.open('gdb', f[1])
            return 'ok'
        if name == 'sopen':
            self.close_all()
            self.shelf = shelve.Shelf(dbm.dumb.open('gdb', f[1]),
                                      protocol=4, writeback=f[2] == '1')
            return 'ok'
        if name == 'snap':
            return snap()
        if name == 'whichdb':
            r = dbm.whichdb('gdb')
            return 'None' if r is None else (r or "''")
        if name in SHELF_OPS:
            if self.shelf is None:
                return 'ERR noopen'
            return self.run_shelf(name, f)
        db = self.db
        if db is None:
            return 'ERR noopen'
        if name == 'set':
            db[bytes.fromhex(f[1])] = bytes.fromhex(f[2])
            return 'ok'
        if name == 'get':
            return show(db[bytes.fromhex(f[1])])
        if name == 'del':
            del db[bytes.fromhex(f[1])]
            return 'ok'
        if name == 'has':
            return str(bytes.fromhex(f[1]) in db)
        if name == 'keys':
            return ','.join(k.hex() for k in db.keys())
        if name == 'items':
            return ','.join(k.hex() + '=' + show(v) for k, v in db.items())
        if name == 'len':
            return str(len(db))
        if name == 'sync':
            db.sync()
            return 'ok'
        if name == 'close':
            db.close()
            return 'ok'
        raise AssertionError(name)

    def run_shelf(self, name, f):
        sh = self.shelf
        if name == 'sset':
            sh[bytes.fromhex(f[1]).decode('utf-8')] = \
                pickle.loads(bytes.fromhex(f[2]))
            return 'ok'
        if name == 'sget':
            return show(pickle.dumps(sh[bytes.fromhex(f[1]).decode('utf-8')],
                                     4))
        if name == 'sdel':
            del sh[bytes.fromhex(f[1]).decode('utf-8')]
            return 'ok'
        if name == 'shas':
            return str(bytes.fromhex(f[1]).decode('utf-8') in sh)
        if name == 'skeys':
            return ','.join(k.encode('utf-8').hex() for k in sh.keys())
        if name == 'slen':
            return str(len(sh))
        if name == 'ssync':
            sh.sync()
            return 'ok'
        if name == 'sclose':
            sh.close()
            return 'ok'
        raise AssertionError(name)


def gen_script(rng, shelf):
    ops = []
    flag = rng.choice(['c', 'c', 'c', 'c', 'c', 'n', 'n', 'w', 'r'])
    if shelf:
        ops.append('sopen %s %d' % (flag, rng.random() < 0.4))
    else:
        ops.append('open ' + flag)
    for _ in range(rng.randint(1, 18)):
        r = rng.random()
        if shelf:
            k = rng.choice(SKEYS).encode('utf-8').hex()
            if r < 0.35:
                v = pickle.dumps(rand_pyvalue(rng), 4).hex()
                ops.append('sset %s %s' % (k, v))
            elif r < 0.5:
                ops.append('sget ' + k)
            elif r < 0.58:
                ops.append('sdel ' + k)
            elif r < 0.66:
                ops.append('shas ' + k)
            elif r < 0.72:
                ops.append(rng.choice(['skeys', 'slen', 'ssync']))
            elif r < 0.8:
                ops.append('snap')
            elif r < 0.86:
                ops.append('sclose')
            elif r < 0.94:
                ops.append('sopen %s %d' % (rng.choice('cwrn'),
                                            rng.random() < 0.4))
            else:
                ops.append('whichdb')
        else:
            k = rng.choice(KEYS).hex()
            if r < 0.38:
                ops.append('set %s %s' % (k, rand_value(rng).hex()))
            elif r < 0.52:
                ops.append('get ' + k)
            elif r < 0.6:
                ops.append('del ' + k)
            elif r < 0.66:
                ops.append('has ' + k)
            elif r < 0.73:
                ops.append(rng.choice(['keys', 'items', 'len', 'sync']))
            elif r < 0.8:
                ops.append('snap')
            elif r < 0.86:
                ops.append('close')
            elif r < 0.94:
                ops.append('open ' + rng.choice('cwrn'))
            else:
                ops.append('whichdb')
    ops.append('sclose' if shelf else 'close')
    ops.append('snap')
    return ops


def run_script(ops):
    old = os.getcwd()
    with tempfile.TemporaryDirectory() as d:
        os.chdir(d)
        try:
            r = Runner()
            out = []
            for op in ops:
                try:
                    out.append(r.run(op))
                except Exception as e:
                    out.append('ERR %s: %s' % (type(e).__name__, e))
            r.close_all()
        finally:
            os.chdir(old)
    return ';'.join(out)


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
    os.umask(0o022)
    rng = random.Random(20261220)
    cases = []
    for i in range(900):
        ops = gen_script(rng, i >= 600)
        cases.append((';'.join(ops), run_script(ops)))
    with open(OUT, 'w', encoding='ascii', newline='\n') as f:
        f.write('{ Generated by src/dbm_goldens.py from CPython %s '
                'dbm.dumb and shelve. Do not edit.\n'
                '  Ops: script of ops joined by ";", fields by " ", keys '
                'and values in hex.\n'
                '  Expected: op results joined by ";" ("ERR noopen" when no '
                'database is open after a failed open). }\n\n'
                % sys.version.split()[0])
        n = len(cases)
        f.write('const\n  DbGoldenCount = %d;\n' % n)
        for name, idx in (('DbGoldenOps', 0), ('DbGoldenExpected', 1)):
            f.write('  %s: array[0..%d] of string = (\n' % (name, n - 1))
            f.write(',\n'.join('    ' + lit(c[idx]) for c in cases) + ');\n')
    print(n, 'cases', sum('ERR' in c[1] for c in cases), 'with errors')


if __name__ == '__main__':
    main()
