unit Sqlite3;

{ Sqlite3 - Free Pascal port of Python's sqlite3 module (subset).

  Translated from the documented Python sqlite3 DB-API behaviour
  (CPython 3.12; behaviour and error messages probed from real
  CPython 3.12 + libsqlite3 on 2026-12-11), backed by a dynamic
  binding to the system libsqlite3 loaded at runtime via DynLibs
  (no link-time dependency).

  Scope: connect/open (incl. ':memory:'), Connection/Cursor with
  execute/executemany/executescript, fetchone/fetchmany/fetchall,
  description/rowcount/lastrowid, qmark and named (:x/@x/$x)
  parameters, iterdump (tables), commit/rollback/close, and the
  DB-API exception hierarchy with CPython messages.

  Documented adaptations:
    - Rows are TSqliteRow objects in both tuple and Row modes
      (name access always available; CPython's default tuple rows
      only support indexing).
    - Isolation follows autocommit semantics: CPython's legacy
      isolation_level implicit-BEGIN handling is not emulated.
      isolation_level is stored but statements autocommit unless
      the user executes BEGIN explicitly. commit()/rollback() are
      no-ops outside an explicit transaction.
    - detect_types/converters (PARSE_DECLTYPE etc.) are accepted
      and ignored; no date/time adapters.
    - backup(), set_authorizer(), enable_load_extension() and
      create_function/aggregate are not ported.
    - Parameters bind by value kind only (Int64/Double/Text/Blob/
      Null); there is no implicit type adaptation beyond that.
    - iterdump covers tables (CREATE sql + INSERT rows, ordered
      by table name); indexes/triggers/views are not dumped.
    - LastRowId reads 0 before any INSERT (CPython: None); use
      HasLastRowId to distinguish. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes;

type
  ESqliteError = class(Exception);
  EInterfaceError = class(ESqliteError);
  EDatabaseError = class(ESqliteError);
  EDataError = class(EDatabaseError);
  EOperationalError = class(EDatabaseError);
  EIntegrityError = class(EDatabaseError);
  EInternalError = class(EDatabaseError);
  EProgrammingError = class(ESqliteError);
  ENotSupportedError = class(EDatabaseError);

  TSqliteValueKind = (svkNull, svkInt, svkFloat, svkText, svkBlob);

  TSqliteValue = record
    Kind: TSqliteValueKind;
    I: Int64;
    F: Double;
    S: string;
    B: TByteArray;
  end;

  TSqliteValueArray = array of TSqliteValue;

  TSqliteParam = record
    Name: string;
    Value: TSqliteValue;
  end;

  TSqliteParamArray = array of TSqliteParam;

  TSqliteRow = class
  private
    FNames: TStringArray;
    FValues: TSqliteValueArray;
    function FindName(const Name: string): Integer;
  public
    constructor Create(const Names: TStringArray;
      const Values: TSqliteValueArray);
    function Len: Integer;
    procedure Keys(out Names: TStringArray);
    function ValueAt(Index: Integer): TSqliteValue;
    function ValueByName(const Name: string): TSqliteValue;
    function IsNullAt(Index: Integer): Boolean;
    function IsNullByName(const Name: string): Boolean;
    function AsIntAt(Index: Integer): Int64;
    function AsIntByName(const Name: string): Int64;
    function AsFloatAt(Index: Integer): Double;
    function AsFloatByName(const Name: string): Double;
    function AsTextAt(Index: Integer): string;
    function AsTextByName(const Name: string): string;
  end;

  TSqliteRowArray = array of TSqliteRow;

  TSqliteCursor = class;

  TSqliteConnection = class
  private
    FDb: Pointer;
    FClosed: Boolean;
    FIsolationLevel: string;
    function GetInTransaction: Boolean;
  public
    constructor Create(const Database: string;
      TimeoutSec: Double = 5.0);
    destructor Destroy; override;
    function Cursor: TSqliteCursor;
    function ExecuteSql(const Sql: string;
      const Params: array of TSqliteValue): TSqliteCursor;
    procedure ExecScript(const Sql: string);
    procedure Commit;
    procedure Rollback;
    procedure Close;
    function GetClosed: Boolean;
    function IterDump(out Lines: TStringArray): Boolean;
    function TotalChanges: Int64;
    property Closed: Boolean read GetClosed;
    property InTransaction: Boolean read GetInTransaction;
    property IsolationLevel: string read FIsolationLevel
      write FIsolationLevel;
  end;

  TSqliteCursor = class
  private
    FConn: TSqliteConnection;
    FStmt: Pointer;
    FClosed: Boolean;
    FIsDML: Boolean;
    FHasDesc: Boolean;
    FDesc: TStringArray;
    FRowCount: Integer;
    FLastRowId: Int64;
    FHasLastRowId: Boolean;
    FArraysize: Integer;
    FDone: Boolean;
    procedure CheckOpen;
    procedure Prepare(const Sql: string);
    procedure FinishStep;
    function StepRow(out Row: TSqliteRow): Boolean;
  public
    constructor Create(AConn: TSqliteConnection);
    destructor Destroy; override;
    procedure Execute(const Sql: string;
      const Params: array of TSqliteValue);
    procedure ExecuteNamed(const Sql: string;
      const Params: array of TSqliteParam);
    procedure ExecuteMany(const Sql: string;
      const ParamSets: array of TSqliteValueArray);
    procedure ExecScript(const Sql: string);
    function FetchOne(out Row: TSqliteRow): Boolean;
    procedure FetchMany(Count: Integer;
      out Rows: TSqliteRowArray);
    procedure FetchManyDefault(out Rows: TSqliteRowArray);
    procedure FetchAll(out Rows: TSqliteRowArray);
    function RowCount: Integer;
    function HasDescription: Boolean;
    procedure Description(out Names: TStringArray);
    function LastRowId: Int64;
    function HasLastRowId: Boolean;
    function GetArraySize: Integer;
    procedure SetArraySize(N: Integer);
    procedure Close;
    function GetClosed: Boolean;
    property Closed: Boolean read GetClosed;
    property ArraySize: Integer read GetArraySize
      write SetArraySize;
  end;

function SqliteConnect(const Database: string;
  TimeoutSec: Double = 5.0): TSqliteConnection;
function SqliteLibVersion: string;
function SvNull: TSqliteValue;
function SvInt(V: Int64): TSqliteValue;
function SvFloat(V: Double): TSqliteValue;
function SvText(const V: string): TSqliteValue;
function SvBlob(const V: TByteArray): TSqliteValue;
function SvBool(V: Boolean): TSqliteValue;
function SqliteParam(const Name: string;
  const Value: TSqliteValue): TSqliteParam;

implementation

uses
  DynLibs, Json;

{ ---- libsqlite3 dynamic binding ---- }

type
  TSqlite3Open = function(Filename: PChar;
    var Db: Pointer): Integer; cdecl;
  TSqlite3Close = function(Db: Pointer): Integer; cdecl;
  TSqlite3PrepareV2 = function(Db: Pointer; Sql: PChar;
    NByte: Integer; var Stmt: Pointer; var Tail: PChar): Integer; cdecl;
  TSqlite3Step = function(Stmt: Pointer): Integer; cdecl;
  TSqlite3Reset = function(Stmt: Pointer): Integer; cdecl;
  TSqlite3ClearBindings = function(Stmt: Pointer): Integer; cdecl;
  TSqlite3Finalize = function(Stmt: Pointer): Integer; cdecl;
  TSqlite3BindInt64 = function(Stmt: Pointer; Idx: Integer;
    Val: Int64): Integer; cdecl;
  TSqlite3BindDouble = function(Stmt: Pointer; Idx: Integer;
    Val: Double): Integer; cdecl;
  TSqlite3BindText = function(Stmt: Pointer; Idx: Integer;
    Text: PChar; N: Integer; Dtor: Pointer): Integer; cdecl;
  TSqlite3BindBlob = function(Stmt: Pointer; Idx: Integer;
    Data: Pointer; N: Integer; Dtor: Pointer): Integer; cdecl;
  TSqlite3BindNull = function(Stmt: Pointer;
    Idx: Integer): Integer; cdecl;
  TSqlite3ColumnCount = function(Stmt: Pointer): Integer; cdecl;
  TSqlite3ColumnType = function(Stmt: Pointer;
    Col: Integer): Integer; cdecl;
  TSqlite3ColumnInt64 = function(Stmt: Pointer;
    Col: Integer): Int64; cdecl;
  TSqlite3ColumnDouble = function(Stmt: Pointer;
    Col: Integer): Double; cdecl;
  TSqlite3ColumnText = function(Stmt: Pointer;
    Col: Integer): PChar; cdecl;
  TSqlite3ColumnBlob = function(Stmt: Pointer;
    Col: Integer): Pointer; cdecl;
  TSqlite3ColumnBytes = function(Stmt: Pointer;
    Col: Integer): Integer; cdecl;
  TSqlite3ColumnName = function(Stmt: Pointer;
    Col: Integer): PChar; cdecl;
  TSqlite3BindParameterCount = function(Stmt: Pointer): Integer; cdecl;
  TSqlite3BindParameterIndex = function(Stmt: Pointer;
    Name: PChar): Integer; cdecl;
  TSqlite3BindParameterName = function(Stmt: Pointer;
    Idx: Integer): PChar; cdecl;
  TSqlite3Errmsg = function(Db: Pointer): PChar; cdecl;
  TSqlite3Changes64 = function(Db: Pointer): Int64; cdecl;
  TSqlite3TotalChanges64 = function(Db: Pointer): Int64; cdecl;
  TSqlite3LastInsertRowid = function(Db: Pointer): Int64; cdecl;
  TSqlite3Exec = function(Db: Pointer; Sql: PChar;
    Callback: Pointer; Arg: Pointer; var ErrMsg: PChar): Integer; cdecl;
  TSqlite3BusyTimeout = function(Db: Pointer;
    Ms: Integer): Integer; cdecl;
  TSqlite3GetAutocommit = function(Db: Pointer): Integer; cdecl;
  TSqlite3LibVersion = function(): PChar; cdecl;
  TSqlite3Initialize = function(): Integer; cdecl;

var
  LibHandle: TLibHandle;
  LibTried: Boolean;
  fnOpen: TSqlite3Open;
  fnClose: TSqlite3Close;
  fnCloseV2: TSqlite3Close;
  fnPrepareV2: TSqlite3PrepareV2;
  fnStep: TSqlite3Step;
  fnReset: TSqlite3Reset;
  fnClearBindings: TSqlite3ClearBindings;
  fnFinalize: TSqlite3Finalize;
  fnBindInt64: TSqlite3BindInt64;
  fnBindDouble: TSqlite3BindDouble;
  fnBindText: TSqlite3BindText;
  fnBindBlob: TSqlite3BindBlob;
  fnBindNull: TSqlite3BindNull;
  fnColumnCount: TSqlite3ColumnCount;
  fnColumnType: TSqlite3ColumnType;
  fnColumnInt64: TSqlite3ColumnInt64;
  fnColumnDouble: TSqlite3ColumnDouble;
  fnColumnText: TSqlite3ColumnText;
  fnColumnBlob: TSqlite3ColumnBlob;
  fnColumnBytes: TSqlite3ColumnBytes;
  fnColumnName: TSqlite3ColumnName;
  fnBindParameterCount: TSqlite3BindParameterCount;
  fnBindParameterIndex: TSqlite3BindParameterIndex;
  fnBindParameterName: TSqlite3BindParameterName;
  fnErrmsg: TSqlite3Errmsg;
  fnChanges64: TSqlite3Changes64;
  fnTotalChanges64: TSqlite3TotalChanges64;
  fnLastInsertRowid: TSqlite3LastInsertRowid;
  fnExec: TSqlite3Exec;
  fnBusyTimeout: TSqlite3BusyTimeout;
  fnGetAutocommit: TSqlite3GetAutocommit;
  fnLibVersion: TSqlite3LibVersion;

const
  SQLITE_OK = 0;
  SQLITE_ROW = 100;
  SQLITE_DONE = 101;
  SQLITE_TRANSIENT = -1;

function TransientPtr: Pointer;
begin
  Result := Pointer(PtrInt(SQLITE_TRANSIENT));
end;

procedure LoadLib;

  function Need(const Sym: string): Pointer;
  begin
    Result := GetProcAddress(LibHandle, Sym);
    if Result = nil then
      raise ESqliteError.Create('libsqlite3 is missing ' + Sym +
        ' (SQLite 3.37 or newer is required)');
  end;

var
  Names: array[0..3] of string;
  I, Code: Integer;
  Found: Boolean;
begin
  { LibTried is set only after every symbol has loaded: a failed load
    raises again on the next call instead of leaving nil pointers. }
  if LibTried then
    Exit;
  Names[0] := 'libsqlite3.so.0';
  Names[1] := 'libsqlite3.so';
  Names[2] := 'libsqlite3.dylib';
  Names[3] := 'sqlite3.dll';
  Found := False;
  for I := 0 to 3 do
  begin
    LibHandle := LoadLibrary(PChar(Names[I]));
    if LibHandle <> 0 then
    begin
      Found := True;
      Break;
    end;
  end;
  if not Found then
    raise ESqliteError.Create(
      'libsqlite3 shared library not found');
  fnOpen := TSqlite3Open(Need('sqlite3_open'));
  fnClose := TSqlite3Close(Need('sqlite3_close'));
  fnCloseV2 := TSqlite3Close(Need('sqlite3_close_v2'));
  fnPrepareV2 := TSqlite3PrepareV2(
    Need('sqlite3_prepare_v2'));
  fnStep := TSqlite3Step(Need('sqlite3_step'));
  fnReset := TSqlite3Reset(Need('sqlite3_reset'));
  fnClearBindings := TSqlite3ClearBindings(
    Need('sqlite3_clear_bindings'));
  fnFinalize := TSqlite3Finalize(
    Need('sqlite3_finalize'));
  fnBindInt64 := TSqlite3BindInt64(
    Need('sqlite3_bind_int64'));
  fnBindDouble := TSqlite3BindDouble(
    Need('sqlite3_bind_double'));
  fnBindText := TSqlite3BindText(
    Need('sqlite3_bind_text'));
  fnBindBlob := TSqlite3BindBlob(
    Need('sqlite3_bind_blob'));
  fnBindNull := TSqlite3BindNull(
    Need('sqlite3_bind_null'));
  fnColumnCount := TSqlite3ColumnCount(
    Need('sqlite3_column_count'));
  fnColumnType := TSqlite3ColumnType(
    Need('sqlite3_column_type'));
  fnColumnInt64 := TSqlite3ColumnInt64(
    Need('sqlite3_column_int64'));
  fnColumnDouble := TSqlite3ColumnDouble(
    Need('sqlite3_column_double'));
  fnColumnText := TSqlite3ColumnText(
    Need('sqlite3_column_text'));
  fnColumnBlob := TSqlite3ColumnBlob(
    Need('sqlite3_column_blob'));
  fnColumnBytes := TSqlite3ColumnBytes(
    Need('sqlite3_column_bytes'));
  fnColumnName := TSqlite3ColumnName(
    Need('sqlite3_column_name'));
  fnBindParameterCount := TSqlite3BindParameterCount(
    Need('sqlite3_bind_parameter_count'));
  fnBindParameterIndex := TSqlite3BindParameterIndex(
    Need('sqlite3_bind_parameter_index'));
  fnBindParameterName := TSqlite3BindParameterName(
    Need('sqlite3_bind_parameter_name'));
  fnErrmsg := TSqlite3Errmsg(Need('sqlite3_errmsg'));
  fnChanges64 := TSqlite3Changes64(
    Need('sqlite3_changes64'));
  fnTotalChanges64 := TSqlite3TotalChanges64(
    Need('sqlite3_total_changes64'));
  fnLastInsertRowid := TSqlite3LastInsertRowid(
    Need('sqlite3_last_insert_rowid'));
  fnExec := TSqlite3Exec(Need('sqlite3_exec'));
  fnBusyTimeout := TSqlite3BusyTimeout(
    Need('sqlite3_busy_timeout'));
  fnGetAutocommit := TSqlite3GetAutocommit(
    Need('sqlite3_get_autocommit'));
  fnLibVersion := TSqlite3LibVersion(
    Need('sqlite3_libversion'));
  if (fnOpen = nil) or (fnPrepareV2 = nil) or (fnStep = nil) then
    raise ESqliteError.Create('libsqlite3 missing core symbols');
  { As CPython's _sqlite module does at import. Required for builds with
    SQLITE_OMIT_AUTOINIT (e.g. the copy bundled with AWS CLI on Windows),
    where sqlite3_open otherwise calls through an uninitialised mutex
    table; a harmless no-op everywhere else. }
  Code := TSqlite3Initialize(Need('sqlite3_initialize'))();
  if Code <> SQLITE_OK then
    raise ESqliteError.CreateFmt('sqlite3_initialize failed (%d)', [Code]);
  LibTried := True;
end;

function DbErrMsg(Db: Pointer): string;
var
  P: PChar;
begin
  Result := '';
  if Assigned(Db) and Assigned(fnErrmsg) then
  begin
    P := fnErrmsg(Db);
    if P <> nil then
      Result := P;
  end;
end;

procedure RaiseForCode(Db: Pointer; Code: Integer);
var
  Primary: Integer;
  Msg: string;
begin
  Primary := Code and $FF;
  Msg := DbErrMsg(Db);
  if Msg = '' then
    Msg := Format('sqlite error %d', [Code]);
  case Primary of
    19: raise EIntegrityError.Create(Msg);
    5, 6: raise EOperationalError.Create(Msg);
    25, 26: raise EProgrammingError.Create(Msg);
    20: raise EInternalError.Create(Msg);
    21: raise EDataError.Create(Msg);
  else
    raise EOperationalError.Create(Msg);
  end;
end;

procedure CheckCode(Db: Pointer; Code: Integer);
begin
  if Code <> SQLITE_OK then
    RaiseForCode(Db, Code);
end;

{ ---- value constructors ---- }

function SvNull: TSqliteValue;
begin
  Result.Kind := svkNull;
  Result.I := 0;
  Result.F := 0;
  Result.S := '';
  Result.B := nil;
end;

function SvInt(V: Int64): TSqliteValue;
begin
  Result := SvNull;
  Result.Kind := svkInt;
  Result.I := V;
end;

function SvFloat(V: Double): TSqliteValue;
begin
  Result := SvNull;
  Result.Kind := svkFloat;
  Result.F := V;
end;

function SvText(const V: string): TSqliteValue;
begin
  Result := SvNull;
  Result.Kind := svkText;
  Result.S := V;
end;

function SvBlob(const V: TByteArray): TSqliteValue;
var
  I: Integer;
begin
  Result := SvNull;
  Result.Kind := svkBlob;
  SetLength(Result.B, Length(V));
  for I := 0 to High(V) do
    Result.B[I] := V[I];
end;

function SvBool(V: Boolean): TSqliteValue;
begin
  if V then
    Result := SvInt(1)
  else
    Result := SvInt(0);
end;

function SqliteParam(const Name: string;
  const Value: TSqliteValue): TSqliteParam;
begin
  Result.Name := Name;
  Result.Value := Value;
end;

function SqliteLibVersion: string;
begin
  LoadLib;
  if Assigned(fnLibVersion) then
    Result := fnLibVersion()
  else
    Result := '';
end;

{ ---- Row ---- }

constructor TSqliteRow.Create(const Names: TStringArray;
  const Values: TSqliteValueArray);
var
  I: Integer;
begin
  inherited Create;
  SetLength(FNames, Length(Names));
  for I := 0 to High(Names) do
    FNames[I] := Names[I];
  SetLength(FValues, Length(Values));
  for I := 0 to High(Values) do
    FValues[I] := Values[I];
end;

function TSqliteRow.Len: Integer;
begin
  Result := Length(FValues);
end;

procedure TSqliteRow.Keys(out Names: TStringArray);
var
  I: Integer;
begin
  Names := nil;
  SetLength(Names, Length(FNames));
  for I := 0 to High(FNames) do
    Names[I] := FNames[I];
end;

function TSqliteRow.FindName(const Name: string): Integer;
var
  I: Integer;
begin
  Result := -1;
  for I := 0 to High(FNames) do
    if FNames[I] = Name then
      Exit(I);
end;

function TSqliteRow.ValueAt(Index: Integer): TSqliteValue;
var
  Idx: Integer;
begin
  Idx := Index;
  if Idx < 0 then
    Idx := Idx + Length(FValues);
  if (Idx < 0) or (Idx > High(FValues)) then
    raise ESqliteError.Create('tuple index out of range');
  Result := FValues[Idx];
end;

function TSqliteRow.ValueByName(const Name: string): TSqliteValue;
var
  Idx: Integer;
begin
  Idx := FindName(Name);
  if Idx < 0 then
    raise ESqliteError.Create('No item with that key');
  Result := FValues[Idx];
end;

function TSqliteRow.IsNullAt(Index: Integer): Boolean;
begin
  Result := ValueAt(Index).Kind = svkNull;
end;

function TSqliteRow.IsNullByName(const Name: string): Boolean;
begin
  Result := ValueByName(Name).Kind = svkNull;
end;

function TSqliteRow.AsIntAt(Index: Integer): Int64;
var
  V: TSqliteValue;
begin
  V := ValueAt(Index);
  if V.Kind = svkInt then
    Result := V.I
  else if V.Kind = svkFloat then
    Result := Trunc(V.F)
  else
    raise ESqliteError.Create('value is not an integer');
end;

function TSqliteRow.AsIntByName(const Name: string): Int64;
var
  Idx: Integer;
begin
  Idx := FindName(Name);
  if Idx < 0 then
    raise ESqliteError.Create('No item with that key');
  Result := AsIntAt(Idx);
end;

function TSqliteRow.AsFloatAt(Index: Integer): Double;
var
  V: TSqliteValue;
begin
  V := ValueAt(Index);
  if V.Kind = svkFloat then
    Result := V.F
  else if V.Kind = svkInt then
    Result := Double(V.I)
  else
    raise ESqliteError.Create('value is not a float');
end;

function TSqliteRow.AsFloatByName(const Name: string): Double;
var
  Idx: Integer;
begin
  Idx := FindName(Name);
  if Idx < 0 then
    raise ESqliteError.Create('No item with that key');
  Result := AsFloatAt(Idx);
end;

function TSqliteRow.AsTextAt(Index: Integer): string;
var
  V: TSqliteValue;
begin
  V := ValueAt(Index);
  if V.Kind = svkText then
    Result := V.S
  else
    raise ESqliteError.Create('value is not text');
end;

function TSqliteRow.AsTextByName(const Name: string): string;
var
  Idx: Integer;
begin
  Idx := FindName(Name);
  if Idx < 0 then
    raise ESqliteError.Create('No item with that key');
  Result := AsTextAt(Idx);
end;

{ ---- Connection ---- }

constructor TSqliteConnection.Create(const Database: string;
  TimeoutSec: Double = 5.0);
var
  Code: Integer;
begin
  inherited Create;
  LoadLib;
  FClosed := False;
  FIsolationLevel := '';
  FDb := nil;
  Code := fnOpen(PChar(Database), FDb);
  if Code <> SQLITE_OK then
  begin
    if Assigned(FDb) then
    begin
      RaiseForCode(FDb, Code);
    end;
    raise EOperationalError.Create(Format(
      'unable to open database file: %s', [Database]));
  end;
  if TimeoutSec >= 0 then
    fnBusyTimeout(FDb, Integer(Trunc(TimeoutSec * 1000)));
end;

destructor TSqliteConnection.Destroy;
begin
  if not FClosed then
    Close;
  inherited Destroy;
end;

function TSqliteConnection.GetClosed: Boolean;
begin
  Result := FClosed;
end;

function TSqliteConnection.GetInTransaction: Boolean;
begin
  if FClosed or (FDb = nil) then
    Result := False
  else
    Result := fnGetAutocommit(FDb) = 0;
end;

function TSqliteConnection.Cursor: TSqliteCursor;
begin
  if FClosed then
    raise EProgrammingError.Create(
      'Cannot operate on a closed database.');
  Result := TSqliteCursor.Create(Self);
end;

function TSqliteConnection.ExecuteSql(const Sql: string;
  const Params: array of TSqliteValue): TSqliteCursor;
begin
  Result := Cursor;
  Result.Execute(Sql, Params);
end;

procedure TSqliteConnection.ExecScript(const Sql: string);
var
  Cur: TSqliteCursor;
begin
  Cur := Cursor;
  try
    Cur.ExecScript(Sql);
  finally
    Cur.Free;
  end;
end;

procedure TSqliteConnection.Commit;
var
  Err: PChar;
  Code: Integer;
begin
  if FClosed then
    raise EProgrammingError.Create(
      'Cannot operate on a closed database.');
  if GetInTransaction then
  begin
    Err := nil;
    Code := fnExec(FDb, 'COMMIT', nil, nil, Err);
    CheckCode(FDb, Code);
  end;
end;

procedure TSqliteConnection.Rollback;
var
  Err: PChar;
  Code: Integer;
begin
  if FClosed then
    raise EProgrammingError.Create(
      'Cannot operate on a closed database.');
  if GetInTransaction then
  begin
    Err := nil;
    Code := fnExec(FDb, 'ROLLBACK', nil, nil, Err);
    CheckCode(FDb, Code);
  end;
end;

procedure TSqliteConnection.Close;
begin
  if FClosed then
    Exit;
  FClosed := True;
  if Assigned(FDb) then
  begin
    if Assigned(fnCloseV2) then
      fnCloseV2(FDb)
    else
      fnClose(FDb);
    FDb := nil;
  end;
end;

function TSqliteConnection.TotalChanges: Int64;
begin
  if FClosed or (FDb = nil) then
    Result := 0
  else
    Result := fnTotalChanges64(FDb);
end;

function SqlLiteral(const V: TSqliteValue): string;
var
  I: Integer;
  Hex: string;
begin
  case V.Kind of
    svkNull: Result := 'NULL';
    svkInt: Result := IntToStr(V.I);
    svkFloat: Result := Json.PythonFloatRepr(V.F);
    svkText:
    begin
      Result := '''';
      for I := 1 to Length(V.S) do
      begin
        if V.S[I] = '''' then
          Result := Result + ''''''
        else
          Result := Result + V.S[I];
      end;
      Result := Result + '''';
    end;
  else
  begin
    Hex := '';
    for I := 0 to High(V.B) do
      Hex := Hex + Format('%.2X', [V.B[I]]);
    Result := 'X' + Chr(39) + Hex + Chr(39);
  end;
  end;
end;

function QuoteIdent(const S: string): string;
var
  I: Integer;
begin
  Result := '"';
  for I := 1 to Length(S) do
  begin
    if S[I] = '"' then
      Result := Result + '""'
    else
      Result := Result + S[I];
  end;
  Result := Result + '"';
end;

function TSqliteConnection.IterDump(
  out Lines: TStringArray): Boolean;
var
  Cur: TSqliteCursor;
  Rows: TSqliteRowArray;
  R: TSqliteRow;
  I, J: Integer;
  SqlText, TableName, RowLine: string;
  Tables: TStringArray;
  TableSqls: TStringArray;
begin
  Lines := nil;
  if FClosed then
    raise EProgrammingError.Create(
      'Cannot operate on a closed database.');
  Cur := Cursor;
  try
    Cur.Execute(
      'SELECT name, sql FROM sqlite_master WHERE type=''table'' ' +
      'AND sql IS NOT NULL ORDER BY name', []);
    Cur.FetchAll(Rows);
    Tables := nil;
    TableSqls := nil;
    for I := 0 to High(Rows) do
    begin
      R := Rows[I];
      SetLength(Tables, Length(Tables) + 1);
      SetLength(TableSqls, Length(TableSqls) + 1);
      Tables[High(Tables)] := R.AsTextAt(0);
      TableSqls[High(TableSqls)] := R.AsTextAt(1);
    end;
  finally
    Cur.Free;
  end;
  SetLength(Lines, Length(Lines) + 1);
  Lines[High(Lines)] := 'BEGIN TRANSACTION;';
  for I := 0 to High(Tables) do
  begin
    SqlText := TableSqls[I];
    SetLength(Lines, Length(Lines) + 1);
    Lines[High(Lines)] := SqlText + ';';
    Cur := Cursor;
    try
      Cur.Execute('SELECT * FROM ' + QuoteIdent(Tables[I]), []);
      while Cur.FetchOne(R) do
      begin
        RowLine := 'INSERT INTO ' + QuoteIdent(Tables[I]) + ' VALUES(';
        for J := 0 to R.Len - 1 do
        begin
          if J > 0 then
            RowLine := RowLine + ',';
          RowLine := RowLine + SqlLiteral(R.ValueAt(J));
        end;
        RowLine := RowLine + ');';
        SetLength(Lines, Length(Lines) + 1);
        Lines[High(Lines)] := RowLine;
      end;
    finally
      Cur.Free;
    end;
  end;
  SetLength(Lines, Length(Lines) + 1);
  Lines[High(Lines)] := 'COMMIT;';
  Result := True;
end;

function SqliteConnect(const Database: string;
  TimeoutSec: Double = 5.0): TSqliteConnection;
begin
  Result := TSqliteConnection.Create(Database, TimeoutSec);
end;

{ ---- Cursor ---- }

constructor TSqliteCursor.Create(AConn: TSqliteConnection);
begin
  inherited Create;
  FConn := AConn;
  FStmt := nil;
  FClosed := False;
  FHasDesc := False;
  FDesc := nil;
  FRowCount := -1;
  FLastRowId := 0;
  FHasLastRowId := False;
  FArraysize := 1;
  FDone := True;
end;

destructor TSqliteCursor.Destroy;
begin
  if Assigned(FStmt) then
    fnFinalize(FStmt);
  FStmt := nil;
  inherited Destroy;
end;

function TSqliteCursor.GetClosed: Boolean;
begin
  Result := FClosed;
end;

procedure TSqliteCursor.CheckOpen;
begin
  if (FConn = nil) or FConn.GetClosed then
    raise EProgrammingError.Create(
      'Cannot operate on a closed database.');
  if FClosed then
    raise EProgrammingError.Create(
      'Cannot operate on a closed cursor.');
end;

procedure TSqliteCursor.Close;
begin
  if FClosed then
    Exit;
  FClosed := True;
  if Assigned(FStmt) then
  begin
    fnFinalize(FStmt);
    FStmt := nil;
  end;
end;

function TrimTailSql(const S: string): string;
var
  Hi: Integer;
begin
  Hi := Length(S);
  while (Hi >= 1) and (S[Hi] <= ' ') do
    Dec(Hi);
  Result := Copy(S, 1, Hi);
end;

procedure TSqliteCursor.Prepare(const Sql: string);
var
  Tail: PChar;
  Code: Integer;
  TailStr: string;
  NC, I: Integer;
  Kw: string;
  K: Integer;
begin
  CheckOpen;
  if Assigned(FStmt) then
  begin
    fnFinalize(FStmt);
    FStmt := nil;
  end;
  FHasDesc := False;
  FDesc := nil;
  FRowCount := -1;
  FDone := False;
  Tail := nil;
  Code := fnPrepareV2(FConn.FDb, PChar(Sql), -1, FStmt, Tail);
  if Code = SQLITE_OK then
  begin
    if Assigned(Tail) then
    begin
      TailStr := TrimTailSql(string(Tail));
      if (TailStr <> '') and (TailStr <> ';') then
        raise EProgrammingError.Create(
          'You can only execute one statement at a time.');
    end;
    if Assigned(FStmt) and (fnColumnCount(FStmt) > 0) then
    begin
      FDesc := nil;
      SetLength(FDesc, fnColumnCount(FStmt));
      NC := Length(FDesc);
      for I := 0 to NC - 1 do
      begin
        if fnColumnName(FStmt, I) <> nil then
          FDesc[I] := fnColumnName(FStmt, I)
        else
          FDesc[I] := '';
      end;
      FHasDesc := True;
    end;
    { DML detection for rowcount semantics (CPython: rowcount is
      -1 for SELECT/DDL, affected-rows for INSERT/UPDATE/DELETE) }
    Kw := '';
    K := 1;
    while (K <= Length(Sql)) and (Sql[K] <= ' ') do
      Inc(K);
    while (K <= Length(Sql)) and
      (((Sql[K] >= 'A') and (Sql[K] <= 'Z')) or
       ((Sql[K] >= 'a') and (Sql[K] <= 'z'))) do
    begin
      Kw := Kw + Sql[K];
      Inc(K);
    end;
    Kw := UpperCase(Kw);
    FIsDML := (Kw = 'INSERT') or (Kw = 'UPDATE') or
      (Kw = 'DELETE') or (Kw = 'REPLACE');
    NC := NC;
  end
  else
  begin
    if Assigned(FStmt) then
    begin
      fnFinalize(FStmt);
      FStmt := nil;
    end;
    RaiseForCode(FConn.FDb, Code);
  end;
end;

procedure BindValue(Stmt: Pointer; Idx: Integer;
  const V: TSqliteValue);
begin
  case V.Kind of
    svkNull: fnBindNull(Stmt, Idx);
    svkInt: fnBindInt64(Stmt, Idx, V.I);
    svkFloat: fnBindDouble(Stmt, Idx, V.F);
    svkText: fnBindText(Stmt, Idx, PChar(V.S),
      Length(V.S), TransientPtr);
    svkBlob:
      if Length(V.B) > 0 then
        fnBindBlob(Stmt, Idx, @V.B[0], Length(V.B), TransientPtr)
      else
        fnBindBlob(Stmt, Idx, nil, 0, TransientPtr);
  end;
end;

procedure TSqliteCursor.Execute(const Sql: string;
  const Params: array of TSqliteValue);
var
  Expected, I: Integer;
  DummyRow: TSqliteRow;
begin
  Prepare(Sql);
  Expected := fnBindParameterCount(FStmt);
  if Expected <> Length(Params) then
    raise EProgrammingError.Create(Format(
      'Incorrect number of bindings supplied. ' +
      'The current statement uses %d, and there are %d supplied.',
      [Expected, Length(Params)]));
  for I := 0 to High(Params) do
    BindValue(FStmt, I + 1, Params[I]);
  if not FHasDesc then
  begin
    while StepRow(DummyRow) do
      DummyRow.Free;
  end;
end;

procedure TSqliteCursor.ExecuteNamed(const Sql: string;
  const Params: array of TSqliteParam);
var
  Expected, I, Idx: Integer;
  DummyRow: TSqliteRow;
  PName: string;
  Bound: array of Boolean;
begin
  Prepare(Sql);
  Expected := fnBindParameterCount(FStmt);
  Bound := nil;
  SetLength(Bound, Expected + 1);
  for I := 0 to High(Params) do
  begin
    Idx := fnBindParameterIndex(FStmt,
      PChar(':' + Params[I].Name));
    if Idx = 0 then
      Idx := fnBindParameterIndex(FStmt,
        PChar('@' + Params[I].Name));
    if Idx = 0 then
      Idx := fnBindParameterIndex(FStmt,
        PChar('$' + Params[I].Name));
    if Idx = 0 then
      Continue; { extra dict keys are ignored, as in CPython }
    BindValue(FStmt, Idx, Params[I].Value);
    Bound[Idx] := True;
  end;
  { unbound parameters: named -> 'did not supply' (CPython),
    qmark -> incorrect-number-of-bindings }
  for I := 1 to Expected do
  begin
    if Bound[I] then
      Continue;
    PName := '';
    if Assigned(fnBindParameterName(FStmt, I)) then
      PName := fnBindParameterName(FStmt, I);
    if PName <> '' then
      raise EProgrammingError.Create(Format(
        'You did not supply a value for binding parameter %s.',
        [PName]))
    else
      raise EProgrammingError.Create(Format(
        'Incorrect number of bindings supplied. ' +
        'The current statement uses %d, and there are %d supplied.',
        [Expected, Length(Params)]));
  end;
  if not FHasDesc then
  begin
    while StepRow(DummyRow) do
      DummyRow.Free;
  end;
end;

procedure TSqliteCursor.FinishStep;
begin
  FDone := True;
  if FIsDML then
    FRowCount := Integer(fnChanges64(FConn.FDb));
  FLastRowId := fnLastInsertRowid(FConn.FDb);
  FHasLastRowId := True;
end;

function TSqliteCursor.StepRow(out Row: TSqliteRow): Boolean;
var
  Code: Integer;
  NC, I, J: Integer;
  Values: TSqliteValueArray;
  V: TSqliteValue;
  NBytes: Integer;
  TP, BP: PChar;
begin
  Row := nil;
  Result := False;
  if FDone or (FStmt = nil) then
    Exit;
  Code := fnStep(FStmt);
  if Code = SQLITE_ROW then
  begin
    NC := fnColumnCount(FStmt);
    SetLength(Values, NC);
    for I := 0 to NC - 1 do
    begin
      V := SvNull;
      case fnColumnType(FStmt, I) of
        1: V := SvInt(fnColumnInt64(FStmt, I));
        2: V := SvFloat(fnColumnDouble(FStmt, I));
        3:
        begin
          { NOTE: Move(PCharPtr, ...) copies from the pointer
            variable in FPC 3.2.2, not the pointee (probed);
            read byte-by-byte via PChar indexing instead. }
          V := SvText('');
          NBytes := fnColumnBytes(FStmt, I);
          SetLength(V.S, NBytes);
          TP := fnColumnText(FStmt, I);
          for J := 0 to NBytes - 1 do
            V.S[J + 1] := TP[J];
        end;
        4:
        begin
          V := SvNull;
          V.Kind := svkBlob;
          NBytes := fnColumnBytes(FStmt, I);
          SetLength(V.B, NBytes);
          BP := PChar(fnColumnBlob(FStmt, I));
          for J := 0 to NBytes - 1 do
            V.B[J] := Byte(Ord(BP[J]));
        end;
      end;
      Values[I] := V;
    end;
    Row := TSqliteRow.Create(FDesc, Values);
    Exit(True);
  end;
  if Code = SQLITE_DONE then
  begin
    FinishStep;
    Exit(False);
  end;
  RaiseForCode(FConn.FDb, Code);
end;

procedure TSqliteCursor.ExecuteMany(const Sql: string;
  const ParamSets: array of TSqliteValueArray);
var
  I, J, Expected, Total: Integer;
  Row: TSqliteRow;
  BeforeTotal: Int64;
begin
  CheckOpen;
  Prepare(Sql);
  if fnColumnCount(FStmt) > 0 then
  begin
    { CPython: executemany() can only execute DML statements.
      Detect SELECT-ish statements by column presence. }
    raise EProgrammingError.Create(
      'executemany() can only execute DML statements.');
  end;
  Expected := fnBindParameterCount(FStmt);
  Total := 0;
  for I := 0 to High(ParamSets) do
  begin
    if Length(ParamSets[I]) <> Expected then
      raise EProgrammingError.Create(Format(
        'Incorrect number of bindings supplied. ' +
        'The current statement uses %d, and there are %d supplied.',
        [Expected, Length(ParamSets[I])]));
    fnReset(FStmt);
    fnClearBindings(FStmt);
    for J := 0 to High(ParamSets[I]) do
      BindValue(FStmt, J + 1, ParamSets[I][J]);
    BeforeTotal := fnTotalChanges64(FConn.FDb);
    FDone := False;
    while StepRow(Row) do
      Row.Free;
    Inc(Total, Integer(fnTotalChanges64(FConn.FDb) - BeforeTotal));
  end;
  FRowCount := Total;
  FDone := True;
  FLastRowId := fnLastInsertRowid(FConn.FDb);
  FHasLastRowId := True;
end;

procedure TSqliteCursor.ExecScript(const Sql: string);
var
  Err: PChar;
  Code: Integer;
  BeforeTotal: Int64;
begin
  Err := nil;
  CheckOpen;
  if Assigned(FStmt) then
  begin
    fnFinalize(FStmt);
    FStmt := nil;
  end;
  FHasDesc := False;
  FDesc := nil;
  FRowCount := -1;
  FDone := True;
  BeforeTotal := fnTotalChanges64(FConn.FDb);
  Code := fnExec(FConn.FDb, PChar(Sql), nil, nil, Err);
  if Code <> SQLITE_OK then
    RaiseForCode(FConn.FDb, Code);
  FRowCount := Integer(fnTotalChanges64(FConn.FDb) - BeforeTotal);
end;

function TSqliteCursor.FetchOne(out Row: TSqliteRow): Boolean;
begin
  CheckOpen;
  Result := StepRow(Row);
end;

procedure TSqliteCursor.FetchMany(Count: Integer;
  out Rows: TSqliteRowArray);
var
  R: TSqliteRow;
begin
  CheckOpen;
  Rows := nil;
  while (Count < 0) or (Length(Rows) < Count) do
  begin
    if not StepRow(R) then
      Break;
    SetLength(Rows, Length(Rows) + 1);
    Rows[High(Rows)] := R;
  end;
end;

procedure TSqliteCursor.FetchManyDefault(
  out Rows: TSqliteRowArray);
begin
  FetchMany(FArraySize, Rows);
end;

procedure TSqliteCursor.FetchAll(out Rows: TSqliteRowArray);
begin
  FetchMany(-1, Rows);
end;

function TSqliteCursor.RowCount: Integer;
begin
  Result := FRowCount;
end;

function TSqliteCursor.HasDescription: Boolean;
begin
  Result := FHasDesc;
end;

procedure TSqliteCursor.Description(out Names: TStringArray);
var
  I: Integer;
begin
  Names := nil;
  if not FHasDesc then
    Exit;
  SetLength(Names, Length(FDesc));
  for I := 0 to High(FDesc) do
    Names[I] := FDesc[I];
end;

function TSqliteCursor.LastRowId: Int64;
begin
  Result := FLastRowId;
end;

function TSqliteCursor.HasLastRowId: Boolean;
begin
  Result := FHasLastRowId;
end;

function TSqliteCursor.GetArraySize: Integer;
begin
  Result := FArraysize;
end;

procedure TSqliteCursor.SetArraySize(N: Integer);
begin
  FArraySize := N;
end;

end.
