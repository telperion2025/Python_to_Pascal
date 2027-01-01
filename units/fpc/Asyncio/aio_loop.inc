{ events.py, base_events.py, the loop of selector_events.py and the signals of
  unix_events.py }

const
  MIN_SCHEDULED_TIMER_HANDLES = 100;
  MIN_CANCELLED_TIMER_HANDLES_FRACTION = 0.5;
  MAXIMUM_SELECT_TIMEOUT = 24 * 3600;

threadvar
  { the loop that runs in this thread, or nil }
  RunningLoop: TAsyncLoop;

function IsNone(T: Double): Boolean;
begin
  { ASYNC_NONE is -1e300; no real time comes near it }
  Result := T < -1e299;
end;

{ ---- handles ---- }

constructor TAsyncHandle.Create(ALoop: TAsyncLoop; const Fn: IAsyncCallable;
  const Fut: IAsyncFuture; const Context: IAsyncContext);
begin
  inherited Create;
  FLoop := ALoop;
  FFn := Fn;
  FFut := Fut;
  FContext := Context;
  if FContext = nil then
    FContext := AsyncCopyContext;
  FWhen := ASYNC_NONE;
  if ALoop.FDebug then
    FSourceTraceback := CaptureFrames(1);
end;

procedure TAsyncHandle.Cancel;
begin
  if FCancelled then
    Exit;
  { the loop counts these, so that it can clean the heap in time }
  if FIsTimer and FScheduled then
    Inc(FLoop.FTimerCancelledCount);
  FCancelled := True;
  if FLoop.FDebug then
    { the text has to be made now, before the callback is dropped }
    FRepr := Repr;
  { let go of what the callback holds }
  FFn := nil;
  FFut := nil;
end;

function TAsyncHandle.Cancelled: Boolean;
begin
  Result := FCancelled;
end;

function TAsyncHandle.GetContext: IAsyncContext;
begin
  Result := FContext;
end;

function TAsyncHandle.When: Double;
begin
  Result := FWhen;
end;

function TAsyncHandle.Impl: TAsyncHandle;
begin
  Result := Self;
end;

{ _format_callback_source(callback, args) }
function CallText(const Fn: IAsyncCallable; const Fut: IAsyncFuture): string;
begin
  Result := Fn.Describe;
  { put the argument into the empty brackets }
  if (Fut <> nil) and (Copy(Result, Length(Result) - 1, 2) = '()') then
    Result := Copy(Result, 1, Length(Result) - 1) + ShortRepr(Fut.Repr) +
      ')';
end;

function TAsyncHandle.Repr: string;
begin
  if FRepr <> '' then
    Exit(FRepr);
  Result := '<Handle';
  if FIsTimer then
    Result := '<TimerHandle';
  if FCancelled then
    Result := Result + ' cancelled';
  if FIsTimer then
    Result := Result + ' when=' + PythonFloatRepr(FWhen);
  if FFn <> nil then
    Result := Result + ' ' + CallText(FFn, FFut);
  if FSourceTraceback <> nil then
    Result := Result + ' ' + CreatedAt(FSourceTraceback);
  Result := Result + '>';
end;

procedure TAsyncHandle.RunIn(Arg: Pointer);
var
  Fn: IAsyncCallable;
  Fut: IAsyncFuture;
begin
  { they stay when the callback cancels the handle }
  Fn := FFn;
  Fut := FFut;
  Fn.Invoke(Fut);
end;

procedure TAsyncHandle.Run;
var
  Context: TAsyncErrorContext;
  Text: string;
begin
  try
    { run in the context that was current when the callback was given }
    FContext.Context.Run(@RunIn, nil);
  except
    on E: Exception do
    begin
      { KeyboardInterrupt and its like end the loop }
      if AsyncIsBaseError(E) then
        raise;
      { the callback is gone when it cancelled its own handle }
      Text := 'None()';
      if FFn <> nil then
        Text := CallText(FFn, FFut);
      Context := AsyncErrorContext('Exception in callback ' + Text, E);
      AsyncAddText(Context, 'handle', Repr);
      AddFrames(Context, 'source_traceback', FSourceTraceback);
      { any other exception is reported, and the loop goes on }
      FLoop.CallExceptionHandler(Context, FContext);
    end;
  end;
end;

{ ---- the loop of a thread ---- }

function AsyncRunningLoop: TAsyncLoop;
begin
  Result := RunningLoop;
end;

function AsyncGetRunningLoop: TAsyncLoop;
begin
  { only the loop of this thread that runs just now }
  Result := RunningLoop;
  if Result = nil then
    raise EPyRuntimeError.Create('no running event loop');
end;

function AsyncGetEventLoop: TAsyncLoop;
begin
  Result := RunningLoop;
  { the running loop comes first, then the one set for the thread }
  if Result = nil then
    Result := AsyncGetEventLoopPolicy.GetEventLoop;
end;

procedure AsyncSetEventLoop(Loop: TAsyncLoop);
begin
  { the caller stays the owner of the loop }
  AsyncGetEventLoopPolicy.SetEventLoop(Loop);
end;

function AsyncNewEventLoop: TAsyncLoop;
begin
  Result := AsyncGetEventLoopPolicy.NewEventLoop;
end;

{ ---- TAsyncLoop ---- }

type
  { the callbacks of a descriptor }
  TFdEntry = class
    Reader, Writer: IAsyncHandle;
  end;

  TStopCallable = class(TAsyncCallable)
  public
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

procedure TStopCallable.Invoke(const Fut: IAsyncFuture);
var
  E: Exception;
begin
  if not Fut.Cancelled then
  begin
    E := Fut.GetException;
    { the loop has ended already }
    if (E <> nil) and AsyncIsBaseError(E) then
      Exit;
  end;
  { end RunForever after the callbacks that are ready now }
  Fut.GetLoop.Stop;
end;

function TStopCallable.Describe: string;
begin
  Result := '_run_until_complete_cb()';
end;

type
  { set_debug while the loop runs, perhaps in another thread }
  TTrackCallable = class(TAsyncCallable)
  private
    FOn: Boolean;
  public
    constructor Create(On_: Boolean);
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

constructor TTrackCallable.Create(On_: Boolean);
begin
  inherited Create;
  FOn := On_;
end;

procedure TTrackCallable.Invoke(const Fut: IAsyncFuture);
begin
  TrackOrigins := FOn;
end;

function TTrackCallable.Describe: string;
const
  Names: array[Boolean] of string = ('False', 'True');
begin
  Result := 'BaseEventLoop._set_coroutine_origin_tracking(' + Names[FOn] +
    ')';
end;

{ _format_handle: a step of a task is shown as the task }
function HandleText(const H: IAsyncHandle): string;
begin
  Result := '';
  if H.Impl.FFn <> nil then
    Result := H.Impl.FFn.TaskText;
  if Result = '' then
    Result := H.Repr;
end;

constructor TAsyncLoop.Create;
begin
  inherited Create;
  InitCriticalSection(FLock);
  { futures and handles use this object, which may outlive the loop }
  FRef := TLoopRef.Create(Self);
  ClockResolution := 1e-9;
  SlowCallbackDuration := 0.1;
  FDebug := GetEnvironmentVariable('PYTHONASYNCIODEBUG') <> '';
  FOldExecutors := TList.Create;
  FAsyncGens := TFPList.Create;
  MakeSelector;
  { a byte written to one end wakes the loop that watches the other }
  SocketPair(FSSock, FCSock);
  FSSock.SetBlocking(False);
  FCSock.SetBlocking(False);
  WatchSelf;
end;

function TAsyncLoop.ClassText: string;
begin
  Result := ClassName;
end;

{ the selector loop has a selector; the proactor loop does not }
procedure TAsyncLoop.MakeSelector;
begin
  FSelector := TDefaultSelector.Create;
  LogGetLogger('asyncio').Debug('Using selector: ' +
    Copy(FSelector.ClassName, 2, MaxInt));
end;

{ watch the self pipe; the proactor loop reads it through the proactor }
procedure TAsyncLoop.WatchSelf;
begin
  SetEvents(FSSock.FileNo, EVENT_READ,
    TFnCallable.Create(AsyncFn(@ReadFromSelf)));
end;

{ close the self pipe; other threads may be writing to it just now }
procedure TAsyncLoop.CloseSelfSockets;
begin
  EnterCriticalSection(RefLock);
  try
    FreeAndNil(FSSock);
    FreeAndNil(FCSock);
  finally
    LeaveCriticalSection(RefLock);
  end;
end;

destructor TAsyncLoop.Destroy;
var
  I: Integer;
begin
  { FRef is nil when the constructor failed early }
  if (FRef <> nil) and not FClosed then
  begin
    Warn('unclosed event loop ' + Repr, EResourceWarning);
    Close;
  end;
  { end the tasks that are left, or their stacks would leak }
  while FFirstTask <> nil do
    FFirstTask.Abandon;
  FShutdownJob.Free;
  if FOldExecutors <> nil then
    { workers may still use an executor until now }
    for I := 0 to FOldExecutors.Count - 1 do
      TObject(FOldExecutors[I]).Free;
  FOldExecutors.Free;
  if FRef <> nil then
    { from here on nobody reaches the loop through the reference }
    FRef.Drop;
  FAsyncGens.Free;
  ForgetThreadLoop(Self);
  DoneCriticalSection(FLock);
  inherited Destroy;
end;

function TAsyncLoop.Repr: string;
const
  Names: array[Boolean] of string = ('False', 'True');
begin
  Result := '<' + ClassText + ' running=' + Names[IsRunning] + ' closed=' +
    Names[FClosed] + ' debug=' + Names[FDebug] + '>';
end;

function TAsyncLoop.Time: Double;
begin
  Result := MonotonicNs * 1e-9;
end;

procedure TAsyncLoop.CheckClosed;
begin
  if FClosed then
    raise EPyRuntimeError.Create('Event loop is closed');
end;

procedure TAsyncLoop.CheckRunning;
begin
  if IsRunning then
    raise EPyRuntimeError.Create('This event loop is already running');
  if RunningLoop <> nil then
    raise EPyRuntimeError.Create('Cannot run the event loop while another ' +
      'loop is running');
end;

procedure TAsyncLoop.CheckThread;
begin
  { 0 means that the loop does not run }
  if (FThreadId <> 0) and (FThreadId <> ThreadingGetIdent) then
    raise EPyRuntimeError.Create('Non-thread-safe operation invoked on an ' +
      'event loop other than the current one');
end;

{ ---- the queue of what is ready, a ring ---- }

procedure TAsyncLoop.Append(const H: IAsyncHandle);
var
  I, N: Integer;
begin
  { other threads add callbacks too }
  EnterCriticalSection(FLock);
  try
    N := Length(FReady);
    if FReadyCount = N then
    begin
      SetLength(FReady, Max(16, N * 2));
      { the part before the head goes behind the old end }
      for I := 0 to FReadyHead - 1 do
      begin
        FReady[N + I] := FReady[I];
        FReady[I] := nil;
      end;
      N := Length(FReady);
    end;
    { the place behind the last one, going round at the end of the array }
    FReady[(FReadyHead + FReadyCount) mod N] := H;
    Inc(FReadyCount);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TAsyncLoop.PopReady: IAsyncHandle;
begin
  EnterCriticalSection(FLock);
  try
    Result := FReady[FReadyHead];
    { let go of the callback, so that the ring does not keep it alive }
    FReady[FReadyHead] := nil;
    FReadyHead := (FReadyHead + 1) mod Length(FReady);
    Dec(FReadyCount);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TAsyncLoop.ClearQueues;
var
  Old, Timers: array of IAsyncHandle;
begin
  { take the arrays out under the lock and free them after it }
  EnterCriticalSection(FLock);
  Old := FReady;
  FReady := nil;
  FReadyHead := 0;
  FReadyCount := 0;
  Timers := FScheduled;
  FScheduled := nil;
  LeaveCriticalSection(FLock);
  { freeing them may end tasks }
  Old := nil;
  Timers := nil;
end;

{ ---- the timers, as heapq keeps them ---- }

type
  THandleArray = array of IAsyncHandle;

procedure HeapDown(var Heap: THandleArray; Start, Pos: Integer);
var
  Item: IAsyncHandle;
  Parent: Integer;
begin
  Item := Heap[Pos];
  { move up while the parent is due later }
  while Pos > Start do
  begin
    Parent := (Pos - 1) div 2;
    { equal times keep the order in which they were added }
    if not (Item.When < Heap[Parent].When) then
      Break;
    Heap[Pos] := Heap[Parent];
    Pos := Parent;
  end;
  Heap[Pos] := Item;
end;

procedure HeapUp(var Heap: THandleArray; Pos: Integer);
var
  Item: IAsyncHandle;
  Start, Child, N: Integer;
begin
  N := Length(Heap);
  Start := Pos;
  Item := Heap[Pos];
  { go down to a leaf, always to the child that is due first }
  Child := 2 * Pos + 1;
  while Child < N do
  begin
    if (Child + 1 < N) and not (Heap[Child].When < Heap[Child + 1].When) then
      Inc(Child);
    Heap[Pos] := Heap[Child];
    Pos := Child;
    Child := 2 * Pos + 1;
  end;
  Heap[Pos] := Item;
  { then up again to the right place, which takes fewer comparisons }
  HeapDown(Heap, Start, Pos);
end;

function HeapPop(var Heap: THandleArray): IAsyncHandle;
var
  Last: IAsyncHandle;
begin
  Last := Heap[High(Heap)];
  SetLength(Heap, Length(Heap) - 1);
  { the last item takes the place of the first }
  Result := Last;
  if Heap = nil then
    Exit;
  Result := Heap[0];
  Heap[0] := Last;
  HeapUp(Heap, 0);
end;

{ ---- running ---- }

function TAsyncLoop.SelectEvents(Timeout: Double; HasTimeout: Boolean):
  TSelectorReadyArray;
begin
  if HasTimeout then
    Result := FSelector.SelectTimeout(Timeout)
  else
    Result := FSelector.SelectNone;
end;

procedure TAsyncLoop.RunOnce;
var
  Kept: THandleArray;
  H: IAsyncHandle;
  I, N: Integer;
  Timeout, EndTime, T0: Double;
  HasTimeout: Boolean;
  Events: TSelectorReadyArray;
begin
  { clean up when more than half of many timers are cancelled }
  N := Length(FScheduled);
  if (N > MIN_SCHEDULED_TIMER_HANDLES) and (FTimerCancelledCount / N >
    MIN_CANCELLED_TIMER_HANDLES_FRACTION) then
  begin
    { too many cancelled ones: take them all out }
    Kept := nil;
    SetLength(Kept, N);
    N := 0;
    for I := 0 to High(FScheduled) do
      if FScheduled[I].Cancelled then
        FScheduled[I].Impl.FScheduled := False
      else
      begin
        Kept[N] := FScheduled[I];
        Inc(N);
      end;
    SetLength(Kept, N);
    { make the array a heap again }
    for I := N div 2 - 1 downto 0 do
      HeapUp(Kept, I);
    FScheduled := Kept;
    FTimerCancelledCount := 0;
  end
  else
    { otherwise drop only the cancelled ones at the front }
    while (FScheduled <> nil) and FScheduled[0].Cancelled do
    begin
      Dec(FTimerCancelledCount);
      H := HeapPop(THandleArray(FScheduled));
      H.Impl.FScheduled := False;
    end;

  { do not wait when there is work }
  HasTimeout := True;
  Timeout := 0;
  if (FReadyCount = 0) and not FStopping then
    if FScheduled <> nil then
    begin
      { sleep until the first timer is due }
      Timeout := FScheduled[0].When - Time;
      if Timeout < 0 then
        Timeout := 0
      else if Timeout > MAXIMUM_SELECT_TIMEOUT then
        Timeout := MAXIMUM_SELECT_TIMEOUT;
    end
    else
      { nothing to do: wait for a descriptor or a byte from another thread }
      HasTimeout := False;
  if AsyncUsesSignals and not FSignalWakes then
    WakeForSignals;
  Events := SelectEvents(Timeout, HasTimeout);
  { run the signal handlers that became due during the wait }
  if FUsesSignals or AsyncUsesSignals then
    SignalCheckSignals;
  { queue the callbacks of the ready descriptors }
  ProcessEvents(Events);

  { timers due within the resolution of the clock run now }
  EndTime := Time + ClockResolution;
  while (FScheduled <> nil) and (FScheduled[0].When < EndTime) do
  begin
    H := HeapPop(THandleArray(FScheduled));
    H.Impl.FScheduled := False;
    Append(H);
  end;

  { what the callbacks add runs the next time }
  { the bound is computed once, before the first callback }
  for I := 1 to FReadyCount do
  begin
    H := PopReady;
    if H.Cancelled then
      Continue;
    if not FDebug then
      H.Impl.Run
    else
    begin
      { in debug mode the time of each callback is measured }
      FCurrentHandle := H;
      try
        T0 := Time;
        H.Impl.Run;
        T0 := Time - T0;
        if T0 >= SlowCallbackDuration then
          LogGetLogger('asyncio').Warning('Executing ' + HandleText(H) + ' took ' +
            FormatX.FormatFloatFixed(T0, 3, False) + ' seconds');
      finally
        FCurrentHandle := nil;
      end;
    end;
    if FUsesSignals or AsyncUsesSignals then
      SignalCheckSignals;
  end;
end;

{ A wait goes on after a signal (PEP 475), and here no handler runs during
  it, so the C handler writes to the socket of the loop }
procedure TAsyncLoop.WakeForSignals;
var
  Old: Integer;
begin
  FSignalWakes := True;
  if (FSignals <> nil) or (GetCurrentThreadId <> MainThreadID) then
    Exit;
  Old := SignalSetWakeupFd(FCSock.FileNo);
  if Old <> -1 then
    { the program has its own }
    SignalSetWakeupFd(Old)
  else
    FWakeupSet := True;
end;

procedure TAsyncLoop.RunForever;
var
  Origins: Boolean;
begin
  Origins := False;
  CheckClosed;
  CheckRunning;
  try
    FThreadId := ThreadingGetIdent;
    { what is called in this thread finds the loop here }
    RunningLoop := Self;
    Origins := TrackOrigins;
    TrackOrigins := FDebug;
    repeat
      RunOnce;
    { Stop only sets a flag, so the callbacks of this round all run }
    until FStopping;
  finally
    FStopping := False;
    FThreadId := 0;
    if FWakeupSet and (FSignals = nil) then
      SignalSetWakeupFd(-1);
    FWakeupSet := False;
    FSignalWakes := False;
    if RunningLoop = Self then
      TrackOrigins := Origins;
    RunningLoop := nil;
  end;
end;

function TAsyncLoop.RunUntilComplete(const What: IAwaitable): TJsonValue;
var
  Fut: IAsyncFuture;
  Stopper: IAsyncCallable;
  NewTask: Boolean;
begin
  CheckClosed;
  CheckRunning;
  { a coroutine becomes a task of its own here }
  NewTask := not (What.Obj is TAsyncFuture);
  Fut := AsyncEnsureFuture(What, Self);
  if NewTask and (Fut.Impl is TAsyncTask) then
    { a KeyboardInterrupt may leave it unfinished }
    TAsyncTask(Fut.Impl).FLogDestroyPending := False;
  Stopper := TStopCallable.Create;
  { stop the loop once the result is there }
  Fut.AddCallable(Stopper);
  try
    try
      RunForever;
    except
      if NewTask and Fut.Done and not Fut.Cancelled then
        { read the exception, so that no message about it is logged }
        Fut.GetExc;
      raise;
    end;
  finally
    Fut.RemoveCallable(Stopper);
  end;
  { somebody else called Stop }
  if not Fut.Done then
    raise EPyRuntimeError.Create('Event loop stopped before Future ' +
      'completed.');
  { gives the value or raises the exception }
  Result := Fut.GetResult;
end;

procedure TAsyncLoop.Stop;
begin
  FStopping := True;
end;

function TAsyncLoop.IsRunning: Boolean;
begin
  Result := FThreadId <> 0;
end;

function TAsyncLoop.IsClosed: Boolean;
begin
  Result := FClosed;
end;

procedure TAsyncLoop.Close;
var
  I: Integer;
  Keys: Selectors.TIntArray;
begin
  if IsRunning then
    raise EPyRuntimeError.Create('Cannot close a running event loop');
  if FClosed then
    Exit;
  { backwards, because each call removes one }
  for I := High(FSignals) downto 0 do
    RemoveSignalHandler(FSignals[I].Signum);
  { a copy, as the map changes in the loop }
  Keys := nil;
  if FSelector <> nil then
  begin
    Keys := FSelector.GetMap.Keys;
    for I := 0 to High(Keys) do
    begin
      ClearEvents(Keys[I], EVENT_READ);
      ClearEvents(Keys[I], EVENT_WRITE);
    end;
  end;
  if FDebug then
    LogGetLogger('asyncio').Debug('Close ' + Repr);
  { other threads may be writing to the socket just now }
  EnterCriticalSection(RefLock);
  FClosed := True;
  FreeAndNil(FSSock);
  FreeAndNil(FCSock);
  LeaveCriticalSection(RefLock);
  ClearQueues;
  FExecutorShutdownCalled := True;
  if FDefaultExecutor <> nil then
  begin
    { do not wait for the workers; the destructor frees the object }
    FDefaultExecutor.Shutdown(False);
    FOldExecutors.Add(FDefaultExecutor);
    FDefaultExecutor := nil;
  end;
  if FSelector <> nil then
  begin
    FSelector.Close;
    FreeAndNil(FSelector);
  end;
end;

procedure TAsyncLoop.SetDebug(Value: Boolean);
begin
  FDebug := Value;
  if IsRunning then
    CallCallable(TTrackCallable.Create(Value), nil);
end;

{ ---- calls ---- }

function TAsyncLoop.CallCallable(const Fn: IAsyncCallable;
  const Fut: IAsyncFuture; const Context: IAsyncContext): IAsyncHandle;
var
  Keep: IAsyncCallable;
begin
  { an object made in the call has no reference yet; without one it would
    stay when this raises }
  Keep := Fn;
  CheckClosed;
  Result := TAsyncHandle.Create(Self, Fn, Fut, Context);
  { the same queue for calls from this thread and from others }
  Append(Result);
end;

function TAsyncLoop.CallCallableAt(AWhen: Double; const Fn: IAsyncCallable;
  const Fut: IAsyncFuture; const Context: IAsyncContext): IAsyncHandle;
var
  Keep: IAsyncCallable;
begin
  Keep := Fn;
  if IsNone(AWhen) then
    raise EPyTypeError.Create('when cannot be None');
  CheckClosed;
  { the heap has no lock, so only the thread of the loop may use it }
  if FDebug then
    CheckThread;
  Result := TAsyncHandle.Create(Self, Fn, Fut, Context);
  Result.Impl.FIsTimer := True;
  Result.Impl.FWhen := AWhen;
  Result.Impl.FScheduled := True;
  { put it at the end and let it move up }
  SetLength(FScheduled, Length(FScheduled) + 1);
  FScheduled[High(FScheduled)] := Result;
  HeapDown(THandleArray(FScheduled), 0, High(FScheduled));
end;

function TAsyncLoop.CallSoon(const Fn: TAsyncFn;
  const Context: IAsyncContext): IAsyncHandle;
begin
  CheckClosed;
  if FDebug then
    CheckThread;
  Result := CallCallable(TFnCallable.Create(Fn), nil, Context);
end;

function TAsyncLoop.CallSoon(Fn: TAsyncProc): IAsyncHandle;
begin
  Result := CallSoon(AsyncFn(Fn));
end;

function TAsyncLoop.CallSoonThreadsafe(const Fn: TAsyncFn;
  const Context: IAsyncContext): IAsyncHandle;
begin
  Result := CallCallable(TFnCallable.Create(Fn), nil, Context);
  { the loop may be asleep, so wake it }
  WriteToSelf;
end;

function TAsyncLoop.CallSoonThreadsafe(Fn: TAsyncProc): IAsyncHandle;
begin
  Result := CallSoonThreadsafe(AsyncFn(Fn));
end;

function TAsyncLoop.CallLater(Delay: Double; const Fn: TAsyncFn;
  const Context: IAsyncContext): IAsyncHandle;
begin
  if IsNone(Delay) then
    raise EPyTypeError.Create('delay must not be None');
  { the delay counts on the monotonic clock of the loop }
  Result := CallCallableAt(Time + Delay, TFnCallable.Create(Fn), nil,
    Context);
end;

function TAsyncLoop.CallLater(Delay: Double; Fn: TAsyncProc): IAsyncHandle;
begin
  Result := CallLater(Delay, AsyncFn(Fn));
end;

function TAsyncLoop.CallAt(AWhen: Double; const Fn: TAsyncFn;
  const Context: IAsyncContext): IAsyncHandle;
begin
  Result := CallCallableAt(AWhen, TFnCallable.Create(Fn), nil, Context);
end;

function TAsyncLoop.CallAt(AWhen: Double; Fn: TAsyncProc): IAsyncHandle;
begin
  Result := CallAt(AWhen, AsyncFn(Fn));
end;

function TAsyncLoop.CreateFuture: IAsyncFuture;
begin
  Result := TAsyncFuture.Create(Self);
end;

function TAsyncLoop.CreateTask(const Coro: ICoroutine; const Name: string;
  const Context: IAsyncContext): IAsyncTask;
begin
  CheckClosed;
  if Assigned(FTaskFactory) then
  begin
    { a factory of the user has no parameter for the name }
    Result := FTaskFactory(Self, Coro, Context);
    if Name <> '' then
      Result.SetName(Name);
  end
  else
    Result := TAsyncTask.CreateTask(Self, Coro, Name, Context);
end;

{ ---- descriptors ---- }

function TAsyncLoop.SetEvents(Fd, Event: Integer; const Fn: IAsyncCallable):
  IAsyncHandle;
var
  Key: TSelectorKey;
  Entry: TFdEntry;
  Known: Boolean;
  Old: IAsyncHandle;
begin
  CheckClosed;
  { the proactor loop has no selector }
  if FSelector = nil then
    raise EPyNotImplementedError.Create('');
  Result := TAsyncHandle.Create(Self, Fn, nil, nil);
  { a descriptor is in the selector once, with one entry for both directions }
  Known := FSelector.GetMap.Contains(Fd);
  if Known then
  begin
    Key := FSelector.GetKey(Fd);
    Entry := TFdEntry(Key.Data);
    { watch for one more event }
    FSelector.Modify(Fd, Key.Events or Event, Entry);
  end
  else
  begin
    Entry := TFdEntry.Create;
    try
      FSelector.RegisterFd(Fd, Event, Entry);
    except
      { the selector did not take the entry }
      Entry.Free;
      raise;
    end;
  end;
  if Event = EVENT_READ then
  begin
    Old := Entry.Reader;
    Entry.Reader := Result;
  end
  else
  begin
    Old := Entry.Writer;
    Entry.Writer := Result;
  end;
  { a second reader replaces the first }
  if Old <> nil then
    Old.Cancel;
end;

function TAsyncLoop.ClearEvents(Fd, Event: Integer): Boolean;
var
  Key: TSelectorKey;
  Entry: TFdEntry;
  Old: IAsyncHandle;
  Mask: Integer;
begin
  Result := False;
  if FClosed or (FSelector = nil) or not FSelector.GetMap.Contains(Fd) then
    Exit;
  { forget only the direction that was asked for }
  Key := FSelector.GetKey(Fd);
  Entry := TFdEntry(Key.Data);
  if Event = EVENT_READ then
  begin
    Old := Entry.Reader;
    Entry.Reader := nil;
  end
  else
  begin
    Old := Entry.Writer;
    Entry.Writer := nil;
  end;
  Mask := Key.Events and not Event;
  { nothing is watched any more }
  if Mask = 0 then
  begin
    FSelector.Unregister(Fd);
    Entry.Free;
  end
  else
    FSelector.Modify(Fd, Mask, Entry);
  { true when there was one to remove }
  Result := Old <> nil;
  if Result then
    Old.Cancel;
end;

function TAsyncLoop.AddReader(Fd: Integer; const Fn: TAsyncFn): IAsyncHandle;
begin
  CheckFd(Fd);
  Result := SetEvents(Fd, EVENT_READ, TFnCallable.Create(Fn));
end;

function TAsyncLoop.RemoveReader(Fd: Integer): Boolean;
begin
  CheckFd(Fd);
  Result := ClearEvents(Fd, EVENT_READ);
end;

function TAsyncLoop.AddWriter(Fd: Integer; const Fn: TAsyncFn): IAsyncHandle;
begin
  CheckFd(Fd);
  Result := SetEvents(Fd, EVENT_WRITE, TFnCallable.Create(Fn));
end;

function TAsyncLoop.RemoveWriter(Fd: Integer): Boolean;
begin
  CheckFd(Fd);
  Result := ClearEvents(Fd, EVENT_WRITE);
end;

function TAsyncLoop.HasEvent(Fd, Event: Integer): Boolean;
begin
  Result := not FClosed and (FSelector <> nil) and
    FSelector.GetMap.Contains(Fd) and
    (FSelector.GetKey(Fd).Events and Event <> 0);
end;

procedure TAsyncLoop.CheckFd(Fd: Integer);
{ AsyncNet checks here that no transport uses the descriptor }
begin
end;

procedure TAsyncLoop.ProcessEvents(const Events: TSelectorReadyArray);
var
  I: Integer;
  Reader, Writer: IAsyncHandle;
begin
  for I := 0 to High(Events) do
  begin
    Reader := TFdEntry(Events[I].Key.Data).Reader;
    Writer := TFdEntry(Events[I].Key.Data).Writer;
    { a cancelled handle is taken off instead of run }
    if (Events[I].Events and EVENT_READ <> 0) and (Reader <> nil) then
      if Reader.Cancelled then
        ClearEvents(Events[I].Key.Fd, EVENT_READ)
      else
        Append(Reader);
    if (Events[I].Events and EVENT_WRITE <> 0) and (Writer <> nil) then
      if Writer.Cancelled then
        ClearEvents(Events[I].Key.Fd, EVENT_WRITE)
      else
        Append(Writer);
  end;
end;

procedure TAsyncLoop.ReadFromSelf;
var
  Buf: array[0..4095] of Byte;
  I, N: Integer;
begin
  { read until the socket is empty }
  while True do
  begin
    try
      N := FSSock.RecvBuf(@Buf[0], SizeOf(Buf));
    except
      on E: EPyInterruptedError do
        { a signal came in between; read again }
        Continue;
      { nothing more to read }
      on E: EPyBlockingIOError do
        Exit;
    end;
    { the other end is closed }
    if N = 0 then
      Exit;
    for I := 0 to N - 1 do
      { zero only wakes the loop, any other byte is the number of a signal }
      if Buf[I] <> 0 then
        HandleSignal(Buf[I]);
  end;
end;

procedure TAsyncLoop.WriteToSelf;
var
  B: TByteArray;
begin
  if FCSock = nil then
    Exit;
  B := nil;
  SetLength(B, 1);
  B[0] := 0;
  { when the buffer is full the loop has enough to wake it }
  try
    FCSock.Send(B);
  except
    on E: EPyOSError do
      if FDebug then
        LogGetLogger('asyncio').Debug('Fail to write a null byte into the ' +
          'self-pipe socket');
  end;
end;

{ ---- signals ---- }

procedure TAsyncLoop.IgnoreSignal(Signum: Integer);
begin
  { the number comes through the socket }
end;

procedure TAsyncLoop.AddSignalHandler(Signum: Integer; const Fn: TAsyncFn);
{$IFDEF LINUX}
var
  I: Integer;
begin
  CheckClosed;
  if (Signum < 1) or (Signum >= NSIG) then
    raise EPyValueError.Create('invalid signal number ' + IntToStr(Signum));
  { only the main thread gets signals }
  if GetCurrentThreadId <> MainThreadID then
    raise EPyRuntimeError.Create('set_wakeup_fd only works in main thread ' +
      'of the main interpreter');
  try
    { the C handler writes the number of the signal to the socket }
    SignalSetWakeupFd(FCSock.FileNo);
  except
    on E: ESignalError do
      raise EPyRuntimeError.Create(E.Message);
  end;
  FUsesSignals := True;
  { replace the handler of the same signal, or add one }
  I := 0;
  while (I < Length(FSignals)) and (FSignals[I].Signum <> Signum) do
    Inc(I);
  if I = Length(FSignals) then
    SetLength(FSignals, I + 1);
  FSignals[I].Signum := Signum;
  FSignals[I].Handle := TAsyncHandle.Create(Self, TFnCallable.Create(Fn),
    nil, nil);
  try
    { a handler has to be set, or the signal would end the program }
    SignalSetHandler(Signum, @IgnoreSignal);
    { let system calls go on after the signal }
    SignalSiginterrupt(Signum, False);
  except
    on E: ESignalOSError do
    begin
      { undo what was done above }
      Delete(FSignals, I, 1);
      { it was the only one, so the socket is not needed }
      if FSignals = nil then
        SignalSetWakeupFd(-1);
      { SIGKILL and SIGSTOP }
      if E.Errno = PY_EINVAL then
        raise EPyRuntimeError.Create('sig ' + IntToStr(Signum) +
          ' cannot be caught');
      raise;
    end;
  end;
end;
{$ELSE}
begin
  raise EPyNotImplementedError.Create('');
end;
{$ENDIF}

procedure TAsyncLoop.HandleSignal(Signum: Integer);
var
  I: Integer;
begin
  { runs in the loop, not in the handler of the signal }
  for I := 0 to High(FSignals) do
    if FSignals[I].Signum = Signum then
    begin
      if FSignals[I].Handle.Cancelled then
        RemoveSignalHandler(Signum)
      else
        Append(FSignals[I].Handle);
      Exit;
    end;
end;

function TAsyncLoop.RemoveSignalHandler(Signum: Integer): Boolean;
{$IFDEF LINUX}
var
  I: Integer;
begin
  if (Signum < 1) or (Signum >= NSIG) then
    raise EPyValueError.Create('invalid signal number ' + IntToStr(Signum));
  Result := False;
  for I := 0 to High(FSignals) do
    if FSignals[I].Signum = Signum then
    begin
      Delete(FSignals, I, 1);
      { this one goes back to the exception, the others to what the system
        does }
      if Signum = SIG_INT then
        SignalSignal(Signum, SignalDisposeIntHandler)
      else
        SignalSetDefault(Signum);
      { the last one is gone }
      if FSignals = nil then
        SignalSetWakeupFd(-1);
      Exit(True);
    end;
end;
{$ELSE}
begin
  Result := False;
  raise EPyNotImplementedError.Create('');
end;
{$ENDIF}

{ ---- threads ---- }

type
  { _chain_future() between a future of the executor and one of the loop }
  TExecJob = class(TInterfacedObject)
  private
    FFn: TAsyncFn;
    FRef: IAsyncLoopRef;
    FDest: IAsyncFuture;
    FSource: Futures.TFuture;
    FLock: TRTLCriticalSection;
    FExc: IAsyncExc;
    FValue: TJsonValue;
    FCancelled: Boolean;
    FKeep: IInterface;
    FContext: IAsyncContext;
    procedure Call(Arg: Pointer);
    function Work(const Args, Kwargs: TJsonValue): TJsonValue;
    procedure SourceDone(F: Futures.TFuture);
    procedure DestDone(const Fut: IAsyncFuture);
    procedure Deliver(const Fut: IAsyncFuture);
  public
    constructor Create(ALoop: TAsyncLoop; const Fn: TAsyncFn);
    destructor Destroy; override;
    procedure Start(Executor: TThreadPoolExecutor);
  end;

constructor TExecJob.Create(ALoop: TAsyncLoop; const Fn: TAsyncFn);
begin
  inherited Create;
  InitCriticalSection(FLock);
  FFn := Fn;
  FRef := ALoop.FRef;
  FDest := ALoop.CreateFuture;
end;

destructor TExecJob.Destroy;
begin
  DoneCriticalSection(FLock);
  inherited Destroy;
end;

procedure TExecJob.Call(Arg: Pointer);
begin
  FValue := AsyncCall(FFn);
end;

{ in the thread }
function TExecJob.Work(const Args, Kwargs: TJsonValue): TJsonValue;
begin
  Result := JsonNull;
  try
    if FContext <> nil then
      FContext.Context.Run(@Call, nil)
    else
      Call(nil);
  except
    { keep it for the loop, which reports it }
    FExc := AsyncCaptureExc;
  end;
end;

{ in the thread, or in the one that cancels }
procedure TExecJob.SourceDone(F: Futures.TFuture);
var
  Keep: IInterface;
begin
  EnterCriticalSection(FLock);
  { take the reference over, so that the job lives until Deliver has run }
  Keep := FKeep;
  FKeep := nil;
  FSource := nil;
  FCancelled := F.Cancelled;
  LeaveCriticalSection(FLock);
  { the futures of the loop may be changed only in its thread }
  FRef.Post(TAsyncMethodCallable.Create(@Deliver, '_set_state', Keep), nil);
end;

{ in the loop }
procedure TExecJob.DestDone(const Fut: IAsyncFuture);
var
  F: Futures.TFuture;
begin
  { only a cancellation is passed on to the worker }
  if not Fut.Cancelled then
    Exit;
  EnterCriticalSection(FLock);
  try
    F := FSource;
    if F <> nil then
    begin
      { a worker must not free it while Cancel is still at work }
      F.AutoFree := False;
      F.Cancel;
      F.AutoFree := True;
    end;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TExecJob.Deliver(const Fut: IAsyncFuture);
begin
  { nobody waits any more }
  if FDest.Cancelled then
    Exit;
  if FCancelled then
    FDest.Cancel
  else if FExc <> nil then
    FDest.SetExc(FExc)
  else
    FDest.SetResult(FValue);
end;

procedure TExecJob.Start(Executor: TThreadPoolExecutor);
var
  F: Futures.TFuture;
begin
  { the job keeps itself alive until the worker is done }
  FKeep := Self;
  FDest.AddCallable(TAsyncMethodCallable.Create(@DestDone,
    '_chain_future.<locals>._call_check_cancel', FKeep));
  EnterCriticalSection(FLock);
  try
    try
      F := Executor.Submit(@Work, []);
    except
      { not accepted, as after a shutdown }
      FKeep := nil;
      raise;
    end;
    FSource := F;
    { may call at once when the worker was quick; the lock can be entered
      twice }
    F.AddDoneCallback(@SourceDone);
    { after this a worker may free it }
    F.AutoFree := True;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TAsyncLoop.RunInExecutor(Executor: TThreadPoolExecutor;
  const Fn: TAsyncFn): IAsyncFuture;
begin
  Result := StartJob(Executor, Fn, nil);
end;

function TAsyncLoop.StartJob(Executor: TThreadPoolExecutor;
  const Fn: TAsyncFn; const Context: IAsyncContext): IAsyncFuture;
var
  Job: TExecJob;
  Keep: IInterface;
begin
  CheckClosed;
  if Executor = nil then
  begin
    { the loop is about to end }
    if FExecutorShutdownCalled then
      raise EPyRuntimeError.Create('Executor shutdown has been called');
    { made when the first job comes }
    if FDefaultExecutor = nil then
      FDefaultExecutor := TThreadPoolExecutor.Create(FUT_DEFAULT_WORKERS,
        'asyncio');
    Executor := FDefaultExecutor;
  end;
  Job := TExecJob.Create(Self, Fn);
  { a reference of our own, as Start may drop the others }
  Keep := Job;
  Job.FContext := Context;
  Result := Job.FDest;
  Job.Start(Executor);
  Keep := nil;
end;

procedure TAsyncLoop.SetDefaultExecutor(Executor: TThreadPoolExecutor);
begin
  { its workers may still run, so it is freed with the loop }
  if FDefaultExecutor <> nil then
    FOldExecutors.Add(FDefaultExecutor);
  FDefaultExecutor := Executor;
end;

type
  { the thread that waits for the end of the executor }
  TShutdownJob = class
  private
    FExecutor: TThreadPoolExecutor;
    FRef: IAsyncLoopRef;
    FFut: IAsyncFuture;
    FThread: TThrThread;
    procedure Work;
    procedure Deliver(const Fut: IAsyncFuture);
  public
    constructor Create(ALoop: TAsyncLoop; AExecutor: TThreadPoolExecutor);
    destructor Destroy; override;
  end;

constructor TShutdownJob.Create(ALoop: TAsyncLoop;
  AExecutor: TThreadPoolExecutor);
begin
  inherited Create;
  FExecutor := AExecutor;
  FRef := ALoop.FRef;
  FFut := ALoop.CreateFuture;
  FThread := TThrThread.CreateTarget(@Work);
end;

destructor TShutdownJob.Destroy;
begin
  FThread.Free;
  inherited Destroy;
end;

procedure TShutdownJob.Work;
begin
  { this waits, so it needs a thread of its own }
  FExecutor.Shutdown(True);
  { wake the coroutine that waits in the loop }
  FRef.Post(TAsyncMethodCallable.Create(@Deliver), nil);
end;

procedure TShutdownJob.Deliver(const Fut: IAsyncFuture);
begin
  AsyncSetResultUnlessCancelled(FFut, JsonNull);
end;

procedure TAsyncLoop.ShutdownDefaultExecutor(Timeout: Double);
var
  Job: TShutdownJob;
  T: TAsyncTimeout;
begin
  FExecutorShutdownCalled := True;
  { there is none, or it is being shut down already }
  if (FDefaultExecutor = nil) or (FShutdownJob <> nil) then
    Exit;
  Job := TShutdownJob.Create(Self, FDefaultExecutor);
  FShutdownJob := Job;
  Job.FThread.Start;
  T := AsyncTimeout(Timeout);
  try
    T.Enter;
    try
      try
        { wait without blocking the loop }
        Job.FFut.AwaitIt;
      except
        on E: Exception do
        begin
          { turns the cancellation into a timeout error }
          T.Leave(E);
          raise;
        end;
      end;
      T.Leave(nil);
      { short, as the thread has nothing left to do }
      Job.FThread.Join;
    except
      on E: EPyTimeoutError do
      begin
        Warn('The executor did not finishing joining its threads within ' +
          PythonFloatRepr(Timeout) + ' seconds.', ERuntimeWarning);
        { give up waiting and go on }
        FDefaultExecutor.Shutdown(False);
      end;
    end;
  finally
    T.Free;
  end;
end;

{ ---- exceptions in callbacks ---- }

procedure LogErrorContext(const Context: TAsyncErrorContext);
var
  Text: string;
  Used: array of Boolean;
  I, J, Best: Integer;
begin
  Text := Context.Message;
  if Text = '' then
    Text := 'Unhandled exception in event loop';
  { sorted by name }
  Used := nil;
  SetLength(Used, Length(Context.Names));
  for I := 0 to High(Used) do
  begin
    { choose the smallest name that was not used yet }
    Best := -1;
    for J := 0 to High(Used) do
      if not Used[J] and ((Best < 0) or (Context.Names[J] <
        Context.Names[Best])) then
        Best := J;
    Used[Best] := True;
    Text := Text + #10 + Context.Names[Best] + ': ' + Context.Texts[Best];
  end;
  if Context.Exc <> nil then
    { log the exception together with the text }
    LogGetLogger('asyncio').Error(Text, [], LogKwExcInfo(LogExcInfo(
      AsyncExcName(Context.Exc), Context.Exc.Message)))
  else
    LogGetLogger('asyncio').Error(Text);
end;

procedure TAsyncLoop.DefaultExceptionHandler(
  const Context: TAsyncErrorContext);
var
  Full: TAsyncErrorContext;
  I: Integer;
begin
  if (FCurrentHandle = nil) or
    (FCurrentHandle.Impl.FSourceTraceback = nil) then
  begin
    LogErrorContext(Context);
    Exit;
  end;
  { no place known: at least say where the callback comes from }
  Full := Context;
  for I := 0 to High(Full.Names) do
    if Full.Names[I] = 'source_traceback' then
    begin
      LogErrorContext(Full);
      Exit;
    end;
  Full.Names := Copy(Full.Names);
  Full.Texts := Copy(Full.Texts);
  AddFrames(Full, 'handle_traceback', FCurrentHandle.Impl.FSourceTraceback);
  LogErrorContext(Full);
end;

type
  { calls the handler of the user in a context }
  THandlerCall = class
    Loop: TAsyncLoop;
    Context: TAsyncErrorContext;
    procedure Run(Arg: Pointer);
  end;

procedure THandlerCall.Run(Arg: Pointer);
begin
  Loop.FExceptionHandler(Loop, Context);
end;

procedure TAsyncLoop.CallExceptionHandler(const Context: TAsyncErrorContext;
  const RunIn_: IAsyncContext);
var
  Call: THandlerCall;
  Again: TAsyncErrorContext;
  Text: string;
  I: Integer;
begin
  { no handler of the user: write to the log }
  if not Assigned(FExceptionHandler) then
  begin
    DefaultExceptionHandler(Context);
    Exit;
  end;
  Call := THandlerCall.Create;
  try
    try
      Call.Loop := Self;
      Call.Context := Context;
      if RunIn_ <> nil then
        RunIn_.Context.Run(@Call.Run, nil)
      else
        Call.Run(nil);
    except
      on E: Exception do
      begin
        if AsyncIsBaseError(E) then
          raise;
        { the handler failed itself; report both errors }
        Again := AsyncErrorContext('Unhandled error in exception handler', E);
        Text := '{''message'': ' + PythonReprStr(Context.Message);
        if Context.Exc <> nil then
          Text := Text + ', ''exception'': ' + AsyncExcRepr(Context.Exc);
        for I := 0 to High(Context.Names) do
          Text := Text + ', ''' + Context.Names[I] + ''': ' +
            Context.Texts[I];
        AsyncAddText(Again, 'context', Text + '}');
        DefaultExceptionHandler(Again);
      end;
    end;
  finally
    Call.Free;
  end;
end;
