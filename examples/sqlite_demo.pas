program sqlite_demo;

{ Sqlite3 demo: in-memory database, parameterized inserts,
  and reading rows back. Requires libsqlite3 at runtime
  (loaded dynamically). }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Sqlite3, Json;

var
  Con: TSqliteConnection;
  Cur: TSqliteCursor;
  Row: TSqliteRow;

begin
  Con := SqliteConnect(':memory:');
  Cur := Con.Cursor;
  Cur.Execute('CREATE TABLE people (id INTEGER PRIMARY KEY, ' +
    'name TEXT, score REAL)', []);
  Cur.Execute('INSERT INTO people VALUES (?, ?, ?)',
    [SvInt(1), SvText('alice'), SvFloat(9.5)]);
  Cur.Execute('INSERT INTO people VALUES (?, ?, ?)',
    [SvInt(2), SvText('bob'), SvFloat(7.25)]);
  Cur.Execute('SELECT id, name, score FROM people ORDER BY score DESC',
    []);
  while Cur.FetchOne(Row) do
  begin
    WriteLn('id=', Row.AsIntAt(0), ' name=', Row.AsTextAt(1),
      ' score=', Json.PythonFloatRepr(Row.AsFloatAt(2)));
    Row.Free;
  end;
  Cur.Close;
  Cur.Free;
  Con.Close;
  Con.Free;
end.
