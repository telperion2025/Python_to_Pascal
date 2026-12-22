{ Exceptions, functions, contexts and coroutines of the Asyncio unit. }

{ ---- exceptions ---- }

function EAsyncCancelledError.PyName: string;
begin
  Result := 'CancelledError';
end;

function EAsyncInvalidStateError.PyName: string;
begin
  Result := 'InvalidStateError';
end;

function EAsyncSendfileNotAvailableError.PyName: string;
begin
  Result := 'SendfileNotAvailableError';
end;

constructor EAsyncIncompleteReadError.CreateRead(
  const APartial: RawByteString; AExpected: Int64);
var
  Text: string;
begin
  Text := 'undefined';
  if AExpected >= 0 then
    Text := IntToStr(AExpected);
  inherited Create(IntToStr(Length(APartial)) +
    ' bytes read on a total of ' + Text + ' expected bytes');
  Partial := APartial;
  Expected := AExpected;
end;

function EAsyncIncompleteReadError.PyName: string;
begin
  Result := 'IncompleteReadError';
end;

constructor EAsyncLimitOverrunError.CreateLimit(const Msg: string;
  AConsumed: Int64);
begin
  inherited Create(Msg);
  Consumed := AConsumed;
end;

function EAsyncLimitOverrunError.PyName: string;
begin
  Result := 'LimitOverrunError';
end;

function EAsyncBrokenBarrierError.PyName: string;
begin
  Result := 'BrokenBarrierError';
end;

function EAsyncQueueEmpty.PyName: string;
begin
  Result := 'QueueEmpty';
end;

function EAsyncQueueFull.PyName: string;
begin
  Result := 'QueueFull';
end;

function EAsyncGeneratorExit.PyName: string;
begin
  Result := 'GeneratorExit';
end;

constructor EAsyncExceptionGroup.CreateGroup(const Msg: string;
  const Items: TAsyncExcArray);
var
  Text_: string;
begin
  Text_ := Msg + ' (' + IntToStr(Length(Items)) + ' sub-exception';
  if Length(Items) <> 1 then
    Text_ := Text_ + 's';
  inherited Create(Text_ + ')');
  FText := Msg;
  FItems := Copy(Items);
end;

function EAsyncExceptionGroup.GetItem(I: Integer): Exception;
begin
  Result := FItems[I].Exc;
end;

function EAsyncExceptionGroup.PyName: string;
var
  I: Integer;
  Name: string;
begin
  Result := 'ExceptionGroup';
  for I := 0 to High(FItems) do
  begin
    Name := AsyncExcName(FItems[I].Exc);
    if (Name = 'CancelledError') or (Name = 'KeyboardInterrupt') or
      (Name = 'SystemExit') or (Name = 'BaseExceptionGroup') then
      Result := 'BaseExceptionGroup';
  end;
end;

function EAsyncExceptionGroup.Count: Integer;
begin
  Result := Length(FItems);
end;

function EAsyncExceptionGroup.CountOf(AClass: TClass): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(FItems) do
    if FItems[I].Exc is AClass then
      Inc(Result)
    else if FItems[I].Exc is EAsyncExceptionGroup then
      Inc(Result, EAsyncExceptionGroup(FItems[I].Exc).CountOf(AClass));
end;

function AsyncExcName(E: Exception): string;
begin
  if E is EPyError then
    Result := EPyError(E).PyName
  else if E is EThreadingError then
    Result := EThreadingError(E).PyType
  else if E is ESignalError then
    Result := ESignalError(E).PyName
  else if E is EContextVarsKeyError then
    Result := 'KeyError'
  else if E is EContextVarsLookupError then
    Result := 'LookupError'
  else if E is EContextVarsRuntimeError then
    Result := 'RuntimeError'
  else if E is EContextVarsValueError then
    Result := 'ValueError'
  else
    Result := LogPyTypeOf(E);
end;

function AsyncExcRepr(E: Exception): string;
var
  I: Integer;
  Group: EAsyncExceptionGroup;
begin
  Result := AsyncExcName(E) + '(';
  if E is EAsyncExceptionGroup then
  begin
    Group := EAsyncExceptionGroup(E);
    Result := Result + PythonReprStr(Group.Text) + ', [';
    for I := 0 to Group.Count - 1 do
    begin
      if I > 0 then
        Result := Result + ', ';
      Result := Result + AsyncExcRepr(Group[I]);
    end;
    Result := Result + ']';
  end
  else if (E is EPyOSError) and EPyOSError(E).HasErrno then
    Result := Result + IntToStr(EPyOSError(E).Errno) + ', ' +
      PythonReprStr(EPyOSError(E).StrError)
  else if E is EPyKeyError then
    Result := Result + E.Message
  else if (E.Message <> '') or ((E is EAsyncCancelledError) and
    EAsyncCancelledError(E).HasArgs) then
    Result := Result + PythonReprStr(E.Message);
  Result := Result + ')';
end;

{ SystemExit and KeyboardInterrupt, which leave the loop }
function IsBaseError(E: Exception): Boolean;
var
  Name: string;
begin
  Name := AsyncExcName(E);
  Result := (Name = 'SystemExit') or (Name = 'KeyboardInterrupt');
end;

{$IFDEF VER3_2}
{ The class of an exception may have strings and other counted fields. A copy
  of the bytes needs the counts put right, for each class up to TObject. The
  tables are those of the run-time library (rtl/inc/rttidecl.inc). }
type
  TInitHeader =
    {$IFNDEF FPC_REQUIRES_PROPER_ALIGNMENT} packed {$ENDIF} record
    Terminator: Pointer;
    Size: LongInt;
    OpTable, RecordOp: Pointer;
    Count: LongInt;
  end;
  PInitHeader = ^TInitHeader;
  TInitElement =
    {$IFNDEF FPC_REQUIRES_PROPER_ALIGNMENT} packed {$ENDIF} record
    TypeInfo: PPointer;
    Offset: SizeInt;
  end;
  PInitElement = ^TInitElement;

procedure AddRefTo(Data, TypeInfo: Pointer); external name 'FPC_ADDREF';

procedure CountFields(E: TObject);
var
  Vmt: PVmt;
  Table: Pointer;
  Item: PInitElement;
  I: Integer;
begin
  Vmt := PVmt(E.ClassType);
  while Vmt <> nil do
  begin
    Table := Vmt^.vInitTable;
    if Table <> nil then
    begin
      Table := Table + 2 + PByte(Table)[1];
      {$IFDEF FPC_REQUIRES_PROPER_ALIGNMENT}
      Table := Align(Table, 8);
      {$ENDIF}
      Item := PInitElement(Table + SizeOf(TInitHeader));
      for I := 1 to PInitHeader(Table)^.Count do
      begin
        AddRefTo(Pointer(E) + Item^.Offset, Item^.TypeInfo^);
        Inc(Item);
      end;
    end;
    Vmt := Vmt^.vParent;
  end;
end;
{$ENDIF}

function AsyncCopyExc(E: Exception): Exception;
{$IFDEF VER3_2}
var
  Made: TObject;
{$ENDIF}
begin
  {$IFDEF VER3_2}
  if PVmt(E.ClassType)^.vDestroy = PVmt(Exception)^.vDestroy then
  begin
    Made := E.ClassType.NewInstance;
    Move(Pointer(E)^, Pointer(Made)^, E.InstanceSize);
    CountFields(Made);
    Result := Exception(Made);
    Exit;
  end;
  {$ENDIF}
  Result := ExceptClass(E.ClassType).Create(E.Message);
end;

constructor TAsyncExc.Create(E: Exception);
begin
  inherited Create;
  FExc := E;
end;

destructor TAsyncExc.Destroy;
begin
  FExc.Free;
  inherited Destroy;
end;

function TAsyncExc.Exc: Exception;
begin
  Result := FExc;
end;

procedure TAsyncExc.RaiseIt;
begin
  raise AsyncCopyExc(FExc);
end;

function TAsyncExc.Repr: string;
begin
  Result := AsyncExcRepr(FExc);
end;

function AsyncCaptureExc: IAsyncExc;
begin
  if ExceptObject is Exception then
    Result := TAsyncExc.Create(Exception(AcquireExceptionObject))
  else
    Result := TAsyncExc.Create(Exception.Create(ExceptObject.ClassName));
end;

function AsyncBoxCopy(E: Exception): IAsyncExc;
begin
  Result := TAsyncExc.Create(AsyncCopyExc(E));
end;

const
  ExcTag = #0'exception';

function AsyncExcValue(E: Exception): TJsonValue;
begin
  Result := JsonString(AsyncExcRepr(E));
  Result.Keys := TStringArray.Create(ExcTag, AsyncExcName(E), E.Message);
end;

function AsyncIsExcValue(const V: TJsonValue): Boolean;
begin
  Result := (V.Kind = jkString) and (Length(V.Keys) = 3) and
    (V.Keys[0] = ExcTag);
end;

function AsyncValueRepr(const V: TJsonValue): string;
var
  I: Integer;
begin
  if AsyncIsExcValue(V) then
    Exit(V.StringValue);
  if V.Kind <> jkArray then
    Exit(PythonReprOf(V));
  Result := '';
  for I := 0 to High(V.Items) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + AsyncValueRepr(V.Items[I]);
  end;
  if not IsPyTuple(V) then
    Result := '[' + Result + ']'
  else if Length(V.Items) = 1 then
    Result := '(' + Result + ',)'
  else
    Result := '(' + Result + ')';
end;

{ reprlib.repr() of an object with this text }
function ShortRepr(const Text: string): string;
begin
  Result := Text;
  if Length(Text) > 30 then
    Result := Copy(Text, 1, 13) + '...' + Copy(Text, Length(Text) - 13, 14);
end;

{ reprlib.repr() of a value }
function ShortValue(const V: TJsonValue; Level: Integer = 6): string;
var
  I: Integer;
begin
  if AsyncIsExcValue(V) then
    Exit(ShortRepr(V.StringValue));
  if V.Kind <> jkArray then
    Exit(ReprOf(V));
  Result := '';
  if (Level = 0) and (V.Items <> nil) then
    Result := '...'
  else
    for I := 0 to High(V.Items) do
    begin
      if I > 0 then
        Result := Result + ', ';
      if I = 6 then
      begin
        Result := Result + '...';
        Break;
      end;
      Result := Result + ShortValue(V.Items[I], Level - 1);
    end;
  if not IsPyTuple(V) then
    Result := '[' + Result + ']'
  else if Length(V.Items) = 1 then
    Result := '(' + Result + ',)'
  else
    Result := '(' + Result + ')';
end;

{ ---- functions ---- }

function ArgsValue(const Args: array of const): TJsonValue;
var
  I: Integer;
  Items: array of TJsonValue;
begin
  Items := nil;
  SetLength(Items, Length(Args));
  for I := 0 to High(Args) do
    case Args[I].VType of
      vtInteger: Items[I] := JsonInt(Args[I].VInteger);
      vtInt64: Items[I] := JsonInt(Args[I].VInt64^);
      vtQWord: Items[I] := JsonInt(Int64(Args[I].VQWord^));
      vtBoolean: Items[I] := JsonBool(Args[I].VBoolean);
      vtExtended: Items[I] := JsonNumber(Args[I].VExtended^);
      vtChar: Items[I] := JsonString(Args[I].VChar);
      vtString: Items[I] := JsonString(Args[I].VString^);
      vtPChar: Items[I] := JsonString(string(Args[I].VPChar));
      vtAnsiString: Items[I] := JsonString(AnsiString(Args[I].VAnsiString));
      vtUnicodeString: Items[I] := JsonString(
        UTF8Encode(UnicodeString(Args[I].VUnicodeString)));
      vtWideString: Items[I] := JsonString(
        UTF8Encode(WideString(Args[I].VWideString)));
    else
      raise EPyTypeError.Create('an argument must be a number, a boolean ' +
        'or a string');
    end;
  Result := PyTuple(Items);
end;

procedure InitFn(out Fn: TAsyncFn; Kind: TAsyncFnKind; const Name: string);
begin
  Fn.Kind := Kind;
  Fn.Proc := nil;
  Fn.NestedProc := nil;
  Fn.Func := nil;
  Fn.NestedFunc := nil;
  Fn.Args := PyTuple([]);
  Fn.Name := Name;
end;

{ Class.Method for a published method }
function MethodText(const M: TMethod): string;
begin
  Result := '';
  if M.Data <> nil then
    Result := string(TObject(M.Data).ClassType.MethodName(M.Code));
  if Result <> '' then
    Result := TObject(M.Data).ClassName + '.' + Result
  else
    Result := 'procedure';
end;

function AsyncFn(Proc: TAsyncProc; const Name: string): TAsyncFn;
begin
  InitFn(Result, fkProc, Name);
  Result.Proc := Proc;
  if Name = '' then
    Result.Name := MethodText(TMethod(Proc));
end;

function AsyncFn(Proc: TAsyncNestedProc; const Name: string): TAsyncFn;
begin
  InitFn(Result, fkNestedProc, Name);
  Result.NestedProc := Proc;
  if Name = '' then
    Result.Name := 'procedure';
end;

function AsyncFn(Func: TAsyncFunc; const Args: array of const;
  const Name: string): TAsyncFn;
begin
  InitFn(Result, fkFunc, Name);
  Result.Func := Func;
  Result.Args := ArgsValue(Args);
  if Name = '' then
    Result.Name := MethodText(TMethod(Func));
end;

function AsyncFn(Func: TAsyncNestedFunc; const Args: array of const;
  const Name: string): TAsyncFn;
begin
  InitFn(Result, fkNestedFunc, Name);
  Result.NestedFunc := Func;
  Result.Args := ArgsValue(Args);
  if Name = '' then
    Result.Name := 'function';
end;

function AsyncCall(const Fn: TAsyncFn): TJsonValue;
begin
  Result := JsonNull;
  case Fn.Kind of
    fkProc: Fn.Proc();
    fkNestedProc: Fn.NestedProc();
    fkFunc: Result := Fn.Func(Fn.Args);
    fkNestedFunc: Result := Fn.NestedFunc(Fn.Args);
    fkNone: ;
  end;
end;

function AsyncDescribe(const Fn: TAsyncFn): string;
var
  I: Integer;
begin
  Result := Fn.Name + '(';
  for I := 0 to High(Fn.Args.Items) do
  begin
    if I > 0 then
      Result := Result + ', ';
    Result := Result + ShortValue(Fn.Args.Items[I]);
  end;
  Result := Result + ')';
end;

{ ---- callables ---- }

function TAsyncCallable.Same(const Other: IAsyncCallable): Boolean;
begin
  Result := Other.Obj = Self;
end;

function TAsyncCallable.Describe: string;
begin
  Result := ClassName + '()';
end;

function TAsyncCallable.Obj: TObject;
begin
  Result := Self;
end;

type
  TFnCallable = class(TAsyncCallable)
  private
    FFn: TAsyncFn;
  public
    constructor Create(const Fn: TAsyncFn);
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

  { an internal callback: a method with the future as its argument }
  TMethodCallable = class(TAsyncCallable)
  private
    FFn: TAsyncDoneCallback;
    FName: string;
    FKeep: IInterface;
  public
    constructor Create(Fn: TAsyncDoneCallback; const Name: string = '';
      const Keep: IInterface = nil);
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Same(const Other: IAsyncCallable): Boolean; override;
    function Describe: string; override;
  end;

  TNestedCallable = class(TAsyncCallable)
  private
    FFn: TAsyncNestedDone;
  public
    constructor Create(Fn: TAsyncNestedDone);
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

constructor TFnCallable.Create(const Fn: TAsyncFn);
begin
  inherited Create;
  FFn := Fn;
end;

procedure TFnCallable.Invoke(const Fut: IAsyncFuture);
begin
  AsyncCall(FFn);
end;

function TFnCallable.Describe: string;
begin
  Result := AsyncDescribe(FFn);
end;

constructor TMethodCallable.Create(Fn: TAsyncDoneCallback;
  const Name: string; const Keep: IInterface);
begin
  inherited Create;
  FFn := Fn;
  FName := Name;
  if Name = '' then
    FName := MethodText(TMethod(Fn));
  FKeep := Keep;
end;

procedure TMethodCallable.Invoke(const Fut: IAsyncFuture);
begin
  FFn(Fut);
end;

function TMethodCallable.Same(const Other: IAsyncCallable): Boolean;
var
  O: TObject;
  A, B: TMethod;
begin
  O := Other.Obj;
  Result := O is TMethodCallable;
  if not Result then
    Exit;
  A := TMethod(FFn);
  B := TMethod(TMethodCallable(O).FFn);
  Result := (A.Code = B.Code) and (A.Data = B.Data);
end;

function TMethodCallable.Describe: string;
begin
  Result := FName + '()';
end;

constructor TNestedCallable.Create(Fn: TAsyncNestedDone);
begin
  inherited Create;
  FFn := Fn;
end;

procedure TNestedCallable.Invoke(const Fut: IAsyncFuture);
begin
  FFn(Fut);
end;

function TNestedCallable.Describe: string;
begin
  Result := 'procedure()';
end;

{ ---- contexts ---- }

type
  TContextBox = class(TInterfacedObject, IAsyncContext)
  private
    FContext: TContext;
  public
    constructor Create(AContext: TContext);
    destructor Destroy; override;
    function Context: TContext;
  end;

constructor TContextBox.Create(AContext: TContext);
begin
  inherited Create;
  FContext := AContext;
end;

destructor TContextBox.Destroy;
begin
  FContext.Free;
  inherited Destroy;
end;

function TContextBox.Context: TContext;
begin
  Result := FContext;
end;

function AsyncCopyContext: IAsyncContext;
begin
  Result := TContextBox.Create(CopyCurrentContext);
end;

{ ---- coroutines ---- }

threadvar
  CurrentCoro: TAsyncCoroutine;

function AsyncInCoroutine: Boolean;
begin
  Result := CurrentCoro <> nil;
end;

constructor TAsyncCoroutine.Create(const Fn: TAsyncFn);
begin
  inherited Create;
  FFn := Fn;
end;

destructor TAsyncCoroutine.Destroy;
begin
  if (FState = csCreated) and (FFn.Kind <> fkNone) then
    Warn('coroutine ''' + FFn.Name + ''' was never awaited',
      ERuntimeWarning);
  { Close must not free the object again }
  Inc(FRefCount);
  try
    try
      Close;
    except
      on E: Exception do
        LogGetLogger('asyncio').Error('Exception ignored in coroutine ' +
          FFn.Name, [], LogKwExcInfo(LogExcInfo(AsyncExcName(E),
          E.Message)));
    end;
  finally
    Dec(FRefCount);
  end;
  FFiber.Free;
  inherited Destroy;
end;

{ runs on the stack of the fiber }
procedure TAsyncCoroutine.Body;
begin
  try
    FValue := AsyncCall(FFn);
  except
    FError := AsyncCaptureExc;
  end;
end;

{ from inside: gives Fut to who runs the coroutine }
procedure TAsyncCoroutine.Suspend(const Fut: IAsyncFuture);
var
  Thrown: IAsyncExc;
begin
  FYielded := Fut;
  FFiber.Pause;
  Thrown := FThrown;
  FThrown := nil;
  if Thrown <> nil then
    Thrown.RaiseIt;
end;

function TAsyncCoroutine.Step(const Thrown: IAsyncExc;
  out Fut: IAsyncFuture): TAsyncStepResult;
var
  Before: TAsyncCoroutine;
begin
  Fut := nil;
  case FState of
    csRunning:
      raise EPyValueError.Create('coroutine already executing');
    csClosed:
      raise EPyRuntimeError.Create('cannot reuse already awaited coroutine');
    csCreated:
      begin
        if Thrown <> nil then
        begin
          { never starts }
          FState := csClosed;
          FError := Thrown;
          Exit(srRaised);
        end;
        FFiber := TFiber.Create(@Body);
      end;
    csSuspended: ;
  end;
  FThrown := Thrown;
  FState := csRunning;
  Before := CurrentCoro;
  CurrentCoro := Self;
  FFiber.Resume;
  CurrentCoro := Before;
  if not FFiber.Finished then
  begin
    FState := csSuspended;
    Fut := FYielded;
    FYielded := nil;
    Exit(srYielded);
  end;
  FState := csClosed;
  FreeAndNil(FFiber);
  if FError <> nil then
    Result := srRaised
  else
    Result := srReturned;
end;

function TAsyncCoroutine.Obj: TObject;
begin
  Result := Self;
end;

{ await: runs in the coroutine that waits }
function TAsyncCoroutine.AwaitIt: TJsonValue;
var
  Keep: ICoroutine;
begin
  Keep := Self;
  if FState <> csCreated then
    raise EPyRuntimeError.Create('cannot reuse already awaited coroutine');
  FState := csRunning;
  try
    Result := AsyncCall(FFn);
  finally
    FState := csClosed;
    Keep := nil;
  end;
end;

function TAsyncCoroutine.Name: string;
begin
  Result := FFn.Name;
end;

procedure TAsyncCoroutine.Close;
var
  Fut: IAsyncFuture;
  Thrown: IAsyncExc;
  I: Integer;
begin
  if FState = csCreated then
    FState := csClosed;
  if FState = csClosed then
    Exit;
  if FState = csRunning then
    raise EPyValueError.Create('coroutine already executing');
  Thrown := TAsyncExc.Create(EAsyncGeneratorExit.Create(''));
  { one that waits again gets the exception again }
  for I := 1 to 100 do
    if Step(Thrown, Fut) <> srYielded then
      Break;
  if FState = csSuspended then
  begin
    FState := csClosed;
    raise EPyRuntimeError.Create('coroutine ignored GeneratorExit');
  end;
end;

function TAsyncCoroutine.Impl: TAsyncCoroutine;
begin
  Result := Self;
end;

function Coro(const Fn: TAsyncFn): ICoroutine;
begin
  Result := TAsyncCoroutine.Create(Fn);
end;

function Coro(Proc: TAsyncProc; const Name: string): ICoroutine;
begin
  Result := TAsyncCoroutine.Create(AsyncFn(Proc, Name));
end;

function Coro(Proc: TAsyncNestedProc; const Name: string): ICoroutine;
begin
  Result := TAsyncCoroutine.Create(AsyncFn(Proc, Name));
end;

function Coro(Func: TAsyncFunc; const Args: array of const;
  const Name: string): ICoroutine;
begin
  Result := TAsyncCoroutine.Create(AsyncFn(Func, Args, Name));
end;

function Coro(Func: TAsyncNestedFunc; const Args: array of const;
  const Name: string): ICoroutine;
begin
  Result := TAsyncCoroutine.Create(AsyncFn(Func, Args, Name));
end;

procedure SuspendOn(const Fut: IAsyncFuture);
begin
  if CurrentCoro = nil then
    raise EPyRuntimeError.Create('await outside of a coroutine');
  CurrentCoro.Suspend(Fut);
end;

function Await(const What: IAwaitable): TJsonValue;
begin
  Result := What.AwaitIt;
end;
