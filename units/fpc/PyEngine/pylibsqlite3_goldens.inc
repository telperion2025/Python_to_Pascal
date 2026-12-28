{ Made by src/pylib_goldens.py from src/pylib_cases/sqlite3.py: do not
  edit. }

const
  cCases: array[0..72] of record
    Code, Prints: string;
  end = (
    (Code: 'import sqlite3';
    Prints: ''),
    (Code: 'def e(f, *a, **k):'#10'    try: return f(*a, **k)'#10 +
      '    except Exception as x: return type(x).__name__ + '': ''' +
      ' + str(x)';
    Prints: ''),
    (Code: 'con = sqlite3.connect(":memory:")';
    Prints: ''),
    (Code: 'cur = con.cursor()';
    Prints: ''),
    (Code: 'print(cur.description, cur.lastrowid, cur.rowcount, cur.ar' +
      'raysize, con.in_transaction, repr(con.isolation_level))';
    Prints: 'None None -1 1 False '''''#10),
    (Code: 'cur.execute("create table t(id integer primary key, name t' +
      'ext, v, b blob)")';
    Prints: ''),
    (Code: 'r = cur.execute("insert into t(name, v, b) values(?, ?, ?)' +
      '", ("Zo'#195#171'", 2.5, b"\0\xff"))';
    Prints: ''),
    (Code: 'print(r is cur, cur.lastrowid, cur.rowcount, con.in_transa' +
      'ction, con.total_changes)';
    Prints: 'True 1 1 True 1'#10),
    (Code: 'cur.executemany("insert into t(name, v) values(?, ?)", [("' +
      'a", 1), ("b", None), ("c", 2**62)])';
    Prints: ''),
    (Code: 'con.executemany("insert into t(name, v) values(:n, :v)", (' +
      '{"n": "d%d" % i, "v": i} for i in range(2)))';
    Prints: ''),
    (Code: 'con.commit()';
    Prints: ''),
    (Code: 'print(con.in_transaction, cur.rowcount)';
    Prints: 'False 3'#10),
    (Code: 'print(con.execute("select * from t order by id").fetchall(' +
      '))';
    Prints: '[(1, ''Zo'#195#171 +
      ''', 2.5, b''\x00\xff''), (2, ''a'', 1, None), (3, ''b'', N' +
      'one, None), (4, ''c'', 4611686018427387904, None), (5, ''d' +
      '0'', 0, None), (6, ''d1'', 1, None)]'#10),
    (Code: 'c = con.execute("select id, name as Who from t order by id' +
      '")';
    Prints: ''),
    (Code: 'print(c.description, c.fetchone(), c.fetchmany(2), next(c)' +
      ', [r for r in c], c.fetchone())';
    Prints: '((''id'', None, None, None, None, None, None), (''Who'', N' +
      'one, None, None, None, None, None)) (1, ''Zo'#195#171 +
      ''') [(2, ''a''), (3, ''b'')] (4, ''c'') [(5, ''d0''), (6, ' +
      '''d1'')] None'#10),
    (Code: 'print(con.execute("select name from t where id = :id", {"i' +
      'd": 1, "x": 5}).fetchone())';
    Prints: '(''Zo'#195#171''',)'#10),
    (Code: 'con.row_factory = sqlite3.Row';
    Prints: ''),
    (Code: 'r = con.execute("select id, name, v from t").fetchone()';
    Prints: ''),
    (Code: 'print(r["ID"], r[1], r[-1], len(r), r.keys(), tuple(r), r[' +
      '0:2], e(lambda: r["q"]), e(lambda: r[9]), isinstance(r, sq' +
      'lite3.Row), type(r).__name__)';
    Prints: '1 Zo'#195#171' 2.5 3 [''id'', ''name'', ''v''] (1, ''Zo'#195 +
      #171''', 2.5) (1, ''Zo'#195#171 +
      ''') IndexError: No item with that key IndexError: tuple in' +
      'dex out of range True Row'#10),
    (Code: 'r2 = con.execute("select id, name, v from t").fetchone()';
    Prints: ''),
    (Code: 'print(r == r2, r != r2, dict(zip(r.keys(), r))["name"], [x' +
      ' for x in r])';
    Prints: 'True False Zo'#195#171' [1, ''Zo'#195#171''', 2.5]'#10),
    (Code: 'con.row_factory = lambda cu, row: {d[0]: v for d, v in zip' +
      '(cu.description, row)}["name"]';
    Prints: ''),
    (Code: 'print(con.execute("select name from t").fetchmany(3))';
    Prints: '[''Zo'#195#171''', ''a'', ''b'']'#10),
    (Code: 'con.row_factory = None';
    Prints: ''),
    (Code: 'con.text_factory = bytes; print(con.execute("select name f' +
      'rom t").fetchone())';
    Prints: '(b''Zo\xc3\xab'',)'#10),
    (Code: 'con.text_factory = lambda b: b.decode() + "!"; print(con.e' +
      'xecute("select name from t").fetchone())';
    Prints: '(''Zo'#195#171'!'',)'#10),
    (Code: 'con.text_factory = str';
    Prints: ''),
    (Code: 'con.create_function("twice", 1, lambda x: x * 2, determini' +
      'stic=True)';
    Prints: ''),
    (Code: 'print(con.execute("select twice(21), twice(''ab''), twice(' +
      'x''01'')").fetchone())';
    Prints: '(42, ''abab'', b''\x01\x01'')'#10),
    (Code: 'con.create_function("bad", 0, lambda: 1 / 0)';
    Prints: ''),
    (Code: 'print(e(con.execute, "select bad()"))';
    Prints: 'OperationalError: user-defined function raised exception'#10),
    (Code: 'class Sum:'#10'    def __init__(self): self.n = 0'#10 +
      '    def step(self, *a): self.n += sum(x for x in a if x is' +
      ' not None)'#10'    def finalize(self): return self.n';
    Prints: ''),
    (Code: 'con.create_aggregate("mysum", -1, Sum)';
    Prints: ''),
    (Code: 'print(con.execute("select mysum(id, 1) from t").fetchone()' +
      ')';
    Prints: '(27,)'#10),
    (Code: 'class NoStep: pass';
    Prints: ''),
    (Code: 'con.create_aggregate("nostep", 1, NoStep); print(e(con.exe' +
      'cute, "select nostep(id) from t"))';
    Prints: 'OperationalError: user-defined aggregate''s ''step'' metho' +
      'd not defined'#10),
    (Code: 'class W:'#10'    def __init__(self): self.n = 0'#10 +
      '    def step(self, v): self.n += v'#10 +
      '    def inverse(self, v): self.n -= v'#10 +
      '    def value(self): return self.n'#10 +
      '    def finalize(self): return self.n';
    Prints: ''),
    (Code: 'con.create_window_function("w", 1, W)';
    Prints: ''),
    (Code: 'print(con.execute("select w(id) over (order by id rows bet' +
      'ween 1 preceding and current row) from t").fetchall())';
    Prints: '[(1,), (3,), (5,), (7,), (9,), (11,)]'#10),
    (Code: 'con.create_collation("rev", lambda a, b: (a < b) - (a > b)' +
      ')';
    Prints: ''),
    (Code: 'print(con.execute("select name from t order by name collat' +
      'e rev").fetchall())';
    Prints: '[(''d1'',), (''d0'',), (''c'',), (''b'',), (''a'',), (''Zo' +
      #195#171''',)]'#10),
    (Code: 'print(e(con.execute, "select * from nothing"), ''|'', e(co' +
      'n.execute, "insert into t(id) values(1)"), ''|'', e(con.ex' +
      'ecute, "select ?", (1, 2)), ''|'', e(con.execute, "select ' +
      '?", 5))';
    Prints: 'OperationalError: near "nothing": syntax error | Integrity' +
      'Error: UNIQUE constraint failed: t.id | ProgrammingError: ' +
      'Incorrect number of bindings supplied. The current stateme' +
      'nt uses 1, and there are 2 supplied. | ProgrammingError: p' +
      'arameters are of unsupported type'#10),
    (Code: 'print(e(con.execute, "select ?", (object,)), ''|'', e(con.' +
      'execute, "select 1; select 2"), ''|'', e(con.execute, "sel' +
      'ect ?", (2**70,)), ''|'', e(con.execute, 5), ''|'', e(con.' +
      'execute, "select :a", {}))';
    Prints: 'ProgrammingError: Error binding parameter 1: type ''type''' +
      ' is not supported | ProgrammingError: You can only execute' +
      ' one statement at a time. | OverflowError: Python int too ' +
      'large to convert to SQLite INTEGER | TypeError: execute() ' +
      'argument 1 must be str, not int | ProgrammingError: You di' +
      'd not supply a value for binding parameter :a.'#10),
    (Code: 'try: con.execute("insert into t(id) values(1)")'#10 +
      'except sqlite3.IntegrityError as x: print(x.sqlite_errorco' +
      'de, x.sqlite_errorname, isinstance(x, sqlite3.DatabaseErro' +
      'r), x.args)';
    Prints: '1555 SQLITE_CONSTRAINT_PRIMARYKEY True (''UNIQUE constrain' +
      't failed: t.id'',)'#10),
    (Code: 'con.rollback()';
    Prints: ''),
    (Code: 'try:'#10'    with con:'#10 +
      '        con.execute("insert into t(name) values(''gone'')"' +
      '); 1 / 0'#10 +
      'except ZeroDivisionError: print("rolled back", con.execute' +
      '("select count(*) from t").fetchone())';
    Prints: 'rolled back (6,)'#10),
    (Code: 'with con: con.execute("insert into t(name) values(''kept''' +
      ')")';
    Prints: ''),
    (Code: 'print(con.execute("select count(*) from t").fetchone(), co' +
      'n.in_transaction)';
    Prints: '(7,) False'#10),
    (Code: 'class P:'#10 +
      '    def __init__(self, x, y): self.x, self.y = x, y'#10 +
      '    def __conform__(self, proto):'#10 +
      '        if proto is sqlite3.PrepareProtocol: return "%d;%d' +
      '" % (self.x, self.y)';
    Prints: ''),
    (Code: 'class Q(P): __conform__ = None';
    Prints: ''),
    (Code: 'print(con.execute("select ?", (P(1, 2),)).fetchone())';
    Prints: '(''1;2'',)'#10),
    (Code: 'class R: pass';
    Prints: ''),
    (Code: 'sqlite3.register_adapter(R, lambda r: "an R"); print(con.e' +
      'xecute("select ?, :1", (R(), 3)).fetchone() if 0 else con.' +
      'execute("select ?", (R(),)).fetchone())';
    Prints: '(''an R'',)'#10),
    (Code: 'sqlite3.register_converter("point", lambda b: [int(x) for ' +
      'x in b.split(b";")])';
    Prints: ''),
    (Code: 'd = sqlite3.connect(":memory:", detect_types=sqlite3.PARSE' +
      '_DECLTYPES | sqlite3.PARSE_COLNAMES)';
    Prints: ''),
    (Code: 'd.execute("create table p(q point, n int)"); d.execute("in' +
      'sert into p values(?, ?)", (P(3, 4), 5))';
    Prints: ''),
    (Code: 'print(d.execute("select q, n, ''7;8'' as ''z [point]'' fro' +
      'm p").fetchall())';
    Prints: '[([3, 4], 5, [7, 8])]'#10),
    (Code: 'print(list(d.iterdump()))';
    Prints: '[''BEGIN TRANSACTION;'', ''CREATE TABLE p(q point, n int);' +
      ''', ''INSERT INTO "p" VALUES(\''3;4\'',5);'', ''COMMIT;'']' +
      #10),
    (Code: 'd.commit(); con.backup(d); print(d.execute("select count(*' +
      ') from t").fetchone())';
    Prints: '(7,)'#10),
    (Code: 's = d.serialize(); f = sqlite3.connect(":memory:"); f.dese' +
      'rialize(s); print(len(s) > 1000, f.execute("select max(id)' +
      ' from t").fetchone())';
    Prints: 'True (7,)'#10),
    (Code: 'print(con.execute("select ?, ?, ?, ?", (True, bytearray(b"' +
      'x"), sqlite3.Binary(b"yz"), None)).fetchone())';
    Prints: '(1, b''x'', b''yz'', None)'#10),
    (Code: 'con.execute("update t set b = zeroblob(5) where id = 2")';
    Prints: ''),
    (Code: 'with con.blobopen("t", "b", 2) as b:'#10 +
      '    b.write(b"abc"); b[4] = 33; b.seek(1); print(b.read(2)' +
      ', b.tell(), len(b), b[0], b[1:3], e(lambda: b[9]))';
    Prints: 'b''bc'' 3 5 97 b''bc'' IndexError: Blob index out of range' +
      #10),
    (Code: 'log = []; con.set_trace_callback(log.append); con.execute(' +
      '"select 1"); con.set_trace_callback(None); con.execute("se' +
      'lect 2"); print(log)';
    Prints: '[''select 1'']'#10),
    (Code: 'con.set_authorizer(lambda *a: sqlite3.SQLITE_DENY if a[0] ' +
      '== sqlite3.SQLITE_READ else sqlite3.SQLITE_OK); print(e(co' +
      'n.execute, "select v from t")); con.set_authorizer(None)';
    Prints: 'DatabaseError: access to t.v is prohibited'#10),
    (Code: 'con.set_progress_handler(lambda: 1, 1); print(e(con.execut' +
      'e, "select count(*) from t a, t b")); con.set_progress_han' +
      'dler(None, 0)';
    Prints: 'OperationalError: interrupted'#10),
    (Code: 'con.executescript("create table s(x); insert into s values' +
      '(1); insert into s values(2);"); print(con.execute("select' +
      ' sum(x) from s").fetchone())';
    Prints: '(3,)'#10),
    (Code: 'print(sqlite3.complete_statement("select 1;"), sqlite3.com' +
      'plete_statement("select 1"), con.getlimit(sqlite3.SQLITE_L' +
      'IMIT_VARIABLE_NUMBER) > 0)';
    Prints: 'True False True'#10),
    (Code: 'con.isolation_level = None; con.execute("delete from s"); ' +
      'print(con.in_transaction, con.isolation_level)';
    Prints: 'False None'#10),
    (Code: 'cu = con.cursor(); cu.arraysize = 2; cu.execute("select id' +
      ' from t"); print(cu.fetchmany(), cu.connection is con); cu' +
      '.close(); print(e(cu.fetchone))';
    Prints: '[(1,), (2,)] True'#10 +
      'ProgrammingError: Cannot operate on a closed cursor.'#10),
    (Code: 'con.close(); print(e(con.execute, "select 1"), ''|'', e(co' +
      'n.cursor))';
    Prints: 'ProgrammingError: Cannot operate on a closed database. | P' +
      'rogrammingError: Cannot operate on a closed database.'#10),
    (Code: 'print(sqlite3.apilevel, sqlite3.paramstyle, sqlite3.SQLITE' +
      '_CONSTRAINT, sqlite3.sqlite_version.count("."), len(sqlite' +
      '3.sqlite_version_info))';
    Prints: '2.0 qmark 19 2 3'#10),
    (Code: 'print(type(con).__name__, isinstance(con, sqlite3.Connecti' +
      'on), type(cur).__name__, sqlite3.Cursor(d).execute("select' +
      ' 5").fetchone())';
    Prints: 'Connection True Cursor (5,)'#10));
