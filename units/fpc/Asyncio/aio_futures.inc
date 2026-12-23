{ futures.py and base_futures.py }

var
  RefLock: TRTLCriticalSection;

type
  TLoopRef = class(TInterfacedObject, IAsyncLoopRef)
  private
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
begin
  EnterCriticalSection(RefLock);
  try
    Result := (FLoop <> nil) and not FLoop.FClosed;
    if Result then
    begin
      FLoop.CallCallable(Fn, Fut);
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
  FRef := ALoop.FRef;
  FResult := JsonNull;
end;

destructor TAsyncFuture.Destroy;
var
  Context: TAsyncErrorContext;
begin
  if FLogTraceback and (FExc <> nil) then
  begin
    Context := AsyncErrorContext(ClassText + ' exception was never retrieved',
      FExc.Exc);
    AsyncAddText(Context, 'future', Repr);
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
  AddString(Result, States[FState]);
  if FState = fsFinished then
    if FExc <> nil then
      AddString(Result, 'exception=' + FExc.Repr)
    else
      AddString(Result, 'result=' + ShortValue(FResult));
  N := Length(FCallbacks);
  if N > 0 then
  begin
    Text := FCallbacks[0].Fn.Describe;
    if N > 2 then
      Text := Text + ', <' + IntToStr(N - 2) + ' more>';
    if N > 1 then
      Text := Text + ', ' + FCallbacks[N - 1].Fn.Describe;
    AddString(Result, 'cb=[' + Text + ']');
  end;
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
  if FCancelledExc <> nil then
  begin
    Result := FCancelledExc;
    FCancelledExc := nil;
    Exit;
  end;
  E := EAsyncCancelledError.Create(FCancelMessage);
  E.HasArgs := FHasCancelMessage;
  Result := TAsyncExc.Create(E);
end;

function TAsyncFuture.DoCancel(const Msg: string; HasMsg: Boolean): Boolean;
begin
  FLogTraceback := False;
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
  List := FCallbacks;
  FCallbacks := nil;
  for I := 0 to High(List) do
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
  Box := TAsyncExc.Create(E);
  SetExc(Box);
end;

procedure TAsyncFuture.AddCallable(const Fn: IAsyncCallable;
  const Context: IAsyncContext);
var
  Item: TAsyncFutureCallback;
begin
  if FState <> fsPending then
  begin
    GetLoop.CallCallable(Fn, Self, Context);
    Exit;
  end;
  Item.Fn := Fn;
  Item.Context := Context;
  if Context = nil then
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
    if not FCallbacks[I].Fn.Same(Fn) then
    begin
      if N <> I then
        FCallbacks[N] := FCallbacks[I];
      Inc(N);
    end;
  Result := Length(FCallbacks) - N;
  SetLength(FCallbacks, N);
end;

function TAsyncFuture.RemoveDoneCallback(Fn: TAsyncDoneCallback): Integer;
var
  C: IAsyncCallable;
begin
  C := TAsyncMethodCallable.Create(Fn);
  Result := RemoveCallable(C);
end;

function TAsyncFuture.AwaitIt: TJsonValue;
var
  Keep: IAsyncFuture;
begin
  Keep := Self;
  if not Done then
    SuspendOn(Keep);
  if not Done then
    raise EPyRuntimeError.Create('await wasn''t used with future');
  Result := Keep.GetResult;
end;

procedure AsyncSetResultUnlessCancelled(const Fut: IAsyncFuture;
  const V: TJsonValue);
begin
  if not Fut.Cancelled then
    Fut.SetResult(V);
end;
