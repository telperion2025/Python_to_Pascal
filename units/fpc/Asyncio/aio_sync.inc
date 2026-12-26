{ mixins.py, locks.py, queues.py, timeouts.py, taskgroups.py and runners.py }

function TAsyncLoopBound.BoundLoop: TAsyncLoop;
begin
  Result := AsyncGetRunningLoop;
  EnterCriticalSection(RefLock);
  { the first loop that uses the object is the one it belongs to }
  if FBound = nil then
    FBound := Result.FRef;
  LeaveCriticalSection(RefLock);
  if Result.FRef <> FBound then
    raise EPyRuntimeError.Create(Repr +
      ' is bound to a different event loop');
end;

function TAsyncLoopBound.Repr: string;
begin
  Result := '<asyncio.locks.' + TypeText + ' object at 0x' +
    LowerCase(HexStr(Self)) + ' [' + Extra + ']>';
end;

function WaitersText(const Waiters: TAsyncFutureArray): string;
begin
  Result := '';
  if Waiters <> nil then
    Result := ', waiters:' + IntToStr(Length(Waiters));
end;

{ ---- Lock ---- }

function TAsyncLock.TypeText: string;
begin
  Result := 'Lock';
end;

function TAsyncLock.Extra: string;
begin
  Result := 'unlocked';
  if FLocked then
    Result := 'locked';
  { the number of waiters comes last }
  Result := Result + WaitersText(FWaiters);
end;

function TAsyncLock.Locked: Boolean;
begin
  Result := FLocked;
end;

function AllCancelled(const Waiters: TAsyncFutureArray): Boolean;
var
  I: Integer;
begin
  for I := 0 to High(Waiters) do
    if not Waiters[I].Cancelled then
      Exit(False);
  Result := True;
end;

procedure TAsyncLock.Acquire;
var
  Fut: IAsyncFuture;
begin
  { free, and nobody waits who has a better right }
  if not FLocked and AllCancelled(FWaiters) then
  begin
    FLocked := True;
    Exit;
  end;
  Fut := BoundLoop.CreateFuture;
  { join the end of the queue }
  AddFuture(FWaiters, Fut);
  try
    try
      Fut.AwaitIt;
    finally
      { leave the queue in any case }
      RemoveFuture(FWaiters, Fut);
    end;
  except
    on E: EAsyncCancelledError do
    begin
      { it may have been this one's turn }
      if not FLocked then
        WakeUpFirst;
      raise;
    end;
  end;
  FLocked := True;
end;

procedure TAsyncLock.Release;
begin
  if not FLocked then
    raise EPyRuntimeError.Create('Lock is not acquired.');
  { only one is woken, so the lock is passed on in order }
  FLocked := False;
  WakeUpFirst;
end;

procedure TAsyncLock.WakeUpFirst;
begin
  { one that is done was woken already and has not run yet }
  if (FWaiters <> nil) and not FWaiters[0].Done then
    FWaiters[0].SetResult(JsonBool(True));
end;

{ ---- Event ---- }

function TAsyncEvent.TypeText: string;
begin
  Result := 'Event';
end;

function TAsyncEvent.Extra: string;
begin
  Result := 'unset';
  if FValue then
    Result := 'set';
  Result := Result + WaitersText(FWaiters);
end;

function TAsyncEvent.IsSet: Boolean;
begin
  Result := FValue;
end;

procedure TAsyncEvent.SetEvent;
var
  I: Integer;
begin
  if FValue then
    Exit;
  FValue := True;
  { all of them go on; new ones will not wait at all }
  for I := 0 to High(FWaiters) do
    if not FWaiters[I].Done then
      FWaiters[I].SetResult(JsonBool(True));
end;

procedure TAsyncEvent.Clear;
begin
  FValue := False;
end;

procedure TAsyncEvent.Wait;
var
  Fut: IAsyncFuture;
begin
  if FValue then
    Exit;
  Fut := BoundLoop.CreateFuture;
  AddFuture(FWaiters, Fut);
  try
    Fut.AwaitIt;
  finally
    RemoveFuture(FWaiters, Fut);
  end;
end;

{ ---- Condition ---- }

constructor TAsyncCondition.Create(ALock: TAsyncLock);
begin
  inherited Create;
  FLock := ALock;
  if ALock = nil then
  begin
    FLock := TAsyncLock.Create;
    FOwnsLock := True;
  end;
end;

destructor TAsyncCondition.Destroy;
begin
  if FOwnsLock then
    { a lock of the caller is left alone }
    FLock.Free;
  inherited Destroy;
end;

function TAsyncCondition.TypeText: string;
begin
  Result := 'Condition';
end;

function TAsyncCondition.Extra: string;
begin
  Result := 'unlocked';
  if Locked then
    Result := 'locked';
  Result := Result + WaitersText(FWaiters);
end;

function TAsyncCondition.Locked: Boolean;
begin
  Result := FLock.Locked;
end;

procedure TAsyncCondition.Acquire;
begin
  FLock.Acquire;
end;

procedure TAsyncCondition.Release;
begin
  FLock.Release;
end;

procedure TAsyncCondition.Wait;
var
  Fut: IAsyncFuture;
  Cancelled, Again: Boolean;
begin
  if not Locked then
    raise EPyRuntimeError.Create('cannot wait on un-acquired lock');
  { let others change what this waits for }
  Release;
  try
    Fut := BoundLoop.CreateFuture;
    AddFuture(FWaiters, Fut);
    try
      Fut.AwaitIt;
    finally
      RemoveFuture(FWaiters, Fut);
    end;
  finally
    { the lock has to be taken again, even when this is cancelled }
    Cancelled := False;
    repeat
      Again := False;
      try
        Acquire;
      except
        on E: EAsyncCancelledError do
        begin
          Cancelled := True;
          Again := True;
        end;
      end;
    until not Again;
    if Cancelled then
      { now that the lock is held, raise it }
      raise EAsyncCancelledError.Create('');
  end;
end;

procedure TAsyncCondition.WaitFor(Predicate: TAsyncPredicate);
begin
  { the condition may be false again when this one gets its turn }
  while not Predicate() do
    Wait;
end;

procedure TAsyncCondition.WaitFor(Predicate: TAsyncNestedPredicate);
begin
  while not Predicate() do
    Wait;
end;

procedure TAsyncCondition.Notify(N: Integer);
var
  I, Count: Integer;
begin
  if not Locked then
    raise EPyRuntimeError.Create('cannot notify on un-acquired lock');
  Count := 0;
  for I := 0 to High(FWaiters) do
  begin
    if Count >= N then
      Break;
    { those that were woken before do not count }
    if not FWaiters[I].Done then
    begin
      Inc(Count);
      FWaiters[I].SetResult(JsonBool(False));
    end;
  end;
end;

procedure TAsyncCondition.NotifyAll;
begin
  Notify(Length(FWaiters));
end;

{ ---- Semaphore ---- }

constructor TAsyncSemaphore.Create(AValue: Int64);
begin
  inherited Create;
  if AValue < 0 then
    raise EPyValueError.Create('Semaphore initial value must be >= 0');
  FValue := AValue;
end;

function TAsyncSemaphore.TypeText: string;
begin
  Result := 'Semaphore';
end;

function TAsyncSemaphore.Extra: string;
begin
  Result := 'locked';
  if not Locked then
    Result := 'unlocked, value:' + IntToStr(FValue);
  Result := Result + WaitersText(FWaiters);
end;

function TAsyncSemaphore.Locked: Boolean;
begin
  { when others wait the value belongs to them }
  Result := (FValue = 0) or not AllCancelled(FWaiters);
end;

procedure TAsyncSemaphore.Acquire;
var
  Fut: IAsyncFuture;
begin
  if not Locked then
  begin
    Dec(FValue);
    Exit;
  end;
  Fut := BoundLoop.CreateFuture;
  AddFuture(FWaiters, Fut);
  try
    try
      Fut.AwaitIt;
    finally
      RemoveFuture(FWaiters, Fut);
    end;
  except
    on E: EAsyncCancelledError do
    begin
      { it had been given to this one }
      if not Fut.Cancelled then
      begin
        Inc(FValue);
        WakeUpNext;
      end;
      raise;
    end;
  end;
  { more may be left, so wake the next one too }
  if FValue > 0 then
    WakeUpNext;
end;

procedure TAsyncSemaphore.Release;
begin
  Inc(FValue);
  WakeUpNext;
end;

{ the value goes down here and not in the one that is woken }
procedure TAsyncSemaphore.WakeUpNext;
var
  I: Integer;
begin
  for I := 0 to High(FWaiters) do
    if not FWaiters[I].Done then
    begin
      Dec(FValue);
      FWaiters[I].SetResult(JsonBool(True));
      Exit;
    end;
end;

constructor TAsyncBoundedSemaphore.Create(AValue: Int64);
begin
  { before the inherited constructor, as in Python }
  FBoundValue := AValue;
  inherited Create(AValue);
end;

function TAsyncBoundedSemaphore.TypeText: string;
begin
  Result := 'BoundedSemaphore';
end;

procedure TAsyncBoundedSemaphore.Release;
begin
  if FValue >= FBoundValue then
    raise EPyValueError.Create('BoundedSemaphore released too many times');
  inherited Release;
end;

{ ---- Barrier ---- }

constructor TAsyncBarrier.Create(AParties: Integer);
begin
  inherited Create;
  if AParties < 1 then
    raise EPyValueError.Create('parties must be >= 1');
  FCond := TAsyncCondition.Create;
  FParties := AParties;
end;

destructor TAsyncBarrier.Destroy;
begin
  FCond.Free;
  inherited Destroy;
end;

function TAsyncBarrier.TypeText: string;
begin
  Result := 'Barrier';
end;

function TAsyncBarrier.Extra: string;
const
  Names: array[TAsyncBarrierState] of string = ('filling', 'draining',
    'resetting', 'broken');
begin
  Result := Names[FState];
  if FState <> bsBroken then
    Result := Result + ', waiters:' + IntToStr(NWaiting) + '/' +
      IntToStr(FParties);
end;

function TAsyncBarrier.Wait: Integer;
begin
  FCond.Acquire;
  try
    { the last round has not left yet }
    while FState in [bsDraining, bsResetting] do
      FCond.Wait;
    if FState = bsBroken then
      raise EAsyncBrokenBarrierError.Create('Barrier aborted');
    try
      { the place in the round, from 0 }
      Result := FCount;
      Inc(FCount);
      if Result + 1 = FParties then
      begin
        { the last one has come: let all of them go }
        FState := bsDraining;
        FCond.NotifyAll;
      end
      else
      begin
        { wait until the state changes }
        while FState = bsFilling do
          FCond.Wait;
        if FState in [bsBroken, bsResetting] then
          raise EAsyncBrokenBarrierError.Create('Abort or reset of barrier');
      end;
    finally
      Dec(FCount);
      { the last one to leave opens the barrier for the next round }
      if FCount = 0 then
      begin
        if FState in [bsResetting, bsDraining] then
          FState := bsFilling;
        FCond.NotifyAll;
      end;
    end;
  finally
    FCond.Release;
  end;
end;

procedure TAsyncBarrier.Reset;
begin
  FCond.Acquire;
  try
    if FCount > 0 then
      { those that wait get an error, and the last one ends the state }
      FState := bsResetting
    else
      FState := bsFilling;
    FCond.NotifyAll;
  finally
    FCond.Release;
  end;
end;

procedure TAsyncBarrier.Abort;
begin
  FCond.Acquire;
  try
    { stays broken until Reset }
    FState := bsBroken;
    FCond.NotifyAll;
  finally
    FCond.Release;
  end;
end;

function TAsyncBarrier.Parties: Integer;
begin
  Result := FParties;
end;

function TAsyncBarrier.NWaiting: Integer;
begin
  Result := 0;
  if FState = bsFilling then
    Result := FCount;
end;

function TAsyncBarrier.Broken: Boolean;
begin
  Result := FState = bsBroken;
end;

{ ---- queues ---- }

constructor TAsyncQueue.Create(AMaxSize: Integer);
begin
  inherited Create;
  FMaxSize := AMaxSize;
  FFinished := TAsyncEvent.Create;
  { an empty queue has nothing to join }
  FFinished.SetEvent;
end;

destructor TAsyncQueue.Destroy;
begin
  FFinished.Free;
  inherited Destroy;
end;

function TAsyncQueue.TypeText: string;
begin
  Result := 'Queue';
end;

function TAsyncQueue.Extra: string;
var
  I: Integer;
begin
  Result := 'maxsize=' + IntToStr(FMaxSize);
  if QSize > 0 then
  begin
    Result := Result + ' _queue=[';
    { the places before Head were taken out already }
    for I := Head to High(Items_) do
    begin
      if I > Head then
        Result := Result + ', ';
      Result := Result + AsyncValueRepr(Items_[I]);
    end;
    Result := Result + ']';
  end;
  if FGetters <> nil then
    Result := Result + ' _getters[' + IntToStr(Length(FGetters)) + ']';
  if FPutters <> nil then
    Result := Result + ' _putters[' + IntToStr(Length(FPutters)) + ']';
  if FUnfinished > 0 then
    Result := Result + ' tasks=' + IntToStr(FUnfinished);
end;

function TAsyncQueue.Repr: string;
begin
  Result := '<' + TypeText + ' at 0x' + LowerCase(HexStr(Self)) + ' ' +
    Extra + '>';
end;

function TAsyncQueue.Str: string;
begin
  Result := '<' + TypeText + ' ' + Extra + '>';
end;

function TAsyncQueue.TakeItem: TJsonValue;
var
  I, N: Integer;
begin
  Result := Items_[Head];
  Items_[Head] := JsonNull;
  Inc(Head);
  { what is left moves to the front only now and then, so taking is quick }
  N := Length(Items_) - Head;
  if N > Head then
    Exit;
  { at least half of the array is free }
  for I := 0 to N - 1 do
    Items_[I] := Items_[Head + I];
  SetLength(Items_, N);
  Head := 0;
end;

procedure TAsyncQueue.AddItem(const Item: TJsonValue);
begin
  SetLength(Items_, Length(Items_) + 1);
  Items_[High(Items_)] := Item;
end;

procedure TAsyncQueue.WakeUpNext(var Waiters: TAsyncFutureArray);
var
  Fut: IAsyncFuture;
begin
  while Waiters <> nil do
  begin
    Fut := Waiters[0];
    Delete(Waiters, 0, 1);
    { skip those that were cancelled }
    if not Fut.Done then
    begin
      Fut.SetResult(JsonNull);
      Break;
    end;
  end;
end;

function TAsyncQueue.QSize: Integer;
begin
  Result := Length(Items_) - Head;
end;

function TAsyncQueue.Empty: Boolean;
begin
  Result := QSize = 0;
end;

function TAsyncQueue.Full: Boolean;
begin
  Result := (FMaxSize > 0) and (QSize >= FMaxSize);
end;

procedure TAsyncQueue.Put(const Item: TJsonValue);
var
  Putter: IAsyncFuture;
  Kept: TJsonValue;
begin
  { the caller may change what Item refers to while this waits }
  Kept := Item;
  { look again after each wait, as another one may have been quicker }
  while Full do
  begin
    Putter := BoundLoop.CreateFuture;
    AddFuture(FPutters, Putter);
    try
      Putter.AwaitIt;
    except
      Putter.Cancel;
      RemoveFuture(FPutters, Putter);
      { this one was woken but cannot use the place, so pass it on }
      if not Full and not Putter.Cancelled then
        WakeUpNext(FPutters);
      raise;
    end;
  end;
  PutNowait(Kept);
end;

procedure TAsyncQueue.PutNowait(const Item: TJsonValue);
begin
  if Full then
    raise EAsyncQueueFull.Create('');
  AddItem(Item);
  { counts until TaskDone is called for it }
  Inc(FUnfinished);
  FFinished.Clear;
  WakeUpNext(FGetters);
end;

function TAsyncQueue.Get: TJsonValue;
var
  Getter: IAsyncFuture;
begin
  while Empty do
  begin
    Getter := BoundLoop.CreateFuture;
    AddFuture(FGetters, Getter);
    try
      Getter.AwaitIt;
    except
      Getter.Cancel;
      RemoveFuture(FGetters, Getter);
      { it was woken for an item that it will not take }
      if not Empty and not Getter.Cancelled then
        WakeUpNext(FGetters);
      raise;
    end;
  end;
  Result := GetNowait;
end;

function TAsyncQueue.GetNowait: TJsonValue;
begin
  if Empty then
    raise EAsyncQueueEmpty.Create('');
  Result := TakeItem;
  { there is room for one more }
  WakeUpNext(FPutters);
end;

procedure TAsyncQueue.TaskDone;
begin
  if FUnfinished <= 0 then
    raise EPyValueError.Create('task_done() called too many times');
  Dec(FUnfinished);
  if FUnfinished = 0 then
    { wake those that wait in Join }
    FFinished.SetEvent;
end;

procedure TAsyncQueue.Join;
begin
  if FUnfinished > 0 then
    FFinished.Wait;
end;

function ItemLess(const A, B: TJsonValue): Boolean;
begin
  try
    Result := OpLt(A, B);
  except
    on E: EOperatorTypeError do
      { the error of a comparison becomes a TypeError }
      raise EPyTypeError.Create(E.Message);
  end;
end;

function TAsyncPriorityQueue.TypeText: string;
begin
  Result := 'PriorityQueue';
end;

type
  TValueArray = array of TJsonValue;

{ heapq._siftdown and _siftup }
procedure ItemDown(var Heap: TValueArray; Start, Pos: Integer);
var
  Item: TJsonValue;
  Parent: Integer;
begin
  Item := Heap[Pos];
  while Pos > Start do
  begin
    { move up while smaller than the parent }
    Parent := (Pos - 1) div 2;
    if not ItemLess(Item, Heap[Parent]) then
      Break;
    Heap[Pos] := Heap[Parent];
    Heap[Parent] := Item;
    Pos := Parent;
  end;
end;

procedure ItemUp(var Heap: TValueArray; Pos: Integer);
var
  Item: TJsonValue;
  Start, Child, N: Integer;
begin
  N := Length(Heap);
  Start := Pos;
  Item := Heap[Pos];
  { down to a leaf by way of the smaller child, then up again }
  Child := 2 * Pos + 1;
  while Child < N do
  begin
    if (Child + 1 < N) and not ItemLess(Heap[Child], Heap[Child + 1]) then
      Inc(Child);
    Heap[Pos] := Heap[Child];
    Heap[Child] := Item;
    Pos := Child;
    Child := 2 * Pos + 1;
  end;
  ItemDown(Heap, Start, Pos);
end;

{ as in heapq, an item that cannot be compared stays where it got }
procedure TAsyncPriorityQueue.AddItem(const Item: TJsonValue);
begin
  inherited AddItem(Item);
  ItemDown(TValueArray(Items_), 0, High(Items_));
end;

function TAsyncPriorityQueue.TakeItem: TJsonValue;
var
  Last: TJsonValue;
begin
  { the last item takes the place of the first, which is the smallest }
  Last := Items_[High(Items_)];
  SetLength(Items_, Length(Items_) - 1);
  if Items_ = nil then
    Exit(Last);
  Result := Items_[0];
  Items_[0] := Last;
  ItemUp(TValueArray(Items_), 0);
end;

function TAsyncLifoQueue.TypeText: string;
begin
  Result := 'LifoQueue';
end;

function TAsyncLifoQueue.TakeItem: TJsonValue;
begin
  Result := Items_[High(Items_)];
  SetLength(Items_, Length(Items_) - 1);
end;

{ ---- Timeout ---- }

const
  TimeoutNames: array[TAsyncTimeoutState] of string = ('created', 'active',
    'expiring', 'expired', 'finished');

constructor TAsyncTimeout.CreateAt(AWhen: Double);
begin
  inherited Create;
  FWhen := AWhen;
end;

function AsyncTimeout(Delay: Double): TAsyncTimeout;
var
  Loop: TAsyncLoop;
begin
  Loop := AsyncGetRunningLoop;
  if not IsNone(Delay) then
    { a delay counts from now }
    Delay := Loop.Time + Delay;
  Result := TAsyncTimeout.CreateAt(Delay);
end;

function AsyncTimeoutAt(When: Double): TAsyncTimeout;
begin
  Result := TAsyncTimeout.CreateAt(When);
end;

function TAsyncTimeout.When: Double;
begin
  Result := FWhen;
end;

procedure TAsyncTimeout.Reschedule(AWhen: Double);
var
  Loop: TAsyncLoop;
begin
  if FState = tsCreated then
    raise EPyRuntimeError.Create('Timeout has not been entered');
  if FState <> tsEntered then
    raise EPyRuntimeError.Create('Cannot change state of ' +
      TimeoutNames[FState] + ' Timeout');
  FWhen := AWhen;
  if FHandle <> nil then
    { the old time does not matter any more }
    FHandle.Cancel;
  FHandle := nil;
  { no limit from now on }
  if IsNone(AWhen) then
    Exit;
  Loop := AsyncGetRunningLoop;
  { the time has passed already }
  if AWhen <= Loop.Time then
    FHandle := Loop.CallSoon(AsyncFn(@OnTimeout, 'Timeout._on_timeout'))
  else
    FHandle := Loop.CallAt(AWhen, AsyncFn(@OnTimeout,
      'Timeout._on_timeout'));
end;

function TAsyncTimeout.Expired: Boolean;
begin
  Result := FState in [tsExpiring, tsExpired];
end;

function TAsyncTimeout.Repr: string;
begin
  Result := '<Timeout [' + TimeoutNames[FState] + ']';
  if FState = tsEntered then
    if IsNone(FWhen) then
      Result := Result + ' when=None'
    else
      Result := Result + ' when=' + PythonFloatRepr(PythonFloatParse(
        { the time is shown with three places }
        FormatFloatFixed(FWhen, 3, False)));
  Result := Result + '>';
end;

procedure TAsyncTimeout.Enter;
var
  Task: IAsyncTask;
begin
  if FState <> tsCreated then
    { an object can be used only once }
    raise EPyRuntimeError.Create('Timeout has already been entered');
  { the limit works by cancelling the task that waits }
  Task := AsyncCurrentTask;
  if Task = nil then
    raise EPyRuntimeError.Create('Timeout should be used inside a task');
  FState := tsEntered;
  FTask := Task;
  { remember how often it was cancelled before, to tell them apart later }
  FCancelling := Task.Cancelling;
  Reschedule(FWhen);
end;

procedure TAsyncTimeout.Leave(E: Exception);
var
  Task: IAsyncTask;
begin
  { the block has ended, so stop the clock }
  if FHandle <> nil then
    FHandle.Cancel;
  FHandle := nil;
  { the caller may free the object once this returns }
  Task := FTask;
  FTask := nil;
  if FState = tsExpiring then
  begin
    FState := tsExpired;
    { the cancellation came from here, unless there were others }
    if (Task.Uncancel <= FCancelling) and (E is EAsyncCancelledError) then
      raise EPyTimeoutError.Create('');
  end
  else if FState = tsEntered then
    FState := tsExited;
end;

procedure TAsyncTimeout.OnTimeout;
begin
  { the task sees a cancellation; Leave turns it into a timeout }
  FTask.Cancel;
  FState := tsExpiring;
  FHandle := nil;
end;

procedure TAsyncTimeout.Run(Block: TAsyncProc);
begin
  Enter;
  try
    Block();
  except
    on E: Exception do
    begin
      Leave(E);
      raise;
    end;
  end;
  Leave(nil);
end;

procedure TAsyncTimeout.Run(Block: TAsyncNestedProc);
begin
  Enter;
  try
    Block();
  except
    on E: Exception do
    begin
      Leave(E);
      raise;
    end;
  end;
  Leave(nil);
end;

{ ---- TaskGroup ---- }

function TAsyncTaskGroup.Repr: string;
begin
  Result := '<TaskGroup';
  { the state shows only when there is something to say }
  if FTasks <> nil then
    Result := Result + ' tasks=' + IntToStr(Length(FTasks));
  if FErrors <> nil then
    Result := Result + ' errors=' + IntToStr(Length(FErrors));
  if FAborting then
    Result := Result + ' cancelling'
  else if FEntered then
    Result := Result + ' entered';
  Result := Result + '>';
end;

procedure TAsyncTaskGroup.Enter;
begin
  if FEntered then
    raise EPyRuntimeError.Create('TaskGroup ' + Repr +
      ' has already been entered');
  if FLoop = nil then
    FLoop := AsyncGetRunningLoop;
  FParentTask := AsyncCurrentTask(FLoop);
  if FParentTask = nil then
    raise EPyRuntimeError.Create('TaskGroup ' + Repr +
      ' cannot determine the parent task');
  FEntered := True;
end;

procedure TAsyncTaskGroup.Leave(E: Exception);
begin
  try
    { let go of the task and the errors in any case }
    DoLeave(E);
  finally
    FParentTask := nil;
    FErrors := nil;
    FBaseError := nil;
  end;
end;

procedure AddError(var List: TAsyncExcArray; const Exc: IAsyncExc);
begin
  SetLength(List, Length(List) + 1);
  List[High(List)] := Exc;
end;

procedure TAsyncTaskGroup.DoLeave(E: Exception);
var
  Propagate: IAsyncExc;
begin
  { from now on no new task once the last one has ended }
  FExiting := True;
  if (E <> nil) and AsyncIsBaseError(E) and (FBaseError = nil) then
    FBaseError := AsyncBoxCopy(E);
  if E is EAsyncCancelledError then
    Propagate := AsyncBoxCopy(E);
  { take back the one cancellation that the group itself asked for }
  if FParentCancelRequested and (FParentTask.Uncancel = 0) then
    { the cancellation came from the group alone }
    Propagate := nil;
  if (E <> nil) and not FAborting then
    { the block failed, so the tasks are of no use }
    AbortAll;
  { wait for all tasks, even when they were cancelled }
  while FTasks <> nil do
  begin
    if FOnCompleted = nil then
      FOnCompleted := FLoop.CreateFuture;
    try
      FOnCompleted.AwaitIt;
    except
      on Ex: EAsyncCancelledError do
        { cancelled from outside while waiting: cancel the tasks and wait on }
        if not FAborting then
        begin
          Propagate := AsyncBoxCopy(Ex);
          AbortAll;
        end;
    end;
    FOnCompleted := nil;
  end;
  if FBaseError <> nil then
    { KeyboardInterrupt goes out alone, not in a group }
    FBaseError.RaiseIt;
  { a cancellation counts only when no task has failed }
  if (Propagate <> nil) and (FErrors = nil) then
    Propagate.RaiseIt;
  if (E <> nil) and not (E is EAsyncCancelledError) then
    AddError(FErrors, AsyncBoxCopy(E));
  { all other errors go out together }
  if FErrors <> nil then
    raise EAsyncExceptionGroup.CreateGroup('unhandled errors in a TaskGroup',
      FErrors);
end;

function TAsyncTaskGroup.CreateTask(const Coro: ICoroutine;
  const Name: string; const Context: IAsyncContext): IAsyncTask;
begin
  if not FEntered then
    raise EPyRuntimeError.Create('TaskGroup ' + Repr +
      ' has not been entered');
  if FExiting and (FTasks = nil) then
    raise EPyRuntimeError.Create('TaskGroup ' + Repr + ' is finished');
  if FAborting then
    raise EPyRuntimeError.Create('TaskGroup ' + Repr + ' is shutting down');
  Result := FLoop.CreateTask(Coro, '', Context);
  if Name <> '' then
    Result.SetName(Name);
  AddTask(FTasks, Result);
  Result.AddCallable(TAsyncMethodCallable.Create(@OnTaskDone,
    'TaskGroup._on_task_done'));
end;

procedure TAsyncTaskGroup.AbortAll;
var
  I: Integer;
begin
  FAborting := True;
  { the tasks end later, in the loop }
  for I := 0 to High(FTasks) do
    if not FTasks[I].Done then
      FTasks[I].Cancel;
end;

procedure TAsyncTaskGroup.OnTaskDone(const Fut: IAsyncFuture);
var
  Exc: IAsyncExc;
  Context: TAsyncErrorContext;
begin
  RemoveTask(FTasks, Fut);
  { the last one has ended, so wake Leave }
  if (FOnCompleted <> nil) and (FTasks = nil) and not FOnCompleted.Done then
    FOnCompleted.SetResult(JsonBool(True));
  { a cancelled task is no error }
  if Fut.Cancelled then
    Exit;
  Exc := Fut.GetExc;
  if Exc = nil then
    Exit;
  AddError(FErrors, Exc);
  if AsyncIsBaseError(Exc.Exc) and (FBaseError = nil) then
    FBaseError := Exc;
  { the block has ended already, so nobody can get the error }
  if FParentTask.Done then
  begin
    Context := AsyncErrorContext('Task ' + Fut.Repr +
      ' has errored out but its ' +
      'parent task ' + FParentTask.Repr + ' is already completed', Exc.Exc);
    AsyncAddText(Context, 'task', Fut.Repr);
    FLoop.CallExceptionHandler(Context);
    Exit;
  end;
  { the first error: stop the others and wake the block }
  if not FAborting and not FParentCancelRequested then
  begin
    AbortAll;
    FParentCancelRequested := True;
    FParentTask.Cancel;
  end;
end;

procedure TAsyncTaskGroup.Run(Block: TAsyncProc);
begin
  Enter;
  try
    Block();
  except
    on E: Exception do
    begin
      Leave(E);
      { raises when there is something to raise }
      Exit;
    end;
  end;
  Leave(nil);
end;

procedure TAsyncTaskGroup.Run(Block: TAsyncNestedProc);
begin
  Enter;
  try
    Block();
  except
    on E: Exception do
    begin
      Leave(E);
      Exit;
    end;
  end;
  Leave(nil);
end;

{ ---- Runner ---- }

constructor TAsyncRunner.Create(ADebug: TAsyncDebug;
  AFactory: TAsyncLoopFactory);
begin
  inherited Create;
  FDebug := ADebug;
  FFactory := AFactory;
end;

destructor TAsyncRunner.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TAsyncRunner.Init;
begin
  if FState = rsClosed then
    raise EPyRuntimeError.Create('Runner is closed');
  if FState = rsInitialized then
    { done before }
    Exit;
  if Assigned(FFactory) then
    FLoop := FFactory()
  else
  begin
    FLoop := AsyncNewEventLoop;
    AsyncSetEventLoop(FLoop);
    FSetLoop := True;
  end;
  { adDefault leaves what the environment variable says }
  if FDebug <> adDefault then
    FLoop.Debug := FDebug = adOn;
  { all runs of the runner share these variables }
  FContext := AsyncCopyContext;
  FState := rsInitialized;
end;

function TAsyncRunner.GetLoop: TAsyncLoop;
begin
  Init;
  Result := FLoop;
end;

procedure CancelAllTasks(Loop: TAsyncLoop);
var
  Tasks: TAsyncTaskArray;
  What: array of IAwaitable;
  I: Integer;
  Context: TAsyncErrorContext;
begin
  Tasks := AsyncAllTasks(Loop);
  if Tasks = nil then
    Exit;
  What := nil;
  SetLength(What, Length(Tasks));
  for I := 0 to High(Tasks) do
  begin
    Tasks[I].Cancel;
    What[I] := Tasks[I];
  end;
  { let them run until they have ended }
  Loop.RunUntilComplete(AsyncGather(What, True));
  for I := 0 to High(Tasks) do
  begin
    { those that ended well or by the cancellation need no message }
    if Tasks[I].Cancelled or (Tasks[I].GetException = nil) then
      Continue;
    Context := AsyncErrorContext('unhandled exception during asyncio.run() ' +
      'shutdown', Tasks[I].GetException);
    AsyncAddText(Context, 'task', Tasks[I].Repr);
    Loop.CallExceptionHandler(Context);
  end;
end;

type
  { a coroutine of the runner }
  TShutdownCall = class
    Loop: TAsyncLoop;
    procedure Run;
  end;

procedure TShutdownCall.Run;
begin
  Loop.ShutdownDefaultExecutor(ASYNC_THREAD_JOIN_TIMEOUT);
end;

procedure TAsyncRunner.Close;
var
  Call: TShutdownCall;
begin
  { never used, or closed before }
  if FState <> rsInitialized then
    Exit;
  Call := TShutdownCall.Create;
  try
    CancelAllTasks(FLoop);
    { the task of shutdown_asyncgens(), which has nothing to do here }
    InterlockedIncrement(AsyncTaskNameCounter);
    Call.Loop := FLoop;
    FLoop.RunUntilComplete(Coro(@Call.Run,
      'BaseEventLoop.shutdown_default_executor'));
  finally
    if FSetLoop then
      { leave no loop behind that is about to be freed }
      AsyncSetEventLoop(nil);
    FMain := nil;
    FState := rsClosed;
    try
      FLoop.Close;
    finally
      FreeAndNil(FLoop);
      Call.Free;
    end;
  end;
end;

procedure RaiseInterrupt;
begin
  SignalDefaultIntHandler(SIG_INT);
end;

procedure TAsyncRunner.OnSigint(Signum: Integer);
begin
  Inc(FInterrupts);
  { the first Ctrl+C asks the coroutine to end }
  if (FInterrupts = 1) and not FMain.Done then
  begin
    FMain.Cancel;
    { a select() that waits has to end }
    FLoop.WriteToSelf;
    Exit;
  end;
  { the second one, or one after the end, stops at once }
  RaiseInterrupt;
end;

function TAsyncRunner.Run(const Coro: ICoroutine;
  const Context: IAsyncContext): TJsonValue;
var
  Before, Now_: TSignalDisposition;
  WasDefault, Set_: Boolean;
  UsedContext: IAsyncContext;
  Handler: TSignalHandler;
begin
  if Coro = nil then
    raise EPyValueError.Create('a coroutine was expected, got None');
  if RunningLoop <> nil then
    raise EPyRuntimeError.Create('Runner.run() cannot be called from a ' +
      'running event loop');
  Init;
  UsedContext := Context;
  if UsedContext = nil then
    UsedContext := FContext;
  FMain := FLoop.CreateTask(Coro, '', UsedContext);
  Set_ := False;
  Handler := @OnSigint;
  { only the main thread may set a handler }
  if ThreadingGetIdent = QWord(MainThreadID) then
  begin
    { in a program that never touched the signal it ends the program, and
      has to do so again afterwards }
    WasDefault := SignalIsDefault(SIG_INT);
    Before := SignalGetSignal(SIG_INT);
    if WasDefault then
      Before := SignalDisposeDefault;
    { a handler of the user is left alone }
    if Before.Kind in [shDefault, shDefaultIntHandler] then
    begin
      SignalSetHandler(SIG_INT, Handler);
      Set_ := True;
      FLoop.FUsesSignals := True;
    end;
  end;
  FInterrupts := 0;
  try
    try
      Result := FLoop.RunUntilComplete(FMain);
    except
      on E: EAsyncCancelledError do
      begin
        { the cancellation came from Ctrl+C and from nobody else }
        if (FInterrupts > 0) and (FMain.Uncancel = 0) then
          RaiseInterrupt;
        raise;
      end;
    end;
  finally
    if Set_ then
    begin
      Now_ := SignalGetSignal(SIG_INT);
      { put the old one back only when ours is still in place }
      if (Now_.Kind = shHandler) and
        (TMethod(Now_.Handler).Code = TMethod(Handler).Code) and
        (TMethod(Now_.Handler).Data = Pointer(Self)) then
        SignalSignal(SIG_INT, Before);
    end;
    FMain := nil;
  end;
end;

function AsyncRun(const Main: ICoroutine; Debug: TAsyncDebug;
  Factory: TAsyncLoopFactory): TJsonValue;
var
  Runner: TAsyncRunner;
begin
  if RunningLoop <> nil then
    raise EPyRuntimeError.Create('asyncio.run() cannot be called from a ' +
      'running event loop');
  Runner := TAsyncRunner.Create(Debug, Factory);
  try
    Result := Runner.Run(Main);
    { also done by Free, but here an error can still be raised }
    Runner.Close;
  finally
    Runner.Free;
  end;
end;

