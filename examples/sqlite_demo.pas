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
  Row: TSqlValue;

begin
  { a database that lives in memory and is gone at the end }
  Con := Sqlite3.SqliteConnect(':memory:');
  Cur := Con.Cursor;
  Cur.Execute('CREATE TABLE people (id INTEGER PRIMARY KEY, ' +
    'name TEXT, score REAL)');
  { the question marks are filled in by SQLite, so quotes in a value do no
    harm }
  Cur.Execute('INSERT INTO people VALUES (?, ?, ?)',
    Sqlite3.SqlTuple([Sqlite3.SqlInt(1), Sqlite3.SqlStr('alice'),
      Sqlite3.SqlFloat(9.5)]));
  Cur.Execute('INSERT INTO people VALUES (?, ?, ?)',
    Sqlite3.SqlTuple([Sqlite3.SqlInt(2), Sqlite3.SqlStr('bob'),
      Sqlite3.SqlFloat(7.25)]));
  Cur.Execute('SELECT id, name, score FROM people ORDER BY score DESC');
  { FetchOne gives one row at a time and False after the last one }
  while Cur.FetchOne(Row) do
    WriteLn('id=', Row.Items[0].I, ' name=', Row.Items[1].S,
      ' score=', Json.PythonFloatRepr(Row.Items[2].F));
  { the cursor goes before the connection it belongs to }
  Cur.Close;
  Cur.Free;
  Con.Close;
  Con.Free;
end.
