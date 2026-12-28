# Cases for test_PyLibSqlite3.pas; see src/pylib_goldens.py.
import sqlite3
def e(f, *a, **k):
    try: return f(*a, **k)
    except Exception as x: return type(x).__name__ + ': ' + str(x)
con = sqlite3.connect(":memory:")
cur = con.cursor()
print(cur.description, cur.lastrowid, cur.rowcount, cur.arraysize, con.in_transaction, repr(con.isolation_level))
cur.execute("create table t(id integer primary key, name text, v, b blob)")
r = cur.execute("insert into t(name, v, b) values(?, ?, ?)", ("Zoë", 2.5, b"\0\xff"))
print(r is cur, cur.lastrowid, cur.rowcount, con.in_transaction, con.total_changes)
cur.executemany("insert into t(name, v) values(?, ?)", [("a", 1), ("b", None), ("c", 2**62)])
con.executemany("insert into t(name, v) values(:n, :v)", ({"n": "d%d" % i, "v": i} for i in range(2)))
con.commit()
print(con.in_transaction, cur.rowcount)
print(con.execute("select * from t order by id").fetchall())
c = con.execute("select id, name as Who from t order by id")
print(c.description, c.fetchone(), c.fetchmany(2), next(c), [r for r in c], c.fetchone())
print(con.execute("select name from t where id = :id", {"id": 1, "x": 5}).fetchone())
con.row_factory = sqlite3.Row
r = con.execute("select id, name, v from t").fetchone()
print(r["ID"], r[1], r[-1], len(r), r.keys(), tuple(r), r[0:2], e(lambda: r["q"]), e(lambda: r[9]), isinstance(r, sqlite3.Row), type(r).__name__)
r2 = con.execute("select id, name, v from t").fetchone()
print(r == r2, r != r2, dict(zip(r.keys(), r))["name"], [x for x in r])
con.row_factory = lambda cu, row: {d[0]: v for d, v in zip(cu.description, row)}["name"]
print(con.execute("select name from t").fetchmany(3))
con.row_factory = None
con.text_factory = bytes; print(con.execute("select name from t").fetchone())
con.text_factory = lambda b: b.decode() + "!"; print(con.execute("select name from t").fetchone())
con.text_factory = str
con.create_function("twice", 1, lambda x: x * 2, deterministic=True)
print(con.execute("select twice(21), twice('ab'), twice(x'01')").fetchone())
con.create_function("bad", 0, lambda: 1 / 0)
print(e(con.execute, "select bad()"))
class Sum:
    def __init__(self): self.n = 0
    def step(self, *a): self.n += sum(x for x in a if x is not None)
    def finalize(self): return self.n
con.create_aggregate("mysum", -1, Sum)
print(con.execute("select mysum(id, 1) from t").fetchone())
class NoStep: pass
con.create_aggregate("nostep", 1, NoStep); print(e(con.execute, "select nostep(id) from t"))
class W:
    def __init__(self): self.n = 0
    def step(self, v): self.n += v
    def inverse(self, v): self.n -= v
    def value(self): return self.n
    def finalize(self): return self.n
con.create_window_function("w", 1, W)
print(con.execute("select w(id) over (order by id rows between 1 preceding and current row) from t").fetchall())
con.create_collation("rev", lambda a, b: (a < b) - (a > b))
print(con.execute("select name from t order by name collate rev").fetchall())
print(e(con.execute, "select * from nothing"), '|', e(con.execute, "insert into t(id) values(1)"), '|', e(con.execute, "select ?", (1, 2)), '|', e(con.execute, "select ?", 5))
print(e(con.execute, "select ?", (object,)), '|', e(con.execute, "select 1; select 2"), '|', e(con.execute, "select ?", (2**70,)), '|', e(con.execute, 5), '|', e(con.execute, "select :a", {}))
try: con.execute("insert into t(id) values(1)")
except sqlite3.IntegrityError as x: print(x.sqlite_errorcode, x.sqlite_errorname, isinstance(x, sqlite3.DatabaseError), x.args)
con.rollback()
try:
    with con:
        con.execute("insert into t(name) values('gone')"); 1 / 0
except ZeroDivisionError: print("rolled back", con.execute("select count(*) from t").fetchone())
with con: con.execute("insert into t(name) values('kept')")
print(con.execute("select count(*) from t").fetchone(), con.in_transaction)
class P:
    def __init__(self, x, y): self.x, self.y = x, y
    def __conform__(self, proto):
        if proto is sqlite3.PrepareProtocol: return "%d;%d" % (self.x, self.y)
class Q(P): __conform__ = None
print(con.execute("select ?", (P(1, 2),)).fetchone())
class R: pass
sqlite3.register_adapter(R, lambda r: "an R"); print(con.execute("select ?, :1", (R(), 3)).fetchone() if 0 else con.execute("select ?", (R(),)).fetchone())
sqlite3.register_converter("point", lambda b: [int(x) for x in b.split(b";")])
d = sqlite3.connect(":memory:", detect_types=sqlite3.PARSE_DECLTYPES | sqlite3.PARSE_COLNAMES)
d.execute("create table p(q point, n int)"); d.execute("insert into p values(?, ?)", (P(3, 4), 5))
print(d.execute("select q, n, '7;8' as 'z [point]' from p").fetchall())
print(list(d.iterdump()))
d.commit(); con.backup(d); print(d.execute("select count(*) from t").fetchone())
s = d.serialize(); f = sqlite3.connect(":memory:"); f.deserialize(s); print(len(s) > 1000, f.execute("select max(id) from t").fetchone())
print(con.execute("select ?, ?, ?, ?", (True, bytearray(b"x"), sqlite3.Binary(b"yz"), None)).fetchone())
con.execute("update t set b = zeroblob(5) where id = 2")
with con.blobopen("t", "b", 2) as b:
    b.write(b"abc"); b[4] = 33; b.seek(1); print(b.read(2), b.tell(), len(b), b[0], b[1:3], e(lambda: b[9]))
log = []; con.set_trace_callback(log.append); con.execute("select 1"); con.set_trace_callback(None); con.execute("select 2"); print(log)
con.set_authorizer(lambda *a: sqlite3.SQLITE_DENY if a[0] == sqlite3.SQLITE_READ else sqlite3.SQLITE_OK); print(e(con.execute, "select v from t")); con.set_authorizer(None)
con.set_progress_handler(lambda: 1, 1); print(e(con.execute, "select count(*) from t a, t b")); con.set_progress_handler(None, 0)
con.executescript("create table s(x); insert into s values(1); insert into s values(2);"); print(con.execute("select sum(x) from s").fetchone())
print(sqlite3.complete_statement("select 1;"), sqlite3.complete_statement("select 1"), con.getlimit(sqlite3.SQLITE_LIMIT_VARIABLE_NUMBER) > 0)
con.isolation_level = None; con.execute("delete from s"); print(con.in_transaction, con.isolation_level)
cu = con.cursor(); cu.arraysize = 2; cu.execute("select id from t"); print(cu.fetchmany(), cu.connection is con); cu.close(); print(e(cu.fetchone))
con.close(); print(e(con.execute, "select 1"), '|', e(con.cursor))
print(sqlite3.apilevel, sqlite3.paramstyle, sqlite3.SQLITE_CONSTRAINT, sqlite3.sqlite_version.count("."), len(sqlite3.sqlite_version_info))
print(type(con).__name__, isinstance(con, sqlite3.Connection), type(cur).__name__, sqlite3.Cursor(d).execute("select 5").fetchone())
