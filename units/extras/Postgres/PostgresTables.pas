unit PostgresTables;

{ PostgresTables - tables in and out of PostgreSQL through the unit
  Postgres, without libpq: DataFrame.to_sql and pandas.read_sql.

    PostgresTables.TableToPg(Db, Prices, 'spy', teAppend);
    Prices := PostgresTables.TableFromPg(Db.Execute(
      'SELECT * FROM spy WHERE volume > %s', [1000]));

  Types when writing are those of TablesSqlDb: bigint, boolean, double
  precision, timestamp and text. Rows are sent with COPY, all or none.
  When reading, whole numbers become tckInt (also with missing values, where
  pandas takes floats), numeric and floats tckFloat, dates and timestamps
  tckDate, and everything else text. A timestamp with a time zone becomes
  UTC. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  Tables, TablesSql, Postgres;

{ T.to_sql(Name, engine, if_exists=IfExists, index=False). A transaction
  that is open goes on. }
procedure TableToPg(Db: TPgConnection; const T: TTable; const Name: string;
  IfExists: TTableExists = teFail);
function TableFromPg(const Found: TPgResult): TTable;
{ in the schemas where the server looks for names }
function PgTableExists(Db: TPgConnection; const Name: string): Boolean;

implementation

uses
  SysUtils, StrUtils;

function PgTableExists(Db: TPgConnection; const Name: string): Boolean;
begin
  Result := not Db.Execute('SELECT to_regclass(%s)', [
    Postgres.PgName(Name)]).At(0, 0).IsNull;
end;

function SqlTypeOf(Kind: TTableColumnKind): string;
begin
  case Kind of
    tckInt, tckDuration: Result := 'bigint';
    tckBool: Result := 'boolean';
    tckFloat: Result := 'double precision';
    tckDate: Result := 'timestamp';
  else
    Result := 'text';
  end;
end;

{ microseconds since 1970 }
function StampText(Micros: Int64): string;
var
  Day, Rest: Int64;
begin
  Day := Micros div 86400000000;
  Rest := Micros mod 86400000000;
  if Rest < 0 then
  begin
    Rest := Rest + 86400000000;
    Dec(Day);
  end;
  Result := FormatDateTime('yyyy"-"mm"-"dd', 25569.0 + Day) +
    Format(' %.2d:%.2d:%.2d.%.6d', [Rest div 3600000000, Rest div 60000000
    mod 60, Rest div 1000000 mod 60, Rest mod 1000000]);
end;

procedure TableToPg(Db: TPgConnection; const T: TTable; const Name: string;
  IfExists: TTableExists);
var
  Columns: array of TTableColumn;
  Names: TTableStringData;
  Definition, List, Line: string;
  Parts: TStringBuilder;
  I, Row: Integer;
  Own, Exists: Boolean;
  V: TPgValue;
begin
  Names := Tables.TableColumnNames(T);
  if Names = nil then
    raise ETableError.Create('a table without columns can not be stored');
  Columns := nil;
  SetLength(Columns, Length(Names));
  Definition := '';
  List := '';
  for I := 0 to High(Names) do
  begin
    Columns[I] := Tables.TableColumnOf(T, Names[I]);
    if I > 0 then
    begin
      Definition := Definition + ', ';
      List := List + ', ';
    end;
    List := List + Postgres.PgName(Names[I]);
    Definition := Definition + Postgres.PgName(Names[I]) + ' ' +
      SqlTypeOf(Columns[I].Kind);
  end;
  Parts := TStringBuilder.Create;
  Own := not Db.InTransaction;
  try
    for Row := 0 to T.RowCount - 1 do
    begin
      Line := '';
      for I := 0 to High(Columns) do
      begin
        if Tables.TableIsMissing(T, Row, Names[I]) then
          V := Postgres.PgNull
        else
          case Columns[I].Kind of
            tckInt, tckDuration: V := Columns[I].Ints[Row];
            tckBool: V := Columns[I].Ints[Row] <> 0;
            tckFloat: V := Columns[I].Data[Row];
            tckDate: V := StampText(Columns[I].Ints[Row]);
          else
            V := Tables.TableCellText(T, Row, Names[I]);
          end;
        if I > 0 then
          Line := Line + #9;
        Line := Line + Postgres.PgCopyField(V);
      end;
      Parts.Append(Line + #10);
    end;
    if Own then
      Db.StartTransaction;
    try
      Exists := PgTableExists(Db, Name);
      if Exists and (IfExists = teFail) then
        raise ETableError.CreateFmt('Table ''%s'' already exists.', [Name]);
      if Exists and (IfExists = teReplace) then
        Db.Execute('DROP TABLE ' + Postgres.PgName(Name));
      if not Exists or (IfExists = teReplace) then
        Db.Execute('CREATE TABLE ' + Postgres.PgName(Name) + ' (' +
          Definition + ')');
      Db.CopyIn('COPY ' + Postgres.PgName(Name) + ' (' + List +
        ') FROM STDIN', Parts.ToString);
      if Own then
        Db.Commit;
    except
      if Own and Db.Connected then
        Db.Rollback;
      raise;
    end;
  finally
    Parts.Free;
  end;
end;

{ microseconds since 1970 }
function StampOf(const V: TPgValue): Int64;
var
  Text, Digits: string;
  Point, Last: Integer;
  Whole_: TPgValue;
begin
  { AsDateTime knows milliseconds only: the digits after the point are
    counted here }
  Text := V.Text;
  Point := Pos('.', Text);
  Digits := '';
  if Point > 0 then
  begin
    Last := Point + 1;
    while (Last <= Length(Text)) and (Text[Last] in ['0'..'9']) do
      Inc(Last);
    Digits := Copy(Text, Point + 1, Last - Point - 1);
    Delete(Text, Point, Last - Point);
  end;
  Whole_ := Text;
  Result := Tables.TableDateTimeToMicros(Whole_.AsDateTime);
  Digits := Copy(Digits + '000000', 1, 6);
  Inc(Result, StrToInt(Digits));
end;

function TableFromPg(const Found: TPgResult): TTable;
var
  C: TTableColumn;
  I, Row, Count: Integer;
  V: TPgValue;
begin
  Result := Tables.TableCreate;
  Count := Length(Found.Rows);
  Result.RowCount := Count;
  for I := 0 to High(Found.Columns) do
  begin
    C := Default(TTableColumn);
    C.Name := Found.Columns[I].Name;
    case Found.Columns[I].TypeOid of
      20, 21, 23, 26: C.Kind := tckInt;
      700, 701, 1700: C.Kind := tckFloat;
      16: C.Kind := tckBool;
      1082, 1114, 1184: C.Kind := tckDate;
    else
      C.Kind := tckString;
    end;
    case C.Kind of
      tckFloat: SetLength(C.Data, Count);
      tckString:
        begin
          SetLength(C.Text, Count);
          SetLength(C.Null, Count);
        end;
    else
      SetLength(C.Ints, Count);
    end;
    for Row := 0 to Count - 1 do
    begin
      V := Found.Rows[Row][I];
      case C.Kind of
        tckFloat:
          if V.IsNull then
            C.Data[Row] := Tables.TableNaN
          else
            C.Data[Row] := V.AsFloat;
        tckString:
          begin
            C.Null[Row] := V.IsNull;
            C.Text[Row] := V.Text;
          end;
      else
        if V.IsNull then
          C.Ints[Row] := cTableMissing
        else if C.Kind = tckInt then
          C.Ints[Row] := V.AsInt
        else if C.Kind = tckBool then
          C.Ints[Row] := Ord(V.AsBool)
        else
          C.Ints[Row] := StampOf(V);
      end;
    end;
    Tables.TablePutColumn(Result, C);
  end;
end;

end.
