{ futures.py and base_futures.py }

var
  { guards all references to loops, because other threads post callbacks
    through them }
  RefLock: TRTLCriticalSection;

type
  TLoopRef = class(TInterfacedObject, IAsyncLoopRef)
  private
    { nil once the loop is freed }
    FLoop: TAsyncLoop;
  public
    constructor Create(ALoop: TAsyncLoop);
    function Loop: TAsyncLoop;
    function Post(const Fn: IAsyncCallable; const Fut: IAsyncFuture):
      Boolean;
    procedure Drop;
  end;

constructor TLoopRef.Create(ALoop: TAsyncLoop);
begin
  inherited Create;
  FLoop := ALoop;
end;

function TLoopRef.Loop: TAsyncLoop;
begin
  Result := FLoop;
end;

function TLoopRef.Post(const Fn: IAsyncCallable; const Fut: IAsyncFuture):
  Boolean;
var
  Keep: IAsyncCallable;
begin
  Keep := Fn;
  { the lock keeps the loop from being freed in the meantime }
  EnterCriticalSection(RefLock);
  try
    { a loop that is closed or gone takes nothing any more }
    Result := (FLoop <> nil) and not FLoop.FClosed;
    if Result then
    begin
      FLoop.CallCallable(Fn, Fut);
      { wake the loop, which may be waiting in select }
      FLoop.WriteToSelf;
    end;
  finally
    LeaveCriticalSection(RefLock);
  end;
end;

procedure TLoopRef.Drop;
begin
  EnterCriticalSection(RefLock);
  FLoop := nil;
  LeaveCriticalSection(RefLock);
end;

function AsyncErrorContext(const Message: string; Exc: Exception):
  TAsyncErrorContext;
begin
  { a message, an exception and pairs of names and texts, for the handler }
  Result.Message := Message;
  Result.Exc := Exc;
  Result.Names := nil;
  Result.Texts := nil;
end;

procedure AsyncAddText(var Context: TAsyncErrorContext; const Name,
  Text: string);
begin
  SetLength(Context.Names, Length(Context.Names) + 1);
  SetLength(Context.Texts, Length(Context.Texts) + 1);
  Context.Names[High(Context.Names)] := Name;
  Context.Texts[High(Context.Texts)] := Text;
end;

procedure AddString(var List: TStringArray; const S: string);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)] := S;
end;

procedure LogErrorContext(const Context: TAsyncErrorContext); forward;

constructor TAsyncFuture.Create(ALoop: TAsyncLoop);
begin
  inherited Create;
  if ALoop = nil then
    ALoop := AsyncGetEventLoop;
  { the future holds a reference that outlives the loop }
  FRef := ALoop.FRef;
  FResult := JsonNull;
  if ALoop.FDebug then
    FSourceTraceback := CaptureFrames(1);
end;

destructor TAsyncFuture.Destroy;
var
  Context: TAsyncErrorContext;
begin
  { an exception that nobody asked for would get lost without a trace }
  if FLogTraceback and (FExc <> nil) then
  begin
    Context := AsyncErrorContext(ClassText + ' exception was never retrieved',
      FExc.Exc);
    AsyncAddText(Context, 'future', Repr);
    AddFrames(Context, 'source_traceback', FSourceTraceback);
    { the loop may be gone already; then write to the log }
    if FRef.Loop <> nil then
      FRef.Loop.CallExceptionHandler(Context)
    else
      LogErrorContext(Context);
  end;
  inherited Destroy;
end;

function TAsyncFuture.ClassText: string;
begin
  Result := 'Future';
end;

function TAsyncFuture.ReprInfo: TStringArray;
const
  States: array[TAsyncFutureState] of string = ('pending', 'cancelled',
    'finished');
var
  N: Integer;
  Text: string;
begin
  Result := nil;
  { the state, the result or the exception and then the callbacks }
  AddString(Result, States[FState]);
  if FState = fsFinished then
    if FExc <> nil then
      AddString(Result, 'exception=' + AsyncExcRepr(FExc.Exc))
    else
      AddString(Result, 'result=' + ShortValue(FResult));
  N := Length(FCallbacks);
  if N > 0 then
  begin
    { the first and the last callback, and how many are between them }
    Text := FCallbacks[0].Fn.Describe;
    if N > 2 then
      Text := Text + ', <' + IntToStr(N - 2) + ' more>';
    if N > 1 then
      Text := Text + ', ' + FCallbacks[N - 1].Fn.Describe;
    AddString(Result, 'cb=[' + Text + ']');
  end;
  if FSourceTraceback <> nil then
    AddString(Result, CreatedAt(FSourceTraceback));
end;

function TAsyncFuture.Repr: string;
var
  Part: string;
begin
  Result := '<' + ClassText;
  for Part in ReprInfo do
    Result := Result + ' ' + Part;
  Result := Result + '>';
end;

function TAsyncFuture.Obj: TObject;
begin
  Result := Self;
end;

function TAsyncFuture.Impl: TAsyncFuture;
begin
  Result := Self;
end;

function TAsyncFuture.GetLoop: TAsyncLoop;
begin
  Result := FRef.Loop;
end;

function TAsyncFuture.MakeCancelledError: IAsyncExc;
var
  E: EAsyncCancelledError;
begin
  { the exception that ended a task is used once, so that its origin is kept }
  if FCancelledExc <> nil then
  begin
    Result := FCancelledExc;
    FCancelledExc := nil;
    Exit;
  end;
  E := EAsyncCancelledError.Create(FCancelMessage);
  { a message that was given shows, even an empty one }
  E.HasArgs := FHasCancelMessage;
  Result := TAsyncExc.Create(E);
end;

function TAsyncFuture.DoCancel(const Msg: string; HasMsg: Boolean): Boolean;
begin
  { a cancelled future has nothing to report }
  FLogTraceback := False;
  { one that is done cannot be cancelled }
  Result := FState = fsPending;
  if not Result then
    Exit;
  FState := fsCancelled;
  FCancelMessage := Msg;
  FHasCancelMessage := HasMsg;
  ScheduleCallbacks;
end;

function TAsyncFuture.Cancel(const Msg: string): Boolean;
begin
  Result := DoCancel(Msg, Msg <> '');
end;

procedure TAsyncFuture.ScheduleCallbacks;
var
  List: array of TAsyncFutureCallback;
  I: Integer;
begin
  { take the list away first, because a callback may add others }
  List := FCallbacks;
  FCallbacks := nil;
  for I := 0 to High(List) do
    { they run later, from the loop, and not at once }
    GetLoop.CallCallable(List[I].Fn, Self, List[I].Context);
end;

function TAsyncFuture.Cancelled: Boolean;
begin
  Result := FState = fsCancelled;
end;

function TAsyncFuture.Done: Boolean;
begin
  Result := FState <> fsPending;
end;

function TAsyncFuture.GetResult: TJsonValue;
begin
  if FState = fsCancelled then
    MakeCancelledError.RaiseIt;
  if FState <> fsFinished then
    raise EAsyncInvalidStateError.Create('Result is not ready.');
  { somebody asked, so no message about it is needed }
  FLogTraceback := False;
  if FExc <> nil then
    FExc.RaiseIt;
  Result := FResult;
end;

function TAsyncFuture.GetExc: IAsyncExc;
begin
  if FState = fsCancelled then
    MakeCancelledError.RaiseIt;
  if FState <> fsFinished then
    raise EAsyncInvalidStateError.Create('Exception is not set.');
  FLogTraceback := False;
  Result := FExc;
end;

function TAsyncFuture.GetException: Exception;
var
  Box: IAsyncExc;
begin
  Box := GetExc;
  Result := nil;
  if Box <> nil then
    Result := Box.Exc;
end;

procedure TAsyncFuture.CheckPending;
const
  Names: array[TAsyncFutureState] of string = ('PENDING', 'CANCELLED',
    'FINISHED');
begin
  { a result or an exception can be set only once }
  if FState <> fsPending then
    raise EAsyncInvalidStateError.Create(Names[FState] + ': ' + Repr);
end;

procedure TAsyncFuture.DoSetResult(const V: TJsonValue);
begin
  CheckPending;
  FResult := V;
  FState := fsFinished;
  ScheduleCallbacks;
end;

procedure TAsyncFuture.SetResult(const V: TJsonValue);
begin
  DoSetResult(V);
end;

procedure TAsyncFuture.DoSetExc(const E: IAsyncExc);
begin
  CheckPending;
  FExc := E;
  FState := fsFinished;
  ScheduleCallbacks;
  { set after the callbacks are queued, as in Python; a reader clears it }
  FLogTraceback := True;
end;

procedure TAsyncFuture.SetExc(const E: IAsyncExc);
begin
  DoSetExc(E);
end;

procedure TAsyncFuture.SetException(E: Exception);
var
  Box: IAsyncExc;
begin
  { the box owns the exception from here on }
  Box := TAsyncExc.Create(E);
  SetExc(Box);
end;

procedure TAsyncFuture.AddCallable(const Fn: IAsyncCallable;
  const Context: IAsyncContext);
var
  Item: TAsyncFutureCallback;
begin
  { already done: the callback is queued at once }
  if FState <> fsPending then
  begin
    GetLoop.CallCallable(Fn, Self, Context);
    Exit;
  end;
  Item.Fn := Fn;
  Item.Context := Context;
  if Context = nil then
    { the callback later sees the context variables as they are now }
    Item.Context := AsyncCopyContext;
  SetLength(FCallbacks, Length(FCallbacks) + 1);
  FCallbacks[High(FCallbacks)] := Item;
end;

procedure TAsyncFuture.AddDoneCallback(Fn: TAsyncDoneCallback;
  const Context: IAsyncContext);
begin
  AddCallable(TAsyncMethodCallable.Create(Fn), Context);
end;

procedure TAsyncFuture.AddDoneCallback(Fn: TAsyncNestedDone;
  const Context: IAsyncContext);
begin
  AddCallable(TNestedCallable.Create(Fn), Context);
end;

function TAsyncFuture.RemoveCallable(const Fn: IAsyncCallable): Integer;
var
  I, N: Integer;
begin
  N := 0;
  for I := 0 to High(FCallbacks) do
    { move the callbacks that stay to the front }
    if not FCallbacks[I].Fn.Same(Fn) then
    begin
      if N <> I then
        FCallbacks[N] := FCallbacks[I];
      Inc(N);
    end;
  { the number that was removed }
  Result := Length(FCallbacks) - N;
  SetLength(FCallbacks, N);
end;

function TAsyncFuture.RemoveDoneCallback(Fn: TAsyncDoneCallback): Integer;
var
  C: IAsyncCallable;
begin
  { methods are compared by code and object, so a new wrapper is equal to the
    old one }
  C := TAsyncMethodCallable.Create(Fn);
  Result := RemoveCallable(C);
end;

function TAsyncFuture.AwaitIt: TJsonValue;
var
  Keep: IAsyncFuture;
begin
  { keep the future alive while the coroutine waits }
  Keep := Self;
  if not Done then
    { give the future to the task, which goes on when it is done }
    SuspendOn(Keep);
  { going on without a result means that the loop was not asyncio's }
  if not Done then
    raise EPyRuntimeError.Create('await wasn''t used with future');
  Result := Keep.GetResult;
end;

procedure AsyncSetResultUnlessCancelled(const Fut: IAsyncFuture;
  const V: TJsonValue);
begin
  { the future may have been cancelled while the result was on its way }
  if not Fut.Cancelled then
    Fut.SetResult(V);
end;
