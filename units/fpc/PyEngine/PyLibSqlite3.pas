unit PyLibSqlite3;

{ PyLibSqlite3 - the unit Sqlite3 as the module sqlite3 of an embedded
  Python.

  Own infrastructure of this library (MIT), no port of a Python module.

    Py := TMicroPyEngine.Create;
    PyLibSqlite3.Install(Py);
    Py.Exec('import sqlite3; con = sqlite3.connect(":memory:")');

  It works with every TPyEngine. The SQLite library is loaded by Install
  (libsqlite3.so.0, libsqlite3.dylib or sqlite3.dll). What Python code gets
  is the module sqlite3 of CPython 3.12, with these differences:
  - connect() takes no factory, and Connection and Cursor cannot be the
    base classes of other classes. row_factory and text_factory are there.
  - The converters "date" and "timestamp" of CPython, which are deprecated,
    give a str, for there is no datetime here; a converter of the program
    can take their place.
  - Converters belong to the program and not to one engine: after the engine
    that registered one is freed, reading such a column is an error until
    it is registered again.
  - iterdump() gives a list.
  - A function that Python code gives to a connection is kept until the
    connection is freed. }

{$mode objfpc}{$H+}
{$MINFPCONSTPREC 64}

interface

uses
  SysUtils, PyEngine;

{ makes the module sqlite3 }
procedure Install(Py: TPyEngine);

implementation

uses
  Contnrs, PyErrors, DateTimeX, Sqlite3;

{$I pylibsqlite3_names.inc}

type
  { what belongs to the module of one engine }
  TModuleObject = class(TPyObject)
  private
    { there is an adapter for int, str or another type that needs none }
    FBaseAdapted: Boolean;
    { the function adapt of the module }
    FAdapt: TPyValue;
  public
    function Connect(A: TPyArgs): TPyValue;
    function RegisterAdapter(A: TPyArgs): TPyValue;
  end;

  { a function of Python as the method that the unit Sqlite3 wants }
  TCallable = class
  private
    FCall: TPyValue;
  public
    constructor Create(const ACall: TPyValue);
    function Func(const Args: TSqlValue): TSqlValue;
    function Collate(const A, B: string): TSqlValue;
    function Authorize(Action: Integer; const Arg1, Arg2, DbName,
      Source: TSqlValue): TSqlValue;
    function Progress: TSqlValue;
    procedure Trace(const Statement: string);
    procedure Backup(Status, Remaining, PageCount: Integer);
    function Convert(const Data: RawByteString): TSqlValue;
    function NewAggregate: TSqlAggregate;
  end;

  { an object of an aggregate class of Python }
  TAggregate = class(TSqlAggregate)
  private
    FObject: TPyValue;
    function CallIt(const Name: string; const Args: TSqlValue): TSqlValue;
  public
    procedure Step(const Args: TSqlValue); override;
    function Finalize: TSqlValue; override;
    function Value: TSqlValue; override;
    procedure Inverse(const Args: TSqlValue); override;
  end;

  { a value for a statement that the unit Sqlite3 cannot take as it is }
  TParameter = class(TSqlConformable)
  private
    FState: TModuleObject;
    FValue: TPyValue;
  public
    function Conform(out Adapted: TSqlValue): Boolean; override;
    function TypeName: string; override;
  end;

  { a value that a converter made, on its way to Python }
  TResult = class
    Value: TPyValue;
  end;

  TConnectionObject = class(TPyObject)
  private
    FState: TModuleObject;
    FStateValue: TPyValue;
    FConnection: TSqliteConnection;
    FCallables: TObjectList;
    FRowFactory, FTextFactory: TPyValue;
    function Keep(const F: TPyValue): TCallable;
    function NewCursor: TPyValue;
    procedure SetTextFactory(const V: TPyValue);
    function AddFunction(A: TPyArgs): TPyValue;
    function BackupTo(A: TPyArgs): TPyValue;
  public
    destructor Destroy; override;
    class function PyName: string; override;
    class procedure PyDefine(C: TPyClass); override;
    function Method(A: TPyArgs): TPyValue; override;
    function GetAttr(const Name: string; out V: TPyValue): Boolean; override;
    function SetAttr(const Name: string; const V: TPyValue): Boolean;
      override;
  end;

  TCursorObject = class(TPyObject)
  private
    FConnection: TConnectionObject;
    { the unit Sqlite3 wants its cursors freed before their connection }
    FConnectionValue: TPyValue;
    FCursor: TSqliteCursor;
    FRowFactory: TPyValue;
    function Run(A: TPyArgs; const What: string): TPyValue;
  public
    destructor Destroy; override;
    class function PyName: string; override;
    class procedure PyDefine(C: TPyClass); override;
    class function PyNew(A: TPyArgs): TPyObject; override;
    function Method(A: TPyArgs): TPyValue; override;
    function GetAttr(const Name: string; out V: TPyValue): Boolean; override;
    function SetAttr(const Name: string; const V: TPyValue): Boolean;
      override;
    function Next(out R: TPyValue): Boolean; override;
  end;

  TRowObject = class(TPyObject)
  private
    FData: TPyValue;
    FNames: TStringArray;
  public
    class function PyName: string; override;
    class procedure PyDefine(C: TPyClass); override;
    class function PyNew(A: TPyArgs): TPyObject; override;
    function Method(A: TPyArgs): TPyValue; override;
    function Unary(Op: TPyOp; out R: TPyValue): Boolean; override;
    function Binary(Op: TPyOp; const Other: TPyValue; Reversed: Boolean;
      out R: TPyValue): Boolean; override;
    function GetItem(const Key: TPyValue; out R: TPyValue): Boolean;
      override;
    function Iter: TPyValue; override;
    function Repr: string; override;
  end;

  TBlobObject = class(TPyObject)
  private
    FConnectionValue: TPyValue;
    FBlob: TSqliteBlob;
  public
    destructor Destroy; override;
    class function PyName: string; override;
    class procedure PyDefine(C: TPyClass); override;
    function Method(A: TPyArgs): TPyValue; override;
    function Unary(Op: TPyOp; out R: TPyValue): Boolean; override;
    function GetItem(const Key: TPyValue; out R: TPyValue): Boolean;
      override;
    function SetItem(const Key, V: TPyValue): Boolean; override;
  end;

const
  { the exceptions, and how a type finds its adapter }
  cSource =
    'class Warning(Exception): pass'#10 +
    'class Error(Exception): pass'#10 +
    'class InterfaceError(Error): pass'#10 +
    'class DatabaseError(Error): pass'#10 +
    'class DataError(DatabaseError): pass'#10 +
    'class OperationalError(DatabaseError): pass'#10 +
    'class IntegrityError(DatabaseError): pass'#10 +
    'class InternalError(DatabaseError): pass'#10 +
    'class ProgrammingError(DatabaseError): pass'#10 +
    'class NotSupportedError(DatabaseError): pass'#10 +
    'class PrepareProtocol: pass'#10 +
    'adapters = {}'#10 +
    '_none = object()'#10 +
    'def adapt(obj, proto=PrepareProtocol, alt=_none):'#10 +
    '    f = adapters.get((type(obj), proto))'#10 +
    '    if f: return f(obj)'#10 +
    '    f = getattr(obj, "__conform__", None)'#10 +
    '    if f:'#10 +
    '        r = f(proto)'#10 +
    '        if r is not None: return r'#10 +
    '    if alt is _none: raise ProgrammingError("can''t adapt")'#10 +
    '    return alt'#10 +
    'def _add(t, f): adapters[(t, PrepareProtocol)] = f'#10;

var
  { the callables of RegisterConverter, which has none for its end }
  Converters: TObjectList = nil;

{ ---- values ---- }

function ToPython(const V: TSqlValue): TPyValue;
var
  I: Integer;
begin
  case V.Kind of
    sqBool:
      Result := PyEngine.PyBool(V.I <> 0);
    sqInt:
      Result := V.I;
    sqBigInt:
      Result := PyEngine.PyIntText(V.S);
    sqFloat:
      Result := V.F;
    sqStr:
      Result := PyEngine.PyStr(V.S);
    sqBytes:
      Result := PyEngine.PyBytes(V.S);
    sqByteArray:
      Result := PyEngine.PyByteArray(V.S);
    sqTuple, sqList:
      begin
        if V.Kind = sqTuple then
          Result := PyEngine.PyTuple([])
        else
          Result := PyEngine.PyList([]);
        SetLength(Result.Items, Length(V.Items));
        for I := 0 to High(V.Items) do
          Result.Items[I] := ToPython(V.Items[I]);
      end;
    sqDate:
      Result := DateTimeX.DateIsoFormat(V.Date.Date);
    sqDateTime:
      Result := StringReplace(DateTimeX.DateTimeIsoFormat(V.Date), 'T', ' ',
        []);
    sqObject:
      if V.Obj is TResult then
      begin
        Result := TResult(V.Obj).Value;
        V.Obj.Free;
      end
      else
        Result := PyEngine.PyNone;
  else
    Result := PyEngine.PyNone;
  end;
end;

{ False for a value that SQLite cannot take }
function ToSql(const V: TPyValue; out R: TSqlValue): Boolean;
begin
  Result := True;
  case V.Kind of
    pvMissing, pvNone:
      R := Sqlite3.SqlNone;
    pvBool:
      R := Sqlite3.SqlBool(V.I <> 0);
    pvInt:
      R := Sqlite3.SqlInt(V.I);
    pvBigInt:
      R := Sqlite3.SqlIntText(V.S);
    pvFloat:
      R := Sqlite3.SqlFloat(V.F);
    pvStr:
      R := Sqlite3.SqlStr(V.S);
    pvBytes:
      R := Sqlite3.SqlBytes(V.S);
    pvByteArray:
      R := Sqlite3.SqlByteArray(V.S);
  else
    R := Sqlite3.SqlNone;
    Result := False;
  end;
end;

{ the result of a callback: a value of another type is one that the unit
  Sqlite3 refuses as well }
function ResultToSql(const V: TPyValue): TSqlValue;
begin
  if not ToSql(V, Result) then
    Result := Sqlite3.SqlTuple([]);
end;

{ ---- TCallable ---- }

constructor TCallable.Create(const ACall: TPyValue);
begin
  inherited Create;
  FCall := ACall;
end;

function TCallable.Func(const Args: TSqlValue): TSqlValue;
begin
  Result := ResultToSql(FCall.Call(ToPython(Args).Items));
end;

function TCallable.Collate(const A, B: string): TSqlValue;
begin
  Result := ResultToSql(FCall.Call([A, B]));
end;

function TCallable.Authorize(Action: Integer; const Arg1, Arg2, DbName,
  Source: TSqlValue): TSqlValue;
begin
  Result := ResultToSql(FCall.Call([Action, ToPython(Arg1), ToPython(Arg2),
    ToPython(DbName), ToPython(Source)]));
end;

function TCallable.Progress: TSqlValue;
begin
  Result := Sqlite3.SqlBool(FCall.Call([]).AsBool);
end;

procedure TCallable.Trace(const Statement: string);
begin
  FCall.Call([Statement]);
end;

procedure TCallable.Backup(Status, Remaining, PageCount: Integer);
begin
  FCall.Call([Status, Remaining, PageCount]);
end;

{ A converter and a text_factory may make any value of Python, so it goes
  as an object; ToPython takes it out and frees that. }
function TCallable.Convert(const Data: RawByteString): TSqlValue;
var
  R: TResult;
begin
  R := TResult.Create;
  try
    R.Value := FCall.Call([PyEngine.PyBytes(Data)]);
  except
    R.Free;
    raise;
  end;
  Result := Sqlite3.SqlObject(R);
end;

function TCallable.NewAggregate: TSqlAggregate;
var
  R: TAggregate;
begin
  R := TAggregate.Create;
  try
    R.FObject := FCall.Call([]);
  except
    R.Free;
    raise;
  end;
  Result := R;
end;

{ ---- TAggregate ---- }

function TAggregate.CallIt(const Name: string;
  const Args: TSqlValue): TSqlValue;
var
  Method: TPyValue;
begin
  try
    Method := FObject.Attr(Name);
  except
    { the unit has a text of its own for a method that is not there }
    on E: EPythonError do
      if E.TypeName = 'AttributeError' then
        raise EPyAttributeError.Create(E.Message)
      else
        raise;
  end;
  Result := ResultToSql(Method.Call(ToPython(Args).Items));
end;

procedure TAggregate.Step(const Args: TSqlValue);
begin
  CallIt('step', Args);
end;

function TAggregate.Finalize: TSqlValue;
begin
  Result := CallIt('finalize', Sqlite3.SqlTuple([]));
end;

function TAggregate.Value: TSqlValue;
begin
  Result := CallIt('value', Sqlite3.SqlTuple([]));
end;

procedure TAggregate.Inverse(const Args: TSqlValue);
begin
  CallIt('inverse', Args);
end;

{ ---- TParameter ---- }

function TParameter.Conform(out Adapted: TSqlValue): Boolean;
begin
  { the value itself when nothing changes it }
  FValue := FState.FAdapt.CallKw([FValue], ['alt'], [FValue]);
  { what Binary makes }
  if (FValue.Kind = pvRef) and (FValue.TypeName = 'memoryview') then
    FValue := (FValue.Ref as IPyRef).Engine.Builtin('bytes').Call([FValue]);
  Result := ToSql(FValue, Adapted);
end;

function TParameter.TypeName: string;
begin
  Result := FValue.TypeName;
end;

{ ---- TConnectionObject ---- }

destructor TConnectionObject.Destroy;
begin
  { closes it, which may still call functions }
  FConnection.Free;
  FCallables.Free;
  inherited Destroy;
end;

class function TConnectionObject.PyName: string;
begin
  Result := 'Connection';
end;

class procedure TConnectionObject.PyDefine(C: TPyClass);
begin
  C.Methods(['cursor', 'execute', 'executemany', 'executescript', 'commit',
    'rollback', 'close', 'create_function', 'create_aggregate',
    'create_window_function', 'create_collation', 'set_authorizer',
    'set_progress_handler', 'set_trace_callback', 'enable_load_extension',
    'load_extension', 'interrupt', 'iterdump', 'backup', 'serialize',
    'deserialize', 'blobopen', 'getlimit', 'setlimit', 'getconfig',
    'setconfig', '__enter__', '__exit__']);
end;

function TConnectionObject.Keep(const F: TPyValue): TCallable;
begin
  if FCallables = nil then
    FCallables := TObjectList.Create(True);
  Result := TCallable.Create(F);
  FCallables.Add(Result);
end;

function TConnectionObject.NewCursor: TPyValue;
var
  O: TCursorObject;
begin
  O := TCursorObject.Create;
  Result := PyEngine.PyObj(O);
  O.FConnection := Self;
  O.FConnectionValue := PyEngine.PyObj(Self);
  O.FRowFactory := FRowFactory;
  O.FCursor := FConnection.Cursor;
end;

procedure TConnectionObject.SetTextFactory(const V: TPyValue);
begin
  FTextFactory := V;
  case V.Repr of
    '<class ''str''>':
      FConnection.TextFactoryKind := tfStr;
    '<class ''bytes''>':
      FConnection.TextFactoryKind := tfBytes;
    '<class ''bytearray''>':
      FConnection.TextFactoryKind := tfByteArray;
  else
    FConnection.TextFactoryKind := tfCallable;
    FConnection.TextFactory := @Keep(V).Convert;
  end;
end;

{ create_function and the methods like it, whose last argument is the
  callable, or None to take the function away }
function TConnectionObject.AddFunction(A: TPyArgs): TPyValue;
begin
  Result := PyEngine.PyNone;
  case A.Name of
    'create_function':
      begin
        A.Bind(['name', 'narg', 'func', '*', 'deterministic'], 3);
        if A.Has(2) then
          FConnection.CreateFunction(A.Str(0), A.Int(1), @Keep(A[2]).Func,
            A.Bool(3))
        else
          FConnection.CreateFunction(A.Str(0), A.Int(1), nil, A.Bool(3));
      end;
    'create_aggregate':
      begin
        A.Bind(['name', 'n_arg', 'aggregate_class'], 3);
        FConnection.CreateAggregate(A.Str(0), A.Int(1),
          @Keep(A[2]).NewAggregate);
      end;
    'create_window_function':
      begin
        A.Bind(['name', 'num_params', 'aggregate_class'], 3);
        if A.Has(2) then
          FConnection.CreateWindowFunction(A.Str(0), A.Int(1),
            @Keep(A[2]).NewAggregate)
        else
          FConnection.CreateWindowFunction(A.Str(0), A.Int(1),
            TSqlAggregateClass(nil));
      end;
    'create_collation':
      begin
        A.Bind(['name', 'callback'], 2);
        if not A.Has(1) then
          FConnection.CreateCollation(A.Str(0), nil)
        else if not A[1].Callable then
          raise EPyTypeError.Create('parameter must be callable')
        else
          FConnection.CreateCollation(A.Str(0), @Keep(A[1]).Collate);
      end;
    'set_authorizer':
      begin
        A.Bind(['authorizer_callback'], 1);
        if A.Has(0) then
          FConnection.SetAuthorizer(@Keep(A[0]).Authorize)
        else
          FConnection.SetAuthorizer(nil);
      end;
    'set_progress_handler':
      begin
        A.Bind(['progress_handler', 'n'], 2);
        if A.Has(0) then
          FConnection.SetProgressHandler(@Keep(A[0]).Progress, A.Int(1))
        else
          FConnection.SetProgressHandler(nil, A.Int(1));
      end;
  else
    A.Bind(['trace_callback'], 1);
    if A.Has(0) then
      FConnection.SetTraceCallback(@Keep(A[0]).Trace)
    else
      FConnection.SetTraceCallback(nil);
  end;
end;

function TConnectionObject.BackupTo(A: TPyArgs): TPyValue;
var
  Target: TConnectionObject;
  Progress: TCallable;
begin
  A.Bind(['target', '*', 'pages', 'progress', 'name', 'sleep'], 1);
  Target := TConnectionObject(A.Obj(0, TConnectionObject));
  Progress := nil;
  try
    if A.Has(2) then
    begin
      if not A[2].Callable then
        raise EPyTypeError.Create('progress argument must be a callable');
      Progress := TCallable.Create(A[2]);
      FConnection.Backup(Target.FConnection, A.Int(1, -1), @Progress.Backup,
        A.Str(3, 'main'), A.Float(4, 0.25));
    end
    else
      FConnection.Backup(Target.FConnection, A.Int(1, -1), nil,
        A.Str(3, 'main'), A.Float(4, 0.25));
  finally
    Progress.Free;
  end;
  Result := PyEngine.PyNone;
end;

function TConnectionObject.Method(A: TPyArgs): TPyValue;
var
  Blob: TBlobObject;
  Lines: TStringArray;
begin
  Result := PyEngine.PyNone;
  case A.Name of
    'execute', 'executemany', 'executescript':
      begin
        Result := NewCursor;
        TCursorObject(Result.Obj).Run(A, A.Name);
      end;
    'cursor':
      begin
        A.CheckCount(0, 0);
        Result := NewCursor;
      end;
    'commit':
      FConnection.Commit;
    'rollback':
      FConnection.Rollback;
    'close':
      FConnection.Close;
    'create_function', 'create_aggregate', 'create_window_function',
    'create_collation', 'set_authorizer', 'set_progress_handler',
    'set_trace_callback':
      Result := AddFunction(A);
    'enable_load_extension':
      begin
        A.CheckCount(1, 1);
        FConnection.EnableLoadExtension(A[0].AsBool);
      end;
    'load_extension':
      begin
        A.Bind(['name', '*', 'entrypoint'], 1);
        FConnection.LoadExtension(A.Str(0), A.Str(1), A.Has(1));
      end;
    'interrupt':
      FConnection.Interrupt;
    'iterdump':
      begin
        Lines := FConnection.IterDump;
        Result := PyEngine.PyStrList(Lines);
      end;
    'backup':
      Result := BackupTo(A);
    'serialize':
      begin
        A.Bind(['*', 'name'], 0);
        Result := PyEngine.PyBytes(FConnection.Serialize(A.Str(0, 'main')));
      end;
    'deserialize':
      begin
        A.Bind(['data', '*', 'name'], 1);
        FConnection.Deserialize(A[0].AsBytes, A.Str(1, 'main'));
      end;
    'blobopen':
      begin
        A.Bind(['table', 'column', 'row', '*', 'readonly', 'name'], 3);
        Blob := TBlobObject.Create;
        Result := PyEngine.PyObj(Blob);
        Blob.FConnectionValue := PyEngine.PyObj(Self);
        Blob.FBlob := FConnection.BlobOpen(A.Str(0), A.Str(1), A.Int(2),
          A.Bool(3), A.Str(4, 'main'));
      end;
    'getlimit':
      begin
        A.CheckCount(1, 1);
        Result := FConnection.GetLimit(A.Int(0));
      end;
    'setlimit':
      begin
        A.CheckCount(2, 2);
        Result := FConnection.SetLimit(A.Int(0), A.Int(1));
      end;
    'getconfig':
      begin
        A.CheckCount(1, 1);
        Result := FConnection.GetConfig(A.Int(0));
      end;
    'setconfig':
      begin
        A.CheckCount(1, 2);
        FConnection.SetConfig(A.Int(0), A.Bool(1, True));
      end;
    '__enter__':
      begin
        FConnection.Enter;
        Result := PyEngine.PyObj(Self);
      end;
    '__exit__':
      Result := FConnection.ExitContext(A.Has(0));
  end;
end;

function TConnectionObject.GetAttr(const Name: string;
  out V: TPyValue): Boolean;
begin
  Result := True;
  V := PyEngine.PyNone;
  case Name of
    'row_factory':
      if not FRowFactory.IsMissing then
        V := FRowFactory;
    'text_factory':
      V := FTextFactory;
    'isolation_level':
      if FConnection.HasIsolationLevel then
        V := FConnection.IsolationLevel;
    'in_transaction':
      V := FConnection.InTransaction;
    'total_changes':
      V := FConnection.TotalChanges;
    'autocommit':
      V := ToPython(FConnection.Autocommit);
  else
    Result := False;
  end;
end;

function TConnectionObject.SetAttr(const Name: string;
  const V: TPyValue): Boolean;
begin
  Result := True;
  case Name of
    'row_factory':
      FRowFactory := V;
    'text_factory':
      SetTextFactory(V);
    'isolation_level':
      FConnection.SetIsolationLevel(ResultToSql(V));
    'autocommit':
      FConnection.Autocommit := ResultToSql(V);
  else
    Result := False;
  end;
end;

{ ---- TCursorObject ---- }

destructor TCursorObject.Destroy;
begin
  FCursor.Free;
  inherited Destroy;
end;

class function TCursorObject.PyName: string;
begin
  Result := 'Cursor';
end;

class procedure TCursorObject.PyDefine(C: TPyClass);
begin
  C.CanCreate := True;
  C.CanIterate := True;
  C.Methods(['execute', 'executemany', 'executescript', 'fetchone',
    'fetchmany', 'fetchall', 'setinputsizes', 'setoutputsize', 'close']);
end;

class function TCursorObject.PyNew(A: TPyArgs): TPyObject;
var
  Con: TConnectionObject;
  O: TCursorObject;
begin
  A.CheckCount(1, 1);
  Con := TConnectionObject(A.Obj(0, TConnectionObject));
  O := TCursorObject.Create;
  Result := O;
  O.FConnection := Con;
  O.FConnectionValue := A[0];
  O.FRowFactory := PyEngine.PyNone;
  O.FCursor := TSqliteCursor.Create(Con.FConnection);
end;

{ the values of one statement; Made takes what has to be freed behind it }
function Parameters(State: TModuleObject; const V: TPyValue;
  Made: TObjectList): TSqlValue;
var
  Items: TPyValue;
  I: Integer;

  function One(const Item: TPyValue): TSqlValue;
  var
    P: TParameter;
  begin
    if not State.FBaseAdapted and ToSql(Item, Result) then
      Exit;
    P := TParameter.Create;
    Made.Add(P);
    P.FState := State;
    P.FValue := Item;
    Result := Sqlite3.SqlObject(P);
  end;

begin
  if V.Kind = pvDict then
  begin
    Result := Sqlite3.SqlDict([], []);
    for I := 0 to V.Count - 1 do
    begin
      { a key that is no str is one that no statement asks for }
      if V.Items[2 * I].Kind <> pvStr then
        Continue;
      Insert(string(V.Items[2 * I].S), Result.Keys, Length(Result.Keys));
      Sqlite3.SqlAppend(Result, One(V.Items[2 * I + 1]));
    end;
    Exit;
  end;
  Items := V;
  if V.Kind in [pvRef, pvObject] then
    try
      Items := V.ToList;
    except
      on E: EPythonError do
        if E.TypeName <> 'TypeError' then
          raise;
    end;
  if not (Items.Kind in [pvTuple, pvList]) then
    { a str is a sequence, the others are no parameters at all }
    if ToSql(V, Result) and (V.Kind <> pvNone) then
      Exit
    else
      raise EProgrammingError.Create('parameters are of unsupported type');
  Result := Sqlite3.SqlTuple([]);
  SetLength(Result.Items, Items.Count);
  for I := 0 to Items.Count - 1 do
    Result.Items[I] := One(Items.Items[I]);
end;

function TCursorObject.Run(A: TPyArgs; const What: string): TPyValue;
var
  Made: TObjectList;
  Many, Rows: TPyValue;
  Sets: TSqlValue;
  I: Integer;
begin
  Result := PyEngine.PyObj(Self);
  if What = 'executescript' then
  begin
    A.CheckCount(1, 1);
    FCursor.ExecuteScript(A.Str(0));
    Exit;
  end;
  if What = 'execute' then
    A.CheckCount(1, 2)
  else
    A.CheckCount(2, 2);
  A.Str(0);
  if A.Count = 1 then
  begin
    FCursor.Execute(A.Str(0));
    Exit;
  end;
  Made := TObjectList.Create(True);
  try
    if What = 'execute' then
    begin
      FCursor.Execute(A.Str(0), Parameters(FConnection.FState, A[1], Made));
      Exit;
    end;
    Many := A[1];
    if Many.Kind in [pvRef, pvObject] then
      Rows := Many.ToList
    else
      Rows := Many;
    if not (Rows.Kind in [pvTuple, pvList]) then
      raise EPyTypeError.CreateFmt('''%s'' object is not iterable',
        [Many.TypeName]);
    Sets := Sqlite3.SqlList([]);
    SetLength(Sets.Items, Rows.Count);
    for I := 0 to Rows.Count - 1 do
      Sets.Items[I] := Parameters(FConnection.FState, Rows.Items[I], Made);
    FCursor.ExecuteMany(A.Str(0), Sets);
  finally
    Made.Free;
  end;
end;

function TCursorObject.Next(out R: TPyValue): Boolean;
var
  Row: TSqlValue;
begin
  Result := FCursor.Next(Row);
  if not Result then
    Exit;
  R := ToPython(Row);
  if not (FRowFactory.Kind in [pvMissing, pvNone]) then
    R := FRowFactory.Call([PyEngine.PyObj(Self), R]);
end;

function TCursorObject.Method(A: TPyArgs): TPyValue;
var
  Max: Int64;
  Row: TPyValue;
  N: Integer;
begin
  Result := PyEngine.PyNone;
  case A.Name of
    'execute', 'executemany', 'executescript':
      Result := Run(A, A.Name);
    'fetchone':
      begin
        A.CheckCount(0, 0);
        if Next(Row) then
          Result := Row;
      end;
    'fetchmany', 'fetchall':
      begin
        Max := High(Int64);
        if A.Name = 'fetchmany' then
        begin
          A.Bind(['size'], 0);
          Max := A.Int(0, FCursor.ArraySize);
          { as in CPython, where 0 means all }
          if Max <= 0 then
            Max := High(Int64);
        end
        else
          A.CheckCount(0, 0);
        Result := PyEngine.PyList([]);
        N := 0;
        while (N < Max) and Next(Row) do
        begin
          if N = Length(Result.Items) then
            SetLength(Result.Items, 2 * N + 16);
          Result.Items[N] := Row;
          Inc(N);
        end;
        SetLength(Result.Items, N);
      end;
    'close':
      FCursor.Close;
  end;
end;

function TCursorObject.GetAttr(const Name: string; out V: TPyValue): Boolean;
var
  I: Integer;
  None: TPyValue;
begin
  Result := True;
  None := PyEngine.PyNone;
  V := None;
  case Name of
    'connection':
      V := FConnectionValue;
    'description':
      if FCursor.HasDescription then
      begin
        V := PyEngine.PyTuple([]);
        SetLength(V.Items, Length(FCursor.Description));
        for I := 0 to High(V.Items) do
          V.Items[I] := PyEngine.PyTuple([FCursor.Description[I], None, None,
            None, None, None, None]);
      end;
    'lastrowid':
      if FCursor.HasLastRowId then
        V := FCursor.LastRowId;
    'rowcount':
      V := FCursor.RowCount;
    'arraysize':
      V := FCursor.ArraySize;
    'row_factory':
      if not FRowFactory.IsMissing then
        V := FRowFactory;
  else
    Result := False;
  end;
end;

function TCursorObject.SetAttr(const Name: string;
  const V: TPyValue): Boolean;
begin
  Result := True;
  case Name of
    'arraysize':
      FCursor.ArraySize := V.AsInt;
    'row_factory':
      FRowFactory := V;
  else
    Result := False;
  end;
end;

{ ---- TRowObject ---- }

class function TRowObject.PyName: string;
begin
  Result := 'Row';
end;

class procedure TRowObject.PyDefine(C: TPyClass);
begin
  C.CanCreate := True;
  C.CanIterate := True;
  C.Methods(['keys']);
end;

class function TRowObject.PyNew(A: TPyArgs): TPyObject;
var
  O: TRowObject;
begin
  A.CheckCount(2, 2);
  if A[1].Kind <> pvTuple then
    raise EPyTypeError.CreateFmt('Row() argument 2 must be tuple, not %s',
      [A[1].TypeName]);
  O := TRowObject.Create;
  Result := O;
  O.FNames := TCursorObject(A.Obj(0, TCursorObject)).FCursor.Description;
  O.FData := A[1];
end;

function TRowObject.Method(A: TPyArgs): TPyValue;
begin
  A.CheckCount(0, 0);
  Result := PyEngine.PyStrList(FNames);
end;

function TRowObject.Unary(Op: TPyOp; out R: TPyValue): Boolean;
begin
  Result := Op = opLen;
  if Result then
    R := FData.Count;
end;

function TRowObject.Binary(Op: TPyOp; const Other: TPyValue;
  Reversed: Boolean; out R: TPyValue): Boolean;
var
  Row: TRowObject;
  Same: Boolean;
  I: Integer;
begin
  Result := (Op = opEq) and (Other.Kind = pvObject) and
    (Other.Obj is TRowObject);
  if not Result then
    Exit;
  Row := TRowObject(Other.Obj);
  Same := (Length(FNames) = Length(Row.FNames)) and
    PyEngine.PyEqual(FData, Row.FData);
  if Same then
    for I := 0 to High(FNames) do
      Same := Same and (FNames[I] = Row.FNames[I]);
  R := Same;
end;

{ letters without an accent count the same large and small }
function SameName(const A, B: string): Boolean;
begin
  Result := SysUtils.CompareText(A, B) = 0;
end;

function TRowObject.GetItem(const Key: TPyValue; out R: TPyValue): Boolean;
var
  Start, Stop, Step, I: Int64;
begin
  Result := True;
  if Key.Kind = pvStr then
  begin
    for I := 0 to High(FNames) do
      if SameName(FNames[I], Key.S) then
      begin
        R := FData.Items[I];
        Exit;
      end;
    raise EPyIndexError.Create('No item with that key');
  end;
  if Key.Kind in [pvInt, pvBool] then
  begin
    I := Key.I;
    if I < 0 then
      Inc(I, FData.Count);
    if (I < 0) or (I >= FData.Count) then
      raise EPyIndexError.Create('tuple index out of range');
    R := FData.Items[I];
    Exit;
  end;
  if not Key.IsSlice(FData.Count, Start, Stop, Step) then
    raise EPyIndexError.Create('Index must be int or string');
  R := PyEngine.PyTuple([]);
  while ((Step > 0) and (Start < Stop)) or
    ((Step < 0) and (Start > Stop)) do
  begin
    Insert(FData.Items[Start], R.Items, Length(R.Items));
    Inc(Start, Step);
  end;
end;

function TRowObject.Iter: TPyValue;
begin
  Result := FData;
end;

function TRowObject.Repr: string;
begin
  Result := '<sqlite3.Row object>';
end;

{ ---- TBlobObject ---- }

destructor TBlobObject.Destroy;
begin
  FBlob.Free;
  inherited Destroy;
end;

class function TBlobObject.PyName: string;
begin
  Result := 'Blob';
end;

class procedure TBlobObject.PyDefine(C: TPyClass);
begin
  C.Methods(['read', 'write', 'seek', 'tell', 'close', '__enter__',
    '__exit__']);
end;

function TBlobObject.Method(A: TPyArgs): TPyValue;
begin
  Result := PyEngine.PyNone;
  case A.Name of
    'read':
      begin
        A.CheckCount(0, 1);
        Result := PyEngine.PyBytes(FBlob.Read(A.Int(0, -1)));
      end;
    'write':
      begin
        A.CheckCount(1, 1);
        FBlob.Write(A[0].AsBytes);
      end;
    'seek':
      begin
        A.CheckCount(1, 2);
        FBlob.Seek(A.Int(0), A.Int(1, 0));
      end;
    'tell':
      Result := FBlob.Tell;
    'close':
      FBlob.Close;
    '__enter__':
      begin
        FBlob.Enter;
        Result := PyEngine.PyObj(Self);
      end;
    '__exit__':
      Result := FBlob.ExitContext;
  end;
end;

function TBlobObject.Unary(Op: TPyOp; out R: TPyValue): Boolean;
begin
  Result := Op = opLen;
  if Result then
    R := FBlob.Len;
end;

function TBlobObject.GetItem(const Key: TPyValue; out R: TPyValue): Boolean;
var
  Start, Stop, Step: Int64;
begin
  Result := True;
  if Key.Kind in [pvInt, pvBool] then
    R := FBlob.GetItem(Key.I)
  else if Key.IsSlice(FBlob.Len, Start, Stop, Step) then
    R := PyEngine.PyBytes(FBlob.GetSlice(True, Start, True, Stop, Step))
  else
    raise EPyTypeError.Create('Blob indices must be integers');
end;

function TBlobObject.SetItem(const Key, V: TPyValue): Boolean;
var
  Start, Stop, Step: Int64;
begin
  Result := True;
  if Key.Kind in [pvInt, pvBool] then
    FBlob.SetItem(Key.I, ResultToSql(V))
  else if Key.IsSlice(FBlob.Len, Start, Stop, Step) then
    FBlob.SetSlice(True, Start, True, Stop, Step, V.AsBytes)
  else
    raise EPyTypeError.Create('Blob indices must be integers');
end;

{ ---- the functions of the module ---- }

function TModuleObject.Connect(A: TPyArgs): TPyValue;
var
  O: TConnectionObject;
  Path: string;
  Isolation, Autocommit: TSqlValue;
begin
  A.Bind(['database', 'timeout', 'detect_types', 'isolation_level',
    'check_same_thread', 'factory', 'cached_statements', 'uri', '*',
    'autocommit'], 1);
  if A.Has(5) then
    raise ENotSupportedError.Create('connect() has no factory here');
  if A[0].Kind = pvBytes then
    Path := A[0].S
  else
    Path := A.Str(0);
  { None is a value of its own }
  Isolation := Sqlite3.SqlStr('');
  if not A[3].IsMissing then
    Isolation := ResultToSql(A[3]);
  Autocommit := Sqlite3.SqlInt(LEGACY_TRANSACTION_CONTROL);
  if not A[8].IsMissing then
    Autocommit := ResultToSql(A[8]);
  O := TConnectionObject.Create;
  Result := PyEngine.PyObj(O);
  O.FState := Self;
  O.FStateValue := PyEngine.PyObj(Self);
  O.FTextFactory := A.Engine.Builtin('str');
  O.FConnection := Sqlite3.SqliteConnect(Path, A.Float(1, 5.0), A.Int(2),
    Isolation, A.Bool(4, True), nil, A.Int(6, 128), A.Bool(7), Autocommit);
end;

function TModuleObject.RegisterAdapter(A: TPyArgs): TPyValue;
begin
  A.CheckCount(2, 2);
  case A[0].Repr of
    '<class ''int''>', '<class ''float''>', '<class ''str''>',
    '<class ''bytes''>', '<class ''bytearray''>', '<class ''bool''>',
    '<class ''tuple''>', '<class ''list''>', '<class ''dict''>',
    '<class ''NoneType''>':
      FBaseAdapted := True;
  end;
  A.Engine.Module('sqlite3').Module.CallMethod('_add', [A[0], A[1]]);
  Result := PyEngine.PyNone;
end;

function DoRegisterConverter(A: TPyArgs): TPyValue;
var
  C: TCallable;
begin
  A.CheckCount(2, 2);
  C := TCallable.Create(A[1]);
  if Converters = nil then
    Converters := TObjectList.Create(True);
  Converters.Add(C);
  Sqlite3.RegisterConverter(A.Str(0), @C.Convert);
  Result := PyEngine.PyNone;
end;

function DoCompleteStatement(A: TPyArgs): TPyValue;
begin
  A.Bind(['statement'], 1);
  Result := Sqlite3.CompleteStatement(A.Str(0));
end;

function DoTracebacks(A: TPyArgs): TPyValue;
begin
  A.CheckCount(1, 1);
  Sqlite3.EnableCallbackTracebacks(A[0].AsBool);
  Result := PyEngine.PyNone;
end;

{ ---- errors ---- }

function ErrorHook(Engine: TPyEngine; E: Exception;
  out Exc: TPyValue): Boolean;
var
  Error: ESqliteError;
begin
  Result := (E is ESqliteError) or (E is ESqliteWarning);
  if not Result then
    Exit;
  Exc := Engine.Module('sqlite3').Module.Attr(EPyError(E).PyName).Call(
    [E.Message]);
  if not (E is ESqliteError) then
    Exit;
  Error := ESqliteError(E);
  if Error.HasErrorCode then
  begin
    Exc.SetAttr('sqlite_errorcode', Error.SqliteErrorCode);
    Exc.SetAttr('sqlite_errorname', Error.SqliteErrorName);
  end;
end;

procedure Install(Py: TPyEngine);
var
  M: TPyModule;
  State: TModuleObject;
  Info: TPyValue;
  I: Integer;
begin
  { first of all, for it fails without the library }
  Info := PyEngine.PyTuple([]);
  SetLength(Info.Items, Length(Sqlite3.SqliteVersionInfo));
  for I := 0 to High(Info.Items) do
    Info.Items[I] := Sqlite3.SqliteVersionInfo[I];
  M := Py.Module('sqlite3');
  M.Source(cSource);
  Py.AddErrorHook(@ErrorHook);
  State := TModuleObject.Create;
  M.Value('_state', PyEngine.PyObj(State));
  State.FAdapt := M.Module.Attr('adapt');
  M.AddClass(TConnectionObject);
  M.AddClass(TCursorObject);
  M.AddClass(TBlobObject);
  M.AddClass(TRowObject);
  M.Func('connect', @State.Connect);
  M.Func('register_adapter', @State.RegisterAdapter);
  M.Func('register_converter', @DoRegisterConverter);
  M.Func('complete_statement', @DoCompleteStatement);
  M.Func('enable_callback_tracebacks', @DoTracebacks);
  M.Value('Binary', Py.Builtin('memoryview'));
  M.Value('sqlite_version', Sqlite3.SqliteVersion);
  M.Value('sqlite_version_info', Info);
  M.Value('version', SqliteModuleVersion);
  M.Value('threadsafety', Sqlite3.ThreadSafety);
  M.Value('apilevel', apilevel);
  M.Value('paramstyle', paramstyle);
  M.Value('PARSE_DECLTYPES', PARSE_DECLTYPES);
  M.Value('PARSE_COLNAMES', PARSE_COLNAMES);
  M.Value('LEGACY_TRANSACTION_CONTROL', LEGACY_TRANSACTION_CONTROL);
  for I := 0 to High(cSqliteNames) do
    M.Value(cSqliteNames[I].Name, cSqliteNames[I].Value);
end;

finalization
  Converters.Free;
end.
