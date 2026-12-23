{ pool.py }

const
  { how a task calls its function }
  TASK_APPLY = 0;
  TASK_MAP = 1;
  TASK_STARMAP = 2;
  TASK_RAISE = 3;

type
  { queue.SimpleQueue }
  TLocalQueue = class
  private
    FLock: TThrLock;
    FCond: TThrCondition;
    FValues: array of TPickleValue;
    FHead: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Put(const V: TPickleValue);
    function Get: TPickleValue;
    function TryGet(out V: TPickleValue): Boolean;
  end;

  { the jobs that are not done, with the lock for all of them }
  TPoolCache = class
  private
    FLock: TThrRLock;
    FJobs: array of TMpPoolJob;
    FPool: TMpPool;
    FRefs: Integer;
    function Find(Job: Int64): Integer;
  public
    constructor Create(APool: TMpPool);
    destructor Destroy; override;
    procedure AddRef;
    procedure DropRef;
    procedure Add(J: TMpPoolJob);
    procedure Remove(J: TMpPoolJob);
    procedure SetJob(Job, I: Int64; Success: Boolean;
      const V: TPickleValue);
    function Count: Integer;
  end;

  { the tasks of a job, made one by one }
  TTaskSequence = class
  private
    FMode: Integer;
    FFunc: TMpFunc;
    FJob, FIndex, FPos, FChunk: Int64;
    FArgs: TPickleValue;
    FSource: TMpSource;
    FEnded: Boolean;
    FIter: TMpIMapIterator;     { gets the number of tasks at the end }
    function NextValue(out V: TPickleValue): Boolean;
    function Next(out Mode: Integer; out Args: TPickleValue): Boolean;
  end;

  { queue.SimpleQueue for the sequences }
  TSequenceQueue = class
  private
    FLock: TThrLock;
    FCond: TThrCondition;
    FList: TList;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Put(S: TTaskSequence);
    function Get: TTaskSequence;
  end;

var
  JobCounter: Int64 = 0;

{ ---- queues inside of the process ---- }

constructor TLocalQueue.Create;
begin
  inherited Create;
  FLock := TThrLock.Create;
  FCond := TThrCondition.Create(FLock);
end;

destructor TLocalQueue.Destroy;
begin
  FCond.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TLocalQueue.Put(const V: TPickleValue);
begin
  FCond.Acquire;
  try
    SetLength(FValues, Length(FValues) + 1);
    FValues[High(FValues)] := V;
    FCond.Notify;
  finally
    FCond.Release;
  end;
end;

function TLocalQueue.TryGet(out V: TPickleValue): Boolean;
begin
  FCond.Acquire;
  try
    Result := FHead < Length(FValues);
    if Result then
    begin
      V := FValues[FHead];
      FValues[FHead] := PickleNone;
      Inc(FHead);
      if FHead = Length(FValues) then
      begin
        FValues := nil;
        FHead := 0;
      end;
    end;
  finally
    FCond.Release;
  end;
end;

function TLocalQueue.Get: TPickleValue;
begin
  while not TryGet(Result) do
  begin
    FCond.Acquire;
    try
      if FHead = Length(FValues) then
        FCond.Wait;
    finally
      FCond.Release;
    end;
  end;
end;

constructor TSequenceQueue.Create;
begin
  inherited Create;
  FLock := TThrLock.Create;
  FCond := TThrCondition.Create(FLock);
  FList := TList.Create;
end;

destructor TSequenceQueue.Destroy;
var
  I: Integer;
begin
  for I := 0 to FList.Count - 1 do
    TObject(FList[I]).Free;
  FList.Free;
  FCond.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TSequenceQueue.Put(S: TTaskSequence);
begin
  FCond.Acquire;
  try
    FList.Add(S);
    FCond.Notify;
  finally
    FCond.Release;
  end;
end;

function TSequenceQueue.Get: TTaskSequence;
begin
  FCond.Acquire;
  try
    while FList.Count = 0 do
      FCond.Wait;
    Result := TTaskSequence(FList[0]);
    FList.Delete(0);
  finally
    FCond.Release;
  end;
end;

{ ---- the jobs ---- }

constructor TPoolCache.Create(APool: TMpPool);
begin
  inherited Create;
  FLock := TThrRLock.Create;
  FPool := APool;
  FRefs := 1;
end;

destructor TPoolCache.Destroy;
begin
  FLock.Free;
  inherited Destroy;
end;

procedure TPoolCache.AddRef;
begin
  InterlockedIncrement(FRefs);
end;

{ a job may live longer than its pool }
procedure TPoolCache.DropRef;
begin
  if InterlockedDecrement(FRefs) = 0 then
    Free;
end;

function TPoolCache.Find(Job: Int64): Integer;
begin
  for Result := 0 to High(FJobs) do
    if FJobs[Result].FJob = Job then
      Exit;
  Result := -1;
end;

procedure TPoolCache.Add(J: TMpPoolJob);
begin
  FLock.Acquire;
  try
    SetLength(FJobs, Length(FJobs) + 1);
    FJobs[High(FJobs)] := J;
  finally
    FLock.Release;
  end;
end;

procedure TPoolCache.Remove(J: TMpPoolJob);
var
  I: Integer;
begin
  FLock.Acquire;
  try
    I := Find(J.FJob);
    if I < 0 then
      Exit;
    Delete(FJobs, I, 1);
    if (FJobs = nil) and (FPool <> nil) then
      FPool.FNotifier.Put(PickleNone);
  finally
    FLock.Release;
  end;
end;

procedure TPoolCache.SetJob(Job, I: Int64; Success: Boolean;
  const V: TPickleValue);
var
  K: Integer;
begin
  FLock.Acquire;
  try
    K := Find(Job);
    if K >= 0 then
      FJobs[K].DoSet(I, Success, V);
  finally
    FLock.Release;
  end;
end;

function TPoolCache.Count: Integer;
begin
  FLock.Acquire;
  Result := Length(FJobs);
  FLock.Release;
end;

constructor TMpPoolJob.Create(ACache: TObject);
begin
  inherited Create;
  FJob := InterlockedIncrement64(JobCounter) - 1;
  FCache := ACache;
  TPoolCache(ACache).AddRef;
  TPoolCache(ACache).Add(Self);
end;

procedure TMpPoolJob.Done;
begin
  TPoolCache(FCache).Remove(Self);
end;

destructor TMpPoolJob.Destroy;
begin
  if FCache <> nil then
  begin
    { a result that is just being set has the lock }
    TPoolCache(FCache).Remove(Self);
    TPoolCache(FCache).DropRef;
  end;
  inherited Destroy;
end;

constructor TMpAsyncResult.Create(ACache: TObject; ACallback: TMpCallback;
  AErrorCallback: TMpErrorCallback);
begin
  FEvent := TThrEvent.Create;
  FCallback := ACallback;
  FErrorCallback := AErrorCallback;
  inherited Create(ACache);
end;

constructor TMpAsyncResult.CreateMap(ACache: TObject; AChunkSize,
  ALength: Int64; ACallback: TMpCallback; AErrorCallback:
  TMpErrorCallback);
begin
  FIsMap := True;
  FSuccess := True;
  FValue := PickleList;
  SetLength(FValue.Items, ALength);
  FChunkSize := AChunkSize;
  if AChunkSize > 0 then
    FLeft := (ALength + AChunkSize - 1) div AChunkSize;
  Create(ACache, ACallback, AErrorCallback);
  if AChunkSize <= 0 then
  begin
    FEvent.SetEvent;
    Done;
  end;
end;

destructor TMpAsyncResult.Destroy;
begin
  inherited Destroy;
  FEvent.Free;
end;

function TMpAsyncResult.Repr: string;
var
  Name: string;
begin
  Name := 'ApplyResult';
  if FIsMap then
    Name := 'MapResult';
  Result := Format('<multiprocessing.pool.%s object at 0x%s>', [Name,
    LowerCase(HexStr(PtrUInt(Self), 12))]);
end;

function TMpAsyncResult.Ready: Boolean;
begin
  Result := FEvent.IsSet;
end;

function TMpAsyncResult.Successful: Boolean;
begin
  if not Ready then
    raise EPyValueError.Create(Repr + ' not ready');
  Result := FSuccess;
end;

procedure TMpAsyncResult.Wait(Timeout: Double);
begin
  FEvent.Wait(Timeout);
end;

function TMpAsyncResult.Get(Timeout: Double): TPickleValue;
begin
  Wait(Timeout);
  if not Ready then
    raise EMpTimeoutError.Create('');
  if not FSuccess then
    raise ExcFromValue(FValue.Items[0]);
  Result := FValue;
end;

{ V is the exception and its traceback }
procedure TMpAsyncResult.Fail(const V: TPickleValue);
begin
  FSuccess := False;
  FValue := V;
  FTraceback := V.Items[1].StringValue;
end;

procedure TMpAsyncResult.DoSet(I: Int64; Success: Boolean;
  const V: TPickleValue);
var
  J: Integer;
  E: Exception;
begin
  if FIsMap then
  begin
    Dec(FLeft);
    if not Success and FSuccess then
      Fail(V)
    else if Success and FSuccess then
      for J := 0 to High(V.Items) do
        FValue.Items[I * FChunkSize + J] := V.Items[J];
    if FLeft > 0 then
      Exit;
  end
  else if Success then
  begin
    FSuccess := True;
    FValue := V;
  end
  else
    Fail(V);
  try
    if FSuccess and Assigned(FCallback) then
      FCallback(FValue)
    else if not FSuccess and Assigned(FErrorCallback) then
    begin
      E := ExcFromValue(FValue.Items[0]);
      try
        FErrorCallback(E);
      finally
        E.Free;
      end;
    end;
  except
    on X: Exception do
      PrintExc(X);
  end;
  Done;
  FEvent.SetEvent;
end;

constructor TMpIMapIterator.Create(ACache: TObject; AUnordered,
  AChunked: Boolean);
begin
  FLock := TThrLock.Create;
  FCond := TThrCondition.Create(FLock);
  FUnordered := AUnordered;
  FChunked := AChunked;
  FLength := -1;
  FChunk := PickleList;
  inherited Create(ACache);
end;

destructor TMpIMapIterator.Destroy;
begin
  inherited Destroy;
  FCond.Free;
  FLock.Free;
end;

procedure TMpIMapIterator.DoSet(I: Int64; Success: Boolean;
  const V: TPickleValue);
var
  Item: TPickleValue;
  J: Integer;

  procedure Add(const X: TPickleValue);
  begin
    SetLength(FItems, Length(FItems) + 1);
    FItems[High(FItems)] := X;
    Inc(FIndex);
  end;

begin
  Item := MpArgs([Success, @V]);
  FCond.Acquire;
  try
    if FUnordered or (FIndex = I) then
    begin
      Add(Item);
      J := 0;
      while J < Length(FNumbers) do
        if FNumbers[J] = FIndex then
        begin
          Add(FUnsorted[J]);
          Delete(FUnsorted, J, 1);
          Delete(FNumbers, J, 1);
          J := 0;
        end
        else
          Inc(J);
      FCond.Notify;
    end
    else
    begin
      SetLength(FUnsorted, Length(FUnsorted) + 1);
      FUnsorted[High(FUnsorted)] := Item;
      SetLength(FNumbers, Length(FNumbers) + 1);
      FNumbers[High(FNumbers)] := I;
    end;
    if FIndex = FLength then
      Done;
  finally
    FCond.Release;
  end;
end;

procedure TMpIMapIterator.SetTotal(N: Int64);
begin
  FCond.Acquire;
  try
    FLength := N;
    if FIndex = FLength then
    begin
      FCond.Notify;
      Done;
    end;
  finally
    FCond.Release;
  end;
end;

function TMpIMapIterator.NextItem(out V: TPickleValue; Timeout: Double):
  Boolean;
var
  Item: TPickleValue;
begin
  FCond.Acquire;
  try
    if FHead = Length(FItems) then
    begin
      if FIndex = FLength then
        Exit(False);
      FCond.Wait(Timeout);
      if FHead = Length(FItems) then
      begin
        if FIndex = FLength then
          Exit(False);
        raise EMpTimeoutError.Create('');
      end;
    end;
    Item := FItems[FHead];
    FItems[FHead] := PickleNone;
    Inc(FHead);
    if FHead = Length(FItems) then
    begin
      FItems := nil;
      FHead := 0;
    end;
  finally
    FCond.Release;
  end;
  V := Item.Items[1];
  if not Item.Items[0].BoolValue then
    raise ExcFromValue(V.Items[0]);
  Result := True;
end;

function TMpIMapIterator.Next(out V: TPickleValue; Timeout: Double):
  Boolean;
begin
  if not FChunked then
    Exit(NextItem(V, Timeout));
  { a generator over the chunks, which ends with an exception }
  while FChunkPos = Length(FChunk.Items) do
  begin
    if FFailed then
      Exit(False);
    try
      if not NextItem(FChunk, Timeout) then
      begin
        FChunk := PickleList;
        FFailed := True;
      end;
    except
      FFailed := True;
      FChunk := PickleList;
      FChunkPos := 0;
      raise;
    end;
    FChunkPos := 0;
  end;
  V := FChunk.Items[FChunkPos];
  Inc(FChunkPos);
  Result := True;
end;

{ ---- the tasks of a job ---- }

function TTaskSequence.NextValue(out V: TPickleValue): Boolean;
begin
  if Assigned(FSource) then
    Result := FSource(V)
  else
  begin
    Result := FPos < Length(FArgs.Items);
    if Result then
      V := FArgs.Items[FPos];
    Inc(FPos);
  end;
end;

{ _guarded_task_generation over _get_tasks }
function TTaskSequence.Next(out Mode: Integer; out Args: TPickleValue):
  Boolean;
var
  V: TPickleValue;
begin
  if FEnded then
    Exit(False);
  Mode := FMode;
  if FMode = TASK_APPLY then
  begin
    if FFunc = nil then ;
    if FChunk = 0 then
    begin
      { a job of one call }
      Args := FArgs;
      FEnded := True;
      Exit(True);
    end;
  end;
  Args := PickleTuple;
  try
    while Length(Args.Items) < Max(FChunk, Int64(1)) do
    begin
      if not NextValue(V) then
      begin
        FEnded := True;
        Break;
      end;
      PickleListAppend(Args, V);
    end;
  except
    on E: Exception do
    begin
      FEnded := True;
      Mode := TASK_RAISE;
      Args := ExcToValue(E);
    end;
  end;
  Result := Length(Args.Items) > 0;
end;

{ ---- the worker ---- }

{ a function as an argument for a worker: its name, or its address where
  that has a meaning }
function FunctionRef(const Fn: TMpCallable; SameMemory: Boolean):
  TPickleValue;
begin
  if not SameMemory then
    Exit(FunctionName(Fn));
  if not IsCallable(Fn) then
    Exit(PickleNone);
  Result := MpArgs([Int64(PtrUInt(Pointer(Fn.Func))),
    Int64(PtrUInt(Pointer(Fn.Proc)))]);
end;

function RefToFunction(const V: TPickleValue; SameMemory: Boolean):
  TMpCallable;
begin
  if SameMemory and (V.Kind = pkTuple) then
  begin
    Result.Func := TMpFunc(Pointer(PtrInt(MpInt(V.Items[0]))));
    Result.Proc := TMpProc(Pointer(PtrInt(MpInt(V.Items[1]))));
  end
  else
    Result := FunctionOf(V);
end;

function TracebackText(E: Exception): string;
var
  Lines: TStringArray;
  I: Integer;
begin
  Lines := ExcLines(E);
  Result := '';
  for I := 0 to High(Lines) do
    Result := Result + Lines[I];
end;

{ does a task: (job, i, mode, function, args); the result is
  (job, i, success, value) }
function RunTask(const Task: TPickleValue; SameMemory: Boolean):
  TPickleValue;
var
  Fn: TMpCallable;
  Args, V: TPickleValue;
  I: Integer;
begin
  Args := Task.Items[4];
  try
    if MpInt(Task.Items[2]) = TASK_RAISE then
      raise ExcFromValue(Args);
    Fn := RefToFunction(Task.Items[3], SameMemory);
    case MpInt(Task.Items[2]) of
      TASK_APPLY: V := CallIt(Fn, Args);
      TASK_MAP:
        begin
          V := PickleList;
          for I := 0 to High(Args.Items) do
            PickleListAppend(V, CallIt(Fn, MpArgs([@Args.Items[I]])));
        end;
    else
      V := PickleList;
      for I := 0 to High(Args.Items) do
        PickleListAppend(V, CallIt(Fn, Args.Items[I]));
    end;
    Result := MpArgs([@Task.Items[0], @Task.Items[1], True, @V]);
  except
    on E: EMpSystemExit do
      raise;
    on E: Exception do
    begin
      V := ExcToValue(E);
      V := MpArgs([@V, TracebackText(E)]);
      Result := MpArgs([@Task.Items[0], @Task.Items[1], False, @V]);
    end;
  end;
end;

{ the arguments: inqueue, outqueue, initializer, initargs, maxtasks and
  whether the memory is that of the parent }
procedure PoolWorker(const Args: TPickleValue);
var
  InQ, OutQ: TMpSimpleQueue;
  Init: TMpCallable;
  MaxTasks, Completed: Int64;
  Task, R, V: TPickleValue;
  X: EMpMaybeEncodingError;
begin
  InQ := TMpSimpleQueue(MpObj(Args.Items[0]));
  OutQ := TMpSimpleQueue(MpObj(Args.Items[1]));
  InQ.FWriter.Close;
  OutQ.FReader.Close;
  Init := RefToFunction(Args.Items[2], Args.Items[5].BoolValue);
  if IsCallable(Init) then
    CallIt(Init, Args.Items[3]);
  MaxTasks := MpInt(Args.Items[4]);
  Completed := 0;
  while (MaxTasks = 0) or (Completed < MaxTasks) do
  begin
    try
      Task := InQ.Get;
    except
      on E: Exception do
      begin
        if not (E is EPyEOFError) and not (E is EPyOSError) then
          raise;
        Debug('worker got EOFError or OSError -- exiting');
        Break;
      end;
    end;
    if Task.Kind = pkNone then
    begin
      Debug('worker got sentinel -- exiting');
      Break;
    end;
    R := RunTask(Task, False);
    try
      OutQ.Put(R);
    except
      on E: Exception do
      begin
        X := EMpMaybeEncodingError.Create('Error sending result: ''' +
          MpRepr(R.Items[3]) + '''. Reason: ''' + MpExcRepr(E) + '''');
        try
          Debug('Possible encoding error while sending result: ' +
            X.Message);
          V := ExcToValue(X);
        finally
          X.Free;
        end;
        V := MpArgs([@V, '']);
        OutQ.Put(MpArgs([@Task.Items[0], @Task.Items[1], False, @V]));
      end;
    end;
    Inc(Completed);
  end;
  Debug(Format('worker exiting after %d tasks', [Completed]));
end;

{ ---- the pool ---- }

constructor TMpPool.Create(Processes: Integer; Initializer: TMpProc);
begin
  Create(Processes, Initializer, []);
end;

constructor TMpPool.Create(Processes: Integer; Initializer: TMpProc;
  const InitArgs: array of const; MaxTasksPerChild: Integer;
  ACtx: TMpContext);
begin
  inherited Create;
  FCtx := ACtx;
  if FCtx = nil then
    FCtx := DefaultContext;
  if FCtx.FName = '' then
    FCtx := MpGetContext(FCtx.StartMethod);
  FCache := TPoolCache.Create(Self);
  SetupQueues;
  FTasks := TSequenceQueue.Create;
  FNotifier := TMpSimpleQueue.Create(FCtx);
  FMaxTasks := MaxTasksPerChild;
  FInitializer := Initializer;
  FInitArgs := MpArgs(InitArgs);
  if Processes = MP_CPUS then
    Processes := MpCpuCount;
  if Processes < 1 then
    raise EPyValueError.Create('Number of processes must be at least 1');
  if MaxTasksPerChild < 0 then
    raise EPyValueError.Create('maxtasksperchild must be a positive int or ' +
      'None');
  FCount := Processes;
  try
    Repopulate;
  except
    TerminateWorkers;
    JoinWorkers;
    raise;
  end;
  FWorkersState := psRun;
  FTasksState := psRun;
  FResultsState := psRun;
  FWorkerHandler := TThrThread.CreateTarget(@HandleWorkers, '', tdTrue,
    '_handle_workers');
  FWorkerHandler.Start;
  FTaskHandler := TThrThread.CreateTarget(@HandleTasks, '', tdTrue,
    '_handle_tasks');
  FTaskHandler.Start;
  FResultHandler := TThrThread.CreateTarget(@HandleResults, '', tdTrue,
    '_handle_results');
  FResultHandler.Start;
  FFinal := TFinalizer.Create(@DoTerminate, 15);
  FState := psRun;
end;

destructor TMpPool.Destroy;
var
  I: Integer;
  Cache: TPoolCache;
begin
  if FFinal <> nil then
    TFinalizer(FFinal).Call;
  FWorkerHandler.Free;
  FTaskHandler.Free;
  FResultHandler.Free;
  Cache := TPoolCache(FCache);
  if Cache <> nil then
  begin
    Cache.FLock.Acquire;
    Cache.FPool := nil;
    Cache.FLock.Release;
    Cache.DropRef;
  end;
  for I := 0 to High(FWorkers) do
    FWorkers[I].Free;
  FTasks.Free;
  FNotifier.Free;
  FInQueue.Free;
  FOutQueue.Free;
  inherited Destroy;
end;

function TMpPool.PyType: string;
begin
  Result := 'Pool';
end;

function TMpPool.Repr: string;
const
  NAMES: array[TMpPoolState] of string = ('INIT', 'RUN', 'CLOSE',
    'TERMINATE');
begin
  Result := Format('<multiprocessing.pool.%s state=%s pool_size=%d>',
    [PyType, NAMES[FState], WorkerCount]);
end;

procedure TMpPool.SetupQueues;
begin
  FInQueue := TMpSimpleQueue.Create(FCtx);
  FOutQueue := TMpSimpleQueue.Create(FCtx);
end;

{ only the task handler writes, so no lock is taken }
procedure TMpPool.PutTask(const V: TPickleValue);
begin
  FInQueue.FWriter.Send(V);
end;

function TMpPool.GetResult: TPickleValue;
begin
  Result := FOutQueue.FReader.Recv;
end;

procedure TMpPool.PutResult(const V: TPickleValue);
begin
  FOutQueue.Put(V);
end;

function TMpPool.PoolRef(Func: TMpFunc): TPickleValue;
begin
  Result := FunctionRef(FuncCallable(Func), False);
end;

function TMpPool.WorkerCount: Integer;
begin
  Result := Length(FWorkers);
end;

procedure TMpPool.AddWorker;
var
  P: TMpProcess;
  Init: TPickleValue;
  Fork: Boolean;
begin
  Fork := FCtx.StartMethod = 'fork';
  Init := FunctionRef(ProcCallable(FInitializer), Fork);
  P := FCtx.NewProcess(@PoolWorker, [FInQueue, FOutQueue, @Init, @FInitArgs,
    FMaxTasks, Fork]);
  try
    P.Name := StringReplace(P.Name, 'Process', 'PoolWorker',
      [rfReplaceAll]);
    P.Daemon := True;
    P.Start;
  except
    P.Free;
    raise;
  end;
  SetLength(FWorkers, Length(FWorkers) + 1);
  FWorkers[High(FWorkers)] := P;
end;

procedure TMpPool.Repopulate;
begin
  while WorkerCount < FCount do
  begin
    AddWorker;
    Debug('added worker');
  end;
end;

function TMpPool.JoinExited: Boolean;
var
  I, Code: Integer;
begin
  Result := False;
  for I := High(FWorkers) downto 0 do
    if FWorkers[I].GetExitCode(Code) then
    begin
      Debug('cleaning up worker ' + IntToStr(I));
      FWorkers[I].Join;
      FWorkers[I].Free;
      Result := True;
      Delete(FWorkers, I, 1);
    end;
end;

procedure TMpPool.TerminateWorkers;
var
  I, Code: Integer;
begin
  Debug('terminating workers');
  for I := 0 to High(FWorkers) do
    if not FWorkers[I].GetExitCode(Code) then
      FWorkers[I].Terminate;
end;

procedure TMpPool.JoinWorkers;
var
  I: Integer;
begin
  Debug('joining pool workers');
  for I := 0 to High(FWorkers) do
    if FWorkers[I].IsAlive then
    begin
      Debug('cleaning up worker ' + IntToStr(FWorkers[I].Pid));
      FWorkers[I].Join;
    end;
end;

procedure TMpPool.CheckRunning;
begin
  if FState <> psRun then
    raise EPyValueError.Create('Pool not running');
end;

procedure TMpPool.WaitForUpdates;
var
  List: array of TObject;
  I: Integer;
begin
  List := nil;
  SetLength(List, Length(FWorkers) + 2);
  for I := 0 to High(FWorkers) do
    List[I] := FWorkers[I];
  List[Length(FWorkers)] := FOutQueue.FReader;
  List[Length(FWorkers) + 1] := FNotifier.FReader;
  MpWait(List);
  while not FNotifier.Empty do
    FNotifier.Get;
end;

{ replaces the workers that have ended }
procedure TMpPool.HandleWorkers;
begin
  while (FWorkersState = psRun) or ((FWorkersState <> psTerminate) and
    (TPoolCache(FCache).Count > 0)) do
  begin
    if JoinExited then
      Repopulate;
    WaitForUpdates;
  end;
  TSequenceQueue(FTasks).Put(nil);
  Debug('worker handler exiting');
end;

procedure TMpPool.HandleTasks;
var
  S: TTaskSequence;
  Mode, I: Integer;
  Args, Ref: TPickleValue;
  Stop: Boolean;

  { puts the tasks into the queue; False if the pool is terminated }
  function PutAll: Boolean;
  begin
    while S.Next(Mode, Args) do
    begin
      if FTasksState <> psRun then
      begin
        Debug('task handler found thread._state != RUN');
        Exit(False);
      end;
      try
        if Mode = TASK_RAISE then
          Ref := PickleNone
        else
          Ref := PoolRef(S.FFunc);
        PutTask(MpArgs([S.FJob, S.FIndex, Mode, @Ref, @Args]));
      except
        on E: Exception do
        begin
          Args := ExcToValue(E);
          TPoolCache(FCache).SetJob(S.FJob, S.FIndex, False, MpArgs(
            [@Args, '']));
        end;
      end;
      Inc(S.FIndex);
    end;
    { its caller may have freed it }
    if S.FIter <> nil then
    begin
      Debug('doing set_length()');
      TPoolCache(FCache).FLock.Acquire;
      try
        if TPoolCache(FCache).Find(S.FJob) >= 0 then
          S.FIter.SetTotal(S.FIndex);
      finally
        TPoolCache(FCache).FLock.Release;
      end;
    end;
    Result := True;
  end;

begin
  Stop := False;
  while not Stop do
  begin
    S := TSequenceQueue(FTasks).Get;
    if S = nil then
    begin
      Debug('task handler got sentinel');
      Break;
    end;
    try
      Stop := not PutAll;
    finally
      S.Free;
    end;
  end;
  try
    Debug('task handler sending sentinel to result handler');
    PutResult(PickleNone);
    Debug('task handler sending sentinel to workers');
    for I := 1 to WorkerCount do
      PutTask(PickleNone);
  except
    on E: EPyOSError do
      Debug('task handler got OSError when sending sentinels');
  end;
  Debug('task handler exiting');
end;

procedure TMpPool.DrainResults;
var
  I: Integer;
begin
  Debug('ensuring that outqueue is not full');
  { the task handler may be blocked }
  try
    for I := 1 to 10 do
      if FOutQueue.FReader.Poll then
        GetResult
      else
        Break;
  except
    on E: Exception do
      if not (E is EPyEOFError) and not (E is EPyOSError) then
        raise;
  end;
end;

procedure TMpPool.HandleResults;
var
  Cache: TPoolCache;
  V: TPickleValue;

  { False if the queue is broken }
  function GetOne: Boolean;
  begin
    Result := True;
    try
      V := GetResult;
    except
      on E: Exception do
      begin
        if not (E is EPyEOFError) and not (E is EPyOSError) then
          raise;
        Debug('result handler got EOFError/OSError -- exiting');
        Result := False;
      end;
    end;
  end;

  procedure SetOne;
  begin
    Cache.SetJob(MpInt(V.Items[0]), MpInt(V.Items[1]),
      V.Items[2].BoolValue, V.Items[3]);
  end;

begin
  Cache := TPoolCache(FCache);
  repeat
    if not GetOne then
      Exit;
    if FResultsState <> psRun then
    begin
      Debug('result handler found thread._state=TERMINATE');
      Break;
    end;
    if V.Kind = pkNone then
    begin
      Debug('result handler got sentinel');
      Break;
    end;
    SetOne;
  until False;
  while (Cache.Count > 0) and (FResultsState <> psTerminate) do
  begin
    if not GetOne then
      Exit;
    if V.Kind = pkNone then
      Debug('result handler ignoring extra sentinel')
    else
      SetOne;
  end;
  DrainResults;
  Debug('result handler exiting: len(cache)=' + IntToStr(Cache.Count));
end;

{ ---- calls ---- }

function TMpPool.GetSequence(Mode: Integer; Func: TMpFunc;
  const Args: TPickleValue; ChunkSize: Int64): TObject;
var
  S: TTaskSequence;
begin
  S := TTaskSequence.Create;
  S.FMode := Mode;
  S.FFunc := Func;
  S.FArgs := Args;
  S.FChunk := ChunkSize;
  Result := S;
end;

function TMpPool.ApplyAsync(Func: TMpFunc; const Args: TPickleValue;
  Callback: TMpCallback; ErrorCallback: TMpErrorCallback): TMpAsyncResult;
var
  S: TTaskSequence;
begin
  CheckRunning;
  Result := TMpAsyncResult.Create(FCache, Callback, ErrorCallback);
  S := TTaskSequence(GetSequence(TASK_APPLY, Func, Args, 0));
  S.FJob := Result.FJob;
  TSequenceQueue(FTasks).Put(S);
end;

function TMpPool.DoMap(Mode: Integer; Func: TMpFunc;
  const Items: TPickleValue; ChunkSize: Int64; Callback: TMpCallback;
  ErrorCallback: TMpErrorCallback): TMpAsyncResult;
var
  S: TTaskSequence;
  L: TPickleValue;
  N, Parts: Int64;
begin
  CheckRunning;
  L := ItemsOf(Items);
  N := Length(L.Items);
  if ChunkSize = 0 then
  begin
    Parts := Max(WorkerCount, 1) * 4;
    ChunkSize := (N + Parts - 1) div Parts;
  end;
  if ChunkSize < 0 then
    raise EPyValueError.Create('Stop argument for islice() must be None or ' +
      'an integer: 0 <= x <= sys.maxsize.');
  if N = 0 then
    ChunkSize := 0;
  Result := TMpAsyncResult.CreateMap(FCache, ChunkSize, N, Callback,
    ErrorCallback);
  S := TTaskSequence(GetSequence(Mode, Func, L, ChunkSize));
  S.FJob := Result.FJob;
  TSequenceQueue(FTasks).Put(S);
end;

function TMpPool.DoIMap(Func: TMpFunc; const Items: TPickleValue;
  Source: TMpSource; ChunkSize: Int64; Unordered: Boolean): TMpIMapIterator;
var
  S: TTaskSequence;
  L: TPickleValue;
  Mode: Integer;
begin
  CheckRunning;
  if ChunkSize < 1 then
    raise EPyValueError.Create('Chunksize must be 1+, not ' +
      IntToStr(ChunkSize));
  L := PickleNone;
  if not Assigned(Source) then
    L := ItemsOf(Items);
  Mode := TASK_MAP;
  if ChunkSize = 1 then
    Mode := TASK_APPLY;
  Result := TMpIMapIterator.Create(FCache, Unordered, ChunkSize > 1);
  S := TTaskSequence(GetSequence(Mode, Func, L, ChunkSize));
  S.FJob := Result.FJob;
  S.FSource := Source;
  S.FIter := Result;
  TSequenceQueue(FTasks).Put(S);
end;

function TMpPool.WaitAndFree(R: TMpAsyncResult): TPickleValue;
begin
  try
    Result := R.Get;
  finally
    R.Free;
  end;
end;

function TMpPool.Apply(Func: TMpFunc; const Args: TPickleValue):
  TPickleValue;
begin
  Result := WaitAndFree(ApplyAsync(Func, Args));
end;

function TMpPool.Map(Func: TMpFunc; const Items: TPickleValue;
  ChunkSize: Int64): TPickleValue;
begin
  Result := WaitAndFree(MapAsync(Func, Items, ChunkSize));
end;

function TMpPool.MapAsync(Func: TMpFunc; const Items: TPickleValue;
  ChunkSize: Int64; Callback: TMpCallback;
  ErrorCallback: TMpErrorCallback): TMpAsyncResult;
begin
  Result := DoMap(TASK_MAP, Func, Items, ChunkSize, Callback,
    ErrorCallback);
end;

function TMpPool.StarMap(Func: TMpFunc; const Items: TPickleValue;
  ChunkSize: Int64): TPickleValue;
begin
  Result := WaitAndFree(StarMapAsync(Func, Items, ChunkSize));
end;

function TMpPool.StarMapAsync(Func: TMpFunc; const Items: TPickleValue;
  ChunkSize: Int64; Callback: TMpCallback;
  ErrorCallback: TMpErrorCallback): TMpAsyncResult;
begin
  Result := DoMap(TASK_STARMAP, Func, Items, ChunkSize, Callback,
    ErrorCallback);
end;

function TMpPool.IMap(Func: TMpFunc; const Items: TPickleValue;
  ChunkSize: Int64): TMpIMapIterator;
begin
  Result := DoIMap(Func, Items, nil, ChunkSize, False);
end;

function TMpPool.IMap(Func: TMpFunc; Source: TMpSource; ChunkSize: Int64):
  TMpIMapIterator;
begin
  Result := DoIMap(Func, PickleNone, Source, ChunkSize, False);
end;

function TMpPool.IMapUnordered(Func: TMpFunc; const Items: TPickleValue;
  ChunkSize: Int64): TMpIMapIterator;
begin
  Result := DoIMap(Func, Items, nil, ChunkSize, True);
end;

function TMpPool.IMapUnordered(Func: TMpFunc; Source: TMpSource;
  ChunkSize: Int64): TMpIMapIterator;
begin
  Result := DoIMap(Func, PickleNone, Source, ChunkSize, True);
end;

{ ---- the end ---- }

procedure TMpPool.Close;
begin
  Debug('closing pool');
  if FState <> psRun then
    Exit;
  FState := psClose;
  FWorkersState := psClose;
  FNotifier.Put(PickleNone);
end;

procedure TMpPool.Terminate;
var
  F: TFinalizer;
begin
  Debug('terminating pool');
  FState := psTerminate;
  F := TFinalizer(FFinal);
  FFinal := nil;
  if F <> nil then
    F.Call;
end;

procedure TMpPool.Join;
begin
  Debug('joining pool');
  if FState = psRun then
    raise EPyValueError.Create('Pool is still running');
  FWorkerHandler.Join;
  FTaskHandler.Join;
  FResultHandler.Join;
  JoinWorkers;
end;

{ takes tasks away, so that the task handler is not blocked by a full
  pipe; the workers get no more }
procedure TMpPool.HelpFinish;
begin
  Debug('removing tasks from inqueue until task handler finished');
  FInQueue.FRLock.Acquire;
  while FTaskHandler.IsAlive and FInQueue.FReader.Poll do
  begin
    FInQueue.FReader.RecvBytes;
    Sleep(0);
  end;
end;

procedure TMpPool.DoTerminate;
begin
  Debug('finalizing pool');
  FWorkersState := psTerminate;
  FNotifier.Put(PickleNone);
  FTasksState := psTerminate;
  Debug('helping task handler/workers to finish');
  HelpFinish;
  if not FResultHandler.IsAlive and (TPoolCache(FCache).Count <> 0) then
    raise EPyAssertionError.Create('Cannot have cache with result_handler ' +
      'not alive');
  FResultsState := psTerminate;
  FNotifier.Put(PickleNone);
  PutResult(PickleNone);
  Debug('joining worker handler');
  FWorkerHandler.Join;
  TerminateWorkers;
  Debug('joining task handler');
  FTaskHandler.Join;
  Debug('joining result handler');
  FResultHandler.Join;
  JoinWorkers;
end;

{ ---- with threads ---- }

type
  TPoolThread = class(TThrThread)
  private
    FPool: TMpThreadPool;
  public
    procedure Run; override;
  end;

procedure TPoolThread.Run;
var
  Task: TPickleValue;
  Completed: Int64;
begin
  if Assigned(FPool.FInitializer) then
    FPool.FInitializer(FPool.FInitArgs);
  Completed := 0;
  while (FPool.FMaxTasks = 0) or (Completed < FPool.FMaxTasks) do
  begin
    Task := TLocalQueue(FPool.FIn).Get;
    if Task.Kind = pkNone then
    begin
      Debug('worker got sentinel -- exiting');
      Break;
    end;
    TLocalQueue(FPool.FOut).Put(RunTask(Task, True));
    Inc(Completed);
  end;
  Debug(Format('worker exiting after %d tasks', [Completed]));
end;

destructor TMpThreadPool.Destroy;
var
  I: Integer;
begin
  inherited Destroy;
  for I := 0 to High(FThreads) do
    FThreads[I].Free;
  FIn.Free;
  FOut.Free;
end;

function TMpThreadPool.PyType: string;
begin
  Result := 'ThreadPool';
end;

procedure TMpThreadPool.SetupQueues;
begin
  FIn := TLocalQueue.Create;
  FOut := TLocalQueue.Create;
end;

procedure TMpThreadPool.PutTask(const V: TPickleValue);
begin
  TLocalQueue(FIn).Put(V);
end;

function TMpThreadPool.GetResult: TPickleValue;
begin
  Result := TLocalQueue(FOut).Get;
end;

procedure TMpThreadPool.PutResult(const V: TPickleValue);
begin
  TLocalQueue(FOut).Put(V);
end;

procedure TMpThreadPool.DrainResults;
begin
end;

procedure TMpThreadPool.HelpFinish;
var
  V: TPickleValue;
  I: Integer;
begin
  while TLocalQueue(FIn).TryGet(V) do
    ;
  for I := 1 to WorkerCount do
    PutTask(PickleNone);
end;

function TMpThreadPool.WorkerCount: Integer;
begin
  Result := Length(FThreads);
end;

procedure TMpThreadPool.AddWorker;
var
  T: TPoolThread;
begin
  T := TPoolThread.Create('', tdTrue);
  T.FPool := Self;
  SetLength(FThreads, Length(FThreads) + 1);
  FThreads[High(FThreads)] := T;
  T.Start;
end;

function TMpThreadPool.JoinExited: Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := High(FThreads) downto 0 do
    if not FThreads[I].IsAlive then
    begin
      FThreads[I].Free;
      Delete(FThreads, I, 1);
      Result := True;
    end;
end;

procedure TMpThreadPool.WaitForUpdates;
begin
  MpWait([FNotifier.FReader]);
  while not FNotifier.Empty do
    FNotifier.Get;
end;

procedure TMpThreadPool.TerminateWorkers;
begin
end;

procedure TMpThreadPool.JoinWorkers;
var
  I: Integer;
begin
  for I := 0 to High(FThreads) do
    FThreads[I].Join;
end;

function TMpThreadPool.PoolRef(Func: TMpFunc): TPickleValue;
begin
  Result := FunctionRef(FuncCallable(Func), True);
end;
