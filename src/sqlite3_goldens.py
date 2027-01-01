"""Goldens of units/fpc/Sqlite3 from CPython 3.12.

    LIB=.../lib/python3.12 python3.12 src/sqlite3_goldens.py [-v]

The steps are those of netscript, "verb|argument|...", with the answer of
real CPython. A value in a step is a Python literal, with date(...),
datetime(...), Point(x, y) (an object with an adapter), Conf(v) (an
object with __conform__) and Plain() (an object that cannot be adapted);
test_Sqlite3 parses the same literals. The callables are named, the same
here and in test_Sqlite3 (see FUNCS, AGGREGATES and the do_ methods).

Each step prints, before its answer, the warnings it raised
("warn: Category: message") and the exceptions of callbacks that
enable_callback_tracebacks shows ("unraisable: Type: message"). An
exception of the module is "Type: message", with " (code name)" after it
for sqlite_errorcode and sqlite_errorname. What varies from run to run is
hidden: thread ids are <id>, the address of an object is left out of its
repr."""

import os
import re
import sys
import tempfile
import threading
import warnings

import netscript

sqlite3 = netscript.module('sqlite3')
import datetime  # noqa: E402

date = datetime.date
datetime_ = datetime.datetime


class Point:
    def __init__(self, x, y):
        self.x, self.y = x, y

    def __repr__(self):
        return 'Point(%r, %r)' % (self.x, self.y)

    def __eq__(self, other):
        return isinstance(other, Point) and (self.x, self.y) == \
            (other.x, other.y)


class Conf:
    def __init__(self, v):
        self.v = v

    def __conform__(self, protocol):
        if protocol is sqlite3.PrepareProtocol:
            return self.v


class Plain:
    def __repr__(self):
        return 'Plain()'


NAMES = {'date': date, 'datetime': datetime_, 'Point': Point,
         'Conf': Conf, 'Plain': Plain, 'bytearray': bytearray}


def lit(s):
    return eval(s, {'__builtins__': {}}, NAMES)


def tidy(s):
    s = re.sub(r' at 0x[0-9a-fA-F]+', '', s)
    s = re.sub(r'thread id \d+', 'thread id <id>', s)
    return s


# ---- the callables ----

class Raise(Exception):
    pass


def f_add(*args):
    return sum(args)


def f_echo(*args):
    return args[0] if args else None


def f_types(*args):
    return ' '.join(type(a).__name__ for a in args)


def f_raise(*args):
    raise ValueError('boom')


def f_list(*args):
    return [1]


def f_big(*args):
    return 2 ** 70


def f_concat(*args):
    return ''.join(str(a) for a in args)


def f_blob(*args):
    return b'\x00\x01' + bytes(len(args))


def f_float(*args):
    return 0.5


def f_none(*args):
    return None


def f_bool(*args):
    return True


FUNCS = {'add': f_add, 'echo': f_echo, 'types': f_types, 'raise': f_raise,
         'list': f_list, 'big': f_big, 'concat': f_concat, 'blob': f_blob,
         'float': f_float, 'none': f_none, 'bool': f_bool}


class Sum:
    def __init__(self):
        self.total = 0

    def step(self, *args):
        for a in args:
            self.total += a

    def finalize(self):
        return self.total


class NoStep:
    def finalize(self):
        return 1


class NoFinal:
    def step(self, *args):
        pass


class StepRaise:
    def step(self, *args):
        raise ValueError('in step')

    def finalize(self):
        return 2


class FinalRaise:
    def step(self, *args):
        pass

    def finalize(self):
        raise ValueError('in finalize')


class InitRaise:
    def __init__(self):
        raise ValueError('in init')

    def step(self, *args):
        pass

    def finalize(self):
        return 3


class FinalBad:
    def step(self, *args):
        pass

    def finalize(self):
        return [1, 2]


class Window:
    def __init__(self):
        self.total = 0

    def step(self, value):
        self.total += value

    def inverse(self, value):
        self.total -= value

    def value(self):
        return self.total

    def finalize(self):
        return self.total


class NoInverse:
    def __init__(self):
        self.total = 0

    def step(self, value):
        self.total += value

    def value(self):
        return self.total

    def finalize(self):
        return self.total


class ValueRaise(Window):
    def value(self):
        raise ValueError('in value')


AGGREGATES = {'sum': Sum, 'nostep': NoStep, 'nofinal': NoFinal,
              'stepraise': StepRaise, 'finalraise': FinalRaise,
              'initraise': InitRaise, 'finalbad': FinalBad,
              'window': Window, 'noinverse': NoInverse,
              'valueraise': ValueRaise}


def c_rev(a, b):
    return (a < b) - (a > b)


def c_len(a, b):
    return len(a) - len(b)


def c_raise(a, b):
    raise ValueError('in collation')


def c_big(a, b):
    return 2 ** 70 if a > b else -(2 ** 70) if a < b else 0


def c_str(a, b):
    return 'x'


COLLATIONS = {'rev': c_rev, 'len': c_len, 'raise': c_raise, 'big': c_big,
              'str': c_str}


def a_point(p):
    return '%s;%s' % (p.x, p.y)


def a_int(i):
    return 'int:%d' % i


def a_str(s):
    return s.upper()


def a_raise(v):
    raise ValueError('in adapter')


ADAPTERS = {'point': a_point, 'int': a_int, 'str': a_str,
            'raise': a_raise}
TYPES = {'Point': Point, 'int': int, 'str': str, 'float': float,
         'bytes': bytes, 'Plain': Plain}


def v_point(b):
    x, y = b.split(b';')
    return Point(int(x), int(y))


def v_upper(b):
    return b.decode('utf-8').upper()


def v_raise(b):
    raise ValueError('in converter')


def v_len(b):
    return len(b)


CONVERTERS = {'point': v_point, 'upper': v_upper, 'raise': v_raise,
              'len': v_len}


def t_upper(b):
    return b.decode('utf-8', 'replace').upper()


def r_dict(cursor, row):
    return {d[0]: v for d, v in zip(cursor.description, row)}


def r_first(cursor, row):
    return row[0]


class Runner(netscript.Runner):
    def __init__(self):
        super().__init__(None)
        self.con = None
        self.cur = None
        self.row = None
        self.blob = None
        self.log = []
        self.tmp = tempfile.mkdtemp()
        self.out = []

    def error(self, e):
        r = '%s: %s' % (type(e).__name__, e)
        if hasattr(e, 'sqlite_errorcode'):
            r += ' (%s %s)' % (e.sqlite_errorcode, e.sqlite_errorname)
        return r

    def run(self, line):
        self.out = []
        with warnings.catch_warnings():
            warnings.simplefilter('always')
            warnings.showwarning = self.showwarning
            old = sys.unraisablehook
            sys.unraisablehook = self.unraisable
            try:
                r = super().run(line)
            finally:
                sys.unraisablehook = old
        return tidy(''.join(self.out) + r)

    def showwarning(self, message, category, *args, **kwargs):
        self.out.append('warn: %s: %s\n' % (category.__name__, message))

    def unraisable(self, u):
        self.out.append('unraisable: %s: %s\n' % (u.exc_type.__name__,
                                                  u.exc_value))

    def path(self, name):
        if name.startswith(':') or name.startswith('file:'):
            return name.replace('TMP', self.tmp.replace('\\', '/'))
        return os.path.join(self.tmp, name)

    # -- connections --

    def do_loadable(self, on):
        self.con.enable_load_extension(on == '1')
        return ''

    def do_extension(self, name):
        try:
            self.con.load_extension(name)
        except sqlite3.OperationalError:
            # its text is that of the dynamic loader
            return 'OperationalError'
        return ''

    def do_statement(self, sql=''):
        return type(self.con(sql)).__name__

    def do_maker(self, db, timeout, detect, iso="''"):
        """connect with a function as the factory"""
        got = []

        def factory(*args, factory=None, **kw):
            got.append(args)
            got.append(sorted(kw.items()))
            return sqlite3.Connection(*args, **kw)
        try:
            sqlite3.connect(db, timeout=float(timeout),
                            detect_types=int(detect), factory=factory,
                            isolation_level=lit(iso)).close()
            r = ''
        except Exception as e:
            r = ' ' + self.error(e)
        return '%s %s' % (got[0], [v for k, v in got[1]]) + r

    def do_connect(self, *opts):
        """connect|name=value...: db (a file in a temporary directory, or
        :memory:), detect, iso (a literal), ac (a literal), cache, uri,
        timeout, same (check_same_thread)"""
        o = dict(opt.partition('=')[::2] for opt in opts)
        kw = {}
        if 'detect' in o:
            kw['detect_types'] = int(o['detect'])
        if 'iso' in o:
            kw['isolation_level'] = lit(o['iso'])
        if 'ac' in o:
            kw['autocommit'] = lit(o['ac'])
        if 'cache' in o:
            kw['cached_statements'] = int(o['cache'])
        if 'uri' in o:
            kw['uri'] = o['uri'] == '1'
        if 'timeout' in o:
            kw['timeout'] = float(o['timeout'])
        if 'same' in o:
            kw['check_same_thread'] = o['same'] == '1'
        self.drop()
        self.con = sqlite3.connect(self.path(o.get('db', ':memory:')), **kw)
        self.cur = self.con.cursor()
        return ''

    def drop(self):
        if self.blob is not None:
            self.blob = None
        if self.cur is not None:
            self.cur = None
        if self.con is not None:
            try:
                self.con.close()
            except sqlite3.Error:
                pass
        self.con = None

    def do_close(self):
        self.con.close()
        return ''

    def do_commit(self):
        self.con.commit()
        return ''

    def do_rollback(self):
        self.con.rollback()
        return ''

    def do_cursor(self):
        self.cur = self.con.cursor()
        return ''

    def do_curclose(self):
        self.cur.close()
        return ''

    def do_state(self):
        return 'rowcount=%r lastrowid=%r in_transaction=%r ' \
            'total_changes=%r' % (self.cur.rowcount, self.cur.lastrowid,
                                  self.con.in_transaction,
                                  self.con.total_changes)

    def do_intrans(self):
        return self.con.in_transaction

    def do_desc(self):
        d = self.cur.description
        return None if d is None else [c[0] for c in d]

    def do_descfull(self):
        return self.cur.description

    def do_iso(self, *v):
        if v:
            self.con.isolation_level = lit(v[0])
            return ''
        return self.con.isolation_level

    def do_ac(self, *v):
        if v:
            self.con.autocommit = lit(v[0])
            return ''
        return self.con.autocommit

    def do_arraysize(self, n):
        self.cur.arraysize = int(n)
        return ''

    # -- executing --

    def do_exec(self, sql, *params):
        if params:
            self.cur.execute(sql, lit(params[0]))
        else:
            self.cur.execute(sql)
        return ''

    def do_cexec(self, sql, *params):
        """Connection.execute; the cursor is the new one"""
        if params:
            self.cur = self.con.execute(sql, lit(params[0]))
        else:
            self.cur = self.con.execute(sql)
        return ''

    def do_many(self, sql, seq):
        self.cur.executemany(sql, lit(seq))
        return ''

    def do_cmany(self, sql, seq):
        self.cur = self.con.executemany(sql, lit(seq))
        return ''

    def do_script(self, sql=""):
        self.cur.executescript(sql)
        return ''

    def do_cscript(self, sql):
        self.cur = self.con.executescript(sql)
        return ''

    def do_one(self):
        self.row = self.cur.fetchone()
        return tidy(repr(self.row))

    def do_many_(self, *n):
        if n:
            return tidy(repr(self.cur.fetchmany(int(n[0]))))
        return tidy(repr(self.cur.fetchmany()))

    def do_all(self):
        return tidy(repr(self.cur.fetchall()))

    def do_next(self):
        try:
            self.row = next(self.cur)
        except StopIteration:
            return 'StopIteration'
        return tidy(repr(self.row))

    def do_q(self, sql="", *params):
        """execute and fetchall"""
        if params:
            return tidy(repr(self.cur.execute(sql,
                                              lit(params[0])).fetchall()))
        return tidy(repr(self.cur.execute(sql).fetchall()))

    def do_complete(self, sql=""):
        return sqlite3.complete_statement(sql)

    def do_other(self, sql):
        """execute on another thread"""
        res = []

        def target():
            try:
                self.cur.execute(sql)
                res.append('')
            except Exception as e:
                res.append(self.error(e))
        t = threading.Thread(target=target)
        t.start()
        t.join()
        return res[0]

    # -- rows and factories --

    def do_rowfactory(self, kind):
        self.con.row_factory = {'row': sqlite3.Row, 'dict': r_dict,
                                'first': r_first, 'none': None}[kind]
        self.cur = self.con.cursor()
        return ''

    def do_currowfactory(self, kind):
        self.cur.row_factory = {'row': sqlite3.Row, 'dict': r_dict,
                                'first': r_first, 'none': None}[kind]
        return ''

    def do_textfactory(self, kind):
        self.con.text_factory = {'str': str, 'bytes': bytes,
                                 'bytearray': bytearray,
                                 'upper': t_upper}[kind]
        return ''

    def do_keys(self):
        return self.row.keys()

    def do_item(self, key):
        try:
            k = int(key)
        except ValueError:
            k = key
        return self.row[k]

    def do_rowlen(self):
        return len(self.row)

    def do_rowtuple(self):
        return tuple(self.row)

    def do_roweq(self, sql):
        other = self.con.execute(sql).fetchone()
        return self.row == other

    # -- callbacks --

    def do_func(self, name, nargs, func, *det):
        kw = {'deterministic': True} if det else {}
        self.con.create_function(name, int(nargs),
                                 None if func == 'None' else FUNCS[func],
                                 **kw)
        return ''

    def do_agg(self, name, nargs, cls):
        self.con.create_aggregate(name, int(nargs), AGGREGATES[cls])
        return ''

    def do_window(self, name, nargs, cls):
        self.con.create_window_function(
            name, int(nargs), None if cls == 'None' else AGGREGATES[cls])
        return ''

    def do_coll(self, name, kind):
        self.con.create_collation(
            name, None if kind == 'None' else COLLATIONS[kind])
        return ''

    def do_tb(self, on):
        sqlite3.enable_callback_tracebacks(on == '1')
        return ''

    def do_auth(self, kind):
        log = self.log

        def deny_secret(action, arg1, arg2, dbname, source):
            if action == sqlite3.SQLITE_READ and arg2 == 'secret':
                return sqlite3.SQLITE_DENY
            return sqlite3.SQLITE_OK

        def ignore_secret(action, arg1, arg2, dbname, source):
            if action == sqlite3.SQLITE_READ and arg2 == 'secret':
                return sqlite3.SQLITE_IGNORE
            return sqlite3.SQLITE_OK

        def logger(action, arg1, arg2, dbname, source):
            log.append('%d %r %r %r %r' % (action, arg1, arg2, dbname,
                                           source))
            return sqlite3.SQLITE_OK

        def raiser(*args):
            raise ValueError('in authorizer')

        def bad(*args):
            return 'x'

        def big(*args):
            return 2 ** 40

        def deny_all(*args):
            return sqlite3.SQLITE_DENY

        self.con.set_authorizer({'secret': deny_secret,
                                 'ignore': ignore_secret, 'log': logger,
                                 'raise': raiser, 'bad': bad, 'big': big,
                                 'deny': deny_all, 'None': None}[kind])
        return ''

    def do_progress(self, kind, n):
        log = self.log

        def count():
            log.append('progress')
            return 0

        def abort():
            return 1

        def raiser():
            raise ValueError('in progress')

        self.con.set_progress_handler({'count': count, 'abort': abort,
                                       'raise': raiser,
                                       'None': None}[kind], int(n))
        return ''

    def do_trace(self, kind):
        log = self.log

        def trace(stmt):
            log.append(stmt)

        def raiser(stmt):
            raise ValueError('in trace')

        self.con.set_trace_callback({'log': trace, 'raise': raiser,
                                     'None': None}[kind])
        return ''

    def do_log(self):
        res, self.log[:] = '\n'.join(self.log), []
        return res

    def do_logcount(self):
        res, self.log[:] = len(self.log) > 0, []
        return res

    def do_interrupt(self):
        self.con.interrupt()
        return ''

    # -- adapters and converters --

    def do_adapter(self, type_, kind):
        sqlite3.register_adapter(TYPES[type_], ADAPTERS[kind])
        return ''

    def do_converter(self, name, kind):
        sqlite3.register_converter(name, CONVERTERS[kind])
        return ''

    def do_adapt(self, value, *alt):
        if alt:
            return sqlite3.adapt(lit(value), sqlite3.PrepareProtocol,
                                 lit(alt[0]))
        return sqlite3.adapt(lit(value))

    def do_converters(self):
        return sorted(sqlite3.converters)

    # -- blobs --

    def do_blob(self, table, col, row, *ro):
        self.blob = self.con.blobopen(table, col, int(row),
                                      readonly=bool(ro and ro[0] == '1'))
        return ''

    def do_bread(self, *n):
        return self.blob.read(int(n[0])) if n else self.blob.read()

    def do_bwrite(self, data):
        self.blob.write(lit(data))
        return ''

    def do_bseek(self, off, *origin):
        if origin:
            self.blob.seek(int(off), int(origin[0]))
        else:
            self.blob.seek(int(off))
        return ''

    def do_btell(self):
        return self.blob.tell()

    def do_blen(self):
        return len(self.blob)

    def do_bget(self, i):
        return self.blob[int(i)]

    def do_bslice(self, start, stop, *step):
        s = slice(None if start == '' else int(start),
                  None if stop == '' else int(stop),
                  int(step[0]) if step else None)
        return self.blob[s]

    def do_bset(self, i, v):
        self.blob[int(i)] = lit(v)
        return ''

    def do_bsetslice(self, start, stop, step, v):
        s = slice(None if start == '' else int(start),
                  None if stop == '' else int(stop), int(step))
        self.blob[s] = lit(v)
        return ''

    def do_bclose(self):
        self.blob.close()
        return ''

    def do_bwith(self):
        with self.blob as b:
            b.read(1)
        return ''

    # -- the rest of Connection --

    def do_dump(self):
        return '\n'.join(self.con.iterdump())

    def do_backup(self, pages, *opts):
        target = sqlite3.connect(':memory:')
        steps = []

        def progress(status, remaining, total):
            steps.append('%d %d %d' % (status, remaining, total))
        kw = {'pages': int(pages)}
        if 'progress' in opts:
            kw['progress'] = progress
        if 'name' in [o.partition('=')[0] for o in opts]:
            kw['name'] = [o.partition('=')[2] for o in opts
                          if o.startswith('name=')][0]
        try:
            self.con.backup(target, **kw)
            return '\n'.join(steps + list(target.iterdump()))
        finally:
            target.close()

    def do_backupself(self):
        self.con.backup(self.con)
        return ''

    def do_backupclosed(self):
        target = sqlite3.connect(':memory:')
        target.close()
        self.con.backup(target)
        return ''

    def do_serialize(self, *name):
        data = self.con.serialize(name=name[0]) if name else \
            self.con.serialize()
        self.data = data
        return '%d bytes, header %r' % (len(data), data[:16])

    def do_deserialize(self, *opt):
        if opt and opt[0] == 'bad':
            self.con.deserialize(b'not a database' * 10)
        else:
            self.con.deserialize(self.data)
        return ''

    def do_limit(self, cat, *v):
        if v:
            return self.con.setlimit(int(cat), int(v[0]))
        return self.con.getlimit(int(cat))

    def do_config(self, op, *v):
        if v:
            self.con.setconfig(int(op), v[0] == '1')
            return ''
        return self.con.getconfig(int(op))

    def do_with(self, sql, *fail):
        try:
            with self.con:
                self.con.execute(sql)
                if fail:
                    raise Raise('in with')
        except Raise:
            return 'raised'
        return ''

    def do_const(self, name):
        return getattr(sqlite3, name)

    def do_dateticks(self):
        return [type(sqlite3.DateFromTicks(0)).__name__,
                type(sqlite3.TimestampFromTicks(0)).__name__,
                type(sqlite3.TimeFromTicks(0)).__name__]

    def close(self):
        self.drop()


SCRIPTS = r'''
= the module
complete|select 1;
complete|select 1
complete|select 'a;
complete|create trigger t after insert on x begin select 1; end;
complete|
const|PARSE_DECLTYPES
const|PARSE_COLNAMES
const|LEGACY_TRANSACTION_CONTROL
const|paramstyle
const|apilevel
const|SQLITE_OK
const|SQLITE_DENY
const|SQLITE_IGNORE
const|SQLITE_READ
const|SQLITE_SELECT
const|SQLITE_INSERT
const|SQLITE_LIMIT_LENGTH
const|SQLITE_LIMIT_VARIABLE_NUMBER
const|SQLITE_CONSTRAINT_UNIQUE
const|SQLITE_IOERR_READ
const|SQLITE_DBCONFIG_ENABLE_FKEY
const|SQLITE_DBCONFIG_DEFENSIVE
dateticks

= connect: errors
connect|iso='BOGUS'
connect|iso=1
connect|ac=2
connect|ac=None
connect|db=nodir/x.db
connect|db=:memory:|iso=None
iso
connect|iso='deferred'
iso
connect|iso='Immediate'
iso
connect|iso='EXCLUSIVE'
iso
connect|ac=True
ac
connect|ac=False
ac
intrans
connect
ac
iso
iso|'DEFERRED'
iso
iso|'x'
iso|5
iso|None
iso
ac|True
ac
ac|3
end

= cursor: a table, types and description
connect
state
desc
exec|create table t (id integer primary key, name text, val real, data blob)
state
desc
one
exec|insert into t values (?, ?, ?, ?)|(1, 'a', 1.5, b'\\x00\\xff')
state
exec|insert into t values (?, ?, ?, ?)|[2, None, None, None]
state
exec|insert into t (name) values (?)|('ü€😀',)
state
exec|select * from t order by id
desc
descfull
state
one
one
one
one
one
state
q|select 1, 1.0, 'x', x'00', null, 2.5e300, -0.0, 9223372036854775807
q|select ?|(9223372036854775807,)
q|select ?|(-9223372036854775808,)
q|select ?|(9223372036854775808,)
q|select ?|(-9223372036854775809,)
q|select ?|(True,)
q|select ?|(False,)
q|select ?, ?|(bytearray(b'ab'), b'')
q|select ?|('',)
q|select typeof(?), typeof(?), typeof(?)|(1, 1.0, 'a')
q|select ?|(1e400,)
q|select ?|([1],)
q|select ?|(Plain(),)
q|select ?|((1, 2),)
q|select ?|({'a': 1},)
q|select :a, :b|{'a': 1, 'b': 'two'}
q|select :a|{'b': 1}
q|select :a, ?|{'a': 1}
q|select ?|{'a': 1}
q|select ?, ?|(1,)
q|select ?|(1, 2)
q|select ?|1
q|select ?|None
q|select ?|'a'
q|select ?, ?|'ab'
q|select ?|b'a'
q|select :a|(1,)
q|select $a, @b|{'a': 1, 'b': 2}
q|select 'a' as "x [int]", 2 as y
desc
q|select 1 as "", 2 as "a b"
desc
q|select "x
q|select 1; select 2
q|select 1; -- comment
q|select 1; /* comment */
q|select 1 /* comment
q|select 1; x
q|select 1 -- c
q|
desc
q|
q|-- nothing
q|select ?|('a\\x00b',)
q|select length(?)|('a\\x00b',)
q|select 'a' \p\p x'00' \p\p 'b'
q|select cast(x'ff' as text)
q|select x'c3' \p\p 'a'
q|select 'a'
exec|select '\x00'
exec|nonsense
exec|select * from nope
exec|insert into t values (1, 'dup', 0, null)
state
end

= cursor: fetchmany, iteration and arraysize
connect
script|create table n (v); insert into n values (1); insert into n values (2); insert into n values (3); insert into n values (4); insert into n values (5);
exec|select v from n order by v
many_
many_|2
arraysize|3
many_
many_
many_
exec|select v from n order by v
all
all
one
exec|select v from n order by v
next
next
many_|0
many_|-1
next
next
next
next
exec|select v from n where v > 10
all
next
exec|select v from n order by v
cursor
next
exec|select v from n order by v
curclose
next
all
exec|select 1
curclose
state
end

= cursor: DML rowcount and lastrowid
connect
exec|create table r (id integer primary key, v)
exec|insert into r (v) values (1)
state
exec|insert into r (v) values (2), (3), (4)
state
exec|update r set v = v + 1
state
exec|update r set v = 0 where v > 100
state
exec|delete from r where id < 3
state
exec|select * from r
state
exec|replace into r (id, v) values (3, 'x')
state
exec|  /* c */ -- d
  insert into r (v) values (5)
state
exec|with x as (select 1) insert into r (v) select * from x
state
exec|insert into r (v) values (6) returning id
state
one
state
one
state
exec|delete from r
state
many|insert into r (v) values (?)|[(1,), (2,), (3,)]
state
many|insert into r (v) values (?)|[]
state
many|insert into r (v) values (:v)|[{'v': 1}, {'v': 2}]
state
many|select ?|[(1,)]
many|insert into r (v) values (?)|5
many|insert into r (v) values (?)|[(1,), 2]
many|insert into r (v) values (?)|[(1, 2)]
many|insert into r (v) values (?)|['a', 'b']
state
q|select count(*) from r
many|insert into r (id, v) values (?, ?)|[(100, 1), (100, 2)]
state
q|select count(*) from r where id = 100
many|update r set v = ? where id = ?|[(7, 100), (8, 101)]
state
end

= executescript
connect
script|create table s (a); insert into s values (1);
q|select * from s
script|insert into s values (2); bogus; insert into s values (3);
q|select * from s
script|
script|select 1
script|insert into s values ('\x00')
script|   ;  ; select 2;;
cscript|select 3
desc
state
exec|insert into s values (9)
intrans
script|select 1
intrans
q|select count(*) from s
script|begin; insert into s values (10);
intrans
commit
intrans
end

= transactions: the legacy isolation level
connect
exec|create table x (v)
intrans
exec|insert into x values (1)
intrans
rollback
intrans
q|select count(*) from x
exec|insert into x values (1)
commit
intrans
q|select count(*) from x
exec|select * from x
intrans
exec|update x set v = 2
intrans
iso|None
intrans
exec|insert into x values (3)
intrans
iso|'IMMEDIATE'
exec|insert into x values (4)
intrans
iso|''
intrans
rollback
q|select count(*) from x
exec|begin
intrans
exec|begin
commit
commit
rollback
exec|create table y (v)
intrans
end

= transactions: autocommit
connect|ac=False
intrans
exec|create table x (v)
intrans
rollback
intrans
q|select count(*) from sqlite_master
exec|create table x (v)
exec|insert into x values (1)
commit
intrans
q|select * from x
ac|True
intrans
exec|insert into x values (2)
intrans
rollback
q|select count(*) from x
ac|False
intrans
exec|insert into x values (3)
close
connect|ac=True
exec|create table x (v)
exec|insert into x values (1)
intrans
commit
rollback
exec|begin
intrans
commit
intrans
exec|rollback
ac|-1
ac
end

= transactions: a file
connect|db=t1.db
exec|create table f (v)
exec|insert into f values (1)
commit
exec|insert into f values (2)
close
connect|db=t1.db
q|select * from f
close
connect|db=t1.db|timeout=0
exec|insert into f values (3)
q|select * from f
end

= Connection: execute, executemany, executescript, with
connect
cexec|create table c (v unique)
cexec|insert into c values (?)|(1,)
state
cmany|insert into c values (?)|[(2,), (3,)]
state
cexec|select * from c order by v
all
cscript|insert into c values (4)
q|select count(*) from c
with|insert into c values (5)
intrans
q|select count(*) from c
with|insert into c values (6)|fail
intrans
q|select count(*) from c
with|insert into c values (1)
intrans
q|select count(*) from c
close
cexec|select 1
with|select 1
end

= Connection: closed and errors
connect
close
close
exec|select 1
one
commit
rollback
cursor
intrans
iso
func|f|1|add
state
connect
curclose
exec|select 1
curclose
connect
other|select 1
connect|same=0
other|select 1
end

= rows: Row
connect
rowfactory|row
exec|select 1 as a, 'x' as "B", null as c
one
keys
item|0
item|-1
item|3
item|-4
item|a
item|A
item|b
item|z
item|1.5
rowlen
rowtuple
roweq|select 1 as a, 'x' as "B", null as c
roweq|select 1 as a, 'x' as "b", null as c
roweq|select 1 as a, 'y' as "B", null as c
exec|select 1 as "Ä"
one
item|ä
item|Ä
exec|select 1 as x, 2 as x
one
item|x
rowfactory|dict
q|select 1 as a, 2 as b
rowfactory|first
q|select 1, 2 union select 3, 4
rowfactory|none
q|select 1
currowfactory|first
q|select 5, 6
end

= text_factory
connect
exec|create table tf (v)
exec|insert into tf values (?)|('ab€',)
exec|insert into tf values (cast(x'61ff62' as text))
textfactory|bytes
q|select v from tf
textfactory|bytearray
q|select v from tf
textfactory|upper
q|select v from tf
textfactory|str
q|select v from tf where rowid = 1
q|select v from tf where rowid = 2
q|select v as "a long column name" from tf where rowid = 2
q|select 'x' \p\p cast(x'80' as text) \p\p '????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????'
end

= dbapi2: dates and the deprecated converters
connect|detect=1
exec|create table d (d date, ts timestamp)
exec|insert into d values (?, ?)|(date(2020, 1, 2), datetime(2020, 1, 2, 3, 4, 5, 6))
exec|insert into d values (?, ?)|(date(1, 1, 1), datetime(2020, 1, 2, 3, 4))
exec|insert into d values (?, ?)|('2020-01-02', '2020-01-02 03:04:05.1')
q|select * from d
exec|insert into d values (?, ?)|('2020-1-2x', '2020-01-02 03:04')
q|select * from d where rowid = 4
exec|update d set ts = 'now' where rowid = 4
q|select ts from d where rowid = 4
q|select d, ts from d where rowid = 1
end

= functions
connect
func|myadd|-1|add
q|select myadd(1, 2, 3), myadd(), myadd(1.5, 1)
q|select myadd('a')
tb|1
q|select myadd('a')
tb|0
func|echo|1|echo
q|select echo(1), echo(1.5), echo('x'), echo(x'00'), echo(null)
q|select echo(1, 2)
func|types|-1|types
q|select types(1, 1.5, 'x', x'00', null)
func|myraise|0|raise
q|select myraise()
tb|1
q|select myraise()
tb|0
func|list|0|list
q|select list()
tb|1
q|select list()
tb|0
func|big|0|big
q|select big()
func|concat|2|concat
q|select concat('a', 'b')
func|blob|-1|blob
q|select blob(1, 2)
func|float|0|float
func|none|0|none
func|bool|0|bool
q|select float(), none(), bool()
func|det|1|echo|det
q|select det(1)
func|myadd|-2|add
func|myadd|1001|add
func|echo|1|None
q|select echo(1)
exec|create table ft (v)
exec|insert into ft values (myraise())
state
q|select count(*) from ft
end

= aggregates
connect
script|create table a (v); insert into a values (1); insert into a values (2); insert into a values (3);
agg|mysum|1|sum
q|select mysum(v) from a
q|select mysum(v) from a where v > 10
q|select mysum('x') from a
agg|nostep|1|nostep
q|select nostep(v) from a
agg|nofinal|1|nofinal
q|select nofinal(v) from a
agg|stepraise|1|stepraise
q|select stepraise(v) from a
agg|finalraise|1|finalraise
q|select finalraise(v) from a
agg|initraise|1|initraise
q|select initraise(v) from a
agg|finalbad|1|finalbad
q|select finalbad(v) from a
tb|1
q|select stepraise(v) from a
q|select finalraise(v) from a
q|select nostep(v) from a
tb|0
agg|mysum|-2|sum
end

= window functions
connect
script|create table w (x, y); insert into w values ('a', 4); insert into w values ('b', 5); insert into w values ('c', 3); insert into w values ('d', 8); insert into w values ('e', 1);
window|sumint|1|window
q|select x, sumint(y) over (order by x rows between 1 preceding and 1 following) from w order by x
q|select sumint(y) from w
window|noinv|1|noinverse
q|select x, noinv(y) over (order by x rows between 1 preceding and 1 following) from w order by x
window|vraise|1|valueraise
q|select x, vraise(y) over (order by x rows between 1 preceding and 1 following) from w order by x
window|sumint|1|None
q|select sumint(y) from w
window|bad|-2|window
end

= collations
connect
script|create table co (v); insert into co values ('b'); insert into co values ('a'); insert into co values ('cc'); insert into co values ('c');
coll|rev|rev
q|select v from co order by v collate rev
coll|LEN|len
q|select v from co order by v collate len, v
coll|raise|raise
q|select v from co order by v collate raise
coll|big|big
q|select v from co order by v collate big
coll|str|str
q|select v from co order by v collate str
coll|rev|None
q|select v from co order by v collate rev
coll|ü|rev
q|select v from co order by v collate "ü"
end

= authorizer
connect
script|create table au (a, secret); insert into au values (1, 2);
auth|secret
q|select a from au
q|select secret from au
q|select * from au
auth|ignore
q|select a, secret from au
auth|log
q|select a from au
log
auth|raise
q|select 1
tb|1
q|select 1
tb|0
auth|bad
q|select 1
auth|big
q|select 1
auth|deny
q|select 1
auth|None
q|select secret from au
end

= progress handler
connect
progress|count|1
q|select 1
logcount
progress|abort|1
q|select 1
q|with recursive c(x) as (select 1 union all select x + 1 from c limit 10) select count(*) from c
progress|raise|1
q|select 1
tb|1
q|select 1
tb|0
progress|None|1
q|select 1
progress|abort|0
q|select 1
end

= trace callback
connect
trace|log
exec|create table tr (v)
exec|insert into tr values (?)|(1,)
exec|insert into tr values (?)|('a''b',)
script|select 1; select 2;
log
trace|raise
q|select 1
tb|1
q|select 1
tb|0
trace|None
q|select 1
log
end

= blobs
connect
exec|create table b (id integer primary key, data blob)
exec|insert into b values (1, ?)|(b'0123456789',)
exec|insert into b values (2, 'text')
commit
blob|b|data|1
blen
bread|3
btell
bread
btell
bread
bseek|0
bread|-1
bseek|2
bread|2
bseek|-2|2
bread
bseek|-1|1
bread
bseek|0|3
bseek|11
bseek|-1
bseek|2147483647|1
bseek|0
bwrite|b'ab'
btell
bwrite|b'0123456789'
bwrite|b'cd'
bseek|0
bread
bget|0
bget|-1
bget|10
bget|-11
bslice|1|4
bslice||
bslice|||2
bslice|||-1
bslice|8|2|-2
bslice|5|1
bslice|-3|
bslice|0|10|0
bset|0|0x41
bset|-1|66
bset|0|256
bset|0|-1
bset|10|1
bset|0|b'a'
bsetslice|0|2|1|b'xy'
bsetslice|0|6|2|b'123'
bsetslice|9|0|-3|b'zzz'
bsetslice|0|2|1|b'x'
bsetslice|5|5|1|b''
bseek|0
bread
bwith
bread
bclose
bclose
bread
blob|b|data|1|1
bwrite|b'x'
bclose
blob|b|data|2
bread
bclose
blob|b|data|9
blob|b|nope|1
blob|nope|data|1
blob|b|data|1
close
bread
end

= iterdump
connect
script|create table d1 (a integer primary key autoincrement, b text, "q""c" blob); insert into d1 (b, "q""c") values ('it''s', x'00ff'); insert into d1 (b) values (null); create index i1 on d1 (b); create view v1 as select * from d1; create trigger tr1 after insert on d1 begin select 1; end; create table "x""y" (z); insert into "x""y" values (1.5);
dump
script|create table st (a); create index sti on st (a); insert into st values (1); analyze;
dump
connect
dump
end

= backup
connect
script|create table bk (v); insert into bk values (1); insert into bk values (2);
backup|-1
backup|1|progress
backup|0|progress
backup|-1|name=nope
backupself
backupclosed
end

= serialize and deserialize
connect
script|create table se (v); insert into se values (42);
serialize
connect
deserialize
q|select * from se
deserialize|bad
q|select * from se
serialize|nope
end

= limits and config
connect
limit|0
limit|0|1000
limit|0
q|select length(?)|('x' * 10,)
q|select ?|('x' * 1001,)
limit|0|-1
limit|99
limit|-1
limit|99|1
config|1002
config|1002|1
config|1002
config|1002|0
config|1002
config|9999
config|9999|1
connect
limit|1|10
exec|select 12345678901
end

= interrupt
connect
interrupt
q|select 1
end
= adapters and converters
connect|db=conv.db|detect=1
adapter|Point|point
q|select ?|(Point(1, 2),)
adapt|Point(3, 4)
adapt|Conf(5)
adapt|Conf(None)
adapt|Plain()
adapt|Plain()|7
adapt|1
adapt|'a'
q|select ?|(Conf('c'),)
q|select ?|(Conf([1]),)
q|select ?|(Conf(None),)
converter|point|point
converter|Upper|upper
converters
exec|create table p (a point, b upper, c Point(10), d point not null, e text)
exec|insert into p values (?, ?, ?, ?, ?)|(Point(1, 2), 'x', Point(3, 4), Point(5, 6), 'y')
q|select * from p
exec|insert into p values (null, null, null, null, null)
q|select * from p where a is null
q|select a as "a [upper]", b from p where a is not null
commit
connect|db=conv.db|detect=2
q|select a as "a [upper]", b, a "x [point]" from p
q|select a as "a [upper]" from p
q|select 'a' as "a [nope]"
q|select 'a' as "a ["
q|select 'a' as "a [upper] [point]"
q|select 'a' as "a [upper"
desc
connect|db=conv.db|detect=3
q|select a, a as "a [upper]" from p
converter|bad|raise
q|select 'x' as "a [bad]"
converter|len|len
q|select 'xyz' as "a [len]", x'00' as "b [len]", 5 as "c [len]", 1.5 as "d [len]"
adapter|int|int
q|select ?, ?|(5, True)
adapter|str|str
q|select ?|('abc',)
adapter|Plain|raise
q|select ?|(Plain(),)
adapt|5
end

= statements and audit events
audit|sqlite3.
connect
loadable|1
loadable|0
extension|nothing-here
audited
audit|sqlite3.
veto|sqlite3.connect
connect
veto|sqlite3.connect/handle
connect
audited
connect
audit|sqlite3.
veto|sqlite3.enable_load_extension
loadable|1
veto|sqlite3.load_extension
extension|nothing-here
audited
connect
statement|select 1
statement|select
statement|select 1; select 2
statement|select 1; -- more
statement|
statement|insert into nothing values(1)
close
statement|select 1
loadable|1
extension|nothing-here
connect
maker|:memory:|1.5|1
maker|:memory:|0|0|'DEFERRED'
maker|:memory:|0|0|'WRONG'
end

'''


if __name__ == '__main__':
    netscript.generate('Sqlite3', Runner(), SCRIPTS)
