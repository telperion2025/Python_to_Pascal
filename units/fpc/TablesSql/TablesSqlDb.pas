unit TablesSqlDb;

{ TablesSqlDb - tables in and out of databases through the components of
  Free Pascal (unit sqldb): DataFrame.to_sql and pandas.read_sql for
  PostgreSQL, MySQL, SQLite and what else sqldb connects to.

  For the PostgreSQL database of chapter 4 of "Python for Algorithmic
  Trading Cookbook":

    Connection := TPQConnection.Create(nil);
    Connection.HostName := 'localhost';
    Connection.DatabaseName := 'market_data';
    Connection.UserName := 'postgres';
    Connection.Password := ...
    Connection.Transaction := TSQLTransaction.Create(Connection);
    TablesSqlDb.TableToDb(Connection, Prices, 'spy', teAppend);
    Prices := TablesSqlDb.TableReadDb(Connection,
      'select * from spy where volume > 1000');

  TPQConnection is in the unit pqconnection, TSQLite3Connection in
  sqlite3conn. This unit uses neither, so that no client library is needed
  that is not used. TablesSql is the shorter way to SQLite and needs only
  the unit Sqlite3. On Linux sqlite3conn looks for libsqlite3.so, which
  comes with the files for developers; without them set
  sqlite3dyn.SQLiteDefaultLibrary to 'libsqlite3.so.0' first.

  Types of columns when writing are those that SQLAlchemy takes for
  PostgreSQL: BIGINT, BOOLEAN, DOUBLE PRECISION, TIMESTAMP WITHOUT TIME
  ZONE and TEXT. When reading they go by the type of the field.

  Writing is one transaction: all rows or none.

  Own infrastructure, tested with SQLite and PostgreSQL 16. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Tables, TablesSql, sqldb;

type
  TTableExists = TablesSql.TTableExists;

{ T.to_sql(Name, engine, if_exists=IfExists, index=False) }
procedure TableToDb(Connection: TSQLConnection; const T: TTable;
  const Name: string; IfExists: TTableExists = teFail);
{ pd.read_sql(Query, engine) }
function TableReadDb(Connection: TSQLConnection; const Query: string):
  TTable;
{ Runs a statement without a result and commits it }
procedure DbExecute(Connection: TSQLConnection; const Statement: string);
function DbTableExists(Connection: TSQLConnection; const Name: string):
  Boolean;

implementation

uses
  Classes, db, MathX;

{ names that PostgreSQL, MySQL and SQLite understand alike }
function SqlTypeOf(Kind: TTableColumnKind): string;
begin
  case Kind of
    tckInt, tckDuration: Result := 'BIGINT';
    tckBool: Result := 'BOOLEAN';
    tckFloat: Result := 'DOUBLE PRECISION';
    tckDate: Result := 'TIMESTAMP';
  else
    Result := 'TEXT';
  end;
end;

procedure CheckConnection(Connection: TSQLConnection);  { entry point }
begin
  { SQLdb would fail later with a message that is harder to understand }
  if Connection.Transaction = nil then
    raise ETableError.Create('the connection has no transaction');
  { does nothing when it is open already }
  Connection.Open;
end;

{ a statement on its own, committed at once }
procedure DbExecute(Connection: TSQLConnection; const Statement: string);
begin
  CheckConnection(Connection);
  if not Connection.Transaction.Active then
    Connection.Transaction.StartTransaction;
  try
    Connection.ExecuteDirect(Statement);
    Connection.Transaction.Commit;
  except
    { also after a failed COMMIT, so the connection can be used again }
    Connection.Transaction.Rollback;
    raise;
  end;
end;

function DbTableExists(Connection: TSQLConnection;
  const Name: string): Boolean;
var
  Names: TStringList;
  I: Integer;
begin
  CheckConnection(Connection);
  Names := TStringList.Create;
  try
    { False: without the tables of the system }
    Connection.GetTableNames(Names, False);
    Result := False;
    for I := 0 to Names.Count - 1 do
      { the exact name; a server that changes the case of names must be asked
        with its own spelling }
      Result := Result or (Names[I] = Name);
  finally
    Names.Free;
  end;
end;

{ the parameter P gets the type and the value of one cell }
procedure SetParam(P: TParam; const T: TTable; Row: Integer;
  const C: TTableColumn);
begin
  { the type goes with a NULL too, PostgreSQL wants to know it }
  case C.Kind of
    tckInt, tckDuration: P.DataType := ftLargeint;
    tckBool: P.DataType := ftBoolean;
    tckFloat: P.DataType := ftFloat;
    tckDate: P.DataType := ftDateTime;
  else
    P.DataType := ftString;
  end;
  if Tables.TableIsMissing(T, Row, C.Name) then
  begin
    { NULL }
    P.Clear;
    Exit;
  end;
  case C.Kind of
    tckInt, tckDuration: P.AsLargeInt := C.Ints[Row];
    tckBool: P.AsBoolean := C.Ints[Row] <> 0;
    tckFloat: P.AsFloat := C.Data[Row];
    { TDateTime carries milliseconds, so finer parts are lost }
    tckDate: P.AsDateTime := Tables.TableMicrosToDateTime(C.Ints[Row]);
  else
    P.AsString := Tables.TableCellText(T, Row, C.Name);
  end;
end;

procedure TableToDb(Connection: TSQLConnection; const T: TTable;
  const Name: string; IfExists: TTableExists);  { entry point }
var
  Names: TTableStringData;
  Columns: array of TTableColumn = nil;
  Create, Insert, Marks: string;
  Query: TSQLQuery;
  I, Row: Integer;
  Exists: Boolean;
begin
  Names := Tables.TableColumnNames(T);
  if Names = nil then
    raise ETableError.Create('a table without columns can not be stored');
  Exists := DbTableExists(Connection, Name);
  if Exists and (IfExists = teFail) then
    raise ETableError.CreateFmt('Table ''%s'' already exists.', [Name]);
  Create := '';
  Insert := '';
  Marks := '';
  SetLength(Columns, Length(Names));
  for I := 0 to High(Names) do
  begin
    if I > 0 then
    begin
      Create := Create + ', ';
      Insert := Insert + ', ';
      Marks := Marks + ', ';
    end;
    Columns[I] := Tables.TableColumnOf(T, Names[I]);
    Create := Create + TablesSql.SqlName(Names[I]) + ' ' +
      SqlTypeOf(Columns[I].Kind);
    Insert := Insert + TablesSql.SqlName(Names[I]);
    { names of columns can hold any character, so the parameters are called
      p0, p1, ... }
    Marks := Marks + ':p' + IntToStr(I);
  end;
  { everything from DROP to the last row is one transaction, though not every
    server can undo a DROP }
  if not Connection.Transaction.Active then
    Connection.Transaction.StartTransaction;
  Query := TSQLQuery.Create(nil);
  try
    Query.DataBase := Connection;
    Query.Transaction := Connection.Transaction;
    try
      if Exists and (IfExists = teReplace) then
        Connection.ExecuteDirect('DROP TABLE ' + TablesSql.SqlName(Name));
      if not Exists or (IfExists = teReplace) then
        Connection.ExecuteDirect('CREATE TABLE ' + TablesSql.SqlName(Name) +
          ' (' + Create + ')');
      { one prepared statement for all rows }
      Query.SQL.Text := 'INSERT INTO ' + TablesSql.SqlName(Name) + ' (' +
        Insert + ') VALUES (' + Marks + ')';
      for Row := 0 to Tables.TableRowCount(T) - 1 do
      begin
        for I := 0 to High(Columns) do
          SetParam(Query.ParamByName('p' + IntToStr(I)), T, Row,
            Columns[I]);
        Query.ExecSQL;
      end;
      Query.Close;
      Connection.Transaction.Commit;
    except
      Connection.Transaction.Rollback;
      raise;
    end;
  finally
    Query.Free;
  end;
end;

{ The type of a column for a field; a whole number stays one until a value
  is missing }
function KindOf(Field: TField): TTableColumnKind;
begin
  case Field.DataType of
    ftSmallint, ftInteger, ftWord, ftAutoInc, ftLargeint: Result := tckInt;
    ftBoolean: Result := tckBool;
    ftFloat, ftCurrency, ftBCD, ftFMTBcd: Result := tckFloat;
    ftDate, ftDateTime, ftTimeStamp: Result := tckDate;
  else
    Result := tckString;
  end;
end;

procedure AddValue(var C: TTableColumn; Row: Integer; Field: TField);
var
  I: Integer;
{ grows the column by doubling; TableReadDb cuts it to size }
begin
  { the first NULL turns the whole numbers read so far into floats, as pandas
    does }
  if (C.Kind = tckInt) and Field.IsNull then
  begin
    C.Kind := tckFloat;
    SetLength(C.Data, Row);
    { the rows before this one }
    for I := 0 to Row - 1 do
      C.Data[I] := C.Ints[I];
    C.Ints := nil;
  end;
  case C.Kind of
    tckFloat:
      begin
        if Row >= Length(C.Data) then
          SetLength(C.Data, 2 * Row + 16);
        if Field.IsNull then
          C.Data[Row] := MathX.NaN
        { a decimal of the server loses the digits that a Double cannot hold }
        else
          C.Data[Row] := Field.AsFloat;
      end;
    tckString:
      begin
        if Row >= Length(C.Text) then
        begin
          SetLength(C.Text, 2 * Row + 16);
          SetLength(C.Null, 2 * Row + 16);
        end;
        C.Null[Row] := Field.IsNull;
        if not Field.IsNull then
          C.Text[Row] := Field.AsString;
      end;
  else
    if Row >= Length(C.Ints) then
      SetLength(C.Ints, 2 * Row + 16);
    if Field.IsNull then
      C.Ints[Row] := cTableMissing
    else if C.Kind = tckDate then
      C.Ints[Row] := Tables.TableDateTimeToMicros(Field.AsDateTime)
    else if C.Kind = tckBool then
      C.Ints[Row] := Ord(Field.AsBoolean)
    else
      C.Ints[Row] := Field.AsLargeInt;
  end;
end;

function TableReadDb(Connection: TSQLConnection;
  const Query: string): TTable;
var
  Q: TSQLQuery;
  Columns: array of TTableColumn = nil;
  I, Row: Integer;
begin
  CheckConnection(Connection);
  Q := TSQLQuery.Create(nil);
  try
    Q.DataBase := Connection;
    Q.Transaction := Connection.Transaction;
    { rows are read once from front to back, so the data set need not keep
      them all }
    Q.UniDirectional := True;
    Q.SQL.Text := Query;
    Q.Open;
    SetLength(Columns, Q.FieldCount);
    for I := 0 to High(Columns) do
    begin
      Columns[I] := Default(TTableColumn);
      Columns[I].Name := Q.Fields[I].FieldName;
      { from the type the server reports, before any row is read }
      Columns[I].Kind := KindOf(Q.Fields[I]);
    end;
    Row := 0;
    while not Q.EOF do
    begin
      for I := 0 to High(Columns) do
        AddValue(Columns[I], Row, Q.Fields[I]);
      Inc(Row);
      Q.Next;
    end;
    Q.Close;
  finally
    Q.Free;
  end;
  Result := Tables.TableCreate;
  for I := 0 to High(Columns) do
  { take off the unused places at the end; Row is the number of rows now }
  begin
    case Columns[I].Kind of
      tckFloat: SetLength(Columns[I].Data, Row);
      tckString:
        begin
          SetLength(Columns[I].Text, Row);
          SetLength(Columns[I].Null, Row);
        end;
    else
      SetLength(Columns[I].Ints, Row);
    end;
    Tables.TablePutColumn(Result, Columns[I]);
  end;
end;

end.
