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
  Con := SqliteConnect(':memory:');
  Cur := Con.Cursor;
  Cur.Execute('CREATE TABLE people (id INTEGER PRIMARY KEY, ' +
    'name TEXT, score REAL)');
  Cur.Execute('INSERT INTO people VALUES (?, ?, ?)',
    SqlTuple([SqlInt(1), SqlStr('alice'), SqlFloat(9.5)]));
  Cur.Execute('INSERT INTO people VALUES (?, ?, ?)',
    SqlTuple([SqlInt(2), SqlStr('bob'), SqlFloat(7.25)]));
  Cur.Execute('SELECT id, name, score FROM people ORDER BY score DESC');
  while Cur.FetchOne(Row) do
    WriteLn('id=', Row.Items[0].I, ' name=', Row.Items[1].S,
      ' score=', Json.PythonFloatRepr(Row.Items[2].F));
  Cur.Close;
  Cur.Free;
  Con.Close;
  Con.Free;
end.
