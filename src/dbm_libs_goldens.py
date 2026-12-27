"""Record dbm.gnu, dbm.ndbm and dbm.open over all modules as goldens for the
units DbmGnu and DbmNdbm.

Run with a CPython 3.12 that has both modules, _gdbm over libgdbm 1.23 and
_dbm over Berkeley DB 5.3 (the checked-in .inc was made with the 3.12.3 of
Ubuntu 24.04 and its package python3-gdbm):

    /usr/bin/python3.12 src/dbm_libs_goldens.py

Writes units/fpc/Dbm/dbm_libs_goldens.inc. Each case is a script of ops run
against the database 'gdb' in a fresh directory. Ops are separated by ';'
and their fields by ' '; keys and values travel as hex. The expected text is
each op's result, joined by '|'. A long value is 'HEX*COUNT', the bytes
repeated.
"""

import dbm
import dbm.dumb
import dbm.gnu
import dbm.ndbm
import hashlib
import os
import random
import shelve
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pascal_literals import pas  # noqa: E402

OUT = (Path(__file__).resolve().parents[1] / 'units' / 'fpc' / 'Dbm' /
       'dbm_libs_goldens.inc')
MODULES = {'gnu': dbm.gnu, 'ndbm': dbm.ndbm, 'dumb': dbm.dumb, 'any': dbm}
KEYS = [b'a', b'b', b'key', b'', b'k\n', b"q'x", b'\xff\x00', b'\\',
        b'longer-key-7', b'"', b'caf\xc3\xa9', b'n' * 300]


def show(b):
    if b is None:
        return 'None'
    if len(b) <= 64:
        return 'x' + b.hex()
    return 'L%d:%s' % (len(b), hashlib.md5(b).hexdigest())


def value_of(text):
    unit, _, count = text.partition('*')
    return bytes.fromhex(unit) * int(count or 1)


class Runner:
    def __init__(self):
        self.db = None

    def close(self):
        if self.db is not None:
            self.db.close()
        self.db = None

    def run(self, op):
        f = op.split(' ')
        name, args = f[0], f[1:]
        db = self.db
        if name == 'open':
            self.close()
            flag = args[1] if len(args) > 1 else ''
            self.db = MODULES[args[0]].open('gdb', flag)
            return type(self.db).__module__
        if name == 'missing':
            MODULES[args[0]].open('no/such/gdb', args[1])
        if name == 'junk':
            Path('gdb' + args[0]).write_bytes(bytes.fromhex(args[1]))
            return 'ok'
        if name == 'second':
            MODULES[args[0]].open('gdb', args[1]).close()
            return 'ok'
        if name == 'which':
            return str(dbm.whichdb('gdb'))
        if name == 'files':
            return ','.join(sorted(os.listdir('.')))
        if name == 'shelf':
            with shelve.open('gdb', args[0]) as s:
                s['n'] = s.get('n', 0) + 1
                return '%d %d' % (s['n'], len(s))
        if db is None:
            return 'noopen'
        if name == 'set':
            db[bytes.fromhex(args[0])] = value_of(args[1])
        elif name == 'get':
            return show(db[bytes.fromhex(args[0])])
        elif name == 'getor':
            return show(db.get(bytes.fromhex(args[0])))
        elif name == 'del':
            del db[bytes.fromhex(args[0])]
        elif name == 'default':
            return show(db.setdefault(bytes.fromhex(args[0]),
                                      value_of(args[1])))
        elif name == 'has':
            return str(bytes.fromhex(args[0]) in db)
        elif name == 'keys':
            return ','.join(map(show, db.keys()))
        elif name == 'len':
            return str(len(db))
        elif name == 'bool':
            return str(bool(db))
        elif name == 'sync':
            db.sync()
        elif name == 'reorganize':
            db.reorganize()
        elif name == 'first':
            return show(db.firstkey())
        elif name == 'next':
            return show(db.nextkey(bytes.fromhex(args[0])))
        elif name == 'close':
            db.close()
        else:
            raise SystemExit('unknown op ' + op)
        return 'ok'


def step(runner, op):
    try:
        return runner.run(op)
    except KeyError as e:
        return 'KeyError ' + show(e.args[0])
    except Exception as e:
        kind = type(e)
        return '%s.%s %s: %s' % (kind.__module__, kind.__name__,
                                 getattr(e, 'errno', None) or 0, e)


def run_script(script):
    home = os.getcwd()
    with tempfile.TemporaryDirectory() as folder:
        os.chdir(folder)
        try:
            runner = Runner()
            result = [step(runner, op) for op in script.split(';')]
            runner.close()
        finally:
            os.chdir(home)
    return '|'.join(result)


def rand_ops(rng, kind):
    def key():
        return rng.choice(KEYS).hex()

    def value():
        n = rng.choice([0, 1, 5, 30, 200, 1000, 5000])
        unit = bytes(rng.choice(b'ab\x00\xff\n') for _ in range(min(n, 5)))
        return unit.hex() + ('*%d' % (n // 5) if n > 5 else '')

    flags = ['r', 'w', 'c', 'n']
    if kind == 'gnu':
        flags += ['rf', 'cs', 'nu', 'cfu', 'wsu']
    ops = ['open %s %s' % (kind, rng.choice(['c', 'n', 'c', 'r']))]
    names = ['set'] * 6 + ['get', 'getor', 'del', 'del', 'default', 'has',
                           'keys', 'len', 'bool', 'reopen', 'which', 'files']
    if kind == 'gnu':
        names += ['sync', 'reorganize', 'first', 'next', 'next']
    for _ in range(rng.randint(5, 25)):
        name = rng.choice(names)
        if name in ('set', 'default'):
            ops.append('%s %s %s' % (name, key(), value()))
        elif name in ('get', 'getor', 'del', 'has', 'next'):
            ops.append('%s %s' % (name, key()))
        elif name == 'reopen':
            if rng.random() < 0.2:
                ops += ['close', rng.choice(['len', 'keys', 'close', 'bool',
                                             'has 61', 'get 61', 'set 61 62',
                                             'del 61', 'getor 61',
                                             'default 61 62'])]
            else:
                ops.append('open %s %s' % (kind, rng.choice(flags)))
        else:
            ops.append(name)
    return ops + ['len', 'keys', 'bool']


FIXED = [
    'missing gnu r;missing gnu c;missing ndbm r;missing ndbm c;missing any r;'
    'missing any c',
    'open gnu x;open gnu rx;open gnu;open gnu rwcnfsu;open ndbm x;'
    'open ndbm;open ndbm rw;open ndbm cf;files',
    'open gnu r;open gnu w;open ndbm r;open ndbm w;open any r;open any w;'
    'files;which',
    'open any c;which;files;set 61 62;open any r;get 61;set 61 63;del 61;'
    'del 62;default 61 64;default 62 64;reorganize;sync',
    'open ndbm n;set 61 62;which;files;open any r;get 61;set 61 63;del 61;'
    'del 62;default 61 64;default 62 64',
    'open dumb n;set 61 62;which;files;open any w;get 61;keys',
    'open any n;set 61 62;first;next 61;next 62;first',
    'shelf c;shelf c;shelf w;shelf n;which;files',
    'open ndbm c;close;shelf c;shelf c;which;files',
    'junk .db 6162636465;which;open any r;open any c;open ndbm r;files',
    'junk .db ;which;open ndbm r;open ndbm c;files;which',
    'junk  6162636465;which;open any r;open gnu r;open gnu c;open gnu n;which',
    'junk  ;which;open any c;open gnu r;open gnu w;open gnu c;which',
    'junk  ce9a5713;which;open any r;open gnu w',
    'junk .pag ;junk .dir ;which;open any r;open any n;which;files',
    'open gnu c;second gnu r;second gnu w;second gnu ru;open gnu r;'
    'second gnu r;second gnu w',
    'open gnu n;set 61 62;set 62 63;len;del 61;len;bool;del 62;bool;len;'
    'bool;first;keys',
    'open ndbm n;set 61 62;set 62 63;len;del 61;len;bool;del 62;bool;len;'
    'bool;keys',
]


def main():
    rng = random.Random(20261227)
    scripts = list(FIXED)
    for kind in ('gnu', 'ndbm', 'any'):
        for _ in range(60):
            scripts.append(';'.join(rand_ops(rng, kind)))
    lines = ['{ made by src/dbm_libs_goldens.py; do not edit }',
             'const', '  LIB_CASES: array[0..%d, 0..1] of string = ('
             % (len(scripts) - 1)]
    for i, script in enumerate(scripts):
        lines.append('    (%s,\n     %s)%s' % (
            pas(script), pas(run_script(script)),
            ',' if i < len(scripts) - 1 else ');'))
    OUT.write_text('\n'.join(lines) + '\n', encoding='ascii')
    print(len(scripts), 'cases,', sum(s.count(';') + 1 for s in scripts),
          'steps')


if __name__ == '__main__':
    os.umask(0o022)
    main()
