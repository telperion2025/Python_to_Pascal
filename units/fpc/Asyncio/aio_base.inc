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
  { Python writes "undefined" when the wanted number is None }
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

function EAsyncStopAsyncIteration.PyName: string;
begin
  Result := 'StopAsyncIteration';
end;

function EAsyncGeneratorExit.PyName: string;
begin
  Result := 'GeneratorExit';
end;

function AsyncExcName(E: Exception): string;
begin
  { most exceptions know their Python name; the others are translated here }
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
    { a group shows its text and the list of what is in it }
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
  { a system error shows its number and its text }
  else if (E is EPyOSError) and EPyOSError(E).HasErrno then
  begin
    Result := Result + IntToStr(EPyOSError(E).Errno) + ', ' +
      PythonReprStr(EPyOSError(E).StrError);
    { on Windows an OSError has five arguments: errno, strerror,
      filename, winerror, filename2 }
    if EPyOSError(E).WinError <> 0 then
    begin
      if EPyOSError(E).HasFilename then
        Result := Result + ', ' + EPyOSError(E).Filename
      else
        Result := Result + ', None';
      Result := Result + ', ' + IntToStr(EPyOSError(E).WinError);
      if EPyOSError(E).HasFilename2 then
        Result := Result + ', ' + EPyOSError(E).Filename2
      else
        Result := Result + ', None';
    end;
  end
  { the message of a KeyError is a repr already }
  else if E is EPyKeyError then
    Result := Result + E.Message
  { CancelledError() and CancelledError('') look different }
  else if (E.Message <> '') or ((E is EAsyncCancelledError) and
    EAsyncCancelledError(E).HasArgs) then
    Result := Result + PythonReprStr(E.Message);
  Result := Result + ')';
end;

{ SystemExit and KeyboardInterrupt, which leave the loop }
function AsyncIsBaseError(E: Exception): Boolean;
var
  Name: string;
begin
  Name := AsyncExcName(E);
  Result := (Name = 'SystemExit') or (Name = 'KeyboardInterrupt');
end;

function AsyncCopyExc(E: Exception): Exception;
begin
  Result := PyErrors.CopyException(E);
end;

function AsyncCaptureExc: IAsyncExc;
begin
  if ExceptObject is Exception then
    { the exception must live longer than the handler, so take it over }
    Result := TAsyncExc.Create(Exception(AcquireExceptionObject))
  else
    { something that is no exception was raised: only its class name is kept }
    Result := TAsyncExc.Create(Exception.Create(ExceptObject.ClassName));
end;

function AsyncBoxCopy(E: Exception): IAsyncExc;
begin
  Result := TAsyncExc.Create(AsyncCopyExc(E));
end;

const
  { the mark cannot be mistaken for a text, as it starts with a zero byte }
  ExcTag = #0'exception';

function AsyncExcValue(E: Exception): TJsonValue;
begin
  { a string that carries the class and the message in Keys, which strings do
    not use }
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
  { a list may hold exceptions as well, so it is written here }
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
  { a tuple of one keeps its comma }
  else if Length(V.Items) = 1 then
    Result := '(' + Result + ',)'
  else
    Result := '(' + Result + ')';
end;

{ reprlib.repr() of an object with this text }
function ShortRepr(const Text: string): string;
begin
  Result := Text;
  { 13 characters, three periods and 14 characters, as in reprlib }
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
  { too deep: only show that there is more }
  if (Level = 0) and (V.Items <> nil) then
    Result := '...'
  else
    for I := 0 to High(V.Items) do
    begin
      if I > 0 then
        Result := Result + ', ';
      { at most six items }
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
    { each kind of Pascal value becomes the matching Python value }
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
  { a clean record; the caller sets the one field that it needs }
  Fn.Kind := Kind;
  Fn.Keep := nil;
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
    { only published methods have a name in the program }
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
  { without a name of its own the method's name is used in texts }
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
  { a procedure gives None, a function its result }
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
      { the arguments are shortened, so that the text stays readable }
      Result := Result + ', ';
    Result := Result + ShortValue(Fn.Args.Items[I]);
  end;
  Result := Result + ')';
end;

{ ---- callables ---- }

function TAsyncCallable.Same(const Other: IAsyncCallable): Boolean;
begin
  { the same object, unless a descendant knows better }
  Result := Other.Obj = Self;
end;

function TAsyncCallable.Describe: string;
begin
  Result := ClassName + '()';
end;

function TAsyncCallable.TaskText: string;
begin
  Result := '';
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

constructor TAsyncMethodCallable.Create(Fn: TAsyncDoneCallback;
  const Name: string; const Keep: IInterface);
begin
  inherited Create;
  FFn := Fn;
  FName := Name;
  if Name = '' then
    FName := MethodText(TMethod(Fn));
  { Keep holds a reference to the object of the method }
  FKeep := Keep;
end;

procedure TAsyncMethodCallable.Invoke(const Fut: IAsyncFuture);
begin
  FFn(Fut);
end;

function TAsyncMethodCallable.Same(const Other: IAsyncCallable): Boolean;
var
  O: TObject;
  A, B: TMethod;
begin
  O := Other.Obj;
  Result := O is TAsyncMethodCallable;
  if not Result then
    Exit;
  { a method is the same when both its code and its object are }
  A := TMethod(FFn);
  B := TMethod(TAsyncMethodCallable(O).FFn);
  Result := (A.Code = B.Code) and (A.Data = B.Data);
end;

function TAsyncMethodCallable.Describe: string;
begin
  Result := FName + '()';
end;

function TAsyncMethodCallable.TaskText: string;
var
  Owner: TObject;
begin
  Result := '';
  Owner := TObject(TMethod(FFn).Data);
  if Owner is TAsyncTask then
    Result := TAsyncTask(Owner).Repr;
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
    { the context is freed when nobody holds the box any more }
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
  { the coroutine whose code runs now in this thread, or nil }
  CurrentCoro: TAsyncCoroutine;

function AsyncInCoroutine: Boolean;
begin
  Result := CurrentCoro <> nil;
end;

{ in aio_generators.inc }
procedure PassToGenerator(const Step: IInterface; const Thrown: IAsyncExc);
  forward;

constructor TAsyncCoroutine.Create(const Fn: TAsyncFn);
begin
  inherited Create;
  FFn := Fn;
  if TrackOrigins then
    FOrigin := CaptureFrames(1);
end;

destructor TAsyncCoroutine.Destroy;

  { _warn_unawaited_coroutine }
  function OriginText: string;
  begin
    Result := '';
    if FOrigin <> nil then
      Result := TrimRight(#10'Coroutine created at (most recent call ' +
        'last)'#10 + AsyncFormatFrames(FOrigin));
  end;

begin
  { an object that was made and never used is almost always a mistake }
  if (FState = csCreated) and (FFn.Kind <> fkNone) and not FQuiet then
    Warn('coroutine ''' + FFn.Name + ''' was never awaited' + OriginText,
      ERuntimeWarning);
  { Close must not free the object again }
  Inc(FRefCount);
  try
    try
      { let the finally blocks run }
      Close;
    except
      { a destructor must not raise, so the error is only logged }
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

{ where the exception that is being handled was raised, and its callers }
function ErrorFrames: TAsyncFrames;
var
  Frames: PCodePointer;
  I, N: Integer;
begin
  Result := nil;
  N := ExceptFrameCount;
  Frames := ExceptFrames;
  SetLength(Result, N + 1);
  Result[N] := ExceptAddr;
  for I := 0 to N - 1 do
    Result[N - 1 - I] := Frames[I];
end;

{ runs on the stack of the fiber }
procedure TAsyncCoroutine.Body;
begin
  try
    { the result or the exception is kept for Step }
    FValue := AsyncCall(FFn);
  except
    FFrames := ErrorFrames;
    FError := AsyncCaptureExc;
  end;
end;

{ from inside: gives Fut to who runs the coroutine }
procedure TAsyncCoroutine.Suspend(const Fut: IAsyncFuture);
var
  Thrown: IAsyncExc;
begin
  { Step reads this after the switch }
  FYielded := Fut;
  FFrames := CaptureFrames(2, 16);
  { the fiber stops here until the next Step }
  FFiber.Pause;
  { Step may have left an exception for this coroutine }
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
        if (Thrown <> nil) and FQuiet then
          { a step of an asynchronous generator hands it on }
          PassToGenerator(FFn.Keep, Thrown)
        else if Thrown <> nil then
        begin
          { never starts }
          FState := csClosed;
          FError := Thrown;
          Exit(srRaised);
        end;
        { the first step makes the stack }
        FFiber := TFiber.Create(@Body);
      end;
    csSuspended: ;
  end;
  if FState = csSuspended then
    FThrown := Thrown;
  FState := csRunning;
  { coroutines may be stepped inside others, so remember the one before }
  Before := CurrentCoro;
  CurrentCoro := Self;
  { run until the coroutine waits or ends }
  FFiber.Resume;
  CurrentCoro := Before;
  { it waits: hand out the future it waits for }
  if not FFiber.Finished then
  begin
    FState := csSuspended;
    Fut := FYielded;
    FYielded := nil;
    Exit(srYielded);
  end;
  { it has ended, so its stack can go }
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
  { the reference keeps the object alive while its code runs }
  Keep := Self;
  if FState <> csCreated then
    raise EPyRuntimeError.Create('cannot reuse already awaited coroutine');
  { no new fiber is needed: the code runs on the stack of the caller }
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
  { one that never started has nothing to clean up }
  if FState = csCreated then
    FState := csClosed;
  if FState = csClosed then
    Exit;
  if FState = csRunning then
    raise EPyValueError.Create('coroutine already executing');
  { GeneratorExit is raised at the place where the coroutine waits }
  Thrown := TAsyncExc.Create(EAsyncGeneratorExit.Create(''));
  { one that waits again gets the exception again }
  for I := 1 to 100 do
    { it ended, one way or the other }
    if Step(Thrown, Fut) <> srYielded then
      Break;
  { after 100 rounds it still waits, so it is given up }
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
  { only the code of a coroutine can be stopped and go on later }
  if CurrentCoro = nil then
    raise EPyRuntimeError.Create('await outside of a coroutine');
  CurrentCoro.Suspend(Fut);
end;

function Await(const What: IAwaitable): TJsonValue;
begin
  Result := What.AwaitIt;
end;
