unit LoggingConfig;

{ LoggingConfig - Free Pascal translation of CPython 3.12
  Lib/logging/config.py (PSF-2.0; see NOTICE.md and LICENSE-PSF.txt).

  Translated: fileConfig with _resolve, _create_formatters,
  _install_handlers, _handle_existing_loggers, _install_loggers and
  _clearExistingHandlers; valid_ident; BaseConfigurator (resolve,
  ext_convert, cfg_convert, convert, configure_custom, as_tuple) with
  the converting containers; DictConfigurator (configure, incremental
  and full, configure_formatter, configure_filter, add_filters,
  _configure_queue_handler, configure_handler with deferred MemoryHandler
  targets and QueueHandler handlers, add_handlers, common_logger_config,
  configure_logger, configure_root) and dictConfig.

  Adaptations (see NOTICE.md):
  - Configuration values are TLogCfgValue nodes (None, bool, int,
    float, str, list, tuple, dict with string keys, or an object:
    formatter, filter, handler, queue, listener, stream, module or
    callable). LogCfgFromJson turns a TJsonValue into nodes. Values are
    converted on access as the Converting* containers do (ext://,
    cfg://), and configured objects replace their dicts in place.
  - Python's import system is a registry: LogConfigRegisterModule names
    modules (package or not) and LogConfigRegister names attributes
    (callables, streams, constants). resolve and _resolve walk it and
    report ModuleNotFoundError with CPython's messages. The registry
    holds logging, logging.handlers, logging.config, sys (stdout,
    stderr), queue (Queue, SimpleQueue) and the classes of Logging and
    LoggingHandlers; the unit LoggingNetConfig adds those of LoggingNet,
    and programs register their own factories.
  - Callables are TLogCfgCallable: a parameter list, bound the way
    CPython binds arguments (with its TypeError messages for unexpected,
    repeated and missing arguments), and a factory function.
  - fileConfig's eval() of class, args, kwargs and defaults is an
    evaluator of Python literals (str, int, float, True/False/None,
    tuple, list, dict, unary minus) and dotted names looked up in the
    logging module's namespace (the registry's logging.* names, handlers
    and sys); anything else is a SyntaxError.
  - sys.stdout is LogConfigStdout (nil = the process stdout) and
    sys.stderr Logging's LogStderr; their stream names are
    LogConfigStdoutName/LogConfigStderrName ('<stdout>', '<stderr>').
  - "raise X from e" keeps e in ELoggingError.Cause.
  - '.' properties set name, level, terminator (handlers),
    default_time_format, default_msec_format, datefmt (formatters) and
    name (filters); other attribute names are accepted and ignored.
  - Objects a configuration makes are handed to Logging (LogOwn), which
    frees them at finalization.
  - logging keeps handlers in weak references, so CPython drops a
    configured handler that no logger holds whenever the collector frees
    it; here such a handler stays registered (getHandlerByName finds it)
    until the next configuration clears the registry.
  - listen() and stopListening() are in the unit LoggingListen, so that a
    program that only reads configurations does not get the network units.
  - Only one thread at a time makes a configuration. A program that builds
    TLogCfgValue nodes itself while another thread can make one does so
    between LogConfigAcquire and LogConfigRelease.

  Verification: 908 CPython 3.12.13 sessions
  (src/logging_config_goldens.py) of dictConfig and fileConfig over
  random and hand-written configurations with their errors, compared
  by logger-tree dumps, stream output, files and the exception chains. }

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes, PyTypes, Json, Logging, LoggingHandlers;

const
  DEFAULT_LOGGING_CONFIG_PORT = 9030;

type
  TLogCfgKind = (lcNone, lcBool, lcInt, lcFloat, lcStr, lcList, lcTuple,
    lcDict, lcObject);

  TLogCfgValue = class;
  TLogCfgValueArray = array of TLogCfgValue;

  TLogCfgValue = class
  public
    Kind: TLogCfgKind;
    B: Boolean;
    I: Int64;
    F: Double;
    S: string;
    Items: TLogCfgValueArray;      { list, tuple }
    Keys: TStringArray;            { dict }
    Vals: TLogCfgValueArray;       { dict }
    Obj: TObject;                  { object }
    function IndexOfKey(const K: string): Integer;
    function HasKey(const K: string): Boolean;
    procedure SetKey(const K: string; V: TLogCfgValue);
    procedure DelKey(const K: string);
    function TypeName: string;
    function Truthy: Boolean;
    function Repr: string;
  end;

  { a Python callable: a class (IsClass) or a function }
  TLogCfgFactory = function(const Args: TLogCfgValueArray;
    const Extra: TLogCfgValueArray): TLogCfgValue;

  TLogCfgCallable = class
  public
    Name: string;           { __name__ }
    QualName: string;       { as TypeError messages name it }
    Params: TStringArray;   { positional-or-keyword }
    Required: Integer;      { the first Required have no default }
    KwOnly: TStringArray;   { keyword-only, all with defaults }
    VarArgs: Boolean;       { *args, passed as Extra }
    IsClass: Boolean;
    PasClass: TClass;       { what instances are, for issubclass }
    Factory: TLogCfgFactory;
    { Args[i] is the value of Params[i] then KwOnly[j], nil if not
      given }
    function Call(const Pos: TLogCfgValueArray; const KwNames: TStringArray;
      const KwVals: TLogCfgValueArray): TLogCfgValue;
    function IsSubclassOf(C: TClass): Boolean;
  end;

  TLogCfgModule = class
  public
    Name: string;
    IsPackage: Boolean;
  end;

  TLogCfgStreamKind = (lskStdout, lskStderr);
  TLogCfgStream = class
  public
    StreamKind: TLogCfgStreamKind;
  end;

var
  LogConfigStdout: TStream = nil;
  LogConfigStdoutName: string = '<stdout>';
  LogConfigStderrName: string = '<stderr>';

{ ---- values ---- }
function LogCfgNone: TLogCfgValue;
function LogCfgBool(B: Boolean): TLogCfgValue;
function LogCfgInt(I: Int64): TLogCfgValue;
function LogCfgFloat(F: Double): TLogCfgValue;
function LogCfgStr(const S: string): TLogCfgValue;
function LogCfgList(const Items: array of TLogCfgValue): TLogCfgValue;
function LogCfgTuple(const Items: array of TLogCfgValue): TLogCfgValue;
function LogCfgDict: TLogCfgValue;
function LogCfgObject(O: TObject): TLogCfgValue;
function LogCfgFromJson(const J: TJsonValue): TLogCfgValue;
function LogCfgToJson(V: TLogCfgValue): TJsonValue;
function LogCfgAsLevel(V: TLogCfgValue): Integer;

{ ---- the registry (Python's modules and their attributes) ---- }
procedure LogConfigRegisterModule(const Name: string; IsPackage: Boolean);
{ V is kept for the life of the program }
procedure LogConfigRegister(const DottedName: string; V: TLogCfgValue);
function LogConfigCallable(const AName, AQualName: string;
  const AParams: array of string; ARequired: Integer;
  const AKwOnly: array of string; AVarArgs, AIsClass: Boolean;
  APasClass: TClass; AFactory: TLogCfgFactory): TLogCfgValue;

{ ---- config.py ---- }
function LogConfigValidIdent(const S: string): Boolean;
procedure LogDictConfig(Config: TLogCfgValue); overload;
procedure LogDictConfig(const Config: TJsonValue); overload;
procedure LogFileConfig(const FName: string; const DefaultNames,
  DefaultValues: TStringArray; DisableExistingLoggers: Boolean = True;
  const Encoding: string = ''); overload;
procedure LogFileConfig(const FName: string;
  DisableExistingLoggers: Boolean = True); overload;
{ fileConfig of an open file: Text is what is in it }
procedure LogFileConfigText(const Text: string; const DefaultNames,
  DefaultValues: TStringArray; DisableExistingLoggers: Boolean = True);

{ the lock that a configuration holds; a thread can take it more than once }
procedure LogConfigAcquire;
procedure LogConfigRelease;

implementation

uses
  PyErrors, StringX, Re, ConfigParserX;

{ ---- errors ---- }

procedure PyRaise(const PyType, Msg: string);
begin
  raise ELoggingError.CreatePy(PyType, Msg);
end;

{ raise PyType(Msg) from <the exception being handled>; call only in
  an except block }
procedure RaiseFrom(const PyType, Msg: string);
var
  C: TObject;
  E: ELoggingError;
begin
  { take the error out of the runtime, or it would be freed soon }
  C := TObject(AcquireExceptionObject);
  E := ELoggingError.CreatePy(PyType, Msg);
  { it is kept as the reason of the new one }
  if C is Exception then
    E.Cause := Exception(C)
  else
    C.Free;
  raise E;
end;

function PyTypeOf(E: Exception): string;
begin
  Result := LogPyTypeOf(E);
end;

function CauseText(E: Exception): string;
begin
  Result := '';
  { only the text of the reason tells which handler has to wait }
  if (E is ELoggingError) and (ELoggingError(E).Cause <> nil) then
    Result := ELoggingError(E).Cause.Message;
end;

function KeyErr(const K: string): ELoggingError;
begin
  Result := ELoggingError.CreatePy('KeyError', PythonReprStr(K));
end;

{ ---- the node pool ---- }

var
  FPool: array of TLogCfgValue;
  FPoolCount: Integer = 0;
  FPoolLock: TRTLCriticalSection;
  FKeepFrom: Integer = 0;    { nodes below this index are registry nodes }
  { held for a whole configuration: it frees all nodes that are newer than
    its first one, whoever made them }
  FConfigLock: TRTLCriticalSection;

procedure LogConfigAcquire;
begin
  EnterCriticalSection(FConfigLock);
end;

procedure LogConfigRelease;
begin
  LeaveCriticalSection(FConfigLock);
end;

function NewNode(AKind: TLogCfgKind): TLogCfgValue;
begin
  Result := TLogCfgValue.Create;
  Result.Kind := AKind;
  EnterCriticalSection(FPoolLock);
  try
    { grow in big steps }
    if FPoolCount = Length(FPool) then
      SetLength(FPool, FPoolCount * 2 + 64);
    FPool[FPoolCount] := Result;
    Inc(FPoolCount);
  finally
    LeaveCriticalSection(FPoolLock);
  end;
end;

function PoolMark: Integer;
begin
  Result := FPoolCount;
end;

procedure PoolRelease(Mark: Integer);
var
  I: Integer;
begin
  EnterCriticalSection(FPoolLock);
  try
    { never free what belongs to the registry }
    if Mark < FKeepFrom then
      Mark := FKeepFrom;
    { from the end, down to the place that was marked }
    for I := FPoolCount - 1 downto Mark do
      FreeAndNil(FPool[I]);
    if FPoolCount > Mark then
      FPoolCount := Mark;
  finally
    LeaveCriticalSection(FPoolLock);
  end;
end;

function LogCfgNone: TLogCfgValue;
begin
  Result := NewNode(lcNone);
end;

function LogCfgBool(B: Boolean): TLogCfgValue;
begin
  Result := NewNode(lcBool);
  Result.B := B;
end;

function LogCfgInt(I: Int64): TLogCfgValue;
begin
  Result := NewNode(lcInt);
  Result.I := I;
end;

function LogCfgFloat(F: Double): TLogCfgValue;
begin
  Result := NewNode(lcFloat);
  Result.F := F;
end;

function LogCfgStr(const S: string): TLogCfgValue;
begin
  Result := NewNode(lcStr);
  Result.S := S;
end;

function LogCfgList(const Items: array of TLogCfgValue): TLogCfgValue;
var
  K: Integer;
begin
  Result := NewNode(lcList);
  SetLength(Result.Items, Length(Items));
  for K := 0 to High(Items) do
    Result.Items[K] := Items[K];
end;

function LogCfgTuple(const Items: array of TLogCfgValue): TLogCfgValue;
begin
  Result := LogCfgList(Items);
  Result.Kind := lcTuple;
{ a tuple is a list of another kind }
end;

function LogCfgDict: TLogCfgValue;
begin
  Result := NewNode(lcDict);
end;

function LogCfgObject(O: TObject): TLogCfgValue;
begin
  Result := NewNode(lcObject);
  Result.Obj := O;
end;

function LogCfgFromJson(const J: TJsonValue): TLogCfgValue;
var
  K: Integer;
begin
  case J.Kind of
    jkNull: Result := LogCfgNone;
    jkBool: Result := LogCfgBool(J.BoolValue);
    jkNumber:
      if J.IsInt then
        Result := LogCfgInt(J.IntValue)
      else
        Result := LogCfgFloat(J.NumberValue);
    jkString: Result := LogCfgStr(J.StringValue);
    jkArray:
      begin
        Result := LogCfgList([]);
        SetLength(Result.Items, Length(J.Items));
        for K := 0 to High(J.Items) do
          Result.Items[K] := LogCfgFromJson(J.Items[K]);
      end;
    jkObject:
      begin
        Result := LogCfgDict;
        for K := 0 to High(J.Keys) do
          Result.SetKey(J.Keys[K], LogCfgFromJson(J.Values[K]));
      end;
  else
    Result := LogCfgNone;
  end;
end;

function LogCfgToJson(V: TLogCfgValue): TJsonValue;
var
  K: Integer;
  Items: array of TJsonValue;
begin
  case V.Kind of
    lcNone: Result := JsonNull;
    lcBool: Result := JsonBool(V.B);
    lcInt: Result := JsonInt(V.I);
    lcFloat: Result := JsonNumber(V.F);
    lcStr: Result := JsonString(V.S);
    lcList, lcTuple:
      begin
        Items := nil;
        SetLength(Items, Length(V.Items));
        for K := 0 to High(V.Items) do
          Items[K] := LogCfgToJson(V.Items[K]);
        if V.Kind = lcTuple then
          { a tag keeps the difference to a list }
          Result := PyTuple(Items)
        else
          Result := JsonArray(Items);
      end;
    lcDict:
      begin
        Items := nil;
        SetLength(Items, Length(V.Vals));
        for K := 0 to High(V.Vals) do
          Items[K] := LogCfgToJson(V.Vals[K]);
        Result := JsonObject(V.Keys, Items);
      end;
  { only plain values have a form in JSON }
  else
    PyRaise('TypeError', 'cannot use a ' + V.TypeName + ' object here');
  end;
end;

{ ---- TLogCfgValue ---- }

function TLogCfgValue.IndexOfKey(const K: string): Integer;
var
  N: Integer;
begin
  for N := 0 to High(Keys) do
    if Keys[N] = K then
      Exit(N);
  Result := -1;
end;

function TLogCfgValue.HasKey(const K: string): Boolean;
begin
  Result := IndexOfKey(K) >= 0;
end;

procedure TLogCfgValue.SetKey(const K: string; V: TLogCfgValue);
var
  N: Integer;
begin
  N := IndexOfKey(K);
  { a key that is known keeps its place }
  if N >= 0 then
    Vals[N] := V
  else
  begin
    SetLength(Keys, Length(Keys) + 1);
    { names and values belong together by their place }
    SetLength(Vals, Length(Vals) + 1);
    Keys[High(Keys)] := K;
    Vals[High(Vals)] := V;
  end;
end;

procedure TLogCfgValue.DelKey(const K: string);
var
  N, M: Integer;
begin
  N := IndexOfKey(K);
  if N < 0 then
    Exit;
  { move the later ones down }
  for M := N to High(Keys) - 1 do
  begin
    Keys[M] := Keys[M + 1];
    Vals[M] := Vals[M + 1];
  end;
  SetLength(Keys, Length(Keys) - 1);
  SetLength(Vals, Length(Vals) - 1);
end;

function TLogCfgValue.TypeName: string;
begin
  case Kind of
    lcNone: Result := 'NoneType';
    lcBool: Result := 'bool';
    lcInt: Result := 'int';
    lcFloat: Result := 'float';
    lcStr: Result := 'str';
    lcList: Result := 'list';
    lcTuple: Result := 'tuple';
    lcDict: Result := 'dict';
  else
    { what Python would call the type of such an object }
    if Obj is TLogCfgCallable then
    begin
      if TLogCfgCallable(Obj).IsClass then
        Result := 'type'
      else
        Result := 'function';
    end
    else if Obj is TLogCfgModule then
      Result := 'module'
    else if Obj is TLogCfgStream then
      Result := 'TextIOWrapper'
    else
      Result := LogPyClassName(Obj);
  end;
end;

function TLogCfgValue.Truthy: Boolean;
begin
  case Kind of
    lcNone: Result := False;
    lcBool: Result := B;
    lcInt: Result := I <> 0;
    lcFloat: Result := F <> 0;
    lcStr: Result := S <> '';
    lcList, lcTuple: Result := Length(Items) > 0;
    lcDict: Result := Length(Keys) > 0;
  else
    Result := True;
  end;
end;

function TLogCfgValue.Repr: string;
var
  N: Integer;
begin
  case Kind of
    lcNone, lcBool, lcInt, lcFloat, lcStr:
      { plain values are shown the way JSON values are }
      Result := PythonReprOf(LogCfgToJson(Self));
    lcList, lcTuple:
      begin
        if Kind = lcList then
          Result := '['
        else
          Result := '(';
        for N := 0 to High(Items) do
        begin
          if N > 0 then
            Result := Result + ', ';
          Result := Result + Items[N].Repr;
        end;
        if Kind = lcList then
          Result := Result + ']'
        { a tuple of one needs a comma }
        else if Length(Items) = 1 then
          Result := Result + ',)'
        else
          Result := Result + ')';
      end;
    lcDict:
      begin
        Result := '{';
        for N := 0 to High(Keys) do
        begin
          if N > 0 then
            Result := Result + ', ';
          Result := Result + PythonReprStr(Keys[N]) + ': ' + Vals[N].Repr;
        end;
        Result := Result + '}';
      end;
  else
    if Obj is TLogCfgCallable then
    begin
      if TLogCfgCallable(Obj).IsClass then
        Result := '<class ''' + TLogCfgCallable(Obj).Name + '''>'
      else
        Result := '<function ' + TLogCfgCallable(Obj).Name + '>';
    end
    else if Obj is TLogCfgModule then
      Result := '<module ''' + TLogCfgModule(Obj).Name + '''>'
    else if Obj is TLogHandler then
      Result := TLogHandler(Obj).Repr
    else
      Result := '<' + TypeName + ' object>';
  end;
end;

function IsCallable(V: TLogCfgValue): Boolean;
begin
  Result := (V.Kind = lcObject) and (V.Obj is TLogCfgCallable);
end;

function AsCallable(V: TLogCfgValue): TLogCfgCallable;
begin
  if not IsCallable(V) then
    PyRaise('TypeError', '''' + V.TypeName + ''' object is not callable');
  Result := TLogCfgCallable(V.Obj);
end;

function IsClassValue(V: TLogCfgValue): Boolean;
begin
  Result := IsCallable(V) and TLogCfgCallable(V.Obj).IsClass;
end;

{ issubclass(klass, C) }
function IsSubclass(V: TLogCfgValue; C: TClass): Boolean;
begin
  { Python checks this first too }
  if not IsClassValue(V) then
    PyRaise('TypeError', 'issubclass() arg 1 must be a class');
  Result := TLogCfgCallable(V.Obj).IsSubclassOf(C);
end;

{ ---- argument binding (CPython's initialize_locals messages) ---- }

function NameList(const Names: TStringArray): string;
var
  N: Integer;
begin
  Result := '';
  for N := 0 to High(Names) do
  begin
    if N > 0 then
    begin
      if Length(Names) = 2 then
        Result := Result + ' and '
      else if N = High(Names) then
        Result := Result + ', and '
      else
        Result := Result + ', ';
    end;
    Result := Result + '''' + Names[N] + '''';
  end;
end;

function TLogCfgCallable.Call(const Pos: TLogCfgValueArray;
  const KwNames: TStringArray; const KwVals: TLogCfgValueArray): TLogCfgValue;
var
  Args, Extra: TLogCfgValueArray;
  N, M, Idx, SelfN, NParams: Integer;
  Missing: TStringArray;
  Msg: string;
begin
  { one place for each parameter, and nil for those not given }
  NParams := Length(Params);
  Args := nil;
  SetLength(Args, NParams + Length(KwOnly));
  Extra := nil;
  for N := 0 to High(Pos) do
    if N < NParams then
      Args[N] := Pos[N]
    { too many values are fine when the callable takes any number }
    else if VarArgs then
    begin
      SetLength(Extra, Length(Extra) + 1);
      Extra[High(Extra)] := Pos[N];
    end;
  { the values given by name }
  for N := 0 to High(KwNames) do
  begin
    Idx := -1;
    { first the normal parameters, then those that need a name }
    for M := 0 to NParams - 1 do
      if Params[M] = KwNames[N] then
        Idx := M;
    if Idx < 0 then
      for M := 0 to High(KwOnly) do
        if KwOnly[M] = KwNames[N] then
          Idx := NParams + M;
    if Idx < 0 then
      PyRaise('TypeError', QualName +
        '() got an unexpected keyword argument ''' + KwNames[N] + '''');
    { given by place and by name }
    if Args[Idx] <> nil then
      PyRaise('TypeError', QualName +
        '() got multiple values for argument ''' + KwNames[N] + '''');
    Args[Idx] := KwVals[N];
  end;
  { a class counts its Self as well }
  SelfN := Ord(IsClass);
  if (Length(Pos) > NParams) and not VarArgs then
  begin
    { the text depends on how many are allowed }
    if Required = NParams then
    begin
      Msg := QualName + '() takes ' + IntToStr(NParams + SelfN) +
        ' positional argument';
      if NParams + SelfN <> 1 then
        Msg := Msg + 's';
    end
    else
      Msg := QualName + '() takes from ' + IntToStr(Required + SelfN) +
        ' to ' + IntToStr(NParams + SelfN) + ' positional arguments';
    Msg := Msg + ' but ' + IntToStr(Length(Pos) + SelfN);
    if Length(Pos) + SelfN = 1 then
      Msg := Msg + ' was given'
    else
      Msg := Msg + ' were given';
    PyRaise('TypeError', Msg);
  end;
  { all that are missing are named in one message }
  Missing := nil;
  for N := 0 to Required - 1 do
    if Args[N] = nil then
    begin
      SetLength(Missing, Length(Missing) + 1);
      Missing[High(Missing)] := Params[N];
    end;
  if Missing <> nil then
  begin
    Msg := QualName + '() missing ' + IntToStr(Length(Missing)) +
      ' required positional argument';
    if Length(Missing) > 1 then
      Msg := Msg + 's';
    PyRaise('TypeError', Msg + ': ' + NameList(Missing));
  end;
  Result := Factory(Args, Extra);
end;

function TLogCfgCallable.IsSubclassOf(C: TClass): Boolean;
begin
  { plain functions have no class }
  Result := (PasClass <> nil) and PasClass.InheritsFrom(C);
end;

{ ---- the registry ---- }

var
  FModNames: TStringArray;
  FMods: TLogCfgValueArray;
  FAttrNames: TStringArray;
  FAttrs: TLogCfgValueArray;
  FRegObjects: array of TObject;

procedure KeepObject(O: TObject);
begin
  SetLength(FRegObjects, Length(FRegObjects) + 1);
  FRegObjects[High(FRegObjects)] := O;
end;

function KeepNode(V: TLogCfgValue): TLogCfgValue;
var
  N: Integer;
begin
  { registry nodes stay below FKeepFrom: move V there }
  EnterCriticalSection(FPoolLock);
  try
    for N := FPoolCount - 1 downto FKeepFrom do
      { swap it into the first free place of the kept part }
      if FPool[N] = V then
      begin
        FPool[N] := FPool[FKeepFrom];
        FPool[FKeepFrom] := V;
        Inc(FKeepFrom);
        Break;
      end;
  finally
    LeaveCriticalSection(FPoolLock);
  end;
  Result := V;
end;

procedure KeepTree(V: TLogCfgValue);
var
  N: Integer;
begin
  KeepNode(V);
  for N := 0 to High(V.Items) do
    KeepTree(V.Items[N]);
  for N := 0 to High(V.Vals) do
    KeepTree(V.Vals[N]);
end;

function FindIn(const Names: TStringArray; const S: string): Integer;
var
  N: Integer;
begin
  for N := 0 to High(Names) do
    if Names[N] = S then
      Exit(N);
  Result := -1;
end;

procedure LogConfigRegisterModule(const Name: string; IsPackage: Boolean);
var
  M: TLogCfgModule;
  N: Integer;
begin
  N := FindIn(FModNames, Name);
  if N >= 0 then
  { known already, only the kind can change }
  begin
    TLogCfgModule(FMods[N].Obj).IsPackage := IsPackage;
    Exit;
  end;
  M := TLogCfgModule.Create;
  M.Name := Name;
  M.IsPackage := IsPackage;
  KeepObject(M);
  SetLength(FModNames, Length(FModNames) + 1);
  SetLength(FMods, Length(FMods) + 1);
  FModNames[High(FModNames)] := Name;
  FMods[High(FMods)] := KeepNode(LogCfgObject(M));
end;

procedure LogConfigRegister(const DottedName: string; V: TLogCfgValue);
var
  N: Integer;
begin
  { all that hangs below it must stay as well }
  KeepTree(V);
  { the object is freed with the registry }
  if (V.Kind = lcObject) and (FindIn(FModNames, DottedName) < 0) then
    KeepObject(V.Obj);
  N := FindIn(FAttrNames, DottedName);
  if N >= 0 then
    FAttrs[N] := V
  else
  begin
    SetLength(FAttrNames, Length(FAttrNames) + 1);
    SetLength(FAttrs, Length(FAttrs) + 1);
    FAttrNames[High(FAttrNames)] := DottedName;
    FAttrs[High(FAttrs)] := V;
  end;
end;

function LogConfigCallable(const AName, AQualName: string;
  const AParams: array of string; ARequired: Integer;
  const AKwOnly: array of string; AVarArgs, AIsClass: Boolean;
  APasClass: TClass; AFactory: TLogCfgFactory): TLogCfgValue;
var
  C: TLogCfgCallable;
  N: Integer;
begin
  C := TLogCfgCallable.Create;
  C.Name := AName;
  C.QualName := AQualName;
  SetLength(C.Params, Length(AParams));
  for N := 0 to High(AParams) do
    C.Params[N] := AParams[N];
  C.Required := ARequired;
  SetLength(C.KwOnly, Length(AKwOnly));
  for N := 0 to High(AKwOnly) do
    C.KwOnly[N] := AKwOnly[N];
  C.VarArgs := AVarArgs;
  C.IsClass := AIsClass;
  C.PasClass := APasClass;
  C.Factory := AFactory;
  Result := LogCfgObject(C);
end;

function ModuleOf(const Name: string): TLogCfgValue;
var
  N: Integer;
begin
  N := FindIn(FModNames, Name);
  if N >= 0 then
    Result := FMods[N]
  else
    Result := nil;
end;

function IsModuleValue(V: TLogCfgValue): Boolean;
begin
  Result := (V.Kind = lcObject) and (V.Obj is TLogCfgModule);
end;

{ getattr(found, frag) where found is named Used; nil = AttributeError }
function GetAttrOf(Found: TLogCfgValue; const Used, Frag: string): TLogCfgValue;
var
  N: Integer;
begin
  Result := nil;
  { only modules and classes have a list of what is in them }
  if not IsModuleValue(Found) and not IsClassValue(Found) then
    Exit;
  N := FindIn(FAttrNames, Used + '.' + Frag);
  if N >= 0 then
    Exit(FAttrs[N]);
  { a submodule is an attribute of its package once imported; all
    registered modules count as imported }
  Result := ModuleOf(Used + '.' + Frag);
end;

{ __import__(Name): the module, or ModuleNotFoundError as CPython words
  it (the first missing prefix, and whether its parent is a package) }
function ImportModule(const Name: string): TLogCfgValue;
var
  Parts: TStringArray;
  Prefix, Parent: string;
  N: Integer;
  PM: TLogCfgValue;
begin
  if Name = '' then
    PyRaise('ValueError', 'Empty module name');
  Parts := Name.Split(['.']);
  Prefix := '';
  for N := 0 to High(Parts) do
  begin
    { test each part from the left, as Python imports them in turn }
    Parent := Prefix;
    if Prefix = '' then
      Prefix := Parts[N]
    else
      Prefix := Prefix + '.' + Parts[N];
    if ModuleOf(Prefix) = nil then
    begin
      if Parent <> '' then
      begin
        PM := ModuleOf(Parent);
        { the reason differs when the part before is a plain module }
        if (PM <> nil) and not TLogCfgModule(PM.Obj).IsPackage then
          PyRaise('ModuleNotFoundError', 'No module named ' +
            PythonReprStr(Prefix) + '; ' + PythonReprStr(Parent) +
            ' is not a package');
      end;
      PyRaise('ModuleNotFoundError', 'No module named ' +
        PythonReprStr(Prefix));
    end;
  end;
  { as in Python, the first part is the result }
  Result := ModuleOf(Parts[0]);
end;

function AttrError(Found: TLogCfgValue; const Frag: string): string;
begin
  if IsModuleValue(Found) then
    Result := 'module ' + PythonReprStr(TLogCfgModule(Found.Obj).Name) +
      ' has no attribute ' + PythonReprStr(Frag)
  else if IsClassValue(Found) then
    Result := 'type object ' + PythonReprStr(TLogCfgCallable(Found.Obj).Name) +
      ' has no attribute ' + PythonReprStr(Frag)
  else
    Result := PythonReprStr(Found.TypeName) + ' object has no attribute ' +
      PythonReprStr(Frag);
end;

function SplitTarget(V: TLogCfgValue): TStringArray;
begin
  if V.Kind <> lcStr then
    PyRaise('AttributeError', PythonReprStr(V.TypeName) +
      ' object has no attribute ''split''');
  Result := V.S.Split(['.']);
end;

{ logging.config._resolve }
function ResolvePlain(V: TLogCfgValue): TLogCfgValue;
var
  Name: TStringArray;
  Used: string;
  Found, Nx: TLogCfgValue;
  N: Integer;
begin
  Name := SplitTarget(V);
  Used := Name[0];
  Found := ImportModule(Used);
  for N := 1 to High(Name) do
  begin
    Nx := GetAttrOf(Found, Used, Name[N]);
    Used := Used + '.' + Name[N];
    { it may be a module that is not loaded yet }
    if Nx = nil then
    begin
      ImportModule(Used);
      Nx := GetAttrOf(Found, Copy(Used, 1, Length(Used) -
        Length(Name[N]) - 1), Name[N]);
      if Nx = nil then
        PyRaise('AttributeError', AttrError(Found, Name[N]));
    end;
    Found := Nx;
  end;
  Result := Found;
end;

{ ---- valid_ident ---- }

var
  FIdentifier: TRePattern = nil;
  FConvertPattern: TRePattern = nil;
  FWordPattern: TRePattern = nil;
  FDotPattern: TRePattern = nil;
  FIndexPattern: TRePattern = nil;
  FDigitPattern: TRePattern = nil;

function LogConfigValidIdent(const S: string): Boolean;
var
  M: TReMatch;
begin
  { the pattern is asked, not the letters one by one }
  M := FIdentifier.Match(S);
  if M = nil then
    PyRaise('ValueError', 'Not a valid Python identifier: ' +
      PythonReprStr(S));
  M.Free;
  Result := True;
end;

{ ---- the configurator ---- }

type
  TConfigurator = class
  public
    Config: TLogCfgValue;
    function Resolve(V: TLogCfgValue): TLogCfgValue;
    function ExtConvert(const Value: string): TLogCfgValue;
    function CfgConvert(const Value: string): TLogCfgValue;
    function Convert(V: TLogCfgValue): TLogCfgValue;
    function Item(D: TLogCfgValue; const Key: string): TLogCfgValue;
    function ItemAt(D: TLogCfgValue; Idx: Int64): TLogCfgValue;
    function GetOr(D: TLogCfgValue; const Key: string;
      Default: TLogCfgValue): TLogCfgValue;
    function Pop(D: TLogCfgValue; const Key: string;
      Default: TLogCfgValue): TLogCfgValue;
    function Contains(D: TLogCfgValue; const Key: string): Boolean;
    function ConfigureCustom(Cfg: TLogCfgValue): TLogCfgValue;
    procedure SetProps(Target: TLogCfgValue; Props: TLogCfgValue);
    function CallWithKwargs(C: TLogCfgCallable; Cfg: TLogCfgValue;
      const PreNames: TStringArray; const PreVals: TLogCfgValueArray;
      const Pos: TLogCfgValueArray): TLogCfgValue;
    { DictConfigurator }
    procedure Configure;
    function ConfigureFormatter(Cfg: TLogCfgValue): TLogCfgValue;
    function ConfigureFilter(Cfg: TLogCfgValue): TLogCfgValue;
    procedure AddFilters(Filterer: TLogFilterer; Filters: TLogCfgValue);
    function ConfigureHandler(Cfg: TLogCfgValue): TLogCfgValue;
    procedure AddHandlers(L: TLogLogger; Handlers: TLogCfgValue);
    procedure CommonLoggerConfig(L: TLogLogger; Cfg: TLogCfgValue;
      Incremental: Boolean);
    procedure ConfigureLogger(const Name: string; Cfg: TLogCfgValue;
      Incremental: Boolean = False);
    procedure ConfigureRoot(Cfg: TLogCfgValue; Incremental: Boolean = False);
  end;

function TConfigurator.Resolve(V: TLogCfgValue): TLogCfgValue;
var
  Name: TStringArray;
  Used, S: string;
  Found, Nx: TLogCfgValue;
  N: Integer;
begin
  Name := SplitTarget(V);
  { this name goes into the error text }
  S := V.S;
  try
    Used := Name[0];
    Found := ImportModule(Used);
    for N := 1 to High(Name) do
    begin
      Nx := GetAttrOf(Found, Used, Name[N]);
      Used := Used + '.' + Name[N];
      if Nx = nil then
      begin
        ImportModule(Used);
        Nx := GetAttrOf(Found, Copy(Used, 1, Length(Used) -
          Length(Name[N]) - 1), Name[N]);
        if Nx = nil then
          PyRaise('AttributeError', AttrError(Found, Name[N]));
      end;
      Found := Nx;
    end;
    Result := Found;
  except
    on E: ELoggingError do
      { other errors go on as they are }
      if (E.PyType = 'ModuleNotFoundError') or (E.PyType = 'ImportError') then
        RaiseFrom('ValueError', 'Cannot resolve ' + PythonReprStr(S) + ': ' +
          E.Message)
      else
        raise;
  end;
end;

function TConfigurator.ExtConvert(const Value: string): TLogCfgValue;
begin
  Result := Resolve(LogCfgStr(Value));
end;

function MatchEnd(M: TReMatch): Integer;
begin
  Result := M.ByteEnd(0);
end;

function TConfigurator.CfgConvert(const Value: string): TLogCfgValue;
var
  Rest, Idx: string;
  M, Digits: TReMatch;
  D: TLogCfgValue;
  N: Int64;
begin
  Rest := Value;
  { the first word is a key of the whole configuration }
  M := FWordPattern.Match(Rest);
  if M = nil then
    PyRaise('ValueError', 'Unable to convert ' + PythonReprStr(Value));
  try
    D := Item(Config, M.Group(1));
    Rest := Copy(Rest, MatchEnd(M) + 1, MaxInt);
  finally
    M.Free;
  end;
  { then a dot with a name, or brackets with a key, again and again }
  while Rest <> '' do
  begin
    M := FDotPattern.Match(Rest);
    try
      if M <> nil then
        D := Item(D, M.Group(1))
      else
      begin
        M := FIndexPattern.Match(Rest);
        if M <> nil then
        begin
          { what stands in the brackets }
          Idx := M.Group(1);
          { digits alone count as a number }
          Digits := FDigitPattern.Match(Idx);
          if Digits = nil then
            D := Item(D, Idx)
          else
          begin
            Digits.Free;
            N := StrToInt64(Idx);
            if D.Kind = lcDict then
              D := Item(D, Idx)   { d[n] raises KeyError(n): str is the digits }
            else
              D := ItemAt(D, N);
          end;
        end;
      end;
      if M = nil then
        PyRaise('ValueError', 'Unable to convert ' + PythonReprStr(Value) +
          ' at ' + PythonReprStr(Rest));
      { go on behind the part that was used }
      Rest := Copy(Rest, MatchEnd(M) + 1, MaxInt);
    finally
      M.Free;
    end;
  end;
  Result := D;
end;

function TConfigurator.Convert(V: TLogCfgValue): TLogCfgValue;
var
  M: TReMatch;
  Prefix, Suffix: string;
begin
  Result := V;
  { only texts can stand for something else }
  if V.Kind <> lcStr then
    Exit;
  M := FConvertPattern.Match(V.S);
  { no prefix, so it is a plain text }
  if M = nil then
    Exit;
  try
    Prefix := M.Group('prefix');
    Suffix := M.Group('suffix');
  finally
    M.Free;
  end;
  { ext means an object of a program, cfg another part of this tree }
  if Prefix = 'ext' then
    Result := ExtConvert(Suffix)
  else if Prefix = 'cfg' then
    Result := CfgConvert(Suffix);
end;

{ d[key] on a converting container (the result replaces the item) }
function TConfigurator.Item(D: TLogCfgValue; const Key: string): TLogCfgValue;
var
  N: Integer;
begin
  case D.Kind of
    lcDict:
      begin
        N := D.IndexOfKey(Key);
        if N < 0 then
          raise KeyErr(Key);
        { the finished value takes the place of the text }
        Result := Convert(D.Vals[N]);
        D.Vals[N] := Result;
      end;
    lcList, lcTuple:
      PyRaise('TypeError', D.TypeName +
        ' indices must be integers or slices, not str');
    lcStr:
      PyRaise('TypeError', 'string indices must be integers, not ''str''');
  else
    PyRaise('TypeError', PythonReprStr(D.TypeName) +
      ' object is not subscriptable');
  end;
end;

function TConfigurator.ItemAt(D: TLogCfgValue; Idx: Int64): TLogCfgValue;
begin
  case D.Kind of
    lcList, lcTuple:
      begin
        if (Idx < 0) or (Idx > High(D.Items)) then
          PyRaise('IndexError', D.TypeName + ' index out of range');
        Result := Convert(D.Items[Idx]);
        { a tuple cannot change }
        if D.Kind = lcList then
          D.Items[Idx] := Result;
      end;
    lcStr:
      begin
        if (Idx < 0) or (Idx >= Length(D.S)) then
          PyRaise('IndexError', 'string index out of range');
        Result := LogCfgStr(D.S[Idx + 1]);
      end;
    lcDict:
      Result := Item(D, IntToStr(Idx));
  else
    PyRaise('TypeError', PythonReprStr(D.TypeName) +
      ' object is not subscriptable');
  end;
end;

function TConfigurator.GetOr(D: TLogCfgValue; const Key: string;
  Default: TLogCfgValue): TLogCfgValue;
var
  N: Integer;
begin
  if D.Kind <> lcDict then
    PyRaise('AttributeError', PythonReprStr(D.TypeName) +
      ' object has no attribute ''get''');
  N := D.IndexOfKey(Key);
  if N < 0 then
  begin
    { convert_with_key stores what conversion changed, the default too
      (a dict or list default becomes a converting container in place) }
    Result := Convert(Default);
    if (Result <> Default) or (Default.Kind in [lcDict, lcList, lcTuple]) then
      D.SetKey(Key, Result);
  end
  else
  begin
    Result := Convert(D.Vals[N]);
    D.Vals[N] := Result;
  end;
end;

function TConfigurator.Pop(D: TLogCfgValue; const Key: string;
  Default: TLogCfgValue): TLogCfgValue;
var
  N: Integer;
begin
  if D.Kind <> lcDict then
    PyRaise('AttributeError', PythonReprStr(D.TypeName) +
      ' object has no attribute ''pop''');
  N := D.IndexOfKey(Key);
  if N < 0 then
    Result := Default
  else
  begin
    Result := D.Vals[N];
    { it is taken out, so it is no argument later }
    D.DelKey(Key);
  end;
  Result := Convert(Result);
end;

function TConfigurator.Contains(D: TLogCfgValue; const Key: string): Boolean;
var
  N: Integer;
begin
  case D.Kind of
    lcDict: Result := D.HasKey(Key);
    { for a text this asks for a part of it }
    lcStr: Result := Pos(Key, D.S) > 0;
    lcList, lcTuple:
      begin
        Result := False;
        for N := 0 to High(D.Items) do
          if (D.Items[N].Kind = lcStr) and (D.Items[N].S = Key) then
            Exit(True);
      end;
  else
    PyRaise('TypeError', 'argument of type ' + PythonReprStr(D.TypeName) +
      ' is not iterable');
  end;
end;

// c(*Pos, **{k: config[k] for k in config if k != '.' and
// valid_ident(k)}, **pre)
function TConfigurator.CallWithKwargs(C: TLogCfgCallable; Cfg: TLogCfgValue;
  const PreNames: TStringArray; const PreVals: TLogCfgValueArray;
  const Pos: TLogCfgValueArray): TLogCfgValue;
var
  Names: TStringArray;
  Vals: TLogCfgValueArray;
  N: Integer;
  K: string;
begin
  Names := Copy(PreNames);
  Vals := Copy(PreVals);
  if Cfg <> nil then
    for N := 0 to High(Cfg.Keys) do
    begin
      K := Cfg.Keys[N];
      { the dot has the properties, which are set later }
      if (K <> '.') and LogConfigValidIdent(K) then
      begin
        SetLength(Names, Length(Names) + 1);
        SetLength(Vals, Length(Vals) + 1);
        Names[High(Names)] := K;
        { the value may be a text that stands for something }
        Vals[High(Vals)] := Item(Cfg, K);
      end;
    end;
  Result := C.Call(Pos, Names, Vals);
end;

procedure TConfigurator.SetProps(Target: TLogCfgValue; Props: TLogCfgValue);
var
  N: Integer;
  K: string;
  V: TLogCfgValue;
  O: TObject;
begin
  { nothing to set }
  if (Props = nil) or not Props.Truthy then
    Exit;
  if Props.Kind <> lcDict then
    PyRaise('AttributeError', PythonReprStr(Props.TypeName) +
      ' object has no attribute ''items''');
  O := Target.Obj;
  for N := 0 to High(Props.Keys) do
  begin
    K := Props.Keys[N];
    V := Props.Vals[N];
    { only the properties that are known here have an effect }
    if O is TLogHandler then
    begin
      if (K = 'terminator') and (O is TLogStreamHandler) and (V.Kind = lcStr) then
        TLogStreamHandler(O).Terminator := V.S
      else if (K = 'name') and (V.Kind = lcStr) then
        TLogHandler(O).Name := V.S
      else if (K = 'level') and (V.Kind = lcInt) then
        TLogHandler(O).Level := V.I;
    end
    else if O is TLogFormatter then
    begin
      if (K = 'default_time_format') and (V.Kind = lcStr) then
        TLogFormatter(O).DefaultTimeFormat := V.S
      else if (K = 'default_msec_format') and (V.Kind = lcStr) then
        TLogFormatter(O).DefaultMsecFormat := V.S
      else if (K = 'datefmt') and (V.Kind = lcStr) then
        TLogFormatter(O).DateFmt := V.S;
    end
    else if O is TLogFilter then
    begin
      if (K = 'name') and (V.Kind = lcStr) then
        TLogFilter(O).Name := V.S;
    end;
  end;
end;

function TConfigurator.ConfigureCustom(Cfg: TLogCfgValue): TLogCfgValue;
var
  C, Props: TLogCfgValue;
begin
  C := Pop(Cfg, '()', LogCfgNone);
  { a text with a dotted name }
  if not IsCallable(C) then
    C := Resolve(C);
  Result := CallWithKwargs(AsCallable(C), Cfg, nil, nil, nil);
  { taken after the call, as it is no argument }
  Props := Pop(Cfg, '.', LogCfgNone);
  if Props.Truthy then
    SetProps(Result, Props);
end;

function LogCfgAsLevel(V: TLogCfgValue): Integer;
begin
  case V.Kind of
    lcInt: Result := LogCheckLevel(Integer(V.I));
    lcBool: Result := LogCheckLevel(Ord(V.B));
    lcStr: Result := LogCheckLevel(V.S);
  else
    PyRaise('TypeError', 'Level not an integer or a valid string: ' + V.Repr);
    Result := 0;
  end;
end;

function TConfigurator.ConfigureFormatter(Cfg: TLogCfgValue): TLogCfgValue;
var
  Factory, Fmt, DFmt, Style, CName, Defaults: TLogCfgValue;
  C: TLogCfgValue;
  PosArgs: TLogCfgValueArray;
  KN: TStringArray;
  KV: TLogCfgValueArray;
  Saved: TLogCfgValue;
begin
  if Contains(Cfg, '()') then
  begin
    Factory := Item(Cfg, '()');
    { configure_custom pops; keep a copy to retry with 'fmt' }
    Saved := LogCfgDict;
    Saved.Keys := Copy(Cfg.Keys);
    Saved.Vals := Copy(Cfg.Vals);
    try
      Result := ConfigureCustom(Cfg);
    except
      on E: ELoggingError do
      begin
        { only this one error is worth a second try }
        if (E.PyType <> 'TypeError') or (Pos('''format''', E.Message) = 0) then
          raise;
        { the factory popped '()' already, as in CPython }
        Cfg.Keys := Copy(Saved.Keys);
        Cfg.Vals := Copy(Saved.Vals);
        Cfg.DelKey('()');
        Cfg.SetKey('fmt', Pop(Cfg, 'format', LogCfgNone));
        Cfg.SetKey('()', Factory);
        Result := ConfigureCustom(Cfg);
      end;
    end;
  end
  else
  begin
    Fmt := GetOr(Cfg, 'format', LogCfgNone);
    DFmt := GetOr(Cfg, 'datefmt', LogCfgNone);
    Style := GetOr(Cfg, 'style', LogCfgStr('%'));
    CName := GetOr(Cfg, 'class', LogCfgNone);
    Defaults := GetOr(Cfg, 'defaults', LogCfgNone);
    { the normal class }
    if not CName.Truthy then
      C := ResolvePlain(LogCfgStr('logging.Formatter'))
    else
      C := ResolvePlain(CName);
    KN := nil;
    KV := nil;
    if Defaults.Kind <> lcNone then
    begin
      SetLength(KN, 1);
      SetLength(KV, 1);
      KN[0] := 'defaults';
      KV[0] := Defaults;
    end;
    { only given on when it is there, as old classes do not know it }
    if Contains(Cfg, 'validate') then
    begin
      SetLength(PosArgs, 4);
      PosArgs[3] := Item(Cfg, 'validate');
    end
    else
      SetLength(PosArgs, 3);
    PosArgs[0] := Fmt;
    PosArgs[1] := DFmt;
    PosArgs[2] := Style;
    Result := AsCallable(C).Call(PosArgs, KN, KV);
  end;
end;

function TConfigurator.ConfigureFilter(Cfg: TLogCfgValue): TLogCfgValue;
var
  Name: TLogCfgValue;
begin
  if Contains(Cfg, '()') then
    Result := ConfigureCustom(Cfg)
  else
  begin
    Name := GetOr(Cfg, 'name', LogCfgStr(''));
    Result := AsCallable(ResolvePlain(LogCfgStr('logging.Filter'))).Call(
      [Name], nil, nil);
  end;
end;

procedure TConfigurator.AddFilters(Filterer: TLogFilterer; Filters: TLogCfgValue);
var
  N: Integer;
  F, Fl: TLogCfgValue;
begin
  if not (Filters.Kind in [lcList, lcTuple]) then
    PyRaise('TypeError', PythonReprStr(Filters.TypeName) +
      ' object is not iterable');
  for N := 0 to High(Filters.Items) do
  begin
    F := ItemAt(Filters, N);
    try
      { a finished filter can stand in the list }
      if (F.Kind = lcObject) and (F.Obj is TLogFilter) then
        Fl := F
      else
      begin
        if F.Kind <> lcStr then
          PyRaise('TypeError', 'unhashable type: ' + PythonReprStr(F.TypeName));
        { a text is the name of a filter that was made before }
        Fl := Item(Item(Config, 'filters'), F.S);
      end;
      if (Fl.Kind = lcObject) and (Fl.Obj is TLogFilter) then
        Filterer.AddFilter(TLogFilter(Fl.Obj))
      else
        PyRaise('TypeError', 'cannot add a ' + Fl.TypeName + ' as a filter');
    except
      on E: Exception do
        RaiseFrom('ValueError', 'Unable to add filter ' + F.Repr);
    end;
  end;
end;

{ _configure_queue_handler(klass, **kwargs) }
function ConfigureQueueHandler(Klass: TLogCfgCallable; const Names: TStringArray;
  const Vals: TLogCfgValueArray): TLogCfgValue;
var
  Q, Rhl, LKlass, Hs, Listener: TLogCfgValue;
  RestN: TStringArray;
  RestV, Pos: TLogCfgValueArray;
  N: Integer;
begin
  { take out the names that this routine needs, the rest goes on }
  Q := nil;
  Rhl := nil;
  LKlass := nil;
  Hs := nil;
  RestN := nil;
  RestV := nil;
  for N := 0 to High(Names) do
    if Names[N] = 'queue' then
      Q := Vals[N]
    else if Names[N] = 'respect_handler_level' then
      Rhl := Vals[N]
    else if Names[N] = 'listener' then
      LKlass := Vals[N]
    else if Names[N] = 'handlers' then
      Hs := Vals[N]
    else
    begin
      SetLength(RestN, Length(RestN) + 1);
      SetLength(RestV, Length(RestV) + 1);
      RestN[High(RestN)] := Names[N];
      RestV[High(RestV)] := Vals[N];
    end;
  { a queue without a limit }
  if Q = nil then
    Q := AsCallable(ResolvePlain(LogCfgStr('queue.Queue'))).Call(nil, nil, nil);
  if Rhl = nil then
    Rhl := LogCfgBool(False);
  if LKlass = nil then
    LKlass := ResolvePlain(LogCfgStr('logging.handlers.QueueListener'));
  { the queue first, then the handlers }
  Pos := nil;
  SetLength(Pos, 1);
  Pos[0] := Q;
  if Hs <> nil then
  begin
    if not (Hs.Kind in [lcList, lcTuple]) then
      PyRaise('TypeError', 'Value after * must be an iterable, not ' +
        Hs.TypeName);
    for N := 0 to High(Hs.Items) do
    begin
      SetLength(Pos, Length(Pos) + 1);
      Pos[High(Pos)] := Hs.Items[N];
    end;
  end;
  { the listener is not started here; the program does that }
  Listener := AsCallable(LKlass).Call(Pos, ['respect_handler_level'], [Rhl]);
  Result := Klass.Call([Q], RestN, RestV);
  { so that the program can find it }
  if (Result.Obj is TLogQueueHandler) and (Listener.Obj is TLogQueueListener) then
    TLogQueueHandler(Result.Obj).Listener := TLogQueueListener(Listener.Obj);
end;

function IsQueueLike(V: TLogCfgValue): Boolean;
begin
  Result := (V.Kind = lcObject) and (V.Obj is TLogQueue);
end;

function TConfigurator.ConfigureHandler(Cfg: TLogCfgValue): TLogCfgValue;
var
  CopyKeys: TStringArray;
  CopyVals: TLogCfgValueArray;
  Formatter, Level, Filters, C, CName, Klass, Tn, Th, QSpec, LSpec,
    Listener, HL, H, Props: TLogCfgValue;
  Factory: TLogCfgCallable;
  IsQueue: Boolean;
  N: Integer;
  Hn: string;
  Names: TStringArray;
  Vals, HItems: TLogCfgValueArray;
  K: string;

  procedure Restore;
  var
    M: Integer;
  begin
    { config.update(config_copy) }
    for M := 0 to High(CopyKeys) do
      Cfg.SetKey(CopyKeys[M], CopyVals[M]);
  end;

  procedure CollectKwargs;
  var
    M: Integer;
  begin
    Names := nil;
    Vals := nil;
    for M := 0 to High(Cfg.Keys) do
    begin
      K := Cfg.Keys[M];
      if (K <> '.') and LogConfigValidIdent(K) then
      begin
        SetLength(Names, Length(Names) + 1);
        SetLength(Vals, Length(Vals) + 1);
        Names[High(Names)] := K;
        Vals[High(Vals)] := Item(Cfg, K);
      end;
    end;
  end;

  function Invoke: TLogCfgValue;
  begin
    if IsQueue then
      Result := ConfigureQueueHandler(Factory, Names, Vals)
    else
      Result := Factory.Call(nil, Names, Vals);
  end;

begin
  if Cfg.Kind <> lcDict then
    PyRaise('TypeError', PythonReprStr(Cfg.TypeName) +
      ' object is not iterable');
  { keep all, in case this handler has to be tried again }
  CopyKeys := Copy(Cfg.Keys);
  CopyVals := Copy(Cfg.Vals);
  Formatter := Pop(Cfg, 'formatter', LogCfgNone);
  if Formatter.Truthy then
  begin
    try
      { a name is needed }
      if Formatter.Kind <> lcStr then
        PyRaise('TypeError', 'unhashable type: ' +
          PythonReprStr(Formatter.TypeName));
      { the formatter was made in an earlier step }
      Formatter := Item(Item(Config, 'formatters'), Formatter.S);
    except
      on E: Exception do
        RaiseFrom('ValueError', 'Unable to set formatter ' + Formatter.Repr);
    end;
  end;
  { these are set after the handler exists }
  Level := Pop(Cfg, 'level', LogCfgNone);
  Filters := Pop(Cfg, 'filters', LogCfgNone);
  IsQueue := False;
  if Contains(Cfg, '()') then
  { a factory of the program }
  begin
    C := Pop(Cfg, '()', LogCfgNone);
    if not IsCallable(C) then
      C := Resolve(C);
    Factory := AsCallable(C);
  end
  else
  begin
    CName := Pop(Cfg, 'class', LogCfgNone);
    if IsCallable(CName) then
      Klass := CName
    else
      Klass := Resolve(CName);
    { these two kinds refer to other handlers }
    if IsSubclass(Klass, TLogMemoryHandler) then
    begin
      if Contains(Cfg, 'flushLevel') then
        { the level can be a name }
        Cfg.SetKey('flushLevel', LogCfgInt(LogCfgAsLevel(Item(Cfg, 'flushLevel'))));
      if Contains(Cfg, 'target') then
      begin
        Tn := nil;
        try
          Tn := Item(Cfg, 'target');
          if Tn.Kind <> lcStr then
            PyRaise('TypeError', 'unhashable type: ' +
              PythonReprStr(Tn.TypeName));
          { the target must exist already }
          Th := Item(Item(Config, 'handlers'), Tn.S);
          { still the plain settings, so it comes later in the order }
          if not ((Th.Kind = lcObject) and (Th.Obj is TLogHandler)) then
          begin
            Restore;
            PyRaise('TypeError', 'target not configured yet');
          end;
          Cfg.SetKey('target', Th);
        except
          on E: Exception do
            { the name itself could not be read }
            if Tn = nil then
              raise
            else
              RaiseFrom('ValueError', 'Unable to set target handler ' +
                Tn.Repr);
        end;
      end;
    end
    else if IsSubclass(Klass, TLogQueueHandler) then
    begin
      if Contains(Cfg, 'queue') then
      begin
        QSpec := Item(Cfg, 'queue');
        { the queue can be a name, a factory with settings or an object }
        if QSpec.Kind = lcStr then
        begin
          C := Resolve(QSpec);
          if not IsCallable(C) then
            PyRaise('TypeError', 'Invalid queue specifier ' + QSpec.Repr);
          Cfg.SetKey('queue', AsCallable(C).Call(nil, nil, nil));
        end
        else if QSpec.Kind = lcDict then
        begin
          if not QSpec.HasKey('()') then
            PyRaise('TypeError', 'Invalid queue specifier ' + QSpec.Repr);
          { work on a copy, as the values are taken out of it }
          H := LogCfgDict;
          H.Keys := Copy(QSpec.Keys);
          H.Vals := Copy(QSpec.Vals);
          Cfg.SetKey('queue', ConfigureCustom(H));
        end
        else if not IsQueueLike(QSpec) then
          PyRaise('TypeError', 'Invalid queue specifier ' + QSpec.Repr);
      end;
      if Contains(Cfg, 'listener') then
      begin
        LSpec := Item(Cfg, 'listener');
        { a class is given, so only look at its kind }
        if IsClassValue(LSpec) then
        begin
          if not TLogCfgCallable(LSpec.Obj).IsSubclassOf(TLogQueueListener) then
            PyRaise('TypeError', 'Invalid listener specifier ' + LSpec.Repr);
        end
        else
        begin
          Listener := nil;
          if LSpec.Kind = lcStr then
          begin
            Listener := Resolve(LSpec);
            if IsClassValue(Listener) and not
              TLogCfgCallable(Listener.Obj).IsSubclassOf(TLogQueueListener) then
              PyRaise('TypeError', 'Invalid listener specifier ' + LSpec.Repr);
          end
          else if LSpec.Kind = lcDict then
          begin
            if not LSpec.HasKey('()') then
              PyRaise('TypeError', 'Invalid listener specifier ' + LSpec.Repr);
            H := LogCfgDict;
            H.Keys := Copy(LSpec.Keys);
            H.Vals := Copy(LSpec.Vals);
            Listener := ConfigureCustom(H);
          end
          else
            PyRaise('TypeError', 'Invalid listener specifier ' + LSpec.Repr);
          if not IsCallable(Listener) then
            PyRaise('TypeError', 'Invalid listener specifier ' + LSpec.Repr);
          Cfg.SetKey('listener', Listener);
        end;
      end;
      if Contains(Cfg, 'handlers') then
      begin
        HItems := nil;
        Hn := '';
        try
          HL := Item(Cfg, 'handlers');
          if not (HL.Kind in [lcList, lcTuple]) then
            PyRaise('TypeError', PythonReprStr(HL.TypeName) +
              ' object is not iterable');
          for N := 0 to High(HL.Items) do
          { each name stands for a handler }
          begin
            H := ItemAt(HL, N);
            Hn := H.Repr;
            if H.Kind <> lcStr then
              PyRaise('TypeError', 'unhashable type: ' +
                PythonReprStr(H.TypeName));
            H := Item(Item(Config, 'handlers'), H.S);
            if not ((H.Kind = lcObject) and (H.Obj is TLogHandler)) then
            begin
              Restore;
              PyRaise('TypeError', 'Required handler ' + Hn +
                ' is not configured yet');
            end;
            { collect the objects in the same order }
            SetLength(HItems, Length(HItems) + 1);
            HItems[High(HItems)] := H;
          end;
        except
          on E: Exception do
            RaiseFrom('ValueError', 'Unable to set required handler ' + Hn);
        end;
        { the objects take the place of the names }
        Cfg.SetKey('handlers', LogCfgList(HItems));
      end;
    end;
    IsQueue := IsSubclass(Klass, TLogQueueHandler);
    Factory := AsCallable(Klass);
  end;
  { all that is left becomes arguments }
  CollectKwargs;
  try
    Result := Invoke;
  except
    on E: ELoggingError do
    begin
      { old handlers call this argument strm }
      if (E.PyType <> 'TypeError') or (Pos('''stream''', E.Message) = 0) then
        raise;
      for N := 0 to High(Names) do
        if Names[N] = 'stream' then
        begin
          { kwargs['strm'] = kwargs.pop('stream') }
          C := Vals[N];
          Delete(Names, N, 1);
          Delete(Vals, N, 1);
          SetLength(Names, Length(Names) + 1);
          SetLength(Vals, Length(Vals) + 1);
          Names[High(Names)] := 'strm';
          Vals[High(Vals)] := C;
          Break;
        end;
      Result := Invoke;
    end;
  end;
  if Formatter.Truthy then
  { now set what was put aside }
  begin
    if not ((Formatter.Kind = lcObject) and (Formatter.Obj is TLogFormatter)) then
      PyRaise('AttributeError', PythonReprStr(Formatter.TypeName) +
        ' object has no attribute ''format''');
    TLogHandler(Result.Obj).SetFormatter(TLogFormatter(Formatter.Obj));
  end;
  if Level.Kind <> lcNone then
    TLogHandler(Result.Obj).SetLevel(LogCfgAsLevel(Level));
  if Filters.Truthy then
    AddFilters(TLogHandler(Result.Obj), Filters);
  Props := Pop(Cfg, '.', LogCfgNone);
  if Props.Truthy then
    SetProps(Result, Props);
end;

procedure TConfigurator.AddHandlers(L: TLogLogger; Handlers: TLogCfgValue);
var
  N: Integer;
  H, Hv: TLogCfgValue;
begin
  if not (Handlers.Kind in [lcList, lcTuple]) then
    PyRaise('TypeError', PythonReprStr(Handlers.TypeName) +
      ' object is not iterable');
  for N := 0 to High(Handlers.Items) do
  begin
    H := ItemAt(Handlers, N);
    try
      if H.Kind <> lcStr then
        PyRaise('TypeError', 'unhashable type: ' + PythonReprStr(H.TypeName));
      Hv := Item(Item(Config, 'handlers'), H.S);
      if (Hv.Kind = lcObject) and (Hv.Obj is TLogHandler) then
        L.AddHandler(TLogHandler(Hv.Obj))
      else
        PyRaise('TypeError', 'cannot add a ' + Hv.TypeName + ' as a handler');
    except
      on E: Exception do
        RaiseFrom('ValueError', 'Unable to add handler ' + H.Repr);
    end;
  end;
end;

procedure TConfigurator.CommonLoggerConfig(L: TLogLogger; Cfg: TLogCfgValue;
  Incremental: Boolean);
var
  Level, Handlers, Filters: TLogCfgValue;
  Old: TLogHandlerArray;
  N: Integer;
begin
  Level := GetOr(Cfg, 'level', LogCfgNone);
  { without a level the old one stays }
  if Level.Kind <> lcNone then
    L.SetLevel(LogCfgAsLevel(Level));
  { a change on top of what is there leaves these alone }
  if not Incremental then
  begin
    Old := Copy(L.Handlers);
    for N := 0 to High(Old) do
      L.RemoveHandler(Old[N]);
    { the names of handlers }
    Handlers := GetOr(Cfg, 'handlers', LogCfgNone);
    if Handlers.Truthy then
      AddHandlers(L, Handlers);
    Filters := GetOr(Cfg, 'filters', LogCfgNone);
    if Filters.Truthy then
      AddFilters(L, Filters);
  end;
end;

procedure TConfigurator.ConfigureLogger(const Name: string; Cfg: TLogCfgValue;
  Incremental: Boolean);
var
  L: TLogLogger;
  Propagate: TLogCfgValue;
begin
  L := LogGetLogger(Name);
  CommonLoggerConfig(L, Cfg, Incremental);
  { it may have been switched off by an earlier configuration }
  L.Disabled := False;
  Propagate := GetOr(Cfg, 'propagate', LogCfgNone);
  { only when it is given }
  if Propagate.Kind <> lcNone then
    L.Propagate := Propagate.Truthy;
end;

procedure TConfigurator.ConfigureRoot(Cfg: TLogCfgValue; Incremental: Boolean);
begin
  CommonLoggerConfig(LogGetLogger(''), Cfg, Incremental);
end;

procedure SortStrings(var A: TStringArray);
var
  I, J: Integer;
  T: string;
begin
  { few names, so a simple way is enough }
  for I := 1 to High(A) do
  begin
    T := A[I];
    J := I - 1;
    while (J >= 0) and (CompareStr(A[J], T) > 0) do
    begin
      A[J + 1] := A[J];
      Dec(J);
    end;
    A[J + 1] := T;
  end;
end;

procedure RemoveAt(var A: TStringArray; Idx: Integer);
begin
  Delete(A, Idx, 1);
end;

procedure AppendStr(var A: TStringArray; const S: string);
begin
  SetLength(A, Length(A) + 1);
  A[High(A)] := S;
end;

function LoggerDictObj(const Name: string): TObject;
var
  M: TLogManager;
  N: Integer;
begin
  M := LogManager;
  for N := 0 to High(M.LoggerDictNames) do
    if M.LoggerDictNames[N] = Name then
      Exit(M.LoggerDictObjs[N]);
  Result := nil;
end;

{ _handle_existing_loggers }
procedure HandleExistingLoggers(const Existing, ChildLoggers: TStringArray;
  DisableExisting: Boolean);
var
  N: Integer;
  O: TObject;
  L: TLogLogger;
  Old: TLogHandlerArray;
  M: Integer;
begin
  for N := 0 to High(Existing) do
  begin
    O := LoggerDictObj(Existing[N]);
    { it hangs below a logger that is configured, so it stays in use }
    if FindIn(ChildLoggers, Existing[N]) >= 0 then
    begin
      if O is TLogLogger then
      begin
        L := TLogLogger(O);
        { all goes up to the parent from now on }
        L.SetLevel(LOG_NOTSET);
        Old := Copy(L.Handlers);
        for M := 0 to High(Old) do
          L.RemoveHandler(Old[M]);
        L.Propagate := True;
      end;
    end
    else if O is TLogLogger then
      { loggers that the configuration does not name }
      TLogLogger(O).Disabled := DisableExisting;
  end;
end;

{ the existing.index(name) / child_loggers / existing.remove(name) step }
procedure NoteChildren(var Existing, ChildLoggers: TStringArray;
  const Name: string);
var
  I: Integer;
  Prefixed: string;
begin
  I := FindIn(Existing, Name);
  { this logger is new }
  if I < 0 then
    Exit;
  { the names are sorted, so the children come after it }
  Inc(I);
  Prefixed := Name + '.';
  while I < Length(Existing) do
  begin
    { all names below this one }
    if Copy(Existing[I], 1, Length(Prefixed)) = Prefixed then
      AppendStr(ChildLoggers, Existing[I]);
    Inc(I);
  end;
  { it is handled now, so it is no longer in the list }
  RemoveAt(Existing, FindIn(Existing, Name));
end;

procedure TConfigurator.Configure;
var
  Cfg, Ver, Inc, Handlers, HCfg, Level, Loggers, Root, Formatters, Filters,
    V, DisableV: TLogCfgValue;
  Incremental, DisableExisting: Boolean;
  N: Integer;
  Name: string;
  H: TLogHandler;
  Names, Deferred, Existing, ChildLoggers: TStringArray;
begin
  Cfg := Config;
  if not Contains(Cfg, 'version') then
    PyRaise('ValueError', 'dictionary doesn''t specify a version');
  Ver := Item(Cfg, 'version');
  { 1, 1.0 and True are all equal to 1 }
  if not (((Ver.Kind = lcInt) and (Ver.I = 1)) or
    ((Ver.Kind = lcBool) and Ver.B) or
    ((Ver.Kind = lcFloat) and (Ver.F = 1))) then
    PyRaise('ValueError', 'Unsupported version: ' +
      PythonStrOf(LogCfgToJson(Ver)));
  Inc := Pop(Cfg, 'incremental', LogCfgBool(False));
  Incremental := Inc.Truthy;
  { only levels and the like may change in this mode }
  if Incremental then
  begin
    Handlers := GetOr(Cfg, 'handlers', LogCfgDict);
    Names := Copy(Handlers.Keys);
    for N := 0 to High(Names) do
    begin
      Name := Names[N];
      { the handler must be there already }
      H := LogGetHandlerByName(Name);
      if H = nil then
        PyRaise('ValueError', 'No handler found with name ' +
          PythonReprStr(Name));
      try
        HCfg := Item(Handlers, Name);
        Level := GetOr(HCfg, 'level', LogCfgNone);
        if Level.Truthy then
          H.SetLevel(LogCfgAsLevel(Level));
      except
        on E: Exception do
          RaiseFrom('ValueError', 'Unable to configure handler ' +
            PythonReprStr(Name));
      end;
    end;
    Loggers := GetOr(Cfg, 'loggers', LogCfgDict);
    Names := Copy(Loggers.Keys);
    for N := 0 to High(Names) do
      try
        ConfigureLogger(Names[N], Item(Loggers, Names[N]), True);
      except
        on E: Exception do
          RaiseFrom('ValueError', 'Unable to configure logger ' +
            PythonReprStr(Names[N]));
      end;
    Root := GetOr(Cfg, 'root', LogCfgNone);
    if Root.Truthy then
      try
        ConfigureRoot(Root, True);
      except
        on E: Exception do
          RaiseFrom('ValueError', 'Unable to configure root logger');
      end;
  end
  else
  begin
    { without a word, old loggers are switched off }
    DisableV := Pop(Cfg, 'disable_existing_loggers', LogCfgBool(True));
    DisableExisting := DisableV.Truthy;
    { all handlers of the time before are closed }
    LogClearExistingHandlers;
    { the order matters: each step uses the results of the one before }
    Formatters := GetOr(Cfg, 'formatters', LogCfgDict);
    Names := Copy(Formatters.Keys);
    for N := 0 to High(Names) do
      try
        V := ConfigureFormatter(Item(Formatters, Names[N]));
        Formatters.SetKey(Names[N], V);
      except
        on E: Exception do
          RaiseFrom('ValueError', 'Unable to configure formatter ' +
            PythonReprStr(Names[N]));
      end;
    Filters := GetOr(Cfg, 'filters', LogCfgDict);
    Names := Copy(Filters.Keys);
    for N := 0 to High(Names) do
      try
        V := ConfigureFilter(Item(Filters, Names[N]));
        Filters.SetKey(Names[N], V);
      except
        on E: Exception do
          RaiseFrom('ValueError', 'Unable to configure filter ' +
            PythonReprStr(Names[N]));
      end;
    Handlers := GetOr(Cfg, 'handlers', LogCfgDict);
    Names := Copy(Handlers.Keys);
    { in a fixed order, as in Python }
    SortStrings(Names);
    Deferred := nil;
    for N := 0 to High(Names) do
      try
        V := ConfigureHandler(Item(Handlers, Names[N]));
        { the name it has in the configuration }
        TLogHandler(V.Obj).Name := Names[N];
        Handlers.SetKey(Names[N], V);
      except
        on E: Exception do
          { it needs a handler that comes later, so try it again at the end }
          if Pos(' not configured yet', CauseText(E)) > 0 then
            AppendStr(Deferred, Names[N])
          else
            RaiseFrom('ValueError', 'Unable to configure handler ' +
              PythonReprStr(Names[N]));
      end;
    { now all others are there }
    for N := 0 to High(Deferred) do
      try
        V := ConfigureHandler(Item(Handlers, Deferred[N]));
        TLogHandler(V.Obj).Name := Deferred[N];
        Handlers.SetKey(Deferred[N], V);
      except
        on E: Exception do
          RaiseFrom('ValueError', 'Unable to configure handler ' +
            PythonReprStr(Deferred[N]));
      end;
    { the loggers that exist before this configuration }
    Existing := Copy(LogManager.LoggerDictNames);
    SortStrings(Existing);
    ChildLoggers := nil;
    Loggers := GetOr(Cfg, 'loggers', LogCfgDict);
    Names := Copy(Loggers.Keys);
    for N := 0 to High(Names) do
    begin
      { look which of them it covers }
      NoteChildren(Existing, ChildLoggers, Names[N]);
      try
        ConfigureLogger(Names[N], Item(Loggers, Names[N]));
      except
        on E: Exception do
          RaiseFrom('ValueError', 'Unable to configure logger ' +
            PythonReprStr(Names[N]));
      end;
    end;
    HandleExistingLoggers(Existing, ChildLoggers, DisableExisting);
    { the root comes last }
    Root := GetOr(Cfg, 'root', LogCfgNone);
    if Root.Truthy then
      try
        ConfigureRoot(Root);
      except
        on E: Exception do
          RaiseFrom('ValueError', 'Unable to configure root logger');
      end;
  end;
end;

{ configured objects go to Logging, which frees them at finalization }
procedure OwnObjects(Mark: Integer);
var
  N: Integer;
  O: TObject;
begin
  for N := Mark to FPoolCount - 1 do
    if FPool[N].Kind = lcObject then
    begin
      O := FPool[N].Obj;
      if (O is TLogFormatter) or (O is TLogFilter) or (O is TLogHandler) or
        (O is TLogQueue) or (O is TLogQueueListener) then
      begin
        { it is freed at the end of the program from now on }
        LogOwn(O);
        FPool[N].Obj := nil;
        { the same object may be wrapped twice }
      end;
    end;
end;

procedure LogDictConfig(Config: TLogCfgValue);
var
  C: TConfigurator;
  Mark: Integer;
begin
  LogConfigAcquire;
  try
    { all nodes from here on belong to this configuration }
    Mark := PoolMark;
    C := TConfigurator.Create;
    try
      C.Config := Config;
      try
        C.Configure;
      finally
        { also after an error, as some objects are made already }
        OwnObjects(Mark);
      end;
    finally
      C.Free;
    end;
  finally
    LogConfigRelease;
  end;
end;

procedure LogDictConfig(const Config: TJsonValue);
var
  Mark: Integer;
begin
  LogConfigAcquire;
  try
    Mark := PoolMark;
    try
      LogDictConfig(LogCfgFromJson(Config));
    finally
      { the tree itself is not needed any more }
      PoolRelease(Mark);
    end;
  finally
    LogConfigRelease;
  end;
end;

{ ---- fileConfig ---- }

{ eval(expr, vars(logging)) for the literal-and-name subset }
type
  TEvaluator = class
  public
    S: string;
    P: Integer;
    procedure SkipWs;
    function Peek: Char;
    procedure Expect(C: Char);
    function ParseExpr: TLogCfgValue;       { allows a bare tuple }
    function ParseSingle: TLogCfgValue;
    function ParseAtom: TLogCfgValue;
    function ParseString: TLogCfgValue;
    function ParseNumber(Neg: Boolean): TLogCfgValue;
    function ParseName: TLogCfgValue;
    procedure SyntaxError;
  end;

procedure TEvaluator.SyntaxError;
begin
  PyRaise('SyntaxError', 'invalid syntax');
end;

procedure TEvaluator.SkipWs;
begin
  while (P <= Length(S)) and (S[P] in [' ', #9, #10, #13]) do
    Inc(P);
end;

function TEvaluator.Peek: Char;
begin
  { white space never matters between two parts }
  SkipWs;
  if P <= Length(S) then
    Result := S[P]
  else
    Result := #0;
end;

procedure TEvaluator.Expect(C: Char);
begin
  if Peek <> C then
    SyntaxError;
  Inc(P);
end;

function TEvaluator.ParseExpr: TLogCfgValue;
var
  Items: TLogCfgValueArray;
begin
  Result := ParseSingle;
  { a comma makes it a tuple }
  if Peek = ',' then
  begin
    Items := nil;
    SetLength(Items, 1);
    Items[0] := Result;
    while Peek = ',' do
    begin
      Inc(P);
      { a comma at the end is allowed }
      if Peek in [#0, ')', ']', '}'] then
        Break;
      SetLength(Items, Length(Items) + 1);
      Items[High(Items)] := ParseSingle;
    end;
    Result := LogCfgTuple(Items);
  end;
end;

function TEvaluator.ParseSingle: TLogCfgValue;
var
  C: Char;
  V: TLogCfgValue;
begin
  C := Peek;
  { a sign stands before the value }
  if C = '-' then
  begin
    Inc(P);
    V := ParseSingle();
    case V.Kind of
      lcInt: Result := LogCfgInt(-V.I);
      lcFloat: Result := LogCfgFloat(-V.F);
      { True counts as 1 }
      lcBool: Result := LogCfgInt(-Ord(V.B));
    else
      Result := nil;
      PyRaise('TypeError', 'bad operand type for unary -: ' +
        PythonReprStr(V.TypeName));
    end;
  end
  else if C = '+' then
  begin
    Inc(P);
    Result := ParseSingle();
  end
  else
    Result := ParseAtom;
end;

function TEvaluator.ParseAtom: TLogCfgValue;
var
  C: Char;
  Items: TLogCfgValueArray;
  K, V: TLogCfgValue;
begin
  C := Peek;
  case C of
    '(':
      begin
        Inc(P);
        { empty parentheses are the empty tuple }
        if Peek = ')' then
        begin
          Inc(P);
          Exit(LogCfgTuple([]));
        end;
        Result := ParseSingle;
        { without a comma the parentheses mean nothing }
        if Peek = ',' then
        begin
          Items := nil;
          SetLength(Items, 1);
          Items[0] := Result;
          while Peek = ',' do
          begin
            Inc(P);
            if Peek = ')' then
              Break;
            SetLength(Items, Length(Items) + 1);
            Items[High(Items)] := ParseSingle;
          end;
          Result := LogCfgTuple(Items);
        end;
        Expect(')');
      end;
    '[':
      begin
        Inc(P);
        Items := nil;
        while Peek <> ']' do
        begin
          SetLength(Items, Length(Items) + 1);
          Items[High(Items)] := ParseSingle;
          { a comma, or the end }
          if Peek = ',' then
            Inc(P)
          else if Peek <> ']' then
            SyntaxError;
        end;
        Inc(P);
        Result := LogCfgList(Items);
      end;
    '{':
      begin
        Inc(P);
        Result := LogCfgDict;
        while Peek <> '}' do
        begin
          K := ParseSingle;
          Expect(':');
          V := ParseSingle;
          if K.Kind <> lcStr then
            PyRaise('TypeError', 'only str keys are supported here');
          Result.SetKey(K.S, V);
          if Peek = ',' then
            Inc(P)
          else if Peek <> '}' then
            SyntaxError;
        end;
        Inc(P);
      end;
    '''', '"':
      Result := ParseString;
    '0'..'9', '.':
      Result := ParseNumber(False);
    'A'..'Z', 'a'..'z', '_':
      Result := ParseName;
  else
    SyntaxError;
    Result := nil;
  end;
end;

{ the UTF-8 bytes of a code point. A surrogate gives three bytes, as it does
  elsewhere in these units }
function Utf8OfCp(Cp: LongInt): string;
begin
  if Cp < $80 then
    Result := Chr(Cp)
  else if Cp < $800 then
    Result := Chr($C0 or (Cp shr 6)) + Chr($80 or (Cp and $3F))
  else if Cp < $10000 then
    Result := Chr($E0 or (Cp shr 12)) + Chr($80 or ((Cp shr 6) and $3F)) +
      Chr($80 or (Cp and $3F))
  else
    Result := Chr($F0 or (Cp shr 18)) + Chr($80 or ((Cp shr 12) and $3F)) +
      Chr($80 or ((Cp shr 6) and $3F)) + Chr($80 or (Cp and $3F));
end;

function TEvaluator.ParseString: TLogCfgValue;
var
  Q, C: Char;
  R, Hex: string;
  Cp: LongInt;
  Len: Integer;
begin
  Q := S[P];
  Inc(P);
  R := '';
  while True do
  begin
    if P > Length(S) then
      PyRaise('SyntaxError', 'unterminated string literal');
    C := S[P];
    { the same quote ends the text }
    if C = Q then
    begin
      Inc(P);
      Break;
    end;
    if C = '\' then
    begin
      Inc(P);
      if P > Length(S) then
        PyRaise('SyntaxError', 'unterminated string literal');
      C := S[P];
      { the letter after the backslash }
      Inc(P);
      case C of
        'n': R := R + #10;
        't': R := R + #9;
        'r': R := R + #13;
        '0': R := R + #0;
        '\', '''', '"': R := R + C;
        'x', 'u', 'U':
          begin
            { how many hex digits follow }
            case C of
              'x': Len := 2;
              'u': Len := 4;
            else
              Len := 8;
            end;
            Hex := Copy(S, P, Len);
            Inc(P, Len);
            Cp := StrToIntDef('$' + Hex, -1);
            { there is no character beyond U+10FFFF }
            if (Length(Hex) <> Len) or (Cp < 0) or (Cp > $10FFFF) then
              PyRaise('SyntaxError', 'invalid escape sequence');
            R := R + Utf8OfCp(Cp);
          end;
      else
        { an unknown escape stays as it is }
        R := R + '\' + C;
      end;
    end
    else
    begin
      R := R + C;
      Inc(P);
    end;
  end;
  Result := LogCfgStr(R);
  { adjacent literals concatenate }
  if Peek in ['''', '"'] then
    Result := LogCfgStr(R + ParseString().S);
end;

function TEvaluator.ParseNumber(Neg: Boolean): TLogCfgValue;
var
  Start: Integer;
  T: string;
  IsFloat: Boolean;
  FV: Double;
  IV: Int64;
begin
  Start := P;
  IsFloat := False;
  while (P <= Length(S)) and (S[P] in ['0'..'9', '_', '.', 'e', 'E']) do
  begin
    { a point or an exponent makes it a float }
    if S[P] in ['.', 'e', 'E'] then
      IsFloat := True;
    if (S[P] in ['e', 'E']) and (P < Length(S)) and (S[P + 1] in ['+', '-']) then
      Inc(P);
    Inc(P);
  end;
  { underscores between digits mean nothing }
  T := StringReplace(Copy(S, Start, P - Start), '_', '', [rfReplaceAll]);
  if IsFloat then
  begin
    if not TryStrToFloat(T, FV, InvariantFloatSettings) then
      SyntaxError;
    Result := LogCfgFloat(FV);
  end
  else
  begin
    if not TryStrToInt64(T, IV) then
      SyntaxError;
    Result := LogCfgInt(IV);
  end;
end;

function TEvaluator.ParseName: TLogCfgValue;
var
  Start, N: Integer;
  Name, Used: string;
  Nx: TLogCfgValue;
begin
  Start := P;
  while (P <= Length(S)) and (S[P] in ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
    Inc(P);
  Name := Copy(S, Start, P - Start);
  { these three are values, not names }
  if Name = 'True' then
    Result := LogCfgBool(True)
  else if Name = 'False' then
    Result := LogCfgBool(False)
  else if Name = 'None' then
    Result := LogCfgNone
  else
  begin
    { vars(logging): logging's attributes, its imported submodules and
      sys }
    Result := nil;
    N := FindIn(FAttrNames, 'logging.' + Name);
    if N >= 0 then
      Result := FAttrs[N]
    else if ModuleOf('logging.' + Name) <> nil then
      Result := ModuleOf('logging.' + Name)
    else if Name = 'sys' then
      Result := ModuleOf('sys');
    if Result = nil then
      PyRaise('NameError', 'name ' + PythonReprStr(Name) + ' is not defined');
    Used := '';
    { needed to look up what is in the module }
    if IsModuleValue(Result) then
      Used := TLogCfgModule(Result.Obj).Name;
    { one part after the other }
    while Peek = '.' do
    begin
      Inc(P);
      SkipWs;
      Start := P;
      while (P <= Length(S)) and (S[P] in ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
        Inc(P);
      Name := Copy(S, Start, P - Start);
      if Name = '' then
        SyntaxError;
      Nx := nil;
      if Used <> '' then
        Nx := GetAttrOf(Result, Used, Name);
      if Nx = nil then
        PyRaise('AttributeError', AttrError(Result, Name));
      Result := Nx;
      if IsModuleValue(Result) then
        Used := TLogCfgModule(Result.Obj).Name
      else
        Used := '';
    end;
  end;
end;

function EvalLogging(const Expr: string): TLogCfgValue;
var
  E: TEvaluator;
begin
  E := TEvaluator.Create;
  try
    E.S := Expr;
    E.P := 1;
    { nothing in it at all }
    if E.Peek = #0 then
      PyRaise('SyntaxError', 'invalid syntax');
    Result := E.ParseExpr;
    { something is left over }
    if E.Peek <> #0 then
      E.SyntaxError;
  finally
    E.Free;
  end;
end;

function SplitStrip(const S: string): TStringArray;
var
  N: Integer;
begin
  Result := S.Split([',']);
  for N := 0 to High(Result) do
    Result[N] := Trim(Result[N]);
end;

{ cp[section] }
procedure NeedSection(Cp: TConfigParser; const Sect: string);
begin
  { this section always exists }
  if (Sect <> 'DEFAULT') and not Cp.HasSection(Sect) then
    raise KeyErr(Sect);
end;

{ cp[section][option] }
function SectItem(Cp: TConfigParser; const Sect, Opt: string): string;
begin
  NeedSection(Cp, Sect);
  if not Cp.HasOption(Sect, Opt) then
    raise KeyErr(Opt);
  Result := Cp.Get(Sect, Opt);
end;

{ cp[section].get(option, fallback) }
function SectGet(Cp: TConfigParser; const Sect, Opt, Fallback: string): string;
begin
  NeedSection(Cp, Sect);
  if not Cp.HasOption(Sect, Opt) then
    Exit(Fallback);
  Result := Cp.Get(Sect, Opt);
end;

function KwPart(V: TLogCfgValue; out Names: TStringArray;
  out Vals: TLogCfgValueArray): Boolean;
begin
  Names := nil;
  Vals := nil;
  if V.Kind <> lcDict then
    PyRaise('TypeError', 'argument after ** must be a mapping, not ' +
      V.TypeName);
  Names := Copy(V.Keys);
  Vals := Copy(V.Vals);
  Result := True;
end;

function PosPart(V: TLogCfgValue): TLogCfgValueArray;
begin
  if not (V.Kind in [lcList, lcTuple]) then
    PyRaise('TypeError', 'Value after * must be an iterable, not ' +
      V.TypeName);
  Result := Copy(V.Items);
end;

procedure CreateFormatters(Cp: TConfigParser; out FNames: TStringArray;
  out FObjs: TLogCfgValueArray);
var
  FList, Fs, Dfs, Stl, Defaults, ClassName: string;
  Forms: TStringArray;
  N: Integer;
  C, DefV, FmtV, DfsV: TLogCfgValue;
  KN: TStringArray;
  KV: TLogCfgValueArray;
  Sect: string;
  HasFs, HasDfs, HasDefaults: Boolean;
begin
  FNames := nil;
  FObjs := nil;
  FList := SectItem(Cp, 'formatters', 'keys');
  { an empty list is allowed }
  if FList = '' then
    Exit;
  Forms := SplitStrip(FList);
  for N := 0 to High(Forms) do
  begin
    { the section of this formatter }
    Sect := 'formatter_' + Forms[N];
    HasFs := Cp.HasSection(Sect) and Cp.HasOption(Sect, 'format');
    { raw, as the percent signs belong to the format }
    if HasFs then
      Fs := Cp.GetRaw(Sect, 'format');
    HasDfs := Cp.HasSection(Sect) and Cp.HasOption(Sect, 'datefmt');
    if HasDfs then
      Dfs := Cp.GetRaw(Sect, 'datefmt');
    Stl := '%';
    if Cp.HasSection(Sect) and Cp.HasOption(Sect, 'style') then
      Stl := Cp.GetRaw(Sect, 'style');
    HasDefaults := Cp.HasSection(Sect) and Cp.HasOption(Sect, 'defaults');
    if HasDefaults then
      Defaults := Cp.GetRaw(Sect, 'defaults');
    C := ResolvePlain(LogCfgStr('logging.Formatter'));
    { a class of the program can take the place }
    ClassName := SectGet(Cp, Sect, 'class', '');
    if ClassName <> '' then
      C := ResolvePlain(LogCfgStr(ClassName));
    if HasFs then
      FmtV := LogCfgStr(Fs)
    else
      { no value and an empty text are different here }
      FmtV := LogCfgNone;
    if HasDfs then
      DfsV := LogCfgStr(Dfs)
    else
      DfsV := LogCfgNone;
    KN := nil;
    KV := nil;
    if HasDefaults then
    begin
      { this value is a Python expression }
      DefV := EvalLogging(Defaults);
      SetLength(KN, 1);
      SetLength(KV, 1);
      KN[0] := 'defaults';
      KV[0] := DefV;
    end;
    SetLength(FNames, Length(FNames) + 1);
    SetLength(FObjs, Length(FObjs) + 1);
    FNames[High(FNames)] := Forms[N];
    FObjs[High(FObjs)] := AsCallable(C).Call([FmtV, DfsV, LogCfgStr(Stl)],
      KN, KV);
  end;
end;

procedure InstallHandlers(Cp: TConfigParser; const FNames: TStringArray;
  const FObjs: TLogCfgValueArray; out HNames: TStringArray;
  out HObjs: TLogCfgValueArray);
var
  HList, Sect, KlassS, Fmt, ArgsS, KwS, Target: string;
  Hands, FixTargets: TStringArray;
  Fixups: array of TLogHandler;
  N, M: Integer;
  Klass, ArgsV, KwV, HV: TLogCfgValue;
  H: TLogHandler;
  KN: TStringArray;
  KV: TLogCfgValueArray;
begin
  HNames := nil;
  HObjs := nil;
  HList := SectItem(Cp, 'handlers', 'keys');
  { an empty list is allowed }
  if HList = '' then
    Exit;
  Hands := SplitStrip(HList);
  Fixups := nil;
  FixTargets := nil;
  for N := 0 to High(Hands) do
  begin
    Sect := 'handler_' + Hands[N];
    NeedSection(Cp, Sect);
    KlassS := SectItem(Cp, Sect, 'class');
    Fmt := SectGet(Cp, Sect, 'formatter', '');
    try
      { first a name inside of the module logging }
      Klass := EvalLogging(KlassS);
    except
      on E: ELoggingError do
        { else a full name with dots }
        if (E.PyType = 'AttributeError') or (E.PyType = 'NameError') then
          Klass := ResolvePlain(LogCfgStr(KlassS))
        else
          raise;
    end;
    { the arguments are a tuple, written as in Python }
    ArgsS := SectGet(Cp, Sect, 'args', '()');
    ArgsV := EvalLogging(ArgsS);
    KwS := SectGet(Cp, Sect, 'kwargs', '{}');
    KwV := EvalLogging(KwS);
    KwPart(KwV, KN, KV);
    HV := AsCallable(Klass).Call(PosPart(ArgsV), KN, KV);
    if not (HV.Obj is TLogHandler) then
      PyRaise('AttributeError', PythonReprStr(HV.TypeName) +
        ' object has no attribute ''name''');
    H := TLogHandler(HV.Obj);
    { the name in the file }
    H.Name := Hands[N];
    if Cp.HasOption(Sect, 'level') then
      H.SetLevel(Cp.Get(Sect, 'level'));
    if Fmt <> '' then
    begin
      { the formatter must be one of the list }
      M := FindIn(FNames, Fmt);
      if M < 0 then
        raise KeyErr(Fmt);
      H.SetFormatter(TLogFormatter(FObjs[M].Obj));
    end;
    if IsSubclass(Klass, TLogMemoryHandler) then
    begin
      { the target may stand later in the file, so note it }
      Target := SectGet(Cp, Sect, 'target', '');
      if Target <> '' then
      begin
        SetLength(Fixups, Length(Fixups) + 1);
        Fixups[High(Fixups)] := H;
        AppendStr(FixTargets, Target);
      end;
    end;
    M := FindIn(HNames, Hands[N]);
    { the same name twice: the later one counts }
    if M >= 0 then
      HObjs[M] := HV
    else
    begin
      AppendStr(HNames, Hands[N]);
      SetLength(HObjs, Length(HObjs) + 1);
      HObjs[High(HObjs)] := HV;
    end;
  end;
  { now all handlers are there }
  for N := 0 to High(Fixups) do
  begin
    M := FindIn(HNames, FixTargets[N]);
    if M < 0 then
      raise KeyErr(FixTargets[N]);
    TLogMemoryHandler(Fixups[N]).SetTarget(TLogHandler(HObjs[M].Obj));
  end;
end;

function HandlerFor(const HNames: TStringArray; const HObjs: TLogCfgValueArray;
  const Name: string): TLogHandler;
var
  M: Integer;
begin
  M := FindIn(HNames, Name);
  if M < 0 then
    raise KeyErr(Name);
  Result := TLogHandler(HObjs[M].Obj);
end;

procedure InstallLoggers(Cp: TConfigParser; const HNames: TStringArray;
  const HObjs: TLogCfgValueArray; DisableExisting: Boolean);
var
  LList, Hands, Existing, ChildLoggers: TStringArray;
  Sect, Qn, HList: string;
  Root, L: TLogLogger;
  Old: TLogHandlerArray;
  N, M, Propagate: Integer;
begin
  LList := SplitStrip(SectItem(Cp, 'loggers', 'keys'));
  { the root must be in the list }
  M := FindIn(LList, 'root');
  if M < 0 then
    PyRaise('ValueError', 'list.remove(x): x not in list');
  RemoveAt(LList, M);
  Sect := 'logger_root';
  NeedSection(Cp, Sect);
  Root := LogRoot;
  if Cp.HasOption(Sect, 'level') then
    Root.SetLevel(Cp.Get(Sect, 'level'));
  { take away what it had before }
  Old := Copy(Root.Handlers);
  for N := 0 to High(Old) do
    Root.RemoveHandler(Old[N]);
  { it may be empty, but it must be there }
  HList := SectItem(Cp, Sect, 'handlers');
  if HList <> '' then
  begin
    Hands := SplitStrip(HList);
    for N := 0 to High(Hands) do
      Root.AddHandler(HandlerFor(HNames, HObjs, Hands[N]));
  end;
  Existing := Copy(LogManager.LoggerDictNames);
  SortStrings(Existing);
  ChildLoggers := nil;
  { all the others, in the order of the file }
  for N := 0 to High(LList) do
  begin
    Sect := 'logger_' + LList[N];
    { the name in the program can differ from the one in the file }
    Qn := SectItem(Cp, Sect, 'qualname');
    if Cp.HasOption(Sect, 'propagate') then
      Propagate := Cp.GetInt(Sect, 'propagate')
    else
      Propagate := 1;
    L := LogGetLogger(Qn);
    NoteChildren(Existing, ChildLoggers, Qn);
    if Cp.HasOption(Sect, 'level') then
      L.SetLevel(Cp.Get(Sect, 'level'));
    Old := Copy(L.Handlers);
    for M := 0 to High(Old) do
      L.RemoveHandler(Old[M]);
    { also hand messages on to the parent, or not }
    L.Propagate := Propagate <> 0;
    L.Disabled := False;
    HList := SectItem(Cp, Sect, 'handlers');
    if HList <> '' then
    begin
      Hands := SplitStrip(HList);
      for M := 0 to High(Hands) do
        L.AddHandler(HandlerFor(HNames, HObjs, Hands[M]));
    end;
  end;
  { the loggers that the file does not name }
  HandleExistingLoggers(Existing, ChildLoggers, DisableExisting);
end;

function FileSizeOf(const Path: string): Int64;
var
  F: TFileStream;
begin
  F := TFileStream.Create(Path, fmOpenRead or fmShareDenyNone);
  try
    Result := F.Size;
  finally
    F.Free;
  end;
end;

{ Source is the text of an open file, or the name of a file. Shown is what
  Python shows of it in a message. }
procedure ApplyFileConfig(const Source, Shown: string; IsText: Boolean;
  const DefaultNames, DefaultValues: TStringArray;
  DisableExistingLoggers: Boolean);
var
  Cp: TConfigParser;
  Mark: Integer;
  FNames, HNames: TStringArray;
  FObjs, HObjs: TLogCfgValueArray;
  Names: TStringArray;
begin
  Mark := PoolMark;
  Cp := TConfigParser.Create;
  try
    try
      try
        if DefaultNames <> nil then
          { values that can be used in all sections }
          Cp.ReadDictSection('DEFAULT', DefaultNames, DefaultValues);
        if IsText then
          Cp.ReadString(Source, '<???>')
        else
        begin
          SetLength(Names, 1);
          Names[0] := Source;
          Cp.ReadFiles(Names);
        end;
      except
        on E: EParsingError do
          PyRaise('RuntimeError', Shown + ' is invalid: ' + E.Message);
      end;
      try
        { read these before the old handlers are closed }
        CreateFormatters(Cp, FNames, FObjs);
        LogClearExistingHandlers;
        InstallHandlers(Cp, FNames, FObjs, HNames, HObjs);
        InstallLoggers(Cp, HNames, HObjs, DisableExistingLoggers);
      finally
        OwnObjects(Mark);
      end;
    except
      on E: EPyError do
        { the exceptions of configparser keep their Python names }
        PyRaise(E.PyName, E.Message);
    end;
  finally
    Cp.Free;
    PoolRelease(Mark);
  end;
end;

procedure LogFileConfig(const FName: string; const DefaultNames,
  DefaultValues: TStringArray; DisableExistingLoggers: Boolean;
  const Encoding: string);
begin
  { tell these two apart from a file with mistakes }
  if not FileExists(FName) then
    PyRaise('FileNotFoundError', FName + ' doesn''t exist')
  else if FileSizeOf(FName) = 0 then
    PyRaise('RuntimeError', FName + ' is an empty file');
  LogConfigAcquire;
  try
    ApplyFileConfig(FName, FName, False, DefaultNames, DefaultValues,
      DisableExistingLoggers);
  finally
    LogConfigRelease;
  end;
end;

procedure LogFileConfigText(const Text: string; const DefaultNames,
  DefaultValues: TStringArray; DisableExistingLoggers: Boolean);
begin
  LogConfigAcquire;
  try
    { without the address that Python shows }
    ApplyFileConfig(Text, '<_io.StringIO object>', True, DefaultNames,
      DefaultValues, DisableExistingLoggers);
  finally
    LogConfigRelease;
  end;
end;

procedure LogFileConfig(const FName: string; DisableExistingLoggers: Boolean);
begin
  LogFileConfig(FName, nil, nil, DisableExistingLoggers);
end;

{ ---- the built-in registry ---- }

function ArgStr(V: TLogCfgValue; const Default: string): string;
begin
  { nil means not given, and None is a value of its own }
  if (V = nil) or (V.Kind = lcNone) then
    Result := Default
  else if V.Kind = lcStr then
    Result := V.S
  else
  begin
    PyRaise('TypeError', 'expected str, bytes or os.PathLike object, not ' +
      V.TypeName);
    Result := '';
  end;
end;

function ArgInt(V: TLogCfgValue; Default: Int64): Int64;
begin
  if V = nil then
    Result := Default
  { True and False count as 1 and 0 }
  else if V.Kind = lcInt then
    Result := V.I
  else if V.Kind = lcBool then
    Result := Ord(V.B)
  else
  begin
    PyRaise('TypeError', '''' + V.TypeName +
      ''' object cannot be interpreted as an integer');
    Result := 0;
  end;
end;

function ArgBool(V: TLogCfgValue; Default: Boolean): Boolean;
begin
  if V = nil then
    Result := Default
  else
    Result := V.Truthy;
end;

function ArgLevel(V: TLogCfgValue; Default: Integer): Integer;
begin
  if V = nil then
    Result := Default
  else
    Result := LogCfgAsLevel(V);
end;

function MakeFormatter(const A, Extra: TLogCfgValueArray): TLogCfgValue;
var
  Fmt, DFmt, Style: string;
  Validate: Boolean;
  DNames: TStringArray;
  DVals: array of TLogValue;
  N: Integer;
  F: TLogFormatter;
begin
  Fmt := ArgStr(A[0], '');
  DFmt := ArgStr(A[1], '');
  { the character for the style }
  if A[2] = nil then
    Style := '%'
  else if A[2].Kind = lcStr then
    Style := A[2].S
  else
    { anything else leads to the error below }
    Style := '?';
  if (Style <> '%') and (Style <> '{') and (Style <> '$') then
    PyRaise('ValueError', 'Style must be one of: %,{,$');
  Validate := ArgBool(A[3], True);
  if (A[4] <> nil) and (A[4].Kind = lcDict) then
  begin
    { the defaults as names and values }
    DNames := Copy(A[4].Keys);
    DVals := nil;
    SetLength(DVals, Length(A[4].Vals));
    for N := 0 to High(A[4].Vals) do
      DVals[N] := LogCfgToJson(A[4].Vals[N]);
    F := TLogFormatter.Create(Fmt, DFmt, Style[1], Validate, DNames, DVals);
  end
  else
    F := TLogFormatter.Create(Fmt, DFmt, Style[1], Validate);
  Result := LogCfgObject(F);
end;

function MakeFilter(const A, Extra: TLogCfgValueArray): TLogCfgValue;
begin
  Result := LogCfgObject(TLogFilter.Create(ArgStr(A[0], '')));
end;

var
  FStdoutStream: TStream = nil;

function StdoutStream: TStream;
begin
  { a test can catch the output }
  if LogConfigStdout <> nil then
    Exit(LogConfigStdout);
  { made at the first use and kept }
  if FStdoutStream = nil then
    FStdoutStream := THandleStream.Create(StdOutputHandle);
  Result := FStdoutStream;
end;

function StreamHandlerFor(V: TLogCfgValue): TLogStreamHandler;
var
  K: TLogCfgStreamKind;
begin
  { without a stream it is the error output }
  if (V = nil) or (V.Kind = lcNone) then
    K := lskStderr
  else if (V.Kind = lcObject) and (V.Obj is TLogCfgStream) then
    K := TLogCfgStream(V.Obj).StreamKind
  else
  begin
    PyRaise('TypeError', 'cannot write to a ' + V.TypeName + ' object');
    K := lskStderr;
  end;
  if K = lskStdout then
  begin
    Result := TLogStreamHandler.CreateStream(StdoutStream);
    Result.StreamName := LogConfigStdoutName;
  end
  else
  begin
    Result := TLogStreamHandler.Create(LOG_NOTSET);
    Result.StreamName := LogConfigStderrName;
  end;
end;

function MakeStreamHandler(const A, Extra: TLogCfgValueArray): TLogCfgValue;
begin
  Result := LogCfgObject(StreamHandlerFor(A[0]));
end;

function MakeFileHandler(const A, Extra: TLogCfgValueArray): TLogCfgValue;
begin
  Result := LogCfgObject(TLogFileHandler.CreateFile(ArgStr(A[0], ''),
    ArgStr(A[1], 'a'), ArgStr(A[2], ''), ArgBool(A[3], False),
    ArgStr(A[4], '')));
end;

function MakeNullHandler(const A, Extra: TLogCfgValueArray): TLogCfgValue;
begin
  Result := LogCfgObject(TLogNullHandler.Create(ArgLevel(A[0], LOG_NOTSET)));
end;

function MakeRotating(const A, Extra: TLogCfgValueArray): TLogCfgValue;
begin
  Result := LogCfgObject(TLogRotatingFileHandler.CreateRotating(
    ArgStr(A[0], ''), ArgStr(A[1], 'a'), ArgInt(A[2], 0), ArgInt(A[3], 0),
    ArgStr(A[4], ''), ArgBool(A[5], False), ArgStr(A[6], '')));
end;

function MakeTimed(const A, Extra: TLogCfgValueArray): TLogCfgValue;
begin
  { no way to write a time in a configuration }
  if (A[7] <> nil) and (A[7].Kind <> lcNone) then
    PyRaise('TypeError', 'atTime must be a datetime.time');
  Result := LogCfgObject(TLogTimedRotatingFileHandler.CreateTimed(
    ArgStr(A[0], ''), ArgStr(A[1], 'h'), ArgInt(A[2], 1), ArgInt(A[3], 0),
    ArgStr(A[4], ''), ArgBool(A[5], False), ArgBool(A[6], False),
    ArgStr(A[8], '')));
end;

function MakeWatched(const A, Extra: TLogCfgValueArray): TLogCfgValue;
begin
  Result := LogCfgObject(TLogWatchedFileHandler.CreateWatched(
    ArgStr(A[0], ''), ArgStr(A[1], 'a'), ArgStr(A[2], ''),
    ArgBool(A[3], False), ArgStr(A[4], '')));
end;

function MakeBuffering(const A, Extra: TLogCfgValueArray): TLogCfgValue;
begin
  Result := LogCfgObject(TLogBufferingHandler.CreateBuffering(ArgInt(A[0], 0)));
end;

function MakeMemory(const A, Extra: TLogCfgValueArray): TLogCfgValue;
var
  Target: TLogHandler;
begin
  Target := nil;
  { it was changed into the handler before }
  if (A[2] <> nil) and (A[2].Kind <> lcNone) then
  begin
    if not ((A[2].Kind = lcObject) and (A[2].Obj is TLogHandler)) then
      PyRaise('TypeError', 'target must be a handler');
    Target := TLogHandler(A[2].Obj);
  end;
  Result := LogCfgObject(TLogMemoryHandler.CreateMemory(ArgInt(A[0], 0),
    ArgInt(A[1], LOG_ERROR), Target, ArgBool(A[3], True)));
end;

function MakeEventLog(const A, Extra: TLogCfgValueArray): TLogCfgValue;
begin
  Result := LogCfgObject(TLogNTEventLogHandler.CreateEventLog(
    ArgStr(A[0], ''), ArgStr(A[1], ''), ArgStr(A[2], 'Application')));
end;

function MakeQueueHandler(const A, Extra: TLogCfgValueArray): TLogCfgValue;
begin
  if not IsQueueLike(A[0]) then
    PyRaise('TypeError', 'queue must be a queue object');
  Result := LogCfgObject(TLogQueueHandler.CreateQueue(TLogQueue(A[0].Obj)));
end;

function MakeQueueListener(const A, Extra: TLogCfgValueArray): TLogCfgValue;
var
  Hs: array of TLogHandler;
  N: Integer;
begin
  if not IsQueueLike(A[0]) then
    PyRaise('TypeError', 'queue must be a queue object');
  Hs := nil;
  SetLength(Hs, Length(Extra));
  for N := 0 to High(Extra) do
  { all that follow the queue }
  begin
    if not ((Extra[N].Kind = lcObject) and (Extra[N].Obj is TLogHandler)) then
      PyRaise('TypeError', 'handlers must be handlers');
    Hs[N] := TLogHandler(Extra[N].Obj);
  end;
  Result := LogCfgObject(TLogQueueListener.Create(TLogQueue(A[0].Obj), Hs,
    ArgBool(A[1], False)));
end;

function MakeQueue(const A, Extra: TLogCfgValueArray): TLogCfgValue;
begin
  Result := LogCfgObject(TLogQueue.Create(ArgInt(A[0], 0), True));
end;

function MakeSimpleQueue(const A, Extra: TLogCfgValueArray): TLogCfgValue;
begin
  Result := LogCfgObject(TLogQueue.Create(0, False));
end;

{ all names that a configuration can use without further steps }
procedure RegisterBuiltins;
var
  St: TLogCfgStream;
  Lv: array[0..7] of string = ('CRITICAL', 'FATAL', 'ERROR', 'WARNING',
    'WARN', 'INFO', 'DEBUG', 'NOTSET');
  LvN: array[0..7] of Integer = (50, 50, 40, 30, 30, 20, 10, 0);
  N: Integer;
begin
  LogConfigRegisterModule('logging', True);
  LogConfigRegisterModule('logging.handlers', False);
  LogConfigRegisterModule('logging.config', False);
  LogConfigRegisterModule('sys', False);
  LogConfigRegisterModule('queue', False);
  { the levels have names too }
  for N := 0 to High(Lv) do
    LogConfigRegister('logging.' + Lv[N], LogCfgInt(LvN[N]));
  LogConfigRegister('logging.Formatter', LogConfigCallable('Formatter',
    'Formatter.__init__', ['fmt', 'datefmt', 'style', 'validate'], 0,
    ['defaults'], False, True, TLogFormatter, @MakeFormatter));
  LogConfigRegister('logging.Filter', LogConfigCallable('Filter',
    'Filter.__init__', ['name'], 0, [], False, True, TLogFilter, @MakeFilter));
  LogConfigRegister('logging.StreamHandler', LogConfigCallable('StreamHandler',
    'StreamHandler.__init__', ['stream'], 0, [], False, True,
    TLogStreamHandler, @MakeStreamHandler));
  LogConfigRegister('logging.FileHandler', LogConfigCallable('FileHandler',
    'FileHandler.__init__', ['filename', 'mode', 'encoding', 'delay',
    'errors'], 1, [], False, True, TLogFileHandler, @MakeFileHandler));
  LogConfigRegister('logging.NullHandler', LogConfigCallable('NullHandler',
    'Handler.__init__', ['level'], 0, [], False, True, TLogNullHandler,
    @MakeNullHandler));
  LogConfigRegister('logging.handlers.RotatingFileHandler',
    LogConfigCallable('RotatingFileHandler', 'RotatingFileHandler.__init__',
    ['filename', 'mode', 'maxBytes', 'backupCount', 'encoding', 'delay',
    'errors'], 1, [], False, True, TLogRotatingFileHandler, @MakeRotating));
  LogConfigRegister('logging.handlers.TimedRotatingFileHandler',
    LogConfigCallable('TimedRotatingFileHandler',
    'TimedRotatingFileHandler.__init__', ['filename', 'when', 'interval',
    'backupCount', 'encoding', 'delay', 'utc', 'atTime', 'errors'], 1, [],
    False, True, TLogTimedRotatingFileHandler, @MakeTimed));
  LogConfigRegister('logging.handlers.WatchedFileHandler',
    LogConfigCallable('WatchedFileHandler', 'WatchedFileHandler.__init__',
    ['filename', 'mode', 'encoding', 'delay', 'errors'], 1, [], False, True,
    TLogWatchedFileHandler, @MakeWatched));
  LogConfigRegister('logging.handlers.BufferingHandler',
    LogConfigCallable('BufferingHandler', 'BufferingHandler.__init__',
    ['capacity'], 1, [], False, True, TLogBufferingHandler, @MakeBuffering));
  LogConfigRegister('logging.handlers.MemoryHandler',
    LogConfigCallable('MemoryHandler', 'MemoryHandler.__init__',
    ['capacity', 'flushLevel', 'target', 'flushOnClose'], 1, [], False, True,
    TLogMemoryHandler, @MakeMemory));
  LogConfigRegister('logging.handlers.NTEventLogHandler',
    LogConfigCallable('NTEventLogHandler', 'NTEventLogHandler.__init__',
    ['appname', 'dllname', 'logtype'], 1, [], False, True,
    TLogNTEventLogHandler, @MakeEventLog));
  LogConfigRegister('logging.handlers.QueueHandler',
    LogConfigCallable('QueueHandler', 'QueueHandler.__init__', ['queue'], 1,
    [], False, True, TLogQueueHandler, @MakeQueueHandler));
  LogConfigRegister('logging.handlers.QueueListener',
    LogConfigCallable('QueueListener', 'QueueListener.__init__', ['queue'], 1,
    ['respect_handler_level'], True, True, TLogQueueListener,
    @MakeQueueListener));
  LogConfigRegister('queue.Queue', LogConfigCallable('Queue',
    'Queue.__init__', ['maxsize'], 0, [], False, True, TLogQueue, @MakeQueue));
  LogConfigRegister('queue.SimpleQueue', LogConfigCallable('SimpleQueue',
    'SimpleQueue', [], 0, [], False, True, TLogQueue, @MakeSimpleQueue));
  { the two streams of the system }
  St := TLogCfgStream.Create;
  St.StreamKind := lskStdout;
  LogConfigRegister('sys.stdout', LogCfgObject(St));
  St := TLogCfgStream.Create;
  St.StreamKind := lskStderr;
  LogConfigRegister('sys.stderr', LogCfgObject(St));
end;

procedure FreeRegistry;
var
  N: Integer;
begin
  for N := 0 to High(FRegObjects) do
    FRegObjects[N].Free;
  FRegObjects := nil;
  { now nothing is kept any more }
  FKeepFrom := 0;
  PoolRelease(0);
  FModNames := nil;
  FMods := nil;
  FAttrNames := nil;
  FAttrs := nil;
end;

initialization
  { the patterns are used by all configurations }
  InitCriticalSection(FPoolLock);
  InitCriticalSection(FConfigLock);
  FIdentifier := TRePattern.Create('^[a-z_][a-z0-9_]*$', RE_IGNORECASE);
  FConvertPattern := TRePattern.Create('^(?P<prefix>[a-z]+)://(?P<suffix>.*)$', 0);
  FWordPattern := TRePattern.Create('^\s*(\w+)\s*', 0);
  FDotPattern := TRePattern.Create('^\.\s*(\w+)\s*', 0);
  FIndexPattern := TRePattern.Create('^\[\s*(\w+)\s*\]\s*', 0);
  FDigitPattern := TRePattern.Create('^\d+$', 0);
  RegisterBuiltins;

finalization
  { the registry uses the lock, so it goes first }
  FreeRegistry;
  FreeAndNil(FStdoutStream);
  FreeAndNil(FIdentifier);
  FreeAndNil(FConvertPattern);
  FreeAndNil(FWordPattern);
  FreeAndNil(FDotPattern);
  FreeAndNil(FIndexPattern);
  FreeAndNil(FDigitPattern);
  DoneCriticalSection(FPoolLock);
  DoneCriticalSection(FConfigLock);
end.
