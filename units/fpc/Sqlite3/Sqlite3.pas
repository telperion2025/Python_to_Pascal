unit Sqlite3;

{ Sqlite3 - Free Pascal port of Python's sqlite3 package.

  Translated from CPython 3.12: the _sqlite3 extension module
  (Modules/_sqlite: util.c, statement.c, cursor.c, connection.c, row.c,
  blob.c, microprotocols.c, module.c) and the Python package around it
  (Lib/sqlite3/dbapi2.py and dump.py), in that order. The SQLite library
  is loaded at run time (libsqlite3.so.0, libsqlite3.dylib or
  sqlite3.dll) and called the way the C module calls it.

  Values:
  - A Python value is a TSqlValue: None, a bool, an int (Int64; a larger
    one is sqBigInt, kept as its digits, which binding refuses with the
    OverflowError of CPython), a float, a str (UTF-8), bytes, a tuple or a
    list (sqTuple, whose Items are the values), a dict with str keys
    (sqDict), a date or datetime of DateTimeX, or an object (sqObject, a
    TObject that the caller owns). Rows are tuples; a row_factory gives
    any value.
  - A callable is a method pointer of the type for its use: TSqlFunction,
    TSqlAggregate classes, TSqlCollation, TSqlAuthorizer, TSqlProgress,
    TSqlTrace, TSqlAdapter, TSqlConverter, TSqlRowFactory and
    TSqlTextFactory. A Pascal exception that a callback raises is the
    Python exception that the callback raised in CPython.
  - Types for adapters are TSqlType: a kind of value, or the class of an
    object (adapt() looks for the exact class, as type(obj) does).
    __conform__ is the virtual Conform of TSqlConformable; the protocol is
    always PrepareProtocol.

  Adaptations:
  - A cursor, a row, a blob and a connection are freed by their owner;
    the weak references of the C module are not needed. Cursors and
    blobs are freed before their connection; the cursors that Execute,
    ExecuteMany and ExecuteScript of the connection make belong to the
    connection, which frees them. A Row that TSqliteRow.Factory makes
    belongs to the caller. Statements are reference-counted, as the C
    objects are: the cache and each cursor that uses one hold a
    reference. Connection.__call__ is NewStatement: the caller Releases
    the Statement, which can do nothing else in Python either.
  - The exception that a collation raises is kept, as PyErr_Occurred()
    is, until the step ends; the PyErr_Print of a failed step after a
    callback's exception goes to SqliteUnraisableHook too. A slice of a
    blob with a negative step raises the SystemError that the C module
    lets out (ESqliteSystemError).
  - DateFromTicks, TimeFromTicks and TimestampFromTicks use the local
    offset of now that SysUtils knows (GetLocalTimeOffset).
  - The statement cache is a least-recently-used list of cache_size
    statements, as functools.lru_cache is with that maxsize.
  - The exceptions that print_or_clear_traceback writes with
    enable_callback_tracebacks go to SqliteUnraisableHook, which by
    default writes "Exception ignored in: " and the exception to the
    standard error; the "in" part is the name of the callback's kind.
  - iterdump returns the lines of the dump in an array; register_adapter
    of the base types (int, float, str, bytearray) makes every value go
    through adapt(), as BaseTypeAdapted does.
  - Connection.cursor(factory) takes a class of TSqliteCursor. The factory
    of connect() is a class too, or a function: see SqliteConnect.
  - check_same_thread compares GetCurrentThreadId.
  - The deprecated adapters and converters of dbapi2 (date, datetime,
    "date" and "timestamp") warn through Warnings, as CPython does. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, Classes, PyTypes, PyErrors, DateTimeX;

{$I sqlite3_constants.inc}

const
  PARSE_DECLTYPES = 1;
  PARSE_COLNAMES = 2;
  LEGACY_TRANSACTION_CONTROL = -1;
  { dbapi2 }
  paramstyle = 'qmark';
  apilevel = '2.0';
  { _deprecated_version }
  SqliteModuleVersion = '2.6.0';

type
  { SystemError, which the C module lets out of a negative slice of a
    blob }
  ESqliteSystemError = class(EPyError)
  public
    function PyName: string; override;
  end;

  { sqlite3.Warning }
  ESqliteWarning = class(EPyError)
  public
    function PyName: string; override;
  end;

  { sqlite3.Error, with sqlite_errorcode and sqlite_errorname }
  ESqliteError = class(EPyError)
  public
    HasErrorCode: Boolean;
    SqliteErrorCode: Integer;
    SqliteErrorName: string;
    function PyName: string; override;
  end;
  ESqliteErrorClass = class of ESqliteError;

  EInterfaceError = class(ESqliteError)
  public
    function PyName: string; override;
  end;
  EDatabaseError = class(ESqliteError)
  public
    function PyName: string; override;
  end;
  EDataError = class(EDatabaseError)
  public
    function PyName: string; override;
  end;
  EOperationalError = class(EDatabaseError)
  public
    function PyName: string; override;
  end;
  EIntegrityError = class(EDatabaseError)
  public
    function PyName: string; override;
  end;
  EInternalError = class(EDatabaseError)
  public
    function PyName: string; override;
  end;
  EProgrammingError = class(EDatabaseError)
  public
    function PyName: string; override;
  end;
  ENotSupportedError = class(EDatabaseError)
  public
    function PyName: string; override;
  end;

  TSqlKind = (sqNone, sqBool, sqInt, sqBigInt, sqFloat, sqStr, sqBytes,
    sqByteArray, sqTuple, sqList, sqDict, sqDate, sqDateTime, sqObject);

  { a Python value }
  TSqlValue = record
    Kind: TSqlKind;
    I: Int64;
    F: Double;
    { str (UTF-8), bytes, or the digits of a big int }
    S: RawByteString;
    { the items of a tuple, a list or a dict }
    Items: array of TSqlValue;
    { the keys of a dict }
    Keys: TStringArray;
    Date: TDateTimeRec;
    Obj: TObject;
  end;
  PSqlValue = ^TSqlValue;

  { a type for register_adapter: a kind, or the class of an object }
  TSqlType = record
    Kind: TSqlKind;
    Cls: TClass;
  end;

  TSqliteConnection = class;
  TSqliteCursor = class;

  { obj.__conform__(PrepareProtocol): False for None }
  TSqlConformable = class
  public
    function Conform(out Adapted: TSqlValue): Boolean; virtual; abstract;
    { the type in the text of an error: the class if it is not overridden }
    function TypeName: string; virtual;
  end;

  TSqlFunction = function(const Args: TSqlValue): TSqlValue of object;
  { an aggregate class: step(), finalize(), and for a window function
    value() and inverse(). A method that is not overridden raises
    AttributeError, as a method the Python class does not define. }
  TSqlAggregate = class
  public
    constructor Create; virtual;
    procedure Step(const Args: TSqlValue); virtual;
    function Finalize: TSqlValue; virtual;
    function Value: TSqlValue; virtual;
    procedure Inverse(const Args: TSqlValue); virtual;
  end;
  TSqlAggregateClass = class of TSqlAggregate;
  { makes the aggregate for a group, where a class is not enough }
  TSqlAggregateFactory = function: TSqlAggregate of object;
  TSqlCollation = function(const A, B: string): TSqlValue of object;
  { authorizer(action, arg1, arg2, dbname, source): None arguments are
    sqNone }
  TSqlAuthorizer = function(Action: Integer; const Arg1, Arg2, DbName,
    Source: TSqlValue): TSqlValue of object;
  TSqlProgress = function: TSqlValue of object;
  TSqlTrace = procedure(const Statement: string) of object;
  TSqlAdapter = function(const V: TSqlValue): TSqlValue of object;
  TSqlConverter = function(const Data: RawByteString): TSqlValue of object;
  TSqlRowFactory = function(Cursor: TSqliteCursor;
    const Row: TSqlValue): TSqlValue of object;
  TSqlBackupProgress = procedure(Status, Remaining, PageCount: Integer)
    of object;
  TSqliteUnraisableHook = procedure(E: Exception; const Where: string);

  TSqlTextFactoryKind = (tfStr, tfBytes, tfByteArray, tfCallable);

  TAutocommitMode = (acLegacy, acEnabled, acDisabled);

  TSqliteBlob = class;

  { _sqlite3.Statement }
  TSqliteStatement = class
  private
    FRefs: Integer;
  public
    St: Pointer;
    IsDml: Boolean;
    destructor Destroy; override;
    { the reference counts of the C module: the cache and each cursor
      that uses the statement hold one }
    function AddRef: TSqliteStatement;
    procedure Release;
  end;

  { callback_context }
  TCallbackContext = class
  public
    Conn: TSqliteConnection;
    Func: TSqlFunction;
    AggClass: TSqlAggregateClass;
    AggFactory: TSqlAggregateFactory;
    Collation: TSqlCollation;
    Authorizer: TSqlAuthorizer;
    Progress: TSqlProgress;
    Trace: TSqlTrace;
    { what an unraisable exception was "ignored in" }
    Where: string;
  end;

  TSqliteCursorClass = class of TSqliteCursor;

  { _sqlite3.Connection }
  TSqliteConnection = class
  private
    FDb: Pointer;
    FInitialized: Boolean;
    FDetectTypes: Integer;
    { nil for None }
    FIsolationLevel: PChar;
    FIsolationText: string;
    FCheckSameThread: Boolean;
    FThreadIdent: TThreadID;
    FAutocommit: TAutocommitMode;
    FCacheSize: Integer;
    FCacheSql: TStringArray;
    FCacheStmt: array of TSqliteStatement;
    FBlobs: TList;
    FOwnCursors: TList;
    FTraceCtx, FProgressCtx, FAuthorizerCtx: TCallbackContext;
    FContexts: TList;
    function GetDb: Pointer;
    function GetIsolationLevel: string;
    function GetHasIsolationLevel: Boolean;
    procedure SetIsolationLevelValue(const V: TSqlValue);
    function GetTotalChanges: Int64;
    function GetInTransaction: Boolean;
    function GetAutocommit: TSqlValue;
    procedure SetAutocommit(const V: TSqlValue);
    procedure ExecStmt(const Sql: string);
    function NewContext: TCallbackContext;
    procedure AddWindowFunction(const Name: string; NumParams: Integer;
      Ctx: TCallbackContext);
    procedure AddAggregate(const Name: string; NArg: Integer;
      Ctx: TCallbackContext);
    procedure SetCallbackContext(var Ctx: TCallbackContext;
      NewCtx: TCallbackContext);
    procedure DoClose;
  public
    RowFactory: TSqlRowFactory;
    TextFactoryKind: TSqlTextFactoryKind;
    TextFactory: TSqlConverter;
    { Connection.__init__; Autocommit: True, False or
      LEGACY_TRANSACTION_CONTROL. IsolationLevel is sqNone or a str. }
    constructor Create(const Database: string; Timeout: Double;
      DetectTypes: Integer; const IsolationLevel: TSqlValue;
      CheckSameThread: Boolean; CachedStatements: Integer; Uri: Boolean;
      const Autocommit: TSqlValue); virtual;
    destructor Destroy; override;
    { connection(sql): a new statement, which the caller Releases }
    function NewStatement(const Sql: string): TSqliteStatement;
    { the statement cache: statement_cache(sql) }
    function GetStatement(const Sql: string): TSqliteStatement;
    function Cursor(Factory: TSqliteCursorClass = nil): TSqliteCursor;
    function BlobOpen(const Table, Column: string; Row: Int64;
      ReadOnly: Boolean = False; const Name: string = 'main'):
      TSqliteBlob;
    procedure Close;
    procedure Commit;
    procedure Rollback;
    procedure CreateFunction(const Name: string; NArg: Integer;
      Func: TSqlFunction; Deterministic: Boolean = False);
    procedure CreateWindowFunction(const Name: string; NumParams: Integer;
      AggregateClass: TSqlAggregateClass); overload;
    procedure CreateWindowFunction(const Name: string; NumParams: Integer;
      Factory: TSqlAggregateFactory); overload;
    procedure CreateAggregate(const Name: string; NArg: Integer;
      AggregateClass: TSqlAggregateClass); overload;
    procedure CreateAggregate(const Name: string; NArg: Integer;
      Factory: TSqlAggregateFactory); overload;
    procedure SetAuthorizer(Callable: TSqlAuthorizer);
    procedure SetProgressHandler(Callable: TSqlProgress; N: Integer);
    procedure SetTraceCallback(Callable: TSqlTrace);
    procedure EnableLoadExtension(OnOff: Boolean);
    procedure LoadExtension(const Name: string; const EntryPoint: string =
      ''; HasEntryPoint: Boolean = False);
    { these three make a cursor that the connection owns }
    function Execute(const Sql: string): TSqliteCursor; overload;
    function Execute(const Sql: string;
      const Parameters: TSqlValue): TSqliteCursor; overload;
    function ExecuteMany(const Sql: string;
      const SeqOfParameters: TSqlValue): TSqliteCursor;
    function ExecuteScript(const Script: string): TSqliteCursor;
    procedure CreateCollation(const Name: string; Callable: TSqlCollation);
    procedure Interrupt;
    function IterDump: TStringArray;
    procedure Backup(Target: TSqliteConnection; Pages: Integer = -1;
      Progress: TSqlBackupProgress = nil; const Name: string = 'main';
      Sleep: Double = 0.250);
    function Serialize(const Name: string = 'main'): RawByteString;
    procedure Deserialize(const Data: RawByteString;
      const Name: string = 'main');
    { __enter__ and __exit__: ExcHappened for an exception in the with
      block; returns False }
    function Enter: TSqliteConnection;
    function ExitContext(ExcHappened: Boolean): Boolean;
    function SetLimit(Category, Limit: Integer): Integer;
    function GetLimit(Category: Integer): Integer;
    procedure SetConfig(Op: Integer; Enable: Boolean = True);
    function GetConfig(Op: Integer): Boolean;
    { pysqlite_check_thread, pysqlite_check_connection }
    procedure CheckThread;
    procedure CheckConnection;
    property Db: Pointer read GetDb;
    property DetectTypes: Integer read FDetectTypes;
    { isolation_level: HasIsolationLevel False for None }
    property IsolationLevel: string read GetIsolationLevel;
    property HasIsolationLevel: Boolean read GetHasIsolationLevel;
    procedure SetIsolationLevel(const V: TSqlValue);
    property TotalChanges: Int64 read GetTotalChanges;
    property InTransaction: Boolean read GetInTransaction;
    { True, False or the int LEGACY_TRANSACTION_CONTROL }
    property Autocommit: TSqlValue read GetAutocommit write SetAutocommit;
    property Initialized: Boolean read FInitialized;
  end;
  TSqliteConnectionClass = class of TSqliteConnection;

  { _sqlite3.Cursor }
  TSqliteCursor = class
  private
    FConnection: TSqliteConnection;
    FStatement: TSqliteStatement;
    FRowCastMap: array of TSqlConverter;
    FHasRowCastMap: Boolean;
    FDescription: TStringArray;
    FHasDescription: Boolean;
    FLastRowId: Int64;
    FHasLastRowId: Boolean;
    FRowCount: Int64;
    FClosed, FLocked, FInitialized: Boolean;
    procedure CheckCursorLocked;
    procedure CheckCursor;
    procedure ClearStatement;
    function BuildRowCastMap: Boolean;
    function BuildColumnName(ColName: PChar): string;
    function FetchOneRow: TSqlValue;
    procedure BindParameters(Stmt: TSqliteStatement;
      const Parameters: TSqlValue);
    procedure QueryExecute(Multiple: Boolean; const Operation: string;
      const Second: TSqlValue; HasSecond: Boolean);
  public
    ArraySize: Integer;
    RowFactory: TSqlRowFactory;
    constructor Create(AConnection: TSqliteConnection); virtual;
    destructor Destroy; override;
    function Execute(const Sql: string): TSqliteCursor; overload;
    function Execute(const Sql: string;
      const Parameters: TSqlValue): TSqliteCursor; overload;
    function ExecuteMany(const Sql: string;
      const SeqOfParameters: TSqlValue): TSqliteCursor;
    function ExecuteScript(const Script: string): TSqliteCursor;
    { __next__: False at StopIteration }
    function Next(out Row: TSqlValue): Boolean;
    { fetchone(): False for None }
    function FetchOne(out Row: TSqlValue): Boolean;
    { a list of rows }
    function FetchMany: TSqlValue; overload;
    function FetchMany(Size: Integer): TSqlValue; overload;
    function FetchAll: TSqlValue;
    procedure SetInputSizes(const Sizes: TSqlValue);
    procedure SetOutputSize(Size: Integer);
    procedure Close;
    property Connection: TSqliteConnection read FConnection;
    { description: HasDescription False for None; the other six items of
      each column are None }
    property HasDescription: Boolean read FHasDescription;
    property Description: TStringArray read FDescription;
    property LastRowId: Int64 read FLastRowId;
    property HasLastRowId: Boolean read FHasLastRowId;
    property RowCount: Int64 read FRowCount;
    property Closed: Boolean read FClosed;
  end;

  { _sqlite3.Row }
  TSqliteRow = class
  private
    FData: TSqlValue;
    FDescription: TStringArray;
    FHasDescription: Boolean;
  public
    constructor Create(Cursor: TSqliteCursor; const Data: TSqlValue);
    { row[i], with negative indexes from the end }
    function Item(Index: Integer): TSqlValue;
    { row['name'], ASCII case ignored }
    function ItemByName(const Key: string): TSqlValue;
    function Len: Integer;
    function Keys: TStringArray;
    function Equals(Obj: TObject): Boolean; override;
    property Data: TSqlValue read FData;
    { a row_factory that makes these rows }
    class function Factory(Cursor: TSqliteCursor;
      const Row: TSqlValue): TSqlValue;
  end;

  { _sqlite3.Blob }
  TSqliteBlob = class
  private
    FConnection: TSqliteConnection;
    FBlob: Pointer;
    FOffset: Integer;
    procedure CheckBlob;
    procedure SetError(Rc: Integer);
    function ReadSingle(Offset: Integer): Integer;
    function ReadMultiple(Length, Offset: Integer): RawByteString;
    procedure InnerWrite(const Buf: RawByteString; Offset: Integer);
    procedure CloseBlob;
    function SubscriptIndex(I: Int64): Integer;
  public
    destructor Destroy; override;
    procedure Close;
    function Read(Length: Integer = -1): RawByteString;
    procedure Write(const Data: RawByteString);
    procedure Seek(Offset: Integer; Origin: Integer = 0);
    function Tell: Integer;
    function Enter: TSqliteBlob;
    function ExitContext: Boolean;
    function Len: Integer;
    { blob[i] }
    function GetItem(Index: Int64): Integer;
    { blob[start:stop:step]; HasStart False for None, ... }
    function GetSlice(HasStart: Boolean; Start: Int64; HasStop: Boolean;
      Stop: Int64; Step: Int64 = 1): RawByteString;
    { blob[i] = value }
    procedure SetItem(Index: Int64; const Value: TSqlValue);
    procedure SetSlice(HasStart: Boolean; Start: Int64; HasStop: Boolean;
      Stop: Int64; Step: Int64; const Value: RawByteString);
  end;

{ ---- the module ---- }

type
  { the arguments of connect() }
  TSqliteConnectArgs = record
    Database: string;
    Timeout: Double;
    DetectTypes: Integer;
    IsolationLevel: TSqlValue;
    CheckSameThread: Boolean;
    CachedStatements: Integer;
    Uri: Boolean;
    Autocommit: TSqlValue;
  end;
  { a function as the factory of connect() }
  TSqliteFactory = function(const Args: TSqliteConnectArgs):
    TSqliteConnection of object;

{ the arguments with Python's default values }
function SqliteConnectArgs(const Database: string): TSqliteConnectArgs;
{ connect() with a function as the factory; nil is the usual class }
function SqliteConnect(const Args: TSqliteConnectArgs;
  AFactory: TSqliteFactory = nil): TSqliteConnection; overload;
{ connect(): a TSqliteConnection, or AFactory's class }
function SqliteConnect(const Database: string; Timeout: Double = 5.0;
  DetectTypes: Integer = 0): TSqliteConnection; overload;
function SqliteConnect(const Database: string; Timeout: Double;
  DetectTypes: Integer; const IsolationLevel: TSqlValue;
  CheckSameThread: Boolean = True; AFactory: TSqliteConnectionClass = nil;
  CachedStatements: Integer = 128; Uri: Boolean = False): TSqliteConnection;
  overload;
function SqliteConnect(const Database: string; Timeout: Double;
  DetectTypes: Integer; const IsolationLevel: TSqlValue;
  CheckSameThread: Boolean; AFactory: TSqliteConnectionClass;
  CachedStatements: Integer; Uri: Boolean;
  const Autocommit: TSqlValue): TSqliteConnection; overload;
function CompleteStatement(const Statement: string): Boolean;
procedure RegisterAdapter(const AType: TSqlType; Adapter: TSqlAdapter);
procedure RegisterConverter(const TypeName: string;
  Converter: TSqlConverter);
procedure EnableCallbackTracebacks(Enable: Boolean);
{ adapt(obj[, alt]) }
function Adapt(const Obj: TSqlValue): TSqlValue; overload;
function Adapt(const Obj, Alt: TSqlValue): TSqlValue; overload;
{ the converters dict: the upper-case names }
function ConverterNames: TStringArray;
function SqliteVersion: string;
function SqliteVersionInfo: TInt64Array;
function ThreadSafety: Integer;
{ pysqlite_error_name(): '' for an unknown code }
function SqliteErrorName(Code: Integer): string;

var
  SqliteUnraisableHook: TSqliteUnraisableHook;

{ ---- values ---- }

function SqlNone: TSqlValue;
function SqlBool(V: Boolean): TSqlValue;
function SqlInt(V: Int64): TSqlValue;
{ an int from its digits: a big one when it does not fit in Int64 }
function SqlIntText(const Digits: string): TSqlValue;
function SqlFloat(V: Double): TSqlValue;
function SqlStr(const V: string): TSqlValue;
function SqlBytes(const V: RawByteString): TSqlValue;
function SqlByteArray(const V: RawByteString): TSqlValue;
function SqlTuple(const Items: array of TSqlValue): TSqlValue;
function SqlList(const Items: array of TSqlValue): TSqlValue;
function SqlDict(const Keys: array of string;
  const Items: array of TSqlValue): TSqlValue;
function SqlDate(const D: TDateRec): TSqlValue;
function SqlDateTime(const DT: TDateTimeRec): TSqlValue;
function SqlObject(Obj: TObject): TSqlValue;
{ adds an item to a tuple or a list }
procedure SqlAppend(var Seq: TSqlValue; const Item: TSqlValue);
function SqlTypeOfKind(Kind: TSqlKind): TSqlType;
function SqlTypeOfClass(Cls: TClass): TSqlType;
{ repr() }
function SqlRepr(const V: TSqlValue): string;
{ type(v).__name__ }
function SqlTypeName(const V: TSqlValue): string;
function SqlEqual(const A, B: TSqlValue): Boolean;

{ ---- dbapi2 ---- }

function DateFromTicks(Ticks: Double): TSqlValue;
function TimeFromTicks(Ticks: Double): TTimeRec;
function TimestampFromTicks(Ticks: Double): TSqlValue;
{ Binary = memoryview: the bytes }
function Binary(const Data: RawByteString): TSqlValue;

implementation

uses
  DynLibs, Math, Warnings, Json, Codecs, PyAudit;

{ ---- libsqlite3 ---- }

type
  { what the library calls back; all in the way of C }
  TFuncCb = procedure(Ctx: Pointer; Argc: Integer; Argv: PPointer); cdecl;
  TFinalCb = procedure(Ctx: Pointer); cdecl;
  TDestroyCb = procedure(P: Pointer); cdecl;
  TCollCb = function(P: Pointer; L1: Integer; D1: Pointer; L2: Integer;
    D2: Pointer): Integer; cdecl;
  TAuthCb = function(P: Pointer; Action: Integer; A1, A2, A3, A4: PChar):
    Integer; cdecl;
  TProgCb = function(P: Pointer): Integer; cdecl;
  TTraceCb = function(T: LongWord; Ctx, P, X: Pointer): Integer; cdecl;

var
  { the functions of the library, found when it is first needed }
  LibHandle: TLibHandle;
  LibLoaded: Boolean;
  sqlite3_initialize: function: Integer; cdecl;
  sqlite3_open_v2: function(Filename: PChar; var Db: Pointer;
    Flags: Integer; Vfs: PChar): Integer; cdecl;
  sqlite3_close_v2: function(Db: Pointer): Integer; cdecl;
  sqlite3_busy_timeout: function(Db: Pointer; Ms: Integer): Integer; cdecl;
  sqlite3_prepare_v2: function(Db: Pointer; Sql: PChar; NByte: Integer;
    var Stmt: Pointer; Tail: PPChar): Integer; cdecl;
  sqlite3_step: function(Stmt: Pointer): Integer; cdecl;
  sqlite3_reset: function(Stmt: Pointer): Integer; cdecl;
  sqlite3_finalize: function(Stmt: Pointer): Integer; cdecl;
  sqlite3_stmt_busy: function(Stmt: Pointer): Integer; cdecl;
  sqlite3_stmt_readonly: function(Stmt: Pointer): Integer; cdecl;
  sqlite3_db_handle: function(Stmt: Pointer): Pointer; cdecl;
  sqlite3_bind_int64: function(Stmt: Pointer; I: Integer; V: Int64):
    Integer; cdecl;
  sqlite3_bind_double: function(Stmt: Pointer; I: Integer; V: Double):
    Integer; cdecl;
  sqlite3_bind_text: function(Stmt: Pointer; I: Integer; T: PChar;
    N: Integer; D: Pointer): Integer; cdecl;
  sqlite3_bind_blob: function(Stmt: Pointer; I: Integer; B: Pointer;
    N: Integer; D: Pointer): Integer; cdecl;
  sqlite3_bind_null: function(Stmt: Pointer; I: Integer): Integer; cdecl;
  sqlite3_bind_parameter_count: function(Stmt: Pointer): Integer; cdecl;
  sqlite3_bind_parameter_name: function(Stmt: Pointer; I: Integer): PChar;
    cdecl;
  sqlite3_column_count: function(Stmt: Pointer): Integer; cdecl;
  sqlite3_data_count: function(Stmt: Pointer): Integer; cdecl;
  sqlite3_column_type: function(Stmt: Pointer; C: Integer): Integer; cdecl;
  sqlite3_column_int64: function(Stmt: Pointer; C: Integer): Int64; cdecl;
  sqlite3_column_double: function(Stmt: Pointer; C: Integer): Double;
    cdecl;
  sqlite3_column_text: function(Stmt: Pointer; C: Integer): PChar; cdecl;
  sqlite3_column_blob: function(Stmt: Pointer; C: Integer): Pointer; cdecl;
  sqlite3_column_bytes: function(Stmt: Pointer; C: Integer): Integer;
    cdecl;
  sqlite3_column_name: function(Stmt: Pointer; C: Integer): PChar; cdecl;
  sqlite3_column_decltype: function(Stmt: Pointer; C: Integer): PChar;
    cdecl;
  sqlite3_errcode: function(Db: Pointer): Integer; cdecl;
  sqlite3_extended_errcode: function(Db: Pointer): Integer; cdecl;
  sqlite3_errmsg: function(Db: Pointer): PChar; cdecl;
  sqlite3_errstr: function(Rc: Integer): PChar; cdecl;
  sqlite3_changes: function(Db: Pointer): Integer; cdecl;
  sqlite3_total_changes: function(Db: Pointer): Integer; cdecl;
  sqlite3_last_insert_rowid: function(Db: Pointer): Int64; cdecl;
  sqlite3_exec: function(Db: Pointer; Sql: PChar; Cb: Pointer; Arg: Pointer;
    ErrMsg: PPChar): Integer; cdecl;
  sqlite3_get_autocommit: function(Db: Pointer): Integer; cdecl;
  sqlite3_libversion: function: PChar; cdecl;
  sqlite3_libversion_number: function: Integer; cdecl;
  sqlite3_threadsafe: function: Integer; cdecl;
  sqlite3_limit: function(Db: Pointer; Id, NewVal: Integer): Integer; cdecl;
  sqlite3_complete: function(Sql: PChar): Integer; cdecl;
  sqlite3_stricmp: function(A, B: PChar): Integer; cdecl;
  sqlite3_interrupt: procedure(Db: Pointer); cdecl;
  sqlite3_sleep: function(Ms: Integer): Integer; cdecl;
  sqlite3_free: procedure(P: Pointer); cdecl;
  sqlite3_malloc64: function(N: QWord): Pointer; cdecl;
  sqlite3_create_function_v2: function(Db: Pointer; Name: PChar;
    NArg, Flags: Integer; App: Pointer; XFunc, XStep: TFuncCb;
    XFinal: TFinalCb; XDestroy: TDestroyCb): Integer; cdecl;
  sqlite3_create_window_function: function(Db: Pointer; Name: PChar;
    NArg, Flags: Integer; App: Pointer; XStep: TFuncCb; XFinal,
    XValue: TFinalCb; XInverse: TFuncCb; XDestroy: TDestroyCb): Integer;
    cdecl;
  sqlite3_create_collation_v2: function(Db: Pointer; Name: PChar;
    Rep: Integer; Arg: Pointer; Cmp: TCollCb; Destroy: TDestroyCb):
    Integer; cdecl;
  sqlite3_set_authorizer: function(Db: Pointer; Cb: TAuthCb; Arg: Pointer):
    Integer; cdecl;
  sqlite3_progress_handler: procedure(Db: Pointer; N: Integer; Cb: TProgCb;
    Arg: Pointer); cdecl;
  sqlite3_trace_v2: function(Db: Pointer; Mask: LongWord; Cb: TTraceCb;
    Ctx: Pointer): Integer; cdecl;
  sqlite3_expanded_sql: function(Stmt: Pointer): PChar; cdecl;
  sqlite3_user_data: function(Ctx: Pointer): Pointer; cdecl;
  sqlite3_context_db_handle: function(Ctx: Pointer): Pointer; cdecl;
  sqlite3_aggregate_context: function(Ctx: Pointer; N: Integer): Pointer;
    cdecl;
  sqlite3_result_null: procedure(Ctx: Pointer); cdecl;
  sqlite3_result_int64: procedure(Ctx: Pointer; V: Int64); cdecl;
  sqlite3_result_double: procedure(Ctx: Pointer; V: Double); cdecl;
  sqlite3_result_text: procedure(Ctx: Pointer; T: PChar; N: Integer;
    D: Pointer); cdecl;
  sqlite3_result_blob: procedure(Ctx: Pointer; B: Pointer; N: Integer;
    D: Pointer); cdecl;
  sqlite3_result_error: procedure(Ctx: Pointer; Msg: PChar; N: Integer);
    cdecl;
  sqlite3_result_error_nomem: procedure(Ctx: Pointer); cdecl;
  sqlite3_result_error_toobig: procedure(Ctx: Pointer); cdecl;
  sqlite3_value_type: function(V: Pointer): Integer; cdecl;
  sqlite3_value_int64: function(V: Pointer): Int64; cdecl;
  sqlite3_value_double: function(V: Pointer): Double; cdecl;
  sqlite3_value_text: function(V: Pointer): PChar; cdecl;
  sqlite3_value_blob: function(V: Pointer): Pointer; cdecl;
  sqlite3_value_bytes: function(V: Pointer): Integer; cdecl;
  sqlite3_blob_open: function(Db: Pointer; DbName, Table, Column: PChar;
    Row: Int64; Flags: Integer; var Blob: Pointer): Integer; cdecl;
  sqlite3_blob_close: function(Blob: Pointer): Integer; cdecl;
  sqlite3_blob_bytes: function(Blob: Pointer): Integer; cdecl;
  sqlite3_blob_read: function(Blob: Pointer; Buf: Pointer; N,
    Offset: Integer): Integer; cdecl;
  sqlite3_blob_write: function(Blob: Pointer; Buf: Pointer; N,
    Offset: Integer): Integer; cdecl;
  sqlite3_backup_init: function(Dest: Pointer; DestName: PChar;
    Source: Pointer; SourceName: PChar): Pointer; cdecl;
  sqlite3_backup_step: function(B: Pointer; N: Integer): Integer; cdecl;
  sqlite3_backup_finish: function(B: Pointer): Integer; cdecl;
  sqlite3_backup_remaining: function(B: Pointer): Integer; cdecl;
  sqlite3_backup_pagecount: function(B: Pointer): Integer; cdecl;
  sqlite3_db_config: function(Db: Pointer; Op: Integer; A: Integer;
    B: PInteger): Integer; cdecl;
  { optional }
  sqlite3_serialize: function(Db: Pointer; Schema: PChar; Size: PInt64;
    Flags: LongWord): Pointer; cdecl;
  sqlite3_deserialize: function(Db: Pointer; Schema: PChar; Data: Pointer;
    Sz, Buf: Int64; Flags: LongWord): Integer; cdecl;
  sqlite3_enable_load_extension: function(Db: Pointer; OnOff: Integer):
    Integer; cdecl;
  sqlite3_load_extension: function(Db: Pointer; F, P: PChar;
    ErrMsg: PPChar): Integer; cdecl;

const
  { the library makes a copy of the text for itself }
  SQLITE_TRANSIENT = Pointer(-1);
  SQLITE_UTF8 = 1;
  SQLITE_DETERMINISTIC = $800;
  SQLITE_OPEN_READWRITE = $2;
  SQLITE_OPEN_CREATE = $4;
  SQLITE_OPEN_URI = $40;
  SQLITE_INTEGER = 1;
  SQLITE_FLOAT = 2;
  SQLITE_TEXT = 3;
  SQLITE_BLOB = 4;
  SQLITE_NULL = 5;
  SQLITE_TRACE_STMT = 1;
  SQLITE_SERIALIZE_NOCOPY = 1;
  SQLITE_DESERIALIZE_FREEONCLOSE = 1;
  SQLITE_DESERIALIZE_RESIZEABLE = 2;
  SQLITE_LIMIT_SQL_LENGTH_ = 1;

procedure LoadLib;
const
  NAMES: array[0..3] of string = ('libsqlite3.so.0', 'libsqlite3.so',
    'libsqlite3.dylib', 'sqlite3.dll');

  function Need(const Sym: string): Pointer;
  begin
    Result := GetProcAddress(LibHandle, Sym);
    { too old, or not the right library }
    if Result = nil then
      raise EPyImportError.Create('libsqlite3 is missing ' + Sym);
  end;

var
  N: string;
  Rc: Integer;
begin
  { once is enough }
  if LibLoaded then
    Exit;
  LibHandle := NilHandle;
  for N in NAMES do
  { the first name that works on this system }
  begin
    LibHandle := LoadLibrary(N);
    if LibHandle <> NilHandle then
      Break;
  end;
  if LibHandle = NilHandle then
    raise EPyImportError.Create('libsqlite3 shared library not found');
  Pointer(sqlite3_open_v2) := Need('sqlite3_open_v2');
  Pointer(sqlite3_close_v2) := Need('sqlite3_close_v2');
  Pointer(sqlite3_busy_timeout) := Need('sqlite3_busy_timeout');
  Pointer(sqlite3_prepare_v2) := Need('sqlite3_prepare_v2');
  Pointer(sqlite3_step) := Need('sqlite3_step');
  Pointer(sqlite3_reset) := Need('sqlite3_reset');
  Pointer(sqlite3_finalize) := Need('sqlite3_finalize');
  Pointer(sqlite3_stmt_busy) := Need('sqlite3_stmt_busy');
  Pointer(sqlite3_stmt_readonly) := Need('sqlite3_stmt_readonly');
  Pointer(sqlite3_db_handle) := Need('sqlite3_db_handle');
  Pointer(sqlite3_bind_int64) := Need('sqlite3_bind_int64');
  Pointer(sqlite3_bind_double) := Need('sqlite3_bind_double');
  Pointer(sqlite3_bind_text) := Need('sqlite3_bind_text');
  Pointer(sqlite3_bind_blob) := Need('sqlite3_bind_blob');
  Pointer(sqlite3_bind_null) := Need('sqlite3_bind_null');
  Pointer(sqlite3_bind_parameter_count) :=
    Need('sqlite3_bind_parameter_count');
  Pointer(sqlite3_bind_parameter_name) :=
    Need('sqlite3_bind_parameter_name');
  Pointer(sqlite3_column_count) := Need('sqlite3_column_count');
  Pointer(sqlite3_data_count) := Need('sqlite3_data_count');
  Pointer(sqlite3_column_type) := Need('sqlite3_column_type');
  Pointer(sqlite3_column_int64) := Need('sqlite3_column_int64');
  Pointer(sqlite3_column_double) := Need('sqlite3_column_double');
  Pointer(sqlite3_column_text) := Need('sqlite3_column_text');
  Pointer(sqlite3_column_blob) := Need('sqlite3_column_blob');
  Pointer(sqlite3_column_bytes) := Need('sqlite3_column_bytes');
  Pointer(sqlite3_column_name) := Need('sqlite3_column_name');
  Pointer(sqlite3_column_decltype) := Need('sqlite3_column_decltype');
  Pointer(sqlite3_errcode) := Need('sqlite3_errcode');
  Pointer(sqlite3_extended_errcode) := Need('sqlite3_extended_errcode');
  Pointer(sqlite3_errmsg) := Need('sqlite3_errmsg');
  Pointer(sqlite3_errstr) := Need('sqlite3_errstr');
  Pointer(sqlite3_changes) := Need('sqlite3_changes');
  Pointer(sqlite3_total_changes) := Need('sqlite3_total_changes');
  Pointer(sqlite3_last_insert_rowid) := Need('sqlite3_last_insert_rowid');
  Pointer(sqlite3_exec) := Need('sqlite3_exec');
  Pointer(sqlite3_get_autocommit) := Need('sqlite3_get_autocommit');
  Pointer(sqlite3_libversion) := Need('sqlite3_libversion');
  Pointer(sqlite3_libversion_number) := Need('sqlite3_libversion_number');
  Pointer(sqlite3_threadsafe) := Need('sqlite3_threadsafe');
  Pointer(sqlite3_limit) := Need('sqlite3_limit');
  Pointer(sqlite3_complete) := Need('sqlite3_complete');
  Pointer(sqlite3_stricmp) := Need('sqlite3_stricmp');
  Pointer(sqlite3_interrupt) := Need('sqlite3_interrupt');
  Pointer(sqlite3_sleep) := Need('sqlite3_sleep');
  Pointer(sqlite3_free) := Need('sqlite3_free');
  Pointer(sqlite3_malloc64) := Need('sqlite3_malloc64');
  Pointer(sqlite3_create_function_v2) := Need('sqlite3_create_function_v2');
  { older libraries do not have this one, and the four further down }
  Pointer(sqlite3_create_window_function) :=
    GetProcAddress(LibHandle, 'sqlite3_create_window_function');
  Pointer(sqlite3_create_collation_v2) :=
    Need('sqlite3_create_collation_v2');
  Pointer(sqlite3_set_authorizer) := Need('sqlite3_set_authorizer');
  Pointer(sqlite3_progress_handler) := Need('sqlite3_progress_handler');
  Pointer(sqlite3_trace_v2) := Need('sqlite3_trace_v2');
  Pointer(sqlite3_expanded_sql) := Need('sqlite3_expanded_sql');
  Pointer(sqlite3_user_data) := Need('sqlite3_user_data');
  Pointer(sqlite3_context_db_handle) := Need('sqlite3_context_db_handle');
  Pointer(sqlite3_aggregate_context) := Need('sqlite3_aggregate_context');
  Pointer(sqlite3_result_null) := Need('sqlite3_result_null');
  Pointer(sqlite3_result_int64) := Need('sqlite3_result_int64');
  Pointer(sqlite3_result_double) := Need('sqlite3_result_double');
  Pointer(sqlite3_result_text) := Need('sqlite3_result_text');
  Pointer(sqlite3_result_blob) := Need('sqlite3_result_blob');
  Pointer(sqlite3_result_error) := Need('sqlite3_result_error');
  Pointer(sqlite3_result_error_nomem) := Need('sqlite3_result_error_nomem');
  Pointer(sqlite3_result_error_toobig) :=
    Need('sqlite3_result_error_toobig');
  Pointer(sqlite3_value_type) := Need('sqlite3_value_type');
  Pointer(sqlite3_value_int64) := Need('sqlite3_value_int64');
  Pointer(sqlite3_value_double) := Need('sqlite3_value_double');
  Pointer(sqlite3_value_text) := Need('sqlite3_value_text');
  Pointer(sqlite3_value_blob) := Need('sqlite3_value_blob');
  Pointer(sqlite3_value_bytes) := Need('sqlite3_value_bytes');
  Pointer(sqlite3_blob_open) := Need('sqlite3_blob_open');
  Pointer(sqlite3_blob_close) := Need('sqlite3_blob_close');
  Pointer(sqlite3_blob_bytes) := Need('sqlite3_blob_bytes');
  Pointer(sqlite3_blob_read) := Need('sqlite3_blob_read');
  Pointer(sqlite3_blob_write) := Need('sqlite3_blob_write');
  Pointer(sqlite3_backup_init) := Need('sqlite3_backup_init');
  Pointer(sqlite3_backup_step) := Need('sqlite3_backup_step');
  Pointer(sqlite3_backup_finish) := Need('sqlite3_backup_finish');
  Pointer(sqlite3_backup_remaining) := Need('sqlite3_backup_remaining');
  Pointer(sqlite3_backup_pagecount) := Need('sqlite3_backup_pagecount');
  Pointer(sqlite3_db_config) := Need('sqlite3_db_config');
  Pointer(sqlite3_serialize) := GetProcAddress(LibHandle,
    'sqlite3_serialize');
  Pointer(sqlite3_deserialize) := GetProcAddress(LibHandle,
    'sqlite3_deserialize');
  Pointer(sqlite3_enable_load_extension) := GetProcAddress(LibHandle,
    'sqlite3_enable_load_extension');
  Pointer(sqlite3_load_extension) := GetProcAddress(LibHandle,
    'sqlite3_load_extension');
  { module_exec: an SQLite built with SQLITE_OMIT_AUTOINIT (the
    sqlite3.dll of the Windows runners) needs it before sqlite3_open }
  Pointer(sqlite3_initialize) := Need('sqlite3_initialize');
  if sqlite3_libversion_number() < 3007015 then
    raise EPyImportError.Create(
      'sqlite3: SQLite 3.7.15 or higher required');
  Rc := sqlite3_initialize();
  if Rc <> SQLITE_OK then
    raise EPyImportError.Create(string(sqlite3_errstr(Rc)));
  LibLoaded := True;
end;

{ ---- the exceptions ---- }

function ESqliteSystemError.PyName: string;
begin
  Result := 'SystemError';
end;

function ESqliteWarning.PyName: string;
begin
  Result := 'Warning';
end;

function ESqliteError.PyName: string;
begin
  Result := 'Error';
end;

function EInterfaceError.PyName: string;
begin
  Result := 'InterfaceError';
end;

function EDatabaseError.PyName: string;
begin
  Result := 'DatabaseError';
end;

function EDataError.PyName: string;
begin
  Result := 'DataError';
end;

function EOperationalError.PyName: string;
begin
  Result := 'OperationalError';
end;

function EIntegrityError.PyName: string;
begin
  Result := 'IntegrityError';
end;

function EInternalError.PyName: string;
begin
  Result := 'InternalError';
end;

function EProgrammingError.PyName: string;
begin
  Result := 'ProgrammingError';
end;

function ENotSupportedError.PyName: string;
begin
  Result := 'NotSupportedError';
end;

{ ---- values ---- }

function SqlNone: TSqlValue;
begin
  Result := Default(TSqlValue);
  Result.Kind := sqNone;
end;

function SqlBool(V: Boolean): TSqlValue;
begin
  Result := SqlNone;
  Result.Kind := sqBool;
  Result.I := Ord(V);
end;

function SqlInt(V: Int64): TSqlValue;
begin
  Result := SqlNone;
  Result.Kind := sqInt;
  Result.I := V;
end;

function SqlIntText(const Digits: string): TSqlValue;
var
  V: Int64;
begin
  { most numbers fit into 64 bits }
  if TryStrToInt64(Digits, V) then
    Exit(SqlInt(V));
  Result := SqlNone;
  Result.Kind := sqBigInt;
  { a larger one stays as text }
  Result.S := Digits;
end;

function SqlFloat(V: Double): TSqlValue;
begin
  Result := SqlNone;
  Result.Kind := sqFloat;
  Result.F := V;
end;

function SqlStr(const V: string): TSqlValue;
begin
  Result := SqlNone;
  Result.Kind := sqStr;
  Result.S := V;
end;

function SqlBytes(const V: RawByteString): TSqlValue;
begin
  Result := SqlNone;
  Result.Kind := sqBytes;
  Result.S := V;
end;

function SqlByteArray(const V: RawByteString): TSqlValue;
begin
  { the same content, only another kind }
  Result := SqlBytes(V);
  Result.Kind := sqByteArray;
end;

function SqlTuple(const Items: array of TSqlValue): TSqlValue;
var
  I: Integer;
begin
  Result := SqlNone;
  Result.Kind := sqTuple;
  SetLength(Result.Items, Length(Items));
  for I := 0 to High(Items) do
    Result.Items[I] := Items[I];
end;

function SqlList(const Items: array of TSqlValue): TSqlValue;
begin
  Result := SqlTuple(Items);
  Result.Kind := sqList;
end;

function SqlDict(const Keys: array of string;
  const Items: array of TSqlValue): TSqlValue;
var
  I: Integer;
begin
  Result := SqlTuple(Items);
  Result.Kind := sqDict;
  SetLength(Result.Keys, Length(Keys));
  for I := 0 to High(Keys) do
    Result.Keys[I] := Keys[I];
end;

function SqlDate(const D: TDateRec): TSqlValue;
begin
  Result := SqlNone;
  Result.Kind := sqDate;
  Result.Date.Date := D;
end;

function SqlDateTime(const DT: TDateTimeRec): TSqlValue;
begin
  Result := SqlNone;
  Result.Kind := sqDateTime;
  Result.Date := DT;
end;

function SqlObject(Obj: TObject): TSqlValue;
begin
  { an empty reference is None }
  if Obj = nil then
    Exit(SqlNone);
  Result := SqlNone;
  Result.Kind := sqObject;
  Result.Obj := Obj;
end;

procedure SqlAppend(var Seq: TSqlValue; const Item: TSqlValue);
begin
  SetLength(Seq.Items, Length(Seq.Items) + 1);
  Seq.Items[High(Seq.Items)] := Item;
end;

function SqlTypeOfKind(Kind: TSqlKind): TSqlType;
begin
  Result.Kind := Kind;
  Result.Cls := nil;
end;

function SqlTypeOfClass(Cls: TClass): TSqlType;
begin
  Result.Kind := sqObject;
  Result.Cls := Cls;
end;

function TypeOf(const V: TSqlValue): TSqlType;
begin
  { for objects the class counts as well }
  if V.Kind = sqObject then
    Result := SqlTypeOfClass(V.Obj.ClassType)
  else if V.Kind = sqBigInt then
    { for Python both are the same type }
    Result := SqlTypeOfKind(sqInt)
  else
    Result := SqlTypeOfKind(V.Kind);
end;

function TSqlConformable.TypeName: string;
begin
  Result := ClassName;
end;

function SqlTypeName(const V: TSqlValue): string;
begin
  case V.Kind of
    sqNone: Result := 'NoneType';
    sqBool: Result := 'bool';
    sqInt, sqBigInt: Result := 'int';
    sqFloat: Result := 'float';
    sqStr: Result := 'str';
    sqBytes: Result := 'bytes';
    sqByteArray: Result := 'bytearray';
    sqTuple: Result := 'tuple';
    sqList: Result := 'list';
    sqDict: Result := 'dict';
    sqDate: Result := 'datetime.date';
    sqDateTime: Result := 'datetime.datetime';
  else
    if V.Obj is TSqlConformable then
      Result := TSqlConformable(V.Obj).TypeName
    else
      Result := V.Obj.ClassName;
  end;
end;

function ReprStr(const S: string): string;
var
  I: Integer;
  C: Char;
  Quote: Char;
begin
  { repr() of a str, over the UTF-8 bytes; the code points >= 0x80 are
    printable here }
  { single quotes, unless this saves a backslash }
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Quote := '"'
  else
    Quote := '''';
  Result := Quote;
  for I := 1 to Length(S) do
  begin
    C := S[I];
    if C = Quote then
      Result := Result + '\' + C
    else if C = '\' then
      Result := Result + '\\'
    else if C = #9 then
      Result := Result + '\t'
    else if C = #10 then
      Result := Result + '\n'
    else if C = #13 then
      Result := Result + '\r'
    else if (Ord(C) < 32) or (Ord(C) = 127) then
      Result := Result + '\x' + LowerCase(IntToHex(Ord(C), 2))
    else
      Result := Result + C;
  end;
  Result := Result + Quote;
end;

function ReprBytes(const S: RawByteString): string;
var
  I: Integer;
  C: Char;
  Quote: Char;
begin
  if (Pos('''', S) > 0) and (Pos('"', S) = 0) then
    Quote := '"'
  else
    Quote := '''';
  Result := 'b' + Quote;
  for I := 1 to Length(S) do
  begin
    C := S[I];
    if C = Quote then
      Result := Result + '\' + C
    else if C = '\' then
      Result := Result + '\\'
    else if C = #9 then
      Result := Result + '\t'
    else if C = #10 then
      Result := Result + '\n'
    else if C = #13 then
      Result := Result + '\r'
    { only plain letters are shown as they are }
    else if (Ord(C) < 32) or (Ord(C) >= 127) then
      Result := Result + '\x' + LowerCase(IntToHex(Ord(C), 2))
    else
      Result := Result + C;
  end;
  Result := Result + Quote;
end;

function SqlRepr(const V: TSqlValue): string;
var
  I: Integer;
begin
  case V.Kind of
    sqNone: Result := 'None';
    sqBool:
      if V.I <> 0 then
        Result := 'True'
      else
        Result := 'False';
    sqInt: Result := IntToStr(V.I);
    sqBigInt: Result := V.S;
    sqFloat: Result := PythonFloatRepr(V.F);
    sqStr: Result := ReprStr(V.S);
    sqBytes: Result := ReprBytes(V.S);
    sqByteArray: Result := 'bytearray(' + ReprBytes(V.S) + ')';
    sqTuple, sqList:
      begin
        Result := '';
        for I := 0 to High(V.Items) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + SqlRepr(V.Items[I]);
        end;
        if V.Kind = sqList then
          Result := '[' + Result + ']'
        { a tuple with one item needs the comma }
        else if Length(V.Items) = 1 then
          Result := '(' + Result + ',)'
        else
          Result := '(' + Result + ')';
      end;
    sqDict:
      begin
        Result := '';
        for I := 0 to High(V.Items) do
        begin
          if I > 0 then
            Result := Result + ', ';
          Result := Result + ReprStr(V.Keys[I]) + ': ' +
            SqlRepr(V.Items[I]);
        end;
        Result := '{' + Result + '}';
      end;
    sqDate:
      Result := Format('datetime.date(%d, %d, %d)', [V.Date.Date.Year,
        V.Date.Date.Month, V.Date.Date.Day]);
    sqDateTime:
      begin
        Result := Format('datetime.datetime(%d, %d, %d, %d, %d',
          [V.Date.Date.Year, V.Date.Date.Month, V.Date.Date.Day,
          V.Date.Time.Hour, V.Date.Time.Minute]);
        { Python leaves the zeros at the end out }
        if (V.Date.Time.Second <> 0) or (V.Date.Time.Microsecond <> 0) then
          Result := Result + ', ' + IntToStr(V.Date.Time.Second);
        if V.Date.Time.Microsecond <> 0 then
          Result := Result + ', ' + IntToStr(V.Date.Time.Microsecond);
        Result := Result + ')';
      end;
  else
    if V.Obj is TSqliteRow then
      Result := '<sqlite3.Row object>'
    else
      Result := '<' + V.Obj.ClassName + ' object>';
  end;
end;

function SqlEqual(const A, B: TSqlValue): Boolean;
var
  I: Integer;
begin
  { True is 1 for Python, so compare the numbers }
  if (A.Kind in [sqBool, sqInt]) and (B.Kind in [sqBool, sqInt]) then
    Exit(A.I = B.I);
  if (A.Kind in [sqBool, sqInt, sqFloat]) and
    (B.Kind in [sqBool, sqInt, sqFloat]) then
  begin
    if A.Kind = sqFloat then
      if B.Kind = sqFloat then
        Exit(A.F = B.F)
      else
        Exit(A.F = B.I);
    Exit(A.I = B.F);
  end;
  if (A.Kind in [sqBytes, sqByteArray]) and
    (B.Kind in [sqBytes, sqByteArray]) then
    Exit(A.S = B.S);
  if A.Kind <> B.Kind then
    { values of different kinds are never the same }
    Exit(False);
  case A.Kind of
    sqNone: Result := True;
    sqBigInt, sqStr: Result := A.S = B.S;
    sqTuple, sqList, sqDict:
      begin
        if Length(A.Items) <> Length(B.Items) then
          Exit(False);
        for I := 0 to High(A.Items) do
          if not SqlEqual(A.Items[I], B.Items[I]) then
            Exit(False);
        if A.Kind = sqDict then
          { the order of the keys counts here }
          for I := 0 to High(A.Keys) do
            if A.Keys[I] <> B.Keys[I] then
              Exit(False);
        Result := True;
      end;
    sqDate, sqDateTime:
      { only numbers without gaps between them }
      Result := CompareMem(@A.Date, @B.Date, SizeOf(A.Date));
  else
    { the same object, not one like it }
    Result := A.Obj = B.Obj;
  end;
end;

{ ---- the state of the module ---- }

type
  TAdapterEntry = record
    AType: TSqlType;
    Adapter: TSqlAdapter;
  end;

var
  Adapters: array of TAdapterEntry;
  { the converters: name and function at the same place }
  ConvNames: TStringArray;
  ConvFuncs: array of TSqlConverter;
  BaseTypeAdapted: Boolean;
  CallbackTracebacks: Boolean;
  { the exception that a callback left, as PyErr_Occurred() after it }
  PendingError: Exception;

procedure DefaultUnraisable(E: Exception; const Where: string);
var
  Name: string;
begin
  { the name that Python uses }
  if E is EPyError then
    Name := EPyError(E).PyName
  else
    Name := E.ClassName;
  Write(ErrOutput, 'Exception ignored in: ', Where, LineEnding, Name, ': ',
    E.Message, LineEnding);
end;

{ print_or_clear_traceback, for the exception in hand }
procedure PrintOrClear(E: Exception; Ctx: TCallbackContext);
begin
  if CallbackTracebacks and Assigned(SqliteUnraisableHook) then
    SqliteUnraisableHook(E, Ctx.Where);
end;

procedure SetPending(E: Exception);
begin
  { only the last one is kept }
  if PendingError <> nil then
    PendingError.Free;
  PendingError := E;
end;

function TakePending: Exception;
begin
  Result := PendingError;
  PendingError := nil;
end;

{ ---- util.c ---- }

function GetExceptionClass(ErrorCode: Integer): ESqliteErrorClass;
begin
  case ErrorCode of
    { no error }
    SQLITE_OK: Result := nil;
    SQLITE_INTERNAL, SQLITE_NOTFOUND: Result := EInternalError;
    SQLITE_NOMEM: raise EPyMemoryError.Create('');
    SQLITE_ERROR, SQLITE_PERM, SQLITE_ABORT, SQLITE_BUSY, SQLITE_LOCKED,
    SQLITE_READONLY, SQLITE_INTERRUPT, SQLITE_IOERR, SQLITE_FULL,
    SQLITE_CANTOPEN, SQLITE_PROTOCOL, SQLITE_EMPTY, SQLITE_SCHEMA:
      Result := EOperationalError;
    SQLITE_CORRUPT: Result := EDatabaseError;
    SQLITE_TOOBIG: Result := EDataError;
    SQLITE_CONSTRAINT, SQLITE_MISMATCH: Result := EIntegrityError;
    SQLITE_MISUSE, SQLITE_RANGE: Result := EInterfaceError;
  else
    Result := EDatabaseError;
  end;
end;

function SqliteErrorName(Code: Integer): string;
var
  I: Integer;
begin
  for I := 0 to High(ERROR_CODES) do
    if ERROR_CODES[I].Value = Code then
      Exit(ERROR_CODES[I].Name);
  Result := '';
end;

function MakeError(Cls: ESqliteErrorClass; ErrCode: Integer;
  const ErrMsg: string): ESqliteError;
begin
  { the number and its name are for the program that catches it }
  Result := Cls.Create(ErrMsg);
  Result.HasErrorCode := True;
  Result.SqliteErrorCode := ErrCode;
  Result.SqliteErrorName := SqliteErrorName(ErrCode);
  if Result.SqliteErrorName = '' then
    Result.SqliteErrorName := 'unknown';
end;

{ _pysqlite_seterror: raises the exception of the error of Db, if any;
  returns the error code otherwise }
function SetError(Db: Pointer): Integer;
var
  ErrorCode, Extended: Integer;
  Cls: ESqliteErrorClass;
begin
  ErrorCode := sqlite3_errcode(Db);
  Cls := GetExceptionClass(ErrorCode);
  { the last call was fine }
  if Cls = nil then
    Exit(ErrorCode);
  Extended := sqlite3_extended_errcode(Db);
  raise MakeError(Cls, Extended, string(sqlite3_errmsg(Db)));
end;

{ _pysqlite_long_as_int64 }
function LongAsInt64(const V: TSqlValue): Int64;
begin
  { it had not fitted into 64 bits before }
  if V.Kind = sqBigInt then
    raise EPyOverflowError.Create(
      'Python int too large to convert to SQLite INTEGER');
  Result := V.I;
end;

{ strict UTF-8, as PyUnicode_FromStringAndSize decodes }
function ValidUtf8(P: PChar; N: Integer): Boolean;
var
  I, Need, K: Integer;
  B: Byte;
  CP, Min: LongWord;
begin
  I := 0;
  while I < N do
  begin
    B := Byte(P[I]);
    { a plain letter }
    if B < $80 then
    begin
      Inc(I);
      Continue;
    end;
    { the first byte tells how many follow }
    if (B >= $C2) and (B <= $DF) then
    begin
      Need := 1;
      CP := B and $1F;
      Min := $80;
    end
    else if (B >= $E0) and (B <= $EF) then
    begin
      Need := 2;
      CP := B and $0F;
      Min := $800;
    end
    else if (B >= $F0) and (B <= $F4) then
    begin
      Need := 3;
      CP := B and $07;
      Min := $10000;
    end
    else
      { not allowed as a first byte }
      Exit(False);
    { the letter is cut off at the end }
    if I + Need >= N + 0 then
      if I + Need > N - 1 + 1 then
        Exit(False);
    for K := 1 to Need do
    begin
      B := Byte(P[I + K]);
      { each following byte begins with the bits 10 }
      if (B and $C0) <> $80 then
        Exit(False);
      CP := (CP shl 6) or (B and $3F);
    end;
    { written too long, too large, or half of a pair }
    if (CP < Min) or (CP > $10FFFF) or ((CP >= $D800) and (CP <= $DFFF))
    then
      Exit(False);
    Inc(I, Need + 1);
  end;
  Result := True;
end;

function StrOfPChar(P: PChar; N: Integer): RawByteString;
begin
  Result := '';
  SetLength(Result, N);
  if N > 0 then
    System.Move(P^, Result[1], N);
end;

{ ---- statement.c ---- }

{ lstrip_sql: the first character that is not blank or in a comment, nil
  for none }
function LStripSql(Sql: PChar): PChar;
var
  Pos: PChar;
begin
  Pos := Sql;
  while Pos^ <> #0 do
  begin
    case Pos^ of
      { blanks: go on }
      ' ', #9, #12, #10, #13: ;
      '-':
        { a comment up to the end of the line }
        if Pos[1] = '-' then
        begin
          Inc(Pos, 2);
          while (Pos^ <> #0) and (Pos^ <> #10) do
            Inc(Pos);
          if Pos^ = #0 then
            Exit(nil);
          Continue;
        end
        else
          Exit(Pos);
      '/':
        { a comment between two marks }
        if Pos[1] = '*' then
        begin
          Inc(Pos, 2);
          while (Pos^ <> #0) and ((Pos^ <> '*') or (Pos[1] <> '/')) do
            Inc(Pos);
          { the comment has no end }
          if Pos^ = #0 then
            Exit(nil);
          Inc(Pos);
        end
        else
          Exit(Pos);
    else
      Exit(Pos);
    end;
    Inc(Pos);
  end;
  Result := nil;
end;

function TSqliteStatement.AddRef: TSqliteStatement;
begin
  { the cache and the cursors share a statement }
  Inc(FRefs);
  Result := Self;
end;

procedure TSqliteStatement.Release;
begin
  Dec(FRefs);
  { nobody uses it any more }
  if FRefs <= 0 then
    Free;
end;

destructor TSqliteStatement.Destroy;
begin
  if St <> nil then
    sqlite3_finalize(St);
  St := nil;
  inherited Destroy;
end;

function StrNICmp(P: PChar; const S: string): Boolean;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    { S is in lower case already }
    if LowerCase(P[I - 1]) <> S[I] then
      Exit(False);
  Result := True;
end;

{ pysqlite_statement_create }
function StatementCreate(Connection: TSqliteConnection;
  const Sql: string): TSqliteStatement;
var
  Db, Stmt: Pointer;
  MaxLength, Rc: Integer;
  Tail, P: PChar;
  IsDml: Boolean;
begin
  Db := Connection.FDb;
  { -1 only asks for the limit }
  MaxLength := sqlite3_limit(Db, SQLITE_LIMIT_SQL_LENGTH_, -1);
  if Length(Sql) > MaxLength then
    raise EDataError.Create('query string is too large');
  { the library would stop reading there }
  if Pos(#0, Sql) > 0 then
    raise EProgrammingError.Create('the query contains a null character');
  Stmt := nil;
  Tail := nil;
  Rc := sqlite3_prepare_v2(Db, PChar(Sql), Length(Sql) + 1, Stmt, @Tail);
  if Rc <> SQLITE_OK then
  begin
    SetError(Db);
    raise EInternalError.Create('prepare failed');
  end;
  try
    { there is more than blanks behind the first statement }
    if LStripSql(Tail) <> nil then
      raise EProgrammingError.Create(
        'You can only execute one statement at a time.');
    { Determine if the statement is a DML statement. SELECT is the only
      exception. See #9924. }
    IsDml := False;
    P := LStripSql(PChar(Sql));
    if P <> nil then
      IsDml := StrNICmp(P, 'insert') or StrNICmp(P, 'update') or
        StrNICmp(P, 'delete') or StrNICmp(P, 'replace');
  except
    { it belongs to nobody yet }
    sqlite3_finalize(Stmt);
    raise;
  end;
  Result := TSqliteStatement.Create;
  Result.FRefs := 1;
  Result.St := Stmt;
  Result.IsDml := IsDml;
end;

{ ---- microprotocols.c ---- }

function SameType(const A, B: TSqlType): Boolean;
begin
  Result := (A.Kind = B.Kind) and (A.Cls = B.Cls);
end;

{ pysqlite_microprotocols_add }
procedure MicroprotocolsAdd(const AType: TSqlType; Cast: TSqlAdapter);
var
  I: Integer;
begin
  for I := 0 to High(Adapters) do
    { a new adapter takes the place of the old one }
    if SameType(Adapters[I].AType, AType) then
    begin
      Adapters[I].Adapter := Cast;
      Exit;
    end;
  SetLength(Adapters, Length(Adapters) + 1);
  Adapters[High(Adapters)].AType := AType;
  Adapters[High(Adapters)].Adapter := Cast;
end;

{ pysqlite_microprotocols_adapt; HasAlt False for no alt }
function MicroprotocolsAdapt(const Obj: TSqlValue; HasAlt: Boolean;
  const Alt: TSqlValue): TSqlValue;
var
  T: TSqlType;
  I: Integer;
begin
  { look for an adapter in the registry }
  T := TypeOf(Obj);
  for I := 0 to High(Adapters) do
    if SameType(Adapters[I].AType, T) then
      Exit(Adapters[I].Adapter(Obj));
  { try to have the protocol adapt this object: PrepareProtocol has no
    __adapt__ }
  { and finally try to have the object adapt itself }
  if (Obj.Kind = sqObject) and (Obj.Obj is TSqlConformable) then
    if TSqlConformable(Obj.Obj).Conform(Result) then
      Exit;
  { the value that the caller gave for this case }
  if HasAlt then
    Exit(Alt);
  raise EProgrammingError.Create('can''t adapt');
end;

{ ---- cursor.c ---- }

constructor TSqliteCursor.Create(AConnection: TSqliteConnection);
begin
  inherited Create;
  CheckCursorLocked;
  FConnection := AConnection;
  FStatement := nil;
  FHasRowCastMap := False;
  FHasDescription := False;
  FHasLastRowId := False;
  { how many rows FetchMany takes }
  ArraySize := 1;
  FClosed := False;
  { not known }
  FRowCount := -1;
  RowFactory := nil;
  FConnection.CheckThread;
  FInitialized := True;
end;

destructor TSqliteCursor.Destroy;
begin
  { Reset the statement if the user has not closed the cursor }
  if FStatement <> nil then
    ClearStatement;
  inherited Destroy;
end;

procedure TSqliteCursor.ClearStatement;
begin
  if FStatement <> nil then
  begin
    if FStatement.St <> nil then
      { the statement may stay in the cache, so end its work }
      sqlite3_reset(FStatement.St);
    FStatement.Release;
  end;
  FStatement := nil;
end;

procedure TSqliteCursor.CheckCursorLocked;
begin
  if FLocked then
    raise EProgrammingError.Create('Recursive use of cursors not allowed.');
end;

{ _pysqlite_get_converter }
function GetConverter(Key: PChar; KeyLen: Integer;
  out Conv: TSqlConverter): Boolean;
var
  K: string;
  I: Integer;
begin
  { the names are kept in upper case }
  K := UpperCase(StrOfPChar(Key, KeyLen));
  for I := 0 to High(ConvNames) do
    if ConvNames[I] = K then
    begin
      Conv := ConvFuncs[I];
      Exit(True);
    end;
  Conv := nil;
  Result := False;
end;

function TSqliteCursor.BuildRowCastMap: Boolean;
var
  I: Integer;
  Pos, TypeStart, ColName, DeclType: PChar;
  Converter: TSqlConverter;
  Found: Boolean;
begin
  Result := True;
  { the program does not want converters }
  if FConnection.FDetectTypes = 0 then
    Exit;
  FRowCastMap := nil;
  FHasRowCastMap := True;
  SetLength(FRowCastMap, sqlite3_column_count(FStatement.St));
  for I := 0 to High(FRowCastMap) do
  begin
    Converter := nil;
    Found := False;
    if (FConnection.FDetectTypes and PARSE_COLNAMES) <> 0 then
    begin
      ColName := sqlite3_column_name(FStatement.St, I);
      if ColName = nil then
        raise EPyMemoryError.Create('');
      TypeStart := nil;
      Pos := ColName;
      while Pos^ <> #0 do
      begin
        { the type stands in brackets behind the name }
        if Pos^ = '[' then
          TypeStart := Pos + 1
        else if (Pos^ = ']') and (TypeStart <> nil) then
        begin
          Found := GetConverter(TypeStart, Pos - TypeStart, Converter);
          Break;
        end;
        Inc(Pos);
      end;
    end;
    { the type from CREATE TABLE }
    if not Found and ((FConnection.FDetectTypes and PARSE_DECLTYPES) <> 0)
    then
    begin
      DeclType := sqlite3_column_decltype(FStatement.St, I);
      if DeclType <> nil then
      begin
        { Converter names are split at '(' and blanks. This allows
          'INTEGER NOT NULL' to be treated as 'INTEGER' and 'NUMBER(10)'
          to be treated as 'NUMBER', for example. }
        Pos := DeclType;
        while not (Pos^ in [' ', '(', #0]) do
          Inc(Pos);
        GetConverter(DeclType, Pos - DeclType, Converter);
      end;
    end;
    FRowCastMap[I] := Converter;
  end;
end;

function TSqliteCursor.BuildColumnName(ColName: PChar): string;
var
  Pos: PChar;
begin
  if (FConnection.FDetectTypes and PARSE_COLNAMES) <> 0 then
  begin
    Pos := ColName;
    while Pos^ <> #0 do
    begin
      if Pos^ = '[' then
      begin
        { the blank before the bracket goes too }
        if (Pos <> ColName) and ((Pos - 1)^ = ' ') then
          Dec(Pos);
        Break;
      end;
      Inc(Pos);
    end;
    { only the part before the type }
    Result := StrOfPChar(ColName, Pos - ColName);
  end
  else
    Result := string(ColName);
end;

{ the bytes of an error message as PyUnicode_Decode(buf, 'ascii',
  'replace') makes them }
function AsciiReplace(const S: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Length(S) do
    if Ord(S[I]) < 128 then
      Result := Result + S[I]
    else
      { the sign for a letter that cannot be read }
      Result := Result + #$EF#$BF#$BD;
end;

{ _pysqlite_fetch_one_row: a tuple }
function TSqliteCursor.FetchOneRow: TSqlValue;
var
  I, NumCols, ColType, NBytes: Integer;
  Converter: TSqlConverter;
  St: Pointer;
  Blob: Pointer;
  Text, ColName: PChar;
  Converted: TSqlValue;
  Buf: string;
begin
  St := FStatement.St;
  NumCols := sqlite3_data_count(St);
  Result := SqlNone;
  Result.Kind := sqTuple;
  SetLength(Result.Items, NumCols);
  for I := 0 to NumCols - 1 do
  begin
    if (FConnection.FDetectTypes <> 0) and FHasRowCastMap and
      (I < Length(FRowCastMap)) then
      Converter := FRowCastMap[I]
    else
      Converter := nil;
    { Note, sqlite3_column_bytes() must come after sqlite3_column_blob()
      or sqlite3_column_text(). }
    { a converter gets the bytes, whatever the type is }
    if Assigned(Converter) then
    begin
      Blob := sqlite3_column_blob(St, I);
      if Blob = nil then
      begin
        if sqlite3_errcode(FConnection.FDb) = SQLITE_NOMEM then
          raise EPyMemoryError.Create('');
        Converted := SqlNone;
      end
      else
      begin
        NBytes := sqlite3_column_bytes(St, I);
        Converted := Converter(StrOfPChar(PChar(Blob), NBytes));
      end;
    end
    else
    begin
      ColType := sqlite3_column_type(St, I);
      if ColType = SQLITE_NULL then
        Converted := SqlNone
      else if ColType = SQLITE_INTEGER then
        Converted := SqlInt(sqlite3_column_int64(St, I))
      else if ColType = SQLITE_FLOAT then
        Converted := SqlFloat(sqlite3_column_double(St, I))
      else if ColType = SQLITE_TEXT then
      begin
        Text := sqlite3_column_text(St, I);
        if (Text = nil) and (sqlite3_errcode(FConnection.FDb) = SQLITE_NOMEM)
        then
          raise EPyMemoryError.Create('');
        NBytes := sqlite3_column_bytes(St, I);
        { the program chooses what it gets for a text }
        case FConnection.TextFactoryKind of
          tfStr:
            begin
              if not ValidUtf8(Text, NBytes) then
              begin
                ColName := sqlite3_column_name(St, I);
                if ColName = nil then
                  raise EPyMemoryError.Create('');
                { PyOS_snprintf into char buf[200], of size - 1 }
                Buf := System.Copy(Format(
                  'Could not decode to UTF-8 column ''%s'' with text ''%s''',
                  [string(ColName), string(Text)]), 1, 198);
                raise EOperationalError.Create(AsciiReplace(Buf));
              end;
              Converted := SqlStr(StrOfPChar(Text, NBytes));
            end;
          tfBytes: Converted := SqlBytes(StrOfPChar(Text, NBytes));
          tfByteArray: Converted := SqlByteArray(StrOfPChar(Text, NBytes));
        else
          Converted := FConnection.TextFactory(StrOfPChar(Text, NBytes));
        end;
      end
      else
      begin
        { coltype == SQLITE_BLOB }
        Blob := sqlite3_column_blob(St, I);
        if (Blob = nil) and (sqlite3_errcode(FConnection.FDb) = SQLITE_NOMEM)
        then
          raise EPyMemoryError.Create('');
        NBytes := sqlite3_column_bytes(St, I);
        Converted := SqlBytes(StrOfPChar(PChar(Blob), NBytes));
      end;
    end;
    Result.Items[I] := Converted;
  end;
end;

{ check_cursor }
procedure TSqliteCursor.CheckCursor;
begin
  if not FInitialized then
    raise EProgrammingError.Create('Base Cursor.__init__ not called.');
  { the same tests before each use }
  if FClosed then
    raise EProgrammingError.Create('Cannot operate on a closed cursor.');
  FConnection.CheckThread;
  FConnection.CheckConnection;
  CheckCursorLocked;
end;

{ begin_transaction }
procedure BeginTransaction(Self: TSqliteConnection);
var
  Stmt: Pointer;
  Rc: Integer;
  BeginStmt: string;
begin
  { the level is a word that follows BEGIN }
  BeginStmt := 'BEGIN ' + string(Self.FIsolationLevel);
  Stmt := nil;
  Rc := sqlite3_prepare_v2(Self.FDb, PChar(BeginStmt), -1, Stmt, nil);
  if Rc = SQLITE_OK then
  begin
    sqlite3_step(Stmt);
    Rc := sqlite3_finalize(Stmt);
  end;
  if Rc <> SQLITE_OK then
    SetError(Self.FDb);
end;

{ bind_param }
function BindParam(Stmt: TSqliteStatement; Pos: Integer;
  const Parameter: TSqlValue): Integer;
var
  Value: Int64;
begin
  case Parameter.Kind of
    sqNone: Result := sqlite3_bind_null(Stmt.St, Pos);
    sqBool, sqInt, sqBigInt:
      begin
        Value := LongAsInt64(Parameter);
        Result := sqlite3_bind_int64(Stmt.St, Pos, Value);
      end;
    sqFloat: Result := sqlite3_bind_double(Stmt.St, Pos, Parameter.F);
    sqStr:
      begin
        { the library counts in 32 bits }
        if Length(Parameter.S) > High(Integer) then
          raise EPyOverflowError.Create('string longer than INT_MAX bytes');
        Result := sqlite3_bind_text(Stmt.St, Pos, PChar(Parameter.S),
          Length(Parameter.S), SQLITE_TRANSIENT);
      end;
    sqBytes, sqByteArray:
      Result := sqlite3_bind_blob(Stmt.St, Pos, PChar(Parameter.S),
        Length(Parameter.S), SQLITE_TRANSIENT);
  else
    { nothing that the library can keep }
    raise EProgrammingError.CreateFmt(
      'Error binding parameter %d: type ''%s'' is not supported',
      [Pos, SqlTypeName(Parameter)]);
  end;
end;

{ need_adapt: False for the values of Python's own types that need no
  adapting }
function NeedAdapt(const Obj: TSqlValue): Boolean;
begin
  if BaseTypeAdapted then
    Exit(True);
  Result := not (Obj.Kind in [sqInt, sqBigInt, sqFloat, sqStr,
    sqByteArray]);
end;

{ the items of a sequence parameter: str and bytes are sequences too }
function SequenceItems(const P: TSqlValue; out Items: TSqlValue): Boolean;
var
  I: Integer;
begin
  Items := SqlNone;
  Items.Kind := sqTuple;
  case P.Kind of
    sqTuple, sqList: Items.Items := P.Items;
    sqBytes, sqByteArray:
      { the items of bytes are numbers }
      for I := 1 to Length(P.S) do
        SqlAppend(Items, SqlInt(Ord(P.S[I])));
    sqStr:
      begin
        I := 1;
        while I <= Length(P.S) do
        begin
          { the items of a text are its letters }
          if Ord(P.S[I]) < $80 then
          begin
            SqlAppend(Items, SqlStr(P.S[I]));
            Inc(I);
          end
          else
          begin
            SqlAppend(Items, SqlStr(System.Copy(P.S, I, 1)));
            Inc(I);
            { take the other bytes of the letter as well }
            while (I <= Length(P.S)) and ((Ord(P.S[I]) and $C0) = $80) do
            begin
              Items.Items[High(Items.Items)].S :=
                Items.Items[High(Items.Items)].S + P.S[I];
              Inc(I);
            end;
          end;
        end;
      end;
  else
    Exit(False);
  end;
  Result := True;
end;

procedure BindChecked(Stmt: TSqliteStatement; Pos: Integer;
  const Adapted: TSqlValue);
var
  Rc: Integer;
begin
  Rc := BindParam(Stmt, Pos, Adapted);
  if Rc <> SQLITE_OK then
    SetError(sqlite3_db_handle(Stmt.St));
end;

procedure TSqliteCursor.BindParameters(Stmt: TSqliteStatement;
  const Parameters: TSqlValue);
var
  NumParamsNeeded, NumParams, I, K: Integer;
  Name, BindingName: PChar;
  Seq, Current, Adapted: TSqlValue;
  Found: Boolean;
begin
  NumParamsNeeded := sqlite3_bind_parameter_count(Stmt.St);
  { for "?" the order counts }
  if (Parameters.Kind <> sqDict) and SequenceItems(Parameters, Seq) then
  begin
    { parameters passed as sequence }
    NumParams := Length(Seq.Items);
    if NumParams <> NumParamsNeeded then
      raise EProgrammingError.CreateFmt('Incorrect number of bindings ' +
        'supplied. The current statement uses %d, and there are %d ' +
        'supplied.', [NumParamsNeeded, NumParams]);
    for I := 0 to NumParams - 1 do
    begin
      { a name was given, but there is only an order }
      Name := sqlite3_bind_parameter_name(Stmt.St, I + 1);
      if (Name <> nil) and (Name^ <> '?') then
        Warn(Format('Binding %d (''%s'') is a named parameter, but you ' +
          'supplied a sequence which requires nameless (qmark) ' +
          'placeholders. Starting with Python 3.14 an ' +
          'sqlite3.ProgrammingError will be raised.', [I + 1,
          string(Name)]), EDeprecationWarning);
      Current := Seq.Items[I];
      { the usual types go in as they are }
      if not NeedAdapt(Current) then
        Adapted := Current
      else
        Adapted := MicroprotocolsAdapt(Current, True, Current);
      BindChecked(Stmt, I + 1, Adapted);
    end;
  end
  { for names each one must be there }
  else if Parameters.Kind = sqDict then
  begin
    { parameters passed as dictionary }
    for I := 1 to NumParamsNeeded do
    begin
      BindingName := sqlite3_bind_parameter_name(Stmt.St, I);
      if BindingName = nil then
        raise EProgrammingError.CreateFmt('Binding %d has no name, but ' +
          'you supplied a dictionary (which has only names).', [I]);
      Inc(BindingName);  { skip first char (the colon) }
      Found := False;
      for K := 0 to High(Parameters.Keys) do
        if Parameters.Keys[K] = string(BindingName) then
        begin
          Current := Parameters.Items[K];
          Found := True;
          Break;
        end;
      if not Found then
        raise EProgrammingError.CreateFmt('You did not supply a value ' +
          'for binding parameter :%s.', [string(BindingName)]);
      if not NeedAdapt(Current) then
        Adapted := Current
      else
        Adapted := MicroprotocolsAdapt(Current, True, Current);
      BindChecked(Stmt, I, Adapted);
    end;
  end
  else
    raise EProgrammingError.Create('parameters are of unsupported type');
end;

{ _pysqlite_query_execute }
procedure TSqliteCursor.QueryExecute(Multiple: Boolean;
  const Operation: string; const Second: TSqlValue; HasSecond: Boolean);
var
  ParametersList: TSqlValue;
  Rc, NumCols, I, P: Integer;
  ColName: PChar;
  E: Exception;
  GotoError: Boolean;
begin
  CheckCursor;
  GotoError := False;
  { a callback must not use the cursor in between }
  FLocked := True;
  try
    try
      { many: each item is one set of values }
      if Multiple then
      begin
        { the iterator of a sequence }
        if not SequenceItems(Second, ParametersList) then
          raise EPyTypeError.CreateFmt('''%s'' object is not iterable',
            [SqlTypeName(Second)]);
      end
      else
      { one: a list with only this set }
      begin
        ParametersList := SqlNone;
        ParametersList.Kind := sqTuple;
        if HasSecond then
          SqlAppend(ParametersList, Second)
        else
          SqlAppend(ParametersList, SqlTuple([]));
      end;

      { reset description }
      FHasDescription := False;
      FDescription := nil;
      if FStatement <> nil then
        { Reset pending statements on this cursor. }
        ClearStatement;

      FStatement := FConnection.GetStatement(Operation);

      { reading makes no sense with many sets of values }
      if Multiple and (sqlite3_stmt_readonly(FStatement.St) <> 0) then
        raise EProgrammingError.Create(
          'executemany() can only execute DML statements.');

      { another cursor is still using it: make a new one }
      if sqlite3_stmt_busy(FStatement.St) <> 0 then
      begin
        FStatement.Release;
        FStatement := nil;
        FStatement := StatementCreate(FConnection, Operation);
      end;

      sqlite3_reset(FStatement.St);
      if FStatement.IsDml then
        { only changes are counted }
        FRowCount := 0
      else
        FRowCount := -1;

      { We start a transaction implicitly before a DML statement. SELECT
        is the only exception. See #9924. }
      if (FConnection.FAutocommit = acLegacy) and
        (FConnection.FIsolationLevel <> nil) and FStatement.IsDml and
        (sqlite3_get_autocommit(FConnection.FDb) <> 0) then
        BeginTransaction(FConnection);

      for P := 0 to High(ParametersList.Items) do
      begin
        BindParameters(FStatement, ParametersList.Items[P]);

        Rc := sqlite3_step(FStatement.St);
        { neither ready nor a row }
        if (Rc <> SQLITE_DONE) and (Rc <> SQLITE_ROW) then
        begin
          E := TakePending;
          if E <> nil then
          begin
            { there was an error that occurred in a user-defined
              callback }
            if CallbackTracebacks and Assigned(SqliteUnraisableHook) then
              SqliteUnraisableHook(E, 'callback');
            E.Free;
          end;
          { raises an error, if the library has one }
          SetError(FConnection.FDb);
          { goto error, with no exception: the statement was empty }
          GotoError := True;
          Break;
        end;

        try
          BuildRowCastMap;
        except
          on Ex: Exception do
            raise EOperationalError.Create(
              'Error while building row_cast_map');
        end;

        NumCols := sqlite3_column_count(FStatement.St);
        { the names of the columns, once for all sets }
        if not FHasDescription and (NumCols > 0) then
        begin
          FHasDescription := True;
          SetLength(FDescription, NumCols);
          for I := 0 to NumCols - 1 do
          begin
            ColName := sqlite3_column_name(FStatement.St, I);
            if ColName = nil then
              raise EPyMemoryError.Create('');
            FDescription[I] := BuildColumnName(ColName);
          end;
        end;

        { no rows (left) }
        if Rc = SQLITE_DONE then
        begin
          if FStatement.IsDml then
            { add up the rows of all sets }
            Inc(FRowCount, sqlite3_changes(FConnection.FDb));
          sqlite3_reset(FStatement.St);
        end;
      end;

      if not Multiple and not GotoError then
      begin
        FLastRowId := sqlite3_last_insert_rowid(FConnection.FDb);
        FHasLastRowId := True;
      end;
      { the exception that a callback left, as PyErr_Occurred() at error }
      E := TakePending;
      if E <> nil then
        raise E;
    except
      if FStatement <> nil then
        ClearStatement;
      FRowCount := -1;
      raise;
    end;
  finally
    FLocked := False;
  end;
  { nothing to read, so give the statement back }
  if (FStatement <> nil) and (sqlite3_stmt_busy(FStatement.St) = 0) then
    ClearStatement;
end;

function TSqliteCursor.Execute(const Sql: string): TSqliteCursor;
begin
  QueryExecute(False, Sql, SqlNone, False);
  Result := Self;
end;

function TSqliteCursor.Execute(const Sql: string;
  const Parameters: TSqlValue): TSqliteCursor;
begin
  QueryExecute(False, Sql, Parameters, True);
  Result := Self;
end;

function TSqliteCursor.ExecuteMany(const Sql: string;
  const SeqOfParameters: TSqlValue): TSqliteCursor;
begin
  QueryExecute(True, Sql, SeqOfParameters, True);
  Result := Self;
end;

function TSqliteCursor.ExecuteScript(const Script: string): TSqliteCursor;
var
  SqlLen, MaxLength, Rc: Integer;
  Db, Stmt: Pointer;
  SqlScript, Tail: PChar;
begin
  CheckCursor;
  if Pos(#0, Script) > 0 then
    raise EPyValueError.Create('embedded null character');
  SqlLen := Length(Script);
  MaxLength := sqlite3_limit(FConnection.FDb, SQLITE_LIMIT_SQL_LENGTH_, -1);
  if SqlLen > MaxLength then
    raise EDataError.Create('query string is too large');

  { Commit if needed }
  Db := FConnection.FDb;
  { in the old mode a script begins outside a transaction }
  if (FConnection.FAutocommit = acLegacy) and
    (sqlite3_get_autocommit(Db) = 0) then
  begin
    Rc := sqlite3_exec(Db, 'COMMIT', nil, nil, nil);
    if Rc <> SQLITE_OK then
    begin
      SetError(Db);
      raise EInternalError.Create('commit failed');
    end;
  end;

  SqlScript := PChar(Script);
  while True do
  begin
    Stmt := nil;
    Tail := nil;
    Rc := sqlite3_prepare_v2(Db, SqlScript, SqlLen + 1, Stmt, @Tail);
    if Rc = SQLITE_OK then
    begin
      { the rows of a script are not wanted }
      repeat
        Rc := sqlite3_step(Stmt);
      until Rc <> SQLITE_ROW;
      Rc := sqlite3_finalize(Stmt);
    end;
    if Rc <> SQLITE_OK then
    begin
      SetError(Db);
      raise EInternalError.Create('executescript failed');
    end;
    { the end of the script }
    if Tail^ = #0 then
      Break;
    { go on behind the statement }
    Dec(SqlLen, Tail - SqlScript);
    SqlScript := Tail;
  end;
  Result := Self;
end;

{ pysqlite_cursor_iternext }
function TSqliteCursor.Next(out Row: TSqlValue): Boolean;
var
  Stmt: Pointer;
  Rc: Integer;
begin
  Row := SqlNone;
  CheckCursor;
  { nothing (more) to read }
  if FStatement = nil then
    Exit(False);
  Stmt := FStatement.St;
  FLocked := True;  { GH-80254: Prevent recursive use of cursors. }
  try
    { the row that is ready already }
    Row := FetchOneRow;
  finally
    FLocked := False;
  end;
  { fetch the next one, so that the end is known }
  Rc := sqlite3_step(Stmt);
  if Rc = SQLITE_DONE then
  begin
    if FStatement.IsDml then
      FRowCount := sqlite3_changes(FConnection.FDb);
    ClearStatement;
  end
  else if Rc <> SQLITE_ROW then
  begin
    try
      { the reading is over, also after an error }
      SetError(FConnection.FDb);
    finally
      ClearStatement;
    end;
  end;
  if PendingError <> nil then
    raise TakePending;
  { the program may want something else than a tuple }
  if Assigned(RowFactory) then
    Row := RowFactory(Self, Row);
  Result := True;
end;

function TSqliteCursor.FetchOne(out Row: TSqlValue): Boolean;
begin
  Result := Next(Row);
end;

function TSqliteCursor.FetchMany: TSqlValue;
begin
  Result := FetchMany(ArraySize);
end;

function TSqliteCursor.FetchMany(Size: Integer): TSqlValue;
var
  Row: TSqlValue;
  Counter: Integer;
begin
  Result := SqlList([]);
  Counter := 0;
  while Next(Row) do
  begin
    SqlAppend(Result, Row);
    Inc(Counter);
    { 0 never comes here, so it means all rows }
    if Counter = Size then
      Break;
  end;
end;

function TSqliteCursor.FetchAll: TSqlValue;
var
  Row: TSqlValue;
begin
  Result := SqlList([]);
  while Next(Row) do
    SqlAppend(Result, Row);
end;

procedure TSqliteCursor.SetInputSizes(const Sizes: TSqlValue);
begin
  { Required by DB-API. Does nothing in sqlite3. }
end;

procedure TSqliteCursor.SetOutputSize(Size: Integer);
begin
  { Required by DB-API. Does nothing in sqlite3. }
end;

procedure TSqliteCursor.Close;
begin
  CheckCursorLocked;
  if FConnection = nil then
    raise EProgrammingError.Create('Base Cursor.__init__ not called.');
  FConnection.CheckThread;
  FConnection.CheckConnection;
  if FStatement <> nil then
    ClearStatement;
  FClosed := True;
end;

{ ---- connection.c ---- }

{ get_isolation_level: the allowed level, nil for a bad one }
function GetIsolationLevelP(const Level: string): PChar;
const
  ALLOWED: array[0..3] of PChar = ('', 'DEFERRED', 'IMMEDIATE',
    'EXCLUSIVE');
var
  I: Integer;
begin
  for I := 0 to High(ALLOWED) do
    { capital letters do not count }
    if sqlite3_stricmp(PChar(Level), ALLOWED[I]) = 0 then
      Exit(ALLOWED[I]);
  raise EPyValueError.Create('isolation_level string must be '''', ' +
    '''DEFERRED'', ''IMMEDIATE'', or ''EXCLUSIVE''');
end;

{ isolation_level_converter }
function IsolationLevelConverter(const V: TSqlValue): PChar;
begin
  if V.Kind = sqNone then
    Exit(nil);
  if V.Kind <> sqStr then
    raise EPyTypeError.Create('isolation_level must be str or None');
  if Pos(#0, V.S) > 0 then
    raise EPyValueError.Create('embedded null character');
  Result := GetIsolationLevelP(V.S);
end;

{ autocommit_converter }
function AutocommitConverter(const V: TSqlValue): TAutocommitMode;
begin
  { only these three values are allowed }
  if (V.Kind = sqBool) and (V.I <> 0) then
    Exit(acEnabled);
  if (V.Kind = sqBool) and (V.I = 0) then
    Exit(acDisabled);
  if (V.Kind = sqInt) and (V.I = LEGACY_TRANSACTION_CONTROL) then
    Exit(acLegacy);
  raise EPyValueError.Create('autocommit must be True, False, or ' +
    'sqlite3.LEGACY_TRANSACTION_CONTROL');
end;

constructor TSqliteConnection.Create(const Database: string;
  Timeout: Double; DetectTypes: Integer; const IsolationLevel: TSqlValue;
  CheckSameThread: Boolean; CachedStatements: Integer; Uri: Boolean;
  const Autocommit: TSqlValue);
var
  H: Pointer;
  Rc, Flags: Integer;
  Level: PChar;
  Mode: TAutocommitMode;
begin
  inherited Create;
  LoadLib;
  Level := IsolationLevelConverter(IsolationLevel);
  Mode := AutocommitConverter(Autocommit);
  PyAudit.AuditEvent('sqlite3.connect', [Database]);
  if Pos(#0, Database) > 0 then
    raise EPyValueError.Create('embedded null byte');

  { Create and configure SQLite database object. }
  H := nil;
  Flags := SQLITE_OPEN_READWRITE or SQLITE_OPEN_CREATE;
  if Uri then
    Flags := Flags or SQLITE_OPEN_URI;
  Rc := sqlite3_open_v2(PChar(Database), H, Flags, nil);
  if Rc = SQLITE_OK then
    { how long to wait for a database in use }
    sqlite3_busy_timeout(H, Trunc(Timeout * 1000));
  if (H = nil) and (Rc = SQLITE_NOMEM) then
    raise EPyMemoryError.Create('');
  if Rc <> SQLITE_OK then
  begin
    try
      { the text of the error is in the handle }
      SetError(H);
    finally
      sqlite3_close_v2(H);
    end;
  end;

  { Init connection state members. }
  FDb := H;
  FCacheSize := CachedStatements;
  FDetectTypes := DetectTypes;
  FIsolationLevel := Level;
  FAutocommit := Mode;
  FCheckSameThread := CheckSameThread;
  { only this thread may use it }
  FThreadIdent := GetCurrentThreadId;
  FBlobs := TList.Create;
  FOwnCursors := TList.Create;
  FContexts := TList.Create;
  RowFactory := nil;
  TextFactoryKind := tfStr;
  PyAudit.AuditEvent('sqlite3.connect/handle', [Self]);
  FInitialized := True;

  { in this mode there is always a transaction }
  if Mode = acDisabled then
    ExecStmt('BEGIN');
end;

destructor TSqliteConnection.Destroy;
var
  I: Integer;
begin
  { the cursors that Execute made go first, then the blobs are closed }
  if FOwnCursors <> nil then
    for I := 0 to FOwnCursors.Count - 1 do
      { those that Execute made belong to the connection }
      TObject(FOwnCursors[I]).Free;
  FOwnCursors.Free;
  if FBlobs <> nil then
    for I := 0 to FBlobs.Count - 1 do
    begin
      TSqliteBlob(FBlobs[I]).CloseBlob;
      { the program may still have the object }
      TSqliteBlob(FBlobs[I]).FConnection := nil;
    end;
  FBlobs.Free;
  FBlobs := nil;
  { connection_finalize }
  if FDb <> nil then
    try
      DoClose;
    except
      { a destructor must not raise }
      on E: Exception do
        if Assigned(SqliteUnraisableHook) then
          SqliteUnraisableHook(E, 'connection');
    end;
  for I := 0 to High(FCacheStmt) do
    FCacheStmt[I].Release;
  if FContexts <> nil then
    { only now, as the closing may still call them }
    for I := 0 to FContexts.Count - 1 do
      TObject(FContexts[I]).Free;
  FContexts.Free;
  inherited Destroy;
end;

function TSqliteConnection.GetDb: Pointer;
begin
  Result := FDb;
end;

{ connection_exec_stmt }
procedure TSqliteConnection.ExecStmt(const Sql: string);
var
  Stmt: Pointer;
  Rc: Integer;
begin
  Stmt := nil;
  Rc := sqlite3_prepare_v2(FDb, PChar(Sql), Length(Sql) + 1, Stmt, nil);
  if Rc = SQLITE_OK then
  begin
    sqlite3_step(Stmt);
    Rc := sqlite3_finalize(Stmt);
  end;
  if Rc <> SQLITE_OK then
    SetError(FDb);
end;

function TSqliteConnection.NewStatement(const Sql: string):
  TSqliteStatement;
begin
  CheckThread;
  CheckConnection;
  Result := StatementCreate(Self, Sql);
end;

function TSqliteConnection.GetStatement(const Sql: string):
  TSqliteStatement;
var
  I, K: Integer;
  S: TSqliteStatement;
begin
  { functools.lru_cache(maxsize)(statement_create); the result is a new
    reference }
  for I := 0 to High(FCacheSql) do
    if FCacheSql[I] = Sql then
    begin
      S := FCacheStmt[I];
      { used now, so it goes to the front }
      for K := I downto 1 do
      begin
        FCacheSql[K] := FCacheSql[K - 1];
        FCacheStmt[K] := FCacheStmt[K - 1];
      end;
      FCacheSql[0] := Sql;
      FCacheStmt[0] := S;
      Exit(S.AddRef);
    end;
  Result := StatementCreate(Self, Sql);
  if FCacheSize <= 0 then
    { maxsize=0: nothing is kept }
    Exit;
  { full: the one that was not used for longest goes }
  if Length(FCacheSql) >= FCacheSize then
  begin
    FCacheStmt[High(FCacheStmt)].Release;
    SetLength(FCacheStmt, Length(FCacheStmt) - 1);
    SetLength(FCacheSql, Length(FCacheSql) - 1);
  end;
  SetLength(FCacheSql, Length(FCacheSql) + 1);
  SetLength(FCacheStmt, Length(FCacheStmt) + 1);
  for K := High(FCacheSql) downto 1 do
  begin
    FCacheSql[K] := FCacheSql[K - 1];
    FCacheStmt[K] := FCacheStmt[K - 1];
  end;
  FCacheSql[0] := Sql;
  { the cache holds it as well }
  FCacheStmt[0] := Result.AddRef;
end;

{ remove_callbacks and the contexts }
procedure TSqliteConnection.SetCallbackContext(var Ctx: TCallbackContext;
  NewCtx: TCallbackContext);
begin
  Ctx := NewCtx;
end;

function TSqliteConnection.NewContext: TCallbackContext;
begin
  Result := TCallbackContext.Create;
  Result.Conn := Self;
  FContexts.Add(Result);
end;

{ connection_close }
procedure TSqliteConnection.DoClose;
var
  H: Pointer;
  Failed: Exception;
  I: Integer;
begin
  if FDb = nil then
    Exit;
  Failed := nil;
  { what was not committed is lost, as in Python }
  if (FAutocommit = acDisabled) and (sqlite3_get_autocommit(FDb) = 0) then
    try
      ExecStmt('ROLLBACK');
    except
      { close first, raise later }
      Failed := Exception(AcquireExceptionObject);
    end;
  { the statements go before the database }
  for I := 0 to High(FCacheStmt) do
    FCacheStmt[I].Release;
  FCacheStmt := nil;
  FCacheSql := nil;
  H := FDb;
  { first, so that nothing uses it any more }
  FDb := nil;
  sqlite3_close_v2(H);
  FTraceCtx := nil;
  FProgressCtx := nil;
  FAuthorizerCtx := nil;
  if Failed <> nil then
    raise Failed;
end;

function TSqliteConnection.Cursor(Factory: TSqliteCursorClass):
  TSqliteCursor;
begin
  CheckThread;
  CheckConnection;
  if Factory = nil then
    Factory := TSqliteCursor;
  Result := Factory.Create(Self);
  if Assigned(RowFactory) then
    Result.RowFactory := RowFactory;
end;

function TSqliteConnection.BlobOpen(const Table, Column: string; Row: Int64;
  ReadOnly: Boolean; const Name: string): TSqliteBlob;
var
  Rc: Integer;
  Blob: Pointer;
begin
  CheckThread;
  CheckConnection;
  Blob := nil;
  { 1 for writing }
  Rc := sqlite3_blob_open(FDb, PChar(Name), PChar(Table), PChar(Column),
    Row, Ord(not ReadOnly), Blob);
  if Rc = SQLITE_MISUSE then
    raise EInterfaceError.Create(string(sqlite3_errstr(Rc)))
  else if Rc <> SQLITE_OK then
  begin
    SetError(FDb);
    raise EInternalError.Create('blob_open failed');
  end;
  Result := TSqliteBlob.Create;
  Result.FConnection := Self;
  Result.FBlob := Blob;
  Result.FOffset := 0;
  { Add our blob to connection blobs list }
  FBlobs.Add(Result);
end;

procedure TSqliteConnection.Close;
var
  I: Integer;
begin
  CheckThread;
  if not FInitialized then
    raise EProgrammingError.Create('Base Connection.__init__ not called.');
  { pysqlite_close_all_blobs }
  { before the database itself }
  for I := 0 to FBlobs.Count - 1 do
    TSqliteBlob(FBlobs[I]).CloseBlob;
  DoClose;
end;

procedure TSqliteConnection.CheckConnection;
begin
  if not FInitialized then
    raise EProgrammingError.Create('Base Connection.__init__ not called.');
  if FDb = nil then
    raise EProgrammingError.Create('Cannot operate on a closed database.');
end;

procedure TSqliteConnection.Commit;
begin
  CheckThread;
  CheckConnection;
  if FAutocommit = acLegacy then
  begin
    { only if there is a transaction }
    if sqlite3_get_autocommit(FDb) = 0 then
      ExecStmt('COMMIT');
  end
  else if FAutocommit = acDisabled then
  begin
    { the next one begins at once }
    ExecStmt('COMMIT');
    ExecStmt('BEGIN');
  end;
end;

procedure TSqliteConnection.Rollback;
begin
  CheckThread;
  CheckConnection;
  if FAutocommit = acLegacy then
  begin
    if sqlite3_get_autocommit(FDb) = 0 then
      ExecStmt('ROLLBACK');
  end
  else if FAutocommit = acDisabled then
  begin
    ExecStmt('ROLLBACK');
    ExecStmt('BEGIN');
  end;
end;

{ _pysqlite_set_result }
procedure SetResult(Context: Pointer; const PyVal: TSqlValue);
begin
  case PyVal.Kind of
    { back in the types of the library }
    sqNone: sqlite3_result_null(Context);
    sqBool, sqInt, sqBigInt:
      sqlite3_result_int64(Context, LongAsInt64(PyVal));
    sqFloat: sqlite3_result_double(Context, PyVal.F);
    sqStr:
      sqlite3_result_text(Context, PChar(PyVal.S), Length(PyVal.S),
        SQLITE_TRANSIENT);
    sqBytes, sqByteArray:
      sqlite3_result_blob(Context, PChar(PyVal.S), Length(PyVal.S),
        SQLITE_TRANSIENT);
  else
    raise EProgrammingError.CreateFmt('User-defined functions cannot ' +
      'return ''%s'' values to SQLite', [SqlTypeName(PyVal)]);
  end;
end;

{ _pysqlite_build_py_params }
function BuildPyParams(Context: Pointer; Argc: Integer;
  Argv: PPointer): TSqlValue;
var
  I: Integer;
  Cur: Pointer;
  Db: Pointer;
  Text: PChar;
  Blob: Pointer;
begin
  Result := SqlTuple([]);
  { the arguments of the call as a tuple }
  SetLength(Result.Items, Argc);
  for I := 0 to Argc - 1 do
  begin
    Cur := Argv[I];
    case sqlite3_value_type(Cur) of
      SQLITE_INTEGER: Result.Items[I] := SqlInt(sqlite3_value_int64(Cur));
      SQLITE_FLOAT: Result.Items[I] := SqlFloat(sqlite3_value_double(Cur));
      SQLITE_TEXT:
        begin
          Db := sqlite3_context_db_handle(Context);
          Text := sqlite3_value_text(Cur);
          if (Text = nil) and (sqlite3_errcode(Db) = SQLITE_NOMEM) then
            raise EPyMemoryError.Create('');
          Result.Items[I] := SqlStr(StrOfPChar(Text,
            sqlite3_value_bytes(Cur)));
          if not ValidUtf8(Text, sqlite3_value_bytes(Cur)) then
            raise ECodecsUnicodeDecodeError.Create('''utf-8'' codec can''t ' +
              'decode bytes');
        end;
      SQLITE_BLOB:
        begin
          Db := sqlite3_context_db_handle(Context);
          Blob := sqlite3_value_blob(Cur);
          if (Blob = nil) and (sqlite3_errcode(Db) = SQLITE_NOMEM) then
            raise EPyMemoryError.Create('');
          Result.Items[I] := SqlBytes(StrOfPChar(PChar(Blob),
            sqlite3_value_bytes(Cur)));
        end;
    else
      Result.Items[I] := SqlNone;
    end;
  end;
end;

{ set_sqlite_error, for the exception in hand }
procedure SetSqliteError(Context: Pointer; E: Exception; const Msg: string);
var
  Ctx: TCallbackContext;
begin
  { these two have numbers of their own }
  if E is EPyMemoryError then
    sqlite3_result_error_nomem(Context)
  else if E is EPyOverflowError then
    sqlite3_result_error_toobig(Context)
  else
    sqlite3_result_error(Context, PChar(Msg), -1);
  { the program may want to see the error itself }
  Ctx := TCallbackContext(sqlite3_user_data(Context));
  PrintOrClear(E, Ctx);
end;

procedure FuncCallback(Context: Pointer; Argc: Integer; Argv: PPointer);
  cdecl;
var
  Ctx: TCallbackContext;
  Args, Ret: TSqlValue;
begin
  { no exception may go through the code of the library }
  try
    Args := BuildPyParams(Context, Argc, Argv);
    Ctx := TCallbackContext(sqlite3_user_data(Context));
    if not Assigned(Ctx.Func) then
      raise EPyTypeError.Create('''NoneType'' object is not callable');
    Ret := Ctx.Func(Args);
    SetResult(Context, Ret);
  except
    on E: Exception do
      SetSqliteError(Context, E, 'user-defined function raised exception');
  end;
end;

type
  PSqlAggregate = ^TSqlAggregate;

procedure StepCallback(Context: Pointer; Argc: Integer; Params: PPointer);
  cdecl;
var
  Ctx: TCallbackContext;
  Instance: PSqlAggregate;
  Args: TSqlValue;
begin
  Ctx := TCallbackContext(sqlite3_user_data(Context));
  { the library keeps room for one reference for each group }
  Instance := PSqlAggregate(sqlite3_aggregate_context(Context,
    SizeOf(Pointer)));
  if Instance = nil then
  begin
    SetSqliteError(Context, EPyMemoryError.Create(''),
      'unable to allocate SQLite aggregate context');
    Exit;
  end;
  { the first row of the group }
  if Instance^ = nil then
    try
      if Assigned(Ctx.AggFactory) then
        Instance^ := Ctx.AggFactory()
      else
        Instance^ := Ctx.AggClass.Create;
    except
      on E: Exception do
      begin
        Instance^ := nil;
        SetSqliteError(Context, E,
          'user-defined aggregate''s ''__init__'' method raised error');
        Exit;
      end;
    end;
  try
    Args := BuildPyParams(Context, Argc, Params);
  except
    on E: Exception do
    begin
      SetSqliteError(Context, E, 'unable to build arguments');
      Exit;
    end;
  end;
  try
    Instance^.Step(Args);
  except
    on E: EPyAttributeError do
      SetSqliteError(Context, E,
        'user-defined aggregate''s ''step'' method not defined');
    on E: Exception do
      SetSqliteError(Context, E,
        'user-defined aggregate''s ''step'' method raised error');
  end;
end;

procedure FinalCallback(Context: Pointer); cdecl;
var
  Instance: PSqlAggregate;
  Ret: TSqlValue;
  Agg: TSqlAggregate;
begin
  { 0 only asks for it }
  Instance := PSqlAggregate(sqlite3_aggregate_context(Context, 0));
  { the group had no rows }
  if (Instance = nil) or (Instance^ = nil) then
    Exit;
  Agg := Instance^;
  Instance^ := nil;
  try
    try
      Ret := Agg.Finalize;
      SetResult(Context, Ret);
    except
      on E: EPyAttributeError do
        SetSqliteError(Context, E,
          'user-defined aggregate''s ''finalize'' method not defined');
      on E: Exception do
        SetSqliteError(Context, E,
          'user-defined aggregate''s ''finalize'' method raised error');
    end;
  finally
    { the object lived for one group only }
    Agg.Free;
  end;
end;

procedure DestructorCallback(P: Pointer); cdecl;
begin
  { the contexts belong to the connection, which frees them }
end;

procedure TSqliteConnection.CreateFunction(const Name: string;
  NArg: Integer; Func: TSqlFunction; Deterministic: Boolean);
var
  Rc, Flags: Integer;
  Ctx: TCallbackContext;
begin
  Flags := SQLITE_UTF8;
  CheckThread;
  CheckConnection;
  if Deterministic then
  { the same input always gives the same result }
  begin
    if sqlite3_libversion_number() < 3008003 then
      raise ENotSupportedError.Create(
        'deterministic=True requires SQLite 3.8.3 or higher');
    Flags := Flags or SQLITE_DETERMINISTIC;
  end;
  Ctx := NewContext;
  Ctx.Func := Func;
  Ctx.Where := 'user-defined function';
  Rc := sqlite3_create_function_v2(FDb, PChar(Name), NArg, Flags, Ctx,
    @FuncCallback, nil, nil, @DestructorCallback);
  if Rc <> SQLITE_OK then
    raise EOperationalError.Create('Error creating function');
end;

procedure InverseCallback(Context: Pointer; Argc: Integer;
  Params: PPointer); cdecl;
var
  Cls: PSqlAggregate;
  Args: TSqlValue;
begin
  { a row leaves the window }
  Cls := PSqlAggregate(sqlite3_aggregate_context(Context, SizeOf(Pointer)));
  try
    Args := BuildPyParams(Context, Argc, Params);
  except
    on E: Exception do
    begin
      SetSqliteError(Context, E, 'unable to build arguments for ' +
        'user-defined aggregate''s ''inverse'' method');
      Exit;
    end;
  end;
  try
    Cls^.Inverse(Args);
  except
    on E: EPyAttributeError do
      SetSqliteError(Context, E,
        'user-defined aggregate''s ''inverse'' method not defined');
    on E: Exception do
      SetSqliteError(Context, E,
        'user-defined aggregate''s ''inverse'' method raised error');
  end;
end;

procedure ValueCallback(Context: Pointer); cdecl;
var
  Cls: PSqlAggregate;
  Res: TSqlValue;
begin
  Cls := PSqlAggregate(sqlite3_aggregate_context(Context, SizeOf(Pointer)));
  try
    { the result so far }
    Res := Cls^.Value;
  except
    on E: EPyAttributeError do
    begin
      SetSqliteError(Context, E,
        'user-defined aggregate''s ''value'' method not defined');
      Exit;
    end;
    on E: Exception do
    begin
      SetSqliteError(Context, E,
        'user-defined aggregate''s ''value'' method raised error');
      Exit;
    end;
  end;
  try
    SetResult(Context, Res);
  except
    on E: Exception do
      SetSqliteError(Context, E, 'unable to set result from ' +
        'user-defined aggregate''s ''value'' method');
  end;
end;

{ nil for Ctx: takes the function away }
procedure TSqliteConnection.AddWindowFunction(const Name: string;
  NumParams: Integer; Ctx: TCallbackContext);
var
  Rc: Integer;
begin
  if Ctx = nil then
    Rc := sqlite3_create_window_function(FDb, PChar(Name), NumParams,
      SQLITE_UTF8, nil, nil, nil, nil, nil, nil)
  else
  begin
    Ctx.Where := 'user-defined aggregate';
    Rc := sqlite3_create_window_function(FDb, PChar(Name), NumParams,
      SQLITE_UTF8, Ctx, @StepCallback, @FinalCallback, @ValueCallback,
      @InverseCallback, @DestructorCallback);
  end;
  if Rc <> SQLITE_OK then
    { Errors are not set on the database connection, so we cannot use
      _pysqlite_seterror(). }
    raise EProgrammingError.Create(string(sqlite3_errstr(Rc)));
end;

procedure CheckWindowFunctions;
begin
  if (sqlite3_libversion_number() < 3025000) or
    (Pointer(sqlite3_create_window_function) = nil) then
    raise ENotSupportedError.Create('create_window_function() requires ' +
      'SQLite 3.25.0 or higher');
end;

procedure TSqliteConnection.CreateWindowFunction(const Name: string;
  NumParams: Integer; AggregateClass: TSqlAggregateClass);
var
  Ctx: TCallbackContext;
begin
  CheckWindowFunctions;
  CheckThread;
  CheckConnection;
  Ctx := nil;
  { nothing removes the function }
  if AggregateClass <> nil then
  begin
    Ctx := NewContext;
    Ctx.AggClass := AggregateClass;
  end;
  AddWindowFunction(Name, NumParams, Ctx);
end;

procedure TSqliteConnection.CreateWindowFunction(const Name: string;
  NumParams: Integer; Factory: TSqlAggregateFactory);
var
  Ctx: TCallbackContext;
begin
  CheckWindowFunctions;
  CheckThread;
  CheckConnection;
  Ctx := NewContext;
  Ctx.AggFactory := Factory;
  AddWindowFunction(Name, NumParams, Ctx);
end;

procedure TSqliteConnection.AddAggregate(const Name: string; NArg: Integer;
  Ctx: TCallbackContext);
var
  Rc: Integer;
begin
  Ctx.Where := 'user-defined aggregate';
  Rc := sqlite3_create_function_v2(FDb, PChar(Name), NArg, SQLITE_UTF8, Ctx,
    nil, @StepCallback, @FinalCallback, @DestructorCallback);
  if Rc <> SQLITE_OK then
    raise EOperationalError.Create('Error creating aggregate');
end;

procedure TSqliteConnection.CreateAggregate(const Name: string;
  NArg: Integer; AggregateClass: TSqlAggregateClass);
var
  Ctx: TCallbackContext;
begin
  CheckThread;
  CheckConnection;
  Ctx := NewContext;
  Ctx.AggClass := AggregateClass;
  AddAggregate(Name, NArg, Ctx);
end;

procedure TSqliteConnection.CreateAggregate(const Name: string;
  NArg: Integer; Factory: TSqlAggregateFactory);
var
  Ctx: TCallbackContext;
begin
  CheckThread;
  CheckConnection;
  Ctx := NewContext;
  Ctx.AggFactory := Factory;
  AddAggregate(Name, NArg, Ctx);
end;

function StrOrNone(P: PChar): TSqlValue;
begin
  if P = nil then
    Result := SqlNone
  else
    Result := SqlStr(string(P));
end;

function AuthorizerCallback(Ctx: Pointer; Action: Integer; Arg1, Arg2,
  DbName, Source: PChar): Integer; cdecl;
var
  Ret: TSqlValue;
begin
  { forbid it when anything goes wrong }
  Result := SQLITE_DENY;
  try
    Ret := TCallbackContext(Ctx).Authorizer(Action, StrOrNone(Arg1),
      StrOrNone(Arg2), StrOrNone(DbName), StrOrNone(Source));
    { the answer is a number }
    if Ret.Kind in [sqInt, sqBool] then
    begin
      if (Ret.I < Low(Integer)) or (Ret.I > High(Integer)) then
        raise EPyOverflowError.Create(
          'Python int too large to convert to C int');
      Result := Ret.I;
    end
    else if Ret.Kind = sqBigInt then
      raise EPyOverflowError.Create(
        'Python int too large to convert to C int')
    else
      { no number: forbid it }
      Result := SQLITE_DENY;
  except
    on E: Exception do
    begin
      PrintOrClear(E, TCallbackContext(Ctx));
      Result := SQLITE_DENY;
    end;
  end;
end;

{ PyObject_IsTrue }
function Truth(const V: TSqlValue): Boolean;
begin
  case V.Kind of
    sqNone: Result := False;
    sqBool, sqInt: Result := V.I <> 0;
    sqBigInt: Result := True;
    sqFloat: Result := V.F <> 0;
    sqStr, sqBytes, sqByteArray: Result := V.S <> '';
    sqTuple, sqList, sqDict: Result := Length(V.Items) > 0;
  else
    Result := True;
  end;
end;

function ProgressCallback(Ctx: Pointer): Integer; cdecl;
var
  Ret: TSqlValue;
begin
  try
    { true stops the statement }
    Ret := TCallbackContext(Ctx).Progress();
    Result := Ord(Truth(Ret));
  except
    on E: Exception do
    begin
      PrintOrClear(E, TCallbackContext(Ctx));
      { anything but 0 stops it }
      Result := -1;
    end;
  end;
end;

function TraceCallback(T: LongWord; Ctx, Stmt, Sql: Pointer): Integer;
  cdecl;
var
  Expanded: PChar;
  Statement: string;
begin
  Result := 0;
  if T <> SQLITE_TRACE_STMT then
    Exit;
  try
    { the statement with its values }
    Expanded := sqlite3_expanded_sql(Stmt);
    if Expanded = nil then
    begin
      if sqlite3_errcode(sqlite3_db_handle(Stmt)) = SQLITE_NOMEM then
        Exit;
      PrintOrClear(EDataError.Create('Expanded SQL string exceeds the ' +
        'maximum string length'), TCallbackContext(Ctx));
      { Fall back to unexpanded sql }
      Statement := string(PChar(Sql));
    end
    else
    begin
      Statement := string(Expanded);
      sqlite3_free(Expanded);
    end;
    TCallbackContext(Ctx).Trace(Statement);
  except
    on E: Exception do
      PrintOrClear(E, TCallbackContext(Ctx));
  end;
end;

procedure TSqliteConnection.SetAuthorizer(Callable: TSqlAuthorizer);
var
  Rc: Integer;
  Ctx: TCallbackContext;
begin
  CheckThread;
  CheckConnection;
  if not Assigned(Callable) then
  begin
    { none any more }
    Rc := sqlite3_set_authorizer(FDb, nil, nil);
    FAuthorizerCtx := nil;
  end
  else
  begin
    Ctx := NewContext;
    Ctx.Authorizer := Callable;
    Ctx.Where := 'authorizer';
    Rc := sqlite3_set_authorizer(FDb, @AuthorizerCallback, Ctx);
    FAuthorizerCtx := Ctx;
  end;
  if Rc <> SQLITE_OK then
  begin
    FAuthorizerCtx := nil;
    raise EOperationalError.Create('Error setting authorizer callback');
  end;
end;

procedure TSqliteConnection.SetProgressHandler(Callable: TSqlProgress;
  N: Integer);
var
  Ctx: TCallbackContext;
begin
  CheckThread;
  CheckConnection;
  if not Assigned(Callable) then
  begin
    { None clears the progress handler previously set }
    sqlite3_progress_handler(FDb, 0, nil, nil);
    FProgressCtx := nil;
  end
  else
  begin
    Ctx := NewContext;
    Ctx.Progress := Callable;
    Ctx.Where := 'progress handler';
    sqlite3_progress_handler(FDb, N, @ProgressCallback, Ctx);
    FProgressCtx := Ctx;
  end;
end;

procedure TSqliteConnection.SetTraceCallback(Callable: TSqlTrace);
var
  Ctx: TCallbackContext;
begin
  CheckThread;
  CheckConnection;
  if not Assigned(Callable) then
  begin
    sqlite3_trace_v2(FDb, SQLITE_TRACE_STMT, nil, nil);
    FTraceCtx := nil;
  end
  else
  begin
    Ctx := NewContext;
    Ctx.Trace := Callable;
    Ctx.Where := 'trace callback';
    sqlite3_trace_v2(FDb, SQLITE_TRACE_STMT, @TraceCallback, Ctx);
    FTraceCtx := Ctx;
  end;
end;

procedure TSqliteConnection.EnableLoadExtension(OnOff: Boolean);
begin
  { not in every library }
  if Pointer(sqlite3_enable_load_extension) = nil then
    raise EPyAttributeError.Create('''sqlite3.Connection'' object has no ' +
      'attribute ''enable_load_extension''');
  PyAudit.AuditEvent('sqlite3.enable_load_extension', [Self, OnOff]);
  CheckThread;
  CheckConnection;
  if sqlite3_enable_load_extension(FDb, Ord(OnOff)) <> SQLITE_OK then
    raise EOperationalError.Create('Error enabling load extension');
end;

procedure TSqliteConnection.LoadExtension(const Name: string;
  const EntryPoint: string; HasEntryPoint: Boolean);
var
  ErrMsg, Entry: PChar;
begin
  if Pointer(sqlite3_load_extension) = nil then
    raise EPyAttributeError.Create('''sqlite3.Connection'' object has no ' +
      'attribute ''load_extension''');
  PyAudit.AuditEvent('sqlite3.load_extension', [Self, Name]);
  CheckThread;
  CheckConnection;
  ErrMsg := nil;
  { without a name the library finds the function itself }
  if HasEntryPoint then
    Entry := PChar(EntryPoint)
  else
    Entry := nil;
  if sqlite3_load_extension(FDb, PChar(Name), Entry, @ErrMsg) <> 0 then
    raise EOperationalError.Create(string(ErrMsg));
end;

procedure TSqliteConnection.CheckThread;
begin
  { the library is not always safe for more }
  if FCheckSameThread then
    if GetCurrentThreadId <> FThreadIdent then
      raise EProgrammingError.CreateFmt('SQLite objects created in a ' +
        'thread can only be used in that same thread. The object was ' +
        'created in thread id %u and this is thread id %u.',
        [QWord(PtrUInt(FThreadIdent)), QWord(PtrUInt(GetCurrentThreadId))]);
end;

function TSqliteConnection.GetIsolationLevel: string;
begin
  CheckConnection;
  Result := string(FIsolationLevel);
end;

function TSqliteConnection.GetHasIsolationLevel: Boolean;
begin
  CheckConnection;
  Result := FIsolationLevel <> nil;
end;

function TSqliteConnection.GetTotalChanges: Int64;
begin
  CheckConnection;
  Result := sqlite3_total_changes(FDb);
end;

function TSqliteConnection.GetInTransaction: Boolean;
begin
  CheckConnection;
  { the library works alone outside a transaction }
  Result := sqlite3_get_autocommit(FDb) = 0;
end;

procedure TSqliteConnection.SetIsolationLevelValue(const V: TSqlValue);
begin
  if V.Kind = sqNone then
  begin
    FIsolationLevel := nil;
    { Execute a COMMIT to re-enable autocommit mode }
    Commit;
    Exit;
  end;
  FIsolationLevel := IsolationLevelConverter(V);
end;

procedure TSqliteConnection.SetIsolationLevel(const V: TSqlValue);
begin
  SetIsolationLevelValue(V);
end;

function TSqliteConnection.Execute(const Sql: string): TSqliteCursor;
begin
  Result := Execute(Sql, SqlTuple([]));
end;

function TSqliteConnection.Execute(const Sql: string;
  const Parameters: TSqlValue): TSqliteCursor;
begin
  Result := Cursor;
  try
    Result.QueryExecute(False, Sql, Parameters, True);
  { the cursor belongs to nobody yet }
  except
    Result.Free;
    raise;
  end;
  { the connection frees it later }
  FOwnCursors.Add(Result);
end;

function TSqliteConnection.ExecuteMany(const Sql: string;
  const SeqOfParameters: TSqlValue): TSqliteCursor;
begin
  Result := Cursor;
  try
    Result.QueryExecute(True, Sql, SeqOfParameters, True);
  except
    Result.Free;
    raise;
  end;
  FOwnCursors.Add(Result);
end;

function TSqliteConnection.ExecuteScript(const Script: string):
  TSqliteCursor;
begin
  Result := Cursor;
  try
    Result.ExecuteScript(Script);
  except
    Result.Free;
    raise;
  end;
  FOwnCursors.Add(Result);
end;

function CollationCallback(Context: Pointer; Text1Length: Integer;
  Text1Data: Pointer; Text2Length: Integer; Text2Data: Pointer): Integer;
  cdecl;
var
  S1, S2: string;
  RetVal: TSqlValue;
begin
  Result := 0;
  { it failed before: do no more }
  if PendingError <> nil then
    Exit;
  try
    S1 := StrOfPChar(PChar(Text1Data), Text1Length);
    S2 := StrOfPChar(PChar(Text2Data), Text2Length);
    if not ValidUtf8(PChar(S1), Length(S1)) or
      not ValidUtf8(PChar(S2), Length(S2)) then
      raise ECodecsUnicodeDecodeError.Create(
        '''utf-8'' codec can''t decode bytes');
    RetVal := TCallbackContext(Context).Collation(S1, S2);
  except
    { the exception stays, as PyErr_Occurred() after the callback }
    SetPending(Exception(AcquireExceptionObject));
    Exit;
  end;
  { PyLong_AsLongAndOverflow }
  if RetVal.Kind in [sqInt, sqBool] then
  begin
    { only the sign counts }
    if RetVal.I > 0 then
      Result := 1
    else if RetVal.I < 0 then
      Result := -1;
  end
  else if RetVal.Kind = sqBigInt then
  begin
    { the overflow, -1 or 1 }
    if (RetVal.S <> '') and (RetVal.S[1] = '-') then
      Result := -1
    else
      Result := 1;
  end
  else if RetVal.Kind = sqFloat then
  begin
    { a float is not an int: TypeError, cleared }
    Result := 0;
  end
  else
    Result := 0;
end;

procedure TSqliteConnection.CreateCollation(const Name: string;
  Callable: TSqlCollation);
var
  Ctx: TCallbackContext;
  Rc: Integer;
begin
  CheckThread;
  CheckConnection;
  if not Assigned(Callable) then
    Rc := sqlite3_create_collation_v2(FDb, PChar(Name), SQLITE_UTF8, nil,
      nil, nil)
  else
  begin
    Ctx := NewContext;
    Ctx.Collation := Callable;
    Ctx.Where := 'collation';
    Rc := sqlite3_create_collation_v2(FDb, PChar(Name), SQLITE_UTF8, Ctx,
      @CollationCallback, @DestructorCallback);
  end;
  if Rc <> SQLITE_OK then
  begin
    SetError(FDb);
    raise EInternalError.Create('create_collation failed');
  end;
end;

procedure TSqliteConnection.Interrupt;
begin
  CheckConnection;
  sqlite3_interrupt(FDb);
end;

procedure TSqliteConnection.Backup(Target: TSqliteConnection;
  Pages: Integer; Progress: TSqlBackupProgress; const Name: string;
  Sleep: Double);
var
  Rc, SleepMs: Integer;
  BckConn, BckHandle: Pointer;
begin
  SleepMs := Trunc(Sleep * 1000.0);
  CheckThread;
  CheckConnection;
  if Target = nil then
    raise EPyTypeError.Create('backup() argument ''target'' must be ' +
      'sqlite3.Connection, not None');
  Target.CheckConnection;
  if Target = Self then
    raise EPyValueError.Create(
      'target cannot be the same connection instance');
  { all pages at once }
  if Pages = 0 then
    Pages := -1;
  BckConn := Target.FDb;
  BckHandle := sqlite3_backup_init(BckConn, 'main', FDb, PChar(Name));
  if BckHandle = nil then
  begin
    SetError(BckConn);
    raise EInternalError.Create('backup_init failed');
  end;
  repeat
    Rc := sqlite3_backup_step(BckHandle, Pages);
    if Assigned(Progress) then
      { the program may show how far it is }
      try
        Progress(Rc, sqlite3_backup_remaining(BckHandle),
          sqlite3_backup_pagecount(BckHandle));
      except
        { stop the backup before the error goes on }
        sqlite3_backup_finish(BckHandle);
        raise;
      end;
    { Sleep for a while if there are still further pages to copy and the
      engine could not make any progress }
    if (Rc = SQLITE_BUSY) or (Rc = SQLITE_LOCKED) then
      sqlite3_sleep(SleepMs);
  until not ((Rc = SQLITE_OK) or (Rc = SQLITE_BUSY) or
    (Rc = SQLITE_LOCKED));
  { this also gives the error of the steps }
  Rc := sqlite3_backup_finish(BckHandle);
  if Rc <> SQLITE_OK then
  begin
    SetError(BckConn);
    raise EInternalError.Create('backup failed');
  end;
end;

function TSqliteConnection.Serialize(const Name: string): RawByteString;
var
  Size: Int64;
  Flags: LongWord;
  Data: PChar;
begin
  if Pointer(sqlite3_serialize) = nil then
    raise EPyAttributeError.Create('''sqlite3.Connection'' object has no ' +
      'attribute ''serialize''');
  CheckThread;
  CheckConnection;
  Flags := SQLITE_SERIALIZE_NOCOPY;
  Size := 0;
  Data := sqlite3_serialize(FDb, PChar(Name), @Size, Flags);
  { without a copy only databases in memory work }
  if Data = nil then
  begin
    Flags := Flags and not SQLITE_SERIALIZE_NOCOPY;
    Data := sqlite3_serialize(FDb, PChar(Name), @Size, Flags);
  end;
  if Data = nil then
    raise EOperationalError.CreateFmt('unable to serialize ''%s''', [Name]);
  Result := StrOfPChar(Data, Size);
  { only a copy is ours to free }
  if (Flags and SQLITE_SERIALIZE_NOCOPY) = 0 then
    sqlite3_free(Data);
end;

procedure TSqliteConnection.Deserialize(const Data: RawByteString;
  const Name: string);
var
  Size: Int64;
  Buf: Pointer;
  Rc: Integer;
begin
  if Pointer(sqlite3_deserialize) = nil then
    raise EPyAttributeError.Create('''sqlite3.Connection'' object has no ' +
      'attribute ''deserialize''');
  CheckThread;
  CheckConnection;
  Size := Length(Data);
  { the library frees it, so it must come from there }
  Buf := sqlite3_malloc64(Size);
  if Buf = nil then
    raise EPyMemoryError.Create('');
  if Size > 0 then
    System.Move(Data[1], Buf^, Size);
  Rc := sqlite3_deserialize(FDb, PChar(Name), Buf, Size, Size,
    SQLITE_DESERIALIZE_FREEONCLOSE or SQLITE_DESERIALIZE_RESIZEABLE);
  if Rc <> SQLITE_OK then
  begin
    SetError(FDb);
    raise EInternalError.Create('deserialize failed');
  end;
end;

function TSqliteConnection.Enter: TSqliteConnection;
begin
  CheckConnection;
  Result := Self;
end;

function TSqliteConnection.ExitContext(ExcHappened: Boolean): Boolean;
begin
  if not ExcHappened then
  begin
    try
      Commit;
    except
      { If commit fails, we try to roll back in order to unlock the
        database. If rollback also fails, we chain the exceptions. }
      try
        Rollback;
      except
      { the first error is the one to report }
      end;
      raise;
    end;
  end
  else
    Rollback;
  Result := False;
end;

function TSqliteConnection.SetLimit(Category, Limit: Integer): Integer;
begin
  CheckThread;
  CheckConnection;
  { the old value comes back }
  Result := sqlite3_limit(FDb, Category, Limit);
  if Result < 0 then
    raise EProgrammingError.Create('''category'' is out of bounds');
end;

function TSqliteConnection.GetLimit(Category: Integer): Integer;
begin
  Result := SetLimit(Category, -1);
end;

function IsIntConfig(Op: Integer): Boolean;
begin
  case Op of
    SQLITE_DBCONFIG_ENABLE_FKEY, SQLITE_DBCONFIG_ENABLE_TRIGGER,
    SQLITE_DBCONFIG_ENABLE_FTS3_TOKENIZER,
    SQLITE_DBCONFIG_ENABLE_LOAD_EXTENSION, SQLITE_DBCONFIG_NO_CKPT_ON_CLOSE,
    SQLITE_DBCONFIG_ENABLE_QPSG, SQLITE_DBCONFIG_TRIGGER_EQP,
    SQLITE_DBCONFIG_RESET_DATABASE, SQLITE_DBCONFIG_DEFENSIVE,
    SQLITE_DBCONFIG_WRITABLE_SCHEMA, SQLITE_DBCONFIG_DQS_DDL,
    SQLITE_DBCONFIG_DQS_DML, SQLITE_DBCONFIG_LEGACY_ALTER_TABLE,
    SQLITE_DBCONFIG_ENABLE_VIEW, SQLITE_DBCONFIG_LEGACY_FILE_FORMAT,
    SQLITE_DBCONFIG_TRUSTED_SCHEMA:
      Result := True;
  else
    Result := False;
  end;
end;

procedure TSqliteConnection.SetConfig(Op: Integer; Enable: Boolean);
var
  Actual, Rc: Integer;
begin
  CheckThread;
  CheckConnection;
  if not IsIntConfig(Op) then
    raise EPyValueError.CreateFmt('unknown config ''op'': %d', [Op]);
  Actual := 0;
  Rc := sqlite3_db_config(FDb, Op, Ord(Enable), @Actual);
  if Rc <> SQLITE_OK then
  begin
    SetError(FDb);
    raise EInternalError.Create('db_config failed');
  end;
  { the library refused to change it }
  if Ord(Enable) <> Actual then
    raise EOperationalError.Create('Unable to set config');
end;

function TSqliteConnection.GetConfig(Op: Integer): Boolean;
var
  Current, Rc: Integer;
begin
  CheckThread;
  CheckConnection;
  if not IsIntConfig(Op) then
    raise EPyValueError.CreateFmt('unknown config ''op'': %d', [Op]);
  Current := 0;
  { -1 changes nothing }
  Rc := sqlite3_db_config(FDb, Op, -1, @Current);
  if Rc <> SQLITE_OK then
  begin
    SetError(FDb);
    raise EInternalError.Create('db_config failed');
  end;
  Result := Current <> 0;
end;

function TSqliteConnection.GetAutocommit: TSqlValue;
begin
  CheckThread;
  CheckConnection;
  case FAutocommit of
    acEnabled: Result := SqlBool(True);
    acDisabled: Result := SqlBool(False);
  else
    Result := SqlInt(LEGACY_TRANSACTION_CONTROL);
  end;
end;

procedure TSqliteConnection.SetAutocommit(const V: TSqlValue);
begin
  CheckThread;
  CheckConnection;
  FAutocommit := AutocommitConverter(V);
  if FAutocommit = acEnabled then
  begin
    { leave a transaction that is open }
    if sqlite3_get_autocommit(FDb) = 0 then
      ExecStmt('COMMIT');
  end
  else if FAutocommit = acDisabled then
  begin
    { there must be one now }
    if sqlite3_get_autocommit(FDb) <> 0 then
      ExecStmt('BEGIN');
  end;
end;

{ ---- dump.py ---- }

function SqlQuoteReplace(const S: string; C: Char): string;
begin
  { a quote inside a name is written twice }
  Result := StringReplace(S, C, C + C, [rfReplaceAll]);
end;

function TSqliteConnection.IterDump: TStringArray;
var
  Lines, SqliteSequence, ColumnNames: TStringArray;
  WriteableSchema: Boolean;
  Cu: TSqliteCursor;
  SchemaRes, Rows, Res, Row: TSqlValue;
  I, K: Integer;
  TableName, Sql, TableNameIdent, Q, Cols: string;

  procedure Yield(const S: string);
  { Python gives the lines one by one, here they are collected }
  begin
    SetLength(Lines, Length(Lines) + 1);
    Lines[High(Lines)] := S;
  end;

  function AsText(const V: TSqlValue): string;
  begin
    { str() of an int or a str }
    if V.Kind = sqInt then
      Result := IntToStr(V.I)
    else if V.Kind = sqFloat then
      Result := PythonFloatRepr(V.F)
    else if V.Kind = sqNone then
      Result := 'None'
    else
      Result := V.S;
  end;

begin
  CheckConnection;
  Lines := nil;
  WriteableSchema := False;
  Cu := Cursor;
  try
    Cu.RowFactory := nil;  { Make sure we get predictable results. }
    Yield('BEGIN TRANSACTION;');

    { sqlite_master table contains the SQL CREATE statements for the
      database. }
    SchemaRes := Cu.Execute(
      #10'        SELECT "name", "type", "sql"'#10 +
      '        FROM "sqlite_master"'#10 +
      '            WHERE "sql" NOT NULL AND'#10 +
      '            "type" == ''table'''#10 +
      '            ORDER BY "name"'#10'        ').FetchAll;
    SqliteSequence := nil;
    for I := 0 to High(SchemaRes.Items) do
    begin
      TableName := SchemaRes.Items[I].Items[0].S;
      Sql := SchemaRes.Items[I].Items[2].S;
      { the counters of the table keys; they come at the end }
      if TableName = 'sqlite_sequence' then
      begin
        Rows := Cu.Execute('SELECT * FROM "sqlite_sequence";').FetchAll;
        SetLength(SqliteSequence, 1);
        SqliteSequence[0] := 'DELETE FROM "sqlite_sequence"';
        for K := 0 to High(Rows.Items) do
        begin
          SetLength(SqliteSequence, Length(SqliteSequence) + 1);
          SqliteSequence[High(SqliteSequence)] := Format(
            'INSERT INTO "sqlite_sequence" VALUES(''%s'',%s)',
            [AsText(Rows.Items[K].Items[0]), AsText(Rows.Items[K].Items[1])]);
        end;
        Continue;
      end
      else if TableName = 'sqlite_stat1' then
        Yield('ANALYZE "sqlite_master";')
      { other tables of the library are made by themselves }
      else if System.Copy(TableName, 1, 7) = 'sqlite_' then
        Continue
      { these must be put into the list of tables by hand }
      else if System.Copy(Sql, 1, 20) = 'CREATE VIRTUAL TABLE' then
      begin
        if not WriteableSchema then
        begin
          WriteableSchema := True;
          Yield('PRAGMA writable_schema=ON;');
        end;
        Yield(Format('INSERT INTO sqlite_master(type,name,tbl_name,' +
          'rootpage,sql)VALUES(''table'',''%0:s'',''%0:s'',0,''%1:s'');',
          [SqlQuoteReplace(TableName, ''''), SqlQuoteReplace(Sql, '''')]));
      end
      else
        Yield(Sql + ';');

      { Build the insert statement for each row of the current table }
      TableNameIdent := SqlQuoteReplace(TableName, '"');
      Res := Cu.Execute(Format('PRAGMA table_info("%s")',
        [TableNameIdent])).FetchAll;
      ColumnNames := nil;
      SetLength(ColumnNames, Length(Res.Items));
      for K := 0 to High(Res.Items) do
        ColumnNames[K] := AsText(Res.Items[K].Items[1]);
      Cols := '';
      for K := 0 to High(ColumnNames) do
      begin
        if K > 0 then
          Cols := Cols + ',';
        { the library itself puts the values into quotes }
        Cols := Cols + '''||quote("' + SqlQuoteReplace(ColumnNames[K], '"') +
          '")||''';
      end;
      Q := Format('SELECT ''INSERT INTO "%0:s" VALUES(%1:s)'' FROM "%0:s";',
        [TableNameIdent, Cols]);
      Cu.Execute(Q);
      while Cu.Next(Row) do
        Yield(Row.Items[0].S + ';');
    end;

    { Now when the type is 'index', 'trigger', or 'view' }
    SchemaRes := Cu.Execute(
      #10'        SELECT "name", "type", "sql"'#10 +
      '        FROM "sqlite_master"'#10 +
      '            WHERE "sql" NOT NULL AND'#10 +
      '            "type" IN (''index'', ''trigger'', ''view'')'#10 +
      '        ').FetchAll;
    for I := 0 to High(SchemaRes.Items) do
      Yield(SchemaRes.Items[I].Items[2].S + ';');

    if WriteableSchema then
      Yield('PRAGMA writable_schema=OFF;');

    { gh-79009: Yield statements concerning the sqlite_sequence table at
      the end of the transaction. }
    for I := 0 to High(SqliteSequence) do
      Yield(SqliteSequence[I] + ';');

    Yield('COMMIT;');
  finally
    Cu.Free;
  end;
  Result := Lines;
end;

{ ---- row.c ---- }

constructor TSqliteRow.Create(Cursor: TSqliteCursor; const Data: TSqlValue);
begin
  inherited Create;
  if not (Data.Kind = sqTuple) then
    raise EPyTypeError.CreateFmt('Row() argument 2 must be tuple, not %s',
      [SqlTypeName(Data)]);
  FData := Data;
  FHasDescription := Cursor.FHasDescription;
  { a copy, as the cursor may read something else later }
  FDescription := System.Copy(Cursor.FDescription);
end;

function TSqliteRow.Item(Index: Integer): TSqlValue;
begin
  { from the end, as in Python }
  if Index < 0 then
    Inc(Index, Length(FData.Items));
  if (Index < 0) or (Index >= Length(FData.Items)) then
    raise EPyIndexError.Create('tuple index out of range');
  Result := FData.Items[Index];
end;

function EqualIgnoreCase(const Left, Right: string): Boolean;
var
  I: Integer;
begin
  if Left = Right then
    Exit(True);
  { other letters must be exactly the same }
  for I := 1 to Length(Left) do
    if Ord(Left[I]) >= 128 then
      Exit(False);
  for I := 1 to Length(Right) do
    if Ord(Right[I]) >= 128 then
      Exit(False);
  Result := LowerCase(Left) = LowerCase(Right);
end;

function TSqliteRow.ItemByName(const Key: string): TSqlValue;
var
  I: Integer;
begin
  if not FHasDescription then
    raise EPyIndexError.Create('No item with key ' + ReprStr(Key));
  for I := 0 to High(FDescription) do
    { the first column with this name }
    if EqualIgnoreCase(Key, FDescription[I]) then
      Exit(FData.Items[I]);
  raise EPyIndexError.Create('No item with that key');
end;

function TSqliteRow.Len: Integer;
begin
  Result := Length(FData.Items);
end;

function TSqliteRow.Keys: TStringArray;
begin
  Result := nil;
  if FHasDescription then
    Result := System.Copy(FDescription);
end;

function TSqliteRow.Equals(Obj: TObject): Boolean;
var
  Other: TSqliteRow;
  I: Integer;
begin
  if not (Obj is TSqliteRow) then
    Exit(False);
  Other := TSqliteRow(Obj);
  if (FHasDescription <> Other.FHasDescription) or
    (Length(FDescription) <> Length(Other.FDescription)) then
    Exit(False);
  for I := 0 to High(FDescription) do
    if FDescription[I] <> Other.FDescription[I] then
      Exit(False);
  Result := SqlEqual(FData, Other.FData);
end;

class function TSqliteRow.Factory(Cursor: TSqliteCursor;
  const Row: TSqlValue): TSqlValue;
begin
  Result := SqlObject(TSqliteRow.Create(Cursor, Row));
end;

{ ---- blob.c ---- }

destructor TSqliteBlob.Destroy;
begin
  CloseBlob;
  if (FConnection <> nil) and (FConnection.FBlobs <> nil) then
    { the connection must not close it again }
    FConnection.FBlobs.Remove(Self);
  inherited Destroy;
end;

procedure TSqliteBlob.CloseBlob;
var
  Blob: Pointer;
begin
  if FBlob <> nil then
  { cleared first, so that it is closed only once }
  begin
    Blob := FBlob;
    FBlob := nil;
    sqlite3_blob_close(Blob);
  end;
end;

procedure TSqliteBlob.CheckBlob;
begin
  if FConnection = nil then
    raise EProgrammingError.Create('Cannot operate on a closed database.');
  FConnection.CheckConnection;
  FConnection.CheckThread;
  if FBlob = nil then
    raise EProgrammingError.Create('Cannot operate on a closed blob.');
end;

procedure TSqliteBlob.Close;
begin
  if FConnection = nil then
    raise EProgrammingError.Create('Cannot operate on a closed database.');
  FConnection.CheckConnection;
  FConnection.CheckThread;
  CloseBlob;
end;

procedure TSqliteBlob.SetError(Rc: Integer);
begin
  { raises if the library has an error }
  Sqlite3.SetError(FConnection.FDb);
  raise EInternalError.Create('blob error');
end;

function TSqliteBlob.ReadSingle(Offset: Integer): Integer;
var
  Buf: Byte;
  Rc: Integer;
begin
  Buf := 0;
  Rc := sqlite3_blob_read(FBlob, @Buf, 1, Offset);
  if Rc <> SQLITE_OK then
    SetError(Rc);
  Result := Buf;
end;

function TSqliteBlob.ReadMultiple(Length, Offset: Integer): RawByteString;
var
  Rc: Integer;
begin
  { PyBytes_FromStringAndSize(NULL, length) }
  if Length < 0 then
    raise ESqliteSystemError.Create(
      'Negative size passed to PyBytes_FromStringAndSize');
  Result := '';
  SetLength(Result, Length);
  if Length = 0 then
    Exit;
  Rc := sqlite3_blob_read(FBlob, @Result[1], Length, Offset);
  if Rc <> SQLITE_OK then
    SetError(Rc);
end;

function TSqliteBlob.Read(Length: Integer): RawByteString;
var
  BlobLen, MaxReadLen: Integer;
begin
  CheckBlob;
  { Make sure we never read past "EOB". Also read the rest of the blob if
    a negative length is specified. }
  BlobLen := sqlite3_blob_bytes(FBlob);
  MaxReadLen := BlobLen - FOffset;
  if (Length < 0) or (Length > MaxReadLen) then
    Length := MaxReadLen;
  if Length = 0 then
    Exit('');
  Result := ReadMultiple(Length, FOffset);
  Inc(FOffset, Length);
end;

procedure TSqliteBlob.InnerWrite(const Buf: RawByteString; Offset: Integer);
var
  BlobLen, RemainingLen, Rc: Integer;
begin
  BlobLen := sqlite3_blob_bytes(FBlob);
  RemainingLen := BlobLen - Offset;
  { the size of a blob is fixed }
  if Length(Buf) > RemainingLen then
    raise EPyValueError.Create('data longer than blob length');
  if Buf = '' then
    Exit;
  Rc := sqlite3_blob_write(FBlob, @Buf[1], Length(Buf), Offset);
  if Rc <> SQLITE_OK then
    SetError(Rc);
end;

procedure TSqliteBlob.Write(const Data: RawByteString);
begin
  CheckBlob;
  InnerWrite(Data, FOffset);
  Inc(FOffset, Length(Data));
end;

procedure TSqliteBlob.Seek(Offset: Integer; Origin: Integer);
var
  BlobLen: Integer;
begin
  CheckBlob;
  BlobLen := sqlite3_blob_bytes(FBlob);
  { 0 from the start, 1 from here, 2 from the end }
  case Origin of
    0: ;
    1:
      begin
        if Offset > High(Integer) - FOffset then
          raise EPyOverflowError.Create('seek offset results in overflow');
        Inc(Offset, FOffset);
      end;
    2:
      begin
        if Offset > High(Integer) - BlobLen then
          raise EPyOverflowError.Create('seek offset results in overflow');
        Inc(Offset, BlobLen);
      end;
  else
    raise EPyValueError.Create('''origin'' should be os.SEEK_SET, ' +
      'os.SEEK_CUR, or os.SEEK_END');
  end;
  if (Offset < 0) or (Offset > BlobLen) then
    raise EPyValueError.Create('offset out of blob range');
  FOffset := Offset;
end;

function TSqliteBlob.Tell: Integer;
begin
  CheckBlob;
  Result := FOffset;
end;

function TSqliteBlob.Enter: TSqliteBlob;
begin
  CheckBlob;
  Result := Self;
end;

function TSqliteBlob.ExitContext: Boolean;
begin
  CheckBlob;
  CloseBlob;
  Result := False;
end;

function TSqliteBlob.Len: Integer;
begin
  CheckBlob;
  Result := sqlite3_blob_bytes(FBlob);
end;

{ get_subscript_index }
function TSqliteBlob.SubscriptIndex(I: Int64): Integer;
var
  BlobLen: Integer;
begin
  BlobLen := sqlite3_blob_bytes(FBlob);
  if I < 0 then
    Inc(I, BlobLen);
  if (I < 0) or (I >= BlobLen) then
    raise EPyIndexError.Create('Blob index out of range');
  Result := I;
end;

function TSqliteBlob.GetItem(Index: Int64): Integer;
begin
  CheckBlob;
  Result := ReadSingle(SubscriptIndex(Index));
end;

{ PySlice_Unpack and PySlice_AdjustIndices }
function AdjustSlice(Len: Int64; HasStart: Boolean; var Start: Int64;
  HasStop: Boolean; var Stop: Int64; Step: Int64): Int64;
begin
  if Step = 0 then
    raise EPyValueError.Create('slice step cannot be zero');
  if not HasStart then
    if Step < 0 then
      Start := High(Int64)
    else
      Start := 0;
  if not HasStop then
    if Step < 0 then
      Stop := Low(Int64)
    else
      Stop := High(Int64);
  if Start < 0 then
  begin
    { from the end }
    Inc(Start, Len);
    if Start < 0 then
      if Step < 0 then
        Start := -1
      else
        Start := 0;
  end
  else if Start >= Len then
    if Step < 0 then
      Start := Len - 1
    else
      Start := Len;
  if Stop < 0 then
  begin
    if Stop = Low(Int64) then
      Stop := -1
    else
      Inc(Stop, Len);
    if Stop < 0 then
      if Step < 0 then
        Stop := -1
      else
        Stop := 0;
  end
  else if Stop >= Len then
    if Step < 0 then
      Stop := Len - 1
    else
      Stop := Len;
  if Step < 0 then
  begin
    { count the items, the last one included }
    if Stop < Start then
      Exit((Start - Stop - 1) div (-Step) + 1);
  end
  else if Start < Stop then
    Exit((Stop - Start - 1) div Step + 1);
  Result := 0;
end;

function TSqliteBlob.GetSlice(HasStart: Boolean; Start: Int64;
  HasStop: Boolean; Stop: Int64; Step: Int64): RawByteString;
var
  N, I, J: Int64;
  Blob: RawByteString;
begin
  CheckBlob;
  N := AdjustSlice(sqlite3_blob_bytes(FBlob), HasStart, Start, HasStop,
    Stop, Step);
  { one piece }
  if Step = 1 then
    Exit(ReadMultiple(N, Start));
  { read the whole part, then take single bytes }
  Blob := ReadMultiple(Stop - Start, Start);
  Result := '';
  SetLength(Result, N);
  J := 0;
  for I := 0 to N - 1 do
  begin
    Result[I + 1] := Blob[J + 1];
    Inc(J, Step);
  end;
end;

procedure TSqliteBlob.SetItem(Index: Int64; const Value: TSqlValue);
var
  I: Integer;
  Val: Int64;
begin
  CheckBlob;
  if not (Value.Kind in [sqInt, sqBool, sqBigInt]) then
    raise EPyTypeError.CreateFmt('''%s'' object cannot be interpreted as ' +
      'an integer', [SqlTypeName(Value)]);
  I := SubscriptIndex(Index);
  { too large in any case }
  if Value.Kind = sqBigInt then
    Val := -1
  else
    Val := Value.I;
  if (Val < 0) or (Val > 255) then
    raise EPyValueError.Create('byte must be in range(0, 256)');
  { Downcast to avoid endianness problems. }
  InnerWrite(Chr(Val), I);
end;

procedure TSqliteBlob.SetSlice(HasStart: Boolean; Start: Int64;
  HasStop: Boolean; Stop: Int64; Step: Int64; const Value: RawByteString);
var
  N, I, J: Int64;
  BlobBuf: RawByteString;
begin
  CheckBlob;
  N := AdjustSlice(sqlite3_blob_bytes(FBlob), HasStart, Start, HasStop,
    Stop, Step);
  if N = 0 then
    Exit;
  { the size cannot change }
  if Length(Value) <> N then
    raise EPyIndexError.Create('Blob slice assignment is wrong size')
  else if Step = 1 then
    InnerWrite(Value, Start)
  else
  begin
    { read, change some bytes and write all back }
    BlobBuf := ReadMultiple(Stop - Start, Start);
    J := 0;
    for I := 0 to N - 1 do
    begin
      BlobBuf[J + 1] := Value[I + 1];
      Inc(J, Step);
    end;
    InnerWrite(BlobBuf, Start);
  end;
end;

{ ---- the aggregate's methods that the class does not define ---- }

constructor TSqlAggregate.Create;
begin
  inherited Create;
end;

procedure TSqlAggregate.Step(const Args: TSqlValue);
begin
  { the message is the one of Python }
  raise EPyAttributeError.CreateFmt('''%s'' object has no attribute ' +
    '''step''', [ClassName]);
end;

function TSqlAggregate.Finalize: TSqlValue;
begin
  Result := SqlNone;
  raise EPyAttributeError.CreateFmt('''%s'' object has no attribute ' +
    '''finalize''', [ClassName]);
end;

function TSqlAggregate.Value: TSqlValue;
begin
  Result := SqlNone;
  raise EPyAttributeError.CreateFmt('''%s'' object has no attribute ' +
    '''value''', [ClassName]);
end;

procedure TSqlAggregate.Inverse(const Args: TSqlValue);
begin
  raise EPyAttributeError.CreateFmt('''%s'' object has no attribute ' +
    '''inverse''', [ClassName]);
end;

{ ---- module.c ---- }

function SqliteConnectArgs(const Database: string): TSqliteConnectArgs;
begin
  Result.Database := Database;
  Result.Timeout := 5.0;
  Result.DetectTypes := 0;
  Result.IsolationLevel := SqlStr('');
  Result.CheckSameThread := True;
  Result.CachedStatements := 128;
  Result.Uri := False;
  Result.Autocommit := SqlInt(LEGACY_TRANSACTION_CONTROL);
end;

function SqliteConnect(const Args: TSqliteConnectArgs;
  AFactory: TSqliteFactory): TSqliteConnection;
begin
  if Assigned(AFactory) then
    Result := AFactory(Args)
  else
    Result := TSqliteConnection.Create(Args.Database, Args.Timeout,
      Args.DetectTypes, Args.IsolationLevel, Args.CheckSameThread,
      Args.CachedStatements, Args.Uri, Args.Autocommit);
end;

function SqliteConnect(const Database: string; Timeout: Double;
  DetectTypes: Integer): TSqliteConnection;
begin
  { the usual values of Python }
  Result := SqliteConnect(Database, Timeout, DetectTypes, SqlStr(''), True,
    nil, 128, False, SqlInt(LEGACY_TRANSACTION_CONTROL));
end;

function SqliteConnect(const Database: string; Timeout: Double;
  DetectTypes: Integer; const IsolationLevel: TSqlValue;
  CheckSameThread: Boolean; AFactory: TSqliteConnectionClass;
  CachedStatements: Integer; Uri: Boolean): TSqliteConnection;
begin
  Result := SqliteConnect(Database, Timeout, DetectTypes, IsolationLevel,
    CheckSameThread, AFactory, CachedStatements, Uri,
    SqlInt(LEGACY_TRANSACTION_CONTROL));
end;

function SqliteConnect(const Database: string; Timeout: Double;
  DetectTypes: Integer; const IsolationLevel: TSqlValue;
  CheckSameThread: Boolean; AFactory: TSqliteConnectionClass;
  CachedStatements: Integer; Uri: Boolean;
  const Autocommit: TSqlValue): TSqliteConnection;
begin
  { the program may bring its own class }
  if AFactory = nil then
    AFactory := TSqliteConnection;
  Result := AFactory.Create(Database, Timeout, DetectTypes, IsolationLevel,
    CheckSameThread, CachedStatements, Uri, Autocommit);
end;

function CompleteStatement(const Statement: string): Boolean;
begin
  LoadLib;
  if Pos(#0, Statement) > 0 then
    raise EPyValueError.Create('embedded null character');
  Result := sqlite3_complete(PChar(Statement)) <> 0;
end;

procedure RegisterAdapter(const AType: TSqlType; Adapter: TSqlAdapter);
begin
  { a basic type is adapted; there's a performance optimization if that's
    not the case (99 % of all usages) }
  if (AType.Cls = nil) and (AType.Kind in [sqInt, sqFloat, sqStr,
    sqByteArray]) then
    BaseTypeAdapted := True;
  MicroprotocolsAdd(AType, Adapter);
end;

procedure RegisterConverter(const TypeName: string;
  Converter: TSqlConverter);
var
  Name: string;
  I: Integer;
begin
  { names count without capital letters }
  Name := UpperCase(TypeName);
  for I := 0 to High(ConvNames) do
    if ConvNames[I] = Name then
    begin
      ConvFuncs[I] := Converter;
      Exit;
    end;
  SetLength(ConvNames, Length(ConvNames) + 1);
  SetLength(ConvFuncs, Length(ConvFuncs) + 1);
  ConvNames[High(ConvNames)] := Name;
  ConvFuncs[High(ConvFuncs)] := Converter;
end;

function ConverterNames: TStringArray;
begin
  Result := System.Copy(ConvNames);
end;

procedure EnableCallbackTracebacks(Enable: Boolean);
begin
  CallbackTracebacks := Enable;
end;

function Adapt(const Obj: TSqlValue): TSqlValue;
begin
  Result := MicroprotocolsAdapt(Obj, False, SqlNone);
end;

function Adapt(const Obj, Alt: TSqlValue): TSqlValue;
begin
  Result := MicroprotocolsAdapt(Obj, True, Alt);
end;

function SqliteVersion: string;
begin
  LoadLib;
  Result := string(sqlite3_libversion());
end;

function SqliteVersionInfo: TInt64Array;
var
  S, Part: string;
  P: Integer;
begin
  Result := nil;
  S := SqliteVersion + '.';
  while S <> '' do
  begin
    P := Pos('.', S);
    Part := System.Copy(S, 1, P - 1);
    Delete(S, 1, P);
    { one number for each part }
    SetLength(Result, Length(Result) + 1);
    Result[High(Result)] := StrToInt64(Part);
  end;
end;

function ThreadSafety: Integer;
begin
  LoadLib;
  { get_threadsafety: the DB-API levels of SQLite's modes }
  case sqlite3_threadsafe() of
    0: Result := 0;  { Single-thread mode; threads may not share the
                       module. }
    1: Result := 3;  { Serialized mode; threads may share the module,
                       connections, and cursors. }
    2: Result := 1;  { Multi-thread mode; threads may share the module,
                       but not connections. }
  else
    raise EPyRuntimeError.Create('Unable to interpret SQLite threadsafety ' +
      'mode');
  end;
end;

{ ---- dbapi2.py ---- }

type
  TDefaults = class
  public
    function AdaptDate(const Val: TSqlValue): TSqlValue;
    function AdaptDateTime(const Val: TSqlValue): TSqlValue;
    function ConvertDate(const Val: RawByteString): TSqlValue;
    function ConvertTimestamp(const Val: RawByteString): TSqlValue;
  end;

var
  Defaults: TDefaults;

const
  DEPRECATED_MSG = 'The default %s is deprecated as of Python 3.12; see ' +
    'the sqlite3 documentation for suggested replacement recipes';

function TDefaults.AdaptDate(const Val: TSqlValue): TSqlValue;
begin
  Warn(Format(DEPRECATED_MSG, ['date adapter']), EDeprecationWarning);
  Result := SqlStr(DateIsoFormat(Val.Date.Date));
end;

function TDefaults.AdaptDateTime(const Val: TSqlValue): TSqlValue;
var
  S: string;
begin
  Warn(Format(DEPRECATED_MSG, ['datetime adapter']), EDeprecationWarning);
  { val.isoformat(" ") }
  S := DateTimeIsoFormat(Val.Date);
  { a blank in place of the "T" }
  S[11] := ' ';
  Result := SqlStr(S);
end;

{ int() of the bytes of a part }
function IntOf(const S: string): Integer;
var
  T: string;
begin
  T := Trim(S);
  { "$" would begin a number in Pascal }
  if not TryStrToInt(T, Result) or (T = '') or (T[1] = '$') then
    raise EPyValueError.CreateFmt(
      'invalid literal for int() with base 10: %s', [ReprBytes(S)]);
end;

function SplitBy(const S: string; Sep: Char): TStringArray;
var
  I, Start: Integer;
begin
  Result := nil;
  Start := 1;
  for I := 1 to Length(S) + 1 do
    { the end of the text counts as a mark as well }
    if (I > Length(S)) or (S[I] = Sep) then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := System.Copy(S, Start, I - Start);
      Start := I + 1;
    end;
end;

function TDefaults.ConvertDate(const Val: RawByteString): TSqlValue;
var
  Parts: TStringArray;
begin
  Warn(Format(DEPRECATED_MSG, ['date converter']), EDeprecationWarning);
  Parts := SplitBy(Val, '-');
  if Length(Parts) <> 3 then
    raise EPyTypeError.CreateFmt('function takes at most 3 arguments ' +
      '(%d given)', [Length(Parts)]);
  Result := SqlDate(DateCreate(IntOf(Parts[0]), IntOf(Parts[1]),
    IntOf(Parts[2])));
end;

function TDefaults.ConvertTimestamp(const Val: RawByteString): TSqlValue;
var
  DatePart, TimePart, Frac: string;
  Parts, D, T, TimeFull: TStringArray;
  Microseconds: Integer;
begin
  Warn(Format(DEPRECATED_MSG, ['timestamp converter']),
    EDeprecationWarning);
  Parts := SplitBy(Val, ' ');
  { the time may not be missing }
  if Length(Parts) <> 2 then
    raise EPyValueError.CreateFmt('not enough values to unpack ' +
      '(expected 2, got %d)', [Length(Parts)]);
  DatePart := Parts[0];
  TimePart := Parts[1];
  D := SplitBy(DatePart, '-');
  TimeFull := SplitBy(TimePart, '.');
  T := SplitBy(TimeFull[0], ':');
  if (Length(D) <> 3) or (Length(T) <> 3) then
    raise EPyValueError.Create('not enough values to unpack (expected 3)');
  if Length(TimeFull) = 2 then
  begin
    { fill up with zeros or cut off after six digits }
    // int('{:0<6.6}'.format(timepart_full[1].decode()))
    Frac := System.Copy(TimeFull[1], 1, 6);
    while Length(Frac) < 6 do
      Frac := Frac + '0';
    Microseconds := IntOf(Frac);
  end
  else
    Microseconds := 0;
  Result := SqlDateTime(DateTimeCreate(IntOf(D[0]), IntOf(D[1]),
    IntOf(D[2]), IntOf(T[0]), IntOf(T[1]), IntOf(T[2]), Microseconds));
end;

{ time.localtime }
procedure LocalTicks(Ticks: Double; out Y, Mo, D, H, Mi, S: Word);
var
  DT: TDateTimeRec;
begin
  { the local offset of now, as SysUtils knows it }
  { the offset is in minutes }
  DT := DateTimeUtcFromTimestamp(Ticks - GetLocalTimeOffset * 60.0);
  Y := DT.Date.Year;
  Mo := DT.Date.Month;
  D := DT.Date.Day;
  H := DT.Time.Hour;
  Mi := DT.Time.Minute;
  S := DT.Time.Second;
end;

function DateFromTicks(Ticks: Double): TSqlValue;
var
  Y, Mo, D, H, Mi, S: Word;
begin
  LocalTicks(Ticks, Y, Mo, D, H, Mi, S);
  Result := SqlDate(DateCreate(Y, Mo, D));
end;

function TimeFromTicks(Ticks: Double): TTimeRec;
var
  Y, Mo, D, H, Mi, S: Word;
begin
  LocalTicks(Ticks, Y, Mo, D, H, Mi, S);
  Result := TimeCreate(H, Mi, S);
end;

function TimestampFromTicks(Ticks: Double): TSqlValue;
var
  Y, Mo, D, H, Mi, S: Word;
begin
  LocalTicks(Ticks, Y, Mo, D, H, Mi, S);
  Result := SqlDateTime(DateTimeCreate(Y, Mo, D, H, Mi, S));
end;

function Binary(const Data: RawByteString): TSqlValue;
begin
  Result := SqlBytes(Data);
end;

initialization
  SqliteUnraisableHook := @DefaultUnraisable;
  Defaults := TDefaults.Create;
  { register_adapters_and_converters() }
  RegisterAdapter(SqlTypeOfKind(sqDate), @Defaults.AdaptDate);
  RegisterAdapter(SqlTypeOfKind(sqDateTime), @Defaults.AdaptDateTime);
  RegisterConverter('date', @Defaults.ConvertDate);
  RegisterConverter('timestamp', @Defaults.ConvertTimestamp);
  { the adapters above are not for basic types }
  BaseTypeAdapted := False;

finalization
  Defaults.Free;
  PendingError.Free;
end.
