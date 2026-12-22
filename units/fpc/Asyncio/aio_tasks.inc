{ tasks.py, threads.py and staggered.py }

function RemoveFuture(var List: TAsyncFutureArray;
  const Fut: IAsyncFuture): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(List) do
    if List[I].Obj = Fut.Obj then
    begin
      Delete(List, I, 1);
      Exit(True);
    end;
  Result := False;
end;

procedure AddFuture(var List: TAsyncFutureArray; const Fut: IAsyncFuture);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)] := Fut;
end;

procedure RemoveTask(var List: TAsyncTaskArray; const Task: IAsyncFuture);
var
  I: Integer;
begin
  for I := 0 to High(List) do
    if List[I].Obj = Task.Obj then
    begin
      Delete(List, I, 1);
      Exit;
    end;
end;

procedure AddTask(var List: TAsyncTaskArray; const Task: IAsyncTask);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)] := Task;
end;

{ ---- Task ---- }

type
  TTaskStep = class(TAsyncCallable)
  private
    FTask: IAsyncTask;
    FExc: IAsyncExc;
  public
    constructor Create(const Task: IAsyncTask; const Exc: IAsyncExc);
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

constructor TTaskStep.Create(const Task: IAsyncTask; const Exc: IAsyncExc);
begin
  inherited Create;
  FTask := Task;
  FExc := Exc;
end;

procedure TTaskStep.Invoke(const Fut: IAsyncFuture);
begin
  FTask.TaskImpl.Step(FExc);
end;

function TTaskStep.Describe: string;
begin
  Result := 'Task.__step()';
  if FExc <> nil then
    Result := 'Task.__step(' + ShortRepr(FExc.Repr) + ')';
end;

constructor TAsyncTask.CreateTask(ALoop: TAsyncLoop; const ACoro: ICoroutine;
  const AName: string; const AContext: IAsyncContext; EagerStart_: Boolean);
begin
  inherited Create(ALoop);
  if ACoro = nil then
    raise EPyTypeError.Create('a coroutine was expected, got None');
  FCoro := ACoro;
  FName := AName;
  if AName = '' then
    FName := 'Task-' + IntToStr(InterlockedIncrement(AsyncTaskNameCounter));
  FContext := AContext;
  if FContext = nil then
    FContext := AsyncCopyContext;
  FLogDestroyPending := True;
  FNext := GetLoop.FFirstTask;
  if FNext <> nil then
    FNext.FPrev := Self;
  GetLoop.FFirstTask := Self;
  FRegistered := True;
  if EagerStart_ and GetLoop.IsRunning then
    EagerStart
  else
    StepSoon(nil);
end;

destructor TAsyncTask.Destroy;
var
  Context: TAsyncErrorContext;
begin
  if FRegistered and (FState = fsPending) and FLogDestroyPending and
    (GetLoop <> nil) then
  begin
    Context := AsyncErrorContext(
      'Task was destroyed but it is pending!', nil);
    AsyncAddText(Context, 'task', Repr);
    GetLoop.CallExceptionHandler(Context);
  end;
  Unlink;
  inherited Destroy;
end;

procedure TAsyncTask.Unlink;
begin
  if not FRegistered then
    Exit;
  FRegistered := False;
  if FNext <> nil then
    FNext.FPrev := FPrev;
  if FPrev <> nil then
    FPrev.FNext := FNext
  else if GetLoop <> nil then
    GetLoop.FFirstTask := FNext;
  FPrev := nil;
  FNext := nil;
end;

{ the loop goes away: ends the coroutine }
procedure TAsyncTask.Abandon;
var
  Keep: IAsyncTask;
  Context: TAsyncErrorContext;
  Waiter: IAsyncFuture;
begin
  Keep := Self;
  Unlink;
  if FLogDestroyPending then
  begin
    Context := AsyncErrorContext(
      'Task was destroyed but it is pending!', nil);
    AsyncAddText(Context, 'task', Repr);
    GetLoop.CallExceptionHandler(Context);
  end;
  Waiter := FFutWaiter;
  FFutWaiter := nil;
  if Waiter <> nil then
    Waiter.RemoveDoneCallback(@Wakeup);
  FState := fsCancelled;
  FCallbacks := nil;
  try
    FCoro.Close;
  except
    on E: Exception do
      LogGetLogger('asyncio').Error('Exception ignored in coroutine ' +
        FCoro.Name, [], LogKwExcInfo(LogExcInfo(AsyncExcName(E),
        E.Message)));
  end;
  Keep := nil;
end;

function TAsyncTask.ClassText: string;
begin
  Result := 'Task';
end;

function TAsyncTask.ReprInfo: TStringArray;
var
  Text: string;
begin
  Result := inherited ReprInfo;
  if (FCancelsRequested > 0) and not Done then
    Result[0] := 'cancelling';
  if FFutWaiter <> nil then
    Insert('wait_for=' + FFutWaiter.Repr, Result, 1);
  if FCoro <> nil then
  begin
    Text := ' running';
    if FCoro.Impl.State = csClosed then
      Text := ' done';
    Insert('coro=<' + FCoro.Name + '()' + Text + '>', Result, 1);
  end;
  Insert('name=' + PythonReprStr(FName), Result, 1);
end;

function TAsyncTask.Cancel(const Msg: string): Boolean;
begin
  FLogTraceback := False;
  if Done then
    Exit(False);
  Inc(FCancelsRequested);
  Result := True;
  if (FFutWaiter <> nil) and FFutWaiter.Cancel(Msg) then
    { the waiter will wake the task with the error }
    Exit;
  FMustCancel := True;
  FCancelMessage := Msg;
  FHasCancelMessage := Msg <> '';
end;

procedure TAsyncTask.SetResult(const V: TJsonValue);
begin
  raise EPyRuntimeError.Create('Task does not support set_result operation');
end;

procedure TAsyncTask.SetExc(const E: IAsyncExc);
begin
  raise EPyRuntimeError.Create(
    'Task does not support set_exception operation');
end;

function TAsyncTask.GetName: string;
begin
  Result := FName;
end;

procedure TAsyncTask.SetName(const Name: string);
begin
  FName := Name;
end;

function TAsyncTask.GetCoro: ICoroutine;
begin
  Result := FCoro;
end;

function TAsyncTask.GetContext: IAsyncContext;
begin
  Result := FContext;
end;

function TAsyncTask.Cancelling: Integer;
begin
  Result := FCancelsRequested;
end;

function TAsyncTask.Uncancel: Integer;
begin
  if FCancelsRequested > 0 then
    Dec(FCancelsRequested);
  Result := FCancelsRequested;
end;

function TAsyncTask.TaskImpl: TAsyncTask;
begin
  Result := Self;
end;

procedure TAsyncTask.StepSoon(const Thrown: IAsyncExc);
begin
  GetLoop.CallCallable(TTaskStep.Create(Self, Thrown), nil, FContext);
end;

procedure TAsyncTask.EagerRun(Arg: Pointer);
begin
  try
    StepRun(nil);
  except
    { not out of a constructor }
    FEagerExc := AsyncCaptureExc;
  end;
end;

procedure TAsyncTask.EagerStart;
var
  Before: TAsyncTask;
begin
  Before := GetLoop.FCurrentTask;
  GetLoop.FCurrentTask := Self;
  try
    FContext.Context.Run(@EagerRun, nil);
  finally
    GetLoop.FCurrentTask := Before;
    if Done then
      FCoro := nil;
  end;
end;

procedure TAsyncTask.Step(Thrown: IAsyncExc);
var
  Text: string;
  Loop: TAsyncLoop;
begin
  if Done then
  begin
    Text := 'None';
    if Thrown <> nil then
      Text := Thrown.Repr;
    raise EAsyncInvalidStateError.Create('_step(): already done: ' + Repr +
      ', ' + Text);
  end;
  if FMustCancel then
  begin
    if (Thrown = nil) or not (Thrown.Exc is EAsyncCancelledError) then
      Thrown := MakeCancelledError;
    FMustCancel := False;
  end;
  FFutWaiter := nil;
  Loop := GetLoop;
  if Loop.FCurrentTask <> nil then
    raise EPyRuntimeError.Create('Cannot enter into task ' + Repr +
      ' while another task ' + Loop.FCurrentTask.Repr +
      ' is being executed.');
  Loop.FCurrentTask := Self;
  try
    StepRun(Thrown);
  finally
    Loop.FCurrentTask := nil;
  end;
end;

procedure TAsyncTask.StepRun(const Thrown: IAsyncExc);
var
  Fut: IAsyncFuture;
  Error: IAsyncExc;
  Res: TAsyncStepResult;
begin
  try
    Res := FCoro.Impl.Step(Thrown, Fut);
    Error := FCoro.Impl.Error;
  except
    { a coroutine that runs or is used up }
    Res := srRaised;
    Error := AsyncCaptureExc;
  end;
  case Res of
    srReturned:
      begin
        Unlink;
        if FMustCancel then
        begin
          { cancelled just before it ended }
          FMustCancel := False;
          DoCancel(FCancelMessage, FHasCancelMessage);
        end
        else
          DoSetResult(FCoro.Impl.Value);
      end;
    srRaised:
      begin
        Unlink;
        if Error.Exc is EAsyncCancelledError then
        begin
          FCancelledExc := Error;
          DoCancel('', False);
        end
        else
        begin
          DoSetExc(Error);
          if AsyncIsBaseError(Error.Exc) then
            Error.RaiseIt;
        end;
      end;
    srYielded:
      if Fut = nil then
        StepSoon(nil)
      else if Fut.GetLoop <> GetLoop then
        StepSoon(TAsyncExc.Create(EPyRuntimeError.Create('Task ' + Repr +
          ' got Future ' + Fut.Repr + ' attached to a different loop')))
      else if Fut.Obj = Self then
        StepSoon(TAsyncExc.Create(EPyRuntimeError.Create(
          'Task cannot await on itself: ' + Repr)))
      else
      begin
        Fut.AddCallable(TAsyncMethodCallable.Create(@Wakeup, 'Task.__wakeup',
          IAsyncTask(Self)), FContext);
        FFutWaiter := Fut;
        if FMustCancel and Fut.Cancel(FCancelMessage) then
          FMustCancel := False;
      end;
  end;
end;

procedure TAsyncTask.Wakeup(const Fut: IAsyncFuture);
var
  Other: TAsyncFuture;
begin
  Other := Fut.Impl;
  if Other.FState = fsCancelled then
    Step(Other.MakeCancelledError)
  else
  begin
    Other.FLogTraceback := False;
    Step(Other.FExc);
  end;
end;

{ ---- making and finding tasks ---- }

function AsyncCreateTask(const What: ICoroutine; const Name: string;
  const Context: IAsyncContext): IAsyncTask;
begin
  Result := AsyncGetRunningLoop.CreateTask(What, '', Context);
  if Name <> '' then
    Result.SetName(Name);
end;

function AsyncEagerTaskFactory(Loop: TAsyncLoop; const What: ICoroutine;
  const Context: IAsyncContext): IAsyncTask;
begin
  Result := TAsyncTask.CreateTask(Loop, What, '', Context, True);
  if Result.TaskImpl.FEagerExc <> nil then
    Result.TaskImpl.FEagerExc.RaiseIt;
end;

function AsyncEnsureFuture(const What: IAwaitable; Loop: TAsyncLoop):
  IAsyncFuture;
var
  Item: ICoroutine;
begin
  if What.Obj is TAsyncFuture then
  begin
    Result := TAsyncFuture(What.Obj);
    if (Loop <> nil) and (Loop <> Result.GetLoop) then
      raise EPyValueError.Create('The future belongs to a different loop ' +
        'than the one specified as the loop argument');
    Exit;
  end;
  Item := What.Obj as TAsyncCoroutine;
  if Loop = nil then
    Loop := AsyncGetEventLoop;
  try
    Result := Loop.CreateTask(Item);
  except
    on E: EPyRuntimeError do
    begin
      Item.Close;
      raise;
    end;
  end;
end;

function AsyncCurrentTask(Loop: TAsyncLoop): IAsyncTask;
begin
  if Loop = nil then
    Loop := AsyncGetRunningLoop;
  Result := Loop.FCurrentTask;
end;

function AsyncAllTasks(Loop: TAsyncLoop): TAsyncTaskArray;
var
  Task: TAsyncTask;
  I, N: Integer;
begin
  if Loop = nil then
    Loop := AsyncGetRunningLoop;
  N := 0;
  Task := Loop.FFirstTask;
  while Task <> nil do
  begin
    if not Task.Done then
      Inc(N);
    Task := Task.FNext;
  end;
  Result := nil;
  SetLength(Result, N);
  Task := Loop.FFirstTask;
  for I := N - 1 downto 0 do
  begin
    while Task.Done do
      Task := Task.FNext;
    Result[I] := Task;
    Task := Task.FNext;
  end;
end;

{ ---- sleep ---- }

type
  TSetResult = class(TAsyncCallable)
  private
    FFut: IAsyncFuture;
    FValue: TJsonValue;
  public
    constructor Create(const Fut: IAsyncFuture; const V: TJsonValue);
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

constructor TSetResult.Create(const Fut: IAsyncFuture; const V: TJsonValue);
begin
  inherited Create;
  FFut := Fut;
  FValue := V;
end;

procedure TSetResult.Invoke(const Fut: IAsyncFuture);
begin
  AsyncSetResultUnlessCancelled(FFut, FValue);
end;

function TSetResult.Describe: string;
begin
  Result := '_set_result_unless_cancelled(' + ShortRepr(FFut.Repr) + ', ' +
    ShortValue(FValue) + ')';
end;

function AsyncSleep(Delay: Double; const Value: TJsonValue): TJsonValue;
var
  Loop: TAsyncLoop;
  Fut: IAsyncFuture;
  Timer: IAsyncHandle;
begin
  if Delay <= 0 then
  begin
    SuspendOn(nil);
    Exit(Value);
  end;
  Loop := AsyncGetRunningLoop;
  Fut := Loop.CreateFuture;
  Timer := Loop.CallCallableAt(Loop.Time + Delay, TSetResult.Create(Fut,
    Value), nil);
  try
    Result := Fut.AwaitIt;
  finally
    Timer.Cancel;
  end;
end;

procedure AsyncSleep(Delay: Double);
begin
  AsyncSleep(Delay, JsonNull);
end;

{ ---- gather ---- }

type
  TGatheringFuture = class(TAsyncFuture)
  private
    FChildren: TAsyncFutureArray;
    FCancelRequested: Boolean;
  protected
    function ClassText: string; override;
  public
    function Cancel(const Msg: string = ''): Boolean; override;
  end;

  { the closure of gather() }
  TGather = class(TInterfacedObject)
  private
    FOuter: IAsyncFuture;
    FChildren: TAsyncFutureArray;
    FCount, FFinished: Integer;
    FReturnExceptions: Boolean;
    procedure ChildDone(const Fut: IAsyncFuture);
  end;

function TGatheringFuture.ClassText: string;
begin
  Result := '_GatheringFuture';
end;

function TGatheringFuture.Cancel(const Msg: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  if Done then
    Exit;
  for I := 0 to High(FChildren) do
    if FChildren[I].Cancel(Msg) then
      Result := True;
  if Result then
    FCancelRequested := True;
end;

function CancelledValue(Fut: TAsyncFuture): TJsonValue;
var
  E: EAsyncCancelledError;
begin
  E := EAsyncCancelledError.Create(Fut.FCancelMessage);
  try
    E.HasArgs := True;
    Result := AsyncExcValue(E);
  finally
    E.Free;
  end;
end;

procedure TGather.ChildDone(const Fut: IAsyncFuture);
var
  Exc: IAsyncExc;
  Results: array of TJsonValue;
  I: Integer;
begin
  Inc(FFinished);
  if (FOuter = nil) or FOuter.Done then
  begin
    if not Fut.Cancelled then
      Fut.GetExc;
    Exit;
  end;
  if not FReturnExceptions then
  begin
    if Fut.Cancelled then
      Exc := Fut.Impl.MakeCancelledError
    else
      Exc := Fut.GetExc;
    if Exc <> nil then
    begin
      FOuter.SetExc(Exc);
      Exit;
    end;
  end;
  if FFinished < FCount then
    Exit;
  Results := nil;
  SetLength(Results, Length(FChildren));
  for I := 0 to High(FChildren) do
    if FChildren[I].Cancelled then
      Results[I] := CancelledValue(FChildren[I].Impl)
    else
    begin
      Exc := FChildren[I].GetExc;
      if Exc <> nil then
        Results[I] := AsyncExcValue(Exc.Exc)
      else
        Results[I] := FChildren[I].GetResult;
    end;
  if TGatheringFuture(FOuter.Impl).FCancelRequested then
    FOuter.SetExc(FChildren[High(FChildren)].Impl.MakeCancelledError)
  else
    FOuter.SetResult(JsonArray(Results));
end;

function AsyncGather(const What: array of IAwaitable;
  ReturnExceptions: Boolean): IAsyncFuture;
var
  Job: TGather;
  Keep: IInterface;
  Loop: TAsyncLoop;
  Outer: TGatheringFuture;
  Fut: IAsyncFuture;
  AtOnce: TAsyncFutureArray;
  I, J: Integer;
begin
  if Length(What) = 0 then
  begin
    Result := AsyncGetEventLoop.CreateFuture;
    Result.SetResult(JsonArray([]));
    Exit;
  end;
  Job := TGather.Create;
  Keep := Job;
  Job.FReturnExceptions := ReturnExceptions;
  AtOnce := nil;
  Loop := nil;
  for I := 0 to High(What) do
  begin
    J := 0;
    while What[J].Obj <> What[I].Obj do
      Inc(J);
    if J < I then
      Fut := Job.FChildren[J]
    else
    begin
      Fut := AsyncEnsureFuture(What[I], Loop);
      if Loop = nil then
        Loop := Fut.GetLoop;
      if (Fut.Obj <> What[I].Obj) and (Fut.Impl is TAsyncTask) then
        TAsyncTask(Fut.Impl).FLogDestroyPending := False;
      Inc(Job.FCount);
      if Fut.Done then
        AddFuture(AtOnce, Fut)
      else
        Fut.AddCallable(TAsyncMethodCallable.Create(@Job.ChildDone,
          'gather.<locals>._done_callback', Keep));
    end;
    AddFuture(Job.FChildren, Fut);
  end;
  Outer := TGatheringFuture.Create(Loop);
  Result := Outer;
  Outer.FChildren := Copy(Job.FChildren);
  Job.FOuter := Result;
  for I := 0 to High(AtOnce) do
    Job.ChildDone(AtOnce[I]);
end;

{ ---- wait ---- }

type
  TWaitJob = class(TInterfacedObject)
  private
    FWaiter: IAsyncFuture;
    FTimer: IAsyncHandle;
    FCounter: Integer;
    FReturnWhen: string;
    procedure OnDone(const Fut: IAsyncFuture);
    procedure Release(const Fut: IAsyncFuture);
  end;

procedure TWaitJob.Release(const Fut: IAsyncFuture);
begin
  if not FWaiter.Done then
    FWaiter.SetResult(JsonNull);
end;

procedure TWaitJob.OnDone(const Fut: IAsyncFuture);
begin
  Dec(FCounter);
  if (FCounter > 0) and (FReturnWhen <> FIRST_COMPLETED) then
  begin
    if (FReturnWhen <> FIRST_EXCEPTION) or Fut.Cancelled then
      Exit;
    if Fut.GetExc = nil then
      Exit;
  end;
  if FTimer <> nil then
    FTimer.Cancel;
  Release(nil);
end;

procedure AsyncWait(const What: array of IAsyncFuture; out Done,
  Pending: TAsyncFutureArray; Timeout: Double; const ReturnWhen: string);
var
  Loop: TAsyncLoop;
  Job: TWaitJob;
  Keep: IInterface;
  Callback: IAsyncCallable;
  All, Ended, Waiting: TAsyncFutureArray;
  I, J: Integer;
begin
  Done := nil;
  Pending := nil;
  if Length(What) = 0 then
    raise EPyValueError.Create('Set of Tasks/Futures is empty.');
  if (ReturnWhen <> FIRST_COMPLETED) and (ReturnWhen <> FIRST_EXCEPTION) and
    (ReturnWhen <> ALL_COMPLETED) then
    raise EPyValueError.Create('Invalid return_when value: ' + ReturnWhen);
  All := nil;
  for I := 0 to High(What) do
  begin
    J := 0;
    while What[J].Obj <> What[I].Obj do
      Inc(J);
    if J = I then
      AddFuture(All, What[I]);
  end;
  Loop := AsyncGetRunningLoop;
  Job := TWaitJob.Create;
  Keep := Job;
  Job.FWaiter := Loop.CreateFuture;
  Job.FCounter := Length(All);
  Job.FReturnWhen := ReturnWhen;
  if not IsNone(Timeout) then
    Job.FTimer := Loop.CallCallableAt(Loop.Time + Timeout,
      TAsyncMethodCallable.Create(@Job.Release, '_release_waiter', Keep),
      nil);
  Callback := TAsyncMethodCallable.Create(@Job.OnDone,
    '_wait.<locals>._on_completion', Keep);
  for I := 0 to High(All) do
    All[I].AddCallable(Callback);
  try
    Job.FWaiter.AwaitIt;
  finally
    if Job.FTimer <> nil then
      Job.FTimer.Cancel;
    for I := 0 to High(All) do
      All[I].RemoveCallable(Callback);
  end;
  Ended := nil;
  Waiting := nil;
  for I := 0 to High(All) do
    if All[I].Done then
      AddFuture(Ended, All[I])
    else
      AddFuture(Waiting, All[I]);
  Done := Ended;
  Pending := Waiting;
end;

procedure CancelAndWait(const Fut: IAsyncFuture);
var
  Job: TWaitJob;
  Keep: IInterface;
  Callback: IAsyncCallable;
begin
  Job := TWaitJob.Create;
  Keep := Job;
  Job.FWaiter := AsyncGetRunningLoop.CreateFuture;
  Callback := TAsyncMethodCallable.Create(@Job.Release, '_release_waiter',
    Keep);
  Fut.AddCallable(Callback);
  try
    Fut.Cancel;
    Job.FWaiter.AwaitIt;
  finally
    Fut.RemoveCallable(Callback);
  end;
end;

function AsyncWaitFor(const What: IAwaitable; Timeout: Double): TJsonValue;
var
  Fut: IAsyncFuture;
  T: TAsyncTimeout;
begin
  if not IsNone(Timeout) and (Timeout <= 0) then
  begin
    Fut := AsyncEnsureFuture(What);
    if Fut.Done then
      Exit(Fut.GetResult);
    CancelAndWait(Fut);
    try
      Result := Fut.GetResult;
    except
      on E: EAsyncCancelledError do
        raise EPyTimeoutError.Create('');
    end;
    Exit;
  end;
  T := AsyncTimeout(Timeout);
  try
    T.Enter;
    try
      Result := What.AwaitIt;
    except
      on E: Exception do
      begin
        T.Leave(E);
        raise;
      end;
    end;
    T.Leave(nil);
  finally
    T.Free;
  end;
end;

{ ---- shield ---- }

type
  TShield = class(TInterfacedObject)
  private
    FInner, FOuter: IAsyncFuture;
    FInnerCallback: IAsyncCallable;
    procedure InnerDone(const Fut: IAsyncFuture);
    procedure OuterDone(const Fut: IAsyncFuture);
  end;

procedure TShield.InnerDone(const Fut: IAsyncFuture);
var
  Exc: IAsyncExc;
begin
  FInnerCallback := nil;
  if FOuter.Cancelled then
  begin
    if not Fut.Cancelled then
      Fut.GetExc;
    Exit;
  end;
  if Fut.Cancelled then
  begin
    FOuter.Cancel;
    Exit;
  end;
  Exc := Fut.GetExc;
  if Exc <> nil then
    FOuter.SetExc(Exc)
  else
    FOuter.SetResult(Fut.GetResult);
end;

procedure TShield.OuterDone(const Fut: IAsyncFuture);
var
  Callback: IAsyncCallable;
begin
  Callback := FInnerCallback;
  FInnerCallback := nil;
  if (Callback <> nil) and not FInner.Done then
    FInner.RemoveCallable(Callback);
end;

function AsyncShield(const What: IAwaitable): IAsyncFuture;
var
  Job: TShield;
  Keep: IInterface;
  Inner: IAsyncFuture;
begin
  Inner := AsyncEnsureFuture(What);
  if Inner.Done then
    Exit(Inner);
  Result := Inner.GetLoop.CreateFuture;
  Job := TShield.Create;
  Keep := Job;
  Job.FInner := Inner;
  Job.FOuter := Result;
  Job.FInnerCallback := TAsyncMethodCallable.Create(@Job.InnerDone,
    'shield.<locals>._inner_done_callback', Keep);
  Inner.AddCallable(Job.FInnerCallback);
  Result.AddCallable(TAsyncMethodCallable.Create(@Job.OuterDone,
    'shield.<locals>._outer_done_callback', Keep));
end;

{ ---- as_completed ---- }

type
  { what the callbacks need; it may outlive the iterator }
  TCompletedJob = class(TInterfacedObject)
  private
    FAll, FTodo: TAsyncFutureArray;
    { the indexes in FAll of those that ended, -1 after a timeout }
    FDone: TAsyncQueue;
    FTimer: IAsyncHandle;
    FCallback: IAsyncCallable;
    procedure OnDone(const Fut: IAsyncFuture);
    procedure OnTimeout(const Fut: IAsyncFuture);
  public
    constructor Create;
    destructor Destroy; override;
  end;

constructor TCompletedJob.Create;
begin
  inherited Create;
  FDone := TAsyncQueue.Create;
end;

destructor TCompletedJob.Destroy;
begin
  FDone.Free;
  inherited Destroy;
end;

procedure TCompletedJob.OnDone(const Fut: IAsyncFuture);
var
  I: Integer;
begin
  if FTodo = nil then
    Exit;
  RemoveFuture(FTodo, Fut);
  I := 0;
  while FAll[I].Obj <> Fut.Obj do
    Inc(I);
  FDone.PutNowait(JsonInt(I));
  if (FTodo = nil) and (FTimer <> nil) then
    FTimer.Cancel;
end;

procedure TCompletedJob.OnTimeout(const Fut: IAsyncFuture);
var
  I: Integer;
begin
  for I := 0 to High(FTodo) do
  begin
    FTodo[I].RemoveCallable(FCallback);
    FDone.PutNowait(JsonInt(-1));
  end;
  FTodo := nil;
end;

constructor TAsyncAsCompleted.Create(const What: array of IAwaitable;
  Timeout: Double);
var
  Loop: TAsyncLoop;
  Job: TCompletedJob;
  I, J: Integer;
begin
  inherited Create;
  Job := TCompletedJob.Create;
  FKeep := Job;
  FJob := Job;
  Loop := AsyncGetEventLoop;
  for I := 0 to High(What) do
  begin
    J := 0;
    while What[J].Obj <> What[I].Obj do
      Inc(J);
    if J = I then
      AddFuture(Job.FAll, AsyncEnsureFuture(What[I], Loop));
  end;
  Job.FTodo := Copy(Job.FAll);
  Job.FCallback := TAsyncMethodCallable.Create(@Job.OnDone,
    'as_completed.<locals>._on_completion', FKeep);
  for I := 0 to High(Job.FAll) do
    Job.FAll[I].AddCallable(Job.FCallback);
  if (Job.FTodo <> nil) and not IsNone(Timeout) then
    Job.FTimer := Loop.CallCallableAt(Loop.Time + Timeout,
      TAsyncMethodCallable.Create(@Job.OnTimeout,
      'as_completed.<locals>._on_timeout', FKeep), nil);
  FLeft := Length(Job.FAll);
end;

destructor TAsyncAsCompleted.Destroy;
var
  Job: TCompletedJob;
  I: Integer;
begin
  Job := TCompletedJob(FJob);
  if Job <> nil then
  begin
    if Job.FTimer <> nil then
      Job.FTimer.Cancel;
    Job.FTimer := nil;
    for I := 0 to High(Job.FTodo) do
      Job.FTodo[I].RemoveCallable(Job.FCallback);
    Job.FTodo := nil;
    Job.FCallback := nil;
  end;
  inherited Destroy;
end;

function TAsyncAsCompleted.Next(out Value: TJsonValue): Boolean;
var
  Job: TCompletedJob;
  I: Integer;
begin
  Value := JsonNull;
  Result := FLeft > 0;
  if not Result then
    Exit;
  Dec(FLeft);
  Job := TCompletedJob(FJob);
  I := Job.FDone.Get.IntValue;
  if I < 0 then
    raise EPyTimeoutError.Create('');
  Value := Job.FAll[I].GetResult;
end;

{ ---- threads ---- }

type
  { the future of run_coroutine_threadsafe() }
  TRemote = class(TInterfacedObject, IAsyncRemote)
  private
    FFuture: Futures.TFuture;
    FCoro: ICoroutine;
    FRef: IAsyncLoopRef;
    FSource: IAsyncFuture;
    FExc: IAsyncExc;
    procedure Start(const Fut: IAsyncFuture);
    procedure SourceDone(const Fut: IAsyncFuture);
    procedure DestDone(F: Futures.TFuture);
    procedure CancelSource(const Fut: IAsyncFuture);
  public
    constructor Create(const What: ICoroutine; Loop: TAsyncLoop);
    destructor Destroy; override;
    function Future: Futures.TFuture;
    function GetResult(Timeout: Double = ASYNC_NONE): TJsonValue;
    function Cancel: Boolean;
    function Done: Boolean;
  end;

constructor TRemote.Create(const What: ICoroutine; Loop: TAsyncLoop);
begin
  inherited Create;
  FCoro := What;
  FRef := Loop.FRef;
  FFuture := Futures.TFuture.Create;
end;

destructor TRemote.Destroy;
begin
  FFuture.Free;
  inherited Destroy;
end;

{ in the loop }
procedure TRemote.Start(const Fut: IAsyncFuture);
begin
  try
    FSource := AsyncEnsureFuture(FCoro, FRef.Loop);
    FCoro := nil;
    FFuture.AddDoneCallback(@DestDone);
    FSource.AddCallable(TAsyncMethodCallable.Create(@SourceDone,
      '_chain_future.<locals>._call_set_state', IAsyncRemote(Self)));
  except
    on E: Exception do
    begin
      if not AsyncIsBaseError(E) and FFuture.SetRunningOrNotifyCancel then
      begin
        FExc := AsyncBoxCopy(E);
        FFuture.SetException(AsyncExcName(E), E.Message);
      end;
      raise;
    end;
  end;
end;

procedure TRemote.SourceDone(const Fut: IAsyncFuture);
begin
  FSource := nil;
  if Fut.Cancelled then
    FFuture.Cancel;
  if not FFuture.SetRunningOrNotifyCancel then
    Exit;
  FExc := Fut.GetExc;
  if FExc <> nil then
    FFuture.SetException(AsyncExcName(FExc.Exc), FExc.Exc.Message)
  else
    FFuture.SetResult(Fut.GetResult);
end;

{ in any thread }
procedure TRemote.DestDone(F: Futures.TFuture);
begin
  if F.Cancelled then
    FRef.Post(TAsyncMethodCallable.Create(@CancelSource, 'Task.cancel',
      IAsyncRemote(Self)), nil);
end;

procedure TRemote.CancelSource(const Fut: IAsyncFuture);
begin
  if FSource <> nil then
    FSource.Cancel;
end;

function TRemote.Future: Futures.TFuture;
begin
  Result := FFuture;
end;

function TRemote.GetResult(Timeout: Double): TJsonValue;
begin
  if (FFuture.GetException(Timeout).Present) and (FExc <> nil) then
    FExc.RaiseIt;
  Result := FFuture.GetResult;
end;

function TRemote.Cancel: Boolean;
begin
  Result := FFuture.Cancel;
end;

function TRemote.Done: Boolean;
begin
  Result := FFuture.Done;
end;

function AsyncRunCoroutineThreadsafe(const What: ICoroutine;
  Loop: TAsyncLoop): IAsyncRemote;
var
  Job: TRemote;
begin
  Loop.CheckClosed;
  Job := TRemote.Create(What, Loop);
  Result := Job;
  Loop.CallCallable(TAsyncMethodCallable.Create(@Job.Start,
    'run_coroutine_threadsafe.<locals>.callback', Result), nil);
  Loop.WriteToSelf;
end;

function AsyncToThread(const Fn: TAsyncFn): TJsonValue;
begin
  Result := AsyncGetRunningLoop.StartJob(nil, Fn, AsyncCopyContext).AwaitIt;
end;

{ ---- staggered_race ---- }

type
  TRace = class
  private
    FFns: TAsyncFnArray;
    FNextFn: Integer;
    FDelay: Double;
    FLoop: TAsyncLoop;
    FEvents: array of TAsyncEvent;
    FRunning: TAsyncTaskArray;
    FUnhandled: TAsyncExcArray;
    FCompleted: IAsyncFuture;
    FRes: TAsyncRaceResult;
    function NewEvent: Integer;
    procedure TaskDone(const Fut: IAsyncFuture);
    function RunOne(const Args: TJsonValue): TJsonValue;
    procedure StartOne(OkToStart, PreviousFailed: Integer);
  public
    destructor Destroy; override;
    procedure Run;
  end;

destructor TRace.Destroy;
var
  I: Integer;
begin
  for I := 0 to High(FEvents) do
    FEvents[I].Free;
  inherited Destroy;
end;

function TRace.NewEvent: Integer;
begin
  Result := Length(FEvents);
  SetLength(FEvents, Result + 1);
  FEvents[Result] := TAsyncEvent.Create;
end;

procedure TRace.TaskDone(const Fut: IAsyncFuture);
var
  Exc: IAsyncExc;
begin
  RemoveTask(FRunning, Fut);
  if (FCompleted <> nil) and not FCompleted.Done and (FRunning = nil) then
    FCompleted.SetResult(JsonNull);
  if Fut.Cancelled then
    Exit;
  Exc := Fut.GetExc;
  if Exc = nil then
    Exit;
  SetLength(FUnhandled, Length(FUnhandled) + 1);
  FUnhandled[High(FUnhandled)] := Exc;
end;

procedure TRace.StartOne(OkToStart, PreviousFailed: Integer);
var
  Task: IAsyncTask;
begin
  Task := FLoop.CreateTask(Coro(@RunOne, [OkToStart, PreviousFailed],
    'staggered_race.<locals>.run_one_coro'));
  AddTask(FRunning, Task);
  Task.AddCallable(TAsyncMethodCallable.Create(@TaskDone,
    'staggered_race.<locals>.task_done'));
end;

type
  { waits for an event with a time limit }
  TEventWait = class
    Event: TAsyncEvent;
    procedure Run;
  end;

procedure TEventWait.Run;
begin
  Event.Wait;
end;

function TRace.RunOne(const Args: TJsonValue): TJsonValue;
var
  This, Failed, NextOk, I: Integer;
  Waiting: TEventWait;
  Task: IAsyncTask;
  Exc: IAsyncExc;
begin
  Result := JsonNull;
  FEvents[Args.Items[0].IntValue].Wait;
  if Args.Items[1].IntValue >= 0 then
  begin
    Waiting := TEventWait.Create;
    try
      Waiting.Event := FEvents[Args.Items[1].IntValue];
      try
        AsyncWaitFor(Coro(@Waiting.Run, 'Event.wait'), FDelay);
      except
        on E: EPyTimeoutError do ;
      end;
    finally
      Waiting.Free;
    end;
  end;
  if FNextFn > High(FFns) then
    Exit;
  This := FNextFn;
  Inc(FNextFn);
  Failed := NewEvent;
  NextOk := NewEvent;
  StartOne(NextOk, Failed);
  FEvents[NextOk].SetEvent;
  SetLength(FRes.Exceptions, This + 1);
  try
    Result := AsyncCall(FFns[This]);
  except
    on E: Exception do
    begin
      if AsyncIsBaseError(E) then
        raise;
      Exc := AsyncBoxCopy(E);
    end;
  end;
  if Exc <> nil then
  begin
    FRes.Exceptions[This] := Exc;
    FEvents[Failed].SetEvent;
    Exit;
  end;
  if FRes.Winner >= 0 then
    { it did not wait after it was cancelled }
    raise EPyAssertionError.Create('');
  FRes.Winner := This;
  FRes.Value := Result;
  Result := JsonNull;
  Task := AsyncCurrentTask(FLoop);
  for I := 0 to High(FRunning) do
    if FRunning[I].Obj <> Task.Obj then
      FRunning[I].Cancel;
end;

procedure TRace.Run;
var
  Propagate: IAsyncExc;
  First, I: Integer;
begin
  First := NewEvent;
  StartOne(First, -1);
  FEvents[First].SetEvent;
  while FRunning <> nil do
  begin
    FCompleted := FLoop.CreateFuture;
    try
      FCompleted.AwaitIt;
    except
      on E: EAsyncCancelledError do
      begin
        Propagate := AsyncBoxCopy(E);
        for I := 0 to High(FRunning) do
          FRunning[I].Cancel(E.Message);
      end;
    end;
    FCompleted := nil;
  end;
  if FUnhandled <> nil then
    raise EAsyncExceptionGroup.CreateGroup('staggered race failed',
      FUnhandled);
  if Propagate <> nil then
    Propagate.RaiseIt;
end;

function AsyncStaggeredRace(const Fns: array of TAsyncFn; Delay: Double):
  TAsyncRaceResult;
var
  Race: TRace;
  I: Integer;
begin
  Race := TRace.Create;
  try
    Race.FLoop := AsyncGetRunningLoop;
    Race.FDelay := Delay;
    Race.FRes.Winner := -1;
    Race.FRes.Value := JsonNull;
    SetLength(Race.FFns, Length(Fns));
    for I := 0 to High(Fns) do
      Race.FFns[I] := Fns[I];
    Race.Run;
    Result := Race.FRes;
  finally
    Race.Free;
  end;
end;
