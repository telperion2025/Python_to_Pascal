{ process.py, context.py, spawn.py and the popen modules }

const
  SPAWN_OPTION = '--multiprocessing-fork';
  {$IFDEF LINUX}
  FORKSERVER_OPTION = '--multiprocessing-forkserver';
  {$ENDIF}

type
  { _children; a process whose object was freed is still joined at the end }
  TChild = record
    Proc: TMpProcess;
    Popen: TMpPopen;
    Name: string;
    Daemon: Boolean;
  end;

var
  CurrentProcess: TMpProcess = nil;
  ParentProcess: TMpParentProcess = nil;
  ProcessCounter: Integer = 1;
  Children: array of TChild;
  { a spawned process that has not got its work yet }
  Inheriting: Boolean = False;
  InForkedChild: Boolean = False;
  ForkContext, SpawnContext, ForkserverContext, DefaultContext: TMpContext;
  { the arguments of the first process }
  Argv: TStringArray;
  { the name of the start method of the default context, '' if not chosen }
  ActualMethod: string = '';
  Executable: string = '';
  SharerLock: TRTLCriticalSection;
  {$IFDEF LINUX}
  ForkServerLock: TRTLCriticalSection;
  ForkServerAddress: string = '';
  { the server lives until all copies of this one are closed }
  ForkServerAlive: LongInt = -1;
  { 0 if another process has started it }
  ForkServerPid: TPid = 0;
  { what the server calls once, before it forks }
  Preload: array of string;
  {$ENDIF}

procedure PoolWorker(const Args: TPickleValue); forward;
{$IFDEF LINUX}
procedure RunForkServer; forward;
{$ENDIF}
procedure DropStates(const Address: TPickleValue); forward;

{ ---- contexts ---- }

function PlatformMethod: string;
begin
  { the same choice as in Python }
  {$IF DEFINED(WINDOWS) OR DEFINED(DARWIN)}
  Result := 'spawn';
  {$ELSE}
  Result := 'fork';
  {$ENDIF}
end;

function MpGetContext(const Method: string): TMpContext;
begin
  if Method = '' then
    { the default follows MpSetStartMethod }
    Exit(DefaultContext);
  if Method = 'spawn' then
    Exit(SpawnContext);
  {$IFDEF UNIX}
  if Method = 'fork' then
    Exit(ForkContext);
  {$ENDIF}
  {$IFDEF LINUX}
  if Method = 'forkserver' then
    Exit(ForkserverContext);
  {$ENDIF}
  raise EPyValueError.Create('cannot find context for ' +
    PythonReprStr(Method));
end;

function MpGetStartMethod(AllowNone: Boolean): string;
begin
  { from now on it is fixed, as in Python }
  if (ActualMethod = '') and not AllowNone then
    ActualMethod := PlatformMethod;
  Result := ActualMethod;
end;

procedure MpSetStartMethod(const Method: string; Force: Boolean);
begin
  if (ActualMethod <> '') and not Force then
    raise EPyRuntimeError.Create('context has already been set');
  if Method <> '' then
    { only to see that there is such a method }
    MpGetContext(Method);
  ActualMethod := Method;
end;

function MpGetAllStartMethods: TStringArray;
begin
  {$IFDEF WINDOWS}
  Result := ['spawn'];
  {$ELSE}
  { the default comes first }
  if PlatformMethod = 'fork' then
    Result := ['fork', 'spawn'{$IFDEF LINUX}, 'forkserver'{$ENDIF}]
  else
    Result := ['spawn', 'fork'];
  {$ENDIF}
end;

procedure MpSetExecutable(const Path: string);
begin
  Executable := Path;
end;

function MpGetExecutable: string;
begin
  Result := Executable;
  if Result = '' then
    { this program itself }
    Result := ParamStr(0);
end;

function TMpContext.GetStartMethod: string;
begin
  Result := FName;
  { the default context follows the global choice }
  if Result = '' then
    Result := MpGetStartMethod;
end;

function IsForkContext(ACtx: TMpContext): Boolean;
begin
  if ACtx = nil then
    ACtx := DefaultContext;
  Result := ACtx.StartMethod = 'fork';
end;

function TMpContext.NewProcess(ATarget: TMpProc; const AArgs: array of const;
  const AName: string; ADaemon: TMpDaemon): TMpProcess;
begin
  Result := TMpProcess.Create(ATarget, AArgs, AName, ADaemon, Self);
end;

function TMpContext.NewLock: TMpLock;
begin
  Result := TMpLock.Create(Self);
end;

function TMpContext.NewRLock: TMpRLock;
begin
  Result := TMpRLock.Create(Self);
end;

function TMpContext.NewCondition(ALock: TMpSemLock): TMpCondition;
begin
  Result := TMpCondition.Create(ALock, Self);
end;

function TMpContext.NewSemaphore(Value: Integer): TMpSemaphore;
begin
  Result := TMpSemaphore.Create(Value, Self);
end;

function TMpContext.NewBoundedSemaphore(Value: Integer):
  TMpBoundedSemaphore;
begin
  Result := TMpBoundedSemaphore.Create(Value, Self);
end;

function TMpContext.NewEvent: TMpEvent;
begin
  Result := TMpEvent.Create(Self);
end;

function TMpContext.NewBarrier(Parties: Integer; Action: TMpProc;
  Timeout: Double): TMpBarrier;
begin
  Result := TMpBarrier.Create(Parties, Action, Timeout, Self);
end;

function TMpContext.NewQueue(MaxSize: Integer): TMpQueue;
begin
  Result := TMpQueue.Create(MaxSize, Self);
end;

function TMpContext.NewJoinableQueue(MaxSize: Integer): TMpJoinableQueue;
begin
  Result := TMpJoinableQueue.Create(MaxSize, Self);
end;

function TMpContext.NewSimpleQueue: TMpSimpleQueue;
begin
  Result := TMpSimpleQueue.Create(Self);
end;

function TMpContext.NewPool(Processes: Integer; Initializer: TMpProc):
  TMpPool;
begin
  Result := TMpPool.Create(Processes, Initializer, [], 0, Self);
end;

function TMpContext.NewValue(TypeCode: Char; const Initial: TPickleValue):
  TMpValue;
begin
  Result := TMpValue.Create(TypeCode, Initial, nil, Self);
end;

function TMpContext.NewArray(TypeCode: Char; const Initial: TPickleValue):
  TMpArray;
begin
  Result := TMpArray.Create(TypeCode, Initial, nil, Self);
end;

function TMpContext.NewManager: TMpManager;
begin
  Result := TMpManager.Create(PickleNone, '', Self);
  Result.Start;
end;

{ ---- the list of children ---- }

function FindChild(P: TMpProcess): Integer;
begin
  { found, so Result is its place }
  for Result := 0 to High(Children) do
    if Children[Result].Proc = P then
      Exit;
  Result := -1;
end;

procedure AddChild(P: TMpProcess);
var
  C: TChild;
begin
  { a copy of what is needed when the object is gone }
  C.Proc := P;
  C.Popen := P.FPopen;
  C.Name := P.Name;
  C.Daemon := P.Daemon;
  EnterCriticalSection(BaseLock);
  SetLength(Children, Length(Children) + 1);
  Children[High(Children)] := C;
  LeaveCriticalSection(BaseLock);
end;

procedure TMpProcess.Discard;
var
  I: Integer;
begin
  EnterCriticalSection(BaseLock);
  I := FindChild(Self);
  if I >= 0 then
    Delete(Children, I, 1);
  LeaveCriticalSection(BaseLock);
end;

{ _cleanup: takes the finished ones out }
procedure CleanupChildren;
var
  I: Integer;
begin
  EnterCriticalSection(BaseLock);
  try
    for I := High(Children) downto 0 do
      { it has ended }
      if Children[I].Popen.Poll then
      begin
        { nobody else owns it }
        if Children[I].Proc = nil then
          Children[I].Popen.Free;
        Delete(Children, I, 1);
      end;
  finally
    LeaveCriticalSection(BaseLock);
  end;
end;

function MpActiveChildren: TMpProcessArray;
var
  I: Integer;
begin
  CleanupChildren;
  Result := nil;
  EnterCriticalSection(BaseLock);
  for I := 0 to High(Children) do
    { not those whose object was freed }
    if Children[I].Proc <> nil then
    begin
      SetLength(Result, Length(Result) + 1);
      Result[High(Result)] := Children[I].Proc;
    end;
  LeaveCriticalSection(BaseLock);
end;

function MpArgv: TStringArray;
begin
  Result := Argv;
end;

function MpCurrentProcess: TMpProcess;
begin
  Result := CurrentProcess;
end;

function MpParentProcess: TMpParentProcess;
begin
  Result := ParentProcess;
end;

{$IFDEF UNIX}
function c_sysconf(Name: LongInt): PtrInt; cdecl;
  external 'c' name 'sysconf';
{$ENDIF}

function MpCpuCount: Integer;
{$IFDEF UNIX}
begin
  { the number of the processors that are in use now }
  Result := c_sysconf({$IFDEF LINUX}84{$ELSE}58{$ENDIF});
{$ELSE}
var
  Info_: TSystemInfo;
begin
  GetSystemInfo(@Info_);
  Result := Info_.dwNumberOfProcessors;
{$ENDIF}
  if Result < 1 then
    raise EPyNotImplementedError.Create('cannot determine number of cpus');
end;

procedure MpExit(Code: Integer);
var
  E: EMpSystemExit;
begin
  { as in Python an exit is an exception }
  E := EMpSystemExit.Create(IntToStr(Code));
  E.Code := PickleInt(Code);
  raise E;
end;

procedure MpExit(const Text: string);
var
  E: EMpSystemExit;
begin
  E := EMpSystemExit.Create(Text);
  E.Code := PickleStr(Text);
  raise E;
end;

{ ---- the end of a process ---- }

procedure FlushStreams;
begin
  { a closed stream is no reason to fail }
  {$PUSH}{$I-}
  Flush(Output);
  Flush(StdErr);
  Flush(ErrOutput);
  IOResult;
  {$POP}
end;

procedure SettleSharer; forward;

procedure ExitFunction;
var
  I: Integer;
  List: array of TChild;
begin
  { only once }
  if Exiting then
    Exit;
  Exiting := True;
  Info('process shutting down');
  Debug('running all "atexit" finalizers with priority >= 0');
  { first those that may still need other processes }
  RunFinalizers(0);
  CleanupChildren;
  List := Copy(Children);
  { daemons are stopped, for others we wait }
  for I := 0 to High(List) do
    if List[I].Daemon then
    begin
      Info('calling terminate() for daemon ' + List[I].Name);
      List[I].Popen.Terminate;
    end;
  CleanupChildren;
  List := Copy(Children);
  for I := 0 to High(List) do
  begin
    Info('calling join() for process ' + List[I].Name);
    List[I].Popen.Wait;
  end;
  CleanupChildren;
  SettleSharer;
  Debug('running the remaining "atexit" finalizers');
  RunFinalizers(Low(Integer));
end;

{ ---- process objects ---- }

procedure TMpProcess.Init(const AName: string; ADaemon: TMpDaemon;
  ACtx: TMpContext);
var
  I: Integer;
begin
  { the numbers of all parents, then its own }
  FIdentity := Copy(CurrentProcess.FIdentity);
  SetLength(FIdentity, Length(FIdentity) + 1);
  FIdentity[High(FIdentity)] := InterlockedIncrement(ProcessCounter) - 1;
  FAuthkey := CurrentProcess.FAuthkey;
  FDaemon := CurrentProcess.FDaemon;
  { only this process may start it and wait for it }
  FParentPid := CurrentPid;
  FParentName := CurrentProcess.FName;
  if ACtx <> nil then
    FStartMethod := ACtx.FName;
  FName := AName;
  { a name like Process-1:2 }
  if FName = '' then
  begin
    FName := PyType + '-';
    for I := 0 to High(FIdentity) do
    begin
      if I > 0 then
        FName := FName + ':';
      FName := FName + IntToStr(FIdentity[I]);
    end;
  end;
  { else as its parent }
  if ADaemon <> mdInherit then
    FDaemon := ADaemon = mdTrue;
end;

constructor TMpProcess.Create(const AName: string; ADaemon: TMpDaemon;
  ACtx: TMpContext);
begin
  CreateTuple(nil, PickleTuple, AName, ADaemon, ACtx);
end;

constructor TMpProcess.Create(ATarget: TMpProc; const AArgs: array of const;
  const AName: string; ADaemon: TMpDaemon; ACtx: TMpContext);
begin
  CreateTuple(ATarget, MpArgs(AArgs), AName, ADaemon, ACtx);
end;

constructor TMpProcess.CreateTuple(ATarget: TMpProc;
  const AArgs: TPickleValue; const AName: string; ADaemon: TMpDaemon;
  ACtx: TMpContext);
begin
  inherited Create;
  Init(AName, ADaemon, ACtx);
  FTarget := ProcCallable(ATarget);
  FArgs := AArgs;
  FKwargs := PickleDict;
end;

constructor TMpProcess.Create(ATarget: TMpKwProc; const AArgs,
  AKwargs: TPickleValue; const AName: string; ADaemon: TMpDaemon;
  ACtx: TMpContext);
begin
  inherited Create;
  Init(AName, ADaemon, ACtx);
  FTarget := NoCallable;
  FTarget.KwProc := ATarget;
  FArgs := AArgs;
  FKwargs := AKwargs;
end;

destructor TMpProcess.Destroy;
var
  I: Integer;
begin
  if FPopen <> nil then
  begin
    EnterCriticalSection(BaseLock);
    { is it still in the list, and does it run }
    I := FindChild(Self);
    if (I >= 0) and not FPopen.Poll then
    begin
      { the list takes the running process over }
      Children[I].Proc := nil;
      Children[I].Daemon := FDaemon;
      Children[I].Name := FName;
    end
    else
    begin
      Discard;
      FPopen.Free;
    end;
    LeaveCriticalSection(BaseLock);
  end;
  inherited Destroy;
end;

function TMpProcess.PyType: string;
begin
  if FIsMain then
    Result := '_MainProcess'
  { a class of the program has its own name }
  else if ClassType <> TMpProcess then
    Result := ClassName
  else if FStartMethod = 'fork' then
    Result := 'ForkProcess'
  else if FStartMethod = 'spawn' then
    Result := 'SpawnProcess'
  else if FStartMethod = 'forkserver' then
    Result := 'ForkServerProcess'
  else
    Result := 'Process';
end;

function TMpProcess.Method: string;
begin
  Result := FStartMethod;
  if Result = '' then
    Result := MpGetStartMethod;
end;

function TMpProcess.GetState: TPickleValue;
var
  Identity: TPickleValue;
  I: Integer;
begin
  { the pickle has the secret key, so it only goes to a new process }
  if SpawningPopen = nil then
    raise EPyTypeError.Create('Pickling an AuthenticationString object is ' +
      'disallowed for security reasons');
  { the new process could not know its methods }
  if ClassType <> TMpProcess then
    raise EMpPicklingError.Create('Can''t pickle a process of class ' +
      ClassName + ', which has its own Run');
  Identity := PickleTuple;
  for I := 0 to High(FIdentity) do
    PickleListAppend(Identity, PickleInt(FIdentity[I]));
  Result := PickleTuple;
  PickleListAppend(Result, Identity);
  PickleListAppend(Result, PickleStr(FName));
  PickleListAppend(Result, PickleBool(FDaemon));
  PickleListAppend(Result, MpBytes(FAuthkey));
  PickleListAppend(Result, PickleInt(FParentPid));
  PickleListAppend(Result, PickleStr(FParentName));
  PickleListAppend(Result, PickleStr(FStartMethod));
  PickleListAppend(Result, FunctionName(FTarget));
  PickleListAppend(Result, FArgs);
  PickleListAppend(Result, FKwargs);
end;

procedure TMpProcess.SetState(const State: TPickleValue);
var
  I: Integer;
begin
  { the same order as in GetState }
  SetLength(FIdentity, Length(State.Items[0].Items));
  for I := 0 to High(FIdentity) do
    FIdentity[I] := MpInt(State.Items[0].Items[I]);
  FName := State.Items[1].StringValue;
  FDaemon := State.Items[2].BoolValue;
  FAuthkey := MpText(State.Items[3]);
  FParentPid := MpInt(State.Items[4]);
  FParentName := State.Items[5].StringValue;
  FStartMethod := State.Items[6].StringValue;
  FTarget := FunctionOf(State.Items[7]);
  FArgs := State.Items[8];
  FKwargs := State.Items[9];
end;

procedure TMpProcess.CheckClosed;
begin
  if FClosed then
    raise EPyValueError.Create('process object is closed');
end;

procedure TMpProcess.Run;
begin
  { a class of the program can do something else here }
  if IsCallable(FTarget) then
    CallIt(FTarget, FArgs, FKwargs);
end;

procedure CheckNotInheriting;
begin
  if Inheriting then
    raise EPyRuntimeError.Create(LineEnding +
      '        An attempt has been made to start a new process before the' +
      LineEnding +
      '        current process has finished its bootstrapping phase.' +
      LineEnding + LineEnding +
      '        This probably means that you are not using fork to start ' +
      'your' + LineEnding +
      '        child processes and that the program does not begin with' +
      LineEnding +
      '        MpFreezeSupport.' + LineEnding);
end;

procedure TMpProcess.Start;
begin
  { all these are the rules of Python }
  CheckClosed;
  if FPopen <> nil then
    raise EPyAssertionError.Create('cannot start a process twice');
  if FParentPid <> CurrentPid then
    raise EPyAssertionError.Create('can only start a process object ' +
      'created by current process');
  if CurrentProcess.FDaemon then
    raise EPyAssertionError.Create('daemonic processes are not allowed to ' +
      'have children');
  { a good moment to look after those that have ended }
  CleanupChildren;
  if Method <> 'fork' then
    CheckNotInheriting;
  FPopen := TMpPopen.Create(Self, Method);
  { not needed any more }
  FArgs := PickleTuple;
  FKwargs := PickleDict;
  FStarted := True;
  AddChild(Self);
end;

procedure TMpProcess.Terminate;
begin
  CheckClosed;
  if FPopen = nil then
    raise EPyAttributeError.Create('''NoneType'' object has no attribute ' +
      '''terminate''');
  FPopen.Terminate;
end;

procedure TMpProcess.Kill;
begin
  CheckClosed;
  if FPopen = nil then
    raise EPyAttributeError.Create('''NoneType'' object has no attribute ' +
      '''kill''');
  FPopen.Kill;
end;

procedure TMpProcess.Join(Timeout: Double);
begin
  CheckClosed;
  if FParentPid <> CurrentPid then
    raise EPyAssertionError.Create('can only join a child process');
  if FPopen = nil then
    raise EPyAssertionError.Create('can only join a started process');
  { it has ended in this time }
  if FPopen.Wait(Timeout) then
    Discard;
end;

function TMpProcess.IsAlive: Boolean;
begin
  CheckClosed;
  { the one that runs right now }
  if Self = CurrentProcess then
    Exit(True);
  if FParentPid <> CurrentPid then
    raise EPyAssertionError.Create('can only test a child process');
  if FPopen = nil then
    Exit(False);
  Result := not FPopen.Poll;
  { it need not be waited for any more }
  if not Result then
    Discard;
end;

procedure TMpProcess.Close;
begin
  if FIsMain then
    Exit;
  if FPopen <> nil then
  begin
    if not FPopen.Poll then
      raise EPyValueError.Create('Cannot close a process while it is still ' +
        'running. You should first call join() or terminate().');
    Discard;
    { also closes the handles }
    FreeAndNil(FPopen);
  end;
  FClosed := True;
end;

procedure TMpProcess.SetDaemon(ADaemon: Boolean);
begin
  if FPopen <> nil then
    raise EPyAssertionError.Create('process has already started');
  FDaemon := ADaemon;
end;

function TMpProcess.GetExitCode(out Code: Integer): Boolean;
begin
  CheckClosed;
  Code := 0;
  { False as long as it runs }
  Result := (FPopen <> nil) and FPopen.Poll;
  if Result then
    Code := FPopen.ReturnCode;
end;

function TMpProcess.ExitCode: Integer;
begin
  { 0 also if it still runs }
  GetExitCode(Result);
end;

function TMpProcess.GetPid: Integer;
begin
  CheckClosed;
  if Self = CurrentProcess then
    Result := CurrentPid
  else if FPopen = nil then
    Result := 0
  else
    Result := FPopen.Pid;
end;

function TMpProcess.Sentinel: TMpHandle;
begin
  CheckClosed;
  if FPopen = nil then
    raise EPyValueError.Create('process not started');
  Result := FPopen.FSentinel;
end;

function ExitCodeName(Code: Integer): string;
begin
  Result := IntToStr(Code);
  { both names have this number, Python shows this one }
  if Code = -29 then
    Result := '-SIGPOLL'
  else if (Code < 0) and (SignalName(-Code) <> '') then
    Result := '-' + SignalName(-Code);
end;

function TMpProcess.Repr: string;
var
  Status, Code: string;
begin
  { only for one that has ended }
  Code := '';
  if Self = CurrentProcess then
    Status := 'started'
  else if FClosed then
    Status := 'closed'
  else if FIsMain or (FParentPid <> CurrentPid) then
    Status := 'unknown'
  else if FPopen = nil then
    Status := 'initial'
  else if FPopen.Poll then
  begin
    Status := 'stopped';
    Code := ' exitcode=' + ExitCodeName(FPopen.ReturnCode);
  end
  else
    Status := 'started';
  Result := '<' + PyType + ' name=' + PythonReprStr(FName);
  if FPopen <> nil then
    Result := Result + ' pid=' + IntToStr(FPopen.Pid);
  if FIsMain then
    Result := Result + ' parent=None '
  else
    Result := Result + ' parent=' + IntToStr(FParentPid) + ' ';
  Result := Result + Status + Code;
  if FDaemon then
    Result := Result + ' daemon';
  Result := Result + '>';
end;

procedure CloseStdin;
{$IFDEF UNIX}
var
  Fd: LongInt;
begin
  { a child must not read what is meant for its parent }
  fpClose(0);
  Fd := fpOpen('/dev/null', O_RDONLY);
  { it takes the lowest number, which is 0 }
  if Fd > 0 then
  begin
    fpDup2(Fd, 0);
    fpClose(Fd);
  end;
  { drop what the parent has read already }
  TextRec(Input).BufPos := 0;
  TextRec(Input).BufEnd := 0;
end;
{$ELSE}
begin
  {$PUSH}{$I-}
  Assign(Input, 'NUL');
  Reset(Input);
  IOResult;
  {$POP}
end;
{$ENDIF}

{ what was copied from the parent must not run in its child }
procedure ForgetParent;
begin
  InForkedChild := False;
  Exiting := False;
  Finalizers := nil;
  { the connections of the parent }
  DropStates(PickleNone);
end;

function TMpProcess.Bootstrap(ParentSentinel: TMpHandle): Integer;
var
  Watched: TMpObject;
begin
  { in case nothing else is set }
  Result := 1;
  try
    try
      if FStartMethod <> '' then
        ActualMethod := FStartMethod;
      { its own children are counted from 1 }
      ProcessCounter := 1;
      { these belong to the parent }
      Children := nil;
      CloseStdin;
      CurrentProcess := Self;
      ParentProcess := TMpParentProcess.Create;
      ParentProcess.FName := FParentName;
      ParentProcess.FPid := FParentPid;
      ParentProcess.FSentinel := ParentSentinel;
      if InForkedChild then
        ForgetParent;
      { tell all objects that they live in a new process now }
      Watched := FirstWatched;
      while Watched <> nil do
      begin
        Watched.AfterFork;
        Watched := Watched.FNext;
      end;
      Info('child process calling self.run()');
      try
        Run;
        { only without an exception }
        Result := 0;
      finally
        { also after an exception }
        ExitFunction;
      end;
    except
      on E: EMpSystemExit do
        { the program has ended itself }
        if E.Code.Kind = pkInt then
          Result := MpInt(E.Code)
        else
        begin
          { as in Python, a text is written and the code is 1 }
          WriteLn(StdErr, E.Message);
          Result := 1;
        end;
      on E: Exception do
      begin
        Result := 1;
        WriteLn(StdErr, 'Process ', FName, ':');
        PrintExc(E);
      end;
    end;
  finally
    { waits for threads that are no daemons }
    ThreadingShutdown;
    Info('process exiting with exitcode ' + IntToStr(Result));
    FlushStreams;
  end;
end;

{ ---- the parent ---- }

function TMpParentProcess.IsAlive: Boolean;
var
  Box: TMpHandleBox;
begin
  Box := TMpHandleBox.Create(FSentinel);
  try
    { the pipe of the parent is readable only after its end }
    Result := MpWait([Box], 0) = nil;
  finally
    Box.Free;
  end;
end;

procedure TMpParentProcess.Join(Timeout: Double);
var
  Box: TMpHandleBox;
begin
  Box := TMpHandleBox.Create(FSentinel);
  try
    MpWait([Box], Timeout);
  finally
    Box.Free;
  end;
end;

function TMpParentProcess.Repr: string;
begin
  Result := '<_ParentProcess name=' + PythonReprStr(FName) +
    ' parent=None unknown>';
end;

{ ---- what a spawned process gets ---- }

{ get_preparation_data, and the process }
function SpawnData(P: TMpProcess): TPickleValue;
var
  Level, I: Integer;
  Arguments, Key: TPickleValue;
begin
  Key := MpBytes(P.FAuthkey);
  { -1 stands for no logger }
  Level := -1;
  if Logger <> nil then
    Level := Logger.GetEffectiveLevel;
  Arguments := PickleList;
  for I := 0 to High(Argv) do
    PickleListAppend(Arguments, PickleStr(Argv[I]));
  Result := MpArgs([LoggingToStderr, Level, MpGetStartMethod,
    GetCurrentDir, TempDirectory, P, @Arguments, @Key]);
end;

function PrepareSpawned(const Data: TByteArray): TMpProcess;
var
  V: TPickleValue;
  I: Integer;
begin
  { the logger first, so that it sees the objects being made }
  V := PickleLoads(Data);
  if V.Items[0].BoolValue then
    MpLogToStderr;
  if MpInt(V.Items[1]) >= 0 then
  begin
    MpGetLogger;
    Logger.SetLevel(Integer(MpInt(V.Items[1])));
  end;
  ActualMethod := V.Items[2].StringValue;
  SetCurrentDir(V.Items[3].StringValue);
  TempDirectory := V.Items[4].StringValue;
  SetLength(Argv, Length(V.Items[6].Items));
  for I := 0 to High(Argv) do
    Argv[I] := V.Items[6].Items[I].StringValue;
  { connections and sockets in the arguments are fetched with the key }
  CurrentProcess.FAuthkey := MpText(V.Items[7]);
  { now again, with the objects }
  V := MpLoads(Data);
  Result := TMpProcess(MpObj(V.Items[5]));
end;

{ ---- popen ---- }

constructor TMpPopen.Create(P: TMpProcess; const Method: string);
begin
  inherited Create;
  { else a forked child would write it once more }
  FlushStreams;
  FSentinel := -1;
  FOther := -1;
  {$IFDEF UNIX}
  case Method of
    'fork': LaunchFork(P);
    {$IFDEF LINUX}
    'forkserver': LaunchForkserver(P);
    {$ENDIF}
  else
    LaunchSpawn(P);
  end;
  {$ELSE}
  if Method <> 'spawn' then
    raise EPyValueError.Create('cannot find context for ' +
      PythonReprStr(Method));
  Launch(P);
  {$ENDIF}
end;

function TMpPopen.Poll: Boolean;
begin
  {$IFDEF UNIX}
  {$IFDEF LINUX}
  if FForkserver then
    Exit(WaitForkserver(0));
  {$ENDIF}
  Result := FHasReturnCode or PollFlag(WNOHANG);
  {$ELSE}
  Result := Wait(0);
  {$ENDIF}
end;

{$IFDEF UNIX}
{$ENDIF}

{ Threads that still run must not see the units go away, which a program
  does at its end. In Python they stop with the interpreter. }
procedure EndSpawned(Code: Integer);
begin
  if ThreadingActiveCount > 1 then
    {$IFDEF UNIX}
    c_exit(Code);
    {$ELSE}
    TerminateProcess(GetCurrentProcess, DWORD(Code));
    {$ENDIF}
  Halt(Code);
end;

{$IFDEF UNIX}
destructor TMpPopen.Destroy;
begin
  if FSentinel >= 0 then
    fpClose(FSentinel);
  if FOther >= 0 then
    fpClose(FOther);
  inherited Destroy;
end;

function TMpPopen.PollFlag(Flag: Integer): Boolean;
var
  Status: LongInt;
  Got: TPid;
begin
  Status := 0;
  repeat
    { with WNOHANG it does not wait }
    Got := fpWaitPid(FPid, Status, Flag);
  until (Got >= 0) or (fpGetErrno <> ESysEINTR);
  if Got = FPid then
  begin
    { normal end, or by a signal, which counts below 0 }
    if wifexited(Status) then
      FReturnCode := wexitstatus(Status)
    else
      FReturnCode := -wtermsig(Status);
    FHasReturnCode := True;
  end;
  { another thread may have been faster }
  Result := FHasReturnCode;
end;

function TMpPopen.Wait(Timeout: Double): Boolean;
var
  Box: TMpHandleBox;
begin
  { a process can only be asked once }
  if FHasReturnCode then
    Exit(True);
  {$IFDEF LINUX}
  if FForkserver then
    Exit(WaitForkserver(Timeout));
  {$ENDIF}
  if not IsNone(Timeout) then
  begin
    Box := TMpHandleBox.Create(FSentinel);
    try
      { the pipe becomes readable when the child ends }
      if MpWait([Box], Timeout) = nil then
        Exit(False);
    finally
      Box.Free;
    end;
    { the sentinel is closed a moment before the process is gone }
    if Timeout = 0 then
      Exit(PollFlag(WNOHANG));
  end;
  { now it can only take a moment }
  Result := PollFlag(0);
end;

procedure TMpPopen.SendSignal(Sig: Integer);
var
  Err: Integer;
begin
  { it has ended already }
  if FHasReturnCode or (fpKill(FPid, Sig) = 0) then
    Exit;
  Err := fpGetErrno;
  { no such process, or it just ends }
  if (Err <> ESysESRCH) and not Wait(0.1) then
    raise PyOSError(Err);
end;

procedure TMpPopen.Terminate;
begin
  SendSignal(SIGTERM);
end;

procedure TMpPopen.Kill;
begin
  SendSignal(SIGKILL);
end;

function TMpPopen.DuplicateForChild(H: TMpHandle): TMpHandle;
begin
  { keep the number for the child }
  SetLength(FFds, Length(FFds) + 1);
  FFds[High(FFds)] := H;
  { the number stays the same there }
  Result := H;
  { but the system chooses a new one when it goes through a socket }
  if FForkserver then
    Result := High(FFds);
end;

{ fork, with all units told about it; Err is the error, if it fails }
function ForkHere(out Err: Integer): TPid;
var
  Threads: Boolean;
begin
  { the functions of os.register_at_fork }
  Os.OsBeforeFork;
  { only then another thread can be inside of the heap }
  Threads := IsMultiThread;
  { no other thread may be in our lists or in the log now }
  EnterCriticalSection(BaseLock);
  EnterCriticalSection(TrackerLock);
  LogBeforeFork;
  Result := c_fork;
  { from here on the child }
  if Result = 0 then
  begin
    { before anything takes memory }
    if Threads then
      UseCHeap;
    { the thread that could hold them does not exist here }
    InitCriticalSection(BaseLock);
    InitCriticalSection(TrackerLock);
    {$IFDEF LINUX}
    InitCriticalSection(ForkServerLock);
    { these are children of the parent }
    ForkServerPid := 0;
    {$ENDIF}
    TrackerPid := 0;
    LogAfterFork(True);
    InForkedChild := True;
    ThreadingAfterFork;
    Os.OsAfterForkInChild;
    Err := 0;
    Exit;
  end;
  { the parent goes on here }
  Err := fpGetCErrno;
  LogAfterFork(False);
  LeaveCriticalSection(TrackerLock);
  LeaveCriticalSection(BaseLock);
  Os.OsAfterForkInParent;
end;

procedure TMpPopen.LaunchFork(P: TMpProcess);
var
  ParentR, ChildW, ChildR, ParentW: LongInt;
  Code: Integer;
begin
  IgnoreSigPipe;
  { closes when the child has gone }
  OpenPipe(ParentR, ChildW);
  { closes when the parent has gone }
  OpenPipe(ChildR, ParentW);
  FPid := ForkHere(Code);
  if FPid = 0 then
  begin
    Code := 1;
    try
      fpClose(ParentR);
      fpClose(ParentW);
      Code := P.Bootstrap(ChildR);
    except
      Code := 1;
    end;
    { without the end of the units, which belong to the parent }
    c_exit(Code);
  end;
  { these belong to the child }
  fpClose(ChildW);
  fpClose(ChildR);
  FSentinel := ParentR;
  FOther := ParentW;
  { there was no child at all }
  if FPid < 0 then
    raise PyOSError(Code);
end;

procedure TMpPopen.LaunchSpawn(P: TMpProcess);
var
  Data: TByteArray;
  ParentR, ChildW, ChildR, ParentW, Tracker: LongInt;
  Pipe: TMpStreamConnection;
  Exe: string;
begin
  IgnoreSigPipe;
  { so that objects know for whom they are pickled }
  SpawningPopen := Self;
  try
    Data := MpDumps(SpawnData(P));
  finally
    SpawningPopen := nil;
  end;
  OpenPipe(ParentR, ChildW);
  OpenPipe(ChildR, ParentW);
  FSentinel := ParentR;
  FOther := ParentW;
  Exe := MpGetExecutable;
  try
    { the two ends that the child needs }
    DuplicateForChild(ChildR);
    DuplicateForChild(ChildW);
    { all processes of a program have the same tracker }
    Tracker := MpTrackerGetFd;
    if Tracker >= 0 then
      DuplicateForChild(Tracker);
    FPid := SpawnPassFds(Exe, [Exe, SPAWN_OPTION, 'tracker_fd=' +
      IntToStr(Tracker), 'pipe_handle=' + IntToStr(ChildR)], FFds);
  finally
    fpClose(ChildR);
    fpClose(ChildW);
  end;
  { the child waits for its work }
  Pipe := TMpStreamConnection.Create(ParentW, False);
  try
    Pipe.SendBytes(Data);
  finally
    { the pipe itself stays open until the end of the process }
    Pipe.FClosed := True;
    Pipe.Free;
  end;
end;

procedure RunSpawned(PipeHandle, ParentPid: Int64);
var
  Pipe: TMpStreamConnection;
  P: TMpProcess;
begin
  { the end that the parent writes to }
  Pipe := TMpStreamConnection.Create(PipeHandle, True, False);
  P := PrepareSpawned(Pipe.RecvBytes);
  { now it may start processes of its own }
  Inheriting := False;
  { the parent does not write more, so the pipe becomes readable when the
    parent has ended }
  Pipe.FClosed := True;
  Pipe.Free;
  SetCloseOnExec(PipeHandle);
  { only the low byte of the code gets through }
  EndSpawned(P.Bootstrap(PipeHandle) and $FF);
end;
{$ELSE}
const
  { tells an end by Terminate from others }
  TERMINATE_CODE = $10000;

destructor TMpPopen.Destroy;
begin
  { the process itself is not stopped by this }
  if FSentinel <> -1 then
    CloseHandle(THandle(FSentinel));
  if FOther <> -1 then
    CloseHandle(THandle(FOther));
  inherited Destroy;
end;

function TMpPopen.Wait(Timeout: Double): Boolean;
var
  Msecs, Code: DWORD;
begin
  if FHasReturnCode then
    Exit(True);
  if IsNone(Timeout) then
    Msecs := INFINITE
  else if Timeout <= 0 then
    Msecs := 0
  else
    { as long as the call allows, and rounded }
    Msecs := Trunc(Min(Timeout, 4e6) * 1000 + 0.5);
  if WaitForSingleObject(THandle(FSentinel), Msecs) = WAIT_OBJECT_0 then
  begin
    Code := 0;
    if not GetExitCodeProcess(THandle(FSentinel), Code) then
      RaiseLastError;
    { as if a signal had ended it, like in Python }
    if Code = TERMINATE_CODE then
      FReturnCode := -15
    else
      FReturnCode := Integer(Code);
    FHasReturnCode := True;
  end;
  Result := FHasReturnCode;
end;

procedure TMpPopen.Terminate;
var
  Err, Code: DWORD;
begin
  if FHasReturnCode or TerminateProcess(THandle(FSentinel), TERMINATE_CODE)
    then
    Exit;
  Err := GetLastError;
  Code := 0;
  { it was just about to end by itself }
  if (Err = ERROR_ACCESS_DENIED) and
    GetExitCodeProcess(THandle(FSentinel), Code) and
    (Code <> STILL_ACTIVE) then
    Exit;
  raise PyWindowsError(Err);
end;

procedure TMpPopen.Kill;
begin
  Terminate;
end;

function TMpPopen.DuplicateForChild(H: TMpHandle): TMpHandle;
var
  Copy_: THandle;
begin
  { a handle that is good in the other process }
  Copy_ := 0;
  if not DuplicateHandle(GetCurrentProcess, THandle(H), THandle(FSentinel),
    @Copy_, 0, False, DUPLICATE_SAME_ACCESS) then
    RaiseLastError;
  Result := TMpHandle(Copy_);
end;

procedure WritePipe(H: THandle; Buf: PByte; Size: SizeInt);
var
  N: DWORD;
begin
  while Size > 0 do
  begin
    N := 0;
    if not win_WriteFile(H, Buf, Size, @N, nil) then
      RaiseLastError;
    { the call can take less than was offered }
    Inc(Buf, N);
    Dec(Size, N);
  end;
end;

procedure TMpPopen.Launch(P: TMpProcess);
var
  R, W: THandle;
  Exe, Command: string;
  Startup: TStartupInfoA;
  Process: TProcessInformation;
  Data: TByteArray;
begin
  R := 0;
  W := 0;
  if not CreatePipe(R, W, nil, 0) then
    RaiseLastError;
  { the child gets a copy of this end }
  FOther := TMpHandle(R);
  try
    Exe := MpGetExecutable;
    { all in quotes, as paths can have spaces }
    Command := Format('"%s" "%s" "parent_pid=%d" "pipe_handle=%d"', [Exe,
      SPAWN_OPTION, CurrentPid, Int64(R)]);
    Startup := Default(TStartupInfoA);
    Startup.cb := SizeOf(Startup);
    Process := Default(TProcessInformation);
    if not CreateProcessA(PChar(Exe), PChar(Command), nil, nil, False, 0,
      nil, nil, Startup, Process) then
      RaiseLastError;
    { only the process is needed, not its first thread }
    CloseHandle(Process.hThread);
    FPid := Process.dwProcessId;
    FSentinel := TMpHandle(Process.hProcess);
    { so that objects know for whom they are pickled }
    SpawningPopen := Self;
    try
      Data := MpDumps(SpawnData(P));
    finally
      SpawningPopen := nil;
    end;
    { the child waits for it }
    WritePipe(W, @Data[0], Length(Data));
  finally
    CloseHandle(W);
  end;
end;

procedure RunSpawned(PipeHandle, ParentPid: Int64);
const
  PROCESS_DUP_HANDLE_ = $40;
var
  Parent, Pipe: THandle;
  Data: TByteArray;
  Got: DWORD;
  Used: SizeInt;
begin
  { to wait for its end, and to take a handle from it }
  Parent := OpenProcess(SYNCHRONIZE or PROCESS_DUP_HANDLE_, False,
    ParentPid);
  if Parent = 0 then
    RaiseLastError;
  Pipe := 0;
  { the number is only good in the parent, so get our own }
  if not DuplicateHandle(Parent, THandle(PipeHandle), GetCurrentProcess,
    @Pipe, 0, False, DUPLICATE_SAME_ACCESS) then
    RaiseLastError;
  { the parent closes its end after the data }
  Data := nil;
  Used := 0;
  repeat
    { room for the next part }
    SetLength(Data, Used + 65536);
    Got := 0;
    if not win_ReadFile(Pipe, @Data[Used], 65536, @Got, nil) then
      Break;
    Inc(Used, Got);
  until Got = 0;
  CloseHandle(Pipe);
  { the parent could not pickle the process and has raised that }
  if Used = 0 then
    Halt(1);
  SetLength(Data, Used);
  with PrepareSpawned(Data) do
  begin
    Inheriting := False;
    { the parent is what it watches }
    EndSpawned(Bootstrap(TMpHandle(Parent)));
  end;
end;
{$ENDIF}

procedure MpFreezeSupport;
var
  I: Integer;
  S: string;
  PipeHandle, ParentPid: Int64;
begin
  {$IFDEF LINUX}
  if ParamStr(1) = FORKSERVER_OPTION then
    { does not come back }
    RunForkServer;
  {$ENDIF}
  { a normal start of the program }
  if ParamStr(1) <> SPAWN_OPTION then
    Exit;
  PipeHandle := -1;
  ParentPid := 0;
  { the order does not matter }
  for I := 2 to ParamCount do
  begin
    S := ParamStr(I);
    if Copy(S, 1, 12) = 'pipe_handle=' then
      PipeHandle := StrToInt64(Copy(S, 13, MaxInt))
    else if Copy(S, 1, 11) = 'parent_pid=' then
      ParentPid := StrToInt64(Copy(S, 12, MaxInt))
    {$IFDEF UNIX}
    else if Copy(S, 1, 11) = 'tracker_fd=' then
    begin
      TrackerFd := StrToInt(Copy(S, 12, MaxInt));
      if TrackerFd >= 0 then
        SetCloseOnExec(TrackerFd);
    end
    {$ENDIF};
  end;
  { does not come back }
  RunSpawned(PipeHandle, ParentPid);
end;

{ ---- start and end of the unit ---- }

function CurrentProcessName: string;
begin
  Result := CurrentProcess.Name;
end;

procedure InitProcess;
var
  I: Integer;
begin
  InitCriticalSection(SharerLock);
  {$IFDEF UNIX}
  InitCriticalSection(TrackerLock);
  {$IFDEF LINUX}
  InitCriticalSection(ForkServerLock);
  {$ENDIF}
  {$ENDIF}
  { the process that runs this program }
  CurrentProcess := TMpProcess.CreateBare;
  CurrentProcess.FIsMain := True;
  CurrentProcess.FName := 'MainProcess';
  { a new secret for each start }
  CurrentProcess.FAuthkey := ToText(SysRand.RandBytes(32));
  ForkContext := TMpContext.Create;
  ForkContext.FName := 'fork';
  SpawnContext := TMpContext.Create;
  SpawnContext.FName := 'spawn';
  ForkserverContext := TMpContext.Create;
  ForkserverContext.FName := 'forkserver';
  DefaultContext := TMpContext.Create;
  { True in a process made by us, until it has its work }
  Inheriting := (ParamStr(1) = SPAWN_OPTION)
    {$IFDEF LINUX}or (ParamStr(1) = FORKSERVER_OPTION){$ENDIF};
  SetLength(Argv, ParamCount + 1);
  for I := 0 to ParamCount do
    Argv[I] := ParamStr(I);
  { so the log can show it }
  LogCurrentProcessName := @CurrentProcessName;
  { all classes that can come in a pickle }
  MpRegisterClass(TMpProcess);
  MpRegister('_pool_worker', @PoolWorker);
  MpRegisterClass(TMpSemaphore);
  MpRegisterClass(TMpBoundedSemaphore);
  MpRegisterClass(TMpLock);
  MpRegisterClass(TMpRLock);
  MpRegisterClass(TMpCondition);
  MpRegisterClass(TMpEvent);
  MpRegisterClass(TMpStreamConnection);
  {$IFDEF WINDOWS}
  MpRegisterClass(TMpPipeConnection);
  {$ENDIF}
  MpRegisterClass(TMpQueue);
  MpRegisterClass(TMpJoinableQueue);
  MpRegisterClass(TMpSimpleQueue);
  MpRegisterClass(TMpSocket);
end;

procedure DoneProcess;
begin
  { waits for threads that are no daemons }
  ThreadingShutdown;
  ExitFunction;
  LogCurrentProcessName := nil;
  { in a child it belongs to the parent }
  if CurrentProcess.FIsMain then
    FreeAndNil(CurrentProcess);
  ForkContext.Free;
  SpawnContext.Free;
  ForkserverContext.Free;
  DefaultContext.Free;
end;
