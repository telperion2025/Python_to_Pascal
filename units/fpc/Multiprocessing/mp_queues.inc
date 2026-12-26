{ queues.py }

{$IFDEF WINDOWS}
{ a message to a pipe is written in one piece, so no lock is needed }
const
  NEED_WRITE_LOCK = False;
{$ELSE}
const
  NEED_WRITE_LOCK = True;
{$ENDIF}

constructor TMpQueue.Create(AMaxSize: Integer; ACtx: TMpContext);
begin
  inherited Create;
  { 0 and below mean without a limit }
  if AMaxSize <= 0 then
    AMaxSize := SEM_VALUE_MAX;
  FMaxSize := AMaxSize;
  MpPipe(FReader, FWriter, False);
  FRLock := TMpLock.Create(ACtx);
  if NEED_WRITE_LOCK then
    FWLock := TMpLock.Create(ACtx);
  { counts the free places }
  FSem := TMpBoundedSemaphore.Create(AMaxSize, ACtx);
  Reset;
  {$IFDEF UNIX}
  WatchForks;
  {$ENDIF}
end;

destructor TMpQueue.Destroy;
begin
  if FFeeder <> nil then
  begin
    Close;
    { it may hang in a write that never ends }
    if FJoinCancelled and FFeeder.IsAlive then
      FAbandoned := True
    else
      FFeeder.Join;
  end;
  if not FAbandoned then
  begin
    { its thread has ended already }
    if FJoiner <> nil then
      TFinalizer(FJoiner).Cancel;
    FFeeder.Free;
    FNotEmpty.Free;
    FNotEmptyLock.Free;
    FReader.Free;
    FWriter.Free;
    FRLock.Free;
    FWLock.Free;
    FSem.Free;
  end;
  inherited Destroy;
end;

{ After CancelJoinThread the feeder thread may be left writing to a pipe
  that nobody reads. It keeps the queue until the process ends. }
procedure TMpQueue.FreeInstance;
begin
  if not FAbandoned then
    inherited FreeInstance;
end;

function TMpQueue.PyType: string;
begin
  Result := 'Queue';
end;

function TMpQueue.PyModule: string;
begin
  Result := 'multiprocessing.queues';
end;

function TMpQueue.GetState: TPickleValue;
begin
  AssertSpawning;
  { the values that still wait here stay with their owner }
  Result := MpArgs([FMaxSize, FReader, FWriter, FRLock, FWLock, FSem]);
end;

procedure TMpQueue.SetState(const State: TPickleValue);
begin
  FMaxSize := MpInt(State.Items[0]);
  FReader := TMpConnection(MpObj(State.Items[1]));
  FWriter := TMpConnection(MpObj(State.Items[2]));
  FRLock := TMpLock(MpObj(State.Items[3]));
  FWLock := TMpLock(MpObj(State.Items[4]));
  FSem := TMpBoundedSemaphore(MpObj(State.Items[5]));
  Reset;
  {$IFDEF UNIX}
  WatchForks;
  {$ENDIF}
end;

{ the threads of the parent do not exist in the child }
procedure TMpQueue.AfterFork;
begin
  Debug('Queue._after_fork()');
  Reset;
end;

procedure TMpQueue.Reset;
begin
  { not freed before, as it belongs to the parent }
  FNotEmptyLock := TThrLock.Create;
  FNotEmpty := TThrCondition.Create(FNotEmptyLock);
  FBuffer := nil;
  FHead := 0;
  FSentinel := False;
  FFeeder := nil;
  FJoiner := nil;
  FCloser := nil;
  FJoinCancelled := False;
  FClosed := False;
end;

procedure TMpQueue.CheckOpen;
begin
  if FClosed then
    raise EPyValueError.Create('Queue ' + Repr + ' is closed');
end;

procedure TMpQueue.Append(const V: TPickleValue);
begin
  { the feeder pickles it later }
  SetLength(FBuffer, Length(FBuffer) + 1);
  { An object may be freed before the feeder comes to it. If it cannot be
    pickled, the feeder reports that. }
  try
    FBuffer[High(FBuffer)] := Portable(V);
  except
    on Exception do
      FBuffer[High(FBuffer)] := V;
  end;
end;

{ takes the first value out of the buffer; the caller has the lock }
function TMpQueue.Next(out V: TPickleValue): Boolean;
begin
  Result := FHead < Length(FBuffer);
  if not Result then
    Exit;
  V := FBuffer[FHead];
  { let go of the value, the array itself stays for now }
  FBuffer[FHead] := PickleNone;
  Inc(FHead);
  if FHead = Length(FBuffer) then
  begin
    FBuffer := nil;
    FHead := 0;
  end
  { cut off the used part now and then }
  else if (FHead > 1000) and (FHead * 2 > Length(FBuffer)) then
  begin
    FBuffer := Copy(FBuffer, FHead, Length(FBuffer) - FHead);
    FHead := 0;
  end;
end;

procedure TMpQueue.Put(const V: TPickleValue; Block: Boolean;
  Timeout: Double);
begin
  CheckOpen;
  { no free place }
  if not FSem.Acquire(Block, Timeout) then
    raise EMpFull.Create('');
  FNotEmpty.Acquire;
  try
    { only a process that puts something needs the thread }
    if FFeeder = nil then
      StartThread;
    Append(V);
    FNotEmpty.Notify;
  finally
    FNotEmpty.Release;
  end;
end;

procedure TMpQueue.PutNowait(const V: TPickleValue);
begin
  Put(V, False);
end;

function TMpQueue.Get(Block: Boolean; Timeout: Double): TPickleValue;
var
  Deadline: Double;
  Data: TByteArray;
begin
  CheckOpen;
  if Block and IsNone(Timeout) then
  begin
    FRLock.Acquire;
    try
      { one message, and no other process in between }
      Data := FReader.RecvBytes;
    finally
      FRLock.Release;
    end;
    { a place is free again }
    FSem.Release;
  end
  else
  begin
    Deadline := 0;
    if Block then
      { the time for the lock counts too }
      Deadline := MonoTime + Timeout;
    if not FRLock.Acquire(Block, Timeout) then
      raise EMpEmpty.Create('');
    try
      if Block then
        Timeout := Deadline - MonoTime
      else
        Timeout := 0;
      if not FReader.Poll(Timeout) then
        raise EMpEmpty.Create('');
      Data := FReader.RecvBytes;
      FSem.Release;
    finally
      FRLock.Release;
    end;
  end;
  { outside of the lock, as this can take time }
  Result := MpLoads(Data);
end;

function TMpQueue.GetNowait: TPickleValue;
begin
  Result := Get(False);
end;

function TMpQueue.QSize: Integer;
begin
  { full size minus the free places }
  Result := FMaxSize - FSem.GetValue;
end;

function TMpQueue.Empty: Boolean;
begin
  Result := not FReader.Poll;
end;

function TMpQueue.Full: Boolean;
begin
  Result := FSem.IsZero;
end;

procedure TMpQueue.Close;
var
  F: TFinalizer;
begin
  { no more puts from here }
  FClosed := True;
  F := TFinalizer(FCloser);
  { so a second call does nothing }
  FCloser := nil;
  if F <> nil then
    F.Call;
end;

procedure TMpQueue.JoinThread;
var
  F: TFinalizer;
begin
  Debug('Queue.join_thread()');
  if not FClosed then
    raise EPyAssertionError.Create('Queue ' + Repr + ' not closed');
  F := TFinalizer(FJoiner);
  FJoiner := nil;
  if F <> nil then
    F.Call;
end;

procedure TMpQueue.CancelJoinThread;
var
  F: TFinalizer;
begin
  Debug('Queue.cancel_join_thread()');
  FJoinCancelled := True;
  F := TFinalizer(FJoiner);
  FJoiner := nil;
  { after this the process does not wait for the thread }
  if F <> nil then
    F.Cancel;
end;

procedure TMpQueue.TerminateBroken;
begin
  { no more writing to a pipe that nobody reads }
  FReader.Close;
  {$IFDEF WINDOWS}
  { this ends a write that hangs }
  FWriter.Close;
  {$ENDIF}
  Close;
  JoinThread;
end;

procedure TMpQueue.StartThread;
begin
  Debug('Queue._start_thread()');
  FBuffer := nil;
  FHead := 0;
  FFeeder := TMpQueueFeeder.Create('QueueFeederThread', tdTrue);
  FFeeder.FQueue := Self;
  Debug('doing self._thread.start()');
  try
    FFeeder.Start;
  except
    { a later Put can try again }
    FreeAndNil(FFeeder);
    raise;
  end;
  Debug('... done self._thread.start()');
  { so that all is sent before the process ends }
  if not FJoinCancelled then
    FJoiner := TFinalizer.Create(@FinalJoin, -5);
  { a higher number, so it runs before the join }
  FCloser := TFinalizer.Create(@FinalClose, 10);
end;

procedure TMpQueue.FinalJoin;
begin
  Debug('joining queue thread');
  FFeeder.Join;
  Debug('... queue thread joined');
end;

procedure TMpQueue.FinalClose;
begin
  Debug('telling queue thread to quit');
  FNotEmpty.Acquire;
  try
    { the thread ends when the buffer is empty }
    FSentinel := True;
    FNotEmpty.Notify;
  finally
    FNotEmpty.Release;
  end;
end;

procedure TMpQueue.OnFeederError(E: Exception; const Item: TPickleValue);
begin
  PrintExc(E);
end;

procedure TMpQueueFeeder.Run;
begin
  FQueue.Feed;
end;

procedure TMpQueue.Feed;
var
  V: TPickleValue;
  Data: TByteArray;
  Got: Boolean;
begin
  Debug('starting thread to feed data to pipe');
  repeat
    V := PickleNone;
    try
      FNotEmpty.Acquire;
      try
        { a value, or the sign to stop when none is left }
        repeat
          Got := Next(V);
          if Got or FSentinel then
            Break;
          FNotEmpty.Wait;
        until False;
      finally
        FNotEmpty.Release;
      end;
      { stop, and all has been sent }
      if not Got then
      begin
        Debug('feeder thread got sentinel -- exiting');
        FReader.Close;
        FWriter.Close;
        Exit;
      end;
      { outside of the lock, so Put need not wait }
      Data := MpDumps(V);
      if FWLock <> nil then
        FWLock.Acquire;
      try
        FWriter.SendBytes(Data);
      finally
        if FWLock <> nil then
          FWLock.Release;
      end;
    except
      on E: Exception do
      begin
        if FIgnoreEpipe and (E is EPyBrokenPipeError) then
          Exit;
        { the process ends, so nobody can use the message }
        if Exiting then
        begin
          Info('error in queue thread: ' + E.Message);
          Exit;
        end;
        { the value does not take a place in the pipe }
        FSem.Release;
        OnFeederError(E, V);
      end;
    end;
  until False;
end;

{ ---- with task_done ---- }

constructor TMpJoinableQueue.Create(AMaxSize: Integer; ACtx: TMpContext);
begin
  { on top of the plain queue }
  inherited Create(AMaxSize, ACtx);
  { counts the values that are not done yet }
  FUnfinished := TMpSemaphore.Create(0, ACtx);
  FCond := TMpCondition.Create(nil, ACtx);
end;

destructor TMpJoinableQueue.Destroy;
begin
  FUnfinished.Free;
  FCond.Free;
  inherited Destroy;
end;

function TMpJoinableQueue.PyType: string;
begin
  Result := 'JoinableQueue';
end;

function TMpJoinableQueue.GetState: TPickleValue;
begin
  Result := inherited GetState;
  PickleListAppend(Result, MpRef(FCond));
  PickleListAppend(Result, MpRef(FUnfinished));
end;

procedure TMpJoinableQueue.SetState(const State: TPickleValue);
begin
  inherited SetState(State);
  { the first six belong to the plain queue }
  FCond := TMpCondition(MpObj(State.Items[6]));
  FUnfinished := TMpSemaphore(MpObj(State.Items[7]));
end;

procedure TMpJoinableQueue.Put(const V: TPickleValue; Block: Boolean;
  Timeout: Double);
begin
  CheckOpen;
  if not FSem.Acquire(Block, Timeout) then
    raise EMpFull.Create('');
  { always in this order, else two processes could block }
  FNotEmpty.Acquire;
  try
    FCond.Acquire;
    try
      if FFeeder = nil then
        StartThread;
      Append(V);
      { one more that is not done }
      FUnfinished.Release;
      FNotEmpty.Notify;
    finally
      FCond.Release;
    end;
  finally
    FNotEmpty.Release;
  end;
end;

procedure TMpJoinableQueue.TaskDone;
begin
  FCond.Acquire;
  try
    { below 0 there is nothing to be done }
    if not FUnfinished.Acquire(False) then
      raise EPyValueError.Create('task_done() called too many times');
    { that was the last one }
    if FUnfinished.IsZero then
      FCond.NotifyAll;
  finally
    FCond.Release;
  end;
end;

procedure TMpJoinableQueue.Join;
begin
  FCond.Acquire;
  try
    { nothing to wait for }
    if not FUnfinished.IsZero then
      FCond.Wait;
  finally
    FCond.Release;
  end;
end;

{ ---- without a thread ---- }

constructor TMpSimpleQueue.Create(ACtx: TMpContext);
begin
  inherited Create;
  MpPipe(FReader, FWriter, False);
  FRLock := TMpLock.Create(ACtx);
  if NEED_WRITE_LOCK then
    FWLock := TMpLock.Create(ACtx);
end;

destructor TMpSimpleQueue.Destroy;
begin
  FReader.Free;
  FWriter.Free;
  FRLock.Free;
  FWLock.Free;
  inherited Destroy;
end;

function TMpSimpleQueue.PyType: string;
begin
  Result := 'SimpleQueue';
end;

function TMpSimpleQueue.PyModule: string;
begin
  Result := 'multiprocessing.queues';
end;

function TMpSimpleQueue.GetState: TPickleValue;
begin
  AssertSpawning;
  Result := MpArgs([FReader, FWriter, FRLock, FWLock]);
end;

procedure TMpSimpleQueue.SetState(const State: TPickleValue);
begin
  FReader := TMpConnection(MpObj(State.Items[0]));
  FWriter := TMpConnection(MpObj(State.Items[1]));
  FRLock := TMpLock(MpObj(State.Items[2]));
  FWLock := TMpLock(MpObj(State.Items[3]));
end;

procedure TMpSimpleQueue.Close;
begin
  FReader.Close;
  FWriter.Close;
end;

function TMpSimpleQueue.Empty: Boolean;
begin
  { looks without taking anything }
  Result := not FReader.Poll;
end;

function TMpSimpleQueue.Get: TPickleValue;
var
  Data: TByteArray;
begin
  FRLock.Acquire;
  try
    { one message, and no other process in between }
    Data := FReader.RecvBytes;
  finally
    FRLock.Release;
  end;
  { outside of the lock, as this can take time }
  Result := MpLoads(Data);
end;

procedure TMpSimpleQueue.Put(const V: TPickleValue);
var
  Data: TByteArray;
begin
  { before the lock, as this can take time }
  Data := MpDumps(V);
  if FWLock <> nil then
    FWLock.Acquire;
  try
    FWriter.SendBytes(Data);
  finally
    if FWLock <> nil then
      FWLock.Release;
  end;
end;
