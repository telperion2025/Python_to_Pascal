program test_TablesSql;

{ Console test runner for TablesSql and TablesSqlDb.
  The first part compares the database that TablesSql writes, and what it
  reads, with tablessql_goldens.inc, recorded from pandas by
  src/tablessql_goldens.py. The second part goes through sqldb: always with
  SQLite, and with PostgreSQL too when the environment has
  TABLESSQL_POSTGRES=host/database/user/password.
  Exits 0 on success, 1 on failure. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

uses
  SysUtils, Math, TestKit, Json, Sqlite3, Tables, TablesSql, sqldb,
  sqlite3conn, sqlite3dyn, pqconnection, TablesSqlDb;

{$I tablessql_goldens.inc}

type
  TAction = procedure;

var
  Con: TSqliteConnection;

function Prices: TTable;
begin
  Result := Tables.TableCreate;
  Tables.TableAddDateColumn(Result, 'date', TTableStringData.Create(
    '2024-01-02', '2024-01-03 09:30:15', ''));
  Tables.TableAddStringColumn(Result, 'symbol', TTableStringData.Create(
    'SPY', '', 'O''X'));
  Tables.TableSetMissing(Result, 1, 'symbol');
  Tables.TableAddColumn(Result, 'close', TTableColumnData.Create(472.65,
    Tables.TableNaN, -0.1));
  Tables.TableAddIntColumn(Result, 'volume', TTableIntData.Create(
    123456789012, 0, -5));
  Tables.TableAddBoolColumn(Result, 'adjusted', TTableMask.Create(True,
    False, True));
  Tables.TableAddStringColumn(Result, 'a "b" c', TTableStringData.Create('',
    '1', 'x,y'));
end;

function More: TTable;
begin
  Result := Tables.TableCreate;
  Tables.TableAddStringColumn(Result, 'symbol',
    TTableStringData.Create('QQQ'));
  Tables.TableAddColumn(Result, 'close', TTableColumnData.Create(400.0));
end;

procedure WriteAgain;
begin
  TablesSql.TableToSql(Con, More, 'prices');
end;

procedure RunWrites;
var
  Lines: TStringArray;
  I: Integer;
begin
  TablesSql.TableToSql(Con, Prices, 'prices');
  TablesSql.TableToSql(Con, More, 'prices', teAppend);
  TablesSql.TableToSql(Con, More, 'two words');
  TablesSql.TableToSql(Con, Tables.TableHead(More, 0), 'two words',
    teReplace);
  Lines := Con.IterDump;
  TestKit.CheckInt(High(SqlDump), Length(Lines), 'lines of the dump');
  for I := 0 to Min(High(Lines), High(SqlDump) - 1) do
    TestKit.CheckStr(SqlDump[I], Lines[I], Format('dump, line %d', [I]));
  try
    WriteAgain;
    TestKit.Check(False, 'a table that exists should raise');
  except
    on E: ETableError do
      TestKit.CheckStr(SqlDump[High(SqlDump)], E.Message, 'message');
  end;
end;

procedure CheckColumn(const T: TTable; const Name: string;
  const Expected: TJsonValue; const What: string);
var
  Row: Integer;
  V: TJsonValue;
  Good: Boolean;
begin
  for Row := 0 to High(Expected.Items) do
  begin
    V := Expected.Items[Row];
    if V.Kind = jkNull then
      Good := Tables.TableIsMissing(T, Row, Name)
    else if Tables.TableIsMissing(T, Row, Name) then
      Good := False
    else if V.Kind = jkString then
      Good := (Tables.TableCellText(T, Row, Name) = V.StringValue) or
        (Tables.TableCellText(T, Row, Name) + ' 00:00:00' = V.StringValue)
    else if V.IsInt then
      Good := (Tables.TableColumnKindOf(T, Name) = tckInt) and
        (Tables.TableGetInt(T, Row, Name) = V.IntValue)
    else
      Good := (Tables.TableColumnKindOf(T, Name) = tckFloat) and
        (Tables.TableGet(T, Row, Name) = V.NumberValue);
    TestKit.Check(Good, Format('%s: %s, row %d: %s', [What, Name, Row,
      Tables.TableCellText(T, Row, Name)]));
  end;
end;

procedure RunReads;
var
  J: TJsonValue;
  T: TTable;
  Params: TSqlValue;
  Dates: array of string;
  I, K: Integer;
begin
  Con.ExecuteScript('create table mixed (i, f, n, t, d);' +
    'insert into mixed values (1, 1, null, ''a'', ' +
    '''2024-02-29 00:00:00''), (2, 0.5, null, null, null), ' +
    '(3, null, null, '''', ''2024-03-01 10:00:00'')');
  for I := 0 to High(SqlReads) do
  begin
    J := Json.JsonParse(SqlReads[I]);
    Params := Sqlite3.SqlTuple([]);
    for K := 0 to High(J.Items[1].Items) do
      Sqlite3.SqlAppend(Params, Sqlite3.SqlInt(J.Items[1].Items[K].
        IntValue));
    Dates := nil;
    SetLength(Dates, Length(J.Items[2].Items));
    for K := 0 to High(Dates) do
      Dates[K] := J.Items[2].Items[K].StringValue;
    T := TablesSql.TableReadSql(Con, J.Items[0].StringValue, Params, Dates);
    TestKit.CheckInt(Length(J.Items[3].Items), Tables.TableColumnCount(T),
      'columns');
    for K := 0 to High(J.Items[3].Items) do
      CheckColumn(T, J.Items[3].Items[K].Items[0].StringValue,
        J.Items[3].Items[K].Items[1], J.Items[0].StringValue);
  end;
  T := TablesSql.TableReadSql(Con, 'select 1 as a union select ''x''', []);
  TestKit.CheckStr('1', Tables.TableGetString(T, 0, 'a'),
    'numbers and text');
end;

{ ---- sqldb ---- }

procedure RunDatabase(Connection: TSQLConnection; const What: string);
const
  cName = 'python_to_pascal test';
var
  T: TTable;
  Raised: Boolean;
begin
  TablesSqlDb.TableToDb(Connection, Prices, cName, teReplace);
  TestKit.Check(TablesSqlDb.DbTableExists(Connection, cName), What +
    ': the table exists');
  Raised := False;
  try
    TablesSqlDb.TableToDb(Connection, More, cName);
  except
    on E: ETableError do
      Raised := True;
  end;
  TestKit.Check(Raised, What + ': a table that exists');
  TablesSqlDb.TableToDb(Connection, More, cName, teAppend);
  T := TablesSqlDb.TableReadDb(Connection, 'select * from "' + cName + '"');
  TestKit.CheckInt(4, Tables.TableRowCount(T), What + ': rows');
  TestKit.CheckStr('2024-01-03 09:30:15', Tables.TableCellText(T, 1,
    'date'), What + ': date');
  TestKit.CheckStr('2024-01-02', Tables.TableCellText(T, 0, 'date'), What +
    ': day');
  TestKit.Check(Tables.TableIsMissing(T, 2, 'date') and
    Tables.TableIsMissing(T, 1, 'symbol') and
    Tables.TableIsMissing(T, 1, 'close') and
    Tables.TableIsMissing(T, 3, 'volume'), What + ': missing values');
  TestKit.CheckStr('O''X', Tables.TableGetString(T, 2, 'symbol'), What +
    ': text');
  TestKit.Check((Tables.TableGet(T, 0, 'close') = Tables.TableGet(Prices, 0,
    'close')) and (Tables.TableGet(T, 2, 'close') = Tables.TableGet(Prices,
    2, 'close')), What + ': numbers');
  TestKit.Check(Tables.TableGetBool(T, 0, 'adjusted') and
    not Tables.TableGetBool(T, 1, 'adjusted'), What + ': truth values');
  TestKit.CheckStr('x,y', Tables.TableGetString(T, 2, 'a "b" c'), What +
    ': a name with quotes');
  T := TablesSqlDb.TableReadDb(Connection, 'select volume from "' + cName +
    '" where volume > 0');
  TestKit.Check((Tables.TableColumnKindOf(T, 'volume') = tckInt) and
    (Tables.TableGetInt(T, 0, 'volume') = 123456789012), What +
    ': whole numbers');
  { all rows or none }
  Raised := False;
  T := More;
  Tables.TableAddColumn(T, 'nowhere', TTableColumnData.Create(1.0));
  try
    TablesSqlDb.TableToDb(Connection, T, cName, teAppend);
  except
    on E: Exception do
      Raised := True;
  end;
  TestKit.Check(Raised, What + ': an unknown column');
  T := TablesSqlDb.TableReadDb(Connection, 'select * from "' + cName + '"');
  TestKit.CheckInt(4, Tables.TableRowCount(T), What + ': rows after that');
  TablesSqlDb.DbExecute(Connection, 'drop table "' + cName + '"');
  TestKit.Check(not TablesSqlDb.DbTableExists(Connection, cName), What +
    ': the table is gone');
end;

procedure RunSqlite;
var
  Connection: TSQLite3Connection;
  FileName: string;
begin
{$IFDEF LINUX}
  { libsqlite3.so is only there with the files for developers }
  sqlite3dyn.SQLiteDefaultLibrary := 'libsqlite3.so.0';
{$ENDIF}
  FileName := GetTempFileName('', 'tsql');
  Connection := TSQLite3Connection.Create(nil);
  try
    Connection.DatabaseName := FileName;
    Connection.Transaction := TSQLTransaction.Create(Connection);
    RunDatabase(Connection, 'SQLite');
  finally
    Connection.Free;
    DeleteFile(FileName);
  end;
end;

procedure RunPostgres(const Address: string);
var
  Connection: TPQConnection;
  Parts: TStringArray;
begin
  Parts := Address.Split(['/']);
  Connection := TPQConnection.Create(nil);
  try
    Connection.HostName := Parts[0];
    Connection.DatabaseName := Parts[1];
    Connection.UserName := Parts[2];
    Connection.Password := Parts[3];
    Connection.Transaction := TSQLTransaction.Create(Connection);
    RunDatabase(Connection, 'PostgreSQL');
  finally
    Connection.Free;
  end;
end;

procedure NoColumns;
begin
  TablesSql.TableToSql(Con, Tables.TableCreate, 'x');
end;

procedure NoRows;
begin
  TablesSql.TableReadSql(Con, 'create table y (a)', []);
end;

procedure EmptyName;
begin
  TablesSql.TableToSql(Con, More, '');
end;

procedure Raises(Action: TAction; const What: string);
begin
  try
    Action();
    TestKit.Check(False, What + ' should raise');
  except
    on X: Exception do
      TestKit.Check(X is ETableError, What + ' raised ' + X.ClassName);
  end;
end;

begin
  Con := Sqlite3.SqliteConnect(':memory:');
  try
    RunWrites;
    RunReads;
    Raises(@NoColumns, 'a table without columns');
    Raises(@NoRows, 'a query without rows');
    Raises(@EmptyName, 'a table without a name');
  finally
    Con.Free;
  end;
  RunSqlite;
  if GetEnvironmentVariable('TABLESSQL_POSTGRES') <> '' then
    RunPostgres(GetEnvironmentVariable('TABLESSQL_POSTGRES'));
  if TestKit.TestFinish > 0 then
    Halt(1);
end.
