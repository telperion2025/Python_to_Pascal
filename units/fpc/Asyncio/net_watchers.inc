{ the watchers of child processes of unix_events.py }

{$IFDEF UNIX}
const
  SysPidfdOpen = 434;

var
  { the one that AsyncGetChildWatcher made }
  MadeWatcher: TAsyncChildWatcher = nil;
  WatcherLock: TRTLCriticalSection;

procedure LogDebug(const Text: string);
begin
  LogGetLogger('asyncio').Debug(Text);
end;

procedure WarnDeprecated(const Name: string);
begin
  Warn('''' + Name + ''' is deprecated as of Python 3.12 and will be ' +
    'removed in Python 3.14.', EDeprecationWarning);
end;

{ waitstatus_to_exitcode }
function CodeOfStatus(Status: Integer): Integer;
begin
  if WIFEXITED(Status) then
    Result := WEXITSTATUS(Status)
  else
    { ended by a signal }
    Result := -WTERMSIG(Status);
end;

{ the pid, 0 if it still runs, or -1 if there is no such child }
function WaitForPid(Pid: Integer; Flags: Integer; out Code: Integer):
  Integer;
var
  Status: LongInt;
begin
  Status := 0;
  repeat
    Result := fpWaitPid(Pid, Status, Flags);
  until (Result >= 0) or (fpGetErrno <> ESysEINTR);
  Code := CodeOfStatus(Status);
end;

function PidfdOpen(Pid: Integer): Integer;
begin
  Result := -1;
  {$IFDEF LINUX}
  Result := Do_SysCall(SysPidfdOpen, Pid, 0);
  {$ENDIF}
end;

function AsyncCanUsePidfd: Boolean;
var
  Fd: Integer;
begin
  Fd := PidfdOpen(fpGetPid);
  Result := Fd >= 0;
  if Result then
    fpClose(Fd);
end;

procedure TAsyncChildWatcher.Enter;
begin
end;

procedure TAsyncChildWatcher.Leave;
begin
end;

{ ---- the one of the policy ---- }

procedure AttachWatcher(Watcher: TObject; Loop: TAsyncLoop);
begin
  (Watcher as TAsyncChildWatcher).AttachLoop(Loop);
end;

{ nil when the loops do without one }
function UserWatcher: TAsyncChildWatcher;
begin
  Result := TAsyncChildWatcher(AsyncGetEventLoopPolicy.Watcher);
end;

function AsyncGetChildWatcher: TAsyncChildWatcher;
var
  Policy: TAsyncPolicy;
begin
  Policy := AsyncGetEventLoopPolicy;
  if Policy.Watcher = nil then
  begin
    FreeAndNil(MadeWatcher);
    if AsyncCanUsePidfd then
      MadeWatcher := TAsyncPidfdChildWatcher.Create
    else
      MadeWatcher := TAsyncThreadedChildWatcher.Create;
    Policy.Watcher := MadeWatcher;
  end;
  WarnDeprecated('get_child_watcher');
  Result := TAsyncChildWatcher(Policy.Watcher);
end;

procedure AsyncSetChildWatcher(Watcher: TAsyncChildWatcher);
var
  Policy: TAsyncPolicy;
begin
  Policy := AsyncGetEventLoopPolicy;
  if Policy.Watcher <> nil then
    TAsyncChildWatcher(Policy.Watcher).Close;
  if Policy.Watcher = MadeWatcher then
    FreeAndNil(MadeWatcher);
  Policy.Watcher := Watcher;
  WarnDeprecated('set_child_watcher');
end;

{ ---- PidfdChildWatcher ---- }

type
  TPidfdWait = class(TAsyncCallable)
  private
    FPid, FFd: Integer;
    FCallback: TAsyncChildCallback;
    FKeep: IInterface;
  public
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

procedure TPidfdWait.Invoke(const Fut: IAsyncFuture);
var
  Code: Integer;
  Keep: IAsyncCallable;
begin
  { the loop lets go of this object in the next call }
  Keep := Self;
  AsyncNetLoop.ClearEvents(FFd, EVENT_READ);
  if WaitForPid(FPid, 0, Code) < 0 then
  begin
    { somebody else has collected the child }
    Code := 255;
    LogWarning('child process pid ' + IntToStr(FPid) + ' exit status ' +
      'already read:  will report returncode 255');
  end;
  fpClose(FFd);
  FCallback(FPid, Code);
  Keep := nil;
end;

function TPidfdWait.Describe: string;
begin
  Result := 'PidfdChildWatcher._do_wait()';
end;

procedure TAsyncPidfdChildWatcher.AddChildHandler(Pid: Integer;
  Callback: TAsyncChildCallback; const Keep: IInterface);
var
  Loop: TAsyncNetLoop;
  Job: TPidfdWait;
  Fn: IAsyncCallable;
begin
  Loop := AsyncNetLoop;
  Job := TPidfdWait.Create;
  Fn := Job;
  Job.FPid := Pid;
  Job.FCallback := Callback;
  Job.FKeep := Keep;
  Job.FFd := PidfdOpen(Pid);
  if Job.FFd < 0 then
    raise PyLastOSError;
  Loop.SetEvents(Job.FFd, EVENT_READ, Fn);
end;

function TAsyncPidfdChildWatcher.RemoveChildHandler(Pid: Integer): Boolean;
begin
  { as in Python: nobody ever calls it }
  Result := True;
end;

procedure TAsyncPidfdChildWatcher.AttachLoop(Loop: TAsyncLoop);
begin
end;

procedure TAsyncPidfdChildWatcher.Close;
begin
end;

function TAsyncPidfdChildWatcher.IsActive: Boolean;
begin
  Result := True;
end;

{ ---- ThreadedChildWatcher ---- }

type
  { how many threads still wait; it outlives the watcher }
  IThreadCount = interface
    procedure Add(N: Integer);
    function Count: Integer;
  end;

  TThreadCount = class(TInterfacedObject, IThreadCount)
  private
    FCount: LongInt;
  public
    procedure Add(N: Integer);
    function Count: Integer;
  end;

  TChildThread = class(TThread)
  private
    FPid: Integer;
    FCallback: TAsyncChildCallback;
    FKeep: IInterface;
    FRef: IAsyncLoopRef;
    FThreads: IThreadCount;
    FDebug: Boolean;
    FLoopText: string;
  protected
    procedure Execute; override;
  end;

  { the callback in the thread of the loop }
  TChildCall = class(TAsyncCallable)
  private
    FPid, FCode: Integer;
    FCallback: TAsyncChildCallback;
    FKeep: IInterface;
  public
    procedure Invoke(const Fut: IAsyncFuture); override;
    function Describe: string; override;
  end;

procedure TThreadCount.Add(N: Integer);
begin
  InterlockedExchangeAdd(FCount, N);
end;

function TThreadCount.Count: Integer;
begin
  Result := FCount;
end;

procedure TChildCall.Invoke(const Fut: IAsyncFuture);
begin
  FCallback(FPid, FCode);
end;

function TChildCall.Describe: string;
begin
  Result := '_child_watcher_callback(' + IntToStr(FPid) + ', ' +
    IntToStr(FCode) + ')';
end;

{ call_soon_threadsafe(callback, pid, returncode); False if the loop is
  closed }
function PostChild(const Ref: IAsyncLoopRef; Pid, Code: Integer;
  Callback: TAsyncChildCallback; const Keep: IInterface): Boolean;
var
  Call: TChildCall;
  Fn: IAsyncCallable;
begin
  Call := TChildCall.Create;
  Fn := Call;
  Call.FPid := Pid;
  Call.FCode := Code;
  Call.FCallback := Callback;
  Call.FKeep := Keep;
  Result := Ref.Post(Fn, nil);
end;

procedure TChildThread.Execute;
var
  Code: Integer;
begin
  if WaitForPid(FPid, 0, Code) < 0 then
  begin
    Code := 255;
    LogWarning('Unknown child process pid ' + IntToStr(FPid) +
      ', will report returncode 255');
  end
  else if FDebug then
    LogDebug('process ' + IntToStr(FPid) + ' exited with returncode ' +
      IntToStr(Code));
  if not PostChild(FRef, FPid, Code, FCallback, FKeep) then
    LogWarning('Loop ' + FLoopText + ' that handles pid ' +
      IntToStr(FPid) + ' is closed');
  FThreads.Add(-1);
end;

constructor TAsyncThreadedChildWatcher.Create;
begin
  inherited Create;
  FThreads := IThreadCount(TThreadCount.Create);
end;

destructor TAsyncThreadedChildWatcher.Destroy;
begin
  if (FThreads <> nil) and (IThreadCount(FThreads).Count > 0) then
    Warn('<class ''asyncio.unix_events.ThreadedChildWatcher''> has ' +
      'registered but not finished child processes', EResourceWarning);
  inherited Destroy;
end;

procedure TAsyncThreadedChildWatcher.AddChildHandler(Pid: Integer;
  Callback: TAsyncChildCallback; const Keep: IInterface);
var
  Loop: TAsyncLoop;
  T: TChildThread;
begin
  Loop := AsyncGetRunningLoop;
  T := TChildThread.Create(True);
  T.FreeOnTerminate := True;
  T.FPid := Pid;
  T.FCallback := Callback;
  T.FKeep := Keep;
  T.FRef := Loop.Ref;
  T.FDebug := Loop.Debug;
  T.FLoopText := StringReplace(Loop.Repr, 'running=True closed=False',
    'running=False closed=True', []);
  T.FThreads := IThreadCount(FThreads);
  T.FThreads.Add(1);
  Inc(FCounter);
  T.Start;
end;

function TAsyncThreadedChildWatcher.RemoveChildHandler(Pid: Integer):
  Boolean;
begin
  Result := True;
end;

procedure TAsyncThreadedChildWatcher.AttachLoop(Loop: TAsyncLoop);
begin
end;

procedure TAsyncThreadedChildWatcher.Close;
begin
end;

function TAsyncThreadedChildWatcher.IsActive: Boolean;
begin
  Result := True;
end;

{ ---- what those with SIGCHLD share ---- }

function TAsyncSignalChildWatcher.Find(Pid: Integer): Integer;
var
  I: Integer;
begin
  for I := 0 to High(FEntries) do
    if FEntries[I].Pid = Pid then
      Exit(I);
  Result := -1;
end;

procedure TAsyncSignalChildWatcher.Put(Pid: Integer;
  Callback: TAsyncChildCallback; const Keep: IInterface;
  const Ref: IAsyncLoopRef);
var
  I: Integer;
begin
  EnterCriticalSection(WatcherLock);
  try
    I := Find(Pid);
    if I < 0 then
    begin
      I := Length(FEntries);
      SetLength(FEntries, I + 1);
    end;
    FEntries[I].Pid := Pid;
    FEntries[I].Callback := Callback;
    FEntries[I].Keep := Keep;
    FEntries[I].Ref := Ref;
  finally
    LeaveCriticalSection(WatcherLock);
  end;
end;

function TAsyncSignalChildWatcher.Take(Pid: Integer;
  out Entry: TAsyncChildEntry): Boolean;
var
  I: Integer;
begin
  Entry := Default(TAsyncChildEntry);
  EnterCriticalSection(WatcherLock);
  try
    I := Find(Pid);
    Result := I >= 0;
    if Result then
    begin
      Entry := FEntries[I];
      Delete(FEntries, I, 1);
    end;
  finally
    LeaveCriticalSection(WatcherLock);
  end;
end;

function TAsyncSignalChildWatcher.RemoveChildHandler(Pid: Integer): Boolean;
var
  Entry: TAsyncChildEntry;
begin
  Result := Take(Pid, Entry);
end;

{ ---- BaseChildWatcher ---- }

destructor TAsyncBaseChildWatcher.Destroy;
begin
  Close;
  inherited Destroy;
end;

procedure TAsyncBaseChildWatcher.ChildSignal;
var
  Context: TAsyncErrorContext;
begin
  try
    WaitAll;
  except
    on E: Exception do
    begin
      if AsyncIsBaseError(E) then
        raise;
      Context := AsyncErrorContext('Unknown exception in SIGCHLD handler',
        E);
      if FLoop <> nil then
        FLoop.CallExceptionHandler(Context);
    end;
  end;
end;

procedure TAsyncBaseChildWatcher.AttachLoop(Loop: TAsyncLoop);
begin
  if (FLoop <> nil) and (Loop = nil) and (FEntries <> nil) then
    Warn('A loop is being detached from a child watcher with pending ' +
      'handlers', ERuntimeWarning);
  if FLoop <> nil then
    FLoop.RemoveSignalHandler(SIGCHLD);
  FLoop := Loop;
  if Loop = nil then
    Exit;
  Loop.AddSignalHandler(SIGCHLD, AsyncFn(@ChildSignal,
    'BaseChildWatcher._sig_chld'));
  { a child may have ended during the change }
  WaitAll;
end;

procedure TAsyncBaseChildWatcher.Close;
begin
  FEntries := nil;
  AttachLoop(nil);
end;

function TAsyncBaseChildWatcher.IsActive: Boolean;
begin
  Result := (FLoop <> nil) and FLoop.IsRunning;
end;

{ ---- SafeChildWatcher ---- }

constructor TAsyncSafeChildWatcher.Create;
begin
  inherited Create;
  WarnDeprecated('SafeChildWatcher');
end;

procedure TAsyncSafeChildWatcher.AddChildHandler(Pid: Integer;
  Callback: TAsyncChildCallback; const Keep: IInterface);
begin
  Put(Pid, Callback, Keep, nil);
  { it may have ended already }
  WaitFor(Pid);
end;

procedure TAsyncSafeChildWatcher.WaitAll;
var
  Pids: array of Integer;
  I: Integer;
begin
  { a copy, as the callbacks change the list }
  Pids := nil;
  SetLength(Pids, Length(FEntries));
  for I := 0 to High(Pids) do
    Pids[I] := FEntries[I].Pid;
  for I := 0 to High(Pids) do
    WaitFor(Pids[I]);
end;

procedure TAsyncSafeChildWatcher.WaitFor(Expected: Integer);
var
  R, Code: Integer;
  Entry: TAsyncChildEntry;
begin
  R := WaitForPid(Expected, WNOHANG, Code);
  if R = 0 then
    Exit;
  if R < 0 then
  begin
    Code := 255;
    LogWarning('Unknown child process pid ' + IntToStr(Expected) +
      ', will report returncode 255');
  end
  else if (FLoop <> nil) and FLoop.Debug then
    LogDebug('process ' + IntToStr(Expected) + ' exited with returncode ' +
      IntToStr(Code));
  if Take(Expected, Entry) then
    Entry.Callback(Expected, Code)
  else if (FLoop <> nil) and FLoop.Debug then
    LogWarning('Child watcher got an unexpected pid: ' +
      IntToStr(Expected));
end;

{ ---- FastChildWatcher ---- }

constructor TAsyncFastChildWatcher.Create;
begin
  inherited Create;
  WarnDeprecated('FastChildWatcher');
end;

procedure TAsyncFastChildWatcher.Close;
begin
  FZombies := nil;
  inherited Close;
end;

procedure TAsyncFastChildWatcher.Enter;
begin
  InterlockedIncrement(FForks);
end;

procedure TAsyncFastChildWatcher.Leave;
var
  Text: string;
  I: Integer;
begin
  EnterCriticalSection(WatcherLock);
  try
    Dec(FForks);
    if (FForks > 0) or (FZombies = nil) then
      Exit;
    Text := '';
    for I := 0 to High(FZombies) do
    begin
      if I > 0 then
        Text := Text + ', ';
      Text := Text + IntToStr(FZombies[I][0]) + ': ' +
        IntToStr(FZombies[I][1]);
    end;
    FZombies := nil;
  finally
    LeaveCriticalSection(WatcherLock);
  end;
  LogWarning('Caught subprocesses termination from unknown pids: {' + Text +
    '}');
end;

procedure TAsyncFastChildWatcher.AddChildHandler(Pid: Integer;
  Callback: TAsyncChildCallback; const Keep: IInterface);
var
  I, Code: Integer;
  Found: Boolean;
begin
  if FForks = 0 then
    raise EPyAssertionError.Create('Must use the context manager');
  Found := False;
  Code := 0;
  EnterCriticalSection(WatcherLock);
  try
    for I := 0 to High(FZombies) do
      if FZombies[I][0] = Pid then
      begin
        Found := True;
        Code := FZombies[I][1];
        Delete(FZombies, I, 1);
        Break;
      end;
    if not Found then
      Put(Pid, Callback, Keep, nil);
  finally
    LeaveCriticalSection(WatcherLock);
  end;
  { it ended before anybody asked }
  if Found then
    Callback(Pid, Code);
end;

procedure TAsyncFastChildWatcher.WaitAll;
var
  Pid, Code, N: Integer;
  Entry: TAsyncChildEntry;
  Debug, Known: Boolean;
begin
  { several signals may come as one, so go on while there is a child }
  repeat
    Pid := WaitForPid(-1, WNOHANG, Code);
    if Pid <= 0 then
      Exit;
    Debug := (FLoop <> nil) and FLoop.Debug;
    EnterCriticalSection(WatcherLock);
    try
      Known := Take(Pid, Entry);
      if not Known and (FForks > 0) then
      begin
        { it may be registered in a moment }
        N := Length(FZombies);
        SetLength(FZombies, N + 1);
        FZombies[N][0] := Pid;
        FZombies[N][1] := Code;
        if Debug then
          LogDebug('unknown process ' + IntToStr(Pid) + ' exited with ' +
            'returncode ' + IntToStr(Code));
        Continue;
      end;
    finally
      LeaveCriticalSection(WatcherLock);
    end;
    if Known then
    begin
      if Debug then
        LogDebug('process ' + IntToStr(Pid) + ' exited with returncode ' +
          IntToStr(Code));
      Entry.Callback(Pid, Code);
    end
    else
      LogWarning('Caught subprocess termination from unknown pid: ' +
        IntToStr(Pid) + ' -> ' + IntToStr(Code));
  until False;
end;

{ ---- MultiLoopChildWatcher ---- }

constructor TAsyncMultiLoopChildWatcher.Create;
begin
  inherited Create;
  WarnDeprecated('MultiLoopChildWatcher');
end;

destructor TAsyncMultiLoopChildWatcher.Destroy;
begin
  Close;
  inherited Destroy;
end;

function TAsyncMultiLoopChildWatcher.IsActive: Boolean;
begin
  Result := FAttached;
end;

procedure TAsyncMultiLoopChildWatcher.AttachLoop(Loop: TAsyncLoop);
begin
  { the loop does not matter: the first call, in the main thread, sets the
    handler }
  if FAttached then
    Exit;
  FSaved := SignalSetHandler(SIGCHLD, @ChildSignal);
  FAttached := True;
  AsyncUsesSignals := True;
  if FSaved.Kind = shNone then
  begin
    LogWarning('Previous SIGCHLD handler was set by non-Python code, ' +
      'restore to default handler on watcher close.');
    FSaved := SignalDisposeDefault;
  end;
end;

procedure TAsyncMultiLoopChildWatcher.Close;
var
  Now_: TSignalDisposition;
  Mine: Signal.TSignalHandler;
begin
  FEntries := nil;
  if not FAttached then
    Exit;
  Now_ := SignalGetSignal(SIGCHLD);
  Mine := @ChildSignal;
  if (Now_.Kind <> shHandler) or
    (TMethod(Now_.Handler).Code <> TMethod(Mine).Code) or
    (TMethod(Now_.Handler).Data <> TMethod(Mine).Data) then
    LogWarning('SIGCHLD handler was changed by outside code')
  else
    SignalSignal(SIGCHLD, FSaved);
  FAttached := False;
  AsyncUsesSignals := False;
end;

procedure TAsyncMultiLoopChildWatcher.AddChildHandler(Pid: Integer;
  Callback: TAsyncChildCallback; const Keep: IInterface);
begin
  Put(Pid, Callback, Keep, AsyncGetRunningLoop.Ref);
  WaitFor(Pid);
end;

procedure TAsyncMultiLoopChildWatcher.WaitAll;
var
  Pids: array of Integer;
  I: Integer;
begin
  Pids := nil;
  EnterCriticalSection(WatcherLock);
  try
    SetLength(Pids, Length(FEntries));
    for I := 0 to High(Pids) do
      Pids[I] := FEntries[I].Pid;
  finally
    LeaveCriticalSection(WatcherLock);
  end;
  for I := 0 to High(Pids) do
    WaitFor(Pids[I]);
end;

procedure TAsyncMultiLoopChildWatcher.WaitFor(Expected: Integer);
var
  R, Code: Integer;
  Entry: TAsyncChildEntry;
  Loop: TAsyncLoop;
begin
  R := WaitForPid(Expected, WNOHANG, Code);
  if R = 0 then
    Exit;
  if R < 0 then
  begin
    Code := 255;
    LogWarning('Unknown child process pid ' + IntToStr(Expected) +
      ', will report returncode 255');
  end;
  if not Take(Expected, Entry) then
  begin
    LogWarning('Child watcher got an unexpected pid: ' +
      IntToStr(Expected));
    Exit;
  end;
  Loop := Entry.Ref.Loop;
  if (Loop <> nil) and not Loop.IsClosed then
  begin
    if (R > 0) and Loop.Debug then
      LogDebug('process ' + IntToStr(Expected) + ' exited with ' +
        'returncode ' + IntToStr(Code));
    PostChild(Entry.Ref, Expected, Code, Entry.Callback, Entry.Keep);
  end
  else if Loop <> nil then
    LogWarning('Loop ' + Loop.Repr + ' that handles pid ' +
      IntToStr(Expected) + ' is closed')
  else
    LogWarning('Loop None that handles pid ' + IntToStr(Expected) +
      ' is closed');
end;

procedure TAsyncMultiLoopChildWatcher.ChildSignal(Signum: Integer);
begin
  try
    WaitAll;
  except
    on E: Exception do
    begin
      if AsyncIsBaseError(E) then
        raise;
      LogWarning('Unknown exception in SIGCHLD handler');
    end;
  end;
end;
{$ENDIF}
