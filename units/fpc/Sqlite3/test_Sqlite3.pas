program test_Sqlite3;

{ Console test runner for Sqlite3. Expected values/messages from
  real CPython 3.12 sqlite3 (probed 2026-12-11). Exits 0 on
  success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, PyTypes, TestKit, Sqlite3;

var
  Con: TSqliteConnection;
  Cur: TSqliteCursor;
  Row: TSqliteRow;
  Rows: TSqliteRowArray;
  Names: TStringArray;
  EMsg: string;
  Caught: Boolean;
  DbPath: string;
  Lines: TStringArray;
  I: Integer;

procedure ResetCatch;
begin
  EMsg := '';
  Caught := False;
end;

function BlobOf(const A: array of Byte): TByteArray;
var
  I: Integer;
begin
  Result := nil;
  SetLength(Result, Length(A));
  for I := 0 to High(A) do
    Result[I] := A[I];
end;

begin
  Check(SqliteLibVersion() <> '', 'libversion nonempty golden');

  Con := SqliteConnect(':memory:');
  Cur := Con.Cursor;

  { fresh cursor state }
  Check(not Cur.HasDescription, 'desc before execute golden');
  CheckInt(-1, Cur.RowCount, 'rowcount before golden');
  Check(not Cur.HasLastRowId, 'lastrowid unknown before golden');

  { DDL }
  Cur.Execute('CREATE TABLE t (id INTEGER PRIMARY KEY, name TEXT, val REAL, data BLOB)', []);
  CheckInt(-1, Cur.RowCount, 'create rowcount golden');
  Check(not Cur.HasDescription, 'desc after ddl golden');
  Check(not Cur.FetchOne(Row), 'fetchone ddl none golden');

  { inserts + types }
  Cur.Execute('INSERT INTO t VALUES (?,?,?,?)',
    [SvInt(1), SvText('a'), SvFloat(1.5), SvBlob([0, 255])]);
  CheckInt(1, Cur.RowCount, 'insert rowcount golden');
  Check(Cur.HasLastRowId and (Cur.LastRowId = 1),
    'insert lastrowid golden');
  Cur.Execute('INSERT INTO t VALUES (?,?,?,?)',
    [SvInt(2), SvNull, SvNull, SvNull]);
  CheckInt(1, Cur.RowCount, 'insert null rowcount golden');

  { select + description + types }
  Cur.Execute('SELECT * FROM t ORDER BY id', []);
  Cur.Description(Names);
  CheckStrArray(['id', 'name', 'val', 'data'], Names,
    'description names golden');
  CheckInt(-1, Cur.RowCount, 'select rowcount golden');
  Check(Cur.FetchOne(Row), 'fetchone row1 golden');
  Check(Row.Len = 4, 'row len golden');
  Check(Row.AsIntAt(0) = 1, 'row int golden');
  CheckStr('a', Row.AsTextByName('name'), 'row text byname golden');
  Check(Abs(Row.AsFloatAt(2) - 1.5) < 1e-12, 'row float golden');
  Check((Row.ValueAt(3).Kind = svkBlob) and
    (Length(Row.ValueAt(3).B) = 2) and
    (Row.ValueAt(3).B[0] = 0) and (Row.ValueAt(3).B[1] = 255),
    'row blob golden');
  Check(Cur.FetchOne(Row), 'fetchone row2 golden');
  Check(Row.IsNullByName('val') and Row.IsNullAt(1),
    'row nulls golden');
  Check(not Cur.FetchOne(Row), 'fetchone exhausted golden');

  { fetchmany }
  Cur.Execute('SELECT id FROM t ORDER BY id', []);
  Cur.FetchMany(1, Rows);
  Check((Length(Rows) = 1) and (Rows[0].AsIntAt(0) = 1),
    'fetchmany golden');
  Rows[0].Free;
  Cur.FetchMany(5, Rows);
  Check((Length(Rows) = 1) and (Rows[0].AsIntAt(0) = 2),
    'fetchmany remainder golden');
  Rows[0].Free;

  { row access errors }
  Cur.Execute('SELECT 1 AS one, 2 AS two', []);
  Check(Cur.FetchOne(Row), 'row factory fetch golden');
  Row.Keys(Names);
  CheckStrArray(['one', 'two'], Names, 'row keys golden');
  Check(Row.AsIntByName('two') = 2, 'row byname golden');
  ResetCatch;
  try Row.ValueByName('nope');
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('No item with that key', EMsg, 'row bad name msg golden');
  ResetCatch;
  try Row.ValueAt(9);
  except on E: Exception do begin Caught := True; EMsg := E.Message; end; end;
  CheckStr('tuple index out of range', EMsg, 'row bad index msg golden');
  Row.Free;

  { DML rowcounts }
  Cur.Execute('UPDATE t SET val = 2.5 WHERE id = 1', []);
  CheckInt(1, Cur.RowCount, 'update rowcount golden');
  Cur.Execute('DELETE FROM t WHERE id = 99', []);
  CheckInt(0, Cur.RowCount, 'delete rowcount golden');

  { errors: classes + messages probed from CPython }
  ResetCatch;
  try Cur.Execute('INSERT INTO t VALUES (1, ?, ?, ?)',
    [SvText('x'), SvFloat(0), SvBlob([])]);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EIntegrityError:UNIQUE constraint failed: t.id', EMsg,
    'unique violation golden');

  ResetCatch;
  try Cur.Execute('SELECT * FROM nope', []);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EOperationalError:no such table: nope', EMsg,
    'no such table golden');

  ResetCatch;
  try Cur.Execute('SELEC 1', []);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName; end; end;
  CheckStr('EOperationalError', EMsg, 'syntax error class golden');

  ResetCatch;
  try Cur.Execute('SELECT ?', [SvInt(1), SvInt(2)]);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EProgrammingError:Incorrect number of bindings supplied. The current statement uses 1, and there are 2 supplied.',
    EMsg, 'too many params golden');

  ResetCatch;
  try Cur.Execute('SELECT ?, ?', [SvInt(1)]);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EProgrammingError:Incorrect number of bindings supplied. The current statement uses 2, and there are 1 supplied.',
    EMsg, 'too few params golden');

  { named params }
  Cur.ExecuteNamed('SELECT :x', [SqliteParam('x', SvInt(5))]);
  Check(Cur.FetchOne(Row) and (Row.AsIntAt(0) = 5),
    'named param golden');
  Row.Free;
  Cur.ExecuteNamed('SELECT @x', [SqliteParam('x', SvInt(3))]);
  Check(Cur.FetchOne(Row) and (Row.AsIntAt(0) = 3),
    'named at-param golden');
  Row.Free;
  Cur.ExecuteNamed('SELECT $x', [SqliteParam('x', SvInt(3))]);
  Check(Cur.FetchOne(Row) and (Row.AsIntAt(0) = 3),
    'named dollar-param golden');
  Row.Free;
  ResetCatch;
  try Cur.ExecuteNamed('SELECT :x', [SqliteParam('y', SvInt(1))]);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EProgrammingError:You did not supply a value for binding parameter :x.',
    EMsg, 'named missing msg golden');

  ResetCatch;
  try Cur.Execute('SELECT ?, :x', [SvInt(1)]);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EProgrammingError:Incorrect number of bindings supplied. The current statement uses 2, and there are 1 supplied.',
    EMsg, 'mixed params msg golden');

  ResetCatch;
  try Cur.Execute('SELECT 1; SELECT 2', []);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EProgrammingError:You can only execute one statement at a time.',
    EMsg, 'multi statement msg golden');

  Cur.Execute('SELECT 1;', []);
  Check(Cur.FetchOne(Row) and (Row.AsIntAt(0) = 1),
    'trailing semicolon ok golden');
  Row.Free;

  { executemany }
  Cur.ExecuteMany('INSERT INTO t VALUES (?,?,?,?)',
    [[SvInt(10), SvText('e'), SvFloat(0.5), SvNull],
     [SvInt(11), SvText('f'), SvFloat(0.25), SvNull]]);
  CheckInt(2, Cur.RowCount, 'executemany rowcount golden');
  ResetCatch;
  try Cur.ExecuteMany('SELECT ?', [[SvInt(1)]]);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EProgrammingError:executemany() can only execute DML statements.',
    EMsg, 'executemany select msg golden');

  { executescript }
  Cur.ExecScript(
    'CREATE TABLE s(x); INSERT INTO s VALUES (1); INSERT INTO s VALUES (2);');
  CheckInt(2, Cur.RowCount, 'executescript rowcount golden');
  Cur.Execute('SELECT * FROM s ORDER BY x', []);
  Cur.FetchAll(Rows);
  Check((Length(Rows) = 2) and (Rows[0].AsIntAt(0) = 1) and
    (Rows[1].AsIntAt(0) = 2), 'executescript data golden');
  for I := 0 to High(Rows) do Rows[I].Free;
  ResetCatch;
  try Cur.ExecScript('CREATE TABLE e(x); INSERT INTO nope VALUES (1);');
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EOperationalError:no such table: nope', EMsg,
    'executescript error golden');
  Cur.Execute('SELECT name FROM sqlite_master WHERE type=''table'' AND name=''e''', []);
  Check(Cur.FetchOne(Row), 'executescript partial commit golden');
  Row.Free;

  { value roundtrips }
  Cur.Execute('SELECT ?', [SvText('café')]);
  Check(Cur.FetchOne(Row) and
    (Row.AsTextAt(0) = 'café'), 'unicode roundtrip golden');
  Row.Free;
  Cur.Execute('SELECT ?', [SvInt(4611686018427387904)]);
  Check(Cur.FetchOne(Row) and
    (Row.AsIntAt(0) = 4611686018427387904), 'big int golden');
  Row.Free;
  Cur.Execute('SELECT ?', [SvBool(True)]);
  Check(Cur.FetchOne(Row) and (Row.AsIntAt(0) = 1),
    'bool param golden');
  Row.Free;
  Cur.Execute('SELECT ?', [SvFloat(1e308 * 10)]);
  Check(Cur.FetchOne(Row) and
    (Row.ValueAt(0).Kind = svkFloat) and (Row.AsFloatAt(0) > 1e308),
    'float inf golden');
  Row.Free;

  { transactions (documented autocommit adaptation) }
  Cur.Execute('CREATE TABLE tr(x)', []);
  Cur.Execute('BEGIN', []);
  Check(Con.InTransaction, 'begin in-transaction golden');
  Cur.Execute('INSERT INTO tr VALUES (1)', []);
  Con.Rollback;
  Check(not Con.InTransaction, 'rollback exits transaction golden');
  Cur.Execute('SELECT COUNT(*) FROM tr', []);
  Check(Cur.FetchOne(Row) and (Row.AsIntAt(0) = 0),
    'rollback discards golden');
  Row.Free;
  Cur.Execute('BEGIN', []);
  Cur.Execute('INSERT INTO tr VALUES (2)', []);
  Con.Commit;
  Cur.Execute('SELECT COUNT(*) FROM tr', []);
  Check(Cur.FetchOne(Row) and (Row.AsIntAt(0) = 1),
    'commit persists golden');
  Row.Free;

  { iterdump }
  Con.IterDump(Lines);
  Check(Length(Lines) >= 2, 'iterdump nonempty golden');
  CheckStr('BEGIN TRANSACTION;', Lines[0], 'iterdump begin golden');
  CheckStr('COMMIT;', Lines[High(Lines)], 'iterdump commit golden');
  Check(Pos('CREATE TABLE s(x);', Lines[1] + '|' +
    Lines[2] + '|' + Lines[3]) > 0, 'iterdump create s golden');

  { closed cursor / connection }
  Cur.Close;
  ResetCatch;
  try Cur.Execute('SELECT 1', []);
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EProgrammingError:Cannot operate on a closed cursor.',
    EMsg, 'closed cursor msg golden');
  Cur.Free;

  Con.Close;
  Check(Con.Closed, 'connection closed flag golden');
  ResetCatch;
  try Con.Cursor;
  except on E: Exception do begin Caught := True; EMsg := E.ClassName + ':' + E.Message; end; end;
  CheckStr('EProgrammingError:Cannot operate on a closed database.',
    EMsg, 'closed database msg golden');
  Con.Free;

  { file-backed persistence }
  DbPath := IncludeTrailingPathDelimiter(GetTempDir) +
    'fpc_sqlite3_test.db';
  DeleteFile(DbPath);
  Con := SqliteConnect(DbPath);
  Cur := Con.Cursor;
  Cur.Execute('CREATE TABLE p(x)', []);
  Cur.Execute('INSERT INTO p VALUES (?)', [SvInt(42)]);
  Cur.Close;
  Cur.Free;
  Con.Close;
  Con.Free;
  Con := SqliteConnect(DbPath);
  Cur := Con.Cursor;
  Cur.Execute('SELECT x FROM p', []);
  Check(Cur.FetchOne(Row) and (Row.AsIntAt(0) = 42),
    'file persistence golden');
  Row.Free;
  Cur.Close;
  Cur.Free;
  Con.Close;
  Con.Free;
  DeleteFile(DbPath);

  if TestFinish <> 0 then
    Halt(1);
end.
