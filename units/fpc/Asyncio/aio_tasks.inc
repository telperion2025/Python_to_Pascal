{ tasks.py, threads.py and staggered.py }

function RemoveFuture(var List: TAsyncFutureArray;
  const Fut: IAsyncFuture): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(List) do
    { compare the objects, as two interfaces to one object may differ }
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
    function TaskText: string; override;
  end;

constructor TTaskStep.Create(const Task: IAsyncTask; const Exc: IAsyncExc);
begin
  inherited Create;
  FTask := Task;
  FExc := Exc;
end;

procedure TTaskStep.Invoke(const Fut: IAsyncFuture);
begin
  { Step raises the exception in the coroutine, when there is one }
  FTask.TaskImpl.Step(FExc);
end;

function TTaskStep.Describe: string;
begin
  Result := 'Task.__step()';
  if FExc <> nil then
    Result := 'Task.__step(' + ShortRepr(AsyncExcRepr(FExc.Exc)) + ')';
end;

function TTaskStep.TaskText: string;
begin
  Result := FTask.Repr;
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
    { names count up through the whole program, as in Python }
    FName := 'Task-' + IntToStr(InterlockedIncrement(AsyncTaskNameCounter));
  FContext := AContext;
  if FContext = nil then
    FContext := AsyncCopyContext;
  FLogDestroyPending := True;
  { put it at the front of the list of all tasks of the loop }
  FNext := GetLoop.FFirstTask;
  if FNext <> nil then
    FNext.FPrev := Self;
  GetLoop.FFirstTask := Self;
  FRegistered := True;
  { an eager task runs at once up to its first wait }
  if EagerStart_ and GetLoop.IsRunning then
    EagerStart
  else
    { any other one starts in the next round of the loop }
    StepSoon(nil);
end;

destructor TAsyncTask.Destroy;
var
  Context: TAsyncErrorContext;
begin
  { nobody holds the task any more, and it has not ended }
  if FRegistered and (FState = fsPending) and FLogDestroyPending and
    (GetLoop <> nil) then
  begin
    Context := AsyncErrorContext(
      'Task was destroyed but it is pending!', nil);
    AsyncAddText(Context, 'task', Repr);
    AddFrames(Context, 'source_traceback', FSourceTraceback);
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
  { take it out of the list, which is linked both ways }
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
  { a reference, as the calls below may drop the last one }
  Keep := Self;
  Unlink;
  if FLogDestroyPending then
  begin
    Context := AsyncErrorContext(
      'Task was destroyed but it is pending!', nil);
    AsyncAddText(Context, 'task', Repr);
    AddFrames(Context, 'source_traceback', FSourceTraceback);
    GetLoop.CallExceptionHandler(Context);
  end;
  Waiter := FFutWaiter;
  FFutWaiter := nil;
  { what it waits for must not wake it later }
  if Waiter <> nil then
    Waiter.RemoveDoneCallback(@Wakeup);
  { set by hand, so that no callback runs }
  FState := fsCancelled;
  FCallbacks := nil;
  try
    { let the finally blocks of the coroutine run }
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
  { replaces the word "pending" }
  if (FCancelsRequested > 0) and not Done then
    Result[0] := 'cancelling';
  { each one goes to place 1, so the last one inserted comes first }
  if FFutWaiter <> nil then
    Insert('wait_for=' + FFutWaiter.Repr, Result, 1);
  if FCoro <> nil then
  begin
    Text := ' running';
    if FCoro.Impl.State = csClosed then
      Text := ' done';
    { a step of an asynchronous generator has no code to tell it by }
    if FCoro.Name[1] = '<' then
      Text := '';
    Insert('coro=<' + FCoro.Name + '()' + Text + '>', Result, 1);
  end;
  Insert('name=' + PythonReprStr(FName), Result, 1);
end;

function TAsyncTask.Cancel(const Msg: string): Boolean;
begin
  { somebody takes care of the task, so do not log its error }
  FLogTraceback := False;
  if Done then
    Exit(False);
  { a request counts even when the task catches it }
  Inc(FCancelsRequested);
  Result := True;
  if (FFutWaiter <> nil) and FFutWaiter.Cancel(Msg) then
    { the waiter will wake the task with the error }
    Exit;
  { it runs or is about to run: raise the error in the next step }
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

{ where the code of a function begins }
function FnCode(const Fn: TAsyncFn): CodePointer;
begin
  Result := nil;
  case Fn.Kind of
    fkProc: Result := TMethod(Fn.Proc).Code;
    fkFunc: Result := TMethod(Fn.Func).Code;
    { a nested procedure is a record of its code and its frame }
    fkNestedProc: Result := PCodePointer(@Fn.NestedProc)^;
    fkNestedFunc: Result := PCodePointer(@Fn.NestedFunc)^;
    fkNone: ;
  end;
end;

function TAsyncTask.GetStack(Limit: Integer): TAsyncFrames;
begin
  Result := nil;
  if (FCoro = nil) or (Done and (FExc = nil)) then
    Exit;
  case FCoro.Impl.FState of
    csCreated:
      begin
        { its first line }
        SetLength(Result, 1);
        Result[0] := FnCode(FCoro.Impl.FFn);
      end;
    csRunning: Result := CaptureFrames(1, 64);
  else
    Result := FCoro.Impl.FFrames;
  end;
  { of a coroutine that waits Python leaves out the outer frames, of an
    error the inner ones }
  if (Limit >= 0) and (Length(Result) > Limit) then
    if Done then
      Result := Copy(Result, 0, Limit)
    else
      Result := Copy(Result, Length(Result) - Limit, Limit);
end;

function TAsyncTask.FormatStack(Limit: Integer): string;
var
  Frames: TAsyncFrames;
begin
  Frames := GetStack(Limit);
  if Frames = nil then
    Result := 'No stack for ' + Repr + #10
  else if FExc <> nil then
    Result := 'Traceback for ' + Repr + ' (most recent call last):'#10
  else
    Result := 'Stack for ' + Repr + ' (most recent call last):'#10;
  Result := Result + AsyncFormatFrames(Frames);
  if FExc = nil then
    Exit;
  { format_exception_only }
  Result := Result + AsyncExcName(FExc.Exc);
  if FExc.Exc.Message <> '' then
    Result := Result + ': ' + FExc.Exc.Message;
  Result := Result + #10;
end;

procedure TAsyncTask.PrintStack(Limit: Integer);
begin
  Write(StdErr, FormatStack(Limit));
  Flush(StdErr);
end;

function TAsyncTask.TaskImpl: TAsyncTask;
begin
  Result := Self;
end;

procedure TAsyncTask.StepSoon(const Thrown: IAsyncExc);
begin
  { the loop calls the step, never the caller itself }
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
  { an eager task may start inside a step of another one }
  Before := GetLoop.FCurrentTask;
  GetLoop.FCurrentTask := Self;
  try
    FContext.Context.Run(@EagerRun, nil);
  finally
    GetLoop.FCurrentTask := Before;
    if Done then
      { it ended without a wait, so the coroutine is not needed }
      FCoro := nil;
  end;
end;

procedure TAsyncTask.Step(Thrown: IAsyncExc);
var
  Text: string;
  Loop: TAsyncLoop;
begin
  { a task that has ended must not be stepped }
  if Done then
  begin
    Text := 'None';
    if Thrown <> nil then
      Text := AsyncExcRepr(Thrown.Exc);
    raise EAsyncInvalidStateError.Create('_step(): already done: ' + Repr +
      ', ' + Text);
  end;
  { a cancellation goes first, unless the error is one already }
  if FMustCancel then
  begin
    if (Thrown = nil) or not (Thrown.Exc is EAsyncCancelledError) then
      Thrown := MakeCancelledError;
    FMustCancel := False;
  end;
  FFutWaiter := nil;
  Loop := GetLoop;
  { two tasks cannot run at the same time in one loop }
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
    { run the coroutine until it waits or ends }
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
          { kept, so that the one who waits sees the same exception }
          FCancelledExc := Error;
          DoCancel('', False);
        end
        else
        begin
          DoSetExc(Error);
          { KeyboardInterrupt also has to leave the loop }
          if AsyncIsBaseError(Error.Exc) then
            Error.RaiseIt;
        end;
      end;
    srYielded:
      { a bare yield: let the others run and go on in the next round }
      if Fut = nil then
        StepSoon(nil)
      { waiting for this would never end, or end in the wrong thread }
      else if Fut.GetLoop <> GetLoop then
        StepSoon(TAsyncExc.Create(EPyRuntimeError.Create('Task ' + Repr +
          ' got Future ' + Fut.Repr + ' attached to a different loop')))
      { it would wait for itself for ever }
      else if Fut.Obj = Self then
        StepSoon(TAsyncExc.Create(EPyRuntimeError.Create(
          'Task cannot await on itself: ' + Repr)))
      else
      begin
        { go on when the future is done }
        Fut.AddCallable(TAsyncMethodCallable.Create(@Wakeup, 'Task.__wakeup',
          IAsyncTask(Self)), FContext);
        FFutWaiter := Fut;
        { cancelled in the meantime: pass it on to what it waits for }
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
    { let the task see the cancellation, with its message }
    Step(Other.MakeCancelledError)
  else
  begin
    { the task gets the error, so it need not be logged }
    Other.FLogTraceback := False;
    Step(Other.FExc);
  end;
end;

{ ---- making and finding tasks ---- }

function AsyncCreateTask(const What: ICoroutine; const Name: string;
  const Context: IAsyncContext): IAsyncTask;
begin
  { the name is set afterwards, as a factory may make the task }
  Result := AsyncGetRunningLoop.CreateTask(What, '', Context);
  if Name <> '' then
    Result.SetName(Name);
end;

function AsyncEagerTaskFactory(Loop: TAsyncLoop; const What: ICoroutine;
  const Context: IAsyncContext): IAsyncTask;
begin
  Result := TAsyncTask.CreateTask(Loop, What, '', Context, True);
  { raise now what the constructor had to keep }
  if Result.TaskImpl.FEagerExc <> nil then
    Result.TaskImpl.FEagerExc.RaiseIt;
end;

function AsyncEnsureFuture(const What: IAwaitable; Loop: TAsyncLoop):
  IAsyncFuture;
var
  Item: ICoroutine;
begin
  { a future or a task is used as it is }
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
      { it will never run, so end it; that also stops the warning }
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
  { count first, so that the array is made once }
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
  { the newest is first in the list, so fill from the end }
  for I := N - 1 downto 0 do
  begin
    while Task.Done do
      { a task that ended is skipped }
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
  { the sleeping task may have been cancelled in the meantime }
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
    { only gives way to the others for one round }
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
    { cancelled before the time was up }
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
  { cancelling the whole cancels each part }
  for I := 0 to High(FChildren) do
    if FChildren[I].Cancel(Msg) then
      Result := True;
  if Result then
    { the parts end later; the result is set when the last one has ended }
    FCancelRequested := True;
end;

function CancelledValue(Fut: TAsyncFuture): TJsonValue;
var
  E: EAsyncCancelledError;
begin
  E := EAsyncCancelledError.Create(Fut.FCancelMessage);
  try
    { shown as CancelledError('') }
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
  { the whole has ended already, by an error or by a cancellation }
  if (FOuter = nil) or FOuter.Done then
  begin
    if not Fut.Cancelled then
      { mark the error as seen }
      Fut.GetExc;
    Exit;
  end;
  if not FReturnExceptions then
  begin
    { the first error ends the whole; the other parts go on }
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
  { wait for the others }
  if FFinished < FCount then
    Exit;
  Results := nil;
  SetLength(Results, Length(FChildren));
  { the results come in the order of the arguments, not of ending }
  for I := 0 to High(FChildren) do
    if FChildren[I].Cancelled then
      { with ReturnExceptions an error is a result like any other }
      Results[I] := CancelledValue(FChildren[I].Impl)
    else
    begin
      Exc := FChildren[I].GetExc;
      if Exc <> nil then
        Results[I] := AsyncExcValue(Exc.Exc)
      else
        Results[I] := FChildren[I].GetResult;
    end;
  { cancelled as a whole, even when the parts gave results }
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
    { nothing to wait for, so it is done at once }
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
    { the same thing given twice is waited for only once }
    while What[J].Obj <> What[I].Obj do
      Inc(J);
    if J < I then
      Fut := Job.FChildren[J]
    else
    begin
      Fut := AsyncEnsureFuture(What[I], Loop);
      { the first one decides which loop all must belong to }
      if Loop = nil then
        Loop := Fut.GetLoop;
      { a task made here belongs to the gathering, so no message for it alone
        }
      if (Fut.Obj <> What[I].Obj) and (Fut.Impl is TAsyncTask) then
        TAsyncTask(Fut.Impl).FLogDestroyPending := False;
      Inc(Job.FCount);
      { called below, once the outer future exists }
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
  { runs for the timeout as well as for the last future }
  if not FWaiter.Done then
    FWaiter.SetResult(JsonNull);
end;

procedure TWaitJob.OnDone(const Fut: IAsyncFuture);
begin
  Dec(FCounter);
  { there are some left, and the first one is not enough }
  if (FCounter > 0) and (FReturnWhen <> FIRST_COMPLETED) then
  begin
    if (FReturnWhen <> FIRST_EXCEPTION) or Fut.Cancelled then
      Exit;
    { ended well, so go on waiting for an error }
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
    { each future once, as in a set }
    if J = I then
      AddFuture(All, What[I]);
  end;
  Loop := AsyncGetRunningLoop;
  Job := TWaitJob.Create;
  Keep := Job;
  Job.FWaiter := Loop.CreateFuture;
  Job.FCounter := Length(All);
  Job.FReturnWhen := ReturnWhen;
  { the time limit wakes the waiter too }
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
  { also when the waiting task is cancelled }
  finally
    if Job.FTimer <> nil then
      Job.FTimer.Cancel;
    { the futures go on, only the watching ends }
    for I := 0 to High(All) do
      All[I].RemoveCallable(Callback);
  end;
  Ended := nil;
  Waiting := nil;
  { sort them by what they are now }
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
  { waits until the cancelled one has really ended }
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
  { no time at all: take what is there or cancel it }
  if not IsNone(Timeout) and (Timeout <= 0) then
  begin
    Fut := AsyncEnsureFuture(What);
    { done already, so the time does not matter }
    if Fut.Done then
      Exit(Fut.GetResult);
    CancelAndWait(Fut);
    try
      { it may have ended with a result all the same }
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
    { wait inside a Timeout object, which does the counting }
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
  { the outer one was given up; the inner one ended alone }
  if FOuter.Cancelled then
  begin
    if not Fut.Cancelled then
      { mark the error as seen }
      Fut.GetExc;
    Exit;
  end;
  if Fut.Cancelled then
  begin
    { a cancelled inner future cancels the outer one }
    FOuter.Cancel;
    Exit;
  end;
  Exc := Fut.GetExc;
  if Exc <> nil then
    { pass the error or the result on }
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
  { stop watching; the inner one is not touched, that is the point }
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
  { nothing left to protect }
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
  { a timeout has emptied the list }
  if FTodo = nil then
    Exit;
  RemoveFuture(FTodo, Fut);
  I := 0;
  { the place in the full list is what the queue carries }
  while FAll[I].Obj <> Fut.Obj do
    Inc(I);
  FDone.PutNowait(JsonInt(I));
  { all have ended, so the time limit is not needed }
  if (FTodo = nil) and (FTimer <> nil) then
    FTimer.Cancel;
end;

procedure TCompletedJob.OnTimeout(const Fut: IAsyncFuture);
var
  I: Integer;
begin
  { one mark for each that is missing, so every Next ends }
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
    { each one once }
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
      { the timer holds the job, so it would live until the time is up }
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
  { all of them were handed out }
  if not Result then
    Exit;
  { even a timeout uses one up }
  Dec(FLeft);
  Job := TCompletedJob(FJob);
  { waits until one of them ends }
  I := Job.FDone.Get.IntValue;
  if I < 0 then
    raise EPyTimeoutError.Create('');
  { gives the result or raises the error of that one }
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
      { the caller in the other thread learns of the failure as well }
      if not AsyncIsBaseError(E) and FFuture.SetRunningOrNotifyCancel then
      begin
        { the full exception stays here, as TFuture keeps only name and text }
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
    { pass the cancellation on }
    FFuture.Cancel;
  { False when the caller cancelled it already }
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
  { cancelled by the caller: cancel the task too, in its own loop }
  if F.Cancelled then
    FRef.Post(TAsyncMethodCallable.Create(@CancelSource, 'Task.cancel',
      IAsyncRemote(Self)), nil);
end;

procedure TRemote.CancelSource(const Fut: IAsyncFuture);
begin
  { nil when the task has ended }
  if FSource <> nil then
    FSource.Cancel;
end;

function TRemote.Future: Futures.TFuture;
begin
  Result := FFuture;
end;

function TRemote.GetResult(Timeout: Double): TJsonValue;
begin
  { raise the exception itself rather than a copy of its text }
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
  { the task has to be made in the thread of the loop }
  Loop.CallCallable(TAsyncMethodCallable.Create(@Job.Start,
    'run_coroutine_threadsafe.<locals>.callback', Result), nil);
  Loop.WriteToSelf;
end;

function AsyncToThread(const Fn: TAsyncFn): TJsonValue;
begin
  { the thread sees the context variables of the caller }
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
  { the events are kept until the race is over, as tasks may still wait }
  FEvents[Result] := TAsyncEvent.Create;
end;

procedure TRace.TaskDone(const Fut: IAsyncFuture);
var
  Exc: IAsyncExc;
begin
  RemoveTask(FRunning, Fut);
  { the last task has ended, so wake Run }
  if (FCompleted <> nil) and not FCompleted.Done and (FRunning = nil) then
    FCompleted.SetResult(JsonNull);
  if Fut.Cancelled then
    Exit;
  Exc := Fut.GetExc;
  { RunOne catches normal errors, so this one was not expected }
  if Exc = nil then
    Exit;
  SetLength(FUnhandled, Length(FUnhandled) + 1);
  FUnhandled[High(FUnhandled)] := Exc;
end;

procedure TRace.StartOne(OkToStart, PreviousFailed: Integer);
var
  Task: IAsyncTask;
begin
  { each task knows the numbers of its two events }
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
  { the caller sets this once the task is in the list }
  FEvents[Args.Items[0].IntValue].Wait;
  { -1 for the first one, which waits for nobody }
  if Args.Items[1].IntValue >= 0 then
  begin
    Waiting := TEventWait.Create;
    try
      Waiting.Event := FEvents[Args.Items[1].IntValue];
      try
        { wait until the one before has failed, or the delay is over }
        AsyncWaitFor(Coro(@Waiting.Run, 'Event.wait'), FDelay);
      except
        { it is slow, so start the next one beside it }
        on E: EPyTimeoutError do ;
      end;
    finally
      Waiting.Free;
    end;
  end;
  { no more functions to try }
  if FNextFn > High(FFns) then
    Exit;
  This := FNextFn;
  Inc(FNextFn);
  Failed := NewEvent;
  NextOk := NewEvent;
  { the next one starts now and waits in its turn }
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
    { let the next one go without waiting for the delay }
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
    { cancel all others, but not itself }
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
        { let the tasks end first, and raise it afterwards }
        Propagate := AsyncBoxCopy(E);
        for I := 0 to High(FRunning) do
          FRunning[I].Cancel(E.Message);
      end;
    end;
    { more tasks may have come in the meantime, so look again }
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
