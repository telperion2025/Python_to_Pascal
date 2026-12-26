unit TablesSql;

{ TablesSql - tables in and out of SQLite databases through the unit
  Sqlite3: DataFrame.to_sql and pandas.read_sql.

  For the storage of market data in chapters 4 and 10 of "Python for
  Algorithmic Trading Cookbook". Own code; tables are created and filled as
  pandas 2.3.3 does it, so that both programs can share a file.
  TablesSqlDb does the same through the database components of Free Pascal,
  for PostgreSQL, MySQL and others.

  Types of columns when writing: whole numbers and truth values INTEGER,
  numbers REAL, dates TIMESTAMP, everything else TEXT. A missing value is
  NULL.

  Types when reading go by the values, as in pandas: a column of whole
  numbers is tckInt, or tckFloat when one is missing; dates are text unless
  they are named in ParseDates.

  Differences from pandas:
    - No column for row labels: index=False. An index in SQL can be made
      with Connection.Execute.
    - A column with text and numbers is text throughout; one that is
      missing in all rows is tckFloat.
    - Appending names a missing column of the table in the database.

  Goldens: src/tablessql_goldens.py. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Tables, Sqlite3;

type
  { if_exists: raise an error, make it anew, or add the rows }
  TTableExists = (teFail, teReplace, teAppend);

{ T.to_sql(Name, Connection, if_exists=IfExists, index=False); commits }
procedure TableToSql(Connection: TSqliteConnection; const T: TTable;
  const Name: string; IfExists: TTableExists = teFail);
{ pd.read_sql(Query, Connection, params=Params, parse_dates=ParseDates) }
function TableReadSql(Connection: TSqliteConnection; const Query: string;
  const ParseDates: array of string): TTable; overload;
function TableReadSql(Connection: TSqliteConnection; const Query: string;
  const Params: TSqlValue; const ParseDates: array of string): TTable;
  overload;
{ Whether the database has a table with this name }
function SqlTableExists(Connection: TSqliteConnection;
  const Name: string): Boolean;

{ A name in double quotes, for SQL }
function SqlName(const Name: string): string;
{ The value of a cell for a parameter }
function SqlCell(const T: TTable; Row: Integer; const ColName: string):
  TSqlValue;

implementation

uses
  MathX;

{ a name cannot be a ? parameter, so it is put into double quotes, with quotes
  inside doubled; this keeps any name from being read as SQL }
function SqlName(const Name: string): string;  { entry point }
begin
  { SQLite would end the statement at a zero byte }
  if (Name = '') or (Pos(#0, Name) > 0) then
    raise ETableError.Create('SQL needs a name that is not empty');
  Result := '"' + StringReplace(Name, '"', '""', [rfReplaceAll]) + '"';
end;

{ temporary tables are not listed in sqlite_master }
function SqlTableExists(Connection: TSqliteConnection;
  const Name: string): Boolean;
var
  Row: TSqlValue;
begin
  Result := Connection.Execute('SELECT name FROM sqlite_master WHERE ' +
    { the name is compared as a value here and so goes in as a parameter }
    'type IN (''table'', ''view'') AND name = ?',
    Sqlite3.SqlTuple([Sqlite3.SqlStr(Name)])).FetchOne(Row);
end;

{ the names that pandas gives its columns; SQLite takes them as a preference
  only }
function SqlTypeOf(Kind: TTableColumnKind): string;
begin
  case Kind of
    tckInt, tckBool, tckDuration: Result := 'INTEGER';
    tckFloat: Result := 'REAL';
    tckDate: Result := 'TIMESTAMP';
  else
    Result := 'TEXT';
  end;
end;

{ one cell in the type that SQLite stores }
function SqlCell(const T: TTable; Row: Integer;
  const ColName: string): TSqlValue;
var
  C: TTableColumn;
begin
  { every kind of missing value becomes NULL }
  if Tables.TableIsMissing(T, Row, ColName) then
    Exit(Sqlite3.SqlNone);
  C := Tables.TableColumnOf(T, ColName);
  case C.Kind of
    tckFloat: Result := Sqlite3.SqlFloat(C.Data[Row]);
    { a bool becomes 0 or 1, a duration its microseconds }
    tckInt, tckBool, tckDuration: Result := Sqlite3.SqlInt(C.Ints[Row]);
    tckDate:
      begin
        Result := Sqlite3.SqlStr(Tables.TableDateToText(C.Ints[Row]));
        { pandas always stores the time of day as well }
        if Length(Result.S) = 10 then
          Result.S := Result.S + ' 00:00:00';
      end;
  else
    Result := Sqlite3.SqlStr(Tables.TableCellText(T, Row, ColName));
  end;
end;

procedure TableToSql(Connection: TSqliteConnection; const T: TTable;
  const Name: string; IfExists: TTableExists);  { entry point }
var
  Names: TTableStringData;
  Create, Insert, Marks: string;
  Rows, Line: TSqlValue;
  I, Row: Integer;
  Exists: Boolean;
begin
  Names := Tables.TableColumnNames(T);
  { CREATE TABLE needs at least one column }
  if Names = nil then
    raise ETableError.Create('a table without columns can not be stored');
  Exists := SqlTableExists(Connection, Name);
  if Exists and (IfExists = teFail) then
    raise ETableError.CreateFmt('Table ''%s'' already exists.', [Name]);
  Create := '';
  Insert := '';
  Marks := '';
  { the three lists run in step: definitions, names and question marks }
  for I := 0 to High(Names) do
  begin
    if I > 0 then
    begin
      Create := Create + ','#10'  ';
      Insert := Insert + ', ';
      Marks := Marks + ', ';
    end;
    Create := Create + SqlName(Names[I]) + ' ' +
      SqlTypeOf(Tables.TableColumnKindOf(T, Names[I]));
    Insert := Insert + SqlName(Names[I]);
    Marks := Marks + '?';
  end;
  Create := 'CREATE TABLE ' + SqlName(Name) + ' ('#10 + Create + #10')';
  Insert := 'INSERT INTO ' + SqlName(Name) + ' (' + Insert +
    ') VALUES (' + Marks + ')';
  { dropped only now, after all checks have passed }
  if Exists and (IfExists = teReplace) then
    Connection.Execute('DROP TABLE ' + SqlName(Name));
  { teAppend uses the table as it is; its columns must have the same names }
  if not Exists or (IfExists = teReplace) then
    Connection.Execute(Create);
  Rows := Sqlite3.SqlList([]);
  SetLength(Rows.Items, Tables.TableRowCount(T));
  for Row := 0 to High(Rows.Items) do
  begin
    Line := Sqlite3.SqlTuple([]);
    SetLength(Line.Items, Length(Names));
    for I := 0 to High(Names) do
      Line.Items[I] := SqlCell(T, Row, Names[I]);
    Rows.Items[Row] := Line;
  end;
  try
    { a table without rows is created and stays empty }
    if Rows.Items <> nil then
      Connection.ExecuteMany(Insert, Rows);
    Connection.Commit;
  except
    { undo the rows of a failed insert, then let the caller see the error }
    Connection.Rollback;
    raise;
  end;
end;

{ SQLite has types for values, not for columns, so all values have to be
  looked at }
{ Column Index of the rows with the kind that fits its values }
function ColumnOf(const Rows: TSqlValue; Index: Integer;
  const Name: string; AsDate: Boolean): TTableColumn;
var
  Texts, HasFloat, HasNone, HasInt: Boolean;
  I: Integer;
  Settings: TFormatSettings;

  function TextOf(const V: TSqlValue): string;
  begin
    case V.Kind of
      sqInt, sqBool: Result := IntToStr(V.I);
      sqFloat: Result := FloatToStr(V.F, Settings);
    else
      Result := V.S;
    end;
  end;

begin
  Result := Default(TTableColumn);
  Result.Name := Name;
  Settings := DefaultFormatSettings;
  { whatever the locale of the system }
  Settings.DecimalSeparator := '.';
  Texts := False;
  HasFloat := False;
  HasNone := False;
  HasInt := False;
  for I := 0 to High(Rows.Items) do
    { one pass finds out which kinds occur }
    case Rows.Items[I].Items[Index].Kind of
      sqNone: HasNone := True;
      sqInt, sqBool: HasInt := True;
      sqFloat: HasFloat := True;
    { text, and bytes taken as text }
    else
      Texts := True;
    end;
  if AsDate then
  begin
    { numbers are nanoseconds in pandas; here only text is a date }
    Result.Kind := tckDate;
    SetLength(Result.Ints, Length(Rows.Items));
    for I := 0 to High(Rows.Items) do
      { what cannot be read as a date is missing, not an error }
      if (Rows.Items[I].Items[Index].Kind = sqNone) or
        not Tables.TableTryParseDate(TextOf(Rows.Items[I].Items[Index]),
        Result.Ints[I]) then
        Result.Ints[I] := cTableMissing;
  end
  { one text makes the whole column text; the numbers in it are written out }
  else if Texts then
  begin
    Result.Kind := tckString;
    SetLength(Result.Text, Length(Rows.Items));
    if HasNone then
      SetLength(Result.Null, Length(Rows.Items));
    for I := 0 to High(Rows.Items) do
      { the flags exist, as HasNone is True then }
      if Rows.Items[I].Items[Index].Kind = sqNone then
        Result.Null[I] := True
      else
        Result.Text[I] := TextOf(Rows.Items[I].Items[Index]);
  end
  { int only without NULL, as int64 has no missing value }
  else if HasInt and not HasFloat and not HasNone then
  begin
    Result.Kind := tckInt;
    SetLength(Result.Ints, Length(Rows.Items));
    for I := 0 to High(Rows.Items) do
      Result.Ints[I] := Rows.Items[I].Items[Index].I;
  end
  { numbers with fractions or gaps, and a column with NULL only or without
    rows }
  else
  begin
    Result.Kind := tckFloat;
    SetLength(Result.Data, Length(Rows.Items));
    for I := 0 to High(Rows.Items) do
      case Rows.Items[I].Items[Index].Kind of
        sqNone: Result.Data[I] := MathX.NaN;
        sqFloat: Result.Data[I] := Rows.Items[I].Items[Index].F;
      else
        Result.Data[I] := Rows.Items[I].Items[Index].I;
      end;
  end;
end;

function TableReadSql(Connection: TSqliteConnection; const Query: string;
  const Params: TSqlValue; const ParseDates: array of string): TTable;
  { entry point }
var
  Cursor: TSqliteCursor;
  Rows: TSqlValue;
  I, K: Integer;
  AsDate: Boolean;
begin
  Cursor := Connection.Execute(Query, Params);
  { only SELECT and the like describe columns }
  if not Cursor.HasDescription then
    raise ETableError.Create('the query returns no rows');
  Rows := Cursor.FetchAll;
  Result := Tables.TableCreate;
  for I := 0 to High(Cursor.Description) do
  begin
    AsDate := False;
    for K := 0 to High(ParseDates) do
      { a name in ParseDates that the query does not return is ignored }
      AsDate := AsDate or (ParseDates[K] = Cursor.Description[I]);
    { of two columns with one name the later one wins }
    Tables.TablePutColumn(Result, ColumnOf(Rows, I, Cursor.Description[I],
      AsDate));
  end;
end;

function TableReadSql(Connection: TSqliteConnection; const Query: string;
  const ParseDates: array of string): TTable;
begin
  Result := TableReadSql(Connection, Query, Sqlite3.SqlTuple([]),
    ParseDates);
end;

end.
