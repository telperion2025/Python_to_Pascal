{ The scenes of src/asyncreal_goldens.py: threads, signals, the clock and
  loops made by hand. }

type
  TSceneBody = procedure is nested;

  TSceneThread = class(TThread)
  private
    FBody: TSceneBody;
  protected
    procedure Execute; override;
  public
    constructor Create(Body: TSceneBody);
  end;

  TSceneLog = class(TLogHandler)
  public
    procedure Emit(var Rec: TLogRecord); override;
  end;

  TSceneErrors = class
    procedure OnError(Loop: TAsyncLoop; const Context: TAsyncErrorContext);
    procedure Broken(Loop: TAsyncLoop; const Context: TAsyncErrorContext);
    procedure Warned(const Rec: TWarningRecord);
  end;

var
  SceneText: TStringList;
  SceneErrors: TSceneErrors;

constructor TSceneThread.Create(Body: TSceneBody);
begin
  FBody := Body;
  inherited Create(False);
end;

procedure TSceneThread.Execute;
begin
  FBody();
end;

procedure SLog(const Text: string);
begin
  SceneText.Add(Text);
end;

procedure SLog(const Name: string; const A: array of Boolean);
var
  I: Integer;
  Text: string;
begin
  Text := Name;
  for I := 0 to High(A) do
  begin
    if Text <> '' then
      Text := Text + ' ';
    Text := Text + KitBool(A[I]);
  end;
  SLog(Text);
end;

procedure SFailed(const Name: string; E: Exception);
begin
  SLog(Name + ' !' + AsyncExcRepr(E));
end;

{ replaces what differs from run to run }
function SClean(const Text: string): string;
var
  P, J: Integer;

  procedure Mask(const Prefix: string);
  begin
    P := Pos(Prefix, Result);
    if P = 0 then
      Exit;
    P := P + Length(Prefix);
    J := P;
    while (J <= Length(Result)) and (Result[J] in ['0'..'9', '.']) do
      Inc(J);
    Result := Copy(Result, 1, P - 1) + 'T' + Copy(Result, J, MaxInt);
  end;

begin
  Result := Text;
  Mask('when=');
  Mask('took ');
end;

procedure TSceneLog.Emit(var Rec: TLogRecord);
begin
  SLog(Rec.LevelName + ' ' + SClean(LogRecordGetMessage(Rec)));
end;

procedure TSceneErrors.OnError(Loop: TAsyncLoop;
  const Context: TAsyncErrorContext);
begin
  if Context.Exc = nil then
    SLog('handler ' + Context.Message + ' | None')
  else
    SLog('handler ' + Context.Message + ' | ' + AsyncExcRepr(Context.Exc));
end;

procedure TSceneErrors.Broken(Loop: TAsyncLoop;
  const Context: TAsyncErrorContext);
begin
  raise EPyKeyError.Create('''broken''');
end;

procedure TSceneErrors.Warned(const Rec: TWarningRecord);
begin
  SLog(Rec.CategoryName + ' ' + Rec.Message);
end;

procedure SWait(const Name: string; const What: IAwaitable);
begin
  try
    SLog(Name + ' ' + AsyncValueRepr(Await(What)));
  except
    on E: Exception do
      SFailed(Name, E);
  end;
end;

procedure STry(const Name: string; Body: TSceneBody);
begin
  try
    Body();
    SLog(Name + ' None');
  except
    on E: Exception do
      SFailed(Name, E);
  end;
end;

{ ---- threads ---- }

procedure SceneToThread;
var
  V: TContextVar;
  Main_: TThreadID;

  function Work(const Args: TJsonValue): TJsonValue;
  begin
    SLog('work ' + IntToStr(Args.Items[0].IntValue +
      Args.Items[1].IntValue) + ' ' + V.Get.StringValue + ' ' +
      KitBool(GetCurrentThreadId = Main_));
    V.SetValue(JsonString('changed')).Free;
    Result := JsonInt(Args.Items[0].IntValue * Args.Items[1].IntValue);
  end;

  procedure Fail;
  begin
    raise EPyValueError.Create('failed');
  end;

  function CallWork(const Args: TJsonValue): TJsonValue;
  begin
    Result := AsyncToThread(AsyncFn(@Work, [3, 4]));
  end;

  procedure CallFail;
  begin
    AsyncToThread(AsyncFn(@Fail));
  end;

  procedure Run;
  begin
    V.SetValue(JsonString('mine')).Free;
    try
      SLog('call ' + AsyncValueRepr(CallWork(JsonNull)));
    except
      on E: Exception do
        SFailed('call', E);
    end;
    SLog('var ' + V.Get.StringValue);
    SWait('fail', Coro(@CallFail));
  end;

begin
  V := TContextVar.Create('var');
  Main_ := GetCurrentThreadId;
  AsyncRun(Coro(@Run));
  V.Free;
end;

procedure SceneExecutor;
var
  Go: TThrEvent;

  function Block(const Args: TJsonValue): TJsonValue;
  begin
    Go.Wait;
    Result := JsonString('released');
  end;

  function Quick(const Args: TJsonValue): TJsonValue;
  begin
    Result := JsonString('quick');
  end;

  procedure Run;
  var
    Loop: TAsyncLoop;
    Pool: TThreadPoolExecutor;
    A, B, C: IAsyncFuture;
    X, Y, Z: Boolean;
  begin
    Loop := AsyncGetRunningLoop;
    Pool := TThreadPoolExecutor.Create(1);
    A := Loop.RunInExecutor(Pool, AsyncFn(@Block, []));
    B := Loop.RunInExecutor(Pool, AsyncFn(@Quick, []));
    C := Loop.RunInExecutor(Pool, AsyncFn(@Quick, []));
    AsyncSleep(0.05);
    X := B.Cancel;
    Y := B.Cancelled;
    Z := B.Cancel;
    SLog('cancel', [X, Y, Z]);
    SWait('b', B);
    SLog('done', [A.Done, C.Done]);
    Go.SetEvent;
    SWait('a', A);
    SWait('c', C);
    SLog('cancel', [C.Cancel]);
    Pool.Shutdown;
    try
      Loop.RunInExecutor(Pool, AsyncFn(@Quick, []));
    except
      on E: Exception do
        SLog('after ' + AsyncExcRepr(E));
    end;
    SWait('default', Loop.RunInExecutor(nil, AsyncFn(@Quick, [])));
    Loop.ShutdownDefaultExecutor;
    try
      Loop.RunInExecutor(nil, AsyncFn(@Quick, []));
    except
      on E: Exception do
        SLog('after ' + AsyncExcRepr(E));
    end;
    SWait('own', AsyncGather([A, C]));
    Pool.Free;
  end;

begin
  Go := TThrEvent.Create;
  AsyncRun(Coro(@Run));
  Go.Free;
end;

procedure SceneDefaultExecutor;

  function Quick(const Args: TJsonValue): TJsonValue;
  begin
    Result := JsonString(ThreadingCurrentThread.Name);
  end;

  procedure Slow;
  begin
    Sleep(400);
  end;

  procedure Run;
  var
    Loop: TAsyncLoop;
    Old: TShowWarningHook;
  begin
    Loop := AsyncGetRunningLoop;
    Loop.SetDefaultExecutor(TThreadPoolExecutor.Create(1, 'mine'));
    SWait('name', Loop.RunInExecutor(nil, AsyncFn(@Quick, [])));
    Loop.RunInExecutor(nil, AsyncFn(@Slow));
    AsyncSleep(0.02);
    Old := DefaultWarnings.OnShowWarning;
    DefaultWarnings.OnShowWarning := @SceneErrors.Warned;
    Loop.ShutdownDefaultExecutor(0.05);
    DefaultWarnings.OnShowWarning := Old;
  end;

begin
  AsyncRun(Coro(@Run));
end;

procedure SceneThreadsafe;
var
  Loop: TAsyncLoop;
  Done: TAsyncEvent;

  procedure Ready;
  begin
    SLog('ready');
    Done.SetEvent;
  end;

  procedure Thread;
  begin
    Sleep(50);
    Loop.CallSoonThreadsafe(AsyncFn(@Ready));
  end;

  procedure WaitIt;
  begin
    Done.Wait;
  end;

  procedure Run;
  var
    T: TSceneThread;
  begin
    Loop := AsyncGetRunningLoop;
    Done := TAsyncEvent.Create;
    T := TSceneThread.Create(@Thread);
    AsyncWaitFor(Coro(@WaitIt), 5);
    SLog('event ' + KitBool(Done.IsSet));
    T.WaitFor;
    T.Free;
    Done.Free;
  end;

begin
  AsyncRun(Coro(@Run));
end;

procedure SceneRunThreadsafe;
var
  Loop: TAsyncLoop;
  Ended: string;

  function Value(const Args: TJsonValue): TJsonValue;
  begin
    AsyncSleep(0.01);
    Result := JsonString('value');
  end;

  procedure Fail;
  begin
    AsyncSleep(0);
    raise EPyValueError.Create('failed');
  end;

  procedure Forever_;
  begin
    try
      AsyncSleep(100);
    except
      on E: EAsyncCancelledError do
      begin
        Ended := Ended + 'forever cancelled';
        raise;
      end;
    end;
  end;

  procedure Get(const Name: string; const F: IAsyncRemote;
    Timeout: Double);
  begin
    try
      SLog(Name + ' ' + AsyncValueRepr(F.GetResult(Timeout)));
    except
      on E: Exception do
        SFailed(Name, E);
    end;
  end;

  procedure Thread;
  var
    F: IAsyncRemote;
    X, Y: Boolean;
  begin
    Get('value', AsyncRunCoroutineThreadsafe(Coro(@Value, []), Loop),
      ASYNC_NONE);
    Get('fail', AsyncRunCoroutineThreadsafe(Coro(@Fail), Loop), ASYNC_NONE);
    F := AsyncRunCoroutineThreadsafe(Coro(@Forever_), Loop);
    Get('timeout', F, 0.05);
    SLog('done', [F.Done]);
    X := F.Cancel;
    Y := F.Done;
    SLog('cancel', [X, Y]);
    Sleep(100);
    Get('cancelled', F, ASYNC_NONE);
  end;

  procedure Run;
  var
    T: TSceneThread;
  begin
    Loop := AsyncGetRunningLoop;
    T := TSceneThread.Create(@Thread);
    while not T.Finished do
      AsyncSleep(0.01);
    T.WaitFor;
    T.Free;
    AsyncSleep(0);
  end;

begin
  Ended := '';
  AsyncRun(Coro(@Run));
  SLog(Ended);
end;

{ ---- files ---- }

procedure SceneReaders;
var
  A, B: TPySocket;
  Loop: TAsyncLoop;

  procedure Read_;
  begin
    SLog('read b''' + A.RecvStr(100) + '''');
  end;

  procedure Other;
  begin
    SLog('other b''' + A.RecvStr(100) + '''');
  end;

  procedure Write_;
  begin
    SLog('write');
    Loop.RemoveWriter(A.Fileno);
  end;

  procedure Remove(const Name: string; Both: Boolean);
  var
    X, Y: Boolean;
  begin
    X := Loop.RemoveReader(A.Fileno);
    if Both then
      Y := Loop.RemoveWriter(A.Fileno)
    else
      Y := Loop.RemoveReader(A.Fileno);
    SLog(Name, [X, Y]);
  end;

  procedure Run;
  begin
    Loop := AsyncGetRunningLoop;
    Remove('remove', True);
    Loop.AddReader(A.Fileno, AsyncFn(@Read_));
    B.SendAllStr('one');
    AsyncSleep(0.03);
    Loop.AddWriter(A.Fileno, AsyncFn(@Write_));
    AsyncSleep(0.03);
    Loop.AddReader(A.Fileno, AsyncFn(@Other));
    B.SendAllStr('two');
    AsyncSleep(0.03);
    Loop.AddWriter(A.Fileno, AsyncFn(@Write_));
    Remove('remove', False);
    B.SendAllStr('three');
    AsyncSleep(0.03);
    Loop.AddReader(A.Fileno, AsyncFn(@Read_));
    B.Close;
    AsyncSleep(0);
    AsyncSleep(0);
    Remove('remove', True);
  end;

  procedure AddRead;
  begin
    Loop.AddReader(A.Fileno, AsyncFn(@Read_));
  end;

  procedure AddWrite;
  begin
    Loop.AddWriter(A.Fileno, AsyncFn(@Read_));
  end;

begin
  SocketPair(A, B);
  A.SetBlocking(False);
  B.SetBlocking(False);
  Loop := AsyncNewEventLoop;
  Loop.RunUntilComplete(Coro(@Run));
  Loop.Close;
  Remove('closed', True);
  STry('add', @AddRead);
  STry('add', @AddWrite);
  Loop.Free;
  A.Free;
  B.Free;
end;

{ ---- signals ---- }

{$IFDEF UNIX}
procedure SceneSignals;
var
  Loop: TAsyncLoop;

  procedure Usr1;
  begin
    SLog('usr1');
  end;

  procedure Usr2;
  begin
    SLog('usr2');
  end;

  procedure Fail;
  begin
    raise EPyValueError.Create('in handler');
  end;

  procedure AddKill;
  begin
    Loop.AddSignalHandler(SIGKILL, AsyncFn(@Usr1));
  end;

  procedure AddRange;
  begin
    Loop.AddSignalHandler(1000, AsyncFn(@Usr1));
  end;

  procedure Remove0;
  begin
    Loop.RemoveSignalHandler(0);
  end;

  procedure AddHup;
  begin
    Loop.AddSignalHandler(SIGHUP, AsyncFn(@Usr1));
  end;

  procedure Thread;
  begin
    STry('thread', @AddHup);
  end;

  procedure Run;
  var
    T: TSceneThread;
    X, Y: Boolean;
  begin
    Loop := AsyncGetRunningLoop;
    Loop.ExceptionHandler := @SceneErrors.OnError;
    Loop.AddSignalHandler(SIGUSR1, AsyncFn(@Usr1));
    Loop.AddSignalHandler(SIGUSR2, AsyncFn(@Usr2));
    fpKill(fpGetPid, SIGUSR1);
    AsyncSleep(0.03);
    fpKill(fpGetPid, SIGUSR2);
    AsyncSleep(0.03);
    Loop.AddSignalHandler(SIGUSR1, AsyncFn(@Fail, 'fail'));
    fpKill(fpGetPid, SIGUSR1);
    AsyncSleep(0.03);
    X := Loop.RemoveSignalHandler(SIGUSR1);
    Y := Loop.RemoveSignalHandler(SIGUSR1);
    SLog('remove', [X, Y]);
    SLog('default', [SignalIsDefault(SIGUSR1), SignalIsDefault(SIGUSR2)]);
    STry('kill', @AddKill);
    STry('range', @AddRange);
    STry('remove', @Remove0);
    T := TSceneThread.Create(@Thread);
    T.WaitFor;
    T.Free;
  end;

begin
  AsyncRun(Coro(@Run));
  SLog('default', [SignalIsDefault(SIGUSR2)]);
end;

procedure SceneInterrupt;

  procedure Kill;
  begin
    fpKill(fpGetPid, SIGINT);
  end;

  procedure Run;
  begin
    try
      AsyncGetRunningLoop.CallLater(0.02, AsyncFn(@Kill));
      AsyncSleep(10);
    except
      on E: EAsyncCancelledError do
      begin
        SLog('cancelled ' + AsyncExcRepr(E));
        raise;
      end;
    end;
  end;

  procedure Start;
  begin
    AsyncRun(Coro(@Run));
  end;

begin
  STry('run', @Start);
end;

procedure SceneInterruptCaught;

  procedure Kill;
  begin
    fpKill(fpGetPid, SIGINT);
  end;

  function Run(const Args: TJsonValue): TJsonValue;
  begin
    try
      AsyncGetRunningLoop.CallLater(0.02, AsyncFn(@Kill));
      AsyncSleep(10);
    except
      on E: EAsyncCancelledError do
        SLog('caught');
    end;
    Result := JsonString('result');
  end;

begin
  SLog('run ' + AsyncValueRepr(AsyncRun(Coro(@Run, []))));
end;

procedure SceneInterruptedTwice;

  procedure Run;
  begin
    try
      fpKill(fpGetPid, SIGINT);
      SignalCheckSignals;
      SLog('once');
      AsyncSleep(10);
    except
      on E: EAsyncCancelledError do
      begin
        SLog('cancelled');
        fpKill(fpGetPid, SIGINT);
        SignalCheckSignals;
        SLog('not here');
      end;
    end;
  end;

  procedure Start;
  begin
    AsyncRun(Coro(@Run));
  end;

begin
  STry('run', @Start);
end;
{$ENDIF}

{ ---- debug mode and exceptions ---- }

procedure SceneDebug;
var
  Loop: TAsyncLoop;

  procedure Slow;
  begin
    Sleep(300);
  end;

  procedure Soon;
  begin
    SLog('soon');
  end;

  procedure AddSoon;
  begin
    Loop.CallSoon(AsyncFn(@Soon));
  end;

  procedure AddLater;
  begin
    Loop.CallLater(1, AsyncFn(@Soon));
  end;

  procedure Thread;
  begin
    STry('soon', @AddSoon);
    STry('later', @AddLater);
    Loop.CallSoonThreadsafe(AsyncFn(@Soon));
  end;

  procedure Run;
  var
    H: IAsyncHandle;
    T: TSceneThread;
  begin
    Loop := AsyncGetRunningLoop;
    Loop.SlowCallbackDuration := 0.2;
    SLog('debug', [Loop.Debug]);
    Loop.CallSoon(AsyncFn(@Slow, 'slow'));
    AsyncSleep(0.01);
    H := Loop.CallLater(10, AsyncFn(@Soon, 'soon'));
    SLog(SClean(H.Repr));
    H.Cancel;
    SLog(SClean(H.Repr), [H.Cancelled]);
    H := Loop.CallSoon(AsyncFn(@Soon, 'soon'));
    H.Cancel;
    SLog(H.Repr);
    T := TSceneThread.Create(@Thread);
    T.WaitFor;
    T.Free;
    AsyncSleep(0);
  end;

  procedure Off;
  begin
    SLog('debug', [AsyncGetRunningLoop.Debug]);
  end;

begin
  AsyncRun(Coro(@Run), adOn);
  SLog('off');
  AsyncRun(Coro(@Off));
end;

procedure SceneHandlers;

  procedure Fail;
  begin
    raise EPyValueError.Create('failed');
  end;

  procedure Run;
  var
    Loop: TAsyncLoop;
    E: Exception;
  begin
    Loop := AsyncGetRunningLoop;
    SLog('none', [Loop.ExceptionHandler = nil]);
    Loop.CallSoon(AsyncFn(@Fail, 'fail'));
    AsyncSleep(0);
    Loop.ExceptionHandler := @SceneErrors.OnError;
    Loop.CallSoon(AsyncFn(@Fail, 'fail'));
    AsyncSleep(0);
    Loop.CallExceptionHandler(AsyncErrorContext('by hand', nil));
    E := PyOSErrorText(2, 'no');
    Loop.CallExceptionHandler(AsyncErrorContext('with exception', E));
    E.Free;
    Loop.ExceptionHandler := @SceneErrors.Broken;
    Loop.CallSoon(AsyncFn(@Fail, 'fail'));
    AsyncSleep(0);
    Loop.ExceptionHandler := nil;
    Loop.CallExceptionHandler(AsyncErrorContext('default', nil));
  end;

begin
  AsyncRun(Coro(@Run));
end;

procedure SceneNeverRetrieved;

  procedure Fail;
  begin
    raise EPyValueError.Create('failed');
  end;

  procedure Run;
  var
    Loop: TAsyncLoop;
    T: IAsyncTask;
    F: IAsyncFuture;
  begin
    Loop := AsyncGetRunningLoop;
    Loop.ExceptionHandler := @SceneErrors.OnError;
    T := AsyncCreateTask(Coro(@Fail));
    AsyncSleep(0);
    AsyncSleep(0);
    T := nil;
    F := Loop.CreateFuture;
    F.SetException(EPyOSError.Create('lost'));
    F := nil;
  end;

begin
  AsyncRun(Coro(@Run));
end;

procedure SceneLeftovers;
var
  Tasks: array[0..3] of IAsyncTask;
  Names: TStringList;

  function Patient(const Args: TJsonValue): TJsonValue;
  begin
    Result := JsonNull;
    try
      AsyncSleep(100);
    except
      on E: EAsyncCancelledError do
      begin
        Names.Add(Args.Items[0].StringValue);
        raise;
      end;
    end;
  end;

  procedure Rude;
  begin
    try
      AsyncSleep(100);
    finally
      raise EPyValueError.Create('rude');
    end;
  end;

  function Run(const Args: TJsonValue): TJsonValue;
  var
    I: Integer;
  begin
    AsyncGetRunningLoop.ExceptionHandler := @SceneErrors.OnError;
    for I := 0 to 2 do
    begin
      Tasks[I] := AsyncCreateTask(Coro(@Patient, [Chr(Ord('a') + I)]));
      AsyncSleep(0);
    end;
    Tasks[3] := AsyncCreateTask(Coro(@Rude));
    AsyncSleep(0);
    Result := JsonString('end');
  end;

begin
  Names := TStringList.Create;
  SLog('run ' + AsyncValueRepr(AsyncRun(Coro(@Run, []))));
  Names.Sort;
  SLog(Format('[''%s'', ''%s'', ''%s''] [%s, %s, %s, %s]', [Names[0],
    Names[1], Names[2], KitBool(Tasks[0].Cancelled),
    KitBool(Tasks[1].Cancelled), KitBool(Tasks[2].Cancelled),
    KitBool(Tasks[3].Cancelled)]));
  Names.Free;
end;

{ ---- loops ---- }

procedure SceneLoops;
var
  Loop, Other: TAsyncLoop;
  F, G: IAsyncFuture;

  function Value(const Args: TJsonValue): TJsonValue;
  begin
    Result := JsonInt(5);
  end;

  procedure Fail;
  begin
    raise EPyValueError.Create('failed');
  end;

  procedure DoFail;
  begin
    Loop.RunUntilComplete(Coro(@Fail));
  end;

  procedure DoForever;
  begin
    Loop.RunForever;
  end;

  procedure DoClose;
  begin
    Loop.Close;
  end;

  procedure DoOther;
  begin
    Other.RunForever;
  end;

  procedure DoF;
  begin
    Loop.RunUntilComplete(F);
  end;

  procedure DoG;
  begin
    Loop.RunUntilComplete(G);
  end;

  procedure After;
  begin
    SLog('after');
  end;

  procedure Nested;
  begin
    SLog('running', [Loop.IsRunning]);
    STry('forever', @DoForever);
    STry('close', @DoClose);
    Other := AsyncNewEventLoop;
    STry('other', @DoOther);
    Other.Close;
    Other.Free;
    Loop.Stop;
    Loop.CallSoon(AsyncFn(@After));
  end;

  procedure DoStop;
  begin
    Loop.Stop;
  end;

  procedure DoRunning;
  begin
    AsyncGetRunningLoop;
  end;

  procedure DoSoon;
  begin
    Loop.CallSoon(AsyncFn(@After));
  end;

  procedure DoLater;
  begin
    Loop.CallLater(1, AsyncFn(@After));
  end;

  procedure DoThreadsafe;
  begin
    Loop.CallSoonThreadsafe(AsyncFn(@After));
  end;

  procedure DoExecutor;
  begin
    Loop.RunInExecutor(nil, AsyncFn(@After));
  end;

begin
  Loop := AsyncNewEventLoop;
  Loop.ExceptionHandler := @SceneErrors.OnError;
  SLog('', [Loop.IsRunning, Loop.IsClosed]);
  SLog('value ' + AsyncValueRepr(Loop.RunUntilComplete(Coro(@Value, []))));
  STry('fail', @DoFail);
  Loop.CallSoon(AsyncFn(@Nested));
  Loop.RunForever;
  SLog('stopped', [Loop.IsRunning]);
  Loop.Stop;
  Loop.RunForever;
  F := Loop.CreateFuture;
  Loop.CallSoon(AsyncFn(@DoStop));
  STry('future', @DoF);
  F.Cancel;
  STry('future', @DoF);
  Other := AsyncNewEventLoop;
  G := Other.CreateFuture;
  Other.Close;
  STry('no loop', @DoRunning);
  Loop.Close;
  Loop.Close;
  SLog('', [Loop.IsRunning, Loop.IsClosed]);
  STry('soon', @DoSoon);
  STry('later', @DoLater);
  STry('forever', @DoForever);
  STry('future', @DoG);
  STry('threadsafe', @DoThreadsafe);
  STry('executor', @DoExecutor);
  Loop.Free;
  Other.Free;
end;

procedure SceneClock;
var
  Order: string;

  procedure One;
  begin
    Order := Order + '1, ';
  end;

  procedure Two;
  begin
    Order := Order + '2, ';
  end;

  procedure Three;
  begin
    Order := Order + '3';
  end;

  procedure Long;
  begin
    AsyncSleep(5);
  end;

  procedure Run;
  var
    Loop: TAsyncLoop;
    T: Double;
  begin
    Loop := AsyncGetRunningLoop;
    T := Loop.Time;
    SLog('True');
    Loop.CallAt(T + 0.06, AsyncFn(@Three));
    Loop.CallLater(0.04, AsyncFn(@Two));
    Loop.CallAt(T + 0.02, AsyncFn(@One));
    AsyncSleep(0.1);
    T := Loop.Time - T;
    SLog('[' + Order + ']', [(T > 0.09) and (T < 2)]);
    T := Loop.Time;
    try
      AsyncWaitFor(Coro(@Long), 0.03);
    except
      on E: Exception do
        SFailed('timeout', E);
    end;
    T := Loop.Time - T;
    SLog('', [(T > 0.029) and (T < 2)]);
  end;

begin
  AsyncRun(Coro(@Run));
end;

procedure SceneRunner;
var
  V: TContextVar;
  R: TAsyncRunner;
  Loop: TAsyncLoop;

  function Put(const Args: TJsonValue): TJsonValue;
  begin
    Result := V.Get;
    V.SetValue(Args.Items[0]).Free;
  end;

  function Get(const Args: TJsonValue): TJsonValue;
  begin
    Result := V.Get;
  end;

  procedure Fail;
  begin
    raise EPyValueError.Create('failed');
  end;

  procedure DoFail;
  begin
    R.Run(Coro(@Fail));
  end;

  procedure Again;
  begin
    R.Run(Coro(@Get, []));
  end;

  procedure New_;
  begin
    AsyncRun(Coro(@Get, []));
  end;

  procedure Inside;
  begin
    STry('again', @Again);
    STry('new', @New_);
  end;

  procedure DoLoop;
  begin
    R.GetLoop;
  end;

begin
  V := TContextVar.CreateWithDefault('var', JsonString('default'));
  R := TAsyncRunner.Create;
  SLog('one ' + AsyncValueRepr(R.Run(Coro(@Put, ['one']))));
  SLog('two ' + AsyncValueRepr(R.Run(Coro(@Put, ['two']))));
  SLog('own ' + AsyncValueRepr(R.Run(Coro(@Get, []), AsyncCopyContext)));
  STry('fail', @DoFail);
  SLog('get ' + AsyncValueRepr(R.Run(Coro(@Get, []))));
  Loop := R.GetLoop;
  SLog('', [Loop.IsClosed, Loop = R.GetLoop]);
  SLog('outside ' + V.Get.StringValue);
  R.Run(Coro(@Inside));
  R.Close;
  R.Close;
  { the loop is freed by now }
  SLog('True');
  STry('closed', @DoLoop);
  R.Free;
  R := TAsyncRunner.Create;
  R.Close;
  SLog('unused', [R.GetLoop.IsClosed]);
  R.Free;
  V.Free;
end;

type
  TScene = record
    Name: string;
    Proc: procedure;
  end;

const
  SCENE_PROCS: array[0..{$IFDEF UNIX}16{$ELSE}12{$ENDIF}] of TScene = (
    (Name: 'to_thread'; Proc: @SceneToThread),
    (Name: 'executor'; Proc: @SceneExecutor),
    (Name: 'default_executor'; Proc: @SceneDefaultExecutor),
    (Name: 'threadsafe'; Proc: @SceneThreadsafe),
    (Name: 'run_threadsafe'; Proc: @SceneRunThreadsafe),
    (Name: 'readers'; Proc: @SceneReaders),
    {$IFDEF UNIX}
    (Name: 'signals posix'; Proc: @SceneSignals),
    (Name: 'interrupt posix'; Proc: @SceneInterrupt),
    (Name: 'interrupt_caught posix'; Proc: @SceneInterruptCaught),
    (Name: 'interrupted_twice posix'; Proc: @SceneInterruptedTwice),
    {$ENDIF}
    (Name: 'debug'; Proc: @SceneDebug),
    (Name: 'handlers'; Proc: @SceneHandlers),
    (Name: 'never_retrieved'; Proc: @SceneNeverRetrieved),
    (Name: 'leftovers'; Proc: @SceneLeftovers),
    (Name: 'loops'; Proc: @SceneLoops),
    (Name: 'clock'; Proc: @SceneClock),
    (Name: 'runner'; Proc: @SceneRunner));

procedure TestScenes;
var
  I, J: Integer;
  Logger: TLogLogger;
  Handler: TSceneLog;
  Known: Boolean;
begin
  SceneText := TStringList.Create;
  SceneErrors := TSceneErrors.Create;
  Logger := LogGetLogger('asyncio');
  Logger.Propagate := False;
  Handler := TSceneLog.Create;
  Logger.AddHandler(Handler);
  for I := 0 to High(SCENES) do
  begin
    if (ParamCount > 1) and (SCENES[I].C <> ParamStr(2)) and
      (SCENES[I].C <> ParamStr(2) + ' posix') then
      Continue;
    SceneText.Clear;
    Known := False;
    for J := 0 to High(SCENE_PROCS) do
      if SCENE_PROCS[J].Name = SCENES[I].C then
      begin
        SCENE_PROCS[J].Proc();
        Known := True;
      end;
    {$IFNDEF UNIX}
    if not Known and (Pos(' posix', SCENES[I].C) > 0) then
      Continue;
    {$ENDIF}
    if Known then
      CheckStr(SCENES[I].R, TrimRight(StringReplace(SceneText.Text,
        LineEnding, #10, [rfReplaceAll])), 'scene ' + SCENES[I].C)
    else
      CheckStr('a procedure', 'none', 'scene ' + SCENES[I].C);
  end;
  Logger.RemoveHandler(Handler);
  Handler.Free;
  SceneErrors.Free;
  SceneText.Free;
end;
